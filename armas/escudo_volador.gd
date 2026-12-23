class_name EscudoVolador
extends Node3D
## El escudo arrojadizo mientras está en el aire. Lo crea LanzaEscudo al soltarlo y desaparece
## cuando llega a la mano. También sirve para dibujar el de otro jugador (`solo_visual`).
##
##   SALIENDO  -> acierta: VOLVIENDO (golpe normal) o REBOTANDO (golpe fuerte)
##             -> falla:   EN_SUELO, y después VOLVIENDO_LENTO
##
## Lo que cambia de una habilidad a otra (daño fijo, estallido...) está en `atk.tiro`: ver LanzaEscudo.

signal acierto(enemigo: Node3D, dano: float, lejania: float)
signal ha_fallado
## Acaba de llegar a la mano (o lo has recogido del suelo).
signal ha_vuelto
## Para el sonido: "enemigo", "mundo", "rebote", "suelo", "estallido".
signal suena(que: StringName)

enum Fase { SALIENDO, REBOTANDO, EN_SUELO, VOLVIENDO, VOLVIENDO_LENTO }

const GRAVEDAD := 24.0
## Un fallo no puede dejarlo cayendo para siempre (precipicios, mar).
const CAIDA_MAX := 1.6
const ALTO_EN_SUELO := 0.12
const PUNTOS_ESTELA := 9
const COLOR_CHISPA := Color(0.75, 1.0, 0.45)
const COLOR_POLVO := Color(0.55, 0.47, 0.36, 0.55)

var jugador
var datos: DatosEscudo
var arma: DatosArma
## El golpe que lo ha lanzado.
var atk: DatosAtaque
## Metros que vuela antes de darse por perdido.
var alcance := 20.0
var fuerte := false
var empuje := 4.0
var hitstop := 0.04
var solo_visual := false
## Mano a la que vuelve: devuelve su posición en cada momento, aunque te muevas.
var mano: Callable

var fase := Fase.SALIENDO
var _dir := Vector3.FORWARD
var _vel := Vector3.ZERO
var _recorrido := 0.0
var _tocados: Array[Node3D] = []
var _objetivo: Node3D
var _t := 0.0
var _posado := false
var _t_suelo := 0.0
var _desde := Vector3.ZERO
var _lado := Vector3.ZERO
var _duracion := 0.3
var _giro := 0.0
var _ritmo := 1.0
var _normal := Vector3.UP
var _modelo: Node3D
var _estela: MeshInstance3D
var _malla_estela := ImmediateMesh.new()
var _puntos: Array[Vector3] = []


func preparar(modelo: PackedScene, escala: float) -> void:
	_modelo = modelo.instantiate() as Node3D
	_modelo.scale = Vector3.ONE * escala
	add_child(_modelo)
	_estela = MeshInstance3D.new()
	_estela.mesh = _malla_estela
	_estela.top_level = true
	_estela.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	_estela.material_override = mat
	add_child(_estela)
	_estela.global_transform = Transform3D.IDENTITY


func lanzar(desde: Vector3, hacia: Vector3) -> void:
	global_position = desde
	_dir = hacia.normalized()
	fase = Fase.SALIENDO
	_inclinar(1.0)


## Metros por segundo a los que va ahora mismo.
func rapidez() -> float:
	return datos.velocidad_fuerte if fuerte else datos.velocidad


func _physics_process(delta: float) -> void:
	if solo_visual or is_queued_for_deletion():
		return
	if not is_instance_valid(jugador):
		queue_free()
		return
	_t += delta
	match fase:
		Fase.SALIENDO:
			_salir(rapidez() * delta)
		Fase.REBOTANDO:
			_rebotar(rapidez() * delta)
		Fase.EN_SUELO:
			_caer(delta)
		Fase.VOLVIENDO, Fase.VOLVIENDO_LENTO:
			_volver()


# =========================================================
# IDA
# =========================================================

func _salir(paso: float) -> void:
	paso = minf(paso, alcance - _recorrido)
	var desde := global_position
	var hasta := desde + _dir * paso
	_recorrido += paso
	var pared := _rayo(desde, hasta)
	if not pared.is_empty():
		hasta = pared.position
	var e := _tocado(desde, hasta, pared)
	if e:
		global_position = hasta
		_golpear(e)
	elif not pared.is_empty():
		global_position = hasta + (pared.normal as Vector3) * 0.25
		suena.emit(&"mundo")
		_chispas(8)
		if not _estallar():
			_fallar(pared.normal)
	else:
		global_position = hasta
		if _recorrido >= alcance - 0.01 and not _estallar():
			_fallar(Vector3.ZERO)


