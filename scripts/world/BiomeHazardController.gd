class_name BiomeHazardController
extends Node3D
## Clima y peligros del bioma donde está el jugador.
##
## - Mezcla los valores de los biomas cercanos en `state` (HazardState).
## - Lanza el evento de cada bioma (ventisca, marea, tormenta...) con aviso previo.
## - Pone la niebla, las partículas y las zonas peligrosas (gas, géiseres, rayos, suelo que cede).
##
## No sabe nada del jugador ni del terreno: se le pasan por `setup`. Quien sufre el clima es
## Exposicion (jugador/exposicion.gd), que lee `state`.

signal event_announced(biome: BiomeData, text: String)
signal event_started(biome: BiomeData)
signal event_ended(biome: BiomeData)

const PROBE_INTERVAL: float = 0.25
## Segundos entre el aviso y el principio del evento.
const WARNING_TIME: float = 6.0
## Segundos que tarda el evento en coger fuerza o en irse.
const RAMP_TIME: float = 5.0
const MAX_ZONES: int = 5
## El agua del bioma sube solo una parte de la marea real: aquí no se puede nadar.
const TIDE_SCALE: float = 0.3
const MAX_WATER_RISE: float = 1.5

const WARNINGS: Dictionary[BiomeData.HazardEvent, String] = {
	BiomeData.HazardEvent.BLIZZARD: "Se acerca una ventisca: busca techo o fuego",
	BiomeData.HazardEvent.WIND_GUST: "El viento arrecia: las flechas se desviarán",
	BiomeData.HazardEvent.TIDE: "Sube la marea",
	BiomeData.HazardEvent.DUST_STORM: "Viene una tormenta de polvo: apagará el fuego sin techo",
	BiomeData.HazardEvent.SANDSTORM: "Viene una tormenta de arena: apagará el fuego sin techo",
	BiomeData.HazardEvent.ASH_FALL: "El volcán ruge: va a caer ceniza",
	BiomeData.HazardEvent.THUNDERSTORM: "Tormenta eléctrica: aléjate de los círculos de luz",
	BiomeData.HazardEvent.TOXIC_GAS: "El suelo silba: van a salir gases",
	BiomeData.HazardEvent.FOG_BANK: "Entra un banco de niebla",
	BiomeData.HazardEvent.FLOOD: "El agua empieza a crecer",
	BiomeData.HazardEvent.HURRICANE: "¡Huracán! Ponte a cubierto",
	BiomeData.HazardEvent.GEYSER: "El hielo tiembla: hay géiseres a punto de estallar",
}
## Eventos en los que el viento empuja de verdad.
const WINDY: Array[BiomeData.HazardEvent] = [
	BiomeData.HazardEvent.BLIZZARD, BiomeData.HazardEvent.WIND_GUST, BiomeData.HazardEvent.DUST_STORM,
	BiomeData.HazardEvent.SANDSTORM, BiomeData.HazardEvent.HURRICANE, BiomeData.HazardEvent.THUNDERSTORM]
const WATERY: Array[BiomeData.HazardEvent] = [
	BiomeData.HazardEvent.TIDE, BiomeData.HazardEvent.FLOOD, BiomeData.HazardEvent.HURRICANE]

## Weather chosen by the player in the match settings, instead of each biome's own.
const FORCED_NONE: StringName = &""
const FORCED_CLEAR: StringName = &"despejado"
## Key -> [name shown in the menu, event]. "" = each biome decides.
const FORCED_CHOICES: Dictionary[StringName, Array] = {
	&"": ["El de cada bioma", BiomeData.HazardEvent.NONE],
	&"despejado": ["Despejado", BiomeData.HazardEvent.NONE],
	&"lluvia": ["Lluvia", BiomeData.HazardEvent.FLOOD],
	&"tormenta": ["Tormenta eléctrica", BiomeData.HazardEvent.THUNDERSTORM],
	&"ventisca": ["Ventisca", BiomeData.HazardEvent.BLIZZARD],
	&"viento": ["Viento fuerte", BiomeData.HazardEvent.WIND_GUST],
	&"niebla": ["Niebla", BiomeData.HazardEvent.FOG_BANK],
	&"arena": ["Tormenta de arena", BiomeData.HazardEvent.SANDSTORM],
	&"ceniza": ["Lluvia de ceniza", BiomeData.HazardEvent.ASH_FALL],
	&"huracan": ["Huracán", BiomeData.HazardEvent.HURRICANE],
}

