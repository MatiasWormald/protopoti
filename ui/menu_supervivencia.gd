class_name MenuSupervivencia
extends CanvasLayer
## Mochila y fabricación (tecla I, o E en el banco de trabajo / la fogata).
## Se construye por código; lo crea el jugador. El juego no se pausa (como en Valheim).
##
##   Izquierda: el cinturón (teclas 1-9) y la mochila. Todo se arrastra de una casilla a otra.
##              Clic = ver qué es (otro clic lo suelta) · clic derecho o doble clic = usar ·
##              Mayús + clic = pasar del cinturón a la mochila o al revés.
##   Derecha:   las recetas que conoces. Las Maestrías tienen su propia ventana (MenuMaestria, tecla K).

var jugador: Node  # el Jugador

const COLUMNAS := 9
## Filas que se ven sin desplazar la lista.
const FILAS := 4
const TAM_CASILLA := 54

const VERDE := "#9be07a"
const ROJO := "#ff7a6b"
const GRIS := "#b9b9b9"

var titulo: Label
var etiqueta_casillas: Label
var fila_cinturon: HBoxContainer
var cuadricula: GridContainer
## Las primeras son las del cinturón, en el mismo orden que Jugador.huecos.
var casillas: Array[Hueco] = []
var info_nombre: Label
var info_texto: RichTextLabel
var boton_usar: Button
var etiqueta_comida: Label
var titulo_fabricar: Label
var lista_recetas: VBoxContainer
var maestria: MenuMaestria
var _caja_info: PanelContainer
var _recoger: Button

## Hueco elegido, o -1.
var _seleccion := -1
var _estaciones_previas: Array[String] = []
var _t_revisar := 0.0


func _ready() -> void:
	add_to_group("ventanas")
	layer = 10
	visible = false
	_construir()
	maestria = MenuMaestria.new()
	maestria.jugador = get_parent()
	add_child(maestria)
	var iconos := Iconos.preparar(self)
	iconos.listos.connect(refrescar)
	iconos.listos.connect(func() -> void: jugador.hud.actualizar_cinturon())


func alternar() -> void:
	if visible:
		cerrar()
	else:
		abrir()


