extends SceneTree

const CHARS_RES: String = "res://assets/characters/viajante/"
const PREVIEW_PATH: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/scratch/viajante_fix_preview.png"

const CHAR_CELL_W: int = 80
const CHAR_CELL_H: int = 64
const CHAR_ANCHOR_X: int = 40
const CHAR_ANCHOR_Y: int = 62

const RIG_SPECS: Array[Dictionary] = [
	{"style": "bow", "path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797638959028_44a56ec1.png"},
	{"style": "dagger", "path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797638959061_a13a50f7.png"},
	{"style": "cast", "path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797638958913_3bb9f72e.png"},
	{"style": "lyre", "path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797638958886_eff0af6a.png"},
	{"style": "throw", "path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797638958862_8df1df34.png"}
]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(PREVIEW_PATH.get_base_dir())

	# Step A: Normalize assets/characters/viajante/viajante_spritesheet.png (480x256)
	var base_png_path: String = ProjectSettings.globalize_path(CHARS_RES + "viajante_spritesheet.png")
	var base_meta: Dictionary = _load_json(CHARS_RES + "viajante_spritesheet.json")
	var base_orig: Image = Image.load_from_file(base_png_path)
	if base_orig == null:
		push_error("Failed to load viajante_spritesheet.png")
		quit(1)
		return
	base_orig.convert(Image.FORMAT_RGBA8)

	var base_fixed: Image = Image.create(base_orig.get_width(), base_orig.get_height(), false, Image.FORMAT_RGBA8)
	base_fixed.fill(Color(0, 0, 0, 0))

	var base_anims: Dictionary = base_meta.get("animations", {})
	var anim_names: Array[String] = ["idle", "move", "jump", "dodge", "attack"]
	for anim_name in anim_names:
		if not base_anims.has(anim_name):
			continue
		var frames: Array = base_anims[anim_name].get("frames", [])
		var is_aerial: bool = (anim_name == "jump" or anim_name == "dodge")
		for f in frames:
			var fx: int = int(f.get("x", 0))
			var fy: int = int(f.get("y", 0))
			var fw: int = int(f.get("w", CHAR_CELL_W))
			var fh: int = int(f.get("h", CHAR_CELL_H))
			var cell: Image = base_orig.get_region(Rect2i(fx, fy, fw, fh))
			var bb: Rect2i = _get_tight_bbox(cell)
			if bb.size.x <= 0 or bb.size.y <= 0:
				continue
			var crop: Image = cell.get_region(bb)
			var cx: int = (crop.get_width() / 2) if is_aerial else _feet_center_x(crop)
			var dest_x: int = clampi(CHAR_ANCHOR_X - cx, 0, CHAR_CELL_W - crop.get_width())
			var dest_y: int = clampi(bb.position.y, 0, CHAR_CELL_H - crop.get_height()) if is_aerial else clampi(CHAR_ANCHOR_Y + 1 - crop.get_height(), 0, CHAR_CELL_H - crop.get_height())
			base_fixed.blit_rect(crop, Rect2i(0, 0, crop.get_width(), crop.get_height()), Vector2i(fx + dest_x, fy + dest_y))
			print("BASE %s f=%d bb=%s feet_cx=%d -> dest=(%d,%d)" % [anim_name, int(f.get("frame", 0)), str(bb), cx, dest_x, dest_y])

	var save_err: Error = base_fixed.save_png(base_png_path)
	if save_err != OK:
		push_error("Failed to save normalized viajante_spritesheet.png: %d" % save_err)
		quit(1)
		return

	var idle0_bb: Rect2i = _get_tight_bbox(base_fixed.get_region(Rect2i(0, 0, CHAR_CELL_W, CHAR_CELL_H)))
	var target_h: int = idle0_bb.size.y
	print("NORMALIZED_BASE idle0_bb=%s target_h=%d" % [str(idle0_bb), target_h])

	# Step B: Build clean_rows (640x192) in per-row layout of weapon rigs
	var clean_rows: Image = Image.create(CHAR_CELL_W * 8, CHAR_CELL_H * 3, false, Image.FORMAT_RGBA8)
	clean_rows.fill(Color(0, 0, 0, 0))

	var row_layout: Array[Array] = [
		[0, base_anims.get("idle", {}).get("frames", [])],
		[1, base_anims.get("move", {}).get("frames", [])],
		[2, base_anims.get("jump", {}).get("frames", [])]
	]
	for pair in row_layout:
		var dst_row: int = int(pair[0])
		var frames: Array = pair[1]
		for col_idx in range(frames.size()):
			var f: Dictionary = frames[col_idx]
			var sx: int = int(f.get("x", 0))
			var sy: int = int(f.get("y", 0))
			clean_rows.blit_rect(base_fixed, Rect2i(sx, sy, CHAR_CELL_W, CHAR_CELL_H), Vector2i(col_idx * CHAR_CELL_W, dst_row * CHAR_CELL_H))

	# Step C: Fix viajante_sword_spritesheet.png
	var sword_path: String = ProjectSettings.globalize_path(CHARS_RES + "viajante_sword_spritesheet.png")
	var sword_old: Image = Image.load_from_file(sword_path)
	if sword_old == null:
		push_error("Failed to load viajante_sword_spritesheet.png")
		quit(1)
		return
	sword_old.convert(Image.FORMAT_RGBA8)

	var sword_new: Image = Image.create(CHAR_CELL_W * 8, CHAR_CELL_H * 4, false, Image.FORMAT_RGBA8)
	sword_new.fill(Color(0, 0, 0, 0))
	sword_new.blit_rect(clean_rows, Rect2i(0, 0, CHAR_CELL_W * 8, CHAR_CELL_H * 3), Vector2i(0, 0))
	for i in range(8):
		var cell: Image = sword_old.get_region(Rect2i(i * CHAR_CELL_W, 192, CHAR_CELL_W, CHAR_CELL_H))
		var bb: Rect2i = _get_tight_bbox(cell)
		if bb.size.x <= 0 or bb.size.y <= 0:
			continue
		var crop: Image = cell.get_region(bb)
		var fcx: int = _feet_center_x(crop)
		var dest_x: int = clampi(CHAR_ANCHOR_X - fcx, 0, CHAR_CELL_W - crop.get_width())
		var dest_y: int = clampi(CHAR_ANCHOR_Y + 1 - crop.get_height(), 0, CHAR_CELL_H - crop.get_height())
		sword_new.blit_rect(crop, Rect2i(0, 0, crop.get_width(), crop.get_height()), Vector2i(i * CHAR_CELL_W + dest_x, 192 + dest_y))
		print("SWORD f=%d bb=%s feet_cx=%d -> dest=(%d,%d)" % [i, str(bb), fcx, dest_x, dest_y])

	sword_new.save_png(sword_path)
	print("SAVED viajante_sword_spritesheet.png")

	# Step D: Repack 5 weapon rigs from untouched uploads
	var rig_images: Dictionary = {}
	for spec in RIG_SPECS:
		var style: String = str(spec["style"])
		var path: String = str(spec["path"])
		var src: Image = Image.load_from_file(path)
		if src == null:
			push_error("Failed to load upload for rig=%s: %s" % [style, path])
			quit(1)
			return
		src.convert(Image.FORMAT_RGBA8)
		var rows: Array[Vector2i] = _segment_rows(src)
		if rows.size() < 2:
			push_error("Rig=%s expected 2 rows, found %d" % [style, rows.size()])
			quit(1)
			return
		var crops: Array[Image] = []
		for r in range(2):
			var band: Image = src.get_region(Rect2i(0, rows[r].x, src.get_width(), rows[r].y - rows[r].x + 1))
			var segs: Array[Vector2i] = _segment_columns(band, 20)
			for seg in segs:
				var sl: Image = band.get_region(Rect2i(seg.x, 0, seg.y - seg.x + 1, band.get_height()))
				var bb: Rect2i = _get_tight_bbox(sl)
				if bb.size.x > 0 and bb.size.y > 0:
					crops.append(sl.get_region(bb))
		if crops.size() != 8:
			push_error("Rig=%s expected 8 frames, found %d" % [style, crops.size()])
			quit(1)
			return

		var uniform_scale: float = float(target_h) / maxf(1.0, float(crops[7].get_height()))
		var atlas: Image = Image.create(CHAR_CELL_W * 8, CHAR_CELL_H * 4, false, Image.FORMAT_RGBA8)
		atlas.fill(Color(0, 0, 0, 0))
		atlas.blit_rect(clean_rows, Rect2i(0, 0, CHAR_CELL_W * 8, CHAR_CELL_H * 3), Vector2i(0, 0))
		for i in range(8):
			var c: Image = crops[i].duplicate()
			var dw: int = maxi(1, int(roundf(float(c.get_width()) * uniform_scale)))
			var dh: int = maxi(1, int(roundf(float(c.get_height()) * uniform_scale)))
			if dw > CHAR_CELL_W - 2 or dh > CHAR_CELL_H - 2:
				var fs: float = minf(float(CHAR_CELL_W - 2) / float(c.get_width()), float(CHAR_CELL_H - 2) / float(c.get_height()))
				dw = maxi(1, int(roundf(float(c.get_width()) * fs)))
				dh = maxi(1, int(roundf(float(c.get_height()) * fs)))
			c.resize(dw, dh, Image.INTERPOLATE_NEAREST)
			var fcx: int = _feet_center_x(c)
			var dest_x: int = clampi(CHAR_ANCHOR_X - fcx, 0, CHAR_CELL_W - dw)
			var dest_y: int = clampi(CHAR_ANCHOR_Y + 1 - dh, 0, CHAR_CELL_H - dh)
			atlas.blit_rect(c, Rect2i(0, 0, dw, dh), Vector2i(i * CHAR_CELL_W + dest_x, 192 + dest_y))
			print("RIG %s f=%d size=(%d,%d) feet_cx=%d -> dest=(%d,%d)" % [style, i, dw, dh, fcx, dest_x, dest_y])

		var out_path: String = ProjectSettings.globalize_path(CHARS_RES + "viajante_%s_spritesheet.png" % style)
		atlas.save_png(out_path)
		rig_images[style] = atlas
		print("SAVED viajante_%s_spritesheet.png scale=%.4f" % [style, uniform_scale])

	# Step E: Diagnostic preview (640x384)
	var pv: Image = Image.create(CHAR_CELL_W * 8, CHAR_CELL_H * 6, false, Image.FORMAT_RGBA8)
	pv.fill(Color("#4E8FE0"))
	# Row 0: move (6f) from sword sheet
	pv.blend_rect(sword_new, Rect2i(0, 64, CHAR_CELL_W * 6, CHAR_CELL_H), Vector2i(0, 0))
	# Row 1: jump (3f) + idle (4f) from sword sheet
	pv.blend_rect(sword_new, Rect2i(0, 128, CHAR_CELL_W * 3, CHAR_CELL_H), Vector2i(0, 64))
	pv.blend_rect(sword_new, Rect2i(0, 0, CHAR_CELL_W * 4, CHAR_CELL_H), Vector2i(CHAR_CELL_W * 3, 64))
	# Row 2: sword attack (8f)
	pv.blend_rect(sword_new, Rect2i(0, 192, CHAR_CELL_W * 8, CHAR_CELL_H), Vector2i(0, 128))
	# Row 3: cast attack (8f)
	pv.blend_rect(rig_images["cast"], Rect2i(0, 192, CHAR_CELL_W * 8, CHAR_CELL_H), Vector2i(0, 192))
	# Row 4: bow attack (8f)
	pv.blend_rect(rig_images["bow"], Rect2i(0, 192, CHAR_CELL_W * 8, CHAR_CELL_H), Vector2i(0, 256))
	# Row 5: dagger attack (8f)
	pv.blend_rect(rig_images["dagger"], Rect2i(0, 192, CHAR_CELL_W * 8, CHAR_CELL_H), Vector2i(0, 320))

	# Draw translucent red guide line at x = col*80 + 40 in every cell, plus faint baseline at y = row*64 + 62
	var guide_col: Color = Color(1.0, 0.15, 0.15, 0.55)
	var base_col: Color = Color(1.0, 0.9, 0.1, 0.45)
	for row_i in range(6):
		var by: int = row_i * CHAR_CELL_H + CHAR_ANCHOR_Y
		for x in range(pv.get_width()):
			pv.set_pixel(x, by, _blend_px(pv.get_pixel(x, by), base_col))
		for col_i in range(8):
			var gx: int = col_i * CHAR_CELL_W + CHAR_ANCHOR_X
			for y in range(row_i * CHAR_CELL_H, (row_i + 1) * CHAR_CELL_H):
				pv.set_pixel(gx, y, _blend_px(pv.get_pixel(gx, y), guide_col))

	pv.save_png(PREVIEW_PATH)
	print("VIAJANTE_FIX_ALL_OK preview=%s" % PREVIEW_PATH)
	quit(0)


