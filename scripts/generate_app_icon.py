#!/usr/bin/env python3
"""
Generates 1024x1024 opaque RGB PNG AppIcon AND AppBrandIcon for SholatCam-iOS
using the signature Camera Noir Gold palette (#000000 / #111115 / #FACC15 / #10B981)
with pure Python stdlib (zero pip deps).
"""

import math
import struct
import zlib
from pathlib import Path

ASSETS_DIR = (
    Path(__file__).resolve().parent.parent
    / "SholatCam"
    / "Resources"
    / "Assets.xcassets"
)
APP_ICON_PATH = ASSETS_DIR / "AppIcon.appiconset" / "AppIcon-1024.png"
BRAND_ICON_PATH = ASSETS_DIR / "AppBrandIcon.imageset" / "AppBrandIcon.png"


def clamp(v: float, lo: float = 0.0, hi: float = 1.0) -> float:
    return lo if v < lo else hi if v > hi else v


def smoothstep(edge0: float, edge1: float, x: float) -> float:
    t = clamp((x - edge0) / (edge1 - edge0))
    return t * t * (3.0 - 2.0 * t)


def mix(a: tuple[float, float, float], b: tuple[float, float, float], t: float):
    t = clamp(t)
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def sd_rounded_box(px: float, py: float, bx: float, by: float, r: float) -> float:
    qx = abs(px) - bx + r
    qy = abs(py) - by + r
    return math.hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0) - r


