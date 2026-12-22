class_name MenuSupervivencia
extends CanvasLayer
## Mochila y fabricación (tecla I, o E en el banco de trabajo / la fogata).
## Se construye por código; lo crea el jugador. El juego no se pausa (como en Valheim).
##
##   Izquierda: armas (clic = equipar) y la mochila en casillas de 8 x 4 con iconos.
##              Clic en una casilla = ver detalles. Clic derecho en comida = comer.
##   Derecha:   recetas que conoces; se fabrican junto a su estación.

var jugador: Node  # el Jugador

const COLUMNAS := 8
## Debe coincidir con CASILLAS del jugador (8 x 4).
const CASILLAS := 32
const TAM_CASILLA := 58

const VERDE := "#9be07a"
const ROJO := "#ff7a6b"
const GRIS := "#b9b9b9"

var titulo: Label
var etiqueta_casillas: Label
var fila_armas: HBoxContainer
var cuadricula: GridContainer
var casillas: Array[Dictionary] = []  # {panel, icono, letras, cantidad, fondo, tipo}
var info_nombre: Label
var info_texto: RichTextLabel
var boton_comer: Button
var etiqueta_comida: Label
var titulo_fabricar: Label
var lista_recetas: VBoxContainer

var _seleccion := ""
var _estaciones_previas: Array[String] = []
var _t_revisar := 0.0

var _estilo_casilla: StyleBoxFlat
var _estilo_seleccion: StyleBoxFlat


func _ready() -> void:
	layer = 10
	visible = false
	_construir()
	var iconos := Iconos.preparar(self)
	iconos.listos.connect(refrescar)


func alternar() -> void:
	if visible:
		cerrar()
	else:
		abrir()


func abrir() -> void:
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if jugador and not jugador.is_connected("inventario_cambiado", refrescar):
		jugador.connect("inventario_cambiado", refrescar)
	refrescar()


func cerrar() -> void:
	if not visible:
		return
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	if not visible or jugador == null:
		return
	_t_revisar -= delta
	if _t_revisar <= 0.0:
		_t_revisar = 0.4
		var estaciones: Array[String] = jugador.call("estaciones_cerca")
		if estaciones != _estaciones_previas:
			refrescar()
	_actualizar_texto_comida()


# =========================================================
# CONSTRUCCIÓN DE LA VENTANA
# =========================================================

func _construir() -> void:
	_estilo_casilla = StyleBoxFlat.new()
	_estilo_casilla.bg_color = Color(0.16, 0.13, 0.1, 0.95)
	_estilo_casilla.border_color = Color(0.32, 0.26, 0.18)
	_estilo_casilla.set_border_width_all(1)
	_estilo_casilla.set_corner_radius_all(4)
	_estilo_seleccion = _estilo_casilla.duplicate()
	_estilo_seleccion.border_color = Color(1, 0.8, 0.35)
	_estilo_seleccion.set_border_width_all(2)

	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centro)

	var panel := PanelContainer.new()
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(0.07, 0.06, 0.05, 1.0)
	fondo.border_color = Color(0.55, 0.42, 0.25)
	fondo.set_border_width_all(2)
	fondo.set_corner_radius_all(6)
	fondo.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", fondo)
	centro.add_child(panel)

	var vertical := VBoxContainer.new()
	vertical.add_theme_constant_override("separation", 10)
	panel.add_child(vertical)

	# Cabecera
	var cabecera := HBoxContainer.new()
	vertical.add_child(cabecera)
	titulo = _etiqueta("Mochila", 24)
	cabecera.add_child(titulo)
	var hueco := Control.new()
	hueco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cabecera.add_child(hueco)
	var ayuda := _etiqueta("Clic: detalles · Clic der.: comer · I / Esc: cerrar", 14)
	ayuda.modulate = Color(1, 1, 1, 0.55)
	cabecera.add_child(ayuda)

	var columnas := HBoxContainer.new()
	columnas.add_theme_constant_override("separation", 18)
	vertical.add_child(columnas)

	# ---- Izquierda: armas, mochila, detalles ----
	var izq := VBoxContainer.new()
	izq.add_theme_constant_override("separation", 8)
	columnas.add_child(izq)

	izq.add_child(_etiqueta("Armas  (teclas 1-5)", 16))
	fila_armas = HBoxContainer.new()
	fila_armas.add_theme_constant_override("separation", 6)
	izq.add_child(fila_armas)

	var fila_titulo := HBoxContainer.new()
	izq.add_child(fila_titulo)
	fila_titulo.add_child(_etiqueta("Mochila", 16))
	var hueco2 := Control.new()
	hueco2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila_titulo.add_child(hueco2)
	etiqueta_casillas = _etiqueta("", 15)
	fila_titulo.add_child(etiqueta_casillas)

	cuadricula = GridContainer.new()
	cuadricula.columns = COLUMNAS
	cuadricula.add_theme_constant_override("h_separation", 5)
	cuadricula.add_theme_constant_override("v_separation", 5)
	izq.add_child(cuadricula)
	for i in CASILLAS:
		casillas.append(_crear_casilla(i))

	# Detalles del objeto elegido
	var caja_info := PanelContainer.new()
	var fondo_info := StyleBoxFlat.new()
	fondo_info.bg_color = Color(0.12, 0.1, 0.08, 0.9)
	fondo_info.set_corner_radius_all(4)
	fondo_info.set_content_margin_all(10)
	caja_info.add_theme_stylebox_override("panel", fondo_info)
	caja_info.custom_minimum_size = Vector2(0, 96)
	izq.add_child(caja_info)
	var fila_info := HBoxContainer.new()
	caja_info.add_child(fila_info)
	var textos := VBoxContainer.new()
	textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila_info.add_child(textos)
	info_nombre = _etiqueta("", 19)
	textos.add_child(info_nombre)
	info_texto = _texto_rico("")
	textos.add_child(info_texto)
	boton_comer = _boton("Comer", _comer_seleccion)
	boton_comer.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila_info.add_child(boton_comer)

	etiqueta_comida = _etiqueta("", 15)
	etiqueta_comida.modulate = Color(0.75, 0.95, 0.65)
	izq.add_child(etiqueta_comida)

	columnas.add_child(VSeparator.new())

	# ---- Derecha: fabricar ----
	var der := VBoxContainer.new()
	der.custom_minimum_size = Vector2(390, 0)
	der.add_theme_constant_override("separation", 8)
	columnas.add_child(der)
	titulo_fabricar = _etiqueta("Fabricar", 19)
	titulo_fabricar.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	der.add_child(titulo_fabricar)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	der.add_child(scroll)
	lista_recetas = VBoxContainer.new()
	lista_recetas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista_recetas.add_theme_constant_override("separation", 6)
	scroll.add_child(lista_recetas)


