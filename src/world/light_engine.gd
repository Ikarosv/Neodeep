class_name LightEngine
extends RefCounted

## Colored 2D tile light propagation with cached sky_light + emissive block_light.
## Supports cross-chunk border continuity (top/bottom/left/right loaded neighbors)
## and exact analytical fallback on unloaded chunk tops (fixes wy == surf_y black seams).
## Solar light penetrates ~6 solid blocks (decay=40 per solid tile) then falls to pure black (0).

const SOLAR_SOLID_DECAY: int = 40 # 255 -> 215 -> 175 -> 135 -> 95 -> 55 -> 15 -> 0 (~6 solid blocks)
const SOLAR_AIR_DECAY: int = 16
const EMISSIVE_AIR_DECAY: int = 20
const EMISSIVE_SOLID_DECAY: int = 38
const MOON_SKY_R: int = 175
const MOON_SKY_G: int = 185
const MOON_SKY_B: int = 210

var data_loader: DataLoader


func _init(p_data: DataLoader) -> void:
	data_loader = p_data


func compute_chunk_light(
	chunk: Chunk,
	world_gen: WorldGenerator,
	ambient_sky: Color = Color(0.95, 0.97, 1.0, 1.0),
	chunk_mgr: ChunkManager = null
) -> void:
	var sky_buf: PackedInt32Array = PackedInt32Array()
	var br_buf: PackedInt32Array = PackedInt32Array()
	var bg_buf: PackedInt32Array = PackedInt32Array()
	var bb_buf: PackedInt32Array = PackedInt32Array()
	sky_buf.resize(Chunk.TILE_COUNT)
	br_buf.resize(Chunk.TILE_COUNT)
	bg_buf.resize(Chunk.TILE_COUNT)
	bb_buf.resize(Chunk.TILE_COUNT)
	sky_buf.fill(0)
	br_buf.fill(0)
	bg_buf.fill(0)
	bb_buf.fill(0)

	var sky_queue: Array[int] = []
	var em_queue: Array[int] = []
	var base_wx: int = chunk.coords.x * Chunk.SIZE
	var base_wy: int = chunk.coords.y * Chunk.SIZE
	var is_moon_body: bool = (world_gen is ExperimentalWorldGenerator) and (world_gen as ExperimentalWorldGenerator).body_id == "moon"

	# Look up already-loaded neighbor chunks (never triggers new generation)
	var ch_up: Chunk = _get_loaded_neighbor(chunk_mgr, chunk.coords + Vector2i(0, -1))
	var ch_dn: Chunk = _get_loaded_neighbor(chunk_mgr, chunk.coords + Vector2i(0, 1))
	var ch_lt: Chunk = _get_loaded_neighbor(chunk_mgr, chunk.coords + Vector2i(-1, 0))
	var ch_rt: Chunk = _get_loaded_neighbor(chunk_mgr, chunk.coords + Vector2i(1, 0))

	# 1) Seed direct sky exposure column-by-column + exact analytical fallback at wy == surf_y
	for lx in range(Chunk.SIZE):
		var wx: int = base_wx + lx
		var surf_y: int = world_gen.get_surface_y(wx)
		var column_open: bool = true

		if base_wy >= surf_y:
			column_open = false
			var top_idx: int = Chunk.idx(lx, 0)
			var top_solid: bool = data_loader.is_block_solid(chunk.blocks[top_idx])
			# Use upper neighbor if loaded; otherwise analytically seed from surf_y (incl. base_wy == surf_y!)
			if ch_up != null:
				var up_idx: int = Chunk.idx(lx, Chunk.SIZE - 1)
				var up_sky: int = ch_up.sky_light[up_idx]
				var decay_up: int = SOLAR_SOLID_DECAY if top_solid else SOLAR_AIR_DECAY
				var seeded_up: int = up_sky - decay_up
				if seeded_up > sky_buf[top_idx]:
					sky_buf[top_idx] = seeded_up
					sky_queue.append(top_idx)
				if not top_solid and up_sky == 255 and chunk.walls[top_idx] == 0:
					column_open = true
			else:
				var dist_below_surf: int = base_wy - surf_y
				if top_solid:
					# Air is at surf_y - 1 -> solid steps to reach base_wy = dist_below_surf + 1
					var solid_steps: int = dist_below_surf + 1
					if solid_steps <= 6:
						var s_val: int = maxi(0, 255 - solid_steps * SOLAR_SOLID_DECAY)
						if s_val > sky_buf[top_idx]:
							sky_buf[top_idx] = s_val
							sky_queue.append(top_idx)
				elif dist_below_surf <= 1 and chunk.walls[top_idx] == 0:
					sky_buf[top_idx] = 255
					sky_queue.append(top_idx)
					column_open = true
		else:
			# Chunk starts above surface; if upper neighbor is loaded and closed, respect it
			if ch_up != null:
				var up_sky2: int = ch_up.sky_light[Chunk.idx(lx, Chunk.SIZE - 1)]
				if up_sky2 < 255:
					column_open = false
					var top_i2: int = Chunk.idx(lx, 0)
					var dec2: int = SOLAR_SOLID_DECAY if data_loader.is_block_solid(chunk.blocks[top_i2]) else SOLAR_AIR_DECAY
					var seed2: int = up_sky2 - dec2
					if seed2 > sky_buf[top_i2]:
						sky_buf[top_i2] = seed2
						sky_queue.append(top_i2)

		for ly in range(Chunk.SIZE):
			var idx: int = Chunk.idx(lx, ly)
			var bid: int = chunk.blocks[idx]
			var wid: int = chunk.walls[idx]
			var wy: int = base_wy + ly
			var solid: bool = data_loader.is_block_solid(bid)

			if solid:
				column_open = false
			elif wid == 0 and (column_open or wy < surf_y):
				if 255 > sky_buf[idx]:
					sky_buf[idx] = 255
					sky_queue.append(idx)

			# Emissive blocks (torches, furnaces, neo-crystals, magma, lunar ore, etc.)
			var bdef: Dictionary = data_loader.get_block(bid)
			var lc: Variant = bdef.get("light_color", null)
			if typeof(lc) == TYPE_ARRAY and lc.size() == 3:
				var lrad_s: float = maxf(4.0, float(bdef.get("light_radius", 8.0)))
				var r_scale: float = clampf(lrad_s / 8.0, 0.78, 1.15)
				var er: int = clampi(int(float(lc[0]) * 255.0 * r_scale), 0, 255)
				var eg: int = clampi(int(float(lc[1]) * 255.0 * r_scale), 0, 255)
				var eb: int = clampi(int(float(lc[2]) * 255.0 * r_scale), 0, 255)
				if er > br_buf[idx]:
					br_buf[idx] = er
				if eg > bg_buf[idx]:
					bg_buf[idx] = eg
				if eb > bb_buf[idx]:
					bb_buf[idx] = eb
				em_queue.append(idx)

	# 1b) Seed cross-chunk border continuity from already-loaded neighbors (eliminates seam shadows!)
	if ch_up != null:
		for lx in range(Chunk.SIZE):
			_seed_from_neighbor(chunk, ch_up, Chunk.idx(lx, Chunk.SIZE - 1), Chunk.idx(lx, 0), sky_buf, br_buf, bg_buf, bb_buf, sky_queue, em_queue)
	if ch_dn != null:
		for lx in range(Chunk.SIZE):
			_seed_from_neighbor(chunk, ch_dn, Chunk.idx(lx, 0), Chunk.idx(lx, Chunk.SIZE - 1), sky_buf, br_buf, bg_buf, bb_buf, sky_queue, em_queue)
	if ch_lt != null:
		for ly in range(Chunk.SIZE):
			_seed_from_neighbor(chunk, ch_lt, Chunk.idx(Chunk.SIZE - 1, ly), Chunk.idx(0, ly), sky_buf, br_buf, bg_buf, bb_buf, sky_queue, em_queue)
	if ch_rt != null:
		for ly in range(Chunk.SIZE):
			_seed_from_neighbor(chunk, ch_rt, Chunk.idx(0, ly), Chunk.idx(Chunk.SIZE - 1, ly), sky_buf, br_buf, bg_buf, bb_buf, sky_queue, em_queue)

	# 2) BFS for solar sky_light (pure black beyond ~6 solid blocks)
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var head: int = 0
	while head < sky_queue.size():
		var cur: int = sky_queue[head]
		head += 1
		var cx: int = cur % Chunk.SIZE
		var cy: int = cur / Chunk.SIZE
		var cs: int = sky_buf[cur]
		for d in dirs:
			var nx: int = cx + d.x
			var ny: int = cy + d.y
			if nx < 0 or nx >= Chunk.SIZE or ny < 0 or ny >= Chunk.SIZE:
				continue
			var nidx: int = Chunk.idx(nx, ny)
			var n_solid: bool = data_loader.is_block_solid(chunk.blocks[nidx])
			var decay: int = SOLAR_SOLID_DECAY if n_solid else SOLAR_AIR_DECAY
			var ns: int = cs - decay
			if ns > sky_buf[nidx]:
				sky_buf[nidx] = ns
				if ns > SOLAR_AIR_DECAY:
					sky_queue.append(nidx)

	# 3) BFS for emissive block light (smooth consistent decay — fixes crystal cutoff bug!)
	var e_head: int = 0
	while e_head < em_queue.size():
		var cur_e: int = em_queue[e_head]
		e_head += 1
		var ex: int = cur_e % Chunk.SIZE
		var ey: int = cur_e / Chunk.SIZE
		var cr: int = br_buf[cur_e]
		var cg: int = bg_buf[cur_e]
		var cb: int = bb_buf[cur_e]
		for d in dirs:
			var nx: int = ex + d.x
			var ny: int = ey + d.y
			if nx < 0 or nx >= Chunk.SIZE or ny < 0 or ny >= Chunk.SIZE:
				continue
			var nidx: int = Chunk.idx(nx, ny)
			var solid: bool = data_loader.is_block_solid(chunk.blocks[nidx])
			var decay_e: int = EMISSIVE_SOLID_DECAY if solid else EMISSIVE_AIR_DECAY
			var nr: int = maxi(0, cr - decay_e)
			var ng: int = maxi(0, cg - decay_e)
			var nb: int = maxi(0, cb - decay_e)
			var changed: bool = false
			if nr > br_buf[nidx]:
				br_buf[nidx] = nr
				changed = true
			if ng > bg_buf[nidx]:
				bg_buf[nidx] = ng
				changed = true
			if nb > bb_buf[nidx]:
				bb_buf[nidx] = nb
				changed = true
			if changed and (nr > 18 or ng > 18 or nb > 18):
				em_queue.append(nidx)

	# 4) Persist static channels & fast-blend current ambient sky
	for i in range(Chunk.TILE_COUNT):
		chunk.sky_light[i] = clampi(sky_buf[i], 0, 255)
		chunk.block_r[i] = clampi(br_buf[i], 0, 255)
		chunk.block_g[i] = clampi(bg_buf[i], 0, 255)
		chunk.block_b[i] = clampi(bb_buf[i], 0, 255)

	apply_ambient_sky(chunk, ambient_sky, is_moon_body)
	chunk.dirty_light = false


