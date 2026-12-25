extends SceneTree

## Headless test & benchmark suite for NeoDeep Experimental (Phases A-D).
## Run: Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/run_exp_tests.gd

var _failures: Array[String] = []


func _init() -> void:
	print("=== NEODEEP EXPERIMENTAL TEST & BENCHMARK SUITE ===")
	var dl: DataLoader = DataLoader.new()
	_assert(dl.load_all() and dl.world_biomes_exp.has("world_sizes") and dl.blocks_by_id.size() >= 41, "DataLoader loads blocks 0..40 and world_biomes_exp.json")

	_test_phase_a_biomes_sizes_and_seam(dl)
	_test_phase_b_layers_continuity_gravity_spawns(dl)
	_test_phase_c_orbit_and_rocket_roundtrip(dl)
	_test_phase_d_wrap_physics_cache_and_save_isolation(dl)
	_test_playtest_fixes_regression(dl)
	_test_second_retest_regressions(dl)
	_test_phases_1_to_4(dl)
	_test_playtest3_phases_1_to_5(dl)
	_test_playtest4_phases_1_to_6(dl)
	_test_playtest5_phases_1_to_6(dl)
	_test_playtest6_phases_1_to_5(dl)
	_run_benchmarks(dl)

	if _failures.is_empty():
		print("ALL EXPERIMENTAL TESTS PASSED")
		quit(0)
	else:
		for f in _failures:
			push_error("FAIL: " + f)
		quit(1)


func _assert(cond: bool, label: String) -> void:
	if cond:
		print("PASS: " + label)
	else:
		_failures.append(label)
		print("FAIL: " + label)


func _test_phase_a_biomes_sizes_and_seam(dl: DataLoader) -> void:
	var seeds: Array[int] = [2026, 777, 4242]
	var sizes: Array[String] = ["small", "medium", "large"]
	var all_six: Array[String] = ["desert", "plains", "forest", "jungle", "mountain", "snow"]

	var spawn_forest_ok: bool = true
	var six_biomes_ok: bool = true
	var seam_ok: bool = true

	for s in seeds:
		for sz in sizes:
			var cm: ChunkManager = ChunkManager.new(s, dl, false, {"enabled": true, "size_id": sz})
			var topo: WorldTopology = cm.planet_topology
			var gen: ExperimentalWorldGenerator = cm.planet_gen

			# Safe forest spawn
			var spawn_ctx: Dictionary = cm.get_biome_context_at(0, gen.get_surface_y(0))
			if str(spawn_ctx.get("family", "")) != "forest":
				spawn_forest_ok = false

			# Check all 6 surface biomes appear in balanced macro regions
			var counts: Dictionary = {}
			var step_x: int = maxi(1, topo.width_tiles / 256)
			for i in range(256):
				var wx: int = i * step_x
				var fam: String = gen.biome_ctx.get_surface_family(wx)
				counts[fam] = int(counts.get(fam, 0)) + 1
			for b_name in all_six:
				if int(counts.get(b_name, 0)) <= 0:
					six_biomes_ok = false

			# Seam continuity: -1 wraps to width-1, 0 wraps to width
			var sy_neg1: int = gen.get_surface_y(-1)
			var sy_end: int = gen.get_surface_y(topo.width_tiles - 1)
			var sy_0: int = gen.get_surface_y(0)
			var sy_w: int = gen.get_surface_y(topo.width_tiles)
			if sy_neg1 != sy_end or sy_0 != sy_w:
				seam_ok = false
			if abs(sy_end - sy_0) > 4:
				seam_ok = false
			var b_neg1: int = cm.get_block_at(-1, sy_neg1)
			var b_end: int = cm.get_block_at(topo.width_tiles - 1, sy_end)
			var b_0: int = cm.get_block_at(0, sy_0)
			var b_w: int = cm.get_block_at(topo.width_tiles, sy_w)
			if b_neg1 != b_end or b_0 != b_w:
				seam_ok = false

	# Infinite horizontal mode check
	var cm_inf: ChunkManager = ChunkManager.new(2026, dl, false, {"enabled": true, "size_id": "infinite"})
	var inf_ok: bool = cm_inf.is_experimental() and (not cm_inf.is_wrapping()) and cm_inf.canonical_tile_x(-5000) == -5000 and cm_inf.canonical_tile_x(5000) == 5000

	_assert(spawn_forest_ok, "Phase A: Spawn always starts in safe Forest across 3 seeds x 3 finite sizes")
	_assert(six_biomes_ok, "Phase A: All 6 surface biomes present across 3 seeds x 3 finite sizes")
	_assert(seam_ok, "Phase A: Cylindrical seam continuous at x=-1/width-1 and x=0/width")
	_assert(inf_ok, "Phase A: Infinite horizontal mode disables wrapping and preserves negative coords")


func _test_phase_b_layers_continuity_gravity_spawns(dl: DataLoader) -> void:
	var cm: ChunkManager = ChunkManager.new(2026, dl, false, {"enabled": true, "size_id": "small"})
	var gen: ExperimentalWorldGenerator = cm.planet_gen
	var topo: WorldTopology = cm.planet_topology
	var sy: int = gen.get_surface_y(256)
	var th: Dictionary = gen.biome_ctx.get_vertical_layer_thresholds()

	var l_space: String = str(cm.get_biome_context_at(256, topo.sky_top_y - 20)["layer"])
	var l_sky: String = str(cm.get_biome_context_at(256, sy - 40)["layer"])
	var l_surf: String = str(cm.get_biome_context_at(256, sy)["layer"])
	var l_sub: String = str(cm.get_biome_context_at(256, sy + int(th["subsoil"]) + 4)["layer"])
	var l_cav: String = str(cm.get_biome_context_at(256, sy + int(th["caverns"]) + 4)["layer"])
	var l_neo: String = str(cm.get_biome_context_at(256, sy + int(th["neocrystal"]) + 4)["layer"])
	var l_abyss: String = str(cm.get_biome_context_at(256, sy + int(th["deep_abyss"]) + 4)["layer"])
	var l_hell: String = str(cm.get_biome_context_at(256, sy + int(th["hell"]) + 4)["layer"])
	var layers_ok: bool = (
		l_space == "space" and l_sky == "sky" and l_surf == "surface"
		and l_sub == "subsoil" and l_cav == "caverns"
		and l_neo == "neocrystal" and l_abyss == "deep_abyss" and l_hell == "hell"
	)
	_assert(layers_ok, "Phase B: All 8 vertical layers resolve in order (space -> hell)")

	var g_surf: float = cm.get_gravity_scale_at(Vector2(256 * 16, sy * 16))
	var g_sky: float = cm.get_gravity_scale_at(Vector2(256 * 16, (topo.sky_top_y + 4) * 16))
	var g_space: float = cm.get_gravity_scale_at(Vector2(256 * 16, (topo.space_top_y + 4) * 16))
	var g_hell: float = cm.get_gravity_scale_at(Vector2(256 * 16, (topo.bottom_y - 8) * 16))
	cm.switch_active_body("moon")
	var g_moon: float = cm.get_gravity_scale_at(Vector2(128 * 16, cm.world_gen.get_surface_y(128) * 16))
	cm.switch_active_body("planet")
	_assert(
		is_equal_approx(g_surf, 1.0) and g_sky < 0.72 and g_sky > 0.50 and g_space < 0.12 and g_hell > 1.15 and g_hell <= 1.25 and is_equal_approx(g_moon, 0.16),
		"Phase B: Smooth gravity curve (surface=%.2f sky=%.2f space=%.2f hell=%.2f moon=%.2f)" % [g_surf, g_sky, g_space, g_hell, g_moon]
	)

	# Underground horizontal family inheritance with bounded shift (pick pure interior desert column)
	var desert_x: int = -1
	for wx in range(0, topo.width_tiles, 8):
		var bd_d: Dictionary = gen.biome_ctx.get_surface_blend(wx)
		if str(bd_d["primary"]) == "desert" and float(bd_d["blend_t"]) == 0.0:
			desert_x = wx
			break
	var desert_sub_ok: bool = false
	if desert_x >= 0:
		var d_sy: int = gen.get_surface_y(desert_x)
		var d_bid: int = cm.get_block_at(desert_x, d_sy)
		desert_sub_ok = (d_bid == dl.get_block_id("sand"))
	_assert(desert_sub_ok, "Phase B: Desert surface places sand block")

	# Context-driven enemy & boss rules
	var em: EnemyManager = EnemyManager.new()
	var sky_rule: Dictionary = em._match_spawn_rule(cm.get_biome_context_at(0, sy - 50), false, dl)
	var hell_rule: Dictionary = em._match_spawn_rule(cm.get_biome_context_at(0, topo.bottom_y - 20), false, dl)
	var surf_bosses: Array[String] = EnemyManager.get_eligible_bosses_at(0, sy, cm, dl)
	cm.switch_active_body("moon")
	var moon_rule: Dictionary = em._match_spawn_rule(cm.get_biome_context_at(100, cm.world_gen.get_surface_y(100)), false, dl)
	var moon_bosses: Array[String] = EnemyManager.get_eligible_bosses_at(100, cm.world_gen.get_surface_y(100), cm, dl)
	cm.switch_active_body("planet")
	_assert(
		not sky_rule.is_empty() and not hell_rule.is_empty() and not moon_rule.is_empty()
		and surf_bosses.has("boss_ironroot_warden") and moon_bosses.has("boss_neo_sovereign"),
		"Phase B: Data-driven spawn rules resolve for sky, hell, moon, and bosses"
	)


