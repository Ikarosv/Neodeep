class_name LightEngine
extends RefCounted

## Colored 2D tile light propagation (sunlight + amber torches + cyan Neo-Crystals).

var data_loader: DataLoader


func _init(p_data: DataLoader) -> void:
	data_loader = p_data


func compute_chunk_light(chunk: Chunk, world_gen: WorldGenerator, ambient_sky: Color = Color(0.95, 0.97, 1.0, 1.0)) -> void:
	var r_buf: PackedInt32Array = PackedInt32Array()
	var g_buf: PackedInt32Array = PackedInt32Array()
	var b_buf: PackedInt32Array = PackedInt32Array()
	r_buf.resize(Chunk.TILE_COUNT)
	g_buf.resize(Chunk.TILE_COUNT)
	b_buf.resize(Chunk.TILE_COUNT)
	r_buf.fill(8)
	g_buf.fill(8)
	b_buf.fill(14)

	var queue: Array[int] = []
	var base_wx: int = chunk.coords.x * Chunk.SIZE
	var base_wy: int = chunk.coords.y * Chunk.SIZE

	var sky_r: int = int(ambient_sky.r * 255.0)
	var sky_g: int = int(ambient_sky.g * 255.0)
	var sky_b: int = int(ambient_sky.b * 255.0)

	for ly in range(Chunk.SIZE):
		for lx in range(Chunk.SIZE):
			var idx: int = Chunk.idx(lx, ly)
			var bid: int = chunk.blocks[idx]
			var wid: int = chunk.walls[idx]
			var wx: int = base_wx + lx
			var wy: int = base_wy + ly
			var surf_y: int = world_gen.get_surface_y(wx)

			# Sky light enters open/non-solid tiles above surface without background walls
			if not data_loader.is_block_solid(bid) and wid == 0 and wy <= surf_y + 1:
				r_buf[idx] = maxi(r_buf[idx], sky_r)
				g_buf[idx] = maxi(g_buf[idx], sky_g)
				b_buf[idx] = maxi(b_buf[idx], sky_b)
				queue.append(idx)

			# Emissive blocks (Torches, Neo-Crystals)
			var bdef: Dictionary = data_loader.get_block(bid)
			var lc: Variant = bdef.get("light_color", null)
			if typeof(lc) == TYPE_ARRAY and lc.size() == 3:
				var er: int = int(float(lc[0]) * 255.0)
				var eg: int = int(float(lc[1]) * 255.0)
				var eb: int = int(float(lc[2]) * 255.0)
				r_buf[idx] = maxi(r_buf[idx], er)
				g_buf[idx] = maxi(g_buf[idx], eg)
				b_buf[idx] = maxi(b_buf[idx], eb)
				queue.append(idx)

	var head: int = 0
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		var cx: int = cur % Chunk.SIZE
		var cy: int = cur / Chunk.SIZE
		var cr: int = r_buf[cur]
		var cg: int = g_buf[cur]
		var cb: int = b_buf[cur]

		for d in dirs:
			var nx: int = cx + d.x
			var ny: int = cy + d.y
			if nx < 0 or nx >= Chunk.SIZE or ny < 0 or ny >= Chunk.SIZE:
				continue
			var nidx: int = Chunk.idx(nx, ny)
			var solid: bool = data_loader.is_block_solid(chunk.blocks[nidx])
			var decay: int = 44 if solid else 22
			var nr: int = maxi(0, cr - decay)
			var ng: int = maxi(0, cg - decay)
			var nb: int = maxi(0, cb - decay)
			var changed: bool = false
			if nr > r_buf[nidx]:
				r_buf[nidx] = nr
				changed = true
			if ng > g_buf[nidx]:
				g_buf[nidx] = ng
				changed = true
			if nb > b_buf[nidx]:
				b_buf[nidx] = nb
				changed = true
			if changed and (nr > 24 or ng > 24 or nb > 24):
				queue.append(nidx)

	for i in range(Chunk.TILE_COUNT):
		chunk.light_r[i] = clampi(r_buf[i], 0, 255)
		chunk.light_g[i] = clampi(g_buf[i], 0, 255)
		chunk.light_b[i] = clampi(b_buf[i], 0, 255)
	chunk.light_version += 1
	chunk.dirty_light = false
