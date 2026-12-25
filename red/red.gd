class_name Red
extends Node
## Cooperativo en la isla. Uno abre su partida (menú de pausa) y los demás se unen desde el menú
## principal con su dirección. Cuelga siempre de /root/Red: todos los mensajes pasan por aquí.
##
##   - La isla sale de la semilla: solo se manda lo que ha cambiado.
##   - Cada jugador mueve a su personaje y manda cómo está.
##   - Cada enemigo lo mueve UN jugador, el que estaba cerca cuando apareció (su dueño). Los demás
##     ven una marioneta y le mandan los golpes. Si el dueño se aleja, lo coge otro. Así nadie
##     necesita cargar toda la isla. Los turnos los da el anfitrión.
##   - El anfitrión guarda el mundo y el personaje de cada invitado.
##
## Es para jugar entre amigos: cada uno es de fiar sobre lo que hace. No hay protección anti-trampas.

signal estado_cambiado

## Súbela al cambiar los mensajes: dos versiones distintas no se pueden mezclar.
const VERSION := 8
const PUERTO := 24545
const MAX_JUGADORES := 4
const CADA_JUGADOR := 1.0 / 15.0
const CADA_ENEMIGOS := 0.1
const CADA_HORA := 5.0
## Los jefes no están en ningún trozo: usan esta x en su identificador.
const X_JEFE := 1000000
## Vida de más por cada jugador extra.
const VIDA_ENEMIGO := 0.3
const VIDA_JEFE := 0.6
## A menos de esto, cada jugador recibe su propio botín de caza y absorbe al jefe con la escena.
const CERCA := 45.0
## Milisegundos callado para dar a alguien por perdido.
const SILENCIO := 2500
## Entre jugadores los golpes hacen esta parte del daño: tenemos mucha menos vida que un enemigo.
const DANO_PVP := 0.5
## Por debajo de esto un golpe de otro jugador duele, pero no te corta lo que haces (los escudos giratorios).
const PVP_SIN_ATURDIR := 4.0

static var _nodo: Red
## Direcciones que escucha el anfitrión ("*" = todas). Las pruebas usan solo la propia.
static var escucha := "*"
## Invitados que han pasado por esta partida: identificador -> {"nombre", "datos"}. Se guarda en ella.
static var invitados := {}
## Lo que manda el anfitrión al entrar (vacío si no eres invitado).
static var bienvenida_datos := {}
## Lo enseña el menú principal al volver.
static var ultimo_aviso := ""
static var ruta_identidad := "user://jugador.cfg"

var isla: Isla
## peer -> nombre, incluido uno mismo.
var nombres := {}
## peer -> JugadorRemoto
var remotos := {}
## id de enemigo (Vector3i) -> peer que lo mueve
var duenos := {}
var _ids := {}
var _pedidos := {}
## peer -> cuándo mandó algo por última vez (milisegundos).
var _oido := {}
var _cola: Array[Callable] = []
var _t_jugador := 0.0
var _t_enemigos := 0.0
var _t_hora := 0.0
var _ficha := ""
var _cuenta := 0
var _mi_nombre := ""
## Los jugadores se pueden hacer daño. Lo decide quien abre la partida; empieza desactivado.
var _pvp := false


# =========================================================
# CONSULTAS (sirven también sin conexión)
# =========================================================

static func nodo() -> Red:
	if _nodo == null or not is_instance_valid(_nodo):
		_nodo = Red.new()
		_nodo.name = "Red"
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_nodo)
	return _nodo


static func en_linea() -> bool:
	return _nodo != null and is_instance_valid(_nodo) and not _nodo.nombres.is_empty()


static func invitado() -> bool:
	return en_linea() and not _nodo.multiplayer.is_server()


static func cuantos() -> int:
	return _nodo.nombres.size() if en_linea() else 1


static func pvp() -> bool:
	return en_linea() and _nodo._pvp


## En compañía el mundo no se puede parar.
static func pausar(si: bool) -> void:
	(Engine.get_main_loop() as SceneTree).paused = si and not en_linea()


static func factor_vida(es_jefe: bool) -> float:
	return 1.0 + (VIDA_JEFE if es_jefe else VIDA_ENEMIGO) * (cuantos() - 1)


