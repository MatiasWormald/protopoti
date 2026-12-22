class_name BiomeClassifier
extends RefCounted
## Decide qué bioma hay en cada punto (x, z) del mundo y cómo se mezcla con sus vecinos.
##
## 1. Varias capas de FastNoiseLite dan el clima del punto, cada una ecualizada de 0 a 1.
## 2. Cada bioma mide lo lejos que está ese clima de su ideal (el centro de sus rangos).
## 3. Los pesos salen de esas distancias: gana el más cercano y en las fronteras se reparten.
## 4. Donde el cataclismo es intenso, la zona de endgame se abre sobre sus biomas frontera.
##
## Tras `setup` solo se leen datos: `classify` se puede llamar desde varios hilos a la vez.
## El mismo `world_seed` da siempre el mismo mundo.

const AXES: int = 5
const MAX_BLEND: int = 4

var database: BiomeDatabase
var world_seed: int = 0
## Más alto = fronteras más estrechas.
var blend_sharpness: float = 2.2
## Continentalidad por debajo de la cual hay mar.
var sea_threshold: float = 0.3
## Distancia al centro (m) a la que empiezan (x) y están completas (y) las zonas cataclísmicas.
var cataclysm_distance: Vector2 = Vector2(2500.0, 4000.0)

var _temperature: NoiseLayer
var _humidity: NoiseLayer
var _elevation: NoiseLayer
var _continentality: NoiseLayer
var _ruggedness: NoiseLayer
var _cataclysm: NoiseLayer
var _warp_x: NoiseLayer
var _warp_z: NoiseLayer
var _warp_strength: float = 0.0
var _altitude_cooling: float = 0.0
var _coast_width: float = 0.2

# Copia plana de los biomas: leer propiedades de Resource en cada punto sería mucho más lento.
var _base: PackedInt32Array = PackedInt32Array()
var _centers: PackedFloat32Array = PackedFloat32Array()
var _inverse_half: PackedFloat32Array = PackedFloat32Array()
var _bias: PackedFloat32Array = PackedFloat32Array()
var _zones: PackedInt32Array = PackedInt32Array()
var _zone_ranges: PackedVector2Array = PackedVector2Array()
var _zone_frontiers: Array[PackedInt32Array] = []


## Una capa de ruido ecualizada: devuelve valores repartidos por igual entre 0 y 1.
class NoiseLayer extends RefCounted:
	var noise: FastNoiseLite = FastNoiseLite.new()
	var mean: float = 0.0
	var slope: float = 1.0

	func _init(world_seed: int, name: String, settings: Dictionary, scale: float) -> void:
		noise.seed = hash("%d/%s" % [world_seed, name])
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 1.0 / (float(settings.get("period", 3000.0)) * scale)
		noise.fractal_type = FastNoiseLite.FRACTAL_FBM
		noise.fractal_octaves = int(settings.get("octaves", 3))
		noise.fractal_gain = float(settings.get("gain", 0.45))
		mean = float(settings.get("mean", 0.0))
		# 1.702 hace que la curva logística imite a la distribución normal del ruido.
		slope = 1.702 / maxf(float(settings.get("deviation", 0.25)), 0.001)

	func raw(x: float, z: float) -> float:
		return noise.get_noise_2d(x, z)

	func uniform(x: float, z: float) -> float:
		return 1.0 / (1.0 + exp((mean - noise.get_noise_2d(x, z)) * slope))


## `scale_multiplier` encoge o agranda los biomas respecto al JSON (la isla usa uno pequeño).
func setup(new_database: BiomeDatabase, new_seed: int, scale_multiplier: float = 1.0) -> void:
	database = new_database
	world_seed = new_seed
	var world: Dictionary = database.world
	var scale: float = float(world.get("scale", 1.0)) * scale_multiplier
	blend_sharpness = float(world.get("blend_sharpness", blend_sharpness))
	sea_threshold = float(world.get("sea_threshold", sea_threshold))
	_warp_strength = float(world.get("warp_strength", 0.0)) * scale
	_altitude_cooling = float(world.get("altitude_cooling", 0.0))
	_coast_width = maxf(float(world.get("coast_width", 0.2)), 0.001)
	var distances: Array = world.get("cataclysm_distance", [2500.0, 4000.0])
	cataclysm_distance = Vector2(distances[0], distances[1])

	var layers: Dictionary = world.get("layers", {})
	_temperature = _layer(layers, "temperature", scale)
	_humidity = _layer(layers, "humidity", scale)
	_elevation = _layer(layers, "elevation", scale)
	_continentality = _layer(layers, "continentality", scale)
	_ruggedness = _layer(layers, "ruggedness", scale)
	_cataclysm = _layer(layers, "cataclysm", scale)
	_warp_x = NoiseLayer.new(world_seed, "warp_x", layers.get("warp", {}), scale)
	_warp_z = NoiseLayer.new(world_seed, "warp_z", layers.get("warp", {}), scale)
	_flatten_biomes()


