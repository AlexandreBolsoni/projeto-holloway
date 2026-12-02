import fs from "fs";
import path from "path";
import zlib from "zlib";
import { fileURLToPath } from "url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const PROJECT_DIR = path.dirname(__dirname);
const GEOJSON_PATH = path.join(__dirname, "ne_50m_admin_0_countries.geojson");
const NATIONS_JSON_PATH = path.join(PROJECT_DIR, "data", "free_mode_nations.json");
const OUT_ID_PNG = path.join(PROJECT_DIR, "assets", "map", "free_mode_id_map.png");
const OUT_HITGRID = path.join(PROJECT_DIR, "assets", "map", "free_mode_hitgrid.bin");
const OUT_OCEAN_MASK = path.join(PROJECT_DIR, "assets", "map", "free_mode_ocean_mask.bin");
const OUT_ANCHORS = path.join(PROJECT_DIR, "assets", "map", "free_mode_anchors.json");

const ID_W = 2048;
const ID_H = 1024;
const GRID_W = 512;
const GRID_H = 256;
const OCEAN_W = 256;
const OCEAN_H = 128;
const LAT_MAX = 83.0;
const LAT_MIN = -60.0;

function lonlatToXY(lon, lat, w, h) {
  const clamped = Math.max(LAT_MIN, Math.min(LAT_MAX, lat));
  const x = ((lon + 180.0) / 360.0) * (w - 1);
  const y = ((LAT_MAX - clamped) / (LAT_MAX - LAT_MIN)) * (h - 1);
  return [x, y];
}

