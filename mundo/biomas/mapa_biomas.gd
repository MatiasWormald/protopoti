class_name MapaBiomas
extends RefCounted
## Decide qué bioma y qué altura hay en cada punto de una isla, a partir de una semilla.
## En el centro está la pradera inicial; alrededor, los biomas de biomes/biomes_config.json en
## anillos por tier (ver Anillos).
##
## Los pesos se calculan una vez cada PASO metros, por bloques y solo donde hacen falta; entre
## medias se interpola. Así, tener muchos biomas no encarece el terreno ni la hierba.
## No crea nodos y se puede usar desde varios hilos a la vez.

const INICIAL := "res://mundo/biomas/datos/pradera.tres"
const NIVEL_AGUA := 0.0
const FONDO_MAR := -14.0
## Alrededor del inicio siempre hay pradera llana para la primera base.
const RADIO_INICIO := 45.0
const ALTURA_INICIO := 4.0
## Metros a cada lado de una frontera en los que se mezclan dos biomas.
## Las alturas se mezclan mucho más que los colores, para que no salgan paredes.
const MEZCLA_COLOR := 14.0
const MEZCLA_ALTURA := 95.0
## Fondo de los lagos hondos y de los que se vadean, en metros.
const FONDO_LAGO := -7.0
const FONDO_VADO := -0.8

## Cráter donde despierta el jugador, a un paseo de la fogata del inicio.
const CRATER := Vector2(0.0, 30.0)
const CRATER_FONDO := 3.0
const CRATER_BORDE := 11.0
const CRATER_FIN := 17.0
const CRATER_HONDO := 2.6
const CRATER_LABIO := 0.9
const COLOR_QUEMADO := Color(0.17, 0.135, 0.115)

const PASO := 8.0
const CELDAS := 16
const NODOS := CELDAS + 1
const DE_ALTURA := 9
const DE_COLOR := 10
## Altura de cada terraza, en metros.
const ESCALON := 5.0

## Como mucho una ruina por celda de este lado, en metros.
const CELDA_RUINAS := 256.0
## Los modelos están a escala humana real y el personaje mide 2,5 m.
const ESCALA_RUINAS := 1.4
## Metros en los que el llano de la ruina se une con el terreno.
const BORDE_RUINA := 18.0
const PAZ_RUINAS := 150.0

var semilla: int
## Radio de la isla en metros.
var radio: float
## El primero es el inicial; el resto va en el orden del JSON.
var biomas: Array[DatosBioma] = []

## Las partidas empezadas antes de que hubiera cráter siguen sin él. Se fija al crear la isla.
var con_crater := true
var anillos: Anillos
var _mezcla_altura := MEZCLA_ALTURA
var _costa := FastNoiseLite.new()
var _detalle := FastNoiseLite.new()
var _crestas := FastNoiseLite.new()
var _lomas := FastNoiseLite.new()
var _lomas_cortas := FastNoiseLite.new()
var _rampas := FastNoiseLite.new()
var _dunas := FastNoiseLite.new()
## Vector2i -> Sitio, o null si esa celda no tiene ruina. Solo se toca con el mutex.
var _sitios := {}
## Vector2i -> ruinas que tocan ese bloque. Solo se toca con el mutex.
var _ruinas_de := {}
## Vector2i -> Bloque. Solo se toca con el mutex.
var _bloques := {}
var _mutex := Mutex.new()


class Bloque extends RefCounted:
	## Por nodo: altura base, lomas, crestas, parte de lomas cortas, terrazas, dunas, pozos,
	## lago vadeable y lago hondo.
	var alturas := PackedFloat32Array()
	## Por nodo: color del suelo, color de la roca y los 4 tipos de superficie.
	var colores := PackedFloat32Array()
	## Por nodo: un peso por bioma.
	var pesos := PackedFloat32Array()


## Una ruina de la isla. Sale de la semilla: siempre es la misma.
class Sitio extends RefCounted:
	var celda: Vector2i
	var pos: Vector2
	var altura := 0.0
	var radio := 0.0
	var giro := 0.0
	var bioma := 0
	var ruina: Dictionary
	## Vacío si no guarda ninguno.
	var vestigio: Dictionary


