class_name ChunkManager
extends RefCounted

## Manages active 32x32 chunks, tile queries, block modifications, and network deltas.

const TILE_SIZE: int = 16
signal structure_chests_generated(chests: Array[Dictionary])

const MAX_CACHED_CHUNKS: int = 96

var data_loader: DataLoader
var world_gen: WorldGenerator
var light_engine: LightEngine
var flat_world: bool = false

# Experimental multi-body / periodic streaming state (null/unused in legacy mode)
var exp_enabled: bool = false
var size_id: String = "legacy"
var active_body: String = "planet"
var planet_topology: WorldTopology
var moon_topology: WorldTopology
var planet_gen: ExperimentalWorldGenerator
var moon_gen: ExperimentalWorldGenerator
var orbital_state: OrbitalState

var planet_chunks: Dictionary = {} # Vector2i -> Chunk
var moon_chunks: Dictionary = {} # Vector2i -> Chunk
var _chunk_last_used: Dictionary = {} # "body:cx,cy" -> int
var populated_structure_chests: Dictionary = {} # "body:wx,wy" -> true
var _access_tick: int = 0
var _prefetch_queue: Array[Dictionary] = [] # {"body": String, "cc": Vector2i}
var _light_reblend_queue: Array[Vector2i] = [] # chunks queued for BFS-free ambient sky reblend

var planet_deltas: Dictionary = {"blocks": {}, "walls": {}, "variants": {}}
var moon_deltas: Dictionary = {"blocks": {}, "walls": {}, "variants": {}}

var perf_stats: Dictionary = {
	"chunks_generated": 0,
	"total_gen_ms": 0.0,
	"avg_gen_ms": 0.0,
	"max_gen_ms": 0.0,
	"evictions": 0,
	"moon_prefetched": 0
}

var chunks: Dictionary = {} # Vector2i -> Chunk
var modified_blocks: Dictionary = {} # Vector2i (world tile) -> int block_id
var modified_walls: Dictionary = {} # Vector2i (world tile) -> int wall_id
var modified_variants: Dictionary = {} # Vector2i (world tile) -> int variation (0..3)
var current_ambient_sky: Color = Color(0.95, 0.97, 1.0, 1.0)


func _init(p_seed: int, p_data: DataLoader, p_flat: bool = false, p_exp_config: Dictionary = {}) -> void:
	data_loader = p_data
	flat_world = p_flat
	light_engine = LightEngine.new(p_data)
	if bool(p_exp_config.get("enabled", false)):
		_init_experimental(p_seed, str(p_exp_config.get("size_id", "medium")))
	else:
		world_gen = WorldGenerator.new(p_seed, p_data, p_flat)


func _init_experimental(p_seed: int, p_size_id: String) -> void:
	exp_enabled = true
	size_id = p_size_id
	var exp_cfg: Dictionary = data_loader.world_biomes_exp if data_loader != null else {}
	var sizes_dict: Dictionary = exp_cfg.get("world_sizes", {})
	var chosen_cfg: Dictionary = sizes_dict.get(size_id, {
		"width_tiles": 4096,
		"height_tiles": 768,
		"wrap_x": true,
		"sky_top_y": -168,
		"space_top_y": -320,
		"hell_bottom_y": 600
	})
	var moon_cfg: Dictionary = exp_cfg.get("moon", {
		"width_tiles": 1024,
		"height_tiles": 256,
		"wrap_x": true,
		"sky_top_y": -96,
		"bottom_y": 160,
		"gravity_g": 0.16,
		"orbit_period_sec": 360.0
	})

	planet_topology = WorldTopology.from_config(size_id, chosen_cfg, "planet")
	moon_topology = WorldTopology.from_config("moon", moon_cfg, "moon")
	var planet_ctx: BiomeContext = BiomeContext.new(p_seed, planet_topology, data_loader)
	var moon_ctx: BiomeContext = BiomeContext.new(p_seed + 8887, moon_topology, data_loader)
	planet_gen = ExperimentalWorldGenerator.new(p_seed, data_loader, planet_topology, planet_ctx, "planet")
	moon_gen = ExperimentalWorldGenerator.new(p_seed + 8887, data_loader, moon_topology, moon_ctx, "moon")
	orbital_state = OrbitalState.new(p_seed, float(moon_cfg.get("orbit_period_sec", 360.0)))

	active_body = "planet"
	_bind_active_body()


