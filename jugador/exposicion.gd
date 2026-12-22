class_name Exposicion
extends Node
## Cómo afecta el clima al jugador: frío, calor y mojado (0 a 100).
## Solo actúa donde hay un BiomeHazardController; en los demás mundos no hace nada.
##
##   Combatir el frío:  fogata encendida · techo · haber comido · secarse
##   Combatir el calor: agua · techo · noche · arma ligera

## Ajusta todo a la vez: 0.5 = la mitad de rápido.
const RITMO := 0.5
## A partir de aquí la estamina se recupera peor.
const AVISO := 50.0
## Vida por segundo que se pierde con una barra llena.
const DANO_AL_LIMITE := 2.0
const RADIO_FUEGO := 6.0
const CADA := 0.25

var frio := 0.0
var calor := 0.0
var mojado := 0.0
## Lo pondrán las armaduras cuando existan: 0 = ropa ligera, 1 = armadura cerrada de metal.
var armadura := 0.0

## Los lee jugador.gd.
var velocidad := 1.0
var coste_estamina := 1.0
var regen_estamina := 1.0

var jugador
var bajo_techo := false
var junto_al_fuego := false
var hondura := 0.0

var _t := 0.0
var _t_zona := 0.0
var _avisado := ""


func _physics_process(delta: float) -> void:
	_t_zona = maxf(_t_zona - delta, 0.0)
	_t -= delta
	if _t > 0.0:
		return
	_t = CADA
	var clima := BiomeHazardController.active
	if clima == null or jugador.muerto:
		velocidad = 1.0
		coste_estamina = 1.0
		regen_estamina = 1.0
		if jugador.muerto:
			reiniciar()
		return
	_mirar_alrededor(clima)
	_sentir(clima, CADA)


func reiniciar() -> void:
	frio = 0.0
	calor = 0.0
	mojado = 0.0
	_avisado = ""
	if jugador.hud:
		jugador.hud.set_clima(0.0, 0.0, 0.0)


## Lo llaman las zonas peligrosas (gas, géiseres, rayos, suelo que cede).
func sufrir(dano: float, zona: BiomeHazardZone) -> void:
	if jugador.muerto:
		return
	match zona.kind:
		BiomeHazardZone.Kind.LIGHTNING:
			# Un rayo no se bloquea ni se para: solo se esquiva.
			if jugador.es_invulnerable():
				return
			_herir(dano)
			jugador.agregar_trauma(0.8)
			if jugador.hud:
				jugador.hud.mostrar_golpe("¡Te ha caído un rayo!")
			return
		BiomeHazardZone.Kind.GEYSER:
			calor = minf(calor + 0.6, 100.0)
			jugador.velocity.y = maxf(jugador.velocity.y, 4.0)
		BiomeHazardZone.Kind.SINK:
			_t_zona = 0.3
	_herir(dano)


func _mirar_alrededor(_clima: HazardState) -> void:
	var p: Vector3 = jugador.global_position
	var consulta := PhysicsRayQueryParameters3D.create(p + Vector3.UP, p + Vector3.UP * 9.0)
	consulta.exclude = [jugador.get_rid()]
	var golpe: Dictionary = jugador.get_world_3d().direct_space_state.intersect_ray(consulta)
	bajo_techo = not golpe.is_empty() and not (golpe["collider"] as Node).is_in_group("enemigos")
	junto_al_fuego = false
	for e in jugador.get_tree().get_nodes_in_group("estaciones"):
		if e.get_meta("estacion", "") == "fogata" and not e.get_meta("apagada", false) \
				and (e as Node3D).global_position.distance_to(p) < RADIO_FUEGO:
			junto_al_fuego = true
			break
	# Los pies están 1.5 m por debajo del origen del jugador.
	hondura = maxf(0.0, MapaBiomas.NIVEL_AGUA + _clima.water_rise - (p.y - 1.5))


