@tool
class_name BiomeData
extends Resource
## Todo lo que define un bioma: dónde aparece, qué relieve tiene, cómo se ve, qué lo puebla
## y qué peligros tiene. Los valores calibrados vienen de `res://biomes/biomes_config.json`;
## un .tres en `res://biomes/overrides/` con el mismo `id` sustituye al del JSON.
##
## PARA ITERAR EL ARTE RÁPIDO (Inspector):
##   Aspecto del suelo ... "Paleta PBR"     -> ground_color, cliff_color, *_roughness
##   Atmósfera ........... "Niebla y luz"   -> fog_color, fog_density, sun_color, sun_energy
##   Silueta del terreno . "Relieve"        -> height_amplitude, ridge_strength, terrace_count
##   Cuánto ocupa ........ "Selección"      -> selection_bias (más alto = aparece más)
##   Dificultad .......... "Peligros"       -> cold_rate, heat_rate, stamina_regen_multiplier

enum Category { COLD, TEMPERATE, ARID, HIGHLAND, TROPICAL, CATACLYSM }
enum ReliefNoise { SMOOTH, RIDGED, BILLOW, DUNES, CELLULAR, KARST }
## Detalle del suelo que dibuja el shader (un canal de terrain_detail.png cada uno).
enum Surface { SOIL, SAND, SNOW, CRACKED }
## Zonas peligrosas que aparecen cerca del jugador.
enum Pocket { NONE, GAS, GEYSER, SINK }
enum HazardEvent { NONE, BLIZZARD, WIND_GUST, TIDE, DUST_STORM, SANDSTORM, ASH_FALL, THUNDERSTORM, TOXIC_GAS, FOG_BANK, FLOOD, HURRICANE, GEYSER }

## Identificador único (el mismo que usa el JSON).
@export var id: StringName = &""
@export var display_name: String = ""
## Nombre corto, para el mapa y los jefes.
@export var short_name: String = ""
## Bioma al que pertenece si es un sub-bioma (Maya y Tupinambá comparten `selva_tropical`).
@export var parent_biome: StringName = &""
@export var category: Category = Category.TEMPERATE
## Dificultad y anillo de la isla en el que sale: 0 en el centro, 1, 2... hacia fuera.
@export_range(0, 9) var tier: int = 0
## Zona especial: una mancha pequeña entre dos anillos, en vez de un sector.
@export var special: bool = false
## Cultura cuyas ruinas se encuentran aquí.
@export var culture: String = ""
@export_multiline var description: String = ""

# Cada rango va de 0 a 1 y los campos están ecualizados: un rango de 0.2 de ancho
# cubre más o menos el 20 % del mundo en ese eje.
@export_group("Selección")
## 0 = polar, 1 = ecuatorial. La altitud enfría.
@export var temperature_range: Vector2 = Vector2(0.0, 1.0)
## 0 = árido, 1 = lluvia constante.
@export var humidity_range: Vector2 = Vector2(0.0, 1.0)
## 0 = nivel del mar, 1 = cumbre.
@export var elevation_range: Vector2 = Vector2(0.0, 1.0)
## 0 = mar abierto, 1 = corazón del continente.
@export var continentality_range: Vector2 = Vector2(0.0, 1.0)
## 0 = llano, 1 = muy accidentado.
@export var ruggedness_range: Vector2 = Vector2(0.0, 1.0)
## Ventaja al competir con otros biomas. Súbela para que ocupe más mapa.
@export_range(-4.0, 4.0, 0.01) var selection_bias: float = 0.0

@export_subgroup("Cataclismo")
## Solo en zonas cataclísmicas: intensidad a la que empieza (x) y a la que domina del todo (y).
@export var cataclysm_range: Vector2 = Vector2(0.8, 0.9)
## Solo en zonas cataclísmicas: biomas normales dentro de los que puede abrirse.
@export var frontier_biomes: Array[StringName] = []

