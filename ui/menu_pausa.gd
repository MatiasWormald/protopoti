class_name MenuPausa
extends CanvasLayer
## Menú de pausa (Esc). Pausa el juego. Lo crea el GestorPartida.

var gestor: GestorPartida
var _info: Label
var _caja: Control


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("menu_pausa")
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
	_caja = panel
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)

	col.add_child(EstiloMenu.etiqueta("Pausa", 30, EstiloMenu.ORO))
	_info = EstiloMenu.etiqueta("", 15, Color(1, 1, 1, 0.7))
	col.add_child(_info)
	col.add_child(HSeparator.new())
	col.add_child(EstiloMenu.boton("Continuar", cerrar))
	col.add_child(EstiloMenu.boton("Guardar partida", _guardar))
	col.add_child(EstiloMenu.etiqueta("Calidad gráfica", 16))
	col.add_child(EstiloMenu.selector_calidad(get_tree()))
	col.add_child(EstiloMenu.etiqueta("Mostrar en pantalla", 16))
	col.add_child(EstiloMenu.casillas_interfaz())
	col.add_child(EstiloMenu.boton("Desbloquear las armas", func() -> void:
		cerrar()
		gestor.desbloquear_armas()))
	col.add_child(HSeparator.new())
	col.add_child(EstiloMenu.boton("Guardar y salir al menú", func() -> void: gestor.salir_al_menu()))
	col.add_child(EstiloMenu.boton("Guardar y salir del juego", func() -> void: gestor.salir_del_juego()))


func abrir() -> void:
	_mostrar_de_nuevo()
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_info.text = "%s  ·  %s jugados" % [Guardado.nombre_partida, Partidas.tiempo_legible(Guardado.tiempo_jugado)]


func cerrar() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Esconde el menú (sin quitar la pausa) para hacer la miniatura de la partida.
func ocultar_un_momento() -> void:
	_caja.get_parent().visible = false
	get_child(0).visible = false


func _mostrar_de_nuevo() -> void:
	_caja.get_parent().visible = true
	get_child(0).visible = true


func _guardar() -> void:
	ocultar_un_momento()
	await get_tree().process_frame
	await get_tree().process_frame
	gestor.guardar(false)
	_mostrar_de_nuevo()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		cerrar()
		get_viewport().set_input_as_handled()
