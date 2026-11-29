extends Node2D
## ころがれ雪だま の進行: はじまり → 転がる → ゴール（雪だるまになる）→ 結果。とけたら やりなおし。
## 画面に出る物は全部 main.tscn に置いてある。ここは置いたノードを使うだけ。
## 操作: キーボード（Space・→・←・R・P）、パッド、マウスとタッチ（押す = Space。スマホの Web 版でも遊べる）。
## 自己ベストは user://best.cfg に残す（Web 版ではブラウザに残る）。
## 一時停止のため Main は「いつも動く」、World・Camera・Audio は「止まる」にしてある。

enum State { READY, PLAY, FINISH, RESULT, FAILED }

const CM_PER_PX := 5.0  ## 半径 1 ドット = 直径 10cm として見せる
const BEST_PATH := "user://best.cfg"

@export var rank_s := 1900
@export var rank_a := 1400
@export var rank_b := 900
@export var result_delay := 1.2  ## 頭が乗ってから結果を出すまで（秒）

var state := State.READY
var score := 0
var smashed_count := 0
var bonk_count := 0
var time := 0.0
var _finish_timer := 0.0
var _spray_t := 0.0
var best_score := 0
var best_rank := ""
var best_size := 0
var new_record := false
var save_best := true  ## テストでは false にして、自己ベストを書き換えない
var _touch_down := false  ## マウス・タッチで「跳ぶ」を押している

@onready var ball: Snowball = $World/Snowball
@onready var ground: Ground = $World/Ground
@onready var fx: Fx = $World/Fx
@onready var head: SnowmanHead = $World/Head
@onready var cam: FollowCamera = $Camera
@onready var goal: Marker2D = $World/Goal
@onready var stop_point: Marker2D = $World/StopPoint  ## ゴールのあと玉が止まる場所（子どもはこのまわりに置く）
@onready var kids: Node2D = $World/Village/Kids
@onready var size_label: Label = $HUD/SizeLabel
@onready var score_label: Label = $HUD/ScoreLabel
@onready var time_label: Label = $HUD/TimeLabel
@onready var message: Label = $HUD/Message
@onready var icons: Node = $HUD/Icons
@onready var result: Control = $HUD/Result
@onready var result_text: Label = $HUD/Result/Text
@onready var sfx: Node = $Audio
@onready var title: Control = $HUD/Title
@onready var best_text: Label = $HUD/Title/BestText
@onready var pause_label: Label = $HUD/PauseLabel


func _ready() -> void:
	ball.smashed.connect(_on_smashed)
	ball.absorbed.connect(_on_absorbed)
	ball.bonked.connect(_on_bonked)
	ball.collected.connect(_on_collected)
	ball.landed.connect(_on_landed)
	ball.melted.connect(_on_melted)
	head.landed.connect(_on_head_landed)
	ball.jumped.connect(func() -> void: _play("Jump"))
	head.visible = false
	result.visible = false
	for k in kids.get_children():
		if k is AnimatedSprite2D:
			k.stop()
			k.frame = 0
	for ic in icons.get_children():
		(ic as CanvasItem).modulate = Color(1, 1, 1, 0.25)
	message.text = ""
	pause_label.visible = false
	title.visible = true
	_load_best()
	if OS.has_feature("web"):
		get_window().size_changed.connect(_fit_small_screen)
		_fit_small_screen()
	best_text.text = "ベスト %d（ランク %s・%dcm）" % [best_score, best_rank, best_size] if best_score > 0 else ""
	_update_hud()


func start() -> void:
	if state != State.READY:
		return
	state = State.PLAY
	ball.controlled = true
	ball.vel.x = 50.0
	message.text = ""
	title.visible = false
	_play("Bgm")


func restart() -> void:
	if _touch_down:
		Input.action_release("jump")
	get_tree().paused = false
	get_tree().reload_current_scene()


func set_paused(on: bool) -> void:
	if state != State.PLAY and on:
		return
	get_tree().paused = on
	pause_label.visible = on


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		set_paused(not get_tree().paused)
		return
	if get_tree().paused:
		if event.is_action_pressed("jump") or _is_press(event):
			set_paused(false)
		return
	if event.is_action_pressed("restart"):
		restart()
		return
	# マウス・タッチ: 押している間は「跳ぶ」を押したことにする（早く離すと低く跳ぶのも同じ）
	var mb := event as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_press_any()
			if state == State.PLAY:
				_touch_down = true
				Input.action_press("jump")
		elif _touch_down:
			_touch_down = false
			Input.action_release("jump")
		return
	if event.is_action_pressed("jump"):
		_press_any()


