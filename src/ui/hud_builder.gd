class_name HudBuilder
extends CanvasLayer

## Code-first responsive UI/UX: Neo-Abyssal Dark-Glass theme, minimal gameplay HUD,
## crisp pixel-art slots with tier borders, screen-relative floating inventory, and refined modals.

signal solo_requested(seed_val: int, flat_world: bool, world_type: String, exp_size: String)
signal continue_requested()
signal continue_exp_requested()
signal save_requested()
signal host_requested(seed_val: int, port: int, flat_world: bool, world_type: String)
signal join_requested(ip: String, port: int)
signal quit_to_menu_requested()
signal slot_selected(idx: int)
signal swap_slots_requested(idx_a: int, idx_b: int)
signal inv_left_click_requested(slot_idx: int)
signal inv_take_one_requested(slot_idx: int)
signal inv_trash_click_requested()
signal inv_trash_slot_requested(slot_idx: int)
signal drop_cursor_requested()
signal return_cursor_requested()
signal craft_requested(recipe_id: String)
signal spend_attr_requested(attr_key: String)
signal debug_action_requested(action: String, arg: String)
signal equip_slot_requested(inv_slot: int)
signal unequip_requested(eq_slot: String)
signal quick_stack_requested()
signal take_chest_requested()
signal npc_service_requested(role: String, action: String)
signal settings_changed()

const ATTR_META: Dictionary = {
	"VIT": "Vitalidade (+15 HP, Defesa)",
	"VIG": "Vigor (+10 Stamina, Esquiva)",
	"FOR": "Força (+Dano Físico e Postura)",
	"DES": "Destreza (+Arco, Crítico, Adaga)",
	"INT": "Inteligência (+10 Energia, Magia)",
	"ESP": "Espírito (+Cura, Bardo, Summons)"
}

var ui_theme: Theme

var menu_root: Control
var continue_btn: Button
var continue_exp_btn: Button
var world_size_option: OptionButton
var loading_overlay: Control
var loading_label: Label
var loading_bar: ProgressBar
var minimap_card: PanelContainer
var minimap_ctrl: MapOverlay.MinimapControl
var fps_badge: PanelContainer
var fps_label: Label
var expanded_map_panel: PanelContainer
var expanded_map_ctrl: MapOverlay.ExpandedMapControl
var expanded_map_title: Label
var rocket_hud_card: PanelContainer
var rocket_state_label: Label
var rocket_hull_bar: ProgressBar
var rocket_hull_label: Label
var rocket_fuel_bar: ProgressBar
var rocket_fuel_label: Label
var oxygen_bar: ProgressBar
var oxygen_value_label: Label
var oxygen_row: HBoxContainer
var hud_root: Control
var top_right_actions: HBoxContainer
var debug_panel: PanelContainer
var debug_label: Label
var status_label: Label
var toast_panel: PanelContainer
var toast_label: Label
var clock_label: Label
var buff_bar_row: HBoxContainer
var _buff_icons: Dictionary = {} # buff_id -> Texture2D
var _last_buff_sig: String = ""
var hotbar_item_label: Label

var boss_panel: VBoxContainer
var boss_card: PanelContainer
var boss_name_label: Label
var boss_hp_bar: ProgressBar
var boss_poise_bar: ProgressBar

var seed_input: LineEdit
var world_type_option: OptionButton
var flat_world_check: CheckBox
var ip_input: LineEdit
var port_input: LineEdit

var hp_bar: ProgressBar
var stamina_bar: ProgressBar
var energy_bar: ProgressBar
var hp_value_label: Label
var stamina_value_label: Label
var energy_value_label: Label
var show_resource_numbers: bool = true

var settings_mgr: SettingsManager
var cosmetic_store: CosmeticStore
var settings_panel: PanelContainer
var cosmetic_panel: PanelContainer
var attributes_panel: PanelContainer
var cosmetic_shards_label: Label
var cosmetic_list: VBoxContainer
var cfg_numbers_check: CheckBox
var cfg_combat_numbers_check: CheckBox
var cfg_pause_sp_check: CheckBox
var cfg_shake_check: CheckBox
var cfg_touch_btn: Button
var cfg_vol_btn: Button
var room_code_label: Label
var touch_root: Control
var touch_state: Dictionary = {
	"left": false, "right": false, "up": false, "down": false,
	"attack": false, "jump_edge": false, "dodge_edge": false, "parry_edge": false
}

var slot_buttons: Array[Button] = []
var debug_visible: bool = false

# Floating screen-relative Inventory + Crafting (Left) & Armor + 5 Accessories (Right)
var inventory_panel: Control
var inv_slot_buttons: Array[Button] = []
var trash_slot_btn: Button
var cursor_preview: Control
var _cursor_icon_rect: TextureRect
var _cursor_count_label: Label
var _inv_ui_cards: Array[Control] = []
var _drag_active: bool = false
var _drag_origin_slot: int = -1
var _rmb_hold_slot: int = -1
var _rmb_hold_timer: float = 0.0
var _rmb_hold_interval: float = 0.14
var inv_count_label: Label
var inv_detail_label: Label
var equip_buttons: Dictionary = {} # head|body|legs|acc_1..acc_5 -> Button
var equip_stats_label: Label
var _slot_placeholders: Dictionary = {} # head|body|legs|accessory -> Texture2D
var _hud_icons: Dictionary = {} # hp|stamina|energy -> Texture2D
var base_actions_row: HBoxContainer
var quick_stack_btn: Button
var take_chest_btn: Button
var npc_btn_1: Button
var npc_btn_2: Button
var core_points_label: Label
var attr_buttons: Dictionary = {} # attr_key -> Button
var stations_label: Label
var craft_title_label: Label
var craft_filter_btn: Button
var craft_only_ready: bool = false
var craft_list: VBoxContainer

var _tiles_tex: Texture2D
var _items_tex: Texture2D
var _icon_cache: Dictionary = {} # item_id -> Texture2D

var _slot_style_normal: StyleBoxFlat
var _slot_style_hotbar: StyleBoxFlat
var _slot_style_selected: StyleBoxFlat
var _slot_style_hover: StyleBoxFlat
var _slot_tier_styles: Dictionary = {} # tier_int -> StyleBoxFlat
var _craft_ready_normal: StyleBoxFlat
var _craft_ready_hover: StyleBoxFlat
var _attr_ready_normal: StyleBoxFlat
var _attr_ready_hover: StyleBoxFlat
var _boss_card_phase1: StyleBoxFlat
var _last_hotbar_rev: int = -1
var _last_hotbar_slot: int = -1
var _last_boss_style_mode: int = -1
var _boss_card_phase2: StyleBoxFlat
var _boss_card_stagger: StyleBoxFlat

var _menu_particles: Array[Dictionary] = []
var _ui_time: float = 0.0

var _selected_inv_slot: int = -1
var _hovered_inv_slot: int = -1
var _last_inv_revision: int = -1
var _last_stations_key: String = ""
var _last_core_points: int = -1
var _last_base_sig: String = ""
var _toast_timer: float = 0.0
var _active_npc_role: String = ""
var _last_player_ref: PlayerEntity
var _last_data_ref: DataLoader
var _last_chunk_mgr_ref: ChunkManager


func setup(p_settings: SettingsManager = null, p_cosmetics: CosmeticStore = null) -> void:
	layer = 10
	settings_mgr = p_settings if p_settings != null else SettingsManager.new()
	cosmetic_store = p_cosmetics
	show_resource_numbers = settings_mgr.show_resource_numbers
	_tiles_tex = ArtLoader.load_texture("res://assets/tileset.png")
	_items_tex = ArtLoader.load_texture("res://assets/items.png")
	ui_theme = _create_modern_theme()
	_init_shared_styles()
	_hud_icons = UiThemeFactory.build_hud_icons()
	_build_slot_placeholders()
	_build_menu()
	_build_hud()
	_build_inventory_panel()
	_build_attributes_panel()
	_build_settings_panel()
	_build_cosmetic_panel()
	_build_touch_controls()
	_build_cursor_preview()
	_build_loading_overlay()
	strip_button_focus_recursive(self)
	show_menu()


static func strip_button_focus_recursive(node: Node) -> void:
	if node == null:
		return
	if node is BaseButton:
		(node as BaseButton).focus_mode = Control.FOCUS_NONE
	for child in node.get_children():
		strip_button_focus_recursive(child)


func _build_loading_overlay() -> void:
	loading_overlay = ColorRect.new()
	loading_overlay.name = "LoadingOverlay"
	loading_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	loading_overlay.color = Color(0.03, 0.04, 0.08, 0.90)
	loading_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	loading_overlay.visible = false
	loading_overlay.theme = ui_theme
	add_child(loading_overlay)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	loading_overlay.add_child(center)

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(360, 0)
	card.add_theme_stylebox_override("panel", UiThemeFactory.make_card_style(Color(0.0, 0.85, 1.0, 0.85), 0.95, 10, 18))
	center.add_child(card)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	loading_label = Label.new()
	loading_label.text = "Preparando mundo..."
	loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading_label.add_theme_font_size_override("font_size", 14)
	loading_label.add_theme_color_override("font_color", Color(0.85, 0.96, 1.0))
	vb.add_child(loading_label)

	loading_bar = _make_bar(Color(0.0, 0.85, 1.0))
	loading_bar.custom_minimum_size = Vector2(320, 14)
	loading_bar.max_value = 25
	loading_bar.value = 0
	vb.add_child(loading_bar)


func show_loading(current: int, total: int, text: String = "Preparando mundo...") -> void:
	if loading_overlay == null:
		return
	loading_overlay.visible = true
	if loading_label != null:
		loading_label.text = text
	if loading_bar != null:
		loading_bar.max_value = maxi(1, total)
		loading_bar.value = clampi(current, 0, maxi(1, total))


func hide_loading() -> void:
	if loading_overlay != null:
		loading_overlay.visible = false


func _process(dt: float) -> void:
	_ui_time += dt

	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - dt)
		var alpha: float = 1.0
		if _toast_timer <= 0.0:
			toast_label.visible = false
			if toast_panel != null:
				toast_panel.visible = false
		else:
			alpha = _toast_timer / 0.5 if _toast_timer < 0.5 else 1.0
			toast_label.modulate.a = alpha
			if toast_panel != null:
				toast_panel.modulate.a = alpha

	if menu_root != null and menu_root.visible:
		for pt in _menu_particles:
			var rect: ColorRect = pt["node"] as ColorRect
			var ay: float = float(pt["y"]) - float(pt["speed"]) * dt
			if ay < -0.02:
				ay = 1.02
			pt["y"] = ay
			var ax: float = float(pt["base_x"]) + sin(_ui_time * float(pt["sway_spd"]) + float(pt["phase"])) * 0.012
			rect.anchor_left = ax
			rect.anchor_right = ax
			rect.anchor_top = ay
			rect.anchor_bottom = ay
			var pulse: float = 0.55 + 0.45 * sin(_ui_time * 1.8 + float(pt["phase"]))
			rect.modulate.a = float(pt["alpha"]) * pulse

	if hud_root != null and hud_root.visible and hp_bar != null:
		var hp_ratio: float = hp_bar.value / maxf(1.0, hp_bar.max_value)
		if hp_ratio > 0.0 and hp_ratio < 0.25:
			var p_val: float = 0.72 + 0.28 * (0.5 + 0.5 * sin(_ui_time * 7.5))
			hp_bar.modulate = Color(1.0, p_val, p_val, 1.0)
		else:
			hp_bar.modulate = Color.WHITE

	# Floating cursor item preview & continuous right-click stack splitting
	if is_inventory_open() and _last_player_ref != null and cursor_preview != null:
		var has_cur: bool = _last_player_ref.inventory.has_cursor_item()
		cursor_preview.visible = has_cur
		if has_cur:
			cursor_preview.position = hud_root.get_viewport().get_mouse_position() - Vector2(14.0, 14.0)
	elif cursor_preview != null:
		cursor_preview.visible = false

	if is_inventory_open() and _rmb_hold_slot >= 0:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			_rmb_hold_timer -= dt
			if _rmb_hold_timer <= 0.0:
				inv_take_one_requested.emit(_rmb_hold_slot)
				_rmb_hold_interval = maxf(0.035, _rmb_hold_interval * 0.85)
				_rmb_hold_timer = _rmb_hold_interval
		else:
			_rmb_hold_slot = -1


func _init_buff_icons() -> void:
	var bard_tex: Texture2D = ArtLoader.load_texture("res://assets/ui/buff_bard.png")
	_buff_icons["bard"] = bard_tex if bard_tex != null else _build_buff_icon("bard")
	var stealth_tex: Texture2D = ArtLoader.load_texture("res://assets/ui/buff_stealth.png")
	_buff_icons["stealth"] = stealth_tex if stealth_tex != null else _build_buff_icon("stealth")


func _build_buff_icon(buff_id: String) -> Texture2D:
	var img: Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var dark: Color = Color(0.08, 0.06, 0.12, 1.0)
	if buff_id == "bard":
		var gold: Color = Color(1.0, 0.78, 0.20, 1.0)
		var bright: Color = Color(1.0, 0.94, 0.58, 1.0)
		for y in range(4, 13):
			img.set_pixel(6, y, dark)
			img.set_pixel(7, y, gold)
			img.set_pixel(8, y, dark)
		for x in range(7, 13):
			img.set_pixel(x, 3, gold)
			img.set_pixel(x, 4, bright)
		img.set_pixel(11, 5, gold)
		img.set_pixel(12, 5, gold)
		for y in range(10, 14):
			for x in range(3, 8):
				img.set_pixel(x, y, gold if (x > 3 and y > 10) else dark)
		img.set_pixel(5, 11, bright)
	else:
		var vio: Color = Color(0.68, 0.36, 1.0, 1.0)
		var pale: Color = Color(0.90, 0.72, 1.0, 1.0)
		for x in range(3, 13):
			img.set_pixel(x, 7, dark)
			img.set_pixel(x, 8, vio)
			img.set_pixel(x, 9, dark)
		for x in range(5, 11):
			img.set_pixel(x, 6, vio)
			img.set_pixel(x, 10, vio)
		img.set_pixel(7, 8, pale)
		img.set_pixel(8, 8, pale)
		img.set_pixel(8, 7, Color(0.98, 0.92, 1.0, 1.0))
	return ImageTexture.create_from_image(img)


