class_name WaterLabArt
extends RefCounted

# 原创程序化像素美术：草地/沙岸/小路/远树背景、风车/小屋/树/芦苇/石头、
# 钓手角色帧、锦鲤帧、落叶、荷叶、夜灯 glow。
# 全部用 Image 逐像素绘制，运行时生成；除 Godot 外无第三方依赖。

const WORLD_W := 1280
const WORLD_H := 720
const INK := Color("#1b2a2b")
const INK_SOFT := Color("#223638")

const GRASS_DARK := Color("#2f6b3c")
const GRASS_MID := Color("#458c45")
const GRASS_LIGHT := Color("#5da64f")
const GRASS_HI := Color("#78b95c")
const SAND := Color("#e6d39a")
const SAND_DARK := Color("#cdb578")
const SAND_WET := Color("#9aa474")
const PATH := Color("#d9c184")
const PATH_DARK := Color("#b99e63")

const TREE_DARK := Color("#24512f")
const TREE_MID := Color("#3a773e")
const TREE_LIGHT := Color("#589d4a")
const TREE_HI := Color("#7cbe5d")
const TREE_SHADE := Color("#183a26")
const TRUNK := Color("#6a472c")
const TRUNK_DARK := Color("#49301f")

const STONE := Color("#d9d2b6")
const STONE_MID := Color("#b6ae91")
const STONE_DARK := Color("#8b8574")
const WOOD := Color("#8a5a34")
const WOOD_DARK := Color("#5c3a22")
const WOOD_LIGHT := Color("#b37a46")
const ROOF := Color("#3f6e8e")
const ROOF_DARK := Color("#2a4a63")
const ROOF_LIGHT := Color("#6693ad")
const WARM := Color("#ffd77a")


static func h01(x: float, y: float, seed := 0) -> float:
	var v := sin(x * 12.9898 + y * 78.233 + float(seed) * 37.719) * 43758.5453
	return v - floor(v)


static func new_image(w: int, h: int) -> Image:
	return Image.create(w, h, false, Image.FORMAT_RGBA8)


