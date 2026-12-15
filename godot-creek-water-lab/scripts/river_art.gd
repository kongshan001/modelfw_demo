class_name CreekRiverArt
extends Node2D
# 水道前景美术（原创）：一次性把 石头（多面体受光 / 苔藓 / 暖叶 / 石基白沫环 + 尾迹）/ 灌木 / 蕨 /
# 芦苇 / 睡莲 / 花簇 / 木栈桥 / 树冠剪影 / 木闸门 拼成**单个带顶点色的 ArrayMesh**，
# _draw() 里一次 draw_mesh → 1 draw call。
# 仅在 queue_redraw()（河道重建 / 闸门开关 / 重置）时重建网格。
# 第二轮整改（T-20261215-011）：石头 11 块多面体受光；白沫环常驻所有模式；新增暖色植被与树冠。

var model: RiverModel
var gate_closed := false
var foam_rock_count := 0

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
# 岩石 5 阶色板（主光左上 315°）：顶面受光 → 底面/接触
const ROCK_PAL := [
	Color(0.722, 0.655, 0.549),  # #b8a78c
	Color(0.604, 0.541, 0.447),  # #9a8a72
	Color(0.427, 0.396, 0.333),  # #6d6555
	Color(0.235, 0.231, 0.224),  # #3c3b39
	Color(0.149, 0.169, 0.176),  # #262b2d
]
const FOAM_COL := Color(0.910, 0.961, 0.941)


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


func _add_quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color) -> void:
	# 两三角形（不走中心扇形，保证 facet 色调均匀）
	var i0 := _v(a, col)
	var i1 := _v(b, col)
	var i2 := _v(c, col)
	var i3 := _v(d, col)
	_idx.append(i0)
	_idx.append(i1)
	_idx.append(i2)
	_idx.append(i0)
	_idx.append(i2)
	_idx.append(i3)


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


func _bank_pt(k: int, side: float, dout: float) -> Vector2:
	var c: Vector2 = model.s_pos[clampi(k, 0, RiverModel.SAMPLE_N)]
	var tan: Vector2 = model.s_tan[clampi(k, 0, RiverModel.SAMPLE_N)]
	var nrm := Vector2(-tan.y, tan.x)
	return c + nrm * side * (model.s_w[clampi(k, 0, RiverModel.SAMPLE_N)] + dout)


func _abyss_pt(x: float, dout: float, top: bool) -> Vector2:
	# 按 x 找最近中心线采样点，再沿法向偏移 dout（top=true 时向上岸一侧）
	var k := model.nearest_sample_x(x)
	var c: Vector2 = model.s_pos[k]
	var tan: Vector2 = model.s_tan[k]
	var nrm := Vector2(-tan.y, tan.x)
	if (top and nrm.y > 0.0) or ((not top) and nrm.y < 0.0):
		nrm = -nrm
	return c + nrm * (model.s_w[k] + dout)


# ------------------------------------------------------------------ 构建

func _build() -> void:
	_verts = PackedVector2Array()
	_cols = PackedColorArray()
	_idx = PackedInt32Array()
	foam_rock_count = 0
	_add_lilies()
	_add_rocks()
	_add_shrubs()
	_add_ferns()
	_add_reeds()
	_add_flowers()
	_add_pier()
	_add_gate()
	_add_canopy()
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


func _facet_lit(p: Vector2, a: Vector2, b: Vector2) -> float:
	# 朝外法向与左上主光的点积 → 亮度（-1..1）
	var mid := (a + b) * 0.5 - p
	if mid.length_squared() < 0.0001:
		return 0.0
	var n := mid.normalized()
	return n.dot(Vector2(-0.7071, -0.7071))


func _rock_color(lit: float) -> Color:
	if lit > 0.62:
		return ROCK_PAL[0]
	if lit > 0.24:
		return ROCK_PAL[1]
	if lit > -0.18:
		return ROCK_PAL[2]
	if lit > -0.58:
		return ROCK_PAL[3]
	return ROCK_PAL[4]


