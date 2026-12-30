"""Tanks and aircraft. Workshop units: a tank is about 1.8 long; the map scales the same shapes down."""
import math
from lowpoly_kit import GLASS, GLOW, METAL, shade

RUBBER, STEEL, DARK, GLASS_C = "#2A2C2E", "#8D949A", "#33383B", "#3B4F6B"
LIGHT, AMBER, CYAN, CANVAS = "#FFF1C9", "#FFB347", "#6FE3FF", "#B9AD8C"


# ---------------------------------------------------------------- tanks
# id: (length, width, deck height, road wheels, paint, style)
CHASSIS = {
    "ch_light_riveted": (1.50, 0.92, 0.42, 4, "#7C8460", "riveted"),
    "ch_medium_welded": (1.66, 1.02, 0.43, 5, "#6F7D58", "welded"),
    "ch_heavy_cast": (1.84, 1.16, 0.47, 7, "#66704F", "cast"),
    "ch_torsion_bar": (1.74, 1.08, 0.44, 6, "#8A8662", "welded"),
    "ch_mbt_composite": (1.86, 1.16, 0.43, 6, "#B8A47C", "mbt"),
    "ch_mbt_wheeled_recon": (1.78, 0.98, 0.50, 4, "#8E9A80", "wheeled"),
    "ch_mbt_amphibious": (1.84, 1.06, 0.50, 6, "#6E8274", "boat"),
    "ch_mbt_heavy_hydro": (1.96, 1.22, 0.46, 7, "#A3946E", "mbt"),
    "ch_autonomous_ugv": (1.56, 1.02, 0.36, 5, "#6C7780", "stealth"),
    "ch_e3_modular_stealth": (1.80, 1.14, 0.38, 6, "#5D6972", "stealth"),
    "ch_e3_titan_chassis": (2.04, 1.30, 0.49, 8, "#7A7F72", "mbt"),
    "ch_e3_exo_crawler": (1.78, 1.20, 0.46, 6, "#87846F", "crawler"),
}


def wheel(k, x, y, z, r, w, side, hub, d):
    n = 12 if d else 8
    k.cyl((x - w / 2, y, z), (x + w / 2, y, z), r, r, RUBBER, n)
    ox = x + side * w / 2
    k.cyl((ox, y, z), (ox + side * 0.012, y, z), r * 0.68, r * 0.60, hub, n)
    if d:
        k.cyl((ox + side * 0.012, y, z), (ox + side * 0.028, y, z), r * 0.24, r * 0.18, DARK, 8)


def track(k, side, iw, ow, z0, z1, h, d):
    ln = z1 - z0
    prof = [(z0 + ln * 0.13, 0), (z1 - ln * 0.12, 0), (z1, h * 0.46), (z1, h * 0.78), (z1 - ln * 0.05, h),
            (z0 + ln * 0.05, h), (z0, h * 0.78), (z0, h * 0.5)]
    k.extrude_x(prof, side * iw, side * ow, RUBBER)
    if d:
        cx, w = side * (iw + ow) / 2, (ow - iw) * 1.04
        for i in range(17):
            k.box((cx, -0.003, z0 + ln * (0.15 + 0.71 * i / 16)), (w, 0.014, 0.024), "#45484A")
        for zz, rot in ((z0 + ln * 0.065, 37), (z1 - ln * 0.06, -34)):
            for t in (-0.045, 0.0, 0.045):
                a = math.radians(rot)
                k.box((cx, h * 0.24 + t * math.sin(a), zz - t * math.cos(a)), (w, 0.014, 0.024), "#45484A", rot=(rot, 0, 0))


def chassis(k, cid, d=True, repaint=None):
    L, W, H, wheels, paint, style = CHASSIS[cid]
    paint = repaint or paint
    hl, ow = L / 2, W / 2
    tw = W * (0.17 if style in ("riveted", "welded") else 0.2)
    iw = ow - tw
    lite, dark = shade(paint, 1.12), shade(paint, 0.78)
    th = 0.27
    if style == "wheeled":
        r = 0.145
        for s in (-1, 1):
            for i in range(4):
                wheel(k, s * (ow - 0.07), r, -hl * 0.70 + i * hl * 0.46, r, 0.13, s, lite, d)
        k.hull([(-hl, .10, .16, .26, .30), (-hl * .72, .28, .36, .15, .37), (hl * .8, .28, .36, .15, .37), (hl * .97, .26, .33, .2, .36)], dark)
        k.hull([(-hl, .16, .15, .29, .31), (-hl * .52, ow, ow * .66, .33, H), (hl * .82, ow, ow * .68, .33, H), (hl * .98, ow * .92, ow * .66, .34, H * .95)], paint)
    else:
        if style == "crawler":
            for s in (-1, 1):
                for z0, z1 in ((-hl, -hl * 0.06), (hl * 0.06, hl)):
                    track(k, s, iw - .02, ow, z0, z1, th, d)
                    for i in range(3):
                        wheel(k, s * (ow - tw / 2 + .012), .088, z0 + (z1 - z0) * (.24 + .26 * i), .082, tw, s, lite, d)
        else:
            for s in (-1, 1):
                track(k, s, iw, ow, -hl * .97, hl * .96, th, d)
                wr = min(.1, hl * 1.36 / wheels / 2.1)
                for i in range(wheels):
                    wheel(k, s * (ow - tw / 2 + .012), wr + .008, -hl * .66 + i * (hl * 1.32) / (wheels - 1), wr, tw, s, lite, d)
                for ez in (-hl * .86, hl * .86):
                    wheel(k, s * (ow - tw / 2 + .012), th * .62, ez, .07, tw, s, dark, d)
        k.hull([(-hl * .93, iw * .8, iw * .9, .2, .27), (-hl * .74, iw, iw, .08, .3), (hl * .82, iw, iw, .08, .3), (hl * .95, iw * .9, iw * .95, .17, .3)], dark)
        up = {"riveted": iw + .03, "welded": iw + .06}.get(style, ow * .97)
        tp = {"stealth": .62, "boat": .8, "cast": .74, "crawler": .72}.get(style, .84)
        nose = {"riveted": .86, "boat": 1.08, "stealth": 1.02}.get(style, .98)
        gz = {"riveted": .60, "stealth": .24, "boat": .42}.get(style, .46)
        k.hull([(-hl * nose, up * .9, up * .84, .24, .275), (-hl * gz, up, up * tp, .29, H), (hl * .80, up, up * tp, .29, H), (hl * .97, up * .96, up * tp * .96, .30, H * .9)], paint)
        # Fenders
        for s in (-1, 1):
            k.box((s * (ow - tw / 2 + .008), th + .018, -.01), (tw + .035, .016, L * .95), lite)
            k.box((s * (ow - tw / 2 + .008), th - .008, -hl * .985), (tw + .03, .012, .10), lite, rot=(-32, 0, 0))
        if style in ("mbt", "stealth", "crawler"):
            n = 6 if d else 2
            for s in (-1, 1):
                for i in range(n):
                    pl = L * .86 / n
                    k.box((s * (ow + .02), .205, -L * .43 + pl * (i + .5)), (.022, .15, pl * .94), paint if i % 2 else lite, top=(1, 1))
        if style == "boat":
            k.box((0, .33, -hl * 1.03), (W * .8, .11, .018), lite, rot=(-28, 0, 0))
            for s in (-1, 1):
                k.cyl((s * iw * .6, .16, hl * .93), (s * iw * .6, .16, hl * 1.03), .06, .07, DARK, 10)
    # Glacis stripe in the nation colour
    k.box((0, H + .004, -hl * .30), (W * .34, .006, .05), "#FFFFFF", tint=True)
    if d:
        up_w = ow * .66
        k.box((-W * .17, H + .014, -hl * .40), (.17, .026, .13), lite, top=(.85, .85))
        k.box((-W * .17, H + .032, -hl * .455), (.11, .022, .02), GLASS_C, GLASS)
        for s in (-1, 1):
            zf = -hl * .80
            k.box((s * iw * .92, .325, zf), (.07, .055, .05), dark)
            k.cyl((s * iw * .92, .325, zf - .025), (s * iw * .92, .325, zf - .038), .022, .022, LIGHT, 8, GLOW)
            k.box((s * iw * .55, .20, -hl * .97), (.035, .035, .05), STEEL, METAL)
            k.box((s * (ow - tw / 2), th + .062, hl * .34), (tw * .86, .07, .30), paint, top=(.94, .97))
            k.box((s * (ow - tw / 2), th + .056, -hl * .22), (tw * .8, .06, .22), lite, top=(.94, .97))
            k.box((s * iw * .86, .3, hl * .985), (.05, .03, .012), "#D2452F", GLOW)
        k.cyl((ow - tw * .4, th + .105, hl * .12), (ow - tw * .4, th + .105, hl * .58), .009, .009, "#7A5C3A", 6)
        k.cyl((-up_w, H - .01, -hl * .15), (-up_w, H - .01, hl * .3), .010, .010, STEEL, 6, METAL)
        if style in ("riveted", "cast"):
            for i in range(9):
                for s in (-1, 1):
                    k.box((s * iw * .98, H + .003, -hl * .4 + i * hl * .13), (.014, .010, .014), lite)
        if style == "stealth":
            k.box((0, .268, -hl * 1.0), (W * .5, .014, .02), CYAN, GLOW)
    tz = {"riveted": -.10, "wheeled": .02, "stealth": -.04}.get(style, -.06)
    return {"turret": [0, H, tz], "deck": [0, H, hl * .62], "w": W, "l": L, "h": H, "paint": paint}


