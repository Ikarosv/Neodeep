class_name PlayerEntity
extends RefCounted

## Player runtime state (stats, stamina, energy, i-frames, 36-slot inventory, and network sync).

const WIDTH: float = 18.0
const HEIGHT: float = 46.0
const HALF_W: float = 9.0
const HALF_H: float = 23.0
const ATTACK_ANIM_DURATION: float = 0.28
const PARRY_DURATION: float = 0.22
const PARRY_COOLDOWN: float = 0.65
const PARRY_STAMINA_COST: float = 12.0
const HURT_IFRAMES: float = 0.45
const POTION_COOLDOWN: float = 2.5

var peer_id: int = 1
var display_name: String = "Viajante"
var pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var facing: int = 1
var on_ground: bool = false
var on_ladder: bool = false
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0

# Core resources
var hp: float = 100.0
var max_hp: float = 100.0
var stamina: float = 100.0
var max_stamina: float = 100.0
var energy: float = 60.0
var max_energy: float = 60.0
var oxygen: float = 100.0
var max_oxygen: float = 100.0
var in_rocket: bool = false

# Tactical combat timers
var iframe_timer: float = 0.0
var dodge_timer: float = 0.0
var dodge_cooldown: float = 0.0
var dodge_dir: int = 1
var walk_anim_time: float = 0.0
var anim_time: float = 0.0
var attack_anim_timer: float = 0.0
var use_anim_duration: float = ATTACK_ANIM_DURATION
var last_used_item_id: String = ""
var attack_cooldown: float = 0.0
var parry_window: float = 0.0
var parry_cooldown: float = 0.0
var hurt_timer: float = 0.0
var potion_cooldown: float = 0.0
var bard_buff_timer: float = 0.0
var stealth_timer: float = 0.0
var fall_peak_y: float = INF
var last_fall_damage: float = 0.0
var step_visual_offset_y: float = 0.0
var defeated_bosses: Array[String] = []

# 6 attributes (upgradable via Boss Cores & rare relics, no XP/Level)
var attributes: Dictionary = {
	"VIT": 10,
	"VIG": 10,
	"FOR": 10,
	"DES": 10,
	"INT": 10,
	"ESP": 10
}
var core_points: int = 0

# Full 36-slot inventory (0..8 hotbar, 9..35 backpack) & equipment (head/body/legs + acc_1..acc_5)
var inventory: Inventory = Inventory.new()
var selected_slot: int = 0
var place_variant: int = 0
var equipment: Dictionary = {
	"head": "",
	"body": "",
	"legs": "",
	"acc_1": "",
	"acc_2": "",
	"acc_3": "",
	"acc_4": "",
	"acc_5": ""
}
var remote_held_item: String = ""
var total_defense: float = 0.0
var move_speed_mult: float = 1.0


func give_starter_kit(data_loader: DataLoader) -> void:
	inventory = Inventory.new()
	equipment = {"head": "", "body": "", "legs": "", "acc_1": "", "acc_2": "", "acc_3": "", "acc_4": "", "acc_5": ""}
	inventory.add_item("wood_pickaxe", 1, data_loader)
	inventory.add_item("wood_sword", 1, data_loader)
	inventory.add_item("torch", 12, data_loader)
	inventory.add_item("wood_planks", 10, data_loader)
	inventory.add_item("wood_axe", 1, data_loader)
	inventory.add_item("wood_hammer", 1, data_loader)
	recalc_stats(data_loader)
	hp = max_hp
	stamina = max_stamina
	energy = max_energy


func recalc_stats(data_loader: DataLoader = null) -> void:
	var vit: int = int(attributes.get("VIT", 10))
	var vig: int = int(attributes.get("VIG", 10))
	var intl: int = int(attributes.get("INT", 10))
	var def_sum: float = 0.0
	var energy_bonus: float = 0.0
	var spd_bonus: float = 0.0

	if data_loader != null:
		for s_val in equipment.values():
			var eq_id: String = str(s_val)
			if eq_id.is_empty():
				continue
			var it: Dictionary = data_loader.get_item(eq_id)
			def_sum += float(it.get("defense", 0.0))
			energy_bonus += float(it.get("energy_bonus", 0.0))
			spd_bonus += float(it.get("speed_bonus", 0.0))

	total_defense = def_sum
	move_speed_mult = 1.0 + spd_bonus
	max_hp = 100.0 + float(maxi(0, vit - 10)) * 15.0
	max_stamina = 100.0 + float(maxi(0, vig - 10)) * 10.0
	max_energy = 60.0 + float(maxi(0, intl - 10)) * 10.0 + energy_bonus
	hp = minf(hp, max_hp)
	stamina = minf(stamina, max_stamina)
	energy = minf(energy, max_energy)


