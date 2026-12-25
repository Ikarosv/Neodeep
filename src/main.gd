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
var celestial_sky: _CelestialSkyControl
var parallax_bg: _SurfaceParallaxControl
var weather_layer: CanvasLayer
var weather_overlay: _WeatherOverlayControl
var biome_weather: BiomeWeather = BiomeWeather.new()
var _weather_time: float = 0.0

var input_state: InputState = InputState.new()
var smart_cursor_enabled: bool = false
var _map_reveal_accum: float = 0.0
var _last_player_chunks: Dictionary = {} # peer_id -> Vector2i
var _last_parallax_scroll: float = -1.0
var _last_parallax_tint: Color = Color(-1, -1, -1, -1)
var _frame_ms_ring: PackedFloat32Array = PackedFloat32Array()
var _frame_ms_idx: int = 0
var _frame_ms_count: int = 0
var _last_frame_usec: int = 0
var _prev_cam_x: float = 0.0
var _init_loading: bool = false
var _init_load_queue: Array[Vector2i] = []
var _init_load_total: int = 0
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

	celestial_sky = _CelestialSkyControl.new()
	celestial_sky.name = "CelestialSky"
	celestial_sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	celestial_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_layer.add_child(celestial_sky)

	_frame_ms_ring.resize(120)
	_frame_ms_ring.fill(0.0)
	_last_frame_usec = Time.get_ticks_usec()

	world_renderer = WorldRenderer.new()
	world_renderer.name = "WorldRenderer"
	add_child(world_renderer)
	world_renderer.setup(data_loader)

	parallax_bg = _SurfaceParallaxControl.new()
	parallax_bg.name = "SurfaceParallax"
	parallax_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	parallax_bg.tex = world_renderer._bg_surface_tex
	sky_layer.add_child(parallax_bg)

	weather_layer = CanvasLayer.new()
	weather_layer.layer = 1
	add_child(weather_layer)
	weather_overlay = _WeatherOverlayControl.new()
	weather_overlay.name = "WeatherOverlay"
	weather_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	weather_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weather_layer.add_child(weather_overlay)

	camera = Camera2D.new()
	camera.name = "MainCamera"
	camera.zoom = Vector2(1.5, 1.5)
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
	hud.solo_requested.connect(func(s: int, flat: bool, wt: String, exp_size: String) -> void: net_session.start_solo(s, flat, wt, exp_size))
	hud.continue_requested.connect(func() -> void: net_session.load_saved_world("world_1"))
	hud.continue_exp_requested.connect(func() -> void: net_session.load_saved_world("world_exp_1"))
	hud.save_requested.connect(func() -> void: net_session.save_current_world(net_session.save_slot_name))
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
	net_session.combat_feedback.connect(_on_combat_feedback)
	net_session.block_changed.connect(_on_block_changed)


func _on_combat_feedback(world_pos: Vector2, amount: float, is_heal: bool) -> void:
	if amount <= 0.0 or not settings_mgr.show_combat_numbers:
		return
	var col: Color = Color(0.22, 0.92, 0.48) if is_heal else Color(1.0, 0.28, 0.36)
	var prefix: String = "+" if is_heal else "-"
	vfx_mgr.spawn_floating_text(world_pos, "%s%d" % [prefix, int(roundf(amount))], col)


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
		camera.position = lp.pos
		_prev_cam_x = lp.pos.x
		camera.reset_smoothing()
		if net_session.chunk_mgr.is_experimental():
			# Progressive initial loading overlay (prepares visible 5x5 neighborhood without freezing UI)
			_init_load_queue.clear()
			var sp_cc: Vector2i = ChunkManager.world_to_chunk(floori(lp.pos.x / 16.0), floori(lp.pos.y / 16.0))
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					_init_load_queue.append(sp_cc + Vector2i(dx, dy))
			_init_load_total = _init_load_queue.size()
			_init_loading = true
			hud.show_loading(0, _init_load_total, "Preparando mundo...")
		else:
			_init_loading = false
			hud.hide_loading()
			net_session.chunk_mgr.ensure_chunks_around(lp.pos, 1)


func _on_session_failed(reason: String) -> void:
	world_renderer.clear_world()
	hud.show_menu(reason)


