extends SceneTree
## 画面を PNG に撮る（ウィンドウ付きで実行する。--headless では絵が出ない）
## 実行: <Godot> --path <プロジェクト> --fixed-fps 60 -s res://tests/screenshot.gd -- <出力フォルダの絶対パス>
## 自動操縦（smoke と同じ: → を押し続け、こわせない物の手前で跳ぶ）で走り、決めたフレームと結果の画面を撮る。
## 粒の飛び方に乱数を使うので、visual_diff の基準はまだ作っていない

const SHOTS := {30: "start", 240: "early", 700: "ice", 1260: "bridge", 1700: "bigtree", 2250: "slope"}

var main: Node
var frame := 0
var out := "user://"
var result_frames := 0


func _initialize() -> void:
	seed(1)
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var path: String = ProjectSettings.get_setting("application/run/main_scene", "")
	main = (load(path) as PackedScene).instantiate()
	root.add_child(main)


func _autopilot(b: Snowball) -> Dictionary:
	var ahead := maxf(b.vel.x, 60.0) * 0.32 + b.radius + 6.0
	var jump := false
	for n in main.get_tree().get_nodes_in_group("obstacles"):
		var ob := n as Obstacle
		if ob.done or not ob.visible:
			continue
		var dx := ob.hit_rect().position.x - (b.global_position.x + b.radius)
		if dx < -4.0 or dx > ahead:
			continue
		if ob.kind == Obstacle.Kind.WALL or (ob.kind == Obstacle.Kind.SMASH and b.radius < ob.need) \
				or (ob.kind == Obstacle.Kind.BRIDGE and b.radius > 10.5):
			jump = true
	if b.on_ground and b._jump_held:
		jump = false
	return {"right": true, "left": false, "jump": jump}


func _shot(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))


func _process(_delta: float) -> bool:
	frame += 1
	var b := main.get_node("World/Snowball") as Snowball
	if frame == 40:
		main.start()
	if b.controlled:
		b.auto_input = _autopilot(b)
	if SHOTS.has(frame):
		_shot(SHOTS[frame])
	if main.state == main.State.RESULT:
		result_frames += 1
		if result_frames == 100:
			_shot("result")
			quit(0)
	if frame > 60 * 100:
		quit(1)
	return false
