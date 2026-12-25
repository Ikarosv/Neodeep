extends SceneTree

## Headless test suite for Neodeep Marco 2A.
## Run: Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/run_tests.gd

var _failures: Array[String] = []


func _init() -> void:
	print("=== NEODEEP HEADLESS TEST SUITE ===")
	_test_data_loader()
	_test_art_loader()
	_test_world_generator_determinism()
	_test_grid_physics_autostep_and_dodge()
	_test_light_engine()
	_test_chunk_manager_deltas()
	_test_inventory_stacking_and_swapping()
	_test_drops_physics_and_magnetic_pickup()
	_test_crafting_stations_and_progression()
	_test_mine_tool_power_and_drop_spawn()
	_test_day_night_cycle_and_lighting()
	_test_combat_scaling_stagger_and_parry()
	_test_common_enemies_and_projectiles()
	_test_boss_ironroot_warden_phases_and_core()
	_test_save_and_load_roundtrip()
	_test_debug_spawn_actions()
	_test_equipment_armor_defense_and_held_item()
	_test_valid_housing_and_npcs()
	_test_chest_quick_stack_and_floating_drone()
	_test_save_load_preserves_base_and_armor()
	_test_subterranean_biomes()
	_test_bosses_02_and_03()
	_test_class_allies_and_zones()
	_test_bard_and_rogue_mechanics()
	_test_placement_wall_hammer_and_tree_cascade()
	_test_weapon_cooldown_and_requirements()
	_test_spawner_offscreen_ground_and_nocturnal_flee()
	_test_physics_polish_coyote_buffer_platform_ladder()
	_test_boss_04_sovereign_and_respec_tear()
	_test_fall_damage_and_hud_numbers()
	_test_flat_world_and_jump_placement()
	_test_mod_loader_and_settings()
	_test_vfx_and_sfx_engine()
	_test_lobby_room_code_roundtrip()
	_test_cosmetic_store_non_p2w()
	_test_persistent_minions_and_boss_despawn()
	_test_accessories_and_attributes_window()
	_test_info_items_gate_clock_and_location()
	_test_ui_polish_theme_slots_and_craft_filter()
	_test_boss_rage_on_dodge_parry_and_reset_on_hit()
	_test_world_type_scales_all_enemy_damage_and_persists()
	_test_boss_ranged_parry_homing_orb_and_spikes()
	_test_item_registry_templates_and_use_animations()
	_test_inventory_drag_drop_trash_and_right_click_split()
	_test_block_break_stages_and_crack_atlas()
	_test_lote01_autotile_cracks_trees_parry()
	_test_lote02_parallax_stations_slime_and_perf()
	_test_terraria_viewport_culling_and_mp_spawn()
	_test_persistent_mining_entity_lighting_and_buff_hud()
	_test_lote03_underground_autotile_wraith_and_hitbox()
	_test_lote04_and_lote05_icons_walls_buffs_solid_grass()

	if _failures.is_empty():
		print("ALL 51 TESTS PASSED")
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


func _test_data_loader() -> void:
	var dl: DataLoader = DataLoader.new()
	var ok: bool = dl.load_all()
	var ref_ok: bool = true
	for bid in dl.blocks_by_id.keys():
		var bdef: Dictionary = dl.blocks_by_id[bid]
		var di: Variant = bdef.get("drop_item", null)
		if di != null and not dl.items_by_id.has(str(di)):
			ref_ok = false
	for r_val in dl.recipes:
		var r: Dictionary = r_val
		if not dl.items_by_id.has(str(r.get("output", ""))):
			ref_ok = false
		for ing_val in r.get("ingredients", []):
			var ing: Dictionary = ing_val
			if not dl.items_by_id.has(str(ing.get("item", ""))):
				ref_ok = false

	var desc_ok: bool = true
	for it_val in dl.items_by_id.values():
		var it_d: Dictionary = it_val
		if str(it_d.get("description", "")).strip_edges().is_empty():
			desc_ok = false
	_assert(
		ok and ref_ok and desc_ok and dl.blocks_by_id.size() >= 20 and dl.items_by_id.size() >= 25 and dl.recipes.size() >= 15 and dl.classes.size() == 9 and dl.bosses.size() == 4,
		"DataLoader loads 6 JSON files (valid refs + 100%% item descriptions)"
	)


func _test_art_loader() -> void:
	var ts: Texture2D = ArtLoader.load_texture("res://assets/tileset.png")
	var pl: Texture2D = ArtLoader.load_texture("res://assets/player.png")
	var it: Texture2D = ArtLoader.load_texture("res://assets/items.png")
	var eq: Texture2D = ArtLoader.load_texture("res://assets/equipped_items.png")
	var vj: Texture2D = ArtLoader.load_texture("res://assets/characters/viajante/viajante_spritesheet.png")
	var vj_path: String = ProjectSettings.globalize_path("res://assets/characters/viajante/viajante_spritesheet.json")
	var vj_file: FileAccess = FileAccess.open(vj_path, FileAccess.READ)
	var vj_meta_ok: bool = false
	if vj_file != null:
		var parsed: Variant = JSON.parse_string(vj_file.get_as_text())
		vj_file.close()
		if typeof(parsed) == TYPE_DICTIONARY and str(parsed.get("character", "")) == "viajante":
			var anims: Dictionary = parsed.get("animations", {})
			var base_w: int = int(parsed.get("baseSize", {}).get("w", 0))
			var base_h: int = int(parsed.get("baseSize", {}).get("h", 0))
			vj_meta_ok = is_equal_approx(float(parsed.get("scale", 0.0)), 1.0) and base_w == 80 and base_h == 64 and anims.has("idle") and anims.has("move") and anims.has("jump") and anims.has("dodge") and anims.has("attack")
	var ir: Texture2D = ArtLoader.load_texture("res://assets/bosses/ironroot_warden/ironroot_warden_spritesheet.png")
	var ir_path: String = ProjectSettings.globalize_path("res://assets/bosses/ironroot_warden/ironroot_warden_spritesheet.json")
	var ir_file: FileAccess = FileAccess.open(ir_path, FileAccess.READ)
	var ir_meta_ok: bool = false
	if ir_file != null:
		var parsed_ir: Variant = JSON.parse_string(ir_file.get_as_text())
		ir_file.close()
		if typeof(parsed_ir) == TYPE_DICTIONARY and str(parsed_ir.get("boss", "")) == "boss_ironroot_warden":
			var ir_anims: Dictionary = parsed_ir.get("animations", {})
			var ir_w: int = int(parsed_ir.get("baseSize", {}).get("w", 0))
			var ir_h: int = int(parsed_ir.get("baseSize", {}).get("h", 0))
			ir_meta_ok = (
				is_equal_approx(float(parsed_ir.get("scale", 0.0)), 1.0)
				and ir_w == 256 and ir_h == 224
				and ir_anims.has("idle") and int(ir_anims["idle"].get("frameCount", 0)) == 4
				and ir_anims.has("walk") and int(ir_anims["walk"].get("frameCount", 0)) == 6
				and ir_anims.has("sweep_windup") and ir_anims.has("sweep_hit")
				and ir_anims.has("slam_hold") and ir_anims.has("slam_impact")
				and ir_anims.has("charge_windup") and ir_anims.has("charge_dash")
				and ir_anims.has("stagger") and int(ir_anims["stagger"].get("frameCount", 0)) == 4 and ir_anims.has("phase2_roar")
			)
	var ir_sk: Texture2D = ArtLoader.load_texture("res://assets/bosses/ironroot_warden/ironroot_skills_spritesheet.png")
	var ir_sk_path: String = ProjectSettings.globalize_path("res://assets/bosses/ironroot_warden/ironroot_skills_spritesheet.json")
	var ir_sk_file: FileAccess = FileAccess.open(ir_sk_path, FileAccess.READ)
	var ir_sk_ok: bool = false
	if ir_sk_file != null:
		var parsed_sk: Variant = JSON.parse_string(ir_sk_file.get_as_text())
		ir_sk_file.close()
		if typeof(parsed_sk) == TYPE_DICTIONARY:
			var sk_map: Dictionary = parsed_sk.get("skills", {})
			ir_sk_ok = sk_map.has("root_spike_telegraph") and sk_map.has("root_spike_active") and sk_map.has("shockwave") and sk_map.has("spore_orb")
	var sw: Texture2D = ArtLoader.load_texture("res://assets/characters/viajante/viajante_sword_spritesheet.png")
	var sw_path: String = ProjectSettings.globalize_path("res://assets/characters/viajante/viajante_sword_spritesheet.json")
	var sw_file: FileAccess = FileAccess.open(sw_path, FileAccess.READ)
	var sw_meta_ok: bool = false
	if sw_file != null:
		var parsed_sw: Variant = JSON.parse_string(sw_file.get_as_text())
		sw_file.close()
		if typeof(parsed_sw) == TYPE_DICTIONARY and str(parsed_sw.get("weapon_style", "")) == "sword":
			var sw_anims: Dictionary = parsed_sw.get("animations", {})
			sw_meta_ok = (
				int(sw_anims.get("idle", {}).get("frameCount", 0)) == 4
				and int(sw_anims.get("move", {}).get("frameCount", 0)) == 6
				and int(sw_anims.get("jump", {}).get("frameCount", 0)) == 3
				and int(sw_anims.get("attack", {}).get("frameCount", 0)) == 8
			)
	_assert(
		ts != null and ts.get_width() == 128 and ts.get_height() == 64 and pl != null and pl.get_width() == 64 and pl.get_height() == 24 and it != null and it.get_width() == 128 and it.get_height() == 96 and eq != null and eq.get_width() == 256 and eq.get_height() == 160 and vj != null and vj.get_width() == 480 and vj.get_height() == 256 and vj_meta_ok and ir != null and ir.get_width() == 1536 and ir.get_height() == 1792 and ir_meta_ok and ir_sk != null and ir_sk.get_width() == 576 and ir_sk.get_height() == 288 and ir_sk_ok and sw != null and sw.get_width() == 640 and sw.get_height() == 256 and sw_meta_ok,
		"ArtLoader loads tileset, player, items, equipped_items, Viajante (base + sword 640x256), and Boss 01 (1536x1792 + animated skills 576x288)"
	)


func _test_world_generator_determinism() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var gen_a: WorldGenerator = WorldGenerator.new(2026, dl)
	var gen_b: WorldGenerator = WorldGenerator.new(2026, dl)
	var c1: Chunk = gen_a.generate_chunk(Vector2i(0, 0))
	var c2: Chunk = gen_b.generate_chunk(Vector2i(0, 0))
	var deep: Chunk = gen_a.generate_chunk(Vector2i(0, 2))
	var neo_id: int = dl.get_block_id("neo_crystal")
	var has_neo: bool = false
	for b in deep.blocks:
		if b == neo_id:
			has_neo = true
			break
	_assert(c1.blocks == c2.blocks and has_neo, "WorldGenerator deterministic by seed & spawns Neo-Crystals in depth")


func _test_grid_physics_autostep_and_dodge() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var cm: ChunkManager = ChunkManager.new(99, dl)
	var stone_id: int = dl.get_block_id("stone")
	for x in range(-5, 11):
		for y in range(3, 12):
			cm.set_block_at(x, y, 0, false)
		cm.set_block_at(x, 10, stone_id, false)
	for x in range(3, 11):
		cm.set_block_at(x, 9, stone_id, false)

	var p: PlayerEntity = PlayerEntity.new()
	p.pos = Vector2(16.0, 100.0)
	var inp: InputState = InputState.new()
	for _i in range(40):
		GridPhysics.step_player(p, inp, cm, 1.0 / 60.0)
	var landed: bool = p.on_ground and absf(p.pos.y - (10.0 * 16.0 - PlayerEntity.HALF_H)) < 0.2

	inp.move_x = 1.0
	for _i in range(35):
		GridPhysics.step_player(p, inp, cm, 1.0 / 60.0)
	var stepped_up: bool = p.pos.x > 48.0 and p.pos.y < 125.0

	var stam_before: float = p.stamina
	inp.dodge_pressed = true
	GridPhysics.step_player(p, inp, cm, 1.0 / 60.0)
	var dodged: bool = p.is_invulnerable() and p.stamina < stam_before

	# 3-tile tunnel clearance: blocked in 2-tile (32px) tunnel, passes in 3-tile (48px) tunnel
	var tunnel_2_blocked: bool = GridPhysics._collides_aabb(Vector2(16.0, 160.0 - PlayerEntity.HALF_H), cm) == false
	cm.set_block_at(1, 7, stone_id, false) # ceiling at y=7 leaves y=8,9 open (32px)
	var hits_2_tile: bool = GridPhysics._collides_aabb(Vector2(24.0, 160.0 - PlayerEntity.HALF_H), cm)
	cm.set_block_at(1, 7, 0, false)
	cm.set_block_at(1, 6, stone_id, false) # ceiling at y=6 leaves y=7,8,9 open (48px)
	var clears_3_tile: bool = not GridPhysics._collides_aabb(Vector2(24.0, 160.0 - PlayerEntity.HALF_H), cm)

	_assert(landed and stepped_up and dodged and tunnel_2_blocked and hits_2_tile and clears_3_tile, "GridPhysics 3-block scale (22x46), auto-step, 3-tile clearance, and Dodge Roll")


func _test_light_engine() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var cm: ChunkManager = ChunkManager.new(42, dl)
	var stone_id: int = dl.get_block_id("stone")
	var neo_id: int = dl.get_block_id("neo_crystal")
	var furnace_id: int = dl.get_block_id("furnace")
	var neo_table_id: int = dl.get_block_id("neo_table")
	var deep_cc: Vector2i = Vector2i(0, 5)
	var ch: Chunk = cm.get_or_create_chunk(deep_cc)
	for i in range(Chunk.TILE_COUNT):
		ch.blocks[i] = stone_id
		ch.walls[i] = dl.get_block_id("stone_wall")
	ch.set_block(10, 10, neo_id)
	ch.set_block(11, 10, 0)
	ch.set_block(20, 10, furnace_id)
	ch.set_block(21, 10, 0)
	ch.set_block(25, 10, neo_table_id)
	ch.set_block(26, 10, 0)
	cm.light_engine.compute_chunk_light(ch, cm.world_gen)
	var adj_neo: Color = ch.get_light_color(11, 10)
	var adj_furnace: Color = ch.get_light_color(21, 10)
	var adj_table: Color = ch.get_light_color(26, 10)
	_assert(
		adj_neo.b > 0.7 and adj_neo.b > adj_neo.r and adj_furnace.r > adj_furnace.b and adj_table.b > adj_table.r,
		"LightEngine propagates cyan Neo-Crystal/Neo-Table and amber Furnace light"
	)


