extends Node
## Lang — acceso global a los textos de idioma del juego.
##
## Delega en UIStrings (el MISMO sistema que usa el editor de menús), así el
## juego y el editor comparten exactamente las mismas tablas de res://lang.
##
## Comportamiento clave (estilo placeholder):
##   - Si la CLAVE no existe, devuelve la clave tal cual: Lang.t("edit_controls") -> "edit_controls"
##   - Si el ARCHIVO de idioma no existe, las tablas quedan vacías y también
##     devuelve la clave. Nunca deja texto vacío.
##
## Autoload sugerido: nombre "Lang".
##   Lang.t("menu_start")                 -> "INICIAR"  (o "menu_start" si falta)
##   Lang.t("hud.coins", {"n": 5})        -> formatea argumentos
##   Lang.set_language("en")
##   Lang.idioma_actual()                 -> "es"
##   Lang.idiomas_disponibles()           -> ["en", "es"]
##   signal idioma_cambiado(code)

signal idioma_cambiado(code: String)

const DIR_LANG := "res://lang"

func _ready() -> void:
	# Carga todos los JSON de idioma una vez al arrancar el juego.
	# Respeta la ruta configurada por el plugin (menu_designer/strings_dir).
	var dir: String = ProjectSettings.get_setting("menu_designer/strings_dir", DIR_LANG)
	UIStrings.load_all(dir)
	# Reenviamos el cambio de idioma de UIStrings como señal nuestra,
	# para que el juego pueda conectarse a Lang.idioma_cambiado.
	if not UIStrings.events.language_changed.is_connected(_on_idioma_cambiado):
		UIStrings.events.language_changed.connect(_on_idioma_cambiado)

func _on_idioma_cambiado(code: String) -> void:
	idioma_cambiado.emit(code)

## Traduce una clave. Si no existe la clave o el archivo, devuelve la clave.
## 'args' permite formatear: Lang.t("saludo", {"nombre": "Dani"})
func t(clave: String, args: Dictionary = {}) -> String:
	return UIStrings.t(clave, args)

## Cambia el idioma activo (ej: "es", "en"). Emite idioma_cambiado.
func set_language(code: String) -> void:
	UIStrings.set_language(code)

## Código del idioma activo (ej: "es").
func idioma_actual() -> String:
	return UIStrings.language

## Lista de códigos de idioma disponibles, ordenada (ej: ["en", "es"]).
func idiomas_disponibles() -> PackedStringArray:
	return UIStrings.available_languages()

## True si la clave existe en el idioma activo o en el de respaldo.
func tiene(clave: String) -> bool:
	return UIStrings.has_key(clave)

## Vuelve a leer los JSON de disco (útil si cambiaste un texto en caliente).
func recargar() -> void:
	UIStrings.reload()
