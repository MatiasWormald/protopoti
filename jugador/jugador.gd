extends CharacterBody3D
## Jugador en tercera persona con un sistema de combate basado en datos.
## Cada arma (DatosArma) define sus combos con recursos DatosAtaque,
## así que para crear armas o movimientos nuevos no hace falta tocar este script.
##
## Controles:
##   Click izq.  -> combo ligero (corriendo = ataque en carrera, en el aire = ataque aéreo)
##   Click der.  -> combo pesado (a mitad del combo ligero = remate)
##                  con el arpón: lanzarlo, y otra vez = tirón que trae al enemigo
##   1 / 2 / 3   -> elegir arma        Q -> siguiente arma
##   Ctrl izq.   -> dash hacia donde te mueves      F + espacio -> rodar por el suelo
##   C           -> agacharse (ver Sigilo). Agachado, el clic es un golpe sigiloso
##   En el agua  -> C baja, espacio sube (ver Natacion)
##   Las teclas se cambian en Ajustes (ajustes/controles.gd)
##   F (mantener)-> bloquear. Bloquear JUSTO antes del golpe = PARADA (aturde y expone al enemigo)
##   Tab / rueda -> fijar objetivo (lock-on)

@export var velocidad: float = 5.0
@export var velocidad_correr: float = 9.0
## Parte de la velocidad normal cuando vas agachado.
@export_range(0.2, 1.0, 0.05) var velocidad_agachado: float = 0.5
@export var fuerza_salto: float = 5.0
@export var gravedad: float = 9.8
@export var sensibilidad_mouse: float = 0.003
@export var intervalo_afk: float = 30.0
@export var velocidad_giro: float = 10.0
## m/s que se ganan y se pierden por segundo al moverse por el suelo. Más bajo = arranques y frenadas más suaves.
@export var aceleracion: float = 60.0
@export var frenada: float = 45.0

# Cámara (como la de Valheim: mira por encima de la cabeza, un poco al lado, con campo de visión de 65)
## Altura del punto alrededor del que gira, desde el centro del cuerpo. La cabeza acaba en 1,35.
@export var camara_altura: float = 1.6
## Cuánto se aparta a la derecha para dejar libre la mira. Menos de 0,5: dentro de la cápsula, para no atravesar paredes.
@export var camara_hombro: float = 0.35
@export var camara_fov: float = 65.0
@export var zoom_min: float = 2.0
@export var zoom_max: float = 9.5
@export var zoom_paso: float = 0.75
@export var zoom_suavidad: float = 10.0

# ---------------------------------------------------------
# COMBATE
# ---------------------------------------------------------

@export_group("Combate")
## Armas disponibles. Si se deja vacío se cargan las de Armas/Datos.
@export var armas: Array[DatosArma] = []
## Cuánto tiempo se recuerda un click para encadenar el siguiente golpe.
@export var ventana_buffer_combo: float = 0.45
## Mezcla entre animaciones de ataque.
@export var mezcla_ataques: float = 0.1
## Qué tan rápido se frena el avance de una estocada.
@export var friccion_avance: float = 8.0
## Dibuja una esfera roja donde golpea cada ataque (para ajustar alcances).
@export var mostrar_hitbox: bool = false

@export_group("Estamina")
## Estamina sin haber comido. La comida la sube (ver supervivencia/estomago.gd).
@export var estamina_base: float = 60.0
@export var regen_estamina: float = 25.0
@export var retraso_regen: float = 0.8
@export var gasto_correr: float = 10.0

@export_group("Esquiva")
## Dash (Ctrl): metros por segundo al salir, lo que dura y el rato en que nada te toca.
@export var velocidad_dash: float = 16.0
@export var duracion_dash: float = 0.28
@export var invulnerable_dash: float = 0.2
@export var estamina_dash: float = 14.0
## Giro por el suelo (bloqueo + saltar).
@export var velocidad_esquiva: float = 10.5
@export var duracion_esquiva: float = 0.52
@export var duracion_invulnerable: float = 0.36
@export var estamina_esquiva: float = 22.0
## Segundos hasta poder repetir cualquiera de los dos.
@export var enfriamiento_esquiva: float = 0.15
## Nombre de una animación de rodar (si la creas en Blender). Vacío = sin animación.
@export var anim_esquiva: StringName = &""

@export_group("Movimiento al atacar")
## Velocidad al moverte mientras atacas, como fracción de caminar (estilo Valheim).
@export_range(0.0, 1.0, 0.05) var velocidad_al_atacar: float = 0.25
## Velocidad de giro mientras atacas, como fracción de la normal (corregir la dirección del golpe).
@export_range(0.0, 1.0, 0.05) var giro_al_atacar: float = 0.2

@export_group("Bloqueo")
## Velocidad de movimiento mientras bloqueas (multiplicador).
@export_range(0.1, 1.0, 0.05) var velocidad_bloqueando: float = 0.4
## Solo se bloquean golpes que vienen dentro de este ángulo frontal.
@export_range(30.0, 360.0, 5.0) var angulo_bloqueo: float = 200.0
## Aturdimiento al quedarte sin estamina mientras bloqueas.
@export var tiempo_guardia_rota: float = 1.0
## Nombre de una animación de bloqueo (si la creas). Vacío = solo indicador visual.
@export var anim_bloqueo: StringName = &""
## Animaciones de brazos para bloquear y hacer parada (se mezclan sobre caminar/idle).
@export var animaciones_defensa: PackedScene = preload("res://jugador/modelo/animaciones_defensa.glb")

@export_group("Vida")
## Vida sin haber comido. Como en Valheim, comer sube la vida máxima: sin comer eres frágil.
@export var vida_base: float = 50.0
## Vida por segundo que se recupera sola (las comidas suman más).
@export var regen_vida_base: float = 0.5
## Segundos sin recibir daño antes de empezar a regenerar vida.
@export var retraso_regen_vida: float = 3.0
## Tiempo sin control tras recibir un golpe.
@export var tiempo_aturdido_golpe: float = 0.35
@export var tiempo_reaparecer: float = 3.0

@export_group("Sensación (juice)")
## Intensidad de la sacudida de cámara (0 = desactivada). Opción de accesibilidad.
@export_range(0.0, 1.0, 0.05) var intensidad_sacudida: float = 1.0
## Trauma que se pierde por segundo (tiempo real).
@export var decaimiento_trauma: float = 1.4
## Desplazamiento máximo de la cámara al sacudir (metros).
@export var sacudida_max_offset: Vector2 = Vector2(0.3, 0.2)
## Giro máximo de la cámara al sacudir (radianes).
@export var sacudida_max_giro: float = 0.04

@export_group("Fijar objetivo")
@export var distancia_fijar: float = 20.0
@export var velocidad_camara_fijada: float = 8.0

const RUTAS_ARMAS_POR_DEFECTO := [
	"res://armas/hacha.tres",
	"res://armas/escudo_retorno.tres",
]


# ---------------------------------------------------------
# SALTO
# ---------------------------------------------------------

const TIEMPO_COYOTE := 0.1
## Doble salto: cuánto más fuerte es que el normal y lo que cuesta.
const DOBLE_SALTO := 1.6
const ESTAMINA_DOBLE_SALTO := 8.0
const TIEMPO_BUFFER := 0.1


# ---------------------------------------------------------
# NOMBRES DE ANIMACIONES
# ---------------------------------------------------------

const ANIM_IDLE := "AFK"
const ANIM_CAMINAR := "Caminar"
const ANIM_CORRER := "Correr"
const ANIM_TROTAR := "Trotar"
const ANIM_CAER := "Caer"
const ANIM_ATERRIZAR := "Aterrizar"
const ANIM_RODAR := "Rodar"
const ANIM_DASH_ADELANTE := "Dash_Adelante"
const ANIM_DASH_ATRAS := "Dash_Atras"
const ANIM_DASH_IZQUIERDA := "Dash_Izquierda"
const ANIM_DASH_DERECHA := "Dash_Derecha"
const ANIM_AGACHADO := "Agachado"
const ANIM_AGACHARSE := "Agacharse"
const ANIM_LEVANTARSE := "Levantarse"
const TIEMPO_BUFFER_ESQUIVA := 0.3
const ANIM_GOLPEADO := "Golpeado"
const ANIM_MORIR := "Morir"
const ANIM_SALTO := "Salto"
const ANIM_AFK := "Idle"


# ---------------------------------------------------------
# REFERENCIAS
# ---------------------------------------------------------

@onready var modelo: Node3D = $Modelo
@onready var animation_player: AnimationPlayer = $Modelo/AnimationPlayer
@onready var pivote_camara: Node3D = $PivoteCamara
@onready var brazo_camara: SpringArm3D = $PivoteCamara/SpringArm3D
@onready var mano: Node3D = get_node_or_null("Modelo/Esqueleto/Skeleton3D/ManoDerecha/Agarre")
## Centro de cada puño (con el eje +Y a lo largo del arma).
@onready var puno_derecho: Node3D = get_node_or_null("Modelo/Esqueleto/Skeleton3D/ManoDerecha/Puno")
@onready var puno_izquierdo: Node3D = get_node_or_null("Modelo/Esqueleto/Skeleton3D/ManoIzquierda/Puno")
@onready var cintura: Node3D = get_node_or_null("Modelo/Esqueleto/Skeleton3D/Cintura")
@onready var esqueleto: Skeleton3D = get_node_or_null("Modelo/Esqueleto/Skeleton3D")
## Piernas, inclinación y giro de cadera según cómo te mueves.
var capa_cuerpo: CapaCuerpo
var capa_defensa: CapaDefensa
## Arpón: lanzar, cuerda y tirón (clic derecho con un arma `lanzable`).
var lanzador: Lanzador
## Escudo arrojadizo: vuelo, rebotes y cambio de mano (armas con `escudo`).
var lanza_escudo: LanzaEscudo
## Modelo del arma que está en la mano.
var modelo_arma: Node3D

## Inventario provisional: tipo de objeto -> cantidad. Es el punto de enganche del
## sistema de supervivencia (peso, ranuras, crafteo vendrán después).
var inventario: Dictionary[String, int] = {}
## Objetos que has tenido alguna vez: desbloquean las recetas que los usan.
var conocidos: Dictionary[String, bool] = {}
var estomago: Estomago
var menu: MenuSupervivencia
var constructor: Constructor
## Niveles de las armas y movimientos elegidos.
var dominio: Dominio
## Distancia para usar puertas y otros objetos con E.
const RADIO_INTERACCION := 3.2
var _interactuable: Node3D
## Máximos actuales = base + comida. Los calcula _actualizar_maximos().
var vida_max := 50.0
var estamina_max := 60.0
var _tiempo_sin_dano := 0.0
## Radio en el que una estación (banco, fogata) cuenta como "cerca".
const RADIO_ESTACION := 5.5

signal inventario_cambiado

## Fabricar y construir no gasta nada y se ven todas las recetas. Lo activa el mundo de prueba.
var materiales_ilimitados := false
var _ciclo: Node
## Frío, calor y mojado según el clima (solo en la isla).
var exposicion: Exposicion


# ---------------------------------------------------------
# VARIABLES GENERALES
# ---------------------------------------------------------

var zoom_objetivo: float = 5.0

var tiempo_quieto := 0.0
var tiempo_coyote := 0.0
var buffer_salto := 0.0

var animacion_actual := ""

var en_aire := false
## Segundos que quedan del gesto de caer al suelo.
var _aterrizando := 0.0
## Lo rápido que bajabas justo antes de tocar el suelo.
var _caida := 0.0
## Lo que tarda en entrar la próxima animación normal (más tras un golpe: la vuelta es suave).
var _mezcla_normal := 0.2
var _avance_dado := true
var afk_reproduciendo := false
var corriendo_ahora := false
var direccion_input := Vector3.ZERO

var hud: HudCombate


# ---------------------------------------------------------
# VARIABLES DE COMBATE
# ---------------------------------------------------------

var indice_arma := 0

var atacando := false
## Velocidad que llevabas al golpear en el aire: el salto sigue su curso.
var _inercia := Vector3.ZERO
## Golpes dados desde el último salto. Solo los primeros sostienen en el aire.
var _golpes_aire := 0
## Tras un golpe se sigue mirando a la cámara este tiempo, para encadenar retrocediendo sin darse la vuelta.
const SEGUIR_CAMARA := 0.6
var _sigue_camara := 0.0
const GOLPES_QUE_SOSTIENEN := 2
var ataque_actual: DatosAtaque
## "ligero", "pesado", "corriendo", "aereo" o "remate"
var tipo_combo := ""
var indice_combo := 0

var buffer_tipo := ""
var buffer_tiempo := 0.0

var golpeados: Array[Node] = []
var ventana_cerrada := false
## Golpe con espera -> segundos que le faltan para poder repetirse.
var _esperas: Dictionary[DatosAtaque, float] = {}
## Ya has saltado por segunda vez desde que dejaste el suelo.
var _doble_salto := false
## Segundos que quedan para que un clic cuente como respuesta a una esquiva.
var _t_tras_esquiva := 0.0
## Lo mismo tras una parada (ataque_contra).
var _t_tras_parada := 0.0
const TRAS_PARADA := 1.3
const TRAS_ESQUIVA := 0.35
## Clic hecho a mitad de la esquiva: sale al terminarla.
var _clic_esquiva := ""
## Se sigue bloqueando desde antes del golpe: volver a la guardia no da otra parada gratis.
var _guardia_seguida := false
## Daño que añaden a este golpe las cargas de la Represalia.
var _extra_golpe := 0.0
## Hasta cuándo no te pueden dañar otros jugadores, tras reaparecer.
var _protegido_hasta := 0
const PROTECCION_PVP := 4000
## Tirón del arpón de otro jugador.
var _tiron := Vector3.ZERO
var _t_tiron := 0.0
## Enemigos que atraviesa la embestida.
var _atravesados: Array[Node] = []
## El ataque actual ya soltó su proyectil o su onda.
var disparado := false
## Golpes que lleva dados el movimiento de ahora (los hay de varios).
var _golpes_dados := 0
var _en_el_suelo := false
## Altura del centro del jugador sobre el suelo.
const ALTURA_CENTRO := 1.5
## Grados que se abre la cámara al dar un golpe con todas las fuerzas.
const PATADA_FOV := 4.0
var _patada_fov := 0.0
## Segundos que lleva el ataque actual.
var _t_ataque := 0.0
var velocidad_avance := Vector3.ZERO
var _hitstop_id := 0
## Trauma de cámara (0-1). La sacudida es trauma², así los golpes leves casi no mueven.
var trauma := 0.0
var _t_sacudida := 0.0
@onready var camara: Camera3D = $PivoteCamara/SpringArm3D/Camera3D

var estamina := 100.0
var tiempo_sin_gastar := 0.0