func _bind_active_body() -> void:
	if not exp_enabled:
		return
	if active_body == "moon":
		world_gen = moon_gen
		chunks = moon_chunks
		modified_blocks = moon_deltas["blocks"]
		modified_walls = moon_deltas["walls"]
		modified_variants = moon_deltas["variants"]
	else:
		world_gen = planet_gen
		chunks = planet_chunks
		modified_blocks = planet_deltas["blocks"]
		modified_walls = planet_deltas["walls"]
		modified_variants = planet_deltas["variants"]


func is_experimental() -> bool:
	return exp_enabled


func is_wrapping() -> bool:
	var topo: WorldTopology = get_active_topology()
	return topo != null and topo.wrap_x


func get_active_topology() -> WorldTopology:
	if not exp_enabled:
		return null
	return moon_topology if active_body == "moon" else planet_topology


func get_topology_for(body_id: String) -> WorldTopology:
	if not exp_enabled:
		return null
	return moon_topology if body_id == "moon" else planet_topology


func switch_active_body(target_body: String) -> void:
	if not exp_enabled:
		return
	var next_b: String = "moon" if target_body == "moon" else "planet"
	if next_b == active_body:
		return
	active_body = next_b
	_bind_active_body()
	# Trim distant inactive body chunks to stay lightweight
	var inactive_dict: Dictionary = planet_chunks if active_body == "moon" else moon_chunks
	var inactive_body: String = "planet" if active_body == "moon" else "moon"
	var to_drop: Array = []
	for k in inactive_dict.keys():
		if inactive_dict.size() - to_drop.size() <= 16:
			break
		to_drop.append(k)
	for k in to_drop:
		inactive_dict.erase(k)
		var cc: Vector2i = k
		_chunk_last_used.erase(_chunk_key(inactive_body, cc))
		perf_stats["evictions"] = int(perf_stats["evictions"]) + 1


func get_biome_context_at(wx: int, wy: int) -> Dictionary:
	if exp_enabled and world_gen is ExperimentalWorldGenerator:
		return (world_gen as ExperimentalWorldGenerator).get_biome_context_at(wx, wy)
	var surf_y: int = world_gen.get_surface_y(wx)
	var depth: int = wy - surf_y
	var bid: String = world_gen.get_biome_at_depth(depth)
	return {
		"body": "planet",
		"family": "forest",
		"layer": bid,
		"key": bid,
		"display_name": world_gen.get_biome_name_at(wx, wy),
		"surface_y": surf_y,
		"depth": depth,
		"gravity_g": 1.0,
		"tags": ["legacy", bid]
	}


func get_gravity_scale_at(world_pos: Vector2) -> float:
	if not exp_enabled or not (world_gen is ExperimentalWorldGenerator):
		return 1.0
	var tx: int = floori(world_pos.x / float(TILE_SIZE))
	var ty: int = floori(world_pos.y / float(TILE_SIZE))
	var ctx: Dictionary = (world_gen as ExperimentalWorldGenerator).get_biome_context_at(tx, ty)
	return float(ctx.get("gravity_g", 1.0))


func _chunk_key(body_id: String, cc: Vector2i) -> String:
	return "%s:%d,%d" % [body_id, cc.x, cc.y]


func canonical_chunk(cc: Vector2i, body_id: String = "") -> Vector2i:
	if not exp_enabled:
		return cc
	var b: String = body_id if not body_id.is_empty() else active_body
	var topo: WorldTopology = get_topology_for(b)
	return Vector2i(topo.wrap_chunk_x(cc.x), cc.y) if topo != null else cc


func canonical_tile_x(wx: int) -> int:
	var topo: WorldTopology = get_active_topology()
	return topo.wrap_tile_x(wx) if topo != null else wx


