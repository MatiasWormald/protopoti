class_name CicloDia
extends Node3D
## Ciclo de día y noche: mueve el sol y la luna, y ajusta cielo, luz ambiental y niebla.
## Crea su propia luz y WorldEnvironment (no pongas otro WorldEnvironment en la escena).

signal hora_cambiada(hora: float)

## Duración de un día completo en minutos reales (Minecraft usa 20).
@export var duracion_dia_minutos: float = 20.0
@export_range(0.0, 24.0, 0.25) var hora: float = 8.0
@export var pausado: bool = false
## Cuánto se oscurece el cielo por debajo del horizonte (0 cuando hay mar abierto, para que no se note la línea).
@export_range(0.0, 1.0) var oscuro_bajo_horizonte: float = 0.3

var sol: DirectionalLight3D
var luna: DirectionalLight3D
var entorno: Environment
var cielo: ProceduralSkyMaterial

# Colores del cielo: noche, amanecer/atardecer, día.
const CIELO_ARRIBA := [Color(0.02, 0.03, 0.08), Color(0.22, 0.28, 0.5), Color(0.28, 0.5, 0.85)]
const CIELO_HORIZONTE := [Color(0.05, 0.06, 0.12), Color(0.95, 0.55, 0.32), Color(0.68, 0.78, 0.9)]
const SUELO := [Color(0.02, 0.02, 0.03), Color(0.25, 0.2, 0.18), Color(0.3, 0.32, 0.3)]

## Clima del bioma: lo pone la isla. `peso_clima` 0 = cielo normal.
var peso_clima := 0.0
var color_niebla_clima := Color(1, 1, 1)
var color_sol_clima := Color(1, 1, 1)
var fuerza_sol := 1.0
## 1 = la cámara está bajo el agua: se ve poco y todo azul. Lo pone Natacion.
var bajo_agua := 0.0
const AGUA := Color(0.17, 0.47, 0.55)
var _niebla_antes := Vector3.ZERO

var _ultimo_minuto := -1


func _ready() -> void:
	add_to_group("ciclo_dia")
	cielo = ProceduralSkyMaterial.new()
	cielo.sun_angle_max = 25.0
	var sky := Sky.new()
	sky.sky_material = cielo

	entorno = Environment.new()
	entorno.background_mode = Environment.BG_SKY
	entorno.sky = sky
	entorno.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	entorno.tonemap_mode = Environment.TONE_MAPPER_AGX
	entorno.ssao_enabled = true
	entorno.ssao_radius = 1.5
	entorno.glow_enabled = true
	entorno.glow_intensity = 0.4
	entorno.glow_bloom = 0.05
	entorno.fog_enabled = true
	entorno.fog_mode = Environment.FOG_MODE_DEPTH
	entorno.fog_depth_begin = 25.0
	entorno.fog_depth_end = 140.0
	entorno.fog_sky_affect = 0.25
	entorno.volumetric_fog_enabled = true
	entorno.volumetric_fog_density = 0.003
	entorno.volumetric_fog_length = 80.0

	var we := WorldEnvironment.new()
	we.environment = entorno
	add_child(we)

	sol = DirectionalLight3D.new()
	sol.name = "Sol"
	sol.shadow_enabled = true
	sol.directional_shadow_max_distance = 80.0
	add_child(sol)

	luna = DirectionalLight3D.new()
	luna.name = "Luna"
	luna.light_color = Color(0.55, 0.65, 1.0)
	luna.shadow_enabled = true
	luna.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(luna)

	_aplicar()


func _process(delta: float) -> void:
	if not pausado:
		hora = fmod(hora + delta * 24.0 / (duracion_dia_minutos * 60.0), 24.0)
	_aplicar()
	var minuto := int(hora * 60.0)
	if minuto != _ultimo_minuto:
		_ultimo_minuto = minuto
		hora_cambiada.emit(hora)


## Niebla y sol del clima. `vista` = metros que se ven con el cielo despejado.
func aplicar_clima(e: HazardState, vista: float) -> void:
	vista = minf(vista, e.current_visibility)
	entorno.fog_depth_begin = maxf(vista * lerpf(0.05, 0.3, smoothstep(20.0, 90.0, vista)), 4.5)
	# La cámara va 4 m detrás: la niebla empieza después del personaje.
	entorno.fog_depth_end = vista + 4.0
	# Con niebla cerrada tampoco se ve el cielo.
	entorno.fog_sky_affect = lerpf(0.95, 0.25, smoothstep(30.0, 220.0, vista))
	peso_clima = e.tint
	color_niebla_clima = e.fog_color
	color_sol_clima = e.sun_color
	fuerza_sol = e.sun_energy / 1.2 * (1.0 - 0.5 * e.event_level * float(e.event != BiomeData.HazardEvent.WIND_GUST))


