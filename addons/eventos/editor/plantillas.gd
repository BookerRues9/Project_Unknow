@tool
extends RefCounted

const Cat = preload("../runtime/catalogo.gd")
## Plantillas listas para usar. Cada una devuelve una lista de eventos.
## "ruta": true → crea también una ruta de patrulla con 3 puntos.

static func _ev(id: String, p: Dictionary = {}, acciones: Array = [], una_vez := false) -> Dictionary:
	var e := Cat.nuevo_evento(id)
	e.p.merge(p, true)
	e.una_vez = una_vez
	e.acciones = acciones
	return e

static func _ac(id: String, p: Dictionary = {}) -> Dictionary:
	var a := Cat.nueva_accion(id)
	a.p.merge(p, true)
	return a

static func lista() -> Array:
	return [
		["Historia", "NPC que habla", "Al acercarte y pulsar Z dice unas líneas."],
		["Historia", "NPC que recuerda que ya hablaron", "La 1ª vez dice algo y después otra cosa."],
		["Historia", "NPC que pregunta (Sí / No)", "Te hace una pregunta y responde según lo que elijas."],
		["Historia", "Cinemática al entrar en una zona", "Ponlo en un Node3D o Area3D. Se ejecuta una sola vez."],
		["Historia", "Cinemática al empezar el nivel", "Fundido desde negro + título + diálogo."],
		["Interacción", "Cofre que da un objeto", "Se abre una vez y te da un objeto."],
		["Interacción", "Puerta con llave", "Si tienes la llave se abre; si no, avisa."],
		["Interacción", "Objeto recogible", "Al tocarlo lo recoges y desaparece (para siempre)."],
		["Interacción", "Palanca (envía mensaje)", "Envía el mensaje \"abrir_puerta\"."],
		["Interacción", "Puerta que se abre con mensaje", "Sube cuando recibe \"abrir_puerta\"."],
		["Interacción", "Zona corrupta que se rompe con mensaje", "Ponlo en una ZonaCorrupta3D: se rompe al recibir \"romper_zona\"."],
		["Interacción", "Punto de guardado", "Pregunta si quieres guardar la partida."],
		["Interacción", "Puerta a otra escena", "Al tocarla cambia de escena (con tu transición)."],
		["Enemigos", "Enemigo que te persigue al verte", "Deambula; si te ve te persigue; si te toca reinicia."],
		["Enemigos", "Enemigo que patrulla", "Recorre una ruta (se crea sola); si te ve te persigue."],
		["Enemigos", "Enemigo que siempre te persigue", "Va directo a por ti."],
		["Enemigos", "Criatura que huye", "Se escapa cuando te acercas."],
	]

