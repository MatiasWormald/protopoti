class_name Constructor
extends Node
## Modo construcción. Lo crea el jugador. Hace falta un martillo y estar cerca de un banco de trabajo; en el
## mundo de prueba (materiales ilimitados), ninguna de las dos cosas.
##
##   Clic izquierdo: poner (mantenido, sigue poniendo) · clic derecho: desmontar · rueda o R: girar
##   Q: todas las piezas · 1-9: las de la barra · clic de la rueda: coger la pieza a la que apuntas
##   Z: deshacer lo último · Alt: colocar libre, sin encajar
##
## La pieza se une al borde más cercano a la mira, aunque apuntes al aire: el borde de un suelo para una pared,
## lo alto de una pared para un tejado... Si ahí no cabe, prueba con el siguiente. Verde = se puede; rojo = no.
## También coloca objetos de la mochila (el banco portátil) y casas enteras (Planos).

const ALCANCE := 13.0
const RADIO_BANCO := 30.0
## Metros entre la mira y un borde para unirse a él.
const CERCA := 1.9
## Bordes que se prueban, del más cercano a la mira al más lejano.
const BORDES_QUE_PRUEBA := 9
const VERDE := Color(0.35, 1.0, 0.45, 0.45)
const ROJO := Color(1.0, 0.3, 0.25, 0.45)
## Con el clic mantenido, segundos entre una pieza y la siguiente.
const CADA_PIEZA := 0.16
const DESHACER_MAX := 60

var jugador: CharacterBody3D
var activo := false
var categoria := "estructura"
var indice := 0
var giro_usuario := 0.0
## Objeto de la mochila que se está colocando ("" = construcción normal).
var objeto := ""

var fantasma: MeshInstance3D
var _material_fantasma: StandardMaterial3D
var _malla_de: DatosPieza
var transform_valido := Transform3D.IDENTITY
var es_valido := false
var motivo := ""
var encajado := false
var menu: MenuConstruir

var _t_repetir := 0.0
var _t_plano := 0.0
var _ultimo_puesto := Transform3D.IDENTITY
## Grupos de piezas puestas, para deshacer. Una casa entera es un solo grupo.
var _hechas: Array[Array] = []
var _apuntada: Pieza
var _resalte: StandardMaterial3D


func _ready() -> void:
	_material_fantasma = StandardMaterial3D.new()
	_material_fantasma.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material_fantasma.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material_fantasma.albedo_color = VERDE
	_material_fantasma.cull_mode = BaseMaterial3D.CULL_BACK
	_resalte = StandardMaterial3D.new()
	_resalte.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_resalte.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_resalte.albedo_color = Color(1.0, 0.95, 0.75, 0.16)

	fantasma = MeshInstance3D.new()
	fantasma.name = "Fantasma"
	fantasma.top_level = true
	fantasma.visible = false
	fantasma.material_override = _material_fantasma
	fantasma.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fantasma)

	menu = MenuConstruir.new()
	menu.constructor = self
	add_child(menu)


func piezas() -> Array[DatosPieza]:
	return Catalogo.piezas_de(categoria)


func pieza_actual() -> DatosPieza:
	if objeto != "":
		return Catalogo.pieza(Catalogo.objeto(objeto).coloca)
	var lista := piezas()
	return lista[indice] if indice < lista.size() else null


## En el mundo de prueba se construye sin martillo, sin banco y gratis.
func gratis() -> bool:
	return bool(jugador.get("materiales_ilimitados"))


# =========================================================
# ENTRAR / SALIR
# =========================================================

func alternar() -> String:
	if activo:
		salir()
		return ""
	if not gratis() and int(jugador.get("inventario").get("martillo", 0)) <= 0:
		return "Necesitas un martillo: se fabrica en la mochila con madera y piedra"
	_empezar("")
	return ""


## Saca un objeto de la mochila para ponerlo en el suelo (banco portátil).
func colocar_objeto(id: String) -> void:
	_empezar(id)


func _empezar(id: String) -> void:
	objeto = id
	activo = true
	giro_usuario = 0.0
	# Con lo que ya está pulsado no se pone nada.
	_t_repetir = 0.3
	menu.mostrar()


func salir() -> void:
	activo = false
	objeto = ""
	fantasma.visible = false
	_resaltar(null)
	menu.esconder()


