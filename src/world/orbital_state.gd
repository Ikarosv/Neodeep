class_name OrbitalState
extends RefCounted

## Single source of truth for Moon/Planet orbital position synced between physics and sky parallax.

var seed_value: int = 2026
var orbit_period_sec: float = 360.0
var orbital_time: float = 0.0
var phase_offset: float = 0.0


func _init(p_seed: int = 2026, p_period_sec: float = 360.0) -> void:
	seed_value = p_seed
	orbit_period_sec = maxf(60.0, p_period_sec)
	# Deterministic initial orbital angle per seed
	phase_offset = float(abs(p_seed * 2654435761) % 3600) / 3600.0 * TAU


func step(dt: float) -> void:
	orbital_time = fposmod(orbital_time + dt, orbit_period_sec)


func get_orbit_angle() -> float:
	return fposmod(phase_offset + (orbital_time / orbit_period_sec) * TAU, TAU)


func get_sun_angle() -> float:
	return fposmod(get_orbit_angle() + PI, TAU)


func get_longitude_angle(world_x: float, planet_topo: WorldTopology) -> float:
	if planet_topo != null and planet_topo.wrap_x and planet_topo.width_px > 0.0:
		return fposmod(world_x / planet_topo.width_px, 1.0) * TAU
	return fposmod(world_x / 16384.0, 1.0) * TAU


func get_local_solar_time(world_x: float, planet_topo: WorldTopology) -> float:
	# 0.0 = midnight (directly under Moon), 0.5 = noon (opposite Moon), 0.25 = dawn, 0.75 = dusk
	var diff: float = fposmod(get_longitude_angle(world_x, planet_topo) - get_orbit_angle(), TAU)
	return diff / TAU


func advance_half_orbit() -> void:
	orbital_time = fposmod(orbital_time + orbit_period_sec * 0.5, orbit_period_sec)


func get_moon_planet_x(planet_topo: WorldTopology) -> float:
	var u: float = fposmod(get_orbit_angle() / TAU, 1.0)
	if planet_topo != null and planet_topo.wrap_x and planet_topo.width_px > 0.0:
		return u * planet_topo.width_px
	# Infinite world: independent celestial reference frame around origin
	return sin(get_orbit_angle()) * 3200.0


func get_moon_entry_x(moon_topo: WorldTopology, planet_topo: WorldTopology, planet_x: float) -> float:
	var u_planet: float = 0.0
	if planet_topo != null and planet_topo.wrap_x and planet_topo.width_px > 0.0:
		u_planet = fposmod(planet_x / planet_topo.width_px, 1.0)
	else:
		u_planet = fposmod((planet_x - get_moon_planet_x(planet_topo)) / 16384.0 + 0.5, 1.0)
	if moon_topo != null and moon_topo.wrap_x and moon_topo.width_px > 0.0:
		return fposmod((u_planet + fposmod(get_orbit_angle() / TAU, 1.0)) * moon_topo.width_px, moon_topo.width_px)
	return 512.0 * 16.0


func get_sky_projection(
	cam_pos: Vector2,
	view_size: Vector2,
	active_topo: WorldTopology,
	depth_tiles: float,
	active_body: String
) -> Dictionary:
	var angle: float = get_orbit_angle()
	var body_angle: float = fposmod(angle + PI, TAU) if active_body == "moon" else angle
	var dx_norm: float = 0.0
	var visible: bool = (active_body == "moon") or (depth_tiles < 24.0)
	if active_topo != null and active_topo.wrap_x and active_topo.width_px > 0.0:
		var lon_ang: float = get_longitude_angle(cam_pos.x, active_topo)
		var rel_ang: float = wrapf(body_angle - lon_ang, -PI, PI)
		# Smooth sinusoidal projection: zero abrupt jumps across center, x=0, or seam!
		dx_norm = sin(rel_ang)
		if active_body == "moon":
			visible = cos(rel_ang) > -0.45
		else:
			visible = visible and (cos(rel_ang) > -0.35)
	else:
		var target_x: float = get_moon_planet_x(active_topo)
		dx_norm = clampf((target_x - cam_pos.x) / 6000.0, -1.0, 1.0)

	var sx: float = view_size.x * (0.5 + dx_norm * 0.42)
	var arc_y: float = (dx_norm * dx_norm) * view_size.y * 0.14
	var space_factor: float = clampf((-depth_tiles - 10.0) / 180.0, 0.0, 1.0)
	var sy: float = view_size.y * lerpf(0.22, 0.34, space_factor) + arc_y
	var radius: float = lerpf(22.0, 62.0, space_factor) if active_body == "planet" else 54.0
	return {
		"visible": visible,
		"pos": Vector2(sx, sy),
		"radius": radius,
		"angle": body_angle,
		"body_drawn": "planet" if active_body == "moon" else "moon",
		"space_factor": space_factor
	}