func _test_chunk_manager_deltas() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var cm: ChunkManager = ChunkManager.new(123, dl)
	var torch_id: int = dl.get_block_id("torch")
	cm.set_block_at(4, -5, torch_id, true)
	var deltas: Dictionary = cm.serialize_deltas()
	var cm2: ChunkManager = ChunkManager.new(123, dl)
	cm2.apply_deltas(deltas)
	_assert(cm2.get_block_at(4, -5) == torch_id, "ChunkManager serializes and applies block deltas")


func _test_inventory_stacking_and_swapping() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var inv: Inventory = Inventory.new()
	var rem1: int = inv.add_item("dirt", 150, dl) # 99 + 51 across 2 slots
	var rem2: int = inv.add_item("wood_pickaxe", 1, dl) # max_stack 1
	var count_ok: bool = rem1 == 0 and rem2 == 0 and inv.count_item("dirt") == 150 and inv.get_slot(0)["count"] == 99 and inv.get_slot(1)["count"] == 51

	# Swap/merge partial stack from slot 1 into slot 5 then back
	inv.set_slot(5, "dirt", 20)
	inv.swap_slots(1, 5, dl) # merges 51 into 20 -> slot 5 has 71, slot 1 empty
	var merged_ok: bool = int(inv.get_slot(5)["count"]) == 71 and str(inv.get_slot(1)["id"]).is_empty()

	# Remove & roundtrip serialize
	var rem_ok: bool = inv.remove_item("dirt", 100) and inv.count_item("dirt") == 70
	var consumed_ok: bool = inv.consume_from_slot(0, 10) and inv.count_item("dirt") == 60
	var arr: Array = inv.to_array()
	var inv2: Inventory = Inventory.new()
	inv2.from_array(arr)
	var roundtrip_ok: bool = inv2.count_item("dirt") == 60 and inv2.count_item("wood_pickaxe") == 1

	_assert(count_ok and merged_ok and rem_ok and consumed_ok and roundtrip_ok, "Inventory stacks, swaps/merges, removes, consumes, and serializes cleanly")


func _test_drops_physics_and_magnetic_pickup() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var cm: ChunkManager = ChunkManager.new(77, dl)
	var stone_id: int = dl.get_block_id("stone")
	for x in range(-4, 6):
		for y in range(6, 11):
			cm.set_block_at(x, y, 0, false)
		cm.set_block_at(x, 10, stone_id, false)

	var dm: DropManager = DropManager.new()
	var p: PlayerEntity = PlayerEntity.new()
	p.pos = Vector2(96.0, 160.0 - PlayerEntity.HALF_H) # standing at x=96
	var players: Dictionary = {1: p}

	# Spawn drop far from magnet (x=0, y=120) -> should fall and rest on y=160 floor
	var d: ItemDrop = dm.spawn_drop("copper_ore", 3, Vector2(8.0, 120.0), Vector2.ZERO, 0.0)
	for _i in range(45):
		dm.step(1.0 / 60.0, cm, players, dl, true)
	var rested: bool = d.on_ground and absf(d.pos.y - (160.0 - ItemDrop.HALF_SIZE)) < 0.5 and dm.drops.has(d.id)

	# Move player within MAGNET_RADIUS -> drop pulls in and gets collected
	p.pos = Vector2(36.0, 160.0 - PlayerEntity.HALF_H)
	for _i in range(45):
		dm.step(1.0 / 60.0, cm, players, dl, true)
	var picked_ok: bool = (not dm.drops.has(d.id)) and p.inventory.count_item("copper_ore") == 3

	_assert(rested and picked_ok, "DropManager collides with floor and magnetically picks up items (rested=%s picked=%s)" % [rested, picked_ok])


func _test_crafting_stations_and_progression() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var cm: ChunkManager = ChunkManager.new(88, dl)
	for x in range(-3, 4):
		for y in range(6, 11):
			cm.set_block_at(x, y, 0, false)
		cm.set_block_at(x, 10, dl.get_block_id("stone"), false)

	var p: PlayerEntity = PlayerEntity.new()
	p.pos = Vector2(8.0, 149.0)
	p.inventory.add_item("wood_planks", 20, dl)
	p.inventory.add_item("stone", 16, dl)
	p.inventory.add_item("copper_ore", 18, dl)
	p.inventory.add_item("iron_ore", 39, dl)

	# Without workbench placed, craft_furnace must fail
	var blocked_no_station: bool = not CraftingSystem.craft_recipe("craft_furnace", p, cm, dl)

	# Hand craft workbench + torches, place workbench nearby
	var hand_ok: bool = CraftingSystem.craft_recipe("craft_workbench", p, cm, dl) and CraftingSystem.craft_recipe("craft_torch", p, cm, dl)
	cm.set_block_at(1, 9, dl.get_block_id("workbench"), false)

	# Craft furnace at workbench and place it nearby
	var furn_ok: bool = CraftingSystem.craft_recipe("craft_furnace", p, cm, dl)
	cm.set_block_at(2, 9, dl.get_block_id("furnace"), false)

	# Smelt copper & iron bars, craft copper pickaxe, craft & place anvil, craft iron pickaxe
	var smelt_copper_ok: bool = true
	for _i in range(6):
		smelt_copper_ok = smelt_copper_ok and CraftingSystem.craft_recipe("smelt_copper_bar", p, cm, dl)
	var copper_pick_ok: bool = CraftingSystem.craft_recipe("craft_copper_pickaxe", p, cm, dl)

	var smelt_iron_ok: bool = true
	for _i in range(13):
		smelt_iron_ok = smelt_iron_ok and CraftingSystem.craft_recipe("smelt_iron_bar", p, cm, dl)
	var anvil_ok: bool = CraftingSystem.craft_recipe("craft_anvil", p, cm, dl)
	cm.set_block_at(-1, 9, dl.get_block_id("anvil"), false)
	var iron_pick_ok: bool = CraftingSystem.craft_recipe("craft_iron_pickaxe", p, cm, dl)

	_assert(
		blocked_no_station and hand_ok and furn_ok and smelt_copper_ok and copper_pick_ok and smelt_iron_ok and anvil_ok and iron_pick_ok,
		"CraftingSystem progresses Hand -> Workbench -> Furnace -> Anvil (Tiers 0-2)"
	)


func _test_mine_tool_power_and_drop_spawn() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var ns: NetSession = NetSession.new()
	root.add_child(ns)
	ns.setup(dl)
	ns.start_solo(555)
	var lp: PlayerEntity = ns.get_local_player()
	var ptx: int = floori(lp.pos.x / 16.0)
	var pty: int = floori(lp.pos.y / 16.0)

	# Clear area and place iron_ore (hardness 3) and copper_ore (hardness 2) over a support floor
	var iron_tx: int = ptx + 2
	var copper_tx: int = ptx + 3
	var target_ty: int = pty
	ns.chunk_mgr.set_block_at(copper_tx, target_ty + 1, dl.get_block_id("stone"), false)
	ns.chunk_mgr.set_block_at(iron_tx, target_ty, dl.get_block_id("iron_ore"), false)
	ns.chunk_mgr.set_block_at(copper_tx, target_ty, dl.get_block_id("copper_ore"), false)

	# Selected slot 0 has wood_pickaxe (power 2): iron_ore must NOT break; copper_ore (hardness 2) takes 5 hits
	lp.selected_slot = 0
	ns.request_mine_tile(iron_tx, target_ty)
	var iron_blocked: bool = ns.chunk_mgr.get_block_at(iron_tx, target_ty) == dl.get_block_id("iron_ore")

	ns.request_mine_tile(copper_tx, target_ty)
	var copper_damaged_not_broken: bool = ns.chunk_mgr.get_block_at(copper_tx, target_ty) == dl.get_block_id("copper_ore")
	for _h in range(4):
		ns.request_mine_tile(copper_tx, target_ty)
	var copper_mined: bool = ns.chunk_mgr.get_block_at(copper_tx, target_ty) == 0 and ns.drop_mgr.drops.size() == 1

	# Placing from slot 3 (wood_planks x10) must consume 1 item
	lp.selected_slot = 3
	var before_planks: int = lp.inventory.count_item("wood_planks")
	ns.request_place_tile(copper_tx, target_ty, 3)
	var placed_consumed: bool = ns.chunk_mgr.get_block_at(copper_tx, target_ty) == dl.get_block_id("wood_planks") and lp.inventory.count_item("wood_planks") == before_planks - 1

	ns.stop_session()
	ns.queue_free()
	_assert(iron_blocked and copper_damaged_not_broken and copper_mined and placed_consumed, "NetSession enforces tool_power, multi-hit mining progress, drops, and placement")


func _test_day_night_cycle_and_lighting() -> void:
	var dn: DayNightCycle = DayNightCycle.new()
	dn.time_of_day = 12.0 / 24.0
	var day_sky: Color = dn.get_sky_color()
	var day_amb: Color = dn.get_ambient_sky_light()
	var day_ok: bool = (not dn.is_night()) and day_amb.r > 0.8 and day_sky.b > 0.7

	dn.time_of_day = 23.0 / 24.0
	var night_amb: Color = dn.get_ambient_sky_light()
	var night_ok: bool = dn.is_night() and night_amb.r < 0.35

	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var cm: ChunkManager = ChunkManager.new(33, dl)
	cm.update_ambient_sky(night_amb)
	var ch: Chunk = cm.get_or_create_chunk(Vector2i(0, 0))
	var surf_y: int = cm.world_gen.get_surface_y(2)
	var sky_sample: Color = ch.get_light_color(2, clampi(surf_y - 2, 0, Chunk.SIZE - 1))
	_assert(day_ok and night_ok and sky_sample.r < 0.45, "DayNightCycle transitions Day/Night and dims surface ambient light")


func _test_combat_scaling_stagger_and_parry() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var p: PlayerEntity = PlayerEntity.new()
	var blade: Dictionary = dl.get_item("neo_blade")

	var base_hit: Dictionary = CombatSystem.calc_weapon_hit(blade, p, false, false)
	p.attributes["FOR"] = 20
	var scaled_hit: Dictionary = CombatSystem.calc_weapon_hit(blade, p, false, false)
	var stagger_hit: Dictionary = CombatSystem.calc_weapon_hit(blade, p, true, false)

	var parry_started: bool = p.trigger_parry()
	var parry_res: Dictionary = CombatSystem.resolve_damage_to_player(p, 40.0, true)
	p.iframe_timer = 0.0
	var hit_res: Dictionary = CombatSystem.resolve_damage_to_player(p, 25.0, false)

	_assert(
		float(scaled_hit["damage"]) > float(base_hit["damage"]) and absf(float(stagger_hit["damage"]) - float(scaled_hit["damage"]) * 1.8) <= 0.15 and parry_started and str(parry_res["result"]) == "parry" and str(hit_res["result"]) == "hit" and p.hp < p.max_hp,
		"CombatSystem scales 6 attributes, applies +80% Stagger crit, and resolves Parry/Damage"
	)


func _test_common_enemies_and_projectiles() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var cm: ChunkManager = ChunkManager.new(77, dl)
	var stone_id: int = dl.get_block_id("stone")
	for x in range(-4, 8):
		for y in range(4, 12):
			cm.set_block_at(x, y, 0, false)
		cm.set_block_at(x, 10, stone_id, false)

	var em: EnemyManager = EnemyManager.new()
	var dm: DropManager = DropManager.new()
	var dn: DayNightCycle = DayNightCycle.new()
	var p: PlayerEntity = PlayerEntity.new()
	p.pos = Vector2(16.0, 160.0 - PlayerEntity.HALF_H)
	var players: Dictionary = {1: p}

	var slime: EnemyEntity = em.spawn_enemy("slime_voltaic", Vector2(72.0, 160.0 - 11.0), 1, dl)
	em.spawn_player_projectile(1, "spark_bolt", Vector2(32.0, 148.0), Vector2.RIGHT, 80.0, 10.0)
	for _i in range(25):
		em.step(1.0 / 60.0, cm, players, dm, dn, dl, true)

	_assert((not em.enemies.has(slime.id)) and dm.drops.size() >= 1, "EnemyManager moves projectiles, defeats Slime Voltaico, and spawns drops")


func _test_boss_ironroot_warden_phases_and_core() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var cm: ChunkManager = ChunkManager.new(101, dl)
	var stone_id: int = dl.get_block_id("stone")
	for x in range(-6, 14):
		for y in range(2, 12):
			cm.set_block_at(x, y, 0, false)
		cm.set_block_at(x, 10, stone_id, false)

	var em: EnemyManager = EnemyManager.new()
	var dm: DropManager = DropManager.new()
	var dn: DayNightCycle = DayNightCycle.new()
	var p: PlayerEntity = PlayerEntity.new()
	p.pos = Vector2(24.0, 160.0 - PlayerEntity.HALF_H)
	var players: Dictionary = {1: p}

	var boss: EnemyEntity = em.spawn_boss_ironroot(p.pos, 1, dl)
	var spawned_ok: bool = boss != null and boss.is_boss and boss.max_hp >= 1800.0

	# Poise break -> Stagger
	var r1: Dictionary = boss.apply_hit(200.0, 125.0, Vector2.ZERO)
	var staggered_ok: bool = bool(r1["staggered"]) and boss.is_staggered()

	# Drop below 50% HP -> Phase 2
	var r2: Dictionary = boss.apply_hit(800.0, 0.0, Vector2.ZERO)
	var phase2_ok: bool = bool(r2["phase2"]) and boss.phase == 2

	# Ground alignment check: boss elevated at y=60 over floor at y=10 (160px) spawns spikes & shockwaves on ground
	boss.stagger_timer = 0.0
	boss.pos = Vector2(100.0, 60.0)
	boss.state = "spikes_cast"
	boss.state_timer = 0.01
	em.step(1.0 / 60.0, cm, players, dm, dn, dl, true)
	var spike_grounded: bool = false
	for pr_val in em.projectiles:
		var pr: Dictionary = pr_val
		if str(pr.get("kind", "")) == "root_spike" and is_equal_approx(float(pr.get("y", 0.0)), 148.0):
			spike_grounded = true
			break
	em.projectiles.clear()

	# Defeat -> Core points + drops
	boss.apply_hit(2000.0, 0.0, Vector2.ZERO)
	var evs: Array[String] = em.step(1.0 / 60.0, cm, players, dm, dn, dl, true)
	var defeated_ok: bool = em.get_active_boss() == null and p.core_points == 2 and ("boss_ironroot_warden" in p.defeated_bosses) and dm.drops.size() >= 2 and not evs.is_empty()

	_assert(spawned_ok and staggered_ok and phase2_ok and spike_grounded and defeated_ok, "Boss 01 Vigia da Raiz Ferrea transitions Stagger -> Phase 2 -> Grounded Hazards -> Core reward")


