extends SceneTree

const BASE_SWORD_RES: String = "res://assets/characters/viajante/viajante_sword_spritesheet.png"
const OUT_TILES_RES: String = "res://assets/tiles/"
const OUT_VFX_RES: String = "res://assets/vfx/"
const OUT_CHARS_RES: String = "res://assets/characters/viajante/"
const PREVIEW_PATH: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/scratch/wave1_parry_preview.png"

const P_DIRT: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797645212694_a1a3ea6a.jpg"
const P_STONE: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797645213159_97008dc0.jpg"
const P_GRASS: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797645213263_a876f790.jpg"
const P_CRACK: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797645213293_38d15641.png"
const P_CROWNS: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797645213353_d160d672.png"
const P_PARRY_SPARK: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797645213351_a89c70af.png"
const P_TRUNKS: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797645213387_ebf605c3.png"
const P_PARRY_RIG: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797645213435_0b468e71.png"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_TILES_RES))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_VFX_RES))
	DirAccess.make_dir_recursive_absolute(PREVIEW_PATH.get_base_dir())

	var dirt: Image = _pack_solid_strip("dirt_variations", P_DIRT)
	var stone: Image = _pack_solid_strip("stone_variations", P_STONE)
	var grass: Image = _pack_grass_strip("grass_variations", P_GRASS)
	var crack: Image = _pack_crack_overlay("block_crack_overlay", P_CRACK)
	var crowns: Image = _pack_tree_crowns("tree_oak_crowns", P_CROWNS)
	var pspark: Image = _pack_parry_spark("parry_spark", P_PARRY_SPARK)
	var trunks: Image = _pack_tree_trunks("tree_oak_trunks", P_TRUNKS)
	var prig: Image = _pack_parry_rig("parry", P_PARRY_RIG)

	if dirt == null or stone == null or grass == null or crack == null or crowns == null or pspark == null or trunks == null or prig == null:
		push_error("One or more assets failed to pack")
		quit(1)
		return

	_save_preview(dirt, stone, grass, crack, trunks, crowns, pspark, prig)
	print("WAVE1_AND_PARRY_PACKED_OK")
	quit(0)


