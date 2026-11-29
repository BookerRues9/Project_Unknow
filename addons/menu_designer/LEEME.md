# Editor de Menús + GPAK para Godot 4

Dos addons independientes (puedes usar uno sin el otro):

- **Editor de Menús** (`addons/menu_designer`): una pestaña "Menús" en Godot para diseñar menús arrastrando elementos, sin tocar nodos. Se adaptan a cualquier pantalla, leen los textos de JSON y muestran u ocultan opciones según la plataforma.
- **GPAK** (`addons/gpak`): empaqueta assets, escenas, datos y scripts en archivos `.gpak` comprimidos y cifrados, al estilo de los VPK de Valve, con soporte para mods y parches.

Requiere **Godot 4.3 o superior**. Probado en 4.3 y 4.7.1 estables.

---

## Instalación

1. Copia la carpeta `addons/` a tu proyecto.
2. Ve a **Proyecto → Configuración del proyecto → Plugins** y activa los dos.
3. Arriba, junto a 2D / 3D / Script, aparece la pestaña **Menús**.

Para probar la demo, abre esta carpeta como proyecto y dale a ▶. Escena: `ejemplo/menu_ejemplo.tscn`.

---

## Parte 1: Editor de Menús

### Lo básico

- **Agregar**: botones a la izquierda (Botón, Texto, Imagen, Panel, Barra, Interruptor, Desplegable, Campo de texto). También puedes **arrastrar una imagen** desde el panel Sistema de archivos al lienzo.
- **Mover**: arrastra con el ratón. Flechas = 1 px, Shift + flechas = 10 px. El imán ajusta a pasos de 10 (mantén Alt para mover libre).
- **Redimensionar**: arrastra el cuadrito de la esquina inferior derecha.
- **Clic derecho**: duplicar, eliminar, traer al frente, centrar.
- **Atajos**: Ctrl+S guardar, Ctrl+Z / Ctrl+Y deshacer y rehacer, Ctrl+D duplicar, Supr eliminar.
- Los menús se guardan como `.json` en `res://menus/`. Doble clic en uno (en la lista de la izquierda o en el Sistema de archivos) para abrirlo.

### Cómo se adapta a cualquier pantalla

Cada elemento tiene un **ancla**: el punto de la pantalla al que está "pegado" (el rombo naranja en el lienzo). Usa la cuadrícula 3×3 del panel derecho:

- Un botón "Volver" en la esquina inferior izquierda → ancla ↙. En pantallas anchas o estrechas sigue en esa esquina.
- El título arriba al centro → ancla ↑.
- Al cambiar el ancla el elemento **no se mueve**: se recalcula solo.

El tamaño puede ser **escalado** (crece y encoge con la pantalla, lo normal) o **% de pantalla** (se estira: útil para fondos y barras a lo ancho).

Usa **Pantalla:** en la barra para ver tu menú en PC, ultrapanorámico, Steam Deck, móvil horizontal o vertical, tablet… En móvil se marca en rojo la zona del notch, que el menú evita automáticamente.

### Textos desde JSON

Los textos viven en `res://lang/es.json`, `res://lang/en.json`, etc.:

```json
{ "menu": { "play": "Jugar", "quit": "Salir" } }
```

En el campo **Texto (clave)** escribe `menu.play`. Debajo ves cómo se lee. El botón ▾ lista todas las claves y el botón ✎ abre una ventana para **crear o editar el texto en todos los idiomas** de una vez (lo guarda en los JSON). Si escribes algo que no es una clave, se muestra tal cual.

Cambia **Idioma:** en la barra para ver el menú traducido.

### Opciones por plataforma

En el panel derecho, sección **Plataformas**:

- *Mostrar en todas* (por defecto).
- *Mostrar SOLO en…* → p. ej. "Calificar en la tienda" solo en Móvil.
- *Mostrar en todas EXCEPTO…* → p. ej. "Salir" en todas menos iOS.

Etiquetas: Móvil (Android, iOS), PC (Windows, Linux, macOS), Consola (Switch, PlayStation, Xbox), Web y Pantalla táctil.

Usa **Ver como:** para previsualizar cada plataforma. En la lista de elementos, los que no se ven en esa plataforma aparecen atenuados.

> **Consolas:** Godot no trae etiquetas de consola. En el preset de exportación de tu consola, en **Funciones → Funciones personalizadas**, escribe `console` y la de la consola (`switch`, `playstation` o `xbox`).

