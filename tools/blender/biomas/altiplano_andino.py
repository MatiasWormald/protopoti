"""Altiplano Andino: qullqas, calzada y muro de piedra encajada."""
import math
from ruin_kit import Kit

GRANITO, CLARO, ICHU, BRONCE = "#8c8a86", "#a5a19a", "#a8924e", "#a8803c"
ESCARCHA = dict(cubierta="#dfe3e4", cuanta=0.35)


def qullqa(k, r=2.0, techo=True):
    k.anillo(r, 2.3, 0.5, GRANITO, -72, 252, 12, bloque=(0.6, 0.36), roto=0.08 if techo else 0.5)
    for s in (-1, 1):
        k.caja((s * 0.62, -r, 0.85), (0.35, 0.6, 2.2), CLARO, rot=(0, -s * 5, 0))
    k.caja((0, -r, 2.02), (1.7, 0.62, 0.3), CLARO)
    k.caja((0, 0, -0.2), (r * 1.7, r * 1.7, 0.5), GRANITO, rot=(0, 0, 45), choca=False)
    if techo:
        k.torno([(r + 0.55, 2.15), (r * 0.55, 3.6), (0.0, 4.5)], ICHU, 12, "madera", 70, 330, tosco=0.07)
        for i in range(7):
            a = math.radians(-20 + i * 14)
            k.palo(((r + 0.4) * math.cos(a), (r + 0.4) * math.sin(a), 2.2), (0, 0, 4.4), 0.05, "#6f5a42")


def qullqa_storehouse():
    k = Kit("qullqa_storehouse", **ESCARCHA)
    for x, y, g, t in ((-4.6, 0.4, -6, True), (0.2, 0, 3, False), (4.8, 0.5, 8, True)):
        with k.en(x, y, 0, g):
            qullqa(k, 1.9, t)
    k.muro((-7, 3.6), (7.2, 3.8), 1.0, 0.6, GRANITO, (0.9, 0.42), 0.4)
    k.escombro(7, 14, 0.45, GRANITO, dentro=0.2)
    return k


def paved_road_segment():
    k = Kit("paved_road_segment", **ESCARCHA)
    x = -10
    while x < 10:
        w = k.azar(0.8, 1.3)
        y = -2
        while y < 2:
            h = k.azar(0.7, 1.2)
            if k.rng.random() < 0.88:
                k.caja((x + w / 2, min(y + h / 2, 1.7), -0.1 + k.azar(0, 0.07)), (w - 0.05, h - 0.05, 0.4), k.rng.choice((GRANITO, CLARO)), tosco=0.05, choca=False)
            y += h
        x += w
    k.choque((0, 0, -0.1), (20, 4, 0.42))
    k.muro((-10, 2.4), (9, 2.4), 0.9, 0.55, GRANITO, (0.9, 0.42), 0.45)
    k.muro((-7, -2.4), (10, -2.4), 0.8, 0.55, GRANITO, (0.9, 0.42), 0.6)
    for s in (-1, 1):
        k.caja((8.8, s * 2.5, 1.1), (1.1, 0.9, 3.4), CLARO, punta=0.82)
    return k


def fitted_stone_wall():
    """Bloques irregulares que casan sin argamasa, con puerta trapezoidal."""
    k = Kit("fitted_stone_wall", **ESCARCHA)
    filas = [(0.95, -0.95), (0.85, 0), (0.75, 0.85), (0.65, 1.6), (0.55, 2.25), (0.5, 2.8)]
    for f, (h, z) in enumerate(filas):
        x = -7 + f * 0.07
        while x < 7 - f * 0.07:
            w = min(k.azar(0.8, 1.7) * (1.15 - f * 0.08), 7 - f * 0.07 - x)
            xm = x + w / 2
            puerta = abs(xm - 1.5) < 0.95 - f * 0.05 and 0 <= z < 2.2
            if w > 0.15 and not puerta and not (f > 3 and math.sin(x * 0.9 + 2) > 0.5 + (5 - f) * 0.25):
                k.caja((xm, f * 0.05, z + h / 2), (w - 0.025, 1.15 - f * 0.07, h - 0.02), k.rng.choice((GRANITO, CLARO, GRANITO)), tosco=0.05, rot=(0, k.azar(-1.5, 1.5), 0))
            x += w
    k.caja((1.5, 0.1, 2.42), (2.6, 1.0, 0.5), CLARO)
    for x in (-5, -3, -1, 4.2):
        k.caja((x, -0.52, 1.35), (0.55, 0.12, 0.75), "#4a4846", punta=0.85, tosco=0.01, choca=False)
    k.muro((6.6, 0.6), (6.6, 5), 1.8, 0.8, GRANITO, (1.0, 0.5), 0.5)
    k.escombro(6, 12, 0.7, GRANITO, dentro=0.3)
    return k


def quipu_bundle():
    k = Kit("quipu_bundle")
    k.tubo([(-0.16, 0, 0.26), (-0.05, 0, 0.245), (0.06, 0, 0.25), (0.16, 0, 0.265)], 0.009, "#c9b48a", lados=6)
    for i in range(17):
        x = -0.15 + i * 0.0188
        c = k.rng.choice(("#c9b48a", "#8a3a2a", "#6a7a3a", "#3f5a7a", "#d89a38"))
        L = k.azar(0.14, 0.24)
        k.tubo([(x, 0, 0.25), (x + k.azar(-0.006, 0.006), -0.008, 0.25 - L * 0.5), (x + k.azar(-0.012, 0.012), 0, 0.25 - L)], 0.004, c, 0.003, 4)
        for _ in range(3):
            k.roca((x, -0.004, 0.25 - L * k.azar(0.2, 0.95)), (0.0075, 0.0075, 0.009), c, "madera", 0.05, sub=0)
    return k


def bronze_tumi():
    k = Kit("bronze_tumi")
    k.torno([(0.0, 0), (0.085, 0), (0.085, 0.006), (0.0, 0.006)], BRONCE, 14, "metal", 180, 360)
    with k.en(0, 0, 0.003):
        k.caja((0, 0.07, 0), (0.028, 0.15, 0.008), BRONCE, "metal", tosco=0.001, choca=False)
        k.roca((0, 0.165, 0), (0.035, 0.03, 0.012), "#d9a83a", "metal", 0.04)
        for s in (-1, 1):
            k.roca((s * 0.013, 0.17, 0.01), (0.007, 0.007, 0.004), "#2fa39a", "pulido", 0.02)
    return k


def piezas():
    return {f.__name__: f() for f in (qullqa_storehouse, paved_road_segment, fitted_stone_wall, quipu_bundle, bronze_tumi)}
