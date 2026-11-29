@tool
class_name MallaLP
extends RefCounted
## Genera la malla low-poly de una pieza (sombreado plano, colores por cara).

const FORMAS := ["caja", "cilindro", "cono", "esfera", "cuna", "piramide", "roca", "plano", "texto"]
const NOMBRES := {
	"caja": "Caja", "cilindro": "Cilindro", "cono": "Cono", "esfera": "Esfera",
	"cuna": "Cuña (rampa)", "piramide": "Pirámide", "roca": "Roca", "plano": "Plano",
	"texto": "Texto 3D",
}
## Formas que usan "seg" (lados) y "anillos".
const CON_SEG := ["cilindro", "cono", "esfera", "roca"]
const CON_ANILLOS := ["esfera", "roca"]

## Caché de geometría de texto (regenerarla es costoso). Clave: "texto|profundidad".
static var _cache_texto := {}

## Polígonos de la pieza ya deformados, escalados y desplazados, en el espacio
## de su articulación. Cada polígono: PackedVector3Array ordenado hacia afuera.
static func poligonos(p: Dictionary) -> Array:
	var base := _forma(p)
	var out := []
	var tam: Vector3 = p.get("tam", Vector3.ONE)
	var off: Vector3 = p.get("offset", Vector3.ZERO)
	for poly in base:
		var pts := PackedVector3Array()
		for v in poly:
			pts.append(_deformar(v, p) * tam + off)
		out.append(pts)
	return out

static func contar_triangulos(p: Dictionary) -> int:
	var n := 0
	for poly in _forma(p):
		n += poly.size() - 2
	if p.get("doble_cara", false):
		n *= 2
	return n

## Arrays listos para ArrayMesh + "cara_de_tri" (índice de polígono por triángulo).
static func arrays(p: Dictionary) -> Dictionary:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var cara_de_tri := PackedInt32Array()
	var col: Color = p.get("color", Color.WHITE)
	var caras: Dictionary = p.get("caras", {})
	var esc: float = float(p.get("tex_escala", 1.0))
	var polys := poligonos(p)
	var doble: bool = p.get("doble_cara", false)
	for fi in polys.size():
		var poly: PackedVector3Array = polys[fi]
		if poly.size() < 3:
			continue
		var n := _normal(poly)
		var c: Color = caras.get(fi, caras.get(str(fi), col))
		for lado in ([1, -1] if doble else [1]):
			for j in range(1, poly.size() - 1):
				var tri := [poly[0], poly[j], poly[j + 1]]
				# Godot usa orden horario para las caras de frente
				var orden := [0, 2, 1] if lado == 1 else [0, 1, 2]
				for k in orden:
					verts.append(tri[k])
					normals.append(n * lado)
					colors.append(c)
					uvs.append(_uv(tri[k], n) * esc)
				cara_de_tri.append(fi)
	return {"verts": verts, "normals": normals, "colors": colors, "uvs": uvs, "cara_de_tri": cara_de_tri}

static func malla(p: Dictionary, mat: Material) -> ArrayMesh:
	var a := arrays(p)
	var m := ArrayMesh.new()
	if a.verts.is_empty():
		return m
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = a.verts
	arr[Mesh.ARRAY_NORMAL] = a.normals
	arr[Mesh.ARRAY_COLOR] = a.colors
	arr[Mesh.ARRAY_TEX_UV] = a.uvs
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if mat:
		m.surface_set_material(0, mat)
	return m

## Material de una pieza según el modelo (PSX o estándar).
static func material(modelo, p: Dictionary) -> Material:
	var tex: Texture2D = null
	var tp := str(p.get("textura", ""))
	if tp != "" and ResourceLoader.exists(tp):
		tex = load(tp)
	var doble: bool = p.get("doble_cara", false)
	if modelo == null or modelo.material == "psx":
		var m := ShaderMaterial.new()
		m.shader = load("res://addons/taller3d/shaders/psx_modelo_doble.gdshader" if doble else "res://addons/taller3d/shaders/psx_modelo.gdshader")
		m.set_shader_parameter("resolucion_jitter", modelo.jitter if modelo else 160.0)
		if tex:
			m.set_shader_parameter("textura", tex)
		m.set_shader_parameter("brillo_propio", 1.2 if p.get("brilla", false) else 0.0)
		return m
	var s := StandardMaterial3D.new()
	s.vertex_color_use_as_albedo = true
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.roughness = 1.0
	s.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if tex:
		s.albedo_texture = tex
	if doble:
		s.cull_mode = BaseMaterial3D.CULL_DISABLED
	if p.get("brilla", false):
		s.emission_enabled = true
		s.emission = p.get("color", Color.WHITE)
		s.emission_energy_multiplier = 1.2
	return s

