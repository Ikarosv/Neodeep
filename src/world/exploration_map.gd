class_name ExplorationMap
extends RefCounted

## Compact per-chunk exploration memory (64 bytes per chunk = 8x8 cells of 4x4 tiles).
## Cell value 0 = UNDISCOVERED (fog of war); 1..25 = discovered palette color.
## Only reveals cells inside the player's camera view AND lit (or within 4 tiles of player).
## NEVER triggers world generation. Separate storage for planet & moon (MAX 512 chunks).

const CELLS_PER_AXIS: int = 8
const CELL_BYTES: int = 64 # 8x8 bytes per chunk
const TILE_STEP: int = 4   # 32 / 8 = 4 tiles per cell
const MAX_CACHED_CHUNKS: int = 512

static var PALETTE: Array[Color] = [
	Color(0.025, 0.035, 0.068, 0.0), # 0: undiscovered fog
	Color(0.24, 0.72, 0.30, 1.0),    # 1: grass (rich sunlit emerald)
	Color(0.50, 0.32, 0.19, 1.0),    # 2: dirt (warm loam)
	Color(0.49, 0.53, 0.60, 1.0),    # 3: stone (cool slate)
	Color(0.22, 0.25, 0.33, 1.0),    # 4: deepstone (abyssal slate)
	Color(0.54, 0.35, 0.17, 1.0),    # 5: wood (oak)
	Color(0.16, 0.50, 0.23, 1.0),    # 6: leaves (canopy)
	Color(0.08, 0.90, 0.98, 1.0),    # 7: neo_crystal / crystal_stone
	Color(0.91, 0.79, 0.44, 1.0),    # 8: sand (golden dune)
	Color(0.76, 0.54, 0.30, 1.0),    # 9: sandstone
	Color(0.92, 0.96, 1.00, 1.0),    # 10: snow (bright frost)
	Color(0.44, 0.78, 0.98, 1.0),    # 11: ice (glacier blue)
	Color(0.15, 0.58, 0.26, 1.0),    # 12: jungle_grass (deep jade)
	Color(0.36, 0.25, 0.18, 1.0),    # 13: mud (rich peat)
	Color(0.88, 0.92, 0.98, 1.0),    # 14: cloud
	Color(0.50, 0.62, 0.75, 1.0),    # 15: sky_stone
	Color(0.28, 0.17, 0.21, 1.0),    # 16: volcanic_stone
	Color(1.00, 0.38, 0.08, 1.0),    # 17: magma_block / core_barrier
	Color(0.68, 0.71, 0.77, 1.0),    # 18: lunar_regolith
	Color(0.35, 0.39, 0.46, 1.0),    # 19: lunar_basalt
	Color(0.62, 0.90, 1.00, 1.0),    # 20: lunar_ore
	Color(0.66, 0.30, 0.94, 1.0),    # 21: abyss_crystal
	Color(0.85, 0.50, 0.22, 1.0),    # 22: copper_ore
	Color(0.74, 0.79, 0.86, 1.0),    # 23: iron_ore
	Color(0.12, 0.15, 0.23, 1.0),    # 24: explored cavern/wall
	Color(0.08, 0.13, 0.24, 1.0)     # 25: explored open sky
]

var planet_cells: Dictionary = {} # Vector2i -> PackedByteArray (64 bytes)
var moon_cells: Dictionary = {} # Vector2i -> PackedByteArray (64 bytes)
var _planet_order: Array[Vector2i] = []
var _moon_order: Array[Vector2i] = []
var revision: int = 0
var _code_to_pal: Dictionary = {}


func _init() -> void:
	_code_to_pal = {
		"grass": 1, "dirt": 2, "wood_planks": 2, "stone": 3, "stone_brick": 3,
		"deepstone": 4, "core_barrier": 17, "wood": 5, "leaves": 6,
		"neo_crystal": 7, "crystal_stone": 7, "sand": 8, "sandstone": 9,
		"snow": 10, "ice": 11, "jungle_grass": 12, "mud": 13, "cloud": 14,
		"sky_stone": 15, "volcanic_stone": 16, "magma_block": 17,
		"lunar_regolith": 18, "lunar_basalt": 19, "lunar_ore": 20,
		"abyss_crystal": 21, "copper_ore": 22, "iron_ore": 23
	}


