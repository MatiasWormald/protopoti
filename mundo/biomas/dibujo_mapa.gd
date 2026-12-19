class_name DibujoMapa
extends RefCounted
## Pinta un MapaBiomas visto desde arriba (visor, minimapa, pruebas).

const MAR_HONDO := Color(0.09, 0.2, 0.33)
const MAR_ORILLA := Color(0.25, 0.5, 0.6)
const ARENA := Color(0.85, 0.79, 0.58)


## Color de un punto: bioma, agua y sombra del relieve. `paso` = metros por píxel.
static func color_en(mapa: MapaBiomas, x: float, z: float, paso: float) -> Color:
	var h := mapa.altura(x, z)
	if h <= MapaBiomas.NIVEL_AGUA:
		return MAR_ORILLA.lerp(MAR_HONDO, clampf(-h / 8.0, 0.0, 1.0))
	var p := mapa.pesos(x, z)
	var c := Color(0, 0, 0)
	for i in p.size():
		c += mapa.biomas[i].color_mapa * p[i]
	if h < 1.0 and mapa.distancia(x, z) > 0.84:
		c = ARENA
	# Luz desde el noroeste.
	var pendiente := (h - mapa.altura(x - paso, z - paso)) / paso
	var luz := clampf(1.0 + pendiente * 0.55, 0.6, 1.25)
	return Color(c.r * luz, c.g * luz, c.b * luz).clamp()


static func pintar_fila(imagen: Image, mapa: MapaBiomas, fila: int) -> void:
	var lado := imagen.get_width()
	var ancho := mapa.radio * 2.5
	var paso := ancho / lado
	for col in lado:
		var x := (col + 0.5) * paso - ancho / 2.0
		var z := (fila + 0.5) * paso - ancho / 2.0
		imagen.set_pixel(col, fila, color_en(mapa, x, z, paso))


static func pintar(mapa: MapaBiomas, lado: int = 256) -> Image:
	var imagen := Image.create_empty(lado, lado, false, Image.FORMAT_RGB8)
	for fila in lado:
		pintar_fila(imagen, mapa, fila)
	return imagen
