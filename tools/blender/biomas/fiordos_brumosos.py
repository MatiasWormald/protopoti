"""Fiordos Brumosos: casa de tablones, poste tallado caído y embarcadero de canoas.
Las tallas son formas inventadas, no copias de emblemas de ningún clan."""
import math
from ruin_kit import Kit

CEDRO, CENIZA, ROJO, NEGRO, TURQUESA = "#7a6650", "#8c8577", "#8a3426", "#2a2826", "#3f7f7a"
MUSGO = dict(cubierta="#4a6b34", cuanta=0.6)


def talla(k, alto, r):
    """Poste tallado en Z: caras, alas y picos apilados."""
    z = 0
    i = 0
    while z < alto:
        h = min(k.azar(1.1, 1.5), alto - z)
        if h < 0.5:
            break
        k.torno([(r, z), (r * 1.06, z + h * 0.3), (r * 0.98, z + h * 0.8), (r * 0.9, z + h)], CEDRO, 9, "madera")
        for s in (-1, 1):
            k.roca((s * r * 0.45, -r * 0.92, z + h * 0.66), (r * 0.26, r * 0.14, r * 0.2), NEGRO, "madera", 0.03)
            k.roca((s * r * 0.45, -r * 1.02, z + h * 0.66), (r * 0.11, r * 0.08, r * 0.1), "#d8d0bc", "madera", 0.03)
            k.caja((s * r * 0.45, -r * 0.98, z + h * 0.84), (r * 0.6, r * 0.2, r * 0.16), NEGRO, "madera", (0, s * 12, 0), tosco=0.01, choca=False)
            if i % 2:
                k.caja((s * r * 1.5, 0, z + h * 0.45), (r * 1.4, r * 0.24, h * 0.5), TURQUESA, "madera", (0, s * 14, 0), tosco=0.02, choca=False)
        k.caja((0, -r * 1.0, z + h * 0.26), (r * 1.2, r * 0.25, r * 0.28), ROJO, "madera", tosco=0.01, choca=False)
        if i % 2 == 0:
            k.tubo([(0, -r * 0.8, z + h * 0.5), (0, -r * 1.9, z + h * 0.42)], r * 0.3, ROJO, r * 0.08, 5)
        z += h
        i += 1


def plank_house_frame():
    k = Kit("plank_house_frame", **MUSGO)
    L, W = 6.5, 5.0
    for y in (-L, 0, L):
        for s in (-1, 1):
            roto = y == L and s == 1
            k.palo((s * 2.6, y, -1), (s * 2.6, y, 2.2 if roto else 4.4), 0.42, CEDRO, 0.38, 9, choca=True)
            k.palo((s * W, y, -1), (s * W, y, 2.6), 0.22, CENIZA, choca=True)
            if not roto:
                k.palo((s * (W + 0.5), y, 2.5), (0, y, 5.4), 0.16, CENIZA)
    k.palo((-2.6, -L - 0.8, 4.6), (-2.6, L + 0.8, 4.6), 0.36, CEDRO, lados=8)
    k.palo((2.6, -L - 0.8, 4.6), (2.6, 1.2, 4.6), 0.36, CEDRO, lados=8)
    k.palo((3.2, 1.6, 4.0), (4.4, L + 1.5, 0.3), 0.34, CEDRO, lados=8, choca=True)
    # Tablones que quedan en las paredes y parte del tejado.
    for s, y0, y1 in ((-1, -L, L), (1, -L, 1)):
        y = y0
        while y < y1:
            if k.rng.random() < 0.62:
                h = k.azar(1.2, 2.6)
                k.caja((s * W, y + 0.3, h / 2 - 0.2), (0.1, 0.56, h + 0.4), CENIZA, "madera", tosco=0.03)
            y += 0.6
    for x in range(-8, 9):
        if abs(x) > 1 and k.rng.random() < 0.8:
            h = 2.6 + (8 - abs(x)) * 0.3 * k.azar(0.5, 1)
            k.caja((x * 0.58, -L, h / 2 - 0.2), (0.54, 0.12, h + 0.4), CENIZA, "madera", tosco=0.03)
    for y in (-5.6, -4.9, -4.2, -2.6, -1.9):
        k.caja((-3.9, y, 3.65), (3.2, 0.6, 0.09), CENIZA, "madera", (0, -40, 0), tosco=0.03, choca=False)
    k.caja((0, 0, -0.35), (3, 4, 0.9), "#4a453c")
    k.escombro(6.5, 12, 0.6, CENIZA, "madera")
    return k


