@tool
class_name Maestria
extends Resource
## Movimientos y estilos que se aprenden usando un arma. Se pone en `maestria` de su DatosArma; sin
## él, el arma sube de nivel y pega más, pero no aprende nada nuevo. La experiencia y lo elegido los lleva jugador/dominio.gd.

const NIVEL_MAX := 100
## Daño extra por nivel: +40 % en el 100.
const DANO_POR_NIVEL := 0.004

@export var desbloqueos: Array[MejoraMaestria] = []


## Golpes que cuesta pasar de un nivel al siguiente.
static func golpes_para(nivel: int) -> float:
	return 6.0 + 1.2 * nivel
