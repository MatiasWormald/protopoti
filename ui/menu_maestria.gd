class_name MenuMaestria
extends CanvasLayer
## Maestrías, a pantalla completa (tecla K o desde la mochila). Lo crea MenuSupervivencia.
##
##   Izquierda: todas las armas con su nivel.
##   Centro:    el personaje haciendo el movimiento elegido, y su ficha: qué hace, cuánto pega, cuánto cansa.
##   Derecha:   el camino de niveles, los estilos y cada movimiento con su tecla.
##
## Un clic en un movimiento lo enseña y, si ya lo tienes, lo pone. Los que faltan también se pueden ver.

const ORO := EstiloMenu.ORO
const GRIS := Color(1, 1, 1, 0.6)
const VERDE := Color(0.61, 0.88, 0.48)
const ROJO := Color(1.0, 0.48, 0.42)
const FICHA := Color(0.12, 0.098, 0.075, 0.96)
const MARGEN := 22

## Ranura -> teclas, en orden. Lo que no es una acción se escribe tal cual.
const TECLAS := {
	"ligero": ["attack"], "pesado": ["heavy_attack"], "remate": ["attack", "attack", "heavy_attack"],
	"corriendo": ["run", "attack"], "aereo": ["jump", "attack"], "doble_salto": ["jump", "jump", "attack"],
	"bloqueo": ["block", "attack"], "bloqueo_pesado": ["block", "heavy_attack"], "esquiva": ["dodge", "attack"],
	"contra": ["Parada", "attack"], "sigilo": ["crouch", "attack"],
}
const TITULOS := {
	"ligero": "Combo ligero", "pesado": "Golpe pesado", "remate": "Remate", "corriendo": "A la carrera", "aereo": "En el aire",
	"doble_salto": "Doble salto", "bloqueo": "Bloqueando, ligero", "bloqueo_pesado": "Bloqueando, pesado", "esquiva": "Tras esquivar",
	"contra": "Tras una parada", "sigilo": "Agachado",
}

var jugador: Node
var _arma: DatosArma
## Lo que se está mirando: ranura y mejora (null = el movimiento de siempre).
var _ranura := "ligero"
var _mejora: MejoraMaestria

var _lista: VBoxContainer
var _titulo: Label
var _nivel: Label
var _falta: Label
var _camino: CaminoMaestria
var _estilos: HBoxContainer
var _movimientos: GridContainer
var _visor: VisorMovimiento
var _nombre: Label
var _teclas: HBoxContainer
var _paso: Label
var _descripcion: Label
var _barras: GridContainer
var _efectos: HFlowContainer
var _boton: Button
var _prueba: Button


func _ready() -> void:
	add_to_group("ventanas")
	layer = 11
	visible = false


func alternar() -> void:
	if visible:
		cerrar()
	else:
		abrir()


func abrir(arma: DatosArma = null) -> void:
	if jugador.muerto:
		return
	# Hasta que no se usa no se monta: lleva dentro un personaje entero.
	if _lista == null:
		_construir()
		jugador.dominio.cambio.connect(func() -> void:
			if visible:
				refrescar())
	jugador.menu.cerrar()
	if jugador.constructor.activo:
		jugador.constructor.salir()
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_elegir_arma(arma if arma else jugador._arma_actual())


func cerrar() -> void:
	if not visible:
		return
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# =========================================================
# LA VENTANA
# =========================================================

func _construir() -> void:
	var oscuro := ColorRect.new()
	oscuro.color = Color(0.02, 0.016, 0.012, 0.88)
	oscuro.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(oscuro)
	var marco := MarginContainer.new()
	marco.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Ningún clic pasa al juego de detrás.
	marco.mouse_filter = Control.MOUSE_FILTER_STOP
	for lado in ["left", "right", "top", "bottom"]:
		marco.add_theme_constant_override("margin_" + lado, MARGEN)
	add_child(marco)
	var filas := HBoxContainer.new()
	filas.add_theme_constant_override("separation", 18)
	marco.add_child(filas)
	filas.add_child(_columna_armas())
	filas.add_child(_columna_centro())
	filas.add_child(_columna_derecha())