func _crear_casilla(indice: int) -> Dictionary:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(TAM_CASILLA, TAM_CASILLA)
	panel.add_theme_stylebox_override("panel", _estilo_casilla)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	cuadricula.add_child(panel)

	var capa := Control.new()
	capa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(capa)

	var icono := TextureRect.new()
	icono.set_anchors_preset(Control.PRESET_FULL_RECT)
	icono.offset_left = 4
	icono.offset_top = 4
	icono.offset_right = -4
	icono.offset_bottom = -4
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(icono)

	# Si aún no hay icono, se ven las primeras letras del nombre.
	var letras := Label.new()
	letras.set_anchors_preset(Control.PRESET_FULL_RECT)
	letras.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letras.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letras.add_theme_font_size_override("font_size", 15)
	letras.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(letras)

	var cantidad := Label.new()
	cantidad.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cantidad.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	cantidad.grow_vertical = Control.GROW_DIRECTION_BEGIN
	cantidad.offset_right = -4
	cantidad.offset_bottom = -1
	cantidad.add_theme_font_size_override("font_size", 14)
	cantidad.add_theme_color_override("font_outline_color", Color.BLACK)
	cantidad.add_theme_constant_override("outline_size", 4)
	cantidad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(cantidad)

	var datos := {"panel": panel, "icono": icono, "letras": letras, "cantidad": cantidad, "tipo": ""}
	panel.gui_input.connect(_clic_casilla.bind(indice))
	panel.mouse_entered.connect(func() -> void: _mostrar_info(String(casillas[indice]["tipo"])))
	panel.mouse_exited.connect(func() -> void: _mostrar_info(_seleccion))
	return datos


func _etiqueta(texto: String, tam: int) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	return l


func _boton(texto: String, accion: Callable, activo: bool = true) -> Button:
	var b := Button.new()
	b.text = texto
	b.disabled = not activo
	# Sin foco: así Espacio/Enter siguen siendo del jugador y no pulsan el botón.
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(92, 0)
	b.pressed.connect(accion)
	return b


func _texto_rico(bbcode: String) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.text = bbcode
	return r


