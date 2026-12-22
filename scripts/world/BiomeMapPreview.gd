class_name BiomeMapPreview
extends Control
## Mapa de biomas para calibrar sin terreno. Espacio: otra semilla · R: releer el JSON ·
## rueda: zoom · arrastrar: mover · ratón: datos del punto.

const MAP_SIZE: Vector2i = Vector2i(320, 240)
const OCEAN: Color = Color(0.08, 0.19, 0.31)

@export var world: WorldRoot
## Metros de mundo que cubre el ancho del mapa.
@export_range(500.0, 60000.0, 100.0) var view_width: float = 16000.0

var _center: Vector2 = Vector2.ZERO
var _task: int = -1
var _pending: bool = false
var _rows: Array[PackedByteArray] = []

@onready var _map: TextureRect = $Layout/Map
@onready var _info: Label = $Layout/Side/Info
@onready var _legend: VBoxContainer = $Layout/Side/Scroll/Legend


func _ready() -> void:
	_map.gui_input.connect(_on_map_input)
	world.world_ready.connect(_on_world_ready)
	if world.classifier:
		_on_world_ready(world.classifier)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_task)


func _process(_delta: float) -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_group_task_completed(_task):
			return
		WorkerThreadPool.wait_for_group_task_completion(_task)
		_task = -1
		var pixels: PackedByteArray = PackedByteArray()
		for row: PackedByteArray in _rows:
			pixels.append_array(row)
		_map.texture = ImageTexture.create_from_image(Image.create_from_data(MAP_SIZE.x, MAP_SIZE.y, false, Image.FORMAT_RGB8, pixels))
	if _pending:
		_pending = false
		_rows.clear()
		_rows.resize(MAP_SIZE.y)
		_task = WorkerThreadPool.add_group_task(_draw_row.bind(world.classifier, _center, view_width / MAP_SIZE.x), MAP_SIZE.y)


## Corre en los hilos: cada fila escribe solo en su hueco.
func _draw_row(row: int, classifier: BiomeClassifier, center: Vector2, step: float) -> void:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(MAP_SIZE.x * 3)
	var z: float = center.y + (row - MAP_SIZE.y * 0.5) * step
	for column: int in MAP_SIZE.x:
		var sample: BiomeSample = classifier.classify(center.x + (column - MAP_SIZE.x * 0.5) * step, z)
		var color: Color = OCEAN if sample.is_ocean else classifier.blend_color(sample, &"map_color")
		bytes[column * 3] = color.r8
		bytes[column * 3 + 1] = color.g8
		bytes[column * 3 + 2] = color.b8
	_rows[row] = bytes


func _on_world_ready(classifier: BiomeClassifier) -> void:
	_pending = true
	_info.text = "Semilla %d" % classifier.world_seed
	for child: Node in _legend.get_children():
		child.queue_free()
	for biome: BiomeData in classifier.database.biomes:
		var label: Label = Label.new()
		label.text = "■ " + biome.display_name
		label.add_theme_color_override("font_color", biome.map_color.lightened(0.15))
		label.add_theme_font_size_override("font_size", 13)
		_legend.add_child(label)


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_SPACE:
			world.rebuild(randi() % 1000000)
		KEY_R:
			world.reload_biomes()


func _on_map_input(event: InputEvent) -> void:
	# El mapa se ajusta al hueco sin deformarse: de píxel de pantalla a metros.
	var scale_factor: float = view_width / MAP_SIZE.x / minf(_map.size.x / MAP_SIZE.x, _map.size.y / MAP_SIZE.y)
	if event is InputEventMouseButton and event.pressed:
		var zoom: float = {MOUSE_BUTTON_WHEEL_UP: 0.8, MOUSE_BUTTON_WHEEL_DOWN: 1.25}.get(event.button_index, 1.0)
		if zoom != 1.0:
			view_width = clampf(view_width * zoom, 500.0, 60000.0)
			_pending = true
	elif event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_center -= event.relative * scale_factor
			_pending = true
		_describe(_center + (event.position - _map.size * 0.5) * scale_factor)


func _describe(point: Vector2) -> void:
	if world.classifier == null:
		return
	var sample: BiomeSample = world.classifier.classify(point.x, point.y)
	var text: String = "Semilla %d  ·  (%d, %d)\n" % [world.world_seed, point.x, point.y]
	if sample.is_ocean:
		text += "Mar\n"
	for i: int in sample.indices.size():
		text += "%d %%  %s\n" % [roundi(sample.weights[i] * 100.0), world.database.biomes[sample.indices[i]].display_name]
	text += "Temp. %.2f · Hum. %.2f · Alt. %.2f\nInterior %.2f · Rugoso %.2f · Catacl. %.2f" % [
		sample.temperature, sample.humidity, sample.elevation, sample.continentality, sample.ruggedness, sample.cataclysm]
	_info.text = text
