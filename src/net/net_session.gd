class_name NetSession
extends Node

## Authoritative Host-Client multiplayer session via ENet (Solo = local transparent Host).

signal session_started(is_host: bool, seed_val: int)
signal session_failed(reason: String)
signal block_changed(wx: int, wy: int, block_id: int, is_wall: bool)
signal feedback_message(msg: String)
signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)

const DEFAULT_PORT: int = 7777
const MAX_REACH_TILES: float = 9.0

var is_active: bool = false
var is_host: bool = true
var world_seed: int = 2026

var chunk_mgr: ChunkManager
var drop_mgr: DropManager
var day_night: DayNightCycle
var enemy_mgr: EnemyManager
var data_loader: DataLoader
var players: Dictionary = {} # peer_id -> PlayerEntity


func setup(p_data: DataLoader) -> void:
	data_loader = p_data


func start_solo(p_seed: int) -> void:
	stop_session()
	world_seed = p_seed
	is_host = true
	is_active = true
	if is_inside_tree():
		multiplayer.multiplayer_peer = null
	day_night = DayNightCycle.new()
	chunk_mgr = ChunkManager.new(world_seed, data_loader)
	chunk_mgr.update_ambient_sky(day_night.get_ambient_sky_light())
	drop_mgr = DropManager.new()
	enemy_mgr = EnemyManager.new()
	_spawn_player_record(1, "Viajante")
	session_started.emit(true, world_seed)


func host_coop(p_seed: int, port: int = DEFAULT_PORT) -> bool:
	stop_session()
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(port, 8)
	if err != OK:
		session_failed.emit("Falha ao abrir servidor na porta %d (erro %d)" % [port, err])
		return false

	world_seed = p_seed
	is_host = true
	is_active = true
	multiplayer.multiplayer_peer = peer
	_connect_signals()

	day_night = DayNightCycle.new()
	chunk_mgr = ChunkManager.new(world_seed, data_loader)
	chunk_mgr.update_ambient_sky(day_night.get_ambient_sky_light())
	drop_mgr = DropManager.new()
	enemy_mgr = EnemyManager.new()
	_spawn_player_record(1, "Host")
	session_started.emit(true, world_seed)
	return true


func join_coop(ip: String, port: int = DEFAULT_PORT) -> bool:
	stop_session()
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(ip, port)
	if err != OK:
		session_failed.emit("Falha ao conectar em %s:%d (erro %d)" % [ip, port, err])
		return false

	is_host = false
	is_active = true
	multiplayer.multiplayer_peer = peer
	_connect_signals()
	return true


func stop_session() -> void:
	if is_inside_tree():
		_disconnect_signals()
		if multiplayer.multiplayer_peer != null:
			multiplayer.multiplayer_peer.close()
			multiplayer.multiplayer_peer = null
	players.clear()
	chunk_mgr = null
	drop_mgr = null
	day_night = null
	enemy_mgr = null
	is_active = false


func save_current_world(world_name: String = "world_1") -> bool:
	if not is_host:
		feedback_message.emit("Apenas o Host pode salvar o mundo.")
		return false
	var ok: bool = SaveManager.save_game(self, world_name)
	feedback_message.emit("Mundo salvo!" if ok else "Falha ao salvar mundo.")
	return ok


func load_saved_world(world_name: String = "world_1") -> bool:
	var ok: bool = SaveManager.load_game(self, world_name)
	if not ok:
		session_failed.emit("Nenhum mundo salvo encontrado.")
	return ok


func get_local_peer_id() -> int:
	if not is_inside_tree() or multiplayer.multiplayer_peer == null:
		return 1
	return multiplayer.get_unique_id()


func get_local_player() -> PlayerEntity:
	return players.get(get_local_peer_id(), null) as PlayerEntity


func request_mine_tile(wx: int, wy: int) -> void:
	if not is_active or chunk_mgr == null:
		return
	if is_host:
		_server_apply_mine(get_local_peer_id(), wx, wy)
	else:
		rpc_id(1, "_rpc_req_mine", wx, wy)


func request_place_tile(wx: int, wy: int, slot_idx: int) -> void:
	if not is_active or chunk_mgr == null:
		return
	if is_host:
		_server_apply_place(get_local_peer_id(), wx, wy, slot_idx)
	else:
		rpc_id(1, "_rpc_req_place", wx, wy, slot_idx)


