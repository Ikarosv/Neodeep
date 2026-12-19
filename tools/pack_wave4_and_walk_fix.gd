extends SceneTree

const CHARS_RES: String = "res://assets/characters/viajante/"
const ITEMS_RES: String = "res://assets/items/"
const ITEMS_ATLAS_RES: String = "res://assets/items.png"
const TILES_RES: String = "res://assets/tiles/"
const UI_RES: String = "res://assets/ui/"

const WALK_NEW_PATH: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/scratch/viajante_walk_new.png"
const PREVIEW_PATH: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/scratch/wave4_and_walk_preview.png"

const P_ICONS_SURFACE: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797650501991_8f35d7ed.png"
const P_ICONS_UNDERGROUND: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797650501982_23f1c9fb.png"
const P_ICONS_BARS: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797650502000_3ea0eb68.png"

const P_DIRT_WALL: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797650674183_df918456.jpg"
const P_STONE_WALL: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797650674177_c4539db5.jpg"

const P_BUFF_BARD: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797650807635_450ba229.png"
const P_BUFF_STEALTH: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797650807629_fde6bfe9.png"

const CHAR_CELL_W: int = 80
const CHAR_CELL_H: int = 64
const CHAR_ANCHOR_X: int = 40
const CHAR_ANCHOR_Y: int = 62

const BASE_MOVE_SLOTS: Array[Vector2i] = [
	Vector2i(320, 0),
	Vector2i(400, 0),
	Vector2i(0, 64),
	Vector2i(80, 64),
	Vector2i(160, 64),
	Vector2i(240, 64)
]

const RIG_STYLES: Array[String] = ["sword", "bow", "dagger", "cast", "lyre", "throw"]

const ICON_STRIPS: Array[Dictionary] = [
	{"path": P_ICONS_SURFACE, "ids": ["dirt", "stone", "wood_planks", "wood_log"]},
	{"path": P_ICONS_UNDERGROUND, "ids": ["deepstone", "copper_ore", "iron_ore", "neo_crystal"]},
	{"path": P_ICONS_BARS, "ids": ["copper_bar", "iron_bar", "minor_hp_potion", "energy_elixir"]}
]

