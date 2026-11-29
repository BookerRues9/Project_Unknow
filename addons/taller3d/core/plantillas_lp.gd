@tool
class_name PlantillasLP
extends RefCounted
## Modelos de partida. Todas las piezas tienen un "rol" para que las
## animaciones automáticas sepan qué mover.

const LISTA := [
	["Personajes", "humanoide_ps1", "Humanoide PS1 (≈200 tri)"],
	["Personajes", "humanoide_ps2", "Humanoide PS2 (≈1.300 tri)"],
	["Personajes", "humanoide_chibi", "Humanoide cabezón (≈200 tri)"],
	["Criaturas", "cuadrupedo", "Cuadrúpedo (perro/lobo)"],
	["Criaturas", "arana", "Araña / bicho de 6 patas"],
	["Criaturas", "serpiente", "Serpiente / gusano"],
	["Criaturas", "volador", "Volador (pájaro / murciélago)"],
	["Criaturas", "fantasma", "Fantasma flotante"],
	["Objetos", "caja", "Caja"],
	["Objetos", "barril", "Barril"],
	["Objetos", "cofre", "Cofre (se abre)"],
	["Objetos", "puerta", "Puerta con marco (se abre)"],
	["Objetos", "espada", "Espada"],
	["Objetos", "antorcha", "Antorcha"],
	["Objetos", "mesa", "Mesa"],
	["Objetos", "silla", "Silla"],
	["Objetos", "botella", "Botella / poción"],
	["Escenario", "pared", "Pared"],
	["Escenario", "columna", "Columna"],
	["Escenario", "escalera", "Escalera"],
	["Escenario", "roca", "Roca"],
	["Escenario", "arbol", "Árbol"],
	["Escenario", "arbusto", "Arbusto"],
	["Escenario", "valla", "Valla"],
	["Escenario", "lapida", "Lápida"],
	["Escenario", "farola", "Farola"],
	["Vacío", "vacio", "Modelo vacío"],
]

const PIEL := Color(0.93, 0.74, 0.58)
const CAMISA := Color(0.25, 0.42, 0.75)
const PANTALON := Color(0.22, 0.2, 0.28)
const ZAPATO := Color(0.35, 0.2, 0.12)
const PELO := Color(0.25, 0.15, 0.08)
const MADERA := Color(0.55, 0.36, 0.2)
const MADERA_OSC := Color(0.4, 0.25, 0.14)
const PIEDRA := Color(0.55, 0.55, 0.58)
const METAL := Color(0.7, 0.72, 0.78)

static var _m: ModeloLP
static var _ids := {}

static func crear(clave: String) -> ModeloLP:
	_m = ModeloLP.new()
	_ids.clear()
	_m.nombre = clave
	match clave:
		"humanoide_ps1": _humanoide("caja", 0, 1.0)
		"humanoide_ps2": _humanoide("cilindro", 8, 1.0)
		"humanoide_chibi": _humanoide("caja", 0, 1.9)
		"cuadrupedo": _cuadrupedo()
		"arana": _arana()
		"serpiente": _serpiente()
		"volador": _volador()
		"fantasma": _fantasma()
		"vacio":
			_m.tipo = "libre"
			_m.objetivo = "ps1_objeto"
		_:
			_objeto(clave)
	var m := _m
	_m = null
	return m

## Agrega una pieza. padre: nombre de la pieza padre ("" = raíz).
static func _p(nombre: String, rol: String, padre: String, forma: String, tam: Vector3, pos: Vector3, offset: Vector3, color: Color, extra: Dictionary = {}) -> Dictionary:
	var p := ModeloLP.pieza_nueva(_m.siguiente_id(), forma)
	p.nombre = nombre
	p.rol = rol
	p.padre = _ids.get(padre, -1)
	p.tam = tam
	p.pos = pos
	p.offset = offset
	p.color = color
	for k in extra:
		p[k] = extra[k]
	_m.partes.append(p)
	_ids[nombre] = p.id
	return p

