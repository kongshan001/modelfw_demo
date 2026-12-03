class_name WaterField
extends RefCounted

# 水体数据层（纯 CPU，可无头运行）：
#   320×180 世界栅格（每格 4 世界像素），R=覆盖率 / G=深度 / B=流速 / A=流向角。
#   池塘 = 椭圆 + 角向扰动；溪流 = 正弦河道 + 收窄；两者取 SDF 并集。
#   深度用 2-Pass 8 邻域倒角距离变换；另算“离水距离”供岸边画沙。
#   复用 GT-R01 的倒角距离思路（这里只保留单水体 + 出水口流向，不搬 BFS 分类）。

const WORLD := Vector2(1280.0, 720.0)
const COLS := 320
const ROWS := 180
const CELL := 4.0
const DIAG := 1.41421356
const INF := 9999.0
const DEPTH_FALLOFF := 52.0

const POND_C := Vector2(430.0, 515.0)
const POND_R := Vector2(300.0, 165.0)
const STREAM_START := 620.0
const STREAM_END := 1280.0
const MAX_FLOW_PX := 26.0
const POND_FLOW_PX := 1.6

var coverage := PackedFloat32Array()
var depth := PackedFloat32Array()
var speed01 := PackedFloat32Array()
var angle01 := PackedFloat32Array()
var land_dist := PackedFloat32Array()
var hard := PackedByteArray()

var water_cells := 0
var build_ms := 0
var image: Image
var texture: ImageTexture


func build() -> void:
	var t0 := Time.get_ticks_usec()
	var total := COLS * ROWS
	coverage.resize(total)
	depth.resize(total)
	speed01.resize(total)
	angle01.resize(total)
	land_dist.resize(total)
	hard.resize(total)
	water_cells = 0

	var depth_cells := PackedFloat32Array()
	depth_cells.resize(total)
	var land_cells := PackedFloat32Array()
	land_cells.resize(total)

	for cy in ROWS:
		for cx in COLS:
			var i := cy * COLS + cx
			var p := Vector2((float(cx) + 0.5) * CELL, (float(cy) + 0.5) * CELL)
			var sd := water_sd(p)
			var is_hard := sd < 0.0
			hard[i] = 1 if is_hard else 0
			if is_hard:
				water_cells += 1
			# 软边：跨约 5 世界像素从 1 落到 0，shader 再按像素抖动阈值。
			coverage[i] = clampf(0.5 - sd / (CELL * 1.25), 0.0, 1.0)
			depth_cells[i] = INF if is_hard else 0.0
			land_cells[i] = 0.0 if is_hard else INF

	_chamfer(depth_cells, false)
	_chamfer(land_cells, true)

	for cy in ROWS:
		for cx in COLS:
			var i := cy * COLS + cx
			var p := Vector2((float(cx) + 0.5) * CELL, (float(cy) + 0.5) * CELL)
			var dc := minf(depth_cells[i], 40.0)
			if hard[i] == 1:
				var px := dc * CELL
				depth[i] = 1.0 - exp(-px / DEPTH_FALLOFF)
			else:
				depth[i] = 0.0
			land_dist[i] = minf(land_cells[i], 40.0)
			var stream_t := clampf((p.x - STREAM_START) / (STREAM_END - STREAM_START), 0.0, 1.0)
			var in_stream := stream_sd(p) < 0.0 and p.x > STREAM_START
			var sp := POND_FLOW_PX
			var ang := 0.04 * sin(p.x * 0.012) + 0.03 * sin(p.y * 0.021)
			if in_stream:
				sp = lerpf(4.0, MAX_FLOW_PX, stream_t)
				var slope := 16.0 * 0.011 * cos((p.x - 700.0) * 0.011)
				slope += 9.0 * 0.031 * cos((p.x - 700.0) * 0.031 + 1.7)
				ang = atan2(slope, 1.0)
			speed01[i] = clampf(sp / MAX_FLOW_PX, 0.0, 1.0)
			angle01[i] = (ang + PI) / TAU

	var bytes := PackedByteArray()
	bytes.resize(COLS * ROWS * 4)
	for cy in ROWS:
		for cx in COLS:
			var i := cy * COLS + cx
			var bi := i * 4
			bytes[bi] = int(coverage[i] * 255.0)
			bytes[bi + 1] = int(depth[i] * 255.0)
			bytes[bi + 2] = int(speed01[i] * 255.0)
			bytes[bi + 3] = int(angle01[i] * 255.0)
	image = Image.create_from_data(COLS, ROWS, false, Image.FORMAT_RGBA8, bytes)
	texture = ImageTexture.create_from_image(image)
	build_ms = (Time.get_ticks_usec() - t0) / 1000.0


