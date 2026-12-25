class_name GridPhysics
extends RefCounted

## Side-view AABB physics on 16x16 tile grid with 1-tile auto-step & Dodge Roll.

const TILE_SIZE: float = 16.0
const GRAVITY: float = 960.0
const MAX_FALL_SPEED: float = 560.0
const MOVE_SPEED: float = 160.0
const JUMP_VELOCITY: float = -415.0
const GROUND_ACCEL: float = 1650.0
const GROUND_FRICTION: float = 1850.0
const AIR_ACCEL: float = 1100.0
const AIR_FRICTION: float = 420.0
const COYOTE_TIME: float = 0.10
const JUMP_BUFFER_TIME: float = 0.12
const LADDER_SPEED: float = 135.0
const SAFE_FALL_TILES: float = 12.0
const FALL_DMG_PER_TILE: float = 8.0

const DODGE_SPEED: float = 310.0
const DODGE_DURATION: float = 0.22
const DODGE_IFRAMES: float = 0.20
const DODGE_COOLDOWN: float = 0.42
const DODGE_STAMINA_COST: float = 25.0
const STAMINA_REGEN_PER_SEC: float = 26.0
const ENERGY_REGEN_PER_SEC: float = 8.0


static func tick_player_timers(player: PlayerEntity, dt: float) -> void:
	# Always tick damage/invulnerability/status timers even while boarded inside rocket
	player.step_visual_offset_y = move_toward(player.step_visual_offset_y, 0.0, 140.0 * dt)
	player.iframe_timer = maxf(0.0, player.iframe_timer - dt)
	player.dodge_cooldown = maxf(0.0, player.dodge_cooldown - dt)
	player.attack_anim_timer = maxf(0.0, player.attack_anim_timer - dt)
	player.attack_cooldown = maxf(0.0, player.attack_cooldown - dt)
	player.parry_window = maxf(0.0, player.parry_window - dt)
	player.parry_cooldown = maxf(0.0, player.parry_cooldown - dt)
	player.hurt_timer = maxf(0.0, player.hurt_timer - dt)
	player.potion_cooldown = maxf(0.0, player.potion_cooldown - dt)
	player.bard_buff_timer = maxf(0.0, player.bard_buff_timer - dt)
	player.stealth_timer = maxf(0.0, player.stealth_timer - dt)
	player.anim_time += dt
	var e_regen: float = ENERGY_REGEN_PER_SEC + (8.0 if player.bard_buff_timer > 0.0 else 0.0)
	player.energy = minf(player.max_energy, player.energy + e_regen * dt)


