class_name CapaDefensa
extends SkeletonModifier3D
## Capa de animación del tren superior (torso, brazos, manos y cabeza). Se mezcla ENCIMA de la
## animación que esté sonando (caminar, correr, idle...), así las piernas siguen a lo suyo.
##
## Tiene dos niveles:
##   Postura -> cómo se sujeta el arma equipada (bucle, siempre puesta si no atacas).
##   Acción  -> bloquear, parar, lanzar el arpón... Va por encima de la postura.
##
## Las animaciones vienen de animaciones_defensa.glb (bloqueo y parada originales) y del propio
## PersonajeT002. Solo se usan las pistas de rotación.

## Huesos que NO toca la capa: de cintura para abajo manda la animación de cuerpo completo.
const HUESOS_BAJOS: PackedStringArray = [
	"Cadera", "Hueso", "Hueso.001", "Hueso.004.L.001", "Hueso.004.R.001",
	"Hueso.006.L", "Hueso.006.R", "Hueso.007.L", "Hueso.007.R", "Pie.L", "Pie.R",
]
## Huesos de las animaciones originales de defensa (hechas para el esqueleto antiguo).
const HUESOS_ANTIGUOS: PackedStringArray = [
	"Hueso.002", "Hueso.003",
	"Hueso.004.R", "Hueso.005.R", "handR",
	"Hueso.004.L", "Hueso.005.L", "Hueso.005.L.001",
]
## Base de la capa y sus padres: se corrige para que el giro de la cadera no tuerza el arma.
const HUESO_BASE := "Hueso.002"
const PADRES_BASE: PackedStringArray = ["Cadera", "Hueso", "Hueso.001"]

## Qué tan rápido entra y sale cada nivel (peso por segundo).
@export var velocidad_mezcla: float = 10.0
@export var velocidad_postura: float = 12.0

var _animaciones: Dictionary[String, Animation] = {}
## nombre -> pares [índice de pista, índice de hueso]
var _pistas: Dictionary[String, Array] = {}
## nombre -> pistas de PADRES_BASE (vacío = animación antigua, se aplica tal cual)
var _pistas_base: Dictionary[String, Array] = {}
var _idx_base := -1
var _idx_cabeza := -1
var _idx_padres: Array[int] = []

var _actual := ""
var _tiempo := 0.0
var _bucle := false
var _volver_a := ""
var _peso := 0.0
var _peso_objetivo := 0.0

var _postura := ""
var _t_postura := 0.0
var _peso_postura := 0.0
var _postura_activa := false
## Cada postura puede tener su manera de andar: "Escudo_Reposo" -> "Escudo_Caminar", "Escudo_Trotar" y
## "Escudo_Correr". Así los brazos y el pecho van con los pasos en vez de quedarse tiesos.
const PASOS: PackedStringArray = ["Caminar", "Trotar", "Correr"]
const VEL_PASOS := 6.0
var _paso := ""
## Agachado: la postura del arma se echa hacia delante con el cuerpo.
var agachado := false
var _peso_agachado := 0.0
const ECHADO := 0.5
const HUESO_CABEZA := "Hueso.004"
var _fase := 0.0
var _pesos_paso: PackedFloat32Array = [0.0, 0.0, 0.0]
## Giro que CapaCuerpo le da al cuerpo entero (inclinarse, andar de lado).
var extra := Quaternion.IDENTITY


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
	agregar_de(reproductores[0] as AnimationPlayer)
	instancia.free()


## Añade todas las animaciones de un AnimationPlayer (por ejemplo, el del propio personaje).
func agregar_de(ap: AnimationPlayer) -> void:
	for nombre in ap.get_animation_list():
		_animaciones[String(nombre)] = ap.get_animation(nombre)
	_preparar_pistas()


func _ready() -> void:
	_preparar_pistas()


func _preparar_pistas() -> void:
	var skel := get_skeleton()
	if skel == null:
		return
	_idx_base = skel.find_bone(HUESO_BASE)
	_idx_cabeza = skel.find_bone(HUESO_CABEZA)
	_idx_padres.clear()
	for h in PADRES_BASE:
		_idx_padres.append(skel.find_bone(h))
	_pistas.clear()
	_pistas_base.clear()
	for nombre in _animaciones:
		var anim := _animaciones[nombre]
		var por_hueso: Dictionary[String, int] = {}
		for t in anim.get_track_count():
			if anim.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				por_hueso[String(anim.track_get_path(t).get_concatenated_subnames())] = t
		# Las nuevas traen también la cadera y las manos; las antiguas, solo los brazos.
		var nueva := por_hueso.has("Cadera") and por_hueso.has("Arma.R")
		var pares: Array = []
		for hueso in por_hueso:
			if HUESOS_BAJOS.has(hueso) or (not nueva and not HUESOS_ANTIGUOS.has(hueso)):
				continue
			var idx := skel.find_bone(hueso)
			if idx >= 0:
				pares.append([por_hueso[hueso], idx])
		_pistas[nombre] = pares
		var base: Array = []
		if nueva:
			for h in PADRES_BASE:
				if por_hueso.has(h):
					base.append(por_hueso[h])
		_pistas_base[nombre] = base if base.size() == PADRES_BASE.size() else []


func tiene(nombre: String) -> bool:
	return _animaciones.has(nombre)


## Postura del arma ("" = ninguna). `activa` la desvanece sin olvidarla (al atacar).
func poner_postura(nombre: String, activa: bool) -> void:
	_postura_activa = activa and _animaciones.has(nombre)
	if _postura_activa and nombre != _postura:
		_postura = nombre
		_t_postura = 0.0


