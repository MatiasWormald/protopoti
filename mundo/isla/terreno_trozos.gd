class_name TerrenoTrozos
extends Node3D
## Terreno de una isla dividido en trozos. Solo existen los cercanos a `objetivo`:
## se calculan en hilos aparte y se borran al alejarse. Los lejanos tienen menos detalle,
## y solo los de alrededor tienen colisión.

const LADO := 64.0
## Metros entre vértices según el detalle (0 = cerca).
const PASOS: Array[int] = [1, 2, 4, 8]
## Hasta cuántos trozos de distancia se usa cada detalle (el último, hasta el final).
const ALCANCE: Array[int] = [1, 2, 4]
const RADIO_COLISION := 1
## Pocos a propósito: con más, los cálculos le quitan procesador al juego y hay tirones.
const HILOS := 2
## Con la pantalla de carga puesta no hay tirones que evitar.
const HILOS_CARGA := 5
## Trozos terminados que se montan por frame: montar muchos a la vez da tirones.
const MONTAR_POR_FRAME := 2
## El centro solo cambia al salirse del trozo por este margen (evita rehacer al ir y venir).
const MARGEN := 8.0

const ARENA := Color(0.78, 0.7, 0.5)
const FONDO := Color(0.3, 0.3, 0.24)

var mapa: MapaBiomas
var objetivo: Node3D
## Vegetación y enemigos (opcional).
var vida: VidaIsla
## Distancia de visión, en trozos.
var radio_vista := 6
## Veces que hubo que calcular el suelo en el momento (debería pasar solo al saltar lejos).
var rescates := 0
var cargando_mundo := false

var _material: ShaderMaterial
var _centro := Vector2i(1 << 20, 0)
var _vivos := {}        # Vector2i -> {nodo, detalle, colision}
var _pendientes: Array[Vector2i] = []
var _en_curso := {}     # Vector2i -> {tarea, detalle}
var _listos: Array[Dictionary] = []
var _mutex := Mutex.new()


func _ready() -> void:
	add_to_group("terreno_trozos")
	_material = ShaderMaterial.new()
	_material.shader = preload("res://shaders/terrain_biome_blend.gdshader")
	_material.set_shader_parameter("detail_map", preload("res://shaders/textures/terrain_detail.png"))
	_material.set_shader_parameter("rock_map", preload("res://shaders/textures/terrain_rock.png"))


func _exit_tree() -> void:
	for c in _en_curso:
		WorkerThreadPool.wait_for_task_completion(_en_curso[c]["tarea"])
	_en_curso.clear()


func aplicar_calidad(ajustes: Dictionary) -> void:
	radio_vista = ajustes["trozos_vista"]
	_material.set_shader_parameter("rock_normal_strength", 0.5 if ajustes["roca_detallada"] else 0.0)
	if _centro.x != 1 << 20:
		_replanificar()


static func trozo_de(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / LADO), floori(p.z / LADO))


func detalle_para(c: Vector2i) -> int:
	var d := _distancia(c)
	for i in ALCANCE.size():
		if d <= ALCANCE[i]:
			return i
	return PASOS.size() - 1


func _distancia(c: Vector2i) -> int:
	return maxi(absi(c.x - _centro.x), absi(c.y - _centro.y))


func cargando() -> bool:
	return not (_pendientes.is_empty() and _en_curso.is_empty())


## True mientras falte algún trozo de los que se ven de cerca.
func cargando_cerca() -> bool:
	if objetivo and maxi(absi(trozo_de(objetivo.global_position).x - _centro.x), absi(trozo_de(objetivo.global_position).y - _centro.y)) > 1:
		return true
	for c: Vector2i in _pendientes + _en_curso.keys():
		if _distancia(c) <= 3:
			return true
	return false


func numero_de_trozos() -> int:
	return _vivos.size()


# =========================================================
# QUÉ TROZOS HACEN FALTA
# =========================================================

func _process(_delta: float) -> void:
	if mapa == null or objetivo == null:
		return
	_recoger()
	var p := objetivo.global_position
	var medio := (Vector2(_centro) + Vector2(0.5, 0.5)) * LADO
	if maxf(absf(p.x - medio.x), absf(p.z - medio.y)) > LADO / 2.0 + MARGEN:
		_centro = trozo_de(p)
		_replanificar()
	_lanzar()


