class_name CreekRiverArt
extends Node2D
# 水道前景美术（原创）：一次性把石头 / 芦苇 / 睡莲 / 花簇 / 木闸门 拼成**单个带顶点色的 ArrayMesh**，
# _draw() 里一次 draw_mesh → 1 draw call（避免几十上百条 draw_* 命令各自成 dc）。
# 仅在 queue_redraw()（河道重建 / 闸门开关 / 重置）时重建网格。

var model: RiverModel
var gate_closed := false

var _verts := PackedVector2Array()
var _cols := PackedColorArray()
var _idx := PackedInt32Array()
var _mesh: ArrayMesh

const REED_CLUSTERS := [
	{"x": 92, "top": true, "n": 6}, {"x": 300, "top": true, "n": 7}, {"x": 548, "top": true, "n": 8},
	{"x": 772, "top": true, "n": 6}, {"x": 986, "top": true, "n": 7}, {"x": 1196, "top": true, "n": 5},
	{"x": 52, "top": false, "n": 6}, {"x": 238, "top": false, "n": 7}, {"x": 472, "top": false, "n": 6},
	{"x": 706, "top": false, "n": 8}, {"x": 898, "top": false, "n": 6}, {"x": 1128, "top": false, "n": 6},
	{"x": 1260, "top": false, "n": 5},
]
const LILIES := [
	Vector3(168, 392, 15), Vector3(204, 372, 11), Vector3(732, 470, 14), Vector3(772, 448, 10),
	Vector3(1104, 378, 13), Vector3(1136, 364, 9), Vector3(336, 318, 11), Vector3(590, 470, 10),
]
const FLOWER_SPOTS := [
	[120, true], [268, true], [420, false], [604, true], [690, false], [840, true], [940, false],
	[1060, true], [1210, false], [180, false], [816, false], [514, true],
]


func setup(m: RiverModel) -> void:
	model = m
	queue_redraw()


func _draw() -> void:
	if model == null:
		return
	_build()
	draw_mesh(_mesh, null)


# ------------------------------------------------------------------ 几何累积

func _v(p: Vector2, c: Color) -> int:
	_verts.append(p)
	_cols.append(c)
	return _verts.size() - 1


func _add_poly(pts: PackedVector2Array, c: Color) -> void:
	if pts.size() < 3:
		return
	var ctr := Vector2.ZERO
	for p in pts:
		ctr += p
	ctr /= float(pts.size())
	var ci := _v(ctr, c)
	var base := _verts.size()
	for p in pts:
		_v(p, c)
	var n := pts.size()
	for i in n:
		var a := base + i
		var b := base + (i + 1) % n
		_idx.append(ci)
		_idx.append(a)
		_idx.append(b)


func _add_seg(a: Vector2, b: Vector2, w: float, c: Color) -> void:
	var d := b - a
	if d.length_squared() < 0.000001:
		return
	d = d.normalized()
	var nrm := Vector2(-d.y, d.x) * (w * 0.5)
	var i0 := _v(a + nrm, c)
	var i1 := _v(a - nrm, c)
	var i2 := _v(b - nrm, c)
	var i3 := _v(b + nrm, c)
	_idx.append(i0)
	_idx.append(i1)
	_idx.append(i2)
	_idx.append(i0)
	_idx.append(i2)
	_idx.append(i3)


func _add_polyline(pts: PackedVector2Array, w: float, c: Color) -> void:
	for i in range(pts.size() - 1):
		_add_seg(pts[i], pts[i + 1], w, c)


func _add_outline(pts: PackedVector2Array, w: float, c: Color) -> void:
	var n := pts.size()
	for i in n:
		_add_seg(pts[i], pts[(i + 1) % n], w, c)


func _add_circle(c: Vector2, r: float, col: Color, n: int = 12) -> void:
	_add_poly(_ellipse_poly(c, r, r, 0.0, n), col)


