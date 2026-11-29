extends Control
## Escena que abre el botón "Probar" del editor de menús.

var _log: Label

func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://menu_preview.cfg") != OK:
		return
	var path: String = cfg.get_value("preview", "menu", "")
	var platform: String = cfg.get_value("preview", "platform", "windows")
	var res: Vector2 = cfg.get_value("preview", "resolution", Vector2(1920, 1080))
	UIPlatform.override_tags = UIPlatform.tags_for(platform)
	UIStrings.load_all()
	UIStrings.set_language(cfg.get_value("preview", "language", UIStrings.language))

	# Ventana con la misma proporción que la pantalla elegida
	if not OS.has_feature("web") and DisplayServer.get_name() != "headless":
		var usable := Vector2(DisplayServer.screen_get_usable_rect().size) * 0.85
		var k: float = min(usable.x / res.x, usable.y / res.y, 1.0)
		var win := get_window()
		win.size = Vector2i(res * k)
		win.move_to_center()
		win.title = "Vista previa: %s (%s)" % [path.get_file(), UIPlatform.LABELS.get(platform, platform)]

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var menu := UIMenu.open(path, self)
	menu.action.connect(_on_action)

	_log = Label.new()
	_log.position = Vector2(10, 8)
	_log.add_theme_font_size_override("font_size", 14)
	_log.add_theme_color_override("font_outline_color", Color.BLACK)
	_log.add_theme_constant_override("outline_size", 4)
	_log.text = "Vista previa — %s — idioma: %s\nLas acciones aparecen aquí. Cambia el tamaño de la ventana para ver cómo se adapta." % [UIPlatform.LABELS.get(platform, platform), UIStrings.language]
	add_child(_log)

func _on_action(action_name: String, id: String, value) -> void:
	var line := "→ acción \"%s\" (elemento %s)%s" % [action_name, id if id != "" else "-", "" if value == null else " valor: " + str(value)]
	print(line)
	var lines := _log.text.split("\n")
	lines.append(line)
	_log.text = "\n".join(lines.slice(max(0, lines.size() - 8)))
