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

@export_group("Manos y postura")
## El modelo tiene su origen en la empuñadura y +Y hacia la punta: se coloca en el centro del puño.
@export var agarre_en_puno: bool = false
## El modelo principal va en la mano izquierda (arco, tambor).
@export var en_mano_izquierda: bool = false
## Modelo para la otra mano (la baqueta del tambor). Siempre va en el puño.
@export var modelo_secundario: PackedScene
@export var transform_secundario: Transform3D = Transform3D.IDENTITY
## Animación en bucle de cómo se sujeta el arma (vacío = la de siempre).
@export var anim_reposo: StringName = &""
## Animaciones propias de bloqueo y parada (vacío = las de siempre).
@export var anim_bloqueo: StringName = &""
@export var anim_parada: StringName = &""
## Muestra el punto de mira.
@export var con_mira: bool = false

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
## Bloqueando: clic izquierdo y clic derecho.
@export var ataque_bloqueo: DatosAtaque
@export var ataque_bloqueo_pesado: DatosAtaque
## Clic izquierdo tras saltar otra vez en el aire. Si no está vacío, el arma permite el doble salto.
@export var ataque_doble_salto: DatosAtaque
## Clic izquierdo justo después de esquivar.
@export var ataque_esquiva: DatosAtaque
## Clic izquierdo justo después de una parada.
@export var ataque_contra: DatosAtaque
## Clic izquierdo agachado.
@export var ataque_sigilo: DatosAtaque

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

@export_group("Lanzamiento")
## El clic derecho la lanza atada a una cuerda; otro clic derecho trae al enemigo de un tirón.
## Con esto activado no se usan combo_pesado ni remate.
@export var lanzable: bool = false
@export var dano_lanzamiento: float = 12.0
@export var estamina_lanzar: float = 12.0
@export var estamina_tiron: float = 12.0
## Metros que da la cuerda.
@export var alcance_lanzamiento: float = 18.0
## Metros por segundo del arma en el aire.
@export var velocidad_lanzamiento: float = 42.0
## Metros por segundo a los que llega volando el enemigo.
@export var velocidad_tiron: float = 16.0
## Segundos que queda aturdido al caer a tus pies.
@export var aturdimiento_tiron: float = 0.9
## Cómo queda el arma en el puño al lanzarla (apuntando hacia delante).
@export var transform_al_lanzar: Transform3D = Transform3D.IDENTITY
## Propulsor: va colgado a la cintura y pasa a la mano derecha al lanzar.
@export var modelo_propulsor: PackedScene
@export var transform_propulsor: Transform3D = Transform3D.IDENTITY
@export var transform_propulsor_cintura: Transform3D = Transform3D.IDENTITY
## Distancia del agarre (origen del modelo) a la punta, en unidades del modelo (eje +Y).
@export var largo_punta: float = 1.6
## Punto del modelo donde va atada la cuerda.
@export var atadura_cuerda: Vector3 = Vector3(0, 0.43, 0)

@export_group("Escudo arrojadizo")
## Los ataques con `tiro` lanzan este escudo (ver LanzaEscudo).
@export var escudo: DatosEscudo

@export_group("Estela")
## Rastro al cortar rápido.
@export var estela: bool = false
## Los dos bordes del filo, en el espacio del modelo.
@export var estela_dentro: Vector3 = Vector3(0.0, 0.5, 0.0)
@export var estela_fuera: Vector3 = Vector3(0.0, 1.5, 0.0)
@export var estela_color: Color = Color(0.92, 1.0, 0.9, 0.42)

@export_group("Estadísticas")
## Multiplica la velocidad de movimiento mientras tienes el arma equipada.
@export_range(0.3, 1.5, 0.05) var multiplicador_velocidad: float = 1.0

@export_group("Maestría")
## Movimientos y estilos que se aprenden usándola. Vacío = solo sube de nivel.
@export var maestria: Maestria
