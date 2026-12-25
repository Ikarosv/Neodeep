class_name RocketController
extends RefCounted

## Manual-pilot rocket with explicit flight FSM, persistent craftable fuel,
## separate hull integrity, impact/enemy damage, safe disembark, and future mining hook.

const TILE_SIZE: float = 16.0
const HALF_W: float = 9.0
const HALF_H: float = 20.0
const THRUST_ACCEL: float = 640.0
const ROT_SPEED: float = 2.5
const BRAKE_ACCEL: float = 280.0
const MAX_SPEED_X: float = 300.0
const MAX_SPEED_Y: float = 460.0
const SPACE_DAMP: float = 0.65
const MAX_FUEL: float = 100.0
const FUEL_BURN_RATE: float = 7.0
const MAX_HULL_HP: float = 200.0
const HULL_IFRAMES: float = 0.35
const SAFE_LAND_ANGLE_RAD: float = 0.55
const SAFE_LAND_SPEED: float = 235.0

var active: bool = false
var boarded: bool = false
var rocket_unlocked: bool = false
var body: String = "planet"
var flight_state: String = "parked" # parked | planet_ascent | lunar_approach | landed_moon | moon_return_ascent | planet_descent
var return_armed: bool = false
var require_thrust_release: bool = false

var fuel: float = MAX_FUEL
var max_fuel: float = MAX_FUEL
var hull_hp: float = MAX_HULL_HP
var max_hull_hp: float = MAX_HULL_HP
var hull_hurt_timer: float = 0.0
var hull_iframe_timer: float = 0.0
var last_impact_damage: float = 0.0

var pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var on_ground: bool = false
var thrusting: bool = false
var angle: float = 0.0
var transition_cooldown: float = 0.0


func reset() -> void:
	active = false
	boarded = false
	rocket_unlocked = false
	body = "planet"
	flight_state = "parked"
	return_armed = false
	require_thrust_release = false
	fuel = max_fuel
	hull_hp = max_hull_hp
	hull_hurt_timer = 0.0
	hull_iframe_timer = 0.0
	last_impact_damage = 0.0
	pos = Vector2.ZERO
	vel = Vector2.ZERO
	on_ground = false
	thrusting = false
	angle = 0.0
	transition_cooldown = 0.0


func can_mine_with_ship_equipment() -> bool:
	# Extension hook for future ship-mounted mining modules (none installed yet).
	return false


func get_flight_state_label() -> String:
	if flight_state == "planet_ascent":
		return "Decolagem"
	if flight_state == "lunar_approach":
		return "Aproximação Lunar"
	if flight_state == "landed_moon":
		return "Pousado na Lua"
	if flight_state == "moon_return_ascent":
		return "Retorno ao Planeta"
	if flight_state == "planet_descent":
		return "Descida Planetária"
	return "Estacionado"


func refuel(amount: float) -> float:
	if amount <= 0.0 or fuel >= max_fuel:
		return 0.0
	var added: float = minf(amount, max_fuel - fuel)
	fuel += added
	return added


func take_hull_damage(amount: float, player: PlayerEntity = null) -> float:
	if amount <= 0.0 or hull_iframe_timer > 0.0:
		return 0.0
	var dealt: float = minf(hull_hp, amount)
	hull_hp = maxf(0.0, hull_hp - amount)
	hull_hurt_timer = 0.28
	hull_iframe_timer = HULL_IFRAMES
	if hull_hp <= 0.0 and boarded and player != null:
		boarded = false
		player.in_rocket = false
		player.pos = pos + Vector2(0.0, -32.0)
		player.vel = Vector2.ZERO
		player.fall_peak_y = player.pos.y
		active = false
	return dealt


