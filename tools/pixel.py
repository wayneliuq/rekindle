"""Turns the web game's pixel art into smooth, larger pictures."""
import re
import numpy as np
from PIL import Image


def slug(name):
    return re.sub(r"[^a-z0-9]+", "-", name.lower())


def scale2x(a):
    """Doubles pixel art and rounds its corners (the EPX rule)."""
    p = np.pad(a, ((1, 1), (1, 1), (0, 0)), "edge")
    u, d, l, r = p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]
    same = lambda x, y: np.abs(x.astype(int) - y.astype(int)).sum(-1) <= 24
    out = np.repeat(np.repeat(a, 2, 0), 2, 1)
    for j, i, x, y, n1, n2 in ((0, 0, l, u, d, r), (0, 1, u, r, l, d), (1, 0, d, l, r, u), (1, 1, r, d, u, l)):
        m = same(x, y) & ~same(x, n1) & ~same(y, n2)
        out[j::2, i::2][m] = x[m]
    return out


def smooth(im, k):
    a = np.array(im.convert("RGBA"))
    a[a[..., 3] == 0] = 0
    for _ in range(3): a = scale2x(a)
    size = (round(im.width * k), round(im.height * k))
    f = a.astype("f4")
    f[..., :3] *= f[..., 3:] / 255
    f = np.stack([np.array(Image.fromarray(f[..., c]).resize(size, Image.LANCZOS)) for c in range(4)], -1)
    f[..., :3] /= np.maximum(f[..., 3:] / 255, 0.01)
    return Image.fromarray(np.clip(f, 0, 255).astype("u1"))


def strip(atlas, frames, out, path, k, middle=False):
    """Frames of the web game's atlas side by side in one picture, with their line for the manifest."""
    w, h, foot = max(f[2] for f in frames), max(f[3] for f in frames), frames[0][4]
    pic = Image.new("RGBA", (round(w * k) * len(frames), round(h * k)))
    for i, f in enumerate(frames): pic.paste(smooth(atlas.crop((f[0], f[1], f[0] + f[2], f[1] + f[3])), k), (i * round(w * k), 0))
    pic.save(out / path, quality=88)
    return {"file": path, "cols": len(frames), "rows": 1, "frames": len(frames), "ax": w * k / 2, "ay": (h / 2 if middle else foot) * k, "unit": k, "tall": float(foot)}