func clear() -> void:
	planet_cells.clear()
	moon_cells.clear()
	_planet_order.clear()
	_moon_order.clear()
	revision += 1


func get_active_dict(body_id: String) -> Dictionary:
	return moon_cells if body_id == "moon" else planet_cells


func reveal_in_view(player_pos: Vector2, view_rect: Rect2, chunk_mgr: ChunkManager) -> bool:
	if chunk_mgr == null:
		return false
	var chunk_px: float = float(Chunk.SIZE * 16)
	var min_cx: int = floori(view_rect.position.x / chunk_px)
	var max_cx: int = floori((view_rect.position.x + view_rect.size.x) / chunk_px)
	var min_cy: int = floori(view_rect.position.y / chunk_px)
	var max_cy: int = floori((view_rect.position.y + view_rect.size.y) / chunk_px)
	var changed: bool = false
	var topo: WorldTopology = chunk_mgr.get_active_topology()
	var body_id: String = chunk_mgr.active_body
	var dict_ref: Dictionary = get_active_dict(body_id)
	var order_ref: Array[Vector2i] = _moon_order if body_id == "moon" else _planet_order

	for cy in range(min_cy, max_cy + 1):
		for cx in range(min_cx, max_cx + 1):
			var canon: Vector2i = chunk_mgr.canonical_chunk(Vector2i(cx, cy))
			if not chunk_mgr.chunks.has(canon):
				continue
			var ch: Chunk = chunk_mgr.chunks[canon] as Chunk
			var buf: PackedByteArray
			if dict_ref.has(canon):
				buf = dict_ref[canon] as PackedByteArray
			else:
				buf = PackedByteArray()
				buf.resize(CELL_BYTES)
				buf.fill(0)

			var chunk_changed: bool = false
			var base_disp_x: float = float(cx * Chunk.SIZE) * 16.0
			var base_disp_y: float = float(cy * Chunk.SIZE) * 16.0
			for cell_y in range(CELLS_PER_AXIS):
				for cell_x in range(CELLS_PER_AXIS):
					var c_idx: int = cell_y * CELLS_PER_AXIS + cell_x
					if buf[c_idx] != 0:
						continue
					var cell_center: Vector2 = Vector2(
						base_disp_x + (float(cell_x * TILE_STEP) + 2.0) * 16.0,
						base_disp_y + (float(cell_y * TILE_STEP) + 2.0) * 16.0
					)
					if not view_rect.has_point(cell_center):
						continue
					var dist_tiles: float = (topo.periodic_distance(player_pos, cell_center) if topo != null else player_pos.distance_to(cell_center)) / 16.0
					var lit: bool = false
					if dist_tiles <= 4.5:
						lit = true
					else:
						var s_lx: int = cell_x * TILE_STEP + 1
						var s_ly: int = cell_y * TILE_STEP + 1
						var l_i: int = Chunk.idx(s_lx, s_ly)
						if ch.light_r[l_i] > 14 or ch.light_g[l_i] > 14 or ch.light_b[l_i] > 14:
							lit = true
					if not lit:
						continue
					buf[c_idx] = _sample_cell(ch, cell_x, cell_y, chunk_mgr.data_loader)
					chunk_changed = true

			if chunk_changed:
				if not dict_ref.has(canon):
					order_ref.append(canon)
					while order_ref.size() > MAX_CACHED_CHUNKS:
						var ev: Vector2i = order_ref.pop_front()
						dict_ref.erase(ev)
				dict_ref[canon] = buf
				changed = true

	if changed:
		revision += 1
	return changed


func reveal_around(world_pos: Vector2, chunk_mgr: ChunkManager, radius_chunks: int = 1) -> bool:
	# Kept for compatibility with tests/callers: reveals using tight radius box around player
	var half: float = float(maxi(1, radius_chunks)) * 128.0
	return reveal_in_view(world_pos, Rect2(world_pos - Vector2(half, half), Vector2(half * 2.0, half * 2.0)), chunk_mgr)


