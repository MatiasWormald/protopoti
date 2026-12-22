class_name EsperaGolpe
extends Control
## Casilla de abajo a la derecha: cuánto falta para repetir el golpe fuerte (clic derecho).
## Solo se ve con un arma que tenga espera (el escudo arrojadizo).

const LADO := 64.0
const LISTO := Color(1.0, 0.8, 0.35)

var jugador
var _brillo := 0.0
var _antes := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left = -24.0 - LADO
	offset_right = -24.0
	offset_top = -74.0 - LADO
	offset_bottom = -74.0


func _process(delta: float) -> void:
	var arma: DatosArma = jugador._arma_actual()
	visible = arma != null and arma.escudo != null and not jugador.menu.visible and not jugador.constructor.activo
	var falta: float = jugador.lanza_escudo.espera
	if _antes > 0.0 and falta <= 0.0:
		_brillo = 1.0
	_antes = falta
	_brillo = move_toward(_brillo, 0.0, delta * 2.0)
	if visible:
		queue_redraw()


func _draw() -> void:
	var arma: DatosArma = jugador._arma_actual()
	var falta: float = jugador.lanza_escudo.espera
	var caja := Rect2(Vector2.ZERO, Vector2(LADO, LADO))
	draw_rect(caja, Color(0.16, 0.13, 0.1, 0.9))
	var icono := Iconos.de(jugador.clave_arma(arma))
	if icono:
		draw_texture_rect(icono, caja.grow(-6.0), false, Color(1, 1, 1, 0.35 if falta > 0.0 else 1.0))
	var letra := get_theme_default_font()
	if falta > 0.0:
		# La sombra baja según pasa el tiempo.
		var alto := LADO * clampf(falta / maxf(arma.escudo.espera_fuerte, 0.01), 0.0, 1.0)
		draw_rect(Rect2(0.0, 0.0, LADO, alto), Color(0, 0, 0, 0.55))
		var texto := str(ceili(falta))
		draw_string_outline(letra, Vector2(0, 43), texto, HORIZONTAL_ALIGNMENT_CENTER, LADO, 32, 8, Color.BLACK)
		draw_string(letra, Vector2(0, 43), texto, HORIZONTAL_ALIGNMENT_CENTER, LADO, 32)
	if _brillo > 0.0:
		draw_rect(caja, Color(LISTO, 0.5 * _brillo))
	draw_rect(caja, LISTO if falta <= 0.0 else Color(0.32, 0.26, 0.18), false, 2.0)
	draw_string_outline(letra, Vector2(-30, LADO + 16), "Clic derecho", HORIZONTAL_ALIGNMENT_RIGHT, LADO + 30, 13, 4, Color(0, 0, 0, 0.8))
	draw_string(letra, Vector2(-30, LADO + 16), "Clic derecho", HORIZONTAL_ALIGNMENT_RIGHT, LADO + 30, 13)
