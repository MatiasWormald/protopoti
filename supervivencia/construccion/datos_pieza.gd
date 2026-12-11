@tool
class_name DatosPieza
extends Resource
## Una pieza de construcción. Cada .tres de supervivencia/construccion/piezas/ es una.
## La forma la define `tipo` (ver Pieza); aquí solo van el nombre, el coste y el orden en la barra.

@export var nombre: String = ""
@export_enum("suelo", "pared", "puerta", "poste", "tejado", "escalera", "fogata", "banco") var tipo: String = "suelo"
## Materiales que cuesta. Al desmontarla se devuelven enteros.
@export var coste: Dictionary[String, int] = {"madera": 2}
## Posición en la barra de construcción (tecla 1, 2, 3...).
@export var orden: int = 0
## Si es false se puede poner lejos de un banco de trabajo (el propio banco).
@export var necesita_banco: bool = true
