class_name ExperimentalWorldGenerator
extends WorldGenerator

## Periodic/infinite procedural generator supporting 6 surface biomes, sky, hell, and Moon.

var body_id: String = "planet"
var topology: WorldTopology
var biome_ctx: BiomeContext

var _detail_noise: FastNoiseLite
var _cave_noise_3d: FastNoiseLite
var _cave_tunnel_a: FastNoiseLite
var _cave_tunnel_b: FastNoiseLite
var _cave_chamber_noise: FastNoiseLite
var _ore_noise_3d: FastNoiseLite
var _island_noise: FastNoiseLite

var _id_sand: int = 28
var _id_sandstone: int = 29
var _id_snow: int = 30
var _id_ice: int = 31
var _id_jungle_grass: int = 32
var _id_mud: int = 33
var _id_cloud: int = 34
var _id_sky_stone: int = 35
var _id_volcanic_stone: int = 36
var _id_magma: int = 37
var _id_lunar_regolith: int = 38
var _id_lunar_basalt: int = 39
var _id_lunar_ore: int = 40
var _id_core_barrier: int = 41

var _layer_thresholds: Dictionary = {}
var _surface_y_cache: Dictionary = {} # wrapped wx -> int
const SURFACE_CACHE_MAX: int = 4096


func _init(
	p_seed: int,
	p_data: DataLoader,
	p_topology: WorldTopology,
	p_biome_ctx: BiomeContext = null,
	p_body_id: String = "planet"
) -> void:
	topology = p_topology
	body_id = p_body_id
	biome_ctx = p_biome_ctx if p_biome_ctx != null else BiomeContext.new(p_seed, p_topology, p_data)
	super(p_seed, p_data, false)
	_layer_thresholds = biome_ctx.get_vertical_layer_thresholds()
	_cache_exp_block_ids()
	_setup_exp_noises()


func _cache_exp_block_ids() -> void:
	if data_loader == null:
		return
	_id_sand = data_loader.get_block_id("sand")
	_id_sandstone = data_loader.get_block_id("sandstone")
	_id_snow = data_loader.get_block_id("snow")
	_id_ice = data_loader.get_block_id("ice")
	_id_jungle_grass = data_loader.get_block_id("jungle_grass")
	_id_mud = data_loader.get_block_id("mud")
	_id_cloud = data_loader.get_block_id("cloud")
	_id_sky_stone = data_loader.get_block_id("sky_stone")
	_id_volcanic_stone = data_loader.get_block_id("volcanic_stone")
	_id_magma = data_loader.get_block_id("magma_block")
	_id_lunar_regolith = data_loader.get_block_id("lunar_regolith")
	_id_lunar_basalt = data_loader.get_block_id("lunar_basalt")
	_id_lunar_ore = data_loader.get_block_id("lunar_ore")
	_id_core_barrier = data_loader.get_block_id("core_barrier")


func _setup_exp_noises() -> void:
	_detail_noise = FastNoiseLite.new()
	_detail_noise.seed = seed_value + (901 if body_id == "moon" else 17)
	_detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_detail_noise.frequency = 1.0

	_cave_noise_3d = FastNoiseLite.new()
	_cave_noise_3d.seed = seed_value + (1907 if body_id == "moon" else 101)
	_cave_noise_3d.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_cave_noise_3d.frequency = 1.0

	_cave_tunnel_a = FastNoiseLite.new()
	_cave_tunnel_a.seed = seed_value + 1151
	_cave_tunnel_a.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_cave_tunnel_a.frequency = 1.0

	_cave_tunnel_b = FastNoiseLite.new()
	_cave_tunnel_b.seed = seed_value + 1579
	_cave_tunnel_b.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_cave_tunnel_b.frequency = 1.0

	_cave_chamber_noise = FastNoiseLite.new()
	_cave_chamber_noise.seed = seed_value + 2113
	_cave_chamber_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_cave_chamber_noise.frequency = 1.0

	_ore_noise_3d = FastNoiseLite.new()
	_ore_noise_3d.seed = seed_value + (2909 if body_id == "moon" else 313)
	_ore_noise_3d.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_ore_noise_3d.frequency = 1.0

	_island_noise = FastNoiseLite.new()
	_island_noise.seed = seed_value + 4099
	_island_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_island_noise.frequency = 1.0


