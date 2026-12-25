class_name NetSession
extends Node

## Authoritative Host-Client multiplayer session via ENet (Solo = local transparent Host).

signal session_started(is_host: bool, seed_val: int)
signal session_failed(reason: String)
signal block_changed(wx: int, wy: int, block_id: int, is_wall: bool)
signal feedback_message(msg: String)
signal combat_feedback(world_pos: Vector2, amount: float, is_heal: bool)
signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)

const DEFAULT_PORT: int = 7777
const MAX_REACH_TILES: float = 5.5

var is_active: bool = false
var is_host: bool = true
var debug_mode: bool = false
var world_seed: int = 2026
var world_type: String = "standard"
var world_mode: String = "legacy" # "legacy" | "experimental"
var world_size: String = "legacy" # "legacy" | "small" | "medium" | "large" | "infinite"
var save_slot_name: String = "world_1"

var chunk_mgr: ChunkManager
var drop_mgr: DropManager
var day_night: DayNightCycle
var enemy_mgr: EnemyManager
var base_mgr: BaseManager
var exploration_map: ExplorationMap = ExplorationMap.new()
var rocket: RocketController = RocketController.new()
var data_loader: DataLoader
const BLOCK_DAMAGE_TTL: float = 6.0
const BLOCK_DAMAGE_CULL_DIST: float = 900.0

var players: Dictionary = {} # peer_id -> PlayerEntity
var mining_state: Dictionary = {} # peer_id -> {"tile": Vector2i, "dmg": float, "max_dmg": float}
var block_damage: Dictionary = {} # Vector2i -> {"dmg": float, "max_dmg": float, "age": float}


func setup(p_data: DataLoader) -> void:
	data_loader = p_data


func start_solo(p_seed: int, p_flat: bool = false, p_world_type: String = "standard", p_exp_size: String = "") -> void:
	stop_session()
	world_seed = p_seed
	world_type = p_world_type if EnemyManager.WORLD_TYPE_DAMAGE_MULT.has(p_world_type) else "standard"
	is_host = true
	is_active = true
	if is_inside_tree():
		multiplayer.multiplayer_peer = null
	day_night = DayNightCycle.new()
	var exp_cfg: Dictionary = {}
	if not p_exp_size.is_empty() and p_exp_size != "legacy":
		world_mode = "experimental"
		world_size = p_exp_size
		save_slot_name = "world_exp_1"
		exp_cfg = {"enabled": true, "size_id": p_exp_size}
	else:
		world_mode = "legacy"
		world_size = "legacy"
		save_slot_name = "world_1"
	chunk_mgr = ChunkManager.new(world_seed, data_loader, p_flat, exp_cfg)
	if chunk_mgr.is_experimental():
		chunk_mgr.structure_chests_generated.connect(_on_structure_chests_generated)
	chunk_mgr.update_ambient_sky(day_night.get_ambient_sky_light())
	drop_mgr = DropManager.new()
	enemy_mgr = EnemyManager.new()
	enemy_mgr.set_world_type(world_type)
	base_mgr = BaseManager.new()
	exploration_map.clear()
	rocket.reset()
	enemy_mgr.rocket_ref = rocket
	_spawn_player_record(1, "Viajante")
	session_started.emit(true, world_seed)


func host_coop(p_seed: int, port: int = DEFAULT_PORT, p_flat: bool = false, p_world_type: String = "standard") -> bool:
	stop_session()
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(port, 8)
	if err != OK:
		session_failed.emit("Falha ao abrir servidor na porta %d (erro %d)" % [port, err])
		return false

	world_seed = p_seed
	world_type = p_world_type if EnemyManager.WORLD_TYPE_DAMAGE_MULT.has(p_world_type) else "standard"
	is_host = true
	is_active = true
	multiplayer.multiplayer_peer = peer
	_connect_signals()

	day_night = DayNightCycle.new()
	chunk_mgr = ChunkManager.new(world_seed, data_loader, p_flat)
	chunk_mgr.update_ambient_sky(day_night.get_ambient_sky_light())
	drop_mgr = DropManager.new()
	enemy_mgr = EnemyManager.new()
	enemy_mgr.set_world_type(world_type)
	base_mgr = BaseManager.new()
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
	mining_state.clear()
	block_damage.clear()
	chunk_mgr = null
	drop_mgr = null
	day_night = null
	enemy_mgr = null
	base_mgr = null
	rocket.reset()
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


func get_damaged_blocks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for wt_val in block_damage.keys():
		var wt: Vector2i = wt_val
		var st: Dictionary = block_damage[wt]
		var md: float = maxf(1.0, float(st.get("max_dmg", 50.0)))
		out.append({
			"tile": wt,
			"ratio": clampf(float(st.get("dmg", 0.0)) / md, 0.0, 1.0)
		})
	return out


func get_local_mining_info() -> Dictionary:
	var blocks: Array[Dictionary] = get_damaged_blocks()
	var st: Dictionary = mining_state.get(get_local_peer_id(), {})
	if st.is_empty():
		return {"valid": false, "tile": Vector2i.ZERO, "ratio": 0.0, "blocks": blocks}
	var md: float = maxf(1.0, float(st.get("max_dmg", 50.0)))
	return {
		"valid": true,
		"tile": st.get("tile", Vector2i.ZERO),
		"ratio": clampf(float(st.get("dmg", 0.0)) / md, 0.0, 1.0),
		"blocks": blocks
	}


func request_mine_tile(wx: int, wy: int) -> void:
	if not is_active or chunk_mgr == null:
		return
	if is_host:
		_server_apply_mine(get_local_peer_id(), wx, wy)
	else:
		rpc_id(1, "_rpc_req_mine", wx, wy)


func request_place_tile(wx: int, wy: int, slot_idx: int, variant: int = -1) -> void:
	if not is_active or chunk_mgr == null:
		return
	if is_host:
		_server_apply_place(get_local_peer_id(), wx, wy, slot_idx, variant)
	else:
		rpc_id(1, "_rpc_req_place", wx, wy, slot_idx, variant)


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


