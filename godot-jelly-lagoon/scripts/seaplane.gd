class_name Seaplane
extends Node3D
# 按日程运行的水上飞机：停泊 → 滑行起飞 → 绕场巡航 → 降落进场 → 停泊（34 s 周期）。
# 程序化网格（机身白 + 红橙/黄条纹 + 高置机翼 + 双浮筒 + 旋转螺旋桨）。

const CYCLE := 34.0
const DOCK_TIME := 3.0
const FLIGHT_TIME := 28.0

# (x, 距海平面高度, z)：闭合 Catmull-Rom 路径（起飞跑道在岛前水面，绕方块一圈）
const PATH_POINTS := [
	[-1.55, 0.03, 1.78],
	[-0.70, 0.03, 1.78],
	[0.20, 0.12, 1.78],
	[1.05, 0.75, 1.68],
	[1.95, 1.55, 1.05],
	[2.95, 2.05, -0.10],
	[3.15, 2.20, -1.75],
	[2.05, 2.25, -3.05],
	[0.20, 2.30, -3.55],
	[-1.90, 2.25, -3.20],
	[-3.10, 2.15, -1.95],
	[-3.45, 1.90, -0.25],
	[-3.05, 1.15, 1.20],
	[-2.45, 0.35, 1.70],
	[-1.95, 0.04, 1.79],
]

var schedule_time := 0.0
var running := true
var phase_label := "停泊"
var altitude_above_sea := 0.03
var progress := 0.0
var tick_time := 0.0
var prop_angle := 0.0
var body_mi: MeshInstance3D
var prop_mi: MeshInstance3D
var material: ShaderMaterial
var _pts: Array[Vector3] = []

func build(mat: ShaderMaterial) -> void:
	material = mat
	_pts.clear()
	for p in PATH_POINTS:
		_pts.append(Vector3(float(p[0]), TerrainField.SEA_Y + float(p[1]), float(p[2])))
	var b := MeshBuilder.new()
	_build_body(b)
	body_mi = MeshInstance3D.new()
	body_mi.name = "SeaplaneBody"
	body_mi.mesh = b.commit("seaplane_body")
	body_mi.material_override = mat
	body_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(body_mi)
	var pb := MeshBuilder.new()
	_build_propagator(pb)
	prop_mi = MeshInstance3D.new()
	prop_mi.name = "Propeller"
	prop_mi.mesh = pb.commit("seaplane_prop")
	prop_mi.material_override = mat
	prop_mi.position = Vector3(0.292, 0.0, 0.0)
	add_child(prop_mi)
	_apply_pose(0.0)

