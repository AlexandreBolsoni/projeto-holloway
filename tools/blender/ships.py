"""Warships. Workshop units: about 2.4 long, waterline at y=0.05, keel at y=0."""
import math
from lowpoly_kit import GLASS, GLOW, METAL, shade
from vehicles import AMBER, CANVAS, CYAN, DARK, GLASS_C, STEEL

RED, BOOT, DECK = "#A63A2C", "#25282A", "#565C5C"

# id: (length, half beam, deck height, paint, kind)
HULLS = {
    "sh_corvette_hull": (1.70, .15, .19, "#8C979C", "gun"),
    "sh_cruiser_hull": (2.30, .20, .22, "#848E92", "cruiser"),
    "sh_e1_destroyer_fast": (2.05, .155, .20, "#93A0A6", "destroyer"),
    "sh_e1_battleship_hull": (2.46, .27, .24, "#737C80", "battleship"),
    "sh_destroyer_missile": (2.24, .19, .23, "#8B969B", "missile"),
    "sh_e2_frigate_asw": (1.96, .175, .22, "#98A3A7", "frigate"),
    "sh_e2_sub_hunter": (2.20, .135, .24, "#525B60", "sub"),
    "sh_e2_carrier_deck": (2.52, .23, .30, "#7F898D", "carrier"),
    "sh_stealth_trimaran": (2.10, .13, .23, "#76838B", "trimaran"),
    "sh_e3_aegis_destroyer": (2.36, .21, .25, "#7B878D", "stealth"),
    "sh_e3_drone_carrier": (2.30, .23, .28, "#6E7A80", "drone"),
    "sh_e3_silent_sub_hull": (2.26, .145, .25, "#434D54", "sub"),
}


def windows(k, x, y, z, w, n):
    k.box((x, y, z), (w, .022, .008), GLASS_C, GLASS)


def block(k, z0, z1, w, y0, y1, col, taper=.92):
    k.box((0, (y0 + y1) / 2, (z0 + z1) / 2), (w, y1 - y0, z1 - z0), col, top=(taper, .96))


def mast(k, z, y0, h, d):
    for x, zz in ((-.03, -.02), (.03, -.02), (0, .03)):
        k.cyl((x, y0, z + zz), (0, y0 + h, z), .006, .004, STEEL, 5)
    if d:
        for t, w in ((.45, .13), (.7, .18), (.9, .09)):
            k.box((0, y0 + h * t, z), (w, .008, .012), STEEL)


def surface_hull(k, L, bm, dk, col, stern=.80):
    hl = L / 2
    st = [(-1.0, .02, .10, .045), (-.80, .34, .50, .025), (-.50, .78, .90, .006), (-.1, 1, 1, 0), (.45, 1, 1, 0), (.86, .84, .92, 0), (1.0, .62, stern, .0)]
    k.hull([(z * hl * .97, b * bm * .72, b * bm * .97, .0, .05) for z, b, t, s in st], RED)
    k.hull([(z * hl * .985, b * bm * .985, b * bm * 1.0, .05, .066) for z, b, t, s in st], BOOT)
    k.hull([(z * hl, b * bm, t * bm, .066, dk + s) for z, b, t, s in st], col)
    k.hull([(z * hl * .985, t * bm * .93, t * bm * .93, dk + s - .01, dk + s + .004) for z, b, t, s in st], DECK)