func get_surface_y(wx: int) -> int:
	var cwx: int = topology.wrap_tile_x(wx)
	if _surface_y_cache.has(cwx):
		return int(_surface_y_cache[cwx])
	var y_val: int = _compute_moon_surface_y(cwx) if body_id == "moon" else _compute_planet_surface_y(cwx)
	if _surface_y_cache.size() >= SURFACE_CACHE_MAX:
		_surface_y_cache.clear()
	_surface_y_cache[cwx] = y_val
	return y_val


func _compute_moon_surface_y(cwx: int) -> int:
	var base: float = topology.sample_periodic_1d(_detail_noise, float(cwx), 0.018) * 7.0
	# Deterministic periodic craters
	var crater_dip: float = 0.0
	var spacing: int = 96
	var center_cell: int = int(floor(float(cwx) / float(spacing)))
	for off in [-1, 0, 1]:
		var cell: int = posmod(center_cell + off, maxi(1, topology.width_tiles / spacing))
		var h: int = _hash_int(cell, seed_value + 5501)
		if (h & 1) == 0:
			var cx: int = cell * spacing + (abs(h >> 2) % (spacing - 24)) + 12
			var rad: float = 8.0 + float(abs(h >> 8) % 10)
			var dx: float = float(abs(topology.shortest_tile_dx(cx, cwx)))
			if dx < rad:
				var u: float = dx / rad
				crater_dip += (1.0 - u * u) * 7.0
			elif dx < rad * 1.25:
				var rim: float = 1.0 - (dx - rad) / (rad * 0.25)
				crater_dip -= rim * 2.0
	return int(round(2.0 + base + crater_dip))


func _family_elev_amp(fam: String) -> Vector2:
	if fam == "desert":
		return Vector2(1.0, 5.0)
	if fam == "plains":
		return Vector2(0.0, 3.0)
	if fam == "forest":
		return Vector2(-1.0, 5.5)
	if fam == "jungle":
		return Vector2(-1.0, 7.0)
	if fam == "mountain":
		return Vector2(-10.0, 10.0)
	if fam == "snow":
		return Vector2(-14.0, 11.0)
	return Vector2(0.0, 5.0)


func _compute_planet_surface_y(cwx: int) -> int:
	var w_safe: float = biome_ctx.get_spawn_safety_weight(cwx)
	var detail: float = topology.sample_periodic_1d(_detail_noise, float(cwx), 0.025)
	if w_safe >= 0.99:
		return int(round(detail * 3.0)) + 2

	var blend: Dictionary = biome_ctx.get_surface_blend(cwx)
	var p_ea: Vector2 = _family_elev_amp(str(blend["primary"]))
	var s_ea: Vector2 = _family_elev_amp(str(blend["secondary"]))
	var bt: float = float(blend["blend_t"])
	var elev: float = lerpf(p_ea.x, s_ea.x, bt)
	var amp: float = lerpf(p_ea.y, s_ea.y, bt)

	var target: float = 2.0 + elev + detail * amp
	var safe_y: float = 2.0 + detail * 3.0
	return int(round(lerpf(target, safe_y, w_safe)))


func get_biome_context_at(wx: int, wy: int) -> Dictionary:
	var cwx: int = topology.wrap_tile_x(wx)
	return biome_ctx.query(cwx, wy, get_surface_y(cwx))


func get_biome_at_world(wx: int, wy: int) -> String:
	var ctx: Dictionary = get_biome_context_at(wx, wy)
	return str(ctx.get("key", "surface:forest"))


func get_biome_name_at(wx: int, wy: int) -> String:
	var ctx: Dictionary = get_biome_context_at(wx, wy)
	return str(ctx.get("display_name", "Superfície: Floresta"))


func generate_chunk(chunk_coords: Vector2i) -> Chunk:
	var canon_cx: int = topology.wrap_chunk_x(chunk_coords.x)
	var chunk: Chunk = Chunk.new(Vector2i(canon_cx, chunk_coords.y))
	var base_wx: int = canon_cx * Chunk.SIZE
	var base_wy: int = chunk_coords.y * Chunk.SIZE

	if body_id == "moon":
		_generate_moon_chunk(chunk, base_wx, base_wy)
	else:
		_generate_planet_chunk(chunk, base_wx, base_wy)

	chunk.dirty_render = true
	chunk.dirty_light = true
	return chunk


