class_name GridPhysics
extends RefCounted

## Side-view AABB physics on 16x16 tile grid with 1-tile auto-step & Elden-style Dodge Roll.

const TILE_SIZE: float = 16.0
const GRAVITY: float = 960.0
const MAX_FALL_SPEED: float = 560.0
const MOVE_SPEED: float = 160.0
const JUMP_VELOCITY: float = -415.0

const DODGE_SPEED: float = 310.0
const DODGE_DURATION: float = 0.22
const DODGE_IFRAMES: float = 0.20
const DODGE_COOLDOWN: float = 0.42
const DODGE_STAMINA_COST: float = 25.0
const STAMINA_REGEN_PER_SEC: float = 26.0
const ENERGY_REGEN_PER_SEC: float = 8.0


static func step_player(player: PlayerEntity, input: InputState, chunk_mgr: ChunkManager, dt: float) -> void:
	# Update hotbar slot if requested
	if input.hotbar_slot >= 0 and input.hotbar_slot < Inventory.HOTBAR_SIZE:
		player.selected_slot = input.hotbar_slot

	# Cooldowns & regeneration
	player.iframe_timer = maxf(0.0, player.iframe_timer - dt)
	player.dodge_cooldown = maxf(0.0, player.dodge_cooldown - dt)
	player.attack_anim_timer = maxf(0.0, player.attack_anim_timer - dt)
	player.parry_window = maxf(0.0, player.parry_window - dt)
	player.parry_cooldown = maxf(0.0, player.parry_cooldown - dt)
	player.hurt_timer = maxf(0.0, player.hurt_timer - dt)
	player.potion_cooldown = maxf(0.0, player.potion_cooldown - dt)
	player.anim_time += dt
	player.energy = minf(player.max_energy, player.energy + ENERGY_REGEN_PER_SEC * dt)

	# Facing direction
	if absf(input.move_x) > 0.05 and player.dodge_timer <= 0.0:
		player.facing = 1 if input.move_x > 0.0 else -1

	# Trigger Dodge Roll (Elden Ring style i-frames + stamina)
	if input.dodge_pressed and player.dodge_timer <= 0.0 and player.dodge_cooldown <= 0.0:
		if player.stamina >= DODGE_STAMINA_COST:
			player.stamina -= DODGE_STAMINA_COST
			player.dodge_timer = DODGE_DURATION
			player.iframe_timer = DODGE_IFRAMES
			player.dodge_cooldown = DODGE_COOLDOWN
			player.dodge_dir = (1 if input.move_x > 0.0 else -1) if absf(input.move_x) > 0.05 else player.facing

	# Horizontal velocity
	if player.dodge_timer > 0.0:
		player.dodge_timer = maxf(0.0, player.dodge_timer - dt)
		player.vel.x = float(player.dodge_dir) * DODGE_SPEED
	else:
		player.vel.x = clampf(input.move_x, -1.0, 1.0) * MOVE_SPEED
		player.stamina = minf(player.max_stamina, player.stamina + STAMINA_REGEN_PER_SEC * dt)

	# Jump
	if input.jump_pressed and player.on_ground:
		player.vel.y = JUMP_VELOCITY
		player.on_ground = false

	# Gravity
	player.vel.y = minf(MAX_FALL_SPEED, player.vel.y + GRAVITY * dt)

	# Move X with 1-tile auto-step
	var dx: float = player.vel.x * dt
	if absf(dx) > 0.0001:
		var target_x: Vector2 = Vector2(player.pos.x + dx, player.pos.y)
		if not _collides_aabb(target_x, chunk_mgr):
			player.pos.x = target_x.x
		elif player.on_ground:
			# Try auto-step up 1 tile (16 px)
			var step_pos: Vector2 = Vector2(player.pos.x + dx, player.pos.y - TILE_SIZE)
			if not _collides_aabb(step_pos, chunk_mgr):
				# Snap down gently onto the top of that step tile
				player.pos = step_pos
			else:
				player.vel.x = 0.0
		else:
			player.vel.x = 0.0

	# Move Y
	var dy: float = player.vel.y * dt
	var target_y: Vector2 = Vector2(player.pos.x, player.pos.y + dy)
	if not _collides_aabb(target_y, chunk_mgr):
		player.pos.y = target_y.y
		player.on_ground = false
	else:
		if player.vel.y > 0.0:
			# Snap feet cleanly to tile top (160.0 - HALF_H = 149.0)
			var bottom_y: float = target_y.y + PlayerEntity.HALF_H - 0.05
			var hit_tile_y: int = floori(bottom_y / TILE_SIZE)
			player.pos.y = float(hit_tile_y) * TILE_SIZE - PlayerEntity.HALF_H
			player.on_ground = true
		else:
			var top_y: float = target_y.y - PlayerEntity.HALF_H + 0.05
			var hit_tile_y: int = floori(top_y / TILE_SIZE)
			player.pos.y = float(hit_tile_y + 1) * TILE_SIZE + PlayerEntity.HALF_H
		player.vel.y = 0.0

	# Animation timer
	if absf(player.vel.x) > 5.0 and player.on_ground and player.dodge_timer <= 0.0:
		player.walk_anim_time += dt
	else:
		player.walk_anim_time = 0.0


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