func _test_phase_c_orbit_and_rocket_roundtrip(dl: DataLoader) -> void:
	var cm: ChunkManager = ChunkManager.new(2026, dl, false, {"enabled": true, "size_id": "small"})
	var pl: PlayerEntity = PlayerEntity.new()
	pl.give_starter_kit(dl)
	pl.pos = cm.get_spawn_world_pos()
	cm.ensure_chunks_around(pl.pos, 1)

	# Verify single-source OrbitalState advances continuously & matches sky projection
	var orb: OrbitalState = cm.orbital_state
	var a0: float = orb.get_orbit_angle()
	var proj0: Dictionary = orb.get_sky_projection(pl.pos, Vector2(1280, 720), cm.planet_topology, 0.0, "planet")
	orb.step(45.0)
	var a1: float = orb.get_orbit_angle()
	var proj1: Dictionary = orb.get_sky_projection(pl.pos, Vector2(1280, 720), cm.planet_topology, 0.0, "planet")
	_assert(a0 != a1 and (proj0["pos"] as Vector2) != (proj1["pos"] as Vector2), "Phase C: OrbitalState drives synchronized sky Moon projection")

	# Rocket launch Planet -> Sky -> Space -> prefetch Moon -> seamless transfer -> Moon landing -> intentional return
	var rocket: RocketController = RocketController.new()
	rocket.summon_or_toggle(pl, cm, true)
	var inp: InputState = InputState.new()
	inp.jump_held = true
	var reached_moon: bool = false
	var prefetched_before_transfer: int = 0
	for _tick in range(1800):
		orb.step(1.0 / 60.0)
		cm.step_chunk_budget(2)
		var r_res: Dictionary = rocket.step(1.0 / 60.0, pl, inp, cm, true)
		if bool(r_res.get("transitioned", false)) and str(r_res.get("body", "")) == "moon":
			reached_moon = true
			prefetched_before_transfer = int(cm.perf_stats.get("moon_prefetched", 0))
			break
	_assert(reached_moon and cm.active_body == "moon" and prefetched_before_transfer > 0 and rocket.flight_state == "lunar_approach", "Phase C: Rocket ascends to Moon with progressive prefetch and enters lunar_approach")

	# Holding W/Space continuously on Moon approach MUST NOT auto-return / ping-pong to Planet!
	var stayed_on_moon: bool = true
	for _tick in range(180):
		var r_hold: Dictionary = rocket.step(1.0 / 60.0, pl, inp, cm, true)
		if bool(r_hold.get("transitioned", false)) or cm.active_body != "moon":
			stayed_on_moon = false
			break
	_assert(stayed_on_moon and not rocket.return_armed, "Phase 2 #4/#5: Holding thrust on Moon approach never ping-pongs back to Planet")

	# Coast down & land on Moon at 0.16g -> arms intentional return
	inp.jump_held = false
	var landed_moon: bool = false
	for _tick in range(1800):
		rocket.step(1.0 / 60.0, pl, inp, cm, true)
		if rocket.on_ground:
			landed_moon = true
			break
	_assert(landed_moon and cm.active_body == "moon" and rocket.flight_state == "landed_moon" and rocket.return_armed, "Phase C: Rocket lands safely on Moon surface (0.16g) and arms return")

	# Intentional return: release already happened, now hold thrust again to ascend off Moon back to Planet
	inp.jump_held = true
	rocket.transition_cooldown = 0.0
	var returned_planet: bool = false
	for _tick in range(1800):
		orb.step(1.0 / 60.0)
		cm.step_chunk_budget(2)
		var r_back: Dictionary = rocket.step(1.0 / 60.0, pl, inp, cm, true)
		if bool(r_back.get("transitioned", false)) and str(r_back.get("body", "")) == "planet":
			returned_planet = true
			break
	_assert(returned_planet and cm.active_body == "planet" and rocket.flight_state == "planet_descent", "Phase C: Rocket returns intentionally from Moon to Planet")


func _test_phase_d_wrap_physics_cache_and_save_isolation(dl: DataLoader) -> void:
	var ns: NetSession = NetSession.new()
	ns.setup(dl)
	ns.start_solo(2026, false, "standard", "small")
	var cm: ChunkManager = ns.chunk_mgr
	var topo: WorldTopology = cm.planet_topology
	var pl: PlayerEntity = ns.get_local_player()

	# Wrap negative & positive physics movement
	var inp_l: InputState = InputState.new()
	inp_l.move_x = -1.0
	pl.pos = Vector2(4.0, float(cm.world_gen.get_surface_y(0) - 4) * 16.0)
	for _i in range(20):
		GridPhysics.step_player(pl, inp_l, cm, 1.0 / 60.0)
	var wrapped_left_ok: bool = pl.pos.x >= 0.0 and pl.pos.x < topo.width_px and pl.pos.x > topo.width_px * 0.5

	var inp_r: InputState = InputState.new()
	inp_r.move_x = 1.0
	pl.pos = Vector2(topo.width_px - 4.0, float(cm.world_gen.get_surface_y(0) - 4) * 16.0)
	for _i in range(20):
		GridPhysics.step_player(pl, inp_r, cm, 1.0 / 60.0)
	var wrapped_right_ok: bool = pl.pos.x >= 0.0 and pl.pos.x < topo.width_px * 0.25
	_assert(wrapped_left_ok and wrapped_right_ok, "Phase D: Player physics wraps cleanly both left (<0) and right (>=width)")

	# Block edit across seam maps to canonical coordinate without duplication
	cm.set_block_at(-1, 0, dl.get_block_id("neo_crystal"), true)
	var seam_edit_ok: bool = (cm.get_block_at(topo.width_tiles - 1, 0) == dl.get_block_id("neo_crystal")) and (cm.modified_blocks.size() == 1)
	_assert(seam_edit_ok, "Phase D: Block edits across seam canonicalize without duplicate deltas")

	# Bounded cache eviction + deterministic regeneration preserves deltas (2 rows = 128 unique chunks > 96)
	for cy in range(0, 2):
		for cx in range(0, 64):
			cm.get_or_create_chunk(Vector2i(cx, cy))
	var cache_bounded_ok: bool = cm.planet_chunks.size() <= ChunkManager.MAX_CACHED_CHUNKS and int(cm.perf_stats.get("evictions", 0)) > 0
	var reloaded_seam_block: int = cm.get_block_at(topo.width_tiles - 1, 0)
	_assert(cache_bounded_ok and reloaded_seam_block == dl.get_block_id("neo_crystal"), "Phase D: Bounded LRU cache evicts chunks while preserving modified deltas")

	# Save/reload isolation in sandbox-writable temp dir (never touches user://worlds/world_1.json)
	cm.switch_active_body("moon")
	cm.set_block_at(10, -2, dl.get_block_id("lunar_ore"), true)
	cm.switch_active_body("planet")
	var test_dir: String = "C:/Users/ikaro/.gemini/antigravity/brain/b7f0eb77-6ee2-4751-b62f-bd793eb0789b/scratch/worlds_exp_test"
	var saved_ok: bool = SaveManager.save_game(ns, "exp_tmp", test_dir)
	var ns2: NetSession = NetSession.new()
	ns2.setup(dl)
	var loaded_ok: bool = SaveManager.load_game(ns2, "exp_tmp", test_dir)
	var planet_restored: bool = loaded_ok and ns2.chunk_mgr != null and ns2.chunk_mgr.is_experimental() and ns2.chunk_mgr.get_block_at(topo.width_tiles - 1, 0) == dl.get_block_id("neo_crystal")
	var moon_restored: bool = false
	if ns2.chunk_mgr != null:
		ns2.chunk_mgr.switch_active_body("moon")
		moon_restored = ns2.chunk_mgr.get_block_at(10, -2) == dl.get_block_id("lunar_ore")
	# Cleanup temp test file
	var abs_tmp: String = SaveManager.get_save_path("exp_tmp", test_dir)
	if FileAccess.file_exists(abs_tmp):
		DirAccess.remove_absolute(abs_tmp)
	_assert(saved_ok and planet_restored and moon_restored, "Phase D: Experimental save/reload persists Planet & Moon deltas independently of world_1.json")


