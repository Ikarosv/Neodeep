extends SceneTree

const CHAR_DIR_RES: String = "res://assets/characters/viajante/"
const GRASS_RES: String = "res://assets/tiles/grass_variations.png"
const SCRATCH_DIR: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/scratch/"

const VIAJANTE_FILES: Array[String] = [
	"viajante_spritesheet.png",
	"viajante_sword_spritesheet.png",
	"viajante_bow_spritesheet.png",
	"viajante_dagger_spritesheet.png",
	"viajante_cast_spritesheet.png",
	"viajante_lyre_spritesheet.png",
	"viajante_throw_spritesheet.png",
	"viajante_climb_spritesheet.png",
	"viajante_parry_spritesheet.png"
]

const OUTLINE_COLOR: Color = Color("#141020")


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(SCRATCH_DIR)

	var before_samples: Array[Image] = []
	var after_samples: Array[Image] = []

	for fname in VIAJANTE_FILES:
		var abs_path: String = ProjectSettings.globalize_path(CHAR_DIR_RES + fname)
		var orig: Image = Image.load_from_file(abs_path)
		if orig == null:
			push_warning("Missing: " + fname)
			continue
		orig.convert(Image.FORMAT_RGBA8)

		var fixed: Image = orig.duplicate()
		var stats: Dictionary = _polish_outline(fixed)
		fixed.save_png(abs_path)

		if fname == "viajante_spritesheet.png":
			before_samples.append(orig.get_region(Rect2i(0, 0, 80, 64)))
			after_samples.append(fixed.get_region(Rect2i(0, 0, 80, 64)))
		elif fname == "viajante_parry_spritesheet.png":
			before_samples.append(orig.get_region(Rect2i(0, 0, 80, 64)))
			after_samples.append(fixed.get_region(Rect2i(0, 0, 80, 64)))
		elif fname == "viajante_bow_spritesheet.png":
			before_samples.append(orig.get_region(Rect2i(160, 192, 80, 64)))
			after_samples.append(fixed.get_region(Rect2i(160, 192, 80, 64)))

		print("POLISHED %s thinned=%d unified=%d halo_cleared=%d" % [fname, int(stats["thinned"]), int(stats["unified"]), int(stats["halo"])])

	_save_viajante_preview(before_samples, after_samples)
	_polish_grass()
	print("ART_POLISH_PASS_DONE")
	quit(0)


func _luma(c: Color) -> float:
	return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b


func _is_trans(c: Color) -> bool:
	return c.a < 0.5


func _is_dark_outline(c: Color) -> bool:
	return c.a >= 0.5 and _luma(c) < 0.22


func _is_eye_white(c: Color) -> bool:
	return c.a >= 0.5 and c.r > 0.85 and c.g > 0.85 and c.b > 0.85


func _touches_trans_4(img: Image, x: int, y: int) -> bool:
	var w: int = img.get_width()
	var h: int = img.get_height()
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nx: int = x + d.x
		var ny: int = y + d.y
		if nx < 0 or nx >= w or ny < 0 or ny >= h or _is_trans(img.get_pixel(nx, ny)):
			return true
	return false


func _near_eye_white_8(img: Image, x: int, y: int) -> bool:
	var w: int = img.get_width()
	var h: int = img.get_height()
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var nx: int = x + dx
			var ny: int = y + dy
			if nx >= 0 and nx < w and ny >= 0 and ny < h:
				if _is_eye_white(img.get_pixel(nx, ny)):
					return true
	return false