## Devuelve true si el evento era del modo construcción (y no debe usarlo nadie más).
func manejar_input(event: InputEvent) -> bool:
	if not activo or menu.abierto():
		return activo and menu.abierto() and not event is InputEventMouseMotion
	var raton := event as InputEventMouseButton
	if raton and raton.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		match raton.button_index:
			MOUSE_BUTTON_LEFT:
				colocar()
				return true
			MOUSE_BUTTON_RIGHT:
				if objeto != "":
					salir()
				else:
					desmontar()
				return true
			MOUSE_BUTTON_WHEEL_UP:
				girar(1)
				return true
			MOUSE_BUTTON_WHEEL_DOWN:
				girar(-1)
				return true
	if event.is_action_pressed("girar_pieza"):
		girar(1)
		return true
	if objeto != "":
		return false
	if event.is_action_pressed("lock_on"):
		copiar()
		return true
	if event.is_action_pressed("deshacer"):
		deshacer()
		return true
	if event.is_action_pressed("arma_siguiente"):
		menu.abrir()
		return true
	for i in 9:
		if event.is_action_pressed("arma_%d" % (i + 1)):
			if i < piezas().size():
				seleccionar(i)
			return true
	return false


func seleccionar(i: int, de_categoria := "") -> void:
	if de_categoria != "":
		categoria = de_categoria
	indice = i
	giro_usuario = 0.0
	menu.refrescar()


## Encajada, cambia de lado; suelta, de 15 en 15 grados.
func girar(sentido: int) -> void:
	giro_usuario = wrapf(giro_usuario + sentido * (PI * 0.5 if encajado else PI / 12.0), -PI, PI)


## Coge la misma pieza a la que apuntas.
func copiar() -> void:
	var p := _pieza_apuntada()
	if p == null:
		return
	categoria = p.datos.categoria
	seleccionar(maxi(piezas().find(p.datos), 0))


# =========================================================
# VISTA PREVIA
# =========================================================

func _physics_process(delta: float) -> void:
	if not activo or jugador == null:
		return
	_t_repetir -= delta
	var datos := pieza_actual()
	if datos == null or menu.abierto() or jugador.get("muerto"):
		fantasma.visible = false
		return
	if _malla_de != datos:
		_malla_de = datos
		fantasma.mesh = Planos.malla(datos.celdas) if datos.tipo == "plano" else Pieza.malla(datos.tipo)
		_t_plano = 0.0

	_resaltar(_pieza_apuntada() if objeto == "" else null)
	var mira := _mira()
	var golpe := _rayo(mira)
	var punto: Vector3 = golpe["position"] if not golpe.is_empty() else mira[1]
	var xf: Variant = calcular(datos, mira[0], punto, not golpe.is_empty())
	if xf == null:
		# Apuntando lejos o al horizonte: se queda en el suelo, a la distancia máxima.
		var abajo := _suelo_a_lo_lejos(mira)
		if abajo != Vector3.INF:
			xf = calcular(datos, mira[0], abajo, true)
	if xf == null:
		fantasma.visible = false
		es_valido = false
		motivo = "Apunta al suelo o a otra pieza"
		menu.estado("")
		return

	var se_movio: bool = not (xf as Transform3D).is_equal_approx(transform_valido)
	transform_valido = xf
	# Una casa son muchas piezas que mirar: basta con unas pocas veces por segundo.
	_t_plano -= delta
	if datos.tipo != "plano" or _t_plano <= 0.0 or (se_movio and _t_plano < 0.1):
		_t_plano = 0.2
		motivo = comprobar(datos, transform_valido)
		es_valido = motivo == ""

	fantasma.visible = true
	fantasma.global_transform = Transform3D(transform_valido.basis.scaled(Vector3.ONE * Pieza.escala_malla(datos.tipo)), transform_valido.origin)
	_material_fantasma.albedo_color = VERDE if es_valido else ROJO
	menu.estado(motivo)

	# Clic mantenido: una pieza tras otra según mueves la mira.
	if es_valido and _t_repetir <= 0.0 and objeto == "" and datos.tipo != "plano" and Input.is_action_pressed("attack") \
	and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and transform_valido.origin.distance_to(_ultimo_puesto.origin) > 0.6:
		colocar()