func summon_or_toggle(player: PlayerEntity, chunk_mgr: ChunkManager, is_debug: bool = false, data_loader: DataLoader = null) -> String:
	if player == null or chunk_mgr == null or not chunk_mgr.is_experimental():
		return ""
	if not active:
		if (not is_debug) and (not rocket_unlocked):
			var consumed: bool = false
			if player.inventory != null and data_loader != null:
				for s_idx in range(player.inventory.slots.size()):
					var s: Dictionary = player.inventory.slots[s_idx]
					if str(s.get("id", "")) == "rocket_module" and int(s.get("count", 0)) > 0:
						var rem: int = int(s.get("count", 0)) - 1
						player.inventory.slots[s_idx] = {"id": "", "count": 0} if rem <= 0 else {"id": "rocket_module", "count": rem}
						consumed = true
						break
			if not consumed:
				return "Construa o Módulo de Foguete Neo na Mesa de Neo-Energia para lançar!"
			rocket_unlocked = true
		elif is_debug:
			rocket_unlocked = true
		active = true
		boarded = true
		player.in_rocket = true
		body = chunk_mgr.active_body
		flight_state = "landed_moon" if body == "moon" else "parked"
		return_armed = (body == "moon")
		require_thrust_release = false
		# Keep existing fuel/hull values (do NOT reset fuel!)
		if hull_hp <= 0.0:
			hull_hp = max_hull_hp
		pos = player.pos
		vel = Vector2.ZERO
		on_ground = player.on_ground
		angle = 0.0
		player.vel = Vector2.ZERO
		player.fall_peak_y = player.pos.y
		return "Foguete embarcado! (W/Espaço empuxo, A/D gira, S freia, G sai)"
	if boarded:
		if absf(vel.y) > 95.0 and not on_ground:
			return "Reduza a velocidade antes de desembarcar!"
		var safe_p: Vector2 = _find_safe_disembark_pos(pos, chunk_mgr)
		boarded = false
		player.in_rocket = false
		thrusting = false
		player.pos = safe_p
		player.vel = Vector2.ZERO
		player.fall_peak_y = player.pos.y
		return "Você desembarcou do foguete."
	var topo: WorldTopology = chunk_mgr.get_active_topology()
	var same_body: bool = (body == chunk_mgr.active_body)
	var dist_ok: bool = same_body and ((topo.periodic_distance(pos, player.pos) <= 96.0) if topo != null else (pos.distance_to(player.pos) <= 96.0))
	if dist_ok:
		boarded = true
		player.in_rocket = true
		player.pos = pos
		player.vel = Vector2.ZERO
		player.fall_peak_y = player.pos.y
		return "Foguete embarcado!"
	body = chunk_mgr.active_body
	flight_state = "landed_moon" if body == "moon" else "parked"
	return_armed = (body == "moon")
	pos = player.pos
	vel = Vector2.ZERO
	boarded = true
	player.in_rocket = true
	angle = 0.0
	player.vel = Vector2.ZERO
	return "Foguete trazido até você e embarcado!"


func _find_safe_disembark_pos(origin: Vector2, chunk_mgr: ChunkManager) -> Vector2:
	var candidates: Array[Vector2] = [
		Vector2(24.0, -4.0),
		Vector2(-24.0, -4.0),
		Vector2(0.0, -38.0),
		Vector2(38.0, -16.0),
		Vector2(-38.0, -16.0)
	]
	var topo: WorldTopology = chunk_mgr.get_active_topology()
	for off in candidates:
		var cand: Vector2 = origin + off
		if topo != null and topo.wrap_x:
			cand.x = topo.wrap_world_x(cand.x)
		if not _collides_player_aabb(cand, chunk_mgr):
			return cand
	return origin + Vector2(0.0, -28.0)


