extends Node

## Neodeep bootstrap: wires DataLoader, NetSession, WorldRenderer, HudBuilder, and 60Hz loop.

var data_loader: DataLoader
var settings_mgr: SettingsManager
var cosmetic_store: CosmeticStore
var sfx_engine: SfxEngine
var vfx_mgr: VfxManager = VfxManager.new()
var net_session: NetSession
var world_renderer: WorldRenderer
var hud: HudBuilder
var camera: Camera2D
var sky_layer: CanvasLayer
var sky_rect: ColorRect
var parallax_bg: _SurfaceParallaxControl

var input_state: InputState = InputState.new()
var _last_player_chunks: Dictionary = {} # peer_id -> Vector2i
var _last_parallax_scroll: float = -1.0
var _last_parallax_tint: Color = Color(-1, -1, -1, -1)
var _net_sync_accum: float = 0.0
var _mine_cooldown: float = 0.0
var _place_cooldown: float = 0.0
var _attack_cooldown: float = 0.0


func _ready() -> void:
	data_loader = DataLoader.new()
	data_loader.load_all()
	settings_mgr = SettingsManager.new()
	settings_mgr.load_settings()
	cosmetic_store = CosmeticStore.new()
	cosmetic_store.load_catalog()

	sfx_engine = SfxEngine.new()
	sfx_engine.name = "SfxEngine"
	add_child(sfx_engine)
	sfx_engine.setup(settings_mgr.master_volume)

	# Sky backdrop behind world
	sky_layer = CanvasLayer.new()
	sky_layer.layer = -10
	add_child(sky_layer)
	sky_rect = ColorRect.new()
	sky_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky_rect.color = Color(0.369, 0.620, 0.902, 1.0)
	sky_layer.add_child(sky_rect)

	world_renderer = WorldRenderer.new()
	world_renderer.name = "WorldRenderer"
	add_child(world_renderer)
	world_renderer.setup(data_loader)

	parallax_bg = _SurfaceParallaxControl.new()
	parallax_bg.name = "SurfaceParallax"
	parallax_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	parallax_bg.tex = world_renderer._bg_surface_tex
	sky_layer.add_child(parallax_bg)

	camera = Camera2D.new()
	camera.name = "MainCamera"
	camera.zoom = Vector2(2.0, 2.0)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 10.0
	add_child(camera)

	net_session = NetSession.new()
	net_session.name = "NetSession"
	add_child(net_session)
	net_session.setup(data_loader)
	net_session.session_started.connect(_on_session_started)
	net_session.session_failed.connect(_on_session_failed)

	hud = HudBuilder.new()
	hud.name = "HudBuilder"
	add_child(hud)
	hud.setup(settings_mgr, cosmetic_store)
	hud.solo_requested.connect(func(s: int, flat: bool, wt: String) -> void: net_session.start_solo(s, flat, wt))
	hud.continue_requested.connect(func() -> void: net_session.load_saved_world("world_1"))
	hud.save_requested.connect(func() -> void: net_session.save_current_world("world_1"))
	hud.host_requested.connect(func(s: int, p: int, flat: bool, wt: String) -> void: net_session.host_coop(s, p, flat, wt))
	hud.join_requested.connect(func(ip: String, p: int) -> void: net_session.join_coop(ip, p))
	hud.quit_to_menu_requested.connect(_on_quit_to_menu)
	hud.settings_changed.connect(func() -> void:
		settings_mgr.save_settings()
		sfx_engine.set_volume(settings_mgr.master_volume)
	)
	hud.slot_selected.connect(func(idx: int) -> void: input_state.hotbar_slot = idx)
	hud.swap_slots_requested.connect(func(a: int, b: int) -> void: net_session.request_swap_slots(a, b))
	hud.inv_left_click_requested.connect(func(idx: int) -> void: net_session.request_inv_left_click(idx))
	hud.inv_take_one_requested.connect(func(idx: int) -> void: net_session.request_inv_take_one(idx))
	hud.inv_trash_click_requested.connect(func() -> void: net_session.request_inv_trash_click())
	hud.inv_trash_slot_requested.connect(func(idx: int) -> void: net_session.request_inv_trash_slot(idx))
	hud.drop_cursor_requested.connect(func() -> void: net_session.request_drop_cursor())
	hud.return_cursor_requested.connect(func() -> void: net_session.request_return_cursor())
	hud.craft_requested.connect(func(rid: String) -> void: net_session.request_craft(rid))
	hud.spend_attr_requested.connect(func(ak: String) -> void: net_session.request_spend_attribute(ak))
	hud.debug_action_requested.connect(func(act: String, arg: String) -> void:
		if act == "toggle_hud_numbers":
			hud.set_show_resource_numbers(not hud.show_resource_numbers)
			hud.show_toast("Números HUD: " + ("ON" if hud.show_resource_numbers else "OFF"))
		else:
			net_session.request_debug_action(act, arg)
	)
	hud.equip_slot_requested.connect(func(idx: int) -> void: net_session.request_equip_slot(idx))
	hud.unequip_requested.connect(func(sk: String) -> void: net_session.request_unequip(sk))
	hud.quick_stack_requested.connect(func() -> void: net_session.request_quick_stack())
	hud.take_chest_requested.connect(func() -> void: net_session.request_take_chest_item())
	hud.npc_service_requested.connect(func(r: String, a: String) -> void: net_session.request_npc_service(r, a))
	net_session.feedback_message.connect(_on_feedback_msg)
	net_session.block_changed.connect(_on_block_changed)


