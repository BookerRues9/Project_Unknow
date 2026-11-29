@tool
class_name AnimLP
extends RefCounted
## Poses y animaciones de piezas rígidas.
## Una pose de pieza es {rot: Vector3 (grados extra), mov: Vector3 (metros extra)}.

## Animaciones automáticas disponibles para cada tipo de modelo.
const POR_TIPO := {
	"humanoide": ["quieto", "caminar", "correr", "saltar", "atacar", "golpeado", "morir", "saludar", "agacharse"],
	"cuadrupedo": ["quieto", "caminar", "correr", "atacar", "golpeado", "morir"],
	"arana": ["quieto", "caminar", "atacar", "morir"],
	"serpiente": ["quieto", "reptar", "atacar"],
	"volador": ["quieto", "aletear", "planear", "atacar"],
	"fantasma": ["quieto", "flotar", "atacar"],
	"objeto": ["girar", "flotar", "abrir", "cerrar", "temblar"],
	"escenario": ["temblar", "mecerse"],
	"libre": ["girar", "flotar", "temblar"],
}

const NOMBRES := {
	"quieto": "Quieto (respirar)", "caminar": "Caminar", "correr": "Correr", "saltar": "Saltar",
	"atacar": "Atacar", "golpeado": "Recibir golpe", "morir": "Morir", "saludar": "Saludar",
	"agacharse": "Agacharse", "reptar": "Reptar", "aletear": "Aletear", "planear": "Planear",
	"flotar": "Flotar", "girar": "Girar", "abrir": "Abrir", "cerrar": "Cerrar", "temblar": "Temblar",
	"mecerse": "Mecerse (viento)",
}

# ------------------------------------------------------------------ evaluar

static func pose(anim: Dictionary, id: int, t: float) -> Dictionary:
	var claves := []
	for c in anim.get("claves", []):
		if c.poses.has(id):
			claves.append(c)
	if claves.is_empty():
		return {"rot": Vector3.ZERO, "mov": Vector3.ZERO}
	claves.sort_custom(func(a, b): return a.t < b.t)
	var dur := float(anim.get("duracion", 1.0))
	var bucle: bool = anim.get("bucle", false)
	if claves.size() == 1:
		return claves[0].poses[id]
	var a = null
	var b = null
	var ta := 0.0
	var tb := 0.0
	if t <= claves[0].t:
		if bucle:
			a = claves[-1]; b = claves[0]; ta = claves[-1].t - dur; tb = claves[0].t
		else:
			return claves[0].poses[id]
	elif t >= claves[-1].t:
		if bucle:
			a = claves[-1]; b = claves[0]; ta = claves[-1].t; tb = claves[0].t + dur
		else:
			return claves[-1].poses[id]
	else:
		for i in claves.size() - 1:
			if t >= claves[i].t and t <= claves[i + 1].t:
				a = claves[i]; b = claves[i + 1]; ta = a.t; tb = b.t
				break
	var k := 0.0 if tb - ta <= 0.0001 else (t - ta) / (tb - ta)
	var pa: Dictionary = a.poses[id]
	var pb: Dictionary = b.poses[id]
	return {"rot": (pa.rot as Vector3).lerp(pb.rot, k), "mov": (pa.mov as Vector3).lerp(pb.mov, k)}

## Pone una pose en la clave del tiempo t (la crea si no existe).
static func fijar(anim: Dictionary, id: int, t: float, rot: Vector3, mov: Vector3) -> void:
	var c := clave_en(anim, t)
	if c.is_empty():
		c = {"t": snappedf(t, 0.01), "poses": {}}
		anim.claves.append(c)
		anim.claves.sort_custom(func(x, y): return x.t < y.t)
	c.poses[id] = {"rot": rot, "mov": mov}

static func clave_en(anim: Dictionary, t: float) -> Dictionary:
	for c in anim.get("claves", []):
		if absf(c.t - t) < 0.02:
			return c
	return {}

static func nueva(nombre: String, dur: float = 1.0, bucle: bool = true) -> Dictionary:
	return {"nombre": nombre, "duracion": dur, "bucle": bucle, "claves": []}

# ------------------------------------------------------------------ plantillas

static var _a: Dictionary
static var _m

