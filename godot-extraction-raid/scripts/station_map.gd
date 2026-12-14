extends Node2D
## 第七中继站 · 程序化地图：数据、碰撞、静态美术、灯光锚点与 LOS 工具。
## 纯原创布局：四个搜刮区（A 播音室 / B 器材库 / C 电池仓 / D 塔基机房）+ 中庭 + 南侧升降台。

const UI = preload("res://scripts/ui_theme.gd")

const WORLD_SIZE := Vector2(2400, 1500)
const INNER_RECT := Rect2(120, 120, 2160, 1260)
const PLAYER_START := Vector2(300, 760)
const EXTRACTION_RECT := Rect2(1130, 1226, 200, 140)

const STRUCT_WALLS := [
	Rect2(80, 80, 2240, 40), Rect2(80, 1380, 2240, 40), Rect2(80, 80, 40, 1340), Rect2(2280, 80, 40, 1340),
	Rect2(200, 180, 560, 24), Rect2(200, 180, 24, 400), Rect2(736, 180, 24, 140), Rect2(736, 400, 24, 180),
	Rect2(200, 556, 230, 24), Rect2(510, 556, 250, 24),
	Rect2(1540, 180, 640, 24), Rect2(2156, 180, 24, 420), Rect2(1540, 180, 24, 120), Rect2(1540, 380, 24, 220),
	Rect2(1540, 576, 220, 24), Rect2(1840, 576, 340, 24),
	Rect2(200, 920, 230, 24), Rect2(510, 920, 290, 24), Rect2(200, 920, 24, 420), Rect2(776, 920, 24, 160),
	Rect2(776, 1160, 24, 180), Rect2(200, 1316, 600, 24),
	Rect2(1620, 940, 230, 24), Rect2(1930, 940, 230, 24), Rect2(1620, 940, 24, 140), Rect2(1620, 1160, 24, 160),
	Rect2(2136, 940, 24, 380), Rect2(1620, 1296, 170, 24), Rect2(1870, 1296, 290, 24),
	Rect2(900, 250, 24, 320), Rect2(900, 880, 24, 300), Rect2(1300, 880, 250, 24), Rect2(1250, 250, 24, 260),
]

const COVERS := [
	{"rect": Rect2(320, 390, 170, 36), "style": "desk"},
	{"rect": Rect2(604, 230, 36, 170), "style": "shelf"},
	{"rect": Rect2(1650, 230, 130, 70), "style": "container"},
	{"rect": Rect2(1860, 350, 70, 130), "style": "container"},
	{"rect": Rect2(2010, 230, 90, 70), "style": "container"},
	{"rect": Rect2(1690, 430, 80, 70), "style": "crate"},
	{"rect": Rect2(270, 1000, 120, 36), "style": "rack"},
	{"rect": Rect2(270, 1130, 120, 36), "style": "rack"},
	{"rect": Rect2(540, 1030, 70, 70), "style": "pillar"},
	{"rect": Rect2(1850, 1080, 100, 100), "style": "mast"},
	{"rect": Rect2(1690, 1000, 56, 130), "style": "cabinet"},
	{"rect": Rect2(2030, 1150, 60, 100), "style": "cabinet"},
	{"rect": Rect2(1110, 640, 140, 110), "style": "pedestal"},
	{"rect": Rect2(980, 660, 60, 60), "style": "crate"},
	{"rect": Rect2(1340, 620, 64, 64), "style": "crate"},
	{"rect": Rect2(1020, 1020, 70, 50), "style": "crate"},
	{"rect": Rect2(1400, 1120, 80, 60), "style": "crate"},
	{"rect": Rect2(560, 700, 90, 60), "style": "crate"},
	{"rect": Rect2(1560, 760, 60, 90), "style": "crate"},
	{"rect": Rect2(820, 1000, 56, 56), "style": "planter"},
]