# ---------------------------------------------------------
# ESQUIVA / VIDA / OBJETIVO
# ---------------------------------------------------------

var esquivando := false
var tiempo_esquiva := 0.0
var enfriamiento := 0.0
var direccion_esquiva := Vector3.ZERO

var vida := 100.0
var muerto := false
var aturdido := 0.0
var posicion_inicial := Vector3.ZERO

var objetivo_fijado: Node3D
var marcador_objetivo: Label3D

var bloqueando := false
var tiempo_bloqueo := 0.0
var sigilo: Sigilo
var natacion: Natacion
## El último tajo soltado: a quien le da el arma no le da también el tajo.
var _tajo: TajoVolador
## Hacia dónde apunta el pecho al tirar (el arco sube y baja con la cámara).
var _apunta := 0.0
## Lo que los enemigos miran para descubrirte (ver Sigilo).
var agachado: bool:
	get: return sigilo != null and sigilo.agachado
var ruido: float:
	get: return sigilo.ruido if sigilo else 0.0
var visibilidad: float:
	get: return sigilo.visibilidad if sigilo else 1.0
const BAJA_CAMARA := 0.6
var _sensibilidad := 0.003
var _sensibilidad_y := 0.003
## Segundos que quedan del gesto de agacharse o levantarse.
var _t_gesto := 0.0
var escudo_visual: MeshInstance3D
var material_escudo: StandardMaterial3D


func _ready() -> void:

	$PivoteCamara/SpringArm3D/Camera3D.current = true

	# Evita que la cámara choque con el propio jugador
	brazo_camara.add_excluded_object(get_rid())
	for otro in get_tree().get_nodes_in_group("enemigos"):
		ignorar_en_camara(otro)
	floor_snap_length = PEGADO_AL_SUELO
	brazo_camara.spring_length = zoom_objetivo
	brazo_camara.position = Vector3(camara_hombro, 0.0, 0.0)
	pivote_camara.position = Vector3(0.0, camara_altura, 0.0)
	camara.fov = camara_fov

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	_registrar_acciones()

	# -----------------------------------------------------
	# ARMAS
	# -----------------------------------------------------

	if armas.is_empty():
		for ruta in RUTAS_ARMAS_POR_DEFECTO:
			var arma := load(ruta) as DatosArma
			if arma:
				armas.append(arma)

	# -----------------------------------------------------
	# ANIMACIONES EN BUCLE / DE UNA SOLA EJECUCIÓN
	# -----------------------------------------------------

	var en_bucle: Array = [ANIM_IDLE, ANIM_CAMINAR, ANIM_TROTAR, ANIM_CORRER, ANIM_CAER, ANIM_AGACHADO, "Agachado_Andar"] + Natacion.CLIPS
	# Posturas de las armas: se reconocen por el nombre.
	for nombre in animation_player.get_animation_list():
		for final in ["_Reposo", "_Bloqueo", "_Espera", "_Apuntar"]:
			if nombre.ends_with(final):
				en_bucle.append(nombre)
	for nombre in en_bucle:
		if animation_player.has_animation(nombre):
			animation_player.get_animation(nombre).loop_mode = Animation.LOOP_LINEAR

	var sin_bucle: Array = [ANIM_SALTO, ANIM_AFK, ANIM_ATERRIZAR, ANIM_RODAR, ANIM_GOLPEADO, ANIM_MORIR,
		ANIM_DASH_ADELANTE, ANIM_DASH_ATRAS, ANIM_DASH_IZQUIERDA, ANIM_DASH_DERECHA, ANIM_AGACHARSE, ANIM_LEVANTARSE]
	for arma in armas:
		for atk in _todos_los_ataques(arma):
			sin_bucle.append(atk.animacion)

	for nombre in sin_bucle:
		if animation_player.has_animation(nombre):
			animation_player.get_animation(nombre).loop_mode = Animation.LOOP_NONE

	animation_player.animation_finished.connect(_on_animacion_terminada)

	# -----------------------------------------------------
	# HUD
	# -----------------------------------------------------

	# Antes que nadie: los demás leen los huecos ya ordenados.
	inventario_cambiado.connect(ordenar_huecos)
	dominio = Dominio.new()
	dominio.name = "Dominio"
	add_child(dominio)
	dominio.subio.connect(_al_subir_arma)
	hud = HudCombate.new()
	hud.jugador = self
	add_child(hud)

	estomago = Estomago.new()
	estomago.name = "Estomago"
	add_child(estomago)
	estomago.cambio.connect(_actualizar_maximos)
	hud.estomago = estomago
	_actualizar_maximos()

	exposicion = Exposicion.new()
	exposicion.name = "Exposicion"
	exposicion.jugador = self
	add_child(exposicion)

	menu = MenuSupervivencia.new()
	add_child(menu)
	menu.jugador = self

	constructor = Constructor.new()
	constructor.name = "Constructor"
	constructor.jugador = self
	add_child(constructor)

	estamina = estamina_max
	vida = vida_max
	posicion_inicial = global_position
	add_to_group("jugador")
	add_to_group("jugadores")

	sigilo = Sigilo.new()
	sigilo.name = "Sigilo"
	sigilo.jugador = self
	sigilo.cambio.connect(_al_agacharse)
	add_child(sigilo)
	natacion = Natacion.new()
	natacion.name = "Natacion"
	natacion.jugador = self
	add_child(natacion)

	marcador_objetivo = Label3D.new()
	marcador_objetivo.text = "▼"
	marcador_objetivo.font_size = 96
	marcador_objetivo.outline_size = 10
	marcador_objetivo.modulate = Color(1, 0.25, 0.2)
	marcador_objetivo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marcador_objetivo.no_depth_test = true
	marcador_objetivo.top_level = true
	marcador_objetivo.visible = false
	add_child(marcador_objetivo)

	_crear_escudo_visual()

	# Capa de animación de brazos para bloquear / parar.
	if esqueleto and animaciones_defensa:
		capa_cuerpo = CapaCuerpo.new()
		capa_cuerpo.name = "CapaCuerpo"
		esqueleto.add_child(capa_cuerpo)
		capa_cuerpo.preparar(animation_player)
		capa_defensa = CapaDefensa.new()
		capa_defensa.name = "CapaDefensa"
		capa_defensa.cargar(animaciones_defensa)
		esqueleto.add_child(capa_defensa)
		capa_defensa.agregar_de(animation_player)
		capa_cuerpo.defensa = capa_defensa

	lanzador = Lanzador.new()
	lanzador.name = "Lanzador"
	lanzador.jugador = self
	add_child(lanzador)
	lanza_escudo = LanzaEscudo.new()
	lanza_escudo.name = "LanzaEscudo"
	lanza_escudo.jugador = self
	add_child(lanza_escudo)

	if hud:
		hud.set_vida(vida, vida_max)

	ordenar_huecos()
	if not armas.is_empty():
		_equipar(0)

	print("Animaciones disponibles: ", animation_player.get_animation_list())
	_calentar_efectos()


## Dibuja un momento, casi invisibles, los efectos con sombreado propio: si no, el primer tajo daría un tirón.
func _calentar_efectos() -> void:
	for sombreado: Shader in [TajoVolador._shader(), Destello._shader()]:
		var mat := ShaderMaterial.new()
		mat.shader = sombreado
		var punto := QuadMesh.new()
		punto.size = Vector2.ONE * 0.002
		punto.material = mat
		var mi := MeshInstance3D.new()
		mi.mesh = punto
		mi.position = Vector3(0.0, 0.0, -0.6)
		camara.add_child(mi)
		get_tree().create_timer(1.5).timeout.connect(mi.queue_free)


# ---------------------------------------------------------
# INPUT
# ---------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:

	var capturado := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

	# Esc: cierra lo que esté abierto (mochila, construcción) o abre el menú de pausa.
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if menu.maestria.visible:
			menu.maestria.cerrar()
		elif menu.visible:
			menu.cerrar()
		elif constructor.activo:
			if constructor.menu.abierto():
				constructor.menu.cerrar()
			else:
				constructor.salir()
		else:
			var pausa := get_tree().get_first_node_in_group("menu_pausa")
			if pausa:
				pausa.call("abrir")
			else:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_viewport().set_input_as_handled()
		return

	if muerto:
		return

	if event.is_action_pressed("inventario"):
		menu.alternar()
		return

	if event.is_action_pressed("maestria"):
		menu.maestria.alternar()
		return

	if event.is_action_pressed("construir"):
		var aviso := constructor.alternar()
		if aviso != "" and hud:
			hud.mostrar_golpe(aviso)
		return

	if event.is_action_pressed("interactuar") and _interactuable:
		if _interactuable.has_meta("estacion"):
			# Banco o fogata: se abre la mochila con las recetas de esa estación.
			menu.abrir()
		else:
			_interactuable.call("interactuar", self)
		return

	# En modo construcción los clics, R, Q y los números son del constructor.
	if constructor.manejar_input(event):
		return

	# -----------------------------------------------------
	# ESQUIVA Y FIJAR OBJETIVO
	# -----------------------------------------------------

	# En el agua, agacharse es bajar (lo mira Natacion).
	if natacion.nadando and (event.is_action_pressed("crouch") or event.is_action_pressed("dodge")):
		return

	if event.is_action_pressed("crouch") and not event.is_echo():
		if Opciones.ver("agacharse_mantener"):
			sigilo.agacharse()
		else:
			sigilo.alternar()
		return

	if event.is_action_pressed("dodge"):
		_solicitar_esquiva()
		return

	if event.is_action_pressed("lock_on"):
		_alternar_fijar_objetivo()
		return

	# -----------------------------------------------------
	# ATAQUES
	# -----------------------------------------------------

	if capturado and event.is_action_pressed("attack"):
		_solicitar_ataque("ligero")
		return

	if capturado and event.is_action_pressed("heavy_attack"):
		if natacion.nadando:
			return
		if _arma_actual() and _arma_actual().lanzable:
			lanzador.clic_derecho()
			return
		_solicitar_ataque("pesado")
		return

	# -----------------------------------------------------
	# CAMBIO DE ARMA
	# -----------------------------------------------------

	if event.is_action_pressed("arma_siguiente"):
		_siguiente_arma()
		return

	for i in CINTURON:
		if event.is_action_pressed("arma_%d" % (i + 1)):
			usar_hueco(i)
			return

	# -----------------------------------------------------
	# CÁMARA
	# -----------------------------------------------------

	if event is InputEventMouseMotion and capturado:

		# Con objetivo fijado la cámara gira sola.
		if objetivo_fijado == null:
			pivote_camara.rotate_y(-event.relative.x * _sensibilidad)

		pivote_camara.rotation.x = clampf(
			pivote_camara.rotation.x - event.relative.y * _sensibilidad_y,
			deg_to_rad(-85),
			deg_to_rad(75)
		)

	# -----------------------------------------------------
	# MOUSE
	# -----------------------------------------------------

	if event is InputEventMouseButton and event.pressed and not hay_ventana():

		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_objetivo = clampf(zoom_objetivo - zoom_paso, zoom_min, zoom_max)

		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_objetivo = clampf(zoom_objetivo + zoom_paso, zoom_min, zoom_max)

		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# -----------------------------------------------------
	# ESCAPE
	# -----------------------------------------------------



## ¿Hay alguna ventana abierta (mochila, Maestrías, mapa, pausa...)? Entonces el ratón es suyo. Cada una se
## apunta en el grupo "ventanas".
func hay_ventana() -> bool:
	for v in get_tree().get_nodes_in_group("ventanas"):
		if (v as CanvasLayer).visible if v is CanvasLayer else (v as CanvasItem).is_visible_in_tree():
			return true
	return false


## Los enemigos y animales no empujan la cámara al pasar por delante de ella.
func ignorar_en_camara(cuerpo: CollisionObject3D) -> void:
	brazo_camara.add_excluded_object(cuerpo.get_rid())


func atender_en_camara(cuerpo: CollisionObject3D) -> void:
	brazo_camara.remove_excluded_object(cuerpo.get_rid())


# ---------------------------------------------------------
# FÍSICA
# ---------------------------------------------------------

