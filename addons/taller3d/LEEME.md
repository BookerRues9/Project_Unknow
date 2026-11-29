# Taller 3D: modelos low-poly PS1/PS2 y animación fácil

Una pestaña **Modelos** dentro de Godot para hacer personajes, criaturas, objetos y escenario **armando piezas**, sin saber modelar, y animarlos como en PS1: cada pieza (cabeza, brazo, antebrazo…) gira sobre su articulación.

- 27 **plantillas**: humanoide PS1, PS2 y cabezón; perro, araña, serpiente, pájaro/murciélago, fantasma; caja, barril, cofre, puerta, espada, antorcha, mesa, silla, botella; pared, columna, escalera, roca, árbol, arbusto, valla, lápida, farola.
- **Contador de triángulos** con presupuestos PS1/PS2.
- **Material PSX**: los vértices tiemblan como en PlayStation, con texturas pixeladas y "afines".
- **Animaciones automáticas** que puedes editar: quieto, caminar, correr, saltar, atacar, recibir golpe, morir, saludar, agacharse, reptar, aletear, planear, flotar, girar, abrir/cerrar, temblar…
- **Exporta** a escena `.tscn` con AnimationPlayer (lista para tu juego) o a `.glb` (Blender).

Probado en Godot 4.7.1 con el renderizador Compatibility.

---

## Activar

**Proyecto → Configuración del proyecto → Plugins → Taller 3D → Activar.** Aparece la pestaña **Modelos** arriba.

---

## Modelar (5 minutos)

1. Elige una **plantilla** en la barra de arriba y pulsa **Nuevo**. (O "Modelo vacío" y agrega piezas.)
2. **Clic en una pieza** para elegirla. A la derecha aparecen sus propiedades.
3. Herramientas (o teclas):
   - **Q Elegir**: solo seleccionar.
   - **W Mover**: arrastra la pieza.
   - **E Rotar**: arrastra para girarla.
   - **R Escalar**: arrastra para cambiar su tamaño.
   - **P Pintar**: clic en caras para pintarlas del color elegido. Clic derecho toma el color de una cara.
   - **Eje X / Y / Z**: limita la herramienta a un eje (teclas X, Y, Z). **Imán**: pasos de 5 cm y 15°.
4. Cámara:
   - Arrastrar en un espacio vacío o con clic derecho: girar.
   - Rueda: zoom.
   - Mayús + botón medio: desplazar.
   - F: encuadrar.
   - Botones Frente / Lado / Arriba / 3/4.
5. **Agregar pieza** (izquierda): la nueva pieza cuelga de la seleccionada.

### Propiedades de una pieza

| Propiedad | Para qué |
|---|---|
| **Forma** | Caja, cilindro, cono, esfera, cuña, pirámide, roca, plano. |
| **Lados / Anillos** | Menos lados = más PS1. Un brazo de 6 lados es muy PS1; de 10–12 ya es PS2. |
| **Tamaño** | En metros. El humanoide mide 1,8 m. |
| **Articulación** | Dónde gira la pieza (punto naranja), relativo a su padre: hombro, rodilla, bisagra… |
| **Centro de pieza** | Dónde queda la malla respecto a su articulación. Botones rápidos: **Colgar** (brazos, piernas), **Centro**, **Apoyar** (cabeza, torso, objetos). |
| **Afinar arriba/abajo** | Hace la pieza más fina o ancha en un extremo (piernas, cuellos, botellas). |
| **Inclinar / Torcer** | Inclina la parte de arriba o la retuerce. |
| **Irregular + Semilla** | Deforma al azar (rocas, árboles, monstruos). |
| **Color / Textura** | Color base o una imagen. Arrastra un `.png` (se ve pixelado). |
| **Doble cara / Brilla** | Para planos (alas finas, hojas) y para luces o llamas. |
| **Padre** | De qué pieza cuelga: se mueve con ella. |
| **Rol** | Nombre que usan las animaciones automáticas (`brazo_sup_der`, `cabeza`…). |

