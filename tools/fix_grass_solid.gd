extends SceneTree

const GRASS_PNG_RES: String = "res://assets/tiles/grass_variations.png"
const GRASS_JSON_RES: String = "res://assets/tiles/grass_variations.json"
const BACKUP_PATH: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/scratch/grass_variations_backup.png"
const PREVIEW_PATH: String = "C:/Users/ikaro/.gemini/antigravity/brain/41123570-54ac-4897-b471-3effd5b34932/scratch/grass_solid_preview.png"
const OUTLINE_COL: Color = Color("#141020")


func _init() -> void:
	var png_path: String = ProjectSettings.globalize_path(GRASS_PNG_RES)
	var img: Image = Image.load_from_file(BACKUP_PATH)
	if img == null:
		img = Image.load_from_file(png_path)
	if img == null:
		push_error("Failed to load grass_variations.png")
		quit(1)
		return
	img.convert(Image.FORMAT_RGBA8)

	var w: int = img.get_width()
	var h: int = img.get_height()
	if w != 64 or h != 16:
		push_error("Unexpected dimensions: %dx%d (expected 64x16)" % [w, h])
		quit(1)
		return

	# Check there is no transparency below y = 1
	var deep_transparent: int = 0
	for y in range(2, h):
		for x in range(w):
			if img.get_pixel(x, y).a < 1.0:
				deep_transparent += 1
	if deep_transparent > 0:
		push_error("Found %d transparent pixels below y=1" % deep_transparent)
		quit(1)
		return

	var orig: Image = img.duplicate()
	var filled_count: int = 0
	var outline_replaced: int = 0

	# 1. Fill y=1 then y=0 bottom-up from y+1 (same column), replacing stray dark/non-green artifacts
	for x in range(w):
		for y in [1, 0]:
			var c: Color = img.get_pixel(x, y)
			var is_bad_top: bool = (c.a < 1.0) or (c.g < 0.25) or (c.g <= c.r) or (c.g <= c.b)
			if is_bad_top:
				var below: Color = img.get_pixel(x, y + 1)
				below.a = 1.0
				img.set_pixel(x, y, below)
				filled_count += 1

	# 2. Remove any dark outline pixels near #141020 on cell borders
	for y in range(h):
		for x in range(w):
			var lx: int = x % 16
			var on_border: bool = (lx == 0 or lx == 15 or y == 0 or y == 15)
			if not on_border:
				continue
			var c: Color = img.get_pixel(x, y)
			var dist: float = absf(c.r - OUTLINE_COL.r) + absf(c.g - OUTLINE_COL.g) + absf(c.b - OUTLINE_COL.b)
			if dist < 0.15:
				var nx: int = x
				var ny: int = y
				if lx == 0:
					nx = x + 1
				elif lx == 15:
					nx = x - 1
				if y == 0:
					ny = 1
				elif y == 15:
					ny = 14
				var repl: Color = img.get_pixel(nx, ny)
				repl.a = 1.0
				img.set_pixel(x, y, repl)
				outline_replaced += 1

	# 3. Guarantee alpha = 1.0 on all 1024 pixels
	var forced_alpha: int = 0
	var min_alpha: float = 1.0
	for y in range(h):
		for x in range(w):
			var c: Color = img.get_pixel(x, y)
			if c.a < 1.0:
				c.a = 1.0
				img.set_pixel(x, y, c)
				forced_alpha += 1
			if c.a < min_alpha:
				min_alpha = c.a

	var err: Error = img.save_png(png_path)
	if err != OK:
		push_error("Failed to save grass_variations.png: %d" % err)
		quit(1)
		return

	# 4. Update grass_variations.json
	var json_path: String = ProjectSettings.globalize_path(GRASS_JSON_RES)
	var jf_in: FileAccess = FileAccess.open(json_path, FileAccess.READ)
	var meta: Dictionary = {}
	if jf_in != null:
		var parsed: Variant = JSON.parse_string(jf_in.get_as_text())
		jf_in.close()
		if typeof(parsed) == TYPE_DICTIONARY:
			meta = parsed
	meta["id"] = "grass_variations"
	meta["solid"] = true
	meta["topTransparent"] = false
	meta["tileSize"] = {"w": 16, "h": 16}
	meta["variationCount"] = 4
	if not meta.has("variations"):
		var vars: Array[Dictionary] = []
		for i in range(4):
			vars.append({"index": i, "x": i * 16, "y": 0, "w": 16, "h": 16})
		meta["variations"] = vars
	var jf_out: FileAccess = FileAccess.open(json_path, FileAccess.WRITE)
	jf_out.store_string(JSON.stringify(meta, "  "))
	jf_out.close()

	# 5. Build preview (64x32 -> 512x256 at 8x Nearest): top row = new solid grass, bottom row = original backup
	var pv: Image = Image.create(64, 32, false, Image.FORMAT_RGBA8)
	pv.fill(Color("#4E8FE0"))
	pv.blend_rect(img, Rect2i(0, 0, 64, 16), Vector2i(0, 0))
	pv.blend_rect(orig, Rect2i(0, 0, 64, 16), Vector2i(0, 16))
	pv.resize(512, 256, Image.INTERPOLATE_NEAREST)
	pv.save_png(PREVIEW_PATH)

	print("GRASS_SOLID_OK filled=%d outline_replaced=%d forced_alpha=%d ALL_OPAQUE=%s preview=%s" % [
		filled_count, outline_replaced, forced_alpha, str(min_alpha >= 1.0), PREVIEW_PATH
	])
	quit(0)
