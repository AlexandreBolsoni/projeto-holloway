#!/usr/bin/env python3
"""
PROJETO HOLLOWAY — Verificador de Bundle de Produção Android (.aab / .apk)
Valida:
  1. Presença de todos os binários de mapa (.bin) e catálogos críticos (.json).
  2. Ausência de permissões proibidas no AndroidManifest.xml (100% offline / zero permissões sensíveis).
  3. Alinhamento de página de memória de 16 KB (p_align >= 16384 em todos os segmentos PT_LOAD)
     para bibliotecas nativas 64-bit (arm64-v8a / x86_64), usando llvm-readelf/readelf se disponível
     ou parser ELF64 nativo em Python puro.

Uso:
  python tools/verify_release_bundle.py builds/"Projeto Holloway.aab"
  python tools/verify_release_bundle.py builds/"Projeto Holloway.apk"
"""

from __future__ import annotations

import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile
from typing import Dict, List, Tuple

REQUIRED_ASSETS: List[str] = [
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
]

FORBIDDEN_PERMISSIONS: List[str] = [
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
]

PAGE_SIZE_16KB = 16384
PT_LOAD = 1


def find_manifest_entry(names: List[str]) -> str | None:
    for candidate in ("AndroidManifest.xml", "base/manifest/AndroidManifest.xml"):
        if candidate in names:
            return candidate
    for name in names:
        if name.endswith("AndroidManifest.xml"):
            return name
    return None


def scan_manifest_permissions(manifest_bytes: bytes) -> List[str]:
    """
    Inspeciona AndroidManifest.xml (AXML binário em APK ou Protobuf binário em AAB)
    procurando strings ASCII / UTF-16LE das permissões proibidas.
    """
    found: List[str] = []
    for perm in FORBIDDEN_PERMISSIONS:
        ascii_pat = perm.encode("ascii")
        utf16_pat = perm.encode("utf-16le")
        if ascii_pat in manifest_bytes or utf16_pat in manifest_bytes:
            found.append(perm)
    return found


def parse_elf64_load_alignments(elf_bytes: bytes) -> Tuple[bool, List[int], str]:
    """
    Parser ELF64 nativo (little-endian) para extrair p_align de todos os segmentos PT_LOAD.
    Retorna (ok_16kb, lista_de_alinhamentos, mensagem).
    """
    if len(elf_bytes) < 64 or elf_bytes[0:4] != b"\x7fELF":
        return False, [], "Arquivo não é um binário ELF válido"
    ei_class = elf_bytes[4]
    ei_data = elf_bytes[5]
    if ei_class != 2:
        return True, [], "ELF 32-bit (não sujeito ao requisito 64-bit 16 KB)"
    endian = "<" if ei_data == 1 else ">"

    # ELF64 header: e_phoff (offset 32, uint64), e_phentsize (offset 54, uint16), e_phnum (offset 56, uint16)
    e_phoff = struct.unpack_from(endian + "Q", elf_bytes, 32)[0]
    e_phentsize = struct.unpack_from(endian + "H", elf_bytes, 54)[0]
    e_phnum = struct.unpack_from(endian + "H", elf_bytes, 56)[0]

    aligns: List[int] = []
    for i in range(e_phnum):
        off = e_phoff + i * e_phentsize
        if off + 56 > len(elf_bytes):
            break
        p_type = struct.unpack_from(endian + "I", elf_bytes, off)[0]
        if p_type == PT_LOAD:
            # Elf64_Phdr: p_type(4), p_flags(4), p_offset(8), p_vaddr(8), p_paddr(8), p_filesz(8), p_memsz(8), p_align(8)
            p_align = struct.unpack_from(endian + "Q", elf_bytes, off + 48)[0]
            aligns.append(p_align)

    if not aligns:
        return False, [], "Nenhum segmento PT_LOAD encontrado"
    ok = all(a >= PAGE_SIZE_16KB and (a % PAGE_SIZE_16KB == 0) for a in aligns)
    return ok, aligns, "OK (16 KB)" if ok else f"FALHA (min p_align={min(aligns)})"


def check_so_via_readelf(readelf_bin: str, so_bytes: bytes) -> Tuple[bool, List[int], str] | None:
    tmp_path = None
    try:
        with tempfile.NamedTemporaryFile(delete=False, suffix=".so") as tf:
            tf.write(so_bytes)
            tmp_path = tf.name
        proc = subprocess.run(
            [readelf_bin, "-lW", tmp_path],
            capture_output=True,
            text=True,
            check=False,
        )
        if proc.returncode != 0:
            return None
        aligns: List[int] = []
        for line in proc.stdout.splitlines():
            stripped = line.strip()
            if stripped.startswith("LOAD"):
                tokens = stripped.split()
                if tokens:
                    last = tokens[-1]
                    if re.match(r"^0x[0-9a-fA-F]+$", last):
                        aligns.append(int(last, 16))
        if not aligns:
            return None
        ok = all(a >= PAGE_SIZE_16KB and (a % PAGE_SIZE_16KB == 0) for a in aligns)
        return ok, aligns, "OK (readelf 16 KB)" if ok else f"FALHA (readelf min={min(aligns)})"
    finally:
        if tmp_path and os.path.exists(tmp_path):
            os.remove(tmp_path)


