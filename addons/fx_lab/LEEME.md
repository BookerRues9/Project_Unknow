# FX Lab: laboratorio de efectos para Godot 4

Herramientas para **prototipar rápido** el "feel" de tu juego:

- **Shaders** en el lenguaje nativo de Godot (`.gdshader`):
  - 19 efectos de **pantalla completa** (CRT, VHS, dither PSX, glitch, visión nocturna, onda de choque…).
  - 10 de **sprites/UI** (destello de daño, contorno, disolver, holograma…).
  - Vista previa en vivo y controles automáticos para los parámetros.
- **Sonido**: eco, reverberación, filtros, tono, distorsión… con 15 presets (cueva, catedral, bajo el agua, radio, monstruo…).
- **Zonas** que activan sonido y/o efecto de pantalla al entrar el jugador.
- **Panel en el juego (F10)** para ajustar todo mientras juegas tus niveles.

Funciona con el renderizador **Compatibility** (y también con Forward+ y Mobile). Probado en Godot 4.7.1.

---

## Instalación

1. La carpeta `addons/fx_lab` ya está en tu proyecto.
2. **Proyecto → Configuración del proyecto → Plugins → FX Lab → Activar.**
   Al activarlo se agrega el autoload `FXLab` y los ajustes `fx_lab/*`.
3. Arriba aparece la pestaña **FX** (junto a 2D, 3D, Script, Menús).

**Para probar ya:** abre `addons/fx_lab/ejemplo/sala_pruebas.tscn` y pulsa **F6**.

---

## 1. Pestaña FX → Shaders

| Zona | Qué hace |
|---|---|
| **Biblioteca** (izquierda) | Efectos de pantalla, de sprite/UI y **Mis shaders** (`res://assets/shaders/fx`). |
| **Vista previa** (arriba) | Sala 3D de prueba, o **tu escena** (elige "Elegir escena del proyecto…" o arrastra un `.tscn`). Los efectos de sprite se ven sobre un muñequito; arrastra tu imagen para probar con la tuya. |
| **Código** (abajo) | Lenguaje de shaders de Godot con colores. **Se recompila mientras escribes**. Si hay un error, la línea se marca en rojo y abajo ves el mensaje; la vista previa sigue mostrando la última versión que funcionaba. |
| **Parámetros** (derecha) | Cada `uniform` del shader aparece como barra, color o casilla. Muévelos y mira el resultado al instante. |

- **Guardar (Ctrl+S)**: los shaders de la biblioteca no se modifican; al guardar se crea **tu copia** en `res://assets/shaders/fx/` con los mismos valores.
- **Nuevo de pantalla / Nuevo de sprite**: crea un shader desde una plantilla comentada en español.
- **Abrir en Godot**: abre tu archivo en el editor de shaders oficial (con autocompletado). Lo que guardes ahí también se ve en la vista previa.

### Usarlos en el juego

- **Pantalla → "Agregar a la escena abierta"**: crea (o usa) un nodo **ScreenFX** en tu escena con el efecto y los valores que ajustaste. Puedes apilar varios (por ejemplo PSX + VHS + viñeta); se aplican en orden.
- **Pantalla → "Crear zona con este efecto"**: el efecto aparece solo cuando el jugador entra a la zona.
- **Sprite → "Aplicar al nodo seleccionado"**: Sprite2D, AnimatedSprite2D, TextureRect, Button…
- **Guardar material (.tres)**: el shader con tus valores, para arrastrarlo a donde quieras.

**Tu interfaz no se distorsiona**: los CanvasLayer con número de capa mayor que el del ScreenFX (por defecto 0) quedan por encima del efecto.

### Desde código (para efectos de jugabilidad)

```gdscript
var fx := ScreenFX.main                          # el primero de la escena
var glitch := fx.add("res://addons/fx_lab/shaders/pantalla/glitch.gdshader")
fx.pulse(glitch, "intensidad", 1.0, 0.0, 0.4)     # golpe de glitch que se apaga en 0.4 s
fx.find_effect("dano").set_shader_parameter("cantidad", 1.0 - vida / vida_max)
fx.set_enabled(glitch, false)
fx.remove(glitch)

# Sprites
$Enemigo.material.set_shader_parameter("cantidad", 1.0)   # destello blanco
create_tween().tween_property($Enemigo.material, "shader_parameter/cantidad", 0.0, 0.2)
```

---

## 2. Pestaña FX → Sonido

1. Elige un **preset** (izquierda) o empieza vacío.
2. Elige un **sonido de prueba** (voz, pasos, golpe, gota, música) o **uno de tu proyecto**; también puedes arrastrar un `.wav/.ogg/.mp3`. Dale a **Reproducir**.
3. Ajusta cada efecto de la cadena con sus barras: tamaño de sala, tiempo del eco, repeticiones, frecuencia de corte… Los nombres están en español.
4. Marca **"Sin efectos (comparar)"** para escuchar el original (A/B).

Botones:

- **Guardar**: tu preset en `res://assets/audio/fx/`.
- **Grabar .wav con efectos**: guarda el sonido ya procesado (con la cola del eco) en `res://assets/audio/fx/grabaciones/`, para usarlo como un sonido normal.
- **Crear zona en la escena (3D/2D)**: zona con ese preset.
- **Crear bus fijo en el proyecto**: agrega un bus con esos efectos a tu configuración de audio, por ejemplo un bus "Radio" para las voces por radio.

> La vista previa usa un bus temporal `_FXLab` que se borra solo al terminar. Tu configuración de audio queda como estaba: si no tenías `default_bus_layout.tres`, no se crea.

### Cómo funcionan las zonas y el bus "Mundo"

- El autoload `FXLab` manda automáticamente todos los **AudioStreamPlayer3D/2D** (sonidos del mundo) al bus **"Mundo"**. Lo crea si no existe.
- Los **AudioStreamPlayer** normales (música, interfaz) no se tocan, así el eco de una cueva no afecta al menú ni a la música.
- Si no quieres esto, desactiva `fx_lab/audio/auto_rutear_posicionales` en la Configuración del proyecto.

**ZonaFX3D / ZonaFX2D** (Agregar nodo → ZonaFX3D):

- **Preset sonido**: el que suena dentro (cueva, bajo el agua…).
- **Efecto pantalla**: un ShaderMaterial (por ejemplo `calor` azul para el agua).
- **Bus**: vacío = "Mundo". Pon "Master" si quieres que afecte a todo, música incluida.
- **Prioridad**: si estás dentro de dos zonas, gana la de mayor prioridad. Al salir de la de adentro vuelve la de afuera.
- **Transición**: segundos del cambio.
- **Detección del jugador**: el cuerpo que lleva la cámara activa o el grupo `player`/`jugador`. Puedes poner tu propio grupo.
- Señales: `jugador_entro` y `jugador_salio`, por si quieres que pase algo más.

```gdscript
AudioFX.apply("Mundo", load("res://addons/fx_lab/audio/presets/aturdido.tres"), 0.1)  # tras una explosión
await get_tree().create_timer(3.0).timeout
AudioFX.clear("Mundo", 1.5)                     # recupera el oído poco a poco
AudioFX.apply("Musica", preset_radio)           # cualquier bus
```

---

## 3. Panel en el juego (F10)

Mientras juegas (solo en versiones de prueba, nunca en la exportada final):

- **Pantalla**: agrega efectos de la biblioteca, actívalos o desactívalos, reordénalos y ajusta sus valores en vivo. **Guardar pila** crea `res://assets/fx/pila_pantalla.tres`; ponla en el campo *Stack* de un ScreenFX.
- **Sonido**: elige un bus, aplica presets, agrega efectos y mueve sus valores en vivo. Prueba con los sonidos de prueba y guarda el resultado como preset.
- **Tiempo**: velocidad del juego (x0.25, x0.5, x2…) y pausa, para probar cámara lenta, dificultad o sensación de peso.

Al abrir el panel se libera el ratón; al cerrarlo vuelve como estaba. La tecla se cambia en `fx_lab/panel/tecla`.

---

## 4. Corrupción en cuadritos (zonas que se rompen o se borran)

Hay dos nodos y los dos usan el mismo **Estilo** (colores, formas y animación):

| Nodo | Para qué |
|---|---|
| **ZonaCorrupta3D** | Un bloque que **bloquea el paso**. Ajusta su `tamano`. Con `romper()` se deshace y deja pasar; con `aparecer()` vuelve. |
| **CorrupcionMalla3D** | Va como **hijo** de una pared, suelo o modelo y le pone la corrupción encima. Con «Desde este punto» sale de donde lo coloques. Funciones: `extender(radio, seg)`, `cambiar_cantidad(valor, seg)`, `borrar(seg)` (el objeto desaparece), `aparecer(seg)` y `limpiar(seg)`. |

Desde **Eventos** usa la acción «Romper / aparecer corrupción»: sirve con los dos nodos.

### El Estilo (despliégalo en el Inspector)

- **Colores**
  - De 1 a 4 colores, más el color de los agujeros.
  - Modo de reparto: al azar, degradado por altura, ciclo en el tiempo, o al azar y cambiando.
  - Brillo, variación de brillo y pulso (el brillo late).
- **Forma**
  - Cuadrado, círculo, rombo, cruz, barras horizontales o verticales, marco, o **tu propio sprite**.
  - Para usar tu sprite: elige la forma «Textura» y pon la imagen en `textura_forma`. Puede ser una hoja con varios cuadros (columnas × filas) y cada celda elige uno al azar. Con `textura_con_color` usa los colores del sprite.
  - También: tamaño de celda, proporción (rectángulos), relleno (separación), borde y celdas grandes.
- **Animación**
  - Movimiento: enjambre, desplazar (en una dirección), lluvia, rasgado (glitch de filas) o quieto.
  - Velocidad y parpadeo.
  - Ondas que recorren la zona y «respirar» (la cantidad sube y baja).
