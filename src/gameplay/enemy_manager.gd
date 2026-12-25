class_name EnemyManager
extends RefCounted

## Manages common enemies, projectiles, and Boss 01 (Vigia da Raiz Férrea) tactical boss AI.

const TILE_SIZE: float = 16.0
const GRAVITY: float = 920.0
const MAX_FALL_SPEED: float = 520.0
const MAX_COMMON_ENEMIES: int = 6
const SPAWN_INTERVAL: float = 7.5
const SAFE_VIEW_HALF_W: float = 480.0
const SAFE_VIEW_HALF_H: float = 290.0
const SPAWN_MIN_TILES_X: int = 32
const SPAWN_MAX_TILES_X: int = 48
const DESPAWN_DIST_PX: float = 1150.0
const DESPAWN_DIST: float = DESPAWN_DIST_PX
const BOSS_RANGED_PARRY_DIST: float = 150.0
const BOSS_RANGED_PARRY_CHANCE: float = 0.60
const BOSS_RANGED_RESIST_MULT: float = 0.55

const WORLD_TYPE_DAMAGE_MULT: Dictionary = {
	"exploration": 0.75,
	"standard": 1.0,
	"abyssal": 1.40,
	"cataclysm": 1.85
}
const WORLD_TYPE_ORDER: Array[String] = ["exploration", "standard", "abyssal", "cataclysm"]
const WORLD_TYPE_LABELS: Dictionary = {
	"exploration": "Exploração (0.75x Dano)",
	"standard": "Padrão (1.0x Dano)",
	"abyssal": "Abissal (1.4x Dano)",
	"cataclysm": "Cataclismo (1.85x Dano)"
}

var world_type: String = "standard"
var enemy_damage_mult: float = 1.0
var rocket_ref: RocketController = null

var enemies: Dictionary = {} # id -> EnemyEntity
var projectiles: Array[Dictionary] = []
var allies: Array[Dictionary] = [] # Summoner wisps & Engineer turrets
var zones: Array[Dictionary] = [] # Sanctuary, acid_pool, bard_wave
var death_effects: Array[Dictionary] = [] # Post-death boss corpse/crumble animations
var pending_damage_events: Array[Dictionary] = [] # {pos: Vector2, amount: float}
var active_boss_id: int = -1

var _next_id: int = 1
var _next_proj_id: int = 1
var _next_ally_id: int = 1
var _next_zone_id: int = 1
var _spawn_timer: float = 3.0


func set_world_type(p_world_type: String) -> void:
	if WORLD_TYPE_DAMAGE_MULT.has(p_world_type):
		world_type = p_world_type
	else:
		world_type = "standard"
	enemy_damage_mult = float(WORLD_TYPE_DAMAGE_MULT[world_type])


func clear() -> void:
	enemies.clear()
	projectiles.clear()
	allies.clear()
	zones.clear()
	death_effects.clear()
	pending_damage_events.clear()
	active_boss_id = -1
	_next_id = 1
	_next_proj_id = 1
	_next_ally_id = 1
	_next_zone_id = 1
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
		e.is_nocturnal = true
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
	elif kind == "boss_ironroot_warden" or kind == "boss_voltaic_golem" or kind == "boss_abyssal_echo_lady" or kind == "boss_neo_sovereign":
		e.is_boss = true
		var base_hp: float = 1800.0
		var base_poise: float = 120.0
		if kind == "boss_ironroot_warden":
			e.name = "Vigia da Raiz Férrea"
			e.width = 58.0
			e.height = 132.0
		elif kind == "boss_voltaic_golem":
			e.name = "Golem do Veio Voltaico"
			e.width = 68.0
			e.height = 84.0
			base_hp = 4200.0
			base_poise = 200.0
		elif kind == "boss_abyssal_echo_lady":
			e.name = "Dama dos Ecos Abissais"
			e.width = 44.0
			e.height = 76.0
			base_hp = 7500.0
			base_poise = 160.0
		else:
			e.name = "Soberano do Núcleo Neo"
			e.width = 72.0
			e.height = 96.0
			base_hp = 14000.0
			base_poise = 280.0
		if data_loader != null:
			for b_val in data_loader.bosses:
				var bdef: Dictionary = b_val
				if str(bdef.get("id", "")) == kind:
					base_hp = float(bdef.get("hp", base_hp))
					base_poise = float(bdef.get("poise", base_poise))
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


func spawn_boss(boss_kind: String, near_pos: Vector2, coop_players: int, data_loader: DataLoader = null) -> EnemyEntity:
	if get_active_boss() != null:
		return null
	var spawn_p: Vector2 = near_pos + Vector2(180.0, -70.0)
	return spawn_enemy(boss_kind, spawn_p, coop_players, data_loader)


func spawn_boss_ironroot(near_pos: Vector2, coop_players: int, data_loader: DataLoader = null) -> EnemyEntity:
	return spawn_boss("boss_ironroot_warden", near_pos, coop_players, data_loader)


func spawn_summon_wisp(owner_pid: int, origin: Vector2, damage: float) -> Dictionary:
	var count_for_owner: int = 0
	var oldest_idx: int = -1
	for i in range(allies.size()):
		var a: Dictionary = allies[i]
		if str(a.get("kind", "")) == "wisp" and int(a.get("owner_pid", 0)) == owner_pid:
			count_for_owner += 1
			if oldest_idx == -1:
				oldest_idx = i
	if count_for_owner >= 2 and oldest_idx != -1:
		var old_w: Dictionary = allies[oldest_idx]
		death_effects.append({
			"kind": "rune_wisp_despawn",
			"x": float(old_w.get("x", 0.0)),
			"y": float(old_w.get("y", 0.0)),
			"age": 0.0,
			"ttl": 0.55
		})
		allies.remove_at(oldest_idx)
	var ally: Dictionary = {
		"id": _next_ally_id,
		"kind": "wisp",
		"owner_pid": owner_pid,
		"x": origin.x,
		"y": origin.y - 24.0,
		"dmg": damage,
		"age": 0.0,
		"max_age": -1.0,
		"cooldown": 0.35,
		"angle": float(count_for_owner) * PI
	}
	_next_ally_id += 1
	allies.append(ally)
	return ally


func spawn_engineer_turret(owner_pid: int, world_pos: Vector2, damage: float, chunk_mgr: ChunkManager) -> Dictionary:
	var count_for_owner: int = 0
	var oldest_idx: int = -1
	for i in range(allies.size()):
		var a: Dictionary = allies[i]
		if str(a.get("kind", "")) == "turret" and int(a.get("owner_pid", 0)) == owner_pid:
			count_for_owner += 1
			if oldest_idx == -1:
				oldest_idx = i
	if count_for_owner >= 2 and oldest_idx != -1:
		var old_t: Dictionary = allies[oldest_idx]
		death_effects.append({
			"kind": "wood_turret_dismantle",
			"x": float(old_t.get("x", 0.0)),
			"y": float(old_t.get("y", 0.0)),
			"age": 0.0,
			"ttl": 0.65
		})
		allies.remove_at(oldest_idx)
	var gy: float = _find_ground_y(world_pos.x, world_pos.y, chunk_mgr) - 10.0
	var ally: Dictionary = {
		"id": _next_ally_id,
		"kind": "turret",
		"owner_pid": owner_pid,
		"x": world_pos.x,
		"y": gy,
		"dmg": damage,
		"age": 0.0,
		"max_age": 24.0,
		"cooldown": 0.25,
		"fire_anim": 0.0,
		"angle": 0.0
	}
	_next_ally_id += 1
	allies.append(ally)
	return ally


func spawn_zone(kind: String, origin: Vector2, radius: float, power: float, max_age: float, owner_pid: int = 0) -> Dictionary:
	var z: Dictionary = {
		"id": _next_zone_id,
		"kind": kind,
		"owner_pid": owner_pid,
		"x": origin.x,
		"y": origin.y,
		"radius": radius,
		"power": power,
		"age": 0.0,
		"max_age": max_age,
		"tick": 0.0
	}
	_next_zone_id += 1
	zones.append(z)
	return z


