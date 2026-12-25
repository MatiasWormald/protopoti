# Cómo mejorar las animaciones a mano

Todas las animaciones acaban dentro de un solo archivo del juego,
`jugador/modelo/PersonajeT002.glb`. Se editan en la carpeta `BLENDER` (fuera de
este repositorio), en un `.blend` por arma con el personaje vinculado.

| Armas | Dónde |
|---|---|
| Hacha, espada, lanza de sílex, pico, escudo | `BLENDER/Armas basicas/` |
| Lanza polar, cuchillo, arpón, arco, tambor | `BLENDER/Thule-Yupik/` |
| Reposo, caminar, trotar, correr, saltar, rodar, golpeado, morir | `BLENDER/General/Personajes/PersonajeT002.blend` |

## Cada vez que trabajes

1. **Copia de seguridad:** copia el `.blend` en una carpeta `Copias anteriores`.
2. Abre el `.blend` del arma, pulsa en el esqueleto y entra en **modo Pose** (Ctrl+Tab).
3. En el **editor de acciones** (abajo) elige la animación, por ejemplo `Hacha_Golpe1`.
   Pon el final de la línea de tiempo en su último fotograma.
4. Edita, guarda y haz doble clic en `BLENDER/Exportar al juego.bat`.
5. Abre Godot, espera a que importe y pruébala en el mundo de prueba.

Haz **una animación cada vez** y pruébala en el juego antes de pasar a la siguiente.

## Cómo mejorar un golpe

Trabaja de grande a pequeño:

1. **Poses clave.** Un golpe son 4: preparación, impacto, final del recorrido y
   vuelta. Borra las claves que sobren; con 5 a 8 basta y es mucho más fácil de retocar.
2. **Cadera y torso primero**, luego el brazo y al final muñeca y dedos. El peso sale
   de la cadera: si solo se mueve el brazo, el golpe parece flojo.
3. **Tiempos.** Preparación lenta, bajada muy rápida (2 a 4 fotogramas) y una pausa
   corta tras el impacto. Mueve las claves en el tiempo antes de tocar más poses.
4. **Silueta.** Mírala desde atrás y arriba, como la cámara del juego.
5. **Empalmes.** Empieza cada golpe del combo cerca de donde acaba el anterior.

Al girar huesos, pulsa **I** sobre los que hayas cambiado para guardar la clave.
El hueso `Arma.R` inclina el arma dentro del puño.

## Marcas GOLPE y FIN

Todos los golpes llevan marcas:

- **GOLPE**: el fotograma en que hace daño. **GOLPE 2**, **GOLPE 3**...: los siguientes, si los hay.
- **ENCADENA**: desde aquí ya puede salir el siguiente golpe.
- **FIN**: cuándo termina el ataque. Lo que haya después no se ve.

Si cambias el momento del impacto, mueve la marca: al exportar se corrige sola en el
`.tres` del arma. Para estos datos manda Blender, así que no los cambies en Godot.

El juego acelera o frena cada golpe con `velocidad` en el `.tres`, por eso puede verse
a otro ritmo que en Blender.

## Qué no cambiar

- El nombre de las animaciones, los huesos y las piezas.
- El sitio y el nombre de `PersonajeT002.blend`: las armas lo leen de ahí.
- No muevas al personaje por el suelo: el avance del golpe es `avance` en el `.tres`.

En `Armas basicas` el modelo del arma es solo una referencia: cambiarlo ahí no cambia
el del juego.

## Cómo están hechas

Se crearon por poses con los scripts de `modelos_fuente/personaje/` (fuera del repositorio):

- `animar_personaje.py`: los movimientos. `animar_hacha.py`: los 21 golpes, la guardia y la parada.
- `animar_armas.py` y `poses_<arma>.py`: las demás armas. `vocabulario.py`: los cuerpos que se repiten (cargar, golpear, clavar) y los pasos.
- `animar_escudo.py`: todo lo del escudo. Se hace con la derecha y saca solo el espejo de la izquierda.
- `animador.py`: la herramienta. Reparte el movimiento (cadera, pecho, brazo, arma), clava los pies,
  dobla codos y rodillas y pone el filo por delante al cortar.

Cada golpe es una lista de poses con su fotograma: carga, latigazo, seguimiento que se pasa un poco y
vuelta lenta. **Para ajustar un golpe, dime qué cambiar** o edítalo en Blender como siempre.
Si lo editas a mano, no vuelvas a pasar el script: lo perderías. Llevan bastantes claves, porque
el movimiento es rico; para rehacer uno, borra las intermedias y quédate con las poses principales.

Lo que las hace cómodas de ver:

- **Esfuerzo:** antes de pegar, la cadera baja y el pecho se retuerce mucho; al pegar, el peso pasa a la pierna de delante y se levanta el talón de atrás.
- El impacto llega pronto (0,2 a 0,4 s en los golpes ligeros) y casi todo el tiempo va en el seguimiento.
- La cadera se mueve antes que el brazo, y la cabeza sigue mirando al frente.
- El final de un golpe es el principio del siguiente.
- Los pasos avanzan justo lo que avanza el personaje. Si cambias la zancada de `Caminar`, `Trotar` o
  `Correr`, cambia también `PASOS` en `jugador/capa_cuerpo.gd`, o los pies patinarán.

