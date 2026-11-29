// ころがれ雪だま の小物（claude-pxl）。色は tools/palette/ の共通パレットから。輪郭線なし・ディザなし。
// 作り直し: node _tools/claude-pxl/bin/pxl.js build 261129-snowball-down/art_src/props.px.js --out 261129-snowball-down/art_src/out
// そのあと uv run 261129-snowball-down/tools/px_to_aseprite.py で sprites/ の .aseprite にする（Aseprite での直しは上書きされる）
pal({
  w: "#faebe6", s: "#a5cdcc", S: "#70a2ae", b: "#467895", B: "#33506a", n: "#212e43",
  k: "#110d17", K: "#281d2a", d: "#42323e", D: "#5c4e55", q: "#726569", Q: "#918796",
  t: "#352020", T: "#54382f", o: "#76553f", O: "#917863", p: "#b49997",
  g: "#0c362a", G: "#2b5538", h: "#537441", H: "#829062",
  r: "#972524", R: "#cb4122", c: "#ef791a", y: "#fdbf36", Y: "#fff0a5",
  m: "#5d2a3a", M: "#99393b", e: "#e0c5b0", E: "#c4a298", f: "#a7796e",
})

// 柵（小さめの玉でもこわせる）
sprite("fence", `
  .ww.........ww..
  .Tw.........Tw..
  .To.........To..
  wwwwwwwwwwwwwwww
  OooOoooOoooOoooO
  TTTTTTTTTTTTTTTT
  .To.........To..
  wwwwwwwwwwwwwwww
  OooOoooOoooOoooO
  TTTTTTTTTTTTTTTT
  .To.........To..
  .To.........To..
  .To.........To..`)

// 岩（こわせない。跳んでよける）
sprite("rock", { w: 20, h: 14 },
  ellipse(10, 9, 9, 5, "q"),
  ellipse(9, 8, 7, 4, "Q"),
  ellipse(12, 11, 7, 2, "D"),
  ellipse(9, 5, 6, 2, "w"),
  rect(5, 5, 9, 1, "s"),
  px(3, 9, "D"), px(15, 7, "q"), px(14, 8, "D"),
)

// もみの木（小）
sprite("pine_small", { w: 14, h: 24 },
  rect(6, 19, 2, 5, "T"), px(6, 23, "t"),
  poly([7, 0, 12, 9, 2, 9], "G"),
  poly([7, 4, 14, 15, 0, 15], "G"),
  poly([7, 9, 14, 20, 0, 20], "g"),
  poly([7, 9, 14, 20, 7, 20], "G"),
  poly([7, 4, 14, 15, 7, 15], "h"),
  poly([7, 0, 12, 9, 7, 9], "h"),
  hline(2, 9, 4, "w"), hline(0, 15, 5, "w"), hline(1, 20, 4, "s"),
  hline(9, 9, 2, "w"), hline(10, 15, 3, "w"), hline(10, 20, 3, "s"),
  px(7, 0, "w"), px(6, 1, "w"), px(7, 1, "w"),
)

// もみの木（大。大きな玉でないとこわせない）
sprite("pine_big", { w: 24, h: 44 },
  rect(10, 36, 4, 8, "T"), rect(12, 36, 2, 8, "o"),
  poly([12, 0, 19, 12, 5, 12], "g"),
  poly([12, 6, 21, 21, 3, 21], "g"),
  poly([12, 13, 23, 30, 1, 30], "g"),
  poly([12, 21, 24, 38, 0, 38], "g"),
  poly([12, 0, 19, 12, 12, 12], "G"),
  poly([12, 6, 21, 21, 12, 21], "G"),
  poly([12, 13, 23, 30, 12, 30], "G"),
  poly([12, 21, 24, 38, 12, 38], "G"),
  hline(5, 12, 5, "w"), hline(3, 21, 5, "w"), hline(1, 30, 6, "s"), hline(0, 38, 6, "s"),
  hline(15, 12, 4, "w"), hline(16, 21, 5, "w"), hline(17, 30, 6, "w"), hline(18, 38, 5, "s"),
  px(12, 0, "w"), rect(11, 1, 2, 2, "w"),
  px(9, 17, "w"), px(16, 26, "w"), px(7, 33, "s"),
)

// 雪だるま（ぶつかると吸い込んで大きくなる）
sprite("snowman", { w: 14, h: 22 },
  circ(7, 16, 5, "s"), circ(6, 15, 4, "w"),
  circ(7, 7, 4, "s"), circ(6, 6, 3, "w"),
  rect(4, 1, 6, 2, "K"), rect(3, 3, 8, 1, "K"),
  px(5, 6, "K"), px(8, 6, "K"), rect(9, 7, 2, 1, "c"),
  hline(4, 11, 6, "M"), px(9, 12, "M"),
  px(7, 15, "K"), px(7, 18, "K"),
  line(1, 12, 3, 14, "T"), line(13, 12, 11, 14, "T"), px(0, 11, "T"), px(13, 11, "T"),
)

