class_name Crater
extends Node3D
## El cráter donde empieza la partida: el meteorito roto, los pedruscos quemados y el humo.
## También dirige la escena en la que el jugador despierta (solo en las partidas nuevas).
##
## El hoyo lo excava MapaBiomas; la animación «Despertar» la crea modelos_fuente/personaje/despertar.py.
## El jugador NO debe enterarse aquí de que viene de otro planeta: cree que algo le cayó cerca.

signal despierto

const METEORITO := preload("res://assets/blender_exports/meteorito.glb")
const ANIMACION := "Despertar"
## Segundos hasta que devuelve el control y hasta que la cámara está en su sitio.
const DURACION := 12.8
const VUELVE_CAMARA := 9.9
## El humo y las brasas se apagan tras este tiempo de partida.
const MINUTOS_HUMEANDO := 20.0

## [segundo en que sale, segundo en que se va, texto]
const FRASES := [
	[2.4, 5.0, "...mi cabeza..."],
	[5.8, 8.6, "Algo cayó del cielo. Y sigo vivo."],
	[9.4, 12.4, "¿Qué hacía yo aquí? No recuerdo nada..."],
]
## Lo que se ve por los párpados: [segundo, cuánto tapa el negro].
const PARPADOS := [[0.0, 1.0], [0.8, 1.0], [1.7, 0.45], [2.1, 0.97], [2.9, 0.3], [3.3, 0.75], [4.2, 0.0]]
## La cámara alrededor del jugador: [segundo, grados (0 = delante, 90 = a su izquierda), distancia, altura, altura a la que mira].
const CAMARA := [
	[0.0, 38.0, 2.3, 0.45, 0.3], [3.0, 40.0, 2.4, 0.5, 0.45], [5.6, 58.0, 3.0, 0.8, 0.8],
	[8.3, 80.0, 3.6, 1.3, 1.3], [10.5, 112.0, 4.0, 2.1, 1.8], [12.8, 172.0, 4.2, 2.9, 2.2],
]

var mapa: MapaBiomas
var jugador: Node3D
var despertando := false

var _t := 0.0
var _camara: Camera3D
var _capa: CanvasLayer
var _negro: ColorRect
var _texto: Label
var _humo: Array[CPUParticles3D] = []
var _luz: OmniLight3D
var _t_humo := 0.0


func _ready() -> void:
	var c := MapaBiomas.CRATER
	position = Vector3(c.x, mapa.altura(c.x, c.y), c.y)
	_poner_meteorito()
	_poner_pedruscos()
	_poner_humo()
	set_process_input(false)


# =========================================================
# LO QUE HAY EN EL CRÁTER
# =========================================================

func _poner_meteorito() -> void:
	var cuerpo := StaticBody3D.new()
	# Detrás del jugador y a un lado, con la abertura hacia él.
	cuerpo.position = Vector3(-3.4, 0.95, 3.3)
	cuerpo.rotation.y = atan2(3.4, -3.3)
	add_child(cuerpo)
	var vista: Node3D = METEORITO.instantiate()
	cuerpo.add_child(vista)
	for m: MeshInstance3D in vista.find_children("*", "MeshInstance3D", true, false):
		var forma := CollisionShape3D.new()
		forma.shape = m.mesh.create_trimesh_shape()
		(forma.shape as ConcavePolygonShape3D).backface_collision = true
		cuerpo.add_child(forma)


func _poner_pedruscos() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/crater" % mapa.semilla)
	var quemado := StandardMaterial3D.new()
	quemado.albedo_color = Color(0.4, 0.36, 0.34)
	quemado.vertex_color_use_as_albedo = true
	quemado.roughness = 0.95
	var mallas := [MallasNaturaleza.roca(0.5, 1), MallasNaturaleza.roca(0.5, 2), MallasNaturaleza.roca(0.5, 3)]
	for i in 26:
		var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / 26.0
		var r := rng.randf_range(4.5, MapaBiomas.CRATER_FIN)
		var tam := rng.randf_range(0.25, 1.0) * (1.5 if i % 6 == 0 else 1.0)
		var p := Vector2(sin(a), cos(a)) * r
		# Sin piedras donde está tumbado, donde cayó el meteorito ni en la salida hacia la fogata.
		if p.distance_to(Vector2(-3.4, 3.3)) < 3.2 or (absf(p.x) < 2.2 and p.y < 0.0):
			continue
		var roca := MeshInstance3D.new()
		roca.mesh = mallas[i % 3]
		roca.material_override = quemado
		roca.scale = Vector3.ONE * tam
		roca.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))
		roca.position = Vector3(p.x, _suelo(p) - 0.12 * tam, p.y)
		add_child(roca)
		# Las del fondo son bajas y no estorban para salir.
		if tam > 0.8 and r > MapaBiomas.CRATER_BORDE + 1.0:
			roca.create_convex_collision()


