class_name SettingsManager
extends RefCounted

## Persistent user settings (HUD numbers, screen shake, adaptive touch controls).

var show_resource_numbers: bool = true
var show_combat_numbers: bool = true
var pause_on_settings_sp: bool = true
var screen_shake: bool = true
var touch_controls_mode: String = "auto" # auto | on | off
var master_volume: float = 0.8
var cosmetic_shards: int = 120
var unlocked_cosmetics: Array[String] = ["cape_cyan"]
var equipped_cosmetics: Dictionary = {"cape": "", "aura": "", "pet": ""}


func to_dict() -> Dictionary:
	return {
		"show_resource_numbers": show_resource_numbers,
		"show_combat_numbers": show_combat_numbers,
		"pause_on_settings_sp": pause_on_settings_sp,
		"screen_shake": screen_shake,
		"touch_controls_mode": touch_controls_mode,
		"master_volume": master_volume,
		"cosmetic_shards": cosmetic_shards,
		"unlocked_cosmetics": unlocked_cosmetics.duplicate(),
		"equipped_cosmetics": equipped_cosmetics.duplicate()
	}


func from_dict(d: Dictionary) -> void:
	show_resource_numbers = bool(d.get("show_resource_numbers", true))
	show_combat_numbers = bool(d.get("show_combat_numbers", true))
	pause_on_settings_sp = bool(d.get("pause_on_settings_sp", true))
	screen_shake = bool(d.get("screen_shake", true))
	var mode: String = str(d.get("touch_controls_mode", "auto"))
	touch_controls_mode = mode if mode in ["auto", "on", "off"] else "auto"
	master_volume = clampf(float(d.get("master_volume", 0.8)), 0.0, 1.0)
	cosmetic_shards = maxi(0, int(d.get("cosmetic_shards", 120)))
	unlocked_cosmetics = ["cape_cyan"]
	var uc: Variant = d.get("unlocked_cosmetics", [])
	if typeof(uc) == TYPE_ARRAY:
		for item in uc:
			var s: String = str(item)
			if not (s in unlocked_cosmetics):
				unlocked_cosmetics.append(s)
	var eq: Variant = d.get("equipped_cosmetics", {})
	if typeof(eq) == TYPE_DICTIONARY:
		for sk in ["cape", "aura", "pet"]:
			equipped_cosmetics[sk] = str((eq as Dictionary).get(sk, ""))


func save_settings(path: String = "user://settings.json") -> bool:
	var abs_path: String = ProjectSettings.globalize_path(path)
	var f: FileAccess = FileAccess.open(abs_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict(), "\t"))
	f.close()
	return true


func load_settings(path: String = "user://settings.json") -> bool:
	var p: String = path
	if not FileAccess.file_exists(p):
		p = ProjectSettings.globalize_path(path)
	var f: FileAccess = FileAccess.open(p, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	from_dict(parsed as Dictionary)
	return true
