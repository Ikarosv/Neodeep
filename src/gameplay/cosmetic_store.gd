class_name CosmeticStore
extends RefCounted

## Non-P2W cosmetic catalog (capes, decorative auras, peaceful pets; zero combat stats).

var cosmetics: Array[Dictionary] = []
var by_id: Dictionary = {}


func load_catalog() -> bool:
	cosmetics.clear()
	by_id.clear()
	var path: String = "res://data/cosmetics.json"
	if not FileAccess.file_exists(path):
		path = ProjectSettings.globalize_path(path)
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY or not (parsed as Dictionary).has("cosmetics"):
		return false
	for c_val in (parsed as Dictionary)["cosmetics"]:
		var c: Dictionary = c_val
		cosmetics.append(c)
		by_id[str(c.get("id", ""))] = c
	return not cosmetics.is_empty()


func is_unlocked(cid: String, settings: SettingsManager) -> bool:
	if settings == null or not by_id.has(cid):
		return false
	var c: Dictionary = by_id[cid]
	if int(c.get("cost", 0)) <= 0:
		return true
	return cid in settings.unlocked_cosmetics


func unlock(cid: String, settings: SettingsManager) -> bool:
	if settings == null or not by_id.has(cid):
		return false
	if is_unlocked(cid, settings):
		return true
	var cost: int = int(by_id[cid].get("cost", 0))
	if settings.cosmetic_shards < cost:
		return false
	settings.cosmetic_shards -= cost
	settings.unlocked_cosmetics.append(cid)
	return true


func toggle_equip(cid: String, settings: SettingsManager) -> bool:
	if settings == null or not by_id.has(cid) or not is_unlocked(cid, settings):
		return false
	var slot: String = str(by_id[cid].get("slot", "cape"))
	if str(settings.equipped_cosmetics.get(slot, "")) == cid:
		settings.equipped_cosmetics[slot] = ""
	else:
		settings.equipped_cosmetics[slot] = cid
	return true
