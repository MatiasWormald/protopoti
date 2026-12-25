class_name MenuPausa
extends CanvasLayer
## Menú de pausa (Esc). Pausa el juego si juegas solo. Aquí se abre la partida a otros. Lo crea el GestorPartida.

var gestor: GestorPartida
var _info: Label
var _caja: Control
var _boton_red: Button
var _texto_red: Label
var _boton_pvp: Button
var _ajustes: PanelAjustes


func _ready() -> void:
	add_to_group("ventanas")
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
	var filas := HBoxContainer.new()
	filas.add_theme_constant_override("separation", 26)
	panel.add_child(filas)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	filas.add_child(col)
	col.add_child(EstiloMenu.etiqueta("Pausa", 30, EstiloMenu.ORO))
	_info = EstiloMenu.etiqueta("", 15, Color(1, 1, 1, 0.7))
	col.add_child(_info)
	col.add_child(HSeparator.new())
	col.add_child(EstiloMenu.boton("Continuar", cerrar))
	col.add_child(EstiloMenu.boton("Ajustes", func() -> void: _ajustes.visible = not _ajustes.visible))
	col.add_child(EstiloMenu.boton("Guardar partida", _guardar))
	col.add_child(EstiloMenu.boton("Guardar y salir al menú", func() -> void: gestor.salir_al_menu()))
	col.add_child(EstiloMenu.boton("Guardar y salir del juego", func() -> void: gestor.salir_del_juego()))
	col.add_child(HSeparator.new())
	_boton_red = EstiloMenu.boton("Abrir a otros jugadores", _abrir_a_otros)
	col.add_child(_boton_red)
	_texto_red = EstiloMenu.etiqueta("", 15, Color(1, 1, 1, 0.8))
	_texto_red.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto_red.custom_minimum_size = Vector2(280, 0)
	col.add_child(_texto_red)
	_boton_pvp = EstiloMenu.boton("", func() -> void: Red.nodo().poner_pvp(not Red.pvp()))
	col.add_child(_boton_pvp)

	var oleadas := get_tree().get_first_node_in_group("oleadas")
	if oleadas:
		col.add_child(EstiloMenu.boton("Oleadas de enemigos", func() -> void:
			cerrar()
			oleadas.get("menu").call("abrir")))

	_ajustes = PanelAjustes.crear(_ajustes_partida, 480.0)
	_ajustes.visible = false
	filas.add_child(_ajustes)
	Red.nodo().estado_cambiado.connect(_actualizar_red)


## Lo que la pestaña Partida tiene de más durante el juego.
func _ajustes_partida(col: VBoxContainer) -> void:
	var clima := get_tree().get_first_node_in_group("clima") as BiomeHazardController
	if clima:
		col.add_child(EstiloMenu.etiqueta("Clima", 17, EstiloMenu.ORO))
		var lista := OptionButton.new()
		lista.name = "Clima"
		lista.custom_minimum_size = Vector2(0, 38)
		lista.add_theme_font_size_override("font_size", 17)
		var claves := BiomeHazardController.FORCED_CHOICES.keys()
		for k: StringName in claves:
			lista.add_item(BiomeHazardController.FORCED_CHOICES[k][0])
		lista.select(claves.find(clima.forced_weather()))
		lista.disabled = Red.invitado()
		lista.item_selected.connect(func(i: int) -> void: Red.poner_clima(String(claves[i])))
		col.add_child(lista)
		var nota := EstiloMenu.etiqueta("Lo decide quien abrió la partida." if Red.invitado() else "Vale para toda la partida y se guarda con ella. Tarda unos segundos en cambiar.", 14, Color(1, 1, 1, 0.65))
		nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nota.custom_minimum_size = Vector2(480, 0)
		col.add_child(nota)
	col.add_child(EstiloMenu.boton("Armas al máximo", func() -> void:
		cerrar()
		gestor.desbloquear_armas(), 0))


func _abrir_a_otros() -> void:
	var mundo := gestor.get_parent()
	var fallo := Red.nodo().abrir(mundo) if mundo is Isla else "Solo se puede en la isla"
	if fallo != "":
		_texto_red.text = fallo
	else:
		# Con más gente el mundo ya no se para.
		get_tree().paused = false
		_actualizar_red()


func _actualizar_red() -> void:
	_boton_red.visible = not Red.en_linea()
	_boton_pvp.visible = Red.en_linea()
	_boton_pvp.disabled = Red.invitado()
	_boton_pvp.text = "PvP: %s" % ("activado" if Red.pvp() else "desactivado")
	_boton_pvp.tooltip_text = "Lo decide quien abrió la partida" if Red.invitado() else "Que los jugadores se puedan hacer daño"
	if not Red.en_linea():
		_texto_red.text = ""
		return
	var texto := "Jugadores: " + ", ".join(Red.nodo().nombres.values())
	if not Red.invitado():
		texto += "\nQue se unan con esta dirección:\n" + "  o  ".join(Red.direcciones())
	_texto_red.text = texto


func abrir() -> void:
	_actualizar_red()
	_mostrar_de_nuevo()
	visible = true
	Red.pausar(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_info.text = "%s  ·  %s jugados" % [Guardado.nombre_partida, Partidas.tiempo_legible(Guardado.tiempo_jugado)]


func cerrar() -> void:
	visible = false
	Red.pausar(false)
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
