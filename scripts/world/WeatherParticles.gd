class_name WeatherParticles
extends GPUParticles3D
## Un solo emisor que sigue al jugador y cambia de aspecto: nieve, ceniza, arena o lluvia.
## Reutilizarlo evita tener un sistema de partículas por bioma.

enum Look { NONE, SNOW, ASH, SAND, RAIN }

const MAX_AMOUNT: int = 1400
const BOX: Vector3 = Vector3(12.0, 7.0, 12.0)
const LOOKS: Dictionary[BiomeData.HazardEvent, Look] = {
	BiomeData.HazardEvent.BLIZZARD: Look.SNOW, BiomeData.HazardEvent.ASH_FALL: Look.ASH,
	BiomeData.HazardEvent.DUST_STORM: Look.SAND, BiomeData.HazardEvent.SANDSTORM: Look.SAND,
	BiomeData.HazardEvent.THUNDERSTORM: Look.RAIN, BiomeData.HazardEvent.HURRICANE: Look.RAIN,
	BiomeData.HazardEvent.FLOOD: Look.RAIN}

## Parte de las partículas que se dibujan (depende de la calidad).
var quality: float = 1.0

var _look: Look = Look.NONE
var _process_material: ParticleProcessMaterial = ParticleProcessMaterial.new()
var _meshes: Dictionary[Look, Mesh] = {}

static var _soft_texture: GradientTexture2D


func _ready() -> void:
	amount = MAX_AMOUNT
	emitting = false
	visible = false
	local_coords = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_aabb = AABB(-BOX * 2.0, BOX * 4.0)
	_process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_process_material.emission_box_extents = BOX
	_process_material.gravity = Vector3.ZERO
	_process_material.spread = 6.0
	process_material = _process_material
	_meshes[Look.SNOW] = soft_quad(0.11)
	_meshes[Look.ASH] = soft_quad(0.12)
	_meshes[Look.SAND] = soft_quad(0.09)
	_meshes[Look.RAIN] = _streak()


func follow(p: Vector3, state: HazardState) -> void:
	var look: Look = LOOKS.get(state.event, Look.NONE)
	if look != _look:
		_look = look
		if look != Look.NONE:
			_apply(look)
			restart()
	var on: bool = look != Look.NONE and state.event_level > 0.02
	# `restart` enciende `emitting` por su cuenta: se mira también `visible`.
	if on != emitting or on != visible:
		emitting = on
		visible = on
	if not on:
		return
	amount_ratio = clampf(state.event_level * quality, 0.01, 1.0)
	# Se emite a barlovento, para que el viento traiga las partículas hacia la cámara.
	var fall: float = {Look.SNOW: 3.0, Look.ASH: 1.4, Look.SAND: 0.6, Look.RAIN: 20.0}[look]
	var velocity: Vector3 = state.wind * (0.5 if look == Look.RAIN else 0.9) + Vector3.DOWN * fall
	global_position = p + Vector3(0.0, 3.0, 0.0) - velocity * lifetime * 0.35
	_process_material.direction = velocity.normalized()
	_process_material.initial_velocity_min = velocity.length() * 0.85
	_process_material.initial_velocity_max = velocity.length() * 1.15


func _apply(look: Look) -> void:
	lifetime = {Look.SNOW: 2.2, Look.ASH: 4.0, Look.SAND: 1.6, Look.RAIN: 0.7}[look]
	_process_material.color = {Look.SNOW: Color(1.0, 1.0, 1.0, 1.0), Look.ASH: Color(0.16, 0.15, 0.16, 0.95),
		Look.SAND: Color(0.62, 0.42, 0.22, 0.9), Look.RAIN: Color(0.85, 0.92, 1.0, 0.6)}[look]
	_process_material.scale_min = 0.6
	_process_material.scale_max = 1.6
	draw_pass_1 = _meshes[look]


## Cuadrado con un punto difuminado que siempre mira a la cámara.
static func soft_quad(size: float) -> QuadMesh:
	if _soft_texture == null:
		var fade: Gradient = Gradient.new()
		fade.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
		fade.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
		_soft_texture = GradientTexture2D.new()
		_soft_texture.gradient = fade
		_soft_texture.fill = GradientTexture2D.FILL_RADIAL
		_soft_texture.fill_from = Vector2(0.5, 0.5)
		_soft_texture.fill_to = Vector2(0.5, 0.0)
		_soft_texture.width = 64
		_soft_texture.height = 64
	var material: StandardMaterial3D = _material()
	material.albedo_texture = _soft_texture
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = material
	return quad


static func _streak() -> QuadMesh:
	var material: StandardMaterial3D = _material()
	material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	material.billboard_keep_scale = true
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.022, 0.8)
	quad.material = material
	return quad


static func _material() -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	# Están siempre cerca: la niebla solo las borraría.
	material.disable_fog = true
	return material
