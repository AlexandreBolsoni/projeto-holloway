/**
 * Lugar, largura e giro do desenho visto de cima de cada base (usado por bake_topology_cache_512.mjs).
 * O desenho é maior que a pegada da base, para ser legível de perto. Por isso ele é empurrado para dentro
 * do país, afastado das outras bases e, se ainda não couber, diminui.
 * Grava em cada base: art = [x, y, largura em pixels do mapa, giro em radianos].
 */
import fs from "node:fs";
import { MAP_W, MAP_H, OCEAN } from "../facility_sites.mjs";

const { grid: G, rects, masks } = JSON.parse(fs.readFileSync(new URL("./masks.json", import.meta.url), "utf8"));
/** Largura do desenho em pixels do mapa com escala 1. */
export const ART_WIDTH = {
  air_command: 80.5, airbase: 61.3, airstrip: 45.5, shipyard: 55.7, naval_post: 33.2, outpost: 31.9,
  depot: 51.3, helibase: 35.4, radar: 32.2, missile_base: 51.2,
};
const ORDER = ["shipyard", "naval_post", "air_command", "airbase", "missile_base", "depot", "airstrip", "helibase", "radar", "outpost"];
const SHRINK = [1, .9, .8, .7, .6, .52, .45, .38, .32, .26, .21];
const wrap = (x) => ((x % MAP_W) + MAP_W) % MAP_W;
const NAVAL = new Set(["shipyard", "naval_post"]);

/** Pontos opacos do desenho, de -0.5 a 0.5 da largura. */
const POINTS = Object.fromEntries(Object.entries(masks).map(([kind, rows]) => {
  const ratio = rects[kind][3] / rects[kind][2], pts = [];
  rows.forEach((row, j) => [...row].forEach((c, i) => { if (c === "1") pts.push([(i + .5) / G - .5, ((j + .5) / G - .5) * ratio]); }));
  return [kind, pts];
}));

/** No desenho do porto o cais fica em x = -0.08: terra à esquerda, píeres e navios à direita. */
const QUAY = -.08;

function covered(cls, idx, kind, x, y, w, rot) {
  const c = Math.cos(rot), s = Math.sin(rot);
  let own = 0, ownAll = 0, sea = 0, seaAll = 0, foreign = 0, total = 0;
  for (const [u, v] of POINTS[kind]) {
    const px = wrap(Math.floor(x + (u * c - v * s) * w)), py = Math.floor(y + (u * s + v * c) * w);
    const k = py < 0 || py >= MAP_H ? -1 : cls[py * MAP_W + px];
    total++;
    if (k !== idx && k !== OCEAN) foreign++;
    if (!NAVAL.has(kind) || u < QUAY - .06) { ownAll++; if (k === idx) own++; } else if (u > QUAY + .06) { seaAll++; if (k === OCEAN) sea++; }
  }
  return { land: own / Math.max(1, ownAll), sea: seaAll ? sea / seaAll : 1, foreign: foreign / Math.max(1, total) };
}

export function placeBaseArt(cls, idx, sites) {
  const all = [...sites.naval_sites, ...sites.airbase_sites, ...sites.support_sites, ...sites.depot_sites];
  all.sort((a, b) => ORDER.indexOf(a.kind) - ORDER.indexOf(b.kind) || b.scale - a.scale);
  const placed = [];
  const free = (x, y, r) => placed.every((p) => { let d = Math.abs(p[0] - x); d = Math.min(d, MAP_W - d); return Math.hypot(d, p[1] - y) > (p[2] + r) * .86; });
  const spots = [];
  for (let oy = -16; oy <= 16; oy++) for (let ox = -16; ox <= 16; ox++) spots.push([Math.hypot(ox, oy), ox, oy]);
  spots.sort((a, b) => a[0] - b[0] || a[1] - b[1] || a[2] - b[2]);
  for (const site of all) {
    const naval = NAVAL.has(site.kind), full = ART_WIDTH[site.kind] * site.scale;
    // no jogo o lado do mar de um porto é (sen a, cos a); no desenho, é a direita
    const base = naval ? Math.PI / 2 - site.angle_rad : 0;
    const turns = naval ? [0, .2, -.2, .4, -.4, .6, -.6] : [0];
    let best = null;
    search: for (const k of SHRINK) {
      const w = full * k, r = w * .40, reach = Math.min(16, 4 + full * .30);
      for (const [d, ox, oy] of spots) {
        if (d > reach) break;
        const x = site.px[0] + ox, y = site.px[1] + oy;
        if (!free(x, y, r)) continue;
        for (const t of turns) {
          const c = covered(cls, idx, site.kind, x, y, w, base + t);
          if (c.foreign > 0.004) continue;
          if (!naval) { if (c.land >= .985) { best = [x, y, w, 0]; break search; } continue; }
          const score = Math.min(c.land, c.sea) - d * .006 - Math.abs(t) * .03 + k * .28;
          if (Math.min(c.land, c.sea) >= .62 && (!best || score > best.score)) { best = [x, y, w, base + t]; best.score = score; }
        }
      }
      if (best && k <= .6) break;
    }
    // território mínimo: fica no lugar da base, no menor tamanho
    if (!best) best = [site.px[0], site.px[1], full * .2, base];
    placed.push([best[0], best[1], best[2] * .40]);
    let rot = best[3]; while (rot > Math.PI) rot -= 2 * Math.PI; while (rot < -Math.PI) rot += 2 * Math.PI;
    site.art = [Math.round(best[0] * 10) / 10, Math.round(best[1] * 10) / 10, Math.round(best[2] * 100) / 100, Math.round(rot * 1000) / 1000];
  }
}