func _physics_process(delta: float) -> void:

	# -----------------------------------------------------
	# ZOOM
	# -----------------------------------------------------

	brazo_camara.spring_length = lerp(
		brazo_camara.spring_length,
		zoom_objetivo,
		zoom_suavidad * delta
	)

	# -----------------------------------------------------
	# AGACHADO: LA CÁMARA BAJA CON LA CABEZA
	# -----------------------------------------------------

	pivote_camara.position.y = lerpf(pivote_camara.position.y, camara_altura - (BAJA_CAMARA if sigilo.agachado else (Natacion.BAJA_CAMARA if natacion.nadando else 0.0)), 1.0 - exp(-9.0 * delta))

	natacion.mirar(delta)
	if natacion.nadando:
		natacion.nadar(delta)
		return

	# -----------------------------------------------------
	# GRAVEDAD
	# -----------------------------------------------------

	if not is_on_floor():
		velocity.y -= gravedad * _freno_de_caida() * delta
		_caida = -velocity.y
		tiempo_coyote -= delta
	else:
		if velocity.y < 0.0:
			velocity.y = 0.0
		tiempo_coyote = TIEMPO_COYOTE
		_golpes_aire = 0
		_doble_salto = false

	if atacando and ataque_actual and ataque_actual.levita and not is_on_floor():
		# Colgado en el aire: se frena la subida, la caída y lo que llevaba de carrera.
		velocity.y = lerpf(velocity.y, 0.0, 1.0 - exp(-9.0 * delta))
		_inercia = _inercia.lerp(Vector3.ZERO, 1.0 - exp(-4.0 * delta))

	# -----------------------------------------------------
	# SALTO
	# -----------------------------------------------------

	if Input.is_action_just_pressed("jump") and Input.is_action_pressed("block") and is_on_floor():
		# Con el bloqueo pulsado, saltar es rodar.
		buffer_salto = 0.0
		_solicitar_esquiva(true)
	elif Input.is_action_just_pressed("jump"):
		buffer_salto = TIEMPO_BUFFER
	else:
		buffer_salto -= delta

	# No permitir salto durante el ataque, la esquiva o el aturdimiento
	if not atacando and not esquivando and aturdido <= 0.0 and not muerto \
	and buffer_salto > 0.0 and tiempo_coyote > 0.0 and sigilo.levantarse():
		velocity.y = fuerza_salto
		buffer_salto = 0.0
		tiempo_coyote = 0.0

	elif Input.is_action_just_pressed("jump") and _puede_doble_salto():
		_saltar_otra_vez()

	# -----------------------------------------------------
	# MOVIMIENTO
	# -----------------------------------------------------

	var input_dir := Input.get_vector(
		"move_left",
		"move_right",
		"move_forward",
		"move_backward"
	)

	var yaw := Basis(Vector3.UP, pivote_camara.global_rotation.y)

	direccion_input = (yaw * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	if muerto or aturdido > 0.0:
		direccion_input = Vector3.ZERO

	var moviendo := direccion_input.length() > 0.0

	# -----------------------------------------------------
	# CORRER (gasta estamina)
	# -----------------------------------------------------

	if sigilo.agachado:
		_atender_agachado(moviendo)

	corriendo_ahora = (
		moviendo
		and not sigilo.agachado
		and Input.is_action_pressed("run")
		and estamina > 0.0
		and not atacando
		and not esquivando
		and not lanzador.animando()
		and not Input.is_action_pressed("block")
	)

	if corriendo_ahora:
		_gastar_estamina(gasto_correr * delta)

	var multiplicador := 1.0
	var arma := _arma_actual()
	if arma:
		multiplicador = arma.multiplicador_velocidad
	multiplicador *= exposicion.velocidad

	var vel_actual := (velocidad_correr if corriendo_ahora else velocidad) * multiplicador
	if sigilo.agachado:
		vel_actual *= velocidad_agachado

	_procesar_bloqueo(delta)
	if bloqueando:
		vel_actual = velocidad * multiplicador * velocidad_bloqueando
	elif lanzador.animando():
		vel_actual *= 0.5

	# -----------------------------------------------------
	# VELOCIDAD HORIZONTAL
	# -----------------------------------------------------

	if _t_tiron > 0.0:
		_t_tiron -= delta
		velocity.x = _tiron.x
		velocity.z = _tiron.z

	elif esquivando:

		var rapidez_esquiva := _velocidad_de_esquiva()
		velocity.x = direccion_esquiva.x * rapidez_esquiva
		velocity.z = direccion_esquiva.z * rapidez_esquiva

	elif (atacando and ataque_actual) or aturdido > 0.0 or muerto:

		# Avance de estocadas o retroceso al recibir un golpe.
		velocidad_avance = velocidad_avance.lerp(Vector3.ZERO, friccion_avance * delta)

		# Mientras atacas puedes moverte, pero muy despacio (estilo Valheim).
		var libre := Vector3.ZERO
		if atacando and ataque_actual:
			var fraccion := 0.5 if ataque_actual.permite_moverse else velocidad_al_atacar
			libre = direccion_input * velocidad * multiplicador * fraccion
			if not is_on_floor() and _golpes_aire > 0:
				libre = _inercia
			if _embistiendo():
				libre = _adelante_modelo() * ataque_actual.embestida
				velocidad_avance = Vector3.ZERO

		velocity.x = velocidad_avance.x + libre.x
		velocity.z = velocidad_avance.z + libre.z

	else:

		# Arranca y frena en unas décimas, no de golpe. En el aire se maneja como siempre.
		var plana := Vector2(velocity.x, velocity.z)
		var meta := Vector2(direccion_input.x, direccion_input.z) * vel_actual
		plana = plana.move_toward(meta, (aceleracion if moviendo else frenada) * delta) if is_on_floor() else meta
		velocity.x = plana.x
		velocity.z = plana.y

	# -----------------------------------------------------
	# GIRAR PERSONAJE
	# -----------------------------------------------------

	var puede_girar: bool = not esquivando and aturdido <= 0.0 and not lanzador.animando()

	# Atacando se puede girar, pero lento: corrige la dirección sin girar en seco.
	# Hasta dar el golpe sigue a la cámara sin retraso; después, despacio.
	var giro := velocidad_giro
	if atacando and ataque_actual:
		if not ventana_cerrada:
			giro = velocidad_giro * 2.2
		elif not ataque_actual.permite_moverse:
			giro = velocidad_giro * giro_al_atacar

	if atacando:
		_sigue_camara = SEGUIR_CAMARA
	else:
		_sigue_camara = 0.0 if corriendo_ahora or esquivando else maxf(_sigue_camara - delta, 0.0)

	if puede_girar:

		# Con objetivo fijado se mira al enemigo (salvo al correr).
		if objetivo_fijado and not corriendo_ahora:
			var hacia := objetivo_fijado.global_position - global_position
			hacia.y = 0.0
			if hacia.length() > 0.1:
				modelo.rotation.y = lerp_angle(
					modelo.rotation.y,
					atan2(hacia.x, hacia.z),
					giro * delta
				)

		elif bloqueando or (_sigue_camara > 0.0 and (atacando or moviendo)):
			# Bloqueando o atacando se mira hacia la cámara (se puede retroceder sin girarse).
			var frente := _frente_camara()
			modelo.rotation.y = lerp_angle(
				modelo.rotation.y,
				atan2(frente.x, frente.z),
				giro * delta
			)

		elif moviendo:
			modelo.rotation.y = lerp_angle(
				modelo.rotation.y,
				atan2(direccion_input.x, direccion_input.z),
				giro * delta
			)

	# -----------------------------------------------------
	# COMBATE
	# -----------------------------------------------------

	_t_tras_esquiva = maxf(_t_tras_esquiva - delta, 0.0)
	_t_tras_parada = maxf(_t_tras_parada - delta, 0.0)
	for golpe: DatosAtaque in _esperas.keys():
		_esperas[golpe] -= delta
		if _esperas[golpe] <= 0.0:
			_esperas.erase(golpe)

	if buffer_tiempo > 0.0:
		buffer_tiempo -= delta
		if buffer_tiempo <= 0.0:
			buffer_tipo = ""

	if atacando:
		_procesar_ataque()

	_procesar_esquiva(delta)
	_actualizar_objetivo_fijado(delta)

	if aturdido > 0.0:
		aturdido -= delta

	_actualizar_estamina(delta)

	# -----------------------------------------------------
	# ANIMACIONES NORMALES
	# -----------------------------------------------------

	_actualizar_animacion(moviendo, corriendo_ahora, delta)
	_actualizar_cuerpo()

	_moverse(delta)


## Altura de los escalones que se suben andando: el borde de un suelo, una piedra baja...
## Se prueba de menos a más: bajo el dintel de una puerta no cabe levantarse mucho.
const ESCALONES: PackedFloat32Array = [0.24, 0.42, 0.62]
## Lo que el suelo te sujeta al bajar cuestas y escalones, en metros. Más allá, caes.
const PEGADO_AL_SUELO := 0.45
## Cuesta abajo los pies siguen agarrados hasta esta inclinación. Para subir manda floor_max_angle (45 grados).
const AGARRE_BAJANDO := 60.0
## Lo que le falta al cuerpo para alcanzar a la cápsula tras un escalón (positivo = al subir): así no da un brinco.
var _hundido := 0.0


func _moverse(delta: float) -> void:
	if _hundido != 0.0:
		_hundido = lerpf(_hundido, 0.0, 1.0 - exp(-13.0 * delta))
		if absf(_hundido) < 0.004:
			_hundido = 0.0
		modelo.position.y = -0.0075 - _hundido
	var pisaba := is_on_floor()
	if pisaba:
		_subir_escalon(delta)
	var antes := global_position
	move_and_slide()
	# Un tramo demasiado empinado para subirlo también se baja corriendo, en vez de salir volando.
	if pisaba and not is_on_floor() and velocity.y <= 0.0 and global_position.y <= antes.y + 0.01:
		var subiendo := floor_max_angle
		floor_max_angle = deg_to_rad(AGARRE_BAJANDO)
		apply_floor_snap()
		floor_max_angle = subiendo
	# Al bajar un escalón la cápsula baja de golpe: el cuerpo y la cámara la siguen poco a poco.
	if pisaba and is_on_floor():
		var baja := antes.y - global_position.y
		var avanza := Vector2(global_position.x - antes.x, global_position.z - antes.z).length()
		if baja > avanza * 1.8 + 0.08:
			_acompasar(-baja)


func _acompasar(cuanto: float) -> void:
	_hundido = clampf(_hundido + cuanto, -0.7, 0.7)
	modelo.position.y = -0.0075 - _hundido
	pivote_camara.position.y -= cuanto


func _subir_escalon(delta: float) -> void:
	var plana := Vector3(velocity.x, 0.0, velocity.z)
	if plana.length() < 0.6 or velocity.y > 0.1:
		return
	var hacia := plana.normalized()
	var choque := KinematicCollision3D.new()
	if not test_move(global_transform, hacia * (plana.length() * delta + 0.06), choque):
		return
	# Una cuesta por la que se puede andar no es un escalón: de eso ya se encarga move_and_slide.
	var limite := cos(floor_max_angle) - 0.02
	for i in choque.get_collision_count():
		if choque.get_normal(i).y > limite:
			return
	for alto in ESCALONES:
		var arriba := global_transform.translated(Vector3.UP * alto)
		if test_move(global_transform, Vector3.UP * alto):
			return
		if test_move(arriba, hacia * 0.36):
			continue
		var suelo := KinematicCollision3D.new()
		if not test_move(arriba.translated(hacia * 0.36), Vector3.DOWN * alto, suelo) or suelo.get_normal().y < 0.8:
			return
		var sube := alto - suelo.get_travel().length()
		if sube < 0.04:
			return
		global_position += Vector3.UP * (sube + 0.01) + hacia * 0.05
		_acompasar(sube)
		return


## Con los pies fuera del suelo de verdad: un bache o rozar una pared empinada no cuentan como caer.
func _en_el_aire() -> bool:
	if is_on_floor():
		return false
	if en_aire or velocity.y > 0.5:
		return true
	return tiempo_coyote < TIEMPO_COYOTE - 0.05 and not test_move(global_transform, Vector3.DOWN * 0.4)


# =========================================================
# COMBATE
# =========================================================

func _arma_actual() -> DatosArma:
	if armas.is_empty():
		return null
	return armas[indice_arma]


## Golpeando en el aire se cae algo más despacio, para que dé tiempo a acertar.
func _freno_de_caida() -> float:
	if atacando and ataque_actual and ataque_actual.levita:
		return 0.0
	if not atacando or ataque_actual == null or _golpes_aire <= 0:
		return 1.0
	# Cada golpe seguido sostiene menos: con el tercero ya caes como siempre.
	var cansado := clampf((_golpes_aire - 1.0) / GOLPES_QUE_SOSTIENEN, 0.0, 1.0)
	# Un golpe que lanza al suelo se queda colgado arriba mientras carga.
	if ataque_actual.impulso_vertical < 0.0 and not _avance_dado:
		return lerpf(0.3, 1.0, cansado)
	if velocity.y < 0.0 and ataque_actual.cae_despacio:
		return lerpf(0.4, 1.0, cansado)
	if velocity.y < 0.0 and ataque_actual.impulso_vertical >= 0.0:
		return lerpf(0.6, 1.0, cansado)
	return 1.0


func _todos_los_ataques(arma: DatosArma) -> Array[DatosAtaque]:
	var lista: Array[DatosAtaque] = []
	lista.append_array(arma.combo_ligero)
	lista.append_array(arma.combo_pesado)
	for campo: String in MejoraMaestria.CAMPOS.values():
		if arma.get(campo):
			lista.append(arma.get(campo))
	return lista


func _solicitar_ataque(tipo: String) -> void:

	var arma := dominio.mezcla(_arma_actual())
	if arma == null or aturdido > 0.0 or muerto or natacion.nadando:
		return
	if esquivando:
		_clic_esquiva = tipo
		return

	# Justo después de una parada, el clic izquierdo contraataca (si el arma sabe).
	if tipo == "ligero" and _t_tras_parada > 0.0 and arma.ataque_contra and is_on_floor() and not atacando:
		tipo = "contra"

	# Agachado, el clic izquierdo es el golpe sigiloso; lo demás te pone de pie.
	if sigilo.agachado:
		if tipo == "ligero" and arma.ataque_sigilo and is_on_floor() and not atacando and not Input.is_action_pressed("block"):
			tipo = "sigilo"
		elif not sigilo.levantarse():
			return

	# Con el bloqueo pulsado el clic es otro golpe, también a mitad de un combo.
	if tipo in ["ligero", "pesado"] and (bloqueando or (Input.is_action_pressed("block") and is_on_floor())):
		if arma.ataque_bloqueo if tipo == "ligero" else arma.ataque_bloqueo_pesado:
			tipo = "bloqueo" if tipo == "ligero" else "bloqueo pesado"
		elif bloqueando:
			return
	# Un clic en algo que se está recargando no corta el combo ni pisa al otro clic.
	if tipo == "pesado" and not arma.combo_pesado.is_empty() and _listo(arma.combo_pesado[0]) == null:
		return

	# Arpón: si está fuera vuelve a la mano en el acto; si lo estás lanzando, termina antes.
	if lanzador.fase == Lanzador.Fase.LANZANDO:
		return
	if lanzador.fuera() or lanzador.animando():
		lanzador.recuperar_ya()

	# Ya está atacando: guardamos el click para encadenar.
	if atacando:
		buffer_tipo = tipo
		buffer_tiempo = ventana_buffer_combo
		return

	if arma.escudo and not lanza_escudo.puede(tipo):
		return

	var atk: DatosAtaque = null
	var nuevo_tipo := tipo

	if tipo == "ligero":

		if not is_on_floor():
			atk = arma.ataque_aereo if arma.ataque_aereo or arma.combo_ligero.is_empty() else arma.combo_ligero[0]
			nuevo_tipo = "aereo"
			if _doble_salto and arma.ataque_doble_salto and not _esperas.has(arma.ataque_doble_salto):
				atk = arma.ataque_doble_salto

		elif _t_tras_esquiva > 0.0 and arma.ataque_esquiva:
			atk = arma.ataque_esquiva
			nuevo_tipo = "esquiva"

		elif corriendo_ahora and arma.ataque_corriendo:
			atk = arma.ataque_corriendo
			nuevo_tipo = "corriendo"

		elif not arma.combo_ligero.is_empty():
			atk = arma.combo_ligero[0]
			nuevo_tipo = "ligero"

	elif tipo == "pesado":

		# En el aire también: es el mismo golpe pesado, sin tocar el suelo.
		if not arma.combo_pesado.is_empty():
			atk = arma.combo_pesado[0]
			if not is_on_floor():
				nuevo_tipo = "aereo pesado"

	elif tipo == "bloqueo":
		atk = arma.ataque_bloqueo

	elif tipo == "bloqueo pesado":
		atk = arma.ataque_bloqueo_pesado

	elif tipo == "contra":
		atk = arma.ataque_contra

	elif tipo == "sigilo":
		atk = arma.ataque_sigilo

	atk = _listo(atk)
	if atk:
		_iniciar_ataque(atk, nuevo_tipo, 0)


## El golpe, o null (y avisa) si todavía se está recargando.
func _listo(atk: DatosAtaque) -> DatosAtaque:
	if atk == null or not _esperas.has(atk):
		return atk
	if hud:
		hud.mostrar_golpe("%s en %d s" % [atk.nombre, ceili(_esperas[atk])])
	return null


## Segundos que le faltan a un golpe para poder repetirse.
func espera_de(atk: DatosAtaque) -> float:
	return _esperas.get(atk, 0.0)


func _puede_doble_salto() -> bool:
	return not _doble_salto and tiempo_coyote <= 0.0 and not is_on_floor() and not atacando and not esquivando \
		and aturdido <= 0.0 and not muerto and estamina > 0.0 and _arma_actual() != null \
		and dominio.mezcla(_arma_actual()).ataque_doble_salto != null


func _saltar_otra_vez() -> void:
	_doble_salto = true
	buffer_salto = 0.0
	velocity.y = fuerza_salto * DOBLE_SALTO
	_gastar_estamina(ESTAMINA_DOBLE_SALTO)
	OndaExpansiva.crear(_escena_actual(), global_position + Vector3.DOWN * 1.1, Vector3.UP, 0.9, Color(0.9, 0.95, 1.0, 0.5))
	animacion_actual = ""
	_mezcla_normal = 0.08
	_reproducir(ANIM_SALTO)
	animation_player.seek(0.0)


## La embestida va a velocidad fija mientras golpea.
func _embistiendo() -> bool:
	return ataque_actual != null and ataque_actual.embestida > 0.0 and _avance_dado and not ventana_cerrada


## Devuelve [ataque, tipo, indice] del siguiente golpe, o [] si no hay.
func _siguiente_ataque(tipo: String) -> Array:

	var arma := dominio.mezcla(_arma_actual())

	if tipo == "bloqueo" or tipo == "bloqueo pesado":
		return [arma.ataque_bloqueo if tipo == "bloqueo" else arma.ataque_bloqueo_pesado, tipo, 0] if is_on_floor() else []

	match tipo_combo:

		"bloqueo", "bloqueo pesado", "esquiva", "contra", "sigilo":
			# Tras apartar al enemigo se entra en el combo por su segundo golpe.
			if tipo == "ligero" and not arma.combo_ligero.is_empty():
				var cual := mini(1, arma.combo_ligero.size() - 1)
				return [arma.combo_ligero[cual], "ligero", cual]
			if tipo == "pesado" and not arma.combo_pesado.is_empty():
				return [arma.combo_pesado[0], "pesado", 0]

		"ligero":
			if tipo == "ligero" and indice_combo + 1 < arma.combo_ligero.size():
				return [arma.combo_ligero[indice_combo + 1], "ligero", indice_combo + 1]
			if tipo == "pesado":
				if indice_combo >= 1 and arma.remate:
					return [arma.remate, "remate", 0]
				if not arma.combo_pesado.is_empty():
					return [arma.combo_pesado[0], "pesado", 0]

		"pesado":
			if tipo == "pesado" and indice_combo + 1 < arma.combo_pesado.size():
				return [arma.combo_pesado[indice_combo + 1], "pesado", indice_combo + 1]
			if tipo == "ligero" and not arma.combo_ligero.is_empty():
				return [arma.combo_ligero[0], "ligero", 0]

		"corriendo":
			# Tras el ataque en carrera se sigue con el 2º golpe del combo ligero.
			if tipo == "ligero" and arma.combo_ligero.size() > 1:
				return [arma.combo_ligero[1], "ligero", 1]

		"aereo", "aereo pesado":
			var pesado := arma.combo_pesado[0] if not arma.combo_pesado.is_empty() else null
			if is_on_floor():
				# Ya has caído: empieza el combo del suelo.
				if tipo == "pesado" and pesado:
					return [pesado, "pesado", 0]
				if tipo == "ligero" and not arma.combo_ligero.is_empty():
					return [arma.combo_ligero[0], "ligero", 0]
			elif tipo == "pesado" and tipo_combo == "aereo" and pesado:
				return [pesado, "aereo pesado", 0]
			elif tipo == "ligero" and tipo_combo == "aereo pesado" and arma.ataque_aereo:
				return [arma.ataque_aereo, "aereo", 0]

	return []


func _iniciar_ataque(atk: DatosAtaque, tipo: String, indice: int) -> bool:

	var clip := lanza_escudo.de_mano(String(atk.animacion))
	if not animation_player.has_animation(clip):
		push_warning("No existe la animación '%s'. Disponibles: %s"
			% [clip, animation_player.get_animation_list()])
		return false

	# Sin estamina no se puede atacar (pero sí con un poco).
	if estamina <= 0.0:
		return false

	_gastar_estamina(atk.estamina)

	if is_on_floor():
		_inercia = Vector3.ZERO
	else:
		_golpes_aire += 1
		# Al encadenar en el aire se va perdiendo la del primer golpe: golpeando no se avanza.
		if _golpes_aire == 1:
			_inercia = Vector3(velocity.x, 0.0, velocity.z) * (0.6 if atk.cae_despacio else 1.0)
		else:
			_inercia = (_inercia if atacando else Vector3(velocity.x, 0.0, velocity.z)) * 0.55
		# Solo el primero frena la caída que ya llevas.
		if atk.cae_despacio and _golpes_aire == 1:
			velocity.y = maxf(velocity.y, -1.2)

	if bloqueando:
		bloqueando = false
		_guardia_seguida = true
		if capa_defensa:
			capa_defensa.detener()
		if escudo_visual:
			escudo_visual.visible = false
	_extra_golpe = 0.0
	_t_tras_esquiva = 0.0
	_t_tras_parada = 0.0
	if tipo != "sigilo":
		sigilo.levantarse(true)
	sigilo.hacer_ruido(Sigilo.RUIDO_SIGILO if tipo == "sigilo" else (Sigilo.RUIDO_ONDA if atk.onda > 0.0 else Sigilo.RUIDO_GOLPE))
	lanza_escudo.al_empezar(atk)

	atacando = true
	_t_ataque = 0.0
	ataque_actual = atk
	tipo_combo = tipo
	indice_combo = indice

	buffer_tipo = ""
	buffer_tiempo = 0.0
	golpeados.clear()
	ventana_cerrada = false
	disparado = false
	_golpes_dados = 1
	_en_el_suelo = false

	afk_reproduciendo = false
	tiempo_quieto = 0.0

	# Orientar el golpe: al objetivo fijado o hacia donde mira la cámara, aunque camines hacia otro lado.
	var adelante := _frente_camara() if atk.orientar_a_camara else direccion_input
	if objetivo_fijado:
		adelante = objetivo_fijado.global_position - global_position
		adelante.y = 0.0
		adelante = adelante.normalized()
	if _es_tiro(atk):
		adelante = _hacia_la_mira(atk)

	# Se gira durante la carga, sin saltos (ver GIRAR PERSONAJE). Si el golpe sale ya, no da tiempo.
	if adelante != Vector3.ZERO and atk.segundos(atk.frame_golpe, 24.0) / atk.velocidad < 0.2:
		modelo.rotation.y = atan2(adelante.x, adelante.z)

	velocidad_avance = Vector3.ZERO
	_avance_dado = false
	if atk.frame_avance <= 1.0:
		_avanzar(atk, adelante)

	# Reproducir (si es la misma animación, reiniciarla).
	var misma := animation_player.current_animation == clip
	animacion_actual = clip
	if _arma_actual().escudo and capa_defensa:
		capa_defensa.detener()  # el gesto de atrapar no tapa el lanzamiento
	# Al retroceder los pasos suenan al revés: sin esto el golpe empezaría hacia atrás y acabaría en el acto.
	animation_player.speed_scale = 1.0
	animation_player.play(clip, mezcla_ataques, atk.velocidad)
	if misma:
		animation_player.seek(0.0, true)

	if hud:
		hud.mostrar_golpe("%s  (%s %d)" % [atk.nombre, tipo_combo, indice_combo + 1])

	return true


## El empujón del golpe: hacia delante, hacia arriba o hacia el suelo.
func _avanzar(atk: DatosAtaque, hacia: Vector3) -> void:
	_avance_dado = true
	if hacia == Vector3.ZERO:
		hacia = _adelante_modelo()
	# Retrocediendo no hay estocada: te devolvería hacia el enemigo.
	if atk.avance < 0.0 or (atk.avance > 0.0 and direccion_input.dot(hacia) >= -0.3):
		# En el aire no hay dónde apoyarse: el empujón es menor, y cada vez más.
		velocidad_avance = hacia * atk.avance * (1.0 if _golpes_aire <= 0 else (0.6 if _golpes_aire == 1 else 0.25))
	# Un paso con todo el peso levanta polvo.
	if is_on_floor() and (atk.avance >= 3.0 or atk.embestida > 0.0 or atk.impulso_vertical > 0.0):
		Polvo.crear(_escena_actual(), global_position + Vector3.DOWN * ALTURA_CENTRO, 0.6)
	if atk.impulso_vertical < 0.0 or (atk.impulso_vertical > 0.0 and _golpes_aire <= 1):
		velocity.y = atk.impulso_vertical


func _procesar_ataque() -> void:

	var atk := ataque_actual
	var fps := _arma_actual().fps_animacion
	var pos := animation_player.current_animation_position

	if not _avance_dado and pos >= atk.segundos(atk.frame_avance, fps):
		_avanzar(atk, Vector3.ZERO)

	var t_golpe := atk.segundos(atk.frame_golpe, fps)
	var t_activo_fin := atk.segundos(atk.frame_golpe + atk.frames_activos, fps)
	var t_cancelar := atk.segundos(atk.get_frame_cancelar(), fps)
	var t_fin := atk.segundos(atk.frame_fin, fps)

	# -----------------------------------------------------
	# GOLPE ACTIVO
	# -----------------------------------------------------

	if _es_tiro(atk) and not disparado:
		# Mientras tensas sigues la mira.
		var hacia := _hacia_la_mira(atk)
		modelo.rotation.y = lerp_angle(modelo.rotation.y, atan2(hacia.x, hacia.z),
			minf(velocidad_giro * get_physics_process_delta_time(), 1.0))

	var recien := false
	if pos >= t_golpe and not disparado:
		disparado = true
		recien = true
		if atk.espera > 0.0:
			_esperas[atk] = atk.espera
		if atk.dano_por_carga > 0.0:
			_extra_golpe = atk.dano_por_carga * lanza_escudo.gastar_cargas()
		if atk.radio_estallido <= 0.0:
			_soltar_onda(atk)
		_esfuerzo(atk)
		if atk.radio_estallido > 0.0 and atk.tiro == "ninguno":
			_estallar(atk)
		if atk.recupera > 0.0:
			estamina = minf(estamina + atk.recupera, estamina_max)
		if atk.cura > 0.0 and not muerto:
			vida = minf(vida + atk.cura, vida_max)
			if hud:
				hud.set_vida(vida, vida_max)
		if atk.proyectil:
			_disparar(atk)
		elif atk.tiro != "ninguno":
			lanza_escudo.soltar(atk)

	if pos >= t_golpe and not ventana_cerrada and atk.tiro == "ninguno" and not atk.proyectil:
		_aplicar_hitbox()
	if recien:
		_soltar_tajo(atk, 0)

	# Golpes de más dentro del mismo movimiento: vuelven a poder dar a los mismos.
	var golpes := atk.golpes()
	if _golpes_dados < golpes.size() and pos >= atk.segundos(golpes[_golpes_dados], fps):
		_golpes_dados += 1
		golpeados.clear()
		_soltar_onda(atk)
		_esfuerzo(atk)
		if atk.proyectil:
			_disparar(atk)
		else:
			_aplicar_hitbox()
			_soltar_tajo(atk, _golpes_dados - 1)
			if atk.radio_estallido > 0.0:
				_estallar(atk)

	if pos >= t_activo_fin:
		ventana_cerrada = true
	if not _en_el_suelo and disparado and pos <= atk.segundos(golpes[golpes.size() - 1] + 4.0, fps):
		_mirar_si_da_en_el_suelo(atk)

	# -----------------------------------------------------
	# ENCADENAR
	# -----------------------------------------------------

	if _arma_actual().escudo:
		# El siguiente espera a que el escudo esté de vuelta.
		if pos >= t_cancelar and buffer_tipo != "" and (pos >= t_fin or not lanza_escudo.fuera()):
			var otro := buffer_tipo
			var sig := _siguiente_ataque(otro) if not lanza_escudo.fuera() else []
			var golpe := _listo(sig[0]) if not sig.is_empty() else null
			if golpe and _iniciar_ataque(golpe, sig[1], sig[2]):
				return
			_terminar_ataque()
			_solicitar_ataque(otro)
			return

	elif pos >= t_cancelar and buffer_tipo != "":

		var sig := _siguiente_ataque(buffer_tipo)
		buffer_tipo = ""

		var golpe := _listo(sig[0]) if not sig.is_empty() else null
		if golpe and _iniciar_ataque(golpe, sig[1], sig[2]):
			return

	# -----------------------------------------------------
	# FIN
	# -----------------------------------------------------

	_t_ataque += get_physics_process_delta_time()
	if pos >= t_fin:
		_terminar_ataque()
	elif _t_ataque > t_fin / maxf(atk.velocidad, 0.1) + 0.6:
		# Seguro: pase lo que pase con la animación, nadie se queda atascado en un golpe.
		push_warning("Golpe '%s' cortado: sonaba '%s' en %.2f" % [atk.nombre, animation_player.current_animation, pos])
		_terminar_ataque()


## Ataques que van adonde apunta la mira: proyectiles y escudo.
func _es_tiro(atk: DatosAtaque) -> bool:
	return atk.proyectil != null or not atk.tiro in ["ninguno", "orbita"]


## Hacia donde mira la cámara, en horizontal.
func _frente_camara() -> Vector3:
	return Basis(Vector3.UP, pivote_camara.global_rotation.y) * Vector3.FORWARD


## Dirección horizontal hacia lo que apunta la cámara.
func _hacia_la_mira(atk: DatosAtaque) -> Vector3:
	var hacia := Punteria.punto_de_mira(self, atk.alcance_proyectil) - global_position
	hacia.y = 0.0
	return hacia.normalized() if hacia.length() > 0.5 else _adelante_modelo()


func _disparar(atk: DatosAtaque) -> void:
	var desde := modelo_arma.global_position if modelo_arma else global_position
	var hacia := Punteria.punto_de_mira(self, atk.alcance_proyectil) - desde
	if hacia.length() < 1.0:
		hacia = _adelante_modelo()
	for i in atk.cuantos_proyectiles:
		var p: Proyectil = atk.proyectil.instantiate()
		p.jugador = self
		p.arma = _arma_actual()
		p.dano = atk.dano
		p.empuje = atk.empuje
		p.hitstop = atk.hitstop if i == 0 else 0.0
		p.alcance = atk.alcance_proyectil
		p.atraviesa = p.atraviesa or atk.atraviesa
		p.ataque = atk
		_escena_actual().add_child(p)
		var suya := hacia
		if atk.cuantos_proyectiles > 1:
			suya = hacia.rotated(Vector3.UP, deg_to_rad(atk.abanico * (float(i) / (atk.cuantos_proyectiles - 1) - 0.5)))
		# Compensar la caída para que llegue adonde apuntas.
		var t := suya.length() / atk.velocidad_proyectil
		suya += Vector3.UP * 0.5 * p.caida * t * t
		p.lanzar(desde, suya, atk.velocidad_proyectil)
		Red.disparado(atk.proyectil, desde, suya, atk.velocidad_proyectil)


## Lo que se nota de cada golpe aunque no acierte: la cámara acusa el tirón. Cuanto más pesado, más.
func _esfuerzo(atk: DatosAtaque) -> void:
	var fuerza := clampf(atk.hitstop * 9.0, 0.12, 1.0)
	_patada_fov = maxf(_patada_fov, fuerza * PATADA_FOV)
	if fuerza >= 0.6:
		agregar_trauma(fuerza * 0.22)


## Dónde está la punta del arma, para el polvo y los estallidos.
func _punta_del_arma() -> Vector3:
	var arma := _arma_actual()
	if arma and arma.estela and is_instance_valid(modelo_arma):
		return modelo_arma.global_transform * arma.estela_fuera
	return global_position + _adelante_modelo() * 1.4


## Si el arma llega al suelo con el golpe, salta tierra ahí (una vez por golpe).
func _mirar_si_da_en_el_suelo(atk: DatosAtaque) -> void:
	if not is_on_floor() or atk.proyectil or not _arma_actual().estela:
		return
	var punta := _punta_del_arma()
	if punta.y - (global_position.y - ALTURA_CENTRO) < 0.3:
		_en_el_suelo = true
		Polvo.crear(_escena_actual(), punta, clampf(atk.hitstop * 10.0, 0.5, 1.4), true)


## Golpe en el sitio donde cae el arma, a todos los que estén cerca.
func _estallar(atk: DatosAtaque) -> void:
	var centro := global_position + _adelante_modelo() * atk.alcance + Vector3.DOWN * (ALTURA_CENTRO - 0.1)
	Estallido.soltar(self, _arma_actual(), centro, atk.radio_estallido, atk.dano_estallido, atk.empuje_estallido, 1.5, atk.color_onda, atk)
	Polvo.crear(_escena_actual(), centro, 1.6, true)


## El corte que sale volando y el destello de las estocadas a fondo. `cual` = qué golpe del movimiento es.
func _soltar_tajo(atk: DatosAtaque, cual: int) -> void:
	if atk.destello > 0.0:
		Destello.de_punta(_escena_actual(), _punta_del_arma() - _adelante_modelo() * 0.4, _adelante_modelo(), atk.destello, atk.color_destello)
	if atk.tajo_dano <= 0.0:
		return
	var desde := global_position + Vector3.DOWN * 0.15 + _adelante_modelo() * 1.1
	var punto := Punteria.punto_de_mira(self, atk.tajo_alcance + 4.0)
	# Apuntando al suelo de delante, va por encima y no contra él.
	if punto.y < global_position.y - 0.6 and punto.y > global_position.y - 5.0:
		punto.y += 1.25
	var hacia := (punto - desde).normalized()
	if (punto - desde).length() < 1.5 or hacia.dot(_adelante_modelo()) < 0.2:
		hacia = _adelante_modelo()
	hacia.y = clampf(hacia.y, -0.5, 0.6)
	var giro: float = atk.tajo_giros[mini(cual, atk.tajo_giros.size() - 1)] if not atk.tajo_giros.is_empty() else 0.0
	_tajo = TajoVolador.crear(_escena_actual(), desde, hacia, giro, atk)
	_tajo.jugador = self
	_tajo.arma = _arma_actual()
	_tajo.tocados = golpeados.duplicate()
	agregar_trauma(0.18 + atk.tajo_ancho * 0.05)
	_patada_fov = maxf(_patada_fov, 2.0 + atk.tajo_ancho)
	Red.tajo(desde, hacia, giro, atk)


func _soltar_onda(atk: DatosAtaque) -> void:
	if atk.onda <= 0.0:
		return
	agregar_trauma(0.12)
	if atk.onda_por_el_suelo:
		OndaExpansiva.crear(_escena_actual(), global_position + Vector3.DOWN * 1.2, Vector3.UP, atk.onda, atk.color_onda)
		Red.onda(global_position + Vector3.DOWN * 1.2, Vector3.UP, atk.onda, atk.color_onda, 0.0)
	else:
		OndaExpansiva.crear(_escena_actual(), global_position + Vector3.UP * 0.2 + _adelante_modelo() * 0.9,
			_adelante_modelo(), atk.onda, atk.color_onda, atk.alcance)
		Red.onda(global_position + Vector3.UP * 0.2 + _adelante_modelo() * 0.9, _adelante_modelo(), atk.onda, atk.color_onda, atk.alcance)


func _terminar_ataque() -> void:

	atacando = false
	ataque_actual = null
	tipo_combo = ""
	indice_combo = 0
	buffer_tipo = ""
	velocidad_avance = Vector3.ZERO
	animacion_actual = ""
	_avance_dado = true
	_mezcla_normal = 0.3
	lanza_escudo.al_terminar()
	for e in _atravesados:
		if is_instance_valid(e):
			remove_collision_exception_with(e)
	_atravesados.clear()


func _adelante_modelo() -> Vector3:
	var z := modelo.global_basis.z
	z.y = 0.0
	return z.normalized()


func _aplicar_hitbox() -> void:

	var atk := ataque_actual
	var adelante := _adelante_modelo()
	# global_position es el centro de la cápsula del jugador (altura del pecho).
	var centro := global_position + adelante * atk.alcance

	var consulta := PhysicsShapeQueryParameters3D.new()
	var hueco := atk.alcance - atk.radio
	if hueco > 0.1:
		# Golpes largos: desde tu cuerpo hasta la punta, para no fallar a quien tienes pegado.
		var tubo := CapsuleShape3D.new()
		tubo.radius = atk.radio
		tubo.height = hueco + atk.radio * 2.0
		consulta.shape = tubo
		consulta.transform = Transform3D(Basis(adelante.cross(Vector3.UP), adelante, Vector3.UP), global_position + adelante * (atk.radio + hueco * 0.5))
	else:
		var esfera := SphereShape3D.new()
		esfera.radius = atk.radio
		consulta.shape = esfera
		consulta.transform = Transform3D(Basis.IDENTITY, centro)
	consulta.exclude = [get_rid()]
	consulta.collide_with_areas = true

	if mostrar_hitbox:
		_dibujar_hitbox(centro, atk.radio)

	var resultados := get_world_3d().direct_space_state.intersect_shape(consulta, 16)
	var impacto := false
	var critico := false

	for r in resultados:

		var objetivo: Node = r.collider

		# Si chocamos con un Area3D hija de un enemigo, usar el padre.
		if not objetivo.has_method("recibir_dano") and objetivo.get_parent().has_method("recibir_dano"):
			objetivo = objetivo.get_parent()

		if not objetivo.has_method("recibir_dano") or objetivo in golpeados:
			continue

		var hacia: Vector3 = (objetivo as Node3D).global_position - global_position
		hacia.y = 0.0

		if atk.angulo_arco < 360.0 and hacia.length() > 0.3:
			if rad_to_deg(adelante.angle_to(hacia.normalized())) > atk.angulo_arco * 0.5:
				continue

		golpeados.append(objetivo)
		if is_instance_valid(_tajo) and _tajo.atk == atk:
			if objetivo in _tajo.tocados:
				continue
			_tajo.tocados.append(objetivo)

		var dir_empuje := hacia.normalized() if hacia.length() > 0.01 else adelante
		var fuerza := dir_empuje * atk.empuje + Vector3.UP * atk.empuje_vertical

		var arma_actual := _arma_actual()
		var dano_final := (atk.dano + _extra_golpe) * dominio.multiplicador(arma_actual)
		if objetivo.get("expuesto") and arma_actual:
			dano_final *= arma_actual.multiplicador_critico
			critico = true

		# Talar y picar también enseña, pero menos.
		dominio.ganar(arma_actual, 0.25 if objetivo is Recurso else (2.0 if critico else 1.0))
		if atk.rompe > 0.0 and objetivo.has_method("romper_guardia"):
			objetivo.call("romper_guardia", atk.rompe)
		if atk.embestida > 0.0 and objetivo is Enemigo:
			_atravesados.append(objetivo)
			add_collision_exception_with(objetivo)
		_dar_efectos(objetivo, atk)
		objetivo.call("recibir_dano", dano_final, fuerza, self)
		impacto = true
		if atk.embestida > 0.0 and atk.frame_segundo_golpe > 0.0 and objetivo is Enemigo:
			_llevarse(objetivo, atk)

	if critico:
		if hud:
			hud.mostrar_golpe("¡CRÍTICO!")
		_feedback("grande")
	elif impacto:
		# Golpes con más hitstop (pesados) también sacuden más.
		agregar_trauma(clampf(0.15 + atk.hitstop * 3.0, 0.15, 0.6))
		if atk.hitstop > 0.0:
			_hitstop(atk.hitstop)


## Congela el tiempo un instante. Si llegan dos seguidos, solo el más reciente lo restaura.
## Embestidas con remate: el enemigo va por delante hasta el segundo golpe. A los más pesados cuesta más moverlos.
func _llevarse(e: Enemigo, atk: DatosAtaque) -> void:
	var falta := atk.segundos(atk.frame_segundo_golpe, _arma_actual().fps_animacion) - animation_player.current_animation_position
	if falta < 0.1 or e.muerto:
		return
	var delante := _adelante_modelo()
	var sitio := (global_position + delante * 1.3 - e.global_position)
	sitio.y = 0.0
	var impulso := (delante * atk.embestida + sitio / falta).limit_length(atk.embestida * 1.3) * (1.0 - e.resistencia_tiron)
	e.atraer(impulso + Vector3.UP * e.gravedad * falta * 0.5, falta, 0.5)


## Sangrado y freno, si el golpe los lleva.
func _dar_efectos(objetivo: Node, atk: DatosAtaque) -> void:
	if atk and (atk.sangra > 0.0 or atk.frena > 0.0) and objetivo.has_method("sufrir_efectos"):
		objetivo.call("sufrir_efectos", atk.sangra * dominio.multiplicador(_arma_actual()), atk.segundos_sangra, atk.frena, atk.segundos_frena)


func _hitstop(duracion: float, lentitud: float = 0.05) -> void:

	# En compañía el tiempo es de todos: no se para.
	if Red.en_linea():
		return
	_hitstop_id += 1
	var mi_id := _hitstop_id
	Engine.time_scale = lentitud
	# ignore_time_scale = true: el temporizador corre en tiempo real aunque el juego esté lento.
	await get_tree().create_timer(duracion, true, false, true).timeout
	if mi_id == _hitstop_id:
		Engine.time_scale = 1.0


func _exit_tree() -> void:
	# Si el jugador sale del árbol durante un hitstop, no dejar el juego en cámara lenta.
	Engine.time_scale = 1.0


## Paquetes de feedback proporcionales: pequeno, medio, grande.
func _feedback(nivel: String) -> void:
	match nivel:
		"pequeno":
			agregar_trauma(0.15)
		"medio":
			agregar_trauma(0.4)
			_hitstop(0.05)
		"grande":
			agregar_trauma(0.8)
			_hitstop(0.12)


func agregar_trauma(cantidad: float) -> void:
	trauma = clampf(trauma + cantidad, 0.0, 1.0)


func _process(delta: float) -> void:

	_process_supervivencia(delta)

	if _patada_fov > 0.0 and camara:
		_patada_fov = lerpf(_patada_fov, 0.0, 1.0 - exp(-9.0 * delta / maxf(Engine.time_scale, 0.0001)))
		if _patada_fov < 0.01:
			_patada_fov = 0.0
		camara.fov = camara_fov + _patada_fov * intensidad_sacudida

	if trauma <= 0.0 or camara == null:
		return

	# Tiempo real: la sacudida sigue decayendo durante el hitstop.
	var dt_real := delta / maxf(Engine.time_scale, 0.0001)
	trauma = maxf(trauma - decaimiento_trauma * dt_real, 0.0)
	var sacudida := trauma * trauma * intensidad_sacudida
	_t_sacudida += dt_real * 30.0

	# Senos a frecuencias distintas: suave, sin el "zumbido" de lo aleatorio por frame.
	camara.h_offset = sacudida_max_offset.x * sacudida * sin(_t_sacudida * 1.7)
	camara.v_offset = sacudida_max_offset.y * sacudida * sin(_t_sacudida * 2.3)
	camara.rotation.z = sacudida_max_giro * sacudida * sin(_t_sacudida * 1.1)

	if trauma == 0.0:
		camara.h_offset = 0.0
		camara.v_offset = 0.0
		camara.rotation.z = 0.0


func _dibujar_hitbox(centro: Vector3, radio: float) -> void:

	var malla := MeshInstance3D.new()
	var esfera := SphereMesh.new()
	esfera.radius = radio
	esfera.height = radio * 2.0

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 0, 0, 0.3)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	esfera.material = mat

	malla.mesh = esfera
	_escena_actual().add_child(malla)
	malla.global_position = centro
	get_tree().create_timer(0.15).timeout.connect(malla.queue_free)


