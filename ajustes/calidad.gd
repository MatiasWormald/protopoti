class_name Calidad
extends RefCounted
## Calidad gráfica: Baja, Media o Alta (F3 para cambiar). Se guarda en user://ajustes.cfg,
## separado de la partida. Los valores de cada nivel están en AJUSTES: cámbialos ahí.

const RUTA := "user://ajustes.cfg"
const NIVELES: Array[String] = ["bajo", "medio", "alto"]
const NOMBRES := {"bajo": "Baja", "medio": "Media", "alto": "Alta"}

const AJUSTES := {
	"bajo": {
		"hierba_densidad": 0.35, "hierba_distancia": 28.0,
		"ssao": false, "glow": false, "niebla_volumetrica": false,
		"sombra_distancia": 40.0, "sombra_fogata": false,
		# Dibuja el 3D a menos resolución y lo reescala con FSR (la interfaz sigue nítida).
		"escala_3d": 0.77,
		"distancia_arboles": 90.0,
		"trozos_vista": 4,
		"roca_detallada": false, "particulas_clima": 0.35,
	},
	"medio": {
		"hierba_densidad": 0.7, "hierba_distancia": 42.0,
		"ssao": false, "glow": true, "niebla_volumetrica": false,
		"sombra_distancia": 60.0, "sombra_fogata": false,
		"escala_3d": 1.0,
		"distancia_arboles": 130.0,
		"trozos_vista": 6,
		"roca_detallada": true, "particulas_clima": 0.7,
	},
	"alto": {
		"hierba_densidad": 1.0, "hierba_distancia": 60.0,
		"ssao": true, "glow": true, "niebla_volumetrica": true,
		"sombra_distancia": 80.0, "sombra_fogata": true,
		"escala_3d": 1.0,
		"distancia_arboles": 0.0,  # 0 = sin límite
		"trozos_vista": 8,
		"roca_detallada": true, "particulas_clima": 1.0,
	},
}

static var nivel := ""


static func actual() -> Dictionary:
	if nivel == "":
		var cfg := ConfigFile.new()
		var n := "medio"
		if cfg.load(RUTA) == OK:
			n = String(cfg.get_value("graficos", "calidad", "medio"))
		nivel = n if n in NIVELES else "medio"
	return AJUSTES[nivel]


static func nombre() -> String:
	actual()
	return NOMBRES[nivel]


## Pasa al siguiente nivel (Baja → Media → Alta → Baja), lo guarda y lo aplica.
static func siguiente(arbol: SceneTree) -> String:
	actual()
	cambiar(NIVELES[(NIVELES.find(nivel) + 1) % NIVELES.size()], arbol)
	return nombre()


static func cambiar(nuevo: String, arbol: SceneTree) -> void:
	if not nuevo in NIVELES:
		return
	nivel = nuevo
	var cfg := ConfigFile.new()
	cfg.load(RUTA)
	cfg.set_value("graficos", "calidad", nivel)
	cfg.save(RUTA)
	aplicar(arbol)


static func aplicar(arbol: SceneTree) -> void:
	var a := actual()

	var ciclo := arbol.get_first_node_in_group("ciclo_dia")
	if ciclo:
		var entorno: Environment = ciclo.get("entorno")
		entorno.ssao_enabled = a["ssao"]
		entorno.glow_enabled = a["glow"]
		entorno.volumetric_fog_enabled = a["niebla_volumetrica"]
		(ciclo.get("sol") as DirectionalLight3D).directional_shadow_max_distance = a["sombra_distancia"]
		(ciclo.get("luna") as DirectionalLight3D).directional_shadow_max_distance = a["sombra_distancia"]

	var generador := arbol.get_first_node_in_group("generador_mundo")
	if generador and generador.has_method("aplicar_hierba"):
		generador.call("aplicar_hierba", a)

	for t in arbol.get_nodes_in_group("terreno_trozos"):
		t.call("aplicar_calidad", a)

	for c in arbol.get_nodes_in_group("clima"):
		c.call("aplicar_calidad", a)

	for luz in arbol.get_nodes_in_group("luces_fogata"):
		(luz as Light3D).shadow_enabled = a["sombra_fogata"]

	for r in arbol.get_nodes_in_group("recursos"):
		var vista = r.get("visual")
		if vista is GeometryInstance3D:
			(vista as GeometryInstance3D).visibility_range_end = a["distancia_arboles"]

	var vp := arbol.root
	var escala: float = a["escala_3d"]
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if escala < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = escala
