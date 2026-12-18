class_name WorldRenderer
extends Node2D

## Code-first 2D renderer: TileMapLayers, RGB tile lighting, drops, enemies, boss & players.

const TILE_SIZE: int = 16

var data_loader: DataLoader
var wall_layer: TileMapLayer
var block_layer: TileMapLayer
var light_overlay: Node2D
var entity_overlay: Node2D

var _player_tex: Texture2D
var _viajante_tex: Texture2D
var _viajante_meta: Dictionary = {}
var _tiles_tex: Texture2D
var _items_tex: Texture2D
var _equipped_tex: Texture2D
var _atlas_coords_by_id: Dictionary = {} # block_id -> Vector2i
var _rendered_chunks: Dictionary = {} # Vector2i -> bool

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
	_tiles_tex = ArtLoader.load_texture("res://assets/tileset.png")
	_items_tex = ArtLoader.load_texture("res://assets/items.png")
	_equipped_tex = ArtLoader.load_texture("res://assets/equipped_items.png")
	_build_layers()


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

	wall_layer = TileMapLayer.new()
	wall_layer.name = "WallLayer"
	wall_layer.tile_set = tileset
	wall_layer.modulate = Color(0.65, 0.65, 0.72, 1.0)
	add_child(wall_layer)

	block_layer = TileMapLayer.new()
	block_layer.name = "BlockLayer"
	block_layer.tile_set = tileset
	add_child(block_layer)

	light_overlay = _LightOverlayNode.new()
	light_overlay.name = "LightOverlay"
	add_child(light_overlay)

	entity_overlay = _EntityOverlayNode.new()
	entity_overlay.name = "EntityOverlay"
	add_child(entity_overlay)


func clear_world() -> void:
	_rendered_chunks.clear()
	_chunk_mgr = null
	if wall_layer != null:
		wall_layer.clear()
	if block_layer != null:
		block_layer.clear()
	if light_overlay != null:
		light_overlay.queue_redraw()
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
	cosmetics_info: Dictionary = {}
) -> void:
	_chunk_mgr = chunk_mgr
	_players = players
	_camera_pos = cam_pos
	_cursor_tile = cursor_tile
	_cursor_valid = cursor_valid

	if chunk_mgr != null:
		for cc_val in chunk_mgr.chunks.keys():
			var cc: Vector2i = cc_val
			var ch: Chunk = chunk_mgr.chunks[cc] as Chunk
			if not _rendered_chunks.has(cc) or ch.dirty_render:
				_paint_chunk(ch)
				ch.dirty_render = false
				_rendered_chunks[cc] = true

	if light_overlay is _LightOverlayNode:
		var lo: _LightOverlayNode = light_overlay as _LightOverlayNode
		lo.chunk_mgr = chunk_mgr
		lo.cam_pos = cam_pos
		lo.queue_redraw()

	if entity_overlay is _EntityOverlayNode:
		var eo: _EntityOverlayNode = entity_overlay as _EntityOverlayNode
		eo.data_loader = data_loader
		eo.players = players
		eo.drops = drops
		eo.enemies = enemies
		eo.projectiles = projectiles
		eo.npcs = npcs
		eo.drones = drones
		eo.allies = allies
		eo.zones = zones
		eo.player_tex = _player_tex
		eo.viajante_tex = _viajante_tex
		eo.viajante_meta = _viajante_meta
		eo.tiles_tex = _tiles_tex
		eo.items_tex = _items_tex
		eo.equipped_tex = _equipped_tex
		eo.cursor_tile = cursor_tile
		eo.cursor_valid = cursor_valid
		eo.cursor_can_mine = cursor_can_mine
		eo.mine_info = mine_info
		eo.particles = particles
		eo.floating_texts = floating_texts
		eo.cosmetics_info = cosmetics_info
		eo.queue_redraw()


func _paint_chunk(chunk: Chunk) -> void:
	var base_wx: int = chunk.coords.x * Chunk.SIZE
	var base_wy: int = chunk.coords.y * Chunk.SIZE
	for ly in range(Chunk.SIZE):
		for lx in range(Chunk.SIZE):
			var pos_t: Vector2i = Vector2i(base_wx + lx, base_wy + ly)
			var wid: int = chunk.get_wall(lx, ly)
			if wid > 0 and _atlas_coords_by_id.has(wid):
				wall_layer.set_cell(pos_t, 0, _atlas_coords_by_id[wid])
			else:
				wall_layer.erase_cell(pos_t)

			var bid: int = chunk.get_block(lx, ly)
			if bid > 0 and _atlas_coords_by_id.has(bid):
				block_layer.set_cell(pos_t, 0, _atlas_coords_by_id[bid])
			else:
				block_layer.erase_cell(pos_t)


