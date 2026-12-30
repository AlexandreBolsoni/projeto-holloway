#!/usr/bin/env node
/**
 * Gera o campo de distâncias das fronteiras usado pelos shaders do mapa (um PNG por modo).
 *
 * R e G: distância com sinal até a fronteira de dois conjuntos de países. Os países são pintados com
 *        4 cores (vizinhos nunca repetem) e cada canal guarda um bit da cor, então toda fronteira
 *        troca o sinal de pelo menos um canal. Isso permite interpolar sem criar linhas falsas.
 * B:     distância com sinal até o litoral (positivo em terra).
 * A:     255 - dono do ponto (0 oceano, 1..N países do modo, 127 país neutro). Fica invertido para a
 *        transparência ser sempre alta: importadores alteram a cor de pontos quase transparentes.
 *
 * Uso: node tools/bake_region_field.mjs [free|story] [largura]
 */
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { lonlatToXY } from "./map_raster.mjs";
import { readPng, writePng } from "./png.mjs";

const TOOLS = path.dirname(fileURLToPath(import.meta.url));
const MAP_DIR = path.join(TOOLS, "../assets/map");
const BASE_W = 2048;
const BASE_H = 1024;
/** Alcance do campo, em pixels do mapa 2048x1024. Tem que bater com REGION_RANGE em map_regions.gdshaderinc. */
const RANGE = 6.0;
const NEUTRAL = 127;
const OCEAN = 0;

const modes = process.argv[2] ? [process.argv[2]] : ["free", "story"];
const W = Number(process.argv[3] || 2048);
const H = W / 2;
const K = W / BASE_W;

/** Preenche `buf` com `val` nos pontos cujo centro está dentro do polígono. */
function fill(rings, buf, w, h, val, visit) {
  let y0 = Infinity, y1 = -Infinity;
  for (const p of rings[0]) { y0 = Math.min(y0, p[1]); y1 = Math.max(y1, p[1]); }
  for (let y = Math.max(0, Math.ceil(y0 - 0.5)); y <= Math.min(h - 1, Math.floor(y1 - 0.5)); y++) {
    const yf = y + 0.5, xs = [];
    for (const ring of rings) for (let i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      const [ax, ay] = ring[j], [bx, by] = ring[i];
      if ((ay <= yf) !== (by <= yf)) xs.push(ax + ((yf - ay) / (by - ay)) * (bx - ax));
    }
    xs.sort((a, b) => a - b);
    for (let k = 0; k + 1 < xs.length; k += 2) {
      for (let x = Math.max(0, Math.ceil(xs[k] - 0.5)); x <= Math.min(w - 1, Math.floor(xs[k + 1] - 0.5)); x++) {
        if (visit) visit(y * w + x); else buf[y * w + x] = val;
      }
    }
  }
}

const geo = JSON.parse(fs.readFileSync(path.join(TOOLS, "ne_50m_admin_0_countries.geojson"), "utf8"));
const features = geo.features
  .filter((f) => f.properties.ADM0_A3 !== "ATA")
  .map((f) => {
    const polys = f.geometry.type === "Polygon" ? [f.geometry.coordinates] : f.geometry.coordinates;
    return {
      name: f.properties.ADM0_A3,
      polys: polys.map((poly) => poly.map((ring) => ring.map(([lon, lat]) => [...lonlatToXY(lon, lat, BASE_W, BASE_H), Math.abs(lon) > 179.99]))),
    };
  });

/** Dono de cada país neste modo, lido do mapa de identificação que a simulação já usa. */
function ownersFrom(mode) {
  const free = mode === "free";
  const png = readPng(path.join(MAP_DIR, free ? "free_mode_id_map.png" : "world_id_map.png"));
  return features.map((feat) => {
    const votes = new Map();
    for (const poly of feat.polys) fill(poly, null, BASE_W, BASE_H, 0, (i) => {
      const r = png.data[i * png.ch], g = png.data[i * png.ch + 1];
      const id = g > 127 ? (free ? Math.floor((r + 3) / 6) : Math.floor((r + 14) / 28)) : 0;
      votes.set(id, (votes.get(id) || 0) + 1);
    });
    const [id] = [...votes].sort((a, b) => b[1] - a[1])[0] || [0];
    return id || NEUTRAL;
  });
}

/** 4 cores sem repetir entre vizinhos: sempre decide primeiro o país com menos opções. */
function colorRegions(count, edges) {
  const adj = Array.from({ length: count }, () => new Set());
  for (const [a, b] of edges) { adj[a].add(b); adj[b].add(a); }
  const color = new Int8Array(count).fill(-1);
  let steps = 0;
  const solve = (left) => {
    if (!left) return true;
    if (++steps > 2e6) throw new Error("Coloração de 4 cores não convergiu");
    let pick = -1, bestFree = 5, bestDeg = -1, options = [];
    for (let i = 0; i < count; i++) {
      if (color[i] >= 0) continue;
      const used = new Set([...adj[i]].map((n) => color[n]));
      const free = [0, 1, 2, 3].filter((c) => !used.has(c));
      if (free.length < bestFree || (free.length === bestFree && adj[i].size > bestDeg)) { pick = i; bestFree = free.length; bestDeg = adj[i].size; options = free; }
    }
    for (const c of options) { color[pick] = c; if (solve(left - 1)) return true; }
    color[pick] = -1;
    return false;
  };
  if (!solve(count)) throw new Error("O mapa não aceita 4 cores");
  return color;
}