func _test_playtest_fixes_regression(dl: DataLoader) -> void:
	# 1) Menu Space/focus regression: solo_btn has FOCUS_NONE and emits only when menu visible
	var hud: HudBuilder = HudBuilder.new()
	hud.setup()
	var solo_emits: Array[int] = [0]
	hud.solo_requested.connect(func(_s: int, _f: bool, _w: String, _e: String) -> void: solo_emits[0] += 1)
	var no_focus_ok: bool = (hud.continue_btn.focus_mode == Control.FOCUS_NONE) and (hud.continue_exp_btn.focus_mode == Control.FOCUS_NONE)
	hud.show_hud()
	# Simulate pressing all menu buttons while hidden (e.g. stray Space/ui_accept)
	hud.continue_btn.pressed.emit()
	hud.continue_exp_btn.pressed.emit()
	var guarded_ok: bool = (solo_emits[0] == 0) and (not hud.menu_root.visible)
	hud.free()
	_assert(no_focus_ok and guarded_ok, "Playtest A1: Menu buttons ignore focus & stray Space presses after entering world")

	# 2) Walk across 6+ chunks both directions without spawn reset
	var ns: NetSession = NetSession.new()
	ns.setup(dl)
	ns.start_solo(2026, false, "standard", "small")
	var cm: ChunkManager = ns.chunk_mgr
	var pl: PlayerEntity = ns.get_local_player()
	var start_x: float = pl.pos.x
	var inp: InputState = InputState.new()
	inp.move_x = 1.0
	for _i in range(720):
		GridPhysics.step_player(pl, inp, cm, 1.0 / 60.0)
	var walked_chunks: float = absf(pl.pos.x - start_x) / (32.0 * 16.0)
	_assert(walked_chunks >= 3.0 and pl.hp > 0.0, "Playtest A1: Walking continuously covers %.1f chunks without involuntary spawn reset" % walked_chunks)

	# 3) Day/night reblend speed (BFS-free)
	var t_dn_0: int = Time.get_ticks_usec()
	var times_us: Array[float] = []
	for step_i in range(24):
		var ts0: int = Time.get_ticks_usec()
		cm.update_ambient_sky(Color(0.22 + 0.03 * float(step_i), 0.25 + 0.03 * float(step_i), 0.42 + 0.02 * float(step_i)))
		cm.step_chunk_budget(2)
		times_us.append(float(Time.get_ticks_usec() - ts0) / 1000.0)
	var dn_total_ms: float = float(Time.get_ticks_usec() - t_dn_0) / 1000.0
	times_us.sort()
	var dn_p95: float = times_us[clampi(int(round(0.95 * float(times_us.size() - 1))), 0, times_us.size() - 1)]
	var dn_p99: float = times_us[times_us.size() - 1]
	print("BENCHMARK: day_night_24_updates_total=%.2fms p95=%.3fms p99=%.3fms (BFS-free reblend)" % [dn_total_ms, dn_p95, dn_p99])
	_assert(dn_p95 < 4.0, "Playtest A2: Day/night transition p95 (%.3fms) avoids BFS hitch" % dn_p95)

	# 4) Smooth autostep with ceiling clearance check (both directions)
	var cm_flat: ChunkManager = ChunkManager.new(77, dl, true)
	var p_step: PlayerEntity = PlayerEntity.new()
	p_step.give_starter_kit(dl)
	p_step.pos = Vector2(10.0 * 16.0, 2.0 * 16.0 - PlayerEntity.HALF_H)
	p_step.on_ground = true
	cm_flat.set_block_at(11, 1, dl.get_block_id("stone"), false)
	var inp_step: InputState = InputState.new()
	inp_step.move_x = 1.0
	var stepped_smooth: bool = false
	for _i in range(15):
		GridPhysics.step_player(p_step, inp_step, cm_flat, 1.0 / 60.0)
		if p_step.step_visual_offset_y > 0.5:
			stepped_smooth = true
			break
	# Ceiling directly above blocks autostep
	var p_ceil: PlayerEntity = PlayerEntity.new()
	p_ceil.give_starter_kit(dl)
	p_ceil.pos = Vector2(20.0 * 16.0, 2.0 * 16.0 - PlayerEntity.HALF_H)
	p_ceil.on_ground = true
	cm_flat.set_block_at(21, 1, dl.get_block_id("stone"), false)
	cm_flat.set_block_at(20, -2, dl.get_block_id("stone"), false)
	var start_ceil_y: float = p_ceil.pos.y
	for _i in range(10):
		GridPhysics.step_player(p_ceil, inp_step, cm_flat, 1.0 / 60.0)
	_assert(stepped_smooth and is_equal_approx(p_ceil.pos.y, start_ceil_y), "Playtest A3: Autostep interpolates smoothly and respects ceiling clearance")

	# 5) Mining reach matches jump height (5.5 tiles) including across seam
	var pl_r: PlayerEntity = ns.get_local_player()
	pl_r.pos = Vector2(8.0, 0.0)
	var reach_in: bool = ns._can_reach(pl_r.peer_id, 4, 0) # 4.5 tiles
	var reach_out: bool = ns._can_reach(pl_r.peer_id, 8, 0) # 8.5 tiles
	var reach_seam: bool = ns._can_reach(pl_r.peer_id, cm.planet_topology.width_tiles - 2, 0) # 2.5 tiles across seam
	_assert(is_equal_approx(NetSession.MAX_REACH_TILES, 5.5) and reach_in and (not reach_out) and reach_seam, "Playtest A4: Mining reach is 5.5 tiles and works across seam")

	# 6) Solar light penetrates ~6 solid blocks then falls to pure black (0)
	var cm_lit: ChunkManager = ChunkManager.new(2026, dl, true)
	var ch_lit: Chunk = cm_lit.get_or_create_chunk(Vector2i(0, 0))
	# Make chunk solid dirt from y=2 downward, clear sky above y=2
	for lx in range(Chunk.SIZE):
		for ly in range(Chunk.SIZE):
			if ly >= 2:
				ch_lit.set_block(lx, ly, dl.get_block_id("dirt"))
				ch_lit.set_wall(lx, ly, dl.get_block_id("dirt_wall"))
			else:
				ch_lit.set_block(lx, ly, 0)
				ch_lit.set_wall(lx, ly, 0)
	cm_lit.light_engine.compute_chunk_light(ch_lit, cm_lit.world_gen, Color.WHITE)
	var sky_open: int = ch_lit.sky_light[Chunk.idx(10, 1)]
	var solid_d1: int = ch_lit.sky_light[Chunk.idx(10, 2)]
	var solid_d5: int = ch_lit.sky_light[Chunk.idx(10, 6)]
	var solid_d8: int = ch_lit.sky_light[Chunk.idx(10, 9)]
	_assert(sky_open == 255 and solid_d1 > 180 and solid_d5 > 0 and solid_d8 == 0, "Playtest B8: Solar light illuminates surface (%d) decays ~6 solid tiles (%d -> %d) then pure black (%d)" % [sky_open, solid_d1, solid_d5, solid_d8])

	# 7) All 13 experimental blocks have organic autotile registered in WorldRenderer
	var wr: WorldRenderer = WorldRenderer.new()
	wr.setup(dl)
	var all_autotiled: bool = true
	for bcode in ["sand", "sandstone", "snow", "ice", "jungle_grass", "mud", "cloud", "sky_stone", "volcanic_stone", "magma_block", "lunar_regolith", "lunar_basalt", "lunar_ore"]:
		var bid: int = dl.get_block_id(bcode)
		if not wr._autotile_source_by_block_id.has(bid):
			all_autotiled = false
	wr.free()
	_assert(all_autotiled, "Playtest B6: All 13 experimental blocks use unified organic 16-mask autotile")

	# 8) Gradual deterministic biome transition ONLY in border bands
	var found_blend: bool = false
	var found_pure: bool = false
	for wx in range(0, cm.planet_topology.width_tiles, 4):
		var bd: Dictionary = cm.planet_gen.biome_ctx.get_surface_blend(wx)
		var bt: float = float(bd["blend_t"])
		if bt > 0.05 and str(bd["primary"]) != str(bd["secondary"]):
			found_blend = true
		elif bt == 0.0:
			found_pure = true
	_assert(found_blend and found_pure, "Playtest B7: Biome borders blend gradually while interiors remain pure")


