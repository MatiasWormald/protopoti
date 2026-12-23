class_name BiomasIsla
extends RefCounted
## Convierte los biomas de biomes/biomes_config.json en fichas que entiende la isla.
## Colores y relieve salen del JSON. Plantas, hierba y enemigos salen de VIDA: es provisional,
## con las mallas que ya hay, hasta tener los modelos de cada bioma (Fase 3).

# Son rutas y no `preload`: los enemigos y animales acaban dependiendo de este archivo, y con el bucle
# el juego exportado no podría abrir sus escenas. Se cargan al hacer las fichas.
const BANDIDO := "res://enemigos/enemigo_bandido.tscn"
const ACECHADOR := "res://enemigos/enemigo_acechador.tscn"
const BRUTO := "res://enemigos/enemigo_bruto.tscn"
const ACORAZADO := "res://enemigos/enemigo_acorazado.tscn"

const CIERVO := "res://animales/ciervo.tscn"
const AVE := "res://animales/ave.tscn"
const FOCA := "res://animales/foca.tscn"
const GUANACO := "res://animales/camelido.tscn"

## id -> [animales, cuántos de media por trozo]. Las focas solo salen junto a la orilla.
const FAUNA := {
	"tundra_artica": [[CIERVO, FOCA, FOCA, FOCA], 0.9],
	"estepa_subantartica": [[GUANACO, GUANACO, AVE], 0.6],
	"fiordos_brumosos": [[CIERVO, AVE, FOCA, FOCA], 0.8],
	"bosque_caducifolio": [[CIERVO, CIERVO, AVE], 0.8],
	"bosque_austral_volcanico": [[GUANACO, AVE], 0.5],
	"pantanos_aluviales": [[AVE, AVE, CIERVO], 0.8],
	"canones_rojos": [[CIERVO, AVE], 0.4],
	"desierto_costero": [[AVE, GUANACO, FOCA, FOCA], 0.6],
	"sierras_volcanicas": [[AVE, CIERVO], 0.3],
	"bosque_niebla": [[AVE, AVE, CIERVO], 0.7],
	"altiplano_andino": [[GUANACO, GUANACO, AVE], 0.8],
	"selva_karstica": [[AVE, AVE, CIERVO], 0.8],
	"selva_fluvial": [[AVE, AVE, CIERVO], 0.8],
	"archipielago_insular": [[AVE], 0.7],
	"manglar_estuario": [[AVE, AVE, CIERVO], 0.7],
}

const MEDIDAS := "res://assets/blender_exports/kits.json"

const PIEDRA_CON_SILEX := {"piedra": [3, 6], "silex": [1, 2]}
const NIEVE := Color(2.4, 1.7, 2.5)
const SAL := Color(2.2, 1.9, 1.9)

