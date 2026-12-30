#!/usr/bin/env node
/**
 * Gera o relevo, o fundo do mar e a cor do terreno do mapa a partir do ETOPO2v2c (ver docs/MAP_ELEVATION_ATTRIBUTION.md).
 *
 *   world_relief_w.png / world_relief_e.png  4096x4096 cada: metades oeste e leste do relevo (8192x4096 no total)
 *   world_relief.png                         4096x2048: o mesmo relevo, para os níveis leves e médio
 *   world_depth.png                          4096x2048: profundidade do mar (0 = litoral, 1 = 6000 m ou mais)
 *   world_base_neutral.png                   2048x1024: cor de cada tipo de terreno e grade do oceano
 *
 * O relevo é guardado já iluminado, só no canal vermelho: 0,5 é terreno plano, acima é encosta clara,
 * abaixo é sombra ou vale. Um canal só ocupa metade da memória de um mapa de normais.
 * Só o litoral sai de world_region_field.png, para o relevo acabar exatamente onde o mapa desenha a costa.
 *
 * Uso: node tools/bake_terrain_detail.mjs <ETOPO2v2c_i2_LSB.bin>
 */
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { LAT_MAX, LAT_MIN } from "./map_raster.mjs";
import { readPng, writePng } from "./png.mjs";

const MAP_DIR = path.join(path.dirname(fileURLToPath(import.meta.url)), "../assets/map");
if (!process.argv[2]) throw new Error("Uso: node tools/bake_terrain_detail.mjs <ETOPO2v2c_i2_LSB.bin>");
const DEM_W = 10800, DEM_H = 5400, EARTH_R = 6371000, RAD = Math.PI / 180;
const W = 8192, H = 4096, K = W / 2048;
const LIGHT = [-0.62, -0.58, 0.53].map((v, _, a) => v / Math.hypot(...a));
const FILL = [0.55, -0.62, 0.56].map((v, _, a) => v / Math.hypot(...a)); // luz de apoio: separa encostas paralelas à principal

