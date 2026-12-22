"""Genera y exporta los kits de ruinas y vestigios de cada bioma.

  blender -b --factory-startup --python tools/blender/build_ruins.py               todos
  blender -b --factory-startup --python tools/blender/build_ruins.py -- selva_karstica tundra_artica

Cada pieza sale en assets/blender_exports/<bioma>/<pieza>.glb. Los .blend editables van a la
carpeta modelos_fuente/ruinas/ (fuera del proyecto), con una colección por pieza.
Si retocas una pieza a mano, expórtala tú: este script la volvería a crear desde cero.
"""
import importlib
import json
import os
import sys

import bpy

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
PROYECTO = os.path.dirname(os.path.dirname(AQUI))
SALIDA = os.path.join(PROYECTO, "assets", "blender_exports")
FUENTES = os.path.join(os.path.dirname(PROYECTO), "modelos_fuente", "ruinas")

# Dónde se apoya el vestigio de cada ruina (x, y, z en Blender). Si no está, en el centro.
ALTARES = {
    "whalebone_house": (0, 0.4, 0.1), "meat_rack": (0.9, -1.9, 0), "umiak_frame": (0, -1.9, 0),
    "windbreak_hut": (0.3, 0.8, 0), "hain_lodge_frame": (1.6, 0, 0), "peat_cache": (0, -1.2, 0),
    "plank_house_frame": (0, 0, 0.1), "fallen_totem": (-1.6, -1.2, 0), "canoe_landing": (3.6, 0, 0),
    "longhouse_foundation": (-2.4, 0, 0.08), "corn_storage_pit": (0, -2.4, 0), "ruka_frame": (1.8, 0, 0),
    "palin_field": (0, 1.5, 0), "carved_chemamull": (0, -1.1, 0), "platform_mound": (1.4, 0.8, 5.0),
    "sunken_palisade": (0, 1.6, 0), "woodhenge_post": (2.6, 0, 0), "cliff_dwelling_block": (-1.0, -2.0, 0.3),
    "great_kiva": (0, -1.3, 0.04), "chaco_great_house": (0.4, 0.8, 0), "adobe_huaca": (0, 0, 6.8),
    "adobe_wall_relief": (0, -1.5, 0), "looted_shaft_tomb": (0, 0, 0.06), "yacata_platform": (0, -4.2, 5.7),
    "obsidian_workshop": (-0.3, -0.4, 0), "petroglyph_wall": (0, -1.9, 0), "hanging_terrace": (2.4, 4.4, 3.35),
    "sealed_rock_tomb": (0, -2.4, 0), "ballcourt_ruin": (0, 0, 0.1), "qullqa_storehouse": (0.2, 0, 0.05),
    "paved_road_segment": (0, 0, 0.12), "fitted_stone_wall": (1.5, 0, 0), "limestone_pyramid": (0, -2.3, 8.1),
    "cenote_shrine": (0, -3.8, 0), "collapsed_maloca": (-4, -1.6, 0), "river_palisade": (0, 1.0, 0),
    "shell_midden": (3.0, -4.6, 0), "carbet_frame": (0, -1.3, 0), "petroglyph_cave": (0, 1.4, 0),
    "canoe_shed": (-2.4, -3.2, 0), "drowned_shaft_tomb": (0, 0, 0.2), "basalt_column_row": (-2, 1.3, 0),
    "stilt_platform": (-1, 0, 2.1), "ice_locked_yacata": (0, -4.2, 4.75), "charred_whalebone_hall": (-2.5, 0, 0.08),
    "crystallized_huaca": (0, 0, 6.4), "submerged_plaza": (0, -1.6, 0.05), "fossil_root_temple": (0, -2.1, 6.05),
    "hanging_kiva": (0, -1.3, 3.0),
}

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
todos = sorted(f[:-3] for f in os.listdir(os.path.join(AQUI, "biomas")) if f.endswith(".py") and f != "__init__.py")
ruta_medidas = os.path.join(SALIDA, "kits.json")
medidas = json.load(open(ruta_medidas, encoding="utf8")) if os.path.exists(ruta_medidas) else {}

with open(os.path.join(PROYECTO, "biomes", "biomes_config.json"), encoding="utf8") as f:
    _biomas = json.load(f)["biomes"]
previstos = {b["id"]: b["ruin_kits"] + b["vestige_kits"] for b in _biomas}
vestigios = {b["id"]: b["vestige_kits"] for b in _biomas}

os.makedirs(FUENTES, exist_ok=True)
fallos = 0
for bioma in args or todos:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    piezas = importlib.import_module("biomas." + bioma).piezas()
    if set(piezas) != set(previstos[bioma]):
        print("AVISO", bioma, "no coincide con el JSON:", set(piezas) ^ set(previstos[bioma]))
        fallos += 1
    destino = os.path.join(SALIDA, bioma)
    os.makedirs(destino, exist_ok=True)
    medidas[bioma] = {}
    for i, (nombre, kit) in enumerate(piezas.items()):
        obs, radio, alto, tris = kit.crear()
        bpy.ops.object.select_all(action="DESELECT")
        for o in obs:
            o.select_set(True)
        bpy.ops.export_scene.gltf(
            filepath=os.path.join(destino, nombre + ".glb"), export_format="GLB", use_selection=True, export_yup=True,
            export_apply=True, export_animations=False, export_vertex_color="MATERIAL", export_texcoords=False)
        medidas[bioma][nombre] = {"radio": round(radio, 2), "alto": round(alto, 2)}
        if nombre not in vestigios[bioma]:
            x, y, z = ALTARES.get(nombre, (0, 0, 0))
            # En Godot la altura es Y y el frente de Blender (-Y) queda en +Z.
            medidas[bioma][nombre]["altar"] = [x, z, -y]
        print("PIEZA %-24s %-26s %5d tris  radio %.1f  alto %.1f" % (bioma, nombre, tris, radio, alto))
        # En el .blend, una al lado de otra para verlas todas.
        for o in obs:
            o.location.x = i * 34
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(FUENTES, bioma + ".blend"), compress=True)
with open(ruta_medidas, "w", encoding="utf8", newline="\n") as f:
    json.dump(medidas, f, indent="\t", sort_keys=True)
print("FIN avisos:", fallos)