func _sentir(clima: HazardState, dt: float) -> void:
	var ciclo = jugador._ciclo
	var noche: bool = ciclo != null and ciclo.es_de_noche()
	var fuerza := 1.0
	var control = jugador.get_tree().get_first_node_in_group("clima")
	if control:
		fuerza = control.event_power()
	var lluvia: bool = clima.event in [BiomeData.HazardEvent.FLOOD, BiomeData.HazardEvent.HURRICANE, BiomeData.HazardEvent.THUNDERSTORM, BiomeData.HazardEvent.BLIZZARD]

	# Mojado: la humedad del bioma, la lluvia y meterse en el agua.
	var moja := clima.wetness_rate * 0.6
	if lluvia:
		moja += 5.0 * clima.event_level
	if bajo_techo:
		moja = 0.0
	if hondura > 0.3:
		moja = 40.0
	if junto_al_fuego:
		moja -= 10.0
	# En seco baja solo; en sitios húmedos se queda a media altura.
	mojado = clampf(mojado + (moja - mojado * 0.02 - 0.2) * dt, 0.0, 100.0)

	var enfria := clima.cold_rate
	if clima.event == BiomeData.HazardEvent.BLIZZARD:
		enfria *= fuerza
	if noche:
		enfria *= clima.night_cold_multiplier
	enfria *= 1.0 + mojado * 0.01
	if bajo_techo:
		enfria *= 0.4
	if not jugador.estomago.ranuras.is_empty():
		enfria *= 0.6
	enfria *= 1.0 - armadura * 0.4
	if junto_al_fuego:
		enfria = -24.0
	elif enfria < 0.12:
		enfria = -6.0
	frio = clampf(frio + enfria * RITMO * dt, 0.0, 100.0)

	var calienta := clima.heat_rate * (1.0 + armadura * (clima.closed_armor_heat_multiplier - 1.0))
	if noche:
		calienta *= 0.2
	if bajo_techo:
		calienta *= 0.3
	if jugador.corriendo_ahora or jugador.atacando:
		calienta *= 1.5
	if hondura > 0.3 or mojado > 60.0:
		calienta = -14.0
	elif calienta < 0.12:
		calienta = -6.0
	calor = clampf(calor + calienta * RITMO * dt, 0.0, 100.0)

	# Agua y barro: pesan más cuanto más lenta es el arma que se lleva.
	var arma = jugador._arma_actual()
	var peso := armadura + (clampf(1.0 - arma.multiplicador_velocidad, 0.0, 0.5) if arma else 0.0)
	var agua := clampf(hondura / 1.4, 0.0, 1.0)
	velocidad = clima.move_speed_multiplier
	velocidad *= lerpf(1.0, 0.55 / (1.0 + peso * (clima.heavy_armor_water_penalty - 1.0)), agua)
	if _t_zona > 0.0:
		velocidad *= 0.45
	coste_estamina = clima.stamina_cost_multiplier * (1.0 + agua * 0.4)
	regen_estamina = clima.stamina_regen_multiplier
	var peor := maxf(frio, calor)
	if peor > AVISO:
		regen_estamina *= lerpf(1.0, 0.45, (peor - AVISO) / (100.0 - AVISO))
	if calor > AVISO:
		coste_estamina *= 1.25

	if frio >= 100.0 or calor >= 100.0:
		_herir(DANO_AL_LIMITE * dt)
	_avisar()
	if jugador.hud:
		jugador.hud.set_clima(frio, calor, mojado)


func _avisar() -> void:
	var texto := ""
	if frio >= 100.0:
		texto = "¡Te congelas! Busca fuego"
	elif calor >= 100.0:
		texto = "¡Golpe de calor! Busca agua o sombra"
	elif frio > AVISO:
		texto = "Tienes frío: fuego, techo o comida"
	elif calor > AVISO:
		texto = "Hace demasiado calor: agua o sombra"
	if texto != _avisado:
		_avisado = texto
		if texto != "" and jugador.hud:
			jugador.hud.mostrar_golpe(texto)


## Daño continuo: no interrumpe ni aturde, pero frena la regeneración de vida.
func _herir(cantidad: float) -> void:
	jugador._aplicar_dano(cantidad)
