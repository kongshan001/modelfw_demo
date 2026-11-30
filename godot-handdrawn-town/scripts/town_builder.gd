extends Node3D

## 纸屿钟楼 · 程序化小镇（主构建器）
## 全部几何、颜色、材质、钟面贴图均为本项目原创，无外部模型/贴图。
## 漂浮岛 + 广场喷泉 + 钟楼 + 8 栋彩色屋顶房屋 + 溪流石桥 + 树林/岩石/灯柱/集市/三角旗。
## 静态零件按材质合批；动态物在 TownLife 中。

const TOON := preload("res://shaders/toon_handdrawn.gdshader")
const OUTLINE_SHADER := preload("res://shaders/outline.gdshader")
const WATER := preload("res://shaders/water_handdrawn.gdshader")

const ISLAND_RX := 22.5
const ISLAND_RZ := 19.5
const SEGMENTS := 72
const DEG := PI / 180.0

const C_INK := Color("453a32")
const C_GRASS := Color("a7bd86")
const C_GRASS_LIGHT := Color("b7c996")
const C_GRASS_DARK := Color("88a56e")
const C_MOSS := Color("7f9a63")
const C_SOIL := Color("b98f62")
const C_CLIFF_1 := Color("8d9d6e")
const C_CLIFF_2 := Color("6f8269")
const C_CLIFF_3 := Color("576b5e")
const C_CLIFF_4 := Color("44564f")
const C_SAND := Color("dcc394")
const C_PATH := Color("e5d4ae")
const C_PATH_2 := Color("d6c29a")
const C_STONE := Color("bcb39d")
const C_STONE_LIGHT := Color("cec5ae")
const C_STONE_DARK := Color("9d937c")
const C_WOOD := Color("8a6a4b")
const C_WOOD_DARK := Color("654c36")
const C_WOOD_LIGHT := Color("a9835c")
const C_CREAM := Color("f0e0c2")
const C_CREAM_2 := Color("e9d3ae")
const C_PEACH := Color("efcdaa")
const C_SAGE_WALL := Color("cfd9b4")
const C_ROOF_RED := Color("b75e4c")
const C_ROOF_ORANGE := Color("c9874e")
const C_ROOF_ROSE := Color("b87a7a")
const C_ROOF_BLUE := Color("7a8fa2")
const C_ROOF_TEAL := Color("6c978b")
const C_ROOF_MUSTARD := Color("c79a55")
const C_ROOF_PLUM := Color("927086")
const C_ROOF_SLATE := Color("6d7f8c")
const C_GLASS := Color("a9c7c6")
const C_GLASS_WARM := Color("f0d399")
const C_GOLD := Color("d6ae5c")
const C_WATER_DEEP := Color("6ba7a1")
const C_WATER_LIGHT := Color("9fd0c3")
const C_LEAF_1 := Color("86a866")
const C_LEAF_2 := Color("6f9457")
const C_LEAF_3 := Color("a3bd7c")
const C_LEAF_AUTUMN := Color("cf8a4c")
const C_LEAF_AUTUMN_2 := Color("b96f45")

const FOUNTAIN_POS := Vector3(0.0, 0.05, 0.6)
const TOWER_POS := Vector3(-1.0, 0.0, -9.0)
const STREAM_POINTS := [
	Vector3(-20.2, 0, -10.2), Vector3(-17.6, 0, -4.0), Vector3(-15.4, 0, 2.0),
	Vector3(-13.0, 0, 8.0), Vector3(-10.2, 0, 13.0), Vector3(-6.0, 0, 16.6),
	Vector3(-1.2, 0, 18.6), Vector3(3.4, 0, 19.8),
]
const STREAM_WIDTHS := [2.1, 2.3, 2.5, 2.7, 2.6, 2.4, 2.2, 2.0]

var kit: TownKit
var life: TownLife
var outline_mat: ShaderMaterial
var clock_texture: ImageTexture
var clock_face_root: Node3D
var clock_hand_data: Array = []
var waterwheel_pivot: Node3D
var stream_samples: Array[Vector3] = []
var stream_width_samples: Array[float] = []


func _ready() -> void:
	outline_mat = ShaderMaterial.new()
	outline_mat.shader = OUTLINE_SHADER
	outline_mat.set_shader_parameter("line_color", C_INK)
	outline_mat.set_shader_parameter("width", 0.046)
	kit = TownKit.new(TOON, outline_mat)
	_build_palette()

	_build_island()
	_build_plaza()
	_build_stream()
	_build_fountain()

	var buildings := TownBuildings.new()
	buildings.build_all(self, kit, TOWER_POS, clock_hand_data)
	clock_face_root = buildings.clock_face_root

	var props := TownProps.new()
	props.build_all(self, kit, stream_samples, stream_width_samples)
	waterwheel_pivot = props.waterwheel_pivot
	var smoke_sources: Array[Vector3] = []
	smoke_sources.append_array(buildings.smoke_sources)
	smoke_sources.append_array(props.smoke_sources)

	_build_clock_faces()

	var draws := kit.batch.commit(self, kit.mats, outline_mat)
	_build_life(smoke_sources)
	print("TOWN_BUILD_OK draws=%d tris=%d" % [draws, _count_tris()])