## Estado para quien no tiene el controlador a mano (proyectiles, enemigos). null fuera de la isla.
static var active: HazardState

var state: HazardState = HazardState.new()
var event_biome: BiomeData
## Every biome of the game: forced weather borrows its events from here.
var catalog: Array[BiomeData] = []

var _observer: Node3D
var _probe: Callable
var _ground: Callable
var _particles: WeatherParticles
var _fog: FogVolume
var _fog_material: FogMaterial
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _time: float = 0.0
var _probe_left: float = 0.0
var _first_probe: bool = true
var _event_left: float = 0.0
var _warning_left: float = -1.0
## Segundos hasta el próximo evento de cada bioma. Solo corre mientras se está en él.
var _next_event: Dictionary[StringName, float] = {}
var _zone_left: float = 8.0
var _lightning_left: float = 5.0
var _dominant: BiomeData
var _wind_angle: float = 0.0
var _forced: StringName = FORCED_NONE
## Biome whose event is borrowed while the weather is forced.
var _forced_biome: BiomeData


## `observer`: a quién sigue el clima. `probe(x, z) -> Array`: [Array[BiomeData], PackedFloat32Array].
## `ground(x, z) -> float`: altura del suelo.
func setup(observer: Node3D, probe: Callable, ground: Callable) -> void:
	_observer = observer
	_probe = probe
	_ground = ground


func _ready() -> void:
	add_to_group("clima")
	_rng.randomize()
	_wind_angle = _rng.randf() * TAU
	_particles = WeatherParticles.new()
	add_child(_particles)
	# Solo se dibuja con niebla volumétrica (calidad Alta).
	_fog_material = FogMaterial.new()
	_fog_material.edge_fade = 0.3
	_fog_material.density = 0.0
	_fog = FogVolume.new()
	_fog.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	_fog.material = _fog_material
	add_child(_fog)
	active = state


func _exit_tree() -> void:
	if active == state:
		active = null


func aplicar_calidad(settings: Dictionary) -> void:
	_particles.quality = settings["particulas_clima"]


func _process(delta: float) -> void:
	if _observer == null:
		return
	_time += delta
	_probe_left -= delta
	if _probe_left <= 0.0:
		_probe_left = PROBE_INTERVAL
		_update_biomes()
	_update_event(delta)
	_update_wind(delta)
	_update_zones(delta)
	_update_visuals()


## Fija el clima de toda la partida, o lo devuelve a cada bioma con "". Ver FORCED_CHOICES.
func force_weather(key: StringName) -> void:
	if not FORCED_CHOICES.has(key):
		key = FORCED_NONE
	if key == _forced:
		return
	_forced = key
	_warning_left = -1.0
	_next_event.clear()
	_forced_biome = null
	var event: BiomeData.HazardEvent = FORCED_CHOICES[key][1]
	if event != BiomeData.HazardEvent.NONE:
		# The biome with the strongest version of that event lends its numbers.
		for biome: BiomeData in catalog:
			if biome.hazard_event == event and (_forced_biome == null or biome.event_intensity > _forced_biome.event_intensity):
				_forced_biome = biome


func forced_weather() -> StringName:
	return _forced


## Cold, heat, wind and fog of the borrowed event, wherever you are.
func _apply_forced() -> void:
	if _forced == FORCED_NONE:
		return
	if _forced_biome == null:
		state.visibility = 600.0
		state.fog_density = 0.004
		state.wind_strength = minf(state.wind_strength, 2.0)
		state.tint *= 0.35
		return
	var b: BiomeData = _forced_biome
	state.event_visibility = b.event_visibility
	state.lightning_per_minute = b.lightning_per_minute
	state.gust_multiplier = maxf(state.gust_multiplier, b.gust_multiplier)
	state.wind_strength = maxf(state.wind_strength, b.wind_strength)
	state.wetness_rate = maxf(state.wetness_rate, b.wetness_rate)
	if b.hazard_event == BiomeData.HazardEvent.BLIZZARD:
		state.cold_rate = maxf(state.cold_rate, b.cold_rate)
	elif b.hazard_event == BiomeData.HazardEvent.SANDSTORM:
		state.heat_rate = maxf(state.heat_rate, b.heat_rate)
	var fog: Color = b.fog_color
	if _forced == &"lluvia":
		# Plain rain: grey and with room to see, not the green haze of the jungle it comes from.
		fog = Color(0.6, 0.65, 0.7)
		state.event_visibility = 95.0
	state.fog_color = state.fog_color.lerp(fog, 0.75 * state.event_level)
	if _forced != &"lluvia":
		state.sun_color = state.sun_color.lerp(b.sun_color, 0.6 * state.event_level)
	state.tint = maxf(state.tint, state.event_level)


