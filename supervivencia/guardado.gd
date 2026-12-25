class_name Guardado
extends RefCounted
## Guardar y cargar la partida como JSON (datos simples, nunca objetos del motor).
##
##   - Escritura segura: se escribe un .tmp, la partida anterior pasa a .bak y el .tmp se
##     renombra. Si el juego se cierra a mitad, queda la partida vieja o la nueva, nunca una rota.
##   - Al cargar, si el archivo principal está dañado se usa el .bak.
##   - Cada partida lleva `version`. Si cambia el formato, sube VERSION y añade un paso en
##     migrar() (nunca borres los viejos: dejarían sin cargar las partidas de esa versión).
##   - El mundo no se guarda entero: se guarda la semilla y solo lo que cambió (árboles talados,
##     objetos del suelo, construcciones).

const VERSION := 1

## Sube cuando el mapa de la isla cambia tanto que una partida empezada ya no encaja.
##   1 = biomas según el clima · 2 = anillos por tier
const VERSION_MAPA := 2
const TEXTO_OBSOLETA := "Obsoleta: es de un mapa anterior de la isla"

## Escena de cada tipo de mundo. Las partidas sin `tipo_mundo` son anteriores a la isla.
const ESCENAS := {
	"prueba": "res://mundo/prueba/mundo_prueba.tscn",
	"isla": "res://mundo/isla/isla.tscn",
}

## Partida activa. Las partidas viven en user://partidas/ (en Windows:
## %APPDATA%\Godot\app_userdata\hollow impact\partidas\). El menú principal elige cuál;
## si se abre el mundo directamente desde el editor se usa "Pruebas del editor".
static var ruta := "user://partidas/pruebas_del_editor.json"
static var nombre_partida := "Pruebas del editor"
## Segundos jugados en la partida activa (lo suma el GestorPartida).
static var tiempo_jugado := 0.0


# =========================================================
# ARCHIVO
# =========================================================

## Escribe los datos sin riesgo de dejar una partida a medias. Devuelve OK o el error.
static func escribir(datos: Dictionary, destino: String = ruta) -> Error:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(destino.get_base_dir()))
	var tmp := destino + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	if not f.store_string(JSON.stringify(datos, "\t")):
		f.close()
		return ERR_FILE_CANT_WRITE
	f.close()
	var abs_destino := ProjectSettings.globalize_path(destino)
	if FileAccess.file_exists(destino):
		var abs_bak := abs_destino + ".bak"
		if FileAccess.file_exists(destino + ".bak"):
			DirAccess.remove_absolute(abs_bak)
		var e := DirAccess.rename_absolute(abs_destino, abs_bak)
		if e != OK:
			return e
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), abs_destino)


## Lee la partida (o su copia .bak si la principal está dañada).
## Devuelve {"datos": Dictionary, "error": String, "de_respaldo": bool}. datos vacío = nada cargable.
static func leer(origen: String = ruta) -> Dictionary:
	var error := ""
	for p in [origen, origen + ".bak"]:
		if not FileAccess.file_exists(p):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(p)) != OK or not json.data is Dictionary:
			error = "Partida dañada (%s, línea %d)" % [json.get_error_message(), json.get_error_line()]
			continue
		var datos: Dictionary = json.data
		var v := int(datos.get("version", 1))
		if v > VERSION:
			return {"datos": {}, "error": "La partida es de una versión más nueva del juego (v%d)" % v, "de_respaldo": false}
		datos = migrar(datos)
		if not _valida(datos):
			error = "Partida incompleta"
			continue
		return {"datos": datos, "error": error, "de_respaldo": p != origen}
	return {"datos": {}, "error": error, "de_respaldo": false}


static func existe(origen: String = ruta) -> bool:
	return FileAccess.file_exists(origen) or FileAccess.file_exists(origen + ".bak")


