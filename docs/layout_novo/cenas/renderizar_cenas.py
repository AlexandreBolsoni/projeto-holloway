"""Cenas da abertura: veículo montado no jogo, céu HDR físico, névoa volumétrica, piso molhado. uso: -- saida escala amostras cena,cena"""
import bpy, json, math, sys, os
HERE = os.path.dirname(os.path.abspath(__file__)); REPO = "C:/Users/Usuario/Documents/GitHub/projeto holloway/projeto-holloway"
out, scale, samples, which = sys.argv[sys.argv.index("--") + 1:][:4]
src = open(REPO + "/tools/blender/hangar_light.py", encoding="utf8").read().replace("\nmain()", "\n")
ns = {"__file__": REPO + "/tools/blender/hangar_light.py", "__name__": "x"}; exec(src, ns)
YEAR = {1: "1938", 2: "1953", 3: "2025"}
FONT = {e: REPO + "/assets/fonts/BarlowCondensed-Bold.ttf" for e in (1, 2, 3)}
P = {1: dict(key=(1.0, .62, .26), text=(1.0, .42, .05), fill=(1.0, .84, .62), fog=(1.0, .80, .56), front=(1.0, .90, .76), sky=.026),
     2: dict(key=(1.0, .50, .20), text=(1.0, .20, .03), fill=(.62, 1.0, .92), fog=(.50, .92, .84), front=(.94, 1.0, .97), sky=.015),
     3: dict(key=(.22, .72, 1.0), text=(.03, .46, 1.0), fill=(.60, .80, 1.0), fog=(.40, .62, 1.0), front=(.86, .94, 1.0), sky=.024)}
GEAR, STAND = .16, .135  # sem trem: corta o que toca o chão e sobe o avião para a altura de voo da cena
YAW = {"tank": .52, "aircraft": .50, "ship": .62, "helicopter": .50}
WID = {"tank": 3.6, "aircraft": 3.6, "ship": 3.6, "helicopter": 3.75}

