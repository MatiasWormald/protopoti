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
## Inclinación del cuerpo entero, buceando.
var _cabeceo := 0.0
var _anim: AnimationPlayer
var _capa: CapaDefensa
var _cuerpo: CapaCuerpo
var _vel := Vector3.ZERO
var _t_estado := 0.0
## Golpes en los que las piernas no andan solas (giros y saltos).
## Lo que los enemigos miran para descubrirlo (ver Sigilo).
var agachado := false
var ruido := 0.0
var visibilidad := 1.0
var _golpes := {}
var atacando: bool:
	get:
		return _golpes.has(_anim_puesta)
var _arma := -1
var _anim_puesta := ""
var _accion := ""
var _nuevo := true
var _etiqueta: Label3D
var _armas: Array[DatosArma] = []
var _modelo_arma: Node3D
var _escudo: EscudoVolador
var _escudo_a := Vector3.ZERO
var _escudo_donde := -1
var _gemelo: EscudoVolador
var _gemelo_a := Vector3.ZERO
var _orbita: OrbitaEscudos
## Por donde le dan mis armas con el PvP activado.
var blanco: BlancoJugador
var _brillo: StandardMaterial3D
const COLOR_AMIGO := Color(0.65, 0.9, 1.0)
const COLOR_RIVAL := Color(1.0, 0.45, 0.35)


## Lo que se manda de uno mismo: posición, giro, animación, arma, postura y vida.
static func describir(j: Node) -> Array:
	var ap: AnimationPlayer = j.animation_player
	var capa: CapaDefensa = j.capa_defensa
	return [j.global_position, j.modelo.rotation.y, String(ap.current_animation),
		ap.current_animation_position if ap.is_playing() else 0.0, ap.speed_scale,
		j.armas_del_juego().find(j._arma_actual()) if not j.natacion.nadando else -1, j._postura() if capa and capa._postura_activa else "",
		capa._actual if capa and capa._peso_objetivo > 0.0 else "", j.muerto, j.vida, j.vida_max,
		_escudo_de(j), j.lanza_escudo.volando.global_position if is_instance_valid(j.lanza_escudo.volando) else Vector3.ZERO,
		j.lanza_escudo.gemelo.global_position if is_instance_valid(j.lanza_escudo.gemelo) else Vector3.ZERO,
		is_instance_valid(j.lanza_escudo.orbita), j.agachado, j.ruido, j.visibilidad, j._apunta, j.modelo.rotation.x]


## 0 = en la derecha, 1 = en la izquierda, 2 = volando, 3 = aún no ha vuelto.
static func _escudo_de(j: Node) -> int:
	var l: LanzaEscudo = j.lanza_escudo
	if is_instance_valid(l.volando):
		return 2
	return 3 if l.fuera() else (1 if l.izquierda else 0)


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
		_cuerpo = CapaCuerpo.new()
		esqueleto.add_child(_cuerpo)
		_cuerpo.preparar(_anim)
		_capa = CapaDefensa.new()
		_capa.cargar(local.animaciones_defensa)
		esqueleto.add_child(_capa)
		_capa.agregar_de(_anim)
		_cuerpo.defensa = _capa
	for arma in _armas:
		var lista: Array[DatosAtaque] = local._todos_los_ataques(arma)
		if arma.maestria:
			for m in arma.maestria.desbloqueos:
				if m.ataque:
					lista.append(m.ataque)
				lista.append_array(m.combo_ligero)
				lista.append_array(m.combo_pesado)
		for a in lista:
			_golpes[String(a.animacion)] = a.cuerpo_entero
	_etiqueta = Label3D.new()
	_etiqueta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_etiqueta.position.y = 1.75
	_etiqueta.font_size = 54
	_etiqueta.outline_size = 14
	_etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	add_child(_etiqueta)
	blanco = BlancoJugador.new()
	blanco.remoto = self
	add_child(blanco)
	# Destello al recibir mis golpes.
	_brillo = StandardMaterial3D.new()
	_brillo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_brillo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_brillo.albedo_color = Color(1, 1, 1, 0)
	for m in modelo.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_overlay = _brillo
	cambiar_pvp()