## [desde, hasta] de la línea de la mira.
func _mira() -> Array[Vector3]:
	var cam := jugador.get_viewport().get_camera_3d()
	if cam == null:
		return [jugador.global_position, jugador.global_position + Vector3.FORWARD * ALCANCE]
	var desde := cam.global_position
	var lejos := ALCANCE + desde.distance_to(jugador.global_position)
	return [desde, desde - cam.global_basis.z * lejos]


## Lo primero que toca la mira. {} si no hay nada a tiro.
func _rayo(mira: Array[Vector3]) -> Dictionary:
	var consulta := PhysicsRayQueryParameters3D.create(mira[0], mira[1])
	consulta.exclude = [jugador.get_rid()]
	var golpe := jugador.get_world_3d().direct_space_state.intersect_ray(consulta)
	if golpe.is_empty() or (golpe["position"] as Vector3).distance_to(jugador.global_position) > ALCANCE:
		return {}
	return golpe


func _suelo_a_lo_lejos(mira: Array[Vector3]) -> Vector3:
	var hacia := mira[1] - mira[0]
	hacia.y = 0.0
	if hacia.length() < 0.1:
		return Vector3.INF
	var p := jugador.global_position + hacia.normalized() * ALCANCE * 0.78
	var consulta := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 5.0, p + Vector3.DOWN * 9.0)
	consulta.exclude = [jugador.get_rid()]
	var golpe := jugador.get_world_3d().direct_space_state.intersect_ray(consulta)
	return golpe["position"] if not golpe.is_empty() else Vector3.INF


func _pieza_apuntada() -> Pieza:
	var golpe := _rayo(_mira())
	if golpe.is_empty():
		return null
	var nodo: Node = golpe["collider"]
	while nodo and not nodo is Pieza:
		nodo = nodo.get_parent()
	return nodo as Pieza


func _resaltar(p: Pieza) -> void:
	if p == _apuntada:
		return
	for quien: Variant in [_apuntada, p]:
		if is_instance_valid(quien):
			for m in (quien as Node).find_children("*", "MeshInstance3D", true, false):
				(m as MeshInstance3D).material_overlay = _resalte if quien == p else null
	_apuntada = p


func _giro_deseado() -> float:
	var cam := jugador.get_viewport().get_camera_3d()
	return (cam.global_rotation.y if cam else 0.0) + giro_usuario


# =========================================================
# DÓNDE QUEDA
# =========================================================

## Posición de la pieza mirando de `desde` a `hasta` (`toca` = ahí hay algo). null si no hay dónde ponerla.
func calcular(datos: DatosPieza, desde: Vector3, hasta: Vector3, toca: bool, giro := INF) -> Variant:
	encajado = false
	if giro == INF:
		giro = _giro_deseado()
	if datos.tipo != "plano" and not Input.is_action_pressed("sin_encaje"):
		var xf: Variant = _encajar(datos, desde, hasta, giro)
		if xf != null:
			encajado = true
			return xf
	if not toca:
		return null
	var libre := Transform3D(Basis(Vector3.UP, snappedf(giro, PI / 12.0)), hasta)
	if datos.tipo in ["suelo", "cimiento", "plano"]:
		libre.origin.y = _apoyo(datos, libre)
	return libre


## Los suelos se apoyan en lo más alto del terreno que cubren, no donde apunta la mira: así no asoma la hierba.
func _apoyo(datos: DatosPieza, xf: Transform3D) -> float:
	var mundo := jugador.get_tree().get_first_node_in_group("generador_mundo")
	if mundo == null or not mundo.has_method("altura_en"):
		return xf.origin.y
	var celdas := datos.celdas if datos.tipo == "plano" else Vector2i.ONE
	var alto := -INF
	for i in celdas.x * 2 + 1:
		for k in celdas.y * 2 + 1:
			var p := xf * Vector3((i * 0.5 - celdas.x * 0.5) * Pieza.ANCHO, 0.0, (k * 0.5 - celdas.y * 0.5) * Pieza.ANCHO)
			alto = maxf(alto, float(mundo.call("altura_en", p.x, p.z)))
	# Encima de otra cosa que no sea el terreno (una roca, un muelle) manda la mira.
	return maxf(alto + 0.02, xf.origin.y - 0.05) if xf.origin.y - alto < 1.2 else xf.origin.y


