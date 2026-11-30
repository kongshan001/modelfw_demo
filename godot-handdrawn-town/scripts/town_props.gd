class_name TownProps
extends RefCounted

## 树/灌木/岩石/草簇/花、灯柱、长椅、市集摊、石桥、三角旗、水车支架。
## 所有零件程序化原创；静态部分合批，水车是动态单网格。

const DEG := PI / 180.0
const ISLAND_RX := 22.5
const ISLAND_RZ := 19.5

var waterwheel_pivot: Node3D
var smoke_sources: Array[Vector3] = []

const TREES := [
	[Vector3(-20.3, 0, -7.0), true, 1.15], [Vector3(-20.6, 0, 2.5), false, 1.0],
	[Vector3(-16.0, 0, 12.8), false, 0.95], [Vector3(-13.0, 0, -13.5), true, 1.05],
	[Vector3(-6.0, 0, -16.3), false, 1.1], [Vector3(4.5, 0, -16.8), true, 0.95],
	[Vector3(13.5, 0, -14.3), false, 1.15], [Vector3(19.8, 0, -8.0), false, 1.0],
	[Vector3(20.3, 0, 3.5), true, 0.9], [Vector3(16.5, 0, 11.0), false, 1.05],
	[Vector3(8.5, 0, 16.8), true, 1.0], [Vector3(-18.5, 0, 5.0), false, 0.95],
	[Vector3(-4.5, 0, -13.5), false, 1.05], [Vector3(-14.2, 0, 0.4), false, 0.9],
]


func build_all(host: Node3D, kit: TownKit, stream_samples: Array[Vector3], stream_widths: Array[float]) -> void:
	for t in TREES:
		_tree(kit, t[0], t[1], t[2])
	_bushes(kit)
	_rocks(kit, stream_samples, stream_widths)
	_grass_and_flowers(kit, stream_samples, stream_widths)
	_lamps(kit)
	_benches(kit)
	_market(kit)
	_bridge(kit)
	_bunting(kit)
	_waterwheel(host, kit, stream_samples)
	_lamp_path(kit, Vector3(-8.3, 0, 9.9))
	_gardens(kit)


func _tree(kit: TownKit, pos: Vector3, autumn: bool, s: float) -> void:
	# 微弯的双段树干
	kit.cyl(Transform3D.IDENTITY, pos + Vector3(0, 1.05 * s, 0), 0.28 * s, 0.17 * s, 2.1 * s,
		"wood_dark", "static", Vector3(0, 0, 2.0), 7)
	kit.cyl(Transform3D.IDENTITY, pos + Vector3(0.10 * s, 2.55 * s, 0), 0.16 * s, 0.10 * s, 1.5 * s,
		"wood_dark", "static", Vector3(0, 0, -6.0), 7)
	var leaves := ["leaf_1", "leaf_2", "leaf_3"] if not autumn else ["leaf_autumn", "leaf_autumn_2", "leaf_autumn"]
	var base := pos + Vector3(0.18 * s, 4.05 * s, 0)
	var blobs := [
		[Vector3(0, 0, 0), 1.72, 0.0],
		[Vector3(-1.08, 0.32, 0.28), 1.30, 1.1],
		[Vector3(1.02, 0.20, -0.14), 1.36, 2.3],
		[Vector3(0.20, 0.95, 0.46), 1.16, 3.2],
		[Vector3(-0.24, -0.48, -0.72), 1.10, 4.0],
		[Vector3(0.74, 0.58, 0.62), 1.0, 5.0],
	]
	for i in blobs.size():
		var b: Array = blobs[i]
		kit.blob(Transform3D.IDENTITY, base + b[0] * s, b[1] * s, leaves[i % 3], "foliage",
			0.12, Vector3(1.04, 0.92, 1.0), b[2])
	# 树冠底部暗面，避免“气球”感
	kit.blob(Transform3D.IDENTITY, base + Vector3(0, -0.85 * s, 0.05), 1.34 * s, "leaf_2", "foliage",
		0.10, Vector3(1.12, 0.52, 1.02), 1.7)
	# 树根
	for i in 3:
		var a := TAU * float(i) / 3.0 + 0.4
		kit.ico(Transform3D.IDENTITY, pos + Vector3(cos(a) * 0.35, 0.10, sin(a) * 0.35),
			0.16, "wood_dark", "static", 0.2, Vector3(1.3, 0.6, 1.0), a)