func _on_feedback_msg(msg: String) -> void:
	hud.show_toast(msg)
	if "PARRY" in msg:
		sfx_engine.play("parry")
		vfx_mgr.add_shake(4.5)
	elif "FASE 2" in msg or "despertou" in msg:
		sfx_engine.play("boss_roar")
		vfx_mgr.add_shake(7.0)
	elif "Cura" in msg or "+%d HP" in msg:
		sfx_engine.play("heal")


func _on_block_changed(wx: int, wy: int, block_id: int, _is_wall: bool) -> void:
	var wpos: Vector2 = Vector2((float(wx) + 0.5) * 16.0, (float(wy) + 0.5) * 16.0)
	if block_id == 0:
		sfx_engine.play("break")
		vfx_mgr.spawn_block_break(wpos, Color(0.75, 0.80, 0.90))
	else:
		sfx_engine.play("place")
		vfx_mgr.spawn_burst(wpos, Color(0.0, 0.85, 1.0), 4, 45.0)


func _on_session_started(_is_host: bool, _seed_val: int) -> void:
	_last_player_chunks.clear()
	hud.show_hud()
	var lp: PlayerEntity = net_session.get_local_player()
	if lp != null and net_session.chunk_mgr != null:
		net_session.chunk_mgr.ensure_chunks_around(lp.pos, 2)
		camera.position = lp.pos


func _on_session_failed(reason: String) -> void:
	world_renderer.clear_world()
	hud.show_menu(reason)


func _on_quit_to_menu() -> void:
	_last_player_chunks.clear()
	if net_session.is_active and net_session.is_host:
		net_session.save_current_world("world_1")
	net_session.stop_session()
	world_renderer.clear_world()
	hud.show_menu()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo:
			if kev.keycode == KEY_F3:
				hud.toggle_debug()
			elif kev.keycode == KEY_TAB or kev.keycode == KEY_E or kev.keycode == KEY_I:
				if net_session.is_active:
					hud.toggle_inventory()
			elif kev.keycode == KEY_C:
				if net_session.is_active:
					hud.toggle_attributes()
			elif kev.keycode == KEY_ESCAPE:
				if hud.is_any_modal_open():
					hud.close_inventory()
			elif kev.keycode == KEY_DELETE:
				if net_session.is_active and hud.is_inventory_open():
					hud.handle_delete_key()
			elif kev.keycode == KEY_F:
				if net_session.is_active and not hud.is_any_modal_open():
					net_session.request_parry()
			elif kev.keycode == KEY_R:
				if net_session.is_active and not hud.is_any_modal_open():
					var lp_r: PlayerEntity = net_session.get_local_player()
					if lp_r != null:
						var next_v: int = lp_r.cycle_place_variant()
						hud.show_toast("Variação do bloco: %d/4" % (next_v + 1))
			elif kev.keycode == KEY_EQUAL or kev.keycode == KEY_KP_ADD:
				var z_in: float = roundf(clampf(camera.zoom.x + 1.0, 1.0, 3.0))
				camera.zoom = Vector2(z_in, z_in)
			elif kev.keycode == KEY_MINUS or kev.keycode == KEY_KP_SUBTRACT:
				var z_out: float = roundf(clampf(camera.zoom.x - 1.0, 1.0, 3.0))
				camera.zoom = Vector2(z_out, z_out)
			elif kev.keycode == KEY_Q:
				if net_session.is_active and not hud.is_any_modal_open():
					var lp: PlayerEntity = net_session.get_local_player()
					if lp != null:
						net_session.request_drop_slot(lp.selected_slot, kev.ctrl_pressed)
			elif kev.keycode >= KEY_1 and kev.keycode <= KEY_9:
				input_state.hotbar_slot = kev.keycode - KEY_1
			elif kev.keycode == KEY_SPACE or kev.keycode == KEY_W or kev.keycode == KEY_UP:
				input_state.jump_pressed = true
			elif kev.keycode == KEY_SHIFT:
				input_state.dodge_pressed = true
		elif not kev.pressed:
			if kev.keycode == KEY_SPACE or kev.keycode == KEY_W or kev.keycode == KEY_UP:
				input_state.jump_released = true
	elif event is InputEventMouseButton:
		var mev: InputEventMouseButton = event as InputEventMouseButton
		var lp: PlayerEntity = net_session.get_local_player()
		if mev.pressed and lp != null and not hud.is_any_modal_open():
			if mev.button_index == MOUSE_BUTTON_WHEEL_UP:
				input_state.hotbar_slot = posmod(lp.selected_slot - 1, Inventory.HOTBAR_SIZE)
			elif mev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				input_state.hotbar_slot = posmod(lp.selected_slot + 1, Inventory.HOTBAR_SIZE)


