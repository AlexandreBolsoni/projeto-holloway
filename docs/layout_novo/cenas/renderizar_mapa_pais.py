"""Fundo do menu do Modo História: maquete 3D do país escolhido, com relevo real (NOAA ETOPO2), contorno Natural Earth e a luz da abertura.
Enquadra sozinha qualquer país. uso: blender -b --python mapa.py -- saida escala amostras bra,ussr,... (MODO=livre usa os 40 países e as cores do Modo Livre; PLACA=1 usa a placa de vídeo)"""
import bpy, json, math, sys, os
import numpy as np
from mathutils import Vector
BOOT = "C:/Users/Usuario/AppData/Local/Temp/claude/s/845082451395/scratchpad/boot3d/boot3.py"
src = open(BOOT, encoding="utf8").read().split("\nfor w in which")[0]; exec(src.replace("os.path.abspath(__file__)", repr(BOOT)))
import ctypes; ctypes.windll.kernel32.SetPriorityClass(ctypes.c_void_p(-1), 0x40)  # prioridade baixa: não atrapalha quem usa o computador
DEM = np.memmap("C:/Users/Usuario/.gemini/antigravity/brain/6529a841-c5ae-4900-b939-89d85d94a0d7/scratch/dem/ETOPO2v2c_i2_LSB.bin", "<i2", "r", shape=(5400, 10800))
GEO = json.load(open(REPO + "/tools/ne_50m_admin_0_countries.geojson", encoding="utf8"))["features"]
SETS = {"bra": ["BRA"], "deu": ["DEU"], "usa": ["USA"], "gbr": ["GBR"], "che": ["CHE"], "bol": ["BOL"], "irn": ["IRN"], "jpn": ["JPN"],
        "ussr": "RUS UKR BLR MDA EST LVA LTU GEO ARM AZE KAZ UZB TKM KGZ TJK".split()}
BOX = (24, 80, 366, 452)  # onde o país precisa caber, na tela de 390 x 844
LIVRE = os.environ.get("MODO") == "livre"
if LIVRE:
    SETS = {n["id"]: [{"PSE": "PSX"}.get(n["iso_a3"], n["iso_a3"])] for n in json.load(open(REPO + "/data/free_mode_nations.json", encoding="utf8"))["nations"]}
# país (baixo, médio, alto), vizinhos (baixo, médio, alto), filete, linhas
CORES = dict(pais=((.050, .120, .082), (.110, .200, .130), (.30, .38, .27), (.66, .70, .58)), viz=((.018, .036, .032), (.040, .072, .062), (.10, .15, .13)), filete=(1.0, .30, .06), linhas=(.09, .24, .20)) if LIVRE else dict(pais=((.115, .125, .055), (.235, .200, .090), (.46, .37, .21), (.74, .66, .50)), viz=((.040, .034, .024), (.085, .068, .045), (.19, .16, .12)), filete=(1.0, .50, .10), linhas=(.30, .20, .10))
def polys(f): g = f["geometry"]; return [g["coordinates"]] if g["type"] == "Polygon" else g["coordinates"]

def proj(lon, lat, c):
    """Azimutal de área igual centrada no país; devolve x, y e a distância angular."""
    lo, la, l0, p0 = np.radians(lon), np.radians(lat), math.radians(c[0]), math.radians(c[1])
    cc = math.sin(p0) * np.sin(la) + math.cos(p0) * np.cos(la) * np.cos(lo - l0); k = np.sqrt(2 / np.maximum(1e-3, 1 + cc))
    return k * np.cos(la) * np.sin(lo - l0), k * (math.cos(p0) * np.sin(la) - math.sin(p0) * np.cos(la) * np.cos(lo - l0)), np.degrees(np.arccos(np.clip(cc, -1, 1)))
