class_name Isla
extends Node3D
## Isla grande con biomas. Se entra desde el menú principal (Nueva partida).
## Si la abres directamente desde el editor (F6) usa una partida aparte, «Pruebas de la isla»,
## con teclas de prueba: F2 = saltar al siguiente bioma, F4 = empezar otra isla.

const RUTA_PRUEBAS := "user://partidas/pruebas_de_la_isla.json"

@export var semilla: int = 2026

## Lo lee el guardado para saber qué escena abrir.
var tipo_mundo := "isla"
## F4: empezar de cero sin cargar la partida de pruebas.
static var de_cero := false

var mapa: MapaBiomas
var terreno: TerrenoTrozos
var vida: VidaIsla
var hierba: HierbaIsla
var ciclo: CicloDia
var agua: MeshInstance3D
var jugador: Node3D
var modo_prueba := false
var _info: Label
var _cartel: Label
var _bioma_actual := ""
var _tapa: CanvasLayer
var _frames := 0
var _ultimo_seguro := Vector3.ZERO
var _bioma_prueba := 0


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
	mapa = MapaBiomas.new(semilla)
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
	_crear_base()
	_colocar_jugador(Vector2(0, 6))
	jugador.set("posicion_inicial", jugador.global_position)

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
	_poner_tapa()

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
	while _tapa != null:
		await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame


func contenedor_recursos() -> Node3D:
	return vida


func capturar_mundo() -> Dictionary:
	return {"isla": vida.capturar()}


func restaurar_mundo(datos: Dictionary) -> void:
	vida.restaurar(datos.get("isla", {}))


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
	agua.global_position = Vector3(snappedf(p.x, 32.0), MapaBiomas.NIVEL_AGUA, snappedf(p.z, 32.0))
	# La niebla tapa el borde de lo cargado.
	var vista := (terreno.radio_vista - 0.5) * TerrenoTrozos.LADO
	ciclo.entorno.fog_depth_begin = vista * 0.3
	ciclo.entorno.fog_depth_end = vista
	if _tapa:
		_frames += 1
		if _frames > 5 and not terreno.cargando_cerca():
			_tapa.queue_free()
			_tapa = null
			terreno.cargando_mundo = false
		return
	var b := mapa.bioma_en(p.x, p.z)
	if b and b.nombre != _bioma_actual:
		_anunciar(b, p)
	if modo_prueba:
		_info.text = "%s  ·  %d m del inicio  ·  semilla %d\nF2 saltar de bioma  ·  F4 otra isla  ·  F3 calidad" % [
			b.nombre if b else "Mar", roundi(Vector2(p.x, p.z).length()), semilla]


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


## Todavía no se puede nadar: mar adentro no se pasa.
func _physics_process(_delta: float) -> void:
	var p := jugador.global_position
	if mapa.distancia(p.x, p.z) > 0.8 and mapa.altura(p.x, p.z) < -1.4:
		jugador.global_position = Vector3(_ultimo_seguro.x, maxf(p.y, _ultimo_seguro.y), _ultimo_seguro.z)
	elif jugador.call("is_on_floor"):
		_ultimo_seguro = p


func _unhandled_key_input(evento: InputEvent) -> void:
	var tecla := evento as InputEventKey
	if not modo_prueba or tecla == null or not tecla.pressed or tecla.echo:
		return
	match tecla.keycode:
		KEY_F2:
			ir_a_bioma((_bioma_prueba + 1) % mapa.biomas.size())
		KEY_F4:
			GeneradorMundo.semilla_pendiente = randi() % 1000000
			de_cero = true
			get_tree().reload_current_scene()


## Lleva al jugador al sitio llano y seco más cercano al inicio donde ese bioma manda claramente.
func ir_a_bioma(indice: int) -> bool:
	_bioma_prueba = indice
	for r in range(0, int(mapa.radio), 20):
		for i in 24:
			var p := Vector2.from_angle(TAU * i / 24.0) * r
			if mapa.pesos(p.x, p.y, MapaBiomas.MEZCLA_ALTURA)[indice] < 0.9 or mapa.distancia(p.x, p.y) > 0.8:
				continue
			var h := mapa.altura(p.x, p.y)
			if h > 0.4 and _es_llano(p, 3.0, 1.5) and _es_llano(p, 18.0, 7.0):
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
	plano.size = Vector2(7000, 7000)
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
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
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(color_hondo, color_claro, fres);
	ALPHA = mix(0.75, 0.95, fres);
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
