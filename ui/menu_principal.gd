extends Control
## Menú principal: Continuar, Nueva partida, Partidas guardadas (ver, cargar, eliminar),
## Ajustes y Salir. Es la escena principal del proyecto.

## Mundos que se pueden elegir en una partida nueva (tipo, nombre, explicación).
const MUNDOS := [
	["isla", "Isla con biomas", "Una pradera tranquila, un anillo de 8 biomas de tier 1, otro de 8 de tier 2 y 2 zonas especiales."],
	["prueba", "Mundo de prueba", "Mapa pequeño de 160 m para probar cosas rápido."],
]
const NOMBRES_MUNDO := {"isla": "Isla", "prueba": "Mundo de prueba"}

var boton_continuar: Button
var info_continuar: Label
var contenido: PanelContainer
var lista_partidas: VBoxContainer
var campo_nombre: LineEdit
var campo_semilla: LineEdit
var selector_mundo: OptionButton
var selector_tamano: OptionButton
var confirmar: ConfirmationDialog
var cargando: Control
var _ruta_a_eliminar := ""


func _ready() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Partidas.importar_antigua()
	_construir()
	_actualizar_continuar()
	Red.nodo().cerrar()
	if Red.ultimo_aviso != "":
		_mostrar_unirse()
	if not Partidas.listar().is_empty():
		boton_continuar.grab_focus()


# =========================================================
# CONSTRUCCIÓN
# =========================================================

func _construir() -> void:
	var fondo := TextureRect.new()
	fondo.texture = load("res://ui/fondo_menu.png")
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fondo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(fondo)

	# Oscurece la izquierda para que se lean los botones.
	var degradado := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0.85))
	grad.set_color(1, Color(0, 0, 0, 0.25))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_to = Vector2(1, 0)
	degradado.texture = tex
	degradado.set_anchors_preset(Control.PRESET_FULL_RECT)
	degradado.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(degradado)

	var margen := MarginContainer.new()
	margen.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 40)
	add_child(margen)

	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 30)
	margen.add_child(fila)

	# ---- Columna de botones ----
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_child(col)

	var titulo := EstiloMenu.etiqueta("HOLLOW IMPACT", 54, EstiloMenu.ORO)
	titulo.add_theme_color_override("font_outline_color", Color(0.15, 0.08, 0.02))
	titulo.add_theme_constant_override("outline_size", 10)
	col.add_child(titulo)
	col.add_child(EstiloMenu.etiqueta("Prototipo · supervivencia y combate", 17, Color(1, 1, 1, 0.7)))
	var hueco := Control.new()
	hueco.custom_minimum_size = Vector2(0, 24)
	col.add_child(hueco)

	boton_continuar = EstiloMenu.boton("Continuar", _continuar, 320)
	col.add_child(boton_continuar)
	info_continuar = EstiloMenu.etiqueta("", 14, Color(1, 1, 1, 0.65))
	col.add_child(info_continuar)
	col.add_child(EstiloMenu.boton("Nueva partida", _mostrar_nueva, 320))
	col.add_child(EstiloMenu.boton("Partidas guardadas", _mostrar_partidas, 320))
	col.add_child(EstiloMenu.boton("Unirse a una partida", _mostrar_unirse, 320))
	col.add_child(EstiloMenu.boton("Ajustes", _mostrar_ajustes, 320))
	col.add_child(EstiloMenu.boton("Salir", func() -> void: get_tree().quit(), 320))

	# ---- Panel de la derecha (cambia según la opción) ----
	var derecha := CenterContainer.new()
	derecha.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(derecha)
	contenido = EstiloMenu.panel(Color(0.07, 0.06, 0.05, 0.93))
	# La interfaz se diseña para 1152 x 648 y se escala: columna (~450) + panel (560) caben.
	contenido.custom_minimum_size = Vector2(560, 0)
	contenido.visible = false
	derecha.add_child(contenido)

	confirmar = ConfirmationDialog.new()
	confirmar.title = "Eliminar partida"
	confirmar.ok_button_text = "Eliminar"
	confirmar.cancel_button_text = "Cancelar"
	confirmar.confirmed.connect(_eliminar_confirmado)
	add_child(confirmar)

	cargando = ColorRect.new()
	(cargando as ColorRect).color = Color(0, 0, 0, 0.75)
	cargando.set_anchors_preset(Control.PRESET_FULL_RECT)
	cargando.visible = false
	var texto_cargando := EstiloMenu.etiqueta("Cargando el mundo...", 30, EstiloMenu.ORO)
	texto_cargando.set_anchors_preset(Control.PRESET_CENTER)
	texto_cargando.grow_horizontal = Control.GROW_DIRECTION_BOTH
	texto_cargando.grow_vertical = Control.GROW_DIRECTION_BOTH
	cargando.add_child(texto_cargando)
	add_child(cargando)


