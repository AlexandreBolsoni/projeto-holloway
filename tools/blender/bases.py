"""Map installations and the workshop hangar bay.

Map installations keep the footprints used by the route planner:
airbase 0.28 x 0.34, depot 0.24 x 0.25, shipyard 0.22 x 0.29 (land side Z < 0).
They are designed to read from directly above: bright roofs, painted ground, clear outlines.
Each returns three kits: core (always visible), regional and tactical (revealed by zoom).
"""
import math
from lowpoly_kit import GLASS, GLOW, METAL, Kit, shade
from ships import small_jet, warship
import vehicles as V

CONCRETE, ASPHALT, WHITE, YELLOW = "#B4B0A8", "#46484C", "#F4F4EF", "#F0C22E"
WALL, ROOF, STEEL_BLUE, SAND = "#E4DED3", "#F0EEE8", "#7FA0AE", "#CFA783"
GRASS, GRASS_2 = "#7F9160", "#8A9B69"
ORANGE, GREEN, BRICK, CREAM = "#E8531F", "#8FCBA4", "#A8503A", "#EADBB4"


def gable(k, x, z, w, l, eave, ridge, wall, roof, d, axis="z", skylights=4, door=None, over=.004):
    """Gable building with roof overhang. The ridge runs along `axis`; door is on -X (axis z) or -Z (axis x)."""
    b = .008
    k.at(x, b, z, 1.0, 0 if axis == "z" else 90)
    k.extrude_z([(-w / 2, 0), (w / 2, 0), (w / 2, eave), (0, ridge), (-w / 2, eave)], -l / 2, l / 2, wall)
    t = .004
    sl = (ridge - eave) / (w / 2)
    for s in (-1, 1):
        ox = w / 2 + over
        prof = [(0, ridge + t), (s * ox, ridge - sl * ox + t), (s * ox, ridge - sl * ox - .001), (0, ridge - .001)]
        k.extrude_z(prof, -l / 2 - over, l / 2 + over, roof)
        ang = math.degrees(math.atan(sl))
        if d:
            for i in range(skylights):
                zz = -l / 2 + l * (i + .5) / skylights
                k.box((s * w * .27, ridge - sl * w * .27 + t + .0008, zz), (w * .30, .002, l / skylights * .28), "#5B7381", GLASS, rot=(0, 0, -s * ang))
    if d:
        k.box((0, ridge + t, 0), (.006, .003, l + over * 2), shade(roof, .82))
        n = max(3, int(l / .022))
        for s in (-1, 1):
            for i in range(n):
                k.box((s * w / 2, eave / 2, -l / 2 + l * (i + .5) / n), (.0022, eave, .0025), shade(wall, .74))
    if door:
        dw, dh = door
        k.box((-w / 2 - .0006, dh / 2, 0), (.003, dh, dw), "#2A2E31")
        k.box((-w / 2 - .003, dh + .0016, 0), (.006, .0032, dw + .008), YELLOW)
    k.at()


def gable_front(k, x, z, w, l, eave, ridge, wall, roof, d, skylights=5, bays=1):
    """Hangar opening towards +Z, with a deep dark doorway."""
    gable(k, x, z, w, l, eave, ridge, wall, roof, d, "z", skylights)
    k.at(x, .008, z)
    bw = (w - .012) / bays
    for i in range(bays):
        cx = -w / 2 + .006 + bw * (i + .5)
        k.box((cx, eave * .45, l / 2 + .0008), (bw * .86, eave * .9, .003), "#2B3034")
        if d:
            k.box((cx, eave * .93, l / 2 + .0022), (bw * .88, .0035, .003), YELLOW)
            for s in (-1, 1):
                k.box((cx + s * bw * .36, eave * .44, l / 2 + .0022), (bw * .10, eave * .88, .002), shade(wall, .86))
    k.at()


def tower(k, x, z, h, d, col=SAND):
    n = 8
    k.cyl((x, .008, z), (x, h * .74, z), .017, .013, col, n)
    k.cyl((x, h * .74, z), (x, h * .79, z), .015, .025, shade(col, .92), n)
    k.cyl((x, h * .79, z), (x, h * .90, z), .023, .027, "#3E5B6E", n, GLASS)
    k.cyl((x, h * .90, z), (x, h * .94, z), .030, .028, shade(col, 1.08), n)
    k.cyl((x, h * .94, z), (x, h * .99, z), .012, .012, shade(col, .92), n)
    if d:
        for i in range(n):
            a = (i + .5) * math.tau / n
            k.cyl((x + math.cos(a) * .0235, h * .79, z + math.sin(a) * .0235), (x + math.cos(a) * .0275, h * .90, z + math.sin(a) * .0275), .0014, .0014, WHITE, 4)
        k.cyl((x, h * .99, z), (x, h * 1.12, z), .0014, .0008, "#D2452F", 4)
        for y in (.25, .45, .62):
            k.box((x, h * y, z + .0155), (.007, .008, .002), "#3E5B6E", GLASS)


def container(k, x, z, col, yaw=0, y=.008):
    k.at(x, y, z, 1, yaw)
    k.box((0, .007, 0), (.013, .014, .032), col)
    k.box((0, .0145, 0), (.010, .001, .029), shade(col, 1.15))
    k.at()


