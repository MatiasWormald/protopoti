class_name Enemigo
extends CharacterBody3D
## Enemigo cuerpo a cuerpo con IA por estados:
##   PATRULLA -> SOSPECHA (?) -> ALERTA (!) -> PERSEGUIR -> PREPARAR (aviso: brillan los ojos) -> ATACAR -> RECUPERAR
##   Si te pierde de vista: BUSCAR (?) en tu última posición conocida y luego vuelve a patrullar.
## Percepción justa: ve en un cono delante suyo, no ve a través de paredes (raycast),
## tarda un instante en reaccionar y solo persigue lo que vio por última vez.
## Como mucho `max_atacantes` enemigos atacan a la vez; el resto te rodea esperando turno.
## Si recibe suficiente daño seguido ("aguante") queda ATURDIDO y se cancela su ataque.
## El cuerpo se crea por código; cuando tengas modelos, pon tu .glb como hijo
## y desactiva `cuerpo_provisional`.
## Las variantes (Bandido, Bruto, Acechador) son la misma escena con otros valores.
## Una PARADA del jugador lo deja aturdido y EXPUESTO: el siguiente golpe es crítico.
## Los ataques imparables (ojos morados) no se pueden bloquear ni parar: hay que esquivarlos.

## Más lejos que esto, un enemigo tranquilo se queda quieto sin calcular nada.
const DISTANCIA_DORMIR := 46.0
## Más lejos que esto, el modelo se anima a menos imágenes por segundo y no da sombra.
const DISTANCIA_ANIM_COMPLETA := 22.0

enum Estado { PATRULLA, ALERTA, PERSEGUIR, BUSCAR, PREPARAR, ATACAR, RECUPERAR, ATURDIDO, MUERTO, ATRAIDO, SOSPECHA }

@export var nombre_enemigo: String = "Bandido"

@export_group("Vida")
@export var vida_max: float = 60.0
## Daño acumulado necesario para aturdirlo (cancela su ataque).
@export var aguante: float = 20.0
@export var tiempo_aturdido: float = 0.6
@export var tiempo_reaparecer: float = 8.0
## Cuánto aguanta el tirón del arpón: 0 = llega hasta ti, 1 = no se mueve del sitio.
@export_range(0.0, 1.0, 0.05) var resistencia_tiron: float = 0.0

@export_group("Movimiento")
@export var velocidad_caminar: float = 1.5
@export var velocidad_perseguir: float = 3.5
@export var velocidad_giro: float = 6.0
## Distancia a la que te detecta mientras patrulla.
@export var rango_vision: float = 14.0
## En combate te sigue viendo hasta esta distancia (mayor que rango_vision para no parpadear).
@export var rango_olvidar: float = 22.0
@export var radio_patrulla: float = 5.0
@export var gravedad: float = 9.8
@export var friccion: float = 6.0

@export_group("Percepción")
## Ángulo del cono de visión mientras patrulla (en combate ve en 360°).
@export_range(10.0, 360.0, 5.0) var angulo_vision: float = 140.0
## A esta distancia te nota aunque estés detrás (te oye).
@export var radio_oido: float = 2.5
## Cada cuánto mira (segundos). Mirar cada frame es caro e innecesario.
@export var intervalo_percepcion: float = 0.12
## Tiempo entre verte y empezar a perseguirte (deja reaccionar al jugador).
@export var tiempo_reaccion: float = 0.4
## Tiempo buscándote en tu última posición antes de rendirse.
@export var tiempo_busqueda: float = 4.0

@export_group("Grupo")
## Máximo de enemigos atacando a la vez (los demás rodean).
@export var max_atacantes: int = 2
## Distancia a la que rodea al jugador mientras espera turno.
@export var distancia_rodear: float = 3.5
## Distancia mínima que intenta mantener con otros enemigos.
@export var radio_separacion: float = 1.6

@export_group("Ataque")
@export var rango_ataque: float = 1.8
@export var dano: float = 12.0
@export var empuje: float = 6.0
## Tiempo de aviso antes del golpe: es la ventana para esquivar.
@export var tiempo_preparar: float = 0.6
@export var duracion_ataque: float = 0.35
## Momento del golpe dentro de duracion_ataque (0 a 1).
@export_range(0.0, 1.0) var momento_golpe: float = 0.35
## Embestida hacia delante al atacar.
@export var avance_ataque: float = 5.0
@export var radio_golpe: float = 1.3
@export_range(10.0, 360.0, 5.0) var arco_golpe: float = 120.0
## Tiempo vulnerable tras atacar: es la ventana para contraatacar.
@export var tiempo_recuperar: float = 0.8
## Cuántos ataques seguidos hace antes de recuperarse (combo del enemigo).
@export var golpes_por_combo: int = 1
## Probabilidad (0-1) de que un ataque sea imparable (ojos morados, hay que esquivar).
@export_range(0.0, 1.0, 0.05) var probabilidad_imparable: float = 0.0
@export var color_imparable: Color = Color(0.8, 0.2, 1.0)

@export_group("Aspecto")
@export var cuerpo_provisional: bool = true
@export var escala: float = 1.0
@export var color: Color = Color(0.35, 0.4, 0.3)
@export var color_ojos: Color = Color(1.0, 0.2, 0.1)

@export_group("Modelo")
## Modelo 3D con esqueleto (.glb). Si lo pones, sustituye al cuerpo provisional.
## Se anima por código: respira, camina, levanta los brazos al preparar y golpea al atacar.
@export var escena_modelo: PackedScene
@export var escala_modelo: float = 1.0
## Giro del modelo en grados si no mira hacia delante (+Z).
@export var giro_modelo: float = 0.0
## Posición de los ojos en el modelo (metros, ejes de Godot), para el brillo de aviso.
@export var posicion_ojos: Vector3 = Vector3(0.064, 2.75, 0.25)
@export var tamano_ojos: Vector3 = Vector3(0.06, 0.018, 0.02)
## Altura del modelo en metros (para el marcador de objetivo fijado).
@export var altura_modelo: float = 3.2

## Ha muerto (los jefes suben la dificultad con esto).
signal derrotado

var es_jefe := false
## Cooperativo: quién es (el mismo número en todos los ordenadores) y si lo mueve otro jugador.
var id_red := Vector3i.ZERO
var marioneta := false
## Segundos sin noticias de quien lo mueve.
var sin_noticias := 0.0
var _pos_red := Vector3.ZERO
var _giro_red := 0.0
## Siempre sabe dónde está el jugador (oleadas del mundo de prueba).
var acosador := false
## De qué bioma es. Decide cuánto lo multiplica la dificultad; null = no se multiplica.
var bioma: BiomeData
var _vida_base := 0.0
var _dano_base := 0.0