func _init(semilla_mundo: int = 1, radio_isla: float = 2000.0) -> void:
	semilla = semilla_mundo
	radio = radio_isla
	biomas.append(load(INICIAL) as DatosBioma)
	biomas.append_array(BiomasIsla.fichas())
	anillos = Anillos.new(semilla, radio, BiomasIsla.datos(), BiomasIsla.base_de_datos().world)
	var escala := radio / Anillos.RADIO_MEDIANO
	_mezcla_altura = MEZCLA_ALTURA * clampf(escala, 0.7, 1.2)
	_ruido(_costa, "costa", 1.0 / (900.0 * escala), 4)
	_ruido(_detalle, "detalle", 1.0 / 14.0, 2)
	_ruido(_lomas, "lomas", 1.0 / 130.0, 3)
	_ruido(_lomas_cortas, "lomas_cortas", 1.0 / 55.0, 2)
	_ruido(_rampas, "rampas", 1.0 / 70.0, 1)
	_ruido(_dunas, "dunas", 1.0 / 60.0, 1)
	_ruido(_crestas, "crestas", 1.0 / 230.0, 4)
	_crestas.fractal_type = FastNoiseLite.FRACTAL_RIDGED


## Cada ruido saca su semilla de la del mundo y de su nombre: añadir uno nuevo no cambia los demás.
func _ruido(r: FastNoiseLite, nombre: String, frecuencia: float, octavas: int) -> void:
	r.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	r.seed = hash("%d/%s" % [semilla, nombre]) & 0x7fffffff
	r.frequency = frecuencia
	r.fractal_octaves = octavas


## 0 en el centro, 1 en la costa, más de 1 en el mar. La costa sale irregular.
func distancia(x: float, z: float) -> float:
	var r := Vector2(x, z).length() / radio
	# La costa solo se mete en el anillo exterior: los de dentro siempre son tierra firme.
	# El último sumando garantiza mar en el borde del mapa.
	return r + _costa.get_noise_2d(x, z) * 0.55 * smoothstep(0.45, 0.85, r) + smoothstep(1.05, 1.22, r) * 0.5


func es_tierra(x: float, z: float) -> bool:
	return altura(x, z) > NIVEL_AGUA


## Cuánto pesa cada bioma en un punto (mismo orden que `biomas`, suman 1).
## En medio de un bioma uno vale 1; en las fronteras se reparten.
func pesos(x: float, z: float) -> PackedFloat32Array:
	var gx := roundi(x / PASO)
	var gz := roundi(z / PASO)
	var c := Vector2i(floori(float(gx) / CELDAS), floori(float(gz) / CELDAS))
	var desde := ((gz - c.y * CELDAS) * NODOS + gx - c.x * CELDAS) * biomas.size()
	return _bloque(c).pesos.slice(desde, desde + biomas.size())


## Para BiomeHazardController: [biomas con peso en el punto, sus pesos].
func clima_en(x: float, z: float) -> Array:
	var todos := BiomasIsla.datos()
	var lista: Array[BiomeData] = []
	var cuanto := PackedFloat32Array()
	var p := pesos(x, z)
	for i in p.size():
		if p[i] > 0.0:
			lista.append(todos[i])
			cuanto.append(p[i])
	return [lista, cuanto]


## Biomas que aparecen dentro de un rectángulo, para no recorrer todos los demás.
func presentes_en(zona: Rect2) -> PackedInt32Array:
	var maximos := PackedFloat32Array()
	maximos.resize(biomas.size())
	for iz in 5:
		for ix in 5:
			var p := pesos(zona.position.x + zona.size.x * ix / 4.0, zona.position.y + zona.size.y * iz / 4.0)
			for i in p.size():
				maximos[i] = maxf(maximos[i], p[i])
	var lista := PackedInt32Array()
	for i in maximos.size():
		if maximos[i] > 0.0:
			lista.append(i)
	return lista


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
	var h := _altura_natural(x, z)
	for s: Sitio in _ruinas_cerca(x, z):
		var d := Vector2(x - s.pos.x, z - s.pos.y).length()
		if d < s.radio + BORDE_RUINA:
			h = lerpf(s.altura, h, smoothstep(s.radio * 0.92, s.radio + BORDE_RUINA, d))
	return h


