class_name BaseManager
extends RefCounted

## Living Base (automated settlement): valid housing detection, 2 resident NPCs, smart chests & floating Neo-Drones.

const TILE_SIZE: float = 16.0
const CHEST_SLOTS: int = 18
const DRONE_SCAN_RADIUS: float = 288.0
const DRONE_SPEED: float = 150.0
const CHEST_RANGE: float = 128.0
const NPC_RANGE: float = 96.0

var chests: Dictionary = {} # "wx,wy" -> Array[Dictionary]
var relays: Dictionary = {} # "wx,wy" -> Vector2
var drones: Array[Dictionary] = []
var valid_houses: Array[Dictionary] = []
var npcs: Array[Dictionary] = []

var _next_drone_id: int = 1
var _house_scan_timer: float = 0.0


func clear() -> void:
	chests.clear()
	relays.clear()
	drones.clear()
	valid_houses.clear()
	npcs.clear()
	_next_drone_id = 1
	_house_scan_timer = 0.0


static func key_from_tile(wx: int, wy: int) -> String:
	return "%d,%d" % [wx, wy]


static func tile_from_key(k: String) -> Vector2i:
	var parts: PackedStringArray = k.split(",")
	if parts.size() != 2:
		return Vector2i.ZERO
	return Vector2i(int(parts[0]), int(parts[1]))


func on_block_placed(wx: int, wy: int, block_code: String) -> void:
	var k: String = key_from_tile(wx, wy)
	if block_code == "wood_chest":
		if not chests.has(k):
			var slots: Array = []
			for _i in range(CHEST_SLOTS):
				slots.append({"id": "", "count": 0})
			chests[k] = slots
	elif block_code == "neo_relay":
		var pos: Vector2 = Vector2((float(wx) + 0.5) * TILE_SIZE, (float(wy) + 0.5) * TILE_SIZE)
		relays[k] = pos
		var has_drone: bool = false
		for d_val in drones:
			if str((d_val as Dictionary).get("relay_key", "")) == k:
				has_drone = true
				break
		if not has_drone:
			drones.append({
				"id": _next_drone_id,
				"relay_key": k,
				"x": pos.x,
				"y": pos.y - 16.0,
				"home_x": pos.x,
				"home_y": pos.y - 16.0,
				"state": "idle",
				"carry_item": "",
				"carry_count": 0,
				"target_drop_id": -1,
				"target_chest_key": "",
				"age": 0.0
			})
			_next_drone_id += 1
	_house_scan_timer = 0.0


func on_block_mined(wx: int, wy: int, block_code: String, drop_mgr: DropManager) -> void:
	var k: String = key_from_tile(wx, wy)
	var center: Vector2 = Vector2((float(wx) + 0.5) * TILE_SIZE, (float(wy) + 0.5) * TILE_SIZE)
	if block_code == "wood_chest" and chests.has(k):
		if drop_mgr != null:
			var slots: Array = chests[k]
			for s_val in slots:
				var s: Dictionary = s_val
				var sid: String = str(s.get("id", ""))
				var cnt: int = int(s.get("count", 0))
				if not sid.is_empty() and cnt > 0:
					drop_mgr.spawn_drop(sid, cnt, center, Vector2(randf_range(-40.0, 40.0), -110.0), 0.1)
		chests.erase(k)
	elif block_code == "neo_relay" and relays.has(k):
		relays.erase(k)
		var kept: Array[Dictionary] = []
		for d_val in drones:
			var d: Dictionary = d_val
			if str(d.get("relay_key", "")) != k:
				kept.append(d)
			elif drop_mgr != null and not str(d.get("carry_item", "")).is_empty() and int(d.get("carry_count", 0)) > 0:
				drop_mgr.spawn_drop(str(d["carry_item"]), int(d["carry_count"]), Vector2(float(d["x"]), float(d["y"])), Vector2.ZERO, 0.1)
		drones = kept