def lin(c): return c ** 2.2
def paint(e, kind):
    m = bpy.data.materials.new("p"); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); L = t.links.new
    N = lambda k, **v: ns["node"](t, k, **v)
    col = t.nodes.new("ShaderNodeVertexColor"); col.layer_name = "Col"; at = t.nodes.new("ShaderNodeAttribute"); at.attribute_name = "kind"
    b = N("ShaderNodeBsdfPrincipled"); o = t.nodes.new("ShaderNodeOutputMaterial")
    tex = t.nodes.new("ShaderNodeTexCoord"); no = N("ShaderNodeTexNoise", Scale=9.0, Detail=8.0, Roughness=.62); L(tex.outputs["Object"], no.inputs["Vector"])
    fine = N("ShaderNodeTexNoise", Scale=60.0, Detail=4.0); L(tex.outputs["Object"], fine.inputs["Vector"])
    mu = t.nodes.new("ShaderNodeMix"); mu.data_type = "RGBA"; mu.blend_type = "MULTIPLY"; mu.inputs[0].default_value = .38
    L(col.outputs["Color"], mu.inputs[6]); L(no.outputs["Color"] if "Color" in no.outputs else no.outputs[1], mu.inputs[7])
    br = t.nodes.new("ShaderNodeMix"); br.data_type = "RGBA"; br.blend_type = "MULTIPLY"; br.inputs[0].default_value = 1; br.inputs[7].default_value = (1.12, 1.12, 1.12, 1); L(mu.outputs[2], br.inputs[6])
    # lascas de tinta nas quinas
    geo = t.nodes.new("ShaderNodeNewGeometry"); bev = N("ShaderNodeBevel", Radius=.018); bev.samples = 4
    dot = t.nodes.new("ShaderNodeVectorMath"); dot.operation = "DOT_PRODUCT"; L(bev.outputs[0], dot.inputs[0]); L(geo.outputs["True Normal"], dot.inputs[1])
    ed = t.nodes.new("ShaderNodeMapRange"); ed.inputs["From Min"].default_value = .995; ed.inputs["From Max"].default_value = .90; L(dot.outputs["Value"], ed.inputs[0])
    gate = t.nodes.new("ShaderNodeMapRange"); gate.inputs["From Min"].default_value = .50; gate.inputs["From Max"].default_value = .62; L(fine.outputs[0], gate.inputs[0])
    chip = t.nodes.new("ShaderNodeMath"); chip.operation = "MULTIPLY"; L(ed.outputs[0], chip.inputs[0]); L(gate.outputs[0], chip.inputs[1])
    cc = t.nodes.new("ShaderNodeMix"); cc.data_type = "RGBA"; cc.inputs[7].default_value = (.46, .45, .42, 1); L(chip.outputs[0], cc.inputs[0]); L(br.outputs[2], cc.inputs[6])
    ao = ns["node"](t, "ShaderNodeAmbientOcclusion", Distance=.22); ao.samples = 6; dk = t.nodes.new("ShaderNodeMapRange"); dk.inputs["From Min"].default_value = .25; dk.inputs["From Max"].default_value = .95; dk.inputs["To Min"].default_value = .22; L(ao.outputs["AO"], dk.inputs[0])
    am = t.nodes.new("ShaderNodeMix"); am.data_type = "RGBA"; am.blend_type = "MULTIPLY"; am.inputs[0].default_value = 1; L(cc.outputs[2], am.inputs[6]); L(dk.outputs[0], am.inputs[7]); L(am.outputs[2], b.inputs["Base Color"])
    ro = t.nodes.new("ShaderNodeMapRange"); ro.inputs["From Min"].default_value = .3; ro.inputs["From Max"].default_value = .7; ro.inputs["To Min"].default_value = .24; ro.inputs["To Max"].default_value = .58; L(no.outputs[0], ro.inputs[0])
    glass = t.nodes.new("ShaderNodeMath"); glass.operation = "COMPARE"; glass.inputs[1].default_value = .375; glass.inputs[2].default_value = .12; L(at.outputs["Fac"], glass.inputs[0])
    rr = t.nodes.new("ShaderNodeMix"); rr.inputs[3].default_value = .04; L(glass.outputs[0], rr.inputs[0]); L(ro.outputs[0], rr.inputs[2]); L(rr.outputs[0], b.inputs["Roughness"])
    met = t.nodes.new("ShaderNodeMath"); met.operation = "GREATER_THAN"; met.inputs[1].default_value = .76; L(at.outputs["Fac"], met.inputs[0])
    mm = t.nodes.new("ShaderNodeMath"); mm.operation = "MAXIMUM"; L(met.outputs[0], mm.inputs[0]); L(chip.outputs[0], mm.inputs[1]); L(mm.outputs[0], b.inputs["Metallic"])
    lamp = t.nodes.new("ShaderNodeMath"); lamp.operation = "COMPARE"; lamp.inputs[1].default_value = .625; lamp.inputs[2].default_value = .12; L(at.outputs["Fac"], lamp.inputs[0])
    es = t.nodes.new("ShaderNodeMath"); es.operation = "MULTIPLY"; es.inputs[1].default_value = 14; L(lamp.outputs[0], es.inputs[0]); L(col.outputs["Color"], b.inputs["Emission Color"]); L(es.outputs[0], b.inputs["Emission Strength"])
    b.inputs["Coat Weight"].default_value = .35; b.inputs["Coat Roughness"].default_value = .18
    bu = N("ShaderNodeBump", Strength=.10, Distance=.01); L(fine.outputs[0], bu.inputs["Height"]); L(bev.outputs[0], bu.inputs["Normal"]); L(bu.outputs[0], b.inputs["Normal"]); L(b.outputs[0], o.inputs[0])
    return m

def vehicle(kind, e, gear=True):
    d = json.load(open(f"{HERE}/{kind}{e}.json")); vs, fs, cs, ks = [], [], [], []; nat = (lin(.16), lin(.72), lin(.35))
    for p in d["parts"]:
        if p["m"] == "" or "ake" in p["n"] or "ater" in p["n"] or "oam" in p["n"]: print("  parte sem shader", kind, e, p["n"], len(p["v"]) // 9, [round(min(p["v"][i::3]), 2) for i in range(3)], [round(max(p["v"][i::3]), 2) for i in range(3)]); continue
        v, c = p["v"], p["c"]
        for i in range(0, len(v) // 9):
            if not gear and min(v[i*9+1], v[i*9+4], v[i*9+7]) < GEAR: continue
            n = len(vs); idx = [0, 2, 1] if not p["flip"] else [0, 1, 2]
            for j in range(3):
                q = (i * 3 + j); vs.append((v[q*3], -v[q*3+2], v[q*3+1] + (0 if gear else STAND))); r, g, b_, a, k = c[q*5:q*5+5]
                rgb = [lin(max(0, x)) for x in (r, g, b_)]; rgb = [x * (1 - a) + x * nat[h] * a for h, x in enumerate(rgb)]; cs.append((*rgb, 1)); ks.append(k)
            fs.append((n + idx[0], n + idx[1], n + idx[2]))
    m = bpy.data.meshes.new("v"); m.from_pydata(vs, [], fs); ca = m.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); ka = m.attributes.new("kind", "FLOAT", "POINT")
    ca.data.foreach_set("color", [x for c in cs for x in c]); ka.data.foreach_set("value", ks); m.materials.append(paint(e, kind))
    import bmesh; bm = bmesh.new(); bm.from_mesh(m); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0002); bm.to_mesh(m); bm.free()
    o = bpy.data.objects.new("v", m); bpy.context.collection.objects.link(o); o.rotation_euler[2] = YAW[kind] + math.pi; bpy.context.view_layer.update()
    pts = [o.matrix_world @ x.co for x in m.vertices]; w = max(p.x for p in pts) - min(p.x for p in pts); s = WID[kind] / w; o.scale = (s, s, s); bpy.context.view_layer.update()
    pts = [o.matrix_world @ x.co for x in m.vertices]; o.location.x -= (max(p.x for p in pts) + min(p.x for p in pts)) / 2; o.location.y -= (max(p.y for p in pts) + min(p.y for p in pts)) / 2
    lo = min(p.z for p in pts); o.location.z -= lo + (.16 * (max(p.z for p in pts) - lo) if kind == "ship" else 0); return o