func _build_palette() -> void:
	kit.make_mat("grass", C_GRASS, {"mottle": 0.16, "grain": 0.10, "hatch": 0.06, "hatch_scale": 1.1})
	kit.make_mat("grass_light", C_GRASS_LIGHT, {"mottle": 0.14, "grain": 0.10})
	kit.make_mat("grass_dark", C_GRASS_DARK, {"mottle": 0.16, "grain": 0.10, "hatch": 0.08})
	kit.make_mat("moss", C_MOSS, {"mottle": 0.18, "grain": 0.12, "hatch": 0.10, "hatch_scale": 1.6})
	kit.make_mat("soil", C_SOIL, {"mottle": 0.12, "grain": 0.12, "hatch": 0.12})
	kit.make_mat("cliff_1", C_CLIFF_1, {"mottle": 0.18, "grain": 0.12, "hatch": 0.12})
	kit.make_mat("cliff_2", C_CLIFF_2, {"mottle": 0.16, "grain": 0.12, "hatch": 0.10})
	kit.make_mat("cliff_3", C_CLIFF_3, {"mottle": 0.14, "grain": 0.12, "hatch": 0.08, "band_min": 0.48})
	kit.make_mat("cliff_4", C_CLIFF_4, {"mottle": 0.10, "grain": 0.10, "band_min": 0.55})
	kit.make_mat("sand", C_SAND, {"mottle": 0.10, "grain": 0.12})
	kit.make_mat("path", C_PATH, {"mottle": 0.10, "grain": 0.11, "hatch": 0.05})
	kit.make_mat("path_2", C_PATH_2, {"mottle": 0.10, "grain": 0.11})
	kit.make_mat("stone", C_STONE, {"mottle": 0.10, "grain": 0.10, "hatch": 0.08})
	kit.make_mat("stone_light", C_STONE_LIGHT, {"mottle": 0.08, "grain": 0.10})
	kit.make_mat("stone_dark", C_STONE_DARK, {"mottle": 0.10, "grain": 0.10, "hatch": 0.12})
	kit.make_mat("wood", C_WOOD, {"grain": 0.11, "hatch": 0.10})
	kit.make_mat("wood_dark", C_WOOD_DARK, {"grain": 0.10, "hatch": 0.10})
	kit.make_mat("wood_light", C_WOOD_LIGHT, {"grain": 0.10})
	kit.make_mat("wall_cream", C_CREAM, {"grain": 0.08, "hatch": 0.06, "mottle": 0.05})
	kit.make_mat("wall_cream2", C_CREAM_2, {"grain": 0.08, "hatch": 0.06, "mottle": 0.05})
	kit.make_mat("wall_peach", C_PEACH, {"grain": 0.08, "hatch": 0.06, "mottle": 0.05})
	kit.make_mat("wall_sage", C_SAGE_WALL, {"grain": 0.08, "hatch": 0.06, "mottle": 0.06})
	kit.make_mat("roof_red", C_ROOF_RED, {"grain": 0.10, "hatch": 0.10, "mottle": 0.06})
	kit.make_mat("roof_orange", C_ROOF_ORANGE, {"grain": 0.10, "hatch": 0.10, "mottle": 0.06})
	kit.make_mat("roof_rose", C_ROOF_ROSE, {"grain": 0.10, "hatch": 0.10, "mottle": 0.06})
	kit.make_mat("roof_blue", C_ROOF_BLUE, {"grain": 0.10, "hatch": 0.10, "mottle": 0.06})
	kit.make_mat("roof_teal", C_ROOF_TEAL, {"grain": 0.10, "hatch": 0.10, "mottle": 0.06})
	kit.make_mat("roof_mustard", C_ROOF_MUSTARD, {"grain": 0.10, "hatch": 0.10, "mottle": 0.06})
	kit.make_mat("roof_plum", C_ROOF_PLUM, {"grain": 0.10, "hatch": 0.10, "mottle": 0.06})
	kit.make_mat("roof_slate", C_ROOF_SLATE, {"grain": 0.10, "hatch": 0.10, "mottle": 0.05})
	kit.make_mat("glass", C_GLASS, {"grain": 0.05, "band_min": 0.62, "emission_color": Color("cfe6df"), "emission": 0.05})
	kit.make_mat("glass_warm", C_GLASS_WARM, {"grain": 0.04, "band_min": 0.7, "emission_color": C_GLASS_WARM, "emission": 0.22})
	kit.make_mat("gold", C_GOLD, {"grain": 0.06, "band_min": 0.6, "hatch": 0.05})
	kit.make_mat("leaf_1", C_LEAF_1, {"mottle": 0.14, "grain": 0.10, "sway": 0.075})
	kit.make_mat("leaf_2", C_LEAF_2, {"mottle": 0.14, "grain": 0.10, "sway": 0.075})
	kit.make_mat("leaf_3", C_LEAF_3, {"mottle": 0.14, "grain": 0.10, "sway": 0.075})
	kit.make_mat("leaf_autumn", C_LEAF_AUTUMN, {"mottle": 0.14, "grain": 0.10, "sway": 0.075})
	kit.make_mat("leaf_autumn_2", C_LEAF_AUTUMN_2, {"mottle": 0.14, "grain": 0.10, "sway": 0.075})
	kit.make_mat("flower_rose", Color("d98279"), {"grain": 0.06})
	kit.make_mat("flower_yellow", Color("e5bd62"), {"grain": 0.06})
	kit.make_mat("flower_cream", Color("f4e6c8"), {"grain": 0.06})
	kit.make_mat("flower_blue", Color("8fa9c1"), {"grain": 0.06})
	kit.make_mat("ink_soft", C_INK, {"grain": 0.04, "band_min": 0.72})
	kit.make_mat("flag_red", Color("c26652"), {"grain": 0.08})
	kit.make_mat("flag_orange", Color("d69a4e"), {"grain": 0.08})
	kit.make_mat("flag_teal", Color("76a097"), {"grain": 0.08})
	kit.make_mat("flag_cream", Color("f2e3c6"), {"grain": 0.08})
	kit.make_mat("flag_blue", Color("8499b0"), {"grain": 0.08})
	kit.make_mat("lamp_glow", Color("f6d692"), {"grain": 0.04, "band_min": 0.8, "emission_color": Color("ffd27a"), "emission": 0.55})
	kit.make_mat("smoke", Color("f3ead9"), {"grain": 0.05, "band_min": 0.75})
	kit.make_mat("smoke_ink", Color("5a4b40"), {"grain": 0.03, "band_min": 0.8})

	# 水材质（非 toon shader）
	kit.mats["water_stream"] = _water_mat(C_WATER_DEEP, C_WATER_LIGHT, Color("eaf3e7"), 0.17, 0.10, 0.0, 0.014)
	kit.mats["water_fall"] = _water_mat(Color("7fb5ac"), Color("bfe1d5"), Color("f2f7ec"), 0.24, 0.22, 0.0, 0.0)
	kit.mats["water_disc"] = _water_mat(Color("6fa9a2"), Color("a7d4c8"), Color("e8f2e6"), 0.0, 0.06, 0.16, 0.0)
	kit.mats["water_arc"] = _water_mat(Color("8fc4bb"), Color("cbe6db"), Color("f6fbf1"), 0.0, 0.34, 0.0, 0.0)