func _update_buff_bar(player: PlayerEntity) -> void:
	if buff_bar_row == null or player == null:
		return
	var active: Array[Dictionary] = []
	if player.bard_buff_timer > 0.0:
		var sec_b: int = maxi(1, int(ceilf(player.bard_buff_timer)))
		active.append({
			"id": "bard",
			"name": "Acorde Voltaico",
			"desc": "+25% de dano e +8 de regeneração de energia por segundo.",
			"secs": sec_b,
			"border": Color(1.0, 0.78, 0.22, 0.95)
		})
	if player.stealth_timer > 0.0:
		var sec_s: int = maxi(1, int(ceilf(player.stealth_timer)))
		active.append({
			"id": "stealth",
			"name": "Furtividade",
			"desc": "Próximo ataque causa Golpe Furtivo crítico (+60% de dano).",
			"secs": sec_s,
			"border": Color(0.72, 0.42, 1.0, 0.95)
		})

	var sig_parts: Array[String] = []
	for b in active:
		sig_parts.append("%s:%d" % [str(b["id"]), int(b["secs"])])
	var sig: String = "|".join(sig_parts)
	if sig == _last_buff_sig:
		return
	_last_buff_sig = sig

	for child in buff_bar_row.get_children():
		child.queue_free()

	for b in active:
		var bid: String = str(b["id"])
		var secs: int = int(b["secs"])
		var b_border: Color = b["border"] as Color
		var card: PanelContainer = PanelContainer.new()
		card.custom_minimum_size = Vector2(30, 30)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.add_theme_stylebox_override("panel", UiThemeFactory.make_slot_style(Color(0.06, 0.09, 0.16, 0.92), b_border, 1, 5, 2))
		card.tooltip_text = "%s (%ds)\n%s" % [str(b["name"]), secs, str(b["desc"])]

		var holder: Control = Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(holder)

		var tex_r: TextureRect = TextureRect.new()
		tex_r.texture = _buff_icons.get(bid, null) as Texture2D
		tex_r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tex_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_r.set_anchors_preset(Control.PRESET_FULL_RECT)
		tex_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(tex_r)

		var tl: Label = Label.new()
		tl.text = "%ds" % secs
		tl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		tl.offset_left = -26
		tl.offset_top = -12
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tl.add_theme_font_size_override("font_size", 9)
		tl.add_theme_color_override("font_color", Color.WHITE)
		tl.add_theme_color_override("font_outline_color", UiThemeFactory.OUTLINE_DARK)
		tl.add_theme_constant_override("outline_size", 2)
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(tl)

		buff_bar_row.add_child(card)


func _create_modern_theme() -> Theme:
	return UiThemeFactory.create_theme()


func _init_shared_styles() -> void:
	_slot_style_normal = UiThemeFactory.make_slot_style(
		Color(0.055, 0.075, 0.135, 0.90),
		Color(0.19, 0.29, 0.44, 0.85),
		1, 6, 5
	)
	_slot_style_hotbar = UiThemeFactory.make_slot_style(
		Color(0.075, 0.105, 0.185, 0.94),
		Color(0.26, 0.42, 0.62, 0.90),
		1, 6, 5
	)
	_slot_style_hover = UiThemeFactory.make_slot_style(
		Color(0.11, 0.18, 0.29, 0.98),
		Color(0.30, 0.90, 1.0, 0.95),
		1, 6, 5
	)
	_slot_style_selected = UiThemeFactory.make_slot_style(
		Color(0.08, 0.22, 0.34, 1.0),
		Color(0.0, 0.92, 1.0, 1.0),
		2, 6, 5
	)
	_slot_tier_styles.clear()
	for t in range(5):
		var tc: Color = UiThemeFactory.get_tier_color(t)
		var st: StyleBoxFlat = UiThemeFactory.make_slot_style(
			Color(0.065, 0.088, 0.155, 0.93),
			Color(tc.r, tc.g, tc.b, 0.72 if t > 0 else 0.45),
			1, 6, 5
		)
		_slot_tier_styles[t] = st

	_craft_ready_normal = UiThemeFactory.make_style(
		Color(0.08, 0.16, 0.24, 0.95),
		Color(0.0, 0.82, 0.96, 0.80),
		6, 1, 7
	)
	_craft_ready_hover = UiThemeFactory.make_style(
		Color(0.11, 0.24, 0.36, 0.99),
		Color(1.0, 0.76, 0.22, 0.95),
		6, 1, 7
	)
	_attr_ready_normal = UiThemeFactory.make_style(
		Color(0.16, 0.13, 0.06, 0.96),
		Color(1.0, 0.72, 0.18, 0.92),
		6, 1, 6
	)
	_attr_ready_hover = UiThemeFactory.make_style(
		Color(0.24, 0.19, 0.08, 1.0),
		Color(1.0, 0.86, 0.42, 1.0),
		6, 1, 6
	)

	_boss_card_phase1 = UiThemeFactory.make_card_style(Color(1.0, 0.67, 0.0, 0.88), 0.90, 10, 10)
	_boss_card_phase2 = UiThemeFactory.make_card_style(Color(1.0, 0.23, 0.36, 0.92), 0.92, 10, 10)
	_boss_card_stagger = UiThemeFactory.make_card_style(Color(0.0, 0.90, 1.0, 0.95), 0.92, 10, 10)


func _make_style(bg: Color, border: Color, radius: int = 8, bw: int = 1, pad: int = 10, shadow: int = 0) -> StyleBoxFlat:
	return UiThemeFactory.make_style(bg, border, radius, bw, pad, shadow)


func _build_menu() -> void:
	menu_root = Control.new()
	menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_root.theme = ui_theme
	add_child(menu_root)

	var bg: TextureRect = TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.texture = UiThemeFactory.make_menu_backdrop_texture()
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	menu_root.add_child(bg)

	# 14 lightweight ambient floating particles (Neo-Cyan / Amber)
	_menu_particles.clear()
	var pt_layer: Control = Control.new()
	pt_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	pt_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_root.add_child(pt_layer)
	for i in range(14):
		var sz: float = 2.0 if (i % 3 != 0) else 3.0
		var ax: float = fmod(0.07 + float(i) * 0.068, 0.94) + 0.03
		var ay: float = fmod(0.11 + float(i) * 0.19, 0.95)
		var is_amber: bool = (i % 4 == 0)
		var dot: ColorRect = ColorRect.new()
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.color = UiThemeFactory.AMBER_VOLTAIC if is_amber else UiThemeFactory.NEO_CYAN
		dot.anchor_left = ax
		dot.anchor_right = ax
		dot.anchor_top = ay
		dot.anchor_bottom = ay
		dot.offset_left = -sz * 0.5
		dot.offset_right = sz * 0.5
		dot.offset_top = -sz * 0.5
		dot.offset_bottom = sz * 0.5
		var base_alpha: float = 0.22 if is_amber else 0.28
		dot.modulate.a = base_alpha
		pt_layer.add_child(dot)
		_menu_particles.append({
			"node": dot,
			"base_x": ax,
			"y": ay,
			"speed": 0.025 + float(i % 5) * 0.008,
			"sway_spd": 0.8 + float(i % 4) * 0.35,
			"phase": float(i) * 1.37,
			"alpha": base_alpha
		})

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_root.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(400, 0)
	panel.add_theme_stylebox_override("panel", UiThemeFactory.make_card_style(Color(0.0, 0.85, 1.0, 0.85), 0.95, 12, 22))
	center.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title: Label = Label.new()
	title.text = "NEODEEP"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", Color(0.0, 0.925, 1.0))
	title.add_theme_color_override("font_outline_color", UiThemeFactory.OUTLINE_DARK)
	title.add_theme_constant_override("outline_size", 4)
	vbox.add_child(title)

	var sub: Label = Label.new()
	sub.text = "Sandbox 2D • Exploração, Base Viva & Chefes"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color(0.72, 0.82, 0.94))
	vbox.add_child(sub)

	vbox.add_child(HSeparator.new())

	var pri_styles: Dictionary = UiThemeFactory.make_primary_button_styles()

	continue_btn = Button.new()
	continue_btn.text = "Continuar Mundo Salvo"
	continue_btn.focus_mode = Control.FOCUS_NONE
	continue_btn.add_theme_stylebox_override("normal", pri_styles["normal"] as StyleBoxFlat)
	continue_btn.add_theme_stylebox_override("hover", pri_styles["hover"] as StyleBoxFlat)
	continue_btn.add_theme_stylebox_override("pressed", pri_styles["pressed"] as StyleBoxFlat)
	continue_btn.pressed.connect(func() -> void:
		if not menu_root.visible:
			return
		continue_requested.emit()
	)
	vbox.add_child(continue_btn)

	continue_exp_btn = Button.new()
	continue_exp_btn.text = "Continuar Experimental"
	continue_exp_btn.focus_mode = Control.FOCUS_NONE
	continue_exp_btn.pressed.connect(func() -> void:
		if not menu_root.visible:
			return
		continue_exp_requested.emit()
	)
	vbox.add_child(continue_exp_btn)

	var seed_row: HBoxContainer = HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 8)
	vbox.add_child(seed_row)

	var seed_lbl: Label = Label.new()
	seed_lbl.text = "Seed"
	seed_lbl.add_theme_font_size_override("font_size", 12)
	seed_lbl.add_theme_color_override("font_color", Color(0.68, 0.78, 0.92))
	seed_row.add_child(seed_lbl)

	seed_input = LineEdit.new()
	seed_input.text = "2026"
	seed_input.placeholder_text = "Seed do Mundo"
	seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_row.add_child(seed_input)

	var wt_row: HBoxContainer = HBoxContainer.new()
	wt_row.add_theme_constant_override("separation", 8)
	vbox.add_child(wt_row)

	var wt_lbl: Label = Label.new()
	wt_lbl.text = "Mundo"
	wt_lbl.add_theme_font_size_override("font_size", 12)
	wt_lbl.add_theme_color_override("font_color", Color(0.68, 0.78, 0.92))
	wt_row.add_child(wt_lbl)

	world_type_option = OptionButton.new()
	world_type_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var default_wt_idx: int = 1
	for idx_wt in range(EnemyManager.WORLD_TYPE_ORDER.size()):
		var wt_id: String = EnemyManager.WORLD_TYPE_ORDER[idx_wt]
		world_type_option.add_item(str(EnemyManager.WORLD_TYPE_LABELS.get(wt_id, wt_id)), idx_wt)
		world_type_option.set_item_metadata(idx_wt, wt_id)
		if wt_id == "standard":
			default_wt_idx = idx_wt
	world_type_option.select(default_wt_idx)
	wt_row.add_child(world_type_option)

	flat_world_check = CheckBox.new()
	flat_world_check.text = "Mundo Plano (Dev)"
	flat_world_check.button_pressed = false
	flat_world_check.visible = OS.is_debug_build()
	vbox.add_child(flat_world_check)

	var ws_row: HBoxContainer = HBoxContainer.new()
	ws_row.add_theme_constant_override("separation", 8)
	vbox.add_child(ws_row)

	var ws_lbl: Label = Label.new()
	ws_lbl.text = "Modo / Tamanho"
	ws_lbl.add_theme_font_size_override("font_size", 12)
	ws_lbl.add_theme_color_override("font_color", Color(0.68, 0.78, 0.92))
	ws_row.add_child(ws_lbl)

	world_size_option = OptionButton.new()
	world_size_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ws_items: Array[Array] = [
		["Legado (Clássico)", "legacy"],
		["Exp • Pequeno (2048x512)", "small"],
		["Exp • Médio (4096x768)", "medium"],
		["Exp • Grande (8192x1024)", "large"],
		["Exp • Infinito Horizontal", "infinite"]
	]
	for idx_ws in range(ws_items.size()):
		world_size_option.add_item(str(ws_items[idx_ws][0]), idx_ws)
		world_size_option.set_item_metadata(idx_ws, str(ws_items[idx_ws][1]))
	world_size_option.select(1) # Default selection highlights experimental demo while keeping Legado selectable
	ws_row.add_child(world_size_option)

	var solo_btn: Button = Button.new()
	solo_btn.text = "Novo Mundo Solo"
	solo_btn.focus_mode = Control.FOCUS_NONE
	solo_btn.add_theme_stylebox_override("normal", pri_styles["normal"] as StyleBoxFlat)
	solo_btn.add_theme_stylebox_override("hover", pri_styles["hover"] as StyleBoxFlat)
	solo_btn.add_theme_stylebox_override("pressed", pri_styles["pressed"] as StyleBoxFlat)
	solo_btn.pressed.connect(func() -> void:
		if not menu_root.visible:
			return
		solo_requested.emit(_parse_seed(), _is_flat_world_checked(), _get_selected_world_type(), _get_selected_world_size())
	)
	vbox.add_child(solo_btn)

	# Sub-card Co-op
	var coop_card: PanelContainer = PanelContainer.new()
	coop_card.add_theme_stylebox_override("panel", _make_style(Color(0.045, 0.06, 0.11, 0.88), Color(0.20, 0.34, 0.50, 0.70), 8, 1, 10))
	vbox.add_child(coop_card)

	var coop_vb: VBoxContainer = VBoxContainer.new()
	coop_vb.add_theme_constant_override("separation", 8)
	coop_card.add_child(coop_vb)

	var coop_hdr: Label = Label.new()
	coop_hdr.text = "MULTIJOGADOR CO-OP (ENET / P2P)"
	coop_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coop_hdr.add_theme_font_size_override("font_size", 11)
	coop_hdr.add_theme_color_override("font_color", Color(0.55, 0.90, 1.0))
	coop_vb.add_child(coop_hdr)

	var coop_row: HBoxContainer = HBoxContainer.new()
	coop_row.add_theme_constant_override("separation", 6)
	coop_vb.add_child(coop_row)

	ip_input = LineEdit.new()
	ip_input.text = "127.0.0.1"
	ip_input.placeholder_text = "IP ou Código NEO-..."
	ip_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coop_row.add_child(ip_input)

	port_input = LineEdit.new()
	port_input.text = "7777"
	port_input.placeholder_text = "Porta"
	port_input.custom_minimum_size = Vector2(72, 0)
	coop_row.add_child(port_input)

	var coop_btns: HBoxContainer = HBoxContainer.new()
	coop_btns.add_theme_constant_override("separation", 8)
	coop_vb.add_child(coop_btns)

	var host_btn: Button = Button.new()
	host_btn.text = "Hospedar Co-op"
	host_btn.focus_mode = Control.FOCUS_NONE
	host_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host_btn.pressed.connect(func() -> void:
		if not menu_root.visible:
			return
		host_requested.emit(_parse_seed(), _parse_port(), _is_flat_world_checked(), _get_selected_world_type())
	)
	coop_btns.add_child(host_btn)

	var join_btn: Button = Button.new()
	join_btn.text = "Entrar Co-op"
	join_btn.focus_mode = Control.FOCUS_NONE
	join_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_btn.pressed.connect(func() -> void:
		if not menu_root.visible:
			return
		var raw_target: String = ip_input.text.strip_edges()
		if raw_target.to_upper().begins_with("NEO-"):
			var decoded: Dictionary = LobbyService.decode_room_code(raw_target)
			if bool(decoded["ok"]):
				join_requested.emit(str(decoded["ip"]), int(decoded["port"]))
			else:
				status_label.text = "Código de sala inválido."
		else:
			join_requested.emit(raw_target, _parse_port())
	)
	coop_btns.add_child(join_btn)

	status_label = Label.new()
	status_label.text = ""
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 11)
	status_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45))
	vbox.add_child(status_label)

	var footer: Label = Label.new()
	footer.text = "v1.0-rc • OpenGL 3 • Code-First"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 10)
	footer.add_theme_color_override("font_color", Color(0.46, 0.56, 0.70, 0.85))
	vbox.add_child(footer)