## Su nombre sale en rojo con el PvP activado.
func cambiar_pvp() -> void:
	blanco.activar(Red.pvp())
	_etiqueta.modulate = COLOR_RIVAL if Red.pvp() else COLOR_AMIGO


## Lo que le ha hecho mi golpe (lo dice él).
func contar_golpe(dano: float, que: String) -> void:
	if dano > 0.0:
		_brillo.albedo_color.a = 0.6
		create_tween().tween_property(_brillo, "albedo_color:a", 0.0, 0.15)
	var n := Label3D.new()
	n.text = que if que != "" else str(roundi(maxf(dano, 1.0)))
	n.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	n.font_size = 64
	n.outline_size = 12
	n.modulate = Color(0.75, 0.9, 1.0) if que != "" else Color(1, 0.3, 0.2)
	get_parent().add_child(n)
	n.global_position = global_position + Vector3(randf_range(-0.4, 0.4), 1.0, 0)
	var t := n.create_tween().set_parallel()
	t.tween_property(n, "global_position:y", n.global_position.y + 1.2, 0.8)
	t.tween_property(n, "modulate:a", 0.0, 0.8)
	t.chain().tween_callback(n.queue_free)


## Le he parado un golpe. De lejos (un escudo lanzado) no se queda aturdido.
func recibir_parada(segundos: float) -> void:
	var local := get_tree().get_first_node_in_group("jugador") as Node3D
	if local and local.global_position.distance_to(global_position) < 4.5:
		blanco.exponer(minf(segundos, 1.2))
		Red.parar_rival(peer, minf(segundos, 1.2))


func recibir_estado(d: Array) -> void:
	if d.size() != 20 or not d[0] is Vector3 or not (d[0] as Vector3).is_finite():
		return
	var ahora := Time.get_ticks_msec() / 1000.0
	if not _nuevo and ahora - _t_estado < 0.5:
		var v := ((d[0] as Vector3) - _destino) / maxf(ahora - _t_estado, 0.02)
		_vel = _vel.lerp(v.limit_length(12.0), 0.5)
	else:
		_vel = Vector3.ZERO
	_t_estado = ahora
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
	if d[12] is Vector3 and (d[12] as Vector3).is_finite():
		_mover_escudo(int(d[11]), d[12])
	if d[13] is Vector3 and (d[13] as Vector3).is_finite():
		_mover_gemelo(d[13], bool(d[14]))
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
		if not _anim.has_animation("Morir"):
			create_tween().tween_property(modelo, "rotation:x", -PI / 2.0 if muerto else 0.0, 0.5 if muerto else 0.01)
	vida = float(d[9])
	agachado = bool(d[15])
	ruido = clampf(float(d[16]), 0.0, 30.0)
	visibilidad = clampf(float(d[17]), 0.05, 1.0)
	if _cuerpo:
		_cuerpo.apunta = clampf(float(d[18]), -1.0, 1.0)
	_cabeceo = clampf(float(d[19]), -1.6, 1.6)
	if _capa:
		_capa.agachado = agachado
	vida_max = maxf(float(d[10]), 1.0)
	_etiqueta.text = "%s\n%s" % [nombre, "Ha caído" if muerto else "■".repeat(clampi(ceili(vida / vida_max * 8.0), 0, 8)) + "□".repeat(8 - clampi(ceili(vida / vida_max * 8.0), 0, 8))]


## El escudo arrojadizo: en una mano, en la otra o en el aire.
func _mover_escudo(donde: int, pos: Vector3) -> void:
	var arma: DatosArma = _armas[_arma] if _arma >= 0 and _arma < _armas.size() else null
	if arma == null or arma.escudo == null:
		if is_instance_valid(_escudo):
			_escudo.queue_free()
		_escudo_donde = -1
		return
	if donde == 2:
		if not is_instance_valid(_escudo):
			_escudo = _escudo_visto(arma, pos)
		_escudo_a = pos
	elif is_instance_valid(_escudo):
		_escudo.queue_free()
	if donde == _escudo_donde:
		return
	_escudo_donde = donde
	var m: Node3D = _modelo_arma
	if not is_instance_valid(m):
		return
	m.visible = donde < 2
	if donde < 2:
		m.reparent(modelo.get_node("Esqueleto/Skeleton3D/" + ("ManoIzquierda/Puno" if donde == 1 else "ManoDerecha/Puno")), false)
		m.transform = arma.escudo.transform_izquierda if donde == 1 else arma.transform_en_mano