## Crea una animación automática para el modelo (según los roles de sus piezas).
static func generar(modelo, clave: String) -> Dictionary:
	_m = modelo
	var info := _info(clave)
	_a = nueva(clave, info[0], info[1])
	var n: int = info[2]
	var bucle: bool = info[1]
	for i in n:
		# En bucle no se repite el final (es igual al inicio)
		var f := float(i) / float(n if bucle else n - 1)
		_muestra(clave, f, f * info[0])
	var out := _a
	_a = {}
	_m = null
	return out

## [duración, bucle, muestras]
static func _info(c: String) -> Array:
	match c:
		"quieto": return [2.0, true, 8]
		"caminar": return [1.0, true, 12]
		"correr": return [0.6, true, 12]
		"saltar": return [0.9, false, 10]
		"atacar": return [0.6, false, 9]
		"golpeado": return [0.4, false, 6]
		"morir": return [1.0, false, 8]
		"saludar": return [1.2, true, 12]
		"agacharse": return [0.5, false, 5]
		"reptar": return [1.2, true, 12]
		"aletear": return [0.5, true, 10]
		"planear": return [2.0, true, 8]
		"flotar": return [2.0, true, 10]
		"girar": return [2.0, true, 8]
		"abrir", "cerrar": return [0.6, false, 6]
		"temblar": return [0.3, true, 6]
		"mecerse": return [3.0, true, 10]
	return [1.0, true, 8]

static func _r(rol: String, rot: Vector3, mov: Vector3 = Vector3.ZERO, t: float = 0.0) -> void:
	var p: Dictionary = _m.buscar_rol(rol)
	if p.is_empty():
		return
	fijar(_a, int(p.id), t, rot, mov)

static func _raiz() -> Dictionary:
	for p in _m.partes:
		if int(p.padre) == -1:
			return p
	return {}

## f: fase 0..1, t: segundos.
static func _muestra(c: String, f: float, t: float) -> void:
	var p := f * TAU
	var tipo: String = _m.tipo
	match tipo:
		"humanoide": _humanoide(c, f, p, t)
		"cuadrupedo": _cuadrupedo(c, f, p, t)
		"arana": _arana(c, f, p, t)
		"serpiente": _serpiente(c, f, p, t)
		"volador": _volador(c, f, p, t)
		"fantasma": _fantasma(c, f, p, t)
	_generico(c, f, p, t)

static func _generico(c: String, f: float, p: float, t: float) -> void:
	var raiz := _raiz()
	if raiz.is_empty():
		return
	var id := int(raiz.id)
	match c:
		"girar": fijar(_a, id, t, Vector3(0, -360.0 * f, 0), Vector3.ZERO)
		"flotar":
			if _m.tipo in ["objeto", "libre"]:
				fijar(_a, id, t, Vector3(0, sin(p) * 15.0, 0), Vector3(0, 0.08 + sin(p) * 0.08, 0))
		"temblar": fijar(_a, id, t, Vector3(sin(p * 3.0) * 2.0, 0, cos(p * 2.0) * 2.0), Vector3(sin(p * 5.0) * 0.02, 0, 0))
		"mecerse": fijar(_a, id, t, Vector3(sin(p) * 3.0, 0, sin(p + 0.7) * 2.0), Vector3.ZERO)
		"abrir", "cerrar":
			var k := f if c == "abrir" else 1.0 - f
			k = ease(k, -2.0)
			_r("tapa", Vector3(110.0 * k, 0, 0), Vector3.ZERO, t)
			_r("hoja", Vector3(0, 100.0 * k, 0), Vector3.ZERO, t)

static func _lados(fn: Callable) -> void:
	fn.call("izq", -1.0, 0.0)
	fn.call("der", 1.0, PI)

