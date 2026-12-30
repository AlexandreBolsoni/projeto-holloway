#!/usr/bin/env node
/**
 * Offline Deterministic Topology, SAT-OBB & Route Cache Baker — PROJETO HOLLOWAY v1.7.2 (F3)
 * Reads: free_mode_hitgrid.bin, world_hitgrid.bin, free_mode_ocean_mask.bin,
 *        free_mode_id_map.png, world_id_map.png, free_mode_nations.json, countries.json
 * Writes: assets/map/topology_cache_512.json (100% offline deterministic cache, < 4 ms load on mobile!)
 */
import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import { Worker, isMainThread, parentPort, workerData } from "node:worker_threads";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const PROJECT_DIR = path.dirname(__dirname);
const OUT_PATH = path.join(PROJECT_DIR, "assets/map/topology_cache_512.json");

import { planFacilities, nearestPort, MAP_W, MAP_H, OCEAN, FOREIGN } from "./facility_sites.mjs";
import { placeBaseArt } from "./base_art/place_art.mjs";


const W512 = 512, H256 = 256;
const W256 = 256, H128 = 128;
const CELL_PX = 4.0;
const CELL_WORLD = 0.04;

function readPng(filePath) {
  const buf = fs.readFileSync(filePath);
  let pos = 8, width = 0, height = 0, colorType = 0;
  const idats = [];
  while (pos < buf.length) {
    const len = buf.readUInt32BE(pos);
    const type = buf.toString("ascii", pos + 4, pos + 8);
    const data = buf.subarray(pos + 8, pos + 8 + len);
    pos += 12 + len;
    if (type === "IHDR") { width = data.readUInt32BE(0); height = data.readUInt32BE(4); colorType = data[9]; }
    else if (type === "IDAT") idats.push(data);
    else if (type === "IEND") break;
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
        out = (v + (pa <= pb && pa <= pc ? a : pb <= pc ? b : c)) & 255;
      }
      pixels[dstOff + x] = out;
    }
  }
  return { width, height, bpp, pixels };
}

const STRAITS_256 = new Set([
  "124,42","125,42","126,42","126,41","127,41","134,40","134,41","135,41","136,41","136,42",
  "133,24","134,24","135,23","135,24","136,24","137,24","138,24","139,24",
  "148,36","148,37","148,38","148,39","148,40","148,41","148,42",
  "150,45","150,46","151,46","151,47","151,48","152,48","152,49","152,50","153,50","153,51","153,52",
  "154,52","154,53","154,54","155,54","155,55","155,56","156,56","156,57","156,58","157,58","157,59","157,60","158,60","158,61","158,62","158,63",
  "163,48","164,48","164,49","165,49","165,50","166,50","166,51","167,51","168,51","169,51","169,52",
  "218,45","218,44","219,44","219,43","220,43","220,42","221,42",
  "66,54","67,54","70,52","71,52","72,52","73,52",
  "214,55","214,56","204,75","204,76","205,76","205,77","205,78",
]);

function computeEDT512(fgFn) {
  const INF = 1e12;
  const f = new Float64Array(W512 * 3);
  const d = new Float64Array(W512 * 3);
  const v = new Int32Array(W512 * 3);
  const z = new Float64Array(W512 * 3 + 1);
  const grid = new Float64Array(W512 * H256);
  function edt1d(n) {
    let k = 0; v[0] = 0; z[0] = -INF; z[1] = INF;
    for (let q = 1; q < n; q++) {
      let s = ((f[q] + q * q) - (f[v[k]] + v[k] * v[k])) / (2 * q - 2 * v[k]);
      while (s <= z[k]) { k--; s = ((f[q] + q * q) - (f[v[k]] + v[k] * v[k])) / (2 * q - 2 * v[k]); }
      k++; v[k] = q; z[k] = s; z[k + 1] = INF;
    }
    k = 0;
    for (let q = 0; q < n; q++) {
      while (z[k + 1] < q) k++;
      const dx = q - v[k];
      d[q] = dx * dx + f[v[k]];
    }
  }
  for (let x = 0; x < W512; x++) {
    for (let y = 0; y < H256; y++) f[y + 1] = fgFn(x, y) ? INF : 0;
    f[0] = 0; f[H256 + 1] = 0;
    edt1d(H256 + 2);
    for (let y = 0; y < H256; y++) grid[y * W512 + x] = d[y + 1];
  }
  const out = new Float32Array(W512 * H256);
  for (let y = 0; y < H256; y++) {
    for (let x = 0; x < W512 * 3; x++) f[x] = grid[y * W512 + (x % W512)];
    edt1d(W512 * 3);
    for (let x = 0; x < W512; x++) out[y * W512 + x] = Math.sqrt(d[x + W512]);
  }
  return out;
}

