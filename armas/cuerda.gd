class_name CuerdaDibujada
extends MeshInstance3D
## Cuerda dibujada por código entre dos puntos. No usa físicas ni huesos: en cada fotograma
## se recalcula un tubo fino, y su forma cuenta lo que pasa (floja, ondeando o tensa).

const TRAMOS := 18
const LADOS := 5

@export var radio: float = 0.02
@export var color: Color = Color(0.42, 0.29, 0.17)

var _malla := ImmediateMesh.new()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _malla
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	material_override = mat


func ocultar() -> void:
	visible = false
	_malla.clear_surfaces()


## comba: cuánto cuelga en el centro (metros). onda: ondulación del lanzamiento.
## vibracion: temblor de cuerda tensa. tiempo: hace avanzar la onda y el temblor.
func dibujar(a: Vector3, b: Vector3, comba: float, onda: float, vibracion: float, tiempo: float) -> void:

	var eje := b - a
	_malla.clear_surfaces()
	if eje.length() < 0.05:
		visible = false
		return
	visible = true

	var dir := eje.normalized()
	var lado := dir.cross(Vector3.UP)
	lado = lado.normalized() if lado.length() > 0.01 else Vector3.RIGHT
	var arriba := lado.cross(dir)

	var puntos := PackedVector3Array()
	for i in TRAMOS + 1:
		var t := float(i) / TRAMOS
		var panza := 4.0 * t * (1.0 - t)
		var p := a + eje * t + Vector3.DOWN * comba * panza
		var fase := t * 14.0 - tiempo * 22.0
		p += (lado * sin(fase) + arriba * cos(fase)) * onda * panza
		p += arriba * sin(tiempo * 95.0) * sin(t * PI * 3.0) * vibracion
		puntos.append(p)

	var radiales := PackedVector3Array()
	for k in LADOS + 1:
		var ang := TAU * k / LADOS
		radiales.append(lado * cos(ang) + arriba * sin(ang))

	_malla.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in TRAMOS:
		for k in LADOS:
			_vertice(puntos[i], radiales[k])
			_vertice(puntos[i + 1], radiales[k + 1])
			_vertice(puntos[i + 1], radiales[k])
			_vertice(puntos[i], radiales[k])
			_vertice(puntos[i], radiales[k + 1])
			_vertice(puntos[i + 1], radiales[k + 1])
	_malla.surface_end()


func _vertice(centro: Vector3, radial: Vector3) -> void:
	_malla.surface_set_normal(radial)
	_malla.surface_add_vertex(centro + radial * radio)