const ZONES := [
	{"id": "A", "name": "播音室", "rect": Rect2(224, 204, 512, 352), "floor": Color("332a45"), "accent": Color("b48cff"), "label": Vector2(250, 254)},
	{"id": "B", "name": "器材库", "rect": Rect2(1564, 204, 592, 372), "floor": Color("29304a"), "accent": Color("5fa8e3"), "label": Vector2(1900, 556)},
	{"id": "C", "name": "电池仓", "rect": Rect2(224, 944, 552, 372), "floor": Color("20393c"), "accent": Color("5fe3c0"), "label": Vector2(470, 990)},
	{"id": "D", "name": "塔基机房", "rect": Rect2(1644, 964, 492, 332), "floor": Color("3a2e3e"), "accent": Color("ffc978"), "label": Vector2(1760, 1010)},
]

const CHESTS := [
	{"pos": Vector2(270, 470), "tier": 0},
	{"pos": Vector2(670, 480), "tier": 1},
	{"pos": Vector2(1610, 480), "tier": 0},
	{"pos": Vector2(1950, 500), "tier": 0},
	{"pos": Vector2(2080, 480), "tier": 1},
	{"pos": Vector2(660, 1010), "tier": 0},
	{"pos": Vector2(470, 1250), "tier": 0},
	{"pos": Vector2(1710, 1250), "tier": 0},
	{"pos": Vector2(2040, 1030), "tier": 1},
]

const ENEMIES := [
	{"archetype": "hound", "pos": Vector2(430, 310), "patrol": [Vector2(300, 260), Vector2(560, 260), Vector2(560, 360), Vector2(300, 360)]},
	{"archetype": "gunner", "pos": Vector2(1060, 380), "patrol": [Vector2(1010, 380), Vector2(1200, 380)]},
	{"archetype": "hound", "pos": Vector2(1020, 800), "patrol": [Vector2(980, 800), Vector2(1220, 800)]},
	{"archetype": "hound", "pos": Vector2(1720, 360), "patrol": [Vector2(1680, 360), Vector2(1830, 330)]},
	{"archetype": "gunner", "pos": Vector2(1990, 430), "patrol": [Vector2(1990, 430), Vector2(1990, 540)]},
	{"archetype": "hound", "pos": Vector2(650, 1150), "patrol": [Vector2(650, 1150), Vector2(700, 980), Vector2(580, 1230)]},
	{"archetype": "warden", "pos": Vector2(1960, 1240), "patrol": [Vector2(1960, 1240), Vector2(2020, 1090), Vector2(2010, 990)]},
	{"archetype": "gunner", "pos": Vector2(1420, 1250), "patrol": [Vector2(1420, 1250), Vector2(1560, 1220)]},
]

const LAMPS := [
	Vector2(480, 330),
	Vector2(1820, 420),
	Vector2(480, 1100),
	Vector2(1800, 1200),
	Vector2(1180, 695),
	Vector2(1000, 1330),
]


static func all_obstacles() -> Array:
	var out: Array = []
	for r in STRUCT_WALLS:
		out.append(r)
	for c in COVERS:
		out.append(c["rect"])
	return out


static func is_circle_free(pos: Vector2, radius: float) -> bool:
	if pos.x < INNER_RECT.position.x + radius or pos.y < INNER_RECT.position.y + radius:
		return false
	if pos.x > INNER_RECT.end.x - radius or pos.y > INNER_RECT.end.y - radius:
		return false
	for raw in all_obstacles():
		var r: Rect2 = raw
		if r.grow(radius).has_point(pos):
			return false
	return true


static func zone_at(pos: Vector2) -> Dictionary:
	for z in ZONES:
		var r: Rect2 = z["rect"]
		if r.has_point(pos):
			return z
	return {}


static func build_collision(parent: Node2D) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "StationCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	for raw in all_obstacles():
		var r: Rect2 = raw
		var shape := RectangleShape2D.new()
		shape.size = r.size
		var cs := CollisionShape2D.new()
		cs.shape = shape
		cs.position = r.get_center()
		body.add_child(cs)
	parent.add_child(body)
	return body


