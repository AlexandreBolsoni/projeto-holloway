#!/usr/bin/env python3
"""
4K Offline Cartographic Map Texture Generator & Maritime Route Validator for Projeto Holloway.
Generates:
  - world_base.png    (4096x2048 4K ocean + multi-band bathymetry + nautical graticule + continental relief)
  - world_borders.png (4096x2048 4K crisp anti-aliased coastlines & international borders in RGBA)
  - world_id_map.png  (2048x1024 exact zero-AA RGB Color-ID for O(1) pixel picking & GPU bloc coloring)
  - map_anchors.json  (logical 2048x1024 anchors + mathematically ocean-verified sea_routes)
"""

import json
import math
import os
import struct
import urllib.request
import zlib

BASE_W = 4096
BASE_H = 2048

ID_W = 2048
ID_H = 1024

LAT_MAX = 83.0
LAT_MIN = -60.0

GEOJSON_50M_URL = (
    "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/"
    "master/geojson/ne_50m_admin_0_countries.geojson"
)
GEOJSON_110M_URL = (
    "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/"
    "master/geojson/ne_110m_admin_0_countries.geojson"
)

PLAYABLE_ORDER = ["bra", "deu", "ussr", "usa", "gbr", "che", "bol", "irn"]
PLAYABLE_INDEX = {cid: idx + 1 for idx, cid in enumerate(PLAYABLE_ORDER)}

USSR_CODES = {
    "RUS", "UKR", "BLR", "KAZ", "UZB", "TKM", "KGZ", "TJK",
    "GEO", "ARM", "AZE", "MDA", "EST", "LVA", "LTU"
}

ISO_TO_PLAYABLE = {
    "BRA": "bra",
    "DEU": "deu",
    "USA": "usa",
    "US1": "usa",
    "GBR": "gbr",
    "GB1": "gbr",
    "CHE": "che",
    "BOL": "bol",
    "IRN": "irn",
}
for _code in USSR_CODES:
    ISO_TO_PLAYABLE[_code] = "ussr"


def lonlat_to_xy(lon: float, lat: float, w: int, h: int) -> tuple[float, float]:
    clamped_lat = max(LAT_MIN, min(LAT_MAX, lat))
    x = ((lon + 180.0) / 360.0) * (w - 1)
    y = ((LAT_MAX - clamped_lat) / (LAT_MAX - LAT_MIN)) * (h - 1)
    return x, y


def write_png_rgb(path: str, width: int, height: int, rgb_bytes: bytearray) -> None:
    stride = width * 3
    raw = bytearray((stride + 1) * height)
    pos = 0
    src = 0
    for _ in range(height):
        raw[pos] = 0
        pos += 1
        raw[pos : pos + stride] = rgb_bytes[src : src + stride]
        pos += stride
        src += stride
    _write_png_chunks(path, width, height, 2, bytes(raw))


def write_png_rgba(path: str, width: int, height: int, rgba_bytes: bytearray) -> None:
    stride = width * 4
    raw = bytearray((stride + 1) * height)
    pos = 0
    src = 0
    for _ in range(height):
        raw[pos] = 0
        pos += 1
        raw[pos : pos + stride] = rgba_bytes[src : src + stride]
        pos += stride
        src += stride
    _write_png_chunks(path, width, height, 6, bytes(raw))


