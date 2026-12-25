class_name Catalogo
extends RefCounted
## Carga una sola vez todos los objetos y recetas de sus carpetas.
## Para añadir un objeto o receta basta con crear el .tres en la carpeta: no hay que tocar código.

const CARPETA_OBJETOS := "res://supervivencia/objetos/"
const CARPETA_RECETAS := "res://supervivencia/recetas/"
const CARPETA_PIEZAS := "res://supervivencia/construccion/piezas/"

const NOMBRES_ESTACION := {"": "", "banco": "Banco de trabajo", "fogata": "Fogata"}

static var _objetos: Dictionary[String, DatosObjeto] = {}
static var _recetas: Array[DatosReceta] = []
static var _piezas: Array[DatosPieza] = []
static var _cargado := false


static func _cargar() -> void:
	if _cargado:
		return
	_cargado = true
	for res in _leer_carpeta(CARPETA_OBJETOS):
		var obj := res as DatosObjeto
		if obj and obj.id != "":
			_objetos[obj.id] = obj
	for res in _leer_carpeta(CARPETA_RECETAS):
		var rec := res as DatosReceta
		if rec:
			_recetas.append(rec)
	for res in _leer_carpeta(CARPETA_PIEZAS):
		var pz := res as DatosPieza
		if pz:
			_piezas.append(pz)
	var orden_cat := DatosPieza.CATEGORIAS.keys()
	_piezas.sort_custom(func(a: DatosPieza, b: DatosPieza) -> bool:
		var ca := orden_cat.find(a.categoria)
		var cb := orden_cat.find(b.categoria)
		return a.orden < b.orden if ca == cb else ca < cb)
	_recetas.sort_custom(func(a: DatosReceta, b: DatosReceta) -> bool: return a.nombre < b.nombre)


static func _leer_carpeta(ruta: String) -> Array[Resource]:
	var lista: Array[Resource] = []
	# list_directory funciona también en el juego exportado (los .tres pasan a .remap).
	for archivo in ResourceLoader.list_directory(ruta):
		if archivo.ends_with(".tres") or archivo.ends_with(".res"):
			var res := load(ruta + archivo)
			if res:
				lista.append(res)
	return lista


static func objeto(id: String) -> DatosObjeto:
	_cargar()
	return _objetos.get(id)


static func objetos() -> Array[DatosObjeto]:
	_cargar()
	var lista: Array[DatosObjeto] = []
	lista.assign(_objetos.values())
	return lista


static func nombre(id: String) -> String:
	var obj := objeto(id)
	return obj.nombre if obj and obj.nombre != "" else id.capitalize()


static func recetas() -> Array[DatosReceta]:
	_cargar()
	return _recetas


static func piezas() -> Array[DatosPieza]:
	_cargar()
	return _piezas


## La pieza de un tipo (los planos no cuentan: están hechos de otras).
static func pieza(tipo: String) -> DatosPieza:
	_cargar()
	for p in _piezas:
		if p.tipo == tipo and tipo != "plano":
			return p
	return null


static func piezas_de(categoria: String) -> Array[DatosPieza]:
	return piezas().filter(func(p: DatosPieza) -> bool: return p.categoria == categoria)


static func nombre_estacion(estacion: String) -> String:
	return NOMBRES_ESTACION.get(estacion, estacion.capitalize())


## Comprueba si se puede fabricar. Devuelve "" si sí, o el motivo si no.
static func motivo_no_fabricable(receta: DatosReceta, inventario: Dictionary, estaciones: Array, armas: Array) -> String:
	if receta.arma and receta.arma in armas:
		return "Ya la tienes"
	var res := objeto(receta.resultado)
	if res and res.unico and int(inventario.get(receta.resultado, 0)) > 0:
		return "Ya lo tienes"
	if receta.estacion != "" and not receta.estacion in estaciones:
		return "Necesitas: " + nombre_estacion(receta.estacion)
	for id in receta.ingredientes:
		if int(inventario.get(id, 0)) < receta.ingredientes[id]:
			return "Faltan materiales"
	return ""