## Onda y meteoro: revientan donde chocan, aunque no haya nadie, y vuelven enseguida.
func _estallar() -> bool:
	if atk.radio_estallido <= 0.0:
		return false
	var meteoro := atk.tiro == "meteoro"
	var cuantos := Estallido.soltar(jugador, arma, global_position, atk.radio_estallido, atk.dano_estallido,
		atk.empuje_estallido, 4.5 if meteoro else 2.0, atk.color_onda)
	_particulas(26 if meteoro else 14, COLOR_POLVO, 0.28 if meteoro else 0.2, 0.7, 6.0 if meteoro else 4.0, 9.0)
	_chispas(18)
	suena.emit(&"estallido")
	if cuantos > 0:
		jugador._hitstop(0.09 if meteoro else 0.06)
	_empezar_vuelta(0.45 if meteoro else 0.3, Fase.VOLVIENDO)
	return true


## Se mira todo el tramo recorrido, no solo el final: así no atraviesa a nadie por ir rápido.
func _tocado(desde: Vector3, hasta: Vector3, pared: Dictionary) -> Node3D:
	var e := Punteria.enemigo_en(jugador, desde, hasta, datos.radio, _tocados)
	if e == null and not pared.is_empty():
		var c := pared.collider as Node3D
		if c.is_in_group("enemigos") and not c in _tocados and jugador._objetivo_valido(c):
			e = c
	return e


## Paredes y suelo; los enemigos a los que ya dio no estorban.
func _rayo(desde: Vector3, hasta: Vector3) -> Dictionary:
	var consulta := PhysicsRayQueryParameters3D.create(desde, hasta)
	var fuera: Array[RID] = [jugador.get_rid()]
	for i in _tocados.size():
		# Sin variable tipada: puede haber muerto y desaparecido durante el vuelo.
		if is_instance_valid(_tocados[i]) and _tocados[i] is CollisionObject3D:
			fuera.append((_tocados[i] as CollisionObject3D).get_rid())
	consulta.exclude = fuera
	return get_world_3d().direct_space_state.intersect_ray(consulta)


func _golpear(e: Node3D) -> void:
	_tocados.append(e)
	# Cuenta la distancia al jugador, no lo que ha volado: así también vale en los rebotes.
	var t := datos.lejania(jugador.global_position.distance_to(e.global_position))
	var critico: bool = e.get("expuesto") == true
	var total: float = atk.dano
	match atk.tiro:
		"normal":
			total = datos.dano(t)
		"maximo":
			total = datos.dano(1.0)
		"rebotes":
			total = datos.dano(t) * datos.multiplicador_dano
	total *= jugador.dominio.multiplicador(arma)
	if critico:
		total *= arma.multiplicador_critico
	jugador.dominio.ganar(arma, 2.0 if critico else 1.0)
	e.call("recibir_dano", total, Vector3(_dir.x, 0.0, _dir.z).normalized() * empuje, jugador)
	if critico:
		if jugador.hud:
			jugador.hud.mostrar_golpe("¡CRÍTICO!")
		jugador._feedback("grande")
	else:
		jugador.agregar_trauma(0.22 if fuerte else 0.15)
		if hitstop > 0.0:
			jugador._hitstop(hitstop)
	_chispas(16)
	suena.emit(&"rebote" if _tocados.size() > 1 else &"enemigo")
	acierto.emit(e, total, t)
	if _estallar():
		return
	if atk.tiro == "rebotes" and _tocados.size() < datos.rebotes_max:
		_objetivo = _siguiente()
		if _objetivo:
			fase = Fase.REBOTANDO
			_t = 0.0
			_ritmo = 1.4
			return
	_empezar_vuelta(minf(datos.vuelta(t), {"rebotes": 0.45, "simple": 0.35, "maximo": 0.35}.get(atk.tiro, INF)), Fase.VOLVIENDO)


# =========================================================
# REBOTES
# =========================================================