# ---------------------------------------------------------
# ARMAS
# ---------------------------------------------------------

func _equipar(indice: int) -> void:

	if atacando or indice < 0 or indice >= armas.size():
		return

	# Antes de cambiar: el lanzador todavía necesita los datos del arma anterior.
	if lanzador:
		lanzador.recuperar_ya()
	if lanza_escudo:
		lanza_escudo.guardar()

	indice_arma = indice
	var arma := armas[indice]
	modelo_arma = null

	for sitio in [mano, puno_derecho, puno_izquierdo, cintura]:
		if sitio:
			for hijo in sitio.get_children():
				hijo.queue_free()

	var lugar := mano
	if arma.en_mano_izquierda:
		lugar = puno_izquierdo
	elif arma.agarre_en_puno:
		lugar = puno_derecho
	if arma.escudo and lanza_escudo:
		lugar = lanza_escudo.lugar()
	if lugar and arma.modelo:
		modelo_arma = arma.modelo.instantiate()
		lugar.add_child(modelo_arma)
		modelo_arma.transform = lanza_escudo.sitio_en_mano() if arma.escudo and lanza_escudo else arma.transform_en_mano
		if modelo_arma.has_method("preparar"):
			modelo_arma.call("preparar", self)
		if arma.estela:
			EstelaArma.crear(arma, modelo_arma, self)

	var otro := puno_derecho if arma.en_mano_izquierda else puno_izquierdo
	if otro and arma.modelo_secundario:
		var segundo: Node3D = arma.modelo_secundario.instantiate()
		otro.add_child(segundo)
		segundo.transform = arma.transform_secundario

	if lanzador:
		lanzador.equipar(arma)
	if lanza_escudo:
		lanza_escudo.equipar()

	if hud:
		_escribir_arma()
		hud.set_mira(arma.lanzable or arma.con_mira)


