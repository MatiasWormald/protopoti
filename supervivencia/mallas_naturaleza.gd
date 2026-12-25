class_name MallasNaturaleza
extends RefCounted
## Fábrica de mallas low-poly "facetadas" para la naturaleza (árboles, rocas, arbustos...).
## Se construyen por código a partir de primitivas: cada triángulo va suelto, así las normales
## quedan planas (estilo low-poly) y cada cara recibe una pequeña variación de color.
## Cuando tengas modelos propios, sustituye estas mallas por tus .glb.

const MADERA := Color(0.36, 0.24, 0.15)
const MADERA_CLARA := Color(0.62, 0.48, 0.3)
const HOJA_PINO := Color(0.16, 0.32, 0.17)
const HOJA_ROBLE := Color(0.33, 0.52, 0.2)
const PIEDRA := Color(0.5, 0.5, 0.48)
const BAYA := Color(0.75, 0.08, 0.12)

static var _material: StandardMaterial3D


## Material compartido que usa el color de vértice como albedo.
static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.roughness = 0.9
	return _material


# ---------------------------------------------------------
# Construcción
# ---------------------------------------------------------

## Valor pseudoaleatorio estable a partir de una posición (mismo punto -> mismo valor),
## para desplazar vértices compartidos sin abrir grietas.
static func _azar(p: Vector3, canal: int) -> float:
	var h := hash(Vector4i(roundi(p.x * 997.0), roundi(p.y * 991.0), roundi(p.z * 983.0), canal))
	return float(h & 0xFFFF) / 65535.0 - 0.5


## Añade los triángulos de una primitiva a `st`, transformados, desplazados por `ruido`
## y con color por cara.
static func _agregar(st: SurfaceTool, primitiva: PrimitiveMesh, xf: Transform3D, color: Color,
		ruido: float = 0.0, variacion: float = 0.08, semilla: int = 0) -> void:
	var arrays := primitiva.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if indices.is_empty():
		indices.resize(verts.size())
		for i in verts.size():
			indices[i] = i

	for t in range(0, indices.size(), 3):
		var tri: Array[Vector3] = []
		for k in 3:
			var p: Vector3 = xf * verts[indices[t + k]]
			if ruido > 0.0:
				p += Vector3(_azar(p, semilla), _azar(p, semilla + 1), _azar(p, semilla + 2)) * ruido
			tri.append(p)
		var centro := (tri[0] + tri[1] + tri[2]) / 3.0
		var v := 1.0 + _azar(centro, semilla + 7) * variacion * 2.0
		st.set_color(Color(color.r * v, color.g * v, color.b * v))
		for p in tri:
			st.add_vertex(p)


