class_name WorldRoot
extends Node3D
## Raíz del mundo grande. En la Fase 1 carga los biomas, prepara el clasificador y avisa
## cuando el observador cambia de bioma. El terreno, la flora y el clima llegan en la Fase 2
## y colgarán de los nodos vacíos de esta escena.

signal world_ready(classifier: BiomeClassifier)
signal biome_changed(biome: BiomeData, sample: BiomeSample)

@export var world_seed: int = 2026
## Bioma donde se busca el punto de inicio.
@export var spawn_biome: StringName = &"bosque_caducifolio"
## Segundos entre comprobaciones del bioma del observador.
@export_range(0.05, 2.0, 0.05) var probe_interval: float = 0.25
## Nodo al que se sigue (el jugador). Vacío = no se vigila nada.
@export var observer: Node3D

var database: BiomeDatabase
var classifier: BiomeClassifier
var current_biome: BiomeData

var _elapsed: float = 0.0

@onready var player_spawn: Marker3D = $PlayerSpawn


func _ready() -> void:
	database = BiomeDatabase.load_default()
	rebuild(world_seed)


## Empieza otro mundo con la semilla dada.
func rebuild(new_seed: int) -> void:
	if database.biomes.is_empty():
		push_error("WorldRoot: no hay biomas cargados")
		return
	world_seed = new_seed
	classifier = BiomeClassifier.new()
	classifier.setup(database, world_seed)
	current_biome = null
	var start: Vector2 = classifier.find_nearest(spawn_biome)
	if start == Vector2.INF:
		push_warning("WorldRoot: no hay `%s` cerca del centro" % spawn_biome)
		start = Vector2.ZERO
	player_spawn.position = Vector3(start.x, 0.0, start.y)
	world_ready.emit(classifier)


## Vuelve a leer el JSON y los .tres con el juego en marcha, sin cambiar de semilla.
func reload_biomes() -> void:
	database.reload()
	rebuild(world_seed)


func _process(delta: float) -> void:
	if observer == null or classifier == null:
		return
	_elapsed += delta
	if _elapsed < probe_interval:
		return
	_elapsed = 0.0
	var p: Vector3 = observer.global_position
	var sample: BiomeSample = classifier.classify(p.x, p.z)
	var biome: BiomeData = database.biomes[sample.dominant]
	if biome != current_biome:
		current_biome = biome
		biome_changed.emit(biome, sample)