func _columna_armas() -> Control:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(222, 0)
	col.add_theme_constant_override("separation", 8)
	col.add_child(EstiloMenu.etiqueta("Maestrías", 26, ORO))
	var marco := ScrollContainer.new()
	marco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	marco.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(marco)
	_lista = VBoxContainer.new()
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override("separation", 5)
	marco.add_child(_lista)
	_prueba = EstiloMenu.boton("+5 niveles (prueba)", func() -> void:
		for i in 5:
			jugador.dominio.ganar(_arma, Maestria.golpes_para(jugador.dominio.nivel(_arma))), 0.0)
	_prueba.add_theme_font_size_override("font_size", 14)
	_prueba.custom_minimum_size.y = 32
	_prueba.focus_mode = Control.FOCUS_NONE
	col.add_child(_prueba)
	var salir := EstiloMenu.boton("Cerrar  (%s)" % Controles.tecla("maestria"), cerrar, 0.0)
	salir.add_theme_font_size_override("font_size", 16)
	salir.custom_minimum_size.y = 36
	salir.focus_mode = Control.FOCUS_NONE
	col.add_child(salir)
	return col


func _columna_centro() -> Control:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(372, 0)
	col.add_theme_constant_override("separation", 10)
	var marco := PanelContainer.new()
	marco.add_theme_stylebox_override("panel", MenuConstruir._caja(Color(0.055, 0.047, 0.04), EstiloMenu.MADERA, 2, 2))
	marco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(marco)
	_visor = VisorMovimiento.new()
	_visor.cambia.connect(func(i: int, total: int) -> void: _paso.text = "" if total < 2 else "%d / %d" % [i + 1, total])
	marco.add_child(_visor)
	var encima := MarginContainer.new()
	encima.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for lado in ["left", "right", "top", "bottom"]:
		encima.add_theme_constant_override("margin_" + lado, 10)
	marco.add_child(encima)
	_paso = MenuConstruir._letrero("", 16, GRIS)
	_paso.size_flags_horizontal = Control.SIZE_SHRINK_END
	_paso.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	encima.add_child(_paso)
	_teclas = HBoxContainer.new()
	_teclas.add_theme_constant_override("separation", 5)
	_teclas.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_teclas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	encima.add_child(_teclas)

	var ficha := PanelContainer.new()
	ficha.add_theme_stylebox_override("panel", MenuConstruir._caja(FICHA, Color(0.3, 0.24, 0.16), 1, 12))
	ficha.custom_minimum_size = Vector2(0, 252)
	col.add_child(ficha)
	var dentro := VBoxContainer.new()
	dentro.add_theme_constant_override("separation", 6)
	ficha.add_child(dentro)
	var cabeza := HBoxContainer.new()
	dentro.add_child(cabeza)
	_nombre = EstiloMenu.etiqueta("", 21, ORO)
	_nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nombre.clip_text = true
	cabeza.add_child(_nombre)
	_boton = Button.new()
	_boton.focus_mode = Control.FOCUS_NONE
	_boton.custom_minimum_size = Vector2(104, 32)
	_boton.pressed.connect(func() -> void: jugador.dominio.elegir(_arma, _ranura, _mejora))
	cabeza.add_child(_boton)
	_descripcion = EstiloMenu.etiqueta("", 14, Color(1, 1, 1, 0.82))
	_descripcion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_descripcion.custom_minimum_size = Vector2(340, 40)
	dentro.add_child(_descripcion)
	_barras = GridContainer.new()
	_barras.columns = 3
	_barras.add_theme_constant_override("h_separation", 10)
	_barras.add_theme_constant_override("v_separation", 3)
	dentro.add_child(_barras)
	_efectos = HFlowContainer.new()
	_efectos.add_theme_constant_override("h_separation", 5)
	_efectos.add_theme_constant_override("v_separation", 4)
	dentro.add_child(_efectos)
	return col


