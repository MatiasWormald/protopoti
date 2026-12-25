class_name Pieza
extends StaticBody3D
## Una pieza construida (cimiento, suelo, pared, puerta, tejado, fogata, banco...).
## Todas se miden con el mismo módulo, a escala del personaje: 3 m de ancho y 3,4 m de alto.
## El origen de cada pieza está abajo y en el centro. Las piezas se unen por sus bordes (bordes()):
## cada una dice con qué clase de borde de las demás encaja cada uno de los suyos (ENCAJES).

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
const PIEDRA := Color(0.44, 0.43, 0.41)
const ALTO_MEDIA := 1.7
const ALTO_VALLA := 1.3
## Lo que bajan los pies del cimiento, para tapar el desnivel.
const HONDO_CIMIENTO := 3.2
## Hueco de la ventana: ancho, desde dónde y hasta dónde.
const VENTANA := Vector3(1.4, 1.35, 2.55)

## Con qué se une cada borde de una pieza nueva: clase del borde de la otra -> lo que pesa en contra.
const ENCAJES := {
	"suelo": {"suelo": 0.0, "cima": 0.05, "alto": 0.0, "bajo": 0.3},
	"pie": {"suelo": 0.0, "cima": 0.05},
	"canto": {"canto": 0.3},
	"alero": {"cima": 0.0, "cumbre": 0.35, "suelo": 0.5},
	"cumbre": {"cumbre": 0.1},
	"faldon": {"faldon": 0.05},
	"bajo": {"suelo": 0.0, "alto": 0.0, "bajo_lado": 0.0},
	"alto": {"suelo": 0.35},
	"pie_hastial": {"cima": 0.0, "suelo": 0.5},
	"pie_valla": {"suelo": 0.0},
	"canto_valla": {"canto_valla": 0.0},
}
## Piezas que ocupan el mismo sitio: no caben dos de la misma clase en él.
const CLASES := {"suelo": "suelo", "cimiento": "suelo", "pared": "pared", "media_pared": "pared", "ventana": "pared", "puerta": "pared", "valla": "pared"}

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

	if datos.tipo == "antorcha":
		_encender_antorcha()
	if datos.tipo == "cimiento":
		_caja(Vector3(ANCHO - 0.1, HONDO_CIMIENTO, ANCHO - 0.1), Vector3(0, -HONDO_CIMIENTO * 0.5, 0))
	if datos.tipo == "ventana":
		var lateral := (ANCHO - VENTANA.x) * 0.5
		_caja(Vector3(ANCHO, VENTANA.y, 0.2), Vector3(0, VENTANA.y * 0.5, 0))
		_caja(Vector3(ANCHO, ALTO - VENTANA.z, 0.2), Vector3(0, (ALTO + VENTANA.z) * 0.5, 0))
		for signo in [-1.0, 1.0]:
			_caja(Vector3(lateral, VENTANA.z - VENTANA.y, 0.2), Vector3(signo * (VENTANA.x + lateral) * 0.5, (VENTANA.y + VENTANA.z) * 0.5, 0))
	elif datos.tipo == "puerta":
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


func _encender_antorcha() -> void:
	var luz := LuzParpadeante.new()
	luz.name = "Luz"
	luz.light_color = Color(1.0, 0.62, 0.3)
	luz.light_energy = 1.8
	luz.omni_range = 8.0
	luz.shadow_enabled = false
	luz.position.y = 2.0
	add_child(luz)
	var llama := MeshInstance3D.new()
	var gota := SphereMesh.new()
	gota.radius = 0.09
	gota.height = 0.34
	gota.radial_segments = 7
	gota.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.72, 0.3)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.5, 0.12)
	mat.emission_energy_multiplier = 2.0
	gota.material = mat
	llama.mesh = gota
	llama.position.y = 1.86
	llama.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(llama)
	var t := llama.create_tween().set_loops()
	t.tween_property(llama, "scale", Vector3(0.85, 1.25, 0.85), 0.17)
	t.tween_property(llama, "scale", Vector3(1.1, 0.9, 1.1), 0.13)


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


