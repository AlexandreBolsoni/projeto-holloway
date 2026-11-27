#!/usr/bin/env python3
"""
Generates deterministic 100% offline UI assets for PROJETO HOLLOWAY's 3-Era Asymmetric Overhaul:
1. 64x64 9-slice Tactical Plates & Physical Buttons per Era (res://assets/ui/)
2. Subtle tileable 128x128 micro-grain, radial emblem halo, and asymmetric map vignette (res://assets/ui/)
3. Era-specific tactile click WAV sound effects (res://assets/sfx/click_era1..3.wav)
4. Solid geometric military/editorial stencil SVGs (res://assets/icons/*.svg)
5. Optional OFL display & tabular mono fonts (BarlowCondensed, Rajdhani, JetBrainsMono) into res://assets/fonts/
"""

from __future__ import annotations
import math
import os
import random
import struct
import urllib.request
import wave
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
UI_DIR = ROOT / "assets" / "ui"
SFX_DIR = ROOT / "assets" / "sfx"
ICONS_DIR = ROOT / "assets" / "icons"
FONTS_DIR = ROOT / "assets" / "fonts"


def write_png_rgba(path: Path, width: int, height: int, pixels: list[tuple[int, int, int, int]]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    raw = bytearray()
    idx = 0
    for _y in range(height):
        raw.append(0)  # filter type 0 (None)
        for _x in range(width):
            r, g, b, a = pixels[idx]
            raw.extend((r & 255, g & 255, b & 255, a & 255))
            idx += 1

    def chunk(tag: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    path.write_bytes(png)


def inside_era_shape(x: int, y: int, w: int, h: int, era: int) -> bool:
    if x < 0 or y < 0 or x >= w or y >= h:
        return False
    if era == 1:
        # Crisp 2px corner cut + subtle asymmetric top-right 4px architectural bevel
        if (x == 0 and y == 0) or (x == 0 and y == h - 1) or (x == w - 1 and y == h - 1):
            return False
        if (w - 1 - x) + y < 4:
            return False
        return True
    elif era == 2:
        # Sharp 0px industrial corners + single 45-degree top-right chamfer (9px)
        if (w - 1 - x) + y < 9:
            return False
        return True
    else:
        # Era 3: Asymmetric opposite 45-degree chamfers (top-left 9px & bottom-right 9px)
        if (x + y) < 9:
            return False
        if (w - 1 - x) + (h - 1 - y) < 9:
            return False
        return True


def generate_tactical_plates() -> None:
    w, h = 64, 64
    for era in (1, 2, 3):
        px: list[tuple[int, int, int, int]] = []
        for y in range(h):
            for x in range(w):
                if not inside_era_shape(x, y, w, h, era):
                    px.append((0, 0, 0, 0))
                    continue

                # Check vertical neighbors inside shape to detect top specular edge & bottom shadow edge
                above_in = inside_era_shape(x, y - 1, w, h, era)
                below_in = inside_era_shape(x, y + 1, w, h, era)
                below2_in = inside_era_shape(x, y + 2, w, h, era)

                if not above_in:
                    # 1px top highlight (simulating overhead war-room light; modulates cleanly over dark tint)
                    # Since StyleBoxTexture modulates color, we bake base=228 grey so 255 gives +12% specular lift!
                    px.append((255, 255, 255, 255))
                elif not below_in:
                    # Bottom-most 1px deep shadow
                    px.append((95, 95, 100, 255))
                elif not below2_in:
                    # 2nd bottom px dry shadow
                    px.append((135, 135, 142, 255))
                else:
                    # Subtle vertical gradient (230 at top -> 216 at bottom) for matte physical plate feel
                    t = y / float(h - 1)
                    v = int(round(230 - 12 * t))
                    px.append((v, v, v, 255))
        write_png_rgba(UI_DIR / f"plate_era{era}.png", w, h, px)


def generate_physical_buttons() -> None:
    w, h = 64, 64
    for era in (1, 2, 3):
        # Normal Primary Button: crisp Era silhouette + 1px top highlight + 4px darkened physical bottom lip
        norm_px: list[tuple[int, int, int, int]] = []
        for y in range(h):
            for x in range(w):
                if not inside_era_shape(x, y, w, h, era):
                    norm_px.append((0, 0, 0, 0))
                    continue
                above_in = inside_era_shape(x, y - 1, w, h, era)
                # Distance to bottom of shape in this column
                dist_bottom = 0
                for dy in range(1, 6):
                    if inside_era_shape(x, y + dy, w, h, era):
                        dist_bottom = dy
                    else:
                        break
                if dist_bottom < 3:
                    # Physical 3px darkened bottom base (#8F6F2D when modulated by #C9A24D -> ~0.70 multiplier)
                    norm_px.append((172, 166, 156, 255))
                elif not above_in:
                    norm_px.append((255, 255, 255, 255))
                else:
                    t = y / float(h - 1)
                    v = int(round(246 - 10 * t))
                    norm_px.append((v, v, v, 255))
        write_png_rgba(UI_DIR / f"btn_primary_era{era}.png", w, h, norm_px)

        # Pressed Primary Button: shifted down by 2px (top 2px transparent), bottom lip shrinks to 1px!
        press_px: list[tuple[int, int, int, int]] = []
        for y in range(h):
            for x in range(w):
                if y < 2 or not inside_era_shape(x, y - 2, w, h - 2, era):
                    press_px.append((0, 0, 0, 0))
                    continue
                above_in = (y - 1 >= 2) and inside_era_shape(x, y - 3, w, h - 2, era)
                below_in = inside_era_shape(x, y - 1, w, h - 2, era)
                if not below_in:
                    press_px.append((165, 160, 152, 255))
                elif not above_in:
                    press_px.append((232, 232, 232, 255))
                else:
                    press_px.append((218, 218, 218, 255))
        write_png_rgba(UI_DIR / f"btn_primary_pressed_era{era}.png", w, h, press_px)


def generate_reticle_and_overlays() -> None:
    # 1. Era 3 Active Selection Reticle Brackets (64x64 9-slice: crisp ⌜ ⌝ & ⌞ ⌟ corner ticks)
    w, h = 64, 64
    ret_px: list[tuple[int, int, int, int]] = []
    arm = 11
    thick = 2
    for y in range(h):
        for x in range(w):
            in_tl = (x < arm and y < thick) or (y < arm and x < thick)
            in_tr = (x >= w - arm and y < thick) or (y < arm and x >= w - thick)
            in_bl = (x < arm and y >= h - thick) or (y >= h - arm and x < thick)
            in_br = (x >= w - arm and y >= h - thick) or (y >= h - arm and x >= w - thick)
            if in_tl or in_tr or in_bl or in_br:
                ret_px.append((255, 255, 255, 235))
            else:
                ret_px.append((255, 255, 255, 10))
    write_png_rgba(UI_DIR / "reticle_era3.png", w, h, ret_px)

    # 2. Subtle Tileable Micro-Grain (128x128, ~3% alpha neutral speckle to break flat digital plastic look)
    gw, gh = 128, 128
    rng = random.Random(19380901)
    grain_px: list[tuple[int, int, int, int]] = []
    for _y in range(gh):
        for _x in range(gw):
            n = rng.randint(0, 255)
            bright = 255 if n > 128 else 0
            alpha = rng.randint(3, 9)  # ~1.5% to 3.5% opacity!
            grain_px.append((bright, bright, bright, alpha))
    write_png_rgba(UI_DIR / "grain_subtle.png", gw, gh, grain_px)

    # 3. Radial Emblem Halo (256x256 smooth falloff, zero square box!)
    ew, eh = 256, 256
    halo_px: list[tuple[int, int, int, int]] = []
    cx, cy = (ew - 1) * 0.5, (eh - 1) * 0.5
    max_r = ew * 0.48
    for y in range(eh):
        for x in range(ew):
            d = math.hypot(x - cx, y - cy) / max_r
            if d >= 1.0:
                halo_px.append((255, 255, 255, 0))
            else:
                falloff = math.pow(1.0 - d * d, 2.4)
                a = int(round(78 * falloff))
                halo_px.append((255, 255, 255, a))
    write_png_rgba(UI_DIR / "emblem_halo.png", ew, eh, halo_px)

    # 4. Asymmetric Cinematic Map Vignette for TitleScreen (256x256: darker on left & lower third)
    vw, vh = 256, 256
    vig_px: list[tuple[int, int, int, int]] = []
    for y in range(vh):
        ny = y / float(vh - 1)
        for x in range(vw):
            nx = x / float(vw - 1)
            # Clearer window in upper-right-center (nx~0.62, ny~0.34) so panning world map breathes!
            dx = (nx - 0.62) * 1.15
            dy = (ny - 0.34) * 1.05
            radial = min(1.0, math.hypot(dx, dy))
            bottom_weight = max(0.0, (ny - 0.42) / 0.58) * 0.42
            left_weight = max(0.0, (0.55 - nx) / 0.55) * 0.22
            darkness = min(0.96, 0.44 + 0.46 * (radial ** 1.35) + bottom_weight + left_weight)
            vig_px.append((10, 12, 15, int(round(darkness * 255))))
    write_png_rgba(UI_DIR / "map_vignette.png", vw, vh, vig_px)


def write_wav_mono(path: Path, samples: list[float], sample_rate: int = 44100) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    pcm = bytearray()
    for s in samples:
        clamped = max(-0.98, min(0.98, s))
        pcm.extend(struct.pack("<h", int(round(clamped * 32767.0))))
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        wf.writeframes(bytes(pcm))


def generate_era_click_sfx() -> None:
    sr = 44100
    rng = random.Random(421938)

    # Era 1: Warm dry brass + cotton-chart tactile click (~45 ms)
    n1 = int(sr * 0.045)
    s1: list[float] = []
    for i in range(n1):
        t = i / float(sr)
        env_body = math.exp(-t * 145.0)
        env_paper = math.exp(-t * 320.0)
        brass = 0.42 * math.sin(2.0 * math.pi * 410.0 * t) + 0.22 * math.sin(2.0 * math.pi * 890.0 * t)
        paper = 0.35 * (rng.uniform(-1.0, 1.0)) * env_paper
        fade = min(1.0, i / 24.0) * min(1.0, (n1 - 1 - i) / 64.0)
        s1.append((brass * env_body + paper) * 0.58 * fade)
    write_wav_mono(SFX_DIR / "click_era1.wav", s1, sr)

    # Era 2: Crisp Braun / NORAD metallic relay switch (~40 ms, subtle two-step latch at 9 ms)
    n2 = int(sr * 0.040)
    s2: list[float] = []
    for i in range(n2):
        t = i / float(sr)
        latch1 = math.exp(-t * 260.0) * (
            0.50 * math.sin(2.0 * math.pi * 1180.0 * t)
            + 0.30 * math.sin(2.0 * math.pi * 2420.0 * t)
        )
        latch2 = 0.0
        if t >= 0.0085:
            t2 = t - 0.0085
            latch2 = math.exp(-t2 * 340.0) * 0.36 * math.sin(2.0 * math.pi * 1680.0 * t2)
        fade = min(1.0, i / 18.0) * min(1.0, (n2 - 1 - i) / 56.0)
        s2.append((latch1 + latch2) * 0.56 * fade)
    write_wav_mono(SFX_DIR / "click_era2.wav", s2, sr)

    # Era 3: Clean stealth avionics acoustic pulse (~34 ms, pure surgical damped harmonic, zero harshness)
    n3 = int(sr * 0.034)
    s3: list[float] = []
    for i in range(n3):
        t = i / float(sr)
        env = math.exp(-t * 210.0)
        freq = 1520.0 - 340.0 * (t / 0.034)
        tone = 0.52 * math.sin(2.0 * math.pi * freq * t) + 0.18 * math.sin(2.0 * math.pi * (freq * 2.0) * t)
        fade = min(1.0, i / 20.0) * min(1.0, (n3 - 1 - i) / 64.0)
        s3.append(tone * env * 0.50 * fade)
    write_wav_mono(SFX_DIR / "click_era3.wav", s3, sr)


SOLID_STENCIL_SVGS: dict[str, str] = {
    # Ministry & Core Domain Stencils (Solid fill="#FFFFFF" with crisp tactical cutouts)
    "defense.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" fill-rule="evenodd" d="M12 2L4 5.2v6.1C4 16.9 7.5 21.1 12 22.5c4.5-1.4 8-5.6 8-11.2V5.2L12 2zm-1.1 4.8h2.2v3.7h3.7v2.2h-3.7v4.5h-2.2v-4.5H7.2v-2.2h3.7V6.8z"/>
</svg>""",
    "economy.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" fill-rule="evenodd" d="M3 20V9.5l5 3V9.5l5 3V5h8v15H3zm12.5-11.5v2.5h2.5V8.5h-2.5zm0 4.5v2.5h2.5V13h-2.5zM5.5 15v2.5H8V15H5.5zm5 0v2.5H13V15h-2.5z"/>
</svg>""",
    "health.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" fill-rule="evenodd" d="M5 3h14l2 2v14l-2 2H5l-2-2V5l2-2zm5.5 3.5v4h-4v3h4v4h3v-4h4v-3h-4v-4h-3z"/>
</svg>""",
    "science.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" d="M12 2l8.66 5v10L12 22l-8.66-5V7L12 2zm0 3.2L6.2 8.55v6.9L12 18.8l5.8-3.35v-6.9L12 5.2zm0 3.6a3.2 3.2 0 1 1 0 6.4 3.2 3.2 0 0 1 0-6.4z"/>
</svg>""",
    # Resources & Top HUD Solid Stencils
    "ore.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" d="M9.5 3L3 9.5 6.2 20h11.6L21 9.5 14.5 3h-5zm.9 2.6h3.2l4.1 4.1-6.2 2.4L9.5 6.4l.9-.8z"/>
</svg>""",
    "oil.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" fill-rule="evenodd" d="M12 2.2C12 2.2 5.5 9.8 5.5 14.8A6.5 6.5 0 0 0 18.5 14.8C18.5 9.8 12 2.2 12 2.2zm-2.4 11.3a3.6 3.6 0 0 0 3.1 3.8v1.8a5.2 5.2 0 0 1-4.8-5.6h1.7z"/>
</svg>""",
    "food.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" d="M11 2h2v20h-2V2zm-1.5 2.5C6.5 4.5 5 6.8 5 9.2c2.8 0 4.5-1.8 4.5-4.7zm5 0c0 2.9 1.7 4.7 4.5 4.7 0-2.4-1.5-4.7-4.5-4.7zm-5 6C6.5 10.5 5 12.8 5 15.2c2.8 0 4.5-1.8 4.5-4.7zm5 0c0 2.9 1.7 4.7 4.5 4.7 0-2.4-1.5-4.7-4.5-4.7z"/>
</svg>""",
    "treasury.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" fill-rule="evenodd" d="M12 2L2 7v2h20V7L12 2zM4 11h3v7H4v-7zm6.5 0h3v7h-3v-7zM17 11h3v7h-3v-7zM2 19.5h20V22H2v-2.5z"/>
</svg>""",
    "tension.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" fill-rule="evenodd" d="M12 2.5L21.8 20H2.2L12 2.5zm-1.2 6.5v5.2h2.4V9h-2.4zm0 6.8v2.4h2.4v-2.4h-2.4z"/>
</svg>""",
    "approval.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" d="M12 2l2.9 6.1 6.7.8-4.9 4.6 1.3 6.6L12 16.9 6 20.1l1.3-6.6L2.4 8.9l6.7-.8L12 2z"/>
</svg>""",
    "competence.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" d="M3 16h4v5H3v-5zm6.5-5h4v10h-4V11zM16 5h5v16h-5V5z"/>
</svg>""",
    "engagement.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" d="M12 4a3.5 3.5 0 1 1 0 7 3.5 3.5 0 0 1 0-7zm-6.5 2.5a2.5 2.5 0 1 1 0 5 2.5 2.5 0 0 1 0-5zm13 0a2.5 2.5 0 1 1 0 5 2.5 2.5 0 0 1 0-5zM12 13c3.5 0 6.5 1.8 6.5 4.5V20h-13v-2.5C5.5 14.8 8.5 13 12 13zm-7.5 1c.9 0 1.8.2 2.5.6-1 .9-1.5 2.1-1.5 3.4V20H1.5v-2c0-2.2 1.4-4 3-4zm15 0c1.6 0 3 1.8 3 4v2H18.5v-2c0-1.3-.5-2.5-1.5-3.4.7-.4 1.6-.6 2.5-.6z"/>
</svg>""",
    "loyalty.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" fill-rule="evenodd" d="M12 2l8 3.6v5.8c0 5.3-3.4 9.6-8 11.1-4.6-1.5-8-5.8-8-11.1V5.6L12 2zm-1.3 11.2l-2.6-2.6-1.6 1.6 4.2 4.2 6.8-6.8-1.6-1.6-5.2 5.2z"/>
</svg>""",
    # Workshop Vehicle Stencils
    "tank.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" fill-rule="evenodd" d="M7 6h7l1.8 3H23v2.2h-6.2l.7 1.8H21l1.5 2.5L21 19H3l-1.5-3.5L3 13h3.5L7 6zm-2.2 9.5a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3zm4.8 0a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3zm4.8 0a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3zm4.8 0a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3z"/>
</svg>""",
    "aircraft.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" d="M12 2l2 6.5 8 4v2.2l-8-2.2V18l3 2v2l-5-1.3L7 22v-2l3-2v-5.5l-8 2.2v-2.2l8-4L12 2z"/>
</svg>""",
    "ship.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" d="M9 4h4v3h3l1.5 4H22l-2.5 7H4.5L2 11h4.5L8 7h1V4zm-3 16h12l1.5 2H4.5L6 20z"/>
</svg>""",
    # Utility & Bottom Command Bar Stencils
    "settings.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" fill-rule="evenodd" d="M10.2 2h3.6l.6 2.5c.6.2 1.2.5 1.7.9l2.4-.9 1.8 3.1-1.9 1.7c.1.6.1 1.3 0 1.9l1.9 1.7-1.8 3.1-2.4-.9c-.5.4-1.1.7-1.7.9L13.8 22h-3.6l-.6-2.5c-.6-.2-1.2-.5-1.7-.9l-2.4.9-1.8-3.1 1.9-1.7c-.1-.6-.1-1.3 0-1.9L3.7 8.6l1.8-3.1 2.4.9c.5-.4 1.1-.7 1.7-.9L10.2 2zM12 8.5a3.5 3.5 0 1 0 0 7 3.5 3.5 0 0 0 0-7z"/>
</svg>""",
    "sound_on.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" d="M3 9h4.5L13 4v16l-5.5-5H3V9zm13.2-2.2l1.5-1.5a9.5 9.5 0 0 1 0 13.4l-1.5-1.5a7.4 7.4 0 0 0 0-10.4zm-2.2 2.4l1.5-1.5a5.5 5.5 0 0 1 0 8.6L14 14.8a3.4 3.4 0 0 0 0-5.6z"/>
</svg>""",
    "sound_off.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" d="M3 9h4.5L13 4v16l-5.5-5H3V9zm13.1-.1l2.4 2.4 2.4-2.4 1.5 1.5-2.4 2.4 2.4 2.4-1.5 1.5-2.4-2.4-2.4 2.4-1.5-1.5 2.4-2.4-2.4-2.4 1.5-1.5z"/>
</svg>""",
    "help.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" fill-rule="evenodd" d="M12 2L21 5.5v13L12 22 3 18.5v-13L12 2zm0 4.5c-2.2 0-3.8 1.3-3.9 3.3h2.3c.1-.8.7-1.3 1.6-1.3.9 0 1.5.5 1.5 1.2 0 .6-.4 1-1.2 1.5-.9.5-1.5 1.2-1.5 2.5v.5h2.3v-.3c0-.7.4-1.1 1.3-1.6 1-.6 1.7-1.4 1.7-2.7 0-1.9-1.6-3.1-4.1-3.1zm-1.2 9.2v2.4h2.4v-2.4h-2.4z"/>
</svg>""",
    "nav_map.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" d="M8.5 3L3 5.4v15.2l5.5-2.4 7 2.8 5.5-2.4V3.4L15.5 5.8 8.5 3zm1 2.5l5 2v11l-5-2v-11z"/>
</svg>""",
    "nav_cabinet.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" d="M12 2l8 3.5v6.2C20 17.2 16.6 21 12 22.4 7.4 21 4 17.2 4 11.7V5.5L12 2zm0 4.2L9.8 10.6l-4.8.5 3.6 3.2-1 4.7L12 16.5l4.4 2.5-1-4.7 3.6-3.2-4.8-.5L12 6.2z"/>
</svg>""",
    "nav_country.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" d="M3 19h18v2.5H3V19zm2-8h3.2v6.5H5V11zm5.4-4h3.2v10.5h-3.2V7zm5.4-3H19v13.5h-3.2V4z"/>
</svg>""",
    "nav_workshop.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24">
  <path fill="#FFFFFF" d="M14.7 3.3a5.5 5.5 0 0 0-6.8 6.8L3 15l4 4 4.9-4.9a5.5 5.5 0 0 0 6.8-6.8l-3.1 3.1-2.4-.6-.6-2.4 3.1-3.1z"/>
</svg>""",
}


def generate_solid_stencil_icons() -> None:
    ICONS_DIR.mkdir(parents=True, exist_ok=True)
    for filename, svg_text in SOLID_STENCIL_SVGS.items():
        (ICONS_DIR / filename).write_text(svg_text.strip() + "\n", encoding="utf-8")


FONT_DOWNLOADS: dict[str, str] = {
    "BarlowCondensed-Bold.ttf": "https://raw.githubusercontent.com/google/fonts/main/ofl/barlowcondensed/BarlowCondensed-Bold.ttf",
    "Rajdhani-Bold.ttf": "https://raw.githubusercontent.com/google/fonts/main/ofl/rajdhani/Rajdhani-Bold.ttf",
    "JetBrainsMono-SemiBold.ttf": "https://raw.githubusercontent.com/JetBrains/JetBrainsMono/master/fonts/ttf/JetBrainsMono-SemiBold.ttf",
}


def try_fetch_ofl_fonts() -> None:
    FONTS_DIR.mkdir(parents=True, exist_ok=True)
    for fname, url in FONT_DOWNLOADS.items():
        dest = FONTS_DIR / fname
        if dest.exists() and dest.stat().st_size > 10_000:
            print(f"[fonts] Already cached: {fname} ({dest.stat().st_size} bytes)")
            continue
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "HollowayAssetBuilder/1.0"})
            with urllib.request.urlopen(req, timeout=6.0) as resp:
                data = resp.read()
                if len(data) > 10_000 and data[:4] in (b"\x00\x01\x00\x00", b"OTTO"):
                    dest.write_bytes(data)
                    print(f"[fonts] Downloaded OFL font {fname} ({len(data)} bytes)")
                else:
                    print(f"[fonts] Skipped {fname} (unexpected payload)")
        except Exception as exc:
            print(f"[fonts] Offline/unavailable ({fname}): {exc} -> using Inter FontVariation fallback")


def main() -> None:
    os.makedirs(UI_DIR, exist_ok=True)
    generate_tactical_plates()
    generate_physical_buttons()
    generate_reticle_and_overlays()
    generate_era_click_sfx()
    generate_solid_stencil_icons()
    try_fetch_ofl_fonts()
    print("✓ Generated 3-Era 9-slice Tactical Plates, Physical Buttons, Grain/Vignette/Halo, Click SFX & Solid Stencil Icons!")


if __name__ == "__main__":
    main()
