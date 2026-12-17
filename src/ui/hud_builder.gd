class_name HudBuilder
extends CanvasLayer

## Code-first UI: start menu, minimal HUD, Boss Bar, 36-slot backpack + crafting + 6 attributes.

signal solo_requested(seed_val: int)
signal continue_requested()
signal save_requested()
signal host_requested(seed_val: int, port: int)
signal join_requested(ip: String, port: int)
signal quit_to_menu_requested()
signal slot_selected(idx: int)
signal swap_slots_requested(idx_a: int, idx_b: int)
signal craft_requested(recipe_id: String)
signal spend_attr_requested(attr_key: String)
signal debug_action_requested(action: String, arg: String)

var menu_root: Control
var continue_btn: Button
var hud_root: Control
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
var ip_input: LineEdit
var port_input: LineEdit

var hp_bar: ProgressBar
var stamina_bar: ProgressBar
var energy_bar: ProgressBar
var slot_buttons: Array[Button] = []
var debug_visible: bool = false

# Inventory, Attributes & Crafting panel
var inventory_panel: PanelContainer
var inv_slot_buttons: Array[Button] = []
var inv_detail_label: Label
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
var _toast_timer: float = 0.0


func setup() -> void:
	layer = 10
	_tiles_tex = ArtLoader.load_texture("res://assets/tileset.png")
	_items_tex = ArtLoader.load_texture("res://assets/items.png")
	_build_menu()
	_build_hud()
	_build_inventory_panel()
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