static func world_to_chunk(wx: int, wy: int) -> Vector2i:
	return Vector2i(floori(float(wx) / float(Chunk.SIZE)), floori(float(wy) / float(Chunk.SIZE)))


static func world_to_local(wx: int, wy: int) -> Vector2i:
	return Vector2i(posmod(wx, Chunk.SIZE), posmod(wy, Chunk.SIZE))


func get_or_create_chunk(cc: Vector2i) -> Chunk:
	var canon_cc: Vector2i = canonical_chunk(cc)
	if chunks.has(canon_cc):
		if exp_enabled:
			_access_tick += 1
			_chunk_last_used[_chunk_key(active_body, canon_cc)] = _access_tick
		return chunks[canon_cc] as Chunk
	return _generate_and_store_chunk(canon_cc, active_body)


func _generate_and_store_chunk(canon_cc: Vector2i, body_id: String) -> Chunk:
	var target_gen: WorldGenerator = (moon_gen if body_id == "moon" else planet_gen) if exp_enabled else world_gen
	var target_chunks: Dictionary = (moon_chunks if body_id == "moon" else planet_chunks) if exp_enabled else chunks
	var target_deltas: Dictionary = (moon_deltas if body_id == "moon" else planet_deltas) if exp_enabled else {"blocks": modified_blocks, "walls": modified_walls, "variants": modified_variants}
	if target_chunks.has(canon_cc):
		return target_chunks[canon_cc] as Chunk

	var t0: int = Time.get_ticks_usec()
	var chunk: Chunk = target_gen.generate_chunk(canon_cc)
	var base_wx: int = canon_cc.x * Chunk.SIZE
	var base_wy: int = canon_cc.y * Chunk.SIZE
	var d_blocks: Dictionary = target_deltas["blocks"]
	var d_walls: Dictionary = target_deltas["walls"]
	var d_vars: Dictionary = target_deltas["variants"]
	for k in d_blocks.keys():
		var wt: Vector2i = k
		if wt.x >= base_wx and wt.x < base_wx + Chunk.SIZE and wt.y >= base_wy and wt.y < base_wy + Chunk.SIZE:
			chunk.set_block(wt.x - base_wx, wt.y - base_wy, int(d_blocks[k]))
	for k in d_walls.keys():
		var wt: Vector2i = k
		if wt.x >= base_wx and wt.x < base_wx + Chunk.SIZE and wt.y >= base_wy and wt.y < base_wy + Chunk.SIZE:
			chunk.set_wall(wt.x - base_wx, wt.y - base_wy, int(d_walls[k]))
	for k in d_vars.keys():
		var wt: Vector2i = k
		if wt.x >= base_wx and wt.x < base_wx + Chunk.SIZE and wt.y >= base_wy and wt.y < base_wy + Chunk.SIZE:
			chunk.set_variant(wt.x - base_wx, wt.y - base_wy, int(d_vars[k]))
	light_engine.compute_chunk_light(chunk, target_gen, current_ambient_sky, self)
	var gen_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	perf_stats["chunks_generated"] = int(perf_stats["chunks_generated"]) + 1
	perf_stats["total_gen_ms"] = float(perf_stats["total_gen_ms"]) + gen_ms
	perf_stats["avg_gen_ms"] = float(perf_stats["total_gen_ms"]) / float(perf_stats["chunks_generated"])
	if gen_ms > float(perf_stats["max_gen_ms"]):
		perf_stats["max_gen_ms"] = gen_ms

	target_chunks[canon_cc] = chunk
	if exp_enabled:
		_access_tick += 1
		_chunk_last_used[_chunk_key(body_id, canon_cc)] = _access_tick
		_evict_if_over_budget(target_chunks, body_id)
		if not chunk.structure_chests.is_empty():
			structure_chests_generated.emit(chunk.structure_chests)

	var topo: WorldTopology = get_topology_for(body_id) if exp_enabled else null
	for off in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		var ncc: Vector2i = canon_cc + (off as Vector2i)
		if topo != null:
			ncc.x = topo.wrap_chunk_x(ncc.x)
		if target_chunks.has(ncc):
			var nch: Chunk = target_chunks[ncc] as Chunk
			nch.mark_dirty_render()
			if body_id == active_body and off == Vector2i(0, 1):
				# Recompute lower neighbor if we just loaded its sky roof above it
				light_engine.compute_chunk_light(nch, target_gen, current_ambient_sky, self)
	return chunk