func classify(x: float, z: float) -> BiomeSample:
	var sample: BiomeSample = climate(x, z)
	mix(sample, blend_sharpness)
	return sample


## Rellena los biomas y pesos de `sample` (los 4 más fuertes) a partir de su clima.
func mix(sample: BiomeSample, sharpness: float) -> void:
	_pick_strongest(sample, all_weights(sample, sharpness))


## Peso de cada bioma para un clima, en el orden de `database.biomes`. Suman 1. Con menos
## `sharpness` la mezcla es más ancha. Es lo mejor para la altura: sin recortar a 4 biomas
## no hay cambios bruscos donde se juntan muchos.
func all_weights(sample: BiomeSample, sharpness: float) -> PackedFloat32Array:
	# Distancia del clima a cada bioma normal.
	var count: int = _base.size()
	var scores: PackedFloat32Array = PackedFloat32Array()
	scores.resize(database.biomes.size())
	var distances: PackedFloat32Array = PackedFloat32Array()
	distances.resize(count)
	var nearest: float = INF
	for i: int in count:
		var o: int = i * AXES
		var dt: float = (sample.temperature - _centers[o]) * _inverse_half[o]
		var dh: float = (sample.humidity - _centers[o + 1]) * _inverse_half[o + 1]
		var de: float = (sample.elevation - _centers[o + 2]) * _inverse_half[o + 2]
		var dc: float = (sample.continentality - _centers[o + 3]) * _inverse_half[o + 3]
		var dr: float = (sample.ruggedness - _centers[o + 4]) * _inverse_half[o + 4]
		var d: float = sqrt(dt * dt + dh * dh + de * de + dc * dc + dr * dr) - _bias[i]
		distances[i] = d
		nearest = minf(nearest, d)
	var total: float = 0.0
	for i: int in count:
		var w: float = exp((nearest - distances[i]) * sharpness * 4.0)
		scores[_base[i]] = w
		total += w
	for i: int in count:
		scores[_base[i]] /= total

	_open_cataclysms(sample, scores)
	return scores


## Atajo cuando solo interesa el bioma dominante.
func biome_at(x: float, z: float) -> BiomeData:
	return database.biomes[classify(x, z).dominant]


## Mezcla una propiedad numérica de BiomeData (p. ej. &"cold_rate") según los pesos del punto.
func blend_float(sample: BiomeSample, property: StringName) -> float:
	var result: float = 0.0
	for i: int in sample.indices.size():
		result += float(database.biomes[sample.indices[i]].get(property)) * sample.weights[i]
	return result


## Igual que `blend_float`, para colores.
func blend_color(sample: BiomeSample, property: StringName) -> Color:
	var result: Color = Color(0.0, 0.0, 0.0, 0.0)
	for i: int in sample.indices.size():
		result += (database.biomes[sample.indices[i]].get(property) as Color) * sample.weights[i]
	return result


## Punto en tierra más cercano a `from` donde domina `id` (espiral). Vector2.INF si no hay.
func find_nearest(id: StringName, from: Vector2 = Vector2.ZERO, max_radius: float = 12000.0, step: float = 120.0) -> Vector2:
	var target: int = database.index_of(id)
	if target < 0:
		return Vector2.INF
	var radius: float = 0.0
	while radius <= max_radius:
		var points: int = maxi(1, int(TAU * radius / step))
		for i: int in points:
			var p: Vector2 = from + Vector2.from_angle(TAU * float(i) / float(points)) * radius
			var sample: BiomeSample = classify(p.x, p.y)
			if sample.dominant == target and not sample.is_ocean and sample.weights[0] > 0.6:
				return p
		radius += step
	return Vector2.INF