func abrir() -> void:
	if maestria.visible:
		maestria.cerrar()
	visible = true
	_seleccion = -1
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
	cabecera.add_child(_boton("Maestrías  (%s)" % Controles.tecla("maestria"), func() -> void: maestria.abrir()))

	var columnas := HBoxContainer.new()
	columnas.add_theme_constant_override("separation", 18)
	vertical.add_child(columnas)

	# ---- Izquierda: armas, mochila, detalles ----
	var izq := VBoxContainer.new()
	izq.add_theme_constant_override("separation", 8)
	columnas.add_child(izq)

	izq.add_child(_etiqueta("Cinturón", 16))
	fila_cinturon = HBoxContainer.new()
	fila_cinturon.add_theme_constant_override("separation", 5)
	izq.add_child(fila_cinturon)

	var fila_titulo := HBoxContainer.new()
	izq.add_child(fila_titulo)
	fila_titulo.add_child(_etiqueta("Mochila", 16))
	var hueco2 := Control.new()
	hueco2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila_titulo.add_child(hueco2)
	etiqueta_casillas = _etiqueta("", 15)
	etiqueta_casillas.modulate = Color(1, 1, 1, 0.6)
	fila_titulo.add_child(etiqueta_casillas)
	fila_titulo.add_child(_boton("Ordenar", func() -> void: jugador.ordenar_mochila()))

	cuadricula = GridContainer.new()
	cuadricula.columns = COLUMNAS
	cuadricula.add_theme_constant_override("h_separation", 5)
	cuadricula.add_theme_constant_override("v_separation", 5)
	var lista := ScrollContainer.new()
	lista.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lista.custom_minimum_size = Vector2(COLUMNAS * (TAM_CASILLA + 5) + 8, FILAS * (TAM_CASILLA + 5) - 5)
	izq.add_child(lista)
	lista.add_child(cuadricula)

	# Detalles del objeto elegido
	# Vacío hasta que eliges algo, pero con su sitio guardado: así la ventana no da saltos.
	var sitio_info := Control.new()
	sitio_info.custom_minimum_size = Vector2(0, 96)
	izq.add_child(sitio_info)
	var caja_info := PanelContainer.new()
	_caja_info = caja_info
	caja_info.set_anchors_preset(Control.PRESET_FULL_RECT)
	var fondo_info := StyleBoxFlat.new()
	fondo_info.bg_color = Color(0.12, 0.1, 0.08, 0.9)
	fondo_info.set_corner_radius_all(4)
	fondo_info.set_content_margin_all(10)
	caja_info.add_theme_stylebox_override("panel", fondo_info)
	sitio_info.add_child(caja_info)
	var fila_info := HBoxContainer.new()
	caja_info.add_child(fila_info)
	var textos := VBoxContainer.new()
	textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila_info.add_child(textos)
	info_nombre = _etiqueta("", 19)
	textos.add_child(info_nombre)
	info_texto = _texto_rico("")
	textos.add_child(info_texto)
	boton_usar = _boton("Usar", func() -> void:
		jugador.usar_hueco(_seleccion)
		refrescar())
	boton_usar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila_info.add_child(boton_usar)

	etiqueta_comida = _etiqueta("", 15)
	etiqueta_comida.modulate = Color(0.75, 0.95, 0.65)
	izq.add_child(etiqueta_comida)

	columnas.add_child(VSeparator.new())

	# ---- Derecha: fabricar ----
	var der := VBoxContainer.new()
	der.custom_minimum_size = Vector2(390, 0)
	der.add_theme_constant_override("separation", 8)
	columnas.add_child(der)
	var fila_fabricar := HBoxContainer.new()
	der.add_child(fila_fabricar)
	var fabricar := _etiqueta("Fabricar", 20)
	fabricar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila_fabricar.add_child(fabricar)
	_recoger = _boton("Recoger el banco", _recoger_banco)
	fila_fabricar.add_child(_recoger)
	titulo_fabricar = _etiqueta("", 15)
	titulo_fabricar.modulate = Color(1, 1, 1, 0.65)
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
	var estaciones: Array[String] = jugador.call("estaciones_cerca")
	_estaciones_previas = estaciones

	titulo.text = "Mochila"
	if "banco" in estaciones:
		titulo.text = "Banco de trabajo"
	elif "fogata" in estaciones:
		titulo.text = "Fogata"

	if casillas.is_empty():
		for i in jugador.CINTURON:
			_crear_casilla(fila_cinturon)
	if _seleccion >= 0 and jugador.hueco(_seleccion) == "":
		_seleccion = -1
	_llenar_huecos()
	_recoger.visible = _banco_mio() != null
	_llenar_recetas(jugador.call("materiales"), estaciones)
	_mostrar_info(_seleccion)
	_actualizar_texto_comida()


## La mochila crece con lo que lleves: siempre queda al menos una fila libre.
func _llenar_huecos() -> void:
	var llenos: int = jugador.huecos.size() - jugador.CINTURON
	var filas := maxi(FILAS, ceili(float(llenos) / COLUMNAS) + 1)
	while casillas.size() < jugador.CINTURON + filas * COLUMNAS:
		_crear_casilla(cuadricula)
	var en_mano: DatosArma = jugador._arma_actual()
	for h in casillas:
		h.visible = h.indice < jugador.CINTURON + filas * COLUMNAS
		var arma: DatosArma = jugador.arma_de(jugador.hueco(h.indice))
		h.actualizar(arma != null and arma == en_mano, h.indice == _seleccion)
	if jugador.mochila_ilimitada:
		etiqueta_casillas.text = "sin límite de espacio"
	else:
		etiqueta_casillas.text = "%d / %d casillas" % [jugador.casillas_usadas(), jugador.CASILLAS]


func _crear_casilla(padre: Control) -> void:
	var h := Hueco.crear(jugador, casillas.size(), TAM_CASILLA)
	h.pulsado.connect(_elegir)
	h.usado.connect(func(i: int) -> void:
		jugador.usar_hueco(i)
		refrescar())
	h.paso_rapido.connect(func(i: int) -> void: jugador.mover_rapido(i))
	casillas.append(h)
	padre.add_child(h)


func _elegir(i: int) -> void:
	_seleccion = -1 if i == _seleccion else i
	refrescar()


