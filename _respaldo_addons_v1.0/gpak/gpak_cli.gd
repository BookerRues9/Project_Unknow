extends SceneTree
## Línea de comandos de GPAK (útil para scripts de build / CI).
##
##   godot --headless --path . --script res://addons/gpak/gpak_cli.gd -- build
##   godot --headless --path . --script res://addons/gpak/gpak_cli.gd -- list packs/base.gpak
##   godot --headless --path . --script res://addons/gpak/gpak_cli.gd -- extract packs/base.gpak salida/
##   godot --headless --path . --script res://addons/gpak/gpak_cli.gd -- pack carpeta/ salida.gpak [--key CLAVE]
##
## list/extract usan la clave de gpak_build.cfg si no pasas --key.

const Builder = preload("gpak_builder.gd")
const Pack = preload("gpak_pack.gd")
const Writer = preload("gpak_writer.gd")

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var code := _run(args)
	quit(code)

func _key_from(args: PackedStringArray) -> String:
	var i := args.find("--key")
	if i >= 0 and i + 1 < args.size():
		return args[i + 1]
	var cfg := ConfigFile.new()
	if cfg.load(Builder.CONFIG_PATH) == OK:
		return cfg.get_value("gpak", "key", "")
	return ""

func _run(args: PackedStringArray) -> int:
	if args.is_empty():
		print("Uso: build | list <archivo.gpak> | extract <archivo.gpak> <carpeta> | pack <carpeta> <salida.gpak> [--key K]")
		return 1
	match args[0]:
		"build":
			Builder.ensure_config()
			var b := Builder.new()
			var err := b.build_all()
			if "--apply-export" in args:
				b.apply_export_filters()
			for w in b.warnings:
				print("AVISO: ", w)
			return 0 if err == OK else 1
		"list", "extract":
			if args.size() < 2:
				return 1
			var p := Pack.new()
			var err := p.open(_abs(args[1]), _key_from(args))
			if err != OK:
				printerr("No se pudo abrir: ", error_string(err))
				return 1
			var files := p.list_files()
			files.sort()
			for f in files:
				if args[0] == "list":
					print("%10s  %s" % [String.humanize_size(p.get_size(f)), f])
				else:
					var out := _abs(args[2]).path_join(f.trim_prefix("res://"))
					DirAccess.make_dir_recursive_absolute(out.get_base_dir())
					var fa := FileAccess.open(out, FileAccess.WRITE)
					fa.store_buffer(p.read(f))
					fa.close()
			print("%d archivos" % files.size())
			return 0
		"pack":
			if args.size() < 3:
				return 1
			var src := _abs(args[1])
			var w := Writer.new()
			var key := ""
			var ki := args.find("--key")
			if ki >= 0 and ki + 1 < args.size():
				key = args[ki + 1]
			if w.open(_abs(args[2]), key) != OK:
				return 1
			_pack_dir(w, src, src)
			w.close()
			print("%d archivos, %s → %s" % [w.get_file_count(), String.humanize_size(w.get_raw_size()), String.humanize_size(w.get_stored_size())])
			return 0
	printerr("Comando desconocido: ", args[0])
	return 1

func _abs(p: String) -> String:
	if p.begins_with("res://") or p.begins_with("user://") or p.is_absolute_path():
		return p
	return ProjectSettings.globalize_path("res://").path_join(p)

func _pack_dir(w, root: String, dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		var full := dir.path_join(f)
		# Dentro del paquete la ruta queda como res://<relativa a la carpeta>
		w.add_file(full, "res://" + full.substr(root.length()).trim_prefix("/"))
	for s in d.get_directories():
		_pack_dir(w, root, dir.path_join(s))
