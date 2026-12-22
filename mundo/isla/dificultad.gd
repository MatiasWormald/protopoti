class_name Dificultad
extends RefCounted
## Dificultad de cada tier. Sube al matar al jefe de un bioma y multiplica la vida y el ataque
## de los enemigos.
##
## Cada nivel son dos contadores, "avance,iguales": 1,0 = 100 %, 0,1 = 10 %, 0,10 = 100 %.
##   - Cada jefe de un tier sube ese mismo tier en 0,1.
##   - El primer jefe de un tier sube los tiers más bajos en 1,0; los siguientes, en 0,1.
##   - El tier 0 (`fixed`) no cambia. Los especiales suben como el tier de `grows_as_tier`.
##
## Los valores están en biomes/biomes_config.json (`world.tiers` y `world.specials`): `level` es
## el nivel al empezar, y `health` y `damage`, lo fuertes que son de base los enemigos del tier.

signal cambio(texto: String)

## La de la isla abierta (null en los demás mundos).
static var activa: Dificultad

## id del bioma -> true
var jefes := {}

var _tiers: Array = []
var _premios: Dictionary = {}
var _especiales: Dictionary = {}
var _biomas: Array[BiomeData] = []


func _init(biomas: Array[BiomeData], mundo: Dictionary) -> void:
	_biomas = biomas
	_tiers = mundo["tiers"]
	_premios = mundo.get("boss_rewards", {})
	_especiales = mundo["specials"]


## Un bioma tiene jefe si no es del tier 0 ni especial.
func tiene_jefe(b: BiomeData) -> bool:
	return b.tier > 0 and not b.special


func jefes_de(tier: int) -> int:
	return _biomas.filter(func(b: BiomeData) -> bool: return b.tier == tier and tiene_jefe(b)).size()


func derrotados_de(tier: int) -> int:
	return _biomas.filter(func(b: BiomeData) -> bool: return b.tier == tier and jefes.has(String(b.id))).size()


## [avance, iguales] de un tier.
func nivel(tier: int, especial: bool = false) -> Vector2i:
	var ficha := _especiales if especial else _tier(tier)
	var n := Vector2i(int(ficha["level"][0]), int(ficha["level"][1]))
	if ficha.get("fixed", false):
		return n
	var como := int(_especiales["grows_as_tier"]) if especial else tier
	n.y += derrotados_de(como)
	for t: Dictionary in _tiers:
		var muertos := derrotados_de(int(t["tier"])) if int(t["tier"]) > como else 0
		if muertos > 0:
			n += Vector2i(1, muertos - 1)
	return n


static func multiplicador(n: Vector2i) -> float:
	return n.x + n.y * 0.1


func vida_de(b: BiomeData) -> float:
	return float(_ficha(b)["health"]) * multiplicador(nivel(b.tier, b.special))


func dano_de(b: BiomeData) -> float:
	return float(_ficha(b)["damage"]) * multiplicador(nivel(b.tier, b.special))


## Apunta un jefe derrotado. Devuelve false si ya lo estaba.
func derrotar(b: BiomeData) -> bool:
	if jefes.has(String(b.id)) or not tiene_jefe(b):
		return false
	var antes := resumen()
	jefes[String(b.id)] = true
	var partes: Array[String] = []
	var ahora := resumen()
	for i in ahora.size():
		if ahora[i]["nivel"] != antes[i]["nivel"]:
			partes.append("%s %s → %s" % [ahora[i]["nombre"], texto_nivel(antes[i]["nivel"]), texto_nivel(ahora[i]["nivel"])])
	cambio.emit("Sube la dificultad\n" + "\n".join(partes))
	return true


## (vida, estamina) que dan en total los jefes derrotados. El primero de cada tier da más, para
## poder entrar al siguiente; los demás suben algo menos de lo que sube la dificultad.
func mejoras() -> Vector2:
	var total := Vector2.ZERO
	for t: Dictionary in _tiers:
		var n := derrotados_de(int(t["tier"]))
		if n > 0:
			total += _premio("first") + _premio("next") * (n - 1)
	return total


func _premio(cual: String) -> Vector2:
	var p: Dictionary = _premios.get(cual, {})
	return Vector2(float(p.get("health", 0.0)), float(p.get("stamina", 0.0)))


static func texto_nivel(n: Vector2i) -> String:
	return "%d,%d" % [n.x, n.y]


## Una línea por tier, para la interfaz: {nombre, nivel, tier, especial, jefes, muertos}.
func resumen() -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	for t: Dictionary in _tiers:
		var n := int(t["tier"])
		lista.append({"nombre": String(t["name"]), "nivel": nivel(n), "tier": n, "especial": false, "jefes": jefes_de(n), "muertos": derrotados_de(n)})
	lista.append({"nombre": String(_especiales["name"]), "nivel": nivel(0, true), "tier": -1, "especial": true, "jefes": 0, "muertos": 0})
	return lista


func capturar() -> Array:
	return jefes.keys()


func restaurar(datos: Variant) -> void:
	jefes.clear()
	if datos is Array:
		for id in datos:
			jefes[String(id)] = true
	cambio.emit("")


func _ficha(b: BiomeData) -> Dictionary:
	return _especiales if b.special else _tier(b.tier)


func _tier(tier: int) -> Dictionary:
	for t: Dictionary in _tiers:
		if int(t["tier"]) == tier:
			return t
	return _tiers[-1]
