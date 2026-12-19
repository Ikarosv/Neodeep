extends SceneTree

const OUT_CHARS_RES: String = "res://assets/characters/viajante/"
const OUT_TILES_RES: String = "res://assets/tiles/"
const OUT_ENEMIES_RES: String = "res://assets/enemies/"
const PREVIEW_PATH: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/scratch/wave3_and_fixes_preview.png"

const CHAR_CELL_W: int = 80
const CHAR_CELL_H: int = 64
const CHAR_ANCHOR_X: int = 40
const CHAR_ANCHOR_Y: int = 62

const P_CLIMB: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797643199461_fcba1618.png"
const P_PARRY: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797645213435_0b468e71.png"
const P_TRUNKS: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797645213387_ebf605c3.png"

const P_DEEPSTONE: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797648840900_cff62817.jpg"
const P_COPPER: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797648840909_d431ae24.jpg"
const P_IRON: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797648840844_de9c827d.jpg"
const P_NEO: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797648840918_cad7165a.jpg"
const P_WRAITH: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797648840969_0a60f42c.png"

const RIG_SPECS: Array[Dictionary] = [
	{"style": "bow", "path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797638959028_44a56ec1.png"},
	{"style": "dagger", "path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797638959061_a13a50f7.png"},
	{"style": "cast", "path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797638958913_3bb9f72e.png"},
	{"style": "lyre", "path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797638958886_eff0af6a.png"},
	{"style": "throw", "path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797638958862_8df1df34.png"}
]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_TILES_RES))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_ENEMIES_RES))
	DirAccess.make_dir_recursive_absolute(PREVIEW_PATH.get_base_dir())

	# 1. Build clean rows 0..2 from restored untouched viajante_spritesheet.png (anchor.x=25 -> 40, shifted +15px)
	var base_orig: Image = Image.load_from_file(ProjectSettings.globalize_path(OUT_CHARS_RES + "viajante_spritesheet.png"))
	base_orig.convert(Image.FORMAT_RGBA8)
	var idle0_bb: Rect2i = _get_tight_bbox(base_orig.get_region(Rect2i(0, 0, 80, 64)))
	var target_h: int = idle0_bb.size.y
	var foot_y: int = idle0_bb.position.y + idle0_bb.size.y - 1
	print("CLEAN_BASE idle_bbox=%s target_h=%d foot_y=%d" % [str(idle0_bb), target_h, foot_y])

	var clean_rows: Image = Image.create(CHAR_CELL_W * 8, 192, false, Image.FORMAT_RGBA8)
	clean_rows.fill(Color(0, 0, 0, 0))
	for row_idx in range(3):
		for col_idx in range(6):
			var cell: Image = base_orig.get_region(Rect2i(col_idx * 80, row_idx * 64, 80, 64))
			var bb: Rect2i = _get_tight_bbox(cell)
			if bb.size.x <= 0 or bb.size.y <= 0:
				continue
			# Shift +15px right cleanly so anchor.x = 25 -> 40, clamped inside cell
			var dest_x: int = clampi(bb.position.x + 15, 0, 80 - bb.size.x)
			var dest_y: int = clampi(bb.position.y, 0, 64 - bb.size.y)
			clean_rows.blit_rect(cell, bb, Vector2i(col_idx * 80 + dest_x, row_idx * 64 + dest_y))

	# Restore sword sheet rows 0..2 keeping its existing row 3 intact
	var sword_sheet: Image = Image.load_from_file(ProjectSettings.globalize_path(OUT_CHARS_RES + "viajante_sword_spritesheet.png"))
	sword_sheet.convert(Image.FORMAT_RGBA8)
	sword_sheet.blit_rect(clean_rows, Rect2i(0, 0, 640, 192), Vector2i(0, 0))
	sword_sheet.save_png(ProjectSettings.globalize_path(OUT_CHARS_RES + "viajante_sword_spritesheet.png"))
	print("RESTORED viajante_sword_spritesheet rows 0..2")

	# 2. Re-pack 5 weapon rigs directly from untouched uploads (zero outline thinning)
	var bow_preview: Image = null
	for spec in RIG_SPECS:
		var style: String = str(spec["style"])
		var path: String = str(spec["path"])
		var existing_json: Dictionary = _load_json(OUT_CHARS_RES + "viajante_%s_spritesheet.json" % style)
		var atk_frames_meta: Array = existing_json.get("animations", {}).get("attack", {}).get("frames", [])

		var src: Image = Image.load_from_file(path)
		src.convert(Image.FORMAT_RGBA8)
		var rows: Array[Vector2i] = _segment_rows(src)
		var crops: Array[Image] = []
		for r in range(2):
			var band: Image = src.get_region(Rect2i(0, rows[r].x, src.get_width(), rows[r].y - rows[r].x + 1))
			var segs: Array[Vector2i] = _segment_columns(band, 20)
			for seg in segs:
				var sl: Image = band.get_region(Rect2i(seg.x, 0, seg.y - seg.x + 1, band.get_height()))
				crops.append(sl.get_region(_get_tight_bbox(sl)))

		var uniform_scale: float = float(target_h) / maxf(1.0, float(crops[7].get_height()))
		var atlas: Image = Image.create(CHAR_CELL_W * 8, CHAR_CELL_H * 4, false, Image.FORMAT_RGBA8)
		atlas.fill(Color(0, 0, 0, 0))
		atlas.blit_rect(clean_rows, Rect2i(0, 0, CHAR_CELL_W * 8, 192), Vector2i(0, 0))
		for i in range(8):
			var c: Image = crops[i]
			var dw: int = maxi(1, int(roundf(float(c.get_width()) * uniform_scale)))
			var dh: int = maxi(1, int(roundf(float(c.get_height()) * uniform_scale)))
			if dw > CHAR_CELL_W - 2 or dh > CHAR_CELL_H - 2:
				var fs: float = minf(float(CHAR_CELL_W - 2) / float(c.get_width()), float(CHAR_CELL_H - 2) / float(c.get_height()))
				dw = maxi(1, int(roundf(float(c.get_width()) * fs)))
				dh = maxi(1, int(roundf(float(c.get_height()) * fs)))
			c.resize(dw, dh, Image.INTERPOLATE_NEAREST)
			atlas.blit_rect(c, Rect2i(0, 0, dw, dh), Vector2i(i * CHAR_CELL_W + CHAR_ANCHOR_X - (dw / 2), 192 + foot_y + 1 - dh))
		atlas.save_png(ProjectSettings.globalize_path(OUT_CHARS_RES + "viajante_%s_spritesheet.png" % style))
		if style == "bow":
			bow_preview = atlas.get_region(Rect2i(160, 192, 80, 64))
		print("RESTORED rig=%s scale=%.4f" % [style, uniform_scale])

	# 3. Re-pack climb and parry untouched
	var climb_img: Image = _repack_strip_rig("climb", P_CLIMB, target_h, foot_y, 1, [])
	var parry_hands: Array[Dictionary] = [
		{"x": 10.0, "y": -26.0, "pose": "carry", "rot_deg": 0.0},
		{"x": 11.0, "y": -29.0, "pose": "carry", "rot_deg": 0.0},
		{"x": 16.0, "y": -28.0, "pose": "horiz", "rot_deg": 0.0},
		{"x": 9.0, "y": -22.0, "pose": "carry", "rot_deg": 0.0}
	]
	var parry_img: Image = _repack_strip_rig("parry", P_PARRY, target_h, foot_y, 3, parry_hands)

	# 4. Fix tree_oak_trunks -> trunk width 10px, FULL tile height 32px or 16px clean stacking!
	var trunks_img: Image = _pack_fixed_trunks()
	var crowns_img: Image = Image.load_from_file(ProjectSettings.globalize_path(OUT_TILES_RES + "tree_oak_crowns_spritesheet.png"))
	crowns_img.convert(Image.FORMAT_RGBA8)

	# 5. Pack Wave 3 tiles + cavern_wraith
	var deep: Image = _pack_solid_strip("deepstone_variations", P_DEEPSTONE, 6)
	var copper: Image = _pack_solid_strip("copper_ore_variations", P_COPPER, 10)
	var iron: Image = _pack_solid_strip("iron_ore_variations", P_IRON, 10)
	var neo: Image = _pack_solid_strip("neo_crystal_variations", P_NEO, 4)
	var wraith: Image = _pack_wraith()

	# Composite preview
	var pv: Image = Image.create(320, 260, false, Image.FORMAT_RGBA8)
	pv.fill(Color("#4E8FE0"))
	pv.blend_rect(clean_rows.get_region(Rect2i(0, 0, 80, 64)), Rect2i(0, 0, 80, 64), Vector2i(0, 0))
	if bow_preview != null:
		pv.blend_rect(bow_preview, Rect2i(0, 0, 80, 64), Vector2i(80, 0))
	pv.blend_rect(climb_img.get_region(Rect2i(0, 0, 80, 64)), Rect2i(0, 0, 80, 64), Vector2i(160, 0))
	pv.blend_rect(parry_img.get_region(Rect2i(0, 0, 80, 64)), Rect2i(0, 0, 80, 64), Vector2i(240, 0))

	var t_bg: Rect2i = Rect2i(0, 64, 320, 100)
	pv.fill_rect(t_bg, Color("#5AA8F5"))
	for pair in [[1, 30], [2, 110], [0, 190]]:
		var c_idx: int = int(pair[0])
		var tx: int = int(pair[1])
		# Base (32x16 -> 1 tile tall) + 2 trunk segments (32x16 each) + crown overlapping cleanly on top
		pv.blend_rect(trunks_img, Rect2i(0, 16, 32, 16), Vector2i(tx, 146))
		pv.blend_rect(trunks_img, Rect2i(32, 16, 32, 16), Vector2i(tx, 130))
		pv.blend_rect(trunks_img, Rect2i(32, 16, 32, 16), Vector2i(tx, 114))
		pv.blend_rect(crowns_img, Rect2i(c_idx * 64, 0, 64, 64), Vector2i(tx - 16, 54))

	# Underground tile strips + wraith
	pv.fill_rect(Rect2i(0, 164, 320, 96), Color("#1E2030"))
	pv.blit_rect(deep, Rect2i(0, 0, 64, 16), Vector2i(4, 172))
	pv.blit_rect(copper, Rect2i(0, 0, 64, 16), Vector2i(76, 172))
	pv.blit_rect(iron, Rect2i(0, 0, 64, 16), Vector2i(148, 172))
	pv.blit_rect(neo, Rect2i(0, 0, 64, 16), Vector2i(220, 172))
	pv.blend_rect(wraith, Rect2i(0, 0, 192, 48), Vector2i(4, 198))

	pv.resize(640, 520, Image.INTERPOLATE_NEAREST)
	pv.save_png(PREVIEW_PATH)
	print("WAVE3_AND_FIXES_OK")
	quit(0)


