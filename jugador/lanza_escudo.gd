class_name LanzaEscudo
extends Node
## Lanza el escudo y lo recoge. Lo crea jugador.gd y solo actúa con armas que tengan `escudo`
## (ver DatosArma y DatosEscudo). El gesto es un ataque normal; al llegar a su GOLPE se llama a
## `soltar`, y su `tiro` (DatosAtaque) dice qué hace el escudo:
##
##   normal   -> más daño cuanto más lejos. Si acierta, vuelve a la otra mano; si falla, cae al suelo.
##   rebotes  -> va saltando entre enemigos.
##   simple   -> daño fijo y vuelve enseguida: lo que sale mientras otra habilidad se recarga.
##   maximo   -> como el normal, pero siempre con el daño de lejos.
##   gemelos  -> uno con cada mano, con daño fijo.
##   onda     -> estalla donde choca y vuelve enseguida.
##   orbita   -> varios giran a tu alrededor; el de la mano queda libre.
##   meteoro  -> baja desde el aire al punto de la mira y estalla.

signal estado_cambiado(en_mano: bool)
signal acierto(enemigo: Node3D, dano: float, lejania: float)
signal atrapado(izquierda: bool)
signal fallado
## Para el sonido, cuando lo haya: "lanzar", "enemigo", "mundo", "rebote", "suelo", "atrapar", "estallido", "orbita".
signal suena(que: StringName)

## Un clic con el escudo fuera se recuerda este tiempo y sale en cuanto vuelve.
const RECORDAR := 0.35
## Cambiar de arma con el escudo fuera no ahorra la espera.
const AL_GUARDAR := 1.5
## Seguro: ningún lanzamiento dura tanto. Si pasa, el escudo vuelve a la mano sin más.
const FUERA_MAX := 8.0
## Hasta dónde llega el meteoro, en horizontal.
const METEORO_LEJOS := 13.0

var jugador
## Mano que lo lleva (o que lo va a recoger).
var izquierda := false
var volando: EscudoVolador
## El segundo escudo, cuando se lanzan dos.
var gemelo: EscudoVolador
var orbita: OrbitaEscudos
## Golpes bloqueados que guarda para la Represalia.
var cargas := 0

var _t_cargas := 0.0
## El segundo escudo mientras está en la otra mano.
var _copia: Node3D
var _lejos := 0.0
var _t_fuera := 0.0
var _recordar := ""
var _t_recordar := 0.0


func _activo() -> bool:
	var a := _arma()
	return a != null and a.escudo != null


func _arma() -> DatosArma:
	return jugador._arma_actual()


## El escudo no está en la mano.
func fuera() -> bool:
	return _activo() and (is_instance_valid(volando) or is_instance_valid(gemelo) or _lejos > 0.0)


## Las animaciones de la izquierda son el espejo: "Escudo_X" -> "EscudoI_X".
func de_mano(clip: String) -> String:
	return clip.replace("Escudo_", "EscudoI_") if izquierda and _activo() else clip


func postura() -> String:
	if not _activo():
		return ""
	return de_mano("Escudo_Espera" if fuera() else String(_arma().anim_reposo))


func lugar() -> Node3D:
	return _puno(izquierda)


func _puno(izq: bool) -> Node3D:
	return jugador.puno_izquierdo if izq else jugador.puno_derecho


func sitio_en_mano() -> Transform3D:
	return _sitio(izquierda)


func _sitio(izq: bool) -> Transform3D:
	return _arma().escudo.transform_izquierda if izq else _arma().transform_en_mano


## ¿Se puede empezar este golpe? Si el escudo está volviendo, el clic se guarda.
func puede(tipo: String) -> bool:
	if fuera():
		recordar(tipo)
		return false
	return true


func recordar(tipo: String) -> void:
	_recordar = tipo
	_t_recordar = RECORDAR


## Empieza el gesto: si van a salir dos, el otro aparece ya en la otra mano.
func al_empezar(atk: DatosAtaque) -> void:
	_quitar_copia()
	if atk.tiro == "gemelos" and _activo() and _puno(not izquierda):
		_copia = _arma().modelo.instantiate()
		_puno(not izquierda).add_child(_copia)
		_copia.transform = _sitio(not izquierda)