func _icono_pequeno(tex: Texture2D, tam: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.custom_minimum_size = Vector2(tam, tam)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


# =========================================================
# CONTENIDO
# =========================================================

func refrescar() -> void:
	if jugador == null or cuadricula == null:
		return
	var inventario: Dictionary = jugador.get("inventario")
	var estaciones: Array[String] = jugador.call("estaciones_cerca")
	_estaciones_previas = estaciones

	titulo.text = "Mochila"
	if "banco" in estaciones:
		titulo.text = "Banco de trabajo"
	elif "fogata" in estaciones:
		titulo.text = "Fogata"

	_llenar_armas()
	_llenar_casillas(inventario)
	_llenar_recetas(jugador.call("materiales"), estaciones)
	if _seleccion != "" and not inventario.has(_seleccion):
		_seleccion = ""
	_mostrar_info(_seleccion)
	_actualizar_texto_comida()


## Reparte el inventario en casillas: materiales, luego comida, luego herramientas;
## cada tipo ocupa tantas casillas como pilas llenas tenga.
func pilas_ordenadas(inventario: Dictionary) -> Array:
	var tipos := inventario.keys()
	tipos.sort_custom(func(a, b) -> bool:
		var ca := _categoria(a)
		var cb := _categoria(b)
		return ca < cb if ca != cb else Catalogo.nombre(a) < Catalogo.nombre(b))
	var pilas: Array = []
	for tipo in tipos:
		var n := int(inventario[tipo])
		var p: int = jugador.call("pila_de", tipo)
		while n > 0:
			pilas.append([tipo, mini(n, p)])
			n -= p
	return pilas


func _categoria(tipo: String) -> int:
	var obj := Catalogo.objeto(tipo)
	if obj == null:
		return 3
	if obj.unico:
		return 2
	return 1 if obj.es_comida else 0


func _llenar_casillas(inventario: Dictionary) -> void:
	var pilas := pilas_ordenadas(inventario)
	etiqueta_casillas.text = "%d / %d casillas" % [mini(pilas.size(), casillas.size()), casillas.size()]
	etiqueta_casillas.modulate = Color(1, 0.55, 0.45) if pilas.size() >= casillas.size() else Color(1, 1, 1, 0.75)
	for i in casillas.size():
		var c := casillas[i]
		var icono: TextureRect = c["icono"]
		var letras: Label = c["letras"]
		var cantidad: Label = c["cantidad"]
		var panel: PanelContainer = c["panel"]
		if i < pilas.size():
			var tipo: String = pilas[i][0]
			var n: int = pilas[i][1]
			c["tipo"] = tipo
			var tex := Iconos.de(tipo)
			icono.texture = tex
			letras.text = "" if tex else Catalogo.nombre(tipo).substr(0, 3)
			cantidad.text = str(n) if n > 1 or jugador.call("pila_de", tipo) > 1 else ""
			panel.tooltip_text = Catalogo.nombre(tipo)
			panel.add_theme_stylebox_override("panel", _estilo_seleccion if tipo == _seleccion else _estilo_casilla)
		else:
			c["tipo"] = ""
			icono.texture = null
			letras.text = ""
			cantidad.text = ""
			panel.tooltip_text = ""
			panel.add_theme_stylebox_override("panel", _estilo_casilla)


func _llenar_armas() -> void:
	for h in fila_armas.get_children():
		h.queue_free()
	var armas: Array = jugador.get("armas")
	var actual := int(jugador.get("indice_arma"))
	for i in armas.size():
		var arma: DatosArma = armas[i]
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(TAM_CASILLA, TAM_CASILLA)
		panel.add_theme_stylebox_override("panel", _estilo_seleccion if i == actual else _estilo_casilla)
		panel.tooltip_text = "%s (tecla %d)" % [arma.nombre, i + 1]
		panel.mouse_filter = Control.MOUSE_FILTER_STOP
		var capa := Control.new()
		capa.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(capa)
		var tex := Iconos.de("arma:" + arma.resource_path)
		if tex:
			var t := _icono_pequeno(tex, TAM_CASILLA - 8)
			t.set_anchors_preset(Control.PRESET_FULL_RECT)
			t.offset_left = 4; t.offset_top = 4; t.offset_right = -4; t.offset_bottom = -4
			capa.add_child(t)
		else:
			var l := _etiqueta(arma.nombre.substr(0, 5), 13)
			l.set_anchors_preset(Control.PRESET_FULL_RECT)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			capa.add_child(l)
		var num := _etiqueta(str(i + 1), 13)
		num.position = Vector2(5, 2)
		num.add_theme_color_override("font_outline_color", Color.BLACK)
		num.add_theme_constant_override("outline_size", 4)
		capa.add_child(num)
		panel.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				jugador.call("_equipar", i)
				_llenar_armas())
		fila_armas.add_child(panel)


