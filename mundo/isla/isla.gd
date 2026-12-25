class_name Isla
extends Node3D
## Isla grande con biomas. Se entra desde el menú principal (Nueva partida).
## Si la abres directamente desde el editor (F6) usa una partida aparte, «Pruebas de la isla»,
## con teclas de prueba: F2 = saltar al siguiente bioma, F4 = empezar otra isla,
## F1 = ver el despertar en el cráter.

const RUTA_PRUEBAS := "user://partidas/pruebas_de_la_isla.json"

@export var semilla: int = 2026

## Lo lee el guardado para saber qué escena abrir.
var tipo_mundo := "isla"
## clave -> [nombre, radio en metros]. El primero de la lista es el más pequeño.
const TAMANOS := {
	"pequeno": ["Pequeño", 1200.0],
	"mediano": ["Mediano", 2000.0],
	"grande": ["Grande", 3000.0],
}
@export_enum("pequeno", "mediano", "grande") var tamano: String = "mediano"
## Lo pone el menú antes de abrir la isla, igual que GeneradorMundo.semilla_pendiente.
static var tamano_pendiente := ""

## F4: empezar de cero sin cargar la partida de pruebas.
static var de_cero := false

var mapa: MapaBiomas
var terreno: TerrenoTrozos
var vida: VidaIsla
var hierba: HierbaIsla
var ruinas: RuinasIsla
var dificultad: Dificultad
var jefes: JefesIsla
var plano: MapaIsla
## Null en las partidas empezadas antes de que hubiera cráter.
var crater: Crater
var ciclo: CicloDia
var clima: BiomeHazardController
var agua: MeshInstance3D
var jugador: Node3D
var modo_prueba := false
var _info: Label
var _cartel: Label
var _aviso: Label
var _tween_aviso: Tween
var _bioma_actual := ""
var _tapa: CanvasLayer
## Solo durante la carga (ver RuinasIsla.calentar).
var _muestra: Node3D
var _frames := 0
var _ultimo_seguro := Vector3.ZERO
var _bioma_prueba := 0
var _jefe_prueba := 0
var _anillo_ruina := 0
var _cola_ruinas: Array[Vector2i] = []


