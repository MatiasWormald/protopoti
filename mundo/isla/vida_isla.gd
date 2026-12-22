class_name VidaIsla
extends Node3D
## Llena la isla de árboles, rocas, objetos sueltos y enemigos gastando poco:
##  - Cada trozo dibuja su vegetación en lotes (MultiMesh) con una sola malla por tipo y un
##    único material. Los trozos lejanos usan mallas mínimas.
##  - Solo lo que está cerca del jugador es un nodo de verdad (se tala, choca, se recoge).
##    Al acercarte se cambia la copia del lote por el nodo, y al alejarte al revés.
##  - Los enemigos se crean cerca y se borran lejos, con un máximo a la vez.
## Todo sale de la semilla: el mismo trozo siempre tiene lo mismo.

const RADIO_RECURSOS := 22.0
const RADIO_SUELTOS := 36.0
const RADIO_ENEMIGOS := 78.0
const RADIO_BORRAR_ENEMIGOS := 95.0
const MAX_ENEMIGOS := 10
const MAX_ANIMALES := 7
## Junto al inicio tampoco hay animales, para que no estorben a la primera base.
const PAZ_ANIMALES := 24.0
const FOCA := preload("res://animales/foca.tscn")
const CREAR_POR_PASO := 5
const CADA := 0.1
const VARIANTES := 3
const SUELTOS: Array[String] = ["rama", "piedra", "setas"]
const SEPARACION := {"pino": 2.1, "roble": 2.6, "seco": 2.2, "roca": 2.5, "arbusto": 1.5}
const REBROTE_SUELTOS := 300.0
const VOLVER_ENEMIGOS := 600.0
## Sin árboles junto al inicio (sitio para la primera base) ni enemigos cerca.
const CLARO := 20.0
const PAZ := 75.0
## El terreno lejano es más basto: las plantas se hunden un poco para que no floten.
const HUNDIR: Array[float] = [0.0, 0.1, 0.4, 0.9]

var mapa: MapaBiomas
var jugador: Node3D

var _bosquecillos := FastNoiseLite.new()
## Vector2i -> {elementos, enemigos, lotes}
var _trozos := {}
## id (Vector3i: trozo y número) -> nodo que ahora mismo existe
var _activos := {}
var _enemigos := {}
## id -> segundo en que vuelve a salir. Es lo único de la isla que se guarda en la partida.
var agotados := {}
var derrotados := {}
var _t := 0.0
var _t_botin := 0.0

static var _mallas := {}
static var _formas := {}
static var _tintados := {}


func preparar() -> void:
	_bosquecillos.seed = hash("%d/bosquecillos" % mapa.semilla) & 0x7fffffff
	_bosquecillos.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_bosquecillos.frequency = 1.0 / 48.0
	_bosquecillos.fractal_octaves = 2
	# Las mallas se crean una sola vez y las comparten todos los trozos.
	for tipo: String in SEPARACION:
		for v in range(-1, VARIANTES):
			_malla(tipo, v)


static func _ahora() -> float:
	return Time.get_ticks_msec() / 1000.0


## variante -1 = versión mínima para ver de lejos.
static func _malla(tipo: String, variante: int) -> Mesh:
	var clave := "%s%d" % [tipo, variante]
	if not _mallas.has(clave):
		var m: Mesh
		var lejos := variante < 0
		match tipo:
			"pino":
				m = MallasNaturaleza.pino_lejano() if lejos else MallasNaturaleza.pino(0.85 + variante * 0.2, variante)
			"roble":
				m = MallasNaturaleza.roble_lejano() if lejos else MallasNaturaleza.roble(0.85 + variante * 0.17, variante)
			"seco":
				m = MallasNaturaleza.arbol_seco_lejano() if lejos else MallasNaturaleza.arbol_seco(0.85 + variante * 0.2, variante)
			"roca":
				m = MallasNaturaleza.roca(0.8 + maxi(variante, 0) * 0.3, maxi(variante, 0))
			_:
				m = MallasNaturaleza.arbusto(true, 1)
		_mallas[clave] = m
	return _mallas[clave]