En el `.tres`, `frame_avance` dice cuándo empieza el empujón del golpe (que coincida con el paso) y
`cuerpo_entero` deja las piernas de la animación aunque te muevas (giros y saltos).

## Lista de animaciones

- **Personaje:** `AFK`, `Idle`, `Caminar`, `Trotar`, `Correr`, `Salto`, `Caer`, `Aterrizar`, `Rodar`, `Dash_Adelante`, `Dash_Atras`,
  `Dash_Izquierda`, `Dash_Derecha`, `Agachado`, `Agachado_Andar`, `Agacharse`, `Levantarse`, `Nadar`, `Nadar_Quieto`, `Bucear`, `Bucear_Quieto`,
  `Golpeado`, `Morir`, `Despertar`.
  Agachado, las piernas son estas y los brazos, los de la postura de cada arma.
- Todas las armas tienen además `Sigilo`: el golpe silencioso.

Todas tienen `Reposo`, `Caminar`, `Trotar`, `Correr`, `Bloqueo` y `Parada` (el hacha usa los pasos del personaje).

- **Hacha:** `Golpe1-3`, `Pesado1-2`, `Carrera`, `Aire`, `Remate`. Maestría:
  `Rompesuelos`, `SaltoPartidor`, `DobleGiro`, `Filo1-2` (Filo doble), `Errante1-4`, `ErrantePesado`, `Vendaval1-3`,
  `VendavalPesado`, `Verdugo1-2`, `VerdugoPesado`. Defensa: `Bloqueo`, `Parada`, `Mango` y `Enganche` (F + clic).
- **Espada:** `Golpe1-4`, `Pesado1-2`, `Carrera`, `Aire`, `Remate`, `Pomo`, `Barrido`, `Contra`, `PasoFugaz`, `MediaLuna`, `Tormenta`, `Danza1-3`, `Duelo1-2`, `DueloPesado`.
- **LanzaSilex:** `Golpe1-3`, `Pesado`, `Carrera`, `Aire`, `Remate`, `Asta`, `Zancadilla`, `Pertiga`, `Retirada`, `Rafaga`, `Lluvia`, `Molinete1-3`, `Falange1-2`, `FalangePesado`.
- **Pico:** `Golpe1-2`, `Pesado`, `Carrera`, `Aire`, `Remate`, `Mango`, `Gancho`, `Sismo`, `Vagoneta`, `Derrumbe`, `Veta`, `Cantero1-3`, `CanteroPesado`, `Terremoto1-2`, `TerremotoPesado`.
- **Lanza** (polar): `Golpe1-3`, `Pesado`, `Carrera`, `Aire`, `Asta`, `Barrido`, `Empalar`, `Contra`, `Rompehielos`, `Hundir`, `Muro1-2`, `MuroPesado`, `Ventisca1-2`, `VentiscaPesado`.
- **Arpon:** `Golpe1-3`, `Carrera`, `Aire`, `Asta`, `Enganche`, `Deslizar`, `Retirada`, `Contra`, `Picado`, `Caza1-3`, `Marea1-3`; y `Lanzar`, `Tirar`, `Arpon_Apuntar`, `Arpon_Espera`. En su `.blend` hay dos colecciones: «en la mano» y «al lanzar».
- **Cuchillo:** `Golpe1-3`, `Pesado`, `Esquiva` (a la carrera), `Aire`, `Finta`, `Tendon`, `Sombra`, `Torbellino`, `Contra`, `Sangrar`, `Rafaga1-3`, `RafagaPesado`, `Acecho1-2`, `AcechoPesado`.
- **Arco:** `Rapido`, `Cargado`, `Culatazo`, `SaltoAtras`, `Aire`, `Carrera`, `Esquiva`, `Pesada`, `Abanico`, `AbanicoPesado`, `Rafaga`.
- **Tambor:** `Golpe1-3`, `Pesado`, `Canal`, `Marco`, `Calma`, `Marcha`, `Trueno`, `Eco`, `Latido`, `Ritmo1-4`, `RitmoPesado`, `Llamada1-2`, `LlamadaPesado`.
- **Escudo** (mano derecha) y **EscudoI** (izquierda): `Lanzar`, `Pesado`, `Atrapar`, `Espera`, `Reposo`,
  `Bloqueo`, `Parada`, `Empujon` y `Represalia` (F + clic), `Embestida`, `Meteoro`, `Onda`, `Orbita`, `Gemelos`,
  `Melee1-3`, `Respuesta`. Si retocas una, haz lo mismo en la otra mano. En las que lanzan, GOLPE es cuando
  sale de la mano (cuenta la marca de la derecha). El escudo de la izquierda está oculto: actívalo con el icono del ojo.