func _limpiar_contenido(titulo: String) -> VBoxContainer:
	for h in contenido.get_children():
		h.queue_free()
	contenido.visible = true
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	contenido.add_child(col)
	col.add_child(EstiloMenu.etiqueta(titulo, 26, EstiloMenu.ORO))
	return col


# =========================================================
# CONTINUAR
# =========================================================

func _actualizar_continuar() -> void:
	var lista := Partidas.listar()
	# Las obsoletas y las dañadas no se pueden continuar: se ofrece la más reciente que valga.
	lista = lista.filter(func(p: Dictionary) -> bool: return String(p["error"]) == "")
	var hay := not lista.is_empty()
	boton_continuar.disabled = not hay
	info_continuar.text = ("   %s · %s" % [lista[0]["nombre"], Partidas.fecha_legible(lista[0]["fecha"])]) if hay else "   No hay partidas guardadas"


func _continuar() -> void:
	var lista := Partidas.listar().filter(func(p: Dictionary) -> bool: return String(p["error"]) == "")
	if not lista.is_empty():
		cargar_partida(String(lista[0]["ruta"]))


# =========================================================
# NUEVA PARTIDA
# =========================================================

func _mostrar_nueva() -> void:
	var col := _limpiar_contenido("Nueva partida")
	col.add_child(EstiloMenu.etiqueta("Nombre", 17))
	campo_nombre = LineEdit.new()
	campo_nombre.text = "Partida %d" % (Partidas.listar().size() + 1)
	campo_nombre.max_length = 30
	campo_nombre.custom_minimum_size = Vector2(0, 40)
	campo_nombre.add_theme_font_size_override("font_size", 18)
	col.add_child(campo_nombre)
	col.add_child(EstiloMenu.etiqueta("Mundo y tamaño", 17))
	var fila_mundo := HBoxContainer.new()
	fila_mundo.add_theme_constant_override("separation", 10)
	col.add_child(fila_mundo)
	selector_mundo = OptionButton.new()
	selector_mundo.custom_minimum_size = Vector2(0, 40)
	selector_mundo.add_theme_font_size_override("font_size", 18)
	for m in MUNDOS:
		selector_mundo.add_item(m[1])
	selector_mundo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila_mundo.add_child(selector_mundo)
	selector_tamano = OptionButton.new()
	selector_tamano.custom_minimum_size = Vector2(190, 40)
	selector_tamano.add_theme_font_size_override("font_size", 18)
	for clave: String in Isla.TAMANOS:
		selector_tamano.add_item("%s (%.1f km)" % [Isla.TAMANOS[clave][0], Isla.TAMANOS[clave][1] * 2.0 / 1000.0])
	selector_tamano.select(1)
	fila_mundo.add_child(selector_tamano)
	var ayuda_mundo := EstiloMenu.etiqueta(MUNDOS[0][2], 15, Color(1, 1, 1, 0.7))
	ayuda_mundo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(ayuda_mundo)
	selector_mundo.item_selected.connect(func(i: int) -> void: 
		ayuda_mundo.text = MUNDOS[i][2]
		selector_tamano.visible = MUNDOS[i][0] == "isla")
	var ayuda_semilla := EstiloMenu.etiqueta("Semilla del mundo (vacío = al azar). La misma semilla da el mismo mundo.", 15, Color(1, 1, 1, 0.7))
	ayuda_semilla.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(ayuda_semilla)
	campo_semilla = LineEdit.new()
	campo_semilla.placeholder_text = "al azar"
	campo_semilla.max_length = 9
	campo_semilla.custom_minimum_size = Vector2(0, 40)
	campo_semilla.add_theme_font_size_override("font_size", 18)
	col.add_child(campo_semilla)
	col.add_child(EstiloMenu.boton("Empezar", func() -> void: nueva_partida(campo_nombre.text, campo_semilla.text, MUNDOS[selector_mundo.selected][0], Isla.TAMANOS.keys()[selector_tamano.selected]), 220))
	campo_nombre.grab_focus()
	campo_nombre.select_all()


