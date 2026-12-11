class_name Estomago
extends Node
## Comida al estilo Valheim: hasta 3 comidas distintas a la vez. Cada una suma vida y
## estamina máximas mientras dura; nadie muere de hambre, pero sin comer eres frágil.
## El bonus se mantiene casi entero y cae rápido al final, cuando avisa para volver a comer.

signal cambio

const RANURAS := 3
## Por debajo de esta fracción restante la comida parpadea y se puede volver a comer.
const AVISO := 0.3

## Cada ranura: {"datos": DatosObjeto, "restante": float (segundos)}
var ranuras: Array[Dictionary] = []


func _process(delta: float) -> void:
	if ranuras.is_empty():
		return
	var antes := ranuras.size()
	for r in ranuras:
		r["restante"] = float(r["restante"]) - delta
	ranuras = ranuras.filter(func(r: Dictionary) -> bool: return float(r["restante"]) > 0.0)
	if ranuras.size() != antes:
		cambio.emit()


## Intenta comer. Devuelve "" si se comió, o el motivo si no.
func comer(datos: DatosObjeto) -> String:
	if datos == null or not datos.es_comida:
		return "No se puede comer"

	for r in ranuras:
		if r["datos"] == datos:
			if fraccion(r) > AVISO:
				return "Aún no tienes hambre de eso"
			r["restante"] = datos.duracion
			cambio.emit()
			return ""

	if ranuras.size() >= RANURAS:
		# Lleno: solo deja sustituir una comida que ya se está acabando.
		var peor := -1
		for i in ranuras.size():
			if fraccion(ranuras[i]) <= AVISO and (peor < 0 or fraccion(ranuras[i]) < fraccion(ranuras[peor])):
				peor = i
		if peor < 0:
			return "Estás lleno"
		ranuras.remove_at(peor)

	ranuras.append({"datos": datos, "restante": datos.duracion})
	cambio.emit()
	return ""


func fraccion(r: Dictionary) -> float:
	var d: DatosObjeto = r["datos"]
	return clampf(float(r["restante"]) / maxf(d.duracion, 0.001), 0.0, 1.0)


## Cuánto del bonus queda según el tiempo restante (1 = entero).
func factor(r: Dictionary) -> float:
	return 1.0 - pow(1.0 - fraccion(r), 3.0)


func bonus_vida() -> float:
	var total := 0.0
	for r in ranuras:
		total += (r["datos"] as DatosObjeto).vida * factor(r)
	return total


func bonus_estamina() -> float:
	var total := 0.0
	for r in ranuras:
		total += (r["datos"] as DatosObjeto).estamina * factor(r)
	return total


func regen_vida() -> float:
	var total := 0.0
	for r in ranuras:
		total += (r["datos"] as DatosObjeto).regen_vida
	return total


func vaciar() -> void:
	ranuras.clear()
	cambio.emit()