func _pack_solid_strip(out_name: String, src_path: String) -> Image:
	var img: Image = Image.load_from_file(src_path)
	if img == null:
		push_error("Failed to load " + src_path)
		return null
	img.convert(Image.FORMAT_RGBA8)
	var bg: Color = img.get_pixel(0, 0)
	var box: Rect2i = _detect_non_bg_bbox(img, bg, 0.08)
	# Trim 2px inward to eliminate JPEG edge bleed
	var x0: int = clampi(box.position.x + 2, 0, img.get_width() - 1)
	var y0: int = clampi(box.position.y + 2, 0, img.get_height() - 1)
	var x1: int = clampi(box.position.x + box.size.x - 3, x0, img.get_width() - 1)
	var y1: int = clampi(box.position.y + box.size.y - 3, y0, img.get_height() - 1)
	var band_w: int = x1 - x0 + 1
	var band_h: int = y1 - y0 + 1

	var atlas: Image = Image.create(64, 16, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	var qw: int = band_w / 4
	var vars_meta: Array[Dictionary] = []
	for i in range(4):
		var sx: int = x0 + i * qw + 1
		var sw: int = qw - 2
		if sx + sw > x1 + 1:
			sw = x1 + 1 - sx
		var slice: Image = img.get_region(Rect2i(sx, y0, sw, band_h))
		slice.resize(16, 16, Image.INTERPOLATE_NEAREST)
		atlas.blit_rect(slice, Rect2i(0, 0, 16, 16), Vector2i(i * 16, 0))
		vars_meta.append({"index": i, "x": i * 16, "y": 0, "w": 16, "h": 16})

	atlas.save_png(ProjectSettings.globalize_path(OUT_TILES_RES + out_name + ".png"))
	_write_json(OUT_TILES_RES + out_name + ".json", {
		"id": out_name,
		"tileSize": {"w": 16, "h": 16},
		"variationCount": 4,
		"solid": true,
		"variations": vars_meta
	})
	print("PACKED %s box=%s -> 64x16" % [out_name, str(box)])
	return atlas


func _pack_grass_strip(out_name: String, src_path: String) -> Image:
	var img: Image = Image.load_from_file(src_path)
	if img == null:
		push_error("Failed to load " + src_path)
		return null
	img.convert(Image.FORMAT_RGBA8)
	var bg: Color = img.get_pixel(0, 0)
	var box: Rect2i = _detect_non_bg_bbox(img, bg, 0.08)
	var y0: int = box.position.y
	var y1: int = clampi(box.position.y + box.size.y - 3, y0, img.get_height() - 1)
	var strip: Image = img.get_region(Rect2i(0, y0, img.get_width(), y1 - y0 + 1))

	# Clear top sky pixels above the irregular grass blades using top-edge flood-fill
	_flood_clear_bg_top(strip, bg, 0.09)

	var atlas: Image = Image.create(64, 16, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	var qw: int = strip.get_width() / 4
	var vars_meta: Array[Dictionary] = []
	for i in range(4):
		var sx: int = i * qw
		var slice: Image = strip.get_region(Rect2i(sx, 0, qw, strip.get_height()))
		slice.resize(16, 16, Image.INTERPOLATE_NEAREST)
		atlas.blit_rect(slice, Rect2i(0, 0, 16, 16), Vector2i(i * 16, 0))
		vars_meta.append({"index": i, "x": i * 16, "y": 0, "w": 16, "h": 16})

	atlas.save_png(ProjectSettings.globalize_path(OUT_TILES_RES + out_name + ".png"))
	_write_json(OUT_TILES_RES + out_name + ".json", {
		"id": out_name,
		"tileSize": {"w": 16, "h": 16},
		"variationCount": 4,
		"solid": false,
		"topTransparent": true,
		"variations": vars_meta
	})
	print("PACKED %s y=[%d..%d] -> 64x16" % [out_name, y0, y1])
	return atlas


func _pack_crack_overlay(out_name: String, src_path: String) -> Image:
	var img: Image = Image.load_from_file(src_path)
	if img == null:
		return null
	img.convert(Image.FORMAT_RGBA8)
	var segs: Array[Vector2i] = _segment_columns(img, 40)
	if segs.size() != 4:
		segs = _quarter_segments(img.get_width())
	var f3_slice: Image = img.get_region(Rect2i(segs[3].x, 0, segs[3].y - segs[3].x + 1, img.get_height()))
	var f3_box: Rect2i = _get_tight_bbox(f3_slice)
	var scale: float = 16.0 / float(maxi(f3_box.size.x, f3_box.size.y))
	var ref_top_y: int = f3_box.position.y

	var atlas: Image = Image.create(64, 16, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	var names: Array[String] = ["iniciando", "iniciando_medio", "meio", "quase_quebrando"]
	var frames_meta: Array[Dictionary] = []
	for i in range(4):
		var slice: Image = img.get_region(Rect2i(segs[i].x, 0, segs[i].y - segs[i].x + 1, img.get_height()))
		var bb: Rect2i = _get_tight_bbox(slice)
		var crop: Image = slice.get_region(bb)
		var dw: int = clampi(int(roundf(float(crop.get_width()) * scale)), 1, 16)
		var dh: int = clampi(int(roundf(float(crop.get_height()) * scale)), 1, 16)
		crop.resize(dw, dh, Image.INTERPOLATE_NEAREST)
		# Keep crack origin anchored top-left consistently so fractures expand from stage 0 to 3
		var dy: int = clampi(int(roundf(float(bb.position.y - ref_top_y) * scale)), 0, 16 - dh)
		atlas.blit_rect(crop, Rect2i(0, 0, dw, dh), Vector2i(i * 16, dy))
		frames_meta.append({"frame": i, "stage": names[i], "x": i * 16, "y": 0, "w": 16, "h": 16})

	atlas.save_png(ProjectSettings.globalize_path(OUT_VFX_RES + out_name + "_spritesheet.png"))
	_write_json(OUT_VFX_RES + out_name + "_spritesheet.json", {
		"id": out_name,
		"frameSize": {"w": 16, "h": 16},
		"frameCount": 4,
		"frames": frames_meta
	})
	print("PACKED %s scale=%.4f -> 64x16" % [out_name, scale])
	return atlas


func _pack_tree_crowns(out_name: String, src_path: String) -> Image:
	var img: Image = Image.load_from_file(src_path)
	if img == null:
		return null
	img.convert(Image.FORMAT_RGBA8)
	var segs: Array[Vector2i] = _segment_columns(img, 40)
	if segs.size() != 4:
		segs = _quarter_segments(img.get_width())
	var crops: Array[Image] = _crop_segments(img, segs)
	var scale: float = 52.0 / maxf(1.0, float(crops[0].get_height()))
	var atlas: Image = Image.create(256, 64, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	var names: Array[String] = ["lush", "messy", "bare", "sapling"]
	var vars_meta: Array[Dictionary] = []
	for i in range(4):
		var c: Image = crops[i]
		var dw: int = maxi(1, int(roundf(float(c.get_width()) * scale)))
		var dh: int = maxi(1, int(roundf(float(c.get_height()) * scale)))
		if dw > 62 or dh > 62:
			var fs: float = minf(62.0 / float(c.get_width()), 62.0 / float(c.get_height()))
			dw = maxi(1, int(roundf(float(c.get_width()) * fs)))
			dh = maxi(1, int(roundf(float(c.get_height()) * fs)))
		c.resize(dw, dh, Image.INTERPOLATE_NEAREST)
		var dx: int = (64 - dw) / 2
		var dy: int = 62 - dh
		atlas.blit_rect(c, Rect2i(0, 0, dw, dh), Vector2i(i * 64 + dx, dy))
		vars_meta.append({"index": i, "variant": names[i], "x": i * 64, "y": 0, "w": 64, "h": 64, "anchor": {"x": 32, "y": 62}})

	atlas.save_png(ProjectSettings.globalize_path(OUT_TILES_RES + out_name + "_spritesheet.png"))
	_write_json(OUT_TILES_RES + out_name + "_spritesheet.json", {
		"id": out_name,
		"cellSize": {"w": 64, "h": 64},
		"anchor": {"x": 32, "y": 62},
		"variationCount": 4,
		"variants": vars_meta
	})
	print("PACKED %s scale=%.4f -> 256x64" % [out_name, scale])
	return atlas


func _pack_tree_trunks(out_name: String, src_path: String) -> Image:
	var img: Image = Image.load_from_file(src_path)
	if img == null:
		return null
	img.convert(Image.FORMAT_RGBA8)
	var segs: Array[Vector2i] = _segment_columns(img, 40)
	if segs.size() != 3:
		var t: int = img.get_width() / 3
		segs = [Vector2i(0, t - 1), Vector2i(t, t * 2 - 1), Vector2i(t * 2, img.get_width() - 1)]
	var crops: Array[Image] = _crop_segments(img, segs)
	var scale: float = 16.0 / maxf(1.0, float(crops[1].get_width()))
	var atlas: Image = Image.create(96, 32, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	var names: Array[String] = ["base", "trunk", "branch"]
	var parts_meta: Array[Dictionary] = []
	for i in range(3):
		var c: Image = crops[i]
		var dw: int = maxi(1, int(roundf(float(c.get_width()) * scale)))
		var dh: int = maxi(1, int(roundf(float(c.get_height()) * scale)))
		if dw > 32 or dh > 32:
			var fs: float = minf(32.0 / float(c.get_width()), 32.0 / float(c.get_height()))
			dw = maxi(1, int(roundf(float(c.get_width()) * fs)))
			dh = maxi(1, int(roundf(float(c.get_height()) * fs)))
		c.resize(dw, dh, Image.INTERPOLATE_NEAREST)
		# Keep branch trunk aligned centered at x=16 (left half offset)
		var dx: int = (32 - dw) / 2 if i != 2 else 8
		var dy: int = 32 - dh
		atlas.blit_rect(c, Rect2i(0, 0, dw, dh), Vector2i(i * 32 + dx, dy))
		parts_meta.append({"index": i, "part": names[i], "x": i * 32, "y": 0, "w": 32, "h": 32})

	atlas.save_png(ProjectSettings.globalize_path(OUT_TILES_RES + out_name + "_spritesheet.png"))
	_write_json(OUT_TILES_RES + out_name + "_spritesheet.json", {
		"id": out_name,
		"cellSize": {"w": 32, "h": 32},
		"trunkWidthPx": 16,
		"parts": parts_meta
	})
	print("PACKED %s scale=%.4f -> 96x32" % [out_name, scale])
	return atlas


func _pack_parry_spark(out_name: String, src_path: String) -> Image:
	var img: Image = Image.load_from_file(src_path)
	if img == null:
		return null
	img.convert(Image.FORMAT_RGBA8)
	var segs: Array[Vector2i] = _segment_columns(img, 60)
	if segs.size() != 4:
		segs = _quarter_segments(img.get_width())
	var crops: Array[Image] = _crop_segments(img, segs)
	var scale: float = 28.0 / maxf(1.0, float(maxi(crops[1].get_width(), crops[1].get_height())))
	var atlas: Image = Image.create(128, 32, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	var frames_meta: Array[Dictionary] = []
	for i in range(4):
		var c: Image = crops[i]
		var dw: int = maxi(1, int(roundf(float(c.get_width()) * scale)))
		var dh: int = maxi(1, int(roundf(float(c.get_height()) * scale)))
		if dw > 30 or dh > 30:
			var fs: float = minf(30.0 / float(c.get_width()), 30.0 / float(c.get_height()))
			dw = maxi(1, int(roundf(float(c.get_width()) * fs)))
			dh = maxi(1, int(roundf(float(c.get_height()) * fs)))
		c.resize(dw, dh, Image.INTERPOLATE_NEAREST)
		atlas.blit_rect(c, Rect2i(0, 0, dw, dh), Vector2i(i * 32 + (32 - dw) / 2, (32 - dh) / 2))
		frames_meta.append({"frame": i, "x": i * 32, "y": 0, "w": 32, "h": 32})

	atlas.save_png(ProjectSettings.globalize_path(OUT_VFX_RES + out_name + "_spritesheet.png"))
	_write_json(OUT_VFX_RES + out_name + "_spritesheet.json", {
		"id": out_name,
		"frameSize": {"w": 32, "h": 32},
		"frameCount": 4,
		"frames": frames_meta
	})
	print("PACKED %s scale=%.4f -> 128x32" % [out_name, scale])
	return atlas


func _pack_parry_rig(out_name: String, src_path: String) -> Image:
	var base_sword: Image = Image.load_from_file(ProjectSettings.globalize_path(BASE_SWORD_RES))
	if base_sword == null:
		return null
	base_sword.convert(Image.FORMAT_RGBA8)
	var idle_bb: Rect2i = _get_tight_bbox(base_sword.get_region(Rect2i(0, 0, 80, 64)))
	var target_h: int = idle_bb.size.y
	var foot_y: int = idle_bb.position.y + idle_bb.size.y - 1

	var src: Image = Image.load_from_file(src_path)
	if src == null:
		return null
	src.convert(Image.FORMAT_RGBA8)
	var segs: Array[Vector2i] = _segment_columns(src, 20)
	if segs.size() != 4:
		segs = _quarter_segments(src.get_width())
	var crops: Array[Image] = _crop_segments(src, segs)
	var scale: float = float(target_h) / maxf(1.0, float(crops[3].get_height()))
	var hands: Array[Dictionary] = [
		{"x": 10.0, "y": -26.0, "pose": "carry", "rot_deg": 0.0},
		{"x": 11.0, "y": -29.0, "pose": "carry", "rot_deg": 0.0},
		{"x": 16.0, "y": -28.0, "pose": "horiz", "rot_deg": 0.0},
		{"x": 9.0, "y": -22.0, "pose": "carry", "rot_deg": 0.0}
	]
	var atlas: Image = Image.create(320, 64, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	var frames_meta: Array[Dictionary] = []
	for i in range(4):
		var c: Image = crops[i]
		var dw: int = maxi(1, int(roundf(float(c.get_width()) * scale)))
		var dh: int = maxi(1, int(roundf(float(c.get_height()) * scale)))
		if dw > 78 or dh > 62:
			var fs: float = minf(78.0 / float(c.get_width()), 62.0 / float(c.get_height()))
			dw = maxi(1, int(roundf(float(c.get_width()) * fs)))
			dh = maxi(1, int(roundf(float(c.get_height()) * fs)))
		c.resize(dw, dh, Image.INTERPOLATE_NEAREST)
		atlas.blit_rect(c, Rect2i(0, 0, dw, dh), Vector2i(i * 80 + 40 - (dw / 2), foot_y + 1 - dh))
		frames_meta.append({"frame": i, "x": i * 80, "y": 0, "w": 80, "h": 64, "hand": hands[i]})

	atlas.save_png(ProjectSettings.globalize_path(OUT_CHARS_RES + "viajante_" + out_name + "_spritesheet.png"))
	_write_json(OUT_CHARS_RES + "viajante_" + out_name + "_spritesheet.json", {
		"character": "viajante",
		"draw_equipped_item": true,
		"baseSize": {"w": 80, "h": 64},
		"anchor": {"x": 40, "y": 62},
		"scale": 1.0,
		"facing": "right",
		"animations": {"parry": {"frameCount": 4, "frames": frames_meta}}
	})
	print("PACKED viajante_%s scale=%.4f -> 320x64" % [out_name, scale])
	return atlas


func _color_dist(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)


func _detect_non_bg_bbox(img: Image, bg: Color, thr: float) -> Rect2i:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var min_x: int = w
	var min_y: int = h
	var max_x: int = -1
	var max_y: int = -1
	for y in range(h):
		for x in range(w):
			if _color_dist(img.get_pixel(x, y), bg) > thr:
				if x < min_x: min_x = x
				if x > max_x: max_x = x
				if y < min_y: min_y = y
				if y > max_y: max_y = y
	if max_x < min_x:
		return Rect2i(0, 0, w, h)
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


func _flood_clear_bg_top(img: Image, bg: Color, thr: float) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var visited: PackedByteArray = PackedByteArray()
	visited.resize(w * h)
	visited.fill(0)
	var q: Array[Vector2i] = []
	for x in range(w):
		q.append(Vector2i(x, 0))
	var qi: int = 0
	while qi < q.size():
		var p: Vector2i = q[qi]
		qi += 1
		var idx: int = p.y * w + p.x
		if visited[idx] != 0:
			continue
		visited[idx] = 1
		var c: Color = img.get_pixel(p.x, p.y)
		if _color_dist(c, bg) > thr:
			continue
		img.set_pixel(p.x, p.y, Color(0, 0, 0, 0))
		if p.x > 0: q.append(Vector2i(p.x - 1, p.y))
		if p.x < w - 1: q.append(Vector2i(p.x + 1, p.y))
		if p.y > 0: q.append(Vector2i(p.x, p.y - 1))
		if p.y < h - 1: q.append(Vector2i(p.x, p.y + 1))


func _quarter_segments(w: int) -> Array[Vector2i]:
	var q: int = w / 4
	return [Vector2i(0, q - 1), Vector2i(q, q * 2 - 1), Vector2i(q * 2, q * 3 - 1), Vector2i(q * 3, w - 1)]


func _crop_segments(img: Image, segs: Array[Vector2i]) -> Array[Image]:
	var out: Array[Image] = []
	for seg in segs:
		var slice: Image = img.get_region(Rect2i(seg.x, 0, seg.y - seg.x + 1, img.get_height()))
		var bb: Rect2i = _get_tight_bbox(slice)
		out.append(Image.create(4, 4, false, Image.FORMAT_RGBA8) if bb.size.x <= 0 else slice.get_region(bb))
	return out


func _segment_columns(img: Image, merge_gap: int) -> Array[Vector2i]:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var col: PackedByteArray = PackedByteArray()
	col.resize(w)
	col.fill(0)
	for x in range(w):
		for y in range(h):
			if img.get_pixel(x, y).a > 0.05:
				col[x] = 1
				break
	var runs: Array[Vector2i] = []
	var inside: bool = false
	var sx: int = 0
	for x in range(w):
		if col[x] != 0:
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


func _write_json(res_path: String, data: Dictionary) -> void:
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(res_path), FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "  "))
	f.close()


func _save_preview(dirt: Image, stone: Image, grass: Image, crack: Image, trunks: Image, crowns: Image, pspark: Image, prig: Image) -> void:
	var w: int = 320
	var h: int = 16 + 16 + 16 + 16 + 32 + 64 + 32 + 64
	var bg: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	bg.fill(Color("#1E2030"))
	var yc: int = 0
	for im in [dirt, stone, grass, crack, trunks, crowns, pspark, prig]:
		bg.blend_rect(im, Rect2i(0, 0, im.get_width(), im.get_height()), Vector2i(0, yc))
		yc += im.get_height()
	bg.resize(w * 2, h * 2, Image.INTERPOLATE_NEAREST)
	bg.save_png(PREVIEW_PATH)
