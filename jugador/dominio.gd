class_name Dominio
extends Node
## Niveles de cada arma y los movimientos elegidos. Lo crea el jugador.
## Todas las armas suben de nivel y pegan más. Los movimientos y estilos nuevos solo los tienen las
## que llevan `maestria` (de momento, el hacha y el escudo).

signal cambio
signal subio(arma: DatosArma, nivel: int, nuevas: Array[MejoraMaestria])

## Clave del arma -> {"nivel": int, "exp": float, "puestos": {ranura: nombre de la mejora}}
var _datos := {}
## Clave -> copia del arma con lo elegido ya puesto.
var _mezclas := {}


func _de(arma: DatosArma) -> Dictionary:
	var clave := arma.resource_path
	if not _datos.has(clave):
		_datos[clave] = {"nivel": 1, "exp": 0.0, "puestos": {}}
	return _datos[clave]


func nivel(arma: DatosArma) -> int:
	return int(_de(arma)["nivel"]) if arma else 0


## Parte del nivel actual que ya está hecha, de 0 a 1.
func progreso(arma: DatosArma) -> float:
	var d := _de(arma)
	return 1.0 if d["nivel"] >= Maestria.NIVEL_MAX else float(d["exp"]) / Maestria.golpes_para(d["nivel"])


func multiplicador(arma: DatosArma) -> float:
	return 1.0 + Maestria.DANO_POR_NIVEL * maxi(nivel(arma) - 1, 0)


## Suma experiencia: 1 = un golpe a un enemigo.
func ganar(arma: DatosArma, cuanta: float) -> void:
	if arma == null:
		return
	var d := _de(arma)
	var antes: int = d["nivel"]
	d["exp"] += cuanta
	while d["nivel"] < Maestria.NIVEL_MAX and d["exp"] >= Maestria.golpes_para(d["nivel"]):
		d["exp"] -= Maestria.golpes_para(d["nivel"])
		d["nivel"] += 1
	if d["nivel"] == antes:
		return
	var nuevas: Array[MejoraMaestria] = []
	for m in mejoras(arma):
		if m.nivel > antes and m.nivel <= d["nivel"]:
			nuevas.append(m)
	_mezclas.erase(arma.resource_path)
	subio.emit(arma, d["nivel"], nuevas)
	cambio.emit()


## Lo que esa arma puede aprender (vacío si aún no está diseñado).
static func mejoras(arma: DatosArma) -> Array[MejoraMaestria]:
	return arma.maestria.desbloqueos if arma and arma.maestria else ([] as Array[MejoraMaestria])


## Sube un arma al nivel máximo sin cambiar los movimientos elegidos (botón de Ajustes).
func al_maximo(arma: DatosArma) -> void:
	var d := _de(arma)
	d["nivel"] = Maestria.NIVEL_MAX
	d["exp"] = 0.0
	_mezclas.erase(arma.resource_path)
	cambio.emit()


## La mejora puesta en una ranura, o null si está el movimiento de siempre.
func puesta(arma: DatosArma, ranura: String) -> MejoraMaestria:
	if arma == null:
		return null
	var elegida: Variant = _de(arma)["puestos"].get(ranura)
	for m in mejoras(arma):
		if m.ranura != ranura or m.nivel > nivel(arma):
			continue
		# Donde no había ningún movimiento, el primero que aprendes se pone solo.
		if m.nombre == elegida or (elegida == null and vacia(arma, ranura)):
			return m
	return null


## El arma no trae nada en esa ranura: solo lo tiene si lo aprende.
static func vacia(arma: DatosArma, ranura: String) -> bool:
	return MejoraMaestria.CAMPOS.has(ranura) and arma.get(MejoraMaestria.CAMPOS[ranura]) == null


## `mejora` null = volver al movimiento de siempre. Devuelve false si aún no está desbloqueada.
func elegir(arma: DatosArma, ranura: String, mejora: MejoraMaestria) -> bool:
	if mejora and mejora.nivel > nivel(arma):
		return false
	if mejora:
		_de(arma)["puestos"][ranura] = mejora.nombre
	elif vacia(arma, ranura):
		_de(arma)["puestos"][ranura] = ""
	else:
		_de(arma)["puestos"].erase(ranura)
	_mezclas.erase(arma.resource_path)
	cambio.emit()
	return true


## El arma con los movimientos elegidos: la que se usa para atacar.
func mezcla(arma: DatosArma) -> DatosArma:
	if arma == null or arma.maestria == null:
		return arma
	var clave := arma.resource_path
	if not _mezclas.has(clave):
		# Copia superficial: el recurso original no se toca nunca.
		var m := arma.duplicate() as DatosArma
		var estilo := puesta(arma, "estilo")
		if estilo:
			m.combo_ligero = estilo.combo_ligero
			m.combo_pesado = estilo.combo_pesado
		for ranura: String in MejoraMaestria.CAMPOS:
			var mejora := puesta(arma, ranura)
			if mejora:
				m.set(MejoraMaestria.CAMPOS[ranura], mejora.ataque)
		var ligero := puesta(arma, "ligero")
		if ligero:
			m.combo_ligero = ligero.combo_ligero
		var pesado := puesta(arma, "pesado")
		if pesado and not pesado.combo_pesado.is_empty():
			m.combo_pesado = pesado.combo_pesado
		elif pesado and not m.combo_pesado.is_empty():
			var combo := m.combo_pesado.duplicate()
			combo[0] = pesado.ataque
			m.combo_pesado = combo
		_mezclas[clave] = m
	return _mezclas[clave]


func capturar() -> Dictionary:
	return _datos.duplicate(true)


## Las claves solo se comparan con armas que ya tienes: nunca se carga nada desde la partida.
func restaurar(datos: Variant) -> void:
	_datos.clear()
	_mezclas.clear()
	if datos is Dictionary:
		for clave: String in datos:
			var d: Variant = datos[clave]
			if d is Dictionary:
				var puestos: Variant = d.get("puestos", {})
				_datos[clave] = {"nivel": clampi(int(d.get("nivel", 1)), 1, Maestria.NIVEL_MAX), "exp": maxf(float(d.get("exp", 0.0)), 0.0),
					"puestos": puestos if puestos is Dictionary else {}}
	cambio.emit()