## id -> plantas: [tipo, cantidad por trozo de 64 m, agrupado, tinte, botín]; hierba y flores (0-1);
## enemigos y cuántos de media por trozo.
const VIDA := {
	"tundra_artica": {"plantas": [["roca", 6.0, 0.3, Color(1.3, 1.45, 1.6), PIEDRA_CON_SILEX], ["rama", 2.0, 0.0], ["piedra", 3.0, 0.0]],
		"hierba": 0.0, "enemigos": [BRUTO], "cuantos": 0.45},
	"estepa_subantartica": {"plantas": [["seco", 5.0, 0.8, Color(0.85, 0.75, 0.6)], ["pino", 4.0, 0.9, Color(0.9, 0.85, 0.6)], ["arbusto", 5.0, 0.3, Color(1.0, 0.85, 0.5)], ["rama", 4.0, 0.2], ["piedra", 4.0, 0.0]],
		"hierba": 0.55, "color_hierba": Color(0.62, 0.55, 0.28), "enemigos": [BANDIDO, BRUTO], "cuantos": 0.4},
	"fiordos_brumosos": {"plantas": [["pino", 48.0, 0.4, Color(0.6, 0.72, 0.68)], ["roca", 5.0, 0.2, Color(0.7, 0.78, 0.74), PIEDRA_CON_SILEX], ["setas", 3.0, 0.3], ["rama", 5.0, 0.2]],
		"hierba": 0.35, "color_hierba": Color(0.26, 0.4, 0.22), "enemigos": [BANDIDO, ACECHADOR], "cuantos": 0.7},
	"bosque_caducifolio": {"plantas": [["roble", 34.0, 0.5, Color(1.9, 0.95, 0.4)], ["pino", 6.0, 0.6, Color(0.8, 0.85, 0.6)], ["arbusto", 5.0, 0.3, Color(1.4, 0.9, 0.5)], ["setas", 6.0, 0.3], ["rama", 7.0, 0.2], ["piedra", 3.0, 0.0]],
		"hierba": 0.45, "color_hierba": Color(0.55, 0.45, 0.2), "flores": 0.1, "enemigos": [BANDIDO, BANDIDO, ACECHADOR], "cuantos": 0.8},
	"bosque_austral_volcanico": {"plantas": [["pino", 26.0, 0.6, Color(0.7, 0.85, 0.6)], ["roble", 12.0, 0.4, Color(0.5, 0.65, 0.42)], ["roca", 5.0, 0.2, Color(0.4, 0.4, 0.42), PIEDRA_CON_SILEX], ["setas", 4.0, 0.3], ["rama", 5.0, 0.2]],
		"hierba": 0.3, "color_hierba": Color(0.3, 0.38, 0.2), "enemigos": [ACECHADOR, BRUTO], "cuantos": 0.7},
	"pantanos_aluviales": {"plantas": [["seco", 22.0, 0.5, Color(0.7, 0.66, 0.6)], ["arbusto", 4.0, 0.3, Color(0.6, 0.65, 0.4)], ["setas", 3.0, 0.4], ["rama", 6.0, 0.2]],
		"hierba": 0.4, "color_hierba": Color(0.38, 0.42, 0.2), "enemigos": [ACECHADOR, ACORAZADO], "cuantos": 0.8},
	"canones_rojos": {"plantas": [["roca", 9.0, 0.3, Color(1.45, 0.75, 0.5), PIEDRA_CON_SILEX], ["seco", 2.0, 0.6, Color(1.1, 0.85, 0.6)], ["arbusto", 3.0, 0.3, Color(1.0, 0.95, 0.6)], ["piedra", 6.0, 0.0]],
		"hierba": 0.05, "color_hierba": Color(0.68, 0.5, 0.28), "enemigos": [BANDIDO, BRUTO], "cuantos": 0.6},
	"desierto_costero": {"plantas": [["roca", 2.0, 0.0, Color(1.5, 1.25, 0.9)], ["seco", 1.2, 0.5, Color(1.2, 1.0, 0.75)], ["piedra", 2.0, 0.0], ["rama", 2.0, 0.0]],
		"hierba": 0.03, "color_hierba": Color(0.75, 0.65, 0.38), "enemigos": [BANDIDO], "cuantos": 0.4},
	"sierras_volcanicas": {"plantas": [["roca", 12.0, 0.3, Color(0.3, 0.28, 0.32), {"piedra": [2, 4], "silex": [2, 3]}], ["seco", 4.0, 0.5, Color(0.5, 0.45, 0.42)], ["piedra", 5.0, 0.0]],
		"hierba": 0.05, "color_hierba": Color(0.5, 0.45, 0.28), "enemigos": [ACORAZADO, BRUTO], "cuantos": 0.6},
	"bosque_niebla": {"plantas": [["roble", 24.0, 0.5, Color(0.55, 0.75, 0.6)], ["pino", 10.0, 0.5, Color(0.65, 0.8, 0.7)], ["arbusto", 5.0, 0.3, Color(0.6, 0.8, 0.55)], ["roca", 5.0, 0.2, Color(0.65, 0.75, 0.6)], ["setas", 5.0, 0.3], ["rama", 4.0, 0.2]],
		"hierba": 0.45, "color_hierba": Color(0.3, 0.48, 0.26), "flores": 0.3, "enemigos": [ACECHADOR], "cuantos": 0.7},
	"altiplano_andino": {"plantas": [["roca", 7.0, 0.3, Color(0.95, 0.9, 0.85), PIEDRA_CON_SILEX], ["arbusto", 2.0, 0.4, Color(1.1, 0.95, 0.55)], ["piedra", 6.0, 0.0]],
		"hierba": 0.3, "color_hierba": Color(0.72, 0.64, 0.34), "enemigos": [BRUTO], "cuantos": 0.6},
	"selva_karstica": {"plantas": [["roble", 40.0, 0.4, Color(0.6, 0.95, 0.45)], ["arbusto", 9.0, 0.2, Color(0.6, 0.95, 0.4)], ["roca", 6.0, 0.4, Color(1.35, 1.3, 1.1), PIEDRA_CON_SILEX], ["setas", 3.0, 0.3], ["rama", 5.0, 0.2]],
		"hierba": 0.6, "color_hierba": Color(0.3, 0.52, 0.18), "flores": 0.3, "enemigos": [ACECHADOR, ACECHADOR, ACORAZADO], "cuantos": 0.9},
	"selva_fluvial": {"plantas": [["roble", 52.0, 0.25, Color(0.45, 0.8, 0.35)], ["arbusto", 12.0, 0.2, Color(0.5, 0.85, 0.35)], ["setas", 4.0, 0.3], ["rama", 7.0, 0.2]],
		"hierba": 0.75, "color_hierba": Color(0.22, 0.44, 0.14), "flores": 0.2, "enemigos": [ACECHADOR], "cuantos": 0.9},
	"archipielago_insular": {"plantas": [["roble", 9.0, 0.7, Color(0.75, 1.1, 0.45)], ["arbusto", 5.0, 0.4, Color(0.7, 1.0, 0.45)], ["roca", 4.0, 0.2, Color(0.6, 0.56, 0.54)], ["rama", 6.0, 0.0], ["piedra", 4.0, 0.0]],
		"hierba": 0.25, "color_hierba": Color(0.5, 0.66, 0.28), "flores": 0.4, "enemigos": [BANDIDO], "cuantos": 0.5},
	"manglar_estuario": {"plantas": [["seco", 34.0, 0.3, Color(0.6, 0.62, 0.42)], ["arbusto", 8.0, 0.3, Color(0.45, 0.7, 0.32)], ["rama", 7.0, 0.2]],
		"hierba": 0.3, "color_hierba": Color(0.26, 0.38, 0.16), "enemigos": [ACECHADOR, ACORAZADO], "cuantos": 0.8},
	"glaciar_ceniza": {"plantas": [["roca", 14.0, 0.3, Color(0.22, 0.24, 0.32), {"piedra": [2, 4], "silex": [3, 5]}], ["seco", 3.0, 0.5, Color(0.2, 0.2, 0.24)]],
		"hierba": 0.0, "enemigos": [ACORAZADO, BRUTO], "cuantos": 1.4},
	"salares_sumergidos": {"plantas": [["roca", 9.0, 0.4, SAL, {"piedra": [2, 4], "silex": [3, 5]}], ["seco", 4.0, 0.5, SAL]],
		"hierba": 0.0, "enemigos": [ACORAZADO, ACECHADOR], "cuantos": 1.4},
	"selva_petrificada": {"plantas": [["seco", 26.0, 0.3, Color(0.75, 0.62, 0.68)], ["roca", 9.0, 0.3, Color(0.45, 0.8, 0.85), {"piedra": [2, 4], "silex": [3, 5]}]],
		"hierba": 0.0, "enemigos": [BRUTO, ACORAZADO, ACECHADOR], "cuantos": 1.4},
}

