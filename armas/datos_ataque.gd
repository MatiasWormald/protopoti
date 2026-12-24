@tool
class_name DatosAtaque
extends Resource
## Un movimiento de ataque. Cada arma arma sus combos con una lista de estos.
## Los tiempos se escriben en FRAMES de la animación (como los ves en Blender).

@export var nombre: String = "Ataque"

@export_group("Animación")
## Nombre de la animación en el AnimationPlayer del personaje.
@export var animacion: StringName = &"Attack01"
## Velocidad de reproducción. <1 = más lento y pesado, >1 = más rápido.
@export_range(0.1, 3.0, 0.05) var velocidad: float = 1.0
## Frame en el que empieza a cortar (se activa el golpe).
@export var frame_golpe: float = 12.0
## Cuántos frames dura activo el golpe (puede golpear durante ese rango).
@export var frames_activos: float = 3.0
## Frame en el que el ataque termina y se vuelve al control normal.
@export var frame_fin: float = 30.0
## Frame desde el que se puede encadenar el siguiente golpe del combo.
## Si es -1 se usa frame_golpe + frames_activos (justo después de cortar).
@export var frame_cancelar: float = -1.0

@export_group("Daño")
@export var dano: float = 10.0
## Fuerza con la que empuja al enemigo.
@export var empuje: float = 4.0
## Empuje hacia arriba (lanzar al aire).
@export var empuje_vertical: float = 0.0
## Tiempo que se congela el juego al impactar (sensación de golpe).
@export_range(0.0, 0.3, 0.01) var hitstop: float = 0.05
## Cuánto más desequilibra que su daño: se suma a lo que le falta al enemigo para quedar aturdido.
@export var rompe: float = 0.0

@export_group("Defensa")
## Mientras golpeas, parte del daño de frente que se para (1 = todo). Además no te interrumpen.
@export_range(0.0, 1.0, 0.05) var protege: float = 0.0

@export_group("Espera")
## Segundos hasta poder repetirlo (0 = sin espera). Se ve abajo a la derecha.
@export var espera: float = 0.0

@export_group("Alcance (hitbox)")
## Distancia al frente del personaje donde se centra el golpe.
@export var alcance: float = 1.4
## Radio de la esfera del golpe.
@export var radio: float = 1.0
## Ángulo del arco frente al personaje (360 = golpe giratorio).
@export_range(10.0, 360.0, 5.0) var angulo_arco: float = 120.0

## Segundo golpe dentro del mismo movimiento (-1 = no hay). Vuelve a poder dar a los mismos.
@export var frame_segundo_golpe: float = -1.0
## Más golpes después del segundo (ráfagas). En Blender: marcas "GOLPE 3", "GOLPE 4"...
@export var golpes_extra: PackedFloat32Array = []

@export_group("Efectos en el enemigo")
## Daño por segundo que sigue perdiendo después (no lo aturde ni lo empuja).
@export var sangra: float = 0.0
@export var segundos_sangra: float = 4.0
## Cuánto más despacio anda (0.4 = un 40 % menos).
@export_range(0.0, 0.9, 0.05) var frena: float = 0.0
@export var segundos_frena: float = 2.5

@export_group("Efectos en ti")
## Vida y energía que devuelve al dar el golpe, acierte o no.
@export var cura: float = 0.0
@export var recupera: float = 0.0

@export_group("Proyectil")
## Si se pone, en frame_golpe sale esto disparado hacia la mira en vez de golpear cerca.
@export var proyectil: PackedScene
@export var velocidad_proyectil: float = 40.0
@export var alcance_proyectil: float = 40.0
## Cuántos salen a la vez y cuántos grados se abren entre el primero y el último.
@export_range(1, 9) var cuantos_proyectiles: int = 1
@export_range(0.0, 90.0, 1.0) var abanico: float = 0.0
## Atraviesa a los enemigos en vez de clavarse en el primero.
@export var atraviesa: bool = false

@export_group("Onda (solo visual)")
## Radio del anillo que se abre en cada golpe (0 = sin onda).
@export var onda: float = 0.0
@export var color_onda: Color = Color(0.45, 0.8, 1.0, 0.7)
## true = anillo por el suelo alrededor de ti; false = anillo que sale hacia delante.
@export var onda_por_el_suelo: bool = false

@export_group("Movimiento")
## Impulso hacia delante al empezar el golpe (estocada / embestida).
@export var avance: float = 0.0
## Impulso vertical al empezar el golpe (golpe ascendente, salto-ataque).
@export var impulso_vertical: float = 0.0
## Embestida: metros por segundo sin frenar, desde frame_avance hasta que deja de golpear.
@export var embestida: float = 0.0
## Se queda flotando mientras dura (golpes en el aire).
@export var levita: bool = false
## Fotograma en que empiezan el avance y el impulso (1 = desde el principio). Que coincida con el paso.
@export var frame_avance: float = 1.0
## Las piernas son siempre las de la animación (giros y saltos). Si no, al moverte andan solas.
@export var cuerpo_entero: bool = false
## Si es true, el jugador puede moverse libremente durante el ataque.
@export var permite_moverse: bool = false
## Si es true, el personaje gira hacia la cámara al iniciar el golpe.
@export var orientar_a_camara: bool = true

@export_group("Estallido")
## Golpea alrededor de donde cae el arma, además del golpe directo (terremotos, ondas del escudo).
@export var dano_estallido: float = 0.0
@export var radio_estallido: float = 0.0
@export var empuje_estallido: float = 0.0

@export_group("Escudo arrojadizo")
## Qué hace el escudo en frame_golpe (ver LanzaEscudo). "ninguno" = golpe cuerpo a cuerpo.
@export_enum("ninguno", "normal", "rebotes", "maximo", "gemelos", "onda", "orbita", "meteoro") var tiro: String = "ninguno"
## Daño que añade cada golpe bloqueado que lleves guardado (los gasta todos).
@export var dano_por_carga: float = 0.0

@export_group("Coste")
@export var estamina: float = 10.0


func segundos(frame: float, fps: float) -> float:
	# El primer fotograma de Blender es el 1: ahí empieza la animación.
	return (frame - 1.0) / fps


## Fotogramas de todos los golpes que da, en orden.
func golpes() -> PackedFloat32Array:
	var lista: PackedFloat32Array = [frame_golpe]
	if frame_segundo_golpe > 0.0:
		lista.append(frame_segundo_golpe)
	lista.append_array(golpes_extra)
	return lista


func get_frame_cancelar() -> float:
	return frame_golpe + frames_activos if frame_cancelar < 0.0 else frame_cancelar