def engine_deck(k, eid):
    """Modelled around the rear deck centre, for a 1.1 wide hull."""
    k.box((0, .008, 0), (.56, .016, .36), "#4A4F4B")
    for i in range(6):
        k.box((0, .022, -.14 + i * .056), (.50, .014, .024), DARK, rot=(24, 0, 0))
    if eid == "eng_radial_air":
        k.cyl((0, .0, .0), (0, .075, .0), .17, .15, "#6E7468", 14)
        k.cyl((0, .075, .0), (0, .085, .0), .10, .10, DARK, 14)
    elif "turbine" in eid and "electro" not in eid:
        k.box((0, .05, .05), (.5, .075, .24), "#7C8074", top=(.84, .8))
        k.box((0, -.04, .24), (.44, .10, .04), DARK)
        for i in range(5):
            k.box((-.16 + i * .08, -.04, .262), (.02, .08, .01), STEEL, METAL)
        if "heavy" in eid:
            k.box((0, .10, .04), (.24, .04, .16), "#5C6158", top=(.8, .8))
    elif any(t in eid for t in ("hybrid", "hydrogen", "reactor", "electro")):
        k.box((0, .04, .02), (.52, .06, .30), "#59636B", top=(.86, .82))
        c = CYAN if "reactor" not in eid else "#8CFF9E"
        for i in range(3):
            k.box((0, .073, -.06 + i * .07), (.32, .008, .018), c, GLOW)
        if "hydrogen" in eid:
            for s in (-1, 1):
                k.cyl((s * .2, .08, -.12), (s * .2, .08, .16), .04, .04, "#D8DEE2", 10)
        if "electro" in eid:
            for s in (-1, 1):
                k.cyl((s * .17, .02, .24), (s * .17, .02, .32), .062, .054, "#5B6267", 10, METAL)
                k.cyl((s * .17, .02, .32), (s * .17, .02, .326), .040, .040, CYAN, 10, GLOW)
        if "reactor" in eid:
            k.cyl((0, .06, 0), (0, .13, 0), .10, .07, "#8A939A", 10)
    else:
        n = 2 if eid in ("eng_v12_diesel", "eng_supercharged_v12", "eng_e2_biturbo_v12") else 1
        for s in (-1, 1):
            for j in range(n):
                y = -.03 + j * .065
                k.cyl((s * .12, y, .25), (s * .27, y, .25), .036, .036, "#6B4F3C", 10)
                k.cyl((s * .27, y, .25), (s * .30, y + .02, .30), .018, .018, DARK, 8)
        if "super" in eid or "biturbo" in eid:
            k.box((0, .06, -.02), (.2, .08, .2), "#7D8376", top=(.7, .7))
        if "biturbo" in eid:
            for s in (-1, 1):
                k.cyl((s * .19, .03, .10), (s * .19, .10, .10), .058, .046, "#8A8F88", 10, METAL)
                k.cyl((s * .19, .10, .10), (s * .19, .106, .10), .030, .030, DARK, 10)
        if "multifuel" in eid:
            for s in (-1, 1):
                k.cyl((s * .10, .02, .30), (s * .28, .02, .30), .07, .07, "#7E8468", 12)


def armor_kit(k, aid):
    """Hull add-ons for a 1.1 x 1.8 hull, deck at y=0.44; scaled per chassis."""
    def bricks(col, rows, z0, zc, y0):
        for r in range(rows):
            for i in range(6):
                k.box((-.30 + i * .12, y0 - r * .058, z0 - r * zc), (.108, .04, .10), col, rot=(-24, 0, 0), top=(.9, .9))
    if aid == "arm_thin_plate":
        k.box((0, .375, -.62), (.50, .014, .20), "@0.94", rot=(-24, 0, 0))
    elif aid == "arm_rolled_homogeneous":
        k.box((0, .375, -.62), (.66, .024, .26), "@1.1", rot=(-24, 0, 0))
    elif aid == "arm_sloped_steel":
        k.box((0, .375, -.63), (.84, .034, .34), "@1.06", rot=(-24, 0, 0), top=(.9, .9))
        for s in (-1, 1):
            k.box((s * .43, .37, .02), (.03, .13, .9), "@0.96", rot=(0, 0, s * 24))
    elif aid in ("arm_spaced_composite", "arm_e2_light_titanium", "arm_e2_depleted_steel"):
        col = {"arm_spaced_composite": "@1.08", "arm_e2_light_titanium": "#A9AFB2", "arm_e2_depleted_steel": "@0.78"}[aid]
        for s in (-1, 1):
            for i in range(5):
                k.box((s * .615, .23, -.64 + i * .32), (.02, .22, .30), col)
                k.box((s * .59, .29, -.64 + i * .32), (.05, .02, .02), DARK)
        k.box((0, .375, -.62), (.7, .03, .28), col, rot=(-24, 0, 0))
    elif aid in ("arm_era_reactive", "arm_e3_nanocarbon_reactive"):
        col = "@1.16" if aid == "arm_era_reactive" else "#4B5359"
        bricks(col, 3, -.52, .115, .425)
        for s in (-1, 1):
            for i in range(9):
                k.box((s * .61, .25, -.70 + i * .165), (.045, .15, .15), col, top=(.8, .92))
    elif aid == "arm_e2_ceramic_composite":
        k.box((0, .385, -.62), (.88, .06, .34), "@1.1", rot=(-24, 0, 0), top=(.92, .88))
        for s in (-1, 1):
            for i in range(4):
                k.box((s * .61, .24, -.60 + i * .38), (.05, .19, .36), "@1.1", top=(.7, .96))
    elif aid in ("arm_active_cyber", "arm_e3_electro_armor", "arm_e3_metamaterial_stealth"):
        col = "#56616A"
        k.box((0, .38, -.62), (.86, .045, .34), col, rot=(-24, 0, 0), top=(.9, .85))
        for s in (-1, 1):
            k.box((s * .61, .235, 0), (.04, .19, 1.5), col, top=(.5, .94))
            if aid != "arm_e3_metamaterial_stealth":
                for i in range(6):
                    k.box((s * .628, .24, -.56 + i * .225), (.012, .02, .14), CYAN, GLOW)
            if aid == "arm_active_cyber":
                k.cyl((s * .40, .43, .34), (s * .43, .50, .32), .045, .035, "#C6CDD2", 8)


