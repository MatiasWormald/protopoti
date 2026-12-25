class_name CapaCuerpo
extends SkeletonModifier3D
## Lo que hace que el cuerpo acompañe a cómo te mueves de verdad. Va encima de la animación que suene:
##
##   - Las piernas apuntan hacia donde vas aunque mires a otro lado (bloqueando, fijando, retrocediendo).
##   - Al moverte mientras golpeas, las piernas andan y el golpe sigue de cintura para arriba.
##   - El cuerpo se inclina un poco al arrancar, frenar y girar.
##
## La usan el jugador y los demás jugadores (JugadorRemoto). Va antes que CapaDefensa.

## Metros que avanza cada ciclo de pasos (24 fotogramas). Son los de animar_personaje.py: si no
## coinciden, los pies patinan.
const PASOS: Dictionary[String, float] = {"Caminar": 1.95, "Trotar": 3.6, "Correr": 5.0, "Agachado_Andar": 1.9}
## Hasta esta velocidad se camina; por encima se trota.
const ANDANDO := 2.7
const RAIZ := "Cadera"
const PELVIS := "Hueso"
const TRONCO := "Hueso.001"
const PECHO := "Hueso.002"
const PIERNAS: PackedStringArray = ["Cadera", "Hueso", "Hueso.004.L.001", "Hueso.004.R.001",
	"Hueso.006.L", "Hueso.006.R", "Hueso.007.L", "Hueso.007.R", "Pie.L", "Pie.R"]
## Altura del suelo en las unidades del esqueleto: el cuerpo se inclina desde los pies.
const SUELO := Vector3(0.0, -0.9645, 0.0)
## Inclinación por cada m/s² y tope, en radianes.
const INCLINA := 0.0065
const INCLINA_MAX := 0.13

## La otra capa: mantiene los brazos en su sitio aunque aquí se gire la cadera.
var defensa: CapaDefensa
## Vas de espaldas a donde miras: los pasos tienen que sonar al revés.
var atras := false
## Parte del ciclo de pasos (0-1), para empalmar sin cruzar los pies.
var fase := 0.0
## Radianes que se levanta el pecho para apuntar (arco). Positivo = hacia arriba.
var apunta := 0.0
var _apunta := 0.0
var _i_pecho := -1

var _anims: Dictionary[String, Animation] = {}
var _pistas: Dictionary[String, Array] = {}
var _pista_pos: Dictionary[String, int] = {}
var _i_raiz := -1
var _i_pelvis := -1
var _i_tronco := -1

var _vel := Vector3.ZERO
var _vel_antes := Vector3.ZERO
var _frente := 0.0
var _marcha := false
var _piernas := false
var _activa := true
var _peso := 0.0
var _giro := 0.0
var _inclina := Vector2.ZERO
var _empuje := Vector2.ZERO


func preparar(ap: AnimationPlayer) -> void:
	var sk := get_skeleton()
	_i_raiz = sk.find_bone(RAIZ)
	_i_pelvis = sk.find_bone(PELVIS)
	_i_tronco = sk.find_bone(TRONCO)
	_i_pecho = sk.find_bone(PECHO)
	for nombre in PASOS:
		if not ap.has_animation(nombre):
			continue
		var a := ap.get_animation(nombre)
		_anims[nombre] = a
		var pares := []
		for t in a.get_track_count():
			var hueso := String(a.track_get_path(t).get_concatenated_subnames())
			if not PIERNAS.has(hueso):
				continue
			if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				pares.append([t, sk.find_bone(hueso)])
			elif a.track_get_type(t) == Animation.TYPE_POSITION_3D and hueso == RAIZ:
				_pista_pos[nombre] = t
		_pistas[nombre] = pares


## Clip de pasos que toca a esta velocidad.
static func clip_para(rapidez: float, corriendo := false, agachado := false) -> String:
	if agachado:
		return "Agachado_Andar"
	return "Correr" if corriendo else ("Trotar" if rapidez > ANDANDO else "Caminar")


## Una vez por fotograma de física. `vel` = a qué velocidad vas (m/s, en el mundo), `frente` = giro
## del modelo, `marcha` = la animación que suena es de pasos, `piernas` = estás golpeando y puedes andar.
func actualizar(vel: Vector3, frente: float, marcha: bool, piernas: bool, activa := true) -> void:
	_vel = Vector3(vel.x, 0.0, vel.z)
	_frente = frente
	_marcha = marcha
	_piernas = piernas and _vel.length() > 0.4
	_activa = activa
	if _vel.length() > 0.4:
		var a := absf(angle_difference(frente, atan2(_vel.x, _vel.z)))
		# Con margen: si no, andando justo de lado cambiaría de sentido a cada momento.
		atras = a > (1.45 if atras else 1.85)


