class_name Lanzador
extends Node
## Lanza el arma de la mano atada a una cuerda (arpón) y trae al enemigo de un tirón.
##
##   Clic derecho            -> lanzar (si lo mantienes, apuntas; sale al soltar el botón)
##   Clic derecho otra vez   -> un solo tirón: el enemigo sale volando hacia ti
##   Clic izquierdo          -> recupera el arpón al instante y ataca (lo pide jugador.gd)
##
## Lo crea jugador.gd. Solo actúa con armas que tengan `lanzable` activado (ver DatosArma).

enum Fase { EN_MANO, LANZANDO, VOLANDO, CLAVADO, TIRANDO, VOLVIENDO }

const ANIM_LANZAR := "Lanzar"
const ANIM_TIRAR := "Tirar"
const ANIM_APUNTAR := "Arpon_Apuntar"
## Con el arpón fuera: la cuerda en la izquierda y el propulsor en la derecha.
const ANIM_ESPERA := "Arpon_Espera"
## Segundos de la animación en los que el arpón sale de la mano / se da el tirón.
const T_SOLTAR := 0.13
## Pose de apuntado: si sigues con el botón pulsado, el gesto se detiene aquí.
const T_APUNTAR := 0.08
const T_TIRON := 0.12
## Cuánto dura cada gesto (después se recupera el control normal).
const T_FIN_LANZAR := 0.48
const T_FIN_TIRAR := 0.48
## Un clic adelantado se recuerda este tiempo.
const T_RECORDAR := 0.35
## Altura del centro del jugador sobre el suelo (su origen está en el pecho).
const ALTURA_CENTRO := 1.5

var jugador  # jugador.gd (no tiene class_name, por eso va sin tipo)
var fase := Fase.EN_MANO
## Enemigo enganchado (solo vale si _enganchado).
var objetivo: Node3D

var _enganchado := false
var _clip := ""
var _t := 0.0
var _t_clip := 0.0
var _recordar := 0.0
var _tiron_dado := false
var _t_llegada := 0.0

var _proyectil: Node3D
var _cuerda: CuerdaDibujada
var _pos := Vector3.ZERO
var _dir := Vector3.FORWARD
var _escala := 1.0
var _recorrido := 0.0
var _punto_local := Vector3.ZERO
var _dir_local := Vector3.FORWARD
var _tween_giro: Tween
var _apuntando := false
## Este lanzamiento pasó por la pose de apuntado (botón mantenido).
var _ha_apuntado := false
var _propulsor: Node3D

# Forma de la cuerda (se acerca poco a poco a la de cada fase).
var _comba := 0.0
var _onda := 0.0
var _vibracion := 0.0
var _t_cuerda := 0.0


func _ready() -> void:
	_cuerda = CuerdaDibujada.new()
	add_child(_cuerda)
	_cuerda.ocultar()


func _exit_tree() -> void:
	if is_instance_valid(_proyectil):
		_proyectil.queue_free()


# =========================================================
# LO QUE USA EL JUGADOR
# =========================================================

## El arpón no está en la mano.
func fuera() -> bool:
	return fase in [Fase.VOLANDO, Fase.CLAVADO, Fase.TIRANDO, Fase.VOLVIENDO]


## Está sonando la animación de lanzar o de tirar.
func animando() -> bool:
	return _clip != ""


func clip() -> String:
	return _clip


## Postura del cuerpo mientras el arpón no está en la mano ("" = la normal del arma).
func postura() -> String:
	if fase == Fase.LANZANDO and _ha_apuntado:
		return ANIM_APUNTAR
	return ANIM_ESPERA if fuera() and fase != Fase.VOLVIENDO else ""


## Lo llama jugador.gd al cambiar de arma: cuelga el propulsor de la cintura.
func equipar(arma: DatosArma) -> void:
	_propulsor = null
	if arma.modelo_propulsor and jugador.cintura:
		_propulsor = arma.modelo_propulsor.instantiate()
		jugador.cintura.add_child(_propulsor)
		_propulsor.transform = arma.transform_propulsor_cintura


func _propulsor_en_mano(si: bool) -> void:
	if not is_instance_valid(_propulsor):
		return
	var sitio: Node3D = jugador.puno_derecho if si else jugador.cintura
	if _propulsor.get_parent() != sitio:
		_propulsor.reparent(sitio, false)
	_propulsor.transform = _arma().transform_propulsor if si else _arma().transform_propulsor_cintura


func clic_derecho() -> void:
	_recordar = T_RECORDAR
	_atender_clic()