func spawn_player_projectile(
	owner_pid: int,
	kind: String,
	origin: Vector2,
	dir: Vector2,
	damage: float,
	stagger: float
) -> void:
	var n_dir: Vector2 = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	var speed: float = 340.0 if kind == "arrow" else (260.0 if kind == "acid_flask" else (360.0 if kind == "turret_bolt" else 280.0))
	var vel: Vector2 = n_dir * speed
	if kind == "acid_flask":
		vel.y -= 40.0
	var p: Dictionary = {
		"id": _next_proj_id,
		"owner_enemy": false,
		"owner_pid": owner_pid,
		"kind": kind,
		"x": origin.x,
		"y": origin.y,
		"ox": origin.x,
		"oy": origin.y,
		"vx": vel.x,
		"vy": vel.y,
		"r": 5.0 if kind == "arrow" else 6.0,
		"dmg": damage,
		"stagger": stagger,
		"can_parry": false,
		"age": 0.0,
		"max_age": 6.0 if (kind == "arrow" or kind == "acid_flask") else 4.0,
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
	var reach: float = 54.0 + float(tier) * 8.0
	var arc_center: Vector2 = player.pos + Vector2(float(swing_dir) * (reach * 0.45), -2.0)
	var bleed_amt: float = float(item_def.get("bleed_buildup", 0.0))
	var consumed_stealth: bool = false

	for k in enemies.keys():
		var e: EnemyEntity = enemies[k] as EnemyEntity
		if e.hp <= 0.0:
			continue
		var dx: float = absf(e.pos.x - arc_center.x)
		var dy: float = absf(e.pos.y - arc_center.y)
		if dx <= (reach * 0.65 + e.half_w()) and dy <= (34.0 + e.half_h()):
			var res: Dictionary = CombatSystem.calc_weapon_hit(item_def, player, e.is_staggered())
			if bool(res.get("stealth_strike", false)):
				consumed_stealth = true
			var kb: Vector2 = Vector2(float(swing_dir) * 140.0, -110.0)
			var prev_hp_m: float = e.hp
			var apply_res: Dictionary = e.apply_hit(float(res["damage"]), float(res["stagger"]), kb)
			var eff_m: float = prev_hp_m - e.hp
			if eff_m > 0.0:
				pending_damage_events.append({"pos": e.pos + Vector2(0.0, -e.half_h() - 8.0), "amount": eff_m})
			var killed_now: bool = bool(apply_res["killed"])
			var bleed_proc: bool = false
			var bleed_dmg: float = 0.0
			if not killed_now and bleed_amt > 0.0:
				var prev_hp_b: float = e.hp
				var bres: Dictionary = e.apply_bleed(bleed_amt)
				var eff_b: float = prev_hp_b - e.hp
				if eff_b > 0.0:
					pending_damage_events.append({"pos": e.pos + Vector2(6.0, -e.half_h() - 14.0), "amount": eff_b})
				bleed_proc = bool(bres["procced"])
				bleed_dmg = float(bres["damage"])
				killed_now = killed_now or bool(bres["killed"])
			hits.append({
				"enemy": e,
				"damage": float(res["damage"]),
				"is_crit": bool(res["is_crit"]),
				"stealth_strike": bool(res.get("stealth_strike", false)),
				"bleed_procced": bleed_proc,
				"bleed_damage": bleed_dmg,
				"staggered": bool(apply_res["staggered"]),
				"killed": killed_now,
				"phase2": bool(apply_res["phase2"])
			})
	if consumed_stealth:
		player.stealth_timer = 0.0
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
		e.corroded_timer = maxf(0.0, e.corroded_timer - dt)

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
				_step_boss_ironroot(e, target, players, chunk_mgr, dt, events)
			elif e.kind == "boss_voltaic_golem":
				_step_boss_voltaic_golem(e, target, players, chunk_mgr, dt, events)
			elif e.kind == "boss_abyssal_echo_lady":
				_step_boss_abyssal_echo_lady(e, target, players, chunk_mgr, dt, events)
			elif e.kind == "boss_neo_sovereign":
				_step_boss_neo_sovereign(e, target, players, chunk_mgr, dt, events)
			elif e.kind == "slime_voltaic":
				if _step_slime(e, target, players, day_night, dt, events):
					dead_ids.append(e.id)
					continue
			elif e.kind == "cavern_wraith":
				_step_wraith(e, target, players, dt, events)

			_move_enemy(e, chunk_mgr, dt)
			var topo_e: WorldTopology = chunk_mgr.get_active_topology()
			if topo_e != null and topo_e.wrap_x:
				e.pos.x = topo_e.wrap_world_x(e.pos.x)

	for eid in dead_ids:
		if enemies.has(eid):
			var dead_e: EnemyEntity = enemies[eid] as EnemyEntity
			if is_host and dead_e.hp <= 0.0:
				_handle_enemy_death(dead_e, players, drop_mgr, events)
			if eid == active_boss_id:
				active_boss_id = -1
			enemies.erase(eid)

	if not death_effects.is_empty():
		var kept_fx: Array[Dictionary] = []
		for fx in death_effects:
			fx["age"] = float(fx.get("age", 0.0)) + dt
			if float(fx["age"]) < float(fx.get("ttl", 2.3)):
				kept_fx.append(fx)
		death_effects = kept_fx

	if is_host:
		_step_allies(dt, players)
		_step_zones(dt, players, drop_mgr, events)
		_step_projectiles(dt, chunk_mgr, players, drop_mgr, events)
		_check_player_respawns(chunk_mgr, players, events)

	return events


func _step_spawner(dt: float, chunk_mgr: ChunkManager, players: Dictionary, day_night: DayNightCycle) -> void:
	var common_count: int = 0
	for e_val in enemies.values():
		if not (e_val as EnemyEntity).is_boss:
			common_count += 1
	var max_common: int = MAX_COMMON_ENEMIES + maxi(0, players.size() - 1) * 3
	if common_count >= max_common or players.is_empty():
		return
	_spawn_timer -= dt
	if _spawn_timer > 0.0:
		return
	_spawn_timer = SPAWN_INTERVAL

	var p_vals: Array = players.values()
	var pl: PlayerEntity = p_vals[randi() % p_vals.size()] as PlayerEntity
	var ptx: int = floori(pl.pos.x / TILE_SIZE)
	var pty: int = floori(pl.pos.y / TILE_SIZE)
	var is_night: bool = day_night != null and day_night.is_night()
	var spawn_kind: String = ""
	var is_airborne: bool = false

	if chunk_mgr.is_experimental() and chunk_mgr.data_loader != null:
		var ctx: Dictionary = chunk_mgr.get_biome_context_at(ptx, pty)
		var rule: Dictionary = _match_spawn_rule(ctx, is_night, chunk_mgr.data_loader)
		if rule.is_empty():
			return
		spawn_kind = str(rule.get("kind", "slime_voltaic"))
		is_airborne = bool(rule.get("airborne", spawn_kind == "cavern_wraith"))
	else:
		var is_underground: bool = pty > 22
		if not is_underground and not is_night:
			return
		spawn_kind = "cavern_wraith" if is_underground else "slime_voltaic"
		is_airborne = (spawn_kind == "cavern_wraith")

	var side: int = -1 if randf() < 0.5 else 1
	var topo: WorldTopology = chunk_mgr.get_active_topology()
	# Terraria-style offscreen ring strictly outside SAFE_VIEW_HALF_W/H for ALL players
	var raw_wx: int = ptx + side * randi_range(SPAWN_MIN_TILES_X, SPAWN_MAX_TILES_X)
	var wx: int = topo.wrap_tile_x(raw_wx) if topo != null else raw_wx

	if not is_airborne:
		var sy: int = chunk_mgr.world_gen.get_surface_y(wx)
		var spawn_y: float = float(sy) * TILE_SIZE - 11.0
		if chunk_mgr.is_experimental() and pty > sy + 40:
			# Deep/Hell grounded spawn near player's vertical band
			var found_gy: float = _find_ground_y(float(wx) * TILE_SIZE, pl.pos.y, chunk_mgr)
			spawn_y = found_gy - 11.0
		var spawn_p: Vector2 = Vector2((float(wx) + 0.5) * TILE_SIZE, spawn_y)
		var ground_tx: int = floori(spawn_p.x / TILE_SIZE)
		var ground_ty: int = floori((spawn_p.y + 12.0) / TILE_SIZE)
		var ground_ok: bool = chunk_mgr.is_solid_at(ground_tx, ground_ty)
		for dx in [-1, 0, 1]:
			if chunk_mgr.is_solid_at(ground_tx + dx, ground_ty - 1) or chunk_mgr.is_solid_at(ground_tx + dx, ground_ty - 2):
				ground_ok = false
				break
		if ground_ok and _is_offscreen_for_all_topo(spawn_p, players, topo):
			var sl: EnemyEntity = spawn_enemy(spawn_kind, spawn_p, players.size())
			_apply_biome_depth_scaling(sl, chunk_mgr, spawn_p)
			sl.on_ground = true
			sl.is_nocturnal = (not chunk_mgr.is_experimental()) or (pty <= sy + 16)
	else:
		for wy_off in range(-8, 9):
			var wy: int = pty + wy_off
			var air_ok: bool = true
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					if chunk_mgr.is_solid_at(wx + dx, wy + dy):
						air_ok = false
						break
				if not air_ok:
					break
			if air_ok:
				var spawn_w: Vector2 = Vector2((float(wx) + 0.5) * TILE_SIZE, float(wy) * TILE_SIZE)
				if _is_offscreen_for_all_topo(spawn_w, players, topo):
					var ew: EnemyEntity = spawn_enemy(spawn_kind, spawn_w, players.size())
					_apply_biome_depth_scaling(ew, chunk_mgr, spawn_w)
					return


static func get_layer_hp_mult(layer_id: String, body_id: String) -> float:
	if body_id == "moon":
		return 1.75
	if layer_id == "hell":
		return 1.85
	if layer_id == "deep_abyss":
		return 1.60
	if layer_id == "neocrystal":
		return 1.35
	if layer_id == "caverns":
		return 1.15
	return 1.0


func _apply_biome_depth_scaling(e: EnemyEntity, chunk_mgr: ChunkManager, world_pos: Vector2) -> void:
	if e == null or chunk_mgr == null or not chunk_mgr.is_experimental():
		return
	var ctx: Dictionary = chunk_mgr.get_biome_context_at(floori(world_pos.x / TILE_SIZE), floori(world_pos.y / TILE_SIZE))
	var layer_id: String = str(ctx.get("layer", "surface"))
	var fam: String = str(ctx.get("family", "forest"))
	var body_id: String = str(ctx.get("body", "planet"))
	var mult: float = get_layer_hp_mult(layer_id, body_id)
	e.max_hp = roundf(e.max_hp * mult)
	e.hp = e.max_hp
	if body_id == "moon":
		e.name = "Drone Lunar"
	elif layer_id == "hell":
		e.name = "Diabrete de Magma"
	elif layer_id == "surface":
		if fam == "desert":
			e.name = "Perseguidor do Deserto"
		elif fam == "snow":
			e.name = "Espírito de Geada"
		elif fam == "jungle":
			e.name = "Rastejador da Selva"


func _match_spawn_rule(ctx: Dictionary, is_night: bool, data_loader: DataLoader) -> Dictionary:
	var rules: Array = data_loader.world_biomes_exp.get("spawn_rules", {}).get("enemies", [])
	var body_id: String = str(ctx.get("body", "planet"))
	var layer_id: String = str(ctx.get("layer", "surface"))
	var family: String = str(ctx.get("family", "forest"))
	for r_val in rules:
		if typeof(r_val) != TYPE_DICTIONARY:
			continue
		var r: Dictionary = r_val
		var rb: String = str(r.get("body", "*"))
		var rl: String = str(r.get("layer", "*"))
		var rf: String = str(r.get("family", "*"))
		if rb != "*" and rb != body_id:
			continue
		if rl != "*" and rl != layer_id:
			continue
		if rf != "*" and rf != family:
			continue
		if bool(r.get("night_only", false)) and not is_night:
			continue
		return r
	return {}


static func get_eligible_bosses_at(wx: int, wy: int, chunk_mgr: ChunkManager, data_loader: DataLoader) -> Array[String]:
	var out: Array[String] = []
	if chunk_mgr == null or data_loader == null:
		return out
	var ctx: Dictionary = chunk_mgr.get_biome_context_at(wx, wy)
	var body_id: String = str(ctx.get("body", "planet"))
	var layer_id: String = str(ctx.get("layer", "surface"))
	var family: String = str(ctx.get("family", "forest"))
	var rules: Array = data_loader.world_biomes_exp.get("spawn_rules", {}).get("bosses", [])
	for r_val in rules:
		if typeof(r_val) != TYPE_DICTIONARY:
			continue
		var r: Dictionary = r_val
		var rb: String = str(r.get("body", "*"))
		if rb != "*" and rb != body_id:
			continue
		var layers: Array = r.get("layers", ["*"])
		if not ("*" in layers) and not (layer_id in layers):
			continue
		var fams: Array = r.get("families", ["*"])
		if not ("*" in fams) and not (family in fams):
			continue
		var bid: String = str(r.get("id", ""))
		if not bid.is_empty() and not out.has(bid):
			out.append(bid)
	return out


func _is_offscreen_for_all_topo(world_pos: Vector2, players: Dictionary, topo: WorldTopology) -> bool:
	for p_val in players.values():
		var other: PlayerEntity = p_val as PlayerEntity
		var dx: float = absf(topo.shortest_dx(other.pos.x, world_pos.x)) if topo != null else absf(world_pos.x - other.pos.x)
		if dx <= SAFE_VIEW_HALF_W and absf(world_pos.y - other.pos.y) <= SAFE_VIEW_HALF_H:
			return false
	return true


func _is_offscreen_for_all(world_pos: Vector2, players: Dictionary) -> bool:
	for p_val in players.values():
		var other: PlayerEntity = p_val as PlayerEntity
		if absf(world_pos.x - other.pos.x) <= SAFE_VIEW_HALF_W and absf(world_pos.y - other.pos.y) <= SAFE_VIEW_HALF_H:
			return false
	return true


func _step_slime(e: EnemyEntity, target: PlayerEntity, players: Dictionary, day_night: DayNightCycle, dt: float, events: Array[String]) -> bool:
	e.ai_cooldown = maxf(0.0, e.ai_cooldown - dt)
	var fleeing_day: bool = e.is_nocturnal and day_night != null and not day_night.is_night()
	if fleeing_day:
		if target == null or e.pos.distance_to(target.pos) > 540.0:
			return true
		if e.on_ground and e.ai_cooldown <= 0.0:
			e.facing = 1 if e.pos.x >= target.pos.x else -1
			e.vel = Vector2(float(e.facing) * 145.0, -265.0)
			e.on_ground = false
			e.ai_cooldown = 1.05
		elif e.on_ground:
			e.vel.x = move_toward(e.vel.x, 0.0, 320.0 * dt)
		return false

	if target != null and e.on_ground and e.ai_cooldown <= 0.0:
		e.facing = 1 if target.pos.x >= e.pos.x else -1
		e.vel = Vector2(float(e.facing) * 115.0, -255.0)
		e.on_ground = false
		e.ai_cooldown = 1.45
	elif e.on_ground:
		e.vel.x = move_toward(e.vel.x, 0.0, 320.0 * dt)
	e.state = "zap" if (target != null and e.pos.distance_to(target.pos) < 42.0) else "idle"
	_check_contact_damage(e, players, 14.0, true, events)
	return false


func _step_wraith(e: EnemyEntity, target: PlayerEntity, players: Dictionary, dt: float, events: Array[String]) -> void:
	if target != null:
		var dir: Vector2 = (target.pos - e.pos)
		e.facing = 1 if dir.x >= 0.0 else -1
		var target_vel: Vector2 = dir.normalized() * 82.0
		e.vel = e.vel.lerp(target_vel, minf(1.0, dt * 4.0))
		e.state = "attack" if dir.length() < 52.0 else "idle"
	else:
		e.state = "idle"
	_check_contact_damage(e, players, 20.0, true, events)


func _find_ground_y(world_x: float, ref_y: float, chunk_mgr: ChunkManager) -> float:
	if chunk_mgr == null:
		return ref_y
	var wx: int = floori(world_x / TILE_SIZE)
	var start_ty: int = floori(ref_y / TILE_SIZE)
	if chunk_mgr.is_solid_at(wx, start_ty):
		for off in range(1, 17):
			var ty: int = start_ty - off
			if not chunk_mgr.is_solid_at(wx, ty) and chunk_mgr.is_solid_at(wx, ty + 1):
				return float(ty + 1) * TILE_SIZE
	else:
		for off in range(0, 29):
			var ty: int = start_ty + off
			if chunk_mgr.is_solid_at(wx, ty):
				return float(ty) * TILE_SIZE
	return ref_y


func _step_boss_ironroot(e: EnemyEntity, target: PlayerEntity, players: Dictionary, chunk_mgr: ChunkManager, dt: float, events: Array[String]) -> void:
	if target == null:
		e.vel.x = 0.0
		return

	if e.state == "phase2_roar":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			events.append("Vigia da Raiz Férrea entrou em FASE 2!")
			var gy_l: float = _find_ground_y(e.pos.x - 24.0, e.pos.y, chunk_mgr)
			var gy_r: float = _find_ground_y(e.pos.x + 24.0, e.pos.y, chunk_mgr)
			_spawn_boss_hazard("shockwave", Vector2(e.pos.x - 24.0, gy_l - 8.0), Vector2(-190.0, 0.0), 26.0, 0.0, false)
			_spawn_boss_hazard("shockwave", Vector2(e.pos.x + 24.0, gy_r - 8.0), Vector2(190.0, 0.0), 26.0, 0.0, false)
			_spawn_boss_hazard("spore_orb", e.pos + Vector2(0.0, -20.0), (target.pos - e.pos).normalized() * 95.0, 20.0, 0.0, false)
			e.state = "idle"
			e.telegraph_color = "none"
			e.ai_cooldown = 0.70
		return

	if e.state == "idle":
		e.telegraph_color = "none"
		e.facing = 1 if target.pos.x >= e.pos.x else -1
		var dist_x: float = absf(target.pos.x - e.pos.x)
		e.vel.x = float(e.facing) * 62.0 if dist_x > 96.0 else 0.0
		e.ai_cooldown -= dt
		if e.ai_cooldown <= 0.0:
			var seq: Array[String] = ["sweep", "delayed_slam", "charge", "root_spikes"]
			var pick: String = seq[e.cycle_idx % seq.size()]
			if dist_x > 210.0 and (pick == "sweep" or pick == "delayed_slam"):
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
				e.state_timer = 1.08
				e.telegraph_color = "none"
		return

	if e.state == "sweep_windup":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			e.state = "sweep_hit"
			e.state_timer = 0.30
			e.telegraph_color = "none"
			_boss_hit_box(e, e.pos + Vector2(float(e.facing) * 62.0, 6.0), Vector2(64.0, 58.0), 26.0, true, players, events)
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
			e.state_timer = 0.38
			e.telegraph_color = "none"
			_boss_hit_box(e, e.pos + Vector2(float(e.facing) * 60.0, 12.0), Vector2(74.0, 62.0), 38.0, false, players, events)
			if e.phase == 2:
				var gy_l: float = _find_ground_y(e.pos.x - 24.0, e.pos.y, chunk_mgr)
				var gy_r: float = _find_ground_y(e.pos.x + 24.0, e.pos.y, chunk_mgr)
				_spawn_boss_hazard("shockwave", Vector2(e.pos.x - 24.0, gy_l - 8.0), Vector2(-210.0, 0.0), 26.0, 0.0, false)
				_spawn_boss_hazard("shockwave", Vector2(e.pos.x + 24.0, gy_r - 8.0), Vector2(210.0, 0.0), 26.0, 0.0, false)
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
			e.telegraph_color = "none"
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
		if not e.attack_did_hit and e.state_timer <= 0.54:
			e.attack_did_hit = true
			var dir_x: float = 1.0 if target.pos.x >= e.pos.x else -1.0
			e.facing = int(dir_x)
			var start_x: float = e.pos.x + dir_x * 38.0
			var span: float = clampf(absf(target.pos.x - e.pos.x) + 28.0, 120.0, 280.0)
			var spike_count: int = 5
			for i in range(spike_count):
				var frac: float = float(i) / float(spike_count - 1)
				var sx: float = start_x + dir_x * span * frac
				var sy: float = _find_ground_y(sx, target.pos.y, chunk_mgr) - 12.0
				var wave_delay: float = 0.28 + float(i) * 0.14
				_spawn_boss_hazard("root_spike", Vector2(sx, sy), Vector2.ZERO, 24.0, wave_delay, false)
			if e.phase == 2:
				_spawn_boss_hazard("spore_orb", e.pos + Vector2(0.0, -24.0), (target.pos - e.pos).normalized() * 105.0, 18.0, 0.0, false)
		if e.state_timer <= 0.0:
			e.state = "idle"
			e.telegraph_color = "none"
			e.ai_cooldown = 1.15 if e.phase == 1 else 0.85


func _step_boss_voltaic_golem(e: EnemyEntity, target: PlayerEntity, players: Dictionary, chunk_mgr: ChunkManager, dt: float, events: Array[String]) -> void:
	if target == null:
		e.vel.x = 0.0
		return

	if e.state == "phase2_roar":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			events.append("Golem do Veio Voltaico entrou em FASE 2 (Sobrecarga)!")
			var gy_l: float = _find_ground_y(e.pos.x - 28.0, e.pos.y, chunk_mgr)
			var gy_r: float = _find_ground_y(e.pos.x + 28.0, e.pos.y, chunk_mgr)
			_spawn_boss_hazard("electric_wave", Vector2(e.pos.x - 28.0, gy_l - 8.0), Vector2(-220.0, 0.0), 30.0, 0.0, false)
			_spawn_boss_hazard("electric_wave", Vector2(e.pos.x + 28.0, gy_r - 8.0), Vector2(220.0, 0.0), 30.0, 0.0, false)
			e.state = "idle"
			e.telegraph_color = "none"
			e.ai_cooldown = 0.65
		return

	if e.state == "idle":
		e.telegraph_color = "none"
		e.facing = 1 if target.pos.x >= e.pos.x else -1
		var dist_x: float = absf(target.pos.x - e.pos.x)
		e.vel.x = float(e.facing) * 54.0 if dist_x > 70.0 else 0.0
		e.ai_cooldown -= dt
		if e.ai_cooldown <= 0.0:
			var seq: Array[String] = ["piston_punch", "voltaic_slam", "arc_barrage", "overcharge_jump"]
			var pick: String = seq[e.cycle_idx % seq.size()]
			if dist_x > 190.0 and (pick == "piston_punch" or pick == "voltaic_slam"):
				pick = "arc_barrage" if (e.cycle_idx % 2 == 0) else "overcharge_jump"
			e.cycle_idx += 1
			e.attack_type = pick
			e.attack_did_hit = false
			e.vel.x = 0.0
			if pick == "piston_punch":
				e.state = "piston_windup"
				e.state_timer = 0.38
				e.telegraph_color = "white"
			elif pick == "voltaic_slam":
				e.state = "vslam_hold"
				e.state_timer = 0.70
				e.telegraph_color = "amber"
			elif pick == "arc_barrage":
				e.state = "barrage_cast"
				e.state_timer = 0.48
				e.telegraph_color = "none"
			else:
				e.state = "jump_windup"
				e.state_timer = 0.40
				e.telegraph_color = "amber"
		return

	if e.state == "piston_windup":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			e.state = "piston_hit"
			e.state_timer = 0.24
			e.telegraph_color = "none"
			e.vel.x = float(e.facing) * 140.0
			_boss_hit_box(e, e.pos + Vector2(float(e.facing) * 46.0, 2.0), Vector2(48.0, 42.0), 34.0, true, players, events)
	elif e.state == "piston_hit":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			e.vel.x = 0.0
			e.state = "idle"
			e.telegraph_color = "none"
			e.ai_cooldown = 0.80 if e.phase == 1 else 0.55
	elif e.state == "vslam_hold":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			e.state = "vslam_impact"
			e.state_timer = 0.30
			e.telegraph_color = "none"
			_boss_hit_box(e, e.pos + Vector2(float(e.facing) * 40.0, 14.0), Vector2(58.0, 44.0), 46.0, false, players, events)
			var gy_l: float = _find_ground_y(e.pos.x - 28.0, e.pos.y, chunk_mgr)
			var gy_r: float = _find_ground_y(e.pos.x + 28.0, e.pos.y, chunk_mgr)
			var spd: float = 210.0 if e.phase == 1 else 255.0
			_spawn_boss_hazard("electric_wave", Vector2(e.pos.x - 28.0, gy_l - 8.0), Vector2(-spd, 0.0), 30.0, 0.0, false)
			_spawn_boss_hazard("electric_wave", Vector2(e.pos.x + 28.0, gy_r - 8.0), Vector2(spd, 0.0), 30.0, 0.0, false)
	elif e.state == "vslam_impact":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			e.state = "idle"
			e.telegraph_color = "none"
			e.ai_cooldown = 1.00 if e.phase == 1 else 0.72
	elif e.state == "barrage_cast":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			var count: int = 3 if e.phase == 1 else 5
			var base_dir: Vector2 = (target.pos - e.pos).normalized()
			for i in range(count):
				var spread: float = (float(i) - float(count - 1) * 0.5) * 0.24
				var dir: Vector2 = base_dir.rotated(spread)
				_spawn_boss_hazard("voltaic_orb", e.pos + Vector2(0.0, -16.0), dir * 135.0, 26.0, 0.0, false)
			e.state = "idle"
			e.telegraph_color = "none"
			e.ai_cooldown = 1.05 if e.phase == 1 else 0.75
	elif e.state == "jump_windup":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			e.state = "jump_air"
			e.state_timer = 0.85
			e.telegraph_color = "none"
			e.vel = Vector2(float(e.facing) * 185.0, -340.0)
			e.on_ground = false
	elif e.state == "jump_air":
		e.state_timer -= dt
		if (e.on_ground and e.state_timer < 0.70) or e.state_timer <= 0.0:
			e.vel.x = 0.0
			_boss_hit_box(e, e.pos, Vector2(54.0, 46.0), 42.0, false, players, events)
			var gy_l: float = _find_ground_y(e.pos.x - 24.0, e.pos.y, chunk_mgr)
			var gy_r: float = _find_ground_y(e.pos.x + 24.0, e.pos.y, chunk_mgr)
			_spawn_boss_hazard("electric_wave", Vector2(e.pos.x - 24.0, gy_l - 8.0), Vector2(-215.0, 0.0), 28.0, 0.0, false)
			_spawn_boss_hazard("electric_wave", Vector2(e.pos.x + 24.0, gy_r - 8.0), Vector2(215.0, 0.0), 28.0, 0.0, false)
			e.state = "idle"
			e.telegraph_color = "none"
			e.ai_cooldown = 0.95 if e.phase == 1 else 0.68


func _step_boss_abyssal_echo_lady(e: EnemyEntity, target: PlayerEntity, players: Dictionary, chunk_mgr: ChunkManager, dt: float, events: Array[String]) -> void:
	if target == null:
		e.vel = Vector2.ZERO
		return

	if e.state == "phase2_roar":
		e.vel = Vector2.ZERO
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			events.append("Dama dos Ecos Abissais entrou em FASE 2 (Ressonância)!")
			for i in range(6):
				var ang: float = float(i) * (TAU / 6.0)
				_spawn_boss_hazard("abyss_orb", e.pos, Vector2.RIGHT.rotated(ang) * 125.0, 30.0, 0.0, false)
			e.state = "idle"
			e.telegraph_color = "none"
			e.ai_cooldown = 0.60
		return

	if e.state == "idle":
		e.telegraph_color = "none"
		e.facing = 1 if target.pos.x >= e.pos.x else -1
		var hover_target: Vector2 = target.pos + Vector2(float(-e.facing) * 120.0, -38.0)
		var to_hover: Vector2 = hover_target - e.pos
		if to_hover.length() > 12.0:
			e.vel = e.vel.lerp(to_hover.normalized() * 115.0, minf(1.0, dt * 5.0))
		else:
			e.vel = e.vel.lerp(Vector2.ZERO, minf(1.0, dt * 6.0))
		e.ai_cooldown -= dt
		if e.ai_cooldown <= 0.0:
			var seq: Array[String] = ["phantom_dash", "crescent_slash", "echo_pillars", "abyss_spiral"]
			var pick: String = seq[e.cycle_idx % seq.size()]
			e.cycle_idx += 1
			e.attack_type = pick
			e.attack_did_hit = false
			e.vel = Vector2.ZERO
			if pick == "phantom_dash":
				e.state = "dash_windup"
				e.state_timer = 0.34
				e.telegraph_color = "white"
			elif pick == "crescent_slash":
				e.state = "crescent_hold"
				e.state_timer = 0.60
				e.telegraph_color = "amber"
			elif pick == "echo_pillars":
				e.state = "pillars_cast"
				e.state_timer = 0.45
				e.telegraph_color = "none"
			else:
				e.state = "spiral_cast"
				e.state_timer = 0.42
				e.telegraph_color = "none"
		return

	if e.state == "dash_windup":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			e.state = "dash_strike"
			e.state_timer = 0.38
			e.telegraph_color = "none"
			var dir: Vector2 = (target.pos - e.pos).normalized()
			e.facing = 1 if dir.x >= 0.0 else -1
			e.vel = dir * 340.0
	elif e.state == "dash_strike":
		e.state_timer -= dt
		_boss_hit_box(e, e.pos, Vector2(e.half_w() + 10.0, e.half_h() + 4.0), 38.0, true, players, events)
		if e.state_timer <= 0.0:
			e.vel = Vector2.ZERO
			e.state = "idle"
			e.telegraph_color = "none"
			e.ai_cooldown = 0.78 if e.phase == 1 else 0.52
	elif e.state == "crescent_hold":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			var base_dir: Vector2 = (target.pos - e.pos).normalized()
			var cnt: int = 1 if e.phase == 1 else 3
			for i in range(cnt):
				var spread: float = (float(i) - float(cnt - 1) * 0.5) * 0.25
				_spawn_boss_hazard("abyss_crescent", e.pos, base_dir.rotated(spread) * 230.0, 36.0, 0.0, false)
			e.state = "idle"
			e.telegraph_color = "none"
			e.ai_cooldown = 0.90 if e.phase == 1 else 0.65
	elif e.state == "pillars_cast":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			for i in range(-1, 2):
				var px: float = target.pos.x + float(i) * 52.0
				var py: float = _find_ground_y(px, target.pos.y, chunk_mgr) - 14.0
				_spawn_boss_hazard("abyss_pillar", Vector2(px, py), Vector2.ZERO, 34.0, 0.50, false)
			e.state = "idle"
			e.telegraph_color = "none"
			e.ai_cooldown = 1.00 if e.phase == 1 else 0.72
	elif e.state == "spiral_cast":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			e.pos = target.pos + Vector2(float(-e.facing) * 140.0, -48.0)
			var orbs: int = 4 if e.phase == 1 else 6
			var base_dir: Vector2 = (target.pos - e.pos).normalized()
			for i in range(orbs):
				var ang: float = (float(i) / float(orbs)) * TAU
				_spawn_boss_hazard("abyss_orb", e.pos, base_dir.rotated(ang) * 125.0, 28.0, 0.0, false)
			e.state = "idle"
			e.telegraph_color = "none"
			e.ai_cooldown = 0.95 if e.phase == 1 else 0.68


func _step_boss_neo_sovereign(e: EnemyEntity, target: PlayerEntity, players: Dictionary, chunk_mgr: ChunkManager, dt: float, events: Array[String]) -> void:
	if target == null:
		e.vel = Vector2.ZERO
		return

	if e.state == "phase2_roar":
		e.vel = Vector2.ZERO
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			events.append("Soberano do Núcleo Neo entrou em FASE 2 (Singularidade)!")
			for i in range(8):
				var ang: float = float(i) * (TAU / 8.0)
				_spawn_boss_hazard("neo_beam_orb", e.pos, Vector2.RIGHT.rotated(ang) * 145.0, 38.0, 0.0, false)
			e.state = "idle"
			e.telegraph_color = "none"
			e.ai_cooldown = 0.55
		return

	if e.state == "idle":
		e.telegraph_color = "none"
		e.facing = 1 if target.pos.x >= e.pos.x else -1
		var hover_target: Vector2 = target.pos + Vector2(float(-e.facing) * 135.0, -48.0)
		var to_h: Vector2 = hover_target - e.pos
		e.vel = e.vel.lerp(to_h.normalized() * 125.0 if to_h.length() > 14.0 else Vector2.ZERO, minf(1.0, dt * 5.0))
		e.ai_cooldown -= dt
		if e.ai_cooldown <= 0.0:
			var seq: Array[String] = ["sovereign_cleave", "neo_judgment", "prism_barrage", "abyss_nova"]
			var pick: String = seq[e.cycle_idx % seq.size()]
			e.cycle_idx += 1
			e.attack_type = pick
			e.attack_did_hit = false
			e.vel = Vector2.ZERO
			if pick == "sovereign_cleave":
				e.state = "cleave_windup"
				e.state_timer = 0.34
				e.telegraph_color = "white"
			elif pick == "neo_judgment":
				e.state = "judgment_hold"
				e.state_timer = 0.62
				e.telegraph_color = "amber"
			elif pick == "prism_barrage":
				e.state = "prism_cast"
				e.state_timer = 0.44
				e.telegraph_color = "none"
			else:
				e.state = "nova_cast"
				e.state_timer = 0.50
				e.telegraph_color = "none"
		return

	if e.state == "cleave_windup":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			e.state = "cleave_dash"
			e.state_timer = 0.40
			e.telegraph_color = "none"
			var dir: Vector2 = (target.pos - e.pos).normalized()
			e.facing = 1 if dir.x >= 0.0 else -1
			e.vel = dir * 360.0
	elif e.state == "cleave_dash":
		e.state_timer -= dt
		_boss_hit_box(e, e.pos, Vector2(e.half_w() + 12.0, e.half_h() + 6.0), 46.0, true, players, events)
		if e.state_timer <= 0.0:
			e.vel = Vector2.ZERO
			e.state = "idle"
			e.telegraph_color = "none"
			e.ai_cooldown = 0.72 if e.phase == 1 else 0.50
	elif e.state == "judgment_hold":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			for i in range(-2, 2):
				var px: float = target.pos.x + float(i) * 48.0 + 24.0
				var py: float = _find_ground_y(px, target.pos.y, chunk_mgr) - 14.0
				_spawn_boss_hazard("abyss_pillar", Vector2(px, py), Vector2.ZERO, 38.0, 0.45, false)
			var gy_c: float = _find_ground_y(e.pos.x, target.pos.y, chunk_mgr) - 8.0
			_spawn_boss_hazard("electric_wave", Vector2(e.pos.x - 24.0, gy_c), Vector2(-240.0, 0.0), 34.0, 0.0, false)
			_spawn_boss_hazard("electric_wave", Vector2(e.pos.x + 24.0, gy_c), Vector2(240.0, 0.0), 34.0, 0.0, false)
			e.state = "idle"
			e.telegraph_color = "none"
			e.ai_cooldown = 0.90 if e.phase == 1 else 0.65
	elif e.state == "prism_cast":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			var cnt: int = 5 if e.phase == 1 else 8
			var base_dir: Vector2 = (target.pos - e.pos).normalized()
			for i in range(cnt):
				var spread: float = (float(i) - float(cnt - 1) * 0.5) * 0.18
				_spawn_boss_hazard("neo_beam_orb", e.pos, base_dir.rotated(spread) * 185.0, 34.0, 0.0, false)
			e.state = "idle"
			e.telegraph_color = "none"
			e.ai_cooldown = 0.85 if e.phase == 1 else 0.60
	elif e.state == "nova_cast":
		e.state_timer -= dt
		if e.state_timer <= 0.0:
			e.pos = target.pos + Vector2(0.0, -96.0)
			var ring: int = 6 if e.phase == 1 else 10
			for i in range(ring):
				var ang: float = (float(i) / float(ring)) * TAU
				_spawn_boss_hazard("neo_beam_orb", e.pos, Vector2.RIGHT.rotated(ang) * 140.0, 32.0, 0.0, false)
			e.state = "idle"
			e.telegraph_color = "none"
			e.ai_cooldown = 0.90 if e.phase == 1 else 0.64


func _spawn_parry_spark(impact_pos: Vector2, facing_dir: int = 1) -> void:
	death_effects.append({
		"kind": "parry_spark",
		"x": impact_pos.x,
		"y": impact_pos.y,
		"facing": facing_dir,
		"age": 0.0,
		"ttl": 0.24
	})


func _apply_enemy_damage(pl: PlayerEntity, eff_dmg: float, can_parry: bool) -> Dictionary:
	if pl != null and pl.in_rocket and rocket_ref != null and rocket_ref.active:
		var h_dmg: float = rocket_ref.take_hull_damage(eff_dmg, pl)
		return {"result": "hit" if h_dmg > 0.0 else "dodged", "damage": h_dmg, "parry_poise": 0.0, "hull": true}
	return CombatSystem.resolve_damage_to_player(pl, eff_dmg, can_parry)


func _boss_hit_box(e: EnemyEntity, center: Vector2, half_ext: Vector2, dmg: float, can_parry: bool, players: Dictionary, events: Array[String]) -> void:
	if e.attack_did_hit:
		return
	var box: Rect2 = Rect2(center - half_ext, half_ext * 2.0)
	var player_hit: bool = false
	var eff_dmg: float = dmg * e.get_rage_damage_mult() * enemy_damage_mult
	for p_val in players.values():
		var pl: PlayerEntity = p_val as PlayerEntity
		var p_rect: Rect2 = Rect2(pl.pos.x - PlayerEntity.HALF_W, pl.pos.y - PlayerEntity.HALF_H, PlayerEntity.WIDTH, PlayerEntity.HEIGHT)
		if box.intersects(p_rect):
			var res: Dictionary = _apply_enemy_damage(pl, eff_dmg, can_parry)
			var r_type: String = str(res["result"])
			if r_type == "parry":
				_spawn_parry_spark(pl.pos + Vector2(float(pl.facing) * 16.0, -4.0), pl.facing)
				e.add_rage_stack(1)
				var rage_pct: int = int(roundf((e.get_rage_damage_mult() - 1.0) * 100.0))
				var apply_res: Dictionary = e.apply_hit(0.0, float(res["parry_poise"]), Vector2.ZERO)
				events.append(
					"PARRY! Postura do chefe quebrada! (Fúria x%d)" % e.rage_stacks
					if bool(apply_res["staggered"])
					else "PARRY perfeito! Chefe irritado (Fúria x%d, +%d%% força)" % [e.rage_stacks, rage_pct]
				)
				e.attack_did_hit = true
				return
			elif r_type == "perfect_dodge" or (r_type == "dodged" and pl.dodge_timer > 0.0):
				e.add_rage_stack(1)
				var rage_pct_d: int = int(roundf((e.get_rage_damage_mult() - 1.0) * 100.0))
				if r_type == "perfect_dodge":
					events.append("ESQUIVA PERFEITA! Chefe irritado (Fúria x%d, +%d%% força)" % [e.rage_stacks, rage_pct_d])
				else:
					events.append("ESQUIVA! Chefe irritado (Fúria x%d)" % e.rage_stacks)
				e.attack_did_hit = true
				return
			elif r_type == "hit" or r_type == "dead":
				e.reset_rage()
				player_hit = true
	if player_hit:
		e.attack_did_hit = true


func _check_contact_damage(e: EnemyEntity, players: Dictionary, dmg: float, can_parry: bool, events: Array[String]) -> void:
	var e_rect: Rect2 = Rect2(e.pos.x - e.half_w(), e.pos.y - e.half_h(), e.width, e.height)
	var eff_dmg: float = dmg * enemy_damage_mult
	for p_val in players.values():
		var pl: PlayerEntity = p_val as PlayerEntity
		var p_rect: Rect2 = Rect2(pl.pos.x - PlayerEntity.HALF_W, pl.pos.y - PlayerEntity.HALF_H, PlayerEntity.WIDTH, PlayerEntity.HEIGHT)
		if e_rect.intersects(p_rect):
			var res: Dictionary = _apply_enemy_damage(pl, eff_dmg, can_parry)
			if str(res["result"]) == "parry":
				_spawn_parry_spark((pl.pos + e.pos) * 0.5, pl.facing)
				var kb: Vector2 = Vector2(float(-e.facing) * 180.0, -140.0)
				e.apply_hit(0.0, float(res["parry_poise"]), kb)
				events.append("PARRY!")
			elif str(res["result"]) == "perfect_dodge":
				events.append("ESQUIVA PERFEITA!")


func _resolve_boss_ranged_hit(e: EnemyEntity, p: Dictionary, players: Dictionary, forced_roll: float = -1.0) -> String:
	if not e.is_boss or e.is_staggered():
		return "normal"
	var dist: float = 0.0
	var owner_pid: int = int(p.get("owner_pid", 0))
	if players.has(owner_pid):
		var attacker: PlayerEntity = players[owner_pid] as PlayerEntity
		if attacker != null:
			dist = attacker.pos.distance_to(e.pos)
	else:
		var ox: float = float(p.get("ox", p.get("x", e.pos.x)))
		var oy: float = float(p.get("oy", p.get("y", e.pos.y)))
		dist = Vector2(ox, oy).distance_to(e.pos)
	if dist < BOSS_RANGED_PARRY_DIST:
		return "normal"
	var roll: float = forced_roll if forced_roll >= 0.0 else randf()
	if roll < BOSS_RANGED_PARRY_CHANCE:
		return "parry"
	return "resisted"


func _spawn_boss_hazard(kind: String, origin: Vector2, vel: Vector2, dmg: float, delay: float, can_parry: bool) -> void:
	var max_age: float = 4.5
	var rad: float = 8.0
	if kind == "root_spike" or kind == "abyss_pillar":
		max_age = delay + 0.65
		rad = 12.0
	elif kind == "shockwave" or kind == "electric_wave":
		max_age = 2.8
		rad = 11.0
	elif kind == "abyss_crescent":
		max_age = 3.5
		rad = 12.0
	elif kind == "spore_orb":
		max_age = 4.5
		rad = 9.0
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
		"ttl": max_age,
		"delay": delay,
		"hit_pids": []
	})
	_next_proj_id += 1