def warship(k, sid, d=True):
    L, bm, dk, col, kind = HULLS[sid]
    hl = L / 2
    lite, dark = shade(col, 1.14), shade(col, .8)
    y = dk + .004
    m = {"l": L, "beam": bm, "deck": dk, "kind": kind, "funnels": [], "guns": [], "mid": [0, y, 0], "aa": [], "radar": [0, y + .3, -.1], "side_z": 0.0}

    if kind == "sub":
        n = 14 if d else 8
        cy = .13
        k.body([(-hl, .03, .03, cy), (-hl * .93, .085, .085, cy), (-hl * .78, bm, bm, cy), (hl * .45, bm, bm, cy), (hl * .85, .055, .055, cy), (hl, .012, .012, cy)], col, n)
        k.box((0, cy + bm - .005, -.02), (bm * .9, .02, L * .62), dark, top=(.8, .98))
        k.hull([(-hl * .46, .012, .010, cy + bm - .02, cy + bm + .17), (-hl * .38, .045, .038, cy + bm - .02, cy + bm + .18), (-hl * .16, .035, .03, cy + bm - .02, cy + bm + .18), (-hl * .06, .006, .006, cy + bm - .02, cy + bm + .16)], dark)
        for s in (-1, 1):
            k.wing((s * .03, cy + bm + .09, -hl * .36, .13), (s * .20, cy + bm + .09, -hl * .33, .08), .014, dark)
            k.wing((s * .03, cy, hl * .74, .17), (s * .24, cy, hl * .80, .09), .018, dark)
        k.wing((cy, 0, hl * .74, .17), (cy + .25, 0, hl * .80, .09), .018, "#FFFFFF", tint=True, vertical=True)
        for i, h in enumerate((.10, .13, .07)):
            k.cyl((0, cy + bm + .17, -hl * (.36 - i * .07)), (0, cy + bm + .17 + h, -hl * (.36 - i * .07)), .006, .005, STEEL, 5)
        m.update(mid=[0, cy + bm + .006, hl * .16], guns=[], aa=[[0, cy + bm + .006, -hl * .60]], radar=[0, cy + bm + .20, -hl * .20], deck=cy + bm, stern=[0, cy, hl * .98])
        return m

    if kind in ("carrier", "drone"):
        k.hull([(-hl, .02, .08, .066, dk * .8), (-hl * .74, bm * .6, bm * .9, .066, dk - .02), (-.2, bm, bm * 1.15, .066, dk - .02), (hl * .8, bm, bm * 1.15, .066, dk - .02), (hl * .97, bm * .8, bm, .066, dk - .02)], col)
        k.hull([(-hl * .97, .015, .02, 0, .05), (-hl * .7, bm * .4, bm * .6, 0, .05), (-.2, bm * .75, bm * .98, 0, .05), (hl * .95, bm * .6, bm * .8, 0, .05)], RED)
        fw = bm * 1.62
        out = [(-bm * .9, -hl * 1.0), (bm * .8, -hl * 1.0), (bm * 1.3, -hl * .55), (bm * 1.5, -hl * .1), (bm * 1.5, hl * .55), (bm * 1.1, hl * .96), (-bm * 1.2, hl * .96), (-fw, hl * .45), (-fw, -hl * .12), (-bm * 1.05, -hl * .5)]
        k.loft([[(x, dk - .025, z) for x, z in out], [(x, dk, z) for x, z in out]], "#4A5054")
        for i in range(11 if d else 5):
            k.box((-.05, dk + .002, -hl * .86 + i * L * .84 / (10 if d else 4)), (.012, .004, .10), "#F2F4F4")
        k.box((-.27, dk + .002, .28), (.010, .004, 1.1), "#F2D13A", rot=(0, 11, 0))
        for x in (-.18, .10):
            k.box((x, dk + .002, -hl * .62), (.008, .004, .62), "#B9C0C3")
        ix = bm * 1.12
        k.box((ix, dk + .06, .10), (.12, .12, .40), lite, top=(.9, .94))
        k.box((ix, dk + .155, .04), (.11, .07, .22), lite, top=(.9, .9))
        k.box((ix, dk + .16, -.072), (.09, .026, .01), GLASS_C, GLASS)
        k.box((ix - .062, dk + .06, .12), (.004, .05, .22), "#FFFFFF", tint=True)
        k.cyl((ix, dk + .18, .06), (ix, dk + .40, .06), .012, .006, STEEL, 6)
        k.box((ix, dk + .32, .06), (.14, .008, .01), STEEL)
        if d:
            for i, (px, pz, yaw) in enumerate(((.12, .72, 25), (.24, .92, 25), (-.10, .98, 160), (.20, -.52, -20), (.02, .60, 25))):
                small_jet(k, px, dk + .035, pz, yaw, .15 if kind == "carrier" else .10)
        k.at()
        m.update(funnels=[[ix, dk + .12, .24]], guns=[], mid=[-.10, dk + .002, -.10], aa=[[bm * 1.2, dk, -hl * .50], [-bm * 1.2, dk, hl * .70]], radar=[ix, dk + .20, -.02], deck=dk)
        return m

    if kind == "trimaran":
        for s in (-1, 1):
            k.hull([(-.05, .006, .012, .03, dk - .02), (.25, .035, .04, .0, dk - .02), (hl * .92, .03, .035, .0, dk - .02)], col)
            k.loft([[(s * .25 + (v[0]), v[1], v[2]) for v in r] for r in [[(-b, 0.0, z), (b, 0.0, z), (t, dk - .02, z), (-t, dk - .02, z)] for z, b, t in ((-.05, .004, .012), (.25, .03, .04), (hl * .92, .028, .035))]], col)
        k.box((0, dk - .02, .38), (.60, .05, hl * 1.02), col, top=(.9, .96))
        surface_hull(k, L, bm, dk, col)
        k.hull([(-.42, .05, .04, dk, dk + .05), (-.20, .16, .10, dk, dk + .17), (.40, .19, .12, dk, dk + .17), (.62, .16, .10, dk, dk + .10)], lite)
        k.box((0, dk + .12, -.265), (.16, .022, .02), GLASS_C, GLASS, rot=(-52, 0, 0))
        k.hull([(.0, .05, .03, dk + .16, dk + .30), (.16, .05, .03, dk + .16, dk + .30)], dark)
        k.cyl((0, dk + .006, .82), (0, dk + .010, .82), .13, .13, "#FFFFFF", 14, tint=True)
        m.update(funnels=[[0, dk + .16, .34]], guns=[[0, y, -.66, 0]], mid=[0, y + .01, -.50], aa=[[0, dk + .165, .24], [0, dk + .165, -.10]], radar=[0, dk + .30, .08])
        return m

    surface_hull(k, L, bm, dk, col)
    if kind == "stealth":
        k.hull([(-.44, .13, .09, dk, dk + .10), (-.28, .185, .11, dk, dk + .25), (.10, .19, .11, dk, dk + .25), (.62, .185, .13, dk, dk + .15)], lite)
        k.box((0, dk + .19, -.335), (.18, .024, .012), GLASS_C, GLASS, rot=(-32, 0, 0))
        k.hull([(-.16, .08, .045, dk + .24, dk + .40), (.02, .08, .045, dk + .24, dk + .40)], dark)
        for s in (-1, 1):
            k.box((s * .137, dk + .16, -.18), (.012, .09, .11), "#D3D9DB", rot=(0, 0, s * 17))
        m.update(funnels=[[0, dk + .22, .26]], guns=[[0, y + .01, -.80, 0]], mid=[0, y + .008, -.58], aa=[[0, dk + .15, .50], [0, dk + .25, .06]], radar=[0, dk + .40, -.07])
        k.cyl((0, y, .92), (0, y + .003, .92), .13, .13, "#FFFFFF", 14, tint=True)
        return m

    # Conventional superstructure: bridge forward, deckhouse aft, varying by kind
    spec = {  # bridge z0,z1,width,height | aft z0,z1,width,height | funnels | guns
        "gun": (-.34, .02, .19, .13, .22, .46, .15, .07, [.12], [(-.56, 0), (.60, 1)]),
        "destroyer": (-.46, -.18, .19, .15, .38, .62, .15, .07, [-.04, .20], [(-.70, 0), (.78, 1)]),
        "cruiser": (-.44, -.10, .24, .19, .36, .66, .22, .11, [.02, .22], [(-.84, 0), (-.62, 0), (.84, 1)]),
        "battleship": (-.36, .02, .28, .22, .40, .64, .26, .13, [.12, .28], [(-.88, 0), (-.62, 0), (.88, 1)]),
        "missile": (-.42, -.06, .27, .17, .30, .62, .26, .11, [.12], [(-.80, 0)]),
        "frigate": (-.36, -.04, .25, .16, .26, .56, .24, .13, [.10], [(-.68, 0)]),
    }[kind]
    a0, a1, aw, ah, b0, b1, bw, bh, fun, guns = spec
    block(k, a0, b1, aw * .92, y, y + .045, lite, 1.0)
    block(k, a0, a1, aw, y + .04, y + ah * .62, lite)
    block(k, a0 + .04, a1 - .03, aw * .8, y + ah * .60, y + ah, lite)
    windows(k, 0, y + ah * .84, a0 + .036, aw * .70, 0)
    windows(k, 0, y + ah * .46, a0 - .001, aw * .74, 0)
    block(k, b0, b1, bw, y + .04, y + bh, lite)
    mz = (a0 + a1) / 2 + .04
    if kind == "battleship":
        k.box((0, y + ah + .09, mz), (.10, .19, .11), lite, top=(.62, .7))
        k.box((0, y + ah + .19, mz), (.17, .024, .05), dark)
        for s in (-1, 1):
            for z in (-.16, .02, .20, .38):
                k.box((s * .205, y + .03, z), (.075, .05, .085), dark, top=(.8, .8))
                k.cyl((s * .235, y + .035, z), (s * .32, y + .05, z), .008, .006, DARK, 6)
    mast(k, mz, y + ah, .30 if kind != "battleship" else .34, d)
    if kind in ("missile", "frigate"):
        k.cyl((0, y + .002, b1 + .22), (0, y + .006, b1 + .22), .115, .115, "#FFFFFF", 14, tint=True)
        k.box((0, y + .05, b1 + .004), (bw * .62, .07, .008), dark)
    else:
        k.box((0, y + bh + .003, (b0 + b1) / 2), (bw * .5, .006, (b1 - b0) * .5), "#FFFFFF", tint=True)
    if d:
        for s in (-1, 1):
            for z in ([.10, .28] if kind != "gun" else [.12]):
                k.box((s * bm * .78, y + .055, z), (.032, .026, .12), "#D8D2BE", top=(1, 1.1))
                k.box((s * bm * .78, y + .025, z), (.012, .05, .012), STEEL)
            for i in range(9):
                z = -hl * .70 + i * hl * .19
                k.box((s * (bm * (1.002 if abs(z) < hl * .45 else .93)), dk * .62, z), (.006, .012, .012), "#30363A")
            k.box((s * bm * .30, y + .012, -hl * .82), (.022, .022, .03), STEEL, METAL)
    m["funnels"] = [[0, y + .04, z] for z in fun]
    m["guns"] = [[0, y + (.05 if (kind in ("cruiser", "battleship") and i == 1) else 0), z, r] for i, (z, r) in enumerate(guns)]
    if kind in ("cruiser", "battleship"):
        k.cyl((0, y, guns[1][0]), (0, y + .05, guns[1][0]), .085 if kind == "cruiser" else .11, .085 if kind == "cruiser" else .11, lite, 12)
    m["mid"] = [0, y + .006, {"missile": -.58, "frigate": -.50}.get(kind, (a0 + guns[0][0]) / 2 - .01)]
    m["aa"] = [[0, y + bh, b0 + .06], [0, y + .045, a1 + .03]]
    m["radar"] = [0, y + ah, a1 - .06]
    return m