- **Cubos sueltos**
  - Cuántos hay.
  - Forma: cubo, cuadrado que mira a la cámara, esfera, prisma o tu sprite.
  - Movimiento: enjambre, orbitar, caer, subir, tormenta o quietos con tirones.
  - Velocidad, tamaño y si giran.

**Estilos listos** en `mundo/estilos/`: glitch, matrix, vacío, fuego, estática, hielo, sangre, arcoíris y cruces. Arrastra uno al campo `estilo` del nodo.

**Hacer el tuyo:** edítalo y luego, en la flechita del campo `estilo`, elige **Guardar como…** un .tres. Así lo reutilizas en todas las zonas, y si lo cambias se actualizan todas.

**Usarlo sin nodos:** `mundo/corrupcion.gdshader` también sirve directo como Material Overlay. Ahí los parámetros aparecen agrupados en el material.

## 5. Cámara libre de depuración (F7)

La cámara del editor de Godot (pestaña Juego → mover cámara) solo mueve el viewport principal. Como tu juego se dibuja dentro de un **SubViewport**, ahí no se mueve. Para eso está esta cámara propia, que vuela **dentro** del SubViewport.

Funciona solo en pruebas (no sale en el juego exportado) y no hay que configurar nada: la crea el autoload FXLab.

| Tecla | Qué hace |
|---|---|
| **F7** (o Esc) | Activar o desactivar. Al activarla el juego se pausa. |
| Clic derecho (mantener) | Mirar con el ratón |
| WASD o flechas · Q / E · Shift · rueda | Moverse · bajar / subir · ir rápido · cambiar la velocidad |
| Clic izquierdo | Seleccionar un objeto con colisión. Muestra su nombre, ruta, posición, script y escena, y lo marca con una caja amarilla. |
| P | Pausar o continuar el juego (para ver moverse a los enemigos) |
| T | Traer al jugador a donde miras |
| C | Copiar la posición al portapapeles (para pegarla en el Inspector) |
| R | Volver a donde estaba la cámara del juego |

Si juegas dentro de la pestaña **Juego** del editor, pon el modo **Entrada** (el del mando) para que el juego reciba el teclado y el ratón. En el modo «Seleccionar», los recibe el editor.

Para cambiar la tecla, crea en la Configuración del proyecto el ajuste `fx_lab/camara_libre/tecla` con el código de la tecla. Para quitar la cámara, pon `fx_lab/camara_libre/activa_en_pruebas = false`.

## Ideas para prototipar algo único

Combinaciones para probar en la sala de pruebas o en tus niveles y ver qué "se siente" distinto:

1. **Ecolocalización**: pantalla casi negra (Corrección de color con brillo −0.8). Cada sonido que hace el jugador dispara `onda_choque` desde el centro y sube el brillo un instante. Solo "ves" cuando haces ruido, y hacer ruido atrae enemigos.
2. **La cinta es el mundo**: VHS como mecánica. Al recibir daño la imagen se "rebobina" (glitch + tracking) y el sonido pasa por el preset Radio. La vida es la calidad de la cinta.
3. **Cordura**: la vida no es una barra; es `mareo` + `pesadilla` + `paleta` cada vez más fuertes. Con poca cordura la paleta pasa a 4 colores y las voces suenan con el preset Monstruo.
4. **Dos mundos**: una tecla alterna entre el mundo normal y otro (Bordes en blanco y negro + Catedral). Algunas cosas solo existen o solo se oyen en uno.
5. **Radio que revela**: una radio en la mano; al acercarte a algo oculto el ruido VHS y el preset Teléfono suben.
6. **PSX que se degrada**: `psx_dither` con `resolucion_y` y `bits_por_canal` atados a algo del juego (tiempo, peligro, profundidad): cuanto más hondo, menos colores y menos resolución.
7. **Bajo el agua real**: zonas con `bajo_el_agua` + `calor` azul, la velocidad del jugador ×0.6 y Engine.time_scale 0.9. Prueba si el agua se siente "pesada".
8. **Golpe con peso**: al pegar, `Engine.time_scale = 0.05` durante 0.06 s (hit-stop) + `glitch` 0.2 s + destello en el enemigo. Ajusta en el panel F10 hasta que se sienta bien.

Prueba una idea por día. Lo que te haga decir "esto es mío" es la vía a seguir.

---

## Archivos

| Ruta | Qué es |
|---|---|
| `addons/fx_lab/shaders/pantalla/*.gdshader` | Biblioteca de pantalla (léelos: están comentados) |
| `addons/fx_lab/shaders/sprite/*.gdshader` | Biblioteca de sprites/UI |
| `addons/fx_lab/audio/presets/*.tres` | Presets de sonido |
| `addons/fx_lab/audio/sonidos_prueba/*.wav` | Sonidos para probar |
| `addons/fx_lab/ejemplo/sala_pruebas.tscn` | Sala jugable de prueba |
| `res://assets/shaders/fx/` | Tus shaders (se crea al guardar) |
| `res://assets/audio/fx/` | Tus presets y grabaciones |