func _polish_outline(img: Image) -> Dictionary:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var orig: Image = img.duplicate()

	var halo_cleared: int = 0
	for y in range(h):
		for x in range(w):
			var c: Color = orig.get_pixel(x, y)
			if c.a > 0.0 and c.a < 0.5:
				orig.set_pixel(x, y, Color(0, 0, 0, 0))
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				halo_cleared += 1

	# Pass 1: thin redundant 2px-thick inner outline pixels
	var thinned: int = 0
	for y in range(h):
		for x in range(w):
			var c: Color = orig.get_pixel(x, y)
			if not _is_dark_outline(c):
				continue
			if _near_eye_white_8(orig, x, y):
				continue
			if _touches_trans_4(orig, x, y):
				continue
			var has_ext_outline: bool = false
			var body_r: float = 0.0
			var body_g: float = 0.0
			var body_b: float = 0.0
			var body_cnt: int = 0
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx < 0 or nx >= w or ny < 0 or ny >= h:
					continue
				var nc: Color = orig.get_pixel(nx, ny)
				if _is_dark_outline(nc):
					if _touches_trans_4(orig, nx, ny):
						has_ext_outline = true
				elif not _is_trans(nc):
					body_r += nc.r
					body_g += nc.g
					body_b += nc.b
					body_cnt += 1
			if has_ext_outline and body_cnt > 0:
				var avg: Color = Color(body_r / float(body_cnt), body_g / float(body_cnt), body_b / float(body_cnt), 1.0)
				img.set_pixel(x, y, Color(avg.r * 0.82, avg.g * 0.78, avg.b * 0.78, 1.0))
				thinned += 1

	# Pass 2: unify exterior outline pixels to #141020
	var unified: int = 0
	var mid: Image = img.duplicate()
	for y in range(h):
		for x in range(w):
			var c: Color = mid.get_pixel(x, y)
			if not _is_dark_outline(c):
				continue
			if _near_eye_white_8(mid, x, y):
				continue
			if _touches_trans_4(mid, x, y):
				if c.r != OUTLINE_COLOR.r or c.g != OUTLINE_COLOR.g or c.b != OUTLINE_COLOR.b:
					img.set_pixel(x, y, Color(OUTLINE_COLOR.r, OUTLINE_COLOR.g, OUTLINE_COLOR.b, 1.0))
					unified += 1

	return {"thinned": thinned, "unified": unified, "halo": halo_cleared}


func _polish_grass() -> void:
	var abs_path: String = ProjectSettings.globalize_path(GRASS_RES)
	var orig: Image = Image.load_from_file(abs_path)
	if orig == null:
		push_warning("Missing grass_variations.png")
		return
	orig.convert(Image.FORMAT_RGBA8)
	var fixed: Image = orig.duplicate()
	var w: int = orig.get_width()
	var h: int = orig.get_height()
	var cleaned: int = 0
	var grass_shadow: Color = Color("#2F6E32")
	var grass_base: Color = Color("#4FA448")
	for y in range(mini(5, h)):
		for x in range(w):
			var c: Color = orig.get_pixel(x, y)
			if c.a < 0.5:
				continue
			if not _touches_trans_4(orig, x, y):
				continue
			if c.g > c.r and _luma(c) < 0.24:
				fixed.set_pixel(x, y, grass_shadow if _luma(c) < 0.17 else grass_base)
				cleaned += 1
	fixed.save_png(abs_path)
	print("POLISHED grass_variations.png cleaned_tips=%d" % cleaned)

	var pv: Image = Image.create(w, h * 2 + 4, false, Image.FORMAT_RGBA8)
	pv.fill(Color("#69B4FF"))
	pv.blend_rect(orig, Rect2i(0, 0, w, h), Vector2i(0, 0))
	pv.blend_rect(fixed, Rect2i(0, 0, w, h), Vector2i(0, h + 4))
	pv.resize(w * 6, (h * 2 + 4) * 6, Image.INTERPOLATE_NEAREST)
	pv.save_png(SCRATCH_DIR + "grass_before_after.png")


func _save_viajante_preview(before_s: Array[Image], after_s: Array[Image]) -> void:
	var n: int = before_s.size()
	if n == 0:
		return
	var bw: int = n * 80
	var bh: int = 128
	var pv: Image = Image.create(bw, bh, false, Image.FORMAT_RGBA8)
	pv.fill(Color("#69B4FF"))
	for i in range(n):
		pv.blend_rect(before_s[i], Rect2i(0, 0, 80, 64), Vector2i(i * 80, 0))
		pv.blend_rect(after_s[i], Rect2i(0, 0, 80, 64), Vector2i(i * 80, 64))
	pv.resize(bw * 5, bh * 5, Image.INTERPOLATE_NEAREST)
	pv.save_png(SCRATCH_DIR + "viajante_outline_before_after.png")