func _test_save_and_load_roundtrip() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var test_dir: String = "res://tmp_test_saves"
	var ns: NetSession = NetSession.new()
	root.add_child(ns)
	ns.setup(dl)
	ns.start_solo(777)
	var lp: PlayerEntity = ns.get_local_player()
	lp.attributes["FOR"] = 16
	lp.core_points = 3
	lp.inventory.add_item("iron_bar", 12, dl)
	ns.day_night.time_of_day = 0.75
	ns.chunk_mgr.set_block_at(3, -4, dl.get_block_id("torch"), true)

	var saved: bool = SaveManager.save_game(ns, "test_slot", test_dir)
	ns.stop_session()

	var loaded: bool = SaveManager.load_game(ns, "test_slot", test_dir)
	var lp2: PlayerEntity = ns.get_local_player()
	var ok_data: bool = loaded and ns.world_seed == 777 and is_equal_approx(ns.day_night.time_of_day, 0.75) and lp2.attributes["FOR"] == 16 and lp2.core_points == 3 and lp2.inventory.count_item("iron_bar") == 12 and ns.chunk_mgr.get_block_at(3, -4) == dl.get_block_id("torch")

	ns.stop_session()
	ns.queue_free()

	# Clean up temporary test folder
	var abs_dir: String = ProjectSettings.globalize_path(test_dir)
	var f_path: String = ProjectSettings.globalize_path(SaveManager.get_save_path("test_slot", test_dir))
	if FileAccess.file_exists(f_path):
		DirAccess.remove_absolute(f_path)
	if DirAccess.dir_exists_absolute(abs_dir):
		DirAccess.remove_absolute(abs_dir)

	_assert(saved and ok_data, "SaveManager persists and restores world seed, time, block deltas, attributes, and inventory")


func _test_debug_spawn_actions() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var ns: NetSession = NetSession.new()
	root.add_child(ns)
	ns.setup(dl)
	ns.start_solo(999)

	ns.request_debug_action("spawn_enemy", "slime_voltaic")
	ns.request_debug_action("spawn_enemy", "cavern_wraith")
	var spawned_common: bool = ns.enemy_mgr.enemies.size() == 2

	ns.request_debug_action("spawn_boss", "boss_ironroot_warden")
	var boss_ok: bool = ns.enemy_mgr.get_active_boss() != null and ns.enemy_mgr.enemies.size() == 3

	var was_night: bool = ns.day_night.is_night()
	ns.request_debug_action("toggle_time")
	var time_toggled: bool = ns.day_night.is_night() != was_night

	ns.request_debug_action("add_core_points", "5")
	ns.request_debug_action("give_combat_kit")
	var lp: PlayerEntity = ns.get_local_player()
	var kit_ok: bool = lp.core_points == 5 and lp.inventory.count_item("neo_blade") == 1 and lp.inventory.count_item("ironroot_seal") == 2

	ns.request_debug_action("clear_enemies")
	var cleared: bool = ns.enemy_mgr.enemies.is_empty() and ns.enemy_mgr.get_active_boss() == null

	ns.stop_session()
	ns.queue_free()
	_assert(spawned_common and boss_ok and time_toggled and kit_ok and cleared, "Debug F3 actions spawn enemies/boss, toggle time, grant combat kit, and clear enemies")


func _test_equipment_armor_defense_and_held_item() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var p: PlayerEntity = PlayerEntity.new()
	p.give_starter_kit(dl)
	p.inventory.set_slot(10, "iron_helm", 1)
	p.inventory.set_slot(11, "iron_chestplate", 1)
	p.inventory.set_slot(12, "neo_boots", 1)
	var neo_blocked_low_int: bool = not p.equip_from_slot(12, dl)
	p.attributes["INT"] = 11
	var eq_ok: bool = neo_blocked_low_int and p.equip_from_slot(10, dl) and p.equip_from_slot(11, dl) and p.equip_from_slot(12, dl)
	var stats_ok: bool = is_equal_approx(p.total_defense, 12.0) and p.move_speed_mult > 1.1

	# Defense mitigates incoming damage
	var dmg_res: Dictionary = CombatSystem.resolve_damage_to_player(p, 20.0, false)
	var mitigated_ok: bool = float(dmg_res["damage"]) < 15.0

	# Held item network sync & unequip
	var net_d: Dictionary = p.to_net_dict()
	var remote_p: PlayerEntity = PlayerEntity.new()
	remote_p.apply_net_dict(net_d)
	var sync_ok: bool = remote_p.get_selected_item_id() == "wood_pickaxe" and remote_p.equipment["head"] == "iron_helm"
	var un_ok: bool = p.unequip_slot("head", dl) and p.inventory.count_item("iron_helm") == 1

	_assert(eq_ok and stats_ok and mitigated_ok and sync_ok and un_ok, "PlayerEntity equips armor, applies defense/speed, and syncs held item + equipment")


func _test_valid_housing_and_npcs() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var cm: ChunkManager = ChunkManager.new(313, dl)
	var planks: int = dl.get_block_id("wood_planks")
	var wall: int = dl.get_block_id("wood_wall")
	var torch: int = dl.get_block_id("torch")
	var bench: int = dl.get_block_id("workbench")
	var chest: int = dl.get_block_id("wood_chest")

	# Build a closed 7x5 interior room at x=1..7, y=5..9 (enclosed by x=0,x=8,y=4,y=10)
	for x in range(0, 9):
		cm.set_block_at(x, 4, planks, false)
		cm.set_block_at(x, 10, planks, false)
	for y in range(4, 11):
		cm.set_block_at(0, y, planks, false)
		cm.set_block_at(8, y, planks, false)
	for x in range(1, 8):
		for y in range(5, 10):
			cm.set_block_at(x, y, 0, false)
			cm.set_wall_at(x, y, wall, false)

	cm.set_block_at(2, 9, torch, true)
	cm.set_block_at(4, 9, bench, true)
	cm.set_block_at(6, 9, chest, true)

	var bm: BaseManager = BaseManager.new()
	bm.on_block_placed(6, 9, "wood_chest")
	var evs: Array[String] = bm.scan_houses(cm, dl)
	_assert(bm.valid_houses.size() >= 1 and bm.npcs.size() == 2 and not evs.is_empty(), "BaseManager detects valid house and moves in Blacksmith & Merchant")


func _test_chest_quick_stack_and_floating_drone() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var cm: ChunkManager = ChunkManager.new(414, dl)
	var bm: BaseManager = BaseManager.new()
	var dm: DropManager = DropManager.new()

	bm.on_block_placed(2, 9, "wood_chest")
	bm.on_block_placed(4, 9, "neo_relay")

	# Spawn a drop nearby and step drone until collected and stored in chest
	var drop_pos: Vector2 = Vector2(96.0, 140.0)
	var dr: ItemDrop = dm.spawn_drop("copper_ore", 4, drop_pos, Vector2.ZERO, 0.0)
	dr.age = 0.5
	for _i in range(120):
		bm.step(1.0 / 60.0, cm, dm, dl, true)
	var drone_stored: bool = dm.drops.is_empty() and bm.get_chest_item_count("2,9") == 4

	# Quick stack from player backpack (slots >= 9) into nearby chest
	var p: PlayerEntity = PlayerEntity.new()
	p.pos = Vector2(40.0, 140.0)
	p.inventory.set_slot(10, "iron_ore", 5)
	var moved: int = bm.quick_stack_player(p, dl)
	var took: String = bm.take_first_from_chest("2,9", p, dl)

	_assert(drone_stored and moved == 5 and bm.get_chest_item_count("2,9") == 5 and not took.is_empty(), "Floating Neo-Drone collects drops into chest and Quick Stack works")


func _test_save_load_preserves_base_and_armor() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var test_dir: String = "res://tmp_test_base_saves"
	var ns: NetSession = NetSession.new()
	root.add_child(ns)
	ns.setup(dl)
	ns.start_solo(888)
	var lp: PlayerEntity = ns.get_local_player()
	lp.attributes["INT"] = 11
	lp.inventory.set_slot(10, "neo_hood", 1)
	lp.equip_from_slot(10, dl)
	ns.base_mgr.on_block_placed(1, 5, "wood_chest")
	ns.base_mgr.on_block_placed(3, 5, "neo_relay")
	lp.inventory.set_slot(11, "stone", 7)
	lp.pos = Vector2(24.0, 80.0)
	ns.base_mgr.quick_stack_player(lp, dl)

	var saved: bool = SaveManager.save_game(ns, "base_slot", test_dir)
	ns.stop_session()

	var loaded: bool = SaveManager.load_game(ns, "base_slot", test_dir)
	var lp2: PlayerEntity = ns.get_local_player()
	var restored_ok: bool = loaded and lp2.equipment["head"] == "neo_hood" and ns.base_mgr.chests.has("1,5") and ns.base_mgr.drones.size() == 1 and ns.base_mgr.get_chest_item_count("1,5") == 7

	ns.stop_session()
	ns.queue_free()

	var abs_dir: String = ProjectSettings.globalize_path(test_dir)
	var f_path: String = ProjectSettings.globalize_path(SaveManager.get_save_path("base_slot", test_dir))
	if FileAccess.file_exists(f_path):
		DirAccess.remove_absolute(f_path)
	if DirAccess.dir_exists_absolute(abs_dir):
		DirAccess.remove_absolute(abs_dir)

	_assert(saved and restored_ok, "SaveManager persists equipped armor, chests, and Neo-Relay drones")


func _test_subterranean_biomes() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var wg: WorldGenerator = WorldGenerator.new(2026, dl)
	var b_ok: bool = wg.get_biome_at_depth(5) == "surface_forest" and wg.get_biome_at_depth(40) == "rocky_underground" and wg.get_biome_at_depth(100) == "neocrystal_caverns" and wg.get_biome_at_depth(200) == "deep_abyss"

	# Chunk y=4 (~y 128..159) -> neocrystal_caverns (crystal_stone / crystal_wall)
	var c_cryst: Chunk = wg.generate_chunk(Vector2i(0, 4))
	var id_cs: int = dl.get_block_id("crystal_stone")
	var id_cw: int = dl.get_block_id("crystal_wall")
	var has_cryst: bool = (id_cs in c_cryst.blocks) and (id_cw in c_cryst.walls)

	# Chunk y=7 (~y 224..255) -> deep_abyss (deepstone / abyss_crystal / abyss_wall)
	var c_abyss: Chunk = wg.generate_chunk(Vector2i(0, 7))
	var id_ac: int = dl.get_block_id("abyss_crystal")
	var id_aw: int = dl.get_block_id("abyss_wall")
	var id_ds: int = dl.get_block_id("deepstone")
	var has_abyss: bool = (id_ds in c_abyss.blocks) and (id_ac in c_abyss.blocks) and (id_aw in c_abyss.walls)

	_assert(b_ok and has_cryst and has_abyss, "WorldGenerator distinguishes Cavernas de Neo-Cristal & Abismo Profundo blocks and walls")


func _test_bosses_02_and_03() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var cm: ChunkManager = ChunkManager.new(202, dl)
	var stone_id: int = dl.get_block_id("stone")
	for x in range(-8, 16):
		for y in range(2, 12):
			cm.set_block_at(x, y, 0, false)
		cm.set_block_at(x, 10, stone_id, false)

	var em: EnemyManager = EnemyManager.new()
	var dm: DropManager = DropManager.new()
	var dn: DayNightCycle = DayNightCycle.new()
	var p: PlayerEntity = PlayerEntity.new()
	p.pos = Vector2(24.0, 160.0 - PlayerEntity.HALF_H)
	var players: Dictionary = {1: p}

	var b2: EnemyEntity = em.spawn_boss("boss_voltaic_golem", p.pos, 1, dl)
	var b2_ok: bool = b2 != null and is_equal_approx(b2.max_hp, 4200.0) and is_equal_approx(b2.max_poise, 200.0)
	b2.state = "vslam_hold"
	b2.state_timer = 0.01
	em.step(1.0 / 60.0, cm, players, dm, dn, dl, true)
	var has_ewave: bool = false
	for pr_val in em.projectiles:
		if str((pr_val as Dictionary).get("kind", "")) == "electric_wave":
			has_ewave = true
			break
	b2.apply_hit(5000.0, 0.0, Vector2.ZERO)
	em.step(1.0 / 60.0, cm, players, dm, dn, dl, true)
	var b2_dead_ok: bool = em.get_active_boss() == null and p.core_points == 2 and ("boss_voltaic_golem" in p.defeated_bosses)

	dm.clear()
	em.projectiles.clear()
	var b3: EnemyEntity = em.spawn_boss("boss_abyssal_echo_lady", p.pos, 1, dl)
	var b3_ok: bool = b3 != null and is_equal_approx(b3.max_hp, 7500.0) and is_equal_approx(b3.max_poise, 160.0)
	b3.state = "pillars_cast"
	b3.state_timer = 0.01
	em.step(1.0 / 60.0, cm, players, dm, dn, dl, true)
	var has_pillar: bool = false
	for pr_val in em.projectiles:
		if str((pr_val as Dictionary).get("kind", "")) == "abyss_pillar":
			has_pillar = true
			break
	b3.apply_hit(9000.0, 0.0, Vector2.ZERO)
	em.step(1.0 / 60.0, cm, players, dm, dn, dl, true)
	var b3_dead_ok: bool = em.get_active_boss() == null and p.core_points == 5 and ("boss_abyssal_echo_lady" in p.defeated_bosses) and dm.drops.size() >= 2

	_assert(b2_ok and has_ewave and b2_dead_ok and b3_ok and has_pillar and b3_dead_ok, "Bosses 02 & 03 spawn from JSON, cast grounded/echo attacks, and grant Core rewards")