const ATLAS_UPDATE_COORDS: Dictionary = {
	"copper_bar": Vector2i(0, 1),
	"iron_bar": Vector2i(1, 1),
	"minor_hp_potion": Vector2i(6, 1),
	"energy_elixir": Vector2i(7, 1)
}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ITEMS_RES))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(UI_RES))
	DirAccess.make_dir_recursive_absolute(PREVIEW_PATH.get_base_dir())

	# ===== PART A: Replace move (6 frames) across all 7 Viajante spritesheets =====
	var walk_cells: Array[Image] = _build_new_walk_cells()
	if walk_cells.size() != 6:
		quit(1)
		return

	# 1. Base sheet
	var base_path: String = ProjectSettings.globalize_path(CHARS_RES + "viajante_spritesheet.png")
	var base_sheet: Image = Image.load_from_file(base_path)
	if base_sheet == null:
		push_error("Failed to load viajante_spritesheet.png")
		quit(1)
		return
	base_sheet.convert(Image.FORMAT_RGBA8)
	for i in range(6):
		var slot: Vector2i = BASE_MOVE_SLOTS[i]
		_clear_rect(base_sheet, Rect2i(slot.x, slot.y, CHAR_CELL_W, CHAR_CELL_H))
		base_sheet.blit_rect(walk_cells[i], Rect2i(0, 0, CHAR_CELL_W, CHAR_CELL_H), slot)
	base_sheet.save_png(base_path)
	print("UPDATED base viajante_spritesheet.png move slots")

	# 2. All 6 weapon rigs (row 1, y=64, cols 0..5)
	for style in RIG_STYLES:
		var rp: String = ProjectSettings.globalize_path(CHARS_RES + "viajante_%s_spritesheet.png" % style)
		var rimg: Image = Image.load_from_file(rp)
		if rimg == null:
			push_error("Failed to load rig " + style)
			quit(1)
			return
		rimg.convert(Image.FORMAT_RGBA8)
		for i in range(6):
			var slot: Vector2i = Vector2i(i * CHAR_CELL_W, CHAR_CELL_H)
			_clear_rect(rimg, Rect2i(slot.x, slot.y, CHAR_CELL_W, CHAR_CELL_H))
			rimg.blit_rect(walk_cells[i], Rect2i(0, 0, CHAR_CELL_W, CHAR_CELL_H), slot)
		rimg.save_png(rp)
		print("UPDATED viajante_%s_spritesheet.png row 1 (move)" % style)

	# ===== PART B: Pack Wave 4 =====
	# 1. 12 Resource/Drop Icons (24x24 RGBA8) + update 4 tiles in assets/items.png
	var items_atlas_path: String = ProjectSettings.globalize_path(ITEMS_ATLAS_RES)
	var items_atlas: Image = Image.load_from_file(items_atlas_path)
	if items_atlas == null:
		push_error("Failed to load assets/items.png")
		quit(1)
		return
	items_atlas.convert(Image.FORMAT_RGBA8)
	var orig_atlas_size: Vector2i = Vector2i(items_atlas.get_width(), items_atlas.get_height())

	var packed_icon_ids: Array[String] = []
	var packed_icon_imgs: Array[Image] = []
	for strip in ICON_STRIPS:
		var src_path: String = str(strip["path"])
		var ids: Array = strip["ids"]
		var src: Image = Image.load_from_file(src_path)
		if src == null:
			push_error("Failed to load icon strip: " + src_path)
			quit(1)
			return
		src.convert(Image.FORMAT_RGBA8)
		_maybe_strip_white_bg(src)
		var segs: Array[Vector2i] = _segment_columns_minw(src, 8, 20)
		if segs.size() != ids.size():
			push_error("Strip %s expected %d icons, found %d" % [src_path, ids.size(), segs.size()])
			quit(1)
			return
		for i in range(ids.size()):
			var item_id: String = str(ids[i])
			var sl: Image = src.get_region(Rect2i(segs[i].x, 0, segs[i].y - segs[i].x + 1, src.get_height()))
			var bb: Rect2i = _get_tight_bbox(sl)
			if bb.size.x <= 0 or bb.size.y <= 0:
				push_error("Empty bbox for icon " + item_id)
				quit(1)
				return
			var crop: Image = sl.get_region(bb)
			var icon24: Image = _fit_centered(crop, 24, 22)
			icon24.save_png(ProjectSettings.globalize_path(ITEMS_RES + item_id + ".png"))
			packed_icon_ids.append(item_id)
			packed_icon_imgs.append(icon24)

			if ATLAS_UPDATE_COORDS.has(item_id):
				var coord: Vector2i = ATLAS_UPDATE_COORDS[item_id]
				var icon16: Image = _fit_centered(crop, 16, 14)
				_clear_rect(items_atlas, Rect2i(coord.x * 16, coord.y * 16, 16, 16))
				items_atlas.blit_rect(icon16, Rect2i(0, 0, 16, 16), Vector2i(coord.x * 16, coord.y * 16))
				print("ATLAS_UPDATED %s at [%d,%d]" % [item_id, coord.x, coord.y])

	if Vector2i(items_atlas.get_width(), items_atlas.get_height()) != orig_atlas_size:
		push_error("items.png dimensions changed!")
		quit(1)
		return
	items_atlas.save_png(items_atlas_path)
	print("SAVED items.png (%dx%d unchanged)" % [orig_atlas_size.x, orig_atlas_size.y])

	_write_json(ITEMS_RES + "resource_icons_manifest.json", {
		"iconSize": {"w": 24, "h": 24},
		"count": packed_icon_ids.size(),
		"items": packed_icon_ids
	})
	print("PACKED %d resource icons (24x24)" % packed_icon_ids.size())

	# 2. Background walls (64x16, 4x1)
	var dirt_wall: Image = _pack_solid_strip("dirt_wall_variations", P_DIRT_WALL, 8, true)
	var stone_wall: Image = _pack_solid_strip("stone_wall_variations", P_STONE_WALL, 8, true)

	# 3. Dedicated Buff Icons (24x24)
	var buff_bard: Image = _pack_single_icon(P_BUFF_BARD, UI_RES + "buff_bard.png", 24, 22)
	var buff_stealth: Image = _pack_single_icon(P_BUFF_STEALTH, UI_RES + "buff_stealth.png", 24, 22)
	if buff_bard == null or buff_stealth == null:
		quit(1)
		return

	# ===== PART C: Composite Preview (480x220 -> 960x440) =====
	var pv: Image = Image.create(480, 220, false, Image.FORMAT_RGBA8)
	pv.fill(Color("#1E2030"))

	# Row 0: 6 new walk frames on blue sky background with red x=40 guide & yellow y=62 baseline
	pv.fill_rect(Rect2i(0, 0, 480, 64), Color("#4E8FE0"))
	for i in range(6):
		pv.blend_rect(walk_cells[i], Rect2i(0, 0, CHAR_CELL_W, CHAR_CELL_H), Vector2i(i * CHAR_CELL_W, 0))
	var guide_col: Color = Color(1.0, 0.15, 0.15, 0.55)
	var base_col: Color = Color(1.0, 0.9, 0.1, 0.45)
	for x in range(480):
		pv.set_pixel(x, CHAR_ANCHOR_Y, _blend_px(pv.get_pixel(x, CHAR_ANCHOR_Y), base_col))
	for i in range(6):
		var gx: int = i * CHAR_CELL_W + CHAR_ANCHOR_X
		for y in range(64):
			pv.set_pixel(gx, y, _blend_px(pv.get_pixel(gx, y), guide_col))

	# Row 1: 12 icons (24x24) on dark background (#1E2030)
	for i in range(packed_icon_imgs.size()):
		var ix: int = 16 + i * 38
		var iy: int = 86
		pv.blend_rect(packed_icon_imgs[i], Rect2i(0, 0, 24, 24), Vector2i(ix, iy))

	# Row 2: walls (64x16 and 128x32) + buff icons (24x24 and 36x36)
	pv.blit_rect(dirt_wall, Rect2i(0, 0, 64, 16), Vector2i(12, 142))
	var dw2: Image = dirt_wall.duplicate()
	dw2.resize(128, 32, Image.INTERPOLATE_NEAREST)
	pv.blit_rect(dw2, Rect2i(0, 0, 128, 32), Vector2i(12, 166))

	pv.blit_rect(stone_wall, Rect2i(0, 0, 64, 16), Vector2i(160, 142))
	var sw2: Image = stone_wall.duplicate()
	sw2.resize(128, 32, Image.INTERPOLATE_NEAREST)
	pv.blit_rect(sw2, Rect2i(0, 0, 128, 32), Vector2i(160, 166))

	pv.blend_rect(buff_bard, Rect2i(0, 0, 24, 24), Vector2i(316, 152))
	var bb2: Image = buff_bard.duplicate()
	bb2.resize(36, 36, Image.INTERPOLATE_NEAREST)
	pv.blend_rect(bb2, Rect2i(0, 0, 36, 36), Vector2i(346, 146))

	pv.blend_rect(buff_stealth, Rect2i(0, 0, 24, 24), Vector2i(400, 152))
	var bs2: Image = buff_stealth.duplicate()
	bs2.resize(36, 36, Image.INTERPOLATE_NEAREST)
	pv.blend_rect(bs2, Rect2i(0, 0, 36, 36), Vector2i(430, 146))

	pv.resize(960, 440, Image.INTERPOLATE_NEAREST)
	pv.save_png(PREVIEW_PATH)
	print("WAVE4_AND_WALK_FIX_OK preview=%s" % PREVIEW_PATH)
	quit(0)


