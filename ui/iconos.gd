class_name Iconos
extends Node
## Genera los iconos del inventario renderizando cada objeto y arma una sola vez en un
## SubViewport fuera de pantalla. Así los iconos siempre coinciden con los modelos del juego
## (si cambias una malla o pones texturas, el icono cambia solo).
##
## Uso: Iconos.de("madera") -> Texture2D o null si aún no está listo.

signal listos

const TAM := 96

static var _cache: Dictionary[String, Texture2D] = {}
static var _instancia: Iconos

var _vp: SubViewport
var _camara: Camera3D
var _soporte: Node3D


static func de(id: String) -> Texture2D:
	return _cache.get(id)


## Crea el generador (una vez) colgando de `padre` y renderiza todos los iconos.
static func preparar(padre: Node) -> Iconos:
	if _instancia and is_instance_valid(_instancia):
		return _instancia
	_instancia = Iconos.new()
	_instancia.name = "Iconos"
	padre.add_child(_instancia)
	return _instancia


func _ready() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(TAM, TAM)
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)

	var entorno := Environment.new()
	entorno.background_mode = Environment.BG_CLEAR_COLOR
	entorno.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	entorno.ambient_light_color = Color(0.75, 0.75, 0.8)
	entorno.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = entorno
	_vp.add_child(we)

	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-45, -35, 0)
	luz.light_energy = 1.4
	_vp.add_child(luz)

	_camara = Camera3D.new()
	_camara.fov = 30.0
	_vp.add_child(_camara)

	_soporte = Node3D.new()
	_vp.add_child(_soporte)

	_generar.call_deferred()


func _generar() -> void:
	# Sin pantalla (pruebas sin ventana) no hay nada que renderizar.
	if DisplayServer.get_name() == "headless":
		listos.emit()
		return

	for obj in Catalogo.objetos():
		if _cache.has(obj.id):
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = MallasNaturaleza.objeto(obj.id)
		await _renderizar(obj.id, mi)

	for d in Catalogo.piezas():
		if not _cache.has(clave_pieza(d)):
			var mi := MeshInstance3D.new()
			mi.mesh = Planos.malla(d.celdas) if d.tipo == "plano" else Pieza.malla(d.tipo)
			await _renderizar(clave_pieza(d), mi, d.tipo in ["poste", "antorcha"])

	for arma in _todas_las_armas():
		var clave := "arma:" + arma.resource_path
		if _cache.has(clave) or arma.modelo == null:
			continue
		# Las armas son largas: en diagonal llenan mejor el icono.
		var raiz := Node3D.new()
		var modelo: Node3D = arma.modelo.instantiate()
		modelo.rotation = Vector3(0, deg_to_rad(-30), deg_to_rad(-45))
		if arma.escudo:
			# El escudo se ve de frente, algo girado.
			modelo.rotation = Vector3(deg_to_rad(-25), deg_to_rad(12), 0)
		raiz.add_child(modelo)
		await _renderizar(clave, raiz, true)
	listos.emit()


## Clave del icono de una pieza de construcción.
static func clave_pieza(d: DatosPieza) -> String:
	return "pieza:" + d.resource_path.get_file().get_basename()


func _todas_las_armas() -> Array[DatosArma]:
	var lista: Array[DatosArma] = []
	for archivo in ResourceLoader.list_directory("res://armas/"):
		if archivo.ends_with(".tres"):
			var a := load("res://armas/" + archivo) as DatosArma
			if a:
				lista.append(a)
	return lista


func _renderizar(clave: String, nodo: Node3D, alargado: bool = false) -> void:
	for h in _soporte.get_children():
		h.queue_free()
	_soporte.add_child(nodo)

	# Encuadre: la caja que envuelve todas las mallas, vista desde arriba en diagonal.
	var caja := _caja(nodo)
	var centro := caja.get_center()
	var radio := maxf(caja.size.length() * 0.5, 0.05)
	if alargado:
		# Objetos largos y finos: encuadrar por su lado mayor, no por la diagonal de la caja.
		radio = maxf(maxf(caja.size.x, caja.size.y), caja.size.z) * 0.5
	var distancia := radio / sin(deg_to_rad(_camara.fov * 0.5)) * 1.05
	var dir := Vector3(0.6, 0.75, 1.0).normalized()
	_camara.look_at_from_position(centro + dir * distancia, centro, Vector3.UP)
	_camara.near = maxf(distancia - radio * 2.0, 0.01)
	_camara.far = distancia + radio * 2.0

	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	if img and not img.is_empty():
		_cache[clave] = ImageTexture.create_from_image(img)


static func _caja(raiz: Node) -> AABB:
	var caja := AABB()
	var primera := true
	var pendientes: Array[Node] = [raiz]
	while not pendientes.is_empty():
		var n: Node = pendientes.pop_back()
		pendientes.append_array(n.get_children())
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var mi := n as MeshInstance3D
			var c := _transform_relativo(mi, raiz) * mi.mesh.get_aabb()
			caja = c if primera else caja.merge(c)
			primera = false
	return caja


static func _transform_relativo(n: Node3D, raiz: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var actual: Node = n
	while actual and actual != raiz:
		if actual is Node3D:
			xf = (actual as Node3D).transform * xf
		actual = actual.get_parent()
	if raiz is Node3D and raiz != n:
		xf = (raiz as Node3D).transform * xf
	return xf
