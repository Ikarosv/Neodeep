class_name EnemyManager
extends RefCounted

## Manages common enemies, projectiles, and Boss 01 (Vigia da Raiz Férrea) Elden-style AI.

const TILE_SIZE: float = 16.0
const GRAVITY: float = 920.0
const MAX_FALL_SPEED: float = 520.0
const MAX_COMMON_ENEMIES: int = 6
const SPAWN_INTERVAL: float = 7.5
const DESPAWN_DIST: float = 960.0

var enemies: Dictionary = {} # id -> EnemyEntity
var projectiles: Array[Dictionary] = []
var active_boss_id: int = -1

var _next_id: int = 1
var _next_proj_id: int = 1
var _spawn_timer: float = 3.0


func clear() -> void:
	enemies.clear()
	projectiles.clear()
	active_boss_id = -1
	_next_id = 1
	_next_proj_id = 1
	_spawn_timer = 3.0


func get_active_boss() -> EnemyEntity:
	if active_boss_id != -1 and enemies.has(active_boss_id):
		return enemies[active_boss_id] as EnemyEntity
	for k in enemies.keys():
		var e: EnemyEntity = enemies[k] as EnemyEntity
		if e.is_boss and e.hp > 0.0:
			active_boss_id = e.id
			return e
	active_boss_id = -1
	return null


func spawn_enemy(kind: String, world_pos: Vector2, coop_players: int = 1, data_loader: DataLoader = null) -> EnemyEntity:
	var e: EnemyEntity = EnemyEntity.new()
	e.id = _next_id
	_next_id += 1
	e.kind = kind
	e.pos = world_pos

	if kind == "slime_voltaic":
		e.name = "Slime Voltaico"
		e.width = 26.0
		e.height = 22.0
		e.max_hp = 65.0
		e.hp = e.max_hp
		e.max_poise = 35.0
	elif kind == "cavern_wraith":
		e.name = "Espectro de Caverna"
		e.width = 26.0
		e.height = 38.0
		e.max_hp = 95.0
		e.hp = e.max_hp
		e.max_poise = 45.0
	elif kind == "boss_ironroot_warden":
		e.name = "Vigia da Raiz Férrea"
		e.is_boss = true
		e.width = 56.0
		e.height = 92.0
		var base_hp: float = 1800.0
		var base_poise: float = 120.0
		if data_loader != null:
			for b_val in data_loader.bosses:
				var bdef: Dictionary = b_val
				if str(bdef.get("id", "")) == kind:
					base_hp = float(bdef.get("hp", 1800.0))
					base_poise = float(bdef.get("poise", 120.0))
					e.name = str(bdef.get("name", e.name))
					break
		var scale_mult: float = 1.0 + 0.4 * float(maxi(0, coop_players - 1))
		e.max_hp = base_hp * scale_mult
		e.hp = e.max_hp
		e.max_poise = base_poise
		e.ai_cooldown = 1.0
		active_boss_id = e.id

	enemies[e.id] = e
	return e


func spawn_boss_ironroot(near_pos: Vector2, coop_players: int, data_loader: DataLoader = null) -> EnemyEntity:
	if get_active_boss() != null:
		return null
	var spawn_p: Vector2 = near_pos + Vector2(180.0, -70.0)
	return spawn_enemy("boss_ironroot_warden", spawn_p, coop_players, data_loader)


func spawn_player_projectile(
	owner_pid: int,
	kind: String,
	origin: Vector2,
	dir: Vector2,
	damage: float,
	stagger: float
) -> void:
	var n_dir: Vector2 = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	var speed: float = 340.0 if kind == "arrow" else 280.0
	var p: Dictionary = {
		"id": _next_proj_id,
		"owner_enemy": false,
		"owner_pid": owner_pid,
		"kind": kind,
		"x": origin.x,
		"y": origin.y,
		"vx": n_dir.x * speed,
		"vy": n_dir.y * speed,
		"r": 5.0 if kind == "arrow" else 6.0,
		"dmg": damage,
		"stagger": stagger,
		"can_parry": false,
		"age": 0.0,
		"max_age": 1.6,
		"delay": 0.0
	}
	_next_proj_id += 1
	projectiles.append(p)


