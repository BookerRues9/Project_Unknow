@tool
extends VBoxContainer
## Pestaña "Menús" del editor de Godot.

const Canvas = preload("menu_canvas.gd")
const Inspector = preload("menu_inspector.gd")
const PREVIEW_SCENE := "res://addons/menu_designer/preview/menu_preview.tscn"
const PREVIEW_CFG := "user://menu_preview.cfg"
const MENUS_DIR := "res://menus"

const TYPE_NAMES := {
	"button": "Botón", "label": "Texto", "image": "Imagen", "panel": "Panel",
	"slider": "Barra", "toggle": "Interruptor", "dropdown": "Desplegable", "input": "Campo texto",
	"scene": "Escena 3D", "tabs": "Pestañas", "list": "Lista con scroll", "selector": "Selector < >",
}
const TYPE_ICONS := {
	"button": "Button", "label": "Label", "image": "TextureRect", "panel": "Panel",
	"slider": "HSlider", "toggle": "CheckButton", "dropdown": "OptionButton", "input": "LineEdit",
	"scene": "Node3D", "tabs": "TabBar", "list": "ScrollContainer", "selector": "OptionButton",
}
const DEFAULTS := {
	"button": {"text": "", "size": [460, 90], "font_size": 38, "color": "#ffffff", "bg_color": "#3a6df0", "radius": 14, "action": ""},
	"label": {"text": "", "size": [600, 80], "font_size": 40, "color": "#ffffff"},
	"image": {"texture": "", "size": [256, 256]},
	"panel": {"size": [800, 600], "bg_color": "#1b2033ee", "radius": 24},
	"slider": {"size": [400, 50], "min": 0.0, "max": 1.0, "step": 0.05, "value": 1.0, "action": ""},
	"toggle": {"text": "", "size": [500, 70], "font_size": 34, "color": "#ffffff", "action": ""},
	"dropdown": {"options": [], "size": [400, 64], "font_size": 30, "color": "#ffffff", "action": ""},
	"input": {"text": "", "size": [500, 70], "font_size": 32, "color": "#ffffff", "action": "", "align": "left"},
	"scene": {"scene": "", "size": [100, 100], "size_mode": ["%", "%"], "z": -10, "transparent": false},
	"list": {"size": [1100, 600], "bg_color": "#262626", "highlight_color": "#e01e00", "row_height": 70, "row_spacing": 4, "list_padding": 8},
	"selector": {"text": "", "options": ["opcion_1", "opcion_2"], "size": [700, 70], "font_size": 34, "color": "#ffffff", "action": ""},
	"tabs": {"tabs": [{"text": "Video", "page": "video"}, {"text": "Audio", "page": "audio"}, {"text": "Controles", "page": "controles"}],
		"size": [900, 70], "font_size": 30, "color": "#ffffff", "bg_color": "#2b3350", "tab_selected_color": "#3a6df0", "radius": 10, "tab_spacing": 8, "action": ""},
}
const RESOLUTIONS := [
	["PC 16:9 — 1920×1080", 1920, 1080],
	["PC 16:9 — 1280×720", 1280, 720],
	["Ultrapanorámico 21:9 — 2560×1080", 2560, 1080],
	["Steam Deck 16:10 — 1280×800", 1280, 800],
	["Switch — 1280×720", 1280, 720],
	["Móvil horizontal 20:9 — 2400×1080", 2400, 1080],
	["iPhone horizontal — 2796×1290", 2796, 1290],
	["Tablet 4:3 — 2048×1536", 2048, 1536],
	["Móvil vertical 9:20 — 1080×2400", 1080, 2400],
	["Monitor 4:3 — 1024×768", 1024, 768],
]
const VARIATIONS := ["", "mobile", "desktop", "console", "android", "ios", "windows", "linux", "macos", "switch", "playstation", "xbox", "web"]
const VARIATION_PREVIEW := {"mobile": "android", "desktop": "windows", "console": "switch"}

