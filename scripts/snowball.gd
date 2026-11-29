@tool
class_name Snowball
extends Node2D
## 転がる雪玉。大きさは面積（半径の 2 乗）で持つ。
## 地面を転がるだけで面積が少しずつ増える（雪でも氷でも。2026-11-29 ユーザーの指示）。土の上では減る。空中では変わらない。
## 大きいほど速く走れて物をこわせるが、跳ぶ高さは低くなる。
## 絵は半径ごとに作った円の画像（左上から光、右下に影）と、転がりに合わせて回る雪のかたまり・くっついた物。

signal smashed(ob: Obstacle)
signal absorbed(ob: Obstacle)
signal bonked(ob: Obstacle)
signal collected(ob: Obstacle)
signal landed(fall_speed: float)
signal jumped
signal melted

const GRAVITY := 460.0
const MIN_R := 3.0  ## これより小さくなると とけてなくなる
const MAX_R := 32.0

@export var start_radius := 6.0:
	set(v):
		start_radius = v
		area = v * v
		queue_redraw()
@export var grow_roll := 0.11  ## 雪・氷の上で 1 ドット転がるごとに増える面積
@export var shrink_dirt := 0.55  ## 土の上で 1 ドット転がるごとに減る面積
@export var dirt_floor_r := 6.0  ## 土の上ではこの半径より小さくならない（土を転がり切っても とけない）
@export var push_accel := 70.0  ## → を押したときの加速
@export var brake_accel := 170.0  ## ← を押したときの減速
@export var jump_base := 236.0  ## 跳ぶ初速（半径 0 のとき）
@export var jump_per_r := 2.6  ## 半径 1 ドットごとに跳ぶ初速が減る量
@export var bonk_keep := 0.7  ## ごつんで残る面積の割合

var area := 36.0
var radius := 6.0
var vel := Vector2.ZERO
var on_ground := true
var controlled := false  ## false の間は入力を受けない（始まる前・ゴールのあと）
var auto_input := {}  ## テスト用: {"right": bool, "left": bool, "jump": bool} を入れると入力の代わりになる
var invincible := 0.0
var spin := 0.0  ## 転がった角度
var freeze := 0.0  ## ヒットストップの残り（秒）
var items: Array = []  ## くっついた物 [{"tex": Texture2D, "ang": float, "name": String}]
var hidden_items := false

var _air_time := 0.0
var _jump_buffer := 0.0
var _jump_held := false
var _ground: Ground
var _cache := {}  # 半径 → ImageTexture
var _lumps: Array = []  # 回る雪のかたまり [角度, 中心からの割合, 色]


func _ready() -> void:
	area = start_radius * start_radius
	radius = start_radius
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 9:
		_lumps.append([rng.randf() * TAU, rng.randf_range(0.35, 0.85), Color("#a5cdcc") if i % 3 else Color("#e0ccc8")])
	_ground = Ground.of(self)
	if _ground:
		position.y = _ground.height_at(position.x) - radius


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		if _ground == null:
			_ground = Ground.of(self)
		if _ground:
			position.y = roundf(_ground.height_at(position.x) - start_radius)
		return
	if _ground == null or not is_instance_valid(_ground):
		_ground = Ground.of(self)
	if freeze > 0.0:
		freeze -= delta
		return
	invincible = maxf(invincible - delta, 0.0)
	_move(delta)
	_collide()
	queue_redraw()


func _pressed(action: String) -> bool:
	if auto_input.has(action):
		return auto_input[action]
	return Input.is_action_pressed({"right": "move_right", "left": "move_left", "jump": "jump"}[action])


func _move(delta: float) -> void:
	var g := _ground
	if g == null:
		return
	var right := controlled and _pressed("right")
	var left := controlled and _pressed("left")
	var jump := controlled and _pressed("jump")
	if jump and not _jump_held:
		_jump_buffer = 0.12
	_jump_held = jump
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)

	var kind := g.kind_at(position.x)
	var slope := g.slope_at(position.x)
	var vmax := 150.0 + radius * 3.2
	if on_ground:
		_air_time = 0.0
		var sin_t := slope / sqrt(1.0 + slope * slope)
		vel.x += GRAVITY * sin_t * delta
		var drag := 0.30
		if kind == SurfaceZone.Kind.DIRT:
			drag = 1.1
		elif kind == SurfaceZone.Kind.ICE:
			drag = 0.04
			vmax += 50.0
		vel.x -= vel.x * drag * delta
	else:
		_air_time += delta
	if right:
		vel.x += push_accel * delta
	if left:
		vel.x -= brake_accel * delta
	vel.x = clampf(vel.x, -90.0, vmax)

	# 跳ぶ（地面を離れて少しの間も跳べる。押した少し前の入力も受ける）
	if _jump_buffer > 0.0 and (on_ground or _air_time < 0.09):
		vel.y = -maxf(jump_base - jump_per_r * radius, 120.0)
		on_ground = false
		_air_time = 1.0
		_jump_buffer = 0.0
		jumped.emit()
	if not jump and vel.y < -70.0 and not on_ground:
		vel.y *= 0.55  # 早く離すと低く跳ぶ

	var dx := vel.x * delta
	position.x += dx
	spin += dx / maxf(radius, 1.0)

	# 大きさ（地面の上だけ）
	if on_ground and controlled:
		if kind != SurfaceZone.Kind.DIRT:
			set_area(area + grow_roll * absf(dx))
		elif kind == SurfaceZone.Kind.DIRT and area > dirt_floor_r * dirt_floor_r:
			set_area(maxf(area - shrink_dirt * absf(dx), dirt_floor_r * dirt_floor_r))

	# 縦の動き: 地面に着いていれば坂に沿う。坂が急に下がると空中へ飛び出す
	var floor_y := g.height_at(position.x) - radius
	if on_ground:
		var follow_vy := vel.x * g.slope_at(position.x)
		vel.y += GRAVITY * delta
		var next_y := position.y + vel.y * delta
		if next_y >= floor_y - 1.5:
			position.y = floor_y
			vel.y = follow_vy
		else:
			position.y = next_y
			on_ground = false
	else:
		vel.y += GRAVITY * delta
		position.y += vel.y * delta
		if position.y >= floor_y:
			var fall := vel.y - vel.x * g.slope_at(position.x)
			position.y = floor_y
			vel.y = vel.x * g.slope_at(position.x)
			on_ground = true
			landed.emit(fall)


