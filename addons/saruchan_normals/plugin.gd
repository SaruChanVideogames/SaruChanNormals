@tool
extends EditorPlugin
## Registers the "Generate Normal Map" entry in the FileSystem context menu and the addon's
## project settings (Project Settings › Saruchan Normals; enable "Advanced Settings" if hidden).


const ContextMenu := preload("normal_context_menu.gd")
## Project settings of the addon (preloaded: the class name may not be registered yet on first enable).
const Config := preload("runtime/saruchan_normals_config.gd")

## Context menu plugin added to the FileSystem dock.
var _context_menu: EditorContextMenuPlugin


func _enter_tree() -> void:
	_add_setting(Config.SUFFIX_KEY, Config.DEFAULT_SUFFIX, TYPE_STRING)
	_add_setting(Config.FORCE_LOSSLESS_KEY, Config.DEFAULT_FORCE_LOSSLESS, TYPE_BOOL)
	_add_setting(Config.CANVAS_DEFAULT_KEY, Config.DEFAULT_CANVAS, TYPE_BOOL)
	_context_menu = ContextMenu.new()
	add_context_menu_plugin(EditorContextMenuPlugin.CONTEXT_SLOT_FILESYSTEM, _context_menu)


func _exit_tree() -> void:
	if _context_menu != null:
		remove_context_menu_plugin(_context_menu)
		_context_menu = null


## Adds a project setting (only if missing, so user values are kept) and marks its default.
func _add_setting(key: String, default_value: Variant, type: Variant.Type) -> void:
	if not ProjectSettings.has_setting(key):
		ProjectSettings.set_setting(key, default_value)
	ProjectSettings.set_initial_value(key, default_value)
	ProjectSettings.add_property_info({"name": key, "type": type})
	ProjectSettings.set_as_basic(key, true)
