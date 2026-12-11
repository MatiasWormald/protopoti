class_name LuzParpadeante
extends OmniLight3D
## Luz de fuego que parpadea suavemente (fogatas, antorchas).

@export var energia_base: float = 2.5
@export var variacion: float = 0.6
@export var velocidad: float = 9.0

var _ruido := FastNoiseLite.new()
var _t := 0.0


func _ready() -> void:
	_ruido.frequency = 0.5
	_ruido.seed = randi()
	energia_base = light_energy


func _process(delta: float) -> void:
	_t += delta * velocidad
	light_energy = energia_base + _ruido.get_noise_1d(_t) * variacion
