class_name RuinasIsla
extends Node3D
## Pone las ruinas que calcula MapaBiomas: las crea al acercarse y las quita al alejarse, de una
## en una para que no se note. También lleva la cuenta de los vestigios encontrados.

signal vestigio_hallado(texto: String)

const CADA := 0.3
## Metros de más antes de quitar una ruina, para que no parpadee en el límite.
const MARGEN := 60.0
const VER_VESTIGIO := 90.0

## Vestigios que enseñan recetas: al encontrarlos ya se ven, aunque falten los materiales.
const ENSENA := {
	"tundra_artica": ["arpon_thule", "lanza_polar", "arco_tendon", "cuchillo_pana", "tambor_cauyaq"],
	"glaciar_ceniza": ["arpon_thule", "lanza_polar", "arco_tendon", "cuchillo_pana", "tambor_cauyaq"],
}
## Lo que se lleva uno al encontrar un vestigio de los demás biomas.
const REGALO := {"silex": 3, "resina": 2}

var mapa: MapaBiomas
var jugador: Node3D
var terreno: TerrenoTrozos
## "x,z" de la celda -> nombre del vestigio. Se guarda en la partida.
var recogidos := {}

## Vector2i -> nodo
var _puestas := {}
var _t := 0.0
var _tarea := -1


func _exit_tree() -> void:
	if _tarea >= 0:
		WorkerThreadPool.wait_for_task_completion(_tarea)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = CADA if not terreno.cargando_mundo else 0.0
	var p := Vector2(jugador.global_position.x, jugador.global_position.z)
	var alcance := terreno.radio_vista * TerrenoTrozos.LADO
	for c: Vector2i in _puestas.keys():
		if mapa.sitio_en(c).pos.distance_to(p) > alcance + MARGEN:
			(_puestas[c] as Node).queue_free()
			_puestas.erase(c)
	var celda := Vector2i((p / MapaBiomas.CELDA_RUINAS).floor())
	var lejos := ceili(alcance / MapaBiomas.CELDA_RUINAS)
	var faltan: Array[Vector2i] = []
	var mejor: MapaBiomas.Sitio = null
	var mejor_d := alcance
	for x in range(celda.x - lejos, celda.x + lejos + 1):
		for z in range(celda.y - lejos, celda.y + lejos + 1):
			var c := Vector2i(x, z)
			if _puestas.has(c):
				continue
			if not mapa.sitio_listo(c):
				faltan.append(c)
				continue
			var s := mapa.sitio_en(c)
			if s and s.pos.distance_to(p) < mejor_d:
				mejor_d = s.pos.distance_to(p)
				mejor = s
	if mejor:
		_poner(mejor)
	# Las celdas nuevas se miran en otro hilo, de la más cercana a la más lejana.
	if _tarea >= 0 and WorkerThreadPool.is_task_completed(_tarea):
		WorkerThreadPool.wait_for_task_completion(_tarea)
		_tarea = -1
	if _tarea < 0 and not faltan.is_empty():
		faltan.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.distance_squared_to(celda) < b.distance_squared_to(celda))
		_tarea = WorkerThreadPool.add_task(_buscar.bind(faltan))


## Dibuja una ruina y un vestigio delante de la cámara mientras la pantalla de carga tapa todo.
## Así la tarjeta gráfica prepara sus materiales y no hay tirón al ver la primera de verdad.
func calentar(camara: Camera3D) -> Node3D:
	var muestra := Node3D.new()
	add_child(muestra)
	muestra.global_position = camara.global_position - camara.global_basis.z * 14.0
	for id: String in ["glaciar_ceniza", "manglar_estuario"]:
		for ficha in mapa.biomas:
			if ficha.id != id or ficha.ruinas.is_empty() or ficha.vestigios.is_empty():
				continue
			var ruina := (ficha.ruinas[0]["escena"] as PackedScene).instantiate() as Node3D
			for cuerpo in ruina.find_children("*", "StaticBody3D", true, false):
				cuerpo.free()
			muestra.add_child(ruina)
			var v := Vestigio.new()
			v.nombre = ficha.vestigios[0]["nombre"]
			v.escena = ficha.vestigios[0]["escena"]
			muestra.add_child(v)
	return muestra


func _buscar(celdas: Array[Vector2i]) -> void:
	for c in celdas:
		mapa.sitio_en(c)


func _poner(s: MapaBiomas.Sitio) -> void:
	var ruina := (s.ruina["escena"] as PackedScene).instantiate() as Node3D
	ruina.name = "%s_%d_%d" % [s.ruina["nombre"], s.celda.x, s.celda.y]
	ruina.transform = Transform3D(Basis(Vector3.UP, s.giro).scaled(Vector3.ONE * MapaBiomas.ESCALA_RUINAS), Vector3(s.pos.x, s.altura, s.pos.y))
	add_child(ruina)
	_puestas[s.celda] = ruina
	if not s.vestigio.is_empty() and not recogidos.has(_clave(s.celda)):
		var v := Vestigio.new()
		v.name = "Vestigio"
		v.nombre = s.vestigio["nombre"]
		v.escena = s.vestigio["escena"]
		v.alcance = VER_VESTIGIO
		v.recogido.connect(_al_recoger.bind(s))
		ruina.add_child(v)
		v.position = s.ruina["altar"]


## Lo ha encontrado otro jugador: vale para todos.
func recoger_fuera(celda: Vector2i) -> void:
	var s := mapa.sitio_en(celda)
	if s == null or s.vestigio.is_empty() or recogidos.has(_clave(celda)):
		return
	if _puestas.has(celda):
		var v := (_puestas[celda] as Node).get_node_or_null("Vestigio")
		if v:
			v.queue_free()
	_al_recoger(s, true)


func _al_recoger(s: MapaBiomas.Sitio, de_fuera := false) -> void:
	if not de_fuera:
		Red.vestigio_cogido(s.celda)
	var nombre: String = s.vestigio["nombre"]
	var nuevo := not nombre in recogidos.values()
	recogidos[_clave(s.celda)] = nombre
	var dato := BiomasIsla.datos()[s.bioma]
	var texto := "%s (%s)" % [Vestigio.titulo(nombre), dato.culture]
	if nuevo:
		texto = "Vestigio: %s  ·  %d de %d" % [texto, encontrados(), Vestigio.TITULOS.size()]
	if nuevo and ENSENA.has(String(dato.id)):
		for archivo: String in ENSENA[String(dato.id)]:
			var receta := load(Catalogo.CARPETA_RECETAS + archivo + ".tres") as DatosReceta
			if receta:
				for id in receta.ingredientes:
					jugador.conocidos[id] = true
		texto += "\nHas aprendido recetas nuevas: míralas en el banco"
	else:
		for id: String in REGALO:
			jugador.dar(id, REGALO[id])
	vestigio_hallado.emit(texto)


## Cuántos vestigios distintos se han encontrado.
func encontrados() -> int:
	var distintos := {}
	for n: String in recogidos.values():
		distintos[n] = true
	return distintos.size()


func capturar() -> Dictionary:
	return recogidos.duplicate()


func restaurar(datos: Dictionary) -> void:
	recogidos = datos.duplicate()
	# Se vuelven a poner, ya con o sin su vestigio.
	for c: Vector2i in _puestas:
		(_puestas[c] as Node).queue_free()
	_puestas.clear()


static func _clave(c: Vector2i) -> String:
	return "%d,%d" % [c.x, c.y]
