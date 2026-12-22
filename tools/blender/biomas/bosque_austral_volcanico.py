"""Bosque Austral Volcánico: ruka, cancha de palin y chemamull."""
import math
from ruin_kit import Kit

ROBLE, PAJA, BASALTO, PLATA = "#6d5640", "#9a8450", "#3d3b3c", "#c9ced4"
CENIZA = dict(cubierta="#4a4a48", cuanta=0.55)


def ruka_frame():
    k = Kit("ruka_frame", **CENIZA)
    A, B = 5.6, 3.8
    borde = lambda a: (A * math.cos(a), B * math.sin(a))
    k.postes([borde(math.tau * i / 22) for i in range(22) if i not in (16, 17, 5)], 1.7, 0.12, ROBLE, 0.25)
    for x in (-2.4, 2.4):
        for s in (-1, 1):
            k.palo((x, s * 1.3, -0.8), (x, s * 1.3, 3.5), 0.17, ROBLE, choca=True)
        k.palo((x, -1.7, 3.5), (x, 1.7, 3.5), 0.13, ROBLE)
    for s in (-1, 1):
        k.palo((-3.2, s * 1.3, 3.65), (3.2, s * 1.3, 3.65), 0.12, ROBLE)
    k.palo((-3.4, 0, 4.5), (3.4, 0, 4.5), 0.14, ROBLE)
    for i in range(22):
        if i in (5, 6, 12, 16, 17):
            continue
        x, y = borde(math.tau * i / 22)
        k.palo((x * 1.06, y * 1.06, 1.4), (max(-3.2, min(3.2, x * 0.75)), 0, 4.55), 0.07, ROBLE)
    # Haces de junquillo que aguantan en un lado.
    for f in range(4):
        for i in range(9):
            if k.rng.random() < 0.25:
                continue
            a = math.radians(35 + i * 13)
            t = 0.12 + f * 0.19
            x, y = borde(a)
            p = (x * 1.08 * (1 - t) + x * 0.6 * t, y * 1.08 * (1 - t), 1.5 + 3.0 * t)
            k.caja(p, (1.25, 0.95, 0.16), PAJA, "madera", (-38 * math.sin(a), 30 * math.cos(a), 0), tosco=0.08, choca=False)
    for i in range(8):
        a = math.tau * i / 8
        k.roca((0.6 * math.cos(a), 0.6 * math.sin(a), 0.1), (0.2, 0.18, 0.16), BASALTO)
    return k


def palin_field():
    k = Kit("palin_field", **CENIZA)
    L, W = 12, 3.6
    for s in (-1, 1):
        x = -L
        while x < L:
            if k.rng.random() < 0.8:
                k.palo((x, s * W, 0.08), (x + 2.1, s * W + k.azar(-0.15, 0.15), 0.1), 0.12, ROBLE)
            x += 2.3
        k.postes([(s * L, y) for y in (-W, 0, W)], 2.2, 0.16, ROBLE, 0.3)
        k.palo((s * L, -W, 0.1), (s * L, W, 0.12), 0.1, ROBLE)
    for x, y, g in ((-3, 0.8, 0.4), (1.5, -1.2, 2.0), (6, 1.4, 1.2)):
        with k.en(x, y, 0.06, math.degrees(g)):
            k.tubo([(0, 0, 0), (1.0, 0, 0), (1.25, 0.12, 0), (1.35, 0.35, 0)], 0.04, ROBLE, 0.05)
    k.roca((0, 0, 0.1), (0.12, 0.12, 0.12), "#8a5a3a", tosco=0.04)
    for x in (-6, 0, 6):
        k.caja((x, W + 1.4, 0.2), (2.6, 0.5, 0.5), ROBLE, "madera")
    return k


def poste(k, alto):
    """Poste tallado con anillos y muescas: un dibujo inventado, sin rostro ni figura."""
    k.palo((0, 0, -0.8), (0, 0, alto), 0.3, ROBLE, 0.24, 8, choca=True)
    for i in range(4):
        z = alto * (0.35 + i * 0.16)
        k.torno([(0.3, z), (0.35, z + 0.07), (0.3, z + 0.14)], ROBLE, 8, "madera")
        if i % 2:
            for s in range(6):
                a = math.tau * s / 6
                k.caja((0.28 * math.cos(a), 0.28 * math.sin(a), z + 0.27), (0.07, 0.07, 0.16), "#2a211a", "madera", (0, 0, math.degrees(a)), tosco=0.01, choca=False)
    k.torno([(0.24, alto), (0.33, alto + 0.05), (0.33, alto + 0.16), (0.0, alto + 0.24)], ROBLE, 8, "madera")


def carved_chemamull():
    """Postes de un lindero. No representan figuras funerarias."""
    k = Kit("carved_chemamull", **CENIZA)
    for x, y, g, h, inc in ((-1.6, 0, 6, 3.0, 4), (0.2, 0.5, -3, 3.5, -3), (2.0, 0.1, -10, 2.7, 9)):
        with k.en(x, y, 0, g, (inc, 0)):
            poste(k, h)
    with k.en(0.5, -2.2, 0.3, 70, (0, 86)):
        poste(k, 2.6)
    k.escombro(3.4, 12, 0.5, BASALTO, dentro=0.4)
    return k


def silver_trapelacucha():
    k = Kit("silver_trapelacucha")
    k.torno([(0.0, 0.0), (0.04, 0.0), (0.04, 0.006), (0.0, 0.006)], PLATA, 12, "metal")
    with k.en(0, 0, 0, incl=(0, 0)):
        for s in (-1, 1):
            for i in range(5):
                k.tubo([(s * 0.025, -0.04 - i * 0.02, 0.003), (s * 0.025, -0.056 - i * 0.02, 0.003)], 0.005, PLATA, 0.005, 5, "metal")
        k.caja((0, -0.155, 0.003), (0.1, 0.035, 0.006), PLATA, "metal", tosco=0.001, choca=False)
        for i in range(5):
            k.tubo([(-0.04 + i * 0.02, -0.17, 0.003), (-0.04 + i * 0.02, -0.195, 0.003)], 0.003, PLATA, 0.003, 4, "metal")
            k.roca((-0.04 + i * 0.02, -0.205, 0.004), (0.008, 0.01, 0.004), PLATA, "metal", 0.02)
    return k


def kultrun_frame():
    """Batea de madera con asas, de uso diario."""
    k = Kit("kultrun_frame")
    k.torno([(0.0, 0), (0.12, 0.0), (0.2, 0.06), (0.215, 0.09), (0.195, 0.09), (0.11, 0.025), (0.0, 0.02)], ROBLE, 12, "madera", tosco=0.004)
    for s in (-1, 1):
        k.caja((s * 0.235, 0, 0.08), (0.07, 0.09, 0.02), ROBLE, "madera", tosco=0.004, choca=False)
    for i in range(10):
        a = math.tau * i / 10
        k.tubo([(0.2 * math.cos(a), 0.2 * math.sin(a), 0.062), (0.207 * math.cos(a + 0.2), 0.207 * math.sin(a + 0.2), 0.078)], 0.005, "#c9b48a", lados=4)
    return k


def piezas():
    return {f.__name__: f() for f in (ruka_frame, palin_field, carved_chemamull, silver_trapelacucha, kultrun_frame)}
