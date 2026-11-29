@tool
class_name EvCatalogo
extends RefCounted
## Lista de todos los EVENTOS (cuándo pasa algo) y ACCIONES (qué hacer).
## Cada parámetro: [clave, etiqueta, tipo, valor_por_defecto, extra]
## Tipos: txt, largo, num, int, bool, opc (extra = opciones), nodo, escena,
##        sonido, accion, vec3, var, obj, recurso (extra = extensión)

const OPS := ["=", "+", "-", "×"]
const COMPS := ["=", "≠", ">", "<", "≥", "≤"]

const EVENTOS := {
	"inicio": {"n": "Al iniciar", "cat": "Básicos", "ic": "▶",
		"p": [],
		"r": "Al iniciar la escena"},
	"cada": {"n": "Cada X segundos", "cat": "Básicos", "ic": "⏱",
		"p": [["seg", "Cada (segundos)", "num", 2.0], ["azar", "Variación al azar (seg)", "num", 0.0]],
		"r": "Cada {seg} s"},
	"interactuar": {"n": "Al interactuar (acercarse + botón)", "cat": "Jugador", "ic": "💬",
		"p": [["dist", "Distancia", "num", 1.6], ["accion", "Botón", "accion", "action_z"],
			["aviso", "Aviso encima (vacío = ninguno)", "txt", "!"], ["altura", "Altura del aviso", "num", 1.6]],
		"r": "Al interactuar ({accion}, {dist} m)"},
	"tocar": {"n": "Al tocar al jugador", "cat": "Jugador", "ic": "✋",
		"p": [["radio", "Radio de contacto", "num", 0.8]],
		"r": "Al tocar al jugador (radio {radio})"},
	"dejar_tocar": {"n": "Al dejar de tocar al jugador", "cat": "Jugador", "ic": "↩",
		"p": [["radio", "Radio de contacto", "num", 0.8]],
		"r": "Al dejar de tocar al jugador"},
	"cerca": {"n": "Cuando el jugador se acerca", "cat": "Jugador", "ic": "📍",
		"p": [["dist", "Distancia", "num", 4.0]],
		"r": "Jugador a menos de {dist} m"},
	"lejos": {"n": "Cuando el jugador se aleja", "cat": "Jugador", "ic": "📍",
		"p": [["dist", "Distancia", "num", 4.0]],
		"r": "Jugador a más de {dist} m"},
	"ver": {"n": "Al ver al jugador", "cat": "Enemigos", "ic": "👁",
		"p": [["dist", "Distancia de visión", "num", 8.0], ["angulo", "Ángulo de visión (360 = todo)", "num", 120.0],
			["muros", "Las paredes tapan la vista", "bool", true]],
		"r": "Al ver al jugador ({dist} m, {angulo}°)"},
	"perder": {"n": "Al perder de vista al jugador", "cat": "Enemigos", "ic": "🙈",
		"p": [["seg", "Segundos sin verlo", "num", 2.0]],
		"r": "Al perder de vista al jugador ({seg} s)"},
	"llegar": {"n": "Al llegar a su destino", "cat": "Enemigos", "ic": "🏁",
		"p": [],
		"r": "Al llegar a su destino"},
	"pulsar": {"n": "Al pulsar un botón", "cat": "Básicos", "ic": "🎮",
		"p": [["accion", "Botón", "accion", "action_z"]],
		"r": "Al pulsar {accion}"},
	"mensaje": {"n": "Al recibir un mensaje", "cat": "Básicos", "ic": "📨",
		"p": [["nombre", "Mensaje", "txt", "abrir"]],
		"r": "Al recibir el mensaje \"{nombre}\""},
	"variable": {"n": "Cuando una variable cumple…", "cat": "Básicos", "ic": "🔢",
		"p": [["var", "Variable", "var", "puntos"], ["comp", "Comparación", "opc", "≥", COMPS], ["valor", "Valor", "txt", "10"]],
		"r": "Cuando {var} {comp} {valor}"},
}

const CATS_ACCIONES := ["Historia", "Jugador", "Movimiento", "Condiciones", "Variables y objetos", "Escena y objetos", "Cámara y pantalla", "Sonido", "Avanzado"]

