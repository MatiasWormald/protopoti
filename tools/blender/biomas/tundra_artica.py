"""Tundra Ártica: casas semisubterráneas de costillas de ballena, secaderos y armazones de umiak."""
import math
from ruin_kit import Kit

HUESO, PIEDRA, TURBA, MADERA = "#d9d2bd", "#7f8a92", "#5a5244", "#9a8f7d"
NIEVE = dict(cubierta="#eef4f8", cuanta=0.75)


def costilla(k, x, y, giro, alto=3.0, vuelo=2.4, color=HUESO, entera=1.0):
    """Costilla clavada en el suelo que se curva hacia dentro (+X local)."""
    with k.en(x, y, 0, giro):
        n = 7
        k.tubo([(vuelo * (1 - math.cos(t)) * 0.95, 0, -0.5 + (alto + 0.5) * math.sin(t))
                for t in (math.pi / 2 * entera * i / n for i in range(n + 1))], 0.15, color, 0.07, 5, tono=0.06)
        k.choque((0.15, 0, 0.8), (0.4, 0.3, 2.4))


def whalebone_house():
    k = Kit("whalebone_house", **NIEVE)
    k.torno([(3.3, -0.6), (3.3, 0.08)], PIEDRA, 12, tosco=0.05)
    k.anillo(3.5, 1.1, 0.8, TURBA, -65, 245, 12, bloque=(0.7, 0.35), roto=0.3)
    for i in range(9):
        a = -60 + 300 * i / 8
        if i != 5:
            costilla(k, 3.2 * math.cos(math.radians(a)), 3.2 * math.sin(math.radians(a)), a + 180, entera=1.0 if i % 3 else 0.6)
    # Túnel de entrada, con mandíbulas en la puerta.
    for s in (-1, 1):
        k.muro((s * 0.9, -6.5), (s * 0.9, -3.3), 0.9, 0.5, TURBA, bloque=(0.6, 0.3), roto=0.4)
        k.tubo([(s * 1.1, -3.4, -0.4), (s * 1.2, -3.4, 1.3), (s * 0.7, -3.4, 2.3), (0.05 * s, -3.4, 2.6)], 0.17, HUESO, 0.1, 6)
    k.caja((0, 1.9, 0.3), (3.6, 1.5, 0.4), PIEDRA)
    k.roca((1.2, -0.6, 0.1), (0.35, 0.35, 0.2), "#2b2a2c")
    k.escombro(5.5, 14, 0.5, PIEDRA, dentro=0.7)
    return k


def meat_rack():
    k = Kit("meat_rack", **NIEVE)
    for x in (-2.4, 0, 2.4):
        for s in (-1, 1):
            k.palo((x + 0.1, s * 1.1, -0.5), (x - 0.1, s * 0.12, 2.6), 0.09, MADERA, 0.07, choca=True)
    k.palo((-2.7, 0, 2.5), (0.4, 0, 2.6), 0.08, MADERA)
    k.palo((0.6, 0.1, 2.5), (3.0, 1.5, 0.1), 0.08, MADERA)
    for x in (-2, -1.4, -0.7):
        k.tubo([(x, 0, 2.5), (x, 0.05, 1.7)], 0.03, "#6a4a3c", 0.06, 4)
    k.roca((1.8, -1.2, 0.2), (0.6, 0.5, 0.35), PIEDRA, choca=True)
    costilla(k, -3.2, 1.2, -30, 1.6, 1.2)
    k.escombro(3.6, 8, 0.4, PIEDRA)
    return k


def umiak_frame():
    k = Kit("umiak_frame", **NIEVE)
    with k.en(0, 0, 0.35, incl=(16, 0)):
        media = lambda t: 1.1 * (1 - abs(t) ** 2.4)
        ts = [i / 9 for i in range(-9, 10)]
        k.tubo([(t * 4.4, 0, 0.35 * abs(t) ** 3) for t in ts], 0.09, MADERA)
        for s in (-1, 1):
            k.tubo([(t * 4.4, s * media(t), 0.95 + 0.35 * abs(t) ** 3) for t in ts], 0.06, MADERA)
            k.tubo([(t * 4.2, s * media(t) * 0.8, 0.45 + 0.35 * abs(t) ** 3) for t in ts], 0.045, MADERA)
        for i in range(-6, 7):
            t = i / 7.5
            if i in (-2, 4):
                continue
            w = media(t)
            k.tubo([(t * 4.4, -w, 0.95), (t * 4.4, -w * 0.8, 0.4), (t * 4.4, 0, 0.02), (t * 4.4, w * 0.8, 0.4), (t * 4.4, w, 0.95)], 0.045, HUESO, 0.045, 4)
        k.choque((0, 0, 0.45), (6.5, 1.8, 0.9))
    for x in (-2.2, 2.2):
        k.roca((x, 0.4, 0.1), (0.7, 1.0, 0.4), PIEDRA)
    k.escombro(4.6, 8, 0.45, PIEDRA, dentro=0.5)
    return k


def ivory_goggles():
    k = Kit("ivory_goggles")
    n = 10
    for i in range(n):
        a, b = (math.radians(200 + 140 * j / n) for j in (i, i + 1))
        for z in (0.016, -0.016):
            k.tubo([(0.08 * math.cos(a), 0.08 * math.sin(a) + 0.07, z), (0.08 * math.cos(b), 0.08 * math.sin(b) + 0.07, z)], 0.014, "#efe6cc", lados=4, mat="pulido")
    k.caja((0, -0.012, 0), (0.02, 0.012, 0.05), "#efe6cc", "pulido", tosco=0.001, choca=False)
    k.tubo([(-0.075, 0.05, 0), (-0.06, 0.12, -0.02), (0.05, 0.13, -0.02), (0.075, 0.05, 0)], 0.004, "#6a4a30", lados=4)
    return k


def carved_harpoon_head():
    k = Kit("carved_harpoon_head")
    k.tubo([(0, 0, -0.1), (0, 0, 0.02), (0, 0, 0.09)], 0.022, "#e6dcc0", 0.012, 6, "pulido")
    k.tubo([(0, 0, 0.08), (0, 0, 0.15)], 0.026, "#59636e", 0.002, 4, "pulido")
    for z in (-0.06, -0.02, 0.03):
        k.tubo([(0.015, 0, z), (0.05, 0, z - 0.035)], 0.009, "#e6dcc0", 0.002, 4, "pulido")
    for z in (-0.08, -0.04, 0.0):
        k.torno([(0.024, z), (0.026, z + 0.005), (0.024, z + 0.01)], "#4a3a2a", 6)
    return k


def piezas():
    return {f.__name__: f() for f in (whalebone_house, meat_rack, umiak_frame, ivory_goggles, carved_harpoon_head)}
