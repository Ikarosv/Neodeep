class_name ChunkManager
extends RefCounted

## Manages active 32x32 chunks, tile queries, block modifications, and network deltas.

const TILE_SIZE: int = 16

var data_loader: DataLoader
var world_gen: WorldGenerator
var light_engine: LightEngine
var flat_world: bool = false

var chunks: Dictionary = {} # Vector2i -> Chunk
var modified_blocks: Dictionary = {} # Vector2i (world tile) -> int block_id
var modified_walls: Dictionary = {} # Vector2i (world tile) -> int wall_id
var modified_variants: Dictionary = {} # Vector2i (world tile) -> int variation (0..3)
var current_ambient_sky: Color = Color(0.95, 0.97, 1.0, 1.0)


func _init(p_seed: int, p_data: DataLoader, p_flat: bool = false) -> void:
	data_loader = p_data
	flat_world = p_flat
	world_gen = WorldGenerator.new(p_seed, p_data, p_flat)
	light_engine = LightEngine.new(p_data)


static func world_to_chunk(wx: int, wy: int) -> Vector2i:
	return Vector2i(floori(float(wx) / float(Chunk.SIZE)), floori(float(wy) / float(Chunk.SIZE)))


static func world_to_local(wx: int, wy: int) -> Vector2i:
	return Vector2i(posmod(wx, Chunk.SIZE), posmod(wy, Chunk.SIZE))


func get_or_create_chunk(cc: Vector2i) -> Chunk:
	if chunks.has(cc):
		return chunks[cc] as Chunk
	var chunk: Chunk = world_gen.generate_chunk(cc)
	# Re-apply any known world modifications belonging to this chunk
	var base_wx: int = cc.x * Chunk.SIZE
	var base_wy: int = cc.y * Chunk.SIZE
	for k in modified_blocks.keys():
		var wt: Vector2i = k
		if wt.x >= base_wx and wt.x < base_wx + Chunk.SIZE and wt.y >= base_wy and wt.y < base_wy + Chunk.SIZE:
			chunk.set_block(wt.x - base_wx, wt.y - base_wy, int(modified_blocks[k]))
	for k in modified_walls.keys():
		var wt: Vector2i = k
		if wt.x >= base_wx and wt.x < base_wx + Chunk.SIZE and wt.y >= base_wy and wt.y < base_wy + Chunk.SIZE:
			chunk.set_wall(wt.x - base_wx, wt.y - base_wy, int(modified_walls[k]))
	for k in modified_variants.keys():
		var wt: Vector2i = k
		if wt.x >= base_wx and wt.x < base_wx + Chunk.SIZE and wt.y >= base_wy and wt.y < base_wy + Chunk.SIZE:
			chunk.set_variant(wt.x - base_wx, wt.y - base_wy, int(modified_variants[k]))
	light_engine.compute_chunk_light(chunk, world_gen, current_ambient_sky)
	chunks[cc] = chunk
	for off in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		var ncc: Vector2i = cc + (off as Vector2i)
		if chunks.has(ncc):
			(chunks[ncc] as Chunk).dirty_render = true
	return chunk


func ensure_chunks_around(world_pos: Vector2, radius_chunks: int = 2) -> void:
	var tx: int = floori(world_pos.x / float(TILE_SIZE))
	var ty: int = floori(world_pos.y / float(TILE_SIZE))
	var center: Vector2i = world_to_chunk(tx, ty)
	for dy in range(-radius_chunks, radius_chunks + 1):
		for dx in range(-radius_chunks, radius_chunks + 1):
			get_or_create_chunk(center + Vector2i(dx, dy))


func get_block_at(wx: int, wy: int) -> int:
	var cc: Vector2i = world_to_chunk(wx, wy)
	var lc: Vector2i = world_to_local(wx, wy)
	var chunk: Chunk = get_or_create_chunk(cc)
	return chunk.get_block(lc.x, lc.y)


func get_wall_at(wx: int, wy: int) -> int:
	var cc: Vector2i = world_to_chunk(wx, wy)
	var lc: Vector2i = world_to_local(wx, wy)
	var chunk: Chunk = get_or_create_chunk(cc)
	return chunk.get_wall(lc.x, lc.y)


func is_solid_at(wx: int, wy: int) -> bool:
	return data_loader.is_block_solid(get_block_at(wx, wy))


func is_platform_at(wx: int, wy: int) -> bool:
	return data_loader.is_block_platform(get_block_at(wx, wy))


func is_ladder_at(wx: int, wy: int) -> bool:
	return data_loader.is_block_ladder(get_block_at(wx, wy))