static func _humanoide(miembro: String, seg: int, cabeza: float) -> void:
	_m.tipo = "humanoide"
	_m.objetivo = "ps2_personaje" if miembro == "cilindro" else "ps1_personaje"
	var ex := {"seg": seg} if seg > 0 else {}
	var lim := miembro
	_p("cadera", "cadera", "", "caja", Vector3(0.34, 0.14, 0.2), Vector3(0, 0.95, 0), Vector3.ZERO, PANTALON)
	_p("torso", "torso", "cadera", "cilindro" if seg > 0 else "caja", Vector3(0.38, 0.45, 0.22), Vector3(0, 0.07, 0), Vector3(0, 0.225, 0), CAMISA, {"afinar_abajo": 0.82, "seg": 8} if seg > 0 else {"afinar_abajo": 0.85})
	var hs := cabeza
	_p("cabeza", "cabeza", "torso", "esfera" if seg > 0 else "caja", Vector3(0.22, 0.26, 0.24) * hs, Vector3(0, 0.47, 0), Vector3(0, 0.13 * hs, 0), PIEL, {"seg": 10, "anillos": 8} if seg > 0 else {})
	_p("pelo", "pelo", "cabeza", "esfera" if seg > 0 else "caja", Vector3(0.24, 0.12, 0.27) * hs, Vector3(0, 0.2 * hs, 0.01), Vector3(0, 0.03 * hs, 0), PELO, {"seg": 10, "anillos": 5, "afinar_abajo": 1.05} if seg > 0 else {})
	for lado in ["izq", "der"]:
		var sx := -1.0 if lado == "izq" else 1.0
		_p("brazo_sup_" + lado, "brazo_sup_" + lado, "torso", lim, Vector3(0.1, 0.3, 0.1), Vector3(0.24 * sx, 0.42, 0), Vector3(0, -0.15, 0), CAMISA, ex)
		_p("brazo_inf_" + lado, "brazo_inf_" + lado, "brazo_sup_" + lado, lim, Vector3(0.09, 0.28, 0.09), Vector3(0, -0.3, 0), Vector3(0, -0.14, 0), PIEL, ex.merged({"afinar_abajo": 0.85}))
		_p("mano_" + lado, "mano_" + lado, "brazo_inf_" + lado, "caja", Vector3(0.08, 0.1, 0.06), Vector3(0, -0.28, 0), Vector3(0, -0.05, 0), PIEL)
		_p("pierna_sup_" + lado, "pierna_sup_" + lado, "cadera", lim, Vector3(0.14, 0.42, 0.15), Vector3(0.1 * sx, -0.05, 0), Vector3(0, -0.21, 0), PANTALON, ex.merged({"afinar_abajo": 0.85}))
		_p("pierna_inf_" + lado, "pierna_inf_" + lado, "pierna_sup_" + lado, lim, Vector3(0.12, 0.42, 0.12), Vector3(0, -0.42, 0), Vector3(0, -0.21, 0), PANTALON, ex.merged({"afinar_abajo": 0.8}))
		_p("pie_" + lado, "pie_" + lado, "pierna_inf_" + lado, "caja", Vector3(0.12, 0.08, 0.22), Vector3(0, -0.42, 0), Vector3(0, -0.04, -0.05), ZAPATO)