def small_jet(k, x, y, z, yaw, s):
    k.at(x, y, z, s, yaw)
    k.body([(-.9, .01, .01, 0), (-.4, .10, .10, 0), (.5, .12, .09, 0), (.8, .08, .07, 0)], "#C3C9CC", 6)
    for q in (-1, 1):
        k.wing((q * .1, 0, -.15, .55), (q * .72, 0, .28, .2), .05, "#C3C9CC")
        k.wing((.05, q * .14, .35, .35), (.42, q * .24, .60, .15), .04, "#AEB5B9", vertical=True)
    k.body([(-.55, .02, .01, .08), (-.35, .06, .07, .09), (-.05, .02, .01, .1)], GLASS_C, 6, GLASS)
    k.at()


def funnel(k, pid):
    """Origin at deck level."""
    if pid in ("sprop_steam_boiler", "sprop_e1_diesel_electric"):
        r = .042 if "steam" in pid else .030
        h = .20 if "steam" in pid else .12
        k.cyl((0, 0, 0), (0, h, .015), r, r * .94, "#7F898D", 12)
        k.cyl((0, h, .015), (0, h + .022, .017), r * 1.12, r * 1.12, "#25282A", 12)
        k.cyl((0, h * .7, .010), (0, h * .82, .012), r * 1.03, r * 1.03, "#FFFFFF", 12, tint=True)
    elif pid in ("sprop_geared_turbine", "sprop_e1_quad_turbine"):
        w = .055 if "geared" in pid else .078
        h = .19 if "geared" in pid else .23
        n = 12
        ring = lambda y, f, dz: [(math.cos((i + .5) * math.tau / n) * w * .72 * f, y, dz + math.sin((i + .5) * math.tau / n) * w * f) for i in range(n)]
        k.loft([ring(0, 1.1, 0), ring(h, .95, .05)], "#7F898D")
        k.loft([ring(h, 1.05, .05), ring(h + .025, 1.05, .055)], "#25282A")
        k.loft([ring(h * .66, 1.04, .033), ring(h * .80, 1.02, .040)], "#FFFFFF", tint=True)
    elif pid == "sprop_e2_cogag_turbine":
        k.box((0, .08, 0), (.13, .17, .17), "#7F898D", top=(.72, .8))
        for x in (-.024, .024):
            k.box((x, .18, 0), (.034, .03, .10), "#25282A")
        k.box((0, .10, 0), (.122, .022, .162), "#FFFFFF", tint=True, top=(.96, .97))
    elif pid in ("sprop_nuclear_reactor", "sprop_e2_dual_nuclear", "sprop_e3_compact_thorium"):
        k.box((0, .04, 0), (.13, .08, .18), "#8D979B", top=(.86, .88))
        for z in ((-.045, .045) if "dual" in pid else (0,)):
            k.cyl((0, .08, z), (0, .10, z), .042, .036, "#C9CFD2", 12)
            k.cyl((0, .10, z), (0, .104, z), .024, .024, "#8CFF9E" if "thorium" in pid else AMBER, 10, GLOW)
    else:  # quiet electric drives
        k.box((0, .05, 0), (.12, .10, .20), "#66727A", top=(.55, .7))
        for s in (-1, 1):
            k.box((s * .046, .052, 0), (.008, .012, .13), CYAN, GLOW, rot=(0, 0, s * 15))
        if "hybrid" in pid:
            k.cyl((0, .09, .04), (0, .16, .05), .024, .022, "#7F898D", 10)
            k.cyl((0, .16, .05), (0, .172, .051), .027, .027, "#25282A", 10)
        elif "aip" in pid:
            for s in (-1, 1):
                k.cyl((s * .026, .115, -.075), (s * .026, .115, .075), .020, .020, "#D8DEE2", 10)
        elif "magneto" in pid:
            for z in (-.06, 0, .06):
                k.box((0, .105, z), (.085, .030, .024), "#B08D3C", METAL)


