class_name RiverModel
extends RefCounted
# 河道数据模型：
#   中心线（Catmull-Rom 过控制点）+ 每点半宽 → 采样中心线 → 256×144 场纹理（R 水深 / G 覆盖 / B 沿河 t / A 横跨比）
#   → 640×360 河床美术 → 256×144 离线倒影（镜像对岸颜色）→ 256×144 流场（绕石头）。
# 全部运行时程序化生成（原创），编辑控制点 / 河宽后 rebuild_all() 重算。

const W := 1280.0
const H := 720.0
const FW := 256
const FH := 144
const TW := 5.0
const TH := 5.0
const GW := 640
const GH := 360
const SAMPLE_N := 160

var points: Array[Vector2] = [
	Vector2(0, 350), Vector2(210, 296), Vector2(430, 372), Vector2(660, 436),
	Vector2(860, 356), Vector2(1080, 312), Vector2(1280, 352),
]
var half_widths: Array[float] = [86.0, 94.0, 106.0, 100.0, 92.0, 86.0, 92.0]
var width_scale := 1.0
var rocks: Array[Dictionary] = [
	{"pos": Vector2(366, 352), "r": 25.0},
	{"pos": Vector2(508, 398), "r": 16.0},
	{"pos": Vector2(648, 432), "r": 27.0},
	{"pos": Vector2(806, 388), "r": 18.0},
	{"pos": Vector2(944, 340), "r": 22.0},
]
var gate_x := 892.0

# 采样中心线
var s_pos := PackedVector2Array()
var s_tan := PackedVector2Array()
var s_w := PackedFloat32Array()
var s_t := PackedFloat32Array()      # 0..1 弧长归一
var center_len := 0.0

# 场网格
var g_depth := PackedFloat32Array()
var g_cov := PackedFloat32Array()
var g_t := PackedFloat32Array()
var g_across := PackedFloat32Array()
var g_edge := PackedFloat32Array()   # 距岸像素：内正外负
var g_nearest := PackedInt32Array()
var g_flow := PackedVector2Array()
var g_speed := PackedFloat32Array()
var g_foam := PackedFloat32Array()
var g_flow_dir := PackedVector2Array()

var field_img: Image
var field_tex: ImageTexture
var flow_img: Image
var flow_tex: ImageTexture
var refl_img: Image
var refl_tex: ImageTexture
var ground_img: Image
var ground_tex: ImageTexture
var ground_bytes := PackedByteArray()
var ribbon_vertex_count := 0

var _best_d := PackedFloat32Array()
var _best_i := PackedInt32Array()


func setup() -> void:
	center_len = 0.0
	rebuild_all()


func reset_river() -> void:
	points = [
		Vector2(0, 350), Vector2(210, 296), Vector2(430, 372), Vector2(660, 436),
		Vector2(860, 356), Vector2(1080, 312), Vector2(1280, 352),
	]
	half_widths = [86.0, 94.0, 106.0, 100.0, 92.0, 86.0, 92.0]
	width_scale = 1.0
	rebuild_all()


func rebuild_all() -> void:
	sample_curve()
	build_field()
	build_ground()
	build_reflection()
	build_flow()


# ------------------------------------------------------------------ 中心线

static func _cr(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, u: float) -> Vector2:
	var u2 := u * u
	var u3 := u2 * u
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u3)


static func _crf(a: float, b: float, c: float, d: float, u: float) -> float:
	var u2 := u * u
	var u3 := u2 * u
	return 0.5 * ((2.0 * b) + (-a + c) * u + (2.0 * a - 5.0 * b + 4.0 * c - d) * u2 + (-a + 3.0 * b - 3.0 * c + d) * u3)