# ---------------------------------------------------------
# ESTAMINA
# ---------------------------------------------------------

func _gastar_estamina(cantidad: float) -> void:
	estamina = maxf(estamina - cantidad * exposicion.coste_estamina, 0.0)
	tiempo_sin_gastar = 0.0


func _actualizar_estamina(delta: float) -> void:

	tiempo_sin_gastar += delta

	if not atacando and not corriendo_ahora and not esquivando and not bloqueando and tiempo_sin_gastar >= retraso_regen:
		estamina = minf(estamina + regen_estamina * exposicion.regen_estamina * delta, estamina_max)

	if hud:
		hud.set_estamina(estamina, estamina_max)


# =========================================================
# ESQUIVA
# =========================================================

## Dash: un tirón corto hacia donde te mueves, sin dejar de mirar al frente. Giro: con el bloqueo pulsado y
## saltar, ruedas por el suelo; llega más lejos y te protege más rato, pero cansa más.
var _giro := false
## Si todavía no se puede (acabas de golpear), se recuerda un instante.
var _buffer_esquiva := 0.0
var _buffer_giro := false
var _mira_dash := 0.0


func _solicitar_esquiva(giro := false) -> void:

	if muerto or aturdido > 0.0 or natacion.nadando:
		return
	if esquivando or enfriamiento > 0.0 or (atacando and not ventana_cerrada):
		_buffer_esquiva = TIEMPO_BUFFER_ESQUIVA
		_buffer_giro = giro
		return
	if not is_on_floor() or estamina <= 0.0:
		return
	if giro and sigilo.agachado and not sigilo.levantarse():
		return

	# Se puede cancelar un ataque con la esquiva, pero solo después del corte.
	if atacando:
		_terminar_ataque()

	_buffer_esquiva = 0.0
	lanzador.interrumpir()
	_gastar_estamina(estamina_esquiva if giro else estamina_dash)
	_giro = giro
	esquivando = true
	_clic_esquiva = ""
	tiempo_esquiva = 0.0
	# Al volver a la guardia no hay otra parada gratis.
	if bloqueando or Input.is_action_pressed("block"):
		_guardia_seguida = true

	var clip := ANIM_RODAR
	if giro:
		direccion_esquiva = direccion_input if direccion_input != Vector3.ZERO else _adelante_modelo()
		_mira_dash = atan2(direccion_esquiva.x, direccion_esquiva.z)
		if anim_esquiva != &"":
			clip = String(anim_esquiva)
	else:
		# Sin moverte, el dash es hacia atrás.
		direccion_esquiva = direccion_input if direccion_input != Vector3.ZERO else -_adelante_modelo()
		var hacia := atan2(direccion_esquiva.x, direccion_esquiva.z)
		var frente := _frente_camara()
		var mira := atan2(frente.x, frente.z) if (bloqueando or objetivo_fijado or _sigue_camara > 0.0) else modelo.rotation.y
		# La animación que más se parece, y el cuerpo gira solo lo que falta.
		var cuarto := wrapi(roundi(angle_difference(mira, hacia) / (PI * 0.5)), 0, 4)
		clip = [ANIM_DASH_ADELANTE, ANIM_DASH_IZQUIERDA, ANIM_DASH_ATRAS, ANIM_DASH_DERECHA][cuarto]
		_mira_dash = hacia - cuarto * PI * 0.5
		_patada_fov = maxf(_patada_fov, 2.2)
		Polvo.crear(_escena_actual(), global_position + Vector3.DOWN * ALTURA_CENTRO, 0.5)

	if animation_player.has_animation(clip):
		animacion_actual = clip
		animation_player.speed_scale = 1.0
		animation_player.play(clip, 0.05 if giro else 0.035)
		if animation_player.current_animation_position > 0.0:
			animation_player.seek(0.0)
	sigilo.hacer_ruido(Sigilo.RUIDO_ESQUIVA * (0.6 if sigilo.agachado else 1.0))


