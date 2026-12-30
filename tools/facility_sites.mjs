/**
 * Escolhe os lugares e os tipos das bases de cada país (usado por bake_topology_cache_512.mjs).
 * - Trabalha no mapa de 2048x1024: a pegada desenhada, já girada, precisa caber inteira no país.
 * - O porte do país define os tipos: microestados recebem postos pequenos; países grandes recebem
 *   comandos aéreos, bases de mísseis e estaleiros, espalhados pelo território.
 * - `scale` é a escala final de tela: o jogo não deve multiplicar nem limitar esse valor.
 */
export const MAP_W = 2048, MAP_H = 1024;
export const OCEAN = 0, FOREIGN = -1;
// Folga total em volta da pegada: cobre a diagonal do pixel e os beirais dos modelos.
const EDGE_MARGIN_PX = 2.0;

/** Pegada em pixels do mapa com escala 1 (1 unidade 3D = 100 px). */
export const FOOTPRINT_PX = {
  outpost: [14, 14], airstrip: [12, 24], naval_post: [13, 17], helibase: [16, 16], radar: [13, 13],
  depot: [24, 25], airbase: [28, 34], shipyard: [22, 29], missile_base: [24, 24], air_command: [40, 44],
};
const FAMILY = {
  depot: "depot_sites", outpost: "depot_sites", airbase: "airbase_sites", airstrip: "airbase_sites", air_command: "airbase_sites",
  shipyard: "naval_sites", naval_post: "naval_sites", radar: "support_sites", helibase: "support_sites", missile_base: "support_sites",
};

/** Ordem de construção por porte: [tipo, escala]. A primeira base fica no coração do país. */
const PLANS = {
  micro: [["outpost", .27], ["naval_post", .25], ["radar", .24], ["outpost", .24], ["airstrip", .24], ["helibase", .24], ["outpost", .22]],
  small: [["depot", .34], ["airstrip", .42], ["outpost", .40], ["naval_post", .42], ["radar", .36], ["outpost", .38], ["helibase", .40],
    ["outpost", .38], ["airstrip", .36], ["naval_post", .38], ["outpost", .36], ["outpost", .34]],
  medium: [["depot", .52], ["airbase", .44], ["shipyard", .44], ["outpost", .52], ["helibase", .54], ["radar", .48], ["depot", .46], ["airstrip", .52],
    ["naval_post", .52], ["outpost", .48], ["airstrip", .48], ["outpost", .48], ["radar", .44], ["naval_post", .46], ["helibase", .48], ["outpost", .44]],
  large: [["air_command", .62], ["depot", .78], ["shipyard", .60], ["airbase", .74], ["missile_base", .66], ["depot", .74], ["helibase", .80], ["radar", .74],
    ["airbase", .70], ["shipyard", .58], ["depot", .72], ["outpost", .74], ["naval_post", .72], ["airbase", .66], ["radar", .68], ["missile_base", .60],
    ["depot", .68], ["helibase", .70], ["outpost", .70], ["shipyard", .54], ["airbase", .62], ["depot", .64], ["naval_post", .64], ["outpost", .64]],
};
// Se o tipo previsto não couber em lugar nenhum, tenta o menor equivalente antes de desistir.
const FALLBACK = { depot: ["outpost", .8], airbase: ["airstrip", .9], air_command: ["airbase", .9], shipyard: ["naval_post", .9], missile_base: ["radar", .9] };

export function countryTier(areaCells) {
  return areaCells < 70 ? "micro" : areaCells < 300 ? "small" : areaCells < 1000 ? "medium" : "large";
}

const DEG = Math.PI / 180;
const LAND_ANGLES = [0, 90, 45, 135, 22.5, 67.5, 112.5, 157.5].map((a) => a * DEG);
const SEA_ANGLES = [...Array(16).keys()].map((i) => i * 22.5 * DEG);
const wrap = (x) => ((x % MAP_W) + MAP_W) % MAP_W;
const dx = (a, b) => { const d = Math.abs(a - b); return d > MAP_W / 2 ? MAP_W - d : d; };

/** Visita os pixels sob a pegada girada por rotation.y = ang (mesma convenção do Godot). */
function footprint(cx, cy, ang, w, l, visit) {
  const c = Math.cos(ang), s = Math.sin(ang);
  const r = Math.ceil(Math.hypot(w, l) / 2) + 1;
  for (let py = Math.floor(cy) - r; py <= Math.floor(cy) + r; py++) {
    for (let px = Math.floor(cx) - r; px <= Math.floor(cx) + r; px++) {
      const ox = px + .5 - cx, oz = py + .5 - cy;
      const lx = ox * c - oz * s, lz = ox * s + oz * c;
      if (Math.abs(lx) > w / 2 || Math.abs(lz) > l / 2) continue;
      if (visit(wrap(px), py, lz) === false) return false;
    }
  }
  return true;
}

