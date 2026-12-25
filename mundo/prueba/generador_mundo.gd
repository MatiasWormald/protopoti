class_name GeneradorMundo
extends Node3D
## Genera un mundo de prueba para el sistema de supervivencia a partir de una semilla:
##   - Claro central plano (base) con fogata.
##   - Prado alrededor, bosque, un lago y tierras altas rocosas al norte con nieve.
##   - Recursos por niveles: ramas/piedras/bayas cerca del inicio, árboles (hacha) y rocas.
##   - Hierba y flores con viento, un círculo de piedras como punto de referencia,
##     ciclo de día y noche y algunos enemigos lejos de la base.
## Misma semilla = mismo mundo.

@export var semilla: int = 2026
## Lado del terreno en metros (el borde es una cordillera infranqueable).
@export var tamano: int = 160
## Fabricar y construir gratis en este mundo. Desmárcalo para probar la supervivencia de verdad.
@export var materiales_ilimitados: bool = true
@export var altura_agua: float = -0.6

@export_group("Cantidades")
@export var arboles: int = 260
@export var rocas: int = 70
@export var arbustos: int = 50
@export var ramas_sueltas: int = 70
@export var piedras_sueltas: int = 55
@export var setas: int = 45
## Cada cuántos segundos vuelven a aparecer ramas, piedras y setas sueltas (lejos de ti).
@export var intervalo_rebrote: float = 45.0
@export var matas_hierba: int = 26000
@export var flores: int = 1400

@export_group("Enemigos")
@export var escena_bandido: PackedScene = preload("res://enemigos/enemigo_bandido.tscn")
@export var escena_acechador: PackedScene = preload("res://enemigos/enemigo_acechador.tscn")
@export var escena_acorazado: PackedScene = preload("res://enemigos/enemigo_acorazado.tscn")
@export var escena_muneco: PackedScene = preload("res://enemigos/entrenamiento/muneco_entrenamiento.tscn")

const CLARO_RADIO := 15.0
const LAGO_CENTRO := Vector2(34.0, 26.0)
const LAGO_RADIO := 15.0
const BORDE := 62.0
const PIEDRAS_CIRCULO := Vector2(-22.0, -44.0)

var _rng := RandomNumberGenerator.new()
var _ruido_base := FastNoiseLite.new()
var _ruido_detalle := FastNoiseLite.new()
var _ruido_montana := FastNoiseLite.new()
var _ruido_bosque := FastNoiseLite.new()
var _alturas := PackedFloat32Array()
var _n := 0
var _ocupado: Dictionary[Vector2i, Array] = {}

var ciclo: CicloDia
## Aquí siempre hace bueno, salvo que elijas otra cosa en Ajustes > Partida.
var clima: BiomeHazardController
var _con_clima := false
## Si una partida guardada usa otra semilla, el gestor la pone aquí y recarga la escena.
static var semilla_pendiente := -1


func _ready() -> void:
	add_to_group("generador_mundo")
	if semilla_pendiente >= 0:
		semilla = semilla_pendiente
		semilla_pendiente = -1
	_rng.seed = semilla
	_preparar_ruidos()
	_calcular_alturas()
	_crear_terreno()
	_crear_agua()

	ciclo = CicloDia.new()
	ciclo.name = "CicloDia"
	add_child(ciclo)

	_crear_fogata(Vector3(0, altura_en(0, 0), 0))
	_crear_banco(Vector2(3.6, 2.2))
	_crear_circulo_piedras()
	_poblar_recursos()
	_crear_hierba_y_flores()
	_colocar_jugador()
	_colocar_enemigos()

	var rebrote := Timer.new()
	rebrote.name = "Rebrote"
	rebrote.wait_time = intervalo_rebrote
	rebrote.autostart = true
	rebrote.timeout.connect(_rebrotar_sueltos)
	add_child(rebrote)

	clima = BiomeHazardController.new()
	clima.name = "Clima"
	clima.setup(get_node("Jugador"), func(_x: float, _z: float) -> Array: return [[BiomasIsla.datos()[0]], PackedFloat32Array([1.0])], altura_en)
	clima.catalog = BiomasIsla.base_de_datos().biomes
	add_child(clima)

	Calidad.aplicar(get_tree())

	var oleadas := Oleadas.new()
	oleadas.name = "Oleadas"
	oleadas.mundo = self
	oleadas.jugador = get_node("Jugador")
	add_child(oleadas)

	# Guardado: carga la partida al empezar, autoguarda y responde a F5 / F9.
	var gestor := GestorPartida.new()
	gestor.name = "GestorPartida"
	add_child(gestor)