def unproj(x, y, c):
    l0, p0 = math.radians(c[0]), math.radians(c[1]); r = np.minimum(np.hypot(x, y), 1.98); a = 2 * np.arcsin(r / 2); r = np.maximum(r, 1e-9)
    la = np.arcsin(np.clip(np.cos(a) * math.sin(p0) + y * np.sin(a) * math.cos(p0) / r, -1, 1)); lo = l0 + np.arctan2(x * np.sin(a), r * math.cos(p0) * np.cos(a) - y * math.sin(p0) * np.sin(a))
    return np.degrees(lo), np.degrees(la)
def meters(lon, lat):
    fx = ((lon + 180) % 360) / 360 * 10800 - .5; fy = np.clip((90 - lat) / 180 * 5400 - .5, 0, 5398.9); x0 = np.floor(fx).astype(int); y0 = np.floor(fy).astype(int); u, v = fx - x0, fy - y0; u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v)
    g = lambda a, b: DEM[b, a % 10800].astype(np.float32); return (g(x0, y0) * (1 - u) + g(x0 + 1, y0) * u) * (1 - v) + (g(x0, y0 + 1) * (1 - u) + g(x0 + 1, y0 + 1) * u) * v
def raster(rings, x0, y0, st, nx, ny):
    """Preenchimento par-ímpar por linha."""
    t = np.zeros((ny, nx + 1), np.int32)
    for r in rings:
        X, Y = (r[:, 0] - x0) / st, (r[:, 1] - y0) / st
        for ax, ay, bx, by in zip(X[:-1], Y[:-1], X[1:], Y[1:]):
            if ay > by: ax, ay, bx, by = bx, by, ax, ay
            a, b = max(0, math.ceil(ay)), min(ny, math.ceil(by))
            if a >= b: continue
            j = np.arange(a, b); np.add.at(t, (j, np.clip(np.ceil(ax + (j - ay) * (bx - ax) / (by - ay)), 0, nx).astype(int)), 1)
    return np.cumsum(t, 1)[:, :nx] % 2 == 1

def blur(a, n):
    for _ in range(3):
        for ax in (0, 1):
            p = np.pad(a, [(n + 1, n) if i == ax else (0, 0) for i in (0, 1)], mode="edge"); q = np.cumsum(p, ax, dtype=np.float64); k = 2 * n + 1
            a = (np.take(q, range(k, q.shape[ax]), ax) - np.take(q, range(0, q.shape[ax] - k), ax)) / k
    return a
def pick(a, x, y, x0, y0, st): return a[np.clip(((y - y0) / st).round().astype(int), 0, a.shape[0] - 1), np.clip(((x - x0) / st).round().astype(int), 0, a.shape[1] - 1)]
def mesh(name, V, F, attrs, mat):
    m = bpy.data.meshes.new(name); m.vertices.add(len(V)); m.vertices.foreach_set("co", V.astype(np.float32).ravel()); m.loops.add(F.size); m.loops.foreach_set("vertex_index", F.astype(np.int32).ravel()); m.polygons.add(len(F)); m.polygons.foreach_set("loop_start", np.arange(0, F.size, 4, dtype=np.int32)); m.update(calc_edges=True); m.shade_smooth()
    for k, v in attrs.items(): m.attributes.new(k, "FLOAT", "POINT").data.foreach_set("value", v.astype(np.float32).ravel())
    m.materials.append(mat); o = bpy.data.objects.new(name, m); bpy.context.collection.objects.link(o); return o
def quads(nx, ny, keep=None):
    i = np.arange(nx * ny).reshape(ny, nx); f = np.stack([i[:-1, :-1], i[:-1, 1:], i[1:, 1:], i[1:, :-1]], -1); return f.reshape(-1, 4) if keep is None else f[keep]
