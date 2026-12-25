class_name Animal
extends Enemigo
## Animal salvaje: pasea y huye al verte. Al cazarlo suelta materiales.
## Usa la misma base que los enemigos (vida, golpes, percepción), pero nunca ataca.
## El cuerpo es provisional, hecho con formas simples; con un modelo propio basta poner
## `escena_modelo`, como en los enemigos.

enum Forma { CIERVO, AVE, FOCA, CAMELIDO }

@export_group("Animal")
@export var forma: Forma = Forma.CIERVO
## id del objeto -> [mínimo, máximo].
@export var botin: Dictionary = {}
## Segundos que huye como mínimo.
@export var tiempo_huida: float = 4.0
## Puede meterse en el agua.
@export var nada_en_agua: bool = false

var _patas: Array[Node3D] = []
var _alas: Array[Node3D] = []
var _paso := 0.0
var _desvio := 0.0
var _mundo: Node


func _ready() -> void:
	super()
	add_to_group("animales")
	_mundo = get_tree().get_first_node_in_group("generador_mundo")
	altura_marcador = 1.9 * escala
	etiqueta.position.y = altura_marcador + 0.1
	aviso.position.y = altura_marcador + 0.2
	derrotado.connect(_soltar_botin)


# =========================================================
# HUIR (sustituye a perseguir y buscar)
# =========================================================

func _sabe_nadar() -> bool:
	return nada_en_agua


## Levanta la cabeza y se queda mirando, pero no se acerca.
func _va_a_mirar() -> bool:
	return false


func _perseguir(delta: float) -> Vector3:
	if not _jugador_disponible():
		_calmarse()
		return Vector3.ZERO
	var lejos := global_position - jugador.global_position
	lejos.y = 0.0
	if tiempo_estado > tiempo_huida and lejos.length() > rango_vision * 1.4 and (forma != Forma.AVE or is_on_floor()):
		_calmarse()
		return Vector3.ZERO
	# Si choca o tiene agua delante, tuerce.
	if is_on_wall() or _agua_delante(lejos.normalized().rotated(Vector3.UP, _desvio)):
		_desvio += _signo_rodeo * 4.0 * delta
	else:
		_desvio = lerpf(_desvio, sin(tiempo_estado * 1.7) * 0.35, delta)
	var hacia := lejos.normalized().rotated(Vector3.UP, _desvio)
	if hacia == Vector3.ZERO:
		hacia = _adelante()
	_girar_hacia(hacia, delta)
	if forma == Forma.AVE:
		# Alza el vuelo, planea y se posa más lejos.
		if tiempo_estado < 2.0:
			velocity.y = lerpf(velocity.y, 3.4, 6.0 * delta)
		else:
			velocity.y = maxf(velocity.y, -1.8)
			if is_on_floor():
				tiempo_estado = 0.0
	return hacia * velocidad_perseguir


func _buscar(_delta: float) -> Vector3:
	_calmarse()
	return Vector3.ZERO


## Se queda a vivir donde ha llegado.
func _calmarse() -> void:
	posicion_inicial = global_position
	destino_patrulla = global_position
	_desvio = 0.0
	_cambiar_estado(Estado.PATRULLA)


func _agua_delante(hacia: Vector3) -> bool:
	if nada_en_agua or _mundo == null or not _mundo.has_method("altura_en"):
		return false
	var p := global_position + hacia * 3.5
	return float(_mundo.call("altura_en", p.x, p.z)) < -0.3


## No tiene daño que enseñar.
func _escribir_etiqueta() -> void:
	var llenos := int(ceilf(clampf(vida / vida_max, 0.0, 1.0) * 10.0))
	etiqueta.text = "%s\n%s%s" % [nombre_enemigo, "■".repeat(llenos), "□".repeat(10 - llenos)]


func _refrescar_etiqueta() -> void:
	etiqueta.visible = _golpeado and _distancia_jugador() < VER_ETIQUETA


func _soltar_botin() -> void:
	# En compañía cada uno recoge su propio botín, si está cerca.
	var yo := get_tree().get_first_node_in_group("jugador") as Node3D
	if Red.en_linea() and (yo == null or yo.global_position.distance_to(global_position) > Red.CERCA):
		return
	for id: String in botin:
		for i in randi_range(int(botin[id][0]), int(botin[id][1])):
			var r := Recogible.crear(id, 1, true)
			r.retraso_recoger = 0.8
			_escena_actual().add_child(r)
			r.global_position = global_position + Vector3(randf_range(-0.7, 0.7), 0.4, randf_range(-0.7, 0.7))


