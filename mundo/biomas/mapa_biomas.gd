class_name MapaBiomas
extends RefCounted
## Decide qué bioma y qué altura hay en cada punto de una isla, a partir de una semilla.
## Cuanto más lejos del centro, más peligrosos los biomas (estilo Valheim).
## Solo hace cuentas: no crea nodos, así que sirve para el terreno, el minimapa y las pruebas.

const CARPETA := "res://mundo/biomas/datos/"
const NIVEL_AGUA := 0.0
const FONDO_MAR := -14.0
## Alrededor del inicio siempre hay pradera llana para la primera base.
const RADIO_INICIO := 45.0
const ALTURA_INICIO := 4.0
## Anchura de la mezcla entre biomas: más alto = fronteras más suaves.
## Las alturas se mezclan mucho más que los colores, para que no salgan paredes.
const MEZCLA_COLOR := 0.3
const MEZCLA_ALTURA := 1.7

var semilla: int
## Radio de la isla en metros.
var radio: float
var biomas: Array[DatosBioma] = []

var _costa := FastNoiseLite.new()
var _deforma_x := FastNoiseLite.new()
var _deforma_z := FastNoiseLite.new()
var _detalle := FastNoiseLite.new()
var _crestas := FastNoiseLite.new()
var _manchas: Array[FastNoiseLite] = []
var _colinas: Array[FastNoiseLite] = []


func _init(semilla_mundo: int = 1, radio_isla: float = 1000.0) -> void:
	semilla = semilla_mundo
	radio = radio_isla
	_cargar_biomas()
	_ruido(_costa, "costa", 1.0 / 620.0, 4)
	_ruido(_deforma_x, "deforma_x", 1.0 / 340.0, 3)
	_ruido(_deforma_z, "deforma_z", 1.0 / 340.0, 3)
	_ruido(_detalle, "detalle", 1.0 / 14.0, 2)
	_ruido(_crestas, "crestas", 1.0 / 230.0, 4)
	_crestas.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	for b in biomas:
		var m := FastNoiseLite.new()
		_ruido(m, "mancha_" + b.id, 1.0 / 360.0, 1)
		_manchas.append(m)
		var c := FastNoiseLite.new()
		_ruido(c, "colinas_" + b.id, 1.0 / b.tamano_colinas, 3)
		_colinas.append(c)


func _cargar_biomas() -> void:
	for archivo in ResourceLoader.list_directory(CARPETA):
		if archivo.ends_with(".tres"):
			var b := load(CARPETA + archivo) as DatosBioma
			if b:
				biomas.append(b)
	# Orden fijo, del más cercano al más lejano.
	biomas.sort_custom(func(a: DatosBioma, b: DatosBioma) -> bool:
		return a.id < b.id if is_equal_approx(a.distancia_min, b.distancia_min) else a.distancia_min < b.distancia_min)


## Cada ruido saca su semilla de la del mundo y de su nombre: añadir un bioma
## nuevo no cambia los ruidos de los demás.
func _ruido(r: FastNoiseLite, nombre: String, frecuencia: float, octavas: int) -> void:
	r.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	r.seed = hash("%d/%s" % [semilla, nombre]) & 0x7fffffff
	r.frequency = frecuencia
	r.fractal_octaves = octavas


## 0 en el centro, 1 en la costa, más de 1 en el mar. La costa sale irregular.
func distancia(x: float, z: float) -> float:
	var r := Vector2(x, z).length() / radio
	# El último sumando garantiza mar en el borde del mapa.
	return r + _costa.get_noise_2d(x, z) * 0.55 + smoothstep(1.05, 1.22, r) * 0.5


func es_tierra(x: float, z: float) -> bool:
	return altura(x, z) > NIVEL_AGUA


## Cuánto pesa cada bioma en un punto (mismo orden que `biomas`, suman 1).
## En medio de un bioma uno vale 1; en las fronteras se reparten.
func pesos(x: float, z: float, mezcla: float = MEZCLA_COLOR) -> PackedFloat32Array:
	# Deformar las coordenadas rompe los anillos perfectos.
	var dx := x + _deforma_x.get_noise_2d(x, z) * 230.0
	var dz := z + _deforma_z.get_noise_2d(x, z) * 230.0
	var d := Vector2(dx, dz).length() / radio
	var puntos := PackedFloat32Array()
	puntos.resize(biomas.size())
	var mejor := -INF
	for i in biomas.size():
		var b := biomas[i]
		# Margen positivo dentro de su zona; fuera baja rápido.
		var margen := minf(d - b.distancia_min, b.distancia_max - d)
		var p := clampf(margen * 7.0, -6.0, 1.0) + b.preferencia + _manchas[i].get_noise_2d(dx, dz) * 1.5
		puntos[i] = p
		mejor = maxf(mejor, p)
	# El inicio siempre es del primer bioma.
	var inicio := 1.0 - smoothstep(RADIO_INICIO, RADIO_INICIO * 2.5, Vector2(x, z).length())
	var total := 0.0
	for i in puntos.size():
		puntos[i] = maxf(0.0, puntos[i] - mejor + mezcla)
		total += puntos[i]
	for i in puntos.size():
		puntos[i] = lerpf(puntos[i] / total, 1.0 if i == 0 else 0.0, inicio)
	return puntos


## El bioma que manda en un punto (null en el mar).
func bioma_en(x: float, z: float) -> DatosBioma:
	if distancia(x, z) > 1.0:
		return null
	var p := pesos(x, z)
	var mejor := 0
	for i in p.size():
		if p[i] > p[mejor]:
			mejor = i
	return biomas[mejor]


## Altura del terreno en metros; por debajo de NIVEL_AGUA está sumergido.
func altura(x: float, z: float) -> float:
	var d := distancia(x, z)
	if d > 1.25:
		return FONDO_MAR
	var p := pesos(x, z, MEZCLA_ALTURA)
	var h := 0.0
	for i in p.size():
		if p[i] <= 0.0:
			continue
		var b := biomas[i]
		var local := b.altura_base + _colinas[i].get_noise_2d(x, z) * b.altura_colinas
		if b.altura_crestas > 0.0:
			local += maxf(0.0, _crestas.get_noise_2d(x, z) * 0.5 + 0.5) * b.altura_crestas
		h += local * p[i]
	h += _detalle.get_noise_2d(x, z) * 0.35
	# Claro llano del inicio.
	var centro := Vector2(x, z).length()
	h = lerpf(ALTURA_INICIO, h, smoothstep(RADIO_INICIO * 0.6, RADIO_INICIO * 2.0, centro))
	# Playa: baja poco a poco hasta el fondo del mar.
	return lerpf(h, FONDO_MAR, smoothstep(0.86, 1.2, d))


## Color del suelo con los biomas mezclados.
func color_suelo(x: float, z: float) -> Color:
	var p := pesos(x, z)
	var c := Color(0, 0, 0)
	for i in p.size():
		c += biomas[i].color_suelo * p[i]
	# Manchas claras y oscuras, para que el suelo no se vea plano.
	c *= 1.0 + _detalle.get_noise_2d(x, z) * 0.16 + _colinas[0].get_noise_2d(x * 2.0, z * 2.0) * 0.18
	c.a = 1.0
	return c
