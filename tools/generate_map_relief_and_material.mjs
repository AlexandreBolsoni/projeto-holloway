#!/usr/bin/env node
/**
 * Offline Numerical DEM -> Normal Map (cos-lat Sobel), Material Map (piecewise bathymetry + cavity)
 * & Neutral Cartographic Base Generator for PROJETO HOLLOWAY (OS-1 + OS-2 · Pacote A v1.2).
 *
 * Input:
 *   - NOAA NCEI ETOPO2v2c raw binary int16 little-endian (10800 x 5400 meters, public domain)
 *   - assets/map/world_id_map.png (for exact 2048x1024 land/ocean alignment)
 * Output:
 *   - assets/map/world_normal.png       (4096x2048 RGB8 linear tangent-space normals, R/G encoded)
 *   - assets/map/world_material.png     (2048x1024 RGB8: R=water_roughness, G=terrain_cavity, B=bathymetry_piecewise)
 *   - assets/map/world_base_neutral.png (2048x1024 RGB8 neutral base WITHOUT baked hillshade -> zero double lighting)
 */

import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";

const W = 2048;
const H = 1024;
const LAT_MAX = 83.0;
const LAT_MIN = -60.0;
const DEM_W = 10800;
const DEM_H = 5400;
const EARTH_R = 6371000.0;

const REPO_ROOT = path.resolve(
  "c:/Users/Usuario/Documents/GitHub/projeto holloway/projeto-holloway"
);
const DEFAULT_DEM_PATH =
  "C:/Users/Usuario/.gemini/antigravity/brain/6529a841-c5ae-4900-b939-89d85d94a0d7/scratch/dem/ETOPO2v2c_i2_LSB.bin";

const demPath = process.argv[2] || DEFAULT_DEM_PATH;
const idMapPath = path.join(REPO_ROOT, "assets/map/world_id_map.png");
const outNormalPath = path.join(REPO_ROOT, "assets/map/world_normal.png");
const outMaterialPath = path.join(REPO_ROOT, "assets/map/world_material.png");
const outNeutralPath = path.join(REPO_ROOT, "assets/map/world_base_neutral.png");

// ---- Minimal PNG Decoder (8-bit RGB/RGBA non-interlaced) ----
function readPng(filePath) {
  const buf = fs.readFileSync(filePath);
  if (buf.readUInt32BE(0) !== 0x89504e47) {
    throw new Error(`Not a PNG: ${filePath}`);
  }
  let pos = 8;
  let width = 0, height = 0, bitDepth = 0, colorType = 0;
  const idats = [];
  while (pos < buf.length) {
    const len = buf.readUInt32BE(pos);
    const type = buf.toString("ascii", pos + 4, pos + 8);
    const data = buf.subarray(pos + 8, pos + 8 + len);
    pos += 12 + len;
    if (type === "IHDR") {
      width = data.readUInt32BE(0);
      height = data.readUInt32BE(4);
      bitDepth = data[8];
      colorType = data[9];
    } else if (type === "IDAT") {
      idats.push(data);
    } else if (type === "IEND") {
      break;
    }
  }
  if (bitDepth !== 8 || (colorType !== 2 && colorType !== 6)) {
    throw new Error(`Unsupported PNG format (${bitDepth}b, type ${colorType}) in ${filePath}`);
  }
  const bpp = colorType === 6 ? 4 : 3;
  const raw = zlib.inflateSync(Buffer.concat(idats));
  const stride = width * bpp;
  const pixels = new Uint8Array(width * height * bpp);
  for (let y = 0; y < height; y++) {
    const f = raw[y * (stride + 1)];
    const srcOff = y * (stride + 1) + 1;
    const dstOff = y * stride;
    for (let x = 0; x < stride; x++) {
      const v = raw[srcOff + x];
      const a = x >= bpp ? pixels[dstOff + x - bpp] : 0;
      const b = y > 0 ? pixels[dstOff - stride + x] : 0;
      const c = x >= bpp && y > 0 ? pixels[dstOff - stride + x - bpp] : 0;
      let out = v;
      if (f === 1) out = (v + a) & 255;
      else if (f === 2) out = (v + b) & 255;
      else if (f === 3) out = (v + ((a + b) >> 1)) & 255;
      else if (f === 4) {
        const p = a + b - c;
        const pa = Math.abs(p - a), pb = Math.abs(p - b), pc = Math.abs(p - c);
        const pr = pa <= pb && pa <= pc ? a : pb <= pc ? b : c;
        out = (v + pr) & 255;
      }
      pixels[dstOff + x] = out;
    }
  }
  return { width, height, bpp, pixels };
}

