"""Selva Kárstica: pirámide de caliza tomada por las raíces, altar de cenote y arco falso."""
import math
from ruin_kit import Kit

CALIZA, CLARA, RAIZ, ROJO, JADE = "#b3ab90", "#c9c2a8", "#6b5a42", "#9a4a34", "#3f8f6a"
SELVA = dict(cubierta="#456b2c", cuanta=0.6)


def raiz(k, puntos, r=0.24):
    k.tubo(puntos, r, RAIZ, r * 0.25, 6)


def piramide(k, niveles=5, ancho=18, alto=1.6, metido=1.45, color=CALIZA, losa=CLARA):
    z, w, f = k.cuerpos(niveles, ancho, ancho, alto, metido, color, losa=losa)
    k.escalera(-ancho / 2 - 3.6, -f / 2 + 0.1, z, 3.2, losa)
    return z, w, f


def templete(k, w, f, alto=2.6, color=CALIZA):
    """Cuarto con puerta y crestería."""
    m = w / 2
    k.muro((-m, -f / 2), (m, -f / 2), alto, 0.7, color, (0.9, 0.45), 0.12, 0.1, huecos=[(m - 0.7, m + 0.7, -0.5, 2.0)])
    k.muro((-m, f / 2), (m, f / 2), alto, 0.7, color, (0.9, 0.45), 0.3, 0.1)
    for s in (-1, 1):
        k.muro((s * m, -f / 2), (s * m, f / 2), alto, 0.7, color, (0.9, 0.45), 0.3, 0.1)
    k.caja((0, -f / 2, alto * 0.98), (w + 0.5, 1.0, 0.35), CLARA)
    k.muro((-m * 0.7, 0), (m * 0.7, 0), alto + 1.9, 0.6, color, (0.9, 0.45), 0.35, -alto + 0.05)


def limestone_pyramid():
    k = Kit("limestone_pyramid", **SELVA)
    z, w, f = piramide(k)
    with k.en(0, 0.4, z):
        templete(k, 4.6, 3.6)
    for s in (-1, 1):
        k.caja((s * 2.3, -12.4, 0.35), (0.9, 1.5, 1.0), CLARA, punta=0.85)
    for g in (35, 118, 200, 290):
        a = math.radians(g)
        c, s = math.cos(a), math.sin(a)
        raiz(k, [(c * 3, s * 3, z + 0.2), (c * 4.8, s * 4.8, z - 1.2), (c * 6.6, s * 6.4, z - 3.4), (c * 8.4, s * 8.2, 1.8), (c * 10.2, s * 9.4, 0)], 0.34)
    k.escombro(11, 22, 0.6, CALIZA, dentro=0.8)
    return k


def cenote_shrine():
    k = Kit("cenote_shrine", **SELVA)
    k.torno([(3.0, -0.7), (3.1, 0.12)], CALIZA, 14, tosco=0.12)
    k.torno([(1.95, 0.13), (1.9, 0.16)], "#123c40", 14, "pulido")
    k.anillo(2.3, 0.55, 0.6, CALIZA, 0, 360, 14, bloque=(0.7, 0.3), roto=0.3, hondo=0.4)
    k.caja((0, 4.4, 0.1), (5.2, 2.6, 1.4), CALIZA)
    k.caja((0, 4.4, 1.15), (1.8, 1.0, 0.75), CLARA)
    for s in (-1, 1):
        with k.en(s * 2.1, 4.4, 0.8):
            for i in range(4 if s < 0 else 2):
                with k.en(k.azar(-0.04, 0.04), 0, i * 0.62):
                    k.torno([(0.36, 0), (0.35, 0.6)], CLARA, 9, choca=True)
    for i in range(3):
        k.caja((0, 2.95 - i * 0.02, 0.55 - i * 0.25), (2.4, 0.5 + i * 0.4, 0.28), CLARA, choca=False)
    for g in (200, 320):
        c, s = math.cos(math.radians(g)), math.sin(math.radians(g))
        raiz(k, [(c * 4.6, s * 4.6, 0), (c * 3.4, s * 3.4, 0.6), (c * 2.3, s * 2.3, 0.7), (c * 1.6, s * 1.6, 0.1)], 0.16)
    k.escombro(5, 10, 0.5, CALIZA, dentro=0.6)
    return k


