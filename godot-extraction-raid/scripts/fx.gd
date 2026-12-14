extends Node2D
## 世界层特效池：曳光、命中飞溅粒子、浮动文字、扩散环、近战弧、冲刺残影。
## 单节点 _draw 批处理；world 暂停时一并暂停。

const UI = preload("res://scripts/ui_theme.gd")

var tracers: Array = []
var particles: Array = []
var floats: Array = []
var rings: Array = []
var arcs: Array = []
var ghosts: Array = []

var _rng := RandomNumberGenerator.new()
var _had_content := false


func _ready() -> void:
	z_index = 6
	_rng.seed = 20261214


func _process(delta: float) -> void:
	var any := false
	for i in range(tracers.size() - 1, -1, -1):
		tracers[i]["life"] = float(tracers[i]["life"]) - delta
		if float(tracers[i]["life"]) <= 0.0:
			tracers.remove_at(i)
		else:
			any = true
	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			particles.remove_at(i)
			continue
		any = true
		var vel: Vector2 = p["vel"]
		var drag: float = float(p["drag"])
		vel *= maxf(0.0, 1.0 - drag * delta)
		p["vel"] = vel
		p["pos"] = (p["pos"] as Vector2) + vel * delta
	for i in range(floats.size() - 1, -1, -1):
		var f: Dictionary = floats[i]
		f["life"] = float(f["life"]) - delta
		if float(f["life"]) <= 0.0:
			floats.remove_at(i)
			continue
		any = true
		f["pos"] = (f["pos"] as Vector2) + (f["vel"] as Vector2) * delta
		var fv: Vector2 = f["vel"]
		f["vel"] = Vector2(fv.x, fv.y * maxf(0.0, 1.0 - 2.2 * delta))
	for i in range(rings.size() - 1, -1, -1):
		rings[i]["life"] = float(rings[i]["life"]) - delta
		if float(rings[i]["life"]) <= 0.0:
			rings.remove_at(i)
		else:
			any = true
	for i in range(arcs.size() - 1, -1, -1):
		arcs[i]["life"] = float(arcs[i]["life"]) - delta
		if float(arcs[i]["life"]) <= 0.0:
			arcs.remove_at(i)
		else:
			any = true
	for i in range(ghosts.size() - 1, -1, -1):
		ghosts[i]["life"] = float(ghosts[i]["life"]) - delta
		if float(ghosts[i]["life"]) <= 0.0:
			ghosts.remove_at(i)
		else:
			any = true
	if any or _had_content:
		queue_redraw()
	_had_content = any


func add_tracer(from: Vector2, to: Vector2, color := Color("f7ecd7"), width := 2.0) -> void:
	tracers.append({"from": from, "to": to, "life": 0.085, "max": 0.085, "color": color, "width": width})


func spawn_sparks(pos: Vector2, dir: Vector2, color: Color, count := 7, speed := 230.0) -> void:
	var base_angle := dir.angle() if dir.length_squared() > 0.0001 else 0.0
	for _i in range(count):
		var ang := base_angle + _rng.randf_range(-0.9, 0.9)
		var sp := speed * _rng.randf_range(0.35, 1.0)
		var life := _rng.randf_range(0.22, 0.42)
		particles.append({
			"pos": pos + Vector2(_rng.randf_range(-4, 4), _rng.randf_range(-4, 4)),
			"vel": Vector2(cos(ang), sin(ang)) * sp,
			"life": life, "max": life, "size": _rng.randf_range(1.6, 3.4),
			"color": color, "drag": 3.4,
		})


func spawn_hit_burst(pos: Vector2, dir: Vector2, color: Color, count := 12) -> void:
	var base_angle := dir.angle() if dir.length_squared() > 0.0001 else 0.0
	for _i in range(count):
		var ang := base_angle + _rng.randf_range(-1.15, 1.15)
		var sp := _rng.randf_range(90.0, 340.0)
		var life := _rng.randf_range(0.25, 0.55)
		var col: Color = color
		var roll := _rng.randf()
		if roll > 0.72:
			col = Color("fff4e0")
		elif roll > 0.5:
			col = color.darkened(0.28)
		particles.append({
			"pos": pos + Vector2(_rng.randf_range(-5, 5), _rng.randf_range(-5, 5)),
			"vel": Vector2(cos(ang), sin(ang)) * sp,
			"life": life, "max": life, "size": _rng.randf_range(1.8, 4.2),
			"color": col, "drag": 3.0,
		})
	add_ring(pos, 22.0, color, 2.0, 0.22)


func add_float(pos: Vector2, text: String, color: Color, size := 16, vy := -34.0) -> void:
	floats.append({"pos": pos, "vel": Vector2(0, vy), "text": text, "color": color, "life": 0.85, "max": 0.85, "size": size, "bold": true})


func add_ring(pos: Vector2, radius: float, color: Color, width := 2.5, dur := 0.35) -> void:
	rings.append({"pos": pos, "radius": radius, "life": dur, "max": dur, "color": color, "width": width})


func add_arc(pos: Vector2, angle: float, spread: float, radius: float, color: Color, width := 4.0, dur := 0.18) -> void:
	arcs.append({"pos": pos, "angle": angle, "spread": spread, "radius": radius, "life": dur, "max": dur, "color": color, "width": width})


func add_ghost(pos: Vector2, angle: float, color: Color) -> void:
	ghosts.append({"pos": pos, "angle": angle, "life": 0.24, "max": 0.24, "color": color})


func _draw() -> void:
	for g in ghosts:
		var ga := float(g["life"]) / float(g["max"])
		draw_circle(g["pos"], 11.0, Color(g["color"].r, g["color"].g, g["color"].b, 0.28 * ga))
		draw_arc(g["pos"], 12.0, 0, TAU, 20, Color(g["color"].r, g["color"].g, g["color"].b, 0.5 * ga), 2.0, true)
	for tr in tracers:
		var ta := float(tr["life"]) / float(tr["max"])
		var col: Color = tr["color"]
		draw_line(tr["from"], tr["to"], Color(col.r, col.g, col.b, ta * 0.95), float(tr["width"]), true)
	for p in particles:
		var pa := float(p["life"]) / float(p["max"])
		var pc: Color = p["color"]
		draw_circle(p["pos"], float(p["size"]) * (0.45 + 0.55 * pa), Color(pc.r, pc.g, pc.b, pa))
	for rg in rings:
		var rratio := 1.0 - float(rg["life"]) / float(rg["max"])
		var rad := float(rg["radius"]) * (0.35 + 0.65 * rratio)
		var rc: Color = rg["color"]
		draw_arc(rg["pos"], rad, 0, TAU, 28, Color(rc.r, rc.g, rc.b, (1.0 - rratio) * 0.85), float(rg["width"]), true)
	for a in arcs:
		var aa := float(a["life"]) / float(a["max"])
		var ac: Color = a["color"]
		var ang: float = float(a["angle"])
		var spread: float = float(a["spread"])
		draw_arc(a["pos"], float(a["radius"]), ang - spread * 0.5, ang + spread * 0.5, 16, Color(ac.r, ac.g, ac.b, aa * 0.9), float(a["width"]), true)
	for f in floats:
		var fa := float(f["life"]) / float(f["max"])
		var fc: Color = f["color"]
		var alpha := clampf(fa * 1.6, 0.0, 1.0)
		var fp: Vector2 = f["pos"]
		UI.draw_text_center(self, Rect2(fp.x - 120.0, fp.y - 14.0, 240.0, 28.0), str(f["text"]), int(f["size"]), Color(fc.r, fc.g, fc.b, alpha), true, true)
