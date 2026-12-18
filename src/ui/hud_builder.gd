class_name HudBuilder
extends CanvasLayer

## Code-first responsive UI/UX: Dark-Glass Neo theme, minimal gameplay HUD,
## Screen-relative floating inventory (items+crafting left, armor+5 accessories right), separate Attributes modal.

signal solo_requested(seed_val: int, flat_world: bool)
signal continue_requested()
signal save_requested()
signal host_requested(seed_val: int, port: int, flat_world: bool)
signal join_requested(ip: String, port: int)
signal quit_to_menu_requested()
signal slot_selected(idx: int)
signal swap_slots_requested(idx_a: int, idx_b: int)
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
var hud_root: Control
var top_right_actions: HBoxContainer
var debug_panel: PanelContainer
var debug_label: Label
var status_label: Label
var toast_label: Label
var clock_label: Label

var boss_panel: VBoxContainer
var boss_name_label: Label
var boss_hp_bar: ProgressBar
var boss_poise_bar: ProgressBar

var seed_input: LineEdit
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
var inv_detail_label: Label
var equip_buttons: Dictionary = {} # head|body|legs|acc_1..acc_5 -> Button
var equip_stats_label: Label
var _slot_placeholders: Dictionary = {} # head|body|legs|accessory -> Texture2D
var base_actions_row: HBoxContainer
var quick_stack_btn: Button
var take_chest_btn: Button
var npc_btn_1: Button
var npc_btn_2: Button
var core_points_label: Label
var attr_buttons: Dictionary = {} # attr_key -> Button
var stations_label: Label
var craft_list: VBoxContainer

var _tiles_tex: Texture2D
var _items_tex: Texture2D
var _icon_cache: Dictionary = {} # item_id -> Texture2D

var _selected_inv_slot: int = -1
var _last_inv_revision: int = -1
var _last_stations_key: String = ""
var _last_core_points: int = -1
var _last_base_sig: String = ""
var _toast_timer: float = 0.0
var _active_npc_role: String = ""
var _last_player_ref: PlayerEntity
var _last_data_ref: DataLoader


func setup(p_settings: SettingsManager = null, p_cosmetics: CosmeticStore = null) -> void:
	layer = 10
	settings_mgr = p_settings if p_settings != null else SettingsManager.new()
	cosmetic_store = p_cosmetics
	show_resource_numbers = settings_mgr.show_resource_numbers
	_tiles_tex = ArtLoader.load_texture("res://assets/tileset.png")
	_items_tex = ArtLoader.load_texture("res://assets/items.png")
	ui_theme = _create_modern_theme()
	_build_slot_placeholders()
	_build_menu()
	_build_hud()
	_build_inventory_panel()
	_build_attributes_panel()
	_build_settings_panel()
	_build_cosmetic_panel()
	_build_touch_controls()
	show_menu()


func _process(dt: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - dt)
		if _toast_timer <= 0.0:
			toast_label.visible = false
		elif _toast_timer < 0.5:
			toast_label.modulate.a = _toast_timer / 0.5
		else:
			toast_label.modulate.a = 1.0


func _create_modern_theme() -> Theme:
	var th: Theme = Theme.new()
	var btn_n: StyleBoxFlat = _make_style(Color(0.11, 0.14, 0.22, 0.94), Color(0.24, 0.34, 0.50, 0.85), 6, 1, 8)
	var btn_h: StyleBoxFlat = _make_style(Color(0.15, 0.22, 0.34, 0.98), Color(0.0, 0.88, 1.0, 0.95), 6, 1, 8)
	var btn_p: StyleBoxFlat = _make_style(Color(0.08, 0.12, 0.20, 1.0), Color(1.0, 0.72, 0.18, 0.95), 6, 1, 8)
	var btn_d: StyleBoxFlat = _make_style(Color(0.07, 0.08, 0.13, 0.70), Color(0.16, 0.18, 0.26, 0.55), 6, 1, 8)
	th.set_stylebox("normal", "Button", btn_n)
	th.set_stylebox("hover", "Button", btn_h)
	th.set_stylebox("pressed", "Button", btn_p)
	th.set_stylebox("disabled", "Button", btn_d)
	th.set_color("font_color", "Button", Color(0.92, 0.96, 1.0))
	th.set_color("font_hover_color", "Button", Color(0.55, 0.98, 1.0))
	th.set_color("font_disabled_color", "Button", Color(0.45, 0.50, 0.60))

	var le_st: StyleBoxFlat = _make_style(Color(0.06, 0.08, 0.14, 0.95), Color(0.22, 0.36, 0.52, 0.9), 6, 1, 6)
	th.set_stylebox("normal", "LineEdit", le_st)
	th.set_stylebox("focus", "LineEdit", _make_style(Color(0.07, 0.10, 0.17, 1.0), Color(0.0, 0.88, 1.0, 1.0), 6, 1, 6))
	return th