func sample_curve() -> void:
	var n := points.size()
	s_pos.resize(SAMPLE_N + 1)
	s_tan.resize(SAMPLE_N + 1)
	s_w.resize(SAMPLE_N + 1)
	s_t.resize(SAMPLE_N + 1)
	for k in SAMPLE_N + 1:
		var s := float(k) / float(SAMPLE_N) * float(n - 1)
		var i := mini(int(floor(s)), n - 2)
		var u := s - float(i)
		var p0: Vector2 = points[maxi(i - 1, 0)]
		var p1: Vector2 = points[i]
		var p2: Vector2 = points[i + 1]
		var p3: Vector2 = points[mini(i + 2, n - 1)]
		s_pos[k] = _cr(p0, p1, p2, p3, u)
		var w0: float = half_widths[maxi(i - 1, 0)]
		var w1: float = half_widths[i]
		var w2: float = half_widths[i + 1]
		var w3: float = half_widths[mini(i + 2, n - 1)]
		s_w[k] = maxf(14.0, _crf(w0, w1, w2, w3, u) * width_scale)
	for k in SAMPLE_N + 1:
		var a: Vector2 = s_pos[maxi(k - 1, 0)]
		var b: Vector2 = s_pos[mini(k + 1, SAMPLE_N)]
		var d := b - a
		s_tan[k] = d.normalized() if d.length_squared() > 0.000001 else Vector2.RIGHT
	center_len = 0.0
	for k in range(1, SAMPLE_N + 1):
		s_t[k] = s_pos[k].distance_to(s_pos[k - 1])
		center_len += s_t[k]
	var acc := 0.0
	for k in SAMPLE_N + 1:
		acc += s_t[k]
		s_t[k] = acc / maxf(center_len, 0.001)


# ------------------------------------------------------------------ 场纹理

func build_field() -> void:
	var size := FW * FH
	g_depth.resize(size)
	g_cov.resize(size)
	g_t.resize(size)
	g_across.resize(size)
	g_edge.resize(size)
	g_nearest.resize(size)
	_best_d.resize(size)
	_best_d.fill(1e9)
	_best_i.resize(size)
	_best_i.fill(-1)

	for k in SAMPLE_N + 1:
		var c: Vector2 = s_pos[k]
		var r: float = s_w[k] + 16.0
		var tx0 := maxi(0, int(floor((c.x - r) / TW)))
		var tx1 := mini(FW - 1, int(floor((c.x + r) / TW)))
		var ty0 := maxi(0, int(floor((c.y - r) / TH)))
		var ty1 := mini(FH - 1, int(floor((c.y + r) / TH)))
		for ty in range(ty0, ty1 + 1):
			var wy: float = (float(ty) + 0.5) * TH
			var dy := wy - c.y
			var row := ty * FW
			for tx in range(tx0, tx1 + 1):
				var wx: float = (float(tx) + 0.5) * TW
				var dx := wx - c.x
				var d2 := dx * dx + dy * dy
				if d2 < r * r:
					var d := sqrt(d2)
					var idx := row + tx
					if d < _best_d[idx]:
						_best_d[idx] = d
						_best_i[idx] = k

	var bytes := PackedByteArray()
	bytes.resize(size * 4)
	for ty in FH:
		var row := ty * FW
		for tx in FW:
			var idx := row + tx
			var ki := _best_i[idx]
			if ki < 0:
				_best_d[idx] = 0.0
				g_depth[idx] = 0.0
				g_cov[idx] = 0.0
				g_t[idx] = 0.0
				g_across[idx] = 0.0
				g_edge[idx] = -99.0
				g_nearest[idx] = -1
				continue
			var wx2: float = (float(tx) + 0.5) * TW
			var wy2: float = (float(ty) + 0.5) * TH
			# 用相邻两段精修点到曲线距离与参数
			var best := _refine_segment(wx2, wy2, ki - 1, ki)
			var best2 := _refine_segment(wx2, wy2, ki, ki + 1)
			var dist: float = best.x
			var tt: float = best.y
			var ww: float = best.z
			if best2.x < dist:
				dist = best2.x
				tt = best2.y
				ww = best2.z
			_best_d[idx] = dist
			var depth := clampf((ww - dist) / ww, 0.0, 1.0)
			var cov := clampf((ww - dist) / 2.0 + 0.5, 0.0, 1.0)
			g_depth[idx] = depth
			g_cov[idx] = cov
			g_t[idx] = tt
			g_across[idx] = clampf(dist / maxf(ww, 1.0), 0.0, 1.0)
			g_edge[idx] = ww - dist
			g_nearest[idx] = ki
			var b := idx * 4
			bytes[b] = int(depth * 255.0)
			bytes[b + 1] = int(cov * 255.0)
			bytes[b + 2] = int(tt * 255.0)
			bytes[b + 3] = int(g_across[idx] * 255.0)

	field_img = Image.create_from_data(FW, FH, false, Image.FORMAT_RGBA8, bytes)
	if field_tex == null:
		field_tex = ImageTexture.create_from_image(field_img)
	else:
		field_tex.update(field_img)


