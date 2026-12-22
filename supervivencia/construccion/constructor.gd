class_name Constructor
extends Node
## Modo construcción (tecla B, hace falta un martillo en la mochila). Lo crea el jugador.
##   - Una pieza fantasma sigue al centro de la pantalla: verde si se puede poner, roja si no.
##   - Cerca de otra pieza encaja sola por sus puntos de encaje (Pieza.puntos()).
##   - Clic izquierdo: poner (gasta los materiales). Clic derecho: desmontar (los devuelve).
##   - R: girar 90°. 1-8 o Q: elegir pieza. Las paredes se orientan solas hacia la cámara.
##   - Como en Valheim, hay que estar cerca de un banco de trabajo (menos para el propio banco).

const ALCANCE := 9.0
const RADIO_BANCO := 20.0
## Distancia máxima entre el punto al que apuntas y una posición encajada para usarla.
const DISTANCIA_ENCAJE := 2.2
const VERDE := Color(0.35, 1.0, 0.45, 0.45)
const ROJO := Color(1.0, 0.3, 0.25, 0.45)

var jugador: CharacterBody3D
var activo := false
var indice := 0
var giro_usuario := 0.0

var fantasma: MeshInstance3D
var _material_fantasma: StandardMaterial3D
var _tipo_fantasma := ""
var transform_valido := Transform3D.IDENTITY
var es_valido := false
var motivo := ""
var encajado := false

var _capa: CanvasLayer
var _barra: HBoxContainer
var _estado: Label
var _celdas: Array[PanelContainer] = []


func _ready() -> void:
	_material_fantasma = StandardMaterial3D.new()
	_material_fantasma.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material_fantasma.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material_fantasma.albedo_color = VERDE
	_material_fantasma.no_depth_test = false

	fantasma = MeshInstance3D.new()
	fantasma.name = "Fantasma"
	fantasma.top_level = true
	fantasma.visible = false
	fantasma.material_override = _material_fantasma
	fantasma.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fantasma)

	_crear_barra()


func pieza_actual() -> DatosPieza:
	var lista := Catalogo.piezas()
	return lista[indice] if indice < lista.size() else null


# =========================================================
# ENTRAR / SALIR
# =========================================================

func alternar() -> String:
	if activo:
		salir()
		return ""
	if int(jugador.get("inventario").get("martillo", 0)) <= 0:
		return "Necesitas un martillo (fabrícalo en el banco de trabajo)"
	activo = true
	_capa.visible = true
	_refrescar_barra()
	return ""


func salir() -> void:
	activo = false
	fantasma.visible = false
	if _capa:
		_capa.visible = false


## Devuelve true si el evento era del modo construcción (y no debe usarlo nadie más).
func manejar_input(event: InputEvent) -> bool:
	if not activo:
		return false
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if event.button_index == MOUSE_BUTTON_LEFT:
			colocar()
			return true
		if event.button_index == MOUSE_BUTTON_RIGHT:
			desmontar()
			return true
	if event is InputEventKey and event.pressed and not event.echo:
		var tecla: Key = event.physical_keycode
		if tecla == KEY_R:
			giro_usuario = fmod(giro_usuario + PI / 2.0, TAU)
			return true
		if tecla == KEY_Q:
			seleccionar((indice + 1) % Catalogo.piezas().size())
			return true
		if tecla >= KEY_1 and tecla <= KEY_9:
			var i := int(tecla - KEY_1)
			if i < Catalogo.piezas().size():
				seleccionar(i)
			return true
	return false


func seleccionar(i: int) -> void:
	indice = i
	_refrescar_barra()


# =========================================================
# VISTA PREVIA
# =========================================================

func _physics_process(_delta: float) -> void:
	if not activo or jugador == null:
		return
	var datos := pieza_actual()
	if datos == null:
		return
	if _tipo_fantasma != datos.tipo:
		_tipo_fantasma = datos.tipo
		fantasma.mesh = Pieza.malla(datos.tipo)
		fantasma.scale = Vector3.ONE * Pieza.escala_malla(datos.tipo)

	var golpe := _rayo()
	if golpe.is_empty():
		fantasma.visible = false
		es_valido = false
		_poner_estado("Apunta al suelo o a otra pieza (máx. %d m)" % int(ALCANCE))
		return

	var xf := calcular_transform(datos, golpe["position"], _giro_deseado())
	transform_valido = xf
	motivo = comprobar(datos, xf)
	es_valido = motivo == ""

	fantasma.visible = true
	fantasma.global_transform = Transform3D(xf.basis.scaled(Vector3.ONE * Pieza.escala_malla(datos.tipo)), xf.origin)
	_material_fantasma.albedo_color = VERDE if es_valido else ROJO
	_poner_estado(motivo if motivo != "" else ("%s  ·  %s" % [datos.nombre, "encajada" if encajado else "libre"]))