func _physics_process(dt: float) -> void:
	if not net_session.is_active or net_session.chunk_mgr == null:
		return

	var lp: PlayerEntity = net_session.get_local_player()
	if lp == null:
		return

	var inv_open: bool = hud.is_any_modal_open()
	var ui_blocks_mouse: bool = inv_open or hud.is_pointer_over_debug()

	# Sample continuous inputs into abstract InputState
	var mx: float = 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		mx -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		mx += 1.0
	input_state.move_x = mx
	var my: float = 0.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		my -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		my += 1.0
	input_state.move_y = my
	input_state.jump_held = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	input_state.primary_held = (not ui_blocks_mouse) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	input_state.secondary_held = (not ui_blocks_mouse) and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	input_state.aim_world = world_renderer.get_global_mouse_position()
	if hud.apply_touch_to_input(input_state):
		net_session.request_parry()

	# Keep chunks loaded around all players (only scan when a player crosses a chunk boundary)
	for p_val in net_session.players.values():
		var pl: PlayerEntity = p_val as PlayerEntity
		var p_cc: Vector2i = ChunkManager.world_to_chunk(floori(pl.pos.x / 16.0), floori(pl.pos.y / 16.0))
		if not _last_player_chunks.has(pl.peer_id) or _last_player_chunks[pl.peer_id] != p_cc:
			_last_player_chunks[pl.peer_id] = p_cc
			net_session.chunk_mgr.ensure_chunks_around(pl.pos, 2)

	GridPhysics.step_player(lp, input_state, net_session.chunk_mgr, dt)
	if lp.last_fall_damage > 0.0:
		hud.show_toast("Dano de queda: -%d HP" % int(roundf(lp.last_fall_damage)))
		sfx_engine.play("hurt")
		vfx_mgr.add_shake(minf(8.0, lp.last_fall_damage * 0.25))
		vfx_mgr.spawn_floating_text(lp.pos + Vector2(0, -24), "-%d" % int(roundf(lp.last_fall_damage)), Color(1.0, 0.35, 0.45))
	if input_state.dodge_pressed and lp.dodge_timer > 0.0:
		sfx_engine.play("dodge")
		vfx_mgr.spawn_burst(lp.pos, Color(0.0, 0.90, 1.0), 6, 75.0)
	input_state.reset_edges()

	vfx_mgr.step(dt)
	net_session.step_simulation(dt)
	camera.position = lp.pos.round()
	camera.offset = vfx_mgr.get_shake_offset().round() if settings_mgr.screen_shake else Vector2.ZERO

	# Sky tint blends Day/Night cycle with subterranean biomes
	var day_sky: Color = net_session.day_night.get_sky_color() if net_session.day_night != null else Color(0.369, 0.620, 0.902)
	var surf_y: int = net_session.chunk_mgr.world_gen.get_surface_y(floori(lp.pos.x / 16.0))
	var depth_tiles: float = lp.pos.y / 16.0 - float(surf_y)
	if depth_tiles < 15.0:
		sky_rect.color = day_sky
	elif depth_tiles < 85.0:
		var t1: float = clampf((depth_tiles - 15.0) / 30.0, 0.0, 1.0)
		sky_rect.color = day_sky.lerp(Color(0.118, 0.133, 0.188), t1)
	elif depth_tiles < 180.0:
		var t2: float = clampf((depth_tiles - 85.0) / 25.0, 0.0, 1.0)
		sky_rect.color = Color(0.118, 0.133, 0.188).lerp(Color(0.039, 0.102, 0.180), t2)
	else:
		var t3: float = clampf((depth_tiles - 180.0) / 25.0, 0.0, 1.0)
		sky_rect.color = Color(0.039, 0.102, 0.180).lerp(Color(0.051, 0.024, 0.102), t3)

	if parallax_bg != null:
		if depth_tiles >= 22.0:
			parallax_bg.visible = false
		else:
			parallax_bg.visible = true
			var next_scroll: float = fposmod(camera.position.x * 0.20, 480.0)
			var p_alpha: float = 1.0 - clampf((depth_tiles - 8.0) / 14.0, 0.0, 1.0)
			var amb: Color = net_session.day_night.get_ambient_sky_light() if net_session.day_night != null else Color.WHITE
			var next_tint: Color = Color(amb.r, amb.g, amb.b, p_alpha)
			if absf(next_scroll - _last_parallax_scroll) > 0.25 or next_tint != _last_parallax_tint:
				_last_parallax_scroll = next_scroll
				_last_parallax_tint = next_tint
				parallax_bg.scroll_x = next_scroll
				parallax_bg.tint = next_tint
				parallax_bg.queue_redraw()

	# Tile interaction & Combat
	var cursor_tile: Vector2i = Vector2i(floori(input_state.aim_world.x / 16.0), floori(input_state.aim_world.y / 16.0))
	var tile_center: Vector2 = Vector2((float(cursor_tile.x) + 0.5) * 16.0, (float(cursor_tile.y) + 0.5) * 16.0)
	var cursor_valid: bool = (not ui_blocks_mouse) and lp.pos.distance_to(tile_center) <= NetSession.MAX_REACH_TILES * 16.0
	var cursor_can_mine: bool = true
	var block_hovered: bool = false
	if cursor_valid:
		var bid_under: int = net_session.chunk_mgr.get_block_at(cursor_tile.x, cursor_tile.y)
		var wid_under: int = net_session.chunk_mgr.get_wall_at(cursor_tile.x, cursor_tile.y)
		var holding_hammer: bool = lp.get_selected_wall_power(data_loader) > 0
		block_hovered = (bid_under > 0) or (holding_hammer and wid_under > 0)
		if bid_under > 0:
			var bdef: Dictionary = data_loader.get_block(bid_under)
			cursor_can_mine = lp.get_selected_tool_power(data_loader) >= int(bdef.get("hardness", 1))

	var sel_id: String = lp.get_selected_item_id()
	var sel_def: Dictionary = data_loader.get_item(sel_id)
	var sel_kind: String = str(sel_def.get("kind", ""))
	var is_combat_or_use: bool = sel_kind in ["weapon", "consumable", "summon", "core", "respec"]

	_mine_cooldown = maxf(0.0, _mine_cooldown - dt)
	_place_cooldown = maxf(0.0, _place_cooldown - dt)
	_attack_cooldown = maxf(0.0, _attack_cooldown - dt)

	if input_state.primary_held:
		if is_combat_or_use:
			if _attack_cooldown <= 0.0 and lp.attack_cooldown <= 0.0:
				var req_res: Dictionary = lp.meets_item_requirements(sel_def)
				if sel_kind == "weapon" and not bool(req_res["ok"]):
					hud.show_toast("Requisito: " + str(req_res["missing"]))
					_attack_cooldown = 0.35
				else:
					net_session.request_attack(input_state.aim_world)
					var use_sfx: String = str(sel_def.get("sfx", "swing" if sel_kind == "weapon" else "potion"))
					var use_dur: float = float(sel_def.get("use_duration", 0.28))
					lp.trigger_attack_anim(use_dur, sel_id)
					sfx_engine.play(use_sfx)
					if sel_kind == "weapon":
						vfx_mgr.add_shake(1.8)
					_attack_cooldown = float(sel_def.get("attack_cooldown", 0.28))
		elif _mine_cooldown <= 0.0:
			lp.trigger_attack_anim(float(sel_def.get("use_duration", 0.22)), sel_id)
			if cursor_valid:
				net_session.request_mine_tile(cursor_tile.x, cursor_tile.y)
				if block_hovered:
					sfx_engine.play(str(sel_def.get("sfx", "mine")))
			_mine_cooldown = float(sel_def.get("attack_cooldown", 0.20))
	elif input_state.secondary_held and _place_cooldown <= 0.0:
		if sel_kind == "weapon":
			net_session.request_parry()
			_place_cooldown = 0.25
		elif sel_kind in ["consumable", "summon", "core", "respec"]:
			net_session.request_attack(input_state.aim_world)
			lp.trigger_attack_anim(float(sel_def.get("use_duration", 0.36)), sel_id)
			sfx_engine.play(str(sel_def.get("sfx", "potion")))
			_place_cooldown = 0.26
		elif cursor_valid:
			net_session.request_place_tile(cursor_tile.x, cursor_tile.y, lp.selected_slot, lp.place_variant)
			_place_cooldown = 0.055

	# Network sync at 20 Hz
	_net_sync_accum += dt
	if _net_sync_accum >= 0.05:
		_net_sync_accum = 0.0
		net_session.send_local_player_snapshot()

	var drops_dict: Dictionary = net_session.drop_mgr.drops if net_session.drop_mgr != null else {}
	var enemies_dict: Dictionary = net_session.enemy_mgr.enemies if net_session.enemy_mgr != null else {}
	var proj_arr: Array = net_session.enemy_mgr.projectiles if net_session.enemy_mgr != null else []
	var boss_ent: EnemyEntity = net_session.enemy_mgr.get_active_boss() if net_session.enemy_mgr != null else null
	var npcs_arr: Array = net_session.base_mgr.npcs if net_session.base_mgr != null else []
	var drones_arr: Array = net_session.base_mgr.drones if net_session.base_mgr != null else []
	var allies_arr: Array = net_session.enemy_mgr.allies if net_session.enemy_mgr != null else []
	var zones_arr: Array = net_session.enemy_mgr.zones if net_session.enemy_mgr != null else []
	var mine_info: Dictionary = net_session.get_local_mining_info()
	var cos_info: Dictionary = {"local_pid": lp.peer_id}
	for sk in ["cape", "aura", "pet"]:
		var cid: String = str(settings_mgr.equipped_cosmetics.get(sk, ""))
		if not cid.is_empty() and cosmetic_store.by_id.has(cid):
			cos_info[sk] = Color.from_string(str(cosmetic_store.by_id[cid].get("color_hex", "#00E5FF")), Color.CYAN)
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var zoom_safe: Vector2 = Vector2(maxf(0.5, camera.zoom.x), maxf(0.5, camera.zoom.y))
	var view_world_size: Vector2 = vp_size / zoom_safe
	var view_rect: Rect2 = Rect2(camera.position - view_world_size * 0.5, view_world_size)
	world_renderer.sync_world(
		net_session.chunk_mgr,
		net_session.players,
		drops_dict,
		enemies_dict,
		proj_arr,
		npcs_arr,
		drones_arr,
		camera.position,
		cursor_tile,
		cursor_valid and block_hovered and not is_combat_or_use,
		cursor_can_mine,
		allies_arr,
		zones_arr,
		mine_info,
		vfx_mgr.particles,
		vfx_mgr.floating_texts,
		cos_info,
		net_session.enemy_mgr.death_effects if net_session.enemy_mgr != null else [],
		view_rect
	)
	hud.update_hud(lp, data_loader, net_session.chunk_mgr, net_session.day_night, boss_ent, net_session.base_mgr, net_session.players.size(), Engine.get_frames_per_second())


class _SurfaceParallaxControl extends Control:
	var tex: Texture2D
	var scroll_x: float = 0.0
	var tint: Color = Color.WHITE

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if tex == null or tint.a <= 0.01:
			return
		var th: float = float(tex.get_height())
		if th <= 0.0:
			return
		var scale_y: float = maxf(1.0, size.y / th)
		var src_w: float = size.x / scale_y
		draw_texture_rect_region(tex, Rect2(Vector2.ZERO, size), Rect2(scroll_x, 0.0, src_w, th), tint)