## Nombre y número secreto de este ordenador, para que el anfitrión reconozca tu personaje.
static func identidad() -> Array[String]:
	var cfg := ConfigFile.new()
	cfg.load(ruta_identidad)
	var id := String(cfg.get_value("jugador", "id", ""))
	if id == "":
		id = Crypto.new().generate_random_bytes(12).hex_encode()
		cfg.set_value("jugador", "id", id)
		cfg.save(ruta_identidad)
	return [String(cfg.get_value("jugador", "nombre", "Jugador")), id]


static func poner_nombre(nombre: String) -> void:
	var limpio := nombre.strip_edges().left(20)
	identidad()
	var cfg := ConfigFile.new()
	cfg.load(ruta_identidad)
	cfg.set_value("jugador", "nombre", limpio if limpio != "" else "Jugador")
	cfg.save(ruta_identidad)


## Direcciones de este ordenador que pueden servir a los demás.
static func direcciones() -> Array[String]:
	var lista: Array[String] = []
	for d in IP.get_local_addresses():
		if d.count(".") == 3 and not d.begins_with("127.") and not d.begins_with("169.254."):
			lista.append(d)
	return lista


# =========================================================
# ABRIR, UNIRSE Y CERRAR
# =========================================================

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_disconnected.connect(_al_irse)
	multiplayer.connected_to_server.connect(_al_conectar)
	multiplayer.connection_failed.connect(func() -> void: _volver_al_menu("No se pudo conectar. Revisa la dirección y que la partida esté abierta."))
	multiplayer.server_disconnected.connect(func() -> void: _volver_al_menu("La partida se ha cerrado."))


## Abre la partida actual. Devuelve "" o por qué no se pudo.
func abrir(la_isla: Isla) -> String:
	if en_linea():
		return "La partida ya está abierta"
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip(escucha)
	var e := peer.create_server(PUERTO, MAX_JUGADORES - 1)
	if e != OK:
		return "No se pudo abrir (¿hay otra partida abierta en este ordenador?)"
	multiplayer.multiplayer_peer = peer
	isla = la_isla
	_mi_nombre = identidad()[0]
	nombres = {1: _mi_nombre}
	_ids = {1: identidad()[1]}
	_ficha = "%08x" % (randi() & 0xffffffff)
	for p in get_tree().get_nodes_in_group("piezas"):
		(p as Pieza).uid = nuevo_uid()
	for id: Vector3i in isla.enemigos_propios():
		duenos[id] = 1
	estado_cambiado.emit()
	return ""


func unirse(direccion: String) -> String:
	cerrar()
	var peer := ENetMultiplayerPeer.new()
	var e := peer.create_client(direccion.strip_edges(), PUERTO)
	if e != OK:
		return "Esa dirección no vale"
	multiplayer.multiplayer_peer = peer
	_mi_nombre = identidad()[0]
	_ficha = "%08x" % (randi() & 0xffffffff)
	return ""


func cerrar() -> void:
	if not is_inside_tree():
		return
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		_empujar()
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	for p: int in remotos:
		if is_instance_valid(remotos[p]):
			(remotos[p] as Node).queue_free()
	remotos.clear()
	nombres.clear()
	_ids.clear()
	duenos.clear()
	_pedidos.clear()
	_cola.clear()
	bienvenida_datos = {}
	isla = null
	_pvp = false
	estado_cambiado.emit()


## Manda ya lo pendiente (justo antes de cerrar).
func _empujar() -> void:
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer and peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED and peer.host:
		peer.host.flush()


func _volver_al_menu(texto: String) -> void:
	var estaba := isla != null or not bienvenida_datos.is_empty()
	cerrar()
	ultimo_aviso = texto
	if estaba:
		get_tree().paused = false
		get_tree().change_scene_to_file.call_deferred("res://ui/menu_principal.tscn")


## Las dos copias del juego tienen que generar la misma isla.
static func _huella() -> String:
	return "%d/%d/%s" % [VERSION, Guardado.VERSION_MAPA, FileAccess.get_file_as_string("res://biomes/biomes_config.json").md5_text()]


func _al_conectar() -> void:
	saludo.rpc_id(1, _huella(), _mi_nombre, identidad()[1])