static func has_los(space: PhysicsDirectSpaceState2D, from: Vector2, to: Vector2) -> bool:
	if space == null:
		return false
	var query := PhysicsRayQueryParameters2D.create(from, to, 1)
	var hit := space.intersect_ray(query)
	return hit.is_empty()


func _draw() -> void:
	paint_static(self)


static func _paint_floor(canvas: CanvasItem) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color("11101b"))
	canvas.draw_rect(INNER_RECT, Color("262538"))
	# 大块地砖网格
	var grid := PackedVector2Array()
	var x := INNER_RECT.position.x
	while x <= INNER_RECT.end.x:
		grid.append(Vector2(x, INNER_RECT.position.y))
		grid.append(Vector2(x, INNER_RECT.end.y))
		x += 80.0
	var y := INNER_RECT.position.y
	while y <= INNER_RECT.end.y:
		grid.append(Vector2(INNER_RECT.position.x, y))
		grid.append(Vector2(INNER_RECT.end.x, y))
		y += 80.0
	canvas.draw_multiline(grid, Color(0.78, 0.8, 0.95, 0.055), 2.0)
	# 大尺度分区线
	var major := PackedVector2Array()
	x = INNER_RECT.position.x
	while x <= INNER_RECT.end.x:
		major.append(Vector2(x, INNER_RECT.position.y))
		major.append(Vector2(x, INNER_RECT.end.y))
		x += 320.0
	y = INNER_RECT.position.y
	while y <= INNER_RECT.end.y:
		major.append(Vector2(INNER_RECT.position.x, y))
		major.append(Vector2(INNER_RECT.end.x, y))
		y += 320.0
	canvas.draw_multiline(major, Color(0.78, 0.8, 0.95, 0.06), 3.0)
	# 地面色块（确定性）
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261214
	var blob_colors := [Color("2b2a41"), Color("232238"), Color("2a2a3d"), Color("243040"), Color("2e283c")]
	for _i in range(34):
		var pos := Vector2(rng.randf_range(140, 2260), rng.randf_range(140, 1360))
		var rad := rng.randf_range(38, 104)
		var col: Color = blob_colors[rng.randi() % blob_colors.size()]
		canvas.draw_set_transform(pos, rng.randf_range(-0.5, 0.5), Vector2(rng.randf_range(1.1, 1.7), 1.0))
		canvas.draw_circle(Vector2.ZERO, rad, col)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 细碎地面细节：草簇 / 裂缝 / 铆点
	for _i in range(110):
		var p := Vector2(rng.randf_range(130, 2270), rng.randf_range(130, 1370))
		var kind := rng.randi() % 3
		if kind == 0:
			var ang := rng.randf_range(0.0, TAU)
			var l := rng.randf_range(4, 10)
			canvas.draw_line(p, p + Vector2(cos(ang), sin(ang)) * l, Color(0.56, 0.66, 0.66, 0.28), 2.0, true)
			canvas.draw_line(p, p + Vector2(cos(ang + 0.6), sin(ang + 0.6)) * l * 0.8, Color(0.56, 0.66, 0.66, 0.22), 2.0, true)
		elif kind == 1:
			canvas.draw_circle(p, rng.randf_range(1.4, 2.6), Color(0.12, 0.11, 0.19, 0.55))
		else:
			var w := rng.randf_range(8, 18)
			canvas.draw_line(p, p + Vector2(w, rng.randf_range(-4, 4)), Color(0.12, 0.11, 0.19, 0.4), 1.5, true)