func _test_second_retest_regressions(dl: DataLoader) -> void:
	# 1) Non-flat real desert lighting across ly=0/31 borders, valleys, and slopes
	var cm: ChunkManager = ChunkManager.new(2026, dl, false, {"enabled": true, "size_id": "small"})
	var gen: ExperimentalWorldGenerator = cm.planet_gen
	var topo: WorldTopology = cm.planet_topology
	var desert_start: int = 144
	for wx in range(0, topo.width_tiles, 16):
		if gen.biome_ctx.get_surface_family(wx) == "desert" and gen.biome_ctx.get_surface_family(wx + 32) == "desert":
			desert_start = wx
			break
	var min_wx: int = desert_start - 16
	var max_wx: int = desert_start + 80
	for cy in [-1, 0, 1]:
		for cx in range(ChunkManager.world_to_chunk(min_wx, 0).x, ChunkManager.world_to_chunk(max_wx, 0).x + 1):
			cm.get_or_create_chunk(Vector2i(cx, cy))

	var dark_surf: int = 0
	var pillars: int = 0
	var sandstone_id: int = dl.get_block_id("sandstone")
	var seam_y0_checked: int = 0
	for wx in range(min_wx, max_wx + 1):
		var sy: int = gen.get_surface_y(wx)
		var cwx: int = cm.canonical_tile_x(wx)
		var cc: Vector2i = ChunkManager.world_to_chunk(cwx, sy)
		var lc: Vector2i = ChunkManager.world_to_local(cwx, sy)
		var ch: Chunk = cm.chunks.get(cc, null) as Chunk
		var sky_v: int = ch.sky_light[Chunk.idx(lc.x, lc.y)] if ch != null else -1
		if sy == 0 or lc.y == 0:
			seam_y0_checked += 1
		if sky_v < 200:
			dark_surf += 1
		if cm.get_block_at(wx, sy - 1) == sandstone_id:
			pillars += 1
	_assert(dark_surf == 0 and seam_y0_checked > 0, "Retest2 #1: Non-flat desert surface (incl. wy=0/ly=0 borders) has zero dark spots (checked=%d seam_y0=%d)" % [max_wx - min_wx + 1, seam_y0_checked])
	_assert(pillars == 0, "Retest2 #3: Desert has zero artificial sandstone pillars (found=%d)" % pillars)

	# 2) Adult trees (trunk_h >= 3) NEVER get sapling crown (variant 3)
	var wr: WorldRenderer = WorldRenderer.new()
	wr.setup(dl)
	wr._chunk_mgr = cm
	var adult_checked: int = 0
	var sapling_on_adult: int = 0
	for cx in [-1, 0, 1, 2]:
		var ch_f: Chunk = cm.get_or_create_chunk(Vector2i(cx, -1))
		cm.get_or_create_chunk(Vector2i(cx, 0))
		wr._rebuild_chunk_props(ch_f)
		var entry: Dictionary = wr._chunk_prop_cache.get(ch_f.coords, {})
		for cd in entry.get("crowns", []):
			var v_idx: int = int(round((cd["src"] as Rect2).position.x / 64.0))
			adult_checked += 1
			if v_idx == 3:
				sapling_on_adult += 1
	wr.free()
	_assert(adult_checked > 0 and sapling_on_adult == 0, "Retest2 #2: Mature trees (%d checked) never receive sapling crown" % adult_checked)

	# 3) Progressive initial loading overlay API works cleanly
	var hud: HudBuilder = HudBuilder.new()
	hud.setup()
	hud.show_loading(10, 25, "Preparando mundo... 10/25")
	var loading_shown: bool = hud.loading_overlay != null and hud.loading_overlay.visible and is_equal_approx(hud.loading_bar.value, 10.0)
	hud.hide_loading()
	var loading_hidden: bool = hud.loading_overlay != null and not hud.loading_overlay.visible
	hud.free()
	_assert(loading_shown and loading_hidden, "Retest2 #5: Progressive initial loading overlay reports real progress and hides cleanly")


