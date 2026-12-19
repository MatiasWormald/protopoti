# protopoti
PROTOTIPO DE JUEGO

## Estructura del proyecto

Organizado por función (cada carpeta tiene sus escenas, scripts y modelos juntos):

```
res://
├── jugador/               jugador.tscn, jugador.gd, capa_defensa.gd
│   └── modelo/            PersonajeT001.glb, PersonajeT001_defensa.glb (bloqueo/parry), personaje_t_001.tscn
├── armas/                 datos_arma.gd, datos_ataque.gd, hacha/espada/pico/lanza.tres
│   └── modelos/           Hacha.glb, espada.tscn, pico.tscn, lanza.tscn
├── enemigos/              enemigo.gd, enemigo_bandido/bruto/acechador.tscn
│   └── entrenamiento/     muneco_entrenamiento.gd / .tscn
├── supervivencia/         recurso.gd (árbol/roca/arbusto), recogible.gd, mallas_naturaleza.gd,
│   │                      estomago.gd (comida), catalogo.gd, datos_objeto.gd, datos_receta.gd,
│   │                      estaciones.gd (fogata y banco), guardado.gd, gestor_partida.gd,
│   │                      partidas.gd (lista de partidas)
│   ├── construccion/      constructor.gd (modo B), pieza.gd, datos_pieza.gd
│   │   └── piezas/        un .tres por pieza (coste y orden en la barra)
│   ├── objetos/           un .tres por objeto (materiales y comida)
│   └── recetas/           un .tres por receta
├── ui/                    menu_principal.tscn (escena principal), menu_pausa.gd, estilo_menu.gd,
│                          hud_combate.gd, menu_supervivencia.gd (mochila, tecla I), iconos.gd
├── ajustes/               calidad.gd (calidad gráfica, F3)
└── mundo/                 mundo.tscn (arena de combate)
	└── prueba/            mundo_prueba.tscn (escena principal), generador_mundo.gd, ciclo_dia.gd
```

## Mundo de prueba (supervivencia)

`mundo/prueba/mundo_prueba.tscn` se genera a partir de una **semilla** (Inspector → `semilla`):

- **Claro central** con fogata (la base). Alrededor: prado, bosque, un lago al sureste y
  tierras altas rocosas al norte con un **círculo de piedras** como punto de referencia.
- **Recursos por niveles:** ramas, piedras y bayas cerca del inicio; árboles (mejor con **hacha**:
  madera y resina), rocas (mejor con **pico**: piedra y sílex) y **setas** solo dentro del bosque.
  Todo vuelve a crecer con el tiempo si no estás cerca.
- Los objetos se recogen al pasar por encima y aparecen arriba a la derecha.
- Junto a la fogata hay un **banco de trabajo**. Las dos son estaciones de fabricación.
- **Ciclo de día y noche** de 20 minutos (`CicloDia.duracion_dia_minutos`).
- Dos muñecos junto a la base para probar herramientas; bandidos y un acechador lejos.

La arena de combate sigue en `mundo/mundo.tscn` (ábrela y pulsa F6).

## Supervivencia: comida y fabricación

**Comida al estilo Valheim** (`supervivencia/estomago.gd`): nadie muere de hambre, pero sin comer
tienes solo **50 de vida y 60 de estamina**. Puedes tener **3 comidas distintas** a la vez; cada una
suma vida y estamina máximas (y algunas regeneran vida). El bonus se mantiene casi entero y cae al
final; cuando una comida **parpadea** en el HUD puedes volver a comerla o sustituirla. Al morir se
pierde la comida.

| Comida | Vida | Estamina | Dura | Cómo se consigue |
|---|---|---|---|---|
| Bayas | +8 | +22 | 8 min | Arbustos junto a la base |
| Setas | +18 | +8 | 10 min | Suelo del bosque |
| Brocheta de setas | +30 | +12 | 15 min | Fogata: 3 setas + 1 rama |
| Estofado del bosque | +25 | +30 | 20 min | Fogata: 2 setas + 4 bayas |

