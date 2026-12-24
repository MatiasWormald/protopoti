class_name Estallido
extends RefCounted
## Daño alrededor de un punto: la onda y el meteoro del escudo. Vale para cualquier arma.
## `jugador` es jugador.gd (no tiene class_name, por eso va sin tipo).


## Golpea a todos los enemigos a menos de `radio` metros. Devuelve a cuántos.
static func soltar(jugador, arma: DatosArma, centro: Vector3, radio: float, dano: float, empuje: float, alza: float, color: Color, atk: DatosAtaque = null) -> int:
	var cuantos := 0
	var critico := false
	for nodo in Punteria.blancos(jugador.get_tree()):
		if not jugador._objetivo_valido(nodo):
			continue
		var e := nodo as Node3D
		var cerca := Geometry3D.get_closest_point_to_segment(centro, e.global_position, e.global_position + Vector3.UP * Punteria.alto(e))
		if cerca.distance_to(centro) > radio:
			continue
		var fuera := e.global_position - centro
		fuera.y = 0.0
		if fuera.length() < 0.3:
			fuera = jugador._adelante_modelo()
		var total: float = dano * jugador.dominio.multiplicador(arma)
		if e.get("expuesto") == true:
			total *= arma.multiplicador_critico
			critico = true
		# Un golpe a muchos no enseña tanto como un golpe a cada uno.
		jugador.dominio.ganar(arma, 1.0 if cuantos == 0 else 0.25)
		jugador._dar_efectos(e, atk)
		e.call("recibir_dano", total, fuera.normalized() * empuje + Vector3.UP * alza, jugador)
		cuantos += 1
	var escena: Node = jugador._escena_actual()
	OndaExpansiva.crear(escena, centro + Vector3.UP * 0.1, Vector3.UP, radio, color)
	OndaExpansiva.crear(escena, centro + Vector3.UP * 0.1, Vector3.UP, radio * 0.55, Color(color, color.a * 0.7))
	Red.onda(centro + Vector3.UP * 0.1, Vector3.UP, radio, color, 0.0)
	jugador.agregar_trauma(0.35 if cuantos == 0 else 0.5)
	if critico and jugador.hud:
		jugador.hud.mostrar_golpe("¡CRÍTICO!")
	return cuantos