## El banco puesto por ti que tienes al lado (los de la base no se recogen).
func _banco_mio() -> Pieza:
	for p in jugador.get_tree().get_nodes_in_group("piezas"):
		var pieza := p as Pieza
		if pieza and pieza.datos.tipo == "banco" and not pieza.is_queued_for_deletion() \
		and pieza.global_position.distance_to(jugador.global_position) <= jugador.RADIO_ESTACION:
			return pieza
	return null


func _recoger_banco() -> void:
	var b := _banco_mio()
	if b:
		b.set_meta("de_objeto", true)
		jugador.constructor.desmontar_pieza(b)
		refrescar()


func _mostrar_info(i: int) -> void:
	var clave: String = jugador.hueco(i) if i >= 0 else ""
	var arma: DatosArma = jugador.arma_de(clave)
	var obj := Catalogo.objeto(clave) if clave != "" else null
	_caja_info.visible = arma != null or obj != null
	boton_usar.visible = arma != null or (obj != null and (obj.es_comida or obj.coloca != ""))
	boton_usar.text = "Equipar" if arma else ("Comer" if obj and obj.es_comida else "Colocar")
	if arma:
		info_nombre.text = arma.nombre
		var ligero := _danos(arma.combo_ligero)
		var pesado := _danos(arma.combo_pesado) if not arma.lanzable else "%d (lanzado)" % roundi(arma.dano_lanzamiento)
		if arma.escudo:
			var elegida: DatosArma = jugador.dominio.mezcla(arma)
			ligero = _dano_escudo(arma.escudo, elegida.combo_ligero)
			pesado = _dano_escudo(arma.escudo, elegida.combo_pesado)
		info_texto.text = "Golpe ligero: %s   ·   Pesado: %s   ·   Crítico ×%.1f\n[color=%s]Bloquea %d %%   ·   Velocidad al moverte %d %%[/color]" % [
			ligero, pesado,
			arma.multiplicador_critico, VERDE, roundi(arma.reduccion_bloqueo * 100.0), roundi(arma.multiplicador_velocidad * 100.0)]
		return
	if obj == null:
		return
	info_nombre.text = "%s  ×%d" % [obj.nombre, int(jugador.inventario.get(clave, 0))]
	var texto := obj.descripcion
	if obj.es_comida:
		texto += "\n[color=%s]+%d vida   +%d estamina   ·   %d min%s[/color]" % [
			VERDE, obj.vida, obj.estamina, roundi(obj.duracion / 60.0),
			("   ·   regenera %.1f vida/s" % obj.regen_vida) if obj.regen_vida > 0.0 else ""]
	info_texto.text = texto


## Lo que hace el escudo con el movimiento que has elegido.
static func _dano_escudo(d: DatosEscudo, combo: Array[DatosAtaque]) -> String:
	var a := combo[0]
	match a.tiro:
		"normal": return "%d-%d" % [roundi(d.dano_cerca), roundi(d.dano_lejos)]
		"rebotes": return "%d-%d (hasta %d enemigos)" % [roundi(d.dano_cerca * d.multiplicador_dano), roundi(d.dano_lejos * d.multiplicador_dano), d.rebotes_max]
		"gemelos": return "%d + %d" % [roundi(a.dano), roundi(a.dano)]
		"onda": return "%d + %d alrededor" % [roundi(a.dano), roundi(a.dano_estallido)]
		"orbita": return "%d por toque" % roundi(d.orbita_dano)
	return _danos(combo)


## "8-16": el golpe más flojo y el más fuerte de un combo.
static func _danos(combo: Array[DatosAtaque]) -> String:
	if combo.is_empty():
		return "—"
	var todos := combo.map(func(a: DatosAtaque) -> int: return roundi(a.dano))
	return str(todos.min()) if todos.min() == todos.max() else "%d-%d" % [todos.min(), todos.max()]


func _llenar_recetas(inventario: Dictionary, estaciones: Array[String]) -> void:
	for h in lista_recetas.get_children():
		h.queue_free()

	var nombres_est: Array[String] = []
	for e in estaciones:
		nombres_est.append(Catalogo.nombre_estacion(e))
	titulo_fabricar.text = "Cerca: " + (", ".join(nombres_est) if not nombres_est.is_empty() else "acércate a un banco o una fogata")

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
