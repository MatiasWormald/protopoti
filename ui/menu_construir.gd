class_name MenuConstruir
extends CanvasLayer
## La parte de pantalla del modo construcción: la barra de abajo (pieza elegida, lo que cuesta y por qué no se
## puede poner) y, con Q, la ventana con todas las piezas por categorías. Lo crea Constructor.

const TAM := 52
const TAM_FICHA := Vector2(128, 132)
const FONDO := Color(0.07, 0.06, 0.05, 0.86)
const VERDE := Color(0.62, 0.88, 0.48)
const ROJO := Color(1.0, 0.48, 0.42)

var constructor: Constructor

var _barra: Control
var _celdas: HBoxContainer
var _nombre: Label
var _coste: HBoxContainer
var _estado: Label
var _pista: Label
var _ventana: Control
var _pestanas: HBoxContainer
var _fichas: GridContainer
var _detalle: Label
var _teclas: Label


func _ready() -> void:
	layer = 4
	visible = false
	_crear_barra()
	_crear_ventana()


# =========================================================
# LO QUE LLAMA EL CONSTRUCTOR
# =========================================================

func mostrar() -> void:
	visible = true
	_ventana.visible = false
	refrescar()


func esconder() -> void:
	if abierto():
		cerrar()
	visible = false


func abierto() -> bool:
	return visible and _ventana.visible


func abrir() -> void:
	_ventana.visible = true
	_barra.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	refrescar()


func cerrar() -> void:
	_ventana.visible = false
	_barra.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Por qué no se puede poner ("" = se puede, y no se dice nada).
func estado(texto: String) -> void:
	if _estado.text != texto:
		_estado.text = texto


func refrescar() -> void:
	if not visible or constructor.jugador == null:
		return
	var datos := constructor.pieza_actual()
	var con_objeto := constructor.objeto != ""
	_celdas.visible = not con_objeto
	_pista.text = "%s: girar  ·  clic derecho: guardar" % "Rueda" if con_objeto else "%s: todas las piezas" % Controles.tecla("arma_siguiente", true)
	_nombre.text = datos.nombre if datos else ""
	_vaciar(_coste)
	if datos and not con_objeto:
		_poner_coste(_coste, datos, 24, 16)
	_vaciar(_celdas)
	var lista := constructor.piezas()
	for i in mini(lista.size(), 9):
		_celdas.add_child(_celda(lista[i], i))
	if _ventana.visible:
		_llenar_ventana()


# =========================================================
# BARRA DE ABAJO
# =========================================================

func _crear_barra() -> void:
	_barra = MarginContainer.new()
	_barra.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_barra.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_barra.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_barra.add_theme_constant_override("margin_bottom", 26)
	_barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_barra)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 5)
	_barra.add_child(col)
	_estado = _letrero("", 18, ROJO)
	col.add_child(_estado)
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 14)
	col.add_child(fila)
	_nombre = _letrero("", 20, EstiloMenu.ORO)
	fila.add_child(_nombre)
	_coste = HBoxContainer.new()
	_coste.add_theme_constant_override("separation", 10)
	fila.add_child(_coste)
	_celdas = HBoxContainer.new()
	_celdas.alignment = BoxContainer.ALIGNMENT_CENTER
	_celdas.add_theme_constant_override("separation", 5)
	col.add_child(_celdas)
	_pista = _letrero("", 13, Color(1, 1, 1, 0.6))
	col.add_child(_pista)


func _celda(d: DatosPieza, i: int) -> Control:
	var p := PanelContainer.new()
	var elegida := i == constructor.indice
	p.add_theme_stylebox_override("panel", _caja(FONDO, EstiloMenu.ORO if elegida else Color(0.3, 0.24, 0.16), 2 if elegida else 1, 3))
	p.custom_minimum_size = Vector2(TAM, TAM)
	p.modulate.a = 1.0 if _alcanza(d) else 0.55
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var capa := Control.new()
	capa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(capa)
	var icono := _icono(d, TAM - 8)
	icono.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.add_child(icono)
	var tecla := _letrero(str(i + 1), 13, Color(1, 0.86, 0.55))
	tecla.position = Vector2(2, -2)
	capa.add_child(tecla)
	return p


# =========================================================
# VENTANA CON TODAS LAS PIEZAS
# =========================================================

func _crear_ventana() -> void:
	_ventana = Control.new()
	_ventana.add_to_group("ventanas")
	_ventana.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ventana.visible = false
	add_child(_ventana)
	var oscuro := ColorRect.new()
	oscuro.color = Color(0, 0, 0, 0.35)
	oscuro.set_anchors_preset(Control.PRESET_FULL_RECT)
	oscuro.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			cerrar())
	_ventana.add_child(oscuro)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ventana.add_child(centro)
	var panel := EstiloMenu.panel()
	centro.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	_pestanas = HBoxContainer.new()
	_pestanas.add_theme_constant_override("separation", 6)
	col.add_child(_pestanas)
	var hueco := Control.new()
	hueco.custom_minimum_size = Vector2(5 * (TAM_FICHA.x + 8), 2 * (TAM_FICHA.y + 8))
	col.add_child(hueco)
	_fichas = GridContainer.new()
	_fichas.columns = 5
	_fichas.add_theme_constant_override("h_separation", 8)
	_fichas.add_theme_constant_override("v_separation", 8)
	hueco.add_child(_fichas)
	_detalle = EstiloMenu.etiqueta("", 15, Color(1, 1, 1, 0.8))
	_detalle.custom_minimum_size = Vector2(0, 22)
	col.add_child(_detalle)
	col.add_child(HSeparator.new())
	_teclas = EstiloMenu.etiqueta("", 13, Color(1, 1, 1, 0.55))
	col.add_child(_teclas)


