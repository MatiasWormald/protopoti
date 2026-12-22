class_name Recurso
extends StaticBody3D
## Nodo de recurso del mundo: árbol, roca o arbusto.
## Recibe golpes del sistema de combate (recibir_dano), suelta botín al agotarse
## y vuelve a crecer pasado un tiempo si el jugador no está cerca.
##
## La herramienta importa: cada arma tiene `tipo_herramienta` (DatosArma). Con la herramienta
## ideal el golpe hace daño completo; con otra, solo `multiplicador_otra`.

signal agotado(recurso: Recurso)
## Solo por golpes dados aquí, para contárselo a los demás jugadores.
signal golpeado(dano: float)
signal derribado(lejos: Vector3)

@export_enum("arbol", "roca", "arbusto") var tipo: String = "arbol"
@export var vida_max: float = 60.0
## Botín al agotarse: { "madera": [min, max], "resina": [0, 1] }
@export var botin: Dictionary = {"madera": [2, 3]}
@export var herramienta_ideal: String = "hacha"
@export_range(0.0, 1.0, 0.05) var multiplicador_otra: float = 0.35
## Segundos hasta volver a crecer.
@export var tiempo_reaparecer: float = 300.0
## No reaparece si el jugador está más cerca que esto (para que no salga delante de ti).
@export var distancia_minima_reaparecer: float = 18.0

var vida: float
var esta_agotado := false
var malla_normal: Mesh
var malla_agotado: Mesh   ## p. ej. tocón o arbusto sin bayas (null = desaparece)
var visual: MeshInstance3D
var visual_resto: MeshInstance3D
var colision: CollisionShape3D
var _tween: Tween
## Momento (segundos de juego) en que vuelve a crecer. Lo usa el guardado.
var _fin_reaparecer := 0.0


## Configura el recurso antes de añadirlo al árbol de escena.
func configurar(tipo_recurso: String, malla: Mesh, forma: Shape3D, pos_forma: Vector3, resto: Mesh = null) -> void:
	tipo = tipo_recurso
	malla_normal = malla
	malla_agotado = resto
	colision = CollisionShape3D.new()
	colision.shape = forma
	colision.position = pos_forma


func _ready() -> void:
	add_to_group("recursos")
	vida = vida_max

	visual = MeshInstance3D.new()
	visual.mesh = malla_normal
	add_child(visual)

	visual_resto = MeshInstance3D.new()
	visual_resto.mesh = malla_agotado
	visual_resto.visible = false
	add_child(visual_resto)

	if colision:
		add_child(colision)


# =========================================================
# GOLPES
# =========================================================

func recibir_dano(dano: float, _fuerza: Vector3, atacante: Node = null) -> void:

	if esta_agotado:
		return

	var mult := 1.0
	if herramienta_ideal != "" and _herramienta_de(atacante) != herramienta_ideal:
		mult = multiplicador_otra

	golpeado.emit(dano * mult)
	vida -= dano * mult
	_sacudir()
	_astillas()

	if vida <= 0.0:
		_agotar(atacante)


func _herramienta_de(atacante: Node) -> String:
	if atacante and atacante.has_method("_arma_actual"):
		var arma = atacante.call("_arma_actual")
		if arma is DatosArma:
			return (arma as DatosArma).tipo_herramienta
	return ""


