class_name EstiloMenu
extends RefCounted
## Piezas de interfaz comunes del menú principal y el de pausa (mismo aspecto en ambos).

const ORO := Color(1.0, 0.8, 0.35)
const MADERA := Color(0.55, 0.42, 0.25)


static func panel(color_fondo: Color = Color(0.07, 0.06, 0.05, 0.96)) -> PanelContainer:
	var p := PanelContainer.new()
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = color_fondo
	fondo.border_color = MADERA
	fondo.set_border_width_all(2)
	fondo.set_corner_radius_all(6)
	fondo.set_content_margin_all(18)
	p.add_theme_stylebox_override("panel", fondo)
	return p


static func boton(texto: String, accion: Callable, ancho: float = 280.0) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(ancho, 46)
	b.add_theme_font_size_override("font_size", 20)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.14, 0.11, 0.08, 0.92)
	normal.border_color = Color(0.3, 0.24, 0.16)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(4)
	normal.content_margin_left = 16
	var encima := normal.duplicate() as StyleBoxFlat
	encima.bg_color = Color(0.24, 0.18, 0.11, 0.95)
	encima.border_color = ORO
	var apagado := normal.duplicate() as StyleBoxFlat
	apagado.bg_color = Color(0.1, 0.09, 0.08, 0.7)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", encima)
	b.add_theme_stylebox_override("pressed", encima)
	b.add_theme_stylebox_override("focus", encima)
	b.add_theme_stylebox_override("disabled", apagado)
	b.add_theme_color_override("font_hover_color", ORO)
	b.pressed.connect(accion)
	return b


static func etiqueta(texto: String, tam: int = 18, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	return l


## Casillas para poner y quitar cosas de la interfaz (ver Opciones).
static func casillas_interfaz() -> VBoxContainer:
	var col := VBoxContainer.new()
	for clave: String in Opciones.LISTA:
		var c := CheckBox.new()
		c.text = Opciones.LISTA[clave][0]
		c.button_pressed = Opciones.ver(clave)
		c.add_theme_font_size_override("font_size", 17)
		c.toggled.connect(func(puesto: bool) -> void: Opciones.poner(clave, puesto))
		col.add_child(c)
	return col


## Fila de tres botones Baja / Media / Alta para la calidad gráfica.
static func selector_calidad(arbol: SceneTree) -> HBoxContainer:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	var botones: Array[Button] = []
	for n in Calidad.NIVELES:
		var b := Button.new()
		b.text = Calidad.NOMBRES[n]
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(90, 38)
		b.add_theme_font_size_override("font_size", 17)
		botones.append(b)
		fila.add_child(b)
	var marcar := func() -> void:
		Calidad.actual()
		for i in botones.size():
			botones[i].set_pressed_no_signal(Calidad.NIVELES[i] == Calidad.nivel)
	for i in botones.size():
		var nivel_boton: String = Calidad.NIVELES[i]
		botones[i].pressed.connect(func() -> void:
			Calidad.cambiar(nivel_boton, arbol)
			marcar.call())
	marcar.call()
	return fila