func detect_valid_house(origin_tx: int, origin_ty: int, chunk_mgr: ChunkManager, data_loader: DataLoader) -> Dictionary:
	if chunk_mgr == null or data_loader == null:
		return {}
	if chunk_mgr.is_solid_at(origin_tx, origin_ty):
		return {}

	var visited: Dictionary = {}
	var queue: Array[Vector2i] = [Vector2i(origin_tx, origin_ty)]
	visited[Vector2i(origin_tx, origin_ty)] = true

	var wall_count: int = 0
	var has_light: bool = false
	var has_station: bool = false
	var min_x: int = origin_tx
	var max_x: int = origin_tx
	var min_y: int = origin_ty
	var max_y: int = origin_ty
	var head: int = 0

	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		if visited.size() > 140:
			return {} # Room is open / too large

		min_x = mini(min_x, cur.x)
		max_x = maxi(max_x, cur.x)
		min_y = mini(min_y, cur.y)
		max_y = maxi(max_y, cur.y)

		if chunk_mgr.get_wall_at(cur.x, cur.y) > 0:
			wall_count += 1
		var bid: int = chunk_mgr.get_block_at(cur.x, cur.y)
		if bid > 0:
			var bdef: Dictionary = data_loader.get_block(bid)
			if bdef.get("light_color", null) != null:
				has_light = true
			if not str(bdef.get("station", "")).is_empty() or bool(bdef.get("storage", false)) or bool(bdef.get("relay", false)):
				has_station = true

		for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt: Vector2i = cur + dir
			if visited.has(nxt):
				continue
			if chunk_mgr.is_solid_at(nxt.x, nxt.y):
				continue
			visited[nxt] = true
			queue.append(nxt)

	var area: int = visited.size()
	if area < 15:
		return {}
	if float(wall_count) / float(area) < 0.75:
		return {}
	if not has_light or not has_station:
		return {}

	var center_x: int = (min_x + max_x) / 2
	var floor_y: int = max_y
	return {
		"x": center_x,
		"y": floor_y,
		"area": area,
		"world_x": (float(center_x) + 0.5) * TILE_SIZE,
		"world_y": float(floor_y + 1) * TILE_SIZE - PlayerEntity.HALF_H
	}


func scan_houses(chunk_mgr: ChunkManager, data_loader: DataLoader) -> Array[String]:
	var events: Array[String] = []
	if chunk_mgr == null or data_loader == null:
		return events

	var candidates: Array[Vector2i] = []
	for k in chests.keys():
		candidates.append(tile_from_key(str(k)))
	for k in relays.keys():
		candidates.append(tile_from_key(str(k)))
	for k in chunk_mgr.modified_blocks.keys():
		var wt: Vector2i = k
		var bid: int = int(chunk_mgr.modified_blocks[k])
		if bid > 0:
			var bdef: Dictionary = data_loader.get_block(bid)
			if not str(bdef.get("station", "")).is_empty() or bool(bdef.get("storage", false)) or bool(bdef.get("relay", false)):
				candidates.append(wt)

	var found: Array[Dictionary] = []
	for cand in candidates:
		var h: Dictionary = detect_valid_house(cand.x, cand.y, chunk_mgr, data_loader)
		if h.is_empty():
			continue
		var duplicate: bool = false
		for fh in found:
			if absf(float(fh["world_x"]) - float(h["world_x"])) < 48.0 and absf(float(fh["world_y"]) - float(h["world_y"])) < 48.0:
				duplicate = true
				break
		if not duplicate:
			found.append(h)

	valid_houses = found
	if valid_houses.is_empty():
		return events

	var wanted_roles: Array[Dictionary] = [
		{"role": "blacksmith", "name": "Ferreiro Borin"},
		{"role": "merchant", "name": "Mercador Kael"}
	]
	for idx in range(wanted_roles.size()):
		if idx >= valid_houses.size() and not (idx == 1 and not chests.is_empty()):
			break
		var spec: Dictionary = wanted_roles[idx]
		var role: String = str(spec["role"])
		var exists: bool = false
		for n_val in npcs:
			if str((n_val as Dictionary).get("role", "")) == role:
				exists = true
				break
		if not exists:
			var h: Dictionary = valid_houses[mini(idx, valid_houses.size() - 1)]
			var spawn_x: float = float(h["world_x"]) + (16.0 if idx == 1 else 0.0)
			var spawn_y: float = float(h["world_y"])
			npcs.append({
				"id": role,
				"name": str(spec["name"]),
				"role": role,
				"home_x": spawn_x,
				"home_y": spawn_y,
				"x": spawn_x,
				"y": spawn_y,
				"facing": 1,
				"patrol_phase": float(idx) * 1.5
			})
			events.append("%s mudou-se para a sua base!" % str(spec["name"]))

	return events