const ACCIONES := {
	# ---------- Historia ----------
	"dialogo": {"n": "Diálogo", "cat": "Historia", "ic": "💬", "col": Color("#7fd1ff"),
		"p": [["texto", "Texto (cada línea = una página)", "largo", "Hola.\n¿Qué tal?"], ["esperar", "Esperar a que termine", "bool", true]],
		"r": "Diálogo: {texto}"},
	"elegir": {"n": "Pregunta con opciones", "cat": "Historia", "ic": "❓", "col": Color("#7fd1ff"),
		"p": [["pregunta", "Pregunta", "txt", "¿Abrir el cofre?"], ["opciones", "Opciones (separadas por | )", "txt", "Sí|No"],
			["var", "Guardar respuesta en variable (1, 2, 3…)", "var", "respuesta"]],
		"r": "Preguntar \"{pregunta}\" [{opciones}] → {var}"},
	"texto": {"n": "Texto en pantalla", "cat": "Historia", "ic": "🅣", "col": Color("#7fd1ff"),
		"p": [["texto", "Texto", "txt", "Capítulo 1"], ["seg", "Duración (seg)", "num", 2.5], ["pos", "Posición", "opc", "Centro", ["Centro", "Arriba", "Abajo"]], ["esperar", "Esperar", "bool", false]],
		"r": "Texto en pantalla: \"{texto}\" ({seg} s)"},
	"esperar": {"n": "Esperar", "cat": "Historia", "ic": "⏳", "col": Color("#cccccc"),
		"p": [["seg", "Segundos", "num", 1.0]],
		"r": "Esperar {seg} s"},
	"esperar_boton": {"n": "Esperar a que pulse un botón", "cat": "Historia", "ic": "⏳", "col": Color("#cccccc"),
		"p": [["accion", "Botón", "accion", "action_z"]],
		"r": "Esperar botón {accion}"},
	# ---------- Jugador ----------
	"bloquear": {"n": "Bloquear / soltar al jugador", "cat": "Jugador", "ic": "🔒", "col": Color("#ffb070"),
		"p": [["si", "Bloqueado", "bool", true]],
		"r": "Jugador bloqueado: {si}"},
	"tp_jugador": {"n": "Teletransportar al jugador", "cat": "Jugador", "ic": "✨", "col": Color("#ffb070"),
		"p": [["destino", "A este nodo (Marker3D…)", "nodo", ""]],
		"r": "Teletransportar jugador a {destino}"},
	"mover_jugador": {"n": "Mover al jugador caminando", "cat": "Jugador", "ic": "🚶", "col": Color("#ffb070"),
		"p": [["destino", "Hasta este nodo (usa sus propios controles y animaciones)", "nodo", ""]],
		"r": "Jugador camina hasta {destino}"},
	"anim_jugador": {"n": "Animación del jugador", "cat": "Jugador", "ic": "🎞", "col": Color("#ffb070"),
		"p": [["anim", "Animación", "txt", "walk_down"]],
		"r": "Jugador anima \"{anim}\""},
	# ---------- Movimiento (del propio objeto) ----------
	"comportamiento": {"n": "Comportamiento (perseguir, patrullar…)", "cat": "Movimiento", "ic": "🧠", "col": Color("#ff7f9f"),
		"p": [["tipo", "Hacer", "opc", "Perseguir al jugador", ["Quedarse quieto", "Perseguir al jugador", "Huir del jugador", "Patrullar", "Deambular", "Seguir al jugador (de lejos)"]],
			["vel", "Velocidad", "num", 2.0], ["ruta", "Ruta de patrulla (nodo con Marker3D dentro)", "nodo", ""],
			["radio", "Radio (deambular) / distancia (seguir)", "num", 4.0]],
		"r": "Comportamiento: {tipo} (vel {vel})"},
	"ir_a": {"n": "Ir a un lugar", "cat": "Movimiento", "ic": "🚩", "col": Color("#ff7f9f"),
		"p": [["destino", "Destino (nodo)", "nodo", ""], ["vel", "Velocidad", "num", 2.0], ["esperar", "Esperar a que llegue", "bool", true]],
		"r": "Ir a {destino} (vel {vel})"},
	"mirar": {"n": "Mirar hacia…", "cat": "Movimiento", "ic": "👀", "col": Color("#ff7f9f"),
		"p": [["a", "Mirar a (vacío = jugador)", "nodo", ""]],
		"r": "Mirar hacia {a}"},
	"detener": {"n": "Detenerse", "cat": "Movimiento", "ic": "✋", "col": Color("#ff7f9f"),
		"p": [],
		"r": "Detenerse"},
	"teletransportar": {"n": "Teletransportarse", "cat": "Movimiento", "ic": "✨", "col": Color("#ff7f9f"),
		"p": [["destino", "A este nodo", "nodo", ""]],
		"r": "Teletransportarse a {destino}"},
	"saltar": {"n": "Saltar", "cat": "Movimiento", "ic": "⤴", "col": Color("#ff7f9f"),
		"p": [["fuerza", "Fuerza", "num", 4.5]],
		"r": "Saltar ({fuerza})"},
	# ---------- Condiciones ----------
	"si_var": {"n": "Si variable…", "cat": "Condiciones", "ic": "❔", "col": Color("#ffe066"), "bloque": true,
		"p": [["var", "Variable", "var", "llave"], ["comp", "Comparación", "opc", "=", COMPS], ["valor", "Valor", "txt", "1"]],
		"r": "Si {var} {comp} {valor}"},
	"si_obj": {"n": "Si tiene objeto…", "cat": "Condiciones", "ic": "❔", "col": Color("#ffe066"), "bloque": true,
		"p": [["obj", "Objeto", "obj", "llave"], ["cant", "Cantidad mínima", "int", 1], ["no", "Al revés (si NO lo tiene)", "bool", false]],
		"r": "Si {_no}tiene {cant} × {obj}"},
	"si_cerca": {"n": "Si el jugador está cerca", "cat": "Condiciones", "ic": "❔", "col": Color("#ffe066"), "bloque": true,
		"p": [["dist", "Distancia", "num", 3.0], ["no", "Al revés (si está lejos)", "bool", false]],
		"r": "Si el jugador está {_cerca} ({dist} m)"},
	"si_ve": {"n": "Si ve al jugador", "cat": "Condiciones", "ic": "❔", "col": Color("#ffe066"), "bloque": true,
		"p": [["dist", "Distancia", "num", 8.0], ["no", "Al revés (si NO lo ve)", "bool", false]],
		"r": "Si {_no}ve al jugador"},
	"si_azar": {"n": "Si al azar…", "cat": "Condiciones", "ic": "🎲", "col": Color("#ffe066"), "bloque": true,
		"p": [["prob", "Probabilidad (%)", "num", 50.0]],
		"r": "Si al azar ({prob} %)"},
	"si_no": {"n": "Si no", "cat": "Condiciones", "ic": "↪", "col": Color("#ffe066"),
		"p": [], "r": "Si no"},
	"fin_si": {"n": "Fin (cierra Si / Repetir)", "cat": "Condiciones", "ic": "⏹", "col": Color("#ffe066"),
		"p": [], "r": "Fin"},
	"repetir": {"n": "Repetir…", "cat": "Condiciones", "ic": "🔁", "col": Color("#ffe066"), "bloque": true,
		"p": [["veces", "Veces (0 = siempre)", "int", 3]],
		"r": "Repetir {veces} veces"},
	"salir": {"n": "Detener este evento", "cat": "Condiciones", "ic": "⛔", "col": Color("#ffe066"),
		"p": [], "r": "Detener este evento"},
	# ---------- Variables y objetos ----------
	"var": {"n": "Cambiar variable", "cat": "Variables y objetos", "ic": "🔢", "col": Color("#a0ff9f"),
		"p": [["var", "Variable", "var", "puntos"], ["op", "Operación", "opc", "=", OPS], ["valor", "Valor", "txt", "1"]],
		"r": "{var} {op} {valor}"},
	"dar": {"n": "Dar objeto", "cat": "Variables y objetos", "ic": "🎁", "col": Color("#a0ff9f"),
		"p": [["obj", "Objeto", "obj", "llave"], ["cant", "Cantidad", "int", 1], ["aviso", "Mostrar aviso \"Obtuviste…\"", "bool", true]],
		"r": "Dar {cant} × {obj}"},
	"quitar": {"n": "Quitar objeto", "cat": "Variables y objetos", "ic": "➖", "col": Color("#a0ff9f"),
		"p": [["obj", "Objeto", "obj", "llave"], ["cant", "Cantidad", "int", 1]],
		"r": "Quitar {cant} × {obj}"},
	"mensaje": {"n": "Enviar mensaje", "cat": "Variables y objetos", "ic": "📨", "col": Color("#a0ff9f"),
		"p": [["nombre", "Mensaje", "txt", "abrir"]],
		"r": "Enviar mensaje \"{nombre}\""},
	"guardar": {"n": "Guardar partida", "cat": "Variables y objetos", "ic": "💾", "col": Color("#a0ff9f"),
		"p": [["ranura", "Ranura", "int", 1]],
		"r": "Guardar partida (ranura {ranura})"},
	"cargar": {"n": "Cargar partida", "cat": "Variables y objetos", "ic": "📂", "col": Color("#a0ff9f"),
		"p": [["ranura", "Ranura", "int", 1]],
		"r": "Cargar partida (ranura {ranura})"},
	# ---------- Escena y objetos ----------
	"escena": {"n": "Cambiar de escena", "cat": "Escena y objetos", "ic": "🚪", "col": Color("#c9a0ff"),
		"p": [["ruta", "Escena (vacío = reiniciar esta)", "escena", ""], ["corrupcion", "Nivel de corrupción (tu transición)", "int", 0]],
		"r": "Ir a la escena {ruta}"},
	"mostrar": {"n": "Mostrar / ocultar", "cat": "Escena y objetos", "ic": "👁", "col": Color("#c9a0ff"),
		"p": [["nodo", "Nodo (vacío = este objeto)", "nodo", ""], ["si", "Visible", "bool", false]],
		"r": "{nodo} visible: {si}"},
	"activar": {"n": "Activar / desactivar", "cat": "Escena y objetos", "ic": "⏻", "col": Color("#c9a0ff"),
		"p": [["nodo", "Nodo (vacío = este objeto)", "nodo", ""], ["si", "Activo", "bool", false]],
		"r": "{nodo} activo: {si}"},
	"destruir": {"n": "Destruir", "cat": "Escena y objetos", "ic": "💥", "col": Color("#c9a0ff"),
		"p": [["nodo", "Nodo (vacío = este objeto)", "nodo", ""], ["recordar", "No vuelve a aparecer (se recuerda)", "bool", true]],
		"r": "Destruir {nodo}"},
	"crear": {"n": "Crear objeto", "cat": "Escena y objetos", "ic": "➕", "col": Color("#c9a0ff"),
		"p": [["escena", "Escena a crear", "escena", ""], ["en", "En la posición de (vacío = aquí)", "nodo", ""]],
		"r": "Crear {escena} en {en}"},
	"mover_nodo": {"n": "Mover nodo (deslizar)", "cat": "Escena y objetos", "ic": "↔", "col": Color("#c9a0ff"),
		"p": [["nodo", "Nodo (vacío = este objeto)", "nodo", ""], ["mov", "Mover (x, y, z)", "vec3", Vector3(0, 2, 0)],
			["seg", "Duración (seg)", "num", 1.0], ["esperar", "Esperar a que termine", "bool", true]],
		"r": "Mover {nodo} {mov} en {seg} s"},
	"rotar_nodo": {"n": "Girar nodo", "cat": "Escena y objetos", "ic": "⟳", "col": Color("#c9a0ff"),
		"p": [["nodo", "Nodo (vacío = este objeto)", "nodo", ""], ["rot", "Girar grados (x, y, z)", "vec3", Vector3(0, 90, 0)],
			["seg", "Duración (seg)", "num", 0.6], ["esperar", "Esperar a que termine", "bool", true]],
		"r": "Girar {nodo} {rot}° en {seg} s"},
	"animacion": {"n": "Reproducir animación", "cat": "Escena y objetos", "ic": "🎞", "col": Color("#c9a0ff"),
		"p": [["nodo", "Nodo (vacío = este objeto)", "nodo", ""], ["anim", "Animación", "txt", "abrir"], ["esperar", "Esperar a que termine", "bool", false]],
		"r": "Animación \"{anim}\" en {nodo}"},
	"zona": {"n": "Romper / aparecer corrupción", "cat": "Escena y objetos", "ic": "▦", "col": Color("#c9a0ff"),
		"p": [["nodo", "ZonaCorrupta3D o CorrupcionMalla3D (vacío = este objeto)", "nodo", ""], ["que", "Hacer", "opc", "Romper", ["Romper", "Aparecer"]],
			["seg", "Duración (seg)", "num", 1.2], ["esperar", "Esperar a que termine", "bool", true]],
		"r": "{que} zona corrupta {nodo}"},
	# ---------- Cámara y pantalla ----------
	"camara": {"n": "Cámara a…", "cat": "Cámara y pantalla", "ic": "🎥", "col": Color("#80ffe0"),
		"p": [["cam", "Usar esta Camera3D o PuntoCamara3D", "nodo", ""], ["seg", "Transición (seg, 0 = corte)", "num", 0.0]],
		"r": "Cámara a {cam}"},
	"camara_volver": {"n": "Volver a la cámara normal", "cat": "Cámara y pantalla", "ic": "🎥", "col": Color("#80ffe0"),
		"p": [], "r": "Volver a la cámara normal"},
	"temblor": {"n": "Temblor de cámara", "cat": "Cámara y pantalla", "ic": "〰", "col": Color("#80ffe0"),
		"p": [["fuerza", "Fuerza", "num", 0.15], ["seg", "Duración (seg)", "num", 0.4]],
		"r": "Temblor ({fuerza}, {seg} s)"},
	"fundido": {"n": "Fundido a negro / desde negro", "cat": "Cámara y pantalla", "ic": "◐", "col": Color("#80ffe0"),
		"p": [["tipo", "Tipo", "opc", "A negro", ["A negro", "Desde negro"]], ["seg", "Duración (seg)", "num", 0.6], ["color", "Color", "opc", "Negro", ["Negro", "Blanco", "Rojo"]]],
		"r": "Fundido {tipo} ({seg} s)"},
	"efecto": {"n": "Efecto de pantalla (FX Lab)", "cat": "Cámara y pantalla", "ic": "🌈", "col": Color("#80ffe0"),
		"p": [["shader", "Shader", "recurso", "res://addons/fx_lab/shaders/pantalla/glitch.gdshader", "gdshader"], ["seg", "Duración (0 = se queda)", "num", 1.0]],
		"r": "Efecto {shader} ({seg} s)"},
	"quitar_efectos": {"n": "Quitar efectos de pantalla", "cat": "Cámara y pantalla", "ic": "🌈", "col": Color("#80ffe0"),
		"p": [], "r": "Quitar efectos de pantalla"},
	# ---------- Sonido ----------
	"sonido": {"n": "Reproducir sonido", "cat": "Sonido", "ic": "🔊", "col": Color("#ffd0a0"),
		"p": [["sonido", "Sonido", "sonido", ""], ["volumen", "Volumen (dB)", "num", 0.0], ["en_objeto", "Sale desde el objeto (3D)", "bool", false], ["esperar", "Esperar a que termine", "bool", false]],
		"r": "Sonido {sonido}"},
	"musica": {"n": "Música", "cat": "Sonido", "ic": "🎵", "col": Color("#ffd0a0"),
		"p": [["sonido", "Música (vacío = parar)", "sonido", ""], ["volumen", "Volumen (dB)", "num", -6.0], ["fundido", "Fundido (seg)", "num", 1.0]],
		"r": "Música {sonido}"},
	"eco": {"n": "Efecto de sonido (FX Lab)", "cat": "Sonido", "ic": "🎚", "col": Color("#ffd0a0"),
		"p": [["preset", "Preset (vacío = quitar)", "recurso", "res://addons/fx_lab/audio/presets/cueva.tres", "tres"]],
		"r": "Efecto de sonido {preset}"},
	# ---------- Avanzado ----------
	"llamar": {"n": "Llamar función (de un script)", "cat": "Avanzado", "ic": "ƒ", "col": Color("#bbbbbb"),
		"p": [["nodo", "Nodo (vacío = este objeto)", "nodo", ""], ["metodo", "Función", "txt", "mi_funcion"], ["args", "Argumentos (separados por , )", "txt", ""]],
		"r": "Llamar {nodo}.{metodo}({args})"},
	"propiedad": {"n": "Cambiar propiedad", "cat": "Avanzado", "ic": "⚙", "col": Color("#bbbbbb"),
		"p": [["nodo", "Nodo (vacío = este objeto)", "nodo", ""], ["prop", "Propiedad", "txt", "speed"], ["valor", "Valor", "txt", "4"]],
		"r": "{nodo}.{prop} = {valor}"},
	"imprimir": {"n": "Imprimir (depurar)", "cat": "Avanzado", "ic": "🐞", "col": Color("#bbbbbb"),
		"p": [["texto", "Texto", "txt", "llegó aquí"]],
		"r": "Imprimir \"{texto}\""},
	"comentario": {"n": "Comentario (nota)", "cat": "Avanzado", "ic": "#", "col": Color("#8a8a8a"),
		"p": [["texto", "Nota", "txt", "..."]],
		"r": "// {texto}"},
}