var estado: Estado = Estado.PATRULLA
var tiempo_estado := 0.0
var vida: float
var muerto := false
var dano_acumulado := 0.0
## El ataque actual no se puede bloquear (lo lee el jugador).
var imparable := false
## Aturdido por una parada: el siguiente golpe que reciba es crítico (lo lee el jugador).
var expuesto := false
var duracion_aturdido_actual := 0.6
var golpe_hecho := false
var golpes_restantes := 0
var posicion_inicial: Vector3
var destino_patrulla: Vector3
var empuje_actual := Vector3.ZERO
var _vel_atraccion := Vector3.ZERO
var _t_atraccion := 0.0
var _aturdido_al_caer := 0.9

# Pizarra (blackboard) de percepción: la escribe _percibir(), la leen los estados.
var puede_ver := false
var ultima_pos_conocida := Vector3.ZERO
var _t_percepcion := 0.0
var _signo_rodeo := 1.0
var aviso: Label3D

## Altura del marcador de "objetivo fijado" (lo lee el jugador).
var altura_marcador := 2.6

var jugador: Node3D

# Partes del cuerpo provisional
var raiz_visual: Node3D
var brazo: Node3D
var material_cuerpo: StandardMaterial3D
var material_ojos: StandardMaterial3D
var etiqueta: Label3D
## Metros a los que se lee la etiqueta.
const VER_ETIQUETA := 25.0
var _golpeado := false

## Cuánto cree que hay alguien (0-1): desde DUDA mira hacia allí, en 1 te descubre. Se llena al verte u oírte.
var sospecha := 0.0
const DUDA := 0.3
const COLOR_DUDA := Color(1.0, 0.85, 0.2)
const COLOR_VISTO := Color(1.0, 0.35, 0.25)
## En una marioneta: número del jugador que tiene en la cabeza.
var mira_a := 0
## Un golpe por sorpresa solo cuenta una vez.
var _t_sorpresa := 0.0

## Agua por encima de esto (desde los pies) y ya no hace pie: flota y vuelve a su sitio.
const HACE_PIE := 1.25
var _tierra: Node
var _t_agua := 0.0
var _hondura := 0.0
var _hondo_delante := false

## Cada cuánto se nota el sangrado.
const PULSO_SANGRE := 0.5
var _sangra := 0.0
var _t_sangra := 0.0
var _pulso_sangre := 0.0
var _frena := 0.0
var _t_frena := 0.0


func _ready() -> void:

	add_to_group("enemigos")

	_vida_base = vida_max
	_dano_base = dano
	vida = vida_max
	if bioma and Dificultad.activa:
		aplicar_dificultad()
		Dificultad.activa.cambio.connect(func(_t: String) -> void: aplicar_dificultad())
	posicion_inicial = global_position
	destino_patrulla = posicion_inicial
	altura_marcador = 2.6 * escala

	_crear_colision()
	for j in get_tree().get_nodes_in_group("jugador"):
		if j.is_node_ready():
			j.call("ignorar_en_camara", self)
	tree_exiting.connect(func() -> void:
		for j in get_tree().get_nodes_in_group("jugador"):
			j.call("atender_en_camara", self))

	if escena_modelo:
		_crear_modelo()
	elif cuerpo_provisional:
		_crear_cuerpo()

	etiqueta = Label3D.new()
	etiqueta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	etiqueta.position.y = maxf(2.3 * escala, altura_marcador + 0.1)
	if es_jefe:
		etiqueta.modulate = Color(1.0, 0.8, 0.35)
		etiqueta.font_size = 84
	etiqueta.font_size = 60
	etiqueta.outline_size = 14
	# Crece hacia arriba: así no tapa la cabeza.
	etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	etiqueta.visible = false
	add_child(etiqueta)

	aviso = Label3D.new()
	aviso.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	aviso.position.y = 3.9 * escala
	aviso.font_size = 96
	aviso.outline_size = 14
	aviso.modulate = Color(1, 0.85, 0.2)
	aviso.visible = false
	add_child(aviso)

	# Repartir la percepción entre frames y el sentido de rodeo entre enemigos.
	_t_percepcion = randf() * intervalo_percepcion
	_signo_rodeo = 1.0 if randf() < 0.5 else -1.0


# =========================================================
# CICLO
# =========================================================

func _physics_process(delta: float) -> void:

	if jugador == null or not is_instance_valid(jugador):
		jugador = get_tree().get_first_node_in_group("jugador") as Node3D

	if marioneta:
		_seguir_red(delta)
		return

	# Dormido: patrullando lejos del jugador no gasta ni física ni IA.
	if estado == Estado.PATRULLA and _distancia_jugador() > DISTANCIA_DORMIR:
		velocity = Vector3.ZERO
		return

	if not is_on_floor():
		velocity.y -= gravedad * delta

	tiempo_estado += delta
	empuje_actual = empuje_actual.lerp(Vector3.ZERO, friccion * delta)

	_t_sorpresa -= delta
	_t_percepcion -= delta
	if _t_percepcion <= 0.0 and not muerto:
		_t_percepcion = intervalo_percepcion
		if Red.en_linea():
			_elegir_jugador()
		_percibir()
		_refrescar_etiqueta()

	var deseada := Vector3.ZERO

	match estado:
		Estado.PATRULLA:
			deseada = _patrullar()
		Estado.SOSPECHA:
			deseada = _sospechar(delta)
		Estado.ALERTA:
			_alerta(delta)
		Estado.PERSEGUIR:
			deseada = _perseguir(delta)
		Estado.BUSCAR:
			deseada = _buscar(delta)
		Estado.PREPARAR:
			_preparar(delta)
		Estado.ATACAR:
			_atacar()
		Estado.RECUPERAR:
			if tiempo_estado >= tiempo_recuperar:
				_cambiar_estado(Estado.PERSEGUIR)
		Estado.ATURDIDO:
			if tiempo_estado >= duracion_aturdido_actual:
				_cambiar_estado(Estado.PERSEGUIR)
		Estado.MUERTO:
			pass
		Estado.ATRAIDO:
			deseada = _volar_atraido()

	deseada = _respetar_agua(deseada, delta)
	deseada *= _pasar_efectos(delta)
	velocity.x = deseada.x + empuje_actual.x
	velocity.z = deseada.z + empuje_actual.z

	move_and_slide()


# =========================================================
# AGUA
# =========================================================

func _sabe_nadar() -> bool:
	return false


## No se mete donde no hace pie: se queda en la orilla mirándote. Si lo tiran al agua, flota y vuelve.
func _respetar_agua(deseada: Vector3, delta: float) -> Vector3:
	if _sabe_nadar():
		return deseada
	_t_agua -= delta
	if _t_agua <= 0.0:
		_t_agua = 0.2
		if _tierra == null or not is_instance_valid(_tierra):
			_tierra = get_tree().get_first_node_in_group("generador_mundo")
		_hondura = 0.0
		_hondo_delante = false
		if _tierra and _tierra.has_method("nivel_agua_en"):
			var p := global_position
			var nivel := float(_tierra.call("nivel_agua_en", p.x, p.z))
			# Lejos del agua no hace falta mirar nada más.
			if p.y < nivel + 2.5:
				_hondura = nivel - p.y
				if deseada.length() > 0.1:
					var q := p + Vector3(deseada.x, 0.0, deseada.z).normalized() * 1.8
					_hondo_delante = nivel - float(_tierra.call("altura_en", q.x, q.z)) > HACE_PIE
	if _hondura > HACE_PIE:
		velocity.y = lerpf(velocity.y, clampf((_hondura - HACE_PIE) * 5.0, -1.0, 3.0), 1.0 - exp(-14.0 * delta))
		if estado in [Estado.ATURDIDO, Estado.MUERTO, Estado.ATRAIDO]:
			return deseada
		var casa := posicion_inicial - global_position
		casa.y = 0.0
		return casa.normalized() * velocidad_caminar
	if _hondo_delante and estado != Estado.ATRAIDO:
		return Vector3.ZERO
	return deseada