func request_inv_left_click(slot_idx: int) -> void:
	if not is_active:
		return
	if is_host:
		_server_apply_inv_left_click(get_local_peer_id(), slot_idx)
	else:
		rpc_id(1, "_rpc_req_inv_left_click", slot_idx)


func request_inv_take_one(slot_idx: int) -> void:
	if not is_active:
		return
	if is_host:
		_server_apply_inv_take_one(get_local_peer_id(), slot_idx)
	else:
		rpc_id(1, "_rpc_req_inv_take_one", slot_idx)


func request_inv_trash_click() -> void:
	if not is_active:
		return
	if is_host:
		_server_apply_inv_trash_click(get_local_peer_id())
	else:
		rpc_id(1, "_rpc_req_inv_trash_click")


func request_inv_trash_slot(slot_idx: int) -> void:
	if not is_active:
		return
	if is_host:
		_server_apply_inv_trash_slot(get_local_peer_id(), slot_idx)
	else:
		rpc_id(1, "_rpc_req_inv_trash_slot", slot_idx)


func request_drop_cursor() -> void:
	if not is_active or drop_mgr == null:
		return
	if is_host:
		_server_apply_drop_cursor(get_local_peer_id())
	else:
		rpc_id(1, "_rpc_req_drop_cursor")


func request_return_cursor() -> void:
	if not is_active:
		return
	if is_host:
		_server_apply_return_cursor(get_local_peer_id())
	else:
		rpc_id(1, "_rpc_req_return_cursor")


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


func request_equip_slot(inv_slot: int) -> void:
	if not is_active:
		return
	if is_host:
		_server_apply_equip(get_local_peer_id(), inv_slot)
	else:
		rpc_id(1, "_rpc_req_equip", inv_slot)


func request_unequip(eq_slot: String) -> void:
	if not is_active:
		return
	if is_host:
		_server_apply_unequip(get_local_peer_id(), eq_slot)
	else:
		rpc_id(1, "_rpc_req_unequip", eq_slot)


func request_quick_stack() -> void:
	if not is_active or base_mgr == null:
		return
	if is_host:
		_server_apply_quick_stack(get_local_peer_id())
	else:
		rpc_id(1, "_rpc_req_quick_stack")


func request_take_chest_item() -> void:
	if not is_active or base_mgr == null:
		return
	if is_host:
		_server_apply_take_chest(get_local_peer_id())
	else:
		rpc_id(1, "_rpc_req_take_chest")


func request_npc_service(role: String, action: String) -> void:
	if not is_active or base_mgr == null:
		return
	if is_host:
		_server_apply_npc(get_local_peer_id(), role, action)
	else:
		rpc_id(1, "_rpc_req_npc", role, action)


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


func _on_structure_chests_generated(chests: Array[Dictionary]) -> void:
	if chunk_mgr == null or base_mgr == null or data_loader == null:
		return
	var chest_bid: int = data_loader.get_block_id("wood_chest")
	for c_val in chests:
		var c: Dictionary = c_val
		var b_id: String = str(c.get("body", "planet"))
		var wx: int = int(c.get("wx", 0))
		var wy: int = int(c.get("wy", 0))
		var tier: String = str(c.get("tier", "ruin"))
		var pkey: String = "%s:%d,%d" % [b_id, wx, wy]
		if chunk_mgr.populated_structure_chests.has(pkey):
			continue
		if b_id == chunk_mgr.active_body and chunk_mgr.get_block_at(wx, wy) != chest_bid:
			continue
		var ck: String = BaseManager.key_from_tile(wx, wy)
		base_mgr.chests[ck] = StructureGenerator.generate_loot(world_seed, wx, wy, tier)
		chunk_mgr.populated_structure_chests[pkey] = true


func step_simulation(dt: float) -> void:
	if not is_active or chunk_mgr == null:
		return
	if chunk_mgr.orbital_state != null:
		chunk_mgr.orbital_state.step(dt)
	if chunk_mgr.is_experimental() and chunk_mgr.orbital_state != null and day_night != null:
		var ref_pl: PlayerEntity = get_local_player()
		var ref_x: float = ref_pl.pos.x if ref_pl != null else 0.0
		if chunk_mgr.active_body == "planet":
			var lst: float = chunk_mgr.orbital_state.get_local_solar_time(ref_x, chunk_mgr.planet_topology)
			if day_night.sync_from_orbital(lst):
				chunk_mgr.update_ambient_sky(day_night.get_ambient_sky_light())
	elif day_night != null and day_night.step(dt):
		chunk_mgr.update_ambient_sky(day_night.get_ambient_sky_light())
	if chunk_mgr.is_experimental():
		chunk_mgr.step_chunk_budget(2)

	step_drops(dt)
	_step_block_damage(dt)

	if enemy_mgr != null:
		var evs: Array[String] = enemy_mgr.step(dt, chunk_mgr, players, drop_mgr, day_night, data_loader, is_host)
		_drain_enemy_damage_feedback()
		for msg in evs:
			if is_host:
				_broadcast_feedback(msg)

	if base_mgr != null:
		var bevs: Array[String] = base_mgr.step(dt, chunk_mgr, drop_mgr, data_loader, is_host)
		for msg in bevs:
			if is_host:
				_broadcast_feedback(msg)


