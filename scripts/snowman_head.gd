@tool
class_name SnowmanHead
extends Node2D
## ゴールで雪玉の上に落ちてくる、雪だるまの頭。拾った物で顔ができる。
## coal が 2 つで両目（1 つなら片目）、carrot で鼻、bucket で帽子。

signal landed

@export var radius := 6.0:
	set(v):
		radius = v
		queue_redraw()

var face: Array[String] = []  ## 拾った物の名前
var falling := false
var land_y := 0.0
var vy := 0.0
var squash := 0.0
var _tex := {}


func drop(from: Vector2, to_y: float, r: float, items: Array[String]) -> void:
	position = from
	land_y = to_y
	radius = r
	face = items
	vy = 0.0
	falling = true
	visible = true


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not falling:
		squash = maxf(squash - delta * 4.0, 0.0)
		queue_redraw()
		return
	vy += 520.0 * delta
	position.y += vy * delta
	if position.y >= land_y:
		position.y = land_y
		falling = false
		squash = 1.0
		landed.emit()
	queue_redraw()


func _item(item_name: String) -> Texture2D:
	if not _tex.has(item_name):
		_tex[item_name] = load("res://sprites/items/%s.aseprite" % item_name)
	return _tex[item_name]


func _draw() -> void:
	var r := maxi(2, roundi(radius))
	var sq := roundi(squash * 2.0)
	# 円（雪玉と同じ塗り分け。着地の瞬間だけ少しつぶれる）
	for y in range(-r, r):
		for x in range(-r, r):
			var p := Vector2(x + 0.5, y + 0.5) / float(r)
			if p.length() > 1.0:
				continue
			var lit := p.dot(Vector2(-0.55, -0.83))
			var col := Color("#faebe6")
			if p.length() > 0.82 and lit < -0.15:
				col = Color("#70a2ae")
			elif lit < -0.12:
				col = Color("#a5cdcc")
			draw_rect(Rect2(x, y + (sq if y < 0 else 0), 1, 1), col)
	if falling:
		return
	var coal := face.count("coal")
	var ey := -roundi(r * 0.25)
	var ex := maxi(2, roundi(r * 0.38))
	if coal >= 1:
		var t := _item("coal")
		draw_texture(t, Vector2(-ex - 1, ey - 1))
	if coal >= 2:
		var t := _item("coal")
		draw_texture(t, Vector2(ex - 2, ey - 1))
	if face.has("carrot"):
		draw_texture(_item("carrot"), Vector2(0, ey + 3))
	# 口（石炭が 3 つ以上なら、残りで笑った口）
	for i in clampi(coal - 2, 0, 3):
		draw_rect(Rect2(-2 + i * 2, ey + 6 + (1 if i == 1 else 0), 1, 1), Color("#281d2a"))
	if face.has("bucket"):
		var b := _item("bucket")
		draw_texture(b, Vector2(-roundi(b.get_size().x / 2.0), -r - b.get_size().y + 2 + sq))