func _ready() -> void:
	add_to_group("generador_mundo")
	# Abierta desde el editor, sin pasar por el menú.
	if Guardado.ruta.get_file() == "pruebas_del_editor.json":
		Guardado.ruta = RUTA_PRUEBAS
		Guardado.nombre_partida = "Pruebas de la isla"
	modo_prueba = Guardado.ruta == RUTA_PRUEBAS
	if GeneradorMundo.semilla_pendiente >= 0:
		semilla = GeneradorMundo.semilla_pendiente
		GeneradorMundo.semilla_pendiente = -1
	if TAMANOS.has(tamano_pendiente):
		tamano = tamano_pendiente
	tamano_pendiente = ""
	mapa = MapaBiomas.new(semilla, TAMANOS[tamano][1])
	var guardada: Dictionary = {} if de_cero else (Red.bienvenida_datos["partida"] if Red.invitado() else Guardado.leer()["datos"])
	var nueva: bool = Red.bienvenida_datos["personaje"].is_empty() if Red.invitado() else de_cero or not Guardado.existe() or (not guardada.is_empty() and Guardado.obsoleta(guardada))
	mapa.con_crater = (nueva and not Red.invitado()) or guardada.is_empty() or bool((guardada["mundo"] as Dictionary).get("crater", false))
	dificultad = Dificultad.new(BiomasIsla.datos(), BiomasIsla.base_de_datos().world)
	Dificultad.activa = dificultad
	dificultad.cambio.connect(_al_cambiar_dificultad)
	jugador = $Jugador

	ciclo = CicloDia.new()
	ciclo.name = "CicloDia"
	ciclo.oscuro_bajo_horizonte = 0.0
	add_child(ciclo)
	_crear_agua()

	terreno = TerrenoTrozos.new()
	terreno.name = "Terreno"
	terreno.mapa = mapa
	terreno.objetivo = jugador
	vida = VidaIsla.new()
	vida.name = "Vida"
	vida.mapa = mapa
	vida.jugador = jugador
	vida.preparar()
	add_child(vida)
	terreno.vida = vida
	add_child(terreno)
	hierba = HierbaIsla.new()
	hierba.name = "Hierba"
	hierba.mapa = mapa
	hierba.jugador = jugador
	add_child(hierba)
	ruinas = RuinasIsla.new()
	ruinas.name = "Ruinas"
	ruinas.mapa = mapa
	ruinas.jugador = jugador
	ruinas.terreno = terreno
	ruinas.vestigio_hallado.connect(_avisar)
	add_child(ruinas)
	jefes = JefesIsla.new()
	jefes.name = "Jefes"
	jefes.mapa = mapa
	jefes.jugador = jugador
	jefes.dificultad = dificultad
	add_child(jefes)
	clima = BiomeHazardController.new()
	clima.name = "Clima"
	clima.setup(jugador, mapa.clima_en, mapa.altura)
	clima.catalog = BiomasIsla.base_de_datos().biomes
	clima.event_announced.connect(func(b: BiomeData, texto: String) -> void:
		_avisar(texto)
		Red.empieza_evento(b.id))
	clima.event_started.connect(func(b: BiomeData) -> void: _apagar_fogatas(b.event_extinguishes_fire))
	clima.event_ended.connect(func(_b: BiomeData) -> void: _encender_fogatas())
	add_child(clima)
	_crear_base()
	# Desde las cumbres se ve muy lejos: sin esto asoma el borde del mar.
	(jugador.get_node("PivoteCamara/SpringArm3D/Camera3D") as Camera3D).far = 14000.0
	_colocar_jugador(Vector2(0, 6))
	jugador.set("posicion_inicial", jugador.global_position)
	if mapa.con_crater:
		crater = Crater.new()
		crater.name = "Crater"
		crater.mapa = mapa
		crater.jugador = jugador
		add_child(crater)
		# En las pruebas del editor no sale sola: se ve con F1.
		if nueva and not modo_prueba and mapa.con_crater:
			_ultimo_seguro = crater.global_position + Vector3.UP * 1.7
			crater.preparar()

	var capa := CanvasLayer.new()
	add_child(capa)
	_info = Label.new()
	_info.position = Vector2(16, 12)
	_info.add_theme_constant_override("outline_size", 5)
	_info.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_info.visible = modo_prueba
	capa.add_child(_info)
	_cartel = Label.new()
	_cartel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_cartel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_cartel.position.y = 90
	_cartel.add_theme_font_size_override("font_size", 38)
	_cartel.add_theme_constant_override("outline_size", 9)
	_cartel.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_cartel.modulate.a = 0.0
	capa.add_child(_cartel)
	_aviso = _cartel.duplicate() as Label
	_aviso.position.y = 150
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.add_theme_font_size_override("font_size", 21)
	_aviso.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	capa.add_child(_aviso)
	plano = MapaIsla.new()
	plano.name = "MapaIsla"
	plano.isla = self
	add_child(plano)
	_poner_tapa()
	_muestra = ruinas.calentar(jugador.get_node("PivoteCamara/SpringArm3D/Camera3D"))

	Calidad.aplicar(get_tree())

	var gestor := GestorPartida.new()
	gestor.name = "GestorPartida"
	gestor.cargar_al_iniciar = not de_cero
	de_cero = false
	add_child(gestor)


# =========================================================
# PANTALLA DE CARGA Y GUARDADO
# =========================================================