func equip_from_slot(slot_idx: int, data_loader: DataLoader) -> bool:
	if data_loader == null:
		return false
	var s: Dictionary = inventory.get_slot(slot_idx)
	var item_id: String = str(s.get("id", ""))
	var cnt: int = int(s.get("count", 0))
	if item_id.is_empty() or cnt <= 0:
		return false
	var it: Dictionary = data_loader.get_item(item_id)
	var kind: String = str(it.get("kind", ""))
	if kind != "armor" and kind != "accessory":
		return false
	if not bool(meets_item_requirements(it)["ok"]):
		return false
	var eq_slot: String = str(it.get("slot", ""))
	if kind == "accessory" or eq_slot == "accessory":
		eq_slot = "acc_1"
		for ak in ["acc_1", "acc_2", "acc_3", "acc_4", "acc_5"]:
			if str(equipment.get(ak, "")).is_empty():
				eq_slot = ak
				break
	if not equipment.has(eq_slot):
		return false
	var prev_id: String = str(equipment[eq_slot])
	equipment[eq_slot] = item_id
	inventory.set_slot(slot_idx, prev_id, 1 if not prev_id.is_empty() else 0)
	recalc_stats(data_loader)
	return true


func unequip_slot(eq_slot: String, data_loader: DataLoader) -> bool:
	if not equipment.has(eq_slot):
		return false
	var eq_id: String = str(equipment[eq_slot])
	if eq_id.is_empty():
		return false
	if not inventory.can_add_item(eq_id, 1, data_loader):
		return false
	inventory.add_item(eq_id, 1, data_loader)
	equipment[eq_slot] = ""
	recalc_stats(data_loader)
	return true


func spend_core_point(attr_key: String) -> bool:
	if core_points <= 0 or not attributes.has(attr_key):
		return false
	attributes[attr_key] = int(attributes[attr_key]) + 1
	core_points -= 1
	recalc_stats()
	if attr_key == "VIT":
		hp = minf(max_hp, hp + 15.0)
	return true


func respec_attributes(data_loader: DataLoader = null) -> int:
	var refunded: int = 0
	for k_val in attributes.keys():
		var k: String = str(k_val)
		var cur: int = int(attributes[k])
		if cur > 10:
			refunded += cur - 10
			attributes[k] = 10
	core_points += refunded
	if data_loader != null:
		for eq_slot in ["head", "body", "legs", "acc_1", "acc_2", "acc_3"]:
			var eq_id: String = str(equipment.get(eq_slot, ""))
			if not eq_id.is_empty():
				var it: Dictionary = data_loader.get_item(eq_id)
				if not bool(meets_item_requirements(it)["ok"]):
					unequip_slot(eq_slot, data_loader)
	recalc_stats(data_loader)
	return refunded


func trigger_parry() -> bool:
	if parry_cooldown > 0.0 or dodge_timer > 0.0 or stamina < PARRY_STAMINA_COST:
		return false
	stamina -= PARRY_STAMINA_COST
	parry_window = PARRY_DURATION
	parry_cooldown = PARRY_COOLDOWN
	return true


func is_parrying() -> bool:
	return parry_window > 0.0


func is_invulnerable() -> bool:
	return iframe_timer > 0.0 or hurt_timer > 0.0


func trigger_attack_anim(duration: float = ATTACK_ANIM_DURATION, item_id: String = "") -> void:
	use_anim_duration = maxf(0.10, duration)
	attack_anim_timer = use_anim_duration
	if not item_id.is_empty():
		last_used_item_id = item_id


func get_selected_slot() -> Dictionary:
	return inventory.get_slot(selected_slot)


func cycle_place_variant() -> int:
	place_variant = (place_variant + 1) % 4
	return place_variant


func get_selected_item_id() -> String:
	var s: Dictionary = inventory.get_slot(selected_slot)
	if int(s.get("count", 0)) > 0:
		return str(s.get("id", ""))
	return remote_held_item


func get_selected_tool_power(data_loader: DataLoader) -> int:
	if data_loader == null:
		return 1
	var sid: String = get_selected_item_id()
	if sid.is_empty():
		return 1
	var item: Dictionary = data_loader.get_item(sid)
	if str(item.get("kind", "")) == "tool":
		return int(item.get("tool_power", 1))
	return 1


func get_selected_wall_power(data_loader: DataLoader) -> int:
	if data_loader == null:
		return 0
	var sid: String = get_selected_item_id()
	if sid.is_empty():
		return 0
	var item: Dictionary = data_loader.get_item(sid)
	if str(item.get("kind", "")) == "tool":
		return int(item.get("wall_power", 0))
	return 0


