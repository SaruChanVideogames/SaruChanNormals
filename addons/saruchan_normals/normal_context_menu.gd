@tool
extends EditorContextMenuPlugin
## Adds "Generate Normal Map..." when right-clicking a single PNG in the FileSystem dock.


const Dialog := preload("normal_map_dialog.gd")
const Exporter := preload("normal_exporter.gd")

## Text of the context menu entry.
const MENU_TEXT: String = "Generate Normal Map..."


func _popup_menu(paths: PackedStringArray) -> void:
	if paths.size() != 1:
		return
	var path: String = paths[0]
	if path.get_extension().to_lower() != "png" or Exporter.is_generated_file(path):
		return
	var icon: Texture2D = EditorInterface.get_editor_theme().get_icon("ImageTexture", "EditorIcons")
	add_context_menu_item(MENU_TEXT, _on_generate_selected, icon)


func _on_generate_selected(paths: Array) -> void:
	if paths.is_empty():
		return
	var dialog := Dialog.new()
	EditorInterface.get_base_control().add_child(dialog)
	if not dialog.setup(str(paths[0])):
		dialog.queue_free()
		return
	dialog.popup_centered(Vector2i(Dialog.DIALOG_SIZE * EditorInterface.get_editor_scale()))