func _generate_moon_chunk(chunk: Chunk, base_wx: int, base_wy: int) -> void:
	for lx in range(Chunk.SIZE):
		var wx: int = topology.wrap_tile_x(base_wx + lx)
		var surf_y: int = get_surface_y(wx)
		for ly in range(Chunk.SIZE):
			var wy: int = base_wy + ly
			if wy < surf_y:
				continue
			if wy >= topology.bottom_y - 4:
				chunk.set_block(lx, ly, _id_core_barrier)
				continue
			var depth: int = wy - surf_y
			chunk.set_wall(lx, ly, _id_stone_wall)
			if depth > 6 and wy < topology.bottom_y - 4:
				var cv: float = topology.sample_periodic_2d(_cave_noise_3d, float(wx), float(wy), 0.068)
				if cv > 0.38:
					continue
			if depth < 7:
				chunk.set_block(lx, ly, _id_lunar_regolith)
			else:
				var ov: float = topology.sample_periodic_2d(_ore_noise_3d, float(wx), float(wy), 0.13)
				if ov > 0.50:
					chunk.set_block(lx, ly, _id_lunar_ore)
				elif depth > 18:
					chunk.set_block(lx, ly, _id_lunar_basalt)
				else:
					chunk.set_block(lx, ly, _id_lunar_regolith)
			chunk.set_variant(lx, ly, get_tile_variation(wx, wy, seed_value))
	chunk.structure_chests = StructureGenerator.stamp_chunk(chunk, base_wx, base_wy, self)