var data := {}
var file_path := ""
var selected_id := ""
var variation := ""
var dirty := false
var _last_page := ""

var canvas: Canvas
var inspector: Inspector
var _undo: Array[String] = []
var _redo: Array[String] = []
var _pending := ""

var _menus_list: ItemList
var _el_list: ItemList
var _status: Label
var _res_opt: OptionButton
var _plat_opt: OptionButton
var _lang_opt: OptionButton
var _var_opt: OptionButton
var _ctx: PopupMenu
var _file_dlg: EditorFileDialog
var _pick_dlg: EditorFileDialog
var _pick_cb: Callable
var _text_dlg: ConfirmationDialog
var _text_key: LineEdit
var _text_fields := {}
var _text_box: VBoxContainer
var _confirm: ConfirmationDialog
var _confirm_cb: Callable

func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIStrings.load_all(ProjectSettings.get_setting("menu_designer/strings_dir", "res://lang"))
	_build_ui()
	new_menu(false)
	_refresh_menus_list()

# ================================================================== interfaz

func _icon(n: String) -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon(n, "EditorIcons")

func _tool_btn(text: String, icon: String, cb: Callable, tip: String = "") -> Button:
	var b := Button.new()
	b.text = text
	b.icon = _icon(icon) if icon != "" else null
	b.flat = true
	b.tooltip_text = tip
	b.pressed.connect(cb)
	return b

func _foldable(title: String, content: Control, start_open: bool = true) -> VBoxContainer:
	# Sección con encabezado que pliega/despliega su contenido para ahorrar espacio.
	var box := VBoxContainer.new()
	var head := Button.new()
	head.flat = true
	head.toggle_mode = true
	head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.button_pressed = start_open
	head.add_theme_color_override("font_color", EditorInterface.get_editor_theme().get_color("accent_color", "Editor"))
	head.toggled.connect(func(on):
		content.visible = on
		head.text = ("▾ " if on else "▸ ") + title)
	content.visible = start_open
	head.text = ("▾ " if start_open else "▸ ") + title
	box.add_child(head)
	box.add_child(content)
	return box