def stern_drive(k, pid):
    """Submarine propulsor: origin at the tail tip."""
    if pid in ("sprop_e2_pumpjet_quiet", "sprop_hybrid_electric", "sprop_e3_aip_stealth", "sprop_e3_magnetohydro", "sprop_e3_compact_thorium"):
        k.cyl((0, 0, -.07), (0, 0, .03), .062, .05, "#3E464A", 12)
        k.cyl((0, 0, .03), (0, 0, .034), .04, .04, CYAN, 12, GLOW)
        if "aip" in pid:
            k.cyl((0, 0, -.10), (0, 0, -.07), .070, .070, "#AEB5B9", 12)
        elif "magneto" in pid:
            for s in (-1, 1):
                k.box((s * .068, 0, -.02), (.022, .040, .12), "#B08D3C", METAL)
        elif "hybrid" in pid:
            for i in range(4):
                a = math.tau * (i + .5) / 4
                k.box((math.cos(a) * .064, math.sin(a) * .064, -.02), (.030, .008, .07), "#8D979B", rot=(0, 0, math.degrees(a)))
    else:
        k.cyl((0, 0, -.03), (0, 0, .04), .018, .008, "#B08D3C", 8, METAL)
        for i in range(7):
            a = i * math.tau / 7
            k.box((math.cos(a) * .045, math.sin(a) * .045, 0), (.075, .022, .008), "#B08D3C", METAL, rot=(0, 0, math.degrees(a)))