func _water_mat(deep: Color, shallow: Color, glint: Color, foam: float,
		flow: float, ripple: float, wave: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = WATER
	m.set_shader_parameter("deep_color", deep)
	m.set_shader_parameter("shallow_color", shallow)
	m.set_shader_parameter("glint_color", glint)
	m.set_shader_parameter("foam_edge", foam)
	m.set_shader_parameter("flow_speed", flow)
	m.set_shader_parameter("ripple_amount", ripple)
	m.set_shader_parameter("wave_amp", wave)
	return m


# ------------------------------------------------------------------ island
func _island_radius(theta: float) -> float:
	return 1.0 + 0.030 * sin(theta * 3.0 + 0.8) + 0.018 * sin(theta * 7.0 + 2.1) \
		+ 0.012 * sin(theta * 13.0 + 4.4) + 0.007 * sin(theta * 23.0 + 1.2)


func _island_point(theta: float, rf: float, y: float, jitter: float = 0.0) -> Vector3:
	var rr := _island_radius(theta) * rf
	var x := cos(theta) * ISLAND_RX * rr
	var z := sin(theta) * ISLAND_RZ * rr
	if jitter > 0.0:
		x += sin(theta * 11.0 + y * 1.7) * jitter
		z += cos(theta * 9.0 + y * 1.3) * jitter
	return Vector3(x, y, z)


func _build_island() -> void:
	# 顶面：中心平地 + 边缘微翘的草皮
	var ring_fracs := [0.0, 0.36, 0.64, 0.84, 0.94, 1.0]
	var ring_ys := [0.0, 0.0, 0.01, 0.03, 0.10, -0.06]
	var rings: Array = []
	for ri in ring_fracs.size():
		var row: Array[Vector3] = []
		if ri == 0:
			row.append(Vector3(0, ring_ys[0], 0))
		else:
			for i in SEGMENTS:
				var th := TAU * float(i) / float(SEGMENTS)
				var edge_noise := 0.0
				if ri >= 4:
					edge_noise = 0.035 * sin(th * 5.0 + 0.3) + 0.02 * sin(th * 17.0) if ri == 4 else 0.0
				row.append(_island_point(th, ring_fracs[ri], ring_ys[ri] + edge_noise, 0.10 if ri == 4 else 0.0))
		rings.append(row)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri in rings.size() - 1:
		var inner: Array = rings[ri]
		var outer: Array = rings[ri + 1]
		if ri == 0:
			for i in SEGMENTS:
				var j := (i + 1) % SEGMENTS
				_tri(st, inner[0], outer[j], outer[i])
		else:
			for i in SEGMENTS:
				var j := (i + 1) % SEGMENTS
				_tri(st, inner[i], outer[j], outer[i])
				_tri(st, inner[i], inner[j], outer[j])
	st.index()
	st.generate_normals()
	kit.batch.add(st.commit(), Transform3D.IDENTITY, "grass", "static")

	# 悬崖分四层，颜色由浅到深；每层 72 段低模折面
	var bands := [
		{"y0": -0.06, "y1": -0.7, "rf0": 1.0, "rf1": 1.008, "mat": "soil"},
		{"y0": -0.7, "y1": -2.7, "rf0": 1.008, "rf1": 0.985, "mat": "moss"},
		{"y0": -2.7, "y1": -4.9, "rf0": 0.985, "rf1": 0.915, "mat": "cliff_2"},
		{"y0": -4.9, "y1": -6.7, "rf0": 0.915, "rf1": 0.78, "mat": "cliff_3"},
		{"y0": -6.7, "y1": -8.1, "rf0": 0.78, "rf1": 0.52, "mat": "cliff_4"},
	]
	for bi in bands.size():
		var b: Dictionary = bands[bi]
		var st2 := SurfaceTool.new()
		st2.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in SEGMENTS:
			var j := (i + 1) % SEGMENTS
			var th0 := TAU * float(i) / float(SEGMENTS)
			var th1 := TAU * float(j) / float(SEGMENTS)
			var p0 := _island_point(th0, b["rf0"], b["y0"], 0.0 if bi == 0 else 0.22)
			var p0n := _island_point(th1, b["rf0"], b["y0"], 0.0 if bi == 0 else 0.22)
			var p1 := _island_point(th0, b["rf1"], b["y1"], 0.0)
			var p1n := _island_point(th1, b["rf1"], b["y1"], 0.0)
			_tri(st2, p0, p0n, p1)
			_tri(st2, p0n, p1n, p1)
		st2.deindex()
		st2.generate_normals()
		kit.batch.add(st2.commit(), Transform3D.IDENTITY, b["mat"], "static")

	# 底部封口
	var st3 := SurfaceTool.new()
	st3.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bottom := Vector3(0, -9.0, 0)
	for i in SEGMENTS:
		var j := (i + 1) % SEGMENTS
		var th0 := TAU * float(i) / float(SEGMENTS)
		var th1 := TAU * float(j) / float(SEGMENTS)
		var p0 := _island_point(th0, 0.52, -8.1, 0.0)
		var p1 := _island_point(th1, 0.52, -8.1, 0.0)
		_tri(st3, p0, p1, bottom)
	st3.deindex()
	st3.generate_normals()
	kit.batch.add(st3.commit(), Transform3D.IDENTITY, "cliff_4", "static")

	# 岛边草丘（只做剪影，不改变镇上地面），给树和草一个起伏的落脚。
	var mounds := [
		[Vector3(-18.6, -0.25, -11.5), 4.6, 0.85],
		[Vector3(-20.0, -0.25, 3.0), 3.4, 0.55],
		[Vector3(-15.6, -0.25, 15.4), 3.8, 0.7],
		[Vector3(3.0, -0.25, 18.2), 3.2, 0.55],
		[Vector3(16.6, -0.25, 12.0), 3.6, 0.65],
		[Vector3(19.6, -0.25, -3.6), 3.8, 0.6],
		[Vector3(9.0, -0.25, -16.4), 3.4, 0.55],
		[Vector3(-8.0, -0.25, -16.6), 3.2, 0.5],
	]
	for m in mounds:
		kit.ico(Transform3D.IDENTITY, m[0], m[1], "grass_dark", "static", 0.10, Vector3(1.0, m[2] / m[1], 0.78), 0.0)

	# 岛底悬挂的碎岩
	var floaters := [
		[Vector3(-9.5, -9.6, 4.0), 1.7], [Vector3(7.8, -10.4, -5.0), 1.3],
		[Vector3(2.0, -11.2, 9.0), 0.9], [Vector3(12.0, -9.0, 8.5), 0.7],
		[Vector3(-14.0, -10.0, -4.0), 1.1],
	]
	for f in floaters:
		kit.ico(Transform3D.IDENTITY, f[0], f[1], "cliff_2", "static", 0.22, Vector3(1.2, 0.7, 1.0), 0.4)

	# 崖壁突出岩块：给漂浮岛侧面增加折面与阴影
	for i in 9:
		var th := TAU * float(i) / 9.0 + 0.31
		var p := _island_point(th, 1.035, -1.35 - 0.55 * absf(sin(i * 1.7)), 0.0)
		var r := 0.7 + 0.55 * absf(cos(i * 1.3))
		kit.ico(Transform3D.IDENTITY, p + Vector3(0, 0, 0), r, "cliff_2" if i % 3 else "moss",
			"static", 0.22, Vector3(1.35, 0.75, 1.0), i * 1.3)
	for i in 7:
		var th := TAU * float(i) / 7.0 + 1.1
		var p := _island_point(th, 0.975, -4.3, 0.0)
		kit.ico(Transform3D.IDENTITY, p, 0.65 + 0.35 * absf(sin(i)), "cliff_3", "static",
			0.22, Vector3(1.2, 0.8, 1.0), i * 2.1)
	# 岛缘垂草
	for i in 22:
		var th := TAU * float(i) / 22.0 + 0.17
		if absf(sin(th * 3.0 + 1.0)) < 0.2:
			continue
		var p := _island_point(th, 1.0, -0.12, 0.0)
		var h := 0.7 + 0.9 * absf(sin(th * 7.0))
		kit.cone(Transform3D.IDENTITY, p + Vector3(0, -h * 0.5, 0), 0.12, h, "grass_dark", "static", Vector3(PI, 0, 0), 5)


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)