static func _humanoide(c: String, f: float, p: float, t: float) -> void:
	var cad: Dictionary = _m.buscar_rol("cadera")
	var alto: float = cad.pos.y if not cad.is_empty() else 1.0
	match c:
		"quieto":
			_r("torso", Vector3(sin(p) * 2.0, 0, 0), Vector3.ZERO, t)
			_r("cabeza", Vector3(sin(p + 0.6) * 3.0, sin(p * 0.5) * 4.0, 0), Vector3.ZERO, t)
			_r("cadera", Vector3.ZERO, Vector3(0, -0.01 + sin(p) * 0.01, 0), t)
			_lados(func(l, s, _o):
				_r("brazo_sup_" + l, Vector3(sin(p) * 2.0, 0, s * (4.0 + sin(p) * 2.0)), Vector3.ZERO, t)
				_r("brazo_inf_" + l, Vector3(8.0, 0, 0), Vector3.ZERO, t))
		"caminar", "correr":
			var correr := c == "correr"
			var pierna := 45.0 if correr else 28.0
			var rodilla := 75.0 if correr else 40.0
			var brazo := 50.0 if correr else 25.0
			var codo := 75.0 if correr else 15.0
			_r("cadera", Vector3(0, sin(p) * (8.0 if correr else 5.0), 0), Vector3(0, -absf(sin(p)) * (0.06 if correr else 0.03) + (0.03 if correr else 0.015), 0), t)
			_r("torso", Vector3(-12.0 if correr else -2.0, -sin(p) * (10.0 if correr else 6.0), 0), Vector3.ZERO, t)
			_r("cabeza", Vector3(10.0 if correr else 2.0, sin(p) * 4.0, 0), Vector3.ZERO, t)
			_lados(func(l, s, o):
				var q: float = p + o
				_r("pierna_sup_" + l, Vector3(pierna * sin(q) + (10.0 if correr else 0.0), 0, 0), Vector3.ZERO, t)
				_r("pierna_inf_" + l, Vector3(-rodilla * maxf(0.0, cos(q)) - (10.0 if correr else 3.0), 0, 0), Vector3.ZERO, t)
				_r("pie_" + l, Vector3(maxf(0.0, -sin(q)) * 15.0, 0, 0), Vector3.ZERO, t)
				_r("brazo_sup_" + l, Vector3(-brazo * sin(q), 0, s * 6.0), Vector3.ZERO, t)
				_r("brazo_inf_" + l, Vector3(codo + maxf(0.0, -sin(q)) * 15.0, 0, 0), Vector3.ZERO, t))
		"saltar":
			var agach := _curva(f, [[0.0, 0.0], [0.2, 1.0], [0.35, -0.3], [0.65, 0.2], [0.85, 0.8], [1.0, 0.0]])
			var aire := _curva(f, [[0.0, 0.0], [0.3, 0.0], [0.5, 1.0], [0.75, 0.6], [0.85, 0.0], [1.0, 0.0]])
			_r("cadera", Vector3(0, 0, 0), Vector3(0, -0.18 * maxf(agach, 0.0) + 0.45 * aire, 0), t)
			_r("torso", Vector3(-20.0 * maxf(agach, 0.0), 0, 0), Vector3.ZERO, t)
			_lados(func(l, s, _o):
				_r("pierna_sup_" + l, Vector3(55.0 * maxf(agach, 0.0) + 25.0 * aire, 0, 0), Vector3.ZERO, t)
				_r("pierna_inf_" + l, Vector3(-95.0 * maxf(agach, 0.0) - 40.0 * aire, 0, 0), Vector3.ZERO, t)
				_r("pie_" + l, Vector3(40.0 * maxf(agach, 0.0), 0, 0), Vector3.ZERO, t)
				_r("brazo_sup_" + l, Vector3(-35.0 * maxf(agach, 0.0) + 150.0 * aire, 0, s * 10.0), Vector3.ZERO, t)
				_r("brazo_inf_" + l, Vector3(20.0, 0, 0), Vector3.ZERO, t))
		"atacar":
			var g := _curva(f, [[0.0, 0.0], [0.3, -1.0], [0.5, 1.0], [0.75, 0.8], [1.0, 0.0]])
			_r("torso", Vector3(0, 25.0 * g, 0), Vector3.ZERO, t)
			_r("brazo_sup_der", Vector3(-70.0 * maxf(-g, 0.0) + 100.0 * maxf(g, 0.0), 0, 25.0 * maxf(-g, 0.0)), Vector3.ZERO, t)
			_r("brazo_inf_der", Vector3(90.0 * maxf(-g, 0.0) + 5.0, 0, 0), Vector3.ZERO, t)
			_r("brazo_sup_izq", Vector3(30.0 * absf(g), 0, -10.0), Vector3.ZERO, t)
			_r("pierna_sup_izq", Vector3(15.0 * maxf(g, 0.0), 0, 0), Vector3.ZERO, t)
			_r("pierna_inf_izq", Vector3(-15.0 * maxf(g, 0.0), 0, 0), Vector3.ZERO, t)
		"golpeado":
			var g := _curva(f, [[0.0, 0.0], [0.25, 1.0], [1.0, 0.0]])
			_r("torso", Vector3(18.0 * g, 0, 6.0 * g), Vector3.ZERO, t)
			_r("cabeza", Vector3(25.0 * g, 0, 0), Vector3.ZERO, t)
			_r("cadera", Vector3.ZERO, Vector3(0, 0, 0.08 * g), t)
			_lados(func(l, s, _o):
				_r("brazo_sup_" + l, Vector3(-30.0 * g, 0, s * 35.0 * g), Vector3.ZERO, t))
		"morir":
			var k := ease(f, -2.2)
			_r("cadera", Vector3(88.0 * k, 0, 0), Vector3(0, -(alto - 0.12) * k, 0.1 * k), t)
			_r("cabeza", Vector3(20.0 * k, 25.0 * k, 0), Vector3.ZERO, t)
			_lados(func(l, s, _o):
				_r("brazo_sup_" + l, Vector3(-40.0 * k, 0, s * 70.0 * k), Vector3.ZERO, t)
				_r("pierna_sup_" + l, Vector3(-10.0 * k, 0, s * 12.0 * k), Vector3.ZERO, t)
				_r("pierna_inf_" + l, Vector3(-20.0 * k, 0, 0), Vector3.ZERO, t))
		"saludar":
			_r("brazo_sup_der", Vector3(0, 0, 155.0), Vector3.ZERO, t)
			_r("brazo_inf_der", Vector3(0, 0, 25.0 * sin(p * 2.0)), Vector3.ZERO, t)
			_r("cabeza", Vector3(0, -10.0, 5.0 * sin(p)), Vector3.ZERO, t)
			_r("brazo_sup_izq", Vector3(0, 0, -5.0), Vector3.ZERO, t)
		"agacharse":
			var k := ease(f, -2.0)
			_r("cadera", Vector3.ZERO, Vector3(0, -0.35 * k, 0.05 * k), t)
			_r("torso", Vector3(-25.0 * k, 0, 0), Vector3.ZERO, t)
			_lados(func(l, s, _o):
				_r("pierna_sup_" + l, Vector3(80.0 * k, 0, s * 8.0 * k), Vector3.ZERO, t)
				_r("pierna_inf_" + l, Vector3(-110.0 * k, 0, 0), Vector3.ZERO, t)
				_r("pie_" + l, Vector3(30.0 * k, 0, 0), Vector3.ZERO, t)
				_r("brazo_sup_" + l, Vector3(30.0 * k, 0, s * 10.0), Vector3.ZERO, t))