func player_melee_attack(player: PlayerEntity, item_def: Dictionary, aim_world: Vector2) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	if player == null:
		return hits

	var dir_x: float = aim_world.x - player.pos.x
	var swing_dir: int = 1 if dir_x >= 0.0 else -1
	player.facing = swing_dir

	var tier: int = int(item_def.get("tier", 0))
	var reach: float = 52.0 + float(tier) * 8.0
	var arc_center: Vector2 = player.pos + Vector2(float(swing_dir) * (reach * 0.45), -2.0)

	for k in enemies.keys():
		var e: EnemyEntity = enemies[k] as EnemyEntity
		if e.hp <= 0.0:
			continue
		var dx: float = absf(e.pos.x - arc_center.x)
		var dy: float = absf(e.pos.y - arc_center.y)
		if dx <= (reach * 0.65 + e.half_w()) and dy <= (34.0 + e.half_h()):
			var res: Dictionary = CombatSystem.calc_weapon_hit(item_def, player, e.is_staggered())
			var kb: Vector2 = Vector2(float(swing_dir) * 140.0, -110.0)
			var apply_res: Dictionary = e.apply_hit(float(res["damage"]), float(res["stagger"]), kb)
			hits.append({
				"enemy": e,
				"damage": float(res["damage"]),
				"is_crit": bool(res["is_crit"]),
				"staggered": bool(apply_res["staggered"]),
				"killed": bool(apply_res["killed"]),
				"phase2": bool(apply_res["phase2"])
			})
	return hits


func step(
	dt: float,
	chunk_mgr: ChunkManager,
	players: Dictionary,
	drop_mgr: DropManager,
	day_night: DayNightCycle,
	data_loader: DataLoader,
	is_host: bool
) -> Array[String]:
	var events: Array[String] = []
	if chunk_mgr == null:
		return events

	if is_host:
		_step_spawner(dt, chunk_mgr, players, day_night)

	var dead_ids: Array[int] = []
	for k in enemies.keys():
		var e: EnemyEntity = enemies[k] as EnemyEntity
		if e.hp <= 0.0:
			dead_ids.append(e.id)
			continue
		e.anim_time += dt
		e.hurt_flash = maxf(0.0, e.hurt_flash - dt)

		if is_host:
			var target: PlayerEntity = _find_nearest_player(e.pos, players)
			if not e.is_boss and (target == null or e.pos.distance_to(target.pos) > DESPAWN_DIST):
				dead_ids.append(e.id)
				continue
			if e.stagger_timer > 0.0:
				e.stagger_timer = maxf(0.0, e.stagger_timer - dt)
				e.vel.x = move_toward(e.vel.x, 0.0, 480.0 * dt)
				if e.stagger_timer <= 0.0:
					e.state = "idle"
					e.ai_cooldown = 0.55
			elif e.kind == "boss_ironroot_warden":
				_step_boss_ironroot(e, target, players, dt, events)
			elif e.kind == "slime_voltaic":
				_step_slime(e, target, players, dt, events)
			elif e.kind == "cavern_wraith":
				_step_wraith(e, target, players, dt, events)

			_move_enemy(e, chunk_mgr, dt)

	for eid in dead_ids:
		if enemies.has(eid):
			var dead_e: EnemyEntity = enemies[eid] as EnemyEntity
			if is_host and dead_e.hp <= 0.0:
				_handle_enemy_death(dead_e, players, drop_mgr, events)
			if eid == active_boss_id:
				active_boss_id = -1
			enemies.erase(eid)

	if is_host:
		_step_projectiles(dt, chunk_mgr, players, drop_mgr, events)
		_check_player_respawns(chunk_mgr, players, events)

	return events


