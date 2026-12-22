class_name BiomeSample
extends RefCounted
## Resultado de clasificar un punto: bioma dominante, pesos de mezcla y clima.

## Índice del bioma dominante en `BiomeDatabase.biomes`.
var dominant: int = -1
## Hasta 4 biomas, del más al menos importante. Caben en un COLOR/CUSTOM de vértice.
var indices: PackedInt32Array = PackedInt32Array()
## Peso de cada uno, en el mismo orden. Siempre suman 1.
var weights: PackedFloat32Array = PackedFloat32Array()

var temperature: float = 0.0
var humidity: float = 0.0
var elevation: float = 0.0
var continentality: float = 0.0
var ruggedness: float = 0.0
var cataclysm: float = 0.0
var is_ocean: bool = false
