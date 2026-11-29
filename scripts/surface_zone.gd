@tool
class_name SurfaceZone
extends Node2D
## 地表の種類の区間。置いた x から width ぶんが、この種類になる（y は使わない。エディタでは地表に合わせる）
## 雪: 転がると大きくなる / 土: 小さくなる・遅くなる / 氷: 大きさは変わらず、よくすべる

enum Kind { SNOW, DIRT, ICE }

@export var kind: Kind = Kind.DIRT:
	set(v):
		kind = v
		queue_redraw()
@export var width := 96.0:
	set(v):
		width = maxf(v, 4.0)
		queue_redraw()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		var g := Ground.of(self)
		if g:
			var y := roundf(g.height_at(position.x))
			if position.y != y:
				position.y = y
		queue_redraw()


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	# エディタだけ: 区間の幅を枠で見せる（色は種類ごと）
	var col := Color(0.6, 0.4, 0.25) if kind == Kind.DIRT else (Color(0.3, 0.6, 0.8) if kind == Kind.ICE else Color(1, 1, 1))
	draw_rect(Rect2(0, -24, width, 28), col, false, 1.0)
	draw_string(ThemeDB.fallback_font, Vector2(2, -27), ["SNOW", "DIRT", "ICE"][kind], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)
