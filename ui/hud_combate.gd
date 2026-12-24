class_name HudCombate
extends CanvasLayer
## HUD simple de combate: barra de estamina, arma equipada y último golpe.
## Se construye por código, el jugador lo crea solo.

var jugador: Node
## Las 9 casillas de abajo (teclas 1-9).
var cinturon: HBoxContainer

var barra_estamina: ProgressBar
var barra_vida: ProgressBar
var destello_dano: ColorRect
var etiqueta_arma: Label
var etiqueta_golpe: Label
var tiempo_golpe := 0.0

# Supervivencia
var caja_inventario: VBoxContainer
## Hora, minimapa e inventario, arriba a la derecha.
var columna_derecha: VBoxContainer
var caja_avisos: VBoxContainer
var etiqueta_hora: Label

# Comida activa (3 ranuras encima de la vida)
var estomago: Estomago
var caja_comidas: HBoxContainer
var _ranuras_ui: Array[Dictionary] = []
var _t := 0.0
var _ayuda: Label
var etiqueta_interaccion: Label

@export_group("Barras de vida y estamina")
## Píxeles de largo por cada punto de máximo. La barra crece cuando sube
## el máximo (comida, mejoras futuras), como en Valheim.
@export var px_por_punto: float = 1.6
## Largo mínimo y máximo de las barras, en píxeles.
@export var largo_minimo: float = 60.0
@export var largo_maximo: float = 340.0
@export var alto_barra_vida: float = 9.0
@export var alto_barra_estamina: float = 6.0


func _ready() -> void:

	# Viñeta roja al recibir daño
	destello_dano = ColorRect.new()
	destello_dano.color = Color(0.8, 0, 0, 0)
	destello_dano.set_anchors_preset(Control.PRESET_FULL_RECT)
	destello_dano.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(destello_dano)

	var raiz := MarginContainer.new()
	raiz.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	raiz.grow_vertical = Control.GROW_DIRECTION_BEGIN
	raiz.add_theme_constant_override("margin_left", 24)
	raiz.add_theme_constant_override("margin_bottom", 24)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(raiz)

	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 6)
	raiz.add_child(caja)

	etiqueta_golpe = Label.new()
	etiqueta_golpe.add_theme_font_size_override("font_size", 18)
	etiqueta_golpe.modulate = Color(1, 0.85, 0.4)
	caja.add_child(etiqueta_golpe)

	etiqueta_arma = Label.new()
	etiqueta_arma.add_theme_font_size_override("font_size", 22)
	caja.add_child(etiqueta_arma)

	caja_comidas = HBoxContainer.new()
	caja_comidas.add_theme_constant_override("separation", 6)
	caja.add_child(caja_comidas)
	for i in Estomago.RANURAS:
		_ranuras_ui.append(_crear_ranura_comida())

	barra_vida = _crear_barra(Color(0.8, 0.15, 0.15), alto_barra_vida)
	caja.add_child(barra_vida)
	barra_estamina = _crear_barra(Color(0.95, 0.8, 0.2), alto_barra_estamina)
	caja.add_child(barra_estamina)

	# Solo se ven cuando el clima aprieta.
	barra_frio = _crear_barra(Color(0.45, 0.75, 1.0), 6.0)
	barra_calor = _crear_barra(Color(1.0, 0.45, 0.15), 6.0)
	etiqueta_clima = Label.new()
	etiqueta_clima.add_theme_font_size_override("font_size", 13)
	for control: Control in [barra_frio, barra_calor, etiqueta_clima]:
		control.visible = false
		caja.add_child(control)

	_crear_panel_supervivencia()
	_crear_cinturon()
	var espera := EsperaGolpe.new()
	espera.jugador = jugador
	add_child(espera)

	# "E: abrir puerta" en el centro, algo por debajo de la mira.
	etiqueta_interaccion = Label.new()
	etiqueta_interaccion.set_anchors_preset(Control.PRESET_CENTER)
	etiqueta_interaccion.grow_horizontal = Control.GROW_DIRECTION_BOTH
	etiqueta_interaccion.position.y += 60
	etiqueta_interaccion.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta_interaccion.add_theme_font_size_override("font_size", 20)
	etiqueta_interaccion.add_theme_color_override("font_outline_color", Color.BLACK)
	etiqueta_interaccion.add_theme_constant_override("outline_size", 5)
	etiqueta_interaccion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(etiqueta_interaccion)

	_ayuda = Label.new()
	_ayuda.add_theme_font_size_override("font_size", 13)
	_ayuda.modulate = Color(1, 1, 1, 0.6)
	caja.add_child(_ayuda)
	escribir_ayuda()

	var ojo := IndicadorSigilo.new()
	ojo.jugador = jugador
	add_child(ojo)