func _suelo(p: Vector2) -> float:
	return mapa.altura(position.x + p.x, position.z + p.y) - position.y


func _poner_humo() -> void:
	for p: Vector2 in [Vector2(-3.4, 3.3), Vector2(4.2, 3.8), Vector2(5.5, -3.0)]:
		var h := CPUParticles3D.new()
		h.position = Vector3(p.x, _suelo(p) + 0.2, p.y)
		h.amount = 14
		h.lifetime = 5.0
		h.preprocess = 5.0
		h.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		h.emission_sphere_radius = 0.6
		h.direction = Vector3(0.25, 1.0, 0.1)
		h.spread = 10.0
		h.gravity = Vector3(0.1, 0.12, 0.0)
		h.initial_velocity_min = 0.5
		h.initial_velocity_max = 0.9
		h.scale_amount_min = 0.8
		h.scale_amount_max = 1.5
		var crece := Curve.new()
		crece.add_point(Vector2(0, 0.35))
		crece.add_point(Vector2(1, 1.0))
		h.scale_amount_curve = crece
		var color := Gradient.new()
		color.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
		color.colors = PackedColorArray([Color(0.3, 0.28, 0.27, 0.0), Color(0.32, 0.3, 0.29, 0.28), Color(0.5, 0.5, 0.5, 0.0)])
		h.color_ramp = color
		h.mesh = _malla_humo()
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		h.visibility_range_end = 90.0
		add_child(h)
		_humo.append(h)
	_luz = OmniLight3D.new()
	_luz.light_color = Color(1.0, 0.62, 0.25)
	_luz.light_energy = 1.6
	_luz.omni_range = 5.0
	_luz.distance_fade_enabled = true
	_luz.position = Vector3(-3.0, 1.0, 2.9)
	add_child(_luz)


static func _malla_humo() -> Mesh:
	var redondo := Gradient.new()
	redondo.set_color(0, Color.WHITE)
	redondo.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = redondo
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var malla := QuadMesh.new()
	malla.size = Vector2(1.5, 1.5)
	malla.material = mat
	return malla


# =========================================================
# EL DESPERTAR
# =========================================================

## Tumba al jugador en el fondo y tapa la pantalla. La escena corre al llamar a `empezar`.
func preparar() -> void:
	despertando = true
	_t = 0.0
	jugador.set_physics_process(false)
	jugador.set("velocity", Vector3.ZERO)
	# El origen del jugador está a la altura de la cadera; sus pies, 1,5 m más abajo.
	jugador.global_position = global_position + Vector3(0, 1.5, 0)
	# De cara a la fogata del inicio (-Z).
	(jugador.get("modelo") as Node3D).rotation = Vector3(0, PI, 0)
	(jugador.get("pivote_camara") as Node3D).rotation.y = 0.0
	_ver_armas(false)
	(jugador.get("hud") as CanvasLayer).visible = false
	var ap: AnimationPlayer = jugador.get("animation_player")
	ap.speed_scale = 1.0
	ap.play(ANIMACION)
	ap.seek(0.0, true)
	ap.pause()

	_camara = Camera3D.new()
	var suya: Camera3D = jugador.get("camara")
	_camara.fov = 50.0
	_camara.far = suya.far
	_camara.near = 0.05
	add_child(_camara)
	_camara.make_current()
	_mover_camara()

	_capa = CanvasLayer.new()
	_capa.layer = 15
	add_child(_capa)
	_negro = ColorRect.new()
	_negro.color = Color.BLACK
	_negro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_capa.add_child(_negro)
	_texto = EstiloMenu.etiqueta("", 24, Color(0.95, 0.92, 0.84))
	_texto.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_texto.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_texto.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_texto.offset_bottom = -78.0
	_texto.add_theme_constant_override("outline_size", 7)
	_texto.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	_capa.add_child(_texto)
	var ayuda := EstiloMenu.etiqueta("Espacio: saltar", 15, Color(1, 1, 1, 0.5))
	ayuda.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ayuda.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ayuda.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ayuda.offset_right = -20.0
	ayuda.offset_bottom = -16.0
	_capa.add_child(ayuda)
	set_process_input(true)


