class_name StructureGenerator
extends RefCounted

## Deterministic procedural structure stamping (surface ruins, abandoned mines,
## underground temples, lunar wreckage) that wraps seamlessly across chunk borders
## and never overlaps spawn.

const SPAWN_CLEAR_RADIUS: int = 80
const RUIN_CELL_W: int = 220
const MINE_CELL_W: int = 180
const TEMPLE_CELL_W: int = 260
const LUNAR_CELL_W: int = 180


static func _hash_int(a: int, b: int) -> int:
	var h: int = (a * 374761393) ^ (b * 668265263)
	h = ((h ^ (h >> 13)) * 1274126177)
	return h ^ (h >> 16)


static func stamp_chunk(chunk: Chunk, base_wx: int, base_wy: int, gen: ExperimentalWorldGenerator) -> Array[Dictionary]:
	var chests: Array[Dictionary] = []
	if gen == null or gen.topology == null or gen.data_loader == null:
		return chests

	if gen.body_id == "moon":
		_stamp_lunar_wreckage(chunk, base_wx, base_wy, gen, chests)
		return chests

	_stamp_surface_ruins(chunk, base_wx, base_wy, gen, chests)
	_stamp_abandoned_mines(chunk, base_wx, base_wy, gen, chests)
	_stamp_underground_temples(chunk, base_wx, base_wy, gen, chests)
	return chests


static func _put_block(chunk: Chunk, base_wx: int, base_wy: int, wx: int, wy: int, bid: int, gen: ExperimentalWorldGenerator) -> void:
	var lx: int = gen.topology.shortest_tile_dx(base_wx, wx)
	var ly: int = wy - base_wy
	if lx >= 0 and lx < Chunk.SIZE and ly >= 0 and ly < Chunk.SIZE:
		chunk.set_block(lx, ly, bid)


static func _put_wall(chunk: Chunk, base_wx: int, base_wy: int, wx: int, wy: int, wid: int, gen: ExperimentalWorldGenerator) -> void:
	var lx: int = gen.topology.shortest_tile_dx(base_wx, wx)
	var ly: int = wy - base_wy
	if lx >= 0 and lx < Chunk.SIZE and ly >= 0 and ly < Chunk.SIZE:
		chunk.set_wall(lx, ly, wid)


static func _cell_range(base_wx: int, cell_w: int, topo: WorldTopology) -> Array[int]:
	var cells: Array[int] = []
	var seen: Dictionary = {}
	for raw_wx in [base_wx - 16, base_wx + Chunk.SIZE + 16]:
		var cr: int = floori(float(raw_wx) / float(cell_w))
		var c_count: int = maxi(1, topo.width_tiles / cell_w) if topo.wrap_x else 0
		var c_idx: int = posmod(cr, c_count) if (topo.wrap_x and c_count > 0) else cr
		if not seen.has(c_idx):
			seen[c_idx] = true
			cells.append(c_idx)
	return cells