**Mochila** (tecla **I**, o **E** en el banco de trabajo o la fogata): 32 casillas (8 × 4) con
iconos generados a partir de los propios modelos. Cada casilla guarda una pila (50 materiales, 10
comidas cocinadas, 1 herramienta). Clic en una casilla = detalles; clic derecho en comida = comer.
Arriba están tus armas (clic = equipar). Con la mochila llena no se recoge nada del suelo, y lo que
devuelve un desmontaje y no cabe cae a tus pies.

**Fabricación:** a la derecha de la mochila, siempre a la vista. Una receta aparece en cuanto
recoges alguno de sus ingredientes, y se fabrica todo o nada: si falta algo, o el resultado no
cabe en la mochila, no se gasta nada.

Progresión: piedras y ramas del suelo → **Pico de piedra** (banco) → picar rocas da **sílex** →
**Lanza de sílex** (banco: madera, sílex y resina de pino). Las armas fabricadas se añaden a las
teclas 3, 4…

- **Pico:** lento y contundente, poco alcance; pica rocas a daño completo.
- **Lanza:** estocadas rápidas de mucho alcance pero estrechas, crítico ×3 tras una parada.

## Construcción

Fabrica un **Martillo** en el banco (3 madera, 2 piedra) y pulsa **B**. Una pieza fantasma sigue al
centro de la pantalla: **verde** si se puede poner, **roja** si no (el motivo aparece encima de la barra).

| Control (modo construcción) | Acción |
|---|---|
| Clic izquierdo | Poner la pieza (gasta los materiales) |
| Clic derecho | Desmontar la pieza apuntada (devuelve todo) |
| R | Girar 90° |
| 1 – 8, Q | Elegir pieza |
| B | Salir |
| E (siempre) | Abrir o cerrar puertas |

- Las piezas **encajan solas** cuando apuntas cerca de otra: suelos al lado de suelos, paredes en los
  bordes, tejados sobre las paredes, suelos encima de las paredes para un segundo piso.
- Las paredes y puertas se orientan hacia donde mira la cámara. Los tejados suben hacia ti: mírala
  desde dentro de la casa (o pulsa R).
- Módulo a escala del personaje: piezas de **3 m** de ancho y paredes de **3,4 m**. Una escalera sube
  media planta: dos seguidas llegan al piso de arriba.
- Como en Valheim, hace falta un **banco de trabajo a menos de 20 m**. El banco se puede construir en
  cualquier sitio para empezar otra base, y la **fogata** construida también sirve para cocinar.

| Pieza | Coste |
|---|---|
| Suelo, pared, tejado | 2 madera |
| Puerta | 4 madera |
| Poste | 1 madera |
| Escalera | 3 madera |
| Fogata | 5 piedra, 2 madera |
| Banco de trabajo | 10 madera |

Para cambiar costes u orden, edita los `.tres` de `supervivencia/construccion/piezas/`.

## Menú principal y partidas

El juego empieza en el **menú principal** (`ui/menu_principal.tscn`):

- **Continuar:** carga la partida guardada más reciente.
- **Nueva partida:** pide un nombre y, si quieres, una semilla (vacía = mundo al azar).
- **Partidas guardadas:** todas tus partidas con miniatura, fecha, tiempo jugado y semilla.
  **Cargar** o **Eliminar** (pide confirmación; borra la partida y su copia y no se puede deshacer).
- **Ajustes:** calidad gráfica y la carpeta donde están las partidas (con botón para abrirla).

Durante el juego, **Esc** abre el **menú de pausa** (pausa el juego): Continuar, Guardar, calidad
gráfica, *Guardar y salir al menú* y *Guardar y salir del juego*. Si la mochila o el modo
construcción están abiertos, Esc primero los cierra.

## Guardar partida

| Tecla | Acción |
|---|---|
| F5 | Guardar |
| F9 | Volver a cargar la partida actual |
| Esc | Menú de pausa (guardar, salir al menú...) |