func _columna_derecha() -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	var cabeza := HBoxContainer.new()
	cabeza.add_theme_constant_override("separation", 14)
	col.add_child(cabeza)
	_titulo = EstiloMenu.etiqueta("", 26)
	cabeza.add_child(_titulo)
	_nivel = EstiloMenu.etiqueta("", 18, ORO)
	_nivel.size_flags_vertical = Control.SIZE_SHRINK_END
	cabeza.add_child(_nivel)
	_camino = CaminoMaestria.new()
	_camino.elegida.connect(func(m: MejoraMaestria) -> void: _mirar(m.ranura, m, false))
	col.add_child(_camino)
	_falta = EstiloMenu.etiqueta("", 14, GRIS)
	_falta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(_falta)
	col.add_child(_seccion("Estilo de combate"))
	_estilos = HBoxContainer.new()
	_estilos.add_theme_constant_override("separation", 6)
	col.add_child(_estilos)
	col.add_child(_seccion("Movimientos"))
	var marco := ScrollContainer.new()
	marco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	marco.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(marco)
	_movimientos = GridContainer.new()
	_movimientos.columns = 2
	_movimientos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_movimientos.add_theme_constant_override("h_separation", 8)
	_movimientos.add_theme_constant_override("v_separation", 8)
	marco.add_child(_movimientos)
	return col


func _seccion(texto: String) -> Control:
	var l := EstiloMenu.etiqueta(texto, 16, ORO)
	l.modulate.a = 0.9
	return l


# =========================================================
# CONTENIDO
# =========================================================

func _elegir_arma(arma: DatosArma) -> void:
	_arma = arma
	_ranura = "estilo" if not Dominio.mejoras(arma).is_empty() else "ligero"
	_mejora = jugador.dominio.puesta(arma, "estilo")
	refrescar()
	_ensenar()


## `poner` = además de verlo, usarlo (si ya lo tienes).
func _mirar(ranura: String, m: MejoraMaestria, poner := true) -> void:
	_ranura = ranura
	_mejora = m
	if poner and _libre(m) and jugador.dominio.puesta(_arma, ranura) != m:
		jugador.dominio.elegir(_arma, ranura, m)
	refrescar()
	_ensenar()


func _libre(m: MejoraMaestria) -> bool:
	return _arma in jugador.armas and (m == null or m.nivel <= jugador.dominio.nivel(_arma))


func refrescar() -> void:
	if _arma == null:
		return
	_llenar_armas()
	var d: Dominio = jugador.dominio
	var tengo: bool = _arma in jugador.armas
	var n := d.nivel(_arma)
	_titulo.text = _arma.nombre
	_nivel.text = "Nivel %d   ·   daño +%d %%" % [n, roundi((d.multiplicador(_arma) - 1.0) * 100.0)] if tengo else "Sin conseguir"
	_camino.nivel = n if tengo else 0
	_camino.progreso = d.progreso(_arma) if tengo and n < Maestria.NIVEL_MAX else 0.0
	_camino.mejoras = Dominio.mejoras(_arma)
	_camino.marcada = _mejora
	var sig := _camino._siguiente()
	if not tengo:
		_falta.text = "Aún no la tienes, pero ya puedes ver lo que aprenderá."
	elif n >= Maestria.NIVEL_MAX:
		_falta.text = "Nivel máximo: ya lo sabes todo de esta arma."
	else:
		_falta.text = "%d golpes para el nivel %d" % [ceili(Maestria.golpes_para(n) * (1.0 - d.progreso(_arma))), n + 1]
		if sig:
			_falta.text += "   ·   al %d aprendes «%s»" % [sig.nivel, sig.nombre]
	_prueba.visible = tengo and n < Maestria.NIVEL_MAX and (jugador.materiales_ilimitados or Guardado.ruta == Isla.RUTA_PRUEBAS)

	MenuConstruir._vaciar(_estilos)
	_estilos.add_child(_tarjeta_estilo(null))
	for m in Dominio.mejoras(_arma):
		if m.ranura == "estilo":
			_estilos.add_child(_tarjeta_estilo(m))
	MenuConstruir._vaciar(_movimientos)
	for ranura: String in TITULOS:
		var t := _tarjeta_ranura(ranura)
		if t:
			_movimientos.add_child(t)
	_ficha()