static var _datos: BiomeDatabase
static var _medidas := {}
static var _fichas: Array[DatosBioma] = []
static var _con_pradera: Array[BiomeData] = []


static func base_de_datos() -> BiomeDatabase:
	if _datos == null:
		_datos = BiomeDatabase.load_default()
	return _datos


## Una ficha por bioma, en el mismo orden que `base_de_datos().biomes`.
static func fichas() -> Array[DatosBioma]:
	if _fichas.is_empty():
		for b: BiomeData in base_de_datos().biomes:
			_fichas.append(_ficha(b))
	return _fichas


## Los BiomeData de la isla, en el mismo orden que MapaBiomas.biomas. El primero es la pradera,
## que no tiene peligros.
static func datos() -> Array[BiomeData]:
	if _con_pradera.is_empty():
		var pradera := BiomeData.new()
		pradera.id = &"pradera"
		pradera.display_name = "Pradera"
		pradera.short_name = "Pradera"
		pradera.night_cold_multiplier = 1.0
		_con_pradera.append(pradera)
		_con_pradera.append_array(base_de_datos().biomes)
	return _con_pradera


## Tamaños que apunta build_ruins.py al exportar.
static func _leer_medidas() -> Dictionary:
	if _medidas.is_empty() and FileAccess.file_exists(MEDIDAS):
		var datos: Variant = JSON.parse_string(FileAccess.get_file_as_string(MEDIDAS))
		_medidas = datos if datos is Dictionary else {}
	return _medidas


