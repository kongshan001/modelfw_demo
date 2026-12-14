extends RefCounted
## 2D 有符号距离场（SDF）：由 station_map 的墙 / 掩体 / 箱子矩形生成距离场纹理。
## 障碍内为负距离、障碍外为正距离（世界像素），编码进 RGBA8 的 R 通道（0.5 = 0）。
## 同时提供与 shader 同构的 CPU 安全圆步进（Ray Marching + k·h/t 软阴影可见度），
## 供敌人视线遮挡判定与 headless smoke 使用。纯 RefCounted，不依赖场景树。

const MapScript = preload("res://scripts/station_map.gd")

const DEFAULT_RES := Vector2i(384, 240)
const MAX_DIST := 256.0
const DEFAULT_K := 12.0
const DEFAULT_STEPS := 32
const MIN_STEPS := 8
const MAX_STEPS := 64
const START_OFFSET := 8.0
const EPS := 2.0
const MIN_STEP := 3.0
const SAFETY := 0.85
const HIDE_THRESHOLD := 0.35
const FLASH_OFF_DETECT_MUL := 0.55
const CONE_HALF_DEFAULT := 0.60
const CONE_RANGE_DEFAULT := 500.0
const K_MIN := 2.0
const K_MAX := 48.0
const CONE_HALF_MIN := 0.15
const CONE_HALF_MAX := 1.2
const CONE_RANGE_MIN := 120.0
const CONE_RANGE_MAX := 900.0

const QUALITY := {
	"low": {"res": Vector2i(192, 120), "steps": 16},
	"medium": {"res": Vector2i(384, 240), "steps": 32},
	"high": {"res": Vector2i(512, 320), "steps": 48},
}

var res := DEFAULT_RES
var world_size := MapScript.WORLD_SIZE
var grid := PackedFloat32Array()
var tex: ImageTexture = null
var build_ms := 0.0
var build_count := 0
var obstacle_count := 0


static func default_obstacles() -> Array:
	var out: Array = []
	for r in MapScript.STRUCT_WALLS:
		out.append(r)
	for c in MapScript.COVERS:
		out.append(c["rect"])
	for ch in MapScript.CHESTS:
		var p: Vector2 = ch["pos"]
		out.append(Rect2(p.x - 14.0, p.y - 9.0, 28.0, 18.0))
	return out


static func clamp_k(v: float) -> float:
	return clampf(v, K_MIN, K_MAX)


static func clamp_steps(v: int) -> int:
	return clampi(v, MIN_STEPS, MAX_STEPS)


static func clamp_cone_half(v: float) -> float:
	return clampf(v, CONE_HALF_MIN, CONE_HALF_MAX)


static func clamp_cone_range(v: float) -> float:
	return clampf(v, CONE_RANGE_MIN, CONE_RANGE_MAX)


static func clamp_res(v: Vector2i) -> Vector2i:
	var r := Vector2i(clampi(v.x, 128, 640), clampi(v.y, 80, 400))
	return r


## Felzenszwalb-Huttenlocher 1D 平方距离变换；f: 0=特征点 / 1e18=空。
static func _edt_1d(f: PackedFloat32Array, n: int, d: PackedFloat32Array, v: PackedInt32Array, z: PackedFloat32Array) -> void:
	const INF := 1e18
	var k := 0
	v[0] = 0
	z[0] = -INF
	z[1] = INF
	for q in range(1, n):
		var fq := f[q] + float(q * q)
		var vk := v[k]
		var s: float = (fq - (f[vk] + float(vk * vk))) / float(2 * q - 2 * vk)
		while s <= z[k]:
			k -= 1
			vk = v[k]
			s = (fq - (f[vk] + float(vk * vk))) / float(2 * q - 2 * vk)
		k += 1
		v[k] = q
		z[k] = s
		z[k + 1] = INF
	k = 0
	for q in range(n):
		while z[k + 1] < float(q):
			k += 1
		var dx := q - v[k]
		d[q] = f[v[k]] + float(dx * dx)


