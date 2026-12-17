class_name PlayerEntity
extends RefCounted

## Player runtime state (stats, stamina, energy, i-frames, 36-slot inventory, and network sync).

const WIDTH: float = 22.0
const HEIGHT: float = 46.0
const HALF_W: float = 11.0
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

# Core resources
var hp: float = 100.0
var max_hp: float = 100.0
var stamina: float = 100.0
var max_stamina: float = 100.0
var energy: float = 60.0
var max_energy: float = 60.0

# Elden-style combat timers
var iframe_timer: float = 0.0
var dodge_timer: float = 0.0
var dodge_cooldown: float = 0.0
var dodge_dir: int = 1
var walk_anim_time: float = 0.0
var anim_time: float = 0.0
var attack_anim_timer: float = 0.0
var parry_window: float = 0.0
var parry_cooldown: float = 0.0
var hurt_timer: float = 0.0
var potion_cooldown: float = 0.0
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

# Full 36-slot inventory (0..8 hotbar, 9..35 backpack)
var inventory: Inventory = Inventory.new()
var selected_slot: int = 0


func give_starter_kit(data_loader: DataLoader) -> void:
	inventory = Inventory.new()
	inventory.add_item("wood_pickaxe", 1, data_loader)
	inventory.add_item("wood_sword", 1, data_loader)
	inventory.add_item("torch", 12, data_loader)
	inventory.add_item("wood_planks", 10, data_loader)
	recalc_stats()
	hp = max_hp
	stamina = max_stamina
	energy = max_energy


func recalc_stats() -> void:
	var vit: int = int(attributes.get("VIT", 10))
	var vig: int = int(attributes.get("VIG", 10))
	var intl: int = int(attributes.get("INT", 10))
	max_hp = 100.0 + float(maxi(0, vit - 10)) * 15.0
	max_stamina = 100.0 + float(maxi(0, vig - 10)) * 10.0
	max_energy = 60.0 + float(maxi(0, intl - 10)) * 10.0
	hp = minf(hp, max_hp)
	stamina = minf(stamina, max_stamina)
	energy = minf(energy, max_energy)


func spend_core_point(attr_key: String) -> bool:
	if core_points <= 0 or not attributes.has(attr_key):
		return false
	attributes[attr_key] = int(attributes[attr_key]) + 1
	core_points -= 1
	recalc_stats()
	if attr_key == "VIT":
		hp = minf(max_hp, hp + 15.0)
	return true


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


func trigger_attack_anim() -> void:
	attack_anim_timer = ATTACK_ANIM_DURATION


func get_selected_slot() -> Dictionary:
	return inventory.get_slot(selected_slot)


func get_selected_item_id() -> String:
	var s: Dictionary = inventory.get_slot(selected_slot)
	if int(s.get("count", 0)) <= 0:
		return ""
	return str(s.get("id", ""))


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
		"atk": attack_anim_timer,
		"parry": parry_window,
		"hurt": hurt_timer,
		"slot": selected_slot
	}


func apply_net_dict(d: Dictionary) -> void:
	pos = Vector2(float(d.get("x", pos.x)), float(d.get("y", pos.y)))
	vel = Vector2(float(d.get("vx", 0.0)), float(d.get("vy", 0.0)))
	facing = int(d.get("facing", facing))
	on_ground = bool(d.get("on_ground", on_ground))
	iframe_timer = float(d.get("iframe", 0.0))
	dodge_timer = float(d.get("dodge", 0.0))
	attack_anim_timer = float(d.get("atk", 0.0))
	parry_window = float(d.get("parry", 0.0))
	hurt_timer = float(d.get("hurt", 0.0))
	selected_slot = int(d.get("slot", selected_slot))
	display_name = str(d.get("name", display_name))
