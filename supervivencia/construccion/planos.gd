class_name Planos
extends RefCounted
## Casas enteras que se colocan de una vez con las piezas de siempre. Después se pueden cambiar pieza a pieza.

static var _mallas := {}


## [tipo, Transform3D] de cada pieza. El origen está en el centro, a ras de suelo; la puerta mira a +Z.
static func casa(celdas: Vector2i) -> Array:
	var lista := []
	var n := maxi(celdas.x, 1)
	var a := Pieza.ANCHO
	var medio := n * a * 0.5
	var piso := Pieza.GROSOR_SUELO
	var arriba := piso + Pieza.ALTO
	for i in n:
		var x := (i - (n - 1) * 0.5) * a
		for z: float in [-Pieza.MEDIO, Pieza.MEDIO]:
			lista.append(["cimiento", _en(x, 0.0, z, 0.0)])
		# Fachada con la puerta en medio; detrás, pared en el centro y ventanas a los lados.
		lista.append(["puerta" if i == n / 2 else "ventana", _en(x, piso, a, 0.0)])
		lista.append(["ventana" if n > 1 and i != n / 2 else "pared", _en(x, piso, -a, PI)])
		lista.append(["tejado", _en(x, arriba, -Pieza.MEDIO, 0.0)])
		lista.append(["tejado", _en(x, arriba, Pieza.MEDIO, PI)])
	for lado: float in [-1.0, 1.0]:
		for z: float in [-Pieza.MEDIO, Pieza.MEDIO]:
			lista.append(["ventana" if z > 0.0 else "pared", _en(lado * medio, piso, z, PI * 0.5 * lado)])
			lista.append(["hastial", _en(lado * medio, arriba, z, PI * 0.5 * signf(z))])
	return lista


static func _en(x: float, y: float, z: float, giro: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, giro), Vector3(x, y, z))


## Toda la casa en una malla, para verla antes de ponerla.
static func malla(celdas: Vector2i) -> Mesh:
	if not _mallas.has(celdas):
		var st := SurfaceTool.new()
		for p in casa(celdas):
			var suya := Pieza.malla(p[0])
			for s in suya.get_surface_count():
				st.append_from(suya, s, p[1])
		var m := st.commit()
		m.surface_set_material(0, MallasNaturaleza.material())
		_mallas[celdas] = m
	return _mallas[celdas]
