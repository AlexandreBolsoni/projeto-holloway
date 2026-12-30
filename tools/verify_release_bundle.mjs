#!/usr/bin/env node
/**
 * PROJETO HOLLOWAY — Verificador de Bundle de Produção Android (.aab / .apk) em Node.js (zero dependências)
 * Espelho exato de tools/verify_release_bundle.py para ambientes Windows/CI sem Python instalado.
 * Valida:
 *   1. Presença dos binários de mapa (.bin) e catálogos críticos (.json).
 *   2. Ausência de permissões proibidas no AndroidManifest.xml.
 *   3. Alinhamento de página de memória de 16 KB (p_align >= 16384 em todos os segmentos PT_LOAD)
 *      para todas as bibliotecas nativas 64-bit (arm64-v8a / x86_64) via parser ELF64 nativo.
 */

import fs from "fs";
import path from "path";
import zlib from "zlib";

const REQUIRED_ASSETS = [
  "assets/map/world_hitgrid.bin",
  "assets/map/free_mode_hitgrid.bin",
  "assets/map/free_mode_ocean_mask.bin",
  "assets/map/free_mode_anchors.json",
  "assets/map/world_relief.png.import",
  "assets/map/world_relief_w.png.import",
  "assets/map/world_relief_e.png.import",
  "assets/map/world_depth.png.import",
  "assets/map/cloud_layer.png.import",
  "assets/hangar/surface_detail.png.import",
  "assets/hangar/hangar_era1.hdr.import",
  "assets/hangar/sky_era1.jpg.import",
  "assets/hangar/hangar_era2.hdr.import",
  "assets/hangar/sky_era2.jpg.import",
  "assets/hangar/hangar_era3.hdr.import",
  "assets/hangar/sky_era3.jpg.import",
  "assets/map/world_base_neutral.png.import",
  "data/countries.json",
  "data/free_mode_nations.json",
  "data/free_mode_debates.json",
  "data/free_mode_storylets.json",
  "data/free_mode_twists.json",
  "data/crises.json",
];

const FORBIDDEN_PERMISSIONS = [
  "android.permission.INTERNET",
  "android.permission.ACCESS_NETWORK_STATE",
  "android.permission.CAMERA",
  "android.permission.RECORD_AUDIO",
  "android.permission.ACCESS_FINE_LOCATION",
  "android.permission.ACCESS_COARSE_LOCATION",
  "android.permission.READ_EXTERNAL_STORAGE",
  "android.permission.WRITE_EXTERNAL_STORAGE",
  "android.permission.READ_CONTACTS",
  "com.google.android.gms.permission.AD_ID",
];

const PAGE_SIZE_16KB = 16384n;
const PT_LOAD = 1;

function readZipEntries(filePath) {
  const buf = fs.readFileSync(filePath);
  // Locate End of Central Directory (EOCD) signature 0x06054b50
  let eocdOffset = -1;
  const minOffset = Math.max(0, buf.length - 65557);
  for (let i = buf.length - 22; i >= minOffset; i--) {
    if (buf.readUInt32LE(i) === 0x06054b50) {
      eocdOffset = i;
      break;
    }
  }
  if (eocdOffset === -1) {
    throw new Error("Assinatura ZIP EOCD não encontrada.");
  }

  const totalEntries = buf.readUInt16LE(eocdOffset + 10);
  const cdSize = buf.readUInt32LE(eocdOffset + 12);
  const cdOffset = buf.readUInt32LE(eocdOffset + 16);

  const entries = new Map();
  let ptr = cdOffset;
  const cdEnd = cdOffset + cdSize;
  for (let idx = 0; idx < totalEntries && ptr < cdEnd; idx++) {
    if (buf.readUInt32LE(ptr) !== 0x02014b50) {
      break;
    }
    const compression = buf.readUInt16LE(ptr + 10);
    const compSize = buf.readUInt32LE(ptr + 20);
    const nameLen = buf.readUInt16LE(ptr + 28);
    const extraLen = buf.readUInt16LE(ptr + 30);
    const commentLen = buf.readUInt16LE(ptr + 32);
    const localHeaderOffset = buf.readUInt32LE(ptr + 42);
    const name = buf.subarray(ptr + 46, ptr + 46 + nameLen).toString("utf8");
    entries.set(name, { name, compression, compSize, localHeaderOffset });
    ptr += 46 + nameLen + extraLen + commentLen;
  }

  function readEntryData(entryName) {
    const info = entries.get(entryName);
    if (!info) return null;
    const lh = info.localHeaderOffset;
    if (buf.readUInt32LE(lh) !== 0x04034b50) {
      throw new Error(`Cabeçalho local ZIP inválido para ${entryName}`);
    }
    const fnLen = buf.readUInt16LE(lh + 26);
    const exLen = buf.readUInt16LE(lh + 28);
    const dataStart = lh + 30 + fnLen + exLen;
    const raw = buf.subarray(dataStart, dataStart + info.compSize);
    if (info.compression === 0) return raw;
    if (info.compression === 8) return zlib.inflateRawSync(raw);
    throw new Error(`Método de compressão ZIP não suportado (${info.compression}) em ${entryName}`);
  }

  return { names: [...entries.keys()], readEntryData };
}