func _drain_enemy_damage_feedback() -> void:
	if enemy_mgr == null or enemy_mgr.pending_damage_events.is_empty():
		return
	for dev in enemy_mgr.pending_damage_events:
		var amt: float = float(dev.get("amount", 0.0))
		if amt > 0.0:
			combat_feedback.emit(dev.get("pos", Vector2.ZERO) as Vector2, amt, false)
	enemy_mgr.pending_damage_events.clear()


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
		if base_mgr != null:
			rpc("_rpc_sync_base", base_mgr.to_net_dict())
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
		rpc_id(pid, "_rpc_initial_world", world_seed, chunk_mgr.serialize_deltas(), chunk_mgr.flat_world, world_type)
		rpc_id(pid, "_rpc_sync_inventory", pl.inventory.to_array())
		if drop_mgr != null:
			rpc_id(pid, "_rpc_sync_drops", drop_mgr.to_net_array())
		if day_night != null and enemy_mgr != null:
			rpc_id(pid, "_rpc_sync_world_sim", day_night.time_of_day, enemy_mgr.to_net_dict())
		if base_mgr != null:
			rpc_id(pid, "_rpc_sync_base", base_mgr.to_net_dict())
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
	var topo: WorldTopology = chunk_mgr.get_active_topology() if chunk_mgr != null else null
	var dist: float = topo.periodic_distance(p.pos, tile_center) if topo != null else p.pos.distance_to(tile_center)
	return dist <= MAX_REACH_TILES * 16.0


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
		var inv: Inventory = (players[pid] as PlayerEntity).inventory
		rpc_id(pid, "_rpc_sync_inventory", inv.to_array(), inv.cursor_item.duplicate(), inv.trash_slot.duplicate())


func _step_block_damage(dt: float) -> void:
	if block_damage.is_empty():
		return
	var to_remove: Array[Vector2i] = []
	for wt_val in block_damage.keys():
		var wt: Vector2i = wt_val
		var st: Dictionary = block_damage[wt]
		var next_age: float = float(st.get("age", 0.0)) + dt
		st["age"] = next_age
		if next_age >= BLOCK_DAMAGE_TTL:
			to_remove.append(wt)
			continue
		if chunk_mgr != null and chunk_mgr.get_block_at(wt.x, wt.y) == 0:
			to_remove.append(wt)
			continue
		if not players.is_empty():
			var tile_center: Vector2 = Vector2((float(wt.x) + 0.5) * 16.0, (float(wt.y) + 0.5) * 16.0)
			var any_near: bool = false
			for p_val in players.values():
				var pl: PlayerEntity = p_val as PlayerEntity
				if pl.pos.distance_to(tile_center) <= BLOCK_DAMAGE_CULL_DIST:
					any_near = true
					break
			if not any_near:
				to_remove.append(wt)
	for wt in to_remove:
		block_damage.erase(wt)
		for pid_val in mining_state.keys():
			if (mining_state[pid_val] as Dictionary).get("tile", Vector2i(-999999, -999999)) == wt:
				mining_state.erase(pid_val)


func _server_apply_mine(pid: int, wx: int, wy: int) -> void:
	var pl: PlayerEntity = players.get(pid, null) as PlayerEntity
	if pl == null:
		return
	# Authoritative block: manual mining is ALWAYS disabled while boarded (even in debug)
	# unless future ship-mounted mining equipment is installed.
	if pl.in_rocket and (rocket == null or not rocket.can_mine_with_ship_equipment()):
		mining_state.erase(pid)
		return
	if not _can_reach(pid, wx, wy):
		return
	var tool_power: int = pl.get_selected_tool_power(data_loader)
	var axe_power: int = pl.get_selected_axe_power(data_loader)
	var tile_center: Vector2 = Vector2((float(wx) + 0.5) * 16.0, (float(wy) + 0.5) * 16.0)

	var cur_block: int = chunk_mgr.get_block_at(wx, wy)
	if cur_block != 0:
		var bdef: Dictionary = data_loader.get_block(cur_block)
		if bool(bdef.get("unbreakable", false)):
			mining_state.erase(pid)
			return
		var bcode: String = str(bdef.get("code", ""))
		var hardness: int = maxi(1, int(bdef.get("hardness", 1)))
		var is_tree: bool = (bcode == "wood" or bcode == "leaves")
		var eff_power: int = maxi(axe_power + 1, tool_power) if is_tree else tool_power
		if (not debug_mode) and (not is_tree) and hardness > tool_power:
			mining_state.erase(pid)
			_emit_feedback_to(pid, "Picareta insuficiente (Poder %d)" % hardness)
			return

		var target_tile: Vector2i = Vector2i(wx, wy)
		if not debug_mode:
			var prev_st: Dictionary = block_damage.get(target_tile, {})
			var cur_dmg: float = float(prev_st.get("dmg", 0.0))
			var max_dmg: float = float(hardness) * 100.0
			cur_dmg += float(maxi(1, eff_power)) * 20.0
			if cur_dmg < max_dmg:
				block_damage[target_tile] = {"dmg": cur_dmg, "max_dmg": max_dmg, "age": 0.0}
				mining_state[pid] = {"tile": target_tile, "dmg": cur_dmg, "max_dmg": max_dmg}
				return
		block_damage.erase(target_tile)
		mining_state.erase(pid)

		var drop_code: Variant = bdef.get("drop_item", null)
		if base_mgr != null:
			base_mgr.on_block_mined(wx, wy, bcode, drop_mgr)
		chunk_mgr.set_block_at(wx, wy, 0, true)
		if exploration_map != null:
			exploration_map.refresh_chunk(chunk_mgr.canonical_chunk(ChunkManager.world_to_chunk(wx, wy)), chunk_mgr)
		block_changed.emit(wx, wy, 0, false)
		if drop_code != null and not str(drop_code).is_empty() and drop_mgr != null:
			drop_mgr.spawn_drop(str(drop_code), 1, tile_center, Vector2(randf_range(-38.0, 38.0), -110.0), 0.10)
		if _has_active_peer():
			rpc("_rpc_apply_tile_change", wx, wy, 0, false)
		if bcode == "wood":
			_break_tree_above(wx, wy)
		return

	mining_state.erase(pid)
	var cur_wall: int = chunk_mgr.get_wall_at(wx, wy)
	if cur_wall != 0:
		if (not debug_mode) and pl.get_selected_wall_power(data_loader) <= 0:
			return
		var wdef: Dictionary = data_loader.get_block(cur_wall)
		var drop_wall: Variant = wdef.get("drop_item", null)
		chunk_mgr.set_wall_at(wx, wy, 0, true)
		block_changed.emit(wx, wy, 0, true)
		if drop_wall != null and not str(drop_wall).is_empty() and drop_mgr != null:
			drop_mgr.spawn_drop(str(drop_wall), 1, tile_center, Vector2(randf_range(-32.0, 32.0), -95.0), 0.10)
		if _has_active_peer():
			rpc("_rpc_apply_tile_change", wx, wy, 0, true)