func _on_quit_to_menu() -> void:
	_last_player_chunks.clear()
	_init_loading = false
	_init_load_queue.clear()
	hud.hide_loading()
	if net_session.is_active and net_session.is_host:
		net_session.save_current_world(net_session.save_slot_name)
	net_session.stop_session()
	world_renderer.clear_world()
	hud.show_menu()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo:
			if kev.keycode == KEY_F3:
				hud.toggle_debug()
				net_session.debug_mode = hud.debug_visible
			elif kev.keycode == KEY_CTRL:
				if net_session.is_active and not hud.is_any_modal_open():
					smart_cursor_enabled = not smart_cursor_enabled
					hud.show_toast("Seletor Inteligente: " + ("ON" if smart_cursor_enabled else "OFF"))
			elif kev.keycode == KEY_M:
				if net_session.is_active:
					hud.toggle_expanded_map()
			elif kev.keycode == KEY_TAB or kev.keycode == KEY_E or kev.keycode == KEY_I:
				if net_session.is_active:
					hud.toggle_inventory()
			elif kev.keycode == KEY_C:
				if net_session.is_active:
					hud.toggle_attributes()
			elif kev.keycode == KEY_ESCAPE:
				if hud.settings_panel != null and hud.settings_panel.visible:
					hud.toggle_settings()
				elif hud.is_any_modal_open():
					hud.close_inventory()
				elif net_session.is_active:
					hud.toggle_settings()
			elif kev.keycode == KEY_DELETE:
				if net_session.is_active and hud.is_inventory_open():
					hud.handle_delete_key()
			elif kev.keycode == KEY_F:
				if net_session.is_active and not hud.is_any_modal_open():
					net_session.request_parry()
			elif kev.keycode == KEY_G:
				if net_session.is_active and not hud.is_any_modal_open() and net_session.chunk_mgr != null and net_session.chunk_mgr.is_experimental():
					var msg_rk: String = net_session.rocket.summon_or_toggle(net_session.get_local_player(), net_session.chunk_mgr, net_session.debug_mode, data_loader)
					if not msg_rk.is_empty():
						hud.show_toast(msg_rk)
			elif kev.keycode == KEY_R:
				if net_session.is_active and not hud.is_any_modal_open():
					var lp_r: PlayerEntity = net_session.get_local_player()
					if lp_r != null:
						var next_v: int = lp_r.cycle_place_variant()
						hud.show_toast("Variação do bloco: %d/4" % (next_v + 1))
			elif kev.keycode == KEY_EQUAL or kev.keycode == KEY_KP_ADD:
				var z_in: float = clampf(camera.zoom.x + 0.25, 1.0, 2.5)
				camera.zoom = Vector2(z_in, z_in)
			elif kev.keycode == KEY_MINUS or kev.keycode == KEY_KP_SUBTRACT:
				var z_out: float = clampf(camera.zoom.x - 0.25, 1.0, 2.5)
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


func is_sp_paused() -> bool:
	if net_session == null or not net_session.is_active:
		return false
	if multiplayer.multiplayer_peer != null:
		return false # Multiplayer never pauses world/server
	if settings_mgr == null or not settings_mgr.pause_on_settings_sp:
		return false
	return hud != null and hud.settings_panel != null and hud.settings_panel.visible