func _test_class_allies_and_zones() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var ns: NetSession = NetSession.new()
	root.add_child(ns)
	ns.setup(dl)
	ns.start_solo(303)
	var lp: PlayerEntity = ns.get_local_player()
	var cm: ChunkManager = ns.chunk_mgr
	var ptx: int = floori(lp.pos.x / 16.0)
	var pty: int = floori(lp.pos.y / 16.0) + 2
	for x in range(ptx - 6, ptx + 12):
		for y in range(pty - 5, pty):
			cm.set_block_at(x, y, 0, false)
		cm.set_block_at(x, pty, dl.get_block_id("stone"), false)
	lp.pos.y = float(pty) * 16.0 - PlayerEntity.HALF_H
	lp.hp = 40.0
	lp.attributes["ESP"] = 11
	lp.attributes["INT"] = 11
	lp.recalc_stats(dl)
	lp.energy = lp.max_energy
	lp.inventory.set_slot(0, "healing_chime", 1)
	lp.inventory.set_slot(1, "wisp_tome", 1)
	lp.inventory.set_slot(2, "arc_turret_kit", 1)
	lp.inventory.set_slot(3, "acid_flask", 1)

	# Healer sanctuary spawns at cursor (clamped to max 160px reach)
	lp.selected_slot = 0
	var heal_aim: Vector2 = lp.pos + Vector2(88.0, 0.0)
	ns.request_attack(heal_aim)
	var z0: Dictionary = ns.enemy_mgr.zones[0] if ns.enemy_mgr.zones.size() == 1 else {}
	var heal_ok: bool = ns.enemy_mgr.zones.size() == 1 and absf(float(z0.get("x", 0.0)) - heal_aim.x) <= 2.0
	lp.attack_cooldown = 0.0

	# Summoner wisp + Engineer turret vs target enemy
	var target_e: EnemyEntity = ns.enemy_mgr.spawn_enemy("slime_voltaic", lp.pos + Vector2(64.0, 0.0), 1, dl)
	target_e.max_hp = 500.0
	target_e.hp = 500.0
	lp.selected_slot = 1
	ns.request_attack(target_e.pos)
	lp.attack_cooldown = 0.0
	lp.selected_slot = 2
	ns.request_attack(lp.pos + Vector2(24.0, 0.0))
	lp.attack_cooldown = 0.0
	var allies_ok: bool = ns.enemy_mgr.allies.size() == 2

	# Alchemist acid_flask -> acid_pool + corroded_timer
	lp.selected_slot = 3
	ns.request_attack(target_e.pos)
	for _i in range(60):
		ns.step_simulation(1.0 / 60.0)
	var z_cnt: int = ns.enemy_mgr.zones.size()
	var acid_ok: bool = target_e.hp < 500.0 and target_e.corroded_timer > 0.0 and z_cnt >= 2

	ns.stop_session()
	ns.queue_free()
	_assert(heal_ok and allies_ok and acid_ok, "Healer Sanctuary, Summoner Wisp, Engineer Turret, and Alchemist Acid Pool work")


func _test_bard_and_rogue_mechanics() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var ns: NetSession = NetSession.new()
	root.add_child(ns)
	ns.setup(dl)
	ns.start_solo(404)
	var lp: PlayerEntity = ns.get_local_player()
	lp.attributes["ESP"] = 11
	lp.recalc_stats(dl)
	lp.inventory.set_slot(0, "voltaic_guitar", 1)
	lp.inventory.set_slot(1, "shadow_dagger", 1)

	# Bard aura (+25% dmg & +energy regen)
	lp.selected_slot = 0
	ns.request_attack(lp.pos + Vector2(20, 0))
	var bard_ok: bool = lp.bard_buff_timer > 5.0
	lp.bard_buff_timer = 0.0

	# Rogue Perfect Dodge -> stealth_timer (+60% dmg) + Bleed proc burst
	lp.dodge_timer = 0.15
	lp.iframe_timer = 0.15
	var dodge_res: Dictionary = CombatSystem.resolve_damage_to_player(lp, 30.0, true)
	var stealth_ok: bool = str(dodge_res["result"]) == "perfect_dodge" and lp.stealth_timer > 3.0

	var e: EnemyEntity = ns.enemy_mgr.spawn_enemy("slime_voltaic", lp.pos + Vector2(26.0, 0.0), 1, dl)
	e.max_hp = 500.0
	e.hp = 500.0
	lp.selected_slot = 1
	var dagger_def: Dictionary = dl.get_item("shadow_dagger")
	var first_hits: Array[Dictionary] = ns.enemy_mgr.player_melee_attack(lp, dagger_def, e.pos)
	var stealth_hit_ok: bool = first_hits.size() == 1 and bool(first_hits[0]["stealth_strike"]) and is_equal_approx(lp.stealth_timer, 0.0)

	# Build bleed up to 100+ and trigger Hemorrhage burst
	var bleed_procced: bool = false
	for _i in range(6):
		var hs: Array[Dictionary] = ns.enemy_mgr.player_melee_attack(lp, dagger_def, e.pos)
		if hs.size() > 0 and bool(hs[0].get("bleed_procced", false)):
			bleed_procced = true
			break

	ns.stop_session()
	ns.queue_free()
	_assert(bard_ok and stealth_ok and stealth_hit_ok and bleed_procced, "Bard aura, Rogue Perfect Dodge Stealth Strike, and Bleed explosion work")


func _test_placement_wall_hammer_and_tree_cascade() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var ns: NetSession = NetSession.new()
	root.add_child(ns)
	ns.setup(dl)
	ns.start_solo(606)
	var lp: PlayerEntity = ns.get_local_player()
	var cm: ChunkManager = ns.chunk_mgr
	var ptx: int = floori(lp.pos.x / 16.0)
	var pty: int = floori(lp.pos.y / 16.0)

	# 1) Block placement in empty air (no neighbors/wall) must be rejected; adjacent to wall/block succeeds
	var air_tx: int = ptx + 2
	var air_ty: int = pty - 4
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			cm.set_block_at(air_tx + dx, air_ty + dy, 0, false)
			cm.set_wall_at(air_tx + dx, air_ty + dy, 0, false)
	lp.inventory.set_slot(3, "wood_planks", 10)
	ns.request_place_tile(air_tx, air_ty, 3)
	var air_blocked: bool = cm.get_block_at(air_tx, air_ty) == 0

	cm.set_wall_at(air_tx, air_ty, dl.get_block_id("wood_wall"), false)
	ns.request_place_tile(air_tx, air_ty, 3)
	var supported_ok: bool = cm.get_block_at(air_tx, air_ty) == dl.get_block_id("wood_planks")

	# 2) Pickaxe cannot break walls; wood_hammer breaks walls
	cm.set_block_at(air_tx, air_ty, 0, false)
	lp.selected_slot = 0 # wood_pickaxe
	ns.request_mine_tile(air_tx, air_ty)
	var pick_wall_blocked: bool = cm.get_wall_at(air_tx, air_ty) == dl.get_block_id("wood_wall")
	lp.selected_slot = 5 # wood_hammer from starter kit
	ns.request_mine_tile(air_tx, air_ty)
	var hammer_broke_wall: bool = cm.get_wall_at(air_tx, air_ty) == 0

	# 3) Tree cascade break: chopping bottom wood breaks trunk + leaves above
	var tree_x: int = ptx - 2
	var tree_base_y: int = pty
	var wid: int = dl.get_block_id("wood")
	var lid: int = dl.get_block_id("leaves")
	cm.set_block_at(tree_x, tree_base_y, wid, false)
	cm.set_block_at(tree_x, tree_base_y - 1, wid, false)
	cm.set_block_at(tree_x, tree_base_y - 2, wid, false)
	cm.set_block_at(tree_x + 1, tree_base_y - 2, lid, false)
	cm.set_block_at(tree_x, tree_base_y - 3, lid, false)
	lp.selected_slot = 4 # wood_axe
	ns.request_mine_tile(tree_x, tree_base_y) # 1st hit damages trunk, 2nd hit breaks wood and cascades above
	ns.request_mine_tile(tree_x, tree_base_y)
	var cascade_ok: bool = cm.get_block_at(tree_x, tree_base_y) == 0 and cm.get_block_at(tree_x, tree_base_y - 1) == 0 and cm.get_block_at(tree_x, tree_base_y - 2) == 0 and cm.get_block_at(tree_x + 1, tree_base_y - 2) == 0 and cm.get_block_at(tree_x, tree_base_y - 3) == 0

	ns.stop_session()
	ns.queue_free()
	_assert(air_blocked and supported_ok and pick_wall_blocked and hammer_broke_wall and cascade_ok, "Air placement blocked, wood_hammer breaks walls, and tree chopping cascades upward")


func _test_weapon_cooldown_and_requirements() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var ns: NetSession = NetSession.new()
	root.add_child(ns)
	ns.setup(dl)
	ns.start_solo(707)
	var lp: PlayerEntity = ns.get_local_player()

	# 1) Bow attack speed slows down spam
	lp.inventory.set_slot(0, "hunter_bow", 1)
	lp.selected_slot = 0
	ns.request_attack(lp.pos + Vector2(120, 0))
	var shot_1: int = ns.enemy_mgr.projectiles.size()
	ns.request_attack(lp.pos + Vector2(120, 0)) # blocked by attack_cooldown
	var shot_spam_blocked: bool = ns.enemy_mgr.projectiles.size() == 1 and lp.attack_cooldown > 0.6

	# 2) Requirement gate blocks ironroot_greatsword (FOR 13) until FOR >= 13
	lp.attack_cooldown = 0.0
	lp.inventory.set_slot(1, "ironroot_greatsword", 1)
	lp.selected_slot = 1
	var req_blocked: bool = not bool(lp.meets_item_requirements(dl.get_item("ironroot_greatsword"))["ok"])
	ns.request_attack(lp.pos + Vector2(40, 0))
	var cooldown_still_zero: bool = is_equal_approx(lp.attack_cooldown, 0.0)
	lp.attributes["FOR"] = 13
	ns.request_attack(lp.pos + Vector2(40, 0))
	var unlocked_after_stat: bool = lp.attack_cooldown > 0.5

	ns.stop_session()
	ns.queue_free()
	_assert(shot_1 == 1 and shot_spam_blocked and req_blocked and cooldown_still_zero and unlocked_after_stat, "Weapons enforce per-item attack_cooldown (bow cadence) and attribute requirements")


func _test_spawner_offscreen_ground_and_nocturnal_flee() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var cm: ChunkManager = ChunkManager.new(808, dl)
	var em: EnemyManager = EnemyManager.new()
	var dm: DropManager = DropManager.new()
	var dn: DayNightCycle = DayNightCycle.new()
	dn.time_of_day = 23.0 / 24.0 # night
	var p: PlayerEntity = PlayerEntity.new()
	p.pos = cm.get_spawn_world_pos()
	cm.ensure_chunks_around(p.pos, 3)
	var players: Dictionary = {1: p}

	# Force spawner tick until 1 night slime spawns
	for _i in range(10):
		em._spawn_timer = 0.0
		em.step(1.0 / 60.0, cm, players, dm, dn, dl, true)
		if em.enemies.size() > 0:
			break

	var spawned_ok: bool = false
	var offscreen_ok: bool = false
	var grounded_ok: bool = false
	var slime: EnemyEntity = null
	for e_val in em.enemies.values():
		slime = e_val as EnemyEntity
		spawned_ok = slime.kind == "slime_voltaic" and slime.is_nocturnal
		offscreen_ok = absf(slime.pos.x - p.pos.x) > 480.0
		var sy: int = cm.world_gen.get_surface_y(floori(slime.pos.x / 16.0))
		grounded_ok = slime.on_ground and absf((slime.pos.y + slime.half_h()) - float(sy) * 16.0) <= 1.0
		break

	# Transition to day -> nocturnal slime flees away from player and despawns
	dn.time_of_day = 10.0 / 24.0
	var start_dist: float = slime.pos.distance_to(p.pos) if slime != null else 0.0
	if slime != null:
		var flee_x: float = p.pos.x + 320.0
		var sy_flee: int = cm.world_gen.get_surface_y(floori(flee_x / 16.0))
		slime.pos = Vector2(flee_x, float(sy_flee) * 16.0 - slime.half_h())
		slime.on_ground = true
		slime.ai_cooldown = 0.0
		start_dist = slime.pos.distance_to(p.pos)
	var fled_farther: bool = false
	for _i in range(320):
		em.step(1.0 / 60.0, cm, players, dm, dn, dl, true)
		if slime != null and em.enemies.has(slime.id) and slime.pos.distance_to(p.pos) > start_dist + 40.0:
			fled_farther = true
		if em.enemies.is_empty():
			break

	_assert(spawned_ok and offscreen_ok and grounded_ok and fled_farther and em.enemies.is_empty(), "Nocturnal monsters spawn offscreen on solid ground and flee to despawn at dawn")


func _test_physics_polish_coyote_buffer_platform_ladder() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var cm: ChunkManager = ChunkManager.new(909, dl)
	var stone_id: int = dl.get_block_id("stone")
	var plat_id: int = dl.get_block_id("wood_platform")
	var ladder_id: int = dl.get_block_id("wood_ladder")
	for x in range(-4, 10):
		for y in range(2, 12):
			cm.set_block_at(x, y, 0, false)
		cm.set_block_at(x, 10, stone_id, false)

	# 1) Coyote Time: step off ground for 3 frames then press jump
	var p: PlayerEntity = PlayerEntity.new()
	p.pos = Vector2(16.0, 160.0 - PlayerEntity.HALF_H)
	p.on_ground = true
	var inp: InputState = InputState.new()
	GridPhysics.step_player(p, inp, cm, 1.0 / 60.0) # sets coyote_timer = 0.10
	p.on_ground = false
	for _i in range(3):
		GridPhysics.step_player(p, inp, cm, 1.0 / 60.0)
	inp.jump_pressed = true
	GridPhysics.step_player(p, inp, cm, 1.0 / 60.0)
	var coyote_ok: bool = p.vel.y < -200.0

	# 2) One-Way Platform: rises through from below, lands from above, drops with S
	cm.set_block_at(4, 7, plat_id, false)
	cm.set_block_at(5, 7, plat_id, false)
	p.pos = Vector2(72.0, 7.0 * 16.0 - PlayerEntity.HALF_H - 12.0)
	p.vel = Vector2(0.0, 120.0)
	p.on_ground = false
	inp = InputState.new()
	for _i in range(15):
		GridPhysics.step_player(p, inp, cm, 1.0 / 60.0)
	var plat_landed: bool = p.on_ground and absf(p.pos.y - (7.0 * 16.0 - PlayerEntity.HALF_H)) <= 0.5
	inp.move_y = 1.0 # press S to drop through platform
	for _i in range(8):
		GridPhysics.step_player(p, inp, cm, 1.0 / 60.0)
	var plat_dropped: bool = p.pos.y > 7.0 * 16.0 - PlayerEntity.HALF_H + 4.0

	# 3) Ladder climb upward without gravity
	cm.set_block_at(7, 8, ladder_id, false)
	cm.set_block_at(7, 7, ladder_id, false)
	p.pos = Vector2(7.5 * 16.0, 8.0 * 16.0)
	p.vel = Vector2.ZERO
	inp = InputState.new()
	inp.move_y = -1.0
	for _i in range(12):
		GridPhysics.step_player(p, inp, cm, 1.0 / 60.0)
	var ladder_ok: bool = p.on_ladder and p.pos.y < 8.0 * 16.0 - 15.0

	_assert(coyote_ok and plat_landed and plat_dropped and ladder_ok, "Physics polish: Coyote Time, One-Way Platform landing/drop, and Ladder climb work")