def gun_mount(k, wid):
    """Origin on deck; barrels towards -Z."""
    barrels, r, bl, sz = {"swpn_dual_120mm": (2, .008, .15, .085), "swpn_triple_203mm": (3, .010, .19, .125), "swpn_e1_torpedo_tubes": (1, .010, .15, .08),
                          "swpn_e1_quad_380mm": (4, .013, .24, .165)}.get(wid, (1, .009, .15, .07))
    rail = "railgun" in wid
    if rail:
        k.hull([(-.10, .03, .02, .0, .03), (-.02, .06, .035, .0, .07), (.08, .055, .035, .0, .07)], "#6D7980")
        for s in ((-.022, .022) if "dual" in wid else (0,)):
            k.box((s, .045, -.17), (.018, .024, .22), "#4C565C")
            k.box((s, .046, -.17), (.006, .026, .21), CYAN, GLOW)
        return
    k.cyl((0, 0, 0), (0, .012, 0), sz * .52, sz * .52, "#4C5458", 12)
    k.hull([(-sz * .55, sz * .38, sz * .30, .01, sz * .40), (-sz * .1, sz * .52, sz * .44, .01, sz * .56), (sz * .55, sz * .46, sz * .40, .01, sz * .54)], "#8D989D")
    for i in range(barrels):
        x = (i - (barrels - 1) / 2) * sz * .24
        k.cyl((x, sz * .30, -sz * .45), (x, sz * .38, -sz * .45 - bl), r, r * .75, "#50585C", 7)