def _write_png_chunks(path: str, width: int, height: int, color_type: int, raw_data: bytes) -> None:
    def chunk(tag: bytes, data: bytes) -> bytes:
        return (
            struct.pack("!I", len(data))
            + tag
            + data
            + struct.pack("!I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    ihdr = struct.pack("!IIBBBBB", width, height, 8, color_type, 0, 0, 0)
    compressed = zlib.compress(raw_data, level=6)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", compressed) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def extract_polygons(geometry: dict, w: int, h: int) -> list[list[list[tuple[float, float]]]]:
    gtype = geometry.get("type", "")
    coords = geometry.get("coordinates", [])
    polys = []
    if gtype == "Polygon":
        polys.append([[lonlat_to_xy(pt[0], pt[1], w, h) for pt in ring] for ring in coords])
    elif gtype == "MultiPolygon":
        for poly in coords:
            polys.append([[lonlat_to_xy(pt[0], pt[1], w, h) for pt in ring] for ring in poly])
    return polys


def polygon_signed_area_and_centroid(ring: list[tuple[float, float]]) -> tuple[float, float, float]:
    n = len(ring)
    if n < 3:
        return 0.0, 0.0, 0.0
    area2 = 0.0
    cx = 0.0
    cy = 0.0
    for i in range(n):
        x0, y0 = ring[i]
        x1, y1 = ring[(i + 1) % n]
        cross = x0 * y1 - x1 * y0
        area2 += cross
        cx += (x0 + x1) * cross
        cy += (y0 + y1) * cross
    if abs(area2) < 1e-5:
        avg_x = sum(p[0] for p in ring) / n
        avg_y = sum(p[1] for p in ring) / n
        return 0.0, avg_x, avg_y
    cx /= (3.0 * area2)
    cy /= (3.0 * area2)
    return abs(area2 * 0.5), cx, cy


def fill_polygon_scanline_fast(
    rings: list[list[tuple[float, float]]],
    w: int,
    h: int,
    owner_grid: bytearray,
    owner_tag: int,
    rgb_buf: bytearray | None = None,
    color_rgb: tuple[int, int, int] = (0, 0, 0),
) -> None:
    if not rings or not rings[0]:
        return
    min_y = h - 1
    max_y = 0
    edges = []
    for ring in rings:
        m = len(ring)
        for i in range(m):
            x0, y0 = ring[i]
            x1, y1 = ring[(i + 1) % m]
            if y0 == y1:
                continue
            if y0 > y1:
                x0, y0, x1, y1 = x1, y1, x0, y0
            iy0 = max(0, int(math.ceil(y0 - 0.5)))
            iy1 = min(h - 1, int(math.floor(y1 - 0.5)))
            if iy0 <= iy1:
                if iy0 < min_y:
                    min_y = iy0
                if iy1 > max_y:
                    max_y = iy1
                inv_slope = (x1 - x0) / (y1 - y0)
                edges.append((iy0, iy1, x0, y0, inv_slope))

    if not edges or min_y > max_y:
        return

    tag_byte = bytes((owner_tag,))
    rgb_pat = bytes(color_rgb)
    for y in range(min_y, max_y + 1):
        sample_y = y + 0.5
        xs = [x0 + (sample_y - y0) * inv_slope for iy0, iy1, x0, y0, inv_slope in edges if iy0 <= y <= iy1]
        if len(xs) < 2:
            continue
        xs.sort()
        row_off = y * w
        for k in range(0, len(xs) - 1, 2):
            ix0 = max(0, int(math.ceil(xs[k] - 0.5)))
            ix1 = min(w - 1, int(math.floor(xs[k + 1] - 0.5)))
            span = ix1 - ix0 + 1
            if span <= 0:
                continue
            owner_grid[row_off + ix0 : row_off + ix1 + 1] = tag_byte * span
            if rgb_buf is not None:
                rgb_buf[(row_off + ix0) * 3 : (row_off + ix1 + 1) * 3] = rgb_pat * span


def load_geojson_best_available(script_dir: str) -> dict:
    cache_50m = os.path.join(script_dir, "ne_50m_admin_0_countries.geojson")
    cache_110m = os.path.join(script_dir, "ne_110m_admin_0_countries.geojson")

    if not os.path.exists(cache_50m):
        try:
            print(f"Downloading Natural Earth 1:50m GeoJSON for 4K crispness -> {cache_50m}")
            req = urllib.request.Request(GEOJSON_50M_URL, headers={"User-Agent": "ProjetoHolloway-MapGen/2.0"})
            with urllib.request.urlopen(req, timeout=20) as resp:
                data = resp.read()
            with open(cache_50m, "wb") as f:
                f.write(data)
        except Exception as exc:
            print(f"1:50m download unavailable ({exc}); falling back to cached 1:110m.")

    chosen = cache_50m if os.path.exists(cache_50m) else cache_110m
    if not os.path.exists(chosen):
        req = urllib.request.Request(GEOJSON_110M_URL, headers={"User-Agent": "ProjetoHolloway-MapGen/2.0"})
        with urllib.request.urlopen(req, timeout=20) as resp:
            data = resp.read()
        with open(cache_110m, "wb") as f:
            f.write(data)
        chosen = cache_110m

    print(f"Using GeoJSON source: {os.path.basename(chosen)}")
    with open(chosen, "r", encoding="utf-8") as f:
        return json.load(f)


def validate_coastal_routes_on_ocean(
    countries_data: list[dict],
    id_owner_grid: bytearray,
) -> dict[str, list[list[dict[str, float]]]]:
    """
    Mathematically verifies that 100% of waypoints AND 100% of interpolated 0.5-px samples
    along every segment of coast_patrol_routes fall strictly on ocean pixels (owner == 0)
    with coastal clearance in world_id_map.png.
    """
    validated_routes: dict[str, list[list[dict[str, float]]]] = {}
    by_id = {str(c["id"]): c for c in countries_data}

    assert len(by_id["bra"].get("coast_patrol_routes", [])) == 1, "Brasil must have 1 coastal route"
    assert len(by_id["usa"].get("coast_patrol_routes", [])) == 2, "USA must have 2 coastal routes (Atlantic + Pacific)"
    assert len(by_id["che"].get("coast_patrol_routes", [])) == 0, "Switzerland must have 0 coastal routes"
    assert len(by_id["bol"].get("coast_patrol_routes", [])) == 0, "Bolivia must have 0 coastal routes"

    for cid in PLAYABLE_ORDER:
        c = by_id[cid]
        raw_routes = c.get("coast_patrol_routes", [])
        country_routes: list[list[dict[str, float]]] = []

        for r_idx, route in enumerate(raw_routes):
            assert len(route) >= 2, f"Route {r_idx} of {cid} must have >= 2 waypoints"
            px_route: list[dict[str, float]] = []
            pts_xy: list[tuple[float, float]] = []

            for w_idx, wp in enumerate(route):
                lon = float(wp["lon"])
                lat = float(wp["lat"])
                wx, wy = lonlat_to_xy(lon, lat, ID_W, ID_H)
                ix, iy = int(round(wx)), int(round(wy))
                # Check 2px clearance radius around waypoint so 3D ship hull never clips shoreline
                for dy in range(-2, 3):
                    for dx in range(-2, 3):
                        nx = max(0, min(ID_W - 1, ix + dx))
                        ny = max(0, min(ID_H - 1, iy + dy))
                        own = id_owner_grid[ny * ID_W + nx]
                        assert own == 0, (
                            f"LAND COLLISION on waypoint {w_idx} of {cid}[route {r_idx}] "
                            f"lon={lon}, lat={lat} -> px=({nx},{ny}) owner={own}"
                        )
                pts_xy.append((wx, wy))
                px_route.append({"x": round(wx, 1), "y": round(wy, 1), "lon": lon, "lat": lat})

            # Validate every 0.5-pixel step along each segment P[i] -> P[i+1]
            for seg_i in range(len(pts_xy) - 1):
                x0, y0 = pts_xy[seg_i]
                x1, y1 = pts_xy[seg_i + 1]
                dist = math.hypot(x1 - x0, y1 - y0)
                steps = max(4, int(math.ceil(dist * 2.0)))
                for s in range(steps + 1):
                    t = s / steps
                    sx = int(round(x0 + (x1 - x0) * t))
                    sy = int(round(y0 + (y1 - y0) * t))
                    for oy in (-1, 0, 1):
                        for ox in (-1, 0, 1):
                            nx = max(0, min(ID_W - 1, sx + ox))
                            ny = max(0, min(ID_H - 1, sy + oy))
                            own = id_owner_grid[ny * ID_W + nx]
                            assert own == 0, (
                                f"LAND COLLISION on segment {seg_i}->{seg_i+1} of {cid}[route {r_idx}] "
                                f"at t={t:.2f} px=({nx},{ny}) owner={own}"
                            )

            country_routes.append(px_route)
        validated_routes[cid] = country_routes

    return validated_routes


def main() -> None:
    script_dir = os.path.dirname(os.path.abspath(__file__))
    project_root = os.path.dirname(script_dir)
    out_dir = os.path.join(project_root, "assets", "map")
    countries_json_path = os.path.join(project_root, "data", "countries.json")
    os.makedirs(out_dir, exist_ok=True)

    geo = load_geojson_best_available(script_dir)
    features = geo.get("features", [])
    print(f"Loaded {len(features)} country features.")

    with open(countries_json_path, "r", encoding="utf-8") as f:
        countries_data = json.load(f)

    # 1. Rasterize ID map (2048x1024, lossless zero-AA) AND 4K Owner Grid (4096x2048)
    id_buf = bytearray(ID_W * ID_H * 3)
    id_owner_grid = bytearray(ID_W * ID_H)       # 0 = ocean, 1..8 = playable, 100..254 = neutral

    base_owner_grid = bytearray(BASE_W * BASE_H) # 0 = ocean, 1..8 = playable, 100..254 = neutral
    playable_largest_poly: dict[str, tuple[float, float, float]] = {}

    neutral_seq = 100
    for feat in features:
        props = feat.get("properties", {})
        adm0 = str(props.get("ADM0_A3", props.get("ISO_A3", ""))).upper()
        iso = str(props.get("ISO_A3", adm0)).upper()
        name = str(props.get("NAME", ""))
        if adm0 == "ATA" or name == "Antarctica":
            continue

        playable_id = ISO_TO_PLAYABLE.get(adm0) or ISO_TO_PLAYABLE.get(iso)
        if playable_id:
            p_idx = PLAYABLE_INDEX[playable_id]
            color_id = (p_idx * 28, 180, 0)
            owner_tag = p_idx
        else:
            owner_tag = 100 + (neutral_seq % 150)
            shade = 28 + (neutral_seq * 7) % 22
            color_id = (20, shade, 40)
            neutral_seq += 1

        # Fill 2048x1024 Color-ID map
        polys_id = extract_polygons(feat.get("geometry", {}), ID_W, ID_H)
        for rings in polys_id:
            fill_polygon_scanline_fast(rings, ID_W, ID_H, id_owner_grid, owner_tag, id_buf, color_id)
            if playable_id and rings:
                area, cx, cy = polygon_signed_area_and_centroid(rings[0])
                prev_area = playable_largest_poly.get(playable_id, (-1.0, 0.0, 0.0))[0]
                if playable_id == "usa":
                    if cx > ID_W * 0.16 and area > prev_area:
                        playable_largest_poly[playable_id] = (area, cx, cy)
                elif area > prev_area:
                    playable_largest_poly[playable_id] = (area, cx, cy)

        # Fill 4096x2048 4K landmass grid
        polys_4k = extract_polygons(feat.get("geometry", {}), BASE_W, BASE_H)
        for rings4k in polys_4k:
            fill_polygon_scanline_fast(rings4k, BASE_W, BASE_H, base_owner_grid, owner_tag, None)

    # Ensure compact Switzerland (che) has a clean touch cluster in id_owner_grid
    if "che" in playable_largest_poly:
        _, che_x, che_y = playable_largest_poly["che"]
    else:
        che_x, che_y = lonlat_to_xy(8.23, 46.82, ID_W, ID_H)
        playable_largest_poly["che"] = (25.0, che_x, che_y)
    che_idx = PLAYABLE_INDEX["che"]
    icx, icy = int(round(che_x)), int(round(che_y))
    for dy in range(-4, 5):
        for dx in range(-6, 7):
            if (dx * dx) / 36.0 + (dy * dy) / 16.0 <= 1.0:
                px, py = icx + dx, icy + dy
                if 0 <= px < ID_W and 0 <= py < ID_H:
                    gi = py * ID_W + px
                    id_owner_grid[gi] = che_idx
                    p = gi * 3
                    id_buf[p], id_buf[p + 1], id_buf[p + 2] = che_idx * 28, 180, 0

    # 2. Mathematically validate ALL coastal patrol routes on world_id_map.png BEFORE rendering 4K maps
    validated_routes = validate_coastal_routes_on_ocean(countries_data, id_owner_grid)
    print("OCEAN ROUTE VALIDATION PASSED: 100% of waypoints and segments are strictly in open ocean!")

    # 3. Build 4K world_base.png (4096x2048) & world_borders.png (4096x2048)
    print("Rendering 4K world_base.png and world_borders.png (4096x2048)...")
    base_buf = bytearray(BASE_W * BASE_H * 3)
    borders_buf = bytearray(BASE_W * BASE_H * 4)

    grid_xs = {int(round(((lon + 180.0) / 360.0) * (BASE_W - 1))) for lon in range(-165, 180, 15)}
    grid_ys = {int(round(((LAT_MAX - lat) / (LAT_MAX - LAT_MIN)) * (BASE_H - 1))) for lat in range(-45, 76, 15)}
    shelf_color = bytes((25, 40, 56))
    mid_shelf_color = bytes((21, 33, 46))
    grid_color = bytes((26, 39, 53))

    # Fast pass 1: Fill ocean background + latitude gradient + graticule + land spans
    coast_pixels: list[tuple[int, int]] = []
    border_pixels: list[tuple[int, int]] = []

    for y in range(BASE_H):
        row_off = y * BASE_W
        lat_grad = abs((y / BASE_H) - 0.48)
        ocean_r = max(14, int(19 - lat_grad * 4))
        ocean_g = max(21, int(28 - lat_grad * 5))
        ocean_b = max(31, int(38 - lat_grad * 5))

        if y in grid_ys:
            base_buf[row_off * 3 : (row_off + BASE_W) * 3] = grid_color * BASE_W
        else:
            base_buf[row_off * 3 : (row_off + BASE_W) * 3] = bytes((ocean_r, ocean_g, ocean_b)) * BASE_W
            for gx in grid_xs:
                gp = (row_off + gx) * 3
                base_buf[gp : gp + 3] = grid_color

        # Scan row for land runs using fast slice search
        row_slice = base_owner_grid[row_off : row_off + BASE_W]
        if any(row_slice):
            prev_up = (y - 1) * BASE_W if y > 0 else row_off
            next_dn = (y + 1) * BASE_W if y + 1 < BASE_H else row_off
            for x in range(BASE_W):
                own = row_slice[x]
                if own == 0:
                    continue
                gi = row_off + x
                l_own = row_slice[x - 1] if x > 0 else own
                r_own = row_slice[x + 1] if x + 1 < BASE_W else own
                t_own = base_owner_grid[prev_up + x]
                b_own = base_owner_grid[next_dn + x]

                is_coast = (l_own == 0 or r_own == 0 or t_own == 0 or b_own == 0)
                if is_coast:
                    coast_pixels.append((x, y))
                elif r_own != own or b_own != own:
                    border_pixels.append((x, y))

                tl_diff = (l_own != own or t_own != own)
                br_diff = (r_own != own or b_own != own)
                var_shift = (own * 5) % 9 - 4 if own >= 100 else 2
                bevel = 8 if tl_diff else (-6 if br_diff else 0)
                p = gi * 3
                base_buf[p] = max(0, min(255, 31 + var_shift + bevel))
                base_buf[p + 1] = max(0, min(255, 43 + var_shift + bevel))
                base_buf[p + 2] = max(0, min(255, 58 + var_shift + bevel))

    # Fast pass 2: Paint multi-band 4K continental shelf bathymetry & crisp anti-aliased coastlines
    for cx, cy in coast_pixels:
        for oy in (-7, -4, 0, 4, 7):
            ny = cy + oy
            if not (0 <= ny < BASE_H):
                continue
            r_off = ny * BASE_W
            for ox in (-7, -4, 0, 4, 7):
                nx = cx + ox
                if 0 <= nx < BASE_W and base_owner_grid[r_off + nx] == 0:
                    p = (r_off + nx) * 3
                    base_buf[p : p + 3] = mid_shelf_color

    for cx, cy in coast_pixels:
        for oy in (-3, -2, -1, 0, 1, 2, 3):
            ny = cy + oy
            if not (0 <= ny < BASE_H):
                continue
            r_off = ny * BASE_W
            for ox in (-3, -2, -1, 0, 1, 2, 3):
                nx = cx + ox
                if 0 <= nx < BASE_W and base_owner_grid[r_off + nx] == 0:
                    p = (r_off + nx) * 3
                    base_buf[p : p + 3] = shelf_color

        # Crisp 4K anti-aliased coastline in world_borders.png
        cp = (cy * BASE_W + cx) * 4
        borders_buf[cp : cp + 4] = bytes((224, 234, 244, 230))
        for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            nx, ny = cx + ox, cy + oy
            if 0 <= nx < BASE_W and 0 <= ny < BASE_H:
                np = (ny * BASE_W + nx) * 4
                if borders_buf[np + 3] < 135:
                    borders_buf[np : np + 4] = bytes((210, 224, 238, 135))

    # Crisp 4K international land borders
    for bx, by in border_pixels:
        bp = (by * BASE_W + bx) * 4
        if borders_buf[bp + 3] < 185:
            borders_buf[bp : bp + 4] = bytes((184, 200, 216, 185))
        for ox, oy in ((1, 0), (0, 1)):
            nx, ny = bx + ox, by + oy
            if 0 <= nx < BASE_W and 0 <= ny < BASE_H:
                np = (ny * BASE_W + nx) * 4
                if borders_buf[np + 3] < 95:
                    borders_buf[np : np + 4] = bytes((180, 196, 212, 95))

    # 4. Build logical anchors JSON (2048x1024 space)
    preferred_lonlat = {
        "bra": (-51.5, -12.5),
        "deu": (10.4, 51.2),
        "ussr": (52.0, 58.0),
        "usa": (-98.5, 39.5),
        "gbr": (-1.8, 53.2),
        "che": (8.23, 46.82),
        "bol": (-64.8, -16.8),
        "irn": (53.8, 32.5),
    }

    anchors = {}
    for cid in PLAYABLE_ORDER:
        expected_idx = PLAYABLE_INDEX[cid]
        lon, lat = preferred_lonlat[cid]
        ax, ay = lonlat_to_xy(lon, lat, ID_W, ID_H)
        px, py = int(round(ax)), int(round(ay))

        if id_owner_grid[py * ID_W + px] != expected_idx:
            _, cx, cy = playable_largest_poly[cid]
            px, py = int(round(cx)), int(round(cy))
            if id_owner_grid[py * ID_W + px] != expected_idx:
                found = False
                for rad in range(1, 45):
                    for dy in range(-rad, rad + 1):
                        for dx in range(-rad, rad + 1):
                            nx, ny = px + dx, py + dy
                            if 0 <= nx < ID_W and 0 <= ny < ID_H and id_owner_grid[ny * ID_W + nx] == expected_idx:
                                px, py = nx, ny
                                found = True
                                break
                        if found:
                            break
                    if found:
                        break

        p = (py * ID_W + px) * 3
        rgb = (id_buf[p], id_buf[p + 1], id_buf[p + 2])
        assert rgb == (expected_idx * 28, 180, 0), f"ID mismatch for {cid}: got {rgb}"

        c_routes = validated_routes[cid]
        anchors[cid] = {
            "index": expected_idx,
            "color_r": expected_idx * 28,
            "pixel": {"x": px, "y": py},
            "uv": {"x": round(px / ID_W, 5), "y": round(py / ID_H, 5)},
            "sea_routes": c_routes,
            "sea_waypoints": c_routes[0] if c_routes else [],
        }

    base_path = os.path.join(out_dir, "world_base.png")
    id_path = os.path.join(out_dir, "world_id_map.png")
    borders_path = os.path.join(out_dir, "world_borders.png")
    anchors_path = os.path.join(out_dir, "map_anchors.json")

    write_png_rgb(base_path, BASE_W, BASE_H, base_buf)
    write_png_rgb(id_path, ID_W, ID_H, id_buf)
    write_png_rgba(borders_path, BASE_W, BASE_H, borders_buf)
    with open(anchors_path, "w", encoding="utf-8") as f:
        json.dump(
            {
                "width": ID_W,
                "height": ID_H,
                "render_width": BASE_W,
                "render_height": BASE_H,
                "countries": anchors,
            },
            f,
            indent=2,
        )

    print("SUCCESS: Generated 4K cartographic textures & ocean-validated routes:")
    for fp in (base_path, id_path, borders_path, anchors_path):
        print(f"  - {os.path.basename(fp)} ({os.path.getsize(fp)} bytes)")


if __name__ == "__main__":
    main()