## Adelanta el evento del bioma actual (teclas de prueba).
func trigger_event() -> void:
	if _dominant and _dominant.hazard_event != BiomeData.HazardEvent.NONE and event_biome == null:
		_next_event[_dominant.id] = 0.0


## Otro jugador del mismo bioma ha empezado un evento: aquí empieza también.
func join_event(biome_id: StringName) -> void:
	if _dominant and _dominant.id == biome_id and event_biome == null and _warning_left < 0.0:
		_next_event[biome_id] = 0.0


func _update_biomes() -> void:
	var p: Vector3 = _observer.global_position
	var result: Array = _probe.call(p.x, p.z)
	var biomes: Array[BiomeData] = []
	biomes.assign(result[0])
	var weights: PackedFloat32Array = result[1]
	if biomes.is_empty():
		return
	state.approach(biomes, weights, 1.0 if _first_probe else 0.12)
	_first_probe = false
	var best: int = 0
	var tint: float = 0.0
	for i: int in biomes.size():
		if weights[i] > weights[best]:
			best = i
		if biomes[i].hazard_event != BiomeData.HazardEvent.NONE:
			tint += weights[i]
	state.tint = lerpf(state.tint, tint, 0.12)
	_dominant = biomes[best]
	_apply_forced()


func _update_event(delta: float) -> void:
	if _forced != FORCED_NONE:
		# It stays for as long as it is chosen; the previous event fades out first.
		if event_biome and event_biome != _forced_biome:
			state.event_level = move_toward(state.event_level, 0.0, delta / RAMP_TIME)
			if state.event_level <= 0.0:
				var over: BiomeData = event_biome
				event_biome = null
				state.event = BiomeData.HazardEvent.NONE
				event_ended.emit(over)
		elif _forced_biome:
			if event_biome == null:
				event_biome = _forced_biome
				state.event = _forced_biome.hazard_event
				event_started.emit(event_biome)
			_event_left = 1.0
			state.event_level = move_toward(state.event_level, 1.0, delta / RAMP_TIME)
		return
	if event_biome == null:
		if _dominant == null or _dominant.hazard_event == BiomeData.HazardEvent.NONE:
			_warning_left = -1.0
			return
		var id: StringName = _dominant.id
		if not _next_event.has(id):
			# El primero llega antes, para que cada bioma enseñe pronto su carácter.
			_next_event[id] = _rng.randf_range(0.25, 0.6) * _dominant.event_interval.x
		_next_event[id] -= delta
		if _next_event[id] > 0.0:
			return
		if _warning_left < 0.0:
			_warning_left = WARNING_TIME
			event_announced.emit(_dominant, WARNINGS[_dominant.hazard_event])
		_warning_left -= delta
		if _warning_left <= 0.0:
			_warning_left = -1.0
			event_biome = _dominant
			_event_left = event_biome.event_duration
			state.event = event_biome.hazard_event
			event_started.emit(event_biome)
		return

	# Si se sale del bioma, el evento se va apagando.
	_event_left -= delta
	var running: bool = _event_left > 0.0 and _dominant == event_biome
	state.event_level = move_toward(state.event_level, 1.0 if running else 0.0, delta / RAMP_TIME)
	if not running and state.event_level <= 0.0:
		var ended: BiomeData = event_biome
		_next_event[ended.id] = _rng.randf_range(ended.event_interval.x, ended.event_interval.y)
		event_biome = null
		state.event = BiomeData.HazardEvent.NONE
		event_ended.emit(ended)


## Multiplicador del evento: 1 en calma, `event_intensity` en pleno evento.
func event_power() -> float:
	return lerpf(1.0, event_biome.event_intensity, state.event_level) if event_biome else 1.0


