# Eventos — lógica de juego sin código (estilo GameMaker)

La idea es la de GameMaker: cada objeto tiene **eventos** (CUÁNDO pasa algo) y cada evento tiene una lista de **acciones** (QUÉ hacer), que se ejecutan de arriba a abajo.

## Empezar (1 minuto)

1. **Proyecto → Configuración del proyecto → Plugins → activa "Eventos"**.
   Al activarlo se crea solo el autoload **Juego**, que guarda las variables, el inventario y las partidas.
2. Abre tu nivel y **selecciona un objeto** (un NPC, un enemigo, una puerta, un cofre…).
3. Abajo aparece la pestaña **Eventos**. Tienes dos caminos:
   - pulsar **Añadir Eventos** y armarlo tú, o
   - elegir una **Plantilla** (por ejemplo «NPC que habla» o «Enemigo que patrulla»).
4. Dale a ▶ y prueba.

Para ver todo funcionando, abre la escena de ejemplo `addons/eventos/ejemplo/sala_eventos.tscn` y pulsa **F6**.
- Muévete con las flechas.
- Interactúa con **Z**.

## El panel

| Izquierda: **CUÁNDO…** | Derecha: **HACER…** |
|---|---|
| Lista de eventos del objeto | Acciones del evento seleccionado |
| **+ Evento**, editar, duplicar, ▲▼, borrar | **+ Acción** (por categorías), editar, duplicar, ▲▼, borrar, copiar/pegar |
| ☑ *Solo una vez* (se recuerda, también al guardar) | Doble clic = editar · Supr = borrar · Ctrl+C / Ctrl+V / Ctrl+D |

Además:
- Todo se puede deshacer con **Ctrl+Z**.
- Si seleccionas un objeto que ya tiene Eventos, el panel muestra directamente sus eventos.

### Condiciones (Si… / Si no / Fin)

Al añadir una acción **«Si…»** se crea sola su línea **«Fin»**. Lo que pongas en medio solo se ejecuta si se cumple la condición. Si añades **«Si no»** dentro del bloque, lo que va debajo de él se ejecuta cuando la condición no se cumple:

```
Si tiene 1 × llave
│    Quitar 1 × llave
│    Diálogo: Usaste la llave.
Si no
│    Diálogo: Está cerrada con llave.
Fin
```

«Repetir…» funciona igual y también se cierra con «Fin».

## Eventos (CUÁNDO…)

| Evento | Para qué |
|---|---|
| Al iniciar | Al cargar el nivel (títulos, música, comportamiento inicial) |
| Cada X segundos | Cosas que se repiten |
| Al interactuar | Acercarse + pulsar Z (sale un aviso «!» encima) |
| Al tocar / dejar de tocar al jugador | Zonas, trampas, objetos recogibles, enemigos que te atrapan |
| Cuando el jugador se acerca / se aleja | Reaccionar a la distancia |
| Al ver / perder de vista al jugador | Enemigos: distancia, ángulo de visión y paredes que tapan |
| Al llegar a su destino | Después de «Ir a un lugar» |
| Al pulsar un botón | Cualquier acción del Mapa de entrada |
| Al recibir un mensaje | Una palanca avisa a una puerta, etc. |
| Cuando una variable cumple… | Por ejemplo: «Cuando monedas ≥ 10» |

## Acciones (HACER…)

- **Historia:**
  - Diálogo (usa tu caja `Dialogue` si existe).
  - Pregunta con opciones.
  - Texto en pantalla.
  - Esperar / esperar a que se pulse un botón.
- **Jugador:**
  - Bloquear o soltar.
  - Teletransportar.
  - Moverlo caminando, ideal para cinemáticas: usa sus propios controles y animaciones.
  - Animación del jugador.
- **Movimiento** (del objeto):
  - Comportamiento: quieto, perseguir, huir, patrullar, deambular o seguir de lejos.
  - Ir a un lugar.
  - Mirar hacia…
  - Detenerse.
  - Teletransportarse.
  - Saltar.
