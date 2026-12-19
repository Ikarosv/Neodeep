extends SceneTree

const SHEET_RES: String = "res://assets/characters/viajante/viajante_spritesheet.png"
const WALK_IMG_PATH: String = "C:/Users/ikaro/.gemini/antigravity/brain/2450bf83-a044-47e5-ac8d-855eb2e03b1d/.user_uploaded/media_1797622300437_beca10d2.png"

const CELL_W: int = 80
const CELL_H: int = 64
const MOVE_SLOTS: Array[Vector2i] = [
	Vector2i(320, 0),
	Vector2i(400, 0),
	Vector2i(0, 64),
	Vector2i(80, 64),
	Vector2i(160, 64),
	Vector2i(240, 64)
]


func _init() -> void:
	var abs_sheet: String = ProjectSettings.globalize_path(SHEET_RES)
	var sheet: Image = Image.load_from_file(abs_sheet)
	if sheet == null:
		push_error("Failed to load existing viajante_spritesheet.png")
		quit(1)
		return
	sheet.convert(Image.FORMAT_RGBA8)

	# Measure target_h and foot_y from existing idle frame 0 (0, 0, 80, 64)
	var idle0: Image = sheet.get_region(Rect2i(0, 0, CELL_W, CELL_H))
	var idle_bbox: Rect2i = _get_tight_bbox(idle0)
	var target_h: int = idle_bbox.size.y
	var foot_y: int = idle_bbox.position.y + idle_bbox.size.y - 1

	var walk_img: Image = Image.load_from_file(WALK_IMG_PATH)
	if walk_img == null:
		push_error("Failed to load uploaded walk image: " + WALK_IMG_PATH)
		quit(1)
		return
	walk_img.convert(Image.FORMAT_RGBA8)

	# 4-connected exterior flood-fill to remove transparent / near-white background while keeping white eye highlights
	_flood_clear_exterior(walk_img)

	# 1 pass of light anti-alias fringe cleanup touching transparent pixels
	_cleanup_white_fringe(walk_img)

	# Segment 6 frames left-to-right by X-column runs (merge <= 3px gaps, filter width < 16px)
	var segments: Array[Vector2i] = _segment_columns(walk_img)
	if segments.size() != 6:
		push_error("Expected 6 walk frames, found %d" % segments.size())
		quit(1)
		return

	var cropped_frames: Array[Image] = []
	var heights: Array[int] = []
	for seg in segments:
		var slice: Image = walk_img.get_region(Rect2i(seg.x, 0, seg.y - seg.x + 1, walk_img.get_height()))
		var bbox: Rect2i = _get_tight_bbox(slice)
		if bbox.size.x <= 0 or bbox.size.y <= 0:
			push_error("Empty bbox in walk segment %s" % str(seg))
			quit(1)
			return
		var frame_crop: Image = slice.get_region(bbox)
		cropped_frames.append(frame_crop)
		heights.append(bbox.size.y)

	var sorted_h: Array[int] = heights.duplicate()
	sorted_h.sort()
	var median_h: float = float(sorted_h[sorted_h.size() / 2])
	var uniform_scale: float = float(target_h) / maxf(1.0, median_h)

	for i in range(6):
		var src_crop: Image = cropped_frames[i]
		var s: float = uniform_scale
		var dw: int = int(roundf(float(src_crop.get_width()) * s))
		var dh: int = int(roundf(float(src_crop.get_height()) * s))
		if dw > 76 or dh > 62:
			var fit_s: float = minf(76.0 / float(src_crop.get_width()), 62.0 / float(src_crop.get_height()))
			dw = int(roundf(float(src_crop.get_width()) * fit_s))
			dh = int(roundf(float(src_crop.get_height()) * fit_s))
		var resized: Image = src_crop.duplicate()
		resized.resize(maxi(1, dw), maxi(1, dh), Image.INTERPOLATE_NEAREST)

		var slot_pos: Vector2i = MOVE_SLOTS[i]
		# Clear destination 80x64 cell to transparent
		for cy in range(CELL_H):
			for cx in range(CELL_W):
				sheet.set_pixel(slot_pos.x + cx, slot_pos.y + cy, Color(0, 0, 0, 0))

		var dest_x: int = slot_pos.x + (CELL_W / 2) - (dw / 2)
		var dest_y: int = slot_pos.y + foot_y + 1 - dh
		sheet.blit_rect(resized, Rect2i(0, 0, dw, dh), Vector2i(dest_x, dest_y))

	var err: Error = sheet.save_png(abs_sheet)
	if err != OK:
		push_error("Failed to save updated viajante_spritesheet.png: %d" % err)
		quit(1)
		return

	print("VIAJANTE_MOVE_REPLACED_OK: idle_h=%d foot_y=%d median_h=%.1f scale=%.3f" % [target_h, foot_y, median_h, uniform_scale])
	quit(0)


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
		var c: Color = img.get_pixel(pt.x, pt.y)
		if not _is_exterior_bg(c):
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
			if not (c.r > 0.88 and c.g > 0.88 and c.b > 0.88):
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


func _segment_columns(img: Image) -> Array[Vector2i]:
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
		if not merged.is_empty() and (run.x - merged[merged.size() - 1].y) <= 3:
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