static func _nuevo() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _terminar(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	var malla := st.commit()
	malla.surface_set_material(0, material())
	return malla


static func _cilindro(r_arriba: float, r_abajo: float, alto: float, lados: int = 7) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_arriba
	c.bottom_radius = r_abajo
	c.height = alto
	c.radial_segments = lados
	c.rings = 1
	return c


static func _esfera(r: float, lados: int = 7, anillos: int = 4) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = lados
	s.rings = anillos
	return s


static func _en(pos: Vector3, escala: Vector3 = Vector3.ONE, giro: Vector3 = Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(giro).scaled(escala), pos)


# ---------------------------------------------------------
# Árboles
# ---------------------------------------------------------

static func pino(tam: float = 1.0, semilla: int = 0) -> ArrayMesh:
	var st := _nuevo()
	_agregar(st, _cilindro(0.12 * tam, 0.24 * tam, 2.4 * tam, 6), _en(Vector3(0, 1.2 * tam, 0)), MADERA, 0.03, 0.1, semilla)
	var capas := [[2.0, 1.7, 2.6], [3.4, 1.3, 2.2], [4.6, 0.9, 1.8], [5.6, 0.5, 1.2]]
	var verde := HOJA_PINO.lerp(Color(0.2, 0.36, 0.2), absf(_azar(Vector3(semilla, 0, 0), 3)) * 2.0)
	for capa in capas:
		var y: float = capa[0] * tam
		var r: float = capa[1] * tam
		var h: float = capa[2] * tam
		_agregar(st, _cilindro(0.0, r, h, 7), _en(Vector3(0, y + h * 0.5 - 0.6 * tam, 0), Vector3.ONE,
			Vector3(0, float(semilla % 7), 0)), verde, 0.12 * tam, 0.1, semilla)
	return _terminar(st)


static func roble(tam: float = 1.0, semilla: int = 0) -> ArrayMesh:
	var st := _nuevo()
	_agregar(st, _cilindro(0.18 * tam, 0.32 * tam, 3.0 * tam, 7), _en(Vector3(0, 1.5 * tam, 0)), MADERA, 0.05, 0.1, semilla)
	# rama torcida
	_agregar(st, _cilindro(0.06 * tam, 0.12 * tam, 1.4 * tam, 5),
		_en(Vector3(0.45 * tam, 2.7 * tam, 0), Vector3.ONE, Vector3(0, 0, -0.8)), MADERA, 0.03, 0.1, semilla)
	var verde := HOJA_ROBLE.lerp(Color(0.45, 0.55, 0.18), absf(_azar(Vector3(semilla, 1, 0), 4)) * 2.0)
	var copas := [[Vector3(0, 3.9, 0), 1.7], [Vector3(0.9, 3.5, 0.4), 1.2], [Vector3(-0.8, 3.6, -0.3), 1.25],
		[Vector3(0.1, 4.6, -0.6), 1.1]]
	for copa in copas:
		_agregar(st, _esfera(copa[1] * tam, 7, 5), _en(copa[0] * tam), verde, 0.3 * tam, 0.1, semilla + 11)
	return _terminar(st)


## Árbol muerto del pantano: tronco torcido y ramas peladas.
static func arbol_seco(tam: float = 1.0, semilla: int = 0) -> ArrayMesh:
	var st := _nuevo()
	var gris := MADERA.lerp(Color(0.34, 0.31, 0.27), 0.6)
	_agregar(st, _cilindro(0.1 * tam, 0.3 * tam, 4.6 * tam, 6), _en(Vector3(0, 2.2 * tam, 0)), gris, 0.12 * tam, 0.12, semilla)
	for i in 5:
		var largo := (1.9 - i * 0.22) * tam
		var base := Basis(Vector3.UP, i * 2.4 + semilla) * Basis(Vector3.BACK, -0.75 - 0.12 * (i % 3))
		_agregar(st, _cilindro(0.02 * tam, 0.09 * tam, largo, 4),
			Transform3D(base, Vector3(0, (2.1 + i * 0.5) * tam, 0) + base.y * largo * 0.5), gris, 0.05 * tam, 0.12, semilla + i)
	return _terminar(st)


# Versiones mínimas para verlos de lejos (unas pocas caras cada una).

static func pino_lejano() -> ArrayMesh:
	var st := _nuevo()
	_agregar(st, _cono(0.24, 1.6, 3), _en(Vector3(0, 0.8, 0)), MADERA)
	_agregar(st, _cono(1.55, 3.4, 5), _en(Vector3(0, 2.9, 0)), HOJA_PINO)
	_agregar(st, _cono(0.95, 3.0, 5), _en(Vector3(0, 4.9, 0)), HOJA_PINO)
	return _terminar(st)


static func roble_lejano() -> ArrayMesh:
	var st := _nuevo()
	_agregar(st, _cono(0.4, 4.0, 3), _en(Vector3(0, 2.0, 0)), MADERA)
	_agregar(st, _esfera(1.0, 6, 2), _en(Vector3(0, 3.9, 0), Vector3(2.1, 1.7, 1.9)), HOJA_ROBLE, 0.3)
	return _terminar(st)


static func arbol_seco_lejano() -> ArrayMesh:
	var st := _nuevo()
	var gris := MADERA.lerp(Color(0.34, 0.31, 0.27), 0.6)
	_agregar(st, _cono(0.3, 4.6, 3), _en(Vector3(0, 2.2, 0)), gris)
	for s: float in [-1.0, 1.0]:
		_agregar(st, _cono(0.12, 1.8, 3), _en(Vector3(0.6 * s, 3.2, 0), Vector3.ONE, Vector3(0, 0, -0.8 * s)), gris)
	return _terminar(st)


static func _cono(radio: float, alto: float, lados: int) -> CylinderMesh:
	var c := _cilindro(0.0, radio, alto, lados)
	c.rings = 0
	c.cap_top = false
	c.cap_bottom = false
	return c


static func tocon(tam: float = 1.0) -> ArrayMesh:
	var st := _nuevo()
	_agregar(st, _cilindro(0.26 * tam, 0.32 * tam, 0.5 * tam, 7), _en(Vector3(0, 0.25 * tam, 0)), MADERA, 0.03)
	_agregar(st, _cilindro(0.25 * tam, 0.25 * tam, 0.02, 7), _en(Vector3(0, 0.51 * tam, 0)), MADERA_CLARA, 0.0)
	return _terminar(st)


# ---------------------------------------------------------
# Rocas y arbustos
# ---------------------------------------------------------

static func roca(tam: float = 1.0, semilla: int = 0) -> ArrayMesh:
	var st := _nuevo()
	var gris := PIEDRA.lerp(Color(0.42, 0.4, 0.36), absf(_azar(Vector3(semilla, 2, 0), 5)) * 2.0)
	_agregar(st, _esfera(1.0, 7, 5), _en(Vector3(0, 0.45 * tam, 0), Vector3(1.3, 0.85, 1.1) * tam,
		Vector3(0, float(semilla), 0)), gris, 0.35 * tam, 0.08, semilla)
	if semilla % 2 == 0:
		_agregar(st, _esfera(0.6, 6, 4), _en(Vector3(0.9, 0.3, 0.5) * tam, Vector3.ONE * tam), gris, 0.2 * tam, 0.08, semilla + 3)
	return _terminar(st)


static func arbusto(con_bayas: bool, semilla: int = 0) -> ArrayMesh:
	var st := _nuevo()
	var verde := Color(0.24, 0.42, 0.18)
	var bolas := [[Vector3(0, 0.45, 0), 0.6], [Vector3(0.45, 0.35, 0.2), 0.45], [Vector3(-0.4, 0.35, -0.2), 0.48]]
	for b in bolas:
		_agregar(st, _esfera(b[1], 7, 4), _en(b[0]), verde, 0.15, 0.1, semilla)
	if con_bayas:
		var puntos := [Vector3(0.3, 0.8, 0.35), Vector3(-0.35, 0.65, 0.35), Vector3(0.55, 0.5, -0.2),
			Vector3(-0.1, 0.95, -0.25), Vector3(-0.6, 0.45, 0.1), Vector3(0.15, 0.55, 0.6)]
		for p in puntos:
			_agregar(st, _esfera(0.07, 5, 3), _en(p), BAYA, 0.0, 0.1)
	return _terminar(st)


# ---------------------------------------------------------
# Objetos pequeños (recogibles)
# ---------------------------------------------------------

static func objeto(tipo: String) -> ArrayMesh:
	if tipo == "banco_portatil":
		return banco()
	var st := _nuevo()
	match tipo:
		"madera":
			_agregar(st, _cilindro(0.14, 0.15, 1.0, 6), _en(Vector3.ZERO, Vector3.ONE, Vector3(0, 0, PI / 2)), MADERA, 0.02)
			_agregar(st, _cilindro(0.13, 0.13, 0.02, 6), _en(Vector3(0.5, 0, 0), Vector3.ONE, Vector3(0, 0, PI / 2)), MADERA_CLARA)
		"rama":
			_agregar(st, _cilindro(0.03, 0.045, 1.1, 5), _en(Vector3.ZERO, Vector3.ONE, Vector3(0, 0.3, PI / 2)), MADERA, 0.01)
			_agregar(st, _cilindro(0.02, 0.03, 0.4, 4), _en(Vector3(0.15, 0.08, 0.12), Vector3.ONE, Vector3(0.6, 0.3, 1.0)), MADERA, 0.01)
		"piedra":
			_agregar(st, _esfera(0.17, 6, 4), _en(Vector3(0, 0.08, 0), Vector3(1.2, 0.8, 1.0)), PIEDRA, 0.05)
		"silex":
			_agregar(st, _esfera(0.12, 5, 3), _en(Vector3(0, 0.06, 0), Vector3(1.3, 0.6, 0.9)), Color(0.22, 0.24, 0.3), 0.04)
		"resina":
			_agregar(st, _esfera(0.1, 5, 3), _en(Vector3(0, 0.08, 0)), Color(0.85, 0.55, 0.12), 0.02)
		"bayas":
			for p in [Vector3(0, 0.06, 0), Vector3(0.08, 0.06, 0.04), Vector3(-0.05, 0.06, 0.07), Vector3(0.02, 0.14, 0.03)]:
				_agregar(st, _esfera(0.06, 5, 3), _en(p), BAYA)
		"setas":
			for p in [[Vector3(0, 0, 0), 1.0], [Vector3(0.12, 0, 0.05), 0.7], [Vector3(-0.06, 0, 0.1), 0.55]]:
				var pos: Vector3 = p[0]
				var t: float = p[1]
				_agregar(st, _cilindro(0.03 * t, 0.04 * t, 0.16 * t, 5), _en(pos + Vector3(0, 0.08 * t, 0)), Color(0.9, 0.86, 0.75))
				_agregar(st, _esfera(0.1 * t, 7, 3), _en(pos + Vector3(0, 0.17 * t, 0), Vector3(1, 0.55, 1)), Color(0.72, 0.36, 0.16), 0.0, 0.1)
		"brocheta_setas":
			_agregar(st, _cilindro(0.012, 0.012, 0.55, 4), _en(Vector3(0, 0.05, 0), Vector3.ONE, Vector3(0, 0, PI / 2)), MADERA_CLARA)
			for k in 3:
				var x := -0.12 + 0.12 * k
				_agregar(st, _esfera(0.06, 7, 3), _en(Vector3(x, 0.07, 0), Vector3(0.8, 0.6, 1)), Color(0.45, 0.22, 0.08), 0.0, 0.1)
		"estofado_bosque":
			_agregar(st, _cilindro(0.17, 0.11, 0.12, 8), _en(Vector3(0, 0.06, 0)), MADERA, 0.0, 0.05)
			_agregar(st, _cilindro(0.15, 0.15, 0.02, 8), _en(Vector3(0, 0.115, 0)), Color(0.62, 0.3, 0.12))
			_agregar(st, _esfera(0.035, 5, 3), _en(Vector3(0.05, 0.13, 0.02)), BAYA)
			_agregar(st, _esfera(0.04, 5, 3), _en(Vector3(-0.05, 0.13, -0.03), Vector3(1, 0.6, 1)), Color(0.72, 0.36, 0.16))
		"martillo":
			_agregar(st, _cilindro(0.025, 0.03, 0.55, 5), _en(Vector3(0, 0.27, 0)), MADERA)
			var cabeza := BoxMesh.new()
			cabeza.size = Vector3(0.24, 0.11, 0.12)
			_agregar(st, cabeza, _en(Vector3(0, 0.56, 0)), PIEDRA, 0.01)
		"cuero_crudo":
			_agregar(st, _cilindro(0.09, 0.09, 0.42, 7), _en(Vector3(0, 0.09, 0), Vector3.ONE, Vector3(0, 0, PI / 2)), Color(0.62, 0.42, 0.26), 0.02)
			_agregar(st, _cilindro(0.1, 0.1, 0.04, 7), _en(Vector3(0.08, 0.09, 0), Vector3.ONE, Vector3(0, 0, PI / 2)), MADERA)
		"piel_foca":
			_agregar(st, _cilindro(0.1, 0.1, 0.42, 7), _en(Vector3(0, 0.1, 0), Vector3.ONE, Vector3(0, 0, PI / 2)), Color(0.45, 0.48, 0.54), 0.02, 0.2)
			_agregar(st, _cilindro(0.11, 0.11, 0.04, 7), _en(Vector3(-0.08, 0.1, 0), Vector3.ONE, Vector3(0, 0, PI / 2)), Color(0.8, 0.74, 0.6))
		"tendon":
			for k in 3:
				_agregar(st, _cilindro(0.018, 0.018, 0.42, 4), _en(Vector3(0, 0.05 + 0.03 * k, -0.04 + 0.04 * k), Vector3.ONE, Vector3(0, 0.3 * (k - 1), PI / 2)), Color(0.88, 0.8, 0.66), 0.02)
		"hueso":
			_agregar(st, _cilindro(0.03, 0.03, 0.36, 6), _en(Vector3(0, 0.06, 0), Vector3.ONE, Vector3(0, 0, PI / 2)), Color(0.9, 0.86, 0.74))
			for s: float in [-1.0, 1.0]:
				for z: float in [-0.035, 0.035]:
					_agregar(st, _esfera(0.048, 6, 4), _en(Vector3(0.19 * s, 0.06, z)), Color(0.92, 0.88, 0.77))
		"pluma":
			_agregar(st, _cilindro(0.006, 0.01, 0.46, 4), _en(Vector3(0, 0.05, 0), Vector3.ONE, Vector3(0, 0, PI / 2)), Color(0.92, 0.9, 0.82))
			_agregar(st, _esfera(0.17, 8, 4), _en(Vector3(0.06, 0.05, 0), Vector3(1.0, 0.06, 0.32)), Color(0.55, 0.48, 0.4), 0.0, 0.2)
		"lana":
			for p in [Vector3(0, 0.09, 0), Vector3(0.1, 0.08, 0.05), Vector3(-0.1, 0.08, 0.03), Vector3(0.02, 0.15, 0.0)]:
				_agregar(st, _esfera(0.095, 6, 4), _en(p), Color(0.86, 0.76, 0.62), 0.03)
		_:
			_agregar(st, _esfera(0.15, 5, 3), _en(Vector3.ZERO), Color.MAGENTA)
	return _terminar(st)


# ---------------------------------------------------------
# Decoración
# ---------------------------------------------------------

## Mata de hierba: unas hojas finas (para MultiMesh; el color lo pone cada instancia).
static func hierba() -> ArrayMesh:
	var st := _nuevo()
	for i in 5:
		var ang := float(i) / 5.0 * TAU + 0.4
		var dir := Vector3(cos(ang), 0, sin(ang))
		var lado := Vector3(-dir.z, 0, dir.x) * 0.045
		var base := dir * 0.06
		var punta := dir * 0.22 + Vector3.UP * (0.42 + 0.08 * float(i % 3))
		st.set_color(Color(0.55, 0.55, 0.55))
		st.add_vertex(base - lado)
		st.set_color(Color(0.55, 0.55, 0.55))
		st.add_vertex(base + lado)
		st.set_color(Color(1, 1, 1))
		st.add_vertex(punta)
	st.generate_normals()
	return st.commit()


## Flor: tallo y corola (para MultiMesh; la corola toma el color de la instancia).
static func flor() -> ArrayMesh:
	var st := _nuevo()
	_agregar(st, _cilindro(0.01, 0.015, 0.35, 4), _en(Vector3(0, 0.17, 0)), Color(0.25, 0.45, 0.2), 0.0, 0.0)
	_agregar(st, _esfera(0.06, 6, 3), _en(Vector3(0, 0.37, 0), Vector3(1, 0.5, 1)), Color(1, 1, 1), 0.0, 0.0)
	st.generate_normals()
	return st.commit()


static func piedra_erguida(alto: float, semilla: int) -> ArrayMesh:
	var st := _nuevo()
	var caja := BoxMesh.new()
	caja.size = Vector3(0.9, alto, 0.6)
	caja.subdivide_height = 2
	_agregar(st, caja, _en(Vector3(0, alto * 0.5 - 0.2, 0), Vector3.ONE, Vector3(0.05, float(semilla), 0.04)),
		Color(0.45, 0.46, 0.44), 0.12, 0.06, semilla)
	return _terminar(st)


## Banco de trabajo: tablero sobre cuatro patas, con un tronco de cortar y herramientas.
static func banco() -> ArrayMesh:
	var st := _nuevo()
	var tabla := BoxMesh.new()
	tabla.size = Vector3(1.8, 0.12, 0.8)
	_agregar(st, tabla, _en(Vector3(0, 0.85, 0)), MADERA_CLARA, 0.01)
	for x in [-0.78, 0.78]:
		for z in [-0.3, 0.3]:
			var pata := BoxMesh.new()
			pata.size = Vector3(0.12, 0.85, 0.12)
			_agregar(st, pata, _en(Vector3(x, 0.42, z)), MADERA, 0.01)
	var travesano := BoxMesh.new()
	travesano.size = Vector3(1.5, 0.08, 0.08)
	_agregar(st, travesano, _en(Vector3(0, 0.3, 0)), MADERA)
	# Tronco de cortar con un hacha clavada al lado del banco
	_agregar(st, _cilindro(0.3, 0.33, 0.5, 8), _en(Vector3(1.4, 0.25, 0.2)), MADERA, 0.02)
	_agregar(st, _cilindro(0.29, 0.29, 0.02, 8), _en(Vector3(1.4, 0.51, 0.2)), MADERA_CLARA)
	_agregar(st, _cilindro(0.025, 0.025, 0.6, 5), _en(Vector3(1.4, 0.75, 0.2), Vector3.ONE, Vector3(0, 0, 0.5)), MADERA)
	var hoja := BoxMesh.new()
	hoja.size = Vector3(0.05, 0.16, 0.22)
	_agregar(st, hoja, _en(Vector3(1.28, 0.55, 0.2), Vector3.ONE, Vector3(0, 0, 0.5)), PIEDRA)
	# Cosas sobre el tablero: piedras, ramas y un mazo
	_agregar(st, _esfera(0.1, 6, 3), _en(Vector3(-0.5, 0.95, 0.1), Vector3(1.2, 0.7, 1.0)), PIEDRA, 0.03)
	_agregar(st, _esfera(0.08, 5, 3), _en(Vector3(-0.32, 0.94, -0.15), Vector3(1.2, 0.7, 1.0)), Color(0.22, 0.24, 0.3), 0.02)
	_agregar(st, _cilindro(0.025, 0.03, 0.9, 5), _en(Vector3(0.3, 0.94, -0.1), Vector3.ONE, Vector3(0, 0.4, PI / 2)), MADERA)
	_agregar(st, _cilindro(0.025, 0.03, 0.8, 5), _en(Vector3(0.35, 0.97, 0.05), Vector3.ONE, Vector3(0, 0.2, PI / 2)), MADERA)
	return _terminar(st)


static func fogata() -> ArrayMesh:
	var st := _nuevo()
	for i in 9:
		var ang := float(i) / 9.0 * TAU
		_agregar(st, _esfera(0.2, 6, 3), _en(Vector3(cos(ang) * 0.75, 0.1, sin(ang) * 0.75), Vector3(1.1, 0.7, 1.0)),
			PIEDRA, 0.06, 0.1, i)
	for i in 4:
		var ang := float(i) / 4.0 * TAU + 0.4
		_agregar(st, _cilindro(0.07, 0.08, 1.0, 5),
			_en(Vector3(cos(ang) * 0.18, 0.22, sin(ang) * 0.18), Vector3.ONE, Vector3(0, -ang, 1.1)), MADERA, 0.02)
	_agregar(st, _cilindro(0.35, 0.4, 0.05, 7), _en(Vector3(0, 0.02, 0)), Color(0.08, 0.07, 0.06), 0.0)
	return _terminar(st)