func _poner_tapa() -> void:
	terreno.cargando_mundo = true
	_tapa = CanvasLayer.new()
	_tapa.layer = 20
	add_child(_tapa)
	var negro := ColorRect.new()
	negro.color = Color(0.04, 0.05, 0.07)
	negro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tapa.add_child(negro)
	var texto := EstiloMenu.etiqueta("Cargando la isla...", 30, EstiloMenu.ORO)
	texto.set_anchors_preset(Control.PRESET_CENTER)
	texto.grow_horizontal = Control.GROW_DIRECTION_BOTH
	texto.grow_vertical = Control.GROW_DIRECTION_BOTH
	negro.add_child(texto)


## Espera a que los alrededores estén listos y la pantalla de carga se haya quitado.
func esperar_listo() -> void:
	# En una partida nueva, también a que el jugador se haya levantado: así la primera miniatura
	# muestra el cráter y no la pantalla en negro.
	while _tapa != null or (crater and crater.despertando):
		await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame


# =========================================================
# COOPERATIVO (ver red/red.gd)
# =========================================================

func enemigo_de(id: Vector3i) -> Enemigo:
	return jefes.enemigo_de(id.y) if id.x == Red.X_JEFE else vida.enemigo_de(id)


func enemigos_propios() -> Array[Vector3i]:
	var lista := vida.enemigos_propios()
	for b in mapa.biomas.size():
		var e := jefes.enemigo_de(b)
		if e and not e.marioneta and not e.muerto:
			lista.append(JefesIsla.id_de(b))
	return lista


func crear_marioneta(id: Vector3i, donde: Vector3) -> Enemigo:
	return jefes.crear_marioneta(id.y, donde) if id.x == Red.X_JEFE else vida.crear_marioneta(id, donde)


func enemigo_muerto_fuera(id: Vector3i) -> void:
	if id.x == Red.X_JEFE:
		jefes.muerto_fuera(id.y)
	else:
		vida.enemigo_muerto_fuera(id)


func poner_pieza_fuera(uid: String, tipo: String, donde: Transform3D) -> void:
	for dp in Catalogo.piezas():
		if dp.tipo == tipo:
			var pieza := Pieza.crear(dp)
			pieza.uid = uid
			var padre := get_node_or_null("Construcciones")
			if padre == null:
				padre = Node3D.new()
				padre.name = "Construcciones"
				add_child(padre)
			padre.add_child(pieza)
			pieza.global_transform = donde
			return


func contenedor_recursos() -> Node3D:
	return vida


func capturar_mundo() -> Dictionary:
	return {"isla": vida.capturar(), "vestigios": ruinas.capturar(), "jefes": dificultad.capturar(), "mapa": Guardado.VERSION_MAPA, "tamano": tamano,
		"crater": mapa.con_crater}


func restaurar_mundo(datos: Dictionary) -> void:
	vida.restaurar(datos.get("isla", {}))
	ruinas.restaurar(datos.get("vestigios", {}))
	jefes.reiniciar()
	dificultad.restaurar(datos.get("jefes", []))


func tras_cargar() -> void:
	terreno.asegurar_suelo(jugador.global_position)
	_ultimo_seguro = jugador.global_position


## La usan otros sistemas (talar árboles, colocar cosas) para saber dónde está el suelo.
func altura_en(x: float, z: float) -> float:
	return mapa.altura(x, z)


## Lo llama Calidad al cambiar los gráficos.
func aplicar_hierba(ajustes: Dictionary) -> void:
	hierba.aplicar_calidad(ajustes)


## Fogata y banco en el punto de inicio.
func _crear_base() -> void:
	var fogata := StaticBody3D.new()
	fogata.name = "Fogata"
	fogata.position = Vector3(0, mapa.altura(0, 0), 0)
	Estaciones.armar_fogata(fogata)
	add_child(fogata)
	var banco := StaticBody3D.new()
	banco.name = "BancoTrabajo"
	banco.position = Vector3(3.6, mapa.altura(3.6, 2.2), 2.2)
	banco.rotation.y = atan2(-3.6, -2.2)
	Estaciones.armar_banco(banco)
	add_child(banco)