## La línea de abajo, con las teclas que tenga puestas cada uno.
func escribir_ayuda() -> void:
	_ayuda.visible = Opciones.ver("ver_ayuda")
	var partes: Array[String] = []
	for p: Array in [["attack", "ligero"], ["heavy_attack", "pesado"], ["dodge", "dash"], ["block", "bloquear"], ["crouch", "agacharse"],
	["lock_on", "fijar"], ["arma_siguiente", "arma"], ["inventario", "mochila"], ["mapa", "mapa"], ["construir", "construir"], ["interactuar", "usar"]]:
		partes.append("%s: %s" % [Controles.tecla(p[0], true), p[1]])
	partes.insert(4, "%s+%s: rodar" % [Controles.tecla("block", true), Controles.tecla("jump", true)])
	_ayuda.text = " · ".join(partes)


func _process(delta: float) -> void:
	_t += delta
	_actualizar_comidas()
	# Con la mochila abierta ya se ve ahí, y al construir los números eligen la pieza.
	cinturon.visible = not jugador.menu.visible and not jugador.constructor.activo
	if tiempo_golpe > 0.0:
		tiempo_golpe -= delta
		if tiempo_golpe <= 0.0:
			etiqueta_golpe.text = ""


func set_estamina(valor: float, maximo: float) -> void:
	_ajustar_largo(barra_estamina, maximo)
	barra_estamina.max_value = maximo
	barra_estamina.value = valor


var _mira: Panel


## Punto en el centro de la pantalla para apuntar (armas que se lanzan).
func set_mira(mostrar: bool) -> void:
	if _mira == null:
		_mira = Panel.new()
		var estilo := StyleBoxFlat.new()
		estilo.bg_color = Color(1, 1, 1, 0.85)
		estilo.border_color = Color(0, 0, 0, 0.6)
		estilo.set_border_width_all(1)
		estilo.set_corner_radius_all(4)
		_mira.add_theme_stylebox_override("panel", estilo)
		_mira.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_mira.set_anchors_preset(Control.PRESET_CENTER)
		_mira.offset_left = -4.0
		_mira.offset_top = -4.0
		_mira.offset_right = 4.0
		_mira.offset_bottom = 4.0
		add_child(_mira)
	_mira.visible = mostrar


func set_arma(nombre: String) -> void:
	etiqueta_arma.text = nombre
	actualizar_cinturon()


var _grande: Label
var _tween_grande: Tween


## Aviso importante, arriba en el centro, durante unos segundos.
func avisar(texto: String) -> void:
	if _grande == null:
		_grande = EstiloMenu.etiqueta("", 22, EstiloMenu.ORO)
		_grande.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_grande.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_grande.position.y = 150
		_grande.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_grande.add_theme_constant_override("outline_size", 8)
		_grande.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
		add_child(_grande)
	_grande.text = texto
	if _tween_grande:
		_tween_grande.kill()
	_grande.modulate.a = 0.0
	_tween_grande = create_tween()
	_tween_grande.tween_property(_grande, "modulate:a", 1.0, 0.3)
	_tween_grande.tween_interval(5.0)
	_tween_grande.tween_property(_grande, "modulate:a", 0.0, 1.0)


func _crear_cinturon() -> void:
	cinturon = HBoxContainer.new()
	cinturon.add_theme_constant_override("separation", 4)
	cinturon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cinturon.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	cinturon.grow_horizontal = Control.GROW_DIRECTION_BOTH
	cinturon.grow_vertical = Control.GROW_DIRECTION_BEGIN
	cinturon.offset_bottom = -50
	add_child(cinturon)
	for i in jugador.CINTURON:
		cinturon.add_child(Hueco.crear(jugador, i, 46, false))
	jugador.inventario_cambiado.connect(actualizar_cinturon)


## Marca el arma que llevas en la mano.
func actualizar_cinturon() -> void:
	var en_mano: DatosArma = jugador._arma_actual()
	for h: Hueco in cinturon.get_children():
		h.actualizar(en_mano != null and jugador.arma_de(jugador.hueco(h.indice)) == en_mano)


func mostrar_golpe(texto: String) -> void:
	etiqueta_golpe.text = texto
	tiempo_golpe = 1.0


func set_vida(valor: float, maximo: float) -> void:
	_ajustar_largo(barra_vida, maximo)
	barra_vida.max_value = maximo
	barra_vida.value = valor


var _panel_dificultad: PanelContainer
var _texto_dificultad: RichTextLabel
var _dificultad_anterior := ""