## Corta el gesto si todavía no hizo efecto (al esquivar o recibir un golpe).
func interrumpir() -> void:
	_recordar = 0.0
	if fase == Fase.LANZANDO:
		_a_la_mano()
	elif fase == Fase.TIRANDO and not _tiron_dado:
		fase = Fase.CLAVADO
	_cortar_clip()


## El arpón vuelve a la mano sin esperar (atacar, bloquear, cambiar de arma, morir).
func recuperar_ya() -> void:
	_recordar = 0.0
	_cortar_clip()
	if fase != Fase.EN_MANO:
		_a_la_mano()


# =========================================================
# CICLO
# =========================================================

func _physics_process(delta: float) -> void:

	_t += delta

	if _recordar > 0.0:
		_recordar -= delta
		_atender_clic()

	if _clip != "" and not _apuntando:
		_t_clip += delta
		if _t_clip >= (T_FIN_LANZAR if _clip == ANIM_LANZAR else T_FIN_TIRAR):
			_clip = ""

	match fase:
		Fase.LANZANDO:
			_apuntar()
			if _t >= T_SOLTAR:
				_soltar()
		Fase.VOLANDO:
			_volar(delta)
		Fase.CLAVADO:
			_seguir_objetivo()
			if fase == Fase.CLAVADO and _mano().distance_to(_pos) > _arma().alcance_lanzamiento * 1.4:
				_avisar("La cuerda no da más")
				_volver()
		Fase.TIRANDO:
			_seguir_objetivo()
			if fase == Fase.TIRANDO:
				if not _tiron_dado and _t >= T_TIRON:
					_dar_tiron()
				elif _tiron_dado and _t >= _t_llegada:
					_volver()
		Fase.VOLVIENDO:
			_regresar(delta)


func _process(delta: float) -> void:

	if not fuera() or not is_instance_valid(_proyectil):
		return

	_colocar_proyectil()

	var comba := 0.0
	match fase:
		Fase.VOLANDO:
			comba = 0.1
			_onda = move_toward(_onda, 0.04, delta * 0.5)
		Fase.CLAVADO:
			comba = clampf(_mano().distance_to(_pos) * 0.05, 0.1, 0.45)
			_onda = move_toward(_onda, 0.0, delta * 0.8)
		Fase.TIRANDO:
			_onda = 0.0
		Fase.VOLVIENDO:
			comba = 0.3
	_comba = lerpf(_comba, comba, 1.0 - exp(-14.0 * delta))
	_vibracion = move_toward(_vibracion, 0.0, delta * 0.2)
	_t_cuerda += delta

	var atadura: Vector3 = _proyectil.global_transform * _arma().atadura_cuerda
	_cuerda.dibujar(_origen_cuerda(), atadura, _comba, _onda, _vibracion, _t_cuerda)


# =========================================================
# LANZAR
# =========================================================

func _atender_clic() -> void:

	match fase:
		Fase.EN_MANO:
			if _clip == "" and _puede_actuar():
				_recordar = 0.0
				_empezar_lanzamiento()
		Fase.CLAVADO:
			if _puede_actuar():
				_recordar = 0.0
				_empezar_tiron()


func _puede_actuar() -> bool:

	if _arma() == null or not _arma().lanzable or jugador.estamina <= 0.0:
		return false
	if jugador.muerto or jugador.esquivando or jugador.bloqueando or jugador.aturdido > 0.0:
		return false

	# Encadenar tras un golpe: solo cuando ya ha cortado.
	if jugador.atacando:
		if not jugador.ventana_cerrada:
			return false
		jugador._terminar_ataque()
	return true


func _empezar_lanzamiento() -> void:

	jugador._gastar_estamina(_arma().estamina_lanzar)
	fase = Fase.LANZANDO
	_t = 0.0
	_animar(ANIM_LANZAR)
	_encarar(_punto_de_mira())

	_ha_apuntado = false
	# El arpón gira y queda apoyado en el propulsor, apuntando hacia delante.
	_propulsor_en_mano(true)
	var m: Node3D = jugador.modelo_arma
	if m:
		_tween_giro = m.create_tween()
		_tween_giro.tween_method(_girar_en_mano.bind(m), 0.0, 1.0, 0.1)


func _girar_en_mano(t: float, m: Node3D) -> void:
	m.transform = _arma().transform_en_mano.interpolate_with(_arma().transform_al_lanzar, t)


## Con el botón pulsado el gesto se queda en la pose de apuntado; al soltarlo, sigue.
func _apuntar() -> void:
	var pulsado := InputMap.has_action("heavy_attack") and Input.is_action_pressed("heavy_attack")
	if pulsado and _t >= T_APUNTAR:
		if not _apuntando:
			_apuntando = true
			_ha_apuntado = true
			if jugador.capa_defensa:
				jugador.capa_defensa.detener()
			_clip = ANIM_APUNTAR
		_t = T_APUNTAR
		_encarar(_punto_de_mira())
	elif _apuntando:
		_apuntando = false
		_clip = ANIM_LANZAR
		_t_clip = T_APUNTAR
		if jugador.capa_defensa:
			jugador.capa_defensa.reproducir(ANIM_LANZAR, false, "", T_APUNTAR)


