extends Node3D
## 3D demo: a Sprite3D crate and a billboard AnimatedSprite3D gem, each with a NormalMap3D child,
## lit by a warm light orbiting around them and a cold light behind them (see `back_light`).


## Colour texture of the crate (its normal map, crate_n.png, is found by NormalMap3D).
const CRATE: Texture2D = preload("res://demo/crate.png")
## 4-frame gem strip (gem_n.png is found by NormalMap3D).
const GEM: Texture2D = preload("res://demo/gem.png")
## Seconds per turn of the orbiting light.
const ORBIT_TIME: float = 4.0

## Warm light that orbits the sprites.
var _orbit: OmniLight3D
## Time since the demo started.
var _time: float = 0.0


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.03, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.35, 0.5)
	env.ambient_light_energy = 0.25
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

	var camera := Camera3D.new()
	camera.position = Vector3(0, 0.9, 3.2)
	add_child(camera)

	var crate := Sprite3D.new()
	crate.texture = CRATE
	crate.pixel_size = 0.04
	crate.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	crate.shaded = true
	crate.position = Vector3(-0.9, 0.8, 0)
	crate.add_child(NormalMap3D.new())
	add_child(crate)

	var frames := SpriteFrames.new()
	frames.set_animation_speed(&"default", 6.0)
	for i in 4:
		var region := AtlasTexture.new()
		region.atlas = GEM
		region.region = Rect2(i * 24, 0, 24, 24)
		frames.add_frame(&"default", region)
	var gem := AnimatedSprite3D.new()
	gem.sprite_frames = frames
	gem.pixel_size = 0.05
	gem.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	gem.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	gem.shaded = true
	gem.position = Vector3(0.9, 0.8, 0)
	gem.add_child(NormalMap3D.new())
	add_child(gem)
	gem.play()

	_orbit = OmniLight3D.new()
	_orbit.light_color = Color(1.0, 0.8, 0.55)
	_orbit.light_energy = 3.0
	_orbit.omni_range = 4.0
	add_child(_orbit)

	var back := OmniLight3D.new()
	back.light_color = Color(0.4, 0.7, 1.0)
	back.light_energy = 1.2
	back.omni_range = 4.0
	back.position = Vector3(1.8, 0.8, -0.8)
	add_child(back)


func _process(delta: float) -> void:
	_time += delta
	var a: float = _time * TAU / ORBIT_TIME
	_orbit.position = Vector3(cos(a) * 1.8, 0.8 + sin(a * 2.0) * 0.5, 0.5 + sin(a) * 0.3)