func _test_boss_04_sovereign_and_respec_tear() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var ns: NetSession = NetSession.new()
	root.add_child(ns)
	ns.setup(dl)
	ns.start_solo(959)
	var lp: PlayerEntity = ns.get_local_player()

	# Upgrade attributes then use core_tear to refund all spent points
	lp.core_points = 0
	lp.attributes["FOR"] = 14
	lp.attributes["INT"] = 12
	lp.recalc_stats(dl)
	lp.inventory.set_slot(0, "core_tear", 1)
	lp.selected_slot = 0
	ns.request_attack(lp.pos)
	var respec_ok: bool = lp.attributes["FOR"] == 10 and lp.attributes["INT"] == 10 and lp.core_points == 6 and lp.inventory.count_item("core_tear") == 0

	# Spawn & defeat Boss 04 (Soberano do Núcleo Neo) -> +4 Core Points & drops core_tear + sovereign_core
	var b4: EnemyEntity = ns.enemy_mgr.spawn_boss("boss_neo_sovereign", lp.pos, 1, dl)
	var b4_spawn_ok: bool = b4 != null and is_equal_approx(b4.max_hp, 14000.0) and is_equal_approx(b4.max_poise, 280.0)
	b4.apply_hit(7500.0, 0.0, Vector2.ZERO)
	var p2_ok: bool = b4.phase == 2
	b4.apply_hit(8000.0, 0.0, Vector2.ZERO)
	ns.step_simulation(1.0 / 60.0)
	var b4_dead_ok: bool = ns.enemy_mgr.get_active_boss() == null and lp.core_points == 10 and ("boss_neo_sovereign" in lp.defeated_bosses) and ns.drop_mgr.drops.size() >= 2

	ns.stop_session()
	ns.queue_free()
	_assert(respec_ok and b4_spawn_ok and p2_ok and b4_dead_ok, "Marco 3A: Lágrima do Núcleo respec and Boss 04 Soberano do Núcleo Neo work")


func _test_fall_damage_and_hud_numbers() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var cm: ChunkManager = ChunkManager.new(111, dl)
	var stone_id: int = dl.get_block_id("stone")
	for x in range(-4, 6):
		for y in range(-30, 12):
			cm.set_block_at(x, y, 0, false)
		cm.set_block_at(x, 10, stone_id, false)

	var p: PlayerEntity = PlayerEntity.new()
	p.give_starter_kit(dl)
	var inp: InputState = InputState.new()

	# 1) Short fall (6 tiles <= 12 safe tiles) -> 0 damage
	p.pos = Vector2(16.0, 4.0 * 16.0 - PlayerEntity.HALF_H)
	p.vel = Vector2.ZERO
	p.on_ground = false
	p.fall_peak_y = p.pos.y
	for _i in range(60):
		GridPhysics.step_player(p, inp, cm, 1.0 / 60.0)
	var safe_ok: bool = p.on_ground and is_equal_approx(p.hp, p.max_hp)

	# 2) Long fall (22 tiles > 12 safe tiles) -> fall damage triggers upon landing
	p.pos = Vector2(16.0, -12.0 * 16.0 - PlayerEntity.HALF_H)
	p.vel = Vector2.ZERO
	p.on_ground = false
	p.fall_peak_y = p.pos.y
	for _i in range(120):
		GridPhysics.step_player(p, inp, cm, 1.0 / 60.0)
		if p.on_ground:
			break
	var fall_dmg_ok: bool = p.on_ground and p.hp < p.max_hp and p.last_fall_damage > 0.0

	# 3) HUD resource numbers display & toggleable configuration
	var hud_node: HudBuilder = HudBuilder.new()
	root.add_child(hud_node)
	hud_node.setup()
	hud_node.update_hud(p, dl, cm, DayNightCycle.new(), null, null, 1, 60)
	var shown_ok: bool = hud_node.hp_value_label.visible and ("/" in hud_node.hp_value_label.text) and ("/" in hud_node.stamina_value_label.text) and ("/" in hud_node.energy_value_label.text)
	hud_node.set_show_resource_numbers(false)
	hud_node.update_hud(p, dl, cm, DayNightCycle.new(), null, null, 1, 60)
	var hidden_ok: bool = not hud_node.hp_value_label.visible and not hud_node.stamina_value_label.visible and not hud_node.energy_value_label.visible
	hud_node.queue_free()

	_assert(safe_ok and fall_dmg_ok and shown_ok and hidden_ok, "Fall damage triggers after safe threshold and HUD resource numbers toggle cleanly")


func _test_flat_world_and_jump_placement() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var ns: NetSession = NetSession.new()
	root.add_child(ns)
	ns.setup(dl)
	ns.start_solo(1212, true)
	var cm: ChunkManager = ns.chunk_mgr
	var flat_y_ok: bool = cm.flat_world and cm.world_gen.get_surface_y(-20) == 2 and cm.world_gen.get_surface_y(0) == 2 and cm.world_gen.get_surface_y(30) == 2
	var c0: Chunk = cm.get_or_create_chunk(Vector2i(0, 0))
	var no_trees_ok: bool = not (dl.get_block_id("wood") in c0.blocks)

	# Jump off y=2 floor (feet at 32.0) and pillar a block at y=1 under feet while rising
	var lp: PlayerEntity = ns.get_local_player()
	var ptx: int = floori(lp.pos.x / 16.0)
	lp.pos = Vector2((float(ptx) + 0.5) * 16.0, 2.0 * 16.0 - PlayerEntity.HALF_H)
	lp.on_ground = true
	var inp: InputState = InputState.new()
	inp.jump_pressed = true
	for _i in range(6):
		GridPhysics.step_player(lp, inp, cm, 1.0 / 60.0)
		inp.reset_edges()
	lp.inventory.set_slot(3, "wood_planks", 10)
	ns.request_place_tile(ptx, 1, 3)
	var pillar_ok: bool = cm.get_block_at(ptx, 1) == dl.get_block_id("wood_planks")

	ns.stop_session()
	ns.queue_free()
	_assert(flat_y_ok and no_trees_ok and pillar_ok, "Flat world generates constant y=2 terrain and allows jump-pillaring placement")


func _test_mod_loader_and_settings() -> void:
	var mod_base: String = "res://tmp_test_mods"
	var mod_dir: String = ProjectSettings.globalize_path(mod_base + "/sample_mod")
	DirAccess.make_dir_recursive_absolute(mod_dir)
	var mf: FileAccess = FileAccess.open(mod_dir.path_join("mod.json"), FileAccess.WRITE)
	mf.store_string('{"id":"sample_mod","name":"Mod Exemplo","version":"1.0"}')
	mf.close()
	var itf: FileAccess = FileAccess.open(mod_dir.path_join("items.json"), FileAccess.WRITE)
	itf.store_string('{"items":[{"id":"mod_gem","name":"Gema do Mod","description":"Item injetado por mod.","kind":"material","tier":2,"max_stack":99}]}')
	itf.close()

	var dl: DataLoader = DataLoader.new()
	dl.load_all(mod_base)
	var mod_ok: bool = dl.loaded_mods.size() == 1 and dl.items_by_id.has("mod_gem")

	var st_path: String = "res://tmp_test_settings.json"
	var sm: SettingsManager = SettingsManager.new()
	sm.show_resource_numbers = false
	sm.screen_shake = false
	sm.touch_controls_mode = "on"
	var saved_st: bool = sm.save_settings(st_path)
	var sm2: SettingsManager = SettingsManager.new()
	var loaded_st: bool = sm2.load_settings(st_path) and (not sm2.show_resource_numbers) and (not sm2.screen_shake) and sm2.touch_controls_mode == "on"

	# Cleanup temporary files
	var f1: String = ProjectSettings.globalize_path(st_path)
	if FileAccess.file_exists(f1):
		DirAccess.remove_absolute(f1)
	if FileAccess.file_exists(mod_dir.path_join("mod.json")):
		DirAccess.remove_absolute(mod_dir.path_join("mod.json"))
	if FileAccess.file_exists(mod_dir.path_join("items.json")):
		DirAccess.remove_absolute(mod_dir.path_join("items.json"))
	if DirAccess.dir_exists_absolute(mod_dir):
		DirAccess.remove_absolute(mod_dir)
	var abs_mod_base: String = ProjectSettings.globalize_path(mod_base)
	if DirAccess.dir_exists_absolute(abs_mod_base):
		DirAccess.remove_absolute(abs_mod_base)

	_assert(mod_ok and saved_st and loaded_st, "Mod Loader merges user://mods JSONs and SettingsManager persists user preferences")


func _test_vfx_and_sfx_engine() -> void:
	var vfx: VfxManager = VfxManager.new()
	vfx.spawn_block_break(Vector2(100, 100), Color.CYAN, 6)
	vfx.spawn_floating_text(Vector2(100, 80), "-18", Color.RED)
	vfx.add_shake(5.0)
	var active_ok: bool = vfx.particles.size() == 6 and vfx.floating_texts.size() == 1 and vfx.shake_intensity > 4.0
	for _i in range(40):
		vfx.step(0.05)
	var decayed_ok: bool = vfx.particles.is_empty() and vfx.floating_texts.is_empty() and vfx.shake_intensity <= 0.01

	var sfx: SfxEngine = SfxEngine.new()
	root.add_child(sfx)
	sfx.setup(0.6)
	var sfx_ok: bool = sfx.streams.has("parry") and sfx.streams.has("break") and is_equal_approx(sfx.master_volume, 0.6)
	sfx.queue_free()

	_assert(active_ok and decayed_ok and sfx_ok, "VfxManager spawns/decays particles & shake and SfxEngine builds procedural WAVs")


func _test_lobby_room_code_roundtrip() -> void:
	var code: String = LobbyService.encode_room_code("192.168.1.50", 7777)
	var dec: Dictionary = LobbyService.decode_room_code(code)
	var bad: Dictionary = LobbyService.decode_room_code("INVALID-CODE")
	_assert(code.begins_with("NEO-") and bool(dec["ok"]) and str(dec["ip"]) == "192.168.1.50" and int(dec["port"]) == 7777 and not bool(bad["ok"]), "LobbyService encodes and decodes Co-op NEO- room codes cleanly")


func _test_cosmetic_store_non_p2w() -> void:
	var cs: CosmeticStore = CosmeticStore.new()
	var loaded: bool = cs.load_catalog()
	var sm: SettingsManager = SettingsManager.new()
	var p: PlayerEntity = PlayerEntity.new()
	p.recalc_stats()
	var hp_before: float = p.max_hp
	var def_before: float = p.total_defense

	var unlock_ok: bool = cs.unlock("cape_amber", sm) and cs.toggle_equip("cape_amber", sm) and sm.cosmetic_shards == 70
	var equip_ok: bool = str(sm.equipped_cosmetics["cape"]) == "cape_amber"
	var non_p2w_ok: bool = is_equal_approx(p.max_hp, hp_before) and is_equal_approx(p.total_defense, def_before)

	_assert(loaded and unlock_ok and equip_ok and non_p2w_ok, "CosmeticStore unlocks/equips purely visual items with zero P2W stats")


func _test_persistent_minions_and_boss_despawn() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var cm: ChunkManager = ChunkManager.new(777, dl, true)
	cm.ensure_chunks_around(Vector2(0, 0), 2)
	var em: EnemyManager = EnemyManager.new()
	var dm: DropManager = DropManager.new()
	var dn: DayNightCycle = DayNightCycle.new()

	var p: PlayerEntity = PlayerEntity.new()
	p.peer_id = 1
	p.pos = Vector2(0.0, 260.0)
	var players: Dictionary = {1: p}

	em.spawn_summon_wisp(1, p.pos, 10.0)
	var boss: EnemyEntity = em.spawn_boss_ironroot(p.pos + Vector2(96, 0), 1, dl)

	for _i in range(80):
		em.step(0.5, cm, players, dm, dn, dl, true)
	var wisp_alive_40s: bool = em.allies.size() == 1
	var boss_still_alive: bool = em.get_active_boss() != null and em.enemies.has(boss.id)

	# Owner dies -> minions vanish AND no alive players -> active boss despawns
	p.hp = 0.0
	em.step(0.05, cm, players, dm, dn, dl, true)
	var wisp_cleared_on_death: bool = em.allies.is_empty()
	var boss_despawned: bool = em.get_active_boss() == null and not em.enemies.has(boss.id)

	_assert(
		wisp_alive_40s and boss_still_alive and wisp_cleared_on_death and boss_despawned,
		"Summon wisps persist until owner dies and active boss despawns when all players are dead"
	)


func _test_accessories_and_attributes_window() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var p: PlayerEntity = PlayerEntity.new()
	p.recalc_stats(dl)
	var base_spd: float = p.move_speed_mult
	var base_def: float = p.total_defense
	var base_ene: float = p.max_energy

	p.inventory.set_slot(0, "swift_anklet", 1)
	p.inventory.set_slot(1, "iron_ring", 1)
	p.inventory.set_slot(2, "neo_charm", 1)
	p.inventory.set_slot(3, "neo_watch", 1)
	p.inventory.set_slot(4, "depth_compass", 1)
	var eq1: bool = p.equip_from_slot(0, dl)
	var eq2: bool = p.equip_from_slot(1, dl)
	var eq3: bool = p.equip_from_slot(2, dl)
	var eq4: bool = p.equip_from_slot(3, dl)
	var eq5: bool = p.equip_from_slot(4, dl)
	var stats_ok: bool = (
		eq1 and eq2 and eq3 and eq4 and eq5
		and str(p.equipment.get("acc_1", "")) == "swift_anklet"
		and str(p.equipment.get("acc_2", "")) == "iron_ring"
		and str(p.equipment.get("acc_3", "")) == "neo_charm"
		and str(p.equipment.get("acc_4", "")) == "neo_watch"
		and str(p.equipment.get("acc_5", "")) == "depth_compass"
		and is_equal_approx(p.move_speed_mult, base_spd + 0.10)
		and is_equal_approx(p.total_defense, base_def + 3.0)
		and is_equal_approx(p.max_energy, base_ene + 20.0)
	)
	var uneq_ok: bool = p.unequip_slot("acc_2", dl) and str(p.equipment.get("acc_2", "")) == "" and is_equal_approx(p.total_defense, base_def)

	var cm: ChunkManager = ChunkManager.new(777, dl, true)
	var dn: DayNightCycle = DayNightCycle.new()
	var sm: SettingsManager = SettingsManager.new()
	var cs: CosmeticStore = CosmeticStore.new()
	cs.load_catalog()
	var hud: HudBuilder = HudBuilder.new()
	root.add_child(hud)
	hud.setup(sm, cs)
	hud.show_hud()

	var no_backdrop_ok: bool = not (hud.inventory_panel is PanelContainer)
	var hidden_in_gameplay: bool = (
		not hud.top_right_actions.visible
		and not hud.inventory_panel.visible
		and not hud.attributes_panel.visible
	)
	hud.toggle_inventory()
	hud.update_hud(p, dl, cm, dn, null, null, 1, 60)

	var eq1_btn: Button = hud.equip_buttons["acc_1"] as Button
	var eq2_btn: Button = hud.equip_buttons["acc_2"] as Button
	var head_btn: Button = hud.equip_buttons["head"] as Button
	var placeholder_ok: bool = (
		hud.equip_buttons.size() == 8
		and head_btn.icon != null and head_btn.modulate.a < 0.7
		and eq2_btn.icon != null and eq2_btn.modulate.a < 0.7
		and eq1_btn.icon != null and is_equal_approx(eq1_btn.modulate.a, 1.0)
	)

	var shown_in_inv: bool = hud.top_right_actions.visible and hud.inventory_panel.visible
	hud.toggle_attributes()
	var attr_modal_ok: bool = hud.attributes_panel.visible and hud.is_any_modal_open()
	hud.close_inventory()
	var closed_all: bool = not hud.is_any_modal_open() and not hud.top_right_actions.visible
	hud.queue_free()

	_assert(
		stats_ok and uneq_ok and no_backdrop_ok and hidden_in_gameplay and placeholder_ok and shown_in_inv and attr_modal_ok and closed_all,
		"5 accessory slots + floating backdrop-free inventory + placeholder/equipped icons + Attributes modal"
	)


