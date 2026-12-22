class_name LanzaEscudo
extends Node
## Lanza el escudo y lo recoge con la otra mano. Lo crea jugador.gd y solo actúa con armas que
## tengan `escudo` (ver DatosArma y DatosEscudo).
##
##   Clic izquierdo -> lanzar. Si acierta, vuelve a la mano contraria: más rápido cuanto más cerca.
##   Clic derecho   -> golpe fuerte: rebota entre varios enemigos.
##   Si falla       -> cae al suelo y vuelve despacio a la misma mano, o vas a por él.
##
## El gesto es un ataque normal (jugador.gd); al llegar a su GOLPE se llama a `soltar`.

signal estado_cambiado(en_mano: bool)
signal acierto(enemigo: Node3D, dano: float, lejania: float)
signal atrapado(izquierda: bool)
signal fallado
## Para el sonido, cuando lo haya: "lanzar", "enemigo", "mundo", "rebote", "suelo", "atrapar".
signal suena(que: StringName)

## Un clic con el escudo fuera se recuerda este tiempo y sale en cuanto vuelve.
const RECORDAR := 0.35
## Cambiar de arma con el escudo fuera no ahorra la espera.
const AL_GUARDAR := 1.5
## Seguro: ningún lanzamiento dura tanto. Si pasa, el escudo vuelve a la mano sin más.
const FUERA_MAX := 8.0

var jugador
## Mano que lo lleva (o que lo va a recoger).
var izquierda := false
var volando: EscudoVolador
## Lo que falta para poder repetir el golpe fuerte.
var espera := 0.0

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
	return _activo() and (is_instance_valid(volando) or _lejos > 0.0)


## Las animaciones de la izquierda son el espejo: "Escudo_X" -> "EscudoI_X".
func de_mano(clip: String) -> String:
	return clip.replace("Escudo_", "EscudoI_") if izquierda and _activo() else clip


func postura() -> String:
	if not _activo():
		return ""
	return de_mano("Escudo_Espera" if fuera() else String(_arma().anim_reposo))


func lugar() -> Node3D:
	return jugador.puno_izquierdo if izquierda else jugador.puno_derecho


func sitio_en_mano() -> Transform3D:
	return _arma().escudo.transform_izquierda if izquierda else _arma().transform_en_mano


## ¿Se puede empezar este golpe? Si el escudo está volviendo, el clic se guarda.
func puede(tipo: String) -> bool:
	if tipo == "pesado" and espera > 0.0:
		if jugador.hud:
			jugador.hud.mostrar_golpe("Golpe fuerte en %d s" % ceili(espera))
		return false
	if fuera():
		recordar(tipo)
		return false
	return true


func recordar(tipo: String) -> void:
	_recordar = tipo
	_t_recordar = RECORDAR


func soltar(atk: DatosAtaque, fuerte: bool) -> void:
	if fuera():
		return
	var arma := _arma()
	var d := arma.escudo
	var m: Node3D = jugador.modelo_arma
	var desde: Vector3 = lugar().global_position
	# Si la mano ha quedado al otro lado de una pared, sale del pecho.
	if not Punteria.rayo(jugador, jugador.global_position, desde).is_empty():
		desde = jugador.global_position
	var hacia := Punteria.punto_de_mira(jugador, d.distancia_lejos) - desde
	if hacia.length() < 1.5 or hacia.dot(jugador._adelante_modelo()) < 0.0:
		hacia = jugador._adelante_modelo()
	volando = EscudoVolador.new()
	volando.jugador = jugador
	volando.datos = d
	volando.arma = arma
	volando.fuerte = fuerte
	volando.empuje = atk.empuje
	volando.hitstop = atk.hitstop
	volando.mano = func() -> Vector3: return lugar().global_position
	jugador._escena_actual().add_child(volando)
	volando.preparar(arma.modelo, m.global_basis.get_scale().x if m else 1.0)
	volando.acierto.connect(_al_acertar)
	volando.ha_fallado.connect(_al_fallar)
	volando.ha_vuelto.connect(_al_volver)
	volando.suena.connect(func(que: StringName) -> void: suena.emit(que))
	volando.lanzar(desde, hacia)
	if m:
		m.visible = false
	if fuerte:
		espera = d.espera_fuerte
	suena.emit(&"lanzar")
	estado_cambiado.emit(false)


## Al primer acierto ya se sabe que vuelve a la otra mano.
func _al_acertar(e: Node3D, dano: float, t: float) -> void:
	if not is_instance_valid(volando):
		return
	if volando._tocados.size() == 1:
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
	if is_instance_valid(volando):
		volando.queue_free()
		_lejos = AL_GUARDAR
	volando = null


## Lo llama jugador.gd al tener el arma nueva en la mano.
func equipar() -> void:
	if _activo() and jugador.modelo_arma:
		jugador.modelo_arma.visible = not fuera()


func _physics_process(delta: float) -> void:
	espera = maxf(espera - delta, 0.0)
	_t_fuera = _t_fuera + delta if is_instance_valid(volando) else 0.0
	if _t_fuera > FUERA_MAX:
		push_warning("El escudo no volvía (fase %d): lo devuelvo a la mano" % volando.fase)
		volando.queue_free()
		volando = null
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
