extends SceneTree

const OUT_DIR_RES: String = "res://assets/weapons/"
const PREVIEW_PATH: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/scratch/tier0_weapons_preview.png"
const CELL_W: int = 48
const CELL_H: int = 48
const POSES: Array[String] = ["carry", "horiz", "slash", "low"]

const WEAPONS: Array[Dictionary] = [
	{
		"id": "wood_turret_kit",
		"path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797636716604_648d74f5.png",
		"target_px": 28,
		"is_bow": false
	},
	{
		"id": "wood_lyre",
		"path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797636716626_2cb87d80.png",
		"target_px": 26,
		"is_bow": false
	},
	{
		"id": "stone_tablet",
		"path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797636716633_634c80bf.png",
		"target_px": 28,
		"is_bow": false
	},
	{
		"id": "wood_chime",
		"path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797636716647_df091fce.png",
		"target_px": 28,
		"is_bow": false
	},
	{
		"id": "wood_staff",
		"path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797636716654_86f22c71.png",
		"target_px": 32,
		"is_bow": false
	},
	{
		"id": "flint_dagger",
		"path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797636716666_d3662688.png",
		"target_px": 24,
		"is_bow": false
	},
	{
		"id": "hunter_bow",
		"path": "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797636716696_1d519646.png",
		"target_px": 30,
		"is_bow": true
	}
]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(PREVIEW_PATH.get_base_dir())
	var packed_sheets: Array[Image] = []

	for spec in WEAPONS:
		var item_id: String = str(spec["id"])
		var src_path: String = str(spec["path"])
		var target_px: int = int(spec["target_px"])
		var is_bow: bool = bool(spec["is_bow"])

		var img: Image = Image.load_from_file(src_path)
		if img == null:
			push_error("Failed to load image: " + src_path)
			quit(1)
			return
		img.convert(Image.FORMAT_RGBA8)

		var segs: Array[Vector2i] = _segment_columns(img, 36)
		if segs.size() != 4:
			push_error("Expected 4 segments for %s, found %d: %s" % [item_id, segs.size(), str(segs)])
			quit(1)
			return

		var crops: Array[Image] = []
		for seg in segs:
			var slice: Image = img.get_region(Rect2i(seg.x, 0, seg.y - seg.x + 1, img.get_height()))
			var bbox: Rect2i = _get_tight_bbox(slice)
			if bbox.size.x <= 0 or bbox.size.y <= 0:
				push_error("Empty bbox for %s seg %s" % [item_id, str(seg)])
				quit(1)
				return
			crops.append(slice.get_region(bbox))

		var crop0: Image = crops[0]
		var uniform_scale: float = float(target_px) / float(maxi(crop0.get_width(), crop0.get_height()))

		var atlas: Image = Image.create(CELL_W * 4, CELL_H, false, Image.FORMAT_RGBA8)
		atlas.fill(Color(0, 0, 0, 0))

		var poses_meta: Dictionary = {}
		var info_parts: Array[String] = []

		for i in range(4):
			var pose_name: String = POSES[i]
			var crop: Image = crops[i]
			var cw: float = float(crop.get_width())
			var ch: float = float(crop.get_height())
			var dw: int = maxi(1, int(roundf(cw * uniform_scale)))
			var dh: int = maxi(1, int(roundf(ch * uniform_scale)))
			if dw > 46 or dh > 46:
				var fit_s: float = minf(46.0 / cw, 46.0 / ch)
				dw = maxi(1, int(roundf(cw * fit_s)))
				dh = maxi(1, int(roundf(ch * fit_s)))

			var resized: Image = crop.duplicate()
			resized.resize(dw, dh, Image.INTERPOLATE_NEAREST)

			var cell_x: int = i * CELL_W
			var dest_x: int = (CELL_W - dw) / 2
			var dest_y: int = (CELL_H - dh) / 2
			atlas.blit_rect(resized, Rect2i(0, 0, dw, dh), Vector2i(cell_x + dest_x, dest_y))

			var piv: Vector2i = _compute_pivot(pose_name, dest_x, dest_y, dw, dh, is_bow)
			poses_meta[pose_name] = {
				"x": cell_x,
				"y": 0,
				"w": CELL_W,
				"h": CELL_H,
				"pivot": {"x": piv.x, "y": piv.y}
			}
			info_parts.append("%s:%dx%d->%dx%d" % [pose_name, crop.get_width(), crop.get_height(), dw, dh])

		var out_png_abs: String = ProjectSettings.globalize_path(OUT_DIR_RES + item_id + "_spritesheet.png")
		var err: Error = atlas.save_png(out_png_abs)
		if err != OK:
			push_error("Failed to save %s: %d" % [out_png_abs, err])
			quit(1)
			return

		var meta: Dictionary = {
			"item_id": item_id,
			"cellSize": {"w": CELL_W, "h": CELL_H},
			"scale": 1.0,
			"poses": poses_meta
		}
		var out_json_abs: String = ProjectSettings.globalize_path(OUT_DIR_RES + item_id + "_spritesheet.json")
		var jf: FileAccess = FileAccess.open(out_json_abs, FileAccess.WRITE)
		jf.store_string(JSON.stringify(meta, "  "))
		jf.close()

		packed_sheets.append(atlas)
		print("PACKED %s scale=%.4f [%s]" % [item_id, uniform_scale, ", ".join(info_parts)])

	_save_preview(packed_sheets)
	print("PREVIEW_SAVED: " + PREVIEW_PATH)
	quit(0)