function scanManifestPermissions(manifestBuf) {
  const found = [];
  for (const perm of FORBIDDEN_PERMISSIONS) {
    const asciiBuf = Buffer.from(perm, "ascii");
    const utf16Buf = Buffer.from(perm, "utf16le");
    if (manifestBuf.includes(asciiBuf) || manifestBuf.includes(utf16Buf)) {
      found.push(perm);
    }
  }
  return found;
}

function parseElf64LoadAlignments(elfBuf) {
  if (elfBuf.length < 64 || elfBuf[0] !== 0x7f || elfBuf[1] !== 0x45 || elfBuf[2] !== 0x4c || elfBuf[3] !== 0x46) {
    return { ok: false, aligns: [], msg: "Arquivo não é ELF válido" };
  }
  const eiClass = elfBuf[4];
  const eiData = elfBuf[5];
  if (eiClass !== 2) {
    return { ok: true, aligns: [], msg: "ELF 32-bit (isento da regra 64-bit 16 KB)" };
  }
  const isLE = eiData === 1;
  const readU16 = (o) => (isLE ? elfBuf.readUInt16LE(o) : elfBuf.readUInt16BE(o));
  const readU32 = (o) => (isLE ? elfBuf.readUInt32LE(o) : elfBuf.readUInt32BE(o));
  const readU64 = (o) => (isLE ? elfBuf.readBigUInt64LE(o) : elfBuf.readBigUInt64BE(o));

  const ePhoff = Number(readU64(32));
  const ePhentsize = readU16(54);
  const ePhnum = readU16(56);

  const aligns = [];
  for (let i = 0; i < ePhnum; i++) {
    const off = ePhoff + i * ePhentsize;
    if (off + 56 > elfBuf.length) break;
    const pType = readU32(off);
    if (pType === PT_LOAD) {
      aligns.push(readU64(off + 48));
    }
  }
  if (aligns.length === 0) {
    return { ok: false, aligns: [], msg: "Nenhum segmento PT_LOAD encontrado" };
  }
  const ok = aligns.every((a) => a >= PAGE_SIZE_16KB && a % PAGE_SIZE_16KB === 0n);
  const minAlign = aligns.reduce((m, a) => (a < m ? a : m), aligns[0]);
  return {
    ok,
    aligns,
    msg: ok ? "OK (16 KB)" : `FALHA (min p_align=${minAlign.toString()})`,
  };
}

