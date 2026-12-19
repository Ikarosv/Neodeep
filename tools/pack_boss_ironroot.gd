extends SceneTree

const FRAME_W: int = 256
const FRAME_H: int = 224
const ANCHOR_X: int = 128
const ANCHOR_Y: int = 218

const IDLE_STRIP_PATH: String = "C:/Users/ikaro/.gemini/antigravity/brain/2450bf83-a044-47e5-ac8d-855eb2e03b1d/ironroot_boss_idle_strip_1797622649550.jpg"
const WALK_V2_PATH: String = "C:/Users/ikaro/.gemini/antigravity/brain/2450bf83-a044-47e5-ac8d-855eb2e03b1d/ironroot_boss_walk_sheet_v2_1797622779008.jpg"
const WALK_V3_PATH: String = "C:/Users/ikaro/.gemini/antigravity/brain/2450bf83-a044-47e5-ac8d-855eb2e03b1d/ironroot_boss_spritesheet_idle_walk_v3_1797621254280.jpg"
const COMBAT_V3_PATH: String = "C:/Users/ikaro/.gemini/antigravity/brain/2450bf83-a044-47e5-ac8d-855eb2e03b1d/ironroot_boss_combat_sheet_v3_1797621257327.jpg"
const OUT_DIR: String = "res://assets/bosses/ironroot_warden"