func al_terminar() -> void:
	_quitar_copia()


func _quitar_copia() -> void:
	if is_instance_valid(_copia):
		_copia.queue_free()
	_copia = null


func soltar(atk: DatosAtaque) -> void:
	if fuera():
		return
	var d := _arma().escudo
	if atk.tiro == "orbita":
		if is_instance_valid(orbita):
			orbita.terminar()
		orbita = OrbitaEscudos.crear(jugador._escena_actual(), jugador, _arma(), _escala())
		jugador.agregar_trauma(0.2)
		suena.emit(&"orbita")
		return

	var mira: Vector3 = _punto_del_meteoro() if atk.tiro == "meteoro" else Punteria.punto_de_mira(jugador, d.distancia_lejos)
	volando = _nuevo(atk, izquierda, mira)
	volando.acierto.connect(_al_acertar)
	volando.ha_fallado.connect(_al_fallar)
	volando.ha_vuelto.connect(_al_volver)
	if atk.tiro == "gemelos":
		_quitar_copia()
		gemelo = _nuevo(atk, not izquierda, _segundo_objetivo(mira))
		gemelo.acierto.connect(func(e: Node3D, dano: float, t: float) -> void: acierto.emit(e, dano, t))
		gemelo.ha_vuelto.connect(func() -> void:
			gemelo = null
			suena.emit(&"atrapar"))
	if jugador.modelo_arma:
		jugador.modelo_arma.visible = false
	suena.emit(&"lanzar")
	estado_cambiado.emit(false)


func _escala() -> float:
	var m: Node3D = jugador.modelo_arma
	return m.global_basis.get_scale().x if m else 1.0


func _nuevo(atk: DatosAtaque, izq: bool, mira: Vector3) -> EscudoVolador:
	var desde: Vector3 = _puno(izq).global_position
	# Si la mano ha quedado al otro lado de una pared, sale del pecho.
	if not Punteria.rayo(jugador, jugador.global_position, desde).is_empty():
		desde = jugador.global_position
	var hacia := mira - desde
	if atk.tiro != "meteoro" and (hacia.length() < 1.5 or hacia.dot(jugador._adelante_modelo()) < 0.0):
		# Con el enemigo pegado la mano ya está a su lado: sale del pecho y le da de lleno.
		desde = jugador.global_position
		hacia = mira - desde
		if hacia.length() < 0.3 or hacia.dot(jugador._adelante_modelo()) < 0.0:
			hacia = jugador._adelante_modelo()
	var e := EscudoVolador.new()
	e.jugador = jugador
	e.datos = _arma().escudo
	e.arma = _arma()
	e.atk = atk
	e.fuerte = atk.tiro in ["rebotes", "meteoro"]
	e.empuje = atk.empuje
	e.hitstop = atk.hitstop
	e.alcance = hacia.length() + 0.6 if atk.tiro == "meteoro" else e.datos.distancia_lejos
	# Los dos primeros aciertos deciden la mano: por eso se pregunta en cada momento.
	e.mano = (func() -> Vector3: return lugar().global_position) if izq == izquierda and atk.tiro != "gemelos" \
		else (func() -> Vector3: return _puno(izq).global_position)
	jugador._escena_actual().add_child(e)
	e.preparar(_arma().modelo, _escala())
	e.suena.connect(func(que: StringName) -> void: suena.emit(que))
	e.lanzar(desde, hacia)
	return e


## El segundo escudo busca a otro enemigo cerca de la mira; si no hay, van los dos al mismo.
func _segundo_objetivo(mira: Vector3) -> Vector3:
	var mejor := mira
	var mejor_d := 5.0
	for nodo in get_tree().get_nodes_in_group("enemigos"):
		if not jugador._objetivo_valido(nodo):
			continue
		var c := Punteria.centro(nodo)
		var d := c.distance_to(mira)
		if d > 0.6 and d < mejor_d and (c - jugador.global_position).dot(jugador._adelante_modelo()) > 1.0 \
		and Punteria._a_la_vista(jugador, jugador.global_position, nodo):
			mejor = c
			mejor_d = d
	return mejor