func _llenar_ventana() -> void:
	_vaciar(_pestanas)
	for clave: String in DatosPieza.CATEGORIAS:
		var b := EstiloMenu.boton(DatosPieza.CATEGORIAS[clave], func() -> void:
			constructor.seleccionar(0, clave), 160)
		b.custom_minimum_size.y = 38
		b.add_theme_font_size_override("font_size", 16)
		b.focus_mode = Control.FOCUS_NONE
		if clave == constructor.categoria:
			b.add_theme_color_override("font_color", EstiloMenu.ORO)
			b.add_theme_stylebox_override("normal", _caja(Color(0.24, 0.18, 0.11), EstiloMenu.ORO, 1, 16))
		_pestanas.add_child(b)
	_vaciar(_fichas)
	var lista := constructor.piezas()
	for i in lista.size():
		_fichas.add_child(_ficha(lista[i], i))
	var actual := constructor.pieza_actual()
	_detalle.text = actual.descripcion if actual else ""
	_teclas.text = "Clic: poner (mantenido, sigue)  ·  Clic der.: desmontar  ·  Rueda o %s: girar  ·  %s: copiar la pieza que miras\n%s: deshacer lo último  ·  %s: colocar sin encajar  ·  1-9: piezas de la barra  ·  %s: dejar de construir" % [
		Controles.tecla("girar_pieza"), Controles.tecla("lock_on"), Controles.tecla("deshacer"), Controles.tecla("sin_encaje"), Controles.tecla("construir")]


func _ficha(d: DatosPieza, i: int) -> Control:
	var b := Button.new()
	b.custom_minimum_size = TAM_FICHA
	b.focus_mode = Control.FOCUS_NONE
	var elegida := i == constructor.indice
	b.add_theme_stylebox_override("normal", _caja(Color(0.14, 0.11, 0.08, 0.95), EstiloMenu.ORO if elegida else Color(0.3, 0.24, 0.16), 2 if elegida else 1, 4))
	b.add_theme_stylebox_override("hover", _caja(Color(0.26, 0.2, 0.12, 0.98), EstiloMenu.ORO, 1, 4))
	b.add_theme_stylebox_override("pressed", _caja(Color(0.3, 0.23, 0.13, 0.98), EstiloMenu.ORO, 2, 4))
	b.pressed.connect(func() -> void:
		constructor.seleccionar(i)
		cerrar())
	b.mouse_entered.connect(func() -> void: _detalle.text = d.descripcion)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 1)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	var icono := _icono(d, 72)
	icono.modulate.a = 1.0 if _alcanza(d) else 0.45
	col.add_child(icono)
	var n := EstiloMenu.etiqueta(d.nombre, 14)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(n)
	var c := HBoxContainer.new()
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_theme_constant_override("separation", 6)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poner_coste(c, d, 18, 13)
	col.add_child(c)
	return b


# =========================================================
# TROZOS
# =========================================================

## Icono de cada material y cuántos hacen falta: verde si los tienes, rojo si no.
func _poner_coste(donde: HBoxContainer, d: DatosPieza, tam: int, letra: int) -> void:
	var tengo: Dictionary = constructor.jugador.call("materiales")
	var coste := d.lo_que_cuesta()
	for id in coste:
		var par := HBoxContainer.new()
		par.add_theme_constant_override("separation", 2)
		par.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t := TextureRect.new()
		t.texture = Iconos.de(id)
		t.custom_minimum_size = Vector2(tam, tam)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		par.add_child(t)
		var n := _letrero(str(coste[id]) if t.texture else "%d %s" % [coste[id], Catalogo.nombre(id)], letra, VERDE if int(tengo.get(id, 0)) >= coste[id] else ROJO)
		par.add_child(n)
		donde.add_child(par)


func _alcanza(d: DatosPieza) -> bool:
	var tengo: Dictionary = constructor.jugador.call("materiales")
	var coste := d.lo_que_cuesta()
	for id in coste:
		if int(tengo.get(id, 0)) < coste[id]:
			return false
	return true


func _icono(d: DatosPieza, tam: float) -> Control:
	var t := TextureRect.new()
	t.texture = Iconos.de(Iconos.clave_pieza(d))
	t.custom_minimum_size = Vector2(tam, tam)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func _letrero(texto: String, tam: int, color: Color) -> Label:
	var l := EstiloMenu.etiqueta(texto, tam, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func _caja(fondo: Color, borde: Color, grueso: int, margen: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fondo
	s.border_color = borde
	s.set_border_width_all(grueso)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(margen)
	return s


static func _vaciar(que: Node) -> void:
	for h in que.get_children():
		que.remove_child(h)
		h.queue_free()