func _make_style(bg: Color, border: Color, radius: int = 8, bw: int = 1, pad: int = 10, shadow: int = 0) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	if shadow > 0:
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
		sb.shadow_size = shadow
	return sb


func _build_menu() -> void:
	menu_root = Control.new()
	menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_root.theme = ui_theme
	add_child(menu_root)

	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.045, 0.05, 0.095, 0.97)
	menu_root.add_child(bg)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_root.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(360, 0)
	panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.09, 0.15, 0.96), Color(0.0, 0.78, 0.95, 0.85), 10, 2, 20, 12))
	center.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title: Label = Label.new()
	title.text = "NEODEEP"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(0.0, 0.92, 1.0))
	vbox.add_child(title)

	var sub: Label = Label.new()
	sub.text = "Sandbox 2D • Exploração, Base Viva & Chefes"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color(0.72, 0.80, 0.92))
	vbox.add_child(sub)

	continue_btn = Button.new()
	continue_btn.text = "Continuar Mundo Salvo"
	continue_btn.pressed.connect(func() -> void: continue_requested.emit())
	vbox.add_child(continue_btn)

	seed_input = LineEdit.new()
	seed_input.text = "2026"
	seed_input.placeholder_text = "Seed do Mundo"
	vbox.add_child(seed_input)

	flat_world_check = CheckBox.new()
	flat_world_check.text = "Mundo Plano (Dev)"
	flat_world_check.button_pressed = false
	flat_world_check.visible = OS.is_debug_build()
	vbox.add_child(flat_world_check)

	var solo_btn: Button = Button.new()
	solo_btn.text = "Novo Mundo Solo"
	solo_btn.pressed.connect(func() -> void: solo_requested.emit(_parse_seed(), _is_flat_world_checked()))
	vbox.add_child(solo_btn)

	var sep: HSeparator = HSeparator.new()
	vbox.add_child(sep)

	var coop_row: HBoxContainer = HBoxContainer.new()
	coop_row.add_theme_constant_override("separation", 6)
	vbox.add_child(coop_row)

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

	var host_btn: Button = Button.new()
	host_btn.text = "Hospedar Co-op"
	host_btn.pressed.connect(func() -> void: host_requested.emit(_parse_seed(), _parse_port(), _is_flat_world_checked()))
	vbox.add_child(host_btn)

	var join_btn: Button = Button.new()
	join_btn.text = "Entrar Co-op"
	join_btn.pressed.connect(func() -> void:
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
	vbox.add_child(join_btn)

	status_label = Label.new()
	status_label.text = ""
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45))
	vbox.add_child(status_label)


