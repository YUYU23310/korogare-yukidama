# クレジット（ころがれ雪だま）

## コード
- Aseprite Wizard 9.8.0（Vinicius Gerevini、MIT）: `addons/AsepriteWizard/`（`261127-far-tower` から写した）
- Godot AI 4.4.2（MIT）: `addons/godot_ai/`

## 字体
- PixelMplus12-Regular（itouhiro、M+ FONTS PROJECT。https://github.com/itouhiro/PixelMplus 。M+ FONT LICENSE: 使用・複製・改変・再配布・商用すべて可）: `assets/fonts/`（`261022-antique-shop` から写した。全文は `LICENSE_PixelMplus.txt`）。Web 版では Windows の字体が使えないため、2026-11-29 に MS Gothic から替えた

## 絵（全部このプロジェクトで作った物。他人の素材ではない）
- 小物・村・子ども: `art_src/props.px.js` を claude-pxl（`_tools/claude-pxl`、MIT）で描き、`tools/px_to_aseprite.py` で `sprites/` の `.aseprite` にした。色は共通パレット `tools/palette/`
- 背景（空・山・丘）: `tools/px_to_aseprite.py` の中で手続きで描いた
- 地面と雪玉: ゲームの中でコードが描く（`scripts/ground.gd`・`snowball.gd`・`snowman_head.gd`）
- 生成 AI の画像モデルは使っていない

## 音（2026-11-29）
- BGM `assets/bgm/snowball_bgm.ogg`: Stable Audio 3（audio-studio、ローカル。Stability AI Community License。年間売上 100 万ドル未満なら生成物の商用利用可）。music、140 BPM 指定、64 秒、steps 8・cfg 1。3 候補（シード 848252211・848252212・848252213）のうち **v1（シード 848252211）を採用**（2026-11-29、ユーザーが決めた）。0〜55.252 秒（139 BPM の 32 小節）で切り、-16 LUFS・60 ms のつなぎでループにした
  - プロンプト: "Cheerful wintry chiptune-flavored adventure track with bright glockenspiel melody, plucked pizzicato strings, warm square-wave bass and light sleigh bells over a bouncy brisk drum groove, playful and energetic like racing down a snowy hill."
- 効果音 `assets/sfx/`: rFXGen（`tools/rfx_make.py`、モデルなしの合成）。採用（2026-11-29、ユーザーが今入っている音をすべて採用と決めた）: jump = jump_s1、smash = explosion_s3、bonk = hit_s1、collect = coin_s3、absorb = powerup_s1、goal = powerup_s2（モノラル、ピーク -1 dBFS の OGG）
- 候補はルートの `BGM/snowball-down/`・`SFX/snowball-down/`（Git の対象外）。試聴ページは `_previews/261129-snowball-down/listen/`（`.claude/launch.json` の `snowball-listen`）