static func _material_tintado(tinte: Color) -> Material:
	if tinte == Color(1, 1, 1):
		return MallasNaturaleza.material()
	if not _tintados.has(tinte):
		var m := MallasNaturaleza.material().duplicate() as StandardMaterial3D
		m.albedo_color = tinte.linear_to_srgb()
		_tintados[tinte] = m
	return _tintados[tinte]


# =========================================================
# QUÉ HAY EN CADA TROZO (solo cuentas: corre en los hilos del terreno)
# =========================================================

func calcular(c: Vector2i, detalle: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/vida/%d/%d" % [mapa.semilla, c.x, c.y])
	var lado := TerrenoTrozos.LADO
	var origen := Vector2(c) * lado
	var elementos: Array[Dictionary] = []
	var enemigos: Array[Dictionary] = []
	var presentes := mapa.presentes_en(Rect2(origen, Vector2(lado, lado)))
	for b in presentes:
		for pob in mapa.biomas[b].poblacion:
			for k in _cuantos(pob.por_trozo, rng):
				var p := origen + Vector2(rng.randf_range(1.0, lado - 1.0), rng.randf_range(1.0, lado - 1.0))
				var tirada := rng.randf()
				var variante := rng.randi() % VARIANTES
				var giro := rng.randf() * TAU
				var grupo := clampf(0.5 + _bosquecillos.get_noise_2d(p.x, p.y) * 2.5, 0.0, 1.0) * 1.5
				if tirada > lerpf(1.0, grupo, pob.agrupado) * mapa.pesos(p.x, p.y)[b]:
					continue
				var h := _sitio(p, pob.tipo)
				if h == -INF or not _cabe(p, pob.tipo, elementos):
					continue
				elementos.append({"tipo": pob.tipo, "variante": variante, "giro": giro, "tinte": pob.tinte,
					"botin": pob.botin, "pos": Vector3(p.x, h - 0.08, p.y), "lote": null, "puesto": 0})
	for b in presentes:
		var bioma := mapa.biomas[b]
		for k in _cuantos(bioma.enemigos_por_trozo, rng):
			var p := origen + Vector2(rng.randf(), rng.randf()) * lado
			var tirada := rng.randf()
			var cual := rng.randi()
			if bioma.enemigos.is_empty() or p.length() < PAZ or tirada > mapa.pesos(p.x, p.y)[b]:
				continue
			var h := _sitio(p, "enemigo")
			if h > 0.0 and _cabe(p, "roca", elementos):
				enemigos.append({"bioma": b, "escena": bioma.enemigos[cual % bioma.enemigos.size()], "pos": Vector3(p.x, h + 0.05, p.y)})
	# Cada ruina tiene un par de guardianes alrededor.
	for s: MapaBiomas.Sitio in mapa.ruinas_en(Rect2(origen, Vector2(lado, lado))):
		var lista := mapa.biomas[s.bioma].enemigos
		for k in 2 if not lista.is_empty() else 0:
			var p := s.pos + Vector2.from_angle(rng.randf() * TAU) * (s.radio + 4.0)
			var h := mapa.altura(p.x, p.y)
			var cual := rng.randi()
			if h > 0.35:
				enemigos.append({"bioma": s.bioma, "escena": lista[cual % lista.size()], "pos": Vector3(p.x, h + 0.05, p.y)})
	# Los animales van al final: así los números de los enemigos ya guardados no cambian.
	for b in presentes:
		var bioma := mapa.biomas[b]
		for k in _cuantos(bioma.animales_por_trozo, rng):
			var p := origen + Vector2(rng.randf(), rng.randf()) * lado
			var tirada := rng.randf()
			var cual := rng.randi()
			if bioma.animales.is_empty() or p.length() < PAZ_ANIMALES or tirada > mapa.pesos(p.x, p.y)[b]:
				continue
			var escena := bioma.animales[cual % bioma.animales.size()]
			var h := _sitio(p, "enemigo")
			if h <= 0.0 or (escena == FOCA and not _orilla(p, h)) or not _cabe(p, "roca", elementos):
				continue
			enemigos.append({"bioma": -1, "escena": escena, "pos": Vector3(p.x, h + 0.05, p.y)})
	return {"elementos": elementos, "enemigos": enemigos, "lotes": _preparar_lotes(elementos, origen, detalle)}


## Tierra baja con agua a menos de 40 m.
func _orilla(p: Vector2, h: float) -> bool:
	if h > 5.0:
		return false
	for i in 8:
		var q := p + Vector2.from_angle(TAU * i / 8.0) * 40.0
		if mapa.altura(q.x, q.y) < -0.2:
			return true
	return false


static func _cuantos(media: float, rng: RandomNumberGenerator) -> int:
	return int(media) + (1 if rng.randf() < fmod(media, 1.0) else 0)


## Altura si el sitio vale para ese tipo, o -INF.
func _sitio(p: Vector2, tipo: String) -> float:
	var d := p.length()
	if d < 7.0 or (d < CLARO and SEPARACION.has(tipo) and tipo != "arbusto"):
		return -INF
	if mapa.en_ruina(p.x, p.y, 1.05) or mapa.distancia_crater(p.x, p.y) < MapaBiomas.CRATER_FIN:
		return -INF
	var h := mapa.altura(p.x, p.y)
	# Los árboles secos también crecen en los charcos del pantano.
	if h < (-0.5 if tipo == "seco" else 0.35):
		return -INF
	var cuesta := maxf(absf(mapa.altura(p.x + 1.0, p.y) - h), absf(mapa.altura(p.x, p.y + 1.0) - h))
	return -INF if cuesta > (0.9 if tipo == "roca" else 0.6) else h


func _cabe(p: Vector2, tipo: String, elementos: Array[Dictionary]) -> bool:
	var mio: float = SEPARACION.get(tipo, 0.8)
	for e in elementos:
		var q: Vector3 = e["pos"]
		var r := (mio + float(SEPARACION.get(e["tipo"], 0.8))) * 0.5
		if absf(q.x - p.x) < r and absf(q.z - p.y) < r:
			return false
	return true


## Un lote por malla, con los datos ya listos para MultiMesh.buffer.
func _preparar_lotes(elementos: Array[Dictionary], origen: Vector2, detalle: int) -> Dictionary:
	var lotes := {}
	for i in elementos.size():
		var e := elementos[i]
		var tipo: String = e["tipo"]
		if tipo in SUELTOS or (detalle >= 2 and tipo == "arbusto") or (detalle >= 3 and tipo == "roca"):
			continue
		var lejos := detalle >= 2 and tipo != "roca"
		var variante: int = -1 if lejos else e["variante"]
		var clave := "%s%d" % [tipo, variante]
		if not lotes.has(clave):
			lotes[clave] = {"tipo": tipo, "variante": variante, "datos": PackedFloat32Array(), "cuales": PackedInt32Array()}
		var esc := 0.85 + float(e["variante"]) * 0.2 if lejos else 1.0
		var pos: Vector3 = e["pos"]
		var co := cos(float(e["giro"])) * esc
		var si := sin(float(e["giro"])) * esc
		var t: Color = e["tinte"]
		var datos: PackedFloat32Array = lotes[clave]["datos"]
		datos.append_array(PackedFloat32Array([
			co, 0.0, si, pos.x - origen.x,
			0.0, esc, 0.0, pos.y - HUNDIR[detalle],
			-si, 0.0, co, pos.z - origen.y,
			t.r, t.g, t.b, 1.0]))
		lotes[clave]["datos"] = datos
		var cuales: PackedInt32Array = lotes[clave]["cuales"]
		cuales.append(i)
		lotes[clave]["cuales"] = cuales
	return lotes


# =========================================================
# DIBUJAR LOS LOTES
# =========================================================

func montar(c: Vector2i, detalle: int, datos: Dictionary, nodo: Node3D) -> void:
	var elementos: Array[Dictionary] = datos["elementos"]
	for clave: String in datos["lotes"]:
		var lote: Dictionary = datos["lotes"][clave]
		var cuales: PackedInt32Array = lote["cuales"]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _malla(lote["tipo"], lote["variante"])
		mm.instance_count = cuales.size()
		mm.buffer = lote["datos"]
		for k in cuales.size():
			var e := elementos[cuales[k]]
			e["lote"] = mm
			e["puesto"] = k
			e["sitio"] = _sitio_en_lote(e, c, detalle)
			var id := Vector3i(c.x, c.y, cuales[k])
			if _activos.has(id) or _sigue_agotado(id):
				_ocultar(e)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		# Solo dan sombra los de alrededor: es lo que más pesa.
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if detalle == 0 \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nodo.add_child(mmi)
	datos.erase("lotes")
	_trozos[c] = datos


## El mismo sitio que calcula _preparar_lotes, para poder esconder una copia y volver a ponerla.
static func _sitio_en_lote(e: Dictionary, c: Vector2i, detalle: int) -> Transform3D:
	var esc := 0.85 + float(e["variante"]) * 0.2 if detalle >= 2 and e["tipo"] != "roca" else 1.0
	var pos: Vector3 = e["pos"]
	return Transform3D(Basis(Vector3.UP, e["giro"]).scaled(Vector3.ONE * esc),
		pos - Vector3(c.x, 0, c.y) * TerrenoTrozos.LADO - Vector3(0, HUNDIR[detalle], 0))


func olvidar(c: Vector2i) -> void:
	_trozos.erase(c)


func _ocultar(e: Dictionary) -> void:
	var mm: MultiMesh = e["lote"]
	if mm:
		mm.set_instance_transform(e["puesto"], Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))


