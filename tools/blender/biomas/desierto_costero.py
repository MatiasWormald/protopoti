"""Desierto Costero: huaca de adobe, muro con relieves y tumba de pozo saqueada."""
import math
from ruin_kit import Kit

ADOBE, CLARO, ROJO, ORO = "#c09a64", "#d8b880", "#9a4a30", "#d9a83a"
ARENA = dict(cubierta="#dcc08c", cuanta=0.8)


def huaca(k, color=ADOBE, niveles=4, ancho=22, fondo=18, alto=1.7, metido=1.7):
    """Pirámide de adobe gastada por la lluvia, con rampa a un lado."""
    z, w, f = k.cuerpos(niveles, ancho, fondo, alto, metido, color, punta=0.93)
    with k.en(-ancho * 0.18):
        k.escalera(-fondo / 2 - 5.5, -f / 2 + 0.2, z, 2.6, color, 16, alfardas=False)
    for _ in range(16):
        n = k.rng.randrange(niveles)
        ww, ff = ancho - 2 * metido * n, fondo - 2 * metido * n
        s = k.rng.choice((-1, 1))
        # Surcos de agua y derrumbes.
        k.roca((s * ww / 2, k.azar(-0.45, 0.45) * ff, n * alto + 0.2), (k.azar(0.6, 1.5), k.azar(0.7, 1.6), k.azar(0.5, 1.3)), color)
    return z, w, f


def adobe_huaca():
    k = Kit("adobe_huaca", **ARENA)
    z, w, f = huaca(k)
    with k.en(0, 0, z):
        k.muro((-w / 2 + 0.6, f / 2 - 0.6), (w / 2 - 0.6, f / 2 - 0.6), 1.9, 0.6, CLARO, (0.8, 0.4), 0.6, 0.2)
        k.muro((w / 2 - 0.6, -f / 2 + 0.6), (w / 2 - 0.6, f / 2 - 0.6), 1.9, 0.6, CLARO, (0.8, 0.4), 0.5, 0.2)
    k.greca(-3, 8.5, 0.5, -8.9, 1.15, ROJO, 0.35)
    k.roca((9.5, 6.5, 0), (3.2, 4, 1.3), CLARO)
    return k


def adobe_wall_relief():
    k = Kit("adobe_wall_relief", **ARENA)
    k.muro((-6, 0), (6, 0), 3.4, 0.9, ADOBE, (1.0, 0.45), 0.4)
    k.muro((-6, 0), (-6, 4), 2.6, 0.9, ADOBE, (1.0, 0.45), 0.6)
    for i in range(9):
        x = -5.2 + i * 1.15
        for s in (-1, 1):
            k.caja((x + s * 0.21, -0.5, 0.95), (0.62, 0.14, 0.16), CLARO, rot=(0, s * 45, 0), tosco=0.01, choca=False)
            k.caja((x + s * 0.21, -0.5, 0.53), (0.62, 0.14, 0.16), CLARO, rot=(0, -s * 45, 0), tosco=0.01, choca=False)
        k.roca((x, -0.48, 0.74), (0.12, 0.1, 0.12), ROJO, tosco=0.04)
    k.greca(-5.6, 2.5, 1.55, -0.5, 0.95, ROJO, 0.16)
    k.roca((4.5, -1.4, 0), (2.2, 1.6, 0.7), CLARO)
    k.escombro(6, 14, 0.6, ADOBE, dentro=0.3)
    return k


def looted_shaft_tomb():
    k = Kit("looted_shaft_tomb", **ARENA)
    for a, b in (((-1.8, -2.4), (1.8, -2.4)), ((1.8, -2.4), (1.8, 2.4)), ((1.8, 2.4), (-1.8, 2.4)), ((-1.8, 2.4), (-1.8, -2.4))):
        k.muro(a, b, 0.7, 0.5, ADOBE, (0.6, 0.28), 0.3)
    k.caja((0, 0, 0.02), (3.2, 4.4, 0.08), "#1e1813", choca=False)
    for y in (-1.5, -0.4, 1.3):
        k.palo((-2.2, y, 0.6), (k.azar(0.5, 2.2), y + 0.2, k.azar(0.1, 0.65)), 0.11, "#6f5a42")
    for x, y, r in ((-4, 1, 1.7), (3.8, -1.2, 1.9), (2.5, 4.2, 1.5)):
        k.roca((x, y, 0), (r, r * 0.9, r * 0.45), CLARO)
    for i in range(7):
        with k.en(k.azar(-3.5, 3.5), k.azar(-4.5, -2.9), 0.06, k.azar(0, 360), (k.azar(40, 90), 0)):
            k.torno([(0.06, 0), (0.17, 0.12), (0.12, 0.25), (0.06, 0.3)], k.rng.choice((ROJO, CLARO, "#e6dac0")), 8, "piedra", 0, k.azar(150, 300))
    return k


def stirrup_vessel():
    k = Kit("stirrup_vessel")
    k.torno([(0.05, 0), (0.09, 0.04), (0.095, 0.09), (0.06, 0.14), (0.0, 0.15)], "#d9c3a0", 12)
    k.torno([(0.093, 0.055), (0.098, 0.065), (0.096, 0.08), (0.092, 0.085)], ROJO, 12)
    k.tubo([(0.055 * math.cos(t), 0, 0.14 + 0.07 * math.sin(t)) for t in (math.pi * i / 10 for i in range(11))], 0.012, ROJO, lados=6, mat="piedra")
    k.torno([(0.013, 0.2), (0.013, 0.26), (0.018, 0.265)], ROJO, 8)
    return k


def gilded_nose_ornament():
    k = Kit("gilded_nose_ornament")
    k.torno([(0.018, 0), (0.075, 0.0), (0.075, 0.006), (0.018, 0.006)], ORO, 16, "metal", 115, 425)
    for i in range(9):
        a = math.radians(195 + 150 * i / 8)
        k.roca((0.083 * math.cos(a), 0.083 * math.sin(a), 0.003), (0.009, 0.009, 0.004), ORO, "metal", 0.03)
    for s in (-1, 1):
        k.roca((s * 0.045, 0.005, 0.008), (0.012, 0.012, 0.005), "#2fa39a", "pulido", 0.03)
    return k


def piezas():
    return {f.__name__: f() for f in (adobe_huaca, adobe_wall_relief, looted_shaft_tomb, stirrup_vessel, gilded_nose_ornament)}
