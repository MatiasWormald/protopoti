class_name Hueco
extends PanelContainer
## Una casilla del cinturón o de la mochila: icono, cantidad y tecla. Se arrastra a otra casilla
## para mover lo que tiene (Jugador.mover_hueco hace el cambio).

signal pulsado(indice: int)
signal usado(indice: int)
signal paso_rapido(indice: int)

static var _normal: StyleBoxFlat
static var _marcado: StyleBoxFlat
static var _elegido: StyleBoxFlat
static var _encima: StyleBoxFlat

var jugador: Node
## Posición en Jugador.huecos.
var indice := 0
var clave := ""
## false en el cinturón de la pantalla de juego: ahí solo se mira.
var interactivo := true

var _icono: TextureRect
var _letras: Label
var _cantidad: Label
var _es_marcado := false
var _nombre := ""
var _es_elegido := false


static func crear(quien: Node, i: int, tam: float, tocable := true) -> Hueco:
	var h := Hueco.new()
	h.jugador = quien
	h.indice = i
	h.interactivo = tocable
	h.custom_minimum_size = Vector2(tam, tam)
	return h


func _ready() -> void:
	if _normal == null:
		_normal = StyleBoxFlat.new()
		_normal.bg_color = Color(0.16, 0.13, 0.1, 0.9)
		_normal.border_color = Color(0.32, 0.26, 0.18)
		_normal.set_border_width_all(1)
		_normal.set_corner_radius_all(4)
		_marcado = _normal.duplicate()
		_marcado.border_color = Color(1, 0.8, 0.35)
		_marcado.set_border_width_all(2)
		_elegido = _marcado.duplicate()
		_elegido.border_color = Color(1, 1, 1, 0.85)
		_encima = _normal.duplicate()
		_encima.bg_color = Color(0.32, 0.25, 0.15, 0.95)
	# PASS: la rueda del ratón sigue llegando a la lista para desplazarla.
	mouse_filter = Control.MOUSE_FILTER_PASS if interactivo else Control.MOUSE_FILTER_IGNORE
	var capa := Control.new()
	capa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(capa)
	_icono = TextureRect.new()
	_icono.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	_icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(_icono)
	# Si aún no hay icono, se ven las primeras letras del nombre.
	_letras = _etiqueta(capa, 13)
	_letras.set_anchors_preset(Control.PRESET_FULL_RECT)
	_letras.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_letras.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cantidad = _etiqueta(capa, 14)
	_cantidad.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_cantidad.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_cantidad.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_cantidad.offset_right = -4
	_cantidad.offset_bottom = -1
	if indice < jugador.CINTURON:
		var tecla := _etiqueta(capa, 13)
		tecla.text = str(indice + 1)
		tecla.position = Vector2(4, 0)
		tecla.add_theme_color_override("font_color", Color(1, 0.86, 0.55))
	if interactivo:
		mouse_entered.connect(_pintar_fondo.bind(true))
		mouse_exited.connect(_pintar_fondo.bind(false))
	actualizar(false)


static func _etiqueta(padre: Control, tam: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(l)
	return l


## Vuelve a leer qué hay en esta casilla. Borde dorado = arma en la mano; blanco = elegida.
func actualizar(marcado: bool, elegido := false) -> void:
	clave = jugador.hueco(indice)
	_es_marcado = marcado
	_es_elegido = elegido
	_pintar_fondo(false)
	var arma: DatosArma = jugador.arma_de(clave)
	var nombre := arma.nombre if arma else (Catalogo.nombre(clave) if clave != "" else "")
	var tex := Iconos.de(clave)
	_icono.texture = tex
	_letras.text = "" if tex else nombre.substr(0, 4)
	var n := int(jugador.inventario.get(clave, 0))
	_cantidad.text = str(n) if clave != "" and arma == null else ""
	# En el cinturón queda la sombra de lo que se gastó: al recoger más vuelve a su sitio.
	_icono.modulate.a = 1.0 if arma or n > 0 else 0.3
	_nombre = nombre


func _pintar_fondo(encima: bool) -> void:
	add_theme_stylebox_override("panel", _elegido if _es_elegido else (_marcado if _es_marcado else (_encima if encima else _normal)))


func _gui_input(evento: InputEvent) -> void:
	var clic := evento as InputEventMouseButton
	if not interactivo or clic == null or not clic.pressed or clave == "":
		return
	if clic.button_index == MOUSE_BUTTON_LEFT:
		if clic.shift_pressed:
			paso_rapido.emit(indice)
		elif clic.double_click:
			usado.emit(indice)
		else:
			pulsado.emit(indice)
	elif clic.button_index == MOUSE_BUTTON_RIGHT:
		usado.emit(indice)


func _get_drag_data(_pos: Vector2) -> Variant:
	if not interactivo or clave == "":
		return null
	var sujeto := Control.new()
	if _icono.texture:
		var t := TextureRect.new()
		t.texture = _icono.texture
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.size = size
		t.position = -size * 0.5
		sujeto.add_child(t)
	else:
		_etiqueta(sujeto, 16).text = _nombre
	set_drag_preview(sujeto)
	return {"hueco": indice}


func _can_drop_data(_pos: Vector2, datos: Variant) -> bool:
	return interactivo and datos is Dictionary and datos.has("hueco")


func _drop_data(_pos: Vector2, datos: Variant) -> void:
	jugador.mover_hueco(int(datos["hueco"]), indice)
