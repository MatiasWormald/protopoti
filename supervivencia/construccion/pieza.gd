class_name Pieza
extends StaticBody3D
## Una pieza construida (suelo, pared, puerta, poste, tejado, escalera, fogata o banco).
## Todas se miden con el mismo módulo, a escala del personaje: 3 m de ancho y 3,4 m de alto.
## El origen de cada pieza está abajo y en el centro; los "puntos de encaje" (puntos()) son
## donde se pega a otras piezas: dos piezas encajan cuando un punto de cada una coincide.

const ANCHO := 3.0
const MEDIO := 1.5
const ALTO := 3.4
const GROSOR_SUELO := 0.2
## La escalera sube media planta: dos escaleras seguidas llegan al piso de arriba.
const ALTO_ESCALERA := 1.7
## Hueco de la puerta (el personaje mide unos 2,9 m).
const HUECO_ANCHO := 1.5
const HUECO_ALTO := 3.0

const MADERA := Color(0.42, 0.28, 0.16)
const MADERA_CLARA := Color(0.64, 0.48, 0.3)
const MADERA_TEJADO := Color(0.48, 0.26, 0.15)

var datos: DatosPieza
## Nombre único en una partida en compañía ("" si se juega solo).
var uid := ""
var hoja: StaticBody3D
var abierta := false
var _tween: Tween


static func crear(d: DatosPieza) -> Pieza:
	var p := Pieza.new()
	p.datos = d
	p.name = d.tipo.capitalize()
	p._armar()
	return p


func _armar() -> void:
	add_to_group("piezas")
	match datos.tipo:
		"fogata":
			Estaciones.armar_fogata(self)
			return
		"banco":
			Estaciones.armar_banco(self)
			return

	var vista := MeshInstance3D.new()
	vista.mesh = malla(datos.tipo, false)
	add_child(vista)

	if datos.tipo == "puerta":
		# Marco: dos laterales y el dintel (el hueco queda libre).
		var lado := (ANCHO - HUECO_ANCHO) / 2.0
		for signo in [-1.0, 1.0]:
			_caja(Vector3(lado, ALTO, 0.2), Vector3(signo * (HUECO_ANCHO / 2.0 + lado / 2.0), ALTO / 2.0, 0))
		_caja(Vector3(HUECO_ANCHO, ALTO - HUECO_ALTO, 0.2), Vector3(0, (ALTO + HUECO_ALTO) / 2.0, 0))
		_crear_hoja()
		add_to_group("interactuables")
	else:
		var f := forma(datos.tipo)
		var col := CollisionShape3D.new()
		col.shape = f[0]
		col.transform = f[1]
		add_child(col)


func _caja(tam: Vector3, pos: Vector3) -> void:
	var b := BoxShape3D.new()
	b.size = tam
	var col := CollisionShape3D.new()
	col.shape = b
	col.position = pos
	add_child(col)


func _crear_hoja() -> void:
	# La hoja gira sobre la bisagra del lado izquierdo del hueco.
	hoja = StaticBody3D.new()
	hoja.name = "Hoja"
	hoja.position = Vector3(-HUECO_ANCHO / 2.0, 0, 0)
	add_child(hoja)
	var vista := MeshInstance3D.new()
	vista.mesh = malla_hoja()
	hoja.add_child(vista)
	var b := BoxShape3D.new()
	b.size = Vector3(HUECO_ANCHO - 0.04, HUECO_ALTO - 0.04, 0.1)
	var col := CollisionShape3D.new()
	col.shape = b
	col.position = Vector3(HUECO_ANCHO / 2.0, HUECO_ALTO / 2.0, 0)
	hoja.add_child(col)


# =========================================================
# INTERACCIÓN (puertas)
# =========================================================

func texto_interaccion() -> String:
	return "%s: %s puerta" % [Controles.tecla("interactuar"), "cerrar" if abierta else "abrir"]


## Abre la puerta hacia el lado contrario a quien la empuja.
func interactuar(quien: Node3D) -> void:
	if hoja == null:
		return
	var angulo := 0.0
	if not abierta:
		var local := to_local(quien.global_position)
		angulo = deg_to_rad(-100.0) if local.z > 0.0 else deg_to_rad(100.0)
	mover_hoja(angulo)
	Red.puerta_movida(self, angulo)


