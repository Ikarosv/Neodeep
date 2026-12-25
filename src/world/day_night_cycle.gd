class_name DayNightCycle
extends RefCounted

## 24h day/night cycle with sky tinting and surface ambient light buckets.

const DAY_LENGTH_SEC: float = 480.0

var time_of_day: float = 8.0 / 24.0 # 0.0 = 00:00, 0.5 = 12:00
var _last_light_bucket: int = -1


func step(dt: float) -> bool:
	time_of_day = fposmod(time_of_day + dt / DAY_LENGTH_SEC, 1.0)
	var bucket: int = int(time_of_day * 48.0)
	if bucket != _last_light_bucket:
		_last_light_bucket = bucket
		return true
	return false


func sync_from_orbital(local_solar_time: float) -> bool:
	time_of_day = fposmod(local_solar_time, 1.0)
	var bucket: int = int(time_of_day * 48.0)
	if bucket != _last_light_bucket:
		_last_light_bucket = bucket
		return true
	return false


func get_hour() -> float:
	return time_of_day * 24.0


func is_night() -> bool:
	var h: float = get_hour()
	return h < 6.0 or h >= 19.5


func get_clock_string() -> String:
	var total_mins: int = int(time_of_day * 24.0 * 60.0) % 1440
	var hh: int = total_mins / 60
	var mm: int = total_mins % 60
	var period: String = "Noite" if is_night() else "Dia"
	return "%02d:%02d • %s" % [hh, mm, period]


func get_sky_color() -> Color:
	var h: float = get_hour()
	var day_sky: Color = Color(0.369, 0.620, 0.902, 1.0) # #5E9EE6
	var dawn_sky: Color = Color(0.86, 0.52, 0.38, 1.0)
	var night_sky: Color = Color(0.055, 0.065, 0.145, 1.0)

	if h >= 5.0 and h < 7.0:
		var t: float = (h - 5.0) / 2.0
		return night_sky.lerp(dawn_sky, minf(1.0, t * 2.0)) if t < 0.5 else dawn_sky.lerp(day_sky, (t - 0.5) * 2.0)
	if h >= 7.0 and h < 17.5:
		return day_sky
	if h >= 17.5 and h < 20.0:
		var t: float = (h - 17.5) / 2.5
		return day_sky.lerp(dawn_sky, minf(1.0, t * 2.0)) if t < 0.5 else dawn_sky.lerp(night_sky, (t - 0.5) * 2.0)
	return night_sky


func get_ambient_sky_light() -> Color:
	var h: float = get_hour()
	var day_light: Color = Color(0.95, 0.97, 1.0, 1.0)
	var dusk_light: Color = Color(0.75, 0.55, 0.48, 1.0)
	var night_light: Color = Color(0.22, 0.25, 0.42, 1.0)

	if h >= 5.0 and h < 7.0:
		var t: float = (h - 5.0) / 2.0
		return night_light.lerp(dusk_light, minf(1.0, t * 2.0)) if t < 0.5 else dusk_light.lerp(day_light, (t - 0.5) * 2.0)
	if h >= 7.0 and h < 17.5:
		return day_light
	if h >= 17.5 and h < 20.0:
		var t: float = (h - 17.5) / 2.5
		return day_light.lerp(dusk_light, minf(1.0, t * 2.0)) if t < 0.5 else dusk_light.lerp(night_light, (t - 0.5) * 2.0)
	return night_light
