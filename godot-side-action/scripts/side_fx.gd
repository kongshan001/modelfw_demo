class_name SideFx
extends Node2D

# 池化/数组式 VFX：月牙斩击弧、火花、冲击星、扩散环、残影、刀光拖尾、冲击帧速度线、伤害数字（HUD 绘制）。
# 节点材质为加色混合（CanvasItemMaterial.BLEND_MODE_ADD）；hitstop 期间由 game 暂停 update → 冲击定格。

var arcs: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var bursts: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var dusts: Array[Dictionary] = []
var afterimages: Array[Dictionary] = []
var numbers: Array[Dictionary] = []
var impacts: Array[Dictionary] = []
var trail_pts: Array[Dictionary] = []
var trail_color: Color = SideData.C_CYAN
var trail_max_age: float = 0.22
var total_spawned: int = 0

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	# 普通 alpha 混合：白天亮背景上也能读出月牙弧/火花的颜色（加色会被亮天空洗白）
	z_index = 5
	_rng.seed = 20261215


func clear() -> void:
	arcs.clear()
	rings.clear()
	bursts.clear()
	sparks.clear()
	dusts.clear()
	afterimages.clear()
	numbers.clear()
	impacts.clear()
	trail_pts.clear()
	queue_redraw()


func update(dt: float) -> void:
	total_spawned = 0
	_age_list(arcs, dt)
	_age_list(rings, dt)
	_age_list(bursts, dt)
	_age_list(impacts, dt)
	_age_list(afterimages, dt)
	var i: int = sparks.size() - 1
	while i >= 0:
		var s: Dictionary = sparks[i]
		s["age"] = float(s["age"]) + dt
		if float(s["age"]) >= float(s["life"]):
			sparks.remove_at(i)
		else:
			var vel: Vector2 = s["vel"]
			vel.y += float(s.get("grav", 600.0)) * dt
			vel *= maxf(0.0, 1.0 - float(s.get("drag", 1.5)) * dt)
			s["vel"] = vel
			s["pos"] = Vector2(s["pos"]) + vel * dt
		i -= 1
	i = dusts.size() - 1
	while i >= 0:
		var d: Dictionary = dusts[i]
		d["age"] = float(d["age"]) + dt
		if float(d["age"]) >= float(d["life"]):
			dusts.remove_at(i)
		else:
			var dpos: Vector2 = d["pos"]
			var dvel: Vector2 = d["vel"]
			dpos += dvel * dt
			dvel *= maxf(0.0, 1.0 - 2.0 * dt)
			d["pos"] = dpos
			d["vel"] = dvel
		i -= 1
	i = numbers.size() - 1
	while i >= 0:
		var n: Dictionary = numbers[i]
		n["age"] = float(n["age"]) + dt
		if float(n["age"]) >= float(n["life"]):
			numbers.remove_at(i)
		else:
			var npos: Vector2 = n["pos"]
			n["pos"] = npos + Vector2(0.0, float(n["vy"]) * dt)
			n["vy"] = float(n["vy"]) + 140.0 * dt
		i -= 1
	i = trail_pts.size() - 1
	while i >= 0:
		var tp: Dictionary = trail_pts[i]
		tp["age"] = float(tp["age"]) + dt
		if float(tp["age"]) >= trail_max_age:
			trail_pts.remove_at(i)
		i -= 1
	queue_redraw()


func _age_list(arr: Array[Dictionary], dt: float) -> void:
	var i: int = arr.size() - 1
	while i >= 0:
		var e: Dictionary = arr[i]
		e["age"] = float(e["age"]) + dt
		if float(e["age"]) >= float(e["life"]):
			arr.remove_at(i)
		i -= 1


# ---------------- 生成接口 ----------------

func spawn_slash(pos: Vector2, facing: int, data: Dictionary, color_override: Color = Color(0, 0, 0, 0)) -> void:
	var col: Color = color_override if color_override.a > 0.001 else data.get("arc_color", SideData.C_CYAN)
	var sweep: float = float(data.get("arc_sweep", 160.0))
	arcs.append({
		"age": 0.0, "life": float(data.get("arc_life", 0.2)), "pos": pos, "facing": facing,
		"radius": float(data.get("arc_radius", 100.0)), "start": float(data.get("arc_start", -70.0)),
		"sweep": sweep, "width": float(data.get("arc_width", 34.0)), "color": col,
	})
	total_spawned += 1