func _init() -> void:
	var img_idle: Image = Image.load_from_file(IDLE_STRIP_PATH)
	var img_walk_v2: Image = Image.load_from_file(WALK_V2_PATH)
	var img_walk_v3: Image = Image.load_from_file(WALK_V3_PATH)
	var img_combat: Image = Image.load_from_file(COMBAT_V3_PATH)
	if img_idle == null or img_walk_v2 == null or img_walk_v3 == null or img_combat == null:
		push_error("Failed to load one or more Boss 01 source images.")
		quit(1)
		return

	var abs_out_dir: String = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_out_dir)

	var atlas: Image = Image.create(FRAME_W * 6, FRAME_H * 4, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))

	# Row 0: 4 smooth idle frames (1x4 strip), normalized to 184px tall
	for c in range(4):
		var crop: Image = _extract_cell(img_idle, c, 0, 4, 1)
		_blit_normalized(atlas, crop, c, 0, 184.0)

	# Row 1: 6 smooth walk frames combining v3 strides & v2 lifted passing strides, all normalized to 184px tall
	var walk_sources: Array = [
		{"img": img_walk_v3, "c": 0, "r": 1, "cols": 4, "rows": 2},
		{"img": img_walk_v2, "c": 2, "r": 0, "cols": 3, "rows": 2},
		{"img": img_walk_v3, "c": 1, "r": 1, "cols": 4, "rows": 2},
		{"img": img_walk_v3, "c": 2, "r": 1, "cols": 4, "rows": 2},
		{"img": img_walk_v2, "c": 2, "r": 1, "cols": 3, "rows": 2},
		{"img": img_walk_v3, "c": 3, "r": 1, "cols": 4, "rows": 2}
	]
	for c in range(6):
		var ws: Dictionary = walk_sources[c]
		var crop: Image = _extract_cell(ws["img"], int(ws["c"]), int(ws["r"]), int(ws["cols"]), int(ws["rows"]))
		_blit_normalized(atlas, crop, c, 1, 184.0)

	# Row 2: 4 attack poses from combat_v3 row 0 with per-pose normalized heights (prevents shrinking!)
	var row2_targets: Array[float] = [184.0, 184.0, 216.0, 172.0]
	for c in range(4):
		var crop: Image = _extract_cell(img_combat, c, 0, 4, 2)
		_blit_normalized(atlas, crop, c, 2, row2_targets[c])

	# Row 3: 4 boss state poses from combat_v3 row 1 with per-pose normalized heights
	var row3_targets: Array[float] = [184.0, 184.0, 156.0, 188.0]
	for c in range(4):
		var crop: Image = _extract_cell(img_combat, c, 1, 4, 2)
		_blit_normalized(atlas, crop, c, 3, row3_targets[c])

	var png_path: String = abs_out_dir.path_join("ironroot_warden_spritesheet.png")
	var err: Error = atlas.save_png(png_path)
	if err != OK:
		push_error("Failed to save ironroot_warden_spritesheet.png: %d" % err)
		quit(1)
		return

	var meta: Dictionary = {
		"boss": "boss_ironroot_warden",
		"baseSize": {"w": FRAME_W, "h": FRAME_H},
		"anchor": {"x": ANCHOR_X, "y": ANCHOR_Y},
		"scale": 1.0,
		"facing": "right",
		"animations": {
			"idle": {
				"frameCount": 4,
				"frames": [
					{"frame": 0, "x": 0, "y": 0, "w": FRAME_W, "h": FRAME_H},
					{"frame": 1, "x": FRAME_W, "y": 0, "w": FRAME_W, "h": FRAME_H},
					{"frame": 2, "x": FRAME_W * 2, "y": 0, "w": FRAME_W, "h": FRAME_H},
					{"frame": 3, "x": FRAME_W * 3, "y": 0, "w": FRAME_W, "h": FRAME_H}
				]
			},
			"walk": {
				"frameCount": 6,
				"frames": [
					{"frame": 0, "x": 0, "y": FRAME_H, "w": FRAME_W, "h": FRAME_H},
					{"frame": 1, "x": FRAME_W, "y": FRAME_H, "w": FRAME_W, "h": FRAME_H},
					{"frame": 2, "x": FRAME_W * 2, "y": FRAME_H, "w": FRAME_W, "h": FRAME_H},
					{"frame": 3, "x": FRAME_W * 3, "y": FRAME_H, "w": FRAME_W, "h": FRAME_H},
					{"frame": 4, "x": FRAME_W * 4, "y": FRAME_H, "w": FRAME_W, "h": FRAME_H},
					{"frame": 5, "x": FRAME_W * 5, "y": FRAME_H, "w": FRAME_W, "h": FRAME_H}
				]
			},
			"sweep_windup": {
				"frameCount": 1,
				"frames": [{"frame": 0, "x": 0, "y": FRAME_H * 2, "w": FRAME_W, "h": FRAME_H}]
			},
			"sweep_hit": {
				"frameCount": 1,
				"frames": [{"frame": 0, "x": FRAME_W, "y": FRAME_H * 2, "w": FRAME_W, "h": FRAME_H}]
			},
			"slam_hold": {
				"frameCount": 1,
				"frames": [{"frame": 0, "x": FRAME_W * 2, "y": FRAME_H * 2, "w": FRAME_W, "h": FRAME_H}]
			},
			"slam_impact": {
				"frameCount": 1,
				"frames": [{"frame": 0, "x": FRAME_W * 3, "y": FRAME_H * 2, "w": FRAME_W, "h": FRAME_H}]
			},
			"charge_windup": {
				"frameCount": 1,
				"frames": [{"frame": 0, "x": 0, "y": FRAME_H * 3, "w": FRAME_W, "h": FRAME_H}]
			},
			"charge_dash": {
				"frameCount": 1,
				"frames": [{"frame": 0, "x": FRAME_W, "y": FRAME_H * 3, "w": FRAME_W, "h": FRAME_H}]
			},
			"stagger": {
				"frameCount": 1,
				"frames": [{"frame": 0, "x": FRAME_W * 2, "y": FRAME_H * 3, "w": FRAME_W, "h": FRAME_H}]
			},
			"phase2_roar": {
				"frameCount": 1,
				"frames": [{"frame": 0, "x": FRAME_W * 3, "y": FRAME_H * 3, "w": FRAME_W, "h": FRAME_H}]
			},
			"spikes_cast": {
				"frameCount": 1,
				"frames": [{"frame": 0, "x": FRAME_W * 3, "y": FRAME_H * 3, "w": FRAME_W, "h": FRAME_H}]
			}
		}
	}

	var json_path: String = abs_out_dir.path_join("ironroot_warden_spritesheet.json")
	var jf: FileAccess = FileAccess.open(json_path, FileAccess.WRITE)
	jf.store_string(JSON.stringify(meta, "  "))
	jf.close()

	# Generate crisp pixel-art skills sheet (256x64, 4x1 of 64x64 transparent sprites)
	_generate_skills_sheet(abs_out_dir)

	print("PACKED_IRONROOT_2X_OK: 1536x896 (256x224 per frame) + skills 256x64 (64x64)")
	quit(0)


func _extract_cell(sheet_img: Image, col: int, row: int, cols: int, rows: int) -> Image:
	var sw: int = sheet_img.get_width()
	var sh: int = sheet_img.get_height()
	var cw: int = sw / cols
	var ch: int = sh / rows
	var rx: int = col * cw
	var ry: int = row * ch
	var rw: int = (sw - rx) if col == cols - 1 else cw
	var rh: int = (sh - ry) if row == rows - 1 else ch
	var cell: Image = sheet_img.get_region(Rect2i(rx, ry, rw, rh))
	cell.convert(Image.FORMAT_RGBA8)
	_clean_cell_background(cell)
	var bbox: Rect2i = _get_tight_bbox(cell)
	if bbox.size.x <= 0 or bbox.size.y <= 0:
		return cell
	return cell.get_region(bbox)