## Clima de un punto, sin decidir todavía el bioma. `land` (0-1) impone la continentalidad
## cuando la forma de la costa la decide otro sistema, como en la isla.
func climate(x: float, z: float, land: float = -1.0) -> BiomeSample:
	var sample: BiomeSample = BiomeSample.new()
	# Deformar las coordenadas evita fronteras demasiado redondas.
	var wx: float = x + _warp_x.raw(x, z) * _warp_strength
	var wz: float = z + _warp_z.raw(x, z) * _warp_strength
	if land < 0.0:
		land = _continentality.uniform(wx, wz)
	sample.continentality = land
	sample.is_ocean = land < sea_threshold
	# Cerca del mar el terreno baja: las cumbres quedan tierra adentro.
	var inland: float = smoothstep(sea_threshold - 0.05, sea_threshold + _coast_width, land)
	sample.elevation = _elevation.uniform(wx, wz) * inland
	sample.temperature = clampf(_temperature.uniform(wx, wz) - _altitude_cooling * maxf(sample.elevation - 0.5, 0.0), 0.0, 1.0)
	sample.humidity = _humidity.uniform(wx, wz)
	sample.ruggedness = _ruggedness.uniform(wx, wz)
	# El principio de la partida queda a salvo del endgame.
	var far: float = smoothstep(cataclysm_distance.x, cataclysm_distance.y, sqrt(x * x + z * z))
	sample.cataclysm = _cataclysm.uniform(wx, wz) * far
	return sample


func _open_cataclysms(sample: BiomeSample, scores: PackedFloat32Array) -> void:
	var taken: float = 0.0
	for k: int in _zones.size():
		var bounds: Vector2 = _zone_ranges[k]
		var strength: float = smoothstep(bounds.x, bounds.y, sample.cataclysm)
		if strength <= 0.0:
			continue
		var affinity: float = 0.0
		for parent: int in _zone_frontiers[k]:
			affinity += scores[parent]
		scores[_zones[k]] = strength * smoothstep(0.15, 0.6, affinity)
		taken += scores[_zones[k]]
	if taken <= 0.0:
		return
	var shrink: float = 1.0 / maxf(taken, 1.0)
	for zone: int in _zones:
		scores[zone] *= shrink
	var left: float = 1.0 - minf(taken, 1.0)
	for i: int in _base:
		scores[i] *= left


## Se queda con los 4 más fuertes. Restar el quinto evita saltos cuando un bioma entra o sale.
func _pick_strongest(sample: BiomeSample, scores: PackedFloat32Array) -> void:
	var top: PackedInt32Array = PackedInt32Array()
	var values: PackedFloat32Array = PackedFloat32Array()
	for i: int in scores.size():
		var s: float = scores[i]
		if s <= 0.0:
			continue
		var at: int = values.size()
		while at > 0 and values[at - 1] < s:
			at -= 1
		if at > MAX_BLEND:
			continue
		values.insert(at, s)
		top.insert(at, i)
		if values.size() > MAX_BLEND + 1:
			values.resize(MAX_BLEND + 1)
			top.resize(MAX_BLEND + 1)
	sample.indices.clear()
	sample.weights.clear()
	sample.dominant = top[0]
	var cut: float = values[MAX_BLEND] if values.size() > MAX_BLEND else 0.0
	var total: float = 0.0
	for i: int in mini(values.size(), MAX_BLEND):
		total += values[i] - cut
	if total <= 0.000001:
		sample.indices = PackedInt32Array([top[0]])
		sample.weights = PackedFloat32Array([1.0])
		return
	for i: int in mini(values.size(), MAX_BLEND):
		sample.indices.append(top[i])
		sample.weights.append((values[i] - cut) / total)


func _layer(layers: Dictionary, name: String, scale: float) -> NoiseLayer:
	return NoiseLayer.new(world_seed, name, layers.get(name, {}), scale)


func _flatten_biomes() -> void:
	_base.clear()
	_centers.clear()
	_inverse_half.clear()
	_bias.clear()
	_zones.clear()
	_zone_ranges.clear()
	_zone_frontiers.clear()
	for i: int in database.biomes.size():
		var biome: BiomeData = database.biomes[i]
		if biome.is_cataclysm():
			var parents: PackedInt32Array = PackedInt32Array()
			for parent: StringName in biome.frontier_biomes:
				if database.index_of(parent) >= 0:
					parents.append(database.index_of(parent))
			_zones.append(i)
			_zone_ranges.append(biome.cataclysm_range)
			_zone_frontiers.append(parents)
			continue
		_base.append(i)
		_bias.append(biome.selection_bias)
		for r: Vector2 in [biome.temperature_range, biome.humidity_range, biome.elevation_range, biome.continentality_range, biome.ruggedness_range]:
			_centers.append((r.x + r.y) * 0.5)
			_inverse_half.append(2.0 / maxf(r.y - r.x, 0.02))
