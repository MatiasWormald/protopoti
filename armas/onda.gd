class_name OndaExpansiva
extends MeshInstance3D
## Anillo que se abre y se desvanece. Es solo visual: el daño lo hace el DatosAtaque.

const DURACION := 0.4


## `eje` = hacia dónde mira el anillo (UP = onda por el suelo). `avance` = metros que se desplaza.
static func crear(escena: Node, donde: Vector3, eje: Vector3, radio: float, color: Color, avance: float = 0.0) -> void:

	var anillo := TorusMesh.new()
	anillo.inner_radius = 0.86
	anillo.outer_radius = 1.0
	anillo.rings = 32
	anillo.ring_segments = 6

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	anillo.material = mat

	var onda := OndaExpansiva.new()
	onda.mesh = anillo
	onda.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	escena.add_child(onda)

	var y := eje.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.y) > 0.9 else Vector3.UP).normalized()
	var base := Basis(x, y, x.cross(y))
	var abrir := func(t: float) -> void:
		var r := maxf(radio * t, 0.05)
		onda.global_transform = Transform3D(
			base * Basis.from_scale(Vector3(r, maxf(radio * 0.5 * (1.0 - t), 0.02), r)),
			donde + y * avance * t)

	abrir.call(0.1)
	var tween := onda.create_tween().set_parallel()
	tween.tween_method(abrir, 0.1, 1.0, DURACION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, DURACION).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(onda.queue_free)