static func put(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


static func blend_px(img: Image, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	var base := img.get_pixel(x, y)
	var a := c.a
	var out := Color(
		base.r * (1.0 - a) + c.r * a,
		base.g * (1.0 - a) + c.g * a,
		base.b * (1.0 - a) + c.b * a,
		maxf(base.a, a))
	img.set_pixel(x, y, out)


static func fill_rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			put(img, xx, yy, c)


static func fill_ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	var x0 := int(floor(cx - rx))
	var x1 := int(ceil(cx + rx))
	var y0 := int(floor(cy - ry))
	var y1 := int(ceil(cy + ry))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dx := (float(x) + 0.5 - cx) / maxf(rx, 0.001)
			var dy := (float(y) + 0.5 - cy) / maxf(ry, 0.001)
			if dx * dx + dy * dy <= 1.0:
				put(img, x, y, c)


static func line(img: Image, x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	var dx := absi(x1 - x0)
	var dy := -absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx + dy
	var x := x0
	var y := y0
	while true:
		put(img, x, y, c)
		if x == x1 and y == y1:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			x += sx
		if e2 <= dx:
			err += dx
			y += sy


static func outline_opaque(img: Image, ink := INK) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var src := img.get_data()
	var opaque := PackedByteArray()
	opaque.resize(w * h)
	for i in w * h:
		opaque[i] = 1 if src[i * 4 + 3] > 8 else 0
	for y in h:
		for x in w:
			var i := y * w + x
			if opaque[i] == 1:
				continue
			var near := false
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					var nx := x + ox
					var ny := y + oy
					if nx < 0 or ny < 0 or nx >= w or ny >= h:
						continue
					if opaque[ny * w + nx] == 1:
						near = true
			if near:
				img.set_pixel(x, y, ink)


static func mask_ellipses(w: int, h: int, specs: Array) -> PackedByteArray:
	var mask := PackedByteArray()
	mask.resize(w * h)
	for s in specs:
		var cx: float = s[0]
		var cy: float = s[1]
		var rx: float = s[2]
		var ry: float = s[3]
		var x0 := int(floor(cx - rx))
		var x1 := int(ceil(cx + rx))
		var y0 := int(floor(cy - ry))
		var y1 := int(ceil(cy + ry))
		for y in range(maxi(0, y0), mini(h - 1, y1)):
			for x in range(maxi(0, x0), mini(w - 1, x1)):
				var dx := (float(x) + 0.5 - cx) / maxf(rx, 0.001)
				var dy := (float(y) + 0.5 - cy) / maxf(ry, 0.001)
				if dx * dx + dy * dy <= 1.0:
					mask[y * w + x] = 1
	return mask


static func fill_mask(img: Image, mask: PackedByteArray, c: Color) -> void:
	var w := img.get_width()
	for i in mask.size():
		if mask[i] == 1:
			img.set_pixel(i % w, i / w, c)


static func shade_mask(img: Image, mask: PackedByteArray, y_from: int, factor: float) -> void:
	var w := img.get_width()
	for i in mask.size():
		if mask[i] == 1:
			var x := i % w
			var y := i / w
			if y >= y_from:
				var base := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(base.r * factor, base.g * factor, base.b * factor, 1.0))


static func dither_mask(img: Image, mask: PackedByteArray, c: Color, chance: float, seed: int) -> void:
	var w := img.get_width()
	for i in mask.size():
		if mask[i] == 1:
			var x := i % w
			var y := i / w
			if h01(float(x), float(y), seed) < chance:
				img.set_pixel(x, y, c)


# ── 背景 ────────────────────────────────────────────────────────────────
static func build_ground(field: WaterField) -> Image:
	# 地面 921k 像素：PackedByteArray 直写 + 大形状内联写字节，避免逐像素函数调用。
	var base := Image.create(WORLD_W, WORLD_H, false, Image.FORMAT_RGBA8)
	base.fill(GRASS_MID)
	var data := base.get_data()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261204
	var w := WORLD_W
	var h := WORLD_H
	var gd := [int(GRASS_DARK.r * 255.0), int(GRASS_DARK.g * 255.0), int(GRASS_DARK.b * 255.0)]
	var gl := [int(GRASS_LIGHT.r * 255.0), int(GRASS_LIGHT.g * 255.0), int(GRASS_LIGHT.b * 255.0)]
	var gh := [int(GRASS_HI.r * 255.0), int(GRASS_HI.g * 255.0), int(GRASS_HI.b * 255.0)]
	var tm := [int(TREE_MID.r * 255.0), int(TREE_MID.g * 255.0), int(TREE_MID.b * 255.0)]

	# 草地大色块。
	for i in 34:
		var cx := rng.randf_range(0.0, w)
		var cy := rng.randf_range(0.0, h)
		var rx := rng.randf_range(24.0, 84.0)
		var ry := rng.randf_range(12.0, 44.0)
		var base_c := GRASS_DARK if rng.randf() < 0.5 else GRASS_LIGHT
		_raw_ellipse_blend(data, cx, cy, rx, ry, Color(base_c.r, base_c.g, base_c.b, 0.38))
	# 草地噪点（4px 网格，直接写字节）。
	for y in range(0, h, 4):
		for x in range(0, w, 4):
			var v := h01(float(x), float(y), 7)
			if v < 0.10:
				var i := (y * w + x) * 4
				data[i] = gd[0]
				data[i + 1] = gd[1]
				data[i + 2] = gd[2]
				data[i + 3] = 255
				var i2 := (y * w + mini(x + 1, w - 1)) * 4
				data[i2] = gd[0]
				data[i2 + 1] = gd[1]
				data[i2 + 2] = gd[2]
				data[i2 + 3] = 255
			elif v > 0.92:
				var i3 := (y * w + x) * 4
				data[i3] = gh[0]
				data[i3 + 1] = gh[1]
				data[i3 + 2] = gh[2]
				data[i3 + 3] = 255
	for i in 700:
		var x := rng.randi_range(0, w - 1)
		var y := rng.randi_range(0, h - 1)
		_raw_put(data, x, y, GRASS_HI if rng.randf() < 0.5 else GRASS_DARK)

	# 沙滩 / 湿沙：按 4px 块取离水距离，边缘用块哈希打碎；块内直接写 16 字节。
	var block := 4
	for cy in range(0, h / block):
		for cx in range(0, w / block):
			var p := Vector2((float(cx) + 0.5) * block, (float(cy) + 0.5) * block)
			var ld := field.land_dist_at(p)
			if ld > 7.6:
				continue
			var noise := h01(float(cx), float(cy), 31)
			var edge := ld + (noise - 0.5) * 1.4
			if edge > 7.6:
				continue
			var c := SAND
			if edge < 2.0:
				c = SAND_WET
			elif edge < 4.8 and noise < 0.35:
				c = SAND_DARK
			var cr := int(c.r * 255.0)
			var cg := int(c.g * 255.0)
			var cb := int(c.b * 255.0)
			for yy in block:
				var row := ((cy * block + yy) * w + cx * block) * 4
				for xx in block:
					var i := row + xx * 4
					data[i] = cr
					data[i + 1] = cg
					data[i + 2] = cb
					data[i + 3] = 255
	for cy in range(0, h / 2):
		for cx in range(0, w / 2):
			var p2 := Vector2((float(cx) + 0.5) * 2.0, (float(cy) + 0.5) * 2.0)
			var ld2 := field.land_dist_at(p2)
			if ld2 <= 7.6 or ld2 > 9.4:
				continue
			if h01(float(cx), float(cy), 43) > 0.32:
				continue
			var cr2 := int(SAND.r * 255.0)
			var cg2 := int(SAND.g * 255.0)
			var cb2 := int(SAND.b * 255.0)
			for yy in 2:
				var row3 := ((cy * 2 + yy) * w + cx * 2) * 4
				for xx in 2:
					var i3 := row3 + xx * 4
					data[i3] = cr2
					data[i3 + 1] = cg2
					data[i3 + 2] = cb2
					data[i3 + 3] = 255
	for i in 1600:
		var x := rng.randi_range(0, w - 1)
		var y := rng.randi_range(0, h - 1)
		if field.land_dist_at(Vector2(x, y)) > 9.4:
			continue
		var v2 := h01(float(x), float(y), 77)
		if v2 < 0.28:
			_raw_put(data, x, y, SAND_DARK)
		elif v2 > 0.88:
			_raw_put(data, x, y, SAND)

	# 小路：北侧到风车，再沿北岸去小屋（5×5 块、直接写字节）。
	var path_cols := [int(PATH.r * 255.0), int(PATH.g * 255.0), int(PATH.b * 255.0)]
	var path_pts: Array[Vector2] = []
	for i in 22:
		path_pts.append(Vector2(330.0 + 11.0 * sin(float(i) * 0.4), float(i) * 16.0))
	for x in range(330, 800, 12):
		var sy := field.shoreline_y_smooth(float(x))
		if sy < 0.0:
			continue
		path_pts.append(Vector2(float(x), sy - 20.0))
	for p in path_pts:
		var bx := int(p.x / 4.0)
		var by := int(p.y / 4.0)
		for oy in range(-3, 4):
			for ox in range(-3, 4):
				if ox * ox + oy * oy > 11:
					continue
				if h01(float(bx + ox), float(by + oy), 5) > 0.95:
					continue
				for yy in 4:
					var row2 := ((by + oy) * 4 + yy) * w + (bx + ox) * 4
					if row2 < 0 or row2 >= w * h:
						continue
					for xx in 4:
						var xxp := (bx + ox) * 4 + xx
						if xxp < 0 or xxp >= w:
							continue
						var i := (row2 + xx) * 4
						data[i] = path_cols[0]
						data[i + 1] = path_cols[1]
						data[i + 2] = path_cols[2]
						data[i + 3] = 255
	for i in 260:
		var x := rng.randi_range(150, 840)
		var y := rng.randi_range(0, h - 1)
		if h01(float(x), float(y), 12) > 0.02:
			continue
		_raw_put(data, x, y, PATH_DARK)

	# 远景树墙。
	for spec in [
		Vector2(40, 170), Vector2(120, 125), Vector2(210, 150), Vector2(300, 95),
		Vector2(400, 120), Vector2(500, 85), Vector2(610, 130), Vector2(720, 100),
		Vector2(830, 145), Vector2(950, 105), Vector2(1070, 150), Vector2(1180, 120),
		Vector2(1240, 260), Vector2(-10, 300), Vector2(60, 400), Vector2(1220, 430),
	]:
		_draw_bg_tree(data, spec.x, spec.y, rng.randf_range(0.85, 1.35), rng)
	# 岸边灌木丛（烘焙，不参与倒影）。
	for b in [Vector2(96, 500), Vector2(250, 458), Vector2(430, 268), Vector2(706, 296),
			Vector2(910, 430), Vector2(1110, 520), Vector2(1220, 640), Vector2(120, 620)]:
		_raw_bush(data, b.x, b.y, rng.randf_range(0.8, 1.3), rng)
	# 顶部深色林带（4px 网格、直接混色）。
	for y in range(0, 64, 2):
		var a := 1.0 - float(y) / 64.0
		for x in range(0, w, 4):
			if h01(float(x), float(y), 3) < 0.5 * a:
				var i := (y * w + x) * 4
				data[i] = int(float(data[i]) * 0.45 + 20.0)
				data[i + 1] = int(float(data[i + 1]) * 0.45 + 48.0)
				data[i + 2] = int(float(data[i + 2]) * 0.45 + 41.0)

	# 花丛 / 草簇。
	var flowers := [
		Vector2(220, 330), Vector2(250, 350), Vector2(880, 330), Vector2(910, 350),
		Vector2(160, 470), Vector2(830, 250), Vector2(520, 250), Vector2(1050, 380),
		Vector2(360, 285), Vector2(700, 300), Vector2(980, 180), Vector2(140, 560),
	]
	var flower_cols := [Color("#f2d95c"), Color("#f4f0d8"), Color("#e78ab0"), Color("#e8a24a")]
	for f in flowers:
		var fc: Color = flower_cols[rng.randi_range(0, flower_cols.size() - 1)]
		for k in 12:
			var fx := int(f.x + rng.randf_range(-20.0, 20.0))
			var fy := int(f.y + rng.randf_range(-9.0, 9.0))
			_raw_put(data, fx, fy, GRASS_DARK)
			_raw_put(data, fx, fy - 1, TREE_MID)
			if rng.randf() < 0.55:
				_raw_put(data, fx, fy - 2, fc)
	for i in 120:
		var x := rng.randi_range(0, w - 1)
		var y := rng.randi_range(0, h - 1)
		if field.land_dist_at(Vector2(x, y)) < 8.0:
			continue
		if h01(float(x), float(y), 19) > 0.78:
			for k in 3:
				_raw_put(data, x, y - k, TREE_MID if k < 2 else GRASS_DARK)

	# 浅水沙底的暖色透出（8px 块、只取 2 个点）。
	for cy in range(0, h / 8):
		for cx in range(0, w / 8):
			var p := Vector2((float(cx) + 0.5) * 8.0, (float(cy) + 0.5) * 8.0)
			if not field.is_water(p):
				continue
			if field.depth_at(p) > 0.34:
				continue
			var i1 := ((cy * 8 + 2) * w + cx * 8 + 2) * 4
			var i2 := ((cy * 8 + 5) * w + cx * 8 + 5) * 4
			for idx in [i1, i2]:
				data[idx] = int(float(data[idx]) * 0.84 + 0.82 * 255.0 * 0.16)
				data[idx + 1] = int(float(data[idx + 1]) * 0.84 + 0.74 * 255.0 * 0.16)
				data[idx + 2] = int(float(data[idx + 2]) * 0.84 + 0.50 * 255.0 * 0.16)

	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)


static func _raw_bush(data: PackedByteArray, x: float, y: float, s: float, rng: RandomNumberGenerator) -> void:
	var w := 54.0 * s
	var h := 34.0 * s
	for k in 4:
		var cx := x + rng.randf_range(-w * 0.3, w * 0.3)
		var cy := y + rng.randf_range(-h * 0.2, h * 0.2)
		_raw_ellipse(data, cx, cy, rng.randf_range(w * 0.22, w * 0.36), rng.randf_range(h * 0.28, h * 0.44), INK)
	for k in 4:
		var cx2 := x + rng.randf_range(-w * 0.3, w * 0.3)
		var cy2 := y + rng.randf_range(-h * 0.2, h * 0.2)
		_raw_ellipse(data, cx2, cy2, rng.randf_range(w * 0.18, w * 0.30), rng.randf_range(h * 0.22, h * 0.36), TREE_DARK)
	for k in 3:
		var cx3 := x + rng.randf_range(-w * 0.22, w * 0.22)
		var cy3 := y - rng.randf_range(0.0, h * 0.24)
		_raw_ellipse(data, cx3, cy3, rng.randf_range(w * 0.10, w * 0.18), rng.randf_range(h * 0.10, h * 0.16), TREE_MID)
	for k in 3:
		_raw_put(data, int(x + rng.randf_range(-w * 0.25, w * 0.25)),
				int(y - rng.randf_range(0.0, h * 0.25)),
				Color("#f2d95c") if rng.randf() < 0.5 else Color("#f4f0d8"))


static func _draw_bg_tree(data: PackedByteArray, x: float, y: float, s: float, rng: RandomNumberGenerator) -> void:
	var w := int(120.0 * s)
	var h := int(150.0 * s)
	var cx := int(x)
	var cy := int(y)
	var tw := maxi(4, int(8.0 * s))
	for yy in int(40.0 * s):
		var taper := tw - int(float(yy) / (40.0 * s) * 2.0)
		for xx in range(-taper, taper + 1):
			_raw_put(data, cx + xx, cy + yy, TRUNK_DARK)
	var clusters: Array[Vector3] = []
	for k in 4:
		clusters.append(Vector3(
			float(cx) + rng.randf_range(-w * 0.28, w * 0.28),
			float(cy) - rng.randf_range(h * 0.30, h * 0.60),
			rng.randf_range(w * 0.22, w * 0.34)))
	for spec in clusters:
		_raw_ellipse(data, spec.x, spec.y, spec.z + 2.0, spec.z * 0.78 + 2.0, INK)
	for spec in clusters:
		_raw_ellipse(data, spec.x, spec.y, spec.z, spec.z * 0.78, TREE_DARK)
	for spec in clusters:
		_raw_ellipse(data, spec.x - 3.0, spec.y - 4.0, spec.z * 0.74, spec.z * 0.58, TREE_MID)
	for spec in clusters:
		_raw_ellipse(data, spec.x - 7.0, spec.y - 9.0, spec.z * 0.36, spec.z * 0.26, TREE_LIGHT)
	for k in 24:
		var px := cx + rng.randi_range(-w / 2, w / 2)
		var py := cy - rng.randi_range(0, int(h * 0.55))
		if px >= 0 and py >= 0 and px < WORLD_W and py < WORLD_H:
			var ii := (py * WORLD_W + px) * 4
			if data[ii + 3] > 0 and rng.randf() < 0.5:
				if rng.randf() < 0.5:
					data[ii] = int(TREE_SHADE.r * 255.0)
					data[ii + 1] = int(TREE_SHADE.g * 255.0)
					data[ii + 2] = int(TREE_SHADE.b * 255.0)
				else:
					data[ii] = int(TREE_HI.r * 255.0)
					data[ii + 1] = int(TREE_HI.g * 255.0)
					data[ii + 2] = int(TREE_HI.b * 255.0)


static func _raw_put(data: PackedByteArray, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= WORLD_W or y >= WORLD_H:
		return
	var i := (y * WORLD_W + x) * 4
	data[i] = int(c.r * 255.0)
	data[i + 1] = int(c.g * 255.0)
	data[i + 2] = int(c.b * 255.0)
	data[i + 3] = int(c.a * 255.0)


static func _raw_blend(data: PackedByteArray, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= WORLD_W or y >= WORLD_H:
		return
	var i := (y * WORLD_W + x) * 4
	var a := c.a
	data[i] = int(float(data[i]) * (1.0 - a) + c.r * 255.0 * a)
	data[i + 1] = int(float(data[i + 1]) * (1.0 - a) + c.g * 255.0 * a)
	data[i + 2] = int(float(data[i + 2]) * (1.0 - a) + c.b * 255.0 * a)
	data[i + 3] = 255


static func _raw_ellipse_blend(data: PackedByteArray, cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	var a := c.a
	var x0 := maxi(0, int(floor(cx - rx)))
	var x1 := mini(WORLD_W - 1, int(ceil(cx + rx)))
	var y0 := maxi(0, int(floor(cy - ry)))
	var y1 := mini(WORLD_H - 1, int(ceil(cy + ry)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dx := (float(x) + 0.5 - cx) / maxf(rx, 0.001)
			var dy := (float(y) + 0.5 - cy) / maxf(ry, 0.001)
			if dx * dx + dy * dy <= 1.0:
				var i := (y * WORLD_W + x) * 4
				data[i] = int(float(data[i]) * (1.0 - a) + c.r * 255.0 * a)
				data[i + 1] = int(float(data[i + 1]) * (1.0 - a) + c.g * 255.0 * a)
				data[i + 2] = int(float(data[i + 2]) * (1.0 - a) + c.b * 255.0 * a)


static func _raw_ellipse(data: PackedByteArray, cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	var rr := int(c.r * 255.0)
	var gg := int(c.g * 255.0)
	var bb := int(c.b * 255.0)
	var x0 := maxi(0, int(floor(cx - rx)))
	var x1 := mini(WORLD_W - 1, int(ceil(cx + rx)))
	var y0 := maxi(0, int(floor(cy - ry)))
	var y1 := mini(WORLD_H - 1, int(ceil(cy + ry)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dx := (float(x) + 0.5 - cx) / maxf(rx, 0.001)
			var dy := (float(y) + 0.5 - cy) / maxf(ry, 0.001)
			if dx * dx + dy * dy <= 1.0:
				var i := (y * WORLD_W + x) * 4
				data[i] = rr
				data[i + 1] = gg
				data[i + 2] = bb
				data[i + 3] = 255


# ── 风车 / 小屋 ──────────────────────────────────────────────────────────
static func make_windmill_body() -> Image:
	var w := 112
	var h := 188
	var img := new_image(w, h)
	var cx := w / 2
	# 底座
	fill_ellipse(img, cx, h - 8, 46, 10, STONE_MID)
	fill_ellipse(img, cx, h - 10, 42, 8, STONE)
	# 塔身（上窄下宽）
	var top_y := 62
	var bot_y := h - 12
	var top_half := 27
	var bot_half := 39
	for y in range(top_y, bot_y):
		var t := float(y - top_y) / float(bot_y - top_y)
		var half := int(lerpf(float(top_half), float(bot_half), t))
		for x in range(cx - half, cx + half + 1):
			var c := STONE
			if (y % 7) == 0 and x > cx - half + 1:
				c = STONE_MID
			if h01(float(x), float(y), 3) < 0.05:
				c = STONE_MID
			put(img, x, y, c)
		put(img, cx - half, y, INK)
		put(img, cx + half, y, INK)
	# 木梁
	for y in [96, 132, 160]:
		for x in range(cx - 34, cx + 35):
			put(img, x, y, WOOD_DARK if (x / 4) % 2 == 0 else WOOD)
	# 门
	fill_rect(img, cx - 9, h - 38, 18, 26, WOOD_DARK)
	fill_rect(img, cx - 7, h - 36, 14, 24, WOOD)
	fill_rect(img, cx - 5, h - 34, 10, 20, Color("#6e4426"))
	put(img, cx, h - 24, WARM)
	# 窗
	for wy in [76, 118]:
		fill_rect(img, cx - 5, wy, 10, 12, WOOD_DARK)
		fill_rect(img, cx - 3, wy + 2, 6, 8, Color("#7fc2c4"))
		put(img, cx - 2, wy + 3, Color("#d6f0e8"))
	# 阳台
	fill_rect(img, cx - 33, 128, 66, 3, WOOD_DARK)
	fill_rect(img, cx - 31, 131, 62, 2, WOOD_LIGHT)
	for k in 6:
		fill_rect(img, cx - 30 + k * 12, 121, 2, 8, WOOD_DARK)
	# 屋顶
	for y in range(20, 63):
		var t := float(y - 20) / 43.0
		var half := int(lerpf(8.0, 34.0, t))
		for x in range(cx - half, cx + half + 1):
			var c := ROOF
			if (y % 5) == 0:
				c = ROOF_DARK
			if x < cx - half + 5:
				c = ROOF_LIGHT
			put(img, x, y, c)
		put(img, cx - half, y, INK)
		put(img, cx + half, y, INK)
	fill_rect(img, cx - 2, 14, 4, 8, ROOF_DARK)
	fill_rect(img, cx - 4, 20, 8, 3, ROOF_LIGHT)
	# 风轴
	fill_ellipse(img, cx, 62, 7, 7, WOOD_DARK)
	fill_ellipse(img, cx, 62, 4, 4, WOOD_LIGHT)
	outline_opaque(img)
	return img


static func make_windmill_sails() -> Image:
	var size := 140
	var img := new_image(size, size)
	var c := size / 2
	# 四叶：木格 + 帆布
	for arm in 4:
		var ang := float(arm) * PI * 0.5
		var dx := cos(ang)
		var dy := sin(ang)
		var px := -dy
		var py := dx
		for t in range(8, 62):
			var half := 9.0 - float(t) * 0.03
			for o in range(-int(half), int(half) + 1):
				var x := int(float(c) + dx * float(t) + px * float(o))
				var y := int(float(c) + dy * float(t) + py * float(o))
				var lattice := (t % 8 == 0) or (o == -int(half) + 1) or (o == int(half) - 1)
				put(img, x, y, WOOD_DARK if lattice else Color("#efe1b8"))
		# 叶尖
		for o in range(-3, 4):
			put(img, int(float(c) + dx * 62.0 + px * float(o)), int(float(c) + dy * 62.0 + py * float(o)), WOOD_DARK)
	fill_ellipse(img, c, c, 10, 10, WOOD_DARK)
	fill_ellipse(img, c, c, 6, 6, WOOD)
	outline_opaque(img)
	return img


static func make_windmill_underside() -> Image:
	# “单独出图”的高物倒影：从水下仰视看到的底板/木环 + 暗石底面。
	var w := 96
	var h := 78
	var img := new_image(w, h)
	var cx := w / 2
	fill_ellipse(img, cx, 14, 40, 11, Color("#2c3941"))
	fill_ellipse(img, cx, 12, 34, 8, Color("#3c4d55"))
	fill_ellipse(img, cx, 16, 30, 7, Color("#5b4a36"))
	for k in 8:
		var a := float(k) / 8.0 * TAU
		var x := int(float(cx) + cos(a) * 24.0)
		var y := int(16.0 + sin(a) * 5.0)
		put(img, x, y, Color("#7a6244"))
	fill_rect(img, cx - 18, 22, 36, 26, Color("#2a3438"))
	for k in 5:
		fill_rect(img, cx - 16 + k * 7, 24, 1, 22, Color("#434f52"))
	for k in 4:
		fill_rect(img, cx - 14, 27 + k * 5, 28, 1, Color("#3a4649"))
	# 底窗暖光
	fill_rect(img, cx - 6, 28, 12, 9, Color("#c98f4a"))
	fill_rect(img, cx - 4, 30, 8, 6, Color("#ffd77a"))
	fill_rect(img, cx - 1, 28, 2, 9, Color("#5c4a32"))
	# 底部渐隐
	for y in range(h - 26, h):
		var a := float(y - (h - 26)) / 26.0
		for x in w:
			blend_px(img, x, y, Color(0.06, 0.16, 0.20, 0.55 * a))
	# 外轮廓压暗
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a > 0.05:
				var edge := x < 3 or x >= w - 3 or y < 2
				if edge:
					blend_px(img, x, y, Color(0.06, 0.12, 0.14, 0.65))
	return img


static func make_cottage() -> Image:
	var w := 136
	var h := 116
	var img := new_image(w, h)
	var cx := w / 2
	# 墙体
	fill_rect(img, cx - 42, 48, 84, 56, Color("#e8dcc0"))
	fill_rect(img, cx - 42, 96, 84, 8, STONE_MID)
	# 木架
	for x in [cx - 42, cx - 16, cx + 14, cx + 40]:
		fill_rect(img, x, 48, 3, 56, WOOD_DARK)
	fill_rect(img, cx - 42, 66, 84, 3, WOOD_DARK)
	for k in 3:
		line(img, cx - 40 + k * 26, 48, cx - 20 + k * 26, 104, WOOD_DARK)
	# 屋顶
	for y in range(12, 52):
		var t := float(y - 12) / 40.0
		var half := int(lerpf(14.0, 52.0, t))
		for x in range(cx - half, cx + half + 1):
			var c := ROOF
			if (y % 4) == 0:
				c = ROOF_DARK
			if x < cx - half + 7:
				c = ROOF_LIGHT
			put(img, x, y, c)
		put(img, cx - half, y, INK)
		put(img, cx + half, y, INK)
		put(img, cx - half + 1, y, ROOF_LIGHT)
	fill_rect(img, cx + 22, 0, 10, 26, STONE_DARK)
	fill_rect(img, cx + 24, 2, 6, 22, Color("#8d6a52"))
	# 烟
	for k in 5:
		fill_ellipse(img, cx + 28 + k * 3, 2 - k * 4, 6 - k * 0.6, 4, Color(0.85, 0.91, 0.90, 0.20))
	# 门窗
	fill_rect(img, cx - 10, 78, 20, 26, WOOD_DARK)
	fill_rect(img, cx - 7, 81, 14, 23, WOOD)
	fill_rect(img, cx - 6, 82, 12, 20, Color("#6e4426"))
	put(img, cx + 2, 92, WARM)
	for wx in [cx - 30, cx + 18]:
		fill_rect(img, wx, 62, 14, 14, WOOD_DARK)
		fill_rect(img, wx + 2, 64, 10, 10, Color("#ffd77a"))
		fill_rect(img, wx + 6, 64, 2, 10, WOOD_DARK)
		fill_rect(img, wx + 2, 68, 10, 2, WOOD_DARK)
	# 门口暖灯
	fill_rect(img, cx + 12, 74, 4, 4, WOOD_DARK)
	fill_rect(img, cx + 13, 75, 2, 2, WARM)
	outline_opaque(img)
	return img


# ── 树 / 石 / 芦苇 ───────────────────────────────────────────────────────
static func make_oak(seed: int, scale := 1.0) -> Image:
	var w := int(122.0 * scale)
	var h := int(152.0 * scale)
	var img := new_image(w, h)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var cx := w / 2
	# 树干（带根部）
	var trunk_top := int(70.0 * scale)
	for y in range(trunk_top, h - 4):
		var t := float(y - trunk_top) / maxf(1.0, float(h - 4 - trunk_top))
		var half := int(lerpf(5.0, 9.0, t) * scale)
		for x in range(cx - half, cx + half + 1):
			put(img, x, y, TRUNK if x < cx else TRUNK_DARK)
	for k in 3:
		line(img, cx, h - 8, cx - 12 - k * 3, h - 2, TRUNK_DARK)
		line(img, cx, h - 8, cx + 12 + k * 3, h - 2, TRUNK_DARK)
	# 树冠
	var specs := []
	for k in 8:
		specs.append([
			float(cx) + rng.randf_range(-w * 0.30, w * 0.30),
			float(h) * 0.36 + rng.randf_range(-h * 0.12, h * 0.12),
			rng.randf_range(w * 0.20, w * 0.30),
			rng.randf_range(h * 0.14, h * 0.20),
		])
	var mask := mask_ellipses(w, h, specs)
	fill_mask(img, mask, TREE_DARK)
	# 内层中绿
	var inner := mask_ellipses(w, h, specs.map(func(s: Array) -> Array:
		return [s[0] - 2.0, s[1] - 2.0, s[2] * 0.80, s[3] * 0.80]))
	var ww := w
	for i in inner.size():
		if inner[i] == 1 and mask[i] == 1:
			img.set_pixel(i % ww, i / ww, TREE_MID)
	# 亮部
	var lit := mask_ellipses(w, h, specs.map(func(s: Array) -> Array:
		return [s[0] - 7.0, s[1] - 8.0, s[2] * 0.44, s[3] * 0.38]))
	for i in lit.size():
		if lit[i] == 1 and mask[i] == 1 and h01(float(i % ww), float(i / ww), seed) < 0.70:
			img.set_pixel(i % ww, i / ww, TREE_LIGHT)
	# 顶部高光与底部暗部
	shade_mask(img, mask, int(float(h) * 0.46), 0.78)
	dither_mask(img, mask, TREE_HI, 0.035, seed + 2)
	dither_mask(img, mask, TREE_SHADE, 0.05, seed + 4)
	outline_opaque(img)
	return img


static func make_willow(seed: int) -> Image:
	var w := 148
	var h := 158
	var img := new_image(w, h)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var cx := w / 2
	for y in range(74, h - 4):
		var t := float(y - 74) / float(h - 78)
		var half := int(lerpf(5.0, 10.0, t))
		for x in range(cx - half, cx + half + 1):
			put(img, x, y, TRUNK if x < cx else TRUNK_DARK)
	for k in 3:
		line(img, cx, h - 8, cx - 14 - k * 3, h - 2, TRUNK_DARK)
		line(img, cx, h - 8, cx + 14 + k * 3, h - 2, TRUNK_DARK)
	var specs := []
	for k in 7:
		specs.append([
			float(cx) + rng.randf_range(-w * 0.34, w * 0.34),
			float(h) * 0.28 + rng.randf_range(-h * 0.08, h * 0.08),
			rng.randf_range(w * 0.22, w * 0.32),
			rng.randf_range(h * 0.12, h * 0.18),
		])
	var mask := mask_ellipses(w, h, specs)
	fill_mask(img, mask, TREE_DARK)
	var ww := w
	var inner := mask_ellipses(w, h, specs.map(func(s: Array) -> Array:
		return [s[0] - 3.0, s[1] - 3.0, s[2] * 0.78, s[3] * 0.74]))
	for i in inner.size():
		if inner[i] == 1 and mask[i] == 1:
			img.set_pixel(i % ww, i / ww, TREE_MID)
	dither_mask(img, mask, TREE_LIGHT, 0.06, seed + 5)
	# 垂枝
	for k in 26:
		var sx := cx + rng.randi_range(-62, 62)
		var sy := int(float(h) * 0.30) + rng.randi_range(-8, 10)
		var length := rng.randi_range(24, 58)
		for t in length:
			var x := sx + int(round(sin(float(t) * 0.18 + float(k)) * 2.0))
			var y := sy + t
			if y < h - 2:
				put(img, x, y, TREE_DARK if (t % 5) != 0 else TREE_MID)
	# 边缘暗部
	shade_mask(img, mask, int(float(h) * 0.34), 0.82)
	outline_opaque(img)
	return img


static func make_pine(scale := 1.0) -> Image:
	var w := int(88.0 * scale)
	var h := int(132.0 * scale)
	var img := new_image(w, h)
	var cx := w / 2
	for y in range(h - 24, h - 2):
		var half := maxi(2, int(lerpf(3.0, 6.0, float(y - (h - 24)) / 22.0) * scale))
		for x in range(cx - half, cx + half + 1):
			put(img, x, y, TRUNK_DARK)
	var tiers := 3
	for t in tiers:
		var top := int(lerpf(float(h) * 0.06, float(h) * 0.46, float(t) / float(tiers)))
		var bot := int(lerpf(float(h) * 0.42, float(h) * 0.86, float(t) / float(tiers)))
		var half := int(lerpf(12.0, 34.0, float(t) / float(tiers)) * scale)
		for y in range(top, bot):
			var k := float(y - top) / maxf(1.0, float(bot - top))
			var hw := int(lerpf(3.0, float(half), k))
			for x in range(cx - hw, cx + hw + 1):
				var c := TREE_DARK
				if x < cx - hw + 5:
					c = TREE_MID
				if (y % 6) == 0:
					c = TREE_SHADE
				put(img, x, y, c)
			put(img, cx - hw, y, INK)
			put(img, cx + hw, y, INK)
	outline_opaque(img)
	return img


static func make_birch(scale := 1.0) -> Image:
	var w := int(84.0 * scale)
	var h := int(150.0 * scale)
	var img := new_image(w, h)
	var cx := w / 2
	for y in range(58, h - 2):
		var half := int(4.0 * scale)
		for x in range(cx - half, cx + half + 1):
			put(img, x, y, Color("#e9e6d4") if x < cx else Color("#cfcbb8"))
		if y % 9 == 2:
			put(img, cx - 2, y, INK_SOFT)
			put(img, cx + 1, y, INK_SOFT)
	var specs := []
	for k in 5:
		specs.append([float(cx) + (float(k) - 2.0) * 14.0, 38.0 + absf(float(k) - 2.0) * 7.0, 22.0, 15.0])
	var mask := mask_ellipses(w, h, specs)
	fill_mask(img, mask, TREE_MID)
	var ww := w
	for i in mask.size():
		if mask[i] == 1 and h01(float(i % ww), float(i / ww), 41) < 0.30:
			img.set_pixel(i % ww, i / ww, TREE_LIGHT)
	outline_opaque(img)
	return img


static func make_rock(scale := 1.0) -> Image:
	var w := int(46.0 * scale)
	var h := int(34.0 * scale)
	var img := new_image(w, h)
	fill_ellipse(img, float(w) * 0.5, float(h) * 0.62, float(w) * 0.46, float(h) * 0.34, Color("#5f6158"))
	fill_ellipse(img, float(w) * 0.5, float(h) * 0.58, float(w) * 0.43, float(h) * 0.30, STONE_DARK)
	fill_ellipse(img, float(w) * 0.46, float(h) * 0.50, float(w) * 0.36, float(h) * 0.24, STONE_MID)
	fill_ellipse(img, float(w) * 0.40, float(h) * 0.40, float(w) * 0.18, float(h) * 0.10, STONE)
	line(img, int(float(w) * 0.55), int(float(h) * 0.28), int(float(w) * 0.63), int(float(h) * 0.52), Color("#7a7566"))
	line(img, int(float(w) * 0.63), int(float(h) * 0.52), int(float(w) * 0.48), int(float(h) * 0.72), Color("#6d6a5e"))
	put(img, int(float(w) * 0.33), int(float(h) * 0.38), Color("#efe9cf"))
	outline_opaque(img)
	return img


static func make_reeds(scale := 1.0) -> Image:
	var w := int(44.0 * scale)
	var h := int(60.0 * scale)
	var img := new_image(w, h)
	for k in 5:
		var x := int(float(w) * (0.22 + 0.14 * float(k)))
		var top := int(float(h) * (0.10 + 0.08 * float(k % 3)))
		line(img, x, h - 2, x + (k % 3) - 1, top, TREE_DARK)
		line(img, x + 1, h - 2, x + (k % 3), top, TREE_MID)
		fill_rect(img, x - 1, top - 2, 4, 9, Color("#7a4f2c"))
		put(img, x, top, Color("#a4713f"))
	# 叶片
	for k in 4:
		var x := int(float(w) * (0.16 + 0.2 * float(k)))
		line(img, x, h - 4, x + 10 - k * 3, h - 22 - k * 3, TREE_LIGHT)
	outline_opaque(img)
	return img


static func make_bush() -> Image:
	var w := 54
	var h := 36
	var img := new_image(w, h)
	fill_ellipse(img, 27, 22, 22, 13, TREE_DARK)
	fill_ellipse(img, 22, 18, 15, 10, TREE_MID)
	fill_ellipse(img, 17, 14, 7, 5, TREE_LIGHT)
	for k in 6:
		put(img, 12 + k * 5, 24 - (k % 3) * 3, Color("#f2d95c") if k % 2 == 0 else Color("#f4f0d8"))
	outline_opaque(img)
	return img


# ── 角色 / 鱼 / 落叶 / 荷叶 ─────────────────────────────────────────────
static func make_character_frames() -> Array:
	var frames := []
	for f in 4:
		var img := new_image(22, 34)
		var cx := 11
		var step := 0 if f % 4 == 0 else (1 if f % 4 == 1 else (-1 if f % 4 == 2 else 0))
		# 腿
		fill_rect(img, cx - 4 + step, 25, 3, 7, Color("#3c2c22"))
		fill_rect(img, cx + 1 - step, 25, 3, 7, Color("#3c2c22"))
		fill_rect(img, cx - 5 + step, 31, 5, 2, Color("#2a1e18"))
		fill_rect(img, cx + 1 - step, 31, 5, 2, Color("#2a1e18"))
		# 身体（背带裤）
		fill_rect(img, cx - 5, 15, 10, 12, Color("#2f6f9e"))
		fill_rect(img, cx - 5, 15, 10, 3, Color("#f3ead6"))
		fill_rect(img, cx - 1, 15, 2, 6, Color("#e7d8b0"))
		# 手臂 + 鱼竿
		fill_rect(img, cx + 4, 17, 2, 7, Color("#f2c79a"))
		line(img, cx + 6, 17, cx + 15, 5, Color("#8a5a34"))
		line(img, cx + 6, 18, cx + 15, 6, Color("#5c3a22"))
		line(img, cx + 15, 6, cx + 17, 18, Color(0.85, 0.93, 0.90, 0.75))
		# 头
		fill_ellipse(img, cx, 10, 5, 5, Color("#f2c79a"))
		put(img, cx + 2, 9, INK)
		put(img, cx - 2, 12, Color("#d99c76"))
		# 草帽
		fill_ellipse(img, cx, 6, 8, 2, Color("#d7b25f"))
		fill_ellipse(img, cx, 4, 5, 3, Color("#e8c56a"))
		fill_rect(img, cx - 4, 5, 8, 1, Color("#b98f45"))
		outline_opaque(img)
		frames.append(img)
	return frames


static func make_fish_frames(body: Color) -> Array:
	var frames := []
	for f in 2:
		var img := new_image(18, 11)
		var up := 1 if f == 0 else -1
		fill_ellipse(img, 8, 5.5, 6, 3.2, body)
		fill_ellipse(img, 8, 5.5, 4.4, 2.2, body.lightened(0.12))
		# 尾
		for k in 4:
			put(img, 14 + (k >> 1), 5 - k + up, body.darkened(0.08))
			put(img, 14 + (k >> 1), 5 + k - up, body.darkened(0.08))
		# 眼与斑
		put(img, 4, 4, INK)
		put(img, 9, 4, body.darkened(0.20))
		put(img, 11, 6, body.darkened(0.14))
		outline_opaque(img)
		frames.append(img)
	return frames


static func make_leaf(color: Color) -> Image:
	var img := new_image(9, 6)
	fill_ellipse(img, 4.5, 3.0, 3.6, 2.2, color)
	line(img, 1, 3, 8, 2, color.darkened(0.30))
	put(img, 8, 2, color.lightened(0.20))
	outline_opaque(img)
	return img


static func make_lily() -> Image:
	var img := new_image(20, 14)
	fill_ellipse(img, 9, 8, 8, 5, Color("#3c7d46"))
	fill_ellipse(img, 8, 7, 6, 3.4, Color("#5aa355"))
	# V 形缺口（从中心向右开口）。
	for x in range(9, 18):
		var half := int(float(x - 9) * 0.42) + 1
		for y in range(8 - half, 8 + half + 1):
			if x < 19 and y >= 0 and y < 14:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	# 花
	fill_ellipse(img, 12, 4, 2.6, 2.2, Color("#f2d6e2"))
	put(img, 12, 3, Color("#f7f2cc"))
	put(img, 11, 4, Color("#e6a7c4"))
	put(img, 13, 4, Color("#e6a7c4"))
	outline_opaque(img)
	return img


static func make_shadow(w: int, h: int) -> Image:
	var img := new_image(w, h)
	fill_ellipse(img, float(w) * 0.5, float(h) * 0.5, float(w) * 0.5, float(h) * 0.5, Color(0.05, 0.10, 0.10, 0.26))
	return img


static func make_glow(size := 96) -> Image:
	var img := new_image(size, size)
	var c := float(size) * 0.5
	for y in size:
		for x in size:
			var d := Vector2(float(x) + 0.5 - c, float(y) + 0.5 - c).length() / (c)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * 0.85
			if a > 0.003:
				img.set_pixel(x, y, Color(1.0, 0.82, 0.46, a))
	return img


# ── 布局 ────────────────────────────────────────────────────────────────
static func prop_layout(field: WaterField) -> Array:
	var layout := []
	layout.append({"id": "windmill", "x": 300.0, "foot": field.shoreline_y_smooth(300.0) + 4.0})
	layout.append({"id": "oak_left", "x": 168.0, "foot": field.shoreline_y_smooth(168.0) + 3.0})
	layout.append({"id": "willow", "x": 540.0, "foot": field.shoreline_y_smooth(540.0) + 2.0})
	layout.append({"id": "oak_right", "x": 660.0, "foot": field.shoreline_y_smooth(660.0) + 2.0})
	layout.append({"id": "cottage", "x": 770.0, "foot": field.shoreline_y_smooth(770.0) + 3.0})
	layout.append({"id": "rock_left", "x": 246.0, "foot": field.shoreline_y_smooth(246.0) + 5.0})
	layout.append({"id": "rock_right", "x": 630.0, "foot": field.shoreline_y_smooth(630.0) + 4.0})
	layout.append({"id": "reeds_left", "x": 352.0, "foot": field.shoreline_y_smooth(352.0) + 3.0})
	layout.append({"id": "reeds_mid", "x": 500.0, "foot": field.shoreline_y_smooth(500.0) + 2.0})
	layout.append({"id": "reeds_right", "x": 742.0, "foot": field.shoreline_y_smooth(742.0) + 3.0})
	return layout
