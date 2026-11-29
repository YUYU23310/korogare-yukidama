class_name Fx
extends Node2D
## 実行中に増える演出（雪の粒・かけら・得点の数字）をまとめて描く係。シーンに 1 つ置く。
## 粒は正方形・半透明なし。

var _parts: Array = []  # {p, v, life, max, col, size, grav}
var _texts: Array = []  # {p, text, life, col}
var _font: Font


func _ready() -> void:
	var ls := load("res://ui/hud_label.tres") as LabelSettings
	_font = ls.font if ls else ThemeDB.fallback_font
	z_index = 20


func burst(at: Vector2, colors: PackedColorArray, count: int, speed: float, up := 0.6) -> void:
	for i in count:
		var a := randf_range(PI * (1.0 + 0.5 * (1.0 - up)), TAU - PI * 0.5 * (1.0 - up))
		var s := randf_range(speed * 0.4, speed)
		_parts.append({
			"p": at + Vector2(randf_range(-3, 3), randf_range(-3, 3)),
			"v": Vector2(cos(a), sin(a)) * s,
			"life": randf_range(0.4, 0.9), "max": 0.9,
			"col": colors[randi() % colors.size()] if colors.size() > 0 else Color.WHITE,
			"size": 2.0 if randf() < 0.35 else 1.0, "grav": 380.0,
		})


## 転がるときに後ろへ跳ねる雪
func spray(at: Vector2, vx: float, col: Color) -> void:
	_parts.append({
		"p": at, "v": Vector2(-vx * randf_range(0.15, 0.4), randf_range(-70, -25)),
		"life": randf_range(0.2, 0.45), "max": 0.45, "col": col, "size": 1.0, "grav": 300.0,
	})


func popup(at: Vector2, text: String, col := Color("#fff0a5")) -> void:
	_texts.append({"p": at, "text": text, "life": 0.9, "col": col})


func _process(delta: float) -> void:
	for i in range(_parts.size() - 1, -1, -1):
		var q: Dictionary = _parts[i]
		q["life"] -= delta
		if q["life"] <= 0.0:
			_parts.remove_at(i)
			continue
		q["v"].y += q["grav"] * delta
		q["p"] += q["v"] * delta
	for i in range(_texts.size() - 1, -1, -1):
		var t: Dictionary = _texts[i]
		t["life"] -= delta
		if t["life"] <= 0.0:
			_texts.remove_at(i)
			continue
		t["p"].y -= 22.0 * delta
	queue_redraw()


func _draw() -> void:
	for q: Dictionary in _parts:
		var s: float = q["size"]
		draw_rect(Rect2((q["p"] as Vector2).round(), Vector2(s, s)), q["col"])
	for t: Dictionary in _texts:
		var p := (t["p"] as Vector2).round()
		var w := _font.get_string_size(t["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		p.x -= roundf(w / 2.0)
		draw_string(_font, p + Vector2(1, 1), t["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#281d2a"))
		draw_string(_font, p, t["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, t["col"])
