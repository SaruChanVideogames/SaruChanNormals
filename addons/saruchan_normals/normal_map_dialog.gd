@tool
extends ConfirmationDialog
## Lets you tweak the normal map settings with a live lit preview, then exports the files.
## The UI is built in code because it only lives inside the editor.


const Generator := preload("normal_generator.gd")
const Settings := preload("normal_settings.gd")
const Exporter := preload("normal_exporter.gd")

## Dialog size before applying the editor scale.
const DIALOG_SIZE: Vector2 = Vector2(980, 620)
## Width of the settings column before applying the editor scale.
const SIDEBAR_WIDTH: float = 270.0
## Seconds to wait after the last change before regenerating the preview.
const PREVIEW_DELAY: float = 0.12
## Darkness applied to the preview so the light stands out.
const AMBIENT_COLOR: Color = Color(0.28, 0.28, 0.34)
## Studio logo shown in a corner of the preview.
const LOGO_PATH: String = "res://addons/saruchan_normals/logo.png"
## Side of the logo before applying the editor scale.
const LOGO_SIZE: float = 48.0
## Gap between the logo and the preview corner before applying the editor scale.
const LOGO_MARGIN: float = 10.0
## Page where people can support the addon.
const SUPPORT_URL: String = "https://buymeacoffee.com/TeiBrito"
## Size in pixels of the radial light texture.
const LIGHT_TEXTURE_SIZE: int = 256

## Sprite sheet being edited (res:// path).
var _source_path: String = ""
## Original pixels of the sheet, read straight from the PNG.
var _source_image: Image
## Current settings, saved next to the sheet on export.
var _settings: Settings
## Last generated normal map.
var _normal_image: Image
## Texture showing the sheet colours in the preview.
var _diffuse_texture: ImageTexture
## Texture showing the generated normals in the preview.
var _normal_texture: ImageTexture
## Diffuse + normal texture used by the lit preview.
var _canvas_texture: CanvasTexture
## Debounces preview regeneration while sliders move.
var _preview_timer: Timer
## Holds the preview viewport and receives mouse input.
var _viewport_container: SubViewportContainer
## Sprite displayed in the preview.
var _sprite: Sprite2D
## Light that follows the mouse in the preview.
var _light: PointLight2D
## Darkens the preview so the light is visible.
var _ambient: CanvasModulate
## Shows frame size and warnings.
var _status_label: Label


func _ready() -> void:
	title = "SaruChanNormals"
	ok_button_text = "Generate"
	confirmed.connect(_on_confirmed)
	canceled.connect(queue_free)


## Loads [param source_path] and builds the UI. Returns false if the image cannot be read.
func setup(source_path: String) -> bool:
	_source_path = source_path
	_source_image = Image.load_from_file(ProjectSettings.globalize_path(source_path))
	if _source_image == null or _source_image.is_empty():
		push_error("SaruChanNormals: could not read %s." % source_path)
		return false
	_source_image.convert(Image.FORMAT_RGBA8)
	_settings = Exporter.load_settings(source_path)
	if not Exporter.has_settings(source_path):
		_settings.hframes = _guess_hframes(_source_image.get_size())
	title = "SaruChanNormals: %s" % source_path.get_file()

	_diffuse_texture = ImageTexture.create_from_image(_source_image)
	_canvas_texture = CanvasTexture.new()
	_canvas_texture.diffuse_texture = _diffuse_texture
	_canvas_texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_preview_timer = Timer.new()
	_preview_timer.one_shot = true
	_preview_timer.wait_time = PREVIEW_DELAY
	_preview_timer.timeout.connect(_regenerate)
	add_child(_preview_timer)

	_build_ui()
	_regenerate()
	return true


func _build_ui() -> void:
	var scale: float = EditorInterface.get_editor_scale()
	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", int(12 * scale))
	add_child(root)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = SIDEBAR_WIDTH * scale
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var sidebar := VBoxContainer.new()
	sidebar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(sidebar)
	_build_sidebar(sidebar)

	# The preview and the logo share this area; the logo floats over the top-left corner.
	var preview_area := Control.new()
	preview_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(preview_area)

	_viewport_container = SubViewportContainer.new()
	_viewport_container.stretch = true
	_viewport_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport_container.gui_input.connect(_on_preview_input)
	_viewport_container.resized.connect(_fit_sprite)
	preview_area.add_child(_viewport_container)
	_build_preview()
	_add_logo(preview_area, scale)


## Studio logo over the top-left corner of the preview (outside the lit viewport, so the light and the
## ambient colour don't tint it). It ignores the mouse, so the light still follows the cursor under it.
func _add_logo(parent: Control, scale: float) -> void:
	if not ResourceLoader.exists(LOGO_PATH):
		return
	var logo := TextureRect.new()
	logo.texture = load(LOGO_PATH)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.position = Vector2(LOGO_MARGIN, LOGO_MARGIN) * scale
	logo.size = Vector2(LOGO_SIZE, LOGO_SIZE) * scale
	logo.modulate.a = 0.9
	parent.add_child(logo)


