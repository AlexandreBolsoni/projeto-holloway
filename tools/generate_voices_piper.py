"""
Gerador 100% offline de vozes em Português do Brasil (pt-BR) para o Conselheiro do PROJETO HOLLOWAY.
Lê todas as falas de `res://data/advisor_lines.json` e gera arquivos `.ogg` (Vorbis) em `res://assets/voices/<id>.ogg`
usando Piper TTS localmente (sem nuvem, sem chave de API).

Uso:
  python tools/generate_voices_piper.py --check
  python tools/generate_voices_piper.py --piper C:\\caminho\\piper\\piper.exe --model C:\\caminho\\pt_BR-faber-medium.onnx
"""

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
DEFAULT_JSON = os.path.join(ROOT, "data", "advisor_lines.json")
DEFAULT_OUT_DIR = os.path.join(ROOT, "assets", "voices")


def _clean_text_for_tts(text: str) -> str:
    """Adapta símbolos gráficos da UI para pronúncia natural em pt-BR no Piper TTS."""
    t = text
    t = t.replace("+1 Divisão · 20$", "mais uma divisão, por vinte de caixa")
    t = t.replace("20$", "vinte de caixa")
    t = t.replace("1.5x", "um vírgula cinco vezes")
    t = t.replace("1.5×", "um vírgula cinco vezes")
    t = t.replace("+/T", "por turno")
    t = t.replace("P&D", "pesquisa e desenvolvimento")
    t = t.replace("×", " versus ")
    t = t.replace("−", " menos ")
    t = t.replace("·", ", ")
    t = re.sub(r"\s+", " ", t).strip()
    return t


def _load_lines(json_path: str) -> list[dict]:
    if not os.path.isfile(json_path):
        raise FileNotFoundError(f"Arquivo JSON não encontrado: {json_path}")
    with open(json_path, "r", encoding="utf-8") as f:
        data = json.load(f)
    if not isinstance(data, list) or len(data) == 0:
        raise ValueError("advisor_lines.json deve conter uma lista não-vazia de falas.")
    seen_ids = set()
    valid = []
    for idx, item in enumerate(data):
        lid = str(item.get("id", "")).strip()
        txt = str(item.get("text", "")).strip()
        sid = str(item.get("screen_id", "")).strip()
        if not lid or not txt or not sid:
            raise ValueError(f"Entrada #{idx} inválida em advisor_lines.json (requer id, screen_id e text).")
        if lid in seen_ids:
            raise ValueError(f"ID duplicado em advisor_lines.json: {lid}")
        seen_ids.add(lid)
        valid.append(item)
    return valid


def _find_binary(explicit_path: str | None, candidates: list[str]) -> str | None:
    if explicit_path:
        if os.path.isfile(explicit_path):
            return os.path.abspath(explicit_path)
        found = shutil.which(explicit_path)
        if found:
            return found
        return None
    for cand in candidates:
        if os.path.isfile(cand):
            return os.path.abspath(cand)
        found = shutil.which(cand)
        if found:
            return found
    return None


def _convert_wav_to_ogg(wav_path: str, ogg_path: str, ffmpeg_bin: str | None) -> None:
    if ffmpeg_bin:
        cmd = [
            ffmpeg_bin,
            "-y",
            "-loglevel",
            "error",
            "-i",
            wav_path,
            "-af",
            "highpass=f=75,acompressor=threshold=-16dB:ratio=2.5:attack=15:release=180,loudnorm=I=-16:TP=-1.5:LRA=9",
            "-ac",
            "1",
            "-ar",
            "22050",
            "-c:a",
            "libvorbis",
            "-qscale:a",
            "5",
            ogg_path,
        ]
        subprocess.run(cmd, check=True)
        return

    oggenc_bin = shutil.which("oggenc")
    if oggenc_bin:
        subprocess.run([oggenc_bin, "-Q", "-q", "5", "-o", ogg_path, wav_path], check=True)
        return

    try:
        import soundfile as sf  # type: ignore

        audio, sr = sf.read(wav_path)
        sf.write(ogg_path, audio, sr, format="OGG", subtype="VORBIS")
        return
    except Exception as exc:
        raise RuntimeError(
            "Conversor .ogg não encontrado. Instale 'ffmpeg' no PATH (recomendado) ou 'pip install soundfile'."
        ) from exc