func _break_tree_above(wx: int, wy: int) -> void:
	var wood_id: int = data_loader.get_block_id("wood")
	var leaves_id: int = data_loader.get_block_id("leaves")
	var top_y: int = wy
	var cur_y: int = wy - 1
	var steps: int = 0
	while steps < 24 and chunk_mgr.get_block_at(wx, cur_y) == wood_id:
		chunk_mgr.set_block_at(wx, cur_y, 0, true)
		block_changed.emit(wx, cur_y, 0, false)
		if drop_mgr != null:
			drop_mgr.spawn_drop("wood_planks", 1, Vector2((float(wx) + 0.5) * 16.0, (float(cur_y) + 0.5) * 16.0), Vector2(randf_range(-28.0, 28.0), -85.0), 0.10)
		if _has_active_peer():
			rpc("_rpc_apply_tile_change", wx, cur_y, 0, false)
		top_y = cur_y
		cur_y -= 1
		steps += 1

	for ly in range(top_y - 3, wy):
		for lx in range(wx - 2, wx + 3):
			if chunk_mgr.get_block_at(lx, ly) == leaves_id:
				chunk_mgr.set_block_at(lx, ly, 0, true)
				block_changed.emit(lx, ly, 0, false)
				if _has_active_peer():
					rpc("_rpc_apply_tile_change", lx, ly, 0, false)


func _has_place_support(wx: int, wy: int, is_wall: bool) -> bool:
	if not is_wall and chunk_mgr.get_wall_at(wx, wy) != 0:
		return true
	if is_wall and chunk_mgr.get_block_at(wx, wy) != 0:
		return true
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nx: int = wx + (d as Vector2i).x
		var ny: int = wy + (d as Vector2i).y
		if chunk_mgr.get_block_at(nx, ny) != 0:
			return true
		if is_wall and chunk_mgr.get_wall_at(nx, ny) != 0:
			return true
	return false


func _server_apply_place(pid: int, wx: int, wy: int, slot_idx: int, variant: int = -1) -> void:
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
	if not _has_place_support(wx, wy, is_wall):
		return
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
				var p_rect: Rect2 = Rect2(other.pos.x - PlayerEntity.HALF_W + 1.0, other.pos.y - PlayerEntity.HALF_H + 1.0, PlayerEntity.WIDTH - 2.0, PlayerEntity.HEIGHT - 2.0)
				if p_rect.intersects(tile_rect):
					return
		if not pl.inventory.consume_from_slot(slot_idx, 1):
			return
		var eff_var: int = (variant & 3) if variant >= 0 else pl.place_variant
		chunk_mgr.set_block_at(wx, wy, bid, true, eff_var)
		if base_mgr != null:
			base_mgr.on_block_placed(wx, wy, str(block_code))
		block_changed.emit(wx, wy, bid, false)
		_sync_peer_inventory(pid)
		if _has_active_peer():
			rpc("_rpc_apply_tile_change", wx, wy, bid, false, eff_var)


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


func _server_apply_inv_left_click(pid: int, slot_idx: int) -> void:
	var pl: PlayerEntity = players.get(pid, null) as PlayerEntity
	if pl == null:
		return
	pl.inventory.cursor_left_click_slot(slot_idx, data_loader)
	_sync_peer_inventory(pid)


func _server_apply_inv_take_one(pid: int, slot_idx: int) -> void:
	var pl: PlayerEntity = players.get(pid, null) as PlayerEntity
	if pl == null:
		return
	if pl.inventory.take_one_to_cursor(slot_idx, data_loader):
		_sync_peer_inventory(pid)


func _server_apply_inv_trash_click(pid: int) -> void:
	var pl: PlayerEntity = players.get(pid, null) as PlayerEntity
	if pl == null:
		return
	pl.inventory.click_trash_slot()
	_sync_peer_inventory(pid)


func _server_apply_inv_trash_slot(pid: int, slot_idx: int) -> void:
	var pl: PlayerEntity = players.get(pid, null) as PlayerEntity
	if pl == null:
		return
	if pl.inventory.has_cursor_item():
		pl.inventory.move_to_trash_from_cursor()
	else:
		pl.inventory.trash_slot_item(slot_idx)
	_sync_peer_inventory(pid)


func _server_apply_drop_cursor(pid: int) -> void:
	var pl: PlayerEntity = players.get(pid, null) as PlayerEntity
	if pl == null or drop_mgr == null:
		return
	var popped: Dictionary = pl.inventory.pop_cursor_item()
	var item_id: String = str(popped.get("id", ""))
	var cnt: int = int(popped.get("count", 0))
	if item_id.is_empty() or cnt <= 0:
		return
	var spawn_pos: Vector2 = pl.pos + Vector2(float(pl.facing) * 18.0, -4.0)
	var throw_vel: Vector2 = Vector2(float(pl.facing) * 85.0, -70.0)
	drop_mgr.spawn_drop(item_id, cnt, spawn_pos, throw_vel, 0.75)
	_sync_peer_inventory(pid)


