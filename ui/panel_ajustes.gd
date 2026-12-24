class_name PanelAjustes
extends VBoxContainer
## Los Ajustes, por pestañas: Sonido, Controles, Gráficos, Pantalla y Partida. Es el mismo en el menú
## principal y en la pausa. Lo que se puede cambiar está en Opciones, Controles y Calidad.

const PESTANAS := ["Sonido", "Controles", "Gráficos", "Pantalla", "Partida"]
const FPS := [0, 30, 60, 90, 120, 144, 240]
const ANCHO := 540.0
const GRIS := Color(1, 1, 1, 0.65)
const EXPLICA_CALIDAD := {
	"bajo": "Menos hierba, sin efectos caros y resolución 3D al 77 %.",
	"medio": "Equilibrada (recomendada).",
	"alto": "Toda la hierba, sombras de contacto, niebla con volumen y sombras de la fogata.",
}

## Añade a la pestaña Partida lo que toque en cada menú: recibe la columna.
var al_partida: Callable

static var _ultima := 0
var _botones: Array[Button] = []
var _marco: ScrollContainer
var _col: VBoxContainer
var _nota: Label
## Acción que está esperando su tecla nueva ("" = ninguna).
var _esperando := ""
var _boton_tecla: Button


static func crear(partida: Callable, alto: float = 470.0) -> PanelAjustes:
	var p := PanelAjustes.new()
	p.al_partida = partida
	p.custom_minimum_size = Vector2(ANCHO, alto)
	return p


func _ready() -> void:
	Controles.preparar()
	add_theme_constant_override("separation", 8)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 4)
	add_child(fila)
	for i in PESTANAS.size():
		var b := Button.new()
		b.text = PESTANAS[i]
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 38)
		b.add_theme_font_size_override("font_size", 17)
		b.pressed.connect(abrir.bind(i))
		_botones.append(b)
		fila.add_child(b)
	_marco = ScrollContainer.new()
	_marco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_marco.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_marco)
	_nota = EstiloMenu.etiqueta("", 14, EstiloMenu.ORO)
	add_child(_nota)
	abrir(_ultima)


func abrir(cual: int) -> void:
	_dejar_de_esperar()
	_ultima = cual
	_nota.text = ""
	for i in _botones.size():
		_botones[i].set_pressed_no_signal(i == cual)
	for h in _marco.get_children():
		_marco.remove_child(h)
		h.queue_free()
	_col = VBoxContainer.new()
	_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_col.add_theme_constant_override("separation", 7)
	# Hueco para que la barra de desplazamiento no tape los números.
	var margen := MarginContainer.new()
	margen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margen.add_theme_constant_override("margin_right", 14)
	margen.add_child(_col)
	_marco.add_child(margen)
	_marco.scroll_vertical = 0
	[_sonido, _controles, _graficos, _pantalla, _partida][cual].call()


# =========================================================
# PESTAÑAS
# =========================================================

func _sonido() -> void:
	for k in ["vol_general", "vol_musica", "vol_efectos", "vol_ambiente", "vol_interfaz"]:
		_barra(k, 0.0, 100.0, 5.0, " %", func(clave: String) -> void: Sonido.muestra(self, clave))
	_casilla("silencio_fuera")
	_texto("Al soltar una barra suena una nota de prueba. El juego aún no tiene sonidos ni música: cuando los tenga, obedecerán a estas barras.")
	_restaurar("sonido")


func _controles() -> void:
	_barra("sensibilidad", 20.0, 300.0, 5.0, " %")
	_casilla("invertir_y")
	_casilla("agacharse_mantener")
	for grupo: String in Controles.LISTA:
		_titulo(grupo)
		for fila: Array in Controles.LISTA[grupo]:
			_tecla(fila[0], fila[1])
	_col.add_child(HSeparator.new())
	_col.add_child(_boton("Volver a los controles de fábrica", func() -> void:
		Controles.de_fabrica()
		Opciones.de_fabrica("controles")
		abrir(1)
		_nota.text = "Controles de fábrica."))


func _graficos() -> void:
	_titulo("Calidad gráfica")
	_col.add_child(EstiloMenu.selector_calidad(get_tree()))
	Calidad.actual()
	_texto("Baja: %s\nMedia: %s\nAlta: %s" % [EXPLICA_CALIDAD["bajo"], EXPLICA_CALIDAD["medio"], EXPLICA_CALIDAD["alto"]])
	_casilla("pantalla_completa")
	_casilla("vsync")
	var fila := _fila(Opciones.LISTA["fps_max"][0])
	var lista := OptionButton.new()
	lista.custom_minimum_size = Vector2(170, 34)
	for n: int in FPS:
		lista.add_item("Sin límite" if n == 0 else "%d por segundo" % n)
	lista.select(maxi(FPS.find(int(Opciones.valor("fps_max"))), 0))
	lista.item_selected.connect(func(i: int) -> void: Opciones.poner("fps_max", float(FPS[i])))
	fila.add_child(lista)
	_barra("campo_vision", 55.0, 95.0, 1.0, "°")
	_barra("sacudida", 0.0, 100.0, 5.0, " %")
	_restaurar("graficos")