func _physics_process(dt: float) -> void:
	if not net_session.is_active or net_session.chunk_mgr == null:
		return

	var lp: PlayerEntity = net_session.get_local_player()
	if lp == null:
		return

	if is_sp_paused():
		hud.update_hud(lp, data_loader, net_session.chunk_mgr, net_session.day_night, net_session.enemy_mgr.get_active_boss() if net_session.enemy_mgr != null else null, net_session.base_mgr, net_session.players.size(), Engine.get_frames_per_second(), {"exploration_map": net_session.exploration_map, "rocket": net_session.rocket.to_render_dict() if net_session.rocket != null else {}})
		return

	if _init_loading:
		var done_this_frame: int = 0
		while done_this_frame < 3 and not _init_load_queue.is_empty():
			var lcc: Vector2i = _init_load_queue.pop_front()
			net_session.chunk_mgr.get_or_create_chunk(lcc)
			done_this_frame += 1
		var loaded_cnt: int = _init_load_total - _init_load_queue.size()
		hud.show_loading(loaded_cnt, _init_load_total, "Preparando mundo... %d/%d chunks" % [loaded_cnt, _init_load_total])
		if _init_load_queue.is_empty():
			# Final cross-chunk light pass on inner 3x3 around spawn so zero border seams remain
			var sp_c: Vector2i = ChunkManager.world_to_chunk(floori(lp.pos.x / 16.0), floori(lp.pos.y / 16.0))
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var c_in: Vector2i = net_session.chunk_mgr.canonical_chunk(sp_c + Vector2i(dx, dy))
					if net_session.chunk_mgr.chunks.has(c_in):
						var ch_in: Chunk = net_session.chunk_mgr.chunks[c_in] as Chunk
						net_session.chunk_mgr.light_engine.compute_chunk_light(ch_in, net_session.chunk_mgr.world_gen, net_session.chunk_mgr.current_ambient_sky, net_session.chunk_mgr)
			_init_loading = false
			hud.hide_loading()
			if net_session.exploration_map != null:
				net_session.exploration_map.reveal_around(lp.pos, net_session.chunk_mgr, 2)
			camera.position = lp.pos
			_prev_cam_x = lp.pos.x
			camera.reset_smoothing()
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
			if net_session.chunk_mgr.is_experimental():
				# Immediate collision neighborhood synchronous, outer ring prefetched under per-frame budget
				net_session.chunk_mgr.ensure_chunks_around(pl.pos, 1)
				for dy in range(-2, 3):
					for dx in range(-2, 3):
						if abs(dx) > 1 or abs(dy) > 1:
							net_session.chunk_mgr.enqueue_prefetch(p_cc + Vector2i(dx, dy), net_session.chunk_mgr.active_body)
			else:
				net_session.chunk_mgr.ensure_chunks_around(pl.pos, 2)
			if pl.peer_id == lp.peer_id and net_session.exploration_map != null:
				net_session.exploration_map.reveal_around(pl.pos, net_session.chunk_mgr, 1)

	var now_usec: int = Time.get_ticks_usec()
	var frame_ms: float = float(now_usec - _last_frame_usec) / 1000.0
	_last_frame_usec = now_usec
	_frame_ms_ring[_frame_ms_idx] = frame_ms
	_frame_ms_idx = (_frame_ms_idx + 1) % _frame_ms_ring.size()
	_frame_ms_count = mini(_frame_ms_count + 1, _frame_ms_ring.size())

	if net_session.chunk_mgr.is_experimental() and net_session.rocket.active:
		var r_res: Dictionary = net_session.rocket.step(dt, lp, input_state, net_session.chunk_mgr, hud.debug_visible)
		if float(r_res.get("impact_damage", 0.0)) > 0.0:
			_on_combat_feedback(net_session.rocket.pos + Vector2(0.0, -24.0), float(r_res["impact_damage"]), false)
			sfx_engine.play("hurt")
			vfx_mgr.add_shake(minf(7.0, float(r_res["impact_damage"]) * 0.25))
		if bool(r_res.get("transitioned", false)):
			_last_player_chunks.clear()
			world_renderer.clear_world()
			hud.show_toast("Órbita sincronizada -> " + ("Lua (0.16g)" if str(r_res.get("body", "")) == "moon" else "Planeta"))
		lp.in_rocket = net_session.rocket.boarded
		if net_session.rocket.boarded:
			GridPhysics.tick_player_timers(lp, dt)
		else:
			GridPhysics.step_player(lp, input_state, net_session.chunk_mgr, dt)
	else:
		lp.in_rocket = false
		GridPhysics.step_player(lp, input_state, net_session.chunk_mgr, dt)

	# Oxygen survival on Moon/Space when unpressurized (outside rocket, no suit, not debug)
	var in_vacuum: bool = false
	if net_session.chunk_mgr.is_experimental():
		var ctx_o2: Dictionary = net_session.chunk_mgr.get_biome_context_at(floori(lp.pos.x / 16.0), floori(lp.pos.y / 16.0))
		in_vacuum = (net_session.chunk_mgr.active_body == "moon" or str(ctx_o2.get("layer", "")) == "space")
		if in_vacuum and (not hud.debug_visible) and (not lp.in_rocket) and (not lp.has_oxygen_suit(data_loader)):
			lp.oxygen = maxf(0.0, lp.oxygen - 8.0 * dt)
			if lp.oxygen <= 0.0:
				lp.hp = maxf(0.0, lp.hp - 10.0 * dt)
		else:
			lp.oxygen = minf(lp.max_oxygen, lp.oxygen + 35.0 * dt)
	else:
		lp.oxygen = lp.max_oxygen
	if lp.last_fall_damage > 0.0:
		sfx_engine.play("hurt")
		vfx_mgr.add_shake(minf(8.0, lp.last_fall_damage * 0.25))
		_on_combat_feedback(lp.pos + Vector2(0.0, -24.0), lp.last_fall_damage, false)
	if input_state.dodge_pressed and lp.dodge_timer > 0.0:
		sfx_engine.play("dodge")
		vfx_mgr.spawn_burst(lp.pos, Color(0.0, 0.90, 1.0), 6, 75.0)
	input_state.reset_edges()

	vfx_mgr.step(dt)
	net_session.step_simulation(dt)
	var topo_cam: WorldTopology = net_session.chunk_mgr.get_active_topology()
	var wrapped_jump: bool = (topo_cam != null and topo_cam.wrap_x and topo_cam.width_px > 0.0 and absf(lp.pos.x - _prev_cam_x) > topo_cam.width_px * 0.25)
	var teleport_jump: bool = absf(lp.pos.x - _prev_cam_x) > 384.0
	_prev_cam_x = lp.pos.x
	camera.position = Vector2(lp.pos.x, lp.pos.y + lp.step_visual_offset_y).round()
	if wrapped_jump or teleport_jump:
		camera.reset_smoothing()
	camera.offset = vfx_mgr.get_shake_offset().round() if settings_mgr.screen_shake else Vector2.ZERO

	# Sky tint blends Day/Night cycle with subterranean biomes & experimental layers
	var day_sky: Color = net_session.day_night.get_sky_color() if net_session.day_night != null else Color(0.369, 0.620, 0.902)
	var surf_y: int = net_session.chunk_mgr.world_gen.get_surface_y(net_session.chunk_mgr.canonical_tile_x(floori(lp.pos.x / 16.0)))
	var depth_tiles: float = lp.pos.y / 16.0 - float(surf_y)
	if net_session.chunk_mgr.is_experimental() and net_session.chunk_mgr.world_gen is ExperimentalWorldGenerator:
		var exp_gen: ExperimentalWorldGenerator = net_session.chunk_mgr.world_gen as ExperimentalWorldGenerator
		var ctx_s: Dictionary = exp_gen.get_biome_context_at(floori(lp.pos.x / 16.0), floori(lp.pos.y / 16.0))
		sky_rect.color = exp_gen.biome_ctx.get_sky_color(ctx_s, day_sky)
		if celestial_sky != null and net_session.chunk_mgr.orbital_state != null:
			var vp_sz_c: Vector2 = get_viewport().get_visible_rect().size
			var proj: Dictionary = net_session.chunk_mgr.orbital_state.get_sky_projection(camera.position, vp_sz_c, net_session.chunk_mgr.get_active_topology(), depth_tiles, net_session.chunk_mgr.active_body)
			celestial_sky.visible = bool(proj.get("visible", false))
			celestial_sky.body_pos = proj.get("pos", Vector2.ZERO) as Vector2
			celestial_sky.body_radius = float(proj.get("radius", 24.0))
			celestial_sky.body_kind = str(proj.get("body_drawn", "moon"))
			celestial_sky.star_alpha = clampf((0.85 if (net_session.chunk_mgr.active_body == "moon" or (net_session.day_night != null and net_session.day_night.is_night())) else 0.0) + float(proj.get("space_factor", 0.0)), 0.0, 1.0)
			celestial_sky.queue_redraw()
		if weather_overlay != null:
			_weather_time += dt
			var w_st: Dictionary = biome_weather.step(
				dt,
				_weather_time,
				net_session.world_seed,
				str(ctx_s.get("family", "forest")),
				str(ctx_s.get("layer", "surface")),
				depth_tiles,
				net_session.chunk_mgr.active_body
			)
			weather_overlay.kind = str(w_st.get("kind", "none"))
			weather_overlay.intensity = float(w_st.get("intensity", 0.0))
			weather_overlay.time_sec = _weather_time
			weather_overlay.visible = weather_overlay.intensity > 0.02 and weather_overlay.kind != "none"
			if weather_overlay.visible:
				weather_overlay.queue_redraw()
	else:
		if celestial_sky != null:
			celestial_sky.visible = false
		if weather_overlay != null:
			weather_overlay.visible = false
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
		if depth_tiles >= 22.0 or (net_session.chunk_mgr.is_experimental() and net_session.chunk_mgr.active_body == "moon"):
			parallax_bg.visible = false
		else:
			parallax_bg.visible = true
			var tw_bg: float = float(parallax_bg.tex.get_width()) if parallax_bg.tex != null else 480.0
			var next_scroll: float = fposmod(camera.position.x * 0.20, tw_bg)
			if topo_cam != null and topo_cam.wrap_x and topo_cam.width_px > 0.0:
				var cycles: float = maxf(1.0, roundf((topo_cam.width_px * 0.20) / tw_bg))
				next_scroll = fposmod((fposmod(camera.position.x, topo_cam.width_px) / topo_cam.width_px) * cycles * tw_bg, tw_bg)
			var p_alpha: float = (1.0 - clampf((depth_tiles - 8.0) / 14.0, 0.0, 1.0)) * (1.0 - clampf((-depth_tiles - 40.0) / 80.0, 0.0, 1.0))
			var amb: Color = net_session.day_night.get_ambient_sky_light() if net_session.day_night != null else Color.WHITE
			var next_tint: Color = Color(amb.r, amb.g, amb.b, p_alpha)
			if absf(next_scroll - _last_parallax_scroll) > 0.25 or next_tint != _last_parallax_tint:
				_last_parallax_scroll = next_scroll
				_last_parallax_tint = next_tint
				parallax_bg.scroll_x = next_scroll
				parallax_bg.tint = next_tint
				parallax_bg.queue_redraw()

	var sel_id: String = lp.get_selected_item_id()
	var sel_def: Dictionary = data_loader.get_item(sel_id)
	var sel_kind: String = str(sel_def.get("kind", ""))
	var is_combat_or_use: bool = sel_kind in ["weapon", "consumable", "summon", "core", "respec"]

	# Tile interaction & Combat (supports manual OR smart cursor toggled by Ctrl)
	var cursor_tile: Vector2i = Vector2i(floori(input_state.aim_world.x / 16.0), floori(input_state.aim_world.y / 16.0))
	if smart_cursor_enabled and (not ui_blocks_mouse) and (not lp.in_rocket) and (not is_combat_or_use):
		cursor_tile = _resolve_smart_cursor_tile(lp, input_state.aim_world, sel_def)
	var tile_center: Vector2 = Vector2((float(cursor_tile.x) + 0.5) * 16.0, (float(cursor_tile.y) + 0.5) * 16.0)
	var topo_cur: WorldTopology = net_session.chunk_mgr.get_active_topology()
	var cursor_dist: float = topo_cur.periodic_distance(lp.pos, tile_center) if topo_cur != null else lp.pos.distance_to(tile_center)
	var cursor_valid: bool = (not ui_blocks_mouse) and (not lp.in_rocket) and cursor_dist <= NetSession.MAX_REACH_TILES * 16.0
	var cursor_can_mine: bool = true
	var block_hovered: bool = false
	if cursor_valid:
		var bid_under: int = net_session.chunk_mgr.get_block_at(cursor_tile.x, cursor_tile.y)
		var wid_under: int = net_session.chunk_mgr.get_wall_at(cursor_tile.x, cursor_tile.y)
		var holding_hammer: bool = lp.get_selected_wall_power(data_loader) > 0
		block_hovered = (bid_under > 0) or (holding_hammer and wid_under > 0)
		if bid_under > 0:
			var bdef: Dictionary = data_loader.get_block(bid_under)
			cursor_can_mine = (not bool(bdef.get("unbreakable", false))) and (hud.debug_visible or lp.get_selected_tool_power(data_loader) >= int(bdef.get("hardness", 1)))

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
	var rk_render: Dictionary = net_session.rocket.to_render_dict() if net_session.chunk_mgr.is_experimental() else {}
	_map_reveal_accum += dt
	if _map_reveal_accum >= 0.18 and net_session.exploration_map != null:
		_map_reveal_accum = 0.0
		net_session.exploration_map.reveal_in_view(lp.pos, view_rect, net_session.chunk_mgr)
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
		cursor_valid and (block_hovered or smart_cursor_enabled) and not is_combat_or_use,
		cursor_can_mine,
		allies_arr,
		zones_arr,
		mine_info,
		vfx_mgr.particles,
		vfx_mgr.floating_texts,
		cos_info,
		net_session.enemy_mgr.death_effects if net_session.enemy_mgr != null else [],
		view_rect,
		rk_render,
		smart_cursor_enabled
	)
	var perf_metrics: Dictionary = {
		"p95_frame_ms": _compute_p95_frame_ms(),
		"mem_mb": float(OS.get_static_memory_usage()) / (1024.0 * 1024.0),
		"rocket_status": ("voando" if net_session.rocket.boarded else "estacionado") if net_session.rocket.active else "off",
		"rocket_info": rk_render,
		"exploration_map": net_session.exploration_map,
		"in_vacuum": in_vacuum
	}
	hud.update_hud(lp, data_loader, net_session.chunk_mgr, net_session.day_night, boss_ent, net_session.base_mgr, net_session.players.size(), Engine.get_frames_per_second(), perf_metrics)


