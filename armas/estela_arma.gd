class_name EstelaArma
extends MeshInstance3D
## Rastro del filo al cortar. Aparece solo al golpear y cuando el arma va rápido, así que vale para cualquier
## golpe sin configurar nada. Se cuelga del modelo del arma (DatosArma.estela).

## Metros por segundo de la punta: por debajo no se ve, por encima se ve del todo.
const DESDE := 14.0
const HASTA := 27.0
## Segundos que tarda en borrarse.
const DURA := 0.13
## Trozos entre dos fotogramas: el arco sale redondo aunque el golpe sea rapidísimo.
const TROZOS := 4

var dentro := Vector3.ZERO
var fuera := Vector3.UP
var color := Color(0.92, 1.0, 0.9, 0.42)

var _malla := ImmediateMesh.new()
## [punto de dentro, punto de fuera, edad, fuerza]
var _puntos: Array[Array] = []
var _cuerpo_antes := Vector3.ZERO


static func crear(arma: DatosArma, modelo: Node3D, cuerpo: Node3D) -> EstelaArma:
	var e := EstelaArma.new()
	e.dentro = arma.estela_dentro
	e.fuera = arma.estela_fuera
	e.color = arma.estela_color
	e.set_meta("cuerpo", cuerpo)
	modelo.add_child(e)
	return e


func _ready() -> void:
	top_level = true
	mesh = _malla
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 4.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.disable_receive_shadows = true
	material_override = mat
	# Justo después de que el esqueleto haya movido la mano: si no, iría un fotograma por detrás del filo.
	var n: Node = get_parent()
	while n and not n is Skeleton3D:
		n = n.get_parent()
	if n:
		(n as Skeleton3D).skeleton_updated.connect(_seguir)


func _seguir() -> void:
	var delta := get_process_delta_time()
	global_transform = Transform3D.IDENTITY
	var arma := get_parent() as Node3D
	var cuerpo := get_meta("cuerpo") as Node3D
	if arma == null or not is_instance_valid(cuerpo) or delta <= 0.0:
		return
	var a := arma.global_transform * dentro
	var b := arma.global_transform * fuera
	var fuerza := 0.0
	if not _puntos.is_empty():
		# Lo que se mueve el arma respecto al cuerpo: correr no deja rastro.
		var v := ((b - (_puntos[0][1] as Vector3)) - (cuerpo.global_position - _cuerpo_antes)).length() / delta
		if cuerpo.get("atacando") and arma.is_visible_in_tree() and v < 90.0:
			fuerza = smoothstep(DESDE, HASTA, v)
	_cuerpo_antes = cuerpo.global_position
	for p in _puntos:
		p[2] += delta
	_puntos.push_front([a, b, 0.0, fuerza])
	while _puntos.size() > 2 and _puntos.back()[2] > DURA:
		_puntos.pop_back()
	_dibujar()


func _dibujar() -> void:
	_malla.clear_surfaces()
	var n := _puntos.size()
	var hay := false
	for p in _puntos:
		hay = hay or p[3] > 0.02
	if n < 3 or not hay:
		return
	_malla.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n - 1:
		var p0: Array = _puntos[maxi(i - 1, 0)]
		var p1: Array = _puntos[i]
		var p2: Array = _puntos[i + 1]
		var p3: Array = _puntos[mini(i + 2, n - 1)]
		for k in TROZOS + (1 if i == n - 2 else 0):
			var t := float(k) / TROZOS
			var dentro_ := (p1[0] as Vector3).cubic_interpolate(p2[0], p0[0], p3[0], t)
			var fuera_ := (p1[1] as Vector3).cubic_interpolate(p2[1], p0[1], p3[1], t)
			var vida := 1.0 - lerpf(p1[2], p2[2], t) / DURA
			var alfa := clampf(vida, 0.0, 1.0) * lerpf(p1[3], p2[3], t)
			_malla.surface_set_color(Color(color, color.a * alfa * alfa * 0.15))
			_malla.surface_add_vertex(dentro_)
			_malla.surface_set_color(Color(color, color.a * alfa))
			_malla.surface_add_vertex(fuera_)
	_malla.surface_end()