# =========================================================
# COOPERATIVO
# =========================================================

## Va a por el jugador en pie más cercano, sin cambiar de idea por unos centímetros.
func _elegir_jugador() -> void:
	var mejor: Node3D = null
	var mejor_d := INF
	for j: Node3D in get_tree().get_nodes_in_group("jugadores"):
		if j.get("muerto"):
			continue
		var d := global_position.distance_to(j.global_position) - (2.5 if j == jugador else 0.0)
		if d < mejor_d:
			mejor_d = d
			mejor = j
	if mejor:
		jugador = mejor


func describir() -> Array:
	return [global_position, rotation.y, int(estado), vida, vida_max, expuesto, imparable, velocity,
		sospecha, int(jugador.get("peer")) if jugador is JugadorRemoto else Red.mi_numero()]


## [id, posición, giro, estado, vida, vida máxima, expuesto, imparable, velocidad, sospecha, a quién mira]
func recibir_estado(d: Array) -> void:
	if d.size() != 11 or not (d[1] as Vector3).is_finite():
		return
	sin_noticias = 0.0
	_pos_red = d[1]
	_giro_red = float(d[2])
	imparable = bool(d[7])
	velocity = d[8]
	sospecha = clampf(float(d[9]), 0.0, 1.0)
	mira_a = int(d[10])
	var nuevo := clampi(int(d[3]), 0, Estado.SOSPECHA) as Estado
	if nuevo != estado and nuevo != Estado.MUERTO:
		_cambiar_estado(nuevo)
	expuesto = bool(d[6])
	vida_max = maxf(float(d[5]), 1.0)
	vida = clampf(float(d[4]), 0.0, vida_max)


func _seguir_red(delta: float) -> void:
	sin_noticias += delta
	tiempo_estado += delta
	_t_sorpresa -= delta
	if muerto:
		return
	jugador = get_tree().get_first_node_in_group("jugador") as Node3D
	var f := 1.0 - exp(-12.0 * delta)
	global_position = _pos_red if global_position.distance_to(_pos_red) > 8.0 else global_position.lerp(_pos_red, f)
	rotation.y = lerp_angle(rotation.y, _giro_red, f)
	_t_percepcion -= delta
	if _t_percepcion <= 0.0:
		_t_percepcion = 0.2
		_refrescar_etiqueta()


func hacer_marioneta() -> void:
	if not marioneta:
		marioneta = true
		_pos_red = global_position
		_giro_red = rotation.y
		sin_noticias = 0.0


## Quien lo movía se ha ido: sigue desde donde estaba, con la vida que le quedaba.
func tomar_control() -> void:
	if marioneta:
		marioneta = false
		posicion_inicial = global_position
		destino_patrulla = global_position
		velocity = Vector3.ZERO
		_cambiar_estado(Estado.PATRULLA)


func _cambiar_estado(nuevo: Estado) -> void:

	estado = nuevo
	expuesto = false
	tiempo_estado = 0.0

	if aviso:
		aviso.visible = nuevo in [Estado.ALERTA, Estado.BUSCAR, Estado.SOSPECHA]
		aviso.modulate = COLOR_VISTO if nuevo == Estado.ALERTA else COLOR_DUDA
		aviso.text = "!" if nuevo == Estado.ALERTA else "?"

	match nuevo:

		Estado.PREPARAR:
			if not marioneta:
				imparable = randf() < probabilidad_imparable
			_brillo_ojos(true)
			# Levanta el arma por encima de la cabeza.
			_mover_brazo(-200.0, tiempo_preparar * 0.8)
			_inclinar(-12.0, tiempo_preparar)

		Estado.ATACAR:
			golpe_hecho = false
			empuje_actual = _adelante() * avance_ataque
			# Tajo hacia delante y abajo.
			_mover_brazo(-70.0, duracion_ataque * 0.5)
			_inclinar(15.0, duracion_ataque * 0.4)

		Estado.RECUPERAR, Estado.PERSEGUIR, Estado.PATRULLA, Estado.ALERTA, Estado.BUSCAR, Estado.SOSPECHA:
			_brillo_ojos(false)
			_mover_brazo(0.0, 0.3)
			_inclinar(0.0, 0.3)

		Estado.ATRAIDO:
			# Sale despedido de frente, con el cuerpo vencido hacia el tirón.
			_brillo_ojos(false)
			_mover_brazo(-110.0, 0.12)
			_inclinar(32.0, 0.12)

		Estado.ATURDIDO:
			_brillo_ojos(false)
			_mover_brazo(20.0, 0.1)
			_inclinar(-20.0, 0.1)


# =========================================================
# ESTADOS
# =========================================================

func _jugador_disponible() -> bool:
	return jugador != null and not jugador.get("muerto")


## Ajusta vida y ataque a la dificultad de su tier. Si está herido, conserva la proporción.
func aplicar_dificultad() -> void:
	if muerto or Dificultad.activa == null:
		return
	var parte := vida / vida_max
	vida_max = roundf(_vida_base * Dificultad.activa.vida_de(bioma) * Red.factor_vida(es_jefe))
	dano = _dano_base * Dificultad.activa.dano_de(bioma)
	vida = vida_max * parte


func _distancia_jugador() -> float:
	if jugador == null:
		return INF
	return global_position.distance_to(jugador.global_position)


func _patrullar() -> Vector3:

	if puede_ver:
		_cambiar_estado(Estado.ALERTA)
		return Vector3.ZERO
	if sospecha >= DUDA:
		_cambiar_estado(Estado.SOSPECHA)
		return Vector3.ZERO

	var hacia := destino_patrulla - global_position
	hacia.y = 0.0

	# Al llegar, esperar un poco y elegir otro punto.
	if hacia.length() < 0.5:
		if tiempo_estado > 2.0:
			var angulo := randf() * TAU
			destino_patrulla = posicion_inicial + Vector3(cos(angulo), 0, sin(angulo)) * randf() * radio_patrulla
			tiempo_estado = 0.0
		return Vector3.ZERO

	_girar_hacia(hacia, get_physics_process_delta_time())
	return hacia.normalized() * velocidad_caminar