## Qué pasos suenan ahora ("" = quieto) y por qué parte del ciclo van (0-1).
func marcar_paso(clip: String, fase: float) -> void:
	_paso = clip
	_fase = fase


## Reproduce una acción. Si no es en bucle, al terminar pasa a `volver_a`
## (o se desvanece si está vacío). `desde` = segundo en el que empieza.
func reproducir(nombre: String, bucle: bool, volver_a: String = "", desde: float = 0.0) -> void:
	if not _animaciones.has(nombre):
		return
	_actual = nombre
	_tiempo = desde
	_bucle = bucle
	_volver_a = volver_a
	_peso_objetivo = 1.0


## Desvanece la acción (vuelve la postura o la animación de cuerpo completo).
func detener() -> void:
	_peso_objetivo = 0.0
	_volver_a = ""


func _process_modification_with_delta(delta: float) -> void:

	_peso_agachado = move_toward(_peso_agachado, 1.0 if agachado else 0.0, 5.0 * delta)
	_peso_postura = move_toward(_peso_postura, 1.0 if _postura_activa else 0.0, velocidad_postura * delta)
	if _peso_postura > 0.0 and _postura != "":
		_t_postura = fmod(_t_postura + delta, maxf(_animaciones[_postura].length, 0.01))
		_aplicar_postura(delta)
		_levantar_cabeza()

	_peso = move_toward(_peso, _peso_objetivo, velocidad_mezcla * delta)
	if _peso <= 0.0 or _actual == "":
		return

	var largo := _animaciones[_actual].length
	_tiempo += delta
	if _tiempo >= largo:
		if _bucle:
			_tiempo = fmod(_tiempo, largo)
		elif _volver_a != "":
			reproducir(_volver_a, true)
		else:
			_tiempo = largo
			_peso_objetivo = 0.0
	_aplicar(_actual, _tiempo, _peso)


## Con el cuerpo echado hacia delante, la cara sigue mirando al frente.
func _levantar_cabeza() -> void:
	if _peso_agachado <= 0.0 or _idx_cabeza < 0:
		return
	var skel := get_skeleton()
	var giro := Quaternion(Vector3.RIGHT, -ECHADO * 0.85 * smoothstep(0.0, 1.0, _peso_agachado) * _peso_postura)
	var padre := skel.get_bone_global_pose(skel.get_bone_parent(_idx_cabeza)).basis.get_rotation_quaternion()
	skel.set_bone_pose_rotation(_idx_cabeza, (padre.inverse() * giro * padre * skel.get_bone_pose_rotation(_idx_cabeza)).normalized())


## La postura quieta mezclada con su versión de andar, trotar y correr.
func _aplicar_postura(delta: float) -> void:
	# Apuntando no se bracea: el arma tiene que seguir donde está.
	var prefijo := _postura.substr(0, _postura.rfind("_") + 1) if not _postura.ends_with("Apuntar") else "-"
	var suma := 0.0
	for i in PASOS.size():
		var quiero := 1.0 if PASOS[i] == _paso and _animaciones.has(prefijo + PASOS[i]) else 0.0
		_pesos_paso[i] = move_toward(_pesos_paso[i], quiero, VEL_PASOS * delta)
		suma += _pesos_paso[i]
	var queda := 1.0
	var pesos := PackedFloat32Array()
	for i in PASOS.size():
		var p := smoothstep(0.0, 1.0, _pesos_paso[i]) / maxf(suma, 1.0)
		if not _animaciones.has(prefijo + PASOS[i]):
			p = 0.0
		pesos.append(p)
		queda -= p
	# Se ponen una encima de otra: el peso de cada una cuenta lo que le van a tapar las siguientes.
	if queda > 0.001:
		_aplicar(_postura, _t_postura, queda * _peso_postura / maxf(1.0 - (1.0 - queda) * _peso_postura, 0.001))
	for i in PASOS.size():
		if pesos[i] <= 0.0:
			continue
		var encima := 0.0
		for j in range(i + 1, PASOS.size()):
			encima += pesos[j]
		var clip := prefijo + PASOS[i]
		_aplicar(clip, _fase * _animaciones[clip].length, pesos[i] * _peso_postura / maxf(1.0 - encima * _peso_postura, 0.001))


func _aplicar(nombre: String, tiempo: float, peso: float) -> void:

	var skel := get_skeleton()
	var anim := _animaciones[nombre]
	var base: Array = _pistas_base.get(nombre, [])

	for par in _pistas.get(nombre, []):
		var hueso: int = par[1]
		var q := anim.rotation_track_interpolate(par[0], tiempo)
		if hueso == _idx_base and not base.is_empty():
			# El torso apunta como en la animación aunque las piernas muevan la cadera.
			var quiero := extra * Quaternion(Vector3.RIGHT, ECHADO * smoothstep(0.0, 1.0, _peso_agachado) * (1.0 if nombre == _postura else 0.0))
			var tengo := Quaternion.IDENTITY
			for i in base.size():
				quiero *= anim.rotation_track_interpolate(base[i], tiempo)
				tengo *= skel.get_bone_pose_rotation(_idx_padres[i])
			q = (tengo.inverse() * quiero * q).normalized()
		if peso < 1.0:
			q = skel.get_bone_pose_rotation(hueso).slerp(q, peso)
		skel.set_bone_pose_rotation(hueso, q)