Acciones:
- **Duplicar** (Ctrl+D).
- **Espejo izq↔der**: copia un brazo al otro lado ya reflejado, con su nombre, su rol y sus animaciones.
- **Borrar** (Supr). Borra también las piezas hijas.
- **Deshacer y rehacer**: Ctrl+Z / Ctrl+Y.

### Presupuesto de polígonos (aproximado)

| | Personaje | Objeto | Escenario (pieza) |
|---|---|---|---|
| **PS1** | 300 – 800 | 50 – 300 | hasta ~500 |
| **PS2** | 2.000 – 6.000 (principales hasta ~10.000) | 200 – 2.000 | hasta ~4.000 |

Elige el objetivo abajo, junto al contador: la barra se pone amarilla al 80 % y roja si te pasas. **Ver polígonos** muestra las aristas.

---

## Animar

1. Pulsa **Animar** (arriba).
2. **+ Automática**: elige caminar, correr, atacar… según el tipo de modelo. Se crea y se reproduce.
3. Para cambiarla:
   - Mueve la barra de tiempo al momento que quieras.
   - Elige una pieza y **rótala arrastrando** (E). Si hay una clave en ese momento se modifica; si no, se crea.
   - **Mover (W)** sirve para la raíz (cadera o cuerpo): saltos, caídas, agacharse.
   - A la derecha puedes escribir los grados exactos de la pose.
4. **Clave (K)**: guarda la pose de todo el modelo en ese momento.
5. **Repetir**: activado para bucles (caminar); desactivado para lo que pasa una vez (atacar, morir).
6. **Duración**: estira o encoge toda la animación.
7. Atajos: **Espacio** reproduce o pausa; los botones **‹ ›** saltan entre claves.

**Animar desde cero** ("+ Vacía"): pon una pose al inicio, otra a la mitad y otra al final. Entre claves se rellena sola. Con 3 a 6 claves ya se ve bien al estilo PS1.

> Las animaciones automáticas funcionan por **rol**. Si armas tu propio personaje desde cero, ponle a cada pieza el rol de la plantilla parecida (por ejemplo `pierna_sup_izq`) y podrás usar caminar, correr y las demás.

---

## Usarlo en tu juego

- **Guardar** (Ctrl+S): guarda el modelo editable en `res://assets/modelos/<nombre>/<nombre>.tres`. Doble clic en ese archivo lo vuelve a abrir en el Taller.
- **Exportar escena**: crea o actualiza `res://assets/modelos/<nombre>/<nombre>.tscn`. Cada vez que exportas, la escena se actualiza y los niveles que la usan también.
- **Poner en la escena abierta**: exporta y agrega el modelo a tu nivel.
- **.glb**: para abrirlo en Blender u otro programa.

```gdscript
@onready var anim: AnimationPlayer = $MiHeroe/Animaciones

func _physics_process(_d):
	if velocity.length() > 4.0:
		anim.play("correr")
	elif velocity.length() > 0.1:
		anim.play("caminar")
	else:
		anim.play("quieto")

func atacar():
	anim.play("atacar")
```

Mira hacia **-Z**, igual que tu `player.gd` (W = adelante). En la vista lo marca la flecha verde del suelo.

Si quieres agregarle cosas a la escena exportada (colisiones, scripts), haz **Escena → Nueva escena heredada** a partir de ella, para que exportar de nuevo no borre lo tuyo.

---

## Límites

- Las piezas son **rígidas** (como muchos juegos de PS1): no hay deformación de piel. Para piel deformable, exporta a `.glb`, hazla en Blender y usa este modelo como base.
- Cambiar **Lados** o la **Forma** de una pieza puede mover la pintura de sus caras (la numeración de caras cambia).
- La interpolación entre claves es lineal, como el AnimationPlayer exportado: lo que ves en el Taller es lo que verás en el juego.