func _compute_pivot(pose_name: String, dest_x: int, dest_y: int, dw: int, dh: int, is_bow: bool) -> Vector2i:
	if is_bow:
		if pose_name == "carry":
			return Vector2i(dest_x + int(roundf(dw * 0.55)), dest_y + int(roundf(dh * 0.55)))
		if pose_name == "horiz":
			return Vector2i(dest_x + int(roundf(dw * 0.70)), dest_y + int(roundf(dh * 0.50)))
		if pose_name == "slash":
			return Vector2i(dest_x + int(roundf(dw * 0.65)), dest_y + int(roundf(dh * 0.50)))
		return Vector2i(dest_x + int(roundf(dw * 0.55)), dest_y + int(roundf(dh * 0.45)))
	else:
		if pose_name == "carry":
			return Vector2i(dest_x + int(roundf(dw * 0.25)), dest_y + int(roundf(dh * 0.75)))
		if pose_name == "horiz":
			return Vector2i(dest_x + int(roundf(dw * 0.20)), dest_y + int(roundf(dh * 0.50)))
		if pose_name == "slash":
			return Vector2i(dest_x + int(roundf(dw * 0.20)), dest_y + int(roundf(dh * 0.55)))
		return Vector2i(dest_x + int(roundf(dw * 0.25)), dest_y + int(roundf(dh * 0.25)))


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
	var start_x: int = 0
	for x in range(w):
		if col_has_px[x] != 0:
			if not in_run:
				in_run = true
				start_x = x
		else:
			if in_run:
				in_run = false
				raw_runs.append(Vector2i(start_x, x - 1))
	if in_run:
		raw_runs.append(Vector2i(start_x, w - 1))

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
				if x < min_x:
					min_x = x
				if x > max_x:
					max_x = x
				if y < min_y:
					min_y = y
				if y > max_y:
					max_y = y
	if max_x < min_x:
		return Rect2i(0, 0, 0, 0)
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


func _save_preview(sheets: Array[Image]) -> void:
	var base_w: int = CELL_W * 4
	var base_h: int = CELL_H * sheets.size()
	var bg: Image = Image.create(base_w, base_h, false, Image.FORMAT_RGBA8)
	bg.fill(Color("#1E2030"))
	var grid_col: Color = Color("#343850")
	for row in range(sheets.size()):
		var y0: int = row * CELL_H
		for x in range(base_w):
			bg.set_pixel(x, y0, grid_col)
		for col in range(4):
			var x0: int = col * CELL_W
			for y in range(y0, y0 + CELL_H):
				bg.set_pixel(x0, y, grid_col)
		var sh: Image = sheets[row]
		bg.blend_rect(sh, Rect2i(0, 0, sh.get_width(), sh.get_height()), Vector2i(0, y0))
	bg.resize(base_w * 4, base_h * 4, Image.INTERPOLATE_NEAREST)
	bg.save_png(PREVIEW_PATH)
