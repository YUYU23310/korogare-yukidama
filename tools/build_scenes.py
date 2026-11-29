"""ころがれ雪だま の最初のシーンを作る（main.tscn と scenes/obstacles/*.tscn）。

使い方: python 261129-snowball-down/tools/build_scenes.py [--obstacles-only]
**今の正はシーンの方**（エディタで坂の点・障害物・区間を動かして直す）。走らせ直すとエディタでの直しが消える。
走らせる前に、エディタで main.tscn のタブを閉じる。
"""
from __future__ import annotations

import argparse
import math
from pathlib import Path

PROJ = Path(__file__).resolve().parent.parent

# --- 障害物の種類 ------------------------------------------------------------
# name: (sprite, kind, props)   kind: 0 SMASH / 1 ABSORB / 2 WALL / 3 BRIDGE / 4 ITEM
WOOD = "Color(0.46, 0.33, 0.25, 1), Color(0.33, 0.22, 0.18, 1), Color(0.98, 0.92, 0.9, 1)"
PINE = "Color(0.17, 0.33, 0.22, 1), Color(0.05, 0.21, 0.16, 1), Color(0.98, 0.92, 0.9, 1), Color(0.33, 0.22, 0.18, 1)"
OBST = {
    "fence": ("props/fence", 0, {"need": 7.0, "area_delta": -6.0, "points": 10, "debris": WOOD}),
    "pine_small": ("props/pine_small", 0, {"need": 11.0, "area_delta": -12.0, "points": 20, "debris": PINE}),
    "pine_big": ("props/pine_big", 0, {"need": 19.0, "area_delta": -25.0, "points": 60, "debris": PINE, "inset": 3.0}),
    "snowman": ("props/snowman", 1, {"area_delta": 70.0, "points": 30}),
    "drift": ("props/drift", 1, {"area_delta": 40.0, "points": 5, "sink": 2.0}),
    "rock": ("props/rock", 2, {"inset": 3.0, "sink": 2.0}),
    "log_bridge": ("props/log_bridge", 3, {"beam_rows": 10, "sink": 0.0}),
    "coal": ("items/coal", 4, {"item": '"coal"', "points": 100, "inset": -2.0, "float_height": 4.0}),
    "carrot": ("items/carrot", 4, {"item": '"carrot"', "points": 100, "inset": -2.0, "float_height": 4.0}),
    "bucket": ("items/bucket", 4, {"item": '"bucket"', "points": 100, "inset": -2.0, "float_height": 4.0}),
}
SIZES = {  # 絵の大きさ（art_src/out/sprites と同じ）
    "props/fence": (16, 13), "props/pine_small": (14, 24), "props/pine_big": (24, 44), "props/snowman": (14, 22),
    "props/drift": (24, 8), "props/rock": (20, 14), "props/log_bridge": (44, 32), "items/coal": (3, 3),
    "items/carrot": (7, 2), "items/bucket": (7, 4), "props/goal_flag": (16, 32), "village/house_a": (48, 40),
    "village/house_b": (40, 36),
}


def camel(s: str) -> str:
    return "".join(p.capitalize() for p in s.split("_"))


def write_obstacles() -> None:
    d = PROJ / "scenes" / "obstacles"
    d.mkdir(parents=True, exist_ok=True)
    for name, (spr, kind, props) in OBST.items():
        w, h = SIZES[spr]
        lines = [
            "[gd_scene load_steps=3 format=3]", "",
            '[ext_resource type="Script" path="res://scripts/obstacle.gd" id="1_script"]',
            f'[ext_resource type="Texture2D" path="res://sprites/{spr}.aseprite" id="2_tex"]', "",
            f'[node name="{camel(name)}" type="Node2D"]',
            'script = ExtResource("1_script")',
            f"kind = {kind}",
        ]
        for k, v in props.items():
            if k == "debris":
                lines.append("debris = PackedColorArray(%s)" % v.replace("Color(", "").replace(")", ""))
            else:
                lines.append(f"{k} = {v}")
        lines += ["", '[node name="Sprite2D" type="Sprite2D" parent="."]', 'texture = ExtResource("2_tex")',
                  "centered = false", f"offset = Vector2({-(w // 2)}, {-h})", ""]
        (d / f"{name}.tscn").write_text("\n".join(lines), encoding="utf-8", newline="\n")
        print("  scenes/obstacles/%s.tscn" % name)


