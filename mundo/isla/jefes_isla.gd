class_name JefesIsla
extends Node3D
## Un jefe por bioma (menos el tier 0 y los especiales). Provisionales: son los enemigos de
## siempre, más grandes y fuertes. Están junto a una ruina del lado lejano de su bioma y no reaparecen
## al matarlos.

const CREAR := 90.0
const QUITAR := 130.0
## Un jefe con dificultad 1,0. El tier y la dificultad lo multiplican.
const VIDA := 350.0
const DANO := 16.0
const TAMANO := 1.7
## Cuánto hay que adentrarse en el bioma para encontrarlos: 0 = el borde por el que se llega desde
## la pradera, 1 = el borde de fuera (o la costa).
const LEJOS := 0.6
## Hacia dónde se busca primero.
const IDEAL := 0.8

var mapa: MapaBiomas
var jugador: Node3D
var dificultad: Dificultad

## bioma -> Vector3 donde espera. Se buscan todos en otro hilo al empezar (el mapa los enseña).
var _sitios := {}
var _mutex := Mutex.new()
## bioma -> Enemigo
var _vivos := {}
## El último que cayó: de él sale la esencia que absorbe el jugador.
var ultimo: Enemigo
var _tarea := -1
var _parar := false
var _t := 0.0


func _exit_tree() -> void:
	_parar = true
	if _tarea >= 0:
		WorkerThreadPool.wait_for_task_completion(_tarea)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.4
	if _tarea >= 0 and WorkerThreadPool.is_task_completed(_tarea):
		WorkerThreadPool.wait_for_task_completion(_tarea)
		_tarea = -1
	var p := jugador.global_position
	var datos := BiomasIsla.datos()
	var faltan := false
	for b in datos.size():
		if not dificultad.tiene_jefe(datos[b]):
			continue
		var e: Enemigo = _vivos.get(b)
		if e and e.marioneta and not e.muerto and e.sin_noticias > 3.0:
			Red.reclamar(id_de(b))
			if e.sin_noticias > 12.0:
				e.queue_free()
				_vivos.erase(b)
			continue
		if e and e.muerto:
			if e.tiempo_estado > 8.0:
				e.queue_free()
				_vivos.erase(b)
			continue
		if dificultad.jefes.has(String(datos[b].id)):
			if e:
				e.queue_free()
				_vivos.erase(b)
			continue
		var sitio: Variant = sitio_de(b)
		if sitio == null:
			faltan = true
			continue
		var d := p.distance_to(sitio)
		if e and d > QUITAR and p.distance_to(e.global_position) > QUITAR:
			Red.soltar(id_de(b))
			e.queue_free()
			_vivos.erase(b)
		elif e == null and d < CREAR and Red.puedo_crear(id_de(b)):
			_crear(b, sitio)
	if faltan and _tarea < 0:
		_tarea = WorkerThreadPool.add_task(_buscar_todos)


func _buscar_todos() -> void:
	var datos := BiomasIsla.datos()
	for b in datos.size():
		if _parar:
			return
		if dificultad.tiene_jefe(datos[b]) and sitio_de(b) == null:
			buscar(b)
	# De paso, las ruinas que falten: así el mapa las enseña todas.
	var n := ceili(mapa.radio / MapaBiomas.CELDA_RUINAS)
	for x in range(-n, n):
		for z in range(-n, n):
			if _parar:
				return
			mapa.sitio_en(Vector2i(x, z))


## Dónde espera el jefe de un bioma, o null si aún no se ha buscado.
func sitio_de(b: int) -> Variant:
	_mutex.lock()
	var s: Variant = _sitios.get(b)
	_mutex.unlock()
	return s


## Junto a una ruina de su bioma, siempre más allá de LEJOS; si no hay, en un llano.
## Solo cuentas: puede correr en otro hilo.
func buscar(b: int) -> Vector3:
	var centro := mapa.anillos.centro_de(b)
	var rumbo := centro.angle()
	var tramo := tramo_de(b, rumbo)
	var ideal := Vector2.from_angle(rumbo) * lerpf(tramo.x, tramo.y, IDEAL)
	var mejor := Vector2.INF
	var mejor_d := 560.0 * mapa.radio / Anillos.RADIO_MEDIANO
	var celda := Vector2i((ideal / MapaBiomas.CELDA_RUINAS).floor())
	var vuelta := ceili(mejor_d / MapaBiomas.CELDA_RUINAS)
	for x in range(-vuelta, vuelta + 1):
		for z in range(-vuelta, vuelta + 1):
			var s := mapa.sitio_en(celda + Vector2i(x, z))
			if s == null or s.bioma != b or s.pos.distance_to(ideal) >= mejor_d:
				continue
			for k in 8:
				var p := s.pos + Vector2.from_angle(s.giro + TAU * k / 8.0) * (s.radio + 9.0)
				if _vale(p, b) and lejania(p, b) > LEJOS:
					mejor = p
					mejor_d = s.pos.distance_to(ideal)
					break
	var r := 0.0
	while mejor == Vector2.INF and r < mapa.radio * 0.6:
		for k in 16:
			var p := ideal + Vector2.from_angle(TAU * k / 16.0) * r
			if _vale(p, b) and lejania(p, b) > LEJOS:
				mejor = p
				break
		r += 25.0
	if mejor == Vector2.INF:
		mejor = ideal
	var sitio := Vector3(mejor.x, maxf(mapa.altura(mejor.x, mejor.y), 0.0) + 0.1, mejor.y)
	_mutex.lock()
	_sitios[b] = sitio
	_mutex.unlock()
	return sitio


