@tool
@icon("res://addons/saruchan_normals/icon.svg")
class_name NormalMap3D
extends Node
## Lights its parent [Sprite3D] or [AnimatedSprite3D] with normal maps, so a flat pixel art sprite
## gets volume from the scene lights.
##
## Add it as a child of the sprite. For every texture the sprite draws (a sheet, an [AtlasTexture]'s
## atlas or a single image) it looks for the normal map next to it: [code]hero.png[/code] →
## [code]hero_n.png[/code] (suffix in Project Settings › Saruchan Normals). Textures without one are lit
## flat. Flipping, billboard mode, modulate and [member SpriteBase3D.shaded] are followed.
##
## In the editor the material is applied straight to the renderer, so nothing is saved into the scene,
## and new or regenerated normal maps show up within a second.
##
## Limits: alpha is always cut at [member alpha_cut] (the sprite's own alpha cut mode is ignored) and
## the sprite's [member GeometryInstance3D.material_override] is replaced at runtime.


## Project settings of the addon.
const Config := preload("res://addons/saruchan_normals/runtime/saruchan_normals_config.gd")
## Shader used for the lit sprite.
const SHADER: Shader = preload("res://addons/saruchan_normals/runtime/normal_sprite_3d.gdshader")
## Editor only: seconds between normal map look-ups (to catch new or regenerated files).
const EDITOR_REFRESH: float = 1.0

## Use the normal maps. Off: the sprite is left with its own material.
@export var enabled: bool = true:
	set(value):
		enabled = value
		if is_inside_tree():
			_apply()
## How much the normal maps bend the light (0 = flat, 1 = as generated, more = exaggerated).
@export_range(0.0, 2.0, 0.01) var relief: float = 1.0:
	set(value):
		relief = value
		_set_param("relief", value)
## Lights behind the sprite still light it, mirrored to the front, times this.
## 0 = a flat card that only takes light from the front.
@export_range(0.0, 1.0, 0.01) var back_light: float = 0.8:
	set(value):
		back_light = value
		_set_param("back_light", value)
## Normal maps were exported with green pointing down (DirectX style). Godot uses green up.
@export var green_down: bool = false:
	set(value):
		green_down = value
		_set_param("green_down", value)
## Pixels with less alpha than this are cut.
@export_range(0.0, 1.0, 0.01) var alpha_cut: float = 0.5:
	set(value):
		alpha_cut = value
		_set_param("alpha_cut", value)
## Always show the sprite lit in the editor, even if its [member SpriteBase3D.shaded] is off
## (handy when a script only turns shading on at runtime).
@export var lit_in_editor: bool = true

## Material put on the sprite.
var _material: ShaderMaterial
## Sprite being lit (the parent).
var _sprite: SpriteBase3D
## Texture currently passed to the material (to skip redundant updates).
var _current_texture: Texture2D
## Normal map found for each texture path (null = none), so each file is looked up once.
var _normal_cache: Dictionary = {}
## Editor only: seconds until the next normal map look-up.
var _refresh_left: float = 0.0


# Applied on every tree entry, not just in _ready: the editor takes scenes out of the tree and puts them
# back (e.g. when opening them), and _exit_tree takes the material off.
func _enter_tree() -> void:
	_apply()


func _exit_tree() -> void:
	_detach()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PARENTED or what == NOTIFICATION_UNPARENTED:
		update_configuration_warnings()


func _get_configuration_warnings() -> PackedStringArray:
	if not get_parent() is SpriteBase3D:
		return PackedStringArray(["NormalMap3D must be a child of a Sprite3D or AnimatedSprite3D."])
	return PackedStringArray()


func _process(delta: float) -> void:
	if _material == null or _sprite == null:
		return
	if Engine.is_editor_hint():
		_refresh_left -= delta
		if _refresh_left <= 0.0:
			_refresh_left = EDITOR_REFRESH
			_normal_cache.clear() # a normal map may have been created or regenerated
			_current_texture = null
	_update_texture()
	_material.set_shader_parameter("flip_h", _sprite.flip_h)
	_material.set_shader_parameter("flip_v", _sprite.flip_v)
	_material.set_shader_parameter("billboard", _sprite.billboard)
	_material.set_shader_parameter("lit", _sprite.shaded or (lit_in_editor and Engine.is_editor_hint()))


## Builds the material and puts it on the parent sprite (or takes it off when disabled).
func _apply() -> void:
	_detach()
	_sprite = get_parent() as SpriteBase3D
	if not enabled or _sprite == null:
		return
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("relief", relief)
	_material.set_shader_parameter("back_light", back_light)
	_material.set_shader_parameter("green_down", green_down)
	_material.set_shader_parameter("alpha_cut", alpha_cut)
	if Engine.is_editor_hint():
		# straight to the renderer: a material_override set here would be saved into the scene
		RenderingServer.instance_geometry_set_material_override(_sprite.get_instance(), _material.get_rid())
	else:
		_sprite.material_override = _material
	_current_texture = null
	_process(0.0)


## Takes the material off the sprite.
func _detach() -> void:
	if _sprite != null and is_instance_valid(_sprite) and _material != null:
		if Engine.is_editor_hint():
			RenderingServer.instance_geometry_set_material_override(_sprite.get_instance(), RID())
		elif _sprite.material_override == _material:
			_sprite.material_override = null
	_material = null
	_current_texture = null


## Passes the texture the sprite is drawing now, and its normal map, to the material.
func _update_texture() -> void:
	var texture: Texture2D = _drawn_texture()
	if texture == _current_texture:
		return
	_current_texture = texture
	_material.set_shader_parameter("albedo_texture", texture)
	var normal: Texture2D = _normal_for(texture)
	_material.set_shader_parameter("normal_texture", normal)
	_material.set_shader_parameter("use_normal_map", normal != null)


## The whole texture the sprite samples from this frame (an AtlasTexture's atlas, not the region).
func _drawn_texture() -> Texture2D:
	var texture: Texture2D = null
	if _sprite is AnimatedSprite3D:
		var animated := _sprite as AnimatedSprite3D
		var frames: SpriteFrames = animated.sprite_frames
		if frames != null and frames.has_animation(animated.animation) \
				and animated.frame < frames.get_frame_count(animated.animation):
			texture = frames.get_frame_texture(animated.animation, animated.frame)
	elif _sprite is Sprite3D:
		texture = (_sprite as Sprite3D).texture
	while texture is AtlasTexture:
		texture = (texture as AtlasTexture).atlas
	return texture


## Normal map that sits next to [param texture], or null.
func _normal_for(texture: Texture2D) -> Texture2D:
	if texture == null or texture.resource_path == "":
		return null
	var path: String = texture.resource_path
	if not _normal_cache.has(path):
		var normal_path: String = Config.get_normal_path(path)
		_normal_cache[path] = load(normal_path) if ResourceLoader.exists(normal_path) else null
	return _normal_cache[path]


func _set_param(param: String, value: Variant) -> void:
	if _material != null:
		_material.set_shader_parameter(param, value)
