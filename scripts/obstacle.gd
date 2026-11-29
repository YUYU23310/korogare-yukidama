@tool
class_name Obstacle
extends Node2D
## 坂の上の物（柵・木・岩・雪だるま・吹きだまり・丸太の橋・顔のパーツ）。
## 置いた位置の x で地表に吸い付く（float_height だけ浮かせる）。絵は子の Sprite2D（足元が原点）。
## ぶつかり方は kind で決まる:
##   SMASH  玉の半径が need 以上ならこわせる（area_delta だけ玉の面積が変わる）。足りなければ「ごつん」
##   ABSORB いつでも吸い込んで大きくなる（area_delta を足す）
##   WALL   こわせない（跳んでよける）
##   BRIDGE 上の丸太（絵の上から beam_rows 行）だけに当たる。大きい玉はくぐれない
##   ITEM   拾うと玉にくっつく（item = coal / carrot / bucket）

enum Kind { SMASH, ABSORB, WALL, BRIDGE, ITEM }

@export var kind: Kind = Kind.SMASH
@export var need := 7.0  ## SMASH: こわせる玉の半径（ドット）
@export var area_delta := 0.0  ## こわした・吸い込んだときに玉の面積（半径の 2 乗）に足す量
@export var points := 10
@export var item := ""  ## ITEM: coal / carrot / bucket
@export var float_height := 0.0:  ## 地表から浮かせる高さ（拾う物を岩の上の空中に置くなど）
	set(v):
		float_height = v
		_snap()
@export var sink := 1.0  ## 地表に埋める深さ（坂で足元が浮いて見えないように）
@export var beam_rows := 10  ## BRIDGE: 当たる丸太の行数
@export var inset := 2.0  ## 当たりを絵より内側に縮める量
@export var debris: PackedColorArray = []  ## こわれたときのかけらの色

var done := false  ## こわした・拾った（もう当たらない）

@onready var sprite: Sprite2D = $Sprite2D


func _enter_tree() -> void:
	add_to_group("obstacles")


func _ready() -> void:
	_snap()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		_snap()


func _snap() -> void:
	if not is_inside_tree():
		return
	var g := Ground.of(self)
	if g == null:
		return
	var y := roundf(g.height_at(position.x) + sink - float_height)
	if position.y != y:
		position.y = y


## 当たりの四角（世界の座標）
func hit_rect() -> Rect2:
	var spr := get_node_or_null("Sprite2D") as Sprite2D
	if spr == null or spr.texture == null:
		return Rect2(global_position - Vector2(4, 8), Vector2(8, 8))
	var sz := spr.texture.get_size()
	var top_left := global_position + spr.position + spr.offset - (sz / 2.0 if spr.centered else Vector2.ZERO)
	var r := Rect2(top_left, sz)
	if kind == Kind.BRIDGE:
		return Rect2(r.position.x, r.position.y, r.size.x, beam_rows)
	return r.grow(-inset)


## 玉（中心 c・半径 r）と重なっているか
func touches(c: Vector2, r: float) -> bool:
	var rect := hit_rect()
	var nearest := Vector2(clampf(c.x, rect.position.x, rect.end.x), clampf(c.y, rect.position.y, rect.end.y))
	return nearest.distance_squared_to(c) <= r * r