func _get_loaded_neighbor(chunk_mgr: ChunkManager, raw_cc: Vector2i) -> Chunk:
	if chunk_mgr == null:
		return null
	var canon: Vector2i = chunk_mgr.canonical_chunk(raw_cc)
	if chunk_mgr.chunks.has(canon):
		return chunk_mgr.chunks[canon] as Chunk
	return null


func _seed_from_neighbor(
	chunk: Chunk,
	nb: Chunk,
	nb_idx: int,
	dst_idx: int,
	sky_buf: PackedInt32Array,
	br_buf: PackedInt32Array,
	bg_buf: PackedInt32Array,
	bb_buf: PackedInt32Array,
	sky_queue: Array[int],
	em_queue: Array[int]
) -> void:
	var solid: bool = data_loader.is_block_solid(chunk.blocks[dst_idx])
	var s_decay: int = SOLAR_SOLID_DECAY if solid else SOLAR_AIR_DECAY
	var ns: int = int(nb.sky_light[nb_idx]) - s_decay
	if ns > sky_buf[dst_idx]:
		sky_buf[dst_idx] = ns
		if ns > SOLAR_AIR_DECAY:
			sky_queue.append(dst_idx)

	var e_decay: int = 38 if solid else 22
	var nr: int = int(nb.block_r[nb_idx]) - e_decay
	var ng: int = int(nb.block_g[nb_idx]) - e_decay
	var nb_c: int = int(nb.block_b[nb_idx]) - e_decay
	var changed: bool = false
	if nr > br_buf[dst_idx]:
		br_buf[dst_idx] = nr
		changed = true
	if ng > bg_buf[dst_idx]:
		bg_buf[dst_idx] = ng
		changed = true
	if nb_c > bb_buf[dst_idx]:
		bb_buf[dst_idx] = nb_c
		changed = true
	if changed and (nr > 20 or ng > 20 or nb_c > 20):
		em_queue.append(dst_idx)