func _colocar_jugador(p: Vector2) -> void:
	var destino := Vector3(p.x, mapa.altura(p.x, p.y) + 1.7, p.y)
	terreno.asegurar_suelo(destino)
	jugador.global_position = destino
	jugador.set("velocity", Vector3.ZERO)
	_ultimo_seguro = destino


func _process(_delta: float) -> void:
	var p := jugador.global_position
	agua.global_position = Vector3(snappedf(p.x, 32.0), MapaBiomas.NIVEL_AGUA + clima.state.water_rise, snappedf(p.z, 32.0))
	# La niebla tapa el borde de lo cargado.
	ciclo.aplicar_clima(clima.state, (terreno.radio_vista - 0.5) * TerrenoTrozos.LADO)
	if _tapa:
		_frames += 1
		if _frames > 5 and not terreno.cargando_cerca():
			_muestra.queue_free()
			_tapa.queue_free()
			_tapa = null
			terreno.cargando_mundo = false
			if crater and crater.despertando:
				crater.empezar()
		return
	if crater and crater.despertando:
		return
	var b := mapa.bioma_en(p.x, p.z)
	if b and b.nombre != _bioma_actual:
		_anunciar(b, p)
	var hud = jugador.get("hud")
	if hud:
		hud.set_dificultad(dificultad.resumen() if Opciones.ver("ver_dificultad") else [], BiomasIsla.datos()[mapa.biomas.find(b)] if b else null)
	if modo_prueba:
		_info.text = "%s  ·  %d m del inicio  ·  semilla %d  ·  %s\nF2 saltar de bioma  ·  F4 otra isla  ·  F11 otro tamaño  ·  F3 calidad  ·  F1 despertar" % [
			b.nombre if b else "Mar", roundi(Vector2(p.x, p.z).length()), semilla, TAMANOS[tamano][0]]
		_info.text += "  ·  F6 evento del bioma  ·  F7 siguiente ruina  ·  F10 siguiente jefe"


func _exit_tree() -> void:
	if Red.en_linea() and Red.nodo().isla == self:
		Red.nodo().isla = null
	if Dificultad.activa == dificultad:
		Dificultad.activa = null


func _al_cambiar_dificultad(texto: String) -> void:
	var mejora := dificultad.mejoras()
	if texto == "":
		jugador.fijar_mejora_jefes(mejora)
		return
	if not is_instance_valid(jefes.ultimo) or jefes.ultimo.global_position.distance_to(jugador.global_position) > Red.CERCA:
		# Lo ha vencido otro lejos de aquí: la fuerza llega igual, sin escena.
		jugador.fijar_mejora_jefes(mejora)
		_avisar("Un jefe ha caído lejos de aquí y su fuerza te alcanza\n" + texto)
		return
	var gana: Vector2 = mejora - jugador.mejora_jefes
	var cuantos := dificultad.jefes.size()
	var a := Absorcion.crear(self, jefes.ultimo, jugador)
	a.terminada.connect(func() -> void:
		jugador.fijar_mejora_jefes(mejora)
		jugador.agregar_trauma(0.35)
		var frase := String(Absorcion.FRASES.get(cuantos, ""))
		jugador.hud.avisar("%sAbsorbes al jefe: +%d vida  ·  +%d estamina\n%s" % ["«%s»\n" % frase if frase != "" else "", roundi(gana.x), roundi(gana.y), texto]))


func _avisar(texto: String) -> void:
	_aviso.text = texto
	if _tween_aviso:
		_tween_aviso.kill()
	_tween_aviso = create_tween()
	var t := _tween_aviso
	t.tween_property(_aviso, "modulate:a", 1.0, 0.4)
	t.tween_interval(4.5)
	t.tween_property(_aviso, "modulate:a", 0.0, 1.0)