func _test_info_items_gate_clock_and_location() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var cm: ChunkManager = ChunkManager.new(777, dl, true)
	cm.ensure_chunks_around(Vector2(0, 0), 1)
	var dn: DayNightCycle = DayNightCycle.new()
	var sm: SettingsManager = SettingsManager.new()
	var cs: CosmeticStore = CosmeticStore.new()
	cs.load_catalog()
	var hud: HudBuilder = HudBuilder.new()
	root.add_child(hud)
	hud.setup(sm, cs)
	hud.show_hud()

	var p: PlayerEntity = PlayerEntity.new()
	p.give_starter_kit(dl)
	p.pos = Vector2(32.0, 32.0)

	hud.update_hud(p, dl, cm, dn, null, null, 1, 60)
	var hidden_without_items: bool = not hud.clock_label.visible

	p.inventory.set_slot(10, "neo_watch", 1)
	hud.update_hud(p, dl, cm, dn, null, null, 1, 60)
	var watch_only_ok: bool = hud.clock_label.visible and (":" in hud.clock_label.text) and not ("Superf" in hud.clock_label.text)

	p.inventory.set_slot(10, "depth_compass", 1)
	hud.update_hud(p, dl, cm, dn, null, null, 1, 60)
	var compass_only_ok: bool = hud.clock_label.visible and ("Superf" in hud.clock_label.text) and not (":" in hud.clock_label.text)

	p.inventory.set_slot(11, "neo_watch", 1)
	hud.update_hud(p, dl, cm, dn, null, null, 1, 60)
	var both_ok: bool = hud.clock_label.visible and (":" in hud.clock_label.text) and ("Superf" in hud.clock_label.text)

	hud.queue_free()
	_assert(
		hidden_without_items and watch_only_ok and compass_only_ok and both_ok,
		"Clock and biome/depth remain hidden until Relógio Neo or Bússola de Bioma is carried/equipped"
	)


func _test_ui_polish_theme_slots_and_craft_filter() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var cm: ChunkManager = ChunkManager.new(777, dl, true)
	var dn: DayNightCycle = DayNightCycle.new()
	var sm: SettingsManager = SettingsManager.new()
	var cs: CosmeticStore = CosmeticStore.new()
	cs.load_catalog()

	var hud: HudBuilder = HudBuilder.new()
	root.add_child(hud)
	hud.setup(sm, cs)
	hud.show_hud()

	var theme_ok: bool = hud.ui_theme != null and hud.ui_theme.has_stylebox("panel", "TooltipPanel")

	var slots_crisp_ok: bool = hud.slot_buttons.size() == 9 and hud.inv_slot_buttons.size() == 36
	for b in hud.slot_buttons:
		if b.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST or not b.expand_icon:
			slots_crisp_ok = false
	for b in hud.inv_slot_buttons:
		if b.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST or not b.expand_icon:
			slots_crisp_ok = false

	var p: PlayerEntity = PlayerEntity.new()
	p.recalc_stats(dl)
	p.selected_slot = 0
	p.inventory.set_slot(0, "wood_pickaxe", 1)
	p.inventory.set_slot(1, "wood_planks", 2)

	hud.toggle_inventory()
	hud.update_hud(p, dl, cm, dn, null, null, 1, 60)

	var slot0_id: String = str(p.inventory.get_slot(0).get("id", ""))
	var slot0_name: String = str(dl.get_item(slot0_id).get("name", ""))
	var hotbar_lbl_ok: bool = hud.hotbar_item_label != null and hud.hotbar_item_label.visible and hud.hotbar_item_label.text == slot0_name

	var all_count: int = hud.craft_list.get_child_count()
	hud.toggle_craft_filter()
	var filtered_on: bool = hud.craft_only_ready
	var ready_count: int = hud.craft_list.get_child_count()
	var only_enabled_ok: bool = ready_count > 0 and ready_count < all_count
	for ch in hud.craft_list.get_children():
		var cb: Button = ch as Button
		if cb == null or cb.disabled:
			only_enabled_ok = false

	hud.toggle_craft_filter()
	var restored_ok: bool = (not hud.craft_only_ready) and hud.craft_list.get_child_count() == all_count

	hud.queue_free()
	_assert(
		theme_ok and slots_crisp_ok and hotbar_lbl_ok and filtered_on and only_enabled_ok and restored_ok,
		"UI polish: custom TooltipPanel theme, crisp pixel-art slots, active hotbar label and craft filter"
	)


func _test_boss_rage_on_dodge_parry_and_reset_on_hit() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var em: EnemyManager = EnemyManager.new()
	var p: PlayerEntity = PlayerEntity.new()
	p.recalc_stats(dl)
	p.pos = Vector2(120.0, 120.0)
	p.hp = p.max_hp
	var players: Dictionary = {1: p}
	var boss: EnemyEntity = em.spawn_boss_ironroot(p.pos, 1, dl)
	var events: Array[String] = []

	# 1. Parry raises rage to 1 (1.15x)
	p.parry_window = 0.20
	boss.attack_did_hit = false
	em._boss_hit_box(boss, p.pos, Vector2(30.0, 30.0), 20.0, true, players, events)
	var after_parry_ok: bool = boss.rage_stacks == 1 and is_equal_approx(boss.get_rage_damage_mult(), 1.15)

	# 2. Dodge raises rage to 2 (1.30x)
	p.parry_window = 0.0
	p.iframe_timer = 0.20
	p.dodge_timer = 0.20
	boss.attack_did_hit = false
	em._boss_hit_box(boss, p.pos, Vector2(30.0, 30.0), 20.0, true, players, events)
	var after_dodge_ok: bool = boss.rage_stacks == 2 and is_equal_approx(boss.get_rage_damage_mult(), 1.30)

	# 3. Direct hit with 2 stacks deals > base damage and resets rage to 0
	p.iframe_timer = 0.0
	p.dodge_timer = 0.0
	p.hurt_timer = 0.0
	var hp_before: float = p.hp
	boss.attack_did_hit = false
	em._boss_hit_box(boss, p.pos, Vector2(30.0, 30.0), 20.0, true, players, events)
	var dmg_enraged: float = hp_before - p.hp
	var reset_ok: bool = boss.rage_stacks == 0 and is_equal_approx(boss.get_rage_damage_mult(), 1.0)

	# Compare with un-enraged base hit
	p.hp = p.max_hp
	p.hurt_timer = 0.0
	boss.attack_did_hit = false
	em._boss_hit_box(boss, p.pos, Vector2(30.0, 30.0), 20.0, true, players, events)
	var dmg_base: float = p.max_hp - p.hp
	var harder_hit_ok: bool = dmg_enraged > dmg_base

	# 4. Network serialization preserves rage stacks
	boss.add_rage_stack(3)
	var synced_boss: EnemyEntity = EnemyEntity.from_net_dict(boss.to_net_dict())
	var net_ok: bool = synced_boss.rage_stacks == 3

	_assert(
		after_parry_ok and after_dodge_ok and harder_hit_ok and reset_ok and net_ok,
		"Boss rage increases on parry/dodge, amplifies hit damage, resets on hit, and syncs via net dict"
	)


func _test_world_type_scales_all_enemy_damage_and_persists() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var results: Array[float] = []
	var boss_results: Array[float] = []

	for wt in ["exploration", "standard", "abyssal", "cataclysm"]:
		var em: EnemyManager = EnemyManager.new()
		em.set_world_type(wt)
		var p: PlayerEntity = PlayerEntity.new()
		p.recalc_stats(dl)
		p.pos = Vector2(100.0, 100.0)
		p.hp = 500.0
		p.max_hp = 500.0
		var slime: EnemyEntity = em.spawn_enemy("slime_voltaic", p.pos, 1, dl)
		var events: Array[String] = []
		em._check_contact_damage(slime, {1: p}, 20.0, false, events)
		results.append(500.0 - p.hp)

		p.hp = 500.0
		p.hurt_timer = 0.0
		var boss: EnemyEntity = em.spawn_boss_ironroot(p.pos, 1, dl)
		boss.attack_did_hit = false
		em._boss_hit_box(boss, p.pos, Vector2(30.0, 30.0), 20.0, false, {1: p}, events)
		boss_results.append(500.0 - p.hp)

	var scaling_ok: bool = (
		results[0] < results[1] and results[1] < results[2] and results[2] < results[3]
		and boss_results[0] < boss_results[1] and boss_results[1] < boss_results[2] and boss_results[2] < boss_results[3]
	)

	var tmp_dir: String = "res://tmp_test_saves_wt"
	var ns1: NetSession = NetSession.new()
	ns1.setup(dl)
	ns1.start_solo(1234, false, "abyssal")
	var saved: bool = SaveManager.save_game(ns1, "wt_slot", tmp_dir)

	var ns2: NetSession = NetSession.new()
	ns2.setup(dl)
	var loaded: bool = SaveManager.load_game(ns2, "wt_slot", tmp_dir)
	var persist_ok: bool = saved and loaded and ns2.world_type == "abyssal" and is_equal_approx(ns2.enemy_mgr.enemy_damage_mult, 1.40)

	var save_path: String = ProjectSettings.globalize_path(SaveManager.get_save_path("wt_slot", tmp_dir))
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_dir))
	ns1.free()
	ns2.free()

	_assert(
		scaling_ok and persist_ok,
		"World type scales common & boss enemy damage and persists via SaveManager"
	)


func _test_boss_ranged_parry_homing_orb_and_spikes() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var cm: ChunkManager = ChunkManager.new(777, dl, true)
	cm.ensure_chunks_around(Vector2(0, 0), 2)
	var em: EnemyManager = EnemyManager.new()
	var p: PlayerEntity = PlayerEntity.new()
	p.peer_id = 1
	p.recalc_stats(dl)
	p.pos = Vector2(200.0, 200.0)
	p.hp = p.max_hp
	var players: Dictionary = {1: p}
	var events: Array[String] = []

	# 1. spore_orb homes toward player and lasts 4.5s
	em._spawn_boss_hazard("spore_orb", Vector2(0.0, 200.0), Vector2(0.0, -100.0), 18.0, 0.0, false)
	var orb_ttl_ok: bool = is_equal_approx(float(em.projectiles[0]["max_age"]), 4.5)
	em._step_projectiles(0.25, cm, players, null, events)
	var orb_homed_ok: bool = not em.projectiles.is_empty() and float(em.projectiles[0]["vx"]) > 20.0
	em.projectiles.clear()

	# 2. root_spike lasts delay + 0.65s, hits player once and stays active until expiration
	em._spawn_boss_hazard("root_spike", p.pos, Vector2.ZERO, 24.0, 0.28, false)
	var spike_ttl_ok: bool = is_equal_approx(float(em.projectiles[0]["max_age"]), 0.28 + 0.65)
	var hp0: float = p.hp
	em._step_projectiles(0.35, cm, players, null, events)
	var spike_hit_once_ok: bool = p.hp < hp0 and not em.projectiles.is_empty()
	p.hurt_timer = 0.0
	var hp1: float = p.hp
	em._step_projectiles(0.10, cm, players, null, events)
	var spike_no_double_hit_ok: bool = is_equal_approx(p.hp, hp1) and not em.projectiles.is_empty()
	em.projectiles.clear()

	# 3. Boss ranged parry (60% at >= 150px) & ranged resistance (55%) vs close/staggered normal
	var boss: EnemyEntity = em.spawn_boss_ironroot(Vector2(0.0, 200.0), 1, dl)
	boss.pos = Vector2(0.0, 200.0)
	var far_proj: Dictionary = {"owner_pid": 1, "ox": 200.0, "oy": 200.0}
	var parry_ok: bool = em._resolve_boss_ranged_hit(boss, far_proj, players, 0.3) == "parry"
	var resist_ok: bool = em._resolve_boss_ranged_hit(boss, far_proj, players, 0.8) == "resisted"
	p.pos = Vector2(80.0, 200.0)
	var close_ok: bool = em._resolve_boss_ranged_hit(boss, far_proj, players, 0.1) == "normal"
	p.pos = Vector2(200.0, 200.0)
	boss.stagger_timer = 1.5
	var stagger_ok: bool = em._resolve_boss_ranged_hit(boss, far_proj, players, 0.1) == "normal"

	# 4. phase2_roar never sets telegraph_color = crimson
	boss.stagger_timer = 0.0
	boss.phase2_triggered = false
	boss.apply_hit(boss.max_hp * 0.6, 0.0, Vector2.ZERO)
	var no_crimson_roar: bool = boss.state == "phase2_roar" and boss.telegraph_color != "crimson"

	_assert(
		orb_ttl_ok and orb_homed_ok and spike_ttl_ok and spike_hit_once_ok and spike_no_double_hit_ok and parry_ok and resist_ok and close_ok and stagger_ok and no_crimson_roar,
		"Boss homing orb, persistent ground spike, 60%% ranged parry/55%% resist, and no idle crimson roar"
	)


