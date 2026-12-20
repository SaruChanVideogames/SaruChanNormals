extends SceneTree
## Headless check: builds a normal map for a procedural sprite sheet (a bouncing slime, 6 frames)
## and a fake-lit preview (CPU Lambert). The last frame touches the frame border on purpose, to check
## that every frame is processed on its own.
## Run: godot --headless --path . --script res://test/render_test.gd


## Number of frames of the test sheet.
const FRAMES: int = 6
## Size of one frame in pixels.
const FRAME_SIZE: Vector2i = Vector2i(24, 30)
## Upscale factor for the preview images.
const ZOOM: int = 6


func _init() -> void:
	var Generator: GDScript = load("res://addons/saruchan_normals/normal_generator.gd")
	var Settings: GDScript = load("res://addons/saruchan_normals/normal_settings.gd")
	var settings: RefCounted = Settings.new()
	settings.hframes = FRAMES

	var source: Image = _make_sheet()
	var start: int = Time.get_ticks_usec()
	var normal: Image = Generator.generate(source, settings)
	print("generated %dx%d in %.1f ms" % [normal.get_width(), normal.get_height(),
			(Time.get_ticks_usec() - start) / 1000.0])

	var out_dir: String = ProjectSettings.globalize_path("res://test/out")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var big_normal: Image = normal.duplicate() as Image
	big_normal.resize(normal.get_width() * ZOOM, normal.get_height() * ZOOM, Image.INTERPOLATE_NEAREST)
	big_normal.save_png(out_dir + "/normal.png")
	var big_source: Image = source.duplicate() as Image
	big_source.resize(source.get_width() * ZOOM, source.get_height() * ZOOM, Image.INTERPOLATE_NEAREST)
	big_source.save_png(out_dir + "/source.png")

	# Light coming from the top-left and from the right, stacked vertically.
	var lit_a: Image = _light(source, normal, Vector3(-1.0, 1.0, 0.8).normalized())
	var lit_b: Image = _light(source, normal, Vector3(1.0, -0.3, 0.8).normalized())
	var sheet := Image.create_empty(source.get_width(), source.get_height() * 2, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.15, 0.15, 0.18))
	sheet.blend_rect(lit_a, Rect2i(Vector2i.ZERO, lit_a.get_size()), Vector2i.ZERO)
	sheet.blend_rect(lit_b, Rect2i(Vector2i.ZERO, lit_b.get_size()), Vector2i(0, source.get_height()))
	sheet.resize(sheet.get_width() * ZOOM, sheet.get_height() * ZOOM, Image.INTERPOLATE_NEAREST)
	sheet.save_png(out_dir + "/lit.png")
	quit()


## Slime squashing and stretching over [constant FRAMES] frames, with a darker outline, a highlight
## and an eye; the last frame is pushed against the right border of its frame.
func _make_sheet() -> Image:
	var sheet := Image.create_empty(FRAME_SIZE.x * FRAMES, FRAME_SIZE.y, false, Image.FORMAT_RGBA8)
	var body := Color("5cc46a")
	var outline := Color("2e6b3c")
	var shine := Color("c8f5c0")
	for f: int in FRAMES:
		var t: float = sin(f * TAU / FRAMES)
		var half_w: float = 8.0 - t * 2.0
		var height: float = 14.0 + t * 4.0
		var centre_x: float = FRAME_SIZE.x * 0.5 + (half_w if f == FRAMES - 1 else 0.0) * 0.5
		var base_y: int = FRAME_SIZE.y - 2
		for y: int in FRAME_SIZE.y:
			for x: int in FRAME_SIZE.x:
				var dx: float = (x + 0.5 - centre_x) / half_w
				var dy: float = (base_y - y - 0.5) / height
				if dy < 0.0 or dy > 1.0:
					continue
				var r: float = dx * dx + dy * dy * (1.0 if dy > 0.3 else 0.3)
				if r > 1.0:
					continue
				var c: Color = outline if r > 0.75 else body
				if r < 0.25 and dx < -0.1 and dy > 0.55:
					c = shine
				if absf(dx - 0.3) < 0.15 and absf(dy - 0.55) < 0.1:
					c = Color("1a1a1a") # eye
				sheet.set_pixel(f * FRAME_SIZE.x + x, y, c)
	return sheet


## Lambert shading of [param source] with a directional light given in OpenGL normal space.
func _light(source: Image, normal: Image, light_dir: Vector3) -> Image:
	var result: Image = source.duplicate() as Image
	result.convert(Image.FORMAT_RGBA8)
	for y: int in source.get_height():
		for x: int in source.get_width():
			var c: Color = result.get_pixel(x, y)
			var n: Color = normal.get_pixel(x, y)
			var nv := Vector3(n.r * 2.0 - 1.0, n.g * 2.0 - 1.0, n.b * 2.0 - 1.0)
			var shade: float = 0.25 + maxf(0.0, nv.dot(light_dir)) * 0.95
			result.set_pixel(x, y, Color(c.r * shade, c.g * shade, c.b * shade, c.a))
	return result
