class_name IndicadorSigilo
extends Control
## Arriba, en el centro: un ojo que se abre según lo cerca que están de descubrirte, con el ruido que haces a los
## lados. Alrededor de la mira, un arco apunta a cada enemigo que te está notando y se llena con su sospecha.
## Sale al agacharte o cuando alguien empieza a notarte. Se quita en Ajustes > Pantalla. Los datos son de Sigilo.

const OCULTO := Color(0.78, 0.92, 0.84)
const DUDA := Color(1.0, 0.82, 0.25)
const VISTO := Color(1.0, 0.32, 0.22)
const RADIO := 132.0

var jugador
var _alfa := 0.0
var _abierto := 0.0
var _color := OCULTO
var _t_visto := 0.0
var _antes := false
var _latido := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	var s: Sigilo = jugador.sigilo
	if s == null:
		return
	if s.visto and not _antes:
		_t_visto = 1.4
	_antes = s.visto
	_t_visto -= delta
	var toca: bool = Opciones.ver("ver_sigilo") and not jugador.muerto and not jugador.menu.visible \
		and (s.agachado or _t_visto > 0.0 or (s.alarma > 0.04 and not s.visto) or _alguien_duda(s))
	_alfa = move_toward(_alfa, 1.0 if toca else 0.0, delta * (6.0 if toca else 3.0))
	visible = _alfa > 0.0
	if not visible:
		return
	var f := 1.0 - exp(-12.0 * delta)
	_abierto = lerpf(_abierto, s.alarma, f)
	_color = _color.lerp(VISTO if s.visto else (DUDA if s.alarma >= Enemigo.DUDA else OCULTO), f)
	_latido += delta
	queue_redraw()


func _alguien_duda(s: Sigilo) -> bool:
	return not s.visto and not s.miradas.is_empty()


func _draw() -> void:
	var s: Sigilo = jugador.sigilo
	var centro := Vector2(size.x * 0.5, 62.0)
	_ojo(centro, s)
	_ruido(centro, s)
	_texto(centro, s)
	_arcos(s)


func _con_alfa(c: Color, a := 1.0) -> Color:
	return Color(c, c.a * a * _alfa)


func _ojo(c: Vector2, s: Sigilo) -> void:
	var ancho := 30.0
	var alto := lerpf(2.5, 17.0, _abierto)
	if s.visto:
		alto += sin(_latido * 14.0) * 1.5
	var arriba := PackedVector2Array()
	var abajo := PackedVector2Array()
	for i in 17:
		var x := lerpf(-1.0, 1.0, i / 16.0)
		var y := (1.0 - x * x) * alto
		arriba.append(c + Vector2(x * ancho, -y))
		abajo.append(c + Vector2(x * ancho, y * 0.85))
	# Un velo oscuro detrás para que se lea sobre el cielo.
	draw_circle(c, 40.0, _con_alfa(Color(0.05, 0.05, 0.06), 0.35))
	var dentro := arriba.duplicate()
	for i in range(abajo.size() - 2, 0, -1):
		dentro.append(abajo[i])
	if alto > 3.0:
		draw_colored_polygon(dentro, _con_alfa(_color, 0.22))
		draw_circle(c, minf(alto * 0.62, 8.5), _con_alfa(_color))
		draw_circle(c, minf(alto * 0.28, 3.5), _con_alfa(Color(0.05, 0.05, 0.06)))
	draw_polyline(arriba, _con_alfa(_color), 2.5, true)
	draw_polyline(abajo, _con_alfa(_color), 2.5, true)
	if alto < 6.0:
		# Cerrado: las pestañas.
		for x: float in [-16.0, -6.0, 6.0, 16.0]:
			draw_line(c + Vector2(x, 3.0), c + Vector2(x * 1.18, 9.0), _con_alfa(_color, 0.85), 2.0, true)


## Ondas a los lados: cuantas más, desde más lejos se te oye.
func _ruido(c: Vector2, s: Sigilo) -> void:
	for i in 3:
		var fuerza := clampf(s.ruido / 3.4 - i, 0.0, 1.0)
		if fuerza <= 0.02:
			continue
		var r := 44.0 + i * 9.0
		var col := _con_alfa(DUDA if s.ruido > 6.0 else OCULTO, fuerza * 0.9)
		draw_arc(c, r, -0.45, 0.45, 12, col, 2.5, true)
		draw_arc(c, r, PI - 0.45, PI + 0.45, 12, col, 2.5, true)


func _texto(c: Vector2, s: Sigilo) -> void:
	var t := "Oculto"
	if s.visto:
		t = "¡Te han visto!"
	elif s.alarma >= Enemigo.DUDA:
		t = "Sospechan"
	elif s.escondido:
		t = "Escondido entre las hojas"
	elif not s.agachado:
		t = "Te están notando"
	var letra := get_theme_default_font()
	var ancho := letra.get_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, -1, 15).x
	var donde := Vector2(c.x - ancho * 0.5, c.y + 44.0)
	draw_string_outline(letra, donde, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, _con_alfa(Color(0, 0, 0, 0.75)))
	draw_string(letra, donde, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, _con_alfa(_color))


func _arcos(s: Sigilo) -> void:
	var c := size * 0.5
	var giro: float = jugador.pivote_camara.global_rotation.y
	for m in s.miradas:
		if not is_instance_valid(m[0]):
			continue
		var e: Node3D = m[0]
		var hacia := (e.global_position - (jugador as Node3D).global_position).rotated(Vector3.UP, -giro)
		# Delante de la cámara = arriba.
		var a := atan2(hacia.z, hacia.x)
		var lleno: float = m[1]
		var medio := 0.17
		draw_arc(c, RADIO, a - medio, a + medio, 16, _con_alfa(Color(0, 0, 0, 0.45)), 9.0, true)
		var col := VISTO if lleno >= 1.0 else DUDA
		draw_arc(c, RADIO, a - medio * lleno, a + medio * lleno, 16, _con_alfa(col), 6.0, true)