func _test_item_registry_templates_and_use_animations() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()

	var sw: Dictionary = dl.register_item({"id": "test_katana", "name": "Katana Teste", "template": "sword", "tier": 2, "damage": 22})
	var bow: Dictionary = dl.register_item({"id": "test_bow", "name": "Arco Teste", "template": "bow", "tier": 1, "damage": 16})
	var stf: Dictionary = dl.register_item({"id": "test_staff", "name": "Cajado Teste", "template": "staff", "tier": 2, "damage": 20})
	var pot: Dictionary = dl.register_item({"id": "test_pot", "name": "Poção Teste", "template": "potion_hp", "tier": 1, "heal": 60})
	var seal: Dictionary = dl.register_item({"id": "test_seal", "name": "Selo Teste", "template": "boss_seal", "tier": 2, "summon_boss": "boss_ironroot_warden"})

	var tpl_ok: bool = (
		str(sw.get("kind", "")) == "weapon" and str(sw.get("use_style", "")) == "swing" and str(sw.get("vfx", "")) == "slash" and str(sw.get("sfx", "")) == "swing"
		and str(bow.get("projectile_kind", "")) == "arrow" and str(bow.get("use_style", "")) == "bow_draw" and str(bow.get("sfx", "")) == "bow"
		and str(stf.get("projectile_kind", "")) == "spark_bolt" and str(stf.get("use_style", "")) == "cast_raise" and str(stf.get("sfx", "")) == "magic"
		and str(pot.get("kind", "")) == "consumable" and str(pot.get("use_style", "")) == "drink" and str(pot.get("vfx", "")) == "consume_heal" and int(pot.get("heal", 0)) == 60
		and str(seal.get("kind", "")) == "summon" and str(seal.get("use_style", "")) == "raise_channel" and str(seal.get("vfx", "")) == "relic_burst"
		and float(pot.get("use_duration", 0.0)) > 0.2 and not str(sw.get("description", "")).is_empty()
	)

	var ns: NetSession = NetSession.new()
	root.add_child(ns)
	ns.setup(dl)
	ns.start_solo(777, true)
	var lp: PlayerEntity = ns.get_local_player()
	lp.selected_slot = 5
	lp.inventory.set_slot(5, "minor_hp_potion", 1)
	lp.hp = lp.max_hp * 0.5
	ns.request_attack(lp.pos)
	var pot_anim_ok: bool = lp.attack_anim_timer > 0.0 and lp.last_used_item_id == "minor_hp_potion"

	lp.attack_anim_timer = 0.0
	lp.inventory.set_slot(5, "ironroot_core", 1)
	ns.request_attack(lp.pos)
	var core_anim_ok: bool = lp.attack_anim_timer > 0.0 and lp.last_used_item_id == "ironroot_core"
	ns.free()

	var sfx: SfxEngine = SfxEngine.new()
	root.add_child(sfx)
	sfx.setup(0.5)
	var sfx_ok: bool = (
		sfx.streams.has("bow") and sfx.streams.has("magic") and sfx.streams.has("dagger")
		and sfx.streams.has("heavy_swing") and sfx.streams.has("potion") and sfx.streams.has("relic")
	)
	sfx.free()

	_assert(
		tpl_ok and pot_anim_ok and core_anim_ok and sfx_ok,
		"ItemRegistry templates auto-fill weapon/usable metadata, trigger use anims (incl. last stack), and synthesize SFX"
	)


func _test_inventory_drag_drop_trash_and_right_click_split() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var ns: NetSession = NetSession.new()
	root.add_child(ns)
	ns.setup(dl)
	ns.start_solo(777, true)
	var lp: PlayerEntity = ns.get_local_player()
	var inv: Inventory = lp.inventory

	inv.set_slot(10, "wood_planks", 10)
	inv.set_slot(11, "torch", 5)

	# 1. Pick up stack and swap/replace onto another slot
	inv.cursor_left_click_slot(10, dl)
	var picked_ok: bool = str(inv.cursor_item["id"]) == "wood_planks" and int(inv.cursor_item["count"]) == 10 and int(inv.get_slot(10)["count"]) == 0
	inv.cursor_left_click_slot(11, dl)
	var swap_ok: bool = str(inv.get_slot(11)["id"]) == "wood_planks" and int(inv.get_slot(11)["count"]) == 10 and str(inv.cursor_item["id"]) == "torch" and int(inv.cursor_item["count"]) == 5
	inv.cursor_left_click_slot(10, dl)

	# 2. Right-click take-one repeatedly (1+ into hand)
	var r1: bool = inv.take_one_to_cursor(11, dl)
	var r2: bool = inv.take_one_to_cursor(11, dl)
	var r3: bool = inv.take_one_to_cursor(11, dl)
	var split_ok: bool = r1 and r2 and r3 and str(inv.cursor_item["id"]) == "wood_planks" and int(inv.cursor_item["count"]) == 3 and int(inv.get_slot(11)["count"]) == 7

	# 3. Trash slot overwrites previous trashed item (destroying it permanently)
	inv.click_trash_slot() # moves 3 wood_planks to trash
	var trash1_ok: bool = str(inv.trash_slot["id"]) == "wood_planks" and int(inv.trash_slot["count"]) == 3 and not inv.has_cursor_item()
	inv.trash_slot_item(10) # overwrites trash with 5 torches (wood_planks destroyed)
	var trash2_ok: bool = str(inv.trash_slot["id"]) == "torch" and int(inv.trash_slot["count"]) == 5 and int(inv.get_slot(10)["count"]) == 0
	# Recover torch from trash back to cursor and put in slot 10
	inv.click_trash_slot()
	var recover_ok: bool = str(inv.cursor_item["id"]) == "torch" and int(inv.cursor_item["count"]) == 5 and not inv.has_trash_item()

	# 4. Drop cursor outside inventory spawns physical drop of the full stack
	var drops_before: int = ns.drop_mgr.drops.size()
	ns.request_drop_cursor()
	var dropped_item_ok: bool = not inv.has_cursor_item() and ns.drop_mgr.drops.size() == drops_before + 1
	var last_drop_cnt: int = 0
	for d_val in ns.drop_mgr.drops.values():
		if str(d_val.item_id) == "torch":
			last_drop_cnt = int(d_val.count)
	dropped_item_ok = dropped_item_ok and last_drop_cnt == 5

	# 5. Closing inventory returns cursor stack safely
	inv.cursor_left_click_slot(11, dl) # holds 7 wood_planks
	ns.request_return_cursor()
	var return_ok: bool = not inv.has_cursor_item() and inv.count_item("wood_planks") >= 7

	ns.free()
	_assert(
		picked_ok and swap_ok and split_ok and trash1_ok and trash2_ok and recover_ok and dropped_item_ok and return_ok,
		"Inventory drag-drop swap, RMB 1+ split, recoverable/overwrite trash (Delete), drop cursor stack, and return on close"
	)


func _test_block_break_stages_and_crack_atlas() -> void:
	var names_ok: bool = WorldRenderer.BREAK_STAGE_NAMES == ["iniciando", "iniciando_medio", "meio", "quase_quebrando"]
	var stages_ok: bool = (
		WorldRenderer.get_break_stage(0.0) == -1
		and WorldRenderer.get_break_stage(0.10) == 0
		and WorldRenderer.get_break_stage(0.35) == 1
		and WorldRenderer.get_break_stage(0.60) == 2
		and WorldRenderer.get_break_stage(0.85) == 3
	)
	var tex: Texture2D = WorldRenderer._build_procedural_crack_atlas()
	var img: Image = tex.get_image() if tex != null else null
	var dims_ok: bool = tex != null and tex.get_width() == 64 and tex.get_height() == 16 and img != null
	var counts: Array[int] = [0, 0, 0, 0]
	if dims_ok:
		for st in range(4):
			for y in range(16):
				for x in range(16):
					if img.get_pixel(st * 16 + x, y).a > 0.1:
						counts[st] += 1
	var monotonic_ok: bool = counts[0] > 0 and counts[0] < counts[1] and counts[1] < counts[2] and counts[2] < counts[3]

	_assert(
		names_ok and stages_ok and dims_ok and monotonic_ok,
		"Block breaking displays 4 progressive pixel-art crack stages (iniciando, iniciando_medio, meio, quase_quebrando)"
	)


func _test_lote01_autotile_cracks_trees_parry() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()

	# 1. Organic 16-mask autotile atlases (dirt, stone, grass)
	var outline_col: Color = Color(0.078, 0.063, 0.125, 1.0)
	var autotile_ok: bool = true
	for entry in [
		{"path": "res://assets/tiles/dirt_variations.png", "preserve_top": false},
		{"path": "res://assets/tiles/stone_variations.png", "preserve_top": false},
		{"path": "res://assets/tiles/grass_variations.png", "preserve_top": false}
	]:
		var src_tex: Texture2D = ArtLoader.load_texture(str(entry["path"]))
		var baked: ImageTexture = ArtLoader.build_organic_autotile_atlas(src_tex, bool(entry["preserve_top"]))
		if baked == null or baked.get_width() != 256 or baked.get_height() != 64:
			autotile_ok = false
			continue
		var img: Image = baked.get_image()
		# Mask 15 (all 4 neighbors solid): bottom edge (y=15) must remain fully opaque (zero gaps)
		var m15_ox: int = 15 * 16
		for x in range(16):
			if img.get_pixel(m15_ox + x, 15).a < 0.99:
				autotile_ok = false
		# Mask 0 (all exposed): bottom edge must have #141020 outline pixels
		var found_outline: bool = false
		for x in range(2, 14):
			var c: Color = img.get_pixel(x, 15)
			if c.a > 0.9 and absf(c.r - outline_col.r) < 0.02 and absf(c.g - outline_col.g) < 0.02 and absf(c.b - outline_col.b) < 0.02:
				found_outline = true
				break
		if not found_outline:
			autotile_ok = false
		# Grass with topTransparent (mask 14: N exposed, E/S/W solid) must keep transparent top row (no solid #141020 line)
		if bool(entry["preserve_top"]):
			var m14_ox: int = 14 * 16
			var top_transparent_cnt: int = 0
			var top_outline_cnt: int = 0
			for x in range(16):
				var tc: Color = img.get_pixel(m14_ox + x, 0)
				if tc.a < 0.1:
					top_transparent_cnt += 1
				elif absf(tc.r - outline_col.r) < 0.02 and absf(tc.g - outline_col.g) < 0.02 and absf(tc.b - outline_col.b) < 0.02:
					top_outline_cnt += 1
			if top_transparent_cnt == 0 or top_outline_cnt >= 16:
				autotile_ok = false

	# Deterministic variations + cycling + SaveManager persistence
	var v_det_a: int = WorldGenerator.get_tile_variation(12, 34, 2026)
	var v_det_b: int = WorldGenerator.get_tile_variation(12, 34, 2026)
	var v_range_ok: bool = v_det_a == v_det_b and v_det_a >= 0 and v_det_a <= 3

	var ns: NetSession = NetSession.new()
	root.add_child(ns)
	ns.setup(dl)
	ns.start_solo(2026, true, "standard")
	var lp: PlayerEntity = ns.get_local_player()
	var c0: int = lp.cycle_place_variant()
	var c1: int = lp.cycle_place_variant()
	var c2: int = lp.cycle_place_variant()
	var c3: int = lp.cycle_place_variant()
	var cycle_ok: bool = c0 == 1 and c1 == 2 and c2 == 3 and c3 == 0

	var dirt_id: int = dl.get_block_id("dirt")
	ns.chunk_mgr.set_block_at(5, 1, dirt_id, true, 3)
	var tmp_dir: String = "res://tmp_test_saves"
	var saved: bool = SaveManager.save_game(ns, "lote01_test", tmp_dir)
	ns.stop_session()
	var loaded: bool = SaveManager.load_game(ns, "lote01_test", tmp_dir)
	var var_persisted: bool = saved and loaded and ns.chunk_mgr.get_variant_at(5, 1) == 3
	ns.stop_session()
	ns.queue_free()

	# Clean up temp save
	var abs_tmp: String = ProjectSettings.globalize_path(tmp_dir)
	var abs_file: String = ProjectSettings.globalize_path(SaveManager.get_save_path("lote01_test", tmp_dir))
	if FileAccess.file_exists(abs_file):
		DirAccess.remove_absolute(abs_file)
	if DirAccess.dir_exists_absolute(abs_tmp):
		DirAccess.remove_absolute(abs_tmp)

	# 2-4. WorldRenderer asset loading (cracks, modular trees, parry sheet, parry spark)
	var wr: WorldRenderer = WorldRenderer.new()
	wr.setup(dl)
	var assets_ok: bool = (
		wr._crack_tex != null and wr._crack_tex.get_width() == 64 and wr._crack_tex.get_height() == 16
		and wr._tree_trunks_tex != null and wr._tree_trunks_tex.get_width() == 96 and wr._tree_trunks_tex.get_height() == 32
		and wr._tree_crowns_tex != null and wr._tree_crowns_tex.get_width() == 256 and wr._tree_crowns_tex.get_height() == 64
		and wr._viajante_parry_tex != null and wr._viajante_parry_tex.get_width() == 320 and wr._viajante_parry_tex.get_height() == 64
		and wr._vfx_sheets.has("parry_spark")
		and (wr._vfx_sheets["parry_spark"]["tex"] as Texture2D).get_width() == 128
		and (wr._vfx_sheets["parry_spark"]["tex"] as Texture2D).get_height() == 32
		and wr._autotile_source_by_block_id.size() >= 3
		and wr._wall_source_by_block_id.size() == 2
		and wr.tree_overlay != null
	)
	var wall_src_tex: Texture2D = ArtLoader.load_texture("res://assets/tiles/dirt_variations.png")
	var wall_atlas: ImageTexture = ArtLoader.build_wall_variation_atlas(wall_src_tex)
	var wall_atlas_ok: bool = wall_atlas != null and wall_atlas.get_width() == 64 and wall_atlas.get_height() == 32
	if wall_atlas_ok:
		var wimg: Image = wall_atlas.get_image()
		for x in range(16):
			if wimg.get_pixel(x, 0).a < 0.99:
				wall_atlas_ok = false
			if wimg.get_pixel(x, 16).a > 0.01 or wimg.get_pixel(x, 17).a > 0.01:
				wall_atlas_ok = false
			if wimg.get_pixel(x, 18).a < 0.99:
				wall_atlas_ok = false
	assets_ok = assets_ok and wall_atlas_ok
	wr.free()

	# 4b. Successful parry spawns parry_spark in death_effects
	var em: EnemyManager = EnemyManager.new()
	var test_pl: PlayerEntity = PlayerEntity.new()
	test_pl.pos = Vector2(0.0, 0.0)
	test_pl.facing = 1
	test_pl.parry_window = PlayerEntity.PARRY_DURATION
	var boss: EnemyEntity = EnemyEntity.new()
	boss.is_boss = true
	boss.pos = Vector2(20.0, 0.0)
	var evs: Array[String] = []
	em._boss_hit_box(boss, Vector2(0.0, 0.0), Vector2(40.0, 40.0), 20.0, true, {1: test_pl}, evs)
	var spark_ok: bool = false
	for fx in em.death_effects:
		if str(fx.get("kind", "")) == "parry_spark":
			spark_ok = true
			break

	_assert(
		autotile_ok and v_range_ok and cycle_ok and var_persisted and assets_ok and spark_ok,
		"Lote 01: organic 16-mask autotile + variant persistence, crack sheet, modular trees, parry sheet & spark"
	)