## Rayo desde el centro de la cámara. {} si no apunta a nada a tiro.
func _rayo() -> Dictionary:
	var cam := jugador.get_viewport().get_camera_3d()
	if cam == null:
		return {}
	var desde := cam.global_position
	var hasta := desde - cam.global_basis.z * (ALCANCE + 6.0)
	var consulta := PhysicsRayQueryParameters3D.create(desde, hasta)
	consulta.exclude = [jugador.get_rid()]
	var golpe := jugador.get_world_3d().direct_space_state.intersect_ray(consulta)
	if golpe.is_empty() or (golpe["position"] as Vector3).distance_to(jugador.global_position) > ALCANCE:
		return {}
	return golpe


## Hacia dónde mira la cámara (más el giro con R): las paredes quedan de cara a ti.
func _giro_deseado() -> float:
	var cam := jugador.get_viewport().get_camera_3d()
	var giro := cam.global_rotation.y if cam else 0.0
	return giro + giro_usuario


## Dónde quedaría la pieza si apuntas a `punto`: encajada a otra si hay una cerca, si no, libre.
func calcular_transform(datos: DatosPieza, punto: Vector3, giro_deseado: float) -> Transform3D:
	encajado = false
	var propios := Pieza.puntos(datos.tipo)
	var mejor := Transform3D(Basis(Vector3.UP, snappedf(giro_deseado, deg_to_rad(15.0))), punto)
	if propios.is_empty():
		return mejor

	var forma_propia: Array = Pieza.forma(datos.tipo)
	var centro_local: Vector3 = (forma_propia[1] as Transform3D).origin
	var mejor_dist := DISTANCIA_ENCAJE

	for nodo in jugador.get_tree().get_nodes_in_group("piezas"):
		var otra := nodo as Pieza
		if otra == null or otra.global_position.distance_to(punto) > 7.0:
			continue
		var ajenos := Pieza.puntos(otra.datos.tipo)
		if ajenos.is_empty():
			continue
		# El giro: el de la otra pieza más un múltiplo de 90°, el más parecido al deseado.
		var base_giro := otra.global_rotation.y
		var pasos := roundi(angle_difference(base_giro, giro_deseado) / (PI / 2.0))
		var basis := Basis(Vector3.UP, base_giro + pasos * PI / 2.0)
		for t in ajenos:
			var t_global: Vector3 = otra.global_transform * t
			for s in propios:
				var origen: Vector3 = t_global - basis * s
				var d := (origen + basis * centro_local).distance_to(punto)
				if d < mejor_dist:
					mejor_dist = d
					mejor = Transform3D(basis, origen)
					encajado = true
	return mejor


## "" si se puede poner ahí, o el motivo si no.
func comprobar(datos: DatosPieza, xf: Transform3D) -> String:
	if datos.necesita_banco and not _banco_cerca(xf.origin):
		return "Necesitas un banco de trabajo a menos de %d m" % int(RADIO_BANCO)
	var inventario: Dictionary = jugador.call("materiales")
	for id in datos.coste:
		if int(inventario.get(id, 0)) < datos.coste[id]:
			return "Faltan materiales: %s" % _coste_plano(datos.coste)
	if _choca(datos, xf):
		return "No cabe ahí"
	return ""


func _banco_cerca(pos: Vector3) -> bool:
	for e in jugador.get_tree().get_nodes_in_group("estaciones"):
		var n3 := e as Node3D
		if n3 and String(n3.get_meta("estacion", "")) == "banco" and n3.global_position.distance_to(pos) <= RADIO_BANCO:
			return true
	return false


## ¿La pieza se metería dentro de algo? (el terreno no cuenta: se puede enterrar un poco).
## La forma se encoge un poco para que las piezas que solo se tocan no cuenten como choque.
func _choca(datos: DatosPieza, xf: Transform3D) -> bool:
	var f: Array = Pieza.forma(datos.tipo)
	var caja := (f[0] as BoxShape3D).duplicate() as BoxShape3D
	caja.size = Vector3(maxf(caja.size.x - 0.3, 0.05), maxf(caja.size.y - 0.3, 0.05), maxf(caja.size.z - 0.3, 0.05))
	var consulta := PhysicsShapeQueryParameters3D.new()
	consulta.shape = caja
	consulta.transform = xf * (f[1] as Transform3D)
	consulta.collide_with_areas = false
	for r in jugador.get_world_3d().direct_space_state.intersect_shape(consulta, 16):
		var c: Object = r["collider"]
		if c is Node and (c as Node).is_in_group("terreno"):
			continue
		return true
	return false


# =========================================================
# PONER Y QUITAR
# =========================================================

func colocar() -> Pieza:
	var datos := pieza_actual()
	if datos == null or not fantasma.visible:
		return null
	if not es_valido:
		_aviso(motivo)
		return null
	return colocar_en(datos, transform_valido)


## Pone la pieza en xf si se puede (lo usa colocar() y las pruebas).
func colocar_en(datos: DatosPieza, xf: Transform3D) -> Pieza:
	var m := comprobar(datos, xf)
	if m != "":
		_aviso(m)
		return null
	jugador.call("pagar", datos.coste)
	var pieza := Pieza.crear(datos)
	_contenedor().add_child(pieza)
	pieza.global_transform = xf
	Red.pieza_puesta(pieza)
	_material_cambio()
	return pieza