static func step_player(player: PlayerEntity, input: InputState, chunk_mgr: ChunkManager, dt: float) -> void:
	# Update hotbar slot if requested
	if input.hotbar_slot >= 0 and input.hotbar_slot < Inventory.HOTBAR_SIZE:
		player.selected_slot = input.hotbar_slot

	var was_on_ground: bool = player.on_ground
	player.last_fall_damage = 0.0
	if player.on_ground or player.on_ladder:
		player.fall_peak_y = player.pos.y
	else:
		player.fall_peak_y = minf(player.fall_peak_y, player.pos.y)

	# Cooldowns & regeneration
	tick_player_timers(player, dt)

	# Coyote time & Jump buffer
	if player.on_ground or player.on_ladder:
		player.coyote_timer = COYOTE_TIME
	else:
		player.coyote_timer = maxf(0.0, player.coyote_timer - dt)

	if input.jump_pressed:
		player.jump_buffer_timer = JUMP_BUFFER_TIME
	else:
		player.jump_buffer_timer = maxf(0.0, player.jump_buffer_timer - dt)

	# Facing direction
	if absf(input.move_x) > 0.05 and player.dodge_timer <= 0.0:
		player.facing = 1 if input.move_x > 0.0 else -1

	# Trigger Dodge Roll (i-frames + stamina)
	if input.dodge_pressed and player.dodge_timer <= 0.0 and player.dodge_cooldown <= 0.0:
		if player.stamina >= DODGE_STAMINA_COST:
			player.stamina -= DODGE_STAMINA_COST
			player.dodge_timer = DODGE_DURATION
			player.iframe_timer = DODGE_IFRAMES
			player.dodge_cooldown = DODGE_COOLDOWN
			player.dodge_dir = (1 if input.move_x > 0.0 else -1) if absf(input.move_x) > 0.05 else player.facing
			player.facing = player.dodge_dir
			player.on_ladder = false

	# Ladder engagement
	var over_ladder: bool = _is_overlapping_ladder(player.pos, chunk_mgr)
	if over_ladder and (absf(input.move_y) > 0.1 or player.on_ladder):
		player.on_ladder = true
		player.coyote_timer = COYOTE_TIME
	elif not over_ladder:
		player.on_ladder = false

	# Horizontal velocity (smooth acceleration & friction)
	if player.dodge_timer > 0.0:
		player.dodge_timer = maxf(0.0, player.dodge_timer - dt)
		player.vel.x = float(player.dodge_dir) * DODGE_SPEED
	else:
		var target_vx: float = clampf(input.move_x, -1.0, 1.0) * MOVE_SPEED * player.move_speed_mult
		var rate: float = (GROUND_ACCEL if absf(target_vx) > 0.1 else GROUND_FRICTION) if (player.on_ground or player.on_ladder) else (AIR_ACCEL if absf(target_vx) > 0.1 else AIR_FRICTION)
		player.vel.x = move_toward(player.vel.x, target_vx, rate * dt)
		player.stamina = minf(player.max_stamina, player.stamina + STAMINA_REGEN_PER_SEC * dt)

	# Jump (with Coyote Time + Jump Buffer)
	if player.jump_buffer_timer > 0.0 and player.coyote_timer > 0.0:
		player.vel.y = JUMP_VELOCITY
		player.on_ground = false
		player.on_ladder = false
		player.coyote_timer = 0.0
		player.jump_buffer_timer = 0.0
	elif input.jump_released and player.vel.y < -140.0 and not player.on_ladder:
		player.vel.y *= 0.55

	# Vertical velocity (Ladder vs Gravity scaled smoothly by biome/layer)
	var grav_g: float = chunk_mgr.get_gravity_scale_at(player.pos)
	if player.on_ladder:
		player.vel.y = clampf(input.move_y, -1.0, 1.0) * LADDER_SPEED
	else:
		var eff_max_fall: float = MAX_FALL_SPEED * maxf(0.32, sqrt(grav_g))
		player.vel.y = minf(eff_max_fall, player.vel.y + GRAVITY * grav_g * dt)

	# Move X with 1-tile auto-step
	var dx: float = player.vel.x * dt
	if absf(dx) > 0.0001:
		var target_x: Vector2 = Vector2(player.pos.x + dx, player.pos.y)
		if not _collides_aabb(target_x, chunk_mgr):
			player.pos.x = target_x.x
		elif player.on_ground:
			# Try smooth auto-step up 1 tile (16 px), verifying ceiling clearance above current position first
			var head_clear: Vector2 = Vector2(player.pos.x, player.pos.y - TILE_SIZE)
			var step_pos: Vector2 = Vector2(player.pos.x + dx, player.pos.y - TILE_SIZE)
			if not _collides_aabb(head_clear, chunk_mgr) and not _collides_aabb(step_pos, chunk_mgr):
				player.pos = step_pos
				player.step_visual_offset_y = minf(TILE_SIZE, player.step_visual_offset_y + TILE_SIZE)
			else:
				player.vel.x = 0.0
		else:
			player.vel.x = 0.0

	# Move Y (solid blocks + one-way platforms)
	var dy: float = player.vel.y * dt
	var target_y: Vector2 = Vector2(player.pos.x, player.pos.y + dy)
	if not _collides_aabb(target_y, chunk_mgr):
		var landed_plat: bool = false
		if player.vel.y >= 0.0 and not player.on_ladder and input.move_y <= 0.5:
			var prev_bottom: float = player.pos.y + PlayerEntity.HALF_H
			var new_bottom: float = target_y.y + PlayerEntity.HALF_H
			var plat_ty: int = floori((new_bottom - 0.05) / TILE_SIZE)
			var plat_top: float = float(plat_ty) * TILE_SIZE
			if prev_bottom <= plat_top + 2.5 and new_bottom >= plat_top:
				var min_px: int = floori((player.pos.x - PlayerEntity.HALF_W + 0.05) / TILE_SIZE)
				var max_px: int = floori((player.pos.x + PlayerEntity.HALF_W - 0.05) / TILE_SIZE)
				for px in range(min_px, max_px + 1):
					if chunk_mgr.is_platform_at(px, plat_ty):
						player.pos.y = plat_top - PlayerEntity.HALF_H
						player.vel.y = 0.0
						player.on_ground = true
						landed_plat = true
						break
		if not landed_plat:
			# Fix low-gravity grounded flicker (e.g. Moon 0.16g where vel.y*dt = 0.0427 < 0.05 epsilon)
			var kept_ground: bool = false
			if was_on_ground and player.vel.y >= 0.0 and not player.on_ladder and input.move_y <= 0.5:
				var probe_y: Vector2 = Vector2(player.pos.x, player.pos.y + 0.6)
				if _collides_aabb(probe_y, chunk_mgr):
					player.on_ground = true
					player.vel.y = 0.0
					kept_ground = true
			if not kept_ground:
				player.pos.y = target_y.y
				player.on_ground = false
	else:
		if player.vel.y > 0.0:
			var bottom_y: float = target_y.y + PlayerEntity.HALF_H - 0.05
			var hit_tile_y: int = floori(bottom_y / TILE_SIZE)
			player.pos.y = float(hit_tile_y) * TILE_SIZE - PlayerEntity.HALF_H
			player.on_ground = true
		else:
			var top_y: float = target_y.y - PlayerEntity.HALF_H + 0.05
			var hit_tile_y: int = floori(top_y / TILE_SIZE)
			player.pos.y = float(hit_tile_y + 1) * TILE_SIZE + PlayerEntity.HALF_H
		player.vel.y = 0.0

	# Horizontal wrap for finite cylindrical worlds + hard vertical floor above planetary core
	var topo: WorldTopology = chunk_mgr.get_active_topology()
	if topo != null:
		if topo.wrap_x:
			player.pos.x = topo.wrap_world_x(player.pos.x)
		var max_y: float = float(topo.bottom_y - 6) * TILE_SIZE - PlayerEntity.HALF_H
		if player.pos.y > max_y:
			player.pos.y = max_y
			if player.vel.y > 0.0:
				player.vel.y = 0.0
			player.on_ground = true

	# Animation timer & Fall damage resolution
	if player.on_ladder:
		player.fall_peak_y = player.pos.y
	elif not was_on_ground and player.on_ground and player.fall_peak_y < INF:
		var fall_tiles: float = (player.pos.y - player.fall_peak_y) / TILE_SIZE
		var eff_safe_fall: float = SAFE_FALL_TILES / maxf(0.20, grav_g)
		if fall_tiles > eff_safe_fall and not player.is_invulnerable():
			var raw_fall_dmg: float = (fall_tiles - eff_safe_fall) * FALL_DMG_PER_TILE * grav_g
			var f_res: Dictionary = CombatSystem.resolve_damage_to_player(player, raw_fall_dmg, false)
			player.last_fall_damage = float(f_res.get("damage", 0.0))
		player.fall_peak_y = player.pos.y

	if absf(player.vel.x) > 5.0 and player.on_ground and player.dodge_timer <= 0.0:
		player.walk_anim_time += dt
	else:
		player.walk_anim_time = 0.0