// ---- Minimal PNG Encoder (8-bit RGB) ----
const crcTable = new Uint32Array(256);
for (let n = 0; n < 256; n++) {
  let c = n;
  for (let k = 0; k < 8; k++) c = (c & 1) ? (0xedb88320 ^ (c >>> 1)) : (c >>> 1);
  crcTable[n] = c >>> 0;
}
function crc32(buf) {
  let c = 0xffffffff;
  for (let i = 0; i < buf.length; i++) c = crcTable[(c ^ buf[i]) & 255] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}
function pngChunk(typeStr, data) {
  const lenBuf = Buffer.alloc(4);
  lenBuf.writeUInt32BE(data.length, 0);
  const typeBuf = Buffer.from(typeStr, "ascii");
  const crcBuf = Buffer.alloc(4);
  crcBuf.writeUInt32BE(crc32(Buffer.concat([typeBuf, data])), 0);
  return Buffer.concat([lenBuf, typeBuf, data, crcBuf]);
}
function writePngRgb(filePath, width, height, rgb) {
  const stride = width * 3;
  const raw = Buffer.alloc((stride + 1) * height);
  for (let y = 0; y < height; y++) {
    raw[y * (stride + 1)] = 0;
    raw.set(rgb.subarray(y * stride, (y + 1) * stride), y * (stride + 1) + 1);
  }
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(width, 0);
  ihdr.writeUInt32BE(height, 4);
  ihdr[8] = 8; ihdr[9] = 2; ihdr[10] = 0; ihdr[11] = 0; ihdr[12] = 0;
  const idat = zlib.deflateSync(raw, { level: 6 });
  const sig = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  fs.writeFileSync(filePath, Buffer.concat([sig, pngChunk("IHDR", ihdr), pngChunk("IDAT", idat), pngChunk("IEND", Buffer.alloc(0))]));
}

function clamp(v, lo, hi) {
  return v < lo ? lo : v > hi ? hi : v;
}

// Piecewise non-linear bathymetry depth curve (preserves continental shelves & slopes!)
function bathymetryPiecewise(depthMeters) {
  const d = Math.max(0.0, depthMeters);
  if (d <= 200.0) {
    return (d / 200.0) * 0.38;
  } else if (d <= 2000.0) {
    return 0.38 + ((d - 200.0) / 1800.0) * 0.34;
  } else {
    return 0.72 + clamp((d - 2000.0) / 4500.0, 0.0, 1.0) * 0.28;
  }
}

console.log(`Reading NOAA ETOPO2v2c DEM from: ${demPath}`);
const demBuf = fs.readFileSync(demPath);
const expectedBytes = DEM_W * DEM_H * 2;
if (demBuf.length !== expectedBytes) {
  throw new Error(`Unexpected DEM size: ${demBuf.length} (expected ${expectedBytes})`);
}
const demI16 = new Int16Array(demBuf.buffer, demBuf.byteOffset, DEM_W * DEM_H);

console.log(`Reading vector-aligned land/ocean mask from: ${idMapPath}`);
const idPng = readPng(idMapPath);
if (idPng.width !== W || idPng.height !== H) {
  throw new Error(`Expected ${W}x${H} id map, got ${idPng.width}x${idPng.height}`);
}
const isOcean = new Uint8Array(W * H);
for (let i = 0; i < W * H; i++) {
  const off = i * idPng.bpp;
  const r = idPng.pixels[off], g = idPng.pixels[off + 1], b = idPng.pixels[off + 2];
  isOcean[i] = (r < 5 && g < 5 && b < 5) ? 1 : 0;
}

