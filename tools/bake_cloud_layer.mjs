#!/usr/bin/env node
/**
 * Gera assets/map/cloud_layer.png (512x512, repetível em todos os lados), a camada de nuvens dos dois mapas:
 *   R = densidade da nuvem, G = luz do sol vindo do noroeste (topo claro, base escura), B = grandes massas de ar
 * Tudo é ruído procedural com semente fixa: rodar de novo dá o mesmo arquivo.
 *
 * Uso: node tools/bake_cloud_layer.mjs
 */
import path from "node:path";
import { fileURLToPath } from "node:url";
import { writePng } from "./png.mjs";

const OUT = path.join(path.dirname(fileURLToPath(import.meta.url)), "../assets/map/cloud_layer.png");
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
const fbm = (u, v, cells, seed, oct) => { let s = 0, a = 0.5, n = 0; for (let o = 0; o < oct; o++) { s += a * noise(u, v, cells << o, seed + o); n += a; a *= 0.52; } return s / n; };

const dens = new Float32Array(N * N), mass = new Float32Array(N * N);
for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
  const u = x / N, v = y / N, p = y * N + x;
  // O próprio ruído empurra as coordenadas: dá os redemoinhos e fiapos das nuvens vistas de satélite
  const wx = (fbm(u, v, 4, 71, 4) - 0.5) * 0.22, wy = (fbm(u, v, 4, 83, 4) - 0.5) * 0.16;
  const body = fbm(u + wx, v + wy, 5, 97, 7), veil = fbm(u + wx * 1.6, v + wy * 1.6, 12, 113, 5);
  mass[p] = smooth(0.40, 0.64, fbm(u, v, 3, 131, 3));
  dens[p] = clamp01(smooth(0.46, 0.76, body * 0.78 + veil * 0.22 + (mass[p] - 0.5) * 0.10));
}
const at = (x, y) => dens[((y + N) % N) * N + ((x + N) % N)];
const out = Buffer.alloc(N * N * 4);
for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
  const p = y * N + x;
  // Quanto de nuvem há no caminho do sol
  let block = 0; for (let k = 1; k <= 6; k++) block += at(x - k * 2, y - k * 2);
  out[p * 4] = Math.round(dens[p] * 255);
  out[p * 4 + 1] = Math.round(clamp01(0.72 + (dens[p] - block / 6) * 1.5) * 255);
  out[p * 4 + 2] = Math.round(mass[p] * 255); out[p * 4 + 3] = 255;
}
writePng(OUT, N, N, out);
console.log("OK " + OUT);
