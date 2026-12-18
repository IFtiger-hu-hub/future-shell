#!/usr/bin/env python3
import colorsys
import os
import sys
from PIL import Image


def extract_seed(path: str) -> str:
    if not path or not os.path.isfile(path):
        return "#1A73E8"
    img = Image.open(path).convert("RGB")
    img.thumbnail((96, 96))
    pixels = img.get_flattened_data() if hasattr(img, "get_flattened_data") else img.getdata()

    buckets = {}
    for r, g, b in pixels:
        h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
        if s < 0.16 or v < 0.14 or v > 0.96:
            continue
        key = int(h * 36) % 36
        # Prefer rich mid-tone Material You hues
        score = (s ** 1.15) * (1.0 - abs(v - 0.58) * 0.9)
        buckets.setdefault(key, []).append((score, r, g, b))

    if not buckets:
        return "#1A73E8"

    best_bucket = max(buckets.values(), key=lambda arr: sum(item[0] for item in arr))
    total_w = sum(item[0] for item in best_bucket) or 1.0
    avg_r = sum(item[0] * item[1] for item in best_bucket) / total_w
    avg_g = sum(item[0] * item[2] for item in best_bucket) / total_w
    avg_b = sum(item[0] * item[3] for item in best_bucket) / total_w

    # Boost saturation slightly so pastel/winter scenes still yield an expressive Material You seed
    h, s, v = colorsys.rgb_to_hsv(avg_r / 255.0, avg_g / 255.0, avg_b / 255.0)
    s = max(0.38, min(0.85, s * 1.25))
    v = max(0.45, min(0.82, v))
    rr, gg, bb = colorsys.hsv_to_rgb(h, s, v)
    return f"#{int(round(rr * 255)):02X}{int(round(gg * 255)):02X}{int(round(bb * 255)):02X}"


if __name__ == "__main__":
    target = sys.argv[1] if len(sys.argv) > 1 else ""
    print(extract_seed(target))