func _server_apply_return_cursor(pid: int) -> void:
	var pl: PlayerEntity = players.get(pid, null) as PlayerEntity
	if pl == null:
		return
	if not pl.inventory.has_cursor_item():
		return
	var rem: Dictionary = pl.inventory.return_cursor_to_inventory(data_loader)
	var rid: String = str(rem.get("id", ""))
	var rcnt: int = int(rem.get("count", 0))
	if not rid.is_empty() and rcnt > 0 and drop_mgr != null:
		var spawn_pos: Vector2 = pl.pos + Vector2(float(pl.facing) * 18.0, -4.0)
		var throw_vel: Vector2 = Vector2(float(pl.facing) * 85.0, -70.0)
		drop_mgr.spawn_drop(rid, rcnt, spawn_pos, throw_vel, 0.75)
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

	var use_dur: float = float(item_def.get("use_duration", 0.36))
	if kind == "consumable":
		if item_def.has("fuel_amount"):
			if not chunk_mgr.is_experimental() or rocket == null or not rocket.active:
				_emit_feedback_to(pid, "Embarque ou aproxime-se do foguete para abastecer.")
				return
			var topo_f: WorldTopology = chunk_mgr.get_active_topology()
			var near_ok: bool = pl.in_rocket or (rocket.body == chunk_mgr.active_body and ((topo_f.periodic_distance(pl.pos, rocket.pos) <= 128.0) if topo_f != null else (pl.pos.distance_to(rocket.pos) <= 128.0)))
			if not near_ok:
				_emit_feedback_to(pid, "Aproxime-se do foguete para abastecer.")
				return
			if debug_mode:
				rocket.fuel = rocket.max_fuel
				_emit_feedback_to(pid, "Combustível ilimitado (DEBUG)")
				return
			var added: float = rocket.refuel(float(item_def["fuel_amount"]))
			if added <= 0.0:
				_emit_feedback_to(pid, "Tanque cheio! Item não consumido.")
				return
			pl.inventory.consume_from_slot(pl.selected_slot, 1)
			pl.trigger_attack_anim(use_dur, sid)
			_emit_feedback_to(pid, "Foguete abastecido (+%d%%)" % int(roundf(added / rocket.max_fuel * 100.0)))
			_sync_peer_inventory(pid)
			return
		if pl.potion_cooldown > 0.0:
			_emit_feedback_to(pid, "Poção em recarga (%.1fs)" % pl.potion_cooldown)
			return
		if item_def.has("heal"):
			if pl.hp >= pl.max_hp:
				return
			pl.inventory.consume_from_slot(pl.selected_slot, 1)
			var healed_amt: float = minf(pl.max_hp, pl.hp + float(item_def["heal"])) - pl.hp
			pl.hp += healed_amt
			pl.potion_cooldown = PlayerEntity.POTION_COOLDOWN
			pl.trigger_attack_anim(use_dur, sid)
			if healed_amt > 0.0:
				combat_feedback.emit(pl.pos + Vector2(0.0, -24.0), healed_amt, true)
			_emit_feedback_to(pid, "+%d HP" % int(item_def["heal"]))
			_sync_peer_inventory(pid)
		elif item_def.has("restore_energy"):
			if pl.energy >= pl.max_energy:
				return
			pl.inventory.consume_from_slot(pl.selected_slot, 1)
			pl.energy = minf(pl.max_energy, pl.energy + float(item_def["restore_energy"]))
			pl.potion_cooldown = 1.2
			pl.trigger_attack_anim(use_dur, sid)
			_emit_feedback_to(pid, "+%d Energia" % int(item_def["restore_energy"]))
			_sync_peer_inventory(pid)
		return

	if kind == "summon":
		var summon_id: String = str(item_def.get("summon_boss", ""))
		if not summon_id.is_empty():
			var b: EnemyEntity = enemy_mgr.spawn_boss(summon_id, pl.pos, players.size(), data_loader)
			if b != null:
				pl.inventory.consume_from_slot(pl.selected_slot, 1)
				pl.trigger_attack_anim(use_dur, sid)
				_sync_peer_inventory(pid)
				_broadcast_feedback("%s despertou!" % b.name)
			else:
				_emit_feedback_to(pid, "Já existe um chefe ativo!")
		return

	if kind == "core":
		var pts: int = int(item_def.get("core_points", 1))
		if pl.inventory.consume_from_slot(pl.selected_slot, 1):
			pl.core_points += pts
			pl.trigger_attack_anim(use_dur, sid)
			_sync_peer_inventory(pid)
			_emit_feedback_to(pid, "+%d Pontos de Núcleo (abra Tab)" % pts)
		return

	if kind == "respec":
		if pl.inventory.consume_from_slot(pl.selected_slot, 1):
			var pts_back: int = pl.respec_attributes(data_loader)
			pl.trigger_attack_anim(use_dur, sid)
			_sync_peer_inventory(pid)
			_emit_feedback_to(pid, "Lágrima do Núcleo: atributos resetados (+%d Pontos de Núcleo)" % pts_back)
		return

	if kind != "weapon":
		return

	if pl.attack_cooldown > 0.0:
		return

	var req_chk: Dictionary = pl.meets_item_requirements(item_def)
	if not bool(req_chk["ok"]):
		_emit_feedback_to(pid, "Requisito não atendido: %s" % str(req_chk["missing"]))
		return

	var e_cost: float = float(item_def.get("energy_cost", 0.0))
	if e_cost > 0.0:
		if pl.energy < e_cost:
			_emit_feedback_to(pid, "Energia insuficiente")
			return
		pl.energy -= e_cost

	pl.attack_cooldown = float(item_def.get("attack_cooldown", 0.35))
	pl.trigger_attack_anim(float(item_def.get("use_duration", PlayerEntity.ATTACK_ANIM_DURATION)), sid)

	if item_def.has("heal"):
		var hres: Dictionary = CombatSystem.calc_weapon_hit(item_def, pl, false, false)
		var heal_amt: float = float(hres["heal"])
		var cast_pos: Vector2 = pl.pos + (aim_world - pl.pos).limit_length(160.0)
		var gy_s: float = enemy_mgr._find_ground_y(cast_pos.x, cast_pos.y, chunk_mgr) - 4.0
		var sanctuary_pos: Vector2 = Vector2(cast_pos.x, gy_s)
		for other_val in players.values():
			var other: PlayerEntity = other_val as PlayerEntity
			if other.pos.distance_to(sanctuary_pos) <= 96.0:
				other.hp = minf(other.max_hp, other.hp + heal_amt)
		enemy_mgr.spawn_zone("sanctuary", sanctuary_pos, 84.0, maxf(6.0, heal_amt * 0.35), 6.0, pid)
		_broadcast_feedback("Santuário de Cura (+%d HP)" % int(heal_amt))
		return

	var arch: String = str(item_def.get("archetype_hint", ""))
	if arch == "summoner":
		var res_s: Dictionary = CombatSystem.calc_weapon_hit(item_def, pl, false, false)
		enemy_mgr.spawn_summon_wisp(pid, pl.pos, float(res_s["damage"]))
		_emit_feedback_to(pid, "Espírito Neo invocado!")
		return

	if arch == "bardo":
		var res_b: Dictionary = CombatSystem.calc_weapon_hit(item_def, pl, false)
		for other_val in players.values():
			var other: PlayerEntity = other_val as PlayerEntity
			if other.pos.distance_to(pl.pos) <= 180.0:
				other.bard_buff_timer = 8.0
		enemy_mgr.spawn_zone("bard_wave", pl.pos, 150.0, 0.0, 0.65, pid)
		for ek in enemy_mgr.enemies.keys():
			var en: EnemyEntity = enemy_mgr.enemies[ek] as EnemyEntity
			if en.hp > 0.0 and en.pos.distance_to(pl.pos) <= 150.0:
				var kb_b: Vector2 = (en.pos - pl.pos).normalized() * 110.0
				en.apply_hit(float(res_b["damage"]), float(res_b["stagger"]), kb_b)
		return

	if arch == "engenheiro":
		var res_e: Dictionary = CombatSystem.calc_weapon_hit(item_def, pl, false, false)
		var offset: Vector2 = (aim_world - pl.pos).limit_length(120.0)
		enemy_mgr.spawn_engineer_turret(pid, pl.pos + offset, float(res_e["damage"]), chunk_mgr)
		_emit_feedback_to(pid, "Torre de Arco implantada!")
		return

	var pkind_cfg: String = str(item_def.get("projectile_kind", ""))
	if not pkind_cfg.is_empty() or arch == "alquimista" or arch == "atirador" or arch == "mago":
		var res: Dictionary = CombatSystem.calc_weapon_hit(item_def, pl, false)
		if bool(res.get("stealth_strike", false)):
			pl.stealth_timer = 0.0
		var pkind: String = pkind_cfg
		if pkind.is_empty():
			pkind = "acid_flask" if arch == "alquimista" else ("arrow" if arch == "atirador" else "spark_bolt")
		var dir: Vector2 = (aim_world - pl.pos).normalized()
		pl.facing = 1 if dir.x >= 0.0 else -1
		var spawn_off: float = 14.0 if pkind == "acid_flask" else 16.0
		enemy_mgr.spawn_player_projectile(pid, pkind, pl.pos + dir * spawn_off, dir, float(res["damage"]), float(res["stagger"]))
		return

	var hits: Array[Dictionary] = enemy_mgr.player_melee_attack(pl, item_def, aim_world)
	_drain_enemy_damage_feedback()
	for h in hits:
		if bool(h.get("stealth_strike", false)):
			_emit_feedback_to(pid, "Golpe Furtivo! (%d)" % int(h["damage"]))
		if bool(h.get("bleed_procced", false)):
			_broadcast_feedback("HEMORRAGIA! (%d de dano)" % int(h["bleed_damage"]))
		if bool(h["staggered"]):
			_broadcast_feedback("Postura quebrada! (+80% dano crítico)")
		elif bool(h["phase2"]):
			_broadcast_feedback("%s entrou em FASE 2!" % (h["enemy"] as EnemyEntity).name)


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
		var bkind: String = arg if not arg.is_empty() else "boss_ironroot_warden"
		var b: EnemyEntity = enemy_mgr.spawn_boss(bkind, pl.pos, players.size(), data_loader)
		if b != null:
			_broadcast_feedback("Debug: %s spawnado!" % b.name)
		else:
			_emit_feedback_to(pid, "Já existe um chefe ativo!")
	elif action == "clear_enemies":
		enemy_mgr.clear()
		_broadcast_feedback("Debug: inimigos removidos")
	elif action == "toggle_time":
		if chunk_mgr.is_experimental() and chunk_mgr.orbital_state != null and day_night != null:
			chunk_mgr.orbital_state.advance_half_orbit()
			var tpl: PlayerEntity = players.get(pid, null) as PlayerEntity
			var tx_ref: float = tpl.pos.x if tpl != null else 0.0
			day_night.sync_from_orbital(chunk_mgr.orbital_state.get_local_solar_time(tx_ref, chunk_mgr.planet_topology))
			chunk_mgr.update_ambient_sky(day_night.get_ambient_sky_light())
			_broadcast_feedback("Debug: " + day_night.get_clock_string())
		elif day_night != null:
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
	elif action == "give_base_kit":
		pl.inventory.add_item("wood_chest", 2, data_loader)
		pl.inventory.add_item("neo_relay", 1, data_loader)
		pl.inventory.add_item("wood_wall", 40, data_loader)
		pl.inventory.add_item("wood_planks", 40, data_loader)
		pl.inventory.add_item("iron_helm", 1, data_loader)
		pl.inventory.add_item("iron_chestplate", 1, data_loader)
		pl.inventory.add_item("iron_greaves", 1, data_loader)
		pl.inventory.add_item("neo_hood", 1, data_loader)
		pl.inventory.add_item("swift_anklet", 1, data_loader)
		pl.inventory.add_item("iron_ring", 1, data_loader)
		_sync_peer_inventory(pid)
		_emit_feedback_to(pid, "Debug: Kit Base Viva + Armaduras adicionado")
	elif action == "give_classes_kit":
		for cid in ["wood_sword", "hunter_bow", "wood_staff", "flint_dagger", "wood_chime", "stone_tablet", "wood_lyre", "wood_turret_kit", "clay_flask", "voltaic_seal", "abyssal_seal"]:
			pl.inventory.add_item(cid, 1, data_loader)
		_sync_peer_inventory(pid)
		_emit_feedback_to(pid, "Debug: Kit 9 Classes (Armas Iniciais) + Selos adicionado")
	elif action == "give_endgame_kit":
		pl.inventory.add_item("wood_platform", 20, data_loader)
		pl.inventory.add_item("wood_ladder", 12, data_loader)
		pl.inventory.add_item("core_tear", 2, data_loader)
		pl.inventory.add_item("sovereign_seal", 1, data_loader)
		_sync_peer_inventory(pid)
		_emit_feedback_to(pid, "Debug: Kit Marco 3 adicionado")
	elif action == "toggle_rocket" and chunk_mgr.is_experimental():
		var msg_r: String = rocket.summon_or_toggle(pl, chunk_mgr, debug_mode, data_loader)
		if not msg_r.is_empty():
			_emit_feedback_to(pid, msg_r)
			_sync_peer_inventory(pid)
	elif action == "tp_seam" and chunk_mgr.is_experimental():
		pl.pos = Vector2(0.0, float((chunk_mgr.world_gen.get_surface_y(0) - 4) * 16))
		pl.vel = Vector2.ZERO
		pl.fall_peak_y = pl.pos.y
		chunk_mgr.ensure_chunks_around(pl.pos, 2)
		_emit_feedback_to(pid, "Debug: Teleportado para emenda X=0")
	elif action == "tp_next_biome" and chunk_mgr.is_experimental() and chunk_mgr.active_body == "planet":
		var cur_tx: int = floori(pl.pos.x / 16.0)
		var cur_ctx: Dictionary = chunk_mgr.get_biome_context_at(cur_tx, chunk_mgr.world_gen.get_surface_y(cur_tx))
		var cur_fam: String = str(cur_ctx.get("family", "forest"))
		var target_wx: int = cur_tx + 128
		for step_i in range(1, 160):
			var cand_x: int = cur_tx + step_i * 24
			var c_ctx: Dictionary = chunk_mgr.get_biome_context_at(cand_x, chunk_mgr.world_gen.get_surface_y(cand_x))
			if str(c_ctx.get("family", cur_fam)) != cur_fam:
				target_wx = cand_x + 12
				break
		var cwx: int = chunk_mgr.canonical_tile_x(target_wx)
		var sy: int = chunk_mgr.world_gen.get_surface_y(cwx)
		pl.pos = Vector2((float(cwx) + 0.5) * 16.0, float(sy - 4) * 16.0)
		pl.vel = Vector2.ZERO
		pl.fall_peak_y = pl.pos.y
		chunk_mgr.ensure_chunks_around(pl.pos, 2)
		_emit_feedback_to(pid, "Debug: Bioma -> %s" % chunk_mgr.world_gen.get_biome_name_at(cwx, sy))
	elif action == "tp_layer" and chunk_mgr.is_experimental():
		if arg == "moon":
			chunk_mgr.switch_active_body("moon")
			var mx: int = 128
			var msy: int = chunk_mgr.world_gen.get_surface_y(mx)
			pl.pos = Vector2((float(mx) + 0.5) * 16.0, float(msy - 4) * 16.0)
			rocket.body = "moon"
			rocket.pos = pl.pos + Vector2(28.0, 0.0)
			rocket.boarded = false
			rocket.active = true
			_emit_feedback_to(pid, "Debug: Superfície da Lua (0.16g)")
		else:
			if chunk_mgr.active_body != "planet":
				chunk_mgr.switch_active_body("planet")
			var tx_l: int = chunk_mgr.canonical_tile_x(floori(pl.pos.x / 16.0))
			var sy_l: int = chunk_mgr.world_gen.get_surface_y(tx_l)
			var topo_l: WorldTopology = chunk_mgr.planet_topology
			if arg == "sky":
				pl.pos = Vector2(pl.pos.x, float(topo_l.sky_top_y + 44) * 16.0)
				_emit_feedback_to(pid, "Debug: Céu (gravidade reduzida)")
			elif arg == "hell":
				pl.pos = Vector2(pl.pos.x, float(topo_l.bottom_y - 36) * 16.0)
				_emit_feedback_to(pid, "Debug: Submundo (1.25g)")
			else:
				pl.pos = Vector2(pl.pos.x, float(sy_l - 4) * 16.0)
				_emit_feedback_to(pid, "Debug: Superfície")
		pl.vel = Vector2.ZERO
		pl.fall_peak_y = pl.pos.y
		chunk_mgr.ensure_chunks_around(pl.pos, 2)