func _build_hud() -> void:
	hud_root = Control.new()
	hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.theme = ui_theme
	add_child(hud_root)

	# Top-left status card (HP / Stamina / Energy) + gated Clock/Location + Buff bar below
	var top_left_col: VBoxContainer = VBoxContainer.new()
	top_left_col.position = Vector2(12, 12)
	top_left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left_col.add_theme_constant_override("separation", 6)
	hud_root.add_child(top_left_col)

	var bars_panel: PanelContainer = PanelContainer.new()
	bars_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_card_style(Color(0.18, 0.34, 0.52, 0.72), 0.82, 10, 10))
	top_left_col.add_child(bars_panel)

	var bars_box: VBoxContainer = VBoxContainer.new()
	bars_box.custom_minimum_size = Vector2(228, 0)
	bars_box.add_theme_constant_override("separation", 5)
	bars_panel.add_child(bars_box)

	hp_bar = _make_bar(Color(0.92, 0.21, 0.34))
	hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_bar.custom_minimum_size = Vector2(204, 18)
	hp_value_label = _attach_bar_label(hp_bar)
	bars_box.add_child(_wrap_bar_row("hp", hp_bar))

	stamina_bar = _make_bar(Color(0.12, 0.84, 0.44))
	stamina_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stamina_bar.custom_minimum_size = Vector2(204, 18)
	stamina_value_label = _attach_bar_label(stamina_bar)
	bars_box.add_child(_wrap_bar_row("stamina", stamina_bar))

	energy_bar = _make_bar(Color(0.0, 0.84, 1.0))
	energy_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	energy_bar.custom_minimum_size = Vector2(204, 18)
	energy_value_label = _attach_bar_label(energy_bar)
	bars_box.add_child(_wrap_bar_row("energy", energy_bar))

	oxygen_bar = _make_bar(Color(0.45, 0.90, 1.0))
	oxygen_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	oxygen_bar.custom_minimum_size = Vector2(204, 14)
	oxygen_bar.max_value = 100.0
	oxygen_bar.value = 100.0
	oxygen_value_label = _attach_bar_label(oxygen_bar)
	oxygen_row = _wrap_bar_row("energy", oxygen_bar)
	oxygen_row.visible = false
	bars_box.add_child(oxygen_row)

	clock_label = Label.new()
	clock_label.text = ""
	clock_label.visible = false
	clock_label.add_theme_font_size_override("font_size", 11)
	clock_label.add_theme_color_override("font_color", Color(0.75, 0.94, 1.0))
	clock_label.add_theme_color_override("font_outline_color", UiThemeFactory.OUTLINE_DARK)
	clock_label.add_theme_constant_override("outline_size", 2)
	bars_box.add_child(clock_label)

	buff_bar_row = HBoxContainer.new()
	buff_bar_row.name = "BuffBarRow"
	buff_bar_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buff_bar_row.add_theme_constant_override("separation", 6)
	top_left_col.add_child(buff_bar_row)
	_init_buff_icons()

	# Top-center Boss Health & Poise Bar
	boss_panel = VBoxContainer.new()
	boss_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	boss_panel.offset_top = 12
	boss_panel.visible = false
	boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(boss_panel)

	boss_card = PanelContainer.new()
	boss_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_card.add_theme_stylebox_override("panel", _boss_card_phase1)
	boss_panel.add_child(boss_card)

	var boss_vb: VBoxContainer = VBoxContainer.new()
	boss_vb.add_theme_constant_override("separation", 4)
	boss_card.add_child(boss_vb)

	boss_name_label = Label.new()
	boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_name_label.add_theme_font_size_override("font_size", 14)
	boss_name_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.38))
	boss_name_label.add_theme_color_override("font_outline_color", UiThemeFactory.OUTLINE_DARK)
	boss_name_label.add_theme_constant_override("outline_size", 2)
	boss_vb.add_child(boss_name_label)

	boss_hp_bar = _make_bar(Color(0.90, 0.16, 0.28))
	boss_hp_bar.custom_minimum_size = Vector2(450, 16)
	boss_vb.add_child(boss_hp_bar)

	boss_poise_bar = _make_bar(Color(1.0, 0.67, 0.0))
	boss_poise_bar.custom_minimum_size = Vector2(450, 7)
	boss_vb.add_child(boss_poise_bar)

	# Top-right actions bar (ONLY shown when inventory is open; grows cleanly leftwards)
	top_right_actions = HBoxContainer.new()
	top_right_actions.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	# Bottom-right actions bar (ONLY visible while inventory is open per required layout)
	top_right_actions = HBoxContainer.new()
	top_right_actions.name = "BottomRightActions"
	top_right_actions.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	top_right_actions.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top_right_actions.grow_vertical = Control.GROW_DIRECTION_BEGIN
	top_right_actions.offset_right = -14
	top_right_actions.offset_bottom = -82
	top_right_actions.alignment = BoxContainer.ALIGNMENT_END
	top_right_actions.add_theme_constant_override("separation", 6)
	top_right_actions.visible = false
	hud_root.add_child(top_right_actions)

	var attr_btn: Button = Button.new()
	attr_btn.text = "Atributos [C]"
	attr_btn.focus_mode = Control.FOCUS_NONE
	attr_btn.pressed.connect(toggle_attributes)
	top_right_actions.add_child(attr_btn)

	var cos_btn: Button = Button.new()
	cos_btn.text = "Cosméticos"
	cos_btn.focus_mode = Control.FOCUS_NONE
	cos_btn.pressed.connect(toggle_cosmetics)
	top_right_actions.add_child(cos_btn)

	var cfg_btn: Button = Button.new()
	cfg_btn.text = "Config"
	cfg_btn.focus_mode = Control.FOCUS_NONE
	cfg_btn.pressed.connect(toggle_settings)
	top_right_actions.add_child(cfg_btn)

	var save_btn: Button = Button.new()
	save_btn.text = "Salvar"
	save_btn.focus_mode = Control.FOCUS_NONE
	save_btn.pressed.connect(func() -> void:
		if top_right_actions.visible:
			save_requested.emit()
	)
	top_right_actions.add_child(save_btn)

	var exit_btn: Button = Button.new()
	exit_btn.text = "Menu"
	exit_btn.focus_mode = Control.FOCUS_NONE
	exit_btn.pressed.connect(func() -> void:
		if top_right_actions.visible:
			quit_to_menu_requested.emit()
	)
	top_right_actions.add_child(exit_btn)

	# Top-right Minimap (always visible in gameplay) + FPS badge immediately to its left (DEBUG ONLY)
	minimap_card = PanelContainer.new()
	minimap_card.name = "MinimapCard"
	minimap_card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap_card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	minimap_card.offset_right = -12
	minimap_card.offset_top = 12
	minimap_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_card.add_theme_stylebox_override("panel", UiThemeFactory.make_card_style(Color(0.0, 0.85, 1.0, 0.82), 0.92, 3, 5))
	hud_root.add_child(minimap_card)

	var mm_vb: VBoxContainer = VBoxContainer.new()
	mm_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mm_vb.add_theme_constant_override("separation", 2)
	minimap_card.add_child(mm_vb)

	minimap_ctrl = MapOverlay.MinimapControl.new()
	mm_vb.add_child(minimap_ctrl)

	var mm_hint: Label = Label.new()
	mm_hint.text = "[M] Mapa"
	mm_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mm_hint.add_theme_font_size_override("font_size", 10)
	mm_hint.add_theme_color_override("font_color", Color(0.62, 0.86, 0.98))
	mm_vb.add_child(mm_hint)

	fps_badge = PanelContainer.new()
	fps_badge.name = "DebugFpsBadge"
	fps_badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	fps_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	fps_badge.offset_right = -196
	fps_badge.offset_top = 12
	fps_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fps_badge.visible = false
	fps_badge.add_theme_stylebox_override("panel", UiThemeFactory.make_card_style(Color(1.0, 0.67, 0.0, 0.88), 0.90, 3, 6))
	hud_root.add_child(fps_badge)

	fps_label = Label.new()
	fps_label.text = "FPS: 60"
	fps_label.add_theme_font_size_override("font_size", 10)
	fps_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.48))
	fps_badge.add_child(fps_label)

	# Compact Rocket Cockpit HUD card in BOTTOM-LEFT corner (no overlap with HUD/hotbar/map/inventory)
	rocket_hud_card = PanelContainer.new()
	rocket_hud_card.name = "RocketHudCard"
	rocket_hud_card.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	rocket_hud_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	rocket_hud_card.offset_left = 12
	rocket_hud_card.offset_bottom = -14
	rocket_hud_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rocket_hud_card.visible = false
	rocket_hud_card.add_theme_stylebox_override("panel", UiThemeFactory.make_card_style(Color(0.0, 0.88, 1.0, 0.90), 0.92, 3, 7))
	hud_root.add_child(rocket_hud_card)

	var rk_vb: VBoxContainer = VBoxContainer.new()
	rk_vb.custom_minimum_size = Vector2(226, 0)
	rk_vb.add_theme_constant_override("separation", 4)
	rocket_hud_card.add_child(rk_vb)

	rocket_state_label = Label.new()
	rocket_state_label.text = "NAVE • Estacionado"
	rocket_state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rocket_state_label.add_theme_font_size_override("font_size", 11)
	rocket_state_label.add_theme_color_override("font_color", Color(0.68, 0.96, 1.0))
	rk_vb.add_child(rocket_state_label)

	rocket_hull_bar = _make_bar(Color(0.18, 0.84, 0.56))
	rocket_hull_bar.custom_minimum_size = Vector2(214, 13)
	rocket_hull_bar.max_value = 200.0
	rocket_hull_bar.value = 200.0
	rocket_hull_label = _attach_bar_label(rocket_hull_bar)
	rk_vb.add_child(rocket_hull_bar)

	rocket_fuel_bar = _make_bar(Color(1.0, 0.67, 0.0))
	rocket_fuel_bar.custom_minimum_size = Vector2(214, 13)
	rocket_fuel_bar.max_value = 100.0
	rocket_fuel_bar.value = 100.0
	rocket_fuel_label = _attach_bar_label(rocket_fuel_bar)
	rk_vb.add_child(rocket_fuel_bar)

	# Expanded Map Modal (toggled via M key)
	expanded_map_panel = PanelContainer.new()
	expanded_map_panel.name = "ExpandedMapPanel"
	expanded_map_panel.anchor_left = 0.08
	expanded_map_panel.anchor_right = 0.92
	expanded_map_panel.anchor_top = 0.08
	expanded_map_panel.anchor_bottom = 0.90
	expanded_map_panel.visible = false
	expanded_map_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_card_style(Color(0.0, 0.88, 1.0, 0.90), 0.96, 4, 10))
	hud_root.add_child(expanded_map_panel)

	var em_vb: VBoxContainer = VBoxContainer.new()
	em_vb.add_theme_constant_override("separation", 6)
	expanded_map_panel.add_child(em_vb)

	var em_hdr: HBoxContainer = HBoxContainer.new()
	em_hdr.add_theme_constant_override("separation", 6)
	em_vb.add_child(em_hdr)

	expanded_map_title = Label.new()
	expanded_map_title.text = "MAPA DE EXPLORAÇÃO — Planeta"
	expanded_map_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	expanded_map_title.add_theme_font_size_override("font_size", 14)
	expanded_map_title.add_theme_color_override("font_color", Color(0.68, 0.96, 1.0))
	em_hdr.add_child(expanded_map_title)

	var em_zin: Button = Button.new()
	em_zin.text = "+"
	em_zin.focus_mode = Control.FOCUS_NONE
	em_zin.pressed.connect(func() -> void: expanded_map_ctrl.adjust_zoom(0.5))
	em_hdr.add_child(em_zin)

	var em_zout: Button = Button.new()
	em_zout.text = "-"
	em_zout.focus_mode = Control.FOCUS_NONE
	em_zout.pressed.connect(func() -> void: expanded_map_ctrl.adjust_zoom(-0.5))
	em_hdr.add_child(em_zout)

	var em_ctr: Button = Button.new()
	em_ctr.text = "Centralizar"
	em_ctr.focus_mode = Control.FOCUS_NONE
	em_ctr.pressed.connect(func() -> void: expanded_map_ctrl.center_on_player())
	em_hdr.add_child(em_ctr)

	var em_ovr: Button = Button.new()
	em_ovr.text = "Visão Geral"
	em_ovr.focus_mode = Control.FOCUS_NONE
	em_ovr.pressed.connect(func() -> void: expanded_map_ctrl.reset_overview())
	em_hdr.add_child(em_ovr)

	var em_cls: Button = Button.new()
	em_cls.text = "Fechar [M]"
	em_cls.focus_mode = Control.FOCUS_NONE
	em_cls.pressed.connect(toggle_expanded_map)
	em_hdr.add_child(em_cls)

	expanded_map_ctrl = MapOverlay.ExpandedMapControl.new()
	expanded_map_ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	expanded_map_ctrl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	em_vb.add_child(expanded_map_ctrl)

	# Discreet feedback toast pill above hotbar
	toast_panel = PanelContainer.new()
	toast_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_panel.offset_top = -126
	toast_panel.offset_bottom = -96
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.add_theme_stylebox_override("panel", _make_style(Color(0.04, 0.06, 0.11, 0.90), Color(0.0, 0.88, 1.0, 0.88), 14, 1, 8, 6))
	toast_panel.visible = false
	hud_root.add_child(toast_panel)

	toast_label = Label.new()
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 12)
	toast_label.add_theme_color_override("font_color", Color(0.62, 0.96, 1.0))
	toast_label.add_theme_color_override("font_outline_color", UiThemeFactory.OUTLINE_DARK)
	toast_label.add_theme_constant_override("outline_size", 2)
	toast_label.visible = false
	toast_panel.add_child(toast_label)

	# Active hotbar item name label directly above hotbar
	hotbar_item_label = Label.new()
	hotbar_item_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hotbar_item_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hotbar_item_label.offset_top = -90
	hotbar_item_label.offset_bottom = -72
	hotbar_item_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hotbar_item_label.add_theme_font_size_override("font_size", 12)
	hotbar_item_label.add_theme_color_override("font_outline_color", UiThemeFactory.OUTLINE_DARK)
	hotbar_item_label.add_theme_constant_override("outline_size", 2)
	hotbar_item_label.visible = false
	hud_root.add_child(hotbar_item_label)

	# Bottom-center 9-slot Hotbar
	var hotbar_wrap: PanelContainer = PanelContainer.new()
	hotbar_wrap.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hotbar_wrap.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hotbar_wrap.offset_top = -68
	hotbar_wrap.offset_bottom = -12
	hotbar_wrap.add_theme_stylebox_override("panel", UiThemeFactory.make_card_style(Color(0.0, 0.78, 0.95, 0.72), 0.88, 10, 6))
	hud_root.add_child(hotbar_wrap)

	var center_bottom: HBoxContainer = HBoxContainer.new()
	center_bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	center_bottom.add_theme_constant_override("separation", 5)
	hotbar_wrap.add_child(center_bottom)

	slot_buttons.clear()
	for i in range(Inventory.HOTBAR_SIZE):
		var idx: int = i
		var btn: Button = _make_slot_button(Vector2(48, 46), str(i + 1))
		btn.pressed.connect(func() -> void: slot_selected.emit(idx))
		center_bottom.add_child(btn)
		slot_buttons.append(btn)

	# Interactive F3 debug panel
	debug_panel = PanelContainer.new()
	debug_panel.position = Vector2(12, 118)
	debug_panel.visible = false
	debug_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_card_style(Color(0.0, 0.76, 0.92, 0.78), 0.90, 8, 8))
	hud_root.add_child(debug_panel)

	var dbg_vbox: VBoxContainer = VBoxContainer.new()
	dbg_vbox.add_theme_constant_override("separation", 6)
	debug_panel.add_child(dbg_vbox)

	debug_label = Label.new()
	debug_label.visible = false # All telemetry moved beside top-right Minimap (no duplication)
	dbg_vbox.add_child(debug_label)

	var dbg_grid: GridContainer = GridContainer.new()
	dbg_grid.columns = 2
	dbg_grid.add_theme_constant_override("h_separation", 4)
	dbg_grid.add_theme_constant_override("v_separation", 4)
	dbg_vbox.add_child(dbg_grid)

	var dbg_buttons: Array[Array] = [
		["+ Slime", "spawn_enemy", "slime_voltaic"],
		["+ Espectro", "spawn_enemy", "cavern_wraith"],
		["+ Boss Raiz", "spawn_boss", "boss_ironroot_warden"],
		["+ Boss Golem", "spawn_boss", "boss_voltaic_golem"],
		["+ Boss Dama", "spawn_boss", "boss_abyssal_echo_lady"],
		["+ Boss Neo", "spawn_boss", "boss_neo_sovereign"],
		["Limpar Bixos", "clear_enemies", ""],
		["Dia / Noite", "toggle_time", ""],
		["Curar Tudo", "full_heal", ""],
		["+5 Núcleo", "add_core_points", "5"],
		["Kit Combate", "give_combat_kit", ""],
		["Kit Base Viva", "give_base_kit", ""],
		["Kit Classes", "give_classes_kit", ""],
		["Kit Marco 3", "give_endgame_kit", ""],
		["Números HUD", "toggle_hud_numbers", ""],
		["Foguete (G)", "toggle_rocket", ""],
		["Emenda X=0", "tp_seam", ""],
		["Próx. Bioma", "tp_next_biome", ""],
		["Céu", "tp_layer", "sky"],
		["Superfície", "tp_layer", "surface"],
		["Submundo", "tp_layer", "hell"],
		["Lua (0.16g)", "tp_layer", "moon"]
	]
	for spec in dbg_buttons:
		var lbl: String = str(spec[0])
		var act: String = str(spec[1])
		var arg: String = str(spec[2])
		var b: Button = Button.new()
		b.text = lbl
		b.custom_minimum_size = Vector2(98, 24)
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(func() -> void: debug_action_requested.emit(act, arg))
		dbg_grid.add_child(b)