# 返回 Vector3(dist, t, w)：点到段 a→b 的距离 / 曲线 t / 该处半宽
func _refine_segment(px: float, py: float, ka: int, kb: int) -> Vector3:
	if ka < 0 or kb > SAMPLE_N:
		return Vector3(1e9, 0.0, 1.0)
	var a: Vector2 = s_pos[ka]
	var b: Vector2 = s_pos[kb]
	var abx := b.x - a.x
	var aby := b.y - a.y
	var l2 := abx * abx + aby * aby
	var u := 0.0
	if l2 > 0.000001:
		u = clampf(((px - a.x) * abx + (py - a.y) * aby) / l2, 0.0, 1.0)
	var qx := a.x + abx * u
	var qy := a.y + aby * u
	var dx := px - qx
	var dy := py - qy
	return Vector3(sqrt(dx * dx + dy * dy), lerpf(s_t[ka], s_t[kb], u), lerpf(s_w[ka], s_w[kb], u))


# ------------------------------------------------------------------ 河床美术（640×360，拉伸到 1280×720）

static func _hash01(a: int, b: int) -> float:
	var h: int = (a * 374761393 + b * 668265263) & 0x7fffffff
	h = (h ^ (h >> 13)) * 1274126177
	h = h & 0x7fffffff
	return float(h & 0xffffff) / 16777215.0


