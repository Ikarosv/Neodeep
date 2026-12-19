extends SceneTree

const OUT_VFX_RES: String = "res://assets/vfx/"
const PREVIEW_PATH: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/scratch/vfx_extra_preview.png"

const SPECS: Array[Dictionary] = [
	{
		"id": "rune_wisp_despawn",
		"path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797640738456_1695d4c8.png",
		"cw": 32, "ch": 32, "target": 24, "mode": "max", "ref_frame": 0, "align_bottom": -1
	},
	{
		"id": "acid_puddle",
		"path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797640738465_35609cb0.png",
		"cw": 64, "ch": 32, "target": 52, "mode": "width", "ref_frame": 0, "align_bottom": 30
	},
	{
		"id": "wood_turret_dismantle",
		"path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797640738493_7babfef2.png",
		"cw": 48, "ch": 48, "target": 32, "mode": "height", "ref_frame": 0, "align_bottom": 46
	}
]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_VFX_RES))
	DirAccess.make_dir_recursive_absolute(PREVIEW_PATH.get_base_dir())
	var results: Array[Dictionary] = []

	for spec in SPECS:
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
			push_error("Failed to load " + vid)
			quit(1)
			return
		img.convert(Image.FORMAT_RGBA8)

		var segs: Array[Vector2i] = _segment_columns(img, 60)
		var used_qtr: bool = false
		if segs.size() != 4:
			segs = _quarter_segments(img.get_width())
			used_qtr = true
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
		results.append({"id": vid, "img": atlas, "cw": cw, "ch": ch, "align_bottom": align_bottom})
		print("PACKED %s cell=%dx%d qtr=%s scale=%.4f sizes=[%s]" % [vid, cw, ch, str(used_qtr), uniform_scale, ", ".join(parts)])

	var max_w: int = 256
	var total_h: int = 0
	for v in results:
		total_h += int(v["ch"])
	var bg: Image = Image.create(max_w, total_h, false, Image.FORMAT_RGBA8)
	bg.fill(Color("#1E2030"))
	var gc: Color = Color("#343850")
	var yc: int = 0
	for v in results:
		var im: Image = v["img"] as Image
		var cw: int = int(v["cw"])
		var ch: int = int(v["ch"])
		var ab: int = int(v["align_bottom"])
		for x in range(max_w):
			bg.set_pixel(x, yc, gc)
			if ab >= 0:
				bg.set_pixel(x, yc + ab, Color("#4D5E45"))
		for c in range(4):
			for y in range(yc, yc + ch):
				bg.set_pixel(c * cw, y, gc)
		bg.blend_rect(im, Rect2i(0, 0, im.get_width(), im.get_height()), Vector2i(0, yc))
		yc += ch
	bg.resize(max_w * 3, total_h * 3, Image.INTERPOLATE_NEAREST)
	bg.save_png(PREVIEW_PATH)
	print("PREVIEW_SAVED: " + PREVIEW_PATH)
	quit(0)


func _quarter_segments(w: int) -> Array[Vector2i]:
	var q: int = w / 4
	return [Vector2i(0, q - 1), Vector2i(q, q * 2 - 1), Vector2i(q * 2, q * 3 - 1), Vector2i(q * 3, w - 1)]


func _crop_segments(img: Image, segs: Array[Vector2i]) -> Array[Image]:
	var out: Array[Image] = []
	for seg in segs:
		var slice: Image = img.get_region(Rect2i(seg.x, 0, seg.y - seg.x + 1, img.get_height()))
		var bbox: Rect2i = _get_tight_bbox(slice)
		out.append(Image.create(4, 4, false, Image.FORMAT_RGBA8) if bbox.size.x <= 0 or bbox.size.y <= 0 else slice.get_region(bbox))
	return out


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
