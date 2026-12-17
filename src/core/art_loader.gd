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
