"""El meteorito hueco del cráter inicial: una cáscara de roca quemada, abierta, con vetas doradas.

Uso: blender -b --factory-startup --python build_meteorito.py
La abertura mira a +Z en Godot. Origen en el centro de la roca.
"""
import os

import bpy
from mathutils import Vector, noise

SALIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/blender_exports/meteorito.glb")
RADIO = 1.9
GROSOR = 0.3
ABERTURA = Vector((0.1, -1.0, 0.45)).normalized()


def material(nombre, color, rugosidad, brillo=0.0):
    m = bpy.data.materials.new(nombre)
    n = next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED")
    n.inputs["Base Color"].default_value = (*color, 1)
    n.inputs["Roughness"].default_value = rugosidad
    if brillo:
        n.inputs["Emission Color"].default_value = (*color, 1)
        n.inputs["Emission Strength"].default_value = brillo
    return m


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=5, radius=1)
base = bpy.context.object
puntos = [v.co.normalized() for v in base.data.vertices]
caras = [tuple(p.vertices) for p in base.data.polygons]
bpy.data.objects.remove(base)


def fuera(p):
    return p * RADIO * (1 + noise.noise(p * 1.3) * 0.22 + noise.noise(p * 3.1 + Vector((7, 0, 0))) * 0.12)


def dentro(p):
    return p * (fuera(p).length - GROSOR - 0.12 * noise.noise(p * 4))


def abierta(c):
    m = sum((puntos[i] for i in c), Vector()) / 3
    return m.dot(ABERTURA) > 0.42 + noise.noise(m * 3.7) * 0.4


quedan = [c for c in caras if not abierta(c)]
n = len(puntos)
verts = [fuera(p) for p in puntos] + [dentro(p) for p in puntos]
polis, mats = [], []
for c in quedan:
    polis.append(c)
    mats.append(0)
    polis.append((c[2] + n, c[1] + n, c[0] + n))
    mats.append(1)
# Vetas: una cinta fina, solo por dentro, por donde el ruido cruza el cero.
for c in quedan:
    v = [noise.noise(puntos[i] * 1.7 + Vector((3, 1, 5))) for i in c]
    corte = []
    for k in range(3):
        a, b = v[k], v[(k + 1) % 3]
        if (a < 0) != (b < 0):
            corte.append(verts[c[k] + n].lerp(verts[c[(k + 1) % 3] + n], a / (a - b)))
    if len(corte) != 2:
        continue
    p, q = corte
    hacia_dentro = -(p + q).normalized()
    lado = hacia_dentro.cross(q - p).normalized()
    ancho = [0.028 + 0.02 * noise.noise(x * 2.5) for x in (p, q)]
    base = len(verts)
    verts += [x + hacia_dentro * 0.012 + lado * s for x, s in ((p, -ancho[0]), (q, -ancho[1]), (q, ancho[1]), (p, ancho[0]))]
    polis.append((base, base + 1, base + 2, base + 3))
    mats.append(2)
# Canto de la rotura.
sentidos = {(c[k], c[(k + 1) % 3]) for c in quedan for k in range(3)}
for a, b in sentidos:
    if (b, a) not in sentidos:
        polis.append((b, a, a + n, b + n))
        mats.append(0)
malla = bpy.data.meshes.new("Meteorito")
malla.from_pydata(verts, [], polis)
for m in (material("Roca", (0.030, 0.026, 0.026), 0.95), material("Interior", (0.075, 0.06, 0.055), 0.55),
          material("Veta", (1.0, 0.55, 0.12), 0.35, 1.6)):
    malla.materials.append(m)
malla.polygons.foreach_set("material_index", mats)
ob = bpy.data.objects.new("Meteorito", malla)
bpy.context.collection.objects.link(ob)
bpy.context.view_layer.objects.active = ob
ob.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.delete_loose()
bpy.ops.object.mode_set(mode="OBJECT")
bpy.ops.export_scene.gltf(filepath=SALIDA, export_format="GLB", use_selection=True, export_apply=True, export_animations=False)
print("METEORITO", len(malla.polygons), "caras")
