class_name OrbitaEscudos
extends Node3D
## Escudos que giran alrededor de quien los lanza y dañan poco a poco a los que se acercan.
## Con `solo_visual` son los de otro jugador: giran, pero el daño lo cuenta su dueño.

var jugador
var datos: DatosEscudo
var arma: DatosArma
var cuerpo: Node3D
var solo_visual := false

var _t := 0.0
var _queda := INF
var _escudos: Array[Node3D] = []
## Enemigo -> segundos hasta que le puedan volver a dar.
var _espera := {}


static func crear(escena: Node, quien: Node3D, de_que: DatosArma, escala: float, ajeno := false) -> OrbitaEscudos:
	var o := OrbitaEscudos.new()
	o.cuerpo = quien
	o.jugador = null if ajeno else quien
	o.arma = de_que
	o.datos = de_que.escudo
	o.solo_visual = ajeno
	if not ajeno:
		o._queda = o.datos.orbita_duracion
	escena.add_child(o)
	o.global_position = quien.global_position
	for i in o.datos.orbita_escudos:
		var m := de_que.modelo.instantiate() as Node3D
		m.scale = Vector3.ONE * escala * 0.7
		var brazo := Node3D.new()
		brazo.add_child(m)
		o.add_child(brazo)
		o._escudos.append(brazo)
	o._colocar()
	return o


## Se cierra hacia el centro y desaparece.
func terminar() -> void:
	_queda = minf(_queda, 0.25)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(cuerpo) or cuerpo.get("muerto"):
		queue_free()
		return
	_t += delta
	_queda -= delta
	if _queda <= 0.0:
		queue_free()
		return
	if not solo_visual:
		_golpear(delta)


func _process(_delta: float) -> void:
	if is_instance_valid(cuerpo):
		global_position = cuerpo.global_position
		_colocar()


func _colocar() -> void:
	var abierto := clampf(minf(_t, _queda) / 0.25, 0.05, 1.0)
	for i in _escudos.size():
		var a := _t * datos.orbita_velocidad + TAU * i / _escudos.size()
		var hacia := Vector3(cos(a), 0.0, sin(a))
		_escudos[i].position = hacia * datos.orbita_radio * abierto + Vector3.UP * sin(_t * 2.6 + i * 2.1) * 0.12
		# De canto, como una sierra, y algo inclinado hacia fuera.
		var arriba := (Vector3.UP + hacia * 0.35).normalized()
		_escudos[i].basis = Basis(arriba.cross(hacia).normalized().cross(arriba), arriba.cross(hacia).normalized(), arriba) \
			* Basis(Vector3.BACK, _t * 14.0) * Basis.from_scale(Vector3.ONE * abierto)


func _golpear(delta: float) -> void:
	for e in _espera.keys():
		_espera[e] -= delta
		if _espera[e] <= 0.0 or not is_instance_valid(e):
			_espera.erase(e)
	for nodo in get_tree().get_nodes_in_group("enemigos"):
		# A los aturdidos por una parada no los toca: ese crítico es para un golpe de verdad.
		if _espera.has(nodo) or not jugador._objetivo_valido(nodo) or nodo.get("expuesto") == true:
			continue
		var e := nodo as Node3D
		var alto := Punteria.alto(e)
		if e.global_position.distance_to(global_position) > datos.orbita_radio + alto + 1.0:
			continue
		for brazo in _escudos:
			var p := brazo.global_position
			var cerca := Geometry3D.get_closest_point_to_segment(p, e.global_position, e.global_position + Vector3.UP * alto)
			if cerca.distance_to(p) <= datos.radio + alto * 0.12:
				_espera[nodo] = datos.orbita_cada
				var fuera := e.global_position - global_position
				fuera.y = 0.0
				jugador.dominio.ganar(arma, 0.2)
				e.call("recibir_dano", datos.orbita_dano * jugador.dominio.multiplicador(arma), fuera.normalized() * datos.orbita_empuje, jugador)
				break