## ¿Agua tan honda que no se puede cruzar a pie?
func es_hondo(x: float, z: float) -> bool:
	return (distancia(x, z) > 0.8 or anillos.lago_en(x, z).y > 0.2) and altura(x, z) < -1.4


## ¿Hay una ruina en ese punto? `margen` agranda o encoge su radio.
func en_ruina(x: float, z: float, margen: float = 1.0) -> bool:
	for s: Sitio in _ruinas_cerca(x, z):
		if Vector2(x - s.pos.x, z - s.pos.y).length() < s.radio * margen:
			return true
	return false


func _ruinas_cerca(x: float, z: float) -> Array:
	var lado := PASO * CELDAS
	var c := Vector2i(floori(x / lado), floori(z / lado))
	_mutex.lock()
	var guardada: Variant = _ruinas_de.get(c)
	_mutex.unlock()
	if guardada == null:
		# La lista se publica ya completa y no se vuelve a tocar: otros hilos la leen a la vez.
		var lista := []
		var zona := Rect2(Vector2(c) * lado, Vector2(lado, lado)).grow(42.0)
		var desde := Vector2i((zona.position / CELDA_RUINAS).floor())
		var hasta := Vector2i((zona.end / CELDA_RUINAS).floor())
		for cz in range(desde.y, hasta.y + 1):
			for cx in range(desde.x, hasta.x + 1):
				var s := sitio_en(Vector2i(cx, cz))
				if s and zona.has_point(s.pos):
					lista.append(s)
		_mutex.lock()
		_ruinas_de[c] = lista
		_mutex.unlock()
		return lista
	return guardada


## Ruinas cuyo centro cae dentro de un rectángulo.
func ruinas_en(zona: Rect2) -> Array:
	var centro := zona.get_center()
	return _ruinas_cerca(centro.x, centro.y).filter(func(s: Sitio) -> bool: return zona.has_point(s.pos))


## Las ruinas calculadas hasta ahora (JefesIsla las busca todas al empezar).
func ruinas_conocidas() -> Array[Sitio]:
	var lista: Array[Sitio] = []
	_mutex.lock()
	for c: Vector2i in _sitios:
		if _sitios[c]:
			lista.append(_sitios[c])
	_mutex.unlock()
	return lista


## ¿Ya se sabe si esa celda tiene ruina? Averiguarlo puede tardar: mejor en otro hilo.
func sitio_listo(celda: Vector2i) -> bool:
	_mutex.lock()
	var esta := _sitios.has(celda)
	_mutex.unlock()
	return esta


## La ruina de una celda, o null.
func sitio_en(celda: Vector2i) -> Sitio:
	_mutex.lock()
	var esta := _sitios.has(celda)
	var s: Sitio = _sitios.get(celda)
	_mutex.unlock()
	if not esta:
		s = _buscar_sitio(celda)
		_mutex.lock()
		_sitios[celda] = s
		_mutex.unlock()
	return s


func _buscar_sitio(celda: Vector2i) -> Sitio:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/ruina/%d/%d" % [semilla, celda.x, celda.y])
	var tirada := rng.randf()
	var mejor: Sitio = null
	var menos_desnivel := 11.0
	for intento in 5:
		var p := (Vector2(celda) + Vector2(rng.randf_range(0.16, 0.84), rng.randf_range(0.16, 0.84))) * CELDA_RUINAS
		var giro := rng.randf() * TAU
		var cual := rng.randi()
		var premio := rng.randf()
		if p.length() < PAZ_RUINAS or distancia(p.x, p.y) > 0.92:
			continue
		var w := pesos(p.x, p.y)
		var b := 0
		for i in w.size():
			if w[i] > w[b]:
				b = i
		var ficha := biomas[b]
		if ficha.ruinas.is_empty() or w[b] < 0.8 or tirada > pow(CELDA_RUINAS / ficha.separacion_ruinas, 2.0) * 1.5:
			continue
		var ruina: Dictionary = ficha.ruinas[cual % ficha.ruinas.size()]
		var radio: float = ruina["radio"] * ESCALA_RUINAS
		var centro := _altura_natural(p.x, p.y)
		var bajo := centro
		var alto := centro
		var suma := centro
		for i in 8:
			var q := p + Vector2.from_angle(TAU * i / 8.0) * radio
			var h := _altura_natural(q.x, q.y)
			bajo = minf(bajo, h)
			alto = maxf(alto, h)
			suma += h
		# En marismas y salares la propia ruina levanta el suelo por encima del agua.
		if centro < -0.3 or bajo < -1.0 or alto - bajo >= menos_desnivel:
			continue
		menos_desnivel = alto - bajo
		mejor = Sitio.new()
		mejor.celda = celda
		mejor.pos = p
		mejor.altura = maxf(suma / 9.0, 0.9)
		mejor.radio = radio
		mejor.giro = giro
		mejor.bioma = b
		mejor.ruina = ruina
		mejor.vestigio = ficha.vestigios[cual / 7 % ficha.vestigios.size()] if premio < ficha.probabilidad_vestigio and not ficha.vestigios.is_empty() else {}
	return mejor


