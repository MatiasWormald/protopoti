class_name Natacion
extends Node
## Nadar y bucear. Lo crea el jugador; mientras estás en el agua manda este nodo y no jugador.gd.
##
##   Arriba:  te mueves como andando. C = sumergirte · espacio = saltar fuera (a un muelle, a una roca).
##   Debajo:  vas hacia donde miras. C = bajar · espacio = subir. Se gasta el aire.
##   Correr = nadar deprisa. Es lo único que cansa: nadando normal la energía se recupera. Si la agotas
##   no te hundes, solo vas más despacio hasta recuperar un poco.
##
## El agua la dice el mundo con `nivel_agua_en(x, z)`: la altura de la superficie, o -INF si no hay.

const CLIPS := ["Nadar", "Nadar_Quieto", "Bucear", "Bucear_Quieto"]
## Metros por segundo.
const VEL_NADAR := 3.6
const VEL_DEPRISA := 5.8
const VEL_BUCEAR := 3.6
const VEL_BUCEAR_DEPRISA := 5.4
const VEL_AGOTADO := 1.8
const GASTO_DEPRISA := 9.0
## Agotado hasta recuperar esta parte de la energía.
const RECUPERADO := 0.3
## Segundos de aire, los que se recuperan por segundo al respirar y cuándo avisa.
const AIRE_MAX := 30.0
const AIRE_RECUPERA := 14.0
const AIRE_AVISO := 10.0
## Parte de la vida que se pierde por segundo sin aire.
const AHOGO := 0.09
## Profundidad (desde los pies) a la que ya no haces pie, y a la que lo vuelves a hacer.
const ENTRA := 1.7
const SALE := 1.6
## Lo que queda el centro del cuerpo por debajo de la superficie: de pie en el agua, y nadando tumbado.
const HUNDIDO_QUIETO := 0.5
const HUNDIDO_NADANDO := 0.16
const BAJA_CAMARA := 0.35

var jugador
var nadando := false
var sumergido := false
var agotado := false
var aire := AIRE_MAX
## Altura de la superficie donde estás (-INF = sin agua).
var nivel := -INF
## Empujón del mar cuando te alejas demasiado de la isla (lo pone la isla).
var corriente := Vector3.ZERO

var _mundo: Node
var _t_salto := 0.0
var _t_onda := 0.0
var _t_ahogo := 0.0
var _t_aviso := 0.0
var _avisado := 0
var _t := 0.0
var _agacharse_antes := true
## Te has zambullido de golpe: subes solo hasta la superficie.
var _a_flote := false
var _burbujas: CPUParticles3D
var _vista: VistaAgua


func _ready() -> void:
	_vista = VistaAgua.new()
	add_child(_vista)
	_burbujas = _crear_burbujas()


func _nivel_en(p: Vector3) -> float:
	if _mundo == null or not is_instance_valid(_mundo):
		_mundo = jugador.get_tree().get_first_node_in_group("generador_mundo")
	return float(_mundo.call("nivel_agua_en", p.x, p.z)) if _mundo and _mundo.has_method("nivel_agua_en") else -INF


## Se llama siempre: decide si estás nadando y lleva la cuenta del aire.
func mirar(delta: float) -> void:
	_t_salto = maxf(_t_salto - delta, 0.0)
	var p: Vector3 = jugador.global_position
	nivel = _nivel_en(p)
	var hondura := nivel - (p.y - 1.5)
	if not nadando:
		if hondura > ENTRA and _t_salto <= 0.0 and not jugador.muerto:
			_entrar()
	elif hondura < 0.7 or jugador.muerto or (jugador.is_on_floor() and hondura < SALE):
		_salir()

	var bajo_agua := sumergido and nadando and hondura > 1.85
	if bajo_agua:
		aire = maxf(aire - delta * (1.5 if jugador.corriendo_ahora else 1.0), 0.0)
		_avisar_aire()
	else:
		aire = minf(aire + AIRE_RECUPERA * delta, AIRE_MAX)
		_avisado = 0
	if aire <= 0.0 and bajo_agua:
		_t_ahogo -= delta
		if _t_ahogo <= 0.0:
			_t_ahogo = 0.5
			jugador._aplicar_dano(jugador.vida_max * AHOGO * 0.5)
			jugador.agregar_trauma(0.3)
			if jugador.hud:
				jugador.hud.mostrar_dano()
	_burbujas.emitting = bajo_agua
	_burbujas.global_position = p + Vector3.UP * 0.5 + jugador._adelante_modelo() * 0.7

	var camara: Camera3D = jugador.camara
	var ojo := camara.global_position
	var nivel_ojo := nivel if nadando else _nivel_en(ojo)
	var dentro := nivel_ojo > ojo.y + 0.02
	_vista.poner(dentro, clampf((nivel_ojo - ojo.y) / 14.0, 0.0, 1.0) if dentro else 0.0, aire / AIRE_MAX if bajo_agua else 1.0)
	if jugador._ciclo:
		jugador._ciclo.set("bajo_agua", 1.0 if dentro else 0.0)


