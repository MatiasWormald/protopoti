# Cómo mejorar las animaciones a mano

Todas las animaciones acaban dentro de un solo archivo del juego,
`jugador/modelo/PersonajeT002.glb`. Se editan en la carpeta `BLENDER` (fuera de
este repositorio), en un `.blend` por arma con el personaje vinculado.

| Armas | Dónde |
|---|---|
| Hacha, espada, lanza de sílex, pico, escudo | `BLENDER/Armas basicas/` |
| Lanza polar, cuchillo, arpón, arco, tambor | `BLENDER/Thule-Yupik/` |
| Caminar, correr, salto, reposo general | `BLENDER/General/Personajes/PersonajeT002.blend` |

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

Las armas básicas llevan marcas en cada golpe:

- **GOLPE**: el fotograma en que hace daño. **GOLPE 2**: el segundo impacto, si lo hay.
- **FIN**: cuándo termina el ataque. Lo que haya después no se ve.

Si cambias el momento del impacto, mueve la marca: al exportar se corrige sola en el
`.tres` del arma. Para estos datos manda Blender, así que no los cambies en Godot.
Las armas Thule no tienen marcas: ahí se cambian `frame_golpe` y `frame_fin` en el `.tres`.
Si las añades con esos nombres exactos, también funcionan.

El juego acelera o frena cada golpe con `velocidad` en el `.tres`, por eso puede verse
a otro ritmo que en Blender.

## Qué no cambiar

- El nombre de las animaciones, los huesos y las piezas.
- El sitio y el nombre de `PersonajeT002.blend`: las armas lo leen de ahí.
- No muevas al personaje por el suelo: el avance del golpe es `avance` en el `.tres`.

En `Armas basicas` el modelo del arma es solo una referencia: cambiarlo ahí no cambia
el del juego.

## Lista de animaciones

Las de las armas básicas empiezan siendo copias de las tres antiguas.

- **Hacha:** `Golpe1-3`, `Pesado1-2`, `Carrera`, `Aire`, `Remate`. Maestría:
  `Rompesuelos`, `SaltoPartidor`, `DobleGiro`, `TajoLargo`, `Vendaval1-3`,
  `VendavalPesado`, `Verdugo1-2`, `VerdugoPesado`.
- **Espada:** `Golpe1-4`, `Pesado1-2`, `Carrera`, `Aire`, `Remate`.
- **LanzaSilex:** `Golpe1-3`, `Pesado`, `Carrera`, `Aire`, `Remate`.
- **Pico:** `Golpe1-2`, `Pesado`, `Carrera`, `Aire`, `Remate`.
- **Escudo** (mano derecha) y **EscudoI** (izquierda): `Lanzar`, `Pesado`, `Atrapar`, `Espera`, `Reposo`,
  `Bloqueo`, `Parada`. Si retocas una, haz lo mismo en la otra mano. En `Lanzar` y `Pesado`, GOLPE es cuando
  sale de la mano (cuenta la marca de la derecha). El escudo de la izquierda está oculto: actívalo con el icono del ojo.