func _repack_strip_rig(name_id: String, path: String, target_h: int, foot_y: int, ref_idx: int, hands: Array[Dictionary]) -> Image:
	var src: Image = Image.load_from_file(path)
	src.convert(Image.FORMAT_RGBA8)
	var segs: Array[Vector2i] = _segment_columns(src, 20)
	if segs.size() != 4:
		segs = _quarter_segments(src.get_width())
	var crops: Array[Image] = _crop_segments(src, segs)
	var uniform_scale: float = float(target_h) / maxf(1.0, float(crops[ref_idx].get_height()))
	var atlas: Image = Image.create(CHAR_CELL_W * 4, CHAR_CELL_H, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	var frames_meta: Array[Dictionary] = []
	for i in range(4):
		var c: Image = crops[i]
		var dw: int = maxi(1, int(roundf(float(c.get_width()) * uniform_scale)))
		var dh: int = maxi(1, int(roundf(float(c.get_height()) * uniform_scale)))
		if dw > CHAR_CELL_W - 2 or dh > CHAR_CELL_H - 2:
			var fs: float = minf(float(CHAR_CELL_W - 2) / float(c.get_width()), float(CHAR_CELL_H - 2) / float(c.get_height()))
			dw = maxi(1, int(roundf(float(c.get_width()) * fs)))
			dh = maxi(1, int(roundf(float(c.get_height()) * fs)))
		c.resize(dw, dh, Image.INTERPOLATE_NEAREST)
		var dy: int = maxi(0, foot_y + 1 - dh)
		atlas.blit_rect(c, Rect2i(0, 0, dw, dh), Vector2i(i * CHAR_CELL_W + CHAR_ANCHOR_X - (dw / 2), dy))
		var fm: Dictionary = {"frame": i, "x": i * CHAR_CELL_W, "y": 0, "w": CHAR_CELL_W, "h": CHAR_CELL_H}
		if not hands.is_empty():
			fm["hand"] = hands[i]
		frames_meta.append(fm)

	atlas.save_png(ProjectSettings.globalize_path(OUT_CHARS_RES + "viajante_%s_spritesheet.png" % name_id))
	var meta: Dictionary = {
		"character": "viajante",
		"baseSize": {"w": CHAR_CELL_W, "h": CHAR_CELL_H},
		"anchor": {"x": CHAR_ANCHOR_X, "y": CHAR_ANCHOR_Y},
		"scale": 1.0,
		"facing": "right",
		"animations": {name_id: {"frameCount": 4, "frames": frames_meta}}
	}
	if not hands.is_empty():
		meta["draw_equipped_item"] = true
	_write_json(OUT_CHARS_RES + "viajante_%s_spritesheet.json" % name_id, meta)
	print("RESTORED rig=%s scale=%.4f" % [name_id, uniform_scale])
	return atlas


func _pack_fixed_trunks() -> Image:
	var img: Image = Image.load_from_file(P_TRUNKS)
	img.convert(Image.FORMAT_RGBA8)
	var segs: Array[Vector2i] = _segment_columns(img, 40)
	var crops: Array[Image] = _crop_segments(img, segs)
	# Resize width to 10px (matches crown collar) and fill exact 16px tile height (y=16..31) or 32px!
	# Let's make ALL 3 pieces fill exact bottom 16px height (y=16..31) for base, and FULL 32px height for trunk/branch (overlapping cleanly when stacked 16px per tile!).
	var scale_w: float = 10.0 / maxf(1.0, float(crops[1].get_width()))
	var atlas: Image = Image.create(96, 32, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	var names: Array[String] = ["base", "trunk", "branch"]
	var parts_meta: Array[Dictionary] = []
	for i in range(3):
		var c: Image = crops[i]
		var dw: int = maxi(1, int(roundf(float(c.get_width()) * scale_w)))
		var dh: int = 16 if i == 0 else 32
		if i == 0:
			dw = mini(26, maxi(18, dw))
		elif i == 1:
			dw = 10
		else:
			dw = clampi(dw, 14, 22)
		c.resize(dw, dh, Image.INTERPOLATE_NEAREST)
		var dx: int = (32 - dw) / 2 if i != 2 else 11
		var dy: int = 32 - dh
		atlas.blit_rect(c, Rect2i(0, 0, dw, dh), Vector2i(i * 32 + dx, dy))
		parts_meta.append({"index": i, "part": names[i], "x": i * 32, "y": 0, "w": 32, "h": 32})

	atlas.save_png(ProjectSettings.globalize_path(OUT_TILES_RES + "tree_oak_trunks_spritesheet.png"))
	_write_json(OUT_TILES_RES + "tree_oak_trunks_spritesheet.json", {
		"id": "tree_oak_trunks",
		"cellSize": {"w": 32, "h": 32},
		"trunkWidthPx": 10,
		"parts": parts_meta
	})
	print("FIXED tree_oak_trunks full-height=32px width=10px")
	return atlas


func _pack_solid_strip(out_name: String, src_path: String, inset_per_qtr: int) -> Image:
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

	atlas.save_png(ProjectSettings.globalize_path(OUT_TILES_RES + out_name + ".png"))
	_write_json(OUT_TILES_RES + out_name + ".json", {
		"id": out_name, "tileSize": {"w": 16, "h": 16}, "variationCount": 4, "solid": true, "variations": vars_meta
	})
	print("PACKED %s -> 64x16" % out_name)
	return atlas


func _pack_wraith() -> Image:
	var img: Image = Image.load_from_file(P_WRAITH)
	img.convert(Image.FORMAT_RGBA8)
	var segs: Array[Vector2i] = _segment_columns(img, 40)
	if segs.size() != 4:
		segs = _quarter_segments(img.get_width())
	var crops: Array[Image] = _crop_segments(img, segs)
	var scale: float = 38.0 / maxf(1.0, float(crops[0].get_height()))
	var atlas: Image = Image.create(192, 48, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	var names: Array[String] = ["float", "drift", "attack", "hurt"]
	var anims: Dictionary = {}
	for i in range(4):
		var c: Image = crops[i]
		var dw: int = maxi(1, int(roundf(float(c.get_width()) * scale)))
		var dh: int = maxi(1, int(roundf(float(c.get_height()) * scale)))
		if dw > 46 or dh > 46:
			var fs: float = minf(46.0 / float(c.get_width()), 46.0 / float(c.get_height()))
			dw = maxi(1, int(roundf(float(c.get_width()) * fs)))
			dh = maxi(1, int(roundf(float(c.get_height()) * fs)))
		c.resize(dw, dh, Image.INTERPOLATE_NEAREST)
		atlas.blit_rect(c, Rect2i(0, 0, dw, dh), Vector2i(i * 48 + (48 - dw) / 2, 44 - dh))
		anims[names[i]] = {"frameCount": 1, "frames": [{"frame": 0, "x": i * 48, "y": 0, "w": 48, "h": 48}]}

	atlas.save_png(ProjectSettings.globalize_path(OUT_ENEMIES_RES + "cavern_wraith_spritesheet.png"))
	_write_json(OUT_ENEMIES_RES + "cavern_wraith_spritesheet.json", {
		"enemy": "cavern_wraith", "baseSize": {"w": 48, "h": 48}, "anchor": {"x": 24, "y": 44}, "scale": 1.0, "facing": "right", "animations": anims
	})
	print("PACKED cavern_wraith scale=%.4f -> 192x48" % scale)
	return atlas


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


func _quarter_segments(w: int) -> Array[Vector2i]:
	var q: int = w / 4
	return [Vector2i(0, q - 1), Vector2i(q, q * 2 - 1), Vector2i(q * 2, q * 3 - 1), Vector2i(q * 3, w - 1)]


func _crop_segments(img: Image, segs: Array[Vector2i]) -> Array[Image]:
	var out: Array[Image] = []
	for seg in segs:
		var sl: Image = img.get_region(Rect2i(seg.x, 0, seg.y - seg.x + 1, img.get_height()))
		var bb: Rect2i = _get_tight_bbox(sl)
		out.append(Image.create(4, 4, false, Image.FORMAT_RGBA8) if bb.size.x <= 0 else sl.get_region(bb))
	return out


func _segment_rows(img: Image) -> Array[Vector2i]:
	var w: int = img.get_width(); var h: int = img.get_height()
	var row_has: PackedByteArray = PackedByteArray(); row_has.resize(h); row_has.fill(0)
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.05:
				row_has[y] = 1; break
	var runs: Array[Vector2i] = []; var inside: bool = false; var sy: int = 0
	for y in range(h):
		if row_has[y] != 0:
			if not inside: inside = true; sy = y
		elif inside:
			inside = false; runs.append(Vector2i(sy, y - 1))
	if inside: runs.append(Vector2i(sy, h - 1))
	var out: Array[Vector2i] = []
	for r in runs:
		if not out.is_empty() and (r.x - out[out.size() - 1].y) <= 8: out[out.size() - 1].y = r.y
		else: out.append(r)
	var filt: Array[Vector2i] = []
	for s in out:
		if (s.y - s.x + 1) >= 40: filt.append(s)
	return filt


func _segment_columns(img: Image, merge_gap: int) -> Array[Vector2i]:
	var w: int = img.get_width(); var h: int = img.get_height()
	var col_has: PackedByteArray = PackedByteArray(); col_has.resize(w); col_has.fill(0)
	for x in range(w):
		for y in range(h):
			if img.get_pixel(x, y).a > 0.05:
				col_has[x] = 1; break
	var runs: Array[Vector2i] = []; var inside: bool = false; var sx: int = 0
	for x in range(w):
		if col_has[x] != 0:
			if not inside: inside = true; sx = x
		elif inside:
			inside = false; runs.append(Vector2i(sx, x - 1))
	if inside: runs.append(Vector2i(sx, w - 1))
	var out: Array[Vector2i] = []
	for r in runs:
		if not out.is_empty() and (r.x - out[out.size() - 1].y) <= merge_gap: out[out.size() - 1].y = r.y
		else: out.append(r)
	return out


func _get_tight_bbox(img: Image) -> Rect2i:
	var w: int = img.get_width(); var h: int = img.get_height()
	var min_x: int = w; var min_y: int = h; var max_x: int = -1; var max_y: int = -1
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.05:
				if x < min_x: min_x = x
				if x > max_x: max_x = x
				if y < min_y: min_y = y
				if y > max_y: max_y = y
	return Rect2i(0, 0, 0, 0) if max_x < min_x else Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


func _load_json(res_path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(res_path), FileAccess.READ)
	if f == null: return {}
	var p: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return p if typeof(p) == TYPE_DICTIONARY else {}


func _write_json(res_path: String, data: Dictionary) -> void:
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(res_path), FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "  "))
	f.close()
