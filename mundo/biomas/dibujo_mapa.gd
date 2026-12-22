class_name DibujoMapa
extends RefCounted
## Pinta un MapaBiomas visto desde arriba, fila a fila (mapa del juego, visor y pruebas).
## Cada fila es independiente: se pueden repartir entre hilos.

const MAR_HONDO := Color(0.09, 0.2, 0.33)
const MAR_ORILLA := Color(0.25, 0.5, 0.6)
const ARENA := Color(0.85, 0.79, 0.58)
## Metros a cada lado de una frontera en los que se funden los colores.
const FRONTERA := 14.0
## El dibujo abarca algo más que la isla.
const MARGEN := 1.25


## Metros de mundo que caben en el ancho del dibujo.
static func ancho(mapa: MapaBiomas) -> float:
	return mapa.radio * 2.0 * MARGEN


## Una fila en RGB8, con el relieve sombreado.
static func fila_rgb(mapa: MapaBiomas, fila: int, lado: int) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(lado * 3)
	var total := ancho(mapa)
	var paso := total / lado
	var z := (fila + 0.5) * paso - total / 2.0
	var suelto := MapaBiomas.bloque_suelto()
	var antes := mapa.altura_suelta(-0.5 * paso - total / 2.0, z, suelto)
	for col in lado:
		var x := (col + 0.5) * paso - total / 2.0
		var h := mapa.altura_suelta(x, z, suelto)
		var c := MAR_HONDO
		if h <= MapaBiomas.NIVEL_AGUA:
			c = MAR_ORILLA.lerp(MAR_HONDO, clampf(-h / 8.0, 0.0, 1.0))
		elif h < 1.0 and mapa.distancia(x, z) > 0.84:
			c = ARENA
		else:
			c = Color(0, 0, 0)
			var p := mapa.anillos.pesos(x, z, FRONTERA)
			for i in p.size():
				if p[i] > 0.0:
					c += mapa.biomas[i].color_mapa * p[i]
			# Luz desde el oeste.
			c *= clampf(1.0 + (h - antes) / paso * 0.75, 0.6, 1.25)
		antes = h
		c = c.clamp()
		bytes[col * 3] = c.r8
		bytes[col * 3 + 1] = c.g8
		bytes[col * 3 + 2] = c.b8
	return bytes