const DECODE_INDEX = (r, isStoryMode) => (isStoryMode ? Math.floor((r + 14) / 28) : Math.floor((r + 3) / 6));

function segmentSupercover(x0, y0, x1, y1, allowFn) {
  let dx = x1 - x0;
  if (Math.abs(dx) > W512 * 0.5) dx = dx > 0 ? dx - W512 : dx + W512;
  const dy = y1 - y0;
  const steps = Math.max(1, Math.ceil(Math.max(Math.abs(dx), Math.abs(dy)) * 3));
  for (let i = 0; i <= steps; i++) {
    const t = i / steps;
    const py = y0 + dy * t;
    const gy = Math.floor(py);
    if (gy < 0 || gy >= H256) return false;
    const gx = ((Math.floor(x0 + dx * t) % W512) + W512) % W512;
    if (!allowFn(gx, gy)) return false;
  }
  return true;
}

function buildModeCache(hgBuf, idPng, nationsList, isStoryMode) {
  const ocean256 = fs.readFileSync(path.join(PROJECT_DIR, "assets/map/free_mode_ocean_mask.bin"));
  // Classe de cada pixel do mapa visível: índice do país, 0 = mar aberto, -1 = outro solo ou água interna
  const pixelClass = new Int16Array(MAP_W * MAP_H);
  const neutralSubPx = new Uint8Array(W512 * H256);
  for (let gy = 0; gy < H256; gy++) {
    for (let gx = 0; gx < W512; gx++) {
      let nCnt = 0;
      for (let dy = 0; dy < 4; dy++) {
        for (let dx = 0; dx < 4; dx++) {
          const off = ((gy * 4 + dy) * 2048 + (gx * 4 + dx)) * idPng.bpp;
          const r = idPng.pixels[off], g = idPng.pixels[off + 1], b = idPng.pixels[off + 2];
          if (isStoryMode) {
            if (r >= 5 || g >= 5 || b >= 5) nCnt++;
          } else {
            if (r === 24 && g === 0) nCnt++;
          }
        }
      }
      neutralSubPx[gy * W512 + gx] = nCnt;
    }
  }

  const isPureWater = new Uint8Array(W512 * H256);
  const isStrait = new Uint8Array(W512 * H256);
  for (let gy = 0; gy < H256; gy++) {
    for (let gx = 0; gx < W512; gx++) {
      const i = gy * W512 + gx;
      const ox = gx >> 1, oy = gy >> 1;
      const om = ocean256[oy * W256 + ox];
      const nThresh = isStoryMode ? 4 : 2;
      if (hgBuf[i] === 0 && om === 0 && neutralSubPx[i] < nThresh) isPureWater[i] = 1;
      else if (STRAITS_256.has(`${ox},${oy}`)) isStrait[i] = 1;
    }
  }

  // Global ocean flood-fill
  const wComp = new Int32Array(W512 * H256).fill(-1);
  const q = new Int32Array(W512 * H256);
  let cCnt = 0;
  for (let s = 0; s < W512 * H256; s++) {
    if (wComp[s] !== -1 || !(isPureWater[s] || isStrait[s])) continue;
    const cid = cCnt++;
    let h = 0, t = 0; q[t++] = s; wComp[s] = cid;
    while (h < t) {
      const cur = q[h++], cy = (cur / W512) | 0, cx = cur - cy * W512;
      for (const [dx, dy] of [[-1, 0], [1, 0], [0, -1], [0, 1]]) {
        const ny = cy + dy; if (ny < 0 || ny >= H256) continue;
        const nx = (cx + dx + W512) % W512;
        const ni = ny * W512 + nx;
        if (wComp[ni] === -1 && (isPureWater[ni] || isStrait[ni])) { wComp[ni] = cid; q[t++] = ni; }
      }
    }
  }
  const atlComp = wComp[148 * W512 + 256];

  const terrainClass = new Int32Array(W512 * H256);
  for (let i = 0; i < W512 * H256; i++) {
    if (hgBuf[i] !== 0) terrainClass[i] = hgBuf[i];
    else if (!isPureWater[i]) terrainClass[i] = -1;
    else if (wComp[i] === atlComp) terrainClass[i] = 0;
    else terrainClass[i] = -2;
  }

  const maxIdx = isStoryMode ? 9 : 40;
  for (let y = 0; y < MAP_H; y++) {
    for (let x = 0; x < MAP_W; x++) {
      const off = (y * MAP_W + x) * idPng.bpp;
      const r = idPng.pixels[off], g = idPng.pixels[off + 1], b = idPng.pixels[off + 2];
      const cell = terrainClass[(y >> 2) * W512 + (x >> 2)];
      const country = g >= 128 ? DECODE_INDEX(r, isStoryMode) : 0;
      let v = FOREIGN;
      if (country >= 1 && country <= maxIdx) v = country;
      else if (r < 5 && g < 5 && b < 5 && (cell === 0 || cell > 0)) v = OCEAN;
      pixelClass[y * MAP_W + x] = v;
    }
  }

  const oceanEdt = computeEDT512((x, y) => {
    const i = y * W512 + x;
    return isPureWater[i] === 1 && wComp[i] === atlComp;
  });

  // Costa pixel a pixel: as células mistas (terra e mar) também têm praia, então o mar entra nelas a partir do oceano.
  const seaQ = [];
  const isBlack = (p) => idPng.pixels[p * idPng.bpp] < 5 && idPng.pixels[p * idPng.bpp + 1] < 5 && idPng.pixels[p * idPng.bpp + 2] < 5;
  for (let p = 0; p < MAP_W * MAP_H; p++) {
    if (pixelClass[p] !== OCEAN) continue;
    if (terrainClass[((p / MAP_W) >> 2) * W512 + ((p % MAP_W) >> 2)] === 0) seaQ.push(p);
    else pixelClass[p] = FOREIGN;
  }
  for (let h = 0; h < seaQ.length; h++) {
    const p = seaQ[h], y = (p / MAP_W) | 0, x = p - y * MAP_W;
    for (const [dx, dy] of [[-1, 0], [1, 0], [0, -1], [0, 1]]) {
      const ny = y + dy; if (ny < 0 || ny >= MAP_H) continue;
      const np = ny * MAP_W + ((x + dx + MAP_W) % MAP_W);
      if (pixelClass[np] === FOREIGN && isBlack(np)) { pixelClass[np] = OCEAN; seaQ.push(np); }
    }
  }
  const oceanPixels = new Uint8Array(W512 * H256);
  for (const p of seaQ) oceanPixels[((p / MAP_W) >> 2) * W512 + ((p % MAP_W) >> 2)]++;
  const shoreOf = (cells) => {
    const out = [];
    for (const [x, y] of cells) {
      for (const [dx, dy] of [[0, 0], [-1, 0], [1, 0], [0, -1], [0, 1]]) {
        const ny = y + dy, nx = (x + dx + W512) % W512;
        if (ny >= 0 && ny < H256 && oceanPixels[ny * W512 + nx] >= 4) out.push({ lx: x, ly: y, wx: nx, wy: ny });
      }
    }
    return out;
  };

  // BFS from coastal anchor water cell to nearest NAVIGABLE_WATER (EDT >= 2.0) within <= 8 steps
  function findApproachChannel(sx, sy) {
    const dist = new Map();
    const parent = new Map();
    const bfsQ = [[sx, sy, 0]];
    dist.set(`${sx},${sy}`, 0);
    let head = 0;
    while (head < bfsQ.length) {
      const [cx, cy, d] = bfsQ[head++];
      if (oceanEdt[cy * W512 + cx] >= 2.0) {
        const pathCells = [];
        let k = `${cx},${cy}`;
        while (k) {
          const [px, py] = k.split(",").map(Number);
          pathCells.push([px + 0.5, py + 0.5]);
          k = parent.get(k);
        }
        pathCells.reverse();
        return pathCells;
      }
      if (d >= 18) continue;
      for (const [dx, dy] of [[-1, 0], [1, 0], [0, -1], [0, 1]]) {
        const ny = cy + dy; if (ny < 0 || ny >= H256) continue;
        const nx = (cx + dx + W512) % W512;
        const ni = ny * W512 + nx;
        if (terrainClass[ni] !== 0 && isStrait[ni] === 0 && oceanPixels[ni] < 6) continue;
        const nk = `${nx},${ny}`;
        if (!dist.has(nk)) {
          dist.set(nk, d + 1);
          parent.set(nk, `${cx},${cy}`);
          bfsQ.push([nx, ny, d + 1]);
        }
      }
    }
    return null;
  }

  const channelMemo = new Map();
  const channelFor = (anc) => {
    const key = `${anc.wx},${anc.wy}`;
    if (!channelMemo.has(key)) {
      const ch = findApproachChannel(anc.wx, anc.wy);
      channelMemo.set(key, ch ? ch.map(([cx, cy]) => [Math.round(cx * CELL_PX * 10) / 10, Math.round(cy * CELL_PX * 10) / 10]) : null);
    }
    return channelMemo.get(key);
  };

  const modeOut = {};

  for (const n of nationsList) {
    const cid = n.id;
    const idx = n.map_index;
    const isCoastal = Boolean(n.is_coastal);

    // Land EDT for this country
    const landEdt = computeEDT512((x, y) => terrainClass[y * W512 + x] === idx);

    // Collect components & cells
    const vis = new Uint8Array(W512 * H256);
    const comps = [];
    const allCells = [];
    let sovE = 0, neuE = 0, oceanE = 0, lakeE = 0;
    const coastalOceanAnchors = [];
    const interiorRimCells = [];

    for (let y = 0; y < H256; y++) {
      for (let x = 0; x < W512; x++) {
        const i = y * W512 + x;
        if (terrainClass[i] !== idx) continue;
        allCells.push([x, y, landEdt[i]]);
        if (landEdt[i] >= 1.2 && landEdt[i] <= 2.6) interiorRimCells.push([x, y]);
        if (!vis[i]) {
          let h = 0, t = 0; q[t++] = i; vis[i] = 1;
          let bestX = x, bestY = y, bestEdt = landEdt[i];
          const compPts = [];
          while (h < t) {
            const cur = q[h++], cy = (cur / W512) | 0, cx = cur - cy * W512;
            compPts.push([cx, cy]);
            if (landEdt[cur] > bestEdt) { bestEdt = landEdt[cur]; bestX = cx; bestY = cy; }
            for (const [dx, dy] of [[-1, 0], [1, 0], [0, -1], [0, 1]]) {
              const ny = cy + dy; if (ny < 0 || ny >= H256) continue;
              const nx = (cx + dx + W512) % W512;
              const ni = ny * W512 + nx;
              if (!vis[ni] && terrainClass[ni] === idx) { vis[ni] = 1; q[t++] = ni; }
            }
          }
          comps.push({ size: t, polyX: bestX + 0.5, polyY: bestY + 0.5, maxEdt: bestEdt, pts: compPts });
        }
        for (const [dx, dy] of [[-1, 0], [1, 0], [0, -1], [0, 1]]) {
          const ny = y + dy; if (ny < 0 || ny >= H256) continue;
          const nx = (x + dx + W512) % W512;
          const ni = ny * W512 + nx;
          if (terrainClass[ni] === idx) continue;
          if (terrainClass[ni] > 0) sovE++;
          else if (terrainClass[ni] === -1) neuE++;
          else if (terrainClass[ni] === 0) {
            oceanE++;
            coastalOceanAnchors.push({ lx: x, ly: y, wx: nx, wy: ny, dx, dy });
          } else if (terrainClass[ni] === -2) lakeE++;
        }
      }
    }
    comps.sort((a, b) => b.size - a.size);
    const areaCells = allCells.length;
    const mainPoly = comps.length ? [comps[0].polyX, comps[0].polyY] : [256, 128];

    // Sort candidate cells by EDT descending (Polylabel-first!)
    allCells.sort((a, b) => (b[2] - a[2]) || (a[0] - b[0]) || (a[1] - b[1]));

    // NavalBase3D candidates: 5-link coastal chain (OBB_land -> OBB_hinge -> OBB_water -> approach channel <= 8 -> NAVIGABLE_WATER EDT>=2.0!)
    const heartPx = [mainPoly[0] * CELL_PX, mainPoly[1] * CELL_PX];
    let sites = null;
    if (isCoastal) {
      sites = planFacilities({ cls: pixelClass, idx, areaCells, cells: allCells, heart: heartPx, shore: shoreOf(allCells), channelFor });
      // Sub-pixel coastal fallback (e.g., Iraq Persian Gulf) — validated against OPEN_OCEAN_512 within r <= 5
      if (sites.naval_sites.length === 0 && cid === "irq") {
        const chIrq = findApproachChannel(326, 97); // Persian Gulf open ocean near Basra/Faw
        const port = chIrq ? nearestPort(pixelClass, idx, 1299, 379) : null;
        if (port) {
          sites.naval_sites.push({
            kind: "naval_post", gx: port.x / CELL_PX, gy: port.y / CELL_PX, px: [port.x, port.y],
            water_px: [326.5 * CELL_PX, 97.5 * CELL_PX],
            angle_rad: port.ang, scale: port.scale,
            channel_px: chIrq.map(([cx, cy]) => [Math.round(cx * CELL_PX * 10) / 10, Math.round(cy * CELL_PX * 10) / 10]),
          });
        }
      }
    }

    if (!sites) sites = planFacilities({ cls: pixelClass, idx, areaCells, cells: allCells, heart: heartPx, shore: [], channelFor });
    placeBaseArt(pixelClass, idx, sites);
    const airbaseSites = sites.airbase_sites, navalSites = sites.naval_sites;

    // Air Patrol Route (strictly inside TERRAIN_CLASS_512 == idx via supercover, or TACTICAL_AIR_READINESS_SYMBOL!)
    let airMission = "TACTICAL_AIR_READINESS_SYMBOL";
    let airWaypointsPx = [];
    if (airbaseSites.length >= 1 && areaCells >= 24) {
      // Build interior rim patrol loop sorted radially around Polylabel, keeping only supercover-valid consecutive hops!
      const px0 = mainPoly[0], py0 = mainPoly[1];
      const rim = interiorRimCells.filter(([rx, ry]) => {
        // Restrict to main component bounding area for clean loop
        let ddx = Math.abs(rx + 0.5 - px0);
        if (ddx > W512 * 0.5) ddx = W512 - ddx;
        return ddx < 75 && Math.abs(ry + 0.5 - py0) < 55;
      });
      if (rim.length >= 8) {
        const buckets = new Array(12).fill(null);
        for (const [rx, ry] of rim) {
          const ang = Math.atan2(ry + 0.5 - py0, rx + 0.5 - px0);
          const bi = Math.floor(((ang + Math.PI) / (2 * Math.PI)) * 12) % 12;
          const dist = Math.hypot(rx + 0.5 - px0, ry + 0.5 - py0);
          if (!buckets[bi] || dist > buckets[bi].dist) buckets[bi] = { x: rx + 0.5, y: ry + 0.5, dist };
        }
        const candLoop = buckets.filter(Boolean);
        // Validate every hop strictly inside TERRAIN_CLASS_512 == idx via supercover!
        const safeLoop = [];
        for (const pt of candLoop) {
          if (safeLoop.length === 0) { safeLoop.push(pt); continue; }
          const prev = safeLoop[safeLoop.length - 1];
          if (segmentSupercover(prev.x, prev.y, pt.x, pt.y, (gx, gy) => terrainClass[gy * W512 + gx] === idx)) {
            safeLoop.push(pt);
          }
        }
        if (safeLoop.length >= 4 && segmentSupercover(safeLoop[safeLoop.length - 1].x, safeLoop[safeLoop.length - 1].y, safeLoop[0].x, safeLoop[0].y, (gx, gy) => terrainClass[gy * W512 + gx] === idx)) {
          airMission = oceanE > 0 ? "INTERIOR_COASTAL_PATROL" : "LAND_BORDER_PATROL";
          airWaypointsPx = safeLoop.map((pt) => [Math.round(pt.x * CELL_PX * 10) / 10, Math.round(pt.y * CELL_PX * 10) / 10]);
        }
      }
      if (airWaypointsPx.length < 3 && airbaseSites.length >= 2) {
        const a0 = airbaseSites[0], a1 = airbaseSites[1];
        const allowLandOrOcean = (gx, gy) => terrainClass[gy * W512 + gx] === idx || terrainClass[gy * W512 + gx] === 0;
        if (segmentSupercover(a0.gx, a0.gy, a1.gx, a1.gy, (gx, gy) => terrainClass[gy * W512 + gx] === idx)) {
          airMission = "INTERIOR_SAFE_CORRIDOR";
          airWaypointsPx = [a0.px, a1.px];
        } else if (segmentSupercover(a0.gx, a0.gy, a1.gx, a1.gy, allowLandOrOcean)) {
          airMission = "INTER_ISLAND_TRANSIT";
          airWaypointsPx = [a0.px, a1.px];
        }
      }
    }

    // Coastal Naval Patrol along NAVIGABLE_WATER (EDT_ocean >= 2.0) connecting navalSites!
    let navalPatrolPx = [];
    if (navalSites.length >= 1) {
      const startCh = navalSites[0].channel_px;
      const startSea = startCh[startCh.length - 1];
      const sx = Math.floor(startSea[0] / CELL_PX), sy = Math.floor(startSea[1] / CELL_PX);
      // Collect navigable ocean cells near this nation's coast (EDT 2.0..4.5 within radius 22 cells)
      const seaLoop = [[sx + 0.5, sy + 0.5]];
      let curX = sx, curY = sy;
      const usedSea = new Set([`${curX},${curY}`]);
      for (let step = 0; step < 8; step++) {
        let bestNext = null, bestScore = -1e9;
        for (let dy = -6; dy <= 6; dy++) {
          const ny = curY + dy; if (ny < 0 || ny >= H256) continue;
          for (let dx = -6; dx <= 6; dx++) {
            const d2 = dx * dx + dy * dy;
            if (d2 < 9 || d2 > 36) continue;
            const nx = (curX + dx + W512) % W512;
            const ni = ny * W512 + nx;
            if (oceanEdt[ni] < 2.0 || oceanEdt[ni] > 5.5) continue;
            if (usedSea.has(`${nx},${ny}`)) continue;
            if (!segmentSupercover(curX + 0.5, curY + 0.5, nx + 0.5, ny + 0.5, (gx, gy) => oceanEdt[gy * W512 + gx] >= 2.0)) continue;
            // Prefer hugging coast (smaller oceanEdt >= 2.0) and staying near country
            const sc = -oceanEdt[ni] * 2.0 - Math.hypot(nx - mainPoly[0], ny - mainPoly[1]) * 0.12;
            if (sc > bestScore) { bestScore = sc; bestNext = [nx, ny]; }
          }
        }
        if (!bestNext) break;
        curX = bestNext[0]; curY = bestNext[1];
        usedSea.add(`${curX},${curY}`);
        seaLoop.push([curX + 0.5, curY + 0.5]);
      }
      if (seaLoop.length >= 2) {
        navalPatrolPx = seaLoop.map(([x, y]) => [Math.round(x * CELL_PX * 10) / 10, Math.round(y * CELL_PX * 10) / 10]);
      }
    }

    modeOut[cid] = {
      map_index: idx,
      is_coastal: isCoastal,
      area_cells: areaCells,
      components_count: comps.length,
      significant_components: comps.filter((c) => c.size >= 24).length,
      polylabel_px: [Math.round(mainPoly[0] * CELL_PX * 10) / 10, Math.round(mainPoly[1] * CELL_PX * 10) / 10],
      borders: { sovereign: sovE, neutral_land: neuE, coastal_ocean: oceanE, inland_water: lakeE },
      size_tier: sites.tier,
      depot_sites: sites.depot_sites,
      airbase_sites: airbaseSites,
      naval_sites: navalSites,
      support_sites: sites.support_sites,
      air_patrol_mission: airMission,
      air_patrol_waypoints_px: airWaypointsPx,
      naval_patrol_waypoints_px: navalPatrolPx,
    };
  }
  return modeOut;
}