func _llenar_armas() -> void:
	MenuConstruir._vaciar(_lista)
	var todas: Array = jugador.armas.duplicate()
	for a: DatosArma in jugador.armas_del_juego():
		if not a in todas:
			todas.append(a)
	for a: DatosArma in todas:
		_lista.add_child(_fila_arma(a, a in jugador.armas))


func _fila_arma(a: DatosArma, tengo: bool) -> Control:
	var b := _pulsable(a == _arma, func() -> void: _elegir_arma(a))
	b.custom_minimum_size = Vector2(0, 48)
	var fila := HBoxContainer.new()
	fila.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	fila.add_theme_constant_override("separation", 8)
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(fila)
	var icono := TextureRect.new()
	icono.texture = Iconos.de("arma:" + a.resource_path)
	icono.custom_minimum_size = Vector2(38, 38)
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icono.modulate = Color.WHITE if tengo else Color(0.2, 0.2, 0.2)
	fila.add_child(icono)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fila.add_child(col)
	var nombre := EstiloMenu.etiqueta(a.nombre, 14, Color.WHITE if tengo else Color(1, 1, 1, 0.45))
	nombre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(nombre)
	var barra := ProgressBar.new()
	barra.show_percentage = false
	barra.custom_minimum_size = Vector2(0, 5)
	barra.max_value = Maestria.NIVEL_MAX
	barra.value = jugador.dominio.nivel(a) if tengo else 0
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra.add_theme_stylebox_override("background", _liso(Color(0, 0, 0, 0.5)))
	barra.add_theme_stylebox_override("fill", _liso(ORO))
	col.add_child(barra)
	var n := EstiloMenu.etiqueta(str(jugador.dominio.nivel(a)) if tengo else "—", 17, ORO if tengo else GRIS)
	fila.add_child(n)
	return b


func _tarjeta_estilo(m: MejoraMaestria) -> Control:
	var puesta: bool = jugador.dominio.puesta(_arma, "estilo") == m and _arma in jugador.armas
	var libre := _libre(m)
	var b := _pulsable(_ranura == "estilo" and _mejora == m, func() -> void: _mirar("estilo", m), puesta)
	b.custom_minimum_size = Vector2(0, 50)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	var n := EstiloMenu.etiqueta(m.nombre if m else "De siempre", 16, Color.WHITE if libre else GRIS)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(n)
	var pie := EstiloMenu.etiqueta("En uso" if puesta else ("Nivel %d" % m.nivel if m and not libre else ""), 12, ORO if puesta else GRIS)
	pie.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pie.visible = pie.text != ""
	col.add_child(pie)
	return b


## Un movimiento con su tecla y lo que se puede poner en él. null si el arma no tiene nada ahí.
func _tarjeta_ranura(ranura: String) -> Control:
	var opciones: Array[MejoraMaestria] = []
	for m in Dominio.mejoras(_arma):
		if m.ranura == ranura:
			opciones.append(m)
	var original := _golpes_de(ranura, null)
	if original.is_empty() and opciones.is_empty():
		return null
	var caja := PanelContainer.new()
	caja.add_theme_stylebox_override("panel", MenuConstruir._caja(FICHA, Color(0.26, 0.21, 0.15), 1, 7))
	caja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	caja.add_child(col)
	var cabeza := HBoxContainer.new()
	cabeza.add_theme_constant_override("separation", 4)
	col.add_child(cabeza)
	var t := EstiloMenu.etiqueta(TITULOS[ranura], 13, GRIS)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.clip_text = true
	cabeza.add_child(t)
	_poner_teclas(cabeza, ranura, 11)
	if not original.is_empty() or not opciones.is_empty():
		var nombre := original[0].nombre if not original.is_empty() else "Ninguno"
		if ranura == "ligero" and original.size() > 1:
			nombre = "%s + %d" % [nombre, original.size() - 1]
		col.add_child(_opcion(ranura, null, nombre))
	for m in opciones:
		col.add_child(_opcion(ranura, m, m.nombre))
	return caja