## Sale con fuerza y se va frenando hasta la velocidad de andar, así empalma con el paso siguiente.
func _velocidad_de_esquiva() -> float:
	var x := clampf(tiempo_esquiva / _dura_esquiva(), 0.0, 1.0)
	if _giro:
		return lerpf(velocidad_esquiva, velocidad, smoothstep(0.55, 1.0, x))
	return velocidad * 0.9 + (velocidad_dash - velocidad * 0.9) * pow(1.0 - x, 1.4)


func _dura_esquiva() -> float:
	return duracion_esquiva if _giro else duracion_dash


func _procesar_esquiva(delta: float) -> void:

	if enfriamiento > 0.0:
		enfriamiento -= delta

	if not esquivando:
		if _buffer_esquiva > 0.0:
			_buffer_esquiva -= delta
			if enfriamiento <= 0.0 and not (atacando and not ventana_cerrada):
				_solicitar_esquiva(_buffer_giro)
		return

	tiempo_esquiva += delta
	modelo.rotation.y = lerp_angle(modelo.rotation.y, _mira_dash, 1.0 - exp(-26.0 * delta))

	if tiempo_esquiva >= _dura_esquiva():
		_terminar_esquiva()


func _terminar_esquiva() -> void:

	esquivando = false
	enfriamiento = enfriamiento_esquiva
	animacion_actual = ""
	_mezcla_normal = 0.24 if _giro else 0.2

	_t_tras_esquiva = TRAS_ESQUIVA
	if _clic_esquiva != "":
		var tipo := _clic_esquiva
		_clic_esquiva = ""
		_solicitar_ataque(tipo)


func es_invulnerable() -> bool:
	return esquivando and tiempo_esquiva < (duracion_invulnerable if _giro else invulnerable_dash)


# =========================================================
# VIDA
# =========================================================

## Lo llaman los enemigos. Devuelve false si el golpe fue esquivado.
func recibir_dano(dano: float, fuerza: Vector3, _atacante: Node = null) -> bool:

	if muerto:
		return false

	if es_invulnerable():
		if hud:
			hud.mostrar_golpe("¡Esquivado!")
		return false

	# ---- Golpes que cubren de frente mientras los das ----
	if atacando and ataque_actual and ataque_actual.protege > 0.0 and _golpe_desde_el_frente(_atacante) \
	and not (_atacante != null and _atacante.get("imparable") == true):
		lanza_escudo.cargar(1)
		_feedback("pequeno")
		if hud:
			hud.mostrar_golpe("Cubierto")
		if ataque_actual.protege < 1.0:
			_aplicar_dano(dano * (1.0 - ataque_actual.protege))
		return true

	# ---- Bloqueo / parada ----
	if bloqueando and _golpe_desde_el_frente(_atacante):

		var imparable: bool = _atacante != null and _atacante.get("imparable") == true
		var arma := _arma_actual()

		if imparable:
			if hud:
				hud.mostrar_golpe("¡Imparable! Esquívalo")

		elif arma and tiempo_bloqueo <= arma.ventana_parada:
			_parada(_atacante, arma)
			return false

		elif arma:
			var coste := dano * arma.estamina_por_dano
			var reducido := dano * (1.0 - arma.reduccion_bloqueo)

			if estamina >= coste:
				_gastar_estamina(coste)
				lanza_escudo.cargar(1)
				velocidad_avance = Vector3(fuerza.x, 0.0, fuerza.z) * 0.4
				aturdido = 0.1
				_destello_escudo(Color(0.6, 0.8, 1.0))
				_feedback("pequeno")
				if hud:
					hud.mostrar_golpe("Bloqueado")
				_aplicar_dano(reducido)
				return true

			# Sin estamina: se rompe la guardia.
			estamina = 0.0
			bloqueando = false
			if capa_defensa:
				capa_defensa.detener()
			agregar_trauma(0.6)
			if hud:
				hud.mostrar_golpe("¡Guardia rota!")
			_aplicar_dano(reducido)
			aturdido = tiempo_guardia_rota
			velocidad_avance = Vector3(fuerza.x, 0.0, fuerza.z)
			return true

	if esquivando:
		_clic_esquiva = ""
		_terminar_esquiva()

	if atacando:
		_terminar_ataque()

	lanzador.interrumpir()

	vida -= dano
	_tiempo_sin_dano = 0.0
	aturdido = tiempo_aturdido_golpe
	if animation_player.has_animation(ANIM_GOLPEADO):
		animacion_actual = ANIM_GOLPEADO
		animation_player.speed_scale = 1.0
		animation_player.play(ANIM_GOLPEADO, 0.05)
		animation_player.seek(0.0)
	velocidad_avance = Vector3(fuerza.x, 0.0, fuerza.z)
	velocity.y = maxf(velocity.y, fuerza.y)

	_feedback("medio")

	if hud:
		hud.set_vida(vida, vida_max)
		hud.mostrar_dano()

	if vida <= 0.0:
		_morir()

	return true


func _morir() -> void:

	muerto = true
	if menu:
		menu.cerrar()
	if constructor:
		constructor.salir()
	if capa_defensa:
		capa_defensa.detener()
	lanzador.recuperar_ya()
	lanza_escudo.guardar()
	vida = 0.0
	objetivo_fijado = null
	animacion_actual = ""

	if hud:
		hud.mostrar_golpe("Has caído...")

	if animation_player.has_animation(ANIM_MORIR):
		animacion_actual = ANIM_MORIR
		animation_player.speed_scale = 1.0
		animation_player.play(ANIM_MORIR, 0.1)
	else:
		var tween := create_tween()
		tween.tween_property(modelo, "rotation:x", -PI / 2.0, 0.5)

	await get_tree().create_timer(tiempo_reaparecer).timeout

	global_position = posicion_inicial
	velocity = Vector3.ZERO
	velocidad_avance = Vector3.ZERO
	modelo.rotation.x = 0.0
	# Como en Valheim, al morir pierdes la comida: vuelves con la vida y estamina base.
	estomago.vaciar()
	vida = vida_max
	estamina = estamina_max
	aturdido = 0.0
	muerto = false
	animacion_actual = ""
	_protegido_hasta = Time.get_ticks_msec() + PROTECCION_PVP

	if hud:
		hud.set_vida(vida, vida_max)


# =========================================================
# PVP (ver red/red.gd)
# =========================================================

## Recién reaparecido: los demás jugadores aún no te pueden dañar.
func protegido() -> bool:
	return Time.get_ticks_msec() < _protegido_hasta


## Si atacas tú, se acaba la protección.
func perder_proteccion() -> void:
	_protegido_hasta = 0


## Un golpe pequeño: duele, pero no corta lo que estés haciendo.
func rasguno(dano: float) -> void:
	_aplicar_dano(dano)
	if hud:
		hud.mostrar_dano()


## Otro jugador te ha parado el golpe.
func quedar_expuesto(segundos: float) -> void:
	if muerto:
		return
	_soltar_todo()
	aturdido = segundos
	if hud:
		hud.mostrar_golpe("¡Te han parado!")


func recibir_tiron(impulso: Vector3, duracion: float, despues: float) -> void:
	if muerto or protegido() or es_invulnerable() or bloqueando:
		return
	_soltar_todo()
	_tiron = Vector3(impulso.x, 0.0, impulso.z)
	_t_tiron = duracion
	velocity.y = impulso.y
	aturdido = duracion + despues


## Corta lo que estés haciendo, con el gesto de recibir un golpe.
func _soltar_todo() -> void:
	if esquivando:
		_clic_esquiva = ""
		_terminar_esquiva()
	if atacando:
		_terminar_ataque()
	lanzador.interrumpir()
	if animation_player.has_animation(ANIM_GOLPEADO):
		animacion_actual = ANIM_GOLPEADO
		animation_player.speed_scale = 1.0
		animation_player.play(ANIM_GOLPEADO, 0.05)
		animation_player.seek(0.0)




# =========================================================
# FIJAR OBJETIVO
# =========================================================

func _alternar_fijar_objetivo() -> void:

	if objetivo_fijado:
		objetivo_fijado = null
		return

	var frente_camara := -pivote_camara.global_basis.z
	frente_camara.y = 0.0
	frente_camara = frente_camara.normalized()

	var mejor: Node3D = null
	var mejor_puntaje := INF

	for candidato in Punteria.blancos(get_tree()):

		if not _objetivo_valido(candidato):
			continue

		var hacia: Vector3 = candidato.global_position - global_position
		var distancia := hacia.length()
		if distancia > distancia_fijar:
			continue

		hacia.y = 0.0
		var angulo := 0.0
		if hacia.length() > 0.01:
			angulo = frente_camara.angle_to(hacia.normalized())

		# Preferir lo que está cerca y delante de la cámara.
		var puntaje := distancia + angulo * 8.0
		if puntaje < mejor_puntaje:
			mejor_puntaje = puntaje
			mejor = candidato

	objetivo_fijado = mejor


func _objetivo_valido(nodo) -> bool:
	return (
		is_instance_valid(nodo)
		and nodo is Node3D
		and nodo.is_inside_tree()
		and not nodo.get("muerto")
	)


func _actualizar_objetivo_fijado(delta: float) -> void:

	if objetivo_fijado and (
		not _objetivo_valido(objetivo_fijado)
		or global_position.distance_to(objetivo_fijado.global_position) > distancia_fijar * 1.3
	):
		objetivo_fijado = null

	marcador_objetivo.visible = objetivo_fijado != null

	if objetivo_fijado == null:
		return

	var altura = objetivo_fijado.get("altura_marcador")
	if altura == null:
		altura = 2.5
	marcador_objetivo.global_position = objetivo_fijado.global_position + Vector3.UP * altura

	# Girar la cámara hacia el objetivo.
	var hacia := objetivo_fijado.global_position - global_position
	hacia.y = 0.0
	if hacia.length() > 0.1:
		pivote_camara.rotation.y = lerp_angle(
			pivote_camara.rotation.y,
			atan2(-hacia.x, -hacia.z),
			velocidad_camara_fijada * delta
		)


# ---------------------------------------------------------
# ACCIONES DE INPUT (se crean si no existen en el proyecto)
# ---------------------------------------------------------

func _registrar_acciones() -> void:
	# Todas las teclas, y las que haya cambiado cada uno, están en ajustes/controles.gd.
	Controles.preparar()
	Sonido.vigilar(get_tree())
	Opciones.aplicar_todo()
	Opciones.al_cambiar(_opcion_cambiada)
	for clave in ["sensibilidad", "campo_vision", "sacudida", "agacharse_mantener"]:
		_opcion_cambiada(clave)


