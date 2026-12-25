class_name Chunk
extends RefCounted

## 32x32 tile chunk storing foreground blocks, background walls, and RGB light levels.

const SIZE: int = 32
const TILE_COUNT: int = 1024

var coords: Vector2i = Vector2i.ZERO
var blocks: PackedByteArray = PackedByteArray()
var walls: PackedByteArray = PackedByteArray()
var variants: PackedByteArray = PackedByteArray()
var light_r: PackedByteArray = PackedByteArray()
var light_g: PackedByteArray = PackedByteArray()
var light_b: PackedByteArray = PackedByteArray()
var sky_light: PackedByteArray = PackedByteArray()
var block_r: PackedByteArray = PackedByteArray()
var block_g: PackedByteArray = PackedByteArray()
var block_b: PackedByteArray = PackedByteArray()
var dirty_render: bool = true
var dirty_light: bool = true
var render_version: int = 1
var light_version: int = 0
var structure_chests: Array[Dictionary] = []


func mark_dirty_render() -> void:
	dirty_render = true
	render_version += 1


func _init(chunk_coords: Vector2i = Vector2i.ZERO) -> void:
	coords = chunk_coords
	blocks.resize(TILE_COUNT)
	walls.resize(TILE_COUNT)
	variants.resize(TILE_COUNT)
	light_r.resize(TILE_COUNT)
	light_g.resize(TILE_COUNT)
	light_b.resize(TILE_COUNT)
	sky_light.resize(TILE_COUNT)
	block_r.resize(TILE_COUNT)
	block_g.resize(TILE_COUNT)
	block_b.resize(TILE_COUNT)
	blocks.fill(0)
	walls.fill(0)
	variants.fill(0)
	light_r.fill(0)
	light_g.fill(0)
	light_b.fill(0)
	sky_light.fill(0)
	block_r.fill(0)
	block_g.fill(0)
	block_b.fill(0)


static func idx(lx: int, ly: int) -> int:
	return ly * SIZE + lx


func get_block(lx: int, ly: int) -> int:
	if lx < 0 or lx >= SIZE or ly < 0 or ly >= SIZE:
		return 0
	return blocks[ly * SIZE + lx]


func set_block(lx: int, ly: int, block_id: int) -> void:
	if lx < 0 or lx >= SIZE or ly < 0 or ly >= SIZE:
		return
	blocks[ly * SIZE + lx] = clampi(block_id, 0, 255)
	mark_dirty_render()
	dirty_light = true


func get_wall(lx: int, ly: int) -> int:
	if lx < 0 or lx >= SIZE or ly < 0 or ly >= SIZE:
		return 0
	return walls[ly * SIZE + lx]


func set_wall(lx: int, ly: int, wall_id: int) -> void:
	if lx < 0 or lx >= SIZE or ly < 0 or ly >= SIZE:
		return
	walls[ly * SIZE + lx] = clampi(wall_id, 0, 255)
	mark_dirty_render()
	dirty_light = true


func get_variant(lx: int, ly: int) -> int:
	if lx < 0 or lx >= SIZE or ly < 0 or ly >= SIZE:
		return 0
	return variants[ly * SIZE + lx] & 3


func set_variant(lx: int, ly: int, variant: int) -> void:
	if lx < 0 or lx >= SIZE or ly < 0 or ly >= SIZE:
		return
	variants[ly * SIZE + lx] = variant & 3
	mark_dirty_render()


func set_light(lx: int, ly: int, r: int, g: int, b: int) -> void:
	if lx < 0 or lx >= SIZE or ly < 0 or ly >= SIZE:
		return
	var i: int = ly * SIZE + lx
	light_r[i] = clampi(r, 0, 255)
	light_g[i] = clampi(g, 0, 255)
	light_b[i] = clampi(b, 0, 255)


func get_light_color(lx: int, ly: int) -> Color:
	if lx < 0 or lx >= SIZE or ly < 0 or ly >= SIZE:
		return Color.BLACK
	var i: int = ly * SIZE + lx
	return Color(
		float(light_r[i]) / 255.0,
		float(light_g[i]) / 255.0,
		float(light_b[i]) / 255.0,
		1.0
	)