static func _paint_paths(canvas: CanvasItem) -> void:
	var path_col := Color("302f49")
	var path_edge := Color(0.75, 0.78, 0.94, 0.10)
	var strips := [
		Rect2(120, 704, 800, 92),
		Rect2(900, 304, 640, 88),
		Rect2(764, 744, 840, 88),
		Rect2(120, 1186, 1500, 92),
		Rect2(1130, 440, 92, 420),
		Rect2(1400, 300, 220, 88),
		Rect2(1760, 566, 110, 80),
		Rect2(400, 896, 110, 80),
		Rect2(760, 1080, 80, 80),
		Rect2(1840, 900, 110, 80),
		Rect2(1600, 1070, 80, 110),
		Rect2(1770, 1270, 120, 80),
		Rect2(410, 546, 120, 76),
		Rect2(720, 320, 76, 80),
	]
	for raw in strips:
		var r: Rect2 = raw
		canvas.draw_rect(r, path_col)
		canvas.draw_line(r.position, Vector2(r.end.x, r.position.y), path_edge, 2.0)
		canvas.draw_line(Vector2(r.position.x, r.end.y), r.end, path_edge, 2.0)


static func _paint_rooms(canvas: CanvasItem) -> void:
	for z in ZONES:
		var r: Rect2 = z["rect"]
		var floor_col: Color = z["floor"]
		var accent: Color = z["accent"]
		canvas.draw_rect(r, floor_col)
		# 房间内地面纹理
		match str(z["id"]):
			"A":
				var y := r.position.y + 18.0
				while y < r.end.y:
					canvas.draw_line(Vector2(r.position.x + 8, y), Vector2(r.end.x - 8, y), Color(0.74, 0.55, 1.0, 0.075), 2.0)
					y += 26.0
			"B":
				var x := r.position.x + 16.0
				while x < r.end.x:
					canvas.draw_line(Vector2(x, r.position.y + 8), Vector2(x, r.end.y - 8), Color(0.37, 0.66, 0.89, 0.075), 2.0)
					x += 44.0
			"C":
				var gy := r.position.y + 16.0
				while gy < r.end.y:
					var gx := r.position.x + 16.0
					while gx < r.end.x:
						canvas.draw_rect(Rect2(gx, gy, 26, 26), Color(0.37, 0.89, 0.75, 0.06), false, 2.0)
						gx += 48.0
					gy += 48.0
			"D":
				var c := Vector2(1900, 1130)
				for i in range(7):
					canvas.draw_arc(c, 60.0 + float(i) * 34.0, 0, TAU, 48, Color(1.0, 0.79, 0.47, 0.07), 2.5, true)
		canvas.draw_rect(r.grow(-8), Color(accent.r, accent.g, accent.b, 0.22), false, 2.0)
		UI.draw_text(canvas, z["label"], "%s · %s" % [str(z["id"]), str(z["name"])], 28, Color(0.95, 0.92, 0.85, 0.22), true, false)
	# 中庭与升降台地面标注
	UI.draw_text(canvas, Vector2(1050, 928), "中庭 · PLAZA", 24, Color(0.95, 0.92, 0.85, 0.16), true, false)
	UI.draw_text(canvas, Vector2(1140, 1212), "南侧升降台", 22, Color(1.0, 0.79, 0.47, 0.5), true, false)
	# 升降台：切角底座 + 警示斜纹 + 双向箭头
	var pad := EXTRACTION_RECT
	canvas.draw_colored_polygon(UI.chamfer_points(Rect2(pad.position + Vector2(6, 8), pad.size), 16.0), Color(0, 0, 0, 0.3))
	canvas.draw_colored_polygon(UI.chamfer_points(pad, 16.0), Color("2c2a40"))
	var inner := pad.grow(-12)
	for i in range(7):
		var t := float(i) / 7.0
		var sx := inner.position.x + t * inner.size.x
		canvas.draw_line(Vector2(sx, inner.end.y), Vector2(minf(inner.end.x, sx + 70.0), inner.position.y + maxf(0.0, sx + 70.0 - inner.end.x)), Color(1.0, 0.79, 0.47, 0.16), 5.0, true)
	canvas.draw_polyline(UI.closed_polyline(UI.chamfer_points(pad, 16.0)), Color(1.0, 0.79, 0.47, 0.6), 2.5, true)
	var pc := pad.get_center()
	for k in range(2):
		var yy := pc.y - 6.0 + float(k) * 20.0
		canvas.draw_polyline(PackedVector2Array([
			Vector2(pc.x - 26, yy + 10), Vector2(pc.x, yy - 8), Vector2(pc.x + 26, yy + 10),
		]), Color(1.0, 0.79, 0.47, 0.65), 3.5, true)
	UI.draw_text_center(canvas, Rect2(pad.position.x, pad.end.y - 32, pad.size.x, 24), "LIFT 07", 13, Color(1.0, 0.79, 0.47, 0.6), true, false)


