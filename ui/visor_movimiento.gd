class_name VisorMovimiento
extends SubViewportContainer
## Una ventana con el personaje haciendo los movimientos que se le pidan, con el arma en la mano y en bucle.
## La usa MenuMaestria. Tiene su propio mundo: no toca nada de la partida y solo se dibuja mientras se ve.

const MODELO := preload("res://jugador/modelo/personaje_t_002.tscn")
## Segundos quieto entre una vuelta y la siguiente.
const PAUSA := 0.55
const ALTO_AIRE := 0.75


## Hace de jugador para el arma: el arco mira aquí si está tensando y la estela, si está golpeando.
class Maniqui extends Node3D:
	var atacando := false
	var ataque_actual: DatosAtaque
	var disparado := false
	var puno_derecho: Node3D


var _vp: SubViewport
var _mundo: Node3D
var _camara: Camera3D
var _muneco: Maniqui
var _modelo: Node3D
var _anim: AnimationPlayer
var _arma: DatosArma
var _golpes: Array[DatosAtaque] = []
var _aire := false
var _cual := -1
var _dados := 0
var _pausa := 0.2
var _t := 0.0
## Se llama al empezar cada golpe: (índice, cuántos hay).
signal cambia(i: int, total: int)


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_vp)
	_mundo = Node3D.new()
	_vp.add_child(_mundo)
	_decorado()
	_muneco = Maniqui.new()
	_mundo.add_child(_muneco)
	_modelo = MODELO.instantiate()
	_modelo.scale = Vector3.ONE * 0.5
	_muneco.add_child(_modelo)
	_anim = _modelo.get_node("AnimationPlayer")
	_muneco.puno_derecho = _modelo.get_node("Esqueleto/Skeleton3D/ManoDerecha/Puno")


func _decorado() -> void:
	var entorno := Environment.new()
	entorno.background_mode = Environment.BG_COLOR
	entorno.background_color = Color(0.055, 0.047, 0.04)
	entorno.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	entorno.ambient_light_color = Color(0.62, 0.6, 0.68)
	entorno.ambient_light_energy = 0.5
	entorno.tonemap_mode = Environment.TONE_MAPPER_AGX
	entorno.glow_enabled = true
	entorno.glow_intensity = 0.5
	entorno.fog_enabled = true
	entorno.fog_mode = Environment.FOG_MODE_DEPTH
	entorno.fog_light_color = entorno.background_color
	entorno.fog_depth_begin = 7.0
	entorno.fog_depth_end = 13.0
	var we := WorldEnvironment.new()
	we.environment = entorno
	_mundo.add_child(we)
	# Una luz cálida de frente y otra dorada por detrás, que recorta la silueta.
	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-38, 62, 0)
	luz.light_color = Color(1.0, 0.94, 0.84)
	luz.light_energy = 1.5
	luz.shadow_enabled = true
	_mundo.add_child(luz)
	var detras := DirectionalLight3D.new()
	detras.rotation_degrees = Vector3(-18, -128, 0)
	detras.light_color = Color(1.0, 0.72, 0.35)
	detras.light_energy = 1.6
	_mundo.add_child(detras)
	var suelo := MeshInstance3D.new()
	var disco := CylinderMesh.new()
	disco.top_radius = 9.0
	disco.bottom_radius = 9.0
	disco.height = 0.1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.17, 0.145, 0.12)
	mat.roughness = 0.95
	disco.material = mat
	suelo.mesh = disco
	suelo.position.y = -1.55
	_mundo.add_child(suelo)
	for r: float in [1.25, 1.33]:
		var aro := MeshInstance3D.new()
		var toro := TorusMesh.new()
		toro.inner_radius = r - 0.012
		toro.outer_radius = r + 0.012
		toro.rings = 48
		toro.ring_segments = 4
		var oro := StandardMaterial3D.new()
		oro.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		oro.albedo_color = Color(0.85, 0.62, 0.25)
		toro.material = oro
		aro.mesh = toro
		aro.position.y = -1.495
		_mundo.add_child(aro)
	_camara = Camera3D.new()
	_camara.fov = 38.0
	_mundo.add_child(_camara)


## Cambia lo que se ve. `en_el_aire` = se hace saltando.
func mostrar(arma: DatosArma, golpes: Array[DatosAtaque], en_el_aire := false) -> void:
	if arma != _arma:
		_poner_arma(arma)
	_golpes = golpes
	_aire = en_el_aire
	_cual = -1
	_pausa = 0.18
	_quieto(0.15)


