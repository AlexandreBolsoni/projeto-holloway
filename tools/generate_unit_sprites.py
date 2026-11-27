"""
Gerador offline de sprites vetoriais/PNG detalhados vistos de cima (Top-Down Military Silhouettes)
para o Mapa Cartográfico do PROJETO HOLLOWAY (res://assets/units/).

Todos os veículos apontam para o NORTE da imagem (y = 0 -> eixo -Z local no Sprite3D AXIS_Y),
permitindo rotação contínua exata na direção da rota sem distorção.
Renderiza em super-amostragem 2x (512x512 -> 256x256 RGBA) para bordas suaves e alta nitidez mobile.
"""

import math
import os
import struct
import zlib

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
UNITS_DIR = os.path.join(ROOT, "assets", "units")
os.makedirs(UNITS_DIR, exist_ok=True)

HI_SIZE = 512
OUT_SIZE = 256


def _write_png_rgba(path: str, w: int, h: int, rgba: bytearray) -> None:
    def chunk(tag: bytes, data: bytes) -> bytes:
        return (
            struct.pack("!I", len(data))
            + tag
            + data
            + struct.pack("!I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    stride = w * 4
    raw = bytearray((stride + 1) * h)
    dst = 0
    src = 0
    for _ in range(h):
        raw[dst] = 0
        dst += 1
        raw[dst : dst + stride] = rgba[src : src + stride]
        dst += stride
        src += stride

    ihdr = struct.pack("!IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 6)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


class CanvasHi:
    def __init__(self, size: int = HI_SIZE) -> None:
        self.s = size
        self.buf = bytearray(size * size * 4)

    def blend_px(self, x: int, y: int, col: tuple[int, int, int, int]) -> None:
        if not (0 <= x < self.s and 0 <= y < self.s):
            return
        sa = col[3]
        if sa <= 0:
            return
        idx = (y * self.s + x) * 4
        da = self.buf[idx + 3]
        if sa >= 255 or da == 0:
            self.buf[idx] = col[0]
            self.buf[idx + 1] = col[1]
            self.buf[idx + 2] = col[2]
            self.buf[idx + 3] = sa
            return
        a_s = sa / 255.0
        a_d = da / 255.0
        out_a = a_s + a_d * (1.0 - a_s)
        if out_a <= 1e-5:
            return
        self.buf[idx] = int((col[0] * a_s + self.buf[idx] * a_d * (1.0 - a_s)) / out_a)
        self.buf[idx + 1] = int((col[1] * a_s + self.buf[idx + 1] * a_d * (1.0 - a_s)) / out_a)
        self.buf[idx + 2] = int((col[2] * a_s + self.buf[idx + 2] * a_d * (1.0 - a_s)) / out_a)
        self.buf[idx + 3] = min(255, int(round(out_a * 255.0)))

    def fill_poly(self, pts: list[tuple[float, float]], col: tuple[int, int, int, int]) -> None:
        if len(pts) < 3:
            return
        min_y = max(0, int(math.floor(min(p[1] for p in pts))))
        max_y = min(self.s - 1, int(math.ceil(max(p[1] for p in pts))))
        n = len(pts)
        for y in range(min_y, max_y + 1):
            sy = y + 0.5
            xs: list[float] = []
            for i in range(n):
                x0, y0 = pts[i]
                x1, y1 = pts[(i + 1) % n]
                if (y0 <= sy < y1) or (y1 <= sy < y0):
                    xs.append(x0 + (sy - y0) * (x1 - x0) / (y1 - y0))
            xs.sort()
            for k in range(0, len(xs) - 1, 2):
                ix0 = max(0, int(math.ceil(xs[k] - 0.5)))
                ix1 = min(self.s - 1, int(math.floor(xs[k + 1] - 0.5)))
                for x in range(ix0, ix1 + 1):
                    self.blend_px(x, y, col)

    def fill_mirror_poly(self, half_pts: list[tuple[float, float]], col: tuple[int, int, int, int], cx: float = 256.0) -> None:
        left = [(cx - dx, y) for dx, y in half_pts]
        right = [(cx + dx, y) for dx, y in reversed(half_pts)]
        self.fill_poly(left + right, col)

    def fill_ellipse(self, cx: float, cy: float, rx: float, ry: float, col: tuple[int, int, int, int]) -> None:
        if rx <= 0 or ry <= 0:
            return
        y0 = max(0, int(math.floor(cy - ry)))
        y1 = min(self.s - 1, int(math.ceil(cy + ry)))
        for y in range(y0, y1 + 1):
            dy = (y + 0.5 - cy) / ry
            if abs(dy) >= 1.0:
                continue
            span = rx * math.sqrt(1.0 - dy * dy)
            x0 = max(0, int(math.ceil(cx - span - 0.5)))
            x1 = min(self.s - 1, int(math.floor(cx + span - 0.5)))
            for x in range(x0, x1 + 1):
                self.blend_px(x, y, col)

    def fill_rect(self, x0: float, y0: float, x1: float, y1: float, col: tuple[int, int, int, int]) -> None:
        self.fill_poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], col)

    def stroke_line(self, x0: float, y0: float, x1: float, y1: float, width: float, col: tuple[int, int, int, int]) -> None:
        dx = x1 - x0
        dy = y1 - y0
        length = math.hypot(dx, dy)
        if length < 1e-4:
            return
        nx = -dy / length * (width * 0.5)
        ny = dx / length * (width * 0.5)
        self.fill_poly([(x0 + nx, y0 + ny), (x1 + nx, y1 + ny), (x1 - nx, y1 - ny), (x0 - nx, y0 - ny)], col)

    def stroke_poly_outline(self, pts: list[tuple[float, float]], width: float, col: tuple[int, int, int, int]) -> None:
        n = len(pts)
        for i in range(n):
            self.stroke_line(pts[i][0], pts[i][1], pts[(i + 1) % n][0], pts[(i + 1) % n][1], width, col)

    def downsample_2x(self) -> bytearray:
        out = bytearray(OUT_SIZE * OUT_SIZE * 4)
        s = self.s
        b = self.buf
        for oy in range(OUT_SIZE):
            hy = oy * 2
            for ox in range(OUT_SIZE):
                hx = ox * 2
                p00 = (hy * s + hx) * 4
                p10 = p00 + 4
                p01 = ((hy + 1) * s + hx) * 4
                p11 = p01 + 4
                asum = b[p00 + 3] + b[p10 + 3] + b[p01 + 3] + b[p11 + 3]
                dst = (oy * OUT_SIZE + ox) * 4
                if asum == 0:
                    continue
                # Premultiplied-alpha box filter to prevent dark fringes
                r = (b[p00] * b[p00 + 3] + b[p10] * b[p10 + 3] + b[p01] * b[p01 + 3] + b[p11] * b[p11 + 3]) // asum
                g = (b[p00 + 1] * b[p00 + 3] + b[p10 + 1] * b[p10 + 3] + b[p01 + 1] * b[p01 + 3] + b[p11 + 1] * b[p11 + 3]) // asum
                bl = (b[p00 + 2] * b[p00 + 3] + b[p10 + 2] * b[p10 + 3] + b[p01 + 2] * b[p01 + 3] + b[p11 + 2] * b[p11 + 3]) // asum
                out[dst] = min(255, r)
                out[dst + 1] = min(255, g)
                out[dst + 2] = min(255, bl)
                out[dst + 3] = asum // 4
        return out


# Palette tokens (bright neutral base so runtime modulate tints cleanly while preserving dark outlines & glass cockpit)
OUTLINE = (16, 24, 34, 255)
HULL_LIGHT = (234, 240, 247, 255)
HULL_MID = (196, 208, 222, 255)
HULL_DARK = (132, 148, 168, 255)
STEEL_DARK = (54, 68, 84, 255)
CANOPY_OUTER = (46, 126, 152, 255)
CANOPY_GLINT = (164, 242, 255, 255)
GOLD_STRIPE = (242, 198, 98, 255)
AFTERBURNER = (255, 178, 84, 235)


def build_warship() -> bytearray:
    c = CanvasHi()
    # Outer dark silhouette hull (sharp clipper bow at y=22 -> tapered stern at y=490)
    hull_half = [
        (0, 20), (14, 48), (34, 102), (48, 176), (52, 270),
        (48, 376), (38, 454), (24, 488), (0, 492)
    ]
    c.fill_mirror_poly([(dx + 6, y) for dx, y in hull_half], OUTLINE)
    c.fill_mirror_poly(hull_half, HULL_MID)

    # Forecastle & main deck inner plating
    deck_half = [
        (0, 34), (10, 58), (27, 110), (39, 180), (42, 270),
        (39, 374), (30, 448), (18, 478), (0, 482)
    ]
    c.fill_mirror_poly(deck_half, HULL_DARK)
    fore_half = [(0, 32), (12, 60), (29, 114), (38, 178), (0, 186)]
    c.fill_mirror_poly(fore_half, HULL_LIGHT)

    # Fore & Aft Gun Turrets + Twin Barrels
    # Fore turret (pointing North)
    c.fill_rect(244, 72, 252, 122, OUTLINE)
    c.fill_rect(260, 72, 268, 122, OUTLINE)
    c.fill_rect(246, 76, 250, 120, STEEL_DARK)
    c.fill_rect(262, 76, 266, 120, STEEL_DARK)
    c.fill_ellipse(256, 134, 23, 25, OUTLINE)
    c.fill_ellipse(256, 134, 19, 21, HULL_LIGHT)

    # Secondary fore mount
    c.fill_rect(247, 152, 251, 176, STEEL_DARK)
    c.fill_rect(261, 152, 265, 176, STEEL_DARK)
    c.fill_ellipse(256, 184, 17, 17, OUTLINE)
    c.fill_ellipse(256, 184, 14, 14, HULL_MID)

    # Stepped Bridge Superstructure + Wings + Radar Mast + Smokestack
    c.fill_rect(222, 206, 290, 332, OUTLINE)
    c.fill_rect(226, 210, 286, 328, HULL_MID)
    # Bridge wings
    c.fill_rect(208, 218, 304, 244, OUTLINE)
    c.fill_rect(212, 222, 300, 240, HULL_LIGHT)
    # Upper command house & glass windows
    c.fill_rect(234, 220, 278, 266, HULL_LIGHT)
    c.fill_rect(238, 222, 274, 230, CANOPY_OUTER)
    # Radar crossbar & mast
    c.stroke_line(232, 258, 280, 258, 6.0, OUTLINE)
    c.fill_ellipse(256, 258, 8, 8, GOLD_STRIPE)
    # Raked smokestack / funnel with dark cap
    c.fill_ellipse(256, 296, 18, 26, OUTLINE)
    c.fill_ellipse(256, 296, 14, 22, HULL_LIGHT)
    c.fill_ellipse(256, 298, 9, 14, STEEL_DARK)

    # Aft twin gun turret (pointing South)
    c.fill_rect(244, 396, 252, 444, OUTLINE)
    c.fill_rect(260, 396, 268, 444, OUTLINE)
    c.fill_rect(246, 398, 250, 440, STEEL_DARK)
    c.fill_rect(262, 398, 266, 440, STEEL_DARK)
    c.fill_ellipse(256, 384, 22, 24, OUTLINE)
    c.fill_ellipse(256, 384, 18, 20, HULL_LIGHT)

    # Stern helipad / depth-charge markings
    c.stroke_line(240, 448, 272, 448, 4.0, HULL_LIGHT)
    c.stroke_line(256, 438, 256, 472, 3.0, HULL_LIGHT)
    return c.downsample_2x()


def build_wake_foam() -> bytearray:
    c = CanvasHi()
    # V-shaped bow/stern foam arms + central prop wash fading smoothly southward
    for step in range(42):
        t = step / 41.0
        y = 30.0 + t * 450.0
        alpha = int((1.0 - t) ** 1.35 * 195)
        spread = 18.0 + t * 112.0
        rad = 10.0 + t * 16.0
        c.fill_ellipse(256.0 - spread, y, rad, rad * 1.4, (235, 248, 255, alpha))
        c.fill_ellipse(256.0 + spread, y, rad, rad * 1.4, (235, 248, 255, alpha))
        c.fill_ellipse(256.0, y, rad * 1.15, rad * 1.6, (245, 252, 255, int(alpha * 1.1) if alpha < 220 else 235))
    return c.downsample_2x()


def build_aircraft_era1() -> bytearray:
    """WWII Fighter (Spitfire/Mustang inspired elliptical wings, tapered fuselage, canopy, tailplane & prop)."""
    c = CanvasHi()
    # Elliptical main wings with slight forward taper
    wing_outline = [
        (0, 170), (62, 166), (154, 174), (222, 192), (238, 212),
        (232, 232), (186, 252), (92, 262), (0, 264)
    ]
    c.fill_mirror_poly([(dx + 6, y) for dx, y in wing_outline], OUTLINE)
    c.fill_mirror_poly(wing_outline, HULL_MID)
    # Wing leading-edge highlight + wing cannons
    c.fill_rect(144, 146, 152, 178, OUTLINE)
    c.fill_rect(360, 146, 368, 178, OUTLINE)
    c.stroke_line(42, 206, 224, 194, 5.0, HULL_LIGHT)
    c.stroke_line(470, 206, 288, 194, 5.0, HULL_LIGHT)
    # Wing panel lines & roundels
    c.fill_ellipse(112, 214, 24, 24, OUTLINE)
    c.fill_ellipse(112, 214, 19, 19, HULL_LIGHT)
    c.fill_ellipse(112, 214, 10, 10, STEEL_DARK)
    c.fill_ellipse(400, 214, 24, 24, OUTLINE)
    c.fill_ellipse(400, 214, 19, 19, HULL_LIGHT)
    c.fill_ellipse(400, 214, 10, 10, STEEL_DARK)

    # Horizontal tailplane
    tail_half = [(0, 396), (52, 404), (94, 422), (90, 444), (44, 452), (0, 450)]
    c.fill_mirror_poly([(dx + 5, y) for dx, y in tail_half], OUTLINE)
    c.fill_mirror_poly(tail_half, HULL_MID)

    # Tapered aerodynamic fuselage + nose spinner
    fuse_half = [
        (0, 56), (15, 76), (26, 128), (30, 204), (26, 292),
        (18, 384), (10, 464), (0, 476)
    ]
    c.fill_mirror_poly([(dx + 6, y) for dx, y in fuse_half], OUTLINE)
    c.fill_mirror_poly(fuse_half, HULL_LIGHT)

    # Propeller blur disc + blades at nose
    c.fill_ellipse(256, 54, 68, 10, (220, 232, 245, 115))
    c.stroke_line(194, 54, 318, 54, 7.0, OUTLINE)
    c.fill_mirror_poly([(0, 34), (13, 58), (0, 64)], GOLD_STRIPE)

    # Framed Bubble Canopy + Vertical Tail Fin
    c.fill_ellipse(256, 224, 16, 40, OUTLINE)
    c.fill_ellipse(256, 224, 12, 35, CANOPY_OUTER)
    c.fill_ellipse(253, 214, 5, 18, CANOPY_GLINT)
    c.stroke_line(244, 218, 268, 218, 3.0, OUTLINE)
    c.fill_rect(251, 394, 261, 468, STEEL_DARK)
    return c.downsample_2x()


def build_aircraft_era2() -> bytearray:
    """Cold War Supersonic Swept-Wing Jet Fighter."""
    c = CanvasHi()
    # 38-degree swept wings + wingtip missile rails
    jet_wing = [
        (0, 174), (36, 186), (206, 286), (214, 326),
        (178, 332), (34, 276), (0, 280)
    ]
    c.fill_mirror_poly([(dx + 6, y) for dx, y in jet_wing], OUTLINE)
    c.fill_mirror_poly(jet_wing, HULL_MID)
    # Wingtip missiles
    c.fill_rect(36, 256, 46, 340, OUTLINE)
    c.fill_rect(466, 256, 476, 340, OUTLINE)
    c.fill_rect(38, 260, 44, 336, HULL_LIGHT)
    c.fill_rect(468, 260, 474, 336, HULL_LIGHT)

    # Swept horizontal stabilizers
    stab_half = [(0, 386), (104, 442), (100, 468), (24, 450), (0, 452)]
    c.fill_mirror_poly([(dx + 5, y) for dx, y in stab_half], OUTLINE)
    c.fill_mirror_poly(stab_half, HULL_DARK)

    # Jet fuselage + side air intakes
    jet_fuse = [
        (0, 28), (12, 74), (24, 146), (40, 176), (38, 266),
        (28, 376), (22, 466), (0, 472)
    ]
    c.fill_mirror_poly([(dx + 6, y) for dx, y in jet_fuse], OUTLINE)
    c.fill_mirror_poly(jet_fuse, HULL_LIGHT)
    # Dark intake lips
    c.fill_rect(214, 168, 232, 182, STEEL_DARK)
    c.fill_rect(280, 168, 298, 182, STEEL_DARK)

    # Teardrop Jet Canopy + Twin Vertical Fins + Afterburner Glow
    c.fill_ellipse(256, 152, 14, 42, OUTLINE)
    c.fill_ellipse(256, 152, 10, 37, CANOPY_OUTER)
    c.fill_ellipse(253, 140, 4, 18, CANOPY_GLINT)
    c.fill_rect(236, 382, 244, 462, STEEL_DARK)
    c.fill_rect(268, 382, 276, 462, STEEL_DARK)
    c.fill_ellipse(256, 474, 16, 10, AFTERBURNER)
    return c.downsample_2x()


def build_aircraft_era3() -> bytearray:
    """Future Stealth Lambda-Delta Fighter / Autonomous Strike Aircraft."""
    c = CanvasHi()
    stealth_half = [
        (0, 34), (24, 96), (52, 154), (228, 298), (218, 342),
        (134, 326), (92, 368), (98, 446), (46, 424), (24, 456), (0, 438)
    ]
    c.fill_mirror_poly([(dx + 6, y) for dx, y in stealth_half], OUTLINE)
    c.fill_mirror_poly(stealth_half, HULL_MID)

    # Inner stealth chine facet
    chine_half = [(0, 52), (20, 114), (42, 198), (116, 286), (32, 396), (0, 418)]
    c.fill_mirror_poly(chine_half, HULL_LIGHT)

    # Canted twin V-tails + Cyan Stealth Sensor Canopy + Twin Vector Nozzles
    c.stroke_line(206, 356, 188, 434, 8.0, STEEL_DARK)
    c.stroke_line(306, 356, 324, 434, 8.0, STEEL_DARK)
    c.fill_mirror_poly([(0, 118), (14, 148), (11, 196), (0, 208)], OUTLINE)
    c.fill_mirror_poly([(0, 124), (10, 150), (8, 192), (0, 202)], CANOPY_GLINT)
    c.fill_rect(236, 438, 248, 458, CANOPY_GLINT)
    c.fill_rect(264, 438, 276, 458, CANOPY_GLINT)
    return c.downsample_2x()


def build_aircraft_diplomat() -> bytearray:
    """Twin-Engine Diplomatic Envoy Transport Aircraft (distinctive white/silver + gold trim)."""
    c = CanvasHi()
    # Wide high-aspect transport wings
    wing_half = [
        (0, 182), (88, 186), (236, 212), (242, 234),
        (228, 248), (86, 256), (0, 260)
    ]
    c.fill_mirror_poly([(dx + 6, y) for dx, y in wing_half], OUTLINE)
    c.fill_mirror_poly(wing_half, HULL_LIGHT)
    # Gold diplomatic wing stripes
    c.fill_rect(72, 208, 102, 246, GOLD_STRIPE)
    c.fill_rect(410, 208, 440, 246, GOLD_STRIPE)

    # Twin engine nacelles + spinning prop discs
    for ex in (164, 348):
        c.fill_rect(ex - 16, 156, ex + 16, 252, OUTLINE)
        c.fill_rect(ex - 12, 160, ex + 12, 248, HULL_MID)
        c.stroke_line(ex - 36, 154, ex + 36, 154, 6.0, OUTLINE)

    # Tailplane
    tail_half = [(0, 404), (88, 424), (84, 450), (0, 452)]
    c.fill_mirror_poly([(dx + 5, y) for dx, y in tail_half], OUTLINE)
    c.fill_mirror_poly(tail_half, HULL_LIGHT)

    # Sleek cylindrical cabin fuselage + gold cheatline
    fuse_half = [
        (0, 42), (18, 66), (28, 122), (30, 260),
        (24, 384), (12, 468), (0, 478)
    ]
    c.fill_mirror_poly([(dx + 6, y) for dx, y in fuse_half], OUTLINE)
    c.fill_mirror_poly(fuse_half, HULL_LIGHT)
    c.fill_rect(250, 84, 262, 446, GOLD_STRIPE)

    # Flight deck windshield
    c.fill_mirror_poly([(0, 74), (20, 86), (22, 104), (0, 98)], OUTLINE)
    c.fill_mirror_poly([(0, 78), (16, 88), (18, 100), (0, 94)], CANOPY_GLINT)
    return c.downsample_2x()


def build_tank() -> bytearray:
    """Detailed Top-Down Armored Tank (Tracks with cleats, hull glacis, chamfered turret & long cannon)."""
    c = CanvasHi()
    # Left & Right Armored Tracks
    for tx0, tx1 in ((128, 180), (332, 384)):
        c.fill_rect(tx0 - 6, 98, tx1 + 6, 446, OUTLINE)
        c.fill_rect(tx0, 104, tx1, 440, STEEL_DARK)
        for ty in range(116, 436, 24):
            c.fill_rect(tx0 + 4, ty, tx1 - 4, ty + 9, HULL_DARK)

    # Main Armored Chassis + Front Glacis + Rear Engine Louvers
    c.fill_rect(168, 114, 344, 432, OUTLINE)
    c.fill_rect(174, 120, 338, 426, HULL_MID)
    c.fill_poly([(176, 120), (336, 120), (324, 166), (188, 166)], HULL_LIGHT)
    for ly in (368, 384, 400):
        c.fill_rect(198, ly, 314, ly + 8, STEEL_DARK)

    # Main Gun Barrel + Muzzle Brake (pointing North y=18..200)
    c.fill_rect(244, 24, 268, 206, OUTLINE)
    c.fill_rect(249, 30, 263, 204, HULL_LIGHT)
    c.fill_rect(238, 18, 274, 42, OUTLINE)
    c.fill_rect(243, 22, 269, 38, STEEL_DARK)
    # Gun mantlet
    c.fill_rect(228, 168, 284, 198, OUTLINE)
    c.fill_rect(233, 172, 279, 194, HULL_DARK)

    # Hexagonal / Chamfered Turret + Commander Cupola
    tur_half = [(0, 184), (56, 196), (68, 242), (62, 316), (44, 344), (0, 348)]
    c.fill_mirror_poly([(dx + 6, y) for dx, y in tur_half], OUTLINE)
    c.fill_mirror_poly(tur_half, HULL_LIGHT)
    c.fill_ellipse(280, 278, 20, 20, OUTLINE)
    c.fill_ellipse(280, 278, 15, 15, HULL_DARK)
    return c.downsample_2x()


def build_summit_badge() -> bytearray:
    """Pulsing Diplomatic Summit Emblem displayed over target capital during meeting_at_target."""
    c = CanvasHi()
    c.fill_ellipse(256, 256, 192, 192, (16, 24, 34, 230))
    c.fill_ellipse(256, 256, 176, 176, GOLD_STRIPE)
    c.fill_ellipse(256, 256, 154, 154, (24, 38, 54, 255))
    # Clasped treaty diamond / star + dialogue rays
    star_pts = [
        (256, 118), (288, 224), (394, 256), (288, 288),
        (256, 394), (224, 288), (118, 256), (224, 224)
    ]
    c.fill_poly(star_pts, GOLD_STRIPE)
    c.fill_ellipse(256, 256, 46, 46, CANOPY_GLINT)
    return c.downsample_2x()


def _write_companion_svg(filename: str, title: str) -> None:
    svg_text = f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" width="256" height="256">
  <title>{title}</title>
  <image href="{filename.replace('.svg', '.png')}" width="256" height="256"/>
</svg>
"""
    with open(os.path.join(UNITS_DIR, filename), "w", encoding="utf-8") as f:
        f.write(svg_text)


def main() -> None:
    targets = [
        ("warship_top.png", build_warship, "Top-Down Naval Destroyer"),
        ("wake_foam.png", build_wake_foam, "Naval V-Foam Wake"),
        ("aircraft_era1.png", build_aircraft_era1, "Era 1 Prop Fighter"),
        ("aircraft_era2.png", build_aircraft_era2, "Era 2 Swept-Wing Jet"),
        ("aircraft_era3.png", build_aircraft_era3, "Era 3 Stealth Delta Aircraft"),
        ("aircraft_diplomat.png", build_aircraft_diplomat, "Diplomatic Envoy Transport"),
        ("tank_top.png", build_tank, "Top-Down Armored Tank"),
        ("summit_meeting.png", build_summit_badge, "Diplomatic Summit Badge"),
    ]
    for fname, builder, label in targets:
        rgba = builder()
        out_path = os.path.join(UNITS_DIR, fname)
        _write_png_rgba(out_path, OUT_SIZE, OUT_SIZE, rgba)
        _write_companion_svg(fname.replace(".png", ".svg"), label)
        print(f"GENERATED {fname} ({os.path.getsize(out_path)} bytes) - {label}")
    print("UNIT_SPRITES_GENERATED_OK")


if __name__ == "__main__":
    main()