func _bushes(kit: TownKit) -> void:
	var spots := [
		Vector3(-17.5, 0, -3.0), Vector3(-12.4, 0, 4.8), Vector3(-7.0, 0, 11.8),
		Vector3(3.0, 0, 9.2), Vector3(11.8, 0, 9.8), Vector3(12.2, 0, -9.0),
		Vector3(-3.5, 0, -14.6), Vector3(17.4, 0, 1.0), Vector3(-10.0, 0, 14.8),
	]
	for i in spots.size():
		var p: Vector3 = spots[i]
		var s := 0.55 + 0.2 * absf(sin(i * 1.7))
		kit.blob(Transform3D.IDENTITY, p + Vector3(0, 0.38 * s, 0), s * 1.04, "leaf_2", "foliage", 0.08, Vector3(1.15, 0.8, 1.0), i)
		kit.blob(Transform3D.IDENTITY, p + Vector3(0.42, 0.28 * s, 0.2), s * 0.74, "leaf_1", "foliage", 0.08, Vector3(1.0, 0.8, 1.0), i * 2.0)
		kit.blob(Transform3D.IDENTITY, p + Vector3(-0.32, 0.3 * s, -0.18), s * 0.62, "grass_dark", "foliage", 0.08)


func _rocks(kit: TownKit, stream_samples: Array[Vector3], widths: Array[float]) -> void:
	for i in 14:
		var idx := int(lerpf(3.0, float(stream_samples.size() - 3), float(i) / 13.0))
		var p := stream_samples[idx]
		var tangent := stream_samples[mini(idx + 1, stream_samples.size() - 1)] - stream_samples[maxi(idx - 1, 0)]
		tangent.y = 0
		var perp := Vector3(-tangent.z, 0, tangent.x).normalized()
		var side := 1.0 if i % 3 != 0 else -1.0
		var off := widths[idx] * 0.5 + 0.75 + 0.5 * absf(sin(i * 2.3))
		var r := 0.24 + 0.30 * absf(cos(i * 1.3))
		var mat := "stone" if i % 4 else "moss"
		kit.ico(Transform3D.IDENTITY, p + perp * off * side + Vector3(0, r * 0.55, 0), r, mat,
			"static", 0.28, Vector3(1.3, 0.7, 1.0), i * 1.2)
	# 岛缘大石
	var rim := [
		[Vector3(-19.9, 0, 7.9), 0.9], [Vector3(19.0, 0, 10.4), 0.8], [Vector3(-11.5, 0, 17.6), 0.7],
		[Vector3(13.7, 0, -8.0), 0.6], [Vector3(-2.5, 0, -18.3), 0.75], [Vector3(18.0, 0, -12.6), 0.65],
	]
	for i in rim.size():
		var r: float = rim[i][1]
		var p: Vector3 = rim[i][0]
		kit.ico(Transform3D.IDENTITY, p + Vector3(0, r * 0.55, 0), r, "stone" if i % 2 else "moss",
			"static", 0.26, Vector3(1.25, 0.72, 1.0), i * 1.7)


