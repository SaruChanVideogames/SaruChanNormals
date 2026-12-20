@tool
extends RefCounted
## Parameters used to build a normal map from a sprite sheet.


## Shape of the height ramp that goes from the sprite outline to its inside.
enum Profile {
	ROUND, ## Pillow-like curve: steep at the outline, flat towards the inside.
	LINEAR, ## Constant slope across the whole bevel.
}

## What the generator assumes lies beyond the edges of each frame.
enum EdgeMode {
	OUTLINE, ## Empty space: sprites touching the frame edge get a bevel there (characters, props).
	CLAMP, ## The edge pixels continue outwards: no bevel at the frame edge (single tiles).
	WRAP, ## The frame repeats on every side: seamless normals for tileable textures.
}

## Number of frame columns in the sheet (same meaning as Sprite2D.hframes).
var hframes: int = 1
## Number of frame rows in the sheet (same meaning as Sprite2D.vframes).
var vframes: int = 1
## Bevel width in pixels measured from the outline. 0 disables the bevel.
var bevel_width: float = 2.0
## Shape of the bevel ramp.
var profile: Profile = Profile.ROUND
## How the frame borders are treated.
var edge_mode: EdgeMode = EdgeMode.OUTLINE
## Multiplier applied to the height gradient; higher values give steeper normals.
var strength: float = 2.0
## How much the pixel brightness adds to the height (0 = ignore colours).
var luminance_mix: float = 0.2
## If true, dark pixels stick out and light pixels sink.
var invert_luminance: bool = false
## If true, writes DirectX-style normals (green pointing down) instead of OpenGL.
var invert_y: bool = false
## If true, also saves a CanvasTexture (diffuse + normal) for 2D nodes. 3D sprites read the PNG directly.
var create_canvas: bool = false


## Returns the settings as a JSON-friendly dictionary.
func to_dict() -> Dictionary:
	return {
		"hframes": hframes,
		"vframes": vframes,
		"bevel_width": bevel_width,
		"profile": profile,
		"edge_mode": edge_mode,
		"strength": strength,
		"luminance_mix": luminance_mix,
		"invert_luminance": invert_luminance,
		"invert_y": invert_y,
		"create_canvas": create_canvas,
	}


## Overwrites the settings with the values found in [param data]; missing keys keep their value.
func apply_dict(data: Dictionary) -> void:
	hframes = maxi(1, int(data.get("hframes", hframes)))
	vframes = maxi(1, int(data.get("vframes", vframes)))
	bevel_width = maxf(0.0, float(data.get("bevel_width", bevel_width)))
	profile = clampi(int(data.get("profile", profile)), 0, Profile.size() - 1) as Profile
	edge_mode = clampi(int(data.get("edge_mode", edge_mode)), 0, EdgeMode.size() - 1) as EdgeMode
	strength = float(data.get("strength", strength))
	luminance_mix = float(data.get("luminance_mix", luminance_mix))
	invert_luminance = bool(data.get("invert_luminance", invert_luminance))
	invert_y = bool(data.get("invert_y", invert_y))
	create_canvas = bool(data.get("create_canvas", create_canvas))