## Aplica las migraciones en orden hasta la versión actual.
static func migrar(datos: Dictionary) -> Dictionary:
	var v := int(datos.get("version", 1))  # sin campo = el primer formato
	while v < VERSION:
		# Un paso por versión, en orden. Ejemplo cuando exista la v2:
		#   match v:
		#       1: datos = _migrar_1_a_2(datos)   # p. ej. datos["dificultad"] = "normal"
		v += 1
		datos["version"] = v
	datos["version"] = v
	return datos


## Partidas de la isla hechas con un mapa anterior. No se borran, pero no se pueden abrir.
static func obsoleta(datos: Dictionary) -> bool:
	return tipo_de(datos) == "isla" and int((datos["mundo"] as Dictionary).get("mapa", 1)) < VERSION_MAPA


## Tamaño de la isla de una partida (las que no lo llevan son medianas).
static func tamano_de(datos: Dictionary) -> String:
	return String((datos["mundo"] as Dictionary).get("tamano", "mediano"))


static func _valida(d: Dictionary) -> bool:
	return d.has("semilla") and d.get("jugador") is Dictionary and d.get("mundo") is Dictionary


static func tipo_de(datos: Dictionary) -> String:
	var tipo := String(datos.get("tipo_mundo", "prueba"))
	return tipo if ESCENAS.has(tipo) else "prueba"


static func tipo_del_mundo(mundo: Node) -> String:
	return String(mundo.get("tipo_mundo")) if "tipo_mundo" in mundo else "prueba"


# =========================================================
# CAPTURAR (estado del juego -> datos)
# =========================================================

static func capturar(mundo: Node) -> Dictionary:
	var j: Node3D = mundo.get_tree().get_first_node_in_group("jugador")
	var ciclo: Node = mundo.get_tree().get_first_node_in_group("ciclo_dia")
	var estado := {
		"hora": float(ciclo.get("hora")) if ciclo else 8.0,
		"objetos": _capturar_objetos(mundo),
		"construcciones": _capturar_construcciones(mundo),
	}
	if mundo.has_method("capturar_mundo"):
		estado.merge(mundo.call("capturar_mundo"))
	else:
		estado["recursos_agotados"] = _capturar_recursos(mundo)
	if mundo.get("clima") is BiomeHazardController:
		estado["clima"] = String((mundo.get("clima") as BiomeHazardController).forced_weather())
	return {
		"version": VERSION,
		"fecha": Time.get_datetime_string_from_system(),
		"nombre": nombre_partida,
		"tiempo_jugado": snappedf(tiempo_jugado, 0.1),
		"semilla": int(mundo.get("semilla")),
		"tipo_mundo": tipo_del_mundo(mundo),
		"jugador": capturar_jugador(j),
		"mundo": estado,
	}


static func capturar_jugador(j: Node3D) -> Dictionary:
	var armas: Array[String] = []
	for a in j.get("armas"):
		armas.append((a as Resource).resource_path)
	var comida: Array = []
	var estomago: Estomago = j.get("estomago")
	for r in estomago.ranuras:
		comida.append({"id": (r["datos"] as DatosObjeto).id, "restante": float(r["restante"])})
	var modelo: Node3D = j.get("modelo")
	var pivote: Node3D = j.get("pivote_camara")
	return {
		"pos": _v3(j.global_position),
		"giro": modelo.rotation.y,
		"camara": pivote.rotation.y,
		"vida": float(j.get("vida")),
		"estamina": float(j.get("estamina")),
		"inventario": (j.get("inventario") as Dictionary).duplicate(),
		"conocidos": (j.get("conocidos") as Dictionary).keys(),
		"armas": armas,
		"arma_actual": int(j.get("indice_arma")),
		"maestria": (j.get("dominio") as Dominio).capturar(),
		"huecos": (j.get("huecos") as Array).duplicate(),
		"comida": comida,
	}


## Recursos se identifican por su posición (el mundo sale igual con la misma semilla).
static func _clave(pos: Vector3) -> String:
	return "%.1f,%.1f" % [pos.x, pos.z]


