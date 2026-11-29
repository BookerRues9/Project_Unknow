@tool
class_name EstiloCorrupcion
extends Resource
## Estilo de la corrupción: colores, formas y animación.
## Guárdalo como .tres para reutilizarlo en varias zonas (clic derecho → Guardar).

@export_group("Colores")
## Cuántos colores usar (1 a 4).
@export_range(1, 4) var num_colores: int = 2:
	set(v): num_colores = v; emit_changed()
@export var color_1: Color = Color(1.0, 0.1, 0.45):
	set(v): color_1 = v; emit_changed()
@export var color_2: Color = Color(0.1, 1.0, 0.9):
	set(v): color_2 = v; emit_changed()
@export var color_3: Color = Color(1, 1, 1):
	set(v): color_3 = v; emit_changed()
@export var color_4: Color = Color(0.5, 0.2, 1.0):
	set(v): color_4 = v; emit_changed()
## Cómo se reparten los colores.
@export_enum("Al azar", "Degradado por altura", "Ciclo en el tiempo", "Al azar y cambiando") var modo_color: int = 3:
	set(v): modo_color = v; emit_changed()
## Color de los agujeros.
@export var color_vacio: Color = Color.BLACK:
	set(v): color_vacio = v; emit_changed()
## Parte de los cuadritos que son agujeros (color vacío).
@export_range(0.0, 1.0) var agujeros: float = 0.45:
	set(v): agujeros = v; emit_changed()
@export_range(0.0, 4.0, 0.05) var brillo: float = 1.4:
	set(v): brillo = v; emit_changed()
## Unos cuadritos más oscuros que otros.
@export_range(0.0, 1.0) var variacion_brillo: float = 0.4:
	set(v): variacion_brillo = v; emit_changed()
## El brillo late.
@export_range(0.0, 1.0) var pulso: float = 0.0:
	set(v): pulso = v; emit_changed()
@export_range(0.0, 20.0, 0.1) var pulso_vel: float = 3.0:
	set(v): pulso_vel = v; emit_changed()
## Alto del degradado (modo Degradado).
@export_range(0.1, 50.0, 0.1) var altura_degradado: float = 3.0:
	set(v): altura_degradado = v; emit_changed()
@export_group("Forma")
## Forma de cada cuadrito.
@export_enum("Cuadrado", "Círculo", "Rombo", "Cruz", "Barras horizontales", "Barras verticales", "Marco", "Textura (tu sprite)") var forma: int = 0:
	set(v): forma = v; emit_changed()
## Tamaño de cada celda (metros).
@export_range(0.02, 2.0, 0.01) var tam_celda: float = 0.2:
	set(v): tam_celda = v; emit_changed()
## Ancho y alto de la celda (2,1 = rectángulos anchos).
@export var proporcion: Vector2 = Vector2(1, 1):
	set(v): proporcion = v; emit_changed()
## Cuánto de la celda ocupa la forma (menos = separados).
@export_range(0.1, 1.0) var relleno: float = 1.0:
	set(v): relleno = v; emit_changed()
## Grosor del borde (cuadrado / marco).
@export_range(0.0, 0.45) var borde: float = 0.08:
	set(v): borde = v; emit_changed()
@export_range(0.0, 1.0) var oscuridad_borde: float = 0.75:
	set(v): oscuridad_borde = v; emit_changed()
## Parte de las celdas que se juntan en bloques dobles.
@export_range(0.0, 1.0) var celdas_grandes: float = 0.0:
	set(v): celdas_grandes = v; emit_changed()
## Tu sprite para la forma «Textura» (usa la transparencia). Puede ser una hoja con varios cuadros.
@export var textura_forma: Texture2D = null:
	set(v): textura_forma = v; emit_changed()
## Columnas de la hoja de sprites.
@export_range(1, 16) var cuadros_x: int = 1:
	set(v): cuadros_x = v; emit_changed()
## Filas de la hoja de sprites.
@export_range(1, 16) var cuadros_y: int = 1:
	set(v): cuadros_y = v; emit_changed()
## Usar los colores del sprite en vez de los de arriba.
@export var textura_con_color: bool = false:
	set(v): textura_con_color = v; emit_changed()
@export_group("Animación")
## Cómo se mueven los cuadritos.
@export_enum("Enjambre", "Desplazar", "Lluvia", "Rasgado (glitch)", "Quieto") var movimiento: int = 0:
	set(v): movimiento = v; emit_changed()
## Cambios por segundo (parpadeo y colores).
@export_range(0.0, 30.0, 0.5) var velocidad: float = 6.0:
	set(v): velocidad = v; emit_changed()
## Cuántos se apagan un instante.
@export_range(0.0, 1.0) var parpadeo: float = 0.12:
	set(v): parpadeo = v; emit_changed()
## Fuerza del movimiento.
@export_range(0.0, 3.0, 0.05) var deriva: float = 0.5:
	set(v): deriva = v; emit_changed()
## Celdas por grupo que se mueve junto (Enjambre).
@export_range(1.0, 20.0, 0.5) var tam_grupo: float = 5.0:
	set(v): tam_grupo = v; emit_changed()