def ground(e, sea):
    bpy.ops.mesh.primitive_plane_add(size=90); o = bpy.context.object; m = bpy.data.materials.new("g"); m.use_nodes = True; t = m.node_tree; b = t.nodes["Principled BSDF"]; L = t.links.new
    tex = t.nodes.new("ShaderNodeTexCoord"); no = ns["node"](t, "ShaderNodeTexNoise", Scale=.55 if not sea else 1.3, Detail=9.0, Roughness=.6); L(tex.outputs["Object"], no.inputs["Vector"])
    b.inputs["Base Color"].default_value = (.006, .011, .014, 1) if sea else (.022, .020, .018, 1)
    f = ns["node"](t, "ShaderNodeTexNoise", Scale=7.0 if sea else 26.0, Detail=8.0); L(tex.outputs["Object"], f.inputs["Vector"])
    bu = ns["node"](t, "ShaderNodeBump", Strength=.55 if sea else .16, Distance=.12 if sea else .03)
    if sea:
        mp = t.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (.8, 2.4, 1); L(tex.outputs["Object"], mp.inputs[0]); L(mp.outputs[0], no.inputs["Vector"]); L(mp.outputs[0], f.inputs["Vector"])
        ad = t.nodes.new("ShaderNodeMath"); ad.operation = "MULTIPLY_ADD"; ad.inputs[1].default_value = .22; L(f.outputs[0], ad.inputs[0]); L(no.outputs[0], ad.inputs[2]); L(ad.outputs[0], bu.inputs["Height"]); b.inputs["Roughness"].default_value = .07
    else:
        r = t.nodes.new("ShaderNodeMapRange"); r.inputs["From Min"].default_value = .44; r.inputs["From Max"].default_value = .60; r.inputs["To Min"].default_value = .05; r.inputs["To Max"].default_value = .46; L(no.outputs[0], r.inputs[0]); L(r.outputs[0], b.inputs["Roughness"])
        ml = t.nodes.new("ShaderNodeMath"); ml.operation = "MULTIPLY"; L(f.outputs[0], ml.inputs[0]); L(r.outputs[0], ml.inputs[1]); L(ml.outputs[0], bu.inputs["Height"])
    L(bu.outputs[0], b.inputs["Normal"]); o.data.materials.append(m)

def light(kind, loc, at, energy, color, **k):
    from mathutils import Vector
    l = bpy.data.lights.new("l", kind); l.energy = energy; l.color = color
    for a, v in k.items(): setattr(l, a, v)
    if kind == "AREA": l.volume_factor = .04
    o = bpy.data.objects.new("l", l); bpy.context.collection.objects.link(o); o.location = loc; o.rotation_euler = (Vector(at) - Vector(loc)).to_track_quat("-Z", "Y").to_euler(); return o

def grade(path):
    """Correção de cores: preto firme, contraste em S, saturação e vinheta."""
    import numpy as np
    im = bpy.data.images.load(path); im.colorspace_settings.name = "Non-Color"; w, h = im.size; a = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(a); a = a.reshape(h, w, 4); c = a[..., :3]
    c = np.clip((c - .055) / .87, 0, 1); c = c * .45 + (c * c * (3 - 2 * c)) * .55
    g = (c @ np.array([.2126, .7152, .0722], np.float32))[..., None]; c = np.clip(g + (c - g) * 1.32, 0, 1)
    y, x = np.mgrid[0:h, 0:w]; d = ((x / w - .5) / .72) ** 2 + ((y / h - .52) / .66) ** 2; c *= np.clip(1.06 - .62 * d, .2, 1)[..., None]
    a[..., :3] = c; im.pixels.foreach_set(a.ravel()); im.filepath_raw = path; im.file_format = "PNG"; im.save()

