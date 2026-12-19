class_name WorldGenerator
extends RefCounted

## Deterministic procedural 2D side-view terrain generator using FastNoiseLite.

var seed_value: int = 2026
var data_loader: DataLoader
var flat_world: bool = false

var _surface_noise: FastNoiseLite
var _cave_noise: FastNoiseLite
var _ore_noise: FastNoiseLite

var _id_air: int = 0
var _id_grass: int = 1
var _id_dirt: int = 2
var _id_stone: int = 3
var _id_deepstone: int = 4
var _id_wood: int = 5
var _id_leaves: int = 6
var _id_neo_crystal: int = 8
var _id_copper: int = 9
var _id_iron: int = 10
var _id_dirt_wall: int = 13
var _id_stone_wall: int = 14
var _id_crystal_stone: int = 22
var _id_abyss_crystal: int = 23
var _id_crystal_wall: int = 24
var _id_abyss_wall: int = 25


func _init(p_seed: int, p_data: DataLoader, p_flat: bool = false) -> void:
	seed_value = p_seed
	data_loader = p_data
	flat_world = p_flat
	_cache_block_ids()
	_setup_noises()


func _cache_block_ids() -> void:
	if data_loader == null:
		return
	_id_air = data_loader.get_block_id("air")
	_id_grass = data_loader.get_block_id("grass")
	_id_dirt = data_loader.get_block_id("dirt")
	_id_stone = data_loader.get_block_id("stone")
	_id_deepstone = data_loader.get_block_id("deepstone")
	_id_wood = data_loader.get_block_id("wood")
	_id_leaves = data_loader.get_block_id("leaves")
	_id_neo_crystal = data_loader.get_block_id("neo_crystal")
	_id_copper = data_loader.get_block_id("copper_ore")
	_id_iron = data_loader.get_block_id("iron_ore")
	_id_dirt_wall = data_loader.get_block_id("dirt_wall")
	_id_stone_wall = data_loader.get_block_id("stone_wall")
	_id_crystal_stone = data_loader.get_block_id("crystal_stone")
	_id_abyss_crystal = data_loader.get_block_id("abyss_crystal")
	_id_crystal_wall = data_loader.get_block_id("crystal_wall")
	_id_abyss_wall = data_loader.get_block_id("abyss_wall")


func _setup_noises() -> void:
	_surface_noise = FastNoiseLite.new()
	_surface_noise.seed = seed_value
	_surface_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_surface_noise.frequency = 0.025

	_cave_noise = FastNoiseLite.new()
	_cave_noise.seed = seed_value + 101
	_cave_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_cave_noise.frequency = 0.075

	_ore_noise = FastNoiseLite.new()
	_ore_noise.seed = seed_value + 313
	_ore_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_ore_noise.frequency = 0.14


func get_surface_y(wx: int) -> int:
	if flat_world:
		return 2
	# Y grows downwards in Godot 2D: surface oscillates roughly between y = -4 and y = +8
	var n: float = _surface_noise.get_noise_1d(float(wx))
	return int(round(n * 6.0)) + 2


func get_biome_at_depth(depth: int) -> String:
	if depth < 22:
		return "surface_forest"
	if depth < 85:
		return "rocky_underground"
	if depth < 180:
		return "neocrystal_caverns"
	return "deep_abyss"


func get_biome_at_world(wx: int, wy: int) -> String:
	return get_biome_at_depth(wy - get_surface_y(wx))


func get_biome_name_at(wx: int, wy: int) -> String:
	var bid: String = get_biome_at_world(wx, wy)
	if bid == "surface_forest":
		return "Superfície Floresta"
	if bid == "rocky_underground":
		return "Subsolo Rochoso"
	if bid == "neocrystal_caverns":
		return "Cavernas de Neo-Cristal"
	return "Abismo Profundo"