func _poner_arma(arma: DatosArma) -> void:
	_arma = arma
	var base := "Esqueleto/Skeleton3D/"
	var sitios: Array[Node3D] = []
	for ruta in ["ManoDerecha/Agarre", "ManoDerecha/Puno", "ManoIzquierda/Puno"]:
		var n := _modelo.get_node(base + ruta) as Node3D
		sitios.append(n)
		for h in n.get_children():
			n.remove_child(h)
			h.queue_free()
	if arma == null:
		return
	var m := _colgar(sitios[2] if arma.en_mano_izquierda else (sitios[1] if arma.agarre_en_puno else sitios[0]), arma.modelo, arma.transform_en_mano)
	if m and m.has_method("preparar"):
		m.call("preparar", _muneco)
	if m and arma.estela:
		EstelaArma.crear(arma, m, _muneco)
	_colgar(sitios[1] if arma.en_mano_izquierda else sitios[2], arma.modelo_secundario, arma.transform_secundario)


func _colgar(donde: Node3D, escena: PackedScene, como: Transform3D) -> Node3D:
	if escena == null:
		return null
	var m := escena.instantiate() as Node3D
	donde.add_child(m)
	m.transform = como
	return m


func _quieto(mezcla: float) -> void:
	_muneco.atacando = false
	_muneco.ataque_actual = null
	var clip := String(_arma.anim_reposo) if _arma and _arma.anim_reposo != &"" else "AFK"
	if _anim.has_animation(clip):
		_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		_anim.play(clip, mezcla)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	var giro := 0.72 + sin(_t * 0.35) * 0.12
	_camara.position = Vector3(sin(giro) * 5.5, 0.6, cos(giro) * 5.5)
	_camara.look_at(Vector3(0.0, -0.12, 0.3))
	var alto := ALTO_AIRE if _aire and _muneco.atacando else 0.0
	_muneco.position.y = lerpf(_muneco.position.y, alto, 1.0 - exp(-9.0 * delta))
	if _golpes.is_empty():
		return
	if not _muneco.atacando:
		_pausa -= delta
		if _pausa <= 0.0:
			_empezar(0)
		return
	var atk := _golpes[_cual]
	var pos := _anim.current_animation_position
	var fps := _arma.fps_animacion
	var hits := atk.golpes()
	while _dados < hits.size() and pos >= atk.segundos(hits[_dados], fps):
		_efecto(atk, _dados)
		_dados += 1
		_muneco.disparado = true
	var ultimo := _cual == _golpes.size() - 1
	if pos >= atk.segundos(atk.frame_fin if ultimo else atk.get_frame_cancelar(), fps) or not _anim.is_playing():
		if ultimo:
			_pausa = PAUSA
			_quieto(0.3)
		else:
			_empezar(_cual + 1)


func _empezar(i: int) -> void:
	_cual = i
	_dados = 0
	var atk := _golpes[i]
	if not _anim.has_animation(atk.animacion):
		_golpes = []
		return
	_muneco.ataque_actual = atk
	_muneco.atacando = true
	_muneco.disparado = false
	_anim.play(atk.animacion, 0.1, atk.velocidad)
	_anim.seek(0.0)
	cambia.emit(i, _golpes.size())


## Lo mismo que se ve jugando, sin daño.
func _efecto(atk: DatosAtaque, cual: int) -> void:
	var pecho := _muneco.position
	var delante := Vector3.BACK
	if atk.tajo_dano > 0.0:
		var giro: float = atk.tajo_giros[mini(cual, atk.tajo_giros.size() - 1)]
		TajoVolador.crear_visto(_mundo, pecho + delante * 1.1, delante, giro, atk.tajo_ancho * 0.8, 7.0, atk.tajo_rapidez * 0.55, atk.tajo_color)
	if atk.destello > 0.0:
		Destello.de_punta(_mundo, pecho + delante * 1.6 + Vector3.DOWN * 0.1, delante, atk.destello, atk.color_destello)
	if atk.proyectil or not atk.tiro in ["ninguno", "orbita"]:
		Destello.de_punta(_mundo, pecho + delante * 1.0 + Vector3.UP * 0.1, delante, 6.0, Color(1.0, 0.95, 0.8, 0.7), 0.05)
	if atk.onda > 0.0:
		var suelo := atk.onda_por_el_suelo
		OndaExpansiva.crear(_mundo, Vector3(0, -1.4, 0) if suelo else pecho + delante * 0.9, Vector3.UP if suelo else delante, atk.onda, atk.color_onda, 0.0 if suelo else 1.4)
