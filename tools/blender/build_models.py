"""Rebuilds every GLB in assets/models from code.

    blender -b --factory-startup --python tools/blender/build_models.py

Pass `-- --blend` to also save an editable .blend next to this script.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True

import bpy  # noqa: E402
import bases as B  # noqa: E402
import helicopters as H  # noqa: E402
import ships as S  # noqa: E402
import vehicles as V  # noqa: E402
from lowpoly_kit import Kit, export, reset, shade  # noqa: E402

OUT = os.path.join(HERE, "..", "..", "assets", "models")
DATA = os.path.join(HERE, "..", "..", "data")


def ids(*files):
    out = {}
    for f in files:
        with open(os.path.join(DATA, f), encoding="utf-8") as fh:
            for p in json.load(fh):
                out.setdefault(p["slot"], []).append(p["id"])
    return out


def part(name, fn, *args, ao=.35, ground=None, strength=.6):
    k = Kit()
    r = fn(k, *args)
    if k.faces:
        k.bake(name, ao, strength, ground)
    return r


def finish(name):
    if "--blend" in sys.argv:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, name + ".blend"))
    export(os.path.join(OUT, name + ".glb"))
    tris = sum(len(p.vertices) - 2 for o in bpy.data.objects for p in o.data.polygons)
    print("MODEL %-20s objects=%d tris=%d" % (name, len(bpy.data.objects), tris))
    reset()


def main():
    os.makedirs(OUT, exist_ok=True)
    mounts = {}
    reset()

    p = ids("tank_parts.json", "advanced_tank_parts.json")
    for i in p["chassis"]:
        mounts[i] = part(i, V.chassis, i, ground=0.0)
    for i in p["engine"]:
        part(i, V.engine_deck, i)
    for i in p["armor"]:
        part(i, V.armor_kit, i)
    for i in p["armament"]:
        part(i, V.turret, i, "@1.04")
    finish("workshop_tanks")

    p = ids("aircraft_parts.json")
    for i in p["airframe"]:
        mounts[i] = part(i, V.airframe, i, ground=0.0)
    for i in p["engine"]:
        if i in V.PROP_ENGINES:
            blades, r, _ = V.PROP_ENGINES[i]
            part(i + "__prop", V.propeller, blades, r)
            part(i + "__nose", V.nacelle, i, False)
            part(i + "__wing", V.nacelle, i, True)
        else:
            part(i, V.nozzle, i)
    for i in p["avionics"]:
        part(i, V.avionics, i)
    for i in p["payload"]:
        part(i, V.store, i)
    finish("workshop_aircraft")

    p = ids("helicopter_parts.json")
    for i in p["fuselage"]:
        mounts[i] = part(i, H.fuselage, i, ground=0.0)
    for i in p["rotor"]:
        part(i, H.rotor, i, ao=0)
    part("hr_e3_coaxial_rigid__lower", H.rotor, "hr_e3_coaxial_rigid", True, ao=0)
    for i in p["engine"]:
        part(i, H.engine, i, ao=.15)
    for i in p["mission"]:
        for where, fn in (("chin", H.mission_chin), ("door", H.mission_door), ("pylon", H.mission_pylon), ("mast", H.mission_mast)):
            part(i + "__" + where, fn, i, ao=.12)
    for name, blades in (("side", 2), ("side4", 4), ("fan", 8), ("pusher", 6)):
        part("tail_" + name, H.tail_rotor, name.rstrip("4"), blades, ao=0)
    finish("workshop_helicopters")

    p = ids("ship_parts.json")
    for i in p["hull"]:
        mounts[i] = part(i, S.warship, i, ao=.25)
    for i in p["propulsion"]:
        part(i + "__funnel", S.funnel, i, ao=.15)
        part(i + "__stern", S.stern_drive, i, ao=.15)
    for i in p["armor"]:
        part(i + "__aa", S.aa_mount, i, ao=.1)
        part(i + "__belt", S.belt, i)
    for i in p["weapons"]:
        part(i + "__gun", S.gun_mount, i, ao=.12)
        part(i + "__mid", S.weapon_mid, i, ao=.1)
    part("radar", S.radar, ao=.1)
    finish("workshop_ships")

    part("hangar_bay", B.hangar_bay, ao=1.1, strength=.55)
    finish("hangar_bay")

    # Map set. Same shapes, scaled to map units; __lo variants serve the light graphics tiers.
    tanks = {1: ("ch_medium_welded", "wpn_75mm_field", "#7C8460"), 2: ("ch_mbt_composite", "wpn_120mm_smoothbore", "#B8A47C"), 3: ("ch_e3_modular_stealth", "wpn_e3_130mm_etc", "#94A2A9")}
    planes = {1: ("af_aluminum_fighter", "aeng_piston_prop"), 2: ("af_e2_swing_wing", "aeng_afterburner_jet"), 3: ("af_e3_stealth_5gen", "aeng_vector_turbofan")}
    warships = {1: ("sh_e1_destroyer_fast", "sprop_geared_turbine", "swpn_dual_120mm"), 2: ("sh_destroyer_missile", "sprop_e2_cogag_turbine", "swpn_e2_asw_torpedo"), 3: ("sh_e3_aegis_destroyer", "sprop_hybrid_electric", "swpn_e3_dual_railgun")}
    for suffix, d in (("", True), ("__lo", False)):
        for era in (1, 2, 3):
            ch, gun, col = tanks[era]
            q = .125
            k = Kit().at(0, 0, 0, q)
            m = V.chassis(k, ch, d, col)
            tz = m["turret"][2]
            # The turret pivots on the origin, so the hull is shifted instead
            k.verts = [v - k.off.__class__((0, 0, tz * q)) for v in k.verts]
            k.at(0, m["h"] * q, (m["deck"][2] - tz) * q, q * m["w"] / 1.1)
            V.engine_deck(k, ("eng_radial_air", "eng_gas_turbine", "eng_hybrid_stealth")[era - 1])
            k.bake("tank_e%d_hull%s" % (era, suffix), .05, .6, 0.0)
            k = Kit().at(0, m["h"] * q, 0, q)
            V.turret(k, gun, shade(col, 1.16), d)
            k.bake("tank_e%d_turret%s" % (era, suffix), .05)

            af, en = planes[era]
            q = .145
            k = Kit().at(0, 0, 0, q)
            m = V.airframe(k, af, d, False, 0.0)
            pts = [m["nose"]] if en in V.PROP_ENGINES else m["tails"]
            for x, y, z in pts:
                k.at(x * q, y * q, z * q, q)
                if en in V.PROP_ENGINES:
                    V.nacelle(k, en, False)
                    V.propeller(k, 3, .30)
                else:
                    V.nozzle(k, en)
            if era > 1:
                for x, y, z in m["pylons"][:2]:
                    k.at(x * q, y * q, z * q, q)
                    V.store(k, "apay_ir_missiles")
            k.bake("fighter_e%d%s" % (era, suffix), .05, .45)

            sh, fu, we = warships[era]
            q = .125
            k = Kit().at(0, -.05 * q, 0, q)
            m = S.warship(k, sh, d)
            for x, y, z in m["funnels"]:
                k.at(x * q, (y - .05) * q, z * q, q)
                S.funnel(k, fu)
            for x, y, z, r in m["guns"]:
                k.at(x * q, (y - .05) * q, z * q, q, 180 * r)
                S.gun_mount(k, we)
            k.bake("warship_e%d%s" % (era, suffix), .04, .5)
        k = Kit().at(0, -.05 * .125, 0, .125)
        S.warship(k, "sh_e2_sub_hunter", d)
        k.bake("submarine" + suffix, .04, .5)
        k = Kit().at(0, 0, 0, .165)
        V.airliner(k, d, 0.0)
        k.bake("airliner" + suffix, .05, .45)
        k = Kit().at(0, 0, 0, .17)
        cargo_ship(k, d)
        k.bake("cargo_ship" + suffix, .04, .5)
        for name, fn in B.INSTALLATIONS.items():
            for layer, kit in zip(("core", "regional", "tactical"), fn(d)):
                kit.bake("%s_%s%s" % (name, layer, suffix), .05 if layer != "regional" else 0.0, .55)
    k = Kit()
    B.marker(k)
    k.bake("marker", .1, .5)
    finish("map_set")

    with open(os.path.join(OUT, "mounts.json"), "w", encoding="utf-8", newline="\n") as fh:
        json.dump(mounts, fh, indent=1, sort_keys=True)
        fh.write("\n")


def cargo_ship(k, d):
    """Merchant ship, 1.7 long, waterline at y=0."""
    k.hull([(-.85, .02, .05, 0, .13), (-.66, .12, .16, 0, .11), (.72, .17, .17, 0, .10), (.85, .12, .15, 0, .11)], "#2F4A5C")
    k.hull([(-.83, .018, .045, .10, .115), (-.66, .11, .15, .10, .114), (.72, .16, .16, .09, .104), (.84, .11, .14, .09, .114)], "#A8503A")
    cols = ("#B9402F", "#3C78A8", "#C79A52", "#5D7F55", "#D9DEDF")
    rows = 6 if d else 3
    for i in range(rows):
        for j in range(3 if d else 1):
            for h in range(2 if (i + j) % 3 else 1):
                w = .095 if d else .28
                k.box(((j - 1) * .098 if d else 0, .135 + h * .062, -.52 + i * .96 / rows), (w, .058, .90 / rows), cols[(i * 2 + j + h) % 5])
    k.box((0, .20, .64), (.27, .20, .15), "#EFEDE6", top=(.94, .9))
    k.box((0, .33, .62), (.30, .06, .10), "#EFEDE6")
    k.box((0, .335, .568), (.26, .028, .008), "#3B4F6B")
    k.cyl((0, .30, .74), (0, .44, .76), .045, .040, "#FFFFFF", 8, tint=True)
    k.box((0, .364, .62), (.20, .006, .07), "#FFFFFF", tint=True)


main()