func _evict_if_over_budget(target_chunks: Dictionary, body_id: String) -> void:
	if target_chunks.size() <= MAX_CACHED_CHUNKS:
		return
	var excess: int = target_chunks.size() - MAX_CACHED_CHUNKS
	for _i in range(excess):
		var oldest_cc: Vector2i = Vector2i.ZERO
		var oldest_tick: int = 2147483647
		var found: bool = false
		for k in target_chunks.keys():
			var cc: Vector2i = k
			var tk: int = int(_chunk_last_used.get(_chunk_key(body_id, cc), 0))
			if tk < oldest_tick:
				oldest_tick = tk
				oldest_cc = cc
				found = true
		if not found:
			break
		target_chunks.erase(oldest_cc)
		_chunk_last_used.erase(_chunk_key(body_id, oldest_cc))
		perf_stats["evictions"] = int(perf_stats["evictions"]) + 1


func enqueue_prefetch(cc: Vector2i, body_id: String) -> void:
	if not exp_enabled:
		return
	var canon: Vector2i = canonical_chunk(cc, body_id)
	var target_chunks: Dictionary = moon_chunks if body_id == "moon" else planet_chunks
	if target_chunks.has(canon):
		return
	for item in _prefetch_queue:
		if str(item["body"]) == body_id and (item["cc"] as Vector2i) == canon:
			return
	if _prefetch_queue.size() < 48:
		_prefetch_queue.append({"body": body_id, "cc": canon})


func step_chunk_budget(max_per_frame: int = 2) -> int:
	if not exp_enabled:
		return 0
	var done: int = 0
	while done < max_per_frame and not _prefetch_queue.is_empty():
		var req: Dictionary = _prefetch_queue.pop_front()
		var b_id: String = str(req["body"])
		var cc: Vector2i = req["cc"] as Vector2i
		var target_chunks: Dictionary = moon_chunks if b_id == "moon" else planet_chunks
		if not target_chunks.has(cc):
			_generate_and_store_chunk(cc, b_id)
			if b_id == "moon":
				perf_stats["moon_prefetched"] = int(perf_stats["moon_prefetched"]) + 1
			done += 1
	# Also drain fast BFS-free ambient sky reblends (up to 4 chunks/frame)
	var is_moon_active: bool = (active_body == "moon")
	var reblends: int = 0
	while reblends < 4 and not _light_reblend_queue.is_empty():
		var lcc: Vector2i = _light_reblend_queue.pop_front()
		if chunks.has(lcc):
			LightEngine.apply_ambient_sky(chunks[lcc] as Chunk, current_ambient_sky, is_moon_active)
			reblends += 1
	return done


func ensure_chunks_around(world_pos: Vector2, radius_chunks: int = 2) -> void:
	var tx: int = floori(world_pos.x / float(TILE_SIZE))
	var ty: int = floori(world_pos.y / float(TILE_SIZE))
	var center: Vector2i = world_to_chunk(tx, ty)
	for dy in range(-radius_chunks, radius_chunks + 1):
		for dx in range(-radius_chunks, radius_chunks + 1):
			get_or_create_chunk(center + Vector2i(dx, dy))


func get_block_at(wx: int, wy: int) -> int:
	var cwx: int = canonical_tile_x(wx)
	var cc: Vector2i = world_to_chunk(cwx, wy)
	var lc: Vector2i = world_to_local(cwx, wy)
	var chunk: Chunk = get_or_create_chunk(cc)
	return chunk.get_block(lc.x, lc.y)


func get_wall_at(wx: int, wy: int) -> int:
	var cwx: int = canonical_tile_x(wx)
	var cc: Vector2i = world_to_chunk(cwx, wy)
	var lc: Vector2i = world_to_local(cwx, wy)
	var chunk: Chunk = get_or_create_chunk(cc)
	return chunk.get_wall(lc.x, lc.y)