func _generate_planet_chunk(chunk: Chunk, base_wx: int, base_wy: int) -> void:
	var th_sub: int = int(_layer_thresholds["subsoil"])
	var th_cav: int = int(_layer_thresholds["caverns"])
	var th_neo: int = int(_layer_thresholds["neocrystal"])
	var th_abyss: int = int(_layer_thresholds["deep_abyss"])
	var th_hell: int = int(_layer_thresholds["hell"])
	var has_sky_or_space: bool = base_wy < 20
	var has_surface_props: bool = base_wy < 40 and base_wy + Chunk.SIZE > -48

	for lx in range(Chunk.SIZE):
		var wx: int = topology.wrap_tile_x(base_wx + lx)
		var surf_y: int = get_surface_y(wx)
		var s_blend: Dictionary = biome_ctx.get_surface_blend(wx)
		var surf_fam: String = str(s_blend["primary"])
		var surf_sec: String = str(s_blend["secondary"])
		var surf_bt: float = float(s_blend["blend_t"])
		var top_depth: int = 7 + (abs(wx * 13 + seed_value) % 5)

		for ly in range(Chunk.SIZE):
			var wy: int = base_wy + ly

			# Sky & Space regions above surface
			if wy < surf_y:
				if has_sky_or_space:
					if wy < topology.sky_top_y:
						# Rare orbital meteoroids
						var mv: float = topology.sample_periodic_2d(_island_noise, float(wx), float(wy), 0.045)
						if mv > 0.72:
							chunk.set_block(lx, ly, _id_neo_crystal if mv > 0.80 else _id_deepstone)
					elif wy < surf_y - 26:
						var island_bid: int = _sample_sky_island_block(wx, wy)
						if island_bid > 0:
							chunk.set_block(lx, ly, island_bid)
							chunk.set_variant(lx, ly, get_tile_variation(wx, wy, seed_value))
				continue

			# Impassable planetary core barrier at the bottom (all sizes & infinite horizontal)
			if wy >= topology.bottom_y - 6:
				chunk.set_block(lx, ly, _id_core_barrier)
				chunk.set_variant(lx, ly, get_tile_variation(wx, wy, seed_value))
				continue

			var depth: int = wy - surf_y
			var layer_id: String = "surface"
			if depth >= th_hell:
				layer_id = "hell"
			elif depth >= th_abyss:
				layer_id = "deep_abyss"
			elif depth >= th_neo:
				layer_id = "neocrystal"
			elif depth >= th_cav:
				layer_id = "caverns"
			elif depth >= th_sub:
				layer_id = "subsoil"

			var fam: String = surf_fam
			if layer_id == "subsoil" or layer_id == "caverns":
				fam = biome_ctx.get_underground_family(wx, wy)

			var wall_id: int = _id_dirt_wall
			if layer_id == "neocrystal":
				wall_id = _id_crystal_wall
			elif layer_id == "deep_abyss" or layer_id == "hell":
				wall_id = _id_abyss_wall
			elif layer_id == "caverns" or fam == "mountain" or fam == "snow":
				wall_id = _id_stone_wall
			chunk.set_wall(lx, ly, wall_id)

			# Surface cap (open occasional cave entrances)
			if depth == 0:
				if _is_surface_cave_entrance(wx, wy, surf_y):
					continue
				var cap_fam: String = surf_fam
				if surf_bt > 0.01 and surf_sec != surf_fam:
					var h_cap: float = float(abs(_hash_int(wx * 31 + wy, seed_value + 911)) % 1000) / 1000.0
					if h_cap < surf_bt:
						cap_fam = surf_sec
				chunk.set_block(lx, ly, _get_surface_block_for_family(cap_fam))
				chunk.set_variant(lx, ly, get_tile_variation(wx, wy, seed_value))
				continue

			# Carve natural cave systems (surface entrances, winding tunnels, chambers)
			var o_boost: float = 0.0
			if layer_id != "hell":
				if depth <= 34 and _is_surface_cave_entrance(wx, wy, surf_y):
					continue
				if depth > 5:
					var ta: float = absf(topology.sample_periodic_2d(_cave_tunnel_a, float(wx), float(wy) * 1.15, 0.036))
					var t_width: float = 0.068
					if layer_id == "caverns":
						t_width = 0.082
					elif layer_id == "neocrystal" or layer_id == "deep_abyss":
						t_width = 0.095
					if fam == "desert" or fam == "jungle":
						t_width += 0.010
					elif fam == "snow":
						t_width += 0.004
					if ta < t_width:
						continue
					if depth > 22 and absf(topology.sample_periodic_2d(_cave_tunnel_b, float(wx) * 1.1, float(wy), 0.044)) < t_width * 0.85:
						continue
					if depth > 20:
						var ch: float = topology.sample_periodic_2d(_cave_chamber_noise, float(wx), float(wy), 0.026)
						var ch_thresh: float = 0.44 if (layer_id == "neocrystal" or layer_id == "deep_abyss") else 0.48
						if ch > ch_thresh:
							continue
						if ch > 0.36 or ta < 0.125:
							o_boost = 0.11
					elif ta < 0.125:
						o_boost = 0.11

			# Priority vertical layers
			if layer_id == "hell":
				# Vast Submundo cavern hall with arched ceiling, volcanic platforms & magma pools above the Core
				var roof_wave: float = topology.sample_periodic_1d(_detail_noise, float(wx), 0.032) * 8.0
				var hall_top: int = surf_y + th_hell + 10 + int(round(roof_wave))
				var hall_bot: int = topology.bottom_y - 12
				if wy < hall_top:
					chunk.set_block(lx, ly, _id_volcanic_stone)
				elif wy >= hall_bot:
					var m_pool: float = topology.sample_periodic_2d(_ore_noise_3d, float(wx), float(wy), 0.08)
					chunk.set_block(lx, ly, _id_magma if m_pool > -0.15 else _id_volcanic_stone)
				else:
					# Wide open cavern with scattered navigable volcanic platforms
					var plat_n: float = topology.sample_periodic_2d(_cave_noise_3d, float(wx), float(wy * 2.5), 0.055)
					if plat_n > 0.44:
						chunk.set_block(lx, ly, _id_volcanic_stone)
					else:
						continue
			elif layer_id == "deep_abyss":
				var cr_ab: float = topology.sample_periodic_2d(_ore_noise_3d, float(wx + 500), float(wy - 200), 0.14)
				var or_ab: float = topology.sample_periodic_2d(_ore_noise_3d, float(wx), float(wy), 0.14)
				if cr_ab > 0.42:
					chunk.set_block(lx, ly, _id_abyss_crystal)
				elif or_ab > 0.54:
					chunk.set_block(lx, ly, _id_neo_crystal)
				else:
					chunk.set_block(lx, ly, _id_deepstone)
			elif layer_id == "neocrystal":
				var cr_nc: float = topology.sample_periodic_2d(_ore_noise_3d, float(wx + 500), float(wy - 200), 0.14)
				var or_nc: float = topology.sample_periodic_2d(_ore_noise_3d, float(wx), float(wy), 0.14)
				if cr_nc > 0.36:
					chunk.set_block(lx, ly, _id_neo_crystal)
				elif or_nc > 0.50:
					chunk.set_block(lx, ly, _id_iron)
				elif or_nc < -0.48:
					chunk.set_block(lx, ly, _id_copper)
				elif (cr_nc + or_nc) > 0.05:
					chunk.set_block(lx, ly, _id_crystal_stone)
				else:
					chunk.set_block(lx, ly, _id_stone)
			elif depth < top_depth:
				var sub_fam: String = fam
				if surf_bt > 0.01 and surf_sec != surf_fam and layer_id == "surface":
					var h_sub: float = float(abs(_hash_int(wx * 19 + wy * 7, seed_value + 977)) % 1000) / 1000.0
					if h_sub < surf_bt:
						sub_fam = surf_sec
				chunk.set_block(lx, ly, _get_subsoil_block_for_family(sub_fam))
			else:
				var ore_val: float = topology.sample_periodic_2d(_ore_noise_3d, float(wx), float(wy), 0.14)
				var crystal_val: float = topology.sample_periodic_2d(_ore_noise_3d, float(wx + 500), float(wy - 200), 0.14)
				if depth > 28 and crystal_val > (0.50 - o_boost):
					chunk.set_block(lx, ly, _id_neo_crystal)
				elif depth > 16 and ore_val > (0.48 - o_boost):
					chunk.set_block(lx, ly, _id_iron)
				elif ore_val < (-0.44 + o_boost):
					chunk.set_block(lx, ly, _id_copper)
				else:
					chunk.set_block(lx, ly, _get_rock_block_for_family(fam))

			chunk.set_variant(lx, ly, get_tile_variation(wx, wy, seed_value))

	if has_surface_props:
		_place_biome_props(chunk, base_wx, base_wy)
	chunk.structure_chests = StructureGenerator.stamp_chunk(chunk, base_wx, base_wy, self)