static func crear(nombre: String, objeto: String) -> Dictionary:
	var o := objeto.to_snake_case()
	match nombre:
		"NPC que habla":
			return {"datos": [_ev("interactuar", {}, [
				_ac("mirar"),
				_ac("dialogo", {"texto": "¡Hola! Soy %s.\nBonito día, ¿no?" % objeto})])]}
		"NPC que recuerda que ya hablaron":
			return {"datos": [_ev("interactuar", {}, [
				_ac("mirar"),
				_ac("si_var", {"var": "hablo_" + o, "comp": "=", "valor": "1"}),
				_ac("dialogo", {"texto": "Ya te lo dije, ve al norte."}),
				_ac("si_no"),
				_ac("dialogo", {"texto": "Eres nuevo por aquí.\nSi buscas la salida, ve al norte."}),
				_ac("var", {"var": "hablo_" + o, "op": "=", "valor": "1"}),
				_ac("fin_si")])]}
		"NPC que pregunta (Sí / No)":
			return {"datos": [_ev("interactuar", {}, [
				_ac("mirar"),
				_ac("elegir", {"pregunta": "¿Me ayudas a buscar mi gato?", "opciones": "Sí|No", "var": "respuesta"}),
				_ac("si_var", {"var": "respuesta", "comp": "=", "valor": "1"}),
				_ac("dialogo", {"texto": "¡Gracias! Se fue hacia el bosque."}),
				_ac("var", {"var": "mision_gato", "op": "=", "valor": "1"}),
				_ac("si_no"),
				_ac("dialogo", {"texto": "Vaya... bueno."}),
				_ac("fin_si")])]}
		"Cinemática al entrar en una zona":
			return {"datos": [_ev("tocar", {"radio": 1.5}, [
				_ac("bloquear", {"si": true}),
				_ac("comentario", {"texto": "Pon aquí una Camera3D de la escena con la acción Cámara a…"}),
				_ac("temblor", {"fuerza": 0.1, "seg": 0.5}),
				_ac("dialogo", {"texto": "¿Qué fue eso...?"}),
				_ac("esperar", {"seg": 0.5}),
				_ac("camara_volver"),
				_ac("bloquear", {"si": false})], true)]}
		"Cinemática al empezar el nivel":
			return {"datos": [_ev("inicio", {}, [
				_ac("bloquear", {"si": true}),
				_ac("fundido", {"tipo": "A negro", "seg": 0.01}),
				_ac("texto", {"texto": "Capítulo 1", "seg": 2.5, "esperar": true}),
				_ac("fundido", {"tipo": "Desde negro", "seg": 1.0}),
				_ac("dialogo", {"texto": "Este lugar me resulta familiar..."}),
				_ac("bloquear", {"si": false})], true)]}
		"Cofre que da un objeto":
			return {"datos": [_ev("interactuar", {"aviso": "!"}, [
				_ac("animacion", {"anim": "abrir", "esperar": true}),
				_ac("dar", {"obj": "pocion", "cant": 1}),
				_ac("dialogo", {"texto": "Encontraste una poción."})], true)]}
		"Puerta con llave":
			return {"datos": [_ev("interactuar", {}, [
				_ac("si_obj", {"obj": "llave", "cant": 1}),
				_ac("quitar", {"obj": "llave", "cant": 1}),
				_ac("dialogo", {"texto": "Usaste la llave."}),
				_ac("mover_nodo", {"mov": Vector3(0, 3, 0), "seg": 1.0}),
				_ac("destruir", {"recordar": true}),
				_ac("si_no"),
				_ac("dialogo", {"texto": "Está cerrada con llave."}),
				_ac("fin_si")])]}
		"Objeto recogible":
			return {"datos": [_ev("tocar", {"radio": 0.7}, [
				_ac("dar", {"obj": o if o != "" else "moneda", "cant": 1}),
				_ac("destruir", {"recordar": true})], true),
				_ev("cada", {"seg": 0.01}, [_ac("rotar_nodo", {"rot": Vector3(0, 90, 0), "seg": 0.5, "esperar": true})])]}
		"Palanca (envía mensaje)":
			return {"datos": [_ev("interactuar", {}, [
				_ac("rotar_nodo", {"rot": Vector3(0, 0, -60), "seg": 0.3}),
				_ac("mensaje", {"nombre": "abrir_puerta"})], true)]}
		"Puerta que se abre con mensaje":
			return {"datos": [_ev("mensaje", {"nombre": "abrir_puerta"}, [
				_ac("temblor", {"fuerza": 0.05, "seg": 1.2}),
				_ac("mover_nodo", {"mov": Vector3(0, 3, 0), "seg": 1.2}),
				_ac("activar", {"si": false})])]}
		"Zona corrupta que se rompe con mensaje":
			return {"datos": [_ev("mensaje", {"nombre": "romper_zona"}, [
				_ac("temblor", {"fuerza": 0.08, "seg": 0.6}),
				_ac("zona", {"que": "Romper", "seg": 1.2})], true)]}
		"Punto de guardado":
			return {"datos": [_ev("interactuar", {"aviso": "S"}, [
				_ac("elegir", {"pregunta": "¿Guardar la partida?", "opciones": "Sí|No", "var": "respuesta"}),
				_ac("si_var", {"var": "respuesta", "comp": "=", "valor": "1"}),
				_ac("guardar", {"ranura": 1}),
				_ac("fin_si")])]}
		"Puerta a otra escena":
			return {"datos": [_ev("tocar", {"radio": 0.8}, [
				_ac("bloquear", {"si": true}),
				_ac("escena", {"ruta": ""})])]}
		"Enemigo que te persigue al verte":
			return {"datos": [
				_ev("inicio", {}, [_ac("comportamiento", {"tipo": "Deambular", "vel": 1.2, "radio": 4.0})]),
				_ev("ver", {"dist": 8.0, "angulo": 120.0}, [
					_ac("detener"), _ac("mirar"), _ac("esperar", {"seg": 0.3}),
					_ac("comportamiento", {"tipo": "Perseguir al jugador", "vel": 3.0})]),
				_ev("perder", {"seg": 2.5}, [_ac("comportamiento", {"tipo": "Deambular", "vel": 1.2, "radio": 4.0})]),
				_ev("tocar", {"radio": 0.7}, [
					_ac("bloquear", {"si": true}), _ac("detener"),
					_ac("temblor", {"fuerza": 0.2, "seg": 0.4}),
					_ac("fundido", {"tipo": "A negro", "color": "Rojo", "seg": 0.5}),
					_ac("escena", {"ruta": ""})])]}
		"Enemigo que patrulla":
			return {"ruta": true, "datos": [
				_ev("inicio", {}, [_ac("comportamiento", {"tipo": "Patrullar", "vel": 1.5, "ruta": "__RUTA__"})]),
				_ev("ver", {"dist": 7.0, "angulo": 100.0}, [
					_ac("detener"), _ac("mirar"), _ac("esperar", {"seg": 0.4}),
					_ac("comportamiento", {"tipo": "Perseguir al jugador", "vel": 2.8})]),
				_ev("perder", {"seg": 2.0}, [_ac("comportamiento", {"tipo": "Patrullar", "vel": 1.5, "ruta": "__RUTA__"})]),
				_ev("tocar", {"radio": 0.7}, [
					_ac("bloquear", {"si": true}), _ac("detener"),
					_ac("fundido", {"tipo": "A negro", "color": "Rojo", "seg": 0.5}),
					_ac("escena", {"ruta": ""})])]}
		"Enemigo que siempre te persigue":
			return {"datos": [
				_ev("inicio", {}, [_ac("comportamiento", {"tipo": "Perseguir al jugador", "vel": 2.0})]),
				_ev("tocar", {"radio": 0.7}, [
					_ac("bloquear", {"si": true}),
					_ac("fundido", {"tipo": "A negro", "seg": 0.5}),
					_ac("escena", {"ruta": ""})])]}
		"Criatura que huye":
			return {"datos": [
				_ev("inicio", {}, [_ac("comportamiento", {"tipo": "Deambular", "vel": 1.0, "radio": 3.0})]),
				_ev("cerca", {"dist": 4.0}, [_ac("comportamiento", {"tipo": "Huir del jugador", "vel": 3.5})]),
				_ev("lejos", {"dist": 7.0}, [_ac("comportamiento", {"tipo": "Deambular", "vel": 1.0, "radio": 3.0})])]}
	return {"datos": []}