func nueva_partida(nombre: String, semilla_texto: String, tipo: String = "prueba", tamano: String = "mediano") -> void:
	nombre = nombre.strip_edges()
	if nombre == "":
		nombre = "Partida %d" % (Partidas.listar().size() + 1)
	var semilla := randi_range(1, 999999)
	if semilla_texto.strip_edges().is_valid_int():
		semilla = absi(semilla_texto.strip_edges().to_int())
	Guardado.ruta = Partidas.ruta_nueva(nombre)
	Guardado.nombre_partida = nombre
	Guardado.tiempo_jugado = 0.0
	GeneradorMundo.semilla_pendiente = semilla
	Isla.tamano_pendiente = tamano
	_ir_al_mundo(tipo)


# =========================================================
# UNIRSE A OTRO JUGADOR
# =========================================================

var _aviso_red: Label


func _mostrar_unirse() -> void:
	var col := _limpiar_contenido("Unirse a una partida")
	col.add_child(EstiloMenu.etiqueta("Tu nombre", 17))
	var nombre := _campo(Red.identidad()[0], 20)
	col.add_child(nombre)
	col.add_child(EstiloMenu.etiqueta("Dirección de quien abre la partida", 17))
	var direccion := _campo("", 60)
	direccion.placeholder_text = "por ejemplo 192.168.1.20"
	col.add_child(direccion)
	var entrar := func() -> void:
		Red.poner_nombre(nombre.text)
		var fallo := Red.nodo().unirse(direccion.text)
		_aviso_red.text = fallo if fallo != "" else "Conectando..."
	direccion.text_submitted.connect(func(_t: String) -> void: entrar.call())
	col.add_child(EstiloMenu.boton("Unirse", entrar, 220))
	_aviso_red = EstiloMenu.etiqueta(Red.ultimo_aviso, 16, EstiloMenu.ORO)
	Red.ultimo_aviso = ""
	_aviso_red.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_aviso_red)
	var ayuda := EstiloMenu.etiqueta("Para jugar con otros en tu mundo: entra en una partida de la isla, pulsa Esc y elige «Abrir a otros jugadores». Hasta %d jugadores.\n\nEn la misma red wifi funciona directamente. Por internet hace falta una red privada virtual (como Radmin VPN o Tailscale) o abrir el puerto UDP %d en el router." % [Red.MAX_JUGADORES, Red.PUERTO], 15, Color(1, 1, 1, 0.7))
	ayuda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(ayuda)
	direccion.grab_focus()


func _process(_delta: float) -> void:
	# Un intento fallido no cambia de pantalla: el motivo se enseña aquí.
	if Red.ultimo_aviso != "" and is_instance_valid(_aviso_red):
		_aviso_red.text = Red.ultimo_aviso
		Red.ultimo_aviso = ""


func _campo(texto: String, maximo: int) -> LineEdit:
	var c := LineEdit.new()
	c.text = texto
	c.max_length = maximo
	c.custom_minimum_size = Vector2(0, 40)
	c.add_theme_font_size_override("font_size", 18)
	return c


# =========================================================
# PARTIDAS GUARDADAS
# =========================================================

func _mostrar_partidas() -> void:
	var col := _limpiar_contenido("Partidas guardadas")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	lista_partidas = VBoxContainer.new()
	lista_partidas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista_partidas.add_theme_constant_override("separation", 8)
	scroll.add_child(lista_partidas)
	_llenar_partidas()


func _llenar_partidas() -> void:
	if lista_partidas == null:
		return
	for h in lista_partidas.get_children():
		h.queue_free()
	var lista := Partidas.listar()
	if lista.is_empty():
		lista_partidas.add_child(EstiloMenu.etiqueta("Todavía no hay partidas. Empieza una con «Nueva partida».", 17, Color(1, 1, 1, 0.7)))
		return
	for p in lista:
		lista_partidas.add_child(_fila_partida(p))


