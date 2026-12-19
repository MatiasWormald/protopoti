class_name Recogible
extends Area3D
## Objeto del suelo que el jugador recoge al pasar por encima (madera, piedra, bayas...).
## Lo crean los recursos al romperse y el generador del mundo (ramas y piedras sueltas).
## El jugador necesita un método recoger(tipo: String, cantidad: int).

@export var tipo: String = "madera"
@export var cantidad: int = 1
## Si es true flota y gira (botín). Si es false queda quieto en el suelo (ramas, piedras).
@export var flotante: bool = true
## Tiempo antes de poder recogerlo (para que el botín salga volando primero).
@export var retraso_recoger: float = 0.5

var visual: MeshInstance3D
var _t := 0.0
var _recogido := false


## Una malla por tipo de objeto, compartida por todos.
static var _mallas := {}


static func _malla(tipo_objeto: String) -> Mesh:
	if not _mallas.has(tipo_objeto):
		_mallas[tipo_objeto] = MallasNaturaleza.objeto(tipo_objeto)
	return _mallas[tipo_objeto]


static func crear(tipo_objeto: String, cant: int, flota: bool) -> Recogible:
	var r := Recogible.new()
	r.tipo = tipo_objeto
	r.cantidad = cant
	r.flotante = flota
	return r


func _ready() -> void:
	add_to_group("recogibles")
	monitoring = true
	monitorable = false

	visual = MeshInstance3D.new()
	visual.mesh = _malla(tipo)
	visual.rotation.y = randf() * TAU
	add_child(visual)

	var forma := SphereShape3D.new()
	forma.radius = 0.8
	var col := CollisionShape3D.new()
	col.shape = forma
	col.position.y = 0.3
	add_child(col)

	_t = randf() * 10.0
	body_entered.connect(_al_entrar)
	# Los objetos quietos del suelo no necesitan actualizarse cada frame.
	set_process(flotante or retraso_recoger > 0.0)


func _process(delta: float) -> void:
	_t += delta
	if retraso_recoger > 0.0:
		retraso_recoger -= delta
		if retraso_recoger <= 0.0:
			for cuerpo in get_overlapping_bodies():
				_al_entrar(cuerpo)
			if not flotante:
				set_process(false)
	if flotante and visual and not _recogido:
		visual.position.y = 0.35 + sin(_t * 3.0) * 0.08
		visual.rotate_y(delta * 1.5)


func _al_entrar(cuerpo: Node3D) -> void:
	if _recogido or retraso_recoger > 0.0:
		return
	if not cuerpo.is_in_group("jugador") or not cuerpo.has_method("recoger"):
		return
	var guardados := int(cuerpo.call("recoger", tipo, cantidad))
	if guardados < cantidad:
		# Mochila llena: se queda en el suelo lo que no cupo.
		cantidad -= guardados
		return
	_recogido = true

	# Pequeño "pop" hacia el jugador antes de desaparecer.
	var tween := create_tween().set_parallel()
	tween.tween_property(visual, "scale", Vector3.ONE * 0.1, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "global_position", cuerpo.global_position, 0.18)
	tween.chain().tween_callback(queue_free)
