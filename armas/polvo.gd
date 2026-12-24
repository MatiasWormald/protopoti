class_name Polvo
extends RefCounted
## Tierra que salta al pisar fuerte o al clavar el arma en el suelo. Es solo un adorno.

const TIERRA := Color(0.62, 0.55, 0.44, 0.5)
const PIEDRA := Color(0.36, 0.32, 0.27)


## `cuanto`: 1 = un golpe normal. Con `piedras` saltan también trozos.
static func crear(escena: Node, donde: Vector3, cuanto: float, piedras := false) -> void:
	if escena == null:
		return
	_soltar(escena, donde, TIERRA, int(6.0 + 6.0 * cuanto), 0.22 * sqrt(cuanto), 0.55, 1.5 * sqrt(cuanto), 0.8, 85.0)
	if piedras:
		_soltar(escena, donde, PIEDRA, int(5.0 * cuanto), 0.07, 0.6, 5.0 * sqrt(cuanto), 13.0, 40.0)


static func _soltar(escena: Node, donde: Vector3, color: Color, cuantas: int, tam: float, dura: float, fuerza: float, peso: float, abre: float) -> void:
	var p := CPUParticles3D.new()
	var bola := SphereMesh.new()
	bola.radius = tam * 0.5
	bola.height = tam
	bola.radial_segments = 6
	bola.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		var se_va := Gradient.new()
		se_va.set_color(0, Color.WHITE)
		se_va.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
		p.color_ramp = se_va
	bola.material = mat
	p.mesh = bola
	p.amount = maxi(cuantas, 1)
	p.lifetime = dura
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = abre
	p.initial_velocity_min = fuerza * 0.4
	p.initial_velocity_max = fuerza
	p.gravity = Vector3.DOWN * peso
	p.scale_amount_min = 0.5
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	escena.add_child(p)
	p.global_position = donde
	p.emitting = true
	p.finished.connect(p.queue_free)