## Une la pieza al borde de otra. Prueba los más cercanos a la mira hasta dar con uno donde quepa.
func _encajar(datos: DatosPieza, desde: Vector3, hasta: Vector3, giro: float) -> Variant:
	var tipo := datos.tipo
	var propios := Pieza.bordes(tipo)
	if propios.is_empty() and tipo != "poste":
		return null
	var cerca: Array[Pieza] = []
	for nodo in jugador.get_tree().get_nodes_in_group("piezas"):
		var p := nodo as Pieza
		if p and not p.is_queued_for_deletion() and _a_linea(p.global_position + Vector3.UP, desde, hasta) < 5.0:
			cerca.append(p)
	if cerca.is_empty():
		return null
	if tipo == "poste":
		return _encajar_poste(desde, hasta, cerca, giro)

	var sitios: Array[Array] = []
	for p in cerca:
		var suyo := p.global_transform
		for b: Array in Pieza.bordes(p.datos.tipo):
			var c: Vector3 = suyo * (b[1] as Vector3)
			var d: Vector3 = suyo.basis * (b[2] as Vector3)
			var par := Geometry3D.get_closest_points_between_segments(desde, hasta, c - d * float(b[3]), c + d * float(b[3]))
			var lejos := par[0].distance_to(par[1])
			if lejos < CERCA:
				sitios.append([lejos + desde.distance_to(par[0]) * 0.02, b[0], c, d, p])
	if sitios.is_empty():
		return null
	sitios.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])

	var opciones: Array[Array] = []
	for k in mini(sitios.size(), BORDES_QUE_PRUEBA):
		var s := sitios[k]
		for b: Array in propios:
			var admite: Dictionary = Pieza.ENCAJES.get(b[0], {})
			if admite.has(s[1]):
				for g in _giros_para(b[2], s[3], (s[4] as Pieza).global_rotation.y):
					var base := Basis(Vector3.UP, g)
					var xf := Transform3D(base, (s[2] as Vector3) - base * (b[1] as Vector3))
					if not _ocupado(tipo, xf, cerca):
						opciones.append([float(s[0]) + float(admite[s[1]]) + _en_contra(tipo, xf, giro, cerca), xf])
	if opciones.is_empty():
		return null
	opciones.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for k in mini(opciones.size(), 8):
		if not _choca(datos, opciones[k][1]):
			return opciones[k][1]
	return opciones[0][1]


func _encajar_poste(desde: Vector3, hasta: Vector3, cerca: Array[Pieza], giro: float) -> Variant:
	var mejor: Variant = null
	var mejor_d := 1.1
	for p in cerca:
		for e in Pieza.esquinas(p.datos.tipo):
			var punto := p.global_transform * e
			var d := _a_linea(punto, desde, hasta)
			var xf := Transform3D(Basis(Vector3.UP, p.global_rotation.y), punto)
			if d < mejor_d and not _ocupado("poste", xf, cerca):
				mejor_d = d
				mejor = xf
	return mejor


## Giros con los que un borde propio (`mio`) queda en línea con el de la otra pieza (`suyo`).
static func _giros_para(mio: Vector3, suyo: Vector3, giro_suyo: float) -> Array[float]:
	if absf(mio.y) > 0.99:
		# Cantos: la pared puede seguir recta o doblar la esquina.
		return [giro_suyo, giro_suyo + PI * 0.5, giro_suyo + PI, giro_suyo - PI * 0.5]
	if absf(mio.y) > 0.1:
		return [giro_suyo]
	var g := atan2(suyo.x, suyo.z) - atan2(mio.x, mio.z)
	return [g, g + PI]


## Lo que hace peor a un sitio: mirar hacia otro lado o dejar el tejado por fuera de la casa.
func _en_contra(tipo: String, xf: Transform3D, giro: float, cerca: Array[Pieza]) -> float:
	var torcido := absf(angle_difference(xf.basis.get_euler().y, giro)) / PI
	# Si has girado a mano, mandas tú.
	if absf(giro_usuario) > 0.1:
		return torcido * 1.6
	var pena := torcido * 0.25
	if tipo in ["tejado", "suelo"] and _con_suelo_debajo(xf.origin, cerca):
		pena -= 0.8
	return pena


