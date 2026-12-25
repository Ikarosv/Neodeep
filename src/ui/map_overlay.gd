class_name MapOverlay
extends RefCounted

## Lightweight _draw()-based Minimap (top-right) and Expanded Map (M key).
## Finite cylindrical worlds render as a ROTATABLE CIRCULAR PLANET (surface on rim,
## core in center, synchronized Moon on orbit ring). Infinite worlds keep flat pan/zoom.


class MinimapControl extends Control:
	var exploration_map: ExplorationMap
	var chunk_mgr: ChunkManager
	var player_pos: Vector2 = Vector2.ZERO
	var _pulse_time: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(164, 118)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(dt: float) -> void:
		if visible:
			_pulse_time += dt
			queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.045, 0.085, 0.96), true)
		if exploration_map == null or chunk_mgr == null:
			return
		var cells_dict: Dictionary = exploration_map.get_active_dict(chunk_mgr.active_body)
		var cell_px: float = 3.0
		var chunk_px_map: float = float(ExplorationMap.CELLS_PER_AXIS) * cell_px
		var p_chunk: Vector2 = (player_pos / 16.0) / float(Chunk.SIZE)
		var center_px: Vector2 = size * 0.5
		var span_cx: int = int(ceil(size.x / chunk_px_map * 0.5)) + 1
		var span_cy: int = int(ceil(size.y / chunk_px_map * 0.5)) + 1
		var base_cx: int = floori(p_chunk.x)
		var base_cy: int = floori(p_chunk.y)
		var pal: Array[Color] = ExplorationMap.PALETTE

		for dy in range(-span_cy, span_cy + 1):
			for dx in range(-span_cx, span_cx + 1):
				var disp_cc: Vector2i = Vector2i(base_cx + dx, base_cy + dy)
				var canon_cc: Vector2i = chunk_mgr.canonical_chunk(disp_cc)
				if not cells_dict.has(canon_cc):
					continue
				var buf: PackedByteArray = cells_dict[canon_cc] as PackedByteArray
				var ox: float = center_px.x + (float(disp_cc.x) - p_chunk.x) * chunk_px_map
				var oy: float = center_px.y + (float(disp_cc.y) - p_chunk.y) * chunk_px_map
				for cy in range(ExplorationMap.CELLS_PER_AXIS):
					var py: float = oy + float(cy) * cell_px
					if py + cell_px < 0.0 or py > size.y:
						continue
					for cx in range(ExplorationMap.CELLS_PER_AXIS):
						var px: float = ox + float(cx) * cell_px
						if px + cell_px < 0.0 or px > size.x:
							continue
						var idx: int = int(buf[cy * ExplorationMap.CELLS_PER_AXIS + cx])
						if idx > 0 and idx < pal.size():
							var col_m: Color = pal[idx]
							if idx < 24 and cy > 0:
								var up_idx: int = int(buf[(cy - 1) * ExplorationMap.CELLS_PER_AXIS + cx])
								if up_idx >= 24 or up_idx == 0:
									col_m = col_m.lightened(0.14)
								elif up_idx < 24:
									col_m = col_m.darkened(0.08)
							draw_rect(Rect2(px, py, cell_px, cell_px), col_m, true)

		# Subtle frame vignette & crisp outlined player marker
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.85, 1.0, 0.25), false, 1.0)
		var pulse: float = 0.78 + 0.22 * sin(_pulse_time * 5.0)
		draw_rect(Rect2(center_px - Vector2(3.5, 3.5), Vector2(7, 7)), Color(0.0, 0.0, 0.0, 0.95), true)
		draw_rect(Rect2(center_px - Vector2(2.0, 2.0), Vector2(4, 4)), Color(0.0, 0.94, 1.0, pulse), true)