func step(
	dt: float,
	chunk_mgr: ChunkManager,
	drop_mgr: DropManager,
	data_loader: DataLoader,
	is_host: bool
) -> Array[String]:
	var events: Array[String] = []
	if not is_host:
		return events

	_house_scan_timer -= dt
	if _house_scan_timer <= 0.0:
		_house_scan_timer = 2.0
		var house_evs: Array[String] = scan_houses(chunk_mgr, data_loader)
		events.append_array(house_evs)

	for n_val in npcs:
		var n: Dictionary = n_val
		var phase: float = float(n.get("patrol_phase", 0.0)) + dt * 0.9
		n["patrol_phase"] = phase
		var prev_x: float = float(n["x"])
		var nx: float = float(n["home_x"]) + sin(phase) * 20.0
		n["x"] = nx
		n["facing"] = 1 if nx >= prev_x else -1

	_step_drones(dt, drop_mgr, data_loader)
	return events


func _step_drones(dt: float, drop_mgr: DropManager, data_loader: DataLoader) -> void:
	for d_val in drones:
		var d: Dictionary = d_val
		d["age"] = float(d.get("age", 0.0)) + dt
		var pos: Vector2 = Vector2(float(d["x"]), float(d["y"]))
		var home: Vector2 = Vector2(float(d["home_x"]), float(d["home_y"]))
		var state: String = str(d.get("state", "idle"))

		if state == "idle":
			var orbit: Vector2 = home + Vector2(sin(float(d["age"]) * 2.2) * 14.0, cos(float(d["age"]) * 3.1) * 5.0 - 10.0)
			pos = pos.move_toward(orbit, DRONE_SPEED * 0.55 * dt)
			if drop_mgr != null and not chests.is_empty():
				var best_drop: ItemDrop = null
				var best_dist: float = DRONE_SCAN_RADIUS
				for dr_val in drop_mgr.drops.values():
					var dr: ItemDrop = dr_val as ItemDrop
					if dr.age < 0.35:
						continue
					var dist: float = home.distance_to(dr.pos)
					if dist <= best_dist and not _find_chest_for_item(dr.item_id, dr.count, pos, data_loader).is_empty():
						best_dist = dist
						best_drop = dr
				if best_drop != null:
					d["state"] = "seek"
					d["target_drop_id"] = best_drop.id
		elif state == "seek":
			var did: int = int(d.get("target_drop_id", -1))
			if drop_mgr == null or not drop_mgr.drops.has(did):
				d["state"] = "idle"
				d["target_drop_id"] = -1
			else:
				var dr: ItemDrop = drop_mgr.drops[did] as ItemDrop
				pos = pos.move_toward(dr.pos, DRONE_SPEED * dt)
				if pos.distance_to(dr.pos) <= 10.0:
					d["carry_item"] = dr.item_id
					d["carry_count"] = dr.count
					drop_mgr.drops.erase(did)
					d["target_drop_id"] = -1
					d["target_chest_key"] = _find_chest_for_item(str(d["carry_item"]), int(d["carry_count"]), pos, data_loader)
					d["state"] = "carry"
		elif state == "carry":
			var ck: String = str(d.get("target_chest_key", ""))
			if ck.is_empty() or not chests.has(ck):
				ck = _find_chest_for_item(str(d.get("carry_item", "")), int(d.get("carry_count", 0)), pos, data_loader)
				d["target_chest_key"] = ck
			if ck.is_empty():
				if drop_mgr != null and not str(d.get("carry_item", "")).is_empty():
					drop_mgr.spawn_drop(str(d["carry_item"]), int(d["carry_count"]), pos, Vector2.ZERO, 0.5)
				d["carry_item"] = ""
				d["carry_count"] = 0
				d["state"] = "idle"
			else:
				var ct: Vector2i = tile_from_key(ck)
				var chest_pos: Vector2 = Vector2((float(ct.x) + 0.5) * TILE_SIZE, (float(ct.y) + 0.5) * TILE_SIZE)
				pos = pos.move_toward(chest_pos, DRONE_SPEED * dt)
				if pos.distance_to(chest_pos) <= 10.0:
					var rem: int = _add_to_chest(ck, str(d["carry_item"]), int(d["carry_count"]), data_loader)
					if rem > 0 and drop_mgr != null:
						drop_mgr.spawn_drop(str(d["carry_item"]), rem, chest_pos, Vector2(0.0, -60.0), 0.5)
					d["carry_item"] = ""
					d["carry_count"] = 0
					d["target_chest_key"] = ""
					d["state"] = "idle"

		d["x"] = pos.x
		d["y"] = pos.y


