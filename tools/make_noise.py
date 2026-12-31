#!/usr/bin/env python3
"""Draws the noise that moves the sea of the first map (game/play/sea.gdshader), so that the phone looks it up and doesn't work it out for
every point of the screen, sixty times a second:  python3 tools/make_noise.py
Red: one random number for each point of a grid. Green: four sizes of soft noise on top of each other. Both repeat without a seam."""
import pathlib
import numpy as np
from PIL import Image

N = 512
OUT = pathlib.Path(__file__).parent.parent / "game/art/realm1/noise.png"


def soft(grid):
    """A square of random numbers, blended smoothly up to N points."""
    many = len(grid)
    at = np.arange(N) * many / N
    i = at.astype(int)
    f = (at - i) ** 2 * (3 - 2 * (at - i))
    j = (i + 1) % many
    rows = grid[i] * (1 - f)[:, None] + grid[j] * f[:, None]
    return rows[:, i] * (1 - f) + rows[:, j] * f


dice = np.random.default_rng(7)
layers = sum(0.5 ** (k + 1) * soft(dice.random((32 << k, 32 << k))) for k in range(4))
picture = np.zeros((N, N, 3), np.uint8)
picture[..., 0] = dice.integers(0, 256, (N, N))
picture[..., 1] = np.round(layers * 255)
Image.fromarray(picture).save(OUT, optimize=True)
print(OUT, OUT.stat().st_size)
