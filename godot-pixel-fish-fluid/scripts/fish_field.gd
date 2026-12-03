extends Node2D

# 鱼群视图：单节点绘制所有鱼（阴影 → 身体 → 尾鳍/背鳍 → 眼睛），外加食物与取食亮点。
# 原创像素调色板；背鳍恒朝屏幕上方；浅水投影使用半透明暗色偏移剪影。
# 所有多边形都用显式三角形绘制，避免弯曲脊柱多边形的三角化失败。

const BODY_N := 7

var sim: RefCounted
var palettes := [
	{
		"outline": Color(0.16, 0.10, 0.15),
		"body": Color(1.0, 0.69, 0.30),
		"back": Color(0.85, 0.36, 0.22),
		"belly": Color(1.0, 0.90, 0.62),
		"fin": Color(0.93, 0.48, 0.25),
	},
	{
		"outline": Color(0.05, 0.16, 0.20),
		"body": Color(0.36, 0.84, 0.78),
		"back": Color(0.16, 0.55, 0.60),
		"belly": Color(0.78, 1.0, 0.94),
		"fin": Color(0.22, 0.66, 0.64),
	},
	{
		"outline": Color(0.09, 0.16, 0.10),
		"body": Color(0.62, 0.83, 0.42),
		"back": Color(0.31, 0.56, 0.28),
		"belly": Color(0.88, 0.96, 0.66),
		"fin": Color(0.42, 0.66, 0.32),
	},
	{
		"outline": Color(0.14, 0.10, 0.20),
		"body": Color(0.79, 0.65, 1.0),
		"back": Color(0.52, 0.38, 0.75),
		"belly": Color(0.93, 0.88, 1.0),
		"fin": Color(0.62, 0.48, 0.85),
	},
]


func set_sim(p_sim: RefCounted) -> void:
	sim = p_sim


func _draw() -> void:
	if sim == null:
		return
	# 先画全部浅水投影，避免压在别的鱼身上
	for f in sim.fish:
		_draw_shadow(f)
	for f in sim.fish:
		_draw_fish(f)
	for pellet in sim.food:
		_draw_pellet(pellet["pos"])
	for ev in sim.events:
		_draw_sparkle(ev)


func _draw_shadow(f: RefCounted) -> void:
	var alpha := 0.10 + 0.13 * clampf(f.pos.y / 360.0, 0.0, 1.0)
	var col := Color(0.02, 0.09, 0.11, alpha)
	var up := _screen_up(f.heading)
	var off := Vector2(2.6, 5.4)
	for i in range(1, BODY_N):
		var a: Vector2 = f.draw_spine[i - 1] + off
		var b: Vector2 = f.draw_spine[i] + off
		var wa: float = f.half_width(i - 1) * 0.9
		var wb: float = f.half_width(i) * 0.9
		_quad(a + up * wa, b + up * wb, b - up * wb, a - up * wa, col)