func _con_suelo_debajo(p: Vector3, cerca: Array[Pieza]) -> bool:
	for otra in cerca:
		if Pieza.CLASES.get(otra.datos.tipo) == "suelo":
			var d := otra.global_position - p
			if d.y < -1.0 and Vector2(d.x, d.z).length() < 1.6:
				return true
	return false


## ¿Ya hay en ese sitio una pieza de la misma clase?
static func _ocupado(tipo: String, xf: Transform3D, cerca: Array[Pieza]) -> bool:
	var clase: String = Pieza.CLASES.get(tipo, tipo)
	for p in cerca:
		if Pieza.CLASES.get(p.datos.tipo, p.datos.tipo) == clase and p.global_position.distance_to(xf.origin) < 0.4:
			# Dos tejados u hastiales en el mismo sitio pero mirando a lados contrarios sí son distintos.
			if clase in ["suelo", "pared", "poste"] or absf(angle_difference(p.global_rotation.y, xf.basis.get_euler().y)) < 0.3:
				return true
	return false


static func _a_linea(p: Vector3, a: Vector3, b: Vector3) -> float:
	return p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b))


# =========================================================
# ¿SE PUEDE?
# =========================================================

## "" si se puede poner ahí, o el motivo si no.
func comprobar(datos: DatosPieza, xf: Transform3D) -> String:
	if objeto == "":
		if datos.necesita_banco and not gratis() and not _banco_cerca(xf.origin):
			return "Necesitas un banco de trabajo a menos de %d m" % int(RADIO_BANCO)
		var tengo: Dictionary = jugador.call("materiales")
		var coste := datos.lo_que_cuesta()
		for id in coste:
			if int(tengo.get(id, 0)) < coste[id]:
				return "Te falta: %s" % _lo_que_falta(coste, tengo)
	if datos.tipo == "plano":
		return _comprobar_plano(datos, xf)
	if _choca(datos, xf):
		return "No cabe ahí"
	return ""


func _comprobar_plano(datos: DatosPieza, xf: Transform3D) -> String:
	var mundo := jugador.get_tree().get_first_node_in_group("generador_mundo")
	for p in Planos.casa(datos.celdas):
		var suyo: Transform3D = xf * (p[1] as Transform3D)
		if p[0] == "cimiento" and mundo and mundo.has_method("altura_en"):
			var suelo := float(mundo.call("altura_en", suyo.origin.x, suyo.origin.z))
			if suyo.origin.y - suelo > Pieza.HONDO_CIMIENTO - 0.3:
				return "El terreno es demasiado empinado"
		if _choca(Catalogo.pieza(p[0]), suyo):
			return "Hay algo en medio"
	return ""


static func _lo_que_falta(coste: Dictionary, tengo: Dictionary) -> String:
	var partes: Array[String] = []
	for id in coste:
		var falta: int = coste[id] - int(tengo.get(id, 0))
		if falta > 0:
			partes.append("%d de %s" % [falta, Catalogo.nombre(id).to_lower()])
	return ", ".join(partes)


func _banco_cerca(pos: Vector3) -> bool:
	for e in jugador.get_tree().get_nodes_in_group("estaciones"):
		var n3 := e as Node3D
		if n3 and String(n3.get_meta("estacion", "")) == "banco" and n3.global_position.distance_to(pos) <= RADIO_BANCO:
			return true
	return false


## ¿Se metería dentro de algo? El terreno no cuenta (se puede enterrar un poco) y los jugadores tampoco.
func _choca(datos: DatosPieza, xf: Transform3D) -> bool:
	var f := Pieza.forma_para_caber(datos.tipo)
	var consulta := PhysicsShapeQueryParameters3D.new()
	consulta.shape = f[0]
	consulta.transform = xf * (f[1] as Transform3D)
	consulta.collide_with_areas = false
	consulta.exclude = [jugador.get_rid()]
	for r in jugador.get_world_3d().direct_space_state.intersect_shape(consulta, 16):
		var c := r["collider"] as Node
		if c == null or c.is_in_group("terreno") or c.is_queued_for_deletion():
			continue
		# El zócalo de un cimiento vecino llega hasta abajo: no estorba.
		if c is Pieza and (c as Pieza).datos.tipo == "cimiento" and (c as Pieza).global_position.y > xf.origin.y + 0.1:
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
	_t_repetir = CADA_PIEZA if _t_repetir > -0.5 else 0.35
	_ultimo_puesto = transform_valido
	if datos.tipo == "plano":
		colocar_plano(datos, transform_valido)
		return null
	return colocar_en(datos, transform_valido)


