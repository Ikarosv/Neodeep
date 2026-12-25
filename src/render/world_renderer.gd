class_name WorldRenderer
extends Node2D

## Code-first 2D renderer: TileMapLayers, RGB tile lighting, drops, enemies, boss & players.

const TILE_SIZE: int = 16
const RENDER_MARGIN_PX: float = 192.0
const DEFAULT_VIEW_HALF: Vector2 = Vector2(640.0, 380.0)
const BREAK_STAGE_NAMES: Array[String] = ["iniciando", "iniciando_medio", "meio", "quase_quebrando"]

var data_loader: DataLoader
var wall_layer: TileMapLayer
var block_layer: TileMapLayer
var light_overlay: Node2D
var tree_overlay: Node2D
var entity_overlay: Node2D

var _player_tex: Texture2D
var _viajante_tex: Texture2D
var _viajante_meta: Dictionary = {}
var _viajante_climb_tex: Texture2D
var _viajante_climb_meta: Dictionary = {}
var _viajante_parry_tex: Texture2D
var _viajante_parry_meta: Dictionary = {}
var _viajante_weapon_sheets: Dictionary = {} # style -> {tex, meta}
var _weapon_sheets: Dictionary = {} # item_id -> {tex, meta}
var _vfx_sheets: Dictionary = {} # vfx_id -> {tex, meta}
var _ironroot_tex: Texture2D
var _ironroot_meta: Dictionary = {}
var _ironroot_p2_tex: Texture2D
var _ironroot_p2_meta: Dictionary = {}
var _ironroot_skills_tex: Texture2D
var _ironroot_skills_meta: Dictionary = {}
var _tiles_tex: Texture2D
var _autotile_atlases: Dictionary = {} # block_code -> ImageTexture (256x64)
var _autotile_source_by_block_id: Dictionary = {} # block_id -> int tileset source id
var _wall_atlases: Dictionary = {} # wall_code -> ImageTexture (64x32)
var _wall_source_by_block_id: Dictionary = {} # wall_id -> int tileset source id
var _tree_trunks_tex: Texture2D
var _tree_trunks_meta: Dictionary = {}
var _tree_crowns_tex: Texture2D
var _tree_crowns_meta: Dictionary = {}
var _wood_block_id: int = -1
var _leaves_block_id: int = -1
var _grass_block_id: int = -1
var _stations_tex: Texture2D
var _stations_meta: Dictionary = {}
var _station_src_by_block_id: Dictionary = {} # block_id -> Rect2
var _station_anchor: Vector2 = Vector2(16.0, 32.0)
var _slime_tex: Texture2D
var _slime_meta: Dictionary = {}
var _wraith_tex: Texture2D
var _wraith_meta: Dictionary = {}
var _bg_surface_tex: Texture2D
var _crack_tex: Texture2D
var _crack_meta: Dictionary = {}
var _items_tex: Texture2D
var _item_icons: Dictionary = {} # item_id -> Texture2D
var _grass_tufts_tex: Texture2D
var _equipped_tex: Texture2D
var _atlas_coords_by_id: Dictionary = {} # block_id -> Vector2i
var _rendered_chunks: Dictionary = {} # Vector2i -> bool
var _rendered_chunk_versions: Dictionary = {} # disp_cc -> ch.render_version
var _chunk_prop_cache: Dictionary = {} # Vector2i -> {trunks, branches, crowns, stations, tufts}
var _chunk_light_cache: Dictionary = {} # Vector2i -> {version, tex, img}
var _active_held_lights: Array[Dictionary] = []
var _held_light_dirty_chunks: Dictionary = {}
var _last_view_chunk_bounds: Rect2i = Rect2i(999999, 999999, 0, 0)

var _chunk_mgr: ChunkManager
var _players: Dictionary = {}
var _cursor_tile: Vector2i = Vector2i.ZERO
var _cursor_valid: bool = false
var _camera_pos: Vector2 = Vector2.ZERO


func setup(p_data: DataLoader) -> void:
	data_loader = p_data
	_player_tex = ArtLoader.load_texture("res://assets/player.png")
	_viajante_tex = ArtLoader.load_texture("res://assets/characters/viajante/viajante_spritesheet.png")
	var meta_val: Variant = _load_json("res://assets/characters/viajante/viajante_spritesheet.json")
	if typeof(meta_val) == TYPE_DICTIONARY:
		_viajante_meta = meta_val
	_viajante_climb_tex = ArtLoader.load_texture("res://assets/characters/viajante/viajante_climb_spritesheet.png")
	var cl_val: Variant = _load_json("res://assets/characters/viajante/viajante_climb_spritesheet.json")
	if typeof(cl_val) == TYPE_DICTIONARY:
		_viajante_climb_meta = cl_val
	_viajante_parry_tex = ArtLoader.load_texture("res://assets/characters/viajante/viajante_parry_spritesheet.png")
	var pr_val: Variant = _load_json("res://assets/characters/viajante/viajante_parry_spritesheet.json")
	if typeof(pr_val) == TYPE_DICTIONARY:
		_viajante_parry_meta = pr_val
	_viajante_weapon_sheets.clear()
	for w_style_name in ["sword", "bow", "dagger", "cast", "lyre", "throw"]:
		var ws_tex: Texture2D = ArtLoader.load_texture("res://assets/characters/viajante/viajante_%s_spritesheet.png" % w_style_name)
		var ws_meta: Variant = _load_json("res://assets/characters/viajante/viajante_%s_spritesheet.json" % w_style_name)
		if ws_tex != null and typeof(ws_meta) == TYPE_DICTIONARY:
			_viajante_weapon_sheets[w_style_name] = {"tex": ws_tex, "meta": ws_meta}
	_vfx_sheets.clear()
	for vfx_id in ["wood_arrow", "spark_bolt", "dagger_bleed_vfx", "heal_sanctuary", "rune_wisp", "sonic_wave", "wood_turret", "wood_turret_pebble", "rune_wisp_despawn", "acid_puddle", "wood_turret_dismantle", "parry_spark"]:
		var v_tex: Texture2D = ArtLoader.load_texture("res://assets/vfx/%s_spritesheet.png" % vfx_id)
		var v_meta: Variant = _load_json("res://assets/vfx/%s_spritesheet.json" % vfx_id)
		if v_tex != null and typeof(v_meta) == TYPE_DICTIONARY:
			_vfx_sheets[vfx_id] = {"tex": v_tex, "meta": v_meta}
	_ironroot_tex = ArtLoader.load_texture("res://assets/bosses/ironroot_warden/ironroot_warden_spritesheet.png")
	var ir_val: Variant = _load_json("res://assets/bosses/ironroot_warden/ironroot_warden_spritesheet.json")
	if typeof(ir_val) == TYPE_DICTIONARY:
		_ironroot_meta = ir_val
	_ironroot_p2_tex = ArtLoader.load_texture("res://assets/bosses/ironroot_warden/ironroot_warden_phase2_spritesheet.png")
	var ir_p2_val: Variant = _load_json("res://assets/bosses/ironroot_warden/ironroot_warden_phase2_spritesheet.json")
	if typeof(ir_p2_val) == TYPE_DICTIONARY:
		_ironroot_p2_meta = ir_p2_val
	_ironroot_skills_tex = ArtLoader.load_texture("res://assets/bosses/ironroot_warden/ironroot_skills_spritesheet.png")
	var ir_sk_val: Variant = _load_json("res://assets/bosses/ironroot_warden/ironroot_skills_spritesheet.json")
	if typeof(ir_sk_val) == TYPE_DICTIONARY:
		_ironroot_skills_meta = ir_sk_val
	_tiles_tex = ArtLoader.load_texture("res://assets/tileset.png")
	_autotile_atlases.clear()
	_wall_atlases.clear()
	for at_def in [
		{"code": "dirt", "path": "res://assets/tiles/dirt_variations.png", "json": "res://assets/tiles/dirt_variations.json", "preserve_top": false},
		{"code": "stone", "path": "res://assets/tiles/stone_variations.png", "json": "res://assets/tiles/stone_variations.json", "preserve_top": false},
		{"code": "grass", "path": "res://assets/tiles/grass_variations.png", "json": "res://assets/tiles/grass_variations.json", "preserve_top": false},
		{"code": "deepstone", "path": "res://assets/tiles/deepstone_variations.png", "json": "res://assets/tiles/deepstone_variations.json", "preserve_top": false},
		{"code": "copper_ore", "path": "res://assets/tiles/copper_ore_variations.png", "json": "res://assets/tiles/copper_ore_variations.json", "preserve_top": false},
		{"code": "iron_ore", "path": "res://assets/tiles/iron_ore_variations.png", "json": "res://assets/tiles/iron_ore_variations.json", "preserve_top": false},
		{"code": "neo_crystal", "path": "res://assets/tiles/neo_crystal_variations.png", "json": "res://assets/tiles/neo_crystal_variations.json", "preserve_top": false}
	]:
		var at_tex: Texture2D = ArtLoader.load_texture(str(at_def["path"]))
		var preserve_top: bool = bool(at_def["preserve_top"])
		var at_meta_val: Variant = _load_json(str(at_def["json"]))
		if typeof(at_meta_val) == TYPE_DICTIONARY:
			preserve_top = bool((at_meta_val as Dictionary).get("topTransparent", preserve_top))
		if at_tex != null:
			var baked: ImageTexture = ArtLoader.build_organic_autotile_atlas(at_tex, preserve_top)
			if baked != null:
				_autotile_atlases[str(at_def["code"])] = baked
	for w_def in [
		{"wall_code": "dirt_wall", "path": "res://assets/tiles/dirt_wall_variations.png"},
		{"wall_code": "stone_wall", "path": "res://assets/tiles/stone_wall_variations.png"}
	]:
		var w_tex: Texture2D = ArtLoader.load_texture(str(w_def["path"]))
		if w_tex != null:
			_wall_atlases[str(w_def["wall_code"])] = w_tex
	_grass_tufts_tex = _build_procedural_grass_tufts()
	_item_icons.clear()
	var icon_ids: Array = ["dirt", "stone", "wood_planks", "wood_log", "deepstone", "copper_ore", "iron_ore", "neo_crystal", "copper_bar", "iron_bar", "minor_hp_potion", "energy_elixir"]
	var manifest_val: Variant = _load_json("res://assets/items/resource_icons_manifest.json")
	if typeof(manifest_val) == TYPE_DICTIONARY and (manifest_val as Dictionary).has("items"):
		icon_ids = (manifest_val as Dictionary)["items"]
	for iid_val in icon_ids:
		var iid: String = str(iid_val)
		var ipath: String = "res://assets/items/%s.png" % iid
		if ResourceLoader.exists(ipath) or FileAccess.file_exists(ipath) or FileAccess.file_exists(ProjectSettings.globalize_path(ipath)):
			var itex: Texture2D = ArtLoader.load_texture(ipath)
			if itex != null:
				_item_icons[iid] = itex
	_tree_trunks_tex = ArtLoader.load_texture("res://assets/tiles/tree_oak_trunks_spritesheet.png")
	var tt_val: Variant = _load_json("res://assets/tiles/tree_oak_trunks_spritesheet.json")
	if typeof(tt_val) == TYPE_DICTIONARY:
		_tree_trunks_meta = tt_val
	_tree_crowns_tex = ArtLoader.load_texture("res://assets/tiles/tree_oak_crowns_spritesheet.png")
	var tc_val: Variant = _load_json("res://assets/tiles/tree_oak_crowns_spritesheet.json")
	if typeof(tc_val) == TYPE_DICTIONARY:
		_tree_crowns_meta = tc_val
	if data_loader != null:
		_wood_block_id = data_loader.get_block_id("wood")
		_leaves_block_id = data_loader.get_block_id("leaves")
		_grass_block_id = data_loader.get_block_id("grass")
	_stations_tex = ArtLoader.load_texture("res://assets/tiles/surface_stations_spritesheet.png")
	var st_val: Variant = _load_json("res://assets/tiles/surface_stations_spritesheet.json")
	_station_src_by_block_id.clear()
	if typeof(st_val) == TYPE_DICTIONARY:
		_stations_meta = st_val
		var st_anc: Dictionary = _stations_meta.get("anchor", {"x": 16.0, "y": 32.0})
		_station_anchor = Vector2(float(st_anc.get("x", 16.0)), float(st_anc.get("y", 32.0)))
		var st_props: Dictionary = _stations_meta.get("props", {})
		if data_loader != null:
			for p_code in st_props.keys():
				var bid_st: int = data_loader.get_block_id(str(p_code))
				if bid_st > 0 and typeof(st_props[p_code]) == TYPE_DICTIONARY:
					var pd: Dictionary = st_props[p_code]
					_station_src_by_block_id[bid_st] = Rect2(
						float(pd.get("x", 0)),
						float(pd.get("y", 0)),
						float(pd.get("w", 32)),
						float(pd.get("h", 32))
					)
	_slime_tex = ArtLoader.load_texture("res://assets/enemies/slime_voltaic_spritesheet.png")
	var sl_val: Variant = _load_json("res://assets/enemies/slime_voltaic_spritesheet.json")
	if typeof(sl_val) == TYPE_DICTIONARY:
		_slime_meta = sl_val
	_wraith_tex = ArtLoader.load_texture("res://assets/enemies/cavern_wraith_spritesheet.png")
	var wr_val: Variant = _load_json("res://assets/enemies/cavern_wraith_spritesheet.json")
	if typeof(wr_val) == TYPE_DICTIONARY:
		_wraith_meta = wr_val
	_bg_surface_tex = ArtLoader.load_texture("res://assets/backgrounds/bg_surface_parallax.png")
	_crack_meta.clear()
	var crack_sheet_res: String = "res://assets/vfx/block_crack_overlay_spritesheet.png"
	var crack_json_res: String = "res://assets/vfx/block_crack_overlay_spritesheet.json"
	if FileAccess.file_exists(crack_sheet_res) or FileAccess.file_exists(ProjectSettings.globalize_path(crack_sheet_res)):
		_crack_tex = ArtLoader.load_texture(crack_sheet_res)
		var cm_val: Variant = _load_json(crack_json_res)
		if typeof(cm_val) == TYPE_DICTIONARY:
			_crack_meta = cm_val
	if _crack_tex == null:
		var crack_res: String = "res://assets/vfx/block_cracks.png"
		if FileAccess.file_exists(crack_res) or FileAccess.file_exists(ProjectSettings.globalize_path(crack_res)):
			_crack_tex = ArtLoader.load_texture(crack_res)
	if _crack_tex == null:
		_crack_tex = _build_procedural_crack_atlas()
	_items_tex = ArtLoader.load_texture("res://assets/items.png")
	_equipped_tex = ArtLoader.load_texture("res://assets/equipped_items.png")
	_load_weapon_sheets()
	_build_layers()


func _load_weapon_sheets() -> void:
	_weapon_sheets.clear()
	if data_loader == null:
		return
	for item_id_val in data_loader.items_by_id.keys():
		var item_id: String = str(item_id_val)
		var png_res: String = "res://assets/weapons/%s_spritesheet.png" % item_id
		var json_res: String = "res://assets/weapons/%s_spritesheet.json" % item_id
		if FileAccess.file_exists(ProjectSettings.globalize_path(png_res)) and FileAccess.file_exists(ProjectSettings.globalize_path(json_res)):
			var w_tex: Texture2D = ArtLoader.load_texture(png_res)
			var w_meta: Variant = _load_json(json_res)
			if w_tex != null and typeof(w_meta) == TYPE_DICTIONARY:
				_weapon_sheets[item_id] = {"tex": w_tex, "meta": w_meta}


func _load_json(res_path: String) -> Variant:
	var path: String = res_path
	if not FileAccess.file_exists(path):
		path = ProjectSettings.globalize_path(res_path)
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var text: String = file.get_as_text()
	file.close()
	return JSON.parse_string(text)