func step(dt: float, player: PlayerEntity, input: InputState, chunk_mgr: ChunkManager, is_debug: bool = false) -> Dictionary:
	var result: Dictionary = {"transitioned": false, "body": chunk_mgr.active_body if chunk_mgr != null else "planet", "state": flight_state, "impact_damage": 0.0}
	last_impact_damage = 0.0
	if not active or chunk_mgr == null or not chunk_mgr.is_experimental():
		return result

	hull_hurt_timer = maxf(0.0, hull_hurt_timer - dt)
	hull_iframe_timer = maxf(0.0, hull_iframe_timer - dt)
	transition_cooldown = maxf(0.0, transition_cooldown - dt)

	# Sleep when parked on another body or stationary & unboarded (prevents wasted chunk queries)
	if body != chunk_mgr.active_body:
		return result
	if (not boarded) and on_ground and vel.length_squared() < 0.01:
		thrusting = false
		return result

	var topo: WorldTopology = chunk_mgr.get_active_topology()
	var grav_g: float = chunk_mgr.get_gravity_scale_at(pos)
	thrusting = false

	if is_debug:
		fuel = max_fuel

	if boarded and input != null:
		var up_held: bool = input.jump_held or input.move_y < -0.1
		var down_held: bool = input.move_y > 0.1

		if not up_held:
			require_thrust_release = false

		# Manual rotation (A/D rotates nose freely in flight)
		if absf(input.move_x) > 0.05:
			if not on_ground:
				angle = clampf(angle + clampf(input.move_x, -1.0, 1.0) * ROT_SPEED * dt, -PI, PI)
			else:
				# Gentle ground tilt nudges takeoff direction slightly
				angle = clampf(angle + clampf(input.move_x, -1.0, 1.0) * ROT_SPEED * 0.45 * dt, -0.35, 0.35)

		var can_thrust: bool = up_held and (not require_thrust_release) and (is_debug or fuel > 0.0)
		if can_thrust:
			if not is_debug:
				fuel = maxf(0.0, fuel - FUEL_BURN_RATE * dt)
			var boost: float = 1.0 + maxf(0.0, 1.0 - grav_g) * 0.25
			var nose_dir: Vector2 = Vector2(sin(angle), -cos(angle))
			vel += nose_dir * THRUST_ACCEL * boost * dt
			thrusting = true
			on_ground = false
			if chunk_mgr.active_body == "planet" and flight_state in ["parked", "planet_descent"]:
				flight_state = "planet_ascent"
			elif chunk_mgr.active_body == "moon" and flight_state == "landed_moon" and return_armed:
				flight_state = "moon_return_ascent"
		elif down_held and not on_ground:
			vel.y = move_toward(vel.y, 0.0, BRAKE_ACCEL * dt) if vel.y < 0.0 else vel.y + BRAKE_ACCEL * 0.30 * dt
			vel.x = move_toward(vel.x, 0.0, BRAKE_ACCEL * 0.55 * dt)

		if not on_ground and grav_g < 0.25 and absf(input.move_x) <= 0.05:
			vel.x = move_toward(vel.x, 0.0, 45.0 * SPACE_DAMP * dt)
	else:
		vel.x = move_toward(vel.x, 0.0, 420.0 * dt)

	# Gravity + emergency descent damping if out of fuel in flight
	vel.y += 420.0 * grav_g * dt
	if not is_debug and fuel <= 0.0 and vel.y > 180.0:
		vel.y = move_toward(vel.y, 180.0, 200.0 * dt)
	vel.x = clampf(vel.x, -MAX_SPEED_X, MAX_SPEED_X)
	vel.y = clampf(vel.y, -MAX_SPEED_Y, MAX_SPEED_Y)

	var prev_vel: Vector2 = vel

	# Move X
	var nx: float = pos.x + vel.x * dt
	if not _collides(Vector2(nx, pos.y), chunk_mgr):
		pos.x = nx
	else:
		if absf(prev_vel.x) > 95.0:
			var dmg_x: float = (absf(prev_vel.x) - 65.0) * 0.22
			last_impact_damage += take_hull_damage(dmg_x, player)
			vel.x = -prev_vel.x * 0.35
		else:
			vel.x = 0.0

	# Move Y (manual landing check vs frontal/hard crash damage)
	var ny: float = pos.y + vel.y * dt
	if not _collides(Vector2(pos.x, ny), chunk_mgr):
		pos.y = ny
		on_ground = false
	else:
		var impact_spd: float = prev_vel.length()
		var upright: bool = absf(angle) <= SAFE_LAND_ANGLE_RAD
		if vel.y > 0.0:
			var hit_ty: int = floori((ny + HALF_H - 0.05) / TILE_SIZE)
			pos.y = float(hit_ty) * TILE_SIZE - HALF_H
			if (not upright and impact_spd > 85.0) or (impact_spd > SAFE_LAND_SPEED):
				var dmg_y: float = maxf(8.0, (impact_spd - 65.0) * (0.34 if not upright else 0.20))
				last_impact_damage += take_hull_damage(dmg_y, player)
				vel.y = -maxf(45.0, absf(prev_vel.y) * 0.32)
				vel.x = prev_vel.x * 0.45
				on_ground = false
			else:
				on_ground = true
				vel = Vector2.ZERO
				angle = 0.0
				if chunk_mgr.active_body == "moon":
					if flight_state != "landed_moon":
						flight_state = "landed_moon"
						return_armed = true
						require_thrust_release = (input != null and (input.jump_held or input.move_y < -0.1))
				elif flight_state == "planet_descent":
					flight_state = "parked"
					return_armed = false
					require_thrust_release = (input != null and (input.jump_held or input.move_y < -0.1))
		else:
			var hit_ty: int = floori((ny - HALF_H + 0.05) / TILE_SIZE)
			pos.y = float(hit_ty + 1) * TILE_SIZE + HALF_H
			if impact_spd > 90.0:
				var dmg_c: float = (impact_spd - 65.0) * 0.25
				last_impact_damage += take_hull_damage(dmg_c, player)
			vel.y = 0.0

	# Soft ceiling on Moon during initial approach so holding W never auto-returns to Planet
	if chunk_mgr.active_body == "moon" and topo != null and (not return_armed):
		var ceil_y: float = float(topo.sky_top_y - 24) * TILE_SIZE
		if pos.y < ceil_y:
			pos.y = ceil_y
			if vel.y < 0.0:
				vel.y = 0.0

	if topo != null and topo.wrap_x:
		pos.x = topo.wrap_world_x(pos.x)

	if boarded and player != null:
		player.in_rocket = true
		player.pos = pos
		player.vel = vel
		player.on_ground = on_ground
		player.fall_peak_y = pos.y
		player.last_fall_damage = 0.0

	# Intentional Planet <-> Moon transitions with progressive prefetch
	if boarded and transition_cooldown <= 0.0 and topo != null:
		var ty: int = floori(pos.y / TILE_SIZE)
		if chunk_mgr.active_body == "planet" and flight_state == "planet_ascent":
			if ty < topo.sky_top_y - 32:
				_prefetch_target_body(chunk_mgr, "moon")
			if ty <= topo.space_top_y and vel.y <= 0.0:
				_transfer_to_body(chunk_mgr, player, "moon")
				result["transitioned"] = true
				result["body"] = "moon"
		elif chunk_mgr.active_body == "moon" and flight_state == "moon_return_ascent" and return_armed:
			if ty < topo.sky_top_y - 36:
				_prefetch_target_body(chunk_mgr, "planet")
			if ty <= topo.sky_top_y - 84 and vel.y <= 0.0:
				_transfer_to_body(chunk_mgr, player, "planet")
				result["transitioned"] = true
				result["body"] = "planet"

	result["state"] = flight_state
	result["impact_damage"] = last_impact_damage
	return result