static func _is_overlapping_ladder(center_pos: Vector2, chunk_mgr: ChunkManager) -> bool:
	var left: float = center_pos.x - PlayerEntity.HALF_W + 3.0
	var right: float = center_pos.x + PlayerEntity.HALF_W - 3.0
	var top: float = center_pos.y - PlayerEntity.HALF_H + 4.0
	var bottom: float = center_pos.y + PlayerEntity.HALF_H - 2.0
	for ty in range(floori(top / TILE_SIZE), floori(bottom / TILE_SIZE) + 1):
		for tx in range(floori(left / TILE_SIZE), floori(right / TILE_SIZE) + 1):
			if chunk_mgr.is_ladder_at(tx, ty):
				return true
	return false


static func _collides_aabb(center_pos: Vector2, chunk_mgr: ChunkManager) -> bool:
	var left: float = center_pos.x - PlayerEntity.HALF_W + 0.05
	var right: float = center_pos.x + PlayerEntity.HALF_W - 0.05
	var top: float = center_pos.y - PlayerEntity.HALF_H + 0.05
	var bottom: float = center_pos.y + PlayerEntity.HALF_H - 0.05

	var min_tx: int = floori(left / TILE_SIZE)
	var max_tx: int = floori(right / TILE_SIZE)
	var min_ty: int = floori(top / TILE_SIZE)
	var max_ty: int = floori(bottom / TILE_SIZE)

	for ty in range(min_ty, max_ty + 1):
		for tx in range(min_tx, max_tx + 1):
			if chunk_mgr.is_solid_at(tx, ty):
				return true
	return false
