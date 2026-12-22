"""Sierras Volcánicas: yácata, taller de obsidiana y muro de petroglifos."""
import math
from ruin_kit import Kit

BASALTO, XANAMU, OBSIDIANA, COBRE = "#4c474a", "#7a6a64", "#17151b", "#b46a3a"
CENIZA = dict(cubierta="#6b6152", cuanta=0.35)


def yacata(k, color=BASALTO, losa=XANAMU, niveles=6, r=6.2, alto=0.95):
    """Planta de ojo de cerradura: cuerpo redondo unido a uno rectangular por un pasillo."""
    z = 0
    for i in range(niveles):
        q = r - i * 0.62
        b = 1.2 if i == 0 else 0
        with k.en(0, 3.2, z):
            k.torno([(q, -b), (q * 0.985, alto)], color, 18, tosco=0.07)
            for g in (0, 30, 60):
                k.choque((0, 0, (alto - b) / 2), (q * 1.42, q * 1.36, alto + b), (0, 0, g))
        k.caja((0, -4.6, z + (alto - b) / 2), (15 - i * 1.25, 6.4 - i * 0.75, alto + b), color, punta=0.985, tosco=0.07)
        k.caja((0, -1.6, z + (alto - b) / 2), (5.6 - i * 0.3, 5, alto + b), color, tosco=0.05)
        # Losas talladas en el borde de cada cuerpo.
        for j in range(16):
            a = math.tau * j / 16
            if math.sin(a) > -0.75 and k.rng.random() < 0.75:
                k.caja((q * math.cos(a), 3.2 + q * math.sin(a), z + alto - 0.12), (0.22, q * 0.36, 0.26), losa, rot=(0, 0, math.degrees(a)), tosco=0.03, choca=False)
        z += alto
    with k.en(0, 0, 0):
        # Llega justo al borde del último cuerpo.
        k.escalera(-12.2, -4.6 - (6.4 - (niveles - 1) * 0.75) / 2 * 0.98, z, 2.6, losa, 18)
    return z


def yacata_platform():
    k = Kit("yacata_platform", **CENIZA)
    z = yacata(k)
    with k.en(0, 3.0, z):
        k.postes([(2.0 * math.cos(t), 2.0 * math.sin(t)) for t in (math.tau * i / 7 for i in range(7))], 2.0, 0.13, "#3a2c22", 0.6, 0.3)
        k.roca((0, 0, 0.1), (0.7, 0.7, 0.3), OBSIDIANA, "pulido")
    k.escombro(10, 22, 0.6, BASALTO, dentro=0.75)
    return k


def obsidian_workshop():
    k = Kit("obsidian_workshop", **CENIZA)
    k.muro((-3.6, 2.6), (3.6, 2.6), 1.7, 0.6, BASALTO, (0.8, 0.4), 0.5)
    k.muro((-3.6, -2.2), (-3.6, 2.6), 1.5, 0.6, BASALTO, (0.8, 0.4), 0.6)
    k.muro((3.6, 0.2), (3.6, 2.6), 1.3, 0.6, BASALTO, (0.8, 0.4), 0.6)
    k.postes([(-2.8, -1.8), (2.8, -1.8)], 2.4, 0.13, "#5a4534", 0.4)
    for x, y in ((-1.6, 0.6), (1.4, 0.2), (0.1, -1.6)):
        k.caja((x, y, 0.28), (1.0, 0.75, 0.6), XANAMU)
        for _ in range(4):
            k.cristal((x + k.azar(-0.3, 0.3), y + k.azar(-0.25, 0.25), 0.62), k.azar(0.1, 0.26), 0.05, OBSIDIANA, 70)
    for x, y in ((2.2, 1.6), (-2.6, -0.6), (-0.8, 1.8)):
        k.roca((x, y, 0.05), (0.75, 0.65, 0.35), OBSIDIANA, "pulido", 0.25)
        for _ in range(7):
            k.cristal((x + k.azar(-0.8, 0.8), y + k.azar(-0.7, 0.7), 0.05), k.azar(0.15, 0.5), 0.09, OBSIDIANA, 60)
    return k


def petroglyph_wall():
    k = Kit("petroglyph_wall", **CENIZA)
    for x, w, h in ((-3.4, 2.6, 2.7), (-0.8, 3.0, 3.6), (2.3, 2.8, 3.0), (4.6, 1.8, 1.9)):
        k.caja((x, k.azar(-0.15, 0.15), h / 2 - 0.5), (w, 1.1, h + 1), BASALTO, punta=0.88, tosco=0.16, rot=(-4, k.azar(-4, 4), 0))
    C = "#b8a894"
    k.espiral((-0.8, -0.72, 2.1), 0.62, C, 3, 0.045)
    k.espiral((-3.4, -0.74, 1.4), 0.42, C, 2.5, 0.04)
    k.espiral((2.5, -0.74, 1.8), 0.5, C, 3, 0.04)
    for i in range(5):
        k.caja((-1.7 + i * 0.42, -0.74, 0.75), (0.28, 0.08, 0.28), C, rot=(0, 45, 0), tosco=0.02, choca=False)
    k.tubo([(1.6, -0.74, 0.9), (1.9, -0.74, 1.1), (2.2, -0.74, 0.85), (2.5, -0.74, 1.1), (2.8, -0.74, 0.85), (3.1, -0.74, 1.1)], 0.04, C, lados=4, mat="piedra")
    k.escombro(5, 14, 0.6, BASALTO, dentro=0.3)
    return k


def copper_bell():
    k = Kit("copper_bell")
    k.torno([(0.012, 0), (0.045, 0.025), (0.05, 0.06), (0.03, 0.1), (0.012, 0.115)], COBRE, 12, "metal")
    for z in (0.045, 0.06, 0.075):
        k.torno([(0.05, z - 0.003), (0.054, z), (0.05, z + 0.003)], "#8a4c2a", 12, "metal")
    k.caja((0, 0, 0.004), (0.085, 0.012, 0.02), "#1a1412", tosco=0.001, choca=False)
    k.tubo([(0.018 * math.cos(t), 0, 0.12 + 0.02 * math.sin(t)) for t in (math.pi * i / 6 for i in range(7))], 0.006, COBRE, lados=5, mat="metal")
    return k


def obsidian_mirror():
    k = Kit("obsidian_mirror")
    with k.en(0, 0.01, 0.12, incl=(82, 0)):
        k.torno([(0.0, 0), (0.1, 0), (0.1, 0.012), (0.0, 0.012)], OBSIDIANA, 18, "pulido", tono=0.02)
        k.torno([(0.1, -0.002), (0.112, -0.002), (0.112, 0.014), (0.1, 0.014)], "#7a5a3a", 18, "madera")
    k.caja((0, 0, 0.005), (0.07, 0.06, 0.02), "#7a5a3a", "madera", tosco=0.001, choca=False)
    return k


def piezas():
    return {f.__name__: f() for f in (yacata_platform, obsidian_workshop, petroglyph_wall, copper_bell, obsidian_mirror)}