static func _cuadrupedo() -> void:
	_m.tipo = "cuadrupedo"
	_m.objetivo = "ps1_personaje"
	var pelaje := Color(0.55, 0.45, 0.35)
	var oscuro := Color(0.3, 0.24, 0.2)
	_p("cuerpo", "cuerpo", "", "caja", Vector3(0.3, 0.28, 0.7), Vector3(0, 0.55, 0), Vector3.ZERO, pelaje, {"afinar_arriba": 0.9})
	_p("cuello", "cuello", "cuerpo", "caja", Vector3(0.16, 0.22, 0.16), Vector3(0, 0.08, -0.3), Vector3(0, 0.09, -0.04), pelaje, {"rot": Vector3(-20, 0, 0)})
	_p("cabeza", "cabeza", "cuello", "caja", Vector3(0.2, 0.18, 0.22), Vector3(0, 0.2, -0.04), Vector3(0, 0, -0.08), pelaje, {"rot": Vector3(20, 0, 0)})
	_p("hocico", "hocico", "cabeza", "caja", Vector3(0.12, 0.08, 0.14), Vector3(0, -0.02, -0.19), Vector3(0, 0, -0.06), oscuro, {"afinar_arriba": 0.8})
	_p("mandibula", "mandibula", "cabeza", "caja", Vector3(0.1, 0.04, 0.14), Vector3(0, -0.07, -0.15), Vector3(0, 0, -0.07), oscuro)
	for lado in ["izq", "der"]:
		var sx := -1.0 if lado == "izq" else 1.0
		_p("oreja_" + lado, "oreja_" + lado, "cabeza", "piramide", Vector3(0.06, 0.1, 0.04), Vector3(0.07 * sx, 0.09, 0), Vector3(0, 0.05, 0), oscuro)
		for zona in [["del", -0.27], ["tra", 0.27]]:
			var n: String = "pata_%s_%s" % [zona[0], lado]
			_p(n + "_sup", n + "_sup", "cuerpo", "caja", Vector3(0.08, 0.24, 0.09), Vector3(0.11 * sx, -0.1, zona[1]), Vector3(0, -0.12, 0), pelaje)
			_p(n + "_inf", n + "_inf", n + "_sup", "caja", Vector3(0.07, 0.22, 0.07), Vector3(0, -0.24, 0), Vector3(0, -0.11, 0), oscuro, {"afinar_abajo": 0.8})
	_p("cola_1", "cola_1", "cuerpo", "caja", Vector3(0.06, 0.06, 0.2), Vector3(0, 0.08, 0.35), Vector3(0, 0, 0.1), pelaje, {"rot": Vector3(-30, 0, 0)})
	_p("cola_2", "cola_2", "cola_1", "caja", Vector3(0.05, 0.05, 0.18), Vector3(0, 0, 0.2), Vector3(0, 0, 0.09), oscuro, {"afinar_arriba": 0.6})

static func _arana() -> void:
	_m.tipo = "arana"
	_m.objetivo = "ps1_personaje"
	var c := Color(0.2, 0.15, 0.18)
	var r := Color(0.6, 0.1, 0.1)
	_p("cuerpo", "cuerpo", "", "esfera", Vector3(0.35, 0.2, 0.4), Vector3(0, 0.35, 0), Vector3.ZERO, c, {"seg": 8, "anillos": 5})
	_p("abdomen", "abdomen", "cuerpo", "esfera", Vector3(0.45, 0.35, 0.55), Vector3(0, 0.05, 0.2), Vector3(0, 0.03, 0.22), c, {"seg": 8, "anillos": 6})
	_p("cabeza", "cabeza", "cuerpo", "esfera", Vector3(0.2, 0.15, 0.18), Vector3(0, 0, -0.2), Vector3(0, 0, -0.07), r, {"seg": 8, "anillos": 4})
	for lado in ["izq", "der"]:
		var sx := -1.0 if lado == "izq" else 1.0
		for i in 3:
			var n := "pata_%d_%s" % [i + 1, lado]
			_p(n + "_sup", n + "_sup", "cuerpo", "caja", Vector3(0.3, 0.04, 0.04), Vector3(0.15 * sx, 0, -0.12 + 0.12 * i), Vector3(0.15 * sx, 0, 0), c, {"rot": Vector3(0, (i - 1) * -25 * sx, -30 * sx)})
			_p(n + "_inf", n + "_inf", n + "_sup", "caja", Vector3(0.04, 0.42, 0.04), Vector3(0.3 * sx, 0, 0), Vector3(0, -0.21, 0), c, {"afinar_abajo": 0.4})

