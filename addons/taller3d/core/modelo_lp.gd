@tool
@icon("res://addons/taller3d/icons/modelo.svg")
class_name ModeloLP
extends Resource
## Modelo low-poly hecho de piezas rígidas (como los personajes de PS1).
## Lo edita la pestaña "Modelos" y se exporta a una escena con AnimationPlayer.
##
## Cada pieza es un Dictionary:
##   id, nombre, rol, padre (id o -1), forma, tam (Vector3), seg, anillos,
##   pos (articulación respecto al padre), rot (grados), offset (centro de la
##   malla respecto a su articulación), afinar_arriba, afinar_abajo,
##   inclinar (Vector2), torcer, ruido, semilla, color, caras {índice: Color},
##   textura, tex_escala, doble_cara, brilla, visible
##
## Cada animación: {nombre, duracion, bucle, claves: [{t, poses: {id: {rot, mov}}}]}

@export var nombre := "modelo"
@export var tipo := "libre"
@export var partes: Array = []
@export var animaciones: Array = []
@export_enum("psx", "estandar") var material := "psx"
@export var jitter := 160.0
@export var objetivo := "ps1_personaje"
@export var escena_exportada := ""

const OBJETIVOS := {
	"ps1_objeto": ["PS1 objeto", 300],
	"ps1_personaje": ["PS1 personaje", 800],
	"ps1_escenario": ["PS1 pieza de escenario", 500],
	"ps2_objeto": ["PS2 objeto", 2000],
	"ps2_personaje": ["PS2 personaje", 6000],
	"ps2_escenario": ["PS2 pieza de escenario", 4000],
}

static func pieza_nueva(id: int, forma: String = "caja") -> Dictionary:
	return {
		"id": id, "nombre": "pieza_%d" % id, "rol": "", "padre": -1, "forma": forma,
		"tam": Vector3(0.5, 0.5, 0.5), "seg": 8, "anillos": 6,
		"pos": Vector3.ZERO, "rot": Vector3.ZERO, "offset": Vector3.ZERO,
		"afinar_arriba": 1.0, "afinar_abajo": 1.0, "inclinar": Vector2.ZERO, "torcer": 0.0,
		"ruido": 0.0, "semilla": 1, "color": Color(0.8, 0.8, 0.8), "caras": {},
		"textura": "", "tex_escala": 1.0, "doble_cara": false, "brilla": false, "visible": true,
	}

func siguiente_id() -> int:
	var m := 0
	for p in partes:
		m = max(m, int(p.id))
	return m + 1

func buscar(id: int) -> Dictionary:
	for p in partes:
		if int(p.id) == id:
			return p
	return {}

func buscar_por_nombre(n: String) -> Dictionary:
	for p in partes:
		if p.nombre == n:
			return p
	return {}

func buscar_rol(r: String) -> Dictionary:
	for p in partes:
		if p.get("rol", "") == r:
			return p
	return {}

func hijos(id: int) -> Array:
	return partes.filter(func(p): return int(p.padre) == id)

## La pieza y todos sus descendientes.
func subarbol(id: int) -> Array:
	var out := [id]
	var i := 0
	while i < out.size():
		for h in hijos(out[i]):
			out.append(int(h.id))
		i += 1
	return out

func nombre_unico(base: String, ignorar_id: int = -999) -> String:
	var n := base
	var k := 1
	while true:
		var usado := false
		for p in partes:
			if p.nombre == n and int(p.id) != ignorar_id:
				usado = true
				break
		if not usado:
			return n
		k += 1
		n = "%s_%d" % [base, k]
	return n

func triangulos() -> int:
	var t := 0
	for p in partes:
		if p.get("visible", true):
			t += MallaLP.contar_triangulos(p)
	return t

func animacion(nombre_anim: String) -> Dictionary:
	for a in animaciones:
		if a.nombre == nombre_anim:
			return a
	return {}