func _opcion(ranura: String, m: MejoraMaestria, nombre: String) -> Control:
	var puesta: bool = jugador.dominio.puesta(_arma, ranura) == m and _arma in jugador.armas
	var libre := _libre(m)
	var b := _pulsable(_ranura == ranura and _mejora == m, func() -> void: _mirar(ranura, m), puesta)
	b.custom_minimum_size = Vector2(0, 28)
	var fila := HBoxContainer.new()
	fila.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(fila)
	var n := EstiloMenu.etiqueta(nombre, 14, ORO if puesta else (Color.WHITE if libre else Color(1, 1, 1, 0.45)))
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.clip_text = true
	fila.add_child(n)
	if not libre and m:
		fila.add_child(EstiloMenu.etiqueta("Nv. %d" % m.nivel, 12, GRIS))
	return b


# =========================================================
# FICHA DEL MOVIMIENTO
# =========================================================

## Los golpes de una ranura con esa mejora puesta (null = los de siempre, con el estilo que lleves).
func _golpes_de(ranura: String, m: MejoraMaestria) -> Array[DatosAtaque]:
	var lista: Array[DatosAtaque] = []
	if ranura == "estilo":
		lista.append_array(m.combo_ligero if m else _arma.combo_ligero)
		lista.append_array(m.combo_pesado if m else _arma.combo_pesado)
		return lista
	if m:
		if m.ataque:
			lista.append(m.ataque)
		lista.append_array(m.combo_ligero)
		lista.append_array(m.combo_pesado)
		return lista
	var estilo: MejoraMaestria = jugador.dominio.puesta(_arma, "estilo")
	match ranura:
		"ligero": lista.append_array(estilo.combo_ligero if estilo else _arma.combo_ligero)
		"pesado": lista.append_array(estilo.combo_pesado if estilo else _arma.combo_pesado)
		_:
			var a: DatosAtaque = _arma.get(MejoraMaestria.CAMPOS[ranura])
			if a:
				lista.append(a)
	return lista


func _ensenar() -> void:
	_visor.mostrar(_arma, _golpes_de(_ranura, _mejora), _ranura in ["aereo", "doble_salto"])


func _ficha() -> void:
	var golpes := _golpes_de(_ranura, _mejora)
	_nombre.text = _mejora.nombre if _mejora else ("De siempre" if _ranura == "estilo" else (golpes[0].nombre if not golpes.is_empty() else "Ninguno"))
	_descripcion.text = _mejora.descripcion if _mejora else _explica(golpes)
	MenuConstruir._vaciar(_teclas)
	_poner_teclas(_teclas, _ranura, 14)
	_paso.text = ""

	var puesta: bool = jugador.dominio.puesta(_arma, _ranura) == _mejora
	var libre := _libre(_mejora)
	_boton.disabled = puesta or not libre
	_boton.text = "Nivel %d" % _mejora.nivel if not libre and _mejora else ("Sin arma" if not libre else ("En uso" if puesta else "Usar"))

	MenuConstruir._vaciar(_barras)
	MenuConstruir._vaciar(_efectos)
	if golpes.is_empty():
		return
	var es := _cifras(golpes)
	# Se compara con lo que llevas puesto en ese mismo sitio.
	var otro := _golpes_de(_ranura, jugador.dominio.puesta(_arma, _ranura))
	var era := _cifras(otro) if not puesta and not otro.is_empty() else es
	_barra("Daño", es["dano"], era["dano"], 90.0, es["texto_dano"])
	_barra("Daño por segundo", es["dps"], era["dps"], 32.0, "%d" % roundi(es["dps"]))
	_barra("Alcance", es["alcance"], era["alcance"], 16.0, "%s m" % String.num(es["alcance"], 1))
	_barra("Energía", es["energia"], era["energia"], 70.0, "%d" % roundi(es["energia"]), true)
	for texto: String in _lista_efectos(golpes):
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", MenuConstruir._caja(Color(0.22, 0.17, 0.11), Color(0.45, 0.35, 0.2), 1, 3))
		var l := EstiloMenu.etiqueta(" %s " % texto, 12, Color(1.0, 0.9, 0.7))
		p.add_child(l)
		_efectos.add_child(p)