### Variaciones (mismo menú, distinto en cada plataforma)

Para que los botones sean más grandes en móvil sin hacer otro menú, elige **Editar para: Móvil (todos)** en la barra. Desde ese momento lo que cambies (tamaño, posición, letra, color…) solo aplica a móvil. Los elementos con variaciones llevan un ◆ en la lista. Vuelve a **Todas (base)** para editar lo común.

También tienes **Escala extra por plataforma** en los ajustes del menú (clic en un espacio vacío del lienzo): con 1.3 en Móvil todo el menú se ve un 30 % más grande en teléfonos.

### Probar

El botón **▶ Probar** abre el menú en una ventana de juego con la plataforma e idioma elegidos y muestra las acciones que se disparan.

### Usarlo en tu código

```gdscript
var menu := UIMenu.open("res://menus/principal.json", self)
menu.action.connect(func(accion, id, valor):
    match accion:
        "jugar": get_tree().change_scene_to_file("res://scenes/nivel_1.tscn")
        "salir": get_tree().quit()
        "volumen": AudioServer.set_bus_volume_db(0, linear_to_db(valor))
        "back": cerrar_menu())
```

- La **acción** de cada elemento se escribe en el panel derecho.
- `valor` es `null` en botones, `bool` en interruptores, `float` en barras, `int` en desplegables y `String` en campos de texto.
- Esc o el botón B del mando emiten la acción `"back"`.
- Con mando o teclado, el elemento marcado como **Foco inicial** se enfoca solo. En pantallas táctiles no se dibuja el recuadro de foco.

Más funciones:

```gdscript
menu.get_element("jugar")                        # el nodo (Button, Label…)
menu.set_element_text("puntos", "Puntos: 120")   # texto dinámico
menu.set_element_visible("continuar", hay_partida_guardada)
menu.focus_default()                             # re-enfocar al volver a mostrarlo

UIStrings.set_language("en")                     # todos los menús se traducen solos
UIStrings.t("hud.coins", {"n": 5})               # "Monedas: {n}" → "Monedas: 5"
UIPlatform.is_mobile() / is_console() / uses_touch()
```

Mira `ejemplo/menu_ejemplo.gd`: menú principal y de opciones conectados, con idioma, volumen y pantalla completa.

---

## Parte 2: GPAK (paquetes tipo VPK)

### Qué hace

- Junta muchos archivos en uno `.gpak`, comprimidos con zstd y cifrados con AES-256.
- Después de montarlo, **`load()` y `preload()` funcionan igual que siempre**: si el archivo está en un paquete se lee de ahí. Tu código no cambia.
- Soporta: imágenes (png, jpg, webp, svg…), audio (ogg, mp3; wav desde Godot 4.4), fuentes, escenas `.tscn`, recursos `.tres`, modelos `.glb`, JSON, scripts y cualquier archivo de datos.
- **Mods y parches**: un paquete con más prioridad reemplaza los archivos de los otros.

### Paso a paso

1. **Proyecto → Herramientas → GPAK: Abrir configuración**. Se crea `gpak_build.cfg` con una clave aleatoria:

   ```ini
   [gpak]
   key="(clave aleatoria)"
   output_dir="res://packs"

   [pack.base]
   include=["res://assets", "res://scenes"]
   exclude=["*.import", "res://assets/wip/*"]
   compress=true
   encrypt=true
   include_scripts=false
   ```

   Cada sección `[pack.NOMBRE]` genera `packs/NOMBRE.gpak`. Puedes tener varios: `[pack.audio]`, `[pack.nivel1]`…

2. **Proyecto → Herramientas → GPAK: Construir y configurar exportación**. Esto:
   - crea los `.gpak` en `res://packs/`,
   - añade `*.gpak` a los archivos incluidos de tus presets de exportación,
   - excluye los archivos originales para que no vayan duplicados.

   La primera vez necesitas haber creado al menos un preset en Proyecto → Exportar.

3. Exporta normalmente. Al arrancar, el autoload **GpakBoot** monta los paquetes antes de cargar la escena principal (la escena principal puede estar dentro del paquete).

Repite el paso 2 cada vez que cambies assets y vayas a exportar. En el editor se usan los archivos normales, así que mientras desarrollas no tienes que hacer nada.