static func apply_ambient_sky(chunk: Chunk, ambient_sky: Color, is_moon_body: bool = false) -> void:
	if chunk == null:
		return
	var sr: int = MOON_SKY_R if is_moon_body else clampi(int(ambient_sky.r * 255.0), 0, 255)
	var sg: int = MOON_SKY_G if is_moon_body else clampi(int(ambient_sky.g * 255.0), 0, 255)
	var sb: int = MOON_SKY_B if is_moon_body else clampi(int(ambient_sky.b * 255.0), 0, 255)
	var sky_arr: PackedByteArray = chunk.sky_light
	var br_arr: PackedByteArray = chunk.block_r
	var bg_arr: PackedByteArray = chunk.block_g
	var bb_arr: PackedByteArray = chunk.block_b
	var lr_arr: PackedByteArray = chunk.light_r
	var lg_arr: PackedByteArray = chunk.light_g
	var lb_arr: PackedByteArray = chunk.light_b

	for i in range(Chunk.TILE_COUNT):
		var s: int = sky_arr[i]
		var r_sky: int = (s * sr) >> 8
		var g_sky: int = (s * sg) >> 8
		var b_sky: int = (s * sb) >> 8
		var br: int = br_arr[i]
		var bg: int = bg_arr[i]
		var bb: int = bb_arr[i]
		lr_arr[i] = r_sky if r_sky > br else br
		lg_arr[i] = g_sky if g_sky > bg else bg
		lb_arr[i] = b_sky if b_sky > bb else bb
	chunk.light_version += 1