## Las tormentas de polvo y las ventiscas apagan las fogatas que no tienen techo.
func _apagar_fogatas(apaga: bool) -> void:
	if not apaga:
		return
	for f in get_tree().get_nodes_in_group("estaciones"):
		if f.get_meta("estacion", "") == "fogata" and (f as Node3D).global_position.distance_to(jugador.global_position) < 80.0:
			var p := (f as Node3D).global_position
			var consulta := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.6, p + Vector3.UP * 9.0)
			if get_world_3d().direct_space_state.intersect_ray(consulta).is_empty():
				Estaciones.encender(f, false)


func _encender_fogatas() -> void:
	for f in get_tree().get_nodes_in_group("estaciones"):
		if f.get_meta("apagada", false):
			Estaciones.encender(f, true)


## Cartel con el nombre al entrar de lleno en un bioma (no al rozar la frontera).
func _anunciar(b: DatosBioma, p: Vector3) -> void:
	if mapa.pesos(p.x, p.z)[mapa.biomas.find(b)] < 0.95:
		return
	_bioma_actual = b.nombre
	_cartel.text = b.nombre
	var t := create_tween()
	t.tween_property(_cartel, "modulate:a", 1.0, 0.6)
	t.tween_interval(2.0)
	t.tween_property(_cartel, "modulate:a", 0.0, 1.2)


## Mar adentro la corriente te va devolviendo a la costa: desde aquí ya tira.
const MAR_ABIERTO := 1.12


func _physics_process(_delta: float) -> void:
	var p := jugador.global_position
	var natacion: Natacion = jugador.get("natacion")
	var lejos := mapa.distancia(p.x, p.z) - MAR_ABIERTO
	if lejos > 0.0 and natacion.nadando:
		if natacion.corriente == Vector3.ZERO:
			_avisar("La corriente te devuelve a la costa")
		natacion.corriente = Vector3(-p.x, 0.0, -p.z).normalized() * clampf(lejos * 90.0, 1.0, 9.0)
	else:
		natacion.corriente = Vector3.ZERO
	# Por si algo te saca del mundo.
	if p.y < MapaBiomas.FONDO_MAR - 12.0:
		jugador.global_position = _ultimo_seguro + Vector3.UP
		jugador.set("velocity", Vector3.ZERO)
	elif jugador.call("is_on_floor"):
		_ultimo_seguro = p


## Altura de la superficie del agua. Es la misma en toda la isla: donde el suelo queda por encima, está seco.
func nivel_agua_en(_x: float, _z: float) -> float:
	return MapaBiomas.NIVEL_AGUA + clima.state.water_rise


func _unhandled_key_input(evento: InputEvent) -> void:
	var tecla := evento as InputEventKey
	if not modo_prueba or tecla == null or not tecla.pressed or tecla.echo:
		return
	match tecla.keycode:
		KEY_F1:
			if crater and not crater.despertando:
				crater.preparar()
				crater.empezar()
		KEY_F2:
			ir_a_bioma((_bioma_prueba + 1) % mapa.biomas.size())
		KEY_F10:
			ir_a_jefe()
		KEY_F7:
			ir_a_ruina()
		KEY_F6:
			clima.trigger_event()
		KEY_F4:
			_otra_isla(tamano)
		KEY_F11:
			_otra_isla(TAMANOS.keys()[(TAMANOS.keys().find(tamano) + 1) % TAMANOS.size()])


func _otra_isla(nuevo: String) -> void:
	GeneradorMundo.semilla_pendiente = randi() % 1000000
	tamano_pendiente = nuevo
	de_cero = true
	get_tree().reload_current_scene()


## Lleva al jugador al sitio llano y seco más cercano al inicio donde ese bioma manda claramente.
func ir_a_bioma(indice: int) -> bool:
	_bioma_prueba = indice
	for r in range(0, int(mapa.radio), 20):
		for i in 24:
			var p := Vector2.from_angle(TAU * i / 24.0) * r
			if mapa.pesos(p.x, p.y)[indice] < 0.95 or mapa.distancia(p.x, p.y) > 0.95:
				continue
			var h := mapa.altura(p.x, p.y)
			if h > 0.4 and _es_llano(p, 3.0, 1.5) and _es_llano(p, 18.0, 7.0):
				_colocar_jugador(p)
				return true
	return false