func _wrap_bar_row(icon_key: String, bar: ProgressBar) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)

	var ic: TextureRect = TextureRect.new()
	ic.texture = _hud_icons.get(icon_key, null) as Texture2D
	ic.custom_minimum_size = Vector2(14, 14)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ic)
	row.add_child(bar)
	return row


func _build_slot_placeholders() -> void:
	_slot_placeholders = UiThemeFactory.build_slot_placeholders()


func _make_equip_slot_button(sz: Vector2 = Vector2(48, 48)) -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = sz
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	btn.expand_icon = true
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.clip_text = true
	btn.text = ""
	btn.add_theme_stylebox_override("normal", _slot_style_normal)
	btn.add_theme_stylebox_override("hover", _slot_style_hover)
	btn.add_theme_stylebox_override("pressed", _slot_style_selected)
	return btn


func _build_inventory_panel() -> void:
	# Screen-relative transparent container (MUST remain Control, NOT PanelContainer)
	inventory_panel = Control.new()
	inventory_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	inventory_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inventory_panel.visible = false
	hud_root.add_child(inventory_panel)

	# TOP-LEFT OF SCREEN: Card containing Inventory & Hotbar (9x4) + detail + contextual actions
	var inv_card: PanelContainer = PanelContainer.new()
	inv_card.anchor_left = 0.0
	inv_card.anchor_top = 0.0
	inv_card.offset_left = 12
	inv_card.offset_top = 104
	inv_card.add_theme_stylebox_override("panel", UiThemeFactory.make_card_style(Color(0.0, 0.78, 0.95, 0.72), 0.84, 10, 10))
	inventory_panel.add_child(inv_card)

	var top_left_box: VBoxContainer = VBoxContainer.new()
	top_left_box.custom_minimum_size = Vector2(446, 0)
	top_left_box.add_theme_constant_override("separation", 6)
	inv_card.add_child(top_left_box)

	var inv_hdr: HBoxContainer = HBoxContainer.new()
	inv_hdr.add_theme_constant_override("separation", 8)
	top_left_box.add_child(inv_hdr)

	var inv_title: Label = Label.new()
	inv_title.text = "INVENTÁRIO & HOTBAR"
	inv_title.add_theme_font_size_override("font_size", 12)
	inv_title.add_theme_color_override("font_color", Color(0.0, 0.92, 1.0))
	inv_title.add_theme_color_override("font_outline_color", UiThemeFactory.OUTLINE_DARK)
	inv_title.add_theme_constant_override("outline_size", 2)
	inv_hdr.add_child(inv_title)

	inv_count_label = Label.new()
	inv_count_label.text = "0/36"
	inv_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inv_count_label.add_theme_font_size_override("font_size", 11)
	inv_count_label.add_theme_color_override("font_color", Color(0.65, 0.82, 0.96))
	inv_hdr.add_child(inv_count_label)

	var inv_hint: Label = Label.new()
	inv_hint.text = "[Tab] Fechar"
	inv_hint.add_theme_font_size_override("font_size", 10)
	inv_hint.add_theme_color_override("font_color", Color(0.54, 0.66, 0.82))
	inv_hdr.add_child(inv_hint)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 9
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	top_left_box.add_child(grid)

	inv_slot_buttons.clear()
	for i in range(Inventory.TOTAL_SLOTS):
		var idx: int = i
		var key_hint: String = str(i + 1) if i < Inventory.HOTBAR_SIZE else ""
		var btn: Button = _make_slot_button(Vector2(46, 46), key_hint)
		btn.gui_input.connect(func(ev: InputEvent) -> void: _on_inventory_slot_gui_input(idx, ev))
		btn.mouse_entered.connect(func() -> void: _on_inventory_slot_hovered(idx))
		btn.mouse_exited.connect(func() -> void: _on_inventory_slot_unhovered(idx))
		grid.add_child(btn)
		inv_slot_buttons.append(btn)

	# Detail banner + Trash slot (1 recoverable slot, overwritten when trashing another item)
	var detail_row: HBoxContainer = HBoxContainer.new()
	detail_row.add_theme_constant_override("separation", 6)
	top_left_box.add_child(detail_row)

	var detail_box: PanelContainer = PanelContainer.new()
	detail_box.custom_minimum_size = Vector2(394, 46)
	detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_box.add_theme_stylebox_override("panel", _make_style(Color(0.035, 0.047, 0.09, 0.88), Color(0.18, 0.30, 0.46, 0.72), 6, 1, 7))
	detail_row.add_child(detail_box)

	inv_detail_label = Label.new()
	inv_detail_label.text = "Arraste ou clique para mover • Botão Dir.: pegar 1+ • Delete: lixeira."
	inv_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inv_detail_label.clip_text = true
	inv_detail_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inv_detail_label.add_theme_font_size_override("font_size", 11)
	inv_detail_label.add_theme_color_override("font_color", Color(0.86, 0.92, 0.98))
	detail_box.add_child(inv_detail_label)

	trash_slot_btn = _make_slot_button(Vector2(46, 46), "")
	trash_slot_btn.tooltip_text = "Lixeira (arraste um item ou aperte Delete). O item anterior é destruído ao colocar outro."
	trash_slot_btn.add_theme_stylebox_override("normal", UiThemeFactory.make_slot_style(Color(0.14, 0.05, 0.07, 0.92), Color(0.88, 0.25, 0.34, 0.85), 1, 6, 5))
	trash_slot_btn.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				_drag_active = false
				inv_trash_click_requested.emit()
	)
	detail_row.add_child(trash_slot_btn)

	# Base Quick Stack & NPC actions (contextual, just below inventory)
	base_actions_row = HBoxContainer.new()
	base_actions_row.add_theme_constant_override("separation", 6)
	top_left_box.add_child(base_actions_row)

	quick_stack_btn = Button.new()
	quick_stack_btn.text = "Quick Stack"
	quick_stack_btn.add_theme_font_size_override("font_size", 11)
	quick_stack_btn.pressed.connect(func() -> void: quick_stack_requested.emit())
	base_actions_row.add_child(quick_stack_btn)

	take_chest_btn = Button.new()
	take_chest_btn.text = "Retirar do Baú"
	take_chest_btn.add_theme_font_size_override("font_size", 11)
	take_chest_btn.pressed.connect(func() -> void: take_chest_requested.emit())
	base_actions_row.add_child(take_chest_btn)

	npc_btn_1 = Button.new()
	npc_btn_1.add_theme_font_size_override("font_size", 11)
	npc_btn_1.pressed.connect(func() -> void: _on_npc_btn_pressed(1))
	base_actions_row.add_child(npc_btn_1)

	npc_btn_2 = Button.new()
	npc_btn_2.add_theme_font_size_override("font_size", 11)
	npc_btn_2.pressed.connect(func() -> void: _on_npc_btn_pressed(2))
	base_actions_row.add_child(npc_btn_2)

	# BOTTOM-LEFT OF SCREEN: Available Crafting (anchored relative to viewport)
	var craft_card: PanelContainer = PanelContainer.new()
	craft_card.anchor_left = 0.0
	craft_card.anchor_top = 0.60
	craft_card.anchor_right = 0.37
	craft_card.anchor_bottom = 0.91
	craft_card.offset_left = 12
	craft_card.offset_bottom = -8
	craft_card.add_theme_stylebox_override("panel", UiThemeFactory.make_card_style(Color(1.0, 0.72, 0.18, 0.75), 0.86, 10, 10))
	inventory_panel.add_child(craft_card)

	var craft_vb: VBoxContainer = VBoxContainer.new()
	craft_vb.add_theme_constant_override("separation", 6)
	craft_card.add_child(craft_vb)

	var craft_hdr: HBoxContainer = HBoxContainer.new()
	craft_hdr.add_theme_constant_override("separation", 8)
	craft_vb.add_child(craft_hdr)

	craft_title_label = Label.new()
	craft_title_label.text = "CRAFTING (0 prontos)"
	craft_title_label.add_theme_font_size_override("font_size", 12)
	craft_title_label.add_theme_color_override("font_color", Color(1.0, 0.80, 0.28))
	craft_hdr.add_child(craft_title_label)

	stations_label = Label.new()
	stations_label.text = "Estações: Mão"
	stations_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stations_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stations_label.add_theme_font_size_override("font_size", 11)
	stations_label.add_theme_color_override("font_color", Color(0.65, 0.94, 0.78))
	craft_hdr.add_child(stations_label)

	craft_filter_btn = Button.new()
	craft_filter_btn.text = "Filtro: Todos"
	craft_filter_btn.add_theme_font_size_override("font_size", 10)
	craft_filter_btn.pressed.connect(func() -> void: toggle_craft_filter())
	craft_hdr.add_child(craft_filter_btn)

	var craft_scroll: ScrollContainer = ScrollContainer.new()
	craft_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	craft_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	craft_vb.add_child(craft_scroll)

	craft_list = VBoxContainer.new()
	craft_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	craft_list.add_theme_constant_override("separation", 4)
	craft_scroll.add_child(craft_list)

	# RIGHT SIDE OF SCREEN: Equipment directly BELOW the top-right Minimap (visible ONLY with inventory)
	var right_equip_col: VBoxContainer = VBoxContainer.new()
	right_equip_col.anchor_left = 1.0
	right_equip_col.anchor_right = 1.0
	right_equip_col.anchor_top = 0.0
	right_equip_col.anchor_bottom = 0.88
	right_equip_col.offset_top = 166
	right_equip_col.offset_right = -12
	right_equip_col.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right_equip_col.alignment = BoxContainer.ALIGNMENT_BEGIN
	right_equip_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_equip_col.add_theme_constant_override("separation", 8)
	inventory_panel.add_child(right_equip_col)

	var armor_card: PanelContainer = PanelContainer.new()
	armor_card.add_theme_stylebox_override("panel", UiThemeFactory.make_card_style(Color(0.0, 0.85, 1.0, 0.75), 0.86, 10, 8))
	right_equip_col.add_child(armor_card)

	var armor_vb: VBoxContainer = VBoxContainer.new()
	armor_vb.add_theme_constant_override("separation", 5)
	armor_card.add_child(armor_vb)

	var armor_title: Label = Label.new()
	armor_title.text = "ARMADURA"
	armor_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	armor_title.add_theme_font_size_override("font_size", 10)
	armor_title.add_theme_color_override("font_color", Color(0.0, 0.92, 1.0))
	armor_title.add_theme_color_override("font_outline_color", UiThemeFactory.OUTLINE_DARK)
	armor_title.add_theme_constant_override("outline_size", 2)
	armor_vb.add_child(armor_title)

	for sk in ["head", "body", "legs"]:
		var slot_key: String = sk
		var eb: Button = _make_equip_slot_button(Vector2(48, 48))
		eb.pressed.connect(func() -> void: unequip_requested.emit(slot_key))
		var row_align: HBoxContainer = HBoxContainer.new()
		row_align.alignment = BoxContainer.ALIGNMENT_CENTER
		row_align.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_align.add_child(eb)
		armor_vb.add_child(row_align)
		equip_buttons[slot_key] = eb

	equip_stats_label = Label.new()
	equip_stats_label.text = "DEF 0"
	equip_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	equip_stats_label.add_theme_font_size_override("font_size", 11)
	equip_stats_label.add_theme_color_override("font_color", Color(0.70, 0.92, 1.0))
	equip_stats_label.add_theme_color_override("font_outline_color", UiThemeFactory.OUTLINE_DARK)
	equip_stats_label.add_theme_constant_override("outline_size", 2)
	armor_vb.add_child(equip_stats_label)

	var acc_card: PanelContainer = PanelContainer.new()
	acc_card.add_theme_stylebox_override("panel", UiThemeFactory.make_card_style(Color(0.70, 0.53, 1.0, 0.78), 0.86, 10, 8))
	right_equip_col.add_child(acc_card)

	var acc_vb: VBoxContainer = VBoxContainer.new()
	acc_vb.add_theme_constant_override("separation", 5)
	acc_card.add_child(acc_vb)

	var acc_title: Label = Label.new()
	acc_title.text = "ACESSÓRIOS"
	acc_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	acc_title.add_theme_font_size_override("font_size", 10)
	acc_title.add_theme_color_override("font_color", Color(0.84, 0.58, 1.0))
	acc_title.add_theme_color_override("font_outline_color", UiThemeFactory.OUTLINE_DARK)
	acc_title.add_theme_constant_override("outline_size", 2)
	acc_vb.add_child(acc_title)

	for ak in ["acc_1", "acc_2", "acc_3", "acc_4", "acc_5"]:
		var acc_key: String = ak
		var ab: Button = _make_equip_slot_button(Vector2(46, 46))
		ab.pressed.connect(func() -> void: unequip_requested.emit(acc_key))
		var row_align: HBoxContainer = HBoxContainer.new()
		row_align.alignment = BoxContainer.ALIGNMENT_CENTER
		row_align.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_align.add_child(ab)
		acc_vb.add_child(row_align)
		equip_buttons[acc_key] = ab

	_inv_ui_cards.clear()
	_inv_ui_cards.append(inv_card)
	_inv_ui_cards.append(craft_card)
	_inv_ui_cards.append(armor_card)
	_inv_ui_cards.append(acc_card)
	if top_right_actions != null:
		_inv_ui_cards.append(top_right_actions)