## Algo ha visto u oído: se para, mira hacia allí y, si la cosa sigue, se acerca a comprobarlo.
func _sospechar(delta: float) -> Vector3:

	if puede_ver:
		_cambiar_estado(Estado.ALERTA)
		return Vector3.ZERO
	if sospecha <= 0.02 and tiempo_estado > 1.5:
		destino_patrulla = posicion_inicial
		_cambiar_estado(Estado.PATRULLA)
		return Vector3.ZERO

	var hacia := ultima_pos_conocida - global_position
	hacia.y = 0.0
	if hacia.length() < 1.6 or not _va_a_mirar():
		# Ya está donde creía: mira a un lado y a otro.
		if hacia.length() >= 1.6 and tiempo_estado < 2.0:
			_girar_hacia(hacia, delta * 0.6)
		else:
			rotation.y += sin(tiempo_estado * 1.6) * 1.1 * delta
		return Vector3.ZERO
	_girar_hacia(hacia, delta * 0.6)
	return hacia.normalized() * velocidad_caminar if tiempo_estado > 1.2 else Vector3.ZERO


## Los animales no se acercan a mirar (ver Animal).
func _va_a_mirar() -> bool:
	return true


func _alerta(delta: float) -> void:

	# Mira hacia donde te vio y reacciona tras un instante.
	var hacia := ultima_pos_conocida - global_position
	hacia.y = 0.0
	_girar_hacia(hacia, delta)

	if tiempo_estado >= tiempo_reaccion:
		_cambiar_estado(Estado.PERSEGUIR if puede_ver else Estado.BUSCAR)


func _perseguir(delta: float) -> Vector3:

	if not _jugador_disponible():
		destino_patrulla = posicion_inicial
		_cambiar_estado(Estado.PATRULLA)
		return Vector3.ZERO

	# Te perdió de vista: ir a tu última posición conocida (no a la real).
	if not puede_ver:
		sospecha = 0.5
		_cambiar_estado(Estado.BUSCAR)
		return Vector3.ZERO

	var hacia := jugador.global_position - global_position
	hacia.y = 0.0
	var distancia := hacia.length()
	_girar_hacia(hacia, delta)

	var hay_turno := _atacantes_activos() < max_atacantes

	if distancia <= rango_ataque and hay_turno:
		golpes_restantes = golpes_por_combo
		_cambiar_estado(Estado.PREPARAR)
		return Vector3.ZERO

	# Sin turno: rodear al jugador a cierta distancia esperando su oportunidad.
	if not hay_turno and distancia <= distancia_rodear + 1.0:
		var tangente := Vector3(-hacia.z, 0.0, hacia.x).normalized() * _signo_rodeo
		var radial := hacia.normalized() * clampf(distancia - distancia_rodear, -1.0, 1.0)
		var rodeo := (tangente * 0.7 + radial).normalized() * velocidad_caminar
		return rodeo + _separacion() * velocidad_caminar

	return (hacia.normalized() + _separacion() * 0.6).normalized() * velocidad_perseguir


func _buscar(delta: float) -> Vector3:

	if puede_ver:
		_cambiar_estado(Estado.PERSEGUIR)
		return Vector3.ZERO

	if tiempo_estado >= tiempo_busqueda:
		sospecha = 0.0
		destino_patrulla = posicion_inicial
		_cambiar_estado(Estado.PATRULLA)
		return Vector3.ZERO

	var hacia := ultima_pos_conocida - global_position
	hacia.y = 0.0

	# Llegó: mirar alrededor.
	if hacia.length() < 1.0:
		rotation.y += 1.5 * delta
		return Vector3.ZERO

	_girar_hacia(hacia, delta)
	return (hacia.normalized() + _separacion() * 0.5).normalized() * velocidad_perseguir * 0.8


# =========================================================
# PERCEPCIÓN Y GRUPO
# =========================================================

func _en_combate() -> bool:
	return estado in [Estado.PERSEGUIR, Estado.BUSCAR, Estado.PREPARAR,
		Estado.ATACAR, Estado.RECUPERAR, Estado.ATURDIDO, Estado.ATRAIDO]


## Lo que se sabe del jugador que tiene cerca (también vale para los demás jugadores).
func _del_jugador(que: StringName, si_no: Variant) -> Variant:
	var v: Variant = jugador.get(que) if jugador else null
	return si_no if v == null else v


## De lo barato a lo caro: distancia, cono de visión y por último un raycast.
## De pie, verte es verte. Agachado se va llenando `sospecha`; oírte cerca solo le hace ir a mirar.
func _percibir() -> void:

	puede_ver = false
	if not _jugador_disponible():
		sospecha = 0.0
		return

	var hacia := jugador.global_position - global_position
	if acosador:
		# Viene desde cualquier sitio, pero para golpear sí tiene que verte.
		ultima_pos_conocida = jugador.global_position
		puede_ver = hacia.length() > rango_ataque or _linea_de_vision()
		return

	var agachado: bool = _del_jugador(&"agachado", false)
	var te_busca := estado == Estado.BUSCAR
	var atento := (_en_combate() and not te_busca) or estado == Estado.ALERTA
	if atento or (te_busca and not agachado):
		puede_ver = _ve(hacia, agachado)
		if puede_ver:
			ultima_pos_conocida = jugador.global_position
			sospecha = 1.0
		return

	var dt := intervalo_percepcion
	if _ve(hacia, agachado):
		if not agachado:
			sospecha = 1.0
			puede_ver = true
			ultima_pos_conocida = jugador.global_position
			return
		var cerca := 1.0 - clampf(hacia.length() / rango_vision, 0.0, 1.0)
		var vista: float = _del_jugador(&"visibilidad", 1.0)
		sospecha += (1.1 + 5.0 * cerca * cerca) * lerpf(0.25, 1.0, vista) * (1.8 if te_busca else 1.0) * dt
		ultima_pos_conocida = jugador.global_position
		if sospecha >= 1.0:
			sospecha = 1.0
			puede_ver = true
	elif _oye(hacia.length()):
		# De oídas no llega a descubrirte, pero va a mirar.
		sospecha = maxf(sospecha, minf(sospecha + 1.6 * dt, 0.6))
		ultima_pos_conocida = jugador.global_position
	else:
		sospecha = maxf(sospecha - 0.4 * dt, 0.0)


func _ve(hacia: Vector3, agachado: bool) -> bool:
	var rango := rango_olvidar if _en_combate() else rango_vision
	if agachado:
		rango *= lerpf(0.4, 1.0, float(_del_jugador(&"visibilidad", 1.0)))
	var clima := BiomeHazardController.active
	if clima:
		# La hojarasca te delata y la niebla te esconde.
		rango = minf(rango * clima.noise_multiplier, maxf(clima.current_visibility * 0.8, 6.0))
	if hacia.length_squared() > rango * rango:
		return false

	# Fuera de combate solo ve hacia delante (salvo que estés pegado).
	var plano := Vector3(hacia.x, 0.0, hacia.z)
	var alrededor := _en_combate() and not (agachado and estado == Estado.BUSCAR)
	if not alrededor and plano.length() > (1.1 if agachado else radio_oido) and angulo_vision < 360.0:
		if rad_to_deg(_adelante().angle_to(plano.normalized())) > angulo_vision * 0.5:
			return false
	return _linea_de_vision()