func request_craft(recipe_id: String) -> void:
	if not is_active or chunk_mgr == null:
		return
	if is_host:
		_server_apply_craft(get_local_peer_id(), recipe_id)
	else:
		rpc_id(1, "_rpc_req_craft", recipe_id)


func request_swap_slots(idx_a: int, idx_b: int) -> void:
	if not is_active:
		return
	if is_host:
		_server_apply_swap(get_local_peer_id(), idx_a, idx_b)
	else:
		rpc_id(1, "_rpc_req_swap", idx_a, idx_b)


func request_drop_slot(slot_idx: int, drop_all: bool = false) -> void:
	if not is_active or drop_mgr == null:
		return
	if is_host:
		_server_apply_drop(get_local_peer_id(), slot_idx, drop_all)
	else:
		rpc_id(1, "_rpc_req_drop", slot_idx, drop_all)


func request_attack(aim_world: Vector2) -> void:
	if not is_active or enemy_mgr == null:
		return
	if is_host:
		_server_apply_attack(get_local_peer_id(), aim_world)
	else:
		rpc_id(1, "_rpc_req_attack", aim_world)


func request_parry() -> void:
	if not is_active:
		return
	if is_host:
		_server_apply_parry(get_local_peer_id())
	else:
		rpc_id(1, "_rpc_req_parry")


func request_spend_attribute(attr_key: String) -> void:
	if not is_active:
		return
	if is_host:
		_server_apply_spend_attr(get_local_peer_id(), attr_key)
	else:
		rpc_id(1, "_rpc_req_spend_attr", attr_key)


func request_debug_action(action: String, arg: String = "") -> void:
	if not is_active:
		return
	if is_host:
		_server_apply_debug(get_local_peer_id(), action, arg)
	else:
		rpc_id(1, "_rpc_req_debug", action, arg)


func step_drops(dt: float) -> void:
	if not is_active or chunk_mgr == null or drop_mgr == null:
		return
	var pickups: Array[Dictionary] = drop_mgr.step(dt, chunk_mgr, players, data_loader, is_host)
	if is_host and not pickups.is_empty():
		var notified: Dictionary = {}
		for ev in pickups:
			var pid: int = int(ev.get("peer_id", 1))
			if pid != 1 and not notified.has(pid) and players.has(pid) and _has_active_peer():
				notified[pid] = true
				rpc_id(pid, "_rpc_sync_inventory", (players[pid] as PlayerEntity).inventory.to_array())


func step_simulation(dt: float) -> void:
	if not is_active or chunk_mgr == null:
		return
	if day_night != null and day_night.step(dt):
		chunk_mgr.update_ambient_sky(day_night.get_ambient_sky_light())

	step_drops(dt)

	if enemy_mgr != null:
		var evs: Array[String] = enemy_mgr.step(dt, chunk_mgr, players, drop_mgr, day_night, data_loader, is_host)
		for msg in evs:
			if is_host:
				_broadcast_feedback(msg)


func send_local_player_snapshot() -> void:
	if not is_active or not _has_active_peer():
		return
	var local_p: PlayerEntity = get_local_player()
	if local_p == null:
		return
	if is_host:
		var all_states: Array = []
		for pid in players.keys():
			var pl: PlayerEntity = players[pid] as PlayerEntity
			var d: Dictionary = pl.to_net_dict()
			d["hp"] = pl.hp
			d["max_hp"] = pl.max_hp
			d["core_points"] = pl.core_points
			d["attrs"] = pl.attributes
			all_states.append(d)
		rpc("_rpc_sync_players", all_states)
		if drop_mgr != null:
			rpc("_rpc_sync_drops", drop_mgr.to_net_array())
		if day_night != null and enemy_mgr != null:
			rpc("_rpc_sync_world_sim", day_night.time_of_day, enemy_mgr.to_net_dict())
	else:
		rpc_id(1, "_rpc_client_state", local_p.to_net_dict())


func _spawn_player_record(pid: int, p_name: String) -> PlayerEntity:
	var p: PlayerEntity = PlayerEntity.new()
	p.peer_id = pid
	p.display_name = p_name
	p.give_starter_kit(data_loader)
	if chunk_mgr != null:
		p.pos = chunk_mgr.get_spawn_world_pos()
	players[pid] = p
	return p