def tubes(segs, r, color, power, name):
    """Segmentos soltos viram linhas contínuas com espessura."""
    idx, V, E = {}, [], []
    for a, b in segs:
        k = []
        for p in (a, b):
            q = tuple(round(float(x), 5) for x in p[:2]); 
            if q not in idx: idx[q] = len(V); V.append(p)
            k.append(idx[q])
        if k[0] != k[1]: E.append(k)
    m = bpy.data.meshes.new(name); m.from_pydata(V, E, []); o = bpy.data.objects.new(name, m); bpy.context.collection.objects.link(o)
    for q in bpy.context.selected_objects: q.select_set(False)
    o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.convert(target="CURVE"); o = bpy.context.object; o.data.bevel_depth = r; o.data.bevel_resolution = 0; o.data.resolution_u = 1
    mt = bpy.data.materials.new(name); mt.use_nodes = True; t = mt.node_tree; b = t.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*color, 1); b.inputs["Emission Color"].default_value = (*color, 1); b.inputs["Emission Strength"].default_value = power; b.inputs["Roughness"].default_value = .4; o.data.materials.clear(); o.data.materials.append(mt); return o

def earth(name, stops, wet=0):
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; b = t.nodes["Principled BSDF"]; L = t.links.new; N = lambda k, **v: ns["node"](t, k, **v)
    at = t.nodes.new("ShaderNodeAttribute"); at.attribute_name = "h"; geo = t.nodes.new("ShaderNodeNewGeometry"); big = N("ShaderNodeTexNoise", Scale=3.0, Detail=8.0, Roughness=.62); fi = N("ShaderNodeTexNoise", Scale=42.0, Detail=8.0, Roughness=.65); L(geo.outputs["Position"], big.inputs["Vector"]); L(geo.outputs["Position"], fi.inputs["Vector"])
    ad = t.nodes.new("ShaderNodeMath"); ad.operation = "MULTIPLY_ADD"; ad.inputs[1].default_value = .22; L(big.outputs[0], ad.inputs[0]); L(at.outputs["Fac"], ad.inputs[2])
    rp = t.nodes.new("ShaderNodeValToRGB"); e = rp.color_ramp.elements; e[0].position, e[1].position = stops[0][0], stops[-1][0]; e[0].color = (*stops[0][1], 1); e[1].color = (*stops[-1][1], 1)
    for p, c in stops[1:-1]: q = e.new(p); q.color = (*c, 1)
    L(ad.outputs[0], rp.inputs[0]); mu = t.nodes.new("ShaderNodeMix"); mu.data_type = "RGBA"; mu.blend_type = "MULTIPLY"; mu.inputs[0].default_value = .55; L(rp.outputs[0], mu.inputs[6])
    gr = t.nodes.new("ShaderNodeMapRange"); gr.inputs["From Min"].default_value = .3; gr.inputs["From Max"].default_value = .7; gr.inputs["To Min"].default_value = .55; gr.inputs["To Max"].default_value = 1.25; L(fi.outputs[0], gr.inputs[0]); L(gr.outputs[0], mu.inputs[7])
    ao = N("ShaderNodeAmbientOcclusion", Distance=.12); ao.samples = 6; dk = t.nodes.new("ShaderNodeMapRange"); dk.inputs["From Min"].default_value = .35; dk.inputs["From Max"].default_value = .95; dk.inputs["To Min"].default_value = .30; L(ao.outputs["AO"], dk.inputs[0]); am = t.nodes.new("ShaderNodeMix"); am.data_type = "RGBA"; am.blend_type = "MULTIPLY"; am.inputs[0].default_value = 1; L(mu.outputs[2], am.inputs[6]); L(dk.outputs[0], am.inputs[7]); L(am.outputs[2], b.inputs["Base Color"])
    ro = t.nodes.new("ShaderNodeMapRange"); ro.inputs["From Min"].default_value = .35; ro.inputs["From Max"].default_value = .65; ro.inputs["To Min"].default_value = .42; ro.inputs["To Max"].default_value = .80; L(big.outputs[0], ro.inputs[0]); L(ro.outputs[0], b.inputs["Roughness"])
    bu = N("ShaderNodeBump", Strength=.40, Distance=.012); L(fi.outputs[0], bu.inputs["Height"]); L(bu.outputs[0], b.inputs["Normal"]); return m