func _step_spawner(dt: float, chunk_mgr: ChunkManager, players: Dictionary, day_night: DayNightCycle) -> void:
	var common_count: int = 0
	for e_val in enemies.values():
		if not (e_val as EnemyEntity).is_boss:
			common_count += 1
	if common_count >= MAX_COMMON_ENEMIES or players.is_empty():
		return
	_spawn_timer -= dt
	if _spawn_timer > 0.0:
		return
	_spawn_timer = SPAWN_INTERVAL

	var p_vals: Array = players.values()
	var pl: PlayerEntity = p_vals[randi() % p_vals.size()] as PlayerEntity
	var pty: int = floori(pl.pos.y / TILE_SIZE)
	var is_underground: bool = pty > 22
	var is_night: bool = day_night != null and day_night.is_night()
	if not is_underground and not is_night:
		return

	var side: int = -1 if randf() < 0.5 else 1
	var wx: int = floori(pl.pos.x / TILE_SIZE) + side * randi_range(16, 24)
	var spawn_kind: String = "cavern_wraith" if is_underground else "slime_voltaic"

	if spawn_kind == "slime_voltaic":
		var sy: int = chunk_mgr.world_gen.get_surface_y(wx)
		if not chunk_mgr.is_solid_at(wx, sy - 1) and not chunk_mgr.is_solid_at(wx, sy - 2):
			spawn_enemy(spawn_kind, Vector2((float(wx) + 0.5) * TILE_SIZE, float(sy - 2) * TILE_SIZE))
	else:
		for wy_off in range(-6, 7):
			var wy: int = pty + wy_off
			if not chunk_mgr.is_solid_at(wx, wy) and not chunk_mgr.is_solid_at(wx, wy - 1) and not chunk_mgr.is_solid_at(wx, wy - 2):
				spawn_enemy(spawn_kind, Vector2((float(wx) + 0.5) * TILE_SIZE, float(wy) * TILE_SIZE))
				return


func _step_slime(e: EnemyEntity, target: PlayerEntity, players: Dictionary, dt: float, events: Array[String]) -> void:
	e.ai_cooldown = maxf(0.0, e.ai_cooldown - dt)
	if target != null and e.on_ground and e.ai_cooldown <= 0.0:
		e.facing = 1 if target.pos.x >= e.pos.x else -1
		e.vel = Vector2(float(e.facing) * 115.0, -255.0)
		e.on_ground = false
		e.ai_cooldown = 1.45
	elif e.on_ground:
		e.vel.x = move_toward(e.vel.x, 0.0, 320.0 * dt)
	_check_contact_damage(e, players, 14.0, true, events)


func _step_wraith(e: EnemyEntity, target: PlayerEntity, players: Dictionary, dt: float, events: Array[String]) -> void:
	if target != null:
		var dir: Vector2 = (target.pos - e.pos)
		e.facing = 1 if dir.x >= 0.0 else -1
		var target_vel: Vector2 = dir.normalized() * 82.0
		e.vel = e.vel.lerp(target_vel, minf(1.0, dt * 4.0))
	_check_contact_damage(e, players, 20.0, true, events)