func _blend_px(dst: Color, src: Color) -> Color:
	var a: float = src.a
	return Color(
		dst.r * (1.0 - a) + src.r * a,
		dst.g * (1.0 - a) + src.g * a,
		dst.b * (1.0 - a) + src.b * a,
		1.0
	)


func _feet_center_x(crop: Image) -> int:
	var w: int = crop.get_width()
	var h: int = crop.get_height()
	var y_start: int = maxi(0, h - 8)
	var min_x: int = w
	var max_x: int = -1
	for y in range(y_start, h):
		for x in range(w):
			if crop.get_pixel(x, y).a > 0.05:
				if x < min_x:
					min_x = x
				if x > max_x:
					max_x = x
	if max_x < min_x:
		return w / 2
	return (min_x + max_x) / 2


func _segment_rows(img: Image) -> Array[Vector2i]:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var row_has: PackedByteArray = PackedByteArray()
	row_has.resize(h)
	row_has.fill(0)
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.05:
				row_has[y] = 1
				break
	var runs: Array[Vector2i] = []
	var inside: bool = false
	var sy: int = 0
	for y in range(h):
		if row_has[y] != 0:
			if not inside:
				inside = true
				sy = y
		elif inside:
			inside = false
			runs.append(Vector2i(sy, y - 1))
	if inside:
		runs.append(Vector2i(sy, h - 1))
	var out: Array[Vector2i] = []
	for r in runs:
		if not out.is_empty() and (r.x - out[out.size() - 1].y) <= 8:
			out[out.size() - 1].y = r.y
		else:
			out.append(r)
	var filt: Array[Vector2i] = []
	for s in out:
		if (s.y - s.x + 1) >= 40:
			filt.append(s)
	return filt


func _segment_columns(img: Image, merge_gap: int) -> Array[Vector2i]:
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
	var out: Array[Vector2i] = []
	for r in runs:
		if not out.is_empty() and (r.x - out[out.size() - 1].y) <= merge_gap:
			out[out.size() - 1].y = r.y
		else:
			out.append(r)
	return out


func _get_tight_bbox(img: Image) -> Rect2i:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var min_x: int = w
	var min_y: int = h
	var max_x: int = -1
	var max_y: int = -1
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.05:
				if x < min_x:
					min_x = x
				if x > max_x:
					max_x = x
				if y < min_y:
					min_y = y
				if y > max_y:
					max_y = y
	return Rect2i(0, 0, 0, 0) if max_x < min_x else Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


func _load_json(res_path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(res_path), FileAccess.READ)
	if f == null:
		return {}
	var p: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return p if typeof(p) == TYPE_DICTIONARY else {}