func _resolve_smart_cursor_tile(lp: PlayerEntity, aim_world: Vector2, sel_def: Dictionary) -> Vector2i:
	var topo: WorldTopology = net_session.chunk_mgr.get_active_topology()
	var dx: float = topo.shortest_dx(lp.pos.x, aim_world.x) if topo != null else (aim_world.x - lp.pos.x)
	var dy: float = aim_world.y - lp.pos.y
	var dir: Vector2 = Vector2(dx, dy)
	if dir.length_squared() < 1.0:
		dir = Vector2(float(lp.facing), 0.0)
	else:
		dir = dir.normalized()
	var max_dist: float = NetSession.MAX_REACH_TILES * 16.0
	var placing: bool = (sel_def.get("place_block", null) != null)
	var holding_hammer: bool = lp.get_selected_wall_power(data_loader) > 0
	var tool_power: int = lp.get_selected_tool_power(data_loader)
	var is_debug: bool = net_session.debug_mode

	# Passage-aware mining mode: 2-wide vertical shaft or 3-tall horizontal tunnel
	if (not placing) and (not holding_hammer):
		var p_tx: int = floori(lp.pos.x / 16.0)
		var feet_ty: int = floori((lp.pos.y + PlayerEntity.HALF_H - 1.0) / 16.0)
		var max_t: int = int(floorf(NetSession.MAX_REACH_TILES))
		var vertical_dig: bool = absf(dir.y) > absf(dir.x) * 1.15
		if vertical_dig:
			var step_y: int = 1 if dir.y > 0.0 else -1
			var side_dx: int = 1 if dir.x >= 0.0 else -1
			var cols: Array[int] = [p_tx, p_tx + side_dx]
			var start_y: int = (feet_ty + 1) if step_y > 0 else (feet_ty - 3)
			for off_y in range(0, max_t):
				var ty: int = start_y + off_y * step_y
				var all_blocked: bool = true
				for tx in cols:
					var tc: Vector2 = Vector2((float(tx) + 0.5) * 16.0, (float(ty) + 0.5) * 16.0)
					var d_p: float = topo.periodic_distance(lp.pos, tc) if topo != null else lp.pos.distance_to(tc)
					if d_p > max_dist:
						continue
					var bid: int = net_session.chunk_mgr.get_block_at(tx, ty)
					if bid == 0:
						all_blocked = false
						continue
					var bdef: Dictionary = data_loader.get_block(bid)
					var is_unbrk: bool = bool(bdef.get("unbreakable", false))
					var hard: int = maxi(1, int(bdef.get("hardness", 1)))
					var bcode: String = str(bdef.get("code", ""))
					var is_tree: bool = (bcode == "wood" or bcode == "leaves")
					if (not is_unbrk) and (is_debug or is_tree or tool_power >= hard):
						return Vector2i(tx, ty)
				if all_blocked:
					return Vector2i(p_tx, ty)
		else:
			var step_x: int = 1 if dir.x >= 0.0 else -1
			var rows: Array[int] = [feet_ty - 2, feet_ty - 1, feet_ty]
			var aim_ty: float = aim_world.y / 16.0
			rows.sort_custom(func(a: int, b: int) -> bool: return absf(float(a) + 0.5 - aim_ty) < absf(float(b) + 0.5 - aim_ty))
			for off_x in range(1, max_t + 1):
				var tx: int = p_tx + off_x * step_x
				var all_blocked: bool = true
				for ty in rows:
					var tc: Vector2 = Vector2((float(tx) + 0.5) * 16.0, (float(ty) + 0.5) * 16.0)
					var d_p: float = topo.periodic_distance(lp.pos, tc) if topo != null else lp.pos.distance_to(tc)
					if d_p > max_dist:
						continue
					var bid: int = net_session.chunk_mgr.get_block_at(tx, ty)
					if bid == 0:
						all_blocked = false
						continue
					var bdef: Dictionary = data_loader.get_block(bid)
					var is_unbrk: bool = bool(bdef.get("unbreakable", false))
					var hard: int = maxi(1, int(bdef.get("hardness", 1)))
					var bcode: String = str(bdef.get("code", ""))
					var is_tree: bool = (bcode == "wood" or bcode == "leaves")
					if (not is_unbrk) and (is_debug or is_tree or tool_power >= hard):
						return Vector2i(tx, ty)
				if all_blocked:
					return Vector2i(tx, rows[0])

	var last_valid_empty: Vector2i = Vector2i(floori(lp.pos.x / 16.0), floori(lp.pos.y / 16.0))
	var has_valid_empty: bool = false
	var last_visited: Vector2i = Vector2i(9999999, 9999999)
	var dist: float = 8.0
	while dist <= max_dist:
		var pt: Vector2 = lp.pos + dir * dist
		var tx: int = floori(pt.x / 16.0)
		var ty: int = floori(pt.y / 16.0)
		var cur: Vector2i = Vector2i(tx, ty)
		if cur == last_visited:
			dist += 4.0
			continue
		last_visited = cur
		var bid: int = net_session.chunk_mgr.get_block_at(tx, ty)
		var wid: int = net_session.chunk_mgr.get_wall_at(tx, ty)
		if placing:
			if bid != 0:
				return last_valid_empty if has_valid_empty else cur
			var t_rect: Rect2 = Rect2(float(tx) * 16.0, float(ty) * 16.0, 16.0, 16.0)
			var p_rect: Rect2 = Rect2(lp.pos.x - PlayerEntity.HALF_W, lp.pos.y - PlayerEntity.HALF_H, PlayerEntity.HALF_W * 2.0, PlayerEntity.HALF_H * 2.0)
			if not t_rect.intersects(p_rect):
				last_valid_empty = cur
				has_valid_empty = true
		else:
			if holding_hammer:
				if wid != 0:
					return cur
				if bid != 0 and bool(data_loader.get_block(bid).get("solid", true)):
					return cur
			elif bid != 0:
				var bdef: Dictionary = data_loader.get_block(bid)
				var is_unbreakable: bool = bool(bdef.get("unbreakable", false))
				var hardness: int = maxi(1, int(bdef.get("hardness", 1)))
				var bcode: String = str(bdef.get("code", ""))
				var is_tree: bool = (bcode == "wood" or bcode == "leaves")
				var can_break: bool = (not is_unbreakable) and (is_debug or is_tree or tool_power >= hardness)
				if can_break:
					return cur
				if bool(bdef.get("solid", true)):
					# Stop ray at solid obstacle: never select blocks behind it!
					return cur
		dist += 4.0
	return Vector2i(floori((lp.pos.x + dir.x * max_dist * 0.65) / 16.0), floori((lp.pos.y + dir.y * max_dist * 0.65) / 16.0))


