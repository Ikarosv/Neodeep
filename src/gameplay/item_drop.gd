class_name ItemDrop
extends RefCounted

## Physical world item drop with gravity, grid collision, and magnetic pickup.

const HALF_SIZE: float = 4.0

var id: int = 0
var item_id: String = ""
var count: int = 1
var pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var age: float = 0.0
var pickup_delay: float = 0.08
var on_ground: bool = false


func to_net_dict() -> Dictionary:
	return {
		"id": id,
		"item": item_id,
		"count": count,
		"x": pos.x,
		"y": pos.y,
		"vx": vel.x,
		"vy": vel.y,
		"age": age,
		"delay": pickup_delay
	}


static func from_net_dict(d: Dictionary) -> ItemDrop:
	var drop: ItemDrop = ItemDrop.new()
	drop.id = int(d.get("id", 0))
	drop.item_id = str(d.get("item", ""))
	drop.count = int(d.get("count", 1))
	drop.pos = Vector2(float(d.get("x", 0.0)), float(d.get("y", 0.0)))
	drop.vel = Vector2(float(d.get("vx", 0.0)), float(d.get("vy", 0.0)))
	drop.age = float(d.get("age", 0.0))
	drop.pickup_delay = float(d.get("delay", 0.08))
	return drop