func _chamfer(dist: PackedFloat32Array, land_pass: bool) -> void:
	# 正向：左 / 左上 / 上 / 右上。
	for y in ROWS:
		for x in COLS:
			var i := y * COLS + x
			if dist[i] <= 0.0:
				continue
			var d := dist[i]
			if x > 0:
				d = minf(d, dist[i - 1] + 1.0)
			if y > 0:
				d = minf(d, dist[i - COLS] + 1.0)
				if x > 0:
					d = minf(d, dist[i - COLS - 1] + DIAG)
				if x < COLS - 1:
					d = minf(d, dist[i - COLS + 1] + DIAG)
			dist[i] = d
	# 反向：右 / 右下 / 下 / 左下。
	for y in range(ROWS - 1, -1, -1):
		for x in range(COLS - 1, -1, -1):
			var i := y * COLS + x
			if dist[i] <= 0.0:
				continue
			var d := dist[i]
			if x < COLS - 1:
				d = minf(d, dist[i + 1] + 1.0)
			if y < ROWS - 1:
				d = minf(d, dist[i + COLS] + 1.0)
				if x < COLS - 1:
					d = minf(d, dist[i + COLS + 1] + DIAG)
				if x > 0:
					d = minf(d, dist[i + COLS - 1] + DIAG)
			dist[i] = d


# ── 形状 ────────────────────────────────────────────────────────────────
func pond_sd(p: Vector2) -> float:
	var d := Vector2((p.x - POND_C.x) / POND_R.x, (p.y - POND_C.y) / POND_R.y)
	var ang := atan2(d.y, d.x)
	var wob := 1.0
	wob += 0.028 * sin(ang * 3.0 + 1.1)
	wob += 0.016 * sin(ang * 7.0 - 0.4)
	wob += 0.010 * sin(ang * 11.0 + 2.0)
	return (d.length() - wob) * 150.0


func stream_center(x: float) -> float:
	return 505.0 + 16.0 * sin((x - 700.0) * 0.011) + 9.0 * sin((x - 700.0) * 0.031 + 1.7)


func stream_half(x: float) -> float:
	return lerpf(62.0, 21.0, clampf((x - STREAM_START) / (STREAM_END - STREAM_START), 0.0, 1.0))


func stream_sd(p: Vector2) -> float:
	if p.x < STREAM_START:
		return 999.0
	return absf(p.y - stream_center(p.x)) - stream_half(p.x)


func water_sd(p: Vector2) -> float:
	return minf(pond_sd(p), stream_sd(p))


# ── 查询 ────────────────────────────────────────────────────────────────
func _idx(p: Vector2) -> int:
	var cx := clampi(int(p.x / CELL), 0, COLS - 1)
	var cy := clampi(int(p.y / CELL), 0, ROWS - 1)
	return cy * COLS + cx


func is_water(p: Vector2) -> bool:
	if p.x < 0.0 or p.y < 0.0 or p.x >= WORLD.x or p.y >= WORLD.y:
		return false
	return hard[_idx(p)] == 1


func coverage_at(p: Vector2) -> float:
	if p.x < 0.0 or p.y < 0.0 or p.x >= WORLD.x or p.y >= WORLD.y:
		return 0.0
	return coverage[_idx(p)]


func depth_at(p: Vector2) -> float:
	if p.x < 0.0 or p.y < 0.0 or p.x >= WORLD.x or p.y >= WORLD.y:
		return 0.0
	return depth[_idx(p)]


func speed_at(p: Vector2) -> float:
	if p.x < 0.0 or p.y < 0.0 or p.x >= WORLD.x or p.y >= WORLD.y:
		return 0.0
	return speed01[_idx(p)] * MAX_FLOW_PX


func flow_angle_at(p: Vector2) -> float:
	if p.x < 0.0 or p.y < 0.0 or p.x >= WORLD.x or p.y >= WORLD.y:
		return 0.0
	return angle01[_idx(p)] * TAU - PI


func land_dist_at(p: Vector2) -> float:
	if p.x < 0.0 or p.y < 0.0 or p.x >= WORLD.x or p.y >= WORLD.y:
		return 40.0
	return land_dist[_idx(p)]


func shoreline_y(x: float, max_cells := ROWS) -> float:
	# 取该列最上面的水格，返回世界 y；找不到返回 -1。
	var cx := clampi(int(x / CELL), 0, COLS - 1)
	for cy in mini(max_cells, ROWS):
		if hard[cy * COLS + cx] == 1:
			return (float(cy) + 0.5) * CELL
	return -1.0


func shoreline_y_smooth(x: float) -> float:
	var total := 0.0
	var n := 0
	for k in range(-2, 3):
		var yy := shoreline_y(x + float(k) * CELL)
		if yy >= 0.0:
			total += yy
			n += 1
	if n == 0:
		return -1.0
	return total / float(n)


func random_water_point(rng: RandomNumberGenerator, min_depth := 0.10) -> Vector2:
	for i in 120:
		var p := Vector2(rng.randf_range(8.0, WORLD.x - 8.0), rng.randf_range(8.0, WORLD.y - 8.0))
		if is_water(p) and depth_at(p) >= min_depth:
			return p
	return Vector2(POND_C.x, POND_C.y)


func water_fraction() -> float:
	return float(water_cells) / float(COLS * ROWS)


func get_field_texture() -> Texture2D:
	return texture


func stats() -> Dictionary:
	return {
		"cols": COLS, "rows": ROWS, "cell": CELL,
		"water_cells": water_cells,
		"water_pct": round(water_fraction() * 1000.0) / 10.0,
		"build_ms": round(build_ms * 10.0) / 10.0,
		"texture": [COLS, ROWS],
	}