func _opcion_cambiada(clave: String) -> void:
	match clave:
		"sensibilidad", "invertir_y":
			_sensibilidad = sensibilidad_mouse * float(Opciones.valor("sensibilidad")) / 100.0
			_sensibilidad_y = -_sensibilidad if Opciones.ver("invertir_y") else _sensibilidad
		"campo_vision":
			camara_fov = float(Opciones.valor("campo_vision"))
			camara.fov = camara_fov
		"sacudida":
			intensidad_sacudida = float(Opciones.valor("sacudida")) / 100.0


# ---------------------------------------------------------
# ANIMACIONES NORMALES
# ---------------------------------------------------------

## Cómo se sujeta ahora mismo el arma ("" = sin postura propia).
func _postura() -> String:
	var propia := lanzador.postura()
	if propia == "":
		propia = lanza_escudo.postura()
	if propia != "":
		return propia
	var arma := _arma_actual()
	return String(arma.anim_reposo) if arma else ""


func _actualizar_animacion(moviendo: bool, corriendo: bool, delta: float) -> void:

	animation_player.speed_scale = 1.0  # solo los pasos lo cambian, más abajo
	if capa_defensa:
		capa_defensa.marcar_paso(animacion_actual if animacion_actual in CapaCuerpo.PASOS and not atacando else "", capa_cuerpo.fase if capa_cuerpo else 0.0)

	var postura := _postura()
	if capa_defensa:
		capa_defensa.poner_postura(postura, postura != "" and not atacando and not esquivando and not muerto)

	# Mientras ataca, esquiva o está muerto, no cambiar la animación.
	if atacando or esquivando or muerto:
		return

	# Con animación de bloqueo propia, mantenerla mientras se bloquea.
	if bloqueando and anim_bloqueo != &"":
		return

	# -----------------------------------------------------
	# SALTO
	# -----------------------------------------------------

	if _en_el_aire():

		tiempo_quieto = 0.0
		afk_reproduciendo = false

		if not en_aire:
			en_aire = true
			_aterrizando = 0.0
			# Al caer de un borde no hay impulso de salto.
			if velocity.y > 0.5:
				_mezcla_normal = 0.08
				_reproducir(ANIM_SALTO)
			else:
				_mezcla_normal = 0.3
				_reproducir(ANIM_CAER)
		elif animacion_actual == "" or (animacion_actual == ANIM_SALTO and not animation_player.is_playing()):
			_reproducir(ANIM_CAER)

		return

	if _t_gesto > 0.0:
		_t_gesto -= delta
		if moviendo:
			_t_gesto = 0.0
			animacion_actual = ""
			_mezcla_normal = 0.18
		else:
			return

	if en_aire:
		en_aire = false
		sigilo.hacer_ruido(clampf(_caida * 1.1, 2.0, Sigilo.RUIDO_CAER))
		if _caida > 2.5:
			# En marcha solo se nota un tirón; parado, se agacha para amortiguar.
			if moviendo:
				capa_cuerpo.sacudir(Vector2(minf(_caida * 0.022, 0.2), 0.0))
			elif animation_player.has_animation(ANIM_ATERRIZAR):
				_mezcla_normal = 0.06
				_reproducir(ANIM_ATERRIZAR)
				_aterrizando = 0.5
	_aterrizando = maxf(_aterrizando - delta, 0.0)

	# El gesto de recibir un golpe dura lo que el aturdimiento.
	if aturdido > 0.0 and animacion_actual == ANIM_GOLPEADO:
		return

	# -----------------------------------------------------
	# MOVIMIENTO
	# -----------------------------------------------------

	if moviendo:

		tiempo_quieto = 0.0
		afk_reproduciendo = false

		_marchar(corriendo)
		return

	# -----------------------------------------------------
	# LANZAR / TIRAR DEL ARPÓN (quieto: también acompañan las piernas)
	# -----------------------------------------------------

	if lanzador.animando() and animation_player.has_animation(lanzador.clip()):
		if animacion_actual != lanzador.clip():
			animacion_actual = lanzador.clip()
			animation_player.play(animacion_actual, 0.06)
		return

	# -----------------------------------------------------
	# QUIETO / AFK
	# -----------------------------------------------------

	if afk_reproduciendo or _aterrizando > 0.0:
		return

	if sigilo.agachado:
		tiempo_quieto = 0.0
		_reproducir(ANIM_AGACHADO)
		return

	# Con postura propia las piernas también la siguen (y no hay gesto de aburrimiento).
	if postura != "" and animation_player.has_animation(postura):
		_reproducir(postura)
		return

	_reproducir(ANIM_IDLE)

	tiempo_quieto += delta

	if tiempo_quieto >= intervalo_afk:
		afk_reproduciendo = true
		_reproducir(ANIM_AFK)


# ---------------------------------------------------------
# ANIMACIÓN TERMINADA
# ---------------------------------------------------------

func _on_animacion_terminada(nombre: StringName) -> void:

	# Si la animación de ataque termina antes que frame_fin, cerrar el ataque.
	# (Se compara con la que suena: con la mano izquierda es el espejo de la del ataque.)
	if atacando and ataque_actual and String(nombre) == animacion_actual:
		_terminar_ataque()

	elif nombre == ANIM_AFK:
		afk_reproduciendo = false
		tiempo_quieto = 0.0
		animacion_actual = ""


# ---------------------------------------------------------
# REPRODUCIR ANIMACIÓN NORMAL
# ---------------------------------------------------------

func _reproducir(nombre: String) -> void:

	if animacion_actual != nombre and animation_player.has_animation(nombre):
		animacion_actual = nombre
		animation_player.play(nombre, _mezcla_normal)
	_mezcla_normal = 0.2


## Agacharse y levantarse parado tienen su gesto; andando se mezcla con los pasos.
func _al_agacharse(si: bool) -> void:
	if capa_defensa:
		capa_defensa.agachado = si
	if muerto or atacando or esquivando or not is_on_floor():
		return
	animacion_actual = ""
	afk_reproduciendo = false
	if direccion_input == Vector3.ZERO and not bloqueando and buffer_salto <= 0.0:
		_mezcla_normal = 0.06
		_reproducir(ANIM_AGACHARSE if si else ANIM_LEVANTARSE)
		_t_gesto = 0.32
	else:
		_mezcla_normal = 0.2


## Agachado: hay cosas que te ponen de pie.
func _atender_agachado(moviendo: bool) -> void:
	# Un bache no cuenta como caer: solo si llevas un rato en el aire.
	if muerto or aturdido > 0.0 or tiempo_coyote < -0.25:
		sigilo.levantarse(true)
	elif moviendo and Input.is_action_pressed("run") and estamina > 0.0 and not esquivando and not atacando:
		sigilo.levantarse()
	elif Opciones.ver("agacharse_mantener") and not Input.is_action_pressed("crouch") and not atacando:
		sigilo.levantarse()


## Andar, trotar o correr, al ritmo de la velocidad real: así los pies no patinan.
func _marchar(corriendo: bool) -> void:

	var rapidez := Vector2(velocity.x, velocity.z).length()
	var clip := CapaCuerpo.clip_para(rapidez if animacion_actual in CapaCuerpo.PASOS else velocidad, corriendo, sigilo.agachado)
	if bloqueando:
		clip = ANIM_CAMINAR
	if not animation_player.has_animation(clip):
		clip = ANIM_CAMINAR
	if animacion_actual != clip:
		# Los tres ciclos pisan a la vez: se pasa de uno a otro sin cruzar los pies.
		if animacion_actual in CapaCuerpo.PASOS and animation_player.is_playing():
			capa_cuerpo.fase = animation_player.current_animation_position / animation_player.current_animation_length
		_reproducir(clip)
		animation_player.seek(capa_cuerpo.fase * animation_player.current_animation_length)
	else:
		capa_cuerpo.fase = animation_player.current_animation_position / animation_player.current_animation_length
	animation_player.speed_scale = clampf(rapidez / CapaCuerpo.PASOS[clip], 0.45, 2.2) * (-1.0 if capa_cuerpo.atras else 1.0)


## Le cuenta a CapaCuerpo cómo te mueves, para las piernas y las inclinaciones.
func _actualizar_cuerpo() -> void:

	if capa_cuerpo == null:
		return
	var andando := animacion_actual in CapaCuerpo.PASOS
	var golpeando := atacando and ataque_actual and not ataque_actual.cuerpo_entero and is_on_floor()
	var vel := velocity - velocidad_avance if golpeando else velocity
	# Un golpe corto con los pies quietos queda mejor que dar medio paso.
	capa_cuerpo.actualizar(vel, modelo.rotation.y, andando, golpeando and direccion_input != Vector3.ZERO,
		is_on_floor() and not esquivando and not muerto and aturdido <= 0.0)
	# Tirando con el arco, el pecho sube y baja con la mira.
	_apunta = clampf(pivote_camara.rotation.x + 0.08, -0.6, 0.75) if atacando and ataque_actual and ataque_actual.proyectil and _arma_actual().con_mira else 0.0
	capa_cuerpo.apunta = _apunta


# =========================================================
# BLOQUEO Y PARADA
# =========================================================

func _procesar_bloqueo(delta: float) -> void:

	if not Input.is_action_pressed("block"):
		_guardia_seguida = false

	var quiere := (
		Input.is_action_pressed("block")
		and not atacando
		and not esquivando
		and not lanzador.animando()
		and not lanza_escudo.fuera()
		and not muerto
		and aturdido <= 0.0
		and is_on_floor()
		and estamina > 0.0
	)

	if quiere and not bloqueando and sigilo.levantarse():
		bloqueando = true
		tiempo_bloqueo = 1.0 if _guardia_seguida else 0.0
		lanzador.recuperar_ya()
		if capa_defensa:
			capa_defensa.reproducir(_clip_de_arma("anim_bloqueo", "Bloqueo"), true)
		if anim_bloqueo != &"" and animation_player.has_animation(anim_bloqueo):
			animacion_actual = anim_bloqueo
			animation_player.play(anim_bloqueo, 0.08)

	elif not quiere and bloqueando:
		bloqueando = false
		if not esquivando:
			animacion_actual = ""
		if capa_defensa:
			capa_defensa.detener()

	if bloqueando:
		tiempo_bloqueo += delta

	if escudo_visual:
		escudo_visual.visible = bloqueando
		if bloqueando:
			escudo_visual.global_position = global_position + _adelante_modelo() * 0.8
			escudo_visual.global_rotation = Vector3(PI / 2.0, modelo.global_rotation.y, 0.0)


## Animación propia del arma equipada, o la de siempre si no tiene.
func _clip_de_arma(propiedad: StringName, por_defecto: String) -> String:
	var arma := _arma_actual()
	var propia := String(arma.get(propiedad)) if arma else ""
	return lanza_escudo.de_mano(propia) if propia != "" else por_defecto


func _golpe_desde_el_frente(atacante: Node) -> bool:

	if atacante == null or not atacante is Node3D or angulo_bloqueo >= 360.0:
		return true

	var hacia: Vector3 = (atacante as Node3D).global_position - global_position
	hacia.y = 0.0
	if hacia.length() < 0.1:
		return true

	return rad_to_deg(_adelante_modelo().angle_to(hacia.normalized())) <= angulo_bloqueo * 0.5


func _parada(atacante: Node, arma: DatosArma) -> void:

	# Animación de parada: barrido del arma y vuelta a la guardia si sigues bloqueando.
	if capa_defensa:
		capa_defensa.reproducir(_clip_de_arma("anim_parada", "Parry"), false,
			_clip_de_arma("anim_bloqueo", "Bloqueo") if bloqueando else "")

	if atacante and atacante.has_method("recibir_parada"):
		atacante.call("recibir_parada", arma.aturdimiento_parada)

	lanza_escudo.cargar(99)
	_t_tras_parada = TRAS_PARADA
	# Una parada devuelve algo de estamina: premia el buen tiempo.
	estamina = minf(estamina + 15.0, estamina_max)

	_destello_escudo(Color(1.0, 0.95, 0.6))
	agregar_trauma(0.35)
	_hitstop(0.15)

	if hud:
		hud.mostrar_golpe("¡PARADA!  Contraataca")


## Lo llaman las zonas peligrosas del clima.
func sufrir_clima(dano: float, zona: BiomeHazardZone) -> void:
	exposicion.sufrir(dano, zona)


func _aplicar_dano(cantidad: float) -> void:

	vida -= cantidad
	_tiempo_sin_dano = 0.0
	if hud:
		hud.set_vida(vida, vida_max)
	if vida <= 0.0:
		_morir()


func _crear_escudo_visual() -> void:

	var disco := CylinderMesh.new()
	disco.top_radius = 0.7
	disco.bottom_radius = 0.7
	disco.height = 0.03

	material_escudo = StandardMaterial3D.new()
	material_escudo.albedo_color = Color(0.5, 0.75, 1.0, 0.22)
	material_escudo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material_escudo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disco.material = material_escudo

	escudo_visual = MeshInstance3D.new()
	escudo_visual.mesh = disco
	escudo_visual.top_level = true
	escudo_visual.visible = false
	add_child(escudo_visual)


func _destello_escudo(color_destello: Color) -> void:

	if material_escudo == null:
		return

	var normal := Color(0.5, 0.75, 1.0, 0.22)
	color_destello.a = 0.8
	material_escudo.albedo_color = color_destello
	var tween := create_tween()
	tween.tween_property(material_escudo, "albedo_color", normal, 0.25)


## Nodo donde añadir efectos sueltos (números, avisos). Funciona aunque no haya escena principal.
func _escena_actual() -> Node:
	var escena := get_tree().current_scene
	return escena if escena else get_tree().root


# =========================================================
# SUPERVIVENCIA
# =========================================================

## Casillas de la mochila cuando tiene límite. Cada una guarda hasta `pila` objetos iguales.
const CASILLAS := 32
## Sin límite de espacio por ahora. A false vuelven las casillas y las pilas.
var mochila_ilimitada := true
var _t_aviso_lleno := 0.0


static func pila_de(tipo: String) -> int:
	var obj := Catalogo.objeto(tipo)
	return maxi(obj.pila, 1) if obj else 50


## Casillas que ocupa un inventario (cada tipo ocupa ceil(cantidad / pila)).
static func casillas_de(inv: Dictionary) -> int:
	var total := 0
	for tipo in inv:
		var n := int(inv[tipo])
		if n > 0:
			total += ceili(float(n) / float(pila_de(tipo)))
	return total


func casillas_usadas() -> int:
	return casillas_de(inventario)


## Cuántos de `cantidad` caben en la mochila.
func cabe(tipo: String, cantidad: int) -> int:
	if mochila_ilimitada:
		return cantidad
	var p := pila_de(tipo)
	var n := int(inventario.get(tipo, 0))
	var hueco_en_pila := ceili(float(n) / float(p)) * p - n
	var libres := maxi(CASILLAS - casillas_usadas(), 0)
	return mini(cantidad, hueco_en_pila + libres * p)


