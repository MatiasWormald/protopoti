class_name GestorPartida
extends Node
## Gestiona la partida (lo crea cada mundo: el de prueba y la isla):
##   - Al empezar carga la partida guardada, si hay (como en Valheim, el mundo continúa).
##   - Autoguarda cada `intervalo_autoguardado` segundos cuando es seguro (no muerto ni en pelea),
##     y al cerrar la ventana.
##   - F5 guarda, F9 vuelve a cargar la partida. Esc abre el menú de pausa.
##   - Qué partida es la decide el menú principal (Guardado.ruta); las partidas se ven,
##     cargan y eliminan desde ahí.

@export var intervalo_autoguardado := 120.0
@export var cargar_al_iniciar := true

## Pedido desde Ajustes, sin partida abierta: se dan al entrar en la siguiente.
static var armas_pendientes := false

var _t_autoguardado := 0.0
var _cargando := false
var pausa: MenuPausa


func _ready() -> void:
	_t_autoguardado = intervalo_autoguardado
	pausa = MenuPausa.new()
	pausa.gestor = self
	add_child(pausa)
	if cargar_al_iniciar:
		# Diferido: así el jugador, el HUD y el mundo ya están listos.
		call_deferred("_cargar_al_iniciar")


func _cargar_al_iniciar() -> void:
	if Red.invitado():
		_entrar_como_invitado()
		return
	Red.invitados = {}
	# La de pruebas del editor se empieza de nuevo si es de un mapa anterior.
	if not Guardado.existe() or Guardado.obsoleta(_leida()):
		# Partida nueva: se guarda ya, para que aparezca en la lista del menú.
		Guardado.tiempo_jugado = 0.0
		# Un par de frames para que la miniatura ya muestre el mundo.
		await get_tree().process_frame
		await get_tree().process_frame
		if get_parent().has_method("esperar_listo"):
			await get_parent().call("esperar_listo")
		if is_inside_tree():
			_dar_armas_pendientes()
			guardar(true, false)
		return
	var r := Guardado.leer()
	var datos: Dictionary = r["datos"]
	if datos.is_empty():
		_aviso(r["error"] if r["error"] != "" else "No se pudo cargar la partida")
		return
	if _necesita_otro_mundo(datos):
		return
	_aplicar(datos, r["de_respaldo"])
	_dar_armas_pendientes()


## El mundo y el personaje llegan del anfitrión: aquí no se lee ni se escribe ningún archivo.
func _entrar_como_invitado() -> void:
	intervalo_autoguardado = 30.0
	_t_autoguardado = intervalo_autoguardado
	var datos: Dictionary = Red.bienvenida_datos["partida"].duplicate()
	datos["jugador"] = Red.bienvenida_datos["personaje"]
	Guardado.aplicar(get_parent(), datos)
	await get_parent().call("esperar_listo")
	if is_inside_tree():
		Red.nodo().mundo_listo(get_parent())
		Red.nodo().enviar_personaje()


func _leida() -> Dictionary:
	var datos: Dictionary = Guardado.leer()["datos"]
	return datos if not datos.is_empty() else {"mundo": {}}


## Si la partida es de otra semilla o de otro tipo de mundo, abre ese mundo (que la cargará).
func _necesita_otro_mundo(datos: Dictionary) -> bool:
	var mundo := get_parent()
	var tipo := Guardado.tipo_de(datos)
	var mismo_tamano: bool = not mundo is Isla or Guardado.tamano_de(datos) == (mundo as Isla).tamano
	if int(datos["semilla"]) == int(mundo.get("semilla")) and tipo == Guardado.tipo_del_mundo(mundo) and mismo_tamano:
		return false
	Isla.tamano_pendiente = Guardado.tamano_de(datos)
	GeneradorMundo.semilla_pendiente = int(datos["semilla"])
	get_tree().call_deferred("change_scene_to_file", Guardado.ESCENAS[tipo])
	return true


func _dar_armas_pendientes() -> void:
	if armas_pendientes:
		armas_pendientes = false
		desbloquear_armas()


## Da al jugador todas las armas al nivel máximo. Quedan en la partida al guardarla.
func desbloquear_armas() -> void:
	var j := get_tree().get_first_node_in_group("jugador")
	if j:
		j.call("desbloquear_armas")
		_aviso("Todas las armas, al nivel %d" % Maestria.NIVEL_MAX)