// 1. Area-average (box-filter) ETOPO2v2c (10800x5400, 90N..-90S, -180..180) onto 2048x1024 (83N..-60S, -180..180)
console.log("Resampling ETOPO2v2c numerical elevation/bathymetry (meters) to 2048x1024...");
const elevM = new Float32Array(W * H);
let minLandM = 1e9, maxLandM = -1e9, minOceanM = 1e9, maxOceanM = -1e9;
for (let y = 0; y < H; y++) {
  const latTop = LAT_MAX - ((y - 0.5) / (H - 1)) * (LAT_MAX - LAT_MIN);
  const latBot = LAT_MAX - ((y + 0.5) / (H - 1)) * (LAT_MAX - LAT_MIN);
  const sy0 = clamp(Math.floor(((90.0 - latTop) / 180.0) * DEM_H), 0, DEM_H - 1);
  const sy1 = clamp(Math.ceil(((90.0 - latBot) / 180.0) * DEM_H), sy0 + 1, DEM_H);
  for (let x = 0; x < W; x++) {
    const lonL = -180.0 + ((x - 0.5) / (W - 1)) * 360.0;
    const lonR = -180.0 + ((x + 0.5) / (W - 1)) * 360.0;
    const sx0 = Math.floor(((lonL + 180.0) / 360.0) * DEM_W);
    const sx1 = Math.max(sx0 + 1, Math.ceil(((lonR + 180.0) / 360.0) * DEM_W));
    let sum = 0.0, cnt = 0;
    for (let sy = sy0; sy < sy1; sy++) {
      const rowOff = sy * DEM_W;
      for (let sx = sx0; sx < sx1; sx++) {
        const wx = ((sx % DEM_W) + DEM_W) % DEM_W;
        sum += demI16[rowOff + wx];
        cnt++;
      }
    }
    const val = cnt > 0 ? sum / cnt : 0.0;
    const idx = y * W + x;
    elevM[idx] = val;
    if (isOcean[idx]) {
      if (val < minOceanM) minOceanM = val;
      if (val > maxOceanM) maxOceanM = val;
    } else {
      if (val < minLandM) minLandM = val;
      if (val > maxLandM) maxLandM = val;
    }
  }
}
console.log(`DEM stats (m): Land [${minLandM.toFixed(0)}..${maxLandM.toFixed(0)}], Ocean [${minOceanM.toFixed(0)}..${maxOceanM.toFixed(0)}]`);

// Land-only elevation clamped >= 0 for clean land Sobel (no cliff artifact at vector coast mismatch)
const landElev = new Float32Array(W * H);
for (let i = 0; i < W * H; i++) {
  landElev[i] = isOcean[i] ? 0.0 : Math.max(0.0, elevM[i]);
}

// 2. Geodesic Sobel Normal Map (assets/map/world_normal.png), no dobro da resolução dos outros mapas:
// o DEM tem 10800 pontos de largura e é o relevo que mais mostra detalhe no zoom.
console.log("Computing geodesic cos(lat)-compensated Sobel normals (4096x2048)...");
const NW = W * 2;
const NH = H * 2;
// Coordenadas no mesmo sistema de lonlatToXY: ponto (x + 0.5) / 2 do mapa 2048x1024
const lonAt = (x) => (((x + 0.5) / 2) / (W - 1)) * 360.0 - 180.0;
const latAt = (y) => LAT_MAX - (((y + 0.5) / 2) / (H - 1)) * (LAT_MAX - LAT_MIN);
const fineElev = new Float32Array(NW * NH);
for (let y = 0; y < NH; y++) {
  const sy0 = clamp(Math.floor(((90.0 - latAt(y - 0.5)) / 180.0) * DEM_H), 0, DEM_H - 1);
  const sy1 = clamp(Math.ceil(((90.0 - latAt(y + 0.5)) / 180.0) * DEM_H), sy0 + 1, DEM_H);
  for (let x = 0; x < NW; x++) {
    const sx0 = Math.floor(((lonAt(x - 0.5) + 180.0) / 360.0) * DEM_W);
    const sx1 = Math.max(sx0 + 1, Math.ceil(((lonAt(x + 0.5) + 180.0) / 360.0) * DEM_W));
    let sum = 0.0;
    for (let sy = sy0; sy < sy1; sy++) for (let sx = sx0; sx < sx1; sx++) sum += Math.max(0, demI16[sy * DEM_W + (((sx % DEM_W) + DEM_W) % DEM_W)]);
    fineElev[y * NW + x] = sum / ((sy1 - sy0) * (sx1 - sx0));
  }
}
const normalRgb = new Uint8Array(NW * NH * 3);
const dyGeo = (EARTH_R * ((LAT_MAX - LAT_MIN) / (H - 1)) * (Math.PI / 180.0)) / 2;
const dLonRad = ((360.0 / (W - 1)) * (Math.PI / 180.0)) / 2;
const minCosLat = Math.cos(75.0 * (Math.PI / 180.0));
const VERTICAL_EXAGGERATION = 19.0;
const MAX_XY_SLOPE = 0.88;
for (let y = 0; y < NH; y++) {
  const dxGeo = EARTH_R * Math.max(Math.cos(latAt(y) * (Math.PI / 180.0)), minCosLat) * dLonRad;
  const r0 = Math.max(0, y - 1) * NW, r1 = y * NW, r2 = Math.min(NH - 1, y + 1) * NW;
  for (let x = 0; x < NW; x++) {
    const xm = (x - 1 + NW) % NW, xp = (x + 1) % NW;
    // Divide elevation change (m) by real physical ground distance (m)!
    const dhDx = ((fineElev[r0 + xp] + 2 * fineElev[r1 + xp] + fineElev[r2 + xp]) - (fineElev[r0 + xm] + 2 * fineElev[r1 + xm] + fineElev[r2 + xm])) / (8 * dxGeo);
    const dhDy = ((fineElev[r2 + xm] + 2 * fineElev[r2 + x] + fineElev[r2 + xp]) - (fineElev[r0 + xm] + 2 * fineElev[r0 + x] + fineElev[r0 + xp])) / (8 * dyGeo);
    const nx = clamp(-dhDx * VERTICAL_EXAGGERATION, -MAX_XY_SLOPE, MAX_XY_SLOPE);
    const ny = clamp(-dhDy * VERTICAL_EXAGGERATION, -MAX_XY_SLOPE, MAX_XY_SLOPE);
    const invLen = 1.0 / Math.hypot(nx, ny, 1.0);
    const o3 = (r1 + x) * 3;
    normalRgb[o3]     = Math.round((nx * invLen * 0.5 + 0.5) * 255.0);
    normalRgb[o3 + 1] = Math.round((ny * invLen * 0.5 + 0.5) * 255.0);
    normalRgb[o3 + 2] = Math.round((invLen * 0.5 + 0.5) * 255.0);
  }
}

