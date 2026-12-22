shader_type spatial;
// Suelo con biomas mezclados. El color y el tipo de superficie llegan por vértice (ya
// repartidos según los pesos de cada bioma) y la GPU los funde entre vértices.
//   COLOR    color del suelo (sRGB)
//   CUSTOM0  color de la roca (sRGB)
//   CUSTOM1  peso de cada superficie: tierra, arena, nieve, agrietado
// El suelo se proyecta desde arriba (una lectura) y la roca en triplanar (tres), para que las
// paredes de los cañones y los Andes no se estiren.

uniform sampler2D detail_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
// R = claros y oscuros, GB = normal.
uniform sampler2D rock_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

group_uniforms ground;
uniform float ground_scale : hint_range(1.0, 32.0) = 7.0;
uniform float ground_contrast : hint_range(0.0, 2.0) = 0.4;
uniform vec4 ground_roughness = vec4(0.97, 0.95, 0.7, 0.88);

group_uniforms rock;
uniform float rock_scale : hint_range(1.0, 32.0) = 9.0;
uniform float rock_contrast : hint_range(0.0, 2.0) = 0.6;
// 0 = sin relieve (calidad Baja).
uniform float rock_normal_strength : hint_range(0.0, 2.0) = 0.5;
uniform float rock_roughness : hint_range(0.0, 1.0) = 0.85;
// Inclinación a la que empieza a verse roca (x) y a la que lo cubre todo (y); 1 = llano.
uniform vec2 rock_slope = vec2(0.86, 0.66);
// Más alto = cambio más seco entre las tres proyecciones.
uniform float triplanar_sharpness : hint_range(1.0, 16.0) = 5.0;

varying vec3 world_position;
varying vec3 world_normal;
varying vec3 rock_color;
varying vec4 surface_weights;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL;
	rock_color = CUSTOM0.rgb;
	surface_weights = CUSTOM1;
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec4 w = surface_weights / max(dot(surface_weights, vec4(1.0)), 0.001);

	// Dos tamaños a la vez: a lo lejos no se nota que la textura se repite.
	vec4 near_detail = texture(detail_map, world_position.xz / ground_scale);
	vec4 far_detail = texture(detail_map, world_position.zx / (ground_scale * 5.3));
	float ground_detail = dot(near_detail * 0.6 + far_detail * 0.4, w) * 2.0 - 1.0;
	vec3 ground = to_linear(COLOR.rgb) * (1.0 + ground_detail * ground_contrast);

	float exposed = smoothstep(rock_slope.x, rock_slope.y, n.y + ground_detail * 0.07);
	vec3 albedo = ground;
	float rough = dot(ground_roughness, w);
	if (exposed > 0.001) {
		vec3 blend = pow(abs(n), vec3(triplanar_sharpness));
		blend /= blend.x + blend.y + blend.z;
		vec3 p = world_position / rock_scale;
		vec3 tx = texture(rock_map, p.zy).rgb;
		vec3 ty = texture(rock_map, p.xz).rgb;
		vec3 tz = texture(rock_map, p.xy).rgb;
		float rock_detail = (tx.r * blend.x + ty.r * blend.y + tz.r * blend.z) * 2.0 - 1.0;
		albedo = mix(ground, to_linear(rock_color) * (1.0 + rock_detail * rock_contrast), exposed);
		rough = mix(rough, rock_roughness, exposed);
		// Cada proyección aporta su relieve en los dos ejes que cubre.
		vec3 bump = vec3(0.0, tx.b - 0.5, tx.g - 0.5) * blend.x
			+ vec3(ty.g - 0.5, 0.0, ty.b - 0.5) * blend.y
			+ vec3(tz.g - 0.5, tz.b - 0.5, 0.0) * blend.z;
		n = normalize(n + bump * 2.0 * rock_normal_strength * exposed);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = max(albedo, vec3(0.0));
	ROUGHNESS = rough;
	SPECULAR = 0.25;
}
