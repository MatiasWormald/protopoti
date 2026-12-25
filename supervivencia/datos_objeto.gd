@tool
class_name DatosObjeto
extends Resource
## Un objeto del inventario (material o comida). Cada .tres de supervivencia/objetos/ es uno.
## El nombre del archivo no importa: lo que cuenta es `id`, que es lo que usan recetas y botín.

@export var id: String = ""
@export var nombre: String = ""
@export_multiline var descripcion: String = ""
## Cuántos caben en una casilla del inventario.
@export var pila: int = 50
## Herramientas como el martillo: solo se puede tener uno (su receta se oculta al tenerlo).
@export var unico: bool = false
## Se coloca en el mundo al usarlo: el `tipo` de la pieza de construcción que pone (vacío = no se coloca).
@export var coloca: String = ""

@export_group("Comida")
## Si es comida se puede comer desde el inventario (tecla I).
@export var es_comida: bool = false
## Vida máxima extra mientras dura (estilo Valheim: la comida no evita morir de hambre,
## te hace más fuerte).
@export var vida: float = 0.0
## Estamina máxima extra mientras dura.
@export var estamina: float = 0.0
## Segundos que dura el efecto. El bonus baja poco al principio y más rápido al final.
@export var duracion: float = 600.0
## Vida por segundo que regenera mientras dura (se suma a la de las otras comidas).
@export var regen_vida: float = 0.0