# ------------------------------------------------------------------ ground
func _build_plaza() -> void:
	_add_solo(kit.disc_mesh(6.4, 0.07, 48), Vector3(0, 0.02, 0.3), "path", 0.03)
	# 广场边缘石带
	for i in 38:
		var th := TAU * float(i) / 38.0
		var p := Vector3(cos(th) * 6.5, 0.075, sin(th) * 6.5 + 0.3)
		kit.box(Transform3D.IDENTITY, p, Vector3(0.95, 0.08, 0.55), "stone_dark", "static", Vector3(0, -th, 0))
	# 喷泉外一圈铺石
	for i in 20:
		var th := TAU * float(i) / 20.0 + 0.08
		var p := Vector3(cos(th) * 4.55, 0.055, sin(th) * 4.55 + 0.6)
		kit.box(Transform3D.IDENTITY, p, Vector3(0.52, 0.04, 0.36), "path_2", "static", Vector3(0, -th + 0.1, 0))

	# 通往每栋房子的石板路
	var house_doors := [
		[Vector3(-9.2, 0, 4.2), 4.7], [Vector3(-7.6, 0, -6.8), 4.8],
		[Vector3(6.8, 0, -12.0), 4.4], [Vector3(14.2, 0, -4.2), 4.9],
		[Vector3(14.6, 0, 6.0), 4.8], [Vector3(9.4, 0, 12.6), 4.5],
		[Vector3(-1.2, 0, 16.2), 4.4],
	]
	for entry in house_doors:
		var hp: Vector3 = entry[0]
		var d: float = entry[1]
		var dir := (Vector3(0, 0, 0.6) - hp)
		dir.y = 0
		dir = dir.normalized()
		var start := Vector3(0, 0, 0.6) + dir * 6.4
		var end := hp - dir * (d + 1.5)
		if start.distance_to(end) < 1.0:
			continue
		var mid := (start + end) * 0.5 + Vector3(-dir.z, 0, dir.x) * 0.55
		_stone_path([start, mid, end], 0.0, 1.0)

	# 广场到桥 / 桥到西岸小屋
	_stone_path([Vector3(-4.6, 0, 5.4), Vector3(-7.6, 0, 9.4), Vector3(-9.4, 0, 11.2)], 0.0, 1.0)
	_stone_path([Vector3(-11.9, 0, 13.2), Vector3(-13.8, 0, 11.4), Vector3(-15.8, 0, 10.2)], 0.0, 1.0)
	# 钟楼门前
	kit.box(Transform3D.IDENTITY, Vector3(-1.0, 0.08, -5.9), Vector3(2.2, 0.1, 1.2), "path_2", "static")