## Nivel de cada tier (Dificultad.resumen). Lista vacía = escondido. `donde` = bioma actual.
func set_dificultad(lineas: Array, donde: BiomeData) -> void:
	if _panel_dificultad == null:
		_panel_dificultad = PanelContainer.new()
		var fondo := StyleBoxFlat.new()
		fondo.bg_color = Color(0, 0, 0, 0.45)
		fondo.set_corner_radius_all(4)
		fondo.set_content_margin_all(8)
		_panel_dificultad.add_theme_stylebox_override("panel", fondo)
		_panel_dificultad.position = Vector2(16, 76)
		_panel_dificultad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_panel_dificultad)
		_texto_dificultad = RichTextLabel.new()
		_texto_dificultad.bbcode_enabled = true
		_texto_dificultad.fit_content = true
		_texto_dificultad.scroll_active = false
		_texto_dificultad.autowrap_mode = TextServer.AUTOWRAP_OFF
		_texto_dificultad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_texto_dificultad.add_theme_font_size_override("normal_font_size", 14)
		_texto_dificultad.add_theme_font_size_override("bold_font_size", 14)
		_panel_dificultad.add_child(_texto_dificultad)
	_panel_dificultad.visible = not lineas.is_empty()
	if lineas.is_empty():
		return
	var texto := "[color=#ffcc59][b]Dificultad[/b][/color]"
	for l: Dictionary in lineas:
		var aqui: bool = donde != null and (donde.special if l["especial"] else (not donde.special and donde.tier == l["tier"]))
		var n: Vector2i = l["nivel"]
		var fila := "%s   %s  (%d %%)" % [l["nombre"], Dificultad.texto_nivel(n), roundi(Dificultad.multiplicador(n) * 100.0)]
		if l["jefes"] > 0:
			fila += "   jefes %d/%d" % [l["muertos"], l["jefes"]]
		texto += "\n" + ("[b]▶ %s[/b]" % fila if aqui else "[color=#ffffffb0]    %s[/color]" % fila)
	# Solo se reescribe si cambia: se llama en cada fotograma.
	if texto != _dificultad_anterior:
		_dificultad_anterior = texto
		_texto_dificultad.text = texto


var barra_frio: ProgressBar
var barra_calor: ProgressBar
var etiqueta_clima: Label


## Frío, calor y mojado, de 0 a 100.
func set_clima(frio: float, calor: float, mojado: float) -> void:
	barra_frio.value = frio
	barra_frio.visible = frio > 2.0
	barra_calor.value = calor
	barra_calor.visible = calor > 2.0
	var partes: Array[String] = []
	if frio > 2.0:
		partes.append("Frío %d%%" % roundi(frio))
	if calor > 2.0:
		partes.append("Calor %d%%" % roundi(calor))
	if mojado > 25.0:
		partes.append("Mojado")
	etiqueta_clima.text = "  ·  ".join(partes)
	etiqueta_clima.visible = not partes.is_empty()


## El minimapa va justo debajo de la hora.
func poner_minimapa(m: Control) -> void:
	columna_derecha.add_child(m)
	columna_derecha.move_child(m, etiqueta_hora.get_index() + 1)


func mostrar_dano() -> void:
	destello_dano.color.a = 0.35
	var tween := create_tween()
	tween.tween_property(destello_dano, "color:a", 0.0, 0.4)


# =========================================================
# SUPERVIVENCIA
# =========================================================

func _crear_panel_supervivencia() -> void:
	var esquina := MarginContainer.new()
	esquina.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	esquina.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	esquina.add_theme_constant_override("margin_right", 24)
	esquina.add_theme_constant_override("margin_top", 20)
	esquina.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(esquina)

	var columna := VBoxContainer.new()
	columna.alignment = BoxContainer.ALIGNMENT_END
	columna.add_theme_constant_override("separation", 4)
	esquina.add_child(columna)

	etiqueta_hora = Label.new()
	etiqueta_hora.add_theme_font_size_override("font_size", 22)
	etiqueta_hora.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	columna.add_child(etiqueta_hora)
	columna_derecha = columna

	caja_inventario = VBoxContainer.new()
	columna.add_child(caja_inventario)

	# Avisos de "+3 Madera" a la derecha, a media altura.
	var medio := MarginContainer.new()
	medio.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	medio.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	medio.add_theme_constant_override("margin_right", 40)
	medio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(medio)
	caja_avisos = VBoxContainer.new()
	caja_avisos.alignment = BoxContainer.ALIGNMENT_END
	medio.add_child(caja_avisos)


func nombre_objeto(tipo: String) -> String:
	return Catalogo.nombre(tipo)


# ---- Comida ----

