class_name DataLoader
extends RefCounted

## Loads game definitions from res://data/*.json (and future user://mods/).

var blocks_by_id: Dictionary = {}
var blocks_by_code: Dictionary = {}
var items_by_id: Dictionary = {}
var recipes: Array = []
var biomes: Array = []
var classes: Array = []
var bosses: Array = []
var world_biomes_exp: Dictionary = {}
var loaded_mods: Array[Dictionary] = []


func load_all(mods_root: String = "user://mods") -> bool:
	blocks_by_id.clear()
	blocks_by_code.clear()
	items_by_id.clear()
	recipes.clear()
	biomes.clear()
	classes.clear()
	bosses.clear()
	world_biomes_exp.clear()
	loaded_mods.clear()

	var blocks_data: Variant = _read_json("res://data/blocks.json")
	if typeof(blocks_data) != TYPE_DICTIONARY or not blocks_data.has("blocks"):
		push_error("DataLoader: failed to load blocks.json")
		return false
	for b in blocks_data["blocks"]:
		var bid: int = int(b.get("id", 0))
		var bcode: String = str(b.get("code", ""))
		blocks_by_id[bid] = b
		blocks_by_code[bcode] = b

	var items_data: Variant = _read_json("res://data/items.json")
	if typeof(items_data) != TYPE_DICTIONARY or not items_data.has("items"):
		push_error("DataLoader: failed to load items.json")
		return false
	for it in items_data["items"]:
		var norm_it: Dictionary = ItemRegistry.normalize_item(it)
		items_by_id[str(norm_it.get("id", ""))] = norm_it

	var recipes_data: Variant = _read_json("res://data/recipes.json")
	if typeof(recipes_data) == TYPE_DICTIONARY and recipes_data.has("recipes"):
		recipes = recipes_data["recipes"]

	var biomes_data: Variant = _read_json("res://data/biomes.json")
	if typeof(biomes_data) == TYPE_DICTIONARY and biomes_data.has("biomes"):
		biomes = biomes_data["biomes"]

	var classes_data: Variant = _read_json("res://data/classes.json")
	if typeof(classes_data) == TYPE_DICTIONARY and classes_data.has("classes"):
		classes = classes_data["classes"]

	var bosses_data: Variant = _read_json("res://data/bosses.json")
	if typeof(bosses_data) == TYPE_DICTIONARY and bosses_data.has("bosses"):
		bosses = bosses_data["bosses"]

	var exp_data: Variant = _read_json("res://data/world_biomes_exp.json")
	if typeof(exp_data) == TYPE_DICTIONARY:
		world_biomes_exp = exp_data

	load_mods(mods_root)
	return not blocks_by_id.is_empty() and not items_by_id.is_empty()


func load_mods(mods_root: String = "user://mods") -> int:
	var abs_root: String = ProjectSettings.globalize_path(mods_root)
	var da: DirAccess = DirAccess.open(abs_root)
	if da == null:
		return 0
	var count: int = 0
	da.list_dir_begin()
	var entry: String = da.get_next()
	while not entry.is_empty():
		if da.current_is_dir() and not entry.begins_with("."):
			var mod_dir: String = abs_root.path_join(entry)
			var meta: Dictionary = {"id": entry, "name": entry, "version": "1.0.0"}
			var meta_path: String = mod_dir.path_join("mod.json")
			if FileAccess.file_exists(meta_path):
				var mp: Variant = _read_json(meta_path, true)
				if typeof(mp) == TYPE_DICTIONARY:
					for k in (mp as Dictionary).keys():
						meta[k] = (mp as Dictionary)[k]
			_merge_mod_dir(mod_dir)
			loaded_mods.append(meta)
			count += 1
		entry = da.get_next()
	da.list_dir_end()
	return count


