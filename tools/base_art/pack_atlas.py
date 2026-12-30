"""Junta as imagens das bases em uma folha por época e mede a área opaca de cada uma.
uso: blender -b --python pack_atlas.py -- <pasta das imagens> <pasta do projeto>
A pasta das imagens tem <tipo><época>.png, criadas por bases.py; se houver uma versão maior em ../big/, ela é usada."""
import bpy, sys, os, json
import numpy as np
SRC, PROJ = sys.argv[sys.argv.index("--") + 1:][:2]
W, H = 2048, 2560
# tipo do jogo: imagem, x, y e largura na folha
SLOTS = {"air_command": ("command", 0, 0, 1024), "shipyard": ("naval", 1024, 0, 1024), "airbase": ("airbase", 0, 1024, 1024),
         "depot": ("barracks", 1024, 1024, 512), "missile_base": ("missile", 1536, 1024, 512), "helibase": ("heli", 1024, 1536, 512), "radar": ("radar", 1536, 1536, 512),
         "naval_post": ("navalpost", 0, 2048, 490), "outpost": ("outpost", 512, 2048, 512), "airstrip": ("airstrip", 1024, 2048, 512)}
GRID = 32

def load(name):
    p = f"{SRC}/../big/{name}.png"
    if not os.path.exists(p): p = f"{SRC}/{name}.png"
    im = bpy.data.images.load(p); im.colorspace_settings.name = "Non-Color"; w, h = im.size; a = np.empty(w * h * 4, "f4"); im.pixels.foreach_get(a); bpy.data.images.remove(im)
    a = a.reshape(h, w, 4)[::-1].copy(); a[..., :3] = np.clip(a[..., :3] ** .86 * 1.12, 0, 1); return a  # clareia para a tela do celular

def shrink(a, w, h):
    def axis(x, n):
        m = x.shape[0]; e = np.linspace(0, m, n + 1); c = np.concatenate([np.zeros((1,) + x.shape[1:]), np.cumsum(x, 0)]); i = np.minimum(e.astype(int), m - 1); f = (e - i).reshape(-1, *[1] * (x.ndim - 1)); v = c[i] + x[i] * f
        return np.diff(v, axis=0) * n / m
    return axis(axis(a, h).swapaxes(0, 1), w).swapaxes(0, 1)

rects, masks = {}, {}
for era in (1, 2, 3):
    sheet = np.zeros((H, W, 4), "f4")
    for kind, (img, x, y, w) in SLOTS.items():
        a = load(f"{img}{era}"); h = round(w * a.shape[0] / a.shape[1]); a[..., :3] *= a[..., 3:]; a = shrink(a, w, h); al = np.maximum(a[..., 3:], 1e-4); a[..., :3] /= al
        if kind in ("shipyard", "naval_post"):  # a água desenhada some aos poucos no mar do mapa
            t = np.clip((np.linspace(0, 1, w) - .80) / .19, 0, 1); a[..., 3] *= 1 - t * t * (3 - 2 * t)
        solid = a[..., 3].copy()  # a máscara de encaixe conta a água desenhada
        if kind in ("shipyard", "naval_post"):  # a água do desenho quase some: quem aparece é o mar do mapa
            t = np.clip((a[..., 3] - .885) / .085, 0, 1); sea = np.linspace(0, 1, w)[None, :] > .44; a[..., 3] *= np.where(sea, .38 + .62 * t * t * (3 - 2 * t), 1)
        m = 3; e = np.minimum(np.minimum(np.arange(w), np.arange(w)[::-1])[None, :], np.minimum(np.arange(h), np.arange(h)[::-1])[:, None]); a[..., 3] *= np.clip(e / m, 0, 1)
        sheet[y:y + h, x:x + w] = np.clip(a, 0, 1); rects[kind] = [x, y, w, h]
        g = shrink(solid, GRID, GRID) > .5; masks[kind] = (masks[kind] | g) if kind in masks else g
    # cor por baixo do transparente: sem halo escuro ao reduzir
    rgb = sheet[..., :3]; low = sheet[..., 3] < .02; rgb[low] = {1: (.13, .115, .08), 2: (.10, .115, .09), 3: (.075, .09, .11)}[era]
    im = bpy.data.images.new("s", W, H, alpha=True); im.colorspace_settings.name = "Non-Color"; im.alpha_mode = "CHANNEL_PACKED"; im.pixels.foreach_set(sheet[::-1].astype("f4").ravel()); sc = bpy.context.scene; q = sc.render.image_settings; q.file_format = "WEBP"; q.color_mode = "RGBA"; q.quality = 92; sc.view_settings.view_transform = "Raw"; im.save_render(f"{PROJ}/assets/map/bases/era{era}.webp", scene=sc); bpy.data.images.remove(im)
json.dump({"grid": GRID, "rects": rects, "masks": {k: ["".join("1" if c else "0" for c in r) for r in v] for k, v in masks.items()}}, open(f"{PROJ}/tools/base_art/masks.json", "w"), indent=1)
print("PRONTO", rects)
