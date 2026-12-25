# protopoti
PROTOTIPO DE JUEGO

## Estructura del proyecto

Organizado por función (cada carpeta tiene sus escenas, scripts y modelos juntos):

```
res://
├── jugador/               jugador.tscn, jugador.gd, capa_defensa.gd
│   └── modelo/            PersonajeT002.glb, animaciones_defensa.glb (bloqueo/parry), personaje_t_002.tscn
├── armas/                 datos_arma.gd, datos_ataque.gd, hacha/espada/pico/lanza.tres
│   └── modelos/           Hacha.glb, espada.tscn, pico.tscn, lanza.tscn
├── enemigos/              enemigo.gd, enemigo_bandido/bruto/acechador.tscn
│   └── entrenamiento/     muneco_entrenamiento.gd / .tscn
├── supervivencia/         recurso.gd (árbol/roca/arbusto), recogible.gd, mallas_naturaleza.gd,
│   │                      estomago.gd (comida), catalogo.gd, datos_objeto.gd, datos_receta.gd,
│   │                      estaciones.gd (fogata y banco), guardado.gd, gestor_partida.gd,
│   │                      partidas.gd (lista de partidas)
│   ├── construccion/      constructor.gd (modo B), pieza.gd, datos_pieza.gd,
│   │   │                  planos.gd (casas completas)
│   │   └── piezas/        un .tres por pieza (coste y orden en la barra)
│   ├── objetos/           un .tres por objeto (materiales y comida)
│   └── recetas/           un .tres por receta
├── ui/                    menu_principal.tscn (escena principal), menu_pausa.gd, estilo_menu.gd,
│                          hud_combate.gd, menu_supervivencia.gd (mochila, I), menu_maestria.gd (K),
│                          menu_construir.gd (piezas), iconos.gd
├── ajustes/               calidad.gd (calidad gráfica, F3)
└── mundo/                 mundo.tscn (arena de combate)
	└── prueba/            mundo_prueba.tscn (escena principal), generador_mundo.gd, ciclo_dia.gd, oleadas.gd
```

## Mundo de prueba (supervivencia)

**Materiales ilimitados:** en el mundo de prueba fabricar y construir es gratis (Inspector →
`materiales_ilimitados`; desmárcalo para probar la supervivencia de verdad). En la isla no se aplica.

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

**Oleadas de enemigos (tecla O**, o el botón del menú de pausa): eliges qué enemigos vienen, cuántos,
con qué dificultad (las mismas de la isla) y si traen jefe. Pueden venir una tras otra, cada vez más
difíciles, hasta que las pares o caigas. Los enemigos nuevos se añaden con una línea en `TIPOS`, en
`mundo/prueba/oleadas.gd`; el panel es `ui/menu_oleadas.gd`.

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

