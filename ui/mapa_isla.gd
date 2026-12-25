class_name MapaIsla
extends CanvasLayer
## Mapa de la isla: minimapa arriba a la derecha y mapa grande con M (pausa el juego si juegas solo).
## La isla entera se dibuja una vez, en segundo plano, al empezar.
##   Mapa grande: rueda = acercar, arrastrar = mover, ratón = qué hay en cada sitio.

const LADO := 640
const HILOS := 3
const LADO_MINI := 170.0
## Metros que se ven a lo ancho del minimapa.
const VISTA_MINI := 700.0
const LADO_GRANDE := 560.0
const JEFE := Color(1.0, 0.25, 0.2)
const RUINA := Color(0.95, 0.92, 0.85)
const CASA := Color(1.0, 0.8, 0.35)

var isla: Isla
var textura: ImageTexture

var _imagen: Image
var _tarea := -1
var _parar := false
var _mutex := Mutex.new()
## Filas terminadas, a la espera de pasar a la imagen: [fila, bytes].
var _listas: Array = []
var _hechas := 0
var _t := 0.0
var _mini: Control
var _panel: Control
var _grande: Control
var _info: Label
var _leyenda: RichTextLabel
var _ruinas: Array[MapaBiomas.Sitio] = []
var _centro := Vector2.ZERO
var _aumento := 1.0


func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	_imagen = Image.create_empty(LADO, LADO, false, Image.FORMAT_RGB8)
	_imagen.fill(DibujoMapa.MAR_HONDO)
	textura = ImageTexture.create_from_image(_imagen)
	_mini = Control.new()
	_mini.custom_minimum_size = Vector2(LADO_MINI, LADO_MINI)
	_mini.size_flags_horizontal = Control.SIZE_SHRINK_END
	_mini.clip_contents = true
	_mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini.draw.connect(_pintar_mini)
	isla.jugador.get("hud").poner_minimapa(_mini)
	_crear_grande()
	_panel.add_to_group("ventanas")


func _exit_tree() -> void:
	_parar = true
	if _tarea >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_tarea)


func listo() -> bool:
	return _hechas >= LADO


func _crear_grande() -> void:
	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.visible = false
	add_child(_panel)
	var oscuro := ColorRect.new()
	oscuro.color = Color(0.02, 0.03, 0.05, 0.88)
	oscuro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(oscuro)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(centro)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 20)
	centro.add_child(fila)

	_grande = Control.new()
	_grande.custom_minimum_size = Vector2(LADO_GRANDE, LADO_GRANDE)
	_grande.clip_contents = true
	_grande.draw.connect(_pintar_grande)
	_grande.gui_input.connect(_raton)
	fila.add_child(_grande)

	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(330, 0)
	col.add_theme_constant_override("separation", 10)
	fila.add_child(col)
	col.add_child(EstiloMenu.etiqueta("Mapa", 28, EstiloMenu.ORO))
	col.add_child(EstiloMenu.etiqueta("Tamaño %s  ·  semilla %d" % [String(Isla.TAMANOS[isla.tamano][0]).to_lower(), isla.semilla], 15, Color(1, 1, 1, 0.7)))
	_info = EstiloMenu.etiqueta("", 16)
	_info.custom_minimum_size = Vector2(330, 74)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_info)
	_leyenda = RichTextLabel.new()
	_leyenda.bbcode_enabled = true
	_leyenda.fit_content = true
	_leyenda.scroll_active = false
	_leyenda.add_theme_font_size_override("normal_font_size", 14)
	_leyenda.add_theme_font_size_override("bold_font_size", 14)
	col.add_child(_leyenda)
	col.add_child(EstiloMenu.etiqueta("%s o Esc: cerrar  ·  Rueda: acercar\nArrastrar: mover" % Controles.tecla("mapa"), 14, Color(1, 1, 1, 0.6)))


# =========================================================
# DIBUJAR LA ISLA (en segundo plano)
# =========================================================

func _process(delta: float) -> void:
	# Primero se carga lo que rodea al jugador; el mapa puede esperar.
	if _tarea < 0 and _hechas == 0 and not isla.terreno.cargando_mundo:
		_tarea = WorkerThreadPool.add_group_task(_dibujar_fila, LADO, HILOS)
	_t -= delta
	if _t <= 0.0:
		_t = 0.3
		_recoger_filas()
		_ruinas = isla.mapa.ruinas_conocidas()
	_mini.visible = Opciones.ver("ver_minimapa")
	if _mini.is_visible_in_tree():
		_mini.queue_redraw()
	if _panel.visible:
		_grande.queue_redraw()


func _dibujar_fila(n: int) -> void:
	if _parar:
		return
	# Del centro hacia fuera: lo de alrededor del inicio aparece antes.
	@warning_ignore("integer_division")
	var fila := LADO / 2 + ((n - 1) / 2 if n % 2 else -n / 2 - 1)
	var bytes := DibujoMapa.fila_rgb(isla.mapa, fila, LADO)
	_mutex.lock()
	_listas.append([fila, bytes])
	_mutex.unlock()