func _step_allies(dt: float, players: Dictionary) -> void:
	var kept: Array[Dictionary] = []
	for a_val in allies:
		var a: Dictionary = a_val
		var age: float = float(a["age"]) + dt
		a["age"] = age
		var max_a: float = float(a["max_age"])
		if max_a > 0.0 and age >= max_a:
			var exp_kind: String = str(a.get("kind", ""))
			death_effects.append({
				"kind": "wood_turret_dismantle" if exp_kind == "turret" else "rune_wisp_despawn",
				"x": float(a.get("x", 0.0)),
				"y": float(a.get("y", 0.0)),
				"age": 0.0,
				"ttl": 0.65 if exp_kind == "turret" else 0.55
			})
			continue
		var kind: String = str(a["kind"])
		var owner_pid: int = int(a["owner_pid"])
		var apos: Vector2 = Vector2(float(a["x"]), float(a["y"]))
		if kind == "wisp" and players.has(owner_pid):
			var owner_pl: PlayerEntity = players[owner_pid] as PlayerEntity
			var ang: float = float(a["angle"]) + dt * 2.4
			a["angle"] = ang
			var target_p: Vector2 = owner_pl.pos + Vector2(cos(ang) * 28.0, -28.0 + sin(ang * 2.0) * 6.0)
			apos = apos.lerp(target_p, minf(1.0, dt * 7.0))
			a["x"] = apos.x
			a["y"] = apos.y

		var cd: float = float(a["cooldown"]) - dt
		if kind == "turret":
			a["fire_anim"] = maxf(0.0, float(a.get("fire_anim", 0.0)) - dt)
		if cd <= 0.0:
			var max_range: float = 260.0 if kind == "wisp" else 300.0
			var best_e: EnemyEntity = _find_nearest_enemy(apos, max_range)
			if best_e != null:
				var pkind: String = "wisp_bolt" if kind == "wisp" else "turret_bolt"
				spawn_player_projectile(owner_pid, pkind, apos, (best_e.pos - apos).normalized(), float(a["dmg"]), 4.0)
				cd = 0.85 if kind == "wisp" else 0.65
				if kind == "turret":
					a["fire_anim"] = 0.42
			else:
				cd = 0.20
		a["cooldown"] = cd
		kept.append(a)
	allies = kept