func _avisar_aire() -> void:
	var paso := 0
	if aire <= 0.0:
		paso = 2
	elif aire <= AIRE_AVISO:
		paso = 1
	if paso > _avisado and jugador.hud:
		jugador.hud.mostrar_golpe("Te queda poco aire" if paso == 1 else "¡Te ahogas! Sube a respirar")
	_avisado = paso


# =========================================================
# ENTRAR Y SALIR
# =========================================================

func _entrar() -> void:
	nadando = true
	_agacharse_antes = true
	if jugador.esquivando:
		jugador._clic_esquiva = ""
		jugador._terminar_esquiva()
	if jugador.atacando:
		jugador._terminar_ataque()
	jugador.bloqueando = false
	jugador.sigilo.levantarse(true)
	jugador.lanzador.recuperar_ya()
	jugador.lanza_escudo.guardar()
	if jugador.capa_defensa:
		jugador.capa_defensa.detener()
	_ver_armas(false)
	# De una caída alta se entra hasta el fondo; desde la orilla, solo se moja.
	var golpe := -float(jugador.velocity.y)
	_salpicar(clampf(golpe / 6.0, 0.35, 1.6))
	sumergido = golpe > 6.0
	_a_flote = sumergido
	jugador.velocity.y *= 0.45
	jugador.animacion_actual = ""
	jugador._mezcla_normal = 0.25


func _salir() -> void:
	nadando = false
	sumergido = false
	agotado = false
	_ver_armas(true)
	jugador.modelo.rotation.x = 0.0
	jugador.modelo.position.y = -0.0075
	jugador.animacion_actual = ""
	jugador._mezcla_normal = 0.3
	jugador.en_aire = false


## Nadando se llevan las armas guardadas.
func _ver_armas(si: bool) -> void:
	for sitio: Node3D in [jugador.mano, jugador.puno_derecho, jugador.puno_izquierdo, jugador.cintura]:
		if sitio:
			sitio.visible = si


# =========================================================
# MOVERSE
# =========================================================

func nadar(delta: float) -> void:
	_t += delta
	var entrada := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var libre: bool = jugador.aturdido <= 0.0 and not jugador.muerto and not jugador.menu.visible
	if not libre:
		entrada = Vector2.ZERO
	var camara: Node3D = jugador.pivote_camara
	var yaw := Basis(Vector3.UP, camara.global_rotation.y)
	jugador.direccion_input = (yaw * Vector3(entrada.x, 0.0, entrada.y)).normalized()

	var bajar := libre and Input.is_action_pressed("crouch")
	var subir := libre and Input.is_action_pressed("jump")
	# Si entraste al agua agachado, hay que soltar la tecla antes de que cuente.
	if _agacharse_antes and bajar:
		bajar = false
	elif _agacharse_antes:
		_agacharse_antes = false

	# Lo único que cansa es ir deprisa.
	if jugador.estamina <= 0.0:
		agotado = true
	elif jugador.estamina >= jugador.estamina_max * RECUPERADO:
		agotado = false
	var mueve := entrada != Vector2.ZERO or (sumergido and (bajar or subir))
	jugador.corriendo_ahora = mueve and Input.is_action_pressed("run") and not agotado and jugador.estamina > 0.0
	if jugador.corriendo_ahora:
		jugador._gastar_estamina(GASTO_DEPRISA * delta)
	var rapidez := (VEL_BUCEAR_DEPRISA if sumergido else VEL_DEPRISA) if jugador.corriendo_ahora else (VEL_BUCEAR if sumergido else VEL_NADAR)
	if agotado:
		rapidez = VEL_AGOTADO

	if sumergido:
		_bucear(delta, entrada, bajar, subir, rapidez)
	else:
		_en_superficie(delta, bajar, subir, rapidez)
	_empujar_corriente(delta)

	_orientar(delta, mueve)
	_animar(mueve, rapidez)
	jugador.aturdido = maxf(jugador.aturdido - delta, 0.0)
	for golpe: DatosAtaque in jugador._esperas.keys():
		jugador._esperas[golpe] -= delta
		if jugador._esperas[golpe] <= 0.0:
			jugador._esperas.erase(golpe)
	jugador._actualizar_objetivo_fijado(delta)
	jugador._actualizar_estamina(delta)
	if jugador.capa_defensa:
		jugador.capa_defensa.marcar_paso("", 0.0)
		jugador.capa_defensa.poner_postura("", false)
	if jugador.capa_cuerpo:
		jugador.capa_cuerpo.apunta = 0.0
		jugador.capa_cuerpo.actualizar(Vector3.ZERO, jugador.modelo.rotation.y, false, false, false)
	jugador.tiempo_coyote = 0.0
	jugador._golpes_aire = 0
	jugador.move_and_slide()


