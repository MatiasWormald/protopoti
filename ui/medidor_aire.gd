class_name MedidorAire
extends Control
## Burbujas de aire, encima del cinturón. Solo se ven bajo el agua o mientras lo recuperas.

const CUANTAS := 10
const TAM := 15.0
const HUECO := 5.0
const AZUL := Color(0.62, 0.9, 1.0)
const ROJO := Color(1.0, 0.36, 0.3)

var jugador
var _antes := CUANTAS
## Burbuja que acaba de estallar y cuánto le queda al dibujo.
var _rota := -1
var _t_rota := 0.0
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	var ancho := CUANTAS * (TAM + HUECO)
	offset_left = -ancho * 0.5
	offset_right = ancho * 0.5
	offset_top = -146.0
	offset_bottom = -120.0
	modulate.a = 0.0


func _process(delta: float) -> void:
	_t += delta
	_t_rota = maxf(_t_rota - delta, 0.0)
	var parte: float = jugador.natacion.aire / Natacion.AIRE_MAX
	var ver: bool = parte < 0.999 and not jugador.menu.visible
	modulate.a = move_toward(modulate.a, 1.0 if ver else 0.0, delta * 3.0)
	visible = modulate.a > 0.0
	if not visible:
		_antes = CUANTAS
		return
	var quedan := ceili(parte * CUANTAS)
	if quedan < _antes:
		_rota = quedan
		_t_rota = 0.25
	_antes = quedan
	queue_redraw()


func _draw() -> void:
	var aire: float = jugador.natacion.aire
	var apuro := aire <= Natacion.AIRE_AVISO
	var quedan := ceili(aire / Natacion.AIRE_MAX * CUANTAS)
	for i in CUANTAS:
		var c := Vector2(i * (TAM + HUECO) + TAM * 0.5, size.y * 0.5)
		if i < quedan:
			var late := 1.0 + (0.14 * absf(sin(_t * 7.0)) if apuro else 0.0)
			var color := ROJO if apuro else AZUL
			draw_circle(c, TAM * 0.5 * late, Color(color, 0.35), true, -1.0, true)
			draw_arc(c, TAM * 0.5 * late, 0.0, TAU, 20, color, 1.8, true)
			draw_circle(c + Vector2(-2.4, -2.6), 1.9, Color(1, 1, 1, 0.9), true, -1.0, true)
		else:
			draw_arc(c, TAM * 0.36, 0.0, TAU, 16, Color(0, 0, 0, 0.35), 1.4, true)
	if _t_rota > 0.0 and _rota >= 0:
		var c := Vector2(_rota * (TAM + HUECO) + TAM * 0.5, size.y * 0.5)
		var k := 1.0 - _t_rota / 0.25
		for a in 6:
			var d := Vector2.from_angle(TAU * a / 6.0)
			draw_line(c + d * TAM * (0.4 + k * 0.4), c + d * TAM * (0.6 + k * 0.6), Color(1, 1, 1, 1.0 - k), 1.6, true)
