extends SceneTree

const BASE_SWORD_RES: String = "res://assets/characters/viajante/viajante_sword_spritesheet.png"
const CLIMB_IMG_PATH: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797643199461_fcba1618.png"
const OUT_PNG_RES: String = "res://assets/characters/viajante/viajante_climb_spritesheet.png"
const OUT_JSON_RES: String = "res://assets/characters/viajante/viajante_climb_spritesheet.json"
const PREVIEW_PATH: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/scratch/viajante_climb_preview.png"

const CELL_W: int = 80
const CELL_H: int = 64
const ANCHOR_X: int = 40
const ANCHOR_Y: int = 62


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(PREVIEW_PATH.get_base_dir())

	var base_sword: Image = Image.load_from_file(ProjectSettings.globalize_path(BASE_SWORD_RES))
	if base_sword == null:
		push_error("Failed to load base viajante_sword_spritesheet.png")
		quit(1)
		return
	base_sword.convert(Image.FORMAT_RGBA8)
	var idle0: Image = base_sword.get_region(Rect2i(0, 0, CELL_W, CELL_H))
	var idle_bbox: Rect2i = _get_tight_bbox(idle0)
	var target_h: int = idle_bbox.size.y
	var foot_y: int = idle_bbox.position.y + idle_bbox.size.y - 1

	var src: Image = Image.load_from_file(CLIMB_IMG_PATH)
	if src == null:
		push_error("Failed to load climb image")
		quit(1)
		return
	src.convert(Image.FORMAT_RGBA8)

	var segs: Array[Vector2i] = _segment_columns(src, 20)
	if segs.size() != 4:
		var q: int = src.get_width() / 4
		segs = [Vector2i(0, q - 1), Vector2i(q, q * 2 - 1), Vector2i(q * 2, q * 3 - 1), Vector2i(q * 3, src.get_width() - 1)]

	var crops: Array[Image] = []
	for seg in segs:
		var slice: Image = src.get_region(Rect2i(seg.x, 0, seg.y - seg.x + 1, src.get_height()))
		crops.append(slice.get_region(_get_tight_bbox(slice)))

	# Scale from frame 1 (neutral mid-transition with both hands at shoulder height)
	var ref_h: float = float(crops[1].get_height())
	var uniform_scale: float = float(target_h) / maxf(1.0, ref_h)

	var atlas: Image = Image.create(CELL_W * 4, CELL_H, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	var frames_meta: Array[Dictionary] = []
	var parts: Array[String] = []
	for i in range(4):
		var c: Image = crops[i]
		var dw: int = maxi(1, int(roundf(float(c.get_width()) * uniform_scale)))
		var dh: int = maxi(1, int(roundf(float(c.get_height()) * uniform_scale)))
		if dw > CELL_W - 2 or dh > CELL_H - 2:
			var fs: float = minf(float(CELL_W - 2) / float(c.get_width()), float(CELL_H - 2) / float(c.get_height()))
			dw = maxi(1, int(roundf(float(c.get_width()) * fs)))
			dh = maxi(1, int(roundf(float(c.get_height()) * fs)))
		var resized: Image = c.duplicate()
		resized.resize(dw, dh, Image.INTERPOLATE_NEAREST)
		var cell_x: int = i * CELL_W
		var dx: int = cell_x + ANCHOR_X - (dw / 2)
		var dy: int = foot_y + 1 - dh
		if dy < 0:
			dy = 0
		atlas.blit_rect(resized, Rect2i(0, 0, dw, dh), Vector2i(dx, dy))
		frames_meta.append({"frame": i, "x": cell_x, "y": 0, "w": CELL_W, "h": CELL_H})
		parts.append("%dx%d" % [dw, dh])

	atlas.save_png(ProjectSettings.globalize_path(OUT_PNG_RES))
	var meta: Dictionary = {
		"character": "viajante",
		"baseSize": {"w": CELL_W, "h": CELL_H},
		"anchor": {"x": ANCHOR_X, "y": ANCHOR_Y},
		"scale": 1.0,
		"facing": "right",
		"animations": {
			"climb": {
				"frameCount": 4,
				"frames": frames_meta
			}
		}
	}
	var jf: FileAccess = FileAccess.open(ProjectSettings.globalize_path(OUT_JSON_RES), FileAccess.WRITE)
	jf.store_string(JSON.stringify(meta, "  "))
	jf.close()

	var bg: Image = Image.create(CELL_W * 4, CELL_H, false, Image.FORMAT_RGBA8)
	bg.fill(Color("#1E2030"))
	for x in range(CELL_W * 4):
		bg.set_pixel(x, 0, Color("#343850"))
		bg.set_pixel(x, ANCHOR_Y, Color("#4D5E45"))
	for col in range(4):
		for y in range(CELL_H):
			bg.set_pixel(col * CELL_W, y, Color("#343850"))
	bg.blend_rect(atlas, Rect2i(0, 0, atlas.get_width(), atlas.get_height()), Vector2i(0, 0))
	bg.resize(CELL_W * 4 * 3, CELL_H * 3, Image.INTERPOLATE_NEAREST)
	bg.save_png(PREVIEW_PATH)

	print("PACKED viajante_climb target_h=%d foot_y=%d ref_h=%.0f scale=%.4f sizes=[%s]" % [target_h, foot_y, ref_h, uniform_scale, ", ".join(parts)])
	quit(0)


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
