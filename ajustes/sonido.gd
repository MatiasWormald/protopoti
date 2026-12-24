class_name Sonido
extends RefCounted
## Volumen de cada canal. Los canales están en default_bus_layout.tres: al añadir un sonido, pon en su
## `bus` Musica, Efectos, Ambiente o Interfaz y ya obedece a los Ajustes.

const CANALES := {"vol_general": "Master", "vol_musica": "Musica", "vol_efectos": "Efectos", "vol_ambiente": "Ambiente", "vol_interfaz": "Interfaz"}


static func canal(clave: String) -> int:
	var i := AudioServer.get_bus_index(CANALES[clave])
	if i < 0:
		# Por si falta el archivo de canales.
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, CANALES[clave])
		AudioServer.set_bus_send(i, "Master")
	return i


static func poner_volumen(clave: String, por_ciento: float) -> void:
	var i := canal(clave)
	AudioServer.set_bus_mute(i, por_ciento <= 0.0)
	# Al cuadrado: así la mitad de la barra suena a la mitad.
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(pow(por_ciento / 100.0, 2.0), 0.0001)))


## Una nota corta por ese canal, para oír cómo queda al mover la barra.
static func muestra(nodo: Node, clave: String) -> void:
	var viejo := nodo.get_node_or_null("MuestraSonido")
	if viejo:
		viejo.free()
	var p := AudioStreamPlayer.new()
	p.name = "MuestraSonido"
	p.stream = _nota({"vol_musica": 392.0, "vol_ambiente": 196.0, "vol_efectos": 294.0}.get(clave, 523.0))
	p.bus = CANALES[clave]
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	nodo.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


static func _nota(hz: float) -> AudioStreamWAV:
	var ritmo := 22050
	var datos := PackedByteArray()
	var n := int(ritmo * 0.35)
	datos.resize(n * 2)
	for i in n:
		var t := float(i) / ritmo
		var s := (sin(TAU * hz * t) + 0.35 * sin(TAU * hz * 2.0 * t)) * exp(-9.0 * t) * minf(t * 200.0, 1.0)
		datos.encode_s16(i * 2, int(s * 16000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = ritmo
	w.data = datos
	return w


## Un solo nodo para todo el juego: calla al cambiar de ventana, si se ha pedido.
static func vigilar(arbol: SceneTree) -> void:
	if arbol.root.has_node("VigiaSonido"):
		return
	var v := Vigia.new()
	v.name = "VigiaSonido"
	arbol.root.add_child.call_deferred(v)


class Vigia extends Node:
	func _init() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _notification(que: int) -> void:
		if que == NOTIFICATION_APPLICATION_FOCUS_OUT and Opciones.ver("silencio_fuera"):
			AudioServer.set_bus_mute(0, true)
		elif que == NOTIFICATION_APPLICATION_FOCUS_IN:
			Opciones.aplicar("vol_general")