func _build_sidebar(sidebar: VBoxContainer) -> void:
	_add_section(sidebar, "Frames")
	_add_spin(sidebar, "Columns (hframes)", _settings.hframes,
			func(v: float) -> void: _settings.hframes = int(v))
	_add_spin(sidebar, "Rows (vframes)", _settings.vframes,
			func(v: float) -> void: _settings.vframes = int(v))
	var edges := OptionButton.new()
	edges.add_item("Edges: outline (sprites)", Settings.EdgeMode.OUTLINE)
	edges.add_item("Edges: clamp (single tiles)", Settings.EdgeMode.CLAMP)
	edges.add_item("Edges: wrap (seamless tiles)", Settings.EdgeMode.WRAP)
	edges.tooltip_text = "What lies beyond each frame border.\n" \
			+ "Outline: empty, the sprite gets a bevel at the frame edge.\n" \
			+ "Clamp: border pixels continue, no bevel at the edge.\n" \
			+ "Wrap: the frame repeats, so the normals tile seamlessly."
	edges.select(edges.get_item_index(_settings.edge_mode))
	edges.item_selected.connect(func(index: int) -> void:
		_settings.edge_mode = edges.get_item_id(index) as Settings.EdgeMode
		_schedule_preview())
	sidebar.add_child(edges)

	_add_section(sidebar, "Shape")
	_add_slider(sidebar, "Bevel width (px)", 0.0, 8.0, 0.5, _settings.bevel_width,
			func(v: float) -> void: _settings.bevel_width = v)
	var profile := OptionButton.new()
	profile.add_item("Round", Settings.Profile.ROUND)
	profile.add_item("Linear", Settings.Profile.LINEAR)
	profile.select(profile.get_item_index(_settings.profile))
	profile.item_selected.connect(func(index: int) -> void:
		_settings.profile = profile.get_item_id(index) as Settings.Profile
		_schedule_preview())
	sidebar.add_child(profile)
	_add_slider(sidebar, "Strength", 0.0, 8.0, 0.1, _settings.strength,
			func(v: float) -> void: _settings.strength = v)
	_add_slider(sidebar, "Brightness detail", 0.0, 1.0, 0.05, _settings.luminance_mix,
			func(v: float) -> void: _settings.luminance_mix = v)
	_add_check(sidebar, "Dark pixels stick out", _settings.invert_luminance,
			func(on: bool) -> void: _settings.invert_luminance = on)
	_add_check(sidebar, "Invert Y (DirectX)", _settings.invert_y,
			func(on: bool) -> void: _settings.invert_y = on)

	_add_section(sidebar, "Output")
	var canvas := CheckBox.new()
	canvas.text = "Also save CanvasTexture (2D)"
	canvas.tooltip_text = "Saves name_canvas.tres (diffuse + normal) for Sprite2D / AnimatedSprite2D.\n" \
			+ "3D sprites (Sprite3D / AnimatedSprite3D with a NormalMap3D child) read name_n.png directly and don't need it."
	canvas.button_pressed = _settings.create_canvas
	canvas.toggled.connect(func(on: bool) -> void: _settings.create_canvas = on)
	sidebar.add_child(canvas)

	_add_section(sidebar, "Preview")
	var show_normals := CheckButton.new()
	show_normals.text = "Show normal map"
	show_normals.toggled.connect(_on_show_normals_toggled)
	sidebar.add_child(show_normals)
	_add_preview_slider(sidebar, "Light height", 0.0, 300.0, 60.0,
			func(v: float) -> void: _light.height = v)
	_add_preview_slider(sidebar, "Light energy", 0.0, 4.0, 1.4,
			func(v: float) -> void: _light.energy = v)
	_add_preview_slider(sidebar, "Ambient", 0.0, 1.0, AMBIENT_COLOR.v,
			func(v: float) -> void: _ambient.color = Color(v, v, v * 1.2))

	_status_label = Label.new()
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_color_override("font_color",
			EditorInterface.get_editor_theme().get_color("font_placeholder_color", "Editor"))
	sidebar.add_child(_status_label)

	var support := LinkButton.new()
	support.text = "☕ Buy me a coffee"
	support.tooltip_text = "SaruChanNormals is free. If it helps you, you can support it here.\n" + SUPPORT_URL
	support.uri = SUPPORT_URL
	sidebar.add_child(support)


func _build_preview() -> void:
	var viewport := SubViewport.new()
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_viewport_container.add_child(viewport)

	_ambient = CanvasModulate.new()
	_ambient.color = AMBIENT_COLOR
	viewport.add_child(_ambient)

	_sprite = Sprite2D.new()
	_sprite.texture = _canvas_texture
	viewport.add_child(_sprite)

	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var light_texture := GradientTexture2D.new()
	light_texture.gradient = gradient
	light_texture.fill = GradientTexture2D.FILL_RADIAL
	light_texture.fill_from = Vector2(0.5, 0.5)
	light_texture.fill_to = Vector2(1.0, 0.5)
	light_texture.width = LIGHT_TEXTURE_SIZE
	light_texture.height = LIGHT_TEXTURE_SIZE

	_light = PointLight2D.new()
	_light.texture = light_texture
	_light.energy = 1.4
	_light.height = 60.0
	viewport.add_child(_light)