static func _cuadrupedo(c: String, f: float, p: float, t: float) -> void:
	var cue: Dictionary = _m.buscar_rol("cuerpo")
	var alto: float = cue.pos.y if not cue.is_empty() else 0.5
	match c:
		"quieto":
			_r("cuerpo", Vector3(sin(p) * 1.5, 0, 0), Vector3(0, sin(p) * 0.01, 0), t)
			_r("cabeza", Vector3(sin(p) * 4.0, sin(p * 0.5) * 12.0, 0), Vector3.ZERO, t)
			_r("cola_1", Vector3(0, sin(p * 2.0) * 20.0, 0), Vector3.ZERO, t)
			_r("cola_2", Vector3(0, sin(p * 2.0 - 0.8) * 20.0, 0), Vector3.ZERO, t)
		"caminar", "correr":
			var correr := c == "correr"
			var a := 45.0 if correr else 25.0
			for pata in [["del_izq", 0.0], ["tra_der", 0.0 if not correr else PI], ["del_der", PI], ["tra_izq", PI if not correr else 0.0]]:
				var q: float = p + pata[1]
				_r("pata_%s_sup" % pata[0], Vector3(a * sin(q), 0, 0), Vector3.ZERO, t)
				var trasera: bool = pata[0].begins_with("tra")
				_r("pata_%s_inf" % pata[0], Vector3((1.0 if trasera else -1.0) * (50.0 if correr else 30.0) * maxf(0.0, cos(q)), 0, 0), Vector3.ZERO, t)
			_r("cuerpo", Vector3((sin(p) * 8.0) if correr else 0.0, 0, 0), Vector3(0, absf(sin(p)) * (0.06 if correr else 0.02), 0), t)
			_r("cuello", Vector3(-sin(p * 2.0) * (8.0 if correr else 4.0), 0, 0), Vector3.ZERO, t)
			_r("cola_1", Vector3(10.0 if correr else 0.0, sin(p) * 15.0, 0), Vector3.ZERO, t)
			_r("cola_2", Vector3(0, sin(p - 0.8) * 20.0, 0), Vector3.ZERO, t)
		"atacar":
			var g := _curva(f, [[0.0, 0.0], [0.3, -0.5], [0.5, 1.0], [0.75, 1.0], [1.0, 0.0]])
			_r("cuerpo", Vector3(-6.0 * g, 0, 0), Vector3(0, -0.04 * maxf(-g, 0.0), -0.15 * maxf(g, 0.0)), t)
			_r("cuello", Vector3(-25.0 * g, 0, 0), Vector3.ZERO, t)
			_r("mandibula", Vector3(-35.0 * maxf(g, 0.0), 0, 0), Vector3.ZERO, t)
			for pata in ["del_izq", "del_der"]:
				_r("pata_%s_sup" % pata, Vector3(-20.0 * maxf(-g, 0.0) + 25.0 * maxf(g, 0.0), 0, 0), Vector3.ZERO, t)
		"golpeado":
			var g := _curva(f, [[0.0, 0.0], [0.25, 1.0], [1.0, 0.0]])
			_r("cuerpo", Vector3(8.0 * g, 0, 10.0 * g), Vector3(0, 0, 0.1 * g), t)
			_r("cuello", Vector3(25.0 * g, 0, 0), Vector3.ZERO, t)
		"morir":
			var k := ease(f, -2.2)
			_r("cuerpo", Vector3(0, 0, 85.0 * k), Vector3(0, -(alto - 0.18) * k, 0), t)
			_r("cuello", Vector3(-20.0 * k, 0, 0), Vector3.ZERO, t)
			_r("mandibula", Vector3(-20.0 * k, 0, 0), Vector3.ZERO, t)

