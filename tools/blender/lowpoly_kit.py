"""Low-poly modelling kit. All coordinates use Godot axes: X right, Y up, -Z forward.

Per-corner colour stores RGB = sRGB paint with ambient occlusion and A = 1 where the faction/nation
colour is applied. UV.x stores the surface kind (see MATTE/GLASS/GLOW/METAL).
"""
import math
import bmesh
import bpy
from mathutils import Euler, Vector
from mathutils.bvhtree import BVHTree

MATTE, GLASS, GLOW, METAL = 0.125, 0.375, 0.625, 0.875
WHITE = "#FFFFFF"


def rgb(hex_col):
    if hex_col[0] == "@":
        return ((float(hex_col[1:]) * 0.5) ** 2.2,) * 3
    out = []
    for i in (1, 3, 5):
        c = int(hex_col[i:i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return tuple(out)


def encode(v):
    """sRGB value read as it is by lowpoly_matte.gdshader; keeps dark tones precise in 8 bits."""
    return max(v, 0.0) ** (1 / 2.2)


def shade(hex_col, f):
    if hex_col[0] == "@":
        return "@%.3f" % (float(hex_col[1:]) * f)
    vals = [int(hex_col[i:i + 2], 16) for i in (1, 3, 5)]
    vals = [min(255, max(0, round(v * f))) for v in vals]
    return "#%02X%02X%02X" % tuple(vals)


def _hemisphere(n):
    pts = []
    for i in range(n):
        y = (i + 0.5) / n
        r = math.sqrt(1.0 - y * y)
        a = i * 2.39996
        pts.append((r * math.cos(a), y, r * math.sin(a)))
    return pts


HEMI = _hemisphere(18)


# "@1.0" is a relative paint: the workshop multiplies it by the paint of the chosen chassis (alpha 0.5).


class Kit:
    def __init__(self):
        self.verts = []
        self.faces = []  # (indices, rgb, tint, kind)
        self.off = Vector((0, 0, 0))
        self.scl = 1.0
        self.yaw = 0.0

    # --- placement -------------------------------------------------------
    def at(self, x=0.0, y=0.0, z=0.0, scale=1.0, yaw=0.0):
        """Placement for the next primitives, until called again."""
        self.off, self.scl, self.yaw = Vector((x, y, z)), scale, math.radians(yaw)
        return self

    def _put(self, p):
        x, y, z = p
        c, s = math.cos(self.yaw), math.sin(self.yaw)
        return Vector((x * c + z * s, y, -x * s + z * c)) * self.scl + self.off

    def solid(self, verts, faces, col, kind=MATTE, tint=False):
        bm = bmesh.new()
        bv = [bm.verts.new(self._put(v)) for v in verts]
        for f in faces:
            if len(set(f)) >= 3:
                bm.faces.new([bv[i] for i in dict.fromkeys(f)])
        bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-6)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm.verts.index_update()
        base = len(self.verts)
        self.verts += [v.co.copy() for v in bm.verts]
        c = rgb(WHITE if tint else col)
        tint = 1.0 if tint else (0.5 if col[0] == "@" else 0.0)
        for f in bm.faces:
            self.faces.append(([base + v.index for v in f.verts], c, tint, kind))
        bm.free()

    # --- primitives ------------------------------------------------------
    def box(self, c, s, col, kind=MATTE, tint=False, rot=(0, 0, 0), top=(1.0, 1.0)):
        """top = scale of the upper face in X and Z (tapered boxes)."""
        e = Euler([math.radians(a) for a in rot])
        vs = []
        for y, tx, tz in ((-0.5, 1, 1), (0.5, top[0], top[1])):
            for x, z in ((-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5)):
                v = Vector((x * s[0] * tx, y * s[1], z * s[2] * tz))
                v.rotate(e)
                vs.append(v + Vector(c))
        self.solid(vs, [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], col, kind, tint)

    def cyl(self, a, b, r0, r1, col, n=10, kind=MATTE, tint=False):
        a, b = Vector(a), Vector(b)
        ax = (b - a).normalized()
        u = ax.cross(Vector((0, 1, 0)) if abs(ax.y) < 0.9 else Vector((1, 0, 0))).normalized()
        w = ax.cross(u)
        rings = []
        for p, r in ((a, r0), (b, r1)):
            r = max(r, 1e-4)
            rings.append([p + (u * math.cos((i + 0.5) * math.tau / n) + w * math.sin((i + 0.5) * math.tau / n)) * r for i in range(n)])
        self.loft(rings, col, kind, tint)

    def loft(self, rings, col, kind=MATTE, tint=False):
        n = len(rings[0])
        vs = [p for r in rings for p in r]
        fs = [tuple(range(n)), tuple(range(len(vs) - n, len(vs)))]
        for k in range(len(rings) - 1):
            for i in range(n):
                j = (i + 1) % n
                fs.append((k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i))
        self.solid(vs, fs, col, kind, tint)

    def extrude_x(self, profile, x0, x1, col, kind=MATTE, tint=False):
        """profile = [(z, y)...]"""
        self.loft([[(x, y, z) for z, y in profile] for x in (x0, x1)], col, kind, tint)

    def extrude_z(self, profile, z0, z1, col, kind=MATTE, tint=False):
        """profile = [(x, y)...]"""
        self.loft([[(x, y, z) for x, y in profile] for z in (z0, z1)], col, kind, tint)

    def wing(self, root, tip, thick, col, tint=False, vertical=False):
        """root/tip = (span position, height, leading edge z, chord)."""
        rings = []
        for (sp, h, z, ch), t in ((root, thick), (tip, thick * 0.45)):
            prof = [(z, 0.0), (z + ch * 0.3, t * 0.5), (z + ch, 0.0), (z + ch * 0.3, -t * 0.5)]
            rings.append([((h + dy, sp, dz) if vertical else (sp, h + dy, dz)) for dz, dy in prof])
        self.loft(rings, col, MATTE, tint)

    def body(self, stations, col, n=10, kind=MATTE, tint=False, power=2.0):
        """stations = [(z, half width, half height, centre y)...], superellipse sections."""
        rings = []
        for z, w, h, yc in stations:
            ring = []
            for i in range(n):
                a = (i + 0.5) * math.tau / n
                c, s = math.cos(a), math.sin(a)
                ring.append((math.copysign(abs(c) ** (2 / power), c) * max(w, 1e-3), yc + math.copysign(abs(s) ** (2 / power), s) * max(h, 1e-3), z))
            rings.append(ring)
        self.loft(rings, col, kind, tint)

    def hull(self, stations, col, kind=MATTE, tint=False):
        """stations = [(z, half width bottom, half width top, y bottom, y top)...]"""
        self.loft([[(-b, y0, z), (b, y0, z), (t, y1, z), (-t, y1, z)] for z, b, t, y0, y1 in stations], col, kind, tint)

    # --- output ----------------------------------------------------------
    def bake(self, name, ao_dist=0.0, ao=0.6, ground=None):
        """Creates the Blender object with colour, ambient occlusion and surface kind."""
        tree = None
        if ao_dist > 0.0:
            vs = [v[:] for v in self.verts]
            fs = [f[0] for f in self.faces]
            if ground is not None:
                b = len(vs)
                vs += [(-9, ground, -9), (9, ground, -9), (9, ground, 9), (-9, ground, 9)]
                fs = fs + [[b, b + 1, b + 2, b + 3]]
            tree = BVHTree.FromPolygons(vs, fs)
        me = bpy.data.meshes.new(name)
        me.from_pydata([(v.x, -v.z, v.y) for v in self.verts], [], [f[0] for f in self.faces])
        me.update()
        cols = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        uvs = me.uv_layers.new(name="Kind")
        li = 0
        for idx, c, tint, kind in self.faces:
            pts = [self.verts[i] for i in idx]
            nrm = Vector((0, 0, 0))
            for i in range(len(pts)):
                nrm += pts[i].cross(pts[(i + 1) % len(pts)])
            nrm = nrm.normalized() if nrm.length > 0 else Vector((0, 1, 0))
            cen = sum(pts, Vector((0, 0, 0))) / len(pts)
            t1 = nrm.cross(Vector((0.13, 0.31, 0.94))).normalized()
            t2 = nrm.cross(t1)
            for p in pts:
                k = 1.0
                if tree is not None and kind != GLOW:
                    o = p.lerp(cen, 0.14) + nrm * ao_dist * 0.012
                    hit = 0.0
                    for hx, hy, hz in HEMI:
                        r = tree.ray_cast(o, t1 * hx + nrm * hy + t2 * hz, ao_dist)
                        if r[0] is not None:
                            hit += 1.0 - 0.5 * r[3] / ao_dist
                    k = 1.0 - ao * hit / len(HEMI)
                cols.data[li].color = (encode(c[0] * k), encode(c[1] * k), encode(c[2] * k), tint)
                uvs.data[li].uv = (kind, 0.5)
                li += 1
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def export(path):
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", export_yup=True, export_apply=True, export_materials="NONE",
        export_vertex_color="ACTIVE", export_all_vertex_colors=True,
        export_active_vertex_color_when_no_material=True, export_animations=False)