## El enemigo más cercano al que se puede llegar sin nada en medio.
func _siguiente() -> Node3D:
	var ultimo: Node3D = _tocados.back()
	if datos.repetir_objetivos:
		_tocados = [ultimo]
	var mejor: Node3D = null
	var mejor_d := datos.radio_rebote
	for nodo in get_tree().get_nodes_in_group("enemigos"):
		if nodo in _tocados or not jugador._objetivo_valido(nodo):
			continue
		var e := nodo as Node3D
		var centro := Punteria.centro(e)
		var d := global_position.distance_to(centro)
		if d >= mejor_d:
			continue
		var choque := _rayo(global_position, centro)
		if choque.is_empty() or (choque.collider as Node).is_in_group("enemigos"):
			mejor = e
			mejor_d = d
	return mejor


func _rebotar(paso: float) -> void:
	if not jugador._objetivo_valido(_objetivo):
		_objetivo = _siguiente()
	if _objetivo == null or _t > 1.5:
		_empezar_vuelta(0.45, Fase.VOLVIENDO)
		return
	var centro := Punteria.centro(_objetivo)
	var falta := centro - global_position
	_dir = falta.normalized()
	var desde := global_position
	var hasta := desde + _dir * minf(paso, falta.length())
	var pared := _rayo(desde, hasta)
	if not pared.is_empty():
		hasta = pared.position
	var e := _tocado(desde, hasta, pared)
	global_position = hasta
	if e:
		_golpear(e)
	elif not pared.is_empty() or falta.length() <= paso:
		_empezar_vuelta(0.45, Fase.VOLVIENDO)


# =========================================================
# FALLO: AL SUELO
# =========================================================

func _fallar(normal: Vector3) -> void:
	ha_fallado.emit()
	# Solo el lanzamiento de siempre y el de los rebotes se caen: los demás ya pegan menos.
	if atk.tiro == "simple" or atk.tiro == "gemelos":
		_empezar_vuelta(0.45 if atk.tiro == "simple" else datos.vuelta(1.0), Fase.VOLVIENDO)
		return
	fase = Fase.EN_SUELO
	_t = 0.0
	_t_suelo = 0.0
	_posado = false
	_vel = _dir * rapidez() * 0.22
	if normal != Vector3.ZERO:
		_vel = _vel.bounce(normal) * 0.7 + normal * 1.5
	_vel.y = minf(_vel.y, 2.5)


func _caer(delta: float) -> void:
	_t_suelo += delta
	if _t_suelo > CAIDA_MAX + 1.0 and not _posado:
		_posar(Vector3.UP)
		return
	# Recogerlo a mano ahorra la espera y la vuelta lenta.
	var hacia: Vector3 = jugador.global_position - global_position
	if (_posado or _t > 0.15) and Vector2(hacia.x, hacia.z).length() < datos.radio_recoger and absf(hacia.y) < 3.0:
		_llegar()
		return
	if _posado:
		_ritmo = move_toward(_ritmo, 0.0, 2.5 * delta)
		if _t >= datos.descanso_suelo:
			_empezar_vuelta(datos.vuelta_lenta, Fase.VOLVIENDO_LENTO)
		return
	_vel.y -= GRAVEDAD * delta
	_ritmo = move_toward(_ritmo, 0.35, 1.2 * delta)
	var paso := _vel * delta
	var choque := _rayo(global_position, global_position + paso + _vel.normalized() * ALTO_EN_SUELO)
	if choque.is_empty():
		global_position += paso
		if _t > CAIDA_MAX:
			_posar(Vector3.UP)
		return
	var n: Vector3 = choque.normal
	global_position = (choque.position as Vector3) + n * ALTO_EN_SUELO
	if n.y > 0.6 and absf(_vel.dot(n)) < 5.5:
		_posar(n)
	else:
		_polvo()
		suena.emit(&"suelo")
		# Un bote corto y pesado.
		_vel = _vel.bounce(n) * 0.32


func _posar(n: Vector3) -> void:
	_posado = true
	_t = 0.0
	_normal = n
	_vel = Vector3.ZERO
	_polvo()
	suena.emit(&"suelo")


# =========================================================
# VUELTA
# =========================================================

func _empezar_vuelta(duracion: float, que: Fase) -> void:
	fase = que
	_t = 0.0
	_duracion = duracion
	_desde = global_position
	_ritmo = 1.2 if que == Fase.VOLVIENDO else 0.6
	# La curva se abre hacia el lado de la mano que lo recoge.
	var recto: Vector3 = mano.call() - _desde
	var medio: Vector3 = (mano.call() as Vector3) - jugador.global_position
	var lado := recto.cross(Vector3.UP).normalized()
	if lado.dot(Vector3(medio.x, 0.0, medio.z)) < 0.0:
		lado = -lado
	_lado = lado * minf(recto.length() * 0.22, 3.0) + Vector3.UP * minf(recto.length() * 0.12, 1.6)