### Dónde busca paquetes

En **Configuración del proyecto → gpak/boot**:

| Ajuste | Por defecto | Para qué |
|---|---|---|
| `packs` | `res://packs/*.gpak`, `{exe}/packs/*.gpak` | Paquetes del juego. `res://` funciona en todas las plataformas (va dentro del .pck); `{exe}` es la carpeta del ejecutable (solo PC) |
| `mod_dirs` | `{exe}/mods`, `user://mods` | Mods: se montan con prioridad 100 y reemplazan archivos |
| `enable_mods` | `true` | Apágalo para no cargar mods |
| `run_in_editor` | `false` | Para probar los paquetes desde el editor |

### Mods

Un modder crea una carpeta que imite tu estructura (por ejemplo `mimod/assets/player.png`) y la empaqueta:

```
godot --headless --path TU_PROYECTO --script res://addons/gpak/gpak_cli.gd -- pack mimod/ mimod.gpak
```

Al dejar `mimod.gpak` en la carpeta `mods/`, su `player.png` reemplaza al original. Los mods normalmente van sin cifrar (sin `--key`).

### Desde código

```gdscript
Gpak.mount("res://packs/dlc1.gpak")             # montar en cualquier momento
Gpak.mount("user://mods/x.gpak", "", 100)       # sin clave, prioridad alta
Gpak.mount_dir("user://mods")                   # todos los de una carpeta
var datos = Gpak.read_json("res://data/items.json")
var bytes := Gpak.read_bytes("res://data/mapa.bin")
Gpak.list_dir("res://niveles", "tscn")          # lista paquetes + disco
Gpak.has_file("res://assets/player.png")
```

### Línea de comandos (para scripts de build)

```
godot --headless --path . --script res://addons/gpak/gpak_cli.gd -- build [--apply-export]
godot --headless --path . --script res://addons/gpak/gpak_cli.gd -- list packs/base.gpak
godot --headless --path . --script res://addons/gpak/gpak_cli.gd -- extract packs/base.gpak salida/
godot --headless --path . --script res://addons/gpak/gpak_cli.gd -- pack carpeta/ salida.gpak [--key CLAVE]
```

### Scripts dentro de paquetes: lo que hay que saber

Godot compila los scripts leyendo **directamente del disco** cuando un script usa a otro (`extends "res://…"`, `preload` de otro `.gd`, o un `class_name`). Eso no pasa por el cargador, así que:

- ✅ Funciona: scripts de escenas que solo extienden clases de Godot (`extends CharacterBody2D`) o clases que siguen fuera del paquete.
- ❌ No funciona: un script empacado que usa otro script también empacado, o un script empacado con `class_name` que otros usan.

Con `include_scripts=true`, el constructor **te avisa** de cada caso problemático. Recomendación: deja fuera los scripts "base" (con `class_name`, autoloads, utilidades) y empaca los de escenas concretas. Para **mods que traen código**, usa un `.pck` nativo de Godot: `Gpak.mount("mods/x.pck")` o dejarlo en la carpeta `mods/` también funciona.

### Sobre la seguridad (léelo)

- El cifrado es AES-256 real, pero la clave tiene que ir dentro del juego para poder leer los paquetes (en `addons/gpak/gpak_key.gd`, generada y ofuscada). Esto frena la extracción casual (abrir el archivo con un descompresor o con herramientas de Godot), pero alguien decidido podría sacar la clave del ejecutable. Así funciona cualquier juego, incluidos los VPK.
- Para proteger más el **código**, Godot tiene su propio cifrado de scripts, pero exige compilar plantillas de exportación con tu clave (busca "Compiling with script encryption key" en la documentación de Godot). Se puede combinar con GPAK.
- No subas `gpak_build.cfg` ni `addons/gpak/gpak_key.gd` a un repositorio público.
- Las escenas `.tscn`/`.tres` se escriben un instante en `user://.gpak_tmp/` para que Godot las cargue, y se borran enseguida.

### Limitaciones