func build_ground() -> void:
	var bytes := PackedByteArray()
	bytes.resize(GW * GH * 4)
	var bi := 0
	for py in GH:
		var wy := float(py) * 2.0 + 1.0
		var fy_f := wy / TH - 0.5
		var y0 := clampi(int(floor(fy_f)), 0, FH - 2)
		var ay := clampf(fy_f - float(y0), 0.0, 1.0)
		for px in GW:
			var wx := float(px) * 2.0 + 1.0
			var fx_f := wx / TW - 0.5
			var x0 := clampi(int(floor(fx_f)), 0, FW - 2)
			var ax := clampf(fx_f - float(x0), 0.0, 1.0)
			var i00 := y0 * FW + x0
			var i10 := i00 + 1
			var i01 := i00 + FW
			var i11 := i01 + 1
			var e0 := lerpf(g_edge[i00], g_edge[i10], ax)
			var e1 := lerpf(g_edge[i01], g_edge[i11], ax)
			var edge := lerpf(e0, e1, ay)
			var d0 := lerpf(g_depth[i00], g_depth[i10], ax)
			var d1 := lerpf(g_depth[i01], g_depth[i11], ax)
			var depth := clampf(lerpf(d0, d1, ay), 0.0, 1.0)

			var cr := 0.0
			var cg := 0.0
			var cb := 0.0
			if edge > 0.0:
				# 河床：沙 + 深水青绿 + 卵石
				var n3 := 0.5 + 0.5 * sin(wx * 0.065 + wy * 0.049 + sin(wx * 0.021) * 1.6)
				cr = 0.78 + 0.09 * (n3 - 0.5)
				cg = 0.72 + 0.08 * (n3 - 0.5)
				cb = 0.53 + 0.06 * (n3 - 0.5)
				var dt := smoothstep(0.10, 0.84, depth) * 0.80
				cr += (0.30 - cr) * dt
				cg += (0.50 - cg) * dt
				cb += (0.47 - cb) * dt
				var cx := int(floor(wx / 24.0))
				var cy := int(floor(wy / 24.0))
				if _hash01(cx * 3 + 11, cy * 5 + 7) > 0.30:
					var ox := _hash01(cx * 7 + 1, cy * 3 + 5)
					var oy := _hash01(cx * 13 + 3, cy * 11 + 2)
					var prh := _hash01(cx * 17 + 9, cy * 19 + 4)
					var pcx := (float(cx) + 0.2 + 0.6 * ox) * 24.0
					var pcy := (float(cy) + 0.2 + 0.6 * oy) * 24.0
					var pr := 2.2 + 3.6 * prh
					var ddx := wx - pcx
					var ddy := wy - pcy
					var pd2 := ddx * ddx + ddy * ddy
					var rim := (pr + 1.3) * (pr + 1.3)
					if pd2 < rim:
						var pmix := 1.0 - 0.55 * dt
						if pd2 < pr * pr:
							var shade := clampf(0.62 - (ddx + ddy) / (pr * 2.2), 0.25, 1.0)
							var prr := 0.54 + 0.20 * shade
							var prg := 0.50 + 0.19 * shade
							var prb := 0.41 + 0.15 * shade
							cr += (prr - cr) * 0.78 * pmix
							cg += (prg - cg) * 0.78 * pmix
							cb += (prb - cb) * 0.78 * pmix
						else:
							cr += (0.30 - cr) * 0.40 * pmix
							cg += (0.30 - cg) * 0.40 * pmix
							cb += (0.26 - cb) * 0.40 * pmix
				# 岸沿浅滩压暗一点
				if depth < 0.14:
					var tk := (1.0 - depth / 0.14) * 0.28
					cr += (0.36 - cr) * tk
					cg += (0.38 - cg) * tk
					cb += (0.30 - cb) * tk
			else:
				# 草地（低对比 + 颗粒，避免大条纹）
				var n1 := 0.5 + 0.5 * sin(wx * 0.013 + wy * 0.009 + sin(wy * 0.021 + 0.7) * 2.2)
				var n2 := 0.5 + 0.5 * sin(wx * 0.031 - wy * 0.027 + 2.0 + sin(wx * 0.011 + 1.3) * 1.7)
				var n3 := 0.5 + 0.5 * sin(wx * 0.055 + wy * 0.043 + sin(wx * 0.019 + wy * 0.017) * 1.5 + 0.8)
				var grain := _hash01(px * 3 + 1, py * 5 + 2)
				cr = 0.26 + 0.10 * n1 + 0.045 * (grain - 0.5)
				cg = 0.42 + 0.12 * n1 + 0.055 * (grain - 0.5)
				cb = 0.21 + 0.08 * n1 + 0.035 * (grain - 0.5)
				var n2b := n2 * 0.62 + n3 * 0.38
				var lp := smoothstep(0.52, 0.84, n2b) * 0.52
				cr += (0.47 - cr) * lp
				cg += (0.61 - cg) * lp
				cb += (0.33 - cb) * lp
				var dp := smoothstep(0.66, 0.94, 1.0 - n2b) * 0.36
				cr += (0.17 - cr) * dp
				cg += (0.30 - cg) * dp
				cb += (0.17 - cb) * dp
				if edge > -13.0:
					var t := clampf((edge + 13.0) / 13.0, 0.0, 1.0)
					var mr := 0.50 + 0.08 * n2
					var mg := 0.40 + 0.06 * n2
					var mb := 0.27 + 0.04 * n2
					var k := smoothstep(0.30, 0.92, t)
					cr += (mr - cr) * k
					cg += (mg - cg) * k
					cb += (mb - cb) * k
					if edge > -2.5:
						var k2 := smoothstep(-2.5, 0.0, edge) * 0.62
						cr += (0.22 - cr) * k2
						cg += (0.28 - cg) * k2
						cb += (0.22 - cb) * k2

			bytes[bi] = int(clampf(cr, 0.0, 1.0) * 255.0)
			bytes[bi + 1] = int(clampf(cg, 0.0, 1.0) * 255.0)
			bytes[bi + 2] = int(clampf(cb, 0.0, 1.0) * 255.0)
			bytes[bi + 3] = 255
			bi += 4

	ground_img = Image.create_from_data(GW, GH, false, Image.FORMAT_RGBA8, bytes)
	ground_bytes = ground_img.get_data()
	if ground_tex == null:
		ground_tex = ImageTexture.create_from_image(ground_img)
	else:
		ground_tex.update(ground_img)


# ------------------------------------------------------------------ 离线倒影（256×144：镜像对岸颜色）

