extends Node3D
## Arco: dibuja la cuerda (dos tramos que siguen a la mano al tensar) y la flecha encajada.
## El modelo mira hacia -X (la flecha sale por ahí) y la cuerda queda en +X.

const PUNTA_ALTA := Vector3(0.268, 1.101, 0.0)
const PUNTA_BAJA := Vector3(0.268, -1.086, 0.0)
const REPOSO := Vector3(0.279, 0.0, 0.0)
## Distancia del origen de la flecha a su culatín (el extremo que toca la cuerda).
const CULATIN := 0.56
## A esta distancia de la cuerda en reposo la mano la engancha.
const ENGANCHE := 0.55

@export var grosor: float = 0.009
@export var color: Color = Color(0.42, 0.29, 0.17)

@onready var flecha: Node3D = $Flecha

var _jugador
var _tramos: Array[MeshInstance3D] = []
var _nudo := REPOSO
var _enganchada := false
var _soltada := false
var _t := 10.0


func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	for i in 2:
		var cil := CylinderMesh.new()
		cil.top_radius = grosor
		cil.bottom_radius = grosor
		cil.height = 1.0
		cil.radial_segments = 5
		cil.rings = 0
		cil.material = mat
		var mi := MeshInstance3D.new()
		mi.mesh = cil
		add_child(mi)
		_tramos.append(mi)
	_dibujar()


## Lo llama jugador.gd al equiparlo. Sin jugador (iconos del inventario) queda en reposo.
func preparar(jugador) -> void:
	_jugador = jugador


func _process(delta: float) -> void:

	if _jugador == null:
		return

	_t += delta
	var mano: Vector3 = to_local(_jugador.puno_derecho.global_position)
	var cerca := mano.distance_to(REPOSO) < ENGANCHE

	# Solo sigue a la mano mientras tensas un disparo.
	var tensando: bool = _jugador.atacando and _jugador.ataque_actual.proyectil != null and not _jugador.disparado
	if tensando:
		_soltada = false
		if cerca:
			_enganchada = true
	elif _enganchada:
		_enganchada = false
		_soltada = _jugador.disparado
		_t = 0.0

	if _enganchada:
		_nudo = mano if mano.x > REPOSO.x else REPOSO
	else:
		# Latigazo de la cuerda al soltar.
		_nudo = REPOSO + Vector3(cos(_t * 110.0) * 0.07 * exp(-_t * 14.0), 0.0, 0.0)

	# La flecha vuelve a verse cuando la mano regresa del carcaj.
	if _soltada and _t > 0.15 and cerca:
		_soltada = false
	flecha.visible = not _soltada
	_dibujar()


func _dibujar() -> void:
	_poner(_tramos[0], PUNTA_ALTA, _nudo)
	_poner(_tramos[1], _nudo, PUNTA_BAJA)
	# Apoyada en la empuñadura, justo encima de la mano.
	var y := (Vector3(0.0, 0.10, 0.0) - _nudo).normalized()
	var z := Vector3.BACK
	var x := y.cross(z).normalized()
	flecha.transform = Transform3D(Basis(x, y, x.cross(y)), _nudo + y * CULATIN)


func _poner(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var eje := b - a
	var y := eje.normalized()
	var x := y.cross(Vector3.BACK).normalized()
	mi.transform = Transform3D(Basis(x, eje, x.cross(y)), (a + b) * 0.5)
