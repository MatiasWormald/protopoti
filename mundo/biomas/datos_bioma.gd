class_name DatosBioma
extends Resource
## Ficha de un bioma dentro de la isla. La pradera inicial es un .tres de mundo/biomas/datos/;
## las demás las crea BiomasIsla a partir de biomes/biomes_config.json.

@export var id: String = ""
@export var nombre: String = ""

@export_group("Terreno")
## Altura media en metros sobre el nivel del agua (0).
@export var altura_base: float = 4.0
## Cuánto suben y bajan las lomas, en metros.
@export var altura_colinas: float = 4.0
## Tamaño aproximado de las lomas, en metros.
@export var tamano_colinas: float = 120.0
## Altura extra en crestas afiladas (montañas), en metros.
@export var altura_crestas: float = 0.0

## Cuánto se marcan las terrazas (0 = laderas normales, 1 = escalones de pared vertical).
@export_range(0.0, 1.0, 0.05) var terrazas: float = 0.0
## Altura de las dunas, en metros.
@export var dunas: float = 0.0
## Profundidad de los pozos redondos (cenotes), en metros.
@export var pozos: float = 0.0

@export_group("Aspecto")
## Detalle del suelo: 0 tierra, 1 arena, 2 nieve, 3 agrietado.
@export_range(0, 3) var superficie: int = 0
@export var color_suelo: Color = Color(0.45, 0.62, 0.32)
## Roca que asoma en las cuestas fuertes.
@export var color_roca: Color = Color(0.45, 0.43, 0.4)
@export var color_mapa: Color = Color(0.45, 0.62, 0.32)

@export_group("Ruinas")
## Lo rellena BiomasIsla: {nombre, escena, radio, altar}.
var ruinas: Array[Dictionary] = []
## {nombre, escena}
var vestigios: Array[Dictionary] = []
## Distancia media entre ruinas, en metros.
@export var separacion_ruinas: float = 320.0
@export_range(0.0, 1.0) var probabilidad_vestigio: float = 0.0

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
## Animales que se cazan; se elige uno al azar, como con los enemigos.
@export var animales: Array[PackedScene] = []
@export var animales_por_trozo: float = 0.0