- Las texturas se empaquetan como el archivo original (png, jpg…), así que no usan la configuración de importación de Godot (compresión VRAM, filtro por textura). El filtro se controla con *Rendering → Textures → Default Texture Filter* o en cada nodo. Para mipmaps en 3D: `Gpak.texture_mipmaps = true` antes de cargar.
- Formatos solo de editor (`.blend`, `.fbx`, `.psd`…) no se pueden leer en el juego: exporta a `.glb`/`.png`. El constructor te avisa.
- `.wav` dentro de paquetes requiere Godot 4.4+. Usa `.ogg`.
- Si un mod se monta con el juego ya en marcha, lo que ya estaba cargado no cambia hasta volver a cargarlo. Lo normal es dejar que GpakBoot monte los mods al inicio.

---

## Novedades v1.1

### Botones con sprites

Selecciona un botón y, en **Sprites del botón**, elige una imagen por estado: **Normal**, **Encima/foco**, **Pulsado**, **Desactivado** y **Marco de foco**. Basta con poner Normal; los demás estados usan esa si los dejas vacíos. Con sprites puestos se ignora el color de fondo.

- **Margen 9-slice**: indica cuántos píxeles del borde no se estiran, para que las esquinas no se deformen al cambiar el tamaño del botón. En la demo es 24.
- **Contorno letra** pone un borde al texto para que se lea bien sobre el sprite.
- Ejemplo en la demo: el botón "Créditos" (`ejemplo/recursos/boton_*.png`).

### Sprites animados

Cualquier imagen, panel o sprite de botón puede estar animado de dos formas:

1. **Hoja de sprites** (todos los cuadros en una sola imagen): elige la imagen y en **Animación de sprite** pon las **Columnas**, las **Filas** y los **Cuadros/seg**. Ejemplo: la estrella de la demo (4 × 2).
2. **SpriteFrames** (`.tres`, el mismo recurso que usa AnimatedSprite2D): elígelo como imagen y escribe el nombre de la **Animación**.

En el editor ya se ven animados.

### Fondo 3D (o cualquier escena)

Agrega un elemento **Escena 3D** (o arrastra un `.tscn` / `.glb` al lienzo) y elige tu escena: puede ser 3D con cámara, luces, WorldEnvironment y scripts que la animen. Si no trae `Camera3D`, se agrega una.

- Para usarla de fondo: tamaño **100 % × 100 %** (modo "% pantalla") y **Capa (z)** negativa, por ejemplo -10. Así se agrega por defecto.
- **Fondo transparente**: el cielo no se dibuja y se ve lo que hay detrás.
- **Recibir clics**: deja que la escena reciba el ratón (por defecto lo ignora).
- También acepta escenas 2D o de UI.
- Ejemplo: `ejemplo/recursos/fondo_3d.tscn`.

### Animaciones predefinidas

Cada elemento tiene una sección **Animaciones**:

| Cuándo | Opciones |
|---|---|
| **Entrada** (al abrir el menú) | Aparecer, Subir, Bajar, Desde la derecha, Desde la izquierda, Rebote, Acercar, Girar (+ retraso y duración) |
| **Al pasar/enfocar** | Crecer, Encoger, Elevar, Brillar, Temblar, Menear |
| **Al pulsar** | Golpe, Estirar |
| **En reposo** (siempre) | Latir, Flotar, Balancear, Girar siempre, Parpadear (+ velocidad) |

En **Ajustes del menú** (clic en un espacio vacío del lienzo) están el **Escalonado** (tiempo entre la entrada de un elemento y el siguiente) y la duración de la **Salida**.

El botón **Animar** de la barra reproduce la entrada en el editor. Las animaciones al pasar y al pulsar se ven con **Probar**.

Desde código:

```gdscript
menu.show_animated()          # aparece con la animación de entrada
await menu.hide_animated()    # sale (entrada al revés) y se oculta
menu.set_interactive(false)   # desactiva el menú de atrás mientras hay otro encima
```

Si prefieres animaciones hechas a mano (AnimationPlayer), pon esa escena en un elemento **Escena 3D**, o anima el nodo `menu.get_element("id")` como cualquier Control.

### Sonidos

- **Sonidos generales** (Ajustes del menú): Pasar/enfocar, Pulsar, Interruptor, Barra, Volver (Esc/B), Abrir y Cerrar menú. Sirven `.ogg`, `.wav` y `.mp3`.
- **Por elemento**: en la sección **Sonidos** de cada botón o control puedes poner uno distinto o marcar **Sin sonido**.
- **Bus de audio**: crea un bus "UI" en el panel Audio y escríbelo aquí para controlar el volumen de la interfaz aparte de la música.
- El foco automático al abrir el menú no suena, para no repetir el sonido.

