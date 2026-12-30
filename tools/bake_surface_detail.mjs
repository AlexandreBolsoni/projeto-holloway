#!/usr/bin/env node
/**
 * Gera assets/hangar/surface_detail.png (512x512, repetível em todos os lados), usada pelos veículos e pelo
 * hangar da oficina nos níveis médio, alto e ultra:
 *   R, G = mapa de normais (inclinação da superfície; 0,5 = plano)
 *   B    = rugosidade (0,5 = a do material; acima = mais fosco, abaixo = mais polido)
 *   A    = desgaste (0 = pintura inteira, 1 = riscada ou lascada até o metal)
 * Tudo é ruído procedural com semente fixa: rodar de novo dá o mesmo arquivo.
 *
 * Uso: node tools/bake_surface_detail.mjs
 */
import path from "node:path";
import { fileURLToPath } from "node:url";
import { writePng } from "./png.mjs";

const OUT = path.join(path.dirname(fileURLToPath(import.meta.url)), "../assets/hangar/surface_detail.png");
const N = 512;
const clamp01 = (v) => Math.min(1, Math.max(0, v));
const smooth = (a, b, v) => { const t = clamp01((v - a) / (b - a)); return t * t * (3 - 2 * t); };
const hash = (x, y, s) => { let h = Math.imul(x, 374761393) ^ Math.imul(y, 668265263) ^ Math.imul(s, 1274126177); h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296; };

/** Ruído suave que se repete a cada `cells` células. */
function noise(u, v, cells, seed) {
  const x = u * cells, y = v * cells, i = Math.floor(x), j = Math.floor(y);
  const fx = x - i, fy = y - j, sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy);
  const h = (a, b) => hash(((a % cells) + cells) % cells, ((b % cells) + cells) % cells, seed);
  const top = h(i, j) * (1 - sx) + h(i + 1, j) * sx, bot = h(i, j + 1) * (1 - sx) + h(i + 1, j + 1) * sx;
  return top * (1 - sy) + bot * sy;
}
const fbm = (u, v, cells, seed, oct) => { let s = 0, a = 0.5, n = 0; for (let o = 0; o < oct; o++) { s += a * noise(u, v, cells << o, seed + o); n += a; a *= 0.5; } return s / n; };

const height = new Float32Array(N * N), rough = new Float32Array(N * N), wear = new Float32Array(N * N);
for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
  const u = x / N, v = y / N, p = y * N + x;
  const blotch = fbm(u, v, 5, 11, 4), grain = fbm(u, v, 64, 23, 3), waves = fbm(u, v, 7, 31, 2);
  // Lascas: ilhas pequenas e raras, com contorno irregular
  const chip = smooth(0.70, 0.735, fbm(u, v, 14, 47, 4) * 0.86 + blotch * 0.20);
  height[p] = waves * 5.0 + grain * 1.7 - chip * 1.1;
  rough[p] = 0.5 + (blotch - 0.5) * 0.75 + (grain - 0.5) * 0.30;
  wear[p] = chip;
}
// Riscos finos em direções variadas, atravessando a emenda sem corte
for (let k = 0; k < 70; k++) {
  const ang = (hash(k, 1, 5) - 0.5) * 1.1 + (k % 5 === 0 ? 1.4 : 0), len = 20 + hash(k, 2, 5) * 95, amp = 0.25 + hash(k, 3, 5) * 0.55;
  let px = hash(k, 4, 5) * N, py = hash(k, 5, 5) * N;
  for (let t = 0; t < len; t += 0.5) {
    const fade = Math.sin((t / len) * Math.PI) * amp;
    const p = (((Math.round(py) % N) + N) % N) * N + (((Math.round(px) % N) + N) % N);
    height[p] = Math.min(height[p], height[p] - fade * 0.5); wear[p] = Math.max(wear[p], fade * 0.8); rough[p] -= fade * 0.10;
    px += Math.cos(ang) * 0.5; py += Math.sin(ang) * 0.5;
  }
}
const out = Buffer.alloc(N * N * 4), at = (x, y) => height[((y + N) % N) * N + ((x + N) % N)];
for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
  const p = y * N + x, dx = (at(x - 1, y) - at(x + 1, y)) * 0.5, dy = (at(x, y - 1) - at(x, y + 1)) * 0.5;
  out[p * 4] = Math.round(clamp01(0.5 + dx * 0.9) * 255); out[p * 4 + 1] = Math.round(clamp01(0.5 + dy * 0.9) * 255);
  out[p * 4 + 2] = Math.round(clamp01(rough[p]) * 255); out[p * 4 + 3] = Math.round(clamp01(wear[p]) * 255);
}
writePng(OUT, N, N, out);
console.log("OK " + OUT);
