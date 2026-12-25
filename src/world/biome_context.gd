class_name BiomeContext
extends RefCounted

## Single source of truth for biome family, vertical layer, gravity, and tags by position.

const MACRO_FREQ: float = 0.0018
const BORDER_WARP_FREQ: float = 0.022
const BORDER_WARP_AMP: float = 18.0
const SAFE_SPAWN_RADIUS: float = 48.0
const SAFE_SPAWN_BLEND_END: float = 80.0

var seed_value: int = 2026
var topology: WorldTopology
var data_loader: DataLoader

var _alt_noise: FastNoiseLite
var _moist_noise: FastNoiseLite
var _border_noise: FastNoiseLite

var alt_mountain_q: float = 0.20
var alt_snow_q: float = 0.42
var moist_desert_q: float = -0.25
var moist_plains_q: float = 0.0
var moist_forest_q: float = 0.25

var _biome_defs: Dictionary = {}
var _layer_defs: Dictionary = {}


func _init(p_seed: int, p_topology: WorldTopology, p_data: DataLoader = null) -> void:
	seed_value = p_seed
	topology = p_topology
	data_loader = p_data
	if data_loader != null and data_loader.world_biomes_exp.has("surface_biomes"):
		_biome_defs = data_loader.world_biomes_exp["surface_biomes"]
	if data_loader != null and data_loader.world_biomes_exp.has("vertical_layers"):
		_layer_defs = data_loader.world_biomes_exp["vertical_layers"]

	_alt_noise = FastNoiseLite.new()
	_alt_noise.seed = seed_value + 701
	_alt_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_alt_noise.frequency = 1.0

	_moist_noise = FastNoiseLite.new()
	_moist_noise.seed = seed_value + 1409
	_moist_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_moist_noise.frequency = 1.0

	_border_noise = FastNoiseLite.new()
	_border_noise.seed = seed_value + 2111
	_border_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_border_noise.frequency = 1.0

	if topology.body_id != "moon":
		_calibrate_quantiles()


func _calibrate_quantiles() -> void:
	var sample_count: int = 256
	var alts: Array[float] = []
	var moists: Array[float] = []
	alts.resize(sample_count)
	moists.resize(sample_count)
	var span_min: float = 0.0 if topology.wrap_x else -4096.0
	var span_len: float = float(topology.width_tiles) if topology.wrap_x else 8192.0
	for i in range(sample_count):
		var x: float = span_min + (float(i) / float(sample_count)) * span_len
		alts[i] = topology.sample_periodic_1d(_alt_noise, x, MACRO_FREQ)
		moists[i] = topology.sample_periodic_1d(_moist_noise, x, MACRO_FREQ)
	alts.sort()
	moists.sort()
	alt_mountain_q = alts[clampi(int(round(0.67 * float(sample_count - 1))), 0, sample_count - 1)]
	alt_snow_q = alts[clampi(int(round(0.84 * float(sample_count - 1))), 0, sample_count - 1)]
	moist_desert_q = moists[clampi(int(round(0.25 * float(sample_count - 1))), 0, sample_count - 1)]
	moist_plains_q = moists[clampi(int(round(0.50 * float(sample_count - 1))), 0, sample_count - 1)]
	moist_forest_q = moists[clampi(int(round(0.75 * float(sample_count - 1))), 0, sample_count - 1)]


func get_spawn_safety_weight(wx: int) -> float:
	if topology.body_id == "moon":
		return 0.0
	var dist: float = float(abs(topology.shortest_tile_dx(0, wx)))
	if dist <= SAFE_SPAWN_RADIUS:
		return 1.0
	if dist >= SAFE_SPAWN_BLEND_END:
		return 0.0
	var t: float = (dist - SAFE_SPAWN_RADIUS) / (SAFE_SPAWN_BLEND_END - SAFE_SPAWN_RADIUS)
	return 1.0 - t * t * (3.0 - 2.0 * t)


func get_surface_family(wx: int) -> String:
	return str(get_surface_blend(wx)["primary"])


