"""Piezas para levantar ruinas low-poly en Blender.

Un Kit junta toda su geometría en una malla (con uno a tres materiales PBR) y otra de colisión
hecha solo de cajas. Z es arriba, 1 unidad = 1 metro y el origen queda en la base (0, 0, 0).
El color va por cara en el atributo "Col": cambia de tono al azar, se oscurece hacia el suelo y
las caras que miran arriba cogen musgo, nieve o arena según el bioma.
"""
import math
import random
import zlib
from contextlib import contextmanager

import bpy
from mathutils import Matrix, Vector

# nombre -> (rugosidad, metal)
MATERIALES = {
    "piedra": (0.92, 0.0), "madera": (0.85, 0.0), "metal": (0.38, 0.85), "pulido": (0.22, 0.0),
}


def _lineal(hexa):
    c = [int(hexa[i:i + 2], 16) / 255.0 for i in (1, 3, 5)]
    return [v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c]


class Kit:
    def __init__(self, nombre, cubierta="#4f6a35", cuanta=0.0):
        self.nombre = nombre
        self.rng = random.Random(zlib.crc32(nombre.encode()))
        self.cubierta, self.cuanta = _lineal(cubierta), cuanta
        self.verts, self.caras, self.colores, self.mats, self.zetas = [], [], [], [], []
        self.cverts, self.ccaras = [], []
        self._m = [Matrix.Identity(4)]

    # ----- sitio -----
    @contextmanager
    def en(self, x=0, y=0, z=0, giro=0, incl=(0, 0), escala=1.0):
        """Todo lo que se haga dentro queda movido, girado (grados) e inclinado."""
        self._m.append(self._m[-1] @ Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(giro), 4, "Z")
                       @ Matrix.Rotation(math.radians(incl[0]), 4, "X") @ Matrix.Rotation(math.radians(incl[1]), 4, "Y")
                       @ Matrix.Scale(escala, 4))
        yield self
        self._m.pop()

    def azar(self, a, b):
        return self.rng.uniform(a, b)

    # ----- base -----
    def _malla(self, verts, caras, color, mat="piedra", tono=0.12):
        base = len(self.verts)
        m = self._m[-1]
        vs = [m @ Vector(v) for v in verts]
        self.verts += vs
        c = _lineal(color)
        pieza = self.azar(1 - tono, 1 + tono)
        for f in caras:
            n = (vs[f[1]] - vs[f[0]]).cross(vs[f[-1]] - vs[f[0]])
            n = n.normalized() if n.length > 1e-9 else Vector((0, 0, 1))
            z = sum(vs[i].z for i in f) / len(f)
            luz = pieza * self.azar(0.96, 1.04)
            cc = [v * luz for v in c]
            if self.cuanta and n.z > 0.5 and mat in ("piedra", "madera") and z > 0.05:
                k = min(1.0, self.cuanta * self.azar(0.5, 1.5)) * n.z
                cc = [a * (1 - k) + b * k * luz for a, b in zip(cc, self.cubierta)]
            self.caras.append([base + i for i in f])
            self.colores.append(cc)
            self.zetas.append(z)
            self.mats.append(mat)

    def choque(self, centro, tam, rot=(0, 0, 0), punta=1.0):
        """Caja invisible de colisión. `punta` estrecha la parte de arriba, como en `caja`."""
        m = self._m[-1] @ Matrix.Translation(centro) @ self._rot(rot)
        b = len(self.cverts)
        self.cverts += [m @ Vector((x * tam[0] / 2 * (punta if z > 0 else 1), y * tam[1] / 2 * (punta if z > 0 else 1), z * tam[2] / 2)) for z in (-1, 1) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        self.ccaras += [[b + i for i in f] for f in _CAJA]

    @staticmethod
    def _rot(r):
        return (Matrix.Rotation(math.radians(r[2]), 4, "Z") @ Matrix.Rotation(math.radians(r[1]), 4, "Y") @ Matrix.Rotation(math.radians(r[0]), 4, "X"))

    # ----- formas -----
    def caja(self, centro, tam, color, mat="piedra", rot=(0, 0, 0), punta=1.0, tosco=0.04, choca=True, tono=0.12):
        """`punta` < 1 estrecha la parte de arriba. `tosco` descoloca las esquinas (en metros)."""
        r = self._rot(rot)
        vs = []
        for z in (-1, 1):
            k = punta if z > 0 else 1.0
            for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                p = Vector((x * tam[0] / 2 * k, y * tam[1] / 2 * k, z * tam[2] / 2))
                p += Vector((self.azar(-tosco, tosco), self.azar(-tosco, tosco), self.azar(-tosco, tosco) * 0.6))
                vs.append(Vector(centro) + r.to_3x3() @ p)
        self._malla(vs, _CAJA, color, mat, tono)
        if choca:
            self.choque(centro, tam, rot, punta)

    def palo(self, a, b, r0, color, r1=None, lados=6, mat="madera", choca=False, tono=0.12):
        """Poste, viga o columna entre dos puntos."""
        self.tubo([a, b], r0, color, r1, lados, mat, tono)
        if choca:
            a, b = Vector(a), Vector(b)
            d = b - a
            e = d.to_track_quat("Z", "Y").to_euler()
            self.choque((a + b) / 2, (r0 * 1.8, r0 * 1.8, d.length), [math.degrees(v) for v in e])

    def tubo(self, puntos, r0, color, r1=None, lados=5, mat="madera", tono=0.12):
        """Tubo que sigue una lista de puntos: costillas, raíces, sogas."""
        r1 = r0 if r1 is None else r1
        ps = [Vector(p) for p in puntos]
        vs, caras = [], []
        for i, p in enumerate(ps):
            d = (ps[min(i + 1, len(ps) - 1)] - ps[max(i - 1, 0)]).normalized()
            u = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.95 else Vector((1, 0, 0))).normalized()
            w = d.cross(u)
            r = r0 + (r1 - r0) * i / (len(ps) - 1)
            for k in range(lados):
                t = math.tau * k / lados
                vs.append(p + (u * math.cos(t) + w * math.sin(t)) * r * self.azar(0.92, 1.08))
        for i in range(len(ps) - 1):
            for k in range(lados):
                j = (k + 1) % lados
                caras.append([i * lados + k, i * lados + j, (i + 1) * lados + j, (i + 1) * lados + k])
        caras.append(list(range(lados))[::-1])
        caras.append([(len(ps) - 1) * lados + k for k in range(lados)])
        self._malla(vs, _hacia_fuera(vs, caras, lados), color, mat, tono)

    def torno(self, perfil, color, lados=10, mat="piedra", desde=0, hasta=360, choca=False, tono=0.06, tosco=0.0):
        """Gira un perfil [(radio, altura)...]: vasijas, plataformas redondas, conos."""
        entero = hasta - desde >= 360
        n = lados if entero else lados + 1
        vs = [Vector((r * math.cos(math.radians(desde + (hasta - desde) * k / lados)), r * math.sin(math.radians(desde + (hasta - desde) * k / lados)), z))
              + Vector([self.azar(-tosco, tosco) for _ in range(3)]) for r, z in perfil for k in range(n)]
        caras = []
        for i in range(len(perfil) - 1):
            for k in range(lados):
                j = (k + 1) % n
                f = [i * n + k, i * n + j, (i + 1) * n + j, (i + 1) * n + k]
                if perfil[i][0] < 1e-5:
                    f = [f[0], f[2], f[3]]
                elif perfil[i + 1][0] < 1e-5:
                    f = f[:3]
                caras.append(f)
        # Un perfil que vuelve a su radio inicial es un aro: no lleva tapas.
        aro = len(perfil) > 2 and abs(perfil[0][0] - perfil[-1][0]) < 1e-6
        if entero and not aro:
            if perfil[0][0] > 1e-5:
                caras.append(list(range(n))[::-1])
            if perfil[-1][0] > 1e-5:
                caras.append([(len(perfil) - 1) * n + k for k in range(n)])
        self._malla(vs, caras, color, mat, tono)
        if choca:
            b = len(self.cverts)
            self.cverts += [self._m[-1] @ v for v in vs]
            self.ccaras += [[b + i for i in f] for f in caras]

    def roca(self, centro, radios, color, mat="piedra", tosco=0.16, choca=False, sub=1):
        """Bulto irregular: peñas, túmulos, montones."""
        vs, fs = _esfera(sub)
        pts = [Vector(centro) + Vector((v.x * radios[0], v.y * radios[1], v.z * radios[2])) * self.azar(1 - tosco, 1 + tosco) for v in vs]
        self._malla(pts, fs, color, mat)
        if choca:
            self.choque(centro, [r * 1.5 for r in radios])

    def cristal(self, pie, alto, radio, color, incl=18):
        """Punta de hielo, sal u obsidiana."""
        g = self.azar(0, math.tau)
        k = math.sin(math.radians(self.azar(0, incl)))
        pie = Vector(pie)
        cima = pie + Vector((math.cos(g) * k, math.sin(g) * k, 1)) * alto
        medio = pie.lerp(cima, 0.72)
        self.tubo([pie - Vector((0, 0, 0.3)), medio, cima], radio, color, radio * 0.12, 5, "pulido")

    # ----- albañilería -----
    def muro(self, a, b, alto, grueso, color, bloque=(0.8, 0.4), roto=0.35, hondo=1.0, mat="piedra", huecos=(), choca=True):
        """Muro de bloques entre a y b (x, y). `roto` = parte que le falta arriba.
        `huecos` = [(desde, hasta, z0, z1)] en metros a lo largo del muro (puertas y ventanas)."""
        a, b = Vector((*a, 0)), Vector((*b, 0))
        d = b - a
        largo = d.length
        giro = math.degrees(math.atan2(d.y, d.x))
        filas = max(1, round((alto + hondo) / bloque[1]))
        fase = self.azar(0, 9)
        with self.en(a.x, a.y, 0, giro):
            tramo = []
            n = max(1, round(largo / bloque[0]))
            paso = largo / n
            for i in range(n + 1):
                t = i / max(n, 1)
                falta = roto * (0.5 + 0.5 * math.sin(t * 5.1 + fase)) + roto * self.azar(-0.15, 0.25)
                tramo.append(alto * (1 - min(max(falta, 0), 0.95)))
            for f in range(filas):
                z = -hondo + (f + 0.5) * (alto + hondo) / filas
                corre = 0.5 * (f % 2)
                for i in range(n + (1 if corre else 0)):
                    x0, x1 = max(0, (i - corre) * paso), min(largo, (i + 1 - corre) * paso)
                    xm = (x0 + x1) / 2
                    if x1 - x0 < 0.05 or z > tramo[min(int(xm / paso), n)]:
                        continue
                    if any(h[0] < xm < h[1] and h[2] < z < h[3] for h in huecos):
                        continue
                    self.caja((xm, 0, z), (x1 - x0 - 0.015, grueso * self.azar(0.93, 1.05), (alto + hondo) / filas - 0.01),
                              color, mat, tosco=0.025, choca=False)
            if choca:
                # Un choque por cada dos metros, respetando puertas y ventanas.
                cortes = sorted({0, largo, *[min(max(v, 0), largo) for h in huecos for v in h[:2]],
                                 *[i * largo / max(1, round(largo / 2)) for i in range(max(1, round(largo / 2)))]})
                for x0, x1 in zip(cortes, cortes[1:]):
                    xm = (x0 + x1) / 2
                    cima = tramo[min(int(xm / paso), n)]
                    if x1 - x0 < 0.05:
                        continue
                    trozos = [(-hondo, cima)]
                    for h in huecos:
                        if h[0] <= xm <= h[1]:
                            trozos = [(-hondo, min(h[2], cima)), (h[3], cima)]
                    for z0, z1 in trozos:
                        if z1 - z0 > 0.1:
                            self.choque((xm, 0, (z0 + z1) / 2), (x1 - x0, grueso, z1 - z0))

    def anillo(self, radio, alto, grueso, color, desde=0, hasta=360, tramos=14, **op):
        """Muro curvo hecho de tramos rectos."""
        ps = [math.radians(desde + (hasta - desde) * i / tramos) for i in range(tramos + 1)]
        for t0, t1 in zip(ps, ps[1:]):
            self.muro((radio * math.cos(t0), radio * math.sin(t0)), (radio * math.cos(t1), radio * math.sin(t1)), alto, grueso, color, **op)

    def cuerpos(self, niveles, ancho, fondo, alto, metido, color, hondo=1.2, punta=0.95, losa=None):
        """Pirámide escalonada. Devuelve la altura de la cima y su tamaño."""
        z = 0
        for i in range(niveles):
            w, f = ancho - 2 * metido * i, fondo - 2 * metido * i
            b = hondo if i == 0 else 0
            # Cada cuerpo se parte en bloques grandes, para que el borde se vea gastado.
            self.caja((0, 0, z + (alto - b) / 2), (w, f, alto + b), color, punta=punta if i else 1 - (1 - punta) * 0.8, tosco=0.08)
            if losa:
                self.caja((0, 0, z + alto + 0.04), (w * punta + 0.1, f * punta + 0.1, 0.14), losa, tosco=0.03, choca=False)
            for _ in range(int((w + f) * 0.5)):
                lado = self.rng.choice((0, 1, 2, 3))
                t = self.azar(-0.46, 0.46)
                x, y = ((t * w, -f / 2), (t * w, f / 2), (-w / 2, t * f), (w / 2, t * f))[lado]
                s = self.azar(0.3, 0.8)
                self.caja((x * 0.99, y * 0.99, z + self.azar(0.15, 0.8) * alto), (s, s, s * 0.6), color, tosco=0.05, choca=False)
            z += alto
        return z, ancho - 2 * metido * (niveles - 1), fondo - 2 * metido * (niveles - 1)

    def escalera(self, y0, y1, z1, ancho, color, peldanos=None, alfardas=True, hondo=0.6):
        """Sube desde (0, y0, 0) hasta (0, y1, z1). La colisión es una rampa, para subir sin saltar."""
        n = peldanos or max(3, round(z1 / 0.3))
        dy, dz = (y1 - y0) / n, z1 / n
        for i in range(n):
            if self.rng.random() < 0.06:
                continue
            self.caja((0, y0 + dy * (i + 0.5), dz * (i + 1) / 2 - hondo / 2), (ancho, abs(dy) * 1.02, dz * (i + 1) + hondo), color, tosco=0.02, choca=False)
        largo = math.hypot(y1 - y0, z1)
        ang = math.degrees(math.atan2(z1, y1 - y0))
        self.choque((0, (y0 + y1) / 2, z1 / 2 - 0.15), (ancho, largo + 0.3, 0.3), (ang, 0, 0))
        if alfardas:
            for s in (-1, 1):
                self.caja((s * (ancho / 2 + 0.25), (y0 + y1) / 2, z1 / 2 - 0.05), (0.5, largo, 0.5), color, rot=(ang, 0, 0), tosco=0.04)

    def escombro(self, radio, cuantos, tam, color, mat="piedra", dentro=0.0):
        for _ in range(cuantos):
            t, r = self.azar(0, math.tau), radio * math.sqrt(self.azar(dentro * dentro, 1))
            s = tam * self.azar(0.5, 1.3)
            self.caja((r * math.cos(t), r * math.sin(t), s * 0.2), (s, s * self.azar(0.6, 1), s * 0.6), color, mat,
                      (self.azar(-25, 25), self.azar(-25, 25), self.azar(0, 360)), tosco=0.04 * tam, choca=False)

    def postes(self, puntos, alto, r, color, roto=0.4, hondo=0.8, afilado=False, incl=6, choca=True):
        """Postes clavados en una lista de (x, y); cada uno partido a su manera."""
        for x, y in puntos:
            h = alto * (1 - self.azar(0, roto))
            dx, dy = (math.tan(math.radians(self.azar(-incl, incl))) * h for _ in range(2))
            self.palo((x, y, -hondo), (x + dx, y + dy, h), r * self.azar(0.85, 1.15), color, r * 0.85, choca=choca)
            if afilado or self.rng.random() < 0.5:
                self.tubo([(x + dx, y + dy, h - 0.02), (x + dx * 1.03, y + dy * 1.03, h + r * self.azar(1.5, 3))], r * 0.85, color, r * 0.1, 6)

    def greca(self, x0, x1, z, y, tam, color, sale=0.1):
        """Friso escalonado en relieve."""
        n = max(1, int((x1 - x0) / tam))
        paso = (x1 - x0) / n
        for i in range(n):
            for k, (dx, dz, w) in enumerate(((0.12, 0.0, 0.24), (0.36, 0.28, 0.24), (0.6, 0.56, 0.24), (0.84, 0.28, 0.24))):
                self.caja((x0 + (i + dx) * paso, y, z + dz * tam), (w * paso, sale, 0.28 * tam), color, tosco=0.01, choca=False, tono=0.05)

    def espiral(self, centro, radio, color, vueltas=2.5, r=0.03, mat="piedra"):
        """Petroglifo en el plano XZ."""
        n = int(vueltas * 9)
        self.tubo([(centro[0] + radio * i / n * math.cos(math.tau * vueltas * i / n), centro[1], centro[2] + radio * i / n * math.sin(math.tau * vueltas * i / n))
                   for i in range(1, n + 1)], r, color, r, 4, mat)

    # ----- salida -----
    def crear(self):
        """Crea los objetos en una colección propia y devuelve (objetos, radio, alto)."""
        col = bpy.data.collections.new(self.nombre)
        bpy.context.scene.collection.children.link(col)
        usados = sorted(set(self.mats))
        me = bpy.data.meshes.new(self.nombre)
        me.from_pydata(self.verts, [], self.caras)
        for m in usados:
            me.materials.append(_material(m))
        at = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        me.polygons.foreach_set("material_index", [usados.index(m) for m in self.mats])
        k = 0
        datos = []
        # Los edificios se oscurecen hacia el suelo; los objetos pequeños no.
        grande = max(v.z for v in self.verts) > 0.8
        for cara, c, z in zip(me.polygons, self.colores, self.zetas):
            s = 0.72 + 0.28 * min(max(z / 0.8, 0), 1) if grande else 1.0
            datos += [c[0] * s, c[1] * s, c[2] * s, 1.0] * len(cara.vertices)
        at.data.foreach_set("color", datos)
        me.color_attributes.active_color = at
        me.validate()
        ob = bpy.data.objects.new(self.nombre, me)
        col.objects.link(ob)
        obs = [ob]
        if self.ccaras:
            cm = bpy.data.meshes.new(self.nombre + "_choque")
            cm.from_pydata(self.cverts, [], self.ccaras)
            # Godot convierte "-colonly" en un StaticBody3D sin parte visible.
            co = bpy.data.objects.new(self.nombre + "_choque-colonly", cm)
            co.display_type = "WIRE"
            col.objects.link(co)
            obs.append(co)
        radio = max(math.hypot(v.x, v.y) for v in self.verts)
        return obs, radio, max(v.z for v in self.verts), sum(len(f) - 2 for f in self.caras)


