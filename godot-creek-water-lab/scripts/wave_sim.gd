class_name WaveSim
extends RefCounted
# 模式 7：高度场波动方程（固定 60Hz 子步）
#   next = (2*cur - prev + k*laplacian) * damping,  k = c²dt²/dx² ∝ wave_speed
# 点击注入高斯波包；两点先后注入 → 波前相交干涉。纹理 R = 0.5 + 0.5*h。
# 性能：只遍历河道格 inner_cells + 复用 Image/字节缓冲。

const RES_LIST: Array[Vector2i] = [Vector2i(96, 54), Vector2i(128, 72), Vector2i(160, 90)]
const RES_LABELS: PackedStringArray = ["低 96×54", "中 128×72", "高 160×90"]
const FIXED_DT := 1.0 / 60.0
const DAMPING := 0.9972

var gw := 128
var gh := 72
var res_index := 1
var cur := PackedFloat32Array()
var prev := PackedFloat32Array()
var nxt := PackedFloat32Array()
var mask := PackedByteArray()
var inner_cells := PackedInt32Array()
var water_cells := PackedInt32Array()
var tex: ImageTexture
var steps_done := 0
var total_injections := 0
var _accum := 0.0
var _rng := RandomNumberGenerator.new()
var _rng_seed := 12345
var _rain_accum := 0.0
var _bytes := PackedByteArray()
var _img: Image
var last_k := 0.1


func setup(model: RiverModel, res_i: int = 1) -> void:
	res_index = clampi(res_i, 0, RES_LIST.size() - 1)
	var r: Vector2i = RES_LIST[res_index]
	gw = r.x
	gh = r.y
	var size := gw * gh
	cur.resize(size)
	cur.fill(0.0)
	prev.resize(size)
	prev.fill(0.0)
	nxt.resize(size)
	nxt.fill(0.0)
	mask.resize(size)
	mask.fill(0)
	inner_cells = PackedInt32Array()
	water_cells = PackedInt32Array()
	for y in gh:
		for x in gw:
			var wx := (float(x) + 0.5) / float(gw) * RiverModel.W
			var wy := (float(y) + 0.5) / float(gh) * RiverModel.H
			var i := y * gw + x
			var dep := model.depth_at(Vector2(wx, wy))
			if dep > 0.05:
				# 第二轮（P1-3）：石头格视为 Dirichlet 边界（h=0），波碰到石头会被挡住/绕射；雨滴也不落在石内
				var blocked := false
				for rock in model.rocks:
					var rp: Vector2 = rock["pos"]
					var rr: float = float(rock["r"]) + 4.0
					var ddx := wx - rp.x
					var ddy := wy - rp.y
					if ddx * ddx + ddy * ddy <= rr * rr:
						blocked = true
						break
				if not blocked:
					mask[i] = 1
					if x > 0 and x < gw - 1 and y > 0 and y < gh - 1:
						inner_cells.append(i)
					if dep > 0.22:
						water_cells.append(i)
	_accum = 0.0
	_rain_accum = 0.0
	steps_done = 0
	total_injections = 0
	_rng.seed = _rng_seed
	_bytes = PackedByteArray()
	_bytes.resize(size * 4)
	# 初始化：R=128（h=0），A=255；之后每帧只更新河道格 R
	for i in size:
		_bytes[i * 4] = 128
		_bytes[i * 4 + 3] = 255
	_img = Image.create(gw, gh, false, Image.FORMAT_RGBA8)
	_sync_tex(true)


func _sync_tex(force: bool = false) -> void:
	var bytes := _bytes
	var cc := cur
	for i in inner_cells:
		var rv: float = 127.5 + cc[i] * 127.5
		bytes[i * 4] = 255 if rv > 255.0 else (0 if rv < 0.0 else int(rv))
	_img.set_data(gw, gh, false, Image.FORMAT_RGBA8, bytes)
	if tex == null or force:
		tex = ImageTexture.create_from_image(_img)
	else:
		tex.update(_img)


