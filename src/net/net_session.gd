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
const MAX_REACH_TILES: float = 8.5

var is_active: bool = false
var is_host: bool = true
var world_seed: int = 2026

var chunk_mgr: ChunkManager
var drop_mgr: DropManager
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
	chunk_mgr = ChunkManager.new(world_seed, data_loader)
	drop_mgr = DropManager.new()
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

	chunk_mgr = ChunkManager.new(world_seed, data_loader)
	drop_mgr = DropManager.new()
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
	is_active = false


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


func step_drops(dt: float) -> void:
	if not is_active or chunk_mgr == null or drop_mgr == null:
		return
	var pickups: Array[Dictionary] = drop_mgr.step(dt, chunk_mgr, players, data_loader, is_host)
	if is_host and not pickups.is_empty():
		var notified: Dictionary = {}
		for ev in pickups:
			var pid: int = int(ev.get("peer_id", 1))
			if pid != 1 and not notified.has(pid) and players.has(pid) and multiplayer.multiplayer_peer != null:
				notified[pid] = true
				rpc_id(pid, "_rpc_sync_inventory", (players[pid] as PlayerEntity).inventory.to_array())


func send_local_player_snapshot() -> void:
	if not is_active or multiplayer.multiplayer_peer == null:
		return
	var local_p: PlayerEntity = get_local_player()
	if local_p == null:
		return
	if is_host:
		var all_states: Array = []
		for pid in players.keys():
			all_states.append((players[pid] as PlayerEntity).to_net_dict())
		rpc("_rpc_sync_players", all_states)
		if drop_mgr != null:
			rpc("_rpc_sync_drops", drop_mgr.to_net_array())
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
		# Avoid trapping any player inside newly placed solid block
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
	var spawn_pos: Vector2 = pl.pos + Vector2(float(pl.facing) * 14.0, -4.0)
	var throw_vel: Vector2 = Vector2(float(pl.facing) * 85.0, -70.0)
	drop_mgr.spawn_drop(item_id, drop_amt, spawn_pos, throw_vel, 0.65)
	_sync_peer_inventory(pid)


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


@rpc("authority", "reliable")
func _rpc_initial_world(p_seed: int, deltas: Dictionary) -> void:
	world_seed = p_seed
	chunk_mgr = ChunkManager.new(world_seed, data_loader)
	chunk_mgr.apply_deltas(deltas)
	drop_mgr = DropManager.new()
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
			continue
		if not players.has(pid):
			_spawn_player_record(pid, str(d.get("name", "Aliado")))
		(players[pid] as PlayerEntity).apply_net_dict(d)


@rpc("authority", "unreliable_ordered")
func _rpc_sync_drops(drops_arr: Array) -> void:
	if is_host or drop_mgr == null:
		return
	drop_mgr.apply_net_snapshot(drops_arr)