## El suelo bajo el objetivo tiene que existir siempre, también tras reaparecer lejos:
## si falta, se calcula en el momento aunque cueste un tirón.
func _physics_process(_delta: float) -> void:
	if mapa and objetivo:
		asegurar_suelo(objetivo.global_position)


func asegurar_suelo(p: Vector3) -> void:
	var c := trozo_de(p)
	if _vivos.has(c) and _vivos[c]["colision"]:
		return
	rescates += 1
	_montar(calcular(c, 0))


func _replanificar() -> void:
	var nuevos: Array[Vector2i] = []
	for dz in range(-radio_vista, radio_vista + 1):
		for dx in range(-radio_vista, radio_vista + 1):
			if Vector2(dx, dz).length() > radio_vista + 0.5:
				continue
			var c := _centro + Vector2i(dx, dz)
			if not _vivos.has(c) or _vivos[c]["detalle"] != detalle_para(c):
				nuevos.append(c)
	# Primero lo más cercano.
	var centro := _centro
	nuevos.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a - centro).length_squared() < (b - centro).length_squared())
	_pendientes = nuevos
	for c: Vector2i in _vivos.keys():
		if Vector2(c - _centro).length() > radio_vista + 1.5:
			(_vivos[c]["nodo"] as Node).queue_free()
			_vivos.erase(c)
			if vida:
				vida.olvidar(c)


func _lanzar() -> void:
	var i := 0
	while _en_curso.size() < (HILOS_CARGA if cargando_mundo else HILOS) and i < _pendientes.size():
		var c := _pendientes[i]
		if _en_curso.has(c):
			i += 1
			continue
		_pendientes.remove_at(i)
		var detalle := detalle_para(c)
		_en_curso[c] = {"tarea": WorkerThreadPool.add_task(_trabajo.bind(c, detalle))}


func _trabajo(c: Vector2i, detalle: int) -> void:
	var datos := calcular(c, detalle)
	_mutex.lock()
	_listos.append(datos)
	_mutex.unlock()


func _recoger() -> void:
	for n in MONTAR_POR_FRAME:
		_mutex.lock()
		var datos: Dictionary = {} if _listos.is_empty() else _listos.pop_front()
		_mutex.unlock()
		if datos.is_empty():
			return
		var c: Vector2i = datos["trozo"]
		WorkerThreadPool.wait_for_task_completion(_en_curso[c]["tarea"])
		_en_curso.erase(c)
		if Vector2(c - _centro).length() > radio_vista + 1.5:
			continue
		# El jugador se movió mientras se calculaba: si ya pide otro detalle, se repite.
		if datos["detalle"] != detalle_para(c) and not _pendientes.has(c):
			_pendientes.push_front(c)
		# No cambiar suelo firme por una versión sin colisión si el objetivo sigue encima.
		if _vivos.has(c) and _vivos[c]["colision"] and not datos["detalle"] == 0 and _distancia(c) <= RADIO_COLISION:
			continue
		_montar(datos)


# =========================================================
# CONSTRUIR UN TROZO
# =========================================================

## Solo cuentas, sin tocar la escena: se puede llamar desde cualquier hilo.
func calcular(c: Vector2i, detalle: int) -> Dictionary:
	var paso := PASOS[detalle]
	var n := int(LADO) / paso + 1
	var origen := Vector2(c) * LADO
	# Una fila de más por cada lado, para que las normales casen entre trozos.
	var m := n + 2
	var alturas := PackedFloat32Array()
	alturas.resize(m * m)
	for iz in m:
		for ix in m:
			alturas[iz * m + ix] = mapa.altura(origen.x + (ix - 1) * paso, origen.y + (iz - 1) * paso)

	var vertices := PackedVector3Array()
	var normales := PackedVector3Array()
	var colores := PackedColorArray()
	# Extra para el shader: color de la roca y tipo de superficie.
	var rocas := PackedByteArray()
	var tipos := PackedByteArray()
	for iz in n:
		for ix in n:
			var k := (iz + 1) * m + ix + 1
			var h := alturas[k]
			var normal := Vector3(alturas[k - 1] - alturas[k + 1], 2.0 * paso, alturas[k - m] - alturas[k + m]).normalized()
			vertices.append(Vector3(ix * paso, h, iz * paso))
			normales.append(normal)
			var suelo := mapa.suelo_en(origen.x + ix * paso, origen.y + iz * paso)
			colores.append(_mojar(suelo[0], origen.x + ix * paso, origen.y + iz * paso, h))
			_bytes(rocas, suelo[1])
			_bytes(tipos, suelo[2])

	var indices := PackedInt32Array()
	for iz in n - 1:
		for ix in n - 1:
			var a := iz * n + ix
			indices.append_array([a, a + 1, a + n + 1, a, a + n + 1, a + n])
	_faldon(n, paso, vertices, normales, colores, rocas, tipos, indices)

	var mallado := []
	mallado.resize(Mesh.ARRAY_MAX)
	mallado[Mesh.ARRAY_VERTEX] = vertices
	mallado[Mesh.ARRAY_NORMAL] = normales
	mallado[Mesh.ARRAY_COLOR] = colores
	mallado[Mesh.ARRAY_CUSTOM0] = rocas
	mallado[Mesh.ARRAY_CUSTOM1] = tipos
	mallado[Mesh.ARRAY_INDEX] = indices

	var colision := PackedFloat32Array()
	if detalle == 0:
		colision.resize(n * n)
		for i in n * n:
			colision[i] = vertices[i].y
	return {"trozo": c, "detalle": detalle, "malla": mallado, "colision": colision,
		"vida": vida.calcular(c, detalle) if vida else {}}