func _update_wind(delta: float) -> void:
	_wind_angle += delta * 0.05 * sin(_time * 0.21)
	# Ráfagas irregulares: tres ondas que casi nunca coinciden.
	var gust: float = maxf(0.0, sin(_time * 0.9) * 0.5 + sin(_time * 0.37 + 2.0) * 0.35 + sin(_time * 2.3) * 0.15)
	var strength: float = state.wind_strength * lerpf(0.45, state.gust_multiplier, gust)
	if state.event in WINDY:
		strength *= event_power()
	state.wind = Vector3(cos(_wind_angle), 0.0, sin(_wind_angle)) * strength * 0.5

	var rise: float = state.tide_amplitude * TIDE_SCALE * 0.25 * (sin(_time * TAU / 180.0) + 1.0) * 0.5
	# Chosen rain only rains: the sea would stay flooded for the whole match.
	if state.event in WATERY and _forced == FORCED_NONE:
		rise += maxf(state.tide_amplitude * TIDE_SCALE, 0.8) * state.event_level
	state.water_rise = move_toward(state.water_rise, minf(rise, MAX_WATER_RISE), delta * 0.12)

	state.current_visibility = maxf(lerpf(state.visibility, minf(state.event_visibility, state.visibility), state.event_level), 9.0)


func _update_zones(delta: float) -> void:
	if state.event == BiomeData.HazardEvent.THUNDERSTORM or state.event == BiomeData.HazardEvent.HURRICANE:
		_lightning_left -= delta * state.event_level
		if _lightning_left <= 0.0 and state.lightning_per_minute > 0.1:
			# Con el ritmo del bioma se cuentan todos los rayos; cerca cae uno de cada tres.
			_lightning_left = 60.0 / state.lightning_per_minute * _rng.randf_range(0.6, 1.4)
			_spawn_zone(BiomeHazardZone.Kind.LIGHTNING, 26.0, _rng.randf_range(2.0, 14.0))

	if _dominant == null or _dominant.pocket_kind == BiomeData.Pocket.NONE:
		return
	_zone_left -= delta * (4.0 if state.event == BiomeData.HazardEvent.TOXIC_GAS or state.event == BiomeData.HazardEvent.GEYSER else 1.0)
	if _zone_left > 0.0:
		return
	_zone_left = _rng.randf_range(9.0, 18.0)
	if get_tree().get_node_count_in_group("zonas_clima") < MAX_ZONES:
		var kind: BiomeHazardZone.Kind = {
			BiomeData.Pocket.GAS: BiomeHazardZone.Kind.GAS,
			BiomeData.Pocket.GEYSER: BiomeHazardZone.Kind.GEYSER,
			BiomeData.Pocket.SINK: BiomeHazardZone.Kind.SINK,
		}[_dominant.pocket_kind]
		_spawn_zone(kind, _dominant.pocket_damage, _rng.randf_range(5.0, 16.0))


func _spawn_zone(kind: BiomeHazardZone.Kind, damage: float, distance: float) -> void:
	var offset: Vector2 = Vector2.from_angle(_rng.randf() * TAU) * distance
	var p: Vector3 = _observer.global_position + Vector3(offset.x, 0.0, offset.y)
	p.y = _ground.call(p.x, p.z)
	# Nada de zonas en el agua ni muy por encima o por debajo del jugador.
	if p.y < 0.2 + state.water_rise or absf(p.y - _observer.global_position.y) > 7.0:
		return
	var zone: BiomeHazardZone = BiomeHazardZone.new()
	zone.kind = kind
	zone.damage = damage
	zone.target = _observer
	zone.tint = _dominant.ground_color.darkened(0.35)
	add_child(zone)
	zone.global_position = p


func _update_visuals() -> void:
	var p: Vector3 = _observer.global_position
	_particles.follow(p, state)
	_fog.global_position = p + Vector3(0.0, state.fog_height * 0.15, 0.0)
	_fog.size = Vector3(150.0, maxf(state.fog_height, 8.0), 150.0)
	_fog_material.albedo = state.fog_color
	_fog_material.density = maxf(state.fog_density - 0.012, 0.0) * 0.6 * state.tint * (1.0 + state.event_level)
	_fog_material.height_falloff = 0.08
