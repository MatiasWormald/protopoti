@tool
class_name DatosArma
extends Resource
## Define un arma completa: su modelo y todos sus movimientos.
## Para crear un arma nueva: duplica un .tres de Armas/Datos y cambia los ataques.

@export var nombre: String = "Arma"
## Escena del modelo 3D que se pone en la mano.
@export var modelo: PackedScene
## Transform del modelo dentro del hueso de la mano (para ajustarlo).
@export var transform_en_mano: Transform3D = Transform3D.IDENTITY
## FPS con los que se animaron los movimientos (Blender suele usar 24).
@export var fps_animacion: float = 24.0
## Qué tipo de herramienta es para recolectar: "hacha" tala árboles a daño completo,
## "pico" pica rocas a daño completo. Con otra herramienta el recurso recibe menos daño.
@export_enum("ninguna", "hacha", "pico", "espada") var tipo_herramienta: String = "ninguna"

@export_group("Movimientos")
## Click izquierdo repetido. Cada elemento es un golpe del combo.
@export var combo_ligero: Array[DatosAtaque] = []
## Click derecho. Si se mantiene presionado se puede encadenar igual que el ligero.
@export var combo_pesado: Array[DatosAtaque] = []
## Click izquierdo mientras corres.
@export var ataque_corriendo: DatosAtaque
## Click izquierdo en el aire.
@export var ataque_aereo: DatosAtaque
## Click derecho a mitad del combo ligero (desde el 2º golpe): golpe final especial.
@export var remate: DatosAtaque

@export_group("Defensa")
## Parte del daño que se bloquea (0.6 = recibes solo el 40%).
@export_range(0.0, 1.0, 0.05) var reduccion_bloqueo: float = 0.6
## Estamina gastada al bloquear = daño del golpe x este factor.
@export var estamina_por_dano: float = 0.6
## Segundos desde que empiezas a bloquear en los que un golpe se convierte en PARADA.
@export_range(0.0, 0.5, 0.01) var ventana_parada: float = 0.15
## Cuánto tiempo queda aturdido el enemigo tras una parada.
@export var aturdimiento_parada: float = 1.5
## Multiplicador de daño contra enemigos expuestos (aturdidos por una parada).
@export var multiplicador_critico: float = 2.0

@export_group("Estadísticas")
## Multiplica la velocidad de movimiento mientras tienes el arma equipada.
@export_range(0.3, 1.5, 0.05) var multiplicador_velocidad: float = 1.0