// 3. Auxiliary Packed Material Map (R=water_roughness, G=terrain_cavity, B=bathymetry_piecewise)
console.log("Computing terrain cavity & piecewise bathymetry with coastal bleed protection...");
const bathy = new Float32Array(W * H);
const waterRough = new Float32Array(W * H);
const cavity = new Float32Array(W * H);

for (let y = 0; y < H; y++) {
  const latNorm = Math.abs((LAT_MAX - (y / (H - 1)) * (LAT_MAX - LAT_MIN)) / 90.0);
  for (let x = 0; x < W; x++) {
    const idx = y * W + x;
    if (isOcean[idx]) {
      const depthM = Math.max(0.0, -elevM[idx]);
      const bd = bathymetryPiecewise(depthM);
      bathy[idx] = bd;
      // Shallower coastal shelves look slightly smoother; deep open oceans slightly broader glint
      waterRough[idx] = clamp(0.20 + bd * 0.16 + latNorm * 0.05, 0.18, 0.45);
      cavity[idx] = 1.0;
    } else {
      bathy[idx] = -1.0; // sentinel for coastal dilation pass
      waterRough[idx] = -1.0;
      // Local 5x5 mean elevation for cartographic valley concavity (terrain_cavity in [0.78, 1.00])
      let lSum = 0.0, lCnt = 0;
      for (let dy = -2; dy <= 2; dy++) {
        const yy = clamp(y + dy, 0, H - 1);
        for (let dx = -2; dx <= 2; dx++) {
          const xx = (x + dx + W) % W;
          const nIdx = yy * W + xx;
          if (!isOcean[nIdx]) {
            lSum += landElev[nIdx];
            lCnt++;
          }
        }
      }
      const meanH = lCnt > 0 ? lSum / lCnt : landElev[idx];
      const diff = landElev[idx] - meanH; // negative in valleys/basins, positive on ridges
      // Subtle conservative cartographic cavity [0.78..1.00]
      const cav = clamp(0.95 + (diff / 650.0) * 0.17, 0.78, 1.0);
      cavity[idx] = cav;
    }
  }
}