@export_group("Relieve")
@export var relief_noise: ReliefNoise = ReliefNoise.SMOOTH
@export_range(0.0005, 0.05, 0.0001) var relief_frequency: float = 0.004
@export_range(1, 8) var relief_octaves: int = 4
## Altura media del suelo sobre el mar (m).
@export_range(-20.0, 400.0, 0.5) var base_height: float = 8.0
## Cuánto suben y bajan las formas grandes (m).
@export_range(0.0, 200.0, 0.5) var height_amplitude: float = 12.0
## Mezcla de crestas afiladas (0 = colinas suaves, 1 = cordillera).
@export_range(0.0, 1.0, 0.01) var ridge_strength: float = 0.0
## Escalones del terreno (0 = sin terrazas).
@export_range(0, 24) var terrace_count: int = 0
## 0 = escalón redondeado, 1 = corte vertical.
@export_range(0.0, 1.0, 0.01) var terrace_sharpness: float = 0.0
## Altura del agua local: ríos, lagos, pantanos (m). -1000 = sin agua propia.
@export var water_level: float = -1000.0
## Altura a partir de la que hay nieve (m). 1000 = nunca; -1000 = siempre.
@export var snow_line: float = 1000.0

## Lago grande en el centro del bioma, solo en la isla (radio en metros; 0 = no hay).
@export_range(0.0, 600.0, 5.0) var lake_radius: float = 0.0
## true = hondo, no se cruza. false = se vadea y tiene islas.
@export var lake_deep: bool = false

@export_group("Paleta PBR")
@export_color_no_alpha var ground_color: Color = Color(0.35, 0.4, 0.22)
## Segundo color del suelo: rompe la repetición en manchas.
@export_color_no_alpha var ground_color_alt: Color = Color(0.3, 0.33, 0.2)
@export_range(0.0, 1.0, 0.01) var ground_roughness: float = 0.95
@export_color_no_alpha var cliff_color: Color = Color(0.4, 0.38, 0.35)
@export_range(0.0, 1.0, 0.01) var cliff_roughness: float = 0.85
@export_color_no_alpha var water_color: Color = Color(0.12, 0.28, 0.32)
@export var surface: Surface = Surface.SOIL
## Metros que cubre una repetición de la textura triplanar.
@export_range(0.5, 32.0, 0.5) var texture_scale: float = 4.0
## Color en el mapa.
@export_color_no_alpha var map_color: Color = Color.MAGENTA

@export_group("Niebla y luz")
@export_color_no_alpha var fog_color: Color = Color(0.75, 0.8, 0.85)
## Densidad de la niebla volumétrica (0.005 = limpia, 0.08 = muy cerrada).
@export_range(0.0, 0.3, 0.001) var fog_density: float = 0.008
## Altura hasta la que se acumula la niebla (m sobre el suelo).
@export_range(0.0, 200.0, 1.0) var fog_height: float = 40.0
@export_color_no_alpha var sun_color: Color = Color(1.0, 0.95, 0.88)
@export_range(0.0, 4.0, 0.05) var sun_energy: float = 1.2
@export_color_no_alpha var ambient_color: Color = Color(0.6, 0.68, 0.78)
@export_range(0.0, 2.0, 0.05) var ambient_energy: float = 0.6

@export_group("Población")
## Mallas para MultiMesh (flora y rocas).
@export var flora_meshes: Array[Mesh] = []
## Cuántas por hectárea (100 x 100 m), en el mismo orden que `flora_meshes`.
@export var flora_density: PackedFloat32Array = PackedFloat32Array()
@export var ruin_poi_scenes: Array[PackedScene] = []
@export var vestige_scenes: Array[PackedScene] = []
## Distancia mínima entre ruinas (m).
@export_range(40.0, 2000.0, 10.0) var poi_spacing: float = 320.0
## Probabilidad de que una ruina guarde un vestigio.
@export_range(0.0, 1.0, 0.01) var vestige_chance: float = 0.35
## Piezas previstas. Si existe `res://assets/blender_exports/<id>/<pieza>.glb`, se carga sola.
@export var flora_kits: PackedStringArray = PackedStringArray()
@export var ruin_kits: PackedStringArray = PackedStringArray()
@export var vestige_kits: PackedStringArray = PackedStringArray()