# ------------------------------------------------------------------ formas (espacio unitario -0.5..0.5)

static func _forma(p: Dictionary) -> Array:
	var n := clampi(int(p.get("seg", 8)), 3, 64)
	var m := clampi(int(p.get("anillos", 6)), 2, 48)
	var polys := []
	match str(p.get("forma", "caja")):
		"texto":
			return _forma_texto(p)
		"caja":
			var c := []
			for i in 8:
				c.append(Vector3(-0.5 if i & 1 == 0 else 0.5, -0.5 if i & 2 == 0 else 0.5, -0.5 if i & 4 == 0 else 0.5))
			for f in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
				polys.append([c[f[0]], c[f[1]], c[f[2]], c[f[3]]])
		"cilindro":
			var ab := _anillo(n, -0.5, 0.5)
			var ar := _anillo(n, 0.5, 0.5)
			for i in n:
				var j := (i + 1) % n
				polys.append([ab[i], ab[j], ar[j], ar[i]])
			polys.append(ab)
			polys.append(ar)
		"cono":
			var ab := _anillo(n, -0.5, 0.5)
			var punta := Vector3(0, 0.5, 0)
			for i in n:
				polys.append([ab[i], ab[(i + 1) % n], punta])
			polys.append(ab)
		"esfera", "roca":
			if p.get("forma") == "roca":
				n = clampi(int(p.get("seg", 6)), 3, 64)
				m = clampi(int(p.get("anillos", 4)), 2, 48)
			var anillos := []
			for k in range(1, m):
				var a := PI * k / m
				anillos.append(_anillo(n, -cos(a) * 0.5, sin(a) * 0.5))
			var sur := Vector3(0, -0.5, 0)
			var norte := Vector3(0, 0.5, 0)
			for i in n:
				var j := (i + 1) % n
				polys.append([sur, anillos[0][j], anillos[0][i]])
				for k in range(anillos.size() - 1):
					polys.append([anillos[k][i], anillos[k][j], anillos[k + 1][j], anillos[k + 1][i]])
				polys.append([anillos[-1][i], anillos[-1][j], norte])
		"cuna":
			var b0 := Vector3(-0.5, -0.5, -0.5)
			var b1 := Vector3(0.5, -0.5, -0.5)
			var b2 := Vector3(0.5, -0.5, 0.5)
			var b3 := Vector3(-0.5, -0.5, 0.5)
			var t0 := Vector3(-0.5, 0.5, 0.5)
			var t1 := Vector3(0.5, 0.5, 0.5)
			polys = [[b0, b1, b2, b3], [b3, b2, t1, t0], [b0, t0, t1, b1], [b0, b3, t0], [b1, t1, b2]]
		"piramide":
			var b := [Vector3(-0.5, -0.5, -0.5), Vector3(0.5, -0.5, -0.5), Vector3(0.5, -0.5, 0.5), Vector3(-0.5, -0.5, 0.5)]
			var top := Vector3(0, 0.5, 0)
			polys.append(b)
			for i in 4:
				polys.append([b[i], b[(i + 1) % 4], top])
		"plano":
			polys.append([Vector3(-0.5, 0, -0.5), Vector3(-0.5, 0, 0.5), Vector3(0.5, 0, 0.5), Vector3(0.5, 0, -0.5)])
			return polys
	# Orientar todos los polígonos hacia afuera
	for i in polys.size():
		var poly: Array = polys[i]
		var centro := Vector3.ZERO
		for v in poly:
			centro += v
		centro /= poly.size()
		if _normal(PackedVector3Array(poly)).dot(centro) < 0.0:
			poly.reverse()
	return polys

## Genera la palabra en 3D con TextMesh y la devuelve como polígonos (triángulos)
## normalizados al espacio unitario -0.5..0.5, para que escale como las demás formas.
static func _forma_texto(p: Dictionary) -> Array:
	var txt := str(p.get("texto", "TEXTO"))
	var prof := float(p.get("profundidad", 0.3))
	var clave := txt + "|" + str(prof)
	if _cache_texto.has(clave):
		return _cache_texto[clave]
	var polys := _generar_texto(txt, prof)
	_cache_texto[clave] = polys
	return polys

