@tool
class_name BiomeDatabase
extends RefCounted
## Carga los biomas desde el JSON y aplica encima los .tres de `overrides/`.
## Las claves del JSON son los nombres de las propiedades de BiomeData: para añadir un
## parámetro nuevo basta con declararlo allí. Se puede volver a cargar con el juego en marcha.

const CONFIG_PATH: String = "res://biomes/biomes_config.json"
const OVERRIDES_DIR: String = "res://biomes/overrides/"
const KITS_DIR: String = "res://assets/blender_exports/"

var biomes: Array[BiomeData] = []
## Sección "world" del JSON: escala, mar y capas de ruido.
var world: Dictionary = {}
var errors: PackedStringArray = PackedStringArray()

var _index: Dictionary[StringName, int] = {}


static func load_default() -> BiomeDatabase:
	var database: BiomeDatabase = BiomeDatabase.new()
	database.reload()
	return database


## Vuelve a leer todo del disco. Si el JSON está roto, conserva lo que ya había.
func reload(path: String = CONFIG_PATH) -> bool:
	errors.clear()
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		_error("%s, línea %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return false
	var root: Dictionary = json.data if json.data is Dictionary else {}
	if not root.get("world") is Dictionary or not root.get("biomes") is Array:
		_error("%s: faltan las secciones `world` o `biomes`" % path)
		return false

	var loaded: Array[BiomeData] = []
	for entry: Variant in root["biomes"]:
		if entry is Dictionary:
			loaded.append(_from_dictionary(entry))
		else:
			_error("Hay una entrada de `biomes` que no es un objeto")
	_apply_overrides(loaded)

	var index: Dictionary[StringName, int] = {}
	for i: int in loaded.size():
		var biome: BiomeData = loaded[i]
		for problem: String in biome.validate():
			_error(problem)
		if index.has(biome.id):
			_error("El id `%s` está repetido" % biome.id)
		index[biome.id] = i
		_resolve_kits(biome)
	for biome: BiomeData in loaded:
		for parent: StringName in biome.frontier_biomes:
			if not index.has(parent):
				_error("%s: la frontera `%s` no existe" % [biome.id, parent])

	biomes = loaded
	world = root["world"]
	_index = index
	return errors.is_empty()


func get_biome(id: StringName) -> BiomeData:
	var i: int = index_of(id)
	return biomes[i] if i >= 0 else null


func index_of(id: StringName) -> int:
	return _index.get(id, -1)


func _from_dictionary(entry: Dictionary) -> BiomeData:
	var biome: BiomeData = BiomeData.new()
	var label: String = str(entry.get("id", "(sin id)"))
	var properties: Dictionary[String, Dictionary] = {}
	for property: Dictionary in biome.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			properties[property["name"]] = property
	for key: String in entry:
		if not properties.has(key):
			_error("%s: BiomeData no tiene `%s`" % [label, key])
			continue
		var value: Variant = _convert(entry[key], properties[key], biome.get(key))
		if value == null:
			_error("%s: valor no válido en `%s`: %s" % [label, key, entry[key]])
			continue
		biome.set(key, value)
	return biome


## Pasa un valor del JSON al tipo de la propiedad. Devuelve null si no encaja.
func _convert(value: Variant, property: Dictionary, current: Variant) -> Variant:
	match int(property["type"]):
		TYPE_COLOR:
			return Color.html(value) if value is String and Color.html_is_valid(value) else null
		TYPE_VECTOR2:
			return Vector2(value[0], value[1]) if value is Array and value.size() == 2 else null
		TYPE_INT:
			if value is String:
				return _enum_value(value, property["hint_string"])
			return int(value) if value is float else null
		TYPE_FLOAT:
			return value if value is float else null
		TYPE_BOOL:
			return value if value is bool else null
		TYPE_STRING:
			return value if value is String else null
		TYPE_STRING_NAME:
			return StringName(value) if value is String else null
		TYPE_PACKED_STRING_ARRAY:
			return PackedStringArray(value) if value is Array else null
		TYPE_PACKED_FLOAT32_ARRAY:
			return PackedFloat32Array(value) if value is Array else null
		TYPE_ARRAY:
			# Conserva el tipo del Array (p. ej. Array[StringName]).
			if not value is Array:
				return null
			var typed: Array = (current as Array).duplicate()
			typed.assign(value)
			return typed
	return null


## "dust_storm" -> número del enum, leído de la pista del Inspector ("None:0,Dust Storm:4").
func _enum_value(text: String, hint: String) -> Variant:
	for option: String in hint.split(","):
		var parts: PackedStringArray = option.split(":")
		if parts.size() == 2 and parts[0].to_lower().replace(" ", "_") == text.to_lower():
			return int(parts[1])
	return null


func _apply_overrides(list: Array[BiomeData]) -> void:
	for file: String in ResourceLoader.list_directory(OVERRIDES_DIR):
		if not file.ends_with(".tres"):
			continue
		var custom: BiomeData = load(OVERRIDES_DIR + file) as BiomeData
		if custom == null:
			_error("%s%s no es un BiomeData" % [OVERRIDES_DIR, file])
			continue
		var replaced: bool = false
		for i: int in list.size():
			if list[i].id == custom.id:
				list[i] = custom
				replaced = true
		if not replaced:
			list.append(custom)


## Carga los .glb de Blender que ya existan. Los que falten se ignoran: llegan en la Fase 3.
## Lo que se ponga a mano en el Inspector tiene prioridad.
func _resolve_kits(biome: BiomeData) -> void:
	if biome.ruin_poi_scenes.is_empty():
		biome.ruin_poi_scenes = _load_kits(biome.id, biome.ruin_kits)
	if biome.vestige_scenes.is_empty():
		biome.vestige_scenes = _load_kits(biome.id, biome.vestige_kits)
	if biome.flora_meshes.is_empty():
		# La densidad va emparejada con la lista de piezas: solo se guardan las que existen.
		var density: PackedFloat32Array = PackedFloat32Array()
		for i: int in biome.flora_kits.size():
			for scene: PackedScene in _load_kits(biome.id, PackedStringArray([biome.flora_kits[i]])):
				var mesh: Mesh = _first_mesh(scene)
				if mesh:
					biome.flora_meshes.append(mesh)
					density.append(biome.flora_density[i] if i < biome.flora_density.size() else 10.0)
		if not biome.flora_meshes.is_empty():
			biome.flora_density = density


func _load_kits(id: StringName, kits: PackedStringArray) -> Array[PackedScene]:
	var scenes: Array[PackedScene] = []
	for kit: String in kits:
		var path: String = "%s%s/%s.glb" % [KITS_DIR, id, kit]
		if ResourceLoader.exists(path, "PackedScene"):
			scenes.append(load(path) as PackedScene)
	return scenes


func _first_mesh(scene: PackedScene) -> Mesh:
	var instance: Node = scene.instantiate()
	var found: Array[Node] = instance.find_children("*", "MeshInstance3D", true, false)
	if instance is MeshInstance3D:
		found.push_front(instance)
	var mesh: Mesh = (found[0] as MeshInstance3D).mesh if not found.is_empty() else null
	instance.free()
	return mesh


func _error(text: String) -> void:
	errors.append(text)
	push_error("BiomeDatabase: " + text)