func _prefetch_target_body(chunk_mgr: ChunkManager, target_body: String) -> void:
	var target_topo: WorldTopology = chunk_mgr.get_topology_for(target_body)
	var p_topo: WorldTopology = chunk_mgr.planet_topology
	if target_topo == null or p_topo == null or chunk_mgr.orbital_state == null:
		return
	var entry_x: float = 0.0
	var entry_ty: int = target_topo.sky_top_y + 16
	if target_body == "moon":
		entry_x = chunk_mgr.orbital_state.get_moon_entry_x(chunk_mgr.moon_topology, p_topo, pos.x)
	else:
		entry_x = chunk_mgr.orbital_state.get_moon_planet_x(p_topo)
	var cc: Vector2i = ChunkManager.world_to_chunk(floori(entry_x / TILE_SIZE), entry_ty)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			chunk_mgr.enqueue_prefetch(cc + Vector2i(dx, dy), target_body)


func _transfer_to_body(chunk_mgr: ChunkManager, player: PlayerEntity, target_body: String) -> void:
	var p_topo: WorldTopology = chunk_mgr.planet_topology
	var m_topo: WorldTopology = chunk_mgr.moon_topology
	var new_x: float = pos.x
	var new_y: float = 0.0
	if target_body == "moon":
		new_x = chunk_mgr.orbital_state.get_moon_entry_x(m_topo, p_topo, pos.x)
		new_y = float(m_topo.sky_top_y - 10) * TILE_SIZE
		vel.y = clampf(vel.y * 0.25, -40.0, 60.0)
		flight_state = "lunar_approach"
		return_armed = false
		# Keep full manual thrust/rotation control on arrival; only return trigger is blocked until landed!
		require_thrust_release = false
	else:
		new_x = chunk_mgr.orbital_state.get_moon_planet_x(p_topo)
		new_y = float(p_topo.space_top_y + 28) * TILE_SIZE
		vel.y = clampf(absf(vel.y) * 0.35, 30.0, 120.0)
		flight_state = "planet_descent"
		return_armed = false
		require_thrust_release = true

	chunk_mgr.switch_active_body(target_body)
	body = target_body
	pos = Vector2(new_x, new_y)
	on_ground = false
	transition_cooldown = 1.6
	chunk_mgr.ensure_chunks_around(pos, 1)
	if player != null:
		player.pos = pos
		player.vel = vel
		player.fall_peak_y = pos.y