var _ent_cache_seed: int = -999999
var _ent_cache: Array[Dictionary] = []


func _ensure_entrance_cache() -> void:
	if _ent_cache_seed == seed_value:
		return
	_ent_cache_seed = seed_value
	_ent_cache.clear()
	const ENT_CELL: int = 160
	var c_count: int = maxi(1, topology.width_tiles / ENT_CELL) if topology.wrap_x else 0
	if c_count <= 0:
		return
	for c_idx in range(c_count):
		var h: int = _hash_int(c_idx, seed_value + 6673)
		if (abs(h) % 100) >= 65:
			continue
		var start_x: int = topology.wrap_tile_x(c_idx * ENT_CELL + 28 + (abs(h >> 3) % (ENT_CELL - 56)))
		if abs(topology.shortest_tile_dx(0, start_x)) <= 64:
			continue
		var dir_sign: float = -1.0 if ((h >> 8) & 1) == 0 else 1.0
		var max_d: int = 24 + (abs(h >> 11) % 11)
		_ent_cache.append({"c_idx": c_idx, "start_x": start_x, "dir_sign": dir_sign, "max_d": max_d})


func _is_surface_cave_entrance(wx: int, wy: int, surf_y: int) -> bool:
	var depth: int = wy - surf_y
	if depth < 0 or depth > 34:
		return false
	if topology.wrap_x:
		_ensure_entrance_cache()
		for ent in _ent_cache:
			var max_d: int = int(ent["max_d"])
			if depth > max_d:
				continue
			var sx: int = int(ent["start_x"])
			if abs(topology.shortest_tile_dx(sx, wx)) > 30:
				continue
			var slope_x: float = float(sx) + float(ent["dir_sign"]) * float(depth) * 0.65 + sin(float(depth) * 0.28 + float(ent["c_idx"])) * 1.4
			var dx: float = absf(float(topology.shortest_tile_dx(int(round(slope_x)), wx)))
			var half_w: float = 2.6 if depth < 6 else 2.1
			if dx <= half_w:
				return true
		return false
	const ENT_CELL: int = 160
	var cr_raw: int = floori(float(wx) / float(ENT_CELL))
	for off in [-1, 0, 1]:
		var cr: int = cr_raw + off
		var h: int = _hash_int(cr, seed_value + 6673)
		if (abs(h) % 100) >= 65:
			continue
		var start_x: int = cr * ENT_CELL + 28 + (abs(h >> 3) % (ENT_CELL - 56))
		if abs(start_x) <= 64:
			continue
		var dir_sign: float = -1.0 if ((h >> 8) & 1) == 0 else 1.0
		var max_d: int = 24 + (abs(h >> 11) % 11)
		if depth > max_d:
			continue
		var slope_x: float = float(start_x) + dir_sign * float(depth) * 0.65 + sin(float(depth) * 0.28 + float(cr)) * 1.4
		if absf(float(wx) - slope_x) <= (2.6 if depth < 6 else 2.1):
			return true
	return false