# id: (turret style, barrel length, barrel radius, extra)
GUNS = {
    "wpn_37mm_rapid": ("riveted", .52, .022, ""), "wpn_75mm_field": ("cast", .74, .032, "brake"),
    "wpn_88mm_hv": ("boxy", 1.10, .034, "brake"), "wpn_105mm_howitzer": ("cast", .66, .052, "brake"),
    "wpn_120mm_smoothbore": ("wedge", 1.10, .042, "evac"), "wpn_e2_105mm_l7": ("cast", 1.04, .036, "evac"),
    "wpn_e2_autocannon_atgm": ("small", .86, .020, "atgm"), "wpn_e2_125mm_autoloader": ("dome", 1.14, .043, "evac"),
    "wpn_guided_atgm": ("flat", .60, .024, "atgm"), "wpn_e3_130mm_etc": ("flat", 1.22, .046, "sleeve"),
    "wpn_e3_drone_swarm_pod": ("flat", .60, .026, "drones"), "wpn_e3_tactical_railgun": ("flat", 1.24, .04, "rail"),
}


def turret(k, wid, paint, d=True):
    """Turret ring at the origin. Returns nothing; the barrel points to -Z."""
    style, bl, br, extra = GUNS[wid]
    lite, dark = shade(paint, 1.12), shade(paint, .8)
    n = 14 if d else 8
    k.cyl((0, -.01, 0), (0, .03, 0), .30, .30, DARK, n)
    if style == "riveted":
        k.cyl((0, .03, 0), (0, .21, 0), .27, .245, paint, n)
        k.cyl((0, .21, 0), (0, .225, 0), .235, .20, lite, n)
        fz, gy, tw, tz = -.23, .12, .25, .05
    elif style == "cast":
        rings = [(.03, .33, .40, .02), (.10, .35, .43, .02), (.18, .30, .37, .03), (.235, .19, .25, .05)]
        k.loft([[(math.cos((i + .5) * math.tau / n) * w, y, zc + math.sin((i + .5) * math.tau / n) * l) for i in range(n)] for y, w, l, zc in rings], paint)
        fz, gy, tw, tz = -.36, .13, .32, .08
    elif style == "dome":
        rings = [(.03, .40, .42, .0), (.08, .41, .43, .0), (.15, .31, .33, .02), (.19, .18, .2, .03)]
        k.loft([[(math.cos((i + .5) * math.tau / n) * w, y, zc + math.sin((i + .5) * math.tau / n) * l) for i in range(n)] for y, w, l, zc in rings], paint)
        fz, gy, tw, tz = -.38, .10, .38, .05
    elif style == "boxy":
        k.hull([(-.34, .26, .22, .03, .23), (.34, .34, .28, .03, .25), (.52, .28, .23, .07, .24)], paint)
        fz, gy, tw, tz = -.34, .13, .32, .12
    elif style == "small":
        k.hull([(-.30, .16, .12, .03, .17), (-.08, .27, .20, .03, .21), (.26, .25, .19, .03, .20)], paint)
        fz, gy, tw, tz = -.29, .11, .25, .06
    elif style == "wedge":
        k.hull([(-.50, .14, .10, .06, .13), (-.30, .37, .25, .03, .22), (.22, .41, .32, .03, .235), (.60, .38, .31, .06, .23)], paint)
        fz, gy, tw, tz = -.46, .11, .40, .16
    else:  # flat, unmanned
        k.hull([(-.44, .10, .08, .05, .10), (-.16, .35, .18, .03, .18), (.26, .37, .20, .03, .18), (.48, .28, .16, .05, .15)], paint)
        fz, gy, tw, tz = -.40, .095, .33, .1
    # Mantlet and gun
    k.box((0, gy, fz - .01), (.20, .13, .12), dark, top=(.86, .9))
    z0 = fz - .06
    gc = shade(paint, .92)
    if extra == "rail":
        for s in (-1, 1):
            k.box((s * .034, gy, z0 - bl / 2), (.026, .075, bl), "#7D878E")
        k.box((0, gy, z0 - bl / 2), (.034, .02, bl * .98), CYAN, GLOW)
        for i in range(5 if d else 2):
            k.box((0, gy, z0 - .12 - i * bl * .2), (.12, .10, .04), "#4C555B")
    else:
        bn = 10 if d else 6
        k.cyl((0, gy, z0), (0, gy, z0 - bl * .32), br * 1.5, br * 1.35, gc, bn)
        k.cyl((0, gy, z0 - bl * .32), (0, gy, z0 - bl), br * 1.05, br * .85, gc, bn)
        if extra == "evac":
            k.cyl((0, gy, z0 - bl * .50), (0, gy, z0 - bl * .66), br * 1.55, br * 1.55, lite, bn)
        if extra == "sleeve":
            k.box((0, gy, z0 - bl * .42), (br * 3.0, br * 2.6, bl * .72), gc, top=(.7, 1))
        if extra == "brake":
            k.box((0, gy, z0 - bl - .035), (br * 3.4, br * 2.2, .09), DARK)
        k.cyl((0, gy, z0 - bl), (0, gy, z0 - bl - .02), br * 1.0, br * 1.0, DARK, bn)
    top = {"riveted": .225, "cast": .235, "dome": .19, "boxy": .24, "small": .205, "wedge": .23, "flat": .18}[style]
    # Nation panel on the roof
    k.box((-tw * .12, top + .004, tz + .10), (.10, .006, .16), "#FFFFFF", tint=True)
    if extra in ("atgm", "drones"):
        for s in (-1, 1):
            k.box((s * (tw + .10), .15, .04), (.15, .15, .42), dark)
            for ix in (-1, 1):
                for iy in (-1, 1):
                    k.cyl((s * (tw + .10) + ix * .035, .15 + iy * .035, -.17), (s * (tw + .10) + ix * .035, .15 + iy * .035, -.182), .026, .026, "#1C1F21" if extra == "atgm" else CYAN, 8)
    if d:
        if style != "flat":
            k.cyl((tw * .42, top - .02, tz), (tw * .42, top + .045, tz), .085, .075, lite, 12)
            k.cyl((tw * .42, top + .045, tz), (tw * .42, top + .055, tz), .06, .055, dark, 12)
            k.cyl((tw * .42, top + .10, tz - .02), (tw * .42, top + .10, tz - .28), .010, .008, DARK, 6)
            k.box((tw * .42, top + .10, tz + .01), (.03, .045, .10), DARK)
            k.cyl((-tw * .45, top - .02, tz - .04), (-tw * .45, top + .02, tz - .04), .065, .06, dark, 10)
        k.box((-tw * .40, top + .03, -.12), (.085, .06, .09), dark, top=(.9, .8))
        k.box((-tw * .40, top + .034, -.168), (.06, .035, .01), GLASS_C, GLASS)
        if style in ("wedge", "boxy", "dome", "cast"):
            for s in (-1, 1):
                for i in range(4):
                    k.cyl((s * tw * .92, .13, -.10 + i * .045), (s * (tw * .92 + .06), .165, -.13 + i * .045), .015, .015, DARK, 6)
        if style in ("wedge", "boxy"):
            for y in (.09, .14, .19):
                k.box((0, y, .66 if style == "wedge" else .575), (.58, .010, .010), DARK)
            for i in range(5):
                k.box((-.28 + i * .14, .14, .655 if style == "wedge" else .57), (.010, .11, .010), DARK)
            k.box((.10, .14, .62 if style == "wedge" else .54), (.26, .09, .06), CANVAS)
        k.cyl((-tw * .6, top - .02, tz + .26), (-tw * .6, top + .42, tz + .28), .006, .003, DARK, 5)


