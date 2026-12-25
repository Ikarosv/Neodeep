class_name WorldTopology
extends RefCounted

## Cylindrical (horizontally periodic) or infinite horizontal topology helper.

const TILE_SIZE: float = 16.0

var size_id: String = "medium"
var body_id: String = "planet"
var width_tiles: int = 4096
var height_tiles: int = 768
var width_chunks: int = 128
var width_px: float = 65536.0
var wrap_x: bool = true
var sky_top_y: int = -168
var space_top_y: int = -320
var bottom_y: int = 600


func _init(
	p_size_id: String = "medium",
	p_width_tiles: int = 4096,
	p_height_tiles: int = 768,
	p_wrap_x: bool = true,
	p_sky_top_y: int = -168,
	p_space_top_y: int = -320,
	p_bottom_y: int = 600,
	p_body_id: String = "planet"
) -> void:
	size_id = p_size_id
	body_id = p_body_id
	width_tiles = maxi(0, p_width_tiles)
	height_tiles = maxi(64, p_height_tiles)
	wrap_x = p_wrap_x and width_tiles > 0
	width_chunks = (width_tiles / Chunk.SIZE) if wrap_x else 0
	width_px = float(width_tiles) * TILE_SIZE if wrap_x else 0.0
	sky_top_y = p_sky_top_y
	space_top_y = p_space_top_y
	bottom_y = p_bottom_y


static func from_config(size_id: String, cfg: Dictionary, body_id: String = "planet") -> WorldTopology:
	var w_tiles: int = int(cfg.get("width_tiles", 4096))
	var h_tiles: int = int(cfg.get("height_tiles", 768))
	var do_wrap: bool = bool(cfg.get("wrap_x", w_tiles > 0))
	var sky_y: int = int(cfg.get("sky_top_y", -168))
	var space_y: int = int(cfg.get("space_top_y", sky_y - 120))
	var bot_y: int = int(cfg.get("hell_bottom_y", cfg.get("bottom_y", 600)))
	return WorldTopology.new(size_id, w_tiles, h_tiles, do_wrap, sky_y, space_y, bot_y, body_id)


func wrap_tile_x(wx: int) -> int:
	if not wrap_x or width_tiles <= 0:
		return wx
	return posmod(wx, width_tiles)


func wrap_chunk_x(cx: int) -> int:
	if not wrap_x or width_chunks <= 0:
		return cx
	return posmod(cx, width_chunks)


func wrap_world_x(x: float) -> float:
	if not wrap_x or width_px <= 0.0:
		return x
	return fposmod(x, width_px)


func shortest_dx(from_x: float, to_x: float) -> float:
	if not wrap_x or width_px <= 0.0:
		return to_x - from_x
	var d: float = fposmod(to_x - from_x + width_px * 0.5, width_px) - width_px * 0.5
	return d


func shortest_tile_dx(from_wx: int, to_wx: int) -> int:
	if not wrap_x or width_tiles <= 0:
		return to_wx - from_wx
	var half: int = width_tiles / 2
	return posmod(to_wx - from_wx + half, width_tiles) - half


func periodic_distance(a: Vector2, b: Vector2) -> float:
	var dx: float = shortest_dx(a.x, b.x)
	var dy: float = b.y - a.y
	return sqrt(dx * dx + dy * dy)


func sample_periodic_1d(noise: FastNoiseLite, x: float, freq_scale: float) -> float:
	if noise == null:
		return 0.0
	if not wrap_x or width_tiles <= 0:
		return noise.get_noise_1d(x * freq_scale)
	var theta: float = (fposmod(x, float(width_tiles)) / float(width_tiles)) * TAU
	var radius: float = (float(width_tiles) * freq_scale) / TAU
	return noise.get_noise_2d(cos(theta) * radius, sin(theta) * radius)


func sample_periodic_2d(noise: FastNoiseLite, x: float, y: float, freq_scale: float) -> float:
	if noise == null:
		return 0.0
	if not wrap_x or width_tiles <= 0:
		return noise.get_noise_2d(x * freq_scale, y * freq_scale)
	var theta: float = (fposmod(x, float(width_tiles)) / float(width_tiles)) * TAU
	var radius: float = (float(width_tiles) * freq_scale) / TAU
	return noise.get_noise_3d(cos(theta) * radius, sin(theta) * radius, y * freq_scale)
