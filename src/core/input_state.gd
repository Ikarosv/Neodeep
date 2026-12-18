class_name InputState
extends RefCounted

## Hardware-agnostic input snapshot (PC keyboard+mouse now, mobile touch later).

var move_x: float = 0.0
var move_y: float = 0.0
var jump_pressed: bool = false
var jump_held: bool = false
var jump_released: bool = false
var dodge_pressed: bool = false
var primary_held: bool = false
var secondary_held: bool = false
var aim_world: Vector2 = Vector2.ZERO
var hotbar_slot: int = -1


func reset_edges() -> void:
	jump_pressed = false
	jump_released = false
	dodge_pressed = false
	hotbar_slot = -1