func _build_menu() -> void:
	menu_root = Control.new()
	menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(menu_root)

	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.055, 0.05, 0.10, 0.96)
	menu_root.add_child(bg)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_root.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(360, 0)
	center.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title: Label = Label.new()
	title.text = "NEODEEP"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color(0.0, 0.90, 1.0))
	vbox.add_child(title)

	var sub: Label = Label.new()
	sub.text = "Marco 1 • Vertical Slice"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(0.75, 0.80, 0.90))
	vbox.add_child(sub)

	continue_btn = Button.new()
	continue_btn.text = "Continuar Mundo Salvo"
	continue_btn.pressed.connect(func() -> void: continue_requested.emit())
	vbox.add_child(continue_btn)

	seed_input = LineEdit.new()
	seed_input.text = "2026"
	seed_input.placeholder_text = "Seed do Mundo"
	vbox.add_child(seed_input)

	var solo_btn: Button = Button.new()
	solo_btn.text = "Novo Mundo Solo"
	solo_btn.pressed.connect(func() -> void: solo_requested.emit(_parse_seed()))
	vbox.add_child(solo_btn)

	var sep: HSeparator = HSeparator.new()
	vbox.add_child(sep)

	var coop_row: HBoxContainer = HBoxContainer.new()
	coop_row.add_theme_constant_override("separation", 6)
	vbox.add_child(coop_row)

	ip_input = LineEdit.new()
	ip_input.text = "127.0.0.1"
	ip_input.placeholder_text = "IP do Host"
	ip_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coop_row.add_child(ip_input)

	port_input = LineEdit.new()
	port_input.text = "7777"
	port_input.placeholder_text = "Porta"
	port_input.custom_minimum_size = Vector2(72, 0)
	coop_row.add_child(port_input)

	var host_btn: Button = Button.new()
	host_btn.text = "Hospedar Co-op"
	host_btn.pressed.connect(func() -> void: host_requested.emit(_parse_seed(), _parse_port()))
	vbox.add_child(host_btn)

	var join_btn: Button = Button.new()
	join_btn.text = "Entrar Co-op"
	join_btn.pressed.connect(func() -> void: join_requested.emit(ip_input.text.strip_edges(), _parse_port()))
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
	add_child(hud_root)

	# Top-left bars (HP / Stamina / Energy) + Clock
	var bars_box: VBoxContainer = VBoxContainer.new()
	bars_box.position = Vector2(14, 14)
	bars_box.custom_minimum_size = Vector2(210, 0)
	bars_box.add_theme_constant_override("separation", 4)
	hud_root.add_child(bars_box)

	hp_bar = _make_bar(Color(0.88, 0.22, 0.34))
	stamina_bar = _make_bar(Color(0.18, 0.82, 0.42))
	energy_bar = _make_bar(Color(0.0, 0.82, 1.0))
	bars_box.add_child(hp_bar)
	bars_box.add_child(stamina_bar)
	bars_box.add_child(energy_bar)

	clock_label = Label.new()
	clock_label.text = "08:00 • Dia"
	clock_label.add_theme_font_size_override("font_size", 12)
	clock_label.add_theme_color_override("font_color", Color(0.90, 0.94, 1.0))
	bars_box.add_child(clock_label)

	# Top-center Boss Health & Poise Bar
	boss_panel = VBoxContainer.new()
	boss_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_panel.offset_left = -220
	boss_panel.offset_top = 14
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

	# Top-right action buttons (Salvar + Mochila + Menu)
	var top_right: HBoxContainer = HBoxContainer.new()
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -290
	top_right.offset_top = 12
	top_right.offset_right = -14
	top_right.offset_bottom = 44
	top_right.alignment = BoxContainer.ALIGNMENT_END
	top_right.add_theme_constant_override("separation", 6)
	hud_root.add_child(top_right)

	var save_btn: Button = Button.new()
	save_btn.text = "Salvar"
	save_btn.pressed.connect(func() -> void: save_requested.emit())
	top_right.add_child(save_btn)

	var bag_btn: Button = Button.new()
	bag_btn.text = "Mochila [Tab]"
	bag_btn.pressed.connect(toggle_inventory)
	top_right.add_child(bag_btn)

	var exit_btn: Button = Button.new()
	exit_btn.text = "Menu"
	exit_btn.pressed.connect(func() -> void: quit_to_menu_requested.emit())
	top_right.add_child(exit_btn)

	# Discreet feedback toast above hotbar
	toast_label = Label.new()
	toast_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast_label.offset_left = -240
	toast_label.offset_top = -98
	toast_label.offset_right = 240
	toast_label.offset_bottom = -72
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_color_override("font_color", Color(0.50, 0.95, 1.0))
	toast_label.visible = false
	hud_root.add_child(toast_label)

	# Bottom-center 9-slot Hotbar
	var center_bottom: HBoxContainer = HBoxContainer.new()
	center_bottom.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	center_bottom.offset_left = -288
	center_bottom.offset_top = -64
	center_bottom.offset_right = 288
	center_bottom.offset_bottom = -14
	center_bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	center_bottom.add_theme_constant_override("separation", 4)
	hud_root.add_child(center_bottom)

	slot_buttons.clear()
	for i in range(Inventory.HOTBAR_SIZE):
		var idx: int = i
		var btn: Button = _make_slot_button()
		btn.pressed.connect(func() -> void: slot_selected.emit(idx))
		center_bottom.add_child(btn)
		slot_buttons.append(btn)

	# Interactive F3 debug panel (telemetry + spawn enemies/boss/utilities)
	debug_panel = PanelContainer.new()
	debug_panel.position = Vector2(14, 96)
	debug_panel.visible = false
	var dbg_style: StyleBoxFlat = StyleBoxFlat.new()
	dbg_style.bg_color = Color(0.06, 0.07, 0.12, 0.88)
	dbg_style.border_color = Color(0.0, 0.72, 0.88, 0.75)
	dbg_style.set_border_width_all(1)
	dbg_style.set_content_margin_all(8)
	debug_panel.add_theme_stylebox_override("panel", dbg_style)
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
		["Limpar Bixos", "clear_enemies", ""],
		["Dia / Noite", "toggle_time", ""],
		["Curar Tudo", "full_heal", ""],
		["+5 Núcleo", "add_core_points", "5"],
		["Kit Combate", "give_combat_kit", ""]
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


