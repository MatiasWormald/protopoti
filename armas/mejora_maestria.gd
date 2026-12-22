@tool
class_name MejoraMaestria
extends Resource
## Un movimiento o un estilo que se desbloquea al llegar a un nivel con el arma.
## Los movimientos sustituyen un golpe (`ataque`); los estilos, los combos enteros.

const RANURAS := {
	"estilo": "Estilo de combate",
	"aereo": "Golpe en el aire",
	"corriendo": "Golpe a la carrera",
	"remate": "Remate del combo",
	"pesado": "Golpe pesado",
}

@export var nivel: int = 10
@export var nombre: String = ""
@export_multiline var descripcion: String = ""
@export_enum("estilo", "aereo", "corriendo", "remate", "pesado") var ranura: String = "aereo"
## Para los movimientos.
@export var ataque: DatosAtaque
## Para los estilos.
@export var combo_ligero: Array[DatosAtaque] = []
@export var combo_pesado: Array[DatosAtaque] = []