func _altura_natural(x: float, z: float) -> float:
	var d := distancia(x, z)
	if d > 1.25:
		return FONDO_MAR
	var gx := floori(x / PASO)
	var gz := floori(z / PASO)
	var c := Vector2i(floori(float(gx) / CELDAS), floori(float(gz) / CELDAS))
	var a := _bloque(c).alturas
	var fx := x / PASO - gx
	var fz := z / PASO - gz
	var k := ((gz - c.y * CELDAS) * NODOS + gx - c.x * CELDAS) * DE_ALTURA
	var m := k + NODOS * DE_ALTURA
	var n := DE_ALTURA
	var w00 := (1.0 - fx) * (1.0 - fz)
	var w10 := fx * (1.0 - fz)
	var w01 := (1.0 - fx) * fz
	var w11 := fx * fz
	var h := a[k] * w00 + a[k + n] * w10 + a[m] * w01 + a[m + n] * w11
	var lomas := a[k + 1] * w00 + a[k + n + 1] * w10 + a[m + 1] * w01 + a[m + n + 1] * w11
	var crestas := a[k + 2] * w00 + a[k + n + 2] * w10 + a[m + 2] * w01 + a[m + n + 2] * w11
	var cortas := a[k + 3] * w00 + a[k + n + 3] * w10 + a[m + 3] * w01 + a[m + n + 3] * w11
	var terrazas := a[k + 4] * w00 + a[k + n + 4] * w10 + a[m + 4] * w01 + a[m + n + 4] * w11
	var dunas := a[k + 5] * w00 + a[k + n + 5] * w10 + a[m + 5] * w01 + a[m + n + 5] * w11
	var pozos := a[k + 6] * w00 + a[k + n + 6] * w10 + a[m + 6] * w01 + a[m + n + 6] * w11
	var vado := a[k + 7] * w00 + a[k + n + 7] * w10 + a[m + 7] * w01 + a[m + n + 7] * w11
	var hondo := a[k + 8] * w00 + a[k + n + 8] * w10 + a[m + 8] * w01 + a[m + n + 8] * w11
	return _relieve(x, z, d, h, lomas, crestas, cortas, terrazas, dunas, pozos, vado, hondo)


## Lo mismo que `altura`, sin ruinas y sin guardar bloques: para dibujar el mapa entero sin
## llenar la memoria. `b` es un Bloque de usar y tirar (ver bloque_suelto).
func altura_suelta(x: float, z: float, b: Bloque) -> float:
	var d := distancia(x, z)
	if d > 1.25:
		return FONDO_MAR
	b.alturas.fill(0.0)
	_nodo_altura(b, 0, x, z)
	var a := b.alturas
	return _relieve(x, z, d, a[0], a[1], a[2], a[3], a[4], a[5], a[6], a[7], a[8])


static func bloque_suelto() -> Bloque:
	var b := Bloque.new()
	b.alturas.resize(DE_ALTURA)
	return b


