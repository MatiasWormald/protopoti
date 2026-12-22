"""Bosque de Niebla: terrazas colgadas, tumba sellada con grecas y juego de pelota."""
import math
from ruin_kit import Kit

CANTERA, CLARA, ROJO, ORO = "#8d8a76", "#a8a48c", "#8a3a2a", "#e0b040"
MUSGO = dict(cubierta="#46683a", cuanta=0.65)


def hanging_terrace():
    k = Kit("hanging_terrace", **MUSGO)
    # Por dónde cruza cada muro su escalera.
    pasos = [(8.35, 10.05, 0.05, 9), (2.95, 4.65, 1.05, 9), (6.55, 8.25, 2.2, 9)]
    for i in range(3):
        y = -4 + i * 3.4
        k.muro((-7 + i * 0.8, y), (7 - i * 1.4, y), 1.15 * (i + 1), 0.7, CANTERA, (0.95, 0.42), 0.18 if i < 2 else 0.35, huecos=[pasos[i]])
        k.caja((-0.3, y + 1.9, 0.575 * (i + 1) - 0.65), (13.2 - i * 2.2, 3.3, 1.15 * (i + 1) + 1.1), "#5a5236", tosco=0.06)
    with k.en(2.2, 0, 0):
        k.escalera(-6.6, -3.6, 1.1, 1.5, CLARA)
    with k.en(-2.4, 0, 1.1):
        k.escalera(-2.6, -0.4, 1.15, 1.5, CLARA, alfardas=False)
    with k.en(2.0, 0, 2.25):
        k.escalera(0.7, 2.9, 1.15, 1.5, CLARA, alfardas=False)
    with k.en(-1.5, 4.6, 3.35):
        for a, b in (((-2, 1.2), (2, 1.2)), ((-2, -1), (-2, 1.2)), ((2, -1), (2, 1.2))):
            k.muro(a, b, 1.5, 0.45, CANTERA, (0.7, 0.35), 0.6, 0.2)
    return k


def sealed_rock_tomb():
    k = Kit("sealed_rock_tomb", **MUSGO)
    for x, y, r, h in ((-4.2, 2.6, 2.7, 3.4), (4.2, 2.8, 2.8, 3.0), (0, 4.2, 4.2, 4.2)):
        k.roca((x, y, h * 0.35), (r, r * 0.85, h), "#6b675a", choca=True, tosco=0.12)
    k.caja((0, 0.9, 1.7), (6.4, 1.8, 4.4), CANTERA, tosco=0.05)
    k.caja((0, -0.05, 1.15), (1.5, 0.3, 2.5), CLARA, tosco=0.02)
    for s in (-1, 1):
        k.caja((s * 1.0, -0.12, 1.2), (0.42, 0.4, 2.6), CLARA)
        k.caja((s * 2.5, -0.1, 0.3), (1.6, 0.4, 0.5), CLARA)
    k.caja((0, -0.16, 2.7), (3.0, 0.5, 0.42), CLARA)
    k.greca(-3.0, 3.0, 3.1, -0.08, 0.75, ROJO, 0.16)
    k.caja((0, -0.1, 3.95), (6.8, 0.7, 0.26), CLARA)
    for s in (-1, 1):
        k.greca(s * 2.45 - 0.75, s * 2.45 + 0.75, 1.1, -0.06, 0.75, ROJO, 0.14)
    for i in range(3):
        k.caja((0, -0.7 - i * 0.5, 0.15 - i * 0.1), (3.2 + i * 0.5, 0.5, 0.4), CANTERA, choca=False)
    # Las raíces llevan siglos abriendo la fachada.
    for x in (-2.6, 1.9):
        k.tubo([(x, 1.2, 4.1), (x + 0.2, -0.15, 3.6), (x - 0.25, -0.3, 2.0), (x + 0.3, -0.5, 0.3), (x + 0.9, -1.4, -0.1)], 0.2, "#5e5040", 0.06)
    return k


def ballcourt_ruin():
    k = Kit("ballcourt_ruin", **MUSGO)
    for s in (-1, 1):
        for i in range(4):
            k.caja((0, s * (3.3 + i * 0.62), 0.28 + i * 0.275 - 0.5), (18 - i * 0.5, 0.66, 0.56 + i * 0.55 + 1.0), CANTERA, tosco=0.05)
        k.caja((0, s * 6.6, 0.9), (17, 2.2, 3.8), CANTERA, tosco=0.1)
        k.caja((0, s * 3.2, 1.4), (0.5, 0.5, 1.5), CLARA)
        for e in (-1, 1):
            k.muro((e * 9.4, s * 3.4), (e * 12.6, s * 3.4), 1.0, 0.7, CANTERA, (0.95, 0.42), 0.5)
            k.muro((e * 12.6, 0), (e * 12.6, s * 7), 1.0, 0.7, CANTERA, (0.95, 0.42), 0.5)
    with k.en(0, 0, 0.02):
        k.torno([(0.5, -0.2), (0.48, 0.08)], CLARA, 10)
    with k.en(2.4, 5.6, 2.75):
        for a, b in (((-2, -0.6), (2, -0.6)), ((-2, -0.6), (-2, 1.2)), ((2, -0.6), (2, 1.2))):
            k.muro(a, b, 1.3, 0.4, CLARA, (0.7, 0.35), 0.6, 0.1)
    k.escombro(10, 18, 0.55, CANTERA)
    return k


def folded_codex():
    k = Kit("folded_codex")
    n = 7
    for i in range(n):
        s = 1 if i % 2 else -1
        k.caja((-0.15 + i * 0.05, 0, 0.07), (0.058, 0.11, 0.004), "#e8dab4", "madera", (0, s * 32, 0), tosco=0.001, choca=False)
        for j in range(3):
            k.caja((-0.15 + i * 0.05, -0.034 + j * 0.034, 0.0735), (0.03, 0.02, 0.004), k.rng.choice((ROJO, "#2f6a74", "#d89a38", "#26221f")), "madera", (0, s * 32, 0), tosco=0.001, choca=False)
    k.caja((0, 0, 0.045), (0.36, 0.14, 0.01), "#6a4a30", "madera", tosco=0.002, choca=False)
    return k


def gold_filigree_pendant():
    k = Kit("gold_filigree_pendant")
    with k.en(0, 0, 0.12, incl=(90, 0)):
        k.torno([(0.03, 0), (0.055, 0), (0.055, 0.008), (0.03, 0.008)], ORO, 16, "metal")
        for i in range(16):
            a = math.tau * i / 16
            k.roca((0.062 * math.cos(a), 0.062 * math.sin(a), 0.004), (0.006, 0.006, 0.006), ORO, "metal", 0.02)
    k.roca((0, 0, 0.12), (0.022, 0.012, 0.026), "#2fa39a", "pulido", 0.03)
    for i in range(4):
        x = -0.036 + i * 0.024
        k.tubo([(x, 0, 0.065), (x, 0, 0.035)], 0.003, ORO, lados=4, mat="metal")
        k.torno([(0.004, 0.015), (0.011, 0.02), (0.006, 0.036)], ORO, 6, "metal") if i < 0 else k.roca((x, 0, 0.026), (0.009, 0.009, 0.012), ORO, "metal", 0.03)
    return k


def piezas():
    return {f.__name__: f() for f in (hanging_terrace, sealed_rock_tomb, ballcourt_ruin, folded_codex, gold_filigree_pendant)}