func _ellipse_poly(c: Vector2, rx: float, ry: float, rot: float = 0.0, n: int = 18) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(n)
	var cr := cos(rot)
	var sr := sin(rot)
	for i in n:
		var a := TAU * float(i) / float(n)
		var x := cos(a) * rx
		var y := sin(a) * ry
		pts[i] = c + Vector2(x * cr - y * sr, x * sr + y * cr)
	return pts


func _add_ellipse(c: Vector2, rx: float, ry: float, rot: float, col: Color, n: int = 16) -> void:
	_add_poly(_ellipse_poly(c, rx, ry, rot, n), col)


func _blob_poly(c: Vector2, r: float, rng: RandomNumberGenerator, n: int = 12, wobble: float = 0.16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(n)
	for i in n:
		var a := TAU * float(i) / float(n)
		var rr := r * (1.0 + rng.randf_range(-wobble, wobble))
		pts[i] = c + Vector2(cos(a) * rr, sin(a) * rr)
	return pts


func _add_rot_rect(center: Vector2, axis: Vector2, half_len: float, half_thick: float, col: Color) -> void:
	var perp := Vector2(-axis.y, axis.x)
	var pts := PackedVector2Array([
		center - axis * half_len - perp * half_thick,
		center + axis * half_len - perp * half_thick,
		center + axis * half_len + perp * half_thick,
		center - axis * half_len + perp * half_thick,
	])
	_add_poly(pts, col)
	_add_outline(pts, 1.8, Color(0.12, 0.09, 0.06))


# ------------------------------------------------------------------ 构建

func _build() -> void:
	_verts = PackedVector2Array()
	_cols = PackedColorArray()
	_idx = PackedInt32Array()
	_add_lilies()
	_add_rocks()
	_add_reeds()
	_add_flowers()
	_add_gate()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_COLOR] = _cols
	arrays[Mesh.ARRAY_INDEX] = _idx
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


func _add_lilies() -> void:
	for i in LILIES.size():
		var l: Vector3 = LILIES[i]
		var p := Vector2(l.x, l.y)
		if not model.is_water(p):
			continue
		var r := l.z
		var rot := float(i) * 0.9 + 0.3
		_add_ellipse(p + Vector2(2.0, 2.5), r * 1.04, r * 0.80, rot, Color(0.05, 0.14, 0.14, 0.30), 16)
		_add_ellipse(p, r, r * 0.76, rot, Color(0.22, 0.46, 0.29), 16)
		_add_ellipse(p + Vector2(-1.0, -1.0), r * 0.78, r * 0.58, rot, Color(0.34, 0.60, 0.36), 16)
		var dir := Vector2(cos(rot - 0.4), sin(rot - 0.4) * 0.76)
		_add_seg(p, p + dir * r * 0.95, 1.6, Color(0.12, 0.26, 0.20, 0.9))
		_add_circle(p + Vector2(0.6, 0.6), 1.6, Color(0.80, 0.90, 0.70, 0.8), 8)
		if i % 3 == 0:
			_add_circle(p + Vector2(-r * 0.2, -r * 0.12), 3.2, Color(0.96, 0.94, 0.82), 10)
			_add_circle(p + Vector2(-r * 0.2, -r * 0.12), 1.4, Color(0.98, 0.82, 0.38), 8)


