"""Cañones Rojos: viviendas al pie del risco, gran kiva y gran casa."""
import math
from ruin_kit import Kit

ARENISCA, CLARA, VIGA, RISCO = "#b98a5e", "#cfa87a", "#6a4c34", "#a8502e"
POLVO = dict(cubierta="#c98a58", cuanta=0.3)
B = (0.85, 0.36)


def cuarto(k, x, y, w, f, alto, puerta=True, roto=0.2, ventana=False):
    """Habitación de mampostería fina, con puerta en T y vigas que asoman."""
    with k.en(x, y):
        h = []
        if puerta:
            h = [(w / 2 - 0.35, w / 2 + 0.35, -0.5, 0.9), (w / 2 - 0.6, w / 2 + 0.6, 0.9, 1.9)]
        if ventana:
            h = [(w / 2 - 0.3, w / 2 + 0.3, 1.1, 1.7)]
        k.muro((-w / 2, -f / 2), (w / 2, -f / 2), alto, 0.38, ARENISCA, B, roto, huecos=h)
        k.muro((w / 2, -f / 2), (w / 2, f / 2), alto, 0.38, ARENISCA, B, roto)
        k.muro((-w / 2, f / 2), (-w / 2, -f / 2), alto, 0.38, ARENISCA, B, roto)
        for i in range(int(w / 0.8)):
            if k.rng.random() < 0.8:
                xx = -w / 2 + 0.5 + i * 0.8
                k.palo((xx, -f / 2 - 0.5, alto * 0.82), (xx, f / 2 - 0.1, alto * 0.82), 0.07, VIGA)


def cliff_dwelling_block():
    k = Kit("cliff_dwelling_block", **POLVO)
    for x, z, r in ((-6, 3.0, 3.2), (-1.5, 3.8, 3.8), (3.5, 3.4, 3.5), (7, 2.2, 2.8)):
        k.roca((x, 5.4, z * 0.8), (r, 2.4, z * 1.35), RISCO, tosco=0.1, choca=True)
    k.roca((0.4, 4.4, 7.0), (8.2, 3.6, 1.3), RISCO, tosco=0.12, sub=2)
    k.choque((0.4, 4.4, 7.0), (12, 5, 1.8))
    k.caja((0, 0.6, -0.3), (14, 6.4, 1.2), CLARA, tosco=0.1)
    with k.en(0, 0, 0.3):
        cuarto(k, -4.6, 1.2, 3.2, 3.2, 2.6)
        cuarto(k, -1.2, 1.5, 3.4, 2.8, 4.4, roto=0.12)
        cuarto(k, 2.2, 1.2, 3.2, 3.2, 2.7, roto=0.35)
        cuarto(k, 5.2, 1.6, 2.6, 2.4, 3.6, False, 0.3, True)
        k.anillo(1.6, 0.5, 0.35, ARENISCA, 0, 360, 9, bloque=B, roto=0.3)
    for s in (-1, 1):
        k.palo((-4.0 + s * 0.3, -1.6, 0.2), (-3.4 + s * 0.3, 0.1, 3.4), 0.06, VIGA)
    for i in range(6):
        t = 0.12 + i * 0.15
        k.palo((-4.35 + 0.6 * t, -1.6 + 1.7 * t, 0.2 + 3.2 * t), (-3.65 + 0.6 * t, -1.6 + 1.7 * t, 0.2 + 3.2 * t), 0.035, VIGA)
    return k


