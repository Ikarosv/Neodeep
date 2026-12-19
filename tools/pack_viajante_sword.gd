extends SceneTree

const BASE_SHEET_RES: String = "res://assets/characters/viajante/viajante_spritesheet.png"
const SWORD_IMG_PATH: String = "C:/Users/ikaro/.gemini/antigravity/brain/2450bf83-a044-47e5-ac8d-855eb2e03b1d/.user_uploaded/media_1797625112690_3797d642.png"
const OUT_PNG_RES: String = "res://assets/characters/viajante/viajante_sword_spritesheet.png"
const OUT_JSON_RES: String = "res://assets/characters/viajante/viajante_sword_spritesheet.json"

const CELL_W: int = 96
const CELL_H: int = 64
const ANCHOR_X: int = 48
const ANCHOR_Y: int = 62
const EXPECTED_COUNTS: Array[int] = [4, 6, 3, 5]
const ROW_NAMES: Array[String] = ["idle", "move", "jump", "attack"]


func _init() -> void:
	var base_sheet: Image = Image.load_from_file(ProjectSettings.globalize_path(BASE_SHEET_RES))
	if base_sheet == null:
		push_error("Failed to load base viajante_spritesheet.png")
		quit(1)
		return
	base_sheet.convert(Image.FORMAT_RGBA8)
	var idle0: Image = base_sheet.get_region(Rect2i(0, 0, 80, 64))
	var idle_bbox: Rect2i = _get_tight_bbox(idle0)
	var target_h: int = idle_bbox.size.y
	var foot_y: int = idle_bbox.position.y + idle_bbox.size.y - 1

	var sword_img: Image = Image.load_from_file(SWORD_IMG_PATH)
	if sword_img == null:
		push_error("Failed to load uploaded sword image: " + SWORD_IMG_PATH)
		quit(1)
		return
	sword_img.convert(Image.FORMAT_RGBA8)

	# 4-connected exterior flood-fill (keeps white eye pixels & cyan/silver slash arcs)
	_flood_clear_exterior(sword_img)
	_cleanup_white_fringe(sword_img)

	# Segment 4 horizontal rows
	var rows: Array[Vector2i] = _segment_rows(sword_img)
	if rows.size() != 4:
		push_error("Expected 4 rows in sword sheet, found %d" % rows.size())
		quit(1)
		return

	var all_crops: Array = [] # Array of Array[Image]
	var row_counts: Array[int] = []
	for r in range(4):
		var ry: Vector2i = rows[r]
		var band: Image = sword_img.get_region(Rect2i(0, ry.x, sword_img.get_width(), ry.y - ry.x + 1))
		var segs: Array[Vector2i] = _segment_columns(band, 14)
		row_counts.append(segs.size())
		var row_crops: Array[Image] = []
		for seg in segs:
			var slice: Image = band.get_region(Rect2i(seg.x, 0, seg.y - seg.x + 1, band.get_height()))
			var bbox: Rect2i = _get_tight_bbox(slice)
			if bbox.size.x > 0 and bbox.size.y > 0:
				row_crops.append(slice.get_region(bbox))
		all_crops.append(row_crops)

	print("DETECTED_ROW_COUNTS: ", row_counts)
	for r in range(4):
		if (all_crops[r] as Array).size() != EXPECTED_COUNTS[r]:
			push_error("Row %d (%s) expected %d frames, found %d" % [r, ROW_NAMES[r], EXPECTED_COUNTS[r], (all_crops[r] as Array).size()])
			quit(1)
			return

	# Uniform scale from median height of Row 0 (idle 4 frames)
	var idle_heights: Array[int] = []
	for img_f in all_crops[0]:
		idle_heights.append((img_f as Image).get_height())
	idle_heights.sort()
	var median_idle_h: float = float(idle_heights[idle_heights.size() / 2])
	var uniform_scale: float = float(target_h) / maxf(1.0, median_idle_h)

	var atlas: Image = Image.create(CELL_W * 6, CELL_H * 4, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))

	var anims_dict: Dictionary = {}
	for r in range(4):
		var row_crops: Array = all_crops[r]
		var frames_meta: Array[Dictionary] = []
		for c in range(row_crops.size()):
			var src_crop: Image = row_crops[c] as Image
			var cw: float = float(src_crop.get_width())
			var ch: float = float(src_crop.get_height())
			var s: float = uniform_scale
			var dw: int = int(roundf(cw * s))
			var dh: int = int(roundf(ch * s))
			if dw > CELL_W - 2 or dh > CELL_H - 2:
				var fit_s: float = minf(float(CELL_W - 2) / cw, float(CELL_H - 2) / ch)
				dw = int(roundf(cw * fit_s))
				dh = int(roundf(ch * fit_s))
			var resized: Image = src_crop.duplicate()
			resized.resize(maxi(1, dw), maxi(1, dh), Image.INTERPOLATE_NEAREST)

			var cell_x: int = c * CELL_W
			var cell_y: int = r * CELL_H
			var dest_x: int = cell_x + ANCHOR_X - (dw / 2)
			var dest_y: int = cell_y + foot_y + 1 - dh
			atlas.blit_rect(resized, Rect2i(0, 0, dw, dh), Vector2i(dest_x, dest_y))
			frames_meta.append({"frame": c, "x": cell_x, "y": cell_y, "w": CELL_W, "h": CELL_H})

		anims_dict[ROW_NAMES[r]] = {
			"frameCount": frames_meta.size(),
			"frames": frames_meta
		}

	var abs_png: String = ProjectSettings.globalize_path(OUT_PNG_RES)
	var err: Error = atlas.save_png(abs_png)
	if err != OK:
		push_error("Failed to save PNG: %d" % err)
		quit(1)
		return

	var meta: Dictionary = {
		"character": "viajante",
		"weapon_style": "sword",
		"baseSize": {"w": CELL_W, "h": CELL_H},
		"anchor": {"x": ANCHOR_X, "y": ANCHOR_Y},
		"scale": 1.0,
		"facing": "right",
		"animations": anims_dict
	}
	var abs_json: String = ProjectSettings.globalize_path(OUT_JSON_RES)
	var jf: FileAccess = FileAccess.open(abs_json, FileAccess.WRITE)
	jf.store_string(JSON.stringify(meta, "  "))
	jf.close()

	print("VIAJANTE_SWORD_PACKED_OK: 576x256 (96x64) idle_h=%d foot_y=%d median_idle_h=%.1f scale=%.3f" % [target_h, foot_y, median_idle_h, uniform_scale])
	quit(0)