func _build_hud() -> void:
	hud_root = Control.new()
	hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.theme = ui_theme
	add_child(hud_root)

	# Top-left bars (HP / Stamina / Energy) + Clock
	var bars_panel: PanelContainer = PanelContainer.new()
	bars_panel.position = Vector2(12, 12)
	bars_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars_panel.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.06, 0.11, 0.78), Color(0.18, 0.28, 0.42, 0.65), 8, 1, 8))
	hud_root.add_child(bars_panel)

	var bars_box: VBoxContainer = VBoxContainer.new()
	bars_box.custom_minimum_size = Vector2(214, 0)
	bars_box.add_theme_constant_override("separation", 4)
	bars_panel.add_child(bars_box)

	hp_bar = _make_bar(Color(0.88, 0.22, 0.34))
	hp_bar.custom_minimum_size = Vector2(214, 18)
	hp_value_label = _attach_bar_label(hp_bar)
	stamina_bar = _make_bar(Color(0.18, 0.82, 0.42))
	stamina_bar.custom_minimum_size = Vector2(214, 18)
	stamina_value_label = _attach_bar_label(stamina_bar)
	energy_bar = _make_bar(Color(0.0, 0.82, 1.0))
	energy_bar.custom_minimum_size = Vector2(214, 18)
	energy_value_label = _attach_bar_label(energy_bar)
	bars_box.add_child(hp_bar)
	bars_box.add_child(stamina_bar)
	bars_box.add_child(energy_bar)

	clock_label = Label.new()
	clock_label.text = ""
	clock_label.visible = false
	clock_label.add_theme_font_size_override("font_size", 11)
	clock_label.add_theme_color_override("font_color", Color(0.88, 0.94, 1.0))
	bars_box.add_child(clock_label)

	# Top-center Boss Health & Poise Bar
	boss_panel = VBoxContainer.new()
	boss_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_panel.offset_left = -220
	boss_panel.offset_top = 12
	boss_panel.offset_right = 220
	boss_panel.offset_bottom = 66
	boss_panel.add_theme_constant_override("separation", 3)
	boss_panel.visible = false
	hud_root.add_child(boss_panel)

	boss_name_label = Label.new()
	boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_name_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.35))
	boss_panel.add_child(boss_name_label)

	boss_hp_bar = _make_bar(Color(0.88, 0.16, 0.28))
	boss_hp_bar.custom_minimum_size = Vector2(440, 14)
	boss_panel.add_child(boss_hp_bar)

	boss_poise_bar = _make_bar(Color(1.0, 0.67, 0.0))
	boss_poise_bar.custom_minimum_size = Vector2(440, 6)
	boss_panel.add_child(boss_poise_bar)

	# Top-right actions bar (ONLY shown when inventory is open; grows cleanly leftwards so never clips!)
	top_right_actions = HBoxContainer.new()
	top_right_actions.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right_actions.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top_right_actions.offset_right = -14
	top_right_actions.offset_top = 10
	top_right_actions.offset_bottom = 42
	top_right_actions.alignment = BoxContainer.ALIGNMENT_END
	top_right_actions.add_theme_constant_override("separation", 6)
	top_right_actions.visible = false
	hud_root.add_child(top_right_actions)

	var attr_btn: Button = Button.new()
	attr_btn.text = "Atributos [C]"
	attr_btn.pressed.connect(toggle_attributes)
	top_right_actions.add_child(attr_btn)

	var cos_btn: Button = Button.new()
	cos_btn.text = "Cosméticos"
	cos_btn.pressed.connect(toggle_cosmetics)
	top_right_actions.add_child(cos_btn)

	var cfg_btn: Button = Button.new()
	cfg_btn.text = "Config"
	cfg_btn.pressed.connect(toggle_settings)
	top_right_actions.add_child(cfg_btn)

	var save_btn: Button = Button.new()
	save_btn.text = "Salvar"
	save_btn.pressed.connect(func() -> void: save_requested.emit())
	top_right_actions.add_child(save_btn)

	var exit_btn: Button = Button.new()
	exit_btn.text = "Menu"
	exit_btn.pressed.connect(func() -> void: quit_to_menu_requested.emit())
	top_right_actions.add_child(exit_btn)

	# Discreet feedback toast above hotbar
	toast_label = Label.new()
	toast_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast_label.offset_left = -260
	toast_label.offset_top = -102
	toast_label.offset_right = 260
	toast_label.offset_bottom = -76
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_color_override("font_color", Color(0.50, 0.95, 1.0))
	toast_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.09))
	toast_label.add_theme_constant_override("outline_size", 2)
	toast_label.visible = false
	hud_root.add_child(toast_label)

	# Bottom-center 9-slot Hotbar
	var hotbar_wrap: PanelContainer = PanelContainer.new()
	hotbar_wrap.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hotbar_wrap.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hotbar_wrap.offset_top = -66
	hotbar_wrap.offset_bottom = -12
	hotbar_wrap.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.06, 0.11, 0.86), Color(0.18, 0.30, 0.44, 0.8), 10, 1, 6))
	hud_root.add_child(hotbar_wrap)

	var center_bottom: HBoxContainer = HBoxContainer.new()
	center_bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	center_bottom.add_theme_constant_override("separation", 5)
	hotbar_wrap.add_child(center_bottom)

	slot_buttons.clear()
	for i in range(Inventory.HOTBAR_SIZE):
		var idx: int = i
		var btn: Button = _make_slot_button(Vector2(48, 44))
		btn.pressed.connect(func() -> void: slot_selected.emit(idx))
		center_bottom.add_child(btn)
		slot_buttons.append(btn)

	# Interactive F3 debug panel
	debug_panel = PanelContainer.new()
	debug_panel.position = Vector2(12, 114)
	debug_panel.visible = false
	debug_panel.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.06, 0.11, 0.90), Color(0.0, 0.72, 0.88, 0.75), 8, 1, 8))
	hud_root.add_child(debug_panel)

	var dbg_vbox: VBoxContainer = VBoxContainer.new()
	dbg_vbox.add_theme_constant_override("separation", 6)
	debug_panel.add_child(dbg_vbox)

	debug_label = Label.new()
	debug_label.add_theme_font_size_override("font_size", 11)
	debug_label.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0))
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
		["Números HUD", "toggle_hud_numbers", ""]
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