func _find_chest_for_item(item_id: String, amount: int, from_pos: Vector2, data_loader: DataLoader) -> String:
	var best_key: String = ""
	var best_dist: float = 1e9
	for k_val in chests.keys():
		var k: String = str(k_val)
		if _chest_can_accept(k, item_id, amount, data_loader):
			var ct: Vector2i = tile_from_key(k)
			var cpos: Vector2 = Vector2((float(ct.x) + 0.5) * TILE_SIZE, (float(ct.y) + 0.5) * TILE_SIZE)
			var dist: float = from_pos.distance_to(cpos)
			if dist < best_dist:
				best_dist = dist
				best_key = k
	return best_key


func _chest_can_accept(chest_key: String, item_id: String, _amount: int, data_loader: DataLoader) -> bool:
	if not chests.has(chest_key) or item_id.is_empty():
		return false
	var max_stack: int = data_loader.get_item_max_stack(item_id) if data_loader != null else 99
	for s_val in chests[chest_key]:
		var s: Dictionary = s_val
		var sid: String = str(s.get("id", ""))
		var cnt: int = int(s.get("count", 0))
		if (sid == item_id and cnt < max_stack) or sid.is_empty() or cnt <= 0:
			return true
	return false


func _add_to_chest(chest_key: String, item_id: String, amount: int, data_loader: DataLoader) -> int:
	if not chests.has(chest_key) or item_id.is_empty() or amount <= 0:
		return amount
	var max_stack: int = data_loader.get_item_max_stack(item_id) if data_loader != null else 99
	var slots: Array = chests[chest_key]
	var rem: int = amount
	for s_val in slots:
		if rem <= 0:
			break
		var s: Dictionary = s_val
		if str(s.get("id", "")) == item_id:
			var cnt: int = int(s.get("count", 0))
			if cnt < max_stack:
				var add_now: int = mini(rem, max_stack - cnt)
				s["count"] = cnt + add_now
				rem -= add_now
	for i in range(slots.size()):
		if rem <= 0:
			break
		var s: Dictionary = slots[i]
		if str(s.get("id", "")).is_empty() or int(s.get("count", 0)) <= 0:
			var add_now: int = mini(rem, max_stack)
			slots[i] = {"id": item_id, "count": add_now}
			rem -= add_now
	return rem


func get_nearby_chest_key(pos: Vector2) -> String:
	var best_key: String = ""
	var best_dist: float = CHEST_RANGE
	for k_val in chests.keys():
		var k: String = str(k_val)
		var ct: Vector2i = tile_from_key(k)
		var cpos: Vector2 = Vector2((float(ct.x) + 0.5) * TILE_SIZE, (float(ct.y) + 0.5) * TILE_SIZE)
		var d: float = pos.distance_to(cpos)
		if d <= best_dist:
			best_dist = d
			best_key = k
	return best_key


func get_chest_item_count(chest_key: String) -> int:
	if not chests.has(chest_key):
		return 0
	var total: int = 0
	for s_val in chests[chest_key]:
		total += int((s_val as Dictionary).get("count", 0))
	return total


func quick_stack_player(player: PlayerEntity, data_loader: DataLoader) -> int:
	if player == null:
		return 0
	var ck: String = get_nearby_chest_key(player.pos)
	if ck.is_empty():
		return 0
	var moved_total: int = 0
	for idx in range(Inventory.HOTBAR_SIZE, Inventory.TOTAL_SLOTS):
		var s: Dictionary = player.inventory.get_slot(idx)
		var sid: String = str(s.get("id", ""))
		var cnt: int = int(s.get("count", 0))
		if sid.is_empty() or cnt <= 0:
			continue
		var rem: int = _add_to_chest(ck, sid, cnt, data_loader)
		var moved: int = cnt - rem
		if moved > 0:
			moved_total += moved
			player.inventory.set_slot(idx, sid if rem > 0 else "", rem)
	return moved_total