## Cortina hacia abajo en los cuatro bordes: tapa las rendijas entre trozos de distinto detalle.
func _faldon(n: int, paso: int, vertices: PackedVector3Array, normales: PackedVector3Array,
		colores: PackedColorArray, rocas: PackedByteArray, tipos: PackedByteArray, indices: PackedInt32Array) -> void:
	var bajada := Vector3(0, 1.0 + paso * 1.5, 0)
	for borde in 4:
		var base := vertices.size()
		for i in n:
			var k: int = [i, (n - 1) * n + i, i * n, i * n + n - 1][borde]
			vertices.append(vertices[k] - bajada)
			normales.append(normales[k])
			colores.append(colores[k])
			rocas.append_array(rocas.slice(k * 4, k * 4 + 4))
			tipos.append_array(tipos.slice(k * 4, k * 4 + 4))
			if i > 0:
				var k0: int = [i - 1, (n - 1) * n + i - 1, (i - 1) * n, (i - 1) * n + n - 1][borde]
				var b0 := base + i - 1
				var b1 := base + i
				# Por las dos caras, para no depender del lado desde el que se mire.
				indices.append_array([k0, k, b1, k0, b1, b0, k0, b1, k, k0, b0, b1])


static func _bytes(datos: PackedByteArray, c: Color) -> void:
	datos.append(c.r8)
	datos.append(c.g8)
	datos.append(c.b8)
	datos.append(c.a8)


## Arena en la playa y fondo oscuro bajo el agua.
func _mojar(c: Color, x: float, z: float, h: float) -> Color:
	if h < 1.4 and mapa.distancia(x, z) > 0.84:
		c = c.lerp(ARENA, smoothstep(1.4, 0.7, h))
	return c.lerp(FONDO, smoothstep(0.0, -2.5, h) * 0.8)


func _montar(datos: Dictionary) -> void:
	var c: Vector2i = datos["trozo"]
	if _vivos.has(c):
		(_vivos[c]["nodo"] as Node).queue_free()
	var malla := ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, datos["malla"], [], {},
		(Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		| (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	var con_colision: bool = datos["detalle"] == 0

	var nodo := StaticBody3D.new()
	nodo.name = "Trozo_%d_%d" % [c.x, c.y]
	nodo.position = Vector3(c.x * LADO, 0, c.y * LADO)
	if con_colision:
		nodo.add_to_group("terreno")
		var forma := HeightMapShape3D.new()
		forma.map_width = int(LADO) + 1
		forma.map_depth = int(LADO) + 1
		forma.map_data = datos["colision"]
		var col := CollisionShape3D.new()
		col.shape = forma
		col.position = Vector3(LADO / 2.0, 0, LADO / 2.0)
		nodo.add_child(col)
	var vista := MeshInstance3D.new()
	vista.mesh = malla
	vista.material_override = _material
	if datos["detalle"] >= 2:
		vista.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nodo.add_child(vista)
	add_child(nodo, true)
	if vida:
		vida.montar(c, datos["detalle"], datos["vida"], nodo)
	_vivos[c] = {"nodo": nodo, "detalle": datos["detalle"], "colision": con_colision}