func _build_slot_placeholders() -> void:
	_slot_placeholders.clear()
	var col: Color = Color(0.75, 0.88, 1.0, 0.45)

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
	_slot_placeholders["head"] = make_tex.call(head_px)

	# Chestplate silhouette
	var body_px: Array[Vector2i] = []
	for y in range(3, 13):
		var x0: int = 2 if y <= 6 else 4
		var x1: int = 14 if y <= 6 else 12
		for x in range(x0, x1):
			if y == 3 and (x == 7 or x == 8):
				continue
			body_px.append(Vector2i(x, y))
	_slot_placeholders["body"] = make_tex.call(body_px)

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
	_slot_placeholders["legs"] = make_tex.call(legs_px)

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
	_slot_placeholders["accessory"] = make_tex.call(acc_px)


func _make_equip_slot_button() -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(46, 46)
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	btn.expand_icon = true
	btn.clip_text = true
	btn.text = ""
	return btn


func _build_inventory_panel() -> void:
	# Screen-relative transparent container (NO opaque backdrop covering the world)
	inventory_panel = Control.new()
	inventory_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	inventory_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inventory_panel.visible = false
	hud_root.add_child(inventory_panel)

	# TOP-LEFT OF SCREEN: Inventory & Hotbar (9x4) + wrapped detail + contextual Base/NPC buttons
	var top_left_box: VBoxContainer = VBoxContainer.new()
	top_left_box.anchor_left = 0.0
	top_left_box.anchor_top = 0.0
	top_left_box.offset_left = 12
	top_left_box.offset_top = 92
	top_left_box.custom_minimum_size = Vector2(436, 0)
	top_left_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left_box.add_theme_constant_override("separation", 6)
	inventory_panel.add_child(top_left_box)

	var inv_title: Label = Label.new()
	inv_title.text = "INVENTÁRIO & HOTBAR"
	inv_title.add_theme_font_size_override("font_size", 12)
	inv_title.add_theme_color_override("font_color", Color(0.0, 0.92, 1.0))
	inv_title.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.09))
	inv_title.add_theme_constant_override("outline_size", 2)
	top_left_box.add_child(inv_title)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 9
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	top_left_box.add_child(grid)

	inv_slot_buttons.clear()
	for i in range(Inventory.TOTAL_SLOTS):
		var idx: int = i
		var btn: Button = _make_slot_button(Vector2(44, 42))
		btn.pressed.connect(func() -> void: _on_inventory_slot_clicked(idx))
		grid.add_child(btn)
		inv_slot_buttons.append(btn)

	# Fixed-width, word-wrapped detail banner so selecting long-named items NEVER widens the layout
	var detail_box: PanelContainer = PanelContainer.new()
	detail_box.custom_minimum_size = Vector2(436, 38)
	detail_box.size_flags_horizontal = Control.SIZE_FILL
	detail_box.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.06, 0.11, 0.78), Color(0.18, 0.30, 0.46, 0.65), 6, 1, 6))
	top_left_box.add_child(detail_box)

	inv_detail_label = Label.new()
	inv_detail_label.text = "Clique em 2 slots para trocar, ou em Armadura/Acessório para equipar."
	inv_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inv_detail_label.clip_text = true
	inv_detail_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inv_detail_label.add_theme_font_size_override("font_size", 11)
	inv_detail_label.add_theme_color_override("font_color", Color(0.86, 0.92, 0.98))
	detail_box.add_child(inv_detail_label)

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
	craft_card.anchor_top = 0.56
	craft_card.anchor_right = 0.36
	craft_card.anchor_bottom = 0.90
	craft_card.offset_left = 12
	craft_card.offset_bottom = -6
	craft_card.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.065, 0.12, 0.80), Color(0.24, 0.38, 0.56, 0.72), 8, 1, 8))
	inventory_panel.add_child(craft_card)

	var craft_vb: VBoxContainer = VBoxContainer.new()
	craft_vb.add_theme_constant_override("separation", 6)
	craft_card.add_child(craft_vb)

	var craft_hdr: HBoxContainer = HBoxContainer.new()
	craft_hdr.add_theme_constant_override("separation", 10)
	craft_vb.add_child(craft_hdr)

	var craft_title: Label = Label.new()
	craft_title.text = "CRAFTING DISPONÍVEL"
	craft_title.add_theme_font_size_override("font_size", 12)
	craft_title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.25))
	craft_hdr.add_child(craft_title)

	stations_label = Label.new()
	stations_label.text = "Estações: Mão"
	stations_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stations_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stations_label.add_theme_font_size_override("font_size", 11)
	stations_label.add_theme_color_override("font_color", Color(0.65, 0.94, 0.78))
	craft_hdr.add_child(stations_label)

	var craft_scroll: ScrollContainer = ScrollContainer.new()
	craft_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	craft_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	craft_vb.add_child(craft_scroll)

	craft_list = VBoxContainer.new()
	craft_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	craft_list.add_theme_constant_override("separation", 4)
	craft_scroll.add_child(craft_list)

	# RIGHT SIDE OF SCREEN: Armor slots on top, 5 Accessory slots directly below
	var right_equip_col: VBoxContainer = VBoxContainer.new()
	right_equip_col.anchor_left = 1.0
	right_equip_col.anchor_right = 1.0
	right_equip_col.anchor_top = 0.11
	right_equip_col.anchor_bottom = 0.94
	right_equip_col.offset_right = -14
	right_equip_col.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right_equip_col.alignment = BoxContainer.ALIGNMENT_BEGIN
	right_equip_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_equip_col.add_theme_constant_override("separation", 5)
	inventory_panel.add_child(right_equip_col)

	var armor_title: Label = Label.new()
	armor_title.text = "ARMADURA"
	armor_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	armor_title.add_theme_font_size_override("font_size", 11)
	armor_title.add_theme_color_override("font_color", Color(0.0, 0.92, 1.0))
	armor_title.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.09))
	armor_title.add_theme_constant_override("outline_size", 2)
	right_equip_col.add_child(armor_title)

	for sk in ["head", "body", "legs"]:
		var slot_key: String = sk
		var eb: Button = _make_equip_slot_button()
		eb.pressed.connect(func() -> void: unequip_requested.emit(slot_key))
		var row_align: HBoxContainer = HBoxContainer.new()
		row_align.alignment = BoxContainer.ALIGNMENT_END
		row_align.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_align.add_child(eb)
		right_equip_col.add_child(row_align)
		equip_buttons[slot_key] = eb

	equip_stats_label = Label.new()
	equip_stats_label.text = "DEF 0"
	equip_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	equip_stats_label.add_theme_font_size_override("font_size", 11)
	equip_stats_label.add_theme_color_override("font_color", Color(0.70, 0.92, 1.0))
	equip_stats_label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.09))
	equip_stats_label.add_theme_constant_override("outline_size", 2)
	right_equip_col.add_child(equip_stats_label)

	var acc_title: Label = Label.new()
	acc_title.text = "ACESSÓRIOS"
	acc_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	acc_title.add_theme_font_size_override("font_size", 11)
	acc_title.add_theme_color_override("font_color", Color(0.84, 0.58, 1.0))
	acc_title.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.09))
	acc_title.add_theme_constant_override("outline_size", 2)
	right_equip_col.add_child(acc_title)

	for ak in ["acc_1", "acc_2", "acc_3", "acc_4", "acc_5"]:
		var acc_key: String = ak
		var ab: Button = _make_equip_slot_button()
		ab.pressed.connect(func() -> void: unequip_requested.emit(acc_key))
		var row_align: HBoxContainer = HBoxContainer.new()
		row_align.alignment = BoxContainer.ALIGNMENT_END
		row_align.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_align.add_child(ab)
		right_equip_col.add_child(row_align)
		equip_buttons[acc_key] = ab