func _mostrar(_c: Vector2i, e: Dictionary) -> void:
	var mm: MultiMesh = e["lote"]
	if mm:
		mm.set_instance_transform(e["puesto"], e["sitio"])


func _sigue_agotado(id: Vector3i) -> bool:
	if not agotados.has(id):
		return false
	if float(agotados[id]) > _ahora():
		return true
	if _trozos.has(Vector2i(id.x, id.y)):
		var elementos: Array[Dictionary] = _trozos[Vector2i(id.x, id.y)]["elementos"]
		if id.z < elementos.size() and Recurso.hay_construccion_cerca(get_tree(), elementos[id.z]["pos"]):
			agotados[id] = _ahora() + 60.0
			return true
	agotados.erase(id)
	return false


# =========================================================
# LO QUE ESTÁ CERCA SE VUELVE REAL
# =========================================================

func _process(delta: float) -> void:
	_t += delta
	if _t < CADA or jugador == null:
		return
	_t = 0.0
	var p := jugador.global_position
	_retirar(p)
	_activar(p)
	_paso_enemigos(p)
	_t_botin += CADA
	if _t_botin >= 2.0:
		_t_botin = 0.0
		_dormir_botin(p)


func _activar(p: Vector3) -> void:
	var centro := TerrenoTrozos.trozo_de(p)
	var cupo := CREAR_POR_PASO
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var c := centro + Vector2i(dx, dz)
			if not _trozos.has(c):
				continue
			var elementos: Array[Dictionary] = _trozos[c]["elementos"]
			for i in elementos.size():
				var e := elementos[i]
				var suelto: bool = e["tipo"] in SUELTOS
				var radio := RADIO_SUELTOS if suelto else RADIO_RECURSOS
				if p.distance_squared_to(e["pos"]) > radio * radio:
					continue
				var id := Vector3i(c.x, c.y, i)
				if _activos.has(id) or (suelto and _sigue_agotado(id)):
					continue
				_crear_nodo(id, e, suelto)
				cupo -= 1
				if cupo <= 0:
					return


