"""Bosque Caducifolio: casa larga quemada, empalizada y silo de maíz."""
import math
from ruin_kit import Kit

QUEMADO, PALO, CORTEZA, PIEDRA = "#2c2622", "#7a6248", "#6b5038", "#6f6a60"
HOJAS = dict(cubierta="#9a5a28", cuanta=0.5)


def longhouse_foundation():
    k = Kit("longhouse_foundation", **HOJAS)
    L, W = 10.5, 3.1
    k.caja((0, 0, -0.42), (L * 2 + 1, W * 2 + 0.8, 0.96), "#4a3a2a", tosco=0.06)
    for s in (-1, 1):
        k.postes([(x * 1.5, s * W) for x in range(-7, 8) if k.rng.random() < 0.85], 2.3, 0.13, QUEMADO, 0.8, 0.9)
        k.postes([(x * 3.0, s * 1.2) for x in range(-3, 4)], 3.2, 0.17, QUEMADO, 0.7, 0.9)
        for x in range(-6, 7, 2):
            k.caja((x * 1.5, s * 2.3, 0.35), (2.4, 0.9, 0.1), PALO, "madera", (k.azar(-8, 8), k.azar(-8, 8), 0))
    # Arcos de árbol joven que siguen en pie.
    for x in (-9, -7.5, -6, 4.5):
        k.tubo([(x, W * math.cos(t), 3.9 * math.sin(t) ** 0.8 if 0 < t < math.pi else 0) for t in (math.pi * i / 10 for i in range(11))], 0.07, PALO)
    for x in range(4):
        with k.en(-7 + x * 4.6, 0, 0.06):
            for i in range(8):
                a = math.tau * i / 8
                k.roca((0.5 * math.cos(a), 0.5 * math.sin(a), 0.08), (0.17, 0.15, 0.13), PIEDRA)
            k.roca((0, 0, 0.02), (0.4, 0.4, 0.07), "#1a1716")
    for _ in range(9):
        x, y, g = k.azar(-9, 9), k.azar(-2.6, 2.6), k.azar(0, 3)
        k.palo((x, y, 0.15), (x + 2.2 * math.cos(g), y + 2.2 * math.sin(g), k.azar(0.15, 0.6)), 0.1, QUEMADO)
    return k


def palisade_ring():
    k = Kit("palisade_ring", **HOJAS)
    R = 7.0
    pts = [(R * math.cos(math.radians(a)), R * math.sin(math.radians(a))) for a in range(-74, 255, 5) if not 95 < a < 125 and not 20 < a < 30]
    k.postes(pts, 3.4, 0.2, PALO, 0.45, afilado=True)
    for s in (-1, 1):
        k.palo((s * 1.7, -R + 0.1, -1), (s * 1.7, -R + 0.1, 4.2), 0.28, PALO, choca=True)
    k.palo((-2.2, -R + 0.1, 3.7), (2.2, -R + 0.1, 3.9), 0.17, PALO)
    # Plataforma de vigía.
    for x, y in ((3.4, 3.4), (5.0, 3.0), (3.8, 5.0)):
        k.palo((x, y, -0.6), (x, y, 2.4), 0.14, PALO, choca=True)
    k.caja((4.1, 3.8, 2.45), (2.4, 2.4, 0.14), CORTEZA, "madera", (4, -6, 12))
    for _ in range(8):
        a, r = k.azar(0, 6.28), k.azar(2, 6)
        k.palo((r * math.cos(a), r * math.sin(a), 0.15), (r * math.cos(a) + k.azar(-2, 2), r * math.sin(a) + k.azar(-2, 2), 0.2), 0.17, PALO)
    return k


def corn_storage_pit():
    k = Kit("corn_storage_pit", **HOJAS)
    k.anillo(1.5, 0.45, 0.35, PIEDRA, 0, 360, 10, bloque=(0.5, 0.25), roto=0.3)
    k.torno([(1.35, 0.1), (1.2, 0.12)], "#1d1712", 10)
    for i in range(7):
        a = math.radians(20 + i * 26)
        k.caja((1.4 * math.cos(a), 1.4 * math.sin(a), 0.6), (0.5, 0.06, 0.9), CORTEZA, "madera", (0, 0, math.degrees(a) + 90), choca=False)
    k.postes([(-2.1, -1.4), (2.1, -1.4), (-2.1, 1.6), (2.1, 1.6)], 2.6, 0.12, PALO, 0.2)
    k.palo((-2.4, -1.4, 2.2), (2.4, -1.4, 2.2), 0.09, PALO)
    k.caja((0, -0.4, 2.35), (4.4, 2.2, 0.08), CORTEZA, "madera", (14, 0, 3), choca=False)
    for x, y in ((1.0, -2.0), (1.6, -2.4), (-2.2, 0.3)):
        with k.en(x, y):
            k.torno([(0.2, 0), (0.33, 0.25), (0.3, 0.5), (0.22, 0.6)], "#a58a5a", 8, "madera", choca=True)
            for _ in range(5):
                k.roca((k.azar(-0.15, 0.15), k.azar(-0.15, 0.15), 0.62), (0.05, 0.13, 0.05), k.rng.choice(("#d8a63a", "#7a3b4a", "#e0cfa0")), tosco=0.05)
    return k


def wampum_fragment():
    """Collar de cuentas de barro y hueso. No imita cinturones de cuentas de ningún pueblo."""
    k = Kit("wampum_fragment")
    for i in range(22):
        a = math.radians(-60 + 300 * i / 21)
        grande = i % 4 == 0
        k.roca((0.11 * math.cos(a), 0.085 * math.sin(a), 0.01), ((0.012,) * 3 if grande else (0.008,) * 3), "#b5562f" if grande else ("#e0d4b4" if i % 2 else "#6f7a4a"), "pulido", 0.03)
    k.tubo([(0, 0.085, 0.008), (0.005, 0.12, 0.008), (-0.005, 0.15, 0.006)], 0.004, "#7a5a3c", 0.002, 4)
    return k


def antler_comb():
    k = Kit("antler_comb")
    H = "#d9c9a0"
    k.caja((0, 0, 0.1), (0.11, 0.014, 0.035), H, "pulido", tosco=0.001, choca=False)
    for i in range(9):
        if i != 6:
            k.tubo([(-0.048 + i * 0.012, 0, 0.09), (-0.048 + i * 0.012, 0, 0.0)], 0.005, H, 0.002, 4, "pulido")
    for s in (-1, 1):
        k.tubo([(s * 0.045, 0, 0.11), (s * 0.05, 0, 0.15), (s * 0.02, 0, 0.175), (0, 0, 0.16)], 0.009, H, 0.006, 5, "pulido")
    return k


def piezas():
    return {f.__name__: f() for f in (longhouse_foundation, palisade_ring, corn_storage_pit, wampum_fragment, antler_comb)}