func generate_chunk(chunk_coords: Vector2i) -> Chunk:
	var chunk: Chunk = Chunk.new(chunk_coords)
	var base_wx: int = chunk_coords.x * Chunk.SIZE
	var base_wy: int = chunk_coords.y * Chunk.SIZE

	for lx in range(Chunk.SIZE):
		var wx: int = base_wx + lx
		var surf_y: int = get_surface_y(wx)
		var dirt_depth: int = 8 + (abs(wx * 13 + seed_value) % 5)

		for ly in range(Chunk.SIZE):
			var wy: int = base_wy + ly
			if wy < surf_y:
				continue

			var depth: int = wy - surf_y
			var biome: String = get_biome_at_depth(depth)
			var wall_id: int = _id_dirt_wall
			if biome == "rocky_underground":
				wall_id = _id_stone_wall
			elif biome == "neocrystal_caverns":
				wall_id = _id_crystal_wall
			elif biome == "deep_abyss":
				wall_id = _id_abyss_wall
			chunk.set_wall(lx, ly, wall_id)

			if depth == 0:
				chunk.set_block(lx, ly, _id_grass)
				chunk.set_variant(lx, ly, get_tile_variation(wx, wy, seed_value))
				continue

			# Carve caves below shallow ground (wider crystal & abyssal caverns deeper down)
			if depth > 4 and not flat_world:
				var cave_val: float = _cave_noise.get_noise_2d(float(wx), float(wy))
				var cave_thresh: float = 0.26 if biome == "neocrystal_caverns" else (0.28 if biome == "deep_abyss" else 0.34)
				if cave_val > cave_thresh:
					continue

			if depth < dirt_depth:
				chunk.set_block(lx, ly, _id_dirt)
			else:
				var ore_val: float = _ore_noise.get_noise_2d(float(wx), float(wy))
				var crystal_val: float = _ore_noise.get_noise_2d(float(wx + 500), float(wy - 200))
				if biome == "deep_abyss":
					if crystal_val > 0.42:
						chunk.set_block(lx, ly, _id_abyss_crystal)
					elif ore_val > 0.54:
						chunk.set_block(lx, ly, _id_neo_crystal)
					else:
						chunk.set_block(lx, ly, _id_deepstone)
				elif biome == "neocrystal_caverns":
					if crystal_val > 0.36:
						chunk.set_block(lx, ly, _id_neo_crystal)
					elif ore_val > 0.50:
						chunk.set_block(lx, ly, _id_iron)
					elif ore_val < -0.48:
						chunk.set_block(lx, ly, _id_copper)
					elif (crystal_val + ore_val) > 0.05:
						chunk.set_block(lx, ly, _id_crystal_stone)
					else:
						chunk.set_block(lx, ly, _id_stone)
				else:
					if depth > 28 and crystal_val > 0.50:
						chunk.set_block(lx, ly, _id_neo_crystal)
					elif depth > 16 and ore_val > 0.48:
						chunk.set_block(lx, ly, _id_iron)
					elif ore_val < -0.44:
						chunk.set_block(lx, ly, _id_copper)
					elif depth > 75:
						chunk.set_block(lx, ly, _id_deepstone)
					else:
						chunk.set_block(lx, ly, _id_stone)
			chunk.set_variant(lx, ly, get_tile_variation(wx, wy, seed_value))

	_place_trees(chunk, base_wx, base_wy)
	chunk.dirty_render = true
	chunk.dirty_light = true
	return chunk


func _place_trees(chunk: Chunk, base_wx: int, base_wy: int) -> void:
	if flat_world:
		return
	# Deterministic tree placement on surface columns (avoiding spawn x near 0)
	for wx in range(base_wx - 2, base_wx + Chunk.SIZE + 3):
		if abs(wx) <= 4:
			continue
		if not _has_tree_at(wx):
			continue
		var surf_y: int = get_surface_y(wx)
		var height: int = 4 + (abs(_hash_int(wx, seed_value)) % 3)
		# Trunk
		for h in range(1, height + 1):
			_set_if_in_chunk(chunk, base_wx, base_wy, wx, surf_y - h, _id_wood)
		# Canopy
		var top_y: int = surf_y - height
		for dy in range(-2, 1):
			var radius: int = 2 if dy >= -1 else 1
			for dx in range(-radius, radius + 1):
				if abs(dx) == 2 and dy == 0:
					continue
				_set_if_if_empty(chunk, base_wx, base_wy, wx + dx, top_y + dy, _id_leaves)


func _has_tree_at(wx: int) -> bool:
	# Enforce spacing so two trees never touch directly
	if posmod(wx, 5) != 0:
		return false
	return (_hash_int(wx, seed_value + 77) & 3) == 0


func _set_if_in_chunk(chunk: Chunk, base_wx: int, base_wy: int, wx: int, wy: int, bid: int) -> void:
	var lx: int = wx - base_wx
	var ly: int = wy - base_wy
	if lx >= 0 and lx < Chunk.SIZE and ly >= 0 and ly < Chunk.SIZE:
		chunk.set_block(lx, ly, bid)


func _set_if_if_empty(chunk: Chunk, base_wx: int, base_wy: int, wx: int, wy: int, bid: int) -> void:
	var lx: int = wx - base_wx
	var ly: int = wy - base_wy
	if lx >= 0 and lx < Chunk.SIZE and ly >= 0 and ly < Chunk.SIZE:
		if chunk.get_block(lx, ly) == _id_air:
			chunk.set_block(lx, ly, bid)


static func get_tile_variation(wx: int, wy: int, seed_val: int = 0) -> int:
	var v: int = (wx * 73856093) ^ (wy * 19349663) ^ (seed_val * 83492791)
	v = ((v >> 16) ^ v) * 0x45d9f3b
	v = (v >> 16) ^ v
	return v & 3


static func get_tree_crown_variant(wx: int, seed_val: int = 0) -> int:
	var v: int = (wx * 2654435761) ^ (seed_val * 19349663)
	v = ((v >> 16) ^ v) * 0x45d9f3b
	v = (v >> 16) ^ v
	return v & 3


func _hash_int(x: int, s: int) -> int:
	var v: int = (x * 73856093) ^ (s * 19349663)
	v = ((v >> 16) ^ v) * 0x45d9f3b
	return (v >> 16) ^ v