func _sacudir() -> void:
	if _tween:
		_tween.kill()
	var lado := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	var fuerza := 0.06 if tipo == "arbol" else 0.03
	visual.rotation = Vector3(lado.z, 0, -lado.x) * fuerza
	_tween = create_tween()
	_tween.tween_property(visual, "rotation", Vector3.ZERO, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _astillas() -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 12
	p.lifetime = 0.6
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.5
	p.gravity = Vector3(0, -12, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var caja := BoxMesh.new()
	caja.size = Vector3.ONE * 0.07
	var mat := StandardMaterial3D.new()
	match tipo:
		"arbol": mat.albedo_color = MallasNaturaleza.MADERA_CLARA
		"roca": mat.albedo_color = MallasNaturaleza.PIEDRA
		_: mat.albedo_color = Color(0.3, 0.5, 0.2)
	caja.material = mat
	p.mesh = caja
	p.position = Vector3(0, 1.0 if tipo == "arbol" else 0.5, 0)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


# =========================================================
# AGOTAR, BOTÍN Y REAPARECER
# =========================================================

## Otro jugador lo está golpeando.
func golpe_de_fuera(dano: float) -> void:
	if not esta_agotado:
		vida = maxf(vida - dano, 1.0)
		_sacudir()
		_astillas()


## Lo ha derribado otro jugador: cae igual, pero el botín es suyo.
func agotar_de_fuera(lejos: Vector3) -> void:
	if not esta_agotado:
		_derribar(lejos, false)


func _agotar(atacante: Node) -> void:
	var lejos := Vector3.FORWARD
	if atacante is Node3D:
		lejos = global_position - (atacante as Node3D).global_position
		lejos.y = 0.0
		lejos = lejos.normalized() if lejos.length() > 0.01 else Vector3.FORWARD
	derribado.emit(lejos)
	_derribar(lejos, true)


func _derribar(lejos: Vector3, con_botin: bool) -> void:

	esta_agotado = true
	if colision and tipo != "arbusto":
		colision.set_deferred("disabled", true)

	match tipo:
		"arbol":
			await _caer(lejos)
			if con_botin:
				_soltar_botin(global_position + lejos * 3.0)
		"roca":
			var t := create_tween()
			t.tween_property(visual, "scale", Vector3.ONE * 0.05, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			await t.finished
			if con_botin:
				_soltar_botin(global_position)
		_:
			if con_botin:
				_soltar_botin(global_position)

	visual.visible = false
	visual.scale = Vector3.ONE
	visual.transform.basis = Basis.IDENTITY
	visual_resto.visible = malla_agotado != null
	agotado.emit(self)
	_esperar_reaparecer(tiempo_reaparecer)


## El árbol cae girando sobre su base, alejándose de quien lo taló.
func _caer(direccion: Vector3) -> void:
	var eje := Vector3.UP.cross(direccion).normalized()
	var t := create_tween()
	t.tween_method(func(a: float): visual.transform.basis = Basis(eje, a), 0.0, PI * 0.5, 1.1) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await t.finished
	var jugador := get_tree().get_first_node_in_group("jugador")
	if jugador and jugador.has_method("agregar_trauma") \
	and (jugador as Node3D).global_position.distance_to(global_position) < 15.0:
		jugador.call("agregar_trauma", 0.3)
	_astillas()


func _soltar_botin(centro: Vector3) -> void:
	var mundo := get_tree().get_first_node_in_group("generador_mundo")
	for item in botin:
		var rango: Array = botin[item]
		var cant := randi_range(int(rango[0]), int(rango[1]))
		for i in cant:
			var r := Recogible.crear(item, 1, true)
			var destino := centro + Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2))
			if mundo and mundo.has_method("altura_en"):
				destino.y = mundo.call("altura_en", destino.x, destino.z)
			var padre := get_parent()
			padre.add_child(r)
			# Sale disparado desde el recurso y cae en su sitio.
			r.global_position = global_position + Vector3.UP * 1.2
			var t := r.create_tween()
			t.tween_property(r, "global_position", destino, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _esperar_reaparecer(segundos: float) -> void:
	_fin_reaparecer = _ahora() + segundos
	await get_tree().create_timer(segundos).timeout
	while is_inside_tree():
		var jugador := get_tree().get_first_node_in_group("jugador") as Node3D
		var lejos := jugador == null or jugador.global_position.distance_to(global_position) > distancia_minima_reaparecer
		if lejos and not hay_construccion_cerca(get_tree(), global_position):
			break
		await get_tree().create_timer(10.0).timeout
	if not is_inside_tree():
		return
	vida = vida_max
	esta_agotado = false
	visual_resto.visible = false
	visual.visible = true
	visual.scale = Vector3.ONE * 0.05
	if colision:
		colision.disabled = false
	create_tween().tween_property(visual, "scale", Vector3.ONE, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Para que no crezca un árbol dentro de una casa.
static func hay_construccion_cerca(arbol: SceneTree, donde: Vector3, radio: float = 4.5) -> bool:
	for p in arbol.get_nodes_in_group("piezas"):
		if (p as Node3D).global_position.distance_squared_to(donde) < radio * radio:
			return true
	return false


# =========================================================
# GUARDADO
# =========================================================

static func _ahora() -> float:
	return Time.get_ticks_msec() / 1000.0


## Segundos que faltan para que vuelva a crecer (0 si no está agotado).
func tiempo_para_reaparecer() -> float:
	return maxf(_fin_reaparecer - _ahora(), 0.0) if esta_agotado else 0.0


## Al cargar una partida: deja el recurso ya agotado (sin soltar botín) y lo hace
## reaparecer cuando toque.
func cargar_agotado(segundos_restantes: float) -> void:
	if esta_agotado:
		return
	esta_agotado = true
	vida = 0.0
	if colision and tipo != "arbusto":
		colision.disabled = true
	visual.visible = false
	visual_resto.visible = malla_agotado != null
	_esperar_reaparecer(maxf(segundos_restantes, 1.0))

