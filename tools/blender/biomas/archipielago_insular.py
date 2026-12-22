"""Archipiélago Insular: carbet, abrigo con petroglifos y cobertizo de canoas."""
import math
from ruin_kit import Kit
from biomas.fiordos_brumosos import canoa

PALO, PALMA, CORAL, ROCA = "#8a7152", "#a08a4c", "#d8c8b0", "#5a5450"
ISLA = dict(cubierta="#6a8a3a", cuanta=0.3)


def techo_dos_aguas(k, L, W, alto, cima, quitar=0.4):
    for s in (-1, 1):
        for x in range(int(L)):
            for f in range(3):
                if k.rng.random() < quitar:
                    continue
                t = (f + 0.5) / 3
                k.caja((-L / 2 + x + 0.5, s * W * (1 - t), alto + (cima - alto) * t + 0.1), (1.08, W / 3 * 1.5, 0.12), PALMA, "madera",
                       (-s * math.degrees(math.atan2(cima - alto, W)), 0, 0), tosco=0.07, choca=False)


def esqueleto(k, L, W, alto, cima):
    for x in (-L / 2, 0, L / 2):
        for s in (-1, 1):
            k.palo((x, s * W, -0.8), (x, s * W, alto), 0.14, PALO, choca=True)
            k.palo((x, s * (W + 0.4), alto - 0.2), (x, 0, cima), 0.09, PALO)
    for s in (-1, 1):
        k.palo((-L / 2 - 0.4, s * W, alto), (L / 2 + 0.4, s * W, alto), 0.1, PALO)
    k.palo((-L / 2 - 0.5, 0, cima), (L / 2 + 0.5, 0, cima), 0.11, PALO)


def carbet_frame():
    k = Kit("carbet_frame", **ISLA)
    esqueleto(k, 9, 3, 2.3, 4.6)
    techo_dos_aguas(k, 9, 3.2, 2.3, 4.6, 0.45)
    for x in (-2.2, 2.2):
        k.palo((x, 0, -0.8), (x, 0, 4.5), 0.16, PALO, choca=True)
    k.tubo([(-2.2, 0, 1.5), (-0.9, 0.1, 0.9), (0.9, 0.1, 0.9), (2.2, 0, 1.5)], 0.14, "#c9b48a", 0.14, 5)
    for i in range(7):
        a = math.tau * i / 7
        k.roca((3.3 + 0.45 * math.cos(a), 0.45 * math.sin(a), 0.07), (0.16, 0.14, 0.12), CORAL)
    k.escombro(5, 8, 0.4, CORAL)
    return k


def petroglyph_cave():
    k = Kit("petroglyph_cave", **ISLA)
    for x, y, r, h in ((-3.8, 1, 2.0, 2.4), (3.9, 0.8, 2.1, 2.5), (-2.6, 3.6, 2.4, 2.8), (2.8, 3.8, 2.4, 2.7), (0, 5.0, 2.6, 3.0)):
        k.roca((x, y, h * 0.4), (r, r, h), ROCA, choca=True, tosco=0.14)
    k.roca((0, 2.2, 4.0), (5.2, 3.6, 1.2), ROCA, tosco=0.12)
    k.choque((0, 2.2, 4.0), (7.5, 5, 1.6))
    k.caja((0, 3.3, 1.2), (3.6, 0.8, 3.4), "#6a625c", tosco=0.1)
    C = "#e8dcc4"
    k.espiral((-0.9, 2.84, 1.9), 0.4, C, 2.5, 0.04)
    for x, z in ((0.5, 1.9), (1.2, 1.2), (-0.4, 0.9)):
        k.tubo([(x + 0.28 * math.cos(t), 2.84, z + 0.32 * math.sin(t)) for t in (math.tau * i / 8 for i in range(9))], 0.035, C, lados=4, mat="piedra")
        for s in (-1, 1):
            k.roca((x + s * 0.1, 2.83, z + 0.07), (0.045, 0.04, 0.045), C, sub=0)
        k.tubo([(x - 0.1, 2.84, z - 0.12), (x, 2.84, z - 0.17), (x + 0.1, 2.84, z - 0.12)], 0.025, C, lados=4, mat="piedra")
    k.escombro(5, 12, 0.5, CORAL, dentro=0.5)
    return k


def canoe_shed():
    k = Kit("canoe_shed", **ISLA)
    esqueleto(k, 7, 2, 1.9, 3.3)
    techo_dos_aguas(k, 7, 2.2, 1.9, 3.3, 0.55)
    for x in (-2, 0, 2):
        k.palo((x, -1.2, 0.1), (x, 1.2, 0.1), 0.13, PALO)
    with k.en(0.3, 0.2, 0.22, 3, (6, 0)):
        canoa(k, 6.4, "#7a5238", 0.5)
        k.choque((0, 0, 0.35), (5, 0.9, 0.7))
    with k.en(1.5, -3.6, 0.05, 25):
        k.palo((-0.9, 0, 0.05), (0.7, 0, 0.05), 0.035, PALO)
        k.caja((1.0, 0, 0.05), (0.7, 0.24, 0.04), PALO, "madera", choca=False)
    k.escombro(4.5, 8, 0.4, CORAL, dentro=0.5)
    return k


def greenstone_amulet():
    k = Kit("greenstone_amulet")
    V = "#4f9a76"
    k.roca((0, 0, 0.05), (0.034, 0.016, 0.045), V, "pulido", 0.04)
    k.roca((0, -0.004, 0.105), (0.03, 0.016, 0.022), V, "pulido", 0.04)
    for s in (-1, 1):
        k.roca((s * 0.02, -0.012, 0.118), (0.011, 0.009, 0.011), "#7fc49a", "pulido", 0.03)
        k.tubo([(s * 0.028, 0, 0.03), (s * 0.05, -0.004, 0.012), (s * 0.03, -0.01, 0.002)], 0.011, V, 0.008, 5, "pulido")
        k.tubo([(s * 0.028, 0, 0.075), (s * 0.048, -0.006, 0.06), (s * 0.038, -0.012, 0.04)], 0.009, V, 0.006, 5, "pulido")
    return k


def conch_trumpet():
    k = Kit("conch_trumpet")
    n = 26
    k.tubo([(-0.1 + 0.2 * (i / n) ** 0.8, 0.045 * (i / n) * math.cos(i * 0.75), 0.06 + 0.045 * (i / n) * math.sin(i * 0.75)) for i in range(n + 1)], 0.006, "#ecd9c0", 0.05, 8, "pulido")
    k.roca((0.1, -0.02, 0.055), (0.035, 0.045, 0.05), "#e8a58e", "pulido", 0.05)
    return k


def piezas():
    return {f.__name__: f() for f in (carbet_frame, petroglyph_cave, canoe_shed, greenstone_amulet, conch_trumpet)}
