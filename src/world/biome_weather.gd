class_name BiomeWeather
extends RefCounted

## Lightweight deterministic weather state machine per biome/layer.
## Produces smooth intensity transitions for sandstorm, blizzard, jungle spores/rain,
## and Submundo ash embers with zero per-frame allocations.

var kind: String = "none" # none | sandstorm | blizzard | spores_rain | ash_embers
var intensity: float = 0.0
var _forced_kind: String = ""
var _forced_intensity: float = -1.0


func force_weather_for_test(p_kind: String, p_intensity: float) -> void:
	_forced_kind = p_kind
	_forced_intensity = clampf(p_intensity, 0.0, 1.0)
	kind = p_kind
	intensity = _forced_intensity


func clear_forced_weather() -> void:
	_forced_kind = ""
	_forced_intensity = -1.0


func step(
	dt: float,
	world_time: float,
	seed_val: int,
	biome_family: String,
	layer_id: String,
	depth_tiles: float,
	active_body: String
) -> Dictionary:
	if _forced_intensity >= 0.0:
		kind = _forced_kind
		intensity = _forced_intensity
		return {"kind": kind, "intensity": intensity}

	var target_kind: String = "none"
	var target_int: float = 0.0
	var phase: float = float(abs(seed_val * 37) % 1000) * 0.1

	if active_body == "planet":
		if layer_id == "hell":
			target_kind = "ash_embers"
			target_int = 0.65
		elif depth_tiles < 18.0:
			var cycle: float = 0.5 + 0.5 * sin(world_time * 0.035 + phase)
			var fade_depth: float = 1.0 - clampf((depth_tiles - 6.0) / 12.0, 0.0, 1.0)
			if biome_family == "desert":
				target_kind = "sandstorm"
				target_int = clampf((cycle - 0.35) * 1.4, 0.0, 0.85) * fade_depth
			elif biome_family == "snow":
				target_kind = "blizzard"
				target_int = clampf((cycle - 0.25) * 1.35, 0.0, 0.90) * fade_depth
			elif biome_family == "jungle":
				target_kind = "spores_rain"
				target_int = clampf((cycle - 0.40) * 1.25, 0.0, 0.70) * fade_depth

	if target_kind != kind and intensity < 0.03:
		kind = target_kind
	var goal: float = target_int if target_kind == kind else 0.0
	intensity = move_toward(intensity, goal, dt * 0.45)
	if intensity <= 0.01 and target_kind != "none":
		kind = target_kind
	return {"kind": kind, "intensity": intensity}
