@tool
extends EditorScript
## Draws the demo sprites (a crate and a 4-frame spinning gem) and their normal maps.
## Run it from the Script editor (File › Run) or headless; the art is procedural so the demo
## ships no third-party pixels.


## Folder the demo files are written to.
const DIR: String = "res://demo/"


func _run() -> void:
	make_all()


## Writes crate.png, gem.png and their normal maps with the addon's generator.
static func make_all() -> void:
	var Generator: Script = load("res://addons/saruchan_normals/normal_generator.gd")
	var Settings: Script = load("res://addons/saruchan_normals/normal_settings.gd")
	var crate: Image = _crate()
	crate.save_png(DIR + "crate.png")
	var s = Settings.new()
	s.bevel_width = 2.0
	s.strength = 2.0
	s.luminance_mix = 0.35
	Generator.generate(crate, s).save_png(DIR + "crate_n.png")
	var gem: Image = _gem_strip()
	gem.save_png(DIR + "gem.png")
	s = Settings.new()
	s.hframes = 4
	s.bevel_width = 3.0
	s.strength = 2.5
	Generator.generate(gem, s).save_png(DIR + "gem_n.png")


## 32×32 wooden crate with planks and a frame.
static func _crate() -> Image:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var dark := Color("5a3a22")
	var mid := Color("8a5a32")
	var light := Color("b07a46")
	for y in range(2, 30):
		for x in range(2, 30):
			var c := mid if (y / 6) % 2 == 0 else light
			if x < 5 or x > 26 or y < 5 or y > 26:
				c = dark # frame
			elif absi(x - y) <= 1 or absi(x - (31 - y)) <= 1:
				c = dark.lightened(0.15) # cross braces
			img.set_pixel(x, y, c)
	return img


## 4 frames of 24×24: a gem that narrows and widens as if spinning.
static func _gem_strip() -> Image:
	var img := Image.create(96, 24, false, Image.FORMAT_RGBA8)
	var widths: Array[int] = [9, 6, 2, 6]
	for f in 4:
		var w: int = widths[f]
		for y in range(2, 22):
			var half: float = w * (1.0 - absf(y - 9.0) / (13.0 if y > 9 else 8.0))
			for x in range(-w, w + 1):
				if absf(x) <= half:
					var t: float = (x + w) / float(2 * w + 1)
					var c := Color("3aa0ff").lerp(Color("b8f0ff"), t * 0.7 + (0.3 if y < 9 else 0.0))
					img.set_pixel(f * 24 + 12 + x, y, c)
	return img