func mover_hoja(angulo: float) -> void:
	if hoja == null:
		return
	abierta = absf(angulo) > 0.01
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(hoja, "rotation:y", angulo, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Al cargar una partida: deja la puerta tal como estaba, sin animación.
func fijar_puerta(giro_hoja: float) -> void:
	if hoja == null:
		return
	hoja.rotation.y = giro_hoja
	abierta = absf(giro_hoja) > 0.01


# =========================================================
# FORMA (para colisión y para comprobar si cabe)
# =========================================================

## [BoxShape3D, Transform3D local] que ocupa la pieza.
static func forma(tipo: String) -> Array:
	var b := BoxShape3D.new()
	var xf := Transform3D.IDENTITY
	match tipo:
		"suelo":
			b.size = Vector3(ANCHO, GROSOR_SUELO, ANCHO)
			xf.origin = Vector3(0, GROSOR_SUELO / 2.0, 0)
		"pared", "puerta":
			b.size = Vector3(ANCHO, ALTO, 0.2)
			xf.origin = Vector3(0, ALTO / 2.0, 0)
		"poste":
			b.size = Vector3(0.3, ALTO, 0.3)
			xf.origin = Vector3(0, ALTO / 2.0, 0)
		"tejado":
			var largo := sqrt(ANCHO * ANCHO * 2.0)
			b.size = Vector3(ANCHO, 0.15, largo)
			xf = Transform3D(Basis.from_euler(Vector3(-PI / 4.0, 0, 0)), Vector3(0, MEDIO, 0))
		"escalera":
			var largo := sqrt(ANCHO * ANCHO + ALTO_ESCALERA * ALTO_ESCALERA)
			b.size = Vector3(ANCHO, 0.12, largo)
			xf = Transform3D(Basis.from_euler(Vector3(atan2(ALTO_ESCALERA, ANCHO), 0, 0)), Vector3(0, ALTO_ESCALERA / 2.0, 0))
		"fogata":
			b.size = Vector3(1.8, 0.4, 1.8)
			xf.origin = Vector3(0, 0.2, 0)
		"banco":
			b.size = Vector3(1.9, 0.95, 0.9) * 1.35
			xf.origin = Vector3(0, 0.64, 0)
	return [b, xf]


## Puntos de encaje en coordenadas locales.
static func puntos(tipo: String) -> Array[Vector3]:
	var p: Array[Vector3] = []
	match tipo:
		"suelo":
			var y := GROSOR_SUELO
			for v in [Vector3(MEDIO, y, 0), Vector3(-MEDIO, y, 0), Vector3(0, y, MEDIO), Vector3(0, y, -MEDIO),
					Vector3(MEDIO, y, MEDIO), Vector3(-MEDIO, y, MEDIO), Vector3(MEDIO, y, -MEDIO), Vector3(-MEDIO, y, -MEDIO)]:
				p.append(v)
		"pared", "puerta":
			for y in [0.0, ALTO]:
				for x in [0.0, MEDIO, -MEDIO]:
					p.append(Vector3(x, y, 0))
		"poste":
			p.append(Vector3.ZERO)
			p.append(Vector3(0, ALTO, 0))
		"tejado":
			for x in [0.0, MEDIO, -MEDIO]:
				p.append(Vector3(x, 0, -MEDIO))
				p.append(Vector3(x, ANCHO, MEDIO))
		"escalera":
			for x in [0.0, MEDIO, -MEDIO]:
				p.append(Vector3(x, 0, MEDIO))
				p.append(Vector3(x, ALTO_ESCALERA, -MEDIO))
	return p


# =========================================================
# MALLAS (madera low-poly con colores por vértice)
# =========================================================

static func escala_malla(tipo: String) -> float:
	return 1.35 if tipo == "banco" else 1.0


## Malla de la pieza. con_hoja = true incluye la hoja de la puerta cerrada (para la vista previa).
static func malla(tipo: String, con_hoja: bool = true) -> Mesh:
	match tipo:
		"fogata":
			return MallasNaturaleza.fogata()
		"banco":
			return MallasNaturaleza.banco()

	var st := MallasNaturaleza._nuevo()
	match tipo:
		"suelo":
			for i in 6:
				_tabla(st, Vector3(ANCHO, GROSOR_SUELO, 0.47), Vector3(0, GROSOR_SUELO / 2.0, -1.25 + i * 0.5), Vector3.ZERO, MADERA_CLARA, i)
		"pared":
			for i in 6:
				_tabla(st, Vector3(0.47, ALTO, 0.14), Vector3(-1.25 + i * 0.5, ALTO / 2.0, 0), Vector3.ZERO, MADERA_CLARA, i)
			for y in [0.35, ALTO - 0.35]:
				_tabla(st, Vector3(ANCHO, 0.22, 0.22), Vector3(0, y, 0), Vector3.ZERO, MADERA, 9)
		"puerta":
			var lado := (ANCHO - HUECO_ANCHO) / 2.0
			for signo in [-1.0, 1.0]:
				for k in 2:
					var x: float = signo * (HUECO_ANCHO / 2.0 + lado * (0.25 + 0.5 * k))
					_tabla(st, Vector3(lado / 2.0 - 0.02, ALTO, 0.14), Vector3(x, ALTO / 2.0, 0), Vector3.ZERO, MADERA_CLARA, k + int(signo))
				_tabla(st, Vector3(0.16, ALTO, 0.24), Vector3(signo * HUECO_ANCHO / 2.0, ALTO / 2.0, 0), Vector3.ZERO, MADERA, 3)
			_tabla(st, Vector3(HUECO_ANCHO + 0.3, ALTO - HUECO_ALTO, 0.24), Vector3(0, (ALTO + HUECO_ALTO) / 2.0, 0), Vector3.ZERO, MADERA, 4)
			if con_hoja:
				_agregar_hoja(st, Vector3(-HUECO_ANCHO / 2.0, 0, 0))
		"poste":
			_tabla(st, Vector3(0.3, ALTO, 0.3), Vector3(0, ALTO / 2.0, 0), Vector3.ZERO, MADERA, 0)
		"tejado":
			var largo := sqrt(ANCHO * ANCHO * 2.0)
			var n := 7
			for i in n:
				var s := (float(i) + 0.5) / float(n) * largo
				var c := Vector3(0, s * sin(PI / 4.0) + 0.04 * float(i % 2), -MEDIO + s * cos(PI / 4.0))
				_tabla(st, Vector3(ANCHO + 0.1, 0.1, largo / n + 0.08), c, Vector3(-PI / 4.0, 0, 0), MADERA_TEJADO, i)
		"escalera":
			var pasos := 6
			for i in pasos:
				var arriba := ALTO_ESCALERA * float(i + 1) / float(pasos)
				var fondo := ANCHO / float(pasos)
				_tabla(st, Vector3(ANCHO, arriba, fondo - 0.02), Vector3(0, arriba / 2.0, MEDIO - fondo * (float(i) + 0.5)), Vector3.ZERO,
					MADERA_CLARA if i % 2 == 0 else MADERA, i)
	return MallasNaturaleza._terminar(st)


static func malla_hoja() -> Mesh:
	var st := MallasNaturaleza._nuevo()
	_agregar_hoja(st, Vector3.ZERO)
	return MallasNaturaleza._terminar(st)


static func _agregar_hoja(st: SurfaceTool, bisagra: Vector3) -> void:
	for i in 3:
		_tabla(st, Vector3(HUECO_ANCHO / 3.0 - 0.03, HUECO_ALTO - 0.04, 0.1),
			bisagra + Vector3(HUECO_ANCHO / 6.0 * (2 * i + 1), HUECO_ALTO / 2.0, 0), Vector3.ZERO, MADERA_CLARA, i + 5)
	for y in [0.6, HUECO_ALTO - 0.6]:
		_tabla(st, Vector3(HUECO_ANCHO - 0.1, 0.16, 0.16), bisagra + Vector3(HUECO_ANCHO / 2.0, y, 0), Vector3.ZERO, MADERA, 8)
	MallasNaturaleza._agregar(st, MallasNaturaleza._esfera(0.06, 6, 3), Transform3D(Basis.IDENTITY, bisagra + Vector3(HUECO_ANCHO - 0.18, 1.5, 0.12)),
		Color(0.25, 0.25, 0.27))


static func _tabla(st: SurfaceTool, tam: Vector3, pos: Vector3, giro: Vector3, color: Color, semilla: int) -> void:
	var caja := BoxMesh.new()
	caja.size = tam
	# Cada tabla con un tono un poco distinto.
	var v := 0.9 + 0.2 * fposmod(sin(float(semilla) * 12.9898) * 43758.5453, 1.0)
	MallasNaturaleza._agregar(st, caja, Transform3D(Basis.from_euler(giro), pos), Color(color.r * v, color.g * v, color.b * v), 0.0, 0.05, semilla)