static func _ficha(b: BiomeData) -> DatosBioma:
	var f := DatosBioma.new()
	f.id = b.id
	f.nombre = b.display_name
	# La isla es mucho más pequeña que el mundo del JSON: el relieve se encoge con ella.
	f.altura_base = b.base_height * 0.6 if b.base_height < 5.0 else 3.0 + (b.base_height - 5.0) * 0.27
	f.altura_colinas = b.height_amplitude * (1.0 - b.ridge_strength) * 0.45
	f.altura_crestas = b.height_amplitude * b.ridge_strength * 0.5
	f.tamano_colinas = clampf(0.45 / b.relief_frequency, 55.0, 130.0)
	f.terrazas = b.terrace_sharpness if b.terrace_count > 0 else 0.0
	if b.relief_noise == BiomeData.ReliefNoise.DUNES:
		f.dunas = f.altura_colinas * 0.9
		f.altura_colinas *= 0.5
	elif b.relief_noise == BiomeData.ReliefNoise.KARST:
		f.pozos = 9.0
	f.superficie = b.surface
	f.color_suelo = b.ground_color
	f.color_roca = b.cliff_color
	f.color_mapa = b.map_color
	f.separacion_ruinas = b.poi_spacing
	f.probabilidad_vestigio = b.vestige_chance
	var medidas: Dictionary = _leer_medidas().get(String(b.id), {})
	# Las listas de escenas solo casan con los nombres si están todos los .glb.
	if b.ruin_poi_scenes.size() == b.ruin_kits.size():
		for i in b.ruin_kits.size():
			var m: Dictionary = medidas.get(b.ruin_kits[i], {})
			var a: Array = m.get("altar", [0.0, 0.0, 0.0])
			f.ruinas.append({"nombre": b.ruin_kits[i], "escena": b.ruin_poi_scenes[i], "radio": float(m.get("radio", 8.0)), "altar": Vector3(a[0], a[1], a[2])})
	if b.vestige_scenes.size() == b.vestige_kits.size():
		for i in b.vestige_kits.size():
			f.vestigios.append({"nombre": b.vestige_kits[i], "escena": b.vestige_scenes[i]})
	var vida: Dictionary = VIDA.get(String(b.id), {})
	f.hierba = vida.get("hierba", 0.0)
	f.color_hierba = vida.get("color_hierba", b.ground_color)
	f.flores = vida.get("flores", 0.0)
	f.enemigos.assign((vida.get("enemigos", []) as Array).map(func(ruta: String) -> Resource: return load(ruta)))
	f.enemigos_por_trozo = vida.get("cuantos", 0.0)
	var fauna: Array = FAUNA.get(String(b.id), [[], 0.0])
	f.animales.assign((fauna[0] as Array).map(func(ruta: String) -> Resource: return load(ruta)))
	f.animales_por_trozo = fauna[1]
	for planta: Array in vida.get("plantas", []):
		var p := DatosPoblacion.new()
		p.tipo = planta[0]
		p.por_trozo = planta[1]
		p.agrupado = planta[2]
		p.tinte = planta[3] if planta.size() > 3 else Color(1, 1, 1)
		p.botin = planta[4] if planta.size() > 4 else {}
		f.poblacion.append(p)
	return f