**Mochila** (tecla **I**, o **E** en el banco de trabajo o la fogata): iconos generados a partir de
los propios modelos. Cómo se usa está en [Cinturón y mochila](#cinturón-y-mochila). Cuando tenga
límite, lo que no quepa se queda en el suelo.

**Fabricación:** a la derecha de la mochila, siempre a la vista. Una receta aparece en cuanto
recoges alguno de sus ingredientes, y se fabrica todo o nada: si falta algo, o el resultado no
cabe en la mochila, no se gasta nada.

Progresión: piedras y ramas del suelo → **Pico de piedra** (banco de trabajo) → picar rocas da **sílex** →
**Lanza de sílex** (banco: madera, sílex y resina de pino). Las armas fabricadas se añaden a las
teclas 3, 4…

- **Pico:** lento y contundente, poco alcance; pica rocas a daño completo.
- **Lanza:** estocadas rápidas de mucho alcance pero estrechas, crítico ×3 tras una parada.

### Cinturón y mochila

- **Cinturón:** las 9 casillas de abajo. Cada una se usa con su número: equipa el arma, come la comida
  o saca el martillo. **Q** pasa a la siguiente arma del cinturón.
- La descripción de una cosa sale solo al **elegirla** con un clic (otro clic la quita).
- **Mochila (I):** todo se arrastra de una casilla a otra, también al cinturón. Clic derecho o doble
  clic usa; Mayús + clic pasa del cinturón a la mochila o al revés; **Ordenar** junta lo de la mochila.
- Lo gastado deja su sombra en el cinturón y vuelve a su sitio al recoger más.
- De momento no hay límite de espacio. Con `mochila_ilimitada = false` en `jugador.gd` vuelven las 32
  casillas y las pilas (`pila` de cada objeto).
- `Jugador.huecos` guarda el sitio de cada cosa (0-8 = cinturón) y se guarda con la partida. La casilla
  es `ui/hueco.gd`; un cofre puede usar la misma.

## Construcción

Fabrica un **Martillo** en la mochila (3 madera, 2 piedra; no hace falta banco) y pulsa **B**. En el mundo de prueba no hace falta
ni el martillo, ni el banco, ni materiales. La pieza se ve en **verde** si se puede poner y en **rojo** si no, con el motivo.

| Control (construyendo) | Acción |
|---|---|
| Clic izquierdo | Poner. Mantenido, sigue poniendo según mueves la mira |
| Clic derecho | Desmontar la pieza que miras (devuelve todo) |
| Rueda o R | Girar: encajada, de lado; suelta, de 15 en 15 grados |
| Q | Ventana con todas las piezas, por categorías |
| 1 – 9 | Piezas de la barra |
| Tab / clic de la rueda | Coger la misma pieza que estás mirando |
| Z | Deshacer lo último (una casa entera, de una vez) |
| Alt (mantener) | Colocar libre, sin encajar |
| B o Esc | Salir |

- **Casas completas:** *Refugio* (3 x 6 m), *Casa* (6 x 6) y *Casa grande* (9 x 6) se ponen de un clic y luego se cambian pieza a pieza.
- **Empieza por el cimiento:** tiene pies de piedra que tapan el desnivel, así que el terreno no tiene que ser llano.
- **Encaje:** la pieza se une al borde más cercano a la mira, también apuntando al aire (lo alto de una pared, el lado de un suelo).
  Si ahí ya hay algo, prueba con el siguiente. Las paredes se alinean solas y los tejados caen hacia dentro de la casa.
- Piezas de **3 m** de ancho y paredes de **3,4 m**. Una escalera sube media planta: dos seguidas llegan al piso de arriba.
- El personaje **sube solo los escalones bajos** (hasta 0,6 m): el borde de un suelo, una piedra.
- Hace falta un **banco de trabajo a menos de 30 m**.

**Banco portátil:** el banco de trabajo se fabrica en la mochila en cualquier sitio (10 de madera). Úsalo desde el cinturón o la mochila para
ponerlo donde quieras; junto a él, el botón *Recoger el banco* te lo devuelve.

| Pieza | Coste |
|---|---|
| Cimiento | 2 madera, 3 piedra |
| Suelo, pared, ventana, tejado, hastial | 2 madera |
| Media pared, poste, valla | 1 madera |
| Puerta | 4 madera |
| Escalera | 3 madera |
| Antorcha | 1 madera, 1 resina |
| Fogata | 5 piedra, 2 madera |
| Banco de trabajo | 10 madera |

**Para añadir una pieza:** su `.tres` en `supervivencia/construccion/piezas/` (nombre, categoría, coste, orden) y, en `pieza.gd`, su malla, su
forma y sus `bordes()`. `ENCAJES` dice qué borde se une con cuál. Las casas son listas de piezas en `planos.gd`.

## Menú principal y partidas

El juego empieza en el **menú principal** (`ui/menu_principal.tscn`):

- **Continuar:** carga la partida guardada más reciente.
- **Nueva partida:** pide un nombre y, si quieres, una semilla (vacía = mundo al azar).
- **Partidas guardadas:** todas tus partidas con miniatura, fecha, tiempo jugado y semilla.
  **Cargar** o **Eliminar** (pide confirmación; borra la partida y su copia y no se puede deshacer).
- **Ajustes:** calidad gráfica y la carpeta donde están las partidas (con botón para abrirla).
  **Todas las armas al nivel máximo** las da al entrar en la siguiente partida que abras.

Durante el juego, **Esc** abre el **menú de pausa** (pausa el juego): Continuar, Guardar, calidad
gráfica, *Armas al máximo* (todas, a nivel 100, al momento), *Guardar y salir al menú* y *Guardar y salir del juego*. Si la mochila o el modo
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

## Jugar en compañía

Guía paso a paso para jugar por internet: [JUGAR_A_DISTANCIA.md](JUGAR_A_DISTANCIA.md).

Cooperativo de hasta 4 jugadores, solo en la isla.

- **Abrir:** entra en tu partida, Esc, **Abrir a otros jugadores**. Ahí sale tu dirección. Windows
  preguntará si dejas pasar el juego por el cortafuegos: acéptalo para redes privadas.
- **Unirse:** menú principal, **Unirse a una partida**, con esa dirección.
- En la misma wifi funciona directamente. Por internet hace falta una red privada virtual (Radmin VPN,
  Tailscale...) o abrir el puerto UDP 24545 en el router de quien abre.
- Todos necesitan la misma versión del juego.

**Qué se comparte:** enemigos, animales, jefes, dificultad, árboles y rocas, construcciones, vestigios, hora y
eventos del clima. **Qué es de cada uno:** inventario, armas, niveles, comida, objetos sueltos del suelo y zonas
de gas o rayos. Al cazar, cada jugador cercano recoge su propio botín; al talar, solo quien tala. La fuerza de
los jefes les llega a todos. Con más gente los enemigos tienen más vida (+30 % por jugador; jefes, +60 %).

**PvP:** Esc → **PvP: desactivado / activado**. Lo cambia quien abrió la partida, en cualquier momento, y empieza
desactivado. Con él activado los nombres salen en rojo y todas las armas y habilidades hacen daño a los demás,
a la mitad (`DANO_PVP` en `red/red.gd`). Se puede esquivar, bloquear y parar como con un enemigo. Los golpes muy
pequeños (escudos giratorios, gemelos) no aturden, y tras reaparecer hay 4 s de protección, que se pierde si atacas.
Las armas buscan a quién golpear en `Punteria.blancos`; cada rival tiene un `red/blanco_jugador.gd`.

El mundo y los personajes de los invitados se guardan en la partida de quien abre (`invitados`). En compañía no
se puede parar el tiempo ni usar F9.

**Cómo funciona** (`red/`): `red.gd` lleva todos los mensajes y explica el reparto; `jugador_remoto.gd` es el
personaje de otro. Cada enemigo lo mueve un solo jugador y los demás ven una marioneta. Al añadir algo que
cambie el mundo hay que avisar por `Red`, o solo lo verá quien lo hizo. Si cambias los mensajes, sube
`Red.VERSION`. No hay protección contra trampas: está pensado para jugar entre amigos.

## Hacer el .exe

En Godot: **Proyecto → Exportar → Windows → Exportar proyecto**, con «Exportar con depuración» desmarcado. El ajuste
ya está en `export_presets.cfg` y lo deja en `../Hollow Impact para jugar/`, en un solo archivo. Necesita las plantillas
de exportación de la misma versión de Godot. Cada vez que cambie el juego hay que volver a exportarlo y pasarlo.

Si un script usa `preload` de una escena que acaba dependiendo de él, en el editor funciona pero al exportar sale
«Parse Error: Busy» y esa escena puede faltar: guarda la ruta y usa `load` (como en `biomas_isla.gd`).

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

Todas las teclas se cambian en **Ajustes → Controles**.

| Control | Acción |
|---|---|
| Clic izquierdo | Combo ligero, siempre hacia donde mira la cámara: puedes retroceder sin dejar de golpear al frente (te mueves muy despacio mientras atacas) (corriendo: ataque en carrera · en el aire: ataque aéreo) |
| K | **Maestrías** (niveles, estilos y movimientos de cada arma) |
| Clic derecho | Combo pesado · a mitad del combo ligero: **remate** · con el **arpón**: lanzarlo y, otra vez, tirón |
| 1 – 9, Q | Cambiar de arma |
| I | Inventario y fabricación (el juego no se pausa) |
| B | Construir (necesitas un martillo) |
| E | Usar (abrir puertas) |
| F5 / F9 | Guardar / cargar partida |
| Esc | Menú de pausa |
| F3 | Calidad gráfica (Baja / Media / Alta) |
| Shift | Correr (gasta estamina) |
| Ctrl izq. | **Dash:** un tirón corto (unos 3 m) hacia donde te mueves, sin dejar de mirar al frente. Sin dirección, hacia atrás. Invulnerable 0,2 s. Cancela el final de un ataque |
| F + Espacio | **Rodar** por el suelo: llega más lejos (unos 4,5 m) y te protege más rato (0,36 s), pero cansa más |
| C | **Agacharse** (ver «Sigilo») |
| Rueda | Acercar o alejar la cámara. La altura y el hombro se ajustan en el Jugador (`camara_altura`, `camara_hombro`); el campo de visión, en Ajustes |
| Tab / clic rueda | Fijar objetivo (lock-on) |
| F (mantener) | Bloquear (los brazos suben a la guardia y puedes caminar despacio). Pulsarlo **justo antes** del golpe = **parada**: el enemigo queda aturdido y expuesto, y tu siguiente golpe es **crítico** |
| F + clic | **Golpe desde la guardia**: cada arma tiene dos ([ARMAS.md](ARMAS.md)). Hacha: izquierdo empuja con el mango y desequilibra; derecho engancha al enemigo y lo acerca. Escudo: izquierdo aparta a todos los de delante; derecho, la Represalia (maestría). Encadena con los combos |

**Bloqueo + clic en un arma nueva:** crea sus `DatosAtaque` y ponlos en `ataque_bloqueo` y `ataque_bloqueo_pesado`
de su `.tres`. Sin ellos, el clic mientras bloqueas no hace nada. `rompe` es cuánto desequilibra y un
`empuje` negativo atrae. Volver a la guardia tras el golpe no da otra parada hasta soltar F.

**Un clic a mitad de la esquiva** se guarda y sale al terminarla, con cualquier arma.

**En el aire** se puede golpear con los dos clics y encadenar uno con otro, pero siempre cayendo: solo el primer golpe de cada salto
sostiene un poco, el segundo menos y el tercero nada, y cada uno te hace avanzar menos. Para un ataque nuevo: `cae_despacio` (flechas,
tambor), `impulso_vertical` negativo si lanza al suelo (Rompesuelos, Zambullida) y `levita` solo si tiene una espera larga (Meteoro).

**Tajos voladores** (`armas/tajo_volador.gd`): un golpe con `tajo_dano` suelta un corte que sale hacia la mira, atraviesa a los enemigos perdiendo
un 20 % con cada uno, resbala por las laderas y revienta contra paredes y árboles. `tajo_giros` es la inclinación de cada golpe. A quien le da el
arma no le da también el tajo. Lo usan el Filo doble y el Filo errante del hacha y la Media luna de la espada. Las estocadas a fondo tienen `destello`.

### Nadar y bucear

En cuanto no haces pie, nadas (`jugador/natacion.gd`). Las armas se guardan solas: en el agua no se pelea.

| Control (en el agua) | Acción |
|---|---|
| Moverse | Nadar. La energía se **recupera** mientras nadas |
| Shift | Nadar deprisa. Es lo único que cansa; si la agotas vas más lento, pero no te hundes |
| C | Sumergirse y bajar |
| Espacio | Arriba: saltar fuera, a un muelle o una roca. Debajo: subir |
| Mirar (buceando) | Vas hacia donde miras |

- **Aire:** 30 segundos (20 si vas deprisa), en burbujas encima del cinturón. A los 10 avisa; sin aire pierdes vida hasta que respires.
- Bajo el agua los enemigos casi no te ven. Ellos no se meten en lo hondo: se quedan en la orilla.
- **Mar adentro** la corriente te devuelve a la costa.
- El mundo dice dónde hay agua con `nivel_agua_en(x, z)`. Todos los números están al principio de `natacion.gd`. En el mundo de prueba,
  el lago del sureste es hondo para probarlo.

### Sigilo

Con **C** te agachas: vas a la mitad de velocidad, casi no haces ruido y te ven desde menos lejos. Correr, saltar, bloquear
o el golpe pesado te ponen de pie; el dash, no.

Es algo secundario, como en Valheim: de pie todo va como siempre y no sale nada en pantalla.

- **Te ven:** los enemigos tienen un cono delante. De pie te descubren en el acto. Agachado tienen que estar más cerca y tardan
  (*sospecha*); aún más de noche o si estás **junto a un arbusto**. Un muro bajo o una roca te tapan.
- **Te oyen** solo de cerca: correr a 5 m, andar a 2,5 m, agachado a medio metro. Entonces sale **?** y van a mirar.
- **Por sorpresa:** el primer golpe a quien no sabe que estás hace x1,5 de pie. Agachado, el crítico del arma x1,25 (el cuchillo,
  más de x4); a los jefes, x1,5 como mucho. Agachado, el clic izquierdo es un **golpe silencioso** propio de cada arma.
- **Los animales** tampoco te ven venir: así se cazan mejor.
- **El ojo** bajo la mira sale solo agachado: cerrado, nadie te nota; amarillo, sospechan; rojo, te han visto. Se quita en
  Ajustes → Pantalla.

Los números están en `jugador/sigilo.gd` (ruido, visibilidad, daño) y en `_percibir()` de `enemigos/enemigo.gd` (lo que tardan en verte).
El ojo es `ui/indicador_sigilo.gd`. Para dar a un arma otro golpe silencioso, cambia `ataque_sigilo` en su `.tres`.

### Ajustes

Los mismos en el menú principal y en la pausa (`ui/panel_ajustes.gd`), por pestañas: **Sonido, Controles, Gráficos, Pantalla y Partida**.
Todo se guarda en `user://ajustes.cfg`.

- **Una opción nueva:** una línea en `LISTA` de `ajustes/opciones.gd`, otra en su pestaña y leerla con `Opciones.valor("clave")`.
- **Una tecla nueva:** una línea en `LISTA` de `ajustes/controles.gd`. En los textos, `Controles.tecla("accion")` da la que tenga puesta cada uno.
- **Un sonido nuevo:** pon en su `bus` `Musica`, `Efectos`, `Ambiente` o `Interfaz` (`default_bus_layout.tres`) y ya obedece al volumen.
  El juego todavía no tiene ninguno.

### Chimalli de Retorno
Se empieza con él y con el hacha. Lleva sus mismos colores; más adelante los dos serán de zonas especiales.

- **Clic izquierdo:** lanzarlo. Si acierta, vuelve a la **mano contraria** y el siguiente sale desde ahí.
- **Cerca / lejos:** de cerca vuelve antes y hace menos daño; de lejos tarda más y hace más (de 3 a 20 m).
- **Fallar:** cae al suelo, espera y vuelve despacio a la misma mano. Acércate y lo recoges al momento.
- **Clic derecho:** rebota en hasta 4 enemigos que tenga a la vista. Se repite cada 5 s: las esperas se ven abajo a la derecha (`ui/espera_golpe.gd`).
- **Bloquear (F):** para el 80 % del daño, pero solo con el escudo en la mano. **F + clic izquierdo:** golpe de umbo, que aleja.
- Un clic con el escudo volviendo se guarda y sale al atraparlo. Cambiar de arma no ahorra la espera.

**Maestría del escudo.** Cada clic tiene sus propios estilos, así que se combinan como quieras:

| Combinación | Nivel | Movimiento |
|---|---|---|
| A la carrera + clic | 10 | **Embestida:** unos 6 m detrás del escudo; aparta a todos y para el 80 % del daño de frente |
| Doble salto + clic | 20 | **Meteoro:** permite saltar otra vez en el aire; con clic flotas y el escudo estalla donde apuntas (4,2 m). Espera 7 s |
| Clic derecho | 25 | **Onda de choque:** estalla donde choca (3,2 m), no se cae y vuelve enseguida. Espera 4 s |
| Clic izquierdo | 25 | **Escudos gemelos:** dos a la vez, con daño fijo y sin espera; busca a un segundo enemigo cerca de la mira |
| Bloqueo + clic derecho | 30 | **Represalia:** guarda hasta 3 golpes bloqueados (una parada los llena) y los devuelve en una onda |
| Tras esquivar + clic | 40 | **Respuesta:** lanzamiento con el daño de lejos aunque el enemigo esté al lado |
| Clic derecho | 50 | **Escudos giratorios:** tres giran a tu alrededor 8 s con daño bajo y continuo. Espera 14 s |
| Clic izquierdo | 50 | **Cuerpo a cuerpo:** tres golpes sin soltarlo; paran la mitad del daño de frente y el tercero desequilibra |

El clic izquierdo nunca tiene espera. Un clic derecho mientras se recarga no hace nada ni corta el combo.

El daño, la espera y el alcance de cada habilidad están en su `DatosAtaque`, dentro de `armas/escudo_retorno.tres`
(`tiro` dice qué hace el escudo y `espera`, cada cuánto se repite). En el apartado
`escudo` (`DatosEscudo`) están las distancias, los rebotes, los giratorios y las cargas de la Represalia. El vuelo está
en `armas/escudo_volador.gd`, los estallidos en `armas/estallido.gd`, los giratorios en `armas/orbita_escudos.gd` y el
cambio de mano en `jugador/lanza_escudo.gd`, que avisa con señales (`acierto`, `fallado`, `atrapado`, `suena`...) para cuando haya sonido.
Otro escudo distinto = otro `.tres` con su `DatosEscudo`; las animaciones de la izquierda se llaman `EscudoI_*`.

### Armas Thule
Se fabrican en el banco. En la arena `mundo/mundo.tscn` (F6) ya las tienes todas en las teclas 3 a 7.

| Arma | Clic izquierdo | Clic derecho | Extra |
|---|---|---|---|
| **Arpón Unaak** | 3 golpes a una mano | Lanzar (mantén para apuntar) · otra vez: un tirón que trae al enemigo | El propulsor cuelga de la cintura |
| **Lanza polar Anguvigaq** | Estocada, golpe ascendente, estocada profunda | Clavado polar | Corriendo: embestida |
| **Cuchillo Pana** | Tajo, reverso, punta de abajo | Picahielo: clava y arranca (dos golpes) | Corriendo: barrido agachado |
| **Arco de tendón** | Disparo rápido (puedes moverte) | Disparo cargado | Flechas infinitas por ahora |
| **Tambor de marco** | Dos pulsos y doble redoble | Retumbo del viento: onda de 360° | Derecho a mitad del combo: Cadencia del espíritu, suelta un espíritu que atraviesa |

- Para mejorar las animaciones a mano: [GUIA_ANIMACIONES.md](GUIA_ANIMACIONES.md).
- `jugador/capa_cuerpo.gd`: las piernas van hacia donde te mueves aunque mires a otro lado, andan por debajo de los
  golpes, y el cuerpo se inclina al arrancar, frenar y girar. También la usan los demás jugadores.
- `armas/estela_arma.gd`: rastro del filo al cortar (`estela` en el `.tres`).
- Las animaciones se hacen a 24 fotogramas en Blender y llegan al juego a 60. El fotograma 1 es el instante 0.
- Cada arma tiene su postura, bloqueo y parada propios (`anim_reposo`, `anim_bloqueo`, `anim_parada` en su `.tres`).
  La postura se mezcla por encima de caminar y correr (`jugador/capa_defensa.gd`). Si existen `<Arma>_Caminar`,
  `<Arma>_Trotar` y `<Arma>_Correr`, se usan ellas: por eso cada arma se lleva a su manera al correr.
- Las animaciones están en `PersonajeT002` (`Lanza_*`, `Cuchillo_*`, `Arpon_*`, `Arco_*`, `Tambor_*`, `Lanzar`, `Tirar`).
  Los huesos `Arma.R` y `Arma.L` llevan el arma dentro de cada puño.
- Cualquier ataque puede disparar algo (`proyectil`), abrir una onda (`onda`), golpear varias veces (`frame_segundo_golpe`, `golpes_extra`),
  soltar varias flechas en abanico (`cuantos_proyectiles`, `abanico`), reventar el suelo (`radio_estallido`), hacer sangrar (`sangra`),
  frenar (`frena`) o curarte (`cura`, `recupera`).
- Los golpes largos cubren desde tu cuerpo hasta la punta: también aciertan a quien tienes pegado.
- La cámara acusa cada golpe según su `hitstop` y el arma levanta polvo si toca el suelo (`armas/polvo.gd`).
- Arpón: `jugador/lanzador.gd` y `armas/cuerda.gd`. Cada enemigo tiene `resistencia_tiron` (0 = llega hasta ti, 1 = no se mueve).
- Al reimportar `PersonajeT002.glb`, deja desactivado *Remove Immutable Tracks*: si no, las manos se quedan con la pose del arma anterior.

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

### Maestría: las armas suben con el uso

Todas las armas suben de nivel, también con flechas y lanzamientos, y todas aprenden movimientos y estilos
(lista completa en [ARMAS.md](ARMAS.md)). Cada golpe a un enemigo suma 1, un crítico
2 y talar o picar 0,25. Cada nivel da +0,4 % de daño, hasta el 100. Los movimientos (cada 10 niveles) y
los estilos (cada 25) se eligen en **Maestrías** (tecla **K**, o el botón de la mochila): el personaje hace el movimiento que elijas, con su daño, ritmo,
alcance y energía comparados con lo que llevas puesto. También se ve lo que aún no tienes. En los mundos de prueba hay ahí un botón para subir 5 niveles.
La ventana es `ui/menu_maestria.gd`; el visor, `ui/visor_movimiento.gd`.

Para dársela a otra arma no hace falta código: en su `.tres`, crea un `Maestria` en el campo `maestria` y
añade `MejoraMaestria`: nivel, nombre, ranura y su `DatosAtaque` (o sus combos, si es un estilo). Las ranuras
son `estilo` (los dos clics a la vez), `ligero` y `pesado` (cada clic por su lado) y las de un solo golpe (`contra` es la de después de una parada). Si el arma no
tenía nada en una ranura, lo primero que aprende ahí se pone solo.
La lógica está en `jugador/dominio.gd` y lo que cuesta subir, en `armas/maestria.gd`.

### Animales

`animales/`: ciervo, guanaco, foca y ave. Son la misma base que los enemigos, pero huyen y sueltan
materiales (`botin` en cada `.tscn`). El cuerpo es provisional; con un modelo propio, pon `escena_modelo`.
Dónde sale cada uno está en `FAUNA`, en `mundo/biomas/biomas_isla.gd`. La dificultad no les afecta.

## Isla con biomas

- `mundo/isla/isla.tscn`: isla de 2,4, 4 o 6 km (pequeña, mediana o grande): pradera inicial, anillo de tier 1, anillo de tier 2 y 2 zonas especiales entre ambos (ver «Tiers y dificultad»). Se juega desde el menú: Nueva partida → Isla con biomas. Si la abres con **F6** usa la partida «Pruebas de la isla», con F2 para saltar al siguiente bioma, F6 para lanzar su evento climático, F7 para ir a la siguiente ruina, F10 para ir al siguiente jefe, F11 para cambiar de tamaño y F4 para empezar otra isla.
- La partida guarda la semilla y lo que cambió (talado, recogido, derrotado, construido). Si cambias el relieve, el reparto o la población de un bioma, las islas ya empezadas también cambian: las construcciones pueden quedar enterradas o flotando.
- `mundo/biomas/visor_mapas.tscn`: mapa visto desde arriba para probar semillas y tamaños (F6; Espacio = otra semilla).
- Los biomas salen de `biomes/biomes_config.json` (ver «Núcleo de biomas»). Solo la pradera inicial tiene ficha propia: `mundo/biomas/datos/pradera.tres`.
- `mundo/biomas/biomas_isla.gd`: adapta esos biomas a la isla. Su tabla `VIDA` pone las plantas, la hierba y los enemigos de cada uno (provisional, con las mallas actuales).
- `mundo/biomas/mapa_biomas.gd`: decide bioma y altura en cada punto. `mundo/isla/terreno_trozos.gd`: crea y borra trozos de 64 m alrededor del jugador en hilos aparte.
- **Vida de cada bioma** (tabla `VIDA`; la pradera, en su `.tres`): `poblacion` (árboles, rocas, arbustos y objetos sueltos, con cantidad por trozo, agrupación y tinte), `hierba`, `flores`, `enemigos` y `enemigos_por_trozo`.
- `mundo/isla/vida_isla.gd`: dibuja la vegetación en lotes y solo convierte en objetos reales los que tienes a menos de 22 m. Enemigos: como mucho 10 a la vez, y duermen a más de 46 m.
- `mundo/isla/hierba_isla.gd`: hierba y flores en celdas de 16 m que se reutilizan al andar.

## El cráter del inicio

Las partidas nuevas de la isla empiezan con el jugador despertando en un cráter, a 30 m de la fogata.
Dura unos 13 segundos y se salta con Espacio. Abriendo `isla.tscn` con F6 se repite con **F1**.

- `mundo/isla/crater.gd`: el meteorito, las rocas, el humo y la escena. Arriba están las tablas que se
  tocan para cambiarla: `FRASES`, `PARPADOS` (cómo se abren los ojos) y `CAMARA`.
- `mundo/biomas/mapa_biomas.gd`: sitio y forma del hoyo (`CRATER`, `CRATER_BORDE`, `CRATER_HONDO`...).
- `modelos_fuente/personaje/despertar.py`: crea la animación «Despertar» en `PersonajeT002.blend`.
  Si cambia su duración, cambia también `DURACION` en `crater.gd`.
- `tools/blender/build_meteorito.py`: crea el meteorito.
- Las islas empezadas antes de que existiera siguen sin cráter (`crater` en los datos del mundo).
- Historia: el personaje cree que algo cayó cerca de él. No debe saber aquí que llegó dentro.

## Núcleo de biomas (Fase 1)

```
biomes/biomes_config.json     todos los valores calibrados
biomes/overrides/             .tres opcionales: mandan sobre el JSON
scripts/world/BiomeData.gd          ficha de un bioma (Resource)
scripts/world/BiomeDatabase.gd      lee el JSON y los .tres, y avisa de los errores
scripts/world/BiomeClassifier.gd    (x, z) -> bioma dominante y hasta 4 pesos de mezcla
scripts/world/BiomeSample.gd        ese resultado
scripts/world/WorldRoot.gd          raíz del mundo grande
scripts/world/BiomeMapPreview.gd    mapa de prueba
scripts/world/ExportBiomesToTres.gd pasa el JSON a .tres
scenes/world/world_root.tscn        F6: mapa (Espacio semilla, R releer JSON, rueda zoom)
shaders/terrain_biome_blend.gdshader     suelo triplanar (Fase 2)
assets/blender_exports/<id>/        ruinas y vestigios (Fase 3): los .glb con el nombre de *_kits se cargan solos
```

**Iterar rápido:** edita el JSON con `world_root.tscn` abierta y pulsa R. Para usar el Inspector, ejecuta
`ExportBiomesToTres.gd` (Archivo → Ejecutar) y edita el `.tres` del bioma.

| Quiero cambiar | Parámetro |
|---|---|
| Cuánto ocupa un bioma | `selection_bias` (más alto = más) |
| Dónde aparece | `temperature_range`, `humidity_range`, `elevation_range`, `continentality_range`, `ruggedness_range` |
| Tamaño de todos los biomas | `world.scale` (la isla usa anillos: `world.tiers`) |
| Anchura de las fronteras | `world.blend_sharpness` (más alto = más estrechas) |
| Cantidad de mar | `world.sea_threshold` |
| Dónde empieza el endgame | `world.cataclysm_distance` y `cataclysm_range` de cada zona |
| Color del suelo y la roca | `ground_color`, `cliff_color` |
| Silueta del terreno | `base_height`, `height_amplitude`, `ridge_strength` |

## Terreno, clima y peligros (Fase 2)

Funciona en la isla. El generador por trozos es `mundo/isla/terreno_trozos.gd` (WorkerThreadPool, 4 niveles de
detalle, colisión HeightMapShape3D cerca del jugador).

- **Relieve** (`mapa_biomas.gd`): terrazas (`terrace_sharpness`), dunas (`relief_noise: dunes`) y cenotes (`karst`). Las terrazas dejan rampas para poder subir.
- **Shader** (`shaders/terrain_biome_blend.gdshader`): color, roca y tipo de superficie (`surface`: soil, sand, snow, cracked) llegan por vértice. Las paredes usan triplanar. Las texturas se crean con `shaders/textures/generar_texturas.gd`.
- **Clima** (`scripts/world/BiomeHazardController.gd`): mezcla los peligros de los biomas cercanos en `HazardState`, avisa y lanza el evento de cada uno, y pone niebla, partículas (`WeatherParticles.gd`) y zonas peligrosas (`BiomeHazardZone.gd`).
- **Clima elegido:** en la pausa, **Ajustes → Partida → Clima**: el de cada bioma, despejado, lluvia, tormenta, ventisca, viento, niebla, arena, ceniza o huracán.
  Vale para toda la partida, se guarda con ella y en compañía lo decide quien la abrió. También en el mundo de prueba. Para añadir otro, una línea en `FORCED_CHOICES`.
- **Jugador** (`jugador/exposicion.gd`): frío, calor y mojado, de 0 a 100. A partir de 50 la estamina se recupera peor; a 100 se pierde vida.

| Peligro | Qué hace | Cómo se combate |
|---|---|---|
| Frío | Más rápido de noche, mojado o en ventisca | Fogata encendida, techo, haber comido |
| Calor | Más rápido corriendo o peleando | Agua, techo, noche |
| Viento | Desvía las flechas | Arpón, tambor o cuerpo a cuerpo |
| Espesura | Frena las flechas a distancia | Acercarse |
| Barro y agua | Frenan, y más con armas pesadas | Arma ligera |
| Polvo, arena, ventisca | Apagan las fogatas sin techo | Construir un techo |
| Gas, géiser, suelo que cede, rayo | Daño dentro del círculo, con aviso | Salir del círculo (el rayo también se esquiva) |
| Niebla | Se ve poco, y los enemigos también te ven menos | |
| Hojarasca | Los enemigos te detectan desde más lejos | |

**Ajustar:** todo el ritmo de frío y calor, `RITMO` en `exposicion.gd`; cada bioma, grupo *Peligros* del JSON
(`cold_rate`, `heat_rate`, `event_interval`, `event_duration`, `event_visibility`, `pocket_damage`...); aspecto del
suelo, parámetros del shader. `closed_armor_heat_multiplier`, `corrosion_multiplier`, `water_level` y `snow_line`
todavía no hacen nada: los dos primeros esperan a que haya armaduras y desgaste.

## Ruinas y vestigios (Fase 3)

84 piezas hechas con Blender: 51 ruinas y 33 vestigios, de la cultura de cada bioma.

```
tools/blender/ruin_kit.py        librería: muros, pirámides, escaleras, postes, vasijas...
tools/blender/biomas/<id>.py     las piezas de cada bioma
tools/blender/build_ruins.py     las genera, guarda los .blend y exporta los .glb
assets/blender_exports/kits.json radio, alto y sitio del vestigio de cada ruina (lo escribe el script)
mundo/isla/ruinas_isla.gd        pone las ruinas cercanas y lleva la cuenta de vestigios
supervivencia/vestigio.gd        la reliquia que se recoge con E
```

Regenerar un bioma (sin nombres, todos):

```
blender -b --factory-startup --python tools/blender/build_ruins.py -- selva_karstica
```

- **Escala y origen:** 1 unidad = 1 metro, origen en la base. En la isla se agrandan 1,4 veces (`ESCALA_RUINAS`), porque el personaje mide 2,5 m.
- **Colisión:** cada ruina lleva una malla `-colonly` sencilla. Las escaleras chocan como rampas, para subir andando.
- **Materiales:** `Ruina_piedra`, `_madera`, `_metal` y `_pulido`; el color va por vértice (atributo `Col`).
- **Retocar a mano:** los .blend están en `modelos_fuente/ruinas/`, fuera del proyecto. El script los vuelve a crear, así que guarda tu versión con otro nombre y expórtala encima del .glb.
- **Reparto** (`mapa_biomas.gd`): como mucho una ruina cada 256 m, en el sitio más llano, y el terreno se allana debajo. `poi_spacing` (más bajo = más ruinas) y `vestige_chance`, en el JSON.
- **Guardianes:** dos enemigos del bioma junto a cada ruina.
- **Vestigios:** el primero de la tundra o del glaciar enseña las recetas Thule; los demás dan sílex y resina. Cuáles has encontrado se guarda en la partida.

## Tiers y dificultad

La isla se reparte en anillos (`mundo/biomas/anillos.gd`): tier 0 en el centro, tier 1 alrededor y tier 2 hasta la
costa. El orden dentro de cada anillo sale de la semilla. Las zonas especiales son manchas entre el tier 1 y el 2.
Fiordos tiene un lago hondo (se cruza nadando) y Archipiélago uno que se vadea, con islas. El clasificador por clima
(`BiomeClassifier`) ya solo lo usa `world_root.tscn`.

**Niveles** (`mundo/isla/dificultad.gd`): dos contadores, no un decimal. 1,0 = 100 %, 0,1 = 10 %, 0,10 = 100 %.

- Matar al jefe de un bioma sube su tier en 0,1.
- El primer jefe de un tier sube los tiers más bajos en 1,0; los siguientes, en 0,1.
- La pradera no cambia nunca. Los especiales suben como el tier 1 y no tienen jefe.

| Quiero cambiar | Dónde (`biomes/biomes_config.json`, `world`) |
|---|---|
| Nivel inicial, vida o ataque de un tier | `tiers` → `level`, `health`, `damage` |
| Tamaño de los anillos | `tiers` → `ring_end` (parte del radio) |
| Añadir un tier 3 | una línea más en `tiers` y `tier: 3` en sus biomas |
| Especiales | `specials` → `level`, `radius`, `after_tier`, `grows_as_tier` |
| Mover un bioma de tier, hacerlo especial, ponerle lago | `tier`, `special`, `lake_radius`, `lake_deep` del bioma |

- **Jefes** (`mundo/isla/jefes_isla.gd`): 16 provisionales, uno por bioma con tier 1 o 2. Esperan siempre más allá del 60 % de su anillo contando desde la pradera (`LEJOS`), casi siempre junto a una ruina. No reaparecen. Vida y daño de base: `VIDA` y `DANO`.
- **Interfaz** (`ajustes/opciones.gd`): la vida y el daño de los enemigos y el panel de dificultad se quitan en Ajustes o en el menú de pausa.
- **Partidas:** si el mapa vuelve a cambiar mucho, sube `VERSION_MAPA` en `guardado.gd`: las partidas anteriores de la isla salen como obsoletas y no se abren (no se borran).

### Absorber a los jefes

Al derrotar a un jefe, su esencia entra en el jugador (`mundo/isla/absorcion.gd`, con las frases del
personaje en `FRASES`) y sube para siempre su vida y su estamina: +15 y +10 el primero de cada tier, +5 y
+4 los demás (`boss_rewards` en `biomes_config.json`). Sube algo menos que la dificultad, a propósito.
No se guarda aparte: sale de la lista de jefes derrotados.

### Culturas: inspiración, no copia

Los objetos de ceremonia de pueblos que existen hoy no se reproducen: formas y nombres son inventados.
Algunos archivos conservan su nombre interno antiguo (`kultrun_frame`, `carved_chemamull`...) para no
romper las partidas, pero el modelo y el nombre en el juego ya son otros.

## Mapa, minimapa y tamaño de la isla

- `ui/mapa_isla.gd`: minimapa bajo la hora (se quita en Ajustes) y mapa grande con **M**, que pausa el juego. Rueda para acercar, arrastrar para mover, y al pasar el ratón dice el bioma. Enseña inicio, jefes, ruinas y jugador; por ahora no hay zonas ocultas.
- La isla se dibuja una vez en segundo plano al empezar (`mundo/biomas/dibujo_mapa.gd`), sin guardar bloques de terreno.
- **Tamaños** (`Isla.TAMANOS`): se eligen en Nueva partida y se guardan con ella. Añadir otro es una línea más. Los anillos, lagos, especiales y la costa crecen con el radio; el relieve y las ruinas no, así que una isla grande tiene más ruinas, no ruinas mayores.