## Los pasos y los golpes se oyen aunque no te vea. La hojarasca seca los hace llegar más lejos.
func _oye(distancia: float) -> bool:
	var ruido: float = _del_jugador(&"ruido", 0.0)
	var clima := BiomeHazardController.active
	return distancia < ruido * (clima.noise_multiplier if clima else 1.0)


## Todavía no sabe que estás ahí: un golpe ahora le pilla por sorpresa.
func desprevenido() -> bool:
	return not muerto and not acosador and _t_sorpresa <= 0.0 and estado in [Estado.PATRULLA, Estado.SOSPECHA]


## El jugador de este ordenador le ha llamado la atención (para el indicador de sigilo).
func te_nota() -> bool:
	if muerto or (sospecha < 0.04 and not _en_combate() and estado != Estado.ALERTA):
		return false
	if marioneta:
		return mira_a == Red.mi_numero()
	return jugador != null and jugador.is_in_group("jugador")


## Raycast a la cabeza y al pecho del jugador; basta con ver uno de los dos.
func _linea_de_vision() -> bool:

	var espacio := get_world_3d().direct_space_state
	var ojos := global_position + Vector3.UP * (1.7 * escala)
	var excluir: Array[RID] = [get_rid()]
	for otro in get_tree().get_nodes_in_group("enemigos"):
		if otro is CollisionObject3D:
			excluir.append((otro as CollisionObject3D).get_rid())

	# Agachado asomas menos: una roca o un muro bajo te tapan.
	for altura: float in ([0.1, -0.6] if _del_jugador(&"agachado", false) else [1.0, 0.2]):
		var consulta := PhysicsRayQueryParameters3D.create(ojos, jugador.global_position + Vector3.UP * altura)
		consulta.exclude = excluir
		var golpe := espacio.intersect_ray(consulta)
		if golpe.is_empty() or golpe.collider == jugador:
			return true

	return false


## Cuántos enemigos (aparte de este) están preparando o lanzando un ataque.
func _atacantes_activos() -> int:
	var cuenta := 0
	for otro in get_tree().get_nodes_in_group("enemigos"):
		if otro != self and otro is Enemigo:
			var e := otro as Enemigo
			if e.estado == Estado.PREPARAR or e.estado == Estado.ATACAR:
				cuenta += 1
	return cuenta


## Empuje suave para no amontonarse con otros enemigos.
func _separacion() -> Vector3:
	var fuerza := Vector3.ZERO
	for otro in get_tree().get_nodes_in_group("enemigos"):
		if otro == self or not otro is Node3D:
			continue
		var lejos := global_position - (otro as Node3D).global_position
		lejos.y = 0.0
		var d := lejos.length()
		if d > 0.01 and d < radio_separacion:
			fuerza += lejos.normalized() * (1.0 - d / radio_separacion)
	return fuerza


func _preparar(delta: float) -> void:

	# Sigue apuntando al jugador durante el aviso (más lento al final).
	if jugador and tiempo_estado < tiempo_preparar * 0.7:
		var hacia := jugador.global_position - global_position
		hacia.y = 0.0
		_girar_hacia(hacia, delta)

	if tiempo_estado >= tiempo_preparar:
		_cambiar_estado(Estado.ATACAR)


func _atacar() -> void:

	if not golpe_hecho and tiempo_estado >= duracion_ataque * momento_golpe:
		golpe_hecho = true
		_comprobar_golpe()

	if tiempo_estado >= duracion_ataque:
		golpes_restantes -= 1
		if golpes_restantes > 0 and _jugador_disponible() and _distancia_jugador() <= rango_ataque * 1.8:
			# Siguiente golpe del combo con un aviso más corto.
			_cambiar_estado(Estado.PREPARAR)
			tiempo_estado = tiempo_preparar * 0.5
		else:
			_cambiar_estado(Estado.RECUPERAR)


func _comprobar_golpe() -> void:

	if not _jugador_disponible():
		return

	var adelante := _adelante()
	var centro := global_position + adelante * radio_golpe * 0.7
	var hacia := jugador.global_position - global_position
	hacia.y = 0.0

	var distancia_centro := Vector2(
		jugador.global_position.x - centro.x,
		jugador.global_position.z - centro.z
	).length()

	if distancia_centro > radio_golpe + 0.4:
		return

	if arco_golpe < 360.0 and hacia.length() > 0.3:
		if rad_to_deg(adelante.angle_to(hacia.normalized())) > arco_golpe * 0.5:
			return

	var fuerza := hacia.normalized() * empuje + Vector3.UP * 2.0
	if jugador.has_method("recibir_dano"):
		jugador.call("recibir_dano", dano, fuerza, self)


# =========================================================
# RECIBIR DAÑO
# =========================================================

func recibir_dano(cantidad: float, fuerza: Vector3, atacante: Node = null) -> void:

	if muerto:
		return
	if desprevenido() and atacante and atacante.get("sigilo") is Sigilo:
		cantidad *= (atacante.get("sigilo") as Sigilo).sorprender(self)
		_t_sorpresa = 1.0

	if marioneta:
		# Aquí solo se ve el golpe: la cuenta la lleva quien lo mueve.
		expuesto = false
		_numero_flotante(cantidad)
		_destello()
		_actualizar_etiqueta()
		Red.golpear_enemigo(id_red, cantidad, fuerza)
		return

	vida -= cantidad
	var era_expuesto := expuesto
	expuesto = false
	empuje_actual += Vector3(fuerza.x, 0, fuerza.z)
	velocity.y = maxf(velocity.y, fuerza.y)

	_numero_flotante(cantidad)
	_destello()
	_actualizar_etiqueta()

	if vida <= 0.0:
		_morir()
		return

	# Si alguien le pega, se da cuenta aunque esté patrullando.
	if atacante is Node3D and estado in [Estado.PATRULLA, Estado.SOSPECHA, Estado.ALERTA, Estado.BUSCAR]:
		sospecha = 1.0
		jugador = atacante as Node3D
		puede_ver = true
		ultima_pos_conocida = jugador.global_position
		_cambiar_estado(Estado.PERSEGUIR)

	if era_expuesto:
		return

	# Aguante: suficientes golpes seguidos lo aturden.
	dano_acumulado += cantidad
	if dano_acumulado >= aguante:
		dano_acumulado = 0.0
		duracion_aturdido_actual = tiempo_aturdido
		_cambiar_estado(Estado.ATURDIDO)

	# El aguante se recupera si deja de recibir golpes.
	var este_dano := dano_acumulado
	await get_tree().create_timer(1.5).timeout
	if dano_acumulado == este_dano:
		dano_acumulado = 0.0


## Golpes que desequilibran más de lo que dañan (DatosAtaque.rompe). Va justo antes del golpe.
func romper_guardia(puntos: float) -> void:
	if muerto:
		return
	if marioneta:
		Red.romper_enemigo(id_red, puntos)
		return
	dano_acumulado += puntos