func _add_rocks() -> void:
	for ri in model.rocks.size():
		var rock: Dictionary = model.rocks[ri]
		var p: Vector2 = rock["pos"]
		var r: float = rock["r"]
		var rng := RandomNumberGenerator.new()
		rng.seed = 700 + ri * 131
		# 接触影：椭圆 (+5,+8)、r×1.25 / 0.55
		_add_ellipse(p + Vector2(5.0, 8.0), r * 1.08, r * 0.50, -0.06, Color(0.02, 0.06, 0.07, 0.34), 18)

		var n := 12
		var outer := PackedVector2Array()
		var rad := PackedFloat32Array()
		outer.resize(n)
		rad.resize(n)
		for i in n:
			var a := TAU * float(i) / float(n)
			var rr := r * (1.0 + rng.randf_range(-0.07, 0.07))
			rad[i] = rr
			outer[i] = p + Vector2(cos(a) * rr * 0.97, sin(a) * rr * 0.84)
		var mid := PackedVector2Array()
		mid.resize(n)
		for i in n:
			var a2 := TAU * (float(i) + 0.35) / float(n)
			var rr2 := r * rng.randf_range(0.46, 0.62)
			mid[i] = p + Vector2(-r * 0.10 + cos(a2) * rr2 * 1.02, -r * 0.13 + sin(a2) * rr2 * 0.82)
		var top_c := p + Vector2(-r * 0.20, -r * 0.24)
		var top_r := r * rng.randf_range(0.26, 0.36)
		var inner := PackedVector2Array()
		inner.resize(n)
		for i in n:
			var a3 := TAU * float(i) / float(n)
			inner[i] = top_c + Vector2(cos(a3), sin(a3)) * top_r

		# 暗底 → 外环/中层/顶面 5 阶受光 facet
		_add_poly(outer, ROCK_PAL[3])
		for i in n:
			var j := (i + 1) % n
			_add_quad(outer[i], outer[j], mid[j], mid[i], _rock_color(_facet_lit(p, outer[i], outer[j])))
		for i in n:
			var j2 := (i + 1) % n
			_add_quad(mid[i], mid[j2], inner[j2], inner[i], _rock_color(_facet_lit(p, mid[i], mid[j2]) + 0.12))
		_add_poly(inner, ROCK_PAL[0])
		for k in 3:
			var fp := top_c + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)) * top_r
			var fr := top_r * rng.randf_range(0.35, 0.6)
			_add_poly(_blob_poly(fp, fr, rng, 6, 0.22), ROCK_PAL[1] if k != 0 else ROCK_PAL[0])

		# 苔藓 3–5 块（占石面 15–25%）
		var moss_n := rng.randi_range(3, 5)
		for k in moss_n:
			var ang := rng.randf_range(PI * 0.9, PI * 1.85)
			var md := r * rng.randf_range(0.18, 0.55)
			var mp := p + Vector2(cos(ang), sin(ang) * 0.8) * md
			var mrr := r * rng.randf_range(0.16, 0.30)
			_add_poly(_blob_poly(mp, mrr, rng, 9, 0.22), Color(0.373, 0.443, 0.165) if k % 2 == 0 else Color(0.498, 0.569, 0.227))
			_add_poly(_blob_poly(mp + Vector2(-mrr * 0.2, -mrr * 0.22), mrr * 0.62, rng, 7, 0.25), Color(0.714, 0.753, 0.349))
			for h in 2:
				_add_circle(mp + Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4)) * mrr, maxf(1.4, mrr * 0.1), Color(0.80, 0.83, 0.42, 0.9), 6)

		# 暖色落叶点 6–10 个（打散）
		for k in rng.randi_range(6, 10):
			var lp := p + Vector2(rng.randf_range(-0.75, 0.75), rng.randf_range(-0.75, 0.55)) * r
			_add_circle(lp, rng.randf_range(1.3, 2.4), Color(0.851, 0.412, 0.165) if k % 2 == 0 else Color(0.890, 0.635, 0.235), 6)

		# 描边 1.25px 半透明（不再 2px 全周黑描边）
		_add_outline(outer, 1.25, Color(0.13, 0.16, 0.17, 0.55))

		# 石基白沫环 + 尾迹（常驻所有模式；只画在水的部分）
		_add_rock_foam(p, r, rng)