func _al_irse(peer: int) -> void:
	# Si se va el anfitrión (1) se acaba la partida: lo cuenta server_disconnected.
	if not nombres.has(peer) or peer == 1:
		return
	var nombre: String = nombres[peer]
	nombres.erase(peer)
	_ids.erase(peer)
	if remotos.has(peer):
		(remotos[peer] as Node).queue_free()
		remotos.erase(peer)
	if multiplayer.is_server():
		for id: Vector3i in duenos.keys():
			if duenos[id] == peer:
				_dar_dueno(id, 0)
	_avisar("%s se ha ido" % nombre)
	_recontar()


func _recontar() -> void:
	# La vida de los enemigos depende de cuántos seáis.
	if Dificultad.activa:
		Dificultad.activa.cambio.emit("")
	estado_cambiado.emit()


@rpc("any_peer", "reliable")
func saludo(huella: String, nombre: String, id: String) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or nombres.has(peer):
		return
	var problema := ""
	if huella != _huella():
		problema = "Tenéis versiones distintas del juego."
	elif isla == null:
		problema = "La partida aún se está cargando. Prueba otra vez en un momento."
	elif id in _ids.values():
		problema = "Ese jugador ya está dentro."
	if problema != "":
		rechazo.rpc_id(peer, problema)
		_empujar()
		return
	nombre = nombre.strip_edges().left(20)
	nombres[peer] = nombre if nombre != "" else "Jugador"
	_ids[peer] = id
	var datos := Guardado.capturar(isla)
	datos.erase("jugador")
	(datos["mundo"] as Dictionary).erase("objetos")
	var lista := []
	for e: Vector3i in duenos:
		lista.append([e, duenos[e]])
	var ficha: Dictionary = invitados.get(id, {})
	bienvenida.rpc_id(peer, {"partida": datos, "personaje": ficha.get("datos", {}), "nombres": nombres, "duenos": lista, "pvp": _pvp})
	entra.rpc(peer, nombres[peer])
	_avisar("%s se une a la partida" % nombres[peer])
	_recontar()


@rpc("authority", "reliable")
func rechazo(texto: String) -> void:
	_volver_al_menu(texto)


@rpc("authority", "reliable")
func bienvenida(datos: Dictionary) -> void:
	bienvenida_datos = datos
	nombres = datos["nombres"]
	_pvp = bool(datos.get("pvp", false))
	for par: Array in datos["duenos"]:
		duenos[par[0]] = par[1]
	var partida: Dictionary = datos["partida"]
	# Los invitados no tienen archivo propio: su personaje lo guarda el anfitrión.
	Guardado.ruta = ""
	Guardado.nombre_partida = String(partida.get("nombre", ""))
	Guardado.tiempo_jugado = float(partida.get("tiempo_jugado", 0.0))
	GeneradorMundo.semilla_pendiente = int(partida["semilla"])
	Isla.tamano_pendiente = Guardado.tamano_de(partida)
	get_tree().change_scene_to_file(Guardado.ESCENAS["isla"])


@rpc("authority", "reliable")
func entra(peer: int, nombre: String) -> void:
	if peer == multiplayer.get_unique_id():
		return
	nombres[peer] = nombre
	_avisar("%s se une a la partida" % nombre)
	_recontar()


## La isla ya está lista: se aplica lo que llegó mientras cargaba.
func mundo_listo(la_isla: Isla) -> void:
	isla = la_isla
	var pendientes := _cola
	_cola = []
	for f in pendientes:
		f.call()
	estado_cambiado.emit()


func _avisar(texto: String) -> void:
	if isla and isla.jugador and isla.jugador.get("hud"):
		isla.jugador.get("hud").mostrar_golpe(texto)
		isla.jugador.get("hud").avisar(texto)
	print(texto)


## ¿Es de alguien que está en la partida? Devuelve su peer, o 0.
func _de() -> int:
	var peer := multiplayer.get_remote_sender_id()
	return peer if nombres.has(peer) else 0


## Ejecuta algo del mundo, o lo deja para cuando la isla termine de cargar.
func _cuando_haya_isla(f: Callable) -> void:
	if isla:
		f.call()
	elif _cola.size() < 5000:
		_cola.append(f)