func _build_cursor_preview() -> void:
	cursor_preview = Control.new()
	cursor_preview.z_index = 100
	cursor_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cursor_preview.visible = false
	hud_root.add_child(cursor_preview)

	_cursor_icon_rect = TextureRect.new()
	_cursor_icon_rect.custom_minimum_size = Vector2(32, 32)
	_cursor_icon_rect.size = Vector2(32, 32)
	_cursor_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cursor_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cursor_icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_cursor_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cursor_preview.add_child(_cursor_icon_rect)

	_cursor_count_label = Label.new()
	_cursor_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor_count_label.position = Vector2(14, 18)
	_cursor_count_label.add_theme_font_size_override("font_size", 11)
	_cursor_count_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	_cursor_count_label.add_theme_color_override("font_outline_color", UiThemeFactory.OUTLINE_DARK)
	_cursor_count_label.add_theme_constant_override("outline_size", 2)
	cursor_preview.add_child(_cursor_count_label)


func _is_point_over_inventory_ui(mp: Vector2) -> bool:
	for ctrl in _inv_ui_cards:
		if ctrl != null and ctrl.visible and ctrl.get_global_rect().has_point(mp):
			return true
	if attributes_panel != null and attributes_panel.visible and attributes_panel.get_global_rect().has_point(mp):
		return true
	if settings_panel != null and settings_panel.visible and settings_panel.get_global_rect().has_point(mp):
		return true
	if cosmetic_panel != null and cosmetic_panel.visible and cosmetic_panel.get_global_rect().has_point(mp):
		return true
	if debug_panel != null and debug_panel.visible and debug_panel.get_global_rect().has_point(mp):
		return true
	return false


func _input(event: InputEvent) -> void:
	if not is_inventory_open():
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			var mp: Vector2 = hud_root.get_viewport().get_mouse_position()
			if not mb.pressed and _drag_active:
				_drag_active = false
				var target_idx: int = -1
				for i in range(inv_slot_buttons.size()):
					if inv_slot_buttons[i].get_global_rect().has_point(mp):
						target_idx = i
						break
				if target_idx >= 0 and target_idx != _drag_origin_slot:
					inv_left_click_requested.emit(target_idx)
				elif trash_slot_btn != null and trash_slot_btn.get_global_rect().has_point(mp):
					inv_trash_click_requested.emit()
				elif not _is_point_over_inventory_ui(mp):
					drop_cursor_requested.emit()
			elif mb.pressed and _last_player_ref != null and _last_player_ref.inventory.has_cursor_item():
				if not _is_point_over_inventory_ui(mp):
					drop_cursor_requested.emit()


func handle_delete_key() -> void:
	if not is_inventory_open():
		return
	if _last_player_ref != null and _last_player_ref.inventory.has_cursor_item():
		inv_trash_click_requested.emit()
	elif _hovered_inv_slot >= 0:
		inv_trash_slot_requested.emit(_hovered_inv_slot)


func _build_attributes_panel() -> void:
	attributes_panel = PanelContainer.new()
	attributes_panel.set_anchors_preset(Control.PRESET_CENTER)
	attributes_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	attributes_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	attributes_panel.custom_minimum_size = Vector2(410, 0)
	attributes_panel.visible = false
	attributes_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_card_style(Color(1.0, 0.72, 0.20, 0.90), 0.96, 12, 18))
	hud_root.add_child(attributes_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	attributes_panel.add_child(vb)

	var title: Label = Label.new()
	title.text = "ATRIBUTOS DO PERSONAGEM"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(1.0, 0.80, 0.28))
	vb.add_child(title)

	vb.add_child(HSeparator.new())

	core_points_label = Label.new()
	core_points_label.text = "Pontos de Núcleo: 0"
	core_points_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	core_points_label.add_theme_font_size_override("font_size", 12)
	core_points_label.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0))
	vb.add_child(core_points_label)

	attr_buttons.clear()
	var idx_row: int = 0
	for attr_key in ["VIT", "VIG", "FOR", "DES", "INT", "ESP"]:
		var k_str: String = attr_key
		var row_bg_col: Color = Color(0.06, 0.08, 0.14, 0.82) if (idx_row % 2 == 0) else Color(0.08, 0.11, 0.18, 0.82)
		var row_wrap: PanelContainer = PanelContainer.new()
		row_wrap.add_theme_stylebox_override("panel", _make_style(row_bg_col, Color(0.18, 0.28, 0.42, 0.45), 6, 1, 6))
		vb.add_child(row_wrap)

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row_wrap.add_child(row)

		var desc_lbl: Label = Label.new()
		desc_lbl.text = str(ATTR_META.get(k_str, k_str))
		desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc_lbl.add_theme_font_size_override("font_size", 11)
		desc_lbl.add_theme_color_override("font_color", Color(0.86, 0.91, 0.98))
		row.add_child(desc_lbl)

		var abtn: Button = Button.new()
		abtn.custom_minimum_size = Vector2(102, 28)
		abtn.add_theme_font_size_override("font_size", 11)
		abtn.pressed.connect(func() -> void: spend_attr_requested.emit(k_str))
		row.add_child(abtn)
		attr_buttons[k_str] = abtn
		idx_row += 1

	var close_btn: Button = Button.new()
	close_btn.text = "Fechar [C]"
	close_btn.pressed.connect(func() -> void: attributes_panel.visible = false)
	vb.add_child(close_btn)


func _make_slot_button(sz: Vector2 = Vector2(46, 44), key_hint: String = "") -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = sz
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	btn.expand_icon = true
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.clip_text = true
	btn.text = ""
	btn.add_theme_font_size_override("font_size", 10)
	btn.add_theme_stylebox_override("normal", _slot_style_normal)
	btn.add_theme_stylebox_override("hover", _slot_style_hover)
	btn.add_theme_stylebox_override("pressed", _slot_style_selected)

	var key_lbl: Label = Label.new()
	key_lbl.name = "KeyLabel"
	key_lbl.text = key_hint
	key_lbl.visible = not key_hint.is_empty()
	key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_lbl.set_anchors_preset(Control.PRESET_TOP_LEFT)
	key_lbl.offset_left = 4
	key_lbl.offset_top = 2
	key_lbl.add_theme_font_size_override("font_size", 9)
	key_lbl.add_theme_color_override("font_color", Color(0.70, 0.82, 0.96, 0.88))
	key_lbl.add_theme_color_override("font_outline_color", UiThemeFactory.OUTLINE_DARK)
	key_lbl.add_theme_constant_override("outline_size", 2)
	btn.add_child(key_lbl)

	var cnt_lbl: Label = Label.new()
	cnt_lbl.name = "CountLabel"
	cnt_lbl.text = ""
	cnt_lbl.visible = false
	cnt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cnt_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cnt_lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	cnt_lbl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	cnt_lbl.offset_right = -4
	cnt_lbl.offset_bottom = -2
	cnt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cnt_lbl.add_theme_font_size_override("font_size", 10)
	cnt_lbl.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	cnt_lbl.add_theme_color_override("font_outline_color", UiThemeFactory.OUTLINE_DARK)
	cnt_lbl.add_theme_constant_override("outline_size", 2)
	btn.add_child(cnt_lbl)

	return btn


func _set_slot_count_badge(btn: Button, cnt: int) -> void:
	var cnt_lbl: Label = btn.get_node_or_null("CountLabel") as Label
	if cnt_lbl == null:
		return
	if cnt > 1:
		cnt_lbl.text = str(cnt)
		cnt_lbl.visible = true
	else:
		cnt_lbl.text = ""
		cnt_lbl.visible = false


func _apply_slot_style(btn: Button, is_selected: bool, is_hotbar: bool, item_tier: int) -> void:
	var base_st: StyleBoxFlat
	if is_selected:
		base_st = _slot_style_selected
	elif item_tier >= 0 and _slot_tier_styles.has(mini(item_tier, 4)):
		base_st = _slot_tier_styles[mini(item_tier, 4)] as StyleBoxFlat
	elif is_hotbar:
		base_st = _slot_style_hotbar
	else:
		base_st = _slot_style_normal
	btn.add_theme_stylebox_override("normal", base_st)
	btn.modulate = Color.WHITE


func _make_bar(fill_col: Color) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(200, 14)
	bar.show_percentage = false
	var styles: Dictionary = UiThemeFactory.make_bar_styles(fill_col)
	bar.add_theme_stylebox_override("background", styles["background"] as StyleBoxFlat)
	bar.add_theme_stylebox_override("fill", styles["fill"] as StyleBoxFlat)
	return bar


func _attach_bar_label(bar: ProgressBar) -> Label:
	var lbl: Label = Label.new()
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	lbl.add_theme_color_override("font_outline_color", UiThemeFactory.OUTLINE_DARK)
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.visible = show_resource_numbers
	bar.add_child(lbl)
	return lbl


func set_show_resource_numbers(enabled: bool) -> void:
	show_resource_numbers = enabled
	for lbl in [hp_value_label, stamina_value_label, energy_value_label]:
		if lbl != null:
			lbl.visible = enabled


func show_menu(msg: String = "") -> void:
	menu_root.visible = true
	hud_root.visible = false
	inventory_panel.visible = false
	if top_right_actions != null:
		top_right_actions.visible = false
	if attributes_panel != null:
		attributes_panel.visible = false
	if settings_panel != null:
		settings_panel.visible = false
	if cosmetic_panel != null:
		cosmetic_panel.visible = false
	if touch_root != null:
		touch_root.visible = false
	debug_panel.visible = false
	_selected_inv_slot = -1
	_hovered_inv_slot = -1
	status_label.text = msg
	if continue_btn != null:
		continue_btn.visible = SaveManager.has_save("world_1")
	if continue_exp_btn != null:
		continue_exp_btn.visible = SaveManager.has_save("world_exp_1")


func show_hud() -> void:
	menu_root.visible = false
	hud_root.visible = true
	inventory_panel.visible = false
	if is_inside_tree() and get_viewport() != null:
		get_viewport().gui_release_focus()
	if top_right_actions != null:
		top_right_actions.visible = false
	if attributes_panel != null:
		attributes_panel.visible = false
	if settings_panel != null:
		settings_panel.visible = false
	if cosmetic_panel != null:
		cosmetic_panel.visible = false
	debug_panel.visible = debug_visible
	_update_touch_visibility()
	_selected_inv_slot = -1
	_hovered_inv_slot = -1
	_last_inv_revision = -1
	_last_core_points = -1
	status_label.text = ""


func is_inventory_open() -> bool:
	return hud_root.visible and inventory_panel.visible


func is_any_modal_open() -> bool:
	if not hud_root.visible:
		return false
	return inventory_panel.visible or (expanded_map_panel != null and expanded_map_panel.visible) or (attributes_panel != null and attributes_panel.visible) or (settings_panel != null and settings_panel.visible) or (cosmetic_panel != null and cosmetic_panel.visible)


func toggle_expanded_map() -> void:
	if not hud_root.visible or expanded_map_panel == null:
		return
	var next_vis: bool = not expanded_map_panel.visible
	if next_vis and inventory_panel.visible:
		close_inventory()
	expanded_map_panel.visible = next_vis
	if expanded_map_panel.visible:
		expanded_map_ctrl.center_on_player()
		expanded_map_ctrl.queue_redraw()


func toggle_inventory() -> void:
	if not hud_root.visible:
		return
	inventory_panel.visible = not inventory_panel.visible
	if top_right_actions != null:
		top_right_actions.visible = inventory_panel.visible
	if not inventory_panel.visible:
		_drag_active = false
		_rmb_hold_slot = -1
		if cursor_preview != null:
			cursor_preview.visible = false
		return_cursor_requested.emit()
		if attributes_panel != null:
			attributes_panel.visible = false
		if settings_panel != null:
			settings_panel.visible = false
		if cosmetic_panel != null:
			cosmetic_panel.visible = false
	_selected_inv_slot = -1
	_hovered_inv_slot = -1
	_last_inv_revision = -1
	_last_core_points = -1


func close_inventory() -> void:
	var was_open: bool = inventory_panel.visible
	inventory_panel.visible = false
	_drag_active = false
	_rmb_hold_slot = -1
	if cursor_preview != null:
		cursor_preview.visible = false
	if was_open:
		return_cursor_requested.emit()
	if top_right_actions != null:
		top_right_actions.visible = false
	if attributes_panel != null:
		attributes_panel.visible = false
	if settings_panel != null:
		settings_panel.visible = false
	if cosmetic_panel != null:
		cosmetic_panel.visible = false
	if expanded_map_panel != null:
		expanded_map_panel.visible = false
	_selected_inv_slot = -1
	_hovered_inv_slot = -1


func toggle_attributes() -> void:
	if not hud_root.visible or attributes_panel == null:
		return
	attributes_panel.visible = not attributes_panel.visible
	if attributes_panel.visible:
		if settings_panel != null:
			settings_panel.visible = false
		if cosmetic_panel != null:
			cosmetic_panel.visible = false
		if _last_player_ref != null:
			_refresh_attributes(_last_player_ref)


func toggle_craft_filter() -> void:
	craft_only_ready = not craft_only_ready
	if craft_filter_btn != null:
		craft_filter_btn.text = "Filtro: Prontos" if craft_only_ready else "Filtro: Todos"
	_last_inv_revision = -1
	if _last_player_ref != null and _last_data_ref != null:
		var stations: Dictionary = CraftingSystem.get_nearby_stations(_last_player_ref.pos, _last_chunk_mgr_ref, _last_data_ref)
		_refresh_crafting_list(_last_player_ref, _last_chunk_mgr_ref, _last_data_ref, stations)


func toggle_debug() -> void:
	debug_visible = not debug_visible
	debug_panel.visible = debug_visible
	if fps_badge != null:
		fps_badge.visible = debug_visible


func is_pointer_over_debug() -> bool:
	if not hud_root.visible:
		return false
	var mp: Vector2 = hud_root.get_viewport().get_mouse_position()
	if debug_panel.visible and debug_panel.get_global_rect().has_point(mp):
		return true
	if attributes_panel != null and attributes_panel.visible and attributes_panel.get_global_rect().has_point(mp):
		return true
	if settings_panel != null and settings_panel.visible and settings_panel.get_global_rect().has_point(mp):
		return true
	if cosmetic_panel != null and cosmetic_panel.visible and cosmetic_panel.get_global_rect().has_point(mp):
		return true
	return false


func toggle_settings() -> void:
	if not hud_root.visible or settings_panel == null:
		return
	settings_panel.visible = not settings_panel.visible
	if settings_panel.visible:
		if attributes_panel != null:
			attributes_panel.visible = false
		if cosmetic_panel != null:
			cosmetic_panel.visible = false
		_refresh_settings_ui()