func _connect_signals() -> void:
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected)
	if not multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	if not multiplayer.connection_failed.is_connected(_on_connection_failed):
		multiplayer.connection_failed.connect(_on_connection_failed)


func _disconnect_signals() -> void:
	if multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.disconnect(_on_peer_connected)
	if multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.disconnect(_on_peer_disconnected)
	if multiplayer.connection_failed.is_connected(_on_connection_failed):
		multiplayer.connection_failed.disconnect(_on_connection_failed)


func _on_peer_connected(pid: int) -> void:
	if is_host:
		var pl: PlayerEntity = _spawn_player_record(pid, "Aliado %d" % pid)
		rpc_id(pid, "_rpc_initial_world", world_seed, chunk_mgr.serialize_deltas())
		rpc_id(pid, "_rpc_sync_inventory", pl.inventory.to_array())
		if drop_mgr != null:
			rpc_id(pid, "_rpc_sync_drops", drop_mgr.to_net_array())
		if day_night != null and enemy_mgr != null:
			rpc_id(pid, "_rpc_sync_world_sim", day_night.time_of_day, enemy_mgr.to_net_dict())
	peer_joined.emit(pid)


func _on_peer_disconnected(pid: int) -> void:
	players.erase(pid)
	peer_left.emit(pid)


func _on_connection_failed() -> void:
	stop_session()
	session_failed.emit("Não foi possível conectar ao servidor.")


func _can_reach(pid: int, wx: int, wy: int) -> bool:
	var p: PlayerEntity = players.get(pid, null) as PlayerEntity
	if p == null:
		return false
	var tile_center: Vector2 = Vector2((float(wx) + 0.5) * 16.0, (float(wy) + 0.5) * 16.0)
	return p.pos.distance_to(tile_center) <= MAX_REACH_TILES * 16.0


func _has_active_peer() -> bool:
	return is_inside_tree() and multiplayer.multiplayer_peer != null


func _emit_feedback_to(pid: int, msg: String) -> void:
	if pid == get_local_peer_id() or not _has_active_peer():
		feedback_message.emit(msg)
	elif is_host:
		rpc_id(pid, "_rpc_feedback", msg)


func _broadcast_feedback(msg: String) -> void:
	feedback_message.emit(msg)
	if is_host and _has_active_peer():
		rpc("_rpc_feedback", msg)


func _sync_peer_inventory(pid: int) -> void:
	if pid != get_local_peer_id() and is_host and _has_active_peer() and players.has(pid):
		rpc_id(pid, "_rpc_sync_inventory", (players[pid] as PlayerEntity).inventory.to_array())


func _server_apply_mine(pid: int, wx: int, wy: int) -> void:
	if not _can_reach(pid, wx, wy):
		return
	var pl: PlayerEntity = players.get(pid, null) as PlayerEntity
	if pl == null:
		return
	var tool_power: int = pl.get_selected_tool_power(data_loader)
	var tile_center: Vector2 = Vector2((float(wx) + 0.5) * 16.0, (float(wy) + 0.5) * 16.0)

	var cur_block: int = chunk_mgr.get_block_at(wx, wy)
	if cur_block != 0:
		var bdef: Dictionary = data_loader.get_block(cur_block)
		var hardness: int = int(bdef.get("hardness", 1))
		if hardness > tool_power:
			_emit_feedback_to(pid, "Picareta insuficiente (Poder %d)" % hardness)
			return
		var drop_code: Variant = bdef.get("drop_item", null)
		chunk_mgr.set_block_at(wx, wy, 0, true)
		block_changed.emit(wx, wy, 0, false)
		if drop_code != null and not str(drop_code).is_empty() and drop_mgr != null:
			drop_mgr.spawn_drop(str(drop_code), 1, tile_center, Vector2(randf_range(-38.0, 38.0), -110.0), 0.10)
		if _has_active_peer():
			rpc("_rpc_apply_tile_change", wx, wy, 0, false)
		return

	var cur_wall: int = chunk_mgr.get_wall_at(wx, wy)
	if cur_wall != 0:
		var wdef: Dictionary = data_loader.get_block(cur_wall)
		var drop_wall: Variant = wdef.get("drop_item", null)
		chunk_mgr.set_wall_at(wx, wy, 0, true)
		block_changed.emit(wx, wy, 0, true)
		if drop_wall != null and not str(drop_wall).is_empty() and drop_mgr != null:
			drop_mgr.spawn_drop(str(drop_wall), 1, tile_center, Vector2(randf_range(-32.0, 32.0), -95.0), 0.10)
		if _has_active_peer():
			rpc("_rpc_apply_tile_change", wx, wy, 0, true)