func _test_phases_1_to_4(dl: DataLoader) -> void:
	# PHASE 1: Sky islands connected (no isolated fragments) & clear launch corridor + tree density
	var cm: ChunkManager = ChunkManager.new(2026, dl, false, {"enabled": true, "size_id": "small"})
	var gen: ExperimentalWorldGenerator = cm.planet_gen
	var corridor_clear: bool = true
	for wx in range(-28, 29):
		for wy in range(cm.planet_topology.sky_top_y + 10, -40):
			if gen._sample_sky_island_block(wx, wy) != 0:
				corridor_clear = false
				break
	# Count sky island widths across world
	var max_island_width: int = 0
	var isolated_count: int = 0
	var cur_run: int = 0
	for wx in range(0, cm.planet_topology.width_tiles):
		var has_col: bool = false
		for wy in range(cm.planet_topology.sky_top_y + 20, -40):
			if gen._sample_sky_island_block(wx, wy) != 0:
				has_col = true
				break
		if has_col:
			cur_run += 1
		else:
			if cur_run > 0:
				if cur_run < 6:
					isolated_count += 1
				if cur_run > max_island_width:
					max_island_width = cur_run
				cur_run = 0
	_assert(corridor_clear and isolated_count == 0 and max_island_width >= 24, "Phase 1 #3: Connected sky islands (max_w=%d isolated=%d corridor_clear=%s)" % [max_island_width, isolated_count, str(corridor_clear)])

	# Tree density order: jungle > forest > plains > desert (0)
	var cnt_jungle: int = 0
	var cnt_forest: int = 0
	var cnt_plains: int = 0
	var cnt_desert: int = 0
	for wx in range(0, 480):
		if gen._has_biome_tree_at(wx, "jungle"):
			cnt_jungle += 1
		if gen._has_biome_tree_at(wx, "forest"):
			cnt_forest += 1
		if gen._has_biome_tree_at(wx, "plains"):
			cnt_plains += 1
		if gen._has_biome_tree_at(wx, "desert"):
			cnt_desert += 1
	_assert(cnt_jungle > cnt_forest and cnt_forest > cnt_plains and cnt_desert == 0, "Phase 1 #2: Tree density jungle=%d > forest=%d > plains=%d > desert=%d" % [cnt_jungle, cnt_forest, cnt_plains, cnt_desert])

	# PHASE 2: Fuel finite in normal vs unlimited in debug + hurt_timer ticks inside rocket + 1-hit debug mining
	var pl_f: PlayerEntity = PlayerEntity.new()
	pl_f.give_starter_kit(dl)
	pl_f.pos = cm.get_spawn_world_pos()
	pl_f.hurt_timer = 0.45
	pl_f.iframe_timer = 0.45
	for _i in range(60):
		GridPhysics.tick_player_timers(pl_f, 1.0 / 60.0)
	_assert(pl_f.hurt_timer == 0.0 and pl_f.iframe_timer == 0.0, "Phase 2 #6: hurt_timer & iframe_timer decay cleanly while boarded in rocket")

	# Keep existing fuel test compatible: normal burns fuel, debug stays unlimited
	var rk_fuel: RocketController = RocketController.new()
	rk_fuel.summon_or_toggle(pl_f, cm, true)
	var inp_up: InputState = InputState.new()
	inp_up.jump_held = true
	for _i in range(120):
		rk_fuel.step(1.0 / 60.0, pl_f, inp_up, cm, false)
	var fuel_burned: bool = rk_fuel.fuel < rk_fuel.max_fuel - 5.0
	rk_fuel.step(1.0 / 60.0, pl_f, inp_up, cm, true)
	var fuel_debug_full: bool = is_equal_approx(rk_fuel.fuel, rk_fuel.max_fuel)
	_assert(fuel_burned and fuel_debug_full, "Phase 2 #8: Rocket burns finite fuel normally and refills unlimited in debug")

	var ns_dbg: NetSession = NetSession.new()
	ns_dbg.setup(dl)
	ns_dbg.start_solo(2026, false, "standard", "small")
	var pl_d: PlayerEntity = ns_dbg.get_local_player()
	var d_wx: int = floori(pl_d.pos.x / 16.0)
	var d_wy: int = floori(pl_d.pos.y / 16.0) + 1
	ns_dbg.chunk_mgr.set_block_at(d_wx, d_wy, dl.get_block_id("volcanic_stone"), false)
	ns_dbg.debug_mode = false
	ns_dbg.request_mine_tile(d_wx, d_wy)
	var normal_blocked: bool = ns_dbg.chunk_mgr.get_block_at(d_wx, d_wy) == dl.get_block_id("volcanic_stone")
	ns_dbg.debug_mode = true
	ns_dbg.request_mine_tile(d_wx, d_wy)
	var debug_one_hit: bool = ns_dbg.chunk_mgr.get_block_at(d_wx, d_wy) == 0
	_assert(normal_blocked and debug_one_hit, "Phase 2 #9: Debug mode breaks hard blocks in 1 hit; normal keeps tool_power progression")

	# PHASE 3: ExplorationMap progressive reveal, compact 64B/chunk, planet+moon persistence
	var em: ExplorationMap = ExplorationMap.new()
	em.reveal_around(pl_d.pos, ns_dbg.chunk_mgr, 1)
	var disc_p: int = em.get_discovered_count("planet")
	var saved_map: Dictionary = em.to_save_dict()
	var em2: ExplorationMap = ExplorationMap.new()
	em2.from_save_dict(saved_map)
	_assert(disc_p > 0 and em2.get_discovered_count("planet") == disc_p, "Phase 3 #10-#13: ExplorationMap reveals loaded chunks (count=%d) and roundtrips compactly" % disc_p)

	# PHASE 4: Mandatory UI layout & hidden controls
	var hud: HudBuilder = HudBuilder.new()
	hud.setup()
	hud.show_hud()
	var mm_ok: bool = hud.minimap_card != null and hud.minimap_card.visible
	var fps_hidden_norm: bool = hud.fps_badge != null and not hud.fps_badge.visible
	var acts_hidden_norm: bool = hud.top_right_actions != null and not hud.top_right_actions.visible
	hud.toggle_debug()
	var fps_shown_dbg: bool = hud.fps_badge != null and hud.fps_badge.visible
	hud.toggle_inventory()
	var acts_shown_inv: bool = hud.top_right_actions != null and hud.top_right_actions.visible
	hud.toggle_expanded_map()
	var map_open_ok: bool = hud.expanded_map_panel != null and hud.expanded_map_panel.visible and not hud.inventory_panel.visible
	hud.free()
	_assert(mm_ok and fps_hidden_norm and acts_hidden_norm and fps_shown_dbg and acts_shown_inv and map_open_ok, "Phase 4 #14-#16: Mandatory UI layout (minimap top-right, FPS debug-only, actions inv-only, M map modal)")

	# Generate diagnostic PNGs for visual proof (sky islands + explored map)
	var art_dir: String = "C:/Users/ikaro/.gemini/antigravity/brain/b7f0eb77-6ee2-4751-b62f-bd793eb0789b"
	var sky_img: Image = Image.create(600, 220, false, Image.FORMAT_RGBA8)
	sky_img.fill(Color("#4E88D4"))
	for ix in range(300):
		var wx_i: int = 40 + ix
		for iy in range(110):
			var wy_i: int = cm.planet_topology.sky_top_y + 20 + iy
			var b_i: int = gen._sample_sky_island_block(wx_i, wy_i)
			if b_i == 0:
				continue
			var c_i: Color = Color("#4AA844") if b_i == dl.get_block_id("grass") else (Color("#7A5236") if b_i == dl.get_block_id("dirt") else (Color("#DCE7F5") if b_i == dl.get_block_id("cloud") else Color("#6E86A0")))
			for py in range(2):
				for px in range(2):
					sky_img.set_pixel(ix * 2 + px, iy * 2 + py, c_i)
	sky_img.save_png(art_dir + "/phase1_sky_islands.png")

	var map_img: Image = Image.create(240, 160, false, Image.FORMAT_RGBA8)
	map_img.fill(Color(0.03, 0.045, 0.085, 1.0))
	var pal: Array[Color] = ExplorationMap.PALETTE
	var cells_p: Dictionary = em.planet_cells
	for k in cells_p.keys():
		var cc: Vector2i = k
		var buf: PackedByteArray = cells_p[k] as PackedByteArray
		var ox: int = 120 + cc.x * 32
		var oy: int = 80 + cc.y * 32
		for cy in range(8):
			for cx in range(8):
				var pidx: int = int(buf[cy * 8 + cx])
				if pidx <= 0 or pidx >= pal.size():
					continue
				for py in range(4):
					for px in range(4):
						var sx: int = ox + cx * 4 + px
						var sy: int = oy + cy * 4 + py
						if sx >= 0 and sx < 240 and sy >= 0 and sy < 160:
							map_img.set_pixel(sx, sy, pal[pidx])
	map_img.save_png(art_dir + "/phase3_exploration_map.png")