func _build_layers() -> void:
	var tileset: TileSet = TileSet.new()
	tileset.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)

	if _tiles_tex != null:
		var atlas: TileSetAtlasSource = TileSetAtlasSource.new()
		atlas.texture = _tiles_tex
		atlas.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
		for bid in data_loader.blocks_by_id.keys():
			var bdef: Dictionary = data_loader.blocks_by_id[bid]
			var ac: Variant = bdef.get("atlas_coords", null)
			if typeof(ac) == TYPE_ARRAY and ac.size() == 2:
				var coord: Vector2i = Vector2i(int(ac[0]), int(ac[1]))
				if not atlas.has_tile(coord):
					atlas.create_tile(coord)
				_atlas_coords_by_id[int(bid)] = coord
		tileset.add_source(atlas, 0)

	_autotile_source_by_block_id.clear()
	var at_source_map: Array = [
		{"code": "dirt", "source_id": 1},
		{"code": "stone", "source_id": 2},
		{"code": "grass", "source_id": 3},
		{"code": "deepstone", "source_id": 6},
		{"code": "copper_ore", "source_id": 7},
		{"code": "iron_ore", "source_id": 8},
		{"code": "neo_crystal", "source_id": 9}
	]
	for entry in at_source_map:
		var bcode: String = str(entry["code"])
		var src_id: int = int(entry["source_id"])
		if _autotile_atlases.has(bcode):
			var bid: int = data_loader.get_block_id(bcode)
			if bid > 0:
				var at_src: TileSetAtlasSource = TileSetAtlasSource.new()
				at_src.texture = _autotile_atlases[bcode] as Texture2D
				at_src.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
				for v in range(4):
					for m in range(16):
						at_src.create_tile(Vector2i(m, v))
				tileset.add_source(at_src, src_id)
				_autotile_source_by_block_id[bid] = src_id

	_wall_source_by_block_id.clear()
	var wall_source_map: Array = [
		{"code": "dirt_wall", "source_id": 4},
		{"code": "stone_wall", "source_id": 5}
	]
	for entry in wall_source_map:
		var wcode: String = str(entry["code"])
		var wsrc_id: int = int(entry["source_id"])
		if _wall_atlases.has(wcode):
			var wid: int = data_loader.get_block_id(wcode)
			if wid > 0:
				var w_src: TileSetAtlasSource = TileSetAtlasSource.new()
				w_src.texture = _wall_atlases[wcode] as Texture2D
				w_src.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
				for v in range(4):
					w_src.create_tile(Vector2i(v, 0))
				tileset.add_source(w_src, wsrc_id)
				_wall_source_by_block_id[wid] = wsrc_id

	# Unified organic 16-mask autotile atlases for all 13 experimental blocks (IDs 28..40)
	# Derived from the luminance/granulation of approved grass/dirt/stone variation sprites!
	var ref_grass_img: Image = _load_rgba_image("res://assets/tiles/grass_variations.png")
	var ref_dirt_img: Image = _load_rgba_image("res://assets/tiles/dirt_variations.png")
	var ref_stone_img: Image = _load_rgba_image("res://assets/tiles/stone_variations.png")
	var exp_codes: Array[String] = [
		"sand", "sandstone", "snow", "ice", "jungle_grass", "mud",
		"cloud", "sky_stone", "volcanic_stone", "magma_block",
		"lunar_regolith", "lunar_basalt", "lunar_ore", "core_barrier"
	]
	for i in range(exp_codes.size()):
		var bcode_e: String = exp_codes[i]
		var bid_e: int = data_loader.get_block_id(bcode_e)
		if bid_e <= 0:
			continue
		var var_img: Image = _build_exp_block_variations(bcode_e, i, ref_grass_img, ref_dirt_img, ref_stone_img)
		var var_tex: ImageTexture = ImageTexture.create_from_image(var_img)
		var baked_e: ImageTexture = ArtLoader.build_organic_autotile_atlas(var_tex, false)
		if baked_e == null:
			continue
		_autotile_atlases[bcode_e] = baked_e
		var src_id_e: int = 10 + i
		var at_src_e: TileSetAtlasSource = TileSetAtlasSource.new()
		at_src_e.texture = baked_e
		at_src_e.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
		for v in range(4):
			for m in range(16):
				at_src_e.create_tile(Vector2i(m, v))
		tileset.add_source(at_src_e, src_id_e)
		_autotile_source_by_block_id[bid_e] = src_id_e

	wall_layer = TileMapLayer.new()
	wall_layer.name = "WallLayer"
	wall_layer.tile_set = tileset
	wall_layer.modulate = Color.WHITE
	add_child(wall_layer)

	block_layer = TileMapLayer.new()
	block_layer.name = "BlockLayer"
	block_layer.tile_set = tileset
	add_child(block_layer)

	tree_overlay = _TreeOverlayNode.new()
	tree_overlay.name = "TreeOverlay"
	add_child(tree_overlay)

	light_overlay = _LightOverlayNode.new()
	light_overlay.name = "LightOverlay"
	add_child(light_overlay)

	entity_overlay = _EntityOverlayNode.new()
	entity_overlay.name = "EntityOverlay"
	entity_overlay.crack_tex = _crack_tex
	entity_overlay.crack_meta = _crack_meta
	add_child(entity_overlay)


static func _load_rgba_image(res_path: String) -> Image:
	var tex: Texture2D = ArtLoader.load_texture(res_path)
	if tex == null:
		return null
	var img: Image = tex.get_image()
	if img == null:
		return null
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img


static func _build_exp_block_variations(
	code: String,
	seed_idx: int,
	ref_grass: Image = null,
	ref_dirt: Image = null,
	ref_stone: Image = null
) -> Image:
	# Re-palettes the approved grass/dirt/stone variation textures so every biome shares
	# the exact same granulation, organic clumping, and pixel-art language (no boxy borders).
	var img: Image = Image.create(64, 16, false, Image.FORMAT_RGBA8)
	var palettes: Dictionary = {
		"sand": [Color("#C29E52"), Color("#E0C374"), Color("#F2DC9B")],
		"sandstone": [Color("#926434"), Color("#BC894E"), Color("#D6AA6E")],
		"snow": [Color("#BFD3E8"), Color("#E5F0FA"), Color("#FFFFFF")],
		"ice": [Color("#4B92C4"), Color("#78BEEB"), Color("#C2EBFF")],
		"jungle_grass": [Color("#1E592C"), Color("#2E853D"), Color("#56BD5A")],
		"mud": [Color("#4B3328"), Color("#6A4B3C"), Color("#856352")],
		"cloud": [Color("#B4C6DD"), Color("#DCE7F5"), Color("#F8FBFF")],
		"sky_stone": [Color("#576D86"), Color("#7A92AD"), Color("#A2BBD4")],
		"volcanic_stone": [Color("#21181D"), Color("#382B31"), Color("#55414A")],
		"magma_block": [Color("#9E1F0C"), Color("#E84D14"), Color("#FFD34A")],
		"lunar_regolith": [Color("#727884"), Color("#999FA9"), Color("#C4CBD4")],
		"lunar_basalt": [Color("#383C47"), Color("#525864"), Color("#727987")],
		"lunar_ore": [Color("#434955"), Color("#636A79"), Color("#A0E4FF")],
		"core_barrier": [Color("#140B14"), Color("#2E1420"), Color("#FF4018")]
	}
	var pal: Array = palettes.get(code, [Color.DARK_GRAY, Color.GRAY, Color.LIGHT_GRAY])
	var c_dark: Color = pal[0]
	var c_mid: Color = pal[1]
	var c_hi: Color = pal[2]
	var use_dirt_ref: bool = code in ["sand", "snow", "mud", "cloud", "lunar_regolith"]
	var ref_img: Image = ref_grass if code == "jungle_grass" else (ref_dirt if use_dirt_ref else ref_stone)
	var ref_w: int = ref_img.get_width() if ref_img != null else 0
	var ref_h: int = ref_img.get_height() if ref_img != null else 0

	for v in range(4):
		var ox: int = v * 16
		for y in range(16):
			for x in range(16):
				var lum: float = 0.5
				var ref_col: Color = Color(0.5, 0.5, 0.5, 1.0)
				if ref_img != null and ref_w >= 16 and ref_h >= 16:
					var sx: int = (ox + x) % ref_w
					var sy: int = y % ref_h
					ref_col = ref_img.get_pixel(sx, sy)
					lum = ref_col.r * 0.299 + ref_col.g * 0.587 + ref_col.b * 0.114
				else:
					var h: int = ((x * 73856093) ^ (y * 19349663) ^ ((seed_idx + 1) * 83492791) ^ (v * 2654435761))
					lum = float(((h >> 16) ^ h) & 255) / 255.0

				var col: Color
				if code == "jungle_grass":
					# Keep exact organic grass blade silhouette of approved grass_variations.png
					var is_green_px: bool = (ref_col.g > ref_col.r * 1.12) and (ref_col.g > ref_col.b * 1.12)
					if is_green_px:
						var gt: float = clampf((lum - 0.18) / 0.55, 0.0, 1.0)
						col = c_dark.lerp(c_mid, gt * 1.4) if gt < 0.5 else c_mid.lerp(c_hi, (gt - 0.5) * 1.8)
					else:
						# Wet jungle mud under the grass cap
						var mt: float = clampf((lum - 0.10) / 0.45, 0.0, 1.0)
						col = Color("#4B3328").lerp(Color("#6A4B3C"), mt)
				elif code == "magma_block":
					if lum > 0.44:
						col = c_hi
					elif lum > 0.30:
						col = c_mid
					else:
						col = c_dark
				elif code == "lunar_ore":
					var ore_h: int = ((x * 73856093) ^ (y * 19349663) ^ (v * 2654435761)) & 31
					if ore_h <= 1 and y > 2 and y < 13 and x > 2 and x < 13:
						col = c_hi
					else:
						var bt: float = clampf((lum - 0.15) / 0.55, 0.0, 1.0)
						col = c_dark.lerp(c_mid, bt)
				else:
					var t: float = clampf((lum - 0.16) / 0.58, 0.0, 1.0)
					col = c_dark.lerp(c_mid, t * 2.0) if t < 0.5 else c_mid.lerp(c_hi, (t - 0.5) * 2.0)
				col.a = 1.0
				img.set_pixel(ox + x, y, col)
	return img