func _en_superficie(delta: float, bajar: bool, subir: bool, rapidez: float) -> void:
	var v: Vector3 = jugador.velocity
	var plana := Vector2(v.x, v.z).lerp(Vector2(jugador.direccion_input.x, jugador.direccion_input.z) * rapidez, 1.0 - exp(-3.6 * delta))
	var andando := smoothstep(0.6, 2.2, plana.length())
	# Flota a su altura y se mece un poco.
	var meta := nivel - lerpf(HUNDIDO_QUIETO, HUNDIDO_NADANDO, andando) + sin(_t * 1.7) * 0.05
	var y := lerpf(v.y, clampf((meta - jugador.global_position.y) * 5.0, -3.0, 3.6), 1.0 - exp(-7.0 * delta))
	# Cerca de la orilla el fondo te va levantando hasta que haces pie, aunque sea empinado.
	var delante := Vector3(jugador.direccion_input.x, 0.0, jugador.direccion_input.z) * 0.6
	var fondo := Punteria.rayo(jugador, Vector3(jugador.global_position.x, nivel + 1.0, jugador.global_position.z) + delante, Vector3(jugador.global_position.x, nivel - 1.7, jugador.global_position.z) + delante)
	if not fondo.is_empty() and float(fondo["position"].y) < nivel + 0.4:
		var pie := float(fondo["position"].y) + 1.52
		if pie > meta:
			y = maxf(y, clampf((pie - jugador.global_position.y) * 6.0, 0.0, 3.0))
			if nivel - (jugador.global_position.y - 1.5) < SALE - 0.1:
				jugador.velocity = Vector3(plana.x, 0.0, plana.y)
				_salir()
				return
	if bajar:
		sumergido = true
		_a_flote = false
		y = -2.6
		_salpicar(0.35)
	elif subir and Input.is_action_just_pressed("jump") and _t_salto <= 0.0:
		_saltar_fuera(plana)
		return
	jugador.velocity = Vector3(plana.x, y, plana.y)
	_t_onda -= delta
	if _t_onda <= 0.0 and jugador.global_position.y > nivel - 0.9:
		_t_onda = lerpf(1.3, 0.42, andando)
		_onda(lerpf(1.1, 1.7, andando), 0.5)


func _saltar_fuera(plana: Vector2) -> void:
	_salir()
	_t_salto = 0.55
	jugador.velocity = Vector3(plana.x * 1.15, jugador.fuerza_salto * 1.05, plana.y * 1.15)
	jugador.buffer_salto = 0.0
	_salpicar(0.5)


func _bucear(delta: float, entrada: Vector2, bajar: bool, subir: bool, rapidez: float) -> void:
	var b: Basis = jugador.pivote_camara.global_basis
	var hacia := b.x * entrada.x + b.z * entrada.y
	hacia.y += float(subir) - float(bajar)
	hacia = hacia.limit_length(1.0)
	var quiero := hacia * rapidez
	if hacia.length() < 0.1:
		quiero.y = 0.3  # quieto, el cuerpo tira hacia arriba
	if bajar:
		_a_flote = false
	elif _a_flote:
		quiero.y = 2.6
	jugador.velocity = (jugador.velocity as Vector3).lerp(quiero, 1.0 - exp(-3.2 * delta))
	if jugador.global_position.y > nivel - 0.62 and not bajar and jugador.velocity.y > -0.6:
		sumergido = false
		_salpicar(0.4)


func _empujar_corriente(delta: float) -> void:
	if corriente != Vector3.ZERO:
		jugador.velocity += corriente * delta * 4.0


# =========================================================
# CÓMO SE VE
# =========================================================