func _stone_path(points: Array, y: float, width_scale: float) -> void:
	var samples := _sample_curve(points, 7)
	var total := 0.0
	for i in samples.size() - 1:
		total += samples[i].distance_to(samples[i + 1])
	var step := 0.92
	var dist := 0.0
	var side := 0.0
	var idx := 0
	while dist < total:
		var t := dist / maxf(total, 0.001)
		var p := _sample_curve_at(samples, t)
		var p2 := _sample_curve_at(samples, minf(t + 0.02, 1.0))
		var dir := (p2 - p)
		if dir.length_squared() < 0.0001:
			dir = Vector3.FORWARD
		var yaw := atan2(-dir.z, dir.x) + PI * 0.5
		var lateral := Vector3(-dir.z, 0, dir.x).normalized() * side
		var w := (0.54 + 0.14 * absf(sin(idx * 2.3))) * width_scale
		var l := (0.44 + 0.12 * absf(cos(idx * 1.7))) * width_scale
		kit.box(Transform3D.IDENTITY, Vector3(p.x, 0.055, p.z) + lateral,
			Vector3(w, 0.05, l), "path" if idx % 3 else "path_2", "static",
			Vector3(0, yaw + 0.22 * sin(idx * 3.1), 0))
		dist += step
		idx += 1
		side = 0.16 * sin(idx * 1.9)