func _compute_p95_frame_ms() -> float:
	if _frame_ms_count <= 0:
		return 0.0
	var arr: Array[float] = []
	arr.resize(_frame_ms_count)
	for i in range(_frame_ms_count):
		arr[i] = _frame_ms_ring[i]
	arr.sort()
	var idx: int = clampi(int(round(0.95 * float(_frame_ms_count - 1))), 0, _frame_ms_count - 1)
	return arr[idx]


class _CelestialSkyControl extends Control:
	var body_pos: Vector2 = Vector2(400.0, 140.0)
	var body_radius: float = 26.0
	var body_kind: String = "moon"
	var star_alpha: float = 0.0

	func _draw() -> void:
		if star_alpha > 0.02:
			for i in range(64):
				var sx: float = fposmod(float(i * 197 + 31), maxf(1.0, size.x))
				var sy: float = fposmod(float(i * 113 + 17), maxf(1.0, size.y * 0.85))
				var sz: float = 2.0 if (i % 5 == 0) else 1.0
				draw_rect(Rect2(sx, sy, sz, sz), Color(0.90, 0.94, 1.0, star_alpha * (0.45 + 0.55 * float(i % 3) * 0.5)))
		if body_radius <= 2.0:
			return
		var col_main: Color = Color("#D6DCE6") if body_kind == "moon" else Color("#3E85D6")
		var col_shade: Color = Color("#8D95A5") if body_kind == "moon" else Color("#2B8A4E")
		var col_glow: Color = Color(0.85, 0.90, 1.0, 0.14) if body_kind == "moon" else Color(0.25, 0.72, 1.0, 0.18)
		draw_circle(body_pos, body_radius * 1.28, col_glow)
		draw_circle(body_pos, body_radius, col_main)
		draw_circle(body_pos + Vector2(-body_radius * 0.25, -body_radius * 0.15), body_radius * 0.22, col_shade)
		draw_circle(body_pos + Vector2(body_radius * 0.28, body_radius * 0.18), body_radius * 0.16, col_shade)
		draw_circle(body_pos + Vector2(body_radius * 0.05, -body_radius * 0.32), body_radius * 0.12, col_shade)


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
		var tw: float = float(tex.get_width())
		var th: float = float(tex.get_height())
		if tw <= 0.0 or th <= 0.0:
			return
		var scale_y: float = maxf(1.0, size.y / th)
		var tile_w_px: float = tw * scale_y
		var off_px: float = fposmod(scroll_x * scale_y, tile_w_px)
		var x: float = -off_px
		while x < size.x:
			draw_texture_rect(tex, Rect2(x, 0.0, tile_w_px + 0.5, size.y), false, tint)
			x += tile_w_px


