extends Node2D
## 2D demo: a Sprite2D with a CanvasTexture (colour + normal map) lit by a light that follows the mouse
## (or circles the crate on its own while the mouse is still).


## Colour texture of the crate.
const CRATE: Texture2D = preload("res://demo/crate.png")
## Normal map of the crate (made with the addon's generator).
const CRATE_N: Texture2D = preload("res://demo/crate_n.png")

## Seconds per turn of the light while the mouse is still.
const ORBIT_TIME: float = 4.0
## Seconds without mouse movement before the light starts circling again.
const IDLE_TIME: float = 2.0

## Light that follows the mouse.
var _light: PointLight2D
## Centre of the crate on screen.
var _centre: Vector2
## Time since the demo started.
var _time: float = 0.0
## Seconds since the mouse last moved.
var _idle: float = IDLE_TIME


func _ready() -> void:
	var dark := CanvasModulate.new()
	dark.color = Color(0.25, 0.25, 0.32)
	add_child(dark)

	var canvas := CanvasTexture.new()
	canvas.diffuse_texture = CRATE
	canvas.normal_texture = CRATE_N
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sprite := Sprite2D.new()
	sprite.texture = canvas
	sprite.scale = Vector2(8, 8)
	_centre = get_viewport_rect().size * 0.5
	sprite.position = _centre
	add_child(sprite)

	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1, 1, 1, 0))
	var glow := GradientTexture2D.new()
	glow.gradient = gradient
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	_light = PointLight2D.new()
	_light.texture = glow
	_light.texture_scale = 8.0
	_light.energy = 1.6
	_light.height = 60.0
	_light.color = Color(1.0, 0.85, 0.6)
	add_child(_light)

	var ui := CanvasLayer.new() # outside the CanvasModulate, so the text isn't darkened
	add_child(ui)
	var label := Label.new()
	label.text = "Move the mouse to move the light."
	label.position = Vector2(16, 16)
	ui.add_child(label)


func _unhandled_input(event: InputEvent) -> void:
	# only a mouse inside the window takes the light (a window can get motion events from outside)
	if event is InputEventMouseMotion and get_viewport_rect().has_point(get_global_mouse_position()):
		_idle = 0.0


func _process(delta: float) -> void:
	_time += delta
	_idle += delta
	if _idle < IDLE_TIME:
		_light.position = get_global_mouse_position()
	else:
		var a: float = _time * TAU / ORBIT_TIME
		_light.position = _centre + Vector2(cos(a), sin(a)) * 160.0