func spawn_hit(pos: Vector2, dir: int, color: Color, big: bool) -> void:
	var size: float = 52.0 if big else 34.0
	bursts.append({"age": 0.0, "life": 0.13, "pos": pos, "size": size, "color": color})
	rings.append({"age": 0.0, "life": 0.20, "pos": pos, "r0": 8.0, "r1": 74.0 if big else 46.0,
		"width": 5.0 if big else 3.0, "color": color})
	spawn_sparks(pos, dir, color, 22 if big else 11, 260.0, 650.0 if big else 520.0)
	# 白色高亮火花
	spawn_sparks(pos, dir, Color(1, 1, 1, 0.9), 4 if big else 2, 180.0, 380.0)


func spawn_sparks(pos: Vector2, dir: int, color: Color, count: int, spd_min: float, spd_max: float) -> void:
	var base_ang: float = 0.0 if dir >= 0 else PI
	for _i in range(count):
		var ang: float = base_ang + _rng.randf_range(-1.25, 1.25)
		var spd: float = _rng.randf_range(spd_min, spd_max)
		sparks.append({
			"pos": pos + Vector2(_rng.randf_range(-6.0, 6.0), _rng.randf_range(-6.0, 6.0)),
			"vel": Vector2(cos(ang), sin(ang) * 0.85 - 0.15) * spd,
			"age": 0.0, "life": _rng.randf_range(0.18, 0.40),
			"color": Color(color.r, color.g, color.b, 0.95),
			"len": _rng.randf_range(8.0, 18.0), "width": _rng.randf_range(1.6, 2.8),
			"grav": 620.0, "drag": 1.8,
		})
	total_spawned += 1


func spawn_ring(pos: Vector2, r0: float, r1: float, color: Color, life: float, width: float) -> void:
	rings.append({"age": 0.0, "life": life, "pos": pos, "r0": r0, "r1": r1, "width": width, "color": color})
	total_spawned += 1


func spawn_impact(pos: Vector2) -> void:
	impacts.append({"age": 0.0, "life": 0.18, "pos": pos, "seed": _rng.randi() % 360})
	bursts.append({"age": 0.0, "life": 0.16, "pos": pos, "size": 86.0, "color": Color(1, 0.95, 0.85)})
	total_spawned += 1


func spawn_afterimage(pos: Vector2, facing: int, pose: Dictionary, scarf_local: PackedVector2Array, color: Color, life: float) -> void:
	afterimages.append({
		"pos": pos, "facing": facing, "pose": pose.duplicate(), "scarf": scarf_local.duplicate(),
		"age": 0.0, "life": life, "color": color,
	})
	total_spawned += 1


func spawn_dust(pos: Vector2, count: int, color: Color) -> void:
	for _i in range(count):
		var ang: float = _rng.randf_range(-PI, 0.0)
		var spd: float = _rng.randf_range(30.0, 130.0)
		dusts.append({
			"pos": pos + Vector2(_rng.randf_range(-12.0, 12.0), _rng.randf_range(-4.0, 2.0)),
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd * 0.5),
			"age": 0.0, "life": _rng.randf_range(0.25, 0.5),
			"size": _rng.randf_range(4.0, 10.0), "color": Color(color.r, color.g, color.b, 0.42),
		})
	total_spawned += 1


func spawn_damage_number(pos: Vector2, amount: int, color: Color, big: bool) -> void:
	var stagger: int = numbers.size()
	var ox: float = float((stagger * 37) % 64) - 32.0
	var oy: float = float((stagger * 29) % 48) - 24.0
	numbers.append({
		"pos": pos + Vector2(_rng.randf_range(-8.0, 8.0) + ox, oy), "vy": -150.0 if big else -120.0,
		"age": 0.0, "life": 0.9 if big else 0.75, "text": str(amount), "color": color,
		"size": 40 if big else 28, "big": big,
	})
	total_spawned += 1


func push_trail(pos: Vector2, color: Color) -> void:
	trail_color = color
	trail_pts.append({"pos": pos, "age": 0.0})
	while trail_pts.size() > 24:
		trail_pts.pop_front()