func _build_inventory_panel() -> void:
	inventory_panel = PanelContainer.new()
	inventory_panel.set_anchors_preset(Control.PRESET_CENTER)
	inventory_panel.offset_left = -445
	inventory_panel.offset_top = -235
	inventory_panel.offset_right = 445
	inventory_panel.offset_bottom = 235
	inventory_panel.visible = false

	var panel_style: StyleBoxFlat = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.08, 0.08, 0.14, 0.94)
	panel_style.border_color = Color(0.0, 0.72, 0.88, 0.9)
	panel_style.set_border_width_all(2)
	panel_style.set_content_margin_all(12)
	inventory_panel.add_theme_stylebox_override("panel", panel_style)
	hud_root.add_child(inventory_panel)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 16)
	inventory_panel.add_child(hbox)

	# Left: 36-slot backpack grid (9x4) + 6 Attributes
	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.add_theme_constant_override("separation", 8)
	hbox.add_child(left_col)

	var inv_title: Label = Label.new()
	inv_title.text = "MOCHILA (Linha 1 = Hotbar)"
	inv_title.add_theme_color_override("font_color", Color(0.50, 0.95, 1.0))
	left_col.add_child(inv_title)

	var grid: GridContainer = GridContainer.new()
	grid.columns = Inventory.HOTBAR_SIZE
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	left_col.add_child(grid)

	inv_slot_buttons.clear()
	for i in range(Inventory.TOTAL_SLOTS):
		var idx: int = i
		var btn: Button = _make_slot_button()
		btn.pressed.connect(func() -> void: _on_inventory_slot_clicked(idx))
		grid.add_child(btn)
		inv_slot_buttons.append(btn)

	inv_detail_label = Label.new()
	inv_detail_label.text = "Clique em 2 slots para trocar ou empilhar."
	inv_detail_label.add_theme_color_override("font_color", Color(0.80, 0.84, 0.92))
	left_col.add_child(inv_detail_label)

	var hsep: HSeparator = HSeparator.new()
	left_col.add_child(hsep)

	core_points_label = Label.new()
	core_points_label.text = "Atributos (Pontos de Núcleo: 0)"
	core_points_label.add_theme_font_size_override("font_size", 12)
	core_points_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.25))
	left_col.add_child(core_points_label)

	var attr_row: HBoxContainer = HBoxContainer.new()
	attr_row.add_theme_constant_override("separation", 6)
	left_col.add_child(attr_row)
	for attr_key in ["VIT", "VIG", "FOR", "DES", "INT", "ESP"]:
		var k_str: String = attr_key
		var abtn: Button = Button.new()
		abtn.custom_minimum_size = Vector2(78, 28)
		abtn.add_theme_font_size_override("font_size", 11)
		abtn.pressed.connect(func() -> void: spend_attr_requested.emit(k_str))
		attr_row.add_child(abtn)
		attr_buttons[k_str] = abtn

	var vsep: VSeparator = VSeparator.new()
	hbox.add_child(vsep)

	# Right: Crafting & Nearby stations
	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 6)
	hbox.add_child(right_col)

	var craft_title: Label = Label.new()
	craft_title.text = "CRAFTING"
	craft_title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.25))
	right_col.add_child(craft_title)

	stations_label = Label.new()
	stations_label.text = "Estações: Mão"
	stations_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stations_label.add_theme_font_size_override("font_size", 12)
	stations_label.add_theme_color_override("font_color", Color(0.65, 0.92, 0.78))
	right_col.add_child(stations_label)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(310, 320)
	right_col.add_child(scroll)

	craft_list = VBoxContainer.new()
	craft_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	craft_list.add_theme_constant_override("separation", 4)
	scroll.add_child(craft_list)


func _make_slot_button() -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(56, 46)
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.expand_icon = false
	btn.add_theme_font_size_override("font_size", 11)
	return btn


func _make_bar(fill_col: Color) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(200, 14)
	bar.show_percentage = false
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = fill_col
	bar.add_theme_stylebox_override("fill", sb)
	return bar


func show_menu(msg: String = "") -> void:
	menu_root.visible = true
	hud_root.visible = false
	inventory_panel.visible = false
	debug_panel.visible = false
	_selected_inv_slot = -1
	status_label.text = msg
	if continue_btn != null:
		continue_btn.visible = SaveManager.has_save()


func show_hud() -> void:
	menu_root.visible = false
	hud_root.visible = true
	inventory_panel.visible = false
	debug_panel.visible = debug_visible
	_selected_inv_slot = -1
	_last_inv_revision = -1
	_last_core_points = -1
	status_label.text = ""


func is_inventory_open() -> bool:
	return hud_root.visible and inventory_panel.visible


func toggle_inventory() -> void:
	if not hud_root.visible:
		return
	inventory_panel.visible = not inventory_panel.visible
	_selected_inv_slot = -1
	_last_inv_revision = -1
	_last_core_points = -1


func close_inventory() -> void:
	inventory_panel.visible = false
	_selected_inv_slot = -1


func toggle_debug() -> void:
	debug_visible = not debug_visible
	debug_panel.visible = debug_visible


func is_pointer_over_debug() -> bool:
	if not hud_root.visible or not debug_panel.visible:
		return false
	return debug_panel.get_global_rect().has_point(hud_root.get_viewport().get_mouse_position())


func show_toast(msg: String) -> void:
	if msg.is_empty():
		return
	toast_label.text = msg
	toast_label.modulate.a = 1.0
	toast_label.visible = true
	_toast_timer = 2.2


func _on_inventory_slot_clicked(idx: int) -> void:
	if _selected_inv_slot == -1:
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


