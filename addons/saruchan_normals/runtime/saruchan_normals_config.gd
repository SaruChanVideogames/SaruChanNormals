@tool
class_name SaruChanNormalsConfig
extends RefCounted
## Project settings of the SaruChanNormals addon (Project Settings › Saruchan Normals).
## Safe to use in exported games: no editor-only API here.


## Setting: suffix added to a sprite sheet's name to find its normal map.
const SUFFIX_KEY: String = "saruchan_normals/general/normal_map_suffix"
## Setting: force lossless import (no mipmaps, no VRAM compression) on generated normal maps.
const FORCE_LOSSLESS_KEY: String = "saruchan_normals/import/force_lossless"
## Setting: new sheets also get a CanvasTexture (diffuse + normal) for 2D nodes.
const CANVAS_DEFAULT_KEY: String = "saruchan_normals/output/create_canvas_texture_by_default"

## Default normal map suffix: "hero.png" → "hero_n.png".
const DEFAULT_SUFFIX: String = "_n"
## Default of [constant FORCE_LOSSLESS_KEY].
const DEFAULT_FORCE_LOSSLESS: bool = true
## Default of [constant CANVAS_DEFAULT_KEY].
const DEFAULT_CANVAS: bool = false


## Suffix used to find and name normal maps.
static func get_suffix() -> String:
	var suffix: String = str(ProjectSettings.get_setting(SUFFIX_KEY, DEFAULT_SUFFIX))
	return suffix if suffix != "" else DEFAULT_SUFFIX


## True if generated normal maps get a forced lossless import.
static func get_force_lossless() -> bool:
	return bool(ProjectSettings.get_setting(FORCE_LOSSLESS_KEY, DEFAULT_FORCE_LOSSLESS))


## True if new sheets also get a CanvasTexture by default.
static func get_canvas_default() -> bool:
	return bool(ProjectSettings.get_setting(CANVAS_DEFAULT_KEY, DEFAULT_CANVAS))


## Path of the normal map that belongs to [param texture_path] ("" if the path is empty).
static func get_normal_path(texture_path: String) -> String:
	if texture_path == "":
		return ""
	return texture_path.get_basename() + get_suffix() + ".png"
