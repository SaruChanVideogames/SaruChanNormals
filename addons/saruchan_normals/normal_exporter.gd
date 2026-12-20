@tool
extends RefCounted
## Reads and writes the files that sit next to a sprite sheet (suffix from the project settings,
## [code]_n[/code] by default): [code]name_n.png[/code] (normal map), [code]name_n.json[/code] (settings) and
## [code]name_canvas.tres[/code] (CanvasTexture with diffuse + normal, only if asked for).


const Settings := preload("normal_settings.gd")
## Project settings of the addon (preloaded: the class name may not be registered yet on first enable).
const Config := preload("runtime/saruchan_normals_config.gd")

## Suffix of the generated CanvasTexture.
const CANVAS_SUFFIX: String = "_canvas"
## Import parameters forced on the normal map: exact pixels, no mipmaps, and no switch to VRAM
## compression when Godot notices the texture is used in 3D (its 4x4 blocks would blur the normals).
const IMPORT_PARAMS: Dictionary = {
	"compress/mode": 0,
	"compress/normal_map": 0,
	"mipmaps/generate": false,
	"detect_3d/compress_to": 0,
}


## Path of the normal map PNG for [param source_path].
static func get_normal_path(source_path: String) -> String:
	return Config.get_normal_path(source_path)


## Path of the JSON settings for [param source_path].
static func get_settings_path(source_path: String) -> String:
	return source_path.get_basename() + Config.get_suffix() + ".json"


## Path of the CanvasTexture resource for [param source_path].
static func get_canvas_path(source_path: String) -> String:
	return source_path.get_basename() + CANVAS_SUFFIX + ".tres"


## True if [param path] looks like a normal map made by this addon.
static func is_generated_file(path: String) -> bool:
	return path.get_basename().ends_with(Config.get_suffix())


## True if settings were already saved for [param source_path].
static func has_settings(source_path: String) -> bool:
	return FileAccess.file_exists(get_settings_path(source_path))


## Settings saved for [param source_path], or defaults if there are none.
static func load_settings(source_path: String) -> Settings:
	var settings := Settings.new()
	settings.create_canvas = Config.get_canvas_default()
	var path: String = get_settings_path(source_path)
	if not FileAccess.file_exists(path):
		return settings
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary:
		settings.apply_dict(data)
	else:
		push_warning("SaruChanNormals: could not parse %s, using defaults." % path)
	return settings


## Saves the normal map, its settings and (if enabled) the CanvasTexture, then imports them.
## Returns OK or the first error found.
static func export_all(source_path: String, normal: Image, settings: Settings) -> Error:
	var normal_path: String = get_normal_path(source_path)
	var err: Error = normal.save_png(ProjectSettings.globalize_path(normal_path))
	if err != OK:
		push_error("SaruChanNormals: could not save %s (%s)." % [normal_path, error_string(err)])
		return err

	var file := FileAccess.open(get_settings_path(source_path), FileAccess.WRITE)
	if file == null:
		push_warning("SaruChanNormals: could not save settings (%s)." % error_string(FileAccess.get_open_error()))
	else:
		file.store_string(JSON.stringify(settings.to_dict(), "\t"))
		file.close()

	if Config.get_force_lossless():
		_write_import_params(normal_path)
	var file_system: EditorFileSystem = EditorInterface.get_resource_filesystem()
	file_system.update_file(normal_path)
	file_system.update_file(get_settings_path(source_path))
	file_system.reimport_files(PackedStringArray([normal_path]))
	if not settings.create_canvas:
		return OK
	return _save_canvas_texture(source_path)


## Writes [constant IMPORT_PARAMS] into the .import file of [param path] (creating it the first
## time), keeping every other value, so the next reimport uses them.
static func _write_import_params(path: String) -> void:
	var import_path: String = path + ".import"
	var config := ConfigFile.new()
	if FileAccess.file_exists(import_path):
		config.load(import_path)
	if not config.has_section_key("remap", "importer"):
		config.set_value("remap", "importer", "texture")
		config.set_value("remap", "type", "CompressedTexture2D")
	for key: String in IMPORT_PARAMS:
		config.set_value("params", key, IMPORT_PARAMS[key])
	var err: Error = config.save(import_path)
	if err != OK:
		push_warning("SaruChanNormals: could not write %s (%s)." % [import_path, error_string(err)])


## Creates or updates the CanvasTexture so existing references to it keep working.
static func _save_canvas_texture(source_path: String) -> Error:
	var diffuse := load(source_path) as Texture2D
	var normal := load(get_normal_path(source_path)) as Texture2D
	if diffuse == null or normal == null:
		push_error("SaruChanNormals: textures not imported yet; CanvasTexture not created.")
		return ERR_CANT_ACQUIRE_RESOURCE

	var canvas_path: String = get_canvas_path(source_path)
	var canvas: CanvasTexture = null
	if ResourceLoader.exists(canvas_path):
		canvas = load(canvas_path) as CanvasTexture
	if canvas == null:
		canvas = CanvasTexture.new()
	canvas.diffuse_texture = diffuse
	canvas.normal_texture = normal
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var err: Error = ResourceSaver.save(canvas, canvas_path)
	if err != OK:
		push_error("SaruChanNormals: could not save %s (%s)." % [canvas_path, error_string(err)])
		return err
	EditorInterface.get_resource_filesystem().update_file(canvas_path)
	return OK
