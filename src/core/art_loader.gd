class_name ArtLoader
extends RefCounted

## Loads PNG textures safely in both Editor and --headless runs without .godot/imported.


static func load_texture(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is Texture2D:
			return res as Texture2D

	var abs_path: String = ProjectSettings.globalize_path(res_path)
	var img: Image = Image.new()
	var err: Error = img.load(abs_path)
	if err != OK:
		push_error("ArtLoader: failed to load image '%s' (err=%d)" % [abs_path, err])
		return null
	return ImageTexture.create_from_image(img)


static func build_organic_autotile_atlas(src_tex: Texture2D, preserve_top_alpha: bool = false) -> ImageTexture:
	if src_tex == null:
		return null
	var src_img: Image = src_tex.get_image()
	if src_img == null:
		return null
	if src_img.is_compressed():
		src_img.decompress()
	if src_img.get_format() != Image.FORMAT_RGBA8:
		src_img.convert(Image.FORMAT_RGBA8)

	var tile_sz: int = 16
	var var_count: int = maxi(1, mini(4, src_img.get_width() / tile_sz))
	var out_img: Image = Image.create(16 * tile_sz, 4 * tile_sz, false, Image.FORMAT_RGBA8)
	out_img.fill(Color(0, 0, 0, 0))

	var outline_col: Color = Color(0.078, 0.063, 0.125, 1.0) # #141020

	# Deterministic 1px organic relief patterns per variation (indices 2..13 along edge)
	var edge_n_cuts: Array = [
		[4, 5, 10, 11],
		[3, 8, 9, 13],
		[5, 6, 12],
		[2, 7, 11, 12]
	]
	var edge_s_cuts: Array = [
		[3, 4, 11],
		[5, 10, 11, 13],
		[2, 8, 9, 12],
		[4, 9, 13]
	]
	var edge_w_cuts: Array = [
		[3, 9, 10],
		[4, 5, 12],
		[2, 8, 11],
		[5, 6, 13]
	]
	var edge_e_cuts: Array = [
		[4, 10, 11],
		[3, 8, 12],
		[5, 6, 11],
		[3, 9, 13]
	]

	for v in range(4):
		var src_v: int = v % var_count
		var base_ox: int = src_v * tile_sz
		for mask in range(16):
			var exp_n: bool = (mask & 1) == 0
			var exp_e: bool = (mask & 2) == 0
			var exp_s: bool = (mask & 4) == 0
			var exp_w: bool = (mask & 8) == 0

			var cell: Image = Image.create(tile_sz, tile_sz, false, Image.FORMAT_RGBA8)
			for y in range(tile_sz):
				for x in range(tile_sz):
					cell.set_pixel(x, y, src_img.get_pixel(base_ox + x, y))

			# Carve organic relief ONLY on exposed edges (connected sides stay 100% filled)
			if exp_n and not preserve_top_alpha:
				for cx_val in edge_n_cuts[v]:
					var cx: int = int(cx_val)
					cell.set_pixel(cx, 0, Color(0, 0, 0, 0))
			if exp_s:
				for cx_val in edge_s_cuts[v]:
					var cx: int = int(cx_val)
					cell.set_pixel(cx, tile_sz - 1, Color(0, 0, 0, 0))
			if exp_w:
				for cy_val in edge_w_cuts[v]:
					var cy: int = int(cy_val)
					cell.set_pixel(0, cy, Color(0, 0, 0, 0))
			if exp_e:
				for cy_val in edge_e_cuts[v]:
					var cy: int = int(cy_val)
					cell.set_pixel(tile_sz - 1, cy, Color(0, 0, 0, 0))

			# Round corners ONLY when both adjacent edges are exposed
			if exp_n and exp_w and not preserve_top_alpha:
				cell.set_pixel(0, 0, Color(0, 0, 0, 0))
				cell.set_pixel(1, 0, Color(0, 0, 0, 0))
				cell.set_pixel(0, 1, Color(0, 0, 0, 0))
			if exp_n and exp_e and not preserve_top_alpha:
				cell.set_pixel(tile_sz - 1, 0, Color(0, 0, 0, 0))
				cell.set_pixel(tile_sz - 2, 0, Color(0, 0, 0, 0))
				cell.set_pixel(tile_sz - 1, 1, Color(0, 0, 0, 0))
			if exp_s and exp_w:
				cell.set_pixel(0, tile_sz - 1, Color(0, 0, 0, 0))
				cell.set_pixel(1, tile_sz - 1, Color(0, 0, 0, 0))
				cell.set_pixel(0, tile_sz - 2, Color(0, 0, 0, 0))
			if exp_s and exp_e:
				cell.set_pixel(tile_sz - 1, tile_sz - 1, Color(0, 0, 0, 0))
				cell.set_pixel(tile_sz - 2, tile_sz - 1, Color(0, 0, 0, 0))
				cell.set_pixel(tile_sz - 1, tile_sz - 2, Color(0, 0, 0, 0))

			# Snapshot alpha so outline pass only reads carved pixels
			var to_outline: Array[Vector2i] = []
			for y in range(tile_sz):
				for x in range(tile_sz):
					if cell.get_pixel(x, y).a <= 0.1:
						continue
					var mark: bool = false
					# Check exposed exterior edges
					if exp_n and not preserve_top_alpha:
						if y == 0 or cell.get_pixel(x, y - 1).a <= 0.1:
							if y <= 2:
								mark = true
					if exp_s and not mark:
						if y == tile_sz - 1 or cell.get_pixel(x, y + 1).a <= 0.1:
							if y >= tile_sz - 3:
								mark = true
					if exp_w and not mark:
						if x == 0 or cell.get_pixel(x - 1, y).a <= 0.1:
							if x <= 2:
								mark = true
					if exp_e and not mark:
						if x == tile_sz - 1 or cell.get_pixel(x + 1, y).a <= 0.1:
							if x >= tile_sz - 3:
								mark = true
					if mark:
						to_outline.append(Vector2i(x, y))

			for pt in to_outline:
				cell.set_pixel(pt.x, pt.y, outline_col)

			out_img.blit_rect(cell, Rect2i(0, 0, tile_sz, tile_sz), Vector2i(mask * tile_sz, v * tile_sz))

	return ImageTexture.create_from_image(out_img)


static func build_wall_variation_atlas(src_tex: Texture2D) -> ImageTexture:
	if src_tex == null:
		return null
	var src_img: Image = src_tex.get_image()
	if src_img == null:
		return null
	if src_img.is_compressed():
		src_img.decompress()
	if src_img.get_format() != Image.FORMAT_RGBA8:
		src_img.convert(Image.FORMAT_RGBA8)

	var tile_sz: int = 16
	var var_count: int = maxi(1, mini(4, src_img.get_width() / tile_sz))
	var out_img: Image = Image.create(4 * tile_sz, 2 * tile_sz, false, Image.FORMAT_RGBA8)
	out_img.fill(Color(0, 0, 0, 0))

	for v in range(4):
		var src_v: int = v % var_count
		var ox: int = src_v * tile_sz
		for y in range(tile_sz):
			for x in range(tile_sz):
				var col: Color = src_img.get_pixel(ox + x, y)
				# Row 0: full solid 16x16 variation
				out_img.set_pixel(v * tile_sz + x, y, col)
				# Row 1: top-trimmed (y=0..1 transparent, y=2..15 opaque) for sky-exposed / surface grass tiles
				if y >= 2:
					out_img.set_pixel(v * tile_sz + x, tile_sz + y, col)

	return ImageTexture.create_from_image(out_img)