class ExpandedMapControl extends Control:
	var exploration_map: ExplorationMap
	var chunk_mgr: ChunkManager
	var player_pos: Vector2 = Vector2.ZERO
	var rocket_pos: Vector2 = Vector2.ZERO
	var rocket_active: bool = false
	var rocket_body: String = "planet"
	var pan_offset: Vector2 = Vector2.ZERO
	var rotation_angle: float = 0.0 # radians (used in circular planet mode)
	var zoom_level: float = 1.0
	var _pan_dragging: bool = false
	var _rot_dragging: bool = false
	var _drag_last: Vector2 = Vector2.ZERO
	var _drag_last_angle: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true

	static func is_lunar_nav_unlocked(_player: PlayerEntity = null) -> bool:
		# Extension hook: future Space Navigation item will gate lunar orbital marker visibility.
		# Intentionally unlocked for now without requiring any item or crafting.
		return true

	func is_circular_mode() -> bool:
		if chunk_mgr == null:
			return false
		var topo: WorldTopology = chunk_mgr.get_active_topology()
		return topo != null and topo.wrap_x and topo.width_px > 0.0 and topo.width_tiles > 0

	func center_on_player() -> void:
		if is_circular_mode():
			var topo: WorldTopology = chunk_mgr.get_active_topology()
			var p_wx: float = player_pos.x / 16.0
			var p_wy: float = player_pos.y / 16.0
			var p_u: float = fposmod(p_wx / float(topo.width_tiles), 1.0)
			# Put player comfortably at top (-PI/2) and center view on their surface/depth radius
			rotation_angle = -PI * 0.5 - p_u * TAU
			zoom_level = 1.65
			var ref_sz: Vector2 = size if (size.x > 10.0 and size.y > 10.0) else Vector2(1070.0, 540.0)
			var base_r: float = minf(ref_sz.x, ref_sz.y) * 0.34 * zoom_level
			var core_r: float = base_r * 0.16
			var sky_r: float = base_r * 1.05
			var min_y: float = float(topo.sky_top_y)
			var max_y: float = float(topo.bottom_y)
			var depth_u: float = clampf((p_wy - min_y) / maxf(64.0, max_y - min_y), 0.0, 1.0)
			var p_r: float = lerpf(sky_r, core_r, depth_u)
			pan_offset = Vector2(0.0, p_r)
		else:
			pan_offset = Vector2.ZERO
			zoom_level = 1.5
		queue_redraw()

	func reset_overview() -> void:
		pan_offset = Vector2.ZERO
		zoom_level = 1.0
		if is_circular_mode():
			var topo: WorldTopology = chunk_mgr.get_active_topology()
			var p_u: float = fposmod((player_pos.x / 16.0) / float(topo.width_tiles), 1.0)
			rotation_angle = -PI * 0.5 - p_u * TAU
		queue_redraw()

	func adjust_zoom_at(factor: float, anchor_pos: Vector2) -> void:
		var old_z: float = zoom_level
		var new_z: float = clampf(zoom_level * factor, 0.45, 8.0)
		if absf(new_z - old_z) < 0.001:
			return
		var center_old: Vector2 = size * 0.5 + pan_offset
		var rel: Vector2 = anchor_pos - center_old
		pan_offset = (anchor_pos - rel * (new_z / old_z)) - size * 0.5
		zoom_level = new_z
		queue_redraw()

	func adjust_zoom(delta_zoom: float) -> void:
		adjust_zoom_at(1.25 if delta_zoom > 0.0 else 0.8, size * 0.5)

	func rotate_by(delta_rad: float) -> void:
		rotation_angle = fposmod(rotation_angle + delta_rad, TAU)
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			var center: Vector2 = size * 0.5 + pan_offset
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.shift_pressed and is_circular_mode():
					_rot_dragging = mb.pressed
					if mb.pressed:
						_pan_dragging = false
						_drag_last_angle = (mb.position - center).angle()
				else:
					_pan_dragging = mb.pressed
					if mb.pressed:
						_rot_dragging = false
						_drag_last = mb.position
			elif mb.button_index == MOUSE_BUTTON_RIGHT and is_circular_mode():
				_rot_dragging = mb.pressed
				if mb.pressed:
					_pan_dragging = false
					_drag_last_angle = (mb.position - center).angle()
			elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				adjust_zoom_at(1.22, mb.position)
			elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				adjust_zoom_at(1.0 / 1.22, mb.position)
		elif event is InputEventMouseMotion:
			var mm: InputEventMouseMotion = event as InputEventMouseMotion
			if _rot_dragging and is_circular_mode():
				var center: Vector2 = size * 0.5 + pan_offset
				var cur_ang: float = (mm.position - center).angle()
				rotation_angle += wrapf(cur_ang - _drag_last_angle, -PI, PI)
				_drag_last_angle = cur_ang
				queue_redraw()
			elif _pan_dragging:
				pan_offset += mm.position - _drag_last
				_drag_last = mm.position
				queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.022, 0.032, 0.068, 0.98), true)
		if exploration_map == null or chunk_mgr == null:
			return
		if is_circular_mode():
			_draw_circular_planet()
		else:
			_draw_flat_map()

	func _draw_circular_planet() -> void:
		var topo: WorldTopology = chunk_mgr.get_active_topology()
		var center: Vector2 = size * 0.5 + pan_offset
		var base_r: float = minf(size.x, size.y) * 0.34 * zoom_level
		var core_r: float = base_r * 0.16
		var surf_r: float = base_r * 0.88
		var sky_r: float = base_r * 1.05
		var orbit_r: float = base_r * 1.24

		# Planet silhouette, atmospheric rim glow & depth rings
		draw_circle(center, surf_r + 14.0, Color(0.10, 0.38, 0.68, 0.10))
		draw_arc(center, orbit_r, 0.0, TAU, 96, Color(0.28, 0.50, 0.80, 0.36), 1.5)
		draw_circle(center, surf_r, Color(0.035, 0.050, 0.095, 0.96))
		# Subtle subterranean depth rings
		draw_arc(center, lerpf(core_r, surf_r, 0.68), 0.0, TAU, 72, Color(0.22, 0.32, 0.48, 0.18), 1.0)
		draw_arc(center, lerpf(core_r, surf_r, 0.35), 0.0, TAU, 56, Color(0.55, 0.25, 0.18, 0.20), 1.0)
		# Day/night rim shading synced to orbital Moon angle
		if chunk_mgr.active_body == "planet" and chunk_mgr.orbital_state != null:
			var m_ang: float = chunk_mgr.orbital_state.get_orbit_angle() + rotation_angle
			var s_ang: float = m_ang + PI
			draw_arc(center, surf_r + 2.5, m_ang - PI * 0.5, m_ang + PI * 0.5, 48, Color(0.22, 0.32, 0.68, 0.72), 3.5)
			draw_arc(center, surf_r + 2.5, s_ang - PI * 0.5, s_ang + PI * 0.5, 48, Color(1.0, 0.86, 0.38, 0.68), 3.5)
		draw_arc(center, surf_r, 0.0, TAU, 96, Color(0.0, 0.88, 1.0, 0.48), 1.5)
		draw_circle(center, core_r, Color(0.88, 0.26, 0.10, 0.58))
		draw_arc(center, core_r, 0.0, TAU, 40, Color(1.0, 0.48, 0.18, 0.82), 1.8)

		# Draw discovered cells as seamless radial arc-quad polygons (no gappy dots!)
		var cells_dict: Dictionary = exploration_map.get_active_dict(chunk_mgr.active_body)
		var pal: Array[Color] = ExplorationMap.PALETTE
		var min_y: float = float(topo.sky_top_y)
		var max_y: float = float(topo.bottom_y)
		var y_span: float = maxf(64.0, max_y - min_y)
		var w_tiles: float = float(topo.width_tiles)
		var d_theta: float = (float(ExplorationMap.TILE_STEP) / w_tiles) * TAU + 0.0025
		var view_rect: Rect2 = Rect2(Vector2(-32.0, -32.0), size + Vector2(64.0, 64.0))

		for k in cells_dict.keys():
			var cc: Vector2i = k
			var buf: PackedByteArray = cells_dict[k] as PackedByteArray
			var base_wx: int = cc.x * Chunk.SIZE
			var base_wy: int = cc.y * Chunk.SIZE
			for cy in range(ExplorationMap.CELLS_PER_AXIS):
				var wy0: float = float(base_wy + cy * ExplorationMap.TILE_STEP)
				var wy1: float = wy0 + float(ExplorationMap.TILE_STEP)
				var r_out: float = lerpf(sky_r, core_r, clampf((wy0 - min_y) / y_span, 0.0, 1.0)) + 0.5
				var r_in: float = lerpf(sky_r, core_r, clampf((wy1 - min_y) / y_span, 0.0, 1.0)) - 0.5
				for cx in range(ExplorationMap.CELLS_PER_AXIS):
					var pidx: int = int(buf[cy * ExplorationMap.CELLS_PER_AXIS + cx])
					if pidx <= 0 or pidx >= pal.size():
						continue
					var wx0: float = float(base_wx + cx * ExplorationMap.TILE_STEP)
					var th0: float = (wx0 / w_tiles) * TAU + rotation_angle
					var th1: float = th0 + d_theta
					var c0: float = cos(th0)
					var s0: float = sin(th0)
					var p0: Vector2 = center + Vector2(c0, s0) * r_out
					if not view_rect.has_point(p0):
						continue
					var c1: float = cos(th1)
					var s1: float = sin(th1)
					var quad: PackedVector2Array = PackedVector2Array([
						p0,
						center + Vector2(c1, s1) * r_out,
						center + Vector2(c1, s1) * r_in,
						center + Vector2(c0, s0) * r_in
					])
					draw_colored_polygon(quad, pal[pidx])

		# Player point
		var p_wx: float = player_pos.x / 16.0
		var p_wy: float = player_pos.y / 16.0
		var p_theta: float = (p_wx / w_tiles) * TAU + rotation_angle
		var p_depth_u: float = clampf((p_wy - min_y) / y_span, 0.0, 1.0)
		var p_r: float = lerpf(sky_r, core_r, p_depth_u)
		var p_pt: Vector2 = center + Vector2(cos(p_theta), sin(p_theta)) * p_r

		# Rocket marker point (when active on current body)
		var rk_pt: Vector2 = p_pt
		var show_rocket: bool = rocket_active and rocket_body == chunk_mgr.active_body
		if show_rocket:
			var r_wx: float = rocket_pos.x / 16.0
			var r_wy: float = rocket_pos.y / 16.0
			var r_theta: float = (r_wx / w_tiles) * TAU + rotation_angle
			var r_depth_u: float = clampf((r_wy - min_y) / y_span, 0.0, 1.0)
			var r_r: float = lerpf(sky_r, core_r, r_depth_u)
			rk_pt = center + Vector2(cos(r_theta), sin(r_theta)) * r_r

		# Synchronized Moon on orbit ring (when viewing Planet & nav unlocked)
		var fnt: Font = ThemeDB.fallback_font
		if chunk_mgr.active_body == "planet" and chunk_mgr.orbital_state != null and is_lunar_nav_unlocked(null):
			var orb_ang: float = chunk_mgr.orbital_state.get_orbit_angle() + rotation_angle
			var moon_pt: Vector2 = center + Vector2(cos(orb_ang), sin(orb_ang)) * orbit_r
			var guide_from: Vector2 = rk_pt if show_rocket else p_pt
			draw_dashed_line(guide_from, moon_pt, Color(0.82, 0.90, 1.0, 0.38), 1.5, 6.0)
			var m_rad: float = maxf(8.0, minf(22.0, base_r * 0.068))
			draw_circle(moon_pt, m_rad, Color("#C6CEDB"))
			draw_arc(moon_pt, m_rad, 0.0, TAU, 24, Color("#FFFFFF", 0.65), 1.2)
			if fnt != null:
				draw_string(fnt, moon_pt + Vector2(-18.0, -m_rad - 6.0), "LUA", HORIZONTAL_ALIGNMENT_CENTER, 36, 11, Color(0.88, 0.93, 1.0, 0.92))

		# Upright rocket marker (amber diamond)
		if show_rocket:
			var r_pts: PackedVector2Array = PackedVector2Array([
				rk_pt + Vector2(0.0, -7.0),
				rk_pt + Vector2(5.5, 0.0),
				rk_pt + Vector2(0.0, 6.0),
				rk_pt + Vector2(-5.5, 0.0)
			])
			draw_colored_polygon(r_pts, Color("#FF9800"))
			draw_polyline(PackedVector2Array([r_pts[0], r_pts[1], r_pts[2], r_pts[3], r_pts[0]]), Color(0.05, 0.03, 0.02, 0.95), 1.4)
			if fnt != null:
				draw_string(fnt, rk_pt + Vector2(-24.0, 18.0), "NAVE", HORIZONTAL_ALIGNMENT_CENTER, 48, 10, Color(1.0, 0.72, 0.25, 0.95))

		# Upright player marker (stays legible regardless of planet rotation)
		draw_rect(Rect2(p_pt - Vector2(5, 5), Vector2(10, 10)), Color(0.0, 0.0, 0.0, 0.95), true)
		draw_rect(Rect2(p_pt - Vector2(3, 3), Vector2(6, 6)), Color(0.0, 0.92, 1.0, 1.0), true)

	func _draw_flat_map() -> void:
		var cells_dict: Dictionary = exploration_map.get_active_dict(chunk_mgr.active_body)
		var cell_px: float = maxf(2.0, roundf(4.0 * zoom_level))
		var chunk_px_map: float = float(ExplorationMap.CELLS_PER_AXIS) * cell_px
		var p_chunk: Vector2 = (player_pos / 16.0) / float(Chunk.SIZE)
		var origin: Vector2 = size * 0.5 + pan_offset
		var pal: Array[Color] = ExplorationMap.PALETTE

		for k in cells_dict.keys():
			var cc: Vector2i = k
			var ox: float = origin.x + (float(cc.x) - p_chunk.x) * chunk_px_map
			var oy: float = origin.y + (float(cc.y) - p_chunk.y) * chunk_px_map
			if ox + chunk_px_map < 0.0 or ox > size.x or oy + chunk_px_map < 0.0 or oy > size.y:
				continue
			var buf: PackedByteArray = cells_dict[k] as PackedByteArray
			for cy in range(ExplorationMap.CELLS_PER_AXIS):
				var py: float = oy + float(cy) * cell_px
				for cx in range(ExplorationMap.CELLS_PER_AXIS):
					var px: float = ox + float(cx) * cell_px
					var idx: int = int(buf[cy * ExplorationMap.CELLS_PER_AXIS + cx])
					if idx > 0 and idx < pal.size():
						draw_rect(Rect2(px, py, cell_px, cell_px), pal[idx], true)

		if rocket_active and rocket_body == chunk_mgr.active_body:
			var r_chunk: Vector2 = (rocket_pos / 16.0) / float(Chunk.SIZE)
			var rk_pt: Vector2 = origin + (r_chunk - p_chunk) * chunk_px_map
			draw_rect(Rect2(rk_pt - Vector2(5, 5), Vector2(10, 10)), Color(0.05, 0.03, 0.02, 0.95), true)
			draw_rect(Rect2(rk_pt - Vector2(3, 3), Vector2(6, 6)), Color("#FF9800"), true)

		draw_rect(Rect2(origin - Vector2(5, 5), Vector2(10, 10)), Color(0.0, 0.0, 0.0, 0.95), true)
		draw_rect(Rect2(origin - Vector2(3, 3), Vector2(6, 6)), Color(0.0, 0.92, 1.0, 1.0), true)