func _server_apply_equip(pid: int, inv_slot: int) -> void:
	var pl: PlayerEntity = players.get(pid, null) as PlayerEntity
	if pl == null:
		return
	var s: Dictionary = pl.inventory.get_slot(inv_slot)
	var item_id: String = str(s.get("id", ""))
	if item_id.is_empty():
		return
	var it: Dictionary = data_loader.get_item(item_id)
	var chk: Dictionary = pl.meets_item_requirements(it)
	if not bool(chk["ok"]):
		_emit_feedback_to(pid, "Requisito não atendido: %s" % str(chk["missing"]))
		return
	if pl.equip_from_slot(inv_slot, data_loader):
		_sync_peer_inventory(pid)
		if str(it.get("kind", "")) == "armor":
			_emit_feedback_to(pid, "Equipado! Defesa: %d" % int(pl.total_defense))
		else:
			_emit_feedback_to(pid, "%s equipado!" % str(it.get("name", item_id)))


func _server_apply_unequip(pid: int, eq_slot: String) -> void:
	var pl: PlayerEntity = players.get(pid, null) as PlayerEntity
	if pl == null:
		return
	if pl.unequip_slot(eq_slot, data_loader):
		_sync_peer_inventory(pid)
		_emit_feedback_to(pid, "Desequipado (%s)" % eq_slot)