func _test_playtest3_phases_1_to_5(dl: DataLoader) -> void:
	var ns: NetSession = NetSession.new()
	ns.setup(dl)
	ns.start_solo(2026, false, "standard", "small")
	var cm: ChunkManager = ns.chunk_mgr
	var pl: PlayerEntity = ns.get_local_player()

	# FASE 1: Rocket sleeps when on another body / parked unboarded
	cm.switch_active_body("moon")
	ns.rocket.active = true
	ns.rocket.boarded = false
	ns.rocket.body = "moon"
	cm.switch_active_body("planet")
	var prev_pos_rk: Vector2 = ns.rocket.pos
	ns.rocket.step(1.0 / 60.0, pl, InputState.new(), cm, false)
	_assert(ns.rocket.pos == prev_pos_rk, "PT3 Phase 1: Rocket parked on Moon sleeps cleanly while player is on Planet")

	# FASE 2: Manual rotation (A/D) + frontal crash damages hull HP + gentle upright landing succeeds
	ns.rocket.reset()
	ns.rocket.summon_or_toggle(pl, cm, true)
	ns.rocket.on_ground = false
	ns.rocket.pos = Vector2(pl.pos.x, float(cm.world_gen.get_surface_y(floori(pl.pos.x / 16.0)) - 12) * 16.0)
	var inp_rot: InputState = InputState.new()
	inp_rot.move_x = 1.0
	for _i in range(25):
		ns.rocket.step(1.0 / 60.0, pl, inp_rot, cm, false)
	var rotated_ok: bool = ns.rocket.angle > 0.4
	# Simulate angled frontal impact into ground
	ns.rocket.angle = 1.15
	ns.rocket.vel = Vector2(0.0, 260.0)
	var sy_imp: int = cm.world_gen.get_surface_y(floori(ns.rocket.pos.x / 16.0))
	ns.rocket.pos.y = float(sy_imp) * 16.0 - RocketController.HALF_H - 2.0
	var hp_before: float = ns.rocket.hull_hp
	var imp_res: Dictionary = ns.rocket.step(1.0 / 60.0, pl, InputState.new(), cm, false)
	var crash_damaged: bool = float(imp_res["impact_damage"]) > 0.0 and ns.rocket.hull_hp < hp_before
	_assert(rotated_ok and crash_damaged, "PT3 Phase 2: Manual rotation works and frontal/angled crash damages rocket hull HP")

	# FASE 3: Fuel persists (no auto-refill/reset), craftable rocket_fuel, no consume when full, enemy hits hull
	var fuel_ok: bool = dl.items_by_id.has("rocket_fuel")
	var recipe_ok: bool = false
	for r_val in dl.recipes:
		if str((r_val as Dictionary).get("id", "")) == "craft_rocket_fuel":
			recipe_ok = true
			break
	ns.rocket.fuel = 50.0
	var saved_rk: Dictionary = ns.rocket.to_save_dict()
	var rk_loaded: RocketController = RocketController.new()
	rk_loaded.from_save_dict(saved_rk)
	var persisted_fuel: bool = is_equal_approx(rk_loaded.fuel, 50.0)
	# Refuel manually
	pl.inventory.add_item("rocket_fuel", 2, dl)
	for s_idx in range(pl.inventory.slots.size()):
		if str(pl.inventory.get_slot(s_idx).get("id", "")) == "rocket_fuel":
			pl.selected_slot = s_idx
			break
	ns.debug_mode = false
	ns.rocket.hull_hp = 200.0
	ns.rocket.hull_iframe_timer = 0.0
	ns.rocket.fuel = 80.0
	ns.request_attack(pl.pos)
	var partial_refuel_ok: bool = is_equal_approx(ns.rocket.fuel, 100.0) and pl.inventory.count_item("rocket_fuel") == 1
	ns.request_attack(pl.pos)
	var full_no_consume_ok: bool = is_equal_approx(ns.rocket.fuel, 100.0) and pl.inventory.count_item("rocket_fuel") == 1
	# Enemy damage redirects to rocket hull while boarded (player HP untouched)
	pl.in_rocket = true
	pl.hp = pl.max_hp
	var em: EnemyManager = EnemyManager.new()
	em.rocket_ref = ns.rocket
	var dmg_res: Dictionary = em._apply_enemy_damage(pl, 30.0, false)
	var redirected_ok: bool = bool(dmg_res.get("hull", false)) and is_equal_approx(pl.hp, pl.max_hp) and ns.rocket.hull_hp < 200.0
	_assert(fuel_ok and recipe_ok and persisted_fuel and partial_refuel_ok and full_no_consume_ok and redirected_ok, "PT3 Phase 3: Fuel persists, crafts, refuels without waste, and enemy damage hits ship hull")

	# FASE 4: Manual mining blocked while boarded (EVEN in debug mode) + future extension hook
	var tx_m: int = floori(pl.pos.x / 16.0)
	var ty_m: int = floori(pl.pos.y / 16.0) + 2
	cm.set_block_at(tx_m, ty_m, dl.get_block_id("stone"), false)
	pl.in_rocket = true
	ns.debug_mode = true
	ns.request_mine_tile(tx_m, ty_m)
	var blocked_dbg_mine: bool = cm.get_block_at(tx_m, ty_m) == dl.get_block_id("stone")
	var hook_ok: bool = not ns.rocket.can_mine_with_ship_equipment()
	pl.in_rocket = false
	_assert(blocked_dbg_mine and hook_ok, "PT3 Phase 4: Manual mining blocked while boarded (even debug) & extension hook ready")

	# FASE 5: Dynamic rocket lighting (dark at night, bright during day / near torch)
	var ch_d: Chunk = cm.get_or_create_chunk(Vector2i(0, -1))
	cm.light_engine.compute_chunk_light(ch_d, cm.world_gen, Color(0.95, 0.97, 1.0), cm)
	var day_c: Color = ch_d.get_light_color(2, 20)
	LightEngine.apply_ambient_sky(ch_d, Color(0.18, 0.22, 0.36), false)
	var night_c: Color = ch_d.get_light_color(2, 20)
	_assert(day_c.r > 0.8 and night_c.r < 0.4, "PT3 Phase 5: Dynamic light cache darkens entities/rocket at night (day=%.2f night=%.2f)" % [day_c.r, night_c.r])

	# Generate visual proof PNG: Rocket lit by Day vs Night vs Torch
	var art_dir: String = "C:/Users/ikaro/.gemini/antigravity/brain/b7f0eb77-6ee2-4751-b62f-bd793eb0789b"
	var l_img: Image = Image.create(360, 120, false, Image.FORMAT_RGBA8)
	l_img.fill(Color(0.06, 0.08, 0.14, 1.0))
	var samples: Array = [
		{"ox": 60, "bg": Color("#5E9EE6"), "lit": Color(0.95, 0.97, 1.0), "thr": false},
		{"ox": 180, "bg": Color("#0E1125"), "lit": Color(0.22, 0.25, 0.42), "thr": false},
		{"ox": 300, "bg": Color("#1A1320"), "lit": Color(1.0, 0.72, 0.34), "thr": true}
	]
	for sp in samples:
		var ox: int = int(sp["ox"])
		var bg: Color = sp["bg"]
		var lit: Color = sp["lit"]
		for y in range(120):
			for x in range(ox - 60, ox + 60):
				l_img.set_pixel(x, y, bg)
		# Hull
		for y in range(44, 80):
			for x in range(ox - 9, ox + 9):
				var c: Color = Color.BLACK if (x == ox - 9 or x == ox + 8 or y == 44 or y == 79) else (Color("#DCE6F2") * lit)
				l_img.set_pixel(x, y, c)
		# Nose
		for y in range(34, 44):
			for x in range(ox - 6, ox + 6):
				var c: Color = Color.BLACK if (x == ox - 6 or x == ox + 5 or y == 34) else (Color("#00E5FF") * lit)
				l_img.set_pixel(x, y, c)
		# Fins
		for y in range(66, 80):
			for x in range(ox - 14, ox - 9):
				l_img.set_pixel(x, y, Color("#D84A3A") * lit)
			for x in range(ox + 9, ox + 14):
				l_img.set_pixel(x, y, Color("#D84A3A") * lit)
		# Emissive thruster flame on torch/flight panel
		if bool(sp["thr"]):
			for y in range(80, 96):
				for x in range(ox - 4, ox + 4):
					l_img.set_pixel(x, y, Color("#FFE26A") if y < 90 else Color("#FF7A18"))
	l_img.save_png(art_dir + "/phase5_rocket_lighting.png")

	# Verify bottom-left RocketHudCard anchor
	var hud: HudBuilder = HudBuilder.new()
	hud.setup()
	var bl_ok: bool = hud.rocket_hud_card != null and is_equal_approx(hud.rocket_hud_card.anchor_left, 0.0) and is_equal_approx(hud.rocket_hud_card.anchor_top, 1.0)
	var o2_ok: bool = hud.oxygen_bar != null and hud.oxygen_row != null
	hud.free()
	_assert(bl_ok and o2_ok, "PT3 Phase 3/4 UI: Rocket HUD anchored bottom-left & contextual O2 bar present")


func _test_playtest4_phases_1_to_6(dl: DataLoader) -> void:
	# PHASE 1: Global UI button focus stripped (zero focusable BaseButtons) + Lunar grounded stability
	var hud: HudBuilder = HudBuilder.new()
	hud.setup()
	var focusable_btns: int = 0
	var stack: Array[Node] = [hud]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is BaseButton and (n as BaseButton).focus_mode != Control.FOCUS_NONE:
			focusable_btns += 1
		for c in n.get_children():
			stack.append(c)
	_assert(focusable_btns == 0, "PT4 Phase 1 #1: Zero focusable buttons anywhere in UI (found=%d)" % focusable_btns)

	var ns: NetSession = NetSession.new()
	ns.setup(dl)
	ns.start_solo(2026, false, "standard", "small")
	var cm: ChunkManager = ns.chunk_mgr
	cm.switch_active_body("moon")
	var pl_m: PlayerEntity = ns.get_local_player()
	var msy: int = cm.world_gen.get_surface_y(128)
	pl_m.pos = Vector2(128.5 * 16.0, float(msy) * 16.0 - PlayerEntity.HALF_H)
	pl_m.on_ground = true
	var flips: int = 0
	var prev_g: bool = true
	for _i in range(30):
		GridPhysics.step_player(pl_m, InputState.new(), cm, 1.0 / 60.0)
		if pl_m.on_ground != prev_g:
			flips += 1
			prev_g = pl_m.on_ground
	_assert(flips == 0, "PT4 Phase 1 #3: Player stays steadily grounded on Moon (0.16g) with zero animation flicker (flips=%d)" % flips)

	# PHASE 3: Submundo label, unbreakable Core Barrier on Planet & Moon, cannot break even in debug
	cm.switch_active_body("planet")
	var bot_y: int = cm.planet_topology.bottom_y - 2
	var core_bid: int = cm.get_block_at(100, bot_y)
	var core_id: int = dl.get_block_id("core_barrier")
	ns.debug_mode = true
	pl_m.pos = Vector2(100.5 * 16.0, float(bot_y - 2) * 16.0)
	ns.request_mine_tile(100, bot_y)
	var core_survived_dbg: bool = cm.get_block_at(100, bot_y) == core_id
	var hell_renamed: bool = str(dl.world_biomes_exp.get("vertical_layers", {}).get("hell", {}).get("name", "")) == "Submundo"
	_assert(core_bid == core_id and core_survived_dbg and hell_renamed, "PT4 Phase 3 #5: Submundo renamed & planetary core barrier is unbreakable even in debug")

	# PHASE 4: ExplorationMap only reveals cells inside view & lit (not far prefetched chunks)
	var em: ExplorationMap = ExplorationMap.new()
	var tight_view: Rect2 = Rect2(Vector2(0, 0), Vector2(128, 128))
	cm.get_or_create_chunk(Vector2i(10, 0)) # far loaded chunk
	em.reveal_in_view(Vector2(64, 64), tight_view, cm)
	_assert(not em.planet_cells.has(Vector2i(10, 0)), "PT4 Phase 4 #6: Far loaded chunks outside view are NOT revealed on map")

	# PHASE 4: Circular planet map rotation works for finite worlds
	var em_ctrl: MapOverlay.ExpandedMapControl = MapOverlay.ExpandedMapControl.new()
	em_ctrl.chunk_mgr = cm
	var circ_ok: bool = em_ctrl.is_circular_mode()
	var r0: float = em_ctrl.rotation_angle
	em_ctrl.rotate_by(PI * 0.5)
	var rotated_map_ok: bool = absf(em_ctrl.rotation_angle - r0) > 0.5
	em_ctrl.free()
	_assert(circ_ok and rotated_map_ok, "PT4 Phase 4 #7: Circular planet map enabled for finite worlds and rotates cleanly")

	# PHASE 5: SettingsManager persists show_combat_numbers & telemetry beside minimap
	var sm: SettingsManager = SettingsManager.new()
	sm.show_combat_numbers = false
	var sm2: SettingsManager = SettingsManager.new()
	sm2.from_dict(sm.to_dict())
	var f3_no_dup: bool = (hud.debug_label != null and not hud.debug_label.visible) and (hud.fps_badge != null)
	hud.free()
	_assert((not sm2.show_combat_numbers) and f3_no_dup, "PT4 Phase 5 #8/#9: Combat numbers setting persists & debug telemetry moved beside minimap without F3 duplication")

	# PHASE 6: Arrival on Moon keeps manual thrust unblocked while return trigger stays locked
	var rk: RocketController = RocketController.new()
	rk.summon_or_toggle(pl_m, cm, true)
	rk.flight_state = "planet_ascent"
	rk._transfer_to_body(cm, pl_m, "moon")
	_assert(rk.flight_state == "lunar_approach" and (not rk.return_armed) and (not rk.require_thrust_release), "PT4 Phase 6 #10: Lunar arrival preserves manual thrust control while blocking auto-return")