class _LightOverlayNode extends Node2D:
	var chunk_mgr: ChunkManager
	var cam_pos: Vector2 = Vector2.ZERO

	func _init() -> void:
		var mat: CanvasItemMaterial = CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
		material = mat

	func _draw() -> void:
		if chunk_mgr == null:
			return
		var center_tx: int = floori(cam_pos.x / 16.0)
		var center_ty: int = floori(cam_pos.y / 16.0)
		var half_w: int = 44
		var half_h: int = 28
		for wy in range(center_ty - half_h, center_ty + half_h + 1):
			for wx in range(center_tx - half_w, center_tx + half_w + 1):
				var cc: Vector2i = ChunkManager.world_to_chunk(wx, wy)
				if not chunk_mgr.chunks.has(cc):
					continue
				var ch: Chunk = chunk_mgr.chunks[cc] as Chunk
				var lc: Vector2i = ChunkManager.world_to_local(wx, wy)
				var col: Color = ch.get_light_color(lc.x, lc.y)
				if ch.get_block(lc.x, lc.y) == 0 and ch.get_wall(lc.x, lc.y) == 0 and col.r > 0.9:
					continue
				draw_rect(Rect2(float(wx * 16), float(wy * 16), 16.0, 16.0), col)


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
	var viajante_tex: Texture2D
	var viajante_meta: Dictionary = {}
	var tiles_tex: Texture2D
	var items_tex: Texture2D
	var equipped_tex: Texture2D
	var cursor_tile: Vector2i = Vector2i.ZERO
	var cursor_valid: bool = false
	var cursor_can_mine: bool = true
	var mine_info: Dictionary = {}
	var particles: Array = []
	var floating_texts: Array = []
	var cosmetics_info: Dictionary = {}
	var _cursor_style: StyleBoxFlat

	func _draw() -> void:
		if cursor_valid:
			var rect: Rect2 = Rect2(float(cursor_tile.x * 16), float(cursor_tile.y * 16), 16.0, 16.0)
			if _cursor_style == null:
				_cursor_style = StyleBoxFlat.new()
				_cursor_style.set_corner_radius_all(2)
				_cursor_style.set_border_width_all(1)
			_cursor_style.bg_color = Color(0.0, 0.9, 1.0, 0.14) if cursor_can_mine else Color(1.0, 0.42, 0.25, 0.18)
			_cursor_style.border_color = Color(0.0, 0.9, 1.0, 0.85) if cursor_can_mine else Color(1.0, 0.42, 0.25, 0.90)
			_cursor_style.draw(get_canvas_item(), rect)

		if bool(mine_info.get("valid", false)):
			var mt: Vector2i = mine_info.get("tile", Vector2i.ZERO)
			var mratio: float = float(mine_info.get("ratio", 0.0))
			if mratio > 0.0:
				var mr: Rect2 = Rect2(float(mt.x * 16), float(mt.y * 16), 16.0, 16.0)
				draw_rect(mr, Color(0.08, 0.06, 0.12, 0.35 + 0.35 * mratio), true)
				draw_line(mr.position + Vector2(3, 3), mr.position + Vector2(3 + 10 * mratio, 3 + 10 * mratio), Color(0.95, 0.95, 1.0, 0.85), 1.5)
				draw_rect(Rect2(mr.position.x + 1.0, mr.position.y + 13.0, 14.0 * mratio, 2.0), Color(0.0, 0.92, 1.0))

		# Class Zones (Sanctuary, Acid Pool, Bard Wave)
		for z_val in zones:
			_draw_zone(z_val as Dictionary)

		# Physical item drops
		for d_val in drops.values():
			var d: ItemDrop = d_val as ItemDrop
			var bob: float = sin(d.age * 4.5 + float(d.id)) * 1.4
			var draw_pos: Vector2 = d.pos + Vector2(0.0, bob)
			var glow_col: Color = _get_drop_glow(d.item_id)
			if glow_col.a > 0.0:
				draw_circle(draw_pos, 7.0, glow_col)

			var tex_and_src: Dictionary = _resolve_item_sprite(d.item_id)
			var tex: Texture2D = tex_and_src.get("tex", null) as Texture2D
			var src: Rect2 = tex_and_src.get("src", Rect2())
			var dest: Rect2 = Rect2(draw_pos.x - 6.0, draw_pos.y - 6.0, 12.0, 12.0)
			if tex != null:
				draw_texture_rect_region(tex, dest, src)
			else:
				draw_rect(dest, Color(0.95, 0.85, 0.35))

		# Enemies & Boss 01
		for e_val in enemies.values():
			var e: EnemyEntity = e_val as EnemyEntity
			_draw_enemy(e)

		# Projectiles & Boss Hazards
		for pr_val in projectiles:
			var pr: Dictionary = pr_val
			_draw_projectile(pr)

		# Resident NPCs, Floating Neo-Drones, Summoner Wisps & Engineer Turrets
		for n_val in npcs:
			_draw_npc(n_val as Dictionary)
		for dr_val in drones:
			_draw_drone(dr_val as Dictionary)
		for al_val in allies:
			_draw_ally(al_val as Dictionary)

		# Players
		for p_val in players.values():
			var pl: PlayerEntity = p_val as PlayerEntity
			var tint: Color = Color.WHITE
			if pl.hurt_timer > 0.25:
				tint = Color(1.0, 0.45, 0.45, 0.95)
			elif pl.stealth_timer > 0.0:
				tint = Color(0.65, 0.45, 1.0, 0.65)
			elif pl.is_invulnerable():
				tint = Color(0.5, 0.95, 1.0, 0.9)

			if pl.bard_buff_timer > 0.0:
				draw_arc(pl.pos + Vector2(0.0, 4.0), 22.0, 0.0, TAU, 16, Color(1.0, 0.80, 0.22, 0.55), 1.5)

			var is_local_cos: bool = (pl.peer_id == int(cosmetics_info.get("local_pid", -1)))
			if is_local_cos:
				if cosmetics_info.has("cape"):
					var cc: Color = cosmetics_info["cape"]
					var cape_x: float = pl.pos.x - float(pl.facing) * 9.0
					draw_rect(Rect2(cape_x - 4.0, pl.pos.y - 10.0, 8.0, 26.0), Color(cc.r, cc.g, cc.b, 0.85))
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
					draw_set_transform(Vector2(pl.pos.x, pl.pos.y + PlayerEntity.HALF_H), 0.0, Vector2(float(pl.facing), 1.0))
					draw_texture_rect_region(player_tex, Rect2(-16.0, -48.0, 32.0, 48.0), src_rect, tint)
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				else:
					draw_rect(Rect2(pl.pos.x - PlayerEntity.HALF_W, pl.pos.y - PlayerEntity.HALF_H, PlayerEntity.WIDTH, PlayerEntity.HEIGHT), tint)

			if pl.is_parrying():
				var arc_pos: Vector2 = pl.pos + Vector2(float(pl.facing) * 16.0, -4.0)
				draw_arc(arc_pos, 18.0, -1.1 if pl.facing > 0 else 2.0, 1.1 if pl.facing > 0 else 4.2, 8, Color(1.0, 0.90, 0.45, 0.9), 2.5)

		# Particles & floating numbers
		for pt_val in particles:
			var pt: Dictionary = pt_val
			var a: float = clampf(1.0 - float(pt["age"]) / maxf(0.05, float(pt["max_age"])), 0.0, 1.0)
			var col: Color = pt["color"]
			var sz: float = float(pt["size"])
			draw_rect(Rect2(float(pt["x"]) - sz * 0.5, float(pt["y"]) - sz * 0.5, sz, sz), Color(col.r, col.g, col.b, a))

		var fnt: Font = ThemeDB.fallback_font
		if fnt != null:
			for ft_val in floating_texts:
				var ft: Dictionary = ft_val
				var a: float = clampf(1.0 - float(ft["age"]) / maxf(0.05, float(ft["max_age"])), 0.0, 1.0)
				var tcol: Color = ft["color"]
				draw_string(fnt, Vector2(float(ft["x"]) - 20.0, float(ft["y"])), str(ft["text"]), HORIZONTAL_ALIGNMENT_CENTER, 40, 11, Color(tcol.r, tcol.g, tcol.b, a))


	func _draw_enemy(e: EnemyEntity) -> void:
		var flash: bool = e.hurt_flash > 0.0
		if e.kind == "slime_voltaic":
			var body_col: Color = Color.WHITE if flash else Color(0.0, 0.88, 1.0, 0.88)
			var r: Rect2 = Rect2(e.pos.x - e.half_w(), e.pos.y - e.half_h(), e.width, e.height)
			draw_rect(r, Color(0.08, 0.06, 0.12), true)
			draw_rect(r.grow(-1.0), body_col, true)
			draw_circle(e.pos + Vector2(0.0, -2.0), 4.0, Color(0.50, 0.95, 1.0))
		elif e.kind == "cavern_wraith":
			var robe_col: Color = Color.WHITE if flash else Color(0.18, 0.19, 0.26, 0.92)
			var r: Rect2 = Rect2(e.pos.x - e.half_w(), e.pos.y - e.half_h(), e.width, e.height)
			draw_rect(r, Color(0.08, 0.06, 0.12), true)
			draw_rect(r.grow(-1.0), robe_col, true)
			draw_rect(Rect2(e.pos.x + float(e.facing) * 3.0, e.pos.y - 10.0, 4.0, 3.0), Color(0.92, 0.50, 0.99))
		elif e.kind == "boss_ironroot_warden":
			var col_bark: Color = Color.WHITE if flash else Color(0.42, 0.27, 0.16)
			var col_iron: Color = Color.WHITE if flash else Color(0.60, 0.64, 0.72)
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
			draw_rect(Rect2(club_x - 8.0, club_y, 16.0, 34.0), Color(0.27, 0.16, 0.09), true)
			if e.telegraph_color != "none":
				var t_col: Color = Color(1.0, 0.23, 0.36, 0.85) if e.telegraph_color == "crimson" else (Color(1.0, 0.67, 0.0, 0.85) if e.telegraph_color == "amber" else Color(1.0, 1.0, 1.0, 0.85))
				draw_circle(Vector2(club_x, club_y + 10.0), 14.0, Color(t_col.r, t_col.g, t_col.b, 0.28))
				draw_arc(Vector2(club_x, club_y + 10.0), 14.0, 0.0, TAU, 16, t_col, 2.0)
		elif e.kind == "boss_voltaic_golem":
			var col_rock: Color = Color.WHITE if flash else Color(0.24, 0.32, 0.44)
			var col_core: Color = Color(1.0, 0.28, 0.45) if e.phase == 2 else Color(0.0, 0.92, 1.0)
			var y_sq: float = 14.0 if e.is_staggered() else 0.0
			var br: Rect2 = Rect2(e.pos.x - e.half_w(), e.pos.y - e.half_h() + y_sq, e.width, e.height - y_sq)
			draw_rect(br.grow(2.0), Color(0.08, 0.06, 0.12), true)
			draw_rect(br, col_rock, true)
			draw_rect(Rect2(br.position.x + 8.0, br.position.y + 8.0, e.width - 16.0, 14.0), Color(0.55, 0.62, 0.72), true)
			draw_circle(e.pos + Vector2(0.0, y_sq * 0.5), 11.0 if e.is_staggered() else 8.0, col_core)
			var raised: bool = e.state == "vslam_hold" or e.state == "piston_windup" or e.state == "barrage_cast"
			var arm_x: float = e.pos.x + float(e.facing) * (24.0 if raised else 40.0)
			var arm_y: float = e.pos.y - (46.0 if raised else 4.0) + y_sq
			draw_rect(Rect2(arm_x - 9.0, arm_y, 18.0, 32.0), Color(0.0, 0.75, 0.92), true)
			if e.telegraph_color != "none":
				var t_col: Color = Color(1.0, 0.23, 0.36, 0.85) if e.telegraph_color == "crimson" else (Color(1.0, 0.67, 0.0, 0.85) if e.telegraph_color == "amber" else Color(1.0, 1.0, 1.0, 0.85))
				draw_arc(Vector2(arm_x, arm_y + 10.0), 15.0, 0.0, TAU, 16, t_col, 2.0)
		elif e.kind == "boss_abyssal_echo_lady":
			var col_robe: Color = Color.WHITE if flash else Color(0.22, 0.11, 0.34, 0.94)
			var col_aura: Color = Color(1.0, 0.25, 0.55) if e.phase == 2 else Color(0.75, 0.32, 1.0)
			var y_sq: float = 10.0 if e.is_staggered() else 0.0
			var br: Rect2 = Rect2(e.pos.x - e.half_w(), e.pos.y - e.half_h() + y_sq, e.width, e.height - y_sq)
			draw_circle(e.pos, 32.0, Color(col_aura.r, col_aura.g, col_aura.b, 0.16))
			draw_rect(br.grow(1.5), Color(0.08, 0.04, 0.14), true)
			draw_rect(br, col_robe, true)
			draw_circle(e.pos + Vector2(float(e.facing) * 6.0, -22.0 + y_sq), 6.0, col_aura)
			if e.telegraph_color != "none":
				var t_col: Color = Color(1.0, 0.23, 0.36, 0.85) if e.telegraph_color == "crimson" else (Color(1.0, 0.67, 0.0, 0.85) if e.telegraph_color == "amber" else Color(1.0, 1.0, 1.0, 0.85))
				draw_arc(e.pos + Vector2(float(e.facing) * 20.0, -6.0), 18.0, 0.0, TAU, 16, t_col, 2.0)
		elif e.kind == "boss_neo_sovereign":
			var col_obs: Color = Color.WHITE if flash else Color(0.14, 0.16, 0.28)
			var col_neo: Color = Color(1.0, 0.25, 0.50) if e.phase == 2 else Color(0.0, 0.92, 1.0)
			var y_sq: float = 14.0 if e.is_staggered() else 0.0
			var br: Rect2 = Rect2(e.pos.x - e.half_w(), e.pos.y - e.half_h() + y_sq, e.width, e.height - y_sq)
			draw_circle(e.pos, 46.0 if e.phase == 2 else 36.0, Color(col_neo.r, col_neo.g, col_neo.b, 0.18))
			draw_rect(br.grow(2.0), Color(0.06, 0.04, 0.12), true)
			draw_rect(br, col_obs, true)
			draw_rect(Rect2(e.pos.x - 18.0, br.position.y - 10.0, 36.0, 10.0), Color(0.75, 0.35, 1.0), true)
			draw_circle(e.pos + Vector2(0.0, y_sq * 0.5), 12.0 if e.is_staggered() else 9.0, col_neo)
			if e.telegraph_color != "none":
				var t_col: Color = Color(1.0, 0.23, 0.36, 0.85) if e.telegraph_color == "crimson" else (Color(1.0, 0.67, 0.0, 0.85) if e.telegraph_color == "amber" else Color(1.0, 1.0, 1.0, 0.85))
				draw_arc(e.pos, 32.0, 0.0, TAU, 20, t_col, 2.5)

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
		if kind == "arrow":
			var vel: Vector2 = Vector2(float(pr["vx"]), float(pr["vy"])).normalized()
			draw_line(ppos - vel * 6.0, ppos + vel * 6.0, Color(0.83, 0.86, 0.92), 2.0)
		elif kind == "spark_bolt" or kind == "wisp_bolt" or kind == "turret_bolt":
			draw_circle(ppos, 5.0, Color(0.0, 0.90, 1.0, 0.85))
			draw_circle(ppos, 2.5, Color(0.50, 0.95, 1.0))
		elif kind == "acid_flask":
			draw_circle(ppos, 6.0, Color(0.18, 0.90, 0.42, 0.92))
			draw_circle(ppos, 3.0, Color(0.75, 1.0, 0.80))
		elif kind == "root_spike":
			if age < delay:
				draw_rect(Rect2(ppos.x - 10.0, ppos.y + 8.0, 20.0, 4.0), Color(1.0, 0.23, 0.36, 0.85))
			else:
				draw_rect(Rect2(ppos.x - 6.0, ppos.y - 16.0, 12.0, 28.0), Color(0.42, 0.27, 0.16))
				draw_rect(Rect2(ppos.x - 4.0, ppos.y - 14.0, 8.0, 6.0), Color(1.0, 0.67, 0.0))
		elif kind == "shockwave":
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
			draw_arc(ppos, 14.0, -0.9, 0.9, 8, Color(0.88, 0.45, 1.0, 0.95), 4.0)
		elif kind == "abyss_orb":
			draw_circle(ppos, 7.0, Color(0.68, 0.25, 1.0, 0.82))
			draw_circle(ppos, 3.5, Color(0.95, 0.72, 1.0))
		elif kind == "neo_beam_orb":
			draw_circle(ppos, 9.0, Color(0.0, 0.92, 1.0, 0.85))
			draw_circle(ppos, 4.5, Color(0.88, 0.45, 1.0))
		elif kind == "spore_orb":
			draw_circle(ppos, 7.0, Color(1.0, 0.23, 0.36, 0.75))
			draw_circle(ppos, 3.5, Color(1.0, 0.90, 0.50))


	func _draw_viajante(pl: PlayerEntity, tint: Color) -> void:
		var anims: Dictionary = viajante_meta.get("animations", {})
		var anim_name: String = "idle"
		var frame_idx: int = 0

		if pl.dodge_timer > 0.0 and anims.has("dodge"):
			anim_name = "dodge"
			var t: float = clampf(1.0 - (pl.dodge_timer / GridPhysics.DODGE_DURATION), 0.0, 0.999)
			# Frames 1..3 of dodge in the imported spritesheet are undersized; use crisp frames 0 and 4 + cyan dash trail
			frame_idx = 0 if t < 0.72 else 4
		elif pl.attack_anim_timer > 0.0 and anims.has("attack"):
			anim_name = "attack"
			var cnt: int = int(anims["attack"].get("frameCount", 1))
			var t: float = clampf(1.0 - (pl.attack_anim_timer / PlayerEntity.ATTACK_ANIM_DURATION), 0.0, 0.999)
			frame_idx = int(t * float(cnt))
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
		var spr_scale: float = float(viajante_meta.get("scale", 1.0))
		var anchor: Dictionary = viajante_meta.get("anchor", {"x": 25.0, "y": 62.0})
		var ax: float = float(anchor.get("x", 25.0)) * spr_scale
		var ay: float = float(anchor.get("y", 62.0)) * spr_scale

		var draw_w: float = fw * spr_scale
		var draw_h: float = fh * spr_scale
		var src_rect: Rect2 = Rect2(float(f.get("x", 0)), float(f.get("y", 0)), fw, fh)
		if pl.dodge_timer > 0.0:
			for step_idx in [2, 1]:
				var trail_x: float = pl.pos.x - float(pl.dodge_dir) * float(step_idx) * 10.0
				draw_set_transform(Vector2(trail_x, pl.pos.y + PlayerEntity.HALF_H), 0.14 * float(pl.facing), Vector2(float(pl.facing), 1.0))
				draw_texture_rect_region(viajante_tex, Rect2(-ax, -ay, draw_w, draw_h), src_rect, Color(0.0, 0.90, 1.0, 0.28 / float(step_idx)))
			draw_set_transform(Vector2(pl.pos.x, pl.pos.y + PlayerEntity.HALF_H), 0.16 * float(pl.facing), Vector2(float(pl.facing), 1.0))
			draw_texture_rect_region(viajante_tex, Rect2(-ax, -ay, draw_w, draw_h), src_rect, Color(0.60, 0.98, 1.0, 0.95))
		else:
			draw_set_transform(Vector2(pl.pos.x, pl.pos.y + PlayerEntity.HALF_H), 0.0, Vector2(float(pl.facing), 1.0))
			draw_texture_rect_region(viajante_tex, Rect2(-ax, -ay, draw_w, draw_h), src_rect, tint)

		# Armor overlay layers (layered equipment)
		if pl.dodge_timer <= 0.0:
			_draw_armor_layers(pl, tint)

		# Equipped item in hand (uses dedicated 32x32 equipped_items atlas + attack VFX)
		var held_id: String = pl.get_selected_item_id()
		var held_def: Dictionary = data_loader.get_item(held_id) if (data_loader != null and not held_id.is_empty()) else {}
		if not held_id.is_empty() and pl.dodge_timer <= 0.0:
			var spr: Dictionary = _resolve_equipped_sprite(held_id)
			var h_tex: Texture2D = spr.get("tex", null) as Texture2D
			if h_tex != null:
				var h_src: Rect2 = spr.get("src", Rect2())
				var is_eq_32: bool = (h_tex == equipped_tex)
				var hand_local: Vector2 = Vector2(10.0, -24.0)
				var swing_ang: float = -0.35
				if pl.attack_anim_timer > 0.0:
					var st: float = 1.0 - (pl.attack_anim_timer / PlayerEntity.ATTACK_ANIM_DURATION)
					swing_ang = lerpf(-1.25, 1.15, st)
				draw_set_transform(Vector2(pl.pos.x + hand_local.x * float(pl.facing), pl.pos.y + PlayerEntity.HALF_H + hand_local.y), swing_ang * float(pl.facing), Vector2(float(pl.facing), 1.0))
				var dest_r: Rect2 = Rect2(-4.0, -20.0, 24.0, 24.0) if is_eq_32 else Rect2(-2.0, -14.0, 16.0, 16.0)
				draw_texture_rect_region(h_tex, dest_r, h_src, tint)

		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		if pl.attack_anim_timer > 0.0 and pl.dodge_timer <= 0.0 and not held_def.is_empty():
			_draw_attack_vfx(pl, held_def)


	func _draw_attack_vfx(pl: PlayerEntity, item_def: Dictionary) -> void:
		var vfx: String = str(item_def.get("vfx", ""))
		if vfx.is_empty() or vfx == "impact":
			return
		var t: float = 1.0 - (pl.attack_anim_timer / PlayerEntity.ATTACK_ANIM_DURATION)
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
		var role: String = str(n.get("role", "merchant"))
		var coat: Color = Color(0.55, 0.28, 0.20) if role == "blacksmith" else Color(0.18, 0.52, 0.36)
		var accent: Color = Color(1.0, 0.67, 0.0) if role == "blacksmith" else Color(0.50, 0.95, 1.0)
		var rect: Rect2 = Rect2(npos.x - 10.0, npos.y - 22.0, 20.0, 44.0)
		draw_rect(rect.grow(1.0), Color(0.08, 0.06, 0.12))
		draw_rect(Rect2(npos.x - 8.0, npos.y - 21.0, 16.0, 12.0), Color(0.92, 0.76, 0.62))
		draw_rect(Rect2(npos.x - 9.0, npos.y - 9.0, 18.0, 20.0), coat)
		draw_rect(Rect2(npos.x - 7.0, npos.y + 11.0, 14.0, 10.0), Color(0.22, 0.18, 0.24))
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
			draw_circle(zpos, rad, Color(0.10, 0.92, 0.48, 0.14))
			draw_arc(zpos, rad, 0.0, TAU, 24, Color(0.25, 0.98, 0.58, 0.75), 2.0)
		elif zkind == "acid_pool":
			draw_rect(Rect2(zpos.x - rad, zpos.y - 4.0, rad * 2.0, 8.0), Color(0.16, 0.88, 0.38, 0.55))
			draw_arc(zpos, rad * 0.7, 0.0, PI, 12, Color(0.55, 1.0, 0.45, 0.50), 1.5)
		elif zkind == "bard_wave":
			var prog: float = clampf(float(z.get("age", 0.0)) / maxf(0.1, float(z.get("max_age", 0.65))), 0.0, 1.0)
			draw_arc(zpos, rad * prog, 0.0, TAU, 24, Color(1.0, 0.78, 0.20, 1.0 - prog), 3.0)


	func _draw_ally(a: Dictionary) -> void:
		var apos: Vector2 = Vector2(float(a.get("x", 0.0)), float(a.get("y", 0.0)))
		var akind: String = str(a.get("kind", "wisp"))
		if akind == "wisp":
			draw_circle(apos, 8.0, Color(0.0, 0.92, 1.0, 0.26))
			draw_circle(apos, 4.5, Color(0.0, 0.92, 1.0))
			draw_circle(apos, 2.0, Color(0.90, 1.0, 1.0))
		else:
			draw_rect(Rect2(apos.x - 8.0, apos.y + 4.0, 16.0, 6.0), Color(0.45, 0.50, 0.60))
			draw_rect(Rect2(apos.x - 6.0, apos.y - 6.0, 12.0, 10.0), Color(0.78, 0.42, 0.22))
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