func _sample_curve(points: Array, per_seg: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if points.size() < 2:
		for p in points:
			out.append(p)
		return out
	for i in points.size() - 1:
		var p0: Vector3 = points[maxi(i - 1, 0)]
		var p1: Vector3 = points[i]
		var p2: Vector3 = points[i + 1]
		var p3: Vector3 = points[mini(i + 2, points.size() - 1)]
		for s in per_seg:
			var t := float(s) / float(per_seg)
			out.append(_catmull(p0, p1, p2, p3, t))
	out.append(points[points.size() - 1])
	return out


func _catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


func _sample_curve_at(samples: Array[Vector3], t: float) -> Vector3:
	if samples.size() < 2:
		return samples[0] if samples.size() > 0 else Vector3.ZERO
	var f := clampf(t, 0.0, 1.0) * float(samples.size() - 1)
	var i := int(f)
	var a := samples[i]
	var b := samples[mini(i + 1, samples.size() - 1)]
	return a.lerp(b, f - float(i))


# ------------------------------------------------------------------ stream
func _build_stream() -> void:
	var pts: Array[Vector3] = []
	for p in STREAM_POINTS:
		pts.append(p)
	stream_samples = _sample_curve(pts, 10)
	var widths: Array[float] = []
	for i in stream_samples.size():
		var t := float(i) / float(stream_samples.size() - 1) * float(STREAM_WIDTHS.size() - 1)
		var a := int(floor(t))
		var b := mini(a + 1, STREAM_WIDTHS.size() - 1)
		widths.append(lerpf(STREAM_WIDTHS[a], STREAM_WIDTHS[b], t - float(a)))
	stream_width_samples = widths

	var sand_w: Array[float] = []
	var bed_w: Array[float] = []
	var water_pts: Array[Vector3] = []
	var sand_pts: Array[Vector3] = []
	var bed_pts: Array[Vector3] = []
	for i in stream_samples.size():
		sand_w.append(widths[i] + 1.15)
		bed_w.append(widths[i] + 0.3)
		sand_pts.append(Vector3(stream_samples[i].x, 0.045, stream_samples[i].z))
		bed_pts.append(Vector3(stream_samples[i].x, 0.052, stream_samples[i].z))
		water_pts.append(Vector3(stream_samples[i].x, 0.072, stream_samples[i].z))
	kit.ribbon(sand_pts, sand_w, "sand", "static")
	kit.ribbon(bed_pts, bed_w, "soil", "static")
	kit.ribbon(water_pts, widths, "water_stream", "water")

	# 溪流末端的瀑布：从岛缘落到纸面空白里
	var fall_pts: Array[Vector3] = [
		Vector3(2.4, 0.075, 18.9), Vector3(3.1, 0.075, 19.4), Vector3(3.7, 0.02, 19.9),
		Vector3(4.2, -1.4, 20.15), Vector3(4.6, -3.8, 20.3), Vector3(4.9, -6.4, 20.35),
		Vector3(5.05, -8.1, 20.35),
	]
	var fall_w: Array[float] = [1.9, 2.3, 2.2, 1.7, 1.25, 0.9, 0.65]
	kit.ribbon(fall_pts, fall_w, "water_fall", "water")
	kit.box(Transform3D.IDENTITY, Vector3(3.4, 0.075, 19.5), Vector3(2.6, 0.12, 0.8), "stone_light", "static")
	for i in 4:
		kit.ico(Transform3D.IDENTITY, Vector3(2.8 + i * 0.5, 0.10, 19.35 + i * 0.12),
			0.24 + i * 0.04, "flower_cream", "soft", 0.3, Vector3(1.0, 0.5, 1.0), 0.0)
	for i in 5:
		kit.ico(Transform3D.IDENTITY, Vector3(4.5 + (i - 2) * 0.32, -8.25 + (i % 2) * 0.1, 20.4 + (i - 2) * 0.18),
			0.30 + 0.07 * (i % 3), "flower_cream", "soft", 0.35, Vector3(1.0, 0.7, 1.0), 0.0)

	# 溪里的踏脚石与岸边碎石
	var step_z := [5.4, 8.6, 11.0]
	for i in step_z.size():
		var z: float = step_z[i]
		var x := -15.4 + (z - 2.0) * 0.38
		for k in 3:
			kit.cyl(Transform3D.IDENTITY, Vector3(x + (k - 1) * 0.72, 0.10, z + (k % 2) * 0.22),
				0.30, 0.27, 0.12, "stone_light", "static", Vector3.ZERO, 7)
	for i in 16:
		var idx := int(lerpf(4.0, float(stream_samples.size() - 3), float(i) / 15.0))
		var p := stream_samples[idx]
		var side := 1.0 if i % 2 == 0 else -1.0
		var half := widths[idx] * 0.5 + 0.55
		var tangent := (stream_samples[mini(idx + 1, stream_samples.size() - 1)] - stream_samples[maxi(idx - 1, 0)])
		tangent.y = 0
		var perp := Vector3(-tangent.z, 0, tangent.x).normalized() * side
		kit.ico(Transform3D.IDENTITY, p + perp * half + Vector3(0, 0.10, 0),
			0.16 + 0.16 * absf(sin(i * 2.1)), "stone" if i % 3 else "moss", "static",
			0.25, Vector3(1.2, 0.65, 1.0), i * 0.7)


# ------------------------------------------------------------------ fountain
func _build_fountain() -> void:
	var f := FOUNTAIN_POS
	_add_solo(kit.disc_mesh(2.35, 0.48, 28), f + Vector3(0, 0.29, 0), "stone", 0.04)
	_add_solo(kit.disc_mesh(0.44, 0.95, 12), f + Vector3(0, 0.98, 0), "stone_light", 0.035)
	_add_solo(kit.disc_mesh(0.78, 0.20, 16), f + Vector3(0, 1.50, 0), "stone", 0.035)
	kit.torus(Transform3D.IDENTITY, f + Vector3(0, 0.62, 0), 1.98, 2.20, "stone_light", "static", Vector3.ZERO, 24, 7)
	kit.cyl(Transform3D.IDENTITY, f + Vector3(0, 0.55, 0), 2.0, 2.0, 0.05, "water_disc", "water", Vector3.ZERO, 24)
	kit.cyl(Transform3D.IDENTITY, f + Vector3(0, 1.62, 0), 0.62, 0.62, 0.04, "water_disc", "water", Vector3.ZERO, 16)
	kit.cone(Transform3D.IDENTITY, f + Vector3(0, 1.78, 0), 0.16, 0.34, "gold", "static", Vector3.ZERO, 8)
	# 六道细水弧
	for i in 6:
		var a := TAU * float(i) / 6.0
		var pts: Array[Vector3] = []
		var w: Array[float] = []
		for s in 8:
			var t := float(s) / 7.0
			var rad := 0.15 + 1.35 * t
			pts.append(f + Vector3(cos(a) * rad, 1.78 + 0.45 * sin(t * PI) - 1.22 * t * t, sin(a) * rad))
			w.append(0.075 * (1.0 - t * 0.55))
		kit.ribbon(pts, w, "water_arc", "water")
	# 喷泉水花用 TownLife 的粒子；静态泡沫环
	for i in 10:
		var a := TAU * float(i) / 10.0 + 0.2
		kit.ico(Transform3D.IDENTITY, f + Vector3(cos(a) * 1.86, 0.56, sin(a) * 1.86),
			0.10, "flower_cream", "soft", 0.3, Vector3(1.4, 0.5, 1.0), 0.0)


# ------------------------------------------------------------------ solo
func _add_solo(mesh: Mesh, center: Vector3, mat_key: String, outline_width: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = kit.mats[mat_key]
	mi.position = center
	add_child(mi)
	var omi := MeshInstance3D.new()
	omi.name = "outline_solo_" + mat_key
	omi.mesh = mesh
	var omat := outline_mat.duplicate() as ShaderMaterial
	omat.set_shader_parameter("width", outline_width)
	omi.material_override = omat
	omi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	omi.position = center
	add_child(omi)


# ------------------------------------------------------------------ clock
func _build_clock_faces() -> void:
	clock_texture = _make_clock_texture()
	var face_mat := StandardMaterial3D.new()
	face_mat.albedo_texture = clock_texture
	face_mat.albedo_color = Color(1, 1, 1, 1)
	face_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	face_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	face_mat.alpha_scissor_threshold = 0.5
	face_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ink_mat := StandardMaterial3D.new()
	ink_mat.albedo_color = Color("3c2f28")
	ink_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	if clock_face_root == null:
		clock_face_root = Node3D.new()
		clock_face_root.name = "ClockFaces"
		add_child(clock_face_root)

	var face_defs := [
		[Vector3(0, 12.3, 2.34), 0.0], [Vector3(0, 12.3, -2.34), PI],
		[Vector3(2.34, 12.3, 0), PI * 0.5], [Vector3(-2.34, 12.3, 0), -PI * 0.5],
	]
	for fd in face_defs:
		var anchor := Node3D.new()
		anchor.position = TOWER_POS + Vector3(0, 0, 0) + fd[0]
		anchor.rotation = Vector3(0, fd[1], 0)
		clock_face_root.add_child(anchor)

		var quad := QuadMesh.new()
		quad.size = Vector2(2.0, 2.0)
		var face := MeshInstance3D.new()
		face.mesh = quad
		face.material_override = face_mat
		face.position = Vector3(0, 0, 0.03)
		anchor.add_child(face)

		# 木质表框
		for side in 4:
			var off := Vector3(0, 0, 0.06)
			var size := Vector3(2.42, 0.13, 0.14)
			var pos := Vector3.ZERO
			if side == 0: pos = Vector3(0, 1.16, 0)
			elif side == 1: pos = Vector3(0, -1.16, 0)
			elif side == 2: pos = Vector3(1.16, 0, 0)
			else: pos = Vector3(-1.16, 0, 0)
			if side >= 2:
				size = Vector3(0.13, 2.42, 0.14)
			var bm := BoxMesh.new()
			bm.size = size
			var mi := MeshInstance3D.new()
			mi.mesh = bm
			mi.material_override = kit.mats["wood_dark"]
			mi.position = off + pos
			anchor.add_child(mi)

		var minute_pivot := Node3D.new()
		minute_pivot.position = Vector3(0, 0, 0.09)
		anchor.add_child(minute_pivot)
		var hour_pivot := Node3D.new()
		hour_pivot.position = Vector3(0, 0, 0.10)
		anchor.add_child(hour_pivot)
		_make_hand(minute_pivot, 0.66, 0.052, ink_mat)
		_make_hand(hour_pivot, 0.44, 0.075, ink_mat)
		clock_hand_data.append({"pivot": minute_pivot, "speed": TAU / 120.0, "base": TAU * (10.0 / 60.0)})
		clock_hand_data.append({"pivot": hour_pivot, "speed": TAU / 1440.0, "base": TAU * ((10.0 + 10.0 / 60.0) / 12.0)})


func _make_hand(pivot: Node3D, length: float, width: float, mat: Material) -> void:
	var bm := BoxMesh.new()
	bm.size = Vector3(width, length, 0.035)
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = Vector3(0, length * 0.5 - 0.04, 0)
	pivot.add_child(mi)
	var cap := CylinderMesh.new()
	cap.bottom_radius = width * 0.85
	cap.top_radius = width * 0.85
	cap.height = 0.045
	cap.radial_segments = 8
	var cm := MeshInstance3D.new()
	cm.mesh = cap
	cm.material_override = mat
	cm.rotation = Vector3(PI * 0.5, 0, 0)
	cm.position = Vector3(0, 0, 0.01)
	pivot.add_child(cm)


func _make_clock_texture() -> ImageTexture:
	var s := 256
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(s * 0.5, s * 0.5)
	var face_col := Color("f4e7ca")
	var gold := Color("c9a052")
	var ink := Color("4a3a2e")
	for y in s:
		for x in s:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := p.distance_to(c)
			var ang := atan2(p.y - c.y, p.x - c.x)
			var jit := 1.0 + 0.006 * sin(ang * 11.0 + 0.7) + 0.004 * sin(ang * 23.0 + 2.0)
			var r_face := s * 0.405 * jit
			var r_ring := s * 0.442 * jit
			var r_out := s * 0.462 * jit
			var col := Color(0, 0, 0, 0)
			if d <= r_face:
				col = face_col
				# 纸纹
				var n := float((x * 928371 + y * 239017) % 97) / 97.0
				col = col.lightened(0.03 * (n - 0.5))
				# 12 个刻度 + 4 个主刻度
				var tick := false
				for k in 12:
					var a := TAU * float(k) / 12.0 - PI * 0.5
					var da := absf(wrapf(ang - a, -PI, PI))
					if da < (0.026 if k % 3 == 0 else 0.017) and d > r_face * (0.70 if k % 3 == 0 else 0.76) and d < r_face * 0.90:
						tick = true
				if tick:
					col = ink
				if d < s * 0.018:
					col = ink
			elif d <= r_ring:
				col = gold
			elif d <= r_out:
				col = gold.darkened(0.18)
			elif d <= r_out + 1.6:
				col = ink
			if d <= r_face - 1.6 and d > r_face - 3.4:
				col = ink
			var alpha := 0.0
			if d <= r_out + 1.6:
				alpha = 1.0
			elif d <= r_out + 3.2:
				alpha = 1.0 - (d - r_out - 1.6) / 1.6
			if alpha > 0.0:
				img.set_pixel(x, y, Color(col.r, col.g, col.b, alpha))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _count_tris() -> int:
	var n := 0
	for child in get_children():
		if child is MeshInstance3D and child.mesh:
			var m: Mesh = child.mesh
			for s in m.get_surface_count():
				var arrays := m.surface_get_arrays(s)
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				n += verts.size() / 3
	return n


func _build_life(smoke_sources: Array[Vector3]) -> void:
	life = TownLife.new()
	life.name = "Life"
	add_child(life)
	life.setup(kit, self, clock_hand_data, smoke_sources, FOUNTAIN_POS, waterwheel_pivot)


func set_outline_width(w: float) -> void:
	if outline_mat:
		outline_mat.set_shader_parameter("width", w)
	for child in get_children():
		if child is MeshInstance3D and String(child.name).begins_with("outline_"):
			var m := child.material_override as ShaderMaterial
			if m:
				var ww := w * (0.68 if String(child.name).contains("foliage") else 1.0)
				m.set_shader_parameter("width", ww)


func get_tower_top() -> Vector3:
	return TOWER_POS + Vector3(0, 20.5, 0)
