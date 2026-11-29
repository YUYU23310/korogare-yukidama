class_name FollowCamera
extends Camera2D
## 雪玉を追うカメラ。進む向きの先を広く見せ、位置は整数にそろえる。揺れ（shake）も持つ。

@export var target_path: NodePath
@export var look_ahead := 96.0  ## 玉より右をどれだけ見せるか
@export var look_up := 14.0
@export var follow := 7.0  ## 追いつく速さ

var trauma := 0.0
var finish_offset := 0.0  ## 0 でないとき、玉から右へこれだけずらして固定する（ゴールのあと。左に雪だるま、右に結果）
var _pos := Vector2.ZERO
var _target: Node2D


func _ready() -> void:
	_target = get_node_or_null(target_path) as Node2D
	if _target:
		_pos = _target.global_position + Vector2(look_ahead, -look_up)
	global_position = _pos.round()


func snap_now() -> void:
	if _target:
		_pos = _target.global_position + Vector2(look_ahead, -look_up)


func shake(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func _process(delta: float) -> void:
	if _target == null:
		return
	var sb := _target as Snowball
	var ahead := look_ahead
	if finish_offset != 0.0:
		ahead = finish_offset
	elif sb:
		ahead = look_ahead * clampf(sb.vel.x / 160.0, 0.2, 1.0) + 10.0
	var want := _target.global_position + Vector2(ahead, -look_up)
	_pos = _pos.lerp(want, 1.0 - exp(-follow * delta))
	# 縦は遅れすぎると玉が画面の外へ出るので、離れすぎたら詰める
	_pos.y = clampf(_pos.y, want.y - 50.0, want.y + 40.0)
	trauma = maxf(trauma - delta * 1.6, 0.0)
	var s := trauma * trauma * 6.0
	var off := Vector2(randf_range(-s, s), randf_range(-s, s))
	global_position = (_pos + off).round()
