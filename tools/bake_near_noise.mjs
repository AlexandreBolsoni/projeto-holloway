// Gera assets/map/near_noise.png: R = ruído suave, G = três oitavas somadas. Repete a cada 64 células.
import fs from "fs"; import zlib from "zlib";
const N = 512, P = 64, fr = (x) => x - Math.floor(x);
const h = (x, y, s) => { let n = Math.imul(x, 374761393) ^ Math.imul(y, 668265263) ^ Math.imul(s, 974634777); n = Math.imul(n ^ (n >>> 13), 1274126177); return ((n ^ (n >>> 16)) >>> 0) / 4294967295; };
const v = (x, y, per, s) => { const i = Math.floor(x), j = Math.floor(y); let a = x - i, b = y - j; a = a * a * (3 - 2 * a); b = b * b * (3 - 2 * b); const g = (p, q) => h(((p % per) + per) % per, ((q % per) + per) % per, s); return (g(i, j) * (1 - a) + g(i + 1, j) * a) * (1 - b) + (g(i, j + 1) * (1 - a) + g(i + 1, j + 1) * a) * b; };
const raw = Buffer.alloc((N * 3 + 1) * N);
for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
	const u = (x + .5) / N * P, w = (y + .5) / N * P, o = y * (N * 3 + 1) + 1 + x * 3;
	raw[o] = Math.round(v(u, w, P, 1) * 255);
	raw[o + 1] = Math.round((v(u, w, P, 2) * .5 + v(u * 2, w * 2, P * 2, 3) * .27 + v(u * 4, w * 4, P * 4, 4) * .15) / .92 * 255);
}
const T = Array.from({ length: 256 }, (_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1; return n >>> 0; });
const crc = (b) => { let c = 0xffffffff; for (const x of b) c = T[(c ^ x) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
const ch = (t, d) => { const b = Buffer.concat([Buffer.from(t), d]), l = Buffer.alloc(4), c = Buffer.alloc(4); l.writeUInt32BE(d.length); c.writeUInt32BE(crc(b)); return Buffer.concat([l, b, c]); };
const hd = Buffer.alloc(13); hd.writeUInt32BE(N, 0); hd.writeUInt32BE(N, 4); hd.set([8, 2, 0, 0, 0], 8);
fs.writeFileSync("assets/map/near_noise.png", Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), ch("IHDR", hd), ch("IDAT", zlib.deflateSync(raw, { level: 9 })), ch("IEND", Buffer.alloc(0))]));
