class_name VistaAgua
extends CanvasLayer
## Lo que se ve con la cámara dentro del agua: tinte, ondulación, claridad de arriba y oscuridad cuando falta aire.

var _filtro: ColorRect
var _mat: ShaderMaterial
var _peso := 0.0


func _ready() -> void:
	layer = 0
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform sampler2D pantalla : hint_screen_texture, repeat_disable, filter_linear;
uniform float peso = 0.0;
uniform float hondo = 0.0;
uniform float aire = 1.0;
uniform vec3 claro : source_color = vec3(0.45, 0.78, 0.82);
uniform vec3 oscuro : source_color = vec3(0.12, 0.36, 0.5);
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 onda = vec2(sin(uv.y * 22.0 + TIME * 1.6), cos(uv.x * 18.0 + TIME * 1.3)) * 0.0032 * peso;
	vec3 c = texture(pantalla, uv + onda).rgb;
	vec3 tinte = mix(claro, oscuro, hondo);
	float gris = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, mix(vec3(gris), c, 0.55) * tinte * 1.9, peso * 0.65);
	// Franjas de luz que bajan de la superficie.
	float rayos = pow(max(sin(uv.x * 14.0 + uv.y * 4.0 + TIME * 0.5) * sin(uv.x * 7.3 - uv.y * 2.0 - TIME * 0.37), 0.0), 3.0);
	c += claro * rayos * 0.16 * (1.0 - uv.y) * (1.0 - hondo) * peso;
	// Sin aire se cierra la vista por los bordes, al ritmo del corazón.
	float falta = smoothstep(0.35, 0.0, aire);
	float borde = smoothstep(0.85 - falta * 0.45, 0.25, 1.0 - distance(uv, vec2(0.5)) * 1.15);
	c *= 1.0 - borde * (0.35 + falta * (0.55 + 0.15 * sin(TIME * 7.0))) * peso;
	COLOR = vec4(c, 1.0);
}
"""
	_mat.shader = sh
	_filtro = ColorRect.new()
	_filtro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_filtro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_filtro.material = _mat
	add_child(_filtro)
	visible = false


## `hondo` 0-1 = cuánta agua tienes encima · `aire` 0-1 = el que te queda.
func poner(dentro: bool, hondo: float, aire: float) -> void:
	_peso = move_toward(_peso, 1.0 if dentro else 0.0, get_physics_process_delta_time() * 7.0)
	visible = _peso > 0.0
	if visible:
		_mat.set_shader_parameter("peso", _peso)
		_mat.set_shader_parameter("hondo", hondo)
		_mat.set_shader_parameter("aire", aire)