static func nuevo_uid() -> String:
	if not en_linea():
		return ""
	_nodo._cuenta += 1
	return "%s_%d" % [_nodo._ficha, _nodo._cuenta]


# =========================================================
# RITMO
# =========================================================

func _process(delta: float) -> void:
	if isla == null or nombres.size() < 2:
		return
	_t_jugador -= delta
	if _t_jugador <= 0.0:
		_t_jugador = CADA_JUGADOR
		estado.rpc(JugadorRemoto.describir(isla.jugador))
	_t_enemigos -= delta
	if _t_enemigos <= 0.0:
		_t_enemigos = CADA_ENEMIGOS
		_mandar_enemigos()
	if multiplayer.is_server():
		_t_hora -= delta
		if _t_hora <= 0.0:
			_t_hora = CADA_HORA
			hora.rpc(isla.ciclo.hora)


@rpc("authority", "unreliable_ordered")
func hora(h: float) -> void:
	if isla:
		isla.ciclo.hora = fposmod(h, 24.0)


# =========================================================
# JUGADORES
# =========================================================

@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func estado(datos: Array) -> void:
	var peer := _de()
	if peer == 0 or isla == null:
		return
	_oido[peer] = Time.get_ticks_msec()
	if not remotos.has(peer):
		var r := JugadorRemoto.new()
		r.peer = peer
		r.nombre = nombres[peer]
		r.name = "Jugador_%d" % peer
		isla.add_child(r)
		remotos[peer] = r
	(remotos[peer] as JugadorRemoto).recibir_estado(datos)


## Activa o desactiva el PvP para todos (solo quien abre la partida).
func poner_pvp(si: bool) -> void:
	if en_linea() and multiplayer.is_server() and si != _pvp:
		cambia_pvp.rpc(si)


@rpc("authority", "call_local", "reliable")
func cambia_pvp(si: bool) -> void:
	_pvp = si
	for r: Node in remotos.values():
		(r as JugadorRemoto).cambiar_pvp()
	_avisar("PvP activado\nLos golpes entre jugadores hacen daño" if si else "PvP desactivado")
	estado_cambiado.emit()


## Le he dado a otro jugador: se lo digo, y él decide si lo esquiva o lo para.
static func golpear_rival(peer: int, dano: float, fuerza: Vector3) -> void:
	if pvp() and _nodo.isla:
		_nodo.isla.jugador.perder_proteccion()
		_nodo.golpe_rival.rpc_id(peer, dano, fuerza)


@rpc("any_peer", "reliable")
func golpe_rival(dano: float, fuerza: Vector3) -> void:
	var peer := _de()
	var quien: JugadorRemoto = remotos.get(peer)
	if quien == null or isla == null or not _pvp or not is_finite(dano) or not fuerza.is_finite():
		return
	var j := isla.jugador
	if j.muerto:
		return
	dano = clampf(dano, 0.0, 300.0) * DANO_PVP
	var antes: float = j.vida
	var que := ""
	if j.protegido():
		que = "Protegido"
	elif j.es_invulnerable():
		que = "Esquivado"
		j.recibir_dano(dano, fuerza, quien)
	elif dano < PVP_SIN_ATURDIR and not j.bloqueando:
		j.rasguno(dano)
	else:
		var bloqueaba: bool = j.bloqueando
		if not j.recibir_dano(dano, fuerza.limit_length(20.0), quien):
			que = "¡Parada!"
		elif bloqueaba and j.vida > antes - dano * 0.9:
			que = "Bloqueado"
	golpe_contado.rpc_id(peer, antes - maxf(j.vida, 0.0), que)
	if j.muerto:
		cae_jugador.rpc(peer)


## Lo que le hizo mi golpe al otro, para enseñarlo encima de su cabeza.
@rpc("any_peer", "reliable")
func golpe_contado(dano: float, que: String) -> void:
	var quien: JugadorRemoto = remotos.get(_de())
	if quien:
		quien.contar_golpe(dano, que.left(20))


@rpc("any_peer", "call_local", "reliable")
func cae_jugador(por: int) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if nombres.has(peer) and nombres.has(por):
		_avisar("%s ha derrotado a %s" % [nombres[por], nombres[peer]])


static func atraer_rival(peer: int, impulso: Vector3, duracion: float, aturdido: float) -> void:
	if pvp():
		_nodo.tiron_rival.rpc_id(peer, impulso, duracion, aturdido)