func _add_rock_foam(p: Vector2, r: float, rng: RandomNumberGenerator) -> void:
	var seg_n := 44
	var base_ph := rng.randf_range(0.0, TAU)
	var drawn := 0
	var water_segs := 0
	for i in seg_n:
		var a0 := TAU * float(i) / float(seg_n)
		var a1 := TAU * float(i + 1) / float(seg_n)
		var am := (a0 + a1) * 0.5
		var rr := r * 1.0 * (1.0 + 0.05 * sin(am * 3.0 + base_ph) + 0.03 * sin(am * 5.0 + base_ph * 1.7))
		# 2 层噪声断开（断口 30–70%）
		var n1 := 0.5 + 0.5 * sin(am * 7.0 + base_ph * 2.3)
		var n2 := 0.5 + 0.5 * sin(am * 13.0 + base_ph * 4.1 + 1.3)
		var keep := (n1 * 0.6 + n2 * 0.4) > 0.30
		var thick := 4.4 + 2.4 * (0.5 + 0.5 * sin(am * 9.0 + base_ph * 3.0))
		var p_in := p + Vector2(cos(a0), sin(a0) * 0.88) * (rr + 1.6)
		var p_out := p + Vector2(cos(a0), sin(a0) * 0.88) * (rr + 1.6 + thick)
		var p_in1 := p + Vector2(cos(a1), sin(a1) * 0.88) * (rr + 1.6)
		var p_out1 := p + Vector2(cos(a1), sin(a1) * 0.88) * (rr + 1.6 + thick)
		var mid := (p_in + p_in1 + p_out + p_out1) * 0.25
		if not model.is_water(mid):
			# 岸石：只在靠水一侧画（判断弧段中点是否靠近水）
			if model.depth_at(mid) <= 0.015:
				continue
		water_segs += 1
		if not keep:
			continue
		_add_quad(p_in, p_out, p_out1, p_in1, Color(FOAM_COL.r, FOAM_COL.g, FOAM_COL.b, 0.82))
		drawn += 1
	# 下游尾迹：1.6r×0.9r 碎沫 12–20 个
	var k := model.nearest_sample_x(p.x)
	var tan: Vector2 = model.s_tan[k]
	var nrm := Vector2(-tan.y, tan.x)
	var dots := rng.randi_range(12, 20)
	for j in dots:
		var along := r * rng.randf_range(0.55, 1.75)
		var perp := r * rng.randf_range(-0.85, 0.85)
		var q := p + tan * along + nrm * perp
		if not model.is_water(q):
			continue
		var dl := rng.randf_range(1.5, 4.5)
		var w := rng.randf_range(1.4, 2.6)
		var q2 := q + tan * dl + nrm * rng.randf_range(-1.0, 1.0)
		_add_seg(q, q2, w, Color(FOAM_COL.r, FOAM_COL.g, FOAM_COL.b, rng.randf_range(0.5, 0.75)))
		drawn += 1
	if water_segs > seg_n / 3:
		foam_rock_count += 1


func _add_shrubs() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9101
	var placed := 0
	var tries := 0
	while placed < 34 and tries < 500:
		tries += 1
		var k := rng.randi_range(2, RiverModel.SAMPLE_N - 2)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var dout := rng.randf_range(24.0, 150.0)
		var p := _bank_pt(k, side, dout)
		if p.x < 14.0 or p.x > 1266.0 or p.y < 14.0 or p.y > 706.0:
			continue
		if model.is_water(p):
			continue
		var tier := rng.randf()
		var r := 0.0
		if tier < 0.35:
			r = rng.randf_range(36.0, 64.0)
		elif tier < 0.75:
			r = rng.randf_range(22.0, 34.0)
		else:
			r = rng.randf_range(10.0, 16.0)
		_add_shrub(p, r, rng)
		placed += 1