# --- コースの形 --------------------------------------------------------------
SLOPES = [  # (x の始まり, 傾き)。右へ下るほど正
    (-400, 0.0), (100, 0.22), (700, 0.30), (1000, 0.18), (1500, 0.32), (2300, 0.12), (2700, 0.25),
    (3350, 0.06), (3800, 0.30), (4800, 0.20), (5600, 0.36), (6800, 0.15), (7200, 0.05), (7450, 0.0),
]
BUMPS = [(1290, 14, 38), (2600, 18, 40), (4500, 24, 46), (6190, 22, 40), (6990, 12, 34)]  # (x, 高さ, 幅)
X0, X1 = -400, 8400


def slope_at(x: float) -> float:
    s = SLOPES[0][1]
    for i, (sx, sv) in enumerate(SLOPES):
        if x >= sx:
            prev = SLOPES[i - 1][1] if i > 0 else sv
            t = min(1.0, (x - sx) / 90.0)  # 90 ドットかけて傾きを変える
            s = prev + (sv - prev) * (0.5 - 0.5 * math.cos(math.pi * t))
    return s


def base_height(x: float) -> float:
    y, xx = 0.0, float(X0)
    while xx < x:
        y += slope_at(xx) * 1.0
        xx += 1.0
    return y


def h(x: float) -> float:
    y = base_height(x)
    for c, hh, w in BUMPS:
        y -= hh * math.exp(-((x - c) / w) ** 2)
    return y


# --- 置く物 -----------------------------------------------------------------
PLACE = [  # (x, 種類, {上書き})
    (260, "drift", {}), (420, "snowman", {}), (600, "fence", {}), (780, "rock", {}),
    (1000, "fence", {}), (1080, "fence", {}), (1180, "pine_small", {}),
    (1420, "rock", {}), (1424, "coal", {"float_height": 36.0}),
    (1900, "fence", {}), (1960, "fence", {}), (2020, "fence", {}), (2080, "fence", {}), (2190, "rock", {}),
    (2350, "snowman", {}), (2460, "pine_small", {}), (2720, "pine_small", {}), (2820, "drift", {}),
    (2960, "rock", {}), (3060, "fence", {}),
    (3460, "log_bridge", {}), (3482, "carrot", {"float_height": 3.0}), (3640, "log_bridge", {}),
    (3820, "snowman", {}), (3920, "snowman", {}), (4060, "fence", {}), (4160, "pine_small", {}), (4270, "rock", {}),
    (4660, "pine_big", {}), (4820, "pine_big", {}),
    (5160, "rock", {}), (5260, "snowman", {}), (5400, "pine_small", {}), (5450, "pine_small", {}), (5560, "fence", {}),
    (5720, "drift", {}), (5870, "pine_big", {}), (6020, "rock", {}), (6262, "bucket", {"float_height": 64.0}),
    (6360, "fence", {}), (6520, "pine_big", {}), (6660, "snowman", {}), (6760, "rock", {}),
    (6900, "fence", {}), (7060, "coal", {"float_height": 3.0}), (7130, "pine_small", {}),
]
ZONES = [(1600, 1, 120), (1780, 2, 470), (3050, 1, 330), (4960, 1, 110), (6080, 2, 330), (3380, 2, 320)]  # (x, 1 土 / 2 氷, 幅)
SIGNS = [
    (330, "雪の上を ころがると\n大きくなる"), (690, "岩は ジャンプで よけよう"),
    (1540, "土の上では 小さくなる\n（ジャンプで とびこせる）"), (1780, "氷は よくすべる"),
    (3000, "橋を くぐれるのは\n直径 100cm まで！"), (4330, "大きければ 大木も なぎたおせる"),
    (5630, "大斜面！"), (7300, "ふもとの村"),
]
GOAL_X = 7400
HOUSES = [(7470, "house_b"), (7650, "house_a"), (7850, "house_b"), (8060, "house_a")]
STOP_X = 7580
KIDS = [(7522, "kid_blue"), (7540, "kid_green"), (7608, "kid_blue"), (7626, "kid_green")]


def v2(x: float, y: float) -> str:
    return f"Vector2({x:g}, {y:g})"