func _is_natural_cave(wx: int, wy: int, surf_y: int, depth: int, fam: String, layer_id: String) -> bool:
	if _is_surface_cave_entrance(wx, wy, surf_y):
		return true
	if depth <= 5:
		return false
	# Winding connected ridged tunnel network (periodic across seam)
	var ta: float = absf(topology.sample_periodic_2d(_cave_tunnel_a, float(wx), float(wy) * 1.15, 0.036))
	var tb: float = absf(topology.sample_periodic_2d(_cave_tunnel_b, float(wx) * 1.1, float(wy), 0.044))
	var t_width: float = 0.068
	if layer_id == "caverns":
		t_width = 0.082
	elif layer_id == "neocrystal" or layer_id == "deep_abyss":
		t_width = 0.095
	if fam == "desert" or fam == "jungle":
		t_width += 0.010
	elif fam == "snow":
		t_width += 0.004
	if ta < t_width:
		return true
	if depth > 20 and tb < t_width * 0.85:
		return true
	# Larger connected chambers deeper underground
	if depth > 18:
		var ch: float = topology.sample_periodic_2d(_cave_chamber_noise, float(wx), float(wy), 0.026)
		var ch_thresh: float = 0.44 if (layer_id == "neocrystal" or layer_id == "deep_abyss") else 0.48
		if ch > ch_thresh:
			return true
	return false


func _get_cave_ore_boost(wx: int, wy: int) -> float:
	var ch: float = topology.sample_periodic_2d(_cave_chamber_noise, float(wx), float(wy), 0.026)
	var ta: float = absf(topology.sample_periodic_2d(_cave_tunnel_a, float(wx), float(wy) * 1.15, 0.036))
	if ch > 0.36 or ta < 0.125:
		return 0.11
	return 0.0


func _get_surface_block_for_family(fam: String) -> int:
	if fam == "desert":
		return _id_sand
	if fam == "snow":
		return _id_snow
	if fam == "jungle":
		return _id_jungle_grass
	if fam == "mountain":
		return _id_stone
	return _id_grass


func _get_subsoil_block_for_family(fam: String) -> int:
	if fam == "desert":
		return _id_sandstone
	if fam == "snow":
		return _id_ice
	if fam == "jungle":
		return _id_mud
	if fam == "mountain":
		return _id_stone
	return _id_dirt


func _get_rock_block_for_family(fam: String) -> int:
	if fam == "desert":
		return _id_sandstone
	if fam == "snow":
		return _id_ice
	return _id_stone