func _crear_nodo(id: Vector3i, e: Dictionary, suelto: bool) -> void:
	var pos: Vector3 = e["pos"]
	if suelto:
		var objeto := Recogible.crear(e["tipo"], 1, false)
		objeto.retraso_recoger = 0.0
		objeto.position = pos + Vector3(0, 0.06, 0)
		objeto.rotation.y = e["giro"]
		objeto.set_meta("de_la_isla", true)
		add_child(objeto)
		_activos[id] = objeto
		return
	var r := _crear_recurso(e)
	r.position = pos
	r.rotation.y = e["giro"]
	r.golpeado.connect(func(dano: float) -> void: Red.recurso_golpeado(id, dano))
	r.derribado.connect(func(lejos: Vector3) -> void: Red.recurso_agotado(id, lejos, r.tiempo_reaparecer))
	add_child(r)
	_activos[id] = r
	r.visual.material_override = _material_tintado(e["tinte"])
	if _sigue_agotado(id):
		r.cargar_agotado(float(agotados[id]) - _ahora())
	_ocultar(e)


func _crear_recurso(e: Dictionary) -> Recurso:
	var r := Recurso.new()
	var v: int = e["variante"]
	var tipo: String = e["tipo"]
	var malla := _malla(tipo, v)
	match tipo:
		"roca":
			if not _formas.has(v):
				_formas[v] = malla.create_convex_shape()
			r.configurar("roca", malla, _formas[v], Vector3.ZERO)
			r.vida_max = 60.0 + v * 25.0
			r.botin = {"piedra": [3, 5], "silex": [0, 1]}
			r.herramienta_ideal = "pico"
			r.multiplicador_otra = 0.3
			r.tiempo_reaparecer = 600.0
		"arbusto":
			if not _formas.has("arbusto"):
				var bola := SphereShape3D.new()
				bola.radius = 0.6
				_formas["arbusto"] = bola
				_mallas["arbusto_vacio"] = MallasNaturaleza.arbusto(false, 1)
			r.configurar("arbusto", malla, _formas["arbusto"], Vector3(0, 0.45, 0), _mallas["arbusto_vacio"])
			r.vida_max = 1.0
			r.botin = {"bayas": [2, 4]}
			r.herramienta_ideal = ""
			r.tiempo_reaparecer = 180.0
		_:
			if not _formas.has("tronco"):
				var tronco := CylinderShape3D.new()
				tronco.radius = 0.35
				tronco.height = 3.0
				_formas["tronco"] = tronco
				_mallas["tocon"] = MallasNaturaleza.tocon()
			r.configurar("arbol", malla, _formas["tronco"], Vector3(0, 1.5, 0), _mallas["tocon"])
			r.vida_max = 40.0 + v * 12.0
			r.herramienta_ideal = "hacha"
			match tipo:
				"pino": r.botin = {"madera": [2, 3], "resina": [0, 1]}
				"roble": r.botin = {"madera": [3, 4]}
				_: r.botin = {"madera": [1, 2], "rama": [1, 2]}
	if not (e["botin"] as Dictionary).is_empty():
		r.botin = e["botin"]
	return r