func get_surface_blend(wx: int) -> Dictionary:
	# Returns {primary, secondary, blend_t} where blend_t > 0 ONLY in narrow border bands.
	if topology.body_id == "moon":
		return {"primary": "lunar", "secondary": "lunar", "blend_t": 0.0}
	var w_safe: float = get_spawn_safety_weight(wx)
	if w_safe >= 0.55:
		return {"primary": "forest", "secondary": "forest", "blend_t": 0.0}
	var cx: float = float(topology.wrap_tile_x(wx))
	var alt: float = topology.sample_periodic_1d(_alt_noise, cx, MACRO_FREQ)
	var moist: float = topology.sample_periodic_1d(_moist_noise, cx, MACRO_FREQ)
	const BAND: float = 0.045

	if alt >= alt_snow_q:
		var t_sn: float = clampf(0.5 - (alt - alt_snow_q) / (BAND * 2.0), 0.0, 0.5)
		return {"primary": "snow", "secondary": "mountain", "blend_t": t_sn}
	if alt >= alt_mountain_q:
		if alt_snow_q - alt < BAND:
			return {"primary": "mountain", "secondary": "snow", "blend_t": clampf(0.5 - (alt_snow_q - alt) / (BAND * 2.0), 0.0, 0.5)}
		if alt - alt_mountain_q < BAND:
			var low_fam: String = _moist_family(moist)
			return {"primary": "mountain", "secondary": low_fam, "blend_t": clampf(0.5 - (alt - alt_mountain_q) / (BAND * 2.0), 0.0, 0.5)}
		return {"primary": "mountain", "secondary": "mountain", "blend_t": 0.0}

	var p_fam: String = _moist_family(moist)
	var s_fam: String = p_fam
	var b_t: float = 0.0
	if alt_mountain_q - alt < BAND:
		s_fam = "mountain"
		b_t = maxf(b_t, clampf(0.5 - (alt_mountain_q - alt) / (BAND * 2.0), 0.0, 0.5))
	elif p_fam == "desert" and moist_desert_q - moist < BAND:
		s_fam = "plains"
		b_t = clampf(0.5 - (moist_desert_q - moist) / (BAND * 2.0), 0.0, 0.5)
	elif p_fam == "plains":
		if moist - moist_desert_q < BAND:
			s_fam = "desert"
			b_t = clampf(0.5 - (moist - moist_desert_q) / (BAND * 2.0), 0.0, 0.5)
		elif moist_plains_q - moist < BAND:
			s_fam = "forest"
			b_t = clampf(0.5 - (moist_plains_q - moist) / (BAND * 2.0), 0.0, 0.5)
	elif p_fam == "forest":
		if moist - moist_plains_q < BAND:
			s_fam = "plains"
			b_t = clampf(0.5 - (moist - moist_plains_q) / (BAND * 2.0), 0.0, 0.5)
		elif moist_forest_q - moist < BAND:
			s_fam = "jungle"
			b_t = clampf(0.5 - (moist_forest_q - moist) / (BAND * 2.0), 0.0, 0.5)
	elif p_fam == "jungle" and moist - moist_forest_q < BAND:
		s_fam = "forest"
		b_t = clampf(0.5 - (moist - moist_forest_q) / (BAND * 2.0), 0.0, 0.5)

	return {"primary": p_fam, "secondary": s_fam, "blend_t": b_t}


func _moist_family(moist: float) -> String:
	if moist < moist_desert_q:
		return "desert"
	if moist < moist_plains_q:
		return "plains"
	if moist < moist_forest_q:
		return "forest"
	return "jungle"


func get_underground_family(wx: int, wy: int) -> String:
	if topology.body_id == "moon":
		return "lunar"
	var warp: float = topology.sample_periodic_2d(_border_noise, float(wx), float(wy), BORDER_WARP_FREQ) * BORDER_WARP_AMP
	var shifted_x: int = int(round(float(wx) + warp))
	return get_surface_family(shifted_x)


func get_vertical_layer_thresholds() -> Dictionary:
	# Proportional thresholds for small/medium/large while keeping layers readable
	var span: float = maxf(320.0, float(topology.bottom_y))
	var subsoil_start: int = 16
	var caverns_start: int = clampi(int(round(span * 0.11)), 42, 72)
	var neocrystal_start: int = clampi(int(round(span * 0.25)), 100, 175)
	var abyss_start: int = clampi(int(round(span * 0.48)), 190, 340)
	var hell_start: int = clampi(int(round(span * 0.72)), 280, 540)
	return {
		"subsoil": subsoil_start,
		"caverns": caverns_start,
		"neocrystal": neocrystal_start,
		"deep_abyss": abyss_start,
		"hell": hell_start
	}


func get_layer_at(wy: int, surface_y: int) -> String:
	if topology.body_id == "moon":
		if wy < topology.sky_top_y:
			return "space"
		var md: int = wy - surface_y
		if md < -20:
			return "sky"
		if md < 20:
			return "surface"
		if md < 72:
			return "subsoil"
		return "caverns"

	if wy < topology.sky_top_y:
		return "space"
	var depth: int = wy - surface_y
	if depth < -26:
		return "sky"
	var th: Dictionary = get_vertical_layer_thresholds()
	if depth < int(th["subsoil"]):
		return "surface"
	if depth < int(th["caverns"]):
		return "subsoil"
	if depth < int(th["neocrystal"]):
		return "caverns"
	if depth < int(th["deep_abyss"]):
		return "neocrystal"
	if depth < int(th["hell"]):
		return "deep_abyss"
	return "hell"


