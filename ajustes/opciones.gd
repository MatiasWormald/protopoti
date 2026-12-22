class_name Opciones
extends RefCounted
## Opciones de la interfaz (Ajustes y menú de pausa). Se guardan en user://ajustes.cfg, igual que
## la calidad. Para añadir una: una línea en LISTA y leerla con Opciones.ver("clave").

static var ruta := "user://ajustes.cfg"

## clave -> [texto, valor de fábrica]
const LISTA := {
	"ver_enemigos": ["Vida y daño de los enemigos", true],
	"ver_minimapa": ["Minimapa", true],
	"ver_dificultad": ["Dificultad por tier", true],
}

static var _valores := {}


static func ver(clave: String) -> bool:
	if _valores.is_empty():
		var cfg := ConfigFile.new()
		cfg.load(ruta)
		for k: String in LISTA:
			_valores[k] = bool(cfg.get_value("interfaz", k, LISTA[k][1]))
	return _valores[clave]


static func poner(clave: String, valor: bool) -> void:
	ver(clave)
	_valores[clave] = valor
	var cfg := ConfigFile.new()
	cfg.load(ruta)
	cfg.set_value("interfaz", clave, valor)
	cfg.save(ruta)