for (const mode of modes) {
  const t0 = Date.now();
  const owners = ownersFrom(mode);
  // Países com o mesmo dono jogável viram uma região só (repúblicas da URSS não têm linha entre si)
  const regionOf = [], regionOwner = [];
  const byOwner = new Map();
  owners.forEach((owner, i) => {
    if (owner !== NEUTRAL && byOwner.has(owner)) { regionOf[i] = byOwner.get(owner); return; }
    regionOf[i] = regionOwner.length;
    if (owner !== NEUTRAL) byOwner.set(owner, regionOf[i]);
    regionOwner.push(owner);
  });

  // Trechos de fronteira: quem está de cada lado (-1 = oceano)
  const segments = new Map();
  features.forEach((feat, i) => {
    for (const poly of feat.polys) for (const ring of poly) for (let k = 0, j = ring.length - 1; k < ring.length; j = k++) {
      const a = ring[j], b = ring[k];
      if ((a[0] === b[0] && a[1] === b[1]) || (a[2] && b[2])) continue; // corte artificial em 180°
      const ka = `${a[0].toFixed(3)},${a[1].toFixed(3)}`, kb = `${b[0].toFixed(3)},${b[1].toFixed(3)}`;
      const key = ka < kb ? ka + "|" + kb : kb + "|" + ka;
      const seg = segments.get(key);
      if (seg) seg.sides.add(regionOf[i]); else segments.set(key, { a, b, sides: new Set([regionOf[i]]), hits: 0 });
      segments.get(key).hits++;
    }
  });
  const edges = [];
  for (const s of segments.values()) if (s.sides.size === 2) edges.push([...s.sides]);
  const color = colorRegions(regionOwner.length, edges);

  // Região no centro de cada ponto
  const region = new Int16Array(W * H).fill(-1);
  features.forEach((feat, i) => {
    for (const poly of feat.polys) fill(poly.map((r) => r.map((p) => [p[0] * K, p[1] * K])), region, W, H, regionOf[i]);
  });

  const dist = [0, 1, 2].map(() => new Float32Array(W * H).fill(RANGE));
  for (const s of segments.values()) {
    const sides = [...s.sides];
    if (sides.length === 1 && s.hits > 1) continue; // divisa interna da mesma região
    const codes = (r) => (r < 0 ? [0, 0, 0] : [color[r] & 1, color[r] >> 1, 1]);
    const ca = codes(sides[0]), cb = codes(sides.length > 1 ? sides[1] : -1);
    const touched = [0, 1, 2].filter((c) => ca[c] !== cb[c]);
    const [ax, ay] = s.a, dx = s.b[0] - ax, dy = s.b[1] - ay, len2 = dx * dx + dy * dy;
    const x0 = Math.max(0, Math.floor((Math.min(ax, ax + dx) - RANGE) * K)), x1 = Math.min(W - 1, Math.ceil((Math.max(ax, ax + dx) + RANGE) * K));
    const y0 = Math.max(0, Math.floor((Math.min(ay, ay + dy) - RANGE) * K)), y1 = Math.min(H - 1, Math.ceil((Math.max(ay, ay + dy) + RANGE) * K));
    for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) {
      const px = (x + 0.5) / K - ax, py = (y + 0.5) / K - ay;
      const t = Math.max(0, Math.min(1, (px * dx + py * dy) / len2));
      const d = Math.hypot(px - t * dx, py - t * dy);
      const i = y * W + x;
      for (const c of touched) if (d < dist[c][i]) dist[c][i] = d;
    }
  }

  const out = Buffer.alloc(W * H * 4);
  let jumps = 0;
  for (let i = 0; i < W * H; i++) {
    const r = region[i];
    const bits = r < 0 ? [0, 0, 0] : [color[r] & 1, color[r] >> 1, 1];
    for (let c = 0; c < 3; c++) out[i * 4 + c] = 128 + (bits[c] ? 1 : -1) * Math.max(1, Math.round((dist[c][i] / RANGE) * 127)); // nunca 128: o sinal diz o lado
    out[i * 4 + 3] = 255 - (r < 0 ? OCEAN : regionOwner[r]);
    if (i % W) for (let c = 0; c < 3; c++) if (Math.abs(out[i * 4 + c] - out[i * 4 - 4 + c]) > (127 / RANGE / K) * 3) { jumps++; break; }
  }
  const file = path.join(MAP_DIR, `${mode === "free" ? "free_mode" : "world"}_region_field.png`);
  writePng(file, W, H, out);
  console.log(`${mode}: ${W}x${H}, ${regionOwner.length} regiões, ${byOwner.size} países do modo, ${segments.size} trechos, saltos ${jumps}, ${(fs.statSync(file).size / 1024).toFixed(0)} KB, ${Date.now() - t0} ms`);
}