## Efectos que siguen después del golpe (DatosAtaque.sangra y frena). Se renuevan, no se suman.
func sufrir_efectos(sangra: float, seg_sangra: float, frena: float, seg_frena: float) -> void:
	if muerto:
		return
	if marioneta:
		Red.efectos_enemigo(id_red, sangra, seg_sangra, frena, seg_frena)
		return
	if sangra > 0.0:
		_sangra = maxf(sangra, _sangra)
		_t_sangra = maxf(seg_sangra, _t_sangra)
	if frena > 0.0:
		_frena = maxf(frena, _frena)
		_t_frena = maxf(seg_frena, _t_frena)


## Devuelve por cuánto se multiplica lo que quiere andar.
func _pasar_efectos(delta: float) -> float:
	if muerto:
		return 1.0
	if _t_sangra > 0.0:
		_t_sangra -= delta
		_pulso_sangre += delta
		if _pulso_sangre >= PULSO_SANGRE:
			_pulso_sangre -= PULSO_SANGRE
			vida -= _sangra * PULSO_SANGRE
			_numero_flotante(_sangra * PULSO_SANGRE)
			_actualizar_etiqueta()
			if vida <= 0.0:
				_morir()
				return 1.0
		if _t_sangra <= 0.0:
			_sangra = 0.0
			_pulso_sangre = 0.0
	if _t_frena > 0.0:
		_t_frena -= delta
		if _t_frena > 0.0:
			return 1.0 - _frena
		_frena = 0.0
	return 1.0


func _morir() -> void:

	muerto = true
	_t_sangra = 0.0
	_t_frena = 0.0
	if not marioneta and id_red != Vector3i.ZERO:
		Red.ha_muerto(id_red)
	derrotado.emit()
	_cambiar_estado(Estado.MUERTO)
	_brillo_ojos(false)
	if _tween_inclinar:
		_tween_inclinar.kill()
	_mover_brazo(0.0, 0.3)
	etiqueta.text = "%s derrotado" % nombre_enemigo
	etiqueta.visible = not _tapa_la_vista()
	collision_layer = 0

	if raiz_visual:
		_caer()

	# Infinito: no reaparece; lo quita quien lo creó.
	if is_inf(tiempo_reaparecer):
		return
	await get_tree().create_timer(tiempo_reaparecer).timeout

	# Reaparecer en su punto inicial.
	global_position = posicion_inicial
	velocity = Vector3.ZERO
	empuje_actual = Vector3.ZERO
	vida = vida_max
	dano_acumulado = 0.0
	collision_layer = 1
	muerto = false
	if raiz_visual:
		raiz_visual.rotation = Vector3.ZERO
		raiz_visual.position.y = 0.0
	_golpeado = false
	etiqueta.visible = false
	_cambiar_estado(Estado.PATRULLA)


func _caer() -> void:
	var tween := create_tween()
	tween.tween_property(raiz_visual, "rotation_degrees:x", -90.0, 0.5)
	tween.tween_property(raiz_visual, "position:y", -0.3 * escala, 0.3)


# =========================================================
# UTILIDADES
# =========================================================

func _adelante() -> Vector3:
	var z := global_basis.z
	z.y = 0.0
	return z.normalized()


func _girar_hacia(direccion: Vector3, delta: float) -> void:
	if direccion.length() < 0.05:
		return
	rotation.y = lerp_angle(rotation.y, atan2(direccion.x, direccion.z), velocidad_giro * delta)


## Está entre la cámara y el jugador: ahí su etiqueta saldría enorme, tapando la pelea.
func _tapa_la_vista() -> bool:
	var camara := get_viewport().get_camera_3d()
	if camara == null or jugador == null:
		return false
	var ojo := camara.global_position
	return ojo.distance_to(global_position) < ojo.distance_to(jugador.global_position) + 0.5


var _transparente := false


## Que no moleste a la cámara: la etiqueta no pasa de cierto tamaño por cerca que esté, y si la
## cámara se le mete dentro (un jefe a tu espalda) el cuerpo se vuelve casi transparente.
func _apartar_de_la_camara() -> void:
	var camara := get_viewport().get_camera_3d()
	if camara == null or raiz_visual == null:
		return
	var hacia := camara.global_position - global_position
	etiqueta.pixel_size = 0.005 * clampf(hacia.length() / 9.0, 0.3, 1.0)
	var dentro := _tapa_la_vista() and hacia.y < altura_marcador + 0.3 \
		and Vector2(hacia.x, hacia.z).length() < escala + 0.4
	if dentro == _transparente:
		return
	_transparente = dentro
	var tween := create_tween().set_parallel()
	for m in raiz_visual.find_children("*", "GeometryInstance3D", true, false):
		tween.tween_property(m, "transparency", 0.85 if dentro else 0.0, 0.12)


func _actualizar_etiqueta() -> void:
	etiqueta.visible = not _tapa_la_vista()
	_golpeado = true
	_escribir_etiqueta()


func _escribir_etiqueta() -> void:
	var llenos := int(ceilf(clampf(vida / vida_max, 0.0, 1.0) * 10.0))
	etiqueta.text = "%s\n%s%s" % [nombre_enemigo, "■".repeat(llenos), "□".repeat(10 - llenos)]
	if Opciones.ver("ver_enemigos"):
		etiqueta.text += "\nVida %d/%d   ·   Daño %d" % [ceili(vida), roundi(vida_max), roundi(dano)]


## Con la opción puesta se ve siempre de cerca; si no, solo después de golpearlo.
func _refrescar_etiqueta() -> void:
	var cerca := _distancia_jugador() < (60.0 if es_jefe else VER_ETIQUETA)
	etiqueta.visible = cerca and (_golpeado or es_jefe or Opciones.ver("ver_enemigos")) and not _tapa_la_vista()
	if etiqueta.visible:
		_escribir_etiqueta()
	_apartar_de_la_camara()


func _numero_flotante(cantidad: float) -> void:

	var numero := Label3D.new()
	numero.text = str(roundi(cantidad))
	numero.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	numero.font_size = 72
	numero.outline_size = 12
	numero.modulate = Color(1, 0.85, 0.3) if estado == Estado.ATURDIDO else Color(1, 0.3, 0.2)
	_escena_actual().add_child(numero)
	numero.global_position = global_position + Vector3(randf_range(-0.4, 0.4), 2.2 * escala, 0)

	var tween := numero.create_tween().set_parallel()
	tween.tween_property(numero, "global_position:y", numero.global_position.y + 1.2, 0.7)
	tween.tween_property(numero, "modulate:a", 0.0, 0.7)
	tween.chain().tween_callback(numero.queue_free)


# =========================================================
# CUERPO PROVISIONAL (sustituir por un modelo más adelante)
# =========================================================

func _crear_colision() -> void:
	var forma := CapsuleShape3D.new()
	forma.radius = 0.45 * escala
	forma.height = 1.9 * escala
	var colision := CollisionShape3D.new()
	colision.shape = forma
	colision.position.y = 0.95 * escala
	add_child(colision)