func _step_boss_ironroot(e: EnemyEntity, target: PlayerEntity, players: Dictionary, dt: float, events: Array[String]) -> void:
	if target == null:
		e.vel.x = 0.0
		return

	if e.state == "phase2_roar":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			events.append("Vigia da Raiz Férrea entrou em FASE 2!")
			_spawn_boss_hazard("shockwave", e.pos + Vector2(-24.0, 36.0), Vector2(-190.0, 0.0), 26.0, 0.0, false)
			_spawn_boss_hazard("shockwave", e.pos + Vector2(24.0, 36.0), Vector2(190.0, 0.0), 26.0, 0.0, false)
			_spawn_boss_hazard("spore_orb", e.pos + Vector2(0.0, -20.0), (target.pos - e.pos).normalized() * 95.0, 20.0, 0.0, false)
			e.state = "idle"
			e.telegraph_color = "none"
			e.ai_cooldown = 0.70
		return

	if e.state == "idle":
		e.telegraph_color = "none"
		e.facing = 1 if target.pos.x >= e.pos.x else -1
		var dist_x: float = absf(target.pos.x - e.pos.x)
		e.vel.x = float(e.facing) * 62.0 if dist_x > 64.0 else 0.0
		e.ai_cooldown -= dt
		if e.ai_cooldown <= 0.0:
			var seq: Array[String] = ["sweep", "delayed_slam", "charge", "root_spikes"]
			var pick: String = seq[e.cycle_idx % seq.size()]
			if dist_x > 175.0 and (pick == "sweep" or pick == "delayed_slam"):
				pick = "charge" if (e.cycle_idx % 2 == 0) else "root_spikes"
			e.cycle_idx += 1
			e.attack_type = pick
			e.attack_did_hit = false
			e.vel.x = 0.0
			if pick == "sweep":
				e.state = "sweep_windup"
				e.state_timer = 0.35
				e.telegraph_color = "white"
			elif pick == "delayed_slam":
				e.state = "slam_hold"
				e.state_timer = 0.75
				e.telegraph_color = "amber"
			elif pick == "charge":
				e.state = "charge_windup"
				e.state_timer = 0.50
				e.telegraph_color = "amber"
			else:
				e.state = "spikes_cast"
				e.state_timer = 0.40
				e.telegraph_color = "crimson"
		return

	if e.state == "sweep_windup":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			e.state = "sweep_hit"
			e.state_timer = 0.22
			e.telegraph_color = "crimson"
			_boss_hit_box(e, e.pos + Vector2(float(e.facing) * 44.0, 4.0), Vector2(46.0, 42.0), 26.0, true, players, events)
	elif e.state == "sweep_hit":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			if e.phase == 2 and e.attack_type == "sweep":
				e.attack_type = "combo_slam"
				e.state = "slam_hold"
				e.state_timer = 0.55
				e.telegraph_color = "amber"
				e.attack_did_hit = false
			else:
				e.state = "idle"
				e.telegraph_color = "none"
				e.ai_cooldown = 0.85 if e.phase == 1 else 0.60
	elif e.state == "slam_hold":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			e.state = "slam_impact"
			e.state_timer = 0.32
			e.telegraph_color = "crimson"
			_boss_hit_box(e, e.pos + Vector2(float(e.facing) * 40.0, 12.0), Vector2(54.0, 44.0), 38.0, false, players, events)
			if e.phase == 2:
				_spawn_boss_hazard("shockwave", e.pos + Vector2(-28.0, 36.0), Vector2(-210.0, 0.0), 26.0, 0.0, false)
				_spawn_boss_hazard("shockwave", e.pos + Vector2(28.0, 36.0), Vector2(210.0, 0.0), 26.0, 0.0, false)
	elif e.state == "slam_impact":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			e.state = "idle"
			e.telegraph_color = "none"
			e.ai_cooldown = 1.05 if e.phase == 1 else 0.75
	elif e.state == "charge_windup":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			e.state = "charge_dash"
			e.state_timer = 0.55
			e.telegraph_color = "crimson"
			e.vel.x = float(e.facing) * 290.0
	elif e.state == "charge_dash":
		e.state_timer -= dt
		_boss_hit_box(e, e.pos, Vector2(e.half_w() + 6.0, e.half_h()), 28.0, false, players, events)
		if e.state_timer <= 0.0:
			e.vel.x = 0.0
			e.state = "idle"
			e.telegraph_color = "none"
			e.ai_cooldown = 0.95 if e.phase == 1 else 0.70
	elif e.state == "spikes_cast":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			for i in range(-1, 2):
				var sx: float = target.pos.x + float(i) * 44.0
				var sy: float = e.pos.y + e.half_h() - 16.0
				_spawn_boss_hazard("root_spike", Vector2(sx, sy), Vector2.ZERO, 24.0, 0.45, false)
			if e.phase == 2:
				_spawn_boss_hazard("spore_orb", e.pos + Vector2(0.0, -24.0), (target.pos - e.pos).normalized() * 105.0, 18.0, 0.0, false)
			e.state = "idle"
			e.telegraph_color = "none"
			e.ai_cooldown = 1.15 if e.phase == 1 else 0.85