func _build_new_walk_cells() -> Array[Image]:
	var base_sheet: Image = Image.load_from_file(ProjectSettings.globalize_path(CHARS_RES + "viajante_spritesheet.png"))
	if base_sheet == null:
		push_error("Failed to load base sheet for target_h")
		return []
	base_sheet.convert(Image.FORMAT_RGBA8)
	var idle0_bb: Rect2i = _get_tight_bbox(base_sheet.get_region(Rect2i(0, 0, CHAR_CELL_W, CHAR_CELL_H)))
	var target_h: int = idle0_bb.size.y

	var walk_img: Image = Image.load_from_file(WALK_NEW_PATH)
	if walk_img == null:
		push_error("Failed to load new walk image: " + WALK_NEW_PATH)
		return []
	walk_img.convert(Image.FORMAT_RGBA8)
	_flood_clear_exterior(walk_img)
	_cleanup_white_fringe(walk_img)

	var segs: Array[Vector2i] = _segment_columns_minw(walk_img, 3, 16)
	if segs.size() != 6:
		push_error("Expected 6 walk frames, found %d" % segs.size())
		return []

	var crops: Array[Image] = []
	var heights: Array[int] = []
	for seg in segs:
		var sl: Image = walk_img.get_region(Rect2i(seg.x, 0, seg.y - seg.x + 1, walk_img.get_height()))
		var bb: Rect2i = _get_tight_bbox(sl)
		if bb.size.x <= 0 or bb.size.y <= 0:
			push_error("Empty bbox in walk seg %s" % str(seg))
			return []
		crops.append(sl.get_region(bb))
		heights.append(bb.size.y)

	var sorted_h: Array[int] = heights.duplicate()
	sorted_h.sort()
	var median_h: float = float(sorted_h[sorted_h.size() / 2])
	var uniform_scale: float = float(target_h) / maxf(1.0, median_h)
	print("NEW_WALK target_h=%d median_h=%.1f uniform_scale=%.4f" % [target_h, median_h, uniform_scale])

	var cells: Array[Image] = []
	for i in range(6):
		var c: Image = crops[i].duplicate()
		var dw: int = maxi(1, int(roundf(float(c.get_width()) * uniform_scale)))
		var dh: int = maxi(1, int(roundf(float(c.get_height()) * uniform_scale)))
		if dw > 76 or dh > 62:
			var fit_s: float = minf(76.0 / float(c.get_width()), 62.0 / float(c.get_height()))
			dw = maxi(1, int(roundf(float(c.get_width()) * fit_s)))
			dh = maxi(1, int(roundf(float(c.get_height()) * fit_s)))
		c.resize(dw, dh, Image.INTERPOLATE_NEAREST)
		var fcx: int = _feet_center_x(c)
		var dest_x: int = clampi(CHAR_ANCHOR_X - fcx, 0, CHAR_CELL_W - dw)
		var dest_y: int = clampi(CHAR_ANCHOR_Y + 1 - dh, 0, CHAR_CELL_H - dh)
		var cell: Image = Image.create(CHAR_CELL_W, CHAR_CELL_H, false, Image.FORMAT_RGBA8)
		cell.fill(Color(0, 0, 0, 0))
		cell.blit_rect(c, Rect2i(0, 0, dw, dh), Vector2i(dest_x, dest_y))
		cells.append(cell)
		print("WALK f=%d size=(%d,%d) feet_cx=%d -> dest=(%d,%d)" % [i, dw, dh, fcx, dest_x, dest_y])
	return cells