def great_kiva():
    k = Kit("great_kiva", **POLVO)
    k.torno([(6.4, -1), (6.4, 0.04)], CLARA, 20, tosco=0.04)
    k.anillo(6.0, 1.9, 0.7, ARENISCA, -78, 258, 20, bloque=B, roto=0.35)
    k.anillo(5.2, 0.45, 0.8, CLARA, -70, 250, 16, bloque=B, roto=0.1, hondo=0.2)
    for x in (-2.2, 2.2):
        for y in (-2.0, 2.0):
            with k.en(x, y):
                k.torno([(0.75, -0.3), (0.72, 0.35)], CLARA, 10)
                k.palo((0, 0, 0.2), (k.azar(-0.1, 0.1), 0, k.azar(1.2, 3.4)), 0.3, VIGA, 0.27, 8, choca=True)
    k.caja((0, 0.2, 0.3), (1.2, 1.0, 0.55), ARENISCA)
    k.caja((0, 0.2, 0.56), (0.8, 0.6, 0.06), "#1d1817", choca=False)
    for s in (-1, 1):
        k.muro((s * 1.1 - 0.5, 1.6), (s * 1.1 + 0.5, 1.6), 0.6, 0.6, ARENISCA, B, 0.1, 0.2)
    for i in range(4):
        k.caja((0, -6.9 + i * 0.5, 0.12 - i * 0.04), (1.8, 0.5, 0.25), CLARA, choca=False)
    k.palo((-3.5, -0.6, 0.2), (1.2, -3.0, 0.5), 0.2, VIGA)
    k.escombro(6.5, 14, 0.5, ARENISCA, dentro=0.3)
    return k


def chaco_great_house():
    k = Kit("chaco_great_house", **POLVO)
    R = 10
    n = 7
    for i in range(n):
        a0, a1 = math.radians(12 + 156 * i / n), math.radians(12 + 156 * (i + 1) / n)
        alto = 2.4 + 3.2 * math.sin(math.pi * (i + 0.5) / n)
        for r, h in ((R, alto), (R - 3.2, alto * 0.6)):
            p, q = (r * math.cos(a0), r * math.sin(a0) - 3), (r * math.cos(a1), r * math.sin(a1) - 3)
            L = math.dist(p, q)
            k.muro(p, q, h, 0.6, ARENISCA, (1.15, 0.5), 0.35, huecos=[(L / 2 - 0.45, L / 2 + 0.45, -0.3 if r < R else 1.3, 1.8 if r < R else 2.0)])
        k.muro(((R - 3.2) * math.cos(a0), (R - 3.2) * math.sin(a0) - 3), (R * math.cos(a0), R * math.sin(a0) - 3), alto * 0.7, 0.5, ARENISCA, (1.15, 0.5), 0.4)
    k.muro((-9.6, -1.2), (9.6, -1.2), 1.2, 0.5, ARENISCA, (1.15, 0.5), 0.7, huecos=[(8.6, 10.6, -0.5, 3)])
    with k.en(-2.5, 1.6):
        k.anillo(1.9, 0.6, 0.4, ARENISCA, 0, 360, 10, bloque=B, roto=0.3)
    with k.en(3.2, 2.0):
        k.anillo(1.4, 0.5, 0.4, ARENISCA, 0, 360, 9, bloque=B, roto=0.3)
    k.escombro(9, 26, 0.6, ARENISCA, dentro=0.3)
    return k


def turquoise_mosaic():
    k = Kit("turquoise_mosaic")
    k.torno([(0.0, 0), (0.1, 0), (0.1, 0.012), (0.0, 0.014)], "#6a4c34", 14, "madera")
    for r, n, c in ((0.085, 16, ("#2fa39a", "#3cb8ae", "#238a86")), (0.06, 11, ("#17181c", "#26242a")), (0.036, 7, ("#3cb8ae", "#2fa39a")), (0.012, 3, ("#c8492f",))):
        for i in range(n):
            a = math.tau * i / n
            k.caja((r * math.cos(a), r * math.sin(a), 0.017), (0.02, math.tau * r / n * 0.88, 0.008), k.rng.choice(c), "pulido", (0, 0, math.degrees(a)), tosco=0.001, choca=False)
    return k


def cylinder_jar():
    k = Kit("cylinder_jar")
    k.torno([(0.05, 0), (0.055, 0.01), (0.055, 0.25), (0.047, 0.25), (0.045, 0.03)], "#e4dccb", 12, "piedra")
    for z in (0.05, 0.13, 0.21):
        for i in range(8):
            a = math.tau * i / 8
            k.caja((0.056 * math.cos(a), 0.056 * math.sin(a), z), (0.006, 0.03, 0.022), "#2a2523", rot=(45, 0, math.degrees(a)), tosco=0.001, choca=False)
    return k


def piezas():
    return {f.__name__: f() for f in (cliff_dwelling_block, great_kiva, chaco_great_house, turquoise_mosaic, cylinder_jar)}
