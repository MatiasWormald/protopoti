class_name Estaciones
extends RefCounted
## Monta las estaciones de fabricación (fogata y banco de trabajo) dentro de un StaticBody3D.
## Las usan el generador del mundo (las de la base) y la construcción (las que pones tú).


static func armar_fogata(cuerpo: StaticBody3D) -> void:
	cuerpo.add_to_group("estaciones")
	cuerpo.add_to_group("interactuables")
	cuerpo.set_meta("estacion", "fogata")
	var vista := MeshInstance3D.new()
	vista.mesh = MallasNaturaleza.fogata()
	cuerpo.add_child(vista)

	var forma := CylinderShape3D.new()
	forma.radius = 0.9
	forma.height = 0.4
	var col := CollisionShape3D.new()
	col.shape = forma
	col.position.y = 0.2
	cuerpo.add_child(col)

	# Fuego: partículas que suben y se apagan.
	var fuego := CPUParticles3D.new()
	fuego.amount = 40
	fuego.lifetime = 0.9
	fuego.position.y = 0.25
	fuego.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fuego.emission_sphere_radius = 0.2
	fuego.direction = Vector3.UP
	fuego.spread = 15.0
	fuego.gravity = Vector3(0, 1.5, 0)
	fuego.initial_velocity_min = 0.6
	fuego.initial_velocity_max = 1.2
	fuego.scale_amount_min = 0.6
	fuego.scale_amount_max = 1.2
	var curva := Curve.new()
	curva.add_point(Vector2(0, 1))
	curva.add_point(Vector2(1, 0))
	fuego.scale_amount_curve = curva
	var gradiente := Gradient.new()
	gradiente.set_color(0, Color(1.0, 0.85, 0.3))
	gradiente.set_color(1, Color(0.9, 0.2, 0.05, 0.0))
	fuego.color_ramp = gradiente
	var llama := SphereMesh.new()
	llama.radius = 0.12
	llama.height = 0.24
	llama.radial_segments = 6
	llama.rings = 3
	var mat_llama := StandardMaterial3D.new()
	mat_llama.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_llama.vertex_color_use_as_albedo = true
	mat_llama.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_llama.emission_enabled = true
	mat_llama.emission = Color(1.0, 0.5, 0.1)
	mat_llama.emission_energy_multiplier = 2.0
	llama.material = mat_llama
	fuego.mesh = llama
	fuego.name = "Fuego"
	cuerpo.add_child(fuego)

	var luz := LuzParpadeante.new()
	luz.add_to_group("luces_fogata")
	luz.name = "Luz"
	luz.light_color = Color(1.0, 0.6, 0.3)
	luz.light_energy = 2.5
	luz.omni_range = 9.0
	# Las sombras de una luz puntual son caras (6 pasadas): solo en calidad Alta.
	luz.shadow_enabled = Calidad.actual()["sombra_fogata"]
	luz.position.y = 0.8
	cuerpo.add_child(luz)


## Apaga o enciende una fogata (lo hacen las tormentas cuando no tiene techo).
## Apagada no calienta ni sirve para cocinar.
static func encender(fogata: Node3D, encendida: bool) -> void:
	fogata.set_meta("apagada", not encendida)
	var fuego := fogata.get_node_or_null("Fuego") as CPUParticles3D
	if fuego:
		fuego.emitting = encendida
	var luz := fogata.get_node_or_null("Luz") as Light3D
	if luz:
		luz.visible = encendida


static func armar_banco(cuerpo: StaticBody3D) -> void:
	cuerpo.add_to_group("estaciones")
	cuerpo.add_to_group("interactuables")
	cuerpo.set_meta("estacion", "banco")
	# A escala del personaje (la malla está hecha a 1 = metros reales).
	var escala := 1.35
	var vista := MeshInstance3D.new()
	vista.mesh = MallasNaturaleza.banco()
	vista.scale = Vector3.ONE * escala
	cuerpo.add_child(vista)

	var forma := BoxShape3D.new()
	forma.size = Vector3(1.9, 0.95, 0.9) * escala
	var col := CollisionShape3D.new()
	col.shape = forma
	col.position.y = 0.47 * escala
	cuerpo.add_child(col)

	var cartel := Label3D.new()
	cartel.text = "Banco de trabajo\n[%s] fabricar" % Controles.tecla("interactuar")
	cartel.font_size = 40
	cartel.outline_size = 8
	cartel.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	cartel.position.y = 2.1
	cartel.modulate = Color(1, 0.92, 0.75)
	cartel.visibility_range_end = 9.0
	cuerpo.add_child(cartel)