## A qué distancia del centro de la isla empieza y acaba el anillo de un bioma yendo en un rumbo.
## Se mide el anillo entero, no solo el trozo del bioma: si no, junto a una frontera el tramo sería
## muy corto y el jefe podría quedar al lado de la pradera.
func tramo_de(b: int, rumbo: float) -> Vector2:
	var dir := Vector2.from_angle(rumbo)
	var datos := BiomasIsla.datos()
	var sale := Vector2(-1.0, -1.0)
	var paso := mapa.radio / 100.0
	for i in range(1, 121):
		var p := dir * paso * i
		if mapa.distancia(p.x, p.y) > 0.97:
			continue  # una bahía: puede haber más tierra detrás
		var w := mapa.anillos.pesos(p.x, p.y, 30.0)
		var suyo := 0.0
		var especial := 0.0
		for k in datos.size():
			if datos[k].special:
				especial += w[k]
			elif datos[k].tier == datos[b].tier:
				suyo += w[k]
		if suyo > 0.5 and sale.x < 0.0:
			sale.x = paso * i
		# Una zona especial en el borde de fuera también ocupa sitio del anillo.
		if sale.x >= 0.0 and suyo + especial > 0.5:
			sale.y = paso * i
	return sale


## Cuánto se ha adentrado un punto en el anillo de su bioma alejándose de la pradera, de 0 a 1.
func lejania(p: Vector2, b: int) -> float:
	var t := tramo_de(b, p.angle())
	return (p.length() - t.x) / (t.y - t.x) if t.y > t.x else 0.0


func _vale(p: Vector2, b: int) -> bool:
	if mapa.pesos(p.x, p.y)[b] < 0.95 or mapa.en_ruina(p.x, p.y, 1.1):
		return false
	var h := mapa.altura(p.x, p.y)
	if h < 0.5:
		return false
	for d: Vector2 in [Vector2(5, 0), Vector2(-5, 0), Vector2(0, 5), Vector2(0, -5)]:
		if absf(mapa.altura(p.x + d.x, p.y + d.y) - h) > 2.5:
			return false
	return true


static func id_de(b: int) -> Vector3i:
	return Vector3i(Red.X_JEFE, b, 0)


func enemigo_de(b: int) -> Enemigo:
	var e = _vivos.get(b)
	return e if is_instance_valid(e) else null


func crear_marioneta(b: int, donde: Vector3) -> Enemigo:
	if b < 0 or b >= mapa.biomas.size() or jugador.global_position.distance_to(donde) > QUITAR \
	or dificultad.jefes.has(String(BiomasIsla.datos()[b].id)):
		return null
	_crear(b, donde, true)
	return enemigo_de(b)


## Ha caído lejos o a manos de otro: también cuenta para mí.
func muerto_fuera(b: int) -> void:
	var e := enemigo_de(b)
	if e and not e.muerto:
		e.marioneta = true
		e._morir()
	elif b >= 0 and b < mapa.biomas.size():
		ultimo = null
		dificultad.derrotar(BiomasIsla.datos()[b])


func _crear(b: int, sitio: Vector3, marioneta := false) -> void:
	var ficha := mapa.biomas[b]
	if ficha.enemigos.is_empty():
		return
	var e := ficha.enemigos[0].instantiate() as Enemigo
	hacer_jefe(e, BiomasIsla.datos()[b].short_name)
	e.id_red = id_de(b)
	e.marioneta = marioneta
	e.position = sitio
	e.bioma = BiomasIsla.datos()[b]
	e.derrotado.connect(func() -> void:
		ultimo = e
		dificultad.derrotar(e.bioma))
	add_child(e)
	_vivos[b] = e


## Convierte a un enemigo normal en jefe. Antes de añadirlo a la escena.
static func hacer_jefe(e: Enemigo, nombre: String) -> void:
	e.nombre_enemigo = "JEFE · %s" % nombre
	e.es_jefe = true
	e.escala *= TAMANO
	e.escala_modelo *= TAMANO
	e.vida_max = VIDA
	e.dano = DANO
	e.aguante = 90.0
	e.rango_vision = 20.0
	e.rango_olvidar = 45.0
	e.rango_ataque *= 1.5
	e.radio_golpe *= 1.5
	e.probabilidad_imparable = 0.25
	e.color_ojos = Color(1.0, 0.75, 0.1)
	e.color = e.color.lerp(Color(0.45, 0.08, 0.08), 0.6)
	e.tiempo_reaparecer = 1.0e6


## Tras cargar una partida: los jefes se vuelven a crear según lo guardado.
func reiniciar() -> void:
	for b: int in _vivos:
		if is_instance_valid(_vivos[b]):
			(_vivos[b] as Node).queue_free()
	_vivos.clear()