func _build_settings_panel() -> void:
	settings_panel = PanelContainer.new()
	settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	settings_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	settings_panel.custom_minimum_size = Vector2(370, 0)
	settings_panel.visible = false
	settings_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_card_style(Color(0.0, 0.78, 0.95, 0.90), 0.96, 12, 18))
	hud_root.add_child(settings_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	settings_panel.add_child(vb)

	var title: Label = Label.new()
	title.text = "CONFIGURAÇÕES"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(0.0, 0.92, 1.0))
	vb.add_child(title)

	vb.add_child(HSeparator.new())

	cfg_numbers_check = CheckBox.new()
	cfg_numbers_check.text = "Números de HP / Stamina / Energia"
	cfg_numbers_check.toggled.connect(func(on: bool) -> void:
		set_show_resource_numbers(on)
		if settings_mgr != null:
			settings_mgr.show_resource_numbers = on
		settings_changed.emit()
	)
	vb.add_child(cfg_numbers_check)

	cfg_shake_check = CheckBox.new()
	cfg_shake_check.text = "Screen Shake nos Impactos"
	cfg_shake_check.toggled.connect(func(on: bool) -> void:
		if settings_mgr != null:
			settings_mgr.screen_shake = on
		settings_changed.emit()
	)
	vb.add_child(cfg_shake_check)

	cfg_combat_numbers_check = CheckBox.new()
	cfg_combat_numbers_check.text = "Números de Dano/Cura"
	cfg_combat_numbers_check.toggled.connect(func(on: bool) -> void:
		if settings_mgr != null:
			settings_mgr.show_combat_numbers = on
		settings_changed.emit()
	)
	vb.add_child(cfg_combat_numbers_check)

	cfg_pause_sp_check = CheckBox.new()
	cfg_pause_sp_check.text = "Pausar jogo ao abrir Config (Solo)"
	cfg_pause_sp_check.toggled.connect(func(on: bool) -> void:
		if settings_mgr != null:
			settings_mgr.pause_on_settings_sp = on
		settings_changed.emit()
	)
	vb.add_child(cfg_pause_sp_check)

	cfg_touch_btn = Button.new()
	cfg_touch_btn.pressed.connect(func() -> void:
		if settings_mgr == null:
			return
		if settings_mgr.touch_controls_mode == "auto":
			settings_mgr.touch_controls_mode = "on"
		elif settings_mgr.touch_controls_mode == "on":
			settings_mgr.touch_controls_mode = "off"
		else:
			settings_mgr.touch_controls_mode = "auto"
		_refresh_settings_ui()
		_update_touch_visibility()
		settings_changed.emit()
	)
	vb.add_child(cfg_touch_btn)

	cfg_vol_btn = Button.new()
	cfg_vol_btn.pressed.connect(func() -> void:
		if settings_mgr == null:
			return
		if settings_mgr.master_volume > 0.85:
			settings_mgr.master_volume = 0.0
		elif settings_mgr.master_volume < 0.1:
			settings_mgr.master_volume = 0.5
		elif settings_mgr.master_volume < 0.6:
			settings_mgr.master_volume = 0.8
		else:
			settings_mgr.master_volume = 1.0
		_refresh_settings_ui()
		settings_changed.emit()
	)
	vb.add_child(cfg_vol_btn)

	room_code_label = Label.new()
	room_code_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	room_code_label.add_theme_font_size_override("font_size", 11)
	room_code_label.add_theme_color_override("font_color", Color(0.65, 0.90, 1.0))
	vb.add_child(room_code_label)

	var close_btn: Button = Button.new()
	close_btn.text = "Fechar"
	close_btn.pressed.connect(func() -> void: settings_panel.visible = false)
	vb.add_child(close_btn)
	_refresh_settings_ui()


func _refresh_settings_ui() -> void:
	if settings_mgr == null:
		return
	if cfg_numbers_check != null:
		cfg_numbers_check.set_pressed_no_signal(settings_mgr.show_resource_numbers)
	if cfg_shake_check != null:
		cfg_shake_check.set_pressed_no_signal(settings_mgr.screen_shake)
	if cfg_combat_numbers_check != null:
		cfg_combat_numbers_check.set_pressed_no_signal(settings_mgr.show_combat_numbers)
	if cfg_pause_sp_check != null:
		cfg_pause_sp_check.set_pressed_no_signal(settings_mgr.pause_on_settings_sp)
	if cfg_touch_btn != null:
		var lbl_map: Dictionary = {"auto": "Automático", "on": "Ligado", "off": "Desligado"}
		cfg_touch_btn.text = "Controles Touch: " + str(lbl_map.get(settings_mgr.touch_controls_mode, "Auto"))
	if cfg_vol_btn != null:
		cfg_vol_btn.text = "Volume SFX: %d%%" % int(roundf(settings_mgr.master_volume * 100.0))
	if room_code_label != null:
		var p_port: int = _parse_port()
		var r_code: String = LobbyService.encode_room_code("127.0.0.1", p_port)
		var p2p_tag: String = "Steam P2P" if LobbyService.is_steam_available() else "ENet Direct"
		room_code_label.text = "Rede: %s | Sala: %s" % [p2p_tag, r_code]


func toggle_cosmetics() -> void:
	if not hud_root.visible or cosmetic_panel == null:
		return
	cosmetic_panel.visible = not cosmetic_panel.visible
	if cosmetic_panel.visible:
		if attributes_panel != null:
			attributes_panel.visible = false
		if settings_panel != null:
			settings_panel.visible = false
		_refresh_cosmetic_ui()


func _build_cosmetic_panel() -> void:
	cosmetic_panel = PanelContainer.new()
	cosmetic_panel.set_anchors_preset(Control.PRESET_CENTER)
	cosmetic_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	cosmetic_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	cosmetic_panel.custom_minimum_size = Vector2(420, 0)
	cosmetic_panel.visible = false
	cosmetic_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_card_style(Color(0.68, 0.28, 1.0, 0.90), 0.96, 12, 18))
	hud_root.add_child(cosmetic_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	cosmetic_panel.add_child(vb)

	var title: Label = Label.new()
	title.text = "LOJA COSMÉTICA (ZERO PAY-TO-WIN)"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color(0.85, 0.55, 1.0))
	vb.add_child(title)

	vb.add_child(HSeparator.new())

	cosmetic_shards_label = Label.new()
	cosmetic_shards_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cosmetic_shards_label.add_theme_font_size_override("font_size", 12)
	vb.add_child(cosmetic_shards_label)

	cosmetic_list = VBoxContainer.new()
	cosmetic_list.add_theme_constant_override("separation", 6)
	vb.add_child(cosmetic_list)

	var close_btn: Button = Button.new()
	close_btn.text = "Fechar"
	close_btn.pressed.connect(func() -> void: cosmetic_panel.visible = false)
	vb.add_child(close_btn)


func _refresh_cosmetic_ui() -> void:
	if cosmetic_list == null or cosmetic_store == null or settings_mgr == null:
		return
	cosmetic_shards_label.text = "Fragmentos Cosméticos: %d (100%% visual, 0 atributos)" % settings_mgr.cosmetic_shards
	for ch in cosmetic_list.get_children():
		cosmetic_list.remove_child(ch)
		ch.queue_free()
	for c_val in cosmetic_store.cosmetics:
		var c: Dictionary = c_val
		var cid: String = str(c.get("id", ""))
		var slot: String = str(c.get("slot", ""))
		var cost: int = int(c.get("cost", 0))
		var unlocked: bool = cosmetic_store.is_unlocked(cid, settings_mgr)
		var equipped: bool = str(settings_mgr.equipped_cosmetics.get(slot, "")) == cid
		var btn: Button = Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 11)
		if unlocked:
			btn.text = "%s (%s) — %s" % [str(c.get("name", cid)), slot, "EQUIPADO [Desequipar]" if equipped else "Equipar"]
			if equipped:
				btn.add_theme_stylebox_override("normal", _craft_ready_normal)
			btn.pressed.connect(func() -> void:
				cosmetic_store.toggle_equip(cid, settings_mgr)
				settings_changed.emit()
				_refresh_cosmetic_ui()
			)
		else:
			btn.text = "%s (%s) — Desbloquear (%d Fragmentos)" % [str(c.get("name", cid)), slot, cost]
			btn.disabled = settings_mgr.cosmetic_shards < cost
			btn.pressed.connect(func() -> void:
				if cosmetic_store.unlock(cid, settings_mgr):
					cosmetic_store.toggle_equip(cid, settings_mgr)
					settings_changed.emit()
					_refresh_cosmetic_ui()
			)
		btn.tooltip_text = str(c.get("description", ""))
		cosmetic_list.add_child(btn)


func _build_touch_controls() -> void:
	touch_root = Control.new()
	touch_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	touch_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_root.visible = false
	hud_root.add_child(touch_root)

	var dpad: GridContainer = GridContainer.new()
	dpad.columns = 3
	dpad.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	dpad.offset_left = 18
	dpad.offset_top = -170
	dpad.offset_right = 190
	dpad.offset_bottom = -20
	dpad.add_theme_constant_override("h_separation", 6)
	dpad.add_theme_constant_override("v_separation", 6)
	touch_root.add_child(dpad)

	dpad.add_child(Control.new())
	_add_touch_hold_btn(dpad, "↑", "up")
	dpad.add_child(Control.new())
	_add_touch_hold_btn(dpad, "←", "left")
	_add_touch_hold_btn(dpad, "↓", "down")
	_add_touch_hold_btn(dpad, "→", "right")

	var acts: GridContainer = GridContainer.new()
	acts.columns = 2
	acts.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	acts.offset_left = -196
	acts.offset_top = -140
	acts.offset_right = -18
	acts.offset_bottom = -20
	acts.add_theme_constant_override("h_separation", 8)
	acts.add_theme_constant_override("v_separation", 8)
	touch_root.add_child(acts)

	_add_touch_hold_btn(acts, "Atacar", "attack")
	_add_touch_edge_btn(acts, "Pular", "jump_edge")
	_add_touch_edge_btn(acts, "Esquiva", "dodge_edge")
	_add_touch_edge_btn(acts, "Parry", "parry_edge")


func _add_touch_hold_btn(parent: Control, label: String, key: String) -> void:
	var b: Button = Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(52, 44)
	b.modulate = Color(1, 1, 1, 0.72)
	b.button_down.connect(func() -> void: touch_state[key] = true)
	b.button_up.connect(func() -> void: touch_state[key] = false)
	parent.add_child(b)


func _add_touch_edge_btn(parent: Control, label: String, key: String) -> void:
	var b: Button = Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(78, 44)
	b.modulate = Color(1, 1, 1, 0.78)
	b.pressed.connect(func() -> void: touch_state[key] = true)
	parent.add_child(b)


func _update_touch_visibility() -> void:
	if touch_root == null:
		return
	var mode: String = settings_mgr.touch_controls_mode if settings_mgr != null else "auto"
	var show_t: bool = hud_root.visible and ((mode == "on") or (mode == "auto" and DisplayServer.is_touchscreen_available()))
	touch_root.visible = show_t


func apply_touch_to_input(inp: InputState) -> bool:
	if touch_root == null or not touch_root.visible:
		touch_state["jump_edge"] = false
		touch_state["dodge_edge"] = false
		touch_state["parry_edge"] = false
		return false
	if bool(touch_state["left"]):
		inp.move_x -= 1.0
	if bool(touch_state["right"]):
		inp.move_x += 1.0
	if bool(touch_state["up"]):
		inp.move_y -= 1.0
	if bool(touch_state["down"]):
		inp.move_y += 1.0
	inp.move_x = clampf(inp.move_x, -1.0, 1.0)
	inp.move_y = clampf(inp.move_y, -1.0, 1.0)
	if bool(touch_state["attack"]):
		inp.primary_held = true
	if bool(touch_state["jump_edge"]):
		inp.jump_pressed = true
		touch_state["jump_edge"] = false
	if bool(touch_state["dodge_edge"]):
		inp.dodge_pressed = true
		touch_state["dodge_edge"] = false
	var parry_now: bool = bool(touch_state["parry_edge"])
	touch_state["parry_edge"] = false
	return parry_now


func _is_flat_world_checked() -> bool:
	return flat_world_check != null and flat_world_check.visible and flat_world_check.button_pressed


func _get_selected_world_type() -> String:
	if world_type_option == null:
		return "standard"
	var idx: int = world_type_option.selected
	if idx < 0:
		return "standard"
	var meta: Variant = world_type_option.get_item_metadata(idx)
	if meta != null and EnemyManager.WORLD_TYPE_DAMAGE_MULT.has(str(meta)):
		return str(meta)
	return "standard"


func show_toast(msg: String) -> void:
	if msg.is_empty():
		return
	toast_label.text = msg
	toast_label.modulate.a = 1.0
	toast_label.visible = true
	if toast_panel != null:
		toast_panel.modulate.a = 1.0
		toast_panel.visible = true
	_toast_timer = 2.2


func _on_inventory_slot_gui_input(idx: int, ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton):
		return
	var mb: InputEventMouseButton = ev as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		var has_cur: bool = _last_player_ref != null and _last_player_ref.inventory.has_cursor_item()
		if not has_cur:
			_drag_origin_slot = idx
			_drag_active = true
		else:
			_drag_active = false
		inv_left_click_requested.emit(idx)
		_last_inv_revision = -1
	elif mb.button_index == MOUSE_BUTTON_RIGHT:
		if mb.pressed:
			var has_cur: bool = _last_player_ref != null and _last_player_ref.inventory.has_cursor_item()
			if not has_cur and _last_player_ref != null and _last_data_ref != null:
				var slot: Dictionary = _last_player_ref.inventory.get_slot(idx)
				var item_id: String = str(slot.get("id", ""))
				if not item_id.is_empty():
					var it: Dictionary = _last_data_ref.get_item(item_id)
					var kind: String = str(it.get("kind", ""))
					if kind == "armor" or kind == "accessory":
						equip_slot_requested.emit(idx)
						_last_inv_revision = -1
						return
			inv_take_one_requested.emit(idx)
			_rmb_hold_slot = idx
			_rmb_hold_timer = 0.32
			_rmb_hold_interval = 0.14
			_last_inv_revision = -1
		else:
			_rmb_hold_slot = -1


func _on_inventory_slot_hovered(idx: int) -> void:
	_hovered_inv_slot = idx
	_update_detail_banner()


func _on_inventory_slot_unhovered(idx: int) -> void:
	if _rmb_hold_slot == idx:
		_rmb_hold_slot = -1
	if _hovered_inv_slot == idx:
		_hovered_inv_slot = -1
		_update_detail_banner()


func _update_detail_banner() -> void:
	if inv_detail_label == null:
		return
	var target_idx: int = _hovered_inv_slot if _hovered_inv_slot >= 0 else _selected_inv_slot
	if target_idx >= 0 and _last_player_ref != null and _last_data_ref != null:
		var slot: Dictionary = _last_player_ref.inventory.get_slot(target_idx)
		var sid: String = str(slot.get("id", ""))
		var scnt: int = int(slot.get("count", 0))
		if not sid.is_empty() and scnt > 0:
			inv_detail_label.text = _format_item_tooltip(sid, scnt, _last_data_ref, _last_player_ref).replace("\n", " • ")
		elif _selected_inv_slot >= 0:
			inv_detail_label.text = "Slot vazio — clique para mover o item selecionado."
		else:
			inv_detail_label.text = "Slot vazio."
	else:
		inv_detail_label.text = "Passe o mouse para inspecionar • Clique em 2 slots para trocar."