func update_hud(
	player: PlayerEntity,
	data_loader: DataLoader,
	chunk_mgr: ChunkManager,
	day_night: DayNightCycle,
	active_boss: EnemyEntity,
	peer_count: int,
	fps: int
) -> void:
	if player == null:
		return
	hp_bar.max_value = player.max_hp
	hp_bar.value = player.hp
	stamina_bar.max_value = player.max_stamina
	stamina_bar.value = player.stamina
	energy_bar.max_value = player.max_energy
	energy_bar.value = player.energy

	if day_night != null:
		clock_label.text = day_night.get_clock_string()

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
			btn.text = "%d\nx%d" % [i + 1, cnt]
		else:
			btn.text = "%d" % (i + 1)
		btn.tooltip_text = _format_item_tooltip(item_id, cnt, data_loader)
		btn.modulate = Color(0.55, 0.98, 1.0) if i == player.selected_slot else Color.WHITE

	# Update Backpack + Attributes + Crafting when open and dirty
	if inventory_panel.visible:
		var stations: Dictionary = CraftingSystem.get_nearby_stations(player.pos, chunk_mgr, data_loader)
		var st_keys: Array = stations.keys()
		st_keys.sort()
		var st_sig: String = ",".join(st_keys)
		if player.inventory.revision != _last_inv_revision or st_sig != _last_stations_key or player.core_points != _last_core_points:
			_last_inv_revision = player.inventory.revision
			_last_stations_key = st_sig
			_last_core_points = player.core_points
			_refresh_inventory_grid(player, data_loader)
			_refresh_attributes(player)
			_refresh_crafting_list(player, chunk_mgr, data_loader, stations)

	if debug_visible:
		var tx: int = floori(player.pos.x / 16.0)
		var ty: int = floori(player.pos.y / 16.0)
		var cc: Vector2i = ChunkManager.world_to_chunk(tx, ty)
		debug_label.text = "FPS: %d | Tile: (%d, %d) | Chunk: %s\nPeers: %d | iFrame: %.2f" % [
			fps, tx, ty, str(cc), peer_count, player.iframe_timer
		]


func _refresh_attributes(player: PlayerEntity) -> void:
	core_points_label.text = "Atributos (Pontos de Núcleo: %d)" % player.core_points
	for k_val in attr_buttons.keys():
		var k: String = str(k_val)
		var btn: Button = attr_buttons[k] as Button
		var val: int = int(player.attributes.get(k, 10))
		btn.text = "%s %d +" % [k, val] if player.core_points > 0 else "%s %d" % [k, val]
		btn.disabled = player.core_points <= 0


func _refresh_inventory_grid(player: PlayerEntity, data_loader: DataLoader) -> void:
	for i in range(inv_slot_buttons.size()):
		var btn: Button = inv_slot_buttons[i]
		var slot: Dictionary = player.inventory.get_slot(i)
		var item_id: String = str(slot.get("id", ""))
		var cnt: int = int(slot.get("count", 0))
		btn.icon = _get_item_icon(item_id, data_loader)
		btn.text = "x%d" % cnt if cnt > 1 else ""
		btn.tooltip_text = _format_item_tooltip(item_id, cnt, data_loader)
		if i == _selected_inv_slot:
			btn.modulate = Color(0.3, 0.95, 1.0)
		elif i < Inventory.HOTBAR_SIZE:
			btn.modulate = Color(0.95, 0.95, 0.85)
		else:
			btn.modulate = Color.WHITE

	if _selected_inv_slot >= 0:
		var sel: Dictionary = player.inventory.get_slot(_selected_inv_slot)
		var sid: String = str(sel.get("id", ""))
		var scnt: int = int(sel.get("count", 0))
		inv_detail_label.text = "Selecionado: " + (_format_item_tooltip(sid, scnt, data_loader) if not sid.is_empty() else "Slot vazio")
	else:
		inv_detail_label.text = "Clique em 2 slots para trocar ou empilhar."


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
		btn.disabled = not can_make
		btn.text = "%s x%d\n  %s" % [out_name, out_amt, " | ".join(ing_parts)]
		btn.add_theme_font_size_override("font_size", 11)
		btn.pressed.connect(func() -> void: craft_requested.emit(rid))
		craft_list.add_child(btn)


func _format_item_tooltip(item_id: String, count: int, data_loader: DataLoader) -> String:
	if item_id.is_empty() or count <= 0:
		return "Vazio"
	if data_loader == null or not data_loader.items_by_id.has(item_id):
		return "%s x%d" % [item_id, count]
	var it: Dictionary = data_loader.get_item(item_id)
	var title: String = "%s (x%d)" % [str(it.get("name", item_id)), count]
	if it.has("tool_power"):
		title += " • Poder %d" % int(it["tool_power"])
	elif it.has("damage"):
		title += " • Dano %d" % int(it["damage"])
	elif it.has("heal"):
		title += " • Cura +%d" % int(it["heal"])
	return title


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