func _relieve(x: float, z: float, d: float, h: float, lomas: float, crestas: float, cortas: float,
		terrazas: float, dunas: float, pozos: float, vado: float, hondo: float) -> float:
	h += lerpf(_lomas.get_noise_2d(x, z), _lomas_cortas.get_noise_2d(x, z), cortas) * lomas
	if crestas > 0.05:
		h += maxf(0.0, _crestas.get_noise_2d(x, z) * 0.5 + 0.5) * crestas
	if dunas > 0.05:
		# Crestas largas, estiradas en la dirección del viento.
		h += (1.0 - absf(_dunas.get_noise_2d(x * 0.45 + z * 0.2, z * 1.3 - x * 0.5)) * 2.2) * dunas
	if pozos > 0.05:
		h -= smoothstep(0.3, 0.7, _lomas_cortas.get_noise_2d(x + 900.0, z)) * pozos
	if terrazas > 0.02:
		# Donde el ruido de rampas es bajo la ladera queda entera: por ahí se sube.
		h = lerpf(h, _escalonar(h), terrazas * smoothstep(-0.15, 0.2, _rampas.get_noise_2d(x, z)))
	h += _detalle.get_noise_2d(x, z) * 0.35
	if vado > 0.0:
		# Agua por la rodilla con islas repartidas.
		h = lerpf(h, FONDO_VADO + smoothstep(0.12, 0.42, _lomas.get_noise_2d(x * 1.2 + 700.0, z * 1.2)) * 4.5, vado)
	if hondo > 0.0:
		h = lerpf(h, FONDO_LAGO, hondo)
	# Claro llano del inicio.
	var centro := Vector2(x, z).length()
	h = lerpf(ALTURA_INICIO, h, smoothstep(RADIO_INICIO * 0.6, RADIO_INICIO * 2.0, centro))
	h = _excavar_crater(x, z, h)
	# Playa: baja poco a poco hasta el fondo del mar.
	return lerpf(h, FONDO_MAR, smoothstep(0.86, 1.2, d))


## Fondo llano, pared por la que se sube andando y un labio de tierra levantada alrededor.
func _excavar_crater(x: float, z: float, h: float) -> float:
	var d := distancia_crater(x, z)
	if d >= CRATER_FIN:
		return h
	var fondo := ALTURA_INICIO - CRATER_HONDO
	if d < CRATER_BORDE:
		return lerpf(fondo, h + CRATER_LABIO, smoothstep(CRATER_FONDO, CRATER_BORDE, d))
	return h + CRATER_LABIO * (1.0 - smoothstep(CRATER_BORDE, CRATER_FIN, d))


## Metros hasta el centro del cráter (INF si esta isla no lo tiene).
func distancia_crater(x: float, z: float) -> float:
	return Vector2(x, z).distance_to(CRATER) if con_crater else INF


## Rellanos con un talud corto entre uno y otro.
static func _escalonar(h: float) -> float:
	var t := h / ESCALON
	var piso := floorf(t)
	return (piso + smoothstep(0.62, 1.0, t - piso)) * ESCALON


## Lo que pinta el shader en un punto: [color del suelo, color de la roca, pesos de superficie].
func suelo_en(x: float, z: float) -> Array[Color]:
	var gx := floori(x / PASO)
	var gz := floori(z / PASO)
	var c := Vector2i(floori(float(gx) / CELDAS), floori(float(gz) / CELDAS))
	var a := _bloque(c).colores
	var fx := x / PASO - gx
	var fz := z / PASO - gz
	var k := ((gz - c.y * CELDAS) * NODOS + gx - c.x * CELDAS) * DE_COLOR
	var suelo := _mezclar_color(a, k, fx, fz)
	# Manchas claras y oscuras, para que el suelo no se vea plano.
	suelo *= 1.0 + _detalle.get_noise_2d(x, z) * 0.16 + _lomas.get_noise_2d(x * 2.0, z * 2.0) * 0.18
	suelo.a = 1.0
	var m := k + NODOS * DE_COLOR
	var tipos := Color()
	for i in 4:
		tipos[i] = lerpf(lerpf(a[k + 6 + i], a[k + DE_COLOR + 6 + i], fx), lerpf(a[m + 6 + i], a[m + DE_COLOR + 6 + i], fx), fz)
	var roca := _mezclar_color(a, k + 3, fx, fz)
	var d := distancia_crater(x, z)
	if d < CRATER_FIN + 4.0:
		# Tierra quemada, con el borde irregular.
		var quemado := 1.0 - smoothstep(CRATER_BORDE - 1.0, CRATER_FIN + 1.0, d + _detalle.get_noise_2d(x * 2.0, z * 2.0) * 5.0)
		suelo = suelo.lerp(COLOR_QUEMADO * (1.0 + _detalle.get_noise_2d(z * 3.0, x * 3.0) * 0.5), quemado)
		suelo.a = 1.0
		roca = roca.lerp(COLOR_QUEMADO, quemado)
		tipos = tipos.lerp(Color(0, 0, 0, 1), quemado * 0.8)
	return [suelo, roca, tipos]