static func _capturar_recursos(mundo: Node) -> Dictionary:
	var lista := {}
	for r in mundo.get_tree().get_nodes_in_group("recursos"):
		var rec := r as Recurso
		if rec and rec.esta_agotado:
			lista[_clave(rec.global_position)] = rec.tiempo_para_reaparecer()
	return lista


static func _capturar_objetos(mundo: Node) -> Array:
	var lista: Array = []
	for o in mundo.get_tree().get_nodes_in_group("recogibles"):
		var rc := o as Recogible
		# Los que pone la isla salen de la semilla: no hace falta guardarlos.
		if rc and not rc._recogido and not rc.is_queued_for_deletion() and not rc.has_meta("de_la_isla"):
			lista.append({"tipo": rc.tipo, "cantidad": rc.cantidad, "flota": rc.flotante, "pos": _v3(rc.global_position)})
	return lista


static func _capturar_construcciones(mundo: Node) -> Array:
	var lista: Array = []
	for p in mundo.get_tree().get_nodes_in_group("piezas"):
		var pieza := p as Pieza
		if pieza == null or pieza.is_queued_for_deletion():
			continue
		var d := {"tipo": pieza.datos.tipo, "pos": _v3(pieza.global_position), "giro": pieza.global_rotation.y}
		if pieza.uid != "":
			d["uid"] = pieza.uid
		if pieza.hoja:
			d["puerta"] = pieza.hoja.rotation.y
		lista.append(d)
	return lista


# =========================================================
# APLICAR (datos -> estado del juego)
# =========================================================

static func aplicar(mundo: Node, datos: Dictionary) -> void:
	var m: Dictionary = datos["mundo"]
	var ciclo: Node = mundo.get_tree().get_first_node_in_group("ciclo_dia")
	if ciclo:
		ciclo.set("hora", fposmod(float(m.get("hora", 8.0)), 24.0))
	if mundo.has_method("restaurar_mundo"):
		mundo.call("restaurar_mundo", m)
	else:
		_aplicar_recursos(mundo, m.get("recursos_agotados", {}))
	if mundo.get("clima") is BiomeHazardController:
		(mundo.get("clima") as BiomeHazardController).force_weather(StringName(String(m.get("clima", ""))))
	_aplicar_objetos(mundo, m.get("objetos", []))
	_aplicar_construcciones(mundo, m.get("construcciones", []))
	# Un invitado que entra por primera vez todavía no tiene personaje guardado.
	if not (datos["jugador"] as Dictionary).is_empty():
		_aplicar_jugador(mundo.get_tree().get_first_node_in_group("jugador"), datos["jugador"])
	if mundo.has_method("tras_cargar"):
		mundo.call("tras_cargar")


static func _aplicar_jugador(j: Node3D, d: Dictionary) -> void:
	# Armas: solo recursos del juego (res://armas/*.tres). Nunca se carga una ruta cualquiera
	# de un archivo de partida, porque podría ejecutar código ajeno.
	var armas: Array[DatosArma] = []
	for ruta_arma in d.get("armas", []):
		var r := String(ruta_arma)
		if r.begins_with("res://armas/") and r.ends_with(".tres") and ResourceLoader.exists(r):
			var arma := load(r) as DatosArma
			if arma:
				armas.append(arma)
	if not armas.is_empty():
		j.set("armas", armas)
		j.call("_equipar", clampi(int(d.get("arma_actual", 0)), 0, armas.size() - 1))

	var inventario: Dictionary[String, int] = {}
	var inv_guardado: Dictionary = d.get("inventario", {})
	for id in inv_guardado:
		var n := int(inv_guardado[id])
		if n > 0:
			inventario[String(id)] = n
	j.set("inventario", inventario)

	(j.get("dominio") as Dominio).restaurar(d.get("maestria", {}))
	j.call("_escribir_arma")

	# Sitio de cada cosa. Es solo orden: lo que no tengas se descarta al ordenar.
	var huecos: Array[String] = []
	for c in d.get("huecos", []):
		huecos.append(String(c))
	j.set("huecos", huecos)
	j.call("ordenar_huecos")

	var conocidos: Dictionary[String, bool] = {}
	for id in d.get("conocidos", []):
		conocidos[String(id)] = true
	j.set("conocidos", conocidos)

	var estomago: Estomago = j.get("estomago")
	estomago.ranuras.clear()
	for c in d.get("comida", []):
		var obj := Catalogo.objeto(String(c.get("id", "")))
		if obj and obj.es_comida and estomago.ranuras.size() < Estomago.RANURAS:
			estomago.ranuras.append({"datos": obj, "restante": clampf(float(c.get("restante", 0.0)), 0.0, obj.duracion)})
	estomago.cambio.emit()

	var pos := _a_v3(d.get("pos", []), j.global_position)
	j.global_position = pos
	j.set("velocity", Vector3.ZERO)
	(j.get("modelo") as Node3D).rotation.y = float(d.get("giro", 0.0))
	(j.get("pivote_camara") as Node3D).rotation.y = float(d.get("camara", 0.0))

	j.call("_actualizar_maximos")
	j.set("vida", clampf(float(d.get("vida", 1.0)), 1.0, float(j.get("vida_max"))))
	j.set("estamina", clampf(float(d.get("estamina", 0.0)), 0.0, float(j.get("estamina_max"))))
	j.call("_actualizar_maximos")
	var hud = j.get("hud")
	if hud:
		hud.call("set_inventario", inventario)
	j.emit_signal("inventario_cambiado")


