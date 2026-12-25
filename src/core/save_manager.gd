class_name SaveManager
extends RefCounted

## JSON persistence for worlds (seed, time_of_day, block deltas) and players in user://worlds/.


static func get_save_path(world_name: String = "world_1", base_dir: String = "user://worlds") -> String:
	var dir_path: String = base_dir
	if not dir_path.ends_with("/"):
		dir_path += "/"
	return dir_path + world_name + ".json"


static func has_save(world_name: String = "world_1", base_dir: String = "user://worlds") -> bool:
	var p: String = get_save_path(world_name, base_dir)
	if FileAccess.file_exists(p):
		return true
	return FileAccess.file_exists(ProjectSettings.globalize_path(p))


static func save_game(net_session: NetSession, world_name: String = "world_1", base_dir: String = "user://worlds") -> bool:
	if net_session == null or not net_session.is_active or net_session.chunk_mgr == null:
		return false

	var abs_dir: String = ProjectSettings.globalize_path(base_dir)
	var mk_err: Error = DirAccess.make_dir_recursive_absolute(abs_dir)
	if mk_err != OK:
		push_error("SaveManager: failed to create dir %s (err=%d)" % [abs_dir, mk_err])
		return false

	var players_arr: Array = []
	for pid_val in net_session.players.keys():
		var pl: PlayerEntity = net_session.players[pid_val] as PlayerEntity
		players_arr.append({
			"peer_id": pl.peer_id,
			"name": pl.display_name,
			"x": pl.pos.x,
			"y": pl.pos.y,
			"hp": pl.hp,
			"stamina": pl.stamina,
			"energy": pl.energy,
			"attributes": pl.attributes.duplicate(true),
			"core_points": pl.core_points,
			"selected_slot": pl.selected_slot,
			"defeated_bosses": pl.defeated_bosses.duplicate(),
			"equipment": pl.equipment.duplicate(true),
			"inventory": pl.inventory.to_array()
		})

	var payload: Dictionary = {
		"version": 1,
		"seed": net_session.world_seed,
		"flat_world": net_session.chunk_mgr.flat_world,
		"world_type": net_session.world_type,
		"time_of_day": net_session.day_night.time_of_day if net_session.day_night != null else 0.333,
		"deltas": net_session.chunk_mgr.serialize_deltas_for("planet") if net_session.chunk_mgr.is_experimental() else net_session.chunk_mgr.serialize_deltas(),
		"base": net_session.base_mgr.to_save_dict() if net_session.base_mgr != null else {},
		"players": players_arr
	}
	if net_session.chunk_mgr.is_experimental():
		payload["world_mode"] = "experimental"
		payload["world_size"] = net_session.chunk_mgr.size_id
		payload["active_body"] = net_session.chunk_mgr.active_body
		payload["orbital_time"] = net_session.chunk_mgr.orbital_state.orbital_time if net_session.chunk_mgr.orbital_state != null else 0.0
		payload["moon_deltas"] = net_session.chunk_mgr.serialize_deltas_for("moon")
		if net_session.rocket != null:
			payload["rocket"] = net_session.rocket.to_save_dict()
		if net_session.exploration_map != null:
			payload["exploration_map"] = net_session.exploration_map.to_save_dict()
		payload["populated_structure_chests"] = net_session.chunk_mgr.populated_structure_chests.keys()

	var save_path: String = ProjectSettings.globalize_path(get_save_path(world_name, base_dir))
	var f: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		push_error("SaveManager: cannot write %s" % save_path)
		return false
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return true