## Crea un diccionario con los valores por defecto de un evento/acción.
static func defecto(def: Dictionary) -> Dictionary:
	var p := {}
	for prm in def.get("p", []):
		var v = prm[3]
		p[prm[0]] = v.duplicate() if v is Array or v is Dictionary else v
	return p

static func nuevo_evento(id: String) -> Dictionary:
	return {"e": id, "p": defecto(EVENTOS[id]), "una_vez": false, "acciones": []}

static func nueva_accion(id: String) -> Dictionary:
	return {"a": id, "p": defecto(ACCIONES[id])}

static func _valor_txt(v) -> String:
	if v is bool:
		return "sí" if v else "no"
	if v is float:
		return str(snappedf(v, 0.01))
	if v is Vector3:
		return "(%s, %s, %s)" % [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]
	var s := str(v)
	if s.begins_with("res://"):
		s = s.get_file().get_basename()
	return s

static func _formato(plantilla: String, p: Dictionary) -> String:
	var s := plantilla
	var vals := p.duplicate()
	vals["_no"] = "NO " if p.get("no", false) else ""
	vals["_cerca"] = "lejos" if p.get("no", false) else "cerca"
	for k in vals:
		var t := _valor_txt(vals[k])
		if k in ["nodo", "destino", "a", "en", "cam"] and t == "":
			t = "este objeto" if k in ["nodo", "en"] else ("el jugador" if k == "a" else "?")
		if k == "ruta" and t == "":
			t = "(reiniciar esta)"
		if k == "texto":
			t = t.replace("\n", " / ")
			if t.length() > 60:
				t = t.substr(0, 57) + "…"
		s = s.replace("{%s}" % k, t)
	return s

static func resumen_evento(ev: Dictionary) -> String:
	var def: Dictionary = EVENTOS.get(ev.get("e", ""), {})
	if def.is_empty():
		return "¿%s?" % ev.get("e", "")
	var s: String = _formato(def.r, ev.get("p", {}))
	if ev.get("una_vez", false):
		s += "   (una vez)"
	return s

static func resumen_accion(ac: Dictionary) -> String:
	var def: Dictionary = ACCIONES.get(ac.get("a", ""), {})
	if def.is_empty():
		return "¿%s?" % ac.get("a", "")
	return _formato(def.r, ac.get("p", {}))

static func abre_bloque(id: String) -> bool:
	return ACCIONES.get(id, {}).get("bloque", false)

## Sangría de cada acción (para dibujar los Si / Si no / Fin si).
static func sangrias(acciones: Array) -> Array:
	var out := []
	var nivel := 0
	for ac in acciones:
		var id: String = ac.get("a", "")
		if id == "fin_si" or id == "si_no":
			nivel = maxi(0, nivel - 1)
		out.append(nivel)
		if abre_bloque(id) or id == "si_no":
			nivel += 1
	return out