func get_gravity_g(wy: int, surface_y: int) -> float:
	if topology.body_id == "moon":
		if wy >= topology.sky_top_y:
			return 0.16
		var t_moon: float = clampf(float(topology.sky_top_y - wy) / 96.0, 0.0, 1.0)
		return lerpf(0.16, 0.05, t_moon)

	var depth: int = wy - surface_y
	if wy < topology.sky_top_y:
		var t_space: float = clampf(float(topology.sky_top_y - wy) / maxf(32.0, float(topology.sky_top_y - topology.space_top_y)), 0.0, 1.0)
		return lerpf(0.60, 0.04, t_space)
	if depth < -26:
		var sky_span: float = maxf(32.0, float((surface_y - 26) - topology.sky_top_y))
		var t_sky: float = clampf(float((surface_y - 26) - wy) / sky_span, 0.0, 1.0)
		return lerpf(1.00, 0.60, t_sky)
	var th: Dictionary = get_vertical_layer_thresholds()
	var abyss_start: int = int(th["deep_abyss"])
	var hell_start: int = int(th["hell"])
	if depth >= abyss_start:
		var t_hell: float = clampf(float(depth - abyss_start) / maxf(40.0, float(hell_start - abyss_start + 50)), 0.0, 1.0)
		return lerpf(1.00, 1.25, t_hell)
	return 1.00


func get_family_name(family: String) -> String:
	if family == "lunar":
		return "Lunar"
	if _biome_defs.has(family):
		return str(_biome_defs[family].get("name", family.capitalize()))
	return family.capitalize()


func get_layer_name(layer_id: String) -> String:
	if _layer_defs.has(layer_id):
		return str(_layer_defs[layer_id].get("name", layer_id.capitalize()))
	return layer_id.capitalize()


func query(wx: int, wy: int, surface_y: int) -> Dictionary:
	var c_wx: int = topology.wrap_tile_x(wx)
	var depth: int = wy - surface_y
	var layer_id: String = get_layer_at(wy, surface_y)
	var family: String = get_surface_family(c_wx)
	if layer_id in ["subsoil", "caverns"]:
		family = get_underground_family(c_wx, wy)
	elif layer_id == "space":
		family = "orbit" if topology.body_id == "planet" else "lunar_orbit"
	elif layer_id == "sky":
		family = "sky" if topology.body_id == "planet" else "lunar_sky"
	elif layer_id in ["neocrystal", "deep_abyss", "hell"]:
		family = layer_id

	var grav_g: float = get_gravity_g(wy, surface_y)
	var tags: Array[String] = [topology.body_id, layer_id, family]
	if layer_id in ["neocrystal", "deep_abyss", "hell", "sky", "space"]:
		tags.append("priority_layer")
	if _biome_defs.has(family):
		for t_val in _biome_defs[family].get("tags", []):
			var ts: String = str(t_val)
			if not tags.has(ts):
				tags.append(ts)

	var display_name: String = get_layer_name(layer_id)
	if topology.body_id == "moon":
		display_name = "Lua • " + display_name
	elif layer_id in ["surface", "subsoil", "caverns"]:
		display_name = "%s: %s" % [get_layer_name(layer_id), get_family_name(family)]

	return {
		"body": topology.body_id,
		"family": family,
		"layer": layer_id,
		"key": "%s:%s" % [layer_id, family],
		"display_name": display_name,
		"surface_y": surface_y,
		"depth": depth,
		"gravity_g": grav_g,
		"tags": tags
	}


func get_sky_color(ctx: Dictionary, day_sky: Color) -> Color:
	var body_id: String = str(ctx.get("body", "planet"))
	var layer_id: String = str(ctx.get("layer", "surface"))
	var family: String = str(ctx.get("family", "forest"))
	var depth: int = int(ctx.get("depth", 0))
	if body_id == "moon":
		return Color(0.03, 0.04, 0.09, 1.0)
	if layer_id == "space":
		return Color(0.015, 0.022, 0.055, 1.0)
	if layer_id == "sky":
		return day_sky.lerp(Color(0.06, 0.12, 0.28, 1.0), clampf(float(-depth - 26) / 110.0, 0.0, 0.72))
	if layer_id == "surface":
		if _biome_defs.has(family):
			var bcol: Color = Color.from_string(str(_biome_defs[family].get("sky_color", "#5E9EE6")), day_sky)
			return day_sky.lerp(bcol, 0.28)
		return day_sky
	if layer_id == "subsoil":
		return day_sky.lerp(Color(0.118, 0.133, 0.188), 0.85)
	if layer_id == "caverns":
		return Color(0.095, 0.110, 0.165, 1.0)
	if layer_id == "neocrystal":
		return Color(0.039, 0.102, 0.180, 1.0)
	if layer_id == "deep_abyss":
		return Color(0.051, 0.024, 0.102, 1.0)
	return Color(0.165, 0.043, 0.039, 1.0)