func _recoger_filas() -> void:
	if _tarea < 0:
		return
	_mutex.lock()
	var nuevas := _listas
	_listas = []
	_mutex.unlock()
	for f: Array in nuevas:
		var tira := Image.create_from_data(LADO, 1, false, Image.FORMAT_RGB8, f[1])
		_imagen.blit_rect(tira, Rect2i(0, 0, LADO, 1), Vector2i(0, f[0]))
	_hechas += nuevas.size()
	if not nuevas.is_empty():
		textura.update(_imagen)
	if listo():
		WorkerThreadPool.wait_for_group_task_completion(_tarea)
		_tarea = -1


# =========================================================
# PINTAR
# =========================================================

func _pintar_mini() -> void:
	var p := isla.jugador.global_position
	_pintar(_mini, Vector2(p.x, p.z), LADO_MINI / VISTA_MINI, false)
	_mini.draw_rect(Rect2(Vector2.ZERO, _mini.size), Color(0, 0, 0, 0.8), false, 3.0)
	_mini.draw_rect(Rect2(Vector2.ONE * 2.0, _mini.size - Vector2.ONE * 4.0), EstiloMenu.MADERA, false, 1.5)
	var letra := ThemeDB.fallback_font
	_mini.draw_string_outline(letra, Vector2(_mini.size.x / 2.0 - 5.0, 18), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color.BLACK)
	_mini.draw_string(letra, Vector2(_mini.size.x / 2.0 - 5.0, 18), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, EstiloMenu.ORO)


func _pintar_grande() -> void:
	_pintar(_grande, _centro, _escala_grande(), true)
	_grande.draw_rect(Rect2(Vector2.ZERO, _grande.size), EstiloMenu.MADERA, false, 3.0)


func _escala_grande() -> float:
	return LADO_GRANDE / DibujoMapa.ancho(isla.mapa) * _aumento


## `centro` = punto del mundo en medio del control; `escala` = píxeles por metro. Norte arriba.
func _pintar(c: Control, centro: Vector2, escala: float, con_nombres: bool) -> void:
	var medio := c.size / 2.0
	var ancho := DibujoMapa.ancho(isla.mapa)
	c.draw_rect(Rect2(Vector2.ZERO, c.size), DibujoMapa.MAR_HONDO)
	c.draw_texture_rect(textura, Rect2(medio + (Vector2.ONE * -ancho / 2.0 - centro) * escala, Vector2.ONE * ancho * escala), false)
	var zona := Rect2(Vector2.ZERO, c.size).grow(20.0)
	for s in _ruinas:
		var q := medio + (s.pos - centro) * escala
		if zona.has_point(q):
			c.draw_rect(Rect2(q - Vector2.ONE * 3.0, Vector2.ONE * 6.0), Color.BLACK)
			c.draw_rect(Rect2(q - Vector2.ONE * 2.0, Vector2.ONE * 4.0), RUINA)
	var casa := medio - centro * escala
	c.draw_colored_polygon(PackedVector2Array([casa + Vector2(-7, 6), casa + Vector2(-7, -1), casa + Vector2(0, -8), casa + Vector2(7, -1), casa + Vector2(7, 6)]), Color.BLACK)
	c.draw_colored_polygon(PackedVector2Array([casa + Vector2(-5, 4), casa + Vector2(-5, 0), casa + Vector2(0, -5), casa + Vector2(5, 0), casa + Vector2(5, 4)]), CASA)

	var datos := BiomasIsla.datos()
	for b in datos.size():
		var sitio: Variant = isla.jefes.sitio_de(b)
		if sitio == null:
			continue
		var q := medio + (Vector2(sitio.x, sitio.z) - centro) * escala
		if not zona.has_point(q):
			continue
		if isla.dificultad.jefes.has(String(datos[b].id)):
			for d: Vector2 in [Vector2(5, 5), Vector2(5, -5)]:
				c.draw_line(q - d, q + d, Color.BLACK, 5.0)
				c.draw_line(q - d, q + d, Color(0.7, 0.7, 0.7), 2.5)
		else:
			c.draw_circle(q, 6.5, Color.BLACK)
			c.draw_circle(q, 5.0, JEFE)

	# Los nombres, encima de los jefes para que se lean.
	var letra := ThemeDB.fallback_font
	if con_nombres:
		for b in datos.size():
			var q := medio + (isla.mapa.anillos.centro_de(b) - centro) * escala
			var ancho_texto := letra.get_string_size(datos[b].short_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			q += Vector2(-ancho_texto / 2.0, -10.0)
			c.draw_string_outline(letra, q, datos[b].short_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 6, Color(0, 0, 0, 0.85))
			c.draw_string(letra, q, datos[b].short_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.6, 1.0, 0.8) if datos[b].special else Color.WHITE)

	# Los demás jugadores. En el minimapa, los que quedan fuera se ven en el borde.
	for j: Node3D in get_tree().get_nodes_in_group("jugadores"):
		if j is JugadorRemoto:
			var q := medio + (Vector2(j.global_position.x, j.global_position.z) - centro) * escala
			q = q.clamp(Vector2.ONE * 8.0, c.size - Vector2.ONE * 8.0)
			c.draw_circle(q, 6.5, Color.BLACK)
			c.draw_circle(q, 5.0, Color(0.4, 0.8, 1.0))
			if con_nombres:
				c.draw_string_outline(letra, q + Vector2(9, 5), j.nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 6, Color.BLACK)
				c.draw_string(letra, q + Vector2(9, 5), j.nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.65, 0.9, 1.0))

	# El jugador: flecha hacia donde mira.
	var p := isla.jugador.global_position
	var yo := medio + (Vector2(p.x, p.z) - centro) * escala
	var giro: float = isla.jugador.get("modelo").rotation.y
	var frente := Vector2(sin(giro), cos(giro))
	var lado := frente.orthogonal()
	c.draw_colored_polygon(PackedVector2Array([yo + frente * 12.0, yo - frente * 8.0 + lado * 8.0, yo - frente * 8.0 - lado * 8.0]), Color.BLACK)
	c.draw_colored_polygon(PackedVector2Array([yo + frente * 9.0, yo - frente * 6.0 + lado * 5.5, yo - frente * 6.0 - lado * 5.5]), Color.WHITE)