## Lleva al jugador a la siguiente ruina, de la más cercana al inicio a la más lejana.
func ir_a_ruina() -> bool:
	var celdas := int(mapa.radio / MapaBiomas.CELDA_RUINAS) + 1
	while _anillo_ruina <= celdas:
		if _cola_ruinas.is_empty():
			for x in range(-_anillo_ruina - 1, _anillo_ruina + 1):
				for z in range(-_anillo_ruina - 1, _anillo_ruina + 1):
					if maxi(absi(x * 2 + 1), absi(z * 2 + 1)) == _anillo_ruina * 2 + 1:
						_cola_ruinas.append(Vector2i(x, z))
			_anillo_ruina += 1
		while not _cola_ruinas.is_empty():
			var s := mapa.sitio_en(_cola_ruinas.pop_back())
			if s:
				# Delante de la fachada.
				var frente := Vector2(sin(s.giro), cos(s.giro)) * (s.radio + 5.0)
				_colocar_jugador(s.pos + frente)
				return true
	_anillo_ruina = 0
	return false


## Lleva al jugador cerca del siguiente jefe que quede vivo.
func ir_a_jefe() -> bool:
	var datos := BiomasIsla.datos()
	for k in datos.size():
		_jefe_prueba = (_jefe_prueba + 1) % datos.size()
		var b := datos[_jefe_prueba]
		if not dificultad.tiene_jefe(b) or dificultad.jefes.has(String(b.id)):
			continue
		var sitio: Vector3 = jefes.buscar(_jefe_prueba)
		for a in 16:
			var p := Vector2(sitio.x, sitio.z) + Vector2.from_angle(TAU * a / 16.0) * 28.0
			if mapa.altura(p.x, p.y) > 0.3 and not mapa.en_ruina(p.x, p.y, 1.1) and _es_llano(p, 3.0, 2.0):
				_colocar_jugador(p)
				return true
	return false


func _es_llano(p: Vector2, distancia: float, desnivel: float) -> bool:
	var h := mapa.altura(p.x, p.y)
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var q := p + d * distancia
		if absf(mapa.altura(q.x, q.y) - h) > desnivel:
			return false
	return true


func _crear_agua() -> void:
	var plano := PlaneMesh.new()
	plano.size = Vector2(26000, 26000)
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 color_hondo : source_color = vec3(0.05, 0.2, 0.28);
uniform vec3 color_claro : source_color = vec3(0.25, 0.5, 0.56);
varying vec3 mundo;
void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	// Ondas solo en la normal: baratas y sin subdividir el plano.
	vec2 p = mundo.xz;
	float cerca = 1.0 - smoothstep(20.0, 120.0, length(VERTEX));
	vec3 n = normalize(vec3(
		cos(p.x * 0.9 + TIME * 1.1) * 0.06 + cos(p.x * 0.5 + p.y * 0.8 - TIME * 0.8) * 0.05,
		1.0 / max(cerca, 0.05),
		cos(p.y * 0.8 - TIME * 0.9) * 0.06 + cos(p.y * 0.6 - p.x * 0.7 + TIME) * 0.05));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(color_hondo, color_claro, fres);
	ALPHA = mix(0.75, 0.95, fres);
	if (!FRONT_FACING) {
		// Desde abajo, un techo claro que se mueve.
		ALBEDO = mix(vec3(0.35, 0.62, 0.68), vec3(0.75, 0.93, 0.95), smoothstep(0.02, 0.1, abs(n.x) + abs(n.z)));
		ALPHA = 0.55;
	}
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	agua = MeshInstance3D.new()
	agua.name = "Mar"
	agua.mesh = plano
	agua.material_override = mat
	agua.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(agua)
