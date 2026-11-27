import math
import os
import struct
import wave

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
PORTRAITS_DIR = os.path.join(ROOT, "assets", "portraits")
ICONS_DIR = os.path.join(ROOT, "assets", "icons")
SFX_DIR = os.path.join(ROOT, "assets", "sfx")

os.makedirs(PORTRAITS_DIR, exist_ok=True)
os.makedirs(ICONS_DIR, exist_ok=True)
os.makedirs(SFX_DIR, exist_ok=True)

# 1. Stylized RPG Half-Body Chief of Staff Portrait (advisor_chief.svg)
ADVISOR_SVG = """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 280" width="256" height="280">
  <defs>
    <linearGradient id="bgGrad" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#1D2937"/>
      <stop offset="100%" stop-color="#131C26"/>
    </linearGradient>
    <linearGradient id="coatGrad" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#2F4259"/>
      <stop offset="100%" stop-color="#1D2937"/>
    </linearGradient>
  </defs>
  <rect x="4" y="4" width="248" height="272" rx="22" fill="url(#bgGrad)" stroke="#E0AE4A" stroke-width="4"/>
  <circle cx="128" cy="112" r="84" fill="#26364A" opacity="0.55"/>
  <circle cx="128" cy="112" r="72" fill="none" stroke="#52C4D1" stroke-width="1.5" stroke-dasharray="6 5" opacity="0.5"/>
  <!-- Officer Uniform Coat & Epaulettes -->
  <path d="M34 272 L52 188 Q74 166 128 166 Q182 166 204 188 L222 272 Z" fill="url(#coatGrad)" stroke="#5F7690" stroke-width="3"/>
  <!-- Gold Epaulettes -->
  <rect x="46" y="176" width="38" height="12" rx="5" transform="rotate(-12 65 182)" fill="#E0AE4A"/>
  <rect x="172" y="176" width="38" height="12" rx="5" transform="rotate(12 191 182)" fill="#E0AE4A"/>
  <!-- Shirt & Tie -->
  <polygon points="108,168 148,168 128,226" fill="#F4F1EA"/>
  <polygon points="122,174 134,174 137,218 128,230 119,218" fill="#131C26"/>
  <!-- Collar Lapels -->
  <polygon points="94,168 108,168 122,222 86,198" fill="#26364A" stroke="#5F7690" stroke-width="2"/>
  <polygon points="162,168 148,168 134,222 170,198" fill="#26364A" stroke="#5F7690" stroke-width="2"/>
  <!-- Tactical Ribbons & Star -->
  <rect x="150" y="208" width="28" height="8" rx="2" fill="#E0AE4A"/>
  <rect x="150" y="219" width="20" height="7" rx="2" fill="#52C4D1"/>
  <rect x="172" y="219" width="12" height="7" rx="2" fill="#FA8080"/>
  <!-- Neck & Head -->
  <rect x="112" y="142" width="32" height="30" rx="10" fill="#D8B08C"/>
  <path d="M88 96 Q88 58 128 58 Q168 58 168 96 L166 128 Q164 156 128 158 Q92 156 90 128 Z" fill="#E4BE9B" stroke="#8C6B4F" stroke-width="2"/>
  <!-- Silver-Templed Hair & Distinguished Mustache -->
  <path d="M88 102 L85 84 Q92 64 128 64 Q164 64 171 84 L168 102 Z" fill="#4A5564"/>
  <rect x="86" y="96" width="8" height="20" rx="3" fill="#B4C2D1"/>
  <rect x="162" y="96" width="8" height="20" rx="3" fill="#B4C2D1"/>
  <!-- Eyes & Brows -->
  <rect x="102" y="102" width="16" height="4" rx="2" fill="#34404E"/>
  <rect x="138" y="102" width="16" height="4" rx="2" fill="#34404E"/>
  <circle cx="110" cy="112" r="4.2" fill="#131C26"/>
  <circle cx="146" cy="112" r="4.2" fill="#131C26"/>
  <!-- Nose & Mustache -->
  <path d="M128 110 L125 126 L132 127" fill="none" stroke="#A67E5B" stroke-width="2.5" stroke-linecap="round"/>
  <path d="M108 136 Q128 129 148 136 Q138 142 128 139 Q118 142 108 136 Z" fill="#5F6D7E"/>
  <!-- Officer Peaked Cap -->
  <path d="M74 78 Q128 42 182 78 L172 90 Q128 78 84 90 Z" fill="#26364A" stroke="#5F7690" stroke-width="2.5"/>
  <path d="M82 88 Q128 78 174 88 L170 96 Q128 88 86 96 Z" fill="#131C26"/>
  <line x1="84" y1="87" x2="172" y2="87" stroke="#E0AE4A" stroke-width="3.5"/>
  <!-- Gold Star Emblem on Cap -->
  <polygon points="128,60 131,68 140,68 133,73 135,81 128,76 121,81 123,73 116,68 125,68" fill="#E0AE4A"/>
</svg>
"""
with open(os.path.join(PORTRAITS_DIR, "advisor_chief.svg"), "w", encoding="utf-8") as f:
    f.write(ADVISOR_SVG)