# =========================================================
# CUERPO PROVISIONAL
# =========================================================

func _caer() -> void:
	# Los de cuatro patas caen de lado.
	var tween := create_tween()
	tween.tween_property(raiz_visual, "rotation_degrees:z", 90.0, 0.45)
	tween.parallel().tween_property(raiz_visual, "position:y", 0.25 * escala, 0.45)


func _crear_colision() -> void:
	var forma_cuerpo := CapsuleShape3D.new()
	forma_cuerpo.radius = (0.22 if forma == Forma.AVE else 0.45) * escala
	forma_cuerpo.height = (0.55 if forma == Forma.AVE else (0.9 if forma == Forma.FOCA else 1.5)) * escala
	var colision := CollisionShape3D.new()
	colision.shape = forma_cuerpo
	colision.position.y = forma_cuerpo.height * 0.5
	add_child(colision)


func _crear_cuerpo() -> void:
	raiz_visual = Node3D.new()
	add_child(raiz_visual)
	material_cuerpo = StandardMaterial3D.new()
	material_cuerpo.albedo_color = color
	var claro := StandardMaterial3D.new()
	claro.albedo_color = color.lerp(Color(0.95, 0.9, 0.8), 0.55)
	var oscuro := StandardMaterial3D.new()
	oscuro.albedo_color = color.darkened(0.65)
	match forma:
		Forma.CIERVO:
			_bola(Vector3(0, 0.95, 0), Vector3(0.28, 0.3, 0.62), material_cuerpo)
			_bola(Vector3(0, 0.95, -0.6), Vector3(0.1, 0.12, 0.1), claro)
			_palo(raiz_visual, Vector3(0, 1.05, 0.45), Vector3(0, 1.6, 0.78), 0.12, material_cuerpo)
			_bola(Vector3(0, 1.68, 0.9), Vector3(0.12, 0.13, 0.22), material_cuerpo)
			_bola(Vector3(0, 1.63, 1.1), Vector3(0.06, 0.06, 0.08), oscuro)
			for s: float in [-1.0, 1.0]:
				_palo(raiz_visual, Vector3(0.06 * s, 1.78, 0.84), Vector3(0.28 * s, 2.2, 0.7), 0.025, claro)
				_palo(raiz_visual, Vector3(0.18 * s, 2.0, 0.77), Vector3(0.2 * s, 2.25, 0.98), 0.02, claro)
				_bola(Vector3(0.17 * s, 1.74, 0.8), Vector3(0.1, 0.05, 0.05), material_cuerpo)
				_pata(Vector3(0.15 * s, 0.85, 0.42), 0.85, 0.055, oscuro)
				_pata(Vector3(0.15 * s, 0.85, -0.42), 0.85, 0.055, oscuro)
		Forma.CAMELIDO:
			_bola(Vector3(0, 1.0, 0), Vector3(0.36, 0.38, 0.62), material_cuerpo)
			_palo(raiz_visual, Vector3(0, 1.15, 0.45), Vector3(0, 1.95, 0.68), 0.14, material_cuerpo)
			_bola(Vector3(0, 2.02, 0.78), Vector3(0.13, 0.13, 0.2), claro)
			_bola(Vector3(0, 1.05, -0.62), Vector3(0.12, 0.16, 0.12), claro)
			for s: float in [-1.0, 1.0]:
				_palo(raiz_visual, Vector3(0.07 * s, 2.1, 0.7), Vector3(0.09 * s, 2.32, 0.68), 0.03, claro)
				_pata(Vector3(0.18 * s, 0.85, 0.4), 0.85, 0.075, claro)
				_pata(Vector3(0.18 * s, 0.85, -0.4), 0.85, 0.075, claro)
		Forma.FOCA:
			_bola(Vector3(0, 0.36, 0), Vector3(0.38, 0.34, 0.85), material_cuerpo)
			_bola(Vector3(0, 0.62, 0.75), Vector3(0.23, 0.24, 0.27), material_cuerpo)
			_bola(Vector3(0, 0.56, 0.98), Vector3(0.1, 0.08, 0.1), claro)
			_bola(Vector3(0, 0.2, -0.95), Vector3(0.28, 0.06, 0.22), oscuro)
			for s: float in [-1.0, 1.0]:
				_bola(Vector3(0.09 * s, 0.7, 0.96), Vector3(0.035, 0.035, 0.03), oscuro)
				var aleta := _bola(Vector3(0.42 * s, 0.14, 0.35), Vector3(0.24, 0.05, 0.13), oscuro)
				aleta.rotation.y = 0.5 * s
		Forma.AVE:
			_bola(Vector3(0, 0.34, 0), Vector3(0.15, 0.15, 0.24), material_cuerpo)
			_palo(raiz_visual, Vector3(0, 0.4, 0.15), Vector3(0, 0.6, 0.24), 0.045, material_cuerpo)
			_bola(Vector3(0, 0.63, 0.27), Vector3(0.075, 0.075, 0.085), claro)
			_palo(raiz_visual, Vector3(0, 0.62, 0.33), Vector3(0, 0.6, 0.45), 0.02, oscuro)
			_bola(Vector3(0, 0.38, -0.3), Vector3(0.08, 0.025, 0.16), oscuro)
			for s: float in [-1.0, 1.0]:
				_pata(Vector3(0.06 * s, 0.24, 0.02), 0.24, 0.014, oscuro)
				var ala := Node3D.new()
				ala.position = Vector3(0.1 * s, 0.4, 0) * escala
				raiz_visual.add_child(ala)
				_bola(Vector3(0.05 * s, -0.04, -0.04), Vector3(0.05, 0.11, 0.2), oscuro, ala)
				_alas.append(ala)


