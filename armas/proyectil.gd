class_name Proyectil
extends Node3D
## Algo que sale disparado de un arma: la flecha del arco o el espíritu del tambor.
## Lo crea jugador.gd cuando un DatosAtaque tiene `proyectil`. El eje +Y del modelo es la punta.

## Caída (m/s²). 0 = vuela recto.
@export var caida: float = 4.0
## Grosor del golpe: cuánto perdona al pasar cerca de un enemigo.
@export var radio: float = 0.25
## Cuánto lo desvía el viento (0 = nada: espíritus y armas pesadas).
@export var arrastre_viento: float = 1.0
## Atraviesa enemigos en vez de clavarse en el primero.
@export var atraviesa: bool = false
## Distancia del origen a la punta, en metros.
@export var largo_punta: float = 0.5
## Segundos que se queda clavado antes de desaparecer.
@export var tiempo_clavado: float = 5.0

var jugador
## De qué arma salió: es la que gana experiencia aunque ya lleves otra en la mano.
var arma: DatosArma
var dano := 10.0
var empuje := 3.0
## La disparó otro jugador: se ve volar, pero no hace nada.
var solo_visual := false
var hitstop := 0.04
## El golpe del que salió: de ahí vienen el sangrado y el freno.
var ataque: DatosAtaque
var alcance := 40.0

var _vel := Vector3.ZERO
var _recorrido := 0.0
var _tocados: Array = []
var _clavado := false


func lanzar(desde: Vector3, direccion: Vector3, velocidad: float) -> void:
	_vel = direccion.normalized() * velocidad
	global_position = desde
	_orientar()


func _orientar() -> void:
	var y := _vel.normalized()
	var x := y.cross(Vector3.UP)
	x = x.normalized() if x.length() > 0.01 else Vector3.RIGHT
	global_basis = Basis(x, y, x.cross(y))


func _physics_process(delta: float) -> void:

	if _clavado:
		return
	if not is_instance_valid(jugador):
		queue_free()
		return

	_vel += Vector3.DOWN * caida * delta
	var clima := BiomeHazardController.active
	if clima and not atraviesa:
		_vel += clima.wind * arrastre_viento * delta
	var paso := _vel * delta
	var dir := _vel.normalized()
	# El primer tramo sale del arma: así también acierta a un enemigo pegado.
	var desde := global_position if _recorrido == 0.0 else global_position + dir * largo_punta
	var hasta := global_position + dir * largo_punta + paso

	var pared := Punteria.rayo(jugador, desde, hasta)
	var contra_enemigo := not pared.is_empty() and (pared.collider as Node).is_in_group("enemigos")
	if not pared.is_empty():
		hasta = pared.position

	var e := Punteria.enemigo_en(jugador, desde, hasta, radio, _tocados)
	if e == null and contra_enemigo and not pared.collider in _tocados:
		e = pared.collider as Node3D

	if e:
		if solo_visual:
			_tocados.append(e)
		else:
			_golpear(e)
		if not atraviesa:
			_clavar(e, hasta - dir * (largo_punta * 0.6))
			return
	elif not pared.is_empty() and not contra_enemigo:
		if atraviesa:
			_desvanecer()
		else:
			_clavar(null, hasta - dir * (largo_punta * 0.75))
		return

	# La espesura de la selva frena las flechas largas.
	if clima and not atraviesa and _recorrido > 3.0 and randf() < clima.foliage_block_chance * paso.length():
		_clavar(null, global_position)
		return

	global_position += paso
	_orientar()
	_recorrido += paso.length()
	if _recorrido >= alcance:
		_desvanecer()


func _golpear(e: Node3D) -> void:
	_tocados.append(e)
	var total := dano
	var critico: bool = e.get("expuesto") == true
	if arma:
		total *= jugador.dominio.multiplicador(arma)
		if critico:
			total *= arma.multiplicador_critico
		jugador.dominio.ganar(arma, 2.0 if critico else 1.0)
	var fuerza := Vector3(_vel.x, 0.0, _vel.z).normalized() * empuje
	jugador._dar_efectos(e, ataque)
	e.call("recibir_dano", total, fuerza, jugador)
	if critico:
		if jugador.hud:
			jugador.hud.mostrar_golpe("¡CRÍTICO!")
		jugador._feedback("grande")
	else:
		jugador.agregar_trauma(clampf(0.1 + hitstop * 3.0, 0.1, 0.5))
		if hitstop > 0.0:
			jugador._hitstop(hitstop)


func _clavar(e: Node3D, donde: Vector3) -> void:
	_clavado = true
	global_position = donde
	if e:
		reparent(e, true)
	var t := create_tween()
	t.tween_interval(tiempo_clavado)
	t.tween_callback(queue_free)


func _desvanecer() -> void:
	_clavado = true
	var t := create_tween()
	t.tween_property(self, "scale", Vector3.ONE * 0.01, 0.2)
	t.tween_callback(queue_free)
