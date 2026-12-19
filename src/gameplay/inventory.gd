class_name Inventory
extends RefCounted

## 36-slot player inventory (0..8 hotbar, 9..35 backpack) with stacking and net serialization.

const HOTBAR_SIZE: int = 9
const TOTAL_SLOTS: int = 36

var slots: Array[Dictionary] = []
var cursor_item: Dictionary = {"id": "", "count": 0}
var trash_slot: Dictionary = {"id": "", "count": 0}
var revision: int = 0


func _init() -> void:
	slots.clear()
	for _i in range(TOTAL_SLOTS):
		slots.append({"id": "", "count": 0})


func get_slot(idx: int) -> Dictionary:
	if idx < 0 or idx >= TOTAL_SLOTS:
		return {"id": "", "count": 0}
	return slots[idx]


func set_slot(idx: int, item_id: String, count: int) -> void:
	if idx < 0 or idx >= TOTAL_SLOTS:
		return
	if item_id.is_empty() or count <= 0:
		slots[idx] = {"id": "", "count": 0}
	else:
		slots[idx] = {"id": item_id, "count": count}
	revision += 1


func can_add_item(item_id: String, amount: int, data_loader: DataLoader) -> bool:
	if item_id.is_empty() or amount <= 0:
		return true
	var max_stack: int = data_loader.get_item_max_stack(item_id) if data_loader != null else 99
	var remaining: int = amount
	for s_val in slots:
		var s: Dictionary = s_val
		var sid: String = str(s.get("id", ""))
		var cnt: int = int(s.get("count", 0))
		if sid == item_id and cnt < max_stack:
			remaining -= (max_stack - cnt)
		elif sid.is_empty() or cnt <= 0:
			remaining -= max_stack
		if remaining <= 0:
			return true
	return false


func add_item(item_id: String, amount: int, data_loader: DataLoader) -> int:
	if item_id.is_empty() or amount <= 0:
		return 0
	var max_stack: int = data_loader.get_item_max_stack(item_id) if data_loader != null else 99
	var remaining: int = amount
	var changed: bool = false

	# First pass: merge into existing partial stacks
	for i in range(TOTAL_SLOTS):
		if remaining <= 0:
			break
		var s: Dictionary = slots[i]
		if str(s.get("id", "")) == item_id:
			var cnt: int = int(s.get("count", 0))
			if cnt < max_stack:
				var add_now: int = mini(remaining, max_stack - cnt)
				s["count"] = cnt + add_now
				remaining -= add_now
				changed = true

	# Second pass: fill empty slots
	for i in range(TOTAL_SLOTS):
		if remaining <= 0:
			break
		var s: Dictionary = slots[i]
		if str(s.get("id", "")).is_empty() or int(s.get("count", 0)) <= 0:
			var add_now: int = mini(remaining, max_stack)
			slots[i] = {"id": item_id, "count": add_now}
			remaining -= add_now
			changed = true

	if changed:
		revision += 1
	return remaining


func count_item(item_id: String) -> int:
	if item_id.is_empty():
		return 0
	var total: int = 0
	for s_val in slots:
		var s: Dictionary = s_val
		if str(s.get("id", "")) == item_id:
			total += int(s.get("count", 0))
	return total


func has_items(ingredients: Array) -> bool:
	for ing_val in ingredients:
		var ing: Dictionary = ing_val
		var req_id: String = str(ing.get("item", ""))
		var req_amt: int = int(ing.get("amount", 0))
		if count_item(req_id) < req_amt:
			return false
	return true


func remove_item(item_id: String, amount: int) -> bool:
	if amount <= 0:
		return true
	if count_item(item_id) < amount:
		return false
	var remaining: int = amount
	# Remove from backpack first (back-to-front) to preserve hotbar items when possible
	for i in range(TOTAL_SLOTS - 1, -1, -1):
		if remaining <= 0:
			break
		var s: Dictionary = slots[i]
		if str(s.get("id", "")) == item_id:
			var cnt: int = int(s.get("count", 0))
			var take: int = mini(remaining, cnt)
			var left: int = cnt - take
			if left <= 0:
				slots[i] = {"id": "", "count": 0}
			else:
				s["count"] = left
			remaining -= take
	revision += 1
	return true


func consume_from_slot(idx: int, amount: int = 1) -> bool:
	if idx < 0 or idx >= TOTAL_SLOTS or amount <= 0:
		return false
	var s: Dictionary = slots[idx]
	var sid: String = str(s.get("id", ""))
	var cnt: int = int(s.get("count", 0))
	if sid.is_empty() or cnt < amount:
		return false
	var left: int = cnt - amount
	if left <= 0:
		slots[idx] = {"id": "", "count": 0}
	else:
		s["count"] = left
	revision += 1
	return true


func swap_slots(idx_a: int, idx_b: int, data_loader: DataLoader) -> void:
	if idx_a < 0 or idx_a >= TOTAL_SLOTS or idx_b < 0 or idx_b >= TOTAL_SLOTS or idx_a == idx_b:
		return
	var a: Dictionary = slots[idx_a]
	var b: Dictionary = slots[idx_b]
	var id_a: String = str(a.get("id", ""))
	var cnt_a: int = int(a.get("count", 0))
	var id_b: String = str(b.get("id", ""))
	var cnt_b: int = int(b.get("count", 0))

	if id_a.is_empty() and id_b.is_empty():
		return

	var max_stack: int = data_loader.get_item_max_stack(id_a) if data_loader != null else 99
	if not id_a.is_empty() and id_a == id_b and cnt_b < max_stack:
		var move: int = mini(cnt_a, max_stack - cnt_b)
		b["count"] = cnt_b + move
		var rem: int = cnt_a - move
		if rem <= 0:
			slots[idx_a] = {"id": "", "count": 0}
		else:
			a["count"] = rem
	else:
		slots[idx_a] = {"id": id_b, "count": cnt_b}
		slots[idx_b] = {"id": id_a, "count": cnt_a}
	revision += 1


