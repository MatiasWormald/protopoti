class_name JugadorRemoto
extends Node3D
## El personaje de otro jugador. No decide nada: copia lo que manda su dueño y suaviza el
## movimiento. Los enemigos lo ven y lo atacan como al jugador de aquí (grupo "jugadores").

const MODELO := preload("res://jugador/modelo/personaje_t_002.tscn")

var peer := 0
var nombre := ""
var muerto := false
var vida := 1.0
var vida_max := 1.0
var modelo: Node3D

var _destino := Vector3.ZERO
var _giro := 0.0
var _anim: AnimationPlayer
var _capa: CapaDefensa
var _arma := -1
var _anim_puesta := ""
var _accion := ""
var _nuevo := true
var _etiqueta: Label3D
var _armas: Array[DatosArma] = []


## Lo que se manda de uno mismo: posición, giro, animación, arma, postura y vida.
static func describir(j: Node) -> Array:
	var ap: AnimationPlayer = j.animation_player
	var capa: CapaDefensa = j.capa_defensa
	return [j.global_position, j.modelo.rotation.y, String(ap.current_animation),
		ap.current_animation_position if ap.is_playing() else 0.0, ap.speed_scale,
		j.armas_del_juego().find(j._arma_actual()), j._postura() if capa and capa._postura_activa else "",
		capa._actual if capa and capa._peso_objetivo > 0.0 else "", j.muerto, j.vida, j.vida_max]


func _ready() -> void:
	add_to_group("jugadores")
	# El origen está a la altura del pecho, como en el jugador.
	modelo = MODELO.instantiate()
	modelo.transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.5), Vector3(0, -0.0075, 0))
	add_child(modelo)
	_anim = modelo.get_node("AnimationPlayer")
	var local := get_tree().get_first_node_in_group("jugador")
	_armas = local.armas_del_juego()
	var esqueleto: Skeleton3D = modelo.get_node("Esqueleto/Skeleton3D")
	if local.animaciones_defensa:
		_capa = CapaDefensa.new()
		_capa.cargar(local.animaciones_defensa)
		esqueleto.add_child(_capa)
		_capa.agregar_de(_anim)
	_etiqueta = Label3D.new()
	_etiqueta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_etiqueta.position.y = 1.75
	_etiqueta.font_size = 54
	_etiqueta.outline_size = 14
	_etiqueta.modulate = Color(0.65, 0.9, 1.0)
	_etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	add_child(_etiqueta)


func recibir_estado(d: Array) -> void:
	if d.size() != 11 or not d[0] is Vector3 or not (d[0] as Vector3).is_finite():
		return
	_destino = d[0]
	_giro = float(d[1])
	if _nuevo or global_position.distance_to(_destino) > 12.0:
		global_position = _destino
		_nuevo = false
	var clip := String(d[2])
	if clip != "" and _anim.has_animation(clip):
		_anim.speed_scale = clampf(float(d[4]), 0.1, 4.0)
		var t := float(d[3])
		# Se vuelve a lanzar si cambia o si allí ha empezado otra vez.
		if clip != _anim_puesta or not _anim.is_playing() or t < _anim.current_animation_position - 0.35:
			_anim_puesta = clip
			_anim.play(clip, 0.12)
			if t > 0.25:
				_anim.seek(minf(t, _anim.current_animation_length))
	_equipar(int(d[5]))
	if _capa:
		_capa.poner_postura(String(d[6]), String(d[6]) != "")
		var accion := String(d[7])
		if accion != _accion:
			_accion = accion
			if accion == "":
				_capa.detener()
			else:
				_capa.reproducir(accion, accion.ends_with("Bloqueo"))
	var caido := bool(d[8])
	if caido != muerto:
		muerto = caido
		create_tween().tween_property(modelo, "rotation:x", -PI / 2.0 if muerto else 0.0, 0.5 if muerto else 0.01)
	vida = float(d[9])
	vida_max = maxf(float(d[10]), 1.0)
	_etiqueta.text = "%s\n%s" % [nombre, "Ha caído" if muerto else "■".repeat(clampi(ceili(vida / vida_max * 8.0), 0, 8)) + "□".repeat(8 - clampi(ceili(vida / vida_max * 8.0), 0, 8))]


func _process(delta: float) -> void:
	var f := 1.0 - exp(-14.0 * delta)
	global_position = global_position.lerp(_destino, f)
	modelo.rotation.y = lerp_angle(modelo.rotation.y, _giro, f)


func _equipar(cual: int) -> void:
	if cual == _arma:
		return
	_arma = cual
	var base := "Esqueleto/Skeleton3D/"
	var sitios: Array[Node3D] = []
	for ruta in ["ManoDerecha/Agarre", "ManoDerecha/Puno", "ManoIzquierda/Puno"]:
		var n := modelo.get_node_or_null(base + ruta) as Node3D
		sitios.append(n)
		if n:
			for hijo in n.get_children():
				hijo.queue_free()
	if cual < 0 or cual >= _armas.size():
		return
	var arma := _armas[cual]
	_colgar(sitios[2] if arma.en_mano_izquierda else (sitios[1] if arma.agarre_en_puno else sitios[0]), arma.modelo, arma.transform_en_mano)
	_colgar(sitios[1] if arma.en_mano_izquierda else sitios[2], arma.modelo_secundario, arma.transform_secundario)


func _colgar(donde: Node3D, escena: PackedScene, como: Transform3D) -> void:
	if donde and escena:
		var m := escena.instantiate() as Node3D
		donde.add_child(m)
		m.transform = como


## Lo llama un enemigo de los que muevo yo.
func recibir_dano(dano: float, fuerza: Vector3, atacante: Node = null) -> bool:
	if muerto:
		return false
	Red.nodo().golpear_jugador(peer, dano, fuerza, atacante)
	return true
