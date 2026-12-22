class_name BiomeHazardZone
extends Node3D
## Zona peligrosa con aviso: gas, géiser, rayo o suelo que cede. Se borra sola.
## Hace daño llamando a `sufrir_clima(dano, zona)` del objetivo.

enum Kind { GAS, GEYSER, LIGHTNING, SINK }

const RADIUS: Dictionary[Kind, float] = {Kind.GAS: 4.0, Kind.GEYSER: 2.6, Kind.LIGHTNING: 3.0, Kind.SINK: 3.2}
## Segundos de aviso antes de hacer daño.
const WARNING: Dictionary[Kind, float] = {Kind.GAS: 1.5, Kind.GEYSER: 1.6, Kind.LIGHTNING: 1.1, Kind.SINK: 0.8}
const ACTIVE: Dictionary[Kind, float] = {Kind.GAS: 16.0, Kind.GEYSER: 1.8, Kind.LIGHTNING: 0.25, Kind.SINK: 22.0}
const COLORS: Dictionary[Kind, Color] = {
	Kind.GAS: Color(0.65, 0.85, 0.25), Kind.GEYSER: Color(0.75, 0.95, 1.0),
	Kind.LIGHTNING: Color(0.75, 0.85, 1.0), Kind.SINK: Color(0.4, 0.3, 0.2)}

var kind: Kind = Kind.GAS
## Daño por segundo; en el rayo, daño de un golpe.
var damage: float = 5.0
var target: Node3D
## Color del suelo, para las zonas que se hunden.
var tint: Color = Color(0.4, 0.3, 0.2)

var _age: float = 0.0
var _struck: bool = false
var _ring: MeshInstance3D
var _ring_material: StandardMaterial3D
var _particles: GPUParticles3D
var _flash: OmniLight3D


func _ready() -> void:
	add_to_group("zonas_clima")
	var radius: float = RADIUS[kind]
	var color: Color = tint if kind == Kind.SINK else COLORS[kind]
	_ring_material = StandardMaterial3D.new()
	_ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring_material.albedo_color = Color(color, 0.0)
	_ring_material.albedo_texture = _wall_fade()
	# Cilindro bajo: corta el terreno y se ve aunque haya pendiente.
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 2.4
	mesh.radial_segments = 28
	mesh.rings = 1
	mesh.cap_top = false
	mesh.cap_bottom = false
	_ring = MeshInstance3D.new()
	_ring.mesh = mesh
	_ring.material_override = _ring_material
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)

	if kind != Kind.LIGHTNING:
		_particles = _build_particles(radius, color)
		add_child(_particles)
	else:
		_flash = OmniLight3D.new()
		_flash.light_color = color
		_flash.omni_range = 40.0
		_flash.light_energy = 0.0
		_flash.position.y = 4.0
		add_child(_flash)


func _process(delta: float) -> void:
	_age += delta
	var warning: float = WARNING[kind]
	var active: float = ACTIVE[kind]
	if _age < warning:
		_ring_material.albedo_color.a = 0.35 + 0.5 * absf(sin(_age * 9.0))
		return
	var t: float = _age - warning
	if t > active:
		_ring_material.albedo_color.a = move_toward(_ring_material.albedo_color.a, 0.0, delta)
		if _particles:
			_particles.emitting = false
		if _flash:
			_flash.light_energy = move_toward(_flash.light_energy, 0.0, delta * 60.0)
		if t > active + 2.5:
			queue_free()
		return

	if kind == Kind.LIGHTNING:
		if not _struck:
			_struck = true
			_flash.light_energy = 14.0
			_draw_bolt()
			if _touches():
				target.call("sufrir_clima", damage, self)
		return
	_ring_material.albedo_color.a = 0.6 if kind == Kind.SINK else 0.45
	_particles.emitting = true
	if _touches():
		target.call("sufrir_clima", damage * delta, self)


## La pared del anillo se desvanece hacia arriba, como un resplandor que sale del suelo.
static func _wall_fade() -> GradientTexture2D:
	var fade: Gradient = Gradient.new()
	fade.set_color(0, Color(1.0, 1.0, 1.0, 0.0))
	fade.set_color(1, Color(1.0, 1.0, 1.0, 1.0))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = fade
	texture.width = 4
	texture.height = 64
	texture.fill_from = Vector2(0.0, 0.0)
	# En un cilindro de Godot, la pared ocupa la mitad superior de la textura.
	texture.fill_to = Vector2(0.0, 0.5)
	return texture


func _touches() -> bool:
	if not is_instance_valid(target):
		return false
	var d: Vector3 = target.global_position - global_position
	# Saltar o subirse a algo libra del suelo que se hunde, pero no del gas.
	var top: float = 2.2 if kind == Kind.SINK else 5.0
	return Vector2(d.x, d.z).length() < RADIUS[kind] and d.y > -2.0 and d.y < top


func _build_particles(radius: float, color: Color) -> GPUParticles3D:
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	process.emission_ring_axis = Vector3.UP
	process.emission_ring_radius = radius * 0.9
	process.emission_ring_inner_radius = 0.0
	process.emission_ring_height = 0.1
	process.direction = Vector3.UP
	process.spread = 12.0
	var size: float = 0.9
	var particles: GPUParticles3D = GPUParticles3D.new()
	particles.amount = 26
	particles.lifetime = 2.6
	match kind:
		Kind.GAS:
			process.initial_velocity_min = 0.4
			process.initial_velocity_max = 1.1
			process.gravity = Vector3.ZERO
		Kind.GEYSER:
			process.emission_ring_radius = radius * 0.3
			process.initial_velocity_min = 11.0
			process.initial_velocity_max = 15.0
			process.gravity = Vector3(0.0, -9.0, 0.0)
			particles.amount = 60
			particles.lifetime = 1.6
		Kind.SINK:
			process.initial_velocity_min = 0.2
			process.initial_velocity_max = 0.6
			process.gravity = Vector3(0.0, -0.6, 0.0)
			size = 0.35
	process.scale_min = 0.6
	process.scale_max = 1.5
	var fade: Gradient = Gradient.new()
	fade.set_color(0, Color(color, 0.0))
	fade.add_point(0.2, Color(color, 0.45))
	fade.set_color(fade.get_point_count() - 1, Color(color, 0.0))
	var ramp: GradientTexture1D = GradientTexture1D.new()
	ramp.gradient = fade
	process.color_ramp = ramp
	particles.process_material = process
	particles.draw_pass_1 = WeatherParticles.soft_quad(size)
	particles.emitting = kind != Kind.GEYSER
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return particles


func _draw_bolt() -> void:
	var mesh: ImmediateMesh = ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var p: Vector3 = Vector3.ZERO
	for i: int in 13:
		mesh.surface_add_vertex(p + Vector3(-0.12, 0.0, 0.0))
		mesh.surface_add_vertex(p + Vector3(0.12, 0.0, 0.0))
		p += Vector3(randf_range(-1.6, 1.6), 5.0, randf_range(-1.6, 1.6))
	mesh.surface_end()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(1.0, 1.0, 1.0)
	material.emission_enabled = true
	material.emission = COLORS[Kind.LIGHTNING]
	material.emission_energy_multiplier = 6.0
	material.disable_fog = true
	var bolt: MeshInstance3D = MeshInstance3D.new()
	bolt.mesh = mesh
	bolt.material_override = material
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bolt)
	var tween: Tween = create_tween()
	tween.tween_interval(0.22)
	tween.tween_callback(bolt.queue_free)
