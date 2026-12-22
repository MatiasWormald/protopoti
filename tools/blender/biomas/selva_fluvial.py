"""Selva Fluvial: maloca hundida, empalizada de río y conchal."""
import math
from ruin_kit import Kit

PALO, PALMA, CONCHA, BARRO = "#6e563c", "#7d7038", "#ddd2ba", "#9a6a48"
SELVA = dict(cubierta="#3f6424", cuanta=0.55)


def collapsed_maloca():
    k = Kit("collapsed_maloca", **SELVA)
    L, W, H = 8, 3.8, 4.4
    for i in range(9):
        x = -L + i * 2
        caida = max(0, (i - 4) / 5)
        pts = [(x + caida * 1.8 * math.sin(t), W * math.cos(t), H * (1 - 0.72 * caida) * math.sin(t) - (0.5 if t in (0, math.pi) else 0)) for t in (math.pi * j / 10 for j in range(11))]
        k.tubo(pts, 0.1, PALO)
        if i < 5:
            for s in (-1, 1):
                k.choque((x, s * W, 0.8), (0.3, 0.3, 2.2))
    for t in (0.5, 1.0, math.pi / 2, 2.1, 2.6):
        k.tubo([(x, W * math.cos(t), H * (1 - 0.72 * max(0, x / 10)) * math.sin(t)) for x in (-8, -4, 0, 4, 8)], 0.06, PALO)
    for i in range(12):
        x = -7.4 + (i % 6) * 1.5
        s = -1 if i < 6 else 1
        if k.rng.random() < 0.3:
            continue
        for t in (0.35, 0.8, 1.2):
            if k.rng.random() < 0.8:
                y, z = s * W * 1.04 * math.cos(t), H * 1.04 * math.sin(t) * (1 - 0.72 * max(0, x / 10))
                k.caja((x, y, z), (1.55, 1.5, 0.12), PALMA, "madera", (-s * (90 - math.degrees(t) * 0.95), 0, 0), tosco=0.1, choca=False)
    k.postes([(x, 0) for x in (-6, -2, 2)], 4.3, 0.16, PALO, 0.15)
    k.choque((6.2, 0, 0.5), (3.2, 5.5, 1.2))
    k.roca((-3.8, 0.9, 0.04), (0.6, 0.6, 0.08), "#1f1a16")
    return k


def river_palisade():
    k = Kit("river_palisade", **SELVA)
    k.postes([(x * 0.45, 0.5 * math.sin(x * 0.25)) for x in range(-19, 20) if abs(x) > 2], 3.0, 0.16, PALO, 0.5, 1.2, True, 8)
    k.postes([(x * 0.9, 1.9 + 0.5 * math.sin(x * 0.5)) for x in range(-9, 10)], 2.0, 0.13, PALO, 0.6, 1.0, True, 10)
    for s in (-1, 1):
        k.palo((s * 1.25, 0, -1.2), (s * 1.25, 0, 4.0), 0.22, PALO, choca=True)
        k.roca((s * 1.25, 0, 4.2), (0.25, 0.28, 0.32), BARRO)
    k.palo((-1.5, 0, 3.4), (1.5, 0, 3.5), 0.12, PALO)
    return k


def shell_midden():
    k = Kit("shell_midden", **SELVA)
    k.roca((0, 0, -0.3), (5.5, 4.2, 2.3), "#8c8068", tosco=0.1, sub=2)
    k.choque((0, 0, 0.4), (6.5, 5, 2.0))
    k.choque((0, 0, 1.2), (3.6, 2.8, 1.2))
    for _ in range(150):
        a, r = k.azar(0, math.tau), math.sqrt(k.azar(0, 1))
        x, y = 5.2 * r * math.cos(a), 4.0 * r * math.sin(a)
        z = -0.3 + 2.3 * math.sqrt(max(0, 1 - r * r * 0.96))
        k.roca((x, y, z + 0.04), (k.azar(0.1, 0.24), k.azar(0.1, 0.2), 0.08), k.rng.choice((CONCHA, "#cfc0a4", "#e8dfcc")), sub=0)
    for x, y in ((1.2, -0.6), (-1.8, 0.9)):
        with k.en(x, y, 1.6, k.azar(0, 360), (35, 0)):
            k.torno([(0.15, 0), (0.42, 0.25), (0.38, 0.5), (0.28, 0.6)], BARRO, 9, "piedra", 0, 280)
    return k


def feather_mantle_clasp():
    k = Kit("feather_mantle_clasp")
    k.torno([(0.0, 0), (0.035, 0), (0.035, 0.01), (0.0, 0.014)], "#d9c9a0", 10, "pulido")
    for i in range(13):
        a = math.radians(200 + i * 11.7)
        L = 0.13 + 0.03 * math.sin(math.pi * i / 12)
        c, s = math.cos(a), math.sin(a)
        k._malla([(0.03 * c, 0.03 * s, 0.004), (L * 0.6 * c - 0.012 * s, L * 0.6 * s + 0.012 * c, 0.008), (L * c, L * s, 0.004), (L * 0.6 * c + 0.012 * s, L * 0.6 * s - 0.012 * c, 0.008),
                  (0.03 * c, 0.03 * s, 0.0), (L * 0.6 * c - 0.012 * s, L * 0.6 * s + 0.012 * c, 0.004), (L * c, L * s, 0.0), (L * 0.6 * c + 0.012 * s, L * 0.6 * s - 0.012 * c, 0.004)],
                 [[3, 2, 1, 0], [4, 5, 6, 7]], "#b8281e" if i % 3 else "#d87a2a", "madera")
    return k


def polychrome_urn():
    k = Kit("polychrome_urn")
    k.torno([(0.07, 0), (0.12, 0.05), (0.13, 0.14), (0.09, 0.21), (0.1, 0.25), (0.085, 0.25), (0.075, 0.21)], "#e6dcc4", 14)
    for z, r, c in ((0.06, 0.124, "#8a3426"), (0.17, 0.117, "#8a3426"), (0.115, 0.131, "#2a2522")):
        k.torno([(r, z - 0.006), (r + 0.004, z), (r, z + 0.006)], c, 14)
    for s in (-1, 1):
        k.roca((s * 0.04, -0.118, 0.145), (0.016, 0.01, 0.014), "#2a2522", tosco=0.04)
    k.caja((0, -0.13, 0.125), (0.014, 0.02, 0.04), "#e6dcc4", tosco=0.002, choca=False)
    return k


def piezas():
    return {f.__name__: f() for f in (collapsed_maloca, river_palisade, shell_midden, feather_mantle_clasp, polychrome_urn)}
