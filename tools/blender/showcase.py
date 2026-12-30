"""Lays out every model in assets/models, labelled, in one .blend for viewing.

    blender -b --factory-startup --python tools/blender/showcase.py

Writes tools/blender/modelos.blend. It only reads the GLBs: nothing here feeds the game.
"""
import json
import math
import os
import re
import textwrap

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
MODELS = os.path.join(HERE, "..", "..", "assets", "models")
DATA = os.path.join(HERE, "..", "..", "data")
PACKS = [
    # file, title, scale (map models are tiny in game units)
    ("map_set", "MAPA: UNIDADES E BASES", 7.0),
    ("workshop_tanks", "OFICINA: TANQUES", 1.0),
    ("workshop_aircraft", "OFICINA: AVIÕES", 1.0),
    ("workshop_helicopters", "OFICINA: HELICÓPTEROS", 1.0),
    ("workshop_ships", "OFICINA: NAVIOS", 1.0),
    ("hangar_bay", "HANGAR", 1.0),
]
ROW_WIDTH = 24.0
VARIANTS = {
    "prop": "hélice", "nose": "no nariz", "wing": "na asa", "chin": "no queixo", "door": "na porta", "pylon": "no cabide", "mast": "no mastro",
    "lower": "rotor inferior", "funnel": "chaminé", "stern": "popa", "aa": "antiaérea", "belt": "cinturão", "gun": "canhão", "mid": "meia-nau",
}
EXTRA_NAMES = {
    "tail_side": "Rotor de cauda, 2 pás", "tail_side4": "Rotor de cauda, 4 pás", "tail_fan": "Rotor de cauda carenado",
    "tail_pusher": "Hélice propulsora", "radar": "Radar de navio", "hangar_bay": "Hangar completo",
}
MAP_NAMES = {
    "tank": "Tanque", "fighter": "Caça", "warship": "Navio de guerra", "submarine": "Submarino", "airliner": "Avião de passageiros",
    "cargo_ship": "Cargueiro", "marker": "Marcador", "outpost": "Posto avançado", "airstrip": "Pista curta", "naval_post": "Posto naval",
    "helibase": "Heliporto", "radar": "Radar", "missile_base": "Base de mísseis", "air_command": "Comando aéreo", "depot": "Quartel",
    "airbase": "Base aérea", "shipyard": "Estaleiro",
}


def part_names():
    names = {}
    for f in ("tank_parts", "advanced_tank_parts", "aircraft_parts", "helicopter_parts", "ship_parts"):
        with open(os.path.join(DATA, f + ".json"), encoding="utf-8") as fh:
            names.update({p["id"]: p["name"] for p in json.load(fh)})
    return names


def group_key(pack, name):
    """Layers of one map model stay together; workshop parts are shown one by one."""
    if pack != "map_set":
        return name
    for end in ("_hull", "_turret", "_core", "_regional", "_tactical"):
        if name.endswith(end):
            return name[: -len(end)]
    return name


def label_for(pack, key, names):
    if pack == "map_set":
        base, _, era = key.partition("_e")
        return MAP_NAMES.get(base, base) + (" · era " + era if era else "")
    pid, _, variant = key.partition("__")
    name = names.get(pid) or EXTRA_NAMES.get(pid, pid)
    name = re.sub(r"\s*\(Era (\d)\)", r" · era \1", name)
    return name + (", " + VARIANTS.get(variant, variant) if variant else "")


def bounds(objs):
    pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
    return Vector([min(p[i] for p in pts) for i in range(3)]), Vector([max(p[i] for p in pts) for i in range(3)])


def text(col, body, at, size, mat, center=True):
    cu = bpy.data.curves.new(body[:40], "FONT")
    cu.body, cu.size = body, size
    cu.align_x = "CENTER" if center else "LEFT"
    cu.materials.append(mat)
    o = bpy.data.objects.new("Texto " + body[:40], cu)
    o.location = at
    col.objects.link(o)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    names = part_names()
    ink = bpy.data.materials.new("Texto")
    ink.diffuse_color = (.02, .02, .02, 1)
    ink.use_nodes = True
    next(n for n in ink.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (.02, .02, .02, 1)
    y, total = 0.0, 0
    for pack, title, scale in PACKS:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, pack + ".glb"))
        objs = [o for o in bpy.data.objects if o not in before]
        col = bpy.data.collections.new(title)
        bpy.context.scene.collection.children.link(col)
        groups = {}
        for o in objs:
            for c in list(o.users_collection):
                c.objects.unlink(o)
            if o.type != "MESH" or o.name.endswith("__lo"):
                bpy.data.objects.remove(o)
                continue
            col.objects.link(o)
            o.scale = o.scale * scale
            groups.setdefault(group_key(pack, o.name), []).append(o)
        bpy.context.view_layer.update()
        boxes = {k: bounds(g) for k, g in groups.items()}
        if pack == "hangar_bay":
            y -= 14.0  # its sky backdrop is tall and would cover the rows above
        text(col, title, (0, y, 0), 1.0, ink, False)
        y -= .8
        # Biggest first, packed in rows, so small parts do not float in empty cells
        x, row_h = 0.0, 0.0
        order = sorted(groups, key=lambda k: -round(max((boxes[k][1] - boxes[k][0]).x, (boxes[k][1] - boxes[k][0]).y), 1))
        for k in order:
            lo, hi = boxes[k]
            size = hi - lo
            w = max(size.x, 1.25) + .35
            if x > 0 and x + w > ROW_WIDTH:
                x, y, row_h = 0.0, y - row_h, 0.0
            lines = textwrap.wrap(label_for(pack, k, names), max(14, int(w / .085)))
            cx = x + w / 2
            move = Vector((cx - (lo.x + hi.x) / 2, y - size.y / 2 - (lo.y + hi.y) / 2, -lo.z))
            for o in groups[k]:
                o.location += move
            text(col, "\n".join(lines), (cx, y - size.y - .22, 0), .15, ink)
            x += w
            row_h = max(row_h, size.y + .55 + .16 * len(lines))
            total += 1
        y -= row_h + 2.0

    sun = bpy.data.objects.new("Sol", bpy.data.lights.new("Sol", "SUN"))
    sun.data.energy = 1.5
    sun.rotation_euler = (math.radians(45), 0, math.radians(35))
    bpy.context.scene.collection.objects.link(sun)
    out = os.path.join(HERE, "modelos.blend")
    bpy.ops.wm.save_as_mainfile(filepath=out, compress=True)
    print("SHOWCASE models=%d objects=%d" % (total, len(bpy.data.objects)))


main()