static func _build_procedural_grass_tufts() -> ImageTexture:
	var img: Image = Image.create(64, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c_dark: Color = Color(0.18, 0.44, 0.18, 1.0)
	var c_mid: Color = Color(0.30, 0.60, 0.23, 1.0)
	var c_hi: Color = Color(0.46, 0.76, 0.28, 1.0)
	# 4 x 16x8 deterministic organic grass blade variations seated on y=7
	var patterns: Array = [
		[Vector2i(2, 7), Vector2i(2, 6), Vector2i(3, 7), Vector2i(6, 7), Vector2i(6, 6), Vector2i(7, 5), Vector2i(11, 7), Vector2i(12, 6), Vector2i(13, 7)],
		[Vector2i(1, 7), Vector2i(4, 7), Vector2i(4, 6), Vector2i(5, 5), Vector2i(8, 7), Vector2i(9, 6), Vector2i(9, 7), Vector2i(13, 7), Vector2i(14, 6)],
		[Vector2i(3, 7), Vector2i(3, 6), Vector2i(4, 5), Vector2i(7, 7), Vector2i(10, 7), Vector2i(10, 6), Vector2i(11, 5), Vector2i(11, 4), Vector2i(14, 7)],
		[Vector2i(2, 7), Vector2i(5, 7), Vector2i(6, 6), Vector2i(8, 7), Vector2i(8, 6), Vector2i(12, 7), Vector2i(12, 6), Vector2i(13, 5)]
	]
	for v in range(4):
		var ox: int = v * 16
		for pt_val in patterns[v]:
			var pt: Vector2i = pt_val
			var col: Color = c_dark if pt.y == 7 else (c_mid if pt.y == 6 else c_hi)
			img.set_pixel(ox + pt.x, pt.y, col)
	return ImageTexture.create_from_image(img)


static func get_break_stage(ratio: float) -> int:
	if ratio <= 0.0:
		return -1
	if ratio < 0.25:
		return 0
	if ratio < 0.50:
		return 1
	if ratio < 0.75:
		return 2
	return 3


static func _build_procedural_crack_atlas() -> Texture2D:
	var img: Image = Image.create(64, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var col_deep: Color = Color(0.078, 0.063, 0.125, 0.88)   # #141020
	var col_core: Color = Color(0.039, 0.031, 0.063, 0.96)   # #0A0810
	var col_chip: Color = Color(0.863, 0.910, 0.973, 0.55)   # #DCE8F8

	# Stage 0: iniciando (small top-center hairline fracture)
	var s0: Array[Vector2i] = [
		Vector2i(7, 4), Vector2i(7, 5), Vector2i(8, 6), Vector2i(8, 7),
		Vector2i(7, 8), Vector2i(9, 7)
	]
	# Stage 1: iniciando_medio (branching mid cracks)
	var s1: Array[Vector2i] = s0.duplicate()
	s1.append_array([
		Vector2i(6, 3), Vector2i(6, 4), Vector2i(9, 6), Vector2i(10, 5),
		Vector2i(6, 8), Vector2i(5, 9), Vector2i(8, 9), Vector2i(9, 10),
		Vector2i(10, 8), Vector2i(11, 8)
	])
	# Stage 2: meio (deep network reaching edges)
	var s2: Array[Vector2i] = s1.duplicate()
	s2.append_array([
		Vector2i(5, 2), Vector2i(4, 1), Vector2i(11, 4), Vector2i(12, 3),
		Vector2i(4, 9), Vector2i(3, 10), Vector2i(2, 11), Vector2i(10, 11),
		Vector2i(11, 12), Vector2i(12, 7), Vector2i(13, 6), Vector2i(6, 11),
		Vector2i(6, 12), Vector2i(5, 13), Vector2i(8, 3), Vector2i(9, 2),
		Vector2i(4, 6), Vector2i(3, 6)
	])
	# Stage 3: quase_quebrando (shattered across entire block)
	var s3: Array[Vector2i] = s2.duplicate()
	s3.append_array([
		Vector2i(3, 1), Vector2i(13, 2), Vector2i(14, 1), Vector2i(1, 12),
		Vector2i(2, 13), Vector2i(12, 13), Vector2i(13, 14), Vector2i(14, 6),
		Vector2i(14, 7), Vector2i(2, 5), Vector2i(1, 5), Vector2i(4, 14),
		Vector2i(9, 1), Vector2i(10, 1), Vector2i(11, 10), Vector2i(12, 11),
		Vector2i(13, 11), Vector2i(3, 8), Vector2i(2, 8), Vector2i(1, 9),
		Vector2i(7, 13), Vector2i(8, 13), Vector2i(8, 14), Vector2i(7, 6),
		Vector2i(9, 8), Vector2i(7, 10), Vector2i(6, 6), Vector2i(10, 3)
	])

	var stages: Array = [s0, s1, s2, s3]
	for st_idx in range(4):
		var ox: int = st_idx * 16
		var pts: Array = stages[st_idx]
		for pt_val in pts:
			var pt: Vector2i = pt_val
			if pt.x >= 0 and pt.x < 16 and pt.y >= 0 and pt.y < 16:
				# Subtle chipped edge highlight just below-right of crack
				if pt.x + 1 < 16 and pt.y + 1 < 16:
					var ex: Color = img.get_pixel(ox + pt.x + 1, pt.y + 1)
					if ex.a <= 0.01:
						img.set_pixel(ox + pt.x + 1, pt.y + 1, col_chip)
				img.set_pixel(ox + pt.x, pt.y, col_deep)
				if st_idx >= 2 and pt.x >= 5 and pt.x <= 10 and pt.y >= 5 and pt.y <= 10:
					img.set_pixel(ox + pt.x, pt.y, col_core)
	return ImageTexture.create_from_image(img)


func clear_world() -> void:
	_rendered_chunks.clear()
	_rendered_chunk_versions.clear()
	_chunk_prop_cache.clear()
	_chunk_light_cache.clear()
	_last_view_chunk_bounds = Rect2i(999999, 999999, 0, 0)
	_chunk_mgr = null
	if wall_layer != null:
		wall_layer.clear()
	if block_layer != null:
		block_layer.clear()
	if tree_overlay != null:
		var to: _TreeOverlayNode = tree_overlay as _TreeOverlayNode
		to.prop_cache = _chunk_prop_cache
		to.queue_redraw()
	if light_overlay != null:
		var lo: _LightOverlayNode = light_overlay as _LightOverlayNode
		lo.light_cache = _chunk_light_cache
		lo.queue_redraw()
	if entity_overlay != null:
		entity_overlay.queue_redraw()


func sync_world(
	chunk_mgr: ChunkManager,
	players: Dictionary,
	drops: Dictionary,
	enemies: Dictionary,
	projectiles: Array,
	npcs: Array,
	drones: Array,
	cam_pos: Vector2,
	cursor_tile: Vector2i,
	cursor_valid: bool,
	cursor_can_mine: bool = true,
	allies: Array = [],
	zones: Array = [],
	mine_info: Dictionary = {},
	particles: Array = [],
	floating_texts: Array = [],
	cosmetics_info: Dictionary = {},
	death_effects: Array = [],
	view_rect: Rect2 = Rect2(),
	rocket_state: Dictionary = {},
	cursor_smart: bool = false
) -> void:
	_chunk_mgr = chunk_mgr
	_players = players
	_camera_pos = cam_pos
	_cursor_tile = cursor_tile
	_cursor_valid = cursor_valid

	var cull_rect: Rect2 = (
		view_rect.grow(RENDER_MARGIN_PX)
		if (view_rect.size.x > 0.0 and view_rect.size.y > 0.0)
		else Rect2(cam_pos - DEFAULT_VIEW_HALF, DEFAULT_VIEW_HALF * 2.0).grow(RENDER_MARGIN_PX)
	)
	var chunk_px: float = float(Chunk.SIZE * TILE_SIZE)
	var min_cx: int = floori(cull_rect.position.x / chunk_px)
	var max_cx: int = floori((cull_rect.position.x + cull_rect.size.x) / chunk_px)
	var min_cy: int = floori(cull_rect.position.y / chunk_px)
	var max_cy: int = floori((cull_rect.position.y + cull_rect.size.y) / chunk_px)
	var view_chunk_bounds: Rect2i = Rect2i(min_cx, min_cy, max_cx - min_cx + 1, max_cy - min_cy + 1)
	var bounds_changed: bool = (view_chunk_bounds != _last_view_chunk_bounds)
	if bounds_changed:
		_last_view_chunk_bounds = view_chunk_bounds
		_evict_distant_rendered_chunks(min_cx - 1, max_cx + 1, min_cy - 1, max_cy + 1)

	var props_dirty: bool = false
	var light_dirty: bool = false
	var painted_canon: Array[Chunk] = []
	if chunk_mgr != null:
		for cy in range(min_cy, max_cy + 1):
			for cx in range(min_cx, max_cx + 1):
				var disp_cc: Vector2i = Vector2i(cx, cy)
				var canon_cc: Vector2i = chunk_mgr.canonical_chunk(disp_cc)
				if not chunk_mgr.chunks.has(canon_cc):
					continue
				var ch: Chunk = chunk_mgr.chunks[canon_cc] as Chunk
				var repainted: bool = false
				var prev_ver: int = int(_rendered_chunk_versions.get(disp_cc, -1))
				if (not _rendered_chunks.has(disp_cc)) or prev_ver != ch.render_version:
					_paint_chunk_at(ch, disp_cc)
					_rebuild_chunk_props_at(ch, disp_cc)
					_rendered_chunks[disp_cc] = true
					_rendered_chunk_versions[disp_cc] = ch.render_version
					if ch.dirty_render:
						painted_canon.append(ch)
					props_dirty = true
					repainted = true
				if _sync_chunk_light_cache_at(ch, disp_cc, repainted, chunk_mgr):
					light_dirty = true
		for ch_done in painted_canon:
			ch_done.dirty_render = false

	if tree_overlay is _TreeOverlayNode:
		var to: _TreeOverlayNode = tree_overlay as _TreeOverlayNode
		to.cull_rect = cull_rect
		to.min_cx = min_cx
		to.max_cx = max_cx
		to.min_cy = min_cy
		to.max_cy = max_cy
		to.trunks_tex = _tree_trunks_tex
		to.crowns_tex = _tree_crowns_tex
		to.stations_tex = _stations_tex
		to.grass_tufts_tex = _grass_tufts_tex
		to.prop_cache = _chunk_prop_cache
		if props_dirty or bounds_changed:
			to.queue_redraw()

	_active_held_lights.clear()
	for p_val in players.values():
		var hl_spec: Dictionary = get_held_light_spec(p_val as PlayerEntity, data_loader)
		if not hl_spec.is_empty():
			_active_held_lights.append(hl_spec)

	if light_overlay is _LightOverlayNode:
		var lo: _LightOverlayNode = light_overlay as _LightOverlayNode
		lo.cull_rect = cull_rect
		lo.min_cx = min_cx
		lo.max_cx = max_cx
		lo.min_cy = min_cy
		lo.max_cy = max_cy
		lo.light_cache = _chunk_light_cache
		if light_dirty or bounds_changed:
			lo.queue_redraw()

	if entity_overlay is _EntityOverlayNode:
		var eo: _EntityOverlayNode = entity_overlay as _EntityOverlayNode
		eo.data_loader = data_loader
		eo.chunk_mgr = chunk_mgr
		eo.players = players
		eo.drops = drops
		eo.enemies = enemies
		eo.projectiles = projectiles
		eo.npcs = npcs
		eo.drones = drones
		eo.allies = allies
		eo.zones = zones
		eo.player_tex = _player_tex
		eo.slime_tex = _slime_tex
		eo.slime_meta = _slime_meta
		eo.wraith_tex = _wraith_tex
		eo.wraith_meta = _wraith_meta
		eo.viajante_tex = _viajante_tex
		eo.viajante_meta = _viajante_meta
		eo.viajante_climb_tex = _viajante_climb_tex
		eo.viajante_climb_meta = _viajante_climb_meta
		eo.viajante_parry_tex = _viajante_parry_tex
		eo.viajante_parry_meta = _viajante_parry_meta
		eo.viajante_weapon_sheets = _viajante_weapon_sheets
		eo.weapon_sheets = _weapon_sheets
		eo.vfx_sheets = _vfx_sheets
		eo.ironroot_tex = _ironroot_tex
		eo.ironroot_meta = _ironroot_meta
		eo.ironroot_p2_tex = _ironroot_p2_tex
		eo.ironroot_p2_meta = _ironroot_p2_meta
		eo.ironroot_skills_tex = _ironroot_skills_tex
		eo.ironroot_skills_meta = _ironroot_skills_meta
		eo.death_effects = death_effects
		eo.tiles_tex = _tiles_tex
		eo.crack_tex = _crack_tex
		eo.crack_meta = _crack_meta
		eo.items_tex = _items_tex
		eo.item_icons = _item_icons
		eo.equipped_tex = _equipped_tex
		eo.cursor_tile = cursor_tile
		eo.held_lights = _active_held_lights
		eo.cursor_valid = cursor_valid
		eo.cursor_can_mine = cursor_can_mine
		eo.mine_info = mine_info
		eo.particles = particles
		eo.floating_texts = floating_texts
		eo.cosmetics_info = cosmetics_info
		eo.rocket_state = rocket_state
		eo.cursor_smart = cursor_smart
		eo.cull_rect = cull_rect
		eo.queue_redraw()


func _evict_distant_rendered_chunks(keep_min_cx: int, keep_max_cx: int, keep_min_cy: int, keep_max_cy: int) -> void:
	var to_evict: Array[Vector2i] = []
	for cc_val in _rendered_chunks.keys():
		var cc: Vector2i = cc_val
		if cc.x < keep_min_cx or cc.x > keep_max_cx or cc.y < keep_min_cy or cc.y > keep_max_cy:
			to_evict.append(cc)
	for cc in to_evict:
		var base_wx: int = cc.x * Chunk.SIZE
		var base_wy: int = cc.y * Chunk.SIZE
		if wall_layer != null and block_layer != null:
			for ly in range(Chunk.SIZE):
				var wy: int = base_wy + ly
				for lx in range(Chunk.SIZE):
					var pt: Vector2i = Vector2i(base_wx + lx, wy)
					wall_layer.erase_cell(pt)
					block_layer.erase_cell(pt)
		_rendered_chunks.erase(cc)
		_rendered_chunk_versions.erase(cc)
		_chunk_prop_cache.erase(cc)
		_chunk_light_cache.erase(cc)


func _get_loaded_block_safe(wx: int, wy: int) -> int:
	if _chunk_mgr == null:
		return -1
	var cwx: int = _chunk_mgr.canonical_tile_x(wx)
	var cc: Vector2i = ChunkManager.world_to_chunk(cwx, wy)
	if not _chunk_mgr.chunks.has(cc):
		return -1
	var ch: Chunk = _chunk_mgr.chunks[cc] as Chunk
	var lc: Vector2i = ChunkManager.world_to_local(cwx, wy)
	return ch.get_block(lc.x, lc.y)


func _get_loaded_wall_safe(wx: int, wy: int) -> int:
	if _chunk_mgr == null:
		return -1
	var cwx: int = _chunk_mgr.canonical_tile_x(wx)
	var cc: Vector2i = ChunkManager.world_to_chunk(cwx, wy)
	if not _chunk_mgr.chunks.has(cc):
		return -1
	var ch: Chunk = _chunk_mgr.chunks[cc] as Chunk
	var lc: Vector2i = ChunkManager.world_to_local(cwx, wy)
	return ch.get_wall(lc.x, lc.y)


func _is_neighbor_solid_safe(wx: int, wy: int) -> bool:
	var nb: int = _get_loaded_block_safe(wx, wy)
	if nb == -1:
		return true
	return data_loader.is_block_solid(nb)


func _paint_chunk(chunk: Chunk) -> void:
	_paint_chunk_at(chunk, chunk.coords)


func _paint_chunk_at(chunk: Chunk, disp_cc: Vector2i) -> void:
	var base_wx: int = disp_cc.x * Chunk.SIZE
	var base_wy: int = disp_cc.y * Chunk.SIZE
	var seed_val: int = _chunk_mgr.world_gen.seed_value if (_chunk_mgr != null and _chunk_mgr.world_gen != null) else 0
	var use_modular_trees: bool = (_tree_trunks_tex != null and _tree_crowns_tex != null)
	for ly in range(Chunk.SIZE):
		for lx in range(Chunk.SIZE):
			var wx: int = base_wx + lx
			var wy: int = base_wy + ly
			var pos_t: Vector2i = Vector2i(wx, wy)
			var wid: int = chunk.get_wall(lx, ly)
			var bid: int = chunk.get_block(lx, ly)
			if wid > 0 and _wall_source_by_block_id.has(wid):
				var w_var: int = WorldGenerator.get_tile_variation(wx, wy, seed_val)
				wall_layer.set_cell(pos_t, int(_wall_source_by_block_id[wid]), Vector2i(w_var, 0))
			elif wid > 0 and _atlas_coords_by_id.has(wid):
				wall_layer.set_cell(pos_t, 0, _atlas_coords_by_id[wid])
			else:
				wall_layer.erase_cell(pos_t)

			if bid > 0 and _autotile_source_by_block_id.has(bid):
				var mask: int = 0
				if _is_neighbor_solid_safe(wx, wy - 1):
					mask |= 1
				if _is_neighbor_solid_safe(wx + 1, wy):
					mask |= 2
				if _is_neighbor_solid_safe(wx, wy + 1):
					mask |= 4
				if _is_neighbor_solid_safe(wx - 1, wy):
					mask |= 8
				var v: int = chunk.get_variant(lx, ly)
				block_layer.set_cell(pos_t, int(_autotile_source_by_block_id[bid]), Vector2i(mask, v))
			elif use_modular_trees and (bid == _wood_block_id or bid == _leaves_block_id):
				block_layer.erase_cell(pos_t)
			elif _stations_tex != null and _station_src_by_block_id.has(bid):
				block_layer.erase_cell(pos_t)
			elif bid >= 28 and bid <= 40 and _atlas_coords_by_id.has(bid):
				block_layer.set_cell(pos_t, 10, _atlas_coords_by_id[bid])
			elif bid > 0 and _atlas_coords_by_id.has(bid):
				block_layer.set_cell(pos_t, 0, _atlas_coords_by_id[bid])
			else:
				block_layer.erase_cell(pos_t)


func _rebuild_chunk_props_at(chunk: Chunk, disp_cc: Vector2i) -> void:
	_rebuild_chunk_props(chunk)
	if disp_cc != chunk.coords and _chunk_prop_cache.has(chunk.coords):
		var src_entry: Dictionary = _chunk_prop_cache[chunk.coords]
		var dx_px: float = float((disp_cc.x - chunk.coords.x) * Chunk.SIZE * TILE_SIZE)
		var copied: Dictionary = {"trunks": [], "branches": [], "crowns": [], "stations": [], "tufts": []}
		for k in ["trunks", "crowns", "stations", "tufts"]:
			for item in src_entry.get(k, []):
				var r: Rect2 = item["dst"] as Rect2
				var c_it: Dictionary = item.duplicate()
				c_it["dst"] = Rect2(r.position.x + dx_px, r.position.y, r.size.x, r.size.y)
				(copied[k] as Array).append(c_it)
		for bd in src_entry.get("branches", []):
			var bp: Vector2 = bd["pos"] as Vector2
			var c_bd: Dictionary = bd.duplicate()
			c_bd["pos"] = Vector2(bp.x + dx_px, bp.y)
			(copied["branches"] as Array).append(c_bd)
		_chunk_prop_cache[disp_cc] = copied


func _sync_chunk_light_cache_at(chunk: Chunk, disp_cc: Vector2i, force: bool = false, chunk_mgr: ChunkManager = null) -> bool:
	var changed: bool = _sync_chunk_light_cache(chunk, force, chunk_mgr)
	if disp_cc != chunk.coords and _chunk_light_cache.has(chunk.coords):
		_chunk_light_cache[disp_cc] = _chunk_light_cache[chunk.coords]
		return true
	return changed


func _rebuild_chunk_props(chunk: Chunk) -> void:
	var base_wx: int = chunk.coords.x * Chunk.SIZE
	var base_wy: int = chunk.coords.y * Chunk.SIZE
	var seed_val: int = _chunk_mgr.world_gen.seed_value if (_chunk_mgr != null and _chunk_mgr.world_gen != null) else 0

	var base_src: Rect2 = Rect2(0.0, 0.0, 32.0, 32.0)
	var trunk_src_top: Rect2 = Rect2(32.0, 0.0, 32.0, 16.0)
	var trunk_src_bot: Rect2 = Rect2(32.0, 16.0, 32.0, 16.0)
	var branch_src: Rect2 = Rect2(64.0, 0.0, 32.0, 32.0)
	if _tree_trunks_meta.has("parts"):
		for p_val in _tree_trunks_meta["parts"]:
			var pd: Dictionary = p_val
			var pname: String = str(pd.get("part", ""))
			if pname == "base":
				base_src = Rect2(float(pd.get("x", 0)), float(pd.get("y", 0)), float(pd.get("w", 32)), float(pd.get("h", 32)))
			elif pname == "trunk":
				var tx: float = float(pd.get("x", 32))
				var ty: float = float(pd.get("y", 0))
				trunk_src_top = Rect2(tx, ty, 32.0, 16.0)
				trunk_src_bot = Rect2(tx, ty + 16.0, 32.0, 16.0)
			elif pname == "branch":
				var bx: float = float(pd.get("x", 64))
				var by: float = float(pd.get("y", 0))
				branch_src = Rect2(bx, by, 32.0, 32.0)

	var crown_anchor: Dictionary = _tree_crowns_meta.get("anchor", {"x": 32.0, "y": 62.0})
	var c_ax: float = float(crown_anchor.get("x", 32.0))
	var c_ay: float = float(crown_anchor.get("y", 62.0))
	var crown_variants: Array = _tree_crowns_meta.get("variants", [])

	var trunk_draws: Array[Dictionary] = []
	var branch_draws: Array[Dictionary] = []
	var crown_draws: Array[Dictionary] = []
	var station_draws: Array[Dictionary] = []
	var tuft_draws: Array[Dictionary] = []
	var use_trees: bool = (_tree_trunks_tex != null and _tree_crowns_tex != null and _wood_block_id > 0)
	var use_stations: bool = (_stations_tex != null and not _station_src_by_block_id.is_empty())
	var use_tufts: bool = (_grass_tufts_tex != null and _grass_block_id > 0)

	for ly in range(Chunk.SIZE):
		var wy: int = base_wy + ly
		var bottom_y: float = float((wy + 1) * 16)
		for lx in range(Chunk.SIZE):
			var bid: int = chunk.get_block(lx, ly)
			if bid == 0:
				continue
			var wx: int = base_wx + lx
			var cx: float = (float(wx) + 0.5) * 16.0

			if use_tufts and bid == _grass_block_id and _get_loaded_block_safe(wx, wy - 1) == 0:
				var tv: int = WorldGenerator.get_tile_variation(wx, wy, seed_val + 409)
				tuft_draws.append({
					"dst": Rect2(float(wx * 16), float(wy * 16) - 8.0, 16.0, 8.0),
					"src": Rect2(float(tv * 16), 0.0, 16.0, 8.0)
				})
				continue

			if use_stations and _station_src_by_block_id.has(bid):
				var s_src: Rect2 = _station_src_by_block_id[bid] as Rect2
				station_draws.append({
					"dst": Rect2(cx - _station_anchor.x, bottom_y - _station_anchor.y, s_src.size.x, s_src.size.y),
					"src": s_src
				})
				continue

			if not use_trees or bid != _wood_block_id:
				continue

			var below: int = _get_loaded_block_safe(wx, wy + 1)
			var above: int = _get_loaded_block_safe(wx, wy - 1)
			if below != _wood_block_id:
				trunk_draws.append({"dst": Rect2(cx - 16.0, bottom_y - 32.0, 32.0, 32.0), "src": base_src})
			else:
				var t_src: Rect2 = trunk_src_bot if (wy & 1) == 0 else trunk_src_top
				trunk_draws.append({"dst": Rect2(cx - 16.0, float(wy * 16), 32.0, 16.0), "src": t_src})

			if below == _wood_block_id and above == _wood_block_id and (wy & 1) == 0:
				var h: int = WorldGenerator.get_tile_variation(wx, wy, seed_val + 911)
				var h2: int = posmod((wx * 37 + wy * 17 + seed_val), 3)
				if h2 == 0:
					branch_draws.append({
						"pos": Vector2(cx, bottom_y - 16.0),
						"flip": -1.0 if (h & 1) == 1 else 1.0,
						"src": branch_src
					})

			if above >= 0 and above != _wood_block_id:
				var has_leaves: bool = (
					_leaves_block_id > 0 and (
						_get_loaded_block_safe(wx, wy - 1) == _leaves_block_id
						or _get_loaded_block_safe(wx - 1, wy) == _leaves_block_id
						or _get_loaded_block_safe(wx + 1, wy) == _leaves_block_id
						or _get_loaded_block_safe(wx, wy - 2) == _leaves_block_id
					)
				)
				if has_leaves:
					# Measure actual trunk height so mature trees ALWAYS get lush/messy crowns (never sapling)
					var trunk_h: int = 1
					for d_ty in range(1, 10):
						if _get_loaded_block_safe(wx, wy + d_ty) == _wood_block_id:
							trunk_h += 1
						else:
							break
					var cv: int = 3 if trunk_h <= 2 else (WorldGenerator.get_tree_crown_variant(wx, seed_val) & 1)
					var c_src: Rect2 = Rect2(float(cv * 64), 0.0, 64.0, 64.0)
					var v_ax: float = c_ax
					var v_ay: float = c_ay
					if cv < crown_variants.size() and typeof(crown_variants[cv]) == TYPE_DICTIONARY:
						var vd: Dictionary = crown_variants[cv]
						c_src = Rect2(float(vd.get("x", cv * 64)), float(vd.get("y", 0)), float(vd.get("w", 64)), float(vd.get("h", 64)))
						if vd.has("anchor") and typeof(vd["anchor"]) == TYPE_DICTIONARY:
							v_ax = float(vd["anchor"].get("x", c_ax))
							v_ay = float(vd["anchor"].get("y", c_ay))
					crown_draws.append({
						"dst": Rect2(cx - v_ax, float(wy * 16) + 6.0 - v_ay, c_src.size.x, c_src.size.y),
						"src": c_src
					})

	_chunk_prop_cache[chunk.coords] = {
		"trunks": trunk_draws,
		"branches": branch_draws,
		"crowns": crown_draws,
		"stations": station_draws,
		"tufts": tuft_draws
	}


static func get_held_light_spec(pl: PlayerEntity, data_loader: DataLoader) -> Dictionary:
	if pl == null or data_loader == null or pl.in_rocket:
		return {}
	var item_id: String = pl.get_selected_item_id()
	if item_id.is_empty():
		return {}
	var idef: Dictionary = data_loader.get_item(item_id)
	var lc: Variant = idef.get("light_color", null)
	var lrad: float = float(idef.get("light_radius", 0.0))
	if typeof(lc) != TYPE_ARRAY or (lc as Array).size() != 3:
		var pb: Variant = idef.get("place_block", null)
		if pb != null and not str(pb).is_empty():
			var bid: int = data_loader.get_block_id(str(pb))
			if bid > 0:
				var bdef: Dictionary = data_loader.get_block(bid)
				lc = bdef.get("light_color", null)
				lrad = float(bdef.get("light_radius", 7.0))
	if typeof(lc) == TYPE_ARRAY and (lc as Array).size() == 3:
		var hand_off: Vector2 = Vector2(float(pl.facing) * 8.0, -6.0)
		return {
			"pos": pl.pos + hand_off,
			"color": Color(float(lc[0]), float(lc[1]), float(lc[2]), 1.0),
			"radius_tiles": maxf(4.5, lrad if lrad > 0.5 else 7.0)
		}
	return {}


func _sync_chunk_light_cache(chunk: Chunk, force_rebake: bool = false, chunk_mgr: ChunkManager = null) -> bool:
	var cc: Vector2i = chunk.coords
	var has_held_here: bool = false
	for hl in _active_held_lights:
		var hp: Vector2 = hl["pos"] as Vector2
		var hr_px: float = float(hl["radius_tiles"]) * 16.0
		var cr: Rect2 = Rect2(float(cc.x * Chunk.SIZE * 16), float(cc.y * Chunk.SIZE * 16), float(Chunk.SIZE * 16), float(Chunk.SIZE * 16))
		if cr.grow(hr_px + 16.0).has_point(hp):
			has_held_here = true
			break
	var was_held_here: bool = _held_light_dirty_chunks.has(cc)
	if not force_rebake and not has_held_here and not was_held_here and _chunk_light_cache.has(cc):
		if int((_chunk_light_cache[cc] as Dictionary)["version"]) == chunk.light_version:
			return false

	var img: Image
	var tex: ImageTexture
	var tex_sz: int = Chunk.SIZE + 2 # 34x34 with 1-px neighbor border for seamless linear filtering
	if _chunk_light_cache.has(cc) and ((_chunk_light_cache[cc] as Dictionary)["img"] as Image).get_width() == tex_sz:
		var prev: Dictionary = _chunk_light_cache[cc]
		img = prev["img"] as Image
		tex = prev["tex"] as ImageTexture
	else:
		img = Image.create(tex_sz, tex_sz, false, Image.FORMAT_RGBA8)
		tex = null

	var base_wx: int = cc.x * Chunk.SIZE
	var base_wy: int = cc.y * Chunk.SIZE
	var ch_up: Chunk = _get_nb_chunk(chunk_mgr, cc + Vector2i(0, -1))
	var ch_dn: Chunk = _get_nb_chunk(chunk_mgr, cc + Vector2i(0, 1))
	var ch_lt: Chunk = _get_nb_chunk(chunk_mgr, cc + Vector2i(-1, 0))
	var ch_rt: Chunk = _get_nb_chunk(chunk_mgr, cc + Vector2i(1, 0))

	for py in range(tex_sz):
		var ly: int = py - 1
		for px in range(tex_sz):
			var lx: int = px - 1
			var src_ch: Chunk = chunk
			var slx: int = clampi(lx, 0, Chunk.SIZE - 1)
			var sly: int = clampi(ly, 0, Chunk.SIZE - 1)
			if ly < 0 and ch_up != null:
				src_ch = ch_up
				sly = Chunk.SIZE - 1
			elif ly >= Chunk.SIZE and ch_dn != null:
				src_ch = ch_dn
				sly = 0
			elif lx < 0 and ch_lt != null:
				src_ch = ch_lt
				slx = Chunk.SIZE - 1
			elif lx >= Chunk.SIZE and ch_rt != null:
				src_ch = ch_rt
				slx = 0

			var bid: int = src_ch.get_block(slx, sly)
			var wid: int = src_ch.get_wall(slx, sly)
			var is_solid: bool = (data_loader != null and data_loader.is_block_solid(bid))
			var col: Color = src_ch.get_light_color(slx, sly)
			if not is_solid and wid == 0 and src_ch.sky_light[Chunk.idx(slx, sly)] == 255:
				col = Color.WHITE
			if has_held_here:
				var twp: Vector2 = Vector2((float(base_wx + lx) + 0.5) * 16.0, (float(base_wy + ly) + 0.5) * 16.0)
				for hl in _active_held_lights:
					var hp: Vector2 = hl["pos"] as Vector2
					var hr_px: float = float(hl["radius_tiles"]) * 16.0
					var d: float = twp.distance_to(hp)
					if d < hr_px:
						var fall: float = pow(1.0 - d / hr_px, 1.35)
						var hcol: Color = hl["color"] as Color
						col.r = maxf(col.r, hcol.r * fall)
						col.g = maxf(col.g, hcol.g * fall)
						col.b = maxf(col.b, hcol.b * fall)
			img.set_pixel(px, py, col)

	if has_held_here:
		_held_light_dirty_chunks[cc] = true
	elif was_held_here:
		_held_light_dirty_chunks.erase(cc)

	if tex == null:
		tex = ImageTexture.create_from_image(img)
	else:
		tex.update(img)

	_chunk_light_cache[cc] = {
		"version": chunk.light_version,
		"img": img,
		"tex": tex
	}
	return true


func _get_nb_chunk(chunk_mgr: ChunkManager, raw_cc: Vector2i) -> Chunk:
	if chunk_mgr == null:
		return null
	var canon: Vector2i = chunk_mgr.canonical_chunk(raw_cc)
	if chunk_mgr.chunks.has(canon):
		return chunk_mgr.chunks[canon] as Chunk
	return null


class _TreeOverlayNode extends Node2D:
	var cull_rect: Rect2 = Rect2()
	var min_cx: int = 0
	var max_cx: int = 0
	var min_cy: int = 0
	var max_cy: int = 0
	var trunks_tex: Texture2D
	var crowns_tex: Texture2D
	var stations_tex: Texture2D
	var grass_tufts_tex: Texture2D
	var prop_cache: Dictionary = {}

	func _draw() -> void:
		if prop_cache.is_empty():
			return
		var crown_batches: Array[Dictionary] = []
		for cy in range(min_cy, max_cy + 1):
			for cx in range(min_cx, max_cx + 1):
				var cc: Vector2i = Vector2i(cx, cy)
				if not prop_cache.has(cc):
					continue
				var entry: Dictionary = prop_cache[cc]
				if grass_tufts_tex != null:
					for gf in entry.get("tufts", []):
						draw_texture_rect_region(grass_tufts_tex, gf["dst"] as Rect2, gf["src"] as Rect2, Color.WHITE)
				if stations_tex != null:
					for sd in entry["stations"]:
						draw_texture_rect_region(stations_tex, sd["dst"] as Rect2, sd["src"] as Rect2, Color.WHITE)
				if trunks_tex != null:
					for td in entry["trunks"]:
						draw_texture_rect_region(trunks_tex, td["dst"] as Rect2, td["src"] as Rect2, Color.WHITE)
					for bd in entry["branches"]:
						var bp: Vector2 = bd["pos"] as Vector2
						var fl: float = float(bd["flip"])
						draw_set_transform(bp, 0.0, Vector2(fl, 1.0))
						draw_texture_rect_region(trunks_tex, Rect2(-16.0, -16.0, 32.0, 32.0), bd["src"] as Rect2, Color.WHITE)
						draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				if crowns_tex != null:
					for cd in entry["crowns"]:
						crown_batches.append(cd)
		if crowns_tex != null:
			for cd in crown_batches:
				draw_texture_rect_region(crowns_tex, cd["dst"] as Rect2, cd["src"] as Rect2, Color.WHITE)


class _LightOverlayNode extends Node2D:
	var cull_rect: Rect2 = Rect2()
	var min_cx: int = 0
	var max_cx: int = 0
	var min_cy: int = 0
	var max_cy: int = 0
	var light_cache: Dictionary = {}

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR # Smooth light interpolation without blurring pixel-art sprites!
		var mat: CanvasItemMaterial = CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
		material = mat

	func _draw() -> void:
		if light_cache.is_empty():
			return
		var chunk_px: float = float(Chunk.SIZE * 16)
		for cy in range(min_cy, max_cy + 1):
			for cx in range(min_cx, max_cx + 1):
				var cc: Vector2i = Vector2i(cx, cy)
				if not light_cache.has(cc):
					continue
				var entry: Dictionary = light_cache[cc]
				var tex: Texture2D = entry["tex"] as Texture2D
				if tex != null:
					var dst: Rect2 = Rect2(float(cx) * chunk_px, float(cy) * chunk_px, chunk_px, chunk_px)
					if tex.get_width() >= Chunk.SIZE + 2:
						draw_texture_rect_region(tex, dst, Rect2(1.0, 1.0, float(Chunk.SIZE), float(Chunk.SIZE)))
					else:
						draw_texture_rect(tex, dst, false)


class _EntityOverlayNode extends Node2D:
	var data_loader: DataLoader
	var players: Dictionary = {}
	var drops: Dictionary = {}
	var enemies: Dictionary = {}
	var projectiles: Array = []
	var npcs: Array = []
	var drones: Array = []
	var allies: Array = []
	var zones: Array = []
	var player_tex: Texture2D
	var slime_tex: Texture2D
	var slime_meta: Dictionary = {}
	var wraith_tex: Texture2D
	var wraith_meta: Dictionary = {}
	var viajante_tex: Texture2D
	var viajante_meta: Dictionary = {}
	var viajante_climb_tex: Texture2D
	var viajante_climb_meta: Dictionary = {}
	var viajante_parry_tex: Texture2D
	var viajante_parry_meta: Dictionary = {}
	var viajante_weapon_sheets: Dictionary = {}
	var weapon_sheets: Dictionary = {}
	var vfx_sheets: Dictionary = {}
	var ironroot_tex: Texture2D
	var ironroot_meta: Dictionary = {}
	var ironroot_p2_tex: Texture2D
	var ironroot_p2_meta: Dictionary = {}
	var ironroot_skills_tex: Texture2D
	var ironroot_skills_meta: Dictionary = {}
	var death_effects: Array = []
	var tiles_tex: Texture2D
	var crack_tex: Texture2D
	var crack_meta: Dictionary = {}
	var items_tex: Texture2D
	var item_icons: Dictionary = {}
	var equipped_tex: Texture2D
	var cursor_tile: Vector2i = Vector2i.ZERO
	var cursor_valid: bool = false
	var cursor_can_mine: bool = true
	var cursor_smart: bool = false
	var mine_info: Dictionary = {}
	var particles: Array = []
	var floating_texts: Array = []
	var cosmetics_info: Dictionary = {}
	var rocket_state: Dictionary = {}
	var cull_rect: Rect2 = Rect2()
	var chunk_mgr: ChunkManager
	var held_lights: Array[Dictionary] = []
	var _cursor_style: StyleBoxFlat

	func _sample_light_at(world_pos: Vector2, min_brightness: float = 0.20) -> Color:
		if chunk_mgr == null:
			return Color.WHITE
		var wx: int = chunk_mgr.canonical_tile_x(floori(world_pos.x / 16.0))
		var wy: int = floori(world_pos.y / 16.0)
		var cc: Vector2i = chunk_mgr.canonical_chunk(ChunkManager.world_to_chunk(wx, wy))
		if not chunk_mgr.chunks.has(cc):
			return Color.WHITE
		var ch: Chunk = chunk_mgr.chunks[cc] as Chunk
		var lc: Vector2i = ChunkManager.world_to_local(wx, wy)
		var c: Color = ch.get_light_color(lc.x, lc.y)
		var rr: float = c.r
		var gg: float = c.g
		var bb: float = c.b
		for hl in held_lights:
			var hp: Vector2 = hl["pos"] as Vector2
			var hr_px: float = float(hl["radius_tiles"]) * 16.0
			var d: float = world_pos.distance_to(hp)
			if d < hr_px:
				var fall: float = pow(1.0 - d / hr_px, 1.35)
				var hcol: Color = hl["color"] as Color
				rr = maxf(rr, hcol.r * fall)
				gg = maxf(gg, hcol.g * fall)
				bb = maxf(bb, hcol.b * fall)
		return Color(maxf(min_brightness, rr), maxf(min_brightness, gg), maxf(min_brightness, bb), 1.0)

	func _in_view(world_pos: Vector2, pad: float = 64.0) -> bool:
		if cull_rect.size.x <= 0.0 or cull_rect.size.y <= 0.0:
			return true
		return cull_rect.grow(pad).has_point(world_pos)

	func _draw_rocket() -> void:
		if not bool(rocket_state.get("active", false)):
			return
		var rp: Vector2 = rocket_state.get("pos", Vector2.ZERO) as Vector2
		if chunk_mgr != null and str(rocket_state.get("body", chunk_mgr.active_body)) != chunk_mgr.active_body:
			return
		var ang: float = float(rocket_state.get("angle", 0.0))
		var thrusting: bool = bool(rocket_state.get("thrusting", false))
		var hurt_t: float = float(rocket_state.get("hull_hurt_timer", 0.0))
		# Dynamic world lighting (reuses chunk light cache; emissive only on thruster & cockpit LED)
		var rk_lit: Color = _sample_light_at(rp, 0.14)
		if hurt_t > 0.0:
			rk_lit = Color(1.0, 0.42, 0.42, 1.0)
		var outline: Color = Color(0.0, 0.0, 0.0, 1.0) # Mandatory 1px #000000 outline
		draw_set_transform(rp.round(), ang, Vector2.ONE)
		# Thruster flame (emissive when active)
		if thrusting:
			draw_rect(Rect2(-5.0, 18.0, 10.0, 8.0), Color("#FF7A18"))
			draw_rect(Rect2(-3.0, 18.0, 6.0, 12.0), Color("#FFE26A"))
		# Fins (lit by ambient + nearby torches/magma/crystals)
		draw_rect(Rect2(-14.0, 6.0, 7.0, 14.0), outline)
		draw_rect(Rect2(-13.0, 7.0, 5.0, 12.0), Color("#D84A3A") * rk_lit)
		draw_rect(Rect2(7.0, 6.0, 7.0, 14.0), outline)
		draw_rect(Rect2(8.0, 7.0, 5.0, 12.0), Color("#D84A3A") * rk_lit)
		# Body hull
		draw_rect(Rect2(-9.0, -18.0, 18.0, 36.0), outline)
		draw_rect(Rect2(-8.0, -17.0, 16.0, 34.0), Color("#DCE6F2") * rk_lit)
		draw_rect(Rect2(-8.0, -17.0, 4.0, 34.0), Color("#A6B8CE") * rk_lit)
		# Nose cone
		draw_rect(Rect2(-7.0, -24.0, 14.0, 7.0), outline)
		draw_rect(Rect2(-6.0, -23.0, 12.0, 6.0), Color("#00E5FF") * rk_lit)
		draw_rect(Rect2(-4.0, -29.0, 8.0, 6.0), outline)
		draw_rect(Rect2(-3.0, -28.0, 6.0, 5.0), Color("#00E5FF") * rk_lit)
		# Viewport window (lit glass when empty, subtle cockpit glow when boarded)
		draw_rect(Rect2(-5.0, -8.0, 10.0, 10.0), outline)
		draw_rect(Rect2(-4.0, -7.0, 8.0, 8.0), Color("#1C3B5E") * rk_lit)
		if bool(rocket_state.get("boarded", false)):
			draw_rect(Rect2(-2.0, -5.0, 4.0, 4.0), Color("#E8F2FC"))
			draw_rect(Rect2(-1.0, -4.0, 3.0, 2.0), Color("#00E5FF"))
		else:
			draw_rect(Rect2(-3.0, -6.0, 3.0, 3.0), Color("#8CEFFF") * rk_lit)
		# Nozzle
		draw_rect(Rect2(-6.0, 17.0, 12.0, 4.0), outline)
		draw_rect(Rect2(-5.0, 17.0, 10.0, 3.0), Color("#586170") * rk_lit)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw() -> void:
		_draw_rocket()
		if cursor_valid and cursor_smart:
			var rect: Rect2 = Rect2(float(cursor_tile.x * 16), float(cursor_tile.y * 16), 16.0, 16.0)
			if _cursor_style == null:
				_cursor_style = StyleBoxFlat.new()
				_cursor_style.set_corner_radius_all(2)
				_cursor_style.set_border_width_all(1)
			_cursor_style.bg_color = (Color(1.0, 0.67, 0.0, 0.16) if cursor_smart else Color(0.0, 0.9, 1.0, 0.14)) if cursor_can_mine else Color(1.0, 0.42, 0.25, 0.18)
			_cursor_style.border_color = (Color(1.0, 0.67, 0.0, 0.95) if cursor_smart else Color(0.0, 0.9, 1.0, 0.85)) if cursor_can_mine else Color(1.0, 0.42, 0.25, 0.90)
			_cursor_style.draw(get_canvas_item(), rect)

		var damaged_list: Array = mine_info.get("blocks", [])
		if damaged_list.is_empty() and bool(mine_info.get("valid", false)):
			damaged_list = [mine_info]
		for entry_val in damaged_list:
			var entry: Dictionary = entry_val
			var mt: Vector2i = entry.get("tile", Vector2i.ZERO)
			var mratio: float = float(entry.get("ratio", 0.0))
			var stage: int = WorldRenderer.get_break_stage(mratio)
			if stage < 0:
				continue
			var mr: Rect2 = Rect2(float(mt.x * 16), float(mt.y * 16), 16.0, 16.0)
			if not _in_view(mr.position + Vector2(8.0, 8.0), 24.0):
				continue
			if crack_tex != null:
				var src_crack: Rect2 = Rect2(float(stage * 16), 0.0, 16.0, 16.0)
				var c_frames: Array = crack_meta.get("frames", [])
				if stage < c_frames.size() and typeof(c_frames[stage]) == TYPE_DICTIONARY:
					var cf: Dictionary = c_frames[stage]
					src_crack = Rect2(float(cf.get("x", stage * 16)), float(cf.get("y", 0)), float(cf.get("w", 16)), float(cf.get("h", 16)))
				draw_texture_rect_region(crack_tex, mr, src_crack, Color.WHITE)
			else:
				draw_rect(mr, Color(0.08, 0.06, 0.12, 0.25 + 0.18 * float(stage + 1)), true)

		# Class Zones (Sanctuary, Acid Pool, Bard Wave)
		for z_val in zones:
			var zd: Dictionary = z_val as Dictionary
			if _in_view(Vector2(float(zd.get("x", 0.0)), float(zd.get("y", 0.0))), float(zd.get("radius", 48.0))):
				_draw_zone(zd)

		# Physical item drops
		for d_val in drops.values():
			var d: ItemDrop = d_val as ItemDrop
			if not _in_view(d.pos, 24.0):
				continue
			var bob: float = sin(d.age * 4.5 + float(d.id)) * 1.4
			var draw_pos: Vector2 = d.pos + Vector2(0.0, bob)
			var glow_col: Color = _get_drop_glow(d.item_id)
			if glow_col.a > 0.0:
				draw_circle(draw_pos, 7.0, glow_col)

			var tex_and_src: Dictionary = _resolve_item_sprite(d.item_id)
			var tex: Texture2D = tex_and_src.get("tex", null) as Texture2D
			var src: Rect2 = tex_and_src.get("src", Rect2())
			var dsz: float = float(tex_and_src.get("drop_size", 12.0))
			var dest: Rect2 = Rect2(roundf(draw_pos.x - dsz * 0.5), roundf(draw_pos.y - dsz * 0.5), dsz, dsz)
			var d_lit: Color = _sample_light_at(draw_pos)
			if tex != null:
				draw_texture_rect_region(tex, dest, src, d_lit)
			else:
				draw_rect(dest, Color(0.95, 0.85, 0.35) * d_lit)

		# Enemies & Bosses
		for e_val in enemies.values():
			var e: EnemyEntity = e_val as EnemyEntity
			if _in_view(e.pos, 140.0 if e.is_boss else 48.0):
				_draw_enemy(e)

		# Projectiles & Boss Hazards
		for pr_val in projectiles:
			var pr: Dictionary = pr_val
			if _in_view(Vector2(float(pr.get("x", 0.0)), float(pr.get("y", 0.0))), 64.0):
				_draw_projectile(pr)

		# Resident NPCs, Floating Neo-Drones, Summoner Wisps & Engineer Turrets
		for n_val in npcs:
			var nd: Dictionary = n_val as Dictionary
			if _in_view(Vector2(float(nd.get("x", 0.0)), float(nd.get("y", 0.0))), 48.0):
				_draw_npc(nd)
		for dr_val in drones:
			var drd: Dictionary = dr_val as Dictionary
			if _in_view(Vector2(float(drd.get("x", 0.0)), float(drd.get("y", 0.0))), 32.0):
				_draw_drone(drd)
		for al_val in allies:
			var ald: Dictionary = al_val as Dictionary
			if _in_view(Vector2(float(ald.get("x", 0.0)), float(ald.get("y", 0.0))), 48.0):
				_draw_ally(ald)

		# Players
		for p_val in players.values():
			var pl: PlayerEntity = p_val as PlayerEntity
			if bool(rocket_state.get("boarded", false)) and pl.peer_id == int(cosmetics_info.get("local_pid", -1)):
				continue
			if not _in_view(pl.pos, 64.0):
				continue
			var pl_lit: Color = _sample_light_at(pl.pos)
			var tint: Color = pl_lit
			if pl.hurt_timer > 0.25:
				tint = Color(1.0, 0.45, 0.45, 0.95)
			elif pl.stealth_timer > 0.0:
				tint = Color(0.65 * pl_lit.r, 0.45 * pl_lit.g, 1.0 * pl_lit.b, 0.65)
			elif pl.is_invulnerable():
				tint = Color(0.5 * pl_lit.r, 0.95 * pl_lit.g, 1.0 * pl_lit.b, 0.9)

			if pl.bard_buff_timer > 0.0:
				draw_arc(pl.pos + Vector2(0.0, 4.0), 22.0, 0.0, TAU, 16, Color(1.0, 0.80, 0.22, 0.55), 1.5)

			var is_local_cos: bool = (pl.peer_id == int(cosmetics_info.get("local_pid", -1)))
			if is_local_cos:
				if cosmetics_info.has("cape"):
					var cc: Color = cosmetics_info["cape"]
					var cape_x: float = pl.pos.x - float(pl.facing) * 9.0
					draw_rect(Rect2(cape_x - 4.0, pl.pos.y - 10.0, 8.0, 26.0), Color(cc.r * pl_lit.r, cc.g * pl_lit.g, cc.b * pl_lit.b, 0.85))
				if cosmetics_info.has("aura"):
					var ac: Color = cosmetics_info["aura"]
					draw_arc(pl.pos, 26.0, 0.0, TAU, 20, Color(ac.r, ac.g, ac.b, 0.60), 1.5)
				if cosmetics_info.has("pet"):
					var pc: Color = cosmetics_info["pet"]
					var pet_p: Vector2 = pl.pos + Vector2(float(-pl.facing) * 20.0, -24.0 + sin(pl.anim_time * 4.0) * 4.0)
					draw_circle(pet_p, 6.0, Color(pc.r, pc.g, pc.b, 0.28))
					draw_circle(pet_p, 3.0, pc)

			if viajante_tex != null and viajante_meta.has("animations"):
				_draw_viajante(pl, tint)
			else:
				var frame: int = 0
				if pl.dodge_timer > 0.0:
					frame = 3
				elif pl.walk_anim_time > 0.0:
					frame = 1 if int(pl.walk_anim_time * 8.0) % 2 == 0 else 2

				var src_rect: Rect2 = Rect2(float(frame * 16), 0.0, 16.0, 24.0)

				if player_tex != null:
					var pl_pos_fb: Vector2 = Vector2(roundf(pl.pos.x), roundf(pl.pos.y + pl.step_visual_offset_y))
					var fb_scale: float = 1.15
					draw_set_transform(Vector2(pl_pos_fb.x, pl_pos_fb.y + PlayerEntity.HALF_H), 0.0, Vector2(float(pl.facing) * fb_scale, fb_scale))
					draw_texture_rect_region(player_tex, Rect2(-16.0, -48.0, 32.0, 48.0), src_rect, tint)
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				else:
					draw_rect(Rect2(pl.pos.x - PlayerEntity.HALF_W, pl.pos.y - PlayerEntity.HALF_H, PlayerEntity.WIDTH, PlayerEntity.HEIGHT), tint)

			if pl.is_parrying() and viajante_parry_tex == null:
				var arc_pos: Vector2 = pl.pos + Vector2(float(pl.facing) * 16.0, -4.0)
				draw_arc(arc_pos, 18.0, -1.1 if pl.facing > 0 else 2.0, 1.1 if pl.facing > 0 else 4.2, 8, Color(1.0, 0.90, 0.45, 0.9), 2.5)

		# Particles & floating numbers
		for fx_val in death_effects:
			var fxd: Dictionary = fx_val as Dictionary
			if _in_view(Vector2(float(fxd.get("x", 0.0)), float(fxd.get("y", 0.0))), 140.0):
				_draw_death_effect(fxd)

		for pt_val in particles:
			var pt: Dictionary = pt_val
			var ptx: float = float(pt["x"])
			var pty: float = float(pt["y"])
			if not _in_view(Vector2(ptx, pty), 16.0):
				continue
			var a: float = clampf(1.0 - float(pt["age"]) / maxf(0.05, float(pt["max_age"])), 0.0, 1.0)
			var col: Color = pt["color"]
			var sz: float = float(pt["size"])
			draw_rect(Rect2(ptx - sz * 0.5, pty - sz * 0.5, sz, sz), Color(col.r, col.g, col.b, a))

		var fnt: Font = ThemeDB.fallback_font
		if fnt != null:
			for ft_val in floating_texts:
				var ft: Dictionary = ft_val
				var ftx: float = float(ft["x"])
				var fty: float = float(ft["y"])
				if not _in_view(Vector2(ftx, fty), 48.0):
					continue
				var a: float = clampf(1.0 - float(ft["age"]) / maxf(0.05, float(ft["max_age"])), 0.0, 1.0)
				var tcol: Color = ft["color"]
				var txt: String = str(ft["text"])
				var pos_t: Vector2 = Vector2(ftx - 28.0, fty)
				draw_string_outline(fnt, pos_t, txt, HORIZONTAL_ALIGNMENT_CENTER, 56, 13, 3, Color(0.02, 0.03, 0.07, a * 0.92))
				draw_string(fnt, pos_t + Vector2(0.8, 0.0), txt, HORIZONTAL_ALIGNMENT_CENTER, 56, 13, Color(tcol.r, tcol.g, tcol.b, a))
				draw_string(fnt, pos_t, txt, HORIZONTAL_ALIGNMENT_CENTER, 56, 13, Color(tcol.r, tcol.g, tcol.b, a))


	func _draw_enemy(e: EnemyEntity) -> void:
		var flash: bool = e.hurt_flash > 0.0
		var e_lit: Color = _sample_light_at(e.pos)
		if e.kind == "slime_voltaic":
			if slime_tex != null and slime_meta.has("animations"):
				var sl_anims: Dictionary = slime_meta["animations"]
				var sl_state: String = "idle"
				if e.state == "zap" or e.telegraph_color != "none":
					sl_state = "zap"
				elif not e.on_ground or absf(e.vel.y) > 8.0:
					sl_state = "hop"
				elif e.on_ground and e.ai_cooldown > 0.0 and e.ai_cooldown <= 0.35:
					sl_state = "squash"
				var sl_anim_d: Dictionary = sl_anims.get(sl_state, sl_anims.get("idle", {}))
				var sl_frames: Array = sl_anim_d.get("frames", [])
				if not sl_frames.is_empty():
					var sf: Dictionary = sl_frames[0]
					var sw: float = float(sf.get("w", 32))
					var sh: float = float(sf.get("h", 32))
					var sl_sc: float = float(slime_meta.get("scale", 1.0))
					var sl_anc: Dictionary = slime_meta.get("anchor", {"x": 16.0, "y": 30.0})
					var sax: float = float(sl_anc.get("x", 16.0)) * sl_sc
					var say: float = float(sl_anc.get("y", 30.0)) * sl_sc
					var s_src: Rect2 = Rect2(float(sf.get("x", 0)), float(sf.get("y", 0)), sw, sh)
					var s_tint: Color = Color(2.0, 2.0, 2.0, 1.0) if flash else e_lit
					draw_set_transform(Vector2(roundf(e.pos.x), roundf(e.pos.y + e.half_h())), 0.0, Vector2(float(e.facing), 1.0))
					draw_texture_rect_region(slime_tex, Rect2(-sax, -say, sw * sl_sc, sh * sl_sc), s_src, s_tint)
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				var body_col: Color = Color.WHITE if flash else Color(0.0, 0.88 * e_lit.g, 1.0 * e_lit.b, 0.88)
				var r: Rect2 = Rect2(e.pos.x - e.half_w(), e.pos.y - e.half_h(), e.width, e.height)
				draw_rect(r, Color(0.08, 0.06, 0.12), true)
				draw_rect(r.grow(-1.0), body_col, true)
				draw_circle(e.pos + Vector2(0.0, -2.0), 4.0, Color(0.50, 0.95, 1.0))
		elif e.kind == "cavern_wraith":
			if wraith_tex != null and wraith_meta.has("animations"):
				var wr_anims: Dictionary = wraith_meta["animations"]
				var wr_state: String = "float"
				if flash:
					wr_state = "hurt"
				elif e.state == "attack" or e.telegraph_color != "none":
					wr_state = "attack"
				elif e.vel.length_squared() > 144.0:
					wr_state = "drift"
				var wr_anim_d: Dictionary = wr_anims.get(wr_state, wr_anims.get("float", {}))
				var wr_frames: Array = wr_anim_d.get("frames", [])
				if not wr_frames.is_empty():
					var wf: Dictionary = wr_frames[0]
					var ww: float = float(wf.get("w", 48))
					var wh: float = float(wf.get("h", 48))
					var wr_sc: float = float(wraith_meta.get("scale", 1.0))
					var wr_anc: Dictionary = wraith_meta.get("anchor", {"x": 24.0, "y": 44.0})
					var wax: float = float(wr_anc.get("x", 24.0)) * wr_sc
					var way: float = float(wr_anc.get("y", 44.0)) * wr_sc
					var w_src: Rect2 = Rect2(float(wf.get("x", 0)), float(wf.get("y", 0)), ww, wh)
					var w_bob: float = sin(e.anim_time * 3.5) * 2.0
					var w_tint: Color = Color(2.0, 2.0, 2.0, 1.0) if flash else e_lit
					draw_set_transform(Vector2(roundf(e.pos.x), roundf(e.pos.y + e.half_h() + w_bob)), 0.0, Vector2(float(e.facing), 1.0))
					draw_texture_rect_region(wraith_tex, Rect2(-wax, -way, ww * wr_sc, wh * wr_sc), w_src, w_tint)
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				var robe_col: Color = Color.WHITE if flash else Color(0.18 * e_lit.r, 0.19 * e_lit.g, 0.26 * e_lit.b, 0.92)
				var r: Rect2 = Rect2(e.pos.x - e.half_w(), e.pos.y - e.half_h(), e.width, e.height)
				draw_rect(r, Color(0.08, 0.06, 0.12), true)
				draw_rect(r.grow(-1.0), robe_col, true)
				draw_rect(Rect2(e.pos.x + float(e.facing) * 3.0, e.pos.y - 10.0, 4.0, 3.0), Color(0.92, 0.50, 0.99))
		elif e.kind == "boss_ironroot_warden":
			if ironroot_tex != null and ironroot_meta.has("animations"):
				_draw_ironroot_warden(e, flash)
			else:
				var col_bark: Color = Color.WHITE if flash else Color(0.42 * e_lit.r, 0.27 * e_lit.g, 0.16 * e_lit.b)
				var col_iron: Color = Color.WHITE if flash else Color(0.60 * e_lit.r, 0.64 * e_lit.g, 0.72 * e_lit.b)
				var col_core: Color = Color(1.0, 0.23, 0.36) if e.phase == 2 else Color(1.0, 0.67, 0.0)
				var y_squish: float = 16.0 if e.is_staggered() else 0.0
				var body_r: Rect2 = Rect2(e.pos.x - e.half_w(), e.pos.y - e.half_h() + y_squish, e.width, e.height - y_squish)
				draw_rect(body_r.grow(2.0), Color(0.08, 0.06, 0.12), true)
				draw_rect(body_r, col_bark, true)
				draw_rect(Rect2(body_r.position.x + 4.0, body_r.position.y + 6.0, e.width - 8.0, 18.0), col_iron, true)
				# Core in chest
				var core_pos: Vector2 = e.pos + Vector2(0.0, y_squish * 0.5)
				draw_circle(core_pos, 10.0 if e.is_staggered() else 7.0, col_core)
				# Giant club arm (raised during hold/windup)
				var raised: bool = e.state == "slam_hold" or e.state == "sweep_windup" or e.state == "charge_windup"
				var club_x: float = e.pos.x + float(e.facing) * (20.0 if raised else 36.0)
				var club_y: float = e.pos.y - (52.0 if raised else 6.0) + y_squish
				draw_rect(Rect2(club_x - 8.0, club_y, 16.0, 34.0), Color(0.27 * e_lit.r, 0.16 * e_lit.g, 0.09 * e_lit.b), true)
		elif e.kind == "boss_voltaic_golem":
			var col_rock: Color = Color.WHITE if flash else Color(0.24 * e_lit.r, 0.32 * e_lit.g, 0.44 * e_lit.b)
			var col_core: Color = Color(1.0, 0.28, 0.45) if e.phase == 2 else Color(0.0, 0.92, 1.0)
			var y_sq: float = 14.0 if e.is_staggered() else 0.0
			var br: Rect2 = Rect2(e.pos.x - e.half_w(), e.pos.y - e.half_h() + y_sq, e.width, e.height - y_sq)
			draw_rect(br.grow(2.0), Color(0.08, 0.06, 0.12), true)
			draw_rect(br, col_rock, true)
			draw_rect(Rect2(br.position.x + 8.0, br.position.y + 8.0, e.width - 16.0, 14.0), Color(0.55 * e_lit.r, 0.62 * e_lit.g, 0.72 * e_lit.b), true)
			draw_circle(e.pos + Vector2(0.0, y_sq * 0.5), 11.0 if e.is_staggered() else 8.0, col_core)
			var raised: bool = e.state == "vslam_hold" or e.state == "piston_windup" or e.state == "barrage_cast"
			var arm_x: float = e.pos.x + float(e.facing) * (24.0 if raised else 40.0)
			var arm_y: float = e.pos.y - (46.0 if raised else 4.0) + y_sq
			draw_rect(Rect2(arm_x - 9.0, arm_y, 18.0, 32.0), Color(0.0, 0.75 * e_lit.g, 0.92 * e_lit.b), true)
		elif e.kind == "boss_abyssal_echo_lady":
			var col_robe: Color = Color.WHITE if flash else Color(0.22 * e_lit.r, 0.11 * e_lit.g, 0.34 * e_lit.b, 0.94)
			var col_aura: Color = Color(1.0, 0.25, 0.55) if e.phase == 2 else Color(0.75, 0.32, 1.0)
			var y_sq: float = 10.0 if e.is_staggered() else 0.0
			var br: Rect2 = Rect2(e.pos.x - e.half_w(), e.pos.y - e.half_h() + y_sq, e.width, e.height - y_sq)
			draw_circle(e.pos, 32.0, Color(col_aura.r, col_aura.g, col_aura.b, 0.16))
			draw_rect(br.grow(1.5), Color(0.08, 0.04, 0.14), true)
			draw_rect(br, col_robe, true)
			draw_circle(e.pos + Vector2(float(e.facing) * 6.0, -22.0 + y_sq), 6.0, col_aura)
		elif e.kind == "boss_neo_sovereign":
			var col_obs: Color = Color.WHITE if flash else Color(0.14 * e_lit.r, 0.16 * e_lit.g, 0.28 * e_lit.b)
			var col_neo: Color = Color(1.0, 0.25, 0.50) if e.phase == 2 else Color(0.0, 0.92, 1.0)
			var y_sq: float = 14.0 if e.is_staggered() else 0.0
			var br: Rect2 = Rect2(e.pos.x - e.half_w(), e.pos.y - e.half_h() + y_sq, e.width, e.height - y_sq)
			draw_circle(e.pos, 46.0 if e.phase == 2 else 36.0, Color(col_neo.r, col_neo.g, col_neo.b, 0.18))
			draw_rect(br.grow(2.0), Color(0.06, 0.04, 0.12), true)
			draw_rect(br, col_obs, true)
			draw_rect(Rect2(e.pos.x - 18.0, br.position.y - 10.0, 36.0, 10.0), Color(0.75, 0.35, 1.0), true)
			draw_circle(e.pos + Vector2(0.0, y_sq * 0.5), 12.0 if e.is_staggered() else 9.0, col_neo)

		if e.corroded_timer > 0.0:
			draw_arc(e.pos, e.half_w() + 4.0, 0.0, TAU, 14, Color(0.20, 0.95, 0.45, 0.7), 1.5)

		# Small health bar for non-boss enemies
		if not e.is_boss and e.hp < e.max_hp:
			var bw: float = 28.0
			var bx: float = e.pos.x - bw * 0.5
			var by: float = e.pos.y - e.half_h() - 8.0
			draw_rect(Rect2(bx, by, bw, 3.0), Color(0.1, 0.1, 0.15))
			draw_rect(Rect2(bx, by, bw * clampf(e.hp / e.max_hp, 0.0, 1.0), 3.0), Color(0.90, 0.22, 0.34))


	func _draw_projectile(pr: Dictionary) -> void:
		var ppos: Vector2 = Vector2(float(pr["x"]), float(pr["y"]))
		var kind: String = str(pr["kind"])
		var age: float = float(pr["age"])
		var delay: float = float(pr["delay"])
		var vel_raw: Vector2 = Vector2(float(pr.get("vx", 1.0)), float(pr.get("vy", 0.0)))
		var vel: Vector2 = vel_raw.normalized() if vel_raw.length_squared() > 0.01 else Vector2.RIGHT
		var move_ang: float = vel.angle()
		if kind == "arrow":
			if vfx_sheets.has("wood_arrow"):
				var ae: Dictionary = vfx_sheets["wood_arrow"]
				var a_tex: Texture2D = ae["tex"] as Texture2D
				var af: int = int(age * 10.0) % 2
				draw_set_transform(ppos, move_ang, Vector2.ONE)
				draw_texture_rect_region(a_tex, Rect2(-16.0, -8.0, 32.0, 16.0), Rect2(float(af * 32), 0.0, 32.0, 16.0), Color.WHITE)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				draw_line(ppos - vel * 6.0, ppos + vel * 6.0, Color(0.83, 0.86, 0.92), 2.0)
		elif kind == "spark_bolt" or kind == "wisp_bolt":
			if vfx_sheets.has("spark_bolt"):
				var se: Dictionary = vfx_sheets["spark_bolt"]
				var s_tex: Texture2D = se["tex"] as Texture2D
				var sf: int = int(age * 12.0) % 3
				draw_set_transform(ppos, move_ang, Vector2.ONE)
				draw_texture_rect_region(s_tex, Rect2(-16.0, -16.0, 32.0, 32.0), Rect2(float(sf * 32), 0.0, 32.0, 32.0), Color.WHITE)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				draw_line(ppos - vel * 10.0, ppos, Color(0.0, 0.90, 1.0, 0.55), 4.0)
				draw_circle(ppos, 5.0, Color(0.0, 0.90, 1.0, 0.85))
				draw_circle(ppos, 2.5, Color(0.50, 0.95, 1.0))
		elif kind == "turret_bolt":
			if vfx_sheets.has("wood_turret_pebble"):
				var pe: Dictionary = vfx_sheets["wood_turret_pebble"]
				var p_tex: Texture2D = pe["tex"] as Texture2D
				var pf: int = int(age * 14.0) % 3
				draw_set_transform(ppos, move_ang, Vector2.ONE)
				draw_texture_rect_region(p_tex, Rect2(-12.0, -12.0, 24.0, 24.0), Rect2(float(pf * 24), 0.0, 24.0, 24.0), Color.WHITE)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				draw_line(ppos - vel * 8.0, ppos, Color(0.0, 0.90, 1.0, 0.55), 3.0)
				draw_circle(ppos, 5.0, Color(0.0, 0.90, 1.0, 0.85))
				draw_circle(ppos, 2.5, Color(0.50, 0.95, 1.0))
		elif kind == "acid_flask":
			draw_set_transform(ppos, move_ang, Vector2.ONE)
			draw_line(Vector2(-10.0, 0.0), Vector2.ZERO, Color(0.18, 0.90, 0.42, 0.45), 3.5)
			draw_circle(Vector2.ZERO, 6.0, Color(0.18, 0.90, 0.42, 0.92))
			draw_circle(Vector2.ZERO, 3.0, Color(0.75, 1.0, 0.80))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		elif kind == "root_spike":
			if ironroot_skills_tex != null and ironroot_skills_meta.has("animations"):
				var rs_frames: Array = ironroot_skills_meta["animations"].get("root_spike", {}).get("frames", [])
				if not rs_frames.is_empty():
					var rs_idx: int = 0
					if age >= delay:
						var ttl_val: float = maxf(delay + 0.15, float(pr.get("ttl", delay + 0.65)))
						var act_prog: float = clampf((age - delay) / maxf(0.1, ttl_val - delay), 0.0, 0.999)
						rs_idx = clampi(1 + int(act_prog * float(rs_frames.size() - 1)), 1, rs_frames.size() - 1)
					var rf: Dictionary = rs_frames[rs_idx]
					var src_r: Rect2 = Rect2(float(rf.get("x", 0)), float(rf.get("y", 0)), float(rf.get("w", 96)), float(rf.get("h", 96)))
					var dst_r: Rect2 = Rect2(ppos.x - 30.0, ppos.y - 46.0, 60.0, 60.0)
					draw_texture_rect_region(ironroot_skills_tex, dst_r, src_r, Color.WHITE)
			elif age < delay:
				draw_rect(Rect2(ppos.x - 10.0, ppos.y + 8.0, 20.0, 4.0), Color(1.0, 0.23, 0.36, 0.85))
			else:
				draw_rect(Rect2(ppos.x - 6.0, ppos.y - 16.0, 12.0, 28.0), Color(0.42, 0.27, 0.16))
				draw_rect(Rect2(ppos.x - 4.0, ppos.y - 14.0, 8.0, 6.0), Color(1.0, 0.67, 0.0))
		elif kind == "shockwave":
			if ironroot_skills_tex != null and ironroot_skills_meta.has("animations"):
				var sw_frames: Array = ironroot_skills_meta["animations"].get("shockwave", {}).get("frames", [])
				if not sw_frames.is_empty():
					var sw_idx: int = int(age * 10.0) % sw_frames.size()
					var sf: Dictionary = sw_frames[sw_idx]
					var src_r: Rect2 = Rect2(float(sf.get("x", 0)), float(sf.get("y", 96)), float(sf.get("w", 96)), float(sf.get("h", 96)))
					var dir_x: float = -1.0 if float(pr.get("vx", 1.0)) < 0.0 else 1.0
					draw_set_transform(ppos + Vector2(0.0, 12.0), 0.0, Vector2(dir_x, 1.0))
					draw_texture_rect_region(ironroot_skills_tex, Rect2(-28.0, -52.0, 56.0, 56.0), src_r, Color.WHITE)
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				draw_rect(Rect2(ppos.x - 12.0, ppos.y - 8.0, 24.0, 16.0), Color(1.0, 0.43, 0.0, 0.85))
		elif kind == "electric_wave":
			draw_rect(Rect2(ppos.x - 13.0, ppos.y - 9.0, 26.0, 18.0), Color(0.0, 0.90, 1.0, 0.88))
			draw_rect(Rect2(ppos.x - 9.0, ppos.y - 6.0, 18.0, 8.0), Color(0.80, 0.98, 1.0))
		elif kind == "voltaic_orb":
			draw_circle(ppos, 8.0, Color(0.0, 0.85, 1.0, 0.80))
			draw_circle(ppos, 4.0, Color(0.85, 1.0, 1.0))
		elif kind == "abyss_pillar":
			if age < delay:
				draw_rect(Rect2(ppos.x - 10.0, ppos.y + 8.0, 20.0, 4.0), Color(0.78, 0.32, 1.0, 0.85))
			else:
				draw_rect(Rect2(ppos.x - 6.0, ppos.y - 22.0, 12.0, 34.0), Color(0.32, 0.12, 0.48))
				draw_rect(Rect2(ppos.x - 3.0, ppos.y - 20.0, 6.0, 10.0), Color(0.92, 0.55, 1.0))
		elif kind == "abyss_crescent":
			draw_arc(ppos, 14.0, move_ang - 0.9, move_ang + 0.9, 8, Color(0.88, 0.45, 1.0, 0.95), 4.0)
		elif kind == "abyss_orb":
			draw_circle(ppos, 7.0, Color(0.68, 0.25, 1.0, 0.82))
			draw_circle(ppos, 3.5, Color(0.95, 0.72, 1.0))
		elif kind == "neo_beam_orb":
			draw_circle(ppos, 9.0, Color(0.0, 0.92, 1.0, 0.85))
			draw_circle(ppos, 4.5, Color(0.88, 0.45, 1.0))
		elif kind == "spore_orb":
			if ironroot_skills_tex != null and ironroot_skills_meta.has("animations"):
				var sp_frames: Array = ironroot_skills_meta["animations"].get("spore_orb", {}).get("frames", [])
				if not sp_frames.is_empty():
					var sp_idx: int = int(age * 9.0) % sp_frames.size()
					var pf: Dictionary = sp_frames[sp_idx]
					var src_r: Rect2 = Rect2(float(pf.get("x", 0)), float(pf.get("y", 192)), float(pf.get("w", 96)), float(pf.get("h", 96)))
					draw_set_transform(ppos, move_ang, Vector2.ONE)
					draw_texture_rect_region(ironroot_skills_tex, Rect2(-18.0, -18.0, 36.0, 36.0), src_r, Color.WHITE)
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				draw_circle(ppos, 7.0, Color(1.0, 0.23, 0.36, 0.75))
				draw_circle(ppos, 3.5, Color(1.0, 0.90, 0.50))


	func _draw_death_effect(fx: Dictionary) -> void:
		var fx_kind: String = str(fx.get("kind", ""))
		if fx_kind == "parry_spark" and vfx_sheets.has("parry_spark"):
			var ps: Dictionary = vfx_sheets["parry_spark"]
			var ps_tex: Texture2D = ps["tex"] as Texture2D
			var ps_meta: Dictionary = ps.get("meta", {})
			var ps_frames: Array = ps_meta.get("frames", [])
			var ps_cnt: int = maxi(1, ps_frames.size() if not ps_frames.is_empty() else 4)
			var ps_age: float = float(fx.get("age", 0.0))
			var ps_ttl: float = maxf(0.05, float(fx.get("ttl", 0.24)))
			var ps_idx: int = clampi(int((ps_age / ps_ttl) * float(ps_cnt)), 0, ps_cnt - 1)
			var ps_src: Rect2 = Rect2(float(ps_idx * 32), 0.0, 32.0, 32.0)
			if ps_idx < ps_frames.size() and typeof(ps_frames[ps_idx]) == TYPE_DICTIONARY:
				var pf: Dictionary = ps_frames[ps_idx]
				ps_src = Rect2(float(pf.get("x", ps_idx * 32)), float(pf.get("y", 0)), float(pf.get("w", 32)), float(pf.get("h", 32)))
			var ps_facing: float = float(int(fx.get("facing", 1)))
			draw_set_transform(Vector2(float(fx.get("x", 0.0)), float(fx.get("y", 0.0))), 0.0, Vector2(ps_facing, 1.0))
			draw_texture_rect_region(ps_tex, Rect2(-16.0, -16.0, 32.0, 32.0), ps_src, Color.WHITE)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return
		if fx_kind == "wood_turret_dismantle" and vfx_sheets.has("wood_turret_dismantle"):
			var td: Dictionary = vfx_sheets["wood_turret_dismantle"]
			var td_tex: Texture2D = td["tex"] as Texture2D
			var td_age: float = float(fx.get("age", 0.0))
			var td_ttl: float = maxf(0.1, float(fx.get("ttl", 0.65)))
			var td_idx: int = clampi(int((td_age / td_ttl) * 4.0), 0, 3)
			var td_alpha: float = 1.0 if td_age < td_ttl * 0.78 else clampf(1.0 - (td_age - td_ttl * 0.78) / (td_ttl * 0.22), 0.0, 1.0)
			draw_texture_rect_region(td_tex, Rect2(float(fx.get("x", 0.0)) - 24.0, float(fx.get("y", 0.0)) - 36.0, 48.0, 48.0), Rect2(float(td_idx * 48), 0.0, 48.0, 48.0), Color(1.0, 1.0, 1.0, td_alpha))
			return
		if fx_kind == "rune_wisp_despawn" and vfx_sheets.has("rune_wisp_despawn"):
			var wd: Dictionary = vfx_sheets["rune_wisp_despawn"]
			var wd_tex: Texture2D = wd["tex"] as Texture2D
			var wd_age: float = float(fx.get("age", 0.0))
			var wd_ttl: float = maxf(0.1, float(fx.get("ttl", 0.55)))
			var wd_idx: int = clampi(int((wd_age / wd_ttl) * 4.0), 0, 3)
			draw_texture_rect_region(wd_tex, Rect2(float(fx.get("x", 0.0)) - 16.0, float(fx.get("y", 0.0)) - 16.0, 32.0, 32.0), Rect2(float(wd_idx * 32), 0.0, 32.0, 32.0), Color.WHITE)
			return
		if fx_kind != "boss_ironroot_warden":
			return
		if ironroot_p2_tex == null or not ironroot_p2_meta.has("animations"):
			return
		var anims: Dictionary = ironroot_p2_meta.get("animations", {})
		if not anims.has("death"):
			return
		var frames: Array = anims["death"].get("frames", [])
		if frames.is_empty():
			return
		var age: float = float(fx.get("age", 0.0))
		var ttl: float = maxf(0.1, float(fx.get("ttl", 2.3)))
		var anim_dur: float = 1.8
		var idx: int = clampi(int((age / anim_dur) * float(frames.size())), 0, frames.size() - 1)
		var alpha: float = 1.0 if age < anim_dur else clampf(1.0 - ((age - anim_dur) / maxf(0.05, ttl - anim_dur)), 0.0, 1.0)
		var f: Dictionary = frames[idx]
		var fw: float = float(f.get("w", 224))
		var fh: float = float(f.get("h", 208))
		var spr_scale: float = float(ironroot_p2_meta.get("scale", 1.0))
		var anchor: Dictionary = ironroot_p2_meta.get("anchor", {"x": 112.0, "y": 204.0})
		var ax: float = float(anchor.get("x", 112.0)) * spr_scale
		var ay: float = float(anims["death"].get("anchorY", anchor.get("y", 204.0))) * spr_scale
		var src_rect: Rect2 = Rect2(float(f.get("x", 0)), float(f.get("y", 0)), fw, fh)
		var fx_facing: float = float(int(fx.get("facing", 1)))
		draw_set_transform(Vector2(float(fx.get("x", 0.0)), float(fx.get("y", 0.0))), 0.0, Vector2(fx_facing, 1.0))
		draw_texture_rect_region(ironroot_p2_tex, Rect2(-ax, -ay, fw * spr_scale, fh * spr_scale), src_rect, Color(1.0, 1.0, 1.0, alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


	func _draw_ironroot_warden(e: EnemyEntity, flash: bool) -> void:
		var use_p2: bool = (e.phase == 2 and e.state != "phase2_roar" and ironroot_p2_tex != null and ironroot_p2_meta.has("animations"))
		var target_state: String = "stagger" if e.is_staggered() else (e.state if e.state != "idle" else ("walk" if absf(e.vel.x) > 6.0 else "idle"))
		if use_p2 and not (ironroot_p2_meta.get("animations", {}) as Dictionary).has(target_state):
			use_p2 = false
		var active_tex: Texture2D = ironroot_p2_tex if use_p2 else ironroot_tex
		var active_meta: Dictionary = ironroot_p2_meta if use_p2 else ironroot_meta
		var anims: Dictionary = active_meta.get("animations", {})
		var anim_name: String = "idle"
		var frame_idx: int = 0
		var bob_y: float = 0.0
		var squash_y: float = 1.0
		if e.is_staggered() and anims.has("stagger"):
			anim_name = "stagger"
			var scnt: int = int(anims["stagger"].get("frameCount", 1))
			if scnt >= 4:
				var total_dur: float = 2.5
				var elapsed: float = maxf(0.0, total_dur - e.stagger_timer)
				if elapsed < 0.35:
					frame_idx = 0
				elif e.stagger_timer <= 0.30:
					frame_idx = 3
				elif e.stagger_timer <= 0.55:
					frame_idx = 2
				else:
					frame_idx = 1 + (int((elapsed - 0.35) * 4.0) % 2)
			else:
				frame_idx = int(e.anim_time * 4.0) % maxi(1, scnt)
			squash_y = 1.0
		elif e.state != "idle" and anims.has(e.state):
			anim_name = e.state
			var acnt: int = int(anims[e.state].get("frameCount", 1))
			var state_durs: Dictionary = {
				"sweep_windup": 0.35,
				"sweep_hit": 0.30,
				"slam_hold": 0.75,
				"slam_impact": 0.38,
				"spikes_cast": 1.08,
				"charge_windup": 0.50,
				"phase2_roar": 0.80
			}
			if state_durs.has(e.state) and acnt > 1:
				var dur: float = float(state_durs[e.state])
				var prog: float = clampf(1.0 - (e.state_timer / dur), 0.0, 0.999)
				frame_idx = int(prog * float(acnt))
			else:
				frame_idx = int(e.anim_time * 9.0) % maxi(1, acnt)
		elif absf(e.vel.x) > 6.0 and anims.has("walk"):
			anim_name = "walk"
			var wcnt: int = int(anims["walk"].get("frameCount", 1))
			frame_idx = int(e.anim_time * 9.5) % maxi(1, wcnt)
			bob_y = 0.0
		elif anims.has("idle"):
			anim_name = "idle"
			var icnt: int = int(anims["idle"].get("frameCount", 1))
			frame_idx = int(e.anim_time * 5.5) % maxi(1, icnt)

		var anim_dict: Dictionary = anims.get(anim_name, anims.get("idle", {}))
		var frames: Array = anim_dict.get("frames", [])
		if frames.is_empty():
			return
		var f: Dictionary = frames[clampi(frame_idx, 0, frames.size() - 1)]
		var fw: float = float(f.get("w", 224))
		var fh: float = float(f.get("h", 208))
		var spr_scale: float = float(active_meta.get("scale", 1.0))
		var anchor: Dictionary = active_meta.get("anchor", {"x": 112.0, "y": 204.0})
		var ax: float = float(anchor.get("x", 112.0)) * spr_scale
		var ay: float = float(anim_dict.get("anchorY", anchor.get("y", 204.0))) * spr_scale
		var draw_w: float = fw * spr_scale
		var draw_h: float = fh * spr_scale
		var src_rect: Rect2 = Rect2(float(f.get("x", 0)), float(f.get("y", 0)), fw, fh)

		var tint: Color = Color(2.0, 2.0, 2.0, 1.0) if flash else _sample_light_at(e.pos)
		draw_set_transform(Vector2(e.pos.x, e.pos.y + e.half_h() + bob_y), 0.0, Vector2(float(e.facing), squash_y))
		draw_texture_rect_region(active_tex, Rect2(-ax, -ay, draw_w, draw_h), src_rect, tint)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


	func _draw_viajante(pl: PlayerEntity, tint: Color) -> void:
		const PLAYER_VISUAL_SCALE: float = 1.15 # Slightly larger character -> smaller relative block ratio without breaking 16x16 grid
		var pl_pos: Vector2 = Vector2(roundf(pl.pos.x), roundf(pl.pos.y + pl.step_visual_offset_y))
		var held_id: String = pl.get_selected_item_id()
		var active_item_id: String = held_id if not held_id.is_empty() else (pl.last_used_item_id if pl.attack_anim_timer > 0.0 else "")
		var active_item_def: Dictionary = data_loader.get_item(active_item_id) if (data_loader != null and not active_item_id.is_empty()) else {}
		var w_style: String = str(active_item_def.get("weapon_anim_style", ""))
		var use_weapon_sheet: bool = (pl.dodge_timer <= 0.0 and not w_style.is_empty() and viajante_weapon_sheets.has(w_style))
		var anim_dur: float = maxf(0.10, pl.use_anim_duration)
		var use_t: float = clampf(1.0 - (pl.attack_anim_timer / anim_dur), 0.0, 0.999) if pl.attack_anim_timer > 0.0 else 0.0
		var active_tex: Texture2D = viajante_tex
		var active_meta: Dictionary = viajante_meta
		var use_parry_sheet: bool = (pl.is_parrying() and pl.dodge_timer <= 0.0 and viajante_parry_tex != null and viajante_parry_meta.has("animations"))
		var use_climb_sheet: bool = (not use_parry_sheet and pl.on_ladder and pl.dodge_timer <= 0.0 and pl.attack_anim_timer <= 0.0 and viajante_climb_tex != null and viajante_climb_meta.has("animations"))
		if use_parry_sheet:
			active_tex = viajante_parry_tex
			active_meta = viajante_parry_meta
		elif use_climb_sheet:
			active_tex = viajante_climb_tex
			active_meta = viajante_climb_meta
		elif use_weapon_sheet:
			var ws: Dictionary = viajante_weapon_sheets[w_style]
			active_tex = ws["tex"] as Texture2D
			active_meta = ws["meta"] as Dictionary

		var anims: Dictionary = active_meta.get("animations", {})
		var anim_name: String = "idle"
		var frame_idx: int = 0

		if use_parry_sheet and anims.has("parry"):
			anim_name = "parry"
			var cnt: int = int(anims["parry"].get("frameCount", 1))
			var pt: float = clampf(1.0 - (pl.parry_window / PlayerEntity.PARRY_DURATION), 0.0, 0.999)
			frame_idx = int(pt * float(cnt))
		elif use_climb_sheet and anims.has("climb"):
			anim_name = "climb"
			var cnt: int = int(anims["climb"].get("frameCount", 1))
			frame_idx = (int(absf(pl.pos.y) / 10.0) % maxi(1, cnt)) if absf(pl.vel.y) > 4.0 else 1
		elif pl.dodge_timer > 0.0 and anims.has("dodge"):
			anim_name = "dodge"
			var t: float = clampf(1.0 - (pl.dodge_timer / GridPhysics.DODGE_DURATION), 0.0, 0.999)
			# Frames 1..3 of dodge in the imported spritesheet are undersized; use crisp frames 0 and 4 + cyan dash trail
			frame_idx = 0 if t < 0.72 else 4
		elif pl.attack_anim_timer > 0.0 and anims.has("attack"):
			anim_name = "attack"
			var cnt: int = int(anims["attack"].get("frameCount", 1))
			frame_idx = int(use_t * float(cnt))
		elif not pl.on_ground and anims.has("jump"):
			anim_name = "jump"
			var cnt: int = int(anims["jump"].get("frameCount", 1))
			if pl.vel.y < -40.0:
				frame_idx = 0
			elif pl.vel.y <= 40.0 and cnt >= 2:
				frame_idx = 1
			else:
				frame_idx = cnt - 1
		elif absf(pl.vel.x) > 5.0 and anims.has("move"):
			anim_name = "move"
			var cnt: int = int(anims["move"].get("frameCount", 1))
			frame_idx = int(pl.walk_anim_time * 10.0) % maxi(1, cnt)
		elif anims.has("idle"):
			anim_name = "idle"
			var cnt: int = int(anims["idle"].get("frameCount", 1))
			frame_idx = int(pl.anim_time * 5.0) % maxi(1, cnt)

		var anim_dict: Dictionary = anims.get(anim_name, {})
		var frames: Array = anim_dict.get("frames", [])
		if frames.is_empty():
			return
		var f: Dictionary = frames[clampi(frame_idx, 0, frames.size() - 1)]
		var fw: float = float(f.get("w", 80))
		var fh: float = float(f.get("h", 64))
		var spr_scale: float = float(active_meta.get("scale", 1.0))
		var anchor: Dictionary = active_meta.get("anchor", {"x": 25.0, "y": 62.0})
		var ax: float = float(anchor.get("x", 25.0)) * spr_scale
		var ay: float = float(anchor.get("y", 62.0)) * spr_scale

		var draw_w: float = fw * spr_scale
		var draw_h: float = fh * spr_scale
		var src_rect: Rect2 = Rect2(float(f.get("x", 0)), float(f.get("y", 0)), fw, fh)
		if pl.dodge_timer > 0.0:
			for step_idx in [2, 1]:
				var trail_x: float = roundf(pl_pos.x - float(pl.dodge_dir) * float(step_idx) * 10.0)
				draw_set_transform(Vector2(trail_x, pl_pos.y + PlayerEntity.HALF_H), 0.14 * float(pl.facing), Vector2(float(pl.facing) * PLAYER_VISUAL_SCALE, PLAYER_VISUAL_SCALE))
				draw_texture_rect_region(active_tex, Rect2(-ax, -ay, draw_w, draw_h), src_rect, Color(0.0, 0.90, 1.0, 0.28 / float(step_idx)))
			draw_set_transform(Vector2(pl_pos.x, pl_pos.y + PlayerEntity.HALF_H), 0.16 * float(pl.facing), Vector2(float(pl.facing) * PLAYER_VISUAL_SCALE, PLAYER_VISUAL_SCALE))
			draw_texture_rect_region(active_tex, Rect2(-ax, -ay, draw_w, draw_h), src_rect, Color(0.60, 0.98, 1.0, 0.95))
		else:
			draw_set_transform(Vector2(pl_pos.x, pl_pos.y + PlayerEntity.HALF_H), 0.0, Vector2(float(pl.facing) * PLAYER_VISUAL_SCALE, PLAYER_VISUAL_SCALE))
			draw_texture_rect_region(active_tex, Rect2(-ax, -ay, draw_w, draw_h), src_rect, tint)

		# Armor overlay layers (layered equipment)
		if pl.dodge_timer <= 0.0:
			_draw_armor_layers(pl, tint)

		# Equipped item in hand (shown while attacking/using or parrying, including last consumed stack item)
		var should_draw_item: bool = bool(active_meta.get("draw_equipped_item", not use_weapon_sheet))
		var used_custom_weapon_sheet: bool = false
		if should_draw_item and (pl.attack_anim_timer > 0.0 or use_parry_sheet) and not active_item_id.is_empty() and pl.dodge_timer <= 0.0:
			if weapon_sheets.has(active_item_id):
				var ws_entry: Dictionary = weapon_sheets[active_item_id]
				var w_tex: Texture2D = ws_entry.get("tex", null) as Texture2D
				var w_meta: Dictionary = ws_entry.get("meta", {})
				var poses: Dictionary = w_meta.get("poses", {})
				if w_tex != null and not poses.is_empty():
					used_custom_weapon_sheet = true
					var bob_y: float = -1.0 if (absf(pl.vel.x) > 5.0 and pl.on_ground and pl.attack_anim_timer <= 0.0 and int(pl.walk_anim_time * 10.0) % 2 == 0) else 0.0
					var hand_local: Vector2 = Vector2(-4.0, -20.0 + bob_y)
					var pose_name: String = "low"
					var rot_deg: float = 0.0
					if f.has("hand") and typeof(f["hand"]) == TYPE_DICTIONARY:
						var hd: Dictionary = f["hand"]
						hand_local = Vector2(float(hd.get("x", 8.0)), float(hd.get("y", -21.0)))
						pose_name = str(hd.get("pose", "carry"))
						rot_deg = float(hd.get("rot_deg", 0.0))
					else:
						hand_local = Vector2(10.0, -23.0)
						if use_t < 0.22:
							pose_name = "carry"
						elif use_t < 0.48:
							pose_name = "horiz"
						elif use_t < 0.82:
							pose_name = "slash"
						else:
							pose_name = "low"
						rot_deg = 0.0
					var pose_d: Dictionary = poses.get(pose_name, poses.get("carry", {}))
					var pw: float = float(pose_d.get("w", 48))
					var ph: float = float(pose_d.get("h", 48))
					var piv: Dictionary = pose_d.get("pivot", {"x": 16.0, "y": 32.0})
					var px: float = float(piv.get("x", 16.0))
					var py: float = float(piv.get("y", 32.0))
					var w_src: Rect2 = Rect2(float(pose_d.get("x", 0)), float(pose_d.get("y", 0)), pw, ph)
					draw_set_transform(Vector2(pl_pos.x + hand_local.x * float(pl.facing), pl_pos.y + PlayerEntity.HALF_H + hand_local.y), deg_to_rad(rot_deg) * float(pl.facing), Vector2(float(pl.facing), 1.0))
					draw_texture_rect_region(w_tex, Rect2(-px, -py, pw, ph), w_src, tint)
			else:
				var spr: Dictionary = _resolve_equipped_sprite(active_item_id)
				var h_tex: Texture2D = spr.get("tex", null) as Texture2D
				if h_tex != null:
					var h_src: Rect2 = spr.get("src", Rect2())
					var is_eq_32: bool = (h_tex == equipped_tex)
					var use_style: String = str(active_item_def.get("use_style", "swing"))
					var pose: Dictionary = _compute_item_use_pose(use_style, use_t)
					var hand_local: Vector2 = pose["pos"] as Vector2
					var swing_ang: float = float(pose["angle"])
					if f.has("hand") and typeof(f["hand"]) == TYPE_DICTIONARY and (use_parry_sheet or use_style == "swing" or use_style == "heavy_swing"):
						var hd: Dictionary = f["hand"]
						hand_local = Vector2(float(hd.get("x", hand_local.x)), float(hd.get("y", hand_local.y)))
						if hd.has("rot_deg"):
							swing_ang = deg_to_rad(float(hd.get("rot_deg", 0.0)))
						else:
							swing_ang = float(hd.get("angle", swing_ang))
					draw_set_transform(Vector2(pl_pos.x + hand_local.x * float(pl.facing), pl_pos.y + PlayerEntity.HALF_H + hand_local.y), swing_ang * float(pl.facing), Vector2(float(pl.facing), 1.0))
					var dest_r: Rect2 = Rect2(-4.0, -20.0, 24.0, 24.0) if is_eq_32 else Rect2(-2.0, -14.0, 16.0, 16.0)
					draw_texture_rect_region(h_tex, dest_r, h_src, tint)

		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		if should_draw_item and pl.attack_anim_timer > 0.0 and pl.dodge_timer <= 0.0 and not active_item_def.is_empty():
			if not used_custom_weapon_sheet or str(active_item_def.get("vfx", "")) == "dagger_slash":
				_draw_attack_vfx(pl, active_item_def)


	func _compute_item_use_pose(use_style: String, t: float) -> Dictionary:
		if use_style == "heavy_swing":
			if t < 0.35:
				return {"pos": Vector2(8.0, -26.0), "angle": lerpf(-0.90, -1.65, t / 0.35)}
			return {"pos": Vector2(12.0, -22.0), "angle": lerpf(-1.65, 1.35, (t - 0.35) / 0.65)}
		if use_style == "thrust":
			return {"pos": Vector2(10.0 + sin(t * PI) * 14.0, -22.0), "angle": 0.18}
		if use_style == "bow_draw":
			return {"pos": Vector2(13.0 - sin(t * PI) * 3.0, -24.0), "angle": 0.0}
		if use_style == "cast_raise":
			return {"pos": Vector2(11.0, -24.0 - sin(t * PI) * 9.0), "angle": -0.55}
		if use_style == "throw_arc":
			return {"pos": Vector2(10.0 + t * 6.0, -26.0 + t * 5.0), "angle": lerpf(-1.5, 0.6, t)}
		if use_style == "tool_swing":
			return {"pos": Vector2(10.0, -24.0), "angle": lerpf(-1.15, 0.95, t)}
		if use_style == "drink":
			var lift: float = sin(t * PI)
			return {"pos": Vector2(6.0, -27.0 - lift * 4.0), "angle": -0.85 * lift}
		if use_style == "raise_channel":
			return {"pos": Vector2(4.0, -34.0 - sin(t * PI) * 8.0), "angle": sin(t * PI * 2.0) * 0.15}
		return {"pos": Vector2(10.0, -24.0), "angle": lerpf(-1.25, 1.15, t)}


	func _draw_attack_vfx(pl: PlayerEntity, item_def: Dictionary) -> void:
		var vfx: String = str(item_def.get("vfx", ""))
		if vfx.is_empty() or vfx == "impact":
			return
		var anim_dur: float = maxf(0.10, pl.use_anim_duration)
		var t: float = clampf(1.0 - (pl.attack_anim_timer / anim_dur), 0.0, 1.0)
		var alpha: float = clampf(1.0 - t * 0.85, 0.15, 0.95)
		var center: Vector2 = pl.pos + Vector2(float(pl.facing) * 20.0, -2.0)
		var ang_start: float = -1.2 if pl.facing > 0 else PI - 1.2
		var ang_end: float = 1.1 if pl.facing > 0 else PI + 1.1
		if vfx == "slash":
			draw_arc(center, 26.0, ang_start, ang_end, 12, Color(0.50, 0.95, 1.0, alpha), 3.0)
		elif vfx == "heavy_slash":
			draw_arc(center, 36.0, ang_start, ang_end, 14, Color(1.0, 0.72, 0.18, alpha), 5.0)
			draw_arc(center, 32.0, ang_start, ang_end, 14, Color(0.0, 0.92, 1.0, alpha), 2.0)
		elif vfx == "dagger_slash":
			if vfx_sheets.has("dagger_bleed_vfx"):
				var de: Dictionary = vfx_sheets["dagger_bleed_vfx"]
				var d_tex: Texture2D = de["tex"] as Texture2D
				var df: int = clampi(int(t * 4.0), 0, 3)
				draw_set_transform(pl.pos + Vector2(float(pl.facing) * 24.0, -4.0), 0.0, Vector2(float(pl.facing), 1.0))
				draw_texture_rect_region(d_tex, Rect2(-24.0, -24.0, 48.0, 48.0), Rect2(float(df * 48), 0.0, 48.0, 48.0), Color.WHITE)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				draw_line(center + Vector2(float(-pl.facing) * 6.0, -14.0), center + Vector2(float(pl.facing) * 22.0, 10.0), Color(1.0, 0.25, 0.45, alpha), 3.0)
		elif vfx == "bow_release":
			draw_circle(pl.pos + Vector2(float(pl.facing) * 18.0, -4.0), 6.0 * (1.0 - t), Color(0.50, 0.95, 1.0, alpha))
		elif vfx == "magic_cast":
			draw_arc(pl.pos + Vector2(float(pl.facing) * 18.0, -8.0), 8.0 + 16.0 * t, 0.0, TAU, 16, Color(0.0, 0.92, 1.0, alpha), 2.0)
		elif vfx == "heal_cast":
			draw_arc(pl.pos, 14.0 + 28.0 * t, 0.0, TAU, 20, Color(0.20, 0.95, 0.55, alpha), 2.5)
		elif vfx == "sonic_cast":
			draw_arc(pl.pos, 16.0 + 36.0 * t, 0.0, TAU, 20, Color(1.0, 0.78, 0.22, alpha), 3.0)
		elif vfx == "throw":
			draw_arc(pl.pos + Vector2(float(pl.facing) * 14.0, -10.0), 10.0 + 8.0 * t, -1.0, 0.8, 8, Color(0.20, 0.95, 0.45, alpha), 2.0)
		elif vfx == "consume_heal":
			draw_arc(pl.pos, 12.0 + 16.0 * t, 0.0, TAU, 16, Color(0.20, 0.95, 0.50, alpha), 2.5)
			for i in range(3):
				var px: float = pl.pos.x + float(i - 1) * 9.0
				var py: float = pl.pos.y - 6.0 - t * 24.0 - float(i % 2) * 5.0
				draw_circle(Vector2(px, py), 2.5, Color(1.0, 0.32, 0.46, alpha))
		elif vfx == "consume_energy":
			draw_arc(pl.pos, 12.0 + 16.0 * t, 0.0, TAU, 16, Color(0.0, 0.92, 1.0, alpha), 2.5)
			for i in range(3):
				var px: float = pl.pos.x + float(i - 1) * 9.0
				var py: float = pl.pos.y - 6.0 - t * 24.0 - float(i % 2) * 5.0
				draw_circle(Vector2(px, py), 2.5, Color(0.50, 0.96, 1.0, alpha))
		elif vfx == "relic_burst":
			var top_pos: Vector2 = pl.pos + Vector2(0.0, -28.0)
			draw_arc(top_pos, 10.0 + 26.0 * t, 0.0, TAU, 18, Color(1.0, 0.72, 0.18, alpha), 2.5)
			draw_arc(top_pos, 6.0 + 18.0 * t, 0.0, TAU, 16, Color(0.75, 0.38, 1.0, alpha), 2.0)


	func _draw_armor_layers(pl: PlayerEntity, tint: Color) -> void:
		if data_loader == null:
			return
		var bob_y: float = -1.0 if (absf(pl.vel.x) > 5.0 and int(pl.walk_anim_time * 10.0) % 2 == 0) else 0.0
		var head_id: String = str(pl.equipment.get("head", ""))
		if not head_id.is_empty():
			var hdef: Dictionary = data_loader.get_item(head_id)
			var hc: Color = Color.from_string(str(hdef.get("color_hex", "#9AA4B8")), Color.GRAY) * tint
			var ha: Color = Color.from_string(str(hdef.get("accent_hex", "#00E5FF")), Color.CYAN) * tint
			draw_rect(Rect2(-8.0, -44.0 + bob_y, 16.0, 11.0), Color(0.08, 0.06, 0.12))
			draw_rect(Rect2(-7.0, -43.0 + bob_y, 14.0, 9.0), hc)
			draw_rect(Rect2(1.0, -39.0 + bob_y, 6.0, 2.0), ha)

		var body_id: String = str(pl.equipment.get("body", ""))
		if not body_id.is_empty():
			var bdef: Dictionary = data_loader.get_item(body_id)
			var bc: Color = Color.from_string(str(bdef.get("color_hex", "#9AA4B8")), Color.GRAY) * tint
			var ba: Color = Color.from_string(str(bdef.get("accent_hex", "#00E5FF")), Color.CYAN) * tint
			draw_rect(Rect2(-8.0, -31.0 + bob_y, 16.0, 14.0), Color(0.08, 0.06, 0.12))
			draw_rect(Rect2(-7.0, -30.0 + bob_y, 14.0, 12.0), bc)
			draw_rect(Rect2(-2.0, -28.0 + bob_y, 5.0, 6.0), ba)

		var legs_id: String = str(pl.equipment.get("legs", ""))
		if not legs_id.is_empty():
			var ldef: Dictionary = data_loader.get_item(legs_id)
			var lc: Color = Color.from_string(str(ldef.get("color_hex", "#9AA4B8")), Color.GRAY) * tint
			var la: Color = Color.from_string(str(ldef.get("accent_hex", "#00E5FF")), Color.CYAN) * tint
			draw_rect(Rect2(-6.0, -16.0, 5.0, 13.0), lc)
			draw_rect(Rect2(1.0, -16.0, 5.0, 13.0), lc)
			draw_rect(Rect2(-6.0, -6.0, 5.0, 3.0), la)
			draw_rect(Rect2(1.0, -6.0, 5.0, 3.0), la)


	func _draw_npc(n: Dictionary) -> void:
		var npos: Vector2 = Vector2(float(n.get("x", 0.0)), float(n.get("y", 0.0)))
		var n_lit: Color = _sample_light_at(npos)
		var role: String = str(n.get("role", "merchant"))
		var coat: Color = (Color(0.55, 0.28, 0.20) if role == "blacksmith" else Color(0.18, 0.52, 0.36)) * n_lit
		var accent: Color = (Color(1.0, 0.67, 0.0) if role == "blacksmith" else Color(0.50, 0.95, 1.0)) * n_lit
		var rect: Rect2 = Rect2(npos.x - 10.0, npos.y - 22.0, 20.0, 44.0)
		draw_rect(rect.grow(1.0), Color(0.08, 0.06, 0.12))
		draw_rect(Rect2(npos.x - 8.0, npos.y - 21.0, 16.0, 12.0), Color(0.92, 0.76, 0.62) * n_lit)
		draw_rect(Rect2(npos.x - 9.0, npos.y - 9.0, 18.0, 20.0), coat)
		draw_rect(Rect2(npos.x - 7.0, npos.y + 11.0, 14.0, 10.0), Color(0.22, 0.18, 0.24) * n_lit)
		draw_rect(Rect2(npos.x - 3.0, npos.y - 6.0, 6.0, 4.0), accent)


	func _draw_drone(d: Dictionary) -> void:
		var dpos: Vector2 = Vector2(float(d.get("x", 0.0)), float(d.get("y", 0.0)))
		draw_circle(dpos, 9.0, Color(0.0, 0.88, 1.0, 0.24))
		draw_circle(dpos, 5.5, Color(0.08, 0.06, 0.12))
		draw_circle(dpos, 4.0, Color(0.0, 0.90, 1.0))
		draw_circle(dpos + Vector2(-1.0, -1.0), 1.5, Color(0.85, 0.98, 1.0))
		var carry: String = str(d.get("carry_item", ""))
		if not carry.is_empty():
			var spr: Dictionary = _resolve_item_sprite(carry)
			var c_tex: Texture2D = spr.get("tex", null) as Texture2D
			if c_tex != null:
				draw_texture_rect_region(c_tex, Rect2(dpos.x - 5.0, dpos.y + 6.0, 10.0, 10.0), spr.get("src", Rect2()))


	func _draw_zone(z: Dictionary) -> void:
		var zpos: Vector2 = Vector2(float(z.get("x", 0.0)), float(z.get("y", 0.0)))
		var rad: float = float(z.get("radius", 48.0))
		var zkind: String = str(z.get("kind", ""))
		if zkind == "sanctuary":
			if vfx_sheets.has("heal_sanctuary"):
				var he: Dictionary = vfx_sheets["heal_sanctuary"]
				var h_tex: Texture2D = he["tex"] as Texture2D
				var hf: int = int(float(z.get("age", 0.0)) * 6.0) % 4
				draw_arc(zpos, rad, 0.0, TAU, 24, Color(0.25, 0.98, 0.58, 0.30), 1.5)
				draw_texture_rect_region(h_tex, Rect2(zpos.x - 48.0, zpos.y - 60.0, 96.0, 72.0), Rect2(float(hf * 64), 0.0, 64.0, 48.0), Color.WHITE)
			else:
				draw_circle(zpos, rad, Color(0.10, 0.92, 0.48, 0.14))
				draw_arc(zpos, rad, 0.0, TAU, 24, Color(0.25, 0.98, 0.58, 0.75), 2.0)
		elif zkind == "acid_pool":
			if vfx_sheets.has("acid_puddle"):
				var ap: Dictionary = vfx_sheets["acid_puddle"]
				var ap_tex: Texture2D = ap["tex"] as Texture2D
				var ap_age: float = float(z.get("age", 0.0))
				var ap_idx: int = 0 if ap_age < 0.14 else 1 + (int((ap_age - 0.14) * 6.0) % 3)
				draw_texture_rect_region(ap_tex, Rect2(zpos.x - 48.0, zpos.y - 34.0, 96.0, 48.0), Rect2(float(ap_idx * 64), 0.0, 64.0, 32.0), Color.WHITE)
			else:
				draw_rect(Rect2(zpos.x - rad, zpos.y - 4.0, rad * 2.0, 8.0), Color(0.16, 0.88, 0.38, 0.55))
				draw_arc(zpos, rad * 0.7, 0.0, PI, 12, Color(0.55, 1.0, 0.45, 0.50), 1.5)
		elif zkind == "bard_wave":
			var prog: float = clampf(float(z.get("age", 0.0)) / maxf(0.1, float(z.get("max_age", 0.65))), 0.0, 1.0)
			if vfx_sheets.has("sonic_wave"):
				var we: Dictionary = vfx_sheets["sonic_wave"]
				var w_tex: Texture2D = we["tex"] as Texture2D
				var wf: int = clampi(int(prog * 4.0), 0, 3)
				var off_x: float = 12.0 + rad * prog * 0.65
				draw_set_transform(Vector2(zpos.x + off_x, zpos.y - 6.0), 0.0, Vector2.ONE)
				draw_texture_rect_region(w_tex, Rect2(-24.0, -24.0, 48.0, 48.0), Rect2(float(wf * 48), 0.0, 48.0, 48.0), Color(1.0, 1.0, 1.0, 1.0 - prog * 0.35))
				draw_set_transform(Vector2(zpos.x - off_x, zpos.y - 6.0), 0.0, Vector2(-1.0, 1.0))
				draw_texture_rect_region(w_tex, Rect2(-24.0, -24.0, 48.0, 48.0), Rect2(float(wf * 48), 0.0, 48.0, 48.0), Color(1.0, 1.0, 1.0, 1.0 - prog * 0.35))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				draw_arc(zpos, rad * prog, 0.0, TAU, 24, Color(1.0, 0.78, 0.20, 1.0 - prog), 3.0)


	func _draw_ally(a: Dictionary) -> void:
		var apos: Vector2 = Vector2(float(a.get("x", 0.0)), float(a.get("y", 0.0)))
		var akind: String = str(a.get("kind", "wisp"))
		if akind == "wisp":
			if vfx_sheets.has("rune_wisp"):
				var rw: Dictionary = vfx_sheets["rune_wisp"]
				var r_tex: Texture2D = rw["tex"] as Texture2D
				var rf: int = int(Time.get_ticks_msec() / 140) % 4
				draw_texture_rect_region(r_tex, Rect2(apos.x - 16.0, apos.y - 16.0, 32.0, 32.0), Rect2(float(rf * 32), 0.0, 32.0, 32.0), Color.WHITE)
			else:
				draw_circle(apos, 8.0, Color(0.0, 0.92, 1.0, 0.26))
				draw_circle(apos, 4.5, Color(0.0, 0.92, 1.0))
				draw_circle(apos, 2.0, Color(0.90, 1.0, 1.0))
		else:
			var t_lit: Color = _sample_light_at(apos)
			if vfx_sheets.has("wood_turret"):
				var wt: Dictionary = vfx_sheets["wood_turret"]
				var t_tex: Texture2D = wt["tex"] as Texture2D
				var tf: int = 0
				var fa: float = float(a.get("fire_anim", 0.0))
				if fa > 0.30:
					tf = 1
				elif fa > 0.14:
					tf = 2
				elif fa > 0.0:
					tf = 3
				draw_texture_rect_region(t_tex, Rect2(apos.x - 24.0, apos.y - 36.0, 48.0, 48.0), Rect2(float(tf * 48), 0.0, 48.0, 48.0), t_lit)
			else:
				draw_rect(Rect2(apos.x - 8.0, apos.y + 4.0, 16.0, 6.0), Color(0.45, 0.50, 0.60) * t_lit)
				draw_rect(Rect2(apos.x - 6.0, apos.y - 6.0, 12.0, 10.0), Color(0.78, 0.42, 0.22) * t_lit)
				draw_circle(apos + Vector2(0.0, -3.0), 3.5, Color(0.0, 0.92, 1.0))


	func _get_drop_glow(item_id: String) -> Color:
		if item_id in ["neo_crystal", "neo_table", "energy_elixir", "voltaic_core", "voltaic_seal", "core_tear"]:
			return Color(0.0, 0.9, 1.0, 0.25)
		if item_id in ["abyss_crystal", "abyssal_core", "abyssal_seal", "sovereign_core", "sovereign_seal"]:
			return Color(0.72, 0.28, 1.0, 0.28)
		if item_id in ["torch", "furnace", "ironroot_core", "ironroot_seal"]:
			return Color(1.0, 0.67, 0.0, 0.28)
		return Color(0, 0, 0, 0)


	func _resolve_equipped_sprite(item_id: String) -> Dictionary:
		if data_loader == null or not data_loader.items_by_id.has(item_id):
			return {}
		var it: Dictionary = data_loader.get_item(item_id)
		var ec: Variant = it.get("equipped_coords", null)
		if typeof(ec) == TYPE_ARRAY and ec.size() == 2 and equipped_tex != null:
			return {"tex": equipped_tex, "src": Rect2(float(int(ec[0]) * 32), float(int(ec[1]) * 32), 32.0, 32.0)}
		return _resolve_item_sprite(item_id)


	func _resolve_item_sprite(item_id: String) -> Dictionary:
		if item_icons.has(item_id):
			var itex: Texture2D = item_icons[item_id] as Texture2D
			if itex != null:
				return {"tex": itex, "src": Rect2(0.0, 0.0, float(itex.get_width()), float(itex.get_height())), "drop_size": 15.0}
		if weapon_sheets.has(item_id):
			var ws_e: Dictionary = weapon_sheets[item_id]
			var ws_t: Texture2D = ws_e.get("tex", null) as Texture2D
			if ws_t != null:
				return {"tex": ws_t, "src": Rect2(8.0, 8.0, 32.0, 32.0)}
		if data_loader == null or not data_loader.items_by_id.has(item_id):
			return {}
		var it: Dictionary = data_loader.get_item(item_id)
		var ic: Variant = it.get("icon_coords", null)
		if typeof(ic) == TYPE_ARRAY and ic.size() == 2 and items_tex != null:
			return {"tex": items_tex, "src": Rect2(float(int(ic[0]) * 16), float(int(ic[1]) * 16), 16.0, 16.0)}
		var pb: Variant = it.get("place_block", null)
		if pb != null and tiles_tex != null:
			var bid: int = data_loader.get_block_id(str(pb))
			var bdef: Dictionary = data_loader.get_block(bid)
			var ac: Variant = bdef.get("atlas_coords", null)
			if typeof(ac) == TYPE_ARRAY and ac.size() == 2:
				return {"tex": tiles_tex, "src": Rect2(float(int(ac[0]) * 16), float(int(ac[1]) * 16), 16.0, 16.0)}
		return {}