func _collides(cpos: Vector2, chunk_mgr: ChunkManager) -> bool:
	var left: float = cpos.x - HALF_W + 0.05
	var right: float = cpos.x + HALF_W - 0.05
	var top: float = cpos.y - HALF_H + 0.05
	var bottom: float = cpos.y + HALF_H - 0.05
	for ty in range(floori(top / TILE_SIZE), floori(bottom / TILE_SIZE) + 1):
		for tx in range(floori(left / TILE_SIZE), floori(right / TILE_SIZE) + 1):
			if chunk_mgr.is_solid_at(tx, ty):
				return true
	return false


func _collides_player_aabb(cpos: Vector2, chunk_mgr: ChunkManager) -> bool:
	var left: float = cpos.x - PlayerEntity.HALF_W + 0.05
	var right: float = cpos.x + PlayerEntity.HALF_W - 0.05
	var top: float = cpos.y - PlayerEntity.HALF_H + 0.05
	var bottom: float = cpos.y + PlayerEntity.HALF_H - 0.05
	for ty in range(floori(top / TILE_SIZE), floori(bottom / TILE_SIZE) + 1):
		for tx in range(floori(left / TILE_SIZE), floori(right / TILE_SIZE) + 1):
			if chunk_mgr.is_solid_at(tx, ty):
				return true
	return false


func to_render_dict() -> Dictionary:
	return {
		"active": active,
		"boarded": boarded,
		"rocket_unlocked": rocket_unlocked,
		"body": body,
		"flight_state": flight_state,
		"flight_label": get_flight_state_label(),
		"fuel": fuel,
		"max_fuel": max_fuel,
		"hull_hp": hull_hp,
		"max_hull_hp": max_hull_hp,
		"hull_hurt_timer": hull_hurt_timer,
		"return_armed": return_armed,
		"pos": pos,
		"vel": vel,
		"angle": angle,
		"thrusting": thrusting
	}


func to_save_dict() -> Dictionary:
	return {
		"active": active,
		"boarded": boarded,
		"rocket_unlocked": rocket_unlocked,
		"body": body,
		"flight_state": flight_state,
		"return_armed": return_armed,
		"fuel": fuel,
		"hull_hp": hull_hp,
		"x": pos.x,
		"y": pos.y,
		"vx": vel.x,
		"vy": vel.y
	}


func from_save_dict(d: Dictionary) -> void:
	active = bool(d.get("active", false))
	boarded = bool(d.get("boarded", false))
	rocket_unlocked = bool(d.get("rocket_unlocked", active))
	body = str(d.get("body", "planet"))
	flight_state = str(d.get("flight_state", "landed_moon" if body == "moon" else "parked"))
	return_armed = bool(d.get("return_armed", body == "moon"))
	fuel = clampf(float(d.get("fuel", max_fuel)), 0.0, max_fuel)
	hull_hp = clampf(float(d.get("hull_hp", max_hull_hp)), 0.0, max_hull_hp)
	hull_hurt_timer = 0.0
	hull_iframe_timer = 0.0
	require_thrust_release = false
	pos = Vector2(float(d.get("x", 0.0)), float(d.get("y", 0.0)))
	vel = Vector2(float(d.get("vx", 0.0)), float(d.get("vy", 0.0)))
	on_ground = false
	thrusting = false
	angle = 0.0
	transition_cooldown = 0.5
