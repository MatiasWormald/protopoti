class_name CapaDefensa
extends SkeletonModifier3D
## Capa de animación del tren superior (brazos y torso) para bloquear y hacer parada.
## Se mezcla ENCIMA de la animación que esté sonando (caminar, idle...), así las piernas
## siguen caminando mientras los brazos mantienen la guardia, como en Valheim.
##
## Las animaciones vienen de PersonajeT001_defensa.glb (hechas en Blender con el mismo esqueleto).
## Solo se aplican las pistas de rotación de los huesos de `huesos`; el resto se ignora.

## Huesos del tren superior que controla esta capa.
@export var huesos: PackedStringArray = [
	"Hueso.002", "Hueso.003",
	"Hueso.004.R", "Hueso.005.R", "handR",
	"Hueso.004.L", "Hueso.005.L", "Hueso.005.L.001",
]
## Qué tan rápido entra y sale la capa (peso por segundo).
@export var velocidad_mezcla: float = 10.0

var _animaciones: Dictionary[String, Animation] = {}
## nombre de animación -> pares [índice de pista, índice de hueso]
var _pistas: Dictionary[String, Array] = {}

var _actual := ""
var _tiempo := 0.0
var _bucle := false
var _volver_a := ""
var _peso := 0.0
var _peso_objetivo := 0.0


## Copia las animaciones de la escena dada (un .glb importado) para usarlas en esta capa.
func cargar(escena: PackedScene) -> void:
	if escena == null:
		push_warning("CapaDefensa: no hay escena de animaciones.")
		return
	var instancia := escena.instantiate()
	var reproductores := instancia.find_children("*", "AnimationPlayer", true, false)
	if reproductores.is_empty():
		push_warning("CapaDefensa: la escena no tiene AnimationPlayer.")
		instancia.free()
		return
	var ap := reproductores[0] as AnimationPlayer
	for nombre in ap.get_animation_list():
		_animaciones[String(nombre)] = ap.get_animation(nombre).duplicate()
	instancia.free()
	influence = 0.0
	_preparar_pistas()


func _ready() -> void:
	_preparar_pistas()


func _preparar_pistas() -> void:
	var skel := get_skeleton()
	if skel == null:
		return
	_pistas.clear()
	for nombre in _animaciones:
		var anim := _animaciones[nombre]
		var pares: Array = []
		for t in anim.get_track_count():
			if anim.track_get_type(t) != Animation.TYPE_ROTATION_3D:
				continue
			var hueso := String(anim.track_get_path(t).get_concatenated_subnames())
			if not huesos.has(hueso):
				continue
			var idx := skel.find_bone(hueso)
			if idx >= 0:
				pares.append([t, idx])
		_pistas[nombre] = pares


func tiene(nombre: String) -> bool:
	return _animaciones.has(nombre)


## Reproduce una animación de la capa. Si no es en bucle, al terminar pasa a `volver_a`
## (o se desvanece si está vacío).
func reproducir(nombre: String, bucle: bool, volver_a: String = "") -> void:
	if not _animaciones.has(nombre):
		return
	if _pistas.is_empty():
		_preparar_pistas()
	_actual = nombre
	_tiempo = 0.0
	_bucle = bucle
	_volver_a = volver_a
	_peso_objetivo = 1.0


## Desvanece la capa (vuelve a mandar la animación de cuerpo completo).
func detener() -> void:
	_peso_objetivo = 0.0
	_volver_a = ""


func _process_modification_with_delta(delta: float) -> void:

	_peso = move_toward(_peso, _peso_objetivo, velocidad_mezcla * delta)
	influence = _peso

	if _peso <= 0.0 or _actual == "":
		return

	var anim := _animaciones[_actual]
	_tiempo += delta

	if _tiempo >= anim.length:
		if _bucle:
			_tiempo = fmod(_tiempo, anim.length)
		elif _volver_a != "":
			reproducir(_volver_a, true)
			anim = _animaciones[_actual]
		else:
			_tiempo = anim.length
			_peso_objetivo = 0.0

	var skel := get_skeleton()
	for par in _pistas.get(_actual, []):
		var q := anim.rotation_track_interpolate(par[0], _tiempo)
		skel.set_bone_pose_rotation(par[1], q)