func _is_exterior_bg(c: Color) -> bool:
	return c.a < 0.1 or (c.r > 0.93 and c.g > 0.93 and c.b > 0.93)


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
		if pt.x > 0:
			queue.append(Vector2i(pt.x - 1, pt.y))
		if pt.x < w - 1:
			queue.append(Vector2i(pt.x + 1, pt.y))
		if pt.y > 0:
			queue.append(Vector2i(pt.x, pt.y - 1))
		if pt.y < h - 1:
			queue.append(Vector2i(pt.x, pt.y + 1))


func _cleanup_white_fringe(img: Image) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var to_clear: Array[Vector2i] = []
	for y in range(h):
		for x in range(w):
			var c: Color = img.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			if not (c.r > 0.89 and c.g > 0.89 and c.b > 0.89):
				continue
			var touches_trans: bool = false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if dx == 0 and dy == 0:
						continue
					var nx: int = x + dx
					var ny: int = y + dy
					if nx < 0 or nx >= w or ny < 0 or ny >= h or img.get_pixel(nx, ny).a <= 0.0:
						touches_trans = true
						break
				if touches_trans:
					break
			if touches_trans:
				to_clear.append(Vector2i(x, y))
	for pt in to_clear:
		img.set_pixel(pt.x, pt.y, Color(0, 0, 0, 0))


func _segment_rows(img: Image) -> Array[Vector2i]:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var row_has_px: PackedByteArray = PackedByteArray()
	row_has_px.resize(h)
	row_has_px.fill(0)
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.0:
				row_has_px[y] = 1
				break

	var raw_runs: Array[Vector2i] = []
	var in_run: bool = false
	var start_y: int = 0
	for y in range(h):
		if row_has_px[y] != 0:
			if not in_run:
				in_run = true
				start_y = y
		else:
			if in_run:
				in_run = false
				raw_runs.append(Vector2i(start_y, y - 1))
	if in_run:
		raw_runs.append(Vector2i(start_y, h - 1))

	var merged: Array[Vector2i] = []
	for run in raw_runs:
		if not merged.is_empty() and (run.x - merged[merged.size() - 1].y) <= 4:
			merged[merged.size() - 1].y = run.y
		else:
			merged.append(run)

	var filtered: Array[Vector2i] = []
	for seg in merged:
		if (seg.y - seg.x + 1) >= 20:
			filtered.append(seg)
	return filtered


func _segment_columns(img: Image, merge_gap: int) -> Array[Vector2i]:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var col_has_px: PackedByteArray = PackedByteArray()
	col_has_px.resize(w)
	col_has_px.fill(0)
	for x in range(w):
		for y in range(h):
			if img.get_pixel(x, y).a > 0.0:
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

	var filtered: Array[Vector2i] = []
	for seg in merged:
		if (seg.y - seg.x + 1) >= 16:
			filtered.append(seg)
	return filtered


func _get_tight_bbox(img: Image) -> Rect2i:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var min_x: int = w
	var min_y: int = h
	var max_x: int = -1
	var max_y: int = -1
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.0:
				if x < min_x:
					min_x = x
				if y < min_y:
					min_y = y
				if x > max_x:
					max_x = x
				if y > max_y:
					max_y = y
	if max_x < min_x or max_y < min_y:
		return Rect2i()
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)