func _pack_single_icon(src_path: String, out_res: String, canvas_sz: int, max_sz: int) -> Image:
	var src: Image = Image.load_from_file(src_path)
	if src == null:
		push_error("Failed to load icon: " + src_path)
		return null
	src.convert(Image.FORMAT_RGBA8)
	_maybe_strip_white_bg(src)
	var bb: Rect2i = _get_tight_bbox(src)
	if bb.size.x <= 0 or bb.size.y <= 0:
		push_error("Empty bbox for icon: " + src_path)
		return null
	var crop: Image = src.get_region(bb)
	var icon: Image = _fit_centered(crop, canvas_sz, max_sz)
	icon.save_png(ProjectSettings.globalize_path(out_res))
	print("PACKED %s (%dx%d)" % [out_res, canvas_sz, canvas_sz])
	return icon


func _pack_solid_strip(out_name: String, src_path: String, inset_per_qtr: int, is_wall: bool) -> Image:
	var img: Image = Image.load_from_file(src_path)
	img.convert(Image.FORMAT_RGBA8)
	var bg: Color = img.get_pixel(0, 0)
	var box: Rect2i = _detect_non_bg_bbox(img, bg, 0.08)
	var x0: int = box.position.x + 2
	var y0: int = box.position.y + 2
	var band_w: int = box.size.x - 4
	var band_h: int = box.size.y - 4
	var qw: int = band_w / 4
	var atlas: Image = Image.create(64, 16, false, Image.FORMAT_RGBA8)
	var vars_meta: Array[Dictionary] = []
	for i in range(4):
		var sx: int = x0 + i * qw + inset_per_qtr
		var sw: int = qw - inset_per_qtr * 2
		var sl: Image = img.get_region(Rect2i(sx, y0, maxi(4, sw), maxi(4, band_h)))
		sl.resize(16, 16, Image.INTERPOLATE_NEAREST)
		atlas.blit_rect(sl, Rect2i(0, 0, 16, 16), Vector2i(i * 16, 0))
		vars_meta.append({"index": i, "x": i * 16, "y": 0, "w": 16, "h": 16})

	atlas.save_png(ProjectSettings.globalize_path(TILES_RES + out_name + ".png"))
	var meta: Dictionary = {
		"id": out_name, "tileSize": {"w": 16, "h": 16}, "variationCount": 4, "solid": true, "variations": vars_meta
	}
	if is_wall:
		meta["isWall"] = true
	_write_json(TILES_RES + out_name + ".json", meta)
	print("PACKED %s -> 64x16 (isWall=%s bbox=%s)" % [out_name, str(is_wall), str(box)])
	return atlas