func _boss_hit_box(e: EnemyEntity, center: Vector2, half_ext: Vector2, dmg: float, can_parry: bool, players: Dictionary, events: Array[String]) -> void:
	if e.attack_did_hit:
		return
	var box: Rect2 = Rect2(center - half_ext, half_ext * 2.0)
	var player_hit: bool = false
	for p_val in players.values():
		var pl: PlayerEntity = p_val as PlayerEntity
		var p_rect: Rect2 = Rect2(pl.pos.x - PlayerEntity.HALF_W, pl.pos.y - PlayerEntity.HALF_H, PlayerEntity.WIDTH, PlayerEntity.HEIGHT)
		if box.intersects(p_rect):
			var res: Dictionary = CombatSystem.resolve_damage_to_player(pl, dmg, can_parry)
			if str(res["result"]) == "parry":
				var apply_res: Dictionary = e.apply_hit(0.0, float(res["parry_poise"]), Vector2.ZERO)
				events.append("PARRY! Postura do chefe quebrada!" if bool(apply_res["staggered"]) else "PARRY perfeito!")
				e.attack_did_hit = true
				return
			elif str(res["result"]) == "hit" or str(res["result"]) == "dead":
				player_hit = true
	if player_hit:
		e.attack_did_hit = true


func _check_contact_damage(e: EnemyEntity, players: Dictionary, dmg: float, can_parry: bool, events: Array[String]) -> void:
	var e_rect: Rect2 = Rect2(e.pos.x - e.half_w(), e.pos.y - e.half_h(), e.width, e.height)
	for p_val in players.values():
		var pl: PlayerEntity = p_val as PlayerEntity
		var p_rect: Rect2 = Rect2(pl.pos.x - PlayerEntity.HALF_W, pl.pos.y - PlayerEntity.HALF_H, PlayerEntity.WIDTH, PlayerEntity.HEIGHT)
		if e_rect.intersects(p_rect):
			var res: Dictionary = CombatSystem.resolve_damage_to_player(pl, dmg, can_parry)
			if str(res["result"]) == "parry":
				var kb: Vector2 = Vector2(float(-e.facing) * 180.0, -140.0)
				e.apply_hit(0.0, float(res["parry_poise"]), kb)
				events.append("PARRY!")


func _spawn_boss_hazard(kind: String, origin: Vector2, vel: Vector2, dmg: float, delay: float, can_parry: bool) -> void:
	var max_age: float = 0.85 if kind == "root_spike" else (1.8 if kind == "shockwave" else 3.2)
	var rad: float = 12.0 if kind == "root_spike" else (11.0 if kind == "shockwave" else 8.0)
	projectiles.append({
		"id": _next_proj_id,
		"owner_enemy": true,
		"owner_pid": 0,
		"kind": kind,
		"x": origin.x,
		"y": origin.y,
		"vx": vel.x,
		"vy": vel.y,
		"r": rad,
		"dmg": dmg,
		"stagger": 0.0,
		"can_parry": can_parry,
		"age": 0.0,
		"max_age": max_age,
		"delay": delay
	})
	_next_proj_id += 1