func _add_rocks() -> void:
	for i in model.rocks.size():
		var rock: Dictionary = model.rocks[i]
		var p: Vector2 = rock["pos"]
		var r: float = rock["r"]
		var rng := RandomNumberGenerator.new()
		rng.seed = 700 + i * 131
		_add_ellipse(p + Vector2(r * 0.22, r * 0.34), r * 1.08, r * 0.58, -0.08, Color(0.03, 0.09, 0.10, 0.42), 16)
		var base := _blob_poly(p + Vector2(0.0, r * 0.05), r * 1.02, rng, 12, 0.10)
		_add_poly(base, Color(0.24, 0.23, 0.21))
		_add_poly(_blob_poly(p + Vector2(-r * 0.03, -r * 0.04), r * 0.90, rng, 12, 0.09), Color(0.43, 0.41, 0.36))
		_add_poly(_blob_poly(p + Vector2(-r * 0.22, -r * 0.24), r * 0.56, rng, 10, 0.12), Color(0.60, 0.57, 0.50))
		_add_poly(_blob_poly(p + Vector2(-r * 0.30, -r * 0.32), r * 0.26, rng, 8, 0.15), Color(0.76, 0.73, 0.64, 0.9))
		for k in 3:
			var ang := rng.randf_range(-2.6, -0.6)
			var mp := p + Vector2(cos(ang), sin(ang)) * r * rng.randf_range(0.25, 0.62)
			var mr := r * rng.randf_range(0.15, 0.26)
			var mc := Color(0.40, 0.56, 0.24) if k != 1 else Color(0.56, 0.68, 0.30)
			_add_poly(_blob_poly(mp, mr, rng, 8, 0.2), mc)
			if k == 2:
				_add_circle(mp + Vector2(mr * 0.5, -mr * 0.4), mr * 0.42, Color(0.82, 0.52, 0.24), 8)
		_add_outline(base, 2.0, Color(0.11, 0.13, 0.12, 0.88))


func _add_reeds() -> void:
	for ci in REED_CLUSTERS.size():
		var cl: Dictionary = REED_CLUSTERS[ci]
		var cx: float = cl["x"]
		var top: bool = cl["top"]
		var n: int = cl["n"]
		var bank := model.bank_edge_y(cx, top)
		var rng := RandomNumberGenerator.new()
		rng.seed = 300 + ci * 97
		for j in n:
			var bx := cx + rng.randf_range(-30.0, 30.0)
			var base_y := bank + (-rng.randf_range(2.0, 10.0) if top else rng.randf_range(2.0, 10.0))
			var base := Vector2(bx, base_y)
			var hgt := rng.randf_range(26.0, 54.0)
			var lean := rng.randf_range(-9.0, 9.0)
			var tip := base + Vector2(lean, -hgt)
			var mid := base + Vector2(lean * 0.35 + rng.randf_range(-2.0, 2.0), -hgt * 0.55)
			var col := Color(0.24, 0.40, 0.20).lerp(Color(0.48, 0.62, 0.30), rng.randf())
			_add_polyline(PackedVector2Array([base, mid, tip]), rng.randf_range(1.8, 3.0), col)
			for l in 2:
				var lp := base.lerp(tip, rng.randf_range(0.25, 0.65))
				var ldir := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.7, 0.1)).normalized()
				_add_seg(lp, lp + ldir * rng.randf_range(9.0, 17.0), 1.6, col.lerp(Color(0.30, 0.50, 0.24), 0.5))
			if j % 2 == 0:
				var rot := -PI * 0.5 + lean * 0.02
				_add_ellipse(tip + Vector2(lean * 0.1, -6.0), 2.6, rng.randf_range(7.0, 11.0), rot, Color(0.44, 0.31, 0.16), 10)
				_add_ellipse(tip + Vector2(lean * 0.1 - 0.8, -7.4), 1.3, 5.5, rot, Color(0.62, 0.47, 0.25, 0.9), 8)


