class_name CaminoMaestria
extends Control
## La barra de niveles de un arma, con un rombo en cada nivel donde se aprende algo. Los que ya tienes son
## dorados; el siguiente late. Al pasar el ratón por un rombo se ve lo que da, y al pulsarlo se elige.

signal elegida(m: MejoraMaestria)
signal encima(m: MejoraMaestria)

const ORO := Color(1.0, 0.8, 0.35)
const ALTO := 58.0
const LADO := 14.0

var nivel := 1
var progreso := 0.0
var mejoras: Array[MejoraMaestria] = []
var marcada: MejoraMaestria
var _sobre: MejoraMaestria
var _t := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(0, ALTO)


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()


func _x(n: float) -> float:
	return LADO + (size.x - LADO * 2.0) * clampf((n - 1.0) / (Maestria.NIVEL_MAX - 1.0), 0.0, 1.0)


func _siguiente() -> MejoraMaestria:
	var mejor: MejoraMaestria = null
	for m in mejoras:
		if m.nivel > nivel and (mejor == null or m.nivel < mejor.nivel):
			mejor = m
	return mejor


func _draw() -> void:
	var y := 30.0
	var hasta := _x(nivel + progreso)
	draw_line(Vector2(_x(1), y), Vector2(_x(100), y), Color(0, 0, 0, 0.6), 9.0)
	draw_line(Vector2(_x(1), y), Vector2(_x(100), y), Color(0.26, 0.21, 0.15), 6.0)
	draw_line(Vector2(_x(1), y), Vector2(hasta, y), ORO.darkened(0.15), 6.0)
	draw_line(Vector2(_x(1), y - 1.0), Vector2(hasta, y - 1.0), ORO.lightened(0.35), 1.5)
	var letra := get_theme_default_font()
	var sig := _siguiente()
	for m in mejoras:
		var c := Vector2(_x(m.nivel), y)
		var tiene := m.nivel <= nivel
		# Los estilos cambian el arma entera: su rombo es más grande.
		var r := LADO * (0.78 if m.ranura == "estilo" else 0.56)
		if m == _sobre:
			r *= 1.18
		if m == sig:
			draw_circle(c, r * (1.5 + 0.25 * sin(_t * 3.2)), Color(ORO, 0.16))
		var rombo := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
		draw_colored_polygon(rombo, ORO if tiene else Color(0.2, 0.165, 0.125))
		rombo.append(rombo[0])
		draw_polyline(rombo, Color.WHITE if m == marcada else (ORO.lightened(0.4) if tiene else Color(0.5, 0.41, 0.28)), 2.0, true)
		draw_string(letra, c + Vector2(-20, 28), str(m.nivel), HORIZONTAL_ALIGNMENT_CENTER, 40, 13, ORO if tiene else Color(1, 1, 1, 0.45))
	# Dónde vas.
	draw_circle(Vector2(hasta, y), 5.0, Color.WHITE)
	if _sobre:
		var ancho := letra.get_string_size(_sobre.nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(letra, Vector2(clampf(_x(_sobre.nivel) - ancho * 0.5, 0.0, size.x - ancho), 12), _sobre.nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)


func _en(p: Vector2) -> MejoraMaestria:
	for m in mejoras:
		if Vector2(_x(m.nivel), 30.0).distance_to(p) < LADO * 1.1:
			return m
	return null


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var m := _en(e.position)
		if m != _sobre:
			_sobre = m
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if m else Control.CURSOR_ARROW
			encima.emit(m)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and _en(e.position):
		elegida.emit(_en(e.position))


func _notification(que: int) -> void:
	if que == NOTIFICATION_MOUSE_EXIT:
		_sobre = null
