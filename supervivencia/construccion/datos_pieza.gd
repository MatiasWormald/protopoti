@tool
class_name DatosPieza
extends Resource
## Una pieza de construcción. Cada .tres de supervivencia/construccion/piezas/ es una.
## La forma la define `tipo` (ver Pieza); aquí van el nombre, el coste y dónde sale en el menú.

const CATEGORIAS := {"estructura": "Estructura", "techo": "Techos", "muebles": "Muebles", "planos": "Casas completas"}

@export var nombre: String = ""
@export_enum("suelo", "cimiento", "pared", "media_pared", "ventana", "puerta", "poste", "tejado", "hastial", "escalera", "valla", "antorcha", "fogata", "banco", "plano") var tipo: String = "suelo"
@export_enum("estructura", "techo", "muebles", "planos") var categoria: String = "estructura"
@export var descripcion: String = ""
## Materiales que cuesta. Al desmontarla se devuelven enteros. Los planos cuestan la suma de sus piezas.
@export var coste: Dictionary[String, int] = {"madera": 2}
## Posición dentro de su categoría (tecla 1, 2, 3...).
@export var orden: int = 0
## Si es false se puede poner lejos de un banco de trabajo (el propio banco).
@export var necesita_banco: bool = true
## Objeto de la mochila que la coloca. Al desmontarla se devuelve el objeto en vez de los materiales.
@export var objeto: String = ""
## Solo planos: cuántas celdas de 3 m tiene de ancho y de fondo (el fondo siempre es 2: el tejado es a dos aguas).
@export var celdas: Vector2i = Vector2i.ZERO


func lo_que_cuesta() -> Dictionary:
	if tipo != "plano":
		return coste
	var total := {}
	for p in Planos.casa(celdas):
		var suya := Catalogo.pieza(p[0])
		for id in suya.coste:
			total[id] = int(total.get(id, 0)) + suya.coste[id]
	return total