func _bola(pos: Vector3, radios: Vector3, mat: Material, padre: Node3D = null) -> MeshInstance3D:
	var malla := SphereMesh.new()
	malla.radius = 1.0
	malla.height = 2.0
	malla.radial_segments = 14
	malla.rings = 8
	malla.material = mat
	var m := _parte(padre if padre else raiz_visual, malla, pos * escala)
	m.scale = radios * escala
	return m


func _palo(padre: Node3D, a: Vector3, b: Vector3, radio: float, mat: Material) -> void:
	var malla := CapsuleMesh.new()
	malla.radius = radio * escala
	malla.height = (a.distance_to(b) + radio * 2.0) * escala
	malla.radial_segments = 8
	malla.rings = 3
	malla.material = mat
	var m := _parte(padre, malla, (a + b) * 0.5 * escala)
	m.quaternion = Quaternion(Vector3.UP, (b - a).normalized())


## Una pata que cuelga de su articulación, para poder balancearla.
func _pata(cadera: Vector3, largo: float, radio: float, mat: Material) -> void:
	var p := Node3D.new()
	p.position = cadera * escala
	raiz_visual.add_child(p)
	_palo(p, Vector3.ZERO, Vector3(0, -largo + radio, 0), radio, mat)
	_patas.append(p)


func _process(delta: float) -> void:
	super(delta)
	if muerto or raiz_visual == null or _distancia_jugador() > DISTANCIA_DORMIR:
		return
	var rapidez := Vector2(velocity.x, velocity.z).length()
	_paso += delta * (4.0 + rapidez * 1.6) * float(rapidez > 0.2)
	var vuela := forma == Forma.AVE and (absf(velocity.y) > 0.6 if marioneta else not is_on_floor())
	for i in _patas.size():
		# Diagonales a la vez; en vuelo van recogidas.
		var signo := 1.0 if i in [0, 3] else -1.0
		var destino := 1.1 if vuela else sin(_paso) * signo * clampf(rapidez * 0.16, 0.0, 0.75)
		_patas[i].rotation.x = lerpf(_patas[i].rotation.x, destino, minf(delta * 14.0, 1.0))
	for i in _alas.size():
		var lado := -1.0 if i == 0 else 1.0
		_alas[i].rotation.z = lado * (0.9 + sin(tiempo_estado * 22.0) * 0.8) if vuela else 0.0
		_alas[i].scale = Vector3(4.0, 1.0, 1.2) if vuela else Vector3.ONE
	if forma == Forma.FOCA:
		raiz_visual.position.y = absf(sin(_paso * 0.8)) * 0.12 * clampf(rapidez, 0.0, 1.0)
	elif estado == Estado.PATRULLA and rapidez < 0.2:
		# Baja la cabeza a comer de vez en cuando.
		raiz_visual.rotation.x = lerpf(raiz_visual.rotation.x, 0.16 * float(sin(tiempo_estado * 1.3 + _signo_rodeo) > 0.2), delta * 3.0)