func _orientar(delta: float, mueve: bool) -> void:
	var v: Vector3 = jugador.velocity
	var modelo: Node3D = jugador.modelo
	var plana := Vector2(v.x, v.z)
	if plana.length() > 0.5 and mueve:
		modelo.rotation.y = lerp_angle(modelo.rotation.y, atan2(v.x, v.z), 1.0 - exp(-6.0 * delta))
	var cabeceo := 0.0
	if sumergido and mueve and v.length() > 0.6:
		cabeceo = -asin(clampf(v.y / v.length(), -1.0, 1.0)) * 0.85
	modelo.rotation.x = lerpf(modelo.rotation.x, cabeceo, 1.0 - exp(-5.0 * delta))
	# Tumbado y pegado al fondo, el cuerpo baja: la cápsula sigue de pie.
	var baja := -0.95 if sumergido and jugador.is_on_floor() else 0.0
	modelo.position.y = lerpf(modelo.position.y, -0.0075 + baja, 1.0 - exp(-4.0 * delta))


func _animar(mueve: bool, rapidez: float) -> void:
	var ap: AnimationPlayer = jugador.animation_player
	if jugador.aturdido > 0.0 and jugador.animacion_actual == jugador.ANIM_GOLPEADO:
		return
	var clip := ("Bucear" if mueve else "Bucear_Quieto") if sumergido else ("Nadar" if mueve else "Nadar_Quieto")
	if jugador.animacion_actual != clip:
		jugador._mezcla_normal = 0.35
		jugador._reproducir(clip)
	var base := VEL_BUCEAR if sumergido else VEL_NADAR
	ap.speed_scale = clampf(rapidez / base, 0.6, 1.5) if mueve else 1.0


func _al_ras() -> Vector3:
	return Vector3(jugador.global_position.x, nivel + 0.04, jugador.global_position.z)


static var _agua_ondas: Shader


## Anillos planos que se abren sobre la superficie.
func _onda(radio: float, fuerza: float) -> void:
	if _agua_ondas == null:
		_agua_ondas = Shader.new()
		_agua_ondas.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float t = 0.0;
uniform float fuerza = 0.5;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float a = 0.0;
	for (int i = 0; i < 2; i++) {
		float donde = t - float(i) * 0.24;
		a += smoothstep(0.045, 0.0, abs(r - donde)) * step(0.02, donde) * (1.0 - float(i) * 0.4);
	}
	ALBEDO = vec3(0.86, 0.96, 1.0);
	ALPHA = clamp(a, 0.0, 1.0) * fuerza * (1.0 - t) * smoothstep(1.0, 0.85, r);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = _agua_ondas
	mat.set_shader_parameter("fuerza", fuerza)
	var plano := PlaneMesh.new()
	plano.size = Vector2.ONE * radio * 2.0
	plano.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = plano
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jugador._escena_actual().add_child(mi)
	mi.global_position = _al_ras()
	var tw := mi.create_tween()
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("t", v), 0.05, 1.0, 0.7 + radio * 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(mi.queue_free)


func _salpicar(fuerza: float) -> void:
	var escena: Node = jugador._escena_actual()
	_onda(1.6 + fuerza * 1.8, 0.95)
	var p := CPUParticles3D.new()
	var gota := SphereMesh.new()
	gota.radius = 0.05
	gota.height = 0.1
	gota.radial_segments = 5
	gota.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.86, 0.95, 1.0)
	gota.material = mat
	p.mesh = gota
	p.amount = int(10.0 + 26.0 * fuerza)
	p.lifetime = 0.9
	p.one_shot = true
	p.explosiveness = 0.95
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 0.6
	p.emission_ring_inner_radius = 0.2
	p.emission_ring_height = 0.05
	p.direction = Vector3.UP
	p.spread = 32.0
	p.initial_velocity_min = 1.6 + fuerza * 1.4
	p.initial_velocity_max = 3.2 + fuerza * 3.4
	p.gravity = Vector3.DOWN * 12.0
	p.scale_amount_min = 0.4
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	escena.add_child(p)
	p.global_position = _al_ras()
	p.emitting = true
	p.finished.connect(p.queue_free)


func _crear_burbujas() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var bola := SphereMesh.new()
	bola.radius = 0.045
	bola.height = 0.09
	bola.radial_segments = 6
	bola.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.85, 0.96, 1.0, 0.55)
	bola.material = mat
	p.mesh = bola
	p.top_level = true
	p.amount = 12
	p.lifetime = 1.8
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.12
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.4
	p.gravity = Vector3.UP * 1.2
	p.scale_amount_min = 0.35
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p