func desmontar() -> bool:
	var golpe := _rayo()
	if golpe.is_empty():
		return false
	var nodo: Node = golpe["collider"]
	while nodo and not nodo is Pieza:
		nodo = nodo.get_parent()
	if nodo == null:
		_aviso("Eso no se puede desmontar")
		return false
	return desmontar_pieza(nodo as Pieza)


func desmontar_pieza(pieza: Pieza) -> bool:
	# Como en Valheim, se devuelve todo lo que costó (si costó algo).
	if not jugador.get("materiales_ilimitados"):
		for id in pieza.datos.coste:
			jugador.call("dar", id, pieza.datos.coste[id])
	Red.pieza_quitada(pieza)
	pieza.queue_free()
	return true


func _contenedor() -> Node:
	var escena := jugador.get_tree().current_scene
	if escena == null:
		escena = jugador.get_tree().root
	var c := escena.get_node_or_null("Construcciones")
	if c == null:
		c = Node3D.new()
		c.name = "Construcciones"
		escena.add_child(c)
	return c


func _material_cambio() -> void:
	var hud = jugador.get("hud")
	if hud:
		hud.call("set_inventario", jugador.get("inventario"))
	jugador.emit_signal("inventario_cambiado")
	_refrescar_barra()


func _aviso(texto: String) -> void:
	var hud = jugador.get("hud")
	if hud and texto != "":
		hud.call("mostrar_golpe", texto)


# =========================================================
# BARRA DE PIEZAS
# =========================================================

func _crear_barra() -> void:
	_capa = CanvasLayer.new()
	_capa.layer = 4
	_capa.visible = false
	add_child(_capa)

	var abajo := MarginContainer.new()
	abajo.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	abajo.grow_horizontal = Control.GROW_DIRECTION_BOTH
	abajo.grow_vertical = Control.GROW_DIRECTION_BEGIN
	abajo.add_theme_constant_override("margin_bottom", 175)
	abajo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.add_child(abajo)

	var columna := VBoxContainer.new()
	columna.alignment = BoxContainer.ALIGNMENT_CENTER
	columna.add_theme_constant_override("separation", 6)
	abajo.add_child(columna)

	_estado = Label.new()
	_estado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_estado.add_theme_font_size_override("font_size", 18)
	_estado.add_theme_color_override("font_outline_color", Color.BLACK)
	_estado.add_theme_constant_override("outline_size", 5)
	columna.add_child(_estado)

	_barra = HBoxContainer.new()
	_barra.alignment = BoxContainer.ALIGNMENT_CENTER
	_barra.add_theme_constant_override("separation", 6)
	columna.add_child(_barra)

	var ayuda := Label.new()
	ayuda.text = "Clic izq: poner · Clic der: desmontar · R: girar · 1-8 / Q: pieza · B: salir"
	ayuda.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ayuda.add_theme_font_size_override("font_size", 14)
	ayuda.modulate = Color(1, 1, 1, 0.7)
	columna.add_child(ayuda)


func _refrescar_barra() -> void:
	if _barra == null or jugador == null:
		return
	for h in _barra.get_children():
		h.queue_free()
	_celdas.clear()
	var inventario: Dictionary = jugador.call("materiales")
	var lista := Catalogo.piezas()
	for i in lista.size():
		var d := lista[i]
		var panel := PanelContainer.new()
		var fondo := StyleBoxFlat.new()
		fondo.bg_color = Color(0.1, 0.08, 0.06, 0.8)
		fondo.set_corner_radius_all(4)
		fondo.set_content_margin_all(6)
		if i == indice:
			fondo.border_color = Color(1, 0.8, 0.35)
			fondo.set_border_width_all(2)
		panel.add_theme_stylebox_override("panel", fondo)
		panel.custom_minimum_size = Vector2(108, 0)
		var texto := RichTextLabel.new()
		texto.bbcode_enabled = true
		texto.fit_content = true
		texto.scroll_active = false
		texto.autowrap_mode = TextServer.AUTOWRAP_OFF
		texto.mouse_filter = Control.MOUSE_FILTER_IGNORE
		texto.text = "[b]%d[/b] %s\n[font_size=12]%s[/font_size]" % [i + 1, d.nombre, _texto_coste(d.coste, inventario)]
		panel.add_child(texto)
		_barra.add_child(panel)
		_celdas.append(panel)


func _coste_plano(coste: Dictionary) -> String:
	var partes: Array[String] = []
	for id in coste:
		partes.append("%s %d" % [Catalogo.nombre(id), coste[id]])
	return ", ".join(partes)


func _texto_coste(coste: Dictionary, inventario: Dictionary) -> String:
	var partes: Array[String] = []
	for id in coste:
		var ok: bool = int(inventario.get(id, 0)) >= int(coste[id])
		partes.append("[color=%s]%s %d[/color]" % ["#9be07a" if ok else "#ff7a6b", Catalogo.nombre(id), coste[id]])
	return " ".join(partes)


func _poner_estado(texto: String) -> void:
	if _estado:
		_estado.text = texto
