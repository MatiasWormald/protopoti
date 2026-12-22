class_name HierbaIsla
extends Node3D
## Alfombra de hierba y flores que sigue al jugador, en celdas de 16 m calculadas en hilos.
## Las celdas que quedan atrás se reutilizan para las nuevas: no se crean nodos al andar.

const CELDA := 16.0
const MATAS := 420
const FLORES := 40
const HILOS := 1
const PALETA: Array[Color] = [Color(0.95, 0.85, 0.25), Color(0.95, 0.95, 0.95), Color(0.65, 0.4, 0.9), Color(0.95, 0.4, 0.35)]

var mapa: MapaBiomas
var jugador: Node3D
var distancia := 42.0
var densidad := 0.7

var _material: ShaderMaterial
var _malla_hierba: Mesh
var _malla_flor: Mesh
var _celdas := {}      # Vector2i -> [hierba, flores] (MultiMeshInstance3D)
var _libres: Array = []
var _en_curso := {}    # Vector2i -> tarea
var _listas: Array[Dictionary] = []
var _mutex := Mutex.new()
var _version := 0


func _ready() -> void:
	_material = GeneradorMundo.material_viento()
	_malla_hierba = MallasNaturaleza.hierba()
	_malla_flor = MallasNaturaleza.flor()


func _exit_tree() -> void:
	for c: Vector2i in _en_curso:
		WorkerThreadPool.wait_for_task_completion(_en_curso[c])
	_en_curso.clear()


func aplicar_calidad(ajustes: Dictionary) -> void:
	distancia = ajustes["hierba_distancia"]
	densidad = ajustes["hierba_densidad"]
	_material.set_shader_parameter("distancia_fin", distancia)
	_version += 1
	for c: Vector2i in _celdas.keys():
		_soltar(c)


func cargando() -> bool:
	return not _en_curso.is_empty()


func _soltar(c: Vector2i) -> void:
	for mmi: MultiMeshInstance3D in _celdas[c]:
		mmi.visible = false
	_libres.append(_celdas[c])
	_celdas.erase(c)


static func _medio(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * CELDA


func _process(_delta: float) -> void:
	if jugador == null:
		return
	_recoger()
	var p := Vector2(jugador.global_position.x, jugador.global_position.z)
	var alcance := distancia + CELDA * 0.75
	for c: Vector2i in _celdas.keys():
		if _medio(c).distance_to(p) > alcance + CELDA:
			_soltar(c)
	if _en_curso.size() >= HILOS:
		return
	# Primero la celda que falte más cerca.
	var centro := Vector2i((p / CELDA).floor())
	var radio := ceili(alcance / CELDA)
	var mejor := Vector2i.ZERO
	var mejor_d := INF
	for dz in range(-radio, radio + 1):
		for dx in range(-radio, radio + 1):
			var c := centro + Vector2i(dx, dz)
			if _celdas.has(c) or _en_curso.has(c):
				continue
			var d := _medio(c).distance_to(p)
			if d < alcance and d < mejor_d:
				mejor_d = d
				mejor = c
	if mejor_d < INF:
		_en_curso[mejor] = WorkerThreadPool.add_task(_trabajo.bind(mejor, densidad, _version))


func _trabajo(c: Vector2i, dens: float, version: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/hierba/%d/%d" % [mapa.semilla, c.x, c.y])
	var hierba := PackedFloat32Array()
	var flores := PackedFloat32Array()
	var origen := Vector2(c) * CELDA
	for k in int(MATAS * dens):
		var l := Vector2(rng.randf(), rng.randf()) * CELDA
		var x := origen.x + l.x
		var z := origen.y + l.y
		var tirada := rng.randf()
		var w := mapa.pesos(x, z)
		var cuanta := 0.0
		var florido := 0.0
		var color := Color(0, 0, 0)
		for i in w.size():
			var b := mapa.biomas[i]
			cuanta += w[i] * b.hierba
			florido += w[i] * b.flores
			color += b.color_hierba * w[i]
		if tirada > cuanta or x * x + z * z < 9.0 or mapa.en_ruina(x, z, 0.85) \
				or mapa.distancia_crater(x, z) < lerpf(MapaBiomas.CRATER_BORDE, MapaBiomas.CRATER_FIN + 2.0, rng.randf()):
			continue
		var h := mapa.altura(x, z)
		if h < 0.15 or absf(mapa.altura(x + 1.0, z) - h) > 0.65:
			continue
		var esc := rng.randf_range(0.8, 1.5)
		_anadir(hierba, l, h - 0.03, rng.randf() * TAU, esc, color.srgb_to_linear() * rng.randf_range(1.2, 1.75))
		if rng.randf() < florido * FLORES / MATAS:
			_anadir(flores, l + Vector2(0.2, 0.1), h - 0.02, rng.randf() * TAU, esc, PALETA[rng.randi() % PALETA.size()])
	_mutex.lock()
	_listas.append({"celda": c, "hierba": hierba, "flores": flores, "version": version})
	_mutex.unlock()


static func _anadir(datos: PackedFloat32Array, l: Vector2, y: float, giro: float, esc: float, color: Color) -> void:
	var co := cos(giro) * esc
	var si := sin(giro) * esc
	datos.append_array(PackedFloat32Array([co, 0.0, si, l.x, 0.0, esc, 0.0, y, -si, 0.0, co, l.y,
		color.r, color.g, color.b, 1.0]))


func _recoger() -> void:
	_mutex.lock()
	var lista: Dictionary = {} if _listas.is_empty() else _listas.pop_front()
	_mutex.unlock()
	if lista.is_empty():
		return
	var c: Vector2i = lista["celda"]
	WorkerThreadPool.wait_for_task_completion(_en_curso[c])
	_en_curso.erase(c)
	if lista["version"] != _version:
		return
	var par: Array = [_nuevo(_malla_hierba), _nuevo(_malla_flor)] if _libres.is_empty() else _libres.pop_back()
	for i in 2:
		var mmi: MultiMeshInstance3D = par[i]
		var datos: PackedFloat32Array = lista["hierba" if i == 0 else "flores"]
		mmi.visible = not datos.is_empty()
		mmi.position = Vector3(c.x * CELDA, 0, c.y * CELDA)
		mmi.multimesh.instance_count = datos.size() / 16
		if not datos.is_empty():
			mmi.multimesh.buffer = datos
	_celdas[c] = par


func _nuevo(malla: Mesh) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = malla
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mmi)
	return mmi
