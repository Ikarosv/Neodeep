class_name VfxManager
extends RefCounted

## Manages 2D pixel particles, floating feedback numbers, and camera screen shake.

var particles: Array[Dictionary] = []
var floating_texts: Array[Dictionary] = []
var shake_intensity: float = 0.0
var _shake_phase: float = 0.0


func clear() -> void:
	particles.clear()
	floating_texts.clear()
	shake_intensity = 0.0


func add_shake(amount: float) -> void:
	shake_intensity = minf(14.0, shake_intensity + amount)


func get_shake_offset() -> Vector2:
	if shake_intensity <= 0.15:
		return Vector2.ZERO
	return Vector2(
		sin(_shake_phase * 47.0) * shake_intensity,
		cos(_shake_phase * 63.0) * shake_intensity * 0.75
	)


func spawn_block_break(world_pos: Vector2, col: Color, count: int = 8) -> void:
	for i in range(count):
		var ang: float = (float(i) / float(count)) * TAU + randf_range(-0.3, 0.3)
		var spd: float = randf_range(35.0, 95.0)
		particles.append({
			"x": world_pos.x + randf_range(-4.0, 4.0),
			"y": world_pos.y + randf_range(-4.0, 4.0),
			"vx": cos(ang) * spd,
			"vy": sin(ang) * spd - 45.0,
			"color": col,
			"size": randf_range(2.0, 3.5),
			"age": 0.0,
			"max_age": randf_range(0.28, 0.48),
			"gravity": 340.0
		})


func spawn_burst(world_pos: Vector2, col: Color, count: int = 10, speed: float = 110.0) -> void:
	for i in range(count):
		var ang: float = (float(i) / float(maxi(1, count))) * TAU + randf_range(-0.2, 0.2)
		var spd: float = randf_range(speed * 0.5, speed)
		particles.append({
			"x": world_pos.x,
			"y": world_pos.y,
			"vx": cos(ang) * spd,
			"vy": sin(ang) * spd,
			"color": col,
			"size": randf_range(2.0, 3.2),
			"age": 0.0,
			"max_age": randf_range(0.22, 0.40),
			"gravity": 90.0
		})


func spawn_floating_text(world_pos: Vector2, text: String, col: Color = Color.WHITE) -> void:
	floating_texts.append({
		"x": world_pos.x,
		"y": world_pos.y,
		"text": text,
		"color": col,
		"age": 0.0,
		"max_age": 0.85
	})


func step(dt: float) -> void:
	_shake_phase += dt
	shake_intensity = maxf(0.0, shake_intensity - 28.0 * dt)

	var kept_p: Array[Dictionary] = []
	for p_val in particles:
		var p: Dictionary = p_val
		var age: float = float(p["age"]) + dt
		if age >= float(p["max_age"]):
			continue
		p["age"] = age
		var vy: float = float(p["vy"]) + float(p["gravity"]) * dt
		p["vy"] = vy
		p["x"] = float(p["x"]) + float(p["vx"]) * dt
		p["y"] = float(p["y"]) + vy * dt
		kept_p.append(p)
	particles = kept_p

	var kept_t: Array[Dictionary] = []
	for t_val in floating_texts:
		var ft: Dictionary = t_val
		var age: float = float(ft["age"]) + dt
		if age >= float(ft["max_age"]):
			continue
		ft["age"] = age
		ft["y"] = float(ft["y"]) - 26.0 * dt
		kept_t.append(ft)
	floating_texts = kept_t
