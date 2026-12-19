class_name DatosPoblacion
extends Resource
## Algo que crece o aparece en un bioma: cuánto hay y con qué tinte.
## Todos los tipos reciclan las mallas y el material de MallasNaturaleza.

@export_enum("pino", "roble", "seco", "roca", "arbusto", "rama", "piedra", "setas") var tipo: String = "pino"
## Cantidad media por trozo de 64 x 64 m en pleno bioma.
@export var por_trozo: float = 10.0
## 0 = repartido, 1 = en bosquecillos con claros entre medias.
@export_range(0.0, 1.0) var agrupado: float = 0.4
## Multiplica el color de la malla (puede pasar de 1 para aclarar, p. ej. nieve).
@export var tinte: Color = Color(1, 1, 1)
## Botín propio (vacío = el normal de ese tipo). Ej.: {"piedra": [3, 5], "silex": [1, 2]}
@export var botin: Dictionary = {}