# ------------------------------------------------------------- aircraft
def roundel(k, x, y, z, r, d=True):
    k.cyl((x, y, z), (x, y + .004, z), r, r, "#FFFFFF", 12 if d else 6, tint=True)


def gear(k, x, z, h, r=.05, y0=0.0):
    """Leg from the wheel up to h. y0 lifts the wheel, for tail wheels that only touch once the aircraft sits back."""
    k.cyl((x, y0 + r, z), (x, h, z), .014, .020, STEEL, 6, METAL)
    k.cyl((x - .024, y0 + r, z), (x + .024, y0 + r, z), r, r, RUBBER, 10)
    k.cyl((x - .028, y0 + r, z), (x + .028, y0 + r, z), r * .5, r * .5, "#C9CED2", 8)


# Fuselage centre above the ground: as low as the propeller or the heaviest store allows.
STAND = {"af_wooden_monocoque": .31, "af_aluminum_fighter": .31, "af_e1_twin_boom": .345, "af_e1_heavy_bomber": .315, "af_autonomous_drone": .30, "af_e3_hypersonic_frame": .315}
# Tail-wheel aircraft sit back on the ground: (degrees nose up, z of the main wheels)
STANCE = {"af_wooden_monocoque": (9, -.28), "af_aluminum_fighter": (9, -.28), "af_e1_heavy_bomber": (6, -.18)}


def canopy(k, z0, z1, w, h, y, d=True, frames=2):
    ln = z1 - z0
    k.body([(z0, w * .25, h * .1, y), (z0 + ln * .3, w * .9, h * .85, y), (z0 + ln * .55, w, h, y), (z1, w * .35, h * .2, y)], GLASS_C, 10 if d else 6, GLASS)
    if d:
        for i in range(frames):
            t = .3 + .25 * i
            zz = z0 + ln * t
            s = .92 if i == 0 else 1.0
            k.body([(zz - .008, w * s * 1.04, h * s * 1.04, y), (zz + .008, w * s * 1.04, h * s * 1.04, y)], DARK, 10)


def pair(fn):
    for s in (-1, 1):
        fn(s)