def write_png_rgb(path: Path, width: int, height: int, rows: list[bytes]) -> None:
    def chunk(tag: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    raw = b"".join(b"\x00" + r for r in rows)
    compressed = zlib.compress(raw, level=9)
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", compressed) + chunk(b"IEND", b"")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(png)


def main() -> None:
    size = 1024
    # Camera Noir Gold palette (matches CameraView #000000 / #111115 / #FACC15 / #10B981)
    obsidian_top = (18.0, 18.0, 23.0)       # #121217
    obsidian_bot = (0.0, 0.0, 0.0)          # #000000 pure OLED black
    carbon_glow = (32.0, 30.0, 24.0)        # warm obsidian carbon halo
    titanium_top = (36.0, 36.0, 44.0)       # camera chassis top
    titanium_bot = (17.0, 17.0, 22.0)       # camera chassis bottom
    rim_spec = (255.0, 246.0, 214.0)        # specular hairline highlight
    lens_void = (6.0, 6.0, 9.0)             # deep optical lens glass
    lens_ring = (48.0, 48.0, 56.0)          # machined aperture barrel
    solar_gold = (250.0, 204.0, 21.0)       # #FACC15 camera accent
    solar_hi = (254.0, 240.0, 138.0)        # #FEF08A warm highlight
    emerald_live = (16.0, 185.0, 129.0)     # #10B981 live GPS/sync indicator

    rows: list[bytes] = []
    inv = 1.0 / size

    for y in range(size):
        ny = (y + 0.5) * inv
        cy = ny - 0.5
        row = bytearray(size * 3)
        base_grad = mix(obsidian_top, obsidian_bot, smoothstep(0.0, 1.0, ny))

        for x in range(size):
            nx = (x + 0.5) * inv
            cx = nx - 0.5

            # Warm solar-gold subtle ambient glow behind camera body
            rad = math.hypot(cx, cy + 0.02)
            col = mix(base_grad, carbon_glow, (1.0 - smoothstep(0.06, 0.58, rad)) * 0.85)
            gold_aura = (1.0 - smoothstep(0.08, 0.46, rad)) * 0.14
            col = mix(col, solar_gold, gold_aura)

            # Outer precision viewfinder ring (subtle solar gold hairline)
            outer_ring_d = abs(math.hypot(cx, cy) - 0.415)
            outer_ring_a = (1.0 - smoothstep(0.0018, 0.0042, outer_ring_d)) * 0.34
            col = mix(col, solar_gold, outer_ring_a)

            # Four subtle camera corner reticle brackets inside outer ring
            ret_r = math.hypot(cx, cy)
            if 0.36 < ret_r < 0.405:
                ang = abs(math.atan2(abs(cy), abs(cx)) - math.pi * 0.25)
                if ang < 0.12:
                    tick_d = abs(ret_r - 0.388)
                    tick_a = (1.0 - smoothstep(0.002, 0.005, tick_d)) * 0.28
                    col = mix(col, rim_spec, tick_a)

            # Camera viewfinder hump + main rounded chassis
            bump_d = sd_rounded_box(cx, cy + 0.165, 0.118, 0.062, 0.034)
            body_d = sd_rounded_box(cx, cy + 0.022, 0.292, 0.205, 0.076)
            cam_d = min(body_d, bump_d)
            cam_a = 1.0 - smoothstep(-0.002, 0.002, cam_d)
            if cam_a > 0.0:
                body_shade = mix(titanium_top, titanium_bot, smoothstep(-0.20, 0.22, cy))
                col = mix(col, body_shade, cam_a)
                # Specular 152deg rim highlight on chassis edge
                rim_a = (1.0 - smoothstep(0.0, 0.008, abs(cam_d))) * (0.42 if (cx + cy) < 0.05 else 0.14)
                col = mix(col, rim_spec, rim_a * cam_a)

            # Outer machined aperture ring
            lens_r = math.hypot(cx, cy + 0.022)
            barrel_a = 1.0 - smoothstep(0.142, 0.147, lens_r)
            if barrel_a > 0.0:
                col = mix(col, lens_ring, barrel_a)
                # Thin solar-gold optical bezel ring
                bezel_d = abs(lens_r - 0.138)
                bezel_a = (1.0 - smoothstep(0.002, 0.005, bezel_d)) * 0.72
                col = mix(col, solar_gold, bezel_a)

            # Inner deep obsidian lens glass
            glass_a = 1.0 - smoothstep(0.122, 0.127, lens_r)
            if glass_a > 0.0:
                lens_grad = mix((16.0, 16.0, 22.0), lens_void, smoothstep(-0.10, 0.12, cy + 0.022))
                col = mix(col, lens_grad, glass_a)
                # Subtle glass lens reflection arc top-left
                refl_r = math.hypot(cx + 0.036, cy + 0.058)
                refl_a = (1.0 - smoothstep(0.015, 0.045, refl_r)) * 0.14
                col = mix(col, rim_spec, refl_a * glass_a)

            # Signature Solar Gold (#FACC15) Crescent inside lens
            outer_c = math.hypot(cx - 0.008, cy + 0.022)
            cut_c = math.hypot(cx - 0.046, cy + 0.002)
            crescent_a = (1.0 - smoothstep(0.072, 0.077, outer_c)) * smoothstep(0.056, 0.061, cut_c)
            if crescent_a > 0.0:
                gold_col = mix(solar_hi, solar_gold, smoothstep(-0.08, 0.08, cy + 0.022))
                col = mix(col, gold_col, crescent_a)

            # Tiny star glint beside crescent
            star_d = math.hypot(cx - 0.042, cy + 0.045)
            star_a = 1.0 - smoothstep(0.009, 0.013, star_d)
            if star_a > 0.0:
                col = mix(col, solar_hi, star_a)

            # Solar Gold / Emerald live status dot (top-right of camera body)
            dot_r = math.hypot(cx - 0.200, cy + 0.106)
            dot_glow = (1.0 - smoothstep(0.022, 0.058, dot_r)) * 0.35
            col = mix(col, solar_gold, dot_glow)
            dot_a = 1.0 - smoothstep(0.022, 0.026, dot_r)
            if dot_a > 0.0:
                col = mix(col, solar_gold, dot_a)

            # Tiny emerald live GPS pill dot on top-left of camera body
            gps_r = math.hypot(cx + 0.200, cy + 0.106)
            gps_a = 1.0 - smoothstep(0.013, 0.017, gps_r)
            if gps_a > 0.0:
                col = mix(col, emerald_live, gps_a)

            idx = x * 3
            row[idx] = int(clamp(col[0], 0.0, 255.0))
            row[idx + 1] = int(clamp(col[1], 0.0, 255.0))
            row[idx + 2] = int(clamp(col[2], 0.0, 255.0))

        rows.append(bytes(row))

    write_png_rgb(APP_ICON_PATH, size, size, rows)
    write_png_rgb(BRAND_ICON_PATH, size, size, rows)
    print(f"Generated Camera Noir Gold 1024x1024 RGB icons at {APP_ICON_PATH} and {BRAND_ICON_PATH}")


if __name__ == "__main__":
    main()
