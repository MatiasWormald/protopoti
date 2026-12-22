"""Manglar y Estuario: tumba anegada, hilera de columnas de basalto y palafito."""
import math
from ruin_kit import Kit

BASALTO, BARRO, PALO, ORO, VASIJA = "#5a5652", "#5a4a34", "#5f4c38", "#e0b040", "#c98a58"
LIMO = dict(cubierta="#55662e", cuanta=0.6)


def vasija(k, x, y, z=0.0, r=0.3, incl=0, hasta=360):
    with k.en(x, y, z, k.azar(0, 360), (incl, 0)):
        k.torno([(r * 0.45, 0), (r, r * 0.7), (r * 0.85, r * 1.3), (r * 0.5, r * 1.5), (r * 0.62, r * 1.75)], k.rng.choice((VASIJA, "#8a3a2a", "#d9c3a0")), 9, "piedra", 0, hasta)


def drowned_shaft_tomb():
    k = Kit("drowned_shaft_tomb", **LIMO)
    k.caja((0, 0, -0.35), (6.4, 5.0, 0.9), BARRO, tosco=0.12)
    for a, b in (((-2.2, -1.6), (2.2, -1.6)), ((2.2, -1.6), (2.2, 1.6)), ((2.2, 1.6), (-2.2, 1.6)), ((-2.2, 1.6), (-2.2, -1.6))):
        k.muro(a, b, 0.65, 0.5, BASALTO, (0.6, 0.3), 0.3, 0.3)
    k.caja((0, 0, 0.16), (4.2, 3.0, 0.06), "#27321e", "pulido", tosco=0.0, choca=False)
    for x, y in ((-1.5, 0.9), (-0.9, 1.0), (1.4, -0.8), (1.5, 0.6), (3.0, -2.2), (-3.0, 1.9)):
        vasija(k, x, y, 0.12, k.azar(0.2, 0.34), k.azar(0, 70), k.azar(220, 360))
    for _ in range(9):
        k.roca((k.azar(-1.2, 1.2), k.azar(-0.9, 0.9), 0.2), (0.09, 0.07, 0.03), ORO, "metal", sub=0)
    for x, y, h in ((-3.0, -2.2, 2.6), (3.0, 2.2, 1.8), (-3.1, 2.1, 1.0)):
        k.palo((x, y, -0.9), (x + k.azar(-0.4, 0.4), y, h), 0.25, BASALTO, 0.23, 6, "piedra", True)
    return k


def basalt_column_row():
    k = Kit("basalt_column_row", **LIMO)
    for i in range(11):
        x = -7.5 + i * 1.5
        if i in (4, 8):
            k.palo((x - 0.8, -1.1, 0.2), (x + 1.3, -2.0, 0.25), 0.28, BASALTO, 0.25, 6, "piedra", True)
            continue
        h = k.azar(1.9, 3.3)
        k.palo((x, k.azar(-0.15, 0.15), -1), (x + k.azar(-0.35, 0.35), k.azar(-0.3, 0.3), h), 0.3, BASALTO, 0.26, 6, "piedra", True)
        if i % 3 == 0:
            # Remate tallado con forma de animal agazapado.
            k.roca((x, -0.15, h + 0.12), (0.34, 0.42, 0.28), "#6f6a62", tosco=0.06)
            k.roca((x, -0.55, h + 0.2), (0.2, 0.22, 0.18), "#6f6a62", tosco=0.06)
    k.caja((0, 2.6, 0.0), (2.6, 1.3, 1.2), BASALTO)
    for x in (-0.7, 0.1, 0.8):
        vasija(k, x, 2.5, 0.6, 0.2)
    k.escombro(7, 12, 0.4, BASALTO)
    return k


def stilt_platform():
    k = Kit("stilt_platform", **LIMO)
    for x in (-3, -1, 1, 3):
        for y in (-2, 0, 2):
            h = 2.0 if x < 2 or y > 0 else 1.2
            k.palo((x, y, -1.3), (x + k.azar(-0.12, 0.12), y, h), 0.14, PALO, choca=True)
    for y in range(-9, 10):
        if k.rng.random() < 0.87:
            k.caja((-0.9, y * 0.24, 2.05), (4.8, 0.2, 0.07), PALO, "madera", (0, k.azar(-1, 1), k.azar(-2, 2)), tosco=0.015, choca=False)
    k.choque((-0.9, 0, 2.02), (4.8, 4.6, 0.14))
    k.caja((2.6, -0.6, 1.1), (2.8, 3.6, 0.1), PALO, "madera", (4, 34, 0), tosco=0.05)
    for s in (-1, 1):
        k.palo((-3.0, s * 2, 2.0), (-3.0, s * 2, 4.2), 0.1, PALO, choca=True)
        k.palo((-3.2, s * 2.1, 4.1), (0.8, s * 2.0, 3.6), 0.08, PALO)
    for x in range(5):
        if x != 3:
            k.caja((-2.8 + x * 0.8, 0.6, 4.05 - x * 0.1), (0.75, 3.2, 0.08), "#84783e", "madera", (0, 7, 0), tosco=0.08, choca=False)
    # Rampa de troncos para subir.
    for i in range(8):
        k.palo((-1.6, -5.4 + i * 0.42, 0.12 + i * 0.25), (-0.2, -5.4 + i * 0.42, 0.12 + i * 0.25), 0.1, PALO)
    k.choque((-0.9, -3.9, 1.04), (1.6, 4.1, 0.14), (32, 0, 0))
    vasija(k, -2.2, 1.2, 2.1, 0.28)
    return k


def embossed_gold_disc():
    k = Kit("embossed_gold_disc")
    with k.en(0, 0, 0.12, incl=(90, 0)):
        k.torno([(0.0, 0.004), (0.06, 0.0), (0.105, 0.004), (0.11, 0.012), (0.0, 0.016)], ORO, 18, "metal", tono=0.03)
        for r, n, t in ((0.095, 20, 0.006), (0.065, 12, 0.008)):
            for i in range(n):
                a = math.tau * i / n
                k.roca((r * math.cos(a), r * math.sin(a), 0.015), (t, t, t * 0.8), ORO, "metal", 0.02, sub=0)
    k.espiral((0, -0.018, 0.12), 0.045, "#b8862a", 2.5, 0.004, "metal")
    return k


def polychrome_plate():
    k = Kit("polychrome_plate")
    k.torno([(0.05, 0), (0.055, 0.03), (0.13, 0.06), (0.135, 0.066), (0.0, 0.04)], "#ead9b4", 16)
    for r, c in ((0.118, "#7a2f3a"), (0.095, "#2a2322"), (0.035, "#7a2f3a")):
        z = 0.04 + 0.026 * r / 0.135
        k.torno([(r - 0.005, z), (r, z + 0.005), (r + 0.005, z + 0.002)], c, 16)
    for i in range(6):
        a = math.tau * i / 6
        z = 0.056
        k.tubo([(0.045 * math.cos(a), 0.045 * math.sin(a), z), (0.07 * math.cos(a + 0.35), 0.07 * math.sin(a + 0.35), z + 0.005), (0.085 * math.cos(a + 0.1), 0.085 * math.sin(a + 0.1), z + 0.007)], 0.005, "#7a3f7a", 0.003, 4, "piedra")
    return k


def piezas():
    return {f.__name__: f() for f in (drowned_shaft_tomb, basalt_column_row, stilt_platform, embossed_gold_disc, polychrome_plate)}