func _server_apply_place(pid: int, wx: int, wy: int, slot_idx: int) -> void:
	if not _can_reach(pid, wx, wy):
		return
	var pl: PlayerEntity = players.get(pid, null) as PlayerEntity
	if pl == null:
		return
	var slot_data: Dictionary = pl.inventory.get_slot(slot_idx)
	var item_id: String = str(slot_data.get("id", ""))
	var count: int = int(slot_data.get("count", 0))
	if item_id.is_empty() or count <= 0 or not data_loader.items_by_id.has(item_id):
		return

	var item_def: Dictionary = data_loader.items_by_id[item_id]
	var block_code: Variant = item_def.get("place_block", null)
	if block_code == null:
		return
	var bid: int = data_loader.get_block_id(str(block_code))
	if bid <= 0:
		return

	var is_wall: bool = data_loader.is_block_wall(bid)
	if is_wall:
		if chunk_mgr.get_wall_at(wx, wy) != 0:
			return
		if not pl.inventory.consume_from_slot(slot_idx, 1):
			return
		chunk_mgr.set_wall_at(wx, wy, bid, true)
		block_changed.emit(wx, wy, bid, true)
		_sync_peer_inventory(pid)
		if _has_active_peer():
			rpc("_rpc_apply_tile_change", wx, wy, bid, true)
	else:
		if chunk_mgr.get_block_at(wx, wy) != 0:
			return
		if data_loader.is_block_solid(bid):
			var tile_rect: Rect2 = Rect2(float(wx) * 16.0, float(wy) * 16.0, 16.0, 16.0)
			for p_val in players.values():
				var other: PlayerEntity = p_val as PlayerEntity
				var p_rect: Rect2 = Rect2(other.pos.x - PlayerEntity.HALF_W, other.pos.y - PlayerEntity.HALF_H, PlayerEntity.WIDTH, PlayerEntity.HEIGHT)
				if p_rect.intersects(tile_rect):
					return
		if not pl.inventory.consume_from_slot(slot_idx, 1):
			return
		chunk_mgr.set_block_at(wx, wy, bid, true)
		block_changed.emit(wx, wy, bid, false)
		_sync_peer_inventory(pid)
		if _has_active_peer():
			rpc("_rpc_apply_tile_change", wx, wy, bid, false)


func _server_apply_craft(pid: int, recipe_id: String) -> void:
	var pl: PlayerEntity = players.get(pid, null) as PlayerEntity
	if pl == null or chunk_mgr == null:
		return
	if CraftingSystem.craft_recipe(recipe_id, pl, chunk_mgr, data_loader):
		var r: Dictionary = data_loader.get_recipe_by_id(recipe_id)
		var out_id: String = str(r.get("output", ""))
		var out_amt: int = int(r.get("amount", 1))
		var out_name: String = str(data_loader.get_item(out_id).get("name", out_id))
		_emit_feedback_to(pid, "Criado: %s x%d" % [out_name, out_amt])
		_sync_peer_inventory(pid)
	else:
		_emit_feedback_to(pid, "Faltam ingredientes, estação ou espaço")


func _server_apply_swap(pid: int, idx_a: int, idx_b: int) -> void:
	var pl: PlayerEntity = players.get(pid, null) as PlayerEntity
	if pl == null:
		return
	pl.inventory.swap_slots(idx_a, idx_b, data_loader)
	_sync_peer_inventory(pid)