func _explica(golpes: Array[DatosAtaque]) -> String:
	if golpes.is_empty():
		return "Esta arma aún no hace nada aquí. Lo aprenderá al subir de nivel."
	if _ranura == "estilo":
		return "Los golpes con los que viene el arma: %s." % ", ".join(golpes.map(func(a: DatosAtaque) -> String: return a.nombre.to_lower()))
	if golpes.size() > 1:
		if golpes.all(func(a: DatosAtaque) -> bool: return a == golpes[0]):
			return "%s, tantas veces como pulses." % golpes[0].nombre
		return "%s." % ", ".join(golpes.map(func(a: DatosAtaque) -> String: return a.nombre))
	return "El movimiento con el que viene el arma."


## Daño, ritmo, alcance y energía de una serie de golpes, con el nivel que tienes.
func _cifras(golpes: Array[DatosAtaque]) -> Dictionary:
	var por: float = jugador.dominio.multiplicador(_arma)
	var dano := 0.0
	var dura := 0.0
	var energia := 0.0
	var alcance := 0.0
	var partes: Array[String] = []
	var tajos := 0.0
	for i in golpes.size():
		var a := golpes[i]
		var veces := a.golpes().size() * a.cuantos_proyectiles
		var suyo := a.dano
		if _arma.escudo and a.tiro in ["normal", "rebotes", "maximo"]:
			suyo = _arma.escudo.dano_cerca * (_arma.escudo.multiplicador_dano if a.tiro == "rebotes" else 1.0)
		elif a.tiro == "gemelos":
			veces = 2
		suyo += a.dano_estallido
		dano += suyo * veces * por
		tajos += a.tajo_dano * a.golpes().size() * por
		energia += a.estamina
		partes.append(str(roundi(suyo * por)) + ("×%d" % veces if veces > 1 else ""))
		dura += a.segundos(a.frame_fin if i == golpes.size() - 1 else a.get_frame_cancelar(), _arma.fps_animacion) / a.velocidad
		var llega := a.alcance + a.radio
		if a.proyectil:
			llega = a.alcance_proyectil
		elif a.tajo_dano > 0.0:
			llega = a.tajo_alcance
		elif not a.tiro in ["ninguno", "orbita"]:
			llega = 16.0
		alcance = maxf(alcance, maxf(llega, a.radio_estallido))
	var texto := " + ".join(partes) if partes.size() <= 4 else str(roundi(dano))
	if tajos > 0.0:
		texto += "  (tajos %d)" % roundi(tajos)
	return {"dano": dano, "texto_dano": texto, "dps": dano / maxf(dura, 0.2), "energia": energia, "alcance": alcance}


