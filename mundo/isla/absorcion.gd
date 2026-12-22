class_name Absorcion
extends Node3D
## La esencia de un jefe derrotado sale de su cuerpo y entra en el jugador, allí donde esté.
## Historia: siente una conexión con ellos que no entiende. Las frases insinúan, no explican.

signal terminada

const CUANTAS := 34
const SALEN := 1.9
const VUELAN := 1.3
const CLARO := Color(1.0, 0.72, 0.28)
const OSCURO := Color(0.55, 0.2, 0.75)

## Jefes absorbidos -> lo que piensa el personaje.
const FRASES := {
	1: "Eso... ha entrado en mí. ¿Por qué no me da miedo?",
	2: "Otra vez ese calor. Como si ya lo conociera.",
	4: "Cada uno deja algo. Y algo en mí lo reconoce.",
	8: "Por un instante he visto otro cielo...",
	16: "No era fuerza lo que me daban. Era memoria.",
}

var jugador: Node3D
var _cuerpo: Node3D
var _desde := Vector3.ZERO
var _alto := 2.0
var _t := 0.0
var _gotas: Array[MeshInstance3D] = []
var _salida: Array[Vector3] = []
var _luz: OmniLight3D


static func crear(padre: Node, jefe: Enemigo, quien: Node3D) -> Absorcion:
	var a := Absorcion.new()
	a.jugador = quien
	a._cuerpo = jefe.raiz_visual
	a._desde = jefe.global_position
	a._alto = 1.6 * jefe.escala
	padre.add_child(a)
	return a


func _ready() -> void:
	var malla := SphereMesh.new()
	malla.radius = 0.5
	malla.height = 1.0
	malla.radial_segments = 8
	malla.rings = 4
	var materiales: Array[StandardMaterial3D] = []
	for c: Color in [CLARO, OSCURO]:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c * 1.8
		materiales.append(m)
	for i in CUANTAS:
		var g := MeshInstance3D.new()
		g.mesh = malla
		g.material_override = materiales[0 if i % 3 else 1]
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visible = false
		add_child(g)
		_gotas.append(g)
		_salida.append(_desde + Vector3(randf_range(-0.8, 0.8), randf_range(0.2, _alto), randf_range(-0.8, 0.8)))
	_luz = OmniLight3D.new()
	_luz.light_color = CLARO
	_luz.light_energy = 0.0
	_luz.omni_range = 7.0
	add_child(_luz)
	# El cuerpo se consume mientras tanto.
	if is_instance_valid(_cuerpo):
		var t := _cuerpo.create_tween()
		t.tween_interval(0.8)
		t.tween_property(_cuerpo, "scale", Vector3.ONE * 0.02, SALEN + VUELAN - 0.8).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func _process(delta: float) -> void:
	_t += delta
	var pecho := jugador.global_position + Vector3.UP * 0.35
	for i in CUANTAS:
		var u := (_t - 0.6 - SALEN * i / CUANTAS) / VUELAN
		var g := _gotas[i]
		g.visible = u > 0.0 and u < 1.0
		if not g.visible:
			continue
		# Sube en espiral y luego cae hacia el pecho del jugador.
		var arriba := _salida[i] + Vector3.UP * 2.6 * sin(minf(u * 1.6, 1.0) * PI * 0.5)
		var giro := Vector3(cos(u * 9.0 + i), 0.0, sin(u * 9.0 + i)) * 0.9 * (1.0 - u)
		g.global_position = arriba.lerp(pecho, u * u * u) + giro
		g.scale = Vector3.ONE * lerpf(0.34, 0.1, u)
	_luz.global_position = pecho
	_luz.light_energy = 3.0 * clampf((_t - 1.6) / 1.6, 0.0, 1.0)
	if _t > 0.6 + SALEN + VUELAN:
		set_process(false)
		terminada.emit()
		var t := create_tween()
		t.tween_property(_luz, "light_energy", 7.0, 0.12)
		t.tween_property(_luz, "light_energy", 0.0, 1.6)
		t.tween_callback(queue_free)
