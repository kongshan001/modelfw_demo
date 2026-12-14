class_name FxLayer
extends Control

# Lightweight 4-point sparkle particles for level-up / scheme confirm / reset.
# Pure _draw(); no textures, no nodes per particle.

var _parts: Array = []
var _rings: Array = []


func setup() -> FxLayer:
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)
	return self


func burst(pos: Vector2, count: int = 22, color: Color = Color(1.0, 0.88, 0.52), spread: float = 150.0) -> void:
	for i in range(count):
		var ang: float = randf() * TAU
		var spd: float = randf_range(40.0, spread)
		_parts.append({
			"pos": pos + Vector2(randf_range(-8, 8), randf_range(-8, 8)),
			"vel": Vector2(cos(ang), sin(ang)) * spd + Vector2(0, -30),
			"life": randf_range(0.45, 0.85),
			"t": 0.0,
			"size": randf_range(4.0, 9.0),
			"col": color,
		})
	_rings.append({"pos": pos, "r": 10.0, "life": 0.38, "t": 0.0, "col": color})
	queue_redraw()


func _process(delta: float) -> void:
	if _parts.is_empty() and _rings.is_empty():
		return
	var keep: Array = []
	for p in _parts:
		p["t"] = float(p["t"]) + delta
		if float(p["t"]) < float(p["life"]):
			p["pos"] = p["pos"] + p["vel"] * delta
			p["vel"] = p["vel"] * (1.0 - 2.2 * delta) + Vector2(0, 60.0 * delta)
			keep.append(p)
	_parts = keep
	var keep_r: Array = []
	for r in _rings:
		r["t"] = float(r["t"]) + delta
		r["r"] = 10.0 + float(r["t"]) / float(r["life"]) * 46.0
		if float(r["t"]) < float(r["life"]):
			keep_r.append(r)
	_rings = keep_r
	queue_redraw()


func particle_count() -> int:
	return _parts.size()


func _draw() -> void:
	for r in _rings:
		var a: float = 1.0 - float(r["t"]) / float(r["life"])
		draw_arc(r["pos"], float(r["r"]), 0, TAU, 28, Color(r["col"].r, r["col"].g, r["col"].b, a * 0.6), 3.0, true)
	for p in _parts:
		var k: float = 1.0 - float(p["t"]) / float(p["life"])
		var col: Color = p["col"]
		col.a = clampf(k * 1.2, 0.0, 1.0)
		_star4(p["pos"], float(p["size"]) * (0.6 + 0.6 * k), col)


func _star4(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(8):
		var ang: float = -PI * 0.5 + float(i) * PI * 0.25
		var rr: float = r if i % 2 == 0 else r * 0.3
		pts.append(c + Vector2(cos(ang), sin(ang)) * rr)
	draw_colored_polygon(pts, col)