# =========================================================
# MAPA GRANDE
# =========================================================

func abierto() -> bool:
	return _panel.visible


func abrir() -> void:
	_panel.visible = true
	_aumento = 1.0
	_centro = Vector2.ZERO
	_info.text = "Pasa el ratón por el mapa." if listo() else "Dibujando el mapa..."
	var texto := ""
	for l in isla.dificultad.resumen():
		texto += "[b]%s[/b]   %s  (%d %%)%s\n" % [l["nombre"], Dificultad.texto_nivel(l["nivel"]), roundi(Dificultad.multiplicador(l["nivel"]) * 100.0),
			"   jefes %d/%d" % [l["muertos"], l["jefes"]] if l["jefes"] > 0 else ""]
	texto += "\n[color=#ffcc59]■[/color] Inicio    [color=#ff4033]●[/color] Jefe    [color=#b3b3b3]✕[/color] Jefe derrotado\n[color=#f2ebd9]■[/color] Ruina"
	_leyenda.text = texto
	Red.pausar(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func cerrar() -> void:
	_panel.visible = false
	Red.pausar(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(evento: InputEvent) -> void:
	var es_mapa := evento.is_action_pressed("mapa")
	var tecla := evento as InputEventKey
	var es_esc := tecla != null and tecla.pressed and not tecla.echo and tecla.keycode == KEY_ESCAPE
	if not es_mapa and not es_esc:
		return
	if abierto():
		if es_mapa or es_esc:
			cerrar()
			get_viewport().set_input_as_handled()
	elif es_mapa and not get_tree().paused and not isla.terreno.cargando_mundo:
		# Con la mochila abierta no: compartirían el ratón.
		var pausa := get_tree().get_first_node_in_group("menu_pausa") as CanvasLayer
		if not isla.jugador.get("menu").visible and not (pausa and pausa.visible):
			abrir()
			get_viewport().set_input_as_handled()


func _raton(evento: InputEvent) -> void:
	var boton := evento as InputEventMouseButton
	if boton and boton.pressed and boton.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		# Se acerca hacia donde apunta el ratón.
		var fijo := _mundo_en(boton.position)
		_aumento = clampf(_aumento * (1.25 if boton.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8), 1.0, 8.0)
		_centro += fijo - _mundo_en(boton.position)
		_limitar()
	var mueve := evento as InputEventMouseMotion
	if mueve:
		if mueve.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_centro -= mueve.relative / _escala_grande()
			_limitar()
		_describir(_mundo_en(mueve.position))


func _mundo_en(p: Vector2) -> Vector2:
	return _centro + (p - _grande.size / 2.0) / _escala_grande()


func _limitar() -> void:
	var tope := DibujoMapa.ancho(isla.mapa) / 2.0 * (1.0 - 1.0 / _aumento)
	_centro = _centro.clamp(Vector2.ONE * -tope, Vector2.ONE * tope)


func _describir(p: Vector2) -> void:
	var dato: BiomeData = null
	if isla.mapa.distancia(p.x, p.y) <= 1.0:
		var w := isla.mapa.anillos.pesos(p.x, p.y, DibujoMapa.FRONTERA)
		var mejor := 0
		for i in w.size():
			if w[i] > w[mejor]:
				mejor = i
		dato = BiomasIsla.datos()[mejor]
	if dato == null:
		_info.text = "Mar"
		return
	var clase := "Especial" if dato.special else "Tier %d" % dato.tier
	_info.text = "%s\n%s  ·  a %d m del inicio" % [dato.display_name, clase, roundi(p.length())]
