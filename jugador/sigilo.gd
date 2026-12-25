class_name Sigilo
extends Node
## Agacharse para que no te vean y pegar por sorpresa. Es algo secundario, como en Valheim: de pie todo va como
## siempre y no sale nada en pantalla. Lo crea jugador.gd.
##
##   Vista  -> agachado, `visibilidad` baja (más aún de noche o junto a un arbusto): te ven desde menos lejos y
##             tardan en darse cuenta. De pie te ven en el acto.
##   Oído   -> `ruido`: metros a los que se te oye. Solo importa cerca; agachado, casi nada.
##   Sorpresa -> el primer golpe a quien no sabe que estás ahí hace más daño.
##
## Los enemigos lo miran en Enemigo._percibir(). El ojo bajo la mira es ui/indicador_sigilo.gd.

signal cambio(agachado: bool)

## Metros a los que se oyen los pasos.
const RUIDO_AGACHADO := 0.6
const RUIDO_ANDAR := 2.5
const RUIDO_CORRER := 5.0
const RUIDO_GOLPE := 4.5
const RUIDO_ONDA := 6.0
const RUIDO_SIGILO := 1.0
const RUIDO_ESQUIVA := 3.0
const RUIDO_CAER := 4.0
## Cuánto se te ve de pie, agachado y agachado junto a un arbusto.
const VISTO_AGACHADO := 0.5
const VISTO_ESCONDIDO := 0.18
const DE_NOCHE := 0.65
## A esta distancia de un arbusto cuenta como escondite.
const ARBUSTO := 2.2
## Cápsula del jugador agachado (de pie mide 2,86).
const ALTO_AGACHADO := 1.9
## Daño por sorpresa: de pie, y agachado (se multiplica por el crítico del arma). Los jefes aguantan más.
const SORPRESA_DE_PIE := 1.5
const SORPRESA_AGACHADO := 1.25
const SORPRESA_JEFE := 1.5

var jugador  # jugador.gd (no tiene class_name)
var agachado := false
var ruido := 0.0
var visibilidad := 1.0
var escondido := false
## Agachado: la sospecha más alta de los que te están notando (0-1) y si alguno ya va a por ti.
var alarma := 0.0
var visto := false

var _pulso := 0.0
var _t_pulso := 0.0
var _t := 0.0
var _colision: CollisionShape3D
var _alto := 0.0
var _pos_colision := Vector3.ZERO
var _noche: Node


func _ready() -> void:
	_colision = jugador.get_node("CollisionShape3D")
	# Propia: si no, agacharse encogería a cualquiera que use la misma.
	_colision.shape = _colision.shape.duplicate()
	_alto = (_colision.shape as CapsuleShape3D).height
	_pos_colision = _colision.position


# =========================================================
# AGACHARSE
# =========================================================

func alternar() -> void:
	if agachado:
		levantarse()
	else:
		agacharse()


func agacharse() -> void:
	if agachado or jugador.muerto or jugador.aturdido > 0.0 or jugador.tiempo_coyote <= 0.0 or jugador.atacando:
		return
	agachado = true
	_medir()
	cambio.emit(true)


## Devuelve false si hay algo encima y no cabe de pie.
func levantarse(a_la_fuerza := false) -> bool:
	if not agachado:
		return true
	if not a_la_fuerza and not _cabe_de_pie():
		return false
	agachado = false
	_medir()
	cambio.emit(false)
	return true


func _medir() -> void:
	var alto := ALTO_AGACHADO if agachado else _alto
	(_colision.shape as CapsuleShape3D).height = alto
	# Los pies no se mueven del sitio.
	_colision.position = _pos_colision + Vector3.DOWN * (_alto - alto) * 0.5


func _cabe_de_pie() -> bool:
	var tubo := CapsuleShape3D.new()
	tubo.radius = (_colision.shape as CapsuleShape3D).radius * 0.85
	tubo.height = _alto - 0.2
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = tubo
	q.transform = Transform3D(Basis.IDENTITY, jugador.global_position + _pos_colision + Vector3.UP * 0.12)
	q.exclude = [jugador.get_rid()]
	q.collision_mask = jugador.collision_mask
	return jugador.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


# =========================================================
# RUIDO Y VISTA
# =========================================================

## Un ruido suelto: un golpe, una caída, un árbol que cruje.
func hacer_ruido(metros: float) -> void:
	if metros >= _pulso:
		_pulso = metros
		_t_pulso = 0.35


func _physics_process(delta: float) -> void:
	_t_pulso -= delta
	if _t_pulso <= 0.0:
		_pulso = move_toward(_pulso, 0.0, 22.0 * delta)
	var rapidez := Vector2(jugador.velocity.x, jugador.velocity.z).length()
	var pasos := 0.0
	if jugador.is_on_floor() and rapidez > 0.6 and not jugador.esquivando:
		pasos = RUIDO_AGACHADO if agachado else (RUIDO_CORRER if jugador.corriendo_ahora else RUIDO_ANDAR)
	ruido = maxf(lerpf(ruido, pasos, 1.0 - exp(-8.0 * delta)), _pulso)

	_t -= delta
	if _t <= 0.0:
		_t = 0.12
		_mirar_alrededor(rapidez)


func _mirar_alrededor(rapidez: float) -> void:
	escondido = agachado and _junto_a_un_arbusto()
	visibilidad = 1.0
	if agachado:
		visibilidad = VISTO_ESCONDIDO if escondido else VISTO_AGACHADO
		if rapidez < 0.3:
			visibilidad *= 0.8
	if jugador.natacion and jugador.natacion.sumergido:
		visibilidad *= 0.15
	if _noche == null:
		_noche = get_tree().get_first_node_in_group("ciclo_dia")
	if _noche and _noche.has_method("es_de_noche") and _noche.call("es_de_noche"):
		visibilidad *= DE_NOCHE

	alarma = 0.0
	visto = false
	if not agachado:
		return
	for nodo in get_tree().get_nodes_in_group("enemigos"):
		var e := nodo as Enemigo
		if e == null or e.muerto or not e.te_nota():
			continue
		var combate := e._en_combate() or e.estado == Enemigo.Estado.ALERTA
		if e.is_in_group("animales") and combate:
			continue  # el que huye no delata a nadie
		if combate and e.estado != Enemigo.Estado.BUSCAR:
			visto = true
		alarma = maxf(alarma, 1.0 if visto else (0.75 if combate else e.sospecha))


func _junto_a_un_arbusto() -> bool:
	for r: Node3D in get_tree().get_nodes_in_group("recursos"):
		if r.get("tipo") == "arbusto" and r.global_position.distance_squared_to(jugador.global_position + Vector3.DOWN * 1.2) < ARBUSTO * ARBUSTO:
			return true
	return false


# =========================================================
# POR SORPRESA
# =========================================================

## Por cuánto se multiplica un golpe a un enemigo que no te esperaba. Lo pide Enemigo.recibir_dano().
func sorprender(e: Enemigo) -> float:
	var arma: DatosArma = jugador._arma_actual()
	var por := SORPRESA_DE_PIE
	if agachado:
		por = (arma.multiplicador_critico if arma else 2.0) * SORPRESA_AGACHADO
		if e.es_jefe:
			por = minf(por, SORPRESA_JEFE)
	if jugador.hud:
		jugador.hud.mostrar_golpe("¡POR SORPRESA!  x%s" % String.num(por, 1).trim_suffix(".0"))
	jugador.agregar_trauma(0.45)
	jugador._hitstop(0.1)
	return por