func _test_lote02_parallax_stations_slime_and_perf() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()

	var wr: WorldRenderer = WorldRenderer.new()
	wr.setup(dl)

	var bg_ok: bool = wr._bg_surface_tex != null and wr._bg_surface_tex.get_width() == 480 and wr._bg_surface_tex.get_height() == 270
	var stations_ok: bool = (
		wr._stations_tex != null and wr._stations_tex.get_width() == 96 and wr._stations_tex.get_height() == 32
		and wr._station_src_by_block_id.size() == 3
		and wr._station_src_by_block_id.has(dl.get_block_id("workbench"))
		and wr._station_src_by_block_id.has(dl.get_block_id("furnace"))
		and wr._station_src_by_block_id.has(dl.get_block_id("wood_chest"))
	)
	var sl_anims: Dictionary = wr._slime_meta.get("animations", {})
	var slime_ok: bool = (
		wr._slime_tex != null and wr._slime_tex.get_width() == 128 and wr._slime_tex.get_height() == 32
		and sl_anims.has("idle") and sl_anims.has("squash") and sl_anims.has("hop") and sl_anims.has("zap")
	)

	var cm: ChunkManager = ChunkManager.new(2026, dl, true)
	var ch: Chunk = cm.get_or_create_chunk(Vector2i(0, 0))
	var v_before: int = ch.light_version
	var wb_id: int = dl.get_block_id("workbench")
	cm.set_block_at(4, 1, wb_id, true)
	var v_after: int = ch.light_version
	var ver_ok: bool = v_after > v_before

	wr.sync_world(cm, {}, {}, {}, [], [], [], Vector2(64.0, 16.0), Vector2i.ZERO, false)
	var cache_ok: bool = false
	if wr._chunk_light_cache.has(Vector2i(0, 0)) and wr._chunk_prop_cache.has(Vector2i(0, 0)):
		var l_tex: Texture2D = wr._chunk_light_cache[Vector2i(0, 0)]["tex"] as Texture2D
		var p_stations: Array = wr._chunk_prop_cache[Vector2i(0, 0)]["stations"]
		cache_ok = l_tex != null and l_tex.get_width() == 32 and l_tex.get_height() == 32 and p_stations.size() == 1

	wr.free()
	_assert(
		bg_ok and stations_ok and slime_ok and ver_ok and cache_ok,
		"Lote 02: parallax bg, surface stations 32x32, slime voltaic anim sheet & chunk light/prop caching"
	)


func _test_terraria_viewport_culling_and_mp_spawn() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()
	var cm: ChunkManager = ChunkManager.new(2026, dl, true)
	cm.get_or_create_chunk(Vector2i(0, 0))
	cm.get_or_create_chunk(Vector2i(10, 0))

	var wr: WorldRenderer = WorldRenderer.new()
	wr.setup(dl)
	# Sync only near chunk (0, 0) -> distant multiplayer chunk (10, 0) must NOT be rendered/cached
	var local_view: Rect2 = Rect2(Vector2(-120.0, -80.0), Vector2(400.0, 240.0))
	wr.sync_world(cm, {}, {}, {}, [], [], [], Vector2(80.0, 40.0), Vector2i.ZERO, false, true, [], [], {}, [], [], {}, [], local_view)
	var culled_ok: bool = (
		wr._rendered_chunks.has(Vector2i(0, 0))
		and not wr._rendered_chunks.has(Vector2i(10, 0))
		and wr._chunk_light_cache.has(Vector2i(0, 0))
		and not wr._chunk_light_cache.has(Vector2i(10, 0))
		and not wr._chunk_prop_cache.has(Vector2i(10, 0))
	)

	# Move viewport to chunk (10, 0) -> chunk (0, 0) must be evicted from render/light/prop caches
	var far_x: float = 10.0 * float(Chunk.SIZE * 16) + 128.0
	var far_view: Rect2 = Rect2(Vector2(far_x - 200.0, -80.0), Vector2(400.0, 240.0))
	wr.sync_world(cm, {}, {}, {}, [], [], [], Vector2(far_x, 40.0), Vector2i.ZERO, false, true, [], [], {}, [], [], {}, [], far_view)
	var evicted_ok: bool = (
		wr._rendered_chunks.has(Vector2i(10, 0))
		and not wr._rendered_chunks.has(Vector2i(0, 0))
		and not wr._chunk_light_cache.has(Vector2i(0, 0))
		and not wr._chunk_prop_cache.has(Vector2i(0, 0))
	)
	wr.free()

	# Multiplayer offscreen spawn guard + despawn distance
	var em: EnemyManager = EnemyManager.new()
	var p1: PlayerEntity = PlayerEntity.new()
	p1.peer_id = 1
	p1.pos = Vector2(0.0, 0.0)
	var p2: PlayerEntity = PlayerEntity.new()
	p2.peer_id = 2
	p2.pos = Vector2(1000.0, 0.0)
	var mp_players: Dictionary = {1: p1, 2: p2}
	var spawn_blocked_p2: bool = not em._is_offscreen_for_all(Vector2(900.0, 0.0), mp_players)
	var spawn_allowed_mid: bool = em._is_offscreen_for_all(Vector2(500.0, 0.0), mp_players)

	var far_enemy: EnemyEntity = em.spawn_enemy("slime_voltaic", Vector2(p2.pos.x + EnemyManager.DESPAWN_DIST_PX + 100.0, 0.0), 2)
	em.step(0.016, cm, mp_players, null, null, dl, true)
	var despawn_ok: bool = not em.enemies.has(far_enemy.id)

	_assert(
		culled_ok and evicted_ok and spawn_blocked_p2 and spawn_allowed_mid and despawn_ok,
		"Terraria-style viewport culling, distant chunk eviction & multiplayer offscreen spawn/despawn"
	)


func _test_persistent_mining_entity_lighting_and_buff_hud() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()

	# 1. Persistent multi-block breaking + TTL + silent pickaxe-on-wall
	var ns: NetSession = NetSession.new()
	root.add_child(ns)
	ns.setup(dl)
	ns.start_solo(2026, true, "standard")
	var lp: PlayerEntity = ns.get_local_player()
	var stone_id: int = dl.get_block_id("stone")
	var tx_a: int = floori(lp.pos.x / 16.0) + 1
	var tx_b: int = tx_a + 1
	var ty: int = floori(lp.pos.y / 16.0)
	ns.chunk_mgr.set_block_at(tx_a, ty, stone_id, true)
	ns.chunk_mgr.set_block_at(tx_b, ty, stone_id, true)
	lp.inventory.set_slot(0, "wood_pickaxe", 1)
	lp.selected_slot = 0

	ns.request_mine_tile(tx_a, ty)
	ns.request_mine_tile(tx_b, ty)
	var multi_ok: bool = ns.block_damage.has(Vector2i(tx_a, ty)) and ns.block_damage.has(Vector2i(tx_b, ty)) and ns.get_damaged_blocks().size() == 2

	# Decay expires damage after BLOCK_DAMAGE_TTL
	ns._step_block_damage(NetSession.BLOCK_DAMAGE_TTL + 0.5)
	var ttl_ok: bool = ns.block_damage.is_empty()

	# Silent pickaxe on wall (no feedback emitted)
	var got_wall_msg: Array[bool] = [false]
	ns.feedback_message.connect(func(_m: String) -> void: got_wall_msg[0] = true)
	ns.chunk_mgr.set_block_at(tx_a, ty, 0, true)
	ns.chunk_mgr.set_wall_at(tx_a, ty, dl.get_block_id("wood_wall"), true)
	ns.request_mine_tile(tx_a, ty)
	var silent_wall_ok: bool = not got_wall_msg[0] and ns.chunk_mgr.get_wall_at(tx_a, ty) == dl.get_block_id("wood_wall")

	# 2. Nighttime grass top darkening + entity light sampling
	var wr: WorldRenderer = WorldRenderer.new()
	wr.setup(dl)
	ns.chunk_mgr.update_ambient_sky(Color(0.10, 0.12, 0.22, 1.0))
	var ch: Chunk = ns.chunk_mgr.get_or_create_chunk(Vector2i(0, 0))
	wr._chunk_mgr = ns.chunk_mgr
	wr._sync_chunk_light_cache(ch, true)
	var surf_y: int = ns.chunk_mgr.world_gen.get_surface_y(0)
	var g_entry: Dictionary = wr._chunk_light_cache.get(Vector2i(0, 0), {})
	var g_img: Image = g_entry.get("img", null) as Image
	var night_grass_ok: bool = g_img != null and g_img.get_pixel(0, surf_y).r < 0.35

	var eo: Node2D = wr.entity_overlay
	eo.chunk_mgr = ns.chunk_mgr
	var ent_lit: Color = eo._sample_light_at(Vector2(8.0, float((surf_y - 1) * 16)))
	var ent_lit_ok: bool = ent_lit.r < 0.50 and ent_lit.r >= 0.20
	wr.free()

	# 3. Buff bar shows icons + tooltips below bars
	var sm: SettingsManager = SettingsManager.new()
	var cs: CosmeticStore = CosmeticStore.new()
	var hud: HudBuilder = HudBuilder.new()
	root.add_child(hud)
	hud.setup(sm, cs)
	lp.bard_buff_timer = 5.0
	lp.stealth_timer = 3.0
	hud.update_hud(lp, dl, ns.chunk_mgr, ns.day_night, null, ns.base_mgr, 1, 60)
	var buff_nodes: Array[Node] = hud.buff_bar_row.get_children()
	var buff_ok: bool = (
		buff_nodes.size() == 2
		and (buff_nodes[0] as Control).tooltip_text.find("Acorde Voltaico") >= 0
		and (buff_nodes[1] as Control).tooltip_text.find("Furtividade") >= 0
	)
	hud.queue_free()
	ns.stop_session()
	ns.queue_free()

	_assert(
		multi_ok and ttl_ok and silent_wall_ok and night_grass_ok and ent_lit_ok and buff_ok,
		"Persistent multi-block mining, night grass/entity lighting, silent wall hammer msg & HUD buff bar"
	)


func _test_lote03_underground_autotile_wraith_and_hitbox() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()

	var hitbox_ok: bool = is_equal_approx(PlayerEntity.WIDTH, 18.0) and is_equal_approx(PlayerEntity.HALF_W, 9.0)

	var wr: WorldRenderer = WorldRenderer.new()
	wr.setup(dl)
	var autotiles_ok: bool = (
		wr._autotile_source_by_block_id.size() >= 7
		and wr._autotile_source_by_block_id.has(dl.get_block_id("deepstone"))
		and wr._autotile_source_by_block_id.has(dl.get_block_id("copper_ore"))
		and wr._autotile_source_by_block_id.has(dl.get_block_id("iron_ore"))
		and wr._autotile_source_by_block_id.has(dl.get_block_id("neo_crystal"))
	)
	var wr_anims: Dictionary = wr._wraith_meta.get("animations", {})
	var wraith_ok: bool = (
		wr._wraith_tex != null and wr._wraith_tex.get_width() == 192 and wr._wraith_tex.get_height() == 48
		and wr_anims.has("float") and wr_anims.has("drift") and wr_anims.has("attack") and wr_anims.has("hurt")
	)
	var trunk_ok: bool = int(wr._tree_trunks_meta.get("trunkWidthPx", 0)) == 10
	wr.free()

	_assert(
		hitbox_ok and autotiles_ok and wraith_ok and trunk_ok,
		"Lote 03: player 18x46 pixel hitbox, underground 4x1 autotiles, cavern wraith anims & trunk fit"
	)


func _test_lote04_and_lote05_icons_walls_buffs_solid_grass() -> void:
	var dl: DataLoader = DataLoader.new()
	dl.load_all()

	var wr: WorldRenderer = WorldRenderer.new()
	wr.setup(dl)

	# Lote 04 #1: 12 dedicated 24x24 resource/drop icons
	var expected_icons: Array[String] = [
		"dirt", "stone", "wood_planks", "wood_log", "deepstone",
		"copper_ore", "iron_ore", "neo_crystal", "copper_bar",
		"iron_bar", "minor_hp_potion", "energy_elixir"
	]
	var icons_ok: bool = true
	var sm: SettingsManager = SettingsManager.new()
	var cs: CosmeticStore = CosmeticStore.new()
	var hud: HudBuilder = HudBuilder.new()
	root.add_child(hud)
	hud.setup(sm, cs)
	for iid in expected_icons:
		if not wr._item_icons.has(iid):
			icons_ok = false
			continue
		var wt: Texture2D = wr._item_icons[iid] as Texture2D
		if wt == null or wt.get_width() != 24 or wt.get_height() != 24:
			icons_ok = false
		if dl.items_by_id.has(iid):
			var ht: Texture2D = hud._get_item_icon(iid, dl)
			if ht == null or ht.get_width() != 24 or ht.get_height() != 24:
				icons_ok = false

	# Lote 04 #2: dedicated 64x16 dirt_wall / stone_wall variations
	var dw: Texture2D = wr._wall_atlases.get("dirt_wall", null) as Texture2D
	var sw: Texture2D = wr._wall_atlases.get("stone_wall", null) as Texture2D
	var walls_ok: bool = (
		dw != null and dw.get_width() == 64 and dw.get_height() == 16
		and sw != null and sw.get_width() == 64 and sw.get_height() == 16
		and wr._wall_source_by_block_id.size() == 2
	)

	# Lote 04 #3: dedicated 24x24 buff icons
	var bb: Texture2D = hud._buff_icons.get("bard", null) as Texture2D
	var bs: Texture2D = hud._buff_icons.get("stealth", null) as Texture2D
	var buffs_ok: bool = (
		bb != null and bb.get_width() == 24 and bb.get_height() == 24
		and bs != null and bs.get_width() == 24 and bs.get_height() == 24
	)

	# Lote 05 #1: solid 16x16 grass_variations + procedural grass tufts in wy - 1
	var gtex: Texture2D = ArtLoader.load_texture("res://assets/tiles/grass_variations.png")
	var gimg: Image = gtex.get_image() if gtex != null else null
	var solid_grass_ok: bool = gimg != null and gimg.get_width() == 64 and gimg.get_height() == 16
	if solid_grass_ok:
		for x in range(64):
			if gimg.get_pixel(x, 0).a < 0.99:
				solid_grass_ok = false
				break
	var cm: ChunkManager = ChunkManager.new(2026, dl, true)
	cm.get_or_create_chunk(Vector2i(0, 0))
	wr.sync_world(cm, {}, {}, {}, [], [], [], Vector2(64.0, 16.0), Vector2i.ZERO, false)
	var tufts_ok: bool = (
		wr._grass_tufts_tex != null and wr._grass_tufts_tex.get_width() == 64 and wr._grass_tufts_tex.get_height() == 8
		and wr._chunk_prop_cache.has(Vector2i(0, 0))
		and not (wr._chunk_prop_cache[Vector2i(0, 0)].get("tufts", []) as Array).is_empty()
	)

	hud.queue_free()
	wr.free()

	_assert(
		icons_ok and walls_ok and buffs_ok and solid_grass_ok and tufts_ok,
		"Lote 04 & 05: 12 24x24 icons, dedicated wall variations, buff icons, solid grass & tufts"
	)