func _soltar() -> void:

	var m: Node3D = jugador.modelo_arma
	_pos = m.global_position if m else _mano()
	_escala = m.global_basis.get_scale().x if m else 0.7
	# Se apunta al soltar, no al hacer clic: puedes corregir durante el gesto.
	var hacia := _punto_de_mira() - _pos
	_dir = hacia.normalized() if hacia.length() > 1.5 else jugador._adelante_modelo()

	_proyectil = _arma().modelo.instantiate()
	jugador._escena_actual().add_child(_proyectil)
	# La cuerda enrollada se ha desenrollado.
	var rollo := _proyectil.find_child("*Cuerda*", true, false) as Node3D
	if rollo:
		rollo.visible = false
	if m:
		m.visible = false

	fase = Fase.VOLANDO
	_enganchado = false
	_t = 0.0
	_recorrido = 0.0
	_comba = 0.0
	_onda = 0.22
	_vibracion = 0.0
	_colocar_proyectil()


func _volar(delta: float) -> void:

	var arma := _arma()
	var paso := arma.velocidad_lanzamiento * delta
	# La primera vez se comprueba desde la mano, por si el enemigo está pegado.
	var desde := _pos if _recorrido == 0.0 else _punta()
	var hasta := _punta() + _dir * paso
	_recorrido += paso
	_pos += _dir * paso

	var pared := Punteria.rayo(jugador, desde, hasta)
	if not pared.is_empty():
		hasta = pared.position

	var enemigo := Punteria.enemigo_en(jugador, desde, hasta)
	if enemigo == null and not pared.is_empty() and (pared.collider as Node).is_in_group("enemigos"):
		enemigo = pared.collider as Node3D

	if enemigo:
		_clavar_en(enemigo, hasta)
	elif not pared.is_empty():
		# Clavado en el suelo, un árbol o una pared: el tirón lo devuelve.
		_pos = hasta + _dir * 0.15 - _dir * _largo_punta()
		fase = Fase.CLAVADO
		jugador.agregar_trauma(0.12)
	elif _recorrido >= arma.alcance_lanzamiento:
		_volver()


func _clavar_en(e: Node3D, cerca: Vector3) -> void:

	objetivo = e
	_enganchado = true
	fase = Fase.CLAVADO

	# La punta queda dentro del cuerpo, a la altura a la que ha llegado.
	var alto := Punteria.alto(e)
	var punto := e.global_position
	punto.y = clampf(cerca.y, e.global_position.y + alto * 0.35, e.global_position.y + alto * 0.8)
	_punto_local = e.global_transform.affine_inverse() * (punto + _dir * 0.1)
	_dir_local = (e.global_basis.inverse() * _dir).normalized()
	_vibracion = 0.05

	var empuje := Vector3(_dir.x, 0.0, _dir.z).normalized() * 1.5
	var dano: float = _arma().dano_lanzamiento * jugador.dominio.multiplicador(_arma())
	jugador.dominio.ganar(_arma(), 1.0)
	e.call("recibir_dano", dano, empuje, jugador)
	jugador._feedback("medio")

	_seguir_objetivo()
	if fase == Fase.CLAVADO:
		_avisar("¡Enganchado!  Clic derecho: tirón")


func _seguir_objetivo() -> void:
	if not _enganchado:
		return
	if not jugador._objetivo_valido(objetivo):
		_volver()
		return
	_dir = (objetivo.global_basis * _dir_local).normalized()
	_pos = objetivo.global_transform * _punto_local - _dir * _largo_punta()


# =========================================================
# TIRÓN
# =========================================================

func _empezar_tiron() -> void:
	jugador._gastar_estamina(_arma().estamina_tiron)
	fase = Fase.TIRANDO
	_t = 0.0
	_tiron_dado = false
	# Las dos manos a la cuerda: el propulsor vuelve a la cintura.
	_propulsor_en_mano(false)
	_animar(ANIM_TIRAR)
	_encarar(_pos)


