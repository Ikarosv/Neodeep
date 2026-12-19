extends SceneTree

const BASE_SWORD_RES: String = "res://assets/characters/viajante/viajante_sword_spritesheet.png"
const OUT_WEAPONS_RES: String = "res://assets/weapons/"
const OUT_CHARS_RES: String = "res://assets/characters/viajante/"
const OUT_VFX_RES: String = "res://assets/vfx/"
const SCRATCH_DIR: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/scratch/"

const CLAY_FLASK_PATH: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797637698664_29afa3f5.png"

const CHAR_CELL_W: int = 80
const CHAR_CELL_H: int = 64
const CHAR_ANCHOR_X: int = 40
const CHAR_ANCHOR_Y: int = 62

const RIG_SPECS: Array[Dictionary] = [
	{
		"style": "bow",
		"path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797638959028_44a56ec1.png",
		"hands": [
			{"x": 9.0, "y": -22.0, "pose": "carry", "rot_deg": 0.0},
			{"x": 14.0, "y": -31.0, "pose": "horiz", "rot_deg": 0.0},
			{"x": 15.0, "y": -31.0, "pose": "slash", "rot_deg": 0.0},
			{"x": 16.0, "y": -31.0, "pose": "slash", "rot_deg": 0.0},
			{"x": 14.0, "y": -27.0, "pose": "low", "rot_deg": 0.0},
			{"x": 14.0, "y": -30.0, "pose": "low", "rot_deg": 0.0},
			{"x": 10.0, "y": -23.0, "pose": "carry", "rot_deg": 0.0},
			{"x": 8.0, "y": -22.0, "pose": "carry", "rot_deg": 0.0}
		]
	},
	{
		"style": "dagger",
		"path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797638959061_a13a50f7.png",
		"hands": [
			{"x": 8.0, "y": -22.0, "pose": "carry", "rot_deg": 0.0},
			{"x": 5.0, "y": -24.0, "pose": "carry", "rot_deg": 0.0},
			{"x": 16.0, "y": -29.0, "pose": "horiz", "rot_deg": 0.0},
			{"x": 18.0, "y": -30.0, "pose": "slash", "rot_deg": 0.0},
			{"x": 14.0, "y": -31.0, "pose": "slash", "rot_deg": 0.0},
			{"x": 14.0, "y": -18.0, "pose": "low", "rot_deg": 0.0},
			{"x": 8.0, "y": -20.0, "pose": "carry", "rot_deg": 0.0},
			{"x": 7.0, "y": -21.0, "pose": "carry", "rot_deg": 0.0}
		]
	},
	{
		"style": "cast",
		"path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797638958913_3bb9f72e.png",
		"hands": [
			{"x": 9.0, "y": -24.0, "pose": "carry", "rot_deg": 0.0},
			{"x": 13.0, "y": -36.0, "pose": "carry", "rot_deg": 0.0},
			{"x": 12.0, "y": -39.0, "pose": "carry", "rot_deg": 0.0},
			{"x": 12.0, "y": -31.0, "pose": "carry", "rot_deg": 0.0},
			{"x": 18.0, "y": -29.0, "pose": "slash", "rot_deg": 0.0},
			{"x": 15.0, "y": -23.0, "pose": "low", "rot_deg": 0.0},
			{"x": 10.0, "y": -22.0, "pose": "low", "rot_deg": 0.0},
			{"x": 8.0, "y": -23.0, "pose": "carry", "rot_deg": 0.0}
		]
	},
	{
		"style": "lyre",
		"path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797638958886_eff0af6a.png",
		"hands": [
			{"x": 8.0, "y": -27.0, "pose": "carry", "rot_deg": 0.0},
			{"x": 9.0, "y": -31.0, "pose": "carry", "rot_deg": 0.0},
			{"x": 10.0, "y": -26.0, "pose": "horiz", "rot_deg": 0.0},
			{"x": 12.0, "y": -26.0, "pose": "slash", "rot_deg": 0.0},
			{"x": 11.0, "y": -30.0, "pose": "slash", "rot_deg": 0.0},
			{"x": 11.0, "y": -24.0, "pose": "low", "rot_deg": 0.0},
			{"x": 10.0, "y": -24.0, "pose": "low", "rot_deg": 0.0},
			{"x": 7.0, "y": -21.0, "pose": "carry", "rot_deg": 0.0}
		]
	},
	{
		"style": "throw",
		"path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797638958862_8df1df34.png",
		"hands": [
			{"x": 8.0, "y": -23.0, "pose": "carry", "rot_deg": 0.0},
			{"x": -11.0, "y": -25.0, "pose": "carry", "rot_deg": -90.0},
			{"x": -12.0, "y": -36.0, "pose": "carry", "rot_deg": -90.0},
			{"x": -6.0, "y": -45.0, "pose": "carry", "rot_deg": -90.0},
			{"x": 15.0, "y": -32.0, "pose": "slash", "rot_deg": 0.0},
			{"x": 14.0, "y": -21.0, "pose": "low", "rot_deg": 0.0},
			{"x": 13.0, "y": -23.0, "pose": "low", "rot_deg": 0.0},
			{"x": 7.0, "y": -21.0, "pose": "carry", "rot_deg": 0.0}
		]
	}
]

