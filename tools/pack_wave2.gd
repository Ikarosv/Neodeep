extends SceneTree

const OUT_BG_RES: String = "res://assets/backgrounds/"
const OUT_TILES_RES: String = "res://assets/tiles/"
const OUT_ENEMIES_RES: String = "res://assets/enemies/"
const PREVIEW_PATH: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/scratch/wave2_preview.png"

const P_BG: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797647546285_dfab210d.jpg"
const P_STATIONS: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797647546563_15636763.png"
const P_SLIME: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/.user_uploaded/media_1797647546582_b82d8110.png"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_BG_RES))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_TILES_RES))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_ENEMIES_RES))
	DirAccess.make_dir_recursive_absolute(PREVIEW_PATH.get_base_dir())

	var bg: Image = _pack_bg()
	var stations: Image = _pack_stations()
	var slime: Image = _pack_slime()
	if bg == null or stations == null or slime == null:
		push_error("Wave 2 pack failed")
		quit(1)
		return

	var pv: Image = Image.create(480, 270 + 64, false, Image.FORMAT_RGBA8)
	pv.fill(Color("#1E2030"))
	pv.blit_rect(bg, Rect2i(0, 0, 480, 270), Vector2i(0, 0))
	var st_up: Image = stations.duplicate()
	st_up.resize(st_up.get_width() * 2, st_up.get_height() * 2, Image.INTERPOLATE_NEAREST)
	pv.blend_rect(st_up, Rect2i(0, 0, st_up.get_width(), st_up.get_height()), Vector2i(0, 270))
	var sl_up: Image = slime.duplicate()
	sl_up.resize(sl_up.get_width() * 2, sl_up.get_height() * 2, Image.INTERPOLATE_NEAREST)
	pv.blend_rect(sl_up, Rect2i(0, 0, sl_up.get_width(), sl_up.get_height()), Vector2i(200, 270))
	pv.save_png(PREVIEW_PATH)

	print("WAVE2_PACKED_OK")
	quit(0)


func _pack_bg() -> Image:
	var img: Image = Image.load_from_file(P_BG)
	if img == null:
		push_error("Failed to load bg")
		return null
	img.convert(Image.FORMAT_RGBA8)
	img.resize(480, 270, Image.INTERPOLATE_NEAREST)
	img.save_png(ProjectSettings.globalize_path(OUT_BG_RES + "bg_surface_parallax.png"))
	print("PACKED bg_surface_parallax -> 480x270")
	return img


func _pack_stations() -> Image:
	var img: Image = Image.load_from_file(P_STATIONS)
	if img == null:
		push_error("Failed to load stations")
		return null
	img.convert(Image.FORMAT_RGBA8)
	var segs: Array[Vector2i] = _segment_columns(img, 40)
	if segs.size() != 3:
		var t: int = img.get_width() / 3
		segs = [Vector2i(0, t - 1), Vector2i(t, t * 2 - 1), Vector2i(t * 2, img.get_width() - 1)]
	var crops: Array[Image] = _crop_segments(img, segs)
	var ref_h: float = float(crops[1].get_height())
	var scale: float = 30.0 / maxf(1.0, ref_h)

	var atlas: Image = Image.create(96, 32, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	var names: Array[String] = ["workbench", "furnace", "wood_chest"]
	var props_meta: Dictionary = {}
	for i in range(3):
		var c: Image = crops[i]
		var dw: int = maxi(1, int(roundf(float(c.get_width()) * scale)))
		var dh: int = maxi(1, int(roundf(float(c.get_height()) * scale)))
		if dw > 30 or dh > 30:
			var fs: float = minf(30.0 / float(c.get_width()), 30.0 / float(c.get_height()))
			dw = maxi(1, int(roundf(float(c.get_width()) * fs)))
			dh = maxi(1, int(roundf(float(c.get_height()) * fs)))
		c.resize(dw, dh, Image.INTERPOLATE_NEAREST)
		var dx: int = i * 32 + (32 - dw) / 2
		var dy: int = 32 - dh
		atlas.blit_rect(c, Rect2i(0, 0, dw, dh), Vector2i(dx, dy))
		props_meta[names[i]] = {"x": i * 32, "y": 0, "w": 32, "h": 32}

	atlas.save_png(ProjectSettings.globalize_path(OUT_TILES_RES + "surface_stations_spritesheet.png"))
	_write_json(OUT_TILES_RES + "surface_stations_spritesheet.json", {
		"id": "surface_stations",
		"cellSize": {"w": 32, "h": 32},
		"anchor": {"x": 16, "y": 32},
		"props": props_meta
	})
	print("PACKED surface_stations scale=%.4f -> 96x32" % scale)
	return atlas


func _pack_slime() -> Image:
	var img: Image = Image.load_from_file(P_SLIME)
	if img == null:
		push_error("Failed to load slime")
		return null
	img.convert(Image.FORMAT_RGBA8)
	var segs: Array[Vector2i] = _segment_columns(img, 50)
	if segs.size() != 4:
		var q: int = img.get_width() / 4
		segs = [Vector2i(0, q - 1), Vector2i(q, q * 2 - 1), Vector2i(q * 2, q * 3 - 1), Vector2i(q * 3, img.get_width() - 1)]
	var crops: Array[Image] = _crop_segments(img, segs)
	var scale: float = 22.0 / maxf(1.0, float(crops[0].get_width()))

	var atlas: Image = Image.create(128, 32, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	var names: Array[String] = ["idle", "squash", "hop", "zap"]
	var anims: Dictionary = {}
	for i in range(4):
		var c: Image = crops[i]
		var dw: int = maxi(1, int(roundf(float(c.get_width()) * scale)))
		var dh: int = maxi(1, int(roundf(float(c.get_height()) * scale)))
		if dw > 30 or dh > 30:
			var fs: float = minf(30.0 / float(c.get_width()), 30.0 / float(c.get_height()))
			dw = maxi(1, int(roundf(float(c.get_width()) * fs)))
			dh = maxi(1, int(roundf(float(c.get_height()) * fs)))
		c.resize(dw, dh, Image.INTERPOLATE_NEAREST)
		var base_y: int = 26 if i == 2 else 30
		var dx: int = i * 32 + (32 - dw) / 2
		var dy: int = maxi(0, base_y - dh)
		atlas.blit_rect(c, Rect2i(0, 0, dw, dh), Vector2i(dx, dy))
		anims[names[i]] = {"frameCount": 1, "frames": [{"frame": 0, "x": i * 32, "y": 0, "w": 32, "h": 32}]}

	atlas.save_png(ProjectSettings.globalize_path(OUT_ENEMIES_RES + "slime_voltaic_spritesheet.png"))
	_write_json(OUT_ENEMIES_RES + "slime_voltaic_spritesheet.json", {
		"enemy": "slime_voltaic",
		"baseSize": {"w": 32, "h": 32},
		"anchor": {"x": 16, "y": 30},
		"scale": 1.0,
		"facing": "right",
		"animations": anims
	})
	print("PACKED slime_voltaic scale=%.4f -> 128x32" % scale)
	return atlas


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