func _add_shrub(p: Vector2, r: float, rng: RandomNumberGenerator) -> void:
	_add_ellipse(p + Vector2(3.0, 5.0), r * 1.06, r * 0.66, 0.0, Color(0.03, 0.07, 0.05, 0.35), 12)
	var autumn := rng.randf() < 0.32
	if autumn:
		# 秋色灌木：暖橙/红/金叶团（提升暖色占比）
		_add_poly(_blob_poly(p, r, rng, 12, 0.16), Color(0.45, 0.26, 0.13))
		_add_poly(_blob_poly(p + Vector2(-r * 0.14, -r * 0.16), r * 0.74, rng, 11, 0.18), Color(0.74, 0.39, 0.16))
		_add_poly(_blob_poly(p + Vector2(-r * 0.26, -r * 0.30), r * 0.44, rng, 9, 0.2), Color(0.90, 0.63, 0.26))
		for i in rng.randi_range(2, 4):
			var a0 := rng.randf_range(0.0, TAU)
			var d0 := rng.randf_range(0.15, 0.65) * r
			_add_circle(p + Vector2(cos(a0), sin(a0) * 0.85) * d0 + Vector2(-r * 0.12, -r * 0.12), maxf(1.5, r * 0.06), Color(0.95, 0.76, 0.34), 6)
		return
	_add_poly(_blob_poly(p, r, rng, 12, 0.16), Color(0.184, 0.290, 0.169))
	_add_poly(_blob_poly(p + Vector2(-r * 0.14, -r * 0.16), r * 0.74, rng, 11, 0.18), Color(0.278, 0.400, 0.184))
	_add_poly(_blob_poly(p + Vector2(-r * 0.26, -r * 0.30), r * 0.44, rng, 9, 0.2), Color(0.431, 0.541, 0.235))
	var dots := rng.randi_range(3, 6)
	for i in dots:
		var a := rng.randf_range(0.0, TAU)
		var d := rng.randf_range(0.15, 0.7) * r
		var col := Color(0.86, 0.60, 0.22) if i % 2 == 0 else Color(0.86, 0.42, 0.17)
		_add_circle(p + Vector2(cos(a), sin(a) * 0.85) * d + Vector2(-r * 0.12, -r * 0.12), maxf(1.8, r * 0.08), col, 6)


func _add_ferns() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7333
	for i in 12:
		var k := rng.randi_range(4, RiverModel.SAMPLE_N - 4)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var p := _bank_pt(k, side, rng.randf_range(18.0, 80.0))
		if model.is_water(p):
			continue
		var fronds := rng.randi_range(5, 8)
		for f in fronds:
			var a := -PI * 0.5 + rng.randf_range(-1.0, 1.0)
			var ln := rng.randf_range(16.0, 30.0)
			var tip := p + Vector2(cos(a), sin(a)) * ln
			var midp := p + Vector2(cos(a) * ln * 0.5, sin(a) * ln * 0.5 + 2.0)
			var col := Color(0.34, 0.47, 0.20) if f % 2 == 0 else Color(0.47, 0.58, 0.25)
			_add_polyline(PackedVector2Array([p, midp, tip]), 2.2, col)
			for l in 2:
				var q := p.lerp(tip, 0.45 + 0.25 * float(l))
				_add_seg(q, q + Vector2(cos(a + 1.1), sin(a + 1.1)) * 5.0, 1.4, col.lightened(0.14))
				_add_seg(q, q + Vector2(cos(a - 1.1), sin(a - 1.1)) * 5.0, 1.4, col.lightened(0.14))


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
			var hgt := rng.randf_range(30.0, 62.0)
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
				_add_ellipse(tip + Vector2(lean * 0.1, -6.0), 2.6, rng.randf_range(7.0, 11.0), rot, Color(0.48, 0.32, 0.15), 10)
				_add_ellipse(tip + Vector2(lean * 0.1 - 0.8, -7.4), 1.3, 5.5, rot, Color(0.68, 0.48, 0.23, 0.9), 8)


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