## Aparece con un pequeño golpe de tamaño, como si la clavaras.
func asentar(espera := 0.0) -> void:
	for h in get_children():
		if h is MeshInstance3D:
			var final := (h as MeshInstance3D).scale
			h.scale = final * 0.82
			var t := h.create_tween()
			t.tween_interval(espera + 0.001)
			t.tween_property(h, "scale", final, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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

## [forma, Transform3D local] que ocupa la pieza. El hastial es un prisma; las demás, cajas.
static func forma(tipo: String) -> Array:
	var b := BoxShape3D.new()
	var xf := Transform3D.IDENTITY
	match tipo:
		"suelo", "cimiento":
			b.size = Vector3(ANCHO, GROSOR_SUELO, ANCHO)
			xf.origin = Vector3(0, GROSOR_SUELO / 2.0, 0)
		"pared", "puerta", "ventana":
			b.size = Vector3(ANCHO, ALTO, 0.2)
			xf.origin = Vector3(0, ALTO / 2.0, 0)
		"media_pared":
			b.size = Vector3(ANCHO, ALTO_MEDIA, 0.2)
			xf.origin = Vector3(0, ALTO_MEDIA / 2.0, 0)
		"valla":
			b.size = Vector3(ANCHO, ALTO_VALLA, 0.16)
			xf.origin = Vector3(0, ALTO_VALLA / 2.0, 0)
		"antorcha":
			b.size = Vector3(0.24, 1.7, 0.24)
			xf.origin = Vector3(0, 0.85, 0)
		"hastial":
			return [_prisma(1.0), xf]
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


## Triángulo rectángulo con la base en X y el lado alto en +X. `parte` lo encoge hacia su centro.
static func _prisma(parte: float) -> ConvexPolygonShape3D:
	var puntos := PackedVector3Array()
	var centro := Vector3(MEDIO / 3.0, ANCHO / 3.0, 0.0)
	for z: float in [-0.09, 0.09]:
		for p: Vector3 in [Vector3(-MEDIO, 0, 0), Vector3(MEDIO, 0, 0), Vector3(MEDIO, ANCHO, 0)]:
			puntos.append(centro + (p - centro) * parte + Vector3(0, 0, z * parte))
	var forma_ := ConvexPolygonShape3D.new()
	forma_.points = puntos
	return forma_


## Lo que ocupa de verdad, algo encogido: dos piezas que solo se tocan no chocan.
static func forma_para_caber(tipo: String) -> Array:
	var f := forma(tipo)
	if f[0] is BoxShape3D:
		var caja := f[0] as BoxShape3D
		caja.size = Vector3(maxf(caja.size.x - 0.3, 0.05), maxf(caja.size.y - 0.3, 0.05), maxf(caja.size.z - 0.3, 0.05))
	else:
		f[0] = _prisma(0.8)
	return f


## Bordes por los que se une: [clase, centro, dirección, medio largo]. Los cantos son verticales.
static func bordes(tipo: String) -> Array:
	var x := Vector3.RIGHT
	var y := Vector3.UP
	var z := Vector3.BACK
	var m := MEDIO
	match tipo:
		"suelo", "cimiento":
			var h := GROSOR_SUELO
			return [["suelo", Vector3(m, h, 0), z, m], ["suelo", Vector3(-m, h, 0), z, m], ["suelo", Vector3(0, h, m), x, m], ["suelo", Vector3(0, h, -m), x, m]]
		"pared", "puerta", "ventana":
			return [["pie", Vector3.ZERO, x, m], ["cima", Vector3(0, ALTO, 0), x, m], ["canto", Vector3(m, ALTO * 0.5, 0), y, ALTO * 0.5], ["canto", Vector3(-m, ALTO * 0.5, 0), y, ALTO * 0.5]]
		"media_pared":
			return [["pie", Vector3.ZERO, x, m], ["cima", Vector3(0, ALTO_MEDIA, 0), x, m], ["canto", Vector3(m, ALTO_MEDIA * 0.5, 0), y, ALTO_MEDIA * 0.5], ["canto", Vector3(-m, ALTO_MEDIA * 0.5, 0), y, ALTO_MEDIA * 0.5]]
		"valla":
			return [["pie_valla", Vector3.ZERO, x, m], ["canto_valla", Vector3(m, ALTO_VALLA * 0.5, 0), y, ALTO_VALLA * 0.5], ["canto_valla", Vector3(-m, ALTO_VALLA * 0.5, 0), y, ALTO_VALLA * 0.5]]
		"tejado":
			var baja := Vector3(0, 1, 1).normalized()
			return [["alero", Vector3(0, 0, -m), x, m], ["cumbre", Vector3(0, ANCHO, m), x, m], ["faldon", Vector3(m, m, 0), baja, m * sqrt(2.0)], ["faldon", Vector3(-m, m, 0), baja, m * sqrt(2.0)]]
		"hastial":
			return [["pie_hastial", Vector3.ZERO, x, m]]
		"escalera":
			return [["bajo", Vector3(0, 0, m), x, m], ["alto", Vector3(0, ALTO_ESCALERA, -m), x, m]]
	return []


## Esquinas donde encaja un poste.
static func esquinas(tipo: String) -> Array[Vector3]:
	var p: Array[Vector3] = []
	match tipo:
		"suelo", "cimiento":
			for x: float in [-MEDIO, MEDIO]:
				for z: float in [-MEDIO, MEDIO]:
					p.append(Vector3(x, GROSOR_SUELO, z))
		"pared", "puerta", "ventana":
			p.append(Vector3(-MEDIO, ALTO, 0))
			p.append(Vector3(MEDIO, ALTO, 0))
		"poste":
			p.append(Vector3(0, ALTO, 0))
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

	if not _mallas.has(tipo + str(con_hoja)):
		_mallas[tipo + str(con_hoja)] = _hacer_malla(tipo, con_hoja)
	return _mallas[tipo + str(con_hoja)]


static var _mallas := {}


static func _hacer_malla(tipo: String, con_hoja: bool) -> Mesh:
	var st := MallasNaturaleza._nuevo()
	match tipo:
		"suelo", "cimiento":
			for i in 6:
				_tabla(st, Vector3(ANCHO, GROSOR_SUELO, 0.47), Vector3(0, GROSOR_SUELO / 2.0, -1.25 + i * 0.5), Vector3.ZERO, MADERA_CLARA, i)
			if tipo == "cimiento":
				# Zócalo de piedra hasta bien abajo: lo que sobra queda enterrado.
				for i in 4:
					var giro := Basis(Vector3.UP, i * PI * 0.5)
					for k in 3:
						for fila in 5:
							var alto := HONDO_CIMIENTO / 5.0
							_tabla(st, Vector3(0.94, alto - 0.03, 0.26), giro * Vector3(-0.98 + k * 0.98, -alto * (fila + 0.5), MEDIO - 0.15), Vector3(0, i * PI * 0.5, 0), PIEDRA, i * 7 + k * 3 + fila * 5)
		"media_pared":
			for i in 6:
				_tabla(st, Vector3(0.47, ALTO_MEDIA - 0.12, 0.14), Vector3(-1.25 + i * 0.5, (ALTO_MEDIA - 0.12) * 0.5, 0), Vector3.ZERO, MADERA_CLARA, i)
			_tabla(st, Vector3(ANCHO, 0.12, 0.26), Vector3(0, ALTO_MEDIA - 0.06, 0), Vector3.ZERO, MADERA, 9)
			_tabla(st, Vector3(ANCHO, 0.2, 0.22), Vector3(0, 0.35, 0), Vector3.ZERO, MADERA, 4)
		"ventana":
			for i in 6:
				var x := -1.25 + i * 0.5
				if absf(x) > VENTANA.x * 0.5:
					_tabla(st, Vector3(0.47, ALTO, 0.14), Vector3(x, ALTO / 2.0, 0), Vector3.ZERO, MADERA_CLARA, i)
				else:
					_tabla(st, Vector3(0.47, VENTANA.y, 0.14), Vector3(x, VENTANA.y * 0.5, 0), Vector3.ZERO, MADERA_CLARA, i)
					_tabla(st, Vector3(0.47, ALTO - VENTANA.z, 0.14), Vector3(x, (ALTO + VENTANA.z) * 0.5, 0), Vector3.ZERO, MADERA_CLARA, i + 6)
			for y in [0.35, ALTO - 0.35]:
				_tabla(st, Vector3(ANCHO, 0.22, 0.22), Vector3(0, y, 0), Vector3.ZERO, MADERA, 9)
			for y in [VENTANA.y, VENTANA.z]:
				_tabla(st, Vector3(VENTANA.x + 0.3, 0.14, 0.28), Vector3(0, y, 0), Vector3.ZERO, MADERA, 5)
			for signo in [-1.0, 1.0]:
				_tabla(st, Vector3(0.14, VENTANA.z - VENTANA.y, 0.24), Vector3(signo * (VENTANA.x * 0.5 + 0.02), (VENTANA.y + VENTANA.z) * 0.5, 0), Vector3.ZERO, MADERA, 3)
			_tabla(st, Vector3(0.07, VENTANA.z - VENTANA.y, 0.07), Vector3(0, (VENTANA.y + VENTANA.z) * 0.5, 0), Vector3.ZERO, MADERA, 2)
		"valla":
			for i in 4:
				_tabla(st, Vector3(0.16, ALTO_VALLA, 0.12), Vector3(-1.25 + i * 0.833, ALTO_VALLA * 0.5, 0), Vector3.ZERO, MADERA, i)
			for y in [0.45, 1.0]:
				_tabla(st, Vector3(ANCHO, 0.15, 0.08), Vector3(0, y, 0.08), Vector3.ZERO, MADERA_CLARA, 7)
		"antorcha":
			_tabla(st, Vector3(0.11, 1.65, 0.11), Vector3(0, 0.82, 0), Vector3.ZERO, MADERA, 1)
			_tabla(st, Vector3(0.22, 0.24, 0.22), Vector3(0, 1.62, 0), Vector3(0, PI * 0.25, 0), Color(0.2, 0.16, 0.13), 2)
		"hastial":
			var cuna := PrismMesh.new()
			cuna.left_to_right = 1.0
			cuna.size = Vector3(ANCHO, ANCHO, 0.14)
			cuna.subdivide_height = 5
			MallasNaturaleza._agregar(st, cuna, Transform3D(Basis.IDENTITY, Vector3(0, MEDIO, 0)), MADERA_CLARA, 0.0, 0.07, 3)
			_tabla(st, Vector3(ANCHO, 0.2, 0.22), Vector3(0, 0.12, 0), Vector3.ZERO, MADERA, 9)
			_tabla(st, Vector3(0.18, ANCHO - 0.2, 0.22), Vector3(MEDIO - 0.09, MEDIO - 0.1, 0), Vector3.ZERO, MADERA, 6)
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
