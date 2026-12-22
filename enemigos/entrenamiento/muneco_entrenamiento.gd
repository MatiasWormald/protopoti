extends CharacterBody3D
## Muñeco de entrenamiento: recibe golpes, sale empujado, muestra el daño
## y reaparece al morir. Sirve para probar armas y combos.
## Cualquier enemigo futuro solo necesita un método recibir_dano(dano, fuerza, atacante).

@export var vida_max: float = 100.0
@export var gravedad: float = 9.8
@export var friccion: float = 6.0
@export var tiempo_reaparecer: float = 2.0
@export var color: Color = Color(0.75, 0.55, 0.3)

var vida: float
var posicion_inicial: Vector3
var muerto := false
var _t_atraccion := 0.0

var malla: MeshInstance3D
var material: StandardMaterial3D
var etiqueta_vida: Label3D


func _ready() -> void:

	vida = vida_max
	posicion_inicial = global_position
	add_to_group("enemigos")

	# Cuerpo (se crea por código para no depender de modelos)
	var capsula := CapsuleMesh.new()
	capsula.radius = 0.45
	capsula.height = 1.9

	material = StandardMaterial3D.new()
	material.albedo_color = color
	capsula.material = material

	malla = MeshInstance3D.new()
	malla.mesh = capsula
	malla.position.y = 0.95
	add_child(malla)

	var forma := CapsuleShape3D.new()
	forma.radius = 0.45
	forma.height = 1.9

	var colision := CollisionShape3D.new()
	colision.shape = forma
	colision.position.y = 0.95
	add_child(colision)

	etiqueta_vida = Label3D.new()
	etiqueta_vida.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	etiqueta_vida.position.y = 2.3
	etiqueta_vida.font_size = 48
	etiqueta_vida.outline_size = 8
	add_child(etiqueta_vida)

	_actualizar_etiqueta()


func _physics_process(delta: float) -> void:

	if not is_on_floor():
		velocity.y -= gravedad * delta

	# Volando por el tirón del arpón: sin freno hasta caer.
	if _t_atraccion > 0.0:
		_t_atraccion -= delta
		move_and_slide()
		if _t_atraccion <= 0.0:
			velocity = Vector3.ZERO
		return

	var horizontal := Vector3(velocity.x, 0, velocity.z).lerp(Vector3.ZERO, friccion * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	move_and_slide()


func recibir_dano(dano: float, fuerza: Vector3, _atacante: Node = null) -> void:

	if muerto:
		return

	vida -= dano
	velocity += fuerza

	_numero_flotante(dano)
	_destello()
	_actualizar_etiqueta()

	if vida <= 0.0:
		_morir()


## Tirón del arpón (ver jugador/lanzador.gd).
func atraer(impulso: Vector3, duracion: float, _aturdido_al_caer: float, _atacante: Node = null) -> void:
	if muerto:
		return
	velocity = impulso
	_t_atraccion = duracion


func _morir() -> void:

	muerto = true
	etiqueta_vida.text = "K.O."

	var tween := create_tween()
	tween.tween_property(malla, "rotation_degrees:x", -90.0, 0.4)

	await get_tree().create_timer(tiempo_reaparecer).timeout

	malla.rotation_degrees.x = 0.0
	global_position = posicion_inicial
	velocity = Vector3.ZERO
	vida = vida_max
	muerto = false
	_actualizar_etiqueta()


var _tween_aplastar: Tween


func _destello() -> void:
	material.albedo_color = Color.WHITE
	var tween := create_tween()
	tween.tween_property(material, "albedo_color", color, 0.15)

	# Aplastar y estirar con rebote.
	if _tween_aplastar:
		_tween_aplastar.kill()
	malla.scale = Vector3(1.15, 0.82, 1.15)
	_tween_aplastar = create_tween()
	_tween_aplastar.tween_property(malla, "scale", Vector3.ONE, 0.2) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _actualizar_etiqueta() -> void:
	etiqueta_vida.text = "%d / %d" % [maxf(vida, 0.0), vida_max]


func _numero_flotante(dano: float) -> void:

	var numero := Label3D.new()
	numero.text = str(roundi(dano))
	numero.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	numero.font_size = 72
	numero.outline_size = 12
	numero.modulate = Color(1, 0.3, 0.2)
	_escena_actual().add_child(numero)
	numero.global_position = global_position + Vector3(randf_range(-0.4, 0.4), 2.0, 0)

	var tween := numero.create_tween().set_parallel()
	tween.tween_property(numero, "global_position:y", numero.global_position.y + 1.2, 0.7)
	tween.tween_property(numero, "modulate:a", 0.0, 0.7)
	tween.chain().tween_callback(numero.queue_free)


## Nodo donde añadir efectos sueltos (números, avisos). Funciona aunque no haya escena principal.
func _escena_actual() -> Node:
	var escena := get_tree().current_scene
	return escena if escena else get_tree().root
