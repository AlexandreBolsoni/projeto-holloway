/** Projeção e preenchimento de polígonos usados pelos geradores de mapa. */
export const LAT_MAX = 83.0;
export const LAT_MIN = -60.0;

export function lonlatToXY(lon, lat, w, h) {
  const clamped = Math.max(LAT_MIN, Math.min(LAT_MAX, lat));
  const x = ((lon + 180.0) / 360.0) * (w - 1);
  const y = ((LAT_MAX - clamped) / (LAT_MAX - LAT_MIN)) * (h - 1);
  return [x, y];
}

export function rasterizePolygon(rings, buf, w, h, val) {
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
