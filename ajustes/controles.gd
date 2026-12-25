class_name Controles
extends RefCounted
## Todas las teclas del juego y las que haya cambiado cada uno (user://ajustes.cfg, sección "teclas").
## Para añadir una: una línea en LISTA y usar la acción con Input o event.is_action_pressed().

## grupo -> [[acción, texto, tecla o botón de fábrica]]. Los botones del ratón van como "raton:1".
const LISTA := {
	"Moverse": [
		["move_forward", "Adelante", KEY_W],
		["move_backward", "Atrás", KEY_S],
		["move_left", "Izquierda", KEY_A],
		["move_right", "Derecha", KEY_D],
		["run", "Correr", KEY_SHIFT],
		["jump", "Saltar  (con bloqueo: rodar)", KEY_SPACE],
		["crouch", "Agacharse  (en el agua: sumergirse)", KEY_C],
		["dodge", "Dash", KEY_CTRL],
	],
	"Combate": [
		["attack", "Golpe ligero", "raton:1"],
		["heavy_attack", "Golpe pesado", "raton:2"],
		["block", "Bloquear", KEY_F],
		["lock_on", "Fijar objetivo  (construyendo: copiar pieza)", KEY_TAB],
		["arma_siguiente", "Siguiente arma  (construyendo: piezas)", KEY_Q],
	],
	"Mundo": [
		["interactuar", "Usar", KEY_E],
		["inventario", "Mochila", KEY_I],
		["maestria", "Maestrías", KEY_K],
		["mapa", "Mapa", KEY_M],
		["construir", "Construir", KEY_B],
		["guardar_partida", "Guardar partida", KEY_F5],
		["cargar_partida", "Cargar partida", KEY_F9],
		["calidad", "Cambiar calidad gráfica", KEY_F3],
		["oleadas", "Oleadas (mundo de prueba)", KEY_O],
	],
	"Construir": [
		["girar_pieza", "Girar la pieza  (también la rueda)", KEY_R],
		["deshacer", "Deshacer lo último", KEY_Z],
		["sin_encaje", "Colocar libre, sin encajar", KEY_ALT],
	],
	"Cinturón": [
		["arma_1", "Casilla 1", KEY_1], ["arma_2", "Casilla 2", KEY_2], ["arma_3", "Casilla 3", KEY_3],
		["arma_4", "Casilla 4", KEY_4], ["arma_5", "Casilla 5", KEY_5], ["arma_6", "Casilla 6", KEY_6],
		["arma_7", "Casilla 7", KEY_7], ["arma_8", "Casilla 8", KEY_8], ["arma_9", "Casilla 9", KEY_9],
	],
}
## Segundas teclas que se quedan aunque cambies la principal.
const DE_REPUESTO := {"lock_on": "raton:3"}
const NOMBRES := {KEY_SPACE: "Espacio", KEY_SHIFT: "Mayús", KEY_CTRL: "Ctrl", KEY_ALT: "Alt", KEY_TAB: "Tab", KEY_ENTER: "Intro",
	KEY_BACKSPACE: "Retroceso", KEY_CAPSLOCK: "Bloq Mayús", KEY_UP: "Flecha arriba", KEY_DOWN: "Flecha abajo", KEY_LEFT: "Flecha izquierda",
	KEY_RIGHT: "Flecha derecha", KEY_DELETE: "Supr", KEY_INSERT: "Insert", KEY_HOME: "Inicio", KEY_END: "Fin", KEY_PAGEUP: "Re Pág", KEY_PAGEDOWN: "Av Pág"}
const BOTONES := {1: "Clic izquierdo", 2: "Clic derecho", 3: "Clic de la rueda", 8: "Botón lateral 1", 9: "Botón lateral 2"}

## acción -> código puesto ahora (KEY_* o "raton:n").
static var _puestas := {}


## Deja listas todas las acciones. Se puede llamar las veces que haga falta.
static func preparar() -> void:
	if not _puestas.is_empty():
		return
	var cfg := ConfigFile.new()
	cfg.load(Opciones.ruta)
	for fila: Array in todas():
		var codigo: Variant = cfg.get_value("teclas", fila[0], fila[2])
		_puestas[fila[0]] = codigo if _vale(codigo) else fila[2]
		_escribir(fila[0])


