"""Estepa Subantártica: paravientos, armazón de una choza grande y cortes de turba.
Nada reproduce chozas ni máscaras de ceremonia: son formas inventadas (los nombres internos se
conservan para no romper las partidas)."""
import math
from ruin_kit import Kit

PALO, PIEDRA, TURBA, CUERO = "#8d8272", "#77746a", "#3d2f20", "#8a6444"
MUSGO = dict(cubierta="#9a8d4a", cuanta=0.35)


def cono(k, radio, alto, cuantos, desde, hasta, grosor, saltar=()):
    for i in range(cuantos):
        if i in saltar:
            continue
        a = math.radians(desde + (hasta - desde) * i / max(cuantos - 1, 1))
        c = (radio * math.cos(a), radio * math.sin(a))
        k.palo((c[0], c[1], -0.4), (-c[0] * 0.06, -c[1] * 0.06, alto * k.azar(0.95, 1.12)), grosor, PALO, grosor * 0.6, choca=True)


def windbreak_hut():
    k = Kit("windbreak_hut", **MUSGO)
    cono(k, 2.0, 2.7, 9, 0, 200, 0.07)
    for i in range(3):
        a, b = (math.radians(20 + 45 * j) for j in (i, i + 0.9))
        z = 1.3
        pts = [(1.95 * math.cos(a), 1.95 * math.sin(a), 0.1), (1.95 * math.cos(b), 1.95 * math.sin(b), 0.1), (1.0 * math.cos(b), 1.0 * math.sin(b), z), (1.0 * math.cos(a), 1.0 * math.sin(a), z)]
        k._malla(pts + [(p[0] * 1.02, p[1] * 1.02, p[2]) for p in pts], [[0, 1, 2, 3], [7, 6, 5, 4]], CUERO, "madera")
    for i in range(8):
        a = math.tau * i / 8
        k.roca((0.5 * math.cos(a), -0.3 + 0.5 * math.sin(a), 0.08), (0.17, 0.15, 0.13), PIEDRA)
    k.roca((0, -0.3, 0.02), (0.35, 0.35, 0.06), "#1f1c1a")
    k.palo((-1.8, -1.6, 0.06), (0.9, -2.2, 0.1), 0.06, PALO)
    k.escombro(3, 6, 0.35, PIEDRA, dentro=0.6)
    return k


def hain_lodge_frame():
    k = Kit("hain_lodge_frame", **MUSGO)
    cono(k, 3.7, 5.2, 5, 0, 288, 0.17)
    cono(k, 3.8, 4.6, 22, 35, 290, 0.07, (3, 9, 10, 16))
    k.palo((3.2, -3.6, 0.1), (6.0, -0.4, 0.16), 0.1, PALO)
    k.palo((-4.8, 2.0, 0.1), (-2.6, 5.0, 0.2), 0.08, PALO)
    for i in range(9):
        a = math.tau * i / 9
        k.roca((0.75 * math.cos(a), 0.75 * math.sin(a), 0.1), (0.22, 0.2, 0.17), PIEDRA)
    k.escombro(5, 10, 0.4, PIEDRA, dentro=0.7)
    return k


def peat_cache():
    k = Kit("peat_cache", **MUSGO)
    for f in range(5):
        for x in range(7 - f):
            for y in range(2):
                if k.rng.random() < 0.12 * f:
                    continue
                k.caja(((x - (6 - f) / 2) * 0.62, (y - 0.5) * 0.55, 0.14 + f * 0.27), (0.56, 0.5, 0.25), TURBA, choca=False)
    k.choque((0, 0, 0.6), (3.4, 1.1, 1.3))
    k.muro((-2.6, -1.9), (2.4, -1.9), 0.6, 0.5, TURBA, bloque=(0.6, 0.3), roto=0.5)
    for x in (-2.2, -0.7, 0.9, 2.1):
        k.palo((x, 1.3, -0.4), (x + 0.15, 0.2, 1.9), 0.06, PALO, choca=True)
    k.palo((-2.5, 0.25, 1.85), (2.4, 0.2, 1.8), 0.06, PALO)
    k.escombro(3.2, 10, 0.45, TURBA, dentro=0.5)
    return k


def bark_mask_mold():
    """Cubo de corteza cosida, para llevar agua."""
    k = Kit("bark_mask_mold")
    k.torno([(0.085, 0), (0.1, 0.02), (0.115, 0.2), (0.105, 0.2), (0.09, 0.03), (0.0, 0.025)], "#7a5a3c", 11, "madera", tosco=0.004)
    k.torno([(0.116, 0.185), (0.122, 0.195), (0.116, 0.205)], "#3b2b1e", 11, "madera")
    for z in (0.04, 0.08, 0.12, 0.16):
        k.tubo([(-0.02, -0.104 - z * 0.07, z), (0.02, -0.104 - z * 0.07, z + 0.015)], 0.004, "#d8caa6", lados=4)
    k.tubo([(-0.112, 0, 0.19), (-0.07, 0, 0.29), (0, 0, 0.32), (0.07, 0, 0.29), (0.112, 0, 0.19)], 0.006, "#5a4632", 0.006, 5)
    return k


def guanaco_bone_tool():
    k = Kit("guanaco_bone_tool")
    k.tubo([(0, 0, -0.14), (0.005, 0, -0.04), (0, 0, 0.06), (0, 0, 0.15)], 0.02, "#e0d4b4", 0.003, 6, "pulido")
    for s in (-1, 1):
        k.roca((s * 0.016, 0, -0.145), (0.02, 0.018, 0.02), "#d8caa6", "pulido", tosco=0.05)
    for z in (-0.08, -0.06, -0.04):
        k.torno([(0.021, z), (0.023, z + 0.004), (0.021, z + 0.008)], "#7a3a26", 6)
    return k


def piezas():
    return {f.__name__: f() for f in (windbreak_hut, hain_lodge_frame, peat_cache, bark_mask_mold, guanaco_bone_tool)}