func is_solid_at(wx: int, wy: int) -> bool:
	return data_loader.is_block_solid(get_block_at(wx, wy))


func is_platform_at(wx: int, wy: int) -> bool:
	return data_loader.is_block_platform(get_block_at(wx, wy))


func is_ladder_at(wx: int, wy: int) -> bool:
	return data_loader.is_block_ladder(get_block_at(wx, wy))


func set_block_at(wx: int, wy: int, block_id: int, record_delta: bool = true, variant: int = -1) -> void:
	var cwx: int = canonical_tile_x(wx)
	var cc: Vector2i = world_to_chunk(cwx, wy)
	var lc: Vector2i = world_to_local(cwx, wy)
	var chunk: Chunk = get_or_create_chunk(cc)
	chunk.set_block(lc.x, lc.y, block_id)
	var wt: Vector2i = Vector2i(cwx, wy)
	if block_id == 0:
		chunk.set_variant(lc.x, lc.y, 0)
		modified_variants.erase(wt)
	elif variant >= 0:
		var v: int = variant & 3
		chunk.set_variant(lc.x, lc.y, v)
		if record_delta:
			modified_variants[wt] = v
	else:
		chunk.set_variant(lc.x, lc.y, WorldGenerator.get_tile_variation(cwx, wy, world_gen.seed_value))
		modified_variants.erase(wt)
	if record_delta:
		modified_blocks[wt] = block_id
	_dirty_border_neighbors(cc, lc)
	light_engine.compute_chunk_light(chunk, world_gen, current_ambient_sky, self)
	_relight_border_neighbors(cc, lc)


func get_variant_at(wx: int, wy: int) -> int:
	var cwx: int = canonical_tile_x(wx)
	var cc: Vector2i = world_to_chunk(cwx, wy)
	var lc: Vector2i = world_to_local(cwx, wy)
	var chunk: Chunk = get_or_create_chunk(cc)
	return chunk.get_variant(lc.x, lc.y)


func set_variant_at(wx: int, wy: int, variant: int, record_delta: bool = true) -> void:
	var cwx: int = canonical_tile_x(wx)
	var cc: Vector2i = world_to_chunk(cwx, wy)
	var lc: Vector2i = world_to_local(cwx, wy)
	var chunk: Chunk = get_or_create_chunk(cc)
	var v: int = variant & 3
	chunk.set_variant(lc.x, lc.y, v)
	if record_delta:
		modified_variants[Vector2i(cwx, wy)] = v


func _dirty_border_neighbors(cc: Vector2i, lc: Vector2i) -> void:
	var l_cc: Vector2i = canonical_chunk(cc + Vector2i(-1, 0))
	var r_cc: Vector2i = canonical_chunk(cc + Vector2i(1, 0))
	if lc.x == 0 and chunks.has(l_cc):
		(chunks[l_cc] as Chunk).mark_dirty_render()
	if lc.x == Chunk.SIZE - 1 and chunks.has(r_cc):
		(chunks[r_cc] as Chunk).mark_dirty_render()
	if lc.y == 0 and chunks.has(cc + Vector2i(0, -1)):
		(chunks[cc + Vector2i(0, -1)] as Chunk).mark_dirty_render()
	if lc.y == Chunk.SIZE - 1 and chunks.has(cc + Vector2i(0, 1)):
		(chunks[cc + Vector2i(0, 1)] as Chunk).mark_dirty_render()


func _relight_border_neighbors(cc: Vector2i, lc: Vector2i) -> void:
	if lc.x == 0:
		var l_cc: Vector2i = canonical_chunk(cc + Vector2i(-1, 0))
		if chunks.has(l_cc):
			light_engine.compute_chunk_light(chunks[l_cc] as Chunk, world_gen, current_ambient_sky, self)
	if lc.x == Chunk.SIZE - 1:
		var r_cc: Vector2i = canonical_chunk(cc + Vector2i(1, 0))
		if chunks.has(r_cc):
			light_engine.compute_chunk_light(chunks[r_cc] as Chunk, world_gen, current_ambient_sky, self)
	if lc.y == 0 and chunks.has(cc + Vector2i(0, -1)):
		light_engine.compute_chunk_light(chunks[cc + Vector2i(0, -1)] as Chunk, world_gen, current_ambient_sky, self)
	if lc.y == Chunk.SIZE - 1 and chunks.has(cc + Vector2i(0, 1)):
		light_engine.compute_chunk_light(chunks[cc + Vector2i(0, 1)] as Chunk, world_gen, current_ambient_sky, self)