@export_group("Peligros")
@export_subgroup("Movimiento y estamina")
@export_range(0.2, 1.5, 0.01) var move_speed_multiplier: float = 1.0
@export_range(0.5, 3.0, 0.01) var stamina_cost_multiplier: float = 1.0
@export_range(0.0, 2.0, 0.01) var stamina_regen_multiplier: float = 1.0
## Ruido al moverse: más alto delata antes el sigilo.
@export_range(0.2, 3.0, 0.05) var noise_multiplier: float = 1.0
@export_subgroup("Temperatura")
## Puntos de hipotermia por segundo sin abrigo (100 = congelado).
@export_range(0.0, 5.0, 0.01) var cold_rate: float = 0.0
## Puntos de fatiga térmica por segundo.
@export_range(0.0, 5.0, 0.01) var heat_rate: float = 0.0
## Multiplica el frío de noche.
@export_range(0.5, 5.0, 0.05) var night_cold_multiplier: float = 1.5
## Cuánto empeora el calor una armadura cerrada o de metal.
@export_range(1.0, 4.0, 0.05) var closed_armor_heat_multiplier: float = 1.0
## Cuánto moja el ambiente por segundo (mojado = más frío).
@export_range(0.0, 5.0, 0.01) var wetness_rate: float = 0.0
@export_subgroup("Viento y proyectiles")
## Empuje lateral del viento a un proyectil ligero (m/s²).
@export_range(0.0, 30.0, 0.1) var wind_strength: float = 1.0
## Cuánto más fuerte es una ráfaga que el viento normal.
@export_range(1.0, 5.0, 0.05) var gust_multiplier: float = 1.5
## Probabilidad por metro de que la espesura frene un proyectil largo.
@export_range(0.0, 0.2, 0.001) var foliage_block_chance: float = 0.0
@export_subgroup("Visibilidad y fuego")
## Metros que se ven con tiempo normal.
@export_range(5.0, 2000.0, 5.0) var visibility: float = 600.0
## Metros que se ven durante el evento del bioma.
@export_range(1.0, 2000.0, 1.0) var event_visibility: float = 200.0
@export var event_extinguishes_fire: bool = false
@export_subgroup("Terreno y daño")
## Penalización extra de las armaduras pesadas en agua o barro.
@export_range(1.0, 4.0, 0.05) var heavy_armor_water_penalty: float = 1.0
## Qué tipo de zona peligrosa se abre cerca: gas, géiser o suelo que se hunde.
@export var pocket_kind: Pocket = Pocket.NONE
## Daño por segundo dentro de esas zonas.
@export_range(0.0, 30.0, 0.1) var pocket_damage: float = 0.0
## Desgaste extra del equipo por humedad o sal.
@export_range(1.0, 5.0, 0.05) var corrosion_multiplier: float = 1.0
## Rayos por minuto durante una tormenta.
@export_range(0.0, 30.0, 0.5) var lightning_per_minute: float = 0.0
## Subida y bajada del agua con la marea (m).
@export_range(0.0, 12.0, 0.1) var tide_amplitude: float = 0.0
@export_subgroup("Evento climático")
@export var hazard_event: HazardEvent = HazardEvent.NONE
## Segundos entre eventos: mínimo (x) y máximo (y).
@export var event_interval: Vector2 = Vector2(240.0, 480.0)
@export_range(5.0, 600.0, 5.0) var event_duration: float = 60.0
## Multiplica frío, calor y viento mientras dura.
@export_range(1.0, 6.0, 0.1) var event_intensity: float = 2.0


func is_cataclysm() -> bool:
	return category == Category.CATACLYSM


## Problemas de configuración (vacío = todo bien).
func validate() -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	if id == &"":
		problems.append("falta `id`")
	var ranges: Dictionary[String, Vector2] = {
		"temperature_range": temperature_range,
		"humidity_range": humidity_range,
		"elevation_range": elevation_range,
		"continentality_range": continentality_range,
		"ruggedness_range": ruggedness_range,
		"cataclysm_range": cataclysm_range,
	}
	for key: String in ranges:
		var r: Vector2 = ranges[key]
		if r.x >= r.y or r.x < 0.0 or r.y > 1.0:
			problems.append("%s: `%s` debe ir de menor a mayor entre 0 y 1 (es %s)" % [id, key, r])
	if is_cataclysm() and frontier_biomes.is_empty():
		problems.append("%s: una zona cataclísmica necesita `frontier_biomes`" % id)
	if event_interval.x > event_interval.y:
		problems.append("%s: `event_interval` está al revés" % id)
	return problems