func build(obstacles: Array = [], p_res := DEFAULT_RES, p_world := MapScript.WORLD_SIZE) -> void:
	var t0 := Time.get_ticks_usec()
	res = clamp_res(p_res)
	world_size = p_world
	if obstacles.is_empty():
		obstacles = default_obstacles()
	obstacle_count = obstacles.size()
	var w := res.x
	var h := res.y
	var tile := Vector2(world_size.x / float(w), world_size.y / float(h))

	# 栅格化障碍（单元中心落在矩形内即标记；过窄矩形保底 1 格）
	var occ := PackedByteArray()
	occ.resize(w * h)
	for raw in obstacles:
		var r: Rect2 = raw
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			continue
		var x0 := maxi(0, int(ceil(r.position.x / tile.x - 0.5)))
		var x1 := mini(w - 1, int(floor(r.end.x / tile.x - 0.5)))
		var y0 := maxi(0, int(ceil(r.position.y / tile.y - 0.5)))
		var y1 := mini(h - 1, int(floor(r.end.y / tile.y - 0.5)))
		if x1 < x0:
			x0 = clampi(int(r.get_center().x / tile.x), 0, w - 1)
			x1 = x0
		if y1 < y0:
			y0 = clampi(int(r.get_center().y / tile.y), 0, h - 1)
			y1 = y0
		for y in range(y0, y1 + 1):
			var row := y * w
			for x in range(x0, x1 + 1):
				occ[row + x] = 1

	var max_n := maxi(w, h)
	var f := PackedFloat32Array()
	f.resize(max_n)
	var d := PackedFloat32Array()
	d.resize(max_n)
	var v := PackedInt32Array()
	v.resize(max_n)
	var z := PackedFloat32Array()
	z.resize(max_n + 1)
	const INF := 1e18

	# 障碍外：到最近障碍单元的平方欧氏距离
	var out_d := PackedFloat32Array()
	out_d.resize(w * h)
	for y in range(h):
		var row := y * w
		for x in range(w):
			f[x] = 0.0 if occ[row + x] != 0 else INF
		_edt_1d(f, w, d, v, z)
		for x in range(w):
			out_d[row + x] = d[x]
	for x in range(w):
		for y in range(h):
			f[y] = out_d[y * w + x]
		_edt_1d(f, h, d, v, z)
		for y in range(h):
			out_d[y * w + x] = d[y]

	# 障碍内：到最近空地单元的平方欧氏距离（取负）
	var in_d := PackedFloat32Array()
	in_d.resize(w * h)
	for y in range(h):
		var row := y * w
		for x in range(w):
			f[x] = 0.0 if occ[row + x] == 0 else INF
		_edt_1d(f, w, d, v, z)
		for x in range(w):
			in_d[row + x] = d[x]
	for x in range(w):
		for y in range(h):
			f[y] = in_d[y * w + x]
		_edt_1d(f, h, d, v, z)
		for y in range(h):
			in_d[y * w + x] = d[y]

	var tile_w := world_size.x / float(w)
	var tile_h := world_size.y / float(h)
	var tile_scale := (tile_w + tile_h) * 0.5
	grid.resize(w * h)
	for i in range(w * h):
		if occ[i] != 0:
			grid[i] = -sqrt(in_d[i]) * tile_scale
		else:
			grid[i] = sqrt(out_d[i]) * tile_scale

	# 编码为 RGBA8：R = 0.5 + signed/(2*MAX_DIST)，G = |signed|/MAX_DIST，B = 障碍标记
	var bytes := PackedByteArray()
	bytes.resize(w * h * 4)
	var idx := 0
	for i in range(w * h):
		var sv: float = grid[i]
		bytes[idx] = int(round(clampf(0.5 + sv / (2.0 * MAX_DIST), 0.0, 1.0) * 255.0))
		bytes[idx + 1] = int(round(clampf(absf(sv) / MAX_DIST, 0.0, 1.0) * 255.0))
		bytes[idx + 2] = 255 if sv < 0.0 else 0
		bytes[idx + 3] = 255
		idx += 4
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.set_data(w, h, false, Image.FORMAT_RGBA8, bytes)
	tex = ImageTexture.create_from_image(img)
	build_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	build_count += 1


## 双线性采样（与 GPU texture() 在 linear + clamp 下的结果一致）。
func sample(pos: Vector2) -> float:
	if grid.is_empty():
		return 0.0
	var fx := clampf(pos.x / world_size.x * float(res.x) - 0.5, 0.0, float(res.x - 1))
	var fy := clampf(pos.y / world_size.y * float(res.y) - 0.5, 0.0, float(res.y - 1))
	var x0 := int(floor(fx))
	var y0 := int(floor(fy))
	var x1 := mini(x0 + 1, res.x - 1)
	var y1 := mini(y0 + 1, res.y - 1)
	var tx := fx - float(x0)
	var ty := fy - float(y0)
	var w := res.x
	var a: float = grid[y0 * w + x0] * (1.0 - tx) + grid[y0 * w + x1] * tx
	var b: float = grid[y1 * w + x0] * (1.0 - tx) + grid[y1 * w + x1] * tx
	return a * (1.0 - ty) + b * ty


## 与 shader raymarch_vis 同构：从 ro 朝 light_pos 做安全圆步进，
## 返回 0..1 可见度（k·h/t 最小比值 → 近实远柔的半影）。
func visibility(ro: Vector2, light_pos: Vector2, k := DEFAULT_K, steps := DEFAULT_STEPS) -> float:
	if grid.is_empty():
		return 1.0
	if sample(ro) <= 0.0:
		return 0.0
	var to_l := light_pos - ro
	var max_dist := to_l.length()
	if max_dist < 1e-3:
		return 1.0
	var rd := to_l / max_dist
	var res_v := 1.0
	var t := START_OFFSET
	var n := clamp_steps(steps)
	for _i in range(n):
		if t >= max_dist:
			break
		var h := sample(ro + rd * t)
		if h < EPS:
			return 0.0
		res_v = minf(res_v, k * h / t)
		t += clampf(h * SAFETY, MIN_STEP, max_dist - t)
	return clampf(res_v, 0.0, 1.0)


func info() -> Dictionary:
	return {
		"res": res,
		"world_size": world_size,
		"max_dist": MAX_DIST,
		"obstacles": obstacle_count,
		"build_ms": snappedf(build_ms, 0.01),
		"build_count": build_count,
		"has_texture": tex != null,
	}
