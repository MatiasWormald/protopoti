class_name Vestigio
extends Node3D
## Reliquia que flota y brilla en una ruina. Se recoge con E.

signal recogido

## Nombre del modelo -> nombre en el juego. Son objetos de uso diario inspirados en cada cultura:
## los ceremoniales no se reproducen, aunque el nombre interno de algún modelo lo recuerde.
const TITULOS := {
	"ivory_goggles": "Gafas de marfil", "carved_harpoon_head": "Punta de arpón tallada",
	"bark_mask_mold": "Cubo de corteza", "guanaco_bone_tool": "Punzón de hueso de guanaco",
	"bentwood_box": "Caja de madera curvada", "copper_shield": "Plato de cobre martillado",
	"wampum_fragment": "Collar de cuentas", "antler_comb": "Peine de asta",
	"silver_trapelacucha": "Colgante de plata", "kultrun_frame": "Batea de madera",
	"birdman_plate": "Placa del hombre pájaro", "shell_gorget": "Gorguera de concha",
	"turquoise_mosaic": "Mosaico de turquesa", "cylinder_jar": "Jarra cilíndrica",
	"stirrup_vessel": "Vasija de asa estribo", "gilded_nose_ornament": "Nariguera dorada",
	"copper_bell": "Cascabel de cobre", "obsidian_mirror": "Espejo de obsidiana",
	"folded_codex": "Códice plegado", "gold_filigree_pendant": "Colgante de filigrana",
	"quipu_bundle": "Cuerdas anudadas", "bronze_tumi": "Tumi de bronce",
	"painted_codex": "Códice pintado", "jade_mask_piece": "Mosaico de jade",
	"feather_mantle_clasp": "Broche de manto de plumas", "polychrome_urn": "Urna policroma",
	"greenstone_amulet": "Amuleto de piedra verde", "conch_trumpet": "Trompeta de caracola",
	"embossed_gold_disc": "Disco de oro repujado", "polychrome_plate": "Plato policromo",
	"frostfire_core": "Núcleo de fuego helado", "brine_heart": "Corazón de salmuera",
	"petrified_seed": "Semilla petrificada",
}
const TAMANO := 0.6
const COLOR := Color(1.0, 0.82, 0.45)

var nombre := ""
var escena: PackedScene
var alcance := 90.0

var _vista: Node3D
var _t := 0.0
var _hecho := false


static func titulo(id: String) -> String:
	return TITULOS.get(id, id.capitalize())


func _ready() -> void:
	add_to_group("interactuables")
	_vista = Node3D.new()
	add_child(_vista)
	var modelo := escena.instantiate() as Node3D
	_vista.add_child(modelo)
	# Los modelos están a tamaño real (unos 20 cm): se agrandan para que se vean de lejos.
	var caja := AABB()
	for m: MeshInstance3D in modelo.find_children("*", "MeshInstance3D", true, false):
		caja = m.get_aabb() if caja.size == Vector3.ZERO else caja.merge(m.get_aabb())
		m.visibility_range_end = alcance
	var escala := TAMANO / maxf(caja.get_longest_axis_size(), 0.01)
	modelo.scale = Vector3.ONE * escala
	modelo.position = -caja.get_center() * escala
	var luz := OmniLight3D.new()
	luz.light_color = COLOR
	luz.light_energy = 1.6
	luz.omni_range = 5.0
	luz.distance_fade_enabled = true
	luz.distance_fade_begin = alcance * 0.4
	luz.distance_fade_length = 15.0
	_vista.add_child(luz)
	_t = randf() * TAU


func _process(delta: float) -> void:
	_t += delta
	_vista.position.y = 0.85 + sin(_t * 1.6) * 0.07
	_vista.rotation.y = _t * 0.7


func texto_interaccion() -> String:
	return "%s: recoger %s" % [Controles.tecla("interactuar"), titulo(nombre)]


func interactuar(_jugador: Node) -> void:
	if _hecho:
		return
	_hecho = true
	remove_from_group("interactuables")
	recogido.emit()
	var t := create_tween()
	t.tween_property(_vista, "scale", Vector3.ONE * 0.01, 0.3)
	t.tween_callback(queue_free)