def weapon_mid(k, wid):
    """Extra weapon hardware around the 'mid' mount."""
    if wid in ("swpn_cruise_vls", "swpn_e3_hypersonic_vls", "swpn_railgun_guided"):
        k.box((0, .004, 0), (.17, .014, .17), "#6C767B")
        for i in range(4):
            for j in range(4):
                k.box((-.057 + i * .038, .013, -.057 + j * .038), (.030, .006, .030), "#C2C9CC" if wid != "swpn_e3_hypersonic_vls" else "#33393D")
                if wid == "swpn_e3_hypersonic_vls":
                    k.box((-.057 + i * .038, .017, -.057 + j * .038), (.010, .003, .010), "#FF7A4D", GLOW)
    elif wid in ("swpn_e1_torpedo_tubes", "swpn_e2_asw_torpedo"):
        k.cyl((0, 0, 0), (0, .02, 0), .04, .04, "#4C5458", 10)
        for x in (-.03, 0, .03):
            k.cyl((x, .035, -.12), (x, .035, .10), .013, .013, "#8D989D", 8)
            k.cyl((x, .035, -.121), (x, .035, -.128), .010, .006, "#B5402E", 8)
    elif wid == "swpn_e2_antiship_harpoons":
        for s in (-1, 1):
            for j in (-1, 1):
                k.cyl((s * .02, .03, j * .028 + s * .02), (s * .13, .075, j * .028 + s * .02), .018, .018, "#B9C1C4", 8)
                k.cyl((s * .13, .075, j * .028 + s * .02), (s * .134, .0765, j * .028 + s * .02), .014, .014, "#B5402E", 8)
    elif wid == "swpn_e2_heavy_slbm":
        for i in range(4):
            for s in (-1, 1):
                k.cyl((s * .035, 0, -.15 + i * .10), (s * .035, .012, -.15 + i * .10), .030, .028, "#A9B1B5", 12)
                k.cyl((s * .035, .012, -.15 + i * .10), (s * .035, .015, -.15 + i * .10), .012, .012, "#B5402E", 8)
    elif wid in ("swpn_e3_naval_drone_wing", "swpn_e3_dual_railgun"):
        for i in range(3):
            small_jet(k, 0, .025, -.12 + i * .11, 90, .055)
        k.box((0, .002, 0), (.14, .006, .36), "#3C4448")