static func todas() -> Array:
	var filas := []
	for grupo: String in LISTA:
		filas.append_array(LISTA[grupo])
	return filas


static func _vale(codigo: Variant) -> bool:
	return (codigo is int and codigo > 0) or (codigo is String and codigo.begins_with("raton:"))


static func _escribir(accion: StringName) -> void:
	if not InputMap.has_action(accion):
		InputMap.add_action(accion)
	InputMap.action_erase_events(accion)
	InputMap.action_add_event(accion, _evento(_puestas[String(accion)]))
	if DE_REPUESTO.has(String(accion)) and not _en_uso(DE_REPUESTO[String(accion)]):
		InputMap.action_add_event(accion, _evento(DE_REPUESTO[String(accion)]))


static func _en_uso(codigo: Variant) -> bool:
	for a: String in _puestas:
		if typeof(_puestas[a]) == typeof(codigo) and _puestas[a] == codigo:
			return true
	return false


static func _evento(codigo: Variant) -> InputEvent:
	if codigo is String:
		var b := InputEventMouseButton.new()
		b.button_index = int((codigo as String).trim_prefix("raton:")) as MouseButton
		return b
	var t := InputEventKey.new()
	t.physical_keycode = int(codigo) as Key
	return t


## Lo que se ha pulsado, como código de esta lista. null si no sirve (rueda, Esc...).
static func codigo_de(evento: InputEvent) -> Variant:
	if evento is InputEventMouseButton and evento.pressed:
		var boton := (evento as InputEventMouseButton).button_index
		return "raton:%d" % boton if BOTONES.has(int(boton)) else null
	if evento is InputEventKey and evento.pressed and not evento.echo:
		var tecla := int((evento as InputEventKey).physical_keycode)
		return tecla if tecla > 0 and tecla != KEY_ESCAPE else null
	return null


## Cambia la tecla. Si ya la usaba otra acción se intercambian; devuelve el texto de esa otra ("" = ninguna).
static func cambiar(accion: String, codigo: Variant) -> String:
	preparar()
	var antes: Variant = _puestas[accion]
	var quien := ""
	for fila: Array in todas():
		var suya: Variant = _puestas[fila[0]]
		if fila[0] != accion and typeof(suya) == typeof(codigo) and suya == codigo:
			_puestas[fila[0]] = antes
			quien = fila[1]
	_puestas[accion] = codigo
	_guardar()
	return quien


static func de_fabrica() -> void:
	preparar()
	for fila: Array in todas():
		_puestas[fila[0]] = fila[2]
	_guardar()


static func _guardar() -> void:
	var cfg := ConfigFile.new()
	cfg.load(Opciones.ruta)
	if cfg.has_section("teclas"):
		cfg.erase_section("teclas")
	for fila: Array in todas():
		_escribir(fila[0])
		var c: Variant = _puestas[fila[0]]
		if typeof(c) != typeof(fila[2]) or c != fila[2]:
			cfg.set_value("teclas", fila[0], c)
	cfg.save(Opciones.ruta)
	Opciones.avisar("teclas")


## Nombre de la tecla de una acción, para enseñarlo en pantalla. corto = sin palabras de más.
static func tecla(accion: String, corto := false) -> String:
	preparar()
	var c: Variant = _puestas.get(accion)
	if c is String:
		var n := int((c as String).trim_prefix("raton:"))
		return (["", "Clic izq", "Clic der", "Rueda"][n] if n <= 3 else "Lateral %d" % (n - 7)) if corto else BOTONES[n]
	if c == null:
		return "?"
	if NOMBRES.has(c):
		return NOMBRES[c]
	# La letra que pone en su teclado, aunque no sea español.
	var real := DisplayServer.keyboard_get_keycode_from_physical(int(c) as Key) if DisplayServer.get_name() != "headless" else int(c) as Key
	return OS.get_keycode_string(real)