## Lo que quedó lejos vuelve a ser parte del lote.
func _retirar(p: Vector3) -> void:
	for id: Vector3i in _activos.keys():
		# Sin tipo a propósito: puede estar ya liberado (lo recogió el jugador).
		var nodo = _activos[id]
		if not is_instance_valid(nodo):
			agotados[id] = _ahora() + REBROTE_SUELTOS
			_activos.erase(id)
			continue
		var r := nodo as Recurso
		var radio := (RADIO_RECURSOS if r else RADIO_SUELTOS) + 6.0
		if p.distance_squared_to((nodo as Node3D).global_position) < radio * radio:
			continue
		var c := Vector2i(id.x, id.y)
		if r and r.esta_agotado:
			if r.visual.visible:
				continue  # todavía está cayendo
			agotados[id] = _ahora() + r.tiempo_para_reaparecer()
		elif r:
			agotados.erase(id)
			if _trozos.has(c):
				var elementos: Array[Dictionary] = _trozos[c]["elementos"]
				_mostrar(c, elementos[id.z])
		(nodo as Node).queue_free()
		_activos.erase(id)


## El botín que dejaste tirado sigue ahí, pero lejos no gira ni se dibuja.
func _dormir_botin(p: Vector3) -> void:
	for n in get_tree().get_nodes_in_group("recogibles"):
		var r := n as Recogible
		if r and r.flotante:
			var cerca := p.distance_squared_to(r.global_position) < 45.0 * 45.0
			r.visible = cerca
			r.set_process(cerca)


# =========================================================
# ENEMIGOS
# =========================================================

