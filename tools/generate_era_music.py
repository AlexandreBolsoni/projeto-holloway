"""
Gerador offline de trilhas sonoras ambientais suaves e em loop limpo para as 3 Eras do PROJETO HOLLOWAY.
Produz arquivos WAV 16-bit/22050Hz em res://assets/music/ com crossfade circular de 2.0s (zero estalo no loop).
O usuário pode substituir qualquer faixa 1:1 colocando era_1.ogg, era_2.ogg ou era_3.ogg na mesma pasta.
"""

import math
import os
import struct
import wave

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
MUSIC_DIR = os.path.join(ROOT, "assets", "music")
os.makedirs(MUSIC_DIR, exist_ok=True)

SAMPLE_RATE = 22050
LOOP_SECONDS = 16.0
OVERLAP_SECONDS = 2.0


def _soft_clip(x: float) -> float:
    return math.tanh(x * 1.15) * 0.88


def _render_seamless_loop(sample_fn, duration: float = LOOP_SECONDS, overlap: float = OVERLAP_SECONDS) -> list[int]:
    n_loop = int(round(duration * SAMPLE_RATE))
    n_over = int(round(overlap * SAMPLE_RATE))
    total = n_loop + n_over

    raw = [sample_fn(i / SAMPLE_RATE, duration) for i in range(total)]

    # Equal-power raised-cosine circular crossfade: blend tail [n_loop..total) into head [0..n_over)
    looped = raw[:n_loop]
    for i in range(n_over):
        u = i / float(n_over)
        w_head = math.sin(0.5 * math.pi * u)
        w_tail = math.cos(0.5 * math.pi * u)
        looped[i] = looped[i] * w_head + raw[n_loop + i] * w_tail

    # Normalize gently to comfortable non-fatiguing background peak (~0.24 full-scale)
    peak = max((abs(v) for v in looped), default=1e-6)
    target_peak = 0.24
    gain = target_peak / max(peak, 1e-6)

    out: list[int] = []
    for v in looped:
        s = _soft_clip(v * gain)
        out.append(max(-32767, min(32767, int(round(s * 32767.0)))))
    return out


def _write_wav(path: str, samples: list[int]) -> None:
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(struct.pack(f"<{len(samples)}h", *samples))


def _era1_sample(t: float, dur: float) -> float:
    """Era 1 (1938-1944): Drone grave de cordas em Ré menor + pulsação calma de sala de campanha."""
    # Warm bowed low strings (D2, A2, D3, F3, A3) with slow organic breathing LFOs
    breath1 = 0.72 + 0.28 * math.sin(2.0 * math.pi * (t / 8.0))
    breath2 = 0.76 + 0.24 * math.sin(2.0 * math.pi * (t / 16.0) + 1.1)

    # Subtle cello harmonic warmth (fundamental + soft 2nd + gentle 3rd harmonic, well below 700 Hz)
    cello_d2 = (
        0.52 * math.sin(2.0 * math.pi * 73.42 * t)
        + 0.16 * math.sin(2.0 * math.pi * 146.84 * t + 0.3)
        + 0.05 * math.sin(2.0 * math.pi * 220.26 * t)
    )
    fifth_a2 = (
        0.34 * math.sin(2.0 * math.pi * 110.00 * t)
        + 0.09 * math.sin(2.0 * math.pi * 220.00 * t + 0.5)
    )
    minor_f3 = 0.18 * math.sin(2.0 * math.pi * 174.61 * t) * breath2
    high_a3 = 0.09 * math.sin(2.0 * math.pi * 220.00 * t + 0.2 * math.sin(2.0 * math.pi * 0.25 * t)) * breath1

    # Very subtle low command-room pulse every 4.0 seconds (soft 55 Hz felt timpani swell)
    beat_phase = (t % 4.0) / 4.0
    pulse_env = math.exp(-beat_phase * 7.5) * math.sin(min(1.0, beat_phase * 28.0) * math.pi * 0.5)
    pulse = 0.14 * pulse_env * math.sin(2.0 * math.pi * 55.0 * t)

    return (cello_d2 * breath1 + fifth_a2 + minor_f3 + high_a3 + pulse) * 0.65


