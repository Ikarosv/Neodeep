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


func load_all() -> bool:
	blocks_by_id.clear()
	blocks_by_code.clear()
	items_by_id.clear()
	recipes.clear()
	biomes.clear()
	classes.clear()
	bosses.clear()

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
		items_by_id[str(it.get("id", ""))] = it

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

	return not blocks_by_id.is_empty() and not items_by_id.is_empty()


func get_block(block_id: int) -> Dictionary:
	return blocks_by_id.get(block_id, blocks_by_id.get(0, {}))


func get_block_id(code: String) -> int:
	if blocks_by_code.has(code):
		return int(blocks_by_code[code].get("id", 0))
	return 0


func get_item(item_id: String) -> Dictionary:
	return items_by_id.get(item_id, {})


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


func _read_json(res_path: String) -> Variant:
	var path: String = res_path
	if not FileAccess.file_exists(path):
		path = ProjectSettings.globalize_path(res_path)
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("DataLoader: cannot open %s" % res_path)
		return null
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null:
		push_error("DataLoader: invalid JSON in %s" % res_path)
	return parsed