// Dilate ocean bathymetry & water_roughness 4px into land margin to prevent shoreline bilinear/mipmap bleeding!
let prevBathy = bathy.slice();
let prevRough = waterRough.slice();
for (let pass = 0; pass < 4; pass++) {
  const nextBathy = prevBathy.slice();
  const nextRough = prevRough.slice();
  for (let y = 0; y < H; y++) {
    const ym = Math.max(0, y - 1), yp = Math.min(H - 1, y + 1);
    for (let x = 0; x < W; x++) {
      const idx = y * W + x;
      if (prevBathy[idx] >= 0.0) continue;
      const xm = (x - 1 + W) % W, xp = (x + 1) % W;
      let sumB = 0.0, sumR = 0.0, cnt = 0;
      const nbrs = [ym * W + x, yp * W + x, y * W + xm, y * W + xp];
      for (const n of nbrs) {
        if (prevBathy[n] >= 0.0) {
          sumB += prevBathy[n];
          sumR += prevRough[n];
          cnt++;
        }
      }
      if (cnt > 0) {
        nextBathy[idx] = sumB / cnt;
        nextRough[idx] = sumR / cnt;
      }
    }
  }
  prevBathy = nextBathy;
  prevRough = nextRough;
}

const matRgb = new Uint8Array(W * H * 3);
for (let i = 0; i < W * H; i++) {
  const o3 = i * 3;
  const wr = prevRough[i] >= 0.0 ? prevRough[i] : 0.24;
  const bd = prevBathy[i] >= 0.0 ? prevBathy[i] : 0.0;
  matRgb[o3]     = clamp(Math.round(wr * 255.0), 0, 255);
  matRgb[o3 + 1] = clamp(Math.round(cavity[i] * 255.0), 0, 255);
  matRgb[o3 + 2] = clamp(Math.round(bd * 255.0), 0, 255);
}

// 4. Neutral Cartographic Base (world_base_neutral.png) — ZERO baked directional hillshade!
console.log("Generating neutral cartographic base (zero baked directional hillshade)...");
const neutralRgb = new Uint8Array(W * H * 3);
for (let y = 0; y < H; y++) {
  const latDeg = LAT_MAX - (y / (H - 1)) * (LAT_MAX - LAT_MIN);
  const latT = Math.abs(latDeg) / 90.0;
  // Crisp 15-degree nautical graticule matching world_base.png
  const latGridDist = Math.abs((((latDeg + 90.0) % 15.0) + 15.0) % 15.0);
  const onLatLine = latGridDist < 0.16 || latGridDist > 14.84;
  for (let x = 0; x < W; x++) {
    const idx = y * W + x;
    const o3 = idx * 3;
    if (isOcean[idx]) {
      const lonDeg = -180.0 + (x / (W - 1)) * 360.0;
      const lonGridDist = Math.abs((((lonDeg + 180.0) % 15.0) + 15.0) % 15.0);
      const onLonLine = lonGridDist < 0.16 || lonGridDist > 14.84;
      let r = 16.0 - latT * 3.0;
      let g = 25.0 - latT * 4.0;
      let b = 36.0 - latT * 5.0;
      if (onLatLine || onLonLine) {
        r += 7.0; g += 9.0; b += 11.0;
      }
      neutralRgb[o3]     = clamp(Math.round(r), 0, 255);
      neutralRgb[o3 + 1] = clamp(Math.round(g), 0, 255);
      neutralRgb[o3 + 2] = clamp(Math.round(b), 0, 255);
    } else {
      // Uniform neutral slate land with subtle hypsometric elevation lift (NO directional bevel!)
      const hNorm = clamp(landElev[idx] / 4200.0, 0.0, 1.0);
      const r = 46.0 + hNorm * 14.0;
      const g = 54.0 + hNorm * 14.0;
      const b = 62.0 + hNorm * 13.0;
      neutralRgb[o3]     = clamp(Math.round(r), 0, 255);
      neutralRgb[o3 + 1] = clamp(Math.round(g), 0, 255);
      neutralRgb[o3 + 2] = clamp(Math.round(b), 0, 255);
    }
  }
}

writePngRgb(outNormalPath, NW, NH, normalRgb);
writePngRgb(outMaterialPath, W, H, matRgb);
writePngRgb(outNeutralPath, W, H, neutralRgb);

console.log(`DONE:`);
console.log(`  - ${outNormalPath} (${(fs.statSync(outNormalPath).size / 1024).toFixed(1)} KB)`);
console.log(`  - ${outMaterialPath} (${(fs.statSync(outMaterialPath).size / 1024).toFixed(1)} KB)`);
console.log(`  - ${outNeutralPath} (${(fs.statSync(outNeutralPath).size / 1024).toFixed(1)} KB)`);