func _add_flowers() -> void:
	for fi in FLOWER_SPOTS.size():
		var sp: Array = FLOWER_SPOTS[fi]
		var cx: float = float(sp[0])
		var top: bool = sp[1]
		var bank := model.bank_edge_y(cx, top)
		var rng := RandomNumberGenerator.new()
		rng.seed = 550 + fi * 57
		for j in 4:
			var p := Vector2(cx + rng.randf_range(-26.0, 26.0), bank + (-rng.randf_range(14.0, 34.0) if top else rng.randf_range(14.0, 34.0)))
			var col := Color(0.96, 0.94, 0.84) if j % 2 == 0 else Color(0.98, 0.86, 0.48)
			for k in 5:
				var a := TAU * float(k) / 5.0 + rng.randf() * 0.4
				_add_circle(p + Vector2(cos(a), sin(a)) * 2.6, 1.7, col, 8)
			_add_circle(p, 1.5, Color(0.95, 0.68, 0.22), 8)
		for j in 5:
			var bx := cx + rng.randf_range(-34.0, 34.0)
			var by := bank + (-rng.randf_range(4.0, 18.0) if top else rng.randf_range(4.0, 18.0))
			for k in 3:
				var a2 := rng.randf_range(-0.7, 0.7)
				var l := rng.randf_range(6.0, 12.0)
				_add_seg(Vector2(bx, by), Vector2(bx + sin(a2) * l, by - cos(a2) * l), 1.4, Color(0.30, 0.48, 0.24, 0.9))


func _add_gate() -> void:
	var x := model.gate_x
	var k := model.nearest_sample_x(x)
	var c: Vector2 = model.s_pos[k]
	var tan: Vector2 = model.s_tan[k]
	var nrm := Vector2(-tan.y, tan.x)
	if nrm.y < 0.0:
		nrm = -nrm
	var w: float = model.s_w[k]
	var top := c - nrm * w
	var bot := c + nrm * w
	for post_c in [top - nrm * 9.0, bot + nrm * 9.0]:
		_add_rot_rect(post_c, nrm, 12.0, 6.5, Color(0.30, 0.20, 0.11))
		_add_rot_rect(post_c - Vector2(1.2, 1.2), nrm, 10.0, 3.6, Color(0.62, 0.44, 0.24))
		_add_circle(post_c + Vector2(-2.0, -2.0), 2.2, Color(0.82, 0.66, 0.40), 8)
	var half_len := w - 8.0
	if gate_closed:
		_add_board(c, nrm, half_len, 7.0, false)
		_add_board(c - nrm * (w * 0.46), nrm, 14.0, 11.0, true)
		_add_board(c + nrm * (w * 0.46), nrm, 14.0, 11.0, true)
	else:
		_add_board(top - nrm * 22.0, nrm, half_len * 0.72, 5.5, false)


func _add_board(center: Vector2, axis: Vector2, half_len: float, half_thick: float, cross: bool) -> void:
	var perp := Vector2(-axis.y, axis.x)
	var pl := PackedVector2Array([
		center - axis * half_len - perp * half_thick,
		center + axis * half_len - perp * half_thick,
		center + axis * half_len + perp * half_thick,
		center - axis * half_len + perp * half_thick,
	])
	_add_poly(pl, Color(0.36, 0.24, 0.13))
	_add_outline(pl, 1.8, Color(0.12, 0.09, 0.06))
	if not cross:
		var hl := PackedVector2Array([
			center - axis * (half_len * 0.96) - perp * (half_thick * 0.63),
			center + axis * (half_len * 0.96) - perp * (half_thick * 0.63),
			center + axis * (half_len * 0.96) - perp * (half_thick * 0.07),
			center - axis * (half_len * 0.96) - perp * (half_thick * 0.07),
		])
		_add_poly(hl, Color(0.66, 0.48, 0.27, 0.95))
		var n := int(maxf(2.0, floor(half_len / 24.0)))
		for i in n:
			var f := (float(i) + 0.5) / float(n) * 2.0 - 1.0
			var pp := center + axis * (f * half_len * 0.92)
			_add_seg(pp - perp * half_thick * 0.8, pp + perp * half_thick * 0.8, 1.4, Color(0.18, 0.12, 0.07, 0.9))
	else:
		var inner := PackedVector2Array([
			center - axis * half_len - perp * (half_thick * 0.5),
			center + axis * half_len - perp * (half_thick * 0.5),
			center + axis * half_len + perp * (half_thick * 0.5),
			center - axis * half_len + perp * (half_thick * 0.5),
		])
		_add_poly(inner, Color(0.55, 0.39, 0.22))