func build_reflection() -> void:
	var size := FW * FH
	var bytes := PackedByteArray()
	bytes.resize(size * 4)
	for ty in FH:
		for tx in FW:
			var idx := ty * FW + tx
			var b := idx * 4
			var cov := g_cov[idx]
			if cov <= 0.02:
				bytes[b + 3] = 0
				continue
			var ki := g_nearest[idx]
			if ki < 0:
				bytes[b + 3] = 0
				continue
			var wx: float = (float(tx) + 0.5) * TW
			var wy: float = (float(ty) + 0.5) * TH
			var c: Vector2 = s_pos[ki]
			var vx := wx - c.x
			var vy := wy - c.y
			var vl := sqrt(vx * vx + vy * vy)
			if vl < 0.001:
				vx = 0.0
				vy = -1.0
				vl = 1.0
			var depth := g_depth[idx]
			var ww: float = s_w[ki]
			var dbank := (1.0 - depth) * ww
			var mx := wx + vx / vl * (dbank * 2.0 + 9.0)
			var my := wy + vy / vl * (dbank * 2.0 + 9.0)
			var gx := clampi(int(mx * 0.5), 0, GW - 1)
			var gy := clampi(int(my * 0.5), 0, GH - 1)
			var gi := (gy * GW + gx) * 4
			var r := float(ground_bytes[gi]) / 255.0
			var g := float(ground_bytes[gi + 1]) / 255.0
			var bl := float(ground_bytes[gi + 2]) / 255.0
			# 冷绿+略提亮的倒影色
			r = clampf(r * 0.82 + 0.04, 0.0, 1.0)
			g = clampf(g * 0.98 + 0.05, 0.0, 1.0)
			bl = clampf(bl * 0.80 + 0.04, 0.0, 1.0)
			var alpha := (1.0 - smoothstep(0.04, 0.55, depth)) * 0.88
			bytes[b] = int(r * 255.0)
			bytes[b + 1] = int(g * 255.0)
			bytes[b + 2] = int(bl * 255.0)
			bytes[b + 3] = int(clampf(alpha, 0.0, 1.0) * 255.0)

	refl_img = Image.create_from_data(FW, FH, false, Image.FORMAT_RGBA8, bytes)
	if refl_tex == null:
		refl_tex = ImageTexture.create_from_image(refl_img)
	else:
		refl_tex.update(refl_img)


# ------------------------------------------------------------------ 流场纹理（RG 方向 / B 速度 / A 水花）

func build_flow() -> void:
	var size := FW * FH
	var bytes := PackedByteArray()
	bytes.resize(size * 4)
	g_flow.resize(size)
	g_flow_dir.resize(size)
	g_speed.resize(size)
	g_foam.resize(size)
	for ty in FH:
		for tx in FW:
			var idx := ty * FW + tx
			var b := idx * 4
			if g_cov[idx] <= 0.01:
				g_flow[idx] = Vector2.ZERO
				g_flow_dir[idx] = Vector2.ZERO
				g_speed[idx] = 0.0
				g_foam[idx] = 0.0
				continue
			var ki := g_nearest[idx]
			if ki < 0:
				continue
			var tan: Vector2 = s_tan[ki]
			var nrm := Vector2(-tan.y, tan.x)
			var wx: float = (float(tx) + 0.5) * TW
			var wy: float = (float(ty) + 0.5) * TH
			var depth := g_depth[idx]
			var speed := 0.46 + 0.54 * smoothstep(0.0, 0.36, depth)
			var foam := 0.0
			var flow := tan
			for rock in rocks:
				var rp: Vector2 = rock["pos"]
				var rr: float = rock["r"]
				var dx := wx - rp.x
				var dy := wy - rp.y
				var dist := sqrt(dx * dx + dy * dy)
				if dist < rr:
					speed *= 0.05
					flow = tan * 0.2
					foam = 1.0
				elif dist < rr + 3.0:
					foam = maxf(foam, 0.9)
				else:
					var infl := (rr * rr) / maxf(dist * dist, rr * rr)
					flow += Vector2(dx, dy) / dist * infl * 1.5
					if dist < rr * 1.45:
						foam = maxf(foam, (1.0 - (dist - rr) / (rr * 0.45)) * 0.85)
					var along := dx * tan.x + dy * tan.y
					var perp := dx * nrm.x + dy * nrm.y
					if along > 0.0:
						var wf := clampf(1.0 - along / (rr * 4.6), 0.0, 1.0) * clampf(1.0 - absf(perp) / (rr * 1.7), 0.0, 1.0)
						speed *= 1.0 - 0.62 * wf
						foam = maxf(foam, wf * 0.7)
			if flow.length_squared() < 0.0001:
				flow = tan
			flow = flow.normalized()
			speed = clampf(speed, 0.0, 1.0)
			foam = clampf(foam, 0.0, 1.0)
			g_flow_dir[idx] = flow
			g_flow[idx] = flow
			g_speed[idx] = speed
			g_foam[idx] = foam
			bytes[b] = int(clampf(flow.x * 0.5 + 0.5, 0.0, 1.0) * 255.0)
			bytes[b + 1] = int(clampf(flow.y * 0.5 + 0.5, 0.0, 1.0) * 255.0)
			bytes[b + 2] = int(speed * 255.0)
			bytes[b + 3] = int(foam * 255.0)

	flow_img = Image.create_from_data(FW, FH, false, Image.FORMAT_RGBA8, bytes)
	if flow_tex == null:
		flow_tex = ImageTexture.create_from_image(flow_img)
	else:
		flow_tex.update(flow_img)