## 0 = noche cerrada, 1 = pleno día (con transición suave al amanecer y atardecer).
func luz_dia() -> float:
	var s := sin((hora - 6.0) / 12.0 * PI)
	return smoothstep(-0.15, 0.35, s)


func es_de_noche() -> bool:
	return luz_dia() < 0.25


func _aplicar() -> void:
	var d := luz_dia()
	# Cerca del horizonte (amanecer/atardecer) predominan los colores cálidos.
	var crepusculo := 1.0 - absf(d - 0.5) * 2.0

	# El sol da una vuelta completa al día: a las 6 sale, a las 12 está arriba, a las 18 se pone.
	var giro := (hora - 6.0) / 12.0 * 180.0
	sol.rotation_degrees = Vector3(-giro, -35.0, 0.0)
	luna.rotation_degrees = Vector3(-giro + 180.0, -35.0, 0.0)

	sol.light_energy = 1.3 * d
	sol.visible = d > 0.01
	# Solo la luz que manda hace sombras: calcular las dos a la vez duplicaba el coste.
	sol.shadow_enabled = d >= 0.35
	luna.shadow_enabled = d < 0.35
	sol.light_color = Color(1.0, 0.62, 0.38).lerp(Color(1.0, 0.97, 0.92), clampf(d * 1.4 - 0.3, 0.0, 1.0))
	luna.light_energy = 0.22 * (1.0 - d)
	luna.visible = d < 0.99

	cielo.sky_top_color = _mezcla(CIELO_ARRIBA, d, crepusculo)
	cielo.sky_horizon_color = _mezcla(CIELO_HORIZONTE, d, crepusculo)
	cielo.ground_horizon_color = cielo.sky_horizon_color.darkened(oscuro_bajo_horizonte)
	cielo.ground_bottom_color = _mezcla(SUELO, d, crepusculo)
	cielo.sky_energy_multiplier = lerpf(0.35, 1.0, d)

	entorno.ambient_light_energy = lerpf(0.25, 1.0, d)
	var niebla := cielo.sky_horizon_color
	if peso_clima > 0.0:
		# De noche la niebla del bioma también se oscurece.
		niebla = niebla.lerp(color_niebla_clima * lerpf(0.12, 1.0, d), peso_clima)
		sol.light_color = sol.light_color.lerp(color_sol_clima, peso_clima * 0.6 * d)
		sol.light_energy *= lerpf(1.0, fuerza_sol, peso_clima)
		cielo.sky_horizon_color = cielo.sky_horizon_color.lerp(niebla, peso_clima)
		cielo.ground_horizon_color = cielo.sky_horizon_color.darkened(oscuro_bajo_horizonte)
	entorno.fog_light_color = niebla
	entorno.volumetric_fog_albedo = niebla.lightened(0.2)
	_niebla_de_agua(d)


## Bajo el agua la niebla empieza en la cara y a los 30 metros ya no se ve nada.
func _niebla_de_agua(d: float) -> void:
	if bajo_agua <= 0.0:
		if _niebla_antes != Vector3.ZERO:
			entorno.fog_depth_begin = _niebla_antes.x
			entorno.fog_depth_end = _niebla_antes.y
			entorno.fog_sky_affect = _niebla_antes.z
			_niebla_antes = Vector3.ZERO
		return
	if _niebla_antes == Vector3.ZERO:
		_niebla_antes = Vector3(entorno.fog_depth_begin, entorno.fog_depth_end, entorno.fog_sky_affect)
	entorno.fog_light_color = AGUA * lerpf(0.12, 1.0, d)
	entorno.fog_depth_begin = 1.0
	entorno.fog_depth_end = 32.0
	entorno.fog_sky_affect = 1.0


func _mezcla(colores: Array, d: float, crepusculo: float) -> Color:
	var base: Color = (colores[0] as Color).lerp(colores[2], d)
	return base.lerp(colores[1], crepusculo * 0.75)


func texto_hora() -> String:
	return "%02d:%02d" % [int(hora), int(fmod(hora, 1.0) * 60.0)]