func _grass_and_flowers(kit: TownKit, stream_samples: Array[Vector3], widths: Array[float]) -> void:
	# 岛缘草簇
	for i in 54:
		var th := TAU * float(i) / 54.0 + 0.13
		var rf := 0.86 + 0.10 * absf(sin(i * 2.7))
		var p := Vector3(cos(th) * ISLAND_RX * rf, 0, sin(th) * ISLAND_RZ * rf)
		if _near_stream(p, stream_samples, 2.8):
			continue
		_tuft(kit, p, i)
	# 溪岸草簇
	for i in 24:
		var idx := int(lerpf(2.0, float(stream_samples.size() - 3), float(i) / 23.0))
		var p := stream_samples[idx]
		var tangent := stream_samples[mini(idx + 1, stream_samples.size() - 1)] - stream_samples[maxi(idx - 1, 0)]
		tangent.y = 0
		var perp := Vector3(-tangent.z, 0, tangent.x).normalized()
		var off := widths[idx] * 0.5 + 0.55
		var side := 1.0 if i % 2 == 0 else -1.0
		_tuft(kit, p + perp * off * side, i * 3)
	# 草地上的小花簇
	for i in 34:
		var th := kit.rng.randf() * TAU
		var rf := sqrt(kit.rng.randf()) * 0.86
		var p := Vector3(cos(th) * ISLAND_RX * rf, 0, sin(th) * ISLAND_RZ * rf)
		if p.length() < 7.0 and absf(p.x) < 7.5:
			continue
		if _near_stream(p, stream_samples, 2.2):
			continue
		_flower_cluster(kit, p, i)
	# 广场边的花圃
	for i in 18:
		var th := TAU * float(i) / 18.0
		var p := Vector3(cos(th) * 7.15, 0, sin(th) * 7.15 + 0.3)
		_flower_cluster(kit, p, i + 40)


func _near_stream(p: Vector3, samples: Array[Vector3], dist: float) -> bool:
	for s in samples:
		if Vector2(p.x - s.x, p.z - s.z).length() < dist:
			return true
	return false


func _tuft(kit: TownKit, p: Vector3, seed: int) -> void:
	for k in 3:
		var a := TAU * float(k) / 3.0 + float(seed) * 0.9
		var tilt := Vector3(8.0 * sin(float(seed) + k), 0, 8.0 * cos(float(seed) * 1.3 + k))
		kit.cone(Transform3D.IDENTITY, p + Vector3(cos(a) * 0.10, 0.18, sin(a) * 0.10),
			0.045, 0.36 + 0.06 * sin(seed + k), "grass_dark" if k != 1 else "grass_light",
			"static", tilt, 4)


func _flower_cluster(kit: TownKit, p: Vector3, seed: int) -> void:
	var mats := ["flower_rose", "flower_yellow", "flower_cream", "flower_blue"]
	for k in 3:
		var a := TAU * float(k) / 3.0 + seed * 1.7
		var off := Vector3(cos(a) * 0.22, 0, sin(a) * 0.22)
		kit.cyl(Transform3D.IDENTITY, p + off + Vector3(0, 0.17, 0), 0.018, 0.014, 0.34, "grass_dark", "soft", Vector3.ZERO, 3)
		kit.ico(Transform3D.IDENTITY, p + off + Vector3(0, 0.35, 0), 0.075 + 0.02 * sin(seed + k),
			mats[(seed + k) % 4], "soft", 0.2)


func _lamps(kit: TownKit) -> void:
	for p in [Vector3(5.6, 0, 5.6), Vector3(-5.8, 0, 5.2), Vector3(5.4, 0, -4.9), Vector3(-5.2, 0, -5.4)]:
		_lamp(kit, p)
	_lamp(kit, Vector3(-13.3, 0, 13.6))


func _lamp_path(kit: TownKit, p: Vector3) -> void:
	_lamp(kit, p)


func _lamp(kit: TownKit, p: Vector3) -> void:
	kit.cyl(Transform3D.IDENTITY, p + Vector3(0, 0.14, 0), 0.25, 0.20, 0.28, "stone_dark", "static", Vector3.ZERO, 8)
	kit.cyl(Transform3D.IDENTITY, p + Vector3(0, 1.75, 0), 0.075, 0.055, 3.1, "wood_dark", "static", Vector3.ZERO, 7)
	kit.box(Transform3D.IDENTITY, p + Vector3(0, 3.36, 0), Vector3(0.44, 0.06, 0.44), "wood_dark", "static")
	kit.box(Transform3D.IDENTITY, p + Vector3(0, 3.38, 0), Vector3(0.28, 0.34, 0.28), "lamp_glow", "emissive")
	kit.box(Transform3D.IDENTITY, p + Vector3(0, 3.58, 0), Vector3(0.34, 0.05, 0.34), "wood_dark", "static")
	kit.cone(Transform3D.IDENTITY, p + Vector3(0, 3.75, 0), 0.30, 0.30, "roof_slate", "static", Vector3(0, PI * 0.25, 0), 4)
	kit.ico(Transform3D.IDENTITY, p + Vector3(0, 3.94, 0), 0.06, "gold", "soft", 0.1)