static func _stamp_surface_ruins(chunk: Chunk, base_wx: int, base_wy: int, gen: ExperimentalWorldGenerator, chests: Array[Dictionary]) -> void:
	if base_wy > 32 or base_wy + Chunk.SIZE < -32:
		return
	var topo: WorldTopology = gen.topology
	var id_air: int = 0
	var id_brick: int = gen.data_loader.get_block_id("stone_brick")
	var id_sandstone: int = gen.data_loader.get_block_id("sandstone")
	var id_ice: int = gen.data_loader.get_block_id("ice")
	var id_torch: int = gen.data_loader.get_block_id("torch")
	var id_chest: int = gen.data_loader.get_block_id("wood_chest")
	var id_wall: int = gen.data_loader.get_block_id("stone_wall")

	for c_idx in _cell_range(base_wx, RUIN_CELL_W, topo):
		var h: int = _hash_int(c_idx, gen.seed_value + 8111)
		if (abs(h) % 100) >= 45:
			continue
		var cx: int = topo.wrap_tile_x(c_idx * RUIN_CELL_W + 40 + (abs(h >> 4) % (RUIN_CELL_W - 80)))
		if abs(topo.shortest_tile_dx(0, cx)) <= SPAWN_CLEAR_RADIUS:
			continue
		var sy: int = gen.get_surface_y(cx)
		if sy + 2 < base_wy or sy - 8 >= base_wy + Chunk.SIZE:
			continue
		var fam: String = gen.biome_ctx.get_surface_family(cx)
		var mat: int = id_brick
		if fam == "desert":
			mat = id_sandstone
		elif fam == "snow":
			mat = id_ice
		# Floor (-4..4) + cleared interior + weathered pillars + broken arch + chest + 2 torches
		for dx in range(-4, 5):
			var wx: int = topo.wrap_tile_x(cx + dx)
			_put_block(chunk, base_wx, base_wy, wx, sy, mat, gen)
			_put_block(chunk, base_wx, base_wy, wx, sy + 1, mat, gen)
			for dy in range(-5, 0):
				_put_block(chunk, base_wx, base_wy, wx, sy + dy, id_air, gen)
				if abs(dx) <= 3 and dy >= -4:
					_put_wall(chunk, base_wx, base_wy, wx, sy + dy, id_wall, gen)
		for dy in range(-4, 0):
			_put_block(chunk, base_wx, base_wy, topo.wrap_tile_x(cx - 4), sy + dy, mat, gen)
			if dy >= -3:
				_put_block(chunk, base_wx, base_wy, topo.wrap_tile_x(cx + 4), sy + dy, mat, gen)
		for dx in [-4, -3, -2, 0, 1, 2]:
			_put_block(chunk, base_wx, base_wy, topo.wrap_tile_x(cx + dx), sy - 5, mat, gen)
		_put_block(chunk, base_wx, base_wy, topo.wrap_tile_x(cx - 2), sy - 1, id_torch, gen)
		_put_block(chunk, base_wx, base_wy, topo.wrap_tile_x(cx + 2), sy - 1, id_torch, gen)
		_put_block(chunk, base_wx, base_wy, cx, sy - 1, id_chest, gen)
		if topo.shortest_tile_dx(base_wx, cx) >= 0 and topo.shortest_tile_dx(base_wx, cx) < Chunk.SIZE and (sy - 1) >= base_wy and (sy - 1) < base_wy + Chunk.SIZE:
			chests.append({"wx": cx, "wy": sy - 1, "tier": "ruin", "body": "planet"})


static func _stamp_abandoned_mines(chunk: Chunk, base_wx: int, base_wy: int, gen: ExperimentalWorldGenerator, chests: Array[Dictionary]) -> void:
	if base_wy > 100 or base_wy + Chunk.SIZE < 18:
		return
	var topo: WorldTopology = gen.topology
	var id_air: int = 0
	var id_plank: int = gen.data_loader.get_block_id("wood_planks")
	var id_wood: int = gen.data_loader.get_block_id("wood")
	var id_ladder: int = gen.data_loader.get_block_id("wood_ladder")
	var id_torch: int = gen.data_loader.get_block_id("torch")
	var id_chest: int = gen.data_loader.get_block_id("wood_chest")
	var id_iron: int = gen.data_loader.get_block_id("iron_ore")
	var id_wall: int = gen.data_loader.get_block_id("wood_wall")

	for c_idx in _cell_range(base_wx, MINE_CELL_W, topo):
		var h: int = _hash_int(c_idx, gen.seed_value + 9221)
		if (abs(h) % 100) >= 55:
			continue
		var cx: int = topo.wrap_tile_x(c_idx * MINE_CELL_W + 32 + (abs(h >> 3) % (MINE_CELL_W - 64)))
		if abs(topo.shortest_tile_dx(0, cx)) <= SPAWN_CLEAR_RADIUS:
			continue
		var sy: int = gen.get_surface_y(cx)
		var floor_y: int = sy + 30 + (abs(h >> 9) % 28)
		if floor_y + 2 < base_wy or floor_y - 10 >= base_wy + Chunk.SIZE:
			continue
		for dx in range(-5, 6):
			var wx: int = topo.wrap_tile_x(cx + dx)
			_put_block(chunk, base_wx, base_wy, wx, floor_y, id_plank, gen)
			for dy in range(-4, 0):
				_put_block(chunk, base_wx, base_wy, wx, floor_y + dy, id_air, gen)
				_put_wall(chunk, base_wx, base_wy, wx, floor_y + dy, id_wall, gen)
			if abs(dx) == 5 or dx == 0:
				for dy in range(-4, 0):
					if dx != 0 or dy == -4:
						_put_block(chunk, base_wx, base_wy, wx, floor_y + dy, id_wood, gen)
			_put_block(chunk, base_wx, base_wy, wx, floor_y - 4, id_plank, gen)
		# Small ladder shaft on left
		for dy in range(-9, 0):
			_put_block(chunk, base_wx, base_wy, topo.wrap_tile_x(cx - 4), floor_y + dy, id_ladder, gen)
		# Exposed ore pocket under right side
		_put_block(chunk, base_wx, base_wy, topo.wrap_tile_x(cx + 3), floor_y + 1, id_iron, gen)
		_put_block(chunk, base_wx, base_wy, topo.wrap_tile_x(cx + 4), floor_y + 1, id_iron, gen)
		_put_block(chunk, base_wx, base_wy, topo.wrap_tile_x(cx - 2), floor_y - 1, id_torch, gen)
		_put_block(chunk, base_wx, base_wy, topo.wrap_tile_x(cx + 2), floor_y - 1, id_torch, gen)
		var chest_x: int = topo.wrap_tile_x(cx + 1)
		_put_block(chunk, base_wx, base_wy, chest_x, floor_y - 1, id_chest, gen)
		if topo.shortest_tile_dx(base_wx, chest_x) >= 0 and topo.shortest_tile_dx(base_wx, chest_x) < Chunk.SIZE and (floor_y - 1) >= base_wy and (floor_y - 1) < base_wy + Chunk.SIZE:
			chests.append({"wx": chest_x, "wy": floor_y - 1, "tier": "mine", "body": "planet"})