def verify_bundle(bundle_path: str) -> int:
    if not os.path.isfile(bundle_path):
        print(f"[ERRO] Arquivo não encontrado: {bundle_path}")
        return 2

    size_mb = os.path.getsize(bundle_path) / (1024.0 * 1024.0)
    print(f"=== VERIFICADOR DE RELEASE · PROJETO HOLLOWAY ===")
    print(f"Pacote: {bundle_path} ({size_mb:.2f} MB)")

    errors: List[str] = []
    warnings: List[str] = []

    with zipfile.ZipFile(bundle_path, "r") as zf:
        names = zf.namelist()
        names_lower = {n.lower(): n for n in names}

        # 1. Assets críticos (.bin e .json)
        missing_assets: List[str] = []
        found_assets: Dict[str, str] = {}
        for req in REQUIRED_ASSETS:
            req_l = req.lower()
            matched = None
            for nl, orig in names_lower.items():
                if nl == req_l or nl.endswith("/" + req_l):
                    matched = orig
                    break
            if matched is None:
                missing_assets.append(req)
            else:
                found_assets[req] = matched

        print(f"\n[1/3] Assets Críticos (.bin / .json): {len(found_assets)}/{len(REQUIRED_ASSETS)} presentes")
        if missing_assets:
            for m in missing_assets:
                print(f"  [FAIL] Ausente no pacote: {m}")
                errors.append(f"Asset ausente: {m}")
        else:
            print("  [PASS] Todos os binários de mapa e catálogos JSON críticos foram empacotados.")

        # 2. Permissões no AndroidManifest.xml
        manifest_entry = find_manifest_entry(names)
        print(f"\n[2/3] Permissões no Manifesto ({manifest_entry or 'NÃO ENCONTRADO'}):")
        if manifest_entry is None:
            errors.append("AndroidManifest.xml não encontrado no pacote.")
            print("  [FAIL] AndroidManifest.xml ausente.")
        else:
            manifest_bytes = zf.read(manifest_entry)
            bad_perms = scan_manifest_permissions(manifest_bytes)
            if bad_perms:
                for p in bad_perms:
                    print(f"  [FAIL] Permissão proibida encontrada: {p}")
                    errors.append(f"Permissão proibida: {p}")
            else:
                print("  [PASS] Zero permissões proibidas (INTERNET, câmera, microfone, localização, storage, AD_ID).")

        # 3. Alinhamento 16 KB page size nas bibliotecas .so 64-bit
        readelf_bin = shutil.which("llvm-readelf") or shutil.which("readelf")
        so_64 = [
            n for n in names
            if n.endswith(".so") and ("arm64-v8a/" in n or "x86_64/" in n)
        ]
        tool_label = os.path.basename(readelf_bin) if readelf_bin else "parser ELF64 nativo"
        print(f"\n[3/3] Alinhamento de Página 16 KB (64-bit .so · {len(so_64)} libs · via {tool_label}):")
        if not so_64:
            warnings.append("Nenhuma biblioteca nativa 64-bit (.so) encontrada.")
            print("  [WARN] Nenhuma biblioteca .so 64-bit encontrada.")
        else:
            for so_name in sorted(so_64):
                so_bytes = zf.read(so_name)
                res = check_so_via_readelf(readelf_bin, so_bytes) if readelf_bin else None
                if res is None:
                    res = parse_elf64_load_alignments(so_bytes)
                ok_16k, aligns, msg = res
                aligns_hex = ", ".join(hex(a) for a in sorted(set(aligns)))
                if ok_16k:
                    print(f"  [PASS] {so_name} -> PT_LOAD p_align=[{aligns_hex}] ({msg})")
                else:
                    print(f"  [FAIL] {so_name} -> PT_LOAD p_align=[{aligns_hex}] ({msg})")
                    errors.append(f"16KB alignment falha em {so_name}: {msg}")

    print("\n--------------------------------------------------")
    if errors:
        print(f"RESULTADO: FAIL ({len(errors)} erro(s), {len(warnings)} aviso(s))")
        return 1
    print(f"RESULTADO: PASS (0 erros, {len(warnings)} aviso(s))")
    return 0


def main() -> int:
    if len(sys.argv) < 2:
        default_candidates = [
            os.path.join("builds", "Projeto Holloway.aab"),
            os.path.join("builds", "Projeto Holloway.apk"),
        ]
        target = next((c for c in default_candidates if os.path.isfile(c)), "")
        if not target:
            print("Uso: python tools/verify_release_bundle.py <caminho_para_aab_ou_apk>")
            return 2
    else:
        target = sys.argv[1]
    return verify_bundle(target)


if __name__ == "__main__":
    sys.exit(main())