@rpc("any_peer", "reliable")
func tiron_rival(impulso: Vector3, duracion: float, aturdido: float) -> void:
	if _de() and isla and _pvp and impulso.is_finite():
		isla.jugador.recibir_tiron(impulso.limit_length(40.0), clampf(duracion, 0.0, 2.0), clampf(aturdido, 0.0, 1.5))


## He parado un golpe suyo.
static func parar_rival(peer: int, segundos: float) -> void:
	if pvp():
		_nodo.parada_rival.rpc_id(peer, segundos)


@rpc("any_peer", "reliable")
func parada_rival(segundos: float) -> void:
	if _de() and isla and _pvp:
		isla.jugador.quedar_expuesto(clampf(segundos, 0.0, 1.5))


## Un enemigo mío ha golpeado al personaje de otro: se lo digo, y él decide si lo esquiva o lo para.
func golpear_jugador(peer: int, dano: float, fuerza: Vector3, atacante: Node) -> void:
	te_golpean.rpc_id(peer, dano, fuerza, atacante.id_red if atacante is Enemigo else Vector3i.ZERO)


@rpc("any_peer", "reliable")
func te_golpean(dano: float, fuerza: Vector3, id: Vector3i) -> void:
	if _de() and isla and is_finite(dano) and fuerza.is_finite():
		isla.jugador.recibir_dano(maxf(dano, 0.0), fuerza, isla.enemigo_de(id))


## Las flechas de los demás solo se ven: el daño lo cuenta quien dispara.
static func disparado(escena: PackedScene, desde: Vector3, hacia: Vector3, rapidez: float) -> void:
	if en_linea():
		_nodo.disparo.rpc(_proyectiles().find(escena.resource_path), desde, hacia, rapidez)


static func _proyectiles() -> Array[String]:
	var lista: Array[String] = []
	for arma: DatosArma in _nodo.isla.jugador.armas_del_juego():
		for a in _nodo.isla.jugador._todos_los_ataques(arma):
			if a.proyectil and not a.proyectil.resource_path in lista:
				lista.append(a.proyectil.resource_path)
	lista.sort()
	return lista


@rpc("any_peer", "unreliable")
func disparo(cual: int, desde: Vector3, hacia: Vector3, rapidez: float) -> void:
	if _de() == 0 or isla == null or isla.jugador.global_position.distance_to(desde) > 120.0:
		return
	var lista := _proyectiles()
	if cual < 0 or cual >= lista.size():
		return
	var p := (load(lista[cual]) as PackedScene).instantiate() as Proyectil
	p.jugador = isla.jugador
	p.solo_visual = true
	isla.add_child(p)
	p.lanzar(desde, hacia, clampf(rapidez, 1.0, 120.0))


## Anillos de los golpes de los demás (solo se ven).
static func onda(centro: Vector3, eje: Vector3, radio: float, color: Color, avance: float) -> void:
	if en_linea():
		_nodo.onda_vista.rpc(centro, eje, radio, color, avance)


@rpc("any_peer", "unreliable")
func onda_vista(centro: Vector3, eje: Vector3, radio: float, color: Color, avance: float) -> void:
	if _de() == 0 or isla == null or not centro.is_finite() or not eje.is_finite() or eje.length() < 0.1:
		return
	if isla.jugador.global_position.distance_to(centro) < 80.0:
		OndaExpansiva.crear(isla, centro, eje, clampf(radio, 0.1, 8.0), color, clampf(avance, 0.0, 6.0))


## Los tajos que sueltan los demás (solo se ven: el daño lo cuenta quien golpea).
static func tajo(desde: Vector3, hacia: Vector3, giro: float, atk: DatosAtaque) -> void:
	if en_linea():
		_nodo.tajo_visto.rpc(desde, hacia, giro, atk.tajo_ancho, atk.tajo_alcance, atk.tajo_rapidez, atk.tajo_color)