func _server_apply_quick_stack(pid: int) -> void:
	var pl: PlayerEntity = players.get(pid, null) as PlayerEntity
	if pl == null or base_mgr == null:
		return
	var moved: int = base_mgr.quick_stack_player(pl, data_loader)
	_sync_peer_inventory(pid)
	_emit_feedback_to(pid, "Quick Stack: %d itens guardados" % moved if moved > 0 else "Nenhum item da mochila movido")


func _server_apply_take_chest(pid: int) -> void:
	var pl: PlayerEntity = players.get(pid, null) as PlayerEntity
	if pl == null or base_mgr == null:
		return
	var ck: String = base_mgr.get_nearby_chest_key(pl.pos)
	if ck.is_empty():
		return
	var res: String = base_mgr.take_first_from_chest(ck, pl, data_loader)
	if not res.is_empty():
		_sync_peer_inventory(pid)
		_emit_feedback_to(pid, "Retirado: %s" % res)


func _server_apply_npc(pid: int, role: String, action: String) -> void:
	var pl: PlayerEntity = players.get(pid, null) as PlayerEntity
	if pl == null or base_mgr == null:
		return
	var msg: String = base_mgr.interact_npc(role, action, pl, data_loader)
	if not msg.is_empty():
		_sync_peer_inventory(pid)
		_emit_feedback_to(pid, msg)