### Usarlo como nodo en una escena que ya tienes

No necesitas código para mostrarlo:

1. En tu escena de menú, **Agregar nodo hijo → UIMenu** (aparece con su icono, igual que cualquier nodo).
2. En el **Inspector**, en **Menu File**, elige tu `.json`. Se ve en la vista 2D.
3. En la pestaña **Nodo → Señales**, conecta **action** a tu script, igual que conectas el `pressed` de un botón:

```gdscript
func _on_ui_menu_action(accion: String, id: String, valor) -> void:
    match accion:
        "jugar": get_tree().change_scene_to_file("res://scenes/nivel_1.tscn")
        "salir": get_tree().quit()
```

Opciones del nodo en el Inspector: **Auto Focus**, **Back Action**, **Play Intro** y **Sounds Enabled**.

El nodo ocupa toda la pantalla (o todo el padre). Si quieres el menú solo en una parte, cambia su tamaño y anclas como cualquier Control: el diseño se adapta a ese rectángulo. Tus nodos de antes siguen funcionando: el UIMenu se dibuja encima de los que estén antes en el árbol.

### Corregido

- **Godot se cerraba al cambiar colores** en el panel de propiedades. Al cerrar el selector de color, el panel se reconstruía en el mismo instante y borraba el selector mientras todavía estaba emitiendo su señal. Ahora el panel se reconstruye un frame después, y los colores se aplican en vivo mientras mueves el selector (Ctrl+Z lo deshace de una vez). Verificado en Godot 4.7.1.
- La **Capa (z)** ahora ordena los elementos entre sí y nunca los manda detrás del menú (antes un fondo con z negativo podía desaparecer).
- El fondo del menú bloquea los clics, para que no lleguen al menú que queda detrás.

---

## Novedades v1.2

### Poner un menú en un nodo Control (lo más fácil)

1. Abre tu escena (pestaña 2D) y **selecciona el nodo Control** donde quieres el menú (o un CanvasLayer).
2. Ve a la pestaña **Menús**, abre tu menú y pulsa **Poner en escena** en la barra.
3. Se crea un nodo **UIMenu** hijo de ese Control, ya con tu `.json` y ocupando todo el Control. Ctrl+Z lo quita.
4. En la pestaña **Nodo → Señales** del UIMenu, conecta **action** a tu script.

Si no seleccionas nada, se agrega en la raíz de la escena. También puedes hacerlo a mano: *Agregar nodo hijo → UIMenu* y elegir el archivo en **Menu File** del Inspector.

El menú se adapta al **tamaño del Control** donde lo pongas. Si el Control ocupa media pantalla, el menú se diseña dentro de esa mitad.

### Cambiar de menú con transición (sin código)

Ejemplo: pulsas "Settings", todo se va a la izquierda y entra el menú de opciones por la derecha. Al volver, opciones se va a la derecha y regresan los botones.

1. Haz tus dos menús: `principal.json` y `opciones.json`.
2. En `principal.json`, selecciona el botón Settings. En **Al pulsar: ir a otro menú**:
   - **Ir a menú** → `res://menus/opciones.json`
   - **Transición** → *Este se va a la izquierda, el nuevo entra por la derecha*
3. En `opciones.json`, pon a tu botón "Volver" la **Acción** `back`.

No hace falta nada más:
- Al pulsar Volver, Esc o el botón B del mando, se hace la transición al revés.
- Puedes encadenar varios menús (opciones → audio → …) y cada "back" retrocede uno.
- El **fondo 3D** (y cualquier elemento marcado como **Fijo al cambiar de menú**) se queda quieto mientras los menús se mueven por encima.
- En los **Ajustes del menú** (clic en un espacio vacío del lienzo) están **Cambio de menú (s)**, la duración, y **Escalonado cambio**, el tiempo entre un elemento y el siguiente: con 0.04 los botones salen uno detrás de otro; con 0 se mueve todo en bloque.
- Las acciones de todos los submenús llegan a la misma señal `action` del UIMenu que pusiste en la escena.

Desde código:

```gdscript
menu.go_to("res://menus/opciones.json", "left")   # "left", "right", "up", "down", "fade", "none"
menu.go_back()                                    # transición inversa
menu.go_home()                                    # volver al primer menú
menu.current_menu()                               # el UIMenu que se ve ahora
menu.menu_changed.connect(func(actual): print(actual.menu_path))
```