def shore(tank, ship):
    """Terra úmida com marcas de esteira que desce para a água; espuma na beirada e em volta do casco."""
    import numpy as np
    from mathutils import noise, Vector
    T = Vector((tank.location.x, -2.2)); hd = Vector((-math.sin(tank.rotation_euler[2]), math.cos(tank.rotation_euler[2]))); sd = Vector((hd.y, -hd.x))
    ln = Vector((-math.sin(ship.rotation_euler[2]), math.cos(ship.rotation_euler[2]))); n = Vector((-ln.y, ln.x)); S = Vector((ship.location.x, ship.location.y))
    if (S - T).dot(n) < 0: n = -n
    p0 = T + n * .62; WL = -.075; inv = ship.matrix_world.inverted(); bb = [Vector(c) for c in ship.bound_box]; hb = max(c.x for c in bb); y0 = min(c.y for c in bb); y1 = max(c.y for c in bb)
    def h(x, y):
        p = Vector((x, y)); d = (p - p0).dot(n) + .13 * noise.noise((x * 1.1, y * 1.1, 3)) + .05 * noise.noise((x * 4, y * 4, 9))
        t = max(0, min(1, (d + .30) / 1.5)); z = -.62 * t * t * (3 - 2 * t)
        q = p - T; al, ac = q.dot(hd), abs(q.dot(sd)); far = min(1, max(0, q.length - .9))
        z += .035 * far * noise.fractal((x * .9, y * .9, 1), 1, 2, 5) + .010 * noise.fractal((x * 5, y * 5, 2), 1, 2, 4)
        if al < .75: z -= .030 * max(0, 1 - ((ac - .37) / .13) ** 4) * (.72 + .28 * math.copysign(1, math.sin(al * 46)))
        return z
    def grid(x0, x1, ya, yb, nx, ny, f):
        vs = [f(x0 + (x1 - x0) * i / nx, ya + (yb - ya) * j / ny) for j in range(ny + 1) for i in range(nx + 1)]; w = nx + 1
        m = bpy.data.meshes.new("shore"); m.from_pydata([v[:3] for v in vs], [], [(j * w + i, j * w + i + 1, j * w + w + i + 1, j * w + w + i) for j in range(ny) for i in range(nx)]); m.shade_smooth()
        o = bpy.data.objects.new("shore", m); bpy.context.collection.objects.link(o); return o, [v[3] if len(v) > 3 else 0 for v in vs]
    land, _ = grid(-4.2, 3.2, -6.2, 5.2, 300, 460, lambda x, y: (x, y, h(x, y)))
    m = bpy.data.materials.new("terra"); m.use_nodes = True; t = m.node_tree; b = t.nodes["Principled BSDF"]; L = t.links.new
    geo = t.nodes.new("ShaderNodeNewGeometry"); sp = t.nodes.new("ShaderNodeSeparateXYZ"); L(geo.outputs["Position"], sp.inputs[0])
    big = ns["node"](t, "ShaderNodeTexNoise", Scale=1.6, Detail=7.0); L(geo.outputs["Position"], big.inputs["Vector"]); fi = ns["node"](t, "ShaderNodeTexNoise", Scale=34.0, Detail=9.0, Roughness=.7); L(geo.outputs["Position"], fi.inputs["Vector"])
    ad = t.nodes.new("ShaderNodeMath"); ad.operation = "MULTIPLY_ADD"; ad.inputs[1].default_value = .13; L(big.outputs[0], ad.inputs[0]); L(sp.outputs["Z"], ad.inputs[2])
    wet = t.nodes.new("ShaderNodeMapRange"); wet.inputs["From Min"].default_value = .035; wet.inputs["From Max"].default_value = .085; L(ad.outputs[0], wet.inputs[0])
    mx = t.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.inputs[6].default_value = (.030, .021, .014, 1); mx.inputs[7].default_value = (.135, .092, .055, 1); L(wet.outputs[0], mx.inputs[0])
    gr = t.nodes.new("ShaderNodeMix"); gr.data_type = "RGBA"; gr.blend_type = "MULTIPLY"; gr.inputs[0].default_value = .65; L(mx.outputs[2], gr.inputs[6]); L(fi.outputs[0], gr.inputs[7]); L(gr.outputs[2], b.inputs["Base Color"])
    ro = t.nodes.new("ShaderNodeMapRange"); ro.inputs["To Min"].default_value = .13; ro.inputs["To Max"].default_value = .92; L(wet.outputs[0], ro.inputs[0]); L(ro.outputs[0], b.inputs["Roughness"])
    bu = ns["node"](t, "ShaderNodeBump", Strength=.55, Distance=.025); L(fi.outputs[0], bu.inputs["Height"]); L(bu.outputs[0], b.inputs["Normal"]); land.data.materials.append(m)
    def water(x, y):
        dep = WL - h(x, y) if -4.2 < x < 3.2 and -6.2 < y < 5.2 else 1; f = max(0, 1 - abs(dep - .012) / .045)
        q = inv @ Vector((x, y, 0)); u = q.x / hb; v = (q.y - (y0 + y1) / 2) / ((y1 - y0) / 2); k = math.sqrt(u * u * (1 + max(0, v) ** 4 * 3) + v ** 8); f = max(f, max(0, 1 - abs(k - 1.05) / .30) * .9)
        return (x, y, WL + .010 * noise.noise((x * 1.6, y * 2.6, 5)), f)
    near, fo = grid(-5.5, 5.5, -6.5, 9, 420, 560, water)
    bpy.ops.mesh.primitive_plane_add(size=120, location=(0, 0, WL - .03)); farp = bpy.context.object; farp.name = "shore_far"
    at = near.data.attributes.new("foam", "FLOAT", "POINT"); at.data.foreach_set("value", fo)
    m = bpy.data.materials.new("agua"); m.use_nodes = True; t = m.node_tree; b = t.nodes["Principled BSDF"]; L = t.links.new; b.inputs["Base Color"].default_value = (.006, .016, .022, 1); b.inputs["Roughness"].default_value = .06
    geo = t.nodes.new("ShaderNodeNewGeometry"); mp = t.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1, 2.4, 1); L(geo.outputs["Position"], mp.inputs[0])
    a1 = ns["node"](t, "ShaderNodeTexNoise", Scale=2.6, Detail=8.0); L(mp.outputs[0], a1.inputs["Vector"]); bu = ns["node"](t, "ShaderNodeBump", Strength=.5, Distance=.10); L(a1.outputs[0], bu.inputs["Height"]); L(bu.outputs[0], b.inputs["Normal"])
    fa = t.nodes.new("ShaderNodeAttribute"); fa.attribute_name = "foam"; fn = ns["node"](t, "ShaderNodeTexNoise", Scale=13.0, Detail=8.0, Roughness=.72); L(geo.outputs["Position"], fn.inputs["Vector"])
    su = t.nodes.new("ShaderNodeMath"); su.operation = "ADD"; L(fa.outputs["Fac"], su.inputs[0]); L(fn.outputs[0], su.inputs[1]); th = t.nodes.new("ShaderNodeMapRange"); th.inputs["From Min"].default_value = .98; th.inputs["From Max"].default_value = 1.30; L(su.outputs[0], th.inputs[0])
    df = ns["node"](t, "ShaderNodeBsdfDiffuse"); df.inputs[0].default_value = (.62, .68, .70, 1); ms = t.nodes.new("ShaderNodeMixShader"); L(th.outputs[0], ms.inputs[0]); L(b.outputs[0], ms.inputs[1]); L(df.outputs[0], ms.inputs[2]); L(ms.outputs[0], t.nodes["Material Output"].inputs[0])
    near.data.materials.append(m); farp.data.materials.append(m)