- **Condiciones:**
  - Si variable…
  - Si tiene objeto…
  - Si el jugador está cerca.
  - Si ve al jugador.
  - Si al azar.
  - Si no / Fin.
  - Repetir.
  - Detener este evento.
- **Variables y objetos:**
  - Cambiar variable.
  - Dar / quitar objeto.
  - Enviar mensaje.
  - Guardar / cargar partida.
- **Escena y objetos:**
  - Cambiar de escena (usa tu `SceneTransition`; vacío = reiniciar el nivel).
  - Mostrar u ocultar.
  - Activar o desactivar.
  - Destruir (y que no vuelva a aparecer).
  - Crear objeto.
  - Mover o girar con animación.
  - Reproducir animación.
- **Cámara y pantalla:**
  - Cámara a… (una Camera3D de la escena, con transición).
  - Volver a la cámara normal.
  - Temblor.
  - Fundidos.
  - Efectos de **FX Lab**.
- **Sonido:**
  - Sonido (normal o 3D desde el objeto).
  - Música con fundido.
  - Efecto de sonido de **FX Lab** (cueva, bajo el agua…).
- **Avanzado:**
  - Llamar una función de tu script.
  - Cambiar una propiedad.
  - Imprimir.
  - Comentario.

En los textos puedes poner variables entre llaves: `Tienes {monedas} monedas`. Para la cantidad de un objeto del inventario se usa `{obj:llave}`.

## Enemigos que se mueven

Lo ideal es que el enemigo sea un **CharacterBody3D** con su CollisionShape3D, así choca con las paredes y cae con gravedad. Con un Node3D normal también se mueve, pero atraviesa las cosas.

- **Animaciones automáticas:** busca un AnimationPlayer (como el «Animaciones» que exporta Taller 3D) o un AnimatedSprite3D.
  - Al caminar usa `caminar`, `walk` o `walk_{dir}`.
  - Al estar quieto usa `quieto` o `idle`.
  - Con velocidad 3.5 o más usa `correr`.
  - `{dir}` se cambia por left, right, up o down, igual que tus sprites `walk_down`, etc.
  - Si tus animaciones tienen otros nombres, ponlos en el inspector del nodo Eventos.
- **Patrullar:** crea un Node3D con varios **Marker3D** dentro (los puntos de la ruta) y elígelo en el campo «Ruta». La plantilla «Enemigo que patrulla» ya lo crea.
- **Esquivar obstáculos:** si el enemigo tiene un **NavigationAgent3D** y tu nivel tiene un NavigationRegion3D, lo usa para rodearlos.

## Usarlo desde código (opcional)

```gdscript
Juego.poner("monedas", 5)
Juego.valor("monedas")          # -> 5
Juego.dar("llave")
Juego.tiene("llave")            # -> true
Juego.enviar("abrir_puerta")    # dispara «Al recibir un mensaje»
await Juego.dialogo(["Hola", "Adiós"])
var r = await Juego.elegir("¿Seguro?", ["Sí", "No"])   # 1 o 2
Juego.guardar(1)
Juego.cargar(1)
```

## Integración con tu proyecto

- **Jugador:** lo encuentra por los grupos `Jugador` o `Player`. Para bloquearlo llama a tu función `bloquear_jugador()`.
- **Diálogos:** usa tu autoload **Dialogue** (`iniciar()`) y espera a que se cierre. Si no existe, usa una caja propia.
- **Cambio de escena:** usa tu **SceneTransition** (`change_scene`, con su nivel de corrupción). Si no existe, usa el cambio normal.
- **Botón de interactuar:** por defecto es `action_z`. Si el proyecto no la tiene, se crea sola (Z / Enter / Espacio / botón A).
- **Partidas:** se guardan en `user://partida_N.sav`. Incluyen las variables, el inventario y lo que ya pasó (eventos de «una vez» y objetos destruidos).