func _crear_cuerpo() -> void:

	raiz_visual = Node3D.new()
	add_child(raiz_visual)

	material_cuerpo = StandardMaterial3D.new()
	material_cuerpo.albedo_color = color

	material_ojos = StandardMaterial3D.new()
	material_ojos.albedo_color = Color(0.1, 0.1, 0.1)
	material_ojos.emission_enabled = true
	material_ojos.emission = color_ojos
	material_ojos.emission_energy_multiplier = 0.0

	var torso := CapsuleMesh.new()
	torso.radius = 0.45 * escala
	torso.height = 1.5 * escala
	torso.material = material_cuerpo
	_parte(raiz_visual, torso, Vector3(0, 0.75, 0) * escala)

	var cabeza := SphereMesh.new()
	cabeza.radius = 0.3 * escala
	cabeza.height = 0.6 * escala
	cabeza.material = material_cuerpo
	_parte(raiz_visual, cabeza, Vector3(0, 1.75, 0) * escala)

	var ojo := BoxMesh.new()
	ojo.size = Vector3(0.1, 0.06, 0.05) * escala
	ojo.material = material_ojos
	_parte(raiz_visual, ojo, Vector3(-0.11, 1.8, 0.27) * escala)
	_parte(raiz_visual, ojo, Vector3(0.11, 1.8, 0.27) * escala)

	# Brazo con arma: gira desde el hombro al atacar.
	brazo = Node3D.new()
	brazo.position = Vector3(0.55, 1.35, 0) * escala
	raiz_visual.add_child(brazo)

	var antebrazo := BoxMesh.new()
	antebrazo.size = Vector3(0.18, 0.7, 0.18) * escala
	antebrazo.material = material_cuerpo
	_parte(brazo, antebrazo, Vector3(0, -0.35, 0) * escala)

	var mat_arma := StandardMaterial3D.new()
	mat_arma.albedo_color = Color(0.55, 0.55, 0.6)
	mat_arma.metallic = 0.8
	var arma := BoxMesh.new()
	arma.size = Vector3(0.08, 0.12, 1.2) * escala
	arma.material = mat_arma
	_parte(brazo, arma, Vector3(0, -0.7, 0.55) * escala)


func _parte(padre: Node3D, malla: Mesh, posicion: Vector3) -> MeshInstance3D:
	var instancia := MeshInstance3D.new()
	instancia.mesh = malla
	instancia.position = posicion
	padre.add_child(instancia)
	return instancia


var _tween_brazo: Tween
var _tween_inclinar: Tween


func _mover_brazo(grados: float, duracion: float) -> void:
	if esqueleto:
		if _tween_brazo:
			_tween_brazo.kill()
		_tween_brazo = create_tween()
		_tween_brazo.tween_property(self, "angulo_brazo", grados, maxf(duracion, 0.01))
		return
	if brazo == null:
		return
	if _tween_brazo:
		_tween_brazo.kill()
	_tween_brazo = create_tween()
	_tween_brazo.tween_property(brazo, "rotation_degrees:x", grados, maxf(duracion, 0.01))


func _inclinar(grados: float, duracion: float) -> void:
	if raiz_visual == null or muerto:
		return
	if _tween_inclinar:
		_tween_inclinar.kill()
	_tween_inclinar = create_tween()
	_tween_inclinar.tween_property(raiz_visual, "rotation_degrees:x", grados, maxf(duracion, 0.01))


func _brillo_ojos(encendido: bool) -> void:
	if material_ojos:
		material_ojos.emission = color_imparable if (encendido and imparable) else color_ojos
		material_ojos.emission_energy_multiplier = (10.0 if imparable else 6.0) if encendido else 0.0


var _tween_aplastar: Tween


func _destello() -> void:
	if material_destello:
		material_destello.albedo_color.a = 0.6
		create_tween().tween_property(material_destello, "albedo_color:a", 0.0, 0.15)
	elif material_cuerpo == null:
		return
	else:
		material_cuerpo.albedo_color = Color.WHITE
		var tween := create_tween()
		tween.tween_property(material_cuerpo, "albedo_color", color, 0.15)

	# Aplastar y estirar: se encoge al recibir el golpe y rebota con sobreimpulso.
	if raiz_visual:
		if _tween_aplastar:
			_tween_aplastar.kill()
		raiz_visual.scale = Vector3(1.15, 0.82, 1.15)
		_tween_aplastar = create_tween()
		_tween_aplastar.tween_property(raiz_visual, "scale", Vector3.ONE, 0.2) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# =========================================================
# PARADA
# =========================================================

## Lo llama el jugador cuando hace una parada perfecta.
func recibir_parada(duracion: float) -> void:

	if muerto:
		return
	if marioneta:
		Red.parar_enemigo(id_red, duracion)
		return

	dano_acumulado = 0.0
	duracion_aturdido_actual = duracion
	_cambiar_estado(Estado.ATURDIDO)
	expuesto = true

	# Retrocede tambaleándose.
	empuje_actual = -_adelante() * 3.0
	_mover_brazo(60.0, 0.12)
	_inclinar(-25.0, 0.15)

	var aviso := Label3D.new()
	aviso.text = "¡EXPUESTO!"
	aviso.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	aviso.font_size = 64
	aviso.outline_size = 12
	aviso.modulate = Color(1, 0.9, 0.3)
	_escena_actual().add_child(aviso)
	aviso.global_position = global_position + Vector3.UP * (2.6 * escala)

	var tween := aviso.create_tween().set_parallel()
	tween.tween_property(aviso, "global_position:y", aviso.global_position.y + 0.8, duracion)
	tween.tween_property(aviso, "modulate:a", 0.0, duracion)
	tween.chain().tween_callback(aviso.queue_free)


# =========================================================
# TIRÓN DEL ARPÓN
# =========================================================

## Lo llama el arpón (jugador/lanzador.gd): un solo tirón que lo lanza por el aire hacia
## el jugador. `impulso` es la velocidad inicial y `duracion` lo que tarda en caer.
func atraer(impulso: Vector3, duracion: float, aturdido_al_caer: float, atacante: Node = null) -> void:

	if muerto:
		return
	if marioneta:
		Red.atraer_enemigo(id_red, impulso, duracion, aturdido_al_caer)
		return

	if atacante is Node3D:
		jugador = atacante as Node3D
		puede_ver = true
		ultima_pos_conocida = jugador.global_position
		# De cara a quien tira.
		var hacia := jugador.global_position - global_position
		if Vector2(hacia.x, hacia.z).length() > 0.1:
			rotation.y = atan2(hacia.x, hacia.z)

	empuje_actual = Vector3.ZERO
	_vel_atraccion = Vector3(impulso.x, 0.0, impulso.z)
	_t_atraccion = duracion
	_aturdido_al_caer = aturdido_al_caer
	_cambiar_estado(Estado.ATRAIDO)
	velocity.y = impulso.y


