class_name Punteria
extends RefCounted
## Funciones compartidas por todo lo que se dispara o se lanza: adónde apunta la mira
## y a qué enemigo toca un proyectil en su recorrido.
## `jugador` es jugador.gd (no tiene class_name, por eso va sin tipo).

## Grados a los lados de la mira en los que se corrige el tiro hacia un enemigo.
const AYUDA := 7.0


## A quién se puede golpear: los enemigos y, con el PvP activado, los demás jugadores.
static func blancos(arbol: SceneTree) -> Array[Node]:
	var lista := arbol.get_nodes_in_group("enemigos")
	if Red.pvp():
		lista.append_array(arbol.get_nodes_in_group("rivales"))
	return lista


static func rayo(jugador, desde: Vector3, hasta: Vector3) -> Dictionary:
	var consulta := PhysicsRayQueryParameters3D.create(desde, hasta)
	consulta.exclude = [jugador.get_rid()]
	return jugador.get_world_3d().direct_space_state.intersect_ray(consulta)


static func numero(nodo: Node, propiedad: StringName, por_defecto: float) -> float:
	var v: Variant = nodo.get(propiedad)
	return por_defecto if v == null else float(v)


static func alto(e: Node3D) -> float:
	return numero(e, &"altura_marcador", 2.5) * 0.8


static func centro(e: Node3D) -> Vector3:
	return e.global_position + Vector3.UP * alto(e) * 0.6


## Dónde apunta la cámara: objetivo fijado, enemigo cercano a la mira o el punto del centro.
static func punto_de_mira(jugador, alcance: float) -> Vector3:

	if jugador.objetivo_fijado:
		return centro(jugador.objetivo_fijado)

	# El brazo está en la línea exacta de la mira (va algo a la derecha del cuerpo).
	var origen: Vector3 = jugador.brazo_camara.global_position
	var mira: Vector3 = -jugador.pivote_camara.global_basis.z
	var mira_plana := Vector3(mira.x, 0.0, mira.z).normalized()

	var mejor: Node3D = null
	var mejor_puntaje := INF
	for nodo in blancos(jugador.get_tree()):
		if not jugador._objetivo_valido(nodo):
			continue
		var e := nodo as Node3D
		var plano := e.global_position - origen
		plano.y = 0.0
		var d := plano.length()
		if d < 0.1 or d > alcance:
			continue
		# De cerca un cuerpo ocupa más ángulo: se suma su medio ancho.
		var angulo := rad_to_deg(mira_plana.angle_to(plano / d))
		if angulo > AYUDA + rad_to_deg(atan(0.5 / d)):
			continue
		var puntaje := angulo + d * 0.5
		if puntaje < mejor_puntaje and _a_la_vista(jugador, origen, e):
			mejor_puntaje = puntaje
			mejor = e
	if mejor:
		return centro(mejor)

	var lejos := origen + mira * alcance * 1.3
	var golpe := rayo(jugador, origen, lejos)
	return lejos if golpe.is_empty() else golpe.position


static func _a_la_vista(jugador, origen: Vector3, e: Node3D) -> bool:
	var golpe := rayo(jugador, origen, centro(e))
	return golpe.is_empty() or (golpe.collider as Node).is_in_group("enemigos")


## Primer enemigo vivo que toca el tramo. `margen` = radio del proyectil.
static func enemigo_en(jugador, desde: Vector3, hasta: Vector3, margen: float = 0.3, ignorar: Array = []) -> Node3D:
	var mejor: Node3D = null
	var mejor_d := INF
	for nodo in blancos(jugador.get_tree()):
		if nodo in ignorar or not jugador._objetivo_valido(nodo):
			continue
		var e := nodo as Node3D
		var h := alto(e)
		var pies := e.global_position
		var par := Geometry3D.get_closest_points_between_segments(desde, hasta, pies, pies + Vector3.UP * h)
		var d := desde.distance_to(par[0])
		if par[0].distance_to(par[1]) <= margen + h * 0.12 and d < mejor_d:
			mejor_d = d
			mejor = e
	return mejor