_CAJA = [[0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]


def _hacia_fuera(vs, caras, lados):
    """El sentido de giro de un tubo depende de su dirección: se corrige mirando la primera cara."""
    f = caras[0]
    n = (vs[f[1]] - vs[f[0]]).cross(vs[f[-1]] - vs[f[0]])
    centro = sum((vs[i] for i in range(lados)), Vector()) / lados
    return [c[::-1] for c in caras] if n.dot(vs[f[0]] + vs[f[1]] - 2 * centro) < 0 else caras


_ESFERAS = {}


def _esfera(sub):
    if sub not in _ESFERAS:
        import bmesh
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=sub + 1, radius=1.0)
        bm.verts.ensure_lookup_table()
        _ESFERAS[sub] = ([v.co.copy() for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces])
        bm.free()
    return _ESFERAS[sub]


def _material(nombre):
    m = bpy.data.materials.get("Ruina_" + nombre)
    if m:
        return m
    m = bpy.data.materials.new("Ruina_" + nombre)
    if m.node_tree is None:
        m.use_nodes = True
    nt = m.node_tree
    p = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Roughness"].default_value, p.inputs["Metallic"].default_value = MATERIALES[nombre]
    a = nt.nodes.new("ShaderNodeVertexColor")
    a.layer_name = "Col"
    a.location = (-300, 200)
    nt.links.new(a.outputs["Color"], p.inputs["Base Color"])
    return m
