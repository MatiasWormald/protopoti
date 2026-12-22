"""Salares del Desierto Sumergido: huacas cristalizadas por la sal."""
import math
from ruin_kit import Kit
from biomas.desierto_costero import huaca

SAL, ROSA, ADOBE, AGUA = "#f2ece6", "#eeb0b4", "#cdb49a", "#d98a98"
COSTRA = dict(cubierta="#f6f0ea", cuanta=0.9)


def crystallized_huaca():
    k = Kit("crystallized_huaca", **COSTRA)
    z, w, f = huaca(k, ADOBE, 4, 18, 15, 1.6, 1.5)
    for _ in range(58):
        n = k.rng.randrange(4)
        ww, ff = 18 - 3.0 * n, 15 - 3.0 * n
        if k.rng.random() < 0.5:
            x, y = k.rng.choice((-1, 1)) * ww / 2, k.azar(-0.5, 0.5) * ff
        else:
            x, y = k.azar(-0.5, 0.5) * ww, ff / 2
        k.cristal((x, y, n * 1.6 + 0.2), k.azar(0.6, 2.2), k.azar(0.15, 0.42), k.rng.choice((SAL, ROSA, SAL)), 45)
    for i in range(7):
        a = math.tau * i / 7
        k.cristal((1.8 * math.cos(a), 1.8 * math.sin(a), z), k.azar(1.4, 3.2), 0.38, k.rng.choice((SAL, ROSA)), 14)
    return k


def submerged_plaza():
    k = Kit("submerged_plaza", **COSTRA)
    R = 6.5
    k.caja((0, 0, 0.02), (11.5, 11.5, 0.06), AGUA, "pulido", tosco=0.0, choca=False)
    for a, b, h in (((-R, -R), (-1.6, -R), 1.3), ((1.6, -R), (R, -R), 1.3), ((R, -R), (R, R), 1.5), ((R, R), (-R, R), 1.8), ((-R, R), (-R, -R), 1.5)):
        k.muro(a, b, h, 1.0, ADOBE, (1.1, 0.45), 0.35)
    for s in (-1, 1):
        k.caja((s * 2.1, -R, 1.3), (1.1, 1.3, 3.6), ADOBE, punta=0.85)
    for x, y in ((-3.2, -2.6), (3.2, -2.6), (-3.2, 2.8), (3.2, 2.8)):
        k.palo((x, y, -0.6), (x, y, k.azar(1.6, 3.8)), 0.5, SAL, 0.42, 8, "piedra", True)
        for _ in range(4):
            k.cristal((x + k.azar(-0.8, 0.8), y + k.azar(-0.8, 0.8), 0), k.azar(0.5, 1.5), 0.2, ROSA, 35)
    k.caja((0, 1.4, 0.35), (2.6, 2.6, 0.8), ADOBE)
    k.caja((0, 1.4, 0.9), (1.5, 1.5, 0.5), SAL)
    return k


def brine_heart():
    k = Kit("brine_heart")
    k.roca((0, 0, 0.1), (0.07, 0.055, 0.085), AGUA, "pulido", 0.08)
    for _ in range(16):
        a, b = k.azar(0, math.tau), k.azar(-0.4, 1.3)
        with k.en(0.05 * math.cos(a) * math.cos(b), 0.045 * math.sin(a) * math.cos(b), 0.1 + 0.06 * math.sin(b)):
            s = k.azar(0.018, 0.04)
            k.caja((0, 0, 0), (s, s, s), k.rng.choice((SAL, ROSA)), "pulido", (k.azar(0, 90), k.azar(0, 90), k.azar(0, 90)), tosco=0.001, choca=False)
    return k


def piezas():
    return {f.__name__: f() for f in (crystallized_huaca, submerged_plaza, brine_heart)}