func _step_zones(dt: float, players: Dictionary, drop_mgr: DropManager, events: Array[String]) -> void:
	var kept: Array[Dictionary] = []
	for z_val in zones:
		var z: Dictionary = z_val
		var age: float = float(z["age"]) + dt
		z["age"] = age
		if age >= float(z["max_age"]):
			continue
		var zkind: String = str(z["kind"])
		var zpos: Vector2 = Vector2(float(z["x"]), float(z["y"]))
		var rad: float = float(z["radius"])
		var tick: float = float(z["tick"]) - dt
		if tick <= 0.0:
			if zkind == "sanctuary":
				for p_val in players.values():
					var pl: PlayerEntity = p_val as PlayerEntity
					if pl.pos.distance_to(zpos) <= rad:
						pl.hp = minf(pl.max_hp, pl.hp + float(z["power"]))
				tick = 0.80
			elif zkind == "acid_pool":
				for k in enemies.keys():
					var e: EnemyEntity = enemies[k] as EnemyEntity
					if e.hp > 0.0 and e.pos.distance_to(zpos) <= (rad + e.half_w()):
						e.corroded_timer = 2.0
						var prev_hp_z: float = e.hp
						var res: Dictionary = e.apply_hit(float(z["power"]), 0.0, Vector2.ZERO)
						var eff_z: float = prev_hp_z - e.hp
						if eff_z > 0.0:
							pending_damage_events.append({"pos": e.pos + Vector2(0.0, -e.half_h() - 8.0), "amount": eff_z})
						if bool(res["killed"]):
							_handle_enemy_death(e, players, drop_mgr, events)
							if e.id == active_boss_id:
								active_boss_id = -1
							enemies.erase(e.id)
				tick = 0.50
			else:
				tick = 1.0
		z["tick"] = tick
		kept.append(z)
	zones = kept