static func _aplicar_recursos(mundo: Node, agotados: Dictionary) -> void:
	for r in mundo.get_tree().get_nodes_in_group("recursos"):
		var rec := r as Recurso
		if rec == null:
			continue
		var clave := _clave(rec.global_position)
		if agotados.has(clave) and not rec.esta_agotado:
			rec.cargar_agotado(float(agotados[clave]))


static func _aplicar_objetos(mundo: Node, objetos: Array) -> void:
	# Se quitan los objetos sueltos generados y se ponen los guardados.
	for o in mundo.get_tree().get_nodes_in_group("recogibles"):
		o.remove_from_group("recogibles")
		o.queue_free()
	var padre: Node = mundo.call("contenedor_recursos") if mundo.has_method("contenedor_recursos") else mundo
	if padre == null:
		padre = mundo
	for d in objetos:
		var tipo := String(d.get("tipo", ""))
		if tipo == "" or Catalogo.objeto(tipo) == null:
			continue
		var rc := Recogible.crear(tipo, maxi(int(d.get("cantidad", 1)), 1), bool(d.get("flota", false)))
		rc.retraso_recoger = 0.4
		padre.add_child(rc)
		rc.global_position = _a_v3(d.get("pos", []), Vector3.ZERO)


static func _aplicar_construcciones(mundo: Node, piezas: Array) -> void:
	var tipos := {}
	for dp in Catalogo.piezas():
		tipos[dp.tipo] = dp
	for p in mundo.get_tree().get_nodes_in_group("piezas"):
		p.remove_from_group("piezas")
		p.remove_from_group("estaciones")
		p.remove_from_group("interactuables")
		p.queue_free()
	var contenedor := mundo.get_node_or_null("Construcciones")
	if contenedor == null:
		contenedor = Node3D.new()
		contenedor.name = "Construcciones"
		mundo.add_child(contenedor)
	for d in piezas:
		var datos: DatosPieza = tipos.get(String(d.get("tipo", "")))
		if datos == null:
			continue
		var pieza := Pieza.crear(datos)
		pieza.uid = String(d.get("uid", ""))
		contenedor.add_child(pieza)
		pieza.global_transform = Transform3D(Basis(Vector3.UP, float(d.get("giro", 0.0))), _a_v3(d.get("pos", []), Vector3.ZERO))
		if d.has("puerta"):
			pieza.fijar_puerta(float(d["puerta"]))


# =========================================================
# UTILIDADES
# =========================================================

static func _v3(v: Vector3) -> Array:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]


static func _a_v3(a, por_defecto: Vector3) -> Vector3:
	if a is Array and a.size() == 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return por_defecto