def airframe(k, aid, d=True, wheels=True, cy=None):
    """Fuselage centre height cy. Returns mounts used by engines, avionics and payload."""
    if cy is None:
        cy = STAND.get(aid, .285)
    n = 10 if d else 6
    m = {"nose": [0, cy, -.9], "tails": [[0, cy, .9]], "nacs": [[-.42, cy - .03, -.50], [.42, cy - .03, -.50]],
         "dorsal": [0, cy + .16, .25], "belly": [0, cy - .13, 0], "pylons": [[-.5, cy - .05, .05], [.5, cy - .05, .05], [-.3, cy - .05, .02], [.3, cy - .05, .02]], "r": .12}
    if aid in ("af_wooden_monocoque", "af_aluminum_fighter"):
        wood = aid == "af_wooden_monocoque"
        p = "#7C8A5E" if wood else "#B4BDC2"
        k.body([(-.80, .115, .125, cy), (-.45, .125, .15, cy), (0, .12, .16, cy), (.45, .07, .10, cy + .02), (.86, .02, .04, cy + .04)], p, n)
        k.body([(-.80, .118, .128, cy), (-.66, .124, .138, cy)], "#FFFFFF", n, tint=True)
        pair(lambda s: k.wing((s * .08, cy - .06, -.42, .50), (s * .98, cy + .02, -.30, .26), .07, p))
        pair(lambda s: k.wing((s * .03, cy + .05, .60, .24), (s * .36, cy + .05, .66, .14), .035, p))
        k.wing((cy + .05, 0, .56, .30), (cy + .32, 0, .72, .16), .035, p, vertical=True)
        k.wing((cy + .24, 0, .68, .19), (cy + .325, 0, .725, .155), .034, p, tint=True, vertical=True)
        canopy(k, -.30, .16, .075, .10, cy + .14, d, 3)
        pair(lambda s: roundel(k, s * .70, cy + .035, -.17, .085, d))
        m.update(nose=[0, cy, -.80], dorsal=[0, cy + .14, .30], tails=[[0, cy + .02, .84]])
        g = [(-.30, -.28, .055), (.30, -.28, .055), (0, .74, .025)]
    elif aid == "af_e1_twin_boom":
        p = "#8E9780"
        k.body([(-.62, .05, .06, cy), (-.45, .11, .12, cy), (0, .12, .14, cy), (.36, .04, .06, cy)], p, n)
        pair(lambda s: k.wing((s * .06, cy, -.28, .42), (s * 1.12, cy + .04, -.16, .20), .06, p))
        for s in (-1, 1):
            k.loft([[(s * .42 + math.cos(a) * w, yc + math.sin(a) * h, z) for a in [(i + .5) * math.tau / n for i in range(n)]] for z, w, h, yc in ((-.58, .085, .09, cy), (-.1, .085, .10, cy), (.88, .03, .045, cy + .03))], p)
            k.loft([[(s * .42 + dx, y, z) for dx, z in ((0, z0), (.016, z0 + c * .4), (0, z0 + c), (-.016, z0 + c * .4))] for y, z0, c in ((cy - .06, .72, .22), (cy + .30, .80, .13))], p, tint=False)
            k.box((s * .42, cy + .24, .86), (.036, .08, .14), "#FFFFFF", tint=True)
            roundel(k, s * .86, cy + .045, -.06, .08, d)
        k.box((0, cy + .05, .84), (.82, .02, .14), p)
        canopy(k, -.34, .16, .085, .11, cy + .11, d, 3)
        m.update(nose=[0, cy, -.62], nacs=[[-.42, cy, -.66], [.42, cy, -.66]], tails=[[-.42, cy + .03, .86], [.42, cy + .03, .86]], dorsal=[0, cy + .13, .22])
        g = [(-.42, -.1, .06), (.42, -.1, .06), (0, -.40, .045)]
    elif aid == "af_e1_heavy_bomber":
        p = "#77806A"
        k.body([(-1.0, .05, .06, cy), (-.86, .11, .13, cy), (-.3, .13, .16, cy), (.3, .12, .14, cy), (1.0, .035, .05, cy + .06)], p, n)
        k.body([(-1.03, .06, .07, cy), (-.88, .108, .125, cy)], GLASS_C, n, GLASS)
        pair(lambda s: k.wing((s * .08, cy + .02, -.42, .46), (s * 1.36, cy + .10, -.24, .18), .075, p))
        pair(lambda s: k.wing((s * .03, cy + .08, .72, .26), (s * .52, cy + .08, .78, .16), .035, p))
        k.wing((cy + .08, 0, .58, .44), (cy + .44, 0, .82, .20), .04, p, vertical=True)
        k.wing((cy + .32, 0, .74, .27), (cy + .445, 0, .823, .195), .042, p, tint=True, vertical=True)
        canopy(k, -.78, -.42, .085, .08, cy + .14, d, 3)
        k.body([(.05, .05, .02, cy + .15), (.12, .07, .07, cy + .16), (.2, .05, .02, cy + .15)], GLASS_C, n, GLASS)
        pair(lambda s: roundel(k, s * 1.05, cy + .10, -.10, .08, d))
        m.update(nose=[0, cy, -1.0], nacs=[[-.80, cy + .04, -.54], [-.42, cy + .03, -.62], [.42, cy + .03, -.62], [.80, cy + .04, -.54]], tails=[[0, cy + .06, 1.0]], dorsal=[0, cy + .14, .42], belly=[0, cy - .16, -.05])
        g = [(-.42, -.18, .07), (.42, -.18, .07), (0, .86, .035)]
    elif aid in ("af_swept_wing_jet", "af_e2_delta_interceptor", "af_e2_swing_wing", "af_e2_armored_cas"):
        p = {"af_swept_wing_jet": "#B9C0C2", "af_e2_delta_interceptor": "#8D9BA6", "af_e2_swing_wing": "#A3A9A6", "af_e2_armored_cas": "#6F7A66"}[aid]
        q = shade(p, .86)
        if aid == "af_swept_wing_jet":
            k.body([(-.90, .075, .08, cy), (-.6, .10, .12, cy), (0, .125, .145, cy), (.55, .11, .125, cy), (.88, .08, .085, cy)], p, n)
            k.cyl((0, cy, -.905), (0, cy, -.89), .06, .06, DARK, n)
            pair(lambda s: k.wing((s * .09, cy - .03, -.30, .46), (s * .92, cy - .01, .28, .24), .045, p))
            pair(lambda s: k.wing((s * .05, cy + .08, .58, .24), (s * .38, cy + .10, .80, .14), .025, q))
            k.wing((cy + .08, 0, .42, .42), (cy + .44, 0, .78, .18), .03, p, vertical=True)
            k.wing((cy + .32, 0, .66, .27), (cy + .445, 0, .783, .178), .032, p, tint=True, vertical=True)
            canopy(k, -.56, -.10, .07, .10, cy + .11, d)
        elif aid == "af_e2_delta_interceptor":
            k.body([(-1.10, .008, .008, cy), (-.80, .055, .055, cy), (-.40, .10, .11, cy), (.2, .12, .12, cy), (.82, .10, .10, cy)], p, n)
            pair(lambda s: k.box((s * .13, cy - .01, -.05), (.07, .15, .46), q, top=(.8, .92)))
            pair(lambda s: k.box((s * .13, cy - .01, -.285), (.05, .11, .012), DARK))
            pair(lambda s: k.wing((s * .10, cy - .04, -.28, 1.02), (s * .82, cy - .05, .60, .14), .035, p))
            pair(lambda s: k.wing((s * .12, cy + .05, -.44, .18), (s * .34, cy + .06, -.32, .07), .02, q))
            k.wing((cy + .07, 0, .30, .48), (cy + .46, 0, .70, .17), .028, p, vertical=True)
            k.wing((cy + .33, 0, .57, .27), (cy + .465, 0, .705, .168), .03, p, tint=True, vertical=True)
            canopy(k, -.68, -.18, .065, .085, cy + .075, d)
            m["nose"] = [0, cy, -1.06]
        elif aid == "af_e2_swing_wing":
            k.body([(-1.08, .01, .01, cy + .02), (-.80, .07, .075, cy + .02), (-.42, .10, .12, cy + .02), (.1, .12, .12, cy), (.6, .08, .07, cy)], p, n)
            for s in (-1, 1):
                k.box((s * .17, cy - .03, .22), (.16, .17, 1.16), q, top=(.86, .94))
                k.box((s * .17, cy - .03, -.365), (.13, .13, .012), DARK)
                k.wing((s * .12, cy + .05, -.26, .52), (s * .36, cy + .05, -.04, .32), .05, p)
                k.wing((s * .34, cy + .05, -.06, .30), (s * 1.10, cy + .04, .26, .15), .035, p)
                k.wing((s * .22, cy - .03, .60, .30), (s * .54, cy - .04, .84, .14), .022, q)
                k.loft([[(s * .19 + (y - cy) * s * .12 + dx, y, z) for dx, z in ((0, z0), (.013, z0 + c * .4), (0, z0 + c), (-.013, z0 + c * .4))] for y, z0, c in ((cy + .04, .40, .38), (cy + .40, .66, .17))], p)
                k.box((s * .235, cy + .34, .755), (.03, .07, .15), "#FFFFFF", tint=True, rot=(0, 0, -s * 7))
            canopy(k, -.74, -.16, .07, .095, cy + .12, d, 3)
            m.update(nose=[0, cy + .02, -1.04], tails=[[-.17, cy - .03, .80], [.17, cy - .03, .80]])
        else:
            k.body([(-.98, .05, .07, cy - .02), (-.7, .10, .13, cy), (0, .115, .14, cy), (.5, .08, .10, cy + .02), (.92, .03, .05, cy + .04)], p, n)
            pair(lambda s: k.wing((s * .08, cy - .08, -.24, .38), (s * 1.14, cy - .02, -.18, .24), .06, p))
            pair(lambda s: k.wing((s * .02, cy + .04, .70, .24), (s * .50, cy + .04, .72, .20), .03, p))
            for s in (-1, 1):
                k.box((s * .50, cy + .13, .81), (.028, .26, .22), p, top=(1, .7))
                k.box((s * .50, cy + .22, .82), (.034, .07, .17), "#FFFFFF", tint=True)
                k.cyl((s * .21, cy + .16, .20), (s * .21, cy + .16, .60), .095, .08, q, n)
                k.cyl((s * .21, cy + .16, .195), (s * .21, cy + .16, .19), .075, .075, DARK, n)
            canopy(k, -.74, -.30, .08, .105, cy + .11, d)
            k.cyl((0, cy - .07, -.96), (0, cy - .07, -1.10), .028, .024, DARK, 7)
            m.update(nose=[0, cy - .02, -.98], tails=[[-.21, cy + .16, .60], [.21, cy + .16, .60]], dorsal=[0, cy + .13, .0])
        pair(lambda s: roundel(k, s * .62, cy + (.055 if aid == "af_e2_swing_wing" else -.012), .30 if aid != "af_e2_armored_cas" else -.04, .065, d))
        m["pylons"] = [[-.56, cy - .07, .25], [.56, cy - .07, .25], [-.36, cy - .08, .16], [.36, cy - .08, .16]]
        g = [(-.24, .22, .055), (.24, .22, .055), (0, -.56, .042)]
    elif aid == "af_autonomous_drone":
        p = "#B9BEBF"
        k.body([(-.80, .05, .05, cy + .02), (-.62, .10, .12, cy + .03), (-.3, .075, .08, cy), (.4, .07, .075, cy), (.72, .05, .055, cy)], p, n)
        pair(lambda s: k.wing((s * .05, cy, -.18, .24), (s * 1.34, cy + .05, -.10, .11), .035, p))
        for s in (-1, 1):
            k.loft([[(s * (.04 + t * .34) + dx, cy + .02 + t * .30, z) for dx, z in ((0, z0), (.012, z0 + c * .4), (0, z0 + c), (-.012, z0 + c * .4))] for t, z0, c in ((0, .46, .22), (1, .60, .12))], p)
            k.box((s * .31, cy + .27, .67), (.09, .012, .10), "#FFFFFF", tint=True, rot=(0, 0, s * 41))
            roundel(k, s * .95, cy + .05, -.06, .05, d)
        k.cyl((0, cy - .09, -.60), (0, cy - .15, -.60), .05, .035, DARK, 10, GLASS)
        m.update(nose=[0, cy + .02, -.80], tails=[[0, cy, .72]], dorsal=[0, cy + .08, .1], pylons=[[-.42, cy - .05, -.04], [.42, cy - .05, -.04], [-.66, cy - .04, -.04], [.66, cy - .04, -.04]])
        g = [(-.22, .10, .04), (.22, .10, .04), (0, -.52, .035)]
    elif aid == "af_e3_stealth_5gen":
        p, q = "#79838B", "#69737B"
        k.loft([[(-w, cy - .01, z), (-w * .55, cy + h, z), (w * .55, cy + h, z), (w, cy - .01, z), (w * .6, cy - hb, z), (-w * .6, cy - hb, z)] for z, w, h, hb in ((-1.04, .004, .004, .004), (-.72, .10, .06, .05), (-.36, .20, .10, .09), (.2, .27, .12, .10), (.72, .22, .08, .07))], p)
        for s in (-1, 1):
            k.box((s * .20, cy - .03, -.36), (.12, .11, .02), DARK, rot=(0, s * 18, 0))
            k.wing((s * .22, cy, -.22, .84), (s * .82, cy - .01, .30, .22), .04, p)
            k.wing((s * .18, cy - .01, .60, .36), (s * .50, cy - .02, .78, .16), .025, q)
            k.loft([[(s * (.18 + t * .15) + dx, cy + .07 + t * .30, z) for dx, z in ((0, z0), (.013, z0 + c * .4), (0, z0 + c), (-.013, z0 + c * .4))] for t, z0, c in ((0, .34, .38), (1, .58, .17))], p)
            k.box((s * .315, cy + .33, .665), (.03, .06, .15), "#FFFFFF", tint=True, rot=(0, 0, -s * 27))
            roundel(k, s * .54, cy + .014, .32, .055, d)
        k.body([(-.66, .02, .01, cy + .07), (-.48, .07, .085, cy + .08), (-.30, .075, .09, cy + .09), (-.02, .03, .02, cy + .11)], "#B98A3A", n, GLASS)
        m.update(nose=[0, cy, -1.0], tails=[[-.10, cy, .74], [.10, cy, .74]], dorsal=[0, cy + .12, .12], pylons=[[-.50, cy - .05, .22], [.50, cy - .05, .22], [-.12, cy - .11, .05], [.12, cy - .11, .05]])
        g = [(-.24, .22, .05), (.24, .22, .05), (0, -.50, .04)]
    elif aid == "af_e3_flying_wing":
        p, q = "#5E6870", "#4F5960"
        outline = [(0, -.62), (.30, -.36), (1.22, .30), (1.12, .44), (.62, .22), (.40, .42), (.20, .28), (0, .46)]
        full = outline + [(-x, z) for x, z in reversed(outline[1:-1])]
        k.loft([[(x, cy - .035, z) for x, z in full], [(x * .985, cy + .01, z * .97 - .003) for x, z in full]], p)
        k.body([(-.58, .02, .01, cy), (-.34, .16, .10, cy + .02), (.05, .17, .10, cy + .02), (.38, .05, .02, cy)], q, n)
        canopy(k, -.46, -.14, .10, .055, cy + .085, d, 1)
        for s in (-1, 1):
            k.box((s * .26, cy + .045, -.05), (.14, .07, .32), q, top=(.6, .7))
            k.box((s * .26, cy + .045, -.205), (.11, .035, .012), DARK)
            k.box((s * .95, cy + .012, .24), (.12, .006, .08), "#FFFFFF", tint=True, rot=(0, -s * 35, 0))
        m.update(nose=[0, cy, -.60], tails=[[-.26, cy + .035, .16], [.26, cy + .035, .16]], dorsal=[0, cy + .11, .12], pylons=[[-.44, cy - .06, .02], [.44, cy - .06, .02], [-.16, cy - .06, .0], [.16, cy - .06, .0]])
        g = [(-.30, .16, .05), (.30, .16, .05), (0, -.36, .04)]
    else:  # hypersonic
        p, q = "#3F464C", "#2F3539"
        k.loft([[(-w, cy, z), (0, cy + h, z), (w, cy, z), (w * .7, cy - hb, z), (-w * .7, cy - hb, z)] for z, w, h, hb in ((-1.18, .004, .004, .004), (-.5, .14, .09, .07), (.2, .30, .14, .11), (.80, .34, .12, .10))], p)
        for s in (-1, 1):
            k.wing((s * .26, cy, -.02, .82), (s * .66, cy - .04, .58, .22), .035, q)
            k.loft([[(s * (.26 + t * .08) + dx, cy + .02 + t * .34, z) for dx, z in ((0, z0), (.016, z0 + c * .4), (0, z0 + c), (-.016, z0 + c * .4))] for t, z0, c in ((0, .34, .44), (1, .64, .18))], q)
            k.box((s * .335, cy + .31, .72), (.036, .07, .16), "#FFFFFF", tint=True, rot=(0, 0, -s * 13))
            k.box((s * .10, cy + .02, -.30), (.012, .02, .5), "#E8743B", GLOW)
        canopy(k, -.62, -.26, .055, .06, cy + .075, d, 1)
        k.box((0, cy - .14, .30), (.40, .10, .62), q, top=(1, 1.2))
        k.box((0, cy - .14, -.02), (.34, .07, .02), DARK)
        m.update(nose=[0, cy, -1.14], tails=[[-.13, cy, .82], [.13, cy, .82]], dorsal=[0, cy + .13, .2], pylons=[[-.46, cy - .06, .4], [.46, cy - .06, .4], [-.28, cy - .1, .3], [.28, cy - .1, .3]])
        g = [(-.30, .34, .05), (.30, .34, .05), (0, -.52, .04)]
    if wheels:
        deg, pivot = STANCE.get(aid, (0, 0))
        for x, z, r in g:
            gear(k, x, z, cy - .02, r, max(0, z - pivot) * math.tan(math.radians(deg)))
        if deg:
            m["stance"] = [deg, pivot]
    m["paint"] = p
    return m