func _clic_casilla(ev: InputEvent, indice: int) -> void:
	if not (ev is InputEventMouseButton and ev.pressed):
		return
	var tipo := String(casillas[indice]["tipo"])
	if tipo == "":
		return
	var boton := (ev as InputEventMouseButton).button_index
	if boton == MOUSE_BUTTON_LEFT:
		_seleccion = tipo
		refrescar()
	elif boton == MOUSE_BUTTON_RIGHT:
		var obj := Catalogo.objeto(tipo)
		if obj and obj.es_comida:
			jugador.call("comer", tipo)


func _comer_seleccion() -> void:
	if _seleccion != "":
		jugador.call("comer", _seleccion)


func _mostrar_info(tipo: String) -> void:
	if info_nombre == null:
		return
	var obj := Catalogo.objeto(tipo) if tipo != "" else null
	if obj == null:
		info_nombre.text = ""
		info_texto.text = "[color=%s]Pasa el ratón por una casilla para ver qué es.[/color]" % GRIS
		boton_comer.visible = false
		return
	var inventario: Dictionary = jugador.get("inventario")
	info_nombre.text = "%s  ×%d" % [obj.nombre, int(inventario.get(tipo, 0))]
	var texto := obj.descripcion
	if obj.es_comida:
		texto += "\n[color=%s]+%d vida   +%d estamina   ·   %d min%s[/color]" % [
			VERDE, obj.vida, obj.estamina, roundi(obj.duracion / 60.0),
			("   ·   regenera %.1f vida/s" % obj.regen_vida) if obj.regen_vida > 0.0 else ""]
	info_texto.text = texto
	boton_comer.visible = obj.es_comida and tipo == _seleccion


func _llenar_recetas(inventario: Dictionary, estaciones: Array[String]) -> void:
	for h in lista_recetas.get_children():
		h.queue_free()

	var nombres_est: Array[String] = []
	for e in estaciones:
		nombres_est.append(Catalogo.nombre_estacion(e))
	titulo_fabricar.text = "Fabricar  ·  " + (", ".join(nombres_est) if not nombres_est.is_empty() else "acércate a un banco o una fogata")

	var recetas: Array[DatosReceta] = jugador.call("recetas_visibles")
	if recetas.is_empty():
		lista_recetas.add_child(_texto_rico("[color=%s]Todavía no conoces ninguna receta. Recoge materiales: cada uno nuevo desbloquea las recetas que lo usan.[/color]" % GRIS))
		return

	var armas: Array = jugador.get("armas")
	var sin_limite: bool = jugador.get("materiales_ilimitados")
	for r in recetas:
		var motivo := Catalogo.motivo_no_fabricable(r, inventario, estaciones, armas)
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 8)

		var tex := Iconos.de("arma:" + r.arma.resource_path) if r.arma else Iconos.de(r.resultado)
		fila.add_child(_icono_pequeno(tex, 44))

		var partes: Array[String] = []
		for id in r.ingredientes:
			var tengo := int(inventario.get(id, 0))
			var necesito: int = r.ingredientes[id]
			partes.append("[color=%s]%s %s/%d[/color]" % [VERDE if tengo >= necesito else ROJO, Catalogo.nombre(id), "∞" if sin_limite else str(tengo), necesito])
		var texto := "[b]%s[/b]" % r.nombre
		if r.arma:
			texto += "  [color=#f0c060](arma)[/color]"
		else:
			var datos := Catalogo.objeto(r.resultado)
			if datos and datos.es_comida:
				texto += "  [color=%s][font_size=13]+%d vida +%d est.[/font_size][/color]" % [VERDE, datos.vida, datos.estamina]
		texto += "\n[font_size=14]" + "   ".join(partes) + "[/font_size]"
		if r.estacion != "":
			texto += "\n[font_size=13][color=%s]En: %s[/color][/font_size]" % [VERDE if r.estacion in estaciones else ROJO, Catalogo.nombre_estacion(r.estacion)]
		fila.add_child(_texto_rico(texto))

		var b := _boton("Fabricar", Callable(jugador, "fabricar").bind(r), motivo == "")
		b.tooltip_text = motivo
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(b)
		lista_recetas.add_child(fila)


func _actualizar_texto_comida() -> void:
	if jugador == null or etiqueta_comida == null:
		return
	var estomago: Estomago = jugador.get("estomago")
	etiqueta_comida.text = "Comida %d/%d   ·   Vida máx. %d   ·   Estamina máx. %d" % [
		estomago.ranuras.size() if estomago else 0, Estomago.RANURAS,
		roundi(jugador.get("vida_max")), roundi(jugador.get("estamina_max"))]