func _build_attributes_panel() -> void:
	attributes_panel = PanelContainer.new()
	attributes_panel.set_anchors_preset(Control.PRESET_CENTER)
	attributes_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	attributes_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	attributes_panel.custom_minimum_size = Vector2(390, 0)
	attributes_panel.visible = false
	attributes_panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.075, 0.13, 0.96), Color(1.0, 0.72, 0.20, 0.90), 10, 2, 16, 12))
	hud_root.add_child(attributes_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	attributes_panel.add_child(vb)

	var title: Label = Label.new()
	title.text = "ATRIBUTOS DO PERSONAGEM"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.25))
	vb.add_child(title)

	core_points_label = Label.new()
	core_points_label.text = "Pontos de Núcleo: 0"
	core_points_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	core_points_label.add_theme_font_size_override("font_size", 12)
	core_points_label.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0))
	vb.add_child(core_points_label)

	attr_buttons.clear()
	for attr_key in ["VIT", "VIG", "FOR", "DES", "INT", "ESP"]:
		var k_str: String = attr_key
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		vb.add_child(row)

		var desc_lbl: Label = Label.new()
		desc_lbl.text = str(ATTR_META.get(k_str, k_str))
		desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc_lbl.add_theme_font_size_override("font_size", 11)
		desc_lbl.add_theme_color_override("font_color", Color(0.84, 0.89, 0.96))
		row.add_child(desc_lbl)

		var abtn: Button = Button.new()
		abtn.custom_minimum_size = Vector2(96, 28)
		abtn.add_theme_font_size_override("font_size", 11)
		abtn.pressed.connect(func() -> void: spend_attr_requested.emit(k_str))
		row.add_child(abtn)
		attr_buttons[k_str] = abtn

	var close_btn: Button = Button.new()
	close_btn.text = "Fechar [C]"
	close_btn.pressed.connect(func() -> void: attributes_panel.visible = false)
	vb.add_child(close_btn)


