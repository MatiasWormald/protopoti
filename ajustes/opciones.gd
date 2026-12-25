class_name Opciones
extends RefCounted
## Opciones del juego (Ajustes, en el menú principal y en la pausa). Se guardan en user://ajustes.cfg,
## junto a la calidad y las teclas. Para añadir una: una línea en LISTA y leerla con Opciones.valor("clave").
## Las pestañas las dibuja ui/panel_ajustes.gd.

static var ruta := "user://ajustes.cfg"

## clave -> [texto, valor de fábrica, sección del archivo]
const LISTA := {
	# Sonido (de 0 a 100)
	"vol_general": ["Volumen general", 80.0, "sonido"],
	"vol_musica": ["Música", 70.0, "sonido"],
	"vol_efectos": ["Efectos", 100.0, "sonido"],
	"vol_ambiente": ["Ambiente", 80.0, "sonido"],
	"vol_interfaz": ["Menús", 80.0, "sonido"],
	"silencio_fuera": ["Silenciar al cambiar de ventana", true, "sonido"],
	# Controles
	"sensibilidad": ["Sensibilidad del ratón", 100.0, "controles"],
	"invertir_y": ["Invertir el eje vertical", false, "controles"],
	"agacharse_mantener": ["Agacharse solo mientras se pulsa", false, "controles"],
	# Gráficos
	"pantalla_completa": ["Pantalla completa", false, "graficos"],
	"vsync": ["Sincronización vertical", true, "graficos"],
	"fps_max": ["Límite de fotogramas", 0.0, "graficos"],
	"campo_vision": ["Campo de visión", 65.0, "graficos"],
	"sacudida": ["Sacudida de la cámara", 100.0, "graficos"],
	# Lo que se ve en pantalla
	"ver_enemigos": ["Vida y daño de los enemigos", true, "interfaz"],
	"ver_minimapa": ["Minimapa", true, "interfaz"],
	"ver_dificultad": ["Dificultad por tier", true, "interfaz"],
	"ver_sigilo": ["Ojo de sigilo al agacharte", true, "interfaz"],
	"ver_ayuda": ["Teclas abajo de la pantalla", true, "interfaz"],
}

static var _valores := {}
## Quien quiera enterarse de los cambios: recibe la clave ("teclas" si ha sido una tecla).
static var _oyentes: Array[Callable] = []


static func valor(clave: String) -> Variant:
	if _valores.is_empty():
		var cfg := ConfigFile.new()
		cfg.load(ruta)
		for k: String in LISTA:
			var v: Variant = cfg.get_value(LISTA[k][2], k, LISTA[k][1])
			_valores[k] = v if typeof(v) == typeof(LISTA[k][1]) else LISTA[k][1]
	return _valores[clave]


static func ver(clave: String) -> bool:
	return bool(valor(clave))


## guardar = false mientras se arrastra una barra: se nota ya y se escribe al soltarla.
static func poner(clave: String, nuevo: Variant, guardar := true) -> void:
	valor(clave)
	_valores[clave] = nuevo
	aplicar(clave)
	avisar(clave)
	if guardar:
		escribir([clave])


static func escribir(claves: Array) -> void:
	var cfg := ConfigFile.new()
	cfg.load(ruta)
	for clave: String in claves:
		cfg.set_value(LISTA[clave][2], clave, _valores[clave])
	cfg.save(ruta)


## Vuelve a los valores de fábrica de una sección.
static func de_fabrica(seccion: String) -> void:
	var claves := []
	for k: String in LISTA:
		if LISTA[k][2] == seccion:
			valor(k)
			_valores[k] = LISTA[k][1]
			aplicar(k)
			avisar(k)
			claves.append(k)
	escribir(claves)


static func al_cambiar(quien: Callable) -> void:
	_oyentes.append(quien)


static func avisar(clave: String) -> void:
	_oyentes = _oyentes.filter(func(c: Callable) -> bool: return c.is_valid())
	for c in _oyentes:
		c.call(clave)


## Lo que no depende de estar jugando: volumen y ventana. Se llama al arrancar con cada clave.
static func aplicar_todo() -> void:
	for k: String in LISTA:
		aplicar(k)


static func aplicar(clave: String) -> void:
	if clave.begins_with("vol_"):
		Sonido.poner_volumen(clave, valor(clave))
		return
	if DisplayServer.get_name() == "headless":
		return
	match clave:
		"pantalla_completa":
			var completa := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
			if ver(clave) != completa:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if ver(clave) else DisplayServer.WINDOW_MODE_WINDOWED)
		"vsync":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if ver(clave) else DisplayServer.VSYNC_DISABLED)
		"fps_max":
			Engine.max_fps = int(valor(clave))