def fallen_totem():
    k = Kit("fallen_totem", **MUSGO)
    k.torno([(0.62, -1), (0.6, 1.1), (0.5, 1.5), (0.2, 1.9)], CEDRO, 9, "madera", choca=True, tosco=0.05)
    with k.en(1.1, 0.6, 0.55, 24, (0, 88)):
        talla(k, 7.5, 0.55)
        k.choque((0, 0, 3.7), (1.1, 1.1, 7.4))
    with k.en(-2.6, 2.4, 0.4, 140, (0, 80)):
        talla(k, 1.9, 0.5)
        k.choque((0, 0, 0.9), (1, 1, 1.8))
    k.escombro(4, 12, 0.5, CENIZA, "madera")
    return k


def canoa(k, largo=7.5, color=CEDRO, medio=0.62):
    n, filas = 12, []
    for i in range(n + 1):
        t = -1 + 2 * i / n
        w = medio * (1 - abs(t) ** 2.6) + 0.04
        alza = 0.5 * abs(t) ** 3.5
        filas.append([(t * largo / 2, y * w, z + alza) for y, z in ((-1, 0.75), (-0.82, 0.28), (0, 0), (0.82, 0.28), (1, 0.75), (0.84, 0.74), (0.62, 0.32), (0, 0.12), (-0.62, 0.32), (-0.84, 0.74))])
    m = len(filas[0])
    caras = [[i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m, (i + 1) * m + j] for i in range(n) for j in range(m)]
    caras += [list(range(m))[::-1], [n * m + j for j in range(m)]]
    k._malla([p for f in filas for p in f], caras, color, "madera")


def canoe_landing():
    k = Kit("canoe_landing", **MUSGO)
    for i in range(7):
        k.palo((-1.9, i * 1.5 - 4.5, 0.05), (1.9 + k.azar(-0.4, 0.4), i * 1.5 - 4.4, 0.08), 0.17, CENIZA)
    with k.en(0.2, 0, 0.22, 88, (5, 0)):
        canoa(k)
        k.choque((0, 0, 0.35), (6, 1.1, 0.7))
    with k.en(-3.2, 1.5, 0.7, 75, (158, 0)):
        canoa(k, 5.5, CENIZA, 0.5)
    k.choque((-3.2, 1.5, 0.35), (1.1, 4.5, 0.7), (0, 0, -15))
    k.postes([(2.6, -4.5), (2.7, -1.5), (2.6, 1.5), (2.7, 4.5)], 1.7, 0.15, CENIZA)
    k.escombro(5.5, 10, 0.5, "#5a6062", dentro=0.6)
    return k


def bentwood_box():
    k = Kit("bentwood_box")
    k.caja((0, 0, 0.09), (0.22, 0.18, 0.18), CEDRO, "madera", tosco=0.002, choca=False)
    k.caja((0.015, 0, 0.195), (0.25, 0.21, 0.03), "#5d4a38", "madera", (0, 4, 8), tosco=0.002, choca=False)
    for s in (-1, 1):
        k.caja((s * 0.05, -0.092, 0.11), (0.06, 0.008, 0.045), NEGRO, "madera", tosco=0.002, choca=False)
        k.caja((s * 0.05, -0.096, 0.11), (0.022, 0.008, 0.02), ROJO, "madera", tosco=0.001, choca=False)
    k.caja((0, -0.092, 0.045), (0.14, 0.008, 0.025), ROJO, "madera", tosco=0.002, choca=False)
    return k


def copper_shield():
    k = Kit("copper_shield")
    perfil = [(-0.11, 0.3), (0.11, 0.3), (0.055, 0.15), (0.08, 0), (-0.08, 0), (-0.055, 0.15)]
    k._malla([(x, y, z) for y in (-0.008, 0.008) for x, z in perfil],
             [[5, 4, 3, 2, 1, 0], [6, 7, 8, 9, 10, 11]] + [[i, (i + 1) % 6, (i + 1) % 6 + 6, i + 6] for i in range(6)], "#b8683a", "metal")
    k.caja((0, -0.012, 0.08), (0.012, 0.01, 0.15), "#8a4a28", "metal", tosco=0.001, choca=False)
    k.caja((0, -0.012, 0.155), (0.11, 0.01, 0.012), "#8a4a28", "metal", tosco=0.001, choca=False)
    k.espiral((0, -0.012, 0.23), 0.045, "#6a3820", 2, 0.004, "metal")
    return k


def piezas():
    return {f.__name__: f() for f in (plank_house_frame, fallen_totem, canoe_landing, bentwood_box, copper_shield)}