@rpc("any_peer", "unreliable")
func tajo_visto(desde: Vector3, hacia: Vector3, giro: float, ancho: float, alcance: float, rapidez: float, color: Color) -> void:
	if _de() == 0 or isla == null or not desde.is_finite() or not hacia.is_finite() or hacia.length() < 0.1 or not is_finite(giro):
		return
	if isla.jugador.global_position.distance_to(desde) < 90.0:
		var t := TajoVolador.crear_visto(isla, desde, hacia, giro, clampf(ancho, 0.2, 5.0), clampf(alcance, 1.0, 30.0), clampf(rapidez, 4.0, 60.0), color)
		t.jugador = isla.jugador


# =========================================================
# ENEMIGOS
# =========================================================

## ¿Puedo crear yo este enemigo? Si nadie lo tiene, lo pido y de momento no.
static func puedo_crear(id: Vector3i) -> bool:
	if not en_linea():
		return true
	var dueno: int = _nodo.duenos.get(id, 0)
	if dueno == _nodo.multiplayer.get_unique_id():
		return true
	if dueno == 0:
		_nodo._pedir(id)
		return _nodo.duenos.get(id, 0) == _nodo.multiplayer.get_unique_id()
	return false


## Lo movía otro y ha dejado de dar noticias (se le ha cortado la conexión): lo pido.
static func reclamar(id: Vector3i) -> void:
	if en_linea():
		_nodo._pedir(id)


## Sin dueño, o con uno que lleva un rato callado.
func _libre(id: Vector3i) -> bool:
	var dueno: int = duenos.get(id, 0)
	return dueno == 0 or (dueno != 1 and Time.get_ticks_msec() - int(_oido.get(dueno, 0)) > SILENCIO)


func _pedir(id: Vector3i) -> void:
	if multiplayer.is_server():
		if _libre(id):
			_dar_dueno(id, 1)
		return
	var ahora := Time.get_ticks_msec()
	if ahora - int(_pedidos.get(id, -10000)) > 1000:
		_pedidos[id] = ahora
		pedir_enemigo.rpc_id(1, id)


@rpc("any_peer", "reliable")
func pedir_enemigo(id: Vector3i) -> void:
	var peer := _de()
	if peer and multiplayer.is_server():
		if _libre(id):
			_dar_dueno(id, peer)
		else:
			dueno_es.rpc_id(peer, id, duenos[id])


## Me alejo: que lo mueva otro.
static func soltar(id: Vector3i) -> void:
	if not en_linea() or int(_nodo.duenos.get(id, 0)) != _nodo.multiplayer.get_unique_id():
		return
	if _nodo.multiplayer.is_server():
		_nodo._dar_dueno(id, 0)
	else:
		_nodo.duenos.erase(id)
		_nodo.soltar_enemigo.rpc_id(1, id)


@rpc("any_peer", "reliable")
func soltar_enemigo(id: Vector3i) -> void:
	var peer := _de()
	if peer and multiplayer.is_server() and int(duenos.get(id, 0)) == peer:
		_dar_dueno(id, 0)


func _dar_dueno(id: Vector3i, peer: int) -> void:
	dueno_es.rpc(id, peer)
	_poner_dueno(id, peer)


@rpc("authority", "reliable")
func dueno_es(id: Vector3i, peer: int) -> void:
	_poner_dueno(id, peer)


func _poner_dueno(id: Vector3i, peer: int) -> void:
	if peer == 0:
		duenos.erase(id)
	else:
		duenos[id] = peer
	_pedidos.erase(id)
	if isla == null:
		return
	var e := isla.enemigo_de(id)
	if e == null or e.muerto:
		return
	if peer == multiplayer.get_unique_id():
		e.tomar_control()
	elif peer != 0:
		e.hacer_marioneta()
	elif e.marioneta:
		# Se ha quedado sin dueño y lo tengo delante.
		_pedir(id)


func _mandar_enemigos() -> void:
	var lista := []
	for id: Vector3i in isla.enemigos_propios():
		var e := isla.enemigo_de(id)
		if e and not e.muerto:
			lista.append([id] + e.describir())
			if lista.size() >= 8:
				enemigos.rpc(lista)
				lista = []
	if not lista.is_empty():
		enemigos.rpc(lista)


@rpc("any_peer", "unreliable", "call_remote", 2)
func enemigos(lista: Array) -> void:
	var peer := _de()
	if peer == 0 or isla == null:
		return
	for d: Array in lista:
		var id: Vector3i = d[0]
		if int(duenos.get(id, 0)) != peer:
			continue
		var e := isla.enemigo_de(id)
		if e == null:
			e = isla.crear_marioneta(id, d[1])
		if e and e.marioneta and not e.muerto:
			e.recibir_estado(d)