func _sample_sky_island_block(wx: int, wy: int) -> int:
	# Deterministic connected elliptical sky islands (zero isolated fragments, clear launch corridor).
	const CELL_W: int = 144
	var cell_raw: int = floori(float(wx) / float(CELL_W))
	var cell_count: int = maxi(1, topology.width_tiles / CELL_W) if topology.wrap_x else 0
	var c_cell: int = posmod(cell_raw, cell_count) if (topology.wrap_x and cell_count > 0) else cell_raw
	var h: int = _hash_int(c_cell, seed_value + 7331)
	if (abs(h) % 5) == 0:
		return 0
	var center_x: int = c_cell * CELL_W + 48 + (abs(h >> 3) % 48)
	if topology.wrap_x:
		center_x = topology.wrap_tile_x(center_x)
	# Preserve launch corridor above spawn
	if abs(topology.shortest_tile_dx(0, center_x)) <= 36:
		return 0
	var rx: float = float(14 + (abs(h >> 9) % 9)) # 28..44 tiles wide
	var ry: float = float(6 + (abs(h >> 14) % 4)) # 12..18 tiles tall
	var sky_min_y: int = topology.sky_top_y + 26
	var sky_max_y: int = -48
	var cy_span: int = maxi(8, sky_max_y - sky_min_y)
	var center_y: int = sky_min_y + (abs(h >> 18) % cy_span)

	var dx: float = float(topology.shortest_tile_dx(center_x, wx))
	if absf(dx) > rx:
		return 0
	var nx: float = dx / rx
	var top_wave: float = sin(dx * 0.25 + float(c_cell)) * 0.9
	var top_y: int = center_y - int(round(ry * 0.45 * sqrt(maxf(0.0, 1.0 - nx * nx)) - top_wave))
	var bot_y: int = center_y + int(round(ry * sqrt(maxf(0.0, 1.0 - nx * nx))))
	if wy < top_y or wy > bot_y:
		return 0
	if wy == top_y:
		return _id_grass
	if wy <= top_y + 2:
		return _id_dirt
	if wy >= bot_y - 1:
		return _id_cloud
	return _id_sky_stone


func _has_biome_tree_at(wx: int, fam: String) -> bool:
	var h: int = abs(_hash_int(wx, seed_value + 77)) % 10
	if fam == "jungle":
		return posmod(wx, 3) == 0 and h < 6
	if fam == "forest":
		return posmod(wx, 4) == 0 and h < 6
	if fam == "snow":
		return posmod(wx, 5) == 0 and h < 4
	if fam == "plains":
		return posmod(wx, 8) == 0 and h < 3
	return false


func _place_biome_props(chunk: Chunk, base_wx: int, base_wy: int) -> void:
	for raw_wx in range(base_wx - 2, base_wx + Chunk.SIZE + 3):
		var wx: int = topology.wrap_tile_x(raw_wx)
		if abs(topology.shortest_tile_dx(0, wx)) <= 4:
			continue
		var fam: String = biome_ctx.get_surface_family(wx)
		if fam == "mountain" or fam == "desert":
			continue
		if not _has_biome_tree_at(wx, fam):
			continue
		var surf_y: int = get_surface_y(wx)
		var h_t: int = abs(_hash_int(wx, seed_value))
		var height: int = 4 + (h_t % 3)
		if fam == "jungle":
			height = 5 + (h_t % 4)
		elif fam == "forest":
			height = 4 + (h_t % 4)
		elif fam == "plains":
			height = 4 + (h_t % 2)
		for h in range(1, height + 1):
			_set_wrapped_if_in_chunk(chunk, base_wx, base_wy, wx, surf_y - h, _id_wood)
		var top_y: int = surf_y - height
		for dy in range(-2, 1):
			var radius: int = 2 if dy >= -1 else 1
			for dx in range(-radius, radius + 1):
				if abs(dx) == 2 and dy == 0:
					continue
				_set_wrapped_if_empty(chunk, base_wx, base_wy, wx + dx, top_y + dy, _id_leaves)


func _set_wrapped_if_in_chunk(chunk: Chunk, base_wx: int, base_wy: int, wx: int, wy: int, bid: int) -> void:
	var lx: int = topology.shortest_tile_dx(base_wx, wx)
	var ly: int = wy - base_wy
	if lx >= 0 and lx < Chunk.SIZE and ly >= 0 and ly < Chunk.SIZE:
		chunk.set_block(lx, ly, bid)


func _set_wrapped_if_empty(chunk: Chunk, base_wx: int, base_wy: int, wx: int, wy: int, bid: int) -> void:
	var lx: int = topology.shortest_tile_dx(base_wx, wx)
	var ly: int = wy - base_wy
	if lx >= 0 and lx < Chunk.SIZE and ly >= 0 and ly < Chunk.SIZE:
		if chunk.get_block(lx, ly) == _id_air:
			chunk.set_block(lx, ly, bid)