def trail(length, r0, r1, color, power, alpha, noise=0):
    """Rastro que some para trás: gradiente ao longo do comprimento e borda suave."""
    import bmesh
    m = bpy.data.meshes.new("tr"); bm = bmesh.new(); rings = []
    for i in range(41):
        f = i / 40; rad = r0 + (r1 - r0) * f; rings.append([bm.verts.new((rad * math.cos(a * math.pi / 8), -f * length, rad * math.sin(a * math.pi / 8))) for a in range(16)])
    for a, b in zip(rings, rings[1:]):
        for k in range(16): bm.faces.new((a[k], a[(k + 1) % 16], b[(k + 1) % 16], b[k])).smooth = True
    bm.to_mesh(m); bm.free(); mt = bpy.data.materials.new("tr"); mt.use_nodes = True; t = mt.node_tree; t.nodes.clear(); L = t.links.new
    tex = t.nodes.new("ShaderNodeTexCoord"); sp = t.nodes.new("ShaderNodeSeparateXYZ"); L(tex.outputs["Object"], sp.inputs[0])
    g = t.nodes.new("ShaderNodeMapRange"); g.inputs["From Min"].default_value = 0; g.inputs["From Max"].default_value = -length; g.inputs["To Min"].default_value = 1; g.inputs["To Max"].default_value = 0; L(sp.outputs["Y"], g.inputs[0])
    pw = t.nodes.new("ShaderNodeMath"); pw.operation = "POWER"; pw.inputs[1].default_value = 1.7; L(g.outputs[0], pw.inputs[0])
    lw = t.nodes.new("ShaderNodeLayerWeight"); lw.inputs[0].default_value = .5; inv = t.nodes.new("ShaderNodeMath"); inv.operation = "SUBTRACT"; inv.inputs[0].default_value = 1; L(lw.outputs["Facing"], inv.inputs[1])
    mu = t.nodes.new("ShaderNodeMath"); mu.operation = "MULTIPLY"; L(pw.outputs[0], mu.inputs[0]); L(inv.outputs[0], mu.inputs[1]); last = mu
    if noise:
        mp = t.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (9, noise, 9); L(tex.outputs["Object"], mp.inputs[0]); no = ns["node"](t, "ShaderNodeTexNoise", Scale=1.0, Detail=3.0); L(mp.outputs[0], no.inputs["Vector"])
        q = t.nodes.new("ShaderNodeMapRange"); q.inputs["From Min"].default_value = .32; q.inputs["From Max"].default_value = .62; L(no.outputs[0], q.inputs[0]); m2 = t.nodes.new("ShaderNodeMath"); m2.operation = "MULTIPLY"; L(mu.outputs[0], m2.inputs[0]); L(q.outputs[0], m2.inputs[1]); last = m2
    al = t.nodes.new("ShaderNodeMath"); al.operation = "MULTIPLY"; al.inputs[1].default_value = alpha; al.use_clamp = True; L(last.outputs[0], al.inputs[0])
    em = ns["node"](t, "ShaderNodeEmission", Strength=power); em.inputs[0].default_value = (*color, 1); tr = t.nodes.new("ShaderNodeBsdfTransparent"); mx = t.nodes.new("ShaderNodeMixShader"); L(al.outputs[0], mx.inputs[0]); L(tr.outputs[0], mx.inputs[1]); L(em.outputs[0], mx.inputs[2]); o = t.nodes.new("ShaderNodeOutputMaterial"); L(mx.outputs[0], o.inputs[0])
    m.materials.append(mt); ob = bpy.data.objects.new("tr", m); bpy.context.collection.objects.link(ob); return ob