static func _arana(c: String, f: float, p: float, t: float) -> void:
	for i in 3:
		for lado in ["izq", "der"]:
			var s := -1.0 if lado == "izq" else 1.0
			var grupo := 0.0 if (i % 2 == 0) == (lado == "izq") else PI
			var n := "pata_%d_%s" % [i + 1, lado]
			match c:
				"quieto":
					_r(n + "_sup", Vector3(0, 0, s * sin(p + i) * 3.0), Vector3.ZERO, t)
				"caminar":
					var q := p + grupo
					_r(n + "_sup", Vector3(0, -s * 22.0 * sin(q), -s * 18.0 * maxf(0.0, cos(q))), Vector3.ZERO, t)
				"atacar":
					if i == 0:
						var g := _curva(f, [[0.0, 0.0], [0.4, 1.0], [0.6, -0.4], [1.0, 0.0]])
						_r(n + "_sup", Vector3(0, -s * 25.0 * g, -s * 45.0 * maxf(g, 0.0)), Vector3.ZERO, t)
				"morir":
					var k := ease(f, -2.0)
					_r(n + "_sup", Vector3(0, 0, -s * 70.0 * k), Vector3.ZERO, t)
					_r(n + "_inf", Vector3(0, 0, s * 60.0 * k), Vector3.ZERO, t)
	match c:
		"quieto": _r("abdomen", Vector3(sin(p) * 4.0, 0, 0), Vector3.ZERO, t)
		"caminar": _r("cuerpo", Vector3.ZERO, Vector3(0, absf(sin(p * 2.0)) * 0.015, 0), t)
		"atacar": _r("cuerpo", Vector3(-12.0 * _curva(f, [[0.0, 0.0], [0.4, 1.0], [1.0, 0.0]]), 0, 0), Vector3.ZERO, t)
		"morir": _r("cuerpo", Vector3(0, 0, 180.0 * ease(f, -2.0)), Vector3(0, 0.1 * ease(f, -2.0), 0), t)