func set_area(a: float) -> void:
	area = clampf(a, 0.0, MAX_R * MAX_R)
	var old := radius
	radius = sqrt(area)
	if on_ground and _ground:
		position.y -= radius - old  # 地面に着いたまま大きさが変わる
	if radius < MIN_R and controlled:
		controlled = false
		melted.emit()


func _collide() -> void:
	if not controlled:
		return
	for node in get_tree().get_nodes_in_group("obstacles"):
		var ob := node as Obstacle
		if ob == null or ob.done or not ob.visible or ob.owner != owner:
			continue
		if absf(ob.global_position.x - global_position.x) > 80.0:
			continue
		if not ob.touches(global_position, radius):
			continue
		match ob.kind:
			Obstacle.Kind.ITEM:
				ob.done = true
				items.append({"tex": ob.sprite.texture, "ang": -spin + PI * 0.5 + items.size() * 0.9, "name": ob.item})
				collected.emit(ob)
			Obstacle.Kind.ABSORB:
				ob.done = true
				set_area(area + ob.area_delta)
				absorbed.emit(ob)
			Obstacle.Kind.SMASH:
				if radius >= ob.need:
					ob.done = true
					set_area(area + ob.area_delta)
					smashed.emit(ob)
				elif invincible <= 0.0:
					_bonk(ob)
			_:
				if invincible <= 0.0:
					_bonk(ob)


func _bonk(ob: Obstacle) -> void:
	ob.done = true  # 一度ぶつかった物は、そのあと押しのけて通れる（同じ物に何度もぶつかって とけないように）
	set_area(area * bonk_keep)
	vel.x = -maxf(70.0, vel.x * 0.35)
	if on_ground:
		vel.y = -90.0
		on_ground = false
	invincible = 0.9
	bonked.emit(ob)


# --- 描画 ---------------------------------------------------------------

func _disc(r: int) -> ImageTexture:
	if _cache.has(r):
		return _cache[r]
	var d := r * 2
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var light := Vector2(-0.55, -0.83)
	for y in d:
		for x in d:
			var p := Vector2(x + 0.5 - r, y + 0.5 - r) / float(r)
			var l := p.length()
			if l > 1.0:
				continue
			var lit := p.dot(light)
			var col := Color("#faebe6")
			if l > 0.82 and lit < -0.15:
				col = Color("#70a2ae")
			elif lit < -0.12:
				col = Color("#a5cdcc")
			elif lit < 0.12 and l > 0.6:
				col = Color("#e0ccc8")
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_cache[r] = tex
	return tex


func _draw() -> void:
	var r := maxi(1, roundi(start_radius if Engine.is_editor_hint() else radius))
	if invincible > 0.0 and int(invincible * 20.0) % 2 == 0:
		return  # ごつんの直後は点滅
	draw_texture(_disc(r), Vector2(-r, -r))
	var sp := 0.0 if Engine.is_editor_hint() else spin
	for l: Array in _lumps:
		var a: float = l[0] + sp
		var frac: float = l[1]
		var p: Vector2 = Vector2(cos(a), sin(a)) * frac * (r - 1)
		var lit: float = p.normalized().dot(Vector2(-0.55, -0.83))
		draw_rect(Rect2(p.round(), Vector2(1, 1)), Color("#70a2ae") if lit < 0.0 else l[2])
	if hidden_items:
		return
	for it: Dictionary in items:
		var a: float = it["ang"] + sp
		var dir := Vector2(cos(a), sin(a))
		var tex: Texture2D = it["tex"]
		var p := dir * (r - 1.5) - tex.get_size() / 2.0
		draw_texture(tex, p.round())