def main() -> int:
    parser = argparse.ArgumentParser(description="Gera vozes offline (.ogg) do Conselheiro via Piper TTS (pt-BR).")
    parser.add_argument("--json", default=DEFAULT_JSON, help="Caminho para data/advisor_lines.json")
    parser.add_argument("--out-dir", default=DEFAULT_OUT_DIR, help="Pasta de saída (res://assets/voices)")
    parser.add_argument("--piper", default=None, help="Caminho do executável piper / piper.exe")
    parser.add_argument("--model", default=None, help="Caminho do modelo .onnx (ex.: pt_BR-faber-medium.onnx)")
    parser.add_argument("--length-scale", type=float, default=1.04, help="Cadência da fala (1.0 = normal, 1.05 = mais pausado)")
    parser.add_argument("--force", action="store_true", help="Regera arquivos .ogg já existentes")
    parser.add_argument("--check", action="store_true", help="Apenas valida o JSON e verifica ferramentas locais")
    args = parser.parse_args()

    lines = _load_lines(args.json)
    os.makedirs(args.out_dir, exist_ok=True)

    local_piper_dir = os.path.join(os.path.dirname(__file__), "piper")
    piper_bin = _find_binary(
        args.piper,
        [
            os.path.join(local_piper_dir, "piper.exe"),
            os.path.join(local_piper_dir, "piper"),
            "piper.exe",
            "piper",
        ],
    )
    ffmpeg_bin = _find_binary(None, ["ffmpeg.exe", "ffmpeg"])

    model_path = args.model
    if not model_path and os.path.isdir(local_piper_dir):
        for fn in os.listdir(local_piper_dir):
            if fn.endswith(".onnx") and ("pt_BR" in fn or "pt-br" in fn.lower()):
                model_path = os.path.join(local_piper_dir, fn)
                break

    if args.check:
        print(f"ADVISOR_VOICE_CATALOG_OK: {len(lines)} falas validadas em {args.json}")
        for entry in lines:
            lid = entry["id"]
            spoken = _clean_text_for_tts(entry["text"])
            target_ogg = os.path.join(args.out_dir, f"{lid}.ogg")
            exists_tag = "EXISTS" if os.path.isfile(target_ogg) else "PENDING"
            print(f"  - [{exists_tag}] {lid} ({entry['screen_id']}): {len(spoken)} chars")
        print(f"PIPER_BINARY: {piper_bin or 'NOT_INSTALLED (opcional - veja tools/VOICES_README.md)'}")
        print(f"PT_BR_MODEL:  {model_path or 'NOT_FOUND (opcional - ex: pt_BR-faber-medium.onnx)'}")
        print(f"FFMPEG_BIN:   {ffmpeg_bin or 'NOT_INSTALLED (necessário apenas ao gerar os .ogg)'}")
        return 0

    if not piper_bin:
        print("ERRO: Executável 'piper' não encontrado. Passe --piper C:\\caminho\\piper.exe (veja tools/VOICES_README.md).", file=sys.stderr)
        return 1
    if not model_path or not os.path.isfile(model_path):
        print("ERRO: Modelo .onnx não encontrado. Passe --model C:\\caminho\\pt_BR-faber-medium.onnx (veja tools/VOICES_README.md).", file=sys.stderr)
        return 1

    generated = 0
    for entry in lines:
        lid = entry["id"]
        out_ogg = os.path.join(args.out_dir, f"{lid}.ogg")
        if os.path.isfile(out_ogg) and not args.force:
            print(f"[SKIP] {lid}.ogg já existe (use --force para regerar).")
            continue

        spoken_text = _clean_text_for_tts(entry["text"])
        with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
            tmp_wav = tmp.name

        try:
            cmd = [
                piper_bin,
                "--model",
                os.path.abspath(model_path),
                "--output_file",
                tmp_wav,
                "--length_scale",
                str(args.length_scale),
            ]
            subprocess.run(cmd, input=spoken_text.encode("utf-8"), check=True)
            _convert_wav_to_ogg(tmp_wav, out_ogg, ffmpeg_bin)
            kb = os.path.getsize(out_ogg) / 1024.0
            print(f"[OK] Gerado {out_ogg} ({kb:.1f} KB)")
            generated += 1
        finally:
            if os.path.isfile(tmp_wav):
                os.remove(tmp_wav)

    print(f"CONCLUÍDO: {generated} arquivo(s) .ogg gerado(s) em {args.out_dir}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
