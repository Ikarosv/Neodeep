class_name CraftingSystem
extends RefCounted

## Data-driven crafting over /data/recipes.json with proximity station detection.

const TILE_SIZE: int = 16
const STATION_RANGE_TILES: int = 4


static func get_nearby_stations(player_pos: Vector2, chunk_mgr: ChunkManager, data_loader: DataLoader) -> Dictionary:
	var stations: Dictionary = {"hand": true}
	if chunk_mgr == null or data_loader == null:
		return stations
	var ptx: int = floori(player_pos.x / float(TILE_SIZE))
	var pty: int = floori(player_pos.y / float(TILE_SIZE))
	for ty in range(pty - STATION_RANGE_TILES, pty + STATION_RANGE_TILES + 1):
		for tx in range(ptx - STATION_RANGE_TILES, ptx + STATION_RANGE_TILES + 1):
			var bid: int = chunk_mgr.get_block_at(tx, ty)
			if bid <= 0:
				continue
			var st: String = data_loader.get_block_station(bid)
			if not st.is_empty():
				stations[st] = true
	return stations


static func can_craft(recipe: Dictionary, player: PlayerEntity, nearby_stations: Dictionary, data_loader: DataLoader) -> bool:
	if recipe.is_empty() or player == null or data_loader == null:
		return false
	var req_station: String = str(recipe.get("station", "hand"))
	if not nearby_stations.has(req_station):
		return false
	var ingredients: Array = recipe.get("ingredients", [])
	if not player.inventory.has_items(ingredients):
		return false
	var out_id: String = str(recipe.get("output", ""))
	var out_amt: int = int(recipe.get("amount", 1))
	return player.inventory.can_add_item(out_id, out_amt, data_loader)


static func get_available_recipes(player: PlayerEntity, chunk_mgr: ChunkManager, data_loader: DataLoader) -> Array[Dictionary]:
	var craftable: Array[Dictionary] = []
	var missing_mats: Array[Dictionary] = []
	if player == null or data_loader == null:
		return craftable
	var stations: Dictionary = get_nearby_stations(player.pos, chunk_mgr, data_loader)
	for r_val in data_loader.recipes:
		var r: Dictionary = r_val
		var req_station: String = str(r.get("station", "hand"))
		if not stations.has(req_station):
			continue
		var ok: bool = can_craft(r, player, stations, data_loader)
		var entry: Dictionary = {
			"recipe": r,
			"can_craft": ok
		}
		if ok:
			craftable.append(entry)
		else:
			missing_mats.append(entry)
	craftable.append_array(missing_mats)
	return craftable


static func craft_recipe(recipe_id: String, player: PlayerEntity, chunk_mgr: ChunkManager, data_loader: DataLoader) -> bool:
	if player == null or data_loader == null:
		return false
	var recipe: Dictionary = data_loader.get_recipe_by_id(recipe_id)
	if recipe.is_empty():
		return false
	var stations: Dictionary = get_nearby_stations(player.pos, chunk_mgr, data_loader)
	if not can_craft(recipe, player, stations, data_loader):
		return false
	var ingredients: Array = recipe.get("ingredients", [])
	for ing_val in ingredients:
		var ing: Dictionary = ing_val
		if not player.inventory.remove_item(str(ing.get("item", "")), int(ing.get("amount", 0))):
			return false
	var out_id: String = str(recipe.get("output", ""))
	var out_amt: int = int(recipe.get("amount", 1))
	var leftover: int = player.inventory.add_item(out_id, out_amt, data_loader)
	return leftover == 0