### Animación de salida y ocultar elementos animados

Cada elemento tiene ahora **Salida** además de Entrada: igual que la entrada pero al revés, desvanecer, encoger, *Salir por la izquierda / derecha / arriba / abajo*, etc. La Entrada también tiene *Entrar desde fuera (izq./der./arriba/abajo)*.

```gdscript
menu.hide_element("continuar")        # sale con su animación de salida
menu.show_element("continuar")        # entra con su animación de entrada
menu.set_element_visible("x", false, true)   # lo mismo; el último true = animado

await menu.hide_animated()            # todo el menú sale (animación de salida de cada elemento)
menu.show_animated()                  # vuelve a entrar
```

---

## Novedades v1.3

### Qué hace cada botón ("Al usarlo")

Cada botón, barra, interruptor, desplegable, campo y pestaña tiene una sección **Al usarlo** con un selector **Qué hace**:

| Opción | Qué pasa |
|---|---|
| **Avisar a mi código** | Solo emite la señal `action(nombre, id, valor)`. Tú decides qué hacer en tu script. |
| **Llamar una función de un nodo** | Llama directamente a una función tuya, sin pasar por `action`. |
| **Ir a otro menú** | Cambia de menú con transición. |
| **Cambiar de escena** | Anima la salida del menú y carga la escena. |
| **Volver al menú anterior** | Igual que la acción `back`. |
| **Abrir una página web** / **Salir del juego** | Lo que dicen. |

El nombre que pones en **Acción** (por ejemplo "play") es solo un nombre: no hace nada por sí mismo. Lo que pasa depende de **Qué hace**, o de tu código si eliges "Avisar a mi código".

#### Llamar una función (lo más útil)

- **Nodo**: el nombre de un autoload (por ejemplo `GameManager`) o la ruta de un nodo desde la raíz de la escena donde está el menú (por ejemplo `Jugador` o `UI/Pausa`). Vacío = la raíz de esa escena. El botón ▾ lista tus autoloads y los nodos con script de la escena abierta.
- **Función**: el nombre de la función. El botón ▾ lista las funciones de ese script.
- Si la función tiene parámetros, recibe el valor (el número de la barra, true/false del interruptor, la página de la pestaña…) y luego el id del elemento:

```gdscript
func empezar_partida():            # botón
	...
func cambiar_volumen(valor):        # barra
	AudioServer.set_bus_volume_db(0, linear_to_db(valor))
```

Si además escribes un **Nombre de acción**, también se emite la señal `action`, así puedes combinar las dos cosas.

#### Avisar a mi código (la señal action)

```gdscript
func _on_ui_menu_action(accion: String, id: String, valor) -> void:
	match accion:
		"play":
			mostrar_selector_de_partida()   # lo que quieras, no tiene que ser cambiar de escena
```

### Pestañas

Agrega un elemento **Pestañas**. En su sección **Pestañas** pones el texto (o la clave del JSON) y el nombre de la **página** de cada una (`video`, `audio`…).

- Cada elemento del menú tiene **Página** en *Comportamiento*: solo se ve cuando su pestaña está elegida. "(siempre visible)" = en todas, por ejemplo el título o el botón Volver.
- **En el lienzo, haz clic en una pestaña** para verla y editarla. Lo que agregues mientras ves una pestaña va a esa página automáticamente.
- Al cambiar de pestaña, el contenido se desliza (o hace fundido, o nada).
- Se cambia con clic, con **LB / RB** en mando y con **Q / E** en teclado.
- La pestaña emite su acción con el nombre de la página como valor (o llama a tu función, si lo eliges en "Qué hace").
- Desde código: `menu.set_page("audio")`, `menu.select_tab("pestanas", 1)`, `menu.get_page("pestanas")` y la señal `tab_changed(id, pagina)`.

### Sprites en todo

Cada tipo de elemento tiene ahora su sección **Sprites**:

| Elemento | Sprites |
|---|---|
| Botón | normal, encima/foco, pulsado, desactivado, marco de foco |
| Interruptor | fondo normal / encima / pulsado, **icono activado**, **icono desactivado** |
| Desplegable | normal, encima, abierto, **flecha**, **fondo de la lista**, **opción resaltada** |
| Barra | **barra (fondo)**, **barra (relleno)**, **agarrador**, agarrador encima, alto de la barra % |
| Campo de texto | fondo, fondo con foco |
| Texto | fondo |
| Pestañas | normal, encima, **seleccionada**, marco de foco |
| Imagen / Panel | imagen (como antes) |