func _server_apply_drop(pid: int, slot_idx: int, drop_all: bool) -> void:
	var pl: PlayerEntity = players.get(pid, null) as PlayerEntity
	if pl == null or drop_mgr == null:
		return
	var s: Dictionary = pl.inventory.get_slot(slot_idx)
	var item_id: String = str(s.get("id", ""))
	var cnt: int = int(s.get("count", 0))
	if item_id.is_empty() or cnt <= 0:
		return
	var drop_amt: int = cnt if drop_all else 1
	if not pl.inventory.consume_from_slot(slot_idx, drop_amt):
		return
	var spawn_pos: Vector2 = pl.pos + Vector2(float(pl.facing) * 18.0, -4.0)
	var throw_vel: Vector2 = Vector2(float(pl.facing) * 85.0, -70.0)
	drop_mgr.spawn_drop(item_id, drop_amt, spawn_pos, throw_vel, 0.65)
	_sync_peer_inventory(pid)


func _server_apply_attack(pid: int, aim_world: Vector2) -> void:
	var pl: PlayerEntity = players.get(pid, null) as PlayerEntity
	if pl == null or enemy_mgr == null:
		return
	var sid: String = pl.get_selected_item_id()
	if sid.is_empty():
		return
	var item_def: Dictionary = data_loader.get_item(sid)
	if item_def.is_empty():
		return
	var kind: String = str(item_def.get("kind", ""))

	if kind == "consumable":
		if pl.potion_cooldown > 0.0:
			_emit_feedback_to(pid, "Poção em recarga (%.1fs)" % pl.potion_cooldown)
			return
		if item_def.has("heal"):
			if pl.hp >= pl.max_hp:
				return
			pl.inventory.consume_from_slot(pl.selected_slot, 1)
			pl.hp = minf(pl.max_hp, pl.hp + float(item_def["heal"]))
			pl.potion_cooldown = PlayerEntity.POTION_COOLDOWN
			_emit_feedback_to(pid, "+%d HP" % int(item_def["heal"]))
			_sync_peer_inventory(pid)
		elif item_def.has("restore_energy"):
			if pl.energy >= pl.max_energy:
				return
			pl.inventory.consume_from_slot(pl.selected_slot, 1)
			pl.energy = minf(pl.max_energy, pl.energy + float(item_def["restore_energy"]))
			pl.potion_cooldown = 1.2
			_emit_feedback_to(pid, "+%d Energia" % int(item_def["restore_energy"]))
			_sync_peer_inventory(pid)
		return

	if kind == "summon":
		if str(item_def.get("summon_boss", "")) == "boss_ironroot_warden":
			var b: EnemyEntity = enemy_mgr.spawn_boss_ironroot(pl.pos, players.size(), data_loader)
			if b != null:
				pl.inventory.consume_from_slot(pl.selected_slot, 1)
				_sync_peer_inventory(pid)
				_broadcast_feedback("Vigia da Raiz Férrea despertou!")
			else:
				_emit_feedback_to(pid, "Já existe um chefe ativo!")
		return

	if kind == "core":
		var pts: int = int(item_def.get("core_points", 1))
		if pl.inventory.consume_from_slot(pl.selected_slot, 1):
			pl.core_points += pts
			_sync_peer_inventory(pid)
			_emit_feedback_to(pid, "+%d Pontos de Núcleo (abra Tab)" % pts)
		return

	if kind != "weapon":
		return

	var e_cost: float = float(item_def.get("energy_cost", 0.0))
	if e_cost > 0.0:
		if pl.energy < e_cost:
			_emit_feedback_to(pid, "Energia insuficiente")
			return
		pl.energy -= e_cost

	pl.trigger_attack_anim()

	if item_def.has("heal"):
		var hres: Dictionary = CombatSystem.calc_weapon_hit(item_def, pl, false, false)
		var heal_amt: float = float(hres["heal"])
		for other_val in players.values():
			var other: PlayerEntity = other_val as PlayerEntity
			if other.pos.distance_to(pl.pos) <= 140.0:
				other.hp = minf(other.max_hp, other.hp + heal_amt)
		_emit_feedback_to(pid, "Cura +%d HP" % int(heal_amt))
		return

	var arch: String = str(item_def.get("archetype_hint", ""))
	if arch == "atirador" or arch == "mago":
		var res: Dictionary = CombatSystem.calc_weapon_hit(item_def, pl, false)
		var pkind: String = "arrow" if arch == "atirador" else "spark_bolt"
		var dir: Vector2 = (aim_world - pl.pos).normalized()
		pl.facing = 1 if dir.x >= 0.0 else -1
		enemy_mgr.spawn_player_projectile(pid, pkind, pl.pos + dir * 16.0, dir, float(res["damage"]), float(res["stagger"]))
		return

	var hits: Array[Dictionary] = enemy_mgr.player_melee_attack(pl, item_def, aim_world)
	for h in hits:
		if bool(h["staggered"]):
			_broadcast_feedback("Postura quebrada! (+80% dano crítico)")
		elif bool(h["phase2"]):
			_broadcast_feedback("Vigia da Raiz Férrea entrou em FASE 2!")