# ------------------------------------------------------------------ 采样 / 查询

func _bilinear(arr: PackedFloat32Array, pos: Vector2) -> float:
	var fx := clampf(pos.x / TW - 0.5, 0.0, float(FW - 2))
	var fy := clampf(pos.y / TH - 0.5, 0.0, float(FH - 2))
	var x0 := int(floor(fx))
	var y0 := int(floor(fy))
	var ax := fx - float(x0)
	var ay := fy - float(y0)
	var i00 := y0 * FW + x0
	return lerpf(lerpf(arr[i00], arr[i00 + 1], ax), lerpf(arr[i00 + FW], arr[i00 + FW + 1], ax), ay)


func depth_at(pos: Vector2) -> float:
	if g_depth.is_empty():
		return 0.0
	return _bilinear(g_depth, pos)


func is_water(pos: Vector2) -> bool:
	if pos.x < 0.0 or pos.x >= W or pos.y < 0.0 or pos.y >= H:
		return false
	return depth_at(pos) > 0.06


func speed_at(pos: Vector2) -> float:
	if g_speed.is_empty():
		return 0.0
	return _bilinear(g_speed, pos)


func foam_at(pos: Vector2) -> float:
	if g_foam.is_empty():
		return 0.0
	return _bilinear(g_foam, pos)


func flow_at(pos: Vector2) -> Vector2:
	if g_flow_dir.is_empty():
		return Vector2.RIGHT
	var fx := clampi(int(pos.x / TW), 0, FW - 1)
	var fy := clampi(int(pos.y / TH), 0, FH - 1)
	return g_flow_dir[fy * FW + fx]


func field_index_at(pos: Vector2) -> int:
	var fx := clampi(int(pos.x / TW), 0, FW - 1)
	var fy := clampi(int(pos.y / TH), 0, FH - 1)
	return fy * FW + fx


func water_points() -> PackedVector2Array:
	var pts := PackedVector2Array()
	if g_depth.is_empty():
		return pts
	for ty in range(2, FH - 2, 4):
		for tx in range(2, FW - 2, 4):
			var idx := ty * FW + tx
			if g_depth[idx] > 0.34 and g_cov[idx] > 0.9:
				pts.append(Vector2((float(tx) + 0.5) * TW, (float(ty) + 0.5) * TH))
	return pts


func bank_edge_y(x: float, top: bool) -> float:
	var fx := clampi(int(x / TW), 0, FW - 1)
	var best := -1.0
	var best_ty := FH / 2
	for ty in FH:
		var d := g_depth[ty * FW + fx]
		if d > best:
			best = d
			best_ty = ty
	if top:
		for ty in range(best_ty, -1, -1):
			if g_cov[ty * FW + fx] < 0.5:
				return (float(ty) + 1.0) * TH
		return 0.0
	for ty in range(best_ty, FH):
		if g_cov[ty * FW + fx] < 0.5:
			return float(ty) * TH
	return H


# 最近中心线采样点（给闸门/编辑器用）
func nearest_sample_x(x: float) -> int:
	var best := 0
	var bd := 1e9
	for k in SAMPLE_N + 1:
		var d := absf(s_pos[k].x - x)
		if d < bd:
			bd = d
			best = k
	return best


# ------------------------------------------------------------------ 曲线网格（模式 4）

func build_ribbon_mesh(across_seg: int = 4) -> ArrayMesh:
	var cols := across_seg + 1
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var vscale := center_len / 64.0
	verts.resize((SAMPLE_N + 1) * cols)
	uvs.resize((SAMPLE_N + 1) * cols)
	var vi := 0
	for k in SAMPLE_N + 1:
		var c: Vector2 = s_pos[k]
		var tan: Vector2 = s_tan[k]
		var nrm := Vector2(-tan.y, tan.x)
		var w: float = s_w[k]
		for j in cols:
			var u := float(j) / float(across_seg)
			verts[vi] = c + nrm * ((u * 2.0 - 1.0) * w)
			uvs[vi] = Vector2(u, s_t[k] * vscale)
			vi += 1
	for k in SAMPLE_N:
		for j in across_seg:
			var a := k * cols + j
			var b := a + 1
			var d := a + cols
			var e := d + 1
			indices.append(a)
			indices.append(b)
			indices.append(d)
			indices.append(b)
			indices.append(e)
			indices.append(d)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	ribbon_vertex_count = verts.size()
	return mesh