func has_cursor_item() -> bool:
	return not str(cursor_item.get("id", "")).is_empty() and int(cursor_item.get("count", 0)) > 0


func has_trash_item() -> bool:
	return not str(trash_slot.get("id", "")).is_empty() and int(trash_slot.get("count", 0)) > 0


func cursor_left_click_slot(idx: int, data_loader: DataLoader) -> void:
	if idx < 0 or idx >= TOTAL_SLOTS:
		return
	var s: Dictionary = slots[idx]
	var sid: String = str(s.get("id", ""))
	var scnt: int = int(s.get("count", 0))
	var cid: String = str(cursor_item.get("id", ""))
	var ccnt: int = int(cursor_item.get("count", 0))

	if cid.is_empty() or ccnt <= 0:
		if sid.is_empty() or scnt <= 0:
			return
		cursor_item = {"id": sid, "count": scnt}
		slots[idx] = {"id": "", "count": 0}
		revision += 1
		return

	if sid.is_empty() or scnt <= 0:
		slots[idx] = {"id": cid, "count": ccnt}
		cursor_item = {"id": "", "count": 0}
		revision += 1
		return

	var max_stack: int = data_loader.get_item_max_stack(cid) if data_loader != null else 99
	if cid == sid and scnt < max_stack:
		var move: int = mini(ccnt, max_stack - scnt)
		slots[idx] = {"id": sid, "count": scnt + move}
		var rem: int = ccnt - move
		cursor_item = {"id": "", "count": 0} if rem <= 0 else {"id": cid, "count": rem}
		revision += 1
		return

	# Different item or full stack: swap/replace
	slots[idx] = {"id": cid, "count": ccnt}
	cursor_item = {"id": sid, "count": scnt}
	revision += 1


func take_one_to_cursor(idx: int, data_loader: DataLoader) -> bool:
	if idx < 0 or idx >= TOTAL_SLOTS:
		return false
	var s: Dictionary = slots[idx]
	var sid: String = str(s.get("id", ""))
	var scnt: int = int(s.get("count", 0))
	if sid.is_empty() or scnt <= 0:
		return false

	var cid: String = str(cursor_item.get("id", ""))
	var ccnt: int = int(cursor_item.get("count", 0))
	var max_stack: int = data_loader.get_item_max_stack(sid) if data_loader != null else 99

	if not cid.is_empty() and ccnt > 0:
		if cid != sid or ccnt >= max_stack:
			return false
		cursor_item = {"id": cid, "count": ccnt + 1}
	else:
		cursor_item = {"id": sid, "count": 1}

	var left: int = scnt - 1
	slots[idx] = {"id": "", "count": 0} if left <= 0 else {"id": sid, "count": left}
	revision += 1
	return true


func move_to_trash_from_cursor() -> bool:
	if not has_cursor_item():
		return false
	trash_slot = {"id": str(cursor_item.get("id", "")), "count": int(cursor_item.get("count", 0))}
	cursor_item = {"id": "", "count": 0}
	revision += 1
	return true


func trash_slot_item(idx: int) -> bool:
	if idx < 0 or idx >= TOTAL_SLOTS:
		return false
	var s: Dictionary = slots[idx]
	var sid: String = str(s.get("id", ""))
	var scnt: int = int(s.get("count", 0))
	if sid.is_empty() or scnt <= 0:
		return false
	trash_slot = {"id": sid, "count": scnt}
	slots[idx] = {"id": "", "count": 0}
	revision += 1
	return true


func click_trash_slot() -> void:
	if has_cursor_item():
		move_to_trash_from_cursor()
	elif has_trash_item():
		cursor_item = {"id": str(trash_slot.get("id", "")), "count": int(trash_slot.get("count", 0))}
		trash_slot = {"id": "", "count": 0}
		revision += 1


func pop_cursor_item() -> Dictionary:
	if not has_cursor_item():
		return {"id": "", "count": 0}
	var popped: Dictionary = {"id": str(cursor_item.get("id", "")), "count": int(cursor_item.get("count", 0))}
	cursor_item = {"id": "", "count": 0}
	revision += 1
	return popped


func return_cursor_to_inventory(data_loader: DataLoader) -> Dictionary:
	if not has_cursor_item():
		return {"id": "", "count": 0}
	var cid: String = str(cursor_item.get("id", ""))
	var ccnt: int = int(cursor_item.get("count", 0))
	cursor_item = {"id": "", "count": 0}
	var rem: int = add_item(cid, ccnt, data_loader)
	revision += 1
	if rem > 0:
		return {"id": cid, "count": rem}
	return {"id": "", "count": 0}


func to_array() -> Array:
	var out: Array = []
	for s_val in slots:
		var s: Dictionary = s_val
		out.append({"id": str(s.get("id", "")), "count": int(s.get("count", 0))})
	return out


func from_array(arr: Array) -> void:
	for i in range(TOTAL_SLOTS):
		if i < arr.size() and typeof(arr[i]) == TYPE_DICTIONARY:
			var d: Dictionary = arr[i]
			var sid: String = str(d.get("id", ""))
			var cnt: int = int(d.get("count", 0))
			if sid.is_empty() or cnt <= 0:
				slots[i] = {"id": "", "count": 0}
			else:
				slots[i] = {"id": sid, "count": cnt}
		else:
			slots[i] = {"id": "", "count": 0}
	revision += 1
