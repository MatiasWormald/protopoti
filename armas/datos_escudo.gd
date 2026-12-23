@tool
class_name DatosEscudo
extends Resource
## Ajustes de un escudo arrojadizo (DatosArma.escudo). El gesto, la estamina, el empuje y el
## momento de soltarlo van en los DatosAtaque del arma, como en las demás.

@export_group("Distancia")
## Hasta aquí cuenta como "cerca": vuelve lo más rápido posible y hace el daño mínimo.
@export var distancia_cerca: float = 3.0
## Alcance máximo. A esta distancia hace el daño máximo y tarda más en volver.
@export var distancia_lejos: float = 20.0

@export_group("Daño")
@export var dano_cerca: float = 9.0
@export var dano_lejos: float = 22.0
## Opcional: 0-1 en horizontal = de cerca a lejos; 0-1 en vertical = del daño mínimo al máximo.
@export var curva_dano: Curve

@export_group("Vuelta a la mano")
## Segundos que tarda en volver tras acertar de cerca y de lejos.
@export var vuelta_cerca: float = 0.2
@export var vuelta_lejos: float = 0.95
@export var curva_vuelta: Curve

@export_group("Vuelo")
@export var velocidad: float = 32.0
## Grosor del golpe: cuánto perdona al pasar cerca de un enemigo.
@export var radio: float = 0.45
@export var vueltas_por_segundo: float = 4.0

@export_group("Fallo")
## Segundos que se queda en el suelo antes de volver.
@export var descanso_suelo: float = 0.45
## Segundos que tarda en volver desde el suelo.
@export var vuelta_lenta: float = 1.6
## Si te acercas a menos de esto mientras está en el suelo, lo recoges.
@export var radio_recoger: float = 2.2

@export_group("Golpe fuerte")
## Enemigos a los que puede dar en total, contando el primero.
@export_range(1, 12) var rebotes_max: int = 4
## Hasta dónde busca al siguiente enemigo.
@export var radio_rebote: float = 9.0
## Puede volver a dar a uno al que ya dio (nunca dos veces seguidas).
@export var repetir_objetivos: bool = false
@export var velocidad_fuerte: float = 44.0
@export var multiplicador_dano: float = 1.3

@export_group("Escudos giratorios")
@export_range(1, 6) var orbita_escudos: int = 3
@export var orbita_duracion: float = 8.0
@export var orbita_radio: float = 1.75
## Radianes por segundo.
@export var orbita_velocidad: float = 4.6
@export var orbita_dano: float = 3.0
## Segundos entre un golpe y otro al mismo enemigo.
@export var orbita_cada: float = 0.5
@export var orbita_empuje: float = 1.2

@export_group("Represalia")
## Golpes bloqueados que se guardan como mucho (una parada los llena).
@export_range(1, 6) var cargas_max: int = 3
## Segundos sin bloquear hasta perderlos.
@export var cargas_duran: float = 12.0

@export_group("Mano izquierda")
## Como DatosArma.transform_en_mano, pero para la izquierda.
@export var transform_izquierda: Transform3D = Transform3D.IDENTITY


## 0 = cerca, 1 = lejos.
func lejania(distancia: float) -> float:
	return clampf((distancia - distancia_cerca) / maxf(distancia_lejos - distancia_cerca, 0.01), 0.0, 1.0)


func dano(t: float) -> float:
	return lerpf(dano_cerca, dano_lejos, curva_dano.sample_baked(t) if curva_dano else t)


func vuelta(t: float) -> float:
	return maxf(lerpf(vuelta_cerca, vuelta_lejos, curva_vuelta.sample_baked(t) if curva_vuelta else t), 0.05)