func _is_press(event: InputEvent) -> bool:
	var mb := event as InputEventMouseButton
	return mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT


## Space・タップ: 始める・結果のあとにもう一度
func _press_any() -> void:
	match state:
		State.READY:
			start()
		State.RESULT:
			if result.visible:
				restart()
		State.FAILED:
			restart()


func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	match state:
		State.PLAY:
			time += delta
			_spray(delta)
			if ball.global_position.x >= goal.global_position.x:
				_finish()
		State.FINISH:
			# 止まる場所まで、雪をかき分けながら減速する
			var dist := stop_point.global_position.x - ball.global_position.x
			ball.vel.x = minf(ball.vel.x, sqrt(maxf(dist, 0.0) * 2.0 * 220.0))
			if dist <= 0.5:
				ball.vel.x = 0.0
			_spray(delta)
			if absf(ball.vel.x) < 2.0 and ball.on_ground and not head.visible:
				ball.vel.x = 0.0
				var hr := maxf(3.0, ball.radius * 0.62)
				var top := ball.global_position.y - ball.radius
				head.drop(Vector2(roundf(ball.global_position.x), top - hr - 90.0), roundf(top - hr + 2.0), hr, _item_names())
		State.RESULT:
			_finish_timer += delta
			if _finish_timer > result_delay and not result.visible:
				_show_result()  # 雪だるまができたところを少し見せてから出す
	_update_hud()


func _spray(delta: float) -> void:
	if not ball.on_ground or absf(ball.vel.x) < 20.0:
		return
	_spray_t -= delta * absf(ball.vel.x) / 40.0
	while _spray_t < 0.0:
		_spray_t += 1.0
		var kind := ground.kind_at(ball.global_position.x)
		var col := Color("#faebe6") if kind == SurfaceZone.Kind.SNOW else (Color("#76553f") if kind == SurfaceZone.Kind.DIRT else Color("#a5cdcc"))
		fx.spray(ball.global_position + Vector2(-ball.radius * 0.6, ball.radius - 1), ball.vel.x, col)


func _hitstop(sec: float) -> void:
	ball.freeze = maxf(ball.freeze, sec)


func _on_smashed(ob: Obstacle) -> void:
	score += ob.points
	smashed_count += 1
	ob.visible = false
	fx.burst(ob.hit_rect().get_center(), ob.debris, 18, 150.0)
	fx.popup(ob.global_position + Vector2(0, -ob.hit_rect().size.y - 4), "+%d" % ob.points)
	cam.shake(0.25 + ob.points / 200.0)
	_hitstop(0.04 + ob.points / 1500.0)
	_play("Smash", 1.0 + randf_range(-0.08, 0.08) - ob.points / 300.0)


func _on_absorbed(ob: Obstacle) -> void:
	score += ob.points
	ob.visible = false
	fx.burst(ob.hit_rect().get_center(), PackedColorArray([Color("#faebe6"), Color("#a5cdcc")]), 14, 110.0)
	fx.popup(ob.global_position + Vector2(0, -ob.hit_rect().size.y - 4), "ふくらむ！", Color("#faebe6"))
	cam.shake(0.15)
	_play("Absorb")


func _on_bonked(_ob: Obstacle) -> void:
	bonk_count += 1
	score = maxi(0, score - 20)
	fx.burst(ball.global_position + Vector2(ball.radius, 0), PackedColorArray([Color("#faebe6"), Color("#a5cdcc"), Color("#70a2ae")]), 22, 140.0)
	fx.popup(ball.global_position + Vector2(0, -ball.radius - 6), "ごつん！", Color("#ef791a"))
	cam.shake(0.6)
	_hitstop(0.1)
	_play("Bonk")


func _on_collected(ob: Obstacle) -> void:
	score += ob.points
	ob.visible = false
	fx.burst(ob.global_position, PackedColorArray([Color("#fff0a5"), Color("#fdbf36")]), 10, 80.0)
	var names := {"coal": "石炭！", "carrot": "にんじん！", "bucket": "バケツ！"}
	fx.popup(ob.global_position + Vector2(0, -10), names.get(ob.item, "!"))
	_play("Collect")
	# HUD のアイコンを 1 つ明るくする（同じ名前のまだ暗いもの）
	for ic in icons.get_children():
		if ic.name.begins_with(ob.item) and (ic as CanvasItem).modulate.a < 1.0:
			(ic as CanvasItem).modulate = Color.WHITE
			break


