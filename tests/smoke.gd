extends SceneTree
## ヘッドレスでメインシーンを動かし、遊びの芯が成り立つかを確かめる（見た目と操作感は確かめられない）
## 実行: pwsh -NoProfile -File <リポジトリ>\tools\run-smoke.ps1 -Project <プロジェクトの絶対パス>
## 1. 自動操縦（→ を押し続け、こわせない物の手前で跳ぶ）でゴールまで行き、雪だるまになって結果が出る
## 2. 雪でも氷でも転がるだけで大きくなる・土の上で小さくなる
## 3. 足りない大きさで柵にぶつかると「ごつん」で縮む。大きい玉は柵をこわす。土では半径 6 より縮まない
## 4. 縮みすぎると「とけちゃった」になる

const MAX_FRAMES := 60 * 90

var main: Node
var frame := 0
var checks := 0
var errors: Array[String] = []
var phase := "run"
var max_r := 0.0
var smashed := 0
var absorbed := 0
var bonks := 0
var collected: Array[String] = []
var log_lines: Array[String] = []
var pause_x := 0.0


func _initialize() -> void:
	seed(1)
	main = _load_main()


func _load_main() -> Node:
	var path: String = ProjectSettings.get_setting("application/run/main_scene", "")
	var scene := load(path) as PackedScene
	if scene == null:
		errors.append("メインシーンを読み込めない: %s" % path)
		return null
	var m := scene.instantiate()
	m.save_best = false  # 自己ベストを書き換えない
	root.add_child(m)
	return m


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors.append(message)


func _ball() -> Snowball:
	return main.get_node("World/Snowball") as Snowball


## こわせない物・くぐれない橋が先にあれば跳ぶ
func _autopilot() -> Dictionary:
	var b := _ball()
	var ahead := maxf(b.vel.x, 60.0) * 0.32 + b.radius + 6.0
	var jump := false
	for n in main.get_tree().get_nodes_in_group("obstacles"):
		var ob := n as Obstacle
		if ob.done or not ob.visible:
			continue
		var rect := ob.hit_rect()
		var dx := rect.position.x - (b.global_position.x + b.radius)
		if dx < -4.0 or dx > ahead:
			continue
		var bad := ob.kind == Obstacle.Kind.WALL \
			or (ob.kind == Obstacle.Kind.SMASH and b.radius < ob.need)
		if bad:
			jump = true
	if b.on_ground and b._jump_held:
		jump = false  # 着地したら一度離して、次の跳びを受けられるようにする
	return {"right": true, "left": false, "jump": jump}


func _process(_delta: float) -> bool:
	if main == null:
		return _finish()
	frame += 1
	match phase:
		"run":
			if frame == 1:
				var b := _ball()
				b.smashed.connect(func(_o: Obstacle) -> void: smashed += 1)
				b.absorbed.connect(func(_o: Obstacle) -> void: absorbed += 1)
				b.bonked.connect(func(o: Obstacle) -> void:
					bonks += 1
					log_lines.append("  ごつん: %s（x %d、半径 %.1f）" % [o.name, o.global_position.x, b.radius]))
				b.collected.connect(func(o: Obstacle) -> void: collected.append(o.item))
				check(b.on_ground, "始めに玉が地面に着いていない")
				check(main.state == main.State.READY, "始めが READY でない")
			if frame == 10:
				check((main.get_node("HUD/Title") as Control).visible, "始めにタイトルが出ていない")
				# タップ（マウスの左ボタン）で始まる。スマホの Web 版の操作
				var ev := InputEventMouseButton.new()
				ev.button_index = MOUSE_BUTTON_LEFT
				ev.pressed = true
				main._unhandled_input(ev)
				var up := InputEventMouseButton.new()
				up.button_index = MOUSE_BUTTON_LEFT
				up.pressed = false
				main._unhandled_input(up)
				check(main.state == main.State.PLAY, "タップで始まらない")
				check(not (main.get_node("HUD/Title") as Control).visible, "始まってもタイトルが消えない")
			# 一時停止: 止めている間は玉が動かず、解くと動く
			if frame == 120:
				main.set_paused(true)
				pause_x = _ball().global_position.x
				check(paused and (main.get_node("HUD/PauseLabel") as Control).visible, "一時停止の表示が出ない")
			if frame == 150:
				check(absf(_ball().global_position.x - pause_x) < 0.01, "一時停止中に玉が動いた")
				main.set_paused(false)
			if frame > 10 and not paused:
				var b := _ball()
				if b.controlled:
					b.auto_input = _autopilot()
				max_r = maxf(max_r, b.radius)
				if frame == 200:
					check(b.radius > b.start_radius + 1.0, "雪の上を 3 秒転がっても大きくならない（半径 %.1f）" % b.radius)
					check(b.global_position.x > 300.0, "3 秒で 300 ドットも進まない（x %d）" % b.global_position.x)
				if main.state == main.State.FAILED:
					check(false, "自動操縦でとけてしまった（x %d）" % b.global_position.x)
					return _next("units")
				if main.state == main.State.RESULT and main._finish_timer > main.result_delay + 0.2:
					var head := main.get_node("World/Head") as SnowmanHead
					check(head.visible and not head.falling, "ゴールのあと頭が乗っていない")
					check(absf(head.global_position.x - b.global_position.x) < 1.5, "頭が胴の真上にない")
					check((main.get_node("HUD/Result") as Control).visible, "結果の画面が出ない")
					check(smashed >= 8, "こわした数が少ない（%d）" % smashed)
					check(absorbed >= 4, "吸い込んだ数が少ない（%d）" % absorbed)
					check(main.final_score() > 0, "スコアが 0")
					log_lines.append("  自動操縦: %.1f 秒でゴール、最大の半径 %.1f、最後の半径 %.1f、こわした %d、吸い込んだ %d、ごつん %d、拾った %s、スコア %d（%s）" % [
						main.time, max_r, b.radius, smashed, absorbed, bonks, collected, main.final_score(), main.rank()])
					return _next("units")
				if frame > MAX_FRAMES:
					check(false, "90 秒でゴールに着かない（x %d、状態 %d）" % [b.global_position.x, main.state])
					return _next("units")
		"units":
			if frame >= unit_frame + 5:  # 前のシーンが消えてから確かめる
				_units()
				return _finish()
	return false