static func load_game(net_session: NetSession, world_name: String = "world_1", base_dir: String = "user://worlds") -> bool:
	if net_session == null:
		return false
	var path: String = get_save_path(world_name, base_dir)
	if not FileAccess.file_exists(path):
		path = ProjectSettings.globalize_path(path)
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var text: String = f.get_as_text()
	f.close()

	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var payload: Dictionary = parsed
	var seed_val: int = int(payload.get("seed", 2026))
	var flat_val: bool = bool(payload.get("flat_world", false))
	var wt_val: String = str(payload.get("world_type", "standard"))
	var mode_val: String = str(payload.get("world_mode", "legacy"))
	var size_val: String = str(payload.get("world_size", "")) if mode_val == "experimental" else ""
	net_session.start_solo(seed_val, flat_val, wt_val, size_val)
	net_session.save_slot_name = world_name

	if net_session.day_night != null:
		net_session.day_night.time_of_day = float(payload.get("time_of_day", 0.333))
		net_session.chunk_mgr.update_ambient_sky(net_session.day_night.get_ambient_sky_light())

	var deltas: Variant = payload.get("deltas", {})
	if typeof(deltas) == TYPE_DICTIONARY:
		if net_session.chunk_mgr.is_experimental():
			net_session.chunk_mgr.apply_deltas_for("planet", deltas)
		else:
			net_session.chunk_mgr.apply_deltas(deltas)

	if net_session.chunk_mgr.is_experimental():
		var moon_deltas: Variant = payload.get("moon_deltas", {})
		if typeof(moon_deltas) == TYPE_DICTIONARY:
			net_session.chunk_mgr.apply_deltas_for("moon", moon_deltas)
		if net_session.chunk_mgr.orbital_state != null:
			net_session.chunk_mgr.orbital_state.orbital_time = float(payload.get("orbital_time", 0.0))
		net_session.chunk_mgr.switch_active_body(str(payload.get("active_body", "planet")))
		var r_data: Variant = payload.get("rocket", {})
		if net_session.rocket != null and typeof(r_data) == TYPE_DICTIONARY and not (r_data as Dictionary).is_empty():
			net_session.rocket.from_save_dict(r_data)
		var em_data: Variant = payload.get("exploration_map", {})
		if net_session.exploration_map != null and typeof(em_data) == TYPE_DICTIONARY:
			net_session.exploration_map.from_save_dict(em_data)
		var psc_data: Variant = payload.get("populated_structure_chests", [])
		if typeof(psc_data) == TYPE_ARRAY:
			net_session.chunk_mgr.populated_structure_chests.clear()
			for pk in psc_data:
				net_session.chunk_mgr.populated_structure_chests[str(pk)] = true

	var base_data: Variant = payload.get("base", {})
	if net_session.base_mgr != null and typeof(base_data) == TYPE_DICTIONARY:
		net_session.base_mgr.from_save_dict(base_data)

	var players_arr: Variant = payload.get("players", [])
	if typeof(players_arr) == TYPE_ARRAY and not (players_arr as Array).is_empty():
		var p_data: Dictionary = (players_arr as Array)[0]
		var lp: PlayerEntity = net_session.get_local_player()
		if lp != null:
			lp.display_name = str(p_data.get("name", lp.display_name))
			lp.pos = Vector2(float(p_data.get("x", lp.pos.x)), float(p_data.get("y", lp.pos.y)))
			var attrs: Variant = p_data.get("attributes", {})
			if typeof(attrs) == TYPE_DICTIONARY:
				for k in attrs.keys():
					lp.attributes[str(k)] = int(attrs[k])
			lp.core_points = int(p_data.get("core_points", 0))
			var eq_d: Variant = p_data.get("equipment", {})
			if typeof(eq_d) == TYPE_DICTIONARY:
				for k in ["head", "body", "legs", "acc_1", "acc_2", "acc_3", "acc_4", "acc_5"]:
					lp.equipment[k] = str((eq_d as Dictionary).get(k, ""))
			lp.recalc_stats(net_session.data_loader)
			lp.hp = clampf(float(p_data.get("hp", lp.max_hp)), 1.0, lp.max_hp)
			lp.stamina = clampf(float(p_data.get("stamina", lp.max_stamina)), 0.0, lp.max_stamina)
			lp.energy = clampf(float(p_data.get("energy", lp.max_energy)), 0.0, lp.max_energy)
			lp.selected_slot = clampi(int(p_data.get("selected_slot", 0)), 0, Inventory.HOTBAR_SIZE - 1)
			lp.defeated_bosses.clear()
			for b_val in p_data.get("defeated_bosses", []):
				lp.defeated_bosses.append(str(b_val))
			var inv_arr: Variant = p_data.get("inventory", [])
			if typeof(inv_arr) == TYPE_ARRAY:
				lp.inventory.from_array(inv_arr)
			net_session.chunk_mgr.ensure_chunks_around(lp.pos, 2)

	return true
