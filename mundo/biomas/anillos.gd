class_name Anillos
extends RefCounted
## Reparte los biomas de la isla en anillos, uno por tier: el tier 0 en el centro y los demás
## hacia fuera. Dentro de cada anillo el orden es al azar (sale de la semilla), y las zonas
## especiales son manchas a caballo entre dos anillos.
##
## Los tiers están en biomes/biomes_config.json (`world.tiers` y `world.specials`), y cada bioma
## dice el suyo con `tier` y `special`. Para añadir un tier 3 basta con una línea más en `tiers`.

## Cuánto ondulan los bordes: entre anillos (parte del radio) y entre biomas vecinos (radianes).
const ONDA_ANILLO := 0.09
const ONDA_SECTOR := 0.28
const ONDA_ESPECIAL := 160.0
const ONDA_LAGO := 110.0
## Los metros de este archivo y del JSON son para una isla de este radio.
const RADIO_MEDIANO := 2000.0


class Anillo extends RefCounted:
	var tier := 0
	var desde := 0.0
	var hasta := 0.0
	## Índices de los biomas, en el orden en que rodean la isla.
	var biomas := PackedInt32Array()
	## Ángulo donde empieza cada uno; el último cierra la vuelta.
	var cortes := PackedFloat32Array()


class Mancha extends RefCounted:
	var bioma := 0
	var pos := Vector2.ZERO
	var radio := 0.0
	## Solo en lagos: hondo (no se cruza) o vadeable con islas.
	var hondo := false


var anillos: Array[Anillo] = []
var especiales: Array[Mancha] = []
var lagos: Array[Mancha] = []

var _radio := 1.0
## Tamaño de la isla respecto a la mediana: las manchas y las ondas crecen con ella.
var _escala := 1.0
var _total := 0
var _ruido := FastNoiseLite.new()


## `biomas` en el mismo orden que MapaBiomas.biomas.
func _init(semilla: int, radio: float, biomas: Array[BiomeData], mundo: Dictionary) -> void:
	_radio = radio
	_escala = radio / RADIO_MEDIANO
	_total = biomas.size()
	_ruido.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ruido.seed = hash("%d/anillos" % semilla) & 0x7fffffff
	_ruido.frequency = 1.0 / (420.0 * _escala)
	_ruido.fractal_octaves = 3
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/orden" % semilla)

	var desde := 0.0
	for t: Dictionary in mundo["tiers"]:
		var a := Anillo.new()
		a.tier = int(t["tier"])
		a.desde = desde
		a.hasta = float(t["ring_end"])
		desde = a.hasta
		for i in biomas.size():
			if biomas[i].tier == a.tier and not biomas[i].special:
				a.biomas.append(i)
		_barajar(a.biomas, rng)
		_cortar(a, rng)
		if not a.biomas.is_empty():
			anillos.append(a)

	var ajuste: Dictionary = mundo["specials"]
	var lista := PackedInt32Array()
	for i in biomas.size():
		if biomas[i].special:
			lista.append(i)
	_barajar(lista, rng)
	var giro := rng.randf() * TAU
	for k in lista.size():
		var m := Mancha.new()
		m.bioma = lista[k]
		m.radio = float(ajuste["radius"]) * _escala
		var borde := _borde_de(int(ajuste["after_tier"]))
		# Repartidas alrededor de la isla, para que no se junten.
		var angulo := giro + TAU * k / lista.size() + rng.randf_range(-0.3, 0.3)
		m.pos = Vector2.from_angle(angulo) * borde * _radio
		especiales.append(m)

	for i in biomas.size():
		if biomas[i].lake_radius > 0.0:
			var m := Mancha.new()
			m.bioma = i
			m.radio = biomas[i].lake_radius * _escala
			m.hondo = biomas[i].lake_deep
			m.pos = centro_de(i)
			lagos.append(m)