func _on_npc_btn_pressed(idx: int) -> void:
	if _active_npc_role == "blacksmith":
		npc_service_requested.emit("blacksmith", "heal_gear" if idx == 1 else "trade_iron")
	elif _active_npc_role == "merchant":
		npc_service_requested.emit("merchant", "buy_potion" if idx == 1 else "buy_seal")


func _get_selected_world_size() -> String:
	if world_size_option == null:
		return "legacy"
	var idx: int = world_size_option.selected
	if idx < 0:
		return "legacy"
	return str(world_size_option.get_item_metadata(idx))


func update_hud(
	player: PlayerEntity,
	data_loader: DataLoader,
	chunk_mgr: ChunkManager,
	day_night: DayNightCycle,
	active_boss: EnemyEntity,
	base_mgr: BaseManager,
	peer_count: int,
	fps: int,
	perf_metrics: Dictionary = {}
) -> void:
	if player == null:
		return
	_last_player_ref = player
	_last_data_ref = data_loader
	_last_chunk_mgr_ref = chunk_mgr

	hp_bar.max_value = player.max_hp
	hp_bar.value = player.hp
	stamina_bar.max_value = player.max_stamina
	stamina_bar.value = player.stamina
	energy_bar.max_value = player.max_energy
	energy_bar.value = player.energy
	if hp_value_label != null:
		hp_value_label.visible = show_resource_numbers
		hp_value_label.text = "HP %d / %d" % [int(ceilf(player.hp)), int(player.max_hp)]
	if stamina_value_label != null:
		stamina_value_label.visible = show_resource_numbers
		stamina_value_label.text = "ST %d / %d" % [int(player.stamina), int(player.max_stamina)]
	if energy_value_label != null:
		energy_value_label.visible = show_resource_numbers
		energy_value_label.text = "EN %d / %d" % [int(player.energy), int(player.max_energy)]
	if oxygen_row != null and oxygen_bar != null:
		var show_o2: bool = bool(perf_metrics.get("in_vacuum", false)) or (player.oxygen < player.max_oxygen - 0.1)
		oxygen_row.visible = show_o2
		oxygen_bar.max_value = player.max_oxygen
		oxygen_bar.value = player.oxygen
		if oxygen_value_label != null:
			oxygen_value_label.visible = show_o2
			oxygen_value_label.text = "O2 %d%%" % int(roundf(player.oxygen / maxf(1.0, player.max_oxygen) * 100.0))

	var can_time: bool = player.has_info_capability("shows_time", data_loader)
	var can_loc: bool = player.has_info_capability("shows_location", data_loader)
	var info_parts: Array[String] = []
	if can_time and day_night != null:
		info_parts.append(day_night.get_clock_string())
	if can_loc and chunk_mgr != null and chunk_mgr.world_gen != null:
		var tx_p: int = floori(player.pos.x / 16.0)
		var ty_p: int = floori(player.pos.y / 16.0)
		var bname: String = chunk_mgr.world_gen.get_biome_name_at(tx_p, ty_p)
		var surf_y: int = chunk_mgr.world_gen.get_surface_y(tx_p)
		var depth_m: int = (ty_p - surf_y) * 2
		info_parts.append("%s (%dm)" % [bname, depth_m])
	var next_clock_text: String = " • ".join(info_parts)
	clock_label.visible = not info_parts.is_empty()
	if clock_label.text != next_clock_text:
		clock_label.text = next_clock_text

	_update_buff_bar(player)

	if active_boss != null and active_boss.hp > 0.0:
		boss_panel.visible = true
		var is_staggered: bool = active_boss.is_staggered()
		var phase_tag: String = " [FASE 2]" if active_boss.phase == 2 else ""
		var stagger_tag: String = " • ATORDOADO!" if is_staggered else ""
		var rage_tag: String = ""
		if active_boss.rage_stacks > 0:
			var r_pct: int = int(roundf((active_boss.get_rage_damage_mult() - 1.0) * 100.0))
			rage_tag = " • FÚRIA x%d (+%d%%)" % [active_boss.rage_stacks, r_pct]
		boss_name_label.text = "%s%s%s%s (%d/%d)" % [active_boss.name, phase_tag, stagger_tag, rage_tag, int(ceilf(active_boss.hp)), int(active_boss.max_hp)]
		if boss_card != null:
			var boss_mode: int = 2 if is_staggered else (1 if (active_boss.phase == 2 or active_boss.rage_stacks >= 3) else 0)
			if boss_mode != _last_boss_style_mode:
				_last_boss_style_mode = boss_mode
				if boss_mode == 2:
					boss_card.add_theme_stylebox_override("panel", _boss_card_stagger)
					boss_name_label.add_theme_color_override("font_color", Color(0.55, 0.96, 1.0))
				elif boss_mode == 1:
					boss_card.add_theme_stylebox_override("panel", _boss_card_phase2)
					boss_name_label.add_theme_color_override("font_color", Color(1.0, 0.56, 0.64))
				else:
					boss_card.add_theme_stylebox_override("panel", _boss_card_phase1)
					boss_name_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.38))
		boss_hp_bar.max_value = active_boss.max_hp
		boss_hp_bar.value = active_boss.hp
		boss_poise_bar.max_value = active_boss.max_poise
		boss_poise_bar.value = active_boss.poise
	else:
		boss_panel.visible = false
		_last_boss_style_mode = -1

	# Update 9-slot Hotbar & active item label only when inventory or selection changes
	if player.inventory.revision != _last_hotbar_rev or player.selected_slot != _last_hotbar_slot:
		_last_hotbar_rev = player.inventory.revision
		_last_hotbar_slot = player.selected_slot
		for i in range(slot_buttons.size()):
			var btn: Button = slot_buttons[i]
			var slot: Dictionary = player.inventory.get_slot(i)
			var item_id: String = str(slot.get("id", ""))
			var cnt: int = int(slot.get("count", 0))
			btn.icon = _get_item_icon(item_id, data_loader)
			btn.text = ""
			_set_slot_count_badge(btn, cnt)
			btn.tooltip_text = _format_item_tooltip(item_id, cnt, data_loader, player)
			var item_tier: int = -1
			if not item_id.is_empty() and data_loader != null and data_loader.items_by_id.has(item_id):
				item_tier = int(data_loader.get_item(item_id).get("tier", 0))
			_apply_slot_style(btn, i == player.selected_slot, true, item_tier)

		if hotbar_item_label != null:
			var active_slot: Dictionary = player.inventory.get_slot(player.selected_slot)
			var active_id: String = str(active_slot.get("id", ""))
			var active_cnt: int = int(active_slot.get("count", 0))
			if not active_id.is_empty() and active_cnt > 0 and data_loader != null and data_loader.items_by_id.has(active_id):
				var it_def: Dictionary = data_loader.get_item(active_id)
				var t_col: Color = UiThemeFactory.get_tier_color(int(it_def.get("tier", 0)))
				hotbar_item_label.text = str(it_def.get("name", active_id))
				hotbar_item_label.add_theme_color_override("font_color", t_col)
				hotbar_item_label.visible = true
			else:
				hotbar_item_label.text = ""
				hotbar_item_label.visible = false

	# Update Inventory + Crafting + Equipment + Accessories when open
	if inventory_panel.visible:
		var stations: Dictionary = CraftingSystem.get_nearby_stations(player.pos, chunk_mgr, data_loader)
		var st_keys: Array = stations.keys()
		st_keys.sort()
		var st_sig: String = ",".join(st_keys)
		var chest_k: String = base_mgr.get_nearby_chest_key(player.pos) if base_mgr != null else ""
		var chest_cnt: int = base_mgr.get_chest_item_count(chest_k) if (base_mgr != null and not chest_k.is_empty()) else 0
		var near_npc: Dictionary = base_mgr.get_nearby_npc(player.pos) if base_mgr != null else {}
		var npc_role: String = str(near_npc.get("role", ""))
		var eq_sig: String = "%s|%s|%s|%s|%s|%s|%s|%s" % [
			player.equipment.get("head", ""),
			player.equipment.get("body", ""),
			player.equipment.get("legs", ""),
			player.equipment.get("acc_1", ""),
			player.equipment.get("acc_2", ""),
			player.equipment.get("acc_3", ""),
			player.equipment.get("acc_4", ""),
			player.equipment.get("acc_5", "")
		]
		var base_sig: String = "%s:%d:%s:%s" % [chest_k, chest_cnt, npc_role, eq_sig]

		if player.inventory.revision != _last_inv_revision or st_sig != _last_stations_key or player.core_points != _last_core_points or base_sig != _last_base_sig:
			_last_inv_revision = player.inventory.revision
			_last_stations_key = st_sig
			_last_core_points = player.core_points
			_last_base_sig = base_sig
			_refresh_inventory_grid(player, data_loader)
			_refresh_equipment_and_base(player, data_loader, chest_k, chest_cnt, near_npc)
			_refresh_crafting_list(player, chunk_mgr, data_loader, stations)

	if attributes_panel != null and attributes_panel.visible and player.core_points != _last_core_points:
		_last_core_points = player.core_points
		_refresh_attributes(player)

	if minimap_ctrl != null:
		minimap_ctrl.chunk_mgr = chunk_mgr
		minimap_ctrl.player_pos = player.pos
		minimap_ctrl.exploration_map = perf_metrics.get("exploration_map", null) as ExplorationMap
	if expanded_map_ctrl != null:
		expanded_map_ctrl.chunk_mgr = chunk_mgr
		expanded_map_ctrl.player_pos = player.pos
		var rk_map: Dictionary = perf_metrics.get("rocket", {}) as Dictionary
		expanded_map_ctrl.rocket_active = bool(rk_map.get("active", false))
		expanded_map_ctrl.rocket_body = str(rk_map.get("body", "planet"))
		expanded_map_ctrl.rocket_pos = rk_map.get("pos", Vector2.ZERO) as Vector2
		expanded_map_ctrl.exploration_map = perf_metrics.get("exploration_map", null) as ExplorationMap
		if expanded_map_panel != null and expanded_map_panel.visible:
			var b_lbl: String = "Lua" if (chunk_mgr != null and chunk_mgr.active_body == "moon") else "Planeta"
			var exp_cnt: int = expanded_map_ctrl.exploration_map.get_discovered_count(chunk_mgr.active_body) if (expanded_map_ctrl.exploration_map != null and chunk_mgr != null) else 0
			expanded_map_title.text = "MAPA DE EXPLORAÇÃO — %s (%d chunks descobertos)" % [b_lbl, exp_cnt]
			expanded_map_ctrl.queue_redraw()

	if fps_badge != null:
		fps_badge.visible = debug_visible

	var rk_info: Dictionary = perf_metrics.get("rocket_info", {})
	if rocket_hud_card != null:
		var rk_on: bool = bool(rk_info.get("active", false))
		rocket_hud_card.visible = rk_on
		if rk_on:
			var f_lbl: String = str(rk_info.get("flight_label", "Estacionado"))
			var f_val: float = float(rk_info.get("fuel", 100.0))
			var f_max: float = maxf(1.0, float(rk_info.get("max_fuel", 100.0)))
			var h_val: float = float(rk_info.get("hull_hp", 200.0))
			var h_max: float = maxf(1.0, float(rk_info.get("max_hull_hp", 200.0)))
			var ang_deg: int = int(roundf(rad_to_deg(float(rk_info.get("angle", 0.0)))))
			var is_dbg: bool = debug_visible
			var ret_tag: String = " • W retorna" if (bool(rk_info.get("return_armed", false)) and str(rk_info.get("flight_state", "")) == "landed_moon") else ""
			rocket_state_label.text = "NAVE • %s (%d°)%s" % [f_lbl, ang_deg, ret_tag]
			rocket_hull_bar.max_value = h_max
			rocket_hull_bar.value = h_val
			rocket_hull_label.text = "INT: %d / %d" % [int(ceilf(h_val)), int(h_max)]
			rocket_fuel_bar.max_value = f_max
			rocket_fuel_bar.value = f_max if is_dbg else f_val
			rocket_fuel_label.text = "COMB: ∞ (DEBUG)" if is_dbg else ("COMB: %d%%" % int(roundf(f_val / f_max * 100.0)))

	if debug_visible and fps_label != null:
		var tx: int = floori(player.pos.x / 16.0)
		var ty: int = floori(player.pos.y / 16.0)
		var cc: Vector2i = ChunkManager.world_to_chunk(tx, ty)
		if chunk_mgr != null and chunk_mgr.is_experimental():
			var ctx_d: Dictionary = chunk_mgr.get_biome_context_at(tx, ty)
			var topo_d: WorldTopology = chunk_mgr.get_active_topology()
			var p_cnt: int = chunk_mgr.planet_chunks.size()
			var m_cnt: int = chunk_mgr.moon_chunks.size()
			var p95_ms: float = float(perf_metrics.get("p95_frame_ms", 0.0))
			var mem_mb: float = float(perf_metrics.get("mem_mb", 0.0))
			var avg_g: float = float(chunk_mgr.perf_stats.get("avg_gen_ms", 0.0))
			var max_g: float = float(chunk_mgr.perf_stats.get("max_gen_ms", 0.0))
			var orb_deg: float = rad_to_deg(chunk_mgr.orbital_state.get_orbit_angle()) if chunk_mgr.orbital_state != null else 0.0
			var r_stat: String = str(perf_metrics.get("rocket_status", "off"))
			var wrap_tag: String = "wrap" if (topo_d != null and topo_d.wrap_x) else "inf"
			var surf_y_d: int = chunk_mgr.world_gen.get_surface_y(chunk_mgr.canonical_tile_x(tx))
			var mat_top: String = str(data_loader.get_block(chunk_mgr.get_block_at(tx, surf_y_d)).get("code", "air"))
			var mat_sub: String = str(data_loader.get_block(chunk_mgr.get_block_at(tx, surf_y_d + 2)).get("code", "air"))
			fps_label.text = (
				"FPS: %d | p95: %.1fms | RAM: %.1fMB | Ch P:%d M:%d\n" +
				"Gen: %.2f/%.2fms | Evict: %d | Pref M: %d\n" +
				"Seed: %d | %s (%s) | %s (%d,%d) %s\n" +
				"Bio: %s | Mat: %s/%s | D:%dt | %.2fg\n" +
				"Orb: %.0f° | Nave: %s"
			) % [
				fps, p95_ms, mem_mb, p_cnt, m_cnt,
				avg_g, max_g, int(chunk_mgr.perf_stats.get("evictions", 0)), int(chunk_mgr.perf_stats.get("moon_prefetched", 0)),
				chunk_mgr.world_gen.seed_value, chunk_mgr.size_id, wrap_tag, chunk_mgr.active_body, tx, ty, str(cc),
				str(ctx_d.get("key", "")), mat_top, mat_sub, int(ctx_d.get("depth", 0)), float(ctx_d.get("gravity_g", 1.0)),
				orb_deg, r_stat
			]
		else:
			fps_label.text = "FPS: %d | Tile: (%d,%d) %s\nPeers: %d | iF: %.2f" % [
				fps, tx, ty, str(cc), peer_count, player.iframe_timer
			]