# ---------------- 绘制 ----------------

func _draw() -> void:
	var b: SideBatch = SideBatch.new()
	for a in afterimages:
		_draw_afterimage(b, a)
	for r in rings:
		_draw_ring(b, r)
	for arc in arcs:
		_draw_arc(b, arc)
	_draw_trail(b)
	for bu in bursts:
		_draw_burst(b, bu)
	for sp in sparks:
		_draw_spark(b, sp)
	for d in dusts:
		var p: float = float(d["age"]) / float(d["life"])
		var alpha: float = (1.0 - p) * float(d["color"].a)
		var r: float = float(d["size"]) * (1.0 + p * 1.8)
		b.draw_circle(Vector2(d["pos"]), r, Color(d["color"].r, d["color"].g, d["color"].b, alpha), true, -1.0, true)
	for im in impacts:
		_draw_impact(b, im)
	b.flush(self)


func _draw_afterimage(b: SideBatch, a: Dictionary) -> void:
	var p: float = float(a["age"]) / float(a["life"])
	var c: Color = a["color"]
	var ghost := Color(c.r, c.g, c.b, c.a * (1.0 - p) * (1.0 - p))
	b.draw_set_transform(Vector2(a["pos"]), 0.0, Vector2.ONE)
	SideArt.draw_hero(b, a["pose"], int(a["facing"]), a["scarf"], {"ghost": ghost})
	b.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_ring(b: SideBatch, r: Dictionary) -> void:
	var p: float = clampf(float(r["age"]) / float(r["life"]), 0.0, 1.0)
	var ease_p: float = 1.0 - (1.0 - p) * (1.0 - p)
	var radius: float = lerpf(float(r["r0"]), float(r["r1"]), ease_p)
	var c: Color = r["color"]
	var alpha: float = (1.0 - p) * c.a
	b.draw_arc(Vector2(r["pos"]), radius, 0.0, TAU, 36, Color(c.r, c.g, c.b, alpha), float(r["width"]) * (1.0 - p * 0.5), true)


func _draw_arc(b: SideBatch, a: Dictionary) -> void:
	var p: float = clampf(float(a["age"]) / float(a["life"]), 0.0, 1.0)
	var fade: float = pow(1.0 - p, 1.25)
	if fade <= 0.01:
		return
	var reveal: float = clampf(float(a["age"]) / (float(a["life"]) * 0.38), 0.0, 1.0)
	reveal = 1.0 - (1.0 - reveal) * (1.0 - reveal)
	var col: Color = a["color"]
	var start_deg: float = float(a["start"])
	var sweep_deg: float = float(a["sweep"]) * reveal
	if absf(sweep_deg) < 6.0:
		return
	var radius: float = float(a["radius"]) * (1.0 + 0.07 * p)
	var width: float = float(a["width"])
	var pos: Vector2 = a["pos"]
	var facing: int = int(a["facing"])
	var seg := 18
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var cols_o := PackedColorArray()
	var cols_i := PackedColorArray()
	for i in range(seg + 1):
		var tt: float = float(i) / float(seg)
		var ang_deg: float = start_deg + sweep_deg * tt
		if facing < 0:
			ang_deg = 180.0 - ang_deg
		var ang: float = deg_to_rad(ang_deg)
		var dirv := Vector2(cos(ang), sin(ang))
		var shape: float = sin(PI * tt)
		var ro: float = radius * (0.94 + 0.07 * sin(PI * tt))
		var ri: float = ro - width * (0.18 + 0.82 * shape)
		outer.append(pos + dirv * ro)
		inner.append(pos + dirv * ri)
		var ca: float = fade * (0.45 + 0.55 * shape)
		cols_o.append(Color(col.r, col.g, col.b, ca).lerp(Color(1, 1, 1, ca), 0.22))
		cols_i.append(Color(col.r, col.g, col.b, ca * 0.62))
	var poly := PackedVector2Array()
	var cols := PackedColorArray()
	for i in range(seg + 1):
		poly.append(outer[i])
		cols.append(cols_o[i])
	for i in range(seg, -1, -1):
		poly.append(inner[i])
		cols.append(cols_i[i])
	if poly.size() >= 3:
		b.draw_polygon(poly, cols)
	# 亮芯细弧
	var core := PackedVector2Array()
	for i in range(seg + 1):
		var tt2: float = float(i) / float(seg)
		var ang_deg2: float = start_deg + sweep_deg * tt2
		if facing < 0:
			ang_deg2 = 180.0 - ang_deg2
		var ang2: float = deg_to_rad(ang_deg2)
		var dirv2 := Vector2(cos(ang2), sin(ang2))
		var shape2: float = sin(PI * tt2)
		core.append(pos + dirv2 * (radius * (0.94 + 0.07 * sin(PI * tt2)) - width * 0.14))
	if core.size() >= 2:
		b.draw_polyline(core, Color(1, 1, 1, fade * 0.85), maxf(1.5, width * 0.12), true)


