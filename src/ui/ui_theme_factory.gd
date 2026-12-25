class_name UiThemeFactory
extends RefCounted

## Modular UI theme, StyleBoxFlat factory, and crisp pixel-art procedural icon helper.
## Follows the Neo-Abyssal palette: #0B0E18, #141020, Neo-Cyan #00E5FF, Amber #FFAB00, Violet #B388FF.

const OUTLINE_DARK: Color = Color(0.078, 0.063, 0.125, 1.0) # #141020
const NEO_CYAN: Color = Color(0.0, 0.898, 1.0, 1.0)        # #00E5FF
const AMBER_VOLTAIC: Color = Color(1.0, 0.671, 0.0, 1.0)   # #FFAB00
const VIOLET_ABYSSAL: Color = Color(0.702, 0.533, 1.0, 1.0)# #B388FF
const CRIMSON_ALERT: Color = Color(1.0, 0.231, 0.361, 1.0) # #FF3B5C
const GREEN_ALCHEMIC: Color = Color(0.0, 0.902, 0.463, 1.0)# #00E676


static func get_tier_color(tier: int) -> Color:
	if tier <= 0:
		return Color(0.76, 0.84, 0.94)
	if tier == 1:
		return Color(0.94, 0.61, 0.40)
	if tier == 2:
		return Color(0.83, 0.86, 0.92)
	if tier == 3:
		return Color(0.0, 0.90, 1.0)
	return Color(0.84, 0.50, 1.0)