def corbel_arch():
    k = Kit("corbel_arch", **SELVA)
    for s in (-1, 1):
        k.caja((s * 2.9, 0, 1.4), (3.0, 2.2, 4.2), CALIZA, tosco=0.06)
        for i in range(5):
            k.caja((s * (2.75 - i * 0.27), 0, 2.45 + 0.42 * (i + 1)), (3.3, 2.2 - 0.02 * i, 0.43), CLARA if i % 2 else CALIZA, tosco=0.04)
        k.muro((s * 4.3, 0), (s * 8, 0.2), 2.4, 1.2, CALIZA, (0.95, 0.45), 0.6)
    k.caja((0, 0, 4.95), (8.2, 2.3, 0.5), CLARA)
    k.greca(-4.0, 4.0, 3.75, -1.15, 0.85, ROJO, 0.14)
    for x in (-2.6, 2.6):
        k.caja((x, -1.18, 1.6), (1.3, 0.16, 1.3), CLARA, tosco=0.02, choca=False)
        k.caja((x, -1.3, 1.55), (0.3, 0.3, 0.5), CALIZA, tosco=0.03, choca=False)
    raiz(k, [(3.6, 0.4, 5.1), (3.9, -1.0, 4.9), (3.5, -1.35, 3.0), (4.2, -1.5, 1.2), (4.6, -2.6, 0)], 0.26)
    raiz(k, [(-1.5, -0.3, 5.2), (-1.9, -1.25, 4.6), (-1.5, -1.3, 3.6)], 0.13)
    return k


def painted_codex():
    k = Kit("painted_codex")
    k.caja((0, 0, 0.012), (0.15, 0.24, 0.02), "#6b4a2e", "madera", tosco=0.002, choca=False)
    for i in range(5):
        k.caja((0.004 * (i % 2), 0, 0.026 + i * 0.006), (0.14, 0.23, 0.005), "#e9dcb8", "madera", tosco=0.001, choca=False)
    for y in range(6):
        for x in range(3):
            k.caja((-0.042 + x * 0.042, -0.09 + y * 0.036, 0.054), (0.028, 0.024, 0.003), k.rng.choice((ROJO, "#26221f", "#2f7a74", "#c98a34")), "madera", tosco=0.002, choca=False)
    return k


def jade_mask_piece():
    k = Kit("jade_mask_piece")
    for f in range(7):
        w = 0.085 * math.sin(math.pi * (f + 1.2) / 8.4) ** 0.6
        n = max(2, round(w / 0.022))
        for c in range(-n, n):
            x, z = (c + 0.5) * w / n, 0.03 + f * 0.034
            if f > 4 and c > n - 3:
                continue
            ojo = f == 4 and abs(abs(x) - 0.035) < 0.014
            k.caja((x, -0.03 + 2.6 * x * x, z), (w / n * 0.9, 0.012, 0.03), "#efe8d4" if ojo else k.rng.choice((JADE, "#57a67c", "#2f7a5a")), "pulido", (0, 0, math.degrees(x * 5)), tosco=0.002, choca=False)
    k.caja((0, -0.045, 0.125), (0.022, 0.03, 0.05), JADE, "pulido", tosco=0.002, choca=False)
    k.caja((0, -0.038, 0.072), (0.045, 0.012, 0.014), ROJO, "pulido", tosco=0.001, choca=False)
    return k


def piezas():
    return {f.__name__: f() for f in (limestone_pyramid, cenote_shrine, corbel_arch, painted_codex, jade_mask_piece)}