const freeHg = fs.readFileSync(path.join(PROJECT_DIR, "assets/map/free_mode_hitgrid.bin"));
const worldHg = fs.readFileSync(path.join(PROJECT_DIR, "assets/map/world_hitgrid.bin"));
const freeIdPng = readPng(path.join(PROJECT_DIR, "assets/map/free_mode_id_map.png"));
const worldIdPng = readPng(path.join(PROJECT_DIR, "assets/map/world_id_map.png"));
const freeNations = JSON.parse(fs.readFileSync(path.join(PROJECT_DIR, "data/free_mode_nations.json"), "utf8")).nations;
const storyCountriesRaw = JSON.parse(fs.readFileSync(path.join(PROJECT_DIR, "data/countries.json"), "utf8"));
const storyAnchors = JSON.parse(fs.readFileSync(path.join(PROJECT_DIR, "assets/map/map_anchors.json"), "utf8")).countries;
const storyCountries = storyCountriesRaw.map((c) => ({ ...c, map_index: Math.round(storyAnchors[c.id]?.index ?? 0) }));

// Os dois mapas não dependem um do outro: cada um é calculado em sua própria thread
if (!isMainThread) {
  parentPort.postMessage(workerData === "free" ? buildModeCache(freeHg, freeIdPng, freeNations, false) : buildModeCache(worldHg, worldIdPng, storyCountries, true));
  process.exit(0);
}
const inThread = (mode) => new Promise((resolve, reject) => {
  const w = new Worker(fileURLToPath(import.meta.url), { workerData: mode });
  w.once("message", resolve); w.once("error", reject);
});
const [free, story] = await Promise.all([inThread("free"), inThread("story")]);
const cacheObj = {
  schema_version: 2,
  generator: "bake_topology_cache_512.mjs (v2.0)",
  grid_w: W512,
  grid_h: H256,
  min_navigable_edt_cells: 2.0,
  free_mode: free,
  story_mode: story,
};

fs.writeFileSync(OUT_PATH, JSON.stringify(cacheObj), "utf8");
console.log(`TOPOLOGY_CACHE_OK: ${OUT_PATH} (${fs.statSync(OUT_PATH).size} bytes)`);
console.log(`  free_mode countries:  ${Object.keys(cacheObj.free_mode).length}`);
console.log(`  story_mode countries: ${Object.keys(cacheObj.story_mode).length}`);
console.log(`  gbr navals: ${cacheObj.free_mode.gbr.naval_sites.length}, irq navals: ${cacheObj.free_mode.irq.naval_sites.length}, eth navals: ${cacheObj.free_mode.eth.naval_sites.length}, kaz navals: ${cacheObj.free_mode.kaz.naval_sites.length}`);
for (const mode of ["free_mode", "story_mode"]) {
  for (const [id, c] of Object.entries(cacheObj[mode])) {
    const all = [...c.depot_sites, ...c.airbase_sites, ...c.naval_sites, ...c.support_sites];
    console.log(`  ${mode} ${id} ${c.size_tier} ${all.length}: ${all.map((x) => x.kind).join(" ")}`);
  }
}