static func _stamp_underground_temples(chunk: Chunk, base_wx: int, base_wy: int, gen: ExperimentalWorldGenerator, chests: Array[Dictionary]) -> void:
	if base_wy > 180 or base_wy + Chunk.SIZE < 78:
		return
	var topo: WorldTopology = gen.topology
	var id_air: int = 0
	var id_brick: int = gen.data_loader.get_block_id("stone_brick")
	var id_cstone: int = gen.data_loader.get_block_id("crystal_stone")
	var id_neo: int = gen.data_loader.get_block_id("neo_crystal")
	var id_abyss: int = gen.data_loader.get_block_id("abyss_crystal")
	var id_chest: int = gen.data_loader.get_block_id("wood_chest")
	var id_wall: int = gen.data_loader.get_block_id("crystal_wall")

	for c_idx in _cell_range(base_wx, TEMPLE_CELL_W, topo):
		var h: int = _hash_int(c_idx, gen.seed_value + 10427)
		if (abs(h) % 100) >= 45:
			continue
		var cx: int = topo.wrap_tile_x(c_idx * TEMPLE_CELL_W + 48 + (abs(h >> 4) % (TEMPLE_CELL_W - 96)))
		var sy: int = gen.get_surface_y(cx)
		var floor_y: int = sy + 94 + (abs(h >> 10) % 36)
		if floor_y + 2 < base_wy or floor_y - 9 >= base_wy + Chunk.SIZE:
			continue
		for dx in range(-6, 7):
			var wx: int = topo.wrap_tile_x(cx + dx)
			_put_block(chunk, base_wx, base_wy, wx, floor_y, id_brick, gen)
			_put_block(chunk, base_wx, base_wy, wx, floor_y - 7, id_cstone if abs(dx) <= 4 else id_brick, gen)
			for dy in range(-6, 0):
				_put_block(chunk, base_wx, base_wy, wx, floor_y + dy, id_air, gen)
				_put_wall(chunk, base_wx, base_wy, wx, floor_y + dy, id_wall, gen)
		for dy in range(-6, 0):
			_put_block(chunk, base_wx, base_wy, topo.wrap_tile_x(cx - 6), floor_y + dy, id_brick, gen)
			_put_block(chunk, base_wx, base_wy, topo.wrap_tile_x(cx + 6), floor_y + dy, id_brick, gen)
		for dx in [-3, 3]:
			for dy in range(-6, 0):
				_put_block(chunk, base_wx, base_wy, topo.wrap_tile_x(cx + dx), floor_y + dy, id_cstone, gen)
		_put_block(chunk, base_wx, base_wy, topo.wrap_tile_x(cx - 4), floor_y - 1, id_neo, gen)
		_put_block(chunk, base_wx, base_wy, topo.wrap_tile_x(cx + 4), floor_y - 1, id_abyss, gen)
		_put_block(chunk, base_wx, base_wy, cx, floor_y - 1, id_chest, gen)
		if topo.shortest_tile_dx(base_wx, cx) >= 0 and topo.shortest_tile_dx(base_wx, cx) < Chunk.SIZE and (floor_y - 1) >= base_wy and (floor_y - 1) < base_wy + Chunk.SIZE:
			chests.append({"wx": cx, "wy": floor_y - 1, "tier": "temple", "body": "planet"})


