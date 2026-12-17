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
	cam_pos: Vector2,
	cursor_tile: Vector2i,
	cursor_valid: bool,
	cursor_can_mine: bool = true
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
		eo.player_tex = _player_tex
		eo.viajante_tex = _viajante_tex
		eo.viajante_meta = _viajante_meta
		eo.tiles_tex = _tiles_tex
		eo.items_tex = _items_tex
		eo.cursor_tile = cursor_tile
		eo.cursor_valid = cursor_valid
		eo.cursor_can_mine = cursor_can_mine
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
	var player_tex: Texture2D
	var viajante_tex: Texture2D
	var viajante_meta: Dictionary = {}
	var tiles_tex: Texture2D
	var items_tex: Texture2D
	var cursor_tile: Vector2i = Vector2i.ZERO
	var cursor_valid: bool = false
	var cursor_can_mine: bool = true

	func _draw() -> void:
		if cursor_valid:
			var rect: Rect2 = Rect2(float(cursor_tile.x * 16), float(cursor_tile.y * 16), 16.0, 16.0)
			var fill_col: Color = Color(0.0, 0.9, 1.0, 0.15) if cursor_can_mine else Color(1.0, 0.42, 0.25, 0.18)
			var line_col: Color = Color(0.0, 0.9, 1.0, 0.85) if cursor_can_mine else Color(1.0, 0.42, 0.25, 0.90)
			draw_rect(rect, fill_col, true)
			draw_rect(rect, line_col, false, 1.0)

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

		# Players
		for p_val in players.values():
			var pl: PlayerEntity = p_val as PlayerEntity
			var tint: Color = Color.WHITE
			if pl.hurt_timer > 0.25:
				tint = Color(1.0, 0.45, 0.45, 0.95)
			elif pl.is_invulnerable():
				tint = Color(0.5, 0.95, 1.0, 0.9)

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
		elif kind == "spark_bolt":
			draw_circle(ppos, 5.0, Color(0.0, 0.90, 1.0, 0.85))
			draw_circle(ppos, 2.5, Color(0.50, 0.95, 1.0))
		elif kind == "root_spike":
			if age < delay:
				draw_rect(Rect2(ppos.x - 10.0, ppos.y + 8.0, 20.0, 4.0), Color(1.0, 0.23, 0.36, 0.85))
			else:
				draw_rect(Rect2(ppos.x - 6.0, ppos.y - 18.0, 12.0, 28.0), Color(0.42, 0.27, 0.16))
				draw_rect(Rect2(ppos.x - 4.0, ppos.y - 16.0, 8.0, 6.0), Color(1.0, 0.67, 0.0))
		elif kind == "shockwave":
			draw_rect(Rect2(ppos.x - 12.0, ppos.y - 8.0, 24.0, 16.0), Color(1.0, 0.43, 0.0, 0.85))
		elif kind == "spore_orb":
			draw_circle(ppos, 7.0, Color(1.0, 0.23, 0.36, 0.75))
			draw_circle(ppos, 3.5, Color(1.0, 0.90, 0.50))


	func _draw_viajante(pl: PlayerEntity, tint: Color) -> void:
		var anims: Dictionary = viajante_meta.get("animations", {})
		var anim_name: String = "idle"
		var frame_idx: int = 0

		if pl.dodge_timer > 0.0 and anims.has("dodge"):
			anim_name = "dodge"
			var cnt: int = int(anims["dodge"].get("frameCount", 1))
			var t: float = clampf(1.0 - (pl.dodge_timer / GridPhysics.DODGE_DURATION), 0.0, 0.999)
			frame_idx = int(t * float(cnt))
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
		draw_set_transform(Vector2(pl.pos.x, pl.pos.y + PlayerEntity.HALF_H), 0.0, Vector2(float(pl.facing), 1.0))
		draw_texture_rect_region(viajante_tex, Rect2(-ax, -ay, draw_w, draw_h), src_rect, tint)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


	func _get_drop_glow(item_id: String) -> Color:
		if item_id == "neo_crystal" or item_id == "neo_table" or item_id == "energy_elixir":
			return Color(0.0, 0.9, 1.0, 0.25)
		if item_id == "torch" or item_id == "furnace" or item_id == "ironroot_core" or item_id == "ironroot_seal":
			return Color(1.0, 0.67, 0.0, 0.28)
		return Color(0, 0, 0, 0)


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