func _server_apply_parry(pid: int) -> void:
	var pl: PlayerEntity = players.get(pid, null) as PlayerEntity
	if pl != null:
		pl.trigger_parry()


func _server_apply_spend_attr(pid: int, attr_key: String) -> void:
	var pl: PlayerEntity = players.get(pid, null) as PlayerEntity
	if pl == null:
		return
	if pl.spend_core_point(attr_key):
		_emit_feedback_to(pid, "%s aumentado para %d" % [attr_key, int(pl.attributes[attr_key])])
		_sync_peer_inventory(pid)


func _server_apply_debug(pid: int, action: String, arg: String) -> void:
	var pl: PlayerEntity = players.get(pid, null) as PlayerEntity
	if pl == null or chunk_mgr == null or enemy_mgr == null:
		return

	if action == "spawn_enemy":
		var kind: String = arg if not arg.is_empty() else "slime_voltaic"
		var spawn_pos: Vector2 = pl.pos + Vector2(float(pl.facing) * 110.0, -32.0)
		var e: EnemyEntity = enemy_mgr.spawn_enemy(kind, spawn_pos, players.size(), data_loader)
		_broadcast_feedback("Debug: %s spawnado" % e.name)
	elif action == "spawn_boss":
		var b: EnemyEntity = enemy_mgr.spawn_boss_ironroot(pl.pos, players.size(), data_loader)
		if b != null:
			_broadcast_feedback("Debug: Vigia da Raiz Férrea spawnado!")
		else:
			_emit_feedback_to(pid, "Já existe um chefe ativo!")
	elif action == "clear_enemies":
		enemy_mgr.clear()
		_broadcast_feedback("Debug: inimigos removidos")
	elif action == "toggle_time":
		if day_night != null:
			day_night.time_of_day = (10.0 / 24.0) if day_night.is_night() else (22.0 / 24.0)
			chunk_mgr.update_ambient_sky(day_night.get_ambient_sky_light())
			_broadcast_feedback("Debug: " + day_night.get_clock_string())
	elif action == "full_heal":
		pl.hp = pl.max_hp
		pl.stamina = pl.max_stamina
		pl.energy = pl.max_energy
		_emit_feedback_to(pid, "Debug: vida/stamina/energia restauradas")
	elif action == "add_core_points":
		var pts: int = maxi(1, int(arg)) if arg.is_valid_int() else 5
		pl.core_points += pts
		_emit_feedback_to(pid, "Debug: +%d Pontos de Núcleo" % pts)
	elif action == "give_combat_kit":
		pl.inventory.add_item("neo_blade", 1, data_loader)
		pl.inventory.add_item("copper_bow", 1, data_loader)
		pl.inventory.add_item("spark_staff", 1, data_loader)
		pl.inventory.add_item("healing_chime", 1, data_loader)
		pl.inventory.add_item("minor_hp_potion", 5, data_loader)
		pl.inventory.add_item("ironroot_seal", 2, data_loader)
		_sync_peer_inventory(pid)
		_emit_feedback_to(pid, "Debug: Kit de Combate adicionado")


@rpc("any_peer", "reliable")
func _rpc_req_debug(action: String, arg: String) -> void:
	if is_host:
		_server_apply_debug(multiplayer.get_remote_sender_id(), action, arg)


@rpc("any_peer", "reliable")
func _rpc_req_mine(wx: int, wy: int) -> void:
	if is_host:
		_server_apply_mine(multiplayer.get_remote_sender_id(), wx, wy)


@rpc("any_peer", "reliable")
func _rpc_req_place(wx: int, wy: int, slot_idx: int) -> void:
	if is_host:
		_server_apply_place(multiplayer.get_remote_sender_id(), wx, wy, slot_idx)


