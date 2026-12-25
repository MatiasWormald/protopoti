class_name IndicadorSigilo
extends Control
## Un ojo pequeño bajo la mira, solo mientras vas agachado: cerrado = nadie te nota, entreabierto y amarillo =
## alguien empieza a sospechar, abierto y rojo = te han visto. Se quita en Ajustes > Pantalla. Los datos son de Sigilo.

const OCULTO := Color(0.85, 0.92, 0.88, 0.75)
const DUDA := Color(1.0, 0.82, 0.25, 0.95)
const VISTO := Color(1.0, 0.35, 0.25, 0.95)
const ANCHO := 13.0
## Dónde queda respecto al centro de la pantalla.
const SITIO := Vector2(0.0, 30.0)

var jugador
var _alfa := 0.0
var _abierto := 0.0
var _color := OCULTO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	var s: Sigilo = jugador.sigilo
	var toca: bool = s != null and s.agachado and Opciones.ver("ver_sigilo") and not jugador.muerto and not jugador.menu.visible
	_alfa = move_toward(_alfa, 1.0 if toca else 0.0, delta * 6.0)
	visible = _alfa > 0.0
	if not visible:
		return
	var f := 1.0 - exp(-12.0 * delta)
	_abierto = lerpf(_abierto, s.alarma, f)
	_color = _color.lerp(VISTO if s.visto else (DUDA if s.alarma >= Enemigo.DUDA else OCULTO), f)
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5 + SITIO
	var alto := lerpf(1.0, 7.5, _abierto)
	var arriba := PackedVector2Array()
	var abajo := PackedVector2Array()
	for i in 13:
		var x := lerpf(-1.0, 1.0, i / 12.0)
		var y := (1.0 - x * x) * alto
		arriba.append(c + Vector2(x * ANCHO, -y))
		abajo.append(c + Vector2(x * ANCHO, y * 0.85))
	var col := Color(_color, _color.a * _alfa)
	var sombra := Color(0.0, 0.0, 0.0, 0.45 * _alfa)
	for linea in [arriba, abajo]:
		draw_polyline(linea, sombra, 4.0, true)
	for linea in [arriba, abajo]:
		draw_polyline(linea, col, 1.8, true)
	if alto > 2.5:
		draw_circle(c, minf(alto * 0.55, 3.6), col)
	else:
		for x: float in [-6.0, 0.0, 6.0]:
			draw_line(c + Vector2(x, 1.5), c + Vector2(x * 1.2, 5.0), col, 1.5, true)