static func _serpiente(c: String, f: float, p: float, t: float) -> void:
	for i in 8:
		var n := "seg_%d" % (i + 1)
		match c:
			"quieto": _r(n, Vector3(0, sin(p - i * 0.6) * 5.0, 0), Vector3.ZERO, t)
			"reptar": _r(n, Vector3(0, sin(p - i * 0.9) * 22.0, 0), Vector3.ZERO, t)
			"atacar":
				var g := _curva(f, [[0.0, 0.0], [0.35, -1.0], [0.55, 1.0], [1.0, 0.0]])
				if i < 3:
					_r(n, Vector3(25.0 * maxf(-g, 0.0) * (3 - i) / 3.0, 0, 0), Vector3.ZERO, t)
	if c == "atacar":
		var g := _curva(f, [[0.0, 0.0], [0.35, -1.0], [0.55, 1.0], [1.0, 0.0]])
		_r("seg_1", Vector3(40.0 * maxf(-g, 0.0), 0, 0), Vector3(0, 0.15 * maxf(-g, 0.0), -0.25 * maxf(g, 0.0)), t)
	_r("lengua", Vector3(0, sin(p * 6.0) * 15.0, 0), Vector3(0, 0, -0.03 * maxf(0.0, sin(p * 3.0))), t)

static func _volador(c: String, f: float, p: float, t: float) -> void:
	match c:
		"quieto", "aletear":
			var a := 40.0 if c == "aletear" else 6.0
			var q := p if c == "aletear" else p * 0.5
			_lados(func(l, s, _o):
				_r("ala_sup_" + l, Vector3(0, 0, -s * a * sin(q)), Vector3.ZERO, t)
				_r("ala_inf_" + l, Vector3(0, 0, -s * a * 0.7 * sin(q - 0.7)), Vector3.ZERO, t))
			_r("cuerpo", Vector3(sin(p) * 3.0, 0, 0), Vector3(0, -sin(q) * (0.06 if c == "aletear" else 0.01), 0), t)
			_r("cola", Vector3(sin(p) * 8.0, 0, 0), Vector3.ZERO, t)
		"planear":
			_lados(func(l, s, _o):
				_r("ala_sup_" + l, Vector3(0, 0, -s * (5.0 + sin(p) * 3.0)), Vector3.ZERO, t)
				_r("ala_inf_" + l, Vector3(0, 0, s * 4.0), Vector3.ZERO, t))
			_r("cuerpo", Vector3(-6.0, 0, sin(p) * 12.0), Vector3(0, sin(p) * 0.04, 0), t)
		"atacar":
			var g := _curva(f, [[0.0, 0.0], [0.4, -1.0], [0.65, 1.0], [1.0, 0.0]])
			_r("cuerpo", Vector3(-30.0 * maxf(g, 0.0) + 15.0 * maxf(-g, 0.0), 0, 0), Vector3(0, -0.2 * maxf(g, 0.0), -0.3 * maxf(g, 0.0)), t)
			_lados(func(l, s, _o):
				_r("ala_sup_" + l, Vector3(0, 0, s * 50.0 * maxf(-g, 0.0) - s * 30.0 * maxf(g, 0.0)), Vector3.ZERO, t))

static func _fantasma(c: String, f: float, p: float, t: float) -> void:
	match c:
		"quieto", "flotar":
			var a := 1.0 if c == "flotar" else 0.4
			_r("cuerpo", Vector3(sin(p) * 4.0 * a, sin(p * 0.5) * 10.0 * a, cos(p) * 5.0 * a), Vector3(0, sin(p) * 0.12 * a, 0), t)
			_lados(func(l, s, o):
				_r("brazo_" + l, Vector3(sin(p + o) * 15.0 * a, 0, s * sin(p) * 10.0), Vector3.ZERO, t))
		"atacar":
			var g := _curva(f, [[0.0, 0.0], [0.3, -1.0], [0.55, 1.0], [1.0, 0.0]])
			_r("cuerpo", Vector3(-20.0 * maxf(g, 0.0), 0, 0), Vector3(0, 0.15 * maxf(-g, 0.0), -0.4 * maxf(g, 0.0)), t)
			_lados(func(l, s, _o):
				_r("brazo_" + l, Vector3(-70.0 * maxf(g, 0.0), 0, -s * 30.0 * maxf(-g, 0.0)), Vector3.ZERO, t))

## Curva por puntos [[x, y], ...] interpolada suavemente.
static func _curva(x: float, pts: Array) -> float:
	for i in pts.size() - 1:
		if x >= pts[i][0] and x <= pts[i + 1][0]:
			var k: float = (x - pts[i][0]) / maxf(pts[i + 1][0] - pts[i][0], 0.0001)
			return lerpf(pts[i][1], pts[i + 1][1], smoothstep(0.0, 1.0, k))
	return pts[-1][1]