var unit_frame := 0


func _next(p: String) -> bool:
	phase = p
	unit_frame = frame
	main.queue_free()
	main = _load_main()
	return false


## 一回ずつ玉を置き直して、決まりを 1 つずつ確かめる
func _units() -> void:
	var b := _ball()
	var g := main.get_node("World/Ground") as Ground
	main.start()
	b.auto_input = {"right": false, "left": false, "jump": false}

	# 土で縮む・氷でも大きくなる（区間の頭に置いて 20 フレーム）
	for z in main.get_node("World/Ground/Zones").get_children():
		var zone := z as SurfaceZone
		_place(b, g, zone.position.x + 10.0, 14.0)
		b.vel.x = 120.0
		var a0 := b.area
		for i in 20:
			b._physics_process(1.0 / 60.0)
		if zone.kind == SurfaceZone.Kind.DIRT:
			check(b.area < a0 - 5.0, "土（%s）の上で小さくならない" % zone.name)
		else:
			check(b.area > a0 + 3.0, "氷（%s）の上を転がっても大きくならない" % zone.name)

	# 足りない大きさで柵 → ごつんで縮む
	var fence := main.get_node("World/Obstacles/Fence1") as Obstacle
	_place(b, g, fence.global_position.x - 20.0, 5.0)
	b.vel.x = 150.0
	var got_bonk := [false]
	b.bonked.connect(func(_o: Obstacle) -> void: got_bonk[0] = true)
	for i in 30:
		b._physics_process(1.0 / 60.0)
	check(got_bonk[0] and b.radius < 5.0, "半径 5 で柵（要 7）にぶつかっても ごつんにならない")
	check(fence.visible, "小さい玉で柵がこわれた（ごつんのあとも柵は残る）")

	# 大きい玉で別の柵 → こわれる
	var fence2 := main.get_node("World/Obstacles/Fence2") as Obstacle
	_place(b, g, fence2.global_position.x - 30.0, 12.0)
	b.vel.x = 150.0
	for i in 30:
		b._physics_process(1.0 / 60.0)
	check(fence2.done and not fence2.visible, "半径 12 で柵がこわれない")

	# 土では半径 6 より縮まない（長く転がっても とけない）
	var dirt := main.get_node("World/Ground/Zones/Dirt3") as SurfaceZone
	_place(b, g, dirt.position.x + 4.0, 7.0)
	b.vel.x = 60.0
	for i in 60:
		b._physics_process(1.0 / 60.0)
	check(b.radius >= b.dirt_floor_r - 0.01 and main.state != main.State.FAILED, "土の上で半径 %.1f まで縮んだ（下限 %.1f）" % [b.radius, b.dirt_floor_r])

	# 縮みすぎると とける
	var rock := main.get_node("World/Obstacles/Rock1") as Obstacle
	_place(b, g, rock.global_position.x - 20.0, 3.3)
	b.vel.x = 150.0
	for i in 30:
		b._physics_process(1.0 / 60.0)
	check(main.state == main.State.FAILED, "半径 3.3 で岩にぶつかっても とけない")


func _place(b: Snowball, g: Ground, x: float, r: float) -> void:
	b.controlled = true
	b.invincible = 0.0
	b.freeze = 0.0
	b.area = r * r
	b.radius = r
	b.position = Vector2(x, g.height_at(x) - r)
	b.vel = Vector2.ZERO
	b.on_ground = true


func _finish() -> bool:
	for l in log_lines:
		print(l)
	if errors.is_empty():
		print("smoke: OK (%d フレーム、確かめた条件 %d 個)" % [frame, checks] if checks > 0 else "smoke: 未確認（条件 0 個）")
	else:
		for e in errors:
			printerr("smoke: NG ", e)
		print("smoke: NG (%d 件、確かめた条件 %d 個)" % [errors.size(), checks])
	quit(0 if errors.is_empty() else 1)
	return true