static func _barajar(lista: PackedInt32Array, rng: RandomNumberGenerator) -> void:
	for i in range(lista.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t := lista[i]
		lista[i] = lista[j]
		lista[j] = t


## Sectores casi iguales: así todos los biomas salen siempre y con un tamaño parecido.
static func _cortar(a: Anillo, rng: RandomNumberGenerator) -> void:
	var anchos := PackedFloat32Array()
	var suma := 0.0
	for i in a.biomas.size():
		anchos.append(rng.randf_range(0.8, 1.2))
		suma += anchos[i]
	a.cortes.append(rng.randf() * TAU)
	for w in anchos:
		a.cortes.append(a.cortes[-1] + w / suma * TAU)


func _borde_de(tier: int) -> float:
	for a in anillos:
		if a.tier == tier:
			return a.hasta
	return 0.5


## Más o menos el centro de un bioma.
func centro_de(bioma: int) -> Vector2:
	for m in especiales:
		if m.bioma == bioma:
			return m.pos
	for a in anillos:
		var i := a.biomas.find(bioma)
		if i < 0:
			continue
		if a.desde == 0.0:
			return Vector2.ZERO
		var r := (a.desde + minf(a.hasta, 0.95)) * 0.5 * _radio
		var angulo := (a.cortes[i] + a.cortes[i + 1]) * 0.5
		var p := Vector2.from_angle(angulo) * r
		# El borde está ondulado: se corrige para acabar en el centro de verdad.
		for paso in 6:
			var fallo := angle_difference(_angulo(p.x, p.y), angulo)
			p = p.rotated(fallo * 0.8)
		return p
	return Vector2.ZERO


func _angulo(x: float, z: float) -> float:
	return atan2(z, x) + _ruido.get_noise_2d(x + 5000.0, z) * ONDA_SECTOR


## Peso de cada bioma en un punto; suman 1. `ancho` = metros a cada lado de una frontera en los
## que se mezclan los dos vecinos.
func pesos(x: float, z: float, ancho: float) -> PackedFloat32Array:
	var sale := PackedFloat32Array()
	sale.resize(_total)
	var r := Vector2(x, z).length()
	var e := r / _radio + _ruido.get_noise_2d(x, z) * ONDA_ANILLO * smoothstep(0.05, 0.2, r / _radio)
	var w := ancho / _radio
	var angulo := _angulo(x, z)
	for i in anillos.size():
		var a := anillos[i]
		var parte := 1.0
		if i > 0:
			parte *= smoothstep(a.desde - w, a.desde + w, e)
		if i < anillos.size() - 1:
			parte *= 1.0 - smoothstep(a.hasta - w, a.hasta + w, e)
		if parte > 0.0:
			_repartir(a, angulo, r, ancho, parte, sale)
	for m in especiales:
		var d := Vector2(x, z).distance_to(m.pos) + _ruido.get_noise_2d(z, x) * ONDA_ESPECIAL * _escala
		var s := 1.0 - smoothstep(m.radio - ancho, m.radio + ancho, d)
		if s > 0.0:
			for i in _total:
				sale[i] *= 1.0 - s
			sale[m.bioma] += s
	return sale


func _repartir(a: Anillo, angulo: float, r: float, ancho: float, parte: float, sale: PackedFloat32Array) -> void:
	var n := a.biomas.size()
	if n == 1:
		sale[a.biomas[0]] += parte
		return
	var t := a.cortes[0] + fposmod(angulo - a.cortes[0], TAU)
	var i := 0
	while i < n - 1 and t >= a.cortes[i + 1]:
		i += 1
	# Metros hasta la frontera más cercana y quién está al otro lado.
	var antes := (t - a.cortes[i]) * r
	var despues := (a.cortes[i + 1] - t) * r
	var vecino := a.biomas[posmod(i - 1, n)] if antes < despues else a.biomas[(i + 1) % n]
	var cede := 0.5 * (1.0 - smoothstep(0.0, ancho, minf(antes, despues)))
	sale[a.biomas[i]] += parte * (1.0 - cede)
	sale[vecino] += parte * cede


## Cuánto hay de lago en un punto, de 0 a 1: (vadeable, hondo).
func lago_en(x: float, z: float) -> Vector2:
	var sale := Vector2.ZERO
	for m in lagos:
		var d := Vector2(x, z).distance_to(m.pos)
		if d > m.radio + ONDA_LAGO * _escala:
			continue
		var cuanto := 1.0 - smoothstep(m.radio * 0.72, m.radio, d + _ruido.get_noise_2d(x * 3.0, z * 3.0) * ONDA_LAGO * _escala)
		if m.hondo:
			sale.y = maxf(sale.y, cuanto)
		else:
			sale.x = maxf(sale.x, cuanto)
	return sale