func _volar_atraido() -> Vector3:

	var ha_caido := tiempo_estado > 0.12 and is_on_floor()
	if ha_caido or tiempo_estado > _t_atraccion + 1.0:
		dano_acumulado = 0.0
		duracion_aturdido_actual = _aturdido_al_caer
		_cambiar_estado(Estado.ATURDIDO)
		return Vector3.ZERO

	# Pasado el tiempo previsto ya no avanza (por si cae por un desnivel).
	return _vel_atraccion if tiempo_estado <= _t_atraccion else Vector3.ZERO


## Nodo donde añadir efectos sueltos (números, avisos). Funciona aunque no haya escena principal.
func _escena_actual() -> Node:
	var escena := get_tree().current_scene
	return escena if escena else get_tree().root


# =========================================================
# MODELO CON ESQUELETO (animación por código)
# =========================================================

var esqueleto: Skeleton3D
## Ángulo del "brazo" en grados (lo mueve _mover_brazo; el modelo lo traduce a los huesos).
var angulo_brazo := 0.0
var material_destello: StandardMaterial3D
var _huesos := {}
var _fase_paso := 0.0
var _t_anim := 0.0
var _delta_anim := 0.0
var _sin_sombra := false
var _mallas_modelo: Array[MeshInstance3D] = []


func _crear_modelo() -> void:
	raiz_visual = Node3D.new()
	add_child(raiz_visual)
	var modelo := escena_modelo.instantiate() as Node3D
	modelo.scale = Vector3.ONE * escala_modelo
	modelo.rotation_degrees.y = giro_modelo
	raiz_visual.add_child(modelo)

	# Destello blanco al recibir golpes: una capa encima de todas las mallas.
	material_destello = StandardMaterial3D.new()
	material_destello.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material_destello.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material_destello.albedo_color = Color(1, 1, 1, 0)
	for m in modelo.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_overlay = material_destello
		_mallas_modelo.append(m)

	altura_marcador = altura_modelo * escala_modelo + 0.2
	var encontrados := modelo.find_children("*", "Skeleton3D", true, false)
	if encontrados.is_empty():
		return
	esqueleto = encontrados[0]
	for i in esqueleto.get_bone_count():
		_huesos[esqueleto.get_bone_name(i)] = {
			"i": i,
			"reposo": esqueleto.get_bone_rest(i).basis.get_rotation_quaternion(),
			"global": esqueleto.get_bone_global_rest(i).basis.orthonormalized(),
		}

	# Ojos que brillan al preparar el ataque, pegados al hueso de la cabeza.
	material_ojos = StandardMaterial3D.new()
	material_ojos.albedo_color = Color(0.05, 0.02, 0.02)
	material_ojos.emission_enabled = true
	material_ojos.emission = color_ojos
	material_ojos.emission_energy_multiplier = 0.0
	if _huesos.has("Head"):
		var union := BoneAttachment3D.new()
		union.bone_name = "Head"
		esqueleto.add_child(union)
		var cabeza: Transform3D = esqueleto.get_bone_global_rest(_huesos["Head"]["i"])
		# De espacio del modelo (sin escala) a espacio del esqueleto.
		var a_esqueleto := esqueleto.global_transform.affine_inverse() * modelo.global_transform
		for lado in [-1.0, 1.0]:
			var ojo := MeshInstance3D.new()
			var caja := BoxMesh.new()
			caja.size = tamano_ojos
			caja.material = material_ojos
			ojo.mesh = caja
			var p := Vector3(posicion_ojos.x * lado, posicion_ojos.y, posicion_ojos.z) / escala_modelo
			ojo.transform = cabeza.affine_inverse() * Transform3D(Basis(), a_esqueleto * p)
			union.add_child(ojo)


func _process(delta: float) -> void:
	if esqueleto == null:
		return
	# Ahorro: mover los huesos cuesta, así que de lejos se hace 12 veces por segundo
	# y fuera de la vista de la cámara no se hace.
	_delta_anim += delta
	var lejos := _distancia_jugador() > DISTANCIA_ANIM_COMPLETA
	if lejos != _sin_sombra:
		_sin_sombra = lejos
		for m in _mallas_modelo:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if lejos \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if lejos:
		if _delta_anim < 1.0 / 12.0:
			return
		var camara := get_viewport().get_camera_3d()
		if camara and not camara.is_position_in_frustum(global_position + Vector3.UP * escala):
			return
	delta = minf(_delta_anim, 0.2)
	_delta_anim = 0.0
	_t_anim += delta
	var plano := Vector3(velocity.x, 0.0, velocity.z).length()
	var marcha := clampf(plano / 3.0, 0.0, 1.0)
	_fase_paso += delta * (2.0 + plano * 1.6)
	var paso := sin(_fase_paso) * marcha
	var rot := {}

	# Postura: encorvado hacia delante, cabeza levantada, respiración.
	rot["Spine"] = 0.14 + sin(_t_anim * 1.6) * 0.02
	rot["UpperChest"] = 0.06 + sin(_t_anim * 1.6 + 0.6) * 0.03
	rot["Neck"] = -0.12
	# Piernas: zancada al caminar; la pierna que avanza dobla más el corvejón.
	rot["LeftUpperLeg"] = -0.45 * paso
	rot["RightUpperLeg"] = 0.45 * paso
	rot["LeftLowerLeg"] = 0.45 * maxf(0.0, sin(_fase_paso + 1.2)) * marcha
	rot["RightLowerLeg"] = 0.45 * maxf(0.0, -sin(_fase_paso + 1.2)) * marcha
	# Brazos: balanceo contrario a las piernas + el ataque (angulo_brazo, en grados).
	var ataque := deg_to_rad(angulo_brazo)
	var balanceo := 0.3 * paso + sin(_t_anim * 1.3) * 0.04
	rot["LeftUpperArm"] = balanceo + ataque * 0.8
	rot["RightUpperArm"] = -balanceo + ataque * 0.8
	rot["LeftLowerArm"] = -0.25 + ataque * 0.25
	rot["RightLowerArm"] = -0.25 + ataque * 0.25
	# Garras algo cerradas, más al golpear.
	var cierre := 0.25 + clampf(-ataque, 0.0, 1.5) * 0.25
	for lado in ["Left", "Right"]:
		var signo := 1.0 if lado == "Left" else -1.0
		for dedo in ["Index", "Middle", "Ring", "Little"]:
			rot["%s%sProximal" % [lado, dedo]] = Vector3(0, 0, cierre * signo)

	for nombre in rot:
		if not _huesos.has(nombre):
			continue
		var h: Dictionary = _huesos[nombre]
		var valor = rot[nombre]
		var giro: Basis
		if valor is Vector3:
			giro = Basis(Vector3.FORWARD, (valor as Vector3).z)
		else:
			giro = Basis(Vector3.RIGHT, float(valor))
		# Giro expresado en el espacio del modelo, llevado al espacio local del hueso.
		var g: Basis = h["global"]
		var local := (g.inverse() * giro * g).get_rotation_quaternion()
		esqueleto.set_bone_pose_rotation(h["i"], (h["reposo"] as Quaternion) * local)
