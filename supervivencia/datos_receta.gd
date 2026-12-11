@tool
class_name DatosReceta
extends Resource
## Una receta de fabricación. Cada .tres de supervivencia/recetas/ es una.
## La receta aparece en el menú en cuanto has recogido alguno de sus ingredientes,
## así el propio menú te enseña el siguiente objetivo.

@export var nombre: String = ""
## id del objeto -> cantidad necesaria. Ejemplo: {"rama": 4, "piedra": 6}
@export var ingredientes: Dictionary[String, int] = {}
## Dónde hay que estar: "" = en cualquier sitio, "banco" = junto al banco de trabajo,
## "fogata" = junto a un fuego.
@export var estacion: String = ""

@export_group("Resultado")
## Objeto que da (id de DatosObjeto). Déjalo vacío si la receta da un arma.
@export var resultado: String = ""
@export var cantidad: int = 1
## Arma que desbloquea. Solo se puede fabricar una vez.
@export var arma: DatosArma
