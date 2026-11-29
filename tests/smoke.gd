extends SceneTree
## ヘッドレスでメインシーンを動かし、遊びの芯が成り立つかを確かめる（見た目と操作感は確かめられない）
## 実行: pwsh -NoProfile -File <リポジトリ>\tools\run-smoke.ps1 -Project <プロジェクトの絶対パス>
## 1. 自動操縦（→ を押し続け、こわせない物の手前で跳ぶ）でゴールまで行き、雪だるまになって結果が出る
## 2. 雪の上で大きくなる・土の上で小さくなる・氷の上では変わらない
## 3. 足りない大きさで柵にぶつかると「ごつん」で縮む。大きい玉は橋にぶつかる、小さい玉はくぐれる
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
			or (ob.kind == Obstacle.Kind.SMASH and b.radius < ob.need) \
			or (ob.kind == Obstacle.Kind.BRIDGE and b.radius > 10.5)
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
				main.start()
			if frame > 10:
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

	# 土で縮む・氷で変わらない（区間の頭に置いて 20 フレーム）
	for z in main.get_node("World/Ground/Zones").get_children():
		var zone := z as SurfaceZone
		_place(b, g, zone.position.x + 10.0, 14.0 if zone.kind == SurfaceZone.Kind.DIRT else 8.0)  # 氷 6 は橋の下なので小さい玉で
		b.vel.x = 120.0
		var a0 := b.area
		for i in 20:
			b._physics_process(1.0 / 60.0)
		if zone.kind == SurfaceZone.Kind.DIRT:
			check(b.area < a0 - 5.0, "土（%s）の上で小さくならない" % zone.name)
		else:
			check(absf(b.area - a0) < 0.01, "氷（%s）の上で大きさが変わった" % zone.name)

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

	# 橋: 大きい玉はぶつかる、小さい玉はくぐれる
	var bridge := main.get_node("World/Obstacles/LogBridge1") as Obstacle
	got_bonk[0] = false
	_place(b, g, bridge.global_position.x - 50.0, 16.0)
	b.vel.x = 150.0
	for i in 40:
		b._physics_process(1.0 / 60.0)
	check(got_bonk[0], "半径 16 で丸太の橋にぶつからない")
	got_bonk[0] = false
	_place(b, g, bridge.global_position.x - 50.0, 9.0)
	b.vel.x = 150.0
	for i in 40:
		b._physics_process(1.0 / 60.0)
	check(not got_bonk[0] and b.global_position.x > bridge.global_position.x + 20.0, "半径 9 で丸太の橋をくぐれない")

	# 橋の手前の土を転がり切れば、大きい玉でも 2 つの橋をくぐれる（跳ばない・→ を押し続ける）
	var dirt := main.get_node("World/Ground/Zones/Dirt3") as SurfaceZone
	var bridge2 := main.get_node("World/Obstacles/LogBridge2") as Obstacle
	for start_r in [17.0, 12.0, 8.0]:
		got_bonk[0] = false
		bridge.done = false
		bridge2.done = false
		_place(b, g, dirt.position.x - 10.0, start_r)
		b.vel.x = 160.0
		b.auto_input = {"right": true, "left": false, "jump": false}
		var min_r := 99.0
		for i in 400:
			b._physics_process(1.0 / 60.0)
			min_r = minf(min_r, b.radius)
			if b.global_position.x > bridge2.global_position.x + 40.0:
				break
		check(not got_bonk[0] and b.global_position.x > bridge2.global_position.x + 40.0,
			"半径 %d で橋の手前の土を転がり切っても、橋をくぐれない（x %d、半径 %.1f）" % [start_r, b.global_position.x, b.radius])
		check(min_r >= b.dirt_floor_r - 0.01 or start_r < b.dirt_floor_r, "土の上で半径 %.1f まで縮んだ（下限 %.1f）" % [min_r, b.dirt_floor_r])
		log_lines.append("  橋の前の土: 半径 %d → 橋の先で %.1f（いちばん小さく %.1f）" % [start_r, b.radius, min_r])
	b.auto_input = {"right": false, "left": false, "jump": false}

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