func _make_slot_button(sz: Vector2 = Vector2(46, 44)) -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = sz
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	btn.expand_icon = false
	btn.clip_text = true
	btn.add_theme_font_size_override("font_size", 10)
	return btn


func _make_bar(fill_col: Color) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(200, 14)
	bar.show_percentage = false
	var bg_sb: StyleBoxFlat = _make_style(Color(0.08, 0.09, 0.14, 0.92), Color(0.20, 0.28, 0.40, 0.8), 4, 1, 0)
	var fill_sb: StyleBoxFlat = StyleBoxFlat.new()
	fill_sb.bg_color = fill_col
	fill_sb.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg_sb)
	bar.add_theme_stylebox_override("fill", fill_sb)
	return bar


func _attach_bar_label(bar: ProgressBar) -> Label:
	var lbl: Label = Label.new()
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.09))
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
	status_label.text = msg
	if continue_btn != null:
		continue_btn.visible = SaveManager.has_save()


func show_hud() -> void:
	menu_root.visible = false
	hud_root.visible = true
	inventory_panel.visible = false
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
	_last_inv_revision = -1
	_last_core_points = -1
	status_label.text = ""


func is_inventory_open() -> bool:
	return hud_root.visible and inventory_panel.visible


func is_any_modal_open() -> bool:
	if not hud_root.visible:
		return false
	return inventory_panel.visible or (attributes_panel != null and attributes_panel.visible) or (settings_panel != null and settings_panel.visible) or (cosmetic_panel != null and cosmetic_panel.visible)