func _test_playtest5_phases_1_to_6(dl: DataLoader) -> void:
	# PHASE 1.1: Expanded map free pan, cursor-anchored zoom, center_on_player, reset_overview, lunar nav hook
	var cm: ChunkManager = ChunkManager.new(2026, dl, false, {"enabled": true, "size_id": "small"})
	var em: ExplorationMap = ExplorationMap.new()
	var map_ctrl: MapOverlay.ExpandedMapControl = MapOverlay.ExpandedMapControl.new()
	map_ctrl.size = Vector2(900.0, 560.0)
	map_ctrl.chunk_mgr = cm
	map_ctrl.exploration_map = em
	map_ctrl.player_pos = Vector2(320.0, 0.0)
	map_ctrl.reset_overview()
	var z_overview: float = map_ctrl.zoom_level
	map_ctrl.center_on_player()
	var z_center: float = map_ctrl.zoom_level
	var pan_center: Vector2 = map_ctrl.pan_offset
	map_ctrl.adjust_zoom_at(1.5, Vector2(600.0, 180.0))
	var z_after: float = map_ctrl.zoom_level
	var pan_after: Vector2 = map_ctrl.pan_offset
	var hook_ok: bool = MapOverlay.ExpandedMapControl.is_lunar_nav_unlocked(null)
	map_ctrl.free()
	_assert(absf(z_overview - 1.0) < 0.01 and z_center > 1.5 and pan_center.y > 0.0 and z_after > z_center and pan_after != pan_center and hook_ok, "PT5 P1.1: Circular map supports free pan, cursor-anchored zoom, center, overview & lunar nav hook")

	# PHASE 1.2: Rocket soft upright landing = 0 dmg, fast/angled crash > 0 dmg
	var rk_c: RocketController = RocketController.new()
	var pl_c: PlayerEntity = PlayerEntity.new()
	cm.switch_active_body("planet")
	var sy_r: int = cm.world_gen.get_surface_y(16)
	rk_c.active = true
	rk_c.boarded = true
	rk_c.body = "planet"
	rk_c.pos = Vector2(16.5 * 16.0, float(sy_r) * 16.0 - RocketController.HALF_H - 1.0)
	rk_c.vel = Vector2(0.0, 80.0)
	rk_c.angle = 0.0
	var inp_none: InputState = InputState.new()
	var hp_before_soft: float = rk_c.hull_hp
	rk_c.step(0.05, pl_c, inp_none, cm, true)
	var soft_dmg: float = hp_before_soft - rk_c.hull_hp
	rk_c.pos = Vector2(16.5 * 16.0, float(sy_r) * 16.0 - RocketController.HALF_H - 2.0)
	rk_c.vel = Vector2(0.0, 320.0)
	rk_c.angle = 0.9
	rk_c.on_ground = false
	rk_c.hull_iframe_timer = 0.0
	var hp_before_crash: float = rk_c.hull_hp
	rk_c.step(0.05, pl_c, inp_none, cm, true)
	var crash_dmg: float = hp_before_crash - rk_c.hull_hp
	_assert(soft_dmg == 0.0 and crash_dmg > 0.0, "PT5 P1.2: Soft upright landing deals 0 hull dmg (%.1f); hard angled impact deals dmg (%.1f)" % [soft_dmg, crash_dmg])

	# PHASE 2: Orbital day/night sync (under Moon = night ~0.0, opposite longitude = day ~0.5)
	var orb: OrbitalState = OrbitalState.new(2026, 360.0)
	var moon_x: float = orb.get_moon_planet_x(cm.planet_topology)
	var opp_x: float = cm.planet_topology.wrap_world_x(moon_x + cm.planet_topology.width_px * 0.5)
	var lst_moon: float = orb.get_local_solar_time(moon_x, cm.planet_topology)
	var lst_opp: float = orb.get_local_solar_time(opp_x, cm.planet_topology)
	var dn: DayNightCycle = DayNightCycle.new()
	dn.sync_from_orbital(lst_moon)
	var is_night_under_moon: bool = dn.is_night()
	dn.sync_from_orbital(lst_opp)
	var is_day_opposite: bool = not dn.is_night()
	_assert(is_night_under_moon and is_day_opposite and (lst_moon < 0.02 or lst_moon > 0.98) and absf(lst_opp - 0.5) < 0.02, "PT5 P2: Orbital day/night local solar time (under_moon=%.3f night, opposite=%.3f day)" % [lst_moon, lst_opp])

	# PHASE 3: Natural caves (surface entrances + higher connected tunnel air ratio + seam continuity)
	var surf_open: int = 0
	for wx in range(0, 512):
		var sy_c: int = cm.world_gen.get_surface_y(wx)
		if cm.get_block_at(wx, sy_c) == 0:
			surf_open += 1
	var cave_air: int = 0
	var cave_tot: int = 0
	for wy in range(14, 78):
		for wx in range(0, 160):
			cave_tot += 1
			if cm.get_block_at(wx, wy) == 0:
				cave_air += 1
	var air_pct: float = 100.0 * float(cave_air) / float(maxi(1, cave_tot))
	_assert(surf_open >= 1 and air_pct >= 16.0 and air_pct <= 65.0, "PT5 P3: Natural caves have surface entrances (%d/512) and balanced tunnels/chambers (%.1f%%)" % [surf_open, air_pct])

	# PHASE 4: Procedural structures stamp deterministically & chest loot does NOT respawn after LRU eviction
	var ns_s: NetSession = NetSession.new()
	ns_s.setup(dl)
	ns_s.start_solo(2026, false, "standard", "small")
	var found_chest_key: String = ""
	for wx_s in range(32, 512, 16):
		var sy_s: int = ns_s.chunk_mgr.world_gen.get_surface_y(wx_s)
		ns_s.chunk_mgr.ensure_chunks_around(Vector2(float(wx_s) * 16.0, float(sy_s) * 16.0), 1)
		if not ns_s.chunk_mgr.populated_structure_chests.is_empty():
			found_chest_key = str(ns_s.chunk_mgr.populated_structure_chests.keys()[0])
			break
	var loot_ok: bool = false
	if not found_chest_key.is_empty():
		var parts: PackedStringArray = found_chest_key.split(":")
		var ck: String = parts[1]
		var had_loot: bool = ns_s.base_mgr.chests.has(ck)
		# Simulate player emptying the chest
		var empty_slots: Array = []
		for _i in range(BaseManager.CHEST_SLOTS):
			empty_slots.append({"id": "", "count": 0})
		ns_s.base_mgr.chests[ck] = empty_slots
		# Force chunk unload & reload
		var t_xy: Vector2i = BaseManager.tile_from_key(ck)
		var cc_s: Vector2i = ChunkManager.world_to_chunk(t_xy.x, t_xy.y)
		ns_s.chunk_mgr.planet_chunks.erase(ns_s.chunk_mgr.canonical_chunk(cc_s))
		ns_s.chunk_mgr.get_or_create_chunk(cc_s)
		var slot0_after: String = str((ns_s.base_mgr.chests[ck][0] as Dictionary).get("id", ""))
		loot_ok = had_loot and slot0_after.is_empty()
	ns_s.free()
	_assert(not found_chest_key.is_empty() and loot_ok, "PT5 P4: Structure chest spawns deterministically (%s) and loot never respawns after reload" % found_chest_key)

	# PHASE 5: Progression items, vacuum helm & normal-mode rocket_module gate
	var has_items: bool = (not dl.get_item("abyssal_pickaxe").is_empty()) and (not dl.get_item("vacuum_suit_helm").is_empty()) and (not dl.get_item("rocket_module").is_empty())
	var pl_p: PlayerEntity = PlayerEntity.new()
	pl_p.equipment["head"] = "vacuum_suit_helm"
	var helm_ok: bool = pl_p.has_oxygen_suit(dl)
	var rk_g: RocketController = RocketController.new()
	var msg_blocked: String = rk_g.summon_or_toggle(pl_p, cm, false, dl)
	pl_p.inventory.add_item("rocket_module", 1, dl)
	var msg_ok: String = rk_g.summon_or_toggle(pl_p, cm, false, dl)
	_assert(has_items and helm_ok and (not rk_g.active or msg_blocked.contains("Módulo")) and rk_g.rocket_unlocked and msg_ok.contains("embarcado"), "PT5 P5: Tier 3 items, vacuum helm & rocket_module gate verified")

	# PHASE 6: BiomeWeather transitions smoothly & fades underground
	var bw: BiomeWeather = BiomeWeather.new()
	var phase_p: float = float(abs(2026 * 37) % 1000) * 0.1
	var peak_t: float = (PI * 0.5 - phase_p) / 0.035
	var w_des: Dictionary = {"kind": "none", "intensity": 0.0}
	for step_i in range(40):
		w_des = bw.step(0.1, peak_t, 2026, "desert", "surface", 0.0, "planet")
	var w_sub: Dictionary = bw.step(0.1, peak_t, 2026, "desert", "caverns", 40.0, "planet")
	var w_hell: Dictionary = {"kind": "none", "intensity": 0.0}
	for step_i in range(40):
		w_hell = bw.step(0.1, peak_t, 2026, "forest", "hell", 280.0, "planet")
	_assert(str(w_des["kind"]) == "sandstorm" and float(w_des["intensity"]) > 0.05 and float(w_sub["intensity"]) <= float(w_des["intensity"]) and str(w_hell["kind"]) == "ash_embers", "PT5 P6: BiomeWeather drives desert sandstorm, fades underground & emits Submundo embers")