static func make_style(
	bg: Color,
	border: Color,
	radius: int = 8,
	bw: int = 1,
	pad: int = 10,
	shadow: int = 0
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	if shadow > 0:
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
		sb.shadow_size = shadow
	return sb


static func make_card_style(
	accent: Color,
	alpha: float = 0.90,
	radius: int = 3,
	pad: int = 10
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = make_style(
		Color(0.031, 0.047, 0.090, alpha),
		accent,
		radius,
		2,
		pad,
		4
	)
	sb.border_width_top = 2
	sb.border_color = accent
	return sb


static func make_slot_style(
	bg: Color,
	border: Color,
	bw: int = 1,
	radius: int = 2,
	pad: int = 5
) -> StyleBoxFlat:
	return make_style(bg, border, radius, bw, pad, 0)


static func make_primary_button_styles() -> Dictionary:
	var sb_norm: StyleBoxFlat = make_style(Color(0.055, 0.21, 0.31, 0.96), Color(0.0, 0.88, 1.0, 0.92), 3, 2, 8, 2)
	var sb_hover: StyleBoxFlat = make_style(Color(0.085, 0.30, 0.42, 1.0), Color(0.55, 0.97, 1.0, 1.0), 3, 2, 8, 3)
	var sb_press: StyleBoxFlat = make_style(Color(0.04, 0.14, 0.22, 1.0), Color(1.0, 0.72, 0.18, 0.98), 3, 2, 8, 1)
	return {
		"normal": sb_norm,
		"hover": sb_hover,
		"pressed": sb_press
	}


static func make_bar_styles(fill_col: Color) -> Dictionary:
	var bg_sb: StyleBoxFlat = make_style(Color(0.039, 0.051, 0.086, 0.94), Color(0.19, 0.27, 0.40, 0.85), 4, 1, 0)
	var fill_sb: StyleBoxFlat = StyleBoxFlat.new()
	fill_sb.bg_color = fill_col
	fill_sb.set_corner_radius_all(3)
	fill_sb.border_width_top = 1
	fill_sb.border_color = fill_col.lightened(0.35)
	return {
		"background": bg_sb,
		"fill": fill_sb
	}


static func create_theme() -> Theme:
	var th: Theme = Theme.new()

	# Buttons (crisp pixel-art chamfered sci-fi/fantasy aesthetic)
	var btn_n: StyleBoxFlat = make_style(Color(0.08, 0.115, 0.195, 0.95), Color(0.20, 0.33, 0.50, 0.90), 3, 1, 7)
	var btn_h: StyleBoxFlat = make_style(Color(0.12, 0.19, 0.32, 0.98), Color(0.0, 0.88, 1.0, 0.98), 3, 1, 7)
	var btn_p: StyleBoxFlat = make_style(Color(0.06, 0.10, 0.18, 1.0), Color(1.0, 0.72, 0.18, 0.98), 3, 2, 7)
	var btn_d: StyleBoxFlat = make_style(Color(0.05, 0.065, 0.11, 0.72), Color(0.15, 0.18, 0.26, 0.50), 3, 1, 7)
	var btn_f: StyleBoxEmpty = StyleBoxEmpty.new()
	th.set_stylebox("normal", "Button", btn_n)
	th.set_stylebox("hover", "Button", btn_h)
	th.set_stylebox("pressed", "Button", btn_p)
	th.set_stylebox("disabled", "Button", btn_d)
	th.set_stylebox("focus", "Button", btn_f)
	th.set_color("font_color", "Button", Color(0.92, 0.96, 1.0))
	th.set_color("font_hover_color", "Button", Color(0.55, 0.98, 1.0))
	th.set_color("font_pressed_color", "Button", Color(1.0, 0.85, 0.45))
	th.set_color("font_disabled_color", "Button", Color(0.45, 0.50, 0.60))

	# LineEdit
	var le_st: StyleBoxFlat = make_style(Color(0.055, 0.075, 0.135, 0.96), Color(0.22, 0.36, 0.52, 0.90), 6, 1, 7)
	var le_fc: StyleBoxFlat = make_style(Color(0.065, 0.095, 0.165, 1.0), Color(0.0, 0.88, 1.0, 1.0), 6, 1, 7)
	th.set_stylebox("normal", "LineEdit", le_st)
	th.set_stylebox("focus", "LineEdit", le_fc)
	th.set_color("font_color", "LineEdit", Color(0.92, 0.96, 1.0))
	th.set_color("font_placeholder_color", "LineEdit", Color(0.48, 0.56, 0.70))

	# TooltipPanel & TooltipLabel
	var tt_panel: StyleBoxFlat = make_style(
		Color(0.039, 0.055, 0.102, 0.97),
		Color(0.0, 0.847, 0.961, 0.92),
		8,
		1,
		10,
		8
	)
	tt_panel.border_width_top = 2
	th.set_stylebox("panel", "TooltipPanel", tt_panel)
	th.set_color("font_color", "TooltipLabel", Color(0.918, 0.957, 1.0))
	th.set_font_size("font_size", "TooltipLabel", 12)

	# VScrollBar
	var sb_track: StyleBoxFlat = make_style(Color(0.04, 0.055, 0.10, 0.75), Color(0.14, 0.22, 0.34, 0.45), 4, 1, 2)
	sb_track.content_margin_left = 4
	sb_track.content_margin_right = 4
	var sb_grab: StyleBoxFlat = make_style(Color(0.0, 0.74, 0.90, 0.45), Color(0.0, 0.88, 1.0, 0.65), 4, 1, 0)
	var sb_grab_h: StyleBoxFlat = make_style(Color(0.0, 0.85, 1.0, 0.72), Color(0.50, 0.96, 1.0, 0.90), 4, 1, 0)
	var sb_grab_p: StyleBoxFlat = make_style(Color(1.0, 0.72, 0.18, 0.85), Color(1.0, 0.86, 0.45, 0.95), 4, 1, 0)
	th.set_stylebox("scroll", "VScrollBar", sb_track)
	th.set_stylebox("grabber", "VScrollBar", sb_grab)
	th.set_stylebox("grabber_highlight", "VScrollBar", sb_grab_h)
	th.set_stylebox("grabber_pressed", "VScrollBar", sb_grab_p)

	# HSeparator
	var sep_sb: StyleBoxLine = StyleBoxLine.new()
	sep_sb.color = Color(0.0, 0.82, 0.98, 0.28)
	sep_sb.thickness = 1
	th.set_stylebox("separator", "HSeparator", sep_sb)

	# CheckBox
	th.set_color("font_color", "CheckBox", Color(0.86, 0.92, 0.98))
	th.set_color("font_hover_color", "CheckBox", Color(0.55, 0.98, 1.0))
	th.set_color("font_pressed_color", "CheckBox", Color(0.0, 0.92, 1.0))
	th.set_stylebox("focus", "CheckBox", btn_f)

	return th


static func make_menu_backdrop_texture() -> Texture2D:
	var img: Image = Image.create(16, 128, false, Image.FORMAT_RGBA8)
	var top_col: Color = Color(0.027, 0.035, 0.071, 1.0)    # #070912
	var mid_col: Color = Color(0.055, 0.075, 0.149, 1.0)    # #0E1326
	var bot_col: Color = Color(0.020, 0.027, 0.055, 1.0)    # #05070E
	for y in range(128):
		var t: float = float(y) / 127.0
		var col: Color
		if t < 0.45:
			col = top_col.lerp(mid_col, t / 0.45)
		else:
			col = mid_col.lerp(bot_col, (t - 0.45) / 0.55)
		for x in range(16):
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func build_hud_icons() -> Dictionary:
	var icons: Dictionary = {}
	icons["hp"] = _make_pixel_icon(12, 12, [
		[2, 2, CRIMSON_ALERT], [3, 2, CRIMSON_ALERT], [4, 2, CRIMSON_ALERT], [7, 2, CRIMSON_ALERT], [8, 2, CRIMSON_ALERT], [9, 2, CRIMSON_ALERT],
		[1, 3, CRIMSON_ALERT], [2, 3, Color(1.0, 0.54, 0.61)], [3, 3, Color(1.0, 0.54, 0.61)], [4, 3, CRIMSON_ALERT], [5, 3, CRIMSON_ALERT], [6, 3, CRIMSON_ALERT], [7, 3, CRIMSON_ALERT], [8, 3, CRIMSON_ALERT], [9, 3, CRIMSON_ALERT], [10, 3, CRIMSON_ALERT],
		[1, 4, CRIMSON_ALERT], [2, 4, Color(1.0, 0.54, 0.61)], [3, 4, CRIMSON_ALERT], [4, 4, CRIMSON_ALERT], [5, 4, CRIMSON_ALERT], [6, 4, CRIMSON_ALERT], [7, 4, CRIMSON_ALERT], [8, 4, CRIMSON_ALERT], [9, 4, CRIMSON_ALERT], [10, 4, CRIMSON_ALERT],
		[2, 5, CRIMSON_ALERT], [3, 5, CRIMSON_ALERT], [4, 5, CRIMSON_ALERT], [5, 5, CRIMSON_ALERT], [6, 5, CRIMSON_ALERT], [7, 5, CRIMSON_ALERT], [8, 5, CRIMSON_ALERT], [9, 5, CRIMSON_ALERT],
		[3, 6, CRIMSON_ALERT], [4, 6, CRIMSON_ALERT], [5, 6, CRIMSON_ALERT], [6, 6, CRIMSON_ALERT], [7, 6, CRIMSON_ALERT], [8, 6, CRIMSON_ALERT],
		[4, 7, CRIMSON_ALERT], [5, 7, CRIMSON_ALERT], [6, 7, CRIMSON_ALERT], [7, 7, CRIMSON_ALERT],
		[5, 8, CRIMSON_ALERT], [6, 8, CRIMSON_ALERT]
	])

	var stam_hi: Color = Color(0.725, 0.965, 0.792) # #B9F6CA
	icons["stamina"] = _make_pixel_icon(12, 12, [
		[6, 1, stam_hi], [7, 1, stam_hi],
		[5, 2, stam_hi], [6, 2, GREEN_ALCHEMIC],
		[4, 3, stam_hi], [5, 3, GREEN_ALCHEMIC], [6, 3, GREEN_ALCHEMIC],
		[3, 4, stam_hi], [4, 4, GREEN_ALCHEMIC], [5, 4, GREEN_ALCHEMIC], [6, 4, GREEN_ALCHEMIC],
		[2, 5, stam_hi], [3, 5, GREEN_ALCHEMIC], [4, 5, GREEN_ALCHEMIC], [5, 5, GREEN_ALCHEMIC], [6, 5, GREEN_ALCHEMIC], [7, 5, GREEN_ALCHEMIC], [8, 5, GREEN_ALCHEMIC],
		[5, 6, GREEN_ALCHEMIC], [6, 6, GREEN_ALCHEMIC], [7, 6, GREEN_ALCHEMIC],
		[5, 7, GREEN_ALCHEMIC], [6, 7, GREEN_ALCHEMIC],
		[4, 8, GREEN_ALCHEMIC], [5, 8, stam_hi],
		[4, 9, GREEN_ALCHEMIC], [3, 10, stam_hi]
	])

	var en_hi: Color = Color(0.502, 0.953, 1.0) # #80F3FF
	icons["energy"] = _make_pixel_icon(12, 12, [
		[5, 1, en_hi], [6, 1, en_hi],
		[4, 2, en_hi], [5, 2, en_hi], [6, 2, NEO_CYAN], [7, 2, NEO_CYAN],
		[3, 3, en_hi], [4, 3, en_hi], [5, 3, NEO_CYAN], [6, 3, NEO_CYAN], [7, 3, NEO_CYAN], [8, 3, NEO_CYAN],
		[3, 4, en_hi], [4, 4, NEO_CYAN], [5, 4, NEO_CYAN], [6, 4, NEO_CYAN], [7, 4, NEO_CYAN], [8, 4, Color(0.16, 0.47, 1.0)],
		[3, 5, en_hi], [4, 5, NEO_CYAN], [5, 5, NEO_CYAN], [6, 5, NEO_CYAN], [7, 5, Color(0.16, 0.47, 1.0)], [8, 5, Color(0.16, 0.47, 1.0)],
		[4, 6, NEO_CYAN], [5, 6, NEO_CYAN], [6, 6, NEO_CYAN], [7, 6, Color(0.16, 0.47, 1.0)],
		[4, 7, NEO_CYAN], [5, 7, NEO_CYAN], [6, 7, Color(0.16, 0.47, 1.0)], [7, 7, Color(0.16, 0.47, 1.0)],
		[5, 8, NEO_CYAN], [6, 8, Color(0.16, 0.47, 1.0)],
		[5, 9, Color(0.16, 0.47, 1.0)], [6, 9, Color(0.16, 0.47, 1.0)]
	])
	return icons


static func _make_pixel_icon(w: int, h: int, pts: Array) -> Texture2D:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for p_val in pts:
		var p: Array = p_val
		var px: int = int(p[0])
		var py: int = int(p[1])
		var col: Color = p[2] as Color
		if px >= 0 and px < w and py >= 0 and py < h:
			img.set_pixel(px, py, col)
	return ImageTexture.create_from_image(img)


static func build_slot_placeholders() -> Dictionary:
	var out: Dictionary = {}
	var col: Color = Color(0.75, 0.88, 1.0, 0.50)

	var make_tex: Callable = func(pixels: Array[Vector2i]) -> Texture2D:
		var img: Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for pt in pixels:
			if pt.x >= 0 and pt.x < 16 and pt.y >= 0 and pt.y < 16:
				img.set_pixel(pt.x, pt.y, col)
		return ImageTexture.create_from_image(img)

	# Helmet silhouette
	var head_px: Array[Vector2i] = []
	for x in range(4, 12):
		head_px.append(Vector2i(x, 3))
		head_px.append(Vector2i(x, 4))
	for y in range(5, 11):
		head_px.append(Vector2i(3, y))
		head_px.append(Vector2i(4, y))
		head_px.append(Vector2i(11, y))
		head_px.append(Vector2i(12, y))
		if y <= 6:
			for x in range(5, 11):
				head_px.append(Vector2i(x, y))
	for x in range(4, 12):
		head_px.append(Vector2i(x, 11))
	out["head"] = make_tex.call(head_px)

	# Chestplate silhouette
	var body_px: Array[Vector2i] = []
	for y in range(3, 13):
		var x0: int = 2 if y <= 6 else 4
		var x1: int = 14 if y <= 6 else 12
		for x in range(x0, x1):
			if y == 3 and (x == 7 or x == 8):
				continue
			body_px.append(Vector2i(x, y))
	out["body"] = make_tex.call(body_px)

	# Greaves silhouette
	var legs_px: Array[Vector2i] = []
	for y in range(3, 13):
		for x in [4, 5, 6, 9, 10, 11]:
			legs_px.append(Vector2i(x, y))
		if y <= 5:
			legs_px.append(Vector2i(7, y))
			legs_px.append(Vector2i(8, y))
	for x in [3, 12]:
		legs_px.append(Vector2i(x, 12))
	out["legs"] = make_tex.call(legs_px)

	# Accessory ring/pendant silhouette
	var acc_px: Array[Vector2i] = []
	for x in range(6, 10):
		acc_px.append(Vector2i(x, 3))
		acc_px.append(Vector2i(x, 4))
		acc_px.append(Vector2i(x, 12))
	for y in range(5, 12):
		acc_px.append(Vector2i(4, y))
		acc_px.append(Vector2i(5, y))
		acc_px.append(Vector2i(10, y))
		acc_px.append(Vector2i(11, y))
	acc_px.append(Vector2i(7, 2))
	acc_px.append(Vector2i(8, 2))
	out["accessory"] = make_tex.call(acc_px)

	# Trash can silhouette (soft crimson/gray tint)
	var trash_col: Color = Color(1.0, 0.42, 0.50, 0.62)
	var trash_img: Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	trash_img.fill(Color(0, 0, 0, 0))
	var trash_px: Array[Vector2i] = []
	# Handle & lid
	for x in range(6, 10):
		trash_px.append(Vector2i(x, 2))
	for x in range(3, 13):
		trash_px.append(Vector2i(x, 4))
		trash_px.append(Vector2i(x, 5))
	# Bin body + slats
	for y in range(6, 13):
		trash_px.append(Vector2i(4, y))
		trash_px.append(Vector2i(11, y))
		if y < 12:
			trash_px.append(Vector2i(6, y))
			trash_px.append(Vector2i(9, y))
	for x in range(4, 12):
		trash_px.append(Vector2i(x, 13))
	for pt in trash_px:
		trash_img.set_pixel(pt.x, pt.y, trash_col)
	out["trash"] = ImageTexture.create_from_image(trash_img)
	return out