func _dar_tiron() -> void:

	_tiron_dado = true
	_comba = 0.0
	_vibracion = 0.09
	_t_llegada = _t

	if not _enganchado:
		jugador.agregar_trauma(0.12)
		return

	# Parábola: cae justo delante de ti, a distancia de golpe.
	var pies: Vector3 = jugador.global_position + Vector3.DOWN * ALTURA_CENTRO
	var hacia := pies - objetivo.global_position
	var plano := Vector3(hacia.x, 0.0, hacia.z)
	var llegada := 1.3 + Punteria.alto(objetivo) * 0.3
	var resistencia := Punteria.numero(objetivo, "resistencia_tiron", 0.0)
	var avance := maxf(plano.length() - llegada, 0.0) * (1.0 - resistencia)
	var duracion := clampf(avance / _arma().velocidad_tiron, 0.38, 0.8)
	var g := Punteria.numero(objetivo, "gravedad", 9.8)
	var sube := clampf(hacia.y * (1.0 - resistencia) / duracion + 0.5 * g * duracion, 1.2, 12.0)
	var impulso := plano.normalized() * avance / duracion + Vector3.UP * sube

	if objetivo.has_method("atraer"):
		objetivo.call("atraer", impulso, duracion, _arma().aturdimiento_tiron, jugador)
		# Al girarse hacia ti, el arpón debe seguir clavado por el lado del que tiras.
		_dir_local = (objetivo.global_basis.inverse() * -hacia.normalized()).normalized()
	else:
		objetivo.call("recibir_dano", 0.0, impulso, jugador)

	_t_llegada = _t + duracion
	jugador.agregar_trauma(0.4)
	jugador._hitstop(0.05)
	_avisar("¡Tirón!")


# =========================================================
# VOLVER A LA MANO
# =========================================================

func _volver() -> void:
	_enganchado = false
	fase = Fase.VOLVIENDO
	_t = 0.0


func _regresar(delta: float) -> void:
	var mano := _mano()
	# La punta va hacia fuera: la cuerda tira del arpón de vuelta.
	var lejos := _pos - mano
	if lejos.length() > 0.3:
		_dir = _dir.lerp(lejos.normalized(), minf(12.0 * delta, 1.0)).normalized()
	_pos = _pos.move_toward(mano, _arma().velocidad_lanzamiento * delta)
	if _pos.distance_to(mano) < 0.25 or _t > 1.5:
		_a_la_mano()


func _a_la_mano() -> void:
	fase = Fase.EN_MANO
	_apuntando = false
	_propulsor_en_mano(false)
	_enganchado = false
	if _tween_giro:
		_tween_giro.kill()
	if is_instance_valid(_proyectil):
		_proyectil.queue_free()
	_proyectil = null
	_cuerda.ocultar()
	var m: Node3D = jugador.modelo_arma
	if m:
		m.visible = true
		m.transform = _arma().transform_en_mano


# =========================================================
# UTILIDADES
# =========================================================

func _arma() -> DatosArma:
	return jugador._arma_actual()


func _mano() -> Vector3:
	return jugador.puno_derecho.global_position if jugador.puno_derecho else jugador.global_position


## La cuerda la lleva la izquierda; en el tirón, la mano que va delante es la derecha.
func _origen_cuerda() -> Vector3:
	if fase == Fase.TIRANDO or jugador.puno_izquierdo == null:
		return _mano()
	return jugador.puno_izquierdo.global_position


func _largo_punta() -> float:
	return _arma().largo_punta * _escala


func _punta() -> Vector3:
	return _pos + _dir * _largo_punta()


func _avisar(texto: String) -> void:
	if jugador.hud:
		jugador.hud.mostrar_golpe(texto)


func _colocar_proyectil() -> void:
	# El eje +Y del modelo es la punta.
	var x := _dir.cross(Vector3.UP)
	x = x.normalized() if x.length() > 0.01 else Vector3.RIGHT
	var base := Basis(x, _dir, x.cross(_dir)).scaled(Vector3.ONE * _escala)
	_proyectil.global_transform = Transform3D(base, _pos)


func _animar(nombre: String) -> void:
	_clip = nombre
	_t_clip = 0.0
	jugador.afk_reproduciendo = false
	jugador.tiempo_quieto = 0.0
	jugador.animacion_actual = ""
	if jugador.capa_defensa:
		jugador.capa_defensa.reproducir(nombre, false)


func _cortar_clip() -> void:
	_apuntando = false
	if _clip == "":
		return
	_clip = ""
	if jugador.capa_defensa:
		jugador.capa_defensa.detener()


func _encarar(punto: Vector3) -> void:
	var hacia: Vector3 = punto - jugador.global_position
	if Vector2(hacia.x, hacia.z).length() > 0.1:
		jugador.modelo.rotation.y = atan2(hacia.x, hacia.z)


func _punto_de_mira() -> Vector3:
	return Punteria.punto_de_mira(jugador, _arma().alcance_lanzamiento)