func _build_ui() -> void:
	# --- barra superior
	# HFlowContainer: si la ventana es estrecha, la barra pasa a dos filas
	var bar := HFlowContainer.new()
	add_child(bar)
	bar.add_child(_tool_btn("Nuevo", "New", func(): _ask_discard(func(): new_menu(true)), "Menú nuevo"))
	bar.add_child(_tool_btn("Abrir", "Load", func(): _ask_discard(_open_dialog)))
	bar.add_child(_tool_btn("Guardar", "Save", save, "Ctrl+S"))
	bar.add_child(_tool_btn("Guardar como", "", _save_as_dialog))
	bar.add_child(VSeparator.new())
	bar.add_child(_tool_btn("", "UndoRedo", undo, "Deshacer (Ctrl+Z)"))
	bar.add_child(_tool_btn("", "Reload", redo, "Rehacer (Ctrl+Y)"))
	bar.add_child(VSeparator.new())

	bar.add_child(_lbl("Pantalla:"))
	_res_opt = OptionButton.new()
	_res_opt.fit_to_longest_item = false
	_res_opt.custom_minimum_size.x = 150
	_res_opt.clip_text = true
	for r in RESOLUTIONS:
		_res_opt.add_item(r[0])
	_res_opt.item_selected.connect(func(i): canvas.set_resolution(Vector2(RESOLUTIONS[i][1], RESOLUTIONS[i][2])))
	_res_opt.tooltip_text = "Cambia la pantalla para ver cómo se adapta el menú"
	bar.add_child(_res_opt)

	bar.add_child(_lbl("Ver como:"))
	_plat_opt = OptionButton.new()
	for p in UIPlatform.PREVIEWS:
		_plat_opt.add_item(UIPlatform.LABELS[p])
	_plat_opt.item_selected.connect(func(_i): _apply_preview_platform())
	bar.add_child(_plat_opt)

	bar.add_child(_lbl("Idioma:"))
	_lang_opt = OptionButton.new()
	_lang_opt.item_selected.connect(func(i): UIStrings.set_language(_lang_opt.get_item_text(i)); canvas.refresh(true); inspector.rebuild())
	bar.add_child(_lang_opt)
	_refresh_languages()

	bar.add_child(VSeparator.new())
	bar.add_child(_lbl("Editar para:"))
	_var_opt = OptionButton.new()
	for v in VARIATIONS:
		_var_opt.add_item("Todas (base)" if v == "" else UIPlatform.LABELS[v])
	_var_opt.tooltip_text = "Elige una plataforma para hacer cambios solo para ella\n(p. ej. botones más grandes en móvil)."
	_var_opt.item_selected.connect(_on_variation)
	bar.add_child(_var_opt)

	bar.add_child(VSeparator.new())
	var grid := CheckBox.new()
	grid.text = "Cuadrícula"
	grid.button_pressed = true
	grid.toggled.connect(func(v): canvas.show_grid = v; canvas.queue_redraw())
	bar.add_child(grid)
	var snap := CheckBox.new()
	snap.text = "Imán"
	snap.tooltip_text = "Ajustar a pasos de 10 (mantén Alt para mover libre)"
	snap.button_pressed = true
	snap.toggled.connect(func(v): canvas.snap = v)
	bar.add_child(snap)
	bar.add_child(_tool_btn("Poner en escena", "Add", put_in_scene, "Agrega este menú como nodo UIMenu dentro del nodo Control\nseleccionado en tu escena (o en la raíz si no hay ninguno)."))
	bar.add_child(_tool_btn("Animar", "Animation", func(): canvas.menu.preview_intro(), "Ver la animación de entrada aquí en el editor"))
	var play := _tool_btn("Probar", "Play", play_preview, "Abre el menú en una ventana de juego con la plataforma e idioma elegidos")
	play.flat = false
	bar.add_child(play)

	# --- cuerpo
	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(split)

	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 250
	split.add_child(left)
	var add_grid := GridContainer.new()
	add_grid.columns = 2
	for t in ["button", "label", "image", "panel", "slider", "toggle", "dropdown", "input", "tabs", "scene", "list", "selector"]:
		var b := Button.new()
		b.text = TYPE_NAMES[t]
		b.icon = _icon(TYPE_ICONS[t])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func(): add_element(t))
		add_grid.add_child(b)
	left.add_child(_foldable("Agregar", add_grid, true))

	var el_head := HBoxContainer.new()
	el_head.add_child(_section("Elementos"))
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	el_head.add_child(sp)
	el_head.add_child(_tool_btn("", "MoveUp", func(): move_selected(-1), "Mover atrás (se dibuja antes)"))
	el_head.add_child(_tool_btn("", "MoveDown", func(): move_selected(1), "Mover adelante (se dibuja encima)"))
	el_head.add_child(_tool_btn("", "Duplicate", duplicate_selected, "Duplicar (Ctrl+D)"))
	el_head.add_child(_tool_btn("", "Remove", delete_selected, "Eliminar (Supr)"))
	left.add_child(el_head)
	_el_list = ItemList.new()
	_el_list.custom_minimum_size.y = 150
	_el_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_el_list.item_selected.connect(func(i): select(_el_list.get_item_metadata(i)))
	left.add_child(_el_list)

	_menus_list = ItemList.new()
	_menus_list.custom_minimum_size.y = 100
	_menus_list.item_activated.connect(func(i):
		var p: String = _menus_list.get_item_metadata(i)
		_ask_discard(func(): open_menu(p)))
	_menus_list.tooltip_text = "Doble clic para abrir"
	left.add_child(_foldable("Menús en " + MENUS_DIR, _menus_list, false))

	# HSplitContainer solo admite 2 hijos: [izquierda | [centro | derecha]]
	var split2 := HSplitContainer.new()
	split2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(split2)
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split2.add_child(center)
	canvas = Canvas.new()
	canvas.ed = self
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.add_child(canvas)
	_status = Label.new()
	_status.clip_text = true
	center.add_child(_status)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 320
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split2.add_child(scroll)
	inspector = Inspector.new()
	inspector.ed = self
	inspector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inspector)

	# --- diálogos
	_ctx = PopupMenu.new()
	_ctx.add_item("Duplicar", 0)
	_ctx.add_item("Eliminar", 1)
	_ctx.add_separator()
	_ctx.add_item("Traer al frente", 2)
	_ctx.add_item("Enviar al fondo", 3)
	_ctx.add_separator()
	_ctx.add_item("Centrar en pantalla", 4)
	_ctx.id_pressed.connect(_on_ctx)
	add_child(_ctx)

	_file_dlg = EditorFileDialog.new()
	_file_dlg.access = EditorFileDialog.ACCESS_RESOURCES
	_file_dlg.add_filter("*.json", "Menú")
	_file_dlg.file_selected.connect(_on_file_selected)
	add_child(_file_dlg)

	_pick_dlg = EditorFileDialog.new()
	_pick_dlg.access = EditorFileDialog.ACCESS_RESOURCES
	_pick_dlg.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	_pick_dlg.file_selected.connect(func(p): if _pick_cb.is_valid(): _pick_cb.call(p))
	add_child(_pick_dlg)

	_text_dlg = ConfirmationDialog.new()
	_text_dlg.title = "Editar texto"
	_text_dlg.min_size = Vector2i(520, 200)
	var tv := VBoxContainer.new()
	var kh := HBoxContainer.new()
	kh.add_child(_lbl("Clave:"))
	_text_key = LineEdit.new()
	_text_key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text_key.placeholder_text = "menu.jugar"
	kh.add_child(_text_key)
	tv.add_child(kh)
	_text_box = VBoxContainer.new()
	tv.add_child(_text_box)
	_text_dlg.add_child(tv)
	_text_dlg.confirmed.connect(_on_text_confirmed)
	add_child(_text_dlg)

	_confirm = ConfirmationDialog.new()
	_confirm.dialog_text = "Hay cambios sin guardar. ¿Descartarlos?"
	_confirm.confirmed.connect(func(): if _confirm_cb.is_valid(): _confirm_cb.call())
	add_child(_confirm)