func _process(delta: float) -> void:
	Guardado.tiempo_jugado += delta
	_t_autoguardado -= delta
	if _t_autoguardado <= 0.0:
		if es_seguro_guardar():
			# Sin miniatura: copiar la pantalla en plena partida da un tirón.
			guardar(true, true, false)
			_t_autoguardado = intervalo_autoguardado
		else:
			_t_autoguardado = 10.0  # se reintenta en un rato


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match (event as InputEventKey).physical_keycode:
		KEY_F5:
			if es_seguro_guardar(true):
				guardar(false)
			get_viewport().set_input_as_handled()
		KEY_F9:
			cargar()
			get_viewport().set_input_as_handled()
		KEY_F3:
			_aviso("Calidad gráfica: %s" % Calidad.siguiente(get_tree()))
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if es_seguro_guardar():
			guardar(true)
		if Red.en_linea():
			Red.nodo().cerrar()


## No se guarda muerto, cargando ni en mitad de una pelea (si es_manual, sí en pelea).
func es_seguro_guardar(es_manual: bool = false) -> bool:
	var j := get_tree().get_first_node_in_group("jugador")
	if _cargando or j == null or bool(j.get("muerto")):
		if es_manual:
			_aviso("Ahora no se puede guardar")
		return false
	if es_manual:
		return true
	if float(j.get("_tiempo_sin_dano")) < 10.0:
		return false
	for e in get_tree().get_nodes_in_group("enemigos"):
		if e is Animal:
			continue
		var estado = e.get("estado")
		# PERSEGUIR, PREPARAR, ATACAR o RECUPERAR = hay pelea.
		if estado != null and int(estado) in [2, 4, 5, 6]:
			return false
	return true


func guardar(automatico: bool, avisar: bool = true, miniatura: bool = true) -> Error:
	if Red.invitado():
		# Lo guarda el anfitrión dentro de su partida.
		Red.nodo().enviar_personaje()
		if avisar and not automatico:
			_aviso("Personaje enviado al anfitrión")
		return OK
	var datos := Guardado.capturar(get_parent())
	if not Red.invitados.is_empty():
		datos["invitados"] = Red.invitados
	var e := Guardado.escribir(datos)
	if e != OK:
		_aviso("¡No se pudo guardar la partida! (error %d)" % e)
	else:
		if miniatura:
			Partidas.guardar_miniatura(Guardado.ruta, get_viewport())
		if avisar:
			_aviso("Partida guardada" + (" (autoguardado)" if automatico else ""))
	return e


func cargar() -> bool:
	if Red.en_linea():
		_aviso("Jugando en compañía no se puede volver a cargar")
		return false
	var r := Guardado.leer()
	var datos: Dictionary = r["datos"]
	if datos.is_empty():
		_aviso(r["error"] if r["error"] != "" else "No hay ninguna partida guardada")
		return false
	if _necesita_otro_mundo(datos):
		return true
	_aplicar(datos, r["de_respaldo"])
	return true


func _aplicar(datos: Dictionary, de_respaldo: bool) -> void:
	_cargando = true
	var j := get_tree().get_first_node_in_group("jugador")
	if j and j.get("constructor"):
		j.get("constructor").call("salir")
	get_tree().call_group("oleadas", "parar")
	Guardado.aplicar(get_parent(), datos)
	Red.invitados = datos.get("invitados", {}) if datos.get("invitados") is Dictionary else {}
	Guardado.nombre_partida = String(datos.get("nombre", Guardado.nombre_partida))
	Guardado.tiempo_jugado = float(datos.get("tiempo_jugado", 0.0))
	_cargando = false
	_t_autoguardado = intervalo_autoguardado
	_aviso("Partida cargada (copia de seguridad)" if de_respaldo else "Partida cargada")


## Guarda sin el menú de pausa en pantalla (para que la miniatura muestre el mundo).
func _guardar_al_salir() -> void:
	if Red.en_linea():
		await Red.nodo().pedir_personajes()
	if not es_seguro_guardar(true):
		return
	if pausa and pausa.visible:
		pausa.ocultar_un_momento()
		await get_tree().process_frame
		await get_tree().process_frame
	guardar(true, false)


## Guarda (si se puede) y vuelve al menú principal.
func salir_al_menu() -> void:
	await _guardar_al_salir()
	await _despedirse()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://ui/menu_principal.tscn")


## Guarda (si se puede) y cierra el juego.
func salir_del_juego() -> void:
	await _guardar_al_salir()
	await _despedirse()
	get_tree().quit()


## Deja tiempo a que llegue lo último que se ha mandado.
func _despedirse() -> void:
	if Red.en_linea():
		await get_tree().create_timer(0.3).timeout
		Red.nodo().cerrar()


func _aviso(texto: String) -> void:
	var j := get_tree().get_first_node_in_group("jugador")
	var hud = j.get("hud") if j else null
	if hud:
		hud.call("mostrar_golpe", texto)
	print(texto)