def country(cid):
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; c = dict(P[2], key=(.42, 1.0, .80)) if LIVRE else P[1]; sc.world = ns["sky_world"](2 if LIVRE else 1); sc.world.node_tree.nodes["strength"].inputs["Strength"].default_value = .075
    own = [p for f in GEO if f["properties"]["ADM0_A3"] in SETS[cid] for p in polys(f)]; A = [np.array(p[0], float) for p in own]
    wrap = any(a[:, 0].max() > 150 for a in A) and any(a[:, 0].min() < -150 for a in A)
    if wrap:
        for a in A: a[a[:, 0] < -30, 0] += 360
    area = [abs(np.sum(a[:-1, 0] * a[1:, 1] - a[1:, 0] * a[:-1, 1])) / 2 * math.cos(math.radians(a[:, 1].mean())) for a in A]; big = int(np.argmax(area)); box = [A[big][:, 0].min(), A[big][:, 1].min(), A[big][:, 0].max(), A[big][:, 1].max()]; main = {big}
    # enquadra o corpo principal: ilhas grandes e próximas entram; Alasca, Guiana e afins continuam no mapa, fora do quadro
    near = max(2.5, .12 * max(box[2] - box[0], box[3] - box[1])); grew = True
    while grew:
        grew = False
        for i, a in enumerate(A):
            gap = max(box[0] - a[:, 0].max(), a[:, 0].min() - box[2], box[1] - a[:, 1].max(), a[:, 1].min() - box[3], 0)
            if i not in main and area[i] > .012 * area[big] and gap < near: main.add(i); box = [min(box[0], a[:, 0].min()), min(box[1], a[:, 1].min()), max(box[2], a[:, 0].max()), max(box[3], a[:, 1].max())]; grew = True
    ctr = ((box[0] + box[2]) / 2, (box[1] + box[3]) / 2); F = np.concatenate([np.stack(proj(A[i][:, 0], A[i][:, 1], ctr)[:2], 1) for i in main]); lo, hi = F.min(0), F.max(0); K = 4.0 / max(hi - lo); O = (lo + hi) / 2
    P2 = lambda ll: np.stack([(q - o) * K for q, o in zip(proj(ll[:, 0], ll[:, 1], ctr)[:2], O)], 1)
    rings = [P2(np.array(r, float)) for p in own for r in p]; others = []
    for f in GEO:
        if f["properties"]["ADM0_A3"] in SETS[cid] + ["ATA"]: continue
        for p in polys(f):
            a = np.array(p[0], float); d = proj(a[:, 0], a[:, 1], ctr)[2]
            if d.max() > 140: continue
            q = [P2(np.array(r, float)) for r in p]
            if q[0][:, 0].max() > -6 and q[0][:, 0].min() < 6 and q[0][:, 1].max() > -7 and q[0][:, 1].min() < 11: others.append(q)
    def H(x, y): return meters(*unproj(x / K + O[0], y / K + O[1], ctr))
    st = 4.5 / 620; W, T = (hi - lo) * K / 2 + .06; nx, ny = int(2 * W / st) + 1, int(2 * T / st) + 1; gx, gy = np.meshgrid(-W + np.arange(nx) * st, -T + np.arange(ny) * st)
    mk = raster(rings, -W, -T, st, nx, ny); raw = np.maximum(0, H(gx, gy)); hm = .72 * blur(raw, 4) + .28 * blur(raw, 1); top = max(900., np.percentile(hm[mk], 99)); LIFT = .15; Z = lambda m: .25 * np.minimum(m / top, 1.5) ** .85
    hn = hm / top; keep = mk[:-1, :-1] & mk[1:, :-1] & mk[:-1, 1:] & mk[1:, 1:]
    gold = earth("pais", list(zip((.05, .30, .65, 1.0), CORES["pais"])))
    mesh("pais", np.stack([gx, gy, LIFT + Z(hm)], -1).reshape(-1, 3), quads(nx, ny, keep), {"h": hn}, gold)
    # contorno: só arestas de fora (fronteiras internas da URSS se cancelam); parede e filete aceso
    cnt = {}
    for r in rings:
        for a, b in zip(r[:-1], r[1:]): k = tuple(sorted((tuple(np.round(a, 4)), tuple(np.round(b, 4))))); cnt[k] = cnt.get(k, 0) + 1
    seg = [k for k, v in cnt.items() if v == 1 and k[0] != k[1]]; pt = np.array(seg); z = LIFT + Z(pick(hm, pt[..., 0], pt[..., 1], -W, -T, st))
    wv = np.stack([np.stack([pt[:, 0, 0], pt[:, 0, 1], z[:, 0]], -1), np.stack([pt[:, 1, 0], pt[:, 1, 1], z[:, 1]], -1), np.stack([pt[:, 1, 0], pt[:, 1, 1], z[:, 1] * 0 - .06], -1), np.stack([pt[:, 0, 0], pt[:, 0, 1], z[:, 0] * 0 - .06], -1)], 1).reshape(-1, 3)
    mesh("parede", wv, np.arange(len(wv)).reshape(-1, 4), {"h": np.zeros(len(wv))}, gold)
    tubes([((*a, za), (*b, zb)) for (a, b), (za, zb) in zip(seg, z)], .0095, CORES["filete"], 2.4, "filete")
    # vizinhos e mar
    st2 = .034; x0, y0, nx, ny = -4.4, -4.4, 260, 330; gx, gy = np.meshgrid(x0 + np.arange(nx) * st2, y0 + np.arange(ny) * st2); land = np.zeros((ny, nx), bool)
    for q in others: land |= raster(q, x0, y0, st2, nx, ny)
    hm = blur(np.maximum(0, H(gx, gy)), 1); own2 = raster(rings, x0, y0, st2, nx, ny); zz = np.where(land, .022 + .62 * Z(hm), np.where(own2, 0, -.05)); mesh("vizinhos", np.stack([gx, gy, zz], -1).reshape(-1, 3), quads(nx, ny), {"h": hm / top}, earth("viz", list(zip((.05, .5, 1.0), CORES["viz"]))))
    cnt = {}
    for q in others:
        for r in q:
            for a, b in zip(r[:-1], r[1:]): k = tuple(sorted((tuple(np.round(a, 4)), tuple(np.round(b, 4))))); cnt[k] = 1
    seg = [k for k in cnt if k[0] != k[1] and max(abs(k[0][0]), abs(k[1][0])) < 4.2 and -4.2 < k[0][1] < 6.5 and abs(k[0][0] - k[1][0]) < 1.5]
    if seg: pt = np.array(seg); z = .026 + .62 * Z(pick(hm, pt[..., 0], pt[..., 1], x0, y0, st2)); tubes([((*a, za), (*b, zb)) for (a, b), (za, zb) in zip(seg, z)], .0045, CORES["linhas"], .03, "linhas")
    bpy.ops.mesh.primitive_plane_add(size=80); w = bpy.context.object; m = bpy.data.materials.new("mar"); m.use_nodes = True; t = m.node_tree; b = t.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (.010, .020, .026, 1); b.inputs["Roughness"].default_value = .16
    geo = t.nodes.new("ShaderNodeNewGeometry"); n1 = ns["node"](t, "ShaderNodeTexNoise", Scale=7.0, Detail=9.0, Roughness=.6); t.links.new(geo.outputs["Position"], n1.inputs["Vector"]); bu = ns["node"](t, "ShaderNodeBump", Strength=.42, Distance=.035); t.links.new(n1.outputs[0], bu.inputs["Height"]); t.links.new(bu.outputs[0], b.inputs["Normal"]); w.data.materials.append(m)
    # névoa e luz da abertura
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 3, 3.0)); fog = bpy.context.object; fog.scale = (30, 34, 6.4); fm = bpy.data.materials.new("f"); fm.use_nodes = True; t = fm.node_tree; t.nodes.clear(); vo = ns["node"](t, "ShaderNodeVolumeScatter", Density=.016, Anisotropy=.5); vo.inputs["Color"].default_value = (*c["fog"], 1); t.links.new(vo.outputs[0], t.nodes.new("ShaderNodeOutputMaterial").inputs["Volume"]); fog.data.materials.append(fm)
    for x, tx, en in ((-3.1, -.9, 2900), (2.9, 1.0, 2100), (.1, .1, 1000)): light("SPOT", (x, 4.6, 5.0), (tx, .1, .1), en, c["key"], spot_size=math.radians(30), spot_blend=.6, shadow_soft_size=.10)
    light("AREA", (-4.4, 1.2, 1.5), (0, 0, .1), 620, c["key"], size=.8); light("AREA", (2.6, -5.5, 4.6), (0, 0, .1), 300, c["front"], size=2.2, specular_factor=0)
    for q in bpy.data.objects:
        if q.type == "LIGHT" and q.data.type == "AREA": q.visible_glossy = False
    # câmera: aproxima e centraliza até o país caber na caixa
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens_unit = "FOV"; cam.data.sensor_fit = "VERTICAL"; cam.data.angle = math.radians(40); sc.render.resolution_x, sc.render.resolution_y = 780, 1688
    from bpy_extras.object_utils import world_to_camera_view as w2c
    pts = np.concatenate([P2(A[i]) for i in main]); pts = pts[::max(1, len(pts) // 400)]; tilt = math.radians(71); dist, tgt = 10., Vector((0, 0, 0))
    for _ in range(25):
        cam.location = tgt + dist * Vector((0, -math.cos(tilt), math.sin(tilt))); cam.rotation_euler = (tgt - cam.location).to_track_quat("-Z", "Y").to_euler(); bpy.context.view_layer.update()
        q = [w2c(sc, cam, Vector((*p, LIFT + .1))) for p in pts]; xs, ys = [p.x * 390 for p in q], [(1 - p.y) * 844 for p in q]; w_, h_ = max(xs) - min(xs), max(ys) - min(ys)
        f = max(w_ / (BOX[2] - BOX[0]), h_ / (BOX[3] - BOX[1])); dist *= f; px = 2 * dist * math.tan(math.radians(20)) / 844
        tgt.x += ((max(xs) + min(xs)) / 2 - (BOX[0] + BOX[2]) / 2) * px; tgt.y -= ((max(ys) + min(ys)) / 2 - (BOX[1] + BOX[3]) / 2) * px / math.sin(tilt)
    print("CABE", cid, [round(v) for v in (min(xs), min(ys), max(xs), max(ys))], "topo", round(top), flush=True)
    r = sc.render; r.resolution_percentage = int(scale); r.engine = "CYCLES"; r.threads_mode = "FIXED"; r.threads = max(2, os.cpu_count() // 2)
    sc.cycles.device = "CPU"
    if os.environ.get("PLACA") == "1":
        pr = bpy.context.preferences.addons["cycles"].preferences; pr.compute_device_type = "OPTIX"; pr.get_devices(); sc.cycles.device = "GPU"
        for dv in pr.devices: dv.use = dv.type != "CPU"
    sc.cycles.seed = 0; sc.cycles.samples = int(samples); sc.cycles.use_denoising = True; sc.cycles.volume_bounces = 1; sc.cycles.max_bounces = 5; sc.cycles.sample_clamp_indirect = 6; sc.view_settings.view_transform = "AgX"; sc.view_settings.look = "AgX - Punchy"
    tr = bpy.data.node_groups.new("c", "CompositorNodeTree"); sc.compositing_node_group = tr; tr.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor"); rl = tr.nodes.new("CompositorNodeRLayers"); gl = tr.nodes.new("CompositorNodeGlare"); go = tr.nodes.new("NodeGroupOutput")
    for k, v in (("Type", "Bloom"), ("Threshold", 1.2), ("Strength", .32), ("Size", .55)): gl.inputs[k].default_value = v
    tr.links.new(rl.outputs[0], gl.inputs[0]); tr.links.new(gl.outputs[0], go.inputs[0]); r.image_settings.file_format = "PNG"; r.image_settings.color_mode = "RGB"; r.filepath = f"{out}/{'livre' if LIVRE else 'historia'}_{cid}.png"; bpy.ops.render.render(write_still=True); grade(r.filepath)
for w in which.split(","): country(w); print("FEITO", w, flush=True)