func _benches(kit: TownKit) -> void:
	var defs := [
		[Vector3(4.0, 0, 3.2), 0.0], [Vector3(-4.2, 0, 2.8), 0.0], [Vector3(2.0, 0, -4.4), 0.0],
	]
	for d in defs:
		var p: Vector3 = d[0]
		var aim := Vector3(0, 0, 0.6) - p
		var yaw := atan2(aim.x, aim.z) + PI
		var xf := Transform3D(Basis(Vector3.UP, yaw), p)
		kit.box(xf, Vector3(0, 0.55, 0), Vector3(1.7, 0.10, 0.52), "wood", "static")
		kit.box(xf, Vector3(0, 0.92, -0.22), Vector3(1.7, 0.48, 0.08), "wood", "static")
		for sx in [-0.7, 0.7]:
			kit.box(xf, Vector3(sx, 0.28, 0.18), Vector3(0.09, 0.55, 0.09), "wood_dark", "static")
			kit.box(xf, Vector3(sx, 0.28, -0.18), Vector3(0.09, 0.55, 0.09), "wood_dark", "static")
			kit.box(xf, Vector3(sx, 0.70, -0.22), Vector3(0.09, 0.5, 0.09), "wood_dark", "static")


func _market(kit: TownKit) -> void:
	var p := Vector3(-6.7, 0, 7.3)
	var aim := Vector3(0, 0, 0.6) - p
	var xf := Transform3D(Basis(Vector3.UP, atan2(aim.x, aim.z)), p)
	# 四根柱子 + 条纹顶棚
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			kit.box(xf, Vector3(sx * 1.35, 1.3, sz * 0.95), Vector3(0.10, 2.6, 0.10), "wood", "static")
	for i in 5:
		kit.box(xf, Vector3((float(i) - 2.0) * 0.62, 2.62, 0.0), Vector3(0.62, 0.05, 2.3),
			"flag_cream" if i % 2 else "flag_teal", "cloth", Vector3(0, 0, 0))
	# 柜台 + 木箱 + 水果
	kit.box(xf, Vector3(0, 0.62, 0.35), Vector3(2.7, 0.68, 0.75), "wood_light", "static")
	kit.box(xf, Vector3(0, 0.99, 0.35), Vector3(2.9, 0.10, 0.9), "wood", "static")
	for i in 2:
		kit.box(xf, Vector3(-0.7 + i * 1.4, 0.30, 1.05), Vector3(0.52, 0.5, 0.5), "wood_dark", "static")
		for k in 3:
			kit.ico(xf, Vector3(-0.7 + i * 1.4 + (k - 1) * 0.12, 0.62, 1.05),
				0.09, ["flower_yellow", "flag_orange", "flower_rose"][(i + k) % 3], "soft", 0.25)
	# 木桶
	kit.cyl(xf, Vector3(1.6, 0.42, -0.4), 0.32, 0.36, 0.72, "wood_light", "static", Vector3.ZERO, 10)
	kit.torus(xf, Vector3(1.6, 0.42, -0.4), 0.30, 0.38, "wood_dark", "static", Vector3.ZERO, 10, 4)


func _bridge(kit: TownKit) -> void:
	var p := Vector3(-10.6, 0, 12.0)
	var tangent := Vector3(0.66, 0, -0.75)
	var yaw := atan2(tangent.x, tangent.z)
	var xf := Transform3D(Basis(Vector3.UP, yaw), p)
	# 桥面 + 两端台阶
	kit.box(xf, Vector3(0, 0.36, 0), Vector3(2.4, 0.18, 4.0), "stone", "static")
	for side in [-1.0, 1.0]:
		for i in 3:
			kit.box(xf, Vector3(0, 0.10 + i * 0.09, side * (2.15 + float(i) * 0.38)),
				Vector3(2.2 - i * 0.12, 0.12, 0.45), "stone_light", "static")
	# 低矮石栏 + 望柱
	for sx in [-1.0, 1.0]:
		kit.box(xf, Vector3(sx * 1.1, 0.55, 0), Vector3(0.22, 0.42, 4.0), "stone_light", "static")
		for sz in [-1.0, 1.0]:
			kit.box(xf, Vector3(sx * 1.1, 0.40, sz * 1.9), Vector3(0.34, 0.8, 0.34), "stone", "static")
			kit.ico(xf, Vector3(sx * 1.1, 0.84, sz * 1.9), 0.18, "stone_light", "static", 0.12, Vector3(1.0, 0.8, 1.0))
	# 桥墩
	for sz in [-1.0, 1.0]:
		kit.box(xf, Vector3(0, 0.18, sz * 1.7), Vector3(2.2, 0.36, 0.35), "stone_dark", "static")


