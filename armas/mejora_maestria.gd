@tool
class_name MejoraMaestria
extends Resource
## Un movimiento o un estilo que se desbloquea al llegar a un nivel con el arma.
## Los movimientos sustituyen un golpe (`ataque`); los estilos, los combos enteros.

const RANURAS := {
	"estilo": "Estilo de combate",
	"ligero": "Clic izquierdo",
	"pesado": "Clic derecho",
	"remate": "Remate del combo (clic derecho a mitad)",
	"corriendo": "A la carrera + clic",
	"aereo": "En el aire + clic",
	"doble_salto": "Doble salto + clic",
	"bloqueo": "Bloqueo + clic izquierdo",
	"bloqueo_pesado": "Bloqueo + clic derecho",
	"esquiva": "Tras esquivar + clic",
	"contra": "Tras una parada + clic",
	"sigilo": "Agachado + clic",
}
## Ranuras de un solo golpe -> dónde va en el DatosArma.
const CAMPOS := {
	"remate": "remate",
	"corriendo": "ataque_corriendo",
	"aereo": "ataque_aereo",
	"doble_salto": "ataque_doble_salto",
	"bloqueo": "ataque_bloqueo",
	"bloqueo_pesado": "ataque_bloqueo_pesado",
	"esquiva": "ataque_esquiva",
	"contra": "ataque_contra",
	"sigilo": "ataque_sigilo",
}

@export var nivel: int = 10
@export var nombre: String = ""
@export_multiline var descripcion: String = ""
@export_enum("estilo", "ligero", "pesado", "remate", "corriendo", "aereo", "doble_salto", "bloqueo", "bloqueo_pesado", "esquiva", "contra", "sigilo") var ranura: String = "aereo"
## Para los movimientos.
@export var ataque: DatosAtaque
## Para los estilos. En las ranuras "ligero" y "pesado" se usa solo el suyo.
@export var combo_ligero: Array[DatosAtaque] = []
@export var combo_pesado: Array[DatosAtaque] = []