func _draw_fish(f: RefCounted) -> void:
	var pal: Dictionary = palettes[f.palette % palettes.size()]
	var up := _screen_up(f.heading)
	var tail: Vector2 = f.draw_spine[BODY_N - 1]
	var tail_prev: Vector2 = f.draw_spine[BODY_N - 2]
	var back_dir: Vector2 = (tail - tail_prev).normalized()
	var side: Vector2 = back_dir.orthogonal()

	var flap := sin(f.phase) * 2.4
	var fin_col: Color = pal["fin"]
	var fin_out: Color = pal["outline"]
	# 分叉尾鳍（两叶 + 缺口），竖直游动时也能看到横向摆尾
	var fin_len := 8.0 + absf(flap) * 0.4
	var spread := 3.6
	var t1: Vector2 = tail + back_dir * fin_len + side * (spread + flap)
	var t2: Vector2 = tail + back_dir * (fin_len * 0.82) - side * (spread - flap * 0.5)
	var notch: Vector2 = tail + back_dir * (fin_len * 0.48)
	_tri(tail + up * 2.6, t1 + side * 0.9, notch, fin_out)
	_tri(tail - up * 2.6, t2 - side * 0.9, notch, fin_out)
	_tri(tail + up * 1.8, t1, notch, fin_col)
	_tri(tail - up * 1.8, t2, notch, fin_col)

	# 背鳍（恒朝屏幕上方）
	var mid: Vector2 = f.draw_spine[3]
	var mid_up: Vector2 = mid + up * (f.half_width(3) + 5.4)
	_tri(f.draw_spine[2] + up * f.half_width(2), mid_up + Vector2(1.5, 0.0), f.draw_spine[4] + up * f.half_width(4), fin_col.darkened(0.18))

	# 胸鳍
	var p2: Vector2 = f.draw_spine[1]
	_tri(p2 - up * (f.half_width(1) * 0.4), p2 - up * (f.half_width(1) * 0.4) - side * 3.4 + back_dir * 1.6, p2 - up * (f.half_width(1) * 0.4) + back_dir * 3.0, fin_col.darkened(0.08))

	# 轮廓 + 身体：逐节四边条（全部拆成三角形），背/腹分色
	for i in range(1, BODY_N):
		var a: Vector2 = f.draw_spine[i - 1]
		var b: Vector2 = f.draw_spine[i]
		var wa: float = f.half_width(i - 1)
		var wb: float = f.half_width(i)
		var oa: Vector2 = a + up * (wa + 0.9)
		var ob: Vector2 = b + up * (wb + 0.9)
		var oa2: Vector2 = a - up * (wa + 0.9)
		var ob2: Vector2 = b - up * (wb + 0.9)
		_quad(oa, ob, ob2, oa2, fin_out)
		var mid_a: Vector2 = a + up * (wa * 0.15)
		var mid_b: Vector2 = b + up * (wb * 0.15)
		var ta: Vector2 = a + up * wa
		var tb: Vector2 = b + up * wb
		var ba: Vector2 = a - up * wa
		var bb: Vector2 = b - up * wb
		_quad(ta, tb, bb, ba, pal["body"])
		_quad(ta, tb, mid_b, mid_a, Color(pal["back"], 0.45))
		_quad(mid_a, mid_b, bb, ba, Color(pal["belly"], 0.55))

	# 眼睛：恒在上侧，朝向左右镜像
	var head: Vector2 = f.draw_spine[0]
	var face: Vector2 = (f.draw_spine[0] - f.draw_spine[1]).normalized()
	var eye: Vector2 = head + face * 1.0 + up * 1.15
	var eye_dir := 1.0 if face.x >= 0.0 else -1.0
	eye.x += eye_dir * 0.3
	draw_rect(Rect2((eye - Vector2(1.0, 1.0)).round(), Vector2(2.0, 2.0)), pal["outline"])
	draw_rect(Rect2((eye - Vector2(0.0, 0.6)).round(), Vector2(1.0, 1.0)), Color(1.0, 1.0, 0.95))

	# 嘴
	draw_rect(Rect2((head + face * 2.4 + up * 0.2).round() - Vector2(0.5, 0.5), Vector2(1.0, 1.0)), pal["outline"])


func _screen_up(heading: float) -> Vector2:
	var up := Vector2.from_angle(heading).orthogonal()
	if up.y > 0.0:
		up = -up
	return up


func _tri(a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	var pts := PackedVector2Array([a, b, c])
	var cols := PackedColorArray([col, col, col])
	draw_primitive(pts, cols, PackedVector2Array())


func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color) -> void:
	_tri(a, b, c, col)
	_tri(a, c, d, col)


func _draw_pellet(pos: Vector2) -> void:
	var p := pos.round()
	var col := Color(0.98, 0.83, 0.45)
	var out := Color(0.30, 0.20, 0.10)
	draw_rect(Rect2(p - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), out)
	draw_rect(Rect2(p - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), col)


func _draw_sparkle(ev: Dictionary) -> void:
	var ttl: float = float(ev["ttl"])
	var max_ttl: float = maxf(float(ev["max_ttl"]), 0.001)
	var k := clampf(ttl / max_ttl, 0.0, 1.0)
	var p: Vector2 = ev["pos"]
	var col := Color(1.0, 0.96, 0.72, k)
	var r := 2.0 + (1.0 - k) * 3.0
	draw_rect(Rect2((p - Vector2(r, 0.5)).round(), Vector2(r * 2.0, 1.0)), col)
	draw_rect(Rect2((p - Vector2(0.5, r)).round(), Vector2(1.0, r * 2.0)), col)