func refresh_chunk(canon_cc: Vector2i, chunk_mgr: ChunkManager) -> void:
	if chunk_mgr == null or not chunk_mgr.chunks.has(canon_cc):
		return
	var dict_ref: Dictionary = get_active_dict(chunk_mgr.active_body)
	if not dict_ref.has(canon_cc):
		return
	var buf: PackedByteArray = dict_ref[canon_cc] as PackedByteArray
	var ch: Chunk = chunk_mgr.chunks[canon_cc] as Chunk
	for cy in range(CELLS_PER_AXIS):
		for cx in range(CELLS_PER_AXIS):
			var c_idx: int = cy * CELLS_PER_AXIS + cx
			if buf[c_idx] != 0:
				buf[c_idx] = _sample_cell(ch, cx, cy, chunk_mgr.data_loader)
	dict_ref[canon_cc] = buf
	revision += 1


func _sample_cell(ch: Chunk, cx: int, cy: int, data_loader: DataLoader) -> int:
	# Surface-priority majority vote across 4x4 tiles for crisp map silhouettes.
	var counts: Dictionary = {}
	var best_priority_pal: int = 0
	var best_solid_pal: int = 0
	var best_solid_cnt: int = 0
	var has_wall: bool = false
	for sy in range(TILE_STEP):
		for sx in range(TILE_STEP):
			var lx: int = cx * TILE_STEP + sx
			var ly: int = cy * TILE_STEP + sy
			var b: int = ch.get_block(lx, ly)
			if b != 0 and data_loader != null:
				var code: String = str(data_loader.get_block(b).get("code", ""))
				var pal_i: int = int(_code_to_pal.get(code, 3))
				# Surface caps & glowing ores/crystals stand out cleanly
				if pal_i in [1, 7, 8, 10, 12, 17, 20, 21, 22, 23]:
					best_priority_pal = pal_i
				if data_loader.is_block_solid(b):
					var c_new: int = int(counts.get(pal_i, 0)) + 1
					counts[pal_i] = c_new
					if c_new > best_solid_cnt:
						best_solid_cnt = c_new
						best_solid_pal = pal_i
			elif not has_wall and ch.get_wall(lx, ly) != 0:
				has_wall = true
	if best_priority_pal != 0:
		return best_priority_pal
	if best_solid_pal != 0:
		return best_solid_pal
	if has_wall:
		return 24
	return 25


func get_discovered_count(body_id: String) -> int:
	return get_active_dict(body_id).size()


func to_save_dict() -> Dictionary:
	return {
		"planet": _encode_dict(planet_cells),
		"moon": _encode_dict(moon_cells)
	}


func from_save_dict(d: Dictionary) -> void:
	planet_cells.clear()
	moon_cells.clear()
	_planet_order.clear()
	_moon_order.clear()
	if typeof(d) != TYPE_DICTIONARY:
		return
	_decode_dict(d.get("planet", {}), planet_cells, _planet_order)
	_decode_dict(d.get("moon", {}), moon_cells, _moon_order)
	revision += 1


func _encode_dict(src: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k in src.keys():
		var cc: Vector2i = k
		var buf: PackedByteArray = src[k] as PackedByteArray
		out["%d,%d" % [cc.x, cc.y]] = Marshalls.raw_to_base64(buf)
	return out


func _decode_dict(src: Variant, dst: Dictionary, order_dst: Array[Vector2i]) -> void:
	if typeof(src) != TYPE_DICTIONARY:
		return
	for key_val in (src as Dictionary).keys():
		var parts: PackedStringArray = str(key_val).split(",")
		if parts.size() != 2:
			continue
		var cc: Vector2i = Vector2i(int(parts[0]), int(parts[1]))
		var raw: PackedByteArray = Marshalls.base64_to_raw(str((src as Dictionary)[key_val]))
		if raw.size() == CELL_BYTES:
			dst[cc] = raw
			order_dst.append(cc)