func _build_body(b: MeshBuilder) -> void:
	var white := Pal.lin(0xF7F4EA)
	var white2 := Pal.lin(0xE6E2D4)
	var red := Pal.lin(0xE85A3C)
	var yellow := Pal.lin(0xFFD23F)
	var dark := Pal.lin(0x2B3340)
	var glass := Pal.lin(0x1B6B82)
	var glass2 := Pal.lin(0x3FB2C8)
	# 机身（沿 +X 为机头）
	b.add_cylinder(Vector3(-0.30, 0.012, 0.0), Vector3(-0.14, 0.0, 0.0), 0.030, 0.052, 10, white, Transform3D.IDENTITY, true)
	b.add_cylinder(Vector3(-0.14, 0.0, 0.0), Vector3(0.20, 0.0, 0.0), 0.052, 0.058, 12, white, Transform3D.IDENTITY, true)
	b.add_cylinder(Vector3(0.20, 0.0, 0.0), Vector3(0.265, 0.0, 0.0), 0.058, 0.046, 12, red, Transform3D.IDENTITY, true, white2)
	# 色带
	b.add_cylinder(Vector3(0.015, 0.0, 0.0), Vector3(0.058, 0.0, 0.0), 0.0605, 0.0605, 12, yellow, Transform3D.IDENTITY, false)
	b.add_cylinder(Vector3(0.115, 0.0, 0.0), Vector3(0.152, 0.0, 0.0), 0.0605, 0.0605, 12, red, Transform3D.IDENTITY, false)
	b.add_cylinder(Vector3(-0.10, 0.0, 0.0), Vector3(-0.07, 0.0, 0.0), 0.0578, 0.0562, 12, dark, Transform3D.IDENTITY, false)
	# 座舱罩
	b.add_ellipsoid(Vector3(0.085, 0.056, 0.0), Vector3(0.082, 0.040, 0.046), 10, 5, glass, Transform3D.IDENTITY, glass2)
	# 高置机翼
	b.add_box(Vector3(-0.02, 0.108, 0.0), Vector3(0.20, 0.022, 0.78), white, Transform3D.IDENTITY, white)
	b.add_box(Vector3(-0.02, 0.109, 0.375), Vector3(0.202, 0.024, 0.055), yellow)
	b.add_box(Vector3(-0.02, 0.109, -0.375), Vector3(0.202, 0.024, 0.055), yellow)
	b.add_box(Vector3(-0.02, 0.110, 0.0), Vector3(0.204, 0.024, 0.10), red)
	# 翼撑
	for sz in [1.0, -1.0]:
		b.add_cylinder(Vector3(0.0, -0.012, 0.055 * sz), Vector3(-0.02, 0.098, 0.17 * sz), 0.007, 0.006, 5, dark)
		b.add_cylinder(Vector3(-0.04, -0.012, 0.055 * sz), Vector3(-0.03, 0.098, 0.17 * sz), 0.007, 0.006, 5, dark)
	# 尾翼
	b.add_box(Vector3(-0.272, 0.085, 0.0), Vector3(0.10, 0.16, 0.018), white)
	b.add_box(Vector3(-0.285, 0.150, 0.0), Vector3(0.07, 0.035, 0.020), red)
	b.add_box(Vector3(-0.272, 0.022, 0.0), Vector3(0.085, 0.014, 0.26), white)
	b.add_box(Vector3(-0.272, 0.023, 0.115), Vector3(0.087, 0.015, 0.035), yellow)
	b.add_box(Vector3(-0.272, 0.023, -0.115), Vector3(0.087, 0.015, 0.035), yellow)
	# 双浮筒
	for sz in [1.0, -1.0]:
		var zc: float = 0.115 * float(sz)
		b.add_cylinder(Vector3(-0.22, -0.128, zc), Vector3(0.15, -0.128, zc), 0.026, 0.030, 8, white, Transform3D.IDENTITY, true)
		b.add_cylinder(Vector3(0.15, -0.128, zc), Vector3(0.255, -0.122, zc), 0.030, 0.006, 8, white, Transform3D.IDENTITY, true, white2)
		b.add_cylinder(Vector3(0.19, -0.126, zc), Vector3(0.225, -0.125, zc), 0.0285, 0.024, 8, red, Transform3D.IDENTITY, false)
		# 浮筒支柱
		for sx in [0.062, -0.10]:
			b.add_cylinder(Vector3(sx, -0.03, 0.045 * sz), Vector3(sx, -0.108, zc), 0.007, 0.007, 5, dark)
	# 尾部小翼
	b.add_box(Vector3(-0.31, 0.03, 0.0), Vector3(0.05, 0.016, 0.04), dark)

func _build_propagator(b: MeshBuilder) -> void:
	# 螺旋桨：两片桨叶绕本地 X 轴旋转（原点在桨毂）
	var dark := Pal.lin(0x262B34)
	var red := Pal.lin(0xE85A3C)
	b.add_box(Vector3(0, 0.0, 0.0), Vector3(0.014, 0.30, 0.038), dark)
	b.add_box(Vector3(0, 0.0, 0.0), Vector3(0.010, 0.12, 0.060), dark)
	b.add_cylinder(Vector3(-0.01, 0, 0), Vector3(0.035, 0, 0), 0.024, 0.006, 8, red, Transform3D.IDENTITY, true)

