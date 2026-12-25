class_name MenuOleadas
extends CanvasLayer
## Panel de oleadas del mundo de prueba (tecla O, o desde el menú de pausa). Lo crea Oleadas.

var oleadas: Oleadas
var _resumen: Label
var _numero: Label
var _parar: Button


func _ready() -> void:
	add_to_group("ventanas")
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	var oscuro := ColorRect.new()
	oscuro.color = Color(0, 0, 0, 0.45)
	oscuro.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(oscuro)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	var panel := EstiloMenu.panel()
	centro.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	col.add_child(EstiloMenu.etiqueta("Oleadas de enemigos", 28, EstiloMenu.ORO))

	var filas := GridContainer.new()
	filas.columns = 2
	filas.add_theme_constant_override("h_separation", 18)
	filas.add_theme_constant_override("v_separation", 10)
	col.add_child(filas)

	filas.add_child(EstiloMenu.etiqueta("Enemigos", 17))
	var tipos := HBoxContainer.new()
	filas.add_child(tipos)
	for t: String in Oleadas.TIPOS:
		var b := _casilla(tipos, t, t in Oleadas.tipos)
		b.toggled.connect(_elegir_tipo.bind(t, b))

	filas.add_child(EstiloMenu.etiqueta("Cuántos", 17))
	var cuenta := HBoxContainer.new()
	filas.add_child(cuenta)
	_mas_o_menos(cuenta, "−", -1)
	_numero = EstiloMenu.etiqueta("", 20)
	_numero.custom_minimum_size.x = 48
	_numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cuenta.add_child(_numero)
	_mas_o_menos(cuenta, "+", 1)

	var nombres: Array[String] = []
	for f in Oleadas.fuerzas():
		nombres.append("%s  %s" % [f["nombre"], Dificultad.texto_nivel(f["nivel"])])
	filas.add_child(EstiloMenu.etiqueta("Dificultad", 17))
	filas.add_child(_una_de(nombres, Oleadas.fuerza, func(i: int) -> void: Oleadas.fuerza = i))
	filas.add_child(EstiloMenu.etiqueta("Jefe", 17))
	filas.add_child(_una_de(Oleadas.JEFES, Oleadas.jefe, func(i: int) -> void: Oleadas.jefe = i))

	var sube := CheckBox.new()
	sube.text = "Cada oleada más difícil: un enemigo más y +0,1 de dificultad"
	sube.button_pressed = Oleadas.mas_dificil
	sube.add_theme_font_size_override("font_size", 17)
	sube.toggled.connect(func(si: bool) -> void:
		Oleadas.mas_dificil = si
		_actualizar())
	col.add_child(sube)

	_resumen = EstiloMenu.etiqueta("", 15, Color(1, 1, 1, 0.7))
	col.add_child(_resumen)
	col.add_child(HSeparator.new())

	var botones := GridContainer.new()
	botones.columns = 2
	botones.add_theme_constant_override("h_separation", 8)
	botones.add_theme_constant_override("v_separation", 8)
	col.add_child(botones)
	botones.add_child(EstiloMenu.boton("Una oleada tras otra", _invocar.bind(true)))
	botones.add_child(EstiloMenu.boton("Solo una oleada", _invocar.bind(false)))
	_parar = EstiloMenu.boton("Parar y quitar enemigos", func() -> void:
		cerrar()
		oleadas.parar("Oleadas terminadas"))
	botones.add_child(_parar)
	botones.add_child(EstiloMenu.boton("Cerrar", cerrar))


func abrir() -> void:
	_actualizar()
	_parar.disabled = not oleadas.activa
	visible = true
	Red.pausar(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func cerrar() -> void:
	visible = false
	Red.pausar(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _invocar(una_tras_otra: bool) -> void:
	cerrar()
	oleadas.invocar(una_tras_otra)


func _actualizar() -> void:
	_numero.text = str(Oleadas.cantidad)
	var m := Oleadas.multiplicadores(1) * 100.0
	_resumen.text = "Vida de los enemigos: %d %%   ·   Daño: %d %%" % [roundi(m.x), roundi(m.y)]


func _elegir_tipo(puesto: bool, tipo: String, boton: Button) -> void:
	if puesto:
		Oleadas.tipos.append(tipo)
	elif Oleadas.tipos.size() > 1:
		Oleadas.tipos.erase(tipo)
	else:
		boton.set_pressed_no_signal(true)  # siempre queda alguno


func _mas_o_menos(fila: Container, texto: String, paso: int) -> void:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(44, 38)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(func() -> void:
		Oleadas.cantidad = clampi(Oleadas.cantidad + paso, 1, Oleadas.MAX_POR_OLEADA)
		_actualizar())
	fila.add_child(b)


## Fila de botones de los que solo uno queda pulsado.
func _una_de(textos: Array[String], puesto: int, al_elegir: Callable) -> HBoxContainer:
	var fila := HBoxContainer.new()
	var grupo := ButtonGroup.new()
	for i in textos.size():
		var b := _casilla(fila, textos[i], i == puesto)
		b.button_group = grupo
		b.pressed.connect(func() -> void:
			al_elegir.call(i)
			_actualizar())
	return fila


func _casilla(fila: Container, texto: String, puesta: bool) -> Button:
	var b := Button.new()
	b.text = texto
	b.toggle_mode = true
	b.button_pressed = puesta
	b.custom_minimum_size = Vector2(130, 38)
	b.add_theme_font_size_override("font_size", 17)
	var elegido := StyleBoxFlat.new()
	elegido.bg_color = Color(0.3, 0.22, 0.1)
	elegido.border_color = EstiloMenu.ORO
	elegido.set_border_width_all(1)
	elegido.set_corner_radius_all(4)
	b.add_theme_stylebox_override("pressed", elegido)
	b.add_theme_stylebox_override("hover_pressed", elegido)
	b.add_theme_color_override("font_pressed_color", EstiloMenu.ORO)
	b.add_theme_color_override("font_hover_pressed_color", EstiloMenu.ORO)
	fila.add_child(b)
	return b


func _unhandled_input(event: InputEvent) -> void:
	var tecla := event as InputEventKey
	if visible and (event.is_action_pressed("oleadas") \
	or (tecla and tecla.pressed and not tecla.echo and tecla.keycode == KEY_ESCAPE)):
		cerrar()
		get_viewport().set_input_as_handled()