func _fila_partida(p: Dictionary) -> Control:
	var caja := PanelContainer.new()
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(0.13, 0.1, 0.08, 0.95)
	fondo.set_corner_radius_all(4)
	fondo.set_content_margin_all(8)
	caja.add_theme_stylebox_override("panel", fondo)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 12)
	caja.add_child(fila)

	var mini := TextureRect.new()
	mini.custom_minimum_size = Vector2(128, 72)
	mini.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mini.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mini.texture = Partidas.miniatura(p["ruta"])
	if mini.texture == null:
		var hueco := ColorRect.new()
		hueco.color = Color(0.2, 0.17, 0.13)
		hueco.set_anchors_preset(Control.PRESET_FULL_RECT)
		mini.add_child(hueco)
	fila.add_child(mini)

	var textos := VBoxContainer.new()
	textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	textos.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_child(textos)
	textos.add_child(EstiloMenu.etiqueta(p["nombre"], 20))
	if String(p["error"]) != "":
		textos.add_child(EstiloMenu.etiqueta(p["error"], 14, Color(1, 0.5, 0.45)))
	else:
		textos.add_child(EstiloMenu.etiqueta("Guardada: %s" % Partidas.fecha_legible(p["fecha"]), 14, Color(1, 1, 1, 0.75)))
		textos.add_child(EstiloMenu.etiqueta("%s  ·  %s jugados  ·  Semilla %d" % [NOMBRES_MUNDO[p["tipo"]] + (" (%s)" % String(Isla.TAMANOS[p["tamano"]][0]).to_lower() if p["tipo"] == "isla" and Isla.TAMANOS.has(p["tamano"]) else ""), Partidas.tiempo_legible(p["tiempo_jugado"]), p["semilla"]], 14, Color(1, 1, 1, 0.6)))

	var botones := VBoxContainer.new()
	botones.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_child(botones)
	var b_cargar := EstiloMenu.boton("Cargar", func() -> void: cargar_partida(p["ruta"]), 120)
	b_cargar.disabled = String(p["error"]) != ""
	botones.add_child(b_cargar)
	botones.add_child(EstiloMenu.boton("Eliminar", func() -> void: _pedir_eliminar(p), 120))
	return caja


func _pedir_eliminar(p: Dictionary) -> void:
	_ruta_a_eliminar = p["ruta"]
	confirmar.dialog_text = "¿Eliminar «%s»?\nSe borrarán la partida y su copia de seguridad.\nNo se puede deshacer." % p["nombre"]
	confirmar.popup_centered()


func _eliminar_confirmado() -> void:
	if _ruta_a_eliminar != "":
		Partidas.eliminar(_ruta_a_eliminar)
		_ruta_a_eliminar = ""
	_llenar_partidas()
	_actualizar_continuar()


func cargar_partida(ruta: String) -> void:
	var r := Guardado.leer(ruta)
	var datos: Dictionary = r["datos"]
	if datos.is_empty() or Guardado.obsoleta(datos):
		info_continuar.text = "   " + (Guardado.TEXTO_OBSOLETA if not datos.is_empty() else String(r["error"]))
		return
	Guardado.ruta = ruta
	Guardado.nombre_partida = String(datos.get("nombre", ruta.get_file().get_basename()))
	Guardado.tiempo_jugado = float(datos.get("tiempo_jugado", 0.0))
	# Se genera directamente el mundo de esa semilla (sin recargar dos veces).
	GeneradorMundo.semilla_pendiente = int(datos["semilla"])
	Isla.tamano_pendiente = Guardado.tamano_de(datos)
	_ir_al_mundo(Guardado.tipo_de(datos))


func _ir_al_mundo(tipo: String) -> void:
	cargando.visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file(Guardado.ESCENAS[tipo])


# =========================================================
# AJUSTES
# =========================================================

func _mostrar_ajustes() -> void:
	var col := _limpiar_contenido("Ajustes")
	col.add_child(EstiloMenu.etiqueta("Calidad gráfica (también con F3 durante el juego)", 17))
	col.add_child(EstiloMenu.selector_calidad(get_tree()))
	var explica := EstiloMenu.etiqueta("Baja: menos hierba, sin efectos caros y resolución 3D al 77 %.\nMedia: equilibrada (recomendada).\nAlta: toda la hierba, SSAO, niebla volumétrica y sombras de la fogata.", 15, Color(1, 1, 1, 0.7))
	explica.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(explica)
	col.add_child(EstiloMenu.etiqueta("Mostrar en pantalla (también en el menú de pausa)", 17))
	col.add_child(EstiloMenu.casillas_interfaz())
	var armas := EstiloMenu.boton("Todas las armas al nivel máximo", func() -> void: pass, 320)
	var al_pulsar := func() -> void:
		GestorPartida.armas_pendientes = true
		armas.text = "Las tendrás al entrar en la partida"
		armas.disabled = true
	armas.pressed.connect(al_pulsar)
	if GestorPartida.armas_pendientes:
		al_pulsar.call()
	col.add_child(armas)
	col.add_child(HSeparator.new())
	var carpeta := ProjectSettings.globalize_path(Partidas.carpeta)
	col.add_child(EstiloMenu.etiqueta("Las partidas se guardan en:", 15))
	var ruta := LineEdit.new()
	ruta.text = carpeta
	ruta.editable = false
	col.add_child(ruta)
	col.add_child(EstiloMenu.boton("Abrir la carpeta de partidas", func() -> void:
		Partidas.asegurar_carpeta()
		OS.shell_open(carpeta), 320))