static func golpear_enemigo(id: Vector3i, dano: float, fuerza: Vector3) -> void:
	if en_linea() and _nodo.duenos.has(id):
		_nodo.golpe_enemigo.rpc_id(_nodo.duenos[id], id, dano, fuerza)


@rpc("any_peer", "reliable")
func golpe_enemigo(id: Vector3i, dano: float, fuerza: Vector3) -> void:
	var e := _mio(id)
	if e and is_finite(dano) and fuerza.is_finite():
		e.recibir_dano(maxf(dano, 0.0), fuerza, remotos.get(_de()))


static func romper_enemigo(id: Vector3i, puntos: float) -> void:
	if en_linea() and _nodo.duenos.has(id):
		_nodo.rotura_enemigo.rpc_id(_nodo.duenos[id], id, puntos)


@rpc("any_peer", "reliable")
func rotura_enemigo(id: Vector3i, puntos: float) -> void:
	var e := _mio(id)
	if e and is_finite(puntos):
		e.romper_guardia(clampf(puntos, 0.0, 100.0))


## Número de este jugador en la partida (1 = quien la abrió, o jugando solo).
static func mi_numero() -> int:
	return _nodo.multiplayer.get_unique_id() if en_linea() else 1


static func efectos_enemigo(id: Vector3i, sangra: float, seg_sangra: float, frena: float, seg_frena: float) -> void:
	if en_linea() and _nodo.duenos.has(id):
		_nodo.efecto_enemigo.rpc_id(_nodo.duenos[id], id, sangra, seg_sangra, frena, seg_frena)


@rpc("any_peer", "reliable")
func efecto_enemigo(id: Vector3i, sangra: float, seg_sangra: float, frena: float, seg_frena: float) -> void:
	var e := _mio(id)
	if e and is_finite(sangra + seg_sangra + frena + seg_frena):
		e.sufrir_efectos(clampf(sangra, 0.0, 30.0), clampf(seg_sangra, 0.0, 10.0), clampf(frena, 0.0, 0.9), clampf(seg_frena, 0.0, 10.0))


static func atraer_enemigo(id: Vector3i, impulso: Vector3, duracion: float, aturdido: float) -> void:
	if en_linea() and _nodo.duenos.has(id):
		_nodo.tiron_enemigo.rpc_id(_nodo.duenos[id], id, impulso, duracion, aturdido)


@rpc("any_peer", "reliable")
func tiron_enemigo(id: Vector3i, impulso: Vector3, duracion: float, aturdido: float) -> void:
	var e := _mio(id)
	if e and impulso.is_finite():
		e.atraer(impulso, clampf(duracion, 0.0, 3.0), clampf(aturdido, 0.0, 5.0), remotos.get(_de()))


static func parar_enemigo(id: Vector3i, duracion: float) -> void:
	if en_linea() and _nodo.duenos.has(id):
		_nodo.parada_enemigo.rpc_id(_nodo.duenos[id], id, duracion)


@rpc("any_peer", "reliable")
func parada_enemigo(id: Vector3i, duracion: float) -> void:
	var e := _mio(id)
	if e:
		e.recibir_parada(clampf(duracion, 0.0, 5.0))


## El enemigo, si lo muevo yo y quien pregunta está en la partida.
func _mio(id: Vector3i) -> Enemigo:
	if _de() == 0 or isla == null:
		return null
	var e := isla.enemigo_de(id)
	return e if e and not e.marioneta and not e.muerto else null


static func ha_muerto(id: Vector3i) -> void:
	if en_linea():
		_nodo.duenos.erase(id)
		_nodo.muerte_enemigo.rpc(id)


@rpc("any_peer", "reliable")
func muerte_enemigo(id: Vector3i) -> void:
	if _de():
		duenos.erase(id)
		_cuando_haya_isla(func() -> void: isla.enemigo_muerto_fuera(id))


# =========================================================
# MUNDO
# =========================================================

static func recurso_golpeado(id: Vector3i, dano: float) -> void:
	if en_linea():
		_nodo.golpe_recurso.rpc(id, dano)