def write_main() -> None:
    ext: list[str] = []
    ids: dict[str, str] = {}

    def res(kind: str, path: str) -> str:
        if path not in ids:
            ids[path] = f"{len(ids) + 1}_r"
            ext.append(f'[ext_resource type="{kind}" path="{path}" id="{ids[path]}"]')
        return f'ExtResource("{ids[path]}")'

    nodes: list[str] = []

    def node(name: str, typ: str | None, parent: str | None, *props: str, instance: str | None = None) -> None:
        head = f'[node name="{name}"'
        if typ:
            head += f' type="{typ}"'
        if parent is not None:
            head += f' parent="{parent}"'
        if instance:
            head += f" instance={instance}"
        nodes.append(head + "]")
        nodes.extend(props)
        nodes.append("")

    label = res("LabelSettings", "res://ui/hud_label.tres")
    node("Main", "Node2D", None, f'script = {res("Script", "res://scripts/game.gd")}')

    # 背景（空は画面に固定、山と丘はパララクス）
    node("Sky", "CanvasLayer", ".", "layer = -10")
    node("Art", "Sprite2D", "Sky", f'texture = {res("Texture2D", "res://sprites/bg/sky.aseprite")}', "centered = false")
    node("Mountains", "Parallax2D", ".", "scroll_scale = Vector2(0.05, 0)", "repeat_size = Vector2(768, 0)", "repeat_times = 2")
    node("Art", "Sprite2D", "Mountains", f'texture = {res("Texture2D", "res://sprites/bg/mountains.aseprite")}',
         "centered = false", "position = Vector2(0, 46)")
    node("Hills", "Parallax2D", ".", "scroll_scale = Vector2(0.18, 0)", "repeat_size = Vector2(768, 0)", "repeat_times = 2")
    node("Art", "Sprite2D", "Hills", f'texture = {res("Texture2D", "res://sprites/bg/hills.aseprite")}',
         "centered = false", "position = Vector2(0, 92)")

    node("World", "Node2D", ".")
    # 地面
    pts = []
    x = X0
    while x <= X1:
        pts.append(f"{x:g}, {round(h(x), 1):g}")
        x += 16
    node("Ground", "Node2D", "World", f'script = {res("Script", "res://scripts/ground.gd")}')
    node("Surface", "Line2D", "World/Ground", f"points = PackedVector2Array({', '.join(pts)})", "width = 1.0",
         "default_color = Color(0.98, 0.92, 0.9, 1)")
    node("Zones", "Node2D", "World/Ground")
    zscript = res("Script", "res://scripts/surface_zone.gd")
    for i, (zx, kind, w) in enumerate(ZONES):
        nm = ("Dirt" if kind == 1 else "Ice") + str(i + 1)
        node(nm, "Node2D", "World/Ground/Zones", f"position = {v2(zx, round(h(zx)))}", f"script = {zscript}",
             f"kind = {kind}", f"width = {float(w)}")

    # 看板の文字
    node("Signs", "Node2D", "World")
    for i, (sx, text) in enumerate(SIGNS):
        node(f"Sign{i + 1}", "Label", "World/Signs", f"offset_left = {sx}", f"offset_top = {round(h(sx)) - 70}",
             f"offset_right = {sx + 160}", f"offset_bottom = {round(h(sx)) - 40}", f'text = "{text}"',
             f"label_settings = {label}")

    # ふもとの村（家・旗・子ども）
    node("Village", "Node2D", "World")
    for i, (hx, nm) in enumerate(HOUSES):
        w, hh = SIZES["village/" + nm]
        node(f"House{i + 1}", "Sprite2D", "World/Village", f"position = {v2(hx, round(h(hx)) + 1)}",
             f'texture = {res("Texture2D", f"res://sprites/village/{nm}.aseprite")}', "centered = false",
             f"offset = Vector2({-(w // 2)}, {-hh})")
    node("GoalFlag", "Sprite2D", "World/Village", f"position = {v2(GOAL_X, round(h(GOAL_X)) + 1)}",
         f'texture = {res("Texture2D", "res://sprites/props/goal_flag.aseprite")}', "centered = false",
         "offset = Vector2(-2, -32)")
    node("Kids", "Node2D", "World/Village")
    for i, (kx, nm) in enumerate(KIDS):
        node(f"Kid{i + 1}", "AnimatedSprite2D", "World/Village/Kids", f"position = {v2(kx, round(h(kx)) + 1)}",
             f'sprite_frames = {res("SpriteFrames", f"res://sprites/village/{nm}.aseprite")}',
             f'animation = &"{nm}"', "offset = Vector2(0, -8)", *(["flip_h = true"] if kx > STOP_X else []))

    # 障害物と拾う物
    node("Obstacles", "Node2D", "World")
    counts: dict[str, int] = {}
    for ox, nm, over in PLACE:
        counts[nm] = counts.get(nm, 0) + 1
        sink = float(OBST[nm][2].get("sink", 1.0))
        fh = float(over.get("float_height", OBST[nm][2].get("float_height", 0.0)))
        props = [f"position = {v2(ox, round(h(ox) + sink - fh))}"] + [f"{k} = {v}" for k, v in over.items()]
        node(f"{camel(nm)}{counts[nm]}", None, "World/Obstacles", *props,
             instance=res("PackedScene", f"res://scenes/obstacles/{nm}.tscn"))

    node("Goal", "Marker2D", "World", f"position = {v2(GOAL_X, round(h(GOAL_X)))}")
    node("StopPoint", "Marker2D", "World", f"position = {v2(STOP_X, round(h(STOP_X)))}")
    node("Snowball", "Node2D", "World", f"position = {v2(40, round(h(40)) - 6)}",
         f'script = {res("Script", "res://scripts/snowball.gd")}')
    node("Head", "Node2D", "World", "visible = false", f'script = {res("Script", "res://scripts/snowman_head.gd")}')
    node("Fx", "Node2D", "World", f'script = {res("Script", "res://scripts/fx.gd")}')

    node("Camera", "Camera2D", ".", f"position = {v2(150, round(h(40)) - 20)}",
         f'script = {res("Script", "res://scripts/follow_camera.gd")}', 'target_path = NodePath("../World/Snowball")')

    # 音（BGM はループ。音量は仮。tools/audio_check.py の --bgm --gain で見て合わせる）
    node("Audio", "Node", ".")
    node("Bgm", "AudioStreamPlayer", "Audio", f'stream = {res("AudioStream", "res://assets/bgm/snowball_bgm.ogg")}',
         "volume_db = -10.0")
    for nm, vol in [("jump", -4), ("smash", -6), ("bonk", -4), ("collect", -8), ("absorb", -10), ("goal", -12)]:
        node(camel(nm), "AudioStreamPlayer", "Audio", f'stream = {res("AudioStream", f"res://assets/sfx/{nm}.ogg")}',
             f"volume_db = {vol}.0")

    # HUD
    node("HUD", "CanvasLayer", ".", "layer = 10")
    node("SizeLabel", "Label", "HUD", "offset_left = 8.0", "offset_top = 4.0", "offset_right = 160.0",
         "offset_bottom = 18.0", 'text = "おおきさ 60cm"', f"label_settings = {label}")
    node("ScoreLabel", "Label", "HUD", "offset_left = 8.0", "offset_top = 18.0", "offset_right = 160.0",
         "offset_bottom = 32.0", 'text = "スコア 0"', f"label_settings = {label}")
    node("TimeLabel", "Label", "HUD", "offset_left = 316.0", "offset_top = 4.0", "offset_right = 376.0",
         "offset_bottom = 18.0", 'text = "0.0"', "horizontal_alignment = 2", f"label_settings = {label}")
    node("Icons", "Control", "HUD", "layout_mode = 3", "offset_left = 300.0", "offset_top = 20.0",
         "offset_right = 380.0", "offset_bottom = 32.0")
    icon_x = 0
    for nm, item in [("coal1", "coal"), ("coal2", "coal"), ("carrot", "carrot"), ("bucket", "bucket")]:
        w, hh = SIZES["items/" + item]
        node(nm, "TextureRect", "HUD/Icons", "layout_mode = 0", f"offset_left = {icon_x}.0", "offset_top = 0.0",
             f"offset_right = {icon_x + w}.0", f"offset_bottom = {hh}.0", "scale = Vector2(2, 2)",
             f'texture = {res("Texture2D", f"res://sprites/items/{item}.aseprite")}')
        icon_x += w * 2 + 4
    node("Message", "Label", "HUD", "offset_left = 0.0", "offset_top = 40.0", "offset_right = 384.0",
         "offset_bottom = 80.0", 'text = "Space で スタート"', "horizontal_alignment = 1", f"label_settings = {label}")
    node("Result", "Panel", "HUD", "visible = false", "offset_left = 206.0", "offset_top = 36.0",
         "offset_right = 378.0", "offset_bottom = 208.0", 'theme_override_styles/panel = SubResource("result_box")')
    node("Text", "Label", "HUD/Result", "offset_left = 8.0", "offset_top = 8.0", "offset_right = 164.0",
         "offset_bottom = 164.0", 'text = "けっか"', "horizontal_alignment = 1", f"label_settings = {label}")

    sub = ['[sub_resource type="StyleBoxFlat" id="result_box"]', "bg_color = Color(0.157, 0.114, 0.165, 1)",
           "border_width_left = 1", "border_width_top = 1", "border_width_right = 1", "border_width_bottom = 1",
           "border_color = Color(0.98, 0.92, 0.9, 1)", ""]
    text = "\n".join([f"[gd_scene load_steps={len(ext) + 2} format=3]", ""] + ext + [""] + sub + nodes)
    (PROJ / "main.tscn").write_text(text, encoding="utf-8", newline="\n")
    print("  main.tscn（坂の点 %d 個、置いた物 %d 個、高低差 %d ドット）" % (len(pts), len(PLACE), round(h(X1) - h(0))))


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--obstacles-only", action="store_true")
    a = ap.parse_args()
    write_obstacles()
    if not a.obstacles_only:
        write_main()