static func _paint_wall(canvas: CanvasItem, r: Rect2) -> void:
	canvas.draw_rect(Rect2(r.position + Vector2(8, 10), r.size), Color(0, 0, 0, 0.30))
	canvas.draw_rect(Rect2(r.position + Vector2(4, 5), r.size), Color("1c1b2d"))
	canvas.draw_rect(r, Color("585c84"))
	canvas.draw_rect(r.grow(-3.0), Color("62678f"))
	canvas.draw_line(r.position + Vector2(2, 2), Vector2(r.end.x - 2, r.position.y + 2), Color(0.76, 0.79, 0.95, 0.55), 2.0)
	canvas.draw_rect(r, Color("12111d"), false, 2.0)
	# 顶面接缝
	if r.size.x > r.size.y:
		var sx := r.position.x + 44.0
		while sx < r.end.x - 6.0:
			canvas.draw_line(Vector2(sx, r.position.y + 4), Vector2(sx, r.end.y - 4), Color(0.08, 0.08, 0.14, 0.22), 1.5)
			sx += 52.0
	else:
		var sy := r.position.y + 44.0
		while sy < r.end.y - 6.0:
			canvas.draw_line(Vector2(r.position.x + 4, sy), Vector2(r.end.x - 4, sy), Color(0.08, 0.08, 0.14, 0.22), 1.5)
			sy += 52.0