func _draw_trail(b: SideBatch) -> void:
	var n: int = trail_pts.size()
	if n < 2:
		return
	for i in range(n - 1):
		var p0: Vector2 = trail_pts[i]["pos"]
		var p1: Vector2 = trail_pts[i + 1]["pos"]
		var tt: float = float(i) / float(n - 1)
		var age: float = float(trail_pts[i]["age"])
		var life_f: float = clampf(1.0 - age / trail_max_age, 0.0, 1.0)
		var w: float = maxf(1.0, lerpf(1.0, 12.0, tt) * (0.4 + 0.6 * life_f))
		var c := Color(trail_color.r, trail_color.g, trail_color.b, 0.32 * life_f * tt) \
			.lerp(Color(1, 1, 1, 0.5 * life_f * tt), 0.45)
		b.draw_line(p0, p1, c, w, true)


func _draw_burst(b: SideBatch, bu: Dictionary) -> void:
	var p: float = clampf(float(bu["age"]) / float(bu["life"]), 0.0, 1.0)
	var c: Color = bu["color"]
	var alpha: float = 1.0 - p
	var size: float = float(bu["size"]) * (0.55 + 0.75 * p)
	var pos: Vector2 = bu["pos"]
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in range(8):
		var ang: float = TAU * float(i) / 8.0 + p * 0.8
		var r: float = size if i % 2 == 0 else size * 0.28
		pts.append(pos + Vector2(cos(ang), sin(ang)) * r)
		cols.append(Color(c.r, c.g, c.b, alpha * (0.95 if i % 2 == 0 else 0.55)).lerp(Color(1, 1, 1, alpha), 0.5))
	b.draw_polygon(pts, cols)
	b.draw_circle(pos, size * 0.28 * (1.0 - p * 0.5), Color(1, 1, 1, alpha * 0.8), true, -1.0, true)


func _draw_spark(b: SideBatch, s: Dictionary) -> void:
	var p: float = clampf(float(s["age"]) / float(s["life"]), 0.0, 1.0)
	var c: Color = s["color"]
	var pos: Vector2 = s["pos"]
	var vel: Vector2 = s["vel"]
	var dir: Vector2 = vel.normalized() if vel.length() > 0.01 else Vector2.RIGHT
	var ln: float = float(s["len"]) * (1.0 - p * 0.6)
	b.draw_line(pos, pos - dir * ln, Color(c.r, c.g, c.b, c.a * (1.0 - p)), float(s["width"]) * (1.0 - p * 0.5), true)


func _draw_impact(b: SideBatch, im: Dictionary) -> void:
	var p: float = clampf(float(im["age"]) / float(im["life"]), 0.0, 1.0)
	var alpha: float = (1.0 - p) * 0.9
	var pos: Vector2 = im["pos"]
	var seed_d: float = deg_to_rad(float(im["seed"]))
	var count := 18
	for i in range(count):
		var ang: float = seed_d + TAU * float(i) / float(count)
		var dirv := Vector2(cos(ang), sin(ang))
		var r0: float = 70.0 + 90.0 * p
		var r1: float = 260.0 + 260.0 * p * (0.6 + 0.4 * sin(float(i) * 2.3))
		b.draw_line(pos + dirv * r0, pos + dirv * r1, Color(1, 1, 1, alpha * 0.85), 2.2 + 1.6 * (1.0 - p), true)