## Curva suave que acaba en la mano, esté donde esté en ese momento.
func _volver() -> void:
	var fin: Vector3 = mano.call()
	var s := clampf(_t / _duracion, 0.0, 1.0)
	if fase == Fase.VOLVIENDO_LENTO:
		s = s * s * (3.0 - 2.0 * s)
	var control := (_desde + fin) * 0.5 + _lado
	var p := _desde.lerp(control, s).lerp(control.lerp(fin, s), s)
	if p.distance_squared_to(global_position) > 0.0001:
		_dir = (p - global_position).normalized()
	global_position = p
	if s >= 1.0:
		_llegar()


func _llegar() -> void:
	set_physics_process(false)
	ha_vuelto.emit()
	queue_free()


# =========================================================
# ASPECTO
# =========================================================

func _process(delta: float) -> void:
	if _modelo == null:
		return
	_giro = fmod(_giro + TAU * (datos.vueltas_por_segundo if datos else 4.0) * _ritmo * (1.5 if fuerte else 1.0) * delta, TAU)
	_inclinar(1.0 - exp(-10.0 * delta))
	_dibujar_estela()


## Vuela tumbado, algo inclinado hacia dentro; en el suelo se acuesta sobre él.
func _inclinar(cuanto: float) -> void:
	var quiero := _normal if fase == Fase.EN_SUELO and _posado else Vector3.UP
	if fase != Fase.EN_SUELO:
		var lado := _dir.cross(Vector3.UP)
		quiero = (Vector3.UP + lado * (0.75 if fuerte else 0.3) - _dir * 0.12).normalized()
	_normal_vista = _normal_vista.slerp(quiero, cuanto).normalized() if _normal_vista.dot(quiero) > -0.95 else quiero
	var x := _normal_vista.cross(Vector3.FORWARD if absf(_normal_vista.z) < 0.9 else Vector3.RIGHT).normalized()
	# La cara delantera del modelo es +Z.
	global_basis = Basis(x, _normal_vista.cross(x), _normal_vista) * Basis(Vector3.BACK, _giro)


var _normal_vista := Vector3.UP


## Cinta de aire que deja al pasar; en el suelo se apaga.
func _dibujar_estela() -> void:
	_malla_estela.clear_surfaces()
	_puntos.push_front(global_position)
	if _puntos.size() > PUNTOS_ESTELA:
		_puntos.pop_back()
	if fase == Fase.EN_SUELO or _puntos.size() < 3 or _puntos[0].distance_to(_puntos.back()) < 0.3:
		return
	_malla_estela.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _puntos.size():
		var k := 1.0 - float(i) / (_puntos.size() - 1)
		var va := (_puntos[maxi(i - 1, 0)] - _puntos[mini(i + 1, _puntos.size() - 1)])
		var ancho := va.cross(_normal_vista).normalized() * 0.42 * k
		_malla_estela.surface_set_color(Color(0.93, 0.92, 0.85, 0.28 * k))
		_malla_estela.surface_add_vertex(_puntos[i] + ancho)
		_malla_estela.surface_set_color(Color(0.93, 0.92, 0.85, 0.28 * k))
		_malla_estela.surface_add_vertex(_puntos[i] - ancho)
	_malla_estela.surface_end()


func _chispas(cuantas: int) -> void:
	_particulas(cuantas, COLOR_CHISPA, 0.045, 0.3, 7.0, 12.0)


func _polvo() -> void:
	_particulas(10, COLOR_POLVO, 0.2, 0.55, 1.6, 1.0)


func _particulas(cuantas: int, color: Color, tam: float, vida: float, fuerza: float, peso: float) -> void:
	var p := CPUParticles3D.new()
	var caja := BoxMesh.new()
	caja.size = Vector3.ONE * tam
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	caja.material = mat
	p.mesh = caja
	p.amount = cuantas
	p.lifetime = vida
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = fuerza * 0.4
	p.initial_velocity_max = fuerza
	p.gravity = Vector3.DOWN * peso
	p.scale_amount_min = 0.5
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(p)
	p.global_position = global_position
	p.emitting = true
	p.finished.connect(p.queue_free)


## Para el escudo de otro jugador: se coloca donde dice su dueño.
func mover_a(donde: Vector3) -> void:
	if global_position.distance_to(donde) > 0.02:
		_dir = (donde - global_position).normalized()
	global_position = donde