func _step_projectiles(dt: float, chunk_mgr: ChunkManager, players: Dictionary, drop_mgr: DropManager, events: Array[String]) -> void:
	var kept: Array[Dictionary] = []
	for p_val in projectiles:
		var p: Dictionary = p_val
		var age: float = float(p["age"]) + dt
		p["age"] = age
		if age >= float(p["max_age"]):
			continue

		var pos: Vector2 = Vector2(float(p["x"]), float(p["y"]))
		var vel: Vector2 = Vector2(float(p["vx"]), float(p["vy"]))
		var kind: String = str(p["kind"])
		if kind == "arrow":
			vel.y += 280.0 * dt
			p["vy"] = vel.y
		pos += vel * dt
		p["x"] = pos.x
		p["y"] = pos.y

		var rad: float = float(p["r"])
		var hit_done: bool = false
		if bool(p["owner_enemy"]):
			if age >= float(p["delay"]):
				for pl_val in players.values():
					var pl: PlayerEntity = pl_val as PlayerEntity
					var p_rect: Rect2 = Rect2(pl.pos.x - PlayerEntity.HALF_W, pl.pos.y - PlayerEntity.HALF_H, PlayerEntity.WIDTH, PlayerEntity.HEIGHT)
					var pr_rect: Rect2 = Rect2(pos.x - rad, pos.y - rad, rad * 2.0, rad * 2.0)
					if p_rect.intersects(pr_rect):
						var res: Dictionary = CombatSystem.resolve_damage_to_player(pl, float(p["dmg"]), bool(p["can_parry"]))
						if str(res["result"]) == "parry":
							events.append("PARRY!")
						hit_done = true
						break
		else:
			# Player projectile vs solid block or enemies
			var tx: int = floori(pos.x / TILE_SIZE)
			var ty: int = floori(pos.y / TILE_SIZE)
			if chunk_mgr.is_solid_at(tx, ty):
				hit_done = true
			else:
				for k in enemies.keys():
					var e: EnemyEntity = enemies[k] as EnemyEntity
					var e_rect: Rect2 = Rect2(e.pos.x - e.half_w(), e.pos.y - e.half_h(), e.width, e.height)
					var pr_rect: Rect2 = Rect2(pos.x - rad, pos.y - rad, rad * 2.0, rad * 2.0)
					if e_rect.intersects(pr_rect):
						var dmg: float = float(p["dmg"]) * (1.8 if e.is_staggered() else 1.0)
						var kb: Vector2 = Vector2(signf(vel.x) * 90.0, -70.0)
						var apply_res: Dictionary = e.apply_hit(dmg, float(p["stagger"]), kb)
						if bool(apply_res["staggered"]):
							events.append("Postura quebrada!")
						if bool(apply_res["killed"]):
							_handle_enemy_death(e, players, drop_mgr, events)
							if e.id == active_boss_id:
								active_boss_id = -1
							enemies.erase(e.id)
						hit_done = true
						break

		if not hit_done:
			kept.append(p)
	projectiles = kept


func _handle_enemy_death(e: EnemyEntity, players: Dictionary, drop_mgr: DropManager, events: Array[String]) -> void:
	if drop_mgr == null:
		return
	if e.kind == "slime_voltaic":
		drop_mgr.spawn_drop("neo_crystal", 1, e.pos, Vector2(randf_range(-30.0, 30.0), -110.0), 0.1)
		drop_mgr.spawn_drop("minor_hp_potion", 1, e.pos, Vector2(randf_range(-40.0, 40.0), -120.0), 0.1)
	elif e.kind == "cavern_wraith":
		drop_mgr.spawn_drop("neo_crystal", 2, e.pos, Vector2(randf_range(-30.0, 30.0), -110.0), 0.1)
		drop_mgr.spawn_drop("energy_elixir", 1, e.pos, Vector2(randf_range(-40.0, 40.0), -120.0), 0.1)
	elif e.kind == "boss_ironroot_warden":
		drop_mgr.spawn_drop("ironroot_core", 1, e.pos, Vector2(-35.0, -140.0), 0.1)
		drop_mgr.spawn_drop("ironroot_greatsword", 1, e.pos, Vector2(35.0, -140.0), 0.1)
		drop_mgr.spawn_drop("iron_bar", 6, e.pos, Vector2(0.0, -130.0), 0.1)
		var granted_first: bool = false
		for p_val in players.values():
			var pl: PlayerEntity = p_val as PlayerEntity
			if not (e.kind in pl.defeated_bosses):
				pl.defeated_bosses.append(e.kind)
				pl.core_points += 2
				granted_first = true
		events.append(
			"VITÓRIA! Vigia da Raiz Férrea derrotado (+2 Pontos de Núcleo)!"
			if granted_first else
			"Vigia da Raiz Férrea derrotado!"
		)