// 吹きだまり（どの大きさでも吸い込める）
sprite("drift", { w: 24, h: 8 },
  ellipse(12, 8, 11, 6, "s"), ellipse(11, 8, 9, 5, "w"),
  hline(18, 6, 3, "S"), hline(17, 7, 5, "S"),
)

// 雪だるまの顔のパーツ（拾うと玉にくっつく。HUD にも使う）
sprite("coal", `
  .dK
  dKk
  Kk.`)
sprite("carrot", `
  RcRc..
  .RccRcy`)
sprite("bucket", `
  DqqqqqD
  .qQQQq.
  .qQQqq.
  .DqqqD.`)

// 低い丸太の橋（大きな玉はくぐれない。すき間の高さは 22 ドット）
sprite("log_bridge", { w: 44, h: 32 },
  rect(2, 6, 4, 26, "T"), rect(3, 6, 2, 26, "o"),
  rect(38, 6, 4, 26, "T"), rect(39, 6, 2, 26, "o"),
  rect(0, 3, 44, 7, "o"), hline(0, 3, 44, "O"), rect(0, 8, 44, 2, "T"),
  hline(6, 5, 7, "T"), hline(20, 6, 9, "T"), hline(31, 5, 6, "T"),
  ellipse(1, 6, 1, 3, "p"), ellipse(42, 6, 1, 3, "p"),
  rect(0, 0, 44, 3, "w"), hline(3, 3, 10, "w"), hline(25, 3, 12, "w"),
  px(10, 2, "s"), px(30, 2, "s"), px(36, 1, "s"),
)

// ゴールの旗
sprite("goal_flag", { w: 16, h: 32 },
  rect(1, 0, 2, 32, "O"), rect(2, 0, 1, 32, "T"),
  rect(3, 1, 12, 8, "R"), rect(3, 1, 12, 2, "c"), rect(3, 7, 12, 2, "r"),
  rect(7, 3, 4, 3, "Y"),
  rect(0, 30, 4, 2, "w"),
)

// ふもとの村の家
sprite("house_a", { w: 48, h: 40 },
  rect(4, 16, 40, 24, "o"), rect(4, 16, 40, 2, "T"),
  (c) => { for (let x = 6; x < 44; x += 4) c.vline(x, 18, 22, "T") },
  poly([0, 18, 24, 2, 48, 18], "M"),
  poly([2, 16, 24, 0, 46, 16, 46, 14, 24, 4, 2, 14], "w"),
  poly([0, 16, 24, 0, 24, 5, 0, 18], "w"),
  poly([24, 0, 48, 16, 48, 18, 24, 5], "s"),
  rect(30, 4, 5, 8, "D"), rect(30, 2, 5, 2, "w"),
  rect(9, 23, 8, 7, "t"), rect(10, 24, 6, 5, "y"), rect(10, 24, 6, 2, "Y"), vline(13, 24, 5, "t"),
  rect(30, 26, 8, 14, "t"), rect(31, 27, 6, 13, "T"), px(35, 33, "y"),
  rect(4, 38, 40, 2, "w"),
)
sprite("house_b", { w: 40, h: 36 },
  rect(4, 14, 32, 22, "D"), rect(4, 14, 32, 2, "d"),
  (c) => { for (let y = 18; y < 36; y += 4) c.hline(4, y, 32, "d") },
  poly([0, 16, 20, 2, 40, 16], "B"),
  poly([0, 14, 20, 0, 20, 5, 0, 16], "w"),
  poly([20, 0, 40, 14, 40, 16, 20, 5], "s"),
  rect(9, 20, 7, 6, "t"), rect(10, 21, 5, 4, "y"), rect(10, 21, 5, 1, "Y"),
  rect(23, 20, 7, 6, "t"), rect(24, 21, 5, 4, "y"), rect(24, 21, 5, 1, "Y"),
  rect(4, 34, 32, 2, "w"),
)

// 村の子ども（2 コマ: 待つ・ばんざい）
const kidA = `
  ..........
  ...MMMM...
  ..MMMMMM..
  ..eeeeee..
  ..eKeeKe..
  ..eeffee..
  ..MMMMMM..
  .BBBBMBBB.
  BBBBBMBBBB
  e.BBBBBB.e
  ..BBBBBB..
  ..BBBBBB..
  ..nn..nn..
  ..nn..nn..
  ..KK..KK..
  ..........`
const kidB = `
  e..MMMM..e
  B.MMMMMM.B
  B.eeeeee.B
  BBeKeeKeBB
  .BeeKKeeB.
  ..MMMMMM..
  .BBBBMBBB.
  .BBBBMBBB.
  ..BBBBBB..
  ..BBBBBB..
  ..BBBBBB..
  ..nn..nn..
  ..nn..nn..
  ..KK..KK..
  ..........
  ..........`
anim("kid_blue", { w: 10, h: 16, fps: 4 }, frame(grid(0, 0, kidA)), frame(grid(0, 0, kidB)))
anim("kid_green", { w: 10, h: 16, fps: 4, swap: { B: "G", M: "R" } }, frame(grid(0, 0, kidA)), frame(grid(0, 0, kidB)))