class _WeatherOverlayControl extends Control:
	var kind: String = "none"
	var intensity: float = 0.0
	var time_sec: float = 0.0

	func _draw() -> void:
		if kind == "none" or intensity <= 0.02:
			return
		var tint_col: Color = Color(0.0, 0.0, 0.0, 0.0)
		var part_col: Color = Color(1.0, 1.0, 1.0, 0.5 * intensity)
		var vx: float = 18.0
		var vy: float = 95.0
		var psz: Vector2 = Vector2(2.0, 6.0)
		if kind == "sandstorm":
			tint_col = Color(0.82, 0.62, 0.32, 0.16 * intensity)
			part_col = Color(0.95, 0.80, 0.50, 0.58 * intensity)
			vx = -290.0
			vy = 26.0
			psz = Vector2(10.0, 2.0)
		elif kind == "blizzard":
			tint_col = Color(0.75, 0.88, 1.0, 0.14 * intensity)
			part_col = Color(0.92, 0.97, 1.0, 0.72 * intensity)
			vx = -125.0
			vy = 110.0
			psz = Vector2(3.0, 3.0)
		elif kind == "spores_rain":
			tint_col = Color(0.18, 0.42, 0.28, 0.10 * intensity)
			part_col = Color(0.55, 0.96, 0.62, 0.48 * intensity)
			vx = -35.0
			vy = 62.0
			psz = Vector2(2.0, 5.0)
		elif kind == "ash_embers":
			tint_col = Color(0.65, 0.18, 0.06, 0.12 * intensity)
			part_col = Color(1.0, 0.52, 0.18, 0.75 * intensity)
			vx = 28.0
			vy = -52.0
			psz = Vector2(3.0, 3.0)

		if tint_col.a > 0.005:
			draw_rect(Rect2(Vector2.ZERO, size), tint_col, true)
		var count: int = clampi(int(round(48.0 * intensity)), 6, 48)
		var w: float = maxf(1.0, size.x)
		var h: float = maxf(1.0, size.y)
		for i in range(count):
			var seed_x: float = float((i * 197 + 43) % 1280)
			var seed_y: float = float((i * 131 + 19) % 720)
			var spd_m: float = 0.75 + float(i % 4) * 0.18
			var px: float = fposmod(seed_x + time_sec * vx * spd_m, w)
			var py: float = fposmod(seed_y + time_sec * vy * spd_m, h)
			draw_rect(Rect2(px, py, psz.x, psz.y), part_col, true)