static func _stamp_lunar_wreckage(chunk: Chunk, base_wx: int, base_wy: int, gen: ExperimentalWorldGenerator, chests: Array[Dictionary]) -> void:
	if base_wy > 32 or base_wy + Chunk.SIZE < -24:
		return
	var topo: WorldTopology = gen.topology
	var id_air: int = 0
	var id_basalt: int = gen.data_loader.get_block_id("lunar_basalt")
	var id_ore: int = gen.data_loader.get_block_id("lunar_ore")
	var id_brick: int = gen.data_loader.get_block_id("stone_brick")
	var id_chest: int = gen.data_loader.get_block_id("wood_chest")

	for c_idx in _cell_range(base_wx, LUNAR_CELL_W, topo):
		var h: int = _hash_int(c_idx, gen.seed_value + 12347)
		if (abs(h) % 100) >= 60:
			continue
		var cx: int = topo.wrap_tile_x(c_idx * LUNAR_CELL_W + 32 + (abs(h >> 4) % (LUNAR_CELL_W - 64)))
		var sy: int = gen.get_surface_y(cx)
		if sy + 2 < base_wy or sy - 6 >= base_wy + Chunk.SIZE:
			continue
		for dx in range(-4, 5):
			var wx: int = topo.wrap_tile_x(cx + dx)
			_put_block(chunk, base_wx, base_wy, wx, sy, id_basalt, gen)
			for dy in range(-4, 0):
				_put_block(chunk, base_wx, base_wy, wx, sy + dy, id_air, gen)
		_put_block(chunk, base_wx, base_wy, topo.wrap_tile_x(cx - 3), sy - 1, id_brick, gen)
		_put_block(chunk, base_wx, base_wy, topo.wrap_tile_x(cx - 2), sy - 1, id_brick, gen)
		_put_block(chunk, base_wx, base_wy, topo.wrap_tile_x(cx - 3), sy - 2, id_brick, gen)
		_put_block(chunk, base_wx, base_wy, topo.wrap_tile_x(cx + 3), sy - 1, id_ore, gen)
		_put_block(chunk, base_wx, base_wy, topo.wrap_tile_x(cx + 2), sy - 1, id_brick, gen)
		_put_block(chunk, base_wx, base_wy, cx, sy - 1, id_chest, gen)
		if topo.shortest_tile_dx(base_wx, cx) >= 0 and topo.shortest_tile_dx(base_wx, cx) < Chunk.SIZE and (sy - 1) >= base_wy and (sy - 1) < base_wy + Chunk.SIZE:
			chests.append({"wx": cx, "wy": sy - 1, "tier": "lunar", "body": "moon"})


static func generate_loot(seed_val: int, wx: int, wy: int, tier: String) -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	for _i in range(BaseManager.CHEST_SLOTS):
		slots.append({"id": "", "count": 0})
	var h: int = abs(_hash_int(wx * 37 + wy * 13, seed_val + 4409))
	if tier == "lunar":
		slots[0] = {"id": "rocket_fuel", "count": 1 + (h % 2)}
		slots[1] = {"id": "neo_crystal", "count": 4 + (h % 4)}
		slots[2] = {"id": "energy_elixir", "count": 2}
		slots[3] = {"id": "minor_hp_potion", "count": 2}
	elif tier == "temple":
		slots[0] = {"id": "neo_crystal", "count": 5 + (h % 4)}
		slots[1] = {"id": "abyss_crystal", "count": 2 + (h % 3)}
		slots[2] = {"id": "energy_elixir", "count": 2}
		slots[3] = {"id": "iron_bar", "count": 3 + (h % 3)}
	elif tier == "mine":
		slots[0] = {"id": "iron_ore", "count": 6 + (h % 5)}
		slots[1] = {"id": "copper_bar", "count": 3 + (h % 3)}
		slots[2] = {"id": "torch", "count": 8 + (h % 6)}
		slots[3] = {"id": "minor_hp_potion", "count": 2}
		slots[4] = {"id": "wood_ladder", "count": 6}
	else: # ruin
		slots[0] = {"id": "torch", "count": 6 + (h % 5)}
		slots[1] = {"id": "minor_hp_potion", "count": 1 + (h % 2)}
		slots[2] = {"id": "copper_bar", "count": 2 + (h % 3)}
		slots[3] = {"id": "stone_brick", "count": 10 + (h % 8)}
	return slots