func toggle_inventory() -> void:
	if not hud_root.visible:
		return
	inventory_panel.visible = not inventory_panel.visible
	if top_right_actions != null:
		top_right_actions.visible = inventory_panel.visible
	if not inventory_panel.visible:
		if attributes_panel != null:
			attributes_panel.visible = false
		if settings_panel != null:
			settings_panel.visible = false
		if cosmetic_panel != null:
			cosmetic_panel.visible = false
	_selected_inv_slot = -1
	_last_inv_revision = -1
	_last_core_points = -1


func close_inventory() -> void:
	inventory_panel.visible = false
	if top_right_actions != null:
		top_right_actions.visible = false
	if attributes_panel != null:
		attributes_panel.visible = false
	if settings_panel != null:
		settings_panel.visible = false
	if cosmetic_panel != null:
		cosmetic_panel.visible = false
	_selected_inv_slot = -1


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


func toggle_debug() -> void:
	debug_visible = not debug_visible
	debug_panel.visible = debug_visible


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
	settings_panel.custom_minimum_size = Vector2(360, 0)
	settings_panel.visible = false
	settings_panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.075, 0.13, 0.96), Color(0.0, 0.78, 0.95, 0.90), 10, 2, 16, 12))
	hud_root.add_child(settings_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	settings_panel.add_child(vb)

	var title: Label = Label.new()
	title.text = "CONFIGURAÇÕES"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color(0.0, 0.92, 1.0))
	vb.add_child(title)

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
	cosmetic_panel.custom_minimum_size = Vector2(410, 0)
	cosmetic_panel.visible = false
	cosmetic_panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.075, 0.13, 0.96), Color(0.68, 0.28, 1.0, 0.90), 10, 2, 16, 12))
	hud_root.add_child(cosmetic_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	cosmetic_panel.add_child(vb)

	var title: Label = Label.new()
	title.text = "LOJA COSMÉTICA (ZERO PAY-TO-WIN)"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color(0.85, 0.55, 1.0))
	vb.add_child(title)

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


func show_toast(msg: String) -> void:
	if msg.is_empty():
		return
	toast_label.text = msg
	toast_label.modulate.a = 1.0
	toast_label.visible = true
	_toast_timer = 2.2


func _on_inventory_slot_clicked(idx: int) -> void:
	if _selected_inv_slot == -1:
		var slot: Dictionary = _last_player_ref.inventory.get_slot(idx) if _last_player_ref != null else {}
		var item_id: String = str(slot.get("id", ""))
		if _last_data_ref != null and not item_id.is_empty():
			var it: Dictionary = _last_data_ref.get_item(item_id)
			var kind: String = str(it.get("kind", ""))
			if kind == "armor" or kind == "accessory":
				equip_slot_requested.emit(idx)
				_last_inv_revision = -1
				return
		_selected_inv_slot = idx
		_last_inv_revision = -1
	elif _selected_inv_slot == idx:
		_selected_inv_slot = -1
		_last_inv_revision = -1
	else:
		var from_idx: int = _selected_inv_slot
		_selected_inv_slot = -1
		_last_inv_revision = -1
		swap_slots_requested.emit(from_idx, idx)


func _on_npc_btn_pressed(idx: int) -> void:
	if _active_npc_role == "blacksmith":
		npc_service_requested.emit("blacksmith", "heal_gear" if idx == 1 else "trade_iron")
	elif _active_npc_role == "merchant":
		npc_service_requested.emit("merchant", "buy_potion" if idx == 1 else "buy_seal")