- Cada partida es un archivo en `%APPDATA%\Godot\app_userdata\hollow impact\partidas\`:
  `nombre.json` (JSON legible), `nombre.json.bak` (la copia anterior) y `nombre.png` (miniatura).
- La partida única de la versión anterior (`partida.json`) se copia sola como «Mi partida» la primera
  vez que abres el menú; el archivo original no se toca.
- **Autoguardado** cada 2 minutos (`GestorPartida.intervalo_autoguardado`) y al cerrar la ventana,
  pero nunca muerto ni en mitad de una pelea. Una partida nueva se guarda nada más empezar.
- Se guarda: nombre, tiempo jugado, posición, vida, estamina, inventario, recetas conocidas, armas,
  comida activa, hora del día, árboles/rocas/arbustos agotados (con lo que les falta para volver a
  crecer), objetos del suelo y todas las construcciones (también si las puertas están abiertas).
- Los enemigos no se guardan: vuelven a su sitio al cargar.
- Escritura segura: primero un `.tmp`, la partida anterior queda como `.bak` y, si la principal se
  daña, se carga el `.bak`. Una partida dañada aparece en la lista con su error.
- El mundo no se guarda entero, solo su **semilla** y lo que cambió.
- Cada partida lleva un número de `version`. Si cambias el formato, sube `Guardado.VERSION` y añade
  el paso de conversión en `Guardado.migrar()`; una partida de una versión más nueva se rechaza.
- Si abres `mundo/prueba/mundo_prueba.tscn` directamente desde el editor (F6), se usa la partida
  «Pruebas del editor».

## Calidad gráfica (F3)

**F3** cambia entre Baja, Media (por defecto) y Alta. Se guarda en `user://ajustes.cfg`, aparte de la
partida. Los valores de cada nivel están en `ajustes/calidad.gd`.

| | Baja | Media | Alta |
|---|---|---|---|
| Hierba (densidad / distancia) | 35 % / 28 m | 70 % / 42 m | 100 % / 60 m |
| SSAO · niebla volumétrica | no · no | no · no | sí · sí |
| Glow | no | sí | sí |
| Sombras del sol / de la fogata | 40 m / no | 60 m / no | 80 m / sí |
| Resolución 3D | 77 % con FSR | 100 % | 100 % |
| GPU medida (GTX 1650, 1080p) | 3,7 ms | 5,1 ms | 6,9 ms |

Optimizaciones que valen para todos los niveles: la hierba está repartida en trozos de 16 m (solo se
dibujan los que se ven y están cerca, y se encoge al alejarse en vez de desaparecer de golpe); solo
la luz que manda (sol de día, luna de noche) calcula sombras; los objetos quietos del suelo no se
actualizan cada frame.

**Añadir un objeto o una receta** no requiere código: duplica un `.tres` de
`supervivencia/objetos/` o `supervivencia/recetas/` y cambia sus valores. Las comidas se ajustan
en el grupo *Comida* del objeto.

## Combate

| Control | Acción |
|---|---|
| Clic izquierdo | Combo ligero (puedes moverte muy despacio mientras atacas) (corriendo: ataque en carrera · en el aire: ataque aéreo) |
| Clic derecho | Combo pesado · a mitad del combo ligero: **remate** |
| 1 – 5, Q | Cambiar de arma |
| I | Inventario y fabricación (el juego no se pausa) |
| B | Modo construcción (necesitas un martillo) |
| E | Usar (abrir puertas) |
| F5 / F9 | Guardar / cargar partida |
| Esc | Menú de pausa |
| F3 | Calidad gráfica (Baja / Media / Alta) |
| Shift | Correr (gasta estamina) |
| Ctrl izq. | Esquivar rodando (invulnerable al inicio). Sin dirección = paso atrás. Cancela el final de un ataque |
| Tab / clic rueda | Fijar objetivo (lock-on) |
| F (mantener) | Bloquear (los brazos suben a la guardia y puedes caminar despacio). Pulsarlo **justo antes** del golpe = **parada**: el enemigo queda aturdido y expuesto, y tu siguiente golpe es **crítico** |