@rpc("any_peer", "reliable")
func _rpc_req_equip(inv_slot: int) -> void:
	if is_host:
		_server_apply_equip(multiplayer.get_remote_sender_id(), inv_slot)


@rpc("any_peer", "reliable")
func _rpc_req_unequip(eq_slot: String) -> void:
	if is_host:
		_server_apply_unequip(multiplayer.get_remote_sender_id(), eq_slot)


@rpc("any_peer", "reliable")
func _rpc_req_quick_stack() -> void:
	if is_host:
		_server_apply_quick_stack(multiplayer.get_remote_sender_id())


@rpc("any_peer", "reliable")
func _rpc_req_take_chest() -> void:
	if is_host:
		_server_apply_take_chest(multiplayer.get_remote_sender_id())


@rpc("any_peer", "reliable")
func _rpc_req_npc(role: String, action: String) -> void:
	if is_host:
		_server_apply_npc(multiplayer.get_remote_sender_id(), role, action)


@rpc("any_peer", "reliable")
func _rpc_req_debug(action: String, arg: String) -> void:
	if is_host:
		_server_apply_debug(multiplayer.get_remote_sender_id(), action, arg)


@rpc("any_peer", "reliable")
func _rpc_req_mine(wx: int, wy: int) -> void:
	if is_host:
		_server_apply_mine(multiplayer.get_remote_sender_id(), wx, wy)


@rpc("any_peer", "reliable")
func _rpc_req_place(wx: int, wy: int, slot_idx: int, variant: int = -1) -> void:
	if is_host:
		_server_apply_place(multiplayer.get_remote_sender_id(), wx, wy, slot_idx, variant)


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
func _rpc_req_inv_left_click(slot_idx: int) -> void:
	if is_host:
		_server_apply_inv_left_click(multiplayer.get_remote_sender_id(), slot_idx)


@rpc("any_peer", "reliable")
func _rpc_req_inv_take_one(slot_idx: int) -> void:
	if is_host:
		_server_apply_inv_take_one(multiplayer.get_remote_sender_id(), slot_idx)


@rpc("any_peer", "reliable")
func _rpc_req_inv_trash_click() -> void:
	if is_host:
		_server_apply_inv_trash_click(multiplayer.get_remote_sender_id())


@rpc("any_peer", "reliable")
func _rpc_req_inv_trash_slot(slot_idx: int) -> void:
	if is_host:
		_server_apply_inv_trash_slot(multiplayer.get_remote_sender_id(), slot_idx)


@rpc("any_peer", "reliable")
func _rpc_req_drop_cursor() -> void:
	if is_host:
		_server_apply_drop_cursor(multiplayer.get_remote_sender_id())


@rpc("any_peer", "reliable")
func _rpc_req_return_cursor() -> void:
	if is_host:
		_server_apply_return_cursor(multiplayer.get_remote_sender_id())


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
func _rpc_initial_world(p_seed: int, deltas: Dictionary, p_flat: bool = false, p_world_type: String = "standard") -> void:
	world_seed = p_seed
	world_type = p_world_type if EnemyManager.WORLD_TYPE_DAMAGE_MULT.has(p_world_type) else "standard"
	day_night = DayNightCycle.new()
	chunk_mgr = ChunkManager.new(world_seed, data_loader, p_flat)
	chunk_mgr.apply_deltas(deltas)
	drop_mgr = DropManager.new()
	enemy_mgr = EnemyManager.new()
	enemy_mgr.set_world_type(world_type)
	base_mgr = BaseManager.new()
	_spawn_player_record(get_local_peer_id(), "Aliado")
	session_started.emit(false, world_seed)


@rpc("authority", "reliable")
func _rpc_apply_tile_change(wx: int, wy: int, block_id: int, is_wall: bool, variant: int = -1) -> void:
	if is_host or chunk_mgr == null:
		return
	if is_wall:
		chunk_mgr.set_wall_at(wx, wy, block_id, true)
	else:
		chunk_mgr.set_block_at(wx, wy, block_id, true, variant)
	block_changed.emit(wx, wy, block_id, is_wall)


@rpc("authority", "reliable")
func _rpc_sync_inventory(inv_array: Array, p_cursor: Dictionary = {}, p_trash: Dictionary = {}) -> void:
	if is_host:
		return
	var lp: PlayerEntity = get_local_player()
	if lp != null:
		lp.inventory.from_array(inv_array)
		lp.inventory.cursor_item = {"id": str(p_cursor.get("id", "")), "count": int(p_cursor.get("count", 0))}
		lp.inventory.trash_slot = {"id": str(p_trash.get("id", "")), "count": int(p_trash.get("count", 0))}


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
				lp.bard_buff_timer = maxf(lp.bard_buff_timer, float(d.get("bard", 0.0)))
				lp.stealth_timer = maxf(lp.stealth_timer, float(d.get("stealth", 0.0)))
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


@rpc("authority", "unreliable_ordered")
func _rpc_sync_base(base_dict: Dictionary) -> void:
	if is_host or base_mgr == null:
		return
	base_mgr.apply_net_dict(base_dict)