## Hacia dónde va (Desplazar).
@export var direccion: Vector3 = Vector3(0, -1, 0):
	set(v): direccion = v; emit_changed()
## Ondas que recorren la zona.
@export_range(0.0, 1.0) var onda: float = 0.0:
	set(v): onda = v; emit_changed()
@export_range(0.0, 10.0, 0.1) var onda_vel: float = 1.0:
	set(v): onda_vel = v; emit_changed()
@export_range(0.1, 20.0, 0.1) var onda_largo: float = 2.0:
	set(v): onda_largo = v; emit_changed()
## La cantidad sube y baja.
@export_range(0.0, 1.0) var respirar: float = 0.0:
	set(v): respirar = v; emit_changed()
@export_range(0.0, 10.0, 0.1) var respirar_vel: float = 0.5:
	set(v): respirar_vel = v; emit_changed()
@export_group("Cubos sueltos")
## Cuántos vuelan alrededor (0 = ninguno).
@export_range(0, 1000) var cubos: int = 80:
	set(v): cubos = v; emit_changed()
@export_enum("Cubo", "Cuadrado (mira a la cámara)", "Esfera", "Prisma", "Textura (tu sprite)") var forma_cubos: int = 0:
	set(v): forma_cubos = v; emit_changed()
## Sprite para la forma «Textura».
@export var textura_cubos: Texture2D = null:
	set(v): textura_cubos = v; emit_changed()
@export_enum("Enjambre", "Orbitar", "Caer", "Subir", "Tormenta", "Quietos con tirones") var modo_cubos: int = 0:
	set(v): modo_cubos = v; emit_changed()
@export_range(0.0, 10.0, 0.05) var vel_cubos: float = 0.9:
	set(v): vel_cubos = v; emit_changed()
## Tamaño mínimo y máximo (relativo a la celda).
@export var tam_cubos: Vector2 = Vector2(0.25, 0.8):
	set(v): tam_cubos = v; emit_changed()
@export var girar_cubos: bool = false:
	set(v): girar_cubos = v; emit_changed()

## Copia el estilo a un material con corrupcion.gdshader.
func aplicar_superficie(m: ShaderMaterial) -> void:
	if m == null:
		return
	var d := {"num_colores": num_colores, "color_1": color_1, "color_2": color_2, "color_3": color_3, "color_4": color_4,
		"modo_color": modo_color, "color_vacio": color_vacio, "vacio": agujeros, "brillo": brillo,
		"variacion_brillo": variacion_brillo, "pulso": pulso, "pulso_vel": pulso_vel, "altura_degradado": altura_degradado,
		"forma": forma, "tam_celda": tam_celda, "proporcion": proporcion, "relleno": relleno, "borde_celda": borde,
		"oscuridad_borde": oscuridad_borde, "celdas_grandes": celdas_grandes, "textura_forma": textura_forma,
		"cuadros_x": cuadros_x, "cuadros_y": cuadros_y, "textura_con_color": textura_con_color,
		"movimiento": movimiento, "velocidad": velocidad, "parpadeo": parpadeo, "deriva": deriva, "tam_grupo": tam_grupo,
		"direccion": direccion, "onda": onda, "onda_vel": onda_vel, "onda_largo": onda_largo,
		"respirar": respirar, "respirar_vel": respirar_vel}
	for k in d:
		m.set_shader_parameter(k, d[k])

## Copia el estilo al material de partículas (enjambre.gdshader) y al de dibujo.
func aplicar_cubos(pm: ShaderMaterial, dibujo: ShaderMaterial) -> void:
	if pm:
		var d := {"modo": modo_cubos, "velocidad": vel_cubos, "tam_min": tam_celda * tam_cubos.x, "tam_max": tam_celda * tam_cubos.y,
			"saltos": velocidad * 1.5, "parpadeo": parpadeo * 0.7, "girar": girar_cubos, "num_colores": num_colores,
			"color_1": color_1, "color_2": color_2, "color_3": color_3, "color_4": color_4, "color_vacio": color_vacio, "vacio": agujeros * 0.9}
		for k in d:
			pm.set_shader_parameter(k, d[k])
	if dibujo:
		dibujo.set_shader_parameter("brillo", brillo)
		dibujo.set_shader_parameter("mirar_camara", forma_cubos == 1 or forma_cubos == 4)
		dibujo.set_shader_parameter("usar_textura", forma_cubos == 4 and textura_cubos != null)
		dibujo.set_shader_parameter("textura", textura_cubos)

## Malla de cada cubo suelto según forma_cubos.
func malla_cubo() -> Mesh:
	match forma_cubos:
		1, 4:
			var q := QuadMesh.new()
			q.size = Vector2.ONE
			return q
		2:
			var s := SphereMesh.new()
			s.radius = 0.5
			s.height = 1.0
			s.radial_segments = 6
			s.rings = 3
			return s
		3:
			var p := PrismMesh.new()
			p.size = Vector3.ONE
			return p
	var b := BoxMesh.new()
	b.size = Vector3.ONE
	return b
