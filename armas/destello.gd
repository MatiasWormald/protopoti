class_name Destello
extends RefCounted
## Brillos de un instante: la punta de una estocada a fondo y el chispazo de un corte. Son solo un adorno.

const DURA := 0.2

static var _sombreador: Shader


## Una aguja de luz que sale de la punta del arma hacia delante.
static func de_punta(escena: Node, desde: Vector3, hacia: Vector3, largo: float, color: Color, grueso := 0.22) -> void:
	_aguja(escena, desde, hacia, largo, grueso, color, DURA)
	_aguja(escena, desde, hacia, largo * 0.6, grueso * 2.0, Color(color, color.a * 0.45), DURA * 0.8)


## Un tajo de luz cruzado sobre lo que se acaba de cortar.
static func chispazo(escena: Node, donde: Vector3, eje: Vector3, color: Color, tam: float) -> void:
	if escena == null:
		return
	_aguja(escena, donde - eje * tam * 0.8, eje, tam * 1.6, 0.13, Color(color.lerp(Color.WHITE, 0.6), 0.95), 0.14)
	_aguja(escena, donde - eje.cross(Vector3.UP).normalized() * tam * 0.35, eje.cross(Vector3.UP).normalized() + Vector3.UP * 0.4, tam * 0.7, 0.08, Color(color, 0.8), 0.12)


## Dos láminas cruzadas y afiladas por los extremos: se ven igual desde cualquier lado.
static func _aguja(escena: Node, desde: Vector3, hacia: Vector3, largo: float, grueso: float, color: Color, dura: float) -> void:
	if escena == null or hacia.length() < 0.01:
		return
	var lamina := QuadMesh.new()
	lamina.size = Vector2(1.0, 1.0)
	lamina.center_offset = Vector3(0.5, 0.0, 0.0)
	var mat := ShaderMaterial.new()
	mat.shader = _shader()
	mat.set_shader_parameter("color", color)
	var raiz := Node3D.new()
	escena.add_child(raiz)
	var x := hacia.normalized()
	var z := x.cross(Vector3.UP)
	z = z.normalized() if z.length() > 0.05 else Vector3.RIGHT
	raiz.global_transform = Transform3D(Basis(x, z.cross(x), z), desde)
	for i in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = lamina
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.rotation.x = PI * 0.5 * i
		raiz.add_child(mi)
	raiz.scale = Vector3(largo * 0.35, grueso, grueso)
	var t := raiz.create_tween().set_parallel()
	t.tween_property(raiz, "scale", Vector3(largo, grueso * 0.25, grueso * 0.25), dura).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_method(func(v: float) -> void: mat.set_shader_parameter("vida", v), 1.0, 0.0, dura).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(raiz.queue_free)


static func _shader() -> Shader:
	if _sombreador == null:
		_sombreador = Shader.new()
		_sombreador.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color = vec4(1.0);
uniform float vida = 1.0;
void fragment() {
	float y = abs(UV.y - 0.5) * 2.0;
	float perfil = smoothstep(0.0, 0.35, UV.x) * pow(1.0 - UV.x, 0.6);
	float a = smoothstep(perfil, perfil * 0.25, y);
	ALBEDO = mix(color.rgb, vec3(1.0), smoothstep(0.6, 0.0, y)) * 1.7;
	ALPHA = clamp(a * vida * color.a, 0.0, 1.0);
}
"""
	return _sombreador
