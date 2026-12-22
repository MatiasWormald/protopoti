"""Pantanos Aluviales: montículo de tierra, empalizada con baluartes y círculo de postes."""
import math
from ruin_kit import Kit

TIERRA, CEDRO, BARRO, COBRE, CONCHA = "#5c4f34", "#7d4a34", "#8a7350", "#b4683c", "#e6dcc8"
HIERBA = dict(cubierta="#5f7034", cuanta=0.85)


def platform_mound():
    k = Kit("platform_mound", **HIERBA)
    z = 0
    for w, f, h in ((20, 16, 2.6), (15.5, 11.5, 2.4)):
        k.caja((0, 0, z + h / 2 - (0.7 if z == 0 else 0)), (w, f, h + (1.4 if z == 0 else 0)), TIERRA, punta=0.84, tosco=0.25)
        z += h
    k.escalera(-12.5, -4.95, z, 3.4, TIERRA, 14, alfardas=False)
    for i in range(12):
        k.palo((-1.7, -12.2 + i * 0.63, 0.2 + i * 0.4), (1.7, -12.2 + i * 0.63, 0.22 + i * 0.4), 0.09, CEDRO)
    with k.en(0, 0.8, z):
        k.postes([(x * 1.1, s * 2.4) for x in range(-4, 5) for s in (-1, 1) if (x, s) != (0, -1)] + [(s * 4.4, y) for s in (-1, 1) for y in (-1.2, 0, 1.2)], 2.4, 0.14, CEDRO, 0.75, 0.4)
        k.muro((-4.4, 2.4), (4.4, 2.4), 1.1, 0.22, BARRO, bloque=(0.7, 0.35), roto=0.6, hondo=0.2)
        k.roca((0, 0, 0.05), (0.8, 0.8, 0.12), "#1f1a16")
    return k


def sunken_palisade():
    k = Kit("sunken_palisade", **HIERBA)
    pts = [(x * 0.42, 0) for x in range(-20, 21) if not -3 < x < 2]
    for c in (-6.0, 6.0):
        pts = [p for p in pts if abs(p[0] - c) > 1.1]
        pts += [(c + s * 1.2, -i * 0.42) for s in (-1, 1) for i in range(6)] + [(c + i * 0.42, -2.2) for i in range(-2, 3)]
    k.postes(pts, 3.0, 0.19, CEDRO, 0.6, 1.2, True, 9)
    k.muro((-8.4, 0.28), (-1.4, 0.28), 1.3, 0.2, BARRO, bloque=(0.7, 0.35), roto=0.8)
    for x in (-0.8, 0.7):
        k.palo((x, 0.8, 0.1), (x + 0.5, 3.6, 0.3), 0.19, CEDRO)
    return k


def woodhenge_post():
    k = Kit("woodhenge_post", **HIERBA)
    R = 8
    for i in range(12):
        a = math.tau * i / 12
        x, y = R * math.cos(a), R * math.sin(a)
        if i in (3, 8):
            k.palo((x, y, 0.3), (x - 4.6 * math.cos(a + 0.7), y - 4.6 * math.sin(a + 0.7), 0.35), 0.34, CEDRO, 0.3, 8, choca=True)
        else:
            k.postes([(x, y)], 5.4, 0.36, CEDRO, 0.35, 1.2, incl=4)
        k.roca((x, y, 0), (0.8, 0.8, 0.2), TIERRA)
    k.postes([(0, 0)], 6.6, 0.4, CEDRO, 0.05, 1.2, incl=2)
    k.torno([(1.6, -0.6), (1.5, 0.45), (1.2, 0.5)], TIERRA, 10, choca=True, tosco=0.06)
    return k


def birdman_plate():
    k = Kit("birdman_plate")
    k.caja((0, 0, 0.15), (0.2, 0.01, 0.3), COBRE, "metal", tosco=0.004, choca=False)
    O = "#d08a58"
    for s in (-1, 1):
        for i in range(4):
            k.caja((s * (0.045 + i * 0.012), -0.01, 0.2 - i * 0.032), (0.075, 0.008, 0.02), O, "metal", (0, s * (20 + i * 9), 0), tosco=0.001, choca=False)
        k.caja((s * 0.02, -0.01, 0.05), (0.02, 0.008, 0.08), O, "metal", tosco=0.001, choca=False)
    k.caja((0, -0.01, 0.15), (0.045, 0.01, 0.12), O, "metal", tosco=0.001, choca=False)
    k.roca((0, -0.01, 0.245), (0.025, 0.01, 0.028), O, "metal", 0.03)
    k.tubo([(0.015, -0.01, 0.245), (0.05, -0.01, 0.235)], 0.008, O, 0.002, 4, "metal")
    return k


def shell_gorget():
    k = Kit("shell_gorget")
    with k.en(0, 0, 0.08, incl=(90, 0)):
        k.torno([(0.0, 0.0), (0.075, 0.006), (0.08, 0.012), (0.0, 0.016)], CONCHA, 14, "pulido")
    k.espiral((0, -0.018, 0.08), 0.05, "#a8745a", 3, 0.004, "pulido")
    for s in (-1, 1):
        k.roca((s * 0.02, -0.016, 0.145), (0.006, 0.004, 0.006), "#2a2420", "pulido", 0.02)
    return k


def piezas():
    return {f.__name__: f() for f in (platform_mound, sunken_palisade, woodhenge_post, birdman_plate, shell_gorget)}