def _era2_sample(t: float, dur: float) -> float:
    """Era 2 (Guerra Fria): Pad analógico frio suspenso (C2-G2-D3-G3) + sonar/radar distante suave."""
    sway = 0.78 + 0.22 * math.sin(2.0 * math.pi * (t / 16.0))
    shimmer = 0.70 + 0.30 * math.sin(2.0 * math.pi * (t / 5.3333) + 0.6)

    # Cool detuned analog open-fifth pad (no harsh harmonics)
    pad = (
        0.46 * math.sin(2.0 * math.pi * 65.41 * t)
        + 0.14 * math.sin(2.0 * math.pi * 65.66 * t + 0.8)
        + 0.32 * math.sin(2.0 * math.pi * 98.00 * t)
        + 0.14 * math.sin(2.0 * math.pi * 97.82 * t + 1.4)
        + 0.19 * math.sin(2.0 * math.pi * 146.83 * t) * sway
        + 0.10 * math.sin(2.0 * math.pi * 196.00 * t) * shimmer
        + 0.05 * math.sin(2.0 * math.pi * 246.94 * t) * sway  # Cool major 7th B3 air
    )

    # Soft distant radar/sonar ping every 8 seconds with quiet secondary echo
    radar_t = (t - 2.5) % 8.0
    ping = 0.0
    if 0.0 <= radar_t < 2.2:
        atk = min(1.0, radar_t / 0.045)
        dec = math.exp(-radar_t * 2.4)
        ping += 0.11 * atk * dec * math.sin(2.0 * math.pi * 523.25 * t)  # C5 gentle sine ping
    echo_t = radar_t - 0.55
    if 0.0 <= echo_t < 1.8:
        atk_e = min(1.0, echo_t / 0.05)
        dec_e = math.exp(-echo_t * 2.9)
        ping += 0.042 * atk_e * dec_e * math.sin(2.0 * math.pi * 523.25 * t)

    return (pad + ping) * 0.65


def _era3_sample(t: float, dur: float) -> float:
    """Era 3 (Guerra Tecnológica): Ambientação eletrônica limpa, minimalista e cristalina (Am9)."""
    drift_a = 0.74 + 0.26 * math.sin(2.0 * math.pi * (t / 16.0) + 0.4)
    drift_b = 0.70 + 0.30 * math.sin(2.0 * math.pi * (t / 8.0) + 2.1)

    # Clean glass synth pad (A2, E3, B3, C4, E4)
    glass_pad = (
        0.42 * math.sin(2.0 * math.pi * 110.00 * t)
        + 0.28 * math.sin(2.0 * math.pi * 164.81 * t) * drift_a
        + 0.16 * math.sin(2.0 * math.pi * 246.94 * t) * drift_b
        + 0.11 * math.sin(2.0 * math.pi * 261.63 * t) * drift_a
        + 0.08 * math.sin(2.0 * math.pi * 329.63 * t) * (1.0 - 0.35 * drift_b)
    )

    # Minimalist slow digital chime progression (4 gentle notes across 16s: E4 -> B3 -> C4 -> G4)
    chime_notes = [329.63, 246.94, 261.63, 392.00]
    step_dur = 4.0
    step_idx = int((t % dur) // step_dur) % len(chime_notes)
    local_t = t % step_dur
    chime_atk = min(1.0, local_t / 0.18)
    chime_dec = math.exp(-local_t * 1.15)
    freq = chime_notes[step_idx]
    chime = 0.10 * chime_atk * chime_dec * (
        0.80 * math.sin(2.0 * math.pi * freq * t)
        + 0.20 * math.sin(2.0 * math.pi * freq * 2.0 * t)
    )

    return (glass_pad + chime) * 0.65


def main() -> None:
    specs = [
        ("era_1.wav", _era1_sample, "Era 1 (1938-1944 · Cordas Graves & Sala de Campanha)"),
        ("era_2.wav", _era2_sample, "Era 2 (Guerra Fria · Pad Analógico & Sonar Distante)"),
        ("era_3.wav", _era3_sample, "Era 3 (Guerra Tecnológica · Eletrônica Minimalista)"),
    ]
    for filename, fn, desc in specs:
        out_path = os.path.join(MUSIC_DIR, filename)
        samples = _render_seamless_loop(fn)
        _write_wav(out_path, samples)
        kb = os.path.getsize(out_path) / 1024.0
        print(f"GENERATED {filename} ({kb:.1f} KB, {LOOP_SECONDS:.0f}s seamless loop) - {desc}")
    print("ERA_MUSIC_GENERATED_OK")


if __name__ == "__main__":
    main()