PROP_ENGINES = {"aeng_piston_prop": (3, .30, "#5D6468"), "aeng_twin_radial": (3, .27, "#4C5256"), "aeng_e1_inline_v12": (4, .31, "#6B7276"),
                "aeng_e2_turboprop_long": (6, .30, "#7C858A"), "aeng_e3_silent_drone_fan": (5, .22, "#50585D")}


def propeller(k, blades, r):
    k.cyl((0, 0, .0), (0, 0, -.05), .045, .04, "#FFFFFF", 10, tint=True)
    k.cyl((0, 0, -.05), (0, 0, -.11), .04, .008, "#FFFFFF", 10, tint=True)
    for i in range(blades):
        a = i * math.tau / blades
        c, s = math.cos(a), math.sin(a)
        ring = []
        for rr, w in ((.03, .018), (r * .55, .034), (r, .016)):
            ring.append([(c * rr - s * w, s * rr + c * w, -.03), (c * rr + s * w, s * rr - c * w, -.022), (c * rr + s * w, s * rr - c * w, -.034), (c * rr - s * w, s * rr + c * w, -.042)])
        k.loft(ring[:2], "#2B2E30")
        k.loft(ring[1:], "#2B2E30")


def nacelle(k, eid, on_wing):
    """Origin at the propeller plane; body extends to +Z."""
    col = PROP_ENGINES[eid][2]
    if on_wing:
        k.body([(0, .085, .085, 0), (.16, .09, .095, 0), (.52, .03, .04, 0)], col, 10)
    k.cyl((0, 0, .0), (0, 0, .14), .10 if "radial" in eid else .085, .115 if not on_wing else .092, col, 12)
    k.cyl((0, 0, -.002), (0, 0, .004), .08, .08, "#1D2022", 12)
    if "inline" in eid or "piston" in eid:
        for s in (-1, 1):
            for i in range(5):
                k.box((s * .105, .035, .06 + i * .045), (.03, .02, .026), "#6B4F3C")
    if "turboprop" in eid:
        k.box((0, -.09, .06), (.08, .05, .14), "#6B7479")