func _add_pier() -> void:
	# 原创锚点道具：南岸小木栈桥（4 块木板 + 2 根桩），伸入水面 ~58px
	var x := 560.0
	var k := model.nearest_sample_x(x)
	var c: Vector2 = model.s_pos[k]
	var tan: Vector2 = model.s_tan[k]
	var nrm := Vector2(-tan.y, tan.x)
	if nrm.y < 0.0:
		nrm = -nrm
	var p0 := c + nrm * (model.s_w[k] - 2.0)
	var axis := -nrm
	var side := Vector2(-axis.y, axis.x)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	# 桩
	for off: float in [-16.0, 16.0]:
		var post: Vector2 = p0 + axis * 52.0 + side * off
		_add_rot_rect(post, axis, 9.0, 3.2, Color(0.23, 0.15, 0.085))
		_add_rot_rect(post - Vector2(0.8, 0.8), axis, 7.0, 2.2, Color(0.50, 0.35, 0.19))
	# 木板
	var planks := 5
	for i in planks:
		var t := (float(i) + 0.5) / float(planks)
		var center := p0 + axis * (t * 58.0)
		var half_w := 21.0 - t * 3.0
		var half_l := 5.0
		var col := Color(0.56, 0.39, 0.21).lerp(Color(0.43, 0.29, 0.15), rng.randf())
		var pts := PackedVector2Array([
			center - side * half_w - axis * half_l,
			center + side * half_w - axis * half_l,
			center + side * half_w + axis * half_l,
			center - side * half_w + axis * half_l,
		])
		_add_poly(pts, col)
		_add_seg(center - side * half_w - axis * (half_l - 1.1), center + side * half_w - axis * (half_l - 1.1), 1.8, Color(0.72, 0.53, 0.30, 0.9))
		_add_outline(pts, 1.1, Color(0.15, 0.10, 0.06, 0.65))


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


# ------------------------------------------------------------------ 树冠 / 枝叶剪影（画面四角前景，覆盖 ~9–12%）

func _add_canopy() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8802
	# 每个区域：中心范围（x0,x1,y0,y1）+ 叶团数
	var regions := [
		[980.0, 1290.0, -30.0, 120.0, 14],     # 右上
		[-30.0, 280.0, 590.0, 750.0, 11],      # 左下
		[-20.0, 150.0, -30.0, 86.0, 5],        # 左上
		[1050.0, 1290.0, 590.0, 740.0, 6],     # 右下
	]
	for reg in regions:
		for i in int(reg[4]):
			var cx := rng.randf_range(float(reg[0]), float(reg[1]))
			var cy := rng.randf_range(float(reg[2]), float(reg[3]))
			var rr := rng.randf_range(26.0, 58.0)
			# 深绿底叶团
			_add_poly(_blob_poly(Vector2(cx, cy), rr, rng, 10, 0.22), Color(0.173, 0.271, 0.153))
			_add_poly(_blob_poly(Vector2(cx - rr * 0.18, cy - rr * 0.2), rr * 0.68, rng, 9, 0.25), Color(0.235, 0.353, 0.184))
			# 暖叶团（橙/红/金）+ 亮金叶簇
			var warm_n := rng.randi_range(1, 3)
			for w in warm_n:
				var wx := cx + rng.randf_range(-0.7, 0.7) * rr
				var wy := cy + rng.randf_range(-0.7, 0.7) * rr
				var wr := rr * rng.randf_range(0.34, 0.62)
				var wcol := Color(0.824, 0.412, 0.173) if rng.randf() < 0.5 else (Color(0.714, 0.267, 0.125) if rng.randf() < 0.5 else Color(0.890, 0.635, 0.235))
				_add_poly(_blob_poly(Vector2(wx, wy), wr, rng, 8, 0.28), wcol)
				_add_poly(_blob_poly(Vector2(wx - wr * 0.18, wy - wr * 0.2), wr * 0.55, rng, 7, 0.3), wcol.lightened(0.18))
			if rng.randf() < 0.78:
				var yx := cx + rng.randf_range(-0.5, 0.5) * rr
				var yy := cy + rng.randf_range(-0.5, 0.5) * rr
				_add_poly(_blob_poly(Vector2(yx, yy), rr * rng.randf_range(0.2, 0.32), rng, 7, 0.3), Color(0.93, 0.74, 0.33))
		# 枝条
		var bx := (float(reg[0]) + float(reg[1])) * 0.5
		var by := (float(reg[2]) + float(reg[3])) * 0.5
		for b in 3:
			var a := rng.randf_range(-0.8, 0.8)
			_add_seg(Vector2(bx + rng.randf_range(-60, 60), by + rng.randf_range(-20, 20)), Vector2(bx + rng.randf_range(-90, 90), by + rng.randf_range(-30, 30)), 3.2, Color(0.16, 0.11, 0.07, 0.8))