func _paso_enemigos(p: Vector3) -> void:
	for id: Vector3i in _enemigos.keys():
		var e = _enemigos[id]
		if not is_instance_valid(e):
			_enemigos.erase(id)
			continue
		var enemigo := e as Enemigo
		var quitar := p.distance_squared_to(enemigo.global_position) > RADIO_BORRAR_ENEMIGOS * RADIO_BORRAR_ENEMIGOS
		if enemigo.muerto:
			if not derrotados.has(id):
				derrotados[id] = _ahora() + VOLVER_ENEMIGOS
			# Se queda un rato en el suelo y desaparece.
			quitar = enemigo.tiempo_estado > 6.0
		elif enemigo.marioneta and enemigo.sin_noticias > 3.0:
			Red.reclamar(id)
			quitar = quitar or enemigo.sin_noticias > 12.0
		if quitar:
			if not enemigo.muerto:
				Red.soltar(id)
			enemigo.queue_free()
			_enemigos.erase(id)

	var animales := 0
	var mios := 0
	for id: Vector3i in _enemigos:
		if not _enemigos[id].marioneta:
			mios += 1
			animales += int(_enemigos[id] is Animal)
	var caben_enemigos := mios - animales < MAX_ENEMIGOS
	var caben_animales := animales < MAX_ANIMALES
	if not caben_enemigos and not caben_animales:
		return
	var centro := TerrenoTrozos.trozo_de(p)
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var c := centro + Vector2i(dx, dz)
			if not _trozos.has(c):
				continue
			var lista: Array[Dictionary] = _trozos[c]["enemigos"]
			for i in lista.size():
				var id := Vector3i(c.x, c.y, i)
				if _enemigos.has(id) or p.distance_squared_to(lista[i]["pos"]) > RADIO_ENEMIGOS * RADIO_ENEMIGOS:
					continue
				var es_animal := int(lista[i]["bioma"]) < 0
				if not (caben_animales if es_animal else caben_enemigos):
					continue
				if derrotados.has(id):
					if float(derrotados[id]) > _ahora():
						continue
					derrotados.erase(id)
				if not Red.puedo_crear(id):
					continue
				_crear_enemigo(id, lista[i])
				return  # uno por paso: crear varios a la vez da tirones


func _crear_enemigo(id: Vector3i, d: Dictionary, marioneta := false) -> Enemigo:
	var e := (d["escena"] as PackedScene).instantiate() as Enemigo
	e.id_red = id
	e.marioneta = marioneta
	e.position = d["pos"]
	e.rotation.y = float(hash(id) % 628) / 100.0
	# Reaparecer lo decide la isla, no el propio enemigo.
	e.tiempo_reaparecer = 1.0e6
	# A los animales no les afecta la dificultad.
	if int(d["bioma"]) >= 0:
		e.bioma = BiomasIsla.datos()[d["bioma"]]
	add_child(e)
	_enemigos[id] = e
	return e


# =========================================================
# COOPERATIVO (ver red/red.gd)
# =========================================================

func enemigo_de(id: Vector3i) -> Enemigo:
	var e = _enemigos.get(id)
	return e if is_instance_valid(e) else null


func enemigos_propios() -> Array[Vector3i]:
	var lista: Array[Vector3i] = []
	for id: Vector3i in _enemigos:
		var e := enemigo_de(id)
		if e and not e.marioneta and not e.muerto:
			lista.append(id)
	return lista


## Un enemigo que mueve otro jugador ha llegado cerca de mí.
func crear_marioneta(id: Vector3i, donde: Vector3) -> Enemigo:
	var c := Vector2i(id.x, id.y)
	if not _trozos.has(c) or jugador.global_position.distance_to(donde) > RADIO_BORRAR_ENEMIGOS:
		return null
	var lista: Array[Dictionary] = _trozos[c]["enemigos"]
	if id.z < 0 or id.z >= lista.size():
		return null
	var e := _crear_enemigo(id, lista[id.z], true)
	e.global_position = donde
	return e