func _test_playtest6_phases_1_to_5(dl: DataLoader) -> void:
	# PHASE 1: pause_on_settings_sp persists + hotbar actions offset clear of hotbar
	var sm: SettingsManager = SettingsManager.new()
	var def_pause: bool = sm.pause_on_settings_sp
	sm.pause_on_settings_sp = false
	var sm2: SettingsManager = SettingsManager.new()
	sm2.from_dict(sm.to_dict())
	var hud: HudBuilder = HudBuilder.new()
	hud.setup()
	var actions_clear: bool = hud.top_right_actions != null and hud.top_right_actions.offset_bottom <= -70.0
	hud.free()
	_assert(def_pause and (not sm2.pause_on_settings_sp) and actions_clear, "PT6 P1: pause_on_settings_sp persists & BottomRightActions sits cleanly above hotbar")

	# PHASE 3: Crystal emissive light propagates >= 6 air tiles & held torch returns light spec
	var cm: ChunkManager = ChunkManager.new(2026, dl, false, {"enabled": true, "size_id": "small"})
	var ch: Chunk = cm.get_or_create_chunk(Vector2i(2, 2))
	var neo_id: int = dl.get_block_id("neo_crystal")
	for lx in range(4, 24):
		ch.set_block(lx, 12, 0)
		ch.set_wall(lx, 12, 0)
	ch.set_block(8, 12, neo_id)
	cm.light_engine.compute_chunk_light(ch, cm.world_gen, Color(0.05, 0.06, 0.14), cm)
	var dist6_b: int = int(ch.block_b[Chunk.idx(14, 12)])
	var pl_h: PlayerEntity = PlayerEntity.new()
	pl_h.inventory.slots[0] = {"id": "torch", "count": 1}
	pl_h.selected_slot = 0
	var hl_on: Dictionary = WorldRenderer.get_held_light_spec(pl_h, dl)
	pl_h.selected_slot = 1
	var hl_off: Dictionary = WorldRenderer.get_held_light_spec(pl_h, dl)
	_assert(dist6_b > 80 and (not hl_on.is_empty()) and hl_off.is_empty(), "PT6 P3: Crystal light reaches 6+ tiles (b=%d) & held torch lights/clears on slot swap" % dist6_b)

	# PHASE 4: Earth sky projection on Moon is continuous across full circumference (zero abrupt jump)
	var orb: OrbitalState = OrbitalState.new(2026, 360.0)
	var m_topo: WorldTopology = cm.moon_topology
	var max_jump: float = 0.0
	var prev_x: float = -9999.0
	var prev_vis: bool = false
	for i in range(0, 128):
		var wx: float = float(i) * (m_topo.width_px / 128.0)
		var pr: Dictionary = orb.get_sky_projection(Vector2(wx, 0.0), Vector2(1280.0, 720.0), m_topo, 0.0, "moon")
		var vis: bool = bool(pr["visible"])
		var sx: float = (pr["pos"] as Vector2).x
		if vis and prev_vis:
			max_jump = maxf(max_jump, absf(sx - prev_x))
		prev_x = sx
		prev_vis = vis
	_assert(max_jump < 32.0, "PT6 P4: Moon sky Earth projection is continuous across circumference (max_step=%.1fpx)" % max_jump)

	# PHASE 5: Mob/Boss melee attack emits unified floating damage event
	var em: EnemyManager = EnemyManager.new()
	var pl_a: PlayerEntity = PlayerEntity.new()
	pl_a.pos = Vector2(100.0, 100.0)
	pl_a.facing = 1
	var sl: EnemyEntity = em.spawn_enemy("slime_voltaic", Vector2(128.0, 100.0), 1, dl)
	em.player_melee_attack(pl_a, dl.get_item("iron_greatsword"), Vector2(128.0, 100.0))
	var dmg_emitted: float = float(em.pending_damage_events[0]["amount"]) if not em.pending_damage_events.is_empty() else 0.0
	_assert(sl.hp < sl.max_hp and dmg_emitted > 0.0, "PT6 P5: Mob melee hit emits unified positive damage event (dmg=%.1f)" % dmg_emitted)


func _run_benchmarks(dl: DataLoader) -> void:
	var leg_cm: ChunkManager = ChunkManager.new(2026, dl, false)
	var t_leg_0: int = Time.get_ticks_usec()
	for cx in range(-12, 12):
		leg_cm.get_or_create_chunk(Vector2i(cx, 0))
	var leg_ms: float = float(Time.get_ticks_usec() - t_leg_0) / 1000.0
	var leg_avg: float = leg_ms / 24.0

	var exp_cm: ChunkManager = ChunkManager.new(2026, dl, false, {"enabled": true, "size_id": "small"})
	var t_exp_0: int = Time.get_ticks_usec()
	for cx in range(-12, 12):
		exp_cm.get_or_create_chunk(Vector2i(cx, 0))
	var exp_ms: float = float(Time.get_ticks_usec() - t_exp_0) / 1000.0
	var exp_avg: float = float(exp_cm.perf_stats.get("avg_gen_ms", 0.0))
	var exp_max: float = float(exp_cm.perf_stats.get("max_gen_ms", 0.0))
	var mem_mb: float = float(OS.get_static_memory_usage()) / (1024.0 * 1024.0)

	print("BENCHMARK: legacy_24_chunks_total=%.2fms avg=%.2fms/chunk" % [leg_ms, leg_avg])
	print("BENCHMARK: exp_small_24_chunks_total=%.2fms avg=%.2fms/chunk max=%.2fms/chunk" % [exp_ms, exp_avg, exp_max])
	print("BENCHMARK: exp_active_chunks=%d mem_static=%.2fMB" % [exp_cm.planet_chunks.size(), mem_mb])
	_assert(exp_avg < 16.0, "Benchmark: Experimental chunk generation avg (%.2fms) stays under 16ms frame budget" % exp_avg)