## El suelo al que apuntas (o los pies del enemigo fijado), sin pasarse de lejos.
func _punto_del_meteoro() -> Vector3:
	var aqui: Vector3 = jugador.global_position
	var p: Vector3
	if jugador.objetivo_fijado:
		p = jugador.objetivo_fijado.global_position
	else:
		var origen: Vector3 = jugador.brazo_camara.global_position
		var lejos: Vector3 = origen - jugador.pivote_camara.global_basis.z * 40.0
		var golpe := Punteria.rayo(jugador, origen, lejos)
		p = lejos if golpe.is_empty() else golpe.position
	var plano := Vector3(p.x - aqui.x, 0.0, p.z - aqui.z).limit_length(METEORO_LEJOS)
	var sobre := aqui + plano + Vector3.UP
	var suelo := Punteria.rayo(jugador, sobre, sobre + Vector3.DOWN * 80.0)
	return aqui + plano + Vector3.DOWN * 3.0 if suelo.is_empty() else suelo.position


## Un golpe parado con el escudo. La Represalia los devuelve.
func cargar(cuantas: int) -> void:
	if _activo() and jugador.dominio.mezcla(_arma()).ataque_bloqueo_pesado:
		cargas = mini(cargas + cuantas, _arma().escudo.cargas_max)
		_t_cargas = _arma().escudo.cargas_duran


## Las gasta todas y dice cuántas había.
func gastar_cargas() -> int:
	var n := cargas
	cargas = 0
	return n


## Al primer acierto ya se sabe que vuelve a la otra mano.
func _al_acertar(e: Node3D, dano: float, t: float) -> void:
	if not is_instance_valid(volando):
		return
	if volando._tocados.size() == 1 and volando.atk.tiro != "gemelos":
		izquierda = not izquierda
	acierto.emit(e, dano, t)


func _al_fallar() -> void:
	fallado.emit()


func _al_volver() -> void:
	volando = null
	_a_la_mano()
	if jugador.capa_defensa and not jugador.atacando and not jugador.bloqueando and not jugador.esquivando and not jugador.muerto:
		jugador.capa_defensa.reproducir(de_mano("Escudo_Atrapar"), false)
	jugador.agregar_trauma(0.08)
	suena.emit(&"atrapar")
	atrapado.emit(izquierda)


func _a_la_mano() -> void:
	_lejos = 0.0
	var m: Node3D = jugador.modelo_arma
	if m and _activo():
		if m.get_parent() != lugar():
			m.reparent(lugar(), false)
		m.transform = sitio_en_mano()
		m.visible = true
	estado_cambiado.emit(true)


## Al cambiar de arma o morir: deja de volar, pero tarda en estar listo.
func guardar() -> void:
	_recordar = ""
	cargas = 0
	_quitar_copia()
	if is_instance_valid(orbita):
		orbita.terminar()
	if is_instance_valid(gemelo):
		gemelo.queue_free()
	if is_instance_valid(volando):
		volando.queue_free()
		_lejos = AL_GUARDAR
	volando = null
	gemelo = null


## Lo llama jugador.gd al tener el arma nueva en la mano.
func equipar() -> void:
	if _activo() and jugador.modelo_arma:
		jugador.modelo_arma.visible = not fuera()


func _physics_process(delta: float) -> void:
	if cargas > 0:
		_t_cargas -= delta
		if _t_cargas <= 0.0:
			cargas = 0
	_t_fuera = _t_fuera + delta if is_instance_valid(volando) or is_instance_valid(gemelo) else 0.0
	if _t_fuera > FUERA_MAX:
		push_warning("El escudo no volvía: lo devuelvo a la mano")
		for e: Variant in [volando, gemelo]:
			if is_instance_valid(e):
				e.queue_free()
		volando = null
		gemelo = null
		_a_la_mano()
	if _lejos > 0.0:
		_lejos -= delta
		if _lejos <= 0.0 and _activo():
			_a_la_mano()
	if _t_recordar > 0.0:
		_t_recordar -= delta
		if _t_recordar <= 0.0:
			_recordar = ""
		elif _recordar != "" and _activo() and not fuera() and not jugador.atacando:
			var tipo := _recordar
			_recordar = ""
			jugador._solicitar_ataque(tipo)
