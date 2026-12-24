"""Packs the frames of something that mostly stands still, such as a turret that turns: each frame is cut into square tiles, and a tile that
looks the same in many frames is stored once. The game puts a frame together again from its tiles (Art.draw_on)."""
import base64, math, zlib
import numpy as np
from PIL import Image

TILE = 20  # without its rim
FAINT = 110  # a tile that is nowhere more solid than this is a shadow or haze
RIM = 2  # each tile carries a rim of its neighbours, so that no seam shows between two; with it, a tile fills whole 4 x 4 blocks of the texture


def pack(frames: np.ndarray, loose=16, few=4) -> tuple[Image.Image, dict]:
    """frames: (count, height, width, 4), uint8. Two tiles are the same if at most `few` of their pixels differ by more than `loose`."""
    n, h, w, _ = frames.shape
    gh, gw = math.ceil(h / TILE), math.ceil(w / TILE)
    side = TILE + 2 * RIM
    room = np.zeros((n, gh * TILE + 2 * RIM, gw * TILE + 2 * RIM, 4), np.uint8)
    room[:, RIM:RIM + h, RIM:RIM + w] = frames
    room[room[..., 3] == 0] = 0
    kept, light, index = [], [], np.zeros((n, gh, gw), np.uint16)
    for y in range(gh):
        for x in range(gw):
            here = room[:, y * TILE:y * TILE + side, x * TILE:x * TILE + side].astype(np.int16)
            solid = here[..., 3].max((1, 2))
            left = np.flatnonzero(solid > 2)
            faint = len(left) and solid[left].max() < FAINT
            here[..., :3][here[..., 3] < 3] = 0
            while len(left):
                off = (np.abs(here[left] - here[left[len(left) // 2]]).max(-1) > (5 if faint else loose)).sum((1, 2)) <= few
                kept.append(here[left[len(left) // 2]].astype(np.uint8))
                index[left[off], y, x] = len(kept)
                light.append(kept[-1][..., 3].max() >= FAINT)
                left = left[~off]
    # shadows and haze lie together on the sheet: next to a bright tile its colour would bleed into them
    order = np.argsort(light, kind="stable")
    place = np.zeros(len(kept) + 1, np.uint16)
    place[order + 1] = np.arange(1, len(kept) + 1)
    kept, index = [kept[i] for i in order], place[index]
    cols = min(math.ceil(math.sqrt(len(kept))), 4092 // side)
    sheet = np.zeros((-(-math.ceil(len(kept) / cols) * side // 4) * 4, -(-cols * side // 4) * 4, 4), np.uint8)  # texture blocks are 4 wide
    for i, t in enumerate(kept): sheet[i // cols * side:(i // cols + 1) * side, i % cols * side:(i % cols + 1) * side] = t
    raw = index.astype("<u2").tobytes()
    return Image.fromarray(sheet), {"tile": TILE, "rim": RIM, "across": cols, "wide": gw, "high": gh, "count": n, "bytes": len(raw), "index": base64.b64encode(zlib.compress(raw, 9)).decode()}


def cells(im: Image.Image, cols: int, rows: int) -> np.ndarray:
    a = np.asarray(im.convert("RGBA"))
    h, w = a.shape[0] // rows, a.shape[1] // cols
    return a[:h * rows, :w * cols].reshape(rows, h, cols, w, 4).transpose(0, 2, 1, 3, 4).reshape(rows * cols, h, w, 4)