func _on_landed(fall: float) -> void:
	if fall > 220.0 and state == State.PLAY:
		cam.shake(clampf(fall / 900.0, 0.1, 0.4))
		fx.burst(ball.global_position + Vector2(0, ball.radius), PackedColorArray([Color("#faebe6"), Color("#e0ccc8")]), 10, 70.0)


func _on_melted() -> void:
	state = State.FAILED
	ball.visible = false
	fx.burst(ball.global_position, PackedColorArray([Color("#faebe6"), Color("#a5cdcc")]), 20, 90.0)
	message.text = "とけちゃった…\nSpace・タップ・R で もう一度"


func _finish() -> void:
	state = State.FINISH
	ball.controlled = false
	cam.finish_offset = 80.0
	_play("Goal")
	message.text = "ゴール！"


func _item_names() -> Array[String]:
	var out: Array[String] = []
	for it: Dictionary in ball.items:
		out.append(it["name"])
	return out


func _on_head_landed() -> void:
	ball.hidden_items = true
	ball.queue_redraw()
	cam.shake(0.3)
	fx.burst(head.global_position + Vector2(0, head.radius), PackedColorArray([Color("#faebe6"), Color("#a5cdcc")]), 16, 90.0)
	for k in kids.get_children():
		if k is AnimatedSprite2D:
			k.play()
	state = State.RESULT
	message.text = ""


func size_cm() -> int:
	return roundi(ball.radius * 2.0 * CM_PER_PX)


func final_score() -> int:
	var names := _item_names()
	var face := 0
	if names.count("coal") >= 2 and names.has("carrot"):
		face += 200
	if names.has("bucket"):
		face += 100
	return score + roundi(ball.radius) * 30 + face


func rank() -> String:
	var f := final_score()
	if f >= rank_s:
		return "S"
	if f >= rank_a:
		return "A"
	if f >= rank_b:
		return "B"
	return "C"


func _show_result() -> void:
	var names := _item_names()
	var face_text := "目 %d　鼻 %s　帽子 %s" % [mini(names.count("coal"), 2),
		"○" if names.has("carrot") else "×", "○" if names.has("bucket") else "×"]
	var f := final_score()
	new_record = f > best_score
	if new_record:
		best_score = f
		best_rank = rank()
		best_size = size_cm()
		_save_best()
	var best_line := "しんきろく！" if new_record else "ベスト %d（%s）" % [best_score, best_rank]
	result_text.text = "ゆきだま まつり\nおおきさ %dcm\nこわした %d　ごつん %d\n%s\nタイム %.1f 秒\n\nスコア %d　ランク %s\n%s\n\nSpace・タップで もう一度" % [
		size_cm(), smashed_count, bonk_count, face_text, time, f, rank(), best_line]
	result.visible = true
	message.text = ""


## Web 版で画面が小さいとき（スマホなど、2 倍に届かない）は、整数倍をやめて画面いっぱいに広げる
func _fit_small_screen() -> void:
	var w := get_window()
	var small := w.size.x < 384 * 2 or w.size.y < 216 * 2
	w.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL if small else Window.CONTENT_SCALE_STRETCH_INTEGER


func _load_best() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(BEST_PATH) != OK:
		return
	best_score = cfg.get_value("best", "score", 0)
	best_rank = cfg.get_value("best", "rank", "")
	best_size = cfg.get_value("best", "size_cm", 0)


func _save_best() -> void:
	if not save_best:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("best", "score", best_score)
	cfg.set_value("best", "rank", best_rank)
	cfg.set_value("best", "size_cm", best_size)
	cfg.save(BEST_PATH)


## 効果音を鳴らす（Audio の下に置いた AudioStreamPlayer の名前）
func _play(player_name: String, pitch := 1.0) -> void:
	var p := sfx.get_node_or_null(player_name) as AudioStreamPlayer
	if p == null:
		return
	p.pitch_scale = pitch
	p.play()


func _update_hud() -> void:
	size_label.text = "おおきさ %dcm" % size_cm()
	score_label.text = "スコア %d" % score
	time_label.text = "%.1f" % time