export function fitsInland(cls, idx, cx, cy, ang, kind, scale, margin = EDGE_MARGIN_PX) {
  const [w, l] = FOOTPRINT_PX[kind];
  return footprint(cx, cy, ang, w * scale + margin, l * scale + margin,
    (x, y) => y >= 0 && y < MAP_H && cls[y * MAP_W + x] === idx);
}

/** Porto: metade de terra no país, metade de mar no oceano, nada em solo estrangeiro. Nota de 0 a 1. */
export function coastalScore(cls, idx, cx, cy, ang, kind, scale) {
  const [w, l] = FOOTPRINT_PX[kind];
  let landOk = 0, land = 0, seaOk = 0, sea = 0;
  const clean = footprint(cx, cy, ang, w * scale + EDGE_MARGIN_PX, l * scale + EDGE_MARGIN_PX, (x, y, lz) => {
    if (y < 0 || y >= MAP_H) return false;
    const v = cls[y * MAP_W + x];
    if (v !== idx && v !== OCEAN) return false;
    if (lz < 0) { land++; if (v === idx) landOk++; } else { sea++; if (v === OCEAN) seaOk++; }
    return true;
  });
  return !clean || !land || !sea ? 0 : Math.min(landOk / land, seaOk / sea);
}

/**
 * cells: [[gx, gy, distância até a fronteira em células]] do país; shore: células de costa com canal navegável.
 * channelFor(shoreItem) devolve a rota até a água navegável, ou null.
 */