- Todos aceptan imágenes o SpriteFrames (`.tres`) y hojas de sprites animadas.
- **Margen 9-slice** evita que se deformen los bordes.
- **Escala de iconos**: el agarrador, el interruptor y la flecha se escalan con el menú; con 4, un icono de 10 px se ve de 40 px en la resolución base.
- **Pixel art** (en *Ajustes del menú*, clic en un espacio vacío del lienzo): desactiva el suavizado para que tus sprites se vean nítidos. Va bien con tu estilo PSX.
- Si prefieres usar un **Theme** de Godot (`.tres`), elige el tuyo en *Ajustes del menú → Tema*: lo que no tenga sprites propios usa el tema.

La demo trae un ejemplo completo en `menus/opciones.json`, con sprites en `ejemplo/recursos/ui/`.

---

## Formato de un menú (por si quieres editarlo a mano)

```json
{
  "reference": [1920, 1080],        // resolución de diseño
  "scale_mode": "fit",              // fit | width | height | none
  "safe_area": true,
  "background": "#11131c",
  "platform_scale": { "mobile": 1.3 },
  "elements": [
    {
      "id": "jugar", "type": "button", "text": "menu.play", "action": "jugar",
      "anchor": [0.5, 0.5], "offset": [0, -60],
      "size": [460, 90], "size_mode": ["px", "px"],
      "font_size": 38, "color": "#ffffff", "bg_color": "#3a6df0", "radius": 14,
      "platforms": ["!console"],
      "overrides": { "mobile": { "size": [640, 130], "font_size": 54 } }
    }
  ]
}
```

Tipos: `button`, `label`, `image`, `panel`, `slider`, `toggle`, `dropdown`, `input`, `scene`.

Campos de navegación de un botón: `"goto": "res://menus/opciones.json"`, `"transition": "left"`. Animación: `anim_in`, `anim_out`, `anim_in_time`, `anim_out_time`, `fixed`.

## Fondos 3D al azar (como Half-Life 2)

1. Crea tus **mapas de fondo**: escenas 3D normales, con tu geometría, luces y una **CamaraFondoMenu3D**. Guárdalas en una carpeta, por ejemplo `res://menus/fondos/`.
2. En tu menú, añade un elemento **Escena** de tamaño 100 % × 100 % y con capa negativa, para que quede detrás de todo.
3. En «Qué escena» elige **Al azar** y pon la **Carpeta** con tus mapas, o escríbelos en la **Lista** (una ruta por línea).

**Opciones de «Qué escena»**
- **Siempre la misma.**
- **Al azar**: cada vez que abres el juego. Con «No repetir» nunca sale la misma dos veces seguidas.
- **Una distinta cada vez, en orden.**
- **Según el progreso**: usa una variable de Juego (Eventos) como número. Por ejemplo, con `capitulo = 2` sale la tercera escena de la lista. Así el menú muestra el último capítulo al que llegaste, como en HL2.

**Otras opciones del elemento**
- **Cambiar cada X seg**: va pasando de un mapa a otro con un fundido. 0 = no cambia.
- **Pixelado**: de 2 a 4 da resolución baja estilo PS1.

**CamaraFondoMenu3D** (en `runtime/camara_fondo_3d.gd`) tiene cuatro modos:
- **Quieta**: se queda en su sitio con un balanceo suave.
- **Orbitar**: gira alrededor de «mirar_a».
- **Recorrido**: pasa por Marker3D uno tras otro. Los Marker3D usan su posición y su rotación.
- **Ir y volver**: va del primer punto al último y regresa.

Con `duracion` y `pausa` controlas el ritmo, y con «previsualizar en editor» la ves moverse sin darle a ▶.

En `ejemplo/fondos/` hay tres mapas de ejemplo para copiar: pasillo (recorrido), sala corrupta (orbitar) y vacío con cuadrícula (quieta).

## Disposición de las pestañas

En el elemento **Pestañas** → sección «Disposición de las pestañas»:

