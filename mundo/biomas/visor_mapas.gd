extends Control
## Visor para probar semillas: abre visor_mapas.tscn y pulsa F6.
## Espacio = otra semilla. Arriba a la derecha se elige el tamaño de la isla.

const LADO := 320

var mapa: MapaBiomas
var imagen: Image
var fila := LADO
var textura: ImageTexture
var vista: TextureRect
var campo: LineEdit
var info: Label
var tamano := "mediano"


func _ready() -> void:
	var fondo := ColorRect.new()
	fondo.color = Color(0.09, 0.2, 0.33)
	fondo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(fondo)
	var caja := HBoxContainer.new()
	caja.set_anchors_preset(PRESET_FULL_RECT)
	caja.add_theme_constant_override("separation", 20)
	add_child(caja)

	vista = TextureRect.new()
	vista.size_flags_horizontal = SIZE_EXPAND_FILL
	vista.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vista.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vista.gui_input.connect(_raton_en_mapa)
	caja.add_child(vista)

	var margen := MarginContainer.new()
	margen.custom_minimum_size.x = 270
	for lado in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 16)
	caja.add_child(margen)
	var panel := VBoxContainer.new()
	panel.add_theme_constant_override("separation", 10)
	margen.add_child(panel)
	var tamanos := OptionButton.new()
	tamanos.focus_mode = FOCUS_NONE
	for clave: String in Isla.TAMANOS:
		tamanos.add_item(Isla.TAMANOS[clave][0])
	tamanos.select(1)
	tamanos.item_selected.connect(func(i: int) -> void:
		tamano = Isla.TAMANOS.keys()[i]
		generar(mapa.semilla))
	panel.add_child(tamanos)
	var titulo := Label.new()
	titulo.text = "Semilla"
	panel.add_child(titulo)
	campo = LineEdit.new()
	campo.text_submitted.connect(func(t: String) -> void:
		campo.release_focus()
		generar(int(t) if t.is_valid_int() else absi(hash(t))))
	panel.add_child(campo)
	var boton := Button.new()
	boton.text = "Otra al azar (Espacio)"
	boton.focus_mode = FOCUS_NONE
	boton.pressed.connect(func() -> void: generar(randi() % 1000000))
	panel.add_child(boton)
	info = Label.new()
	info.custom_minimum_size.y = 90
	panel.add_child(info)

	generar(2026)
	for b in mapa.biomas:
		var linea := HBoxContainer.new()
		var muestra := ColorRect.new()
		muestra.color = b.color_mapa
		muestra.custom_minimum_size = Vector2(22, 22)
		linea.add_child(muestra)
		var nombre := Label.new()
		nombre.text = b.nombre
		linea.add_child(nombre)
		panel.add_child(linea)


func generar(semilla: int) -> void:
	campo.text = str(semilla)
	mapa = MapaBiomas.new(semilla, Isla.TAMANOS[tamano][1])
	imagen = Image.create_empty(LADO, LADO, false, Image.FORMAT_RGB8)
	imagen.fill(DibujoMapa.MAR_HONDO)
	textura = ImageTexture.create_from_image(imagen)
	vista.texture = textura
	fila = 0


## Dibuja unas filas por frame para no congelar la ventana.
func _process(_delta: float) -> void:
	if fila >= LADO:
		return
	var limite := Time.get_ticks_msec() + 12
	while fila < LADO and Time.get_ticks_msec() < limite:
		var tira := Image.create_from_data(LADO, 1, false, Image.FORMAT_RGB8, DibujoMapa.fila_rgb(mapa, fila, LADO))
		imagen.blit_rect(tira, Rect2i(0, 0, LADO, 1), Vector2i(0, fila))
		fila += 1
	textura.update(imagen)


func _unhandled_key_input(evento: InputEvent) -> void:
	if evento is InputEventKey and evento.pressed and not evento.echo and evento.keycode == KEY_SPACE:
		generar(randi() % 1000000)


func _raton_en_mapa(evento: InputEvent) -> void:
	if not evento is InputEventMouseMotion:
		return
	var lado := minf(vista.size.x, vista.size.y)
	var p: Vector2 = ((evento as InputEventMouseMotion).position - vista.size / 2.0) / lado * mapa.radio * 2.5
	var h := mapa.altura(p.x, p.y)
	var b := mapa.bioma_en(p.x, p.y)
	info.text = "%s\nAltura: %d m\nA %d m del inicio" % [b.nombre if b else "Mar", roundi(h), roundi(p.length())]