export function planFacilities({ cls, idx, areaCells, cells, heart, shore, channelFor }) {
  const out = { depot_sites: [], airbase_sites: [], naval_sites: [], support_sites: [] };
  const placed = [];
  const tier = countryTier(areaCells);
  const step = tier === "micro" ? 1 : 2;
  const spots = [];
  for (const [gx, gy, edt] of cells) {
    for (let q = 0; q < 4; q += step) for (let p = 0; p < 4; p += step) spots.push([gx * 4 + p + step / 2, gy * 4 + q + step / 2, edt]);
  }
  const radius = (kind, scale) => Math.hypot(...FOOTPRINT_PX[kind]) * scale / 2;
  const gap = (x, y, r) => {
    let best = Infinity;
    for (const s of placed) best = Math.min(best, Math.hypot(dx(x, s.px[0]), y - s.px[1]) - r - s.r);
    return best;
  };
  const cap = Math.sqrt(areaCells) * 4 * .75;
  const clear = tier === "micro" ? .6 : tier === "small" ? 1.5 : 4;

  function tryLand(kind, scale) {
    const r = radius(kind, scale);
    const ranked = [];
    for (const [x, y, edt] of spots) {
      const g = placed.length ? gap(x, y, r) : 0;
      if (placed.length && g < clear) continue;
      const spread = placed.length ? Math.min(g, cap) : -Math.hypot(dx(x, heart[0]), y - heart[1]);
      ranked.push([spread + Math.min(edt, 4) * (placed.length ? cap * .05 : .5), x, y]);
    }
    ranked.sort((a, b) => b[0] - a[0] || a[1] - b[1] || a[2] - b[2]);
    for (const [, x, y] of ranked) for (const ang of LAND_ANGLES) {
      if (fitsInland(cls, idx, x, y, ang, kind, scale)) return { x, y, ang };
    }
    return null;
  }

  // O primeiro porto fica no território principal; ilhas distantes só depois dele, ou se ele não tiver costa que sirva
  const own = new Set(cells.map(([x, y]) => y * 512 + x)), mainland = new Set();
  let rest = [...own];
  while (rest.length > mainland.size) {
    const part = new Set([rest[0]]), queue = [rest[0]];
    for (const c of queue) {
      const x = c % 512, y = (c - x) / 512;
      for (const n of [y * 512 + (x + 1) % 512, y * 512 + (x + 511) % 512, c + 512, c - 512]) if (own.has(n) && !part.has(n)) { part.add(n); queue.push(n); }
    }
    if (part.size > mainland.size) { mainland.clear(); part.forEach((c) => mainland.add(c)); }
    rest = rest.filter((c) => !part.has(c));
  }
  const homeShore = shore.filter((a) => mainland.has(a.ly * 512 + a.lx));

  function trySea(kind, scale) {
    return (!out.naval_sites.length && trySeaOn(homeShore, kind, scale)) || trySeaOn(shore, kind, scale);
  }

  function trySeaOn(anchors, kind, scale) {
    const r = radius(kind, scale);
    let best = null;
    for (const a of anchors) {
      const bx = (a.lx + a.wx) * 2 + 2, by = (a.ly + a.wy) * 2 + 2;
      if (Math.abs(a.lx - a.wx) > 1) continue;
      const g = placed.length ? gap(bx, by, r) : cap;
      if (g < clear) continue;
      const base = Math.min(g, cap) / cap;
      if (best && base + .5 <= best.score) continue;
      for (let oy = -3; oy <= 3; oy++) for (let ox = -3; ox <= 3; ox++) for (const ang of SEA_ANGLES) {
        const s = coastalScore(cls, idx, bx + ox, by + oy, ang, kind, scale);
        if (s < .56) continue;
        const score = base * .7 + s * .5;
        if (best && score <= best.score) continue;
        if (placed.length && gap(bx + ox, by + oy, r) < clear) continue;
        const ch = channelFor(a);
        if (ch) best = { score, x: bx + ox, y: by + oy, ang, water: [a.wx * 4 + 2, a.wy * 4 + 2], ch };
      }
    }
    return best;
  }

  const r1 = (v) => Math.round(v * 10) / 10;
  for (const [wanted, wantedScale] of PLANS[tier]) {
    const options = [[wanted, wantedScale]];
    if (FALLBACK[wanted]) options.push([FALLBACK[wanted][0], wantedScale * FALLBACK[wanted][1]]);
    if (tier === "micro") options.push([wanted, .18]);
    if (tier === "small" && wanted === "naval_post") options.push([wanted, .28]);
    for (const [kind, rawScale] of options) {
      const naval = FAMILY[kind] === "naval_sites";
      if (naval && !shore.length) break;
      const scale = Math.round(rawScale * 100) / 100;
      const hit = naval ? trySea(kind, scale) : tryLand(kind, scale);
      if (!hit) continue;
      const site = { kind, gx: hit.x / 4, gy: hit.y / 4, px: [r1(hit.x), r1(hit.y)], angle_rad: Math.round(hit.ang * 1000) / 1000, scale };
      if (naval) { site.water_px = hit.water; site.channel_px = hit.ch; }
      out[FAMILY[kind]].push(site);
      placed.push({ ...site, r: radius(kind, scale) });
      break;
    }
  }
  // País com mar sempre tem porto: em litoral curto, tenta um cais cada vez menor
  if (shore.length && !out.naval_sites.length) {
    for (const scale of [.30, .24, .19]) {
      const hit = trySea("naval_post", scale);
      if (!hit) continue;
      const site = { kind: "naval_post", gx: hit.x / 4, gy: hit.y / 4, px: [r1(hit.x), r1(hit.y)], angle_rad: Math.round(hit.ang * 1000) / 1000, scale, water_px: hit.water, channel_px: hit.ch };
      out.naval_sites.push(site); placed.push({ ...site, r: radius("naval_post", scale) });
      break;
    }
  }
  // Território estreito demais para a folga normal: um único posto mínimo, ainda dentro da fronteira
  for (const scale of [.22, .18, .15]) {
    if (placed.length) break;
    for (const [x, y] of spots) {
      const ang = LAND_ANGLES.find((a) => fitsInland(cls, idx, x, y, a, "outpost", scale, 1.2));
      if (ang === undefined) continue;
      const site = { kind: "outpost", gx: x / 4, gy: y / 4, px: [r1(x), r1(y)], angle_rad: Math.round(ang * 1000) / 1000, scale };
      out.depot_sites.push(site); placed.push({ ...site, r: 1 });
      break;
    }
  }
  return { tier, ...out };
}

/** Litoral estreito demais para um cais inteiro (ex.: Iraque): posto naval em solo próprio, o mais perto possível do mar. */
export function nearestPort(cls, idx, seaX, seaY, reach = 24) {
  const spots = [];
  for (let oy = -reach; oy <= reach; oy++) for (let ox = -reach; ox <= reach; ox++) spots.push([Math.hypot(ox, oy), seaX + ox, seaY + oy]);
  spots.sort((p, q) => p[0] - q[0]);
  for (const scale of [.34, .28, .22]) {
    for (const [, x, y] of spots) for (const ang of SEA_ANGLES) {
      const own = footprint(x, y, ang, 13 * scale + EDGE_MARGIN_PX, 17 * scale + EDGE_MARGIN_PX, (px, py) => {
        const v = cls[py * MAP_W + px];
        return v === idx || v === OCEAN;
      });
      if (own) return { x, y, ang: Math.round(ang * 1000) / 1000, scale };
    }
  }
  return null;
}
