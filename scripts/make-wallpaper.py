#!/usr/bin/env python3
"""Default wallpaper: own calm backdrop (dark base, two soft glows in accent teal and blue),
the same look as the Android app's backdrop. Gives the glass something to refract.
Light dithering avoids banding. Needs python3-numpy and python3-pil.
Usage: scripts/make-wallpaper.py theme/wallpapers/default.png"""
import sys

import numpy as np
from PIL import Image

W, H = 2560, 1440
BG = np.array([0x0E, 0x0F, 0x12], dtype=np.float64)
GLOWS = [  # centre x, centre y (fraction), radius (fraction of width), colour, strength
    (0.15, 0.25, 0.42, (0x5B, 0xC8, 0xAF), 0.34),
    (0.90, 0.80, 0.38, (0x5B, 0x7B, 0xC8), 0.28),
    (0.55, 1.05, 0.30, (0xD4, 0xB2, 0x7A), 0.06),
]


def main(out):
    y, x = np.mgrid[0:H, 0:W].astype(np.float64)
    img = np.broadcast_to(BG, (H, W, 3)).copy()
    for cx, cy, r, col, a in GLOWS:
        d = np.hypot(x - cx * W, y - cy * H) / (r * W)
        w = a * np.clip(1.0 - d, 0.0, 1.0) ** 2
        img += w[..., None] * (np.array(col, dtype=np.float64) - img)
    rng = np.random.default_rng(7)
    img += rng.uniform(-0.6, 0.6, size=img.shape)          # dither against banding
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).save(out, optimize=True)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "theme/wallpapers/default.png")
