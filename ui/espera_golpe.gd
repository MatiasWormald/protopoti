class_name EsperaGolpe
extends Control
## Casillas de abajo a la derecha: cuánto falta para repetir cada golpe con espera (DatosAtaque.espera)
## y los golpes guardados para la Represalia. Solo se ven con un arma que los tenga.

const LADO := 58.0
const HUECO := 12.0
const LISTO := Color(1.0, 0.8, 0.35)

var jugador
## [texto, golpe] de izquierda a derecha.
var _casillas: Array[Array] = []
var _brillo: Dictionary[DatosAtaque, float] = {}
var _antes: Dictionary[DatosAtaque, float] = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_right = -24.0
	offset_top = -74.0 - LADO
	offset_bottom = -74.0


func _process(delta: float) -> void:
	_casillas = _con_espera(jugador.dominio.mezcla(jugador._arma_actual()))
	visible = not _casillas.is_empty() and not jugador.menu.visible and not jugador.constructor.activo
	if not visible:
		return
	offset_left = offset_right - _casillas.size() * (LADO + HUECO) + HUECO
	for c in _casillas:
		var golpe: DatosAtaque = c[1]
		var falta: float = jugador.espera_de(golpe)
		if _antes.get(golpe, 0.0) > 0.0 and falta <= 0.0:
			_brillo[golpe] = 1.0
		_antes[golpe] = falta
		_brillo[golpe] = move_toward(_brillo.get(golpe, 0.0), 0.0, delta * 2.0)
	queue_redraw()


static func _con_espera(arma: DatosArma) -> Array[Array]:
	var lista: Array[Array] = []
	if arma == null:
		return lista
	var golpes := [["%s + der." % Controles.tecla("block", true), arma.ataque_bloqueo_pesado], ["2.º salto", arma.ataque_doble_salto],
		["Corriendo", arma.ataque_corriendo], ["En el aire", arma.ataque_aereo], ["Esquiva", arma.ataque_esquiva],
		["Clic izq.", arma.combo_ligero[0] if not arma.combo_ligero.is_empty() else null],
		["Clic der.", arma.combo_pesado[0] if not arma.combo_pesado.is_empty() else null]]
	for g in golpes:
		if g[1] and (g[1].espera > 0.0 or g[1].dano_por_carga > 0.0):
			lista.append(g)
	return lista


func _draw() -> void:
	var arma: DatosArma = jugador._arma_actual()
	var letra := get_theme_default_font()
	var icono := Iconos.de(jugador.clave_arma(arma))
	for i in _casillas.size():
		var golpe: DatosAtaque = _casillas[i][1]
		var falta: float = jugador.espera_de(golpe)
		var cargas: int = jugador.lanza_escudo.cargas if golpe.dano_por_carga > 0.0 else -1
		var listo := falta <= 0.0 and cargas != 0
		var x := i * (LADO + HUECO)
		var caja := Rect2(x, 0.0, LADO, LADO)
		draw_rect(caja, Color(0.16, 0.13, 0.1, 0.9))
		if icono:
			draw_texture_rect(icono, caja.grow(-6.0), false, Color(1, 1, 1, 1.0 if listo else 0.35))
		if falta > 0.0:
			# La sombra baja según pasa el tiempo.
			draw_rect(Rect2(x, 0.0, LADO, LADO * clampf(falta / maxf(golpe.espera, 0.01), 0.0, 1.0)), Color(0, 0, 0, 0.55))
			var texto := str(ceili(falta))
			draw_string_outline(letra, Vector2(x, 40), texto, HORIZONTAL_ALIGNMENT_CENTER, LADO, 30, 8, Color.BLACK)
			draw_string(letra, Vector2(x, 40), texto, HORIZONTAL_ALIGNMENT_CENTER, LADO, 30)
		if cargas >= 0:
			var maximo: int = arma.escudo.cargas_max
			var ancho := (LADO - 12.0) / maximo
			for c in maximo:
				draw_rect(Rect2(x + 6.0 + c * ancho, LADO - 13.0, ancho - 3.0, 7.0), LISTO if c < cargas else Color(0, 0, 0, 0.6))
		if _brillo.get(golpe, 0.0) > 0.0:
			draw_rect(caja, Color(LISTO, 0.5 * _brillo[golpe]))
		draw_rect(caja, LISTO if listo else Color(0.32, 0.26, 0.18), false, 2.0)
		draw_string_outline(letra, Vector2(x - 6.0, LADO + 16), _casillas[i][0], HORIZONTAL_ALIGNMENT_CENTER, LADO + 12.0, 13, 4, Color(0, 0, 0, 0.8))
		draw_string(letra, Vector2(x - 6.0, LADO + 16), _casillas[i][0], HORIZONTAL_ALIGNMENT_CENTER, LADO + 12.0, 13)