- **Horizontal**: de izquierda a derecha (la de siempre).
- **Vertical**: de arriba a abajo. Al cambiar de página, el contenido se desliza hacia arriba o hacia abajo.
- **Cuadrícula**: elige cuántas **columnas**.
- **Libre**: cada pestaña va donde quieras. Le pones **X, Y, Ancho y Alto** en % del rectángulo del elemento Pestañas. El botón «Colocar automáticamente…» las acomoda en fila, en columna, en escalera o en círculo, y desde ahí las ajustas.

En Horizontal, Vertical y Cuadrícula puedes quitar «Estirar» para que todas midan lo mismo (**Tamaño**) y alinearlas al inicio, al centro o al final.

Con sprites (Texturas → Pestaña normal, encima y seleccionada) se ven igual en cualquier disposición. Q / E y LB / RB siguen cambiando de pestaña, y en vertical también te mueves con ↑ / ↓.

## Pestañas con mando y teclado (por niveles)

Viene activado en el elemento Pestañas: opción «Navegar por niveles».

1. **En la barra de pestañas** te mueves con ↑↓←→ o la cruceta. La pestaña en la que estás encima muestra un **cuadro**: es el «Cuadro de foco», con su color o tu sprite «Marco de foco». Desde la barra también llegas a los botones que no pertenecen a ninguna página, como «Volver».
2. **Al pulsar una pestaña** (action_z, Enter o A) se abre su página y entras a sus opciones. Ahí **solo** te mueves por las opciones de esa pestaña.
3. **Para volver a la barra** pulsa **action_x**. Se elige en «Volver a las pestañas con». Mientras estás dentro, Esc / B no saca del menú.

- Q / E y LB / RB cambian de pestaña. Si estás dentro, te quedas dentro de la nueva.
- El ratón funciona siempre: haces clic en lo que quieras.
- action_z también pulsa botones, interruptores y desplegables, igual que Enter.
- Desde código: `entrar_pestana("id_pestañas")`, `salir_pestana()` y `esta_dentro_de_pestana()`.

## Listas con scroll y cuadro de selección (menú de opciones)

Sirve para hacer un menú de opciones como el de los juegos: «Shaders ........ OFF», «BORDER ...... < Dynamic >».

1. Agrega una **Lista con scroll** y ponle la **página** de la pestaña, en «Comportamiento».
2. En su inspector pulsa **«Agregar fila…»** y elige el tipo:
   - Selector < >
   - Interruptor con texto ON/OFF
   - Botón
   - Barra
   - Desplegable
   - Texto (título de sección)

   Cualquier elemento que ya tengas también se puede meter en la lista con **«Dentro de la lista»**.
3. Las filas se colocan solas, una debajo de otra, en el orden de la lista de elementos.

**Cómo funciona**
- Con ↑↓, la cruceta o la rueda del ratón, la lista hace **scroll** sola para que la opción con foco siempre se vea. A la derecha aparece una barrita.
- Un **cuadro de color** (por defecto rojo, `#e01e00`) se desliza debajo de la opción seleccionada.
  - Se configura en el inspector de la lista: color, de lado a lado o no, velocidad del movimiento y opacidad cuando estás en la barra de pestañas.
  - Para usar tu sprite, ponlo en Sprites → «Resalte».
- **Selector < >**: se cambia con ← / → o con clic, y envía la acción con el número de opción. Desde código: `menu.get_selector_value("id")`.
- **Interruptor con texto**: Estilo «Texto a la derecha», con tus textos de activado y desactivado (por ejemplo Enabled / Disabled).

**Pestañas con sprites:** la pestaña en la que estás encima con el mando o el teclado ahora usa tu sprite **«Pestaña encima / con foco»**. Así se ve dónde estás sin tener que pulsar.

## Sprites con marco fino (bordes que desaparecían)

Si un sprite tiene un marco de pocos píxeles (por ejemplo un cuadrado de 64×64 con borde de 1 px) y el botón es más bajo que la imagen, al encogerla se perdían las líneas de arriba y abajo.

- Ahora el marco **se detecta solo** y no se estira (9-slice automático). Funciona si el «Margen 9-slice» está en 0 y el borde es de un solo color.
- **Grosor del borde (pixel art)**: con 2, 3, 4… el marco se ve más grueso sin perder los píxeles nítidos.
- Si tu sprite no es un marco simple, pon el «Margen 9-slice» a mano.
