# /// script
# requires-python = ">=3.11"
# dependencies = ["numpy", "pillow"]
# ///
"""ころがれ雪だま の絵を sprites/ の .aseprite にする。

- 小物: claude-pxl の書き出し（art_src/out/sprites/*.png・anims/*.png と .json）を .aseprite に
- 背景: 空・遠い山・近い丘を、ここで手続きで描いて .aseprite に（色は共通パレット、ディザなし）
- .import も書く（動かない物は Aseprite Wizard の静止画、子どもは SpriteFrames）

使い方: uv run 261129-snowball-down/tools/px_to_aseprite.py [--only 名前,...]
**走らせると、Aseprite での直しは上書きされる。** 名前を挙げた物だけ作り直すときは --only。
"""
from __future__ import annotations

import argparse
import json
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
PROJ = HERE.parent
REPO = PROJ.parent
sys.path.insert(0, str(REPO / "tools"))
from frames_out import write_aseprite  # noqa: E402

OUT = PROJ / "art_src" / "out"
SPR = PROJ / "sprites"

STATIC_IMPORT = """[remap]

importer="aseprite_wizard.plugin.static-texture"
type="PortableCompressedTexture2D"

[params]

layer/exclude_layers_pattern=""
layer/only_visible_layers=false
layer/split_layers=false
first_frame_only=true
sheet/sheet_type="packed"
sheet/sheet_columns=12
sheet/scale=1
"""

FRAMES_IMPORT = """[remap]

importer="aseprite_wizard.plugin.spriteframes"
type="SpriteFrames"

[params]

layers/exclude_pattern=""
layers/only_visible=false
animation/default_name="default"
animation/round_fps=false
"""

# 小物 → sprites/ の下のフォルダ
PROPS = {
    "fence": "props", "rock": "props", "pine_small": "props", "pine_big": "props", "snowman": "props",
    "drift": "props", "log_bridge": "props", "goal_flag": "props", "house_a": "village", "house_b": "village",
    "coal": "items", "carrot": "items", "bucket": "items",
}
ANIMS = {"kid_blue": "village", "kid_green": "village"}


def hexc(h: str) -> tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


def save(frames: list[np.ndarray], rel: str, ticks: list[int], loop: bool, static: bool) -> None:
    path = SPR / f"{rel}.aseprite"
    write_aseprite(frames, path, path.stem, ticks, loop)
    imp = path.with_suffix(".aseprite.import")
    if not imp.exists():  # 取り込みの設定は、すでにあれば触らない（エディタが書き足すため）
        imp.write_text(STATIC_IMPORT if static else FRAMES_IMPORT, encoding="utf-8", newline="\n")
    print("  ", path.relative_to(PROJ))


def prop(name: str) -> None:
    im = np.array(Image.open(OUT / "sprites" / f"{name}.png").convert("RGBA"))
    save([im], f"{PROPS[name]}/{name}", [6], True, True)


def anim(name: str) -> None:
    strip = np.array(Image.open(OUT / "anims" / f"{name}.png").convert("RGBA"))
    meta = json.loads((OUT / "anims" / f"{name}.json").read_text(encoding="utf-8"))
    frames, ticks = [], []
    for fr in meta["frames"].values():
        r = fr["frame"]
        frames.append(strip[r["y"]:r["y"] + r["h"], r["x"]:r["x"] + r["w"]].copy())
        ticks.append(max(1, round(fr["duration"] * 60 / 1000)))
    save(frames, f"{ANIMS[name]}/{name}", ticks, True, False)


# --- 背景（共通パレットの空・青・闇のランプ） -------------------------------------------
SKY = ["#918796", "#a39096", "#b49997", "#c4a298", "#d4ab98", "#e3b598", "#f0c098", "#f8cc98"]


def bg_sky() -> np.ndarray:
    w, h = 384, 216
    img = np.zeros((h, w, 4), np.uint8)
    # 上ほど暗い帯。下へ行くほど帯を細くして地平の明るさを出す
    edges = [0, 40, 70, 95, 116, 134, 150, 164, h]
    for i in range(len(SKY)):
        img[edges[i]:edges[i + 1]] = hexc(SKY[i])
    return img


def ridge(w: int, base: float, amp: float, seed: int, octaves: int = 4) -> np.ndarray:
    """横にくり返す（左右の端がつながる）稜線の高さ"""
    rng = random.Random(seed)
    xs = np.arange(w)
    y = np.full(w, base, float)
    for o in range(octaves):
        k = 2 ** o * 2
        ph = rng.random() * math.tau
        ph2 = rng.random() * math.tau
        y += amp / (2 ** o) * (np.sin(xs / w * math.tau * k + ph) * 0.6 + np.sin(xs / w * math.tau * (k + 1) + ph2) * 0.4)
    return y


def bg_mountains() -> np.ndarray:
    """遠い山（紫がかった灰色、雪の頂、右の斜面に影）。768 幅で横にくり返す"""
    w, h = 768, 150
    img = np.zeros((h, w, 4), np.uint8)
    top = ridge(w, 70, 34, seed=7, octaves=5)
    body, shade, cap, capsh = hexc("#a39096"), hexc("#918796"), hexc("#faebe6"), hexc("#e0ccc8")
    for x in range(w):
        t = int(round(top[x]))
        slope = top[(x + 2) % w] - top[x - 2]
        snowline = 56 + 5 * math.sin(x / 17.0) + 3 * math.sin(x / 7.3)  # 雪線（高さで決める。尾根に沿う帯にしない）
        for y in range(max(t, 0), h):
            shaded = slope > 1.2 and y - t < 46  # 右へ下る斜面は影（ふもとへ行くと消える）
            if y < snowline:
                c = capsh if shaded else cap
            else:
                c = shade if shaded else body
            img[y, x] = c
    return img


def bg_hills() -> np.ndarray:
    """近い丘（雪の丘と、くすんだ色のもみの林）。768 幅で横にくり返す"""
    w, h = 768, 130
    img = np.zeros((h, w, 4), np.uint8)
    top = ridge(w, 60, 14, seed=21, octaves=3)
    snow, snow_sh, tree, tree_sh = hexc("#e0ccc8"), hexc("#c4a298"), hexc("#726569"), hexc("#5c4e55")
    for x in range(w):
        t = int(round(top[x]))
        slope = top[(x + 1) % w] - top[x - 1]
        for y in range(t, h):
            img[y, x] = snow_sh if (slope > 0.5 and y - t < 3) else snow
    rng = random.Random(5)
    # 稜線の上のもみの木（三角の重なり）
    x = 0
    while x < w:
        hgt = rng.randint(9, 20)
        half = max(3, hgt // 3)
        base_y = int(round(top[x % w])) + 3
        for yy in range(hgt):
            ww = int(half * (yy + 1) / hgt + 0.5)
            for dx in range(-ww, ww + 1):
                px_ = (x + dx) % w
                py = base_y - hgt + yy
                if 0 <= py < h:
                    img[py, px_] = tree_sh if dx > 0 else tree
        x += rng.randint(4, 14) if rng.random() < 0.7 else rng.randint(30, 70)
    return img


BG = {"sky": bg_sky, "mountains": bg_mountains, "hills": bg_hills}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="", help="名前をカンマ区切りで（例 fence,sky）")
    a = ap.parse_args()
    only = {s for s in a.only.split(",") if s}
    for n in PROPS:
        if not only or n in only:
            prop(n)
    for n in ANIMS:
        if not only or n in only:
            anim(n)
    for n, fn in BG.items():
        if not only or n in only:
            save([fn()], f"bg/{n}", [6], True, True)


if __name__ == "__main__":
    main()
