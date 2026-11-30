class_name ChickenArt
extends RefCounted

## 咯咯农场 · 程序化美术
## 全部图像在启动时用 Image 画出来（原创），不加载任何外部贴图/模型。
## 尺寸：鸡 5×4 帧 @64px；怪 3×4 帧 @80px；首领 4 帧 @192px；背景 1280×720。

const CHICKEN_CELL := 64
const CHICKEN_COLS := 4
const CHICKEN_ROWS := 5
const MONSTER_CELL := 80
const MONSTER_COLS := 4
const MONSTER_ROWS := 3
const BOSS_CELL := 192
const BOSS_FRAMES := 4
const ICON := 32
const ICON_COUNT := 8

const OUTLINE := Color(0.16, 0.12, 0.09, 1.0)
const CREAM := Color(0.98, 0.93, 0.82, 1.0)
const BEAK := Color(0.95, 0.62, 0.18, 1.0)
const COMB := Color(0.86, 0.27, 0.22, 1.0)
const FOOT := Color(0.83, 0.48, 0.17, 1.0)


static func _img(w: int, h: int) -> Image:
	return Image.create(w, h, false, Image.FORMAT_RGBA8)


static func _tex(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)


static func _ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
	if rx <= 0.0 or ry <= 0.0:
		return
	var x0 := maxi(0, int(floor(cx - rx)))
	var x1 := mini(img.get_width() - 1, int(ceil(cx + rx)))
	var y0 := maxi(0, int(floor(cy - ry)))
	var y1 := mini(img.get_height() - 1, int(ceil(cy + ry)))
	var irx := 1.0 / (rx * rx)
	var iry := 1.0 / (ry * ry)
	for y in range(y0, y1 + 1):
		var dy := float(y) - cy
		for x in range(x0, x1 + 1):
			var dx := float(x) - cx
			if dx * dx * irx + dy * dy * iry <= 1.0:
				img.set_pixel(x, y, col)


static func _circle(img: Image, cx: float, cy: float, r: float, col: Color) -> void:
	_ellipse(img, cx, cy, r, r, col)


static func _rect(img: Image, x: float, y: float, w: float, h: float, col: Color) -> void:
	var r := Rect2i(int(round(x)), int(round(y)), int(round(w)), int(round(h)))
	r = r.intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	if r.size.x > 0 and r.size.y > 0:
		img.fill_rect(r, col)


static func _blend_pixel(img: Image, x: int, y: int, col: Color) -> void:
	var base := img.get_pixel(x, y)
	var a := col.a
	img.set_pixel(x, y, Color(
		base.r + (col.r - base.r) * a,
		base.g + (col.g - base.g) * a,
		base.b + (col.b - base.b) * a,
		maxf(base.a, a)))


static func _blend_rect(img: Image, x: float, y: float, w: float, h: float, col: Color) -> void:
	var x0 := maxi(0, int(round(x)))
	var x1 := mini(img.get_width() - 1, int(round(x + w)) - 1)
	var y0 := maxi(0, int(round(y)))
	var y1 := mini(img.get_height() - 1, int(round(y + h)) - 1)
	for yy in range(y0, y1 + 1):
		for xx in range(x0, x1 + 1):
			_blend_pixel(img, xx, yy, col)


static func _blend_ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
	if rx <= 0.0 or ry <= 0.0:
		return
	var x0 := maxi(0, int(floor(cx - rx)))
	var x1 := mini(img.get_width() - 1, int(ceil(cx + rx)))
	var y0 := maxi(0, int(floor(cy - ry)))
	var y1 := mini(img.get_height() - 1, int(ceil(cy + ry)))
	var irx := 1.0 / (rx * rx)
	var iry := 1.0 / (ry * ry)
	for y in range(y0, y1 + 1):
		var dy := float(y) - cy
		for x in range(x0, x1 + 1):
			var dx := float(x) - cx
			if dx * dx * irx + dy * dy * iry <= 1.0:
				_blend_pixel(img, x, y, col)


static func _line(img: Image, a: Vector2, b: Vector2, width: float, col: Color) -> void:
	var dist := a.distance_to(b)
	var steps := maxi(1, int(ceil(dist)))
	var r := maxf(0.6, width * 0.5)
	for i in steps + 1:
		var p := a.lerp(b, float(i) / float(steps))
		_circle(img, p.x, p.y, r, col)