func _fit_centered(crop: Image, canvas_sz: int, max_sz: int) -> Image:
	var cw: int = crop.get_width()
	var ch: int = crop.get_height()
	var scale: float = float(max_sz) / float(maxi(cw, ch))
	var dw: int = maxi(1, int(roundf(float(cw) * scale)))
	var dh: int = maxi(1, int(roundf(float(ch) * scale)))
	var r: Image = crop.duplicate()
	r.resize(dw, dh, Image.INTERPOLATE_NEAREST)
	var out: Image = Image.create(canvas_sz, canvas_sz, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	var dx: int = (canvas_sz - dw) / 2
	var dy: int = (canvas_sz - dh) / 2
	out.blit_rect(r, Rect2i(0, 0, dw, dh), Vector2i(dx, dy))
	return out


func _maybe_strip_white_bg(img: Image) -> void:
	var c0: Color = img.get_pixel(0, 0)
	if c0.a > 0.5 and c0.r > 0.90 and c0.g > 0.90 and c0.b > 0.90:
		_flood_clear_exterior(img)
		_cleanup_white_fringe(img)


func _is_exterior_bg(c: Color) -> bool:
	return c.a < 0.1 or (c.r > 0.92 and c.g > 0.92 and c.b > 0.92)


func _flood_clear_exterior(img: Image) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var visited: PackedByteArray = PackedByteArray()
	visited.resize(w * h)
	visited.fill(0)
	var queue: Array[Vector2i] = []
	for x in range(w):
		queue.append(Vector2i(x, 0))
		queue.append(Vector2i(x, h - 1))
	for y in range(1, h - 1):
		queue.append(Vector2i(0, y))
		queue.append(Vector2i(w - 1, y))
	var q_idx: int = 0
	while q_idx < queue.size():
		var pt: Vector2i = queue[q_idx]
		q_idx += 1
		var flat: int = pt.y * w + pt.x
		if visited[flat] != 0:
			continue
		visited[flat] = 1
		if not _is_exterior_bg(img.get_pixel(pt.x, pt.y)):
			continue
		img.set_pixel(pt.x, pt.y, Color(0, 0, 0, 0))
		if pt.x > 0: queue.append(Vector2i(pt.x - 1, pt.y))
		if pt.x < w - 1: queue.append(Vector2i(pt.x + 1, pt.y))
		if pt.y > 0: queue.append(Vector2i(pt.x, pt.y - 1))
		if pt.y < h - 1: queue.append(Vector2i(pt.x, pt.y + 1))


func _cleanup_white_fringe(img: Image) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var to_clear: Array[Vector2i] = []
	for y in range(h):
		for x in range(w):
			var c: Color = img.get_pixel(x, y)
			if c.a <= 0.0 or not (c.r > 0.88 and c.g > 0.88 and c.b > 0.88):
				continue
			var touches: bool = false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if dx == 0 and dy == 0:
						continue
					var nx: int = x + dx
					var ny: int = y + dy
					if nx < 0 or nx >= w or ny < 0 or ny >= h or img.get_pixel(nx, ny).a <= 0.0:
						touches = true
						break
				if touches:
					break
			if touches:
				to_clear.append(Vector2i(x, y))
	for pt in to_clear:
		img.set_pixel(pt.x, pt.y, Color(0, 0, 0, 0))


func _clear_rect(img: Image, r: Rect2i) -> void:
	img.fill_rect(r, Color(0, 0, 0, 0))


func _feet_center_x(crop: Image) -> int:
	var w: int = crop.get_width()
	var h: int = crop.get_height()
	var y_start: int = maxi(0, h - 8)
	var min_x: int = w
	var max_x: int = -1
	for y in range(y_start, h):
		for x in range(w):
			if crop.get_pixel(x, y).a > 0.05:
				if x < min_x: min_x = x
				if x > max_x: max_x = x
	if max_x < min_x:
		return w / 2
	return (min_x + max_x) / 2


func _color_dist(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)


func _detect_non_bg_bbox(img: Image, bg: Color, thr: float) -> Rect2i:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var min_x: int = w; var min_y: int = h; var max_x: int = -1; var max_y: int = -1
	for y in range(h):
		for x in range(w):
			if _color_dist(img.get_pixel(x, y), bg) > thr:
				if x < min_x: min_x = x
				if x > max_x: max_x = x
				if y < min_y: min_y = y
				if y > max_y: max_y = y
	return Rect2i(0, 0, w, h) if max_x < min_x else Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


func _segment_columns_minw(img: Image, merge_gap: int, min_w: int) -> Array[Vector2i]:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var col_has: PackedByteArray = PackedByteArray()
	col_has.resize(w)
	col_has.fill(0)
	for x in range(w):
		for y in range(h):
			if img.get_pixel(x, y).a > 0.05:
				col_has[x] = 1
				break
	var runs: Array[Vector2i] = []
	var inside: bool = false
	var sx: int = 0
	for x in range(w):
		if col_has[x] != 0:
			if not inside:
				inside = true
				sx = x
		elif inside:
			inside = false
			runs.append(Vector2i(sx, x - 1))
	if inside:
		runs.append(Vector2i(sx, w - 1))
	var merged: Array[Vector2i] = []
	for r in runs:
		if not merged.is_empty() and (r.x - merged[merged.size() - 1].y) <= merge_gap:
			merged[merged.size() - 1].y = r.y
		else:
			merged.append(r)
	var out: Array[Vector2i] = []
	for seg in merged:
		if (seg.y - seg.x + 1) >= min_w:
			out.append(seg)
	return out


func _get_tight_bbox(img: Image) -> Rect2i:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var min_x: int = w; var min_y: int = h; var max_x: int = -1; var max_y: int = -1
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.05:
				if x < min_x: min_x = x
				if x > max_x: max_x = x
				if y < min_y: min_y = y
				if y > max_y: max_y = y
	return Rect2i(0, 0, 0, 0) if max_x < min_x else Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


func _blend_px(dst: Color, src: Color) -> Color:
	var a: float = src.a
	return Color(
		dst.r * (1.0 - a) + src.r * a,
		dst.g * (1.0 - a) + src.g * a,
		dst.b * (1.0 - a) + src.b * a,
		1.0
	)


func _write_json(res_path: String, data: Dictionary) -> void:
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(res_path), FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "  "))
	f.close()