func _pantalla() -> void:
	for k in ["ver_enemigos", "ver_minimapa", "ver_dificultad", "ver_sigilo", "ver_ayuda"]:
		_casilla(k)


func _partida() -> void:
	if al_partida.is_valid():
		al_partida.call(_col)
	_titulo("Las partidas se guardan en")
	var ruta := LineEdit.new()
	ruta.text = ProjectSettings.globalize_path(Partidas.carpeta)
	ruta.editable = false
	_col.add_child(ruta)
	_col.add_child(_boton("Abrir la carpeta de partidas", func() -> void:
		Partidas.asegurar_carpeta()
		OS.shell_open(ruta.text)))


# =========================================================
# PIEZAS
# =========================================================

func _boton(texto: String, accion: Callable) -> Button:
	return EstiloMenu.boton(texto, accion, 0.0)


func _titulo(texto: String) -> void:
	_col.add_child(EstiloMenu.etiqueta(texto, 17, EstiloMenu.ORO))


func _texto(texto: String) -> void:
	var l := EstiloMenu.etiqueta(texto, 14, GRIS)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(ANCHO - 40.0, 0)
	_col.add_child(l)


func _fila(texto: String) -> HBoxContainer:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 12)
	var l := EstiloMenu.etiqueta(texto, 17)
	l.custom_minimum_size = Vector2(220, 0)
	fila.add_child(l)
	_col.add_child(fila)
	return fila


func _barra(clave: String, minimo: float, maximo: float, paso: float, unidad: String, al_soltar := Callable()) -> void:
	var fila := _fila(Opciones.LISTA[clave][0])
	var barra := HSlider.new()
	barra.min_value = minimo
	barra.max_value = maximo
	barra.step = paso
	barra.value = Opciones.valor(clave)
	barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	barra.custom_minimum_size = Vector2(0, 30)
	fila.add_child(barra)
	var numero := EstiloMenu.etiqueta("%d%s" % [barra.value, unidad], 16, GRIS)
	numero.custom_minimum_size = Vector2(58, 0)
	numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fila.add_child(numero)
	# Se nota mientras la mueves; al archivo va cuando la sueltas.
	var arrastrando := [false]
	barra.drag_started.connect(func() -> void: arrastrando[0] = true)
	barra.value_changed.connect(func(v: float) -> void:
		numero.text = "%d%s" % [v, unidad]
		Opciones.poner(clave, v, not arrastrando[0])
		if not arrastrando[0] and al_soltar.is_valid():
			al_soltar.call(clave))
	barra.drag_ended.connect(func(_cambio: bool) -> void:
		arrastrando[0] = false
		Opciones.escribir([clave])
		if al_soltar.is_valid():
			al_soltar.call(clave))


func _casilla(clave: String) -> void:
	_col.add_child(EstiloMenu.casilla(Opciones.LISTA[clave][0], Opciones.ver(clave), func(puesto: bool) -> void: Opciones.poner(clave, puesto)))


func _restaurar(seccion: String) -> void:
	_col.add_child(_boton("Volver a los valores de fábrica", func() -> void:
		Opciones.de_fabrica(seccion)
		abrir(_ultima)))


# =========================================================
# CAMBIAR UNA TECLA
# =========================================================

func _tecla(accion: String, texto: String) -> void:
	var fila := _fila(texto)
	fila.get_child(0).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b := Button.new()
	b.text = Controles.tecla(accion)
	b.name = accion
	b.custom_minimum_size = Vector2(190, 32)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(_esperar.bind(accion, b))
	fila.add_child(b)


func _esperar(accion: String, boton: Button) -> void:
	_dejar_de_esperar()
	_esperando = accion
	_boton_tecla = boton
	boton.text = "Pulsa una tecla..."
	boton.modulate = EstiloMenu.ORO
	_nota.text = "También valen los botones del ratón. Esc: dejarla como estaba."


func _dejar_de_esperar() -> void:
	if _esperando != "" and is_instance_valid(_boton_tecla):
		_boton_tecla.text = Controles.tecla(_esperando)
		_boton_tecla.modulate = Color.WHITE
	_esperando = ""


func _input(evento: InputEvent) -> void:
	if _esperando == "" or not is_visible_in_tree():
		return
	if evento is InputEventKey or evento is InputEventMouseButton:
		get_viewport().set_input_as_handled()
	if evento is InputEventKey and evento.pressed and (evento as InputEventKey).keycode == KEY_ESCAPE:
		_dejar_de_esperar()
		_nota.text = ""
		return
	var codigo: Variant = Controles.codigo_de(evento)
	if codigo == null:
		return
	var accion := _esperando
	var otra := Controles.cambiar(accion, codigo)
	_esperando = ""
	var donde := _marco.scroll_vertical
	abrir(1)
	_nota.text = "Esa tecla era de «%s»: se han intercambiado." % otra if otra != "" else ""
	await get_tree().process_frame
	_marco.scroll_vertical = donde


func _notification(que: int) -> void:
	if que == NOTIFICATION_VISIBILITY_CHANGED and _nota and not is_visible_in_tree():
		_dejar_de_esperar()