def aa_mount(k, aid):
    """One defensive mount; origin on deck."""
    if aid in ("sarm_ciws_shield", "sarm_e3_laser_ciws"):
        k.cyl((0, 0, 0), (0, .03, 0), .026, .022, "#8D989D", 8)
        k.cyl((0, .03, 0), (0, .075, 0), .020, .018, "#EDF0F1", 10)
        if "laser" in aid:
            k.cyl((0, .05, -.018), (0, .05, -.034), .014, .012, "#FF5470", 8, GLOW)
        else:
            k.cyl((0, .035, -.01), (0, .040, -.08), .006, .005, DARK, 6)
    elif aid in ("sarm_e2_sam_umbrella", "sarm_e3_orbital_abm"):
        k.box((0, .02, 0), (.05, .04, .05), "#8D989D")
        for x in (-.028, .028):
            for z in (0, .024):
                k.cyl((x, .045 + z, .04), (x, .065 + z, -.07), .008, .003, "#EDF0F1", 6)
        if "orbital" in aid:  # tracking dish behind the interceptors
            k.cyl((0, .04, .035), (0, .085, .035), .008, .008, STEEL, 6)
            k.cyl((0, .090, .035), (0, .102, .022), .012, .034, "#C9D0D3", 10)
            k.cyl((0, .1025, .0215), (0, .1035, .0205), .012, .012, CYAN, 8, GLOW)
    elif aid == "sarm_e2_chaff_ew":
        k.box((0, .015, 0), (.07, .03, .05), "#8D989D")
        for i in range(4):
            k.cyl((-.024 + i * .016, .03, 0), (-.024 + i * .016, .055, -.018), .006, .006, DARK, 6)
    elif aid == "sarm_cyber_aegis":
        k.cyl((0, 0, 0), (0, .02, 0), .02, .02, STEEL, 8)
        k.body([(-.035, .012, .012, .05), (-.018, .032, .032, .05), (.018, .032, .032, .05), (.035, .012, .012, .05)], "#EDF0F1", 10)
    elif aid == "sarm_e3_stealth_composite":
        k.hull([(-.06, .03, .012, 0, .05), (.06, .03, .012, 0, .05)], "#5F6C74")
    else:  # twin anti-air guns
        k.cyl((0, 0, 0), (0, .014, 0), .03, .03, "#6D777B", 10)
        k.box((0, .025, .008), (.03, .024, .03), "#8D989D")
        for x in (-.009, .009):
            k.cyl((x, .03, 0), (x, .055, -.06), .004, .003, DARK, 5)


def belt(k, aid):
    """Side protection for a hull of unit length 2 and half beam 1 (scaled at runtime in X and Z)."""
    col = {"sarm_citadel_heavy": "#6B7478", "sarm_e1_torpedo_bulge": "#7A3A31", "sarm_e1_all_or_nothing": "#5C6569", "sarm_e2_kevlar_bulkhead": "#C0B488", "sarm_e3_stealth_composite": "#55626A"}.get(aid, "#7B8589")
    span, y, h = {"sarm_deck_steel": (.42, .13, .035), "sarm_e1_torpedo_bulge": (.48, .058, .05)}.get(aid, (.46, .125, .06))
    for s in (-1, 1):
        k.loft([[(s * 1.0, y - h / 2, z), (s * o, y - h / 3, z), (s * o, y + h / 3, z), (s * 1.0, y + h / 2, z)] for z, o in ((-span - .08, 1.0 + .005), (-span, 1.09), (span, 1.09), (span + .08, 1.0 + .005))], col)


def radar(k):
    """Rotating search radar; origin at the pivot."""
    k.cyl((0, -.02, 0), (0, .035, 0), .010, .008, STEEL, 6)
    k.box((0, .055, 0), (.15, .045, .012), "#C9D0D3", rot=(-8, 0, 0))
    for i in range(4):
        k.box((-.056 + i * .037, .055, -.008), (.005, .045, .006), "#50585C", rot=(-8, 0, 0))