func _merge_mod_dir(mod_dir: String) -> void:
	var b_path: String = mod_dir.path_join("blocks.json")
	if FileAccess.file_exists(b_path):
		var bd: Variant = _read_json(b_path, true)
		if typeof(bd) == TYPE_DICTIONARY and (bd as Dictionary).has("blocks"):
			for b in (bd as Dictionary)["blocks"]:
				var bid: int = int(b.get("id", 0))
				var bcode: String = str(b.get("code", ""))
				blocks_by_id[bid] = b
				blocks_by_code[bcode] = b

	var i_path: String = mod_dir.path_join("items.json")
	if FileAccess.file_exists(i_path):
		var idata: Variant = _read_json(i_path, true)
		if typeof(idata) == TYPE_DICTIONARY and (idata as Dictionary).has("items"):
			for it in (idata as Dictionary)["items"]:
				var norm_mod_it: Dictionary = ItemRegistry.normalize_item(it)
				items_by_id[str(norm_mod_it.get("id", ""))] = norm_mod_it

	var r_path: String = mod_dir.path_join("recipes.json")
	if FileAccess.file_exists(r_path):
		var rd: Variant = _read_json(r_path, true)
		if typeof(rd) == TYPE_DICTIONARY and (rd as Dictionary).has("recipes"):
			for r in (rd as Dictionary)["recipes"]:
				recipes.append(r)

	var bo_path: String = mod_dir.path_join("bosses.json")
	if FileAccess.file_exists(bo_path):
		var bod: Variant = _read_json(bo_path, true)
		if typeof(bod) == TYPE_DICTIONARY and (bod as Dictionary).has("bosses"):
			for bo in (bod as Dictionary)["bosses"]:
				bosses.append(bo)


func get_block(block_id: int) -> Dictionary:
	return blocks_by_id.get(block_id, blocks_by_id.get(0, {}))


func get_block_id(code: String) -> int:
	if blocks_by_code.has(code):
		return int(blocks_by_code[code].get("id", 0))
	return 0


func get_item(item_id: String) -> Dictionary:
	return items_by_id.get(item_id, {})


func register_item(raw_def: Dictionary) -> Dictionary:
	var norm: Dictionary = ItemRegistry.normalize_item(raw_def)
	var item_id: String = str(norm.get("id", ""))
	if not item_id.is_empty():
		items_by_id[item_id] = norm
	return norm


func get_item_max_stack(item_id: String) -> int:
	if not items_by_id.has(item_id):
		return 99
	var it: Dictionary = items_by_id[item_id]
	if it.has("max_stack"):
		return maxi(1, int(it["max_stack"]))
	var kind: String = str(it.get("kind", ""))
	if kind == "tool" or kind == "weapon":
		return 1
	return 99


func get_block_station(block_id: int) -> String:
	if not blocks_by_id.has(block_id):
		return ""
	return str(blocks_by_id[block_id].get("station", ""))


func get_recipe_by_id(recipe_id: String) -> Dictionary:
	for r_val in recipes:
		var r: Dictionary = r_val
		if str(r.get("id", "")) == recipe_id:
			return r
	return {}


func is_block_solid(block_id: int) -> bool:
	if not blocks_by_id.has(block_id):
		return false
	return bool(blocks_by_id[block_id].get("solid", false))


func is_block_wall(block_id: int) -> bool:
	if not blocks_by_id.has(block_id):
		return false
	return bool(blocks_by_id[block_id].get("is_wall", false))


func is_block_platform(block_id: int) -> bool:
	if not blocks_by_id.has(block_id):
		return false
	return bool(blocks_by_id[block_id].get("is_platform", false))


func is_block_ladder(block_id: int) -> bool:
	if not blocks_by_id.has(block_id):
		return false
	return bool(blocks_by_id[block_id].get("is_ladder", false))


func _read_json(res_path: String, optional_missing: bool = false) -> Variant:
	var path: String = res_path
	if not FileAccess.file_exists(path):
		path = ProjectSettings.globalize_path(res_path)
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		if not optional_missing:
			push_error("DataLoader: cannot open %s" % res_path)
		return null
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null:
		push_error("DataLoader: invalid JSON in %s" % res_path)
	return parsed
