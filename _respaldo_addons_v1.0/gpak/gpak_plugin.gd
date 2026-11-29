@tool
extends EditorPlugin

const Builder = preload("gpak_builder.gd")
const AUTOLOAD := "GpakBoot"

var _dialog: AcceptDialog
var _log: RichTextLabel
var _last: Builder

func _enable_plugin() -> void:
	add_autoload_singleton(AUTOLOAD, "res://addons/gpak/gpak_boot.gd")
	_add_setting("gpak/boot/packs", PackedStringArray(["res://packs/*.gpak", "{exe}/packs/*.gpak"]), TYPE_PACKED_STRING_ARRAY)
	_add_setting("gpak/boot/mod_dirs", PackedStringArray(["{exe}/mods", "user://mods"]), TYPE_PACKED_STRING_ARRAY)
	_add_setting("gpak/boot/enable_mods", true, TYPE_BOOL)
	_add_setting("gpak/boot/run_in_editor", false, TYPE_BOOL)
	ProjectSettings.save()
	Builder.ensure_config()

func _disable_plugin() -> void:
	remove_autoload_singleton(AUTOLOAD)

func _enter_tree() -> void:
	add_tool_menu_item("GPAK: Construir paquetes", _on_build)
	add_tool_menu_item("GPAK: Construir y configurar exportación", _on_build_and_apply)
	add_tool_menu_item("GPAK: Abrir configuración (gpak_build.cfg)", _on_open_config)

	_dialog = AcceptDialog.new()
	_dialog.title = "GPAK"
	_dialog.min_size = Vector2i(720, 420)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.selection_enabled = true
	_log.fit_content = false
	_log.custom_minimum_size = Vector2(700, 360)
	_dialog.add_child(_log)
	EditorInterface.get_base_control().add_child(_dialog)

func _exit_tree() -> void:
	remove_tool_menu_item("GPAK: Construir paquetes")
	remove_tool_menu_item("GPAK: Construir y configurar exportación")
	remove_tool_menu_item("GPAK: Abrir configuración (gpak_build.cfg)")
	if _dialog:
		_dialog.queue_free()

func _add_setting(name: String, value, type: int) -> void:
	if not ProjectSettings.has_setting(name):
		ProjectSettings.set_setting(name, value)
	ProjectSettings.set_initial_value(name, value)
	ProjectSettings.add_property_info({"name": name, "type": type})

func _on_open_config() -> void:
	Builder.ensure_config()
	EditorInterface.get_resource_filesystem().scan()
	OS.shell_open(ProjectSettings.globalize_path(Builder.CONFIG_PATH))

func _on_build() -> void:
	_run_build(false)

func _on_build_and_apply() -> void:
	_run_build(true)

func _run_build(apply_export: bool) -> void:
	Builder.ensure_config()
	_last = Builder.new()
	var err := _last.build_all()
	if err == OK and apply_export:
		_last.apply_export_filters()
	_log.clear()
	_log.append_text("[b]%s[/b]\n\n" % ("Listo" if err == OK else "Error: " + error_string(err)))
	for l in _last.log_lines:
		_log.append_text(l + "\n")
	if not _last.warnings.is_empty():
		_log.append_text("\n[color=yellow][b]Avisos (%d)[/b][/color]\n" % _last.warnings.size())
		for w in _last.warnings:
			_log.append_text("• " + w + "\n")
	if not apply_export:
		_log.append_text("\n[i]Recuerda: usa \"Construir y configurar exportación\" para que el juego exportado incluya los .gpak y no duplique los archivos originales.[/i]\n")
	EditorInterface.get_resource_filesystem().scan()
	_dialog.popup_centered()