const VFX_SPECS: Array[Dictionary] = [
	{
		"id": "wood_arrow",
		"path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797639498638_a000b1c6.png",
		"cw": 32, "ch": 16, "target": 24, "mode": "width", "ref_frame": 0, "align_bottom": -1
	},
	{
		"id": "spark_bolt",
		"path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797639498620_c4711e68.png",
		"cw": 32, "ch": 32, "target": 24, "mode": "max", "ref_frame": 1, "align_bottom": -1
	},
	{
		"id": "dagger_bleed_vfx",
		"path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797639498593_702e09f7.png",
		"cw": 48, "ch": 48, "target": 36, "mode": "max", "ref_frame": 1, "align_bottom": -1
	},
	{
		"id": "heal_sanctuary",
		"path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797639543680_0f496c13.png",
		"cw": 64, "ch": 48, "target": 56, "mode": "width", "ref_frame": 0, "align_bottom": 46
	},
	{
		"id": "rune_wisp",
		"path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797639498586_fd69750b.png",
		"cw": 32, "ch": 32, "target": 24, "mode": "max", "ref_frame": 0, "align_bottom": -1
	},
	{
		"id": "sonic_wave",
		"path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797639498572_c3408b05.png",
		"cw": 48, "ch": 48, "target": 40, "mode": "max", "ref_frame": 2, "align_bottom": -1
	},
	{
		"id": "wood_turret",
		"path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797639543703_d98d7f30.png",
		"cw": 48, "ch": 48, "target": 32, "mode": "height", "ref_frame": 0, "align_bottom": 46
	},
	{
		"id": "wood_turret_pebble",
		"path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797639498630_192d0f92.png",
		"cw": 24, "ch": 24, "target": 16, "mode": "max", "ref_frame": 0, "align_bottom": -1
	}
]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_VFX_RES))
	DirAccess.make_dir_recursive_absolute(SCRATCH_DIR)

	var clay_img: Image = _pack_clay_flask()
	if clay_img == null:
		quit(1)
		return

	var rig_rows: Array[Image] = _pack_viajante_rigs()
	if rig_rows.is_empty():
		quit(1)
		return

	var vfx_sheets: Array[Dictionary] = _pack_vfx_sheets()
	if vfx_sheets.is_empty():
		quit(1)
		return

	_save_rig_preview(rig_rows)
	_save_vfx_preview(clay_img, vfx_sheets)
	print("ALL_14_PACKED_OK")
	quit(0)


