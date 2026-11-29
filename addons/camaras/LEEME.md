# Cámaras (estilo Petscop)

Con esto la cámara sigue al jugador, se queda quieta en algunos lugares o lo mira girando. No hace falta llenar el mapa de triggers, aunque también puedes usarlos.

## 1. La cámara del nivel: CamaraJuego3D

Hay dos formas de ponerla:
- Visor 3D → menú **Cámaras** → «Añadir CamaraJuego3D (desde esta vista)».
- Arrastra `runtime/camara_juego_3d.gd` a la Camera3D que ya tienes.

**Colócala donde quieras respecto al jugador.** Al empezar guarda ese encuadre y lo mantiene mientras lo sigue.

Opciones del Inspector:
- **Modo normal**: lo que hace cuando no hay ningún punto activo.
  - Seguir.
  - Fija.
  - Mirar (no se mueve, solo gira).
- **Seguir X / Y / Z**: en qué ejes sigue al jugador. Por ejemplo, solo X para un pasillo visto de lado.
- **Zona muerta**: cuánto puede moverse el jugador sin que la cámara se mueva.
- **Límites**: para que no se salga de la habitación.
- **Suavidad**: 0 = rígida.
- **Transición** entre planos: 0 = corte seco, como en Petscop.

### Que no se pierda el jugador en los bordes

**Bordes de la pantalla** viene activado en la CamaraJuego3D. Si el jugador se acerca al borde de la pantalla (del SubViewport), la cámara se desplaza lo justo para que no se salga. Funciona incluso en los planos Fija.

- `margen_bordes`: qué tan cerca del borde puede llegar el jugador. 0.2 es el 20 % de la pantalla.
- `bordes_vertical`: qué hace la cámara cuando el jugador va hacia arriba o abajo de la pantalla.
  - Adelante / atrás: para cámaras inclinadas.
  - Arriba / abajo.
  - No moverse.

Los PuntoCamara3D tienen la misma opción, apagada por defecto. Actívala en los planos donde quieras que la cámara acompañe al jugador.

## 2. Planos: PuntoCamara3D (sin triggers)

1. Mueve la vista del editor hasta el ángulo que quieres.
2. Visor 3D → **Cámaras** → «Nuevo punto de cámara desde esta vista».
3. Selecciónalo y pulsa **Vista previa** (arriba a la izquierda del visor) para ver exactamente lo que verá.

La **crucecita** roja es su **foco**, el sitio al que mira. La distancia se cambia con `distancia_foco`.

**Cuándo se usa (activación):**
- **El más cercano**: la cámara usa el punto cuyo foco esté más cerca del jugador. Basta con poner un punto por habitación o por rincón y el mapa se reparte solo. Con `alcance` limitas hasta dónde cuenta; se dibuja un círculo.
- **Dentro de su zona**: se usa mientras el jugador está dentro de la caja naranja (`tamano_zona`). No necesita colisiones ni Area3D.
- **Solo con trigger o evento**: solo cuando una ZonaCamara3D o Eventos lo pide.

**Qué hace (modo):**
- **Fija**: quieta, como las habitaciones de Petscop.
- **Mirar**: se queda en su sitio y gira siguiendo al jugador. Con `fuerza_mirar` decides cuánto gira.
- **Seguir**: sigue al jugador manteniendo ese encuadre, con sus propios ejes, zona muerta y límites.
- **Riel**: se desliza por un **Path3D**. Dibuja el camino y elígelo en `riel`.

Si varios puntos valen a la vez, gana el de mayor **prioridad**. Una zona siempre gana a «el más cercano».

## 3. Trigger multiuso: ZonaCamara3D (y tu `entidades/trigger.tscn`)

Es una caja que reacciona cuando entra el jugador. Encuentra solo al jugador y a la cámara. Con **Tamano** cambias la caja: se ve de color en el editor y se oculta en el juego.

**Cómo se activa**
- **Al tocar**: en cuanto el jugador entra.
- **Tocar y botón**: el jugador tiene que estar dentro y pulsar `action_z`. Mientras puede pulsar, sale un «!» encima.

**Qué puede hacer** (puedes combinar varias cosas en el mismo trigger)
- **Cámara**: usa el punto que tenga como hijo (su CameraMarker) y al salir vuelve a lo normal. Si no quieres que toque la cámara, pon «Acción cámara» en Nada.
- **Cambiar de escena**: rellena `escena` y `entrada`. Usa tu SceneTransition con su `corrupcion`. Si cambia de escena, no toca la cámara.
- **Diálogo**: cada línea es una página. Usa tu caja Dialogue.
- **Sonido** y **mensajes** para Eventos.
- **Una vez**: solo funciona la primera vez.
- **Señales**: `jugador_entro`, `jugador_salio` y `activado`.

### Puertas entre habitaciones

En la habitación A:
1. Pon un trigger en la puerta.
2. En `escena`, elige la escena de la habitación B.
3. En `entrada`, escribe un nombre, por ejemplo `desde_a`.

En la habitación B:
1. Añade un nodo **PuntoEntrada3D** donde debe aparecer el jugador.
2. Llámalo `desde_a`.

Al cruzar la puerta, el jugador aparece ahí y la cámara se coloca directamente. Si aparece encima de otra puerta, esta no se activa sola durante un momento.

Para volver de B a A, haz lo mismo al revés: otro trigger en B y otro PuntoEntrada3D en A. Esto reemplaza a tu `room_changer.tscn`.

**Compatibilidad**: si le arrastras tu cámara vieja (`camara.gd`) en «Compatibilidad», funciona como antes.

## 4. Desde Eventos o desde código

- **Eventos:** la acción «Cámara a…» acepta un PuntoCamara3D, y «Volver a la cámara normal» devuelve el control a la cámara.
- **Código:** `$CamaraJuego3D.forzar($PuntoCamara3D, 0.5)` y `$CamaraJuego3D.liberar()`.
- **Señal** `cambio_de_plano(punto)`. Activa `depurar` para ver en la Salida qué plano se usa.
