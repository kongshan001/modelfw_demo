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

# 第二轮（T-20261215-011）：河道加宽 ×1.45 并加大弯曲（P0-3）；11 块石头（3 主石 / 4 次石 / 4 岸石，P0-1）。
var points: Array[Vector2] = [
	Vector2(0, 352), Vector2(210, 282), Vector2(430, 384), Vector2(660, 452),
	Vector2(860, 340), Vector2(1080, 292), Vector2(1280, 348),
]
var half_widths: Array[float] = [128.0, 140.0, 150.0, 144.0, 132.0, 126.0, 134.0]
var width_scale := 1.0
var rocks: Array[Dictionary] = [
	{"pos": Vector2(350, 330), "r": 56.0, "kind": "main"},
	{"pos": Vector2(700, 470), "r": 60.0, "kind": "main"},
	{"pos": Vector2(1010, 330), "r": 48.0, "kind": "main"},
	{"pos": Vector2(170, 300), "r": 26.0, "kind": "second"},
	{"pos": Vector2(520, 420), "r": 30.0, "kind": "second"},
	{"pos": Vector2(790, 330), "r": 28.0, "kind": "second"},
	{"pos": Vector2(1160, 320), "r": 24.0, "kind": "second"},
	{"pos": Vector2(250, 152), "r": 26.0, "kind": "bank"},
	{"pos": Vector2(400, 512), "r": 30.0, "kind": "bank"},
	{"pos": Vector2(760, 276), "r": 22.0, "kind": "bank"},
	{"pos": Vector2(1100, 414), "r": 26.0, "kind": "bank"},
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
var _gbuf := PackedByteArray()

const GROUND_POOLS := [
	Vector3(150, 70, 250), Vector3(520, 690, 310), Vector3(1140, 655, 280),
	Vector3(430, 50, 230), Vector3(900, 96, 220),
]


func setup() -> void:
	center_len = 0.0
	rebuild_all()


func reset_river() -> void:
	points = [
		Vector2(0, 352), Vector2(210, 282), Vector2(430, 384), Vector2(660, 452),
		Vector2(860, 340), Vector2(1080, 292), Vector2(1280, 348),
	]
	half_widths = [128.0, 140.0, 150.0, 144.0, 132.0, 126.0, 134.0]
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
	# 第二轮美术整改（T-20261215-011）：
	#   陆地：阴地苔绿 + 大光斑 + 橄榄苔 + 深土 + 暖落叶层；湿沙三段渐变 + 接触暗线 + 岸后 AO
	#   河床：浅水沙青 → 深水青；第二遍盖章河床卵石 / 岸边卵石 / 断续白水线 / 落叶 / 草丛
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

			# 岸线扰动（2 层低频噪声 ±4px，打破光滑椭圆）
			var sn1 := sin(wx * 0.031 + wy * 0.017 + sin(wx * 0.009 + 1.3) * 2.1)
			var sn2 := sin(wx * 0.079 - wy * 0.061 + 1.7 + sin(wy * 0.037) * 1.4)
			var edge_n := edge + sn1 * 2.5 + sn2 * 1.4
			var grain := _hash01(px * 3 + 1, py * 5 + 2) - 0.5

			var cr := 0.0
			var cg := 0.0
			var cb := 0.0
			if edge_n > 0.0:
				# 河床：浅水青蓝 → 深水青蓝（供折射透底；与统一水色同色相，避免岸带发绿）
				var n1 := sin(wx * 0.048 + wy * 0.036 + sin(wx * 0.013) * 1.6)
				cr = 0.44 + 0.040 * n1
				cg = 0.59 + 0.045 * n1
				cb = 0.64 + 0.040 * n1
				var dt := smoothstep(0.05, 0.82, depth)
				cr += (0.18 - cr) * dt * 0.82
				cg += (0.33 - cg) * dt * 0.82
				cb += (0.39 - cb) * dt * 0.82
				cr += 0.028 * grain
				cg += 0.028 * grain
				cb += 0.028 * grain
			else:
				# 陆地：阴地苔绿 + 大光斑 + 橄榄苔 + 深土 + 暖落叶层
				var g1 := 0.5 + 0.5 * sin(wx * 0.0082 + wy * 0.0064 + sin(wy * 0.016 + 0.7) * 2.2)
				var g2 := 0.5 + 0.5 * sin(wx * 0.021 - wy * 0.017 + 2.0 + sin(wx * 0.008 + 1.3) * 1.7)
				var g3 := 0.5 + 0.5 * sin(wx * 0.043 + wy * 0.035 + sin(wx * 0.014 + wy * 0.012) * 1.5 + 0.8)
				cr = 0.185 + 0.085 * g1
				cg = 0.270 + 0.115 * g1
				cb = 0.155 + 0.060 * g1
				cr += 0.035 * (g3 - 0.5) + 0.045 * grain
				cg += 0.045 * (g3 - 0.5) + 0.055 * grain
				cb += 0.025 * (g3 - 0.5) + 0.030 * grain
				# 大光斑（3–4 个 400–700px 软光池）
				var pool := 0.0
				for pl: Vector3 in GROUND_POOLS:
					var pdx: float = wx - pl.x
					var pdy: float = wy - pl.y
					var pd: float = sqrt(pdx * pdx + pdy * pdy) / (pl.z * 1.15)
					pool = maxf(pool, clampf(1.0 - pd * pd, 0.0, 1.0))
				pool *= 0.80 + 0.20 * g2
				cr += (0.75 - cr) * pool * 0.96
				cg += (0.80 - cg) * pool * 0.96
				cb += (0.44 - cb) * pool * 0.96
				# 橄榄苔 / 干草片（非纯绿基调，压低 green_share）
				var olive := smoothstep(0.52, 0.78, g2) * 0.55
				cr += (0.44 - cr) * olive
				cg += (0.40 - cg) * olive
				cb += (0.21 - cb) * olive
				# 深土 / 树影（略提亮避免整幅过暗）
				var soil := smoothstep(0.60, 0.84, 1.0 - g2) * 0.50
				cr += (0.20 - cr) * soil
				cg += (0.17 - cg) * soil
				cb += (0.12 - cb) * soil
				# 暖落叶层（斑块，更暖更亮）
				var lit_n := 0.5 + 0.5 * sin(wx * 0.015 + 2.3 + sin(wy * 0.011 + 0.4) * 2.0) * sin(wy * 0.013 - wx * 0.004 + 0.6)
				var litter := smoothstep(0.52, 0.76, lit_n + 0.35 * (g3 - 0.5))
				cr += (0.60 - cr) * litter * 0.70
				cg += (0.31 - cg) * litter * 0.70
				cb += (0.13 - cb) * litter * 0.70
				# 金黄色落叶漂积（靠岸更密；提亮暖色占比与 p90）
				var lit2 := 0.5 + 0.5 * sin(wx * 0.027 - wy * 0.021 + 1.1 + sin(wx * 0.009 + wy * 0.013) * 1.8)
				var drift := smoothstep(0.48, 0.75, lit2) * clampf(1.0 - (-edge_n - 30.0) / 150.0, 0.0, 1.0)
				cr += (0.98 - cr) * drift * 0.92
				cg += (0.84 - cg) * drift * 0.92
				cb += (0.46 - cb) * drift * 0.92

				# 岸带：湿沙 14–20px 三段渐变（#b7a47c → #7d6a4c → #4f4636）
				var dout := -edge_n
				var bw := 17.0 + 3.5 * sin(wx * 0.017 + wy * 0.013 + 0.8)
				if dout < bw:
					var t := dout / bw
					var sr := 0.82
					var sg := 0.745
					var sb := 0.59
					if t > 0.5:
						var k1 := smoothstep(0.5, 0.84, t)
						sr = lerpf(sr, 0.540, k1)
						sg = lerpf(sg, 0.455, k1)
						sb = lerpf(sb, 0.320, k1)
					if t > 0.80:
						var k2 := smoothstep(0.80, 1.0, t)
						sr = lerpf(sr, 0.345, k2)
						sg = lerpf(sg, 0.300, k2)
						sb = lerpf(sb, 0.230, k2)
					sr *= 1.0 + grain * 0.12
					sg *= 1.0 + grain * 0.12
					sb *= 1.0 + grain * 0.12
					cr = sr
					cg = sg
					cb = sb
				elif dout < bw + 2.0:
					# 沙/草接触暗线 ~1.5px
					var k3 := (1.0 - smoothstep(0.0, 2.0, dout - bw)) * 0.35
					cr += (0.12 - cr) * k3
					cg += (0.15 - cg) * k3
					cb += (0.12 - cb) * k3
				# 岸后 60–120px：AO ×0.78
				if dout > 50.0:
					var ao := 1.0 - 0.16 * smoothstep(55.0, 120.0, dout)
					cr *= ao
					cg *= ao
					cb *= ao

			bytes[bi] = int(clampf(cr, 0.0, 1.0) * 255.0)
			bytes[bi + 1] = int(clampf(cg, 0.0, 1.0) * 255.0)
			bytes[bi + 2] = int(clampf(cb, 0.0, 1.0) * 255.0)
			bytes[bi + 3] = 255
			bi += 4

	# 第二遍：程序化盖章（河床卵石 / 岸边卵石 / 断续白水线 / 落叶 / 草丛）
	_gbuf = bytes
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261215
	_stamp_bed_pebbles(rng)
	_stamp_bank_pebbles(rng)
	_stamp_waterline(rng)
	_stamp_leaves(rng)
	_stamp_tufts(rng)

	ground_img = Image.create_from_data(GW, GH, false, Image.FORMAT_RGBA8, _gbuf)
	ground_bytes = ground_img.get_data()
	if ground_tex == null:
		ground_tex = ImageTexture.create_from_image(ground_img)
	else:
		ground_tex.update(ground_img)


# ---- 盖章小工具（世界坐标，写入 _gbuf）----

func _mix_px(gx: int, gy: int, cr: float, cg: float, cb: float, a: float) -> void:
	if gx < 0 or gy < 0 or gx >= GW or gy >= GH or a <= 0.0:
		return
	var i := (gy * GW + gx) * 4
	_gbuf[i] = int(clampf(lerpf(float(_gbuf[i]) / 255.0, cr, a), 0.0, 1.0) * 255.0)
	_gbuf[i + 1] = int(clampf(lerpf(float(_gbuf[i + 1]) / 255.0, cg, a), 0.0, 1.0) * 255.0)
	_gbuf[i + 2] = int(clampf(lerpf(float(_gbuf[i + 2]) / 255.0, cb, a), 0.0, 1.0) * 255.0)


func _stamp_disc(cx: float, cy: float, r: float, cr: float, cg: float, cb: float, a: float, hi: float = 0.0) -> void:
	# 圆片；hi>0 时按左上受光方向给亮暗（sh = 0.5-(dx+dy)/(r·2.4)）
	var x0 := maxi(0, int(floor((cx - r - 1.0) * 0.5)))
	var x1 := mini(GW - 1, int(ceil((cx + r + 1.0) * 0.5)))
	var y0 := maxi(0, int(floor((cy - r - 1.0) * 0.5)))
	var y1 := mini(GH - 1, int(ceil((cy + r + 1.0) * 0.5)))
	for gy in range(y0, y1 + 1):
		var wy := float(gy) * 2.0 + 1.0
		for gx in range(x0, x1 + 1):
			var wx := float(gx) * 2.0 + 1.0
			var dx := wx - cx
			var dy := wy - cy
			var d := sqrt(dx * dx + dy * dy)
			var cov := clampf(r - d + 0.6, 0.0, 1.4) / 1.4
			if cov <= 0.0:
				continue
			var rc := cr
			var gc := cg
			var bc := cb
			if hi > 0.0:
				var sh := clampf(0.5 - (dx + dy) / (r * 2.4), 0.0, 1.0) - 0.35
				rc += hi * sh
				gc += hi * sh
				bc += hi * sh
			_mix_px(gx, gy, rc, gc, bc, cov * a)


func _stamp_seg(ax: float, ay: float, bx: float, by: float, w: float, cr: float, cg: float, cb: float, a: float) -> void:
	var x0 := maxi(0, int(floor((minf(ax, bx) - w - 1.0) * 0.5)))
	var x1 := mini(GW - 1, int(ceil((maxf(ax, bx) + w + 1.0) * 0.5)))
	var y0 := maxi(0, int(floor((minf(ay, by) - w - 1.0) * 0.5)))
	var y1 := mini(GH - 1, int(ceil((maxf(ay, by) + w + 1.0) * 0.5)))
	var abx := bx - ax
	var aby := by - ay
	var l2 := abx * abx + aby * aby
	if l2 < 0.0001:
		_stamp_disc(ax, ay, w * 0.5, cr, cg, cb, a)
		return
	for gy in range(y0, y1 + 1):
		var wy := float(gy) * 2.0 + 1.0
		for gx in range(x0, x1 + 1):
			var wx := float(gx) * 2.0 + 1.0
			var u := clampf(((wx - ax) * abx + (wy - ay) * aby) / l2, 0.0, 1.0)
			var dx := wx - (ax + abx * u)
			var dy := wy - (ay + aby * u)
			var d := sqrt(dx * dx + dy * dy)
			var cov := clampf(w * 0.5 - d + 0.6, 0.0, 1.4) / 1.4
			if cov > 0.0:
				_mix_px(gx, gy, cr, cg, cb, cov * a)


func _bank_point(k: int, side: float, dout: float) -> Vector2:
	var c: Vector2 = s_pos[clampi(k, 0, SAMPLE_N)]
	var tan: Vector2 = s_tan[clampi(k, 0, SAMPLE_N)]
	var nrm := Vector2(-tan.y, tan.x)
	return c + nrm * side * (s_w[clampi(k, 0, SAMPLE_N)] + dout)


func _stamp_bed_pebbles(rng: RandomNumberGenerator) -> void:
	# 河床卵石：24px 网格 hash，每格 0–1 颗（r 3–7px），浅水青调 + 左上亮面 / 右下暗边
	for cy in 16:
		for cx in 54:
			var h := _hash01(cx * 7 + 1, cy * 11 + 5)
			if h < 0.34:
				continue
			var wx := float(cx) * 24.0 + 4.0 + 16.0 * _hash01(cx * 13 + 3, cy * 17 + 9)
			var wy := float(cy) * 24.0 + 4.0 + 16.0 * _hash01(cx * 5 + 7, cy * 3 + 2)
			var dep := _bilinear(g_depth, Vector2(wx, wy))
			if dep < 0.035:
				continue
			var pr := 3.0 + 4.0 * _hash01(cx * 19 + 4, cy * 23 + 6)
			var t := smoothstep(0.05, 0.80, dep)
			var br := lerpf(0.58, 0.25, t)
			var bg := lerpf(0.66, 0.38, t)
			var bb := lerpf(0.68, 0.42, t)
			var pick := _hash01(cx * 29 + 1, cy * 31 + 3)
			if pick < 0.33:
				br *= 1.22
				bg *= 1.16
				bb *= 1.10
			elif pick > 0.72:
				br *= 0.80
				bg *= 0.84
				bb *= 0.88
			_stamp_disc(wx + 1.0, wy + 1.4, pr + 1.2, lerpf(0.14, 0.08, t), lerpf(0.22, 0.15, t), lerpf(0.26, 0.18, t), 0.45)
			_stamp_disc(wx, wy, pr, br, bg, bb, 0.88, 0.24)


func _stamp_bank_pebbles(rng: RandomNumberGenerator) -> void:
	# 沿两岸水线外侧 0–24px 撒卵石（约 11 颗 / 100px 岸线），三色
	var pal := [Color(0.78, 0.73, 0.62), Color(0.60, 0.57, 0.51), Color(0.40, 0.39, 0.37)]
	for k in range(0, SAMPLE_N, 2):
		for side: float in [-1.0, 1.0]:
			for j in 2:
				if rng.randf() < 0.18:
					continue
				var kk := clampi(k + (1 if rng.randf() < 0.5 else -1), 0, SAMPLE_N)
				var dout := rng.randf_range(0.5, 24.0)
				var p := _bank_point(kk, side, dout)
				if p.x < 2.0 or p.x > W - 2.0 or p.y < 2.0 or p.y > H - 2.0:
					continue
				var r := rng.randf_range(2.0, 5.5)
				var pc: Color = pal[rng.randi_range(0, 2)]
				_stamp_disc(p.x + 0.8, p.y + 1.2, r + 0.9, 0.13, 0.14, 0.13, 0.40)
				_stamp_disc(p.x, p.y, r, pc.r, pc.g, pc.b, 0.90, 0.22)


func _stamp_waterline(rng: RandomNumberGenerator) -> void:
	# 岸内侧 0–5px 断续白水线（60–140px 段 + 断口，α 0.55–0.75）
	for side in [-1.0, 1.0]:
		var acc := 0.0
		var seg_on := rng.randf() < 0.75
		var seg_left := rng.randf_range(80.0, 140.0) if seg_on else rng.randf_range(24.0, 60.0)
		for k in SAMPLE_N + 1:
			if k > 0:
				acc += s_pos[k].distance_to(s_pos[k - 1])
			if acc >= seg_left:
				acc = 0.0
				seg_on = not seg_on
				seg_left = rng.randf_range(70.0, 140.0) if seg_on else rng.randf_range(20.0, 60.0)
			if not seg_on:
				continue
			var dout := 1.2 + 1.6 * (0.5 + 0.5 * sin(acc * 0.21 + 1.3))
			var p := _bank_point(k, side, dout)
			var w := 2.2 + 1.0 * sin(acc * 0.13 + 0.4)
			_stamp_disc(p.x, p.y, w, 0.945, 0.975, 0.965, 0.82)


func _stamp_leaves(rng: RandomNumberGenerator) -> void:
	# 岸边暖色落叶 ~110 片（3–6px，4 色）
	var cols := [Color(0.788, 0.376, 0.165), Color(0.878, 0.604, 0.220), Color(0.612, 0.235, 0.133), Color(0.847, 0.690, 0.290)]
	for i in 130:
		var k := rng.randi_range(0, SAMPLE_N)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var dout := rng.randf_range(14.0, 150.0)
		var p := _bank_point(k, side, dout)
		if p.x < 3.0 or p.x > W - 3.0 or p.y < 3.0 or p.y > H - 3.0:
			continue
		var c: Color = cols[rng.randi_range(0, 3)]
		var r := rng.randf_range(1.8, 3.2)
		_stamp_disc(p.x + 0.5, p.y + 0.7, r + 0.8, 0.12, 0.09, 0.06, 0.35)
		_stamp_disc(p.x, p.y, r, c.r, c.g, c.b, 0.88)
		_stamp_seg(p.x - r * 0.5, p.y, p.x + r * 0.5, p.y - 0.6, 0.8, minf(c.r + 0.12, 1.0), minf(c.g + 0.12, 1.0), minf(c.b + 0.08, 1.0), 0.6)


func _stamp_tufts(rng: RandomNumberGenerator) -> void:
	# 草丛短线 55 簇（每簇 3–5 根短叶）
	for i in 55:
		var k := rng.randi_range(0, SAMPLE_N)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var dout := rng.randf_range(22.0, 170.0)
		var p := _bank_point(k, side, dout)
		if p.x < 6.0 or p.x > W - 6.0 or p.y < 6.0 or p.y > H - 6.0:
			continue
		var blades := rng.randi_range(3, 5)
		for b in blades:
			var ang := rng.randf_range(-0.8, 0.8) - PI * 0.5
			var ln := rng.randf_range(5.0, 10.0)
			var tip := p + Vector2(cos(ang), sin(ang)) * ln + Vector2(rng.randf_range(-1.5, 1.5), 0.0)
			var col := Color(0.30, 0.46, 0.22) if rng.randf() < 0.6 else Color(0.48, 0.52, 0.28)
			_stamp_seg(p.x, p.y, tip.x, tip.y, 1.5, col.r, col.g, col.b, 0.85)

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
			# 倒影色：保留对岸暖叶/苔藓/湿沙的色相，略提亮（第二轮：更容易“看见倒影”）
			r = clampf(r * 0.94 + 0.05, 0.0, 1.0)
			g = clampf(g * 1.00 + 0.05, 0.0, 1.0)
			bl = clampf(bl * 0.88 + 0.04, 0.0, 1.0)
			var alpha := (1.0 - smoothstep(0.03, 0.68, depth)) * 0.86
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

func build_ribbon_mesh(across_seg: int = 8) -> ArrayMesh:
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
