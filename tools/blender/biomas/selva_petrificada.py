"""Selva Petrificada: templos presos de raíces de piedra, con vetas de turquesa y obsidiana."""
import math
from ruin_kit import Kit
from biomas.selva_karstica import piramide, templete
from biomas.canones_rojos import B

FOSIL, PIEDRA, TURQUESA, OBSIDIANA, ARENISCA = "#8f7a76", "#9a8a80", "#2fa8a4", "#1a1520", "#b08468"
POLVO = dict(cubierta="#a8968c", cuanta=0.25)


def raiz_fosil(k, puntos, r):
    k.tubo(puntos, r, FOSIL, r * 0.35, 7, "piedra")
    # Veta que recorre la raíz.
    k.tubo([(x, y, z + r * 0.75) for x, y, z in puntos[:-1]], r * 0.3, TURQUESA, r * 0.15, 4, "pulido")


def fossil_root_temple():
    k = Kit("fossil_root_temple", **POLVO)
    z, w, f = piramide(k, 4, 15, 1.5, 1.4, PIEDRA, ARENISCA)
    with k.en(0, 0.6, z):
        templete(k, 4.2, 3.0, 2.3, PIEDRA)
    # Tronco colosal partido que creció sobre el templo.
    with k.en(0, 1.0, z + 2.0):
        k.torno([(1.7, 0), (1.35, 1.6), (1.2, 3.4), (1.35, 4.6)], FOSIL, 11, tosco=0.14, choca=True)
        for _ in range(9):
            a = k.azar(0, math.tau)
            k.cristal((math.cos(a), math.sin(a), 4.4), k.azar(0.5, 1.5), 0.25, k.rng.choice((FOSIL, TURQUESA, FOSIL)), 25)
    for g in (15, 65, 120, 165, 205, 238, 302, 335):
        a = math.radians(g)
        c, s = math.cos(a), math.sin(a)
        raiz_fosil(k, [(c * 1.2, 1 + s * 1.2, z + 2.6), (c * 3.0, 1 + s * 2.8, z + 1.0), (c * 4.6, s * 4.6, z - 1.2), (c * 6.6, s * 6.6, 2.2), (c * 8.6, s * 8.6, 0.6), (c * 10.4, s * 10.2, -0.4)], 0.5)
    return k


def hanging_kiva():
    k = Kit("hanging_kiva", **POLVO)
    for i, (r, h) in enumerate(((5.6, 1.5), (4.9, 1.5))):
        with k.en(k.azar(-0.2, 0.2), 0, i * 1.5):
            k.torno([(r, -1.2 if i == 0 else 0), (r * 0.95, h)], "#a06a52" if i else "#8f5a48", 12, tosco=0.22, choca=True)
    with k.en(0, 0, 3.0):
        k.anillo(3.6, 1.9, 0.55, ARENISCA, -66, 246, 14, bloque=B, roto=0.3, hondo=0.2)
        k.anillo(2.9, 0.45, 0.6, PIEDRA, -60, 240, 12, bloque=B, roto=0.1, hondo=0.1)
        k.caja((0, 0.2, 0.25), (1.0, 0.9, 0.5), PIEDRA)
        k.roca((0, 0.2, 0.55), (0.35, 0.3, 0.15), TURQUESA, "pulido")
    k.escalera(-10.2, -5.2, 3.18, 2.0, ARENISCA, alfardas=False)
    # Rellano: salva el borde irregular de la roca.
    k.caja((0, -4.5, 2.98), (2.2, 1.36, 0.26), ARENISCA, tosco=0.0)
    for g in (30, 100, 170, 215):
        a = math.radians(g)
        c, s = math.cos(a), math.sin(a)
        raiz_fosil(k, [(c * 3.4, s * 3.4, 5.0), (c * 4.6, s * 4.6, 3.4), (c * 5.8, s * 5.8, 1.4), (c * 7.4, s * 7.4, -0.3)], 0.32)
    for _ in range(10):
        a = k.azar(0.4, 2.9)
        k.cristal((6.2 * math.cos(a), 6.2 * math.sin(a), 0), k.azar(0.6, 1.8), 0.25, k.rng.choice((OBSIDIANA, TURQUESA)), 35)
    return k


def petrified_seed():
    k = Kit("petrified_seed")
    k.torno([(0.0, 0), (0.05, 0.025), (0.07, 0.08), (0.05, 0.14), (0.0, 0.18)], FOSIL, 10, "piedra", tosco=0.002)
    for i in range(5):
        a = math.tau * i / 5
        k.tubo([(0.052 * math.cos(a), 0.052 * math.sin(a), 0.028), (0.072 * math.cos(a + 0.15), 0.072 * math.sin(a + 0.15), 0.08), (0.05 * math.cos(a + 0.3), 0.05 * math.sin(a + 0.3), 0.14)], 0.006, TURQUESA, 0.003, 4, "pulido")
    k.tubo([(0, 0, 0.17), (0.01, 0, 0.21), (0.035, 0, 0.235)], 0.009, TURQUESA, 0.003, 5, "pulido")
    return k


def piezas():
    return {f.__name__: f() for f in (fossil_root_temple, hanging_kiva, petrified_seed)}