static func _generar_texto(txt: String, prof: float) -> Array:
	var polys := []
	var tm := TextMesh.new()
	tm.text = txt if txt.strip_edges() != "" else " "
	tm.font_size = 16
	tm.pixel_size = 0.02
	tm.depth = maxf(prof, 0.0)
	var arr: Array = tm.get_mesh_arrays()
	if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null:
		return polys
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	if verts.is_empty():
		return polys
	# AABB para centrar y normalizar (ajustando por el mayor de ancho/alto)
	var mn := Vector3(INF, INF, INF)
	var mx := -mn
	for v in verts:
		mn = mn.min(v)
		mx = mx.max(v)
	var centro := (mn + mx) * 0.5
	var dim := mx - mn
	var escala := 1.0 / maxf(maxf(dim.x, dim.y), 0.001)
	var idx = arr[Mesh.ARRAY_INDEX]
	if idx != null and idx.size() > 0:
		for i in range(0, idx.size(), 3):
			var tri := PackedVector3Array()
			for k in 3:
				tri.append((verts[idx[i + k]] - centro) * escala)
			polys.append(tri)
	else:
		for i in range(0, verts.size() - 2, 3):
			var tri := PackedVector3Array()
			for k in 3:
				tri.append((verts[i + k] - centro) * escala)
			polys.append(tri)
	return polys

static func _anillo(n: int, y: float, r: float) -> Array:
	var out := []
	var desfase := PI / n # una cara plana mirando al frente
	for i in n:
		var a := TAU * i / n + desfase
		out.append(Vector3(sin(a) * r, y, cos(a) * r))
	return out

static func _deformar(v: Vector3, p: Dictionary) -> Vector3:
	var o := v
	var t := v.y + 0.5
	var s := lerpf(float(p.get("afinar_abajo", 1.0)), float(p.get("afinar_arriba", 1.0)), t)
	v.x *= s
	v.z *= s
	var tw := deg_to_rad(float(p.get("torcer", 0.0))) * t
	if tw != 0.0:
		v = Vector3(v.x * cos(tw) - v.z * sin(tw), v.y, v.x * sin(tw) + v.z * cos(tw))
	var inc: Vector2 = p.get("inclinar", Vector2.ZERO)
	v.x += inc.x * t
	v.z += inc.y * t
	var ru := float(p.get("ruido", 0.0))
	if p.get("forma") == "roca" and ru == 0.0:
		ru = 0.35
	if ru > 0.0:
		# Mismo desplazamiento para vértices compartidos (sin grietas)
		var h := hash(Vector3i((o * 1000.0).round())) ^ int(p.get("semilla", 1)) * 2654435761
		var r := Vector3(float(h & 1023) / 1023.0, float((h >> 10) & 1023) / 1023.0, float((h >> 20) & 1023) / 1023.0) - Vector3(0.5, 0.5, 0.5)
		v += r * ru * 0.5
	return v

static func _normal(poly: PackedVector3Array) -> Vector3:
	var n := Vector3.ZERO
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		n += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
	return n.normalized() if n.length_squared() > 0.0 else Vector3.UP

static func _uv(v: Vector3, n: Vector3) -> Vector2:
	var a := n.abs()
	if a.x >= a.y and a.x >= a.z:
		return Vector2(v.z * sign(n.x), -v.y)
	if a.y >= a.z:
		return Vector2(v.x, v.z * sign(n.y))
	return Vector2(-v.x * sign(n.z), -v.y)

## Intersección rayo-pieza (espacio de la articulación). Devuelve
## {dist, cara} o {} si no toca.
static func rayo(p: Dictionary, desde: Vector3, dir: Vector3) -> Dictionary:
	var mejor := {}
	var polys := poligonos(p)
	for fi in polys.size():
		var poly: PackedVector3Array = polys[fi]
		for j in range(1, poly.size() - 1):
			var d := _tri(desde, dir, poly[0], poly[j], poly[j + 1])
			if d > 0.0 and (mejor.is_empty() or d < mejor.dist):
				mejor = {"dist": d, "cara": fi}
	return mejor

static func _tri(o: Vector3, d: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var e1 := b - a
	var e2 := c - a
	var h := d.cross(e2)
	var det := e1.dot(h)
	if absf(det) < 1e-9:
		return -1.0
	var f := 1.0 / det
	var s := o - a
	var u := f * s.dot(h)
	if u < 0.0 or u > 1.0:
		return -1.0
	var q := s.cross(e1)
	var v := f * d.dot(q)
	if v < 0.0 or u + v > 1.0:
		return -1.0
	return f * e2.dot(q)