func _crear_ranura_comida() -> Dictionary:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(104, 0)
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(0, 0, 0, 0.45)
	fondo.set_corner_radius_all(4)
	fondo.content_margin_left = 6
	fondo.content_margin_right = 6
	fondo.content_margin_top = 3
	fondo.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", fondo)
	caja_comidas.add_child(panel)

	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 2)
	panel.add_child(columna)

	var etiqueta := Label.new()
	etiqueta.add_theme_font_size_override("font_size", 12)
	etiqueta.clip_text = true
	columna.add_child(etiqueta)

	var barra := ProgressBar.new()
	barra.custom_minimum_size = Vector2(0, 5)
	barra.show_percentage = false
	barra.max_value = 1.0
	var relleno := StyleBoxFlat.new()
	relleno.bg_color = Color(0.55, 0.85, 0.35)
	barra.add_theme_stylebox_override("fill", relleno)
	columna.add_child(barra)

	return {"panel": panel, "etiqueta": etiqueta, "barra": barra}


func _actualizar_comidas() -> void:
	var ranuras: Array[Dictionary] = estomago.ranuras if estomago else ([] as Array[Dictionary])
	for i in _ranuras_ui.size():
		var ui := _ranuras_ui[i]
		var etiqueta: Label = ui["etiqueta"]
		var barra: ProgressBar = ui["barra"]
		var panel: PanelContainer = ui["panel"]
		if i < ranuras.size():
			var r := ranuras[i]
			var datos: DatosObjeto = r["datos"]
			var fr := estomago.fraccion(r)
			etiqueta.text = datos.nombre
			barra.value = fr
			barra.visible = true
			# Parpadea cuando se acaba: ya puedes volver a comer.
			var aviso := fr <= Estomago.AVISO
			panel.modulate.a = (0.55 + 0.45 * absf(sin(_t * 5.0))) if aviso else 1.0
		else:
			etiqueta.text = "— sin comer —"
			barra.visible = false
			panel.modulate.a = 0.5


## La mochila ya tiene su propia ventana (tecla I): aquí solo se ve la hora y los avisos.
## Pon esto a true para volver a ver la lista arriba a la derecha.
var mostrar_lista_inventario := false


func set_inventario(inventario: Dictionary) -> void:
	caja_inventario.visible = mostrar_lista_inventario
	if not mostrar_lista_inventario:
		return
	for hijo in caja_inventario.get_children():
		hijo.queue_free()
	var claves := inventario.keys()
	claves.sort()
	for tipo in claves:
		var fila := Label.new()
		fila.text = "%s  %d" % [nombre_objeto(tipo), inventario[tipo]]
		fila.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		fila.add_theme_font_size_override("font_size", 17)
		fila.add_theme_color_override("font_outline_color", Color.BLACK)
		fila.add_theme_constant_override("outline_size", 4)
		caja_inventario.add_child(fila)


## Aviso temporal al recoger algo: "+1 Madera (7)".
func mostrar_recogida(tipo: String, cantidad: int, total: int) -> void:
	var aviso := Label.new()
	aviso.text = "+%d %s  (%d)" % [cantidad, nombre_objeto(tipo), total]
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	aviso.add_theme_font_size_override("font_size", 20)
	aviso.add_theme_color_override("font_color", Color(0.95, 0.9, 0.6))
	aviso.add_theme_color_override("font_outline_color", Color.BLACK)
	aviso.add_theme_constant_override("outline_size", 5)
	caja_avisos.add_child(aviso)
	if caja_avisos.get_child_count() > 6:
		caja_avisos.get_child(0).queue_free()
	var tween := aviso.create_tween()
	tween.tween_interval(1.6)
	tween.tween_property(aviso, "modulate:a", 0.0, 0.5)
	tween.tween_callback(aviso.queue_free)


func set_interaccion(texto: String) -> void:
	if etiqueta_interaccion and etiqueta_interaccion.text != texto:
		etiqueta_interaccion.text = texto


func set_hora(texto: String, de_noche: bool) -> void:
	etiqueta_hora.text = ("☾ " if de_noche else "☀ ") + texto


## Barra fina con fondo oscuro y borde, que no se estira con el contenedor.
func _crear_barra(color: Color, alto: float) -> ProgressBar:
	var barra := ProgressBar.new()
	barra.show_percentage = false
	barra.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	barra.custom_minimum_size = Vector2(largo_minimo, alto)
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(0, 0, 0, 0.55)
	fondo.border_color = Color(0, 0, 0, 0.8)
	fondo.set_border_width_all(1)
	fondo.set_corner_radius_all(2)
	barra.add_theme_stylebox_override("background", fondo)
	var relleno := StyleBoxFlat.new()
	relleno.bg_color = color
	relleno.set_corner_radius_all(2)
	barra.add_theme_stylebox_override("fill", relleno)
	return barra


func _ajustar_largo(barra: ProgressBar, maximo: float) -> void:
	var largo := clampf(maximo * px_por_punto, largo_minimo, largo_maximo)
	if not is_equal_approx(barra.custom_minimum_size.x, largo):
		barra.custom_minimum_size.x = largo
		barra.size.x = largo