function verifyBundle(bundlePath) {
  if (!fs.existsSync(bundlePath)) {
    console.error(`[ERRO] Arquivo não encontrado: ${bundlePath}`);
    process.exit(2);
  }
  const sizeMb = fs.statSync(bundlePath).size / (1024 * 1024);
  console.log("=== VERIFICADOR DE RELEASE · PROJETO HOLLOWAY (Node.js) ===");
  console.log(`Pacote: ${bundlePath} (${sizeMb.toFixed(2)} MB)`);

  const { names, readEntryData } = readZipEntries(bundlePath);
  const namesLower = new Map(names.map((n) => [n.toLowerCase(), n]));
  const errors = [];
  const warnings = [];

  // 1. Assets críticos
  const missing = [];
  let foundCount = 0;
  for (const req of REQUIRED_ASSETS) {
    const reqL = req.toLowerCase();
    let matched = null;
    for (const [nl, orig] of namesLower.entries()) {
      if (nl === reqL || nl.endsWith("/" + reqL)) {
        matched = orig;
        break;
      }
    }
    if (!matched) missing.push(req);
    else foundCount++;
  }
  console.log(`\n[1/3] Assets Críticos (.bin / .json): ${foundCount}/${REQUIRED_ASSETS.length} presentes`);
  if (missing.length > 0) {
    for (const m of missing) {
      console.log(`  [FAIL] Ausente no pacote: ${m}`);
      errors.push(`Asset ausente: ${m}`);
    }
  } else {
    console.log("  [PASS] Todos os binários de mapa e catálogos JSON críticos foram empacotados.");
  }

  // 2. Permissões do AndroidManifest.xml
  const manifestEntry =
    names.find((n) => n === "AndroidManifest.xml") ||
    names.find((n) => n === "base/manifest/AndroidManifest.xml") ||
    names.find((n) => n.endsWith("AndroidManifest.xml"));

  console.log(`\n[2/3] Permissões no Manifesto (${manifestEntry || "NÃO ENCONTRADO"}):`);
  if (!manifestEntry) {
    console.log("  [FAIL] AndroidManifest.xml não encontrado.");
    errors.push("AndroidManifest.xml ausente");
  } else {
    const manifestBuf = readEntryData(manifestEntry);
    const badPerms = scanManifestPermissions(manifestBuf);
    if (badPerms.length > 0) {
      for (const p of badPerms) {
        console.log(`  [FAIL] Permissão proibida encontrada: ${p}`);
        errors.push(`Permissão proibida: ${p}`);
      }
    } else {
      console.log("  [PASS] Zero permissões proibidas (INTERNET, câmera, microfone, localização, storage, AD_ID).");
    }
  }

  // 3. Alinhamento 16 KB page size em 64-bit .so
  const so64 = names.filter((n) => n.endsWith(".so") && (n.includes("arm64-v8a/") || n.includes("x86_64/"))).sort();
  console.log(`\n[3/3] Alinhamento de Página 16 KB (64-bit .so · ${so64.length} libs · parser ELF64 nativo):`);
  if (so64.length === 0) {
    warnings.push("Nenhuma biblioteca .so 64-bit encontrada.");
    console.log("  [WARN] Nenhuma biblioteca .so 64-bit encontrada.");
  } else {
    for (const soName of so64) {
      const soBuf = readEntryData(soName);
      const res = parseElf64LoadAlignments(soBuf);
      const alignsHex = [...new Set(res.aligns.map((a) => "0x" + a.toString(16)))].join(", ");
      if (res.ok) {
        console.log(`  [PASS] ${soName} -> PT_LOAD p_align=[${alignsHex}] (${res.msg})`);
      } else {
        console.log(`  [FAIL] ${soName} -> PT_LOAD p_align=[${alignsHex}] (${res.msg})`);
        errors.push(`16KB alignment falha em ${soName}: ${res.msg}`);
      }
    }
  }

  console.log("\n--------------------------------------------------");
  if (errors.length > 0) {
    console.log(`RESULTADO: FAIL (${errors.length} erro(s), ${warnings.length} aviso(s))`);
    process.exit(1);
  }
  console.log(`RESULTADO: PASS (0 erros, ${warnings.length} aviso(s))`);
  process.exit(0);
}

const argTarget = process.argv[2];
let target = argTarget;
if (!target) {
  const candidates = [
    path.join("builds", "Projeto Holloway.aab"),
    path.join("builds", "Projeto Holloway.apk"),
  ];
  target = candidates.find((c) => fs.existsSync(c));
}
if (!target) {
  console.error("Uso: node tools/verify_release_bundle.mjs <caminho_para_aab_ou_apk>");
  process.exit(2);
}
verifyBundle(target);