@rpc("any_peer", "reliable")
func _rpc_req_craft(recipe_id: String) -> void:
	if is_host:
		_server_apply_craft(multiplayer.get_remote_sender_id(), recipe_id)


@rpc("any_peer", "reliable")
func _rpc_req_swap(idx_a: int, idx_b: int) -> void:
	if is_host:
		_server_apply_swap(multiplayer.get_remote_sender_id(), idx_a, idx_b)


@rpc("any_peer", "reliable")
func _rpc_req_drop(slot_idx: int, drop_all: bool) -> void:
	if is_host:
		_server_apply_drop(multiplayer.get_remote_sender_id(), slot_idx, drop_all)


@rpc("any_peer", "reliable")
func _rpc_req_attack(aim_world: Vector2) -> void:
	if is_host:
		_server_apply_attack(multiplayer.get_remote_sender_id(), aim_world)


@rpc("any_peer", "reliable")
func _rpc_req_parry() -> void:
	if is_host:
		_server_apply_parry(multiplayer.get_remote_sender_id())


@rpc("any_peer", "reliable")
func _rpc_req_spend_attr(attr_key: String) -> void:
	if is_host:
		_server_apply_spend_attr(multiplayer.get_remote_sender_id(), attr_key)


@rpc("authority", "reliable")
func _rpc_initial_world(p_seed: int, deltas: Dictionary) -> void:
	world_seed = p_seed
	day_night = DayNightCycle.new()
	chunk_mgr = ChunkManager.new(world_seed, data_loader)
	chunk_mgr.apply_deltas(deltas)
	drop_mgr = DropManager.new()
	enemy_mgr = EnemyManager.new()
	_spawn_player_record(get_local_peer_id(), "Aliado")
	session_started.emit(false, world_seed)


@rpc("authority", "reliable")
func _rpc_apply_tile_change(wx: int, wy: int, block_id: int, is_wall: bool) -> void:
	if is_host or chunk_mgr == null:
		return
	if is_wall:
		chunk_mgr.set_wall_at(wx, wy, block_id, true)
	else:
		chunk_mgr.set_block_at(wx, wy, block_id, true)
	block_changed.emit(wx, wy, block_id, is_wall)


@rpc("authority", "reliable")
func _rpc_sync_inventory(inv_array: Array) -> void:
	if is_host:
		return
	var lp: PlayerEntity = get_local_player()
	if lp != null:
		lp.inventory.from_array(inv_array)


@rpc("authority", "reliable")
func _rpc_feedback(msg: String) -> void:
	feedback_message.emit(msg)


@rpc("any_peer", "unreliable_ordered")
func _rpc_client_state(state_dict: Dictionary) -> void:
	if not is_host:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if not players.has(sender):
		_spawn_player_record(sender, "Aliado %d" % sender)
	(players[sender] as PlayerEntity).apply_net_dict(state_dict)


@rpc("authority", "unreliable_ordered")
func _rpc_sync_players(all_states: Array) -> void:
	if is_host:
		return
	var local_id: int = get_local_peer_id()
	for entry in all_states:
		var d: Dictionary = entry
		var pid: int = int(d.get("peer_id", 0))
		if pid == local_id:
			var lp: PlayerEntity = get_local_player()
			if lp != null:
				lp.hp = float(d.get("hp", lp.hp))
				lp.max_hp = float(d.get("max_hp", lp.max_hp))
				lp.core_points = int(d.get("core_points", lp.core_points))
				if typeof(d.get("attrs", null)) == TYPE_DICTIONARY:
					lp.attributes = (d["attrs"] as Dictionary).duplicate(true)
			continue
		if not players.has(pid):
			_spawn_player_record(pid, str(d.get("name", "Aliado")))
		(players[pid] as PlayerEntity).apply_net_dict(d)


@rpc("authority", "unreliable_ordered")
func _rpc_sync_drops(drops_arr: Array) -> void:
	if is_host or drop_mgr == null:
		return
	drop_mgr.apply_net_snapshot(drops_arr)


@rpc("authority", "unreliable_ordered")
func _rpc_sync_world_sim(tod: float, enemy_dict: Dictionary) -> void:
	if is_host:
		return
	if day_night != null:
		day_night.time_of_day = tod
	if enemy_mgr != null:
		enemy_mgr.apply_net_dict(enemy_dict)