func _find_nearest_enemy(origin: Vector2, max_range: float) -> EnemyEntity:
	var best: EnemyEntity = null
	var best_d: float = max_range
	for e_val in enemies.values():
		var e: EnemyEntity = e_val as EnemyEntity
		if e.hp <= 0.0:
			continue
		var d: float = origin.distance_to(e.pos)
		if d < best_d:
			best_d = d
			best = e
	return best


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
		elif kind == "acid_flask":
			vel.y += 380.0 * dt
			p["vy"] = vel.y
		elif kind == "spore_orb":
			var t_pl: PlayerEntity = _find_nearest_player(pos, players)
			if t_pl != null and t_pl.hp > 0.0:
				var desired: Vector2 = (t_pl.pos - pos).normalized() * 115.0
				vel = vel.lerp(desired, clampf(dt * 4.0, 0.0, 1.0)).normalized() * 115.0
				p["vx"] = vel.x
				p["vy"] = vel.y
		var prev_pos: Vector2 = pos
		pos += vel * dt
		if kind == "shockwave" or kind == "electric_wave":
			var gy: float = _find_ground_y(pos.x, pos.y, chunk_mgr)
			if absf((gy - 8.0) - pos.y) > TILE_SIZE * 2.5:
				continue
			pos.y = gy - 8.0
		p["x"] = pos.x
		p["y"] = pos.y

		var rad: float = float(p["r"])
		var hit_done: bool = false
		if bool(p["owner_enemy"]):
			if age >= float(p["delay"]):
				var is_ground_spike: bool = (kind == "root_spike" or kind == "abyss_pillar")
				var pr_rect: Rect2 = (
					Rect2(pos.x - 12.0, pos.y - 32.0, 24.0, 44.0)
					if is_ground_spike
					else Rect2(pos.x - rad, pos.y - rad, rad * 2.0, rad * 2.0)
				)
				var hit_pids: Array = p.get("hit_pids", [])
				var active_boss: EnemyEntity = get_active_boss()
				var eff_dmg: float = float(p["dmg"]) * enemy_damage_mult * (active_boss.get_rage_damage_mult() if active_boss != null else 1.0)
				for pl_val in players.values():
					var pl: PlayerEntity = pl_val as PlayerEntity
					if is_ground_spike and hit_pids.has(pl.peer_id):
						continue
					var p_rect: Rect2 = Rect2(pl.pos.x - PlayerEntity.HALF_W, pl.pos.y - PlayerEntity.HALF_H, PlayerEntity.WIDTH, PlayerEntity.HEIGHT)
					if p_rect.intersects(pr_rect):
						var res: Dictionary = _apply_enemy_damage(pl, eff_dmg, bool(p["can_parry"]))
						var r_type: String = str(res["result"])
						if r_type == "parry":
							_spawn_parry_spark(pos, pl.facing)
							if active_boss != null:
								active_boss.add_rage_stack(1)
								var rp: int = int(roundf((active_boss.get_rage_damage_mult() - 1.0) * 100.0))
								events.append("PARRY! Chefe irritado (Fúria x%d, +%d%% força)" % [active_boss.rage_stacks, rp])
							else:
								events.append("PARRY!")
						elif r_type == "perfect_dodge" or (r_type == "dodged" and pl.dodge_timer > 0.0):
							if active_boss != null:
								active_boss.add_rage_stack(1)
								var rpd: int = int(roundf((active_boss.get_rage_damage_mult() - 1.0) * 100.0))
								if r_type == "perfect_dodge":
									events.append("ESQUIVA PERFEITA! Chefe irritado (Fúria x%d, +%d%% força)" % [active_boss.rage_stacks, rpd])
								else:
									events.append("ESQUIVA! Chefe irritado (Fúria x%d)" % active_boss.rage_stacks)
							else:
								events.append("ESQUIVA PERFEITA!" if r_type == "perfect_dodge" else "ESQUIVA!")
						elif r_type == "hit" or r_type == "dead":
							if active_boss != null:
								active_boss.reset_rage()
						if is_ground_spike:
							hit_pids.append(pl.peer_id)
							p["hit_pids"] = hit_pids
						else:
							hit_done = true
							break
		else:
			# Player projectile vs solid block (swept check to tip) or enemies
			var dir_n: Vector2 = vel.normalized() if vel.length_squared() > 0.01 else Vector2.RIGHT
			var tip_off: float = 12.0 if kind == "arrow" else rad
			var tip_pos: Vector2 = pos + dir_n * tip_off
			var hit_solid: bool = false
			var hit_pos: Vector2 = pos
			for frac in [0.33, 0.66, 1.0]:
				var sp: Vector2 = prev_pos.lerp(tip_pos, frac)
				var stx: int = floori(sp.x / TILE_SIZE)
				var sty: int = floori(sp.y / TILE_SIZE)
				if chunk_mgr.is_solid_at(stx, sty):
					hit_solid = true
					hit_pos = sp
					break
			if hit_solid:
				if kind == "acid_flask":
					var pool_y: float = _find_ground_y(hit_pos.x, hit_pos.y - 8.0, chunk_mgr) - 4.0
					spawn_zone("acid_pool", Vector2(hit_pos.x, pool_y), 44.0, float(p["dmg"]) * 0.55, 5.5, int(p["owner_pid"]))
				hit_done = true
			else:
				for k in enemies.keys():
					var e: EnemyEntity = enemies[k] as EnemyEntity
					var e_rect: Rect2 = Rect2(e.pos.x - e.half_w(), e.pos.y - e.half_h(), e.width, e.height)
					var pr_rect: Rect2 = Rect2(pos.x - rad, pos.y - rad, rad * 2.0, rad * 2.0)
					if e_rect.intersects(pr_rect):
						var ranged_res: String = _resolve_boss_ranged_hit(e, p, players)
						if ranged_res == "parry":
							e.hurt_flash = 0.08
							events.append("PARRY DO CHEFE! Projétil rebatido à distância!")
							p["owner_enemy"] = true
							p["can_parry"] = true
							p["vx"] = -vel.x
							p["vy"] = -vel.y * 0.4
							p["dmg"] = maxf(10.0, float(p["dmg"]) * 0.5)
							p["age"] = 0.0
							p["delay"] = 0.08
							p["max_age"] = 3.5
							break
						var dmg: float = float(p["dmg"]) * (1.8 if e.is_staggered() else 1.0)
						if ranged_res == "resisted":
							dmg *= BOSS_RANGED_RESIST_MULT
						var kb: Vector2 = Vector2(signf(vel.x) * 90.0, -70.0)
						var prev_hp_p: float = e.hp
						var apply_res: Dictionary = e.apply_hit(dmg, float(p["stagger"]), kb)
						var eff_p: float = prev_hp_p - e.hp
						if eff_p > 0.0:
							pending_damage_events.append({"pos": e.pos + Vector2(0.0, -e.half_h() - 8.0), "amount": eff_p})
						if kind == "acid_flask":
							e.corroded_timer = 2.5
							var pool_y2: float = _find_ground_y(e.pos.x, e.pos.y, chunk_mgr) - 4.0
							spawn_zone("acid_pool", Vector2(e.pos.x, pool_y2), 44.0, float(p["dmg"]) * 0.55, 5.5, int(p["owner_pid"]))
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
		death_effects.append({
			"kind": "boss_ironroot_warden",
			"x": e.pos.x,
			"y": e.pos.y + e.half_h(),
			"facing": e.facing,
			"age": 0.0,
			"ttl": 2.3
		})
		drop_mgr.spawn_drop("ironroot_core", 1, e.pos, Vector2(-35.0, -140.0), 0.1)
		drop_mgr.spawn_drop("ironroot_greatsword", 1, e.pos, Vector2(35.0, -140.0), 0.1)
		drop_mgr.spawn_drop("iron_bar", 6, e.pos, Vector2(0.0, -130.0), 0.1)
		_grant_boss_core(e, 2, players, events)
	elif e.kind == "boss_voltaic_golem":
		drop_mgr.spawn_drop("voltaic_core", 1, e.pos, Vector2(-35.0, -140.0), 0.1)
		drop_mgr.spawn_drop("voltaic_hammer", 1, e.pos, Vector2(35.0, -140.0), 0.1)
		drop_mgr.spawn_drop("neo_crystal", 8, e.pos, Vector2(0.0, -130.0), 0.1)
		_grant_boss_core(e, 2, players, events)
	elif e.kind == "boss_abyssal_echo_lady":
		drop_mgr.spawn_drop("abyssal_core", 1, e.pos, Vector2(-35.0, -140.0), 0.1)
		drop_mgr.spawn_drop("abyssal_scythe", 1, e.pos, Vector2(35.0, -140.0), 0.1)
		drop_mgr.spawn_drop("abyss_crystal", 8, e.pos, Vector2(0.0, -130.0), 0.1)
		_grant_boss_core(e, 3, players, events)
	elif e.kind == "boss_neo_sovereign":
		drop_mgr.spawn_drop("sovereign_core", 1, e.pos, Vector2(-35.0, -140.0), 0.1)
		drop_mgr.spawn_drop("core_tear", 2, e.pos, Vector2(35.0, -140.0), 0.1)
		drop_mgr.spawn_drop("abyss_crystal", 12, e.pos, Vector2(0.0, -130.0), 0.1)
		_grant_boss_core(e, 4, players, events)