func enemigo_muerto_fuera(id: Vector3i) -> void:
	derrotados[id] = _ahora() + VOLVER_ENEMIGOS
	var e := enemigo_de(id)
	if e and not e.muerto:
		e.marioneta = true
		e._morir()


func golpear_fuera(id: Vector3i, dano: float) -> void:
	var r = _activos.get(id)
	if is_instance_valid(r) and r is Recurso:
		(r as Recurso).golpe_de_fuera(dano)


func agotar_fuera(id: Vector3i, lejos: Vector3, segundos: float) -> void:
	var r = _activos.get(id)
	if is_instance_valid(r) and r is Recurso:
		(r as Recurso).agotar_de_fuera(lejos)
		return
	agotados[id] = _ahora() + segundos
	var c := Vector2i(id.x, id.y)
	if _trozos.has(c) and id.z >= 0 and id.z < _trozos[c]["elementos"].size():
		_ocultar(_trozos[c]["elementos"][id.z])


# =========================================================
# GUARDADO
# =========================================================

## Lo talado, recogido y derrotado, con los segundos que le faltan para volver.
func capturar() -> Dictionary:
	var faltan := {}
	for id: Vector3i in agotados:
		faltan[_texto(id)] = snappedf(float(agotados[id]) - _ahora(), 0.1)
	# Lo que está cerca lleva su propia cuenta.
	for id: Vector3i in _activos:
		var nodo = _activos[id]
		if not is_instance_valid(nodo) or nodo.is_queued_for_deletion():
			faltan[_texto(id)] = REBROTE_SUELTOS
		elif nodo is Recogible:
			if nodo._recogido:
				faltan[_texto(id)] = REBROTE_SUELTOS
		elif nodo.esta_agotado:
			# Mientras cae todavía no ha empezado a contar.
			var resto: float = nodo.tiempo_para_reaparecer()
			faltan[_texto(id)] = snappedf(resto if resto > 0.0 else nodo.tiempo_reaparecer, 0.1)
		else:
			faltan.erase(_texto(id))
	var vencidos := {}
	for id: Vector3i in derrotados:
		vencidos[_texto(id)] = snappedf(float(derrotados[id]) - _ahora(), 0.1)
	for id: Vector3i in _enemigos:
		if is_instance_valid(_enemigos[id]) and _enemigos[id].muerto and not derrotados.has(id):
			vencidos[_texto(id)] = VOLVER_ENEMIGOS
	for tabla: Dictionary in [faltan, vencidos]:
		for clave: String in tabla.keys():
			if float(tabla[clave]) <= 0.0:
				tabla.erase(clave)
	return {"agotados": faltan, "derrotados": vencidos}


## Deja la isla como en la partida. Sirve al empezar y también con el mundo ya en marcha (F9).
func restaurar(datos: Dictionary) -> void:
	for id: Vector3i in _activos:
		if is_instance_valid(_activos[id]):
			_activos[id].queue_free()
	_activos.clear()
	for id: Vector3i in _enemigos:
		if is_instance_valid(_enemigos[id]):
			_enemigos[id].queue_free()
	_enemigos.clear()
	agotados = _leer_tabla(datos.get("agotados", {}))
	derrotados = _leer_tabla(datos.get("derrotados", {}))
	for c: Vector2i in _trozos:
		var elementos: Array[Dictionary] = _trozos[c]["elementos"]
		for i in elementos.size():
			if agotados.has(Vector3i(c.x, c.y, i)):
				_ocultar(elementos[i])
			else:
				_mostrar(c, elementos[i])


static func _texto(id: Vector3i) -> String:
	return "%d,%d,%d" % [id.x, id.y, id.z]


static func _leer_tabla(tabla: Variant) -> Dictionary:
	var sale := {}
	if tabla is Dictionary:
		for clave in tabla:
			var n := String(clave).split(",")
			if n.size() == 3:
				sale[Vector3i(int(n[0]), int(n[1]), int(n[2]))] = _ahora() + clampf(float(tabla[clave]), 0.0, 3600.0)
	return sale


func contar() -> Dictionary:
	return {"nodos": _activos.size(), "enemigos": _enemigos.size(), "trozos": _trozos.size()}
