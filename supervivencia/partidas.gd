class_name Partidas
extends RefCounted
## Lista de partidas guardadas. Cada partida es un archivo en user://partidas/:
##   nombre.json (la partida), nombre.json.bak (copia anterior) y nombre.png (miniatura).
## La partida activa es la de Guardado.ruta.

static var carpeta := "user://partidas/"
## La partida única de versiones anteriores del juego (se importa una vez, sin borrarla).
static var antigua := "user://partida.json"


static func asegurar_carpeta() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(carpeta))


## Si había una partida del sistema anterior (un solo archivo) y aún no hay partidas
## nuevas, se copia a la carpeta. El archivo original se deja donde estaba.
static func importar_antigua() -> String:
	asegurar_carpeta()
	if not FileAccess.file_exists(antigua) or not listar().is_empty():
		return ""
	var r := Guardado.leer(antigua)
	var datos: Dictionary = r["datos"]
	if datos.is_empty():
		return ""
	if String(datos.get("nombre", "")) == "":
		datos["nombre"] = "Mi partida"
	var destino := ruta_nueva(datos["nombre"])
	return destino if Guardado.escribir(datos, destino) == OK else ""


## Todas las partidas, de la más reciente a la más antigua.
## Cada una: {ruta, nombre, fecha, semilla, tipo, tiempo_jugado, error}
static func listar() -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	var dir := DirAccess.open(carpeta)
	if dir == null:
		return lista
	for archivo in dir.get_files():
		if not archivo.ends_with(".json"):
			continue
		var ruta := carpeta + archivo
		var r := Guardado.leer(ruta)
		var d: Dictionary = r["datos"]
		lista.append({
			"ruta": ruta,
			"nombre": String(d.get("nombre", archivo.get_basename())) if not d.is_empty() else archivo.get_basename(),
			"fecha": String(d.get("fecha", "")),
			"semilla": int(d.get("semilla", 0)),
			"tipo": Guardado.tipo_de(d),
			"tamano": Guardado.tamano_de(d) if not d.is_empty() else "",
			"tiempo_jugado": float(d.get("tiempo_jugado", 0.0)),
			"error": String(r["error"]) if d.is_empty() else (Guardado.TEXTO_OBSOLETA if Guardado.obsoleta(d) else ""),
		})
	lista.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["fecha"] > b["fecha"])
	return lista


## Ruta libre para una partida nueva a partir de su nombre ("Mi base" -> user://partidas/mi_base.json).
static func ruta_nueva(nombre: String) -> String:
	asegurar_carpeta()
	var base := ""
	for ch in nombre.to_lower().strip_edges():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			base += ch
		elif ch in [" ", "-", "_"] and not base.ends_with("_"):
			base += "_"
		else:
			match ch:
				"á": base += "a"
				"é": base += "e"
				"í": base += "i"
				"ó", "ö": base += "o"
				"ú", "ü": base += "u"
				"ñ": base += "n"
	base = base.strip_edges().trim_suffix("_").trim_prefix("_").left(40)
	if base == "":
		base = "partida"
	var ruta := carpeta + base + ".json"
	var n := 2
	while FileAccess.file_exists(ruta) or FileAccess.file_exists(ruta + ".bak"):
		ruta = carpeta + "%s_%d.json" % [base, n]
		n += 1
	return ruta


## Borra una partida (el archivo, su copia .bak y su miniatura). No se puede deshacer.
## Solo borra archivos de user://partidas/.
static func eliminar(ruta: String) -> bool:
	if not ruta.begins_with(carpeta) or not ruta.ends_with(".json") or ruta.contains(".."):
		return false
	var borrado := false
	for p in [ruta, ruta + ".bak", ruta + ".tmp", miniatura_ruta(ruta)]:
		if FileAccess.file_exists(p):
			borrado = DirAccess.remove_absolute(ProjectSettings.globalize_path(p)) == OK or borrado
	return borrado


static func miniatura_ruta(ruta: String) -> String:
	return ruta.get_basename() + ".png"


static func miniatura(ruta: String) -> Texture2D:
	var p := miniatura_ruta(ruta)
	if not FileAccess.file_exists(p):
		return null
	var img := Image.load_from_file(ProjectSettings.globalize_path(p))
	return ImageTexture.create_from_image(img) if img and not img.is_empty() else null


## Guarda una miniatura de lo que se ve en pantalla (sin la interfaz si se puede).
static func guardar_miniatura(ruta: String, vista: Viewport) -> void:
	if DisplayServer.get_name() == "headless" or vista == null:
		return
	var img := vista.get_texture().get_image()
	if img == null or img.is_empty():
		return
	var alto := 180
	img.resize(int(alto * float(img.get_width()) / float(img.get_height())), alto, Image.INTERPOLATE_BILINEAR)
	img.save_png(ProjectSettings.globalize_path(miniatura_ruta(ruta)))


static func fecha_legible(fecha_iso: String) -> String:
	# "2026-12-11T01:26:34" -> "11/12/2026 01:26"
	if fecha_iso.length() < 16:
		return fecha_iso
	return "%s/%s/%s %s" % [fecha_iso.substr(8, 2), fecha_iso.substr(5, 2), fecha_iso.substr(0, 4), fecha_iso.substr(11, 5)]


static func tiempo_legible(segundos: float) -> String:
	var m := int(segundos / 60.0)
	return "%d h %02d min" % [m / 60, m % 60] if m >= 60 else "%d min" % m
