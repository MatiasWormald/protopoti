class_name Oleadas
extends Node3D
## Oleadas de enemigos del mundo de prueba (tecla O). Aparecen alrededor del jugador y van a por él.
## El panel para elegirlas es ui/menu_oleadas.gd. Si el jugador cae, se acaban.

## nombre -> [escena, peso]. Más peso = sale más a menudo. Aquí se añaden los enemigos nuevos,
## del más débil al más fuerte (el jefe es el más fuerte de los elegidos). Son rutas y no
## `preload`: el enemigo acaba dependiendo de este archivo y Godot no podría abrir ninguno.
const TIPOS := {
	"Bandido": ["res://enemigos/enemigo_bandido.tscn", 4.0],
	"Acechador": ["res://enemigos/enemigo_acechador.tscn", 3.0],
	"Bruto": ["res://enemigos/enemigo_bruto.tscn", 2.0],
	"Acorazado": ["res://enemigos/enemigo_acorazado.tscn", 1.0],
}
const JEFES: Array[String] = ["Ninguno", "Cada 5", "En todas"]
const MAX_POR_OLEADA := 15
## Si la oleada trae más, los demás esperan a que caiga alguno (así no se nota en el rendimiento).
const MAX_VIVOS := 16
const DESCANSO := 5.0
## Más lejos que esto (o atascados), vuelven a aparecer cerca: nunca hay que ir a buscar al último.
const PERDIDO := 30.0
const ATASCADO := 5.0

# Lo elegido en el panel. Se recuerda hasta cerrar el juego.
static var tipos: Array[String] = ["Bandido", "Acechador", "Bruto", "Acorazado"]
static var cantidad := 5
## Posición en fuerzas().
static var fuerza := 1
## Posición en JEFES.
static var jefe := 1
static var mas_dificil := true

var mundo: GeneradorMundo
var jugador: Node3D

var activa := false
var seguidas := false
var numero := 0
var derrotados := 0
## Por aparecer: [tipo, es_jefe, nivel]
var cola: Array[Array] = []
var vivos: Array[Enemigo] = []

var menu: MenuOleadas
var _texto: Label
var _panel: PanelContainer
var _t_salir := 0.0
var _t_revisar := 0.0
var _descanso := 0.0
## Enemigo -> [última posición, segundos sin moverse de ahí]
var _quietos := {}


func _ready() -> void:
	add_to_group("oleadas")
	menu = MenuOleadas.new()
	menu.oleadas = self
	add_child(menu)

	var capa := CanvasLayer.new()
	add_child(capa)
	_panel = PanelContainer.new()
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(0, 0, 0, 0.45)
	fondo.set_corner_radius_all(4)
	fondo.set_content_margin_all(8)
	_panel.add_theme_stylebox_override("panel", fondo)
	_panel.position = Vector2(16, 76)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(_panel)
	_texto = EstiloMenu.etiqueta("", 16)
	_panel.add_child(_texto)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("oleadas") \
	and not jugador.get("muerto") and not jugador.menu.visible:
		menu.abrir()
		get_viewport().set_input_as_handled()


# =========================================================
# QUÉ TRAE CADA OLEADA
# =========================================================

## Las mismas dificultades que la isla (biomes/biomes_config.json), de menor a mayor.
static func fuerzas() -> Array[Dictionary]:
	var config: Dictionary = BiomasIsla.base_de_datos().world
	var lista: Array[Dictionary] = []
	for f: Dictionary in config["tiers"] + [config["specials"]]:
		lista.append({"nombre": f["name"], "nivel": Vector2i(int(f["level"][0]), int(f["level"][1])),
			"vida": float(f["health"]), "dano": float(f["damage"])})
	lista.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return Dificultad.multiplicador(a["nivel"]) < Dificultad.multiplicador(b["nivel"]))
	return lista


## Cuánto se multiplican la vida y el daño en la oleada n (la primera es la 1).
static func multiplicadores(n: int) -> Vector2:
	var f := fuerzas()[fuerza]
	var m := Dificultad.multiplicador((f["nivel"] as Vector2i) + Vector2i(0, n - 1 if mas_dificil else 0))
	return Vector2(f["vida"], f["dano"]) * m


static func cuantos(n: int) -> int:
	return cantidad + (n - 1 if mas_dificil else 0)


static func con_jefe(n: int) -> bool:
	return jefe == 2 or (jefe == 1 and n % 5 == 0)


## Al menos uno de cada tipo elegido (si caben); el resto, al azar. El jefe sale el último.
static func componer(n: int) -> Array[Array]:
	var pesos: Array[float] = []
	var elegidos: Array[String] = []
	for t: String in TIPOS:
		if t in tipos:
			elegidos.append(t)
			pesos.append(TIPOS[t][1])
	var rng := RandomNumberGenerator.new()
	var lista: Array[Array] = []
	for i in cuantos(n):
		lista.append([elegidos[i] if i < elegidos.size() else elegidos[rng.rand_weighted(pesos)], false, n])
	lista.shuffle()
	if con_jefe(n):
		lista.append([elegidos.back(), true, n])
	return lista


# =========================================================
# CONTROL
# =========================================================

## Invoca una oleada. Si ya hay otra en marcha, se suma a ella.
func invocar(una_tras_otra: bool) -> void:
	if not activa:
		activa = true
		numero = 0
		derrotados = 0
		seguidas = false
	seguidas = seguidas or una_tras_otra
	_siguiente()


func _siguiente() -> void:
	numero += 1
	_descanso = 0.0
	cola.append_array(componer(numero))
	jugador.hud.avisar("Oleada %d%s" % [numero, "\n¡Viene un jefe!" if con_jefe(numero) else ""])