static func _serpiente() -> void:
	_m.tipo = "serpiente"
	_m.objetivo = "ps1_personaje"
	var verde := Color(0.3, 0.55, 0.2)
	var prev := ""
	for i in 8:
		var n := "seg_%d" % (i + 1)
		var k := 1.0 - i * 0.08
		var col := verde if i % 2 == 0 else verde.darkened(0.25)
		_p(n, n, prev, "caja", Vector3(0.18 * k, 0.12 * k, 0.25), Vector3(0, 0.07, 0) if i == 0 else Vector3(0, 0, 0.25), Vector3(0, 0, 0.125), col, {"afinar_arriba": 0.95})
		prev = n
	_p("cabeza", "cabeza", "seg_1", "cuna", Vector3(0.22, 0.12, 0.24), Vector3(0, 0, 0), Vector3(0, 0, -0.12), verde.darkened(0.1), {"rot": Vector3(0, 180, 0)})
	_p("lengua", "lengua", "cabeza", "plano", Vector3(0.04, 0.01, 0.1), Vector3(0, -0.02, -0.24), Vector3(0, 0, -0.05), Color(0.8, 0.1, 0.2), {"doble_cara": true})

static func _volador() -> void:
	_m.tipo = "volador"
	_m.objetivo = "ps1_personaje"
	var c := Color(0.3, 0.28, 0.35)
	_p("cuerpo", "cuerpo", "", "esfera", Vector3(0.2, 0.2, 0.4), Vector3(0, 1.0, 0), Vector3.ZERO, c, {"seg": 8, "anillos": 5})
	_p("cabeza", "cabeza", "cuerpo", "esfera", Vector3(0.15, 0.15, 0.15), Vector3(0, 0.08, -0.2), Vector3(0, 0, -0.04), c, {"seg": 8, "anillos": 5})
	_p("pico", "pico", "cabeza", "cono", Vector3(0.05, 0.12, 0.05), Vector3(0, -0.01, -0.1), Vector3(0, 0.06, 0), Color(0.9, 0.7, 0.2), {"rot": Vector3(-90, 0, 0), "seg": 4})
	for lado in ["izq", "der"]:
		var sx := -1.0 if lado == "izq" else 1.0
		_p("ala_sup_" + lado, "ala_sup_" + lado, "cuerpo", "caja", Vector3(0.35, 0.02, 0.22), Vector3(0.08 * sx, 0.03, -0.02), Vector3(0.175 * sx, 0, 0), c)
		_p("ala_inf_" + lado, "ala_inf_" + lado, "ala_sup_" + lado, "caja", Vector3(0.3, 0.02, 0.2), Vector3(0.35 * sx, 0, 0), Vector3(0.15 * sx, 0, 0.02), c.darkened(0.2), {"afinar_arriba": 1.0})
	_p("cola", "cola", "cuerpo", "caja", Vector3(0.14, 0.02, 0.2), Vector3(0, 0, 0.18), Vector3(0, 0, 0.1), c.darkened(0.2), {"afinar_abajo": 0.5})

static func _fantasma() -> void:
	_m.tipo = "fantasma"
	_m.objetivo = "ps1_personaje"
	var b := Color(0.85, 0.88, 0.95)
	_p("cuerpo", "cuerpo", "", "cono", Vector3(0.6, 1.0, 0.6), Vector3(0, 1.0, 0), Vector3(0, -0.1, 0), b, {"seg": 8, "afinar_arriba": 0.0, "afinar_abajo": 1.0, "rot": Vector3(180, 0, 0), "ruido": 0.15})
	_p("cabeza", "cabeza", "cuerpo", "esfera", Vector3(0.42, 0.42, 0.42), Vector3(0, -0.55, 0), Vector3.ZERO, b, {"seg": 8, "anillos": 6})
	for lado in ["izq", "der"]:
		var sx := -1.0 if lado == "izq" else 1.0
		_p("ojo_" + lado, "ojo_" + lado, "cabeza", "caja", Vector3(0.07, 0.1, 0.03), Vector3(0.09 * sx, -0.02, 0.19), Vector3.ZERO, Color(0.05, 0.05, 0.1))
		_p("brazo_" + lado, "brazo_" + lado, "cuerpo", "cono", Vector3(0.12, 0.4, 0.12), Vector3(0.25 * sx, -0.3, 0), Vector3(0, 0.2, 0), b, {"seg": 5, "rot": Vector3(0, 0, -120 * sx)})