const clamp = (v, lo, hi) => (v < lo ? lo : v > hi ? hi : v);
const smooth = (a, b, v) => { const t = clamp((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
const lonAt = (x, k) => (((x + 0.5) / k) / 2047) * 360 - 180;
const latAt = (y, k) => LAT_MAX - (((y + 0.5) / k) / 1023) * (LAT_MAX - LAT_MIN);

const demBuf = fs.readFileSync(process.argv[2]);
if (demBuf.length !== DEM_W * DEM_H * 2) throw new Error(`Tamanho inesperado do ETOPO2v2c: ${demBuf.length}`);
const dem = new Int16Array(demBuf.buffer, demBuf.byteOffset, DEM_W * DEM_H);

// Altitude na grade do mapa, por interpolação cúbica: a grade do DEM é só 1,3 vez mais fina
const cubic = (t) => [((-0.5 * t + 1) * t - 0.5) * t, (1.5 * t - 2.5) * t * t + 1, ((-1.5 * t + 2) * t + 0.5) * t, (0.5 * t - 0.5) * t * t];
const elev = new Float32Array(W * H);
const cols = Array.from({ length: W }, (_, x) => {
  const s = ((lonAt(x, K) + 180) / 360) * DEM_W - 0.5, i = Math.floor(s);
  return { idx: [-1, 0, 1, 2].map((d) => (i + d + DEM_W) % DEM_W), w: cubic(s - i) };
});
for (let y = 0; y < H; y++) {
  const s = ((90 - latAt(y, K)) / 180) * DEM_H - 0.5, i = Math.floor(s), wy = cubic(s - i);
  const rows = [-1, 0, 1, 2].map((d) => clamp(i + d, 0, DEM_H - 1) * DEM_W);
  for (let x = 0; x < W; x++) {
    const { idx, w } = cols[x];
    let v = 0;
    for (let r = 0; r < 4; r++) v += wy[r] * (w[0] * dem[rows[r] + idx[0]] + w[1] * dem[rows[r] + idx[1]] + w[2] * dem[rows[r] + idx[2]] + w[3] * dem[rows[r] + idx[3]]);
    elev[y * W + x] = v;
  }
}

/** Média móvel nos dois eixos, repetida: aproxima um desfoque gaussiano. */
function blur(src, radius, passes) {
  let a = src.slice(), b = new Float32Array(W * H);
  const n = radius * 2 + 1;
  for (let p = 0; p < passes; p++) {
    for (let y = 0; y < H; y++) {
      const o = y * W;
      let sum = 0;
      for (let d = -radius; d <= radius; d++) sum += a[o + ((d + W) % W)];
      for (let x = 0; x < W; x++) { b[o + x] = sum / n; sum += a[o + ((x + radius + 1) % W)] - a[o + ((x - radius + W) % W)]; }
    }
    const sum = new Float64Array(W);
    for (let d = -radius; d <= radius; d++) { const o = clamp(d, 0, H - 1) * W; for (let x = 0; x < W; x++) sum[x] += b[o + x]; }
    for (let y = 0; y < H; y++) {
      const o = y * W, add = Math.min(H - 1, y + radius + 1) * W, sub = Math.max(0, y - radius) * W;
      for (let x = 0; x < W; x++) { a[o + x] = sum[x] / n; sum[x] += b[add + x] - b[sub + x]; }
    }
  }
  return a;
}

const DY = (EARTH_R * ((LAT_MAX - LAT_MIN) / 1023) * RAD) / K;
const DLON = ((360 / 2047) * RAD) / K;
// Abaixo desta inclinação (já exagerada) o DEM mostra degraus e emendas dos levantamentos, não terreno
const NOISE_SLOPE = 0.075;
const FLAT = LIGHT[2] * 0.8 + FILL[2] * 0.2;

/** Soma em `out` a iluminação de uma versão do terreno, medindo a inclinação a cada `step` pontos. */
function addShade(out, h, step, exaggeration, weight) {
  for (let y = 0; y < H; y++) {
    const dx = 2 * step * EARTH_R * Math.max(Math.cos(latAt(y, K) * RAD), Math.cos(75 * RAD)) * DLON, dy = 2 * step * DY;
    const up = Math.max(0, y - step) * W, mid = y * W, down = Math.min(H - 1, y + step) * W;
    for (let x = 0; x < W; x++) {
      const nx = (-(h[mid + ((x + step) % W)] - h[mid + ((x - step + W) % W)]) / dx) * exaggeration;
      const ny = (-(h[down + x] - h[up + x]) / dy) * exaggeration;
      const inv = 1 / Math.sqrt(nx * nx + ny * ny + 1);
      const slope2 = nx * nx + ny * ny, keep = slope2 / (slope2 + NOISE_SLOPE * NOISE_SLOPE);
      const main = Math.max(0, (nx * LIGHT[0] + ny * LIGHT[1] + LIGHT[2]) * inv);
      const fill = Math.max(0, (nx * FILL[0] + ny * FILL[1] + FILL[2]) * inv);
      out[mid + x] += (main * 0.8 + fill * 0.2 - FLAT) * weight * keep;
    }
  }
}

/** Relevo completo: detalhe fino, forma das serras, massa das cordilheiras e vales escurecidos. */
function shadeOf(h, gain, valley) {
  const out = new Float32Array(W * H);
  const b2 = blur(h, 2, 2), b8 = blur(h, 8, 2);
  addShade(out, h, 1, 15 * gain, 0.55);
  addShade(out, b2, 2, 24 * gain, 0.45);
  addShade(out, b8, 6, 48 * gain, 0.35);
  for (let i = 0; i < out.length; i++) out[i] += Math.tanh((h[i] - b8[i]) / valley) * 0.16;
  return out;
}

console.log("Relevo da terra e do fundo do mar...");
const landH = elev.map((v) => Math.max(0, v));
const land = shadeOf(landH, 1, 420);
const sea = shadeOf(elev.map((v) => Math.min(0, v)), 0.55, 900);

const field = readPng(path.join(MAP_DIR, "world_region_field.png"));
/** Distância do litoral em pixels do mapa, positiva em terra; mesma leitura interpolada do shader. */
function coastAt(x, y, k) {
  const fx = (x + 0.5) / k - 0.5, fy = (y + 0.5) / k - 0.5;
  const x0 = Math.floor(fx), y0 = Math.floor(fy), tx = fx - x0, ty = fy - y0;
  const at = (px, py) => field.data[(clamp(py, 0, 1023) * 2048 + clamp(px, 0, 2047)) * field.ch + 2];
  const v = (at(x0, y0) * (1 - tx) + at(x0 + 1, y0) * tx) * (1 - ty) + (at(x0, y0 + 1) * (1 - tx) + at(x0 + 1, y0 + 1) * tx) * ty;
  return ((v - 128) / 127) * 6;
}

const relief = new Float32Array(W * H);
for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
  const i = y * W + x, t = smooth(-0.12, 0.12, coastAt(x, y, K));
  relief[i] = 0.5 + 0.5 * Math.tanh((sea[i] * (1 - t) + land[i] * t) * 1.35);
}

const red = (w, h, get) => {
  const px = Buffer.alloc(w * h * 3);
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) px[(y * w + x) * 3] = Math.round(clamp(get(x, y), 0, 1) * 255);
  return px;
};
const half = (src) => (x, y) => { const i = y * 2 * W + x * 2; return (src[i] + src[i + 1] + src[i + W] + src[i + W + 1]) / 4; };
const depth = elev.map((v) => Math.sqrt(clamp(-v / 6000, 0, 1)));

// Cor do terreno. Desertos e florestas são manchas aproximadas [lon, lat, raio lon, raio lat]: dão clima ao mapa,
// não servem de dado geográfico. A cor é discreta de propósito: a cor de cada país continua mandando.
const DESERTS = [[2, 23, 21, 8], [15, 24, 15, 8], [25, 24, 13, 8], [46, 23, 11, 9], [58, 32, 9, 6], [60, 41, 10, 5], [71, 27, 4, 4], [83, 39, 9, 4], [104, 42, 11, 4], [17, -23, 6, 7], [128, -25, 14, 7], [-69, -22, 3, 8], [-68, -43, 4, 7], [-111, 33, 8, 7], [45, 7, 5, 5]];
const FORESTS = [[-62, -5, 14, 9], [20, 0, 11, 6], [-8, 7, 6, 3], [105, 2, 12, 9], [118, 0, 9, 6], [140, -5, 9, 4], [-85, 13, 6, 5], [98, 20, 6, 7], [-52, -26, 5, 5], [49, -18, 2, 6]];
const near = (list, lon, lat) => { let m = 0; for (const [a, b, ra, rb] of list) m = Math.max(m, 1 - smooth(0.55, 1.25, Math.hypot((lon - a) / ra, (lat - b) / rb))); return m; };
const mixc = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t);
const wobble = (x, y) => Math.sin(x * 0.041 + Math.sin(y * 0.063) * 2.1) * 1.4 + Math.sin(y * 0.052 + Math.sin(x * 0.037) * 1.7) * 1.4 + Math.sin((x + y) * 0.13) * 0.5;
const base = Buffer.alloc(2048 * 1024 * 3);
for (let y = 0; y < 1024; y++) for (let x = 0; x < 2048; x++) {
  const lat = latAt(y, 1), lon = lonAt(x, 1), polar = Math.abs(lat) / 90;
  let c;
  if (coastAt(x, y, 1) > -1.5) { // passa um pouco da costa para a borda não misturar com o mar
    let h = 0;
    for (let d = 0; d < 16; d++) h += landH[(y * K + (d >> 2)) * W + x * K + (d & 3)] / 16;
    const la = lat + wobble(x, y), lo = lon + wobble(y + 300, x);
    c = mixc([50, 57, 55], [43, 57, 52], smooth(44, 56, Math.abs(la)));       // temperado -> mata fria
    c = mixc([55, 58, 50], c, smooth(16, 34, Math.abs(la)));                  // savana nos trópicos
    c = mixc(c, [36, 56, 47], near(FORESTS, lo, la));
    c = mixc(c, [82, 72, 56], near(DESERTS, lo, la));
    c = mixc(c, [64, 70, 74], smooth(62, 72, la));                            // tundra
    c = mixc(c, [68, 67, 66], smooth(1200, 3200, h) * 0.75);                  // montanha
    const snowLine = 5600 - Math.max(0, Math.abs(la) - 15) * 82;
    c = mixc(c, [112, 120, 128], smooth(snowLine, snowLine + 900, h) * 0.8);  // neve
    if (lon > -74 && lon < -11 && lat > 59 && h > 900) c = mixc(c, [118, 127, 136], smooth(900, 1700, h)); // gelo da Groenlândia
  } else {
    const grid = (v) => { const m = ((v % 15) + 15) % 15; return Math.min(m, 15 - m) < 0.09; };
    const line = grid(lat) || grid(lon) ? 1 : 0;
    c = [16 - polar * 3 + line * 6, 25 - polar * 4 + line * 8, 36 - polar * 5 + line * 10];
  }
  for (let k = 0; k < 3; k++) base[(y * 2048 + x) * 3 + k] = Math.round(c[k]);
}

writePng(path.join(MAP_DIR, "world_relief_w.png"), W / 2, H, red(W / 2, H, (x, y) => relief[y * W + x]));
writePng(path.join(MAP_DIR, "world_relief_e.png"), W / 2, H, red(W / 2, H, (x, y) => relief[y * W + x + W / 2]));
writePng(path.join(MAP_DIR, "world_relief.png"), W / 2, H / 2, red(W / 2, H / 2, half(relief)));
writePng(path.join(MAP_DIR, "world_depth.png"), W / 2, H / 2, red(W / 2, H / 2, half(depth)));
writePng(path.join(MAP_DIR, "world_base_neutral.png"), 2048, 1024, base);
for (const f of ["world_relief_w", "world_relief_e", "world_relief", "world_depth", "world_base_neutral"]) console.log(`${f}.png ${(fs.statSync(path.join(MAP_DIR, f + ".png")).size / 1048576).toFixed(1)} MB`);
