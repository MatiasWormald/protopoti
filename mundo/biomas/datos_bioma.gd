class_name DatosBioma
extends Resource
## Ficha de un bioma. Para crear uno nuevo, duplica un .tres de mundo/biomas/datos/.

@export var id: String = ""
@export var nombre: String = ""

@export_group("Dónde aparece")
## Distancia al centro de la isla (0 = inicio, 1 = costa) entre la que puede salir.
@export_range(0.0, 1.2, 0.01) var distancia_min: float = 0.0
@export_range(0.0, 1.2, 0.01) var distancia_max: float = 1.0
## Ventaja al competir con otros biomas que quepan en el mismo sitio.
@export_range(-1.0, 1.0, 0.01) var preferencia: float = 0.0

@export_group("Terreno")
## Altura media en metros sobre el nivel del agua (0).
@export var altura_base: float = 4.0
## Cuánto suben y bajan las lomas, en metros.
@export var altura_colinas: float = 4.0
## Tamaño aproximado de las lomas, en metros.
@export var tamano_colinas: float = 120.0
## Altura extra en crestas afiladas (montañas), en metros.
@export var altura_crestas: float = 0.0

@export_group("Aspecto")
@export var color_suelo: Color = Color(0.45, 0.62, 0.32)
@export var color_mapa: Color = Color(0.45, 0.62, 0.32)

@export_group("Vida")
@export var poblacion: Array[DatosPoblacion] = []
## Hierba: 0 = nada, 1 = prado espeso.
@export_range(0.0, 1.0) var hierba: float = 0.5
@export var color_hierba: Color = Color(0.45, 0.62, 0.28)
@export_range(0.0, 1.0) var flores: float = 0.0
## Se elige uno al azar; repetirlo en la lista lo hace más frecuente.
@export var enemigos: Array[PackedScene] = []
## Enemigos de media por trozo de 64 x 64 m.
@export var enemigos_por_trozo: float = 0.2