func sample_path(u: float) -> Vector3:
	var n := _pts.size()
	var s := fposmod(u, 1.0) * float(n)
	var i := int(floor(s))
	var f := s - float(i)
	var p0: Vector3 = _pts[(i - 1 + n) % n]
	var p1: Vector3 = _pts[i % n]
	var p2: Vector3 = _pts[(i + 1) % n]
	var p3: Vector3 = _pts[(i + 2) % n]
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * f + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * f * f + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * f * f * f)

func update(delta: float) -> void:
	tick_time += delta
	if running:
		schedule_time = fposmod(schedule_time + delta, CYCLE)
	else:
		schedule_time = 0.0
	_apply_pose(delta)

func _apply_pose(delta: float) -> void:
	var t := schedule_time
	var docked := true
	var ue := 0.0
	var pos: Vector3 = _pts[0]
	var fwd := Vector3(1, 0, 0)
	var roll := 0.0
	if running and t >= DOCK_TIME and t < DOCK_TIME + FLIGHT_TIME:
		docked = false
		var u := (t - DOCK_TIME) / FLIGHT_TIME
		progress = u
		ue = u * 0.45 + (u * u * (3.0 - 2.0 * u)) * 0.55
		pos = sample_path(ue)
		var a := sample_path(ue - 0.004)
		var b := sample_path(ue + 0.004)
		var d := b - a
		if d.length() > 1e-5:
			fwd = d.normalized()
		# 转向曲率 → 滚转
		var a2 := sample_path(ue + 0.004)
		var b2 := sample_path(ue + 0.016)
		var f2 := (b2 - a2).normalized()
		var turn := fwd.cross(f2).y
		roll = clampf(-turn * 7.5, -0.42, 0.42)
		if u < 0.22:
			phase_label = "滑行起飞"
		elif u < 0.78:
			phase_label = "绕场巡航"
		else:
			phase_label = "降落进场"
		altitude_above_sea = pos.y - TerrainField.SEA_Y
	else:
		progress = 0.0
		pos = _pts[0]
		pos.y += 0.012 * sin(tick_time * 2.2)
		fwd = Vector3(1, 0, 0)
		roll = 0.035 * sin(tick_time * 1.7)
		altitude_above_sea = pos.y - TerrainField.SEA_Y
		if not running:
			phase_label = "日程暂停"
		elif t < DOCK_TIME:
			phase_label = "停泊"
		else:
			phase_label = "已降落"
	# 基向量：X = 机头，Y = 上，Z = 右（x × y = z）
	var z_axis := fwd.cross(Vector3.UP)
	if z_axis.length() < 0.001:
		z_axis = Vector3.FORWARD
	z_axis = z_axis.normalized()
	var y_axis := z_axis.cross(fwd).normalized()
	if absf(roll) > 0.0001:
		var q := Quaternion(fwd, roll)
		y_axis = (q * y_axis).normalized()
		z_axis = (q * z_axis).normalized()
	var basis := Basis(fwd, y_axis, z_axis)
	transform = Transform3D(basis, pos)
	# 螺旋桨
	var spin := 30.0 if not docked else (4.5 if running else 0.0)
	prop_angle += delta * spin
	if prop_mi != null:
		prop_mi.rotation = Vector3(prop_angle, 0.0, 0.0)

func schedule_info() -> Dictionary:
	var t := schedule_time
	var next := 0.0
	if running:
		if t < DOCK_TIME:
			next = DOCK_TIME - t
		elif t < DOCK_TIME + FLIGHT_TIME:
			next = 0.0
		else:
			next = CYCLE - t + DOCK_TIME
	return {
		"phase": phase_label,
		"schedule_time": t,
		"cycle": CYCLE,
		"dock_time": DOCK_TIME,
		"flight_time": FLIGHT_TIME,
		"progress": progress,
		"altitude_above_sea": altitude_above_sea,
		"next_departure": next,
		"running": running,
		"path_points": _pts.size(),
	}

func set_running(on: bool) -> void:
	running = on
	if not on:
		schedule_time = 0.0
		_apply_pose(0.0)

func set_schedule_time(t: float) -> void:
	schedule_time = fposmod(t, CYCLE)
	_apply_pose(0.0)