func _blit_normalized(atlas: Image, src_crop: Image, col: int, row: int, target_h: float) -> void:
	var ch: float = float(maxi(1, src_crop.get_height()))
	var cw: float = float(maxi(1, src_crop.get_width()))
	var s: float = target_h / ch
	var dw: int = int(roundf(cw * s))
	var dh: int = int(roundf(ch * s))
	if dw > FRAME_W - 8 or dh > FRAME_H - 4:
		var fit_s: float = minf(float(FRAME_W - 8) / cw, float(FRAME_H - 4) / ch)
		dw = int(roundf(cw * fit_s))
		dh = int(roundf(ch * fit_s))
	var resized: Image = src_crop.duplicate()
	resized.resize(maxi(1, dw), maxi(1, dh), Image.INTERPOLATE_NEAREST)
	var dest_x: int = col * FRAME_W + ANCHOR_X - (dw / 2)
	var dest_y: int = row * FRAME_H + ANCHOR_Y - dh
	atlas.blit_rect(resized, Rect2i(0, 0, dw, dh), Vector2i(dest_x, dest_y))


func _generate_skills_sheet(abs_out_dir: String) -> void:
	var img: Image = Image.create(256, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var col_outline: Color = Color.from_string("#141020", Color.BLACK)
	var col_bark_d: Color = Color.from_string("#442817", Color.BROWN)
	var col_bark_m: Color = Color.from_string("#6B442A", Color.BROWN)
	var col_bark_l: Color = Color.from_string("#8F5E3D", Color.BROWN)
	var col_iron_d: Color = Color.from_string("#5F687A", Color.GRAY)
	var col_iron_l: Color = Color.from_string("#9AA4B8", Color.LIGHT_GRAY)
	var col_amber: Color = Color.from_string("#FFAB00", Color.ORANGE)
	var col_amber_l: Color = Color.from_string("#FFE57F", Color.YELLOW)
	var col_crimson: Color = Color.from_string("#FF3B5C", Color.RED)
	var col_orange: Color = Color.from_string("#FF6D00", Color.ORANGE)

	# Helper to plot pixel cleanly inside a 32x32 logical canvas scaled 2x -> crisp 64x64 pixel art
	var plot2: Callable = func(ox: int, x: int, y: int, c: Color) -> void:
		for dy in range(2):
			for dx in range(2):
				var px: int = ox + x * 2 + dx
				var py: int = y * 2 + dy
				if px >= ox and px < ox + 64 and py >= 0 and py < 64:
					img.set_pixel(px, py, c)

	# Slot 0 (x=0): root_spike_telegraph (cracked earth mound + glowing fissure + emerging thorny tip)
	for y in range(23, 31):
		var hw: int = 4 + (y - 23) * 2
		for x in range(16 - hw, 16 + hw):
			if y == 23 or x == 16 - hw or x == 15 + hw or y == 30:
				plot2.call(0, x, y, col_outline)
			elif abs(x - 16) <= 1 and y >= 24 and y <= 29:
				plot2.call(0, x, y, col_crimson if (y % 2 == 0) else col_amber)
			elif y <= 26:
				plot2.call(0, x, y, col_bark_l)
			else:
				plot2.call(0, x, y, col_bark_d)
	# Emerging tip
	for y in range(18, 25):
		var tw: int = maxi(1, (y - 17) / 2)
		for x in range(16 - tw, 16 + tw):
			if x == 16 - tw or x == 15 + tw or y == 18:
				plot2.call(0, x, y, col_outline)
			elif x == 15:
				plot2.call(0, x, y, col_amber_l if y < 21 else col_crimson)
			else:
				plot2.call(0, x, y, col_bark_m)

	# Slot 1 (x=64): root_spike_active (tall jagged ironwood root spike with iron barbs & amber veins)
	for y in range(2, 31):
		var half_w: int = clampi((y - 2) / 4 + 1, 1, 7)
		var lean: int = int(sin(float(y) * 0.25) * 1.4)
		var cx: int = 16 + lean
		for x in range(cx - half_w, cx + half_w + 1):
			if y == 2 or y == 30 or x == cx - half_w or x == cx + half_w:
				plot2.call(64, x, y, col_outline)
			elif x == cx and y >= 5 and y <= 25 and (y % 3 != 0):
				plot2.call(64, x, y, col_amber_l if y < 12 else col_amber)
			elif x < cx:
				plot2.call(64, x, y, col_bark_l)
			else:
				plot2.call(64, x, y, col_bark_d if y > 22 else col_bark_m)
	# Side iron thorns on root_spike_active
	for barb in [[11, 13, -1], [20, 10, 1], [10, 20, -1], [21, 18, 1]]:
		var bx: int = int(barb[0])
		var by: int = int(barb[1])
		var dir: int = int(barb[2])
		plot2.call(64, bx, by, col_iron_l)
		plot2.call(64, bx + dir, by - 1, col_iron_d)
		plot2.call(64, bx + dir * 2, by - 1, col_outline)
		plot2.call(64, bx + dir, by, col_outline)
	# Base earth mound
	for x in range(7, 25):
		plot2.call(64, x, 29, col_bark_d)
		plot2.call(64, x, 30, col_outline)

	# Slot 2 (x=128): shockwave (surging amber-crimson ground wave crest facing RIGHT)
	for x in range(3, 29):
		var t: float = float(x - 3) / 25.0
		var top_y: int = 28 - int(pow(t, 1.4) * 18.0) - int(sin(t * PI) * 4.0)
		for y in range(top_y, 31):
			if y == top_y or y == 30 or x == 3 or x == 28:
				plot2.call(128, x, y, col_outline)
			elif y <= top_y + 2 or x >= 24:
				plot2.call(128, x, y, col_amber_l if x >= 22 else col_amber)
			elif y <= top_y + 6:
				plot2.call(128, x, y, col_crimson if ((x + y) % 3 == 0) else col_orange)
			else:
				plot2.call(128, x, y, col_bark_m if (x % 2 == 0) else col_bark_d)

	# Slot 3 (x=192): spore_orb (glowing crimson-amber floating spore core)
	var ocx: float = 16.0
	var ocy: float = 16.0
	for y in range(6, 27):
		for x in range(6, 27):
			var dist: float = sqrt(pow(float(x) - ocx, 2.0) + pow(float(y) - ocy, 2.0))
			if dist > 8.6:
				continue
			if dist >= 7.2:
				plot2.call(192, x, y, col_outline)
			elif dist >= 5.2:
				plot2.call(192, x, y, col_crimson if ((x + y) % 2 == 0) else col_orange)
			elif dist >= 2.6:
				plot2.call(192, x, y, col_amber)
			else:
				plot2.call(192, x, y, col_amber_l)
	# Floating ember specks around orb
	for pt in [[8, 8], [24, 9], [9, 23], [23, 24]]:
		plot2.call(192, int(pt[0]), int(pt[1]), col_amber)

	img.save_png(abs_out_dir.path_join("ironroot_skills_spritesheet.png"))
	var sk_meta: Dictionary = {
		"boss": "boss_ironroot_warden",
		"cellSize": {"w": 64, "h": 64},
		"skills": {
			"root_spike_telegraph": {"x": 0, "y": 0, "w": 64, "h": 64},
			"root_spike_active": {"x": 64, "y": 0, "w": 64, "h": 64},
			"shockwave": {"x": 128, "y": 0, "w": 64, "h": 64},
			"spore_orb": {"x": 192, "y": 0, "w": 64, "h": 64}
		}
	}
	var sf: FileAccess = FileAccess.open(abs_out_dir.path_join("ironroot_skills_spritesheet.json"), FileAccess.WRITE)
	sf.store_string(JSON.stringify(sk_meta, "  "))
	sf.close()


func _is_bg_color(c: Color, bg: Color) -> bool:
	var near_bg: bool = absf(c.r - bg.r) < 0.28 and absf(c.g - bg.g) < 0.28 and absf(c.b - bg.b) < 0.28
	var is_magenta: bool = c.r > 0.58 and c.b > 0.58 and c.g < 0.50 and (c.r - c.g) > 0.18 and (c.b - c.g) > 0.18
	return near_bg or is_magenta


func _is_magenta_fringe(c: Color) -> bool:
	var pale_pink: bool = c.r > 0.62 and c.b > 0.62 and c.g < 0.55 and (c.r - c.g) > 0.16 and (c.b - c.g) > 0.16
	var dark_purple_fringe: bool = c.r > 0.42 and c.b > 0.42 and c.g < 0.28 and (c.r - c.g) > 0.20 and (c.b - c.g) > 0.20
	return pale_pink or dark_purple_fringe


func _clean_cell_background(img: Image) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var bg: Color = img.get_pixel(0, 0)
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
		if not _is_bg_color(c, bg):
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

	for y in range(h):
		for x in range(w):
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.0 and _is_bg_color(c, bg):
				img.set_pixel(x, y, Color(0, 0, 0, 0))

	for _pass in range(2):
		var to_clear: Array[Vector2i] = []
		for y in range(h):
			for x in range(w):
				var c: Color = img.get_pixel(x, y)
				if c.a <= 0.0:
					continue
				if not _is_magenta_fringe(c):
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

	var specks: Array[Vector2i] = []
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a <= 0.0:
				continue
			var n_cnt: int = 0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if dx == 0 and dy == 0:
						continue
					var nx: int = x + dx
					var ny: int = y + dy
					if nx >= 0 and nx < w and ny >= 0 and ny < h and img.get_pixel(nx, ny).a > 0.0:
						n_cnt += 1
			if n_cnt <= 1:
				specks.append(Vector2i(x, y))
	for pt in specks:
		img.set_pixel(pt.x, pt.y, Color(0, 0, 0, 0))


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