# 2. Clean Settings Gear SVG Icon (settings.svg)
SETTINGS_SVG = """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64">
  <path fill="#FFFFFF" d="M27.5 6h9l1.8 6.8a18.8 18.8 0 0 1 4.6 2.7l6.7-2.1 4.5 7.8-4.9 4.9a19.5 19.5 0 0 1 0 5.4l4.9 4.9-4.5 7.8-6.7-2.1a18.8 18.8 0 0 1-4.6 2.7L36.5 58h-9l-1.8-6.8a18.8 18.8 0 0 1-4.6-2.7l-6.7 2.1-4.5-7.8 4.9-4.9a19.5 19.5 0 0 1 0-5.4l-4.9-4.9 4.5-7.8 6.7 2.1a18.8 18.8 0 0 1 4.6-2.7L27.5 6zm4.5 17a9 9 0 1 0 0 18 9 9 0 0 0 0-18z"/>
</svg>
"""
with open(os.path.join(ICONS_DIR, "settings.svg"), "w", encoding="utf-8") as f:
    f.write(SETTINGS_SVG)


def write_wav(filepath: str, samples: list[int], sample_rate: int = 22050) -> None:
    with wave.open(filepath, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        wf.writeframes(struct.pack(f"<{len(samples)}h", *samples))


# 3. Soft RPG Voice Blip (45 ms warm 255 Hz cadence tone)
sr = 22050
blip_len = int(sr * 0.045)
blip_samples = []
for i in range(blip_len):
    t = i / sr
    env = math.sin(math.pi * (i / blip_len)) ** 0.8
    val = 0.28 * env * (0.75 * math.sin(2.0 * math.pi * 255.0 * t) + 0.25 * math.sin(2.0 * math.pi * 510.0 * t))
    blip_samples.append(max(-32767, min(32767, int(val * 32767))))
write_wav(os.path.join(SFX_DIR, "voice_blip.wav"), blip_samples, sr)

# 4. Seamless 6-second Tactical Ambient Pad (D2 + A2 + F3 gentle warm pad)
amb_dur = 6.0
amb_len = int(sr * amb_dur)
amb_samples = []
freqs = [73.42, 110.00, 146.83, 174.61]  # D2, A2, D3, F3 (exact integer cycles in 6s approx smoothed at loop ends)
for i in range(amb_len):
    t = i / sr
    # Smooth fade at first/last 0.15s for clickless looping
    edge = min(1.0, i / (sr * 0.15), (amb_len - 1 - i) / (sr * 0.15))
    lfo = 0.85 + 0.15 * math.sin(2.0 * math.pi * (t / amb_dur))
    sig = (
        0.38 * math.sin(2.0 * math.pi * 73.5 * t)
        + 0.28 * math.sin(2.0 * math.pi * 110.0 * t)
        + 0.20 * math.sin(2.0 * math.pi * 147.0 * t)
        + 0.14 * math.sin(2.0 * math.pi * 174.5 * t)
    )
    val = 0.18 * edge * lfo * sig
    amb_samples.append(max(-32767, min(32767, int(val * 32767))))
write_wav(os.path.join(SFX_DIR, "ambient_theme.wav"), amb_samples, sr)

print("ONBOARDING_ASSETS_GENERATED_OK")