def nozzle(k, eid):
    """Origin at the end of the fuselage, exhaust towards +Z."""
    glow = {"aeng_e1_early_jet": AMBER, "aeng_afterburner_jet": "#FF8A3C", "aeng_e2_twin_turbofan": AMBER, "aeng_e2_vtol_nozzle": AMBER,
            "aeng_vector_turbofan": CYAN, "aeng_e3_adaptive_cycle": CYAN, "aeng_e3_scramjet": "#8C7BFF"}[eid]
    if eid in ("aeng_vector_turbofan", "aeng_e3_adaptive_cycle"):
        k.hull([(-.06, .085, .085, -.065, .065), (.12, .075, .075, -.035, .035)], "#4B5359")
        k.box((0, 0, .122), (.125, .045, .008), glow, GLOW)
        if "adaptive" in eid:  # third-stream ducts around the nozzle
            for s in (-1, 1):
                k.box((0, s * .078, .02), (.12, .022, .15), "#7C868D", top=(.8, .8))
                k.box((0, s * .078, .097), (.09, .010, .006), AMBER, GLOW)
    elif eid == "aeng_e3_scramjet":
        k.hull([(-.10, .10, .10, -.08, .08), (.14, .12, .12, -.09, .09)], "#33393E")
        k.box((0, 0, .142), (.20, .14, .008), glow, GLOW)
    else:
        r = .095 if "early" not in eid else .075
        k.cyl((0, 0, -.06), (0, 0, .06), r, r * .98, "#5B6267", 12, METAL)
        k.cyl((0, 0, .06), (0, 0, .14), r * .96, r * .76, "#3C4246", 12, METAL)
        k.cyl((0, 0, .14), (0, 0, .146), r * .64, r * .5, glow, 12, GLOW)
        if eid == "aeng_e2_vtol_nozzle":
            for s in (-1, 1):
                k.cyl((s * .10, -.02, -.50), (s * .17, -.10, -.46), .045, .038, "#3C4246", 8)


def avionics(k, vid):
    """Origin on the fuselage spine."""
    if vid == "aav_optical_sight":
        k.cyl((0, -.03, 0), (0, .13, .03), .008, .004, DARK, 5)
    elif vid == "aav_early_radar":
        k.cyl((0, -.03, 0), (0, .10, 0), .010, .008, STEEL, 6)
        for i in range(3):
            k.box((0, .10, -.05 + i * .05), (.16 - i * .03, .008, .008), STEEL, METAL)
        k.box((0, .10, 0), (.008, .008, .13), STEEL, METAL)
    elif vid == "aav_e1_gyro_bombsight":
        k.body([(-.10, .02, .01, 0), (0, .06, .06, .01), (.10, .02, .01, 0)], GLASS_C, 10, GLASS)
    elif vid == "aav_e1_night_nav":
        k.body([(-.09, .01, .01, .05), (0, .035, .04, .05), (.10, .01, .01, .05)], "#D7DBDD", 8)
        k.cyl((0, -.02, 0), (0, .03, 0), .012, .012, DARK, 6)
    elif vid == "aav_doppler_ew":
        for z in (-.10, .06):
            k.wing((-.02, 0, z, .08), (.10, 0, z + .04, .04), .014, "#E3E6E8", vertical=True)
    elif vid == "aav_e2_hud_firecontrol":
        k.body([(-.24, .035, .02, .0), (-.10, .055, .045, .0), (.18, .04, .02, .0)], "#6F797F", 8)
        k.wing((.02, 0, .0, .08), (.11, 0, .04, .04), .014, "#E3E6E8", vertical=True)
    elif vid == "aav_e2_awacs_link":
        for s in (-1, 1):
            k.cyl((s * .04, -.03, .02), (s * .02, .16, 0), .014, .012, STEEL, 6)
        k.cyl((0, .16, 0), (0, .19, 0), .30, .34, "#D9DEE1", 16)
        k.cyl((0, .19, 0), (0, .215, 0), .34, .26, "#C6CDD1", 16)
        k.box((0, .218, 0), (.08, .006, .46), "#FFFFFF", tint=True)
    elif vid == "aav_e2_ecm_jammer":
        k.body([(-.20, .008, .008, .06), (-.12, .035, .035, .06), (.14, .035, .035, .06), (.22, .01, .01, .06)], "#5F696F", 8)
        k.box((0, .02, .0), (.02, .06, .14), "#6F797F")
    elif vid == "aav_stealth_aesa":
        k.box((0, .008, 0), (.12, .02, .30), "#4E585E", top=(.6, .8))
        k.box((0, .021, 0), (.04, .006, .20), CYAN, GLOW)
    elif vid == "aav_e3_ai_copilot":
        k.body([(-.12, .02, .01, .01), (0, .055, .04, .015), (.12, .02, .01, .01)], "#3E474D", 8)
        k.box((0, .055, 0), (.03, .008, .06), "#8CFF9E", GLOW)
    elif vid == "aav_e3_quantum_radar":
        for z in (-.12, .04, .18):
            k.cyl((0, -.01, z), (0, .035, z), .045, .03, "#C9A24A", 8, GLASS)
    elif vid == "aav_e3_orbital_datalink":
        k.cyl((0, -.02, 0), (0, .05, 0), .02, .02, STEEL, 6)
        k.cyl((0, .05, 0), (0, .09, -.03), .03, .10, "#D9DEE1", 12)
        k.cyl((0, .085, -.027), (0, .13, -.055), .008, .008, DARK, 5)