def crates(k, x, z, cols):
    for i, c in enumerate(cols):
        k.box((x + (i % 2) * .011, .013 + (i // 2) * .010, z + (i % 3) * .004), (.010, .010, .010), c)


def light_pole(k, x, z):
    k.cyl((x, .008, z), (x, .062, z), .0012, .001, "#5B6165", 4)
    k.box((x, .062, z), (.012, .002, .003), "#FFF1C9", GLOW)


def hatch(k, x, z, w, l, yaw=0):
    k.at(x, .0088, z, 1, yaw)
    for a, b, c, e in ((0, -l / 2, w, .0014), (0, l / 2, w, .0014), (-w / 2, 0, .0014, l), (w / 2, 0, .0014, l)):
        k.box((a, 0, b), (c, .0008, e), YELLOW)
    n = 5
    for i in range(n):
        k.box((-w / 2 + w * (i + .5) / n, 0, 0), (.0016, .0008, l * .92), YELLOW, rot=(0, 28, 0))
    k.at()


def airbase(d=True):
    c, r, t = Kit(), Kit(), Kit()
    c.box((0, .004, 0), (.28, .008, .34), CONCRETE)
    # Runway on the left, parallel taxiway and connectors
    c.box((-.092, .0083, 0), (.066, .0010, .336), ASPHALT)
    c.box((-.026, .0081, 0), (.024, .0010, .30), "#5A5C60")
    for z in (-.135, -.01, .135):
        c.box((-.048, .0081, z), (.030, .0010, .022), "#5A5C60")
    # Grass between the runway and the taxiway, and around the field
    for z0, z1 in ((-.123, -.022), (.002, .123)):
        c.box((-.048, .0082, (z0 + z1) / 2), (.019, .0010, z1 - z0), GRASS)
    c.box((-.1325, .0082, 0), (.012, .0010, .336), GRASS)
    c.box((-.006, .0082, -.161), (.040, .0010, .014), GRASS_2)
    # Apron slab in a lighter tone, with joints
    for i in range(4 if d else 1):
        n = 4 if d else 1
        c.box((.062, .0081, -.166 + .332 * (i + .5) / n), (.146, .0010, .332 / n - (.0016 if d else 0)), "#C2BEB5")
    # Two large hangars facing the apron, one maintenance shed and the terminal
    gable_front(c, .083, -.112, .096, .084, .034, .054, WALL, ROOF, d, 5, 2)
    gable_front(c, .092, .022, .078, .062, .028, .044, "#D7DEE0", STEEL_BLUE, d, 4, 1)
    c.box((.108, .020, .118), (.050, .024, .058), "#EFE9DC")
    c.box((.108, .036, .108), (.038, .010, .030), "#E2DACA")
    c.box((.052, .017, .146), (.040, .018, .032), "#E2DACA")
    tower(c, .050, .146, .105, d)
    if d:
        for x, z, h, q in ((.083, -.112, .054, .096), (.092, .022, .044, .078)):
            for i in range(3):
                c.box((x, .008 + h + .005, z - .024 + i * .024), (.007, .006, .007), "#8C979C")
        for i in range(3):
            c.box((.096 + i * .012, .0425, .104), (.007, .004, .010), "#8C979C")
    # Regional: runway paint
    for i in range(7 if d else 4):
        r.box((-.092, .0092, -.096 + i * .192 / (6 if d else 3)), (.0030, .0010, .016), WHITE)
    for s in (-1, 1):
        for i in range(6 if d else 3):
            q = 5 if d else 2
            r.box((-.092 - .025 + i * .050 / q, .0092, s * .150), (.0048, .0010, .024), WHITE)
        r.box((-.092 + s * .0305, .0092, 0), (.0014, .0010, .330), WHITE)
        for i in (-1, 1):
            r.box((-.092 + i * .011, .0092, s * .108), (.0060, .0010, .016), WHITE)
    r.box((-.026, .0092, 0), (.0018, .0010, .290), YELLOW)
    for z in (-.135, -.01, .135):
        r.box((-.050, .0092, z), (.046, .0010, .0018), YELLOW)
    for z in (-.055, .066):
        r.box((.018, .0090, z), (.088, .0010, .0018), YELLOW)
    r.box((.083, .0092, -.050), (.0018, .0010, .030), YELLOW)
    # Helipad with a faction-coloured disc
    r.cyl((.018, .0084, .104), (.018, .0092, .104), .024, .024, WHITE, 16 if d else 8)
    r.cyl((.018, .0092, .104), (.018, .0094, .104), .022, .022, "#5A5C60", 16 if d else 8)
    r.cyl((.018, .0094, .104), (.018, .0097, .104), .017, .017, WHITE, 16 if d else 8, tint=True)
    r.box((.108, .0325, .136), (.046, .0012, .012), WHITE, tint=True)
    # Tactical: parked aircraft, vehicles, cargo
    if d:
        small_jet(t, .011, .015, -.126, 0, .034)
        small_jet(t, .011, .015, -.062, 0, .034)
        small_jet(t, .062, .015, -.040, 90, .034)
        small_jet(t, .013, .015, .038, 0, .034)
        t.at(-.092, .015, .060, .048, 0)
        V.airliner(t, False, .10)
        t.at(.018, .0096, .104, .030, 30)
        V.helicopter(t, True, .22)
        t.at(.078, .008, .064, .040, 90)
        V.truck(t, "#8B9272", "#6E7759")
        t.at(.030, .008, -.006, .040, 90)
        V.truck(t, "#C9A46A", "#B58F58")
        t.at()
        for i, col in enumerate(("#B9402F", "#3C78A8", "#5D7F55")):
            container(t, .118, -.048 + i * .016, col, 90)
        for z in (-.036, -.018):
            t.cyl((.052, .008, .058 + z * .9), (.052, .030, .058 + z * .9), .0085, .0085, "#E9ECEC", 10)
            t.cyl((.052, .030, .058 + z * .9), (.052, .034, .058 + z * .9), .0085, .003, "#CDD3D4", 10)
        crates(t, .062, .088, ("#3C78A8", "#4E9A6A", "#C79A52", "#3C78A8"))
        hatch(t, .046, -.022, .026, .014)
        hatch(t, .112, .074, .030, .012)
        for x, z in ((.008, -.150), (.008, -.020), (.132, .160)):
            light_pole(t, x, z)
        # Radar mast by the runway end
        for x, z in ((-.004, .152), (.004, .152), (0, .160)):
            t.cyl((x, .008, z), (0, .054, .155), .0011, .0008, "#B9402F", 4)
        t.box((0, .058, .155), (.020, .008, .002), "#D9DEDF", rot=(-10, 25, 0))
    else:
        small_jet(t, .011, .015, -.100, 0, .034)
        small_jet(t, .013, .015, .038, 0, .034)
    return c, r, t


def depot(d=True):
    c, r, t = Kit(), Kit(), Kit()
    c.box((0, .004, 0), (.24, .008, .25), "#A7A294")
    c.box((0, .0082, -.062), (.226, .0010, .108), "#6A6B69")
    gable(c, -.044, .070, .104, .100, .034, .054, "#77836A", "#C9CEC4", d, "x", 5)
    # Garage doors on the visible south side
    for i in range(3):
        c.box((-.076 + i * .032, .021, .1222), (.024, .026, .003), "#2A2E31")
    gable(c, .074, .082, .050, .070, .024, .036, "#D9CDB2", BRICK, d, "z", 3)
    c.box((.074, .016, .016), (.052, .016, .026), "#E4DED3")
    for s in (-1, 1):
        c.box((-.044, .0545, .070 + s * .022), (.026, .0016, .020), WHITE, tint=True, rot=(s * 22, 0, 0))
    if d:
        for i in range(3):
            c.box((-.074 + i * .030, .0645, .070), (.008, .006, .008), "#7B867C")
    c.box((-.112, .0082, .070), (.012, .0010, .104), GRASS)
    c.box((.036, .0082, .112), (.034, .0010, .022), GRASS_2)
    for i in range(4):
        r.box(((-.1145, -.057, .057, .1145)[i], .0092, -.070), (.0022, .0010, .078), WHITE)
    r.box((0, .0092, -.030), (.226, .0010, .0022), WHITE)
    r.box((0, .0092, -.006), (.216, .0010, .0020), YELLOW)
    r.box((.074, .0248, .016), (.044, .0014, .018), WHITE, tint=True)
    # Perimeter: low sandbag wall
    for x0, z0, x1, z1 in ((-.117, -.122, .117, -.122), (-.117, -.122, -.117, .02), (.117, -.122, .117, -.03)):
        n = 12 if d else 1
        for i in range(n):
            f = (i + .5) / n
            sx, sz = abs(x1 - x0) / n, abs(z1 - z0) / n
            r.box((x0 + (x1 - x0) * f, .012, z0 + (z1 - z0) * f), (max(.005, sx * .93), .008, max(.005, sz * .93)), "#C9B28A")
    if d:
        for i, x in enumerate((-.086, .086)):
            t.at(x, .0088, -.070, .044, 0)
            V.chassis(t, "ch_mbt_composite", False)
            t.at(x, .0088 + .43 * .044, -.072, .044, 0)
            V.turret(t, "wpn_120mm_smoothbore", "#B8A47C", False)
        t.at(.028, .008, .014, .046, 90)
        V.truck(t, "#77836A", "#5F6B53")
        t.at()
        for i in range(3):
            container(t, .036, .050 + i * .015, ("#5D7F55", "#B9402F", "#C79A52")[i], 90)
        crates(t, .100, -.018, ("#C79A52", "#A9834A", "#C79A52", "#A9834A", "#C79A52"))
        for i in range(4):
            t.cyl((-.108 + (i % 2) * .010, .008, .004 + (i // 2) * .010), (-.108 + (i % 2) * .010, .020, .004 + (i // 2) * .010), .0042, .0042, ("#3F6E8C", "#B9402F")[i % 2], 8)
        t.cyl((.106, .008, .118), (.106, .085, .118), .002, .001, "#5B6165", 5)
        t.box((.106, .066, .118), (.018, .002, .002), "#5B6165")
        for x in (-.112, .112):
            light_pole(t, x, -.114)
    else:
        for x in (-.086, .086):
            t.box((x, .018, -.070), (.050, .018, .078), "#B8A47C")
    return c, r, t


def crane(k, x, z, h, col, yaw, d):
    """Portal crane: four splayed legs, cab and a jib."""
    k.at(x, .012, z, 1, yaw)
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.cyl((sx * .013, 0, sz * .013), (sx * .006, h * .55, sz * .006), .0026, .0020, col, 5)
    if d:
        for y in (.18, .36):
            k.box((0, h * y, 0), (.025 - y * .016, .0016, .025 - y * .016), shade(col, .86))
    k.box((0, h * .60, .002), (.018, h * .12, .022), col)
    k.box((.0095, h * .61, -.006), (.002, h * .06, .008), "#2C3947", GLASS)
    k.cyl((0, h * .66, 0), (0, h * .92, .004), .0024, .0016, col, 5)
    k.cyl((0, h * .62, -.008), (0, h * 1.02, -.066), .0034, .0016, col, 5)
    k.cyl((0, h * .92, .004), (0, h * 1.02, -.066), .0010, .0010, shade(col, .7), 4)
    k.box((0, h * .60, .020), (.012, .010, .012), "#50565A")
    k.cyl((0, h * 1.02, -.066), (0, h * .55, -.066), .0006, .0006, "#2A2E31", 4)
    k.at()


def shipyard(d=True):
    c, r, t = Kit(), Kit(), Kit()
    c.box((0, .006, -.080), (.22, .012, .125), "#A99C8B")
    # Stepped dry dock walls on both sides of the ship
    for s in (-1, 1):
        c.box((s * .080, .006, .062), (.060, .012, .165), "#A99C8B")
        c.box((s * .047, .0045, .062), (.008, .009, .165), "#8C7458")
        c.box((s * .041, .003, .062), (.008, .006, .165), "#7B654C")
    c.box((0, .0012, .062), (.080, .0024, .165), "#6E5A45")
    # Sawtooth assembly halls and office
    n = 4 if d else 2
    for i in range(n):
        x = -.092 + i * .096 / n
        w = .096 / n
        c.extrude_z([(x, .012), (x + w, .012), (x + w, .036), (x, .052)], -.138, -.058, CREAM)
        c.extrude_z([(x - .001, .0535), (x + w + .001, .0372), (x + w + .001, .0352), (x - .001, .0515)], -.140, -.056, BRICK)
        if d:
            c.box((x + w / 2, .026, -.0575), (w * .7, .010, .002), "#3B4348")
            c.box((x + w * .22, .0535 - .0163 * .22 + .0008, -.098), (w * .20, .0012, .072), GLASS_LINE, GLASS, rot=(0, 0, -34))
    c.box((.062, .030, -.118), (.070, .036, .036), "#B5604C")
    c.box((.062, .0490, -.118), (.064, .0030, .032), "#EFE6D2")
    c.box((.062, .022, -.080), (.064, .020, .026), "#EFE6D2")
    if d:
        for i in range(3):
            c.box((.044 + i * .018, .053, -.118), (.008, .005, .010), "#8C979C")
    for y in ((.022, .034) if d else (.03,)):
        c.box((.062, y, -.0995), (.062, .0045, .002), "#3B4348")
    # Warship in the dock: silhouette is part of the core
    c.at(0, .003, .066, .070, 0)
    warship(c, "sh_destroyer_missile", False)
    c.at()
    r.box((.062, .0332, -.080), (.044, .0014, .018), WHITE, tint=True)
    r.box((0, .0126, -.034), (.206, .0010, .0020), YELLOW)
    for s in (-1, 1):
        r.box((s * .054, .0126, .062), (.0016, .0010, .160), YELLOW)
    crane(r, -.078, .030, .088, ORANGE, -90, d)
    if d:
        crane(r, .080, .006, .115, GREEN, 90, d)
        crane(t, .078, .108, .082, ORANGE, 90, d)
        for i in range(4):
            container(t, -.092 + (i % 2) * .016, .086 + (i // 2) * .036, ("#3C78A8", "#B9402F", "#C79A52", "#5D7F55")[i], 0, .012)
        t.at(.030, .012, -.044, .044, 90)
        V.truck(t, "#E9ECEC", "#C9CED0")
        t.at(-.030, .012, -.044, .044, 90)
        V.truck(t, "#C9A46A", "#8A6B45")
        t.at()
        for s in (-1, 1):
            for i in range(5):
                t.cyl((s * .1045, .012, -.004 + i * .034), (s * .1045, .018, -.004 + i * .034), .0024, .003, "#2F3437", 6)
        crates(t, .084, .052, ("#C79A52", "#A9834A", "#C79A52", "#A9834A"))
        for x in (-.104, .104):
            light_pole(t, x, -.026)
    else:
        t.box((.080, .035, .02), (.016, .046, .016), GREEN)
    return c, r, t


GLASS_LINE = "#6E8894"


def marker(k):
    """Compact marker for microstates: a small tower on a round pad."""
    k.cyl((0, 0, 0), (0, .02, 0), .13, .13, CONCRETE, 10)
    k.cyl((0, .02, 0), (0, .026, 0), .11, .11, WHITE, 10, tint=True)
    k.cyl((0, .02, 0), (0, .16, 0), .036, .030, SAND, 8)
    k.cyl((0, .16, 0), (0, .20, 0), .050, .058, "#3E5B6E", 8, GLASS)
    k.cyl((0, .20, 0), (0, .22, 0), .064, .050, "#E4DED3", 8)


def hangar_bay(k):
    """Workshop interior, camera on +Z looking to -Z; floor at y = -0.12."""
    f = -.12
    wall, lower, beam = "#D9D5CA", "#67756F", "#C3C2BA"
    # Floor in slabs, with joints
    for i in range(8):
        for j in range(6):
            k.box((-4.55 + i * 1.3, f - .02, -4.6 + j * 1.5), (1.288, .04, 1.488), "#4D5A5D" if (i + j) % 2 else "#525F61")
    # Side walls with a painted lower band
    for s in (-1, 1):
        for j in range(5):
            z = -4.6 + j * 1.5
            k.box((s * 4.3, f + 1.95, z), (.16, 3.1, 1.48), wall)
            k.box((s * 4.28, f + .22, z), (.18, .44, 1.48), lower)
            k.box((s * 4.14, f + 1.75, z - .74), (.20, 3.5, .16), beam)
            k.box((s * 4.17, f + .46, z), (.03, .035, 1.48), YELLOW)
    # Back wall framing a wide open door with the airfield outside
    zb = -5.2
    for s in (-1, 1):
        k.box((s * 3.62, f + 1.95, zb), (1.40, 3.1, .16), wall)
        k.box((s * 3.62, f + .22, zb + .01), (1.40, .44, .18), lower)
        k.box((s * 2.86, f + 1.15, zb + .10), (.16, 2.3, .20), beam)
        for i in range(8):
            k.box((s * 2.86, f + .14 + i * .28, zb + .205), (.165, .14, .012), YELLOW if i % 2 else "#2C3033", rot=(0, 0, 0))
        # Sliding door leaves, partly open
        k.box((s * 2.36, f + 1.12, zb - .06), (.86, 2.24, .06), "#8FA0A3")
        for i in range(5):
            k.box((s * (2.02 + i * .17), f + 1.12, zb - .025), (.02, 2.2, .02), "#74868A")
        k.box((s * 2.36, f + 1.66, zb - .025), (.60, .22, .02), "#9CC3D6", GLASS)
    k.box((0, f + 2.95, zb), (6.0, 1.3, .16), wall)
    k.box((0, f + 2.34, zb + .10), (5.9, .16, .22), beam)
    # Outside: apron, sky backdrop, hills, runway and control tower
    k.box((0, f - .03, -9.0), (16, .04, 7.6), "#C9BC9E")
    k.box((0, f - .005, -8.2), (16, .02, 2.5), "#55585C")
    for i in range(9):
        k.box((-4 + i, f + .008, -8.2), (.46, .008, .07), WHITE)
    k.box((0, 4.0, -13.2), (30, 9, .1), "#A9CDE0", GLOW)
    for x, w, h, col in ((-4.6, 5.4, 1.25, "#A79A80"), (-.6, 5.0, .85, "#B3A68B"), (3.8, 5.6, 1.45, "#9C9079")):
        k.box((x, f + h / 2, -11.8), (w, h, 1.2), col, top=(.42, .3))
    k.cyl((1.25, f, -10.2), (1.25, f + 1.25, -10.2), .13, .10, SAND, 8)
    k.cyl((1.25, f + 1.25, -10.2), (1.25, f + 1.50, -10.2), .19, .23, "#3E5B6E", 8, GLASS)
    k.cyl((1.25, f + 1.50, -10.2), (1.25, f + 1.58, -10.2), .25, .20, "#E4DED3", 8)
    k.at(-.35, f + .01, -8.3, 1.9, -66)
    V.airliner(k, True, .25)
    for x, z in ((0, -.72), (-.15, .10), (.15, .10)):
        k.cyl((x, .05, z), (x, .16, z), .014, .014, "#8A9499", 6)
        k.cyl((x - .03, .05, z), (x + .03, .05, z), .05, .05, "#2A2C2E", 10)
    k.at()
    # Roof trusses and lamps
    for z in (-4.3, -2.6, -.9):
        k.box((0, f + 3.22, z), (8.5, .10, .14), beam)
        k.box((0, f + 2.78, z), (8.5, .07, .10), beam)
        for i in range(12):
            k.box((-3.85 + i * .7, f + 3.0, z), (.05, .52, .05), beam, rot=(0, 0, 42 if i % 2 else -42))
        for x in (-2.4, 0, 2.4):
            k.box((x, f + 2.70, z), (.95, .05, .16), "#FFF6DF", GLOW)
    # Floor paint: work bay and safety corridor
    for s in (-1, 1):
        k.box((s * 1.95, f + .004, -.4), (.05, .008, 4.6), YELLOW)
        k.box((s * 2.9, f + .004, -1.2), (.04, .008, 7.0), "#C6503A")
        for i in range(6):
            k.box((s * 2.08, f + .004, -2.55 + i * .32), (.05, .008, .34), YELLOW, rot=(0, s * 45, 0)) if i % 2 == 0 else None
    k.box((0, f + .004, -2.68), (3.95, .008, .05), YELLOW)
    # Parked fighters, tow tractor, tool cabinets, ladder, crates and barrels
    k.at(-2.75, f, -3.70, 1.35, -152)
    V.airframe(k, "af_e2_swing_wing", True)
    k.at(2.95, f, -3.85, 1.35, 150)
    V.airframe(k, "af_swept_wing_jet", True)
    k.at(-2.62, f, -1.25, 1.0, 24)
    tractor(k)
    k.at(2.75, f, -1.55, 1.0, -18)
    ladder(k)
    k.at()
    for i in range(3):
        k.box((3.92, f + .30, -.30 - i * .52), (.30, .60, .48), ("#B9402F", "#3C78A8", "#B9402F")[i])
        for j in range(4):
            k.box((3.762, f + .12 + j * .13, -.30 - i * .52), (.012, .02, .36), "#D9DEDF", METAL)
    for x, y, z, s, col in ((-3.75, 0, -.35, .42, "#6E7759"), (-3.70, 0, .10, .36, "#7F8867"), (-3.74, .42, -.30, .30, "#C79A52"), (2.55, 0, -2.35, .34, "#6E7759"), (2.86, 0, -2.30, .26, "#C79A52")):
        k.box((x, f + y + s / 2, z), (s, s, s), col)
        for q in (-1, 1):
            k.box((x, f + y + s / 2, z + q * s * .30), (s * 1.02, s * 1.02, s * .07), shade(col, .8))
    for i in range(4):
        x, z = -2.86 + (i % 2) * .24, -2.16 + (i // 2) * .24
        col = ("#3F6E8C", "#B9402F", "#3F6E8C", "#C9A24A")[i]
        k.cyl((x, f, z), (x, f + .32, z), .105, .105, col, 12)
        k.cyl((x, f + .15, z), (x, f + .17, z), .110, .110, shade(col, .8), 12)


def tractor(k):
    k.box((0, .16, 0), (.42, .16, .86), "#E4E1D8", top=(.96, .98))
    k.box((0, .27, .20), (.38, .08, .36), "#D5D1C6")
    k.box((0, .25, -.436), (.42, .05, .012), "#C6503A")
    k.box((0, .30, -.16), (.30, .07, .16), "#3A3F42")
    k.box((0, .39, -.09), (.30, .14, .04), "#3A3F42")
    k.cyl((0, .28, -.30), (0, .40, -.26), .012, .012, "#2A2C2E", 6)
    k.cyl((0, .40, -.27), (0, .405, -.25), .07, .07, "#2A2C2E", 10)
    for s in (-1, 1):
        for z in (-.27, .27):
            k.cyl((s * .15, .10, z), (s * .225, .10, z), .10, .10, "#2A2C2E", 12)
            k.cyl((s * .225, .10, z), (s * .232, .10, z), .055, .05, "#E4E1D8", 10)


def ladder(k):
    for s in (-1, 1):
        k.box((s * .20, .40, .05), (.03, .03, 1.0), "#2F78B0", rot=(46, 0, 0))
        k.cyl((s * .20, .05, -.30), (s * .20, .76, -.30), .014, .014, "#2F78B0", 6)
        k.cyl((s * .185, .05, -.30), (s * .215, .05, -.30), .05, .05, "#2A2C2E", 8)
        k.box((s * .20, .98, -.42), (.02, .02, .26), YELLOW)
        for z in (-.53, -.31):
            k.cyl((s * .20, .76, z), (s * .20, .98, z), .010, .010, YELLOW, 5)
    for i in range(6):
        k.box((0, .10 + i * .125, .36 - i * .121), (.40, .018, .09), "#C9CED0")
    k.box((0, .76, -.42), (.42, .03, .26), "#C9CED0")


# ---------------------------------------------------------------- smaller and larger installations
# Footprints: outpost .14 x .14, airstrip .12 x .24, naval_post .13 x .17 (land Z < 0), helibase .16 x .16,
# radar .13 x .13, missile_base .24 x .24, air_command .40 x .44. Small ones are drawn at a few pixels,
# so they use few, large and contrasting shapes.

def wall_ring(k, w, l, h, t, col, gate=.3):
    for s in (-1, 1):
        k.box((s * w / 2, .008 + h / 2, 0), (t, h, l), col)
        if s < 0:
            for q in (-1, 1):
                g = w * (1 - gate) / 2
                k.box((q * (w / 2 - g / 2), .008 + h / 2, s * l / 2), (g, h, t), col)
        else:
            k.box((0, .008 + h / 2, s * l / 2), (w, h, t), col)


def dome(k, x, y, z, r, col, n=10, rows=3):
    for i in range(rows):
        a0, a1 = math.pi / 2 * i / rows, math.pi / 2 * (i + 1) / rows
        k.cyl((x, y + math.sin(a0) * r, z), (x, y + math.sin(a1) * r, z), math.cos(a0) * r, max(.0005, math.cos(a1) * r), col, n)


def outpost(d=True):
    c, r, t = Kit(), Kit(), Kit()
    c.box((0, .004, 0), (.14, .008, .14), "#B9A680")
    c.box((0, .0082, -.030), (.112, .0010, .058), "#8A8172")
    wall_ring(c, .132, .132, .013, .006, "#D8C49A")
    gable(c, -.032, .034, .050, .036, .018, .030, "#77836A", "#EDE9DC", d, "x", 3)
    gable(c, .034, .034, .040, .036, .016, .026, "#C9BA94", BRICK, d, "x", 2)
    for sx, sz in ((-1, -1), (1, 1)):
        c.cyl((sx * .056, .008, sz * .056), (sx * .056, .044, sz * .056), .006, .005, "#8B6F47", 5)
        c.box((sx * .056, .048, sz * .056), (.020, .010, .020), "#EADBB4")
        c.box((sx * .056, .0545, sz * .056), (.024, .003, .024), "#5F6B53")
    r.box((-.032, .031, .034), (.022, .0020, .040), WHITE, tint=True)
    r.box((0, .0092, -.030), (.100, .0010, .0018), YELLOW)
    r.cyl((.050, .008, -.050), (.050, .066, -.050), .0012, .001, "#5B6165", 4)
    r.box((.041, .059, -.050), (.018, .012, .0012), WHITE, tint=True)
    if d:
        t.at(-.030, .0088, -.030, .034, 0)
        V.chassis(t, "ch_mbt_composite", False)
        t.at(-.030, .0088 + .43 * .034, -.031, .034, 0)
        V.turret(t, "wpn_120mm_smoothbore", "#B8A47C", False)
        t.at(.014, .008, -.028, .036, 0)
        V.truck(t, "#77836A", "#5F6B53")
        t.at()
        crates(t, .040, -.018, ("#C79A52", "#A9834A", "#C79A52", "#A9834A"))
        for i in range(3):
            t.cyl((-.056, .008, -.008 + i * .010), (-.056, .019, -.008 + i * .010), .004, .004, ("#3F6E8C", "#B9402F", "#3F6E8C")[i], 7)
    else:
        t.box((-.030, .018, -.030), (.024, .016, .044), "#B8A47C")
    return c, r, t


def airstrip(d=True):
    c, r, t = Kit(), Kit(), Kit()
    c.box((0, .004, 0), (.12, .008, .24), GRASS)
    c.box((-.030, .0083, 0), (.040, .0012, .234), ASPHALT)
    c.box((.030, .0083, .010), (.050, .0012, .140), "#C2BEB5")
    c.box((-.002, .0082, .010), (.020, .0010, .022), "#5A5C60")
    gable_front(c, .034, -.028, .044, .040, .018, .030, WALL, ROOF, d, 3, 1)
    c.box((.040, .015, .064), (.030, .014, .026), "#EFE9DC")
    c.box((.040, .0232, .064), (.034, .0024, .030), BRICK)
    tower(c, .040, .092, .056, False)
    r.box((.034, .0385, -.028), (.012, .0016, .044), WHITE, tint=True)
    for i in range(5):
        r.box((-.030, .0094, -.076 + i * .038), (.0032, .0010, .016), WHITE)
    for s in (-1, 1):
        for i in (-1, 0, 1):
            r.box((-.030 + i * .011, .0094, s * .106), (.0056, .0010, .014), WHITE)
    small_jet(t, .030, .015, .022, -90, .034)
    if d:
        small_jet(t, -.030, .015, .070, 0, .034)
        t.cyl((.052, .008, -.100), (.052, .040, -.100), .0012, .001, "#5B6165", 4)
        t.cyl((.052, .038, -.100), (.038, .035, -.106), .0045, .0020, ORANGE, 6)
        t.at(.014, .008, .062, .034, 0)
        V.truck(t, "#C9A46A", "#B58F58")
        t.at()
        crates(t, .044, .036, ("#3C78A8", "#C79A52", "#4E9A6A"))
    return c, r, t


def patrol_boat(k, x, z, yaw, s, d):
    k.at(x, .003, z, s, yaw)
    k.box((0, .10, .05), (.26, .16, .80), "#8E9AA2")
    k.box((0, .10, -.48), (.20, .15, .30), "#8E9AA2", top=(.9, .5))
    k.box((0, .186, .02), (.22, .012, .84), "#5C676E")
    k.box((0, .26, .06), (.17, .15, .28), "#DDE2E4")
    k.box((0, .30, -.085), (.15, .05, .012), "#2C3947", GLASS)
    k.cyl((0, .22, -.32), (0, .26, -.32), .06, .05, "#6B767D", 8)
    k.cyl((0, .25, -.34), (0, .27, -.52), .014, .012, "#3E464B", 5)
    if d:
        k.cyl((0, .33, .10), (0, .52, .12), .012, .008, "#5B6165", 4)
        k.box((0, .24, .32), (.14, .08, .14), "#6B767D")
    k.at()


def naval_post(d=True):
    c, r, t = Kit(), Kit(), Kit()
    c.box((0, .006, -.046), (.13, .012, .078), "#A99C8B")
    c.box((0, .0065, .034), (.018, .009, .098), "#8C7458")
    c.box((0, .0065, .074), (.070, .009, .016), "#8C7458")
    c.at(0, .004, 0)
    gable(c, -.030, -.050, .058, .044, .020, .034, CREAM, BRICK, d, "x", 3)
    c.at()
    c.box((.038, .024, -.056), (.036, .024, .034), "#B5604C")
    c.box((.038, .0372, -.056), (.040, .0024, .038), "#EFE6D2")
    patrol_boat(c, -.032, .040, 0, .072, d)
    r.box((.038, .0392, -.056), (.024, .0014, .022), WHITE, tint=True)
    r.box((0, .0124, -.014), (.120, .0010, .0020), YELLOW)
    crane(r, .044, -.016, .058, ORANGE, 180, False)
    if d:
        patrol_boat(t, .034, .044, 180, .060, d)
        for i in range(3):
            container(t, -.050 + i * .015, -.020, ("#3C78A8", "#B9402F", "#C79A52")[i], 0, .012)
        for i in range(4):
            for s in (-1, 1):
                t.cyl((s * .0095, .002, .006 + i * .018), (s * .0095, .015, .006 + i * .018), .0016, .0016, "#4B3B2B", 5)
    else:
        t.box((.034, .012, .044), (.018, .016, .050), "#8E9AA2")
    return c, r, t


def helibase(d=True):
    c, r, t = Kit(), Kit(), Kit()
    c.box((0, .004, 0), (.16, .008, .16), "#8D9A6D")
    c.box((0, .0082, -.010), (.148, .0010, .110), CONCRETE)
    gable_front(c, -.030, .056, .078, .034, .022, .034, WALL, STEEL_BLUE, d, 4, 2)
    tower(c, .056, .056, .070, d)
    n = 14 if d else 8
    for x in (-.042, .042):
        for z in (-.052, .004):
            c.cyl((x, .0084, z), (x, .0094, z), .025, .025, "#5A5C60", n)
            r.cyl((x, .0094, z), (x, .0098, z), .021, .021, WHITE, n, tint=True)
            for s in (-1, 1):
                r.box((x + s * .006, .0102, z), (.003, .0008, .018), WHITE)
            r.box((x, .0102, z), (.012, .0008, .003), WHITE)
    r.box((-.030, .0435, .056), (.030, .0014, .010), WHITE, tint=True)
    if d:
        for x, z, yaw in ((-.042, -.052, 20), (.042, .004, -30), (.042, -.052, 160)):
            t.at(x, .010, z, .032, yaw)
            V.helicopter(t, True, .22)
        t.at(0, .008, -.026, .036, 0)
        V.truck(t, "#C9A46A", "#B58F58")
        t.at()
        crates(t, .014, .050, ("#3C78A8", "#4E9A6A", "#C79A52"))
    else:
        t.box((-.042, .017, -.052), (.010, .012, .034), "#6E7759")
        t.box((.042, .017, .004), (.010, .012, .034), "#6E7759")
    return c, r, t


def radar(d=True):
    c, r, t = Kit(), Kit(), Kit()
    n = 12 if d else 8
    c.cyl((0, 0, 0), (0, .010, 0), .065, .062, "#8D9A6D", n)
    c.cyl((0, .010, 0), (0, .022, 0), .054, .046, "#A79A80", n)
    c.cyl((0, .022, 0), (0, .0235, 0), .042, .042, CONCRETE, n)
    c.cyl((-.012, .0235, -.012), (-.012, .034, -.012), .020, .019, "#D9DEDF", n)
    dome(c, -.012, .034, -.012, .021, WHITE, n, 3 if d else 2)
    c.box((.020, .032, .018), (.026, .018, .020), "#E4DED3")
    c.box((.020, .0422, .018), (.030, .0024, .024), STEEL_BLUE)
    r.cyl((-.012, .034, -.012), (-.012, .0365, -.012), .0225, .0225, WHITE, n, tint=True)
    r.box((.020, .0438, .018), (.018, .0012, .012), WHITE, tint=True)
    # Steerable dish
    r.cyl((.024, .0235, -.022), (.024, .044, -.022), .003, .0022, "#5B6165", 5)
    r.cyl((.024, .044, -.022), (.031, .055, -.030), .003, .017, "#E8ECEE", n)
    if d:
        t.cyl((-.024, .0235, .024), (-.024, .085, .024), .0022, .0010, "#D2452F", 4)
        for y in (.045, .062, .076):
            t.box((-.024, y, .024), (.014, .0018, .0018), WHITE)
        t.cyl((.031, .055, -.030), (.0355, .062, -.035), .0010, .0010, "#5B6165", 4)
        for i in range(6):
            a = i * math.tau / 6 + .3
            t.cyl((math.cos(a) * .058, .008, math.sin(a) * .058), (math.cos(a) * .058, .022, math.sin(a) * .058), .0016, .0014, "#5B6165", 4)
    else:
        t.cyl((-.024, .0235, .024), (-.024, .080, .024), .0024, .0012, "#D2452F", 4)
    return c, r, t


def missile_base(d=True):
    c, r, t = Kit(), Kit(), Kit()
    n = 12 if d else 8
    c.box((0, .004, 0), (.24, .008, .24), "#97A077")
    c.box((0, .0082, .010), (.026, .0010, .220), "#6A6B69")
    c.box((0, .0082, -.030), (.200, .0010, .022), "#6A6B69")
    wall_ring(c, .230, .230, .009, .005, "#C9C3B2")
    spots = [(x, z) for x in (-.070, .070) for z in (-.080, .020, .074)]
    for i, (x, z) in enumerate(spots):
        c.cyl((x, .008, z), (x, .014, z), .030, .027, CONCRETE, n)
        c.cyl((x, .014, z), (x, .0150, z), .0165, .0165, "#24282B", n)
        if i % 2 == 0:
            # Open silo: missile nose and slid-back hatch
            c.cyl((x, .008, z), (x, .030, z), .0095, .0090, WHITE, 8)
            c.cyl((x, .030, z), (x, .046, z), .0090, .0010, "#D2452F", 8)
            c.box((x + .026, .019, z), (.030, .007, .032), "#7C868A")
        else:
            c.box((x, .019, z), (.036, .008, .036), "#7C868A")
            r.box((x, .0236, z), (.022, .0010, .022), WHITE, tint=True)
    c.box((0, .018, -.082), (.056, .020, .040), "#77836A", top=(.82, .76))
    r.box((0, .0288, -.082), (.030, .0014, .018), WHITE, tint=True)
    for i, (x, z) in enumerate(spots):
        for s in (-1, 1):
            r.box((x, .0092, z + s * .0325), (.050, .0010, .0024), YELLOW)
    r.box((0, .0092, .060), (.0018, .0010, .100), YELLOW)
    if d:
        for z, yaw in ((.040, 0), (.088, 0)):
            t.at(0, .008, z, .046, yaw)
            V.truck(t, "#6E7759", "#5F6B53")
        t.at()
        t.cyl((.030, .008, -.106), (.030, .070, -.106), .0018, .001, "#D2452F", 4)
        dome(t, -.040, .008, -.106, .012, WHITE, 8, 2)
        for x, z in ((-.108, -.108), (.108, -.108), (-.108, .108), (.108, .108)):
            light_pole(t, x, z)
    else:
        t.box((0, .020, .040), (.014, .020, .040), "#6E7759")
    return c, r, t


def air_command(d=True):
    c, r, t = Kit(), Kit(), Kit()
    c.box((0, .004, 0), (.40, .008, .44), CONCRETE)
    c.box((-.158, .0081, 0), (.076, .0008, .436), GRASS)
    c.box((-.052, .0081, 0), (.036, .0008, .436), GRASS_2)
    for x in (-.158, -.098):
        c.box((x, .0085, 0), (.044, .0012, .432), ASPHALT)
    c.box((-.030, .0084, 0), (.022, .0012, .400), "#5A5C60")
    for z in (-.180, 0, .180):
        c.box((-.080, .0084, z), (.120, .0010, .020), "#5A5C60")
    for i in range(5 if d else 1):
        q = 5 if d else 1
        c.box((.092, .0082, -.216 + .432 * (i + .5) / q), (.212, .0010, .432 / q - (.0016 if d else 0)), "#C2BEB5")
    gable_front(c, .086, -.166, .100, .078, .036, .058, WALL, ROOF, d, 5, 2)
    gable_front(c, .162, -.072, .066, .070, .032, .050, "#D7DEE0", STEEL_BLUE, d, 4, 1)
    gable_front(c, .086, -.060, .066, .062, .028, .044, "#77836A", "#C9CEC4", d, 4, 1)
    # Terminal and command block
    c.box((.142, .022, .136), (.080, .028, .070), "#EFE9DC")
    c.box((.142, .041, .126), (.060, .012, .040), "#E2DACA")
    c.box((.070, .018, .186), (.050, .020, .036), "#E2DACA")
    tower(c, .068, .186, .130, d)
    dome(c, .176, .008, -.190, .020, WHITE, 10 if d else 7, 2)
    for x in (-.158, -.098):
        for i in range(8 if d else 4):
            r.box((x, .0096, -.140 + i * .280 / (7 if d else 3)), (.0030, .0010, .018), WHITE)
        for s in (-1, 1):
            for i in range(5 if d else 3):
                r.box((x - .016 + i * .032 / (4 if d else 2), .0096, s * .198), (.0044, .0010, .026), WHITE)
    r.box((-.030, .0094, 0), (.0018, .0010, .390), YELLOW)
    for z in (-.110, .010, .080):
        r.box((.050, .0092, z), (.150, .0010, .0018), YELLOW)
    r.box((.142, .0476, .126), (.036, .0014, .024), WHITE, tint=True)
    n = 16 if d else 8
    for z in (.060, .120):
        r.cyl((.022, .0086, z), (.022, .0094, z), .022, .022, "#5A5C60", n)
        r.cyl((.022, .0094, z), (.022, .0098, z), .017, .017, WHITE, n, tint=True)
    if d:
        for x, z, yaw in ((.004, -.180, 0), (.004, -.140, 0), (.004, -.100, 0), (.004, -.060, 0), (.004, -.020, 0), (.086, -.104, 180), (.120, .010, 90), (.160, .010, 90), (.086, .010, 90)):
            small_jet(t, x, .015, z, yaw, .034)
        for x, z in ((-.158, .080), (-.098, -.060)):
            t.at(x, .015, z, .048, 0)
            V.airliner(t, False, .10)
        for z, yaw in ((.060, 30), (.120, -40)):
            t.at(.022, .0098, z, .028, yaw)
            V.helicopter(t, True, .22)
        t.at(.070, .008, .060, .040, 90)
        V.truck(t, "#8B9272", "#6E7759")
        t.at(.070, .008, .090, .040, 90)
        V.truck(t, "#C9A46A", "#B58F58")
        t.at()
        for i in range(4):
            t.cyl((.106 + i * .020, .008, .190), (.106 + i * .020, .030, .190), .0085, .0085, "#E9ECEC", 10)
        for i in range(4):
            container(t, .180, .046 + i * .015, ("#B9402F", "#3C78A8", "#5D7F55", "#C79A52")[i], 90)
        for x, z in ((.010, -.206), (.010, .206), (.190, .206)):
            light_pole(t, x, z)
    else:
        for z in (-.140, -.060):
            small_jet(t, .004, .015, z, 0, .034)
    return c, r, t


INSTALLATIONS = {
    "airbase": airbase, "depot": depot, "shipyard": shipyard, "outpost": outpost, "airstrip": airstrip,
    "naval_post": naval_post, "helibase": helibase, "radar": radar, "missile_base": missile_base, "air_command": air_command,
}