static func _tri(img: Image, a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	var minx := maxi(0, int(floor(minf(a.x, minf(b.x, c.x)))))
	var maxx := mini(img.get_width() - 1, int(ceil(maxf(a.x, maxf(b.x, c.x)))))
	var miny := maxi(0, int(floor(minf(a.y, minf(b.y, c.y)))))
	var maxy := mini(img.get_height() - 1, int(ceil(maxf(a.y, maxf(b.y, c.y)))))
	for y in range(miny, maxy + 1):
		for x in range(minx, maxx + 1):
			var p := Vector2(float(x) + 0.5, float(y) + 0.5)
			var d1 := (p - a).cross(b - a)
			var d2 := (p - b).cross(c - b)
			var d3 := (p - c).cross(a - c)
			if (d1 >= 0.0 and d2 >= 0.0 and d3 >= 0.0) or (d1 <= 0.0 and d2 <= 0.0 and d3 <= 0.0):
				img.set_pixel(x, y, col)


static func _rgba(hex: String, a: float = 1.0) -> Color:
	var c := Color(hex)
	c.a = a
	return c


static func _downscale(img: Image, w: int, h: int) -> Image:
	img.resize(w, h, Image.INTERPOLATE_LANCZOS)
	return img


# ————————————————————————————— 鸡图集 —————————————————————————————

static func build_chicken_atlas() -> ImageTexture:
	var s := 2
	var w := CHICKEN_CELL * CHICKEN_COLS * s
	var h := CHICKEN_CELL * CHICKEN_ROWS * s
	var img := _img(w, h)
	var type_ids := ["iron", "pecker", "slinger", "healer", "bomber"]
	for row in type_ids.size():
		for frame in CHICKEN_COLS:
			_draw_chicken(img, row, frame, type_ids[row], s)
	_downscale(img, CHICKEN_CELL * CHICKEN_COLS, CHICKEN_CELL * CHICKEN_ROWS)
	return _tex(img)


static func _draw_chicken(img: Image, row: int, frame: int, type_id: String, s: int) -> void:
	var ox := float(CHICKEN_CELL * s * frame)
	var oy := float(CHICKEN_CELL * s * row)
	var cx := ox + 64.0 * s * 0.5
	var cy := oy + 78.0 * s * 0.5
	var lean := 0.0
	var head_drop := 0.0
	var wing_up := 0.0
	var tilt := 0.0
	var eye_mode := 0
	if frame == 1:
		head_drop = 5.0
		lean = 1.5
	elif frame == 2:
		lean = 5.0
		wing_up = 1.0
		eye_mode = 1
	elif frame == 3:
		tilt = -0.18
		wing_up = 1.0
		eye_mode = 2
	var body_rx := 18.0
	var body_ry := 15.5
	var body_c := Vector2(cx - 2.0 + lean, cy + 2.0)
	if type_id == "iron":
		body_rx = 20.0
		body_ry = 17.0
	elif type_id == "pecker":
		body_rx = 16.0
		body_ry = 14.0
	elif type_id == "slinger":
		body_rx = 16.5
		body_ry = 14.5
	elif type_id == "bomber":
		body_rx = 19.0
		body_ry = 17.0
	var head_c := Vector2(cx + 13.0 + lean * 1.4, cy - 16.0 + head_drop)
	var head_r := 12.0
	if type_id == "iron":
		head_r = 12.5
	elif type_id == "bomber":
		head_r = 12.0
	var col_body := CREAM
	var col_accent := Color("#c4783a")
	if type_id == "iron":
		col_body = Color("#d9dedf")
		col_accent = Color("#7d8b92")
	elif type_id == "pecker":
		col_body = Color("#f6dcae")
		col_accent = Color("#cf7a33")
	elif type_id == "slinger":
		col_body = Color("#f9edc4")
		col_accent = Color("#b98b2e")
	elif type_id == "healer":
		col_body = Color("#edf2d8")
		col_accent = Color("#5f9a45")
	elif type_id == "bomber":
		col_body = Color("#f4c9a5")
		col_accent = Color("#c4472f")
	# 轮廓（先画大一圈的深色，再填色）
	_ellipse(img, body_c.x + 1, body_c.y + 2, body_rx + 1.7, body_ry + 1.7, OUTLINE)
	_ellipse(img, body_c.x, body_c.y, body_rx, body_ry, col_body)
	_ellipse(img, body_c.x - body_rx * 0.25, body_c.y + body_ry * 0.35, body_rx * 0.62, body_ry * 0.55,
		col_accent.darkened(0.05))
	# 尾巴
	var tail_base := Vector2(body_c.x - body_rx + 2, body_c.y - 4)
	_tri(img, tail_base, tail_base + Vector2(-15, -10), tail_base + Vector2(-2, 7), OUTLINE)
	_tri(img, tail_base + Vector2(1, 0), tail_base + Vector2(-11, -7), tail_base + Vector2(-1, 5),
		col_body.darkened(0.04))
	# 腿
	var leg_x: Array[float] = [body_c.x - 7.0, body_c.x + 6.0]
	var leg_y := body_c.y + body_ry - 2.0
	var leg_len := 11.0
	if frame == 1:
		leg_len = 9.0
	elif frame == 2:
		leg_len = 13.0
	for lx in leg_x:
		_line(img, Vector2(lx, leg_y), Vector2(lx + lean * 0.6, leg_y + leg_len), 2.2, OUTLINE)
		_line(img, Vector2(lx + lean * 0.6, leg_y + leg_len),
			Vector2(lx - 3.0 + lean * 0.6, leg_y + leg_len + 2.0), 1.6, FOOT)
		_line(img, Vector2(lx + lean * 0.6, leg_y + leg_len),
			Vector2(lx + 3.0 + lean * 0.6, leg_y + leg_len + 2.0), 1.6, FOOT)
	# 头
	_ellipse(img, head_c.x + 0.5, head_c.y - 0.5, head_r + 1.6, head_r + 1.6, OUTLINE)
	_ellipse(img, head_c.x, head_c.y, head_r, head_r, col_body)
	# 鸡冠
	_circle(img, head_c.x - 4.0, head_c.y - head_r - 2.0, 4.0, OUTLINE)
	_circle(img, head_c.x + 1.0, head_c.y - head_r - 4.0, 4.6, OUTLINE)
	_circle(img, head_c.x + 6.0, head_c.y - head_r - 1.5, 3.7, OUTLINE)
	_circle(img, head_c.x - 4.0, head_c.y - head_r - 2.0, 3.0, COMB)
	_circle(img, head_c.x + 1.0, head_c.y - head_r - 4.0, 3.6, COMB)
	_circle(img, head_c.x + 6.0, head_c.y - head_r - 1.5, 2.8, COMB)
	# 喙
	var beak_y := head_c.y + 2.0
	if frame == 1:
		beak_y += 3.0
	var beak_open := 2.0 if frame == 2 else 0.0
	_tri(img, Vector2(head_c.x + head_r - 1, beak_y - 3 - beak_open),
		Vector2(head_c.x + head_r + 11, beak_y + beak_open),
		Vector2(head_c.x + head_r - 2, beak_y + 5 + beak_open), OUTLINE)
	_tri(img, Vector2(head_c.x + head_r, beak_y - 2 - beak_open),
		Vector2(head_c.x + head_r + 8, beak_y + beak_open),
		Vector2(head_c.x + head_r - 1, beak_y + 3 + beak_open), BEAK)
	# 眼睛
	var eye_p := Vector2(head_c.x + 6.0, head_c.y - 4.0)
	if eye_mode == 2:
		_line(img, eye_p + Vector2(-3, -3), eye_p + Vector2(3, 3), 1.4, OUTLINE)
		_line(img, eye_p + Vector2(-3, 3), eye_p + Vector2(3, -3), 1.4, OUTLINE)
	elif eye_mode == 1:
		_ellipse(img, eye_p.x, eye_p.y, 2.0, 3.0, OUTLINE)
		_circle(img, eye_p.x + 0.7, eye_p.y - 1.1, 0.8, Color.WHITE)
	else:
		_circle(img, eye_p.x, eye_p.y, 2.7, OUTLINE)
		_circle(img, eye_p.x + 0.9, eye_p.y - 1.0, 0.9, Color.WHITE)
	# 翅膀
	var wing_c := Vector2(body_c.x - 4.0, body_c.y + 1.0)
	if wing_up > 0.0:
		wing_c = Vector2(body_c.x - 1.0, body_c.y - 7.0)
	_ellipse(img, wing_c.x, wing_c.y, 10.5, 7.0, OUTLINE)
	_ellipse(img, wing_c.x, wing_c.y, 9.0, 5.7, col_body.darkened(0.08))
	_line(img, wing_c + Vector2(-6, 1), wing_c + Vector2(4, 2), 1.2, OUTLINE)
	# 类型配件
	if type_id == "iron":
		# 铁盔 + 小盾
		_ellipse(img, head_c.x, head_c.y - 9.0, head_r + 1.0, head_r * 0.62, OUTLINE)
		_ellipse(img, head_c.x, head_c.y - 9.6, head_r - 0.6, head_r * 0.52, Color("#aab6bb"))
		_rect(img, head_c.x - 2, head_c.y - 15.0, 4.0, 6.0, Color("#8b979c"))
		_ellipse(img, body_c.x - 16.0, body_c.y + 4.0, 8.5, 11.0, OUTLINE)
		_ellipse(img, body_c.x - 16.0, body_c.y + 4.0, 6.8, 9.2, Color("#b9a06a"))
		_circle(img, body_c.x - 16.0, body_c.y + 4.0, 2.6, Color("#6f5a35"))
	elif type_id == "pecker":
		_line(img, head_c + Vector2(-9, -7), head_c + Vector2(-19, -11), 2.4, OUTLINE)
		_line(img, head_c + Vector2(-9, -7), head_c + Vector2(-19, -11), 1.2, Color("#d94b3f"))
		_line(img, head_c + Vector2(9, -9), head_c + Vector2(13, -14), 2.0, OUTLINE)
		_line(img, head_c + Vector2(9, -9), head_c + Vector2(13, -14), 1.0, Color("#d94b3f"))
	elif type_id == "slinger":
		# 草帽
		_ellipse(img, head_c.x, head_c.y - 8.5, 17.0, 5.2, OUTLINE)
		_ellipse(img, head_c.x, head_c.y - 9.2, 15.6, 4.2, Color("#e3bf5f"))
		_ellipse(img, head_c.x, head_c.y - 12.0, 7.8, 4.8, Color("#edd083"))
		# 弹弓
		var grip := Vector2(body_c.x + 15.0, body_c.y + 4.0)
		_line(img, grip, grip + Vector2(3, -13), 1.8, OUTLINE)
		_line(img, grip + Vector2(3, -13), grip + Vector2(-3, -19), 1.4, Color("#8a5a2b"))
		_line(img, grip + Vector2(3, -13), grip + Vector2(9, -19), 1.4, Color("#8a5a2b"))
		_line(img, grip + Vector2(-3, -19), grip + Vector2(9, -19), 0.9, Color("#4a3222"))
	elif type_id == "healer":
		# 叶子 + 药袋
		_line(img, head_c + Vector2(-1, -10), head_c + Vector2(1, -17), 1.4, OUTLINE)
		_ellipse(img, head_c.x + 4.0, head_c.y - 18.0, 4.8, 2.4, OUTLINE)
		_ellipse(img, head_c.x + 4.0, head_c.y - 18.4, 3.8, 1.7, Color("#6fae4d"))
		_ellipse(img, head_c.x - 4.0, head_c.y - 17.0, 3.6, 2.0, Color("#6fae4d"))
		_ellipse(img, body_c.x + 9.0, body_c.y + 7.0, 6.0, 7.0, OUTLINE)
		_ellipse(img, body_c.x + 9.0, body_c.y + 7.0, 4.8, 5.8, Color("#f4f0dc"))
		_rect(img, body_c.x + 8.0, body_c.y + 3.5, 2.0, 7.0, Color("#5f9a45"))
		_rect(img, body_c.x + 5.5, body_c.y + 6.0, 7.0, 2.0, Color("#5f9a45"))
	elif type_id == "bomber":
		# 引线 + 炸药蛋
		_line(img, head_c + Vector2(-2, -11), head_c + Vector2(-6, -19), 1.6, OUTLINE)
		_circle(img, head_c.x - 7.0, head_c.y - 20.0, 3.4, Color("#ffd166"))
		_circle(img, head_c.x - 7.0, head_c.y - 20.0, 1.9, Color("#ff8c42"))
		_ellipse(img, body_c.x + 14.0, body_c.y + 8.0, 7.5, 9.0, OUTLINE)
		_ellipse(img, body_c.x + 14.0, body_c.y + 8.0, 6.2, 7.8, Color("#fff3dc"))
		_ellipse(img, body_c.x + 14.0, body_c.y + 8.0, 6.2, 2.2, Color("#d94b3f"))
		_circle(img, body_c.x + 14.0, body_c.y + 3.0, 1.5, OUTLINE)
	# 受击小汗滴
	if frame == 3:
		_ellipse(img, head_c.x + 14.0, head_c.y - 11.0, 2.3, 3.6, Color("#8fd3ff"))


# ————————————————————————————— 魔物图集 —————————————————————————————

static func build_monster_atlas() -> ImageTexture:
	var s := 2
	var w := MONSTER_CELL * MONSTER_COLS * s
	var h := MONSTER_CELL * MONSTER_ROWS * s
	var img := _img(w, h)
	for row in MONSTER_ROWS:
		for frame in MONSTER_COLS:
			_draw_monster(img, row, frame, s)
	_downscale(img, MONSTER_CELL * MONSTER_COLS, MONSTER_CELL * MONSTER_ROWS)
	return _tex(img)


static func _draw_monster(img: Image, row: int, frame: int, s: int) -> void:
	var ox := float(MONSTER_CELL * s * frame)
	var oy := float(MONSTER_CELL * s * row)
	var cx := ox + 58.0 * s
	var cy := oy + 56.0 * s
	var bob := 0.0
	var lean := 0.0
	if frame == 1:
		bob = -2.0
	elif frame == 2:
		lean = 5.0
	elif frame == 3:
		lean = -4.0
	if row == 0:
		_draw_slime(img, Vector2(cx, cy), frame, s)
	elif row == 1:
		_draw_fang(img, Vector2(cx + lean, cy + bob), frame, s)
	else:
		_draw_golem(img, Vector2(cx + lean, cy + bob), frame, s)


static func _draw_slime(img: Image, c: Vector2, frame: int, s: int) -> void:
	var squash := 1.0
	if frame == 1:
		squash = 0.82
	elif frame == 2:
		squash = 1.12
	elif frame == 3:
		squash = 0.9
	var rx := 22.0 * s
	var ry := 17.0 * s * squash
	var base := Color("#7fa84c")
	_ellipse(img, c.x + 1.5 * s, c.y + ry * 0.4, rx + 2.0 * s, ry + 2.0 * s, OUTLINE)
	_ellipse(img, c.x, c.y, rx, ry, base)
	_ellipse(img, c.x - rx * 0.2, c.y - ry * 0.4, rx * 0.55, ry * 0.42, Color("#a9c96a"))
	# 眼睛
	_circle(img, c.x + 5.0 * s, c.y - 2.0 * s, 5.0 * s, OUTLINE)
	_circle(img, c.x + 13.0 * s, c.y - 4.0 * s, 3.6 * s, OUTLINE)
	_circle(img, c.x + 6.0 * s, c.y - 3.0 * s, 2.2 * s, Color("#ffe27a"))
	_circle(img, c.x + 13.5 * s, c.y - 4.5 * s, 1.7 * s, Color("#ffe27a"))
	# 嘴
	if frame == 2:
		_ellipse(img, c.x + 16.0 * s, c.y + 8.0 * s, 6.0 * s, 4.0 * s, OUTLINE)
		_ellipse(img, c.x + 16.0 * s, c.y + 8.5 * s, 4.4 * s, 2.6 * s, Color("#5e2b2b"))
	else:
		_line(img, Vector2(c.x + 9.0 * s, c.y + 9.0 * s),
			Vector2(c.x + 18.0 * s, c.y + 9.0 * s), 1.6 * s, OUTLINE)
	# 小气泡
	_circle(img, c.x - 16.0 * s, c.y + 8.0 * s, 2.2 * s, Color("#b7d48a"))
	_circle(img, c.x - 10.0 * s, c.y + 12.0 * s, 1.4 * s, Color("#b7d48a"))


static func _draw_fang(img: Image, c: Vector2, frame: int, s: int) -> void:
	var body := Color("#8b6f92")
	var belly := Color("#c6b2c8")
	var leg := Vector2(0, 0)
	if frame == 1:
		leg = Vector2(3, -2)
	elif frame == 2:
		leg = Vector2(7, -1)
	# 身体
	_ellipse(img, c.x, c.y + 3.0 * s, 24.0 * s, 15.0 * s, OUTLINE)
	_ellipse(img, c.x, c.y + 3.0 * s, 22.0 * s, 13.0 * s, body)
	_ellipse(img, c.x - 3.0 * s, c.y + 8.0 * s, 14.0 * s, 7.0 * s, belly)
	# 腿
	for k in 2:
		var lx := c.x - 12.0 * s + k * 24.0 * s + leg.x * s * (1 if k == 0 else -1)
		_line(img, Vector2(lx, c.y + 14.0 * s), Vector2(lx, c.y + 24.0 * s), 3.0 * s, OUTLINE)
		_line(img, Vector2(lx, c.y + 24.0 * s), Vector2(lx - 5.0 * s, c.y + 27.0 * s), 2.2 * s, OUTLINE)
	# 头
	var head := Vector2(c.x + 20.0 * s, c.y - 8.0 * s)
	_ellipse(img, head.x, head.y, 13.0 * s, 11.0 * s, OUTLINE)
	_ellipse(img, head.x, head.y, 11.0 * s, 9.0 * s, body)
	# 耳朵
	_tri(img, head + Vector2(-4, -8) * s, head + Vector2(2, -20) * s, head + Vector2(6, -7) * s, OUTLINE)
	_tri(img, head + Vector2(-3, -9) * s, head + Vector2(2, -17) * s, head + Vector2(5, -8) * s, belly)
	# 眼睛/嘴
	_circle(img, head.x + 4.0 * s, head.y - 2.0 * s, 2.7 * s, Color("#ffd23f"))
	_circle(img, head.x + 4.5 * s, head.y - 2.0 * s, 1.2 * s, OUTLINE)
	_tri(img, head + Vector2(6, 6) * s, head + Vector2(14, 8) * s, head + Vector2(8, 12) * s, Color("#4a2a2a"))
	# 獠牙
	_tri(img, head + Vector2(5, 10) * s, head + Vector2(8, 16) * s, head + Vector2(9, 9) * s, Color("#fff6e0"))
	_tri(img, head + Vector2(11, 9) * s, head + Vector2(14, 15) * s, head + Vector2(15, 8) * s, Color("#fff6e0"))
	# 背刺
	_tri(img, c + Vector2(-10, -8) * s, c + Vector2(-4, -17) * s, c + Vector2(2, -7) * s, OUTLINE)
	_tri(img, c + Vector2(2, -9) * s, c + Vector2(8, -17) * s, c + Vector2(12, -7) * s, OUTLINE)


static func _draw_golem(img: Image, c: Vector2, frame: int, s: int) -> void:
	var body := Color("#8f7f6b")
	var rock := Color("#b1a18a")
	var arm_off := 0.0
	if frame == 2:
		arm_off = -9.0
	# 身体
	_ellipse(img, c.x, c.y + 6.0 * s, 28.0 * s, 24.0 * s, OUTLINE)
	_ellipse(img, c.x, c.y + 6.0 * s, 25.5 * s, 21.5 * s, body)
	# 石块纹理
	_tri(img, c + Vector2(-18, -2) * s, c + Vector2(-6, -12) * s, c + Vector2(-4, 4) * s, rock)
	_tri(img, c + Vector2(2, 10) * s, c + Vector2(14, 2) * s, c + Vector2(18, 14) * s, rock)
	_tri(img, c + Vector2(-16, 12) * s, c + Vector2(-6, 8) * s, c + Vector2(-10, 20) * s, rock.darkened(0.1))
	# 腿
	for k in 2:
		var lx := c.x - 14.0 * s + k * 28.0 * s
		_rect(img, lx - 6.0 * s, c.y + 22.0 * s, 12.0 * s, 14.0 * s, OUTLINE)
		_rect(img, lx - 4.5 * s, c.y + 23.0 * s, 9.0 * s, 11.0 * s, body.darkened(0.1))
	# 手臂
	_line(img, c + Vector2(-24, 0) * s, c + Vector2(-34, 14 + arm_off) * s, 8.0 * s, OUTLINE)
	_line(img, c + Vector2(-24, 0) * s, c + Vector2(-34, 14 + arm_off) * s, 6.0 * s, body)
	_ellipse(img, c.x - 35.0 * s, c.y + (16 + arm_off) * s, 8.0 * s, 7.0 * s, OUTLINE)
	_line(img, c + Vector2(24, 0) * s, c + Vector2(34, 12 - arm_off) * s, 8.0 * s, OUTLINE)
	_line(img, c + Vector2(24, 0) * s, c + Vector2(34, 12 - arm_off) * s, 6.0 * s, body)
	_ellipse(img, c.x + 35.0 * s, c.y + (14 - arm_off) * s, 8.0 * s, 7.0 * s, OUTLINE)
	# 头/独眼
	var head := Vector2(c.x + 3.0 * s, c.y - 22.0 * s)
	_ellipse(img, head.x, head.y, 15.0 * s, 12.0 * s, OUTLINE)
	_ellipse(img, head.x, head.y, 13.0 * s, 10.0 * s, rock)
	_circle(img, head.x + 3.0 * s, head.y - 1.0 * s, 6.5 * s, OUTLINE)
	_circle(img, head.x + 3.0 * s, head.y - 1.0 * s, 5.0 * s, Color("#ffb03a"))
	_circle(img, head.x + 5.0 * s, head.y - 2.5 * s, 2.2 * s, Color("#3a2418"))
	# 裂纹
	_line(img, head + Vector2(-10, -6) * s, head + Vector2(-3, 2) * s, 1.2 * s, OUTLINE)
	_line(img, head + Vector2(8, 6) * s, head + Vector2(12, 9) * s, 1.2 * s, OUTLINE)


# ————————————————————————————— 首领 —————————————————————————————

static func build_boss_sheet() -> ImageTexture:
	var s := 2
	var img := _img(BOSS_CELL * BOSS_FRAMES * s, BOSS_CELL * s)
	for frame in BOSS_FRAMES:
		_draw_boss(img, frame, s)
	_downscale(img, BOSS_CELL * BOSS_FRAMES, BOSS_CELL)
	return _tex(img)


static func _draw_boss(img: Image, frame: int, s: int) -> void:
	var ox := float(BOSS_CELL * s * frame)
	var cx := ox + 92.0 * s
	var cy := 112.0 * s
	var lean := 0.0
	var arm := 0.0
	if frame == 1:
		lean = 3.0
	elif frame == 2:
		lean = 6.0
		arm = -1.0
	elif frame == 3:
		lean = -6.0
	var body := Color("#7f5238")
	var belly := Color("#c98a55")
	var horn := Color("#f0dfb7")
	# 躯干
	_ellipse(img, cx + 1.0 * s, cy + 4.0 * s, 50.0 * s, 46.0 * s, OUTLINE)
	_ellipse(img, cx, cy + 2.0 * s, 46.0 * s, 42.0 * s, body)
	_ellipse(img, cx - 8.0 * s, cy + 14.0 * s, 28.0 * s, 24.0 * s, belly)
	# 腿
	for k in 2:
		var lx := cx - 24.0 * s + k * 50.0 * s
		_line(img, Vector2(lx, cy + 36.0 * s), Vector2(lx + lean * s, cy + 68.0 * s), 13.0 * s, OUTLINE)
		_line(img, Vector2(lx, cy + 36.0 * s), Vector2(lx + lean * s, cy + 68.0 * s), 9.0 * s, body)
		_ellipse(img, lx + lean * s, cy + 72.0 * s, 12.0 * s, 6.0 * s, OUTLINE)
	# 手臂/巨锤
	var shoulder := Vector2(cx + 36.0 * s, cy - 10.0 * s)
	var hand := shoulder + Vector2(24.0 * s, (30.0 + arm * 26.0) * s)
	_line(img, shoulder, hand, 12.0 * s, OUTLINE)
	_line(img, shoulder, hand, 8.0 * s, body)
	_circle(img, hand.x, hand.y, 13.0 * s, OUTLINE)
	_circle(img, hand.x, hand.y, 10.0 * s, Color("#6b4a35"))
	# 头
	var head := Vector2(cx + 14.0 * s + lean * s, cy - 52.0 * s)
	_ellipse(img, head.x, head.y, 32.0 * s, 28.0 * s, OUTLINE)
	_ellipse(img, head.x, head.y, 29.0 * s, 25.0 * s, body)
	# 角
	_tri(img, head + Vector2(-20, -18) * s, head + Vector2(-38, -40) * s, head + Vector2(-8, -24) * s, horn)
	_tri(img, head + Vector2(-18, -20) * s, head + Vector2(-32, -36) * s, head + Vector2(-10, -22) * s, horn.darkened(0.15))
	_tri(img, head + Vector2(20, -18) * s, head + Vector2(38, -40) * s, head + Vector2(8, -24) * s, horn)
	_tri(img, head + Vector2(18, -20) * s, head + Vector2(32, -36) * s, head + Vector2(10, -22) * s, horn.darkened(0.15))
	# 眼
	_circle(img, head.x - 9.0 * s, head.y - 2.0 * s, 5.4 * s, OUTLINE)
	_circle(img, head.x + 11.0 * s, head.y - 2.0 * s, 5.4 * s, OUTLINE)
	_circle(img, head.x - 9.0 * s, head.y - 2.0 * s, 3.8 * s, Color("#ffd23f"))
	_circle(img, head.x + 11.0 * s, head.y - 2.0 * s, 3.8 * s, Color("#ffd23f"))
	_circle(img, head.x - 8.0 * s, head.y - 2.0 * s, 1.5 * s, Color("#2a1b14"))
	_circle(img, head.x + 12.0 * s, head.y - 2.0 * s, 1.5 * s, Color("#2a1b14"))
	# 嘴/獠牙
	_rect(img, head.x - 12.0 * s, head.y + 10.0 * s, 26.0 * s, 7.0 * s, Color("#3a2418"))
	_tri(img, head + Vector2(-11, 10) * s, head + Vector2(-7, 22) * s, head + Vector2(-3, 10) * s, horn)
	_tri(img, head + Vector2(11, 10) * s, head + Vector2(7, 22) * s, head + Vector2(3, 10) * s, horn)
	# 背刺
	for k in 3:
		var bx := cx - 24.0 * s + k * 22.0 * s
		_tri(img, Vector2(bx, cy - 30.0 * s), Vector2(bx + 10.0 * s, cy - 52.0 * s),
			Vector2(bx + 18.0 * s, cy - 26.0 * s), OUTLINE)
	# 受击
	if frame == 3:
		_circle(img, head.x + 22.0 * s, head.y - 22.0 * s, 4.0 * s, Color("#8fd3ff"))


# ————————————————————————————— 背景 —————————————————————————————

static func build_farm_bg() -> ImageTexture:
	var img := _img(1280, 720)
	# 天空渐变
	for y in 300:
		var t := float(y) / 300.0
		var c := Color("#9dd0df").lerp(Color("#ffe3b0"), pow(t, 0.8))
		_rect(img, 0, y, 1280, 1, c)
	# 太阳
	_circle(img, 1000, 128, 58, Color("#ffe6a8", 1.0))
	_circle(img, 1000, 128, 42, Color("#fff3c9", 1.0))
	# 云
	for cloud in [Vector3(250, 110, 1.0), Vector3(620, 70, 0.8), Vector3(850, 150, 0.6)]:
		var cx := float(cloud.x)
		var cy := float(cloud.y)
		var sc := float(cloud.z)
		_ellipse(img, cx, cy, 70 * sc, 22 * sc, Color(1, 0.98, 0.92, 1.0))
		_ellipse(img, cx - 40 * sc, cy + 6 * sc, 38 * sc, 16 * sc, Color(1, 0.98, 0.92, 1.0))
		_ellipse(img, cx + 44 * sc, cy + 8 * sc, 42 * sc, 15 * sc, Color(1, 0.98, 0.92, 1.0))
	# 远山
	_ellipse(img, 260, 330, 360, 150, Color("#9dbf7c"))
	_ellipse(img, 760, 340, 420, 160, Color("#8db36f"))
	_ellipse(img, 1180, 330, 360, 140, Color("#a6c887"))
	# 草地
	for y in range(280, 720):
		var t := float(y - 280) / 440.0
		var c := Color("#83bb55").lerp(Color("#578c3e"), t)
		_rect(img, 0, y, 1280, 1, c)
	# 草地纹理
	var rng := RandomNumberGenerator.new()
	rng.seed = 7712
	for i in 420:
		var x := rng.randf_range(0, 1280)
		var y := rng.randf_range(320, 716)
		var c := Color("#6fa348") if i % 3 else Color("#98c968")
		_line(img, Vector2(x, y), Vector2(x + rng.randf_range(-3, 3), y - rng.randf_range(4, 9)),
			1.2, Color(c, 0.65))
	for i in 70:
		var x := rng.randf_range(20, 1260)
		var y := rng.randf_range(350, 710)
		var petals: Array[Color] = [Color("#f2e06b"), Color("#f0a3b8"), Color("#f4f1e2")]
		_circle(img, x, y, 3.0, petals[i % 3])
		_circle(img, x, y, 1.2, Color("#e8b33a"))
	# 鸡舍（左侧视觉锚点）
	_draw_barn(img, Vector2(70, 210), 1.0)
	# 栅栏
	for i in 17:
		var x := 40.0 + i * 70.0
		_rect(img, x, 470, 6, 58, Color("#8a6136"))
		_rect(img, x, 470, 6, 6, Color("#c79a5b"))
	_line(img, Vector2(20, 488), Vector2(1270, 488), 5, Color("#a97c46"))
	_line(img, Vector2(20, 520), Vector2(1270, 520), 4, Color("#966c3d"))
	# 土路
	for i in 30:
		var x := 300.0 + i * 34.0
		var y := 610.0 - sin(float(i) * 0.3) * 18.0
		_ellipse(img, x, y, 34, 20, Color("#d2ad76"))
		_ellipse(img, x, y - 2, 26, 13, Color("#dfbf8c"))
	# 右侧树
	for tree in [Vector2(1130, 420), Vector2(1215, 470), Vector2(1050, 520)]:
		_rect(img, tree.x - 7, tree.y, 14, 90, Color("#6f4c2b"))
		_circle(img, tree.x - 24, tree.y - 10, 40, Color("#4f853f"))
		_circle(img, tree.x + 24, tree.y - 4, 36, Color("#5b9448"))
		_circle(img, tree.x, tree.y - 38, 44, Color("#6aa853"))
	# 前景草坡
	_ellipse(img, 640, 780, 780, 100, Color("#4f7f38"))
	return _tex(img)


static func _draw_barn(img: Image, p: Vector2, sc: float) -> void:
	var w := 250.0 * sc
	var h := 170.0 * sc
	var x := p.x
	var y := p.y
	# 墙
	_rect(img, x, y + 70, w, h, Color("#7d4630"))
	_rect(img, x + 8, y + 78, w - 16, h - 16, Color("#c0573f"))
	# 木板
	for i in 12:
		_rect(img, x + 12 + i * 19, y + 86, 2, h - 30, Color("#a84a36"))
	# 屋顶
	_tri(img, Vector2(x - 16, y + 76), Vector2(x + w * 0.5, y - 40), Vector2(x + w + 16, y + 76),
		Color("#5d3226"))
	_tri(img, Vector2(x + 4, y + 66), Vector2(x + w * 0.5, y - 26), Vector2(x + w - 4, y + 66),
		Color("#8a4634"))
	# 门
	_rect(img, x + w * 0.38, y + 150, w * 0.26, h - 40, Color("#4a2d1c"))
	_rect(img, x + w * 0.38 + 6, y + 158, w * 0.26 - 12, h - 52, Color("#6b3d26"))
	# 窗
	_rect(img, x + 30, y + 130, 48, 46, Color("#ffe6a8"))
	_rect(img, x + 30, y + 130, 48, 46, Color("#f6c76a"))
	_line(img, Vector2(x + 54, y + 132), Vector2(x + 54, y + 174), 3, Color("#8a4634"))
	_line(img, Vector2(x + 32, y + 153), Vector2(x + 76, y + 153), 3, Color("#8a4634"))
	# 白边
	_rect(img, x + 8, y + 78, w - 16, 5, Color("#f1e4cf"))
	# 草垛
	_ellipse(img, x + w - 26, y + h + 36, 38, 20, Color("#d9b25f"))
	_ellipse(img, x + w - 26, y + h + 30, 32, 15, Color("#e8ca7c"))


static func build_battle_bg() -> ImageTexture:
	var img := _img(1280, 720)
	# 草地底色
	for y in 720:
		var t := float(y) / 720.0
		var c := Color("#79ad4e").lerp(Color("#4c7a3b"), t * 0.55)
		_rect(img, 0, y, 1280, 1, c)
	# 左侧农场亮区
	_blend_ellipse(img, 180, 400, 420, 380, Color("#b5d98a", 0.25))
	# 右侧怪物林暗区
	for x in range(900, 1280):
		var t := float(x - 900) / 380.0
		_blend_rect(img, x, 0, 1, 720, Color("#1e2c1b", 0.15 + t * 0.30))
	# 土路（沿 PATH 画粗线）
	var path := ChickenData.PATH
	for i in path.size() - 1:
		var a: Vector2 = path[i]
		var b: Vector2 = path[i + 1]
		_line(img, a + Vector2(0, 4), b + Vector2(0, 4), 128, Color("#8e6b42"))
		_line(img, a, b, 112, Color("#c9a06a"))
		_line(img, a + Vector2(0, -12), b + Vector2(0, -12), 46, Color("#d9b57f"))
	# 路面石子与车辙
	var rng := RandomNumberGenerator.new()
	rng.seed = 9182
	for i in 120:
		var idx := rng.randi_range(0, path.size() - 2)
		var f := rng.randf()
		var a: Vector2 = path[idx]
		var b: Vector2 = path[idx + 1]
		var p: Vector2 = a.lerp(b, f)
		p.y += rng.randf_range(-46, 46)
		_circle(img, p.x, p.y, rng.randf_range(1.5, 4.0),
			Color("#a9855a") if i % 2 else Color("#e0c293"))
	# 草地纹理
	for i in 560:
		var x := rng.randf_range(0, 1280)
		var y := rng.randf_range(80, 700)
		if absf(y - _path_y_at(x)) < 66.0:
			continue
		var col := Color("#5f9447") if i % 3 else Color("#9ac765")
		_line(img, Vector2(x, y), Vector2(x + rng.randf_range(-3, 3), y - rng.randf_range(4, 10)),
			1.4, Color(col, 0.6))
	# 花
	for i in 60:
		var x := rng.randf_range(30, 1240)
		var y := rng.randf_range(120, 690)
		if absf(y - _path_y_at(x)) < 76.0:
			continue
		var petals: Array[Color] = [Color("#f3e06d"), Color("#f0a7bb"), Color("#f6f2e4")]
		_circle(img, x, y, 3.2, petals[i % 3])
		_circle(img, x, y, 1.2, Color("#d69d2f"))
	# 农场左侧栅栏与草垛
	for i in 7:
		var x := 20.0 + i * 46.0
		_rect(img, x, 590, 6, 52, Color("#8a6136"))
	_line(img, Vector2(10, 606), Vector2(300, 606), 5, Color("#a97c46"))
	_ellipse(img, 250, 640, 44, 24, Color("#d9b25f"))
	_ellipse(img, 250, 633, 36, 18, Color("#e8ca7c"))
	# 右侧林子
	for tree in [Vector2(1010, 190), Vector2(1130, 250), Vector2(1230, 170), Vector2(1070, 560), Vector2(1190, 610)]:
		_rect(img, tree.x - 8, tree.y, 16, 110, Color("#4b3424"))
		_circle(img, tree.x - 28, tree.y - 8, 44, Color("#2f4a2b"))
		_circle(img, tree.x + 26, tree.y - 2, 40, Color("#3a5a31"))
		_circle(img, tree.x, tree.y - 40, 46, Color("#44693a"))
	# 石头
	for rock in [Vector2(900, 620), Vector2(1180, 360), Vector2(760, 650)]:
		_ellipse(img, rock.x, rock.y, 26, 16, Color("#6f6a58"))
		_ellipse(img, rock.x - 4, rock.y - 4, 18, 10, Color("#938d76"))
	# 鸡舍（战争后方）
	_draw_barn(img, Vector2(26, 214), 0.9)
	# 左上/底部压暗，便于 HUD 阅读
	for i in 90:
		var a := float(i) / 90.0
		_blend_rect(img, 0, i, 1280, 1, Color(0.05, 0.07, 0.04, 0.55 * (1.0 - a)))
		_blend_rect(img, 0, 719 - i, 1280, 1, Color(0.05, 0.07, 0.04, 0.55 * (1.0 - a)))
	# 右侧怪物雾气
	for i in 40:
		_blend_ellipse(img, 1240 - i * 4, 360 + sin(i * 0.4) * 90, 80 - i, 40 - i * 0.5,
			Color(0.55, 0.65, 0.52, 0.035))
	return _tex(img)


static func _path_y_at(x: float) -> float:
	var path := ChickenData.PATH
	for i in path.size() - 1:
		var a: Vector2 = path[i]
		var b: Vector2 = path[i + 1]
		var x0 := minf(a.x, b.x)
		var x1 := maxf(a.x, b.x)
		if x >= x0 and x <= x1 and absf(b.x - a.x) > 0.01:
			var t := (x - a.x) / (b.x - a.x)
			return lerpf(a.y, b.y, t)
	return -999.0


# ————————————————————————————— 图标 —————————————————————————————

static func build_icons() -> ImageTexture:
	var s := 2
	var img := _img(ICON * ICON_COUNT * s, ICON * s)
	for i in ICON_COUNT:
		var ox := float(ICON * s * i)
		var c := Vector2(ox + ICON * s * 0.5, ICON * s * 0.5)
		match i:
			0:  # 谷粒
				_ellipse(img, c.x, c.y + 3, 8.0 * s, 11.0 * s, Color("#e8a33a"))
				for k in 3:
					_ellipse(img, c.x - 3.5 * s + k * 3.5 * s, c.y + 2.0 * s + k * 3.5 * s, 2.2 * s, 2.8 * s, Color("#f6cf6a"))
				_tri(img, c + Vector2(-6, -9) * s, c + Vector2(0, -16) * s, c + Vector2(6, -9) * s, Color("#6fae4d"))
			1:  # 心
				_circle(img, c.x - 5.0 * s, c.y - 2.0 * s, 7.0 * s, Color("#e05a4e"))
				_circle(img, c.x + 5.0 * s, c.y - 2.0 * s, 7.0 * s, Color("#e05a4e"))
				_tri(img, c + Vector2(-11, 1) * s, c + Vector2(11, 1) * s, c + Vector2(0, 12) * s, Color("#e05a4e"))
			2:  # 蛋
				_ellipse(img, c.x, c.y + 1, 9.0 * s, 12.0 * s, Color("#f7efd8"))
				_ellipse(img, c.x - 2.0 * s, c.y - 2.0 * s, 3.4 * s, 5.0 * s, Color.WHITE)
			3:  # 骷髅
				_circle(img, c.x, c.y - 2.0 * s, 9.0 * s, Color("#e8e2cf"))
				_rect(img, c.x - 5.0 * s, c.y + 4.0 * s, 10.0 * s, 5.0 * s, Color("#e8e2cf"))
				_circle(img, c.x - 3.4 * s, c.y - 3.0 * s, 2.2 * s, Color("#3a2a20"))
				_circle(img, c.x + 3.4 * s, c.y - 3.0 * s, 2.2 * s, Color("#3a2a20"))
			4:  # 旗
				_line(img, c + Vector2(-7, -12) * s, c + Vector2(-7, 12) * s, 2.2 * s, Color("#5a3a24"))
				_tri(img, c + Vector2(-6, -12) * s, c + Vector2(11, -7) * s, c + Vector2(-6, -1) * s, Color("#e05a4e"))
			5:  # 星
				_tri(img, c + Vector2(0, -12) * s, c + Vector2(3, -3) * s, c + Vector2(12, -3) * s, Color("#f6cf6a"))
				_tri(img, c + Vector2(0, -12) * s, c + Vector2(-8, 3) * s, c + Vector2(0, 2) * s, Color("#f6cf6a"))
				_tri(img, c + Vector2(0, 2) * s, c + Vector2(10, 8) * s, c + Vector2(-10, 8) * s, Color("#f6cf6a"))
			6:  # 羽毛
				_ellipse(img, c.x, c.y, 4.0 * s, 11.0 * s, Color("#f6ecda"))
				_line(img, c + Vector2(0, -9) * s, c + Vector2(0, 10) * s, 1.2 * s, Color("#b9a88c"))
			7:  # 爪印
				_circle(img, c.x, c.y + 3.0 * s, 5.0 * s, Color("#8a6a4a"))
				_circle(img, c.x - 6.0 * s, c.y - 4.0 * s, 3.0 * s, Color("#8a6a4a"))
				_circle(img, c.x, c.y - 7.0 * s, 3.0 * s, Color("#8a6a4a"))
				_circle(img, c.x + 6.0 * s, c.y - 4.0 * s, 3.0 * s, Color("#8a6a4a"))
	_downscale(img, ICON * ICON_COUNT, ICON)
	return _tex(img)