func set_block_at(wx: int, wy: int, block_id: int, record_delta: bool = true, variant: int = -1) -> void:
	var cc: Vector2i = world_to_chunk(wx, wy)
	var lc: Vector2i = world_to_local(wx, wy)
	var chunk: Chunk = get_or_create_chunk(cc)
	chunk.set_block(lc.x, lc.y, block_id)
	var wt: Vector2i = Vector2i(wx, wy)
	if block_id == 0:
		chunk.set_variant(lc.x, lc.y, 0)
		modified_variants.erase(wt)
	elif variant >= 0:
		var v: int = variant & 3
		chunk.set_variant(lc.x, lc.y, v)
		if record_delta:
			modified_variants[wt] = v
	else:
		chunk.set_variant(lc.x, lc.y, WorldGenerator.get_tile_variation(wx, wy, world_gen.seed_value))
		modified_variants.erase(wt)
	if record_delta:
		modified_blocks[wt] = block_id
	_dirty_border_neighbors(cc, lc)
	light_engine.compute_chunk_light(chunk, world_gen, current_ambient_sky)


func get_variant_at(wx: int, wy: int) -> int:
	var cc: Vector2i = world_to_chunk(wx, wy)
	var lc: Vector2i = world_to_local(wx, wy)
	var chunk: Chunk = get_or_create_chunk(cc)
	return chunk.get_variant(lc.x, lc.y)


func set_variant_at(wx: int, wy: int, variant: int, record_delta: bool = true) -> void:
	var cc: Vector2i = world_to_chunk(wx, wy)
	var lc: Vector2i = world_to_local(wx, wy)
	var chunk: Chunk = get_or_create_chunk(cc)
	var v: int = variant & 3
	chunk.set_variant(lc.x, lc.y, v)
	if record_delta:
		modified_variants[Vector2i(wx, wy)] = v


func _dirty_border_neighbors(cc: Vector2i, lc: Vector2i) -> void:
	if lc.x == 0 and chunks.has(cc + Vector2i(-1, 0)):
		(chunks[cc + Vector2i(-1, 0)] as Chunk).dirty_render = true
	if lc.x == Chunk.SIZE - 1 and chunks.has(cc + Vector2i(1, 0)):
		(chunks[cc + Vector2i(1, 0)] as Chunk).dirty_render = true
	if lc.y == 0 and chunks.has(cc + Vector2i(0, -1)):
		(chunks[cc + Vector2i(0, -1)] as Chunk).dirty_render = true
	if lc.y == Chunk.SIZE - 1 and chunks.has(cc + Vector2i(0, 1)):
		(chunks[cc + Vector2i(0, 1)] as Chunk).dirty_render = true


func set_wall_at(wx: int, wy: int, wall_id: int, record_delta: bool = true) -> void:
	var cc: Vector2i = world_to_chunk(wx, wy)
	var lc: Vector2i = world_to_local(wx, wy)
	var chunk: Chunk = get_or_create_chunk(cc)
	chunk.set_wall(lc.x, lc.y, wall_id)
	if record_delta:
		modified_walls[Vector2i(wx, wy)] = wall_id
	light_engine.compute_chunk_light(chunk, world_gen, current_ambient_sky)


func update_ambient_sky(sky_col: Color) -> void:
	var diff: float = absf(sky_col.r - current_ambient_sky.r) + absf(sky_col.g - current_ambient_sky.g) + absf(sky_col.b - current_ambient_sky.b)
	if diff <= 0.03:
		return
	current_ambient_sky = sky_col
	for cc_val in chunks.keys():
		var cc: Vector2i = cc_val
		if cc.y <= 1:
			var ch: Chunk = chunks[cc] as Chunk
			light_engine.compute_chunk_light(ch, world_gen, current_ambient_sky)


func get_spawn_world_pos() -> Vector2:
	var surf_y: int = world_gen.get_surface_y(0)
	return Vector2(8.0, float((surf_y - 4) * TILE_SIZE))


func serialize_deltas() -> Dictionary:
	var blocks_arr: Array = []
	for k in modified_blocks.keys():
		var wt: Vector2i = k
		blocks_arr.append([wt.x, wt.y, int(modified_blocks[k])])
	var walls_arr: Array = []
	for k in modified_walls.keys():
		var wt: Vector2i = k
		walls_arr.append([wt.x, wt.y, int(modified_walls[k])])
	var variants_arr: Array = []
	for k in modified_variants.keys():
		var wt: Vector2i = k
		variants_arr.append([wt.x, wt.y, int(modified_variants[k])])
	return {"blocks": blocks_arr, "walls": walls_arr, "variants": variants_arr}


func apply_deltas(payload: Dictionary) -> void:
	for entry in payload.get("blocks", []):
		set_block_at(int(entry[0]), int(entry[1]), int(entry[2]), true)
	for entry in payload.get("walls", []):
		set_wall_at(int(entry[0]), int(entry[1]), int(entry[2]), true)
	for entry in payload.get("variants", []):
		set_variant_at(int(entry[0]), int(entry[1]), int(entry[2]), true)