static func _mezclar_color(a: PackedFloat32Array, k: int, fx: float, fz: float) -> Color:
	var m := k + NODOS * DE_COLOR
	var n := DE_COLOR
	var arriba := Color(a[k], a[k + 1], a[k + 2]).lerp(Color(a[k + n], a[k + n + 1], a[k + n + 2]), fx)
	var abajo := Color(a[m], a[m + 1], a[m + 2]).lerp(Color(a[m + n], a[m + n + 1], a[m + n + 2]), fx)
	return arriba.lerp(abajo, fz)


func _bloque(c: Vector2i) -> Bloque:
	_mutex.lock()
	var b: Bloque = _bloques.get(c)
	_mutex.unlock()
	if b == null:
		# Si dos hilos lo piden a la vez se calcula dos veces, pero sale idéntico.
		b = _calcular_bloque(c)
		_mutex.lock()
		_bloques[c] = b
		_mutex.unlock()
	return b


func _calcular_bloque(c: Vector2i) -> Bloque:
	var b := Bloque.new()
	var n := biomas.size()
	b.alturas.resize(NODOS * NODOS * DE_ALTURA)
	b.colores.resize(NODOS * NODOS * DE_COLOR)
	b.pesos.resize(NODOS * NODOS * n)
	var i := 0
	for iz in NODOS:
		for ix in NODOS:
			var x := (c.x * CELDAS + ix) * PASO
			var z := (c.y * CELDAS + iz) * PASO
			_nodo_altura(b, i, x, z)
			var todos := anillos.pesos(x, z, MEZCLA_COLOR)
			for k in n:
				if todos[k] > 0.0:
					_sumar_color(b, i, k, todos[k])
			i += 1
	return b


func _nodo_altura(b: Bloque, i: int, x: float, z: float) -> void:
	var todos := anillos.pesos(x, z, _mezcla_altura)
	for k in biomas.size():
		if todos[k] > 0.0:
			_sumar_altura(b, i, biomas[k], todos[k])
	# Las montañas pierden altura hacia la costa, para no acabar en una pared al mar.
	var d := clampf(distancia(x, z), 0.0, 1.0)
	var costa := lerpf(1.0, 0.3, smoothstep(0.65, 1.0, d))
	var base := b.alturas[i * DE_ALTURA]
	b.alturas[i * DE_ALTURA] = minf(base, maxf(base, 8.0) * costa)
	b.alturas[i * DE_ALTURA + 2] *= costa
	var lago := anillos.lago_en(x, z)
	b.alturas[i * DE_ALTURA + 7] = lago.x
	b.alturas[i * DE_ALTURA + 8] = lago.y


func _sumar_altura(b: Bloque, nodo: int, ficha: DatosBioma, peso: float) -> void:
	var k := nodo * DE_ALTURA
	b.alturas[k] += ficha.altura_base * peso
	b.alturas[k + 1] += ficha.altura_colinas * peso
	b.alturas[k + 2] += ficha.altura_crestas * peso
	b.alturas[k + 4] += ficha.terrazas * peso
	b.alturas[k + 5] += ficha.dunas * peso
	b.alturas[k + 6] += ficha.pozos * peso
	b.alturas[k + 3] += clampf((130.0 - ficha.tamano_colinas) / 75.0, 0.0, 1.0) * peso


func _sumar_color(b: Bloque, nodo: int, indice: int, peso: float) -> void:
	b.pesos[nodo * biomas.size() + indice] += peso
	var suelo := biomas[indice].color_suelo
	var roca := biomas[indice].color_roca
	var k := nodo * DE_COLOR
	b.colores[k] += suelo.r * peso
	b.colores[k + 1] += suelo.g * peso
	b.colores[k + 2] += suelo.b * peso
	b.colores[k + 3] += roca.r * peso
	b.colores[k + 4] += roca.g * peso
	b.colores[k + 5] += roca.b * peso
	b.colores[k + 6 + biomas[indice].superficie] += peso