func empezar() -> void:
	(jugador.get("animation_player") as AnimationPlayer).play(ANIMACION)


## `saltado`: el jugador no quiere ver el resto.
func terminar(saltado := false) -> void:
	if not despertando:
		return
	despertando = false
	set_process_input(false)
	var ap: AnimationPlayer = jugador.get("animation_player")
	ap.play(jugador.get("ANIM_IDLE"), 0.0 if saltado else 0.5)
	jugador.set("animacion_actual", jugador.get("ANIM_IDLE"))
	# El espacio que salta la escena no debe hacer saltar al personaje.
	jugador.set("buffer_salto", 0.0)
	jugador.set_physics_process(true)
	(jugador.get("camara") as Camera3D).make_current()
	(jugador.get("hud") as CanvasLayer).visible = true
	_ver_armas(true)
	_camara.queue_free()
	_capa.queue_free()
	despierto.emit()


func _ver_armas(si: bool) -> void:
	for sitio in ["mano", "puno_derecho", "puno_izquierdo", "cintura"]:
		var n: Node3D = jugador.get(sitio)
		if n:
			n.visible = si
	var defensa: SkeletonModifier3D = jugador.get("capa_defensa")
	if defensa:
		defensa.active = si


## Mientras despierta no llega nada al juego: ni el mapa, ni la pausa, ni guardar.
func _input(evento: InputEvent) -> void:
	var tecla := evento as InputEventKey
	if tecla and tecla.pressed and not tecla.echo and tecla.physical_keycode in [KEY_SPACE, KEY_ESCAPE, KEY_ENTER]:
		get_viewport().set_input_as_handled()
		terminar(true)
		return
	if tecla or evento is InputEventMouse:
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_t_humo -= delta
	if _t_humo <= 0.0:
		_t_humo = 5.0
		var humea := Guardado.tiempo_jugado < MINUTOS_HUMEANDO * 60.0
		_luz.visible = humea
		for h in _humo:
			h.emitting = humea
	if not despertando:
		return
	var ap: AnimationPlayer = jugador.get("animation_player")
	if not ap.is_playing():
		if _t > 1.0:
			terminar()
		return
	_t = ap.current_animation_position
	_negro.color.a = _en(PARPADOS, 1)
	_mover_camara()
	_texto.modulate.a = 0.0
	for f: Array in FRASES:
		if _t > f[0] and _t < f[1]:
			_texto.text = f[2]
			_texto.modulate.a = minf(smoothstep(f[0], f[0] + 0.5, _t), 1.0 - smoothstep(f[1] - 0.5, f[1], _t))
	if _t >= DURACION - 0.05:
		terminar()


func _mover_camara() -> void:
	var a := deg_to_rad(_en(CAMARA, 1))
	# Delante del jugador es -Z.
	var ojo := global_position + Vector3(sin(a), 0, -cos(a)) * _en(CAMARA, 2) + Vector3.UP * _en(CAMARA, 3)
	var mira := global_position + Vector3(0, _en(CAMARA, 4), -0.45 * (1.0 - smoothstep(4.0, 8.0, _t)))
	var propia := Transform3D(Basis.IDENTITY, ojo).looking_at(mira)
	# Al final se une con la cámara normal, para que no haya corte.
	var suya: Camera3D = jugador.get("camara")
	var une := smoothstep(VUELVE_CAMARA, DURACION - 0.1, _t)
	_camara.global_transform = propia.interpolate_with(suya.global_transform, une)
	_camara.fov = lerpf(50.0, suya.fov, une)


## Valor de una columna de la tabla en el segundo actual.
func _en(tabla: Array, columna: int) -> float:
	for i in range(1, tabla.size()):
		if _t < tabla[i][0]:
			return lerpf(tabla[i - 1][columna], tabla[i][columna], smoothstep(tabla[i - 1][0], tabla[i][0], _t))
	return tabla[-1][columna]
