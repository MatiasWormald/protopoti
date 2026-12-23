class_name BlancoJugador
extends Area3D
## Lo que ven las armas de otro jugador cuando el PvP está activado. Va colgado de su JugadorRemoto, con
## el origen en los pies y los mismos nombres que un enemigo: así cualquier arma le acierta sin saber
## que es una persona. El daño no se cuenta aquí: se le avisa, y él decide si lo esquiva o lo para.

## Del centro del cuerpo a los pies.
const PIES := 1.5

var remoto: JugadorRemoto
## La usa Punteria para saber dónde está el pecho.
var altura_marcador := 3.1
var _expuesto_hasta := 0

var muerto: bool:
	get:
		return remoto.muerto or not Red.pvp()
## Le has parado un golpe: el siguiente es crítico.
var expuesto: bool:
	get:
		return Time.get_ticks_msec() < _expuesto_hasta


func _ready() -> void:
	add_to_group("rivales")
	position.y = -PIES
	monitoring = false
	collision_mask = 0
	var forma := CapsuleShape3D.new()
	forma.radius = 0.45
	forma.height = 2.8
	var colision := CollisionShape3D.new()
	colision.shape = forma
	colision.position.y = 1.4
	add_child(colision)
	activar(Red.pvp())


func activar(si: bool) -> void:
	collision_layer = 1 if si else 0


func exponer(segundos: float) -> void:
	_expuesto_hasta = Time.get_ticks_msec() + roundi(segundos * 1000.0)


func recibir_dano(cantidad: float, fuerza: Vector3, _atacante: Node = null) -> void:
	_expuesto_hasta = 0
	Red.golpear_rival(remoto.peer, cantidad, fuerza)


## El tirón del arpón.
func atraer(impulso: Vector3, duracion: float, aturdido: float, _atacante: Node = null) -> void:
	Red.atraer_rival(remoto.peer, impulso, duracion, aturdido)
