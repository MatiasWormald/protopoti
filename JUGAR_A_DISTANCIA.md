# Jugar a distancia con un amigo

La isla se puede jugar en compañía con hasta 4 jugadores, en cooperativo o con PvP. Para jugar por
internet, lo más fácil es **Radmin VPN** (gratis): hace que los PC se comporten
como si estuvieran en la misma wifi, sin tocar el router.

> Todavía no se ha probado entre dos PC distintos ni por internet.

## 1. Que todos tengan el juego

Todos necesitan **la misma versión del juego**. Cada vez que cambie, hay que
actualizar en todos los PC.

- **Con Godot:** descargar la rama `V1` de GitHub y abrirla con Godot 4.8. Si el
  repositorio es privado, hay que invitar a cada amigo. Los cambios tienen que
  estar subidos a GitHub para que les lleguen.
- **Con el `.exe`:** es lo más cómodo para los amigos, porque no instalan nada.
  Está en la carpeta `Hollow Impact para jugar`, con sus instrucciones. Se puede
  jugar entre alguien con el `.exe` y alguien con Godot si la versión es la misma.

## 2. Conectar los PC

1. Todos instalan Radmin VPN desde su web oficial.
2. Quien abre la partida crea una red, con nombre y contraseña.
3. Los demás se unen a esa red con esos datos.

Si todos están en la misma wifi, este paso no hace falta.

## 3. Jugar

1. **Quien abre:** entra en su isla, pulsa **Esc** y elige **Abrir a otros
   jugadores**. Si Windows pregunta por el cortafuegos, permite el acceso en
   redes privadas y públicas, porque puede tratar la red de Radmin como pública.
2. Pueden salir varias direcciones. Hay que pasar a los demás **la que coincide
   con la que muestra Radmin**, que suele empezar por `26.`
3. **Los demás:** menú principal → **Unirse a una partida**, y escriben su nombre
   y esa dirección.

Conviene que abra la partida quien tenga mejor PC e internet. El mundo se guarda
en su ordenador, así que solo se puede jugar en él cuando esa persona lo abre.

**PvP:** quien abrió la partida puede activarlo y desactivarlo cuando quiera en
**Esc → PvP**. Empieza desactivado. Los nombres salen en rojo cuando está activado.

## Si no conecta

- La partida tiene que estar abierta antes de que los demás se unan.
- Comprobar que todos aparecen conectados en la misma red de Radmin.
- Revisar que la dirección es la de Radmin y no la de la wifi de casa.
- Revisar que el cortafuegos de Windows permite el juego (o Godot, si se juega
  desde ahí) en el PC de quien abre.
- Si avisa de que la versión es distinta, actualizar todos a la misma.

## Sin Radmin

Quien abre puede redirigir el puerto **UDP 24545** del router hacia su PC y pasar
su IP pública. Tailscale también sirve en lugar de Radmin.