static func _objeto(clave: String) -> void:
	_m.tipo = "objeto"
	_m.objetivo = "ps1_objeto"
	match clave:
		"caja":
			_p("caja", "base", "", "caja", Vector3(0.6, 0.6, 0.6), Vector3.ZERO, Vector3(0, 0.3, 0), MADERA)
		"barril":
			_p("barril", "base", "", "cilindro", Vector3(0.6, 0.85, 0.6), Vector3.ZERO, Vector3(0, 0.425, 0), MADERA, {"seg": 10})
			for y in [0.12, 0.73]:
				_p("aro_%d" % int(y * 100), "aro", "barril", "cilindro", Vector3(0.62, 0.06, 0.62), Vector3(0, y, 0), Vector3.ZERO, METAL.darkened(0.3), {"seg": 10})
		"cofre":
			_p("base", "base", "", "caja", Vector3(0.7, 0.4, 0.45), Vector3.ZERO, Vector3(0, 0.2, 0), MADERA)
			_p("tapa", "tapa", "base", "cilindro", Vector3(0.45, 0.7, 0.45), Vector3(0, 0.4, 0.225), Vector3(0, 0, -0.225), MADERA_OSC, {"seg": 6, "rot": Vector3(0, 0, 90), "afinar_abajo": 1.0})
			_p("cerradura", "cerradura", "base", "caja", Vector3(0.08, 0.1, 0.03), Vector3(0, 0.35, -0.23), Vector3.ZERO, Color(0.9, 0.75, 0.2))
		"puerta":
			_m.objetivo = "ps1_escenario"
			_p("marco", "base", "", "caja", Vector3(1.3, 0.12, 0.25), Vector3(0, 2.2, 0), Vector3(0, 0.06, 0), MADERA_OSC)
			for sx in [-1, 1]:
				_p("jamba_%s" % ("izq" if sx < 0 else "der"), "jamba", "marco", "caja", Vector3(0.12, 2.2, 0.25), Vector3(0.59 * sx, 0, 0), Vector3(0, -1.1, 0), MADERA_OSC)
			_p("hoja", "hoja", "marco", "caja", Vector3(1.06, 2.18, 0.08), Vector3(-0.53, -1.1, 0), Vector3(0.53, 0, 0), MADERA)
			_p("pomo", "pomo", "hoja", "esfera", Vector3(0.07, 0.07, 0.07), Vector3(0.92, 0, -0.06), Vector3.ZERO, Color(0.9, 0.75, 0.2), {"seg": 6, "anillos": 4})
		"espada":
			_p("mango", "base", "", "cilindro", Vector3(0.05, 0.22, 0.05), Vector3.ZERO, Vector3(0, 0.11, 0), MADERA_OSC, {"seg": 6})
			_p("pomo", "pomo", "mango", "esfera", Vector3(0.07, 0.07, 0.07), Vector3.ZERO, Vector3.ZERO, Color(0.9, 0.75, 0.2), {"seg": 6, "anillos": 4})
			_p("guarda", "guarda", "mango", "caja", Vector3(0.3, 0.04, 0.06), Vector3(0, 0.22, 0), Vector3(0, 0.02, 0), Color(0.9, 0.75, 0.2))
			_p("hoja", "hoja", "guarda", "cilindro", Vector3(0.08, 0.8, 0.02), Vector3(0, 0.04, 0), Vector3(0, 0.4, 0), METAL, {"seg": 4, "afinar_arriba": 0.15})
		"antorcha":
			_p("palo", "base", "", "cilindro", Vector3(0.06, 0.6, 0.06), Vector3.ZERO, Vector3(0, 0.3, 0), MADERA_OSC, {"seg": 5, "afinar_abajo": 0.7})
			_p("tela", "tela", "palo", "cilindro", Vector3(0.1, 0.12, 0.1), Vector3(0, 0.56, 0), Vector3.ZERO, Color(0.4, 0.35, 0.25), {"seg": 5})
			_p("llama", "llama", "palo", "cono", Vector3(0.14, 0.25, 0.14), Vector3(0, 0.62, 0), Vector3(0, 0.12, 0), Color(1.0, 0.6, 0.15), {"seg": 5, "brilla": true, "ruido": 0.2})
		"mesa":
			_p("tablero", "base", "", "caja", Vector3(1.2, 0.06, 0.7), Vector3(0, 0.72, 0), Vector3(0, 0.03, 0), MADERA)
			for sx in [-1, 1]:
				for sz in [-1, 1]:
					_p("pata", "pata", "tablero", "caja", Vector3(0.06, 0.72, 0.06), Vector3(0.53 * sx, 0, 0.28 * sz), Vector3(0, -0.36, 0), MADERA_OSC)
		"silla":
			_p("asiento", "base", "", "caja", Vector3(0.45, 0.05, 0.45), Vector3(0, 0.45, 0), Vector3.ZERO, MADERA)
			_p("respaldo", "respaldo", "asiento", "caja", Vector3(0.45, 0.5, 0.05), Vector3(0, 0, 0.2), Vector3(0, 0.25, 0), MADERA)
			for sx in [-1, 1]:
				for sz in [-1, 1]:
					_p("pata", "pata", "asiento", "caja", Vector3(0.05, 0.45, 0.05), Vector3(0.19 * sx, 0, 0.19 * sz), Vector3(0, -0.225, 0), MADERA_OSC)
		"botella":
			_p("cuerpo", "base", "", "cilindro", Vector3(0.14, 0.2, 0.14), Vector3.ZERO, Vector3(0, 0.1, 0), Color(0.2, 0.7, 0.4), {"seg": 8})
			_p("hombro", "hombro", "cuerpo", "cilindro", Vector3(0.14, 0.05, 0.14), Vector3(0, 0.2, 0), Vector3(0, 0.025, 0), Color(0.2, 0.7, 0.4), {"seg": 8, "afinar_arriba": 0.4})
			_p("cuello", "cuello", "hombro", "cilindro", Vector3(0.05, 0.08, 0.05), Vector3(0, 0.05, 0), Vector3(0, 0.04, 0), Color(0.2, 0.7, 0.4), {"seg": 6})
			_p("tapon", "tapon", "cuello", "cilindro", Vector3(0.05, 0.04, 0.05), Vector3(0, 0.08, 0), Vector3(0, 0.02, 0), MADERA, {"seg": 6})
		"pared":
			_m.tipo = "escenario"
			_m.objetivo = "ps1_escenario"
			_p("pared", "base", "", "caja", Vector3(4, 3, 0.3), Vector3.ZERO, Vector3(0, 1.5, 0), PIEDRA, {"tex_escala": 1.0})
		"columna":
			_m.tipo = "escenario"
			_m.objetivo = "ps1_escenario"
			_p("base", "base", "", "caja", Vector3(0.7, 0.2, 0.7), Vector3.ZERO, Vector3(0, 0.1, 0), PIEDRA.darkened(0.1))
			_p("fuste", "fuste", "base", "cilindro", Vector3(0.45, 2.6, 0.45), Vector3(0, 0.2, 0), Vector3(0, 1.3, 0), PIEDRA, {"seg": 8, "afinar_arriba": 0.9})
			_p("capitel", "capitel", "fuste", "caja", Vector3(0.7, 0.2, 0.7), Vector3(0, 2.6, 0), Vector3(0, 0.1, 0), PIEDRA.darkened(0.1), {"afinar_abajo": 0.75})
		"escalera":
			_m.tipo = "escenario"
			_m.objetivo = "ps1_escenario"
			_p("escalon_1", "base", "", "caja", Vector3(1.5, 0.2, 0.35), Vector3.ZERO, Vector3(0, 0.1, 0), PIEDRA)
			for i in range(1, 6):
				_p("escalon_%d" % (i + 1), "escalon", "escalon_1", "caja", Vector3(1.5, 0.2, 0.35), Vector3(0, 0.2 * i, -0.35 * i), Vector3(0, 0.1, 0), PIEDRA.darkened(0.05 * (i % 2)))
		"roca":
			_m.tipo = "escenario"
			_m.objetivo = "ps1_escenario"
			_p("roca", "base", "", "roca", Vector3(1.2, 0.8, 1.0), Vector3.ZERO, Vector3(0, 0.35, 0), PIEDRA, {"seg": 7, "anillos": 4, "ruido": 0.35, "semilla": 3})
		"arbol":
			_m.tipo = "escenario"
			_m.objetivo = "ps1_escenario"
			_p("tronco", "base", "", "cilindro", Vector3(0.35, 1.6, 0.35), Vector3.ZERO, Vector3(0, 0.8, 0), MADERA_OSC, {"seg": 6, "afinar_arriba": 0.6})
			_p("copa_1", "copa", "tronco", "cono", Vector3(1.8, 1.4, 1.8), Vector3(0, 1.3, 0), Vector3(0, 0.7, 0), Color(0.2, 0.45, 0.2), {"seg": 7, "ruido": 0.1})
			_p("copa_2", "copa", "tronco", "cono", Vector3(1.3, 1.2, 1.3), Vector3(0, 2.0, 0), Vector3(0, 0.6, 0), Color(0.25, 0.52, 0.22), {"seg": 7, "ruido": 0.1, "semilla": 2})
		"arbusto":
			_m.tipo = "escenario"
			_m.objetivo = "ps1_escenario"
			_p("arbusto", "base", "", "roca", Vector3(1.0, 0.7, 1.0), Vector3.ZERO, Vector3(0, 0.3, 0), Color(0.22, 0.48, 0.2), {"seg": 7, "anillos": 4, "ruido": 0.4, "semilla": 7})
		"valla":
			_m.tipo = "escenario"
			_m.objetivo = "ps1_escenario"
			_p("poste_1", "base", "", "caja", Vector3(0.1, 1.0, 0.1), Vector3(-1, 0, 0), Vector3(0, 0.5, 0), MADERA_OSC, {"afinar_arriba": 0.6})
			_p("poste_2", "poste", "poste_1", "caja", Vector3(0.1, 1.0, 0.1), Vector3(1, 0, 0), Vector3(0, 0.5, 0), MADERA_OSC, {"afinar_arriba": 0.6})
			_p("poste_3", "poste", "poste_1", "caja", Vector3(0.1, 1.0, 0.1), Vector3(2, 0, 0), Vector3(0, 0.5, 0), MADERA_OSC, {"afinar_arriba": 0.6})
			for y in [0.35, 0.75]:
				_p("tabla", "tabla", "poste_1", "caja", Vector3(2.1, 0.1, 0.04), Vector3(1, y, 0.07), Vector3.ZERO, MADERA)
		"lapida":
			_m.tipo = "escenario"
			_m.objetivo = "ps1_escenario"
			_p("base", "base", "", "caja", Vector3(0.8, 0.12, 0.45), Vector3.ZERO, Vector3(0, 0.06, 0), PIEDRA.darkened(0.2))
			_p("losa", "losa", "base", "caja", Vector3(0.6, 0.8, 0.15), Vector3(0, 0.12, 0.05), Vector3(0, 0.4, 0), PIEDRA, {"rot": Vector3(6, 0, 4)})
			_p("remate", "remate", "losa", "cilindro", Vector3(0.6, 0.15, 0.6), Vector3(0, 0.8, 0), Vector3.ZERO, PIEDRA, {"seg": 8, "rot": Vector3(90, 0, 0), "tam": Vector3(0.6, 0.15, 0.3)})
		"farola":
			_m.tipo = "escenario"
			_m.objetivo = "ps1_escenario"
			_p("poste", "base", "", "cilindro", Vector3(0.12, 3.0, 0.12), Vector3.ZERO, Vector3(0, 1.5, 0), Color(0.15, 0.15, 0.18), {"seg": 6, "afinar_arriba": 0.7})
			_p("brazo", "brazo", "poste", "caja", Vector3(0.5, 0.06, 0.06), Vector3(0, 2.9, 0), Vector3(0.25, 0, 0), Color(0.15, 0.15, 0.18))
			_p("lampara", "lampara", "brazo", "piramide", Vector3(0.3, 0.3, 0.3), Vector3(0.45, -0.05, 0), Vector3(0, -0.12, 0), Color(1.0, 0.85, 0.5), {"brilla": true, "rot": Vector3(180, 0, 0)})