## menos_es_mejor: en la energía, gastar menos sale en verde.
func _barra(texto: String, valor: float, antes: float, tope: float, cifra: String, menos_es_mejor := false) -> void:
	_barras.add_child(EstiloMenu.etiqueta(texto, 13, GRIS))
	var b := ProgressBar.new()
	b.show_percentage = false
	b.max_value = tope
	b.value = valor
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.custom_minimum_size = Vector2(90, 7)
	b.add_theme_stylebox_override("background", _liso(Color(0, 0, 0, 0.5)))
	b.add_theme_stylebox_override("fill", _liso(ORO.darkened(0.1)))
	_barras.add_child(b)
	var color := Color.WHITE
	var flecha := ""
	if absf(valor - antes) > maxf(antes, 1.0) * 0.03:
		color = VERDE if (valor > antes) != menos_es_mejor else ROJO
		flecha = "▲ " if valor > antes else "▼ "
	var l := EstiloMenu.etiqueta(flecha + cifra, 13, color)
	l.custom_minimum_size = Vector2(120, 0)
	_barras.add_child(l)


static func _lista_efectos(golpes: Array[DatosAtaque]) -> Array[String]:
	var l: Array[String] = []
	var poner := func(t: String) -> void:
		if not t in l:
			l.append(t)
	for a in golpes:
		if a.tajo_dano > 0.0:
			poner.call("Tajo volador")
		if a.dano_estallido > 0.0:
			poner.call("Golpea alrededor")
		if a.angulo_arco >= 360.0 and a.dano > 0.0:
			poner.call("Giro completo")
		if a.sangra > 0.0:
			poner.call("Sangrado %s/s" % String.num(a.sangra, 1).trim_suffix(".0"))
		if a.frena > 0.0:
			poner.call("Frena un %d %%" % roundi(a.frena * 100.0))
		if a.rompe >= 10.0:
			poner.call("Desequilibra")
		if a.protege > 0.0:
			poner.call("Cubre un %d %%" % roundi(a.protege * 100.0))
		if a.embestida > 0.0:
			poner.call("Embiste")
		if a.empuje_vertical >= 3.0:
			poner.call("Levanta")
		if a.empuje < 0.0:
			poner.call("Atrae")
		if a.atraviesa:
			poner.call("Atraviesa")
		if a.cuantos_proyectiles > 1:
			poner.call("%d a la vez" % a.cuantos_proyectiles)
		if a.cura > 0.0:
			poner.call("Cura %d" % roundi(a.cura))
		if a.recupera > 0.0:
			poner.call("+%d de energía" % roundi(a.recupera))
		if a.permite_moverse:
			poner.call("Sin pararte")
		if a.espera > 0.0:
			poner.call("Espera %d s" % roundi(a.espera))
	return l.slice(0, 7)


# =========================================================
# TROZOS
# =========================================================

func _poner_teclas(donde: Control, ranura: String, letra: int) -> void:
	for t: String in TECLAS.get(ranura, []):
		var p := PanelContainer.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var s := MenuConstruir._caja(Color(0.24, 0.2, 0.15), Color(0.62, 0.5, 0.32), 1, 0)
		s.content_margin_left = 5
		s.content_margin_right = 5
		s.border_width_bottom = 2
		p.add_theme_stylebox_override("panel", s)
		var texto := Controles.tecla(t, true) if InputMap.has_action(t) else t
		p.add_child(EstiloMenu.etiqueta(texto, letra, Color(1, 0.96, 0.88)))
		donde.add_child(p)


func _pulsable(mirando: bool, accion: Callable, puesta := false) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var borde := Color.WHITE if mirando else (ORO if puesta else Color(0.3, 0.24, 0.16))
	b.add_theme_stylebox_override("normal", MenuConstruir._caja(Color(0.27, 0.2, 0.11) if puesta else Color(0.15, 0.12, 0.09), borde, 2 if mirando else 1, 0))
	b.add_theme_stylebox_override("hover", MenuConstruir._caja(Color(0.32, 0.24, 0.14), Color.WHITE if mirando else ORO, 2 if mirando else 1, 0))
	b.add_theme_stylebox_override("pressed", MenuConstruir._caja(Color(0.36, 0.27, 0.15), ORO, 2, 0))
	b.pressed.connect(accion)
	return b


static func _liso(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(2)
	return s