### Crear un arma nueva
1. Duplica `armas/hacha.tres` (o `espada.tres`).
2. Cambia `modelo` (tu .glb o .tscn) y ajusta `transform_en_mano`.
3. Edita los movimientos en el Inspector. Cada golpe (`DatosAtaque`) tiene:
   animación, velocidad, frame de golpe/fin, daño, empuje, alcance, arco (360 = giratorio),
   avance (estocada), impulso vertical (caída/salto) y coste de estamina.
4. Añade el `.tres` a la lista `armas` del Jugador (o a `RUTAS_ARMAS_POR_DEFECTO` en `jugador.gd`).

Activa `mostrar_hitbox` en el Jugador para ver dónde golpea cada ataque.
Cualquier enemigo solo necesita un método `recibir_dano(dano, fuerza, atacante)`.

### Enemigos
Todos usan `enemigos/enemigo.gd`; cada variante es una escena con otros valores:

- **Bandido**: equilibrado, combo de 2 tajos. Esquiva y castígalo mientras se recupera.
- **Bruto**: lento, mucha vida, tajo enorme de 200°. Necesita golpes pesados para aturdirlo.
- **Acechador**: rápido y frágil, embestidas largas con muy poco aviso.

Cuando les brillan los ojos van a atacar: esa es tu ventana para esquivar.

**Percepción:** te ven en un cono delante de ellos y no a través de paredes. Al verte aparece **!**
y tardan un instante en reaccionar. Si te escondes, van a tu última posición conocida (**?**)
y si no te encuentran vuelven a patrullar. Si estás muy cerca te oyen aunque estén de espaldas.

**Grupos:** como mucho 2 enemigos atacan a la vez; el resto te rodea esperando turno.
Si les haces suficiente daño seguido ("aguante") quedan aturdidos y su ataque se cancela.
Si los ojos brillan **morados**, el ataque es **imparable**: no se puede bloquear ni parar, solo esquivar.

### Defensa por arma
| Arma | Bloqueo | Ventana de parada | Crítico |
|---|---|---|---|
| Hacha | bloquea 60% del daño, gasta poca estamina | 0,15 s (difícil) | x2 |
| Espada | bloquea 45%, gasta más estamina | 0,25 s (fácil) | x2,5 |

## Isla con biomas

- `mundo/isla/isla.tscn`: isla de unos 2 km con biomas. Se juega desde el menú: Nueva partida → Isla con biomas. Si la abres con **F6** usa la partida «Pruebas de la isla», con F2 para saltar al siguiente bioma y F4 para empezar otra isla.
- La partida guarda la semilla y lo que cambió (talado, recogido, derrotado, construido). Si cambias el relieve o la población de un bioma en su `.tres`, las islas ya empezadas también cambian: las construcciones pueden quedar enterradas o flotando.
- `mundo/biomas/visor_mapas.tscn`: mapa visto desde arriba para probar semillas (F6; Espacio = otra semilla).
- `mundo/biomas/datos/*.tres`: un archivo por bioma (distancia al inicio, relieve, colores). Para crear otro, duplica uno y cámbiale el `id`.
- `mundo/biomas/mapa_biomas.gd`: decide bioma y altura en cada punto. `mundo/isla/terreno_trozos.gd`: crea y borra trozos de 64 m alrededor del jugador en hilos aparte.
- **Vida de cada bioma** (en su `.tres`, grupo *Vida*): `poblacion` (árboles, rocas, arbustos y objetos sueltos, con cantidad por trozo, agrupación y tinte), `hierba`, `flores`, `enemigos` y `enemigos_por_trozo`.
- `mundo/isla/vida_isla.gd`: dibuja la vegetación en lotes y solo convierte en objetos reales los que tienes a menos de 22 m. Enemigos: como mucho 10 a la vez, y duermen a más de 46 m.
- `mundo/isla/hierba_isla.gd`: hierba y flores en celdas de 16 m que se reutilizan al andar.