def scene(kind, e):
    layer = {"tbg": "bg", "tpl": "plane", "tfl": "flame", "tmk": "mask"}.get(kind, ""); kind = "title" if layer else kind
    special = kind; kind = {"title": "tank", "heli": "helicopter", "mtank": "tank", "mheli": "helicopter", "msea": "ship", "ltank": "tank", "laircraft": "aircraft", "lship": "ship"}.get(kind, kind)
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; c = P[e]
    sc.world = ns["sky_world"](3 if special == "title" else e); sc.world.node_tree.nodes["strength"].inputs["Strength"].default_value = c["sky"]
    v = vehicle(kind, e); v.location.x -= {"ship": .16, "aircraft": .10}.get(kind, 0)
    if special != "title": ground(e, kind == "ship")
    if special == "msea": v.hide_render = True
    if special == "mheli": v.scale *= .84
    if special in ("heli", "mheli"): v.location.z += 1.72; v.rotation_euler = (math.radians(-7), math.radians(4), v.rotation_euler[2])
    if special == "title":
        v.scale *= .60; v.location = (v.location.x * .60 + .06, -2.2, 0)
        b = vehicle("ship", 2); b.scale *= 1.22; b.location.x = b.location.x * 1.22 - .28; b.location.x += .06; b.location.y += 1.9; b.location.z -= .13; bpy.context.view_layer.update(); layer in ("", "bg") and shore(v, b)
        a = vehicle("aircraft", 3, False); a.scale *= 1.10; a.location = (.0, 3.5, .84); a.rotation_euler = (math.radians(5), math.radians(-13), a.rotation_euler[2] + .10); bpy.context.view_layer.update()
        fx = []
        def put(o, x, y, z): o.parent = a; o.location = (x, y, z); fx.append(o); return o
        flames, vapor = [], []
        for x in (-.105, .105):
            for ln, r0, r1, col, pw, al in ((2.1, .090, .010, (1.0, .26, .05), 3.2, .8), (1.25, .062, .008, (1.0, .52, .18), 6, .95), (.45, .045, .010, (.55, .75, 1.0), 8, 1.0)):
                o = put(trail(ln, r0, r1, col, pw, al), x, -.86, .435); o.scale = (1.25, 1, .72); flames.append(o)
            vapor.append(put(trail(6.5, .06, .26, (1.0, .80, .62), .55, .30, 1.3), x, -1.5, .435))
        for x in (-.82, .82): vapor.append(put(trail(9, .012, .085, (.86, .94, 1.0), 1.5, .95, .7), x, -.50, .424))
        for x in (-.50, .50): vapor.append(put(trail(3.2, .010, .05, (.86, .94, 1.0), 1.1, .7, 1.1), x, -.93, .415))
        for x in (-.33, .33): vapor.append(put(trail(2.4, .008, .035, (.86, .94, 1.0), 1.0, .6, 1.1), x, -.74, .81))
        for o in bpy.data.objects:
            fam = "plane" if o == a else "flame" if o in flames else "vapor" if o in vapor else "base"
            hide = {"bg": fam != "base", "plane": fam not in ("plane", "vapor"), "flame": fam not in ("plane", "flame"), "mask": fam != "base" or o.type == "MESH" and max(o.dimensions) > 50}.get(layer, False)
            o.hide_render = hide
        if layer == "flame": a.is_holdout = True
        keep = {o.name for o in bpy.data.objects}
    # ano em letreiro aceso, atrás do veículo
    digits = []
    for i, ch in enumerate(YEAR[e]):
        cu = bpy.data.curves.new("t", "FONT"); cu.body = ch; cu.font = bpy.data.fonts.load(FONT[e]); cu.align_x = "CENTER"; cu.size = 2.72; cu.extrude = .05; cu.bevel_depth = .006
        tx = bpy.data.objects.new("t", cu); sc.collection.objects.link(tx); tx.rotation_euler[0] = math.pi / 2; tx.location = ((i - 1.5) * .97, 2.6, 1.70 if special != 'mtank' else .92); digits.append(tx)
    m = bpy.data.materials.new("n"); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); b = ns["node"](t, "ShaderNodeEmission", Strength=2.3); b.inputs[0].default_value = (*c["text"], 1); ot = t.nodes.new("ShaderNodeOutputMaterial"); t.links.new(b.outputs[0], ot.inputs[0]); [q.data.materials.append(m) for q in digits]
    if special in ("title", "heli", "mheli", "msea") or special[0] == "l": [bpy.data.objects.remove(q) for q in digits]
    if special == "title" and layer not in ("", "bg"): pass
    # névoa
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 5, 3.9)); fog = bpy.context.object; fog.scale = (26, 30, 8); fm = bpy.data.materials.new("f"); fm.use_nodes = True; t = fm.node_tree; t.nodes.clear()
    vo = ns["node"](t, "ShaderNodeVolumeScatter", Density=.015, Anisotropy=.55); vo.inputs["Color"].default_value = (*(c["fog"] if special != "title" else (.86, .92, 1.0)), 1); ot = t.nodes.new("ShaderNodeOutputMaterial"); t.links.new(vo.outputs[0], ot.inputs["Volume"]); fog.data.materials.append(fm); fog.hide_render = layer not in ("", "bg")
    # feixes por trás, contorno, preenchimento
    for x, en in ((-3.2, 3400), (2.8, 2900), (-.3, 1500)):
        light("SPOT", (x, 6.4, 6.6), (x * .12, .2, .3), en * (1.25 if special == "title" else 1), {-3.2: (1.0, .55, .18), -.3: (.30, 1.0, .74), 2.8: (.16, .55, 1.0)}[x] if special == "title" else c["key"], spot_size=math.radians(24), spot_blend=.5, shadow_soft_size=.12)
    light("AREA", (3.6, 1.8, 2.6), (0, 0, .6), 520, c["key"] if special != "title" else (.24, .60, 1.0), size=1.6); light("AREA", (-3.4, 1.6, 2.4), (0, 0, .6), 360, c["fill"], size=1.6)
    light("AREA", (-2.6, -5.2, 3.4), (0, 0, .6), 620, c["front"], size=2.4)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens_unit = "FOV"; cam.data.sensor_fit = "VERTICAL"; cam.data.angle = math.radians(44)
    from mathutils import Vector
    cam.location = (0, -10.6, 1.35); cam.rotation_euler = (Vector((0, 0, 1.62)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    if special == "title":
        cam.data.angle = math.radians(56); cam.location = (0, -7.7, 1.95); cam.rotation_euler = (Vector((0, 0, .80)) - cam.location).to_track_quat("-Z", "Y").to_euler()
        cam.data.dof.use_dof = True; cam.data.dof.focus_distance = 7.2; cam.data.dof.aperture_fstop = 2.0
    RES = {"mtank": (780, 748), "mheli": (780, 692), "msea": (780, 432)}.get(special, (780, 1688)); sc.render.resolution_x, sc.render.resolution_y = RES
    if special[0] == "m":
        z = {"mtank": .60, "mheli": 2.28, "msea": .95}[special]; cam.data.sensor_fit = "HORIZONTAL"; cam.data.angle = math.radians(23.5 if special != "msea" else 40); cam.location.z = z + .35; cam.rotation_euler = (Vector((0, 0, z)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    if special == "title":
        from bpy_extras.object_utils import world_to_camera_view as w2c
        bpy.context.view_layer.update()
        for nm, q in (("fuga", (0, -4000, .43)), ("turbina", (0, -.9, .435)), ("nariz", (0, 1.04, .43))): p = w2c(sc, cam, a.matrix_world @ Vector(q)); print("PONTO", nm, round(p.x * 390), round((1 - p.y) * 844))
        if layer in ("plane", "flame"): cam.data.dof.use_dof = False; light("POINT", a.matrix_world @ Vector((0, -1.5, .30)), (0, 0, 0), 9, (1.0, .42, .12), shadow_soft_size=.15); light("AREA", (.4, -1.2, -.6), a.location, 150, (.62, .78, 1.0), size=3.0)
        if layer == "flame":
            sc.world = bpy.data.worlds.new("preto"); sc.world.use_nodes = True; sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0
            for q in bpy.data.objects:
                if q.type == "LIGHT": q.hide_render = True
    if special == "msea":
        for q in bpy.data.objects:
            if q.type == "LIGHT" and q.data.type == "AREA": q.hide_render = True
    r = sc.render; r.film_transparent = layer in ("plane", "mask");  r.resolution_percentage = int(scale); r.engine = "CYCLES"
    pr = bpy.context.preferences.addons["cycles"].preferences
    for dt in ("OPTIX", "CUDA"):
        try: pr.compute_device_type = dt; pr.get_devices(); break
        except Exception: pass
    for dv in pr.devices: dv.use = dv.type != "CPU"
    sc.cycles.device = "GPU"; sc.cycles.samples = int(samples); sc.cycles.use_denoising = True; sc.cycles.volume_bounces = 1; sc.cycles.max_bounces = 6; sc.cycles.sample_clamp_indirect = 6
    sc.view_settings.view_transform = "AgX"
    try: sc.view_settings.look = "AgX - Punchy"
    except Exception as ex: print(ex)
    if not r.film_transparent: 
     try:
        tr = bpy.data.node_groups.new("c", "CompositorNodeTree"); sc.compositing_node_group = tr; tr.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
        rl = tr.nodes.new("CompositorNodeRLayers"); gl = tr.nodes.new("CompositorNodeGlare"); go = tr.nodes.new("NodeGroupOutput")
        for k, v in (("Type", "Bloom"), ("Threshold", 1.3), ("Strength", .28), ("Size", .6)):
            try: gl.inputs[k].default_value = v
            except Exception as ex: print("glare", k, ex)
        tr.links.new(rl.outputs[0], gl.inputs[0]); tr.links.new(gl.outputs[0], go.inputs[0])
     except Exception as ex: print("COMPOSITOR", ex)
    r.image_settings.file_format = "PNG"; r.image_settings.color_mode = "RGBA" if r.film_transparent else "RGB"; r.filepath = f"{out}/{dict(bg='tbg', plane='tpl', flame='tfl', mask='tmk').get(layer, special)}{e}.png"; bpy.ops.render.render(write_still=True); grade(r.filepath)

for w in which.split(","): scene(w[:-1], int(w[-1])); print("FEITO", w, flush=True)

# frente (navio e tanque) = os mesmos pixels do fundo, recortados: o avião passa por trás do mastro sem emenda
if os.path.exists(f"{out}/tmk1.png") and os.path.exists(f"{out}/tbg1.png"):
    import numpy as np
    def px(p): im = bpy.data.images.load(p); im.colorspace_settings.name = "Non-Color"; a = np.empty(im.size[0] * im.size[1] * 4, np.float32); im.pixels.foreach_get(a); return im, a.reshape(-1, 4)
    im, m = px(f"{out}/tmk1.png"); _, b = px(f"{out}/tbg1.png"); al = m[:, 3].copy(); m[:, :3] = b[:, :3]; m[:, 3] = al
    im.pixels.foreach_set(m.ravel()); im.filepath_raw = f"{out}/tfg1.png"; im.file_format = "PNG"; im.save()