## Tirón seco del cuerpo (al caer al suelo, por ejemplo). x = hacia delante, y = hacia la derecha.
func sacudir(cuanto: Vector2) -> void:
	_empuje += cuanto


func _process_modification_with_delta(delta: float) -> void:
	if _i_raiz < 0 or delta <= 0.0:
		return
	var sk := get_skeleton()
	var rapidez := _vel.length()
	_apunta = lerpf(_apunta, apunta, 1.0 - exp(-12.0 * delta))

	# Inclinarse hacia donde aceleras, visto desde el personaje.
	_vel_antes = _vel_antes.lerp(_vel, 1.0 - exp(-9.0 * delta))
	var quiero := Vector2.ZERO
	if _activa:
		var local := (_vel - _vel_antes).rotated(Vector3.UP, -_frente) * 9.0
		quiero = (Vector2(local.z, -local.x) * INCLINA).limit_length(INCLINA_MAX)
	_empuje = _empuje.lerp(Vector2.ZERO, 1.0 - exp(-7.0 * delta))
	_inclina = _inclina.lerp(quiero, 1.0 - exp(-10.0 * delta))

	# Piernas andando por debajo de un golpe.
	_peso = move_toward(_peso, 1.0 if _piernas and _activa else 0.0, 7.0 * delta)
	var clip := clip_para(rapidez)
	if _piernas:
		fase = fposmod(fase + rapidez / PASOS[clip] * delta * (-1.0 if atras else 1.0), 1.0)

	# La cadera apunta hacia donde vas (o al revés, si vas de espaldas).
	var hacia := 0.0
	if _activa and rapidez > 0.4 and (_marcha or _piernas):
		hacia = angle_difference(_frente, atan2(_vel.x, _vel.z))
		if atras:
			hacia = wrapf(hacia + PI, -PI, PI)
	_giro = lerp_angle(_giro, hacia, 1.0 - exp(-11.0 * delta))
	var giro := _giro * (1.0 if _marcha else smoothstep(0.0, 1.0, _peso))

	var lado := _inclina + _empuje
	if _peso <= 0.0 and absf(giro) < 0.002 and lado.length() < 0.002:
		if defensa:
			defensa.extra = Quaternion.IDENTITY
		_apuntar(sk)
		return

	var raiz := sk.get_bone_pose(_i_raiz)
	var pelvis := sk.get_bone_pose(_i_pelvis)
	var tronco := (raiz * pelvis * sk.get_bone_pose(_i_tronco)).basis.orthonormalized()

	if _peso > 0.0 and _anims.has(clip):
		var k := smoothstep(0.0, 1.0, _peso)
		var a := _anims[clip]
		var t := fase * a.length
		for par: Array in _pistas[clip]:
			var q := a.rotation_track_interpolate(par[0], t)
			sk.set_bone_pose_rotation(par[1], sk.get_bone_pose_rotation(par[1]).slerp(q, k))
		if _pista_pos.has(clip):
			var p := a.position_track_interpolate(_pista_pos[clip], t)
			sk.set_bone_pose_position(_i_raiz, sk.get_bone_pose_position(_i_raiz).lerp(p, k))
		raiz = sk.get_bone_pose(_i_raiz)
		pelvis = sk.get_bone_pose(_i_pelvis)

	# Girar e inclinar todo el cuerpo desde los pies, y devolver el tronco a su sitio.
	var eje := Vector3(lado.x, 0.0, lado.y)
	var inclinar := Basis(eje.normalized(), eje.length()) if eje.length() > 0.0005 else Basis.IDENTITY
	var girar := Basis(Vector3.UP, giro)
	raiz.origin = SUELO + inclinar * (girar * (raiz.origin - SUELO))
	raiz.basis = inclinar * girar * raiz.basis
	sk.set_bone_pose_position(_i_raiz, raiz.origin)
	sk.set_bone_pose_rotation(_i_raiz, raiz.basis.get_rotation_quaternion())
	var arriba := inclinar * Basis(Vector3.UP, giro * 0.25)
	sk.set_bone_pose_rotation(_i_tronco, ((raiz * pelvis).basis.orthonormalized().inverse() * (arriba * tronco)).get_rotation_quaternion())
	if defensa:
		defensa.extra = arriba.get_rotation_quaternion()
	_apuntar(sk)


## Echa el pecho atrás o adelante desde la cintura para que el arma siga a la mira.
func _apuntar(sk: Skeleton3D) -> void:
	if absf(_apunta) < 0.004 or _i_pecho < 0:
		return
	var padre := sk.get_bone_global_pose(sk.get_bone_parent(_i_pecho)).basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(_i_pecho, (padre.inverse() * Quaternion(Vector3.RIGHT, -_apunta) * padre * sk.get_bone_pose_rotation(_i_pecho)).normalized())
