# ころがれ雪だま

雪玉になって山を転がり下る、1 回 40 秒ほどのドット絵アクションです。

- 地面を転がるだけで、雪玉は少しずつ大きくなります。土の上では小さくなります
- 大きいほど速く走れて、柵や木をなぎ倒せます。そのかわり、跳ぶ高さは低くなります
- 雪だるまや吹きだまりを吸い込むと、一気にふくらみます
- 途中で石炭・にんじん・バケツを拾うと、雪玉にくっつきます
- ふもとの村に着くと雪玉は雪だるまの胴になり、拾った物で顔ができます。大きさ・こわした数・顔の出来でランク（S〜C）が決まります

**ブラウザで遊ぶ:** https://yuyu23310.github.io/korogare-yukidama/ （スマホは横向きがおすすめ）

## 操作

| | キーボード | タッチ・マウス | パッド |
|---|---|---|---|
| スタート・ジャンプ | Space（Z・↑・W） | タップ（クリック） | A |
| 押す・ブレーキ | → ・ ← | — | 十字キー |
| ひとやすみ | P・Esc | — | Start |
| はじめから | R | — | Back |

ジャンプは、早く離すと低く跳びます。自己ベストはブラウザ（または PC）に保存されます。

## 作り
- Godot 4.7.2（GDScript、GL Compatibility）。画面 384×216 をドットのまま拡大
- 画面に出る物は全部 `main.tscn` に置いてあり、エディタで坂の点・障害物・雪/土/氷の区間を動かして直せます
- 絵は `sprites/` の `.aseprite`（Aseprite Wizard で取り込み）。地面と雪玉はコードで描いています
- テスト: `tests/smoke.gd`（ヘッドレスで自動操縦してゴールまで行き、決まりを 1 つずつ確かめる）、`tests/screenshot.gd`（場面を撮る）
- `tools/` の道具の一部（`px_to_aseprite.py` など）は、作者の手元の作業用リポジトリの道具を使っていて、このリポジトリだけでは動きません

## クレジット
- 絵: 自作（[claude-pxl](https://github.com/crsolver/claude-pxl)（MIT）の文字の格子と、手続きで描いた）。画像の生成 AI は使っていません
- BGM: Stable Audio 3 で生成（ローカル。Stability AI Community License）
- 効果音: [rFXGen](https://github.com/raysan5/rfxgen) で合成
- 字体: [PixelMplus12](https://github.com/itouhiro/PixelMplus)（M+ FONT LICENSE。全文は `assets/fonts/LICENSE_PixelMplus.txt`）
- Godot プラグイン: [Aseprite Wizard](https://github.com/viniciusgerevini/godot-aseprite-wizard)（MIT）、Godot AI（MIT）。それぞれのフォルダにライセンス全文
- 作るのに Claude Code（Anthropic）を使いました

くわしい出どころ（生成の設定・シード）は `CREDITS.md` にあります。