## El segundo escudo (cuando se lanzan dos) y los que giran alrededor.
func _mover_gemelo(pos: Vector3, girando: bool) -> void:
	var arma: DatosArma = _armas[_arma] if _arma >= 0 and _arma < _armas.size() else null
	var hay := arma != null and arma.escudo != null
	if hay and pos != Vector3.ZERO:
		if not is_instance_valid(_gemelo):
			_gemelo = _escudo_visto(arma, pos)
		_gemelo_a = pos
	elif is_instance_valid(_gemelo):
		_gemelo.queue_free()
	if hay and girando and not muerto:
		if not is_instance_valid(_orbita):
			_orbita = OrbitaEscudos.crear(get_parent(), self, arma, 1.5, true)
	elif is_instance_valid(_orbita):
		_orbita.terminar()


func _escudo_visto(arma: DatosArma, pos: Vector3) -> EscudoVolador:
	var e := EscudoVolador.new()
	e.solo_visual = true
	e.datos = arma.escudo
	get_parent().add_child(e)
	e.preparar(arma.modelo, 1.5)
	e.global_position = pos
	return e


func _exit_tree() -> void:
	for n: Variant in [_escudo, _gemelo, _orbita]:
		if is_instance_valid(n):
			n.queue_free()


func _process(delta: float) -> void:
	if is_instance_valid(_escudo):
		_escudo.mover_a(_escudo.global_position.lerp(_escudo_a, 1.0 - exp(-20.0 * delta)))
	if is_instance_valid(_gemelo):
		_gemelo.mover_a(_gemelo.global_position.lerp(_gemelo_a, 1.0 - exp(-20.0 * delta)))
	var f := 1.0 - exp(-14.0 * delta)
	global_position = global_position.lerp(_destino, f)
	modelo.rotation.y = lerp_angle(modelo.rotation.y, _giro, f)
	if not muerto:
		modelo.rotation.x = lerpf(modelo.rotation.x, _cabeceo, f)
	if _cuerpo:
		var andando := _anim_puesta in CapaCuerpo.PASOS
		var golpeando: bool = _golpes.has(_anim_puesta) and not _golpes[_anim_puesta] and _vel.length() < 3.0 and absf(_vel.y) < 0.8
		if _capa:
			_capa.marcar_paso(_anim_puesta if andando else "", _anim.current_animation_position / maxf(_anim.current_animation_length, 0.01) if andando else 0.0)
		_cuerpo.actualizar(_vel, modelo.rotation.y, andando, golpeando, not muerto and (andando or golpeando))


func _equipar(cual: int) -> void:
	if cual == _arma:
		return
	_arma = cual
	_escudo_donde = -1
	_modelo_arma = null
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
	_modelo_arma = _colgar(sitios[2] if arma.en_mano_izquierda else (sitios[1] if arma.agarre_en_puno else sitios[0]), arma.modelo, arma.transform_en_mano)
	if arma.estela and _modelo_arma:
		EstelaArma.crear(arma, _modelo_arma, self)
	_colgar(sitios[1] if arma.en_mano_izquierda else sitios[2], arma.modelo_secundario, arma.transform_secundario)


func _colgar(donde: Node3D, escena: PackedScene, como: Transform3D) -> Node3D:
	if donde and escena:
		var m := escena.instantiate() as Node3D
		donde.add_child(m)
		m.transform = como
		return m
	return null


## Lo llama un enemigo de los que muevo yo.
func recibir_dano(dano: float, fuerza: Vector3, atacante: Node = null) -> bool:
	if muerto:
		return false
	Red.nodo().golpear_jugador(peer, dano, fuerza, atacante)
	return true