func _bunting(kit: TownKit) -> void:
	_bunting_line(kit, Vector3(-2.45, 11.3, -6.55), Vector3(-9.2, 7.55, 4.2), 1.15)
	_bunting_line(kit, Vector3(1.6, 11.3, -6.55), Vector3(14.6, 7.45, 6.0), 1.35)
	_bunting_line(kit, Vector3(-1.2, 6.05, 16.2), Vector3(9.4, 6.25, 12.6), 0.75)


func _bunting_line(kit: TownKit, a: Vector3, b: Vector3, sag: float) -> void:
	var n := 18
	var pts: Array[Vector3] = []
	for i in n + 1:
		var t := float(i) / float(n)
		var p := a.lerp(b, t) + Vector3(0, -sag * 4.0 * t * (1.0 - t), 0)
		pts.append(p)
	var mats := ["flag_red", "flag_orange", "flag_teal", "flag_cream", "flag_blue"]
	for i in n:
		_line(kit, pts[i], pts[i + 1], 0.016)
	for i in range(1, n):
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var mid := (p0 + p1) * 0.5
		var flap := Vector3(-0.14, -0.44, 0.10) + Vector3(0, 0, 0.18 * sin(float(i) * 1.9))
		var tri := SurfaceTool.new()
		tri.begin(Mesh.PRIMITIVE_TRIANGLES)
		tri.add_vertex(p0 + Vector3(0, -0.03, 0))
		tri.add_vertex(p1 + Vector3(0, -0.03, 0))
		tri.add_vertex(mid + flap)
		tri.add_vertex(mid + flap)
		tri.add_vertex(p1 + Vector3(0, -0.03, 0))
		tri.add_vertex(p0 + Vector3(0, -0.03, 0))
		tri.generate_normals()
		kit.batch.add(tri.commit(), Transform3D.IDENTITY, mats[i % mats.size()], "cloth")


func _line(kit: TownKit, a: Vector3, b: Vector3, r: float) -> void:
	var d := b - a
	var length := d.length()
	if length < 0.001:
		return
	var axis := Vector3.UP.cross(d.normalized())
	if axis.length_squared() < 0.0001:
		axis = Vector3.RIGHT
	var basis := Basis(axis.normalized(), Vector3.UP.angle_to(d.normalized()))
	var cm := CylinderMesh.new()
	cm.bottom_radius = r
	cm.top_radius = r
	cm.height = length
	cm.radial_segments = 5
	cm.rings = 1
	kit.batch.add(cm, Transform3D(basis, (a + b) * 0.5), "ink_soft", "cloth")


