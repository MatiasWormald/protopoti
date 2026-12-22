"""Glaciar de Ceniza: arquitectura Thule y purépecha atrapada en hielo negro."""
import math
from ruin_kit import Kit
from biomas.tundra_artica import costilla
from biomas.sierras_volcanicas import yacata

HIELO, NEGRO, BRASA, HUESO = "#7fb4cc", "#1c222c", "#ff6a24", "#4a4540"
HOLLIN = dict(cubierta="#2a2c33", cuanta=0.6)


def ice_locked_yacata():
    k = Kit("ice_locked_yacata", **HOLLIN)
    z = yacata(k, "#34343c", "#4c4c56", 5, 5.6, 0.95)
    for _ in range(34):
        a, r = k.azar(0, math.tau), k.azar(5.5, 10)
        x, y = r * math.cos(a), r * math.sin(a)
        if abs(x) < 2.2 and y < 0:
            continue
        k.cristal((x, y, 0), k.azar(1.2, 4.6), k.azar(0.3, 0.8), k.rng.choice((HIELO, NEGRO, "#4a7890")), 30)
    with k.en(0, 3.2, z):
        for i in range(6):
            a = math.tau * i / 6
            k.cristal((1.6 * math.cos(a), 1.6 * math.sin(a), 0), k.azar(1.2, 2.6), 0.35, HIELO, 12)
        k.roca((0, 0, 0.2), (0.5, 0.5, 0.35), BRASA, "pulido")
    return k


def charred_whalebone_hall():
    k = Kit("charred_whalebone_hall", **HOLLIN)
    k.caja((0, 0, -0.3), (17, 6.4, 0.76), "#2b2c32", tosco=0.1)
    for i in range(8):
        for s in (-1, 1):
            if (i, s) not in ((5, 1), (6, -1)):
                costilla(k, -7.5 + i * 2.1, s * 2.9, -s * 90, 4.4, 2.9, HUESO)
    k.tubo([(-8, 0, 4.4), (-3, 0, 4.6), (2, 0, 4.5), (4.4, 0.2, 4.2)], 0.2, HUESO)
    for x in (-5, 0, 5):
        k.roca((x, 0, 0.1), (0.8, 0.6, 0.18), NEGRO)
        for _ in range(5):
            k.roca((x + k.azar(-0.5, 0.5), k.azar(-0.4, 0.4), 0.22), (0.14, 0.12, 0.09), BRASA, "pulido", sub=0)
    for _ in range(14):
        s = k.rng.choice((-1, 1))
        k.cristal((k.azar(-8.5, 8.5), s * k.azar(3.4, 4.6), 0), k.azar(0.8, 2.6), k.azar(0.2, 0.5), k.rng.choice((HIELO, NEGRO)), 30)
    return k


def frostfire_core():
    k = Kit("frostfire_core")
    k.roca((0, 0, 0.12), (0.06, 0.06, 0.07), BRASA, "pulido", 0.1)
    for i in range(9):
        a = math.tau * i / 9
        with k.en(0.05 * math.cos(a), 0.05 * math.sin(a), 0.03, 0, (-28 * math.sin(a), 28 * math.cos(a))):
            k.tubo([(0, 0, -0.03), (0, 0, 0.1), (0, 0, k.azar(0.16, 0.24))], 0.026, HIELO if i % 3 else NEGRO, 0.002, 5, "pulido")
    return k


def piezas():
    return {f.__name__: f() for f in (ice_locked_yacata, charred_whalebone_hall, frostfire_core)}