func update_hud(
	player: PlayerEntity,
	data_loader: DataLoader,
	chunk_mgr: ChunkManager,
	day_night: DayNightCycle,
	active_boss: EnemyEntity,
	base_mgr: BaseManager,
	peer_count: int,
	fps: int
) -> void:
	if player == null:
		return
	_last_player_ref = player
	_last_data_ref = data_loader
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
	clock_label.visible = not info_parts.is_empty()
	clock_label.text = " • ".join(info_parts)

	if active_boss != null and active_boss.hp > 0.0:
		boss_panel.visible = true
		var phase_tag: String = " [FASE 2]" if active_boss.phase == 2 else ""
		var stagger_tag: String = " • ATORDOADO!" if active_boss.is_staggered() else ""
		boss_name_label.text = "%s%s%s (%d/%d)" % [active_boss.name, phase_tag, stagger_tag, int(ceilf(active_boss.hp)), int(active_boss.max_hp)]
		boss_hp_bar.max_value = active_boss.max_hp
		boss_hp_bar.value = active_boss.hp
		boss_poise_bar.max_value = active_boss.max_poise
		boss_poise_bar.value = active_boss.poise
	else:
		boss_panel.visible = false

	# Update 9-slot Hotbar
	for i in range(slot_buttons.size()):
		var btn: Button = slot_buttons[i]
		var slot: Dictionary = player.inventory.get_slot(i)
		var item_id: String = str(slot.get("id", ""))
		var cnt: int = int(slot.get("count", 0))
		btn.icon = _get_item_icon(item_id, data_loader)
		if cnt > 1:
			btn.text = "%d:%d" % [i + 1, cnt]
		else:
			btn.text = "%d" % (i + 1)
		btn.tooltip_text = _format_item_tooltip(item_id, cnt, data_loader, player)
		btn.modulate = Color(0.55, 0.98, 1.0) if i == player.selected_slot else Color.WHITE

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

	if debug_visible:
		var tx: int = floori(player.pos.x / 16.0)
		var ty: int = floori(player.pos.y / 16.0)
		var cc: Vector2i = ChunkManager.world_to_chunk(tx, ty)
		debug_label.text = "FPS: %d | Tile: (%d, %d) | Chunk: %s\nPeers: %d | iFrame: %.2f" % [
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
		else:
			btn.icon = _get_item_icon(eq_id, data_loader)
			btn.modulate = Color.WHITE
			btn.tooltip_text = _format_item_tooltip(eq_id, 1, data_loader, player)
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


func _refresh_inventory_grid(player: PlayerEntity, data_loader: DataLoader) -> void:
	for i in range(inv_slot_buttons.size()):
		var btn: Button = inv_slot_buttons[i]
		var slot: Dictionary = player.inventory.get_slot(i)
		var item_id: String = str(slot.get("id", ""))
		var cnt: int = int(slot.get("count", 0))
		btn.icon = _get_item_icon(item_id, data_loader)
		btn.text = "x%d" % cnt if cnt > 1 else ""
		btn.tooltip_text = _format_item_tooltip(item_id, cnt, data_loader, player)
		if i == _selected_inv_slot:
			btn.modulate = Color(0.3, 0.95, 1.0)
		elif i < Inventory.HOTBAR_SIZE:
			btn.modulate = Color(0.92, 0.98, 1.0)
		else:
			btn.modulate = Color.WHITE

	if _selected_inv_slot >= 0:
		var sel: Dictionary = player.inventory.get_slot(_selected_inv_slot)
		var sid: String = str(sel.get("id", ""))
		var scnt: int = int(sel.get("count", 0))
		inv_detail_label.text = _format_item_tooltip(sid, scnt, data_loader, player).replace("\n", " • ") if not sid.is_empty() else "Slot vazio — clique em outro slot para mover."
	else:
		inv_detail_label.text = "Clique em 2 slots para trocar, ou em Armadura/Acessório para equipar."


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
		child.queue_free()

	var avail: Array[Dictionary] = CraftingSystem.get_available_recipes(player, chunk_mgr, data_loader)
	for entry in avail:
		var r: Dictionary = entry["recipe"]
		var can_make: bool = bool(entry["can_craft"])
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
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.clip_text = true
		btn.disabled = not can_make
		btn.text = "%s x%d  (%s)" % [out_name, out_amt, ", ".join(ing_parts)]
		btn.tooltip_text = _format_item_tooltip(out_id, out_amt, data_loader, player)
		btn.add_theme_font_size_override("font_size", 11)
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

	var atlas: AtlasTexture = null
	var ic: Variant = it.get("icon_coords", null)
	if typeof(ic) == TYPE_ARRAY and ic.size() == 2 and _items_tex != null:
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
