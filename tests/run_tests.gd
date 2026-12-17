extends SceneTree

## Headless test suite for Neodeep Marco 1B.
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

	if _failures.is_empty():
		print("ALL 16 TESTS PASSED")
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

	_assert(
		ok and ref_ok and dl.blocks_by_id.size() >= 20 and dl.items_by_id.size() >= 25 and dl.recipes.size() >= 15 and dl.classes.size() == 9 and dl.bosses.size() == 4,
		"DataLoader loads 6 JSON files (20+ blocks, 25+ items, 15+ recipes, valid refs)"
	)


func _test_art_loader() -> void:
	var ts: Texture2D = ArtLoader.load_texture("res://assets/tileset.png")
	var pl: Texture2D = ArtLoader.load_texture("res://assets/player.png")
	var it: Texture2D = ArtLoader.load_texture("res://assets/items.png")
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
	_assert(
		ts != null and ts.get_width() == 128 and ts.get_height() == 64 and pl != null and pl.get_width() == 64 and pl.get_height() == 24 and it != null and it.get_width() == 128 and it.get_height() == 64 and vj != null and vj.get_width() == 480 and vj.get_height() == 256 and vj_meta_ok,
		"ArtLoader loads tileset.png, player.png, items.png, and Viajante 3-block spritesheet (480x256 + JSON)"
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

	# Terraria-like 3-tile tunnel clearance: blocked in 2-tile (32px) tunnel, passes in 3-tile (48px) tunnel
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

	# Clear area and place iron_ore (hardness 3) and copper_ore (hardness 2) within reach
	var iron_tx: int = ptx + 2
	var copper_tx: int = ptx + 3
	var target_ty: int = pty
	ns.chunk_mgr.set_block_at(iron_tx, target_ty, dl.get_block_id("iron_ore"), false)
	ns.chunk_mgr.set_block_at(copper_tx, target_ty, dl.get_block_id("copper_ore"), false)

	# Selected slot 0 has wood_pickaxe (power 2): iron_ore must NOT break, copper_ore MUST break & spawn drop
	lp.selected_slot = 0
	ns.request_mine_tile(iron_tx, target_ty)
	var iron_blocked: bool = ns.chunk_mgr.get_block_at(iron_tx, target_ty) == dl.get_block_id("iron_ore")

	ns.request_mine_tile(copper_tx, target_ty)
	var copper_mined: bool = ns.chunk_mgr.get_block_at(copper_tx, target_ty) == 0 and ns.drop_mgr.drops.size() == 1

	# Placing from slot 3 (wood_planks x10) must consume 1 item
	lp.selected_slot = 3
	var before_planks: int = lp.inventory.count_item("wood_planks")
	ns.request_place_tile(copper_tx, target_ty, 3)
	var placed_consumed: bool = ns.chunk_mgr.get_block_at(copper_tx, target_ty) == dl.get_block_id("wood_planks") and lp.inventory.count_item("wood_planks") == before_planks - 1

	ns.stop_session()
	ns.queue_free()
	_assert(iron_blocked and copper_mined and placed_consumed, "NetSession enforces tool_power, spawns drops, and consumes placed blocks")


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

	# Defeat -> Core points + drops
	boss.apply_hit(2000.0, 0.0, Vector2.ZERO)
	var evs: Array[String] = em.step(1.0 / 60.0, cm, players, dm, dn, dl, true)
	var defeated_ok: bool = em.get_active_boss() == null and p.core_points == 2 and ("boss_ironroot_warden" in p.defeated_bosses) and dm.drops.size() >= 2 and not evs.is_empty()

	_assert(spawned_ok and staggered_ok and phase2_ok and defeated_ok, "Boss 01 Vigia da Raiz Ferrea transitions Stagger -> Phase 2 -> Core reward")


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