## Lo llaman los Recogible al pasar por encima. Devuelve cuántos se guardaron (0 = mochila llena).
func recoger(tipo: String, cantidad: int) -> int:
	var n := cabe(tipo, cantidad)
	if n <= 0:
		_avisar_lleno()
		return 0
	inventario[tipo] = inventario.get(tipo, 0) + n
	conocidos[tipo] = true
	if hud:
		hud.mostrar_recogida(tipo, n, inventario[tipo])
		hud.set_inventario(inventario)
	inventario_cambiado.emit()
	return n


## Como recoger, pero lo que no cabe se cae al suelo a tus pies (para no perderlo).
func dar(tipo: String, cantidad: int) -> void:
	var sobra := cantidad - recoger(tipo, cantidad)
	for i in sobra:
		var r := Recogible.crear(tipo, 1, true)
		r.retraso_recoger = 1.5
		_escena_actual().add_child(r)
		r.global_position = global_position + Vector3(randf_range(-0.8, 0.8), -1.2, randf_range(-0.8, 0.8))


func _avisar_lleno() -> void:
	var ahora := Time.get_ticks_msec() / 1000.0
	if hud and ahora - _t_aviso_lleno > 1.5:
		_t_aviso_lleno = ahora
		hud.mostrar_golpe("Mochila llena")


func _quitar(tipo: String, cantidad: int) -> void:
	inventario[tipo] = inventario.get(tipo, 0) - cantidad
	if inventario[tipo] <= 0:
		inventario.erase(tipo)


# =========================================================
# CINTURÓN Y MOCHILA
# =========================================================

## Los primeros huecos son el cinturón: se usan con las teclas 1-9.
const CINTURON := 9
## Qué hay en cada hueco: "arma:<ruta>", el id de un objeto o "". Solo guarda el sitio de cada
## cosa; lo que tienes de verdad está en `armas` e `inventario`.
var huecos: Array[String] = []


static func clave_arma(arma: DatosArma) -> String:
	return "arma:" + arma.resource_path


func hueco(i: int) -> String:
	return huecos[i] if i < huecos.size() else ""


## El arma de una clave, o null si no es un arma o no la tienes.
func arma_de(clave: String) -> DatosArma:
	if clave.begins_with("arma:"):
		for a in armas:
			if clave_arma(a) == clave:
				return a
	return null


## Quita lo que ya no tienes y da sitio a lo nuevo: las armas van al cinturón si queda hueco.
func ordenar_huecos() -> void:
	var faltan := {}
	for a in armas:
		faltan[clave_arma(a)] = true
	for id in inventario:
		faltan[id] = true
	if huecos.size() < CINTURON:
		huecos.resize(CINTURON)
	for i in huecos.size():
		var c := huecos[i]
		if faltan.has(c):
			faltan.erase(c)
		# Un objeto gastado conserva su sitio en el cinturón (si no está ya en otro).
		elif i >= CINTURON or c.begins_with("arma:") or Catalogo.objeto(c) == null or huecos.find(c) != i or inventario.has(c):
			huecos[i] = ""
	for c: String in faltan:
		var i := huecos.find("", 0 if c.begins_with("arma:") else CINTURON)
		if i < 0:
			huecos.append(c)
		else:
			huecos[i] = c
	while huecos.size() > CINTURON and huecos[-1] == "":
		huecos.pop_back()


## Intercambia dos huecos (lo que se arrastra y lo que había donde se suelta).
func mover_hueco(desde: int, hasta: int) -> void:
	if desde == hasta or hueco(desde) == "" or hasta < 0:
		return
	while huecos.size() <= hasta:
		huecos.append("")
	var c := huecos[desde]
	huecos[desde] = huecos[hasta]
	huecos[hasta] = c
	inventario_cambiado.emit()


## Del cinturón a la mochila o al revés, al primer hueco libre.
func mover_rapido(i: int) -> void:
	if i >= CINTURON:
		var libre := huecos.find("")
		if libre >= 0 and libre < CINTURON:
			mover_hueco(i, libre)
	else:
		var libre := huecos.find("", CINTURON)
		mover_hueco(i, libre if libre >= 0 else huecos.size())


## Junta lo de la mochila: armas, comida, herramientas y materiales. El cinturón no se toca.
func ordenar_mochila() -> void:
	var resto := huecos.slice(CINTURON).filter(func(c: String) -> bool: return c != "")
	resto.sort_custom(func(a: String, b: String) -> bool:
		var ca := _categoria(a)
		var cb := _categoria(b)
		return ca < cb if ca != cb else Catalogo.nombre(a) < Catalogo.nombre(b))
	huecos.resize(CINTURON)
	huecos.append_array(resto)
	inventario_cambiado.emit()


static func _categoria(clave: String) -> int:
	if clave.begins_with("arma:"):
		return 0
	var obj := Catalogo.objeto(clave)
	if obj == null:
		return 4
	return 1 if obj.es_comida else (2 if obj.unico else 3)


## Tecla 1-9 o clic derecho: equipa el arma, come la comida o saca el martillo.
func usar_hueco(i: int) -> void:
	var c := hueco(i)
	if c == "":
		return
	var arma := arma_de(c)
	if arma:
		_equipar(armas.find(arma))
		return
	var obj := Catalogo.objeto(c)
	if obj == null:
		return
	var aviso := ""
	if obj.es_comida:
		if comer(c) == "No tienes":
			aviso = "No te queda: " + obj.nombre
	elif c == "martillo":
		menu.cerrar()
		aviso = constructor.alternar()
	elif obj.coloca != "":
		if int(inventario.get(c, 0)) > 0:
			menu.cerrar()
			constructor.colocar_objeto(c)
		else:
			aviso = "No te queda: " + obj.nombre
	else:
		aviso = "%s: sirve para fabricar o construir" % obj.nombre
	if aviso != "" and hud:
		hud.mostrar_golpe(aviso)


## Q: la siguiente arma del cinturón.
func _siguiente_arma() -> void:
	var lista: Array[int] = []
	for i in CINTURON:
		var arma := arma_de(hueco(i))
		if arma:
			lista.append(armas.find(arma))
	if not lista.is_empty():
		_equipar(lista[(lista.find(indice_arma) + 1) % lista.size()])


func _process_supervivencia(delta: float) -> void:
	if _ciclo == null:
		_ciclo = get_tree().get_first_node_in_group("ciclo_dia")
	if _ciclo and hud:
		hud.set_hora(_ciclo.call("texto_hora"), _ciclo.call("es_de_noche"))

	_buscar_interactuable()

	# La comida baja poco a poco: los máximos se recalculan cada frame.
	if estomago and not estomago.ranuras.is_empty():
		_actualizar_maximos()

	# Regeneración de vida: base + lo que den las comidas.
	_tiempo_sin_dano += delta
	if not muerto and vida < vida_max and _tiempo_sin_dano >= retraso_regen_vida:
		var regen := regen_vida_base + (estomago.regen_vida() if estomago else 0.0)
		vida = minf(vida + regen * delta, vida_max)
		if hud:
			hud.set_vida(vida, vida_max)


## El objeto usable con E más cercano (puertas). Muestra el aviso en el HUD.
func _buscar_interactuable() -> void:
	var mejor: Node3D = null
	var mejor_d := RADIO_INTERACCION
	for nodo in get_tree().get_nodes_in_group("interactuables"):
		var n3 := nodo as Node3D
		if n3 == null:
			continue
		var d := (n3.global_position + Vector3(0, 1.4, 0)).distance_to(global_position)
		if d < mejor_d:
			mejor_d = d
			mejor = n3
	_interactuable = mejor
	if hud:
		var texto := ""
		if mejor and mejor.has_meta("estacion"):
			texto = "%s: %s" % [Controles.tecla("interactuar"), "cocinar" if mejor.get_meta("estacion") == "fogata" else "usar el banco de trabajo"]
		elif mejor:
			texto = String(mejor.call("texto_interaccion"))
		hud.set_interaccion(texto)


## Vida y estamina que han dado los jefes absorbidos (las calcula Dificultad.mejoras).
var mejora_jefes := Vector2.ZERO


## Lo que se gana de más también se recupera en el acto.
func fijar_mejora_jefes(nueva: Vector2) -> void:
	var gana := (nueva - mejora_jefes).max(Vector2.ZERO)
	mejora_jefes = nueva
	_actualizar_maximos()
	if not muerto:
		vida = minf(vida + gana.x, vida_max)
		estamina = minf(estamina + gana.y, estamina_max)
	if hud:
		hud.set_vida(vida, vida_max)


func _escribir_arma() -> void:
	var arma := _arma_actual()
	if arma:
		hud.set_arma("%s  ·  nivel %d" % [arma.nombre, dominio.nivel(arma)])


func _al_subir_arma(arma: DatosArma, nivel: int, nuevas: Array[MejoraMaestria]) -> void:
	_escribir_arma()
	if nuevas.is_empty():
		hud.mostrar_golpe("%s: nivel %d" % [arma.nombre, nivel])
		return
	var texto := "%s: nivel %d" % [arma.nombre, nivel]
	for m in nuevas:
		texto += "\nNuevo %s: %s" % ["estilo" if m.ranura == "estilo" else "movimiento", m.nombre]
	hud.avisar(texto + "\nPulsa %s para verlo y elegirlo" % Controles.tecla("maestria"))


func _actualizar_maximos() -> void:
	vida_max = vida_base + mejora_jefes.x + (estomago.bonus_vida() if estomago else 0.0)
	estamina_max = estamina_base + mejora_jefes.y + (estomago.bonus_estamina() if estomago else 0.0)
	vida = minf(vida, vida_max)
	estamina = minf(estamina, estamina_max)
	if hud:
		hud.set_vida(vida, vida_max)
		hud.set_estamina(estamina, estamina_max)


## Come un objeto del inventario. Devuelve "" si se comió, o el motivo si no.
func comer(tipo: String) -> String:
	if inventario.get(tipo, 0) <= 0:
		return "No tienes"
	var datos := Catalogo.objeto(tipo)
	var motivo := estomago.comer(datos)
	if motivo != "":
		if hud:
			hud.mostrar_golpe(motivo)
		return motivo
	_quitar(tipo, 1)
	# Al comer se recupera de golpe lo que la comida añade.
	vida = minf(vida + datos.vida, vida_max)
	estamina = minf(estamina + datos.estamina, estamina_max)
	if hud:
		hud.mostrar_golpe("Comes: " + datos.nombre)
		hud.set_inventario(inventario)
		hud.set_vida(vida, vida_max)
	inventario_cambiado.emit()
	return ""


## Estaciones de fabricación a menos de RADIO_ESTACION ("banco", "fogata"...).
func estaciones_cerca() -> Array[String]:
	var lista: Array[String] = []
	for nodo in get_tree().get_nodes_in_group("estaciones"):
		var n3 := nodo as Node3D
		if n3 and n3.global_position.distance_to(global_position) <= RADIO_ESTACION:
			var nombre_est := String(n3.get_meta("estacion", ""))
			if nombre_est != "" and not n3.get_meta("apagada", false) and not nombre_est in lista:
				lista.append(nombre_est)
	return lista


## Lo que hay para fabricar y construir: la mochila, o todo sin límite si `materiales_ilimitados`.
## Los objetos únicos (martillo...) siempre son los que tienes de verdad.
func materiales() -> Dictionary:
	if not materiales_ilimitados:
		return inventario
	var todo := inventario.duplicate()
	for obj in Catalogo.objetos():
		if not obj.unico:
			todo[obj.id] = 999999
	return todo


## Gasta lo que cuesta algo (una receta o una pieza). Con materiales ilimitados no gasta nada.
func pagar(coste: Dictionary) -> void:
	if materiales_ilimitados:
		return
	for id in coste:
		_quitar(id, coste[id])


## Recetas que ya conoces (has tenido alguno de sus ingredientes) y no has agotado.
func recetas_visibles() -> Array[DatosReceta]:
	var lista: Array[DatosReceta] = []
	for r in Catalogo.recetas():
		if r.arma and r.arma in armas:
			continue
		var res := Catalogo.objeto(r.resultado)
		if res and res.unico and inventario.get(r.resultado, 0) > 0:
			continue
		for id in r.ingredientes:
			if materiales_ilimitados or conocidos.has(id):
				lista.append(r)
				break
	return lista


## Todas las armas del juego, las tengas o no.
static func armas_del_juego() -> Array[DatosArma]:
	if not _todas_las_armas.is_empty():
		return _todas_las_armas
	var lista: Array[DatosArma] = []
	for archivo in ResourceLoader.list_directory("res://armas"):
		if archivo.ends_with(".tres"):
			var arma := load("res://armas/" + archivo) as DatosArma
			if arma:
				lista.append(arma)
	_todas_las_armas = lista
	return lista


static var _todas_las_armas: Array[DatosArma] = []


## Da todas las armas que falten y las sube todas al nivel máximo (botón de Ajustes).
func desbloquear_armas() -> void:
	for arma in armas_del_juego():
		if not arma in armas:
			armas.append(arma)
		dominio.al_maximo(arma)
	if hud:
		_escribir_arma()
	inventario_cambiado.emit()


## Fabrica una receta. Todo o nada: primero se comprueba, luego se gasta y se entrega.
func fabricar(receta: DatosReceta) -> String:
	var motivo := Catalogo.motivo_no_fabricable(receta, materiales(), estaciones_cerca(), armas)
	if motivo != "":
		if hud:
			hud.mostrar_golpe(motivo)
		return motivo

	# Todo o nada: se comprueba que el resultado quepa contando lo que liberan los ingredientes.
	if not receta.arma and not mochila_ilimitada:
		var simulado := inventario.duplicate()
		if not materiales_ilimitados:
			for id in receta.ingredientes:
				simulado[id] = int(simulado.get(id, 0)) - receta.ingredientes[id]
		simulado[receta.resultado] = int(simulado.get(receta.resultado, 0)) + receta.cantidad
		if casillas_de(simulado) > CASILLAS:
			if hud:
				hud.mostrar_golpe("Mochila llena")
			return "Mochila llena"

	pagar(receta.ingredientes)

	if receta.arma:
		armas.append(receta.arma)
		_equipar(armas.size() - 1)
		if hud:
			ordenar_huecos()
			var tecla := huecos.find(clave_arma(receta.arma)) + 1
			hud.mostrar_golpe("¡Nueva arma: %s! (%s)" % [receta.arma.nombre, "tecla %d" % tecla if tecla <= CINTURON else "en la mochila"])
	else:
		inventario[receta.resultado] = inventario.get(receta.resultado, 0) + receta.cantidad
		conocidos[receta.resultado] = true
		if hud:
			hud.mostrar_recogida(receta.resultado, receta.cantidad, inventario[receta.resultado])

	if hud:
		hud.set_inventario(inventario)
	inventario_cambiado.emit()
	return ""
