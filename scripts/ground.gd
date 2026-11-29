@tool
class_name Ground
extends Node2D
## 坂の地面。形は子の Line2D「Surface」の点で決める（エディタで点を動かせば坂が変わる）。
## 雪・土・氷の区間は子の「Zones」の下の SurfaceZone で決める（置いた x から width ぶん）。
## 塗りは地層の帯（地表からの深さで色を決める）を多角形で描く。ディザは使わない。

const BANDS := [  # [深さの始まり, 色]。地表からの深さで帯の色が変わる
	[0, Color("#faebe6")],
	[3, Color("#e0ccc8")],
	[7, Color("#a5cdcc")],
	[18, Color("#70a2ae")],
	[40, Color("#467895")],
	[90, Color("#33506a")],
]
const BOTTOM := 1600.0  # 地表からこの深さまで塗る（画面の下に空が見えないように）
const STEP := 2.0  # 多角形の点の間かく
const CHUNK := 256.0  # 多角形を分ける幅（大きな多角形の三角形分割を避ける）

var _xs: PackedFloat32Array = []
var _ys: PackedFloat32Array = []
var _zones: Array = []  # [x0, x1, kind]
var _sig := ""


func _enter_tree() -> void:
	add_to_group("ground")


## node と同じシーン（同じ owner）の地面を返す。やり直しの瞬間に古いシーンの地面を掴まないように
static func of(node: Node) -> Ground:
	if not node.is_inside_tree():
		return null
	for g in node.get_tree().get_nodes_in_group("ground"):
		if g.owner == node.owner and not g.is_queued_for_deletion():
			return g as Ground
	return null


func _ready() -> void:
	rebuild()
	var surf := get_node_or_null("Surface") as Line2D
	if surf and not Engine.is_editor_hint():
		surf.visible = false  # ゲームの中では塗りの帯だけを見せる（エディタでは点を動かす目安に見える）


func _process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		return
	var s := _signature()
	if s != _sig:  # エディタで点や区間を動かしたら描き直す
		rebuild()


func _signature() -> String:
	var surf := get_node_or_null("Surface") as Line2D
	var parts: Array[String] = []
	if surf:
		parts.append(str(surf.points.size()) + str(surf.points))
	var zones := get_node_or_null("Zones")
	if zones:
		for z in zones.get_children():
			if z is SurfaceZone:
				parts.append("%s|%s|%s" % [z.position.x, z.width, z.kind])
	return ":".join(parts)


func rebuild() -> void:
	_sig = _signature()
	_xs.clear()
	_ys.clear()
	var surf := get_node_or_null("Surface") as Line2D
	if surf:
		var pts := Array(surf.points)
		pts.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
		for p: Vector2 in pts:
			_xs.append(p.x + surf.position.x)
			_ys.append(p.y + surf.position.y)
	_zones.clear()
	var zones := get_node_or_null("Zones")
	if zones:
		for z in zones.get_children():
			if z is SurfaceZone:
				_zones.append([z.position.x, z.position.x + z.width, z.kind])
	queue_redraw()


func start_x() -> float:
	return _xs[0] if _xs.size() > 0 else 0.0


func end_x() -> float:
	return _xs[_xs.size() - 1] if _xs.size() > 0 else 0.0


## x での地表の高さ（Ground の座標）
func height_at(x: float) -> float:
	var n := _xs.size()
	if n == 0:
		return 0.0
	if x <= _xs[0]:
		return _ys[0]
	if x >= _xs[n - 1]:
		return _ys[n - 1]
	var lo := 0
	var hi := n - 1
	while hi - lo > 1:
		var mid := (lo + hi) >> 1
		if _xs[mid] <= x:
			lo = mid
		else:
			hi = mid
	var t := (x - _xs[lo]) / maxf(_xs[hi] - _xs[lo], 0.001)
	return lerpf(_ys[lo], _ys[hi], t)


## 傾き（dy/dx。右へ下る坂が正）
func slope_at(x: float) -> float:
	return (height_at(x + 3.0) - height_at(x - 3.0)) / 6.0


## x の地表の種類（SurfaceZone.Kind）。区間が無ければ雪
func kind_at(x: float) -> int:
	for z: Array in _zones:
		if x >= z[0] and x < z[1]:
			return z[2]
	return SurfaceZone.Kind.SNOW


func _draw() -> void:
	if _xs.size() < 2:
		return
	var x0 := floorf(start_x())
	var x1 := ceilf(end_x())
	var cx := x0
	while cx < x1:
		var cx1 := minf(cx + CHUNK, x1)
		for i in BANDS.size():
			var d0: float = BANDS[i][0]
			var d1: float = BANDS[i + 1][0] if i + 1 < BANDS.size() else BOTTOM
			_band(cx, cx1, d0, d1, BANDS[i][1])
		cx = cx1
	# 土と氷の区間は、地表の近くの帯を塗り替える
	for z: Array in _zones:
		var a := maxf(z[0], x0)
		var b := minf(z[1], x1)
		if b <= a:
			continue
		match z[2]:
			SurfaceZone.Kind.DIRT:
				_band(a, b, 0, 2, Color("#917863"))
				_band(a, b, 2, 6, Color("#76553f"))
				_band(a, b, 6, 11, Color("#54382f"))
				_dirt_marks(a, b)
			SurfaceZone.Kind.ICE:
				_band(a, b, 0, 1, Color("#faebe6"))
				_band(a, b, 1, 5, Color("#70a2ae"))
				_band(a, b, 5, 7, Color("#a5cdcc"))
				_ice_marks(a, b)


func _band(a: float, b: float, d0: float, d1: float, col: Color) -> void:
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	var x := a
	while true:
		var h := roundf(height_at(x))
		top.append(Vector2(x, h + d0))
		bottom.append(Vector2(x, h + d1))
		if x >= b:
			break
		x = minf(x + STEP, b)
	bottom.reverse()
	draw_colored_polygon(top + bottom, col)


func _dirt_marks(a: float, b: float) -> void:
	# 土の上に残った小石（理由のある模様だけ置く）
	var x := a + 5.0
	while x < b - 3.0:
		var h := roundf(height_at(x))
		draw_rect(Rect2(roundf(x), h + 1, 2, 1), Color("#54382f"))
		x += 13.0 + fmod(x * 7.31, 9.0)


func _ice_marks(a: float, b: float) -> void:
	# 氷のつや（斜めの光の筋）
	var x := a + 4.0
	while x < b - 6.0:
		var h := roundf(height_at(x))
		draw_rect(Rect2(roundf(x), h + 2, 3, 1), Color("#a5cdcc"))
		x += 21.0