static func _paint_cover(canvas: CanvasItem, r: Rect2, style: String) -> void:
	match style:
		"mast":
			var c := r.get_center()
			canvas.draw_colored_polygon(UI.chamfer_points(Rect2(r.position + Vector2(7, 9), r.size), 16.0), Color(0, 0, 0, 0.32))
			canvas.draw_colored_polygon(UI.chamfer_points(r, 16.0), Color("3c3350"))
			canvas.draw_polyline(UI.closed_polyline(UI.chamfer_points(r, 16.0)), Color("16131f"), 2.5, true)
			canvas.draw_arc(c, 34.0, 0, TAU, 36, Color(0.37, 0.89, 0.75, 0.55), 3.0, true)
			canvas.draw_arc(c, 20.0, 0.4, 3.6, 24, Color(0.37, 0.89, 0.75, 0.8), 3.0, true)
			canvas.draw_circle(c, 11.0, Color("5fe3c0"))
			canvas.draw_circle(c, 5.0, Color("ecfff8"))
			canvas.draw_line(c + Vector2(0, -34), c + Vector2(0, -46), Color("16131f"), 3.0, true)
			canvas.draw_circle(c + Vector2(0, -48), 4.0, Color("ff6b5e"))
		"pedestal":
			var c2 := r.get_center()
			canvas.draw_set_transform(c2 + Vector2(7, 9), 0.0, Vector2(1.0, 0.86))
			canvas.draw_circle(Vector2.ZERO, 70.0, Color(0, 0, 0, 0.32))
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			canvas.draw_set_transform(c2, 0.0, Vector2(1.0, 0.86))
			canvas.draw_circle(Vector2.ZERO, 68.0, Color("3a3150"))
			canvas.draw_arc(Vector2.ZERO, 68.0, 0, TAU, 40, Color("16131f"), 3.0, true)
			canvas.draw_arc(Vector2.ZERO, 50.0, 0, TAU, 36, Color(0.37, 0.89, 0.75, 0.45), 3.0, true)
			canvas.draw_arc(Vector2.ZERO, 34.0, -0.4, 2.2, 24, Color(0.37, 0.89, 0.75, 0.75), 3.0, true)
			canvas.draw_circle(Vector2.ZERO, 15.0, Color("5fe3c0"))
			canvas.draw_circle(Vector2.ZERO, 6.0, Color("ecfff8"))
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"rack":
			canvas.draw_rect(Rect2(r.position + Vector2(5, 7), r.size), Color(0, 0, 0, 0.3))
			canvas.draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color("173331"))
			canvas.draw_rect(r, Color("2f6f68"))
			canvas.draw_rect(r, Color("0e1f1f"), false, 2.0)
			for i in range(5):
				var cx := r.position.x + 14.0 + float(i) * 23.0
				canvas.draw_circle(Vector2(cx, r.position.y + 18.0), 6.0, Color("5fe3c0"))
				canvas.draw_circle(Vector2(cx - 1.5, r.position.y + 16.5), 2.0, Color("ecfff8"))
		"planter":
			canvas.draw_rect(Rect2(r.position + Vector2(5, 7), r.size), Color(0, 0, 0, 0.3))
			canvas.draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color("2a241c"))
			canvas.draw_rect(r, Color("584a39"))
			canvas.draw_rect(r, Color("16131f"), false, 2.0)
			var c3 := r.get_center()
			canvas.draw_circle(c3 + Vector2(-8, -4), 15.0, Color("3f7a60"))
			canvas.draw_circle(c3 + Vector2(9, 3), 14.0, Color("559d7d"))
			canvas.draw_circle(c3 + Vector2(-2, 8), 12.0, Color("3f7a60"))
			canvas.draw_circle(c3 + Vector2(2, -9), 10.0, Color("6bb88f"))
		"container":
			canvas.draw_rect(Rect2(r.position + Vector2(7, 9), r.size), Color(0, 0, 0, 0.3))
			canvas.draw_rect(Rect2(r.position + Vector2(4, 5), r.size), Color("1b2034"))
			canvas.draw_rect(r, Color("56678e"))
			canvas.draw_rect(r.grow(-3.0), Color("62749d"))
			canvas.draw_rect(r, Color("101220"), false, 2.0)
			var horiz := r.size.x >= r.size.y
			if horiz:
				var rx := r.position.x + 16.0
				while rx < r.end.x - 8.0:
					canvas.draw_line(Vector2(rx, r.position.y + 5), Vector2(rx, r.end.y - 5), Color(0.06, 0.07, 0.13, 0.28), 2.0)
					rx += 20.0
			else:
				var ry := r.position.y + 16.0
				while ry < r.end.y - 8.0:
					canvas.draw_line(Vector2(r.position.x + 5, ry), Vector2(r.end.x - 5, ry), Color(0.06, 0.07, 0.13, 0.28), 2.0)
					ry += 20.0
			canvas.draw_rect(Rect2(r.position + Vector2(6, 6), Vector2(8, 8)), Color(1.0, 0.79, 0.47, 0.7), true)
		"desk":
			canvas.draw_rect(Rect2(r.position + Vector2(4, 6), r.size), Color(0, 0, 0, 0.3))
			canvas.draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color("382a3c"))
			canvas.draw_rect(r, Color("77607a"))
			canvas.draw_rect(r, Color("15111d"), false, 2.0)
			canvas.draw_rect(Rect2(r.position + Vector2(14, 9), Vector2(34, 18)), Color("c9b8d6"), true)
			canvas.draw_line(Vector2(r.position.x + 66, r.position.y + 10), Vector2(r.position.x + 66, r.end.y - 10), Color(0.08, 0.07, 0.13, 0.35), 2.0)
			canvas.draw_circle(Vector2(r.end.x - 24, r.position.y + 18), 6.0, Color("5fe3c0"))
		"shelf":
			canvas.draw_rect(Rect2(r.position + Vector2(4, 6), r.size), Color(0, 0, 0, 0.3))
			canvas.draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color("352838"))
			canvas.draw_rect(r, Color("6b586e"))
			canvas.draw_rect(r, Color("15111d"), false, 2.0)
			for i in range(4):
				var sy := r.position.y + 22.0 + float(i) * 40.0
				canvas.draw_line(Vector2(r.position.x + 5, sy), Vector2(r.end.x - 5, sy), Color(0.08, 0.07, 0.13, 0.4), 2.0)
		"cabinet":
			canvas.draw_rect(Rect2(r.position + Vector2(6, 8), r.size), Color(0, 0, 0, 0.3))
			canvas.draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color("221d31"))
			canvas.draw_rect(r, Color("5c557d"))
			canvas.draw_rect(r, Color("101220"), false, 2.0)
			canvas.draw_line(Vector2(r.position.x + 6, r.position.y + r.size.y * 0.5), Vector2(r.end.x - 6, r.position.y + r.size.y * 0.5), Color(0.08, 0.07, 0.13, 0.4), 2.0)
			canvas.draw_circle(Vector2(r.end.x - 12, r.position.y + 12), 3.5, Color("ffc978"))
		"pillar":
			canvas.draw_rect(Rect2(r.position + Vector2(7, 9), r.size), Color(0, 0, 0, 0.3))
			canvas.draw_rect(Rect2(r.position + Vector2(4, 5), r.size), Color("262235"))
			canvas.draw_colored_polygon(UI.chamfer_points(r, 10.0), Color("6a6688"))
			canvas.draw_polyline(UI.closed_polyline(UI.chamfer_points(r, 10.0)), Color("12111d"), 2.0, true)
			var c4 := r.get_center()
			canvas.draw_line(c4 + Vector2(-12, 0), c4 + Vector2(12, 0), Color(0.37, 0.89, 0.75, 0.55), 3.0, true)
			canvas.draw_line(c4 + Vector2(0, -12), c4 + Vector2(0, 12), Color(0.37, 0.89, 0.75, 0.55), 3.0, true)
		_:
			# crate 默认
			canvas.draw_rect(Rect2(r.position + Vector2(6, 8), r.size), Color(0, 0, 0, 0.3))
			canvas.draw_rect(Rect2(r.position + Vector2(4, 5), r.size), Color("4b2f27"))
			canvas.draw_rect(r, Color("b07253"))
			canvas.draw_rect(r.grow(-3.0), Color("bd7e5c"))
			canvas.draw_rect(r, Color("1a131c"), false, 2.0)
			canvas.draw_line(r.position + Vector2(5, 5), r.end - Vector2(5, 5), Color(0.25, 0.15, 0.13, 0.35), 2.5, true)
			canvas.draw_line(Vector2(r.end.x - 5, r.position.y + 5), Vector2(r.position.x + 5, r.end.y - 5), Color(0.25, 0.15, 0.13, 0.35), 2.5, true)
			canvas.draw_line(r.position + Vector2(4, 4), Vector2(r.end.x - 4, r.position.y + 4), Color(1.0, 0.79, 0.47, 0.35), 2.0)


static func _paint_lamps(canvas: CanvasItem) -> void:
	for raw in LAMPS:
		var p: Vector2 = raw
		canvas.draw_circle(p, 30.0, Color(1.0, 0.79, 0.47, 0.08))
		canvas.draw_circle(p, 18.0, Color(1.0, 0.79, 0.47, 0.16))
		canvas.draw_circle(p, 7.0, Color("1a1626"))
		canvas.draw_circle(p, 4.5, Color("ffc978"))


static func paint_static(canvas: CanvasItem) -> void:
	_paint_floor(canvas)
	_paint_paths(canvas)
	_paint_rooms(canvas)
	for raw in STRUCT_WALLS:
		_paint_wall(canvas, raw)
	for c in COVERS:
		_paint_cover(canvas, c["rect"], str(c["style"]))
	_paint_lamps(canvas)