func get_selected_axe_power(data_loader: DataLoader) -> int:
	if data_loader == null:
		return 0
	var sid: String = get_selected_item_id()
	if sid.is_empty():
		return 0
	var item: Dictionary = data_loader.get_item(sid)
	if str(item.get("kind", "")) == "tool":
		return int(item.get("axe_power", 0))
	return 0


func meets_item_requirements(item_def: Dictionary) -> Dictionary:
	var reqs: Variant = item_def.get("requirements", null)
	if typeof(reqs) != TYPE_DICTIONARY or (reqs as Dictionary).is_empty():
		return {"ok": true, "missing": ""}
	var missing_parts: Array[String] = []
	for ak_val in (reqs as Dictionary).keys():
		var ak: String = str(ak_val)
		var need: int = int((reqs as Dictionary)[ak_val])
		var cur: int = int(attributes.get(ak, 10))
		if cur < need:
			missing_parts.append("%s %d" % [ak, need])
	return {
		"ok": missing_parts.is_empty(),
		"missing": ", ".join(missing_parts)
	}


func has_oxygen_suit(data_loader: DataLoader) -> bool:
	if data_loader == null:
		return false
	for eq_val in equipment.values():
		var eq_id: String = str(eq_val)
		if eq_id == "neo_hood" or eq_id == "vacuum_suit_helm":
			return true
		if not eq_id.is_empty():
			var eq_def: Dictionary = data_loader.get_item(eq_id)
			if bool(eq_def.get("oxygen_suit", false)) or bool(eq_def.get("vacuum_sealed", false)):
				return true
	return false


func has_info_capability(cap_key: String, data_loader: DataLoader) -> bool:
	if data_loader == null:
		return false
	for eq_val in equipment.values():
		var eq_id: String = str(eq_val)
		if not eq_id.is_empty() and bool(data_loader.get_item(eq_id).get(cap_key, false)):
			return true
	for slot_val in inventory.slots:
		if typeof(slot_val) == TYPE_DICTIONARY:
			var sid: String = str((slot_val as Dictionary).get("id", ""))
			var cnt: int = int((slot_val as Dictionary).get("count", 0))
			if cnt > 0 and not sid.is_empty() and bool(data_loader.get_item(sid).get(cap_key, false)):
				return true
	return false


func to_net_dict() -> Dictionary:
	return {
		"peer_id": peer_id,
		"name": display_name,
		"x": pos.x,
		"y": pos.y,
		"vx": vel.x,
		"vy": vel.y,
		"facing": facing,
		"on_ground": on_ground,
		"iframe": iframe_timer,
		"dodge": dodge_timer,
		"dodge_dir": dodge_dir,
		"atk": attack_anim_timer,
		"atk_dur": use_anim_duration,
		"use_item": last_used_item_id,
		"parry": parry_window,
		"hurt": hurt_timer,
		"bard": bard_buff_timer,
		"stealth": stealth_timer,
		"slot": selected_slot,
		"eq": equipment.duplicate(),
		"held": get_selected_item_id()
	}


func apply_net_dict(d: Dictionary) -> void:
	pos = Vector2(float(d.get("x", pos.x)), float(d.get("y", pos.y)))
	vel = Vector2(float(d.get("vx", 0.0)), float(d.get("vy", 0.0)))
	facing = int(d.get("facing", facing))
	on_ground = bool(d.get("on_ground", on_ground))
	iframe_timer = float(d.get("iframe", 0.0))
	dodge_timer = float(d.get("dodge", 0.0))
	dodge_dir = int(d.get("dodge_dir", facing))
	attack_anim_timer = float(d.get("atk", 0.0))
	use_anim_duration = maxf(0.10, float(d.get("atk_dur", ATTACK_ANIM_DURATION)))
	last_used_item_id = str(d.get("use_item", ""))
	parry_window = float(d.get("parry", 0.0))
	hurt_timer = float(d.get("hurt", 0.0))
	bard_buff_timer = float(d.get("bard", 0.0))
	stealth_timer = float(d.get("stealth", 0.0))
	selected_slot = int(d.get("slot", selected_slot))
	display_name = str(d.get("name", display_name))
	if typeof(d.get("eq", null)) == TYPE_DICTIONARY:
		var eq_d: Dictionary = d["eq"]
		for k in ["head", "body", "legs", "acc_1", "acc_2", "acc_3", "acc_4", "acc_5"]:
			equipment[k] = str(eq_d.get(k, ""))
	remote_held_item = str(d.get("held", remote_held_item))