func _waterwheel(host: Node3D, kit: TownKit, stream_samples: Array[Vector3]) -> void:
	# 水车支架（静态）在东岸
	var hub := Vector3(-13.55, 1.18, 6.3)
	kit.box(Transform3D.IDENTITY, Vector3(-12.15, 0.9, 5.35), Vector3(0.22, 1.8, 0.22), "wood_dark", "static")
	kit.box(Transform3D.IDENTITY, Vector3(-12.15, 0.9, 7.25), Vector3(0.22, 1.8, 0.22), "wood_dark", "static")
	kit.box(Transform3D.IDENTITY, Vector3(-12.15, 1.78, 6.3), Vector3(0.22, 0.22, 2.1), "wood_dark", "static")
	kit.box(Transform3D.IDENTITY, Vector3(-12.85, 1.18, 6.3), Vector3(1.4, 0.18, 0.18), "wood_dark", "static")
	kit.box(Transform3D.IDENTITY, Vector3(-12.6, 0.25, 6.3), Vector3(0.9, 0.5, 0.9), "stone_dark", "static")

	# 动态水车：单个合并网格，绕 X 轴转动
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		var tm := TorusMesh.new()
		tm.inner_radius = 0.92
		tm.outer_radius = 1.12
		tm.rings = 18
		tm.ring_segments = 5
		st.append_from(tm, 0, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.26 * side, 0, 0)))
	for i in 8:
		var ang := TAU * float(i) / 8.0
		var bm := BoxMesh.new()
		bm.size = Vector3(0.075, 2.05, 0.075)
		st.append_from(bm, 0, Transform3D(Basis(Vector3.RIGHT, ang), Vector3.ZERO))
		var pad := BoxMesh.new()
		pad.size = Vector3(0.52, 0.075, 0.50)
		var pos := Vector3(0, cos(ang) * 1.02, sin(ang) * 1.02)
		st.append_from(pad, 0, Transform3D(Basis(Vector3.RIGHT, ang), pos))
	var hubm := CylinderMesh.new()
	hubm.bottom_radius = 0.19
	hubm.top_radius = 0.19
	hubm.height = 0.72
	hubm.radial_segments = 8
	st.append_from(hubm, 0, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO))
	var wheel_mesh := st.commit()

	var pivot := Node3D.new()
	pivot.name = "Waterwheel"
	pivot.position = hub
	host.add_child(pivot)
	var mi := MeshInstance3D.new()
	mi.mesh = wheel_mesh
	mi.material_override = kit.mats["wood"]
	pivot.add_child(mi)
	# 轮廓
	var omi := MeshInstance3D.new()
	omi.mesh = wheel_mesh
	var omat := kit.outline_mat.duplicate() as ShaderMaterial
	omat.set_shader_parameter("width", 0.035)
	omi.material_override = omat
	omi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(omi)
	waterwheel_pivot = pivot

	# 水车轮处的水花
	for i in 4:
		kit.ico(Transform3D.IDENTITY, Vector3(-13.5 + (i - 1.5) * 0.35, 0.12 + 0.06 * i, 5.75 + 0.2 * i),
			0.16 + 0.04 * i, "flower_cream", "soft", 0.25)


func _gardens(kit: TownKit) -> void:
	var plots := [
		[Vector3(11.8, 0, 2.2), 0.0, 2.6, 1.8],
		[Vector3(-5.2, 0, 11.6), 0.0, 2.2, 1.6],
		[Vector3(13.8, 0, 10.2), 0.0, 2.0, 1.5],
	]
	for i in plots.size():
		var d: Array = plots[i]
		var p: Vector3 = d[0]
		var yaw := 0.45 * float(i)
		var xf := Transform3D(Basis(Vector3.UP, yaw), p)
		var w: float = d[2]
		var l: float = d[3]
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				kit.box(xf, Vector3(sx * w * 0.5, 0.24, sz * l * 0.5), Vector3(0.10, 0.48, 0.10), "wood", "static")
		for sz in [-1.0, 1.0]:
			kit.box(xf, Vector3(0, 0.38, sz * l * 0.5), Vector3(w, 0.08, 0.06), "wood", "static")
		for sx in [-1.0, 1.0]:
			kit.box(xf, Vector3(sx * w * 0.5, 0.38, 0), Vector3(0.06, 0.08, l), "wood", "static")
		for r in 3:
			for k in 4:
				var pos := Vector3(-w * 0.32 + float(k) * w * 0.21, 0.16, -l * 0.25 + float(r) * l * 0.24)
				kit.ico(xf, pos, 0.13 + 0.03 * sin(float(r + k)), ["leaf_3", "flag_orange", "flower_rose"][(r + k) % 3], "soft", 0.25)
		for k in 3:
			kit.ico(xf, Vector3(-w * 0.35 + float(k) * w * 0.35, 0.42, l * 0.52), 0.09, "flower_yellow", "soft", 0.2)