func _process(_delta: float) -> void:
	var toca := clima.forced_weather() != BiomeHazardController.FORCED_NONE or clima.state.event_level > 0.0
	if toca:
		ciclo.aplicar_clima(clima.state, 140.0)
	elif _con_clima:
		ciclo.peso_clima = 0.0
		ciclo.fuerza_sol = 1.0
		ciclo.entorno.fog_depth_begin = 25.0
		ciclo.entorno.fog_depth_end = 140.0
		ciclo.entorno.fog_sky_affect = 0.25
	_con_clima = toca


# =========================================================
# ALTURAS
# =========================================================

func _preparar_ruidos() -> void:
	_ruido_base.seed = semilla
	_ruido_base.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ruido_base.frequency = 0.012
	_ruido_base.fractal_octaves = 4

	_ruido_detalle.seed = semilla + 1
	_ruido_detalle.frequency = 0.08

	_ruido_montana.seed = semilla + 2
	_ruido_montana.frequency = 0.03
	_ruido_montana.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ruido_montana.fractal_octaves = 3

	_ruido_bosque.seed = semilla + 3
	_ruido_bosque.frequency = 0.02


static func _suave(desde: float, hasta: float, x: float) -> float:
	var t := clampf((x - desde) / (hasta - desde), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Altura "ideal" del terreno en (x, z) antes de discretizar en la malla.
func _altura_cruda(x: float, z: float) -> float:
	var h := _ruido_base.get_noise_2d(x, z) * 5.0 + _ruido_detalle.get_noise_2d(x, z) * 0.6

	# Tierras altas al norte (z negativo): colinas rocosas con crestas.
	var norte := _suave(-12.0, -50.0, z)
	h += norte * (6.0 + (_ruido_montana.get_noise_2d(x, z) * 0.5 + 0.5) * 12.0)

	# Lago hundido.
	var d_lago := Vector2(x, z).distance_to(LAGO_CENTRO)
	h = lerpf(h, -3.2, _suave(LAGO_RADIO * 1.5, LAGO_RADIO * 0.55, d_lago))
	# El centro es hondo de verdad, para bucear. La orilla no cambia: los árboles salen donde siempre.
	if d_lago < LAGO_RADIO * 1.3 and h < -1.6:
		var hondo := -1.6 - h
		h = -1.6 - hondo * (1.0 + 3.0 * pow(minf(hondo / 1.6, 1.0), 2.0))

	# Claro central casi plano para la base.
	var d_claro := Vector2(x, z).length()
	h = lerpf(h, 0.8 + _ruido_detalle.get_noise_2d(x, z) * 0.15, _suave(CLARO_RADIO + 9.0, CLARO_RADIO - 3.0, d_claro))

	# Cordillera en el borde para que no se salga del mapa.
	# Montañas irregulares (no un muro): altura moderada con crestas de ruido.
	var r := maxf(absf(x), absf(z))
	if r > BORDE - 6.0:
		var subida := _suave(BORDE - 6.0, BORDE + 14.0, r)
		var crestas := _ruido_montana.get_noise_2d(x * 1.7, z * 1.7) * 0.5 + 0.5
		h += subida * (10.0 + crestas * 16.0)
	return h


func _calcular_alturas() -> void:
	_n = tamano + 1
	_alturas.resize(_n * _n)
	var mitad := tamano / 2
	for iz in _n:
		for ix in _n:
			_alturas[iz * _n + ix] = _altura_cruda(ix - mitad, iz - mitad)


func _h(ix: int, iz: int) -> float:
	ix = clampi(ix, 0, _n - 1)
	iz = clampi(iz, 0, _n - 1)
	return _alturas[iz * _n + ix]


## Altura real del suelo (la misma que la malla y la colisión) en cualquier punto.
func altura_en(x: float, z: float) -> float:
	var fx := x + tamano / 2.0
	var fz := z + tamano / 2.0
	var ix := floori(fx)
	var iz := floori(fz)
	var tx := fx - ix
	var tz := fz - iz
	# Mismo corte en triángulos que la malla (diagonal de (0,0) a (1,1)).
	var h00 := _h(ix, iz)
	var h11 := _h(ix + 1, iz + 1)
	if tx >= tz:
		return h00 + (_h(ix + 1, iz) - h00) * tx + (h11 - _h(ix + 1, iz)) * tz
	return h00 + (h11 - _h(ix, iz + 1)) * tx + (_h(ix, iz + 1) - h00) * tz


## Altura de la superficie del lago, o -INF fuera de él.
func nivel_agua_en(x: float, z: float) -> float:
	var lado := LAGO_RADIO * 1.7
	return altura_agua if absf(x - LAGO_CENTRO.x) < lado and absf(z - LAGO_CENTRO.y) < lado else -INF


## Normal aproximada del terreno (para la pendiente).
func normal_en(x: float, z: float) -> Vector3:
	var dx := altura_en(x + 0.5, z) - altura_en(x - 0.5, z)
	var dz := altura_en(x, z + 0.5) - altura_en(x, z - 0.5)
	return Vector3(-dx, 1.0, -dz).normalized()


## 0 = prado abierto, 1 = bosque cerrado.
func densidad_bosque(x: float, z: float) -> float:
	var b := _suave(-0.05, 0.35, _ruido_bosque.get_noise_2d(x, z))
	b = maxf(b, _suave(-20.0, -35.0, z) * 0.6)                      # bosque de pinos en la subida
	b *= _suave(CLARO_RADIO + 4.0, CLARO_RADIO + 16.0, Vector2(x, z).length())  # el claro queda abierto
	return b


# =========================================================
# TERRENO Y AGUA
# =========================================================

func _color_suelo(x: float, z: float, h: float, pendiente: float) -> Color:
	var var_c := 1.0 + _ruido_detalle.get_noise_2d(x * 3.0, z * 3.0) * 0.08
	var c: Color
	if h < altura_agua + 0.5:
		c = Color(0.72, 0.66, 0.47)                                      # arena
	elif h > 17.0:
		c = Color(0.92, 0.94, 0.97)                                      # nieve
	elif pendiente < 0.78 or h > 11.0:
		c = Color(0.43, 0.42, 0.4)                                       # roca
	else:
		var prado := Color(0.38, 0.56, 0.22)
		var bosque := Color(0.24, 0.34, 0.15)
		c = prado.lerp(bosque, densidad_bosque(x, z))
		# tierra pisada alrededor de la fogata
		c = c.lerp(Color(0.42, 0.34, 0.23), _suave(5.0, 2.5, Vector2(x, z).length()))
		# hierba seca cerca de la arena
		c = c.lerp(Color(0.55, 0.55, 0.3), _suave(altura_agua + 1.2, altura_agua + 0.5, h))
	return Color(c.r * var_c, c.g * var_c, c.b * var_c)


func _crear_terreno() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mitad := tamano / 2
	for iz in _n:
		for ix in _n:
			var x := float(ix - mitad)
			var z := float(iz - mitad)
			var h := _h(ix, iz)
			st.set_color(_color_suelo(x, z, h, normal_en(x, z).y))
			st.set_uv(Vector2(ix, iz) * 0.25)
			st.add_vertex(Vector3(x, h, z))
	for iz in tamano:
		for ix in tamano:
			var a := iz * _n + ix
			var b := a + 1
			var c := a + _n
			var d := c + 1
			st.add_index(a); st.add_index(b); st.add_index(d)
			st.add_index(a); st.add_index(d); st.add_index(c)
	st.generate_normals()
	var malla := st.commit()

	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95

	var cuerpo := StaticBody3D.new()
	cuerpo.name = "Terreno"
	cuerpo.add_to_group("terreno")
	add_child(cuerpo)

	var vista := MeshInstance3D.new()
	vista.mesh = malla
	vista.material_override = mat
	cuerpo.add_child(vista)

	var forma := HeightMapShape3D.new()
	forma.map_width = _n
	forma.map_depth = _n
	forma.map_data = _alturas
	var col := CollisionShape3D.new()
	col.shape = forma
	cuerpo.add_child(col)


func _crear_agua() -> void:
	var plano := PlaneMesh.new()
	plano.size = Vector2(LAGO_RADIO * 3.4, LAGO_RADIO * 3.4)
	plano.subdivide_width = 24
	plano.subdivide_depth = 24

	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 color_hondo : source_color = vec4(0.06, 0.2, 0.28, 0.9);
uniform vec4 color_claro : source_color = vec4(0.25, 0.55, 0.6, 0.6);
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(TIME * 1.2 + wp.x * 0.6) * 0.04 + cos(TIME * 0.9 + wp.z * 0.5) * 0.04;
}
void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec4 c = mix(color_hondo, color_claro, fres);
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ROUGHNESS = 0.05;
	METALLIC = 0.1;
	SPECULAR = 0.7;
}
"""
	mat.shader = sh

	var agua := MeshInstance3D.new()
	agua.name = "Lago"
	agua.mesh = plano
	agua.material_override = mat
	agua.position = Vector3(LAGO_CENTRO.x, altura_agua, LAGO_CENTRO.y)
	add_child(agua)


# =========================================================
# COLOCACIÓN
# =========================================================

func _libre(p: Vector2, radio: float) -> bool:
	var celda := Vector2i(floori(p.x / 4.0), floori(p.y / 4.0))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for otro in _ocupado.get(celda + Vector2i(dx, dz), []):
				if p.distance_to(otro[0]) < radio + float(otro[1]):
					return false
	return true


func _ocupar(p: Vector2, radio: float) -> void:
	var celda := Vector2i(floori(p.x / 4.0), floori(p.y / 4.0))
	if not _ocupado.has(celda):
		_ocupado[celda] = []
	_ocupado[celda].append([p, radio])


func _punto_al_azar(limite: float = BORDE - 2.0) -> Vector2:
	return Vector2(_rng.randf_range(-limite, limite), _rng.randf_range(-limite, limite))


## ¿Se puede poner algo aquí? (no en el agua, ni en pendientes fuertes, ni sobre la nieve)
func _suelo_valido(p: Vector2, pendiente_min: float = 0.8, altura_max: float = 15.0) -> bool:
	var h := altura_en(p.x, p.y)
	return h > altura_agua + 0.6 and h < altura_max and normal_en(p.x, p.y).y > pendiente_min


func _poblar_recursos() -> void:
	var contenedor := Node3D.new()
	contenedor.name = "Recursos"
	add_child(contenedor)

	# Variantes de malla compartidas (no hace falta una malla por árbol).
	var pinos: Array[Mesh] = []
	var robles: Array[Mesh] = []
	var piedras: Array[Mesh] = []
	for i in 4:
		pinos.append(MallasNaturaleza.pino(0.85 + i * 0.12, i))
		robles.append(MallasNaturaleza.roble(0.85 + i * 0.1, i))
		piedras.append(MallasNaturaleza.roca(0.8 + i * 0.2, i))
	var tocon := MallasNaturaleza.tocon()
	var arb_lleno := MallasNaturaleza.arbusto(true, 1)
	var arb_vacio := MallasNaturaleza.arbusto(false, 1)

	# --- Árboles ---
	var puestos := 0
	var intentos := 0
	while puestos < arboles and intentos < arboles * 40:
		intentos += 1
		var p := _punto_al_azar()
		var bosque := densidad_bosque(p.x, p.y)
		if p.length() < CLARO_RADIO + 1.0 or _rng.randf() > 0.08 + bosque * 0.92 \
		or not _suelo_valido(p) or not _libre(p, 2.2):
			continue
		var es_pino := bosque > 0.55 or p.y < -18.0 or _rng.randf() < 0.3
		var r := Recurso.new()
		var idx := _rng.randi() % 4
		var forma := CylinderShape3D.new()
		forma.radius = 0.35
		forma.height = 3.0
		r.configurar("arbol", pinos[idx] if es_pino else robles[idx], forma, Vector3(0, 1.5, 0), tocon)
		r.vida_max = 40.0 + idx * 10.0
		r.botin = {"madera": [2, 3], "resina": [0, 1]} if es_pino else {"madera": [3, 4]}
		r.herramienta_ideal = "hacha"
		_poner(contenedor, r, p, _rng.randf() * TAU)
		_ocupar(p, 2.2)
		puestos += 1

	# --- Rocas (más en las tierras altas) ---
	puestos = 0
	intentos = 0
	while puestos < rocas and intentos < rocas * 200:
		intentos += 1
		var p := _punto_al_azar()
		var prob := 0.3 + _suave(-10.0, -40.0, p.y) * 0.7
		if _rng.randf() > prob or Vector2(p).length() < CLARO_RADIO or not _suelo_valido(p, 0.55, 19.0) or not _libre(p, 2.5):
			continue
		var r := Recurso.new()
		var idx := _rng.randi() % 4
		r.configurar("roca", piedras[idx], piedras[idx].create_convex_shape(), Vector3.ZERO)
		r.vida_max = 60.0 + idx * 20.0
		r.botin = {"piedra": [3, 5], "silex": [0, 1]}
		r.herramienta_ideal = "pico"
		r.multiplicador_otra = 0.3
		r.tiempo_reaparecer = 600.0
		_poner(contenedor, r, p, _rng.randf() * TAU)
		_ocupar(p, 2.5)
		puestos += 1

	# --- Arbustos de bayas (anillo alrededor del claro y bordes del bosque) ---
	puestos = 0
	intentos = 0
	while puestos < arbustos and intentos < arbustos * 60:
		intentos += 1
		var p := _punto_al_azar(50.0)
		var d := p.length()
		var prob := _suave(CLARO_RADIO - 2.0, CLARO_RADIO + 4.0, d) * (1.0 - _suave(30.0, 50.0, d) * 0.7)
		if _rng.randf() > prob or not _suelo_valido(p) or not _libre(p, 1.5):
			continue
		var r := Recurso.new()
		var forma := SphereShape3D.new()
		forma.radius = 0.6
		r.configurar("arbusto", arb_lleno, forma, Vector3(0, 0.45, 0), arb_vacio)
		r.vida_max = 1.0
		r.botin = {"bayas": [2, 4]}
		r.herramienta_ideal = ""
		r.tiempo_reaparecer = 180.0
		_poner(contenedor, r, p, _rng.randf() * TAU)
		_ocupar(p, 1.5)
		puestos += 1

	# --- Ramas y piedras sueltas (nivel 0: cerca de la base y bajo los árboles) ---
	_esparcir_sueltos(contenedor, "rama", ramas_sueltas)
	_esparcir_sueltos(contenedor, "piedra", piedras_sueltas)
	_esparcir_sueltos(contenedor, "setas", setas)
	_recursos = contenedor


func _esparcir_sueltos(contenedor: Node3D, tipo: String, cantidad: int, lejos_de: Vector2 = Vector2.INF) -> int:
	var puestos := 0
	var intentos := 0
	while puestos < cantidad and intentos < cantidad * 50:
		intentos += 1
		var p := _punto_al_azar(55.0)
		var d := p.length()
		# Más probable cerca de la base; las ramas también bajo el bosque.
		var prob := (1.0 - _suave(8.0, 45.0, d)) * 0.8 + 0.1
		if tipo == "rama":
			prob += densidad_bosque(p.x, p.y) * 0.4
		elif tipo == "setas":
			# Solo en la sombra del bosque: hay que salir de la base a buscarlas.
			prob = densidad_bosque(p.x, p.y) * 1.2 - 0.25
			if d < CLARO_RADIO:
				prob = 0.0
		if d < 4.0 or _rng.randf() > prob or not _suelo_valido(p, 0.75) or not _libre(p, 0.8):
			continue
		if lejos_de != Vector2.INF and p.distance_to(lejos_de) < 20.0:
			continue
		var r := Recogible.crear(tipo, 1, false)
		r.retraso_recoger = 0.0
		_poner(contenedor, r, p, _rng.randf() * TAU)
		_ocupar(p, 0.8)
		puestos += 1
	return puestos


var _recursos: Node3D


## Contenedor de recursos y objetos sueltos (lo usa el guardado para recrear los objetos).
func contenedor_recursos() -> Node3D:
	return _recursos


## Repone ramas, piedras y setas sueltas hasta la cantidad inicial, nunca cerca del jugador.
func _rebrotar_sueltos() -> void:
	if _recursos == null:
		return
	var cuenta := {"rama": 0, "piedra": 0, "setas": 0}
	for r in get_tree().get_nodes_in_group("recogibles"):
		var rec := r as Recogible
		if rec and not rec.flotante and cuenta.has(rec.tipo):
			cuenta[rec.tipo] += 1
	var jugador := get_tree().get_first_node_in_group("jugador") as Node3D
	var pos_j := Vector2(jugador.global_position.x, jugador.global_position.z) if jugador else Vector2.INF
	var objetivo := {"rama": ramas_sueltas, "piedra": piedras_sueltas, "setas": setas}
	for tipo in cuenta:
		var faltan: int = objetivo[tipo] - cuenta[tipo]
		if faltan > 0:
			# Poco a poco: como mucho un cuarto de lo que falta en cada rebrote.
			_esparcir_sueltos(_recursos, tipo, maxi(1, faltan / 4), pos_j)


func _poner(contenedor: Node3D, nodo: Node3D, p: Vector2, giro: float) -> void:
	nodo.position = Vector3(p.x, altura_en(p.x, p.y) - 0.05, p.y)
	nodo.rotation.y = giro
	contenedor.add_child(nodo)


# =========================================================
# DECORACIÓN
# =========================================================

## Lado de cada trozo de hierba. Cada trozo se dibuja solo si está a la vista y cerca.
const TROZO_HIERBA := 16.0

## Material compartido de hierba y flores (el nivel de calidad cambia su distancia).
var material_hierba: ShaderMaterial
## Todos los trozos de hierba y flores (MultiMeshInstance3D), para la calidad gráfica.
var trozos_hierba: Array[MultiMeshInstance3D] = []


static func material_viento() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled;
uniform float viento = 0.14;
// Más allá de esta distancia la hierba no se dibuja; antes se encoge poco a poco (sin saltos).
uniform float distancia_fin = 45.0;
void vertex() {
	vec3 base = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float d = distance(base, CAMERA_POSITION_WORLD);
	VERTEX *= 1.0 - smoothstep(distancia_fin * 0.65, distancia_fin, d);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float s = sin(TIME * 1.7 + wp.x * 0.35 + wp.z * 0.21);
	VERTEX.x += s * viento * VERTEX.y;
	VERTEX.z += cos(TIME * 1.3 + wp.x * 0.18) * viento * 0.6 * VERTEX.y;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.9;
	BACKLIGHT = vec3(0.25);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func _crear_hierba_y_flores() -> void:
	var mat := material_viento()
	material_hierba = mat

	var transformaciones: Array[Transform3D] = []
	var colores: Array[Color] = []
	var intentos := 0
	while transformaciones.size() < matas_hierba and intentos < matas_hierba * 3:
		intentos += 1
		var p := _punto_al_azar(BORDE)
		var h := altura_en(p.x, p.y)
		if h < altura_agua + 0.7 or h > 10.5 or normal_en(p.x, p.y).y < 0.8 or p.length() < 3.5:
			continue
		var bosque := densidad_bosque(p.x, p.y)
		if _rng.randf() < bosque * 0.6:
			continue
		var esc := _rng.randf_range(0.7, 1.4)
		var xf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(esc, esc * _rng.randf_range(0.8, 1.3), esc)),
			Vector3(p.x, h - 0.03, p.y))
		transformaciones.append(xf)
		var verde := Color(0.36, 0.58, 0.2).lerp(Color(0.22, 0.38, 0.14), bosque)
		colores.append(verde.lerp(Color(0.6, 0.62, 0.28), _rng.randf() * 0.3))
	_multimalla("Hierba", MallasNaturaleza.hierba(), mat, transformaciones, colores)

	transformaciones = []
	colores = []
	var paleta := [Color(0.95, 0.9, 0.3), Color(0.95, 0.95, 0.95), Color(0.65, 0.4, 0.9), Color(0.95, 0.45, 0.4), Color(0.4, 0.6, 1.0)]
	intentos = 0
	while transformaciones.size() < flores and intentos < flores * 6:
		intentos += 1
		var p := _punto_al_azar(50.0)
		var h := altura_en(p.x, p.y)
		if h < altura_agua + 0.8 or h > 8.0 or densidad_bosque(p.x, p.y) > 0.3 or p.length() < 5.0:
			continue
		# Flores en manchas: solo donde un ruido lo permite.
		if _ruido_detalle.get_noise_2d(p.x * 0.4, p.y * 0.4) < 0.1:
			continue
		var esc := _rng.randf_range(0.8, 1.3)
		transformaciones.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * esc), Vector3(p.x, h - 0.02, p.y)))
		colores.append(paleta[_rng.randi() % paleta.size()])
	_multimalla("Flores", MallasNaturaleza.flor(), mat, transformaciones, colores)


## Reparte las matas en trozos de TROZO_HIERBA m. Así la cámara solo dibuja los trozos que ve y
## los cercanos, en vez de las 26.000 matas de todo el mapa en cada frame.
func _multimalla(nombre: String, malla: Mesh, mat: Material, xfs: Array[Transform3D], colores: Array[Color]) -> void:
	var grupo := Node3D.new()
	grupo.name = nombre
	add_child(grupo)
	var por_trozo := {}
	for i in xfs.size():
		var o := xfs[i].origin
		var clave := Vector2i(floori(o.x / TROZO_HIERBA), floori(o.z / TROZO_HIERBA))
		if not por_trozo.has(clave):
			por_trozo[clave] = []
		por_trozo[clave].append(i)
	for clave in por_trozo:
		var indices: Array = por_trozo[clave]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = malla
		mm.instance_count = indices.size()
		# Las matas ya están en orden aleatorio: mostrar solo las N primeras = menos densidad.
		for k in indices.size():
			mm.set_instance_transform(k, xfs[indices[k]])
			mm.set_instance_color(k, colores[indices[k]])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%d_%d" % [nombre, clave.x, clave.y]
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		grupo.add_child(mmi)
		trozos_hierba.append(mmi)
	aplicar_hierba(Calidad.actual())


## Densidad (0-1) y distancia de la hierba según la calidad gráfica.
func aplicar_hierba(ajustes: Dictionary) -> void:
	var dist: float = ajustes["hierba_distancia"]
	if material_hierba:
		material_hierba.set_shader_parameter("distancia_fin", dist)
	for mmi in trozos_hierba:
		var mm := mmi.multimesh
		mm.visible_instance_count = int(mm.instance_count * float(ajustes["hierba_densidad"]))
		# Se descarta el trozo entero un poco más allá (mitad de la diagonal del trozo).
		mmi.visibility_range_end = dist + TROZO_HIERBA * 0.75


func _crear_fogata(pos: Vector3) -> void:
	var fogata := StaticBody3D.new()
	fogata.name = "Fogata"
	fogata.position = pos
	Estaciones.armar_fogata(fogata)
	add_child(fogata)
	_ocupar(Vector2(pos.x, pos.z), 3.0)


## Banco de trabajo junto a la fogata: estación para fabricar herramientas y armas.
func _crear_banco(p: Vector2) -> void:
	var banco := StaticBody3D.new()
	banco.name = "BancoTrabajo"
	banco.position = Vector3(p.x, altura_en(p.x, p.y), p.y)
	# Mirando hacia la fogata
	banco.rotation.y = atan2(-p.x, -p.y)
	Estaciones.armar_banco(banco)
	add_child(banco)
	_ocupar(p, 2.2)


func _crear_circulo_piedras() -> void:
	var centro := PIEDRAS_CIRCULO
	var contenedor := Node3D.new()
	contenedor.name = "CirculoDePiedras"
	add_child(contenedor)
	for i in 7:
		var ang := float(i) / 7.0 * TAU
		var p := centro + Vector2(cos(ang), sin(ang)) * 6.0
		var alto := 2.6 + float(i % 3) * 0.6
		var cuerpo := StaticBody3D.new()
		cuerpo.position = Vector3(p.x, altura_en(p.x, p.y), p.y)
		cuerpo.rotation.y = -ang
		var vista := MeshInstance3D.new()
		vista.mesh = MallasNaturaleza.piedra_erguida(alto, i)
		cuerpo.add_child(vista)
		var forma := BoxShape3D.new()
		forma.size = Vector3(0.9, alto, 0.6)
		var col := CollisionShape3D.new()
		col.shape = forma
		col.position.y = alto * 0.5 - 0.2
		cuerpo.add_child(col)
		contenedor.add_child(cuerpo)
		_ocupar(p, 1.5)
	# Altar en el centro.
	var altar := MeshInstance3D.new()
	altar.mesh = MallasNaturaleza.roca(0.9, 7)
	altar.position = Vector3(centro.x, altura_en(centro.x, centro.y) - 0.1, centro.y)
	altar.scale = Vector3(1.0, 0.5, 1.0)
	contenedor.add_child(altar)
	_ocupar(centro, 2.5)


# =========================================================
# JUGADOR Y ENEMIGOS
# =========================================================

func _colocar_jugador() -> void:
	var jugador := get_node_or_null("Jugador") as Node3D
	if jugador == null:
		return
	var p := Vector3(0.0, 0.0, 6.0)
	p.y = altura_en(p.x, p.z) + 1.6
	jugador.global_position = p
	if "materiales_ilimitados" in jugador:
		jugador.set("materiales_ilimitados", materiales_ilimitados)
	if "posicion_inicial" in jugador:
		jugador.set("posicion_inicial", p)


func _colocar_enemigos() -> void:
	var contenedor := Node3D.new()
	contenedor.name = "Enemigos"
	add_child(contenedor)
	# Dos muñecos junto a la base para probar herramientas y armas.
	for p in [Vector2(6.0, -4.0), Vector2(-6.0, -4.0)]:
		_poner_enemigo(contenedor, escena_muneco, p)
	# Enemigos lejos de la base: bandidos en las tierras altas, un acechador en el bosque.
	for p in [Vector2(-12.0, -40.0), Vector2(8.0, -46.0)]:
		_poner_enemigo(contenedor, escena_bandido, p)
	_poner_enemigo(contenedor, escena_acechador, Vector2(-40.0, 18.0))
	# Un animal de cada, para verlos y cazarlos.
	for a: Array in [["ciervo", Vector2(16.0, 14.0)], ["camelido", Vector2(-16.0, 12.0)], ["ave", Vector2(9.0, 16.0)], ["ave", Vector2(12.0, 18.0)], ["foca", Vector2(-14.0, -10.0)]]:
		_poner_enemigo(contenedor, load("res://animales/%s.tscn" % a[0]), a[1])
	# Acorazado (modelo con esqueleto): cerca de la base, al norte, para verlo de prueba.
	_poner_enemigo(contenedor, escena_acorazado, Vector2(0.0, -22.0))


func _poner_enemigo(contenedor: Node3D, escena: PackedScene, p: Vector2) -> void:
	if escena == null:
		return
	var e := escena.instantiate() as Node3D
	e.position = Vector3(p.x, altura_en(p.x, p.y) + 0.2, p.y)
	contenedor.add_child(e)