func set_wall_at(wx: int, wy: int, wall_id: int, record_delta: bool = true) -> void:
	var cwx: int = canonical_tile_x(wx)
	var cc: Vector2i = world_to_chunk(cwx, wy)
	var lc: Vector2i = world_to_local(cwx, wy)
	var chunk: Chunk = get_or_create_chunk(cc)
	chunk.set_wall(lc.x, lc.y, wall_id)
	if record_delta:
		modified_walls[Vector2i(cwx, wy)] = wall_id
	light_engine.compute_chunk_light(chunk, world_gen, current_ambient_sky, self)
	_relight_border_neighbors(cc, lc)


func update_ambient_sky(sky_col: Color) -> void:
	var diff: float = absf(sky_col.r - current_ambient_sky.r) + absf(sky_col.g - current_ambient_sky.g) + absf(sky_col.b - current_ambient_sky.b)
	if diff <= 0.03:
		return
	current_ambient_sky = sky_col
	if exp_enabled:
		if active_body == "moon":
			return
		# Queue BFS-free reblend spread across frames (zero dawn/dusk hitch!)
		_light_reblend_queue.clear()
		for cc_val in chunks.keys():
			var cc: Vector2i = cc_val
			if cc.y <= 2:
				_light_reblend_queue.append(cc)
	else:
		# Legacy: instant BFS-free reblend on cached sky_light + block_light
		for cc_val in chunks.keys():
			var cc: Vector2i = cc_val
			if cc.y <= 1:
				var ch: Chunk = chunks[cc] as Chunk
				LightEngine.apply_ambient_sky(ch, current_ambient_sky, false)


func get_spawn_world_pos() -> Vector2:
	var surf_y: int = world_gen.get_surface_y(0)
	return Vector2(8.0, float((surf_y - 4) * TILE_SIZE))


func serialize_deltas_for(body_id: String) -> Dictionary:
	var d: Dictionary = (moon_deltas if body_id == "moon" else planet_deltas) if exp_enabled else {"blocks": modified_blocks, "walls": modified_walls, "variants": modified_variants}
	var blocks_arr: Array = []
	var db: Dictionary = d["blocks"]
	for k in db.keys():
		var wt: Vector2i = k
		blocks_arr.append([wt.x, wt.y, int(db[k])])
	var walls_arr: Array = []
	var dw: Dictionary = d["walls"]
	for k in dw.keys():
		var wt: Vector2i = k
		walls_arr.append([wt.x, wt.y, int(dw[k])])
	var variants_arr: Array = []
	var dv: Dictionary = d["variants"]
	for k in dv.keys():
		var wt: Vector2i = k
		variants_arr.append([wt.x, wt.y, int(dv[k])])
	return {"blocks": blocks_arr, "walls": walls_arr, "variants": variants_arr}


func apply_deltas_for(body_id: String, payload: Dictionary) -> void:
	if not exp_enabled:
		apply_deltas(payload)
		return
	var prev_body: String = active_body
	active_body = "moon" if body_id == "moon" else "planet"
	_bind_active_body()
	apply_deltas(payload)
	active_body = prev_body
	_bind_active_body()


func serialize_deltas() -> Dictionary:
	return serialize_deltas_for(active_body)


func apply_deltas(payload: Dictionary) -> void:
	for entry in payload.get("blocks", []):
		set_block_at(int(entry[0]), int(entry[1]), int(entry[2]), true)
	for entry in payload.get("walls", []):
		set_wall_at(int(entry[0]), int(entry[1]), int(entry[2]), true)
	for entry in payload.get("variants", []):
		set_variant_at(int(entry[0]), int(entry[1]), int(entry[2]), true)