## Se acaban las oleadas y se van los enemigos que queden.
func parar(aviso: String = "", retraso: float = 0.0) -> void:
	if not activa:
		return
	activa = false
	seguidas = false
	cola.clear()
	_quietos.clear()
	var quitar := vivos
	vivos = []
	if aviso != "":
		jugador.hud.avisar(aviso)
	if retraso > 0.0:
		await get_tree().create_timer(retraso, false).timeout
	for e in quitar:
		if is_instance_valid(e):
			e.queue_free()


func quedan() -> int:
	return cola.size() + vivos.size()


func _process(delta: float) -> void:
	_escribir()
	if not activa:
		return
	if jugador.get("muerto"):
		# Se quedan un momento junto al jugador caído; al reaparecer ya no están.
		parar("Has caído en la oleada %d\nEnemigos derrotados: %d" % [numero, derrotados], 2.0)
		return

	_t_salir -= delta
	if _t_salir <= 0.0 and not cola.is_empty() and vivos.size() < MAX_VIVOS:
		_t_salir = 0.25  # de uno en uno: crear varios a la vez da tirones
		_crear(cola.pop_front())

	_t_revisar -= delta
	if _t_revisar <= 0.0:
		_t_revisar = 0.5
		_revisar(0.5)

	if quedan() > 0:
		return
	if not seguidas:
		activa = false
		jugador.hud.avisar("Oleada superada\nEnemigos derrotados: %d" % derrotados)
	elif _descanso <= 0.0:
		_descanso = DESCANSO
	else:
		_descanso -= delta
		if _descanso <= 0.0:
			_siguiente()


func _escribir() -> void:
	# Sin oleadas en marcha no hay nada que contar (se abren con su tecla o desde la pausa).
	_panel.visible = activa and not jugador.menu.visible
	var t := ""
	if activa:
		t = "Oleada %d\n" % numero
		t += "Siguiente en %d" % ceili(_descanso) if _descanso > 0.0 else "Quedan %d" % quedan()
		t += "\nDerrotados %d" % derrotados
	if t != _texto.text:
		_texto.text = t
		_panel.reset_size()


# =========================================================
# ENEMIGOS
# =========================================================

func _crear(ficha: Array) -> void:
	var tipo: String = ficha[0]
	var e := (load(TIPOS[tipo][0]) as PackedScene).instantiate() as Enemigo
	if ficha[1]:
		JefesIsla.hacer_jefe(e, tipo)
	var m := multiplicadores(ficha[2])
	e.vida_max = roundf(e.vida_max * m.x)
	e.dano *= m.y
	e.acosador = true
	e.tiempo_reaparecer = INF
	var sitio := _sitio(e.escala)
	e.position = sitio
	var hacia := jugador.global_position - sitio
	e.rotation.y = atan2(hacia.x, hacia.z)
	e.derrotado.connect(_ha_caido.bind(e))
	add_child(e)
	vivos.append(e)
	_aparecer(e)


func _ha_caido(e: Enemigo) -> void:
	if not e in vivos:
		return
	vivos.erase(e)
	_quietos.erase(e)
	derrotados += 1
	await get_tree().create_timer(3.0, false).timeout
	if is_instance_valid(e):
		e.queue_free()


## Crece del suelo en vez de salir de golpe.
func _aparecer(e: Enemigo) -> void:
	if e.raiz_visual:
		e.raiz_visual.scale = Vector3.ONE * 0.05
		e.create_tween().tween_property(e.raiz_visual, "scale", Vector3.ONE, 0.35) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Trae de vuelta a los que se han quedado lejos, atascados o fuera del mapa.
func _revisar(paso: float) -> void:
	for e in vivos:
		var d := e.global_position.distance_to(jugador.global_position)
		var dato: Array = _quietos.get(e, [e.global_position, 0.0])
		if d < 8.0 or e.global_position.distance_to(dato[0]) > 1.0:
			dato = [e.global_position, 0.0]
		else:
			dato[1] += paso
		_quietos[e] = dato
		if d > PERDIDO or dato[1] >= ATASCADO:
			_quietos.erase(e)
			e.global_position = _sitio(e.escala)
			e.velocity = Vector3.ZERO
			_aparecer(e)


## Un hueco despejado alrededor del jugador: ni agua, ni cuestas, ni dentro de un árbol o una pared.
func _sitio(escala: float) -> Vector3:
	var centro := Vector2(jugador.global_position.x, jugador.global_position.z)
	var forma := SphereShape3D.new()
	forma.radius = 0.6 * escala
	var consulta := PhysicsShapeQueryParameters3D.new()
	consulta.shape = forma
	for i in 60:
		var p := centro + Vector2.from_angle(randf() * TAU) * (randf_range(10.0, 15.0) + i * 0.2)
		if maxf(absf(p.x), absf(p.y)) > GeneradorMundo.BORDE - 3.0 or not mundo._suelo_valido(p, 0.75, 19.0):
			continue
		var pos := Vector3(p.x, mundo.altura_en(p.x, p.y) + 0.2, p.y)
		consulta.transform.origin = pos + Vector3.UP * (forma.radius + 0.6)
		if get_world_3d().direct_space_state.intersect_shape(consulta, 1).is_empty():
			return pos
	# Sin sitio cerca (en mitad de las montañas): salen en el claro.
	var c := Vector2.from_angle(randf() * TAU) * 9.0
	return Vector3(c.x, mundo.altura_en(c.x, c.y) + 0.2, c.y)