func _add_section(parent: VBoxContainer, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", EditorInterface.get_editor_theme().get_font("bold", "EditorFonts"))
	parent.add_child(label)


func _add_spin(parent: VBoxContainer, text: String, value: int, setter: Callable) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var spin := SpinBox.new()
	spin.min_value = 1
	spin.max_value = 256
	spin.rounded = true
	spin.value = value
	spin.value_changed.connect(func(v: float) -> void:
		setter.call(v)
		_schedule_preview())
	row.add_child(spin)
	parent.add_child(row)


func _add_slider(parent: VBoxContainer, text: String, min_value: float, max_value: float,
		step: float, value: float, setter: Callable) -> void:
	var slider: HSlider = _make_slider(parent, text, min_value, max_value, step, value)
	slider.value_changed.connect(func(v: float) -> void:
		setter.call(v)
		_schedule_preview())


func _add_preview_slider(parent: VBoxContainer, text: String, min_value: float,
		max_value: float, value: float, setter: Callable) -> void:
	var slider: HSlider = _make_slider(parent, text, min_value, max_value,
			(max_value - min_value) / 100.0, value)
	slider.value_changed.connect(setter)


## Label + slider pair; the label shows the current value.
func _make_slider(parent: VBoxContainer, text: String, min_value: float, max_value: float,
		step: float, value: float) -> HSlider:
	var label := Label.new()
	parent.add_child(label)
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.value = value
	parent.add_child(slider)
	var update_label := func(v: float) -> void: label.text = "%s: %s" % [text, String.num(v, 2)]
	update_label.call(value)
	slider.value_changed.connect(update_label)
	return slider


func _add_check(parent: VBoxContainer, text: String, value: bool, setter: Callable) -> void:
	var check := CheckBox.new()
	check.text = text
	check.button_pressed = value
	check.toggled.connect(func(on: bool) -> void:
		setter.call(on)
		_schedule_preview())
	parent.add_child(check)


## Square frames in a horizontal strip (e.g. 144×48 → 3); 1 if the sheet is not like that.
static func _guess_hframes(size: Vector2i) -> int:
	if size.y > 0 and size.x > size.y and size.x % size.y == 0:
		return size.x / size.y
	return 1


func _schedule_preview() -> void:
	_preview_timer.start()


func _regenerate() -> void:
	_normal_image = Generator.generate(_source_image, _settings)
	if _normal_texture == null:
		_normal_texture = ImageTexture.create_from_image(_normal_image)
		_canvas_texture.normal_texture = _normal_texture
	else:
		_normal_texture.update(_normal_image)
	_update_status()


func _update_status() -> void:
	var size: Vector2i = _source_image.get_size()
	var frame := Vector2i(size.x / _settings.hframes, size.y / _settings.vframes)
	var text: String = "Sheet %d×%d · frame %d×%d" % [size.x, size.y, frame.x, frame.y]
	if size.x % _settings.hframes != 0 or size.y % _settings.vframes != 0:
		text += "\n⚠ The sheet size is not divisible by the grid; leftover pixels stay flat."
	text += "\nMove the mouse over the preview to move the light."
	_status_label.text = text


## Scales the sprite to the biggest integer zoom that fits (or shrinks it if needed).
func _fit_sprite() -> void:
	if _sprite == null or _source_image == null:
		return
	var area: Vector2 = _viewport_container.size
	var image_size := Vector2(_source_image.get_size())
	# leave a band above and below the centred sprite so the logo in the corner never covers it
	var logo_band: float = (LOGO_SIZE + LOGO_MARGIN * 2.0) * EditorInterface.get_editor_scale()
	var fit := Vector2(area.x, maxf(1.0, area.y - logo_band * 2.0))
	var zoom: float = minf(fit.x / image_size.x, fit.y / image_size.y) * 0.95
	if zoom >= 1.0:
		zoom = floorf(zoom)
	_sprite.scale = Vector2(zoom, zoom)
	_sprite.position = (area / 2.0).round()
	_light.texture_scale = maxf(image_size.x, image_size.y) * zoom / LIGHT_TEXTURE_SIZE
	if _light.position == Vector2.ZERO:
		_light.position = _sprite.position - Vector2(image_size.x, image_size.y) * zoom * 0.25


func _on_preview_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		_light.position = motion.position


func _on_show_normals_toggled(on: bool) -> void:
	_sprite.texture = _normal_texture if on else _canvas_texture
	_ambient.visible = not on
	_light.visible = not on


func _on_confirmed() -> void:
	if _preview_timer.time_left > 0.0:
		_preview_timer.stop()
		_regenerate()
	var err: Error = Exporter.export_all(_source_path, _normal_image, _settings)
	if err == OK:
		var saved: String = Exporter.get_normal_path(_source_path)
		if _settings.create_canvas:
			saved += " and " + Exporter.get_canvas_path(_source_path)
		print("SaruChanNormals: saved %s." % saved)
	queue_free()