## Pone la pieza en xf si se puede (lo usan colocar() y las pruebas).
func colocar_en(datos: DatosPieza, xf: Transform3D) -> Pieza:
	var m := comprobar(datos, xf)
	if m != "":
		_aviso(m)
		return null
	if objeto != "":
		jugador.call("_quitar", objeto, 1)
	else:
		jugador.call("pagar", datos.coste)
	var pieza := _poner(datos, xf)
	_hechas.append([pieza])
	if _hechas.size() > DESHACER_MAX:
		_hechas.pop_front()
	_material_cambio()
	if objeto != "":
		salir()
	return pieza


## Una casa entera. Devuelve las piezas.
func colocar_plano(datos: DatosPieza, xf: Transform3D) -> Array:
	var m := comprobar(datos, xf)
	if m != "":
		_aviso(m)
		return []
	jugador.call("pagar", datos.lo_que_cuesta())
	var lista := []
	for p in Planos.casa(datos.celdas):
		lista.append(_poner(Catalogo.pieza(p[0]), xf * (p[1] as Transform3D), 0.012 * lista.size()))
	_hechas.append(lista)
	# Lo normal es seguir retocándola: se vuelve a las piezas sueltas.
	seleccionar(0, "estructura")
	_material_cambio()
	return lista


func _poner(datos: DatosPieza, xf: Transform3D, espera := 0.0) -> Pieza:
	var pieza := Pieza.crear(datos)
	_contenedor().add_child(pieza)
	pieza.global_transform = xf
	Red.pieza_puesta(pieza)
	pieza.asentar(espera)
	Polvo.crear(_contenedor(), xf.origin + Vector3.UP * 0.1, 0.5)
	_apartar_jugador(datos, xf)
	return pieza


## Un suelo puesto donde estás te sube encima en vez de dejarte dentro.
func _apartar_jugador(datos: DatosPieza, xf: Transform3D) -> void:
	if Pieza.CLASES.get(datos.tipo) != "suelo":
		return
	var d := xf.affine_inverse() * jugador.global_position
	var arriba := xf.origin.y + Pieza.GROSOR_SUELO + 1.52
	if absf(d.x) < Pieza.MEDIO + 0.4 and absf(d.z) < Pieza.MEDIO + 0.4 and jugador.global_position.y < arriba and jugador.global_position.y > arriba - 2.2:
		jugador.global_position.y = arriba


func desmontar() -> bool:
	var p := _pieza_apuntada()
	if p == null:
		_aviso("Eso no se puede desmontar")
		return false
	return desmontar_pieza(p)


func desmontar_pieza(pieza: Pieza) -> bool:
	# Como en Valheim, se devuelve todo lo que costó (si costó algo).
	if pieza.datos.objeto != "" and (not gratis() or pieza.has_meta("de_objeto")):
		jugador.call("dar", pieza.datos.objeto, 1)
	elif not gratis():
		for id in pieza.datos.coste:
			jugador.call("dar", id, pieza.datos.coste[id])
	Red.pieza_quitada(pieza)
	Polvo.crear(_contenedor(), pieza.global_position + Vector3.UP * 0.6, 0.7)
	pieza.remove_from_group("piezas")
	pieza.remove_from_group("estaciones")
	pieza.remove_from_group("interactuables")
	pieza.queue_free()
	_material_cambio()
	return true


## Quita lo último que has puesto (una casa entera, de una vez) y devuelve lo que costó.
func deshacer() -> void:
	while not _hechas.is_empty():
		var hubo := false
		for p: Variant in _hechas.pop_back():
			if is_instance_valid(p) and not (p as Pieza).is_queued_for_deletion():
				desmontar_pieza(p)
				hubo = true
		if hubo:
			return
	_aviso("No hay nada que deshacer")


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
	menu.refrescar()


func _aviso(texto: String) -> void:
	var hud = jugador.get("hud")
	if hud and texto != "":
		hud.call("mostrar_golpe", texto)
