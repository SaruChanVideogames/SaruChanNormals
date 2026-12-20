extends SceneTree
## Headless check of the edge modes: builds a tileable brick tile, generates its normals with
## each mode, repeats the result 3×3 and lights it, so seams at the tile borders are visible.
## Run: godot --headless --path . --script res://test/tile_test.gd


## Side of the test tile in pixels.
const TILE: int = 16
## Times the tile is repeated on each axis in the preview.
const REPEAT: int = 3
## Upscale factor of the output image.
const ZOOM: int = 5
## Directional light in OpenGL normal space.
const LIGHT_DIR: Vector3 = Vector3(-0.6, 0.6, 0.55)


func _init() -> void:
	var Generator: GDScript = load("res://addons/saruchan_normals/normal_generator.gd")
	var Settings: GDScript = load("res://addons/saruchan_normals/normal_settings.gd")
	var tile: Image = _make_brick_tile()
	var block: int = TILE * REPEAT
	var sheet := Image.create_empty(block * 3 + 8, block, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.1, 0.1, 0.12))

	for mode: int in 3:
		var settings: RefCounted = Settings.new()
		settings.edge_mode = mode
		settings.luminance_mix = 0.8
		var normal: Image = Generator.generate(tile, settings)
		var lit: Image = _light(tile, normal)
		for ty: int in REPEAT:
			for tx: int in REPEAT:
				sheet.blit_rect(lit, Rect2i(0, 0, TILE, TILE),
						Vector2i(mode * (block + 4) + tx * TILE, ty * TILE))

	sheet.resize(sheet.get_width() * ZOOM, sheet.get_height() * ZOOM, Image.INTERPOLATE_NEAREST)
	var out_dir: String = ProjectSettings.globalize_path("res://test/out")
	DirAccess.make_dir_recursive_absolute(out_dir)
	sheet.save_png(out_dir + "/tile_modes.png")
	print("saved tile_modes.png (outline | clamp | wrap)")
	quit()


## Opaque tileable brick pattern with dark mortar lines.
func _make_brick_tile() -> Image:
	var image := Image.create_empty(TILE, TILE, false, Image.FORMAT_RGBA8)
	for y: int in TILE:
		for x: int in TILE:
			var mortar: bool = y % 8 == 0 or (x == (0 if y < 8 else 8))
			image.set_pixel(x, y, Color(0.25, 0.22, 0.2) if mortar else Color(0.72, 0.38, 0.28))
	return image


## Lambert shading of [param source] using [param normal].
func _light(source: Image, normal: Image) -> Image:
	var result: Image = source.duplicate() as Image
	var dir: Vector3 = LIGHT_DIR.normalized()
	for y: int in source.get_height():
		for x: int in source.get_width():
			var c: Color = result.get_pixel(x, y)
			var n: Color = normal.get_pixel(x, y)
			var nv := Vector3(n.r * 2.0 - 1.0, n.g * 2.0 - 1.0, n.b * 2.0 - 1.0)
			var shade: float = 0.3 + maxf(0.0, nv.dot(dir)) * 0.9
			result.set_pixel(x, y, Color(c.r * shade, c.g * shade, c.b * shade, c.a))
	return result