func _pack_clay_flask() -> Image:
	var img: Image = Image.load_from_file(CLAY_FLASK_PATH)
	if img == null:
		push_error("Failed to load clay_flask")
		return null
	img.convert(Image.FORMAT_RGBA8)
	var segs: Array[Vector2i] = _segment_columns(img, 40)
	if segs.size() != 4:
		segs = _quarter_segments(img.get_width())
	var crops: Array[Image] = _crop_segments(img, segs)
	var crop0: Image = crops[0]
	var uniform_scale: float = 24.0 / float(maxi(crop0.get_width(), crop0.get_height()))
	var atlas: Image = Image.create(48 * 4, 48, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	var poses: Array[String] = ["carry", "horiz", "slash", "low"]
	var piv_fracs: Array[Vector2] = [Vector2(0.35, 0.65), Vector2(0.30, 0.50), Vector2(0.30, 0.55), Vector2(0.35, 0.35)]
	var poses_meta: Dictionary = {}
	for i in range(4):
		var c: Image = crops[i]
		var dw: int = maxi(1, int(roundf(float(c.get_width()) * uniform_scale)))
		var dh: int = maxi(1, int(roundf(float(c.get_height()) * uniform_scale)))
		if dw > 46 or dh > 46:
			var fs: float = minf(46.0 / float(c.get_width()), 46.0 / float(c.get_height()))
			dw = maxi(1, int(roundf(float(c.get_width()) * fs)))
			dh = maxi(1, int(roundf(float(c.get_height()) * fs)))
		var r: Image = c.duplicate()
		r.resize(dw, dh, Image.INTERPOLATE_NEAREST)
		var dx: int = (48 - dw) / 2
		var dy: int = (48 - dh) / 2
		atlas.blit_rect(r, Rect2i(0, 0, dw, dh), Vector2i(i * 48 + dx, dy))
		var pf: Vector2 = piv_fracs[i]
		poses_meta[poses[i]] = {
			"x": i * 48, "y": 0, "w": 48, "h": 48,
			"pivot": {"x": dx + int(roundf(float(dw) * pf.x)), "y": dy + int(roundf(float(dh) * pf.y))}
		}
	atlas.save_png(ProjectSettings.globalize_path(OUT_WEAPONS_RES + "clay_flask_spritesheet.png"))
	var jf: FileAccess = FileAccess.open(ProjectSettings.globalize_path(OUT_WEAPONS_RES + "clay_flask_spritesheet.json"), FileAccess.WRITE)
	jf.store_string(JSON.stringify({"item_id": "clay_flask", "cellSize": {"w": 48, "h": 48}, "scale": 1.0, "poses": poses_meta}, "  "))
	jf.close()
	print("PACKED weapon clay_flask scale=%.4f" % uniform_scale)
	return atlas


func _pack_viajante_rigs() -> Array[Image]:
	var base_sword: Image = Image.load_from_file(ProjectSettings.globalize_path(BASE_SWORD_RES))
	if base_sword == null:
		push_error("Failed to load base viajante_sword_spritesheet.png")
		return []
	base_sword.convert(Image.FORMAT_RGBA8)
	var idle0: Image = base_sword.get_region(Rect2i(0, 0, CHAR_CELL_W, CHAR_CELL_H))
	var idle_bbox: Rect2i = _get_tight_bbox(idle0)
	var target_h: int = idle_bbox.size.y
	var foot_y: int = idle_bbox.position.y + idle_bbox.size.y - 1
	print("BASE idle_h=%d foot_y=%d" % [target_h, foot_y])

	var base_rows_json: Dictionary = _load_json(OUT_CHARS_RES + "viajante_sword_spritesheet.json")
	var base_anims: Dictionary = base_rows_json.get("animations", {})

	var previews: Array[Image] = []
	for spec in RIG_SPECS:
		var style: String = str(spec["style"])
		var path: String = str(spec["path"])
		var hands: Array = spec["hands"]
		var src: Image = Image.load_from_file(path)
		if src == null:
			push_error("Failed to load rig " + style)
			return []
		src.convert(Image.FORMAT_RGBA8)

		var rows: Array[Vector2i] = _segment_rows(src)
		if rows.size() != 2:
			push_error("Rig %s expected 2 rows, found %d: %s" % [style, rows.size(), str(rows)])
			return []
		var crops: Array[Image] = []
		for r in range(2):
			var ry: Vector2i = rows[r]
			var band: Image = src.get_region(Rect2i(0, ry.x, src.get_width(), ry.y - ry.x + 1))
			var segs: Array[Vector2i] = _segment_columns(band, 20)
			if segs.size() != 4:
				push_error("Rig %s row %d expected 4 cols, found %d" % [style, r, segs.size()])
				return []
			for seg in segs:
				var slice: Image = band.get_region(Rect2i(seg.x, 0, seg.y - seg.x + 1, band.get_height()))
				crops.append(slice.get_region(_get_tight_bbox(slice)))

		# Scale from frame 7 (upright standing return pose) so raised arms & crouches keep true constant anatomical scale
		var ref_h: float = float(crops[7].get_height())
		var uniform_scale: float = float(target_h) / maxf(1.0, ref_h)

		var atlas: Image = Image.create(CHAR_CELL_W * 8, CHAR_CELL_H * 4, false, Image.FORMAT_RGBA8)
		atlas.fill(Color(0, 0, 0, 0))
		atlas.blit_rect(base_sword, Rect2i(0, 0, base_sword.get_width(), 192), Vector2i(0, 0))

		var atk_frames: Array[Dictionary] = []
		var parts: Array[String] = []
		for i in range(8):
			var c: Image = crops[i]
			var cw: float = float(c.get_width())
			var ch: float = float(c.get_height())
			var dw: int = maxi(1, int(roundf(cw * uniform_scale)))
			var dh: int = maxi(1, int(roundf(ch * uniform_scale)))
			if dw > CHAR_CELL_W - 2 or dh > CHAR_CELL_H - 2:
				var fs: float = minf(float(CHAR_CELL_W - 2) / cw, float(CHAR_CELL_H - 2) / ch)
				dw = maxi(1, int(roundf(cw * fs)))
				dh = maxi(1, int(roundf(ch * fs)))
			var resized: Image = c.duplicate()
			resized.resize(dw, dh, Image.INTERPOLATE_NEAREST)
			var cell_x: int = i * CHAR_CELL_W
			var cell_y: int = 192
			var dx: int = cell_x + CHAR_ANCHOR_X - (dw / 2)
			var dy: int = cell_y + foot_y + 1 - dh
			atlas.blit_rect(resized, Rect2i(0, 0, dw, dh), Vector2i(dx, dy))
			atk_frames.append({
				"frame": i, "x": cell_x, "y": cell_y, "w": CHAR_CELL_W, "h": CHAR_CELL_H,
				"hand": hands[i]
			})
			parts.append("%dx%d" % [dw, dh])

		var png_res: String = OUT_CHARS_RES + "viajante_%s_spritesheet.png" % style
		var json_res: String = OUT_CHARS_RES + "viajante_%s_spritesheet.json" % style
		atlas.save_png(ProjectSettings.globalize_path(png_res))

		var anims_out: Dictionary = {
			"idle": base_anims.get("idle", {}),
			"move": base_anims.get("move", {}),
			"jump": base_anims.get("jump", {}),
			"attack": {"frameCount": 8, "frames": atk_frames}
		}
		var meta: Dictionary = {
			"character": "viajante",
			"weapon_style": style,
			"draw_equipped_item": true,
			"baseSize": {"w": CHAR_CELL_W, "h": CHAR_CELL_H},
			"anchor": {"x": CHAR_ANCHOR_X, "y": CHAR_ANCHOR_Y},
			"scale": 1.0,
			"facing": "right",
			"animations": anims_out
		}
		var jf: FileAccess = FileAccess.open(ProjectSettings.globalize_path(json_res), FileAccess.WRITE)
		jf.store_string(JSON.stringify(meta, "  "))
		jf.close()

		previews.append(atlas.get_region(Rect2i(0, 192, CHAR_CELL_W * 8, CHAR_CELL_H)))
		print("PACKED rig=%s ref_h=%.0f scale=%.4f sizes=[%s]" % [style, ref_h, uniform_scale, ", ".join(parts)])
	return previews


func _pack_vfx_sheets() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for spec in VFX_SPECS:
		var vid: String = str(spec["id"])
		var path: String = str(spec["path"])
		var cw: int = int(spec["cw"])
		var ch: int = int(spec["ch"])
		var target: float = float(spec["target"])
		var mode: String = str(spec["mode"])
		var ref_idx: int = int(spec["ref_frame"])
		var align_bottom: int = int(spec["align_bottom"])

		var img: Image = Image.load_from_file(path)
		if img == null:
			push_error("Failed to load vfx " + vid)
			return []
		img.convert(Image.FORMAT_RGBA8)

		var segs: Array[Vector2i] = _segment_columns(img, 60)
		var used_fallback: bool = false
		if segs.size() != 4:
			segs = _quarter_segments(img.get_width())
			used_fallback = true
		var crops: Array[Image] = _crop_segments(img, segs)

		var ref_crop: Image = crops[ref_idx]
		var ref_dim: float = float(ref_crop.get_width()) if mode == "width" else (float(ref_crop.get_height()) if mode == "height" else float(maxi(ref_crop.get_width(), ref_crop.get_height())))
		var uniform_scale: float = target / maxf(1.0, ref_dim)

		var atlas: Image = Image.create(cw * 4, ch, false, Image.FORMAT_RGBA8)
		atlas.fill(Color(0, 0, 0, 0))
		var frames_meta: Array[Dictionary] = []
		var parts: Array[String] = []
		for i in range(4):
			var c: Image = crops[i]
			var dw: int = maxi(1, int(roundf(float(c.get_width()) * uniform_scale)))
			var dh: int = maxi(1, int(roundf(float(c.get_height()) * uniform_scale)))
			if dw > cw - 2 or dh > ch - 2:
				var fs: float = minf(float(cw - 2) / float(c.get_width()), float(ch - 2) / float(c.get_height()))
				dw = maxi(1, int(roundf(float(c.get_width()) * fs)))
				dh = maxi(1, int(roundf(float(c.get_height()) * fs)))
			var r: Image = c.duplicate()
			r.resize(dw, dh, Image.INTERPOLATE_NEAREST)
			var dx: int = (cw - dw) / 2
			var dy: int = (align_bottom - dh) if align_bottom >= 0 else (ch - dh) / 2
			if dy < 0:
				dy = 0
			atlas.blit_rect(r, Rect2i(0, 0, dw, dh), Vector2i(i * cw + dx, dy))
			frames_meta.append({"frame": i, "x": i * cw, "y": 0, "w": cw, "h": ch})
			parts.append("%dx%d" % [dw, dh])

		atlas.save_png(ProjectSettings.globalize_path(OUT_VFX_RES + vid + "_spritesheet.png"))
		var jf: FileAccess = FileAccess.open(ProjectSettings.globalize_path(OUT_VFX_RES + vid + "_spritesheet.json"), FileAccess.WRITE)
		jf.store_string(JSON.stringify({"id": vid, "frameSize": {"w": cw, "h": ch}, "frameCount": 4, "frames": frames_meta}, "  "))
		jf.close()
		results.append({"id": vid, "img": atlas, "cw": cw, "ch": ch})
		print("PACKED vfx=%s cell=%dx%d qtr=%s scale=%.4f sizes=[%s]" % [vid, cw, ch, str(used_fallback), uniform_scale, ", ".join(parts)])
	return results


func _quarter_segments(w: int) -> Array[Vector2i]:
	var q: int = w / 4
	return [
		Vector2i(0, q - 1),
		Vector2i(q, q * 2 - 1),
		Vector2i(q * 2, q * 3 - 1),
		Vector2i(q * 3, w - 1)
	]


func _crop_segments(img: Image, segs: Array[Vector2i]) -> Array[Image]:
	var out: Array[Image] = []
	for seg in segs:
		var slice: Image = img.get_region(Rect2i(seg.x, 0, seg.y - seg.x + 1, img.get_height()))
		var bbox: Rect2i = _get_tight_bbox(slice)
		if bbox.size.x <= 0 or bbox.size.y <= 0:
			out.append(Image.create(4, 4, false, Image.FORMAT_RGBA8))
		else:
			out.append(slice.get_region(bbox))
	return out


func _segment_rows(img: Image) -> Array[Vector2i]:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var row_has_px: PackedByteArray = PackedByteArray()
	row_has_px.resize(h)
	row_has_px.fill(0)
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.05:
				row_has_px[y] = 1
				break
	var raw_runs: Array[Vector2i] = []
	var in_run: bool = false
	var sy: int = 0
	for y in range(h):
		if row_has_px[y] != 0:
			if not in_run:
				in_run = true
				sy = y
		elif in_run:
			in_run = false
			raw_runs.append(Vector2i(sy, y - 1))
	if in_run:
		raw_runs.append(Vector2i(sy, h - 1))
	var merged: Array[Vector2i] = []
	for run in raw_runs:
		if not merged.is_empty() and (run.x - merged[merged.size() - 1].y) <= 8:
			merged[merged.size() - 1].y = run.y
		else:
			merged.append(run)
	var filtered: Array[Vector2i] = []
	for s in merged:
		if (s.y - s.x + 1) >= 40:
			filtered.append(s)
	return filtered


func _segment_columns(img: Image, merge_gap: int) -> Array[Vector2i]:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var col_has_px: PackedByteArray = PackedByteArray()
	col_has_px.resize(w)
	col_has_px.fill(0)
	for x in range(w):
		for y in range(h):
			if img.get_pixel(x, y).a > 0.05:
				col_has_px[x] = 1
				break
	var raw_runs: Array[Vector2i] = []
	var in_run: bool = false
	var sx: int = 0
	for x in range(w):
		if col_has_px[x] != 0:
			if not in_run:
				in_run = true
				sx = x
		elif in_run:
			in_run = false
			raw_runs.append(Vector2i(sx, x - 1))
	if in_run:
		raw_runs.append(Vector2i(sx, w - 1))
	var merged: Array[Vector2i] = []
	for run in raw_runs:
		if not merged.is_empty() and (run.x - merged[merged.size() - 1].y) <= merge_gap:
			merged[merged.size() - 1].y = run.y
		else:
			merged.append(run)
	return merged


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
				if x < min_x: min_x = x
				if x > max_x: max_x = x
				if y < min_y: min_y = y
				if y > max_y: max_y = y
	if max_x < min_x:
		return Rect2i(0, 0, 0, 0)
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


func _load_json(res_path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(res_path), FileAccess.READ)
	if f == null:
		return {}
	var t: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(t)
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func _save_rig_preview(rows: Array[Image]) -> void:
	var bw: int = CHAR_CELL_W * 8
	var bh: int = CHAR_CELL_H * rows.size()
	var bg: Image = Image.create(bw, bh, false, Image.FORMAT_RGBA8)
	bg.fill(Color("#1E2030"))
	var gc: Color = Color("#343850")
	for r in range(rows.size()):
		var y0: int = r * CHAR_CELL_H
		for x in range(bw):
			bg.set_pixel(x, y0, gc)
			bg.set_pixel(x, y0 + CHAR_ANCHOR_Y, Color("#4D5E45"))
		for c in range(8):
			for y in range(y0, y0 + CHAR_CELL_H):
				bg.set_pixel(c * CHAR_CELL_W, y, gc)
		bg.blend_rect(rows[r], Rect2i(0, 0, rows[r].get_width(), rows[r].get_height()), Vector2i(0, y0))
	bg.resize(bw * 2, bh * 2, Image.INTERPOLATE_NEAREST)
	bg.save_png(SCRATCH_DIR + "viajante_rigs_preview.png")


func _save_vfx_preview(clay_img: Image, vfx_sheets: Array[Dictionary]) -> void:
	var max_w: int = 256
	var total_h: int = 48
	for v in vfx_sheets:
		total_h += int(v["ch"])
	var bg: Image = Image.create(max_w, total_h, false, Image.FORMAT_RGBA8)
	bg.fill(Color("#1E2030"))
	var gc: Color = Color("#343850")
	bg.blend_rect(clay_img, Rect2i(0, 0, clay_img.get_width(), clay_img.get_height()), Vector2i(0, 0))
	var y_cur: int = 48
	for v in vfx_sheets:
		var im: Image = v["img"] as Image
		var cw: int = int(v["cw"])
		var ch: int = int(v["ch"])
		for x in range(max_w):
			bg.set_pixel(x, y_cur, gc)
		for c in range(4):
			for y in range(y_cur, y_cur + ch):
				bg.set_pixel(c * cw, y, gc)
		bg.blend_rect(im, Rect2i(0, 0, im.get_width(), im.get_height()), Vector2i(0, y_cur))
		y_cur += ch
	bg.resize(max_w * 3, total_h * 3, Image.INTERPOLATE_NEAREST)
	bg.save_png(SCRATCH_DIR + "vfx_and_clay_preview.png")