func advance(dt: float, speed: float) -> void:
	if dt <= 0.0:
		return
	_accum += dt
	var k := clampf(0.11 * speed, 0.015, 0.36)
	last_k = k
	var n := 0
	while _accum >= FIXED_DT and n < 4:
		_step(k)
		_accum -= FIXED_DT
		n += 1
	if n > 0:
		_sync_tex()


func step_n(n: int, speed: float = 1.0) -> void:
	var k := clampf(0.11 * speed, 0.015, 0.36)
	last_k = k
	for _i in n:
		_step(k)
	_sync_tex()


func _step(k: float) -> void:
	var w := gw
	var cc := cur
	var pp := prev
	var nn := nxt
	for i in inner_cells:
		var c: float = cc[i]
		var lap: float = cc[i - 1] + cc[i + 1] + cc[i - w] + cc[i + w] - 4.0 * c
		nn[i] = (2.0 * c - pp[i] + k * lap) * DAMPING
	var tmp := prev
	prev = cur
	cur = nxt
	nxt = tmp
	steps_done += 1


func inject(pos: Vector2, radius: float = 46.0, amp: float = 0.85) -> bool:
	if mask.is_empty():
		return false
	var cx := pos.x / RiverModel.W * float(gw)
	var cy := pos.y / RiverModel.H * float(gh)
	var rc := int(ceil(radius / RiverModel.W * float(gw))) + 1
	var sigma := maxf(radius * 0.5, 6.0)
	var x0 := maxi(1, int(cx) - rc)
	var x1 := mini(gw - 2, int(cx) + rc)
	var y0 := maxi(1, int(cy) - rc)
	var y1 := mini(gh - 2, int(cy) + rc)
	var touched := false
	for y in range(y0, y1 + 1):
		var wy := (float(y) + 0.5) / float(gh) * RiverModel.H
		for x in range(x0, x1 + 1):
			var i := y * gw + x
			if mask[i] == 0:
				continue
			var wx := (float(x) + 0.5) / float(gw) * RiverModel.W
			var dx := wx - pos.x
			var dy := wy - pos.y
			var d2 := dx * dx + dy * dy
			var g := exp(-d2 / (2.0 * sigma * sigma))
			if g > 0.002:
				cur[i] += amp * g
				prev[i] += amp * g
				touched = true
	if touched:
		total_injections += 1
	return touched


func rain(dt: float, intensity: float) -> int:
	if intensity <= 0.01 or water_cells.is_empty():
		return 0
	_rain_accum += dt * intensity * 16.0
	var spawned := 0
	while _rain_accum >= 1.0 and spawned < 3:
		_rain_accum -= 1.0
		var ci := _rng.randi_range(0, water_cells.size() - 1)
		var idx := water_cells[ci]
		var gx := idx % gw
		var gy := idx / gw
		var pos := Vector2((float(gx) + 0.5) / float(gw) * RiverModel.W, (float(gy) + 0.5) / float(gh) * RiverModel.H)
		inject(pos, 18.0, 0.22 + 0.22 * _rng.randf())
		spawned += 1
	return spawned


func reset() -> void:
	cur.fill(0.0)
	prev.fill(0.0)
	nxt.fill(0.0)
	steps_done = 0
	total_injections = 0
	_accum = 0.0
	_rain_accum = 0.0
	_sync_tex()


func max_abs() -> float:
	var m := 0.0
	for i in inner_cells:
		var a := absf(cur[i])
		if a > m:
			m = a
	return m


func height_at(pos: Vector2) -> float:
	if cur.is_empty():
		return 0.0
	var fx := clampf(pos.x / RiverModel.W * float(gw) - 0.5, 0.0, float(gw - 2))
	var fy := clampf(pos.y / RiverModel.H * float(gh) - 0.5, 0.0, float(gh - 2))
	var x0 := int(floor(fx))
	var y0 := int(floor(fy))
	var ax := fx - float(x0)
	var ay := fy - float(y0)
	var i00 := y0 * gw + x0
	var h0 := lerpf(lerpf(cur[i00], cur[i00 + 1], ax), lerpf(cur[i00 + gw], cur[i00 + gw + 1], ax), ay)
	return h0