func _check_player_respawns(chunk_mgr: ChunkManager, players: Dictionary, events: Array[String]) -> void:
	for p_val in players.values():
		var pl: PlayerEntity = p_val as PlayerEntity
		if pl.hp <= 0.0:
			pl.pos = chunk_mgr.get_spawn_world_pos()
			pl.vel = Vector2.ZERO
			pl.hp = pl.max_hp
			pl.stamina = pl.max_stamina
			pl.energy = pl.max_energy
			pl.hurt_timer = 1.0
			events.append("%s caiu e retornou ao ponto inicial." % pl.display_name)


func _find_nearest_player(origin: Vector2, players: Dictionary) -> PlayerEntity:
	var best: PlayerEntity = null
	var best_d: float = 1e9
	for p_val in players.values():
		var pl: PlayerEntity = p_val as PlayerEntity
		var d: float = origin.distance_to(pl.pos)
		if d < best_d:
			best_d = d
			best = pl
	return best


func _move_enemy(e: EnemyEntity, chunk_mgr: ChunkManager, dt: float) -> void:
	if e.kind == "cavern_wraith":
		e.pos += e.vel * dt
		return

	e.vel.y = minf(MAX_FALL_SPEED, e.vel.y + GRAVITY * dt)
	var nx: float = e.pos.x + e.vel.x * dt
	if not _collides_enemy(Vector2(nx, e.pos.y), e, chunk_mgr):
		e.pos.x = nx
	elif e.on_ground:
		var step_p: Vector2 = Vector2(nx, e.pos.y - TILE_SIZE)
		if not _collides_enemy(step_p, e, chunk_mgr):
			e.pos = step_p
		else:
			e.vel.x = 0.0
	else:
		e.vel.x = 0.0

	var ny: float = e.pos.y + e.vel.y * dt
	if not _collides_enemy(Vector2(e.pos.x, ny), e, chunk_mgr):
		e.pos.y = ny
		e.on_ground = false
	else:
		if e.vel.y > 0.0:
			var hit_ty: int = floori((ny + e.half_h() - 0.05) / TILE_SIZE)
			e.pos.y = float(hit_ty) * TILE_SIZE - e.half_h()
			e.on_ground = true
		else:
			var hit_ty: int = floori((ny - e.half_h() + 0.05) / TILE_SIZE)
			e.pos.y = float(hit_ty + 1) * TILE_SIZE + e.half_h()
		e.vel.y = 0.0


func _collides_enemy(cpos: Vector2, e: EnemyEntity, chunk_mgr: ChunkManager) -> bool:
	var left: float = cpos.x - e.half_w() + 0.05
	var right: float = cpos.x + e.half_w() - 0.05
	var top: float = cpos.y - e.half_h() + 0.05
	var bottom: float = cpos.y + e.half_h() - 0.05
	for ty in range(floori(top / TILE_SIZE), floori(bottom / TILE_SIZE) + 1):
		for tx in range(floori(left / TILE_SIZE), floori(right / TILE_SIZE) + 1):
			if chunk_mgr.is_solid_at(tx, ty):
				return true
	return false


func to_net_dict() -> Dictionary:
	var e_arr: Array = []
	for k in enemies.keys():
		e_arr.append((enemies[k] as EnemyEntity).to_net_dict())
	return {
		"enemies": e_arr,
		"projectiles": projectiles.duplicate(true),
		"boss_id": active_boss_id
	}


func apply_net_dict(d: Dictionary) -> void:
	var next_e: Dictionary = {}
	for entry in d.get("enemies", []):
		if typeof(entry) == TYPE_DICTIONARY:
			var en: EnemyEntity = EnemyEntity.from_net_dict(entry)
			next_e[en.id] = en
	enemies = next_e
	projectiles.clear()
	for pr in d.get("projectiles", []):
		if typeof(pr) == TYPE_DICTIONARY:
			projectiles.append(pr)
	active_boss_id = int(d.get("boss_id", -1))