func _refresh_equipment_and_base(
	player: PlayerEntity,
	data_loader: DataLoader,
	chest_k: String,
	chest_cnt: int,
	near_npc: Dictionary
) -> void:
	var labels: Dictionary = {
		"head": "Cabeça", "body": "Peito", "legs": "Pernas",
		"acc_1": "Acessório 1", "acc_2": "Acessório 2", "acc_3": "Acessório 3",
		"acc_4": "Acessório 4", "acc_5": "Acessório 5"
	}
	for sk in ["head", "body", "legs", "acc_1", "acc_2", "acc_3", "acc_4", "acc_5"]:
		if not equip_buttons.has(sk):
			continue
		var btn: Button = equip_buttons[sk] as Button
		var eq_id: String = str(player.equipment.get(sk, ""))
		btn.text = ""
		if eq_id.is_empty():
			var ph_key: String = "accessory" if sk.begins_with("acc_") else sk
			btn.icon = _slot_placeholders.get(ph_key, null) as Texture2D
			btn.modulate = Color(1.0, 1.0, 1.0, 0.55)
			btn.tooltip_text = labels[sk] + " (Vazio)"
			btn.add_theme_stylebox_override("normal", _slot_style_normal)
		else:
			btn.icon = _get_item_icon(eq_id, data_loader)
			btn.modulate = Color.WHITE
			btn.tooltip_text = _format_item_tooltip(eq_id, 1, data_loader, player)
			var eq_tier: int = 0
			if data_loader != null and data_loader.items_by_id.has(eq_id):
				eq_tier = int(data_loader.get_item(eq_id).get("tier", 0))
			btn.add_theme_stylebox_override("normal", _slot_tier_styles.get(mini(eq_tier, 4), _slot_style_normal) as StyleBoxFlat)

	var spd_pct: int = int(roundf((player.move_speed_mult - 1.0) * 100.0))
	equip_stats_label.text = "DEF %d" % int(player.total_defense)
	equip_stats_label.tooltip_text = "DEF: %d | VEL: +%d%% | EN Max: %d" % [int(player.total_defense), spd_pct, int(player.max_energy)]

	var has_chest: bool = not chest_k.is_empty()
	quick_stack_btn.visible = has_chest
	take_chest_btn.visible = has_chest
	take_chest_btn.disabled = chest_cnt <= 0
	take_chest_btn.text = "Pegar Baú (%d)" % chest_cnt

	_active_npc_role = str(near_npc.get("role", ""))
	if _active_npc_role == "blacksmith":
		npc_btn_1.visible = true
		npc_btn_2.visible = true
		npc_btn_1.text = "Borin: Curar"
		npc_btn_2.text = "10 Rocha→2 Ferro"
	elif _active_npc_role == "merchant":
		npc_btn_1.visible = true
		npc_btn_2.visible = true
		npc_btn_1.text = "3 Cobre→2 Poção"
		npc_btn_2.text = "5 Neo→Selo Boss"
	else:
		npc_btn_1.visible = false
		npc_btn_2.visible = false


func _refresh_attributes(player: PlayerEntity) -> void:
	if core_points_label != null:
		core_points_label.text = "Pontos de Núcleo disponíveis: %d" % player.core_points
	for k_val in attr_buttons.keys():
		var k: String = str(k_val)
		var btn: Button = attr_buttons[k] as Button
		var val: int = int(player.attributes.get(k, 10))
		btn.text = "%s %d  [+1]" % [k, val] if player.core_points > 0 else "%s  %d" % [k, val]
		btn.disabled = player.core_points <= 0
		if player.core_points > 0:
			btn.add_theme_stylebox_override("normal", _attr_ready_normal)
			btn.add_theme_stylebox_override("hover", _attr_ready_hover)
		else:
			btn.remove_theme_stylebox_override("normal")
			btn.remove_theme_stylebox_override("hover")


func _refresh_inventory_grid(player: PlayerEntity, data_loader: DataLoader) -> void:
	var occupied: int = 0
	for i in range(inv_slot_buttons.size()):
		var btn: Button = inv_slot_buttons[i]
		var slot: Dictionary = player.inventory.get_slot(i)
		var item_id: String = str(slot.get("id", ""))
		var cnt: int = int(slot.get("count", 0))
		if not item_id.is_empty() and cnt > 0:
			occupied += 1
		btn.icon = _get_item_icon(item_id, data_loader)
		btn.text = ""
		_set_slot_count_badge(btn, cnt)
		btn.tooltip_text = _format_item_tooltip(item_id, cnt, data_loader, player)
		var item_tier: int = -1
		if not item_id.is_empty() and data_loader != null and data_loader.items_by_id.has(item_id):
			item_tier = int(data_loader.get_item(item_id).get("tier", 0))
		_apply_slot_style(btn, i == _selected_inv_slot, i < Inventory.HOTBAR_SIZE, item_tier)

	if inv_count_label != null:
		inv_count_label.text = "%d/%d" % [occupied, Inventory.TOTAL_SLOTS]

	if trash_slot_btn != null:
		var tr: Dictionary = player.inventory.trash_slot
		var tr_id: String = str(tr.get("id", ""))
		var tr_cnt: int = int(tr.get("count", 0))
		if tr_id.is_empty() or tr_cnt <= 0:
			trash_slot_btn.icon = _slot_placeholders.get("trash", null) as Texture2D
			trash_slot_btn.modulate = Color(1.0, 1.0, 1.0, 0.72)
			_set_slot_count_badge(trash_slot_btn, 0)
			trash_slot_btn.tooltip_text = "Lixeira (vazia) — arraste um item ou aperte Delete."
		else:
			trash_slot_btn.icon = _get_item_icon(tr_id, data_loader)
			trash_slot_btn.modulate = Color.WHITE
			_set_slot_count_badge(trash_slot_btn, tr_cnt)
			trash_slot_btn.tooltip_text = "Lixeira (clique para recuperar):\n" + _format_item_tooltip(tr_id, tr_cnt, data_loader, player)

	if cursor_preview != null and _cursor_icon_rect != null and _cursor_count_label != null:
		var cur: Dictionary = player.inventory.cursor_item
		var cur_id: String = str(cur.get("id", ""))
		var cur_cnt: int = int(cur.get("count", 0))
		if cur_id.is_empty() or cur_cnt <= 0:
			cursor_preview.visible = false
		else:
			_cursor_icon_rect.texture = _get_item_icon(cur_id, data_loader)
			_cursor_count_label.text = str(cur_cnt) if cur_cnt > 1 else ""
			_cursor_count_label.visible = cur_cnt > 1
			cursor_preview.visible = is_inventory_open()

	_update_detail_banner()


func _refresh_crafting_list(
	player: PlayerEntity,
	chunk_mgr: ChunkManager,
	data_loader: DataLoader,
	stations: Dictionary
) -> void:
	var station_names: Dictionary = {
		"hand": "Mão",
		"workbench": "Bancada",
		"furnace": "Fornalha",
		"anvil": "Bigorna",
		"neo_table": "Mesa Neo"
	}
	var active_names: Array[String] = []
	for k in ["hand", "workbench", "furnace", "anvil", "neo_table"]:
		if stations.has(k):
			active_names.append(station_names[k])
	stations_label.text = "Estações: " + ", ".join(active_names)

	for child in craft_list.get_children():
		craft_list.remove_child(child)
		child.queue_free()

	var avail: Array[Dictionary] = CraftingSystem.get_available_recipes(player, chunk_mgr, data_loader)
	var ready_count: int = 0
	for entry in avail:
		if bool(entry["can_craft"]):
			ready_count += 1
	if craft_title_label != null:
		craft_title_label.text = "CRAFTING (%d prontos)" % ready_count

	for entry in avail:
		var can_make: bool = bool(entry["can_craft"])
		if craft_only_ready and not can_make:
			continue
		var r: Dictionary = entry["recipe"]
		var rid: String = str(r.get("id", ""))
		var out_id: String = str(r.get("output", ""))
		var out_amt: int = int(r.get("amount", 1))
		var out_name: String = str(data_loader.get_item(out_id).get("name", out_id))

		var ing_parts: Array[String] = []
		for ing_val in r.get("ingredients", []):
			var ing: Dictionary = ing_val
			var iid: String = str(ing.get("item", ""))
			var need: int = int(ing.get("amount", 0))
			var have: int = player.inventory.count_item(iid)
			var iname: String = str(data_loader.get_item(iid).get("name", iid))
			ing_parts.append("%s %d/%d" % [iname, have, need])

		var btn: Button = Button.new()
		btn.icon = _get_item_icon(out_id, data_loader)
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.clip_text = true
		btn.disabled = not can_make
		btn.text = "%s x%d  (%s)" % [out_name, out_amt, ", ".join(ing_parts)]
		btn.tooltip_text = _format_item_tooltip(out_id, out_amt, data_loader, player)
		btn.add_theme_font_size_override("font_size", 11)
		if can_make:
			btn.add_theme_stylebox_override("normal", _craft_ready_normal)
			btn.add_theme_stylebox_override("hover", _craft_ready_hover)
		btn.pressed.connect(func() -> void: craft_requested.emit(rid))
		craft_list.add_child(btn)


func _format_item_tooltip(item_id: String, count: int, data_loader: DataLoader, player: PlayerEntity = null) -> String:
	if item_id.is_empty() or count <= 0:
		return "Vazio"
	if data_loader == null or not data_loader.items_by_id.has(item_id):
		return "%s x%d" % [item_id, count]
	var it: Dictionary = data_loader.get_item(item_id)
	var lines: Array[String] = []
	lines.append("%s (x%d) [Tier %d]" % [str(it.get("name", item_id)), count, int(it.get("tier", 0))])
	if it.has("description") and not str(it["description"]).is_empty():
		lines.append(str(it["description"]))

	var stats: Array[String] = []
	if it.has("damage"):
		stats.append("Dano %d" % int(it["damage"]))
	if it.has("stagger"):
		stats.append("Postura %d" % int(it["stagger"]))
	if it.has("bleed_buildup"):
		stats.append("Sangramento +%d" % int(it["bleed_buildup"]))
	if it.has("heal"):
		stats.append("Cura +%d" % int(it["heal"]))
	if it.has("restore_energy"):
		stats.append("Energia +%d" % int(it["restore_energy"]))
	if it.has("energy_cost"):
		stats.append("Custo %d EN" % int(it["energy_cost"]))
	if it.has("attack_cooldown"):
		var cd: float = float(it["attack_cooldown"])
		stats.append("Vel. %.2fs (%.1f/s)" % [cd, 1.0 / maxf(0.05, cd)])
	if it.has("tool_power") and int(it["tool_power"]) > 0:
		stats.append("Picareta %d" % int(it["tool_power"]))
	if it.has("axe_power"):
		stats.append("Machado %d" % int(it["axe_power"]))
	if it.has("wall_power"):
		stats.append("Removedor de Parede %d" % int(it["wall_power"]))
	if it.has("defense"):
		stats.append("Defesa +%d" % int(it["defense"]))
	if it.has("energy_bonus"):
		stats.append("Energia Máx +%d" % int(it["energy_bonus"]))
	if it.has("speed_bonus"):
		stats.append("Vel. +%d%%" % int(roundf(float(it["speed_bonus"]) * 100.0)))
	if not stats.is_empty():
		lines.append(" • ".join(stats))

	var sc: Variant = it.get("scaling", null)
	if typeof(sc) == TYPE_DICTIONARY and not (sc as Dictionary).is_empty():
		var sc_parts: Array[String] = []
		for k_val in (sc as Dictionary).keys():
			sc_parts.append("%s %s" % [str(k_val), str((sc as Dictionary)[k_val])])
		lines.append("Escala: " + ", ".join(sc_parts))

	var reqs: Variant = it.get("requirements", null)
	if typeof(reqs) == TYPE_DICTIONARY and not (reqs as Dictionary).is_empty():
		var req_parts: Array[String] = []
		for ak_val in (reqs as Dictionary).keys():
			req_parts.append("%s %d" % [str(ak_val), int((reqs as Dictionary)[ak_val])])
		var req_line: String = "Requisito: " + ", ".join(req_parts)
		if player != null:
			var chk: Dictionary = player.meets_item_requirements(it)
			if bool(chk["ok"]):
				req_line += " [OK]"
			else:
				req_line += " [Falta: %s]" % str(chk["missing"])
		lines.append(req_line)

	return "\n".join(lines)


func _get_item_icon(item_id: String, data_loader: DataLoader) -> Texture2D:
	if item_id.is_empty() or data_loader == null:
		return null
	if _icon_cache.has(item_id):
		return _icon_cache[item_id] as Texture2D

	var it: Dictionary = data_loader.get_item(item_id)
	if it.is_empty():
		return null

	var item_icon_res: String = "res://assets/items/%s.png" % item_id
	if ResourceLoader.exists(item_icon_res) or FileAccess.file_exists(item_icon_res) or FileAccess.file_exists(ProjectSettings.globalize_path(item_icon_res)):
		var d_tex: Texture2D = ArtLoader.load_texture(item_icon_res)
		if d_tex != null:
			_icon_cache[item_id] = d_tex
			return d_tex

	var atlas: AtlasTexture = null
	var weapon_sheet_res: String = "res://assets/weapons/%s_spritesheet.png" % item_id
	if ResourceLoader.exists(weapon_sheet_res) or FileAccess.file_exists(weapon_sheet_res) or FileAccess.file_exists(ProjectSettings.globalize_path(weapon_sheet_res)):
		var w_tex: Texture2D = ArtLoader.load_texture(weapon_sheet_res)
		if w_tex != null:
			atlas = AtlasTexture.new()
			atlas.atlas = w_tex
			atlas.region = Rect2(8.0, 8.0, 32.0, 32.0)

	var ic: Variant = it.get("icon_coords", null)
	if atlas == null and typeof(ic) == TYPE_ARRAY and ic.size() == 2 and _items_tex != null:
		atlas = AtlasTexture.new()
		atlas.atlas = _items_tex
		atlas.region = Rect2(float(int(ic[0]) * 16), float(int(ic[1]) * 16), 16.0, 16.0)
	else:
		var pb: Variant = it.get("place_block", null)
		if pb != null and _tiles_tex != null:
			var bid: int = data_loader.get_block_id(str(pb))
			var bdef: Dictionary = data_loader.get_block(bid)
			var ac: Variant = bdef.get("atlas_coords", null)
			if typeof(ac) == TYPE_ARRAY and ac.size() == 2:
				atlas = AtlasTexture.new()
				atlas.atlas = _tiles_tex
				atlas.region = Rect2(float(int(ac[0]) * 16), float(int(ac[1]) * 16), 16.0, 16.0)

	if atlas != null:
		_icon_cache[item_id] = atlas
	return atlas


func _parse_seed() -> int:
	if seed_input != null and seed_input.text.is_valid_int():
		return int(seed_input.text)
	return hash(seed_input.text) if seed_input != null else 2026


func _parse_port() -> int:
	if port_input != null and port_input.text.is_valid_int():
		return clampi(int(port_input.text), 1024, 65535)
	return NetSession.DEFAULT_PORT