def store(k, pid):
    """A single store hanging from a pylon at the origin."""
    k.box((0, .0, 0), (.018, .06, .12), "#6F777B")
    if pid == "apay_autocannon_20mm":
        k.box((0, -.02, .0), (.05, .05, .20), "#5D6468", top=(.8, .8))
        for s in (-1, 1):
            k.cyl((s * .014, -.02, -.10), (s * .014, -.02, -.30), .009, .007, DARK, 6)
        return
    if pid == "apay_e3_internal_stealth_bay":
        k.box((0, .012, .0), (.16, .03, .36), "#4E585E", top=(1.1, 1.05))
        k.cyl((0, -.02, -.14), (0, -.02, .14), .018, .018, "#D7DBDD", 8)
        return
    if pid == "apay_e1_rockets_cas":
        for x in (-.03, .03):
            for y in (-.05, -.015):
                k.cyl((x, y, -.16), (x, y, .12), .012, .012, "#8A9168", 6)
                k.cyl((x, y, -.16), (x, y, -.20), .012, .002, "#B5402E", 6)
        return
    if pid == "apay_e3_directed_laser":
        k.body([(-.16, .03, .03, -.06), (.0, .05, .05, -.06), (.18, .02, .02, -.06)], "#D7DBDD", 8)
        k.cyl((0, -.06, -.16), (0, -.06, -.175), .026, .026, "#FF5470", 8, GLOW)
        return
    if pid == "apay_e3_loitering_swarm":
        k.box((0, -.05, 0), (.10, .08, .30), "#4E585E")
        for x in (-.025, .025):
            for y in (-.068, -.03):
                k.cyl((x, y, -.15), (x, y, -.156), .016, .016, "#FFB347", 6, GLOW)
        return
    # (length, radius, body, nose)
    L, r, c, nc = {"apay_heavy_bombs": (.32, .048, "#6D7454", "#6D7454"), "apay_e1_torpedo_bay": (.56, .042, "#8C959A", "#B5402E"),
                   "apay_ir_missiles": (.36, .017, "#E6E9EA", "#4A5257"), "apay_e2_bvr_radar_missiles": (.46, .021, "#E6E9EA", "#C9CED1"),
                   "apay_e2_laser_bombs": (.38, .038, "#77806A", GLASS_C), "apay_e2_antiship_exocet": (.50, .034, "#D3D8DA", "#3C4246"),
                   "apay_guided_hypersonic": (.58, .030, "#C7CCCE", "#B5402E")}[pid]
    y = -.03 - r
    k.cyl((0, y, -L * .34), (0, y, L * .5), r, r * .9, c, 8)
    k.cyl((0, y, -L * .34), (0, y, -L * .5), r, r * .2, nc, 8)
    for a in (45, 135):
        dx, dy = math.cos(math.radians(a)) * r * 5, math.sin(math.radians(a)) * r * 5
        k.box((0, y, L * .43), (r * 5, .006, L * .13), c, rot=(0, 0, a))


def airliner(k, d=True, cy=.18):
    n = 12 if d else 7
    w = "#EDEFF0"
    k.body([(-1.0, .02, .02, cy - .02), (-.90, .08, .08, cy - .01), (-.70, .115, .12, cy), (.52, .115, .12, cy), (.82, .06, .07, cy + .04), (1.02, .012, .02, cy + .07)], w, n)
    k.body([(-.55, .119, .02, cy + .025), (.5, .119, .02, cy + .025)], "#FFFFFF", 6, tint=True)
    k.box((0, cy + .055, -.875), (.12, .035, .05), "#25323F", GLASS, top=(.8, .6))
    for s in (-1, 1):
        k.wing((s * .08, cy - .06, -.28, .46), (s * 1.02, cy + .02, .28, .13), .05, "#D3D8DB")
        k.wing((s * .04, cy + .05, .68, .26), (s * .40, cy + .07, .90, .11), .025, "#D3D8DB")
        k.box((s * 1.02, cy + .06, .36), (.014, .09, .10), "#FFFFFF", tint=True, top=(1, .6))
        k.cyl((s * .36, cy - .13, -.24), (s * .36, cy - .13, .04), .062, .05, "#E3E6E8", 10 if d else 6)
        k.cyl((s * .36, cy - .13, -.243), (s * .36, cy - .13, -.247), .05, .05, DARK, 10 if d else 6)
        k.box((s * .36, cy - .06, -.06), (.02, .06, .20), "#C9CED1")
        if d:
            for i in range(16):
                k.box((s * .114, cy + .045, -.62 + i * .068), (.008, .02, .026), "#2C3947", GLASS)
    k.wing((cy + .09, 0, .56, .42), (cy + .46, 0, .86, .17), .035, w, tint=True, vertical=True)


def helicopter(k, d=True, cy=.16, col="#4B5545"):
    n = 8 if d else 6
    k.body([(-.46, .03, .03, cy - .02), (-.34, .09, .10, cy), (-.05, .11, .13, cy + .01), (.18, .08, .09, cy + .03), (.78, .02, .025, cy + .07)], col, n)
    k.body([(-.44, .03, .02, cy + .02), (-.30, .085, .08, cy + .04), (-.12, .09, .07, cy + .06)], GLASS_C, n, GLASS)
    k.wing((cy + .04, 0, .68, .16), (cy + .26, 0, .80, .08), .02, col, vertical=True)
    k.cyl((0, cy + .1, -.02), (0, cy + .21, -.02), .02, .016, DARK, 6)
    for a in (20, 110):
        k.box((0, cy + .21, -.02), (1.24, .010, .045), "#2A2D2F", rot=(0, a, 0))
    for s in (-1, 1):
        k.box((s * .10, .012, -.05), (.018, .018, .46), DARK)
        k.box((s * .16, cy - .02, .0), (.16, .02, .09), col)


def truck(k, col, cargo):
    """0.5 long utility truck, wheels on y=0."""
    k.box((0, .085, 0), (.17, .03, .50), DARK)
    k.box((0, .16, -.17), (.18, .13, .15), col, top=(.92, .74))
    k.box((0, .185, -.236), (.15, .055, .01), GLASS_C, GLASS, rot=(14, 0, 0))
    k.box((0, .19, .085), (.19, .17, .32), cargo, top=(.86, 1))
    for s in (-1, 1):
        for z in (-.16, .07, .17):
            k.cyl((s * .07, .05, z), (s * .10, .05, z), .05, .05, RUBBER, 8)