func _grant_boss_core(e: EnemyEntity, pts: int, players: Dictionary, events: Array[String]) -> void:
	var granted_first: bool = false
	for p_val in players.values():
		var pl: PlayerEntity = p_val as PlayerEntity
		if not (e.kind in pl.defeated_bosses):
			pl.defeated_bosses.append(e.kind)
			pl.core_points += pts
			granted_first = true
	events.append(
		"VITÓRIA! %s derrotado (+%d Pontos de Núcleo)!" % [e.name, pts]
		if granted_first else
		"%s derrotado!" % e.name
	)


func _check_player_respawns(chunk_mgr: ChunkManager, players: Dictionary, events: Array[String]) -> void:
	var alive_count: int = 0
	var any_dead: bool = false
	for p_val in players.values():
		var pl_check: PlayerEntity = p_val as PlayerEntity
		if pl_check.hp > 0.0:
			alive_count += 1
		else:
			any_dead = true

	if any_dead and not players.is_empty() and alive_count == 0:
		var boss: EnemyEntity = get_active_boss()
		if boss != null:
			var bname: String = boss.name
			enemies.erase(boss.id)
			active_boss_id = -1
			var kept_proj: Array[Dictionary] = []
			for pr_val in projectiles:
				var pr: Dictionary = pr_val
				if not bool(pr.get("owner_enemy", false)):
					kept_proj.append(pr)
			projectiles = kept_proj
			events.append("Todos caíram! %s recuou." % bname)

	for p_val in players.values():
		var pl: PlayerEntity = p_val as PlayerEntity
		if pl.hp <= 0.0:
			var kept_allies: Array[Dictionary] = []
			for a_val in allies:
				var a: Dictionary = a_val
				if str(a.get("kind", "")) == "wisp" and int(a.get("owner_pid", 0)) == pl.peer_id:
					continue
				kept_allies.append(a)
			allies = kept_allies

			pl.pos = chunk_mgr.get_spawn_world_pos()
			pl.vel = Vector2.ZERO
			pl.fall_peak_y = pl.pos.y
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
	if e.kind == "cavern_wraith" or e.kind == "boss_abyssal_echo_lady" or e.kind == "boss_neo_sovereign":
		e.pos += e.vel * dt
		return

	var grav_g: float = chunk_mgr.get_gravity_scale_at(e.pos)
	e.vel.y = minf(MAX_FALL_SPEED * maxf(0.32, sqrt(grav_g)), e.vel.y + GRAVITY * grav_g * dt)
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
		"allies": allies.duplicate(true),
		"zones": zones.duplicate(true),
		"death_effects": death_effects.duplicate(true),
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
	allies.clear()
	for al in d.get("allies", []):
		if typeof(al) == TYPE_DICTIONARY:
			allies.append(al)
	zones.clear()
	for zn in d.get("zones", []):
		if typeof(zn) == TYPE_DICTIONARY:
			zones.append(zn)
	death_effects.clear()
	for fx in d.get("death_effects", []):
		if typeof(fx) == TYPE_DICTIONARY:
			death_effects.append(fx)
	active_boss_id = int(d.get("boss_id", -1))