func _lbl(t: String) -> Label:
	var l := Label.new()
	l.text = t
	return l

func _section(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", EditorInterface.get_editor_theme().get_color("accent_color", "Editor"))
	return l

# ================================================================== archivos

func new_menu(select_none: bool = true) -> void:
	data = {
		"version": 1, "name": "menu", "reference": [1920, 1080], "scale_mode": "fit",
		"safe_area": true, "background": "#11131c", "platform_scale": {}, "elements": [],
	}
	file_path = ""
	selected_id = ""
	_undo.clear()
	_redo.clear()
	dirty = false
	refresh(true)

func open_menu(path: String) -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Editor de menús: %s no es un menú válido" % path)
		return
	data = parsed
	if not data.has("elements"):
		data["elements"] = []
	file_path = path
	selected_id = ""
	_undo.clear()
	_redo.clear()
	dirty = false
	refresh(true)

func save() -> void:
	if file_path == "":
		_save_as_dialog()
		return
	_write(file_path)

func _write(path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("No se pudo guardar %s" % path)
		return
	f.store_string(JSON.stringify(data, "\t", false))
	f.close()
	file_path = path
	dirty = false
	EditorInterface.get_resource_filesystem().update_file(path)
	_refresh_menus_list()
	_update_status()

func _open_dialog() -> void:
	_file_dlg.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	_file_dlg.title = "Abrir menú"
	_file_dlg.current_dir = MENUS_DIR
	_file_dlg.popup_file_dialog()

func _save_as_dialog() -> void:
	DirAccess.make_dir_recursive_absolute(MENUS_DIR)
	_file_dlg.file_mode = EditorFileDialog.FILE_MODE_SAVE_FILE
	_file_dlg.title = "Guardar menú"
	_file_dlg.current_dir = MENUS_DIR
	_file_dlg.current_file = str(data.get("name", "menu")) + ".json"
	_file_dlg.popup_file_dialog()

func _on_file_selected(p: String) -> void:
	if _file_dlg.file_mode == EditorFileDialog.FILE_MODE_SAVE_FILE:
		if data.get("name", "menu") == "menu":
			data["name"] = p.get_file().get_basename()
		_write(p)
	else:
		open_menu(p)

func _ask_discard(cb: Callable) -> void:
	if not dirty:
		cb.call()
		return
	_confirm_cb = cb
	_confirm.popup_centered()

func pick_file(filters: String, cb: Callable) -> void:
	_pick_cb = cb
	_pick_dlg.clear_filters()
	for f in filters.split(","):
		_pick_dlg.add_filter(f.strip_edges())
	_pick_dlg.popup_file_dialog()

func _refresh_menus_list() -> void:
	if _menus_list == null:
		return
	_menus_list.clear()
	var d := DirAccess.open(MENUS_DIR)
	if d == null:
		return
	for f in d.get_files():
		if f.get_extension() == "json":
			var i := _menus_list.add_item(f.get_basename(), _icon("ControlLayout"))
			_menus_list.set_item_metadata(i, MENUS_DIR.path_join(f))

func _refresh_languages() -> void:
	_lang_opt.clear()
	var langs := UIStrings.available_languages()
	for l in langs:
		_lang_opt.add_item(l)
		if l == UIStrings.language:
			_lang_opt.select(_lang_opt.item_count - 1)
	if langs.is_empty():
		_lang_opt.add_item("(sin textos)")
		_lang_opt.disabled = true
	else:
		_lang_opt.disabled = false

# ================================================================== datos

func elements() -> Array:
	return data.get("elements", [])

func find(id: String) -> Dictionary:
	for el in elements():
		if el.get("id", "") == id:
			return el
	return {}

func get_selected() -> Dictionary:
	return find(selected_id) if selected_id != "" else {}

func preview_tags() -> PackedStringArray:
	var p: String = UIPlatform.PREVIEWS[_plat_opt.selected] if _plat_opt else "windows"
	return UIPlatform.tags_for(p)

## Valor efectivo de una propiedad (con la variación de plataforma aplicada).
func get_prop(el: Dictionary, key: String, def = null):
	return UIMenu.get_prop(el, key, def, preview_tags())

## Guarda una propiedad.
## - Con "Editar para" en una plataforma: va a overrides[esa plataforma].
## - En modo base: va a donde viene el valor que se ve en pantalla. Si la vista
##   previa usa una variación para esa propiedad, se edita la variación (así lo
##   que arrastras es lo que cambia); si no, el valor base.
func set_prop(el: Dictionary, key: String, value) -> void:
	if key in ["id", "type", "action", "platforms", "overrides"]:
		el[key] = value
		return
	var target := variation if variation != "" else UIMenu.prop_source(el, key, preview_tags())
	if target == "":
		el[key] = value
		return
	var ov: Dictionary = el.get("overrides", {})
	var v: Dictionary = ov.get(target, {})
	v[key] = value
	ov[target] = v
	el["overrides"] = ov

func begin_change() -> void:
	if _pending == "":
		_pending = JSON.stringify(data)

func end_change() -> void:
	if _pending == "":
		return
	if JSON.stringify(data) != _pending:
		_undo.append(_pending)
		if _undo.size() > 200:
			_undo.pop_front()
		_redo.clear()
		mark_dirty()
	_pending = ""

func mark_dirty() -> void:
	dirty = true
	_update_status()

func undo() -> void:
	if _undo.is_empty():
		return
	_redo.append(JSON.stringify(data))
	data = JSON.parse_string(_undo.pop_back())
	mark_dirty()
	refresh(true)

func redo() -> void:
	if _redo.is_empty():
		return
	_undo.append(JSON.stringify(data))
	data = JSON.parse_string(_redo.pop_back())
	mark_dirty()
	refresh(true)

func _unique_id(base: String) -> String:
	var n := 1
	var id := base
	while not find(id).is_empty():
		n += 1
		id = "%s_%d" % [base, n]
	return id

## Agrega un elemento. pos: punto del menú (en píxeles de la resolución
## actual) donde centrarlo; si se omite, va al centro de la pantalla.
func add_element(type: String, pos = null, extra: Dictionary = {}) -> void:
	var base: String = {"button": "boton", "label": "texto", "image": "imagen", "panel": "panel",
		"slider": "barra", "toggle": "interruptor", "dropdown": "lista", "input": "campo", "scene": "escena", "tabs": "pestanas", "list": "lista_scroll", "selector": "selector"}[type]
	var el := {"id": _unique_id(base), "type": type, "anchor": [0.5, 0.5], "offset": [0, 0], "size_mode": ["px", "px"]}
	el.merge(DEFAULTS[type].duplicate(true), true)
	el.merge(extra, true)
	# Si estás viendo una pestaña, lo nuevo va a esa página
	if type != "tabs" and _last_page != "" and all_pages().has(_last_page) and not extra.has("page"):
		el["page"] = _last_page
	if type == "image" and el.get("texture", "") != "":
		var tex = load(el.texture)
		if tex is Texture2D:
			var ts: Vector2 = tex.get_size()
			el["size"] = [ts.x, ts.y]
	var m: UIMenu = canvas.menu
	if pos is Vector2:
		var o: Vector2 = (pos - m.layout_area.position - Vector2(0.5, 0.5) * m.layout_area.size) / m.layout_scale
		el["offset"] = [snappedf(o.x, 10), snappedf(o.y, 10)]
	else:
		# Escalonar para que no queden encima unos de otros
		var k := elements().size() % 6
		el["offset"] = [k * 20, k * 20]
	begin_change()
	data["elements"].append(el)
	end_change()
	selected_id = el.id
	refresh(true)

func duplicate_selected() -> void:
	var el := get_selected()
	if el.is_empty():
		return
	var copy: Dictionary = el.duplicate(true)
	copy["id"] = _unique_id(str(el.id).rstrip("0123456789_"))
	var o := UIMenu._vec(copy.get("offset", [0, 0]), Vector2.ZERO) + Vector2(20, 20)
	copy["offset"] = [o.x, o.y]
	begin_change()
	data["elements"].insert(elements().find(el) + 1, copy)
	end_change()
	selected_id = copy.id
	refresh(true)

func delete_selected() -> void:
	var el := get_selected()
	if el.is_empty():
		return
	begin_change()
	elements().erase(el)
	end_change()
	selected_id = ""
	refresh(true)

func move_selected(dir: int) -> void:
	var el := get_selected()
	if el.is_empty():
		return
	var list := elements()
	var i := list.find(el)
	var j := clampi(i + dir, 0, list.size() - 1)
	if i == j:
		return
	begin_change()
	list.remove_at(i)
	list.insert(j, el)
	end_change()
	refresh(true)

func select(id: String) -> void:
	if id == selected_id:
		return
	selected_id = id
	inspector.rebuild()
	_refresh_el_list()
	canvas.queue_redraw()
	_update_status()

func show_context_menu(at: Vector2) -> void:
	_ctx.position = Vector2i(at)
	_ctx.popup()

func _on_ctx(id: int) -> void:
	match id:
		0: duplicate_selected()
		1: delete_selected()
		2: move_selected(9999)
		3: move_selected(-9999)
		4:
			var el := get_selected()
			if not el.is_empty():
				begin_change()
				set_prop(el, "anchor", [0.5, 0.5])
				set_prop(el, "offset", [0, 0])
				end_change()
				refresh(true)

# ================================================================== refresco

## rebuild: reconstruye el lienzo. rebuild_inspector: también el panel de
## propiedades (siempre en diferido, para no borrar el control que está
## emitiendo la señal; eso hacía que Godot se cerrara al cambiar colores).
func refresh(rebuild: bool = true, rebuild_inspector = null) -> void:
	if canvas == null:
		return
	canvas.menu.preview_tags = preview_tags()
	canvas.refresh(rebuild)
	if rebuild_inspector == null:
		rebuild_inspector = rebuild
	if rebuild_inspector:
		inspector.rebuild()
	if rebuild:
		_refresh_el_list()
	_update_status()

func refresh_list() -> void:
	_refresh_el_list()

func inspector_sync() -> void:
	inspector.sync()

func _refresh_el_list() -> void:
	_el_list.clear()
	var tags := preview_tags()
	for el in elements():
		var visible_here := UIPlatform.matches(el.get("platforms", []), tags)
		var label := str(el.get("id", ""))
		var plats: Array = el.get("platforms", [])
		if not plats.is_empty():
			label += "  [" + ", ".join(PackedStringArray(plats)) + "]"
		if str(el.get("page", "")) != "":
			label += "  {" + str(el.page) + "}"
		var node: Control = canvas.menu.nodes.get(el.get("id", ""))
		if node and not node.visible and visible_here:
			visible_here = false
		if el.has("overrides"):
			label += "  ◆"
		var i := _el_list.add_item(label, _icon(TYPE_ICONS.get(el.get("type", ""), "Control")))
		_el_list.set_item_metadata(i, el.get("id", ""))
		if not visible_here:
			_el_list.set_item_custom_fg_color(i, Color(1, 1, 1, 0.35))
			_el_list.set_item_tooltip(i, "Oculto en la plataforma de vista previa")
		elif el.has("overrides"):
			_el_list.set_item_tooltip(i, "◆ tiene variaciones para: " + ", ".join(PackedStringArray(el.overrides.keys())))
		if el.get("id", "") == selected_id:
			_el_list.select(i)

func _update_status() -> void:
	if _status == null:
		return
	var name := file_path if file_path != "" else "(sin guardar)"
	var t := "%s%s   •   %d elementos   •   escala %.2f" % [name, " *" if dirty else "", elements().size(), canvas.menu.layout_scale]
	if selected_id != "" and not get_selected().is_empty() and not canvas.menu.rects.has(selected_id):
		t += "   •   el elemento seleccionado está oculto en esta plataforma"
	t += "   •   Arrastra para mover, esquina para redimensionar, flechas para ajustar (Shift = x10)"
	_status.text = t

func _apply_preview_platform() -> void:
	refresh(true)

func _on_variation(i: int) -> void:
	variation = VARIATIONS[i]
	if variation != "":
		var tags := preview_tags()
		if not variation in tags:
			var target: String = VARIATION_PREVIEW.get(variation, variation)
			var idx := UIPlatform.PREVIEWS.find(target)
			if idx >= 0:
				_plat_opt.select(idx)
	refresh(true)

# ================================================================== textos

func open_text_dialog(key: String) -> void:
	for c in _text_box.get_children():
		c.queue_free()
	_text_fields.clear()
	_text_key.text = key
	var langs := UIStrings.available_languages()
	if langs.is_empty():
		langs = PackedStringArray(["es", "en"])
	for l in langs:
		var h := HBoxContainer.new()
		var lab := _lbl(l)
		lab.custom_minimum_size.x = 40
		var le := LineEdit.new()
		le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var prev := UIStrings.language
		UIStrings.language = l
		le.text = UIStrings.t(key) if UIStrings.has_key(key) else ""
		UIStrings.language = prev
		h.add_child(lab)
		h.add_child(le)
		_text_box.add_child(h)
		_text_fields[l] = le
	var hint := _lbl("Se guarda en %s/<idioma>.json" % UIStrings.directory)
	hint.add_theme_font_size_override("font_size", 11)
	_text_box.add_child(hint)
	_text_dlg.popup_centered()

func _on_text_confirmed() -> void:
	var key := _text_key.text.strip_edges()
	if key == "":
		return
	for l in _text_fields:
		var v: String = _text_fields[l].text
		if v != "":
			UIStrings.set_text(l, key, v)
	var el := get_selected()
	if not el.is_empty() and str(get_prop(el, "text", "")) != key:
		begin_change()
		set_prop(el, "text", key)
		end_change()
	EditorInterface.get_resource_filesystem().scan()
	_refresh_languages()
	refresh(true)

# ================================================================== vista previa

func play_preview() -> void:
	if file_path == "" or dirty:
		if file_path == "":
			_save_as_dialog()
			return
		save()
	var cfg := ConfigFile.new()
	cfg.set_value("preview", "menu", file_path)
	cfg.set_value("preview", "platform", UIPlatform.PREVIEWS[_plat_opt.selected])
	cfg.set_value("preview", "language", UIStrings.language)
	cfg.set_value("preview", "resolution", canvas.resolution)
	cfg.save(PREVIEW_CFG)
	EditorInterface.play_custom_scene(PREVIEW_SCENE)

# ================================================================== poner en escena

## Agrega un nodo UIMenu con este menú al nodo seleccionado de la escena abierta.
func put_in_scene() -> void:
	if file_path == "" or dirty:
		if file_path == "":
			_save_as_dialog()
			return
		save()
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		_toast("Abre primero la escena donde quieres el menú (pestaña 2D).")
		return
	var parent: Node = root
	var sel := EditorInterface.get_selection().get_selected_nodes()
	if sel.size() > 0:
		parent = sel[0]
	if not (parent is Control or parent is CanvasLayer or parent == root):
		_toast("Selecciona un nodo Control (o CanvasLayer) en la escena.")
		return
	var m := UIMenu.new()
	m.name = file_path.get_file().get_basename().to_pascal_case().validate_node_name()
	m.menu_file = file_path
	var ur := EditorInterface.get_editor_undo_redo()
	ur.create_action("Agregar menú " + m.name)
	ur.add_do_method(parent, "add_child", m, true)
	ur.add_do_method(m, "set_owner", root)
	ur.add_do_method(m, "set_anchors_and_offsets_preset", Control.PRESET_FULL_RECT)
	ur.add_do_reference(m)
	ur.add_undo_method(parent, "remove_child", m)
	ur.commit_action()
	EditorInterface.get_selection().clear()
	EditorInterface.get_selection().add_node(m)
	EditorInterface.set_main_screen_editor("2D")
	_toast("Menú agregado como \"%s\" dentro de \"%s\". Conecta su señal action en la pestaña Nodo." % [m.name, parent.name])

func _toast(t: String) -> void:
	print("Menús: ", t)
	if EditorInterface.has_method("get_editor_toaster"):
		EditorInterface.call("get_editor_toaster").push_toast(t)

# ================================================================== pestañas

## Todas las páginas definidas por los elementos Pestañas del menú.
func all_pages() -> Array:
	var out := []
	for el in elements():
		if str(el.get("type", "")) == "tabs":
			for it in get_prop(el, "tabs", []):
				var pg := str(it.get("page", "")) if it is Dictionary else ""
				if pg != "" and not pg in out:
					out.append(pg)
	return out

## Muestra una página en el lienzo para editarla.
func set_editor_page(tabs_id: String, page: String) -> void:
	_last_page = page
	canvas.menu.page_override[tabs_id] = page
	canvas.menu.set_page(page, false)
	canvas.queue_redraw()
	_refresh_el_list()
	_update_status()