func take_first_from_chest(chest_key: String, player: PlayerEntity, data_loader: DataLoader) -> String:
	if not chests.has(chest_key) or player == null:
		return ""
	var slots: Array = chests[chest_key]
	for i in range(slots.size()):
		var s: Dictionary = slots[i]
		var sid: String = str(s.get("id", ""))
		var cnt: int = int(s.get("count", 0))
		if sid.is_empty() or cnt <= 0:
			continue
		if not player.inventory.can_add_item(sid, 1, data_loader):
			return ""
		var rem: int = player.inventory.add_item(sid, cnt, data_loader)
		var took: int = cnt - rem
		if took > 0:
			slots[i] = {"id": sid if rem > 0 else "", "count": rem}
			var iname: String = str(data_loader.get_item(sid).get("name", sid)) if data_loader != null else sid
			return "%s x%d" % [iname, took]
	return ""


func get_nearby_npc(pos: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = NPC_RANGE
	for n_val in npcs:
		var n: Dictionary = n_val
		var d: float = pos.distance_to(Vector2(float(n["x"]), float(n["y"])))
		if d <= best_d:
			best_d = d
			best = n
	return best


func interact_npc(role: String, action: String, player: PlayerEntity, data_loader: DataLoader) -> String:
	if player == null or data_loader == null:
		return ""
	if role == "blacksmith":
		if action == "heal_gear":
			player.hp = player.max_hp
			player.stamina = player.max_stamina
			return "Borin restaurou seu fôlego e HP!"
		elif action == "trade_iron":
			if player.inventory.remove_item("stone", 10):
				player.inventory.add_item("iron_bar", 2, data_loader)
				return "Borin forjou 2x Barra de Ferro!"
			return "Precisa de 10x Rocha."
	elif role == "merchant":
		if action == "buy_potion":
			if player.inventory.remove_item("copper_ore", 3):
				player.inventory.add_item("minor_hp_potion", 2, data_loader)
				return "Kael trocou 3x Cobre por 2x Poção de Vida!"
			return "Precisa de 3x Minério de Cobre."
		elif action == "buy_seal":
			if player.inventory.remove_item("neo_crystal", 5):
				player.inventory.add_item("ironroot_seal", 1, data_loader)
				return "Kael entregou 1x Selo da Raiz Férrea!"
			return "Precisa de 5x Neo-Cristal."
	return ""


func to_net_dict() -> Dictionary:
	return {
		"chests": chests.duplicate(true),
		"relays": _serialize_relays(),
		"drones": drones.duplicate(true),
		"npcs": npcs.duplicate(true),
		"house_count": valid_houses.size()
	}


func apply_net_dict(d: Dictionary) -> void:
	if typeof(d.get("chests", null)) == TYPE_DICTIONARY:
		chests = (d["chests"] as Dictionary).duplicate(true)
	drones.clear()
	for dr in d.get("drones", []):
		if typeof(dr) == TYPE_DICTIONARY:
			drones.append(dr)
	npcs.clear()
	for np_val in d.get("npcs", []):
		if typeof(np_val) == TYPE_DICTIONARY:
			npcs.append(np_val)


func _serialize_relays() -> Array:
	var out: Array = []
	for k in relays.keys():
		out.append(str(k))
	return out


func to_save_dict() -> Dictionary:
	return {
		"chests": chests.duplicate(true),
		"relays": _serialize_relays(),
		"npcs": npcs.duplicate(true)
	}


func from_save_dict(d: Dictionary) -> void:
	clear()
	if typeof(d.get("chests", null)) == TYPE_DICTIONARY:
		chests = (d["chests"] as Dictionary).duplicate(true)
	for rk_val in d.get("relays", []):
		on_block_placed(tile_from_key(str(rk_val)).x, tile_from_key(str(rk_val)).y, "neo_relay")
	for np_val in d.get("npcs", []):
		if typeof(np_val) == TYPE_DICTIONARY:
			npcs.append(np_val)
