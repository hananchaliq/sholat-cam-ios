#!/usr/bin/env python3
"""
Generates a 1024x1024 opaque RGB PNG AppIcon for SholatCam-iOS
using Nocturne Gold 60-30-10 architectural styling (pure stdlib, zero pip deps).
"""

import math
import struct
import zlib
from pathlib import Path

OUT_PATH = (
    Path(__file__).resolve().parent.parent
    / "SholatCam"
    / "Resources"
    / "Assets.xcassets"
    / "AppIcon.appiconset"
    / "AppIcon-1024.png"
)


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
    # Nocturne Gold 60-30-10 palette
    navy_top = (20.0, 30.0, 50.0)
    navy_bot = (11.0, 16.0, 27.0)
    slate_frame = (34.0, 46.0, 74.0)
    white_body = (244.0, 247.0, 251.0)
    lens_dark = (15.0, 22.0, 38.0)
    brass_gold = (224.0, 176.0, 92.0)
    brass_hi = (242.0, 206.0, 134.0)

    rows: list[bytes] = []
    inv = 1.0 / size

    for y in range(size):
        ny = (y + 0.5) * inv
        cy = ny - 0.5
        row = bytearray(size * 3)
        base_grad = mix(navy_top, navy_bot, ny)

        for x in range(size):
            nx = (x + 0.5) * inv
            cx = nx - 0.5

            # Subtle radial architectural glow behind emblem
            rad = math.hypot(cx, cy + 0.04)
            col = mix(base_grad, slate_frame, (1.0 - smoothstep(0.08, 0.56, rad)) * 0.65)

            # Subtle hairline architectural ring
            ring_d = abs(math.hypot(cx, cy) - 0.405)
            ring_a = (1.0 - smoothstep(0.002, 0.005, ring_d)) * 0.25
            col = mix(col, brass_gold, ring_a)

            # Camera top viewfinder bump
            bump_d = sd_rounded_box(cx, cy + 0.165, 0.115, 0.06, 0.032)
            # Camera main body
            body_d = sd_rounded_box(cx, cy + 0.025, 0.285, 0.20, 0.072)
            cam_d = min(body_d, bump_d)
            cam_a = 1.0 - smoothstep(-0.002, 0.002, cam_d)
            if cam_a > 0.0:
                body_shade = mix(white_body, (224.0, 232.0, 244.0), smoothstep(-0.18, 0.22, cy))
                col = mix(col, body_shade, cam_a)

            # Outer dark lens aperture
            lens_r = math.hypot(cx, cy + 0.025)
            lens_a = 1.0 - smoothstep(0.118, 0.123, lens_r)
            if lens_a > 0.0:
                col = mix(col, lens_dark, lens_a)

            # Warm brass gold crescent inside lens
            outer_c = math.hypot(cx - 0.006, cy + 0.025)
            cut_c = math.hypot(cx - 0.042, cy + 0.006)
            crescent_a = (1.0 - smoothstep(0.070, 0.075, outer_c)) * smoothstep(0.056, 0.061, cut_c)
            if crescent_a > 0.0:
                gold_col = mix(brass_hi, brass_gold, smoothstep(-0.08, 0.08, cy))
                col = mix(col, gold_col, crescent_a)

            # Gold status indicator dot (top-right of camera body)
            dot_r = math.hypot(cx - 0.195, cy + 0.105)
            dot_a = 1.0 - smoothstep(0.023, 0.027, dot_r)
            if dot_a > 0.0:
                col = mix(col, brass_gold, dot_a)

            idx = x * 3
            row[idx] = int(clamp(col[0], 0.0, 255.0))
            row[idx + 1] = int(clamp(col[1], 0.0, 255.0))
            row[idx + 2] = int(clamp(col[2], 0.0, 255.0))

        rows.append(bytes(row))

    write_png_rgb(OUT_PATH, size, size, rows)
    print(f"Generated opaque 1024x1024 RGB AppIcon at {OUT_PATH}")


if __name__ == "__main__":
    main()
