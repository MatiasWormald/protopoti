class_name HazardState
extends RefCounted
## Cómo está el ambiente donde está el jugador, con los biomas ya mezclados. Lo calcula
## BiomeHazardController; el jugador, los proyectiles y los enemigos solo lo leen.

## Propiedades de BiomeData que se mezclan según el peso de cada bioma.
const BLENDED: Array[StringName] = [
	&"move_speed_multiplier", &"stamina_cost_multiplier", &"stamina_regen_multiplier", &"noise_multiplier",
	&"cold_rate", &"heat_rate", &"night_cold_multiplier", &"closed_armor_heat_multiplier", &"wetness_rate",
	&"wind_strength", &"gust_multiplier", &"foliage_block_chance", &"visibility", &"event_visibility",
	&"heavy_armor_water_penalty", &"pocket_damage", &"lightning_per_minute", &"tide_amplitude",
	&"fog_density", &"fog_height", &"sun_energy", &"ambient_energy",
]

var move_speed_multiplier: float = 1.0
var stamina_cost_multiplier: float = 1.0
var stamina_regen_multiplier: float = 1.0
var noise_multiplier: float = 1.0
var cold_rate: float = 0.0
var heat_rate: float = 0.0
var night_cold_multiplier: float = 1.0
var closed_armor_heat_multiplier: float = 1.0
var wetness_rate: float = 0.0
var wind_strength: float = 0.0
var gust_multiplier: float = 1.0
var foliage_block_chance: float = 0.0
var visibility: float = 600.0
var event_visibility: float = 600.0
var heavy_armor_water_penalty: float = 1.0
var pocket_damage: float = 0.0
var lightning_per_minute: float = 0.0
var tide_amplitude: float = 0.0
var fog_density: float = 0.005
var fog_height: float = 40.0
var sun_energy: float = 1.2
var ambient_energy: float = 0.6

var fog_color: Color = Color(0.75, 0.8, 0.85)
var sun_color: Color = Color(1.0, 0.95, 0.88)
## Cuánto manda el clima del bioma sobre el cielo normal (0 en la pradera inicial).
var tint: float = 0.0

## Evento en marcha y su fuerza (sube y baja poco a poco).
var event: BiomeData.HazardEvent = BiomeData.HazardEvent.NONE
var event_level: float = 0.0
## Metros que se ven ahora mismo, con el evento incluido.
var current_visibility: float = 600.0
## Viento actual (m/s²), con ráfagas.
var wind: Vector3 = Vector3.ZERO
## Cuánto ha subido el agua por la marea o la crecida (m).
var water_rise: float = 0.0


## Acerca cada valor a la mezcla de `biomes`. `amount` = 1 lo cambia de golpe.
func approach(biomes: Array[BiomeData], weights: PackedFloat32Array, amount: float) -> void:
	for property: StringName in BLENDED:
		var target: float = 0.0
		for i: int in biomes.size():
			target += float(biomes[i].get(property)) * weights[i]
		set(property, lerpf(get(property), target, amount))
	var fog: Color = Color(0.0, 0.0, 0.0)
	var sun: Color = Color(0.0, 0.0, 0.0)
	for i: int in biomes.size():
		fog += biomes[i].fog_color * weights[i]
		sun += biomes[i].sun_color * weights[i]
	fog_color = fog_color.lerp(fog, amount)
	sun_color = sun_color.lerp(sun, amount)