@rpc("any_peer", "reliable")
func golpe_recurso(id: Vector3i, dano: float) -> void:
	if _de() and isla:
		isla.vida.golpear_fuera(id, dano)


static func recurso_agotado(id: Vector3i, lejos: Vector3, segundos: float) -> void:
	if en_linea():
		_nodo.agotado.rpc(id, lejos, segundos)


@rpc("any_peer", "reliable")
func agotado(id: Vector3i, lejos: Vector3, segundos: float) -> void:
	if _de():
		_cuando_haya_isla(func() -> void: isla.vida.agotar_fuera(id, lejos, clampf(segundos, 1.0, 3600.0)))


static func pieza_puesta(p: Pieza) -> void:
	if en_linea():
		p.uid = nuevo_uid()
		_nodo.pieza_nueva.rpc(p.uid, p.datos.tipo, p.global_transform)


@rpc("any_peer", "reliable")
func pieza_nueva(uid: String, tipo: String, donde: Transform3D) -> void:
	if _de() and donde.is_finite():
		_cuando_haya_isla(func() -> void: isla.poner_pieza_fuera(uid, tipo, donde))


static func pieza_quitada(p: Pieza) -> void:
	if en_linea():
		_nodo.pieza_fuera.rpc(p.uid)


@rpc("any_peer", "reliable")
func pieza_fuera(uid: String) -> void:
	if _de():
		_cuando_haya_isla(func() -> void:
			var p := _pieza(uid)
			if p:
				p.queue_free())


static func puerta_movida(p: Pieza, angulo: float) -> void:
	if en_linea():
		_nodo.puerta.rpc(p.uid, angulo)


@rpc("any_peer", "reliable")
func puerta(uid: String, angulo: float) -> void:
	if _de():
		_cuando_haya_isla(func() -> void:
			var p := _pieza(uid)
			if p:
				p.mover_hoja(angulo))


func _pieza(uid: String) -> Pieza:
	for p in get_tree().get_nodes_in_group("piezas"):
		if uid != "" and (p as Pieza).uid == uid and not p.is_queued_for_deletion():
			return p
	return null


static func vestigio_cogido(celda: Vector2i) -> void:
	if en_linea():
		_nodo.vestigio.rpc(celda)


@rpc("any_peer", "reliable")
func vestigio(celda: Vector2i) -> void:
	if _de():
		_cuando_haya_isla(func() -> void: isla.ruinas.recoger_fuera(celda))


static func empieza_evento(bioma: StringName) -> void:
	if en_linea():
		_nodo.evento.rpc(bioma)


@rpc("any_peer", "reliable")
func evento(bioma: StringName) -> void:
	if _de() and isla:
		isla.clima.join_event(bioma)


## Cambia el clima de la partida para todos. Solo quien la abrió (o jugando solo). Ver BiomeHazardController.FORCED_CHOICES.
static func poner_clima(clave: String) -> void:
	if invitado():
		return
	if en_linea():
		_nodo.clima_elegido.rpc(clave)
	var mundo := nodo().get_tree().get_first_node_in_group("clima") as BiomeHazardController
	if mundo:
		mundo.force_weather(StringName(clave))


@rpc("authority", "reliable")
func clima_elegido(clave: String) -> void:
	if isla:
		isla.clima.force_weather(StringName(clave))


# =========================================================
# PERSONAJES DE LOS INVITADOS
# =========================================================

func enviar_personaje() -> void:
	if invitado() and isla:
		personaje.rpc_id(1, Guardado.capturar_jugador(isla.jugador))


@rpc("any_peer", "reliable")
func personaje(datos: Dictionary) -> void:
	var peer := _de()
	if peer and multiplayer.is_server() and var_to_bytes(datos).size() < 200000:
		invitados[_ids[peer]] = {"nombre": nombres[peer], "datos": datos}


## El anfitrión va a guardar y salir: que cada uno mande cómo está.
func pedir_personajes() -> void:
	if en_linea() and multiplayer.is_server() and nombres.size() > 1:
		manda_personaje.rpc()
		await get_tree().create_timer(0.5).timeout


@rpc("authority", "reliable")
func manda_personaje() -> void:
	enviar_personaje()