// Standard IEEE 802.3 CRC32 for PNG chunks
const crcTable = new Uint32Array(256);
for (let n = 0; n < 256; n++) {
  let c = n;
  for (let k = 0; k < 8; k++) c = (c & 1) ? (0xedb88320 ^ (c >>> 1)) : (c >>> 1);
  crcTable[n] = c >>> 0;
}
function crc32(buf) {
  let c = 0xffffffff;
  for (let i = 0; i < buf.length; i++) c = crcTable[(c ^ buf[i]) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

function pngChunk(tagStr, data) {
  const tag = Buffer.from(tagStr, "ascii");
  const len = Buffer.alloc(4);
  len.writeUInt32BE(data.length, 0);
  const crcBuf = Buffer.alloc(4);
  crcBuf.writeUInt32BE(crc32(Buffer.concat([tag, data])), 0);
  return Buffer.concat([len, tag, data, crcBuf]);
}

function writePngRgb(outPath, w, h, rgb) {
  const stride = w * 3;
  const raw = Buffer.alloc((stride + 1) * h);
  for (let y = 0; y < h; y++) {
    raw[y * (stride + 1)] = 0;
    rgb.copy(raw, y * (stride + 1) + 1, y * stride, (y + 1) * stride);
  }
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(w, 0);
  ihdr.writeUInt32BE(h, 4);
  ihdr[8] = 8;
  ihdr[9] = 2; // RGB
  ihdr[10] = 0;
  ihdr[11] = 0;
  ihdr[12] = 0;
  const idat = zlib.deflateSync(raw, { level: 6 });
  const sig = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);
  fs.writeFileSync(outPath, Buffer.concat([sig, pngChunk("IHDR", ihdr), pngChunk("IDAT", idat), pngChunk("IEND", Buffer.alloc(0))]));
}

function rasterizePolygon(rings, buf, w, h, val) {
  if (!rings.length) return { count: 0, sx: 0, sy: 0 };
  const outer = rings[0];
  let minY = h - 1;
  let maxY = 0;
  for (const p of outer) {
    if (p[1] < minY) minY = p[1];
    if (p[1] > maxY) maxY = p[1];
  }
  const y0 = Math.max(0, Math.floor(minY));
  const y1 = Math.min(h - 1, Math.floor(maxY));

  let count = 0;
  let sx = 0;
  let sy = 0;
  const xs = [];

  for (let y = y0; y <= y1; y++) {
    const yf = y + 0.5;
    xs.length = 0;
    for (const ring of rings) {
      const n = ring.length;
      if (n < 3) continue;
      for (let i = 0; i < n; i++) {
        const p0 = ring[i];
        const p1 = ring[(i + 1) % n];
        if ((p0[1] <= yf && yf < p1[1]) || (p1[1] <= yf && yf < p0[1])) {
          const t = (yf - p0[1]) / (p1[1] - p0[1]);
          xs.push(p0[0] + t * (p1[0] - p0[0]));
        }
      }
    }
    if (!xs.length) continue;
    xs.sort((a, b) => a - b);
    const rowOff = y * w;
    for (let k = 0; k + 1 < xs.length; k += 2) {
      const xa = Math.max(0, Math.floor(xs[k]));
      const xb = Math.min(w - 1, Math.floor(xs[k + 1]));
      if (xb >= xa) {
        buf.fill(val, rowOff + xa, rowOff + xb + 1);
        const span = xb - xa + 1;
        count += span;
        sx += ((xa + xb) * 0.5) * span;
        sy += y * span;
      }
    }
  }
  return { count, sx, sy };
}

const nationsData = JSON.parse(fs.readFileSync(NATIONS_JSON_PATH, "utf8"));
const nations = nationsData.nations;

const isoToIdx = new Map();
const idxToId = new Map();
for (const n of nations) {
  isoToIdx.set(n.iso_a3.toUpperCase(), n.map_index);
  idxToId.set(n.map_index, n.id);
}
const MAX_NATIONS = nations.length;
const isoAliases = new Map([
  ["US1", isoToIdx.get("USA")],
  ["GB1", isoToIdx.get("GBR")],
  ["FR1", isoToIdx.get("FRA")],
  ["FXX", isoToIdx.get("FRA")],
  ["CH1", isoToIdx.get("CHN")],
  ["KA1", isoToIdx.get("KAZ")],
  ["AU1", isoToIdx.get("AUS")],
  ["PSX", isoToIdx.get("PSE")],
]);

const geo = JSON.parse(fs.readFileSync(GEOJSON_PATH, "utf8"));
const landBuf = Buffer.alloc(ID_W * ID_H, 0);
const bestPolyArea = new Map();
const bestPolyCentroid = new Map();

for (const feat of geo.features || []) {
  const props = feat.properties || {};
  const candidates = [
    String(props.ISO_A3 || "").toUpperCase(),
    String(props.ADM0_A3 || "").toUpperCase(),
    String(props.SOV_A3 || "").toUpperCase(),
    String(props.ISO_A3_EH || "").toUpperCase(),
  ];
  let matchedIdx = 0;
  for (const code of candidates) {
    if (isoToIdx.has(code)) {
      matchedIdx = isoToIdx.get(code);
      break;
    }
    if (isoAliases.has(code)) {
      matchedIdx = isoAliases.get(code);
      break;
    }
  }

  const val = matchedIdx > 0 ? matchedIdx : 250;
  const geom = feat.geometry || {};
  const polygons = geom.type === "Polygon" ? [geom.coordinates] : (geom.type === "MultiPolygon" ? geom.coordinates : []);

  for (const poly of polygons) {
    const rings = poly.map((ring) => ring.map((pt) => lonlatToXY(pt[0], pt[1], ID_W, ID_H)));
    const { count, sx, sy } = rasterizePolygon(rings, landBuf, ID_W, ID_H, val);
    if (matchedIdx > 0 && count > 0) {
      const cid = idxToId.get(matchedIdx);
      const cx = sx / count;
      const cy = sy / count;
      let penalty = 1.0;
      if (cid === "fra" && cx < 900.0) penalty = 0.05;
      else if (cid === "usa" && (cx < 260.0 || cy < 190.0)) penalty = 0.1;
      const effArea = count * penalty;
      if (effArea > (bestPolyArea.get(cid) ?? -1)) {
        bestPolyArea.set(cid, effArea);
        bestPolyCentroid.set(cid, [cx, cy]);
      }
    }
  }
}

const rgb = Buffer.alloc(ID_W * ID_H * 3, 0);
const edgeDirs = [[-1, 0], [1, 0], [0, -1], [0, 1], [-2, 0], [2, 0], [0, -2], [0, 2]];
for (let y = 0; y < ID_H; y++) {
  const row = y * ID_W;
  for (let x = 0; x < ID_W; x++) {
    const v = landBuf[row + x];
    const p3 = (row + x) * 3;
    if (v >= 1 && v <= MAX_NATIONS) {
      let isEdge = false;
      for (const [dy, dx] of edgeDirs) {
        const ny = y + dy;
        const nx = x + dx;
        if (ny < 0 || ny >= ID_H || nx < 0 || nx >= ID_W || landBuf[ny * ID_W + nx] !== v) {
          isEdge = true;
          break;
        }
      }
      rgb[p3] = v * 6;
      rgb[p3 + 1] = 255;
      rgb[p3 + 2] = isEdge ? 255 : 0;
    } else if (v === 250) {
      rgb[p3] = 24;
      rgb[p3 + 1] = 0;
      rgb[p3 + 2] = 0;
    }
  }
}

writePngRgb(OUT_ID_PNG, ID_W, ID_H, rgb);

const hitgrid = Buffer.alloc(GRID_W * GRID_H, 0);
const sxRatio = ID_W / GRID_W;
const syRatio = ID_H / GRID_H;
for (let gy = 0; gy < GRID_H; gy++) {
  const y0 = gy * syRatio;
  for (let gx = 0; gx < GRID_W; gx++) {
    const x0 = gx * sxRatio;
    let picked = 0;
    for (let dy = 0; dy < syRatio && !picked; dy++) {
      const row = (y0 + dy) * ID_W;
      for (let dx = 0; dx < sxRatio; dx++) {
        const v = landBuf[row + x0 + dx];
        if (v >= 1 && v <= MAX_NATIONS) {
          picked = v;
          break;
        }
      }
    }
    hitgrid[gy * GRID_W + gx] = picked;
  }
}
// Ensure micro-territories (e.g., Palestine/Gaza, Israel, Switzerland) are always clickable at their centroid!
for (const n of nations) {
  if (bestPolyCentroid.has(n.id)) {
    const [cx, cy] = bestPolyCentroid.get(n.id);
    const gx = Math.max(0, Math.min(GRID_W - 1, Math.floor((cx * GRID_W) / ID_W)));
    const gy = Math.max(0, Math.min(GRID_H - 1, Math.floor((cy * GRID_H) / ID_H)));
    if (hitgrid[gy * GRID_W + gx] !== n.map_index) {
      hitgrid[gy * GRID_W + gx] = n.map_index;
    }
  }
}
fs.writeFileSync(OUT_HITGRID, hitgrid);

// Bake 256x128 (32 KB) conservative land/sea navigation mask (0 = navigable ocean, 1 = land)
const oceanMask = Buffer.alloc(OCEAN_W * OCEAN_H, 0);
const oxRatio = ID_W / OCEAN_W;
const oyRatio = ID_H / OCEAN_H;
let oceanCells = 0;
for (let gy = 0; gy < OCEAN_H; gy++) {
  const y0 = gy * oyRatio;
  for (let gx = 0; gx < OCEAN_W; gx++) {
    const x0 = gx * oxRatio;
    let landPx = 0;
    for (let dy = 0; dy < oyRatio; dy++) {
      const row = (y0 + dy) * ID_W;
      for (let dx = 0; dx < oxRatio; dx++) {
        if (landBuf[row + x0 + dx] !== 0) {
          landPx++;
        }
      }
    }
    // Conservative: ANY cell with >= 2 land pixels out of 64 is treated as impassable land
    const isLand = landPx >= 2 ? 1 : 0;
    oceanMask[gy * OCEAN_W + gx] = isLand;
    if (!isLand) oceanCells++;
  }
}
// Open true real-world maritime straits & narrow seas (strictly 4-connected so no diagonal corner-cutting is needed!):
const MARITIME_STRAIT_CELLS = [
  // Strait of Gibraltar (Atlantic <-> W-Med) & Strait of Sicily (W-Med <-> E-Med)
  [124, 42], [125, 42], [126, 42], [126, 41], [127, 41],
  [134, 40], [134, 41], [135, 41], [136, 41], [136, 42],
  // Danish Straits (North Sea <-> Baltic Sea for Poland)
  [133, 24], [134, 24], [135, 23], [135, 24], [136, 24], [137, 24], [138, 24], [139, 24],
  // Aegean / Dardanelles / Bosporus (Mediterranean <-> Black Sea for Turkey & Ukraine)
  [148, 36], [148, 37], [148, 38], [148, 39], [148, 40], [148, 41], [148, 42],
  // Red Sea centerline + Suez + Bab el-Mandeb (strictly 4-connected stairstep!)
  [150, 45], [150, 46], [151, 46], [151, 47], [151, 48], [152, 48], [152, 49], [152, 50],
  [153, 50], [153, 51], [153, 52], [154, 52], [154, 53], [154, 54], [155, 54], [155, 55],
  [155, 56], [156, 56], [156, 57], [156, 58], [157, 58], [157, 59], [157, 60], [158, 60],
  [158, 61], [158, 62], [158, 63],
  // Persian Gulf centerline + Strait of Hormuz (strictly 4-connected!)
  [163, 48], [164, 48], [164, 49], [165, 49], [165, 50], [166, 50], [166, 51],
  [167, 51], [168, 51], [169, 51], [169, 52],
  // Korea Strait (East China Sea <-> Sea of Japan, strictly 4-connected!)
  [218, 45], [218, 44], [219, 44], [219, 43], [220, 43], [220, 42], [221, 42],
  // Straits of Florida & Yucatan Channel (Gulf of Mexico <-> Atlantic/Caribbean)
  [66, 54], [67, 54], [70, 52], [71, 52], [72, 52], [73, 52],
  // Luzon Strait (South China Sea <-> Pacific) & Karimata Strait (South China Sea <-> Java Sea for Indonesia)
  [214, 55], [214, 56], [204, 75], [204, 76], [205, 76], [205, 77], [205, 78],
];
for (const [gx, gy] of MARITIME_STRAIT_CELLS) {
  if (gx >= 0 && gx < OCEAN_W && gy >= 0 && gy < OCEAN_H) {
    oceanMask[gy * OCEAN_W + gx] = 0;
  }
}
fs.writeFileSync(OUT_OCEAN_MASK, oceanMask);

const anchors = { countries: {} };
const missing = [];
for (const n of nations) {
  const cid = n.id;
  const idx = n.map_index;
  let cx = 1024.0;
  let cy = 512.0;
  if (bestPolyCentroid.has(cid)) {
    [cx, cy] = bestPolyCentroid.get(cid);
  } else {
    missing.push(cid);
  }
  anchors.countries[cid] = {
    index: idx,
    color_r: idx * 6,
    pixel: { x: Math.round(cx * 10) / 10, y: Math.round(cy * 10) / 10 },
    uv: { x: Math.round((cx / ID_W) * 100000) / 100000, y: Math.round((cy / ID_H) * 100000) / 100000 },
  };
}
fs.writeFileSync(OUT_ANCHORS, JSON.stringify(anchors, null, 2), "utf8");

console.log(`FREE_MODE_MAP_OK: ${nations.length} nations rasterized, missing=${JSON.stringify(missing)}`);
console.log(`  ID PNG:     ${fs.statSync(OUT_ID_PNG).size} bytes`);
console.log(`  HITGRID:    ${fs.statSync(OUT_HITGRID).size} bytes`);
console.log(`  OCEAN_MASK: ${fs.statSync(OUT_OCEAN_MASK).size} bytes (${oceanCells}/${OCEAN_W * OCEAN_H} ocean cells)`);
console.log(`  ANCHORS:    ${fs.statSync(OUT_ANCHORS).size} bytes`);
