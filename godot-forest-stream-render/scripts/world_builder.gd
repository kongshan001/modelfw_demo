extends Node3D
## 溪湾场景构建：程序化地形、溪水/河床/焦散、木桥、树/草/石/蘑菇、倒木、火堆底座、
## 林间投影辅助面。全部几何与材质原创、运行时生成；不加载外部模型。
## 坐标约定：溪流沿 -Z→+Z 蜿蜒，水面 y=WATER_Y，木桥在 z≈3.4 横跨。

const MeshLib = preload("res://scripts/mesh_lib.gd")

const WATER_Y := -0.42
const TERRAIN_SIZE := 84.0
const TERRAIN_CELLS := 100
const PATH_POINTS := [
	Vector2(-18.0, 15.5), Vector2(-12.0, 11.0), Vector2(-7.0, 7.6),
	Vector2(-3.2, 5.0), Vector2(-1.8, 3.9), Vector2(0.6, 3.4),
	Vector2(6.0, 3.4), Vector2(10.8, 2.2), Vector2(17.5, -1.8),
]

var ground: MeshInstance3D
var water: MeshInstance3D
var caustics: MeshInstance3D
var bridge: MeshInstance3D
var shadow_canopy: MeshInstance3D
var grass_multimesh: MultiMeshInstance3D
var log_node: MeshInstance3D
var fire_position: Vector3
var bridge_center: Vector3
var water_material: ShaderMaterial
var caustics_material: ShaderMaterial
var ground_material: ShaderMaterial
var bark_material: ShaderMaterial
var foliage_material: ShaderMaterial
var overhead_material: ShaderMaterial
var foreground_material: ShaderMaterial
var grass_material: ShaderMaterial
var surface_material: ShaderMaterial
var bush_material: ShaderMaterial
var rock_material: ShaderMaterial
var wood_material: ShaderMaterial
var mushroom_material: ShaderMaterial
var tree_count := 0
var rock_count := 0
var mushroom_count := 0
var bush_count := 0
var grass_count := 0
var clay_active := false

var _rng := RandomNumberGenerator.new()


static func lin(hex: String) -> Color:
	# 风格化低模直接使用作者色（sRGB 数值），避免顶点色/灯光双重线性化后过暗。
	# 带 source_color 的 shader uniform 仍由 Godot 自动做 sRGB→linear。
	return Color(hex)


static func stream_center(z: float) -> float:
	return 2.4 * sin(z * 0.13) + 1.1 * sin(z * 0.047 + 1.3)


static func path_distance(p: Vector2) -> float:
	var best := 9999.0
	for i in range(PATH_POINTS.size() - 1):
		var a: Vector2 = PATH_POINTS[i]
		var b: Vector2 = PATH_POINTS[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(0.0001, ab.length_squared()), 0.0, 1.0)
		var d := p.distance_to(a + ab * t)
		best = minf(best, d)
	return best


static func height_at(x: float, z: float) -> float:
	var c := stream_center(z)
	var d := absf(x - c)
	var bank := smoothstep(1.4, 5.0, d)
	var h := -1.18 + 2.62 * bank
	h += smoothstep(6.0, 20.0, d) * 2.2
	var rough := sin(x * 0.31 + z * 0.17) * 0.22 \
		+ sin(x * 0.11 - z * 0.27 + 2.1) * 0.36 \
		+ sin(x * 0.63 + z * 0.41) * 0.10
	h += rough * smoothstep(2.0, 5.5, d)
	var r := Vector2(x, z).length()
	h += smoothstep(23.0, 40.0, r) * (3.2 + 1.8 * sin(x * 0.10) * cos(z * 0.09))
	# 火堆空地压平
	var camp := Vector2(x + 5.2, z - 4.8).length()
	var camp_w := 1.0 - smoothstep(2.2, 4.6, camp)
	h = lerpf(h, 0.66, camp_w * 0.9)
	# 河槽底部压平，保证水面下河床连续
	var channel := 1.0 - smoothstep(0.8, 2.4, d)
	h = lerpf(h, -1.16 + 0.04 * sin(z * 0.7), channel)
	return h


static func _hash01(x: float, z: float) -> float:
	var v := sin(x * 12.9898 + z * 78.233) * 43758.5453
	return v - floor(v)


static func ground_color(x: float, z: float, normal_y: float) -> Color:
	var c := stream_center(z)
	var d := absf(x - c)
	var path := path_distance(Vector2(x, z))
	var h := height_at(x, z)
	var n1 := _hash01(x * 0.7, z * 0.7)
	var n2 := sin(x * 0.21 + z * 0.33) * 0.5 + 0.5
	var grass_a := lin("#426b24").lerp(lin("#6d9235"), n2 * 0.8 + n1 * 0.2)
	var grass_b := lin("#2f5220").lerp(lin("#527a2b"), n1)
	var sand := lin("#bd9d66").lerp(lin("#a48455"), n2)
	var path_col := lin("#c6a56d").lerp(lin("#ac8752"), n1)
	var pebble := lin("#727b6c").lerp(lin("#53645f"), n1)
	var rock := lin("#687376").lerp(lin("#48565a"), n2)
	var base := grass_a.lerp(grass_b, n1 * 0.55)
	if d < 2.45:
		base = sand.lerp(pebble, 0.35 + 0.35 * n1)
	elif path < 1.25:
		base = path_col.lerp(sand, n1 * 0.3)
	if h < WATER_Y + 0.16:
		base = base.lerp(pebble.darkened(0.18), 0.7)
	if normal_y < 0.74:
		base = base.lerp(rock, clampf((0.74 - normal_y) * 3.0, 0.0, 0.8))
	if h > 3.6:
		base = base.lerp(lin("#3f5a2e"), smoothstep(3.6, 7.5, h) * 0.55)
	var k := 0.90 + 0.18 * _hash01(x + 3.1, z - 7.7)
	return Color(base.r * k, base.g * k, base.b * k, 1.0)


func setup() -> void:
	_rng.seed = 20261130
	_make_materials()
	_build_ground()
	_build_stream()
	_build_bridge()
	_build_trees()
	_build_rocks()
	_build_grass()
	_build_bushes()
	_build_groundcover()
	_build_mushrooms()
	_build_log()
	_build_campfire_base()
	_build_overhead_canopy()
	_build_shadow_canopy()
	_build_sparse_dapple()
	fire_position = Vector3(-5.2, height_at(-5.2, 4.8), 4.8)
	bridge_center = Vector3(2.0, 1.2, 3.4)
	print("WORLD built trees=%d rocks=%d grass=%d bushes=%d mushrooms=%d" % [
		tree_count, rock_count, grass_count, bush_count, mushroom_count
	])


func _make_materials() -> void:
	ground_material = _shader_mat("res://shaders/surface.gdshader", {"surface_mode": 1, "detail_strength": 0.16})
	rock_material = _shader_mat("res://shaders/surface.gdshader", {"surface_mode": 2, "detail_strength": 0.20})
	wood_material = _shader_mat("res://shaders/surface.gdshader", {"surface_mode": 3, "detail_strength": 0.22})
	mushroom_material = _shader_mat("res://shaders/surface.gdshader", {"surface_mode": 4, "detail_strength": 0.10})
	surface_material = _shader_mat("res://shaders/surface.gdshader", {"surface_mode": 0, "detail_strength": 0.12})
	bush_material = _shader_mat("res://shaders/surface.gdshader", {"surface_mode": 0, "detail_strength": 0.10})
	bark_material = _shader_mat("res://shaders/bark.gdshader", {"ridge_strength": 0.24})
	foliage_material = _shader_mat("res://shaders/foliage.gdshader", {
		"sway_amount": 0.11, "wind_speed": 1.0,
		"backlight_color": lin("#ffd07a"), "backlight_amount": 0.26,
		"tint": Vector3(1.0, 1.0, 1.0),
	})
	overhead_material = _shader_mat("res://shaders/foliage.gdshader", {
		"sway_amount": 0.08, "wind_speed": 0.9,
		"backlight_color": lin("#ffcf86"), "backlight_amount": 0.50,
		"tint": Vector3(0.30, 0.35, 0.26),
	})
	foreground_material = _shader_mat("res://shaders/foliage.gdshader", {
		"sway_amount": 0.10, "wind_speed": 0.95,
		"backlight_color": lin("#ffd08a"), "backlight_amount": 0.34,
		"tint": Vector3(0.56, 0.62, 0.50),
	})
	grass_material = _shader_mat("res://shaders/grass.gdshader", {
		"base_color": lin("#2c4919"), "tip_color": lin("#728f38"),
		"sway_amount": 0.18, "wind_speed": 1.0,
	})
	water_material = _shader_mat("res://shaders/water.gdshader", {})
	caustics_material = _shader_mat("res://shaders/caustics.gdshader", {"strength": 0.42})
	for mat in [ground_material, rock_material, wood_material, mushroom_material, surface_material,
			bush_material, bark_material, foliage_material, grass_material, water_material, caustics_material]:
		if mat.shader == null:
			printerr("MISSING SHADER on material ", mat)


func _shader_mat(path: String, params: Dictionary) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load(path)
	for key in params:
		mat.set_shader_parameter(key, params[key])
	return mat


# ---------------------------------------------------------------- 地形

func _build_ground() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := TERRAIN_SIZE / float(TERRAIN_CELLS)
	var origin := -TERRAIN_SIZE * 0.5
	for i in TERRAIN_CELLS:
		for j in TERRAIN_CELLS:
			var x0 := origin + i * step
			var z0 := origin + j * step
			var x1 := x0 + step
			var z1 := z0 + step
			var a := Vector3(x0, height_at(x0, z0), z0)
			var b := Vector3(x1, height_at(x1, z0), z0)
			var c := Vector3(x1, height_at(x1, z1), z1)
			var d := Vector3(x0, height_at(x0, z1), z1)
			# 三角 1: a-c-b；三角 2: a-d-c（法线朝上）
			var n1 := (c - a).cross(b - a).normalized()
			var col1 := ground_color((a.x + c.x + b.x) / 3.0, (a.z + c.z + b.z) / 3.0, n1.y)
			MeshLib.add_tri(st, a, c, b, col1)
			var n2 := (d - a).cross(c - a).normalized()
			var col2 := ground_color((a.x + d.x + c.x) / 3.0, (a.z + d.z + c.z) / 3.0, n2.y)
			MeshLib.add_tri(st, a, d, c, col2)
	ground = MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = MeshLib.commit(st, ground_material)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)


# ---------------------------------------------------------------- 水面 / 河床 / 焦散

func _build_stream() -> void:
	water = _build_ribbon("Water", WATER_Y, 3.15, -32.0, 32.0, 0.5, water_material, false)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.material_override = null
	var bed := _build_ribbon("RiverBed", -1.02, 2.72, -32.0, 32.0, 0.7, surface_material, true)
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	caustics = _build_ribbon("Caustics", -0.99, 2.55, -32.0, 32.0, 0.7, caustics_material, false)
	caustics.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_ribbon(node_name: String, y: float, halfwidth: float, z0: float, z1: float,
		dz: float, mat: Material, colorized: bool) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := z0
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	var first := true
	var white := Color(1, 1, 1, 1)
	while z <= z1 + 0.001:
		var center := stream_center(z)
		var l := Vector3(center - halfwidth, y, z)
		var r := Vector3(center + halfwidth, y, z)
		if not first:
			var v0 := (z - dz - z0) / 4.0
			var v1 := (z - z0) / 4.0
			var col := white
			if colorized:
				var n := _hash01(l.x * 2.3, z * 1.7)
				col = lin("#4f5a4a").lerp(lin("#7b755e"), n)
			MeshLib.add_quad(st, prev_l, l, r, prev_r, col,
				Vector2(0, v0), Vector2(0, v1), Vector2(1, v1), Vector2(1, v0))
		prev_l = l
		prev_r = r
		first = false
		z += dz
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = MeshLib.commit(st, mat)
	add_child(node)
	return node


# ---------------------------------------------------------------- 木桥

func _build_bridge() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood_a := lin("#b07a48")
	var wood_b := lin("#c9945c")
	var wood_c := lin("#8a5b36")
	var zc := 3.4
	var x0 := -2.4
	var x1 := 6.4
	var planks := 14
	for i in planks:
		var t := (float(i) + 0.5) / float(planks)
		var x := lerpf(x0, x1, t)
		var y := 0.94 + sin(PI * t) * 0.40
		var slope := (PI / (x1 - x0)) * cos(PI * t) * 0.40
		var ang := atan(slope)
		var basis := Basis(Vector3.BACK, ang)
		var col := wood_a.lerp(wood_b, _hash01(x * 3.1, 1.7)).darkened(_hash01(x, 2.0) * 0.10)
		MeshLib.add_box(st, Transform3D(basis, Vector3(x, y, zc)), Vector3(0.56, 0.10, 1.80), col, _rng, 0.04)
		# 两侧横梁
		for side in [-1.0, 1.0]:
			MeshLib.add_box(st, Transform3D(basis, Vector3(x, y - 0.15, zc + side * 0.78)),
				Vector3(0.58, 0.16, 0.16), wood_c, _rng, 0.04)
			# 栏杆横杆
			MeshLib.add_box(st, Transform3D(basis, Vector3(x, y + 0.82, zc + side * 0.86)),
				Vector3(0.62, 0.09, 0.09), wood_b, _rng, 0.04)
	# 桥墩/立柱
	for px_value in [x0 + 0.18, x1 - 0.18]:
		var px: float = px_value
		var t := (px - x0) / (x1 - x0)
		var py := 0.94 + sin(PI * t) * 0.40
		for side_value in [-1.0, 1.0]:
			var side: float = side_value
			MeshLib.add_box(st, Transform3D(Basis.IDENTITY, Vector3(px, py + 0.42, zc + side * 0.86)),
				Vector3(0.16, 0.95, 0.16), wood_c, _rng, 0.04)
			MeshLib.add_box(st, Transform3D(Basis.IDENTITY, Vector3(px, py + 0.02, zc + side * 0.86)),
				Vector3(0.24, 0.22, 0.24), wood_a, _rng, 0.04)
	# 桥下斜撑（视觉细节）
	for px_value in [x0 + 1.5, x1 - 1.5]:
		var px: float = px_value
		var t := (px - x0) / (x1 - x0)
		var py := 0.94 + sin(PI * t) * 0.40
		MeshLib.add_cylinder(st, Vector3(px, py - 0.22, zc), Vector3(px, WATER_Y - 0.55, zc),
			0.10, 0.13, 6, wood_c, _rng, true, 0.05)
	bridge = MeshInstance3D.new()
	bridge.name = "Bridge"
	bridge.mesh = MeshLib.commit(st, wood_material)
	bridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(bridge)


# ---------------------------------------------------------------- 树

func _build_trees() -> void:
	var specs := [
		{"x": -7.8, "z": 0.5, "s": 1.30, "kind": "green"},
		{"x": 7.2, "z": -4.5, "s": 1.16, "kind": "amber"},
		{"x": -3.6, "z": -11.0, "s": 1.02, "kind": "green"},
		{"x": 5.2, "z": -13.5, "s": 1.12, "kind": "olive"},
		{"x": -13.0, "z": 9.4, "s": 1.28, "kind": "green"},
		{"x": -11.2, "z": -3.5, "s": 1.00, "kind": "amber"},
		{"x": 11.0, "z": -0.5, "s": 1.04, "kind": "green"},
		{"x": 0.6, "z": -22.0, "s": 1.18, "kind": "green"},
		{"x": -14.0, "z": -17.0, "s": 1.08, "kind": "olive"},
		{"x": 15.0, "z": -16.0, "s": 1.10, "kind": "green"},
		{"x": -17.0, "z": 2.0, "s": 1.04, "kind": "green"},
		{"x": 8.0, "z": -27.0, "s": 1.22, "kind": "green"},
		{"x": -6.0, "z": -28.0, "s": 1.16, "kind": "olive"},
		{"x": 16.0, "z": -26.0, "s": 1.10, "kind": "green"},
		{"x": 1.5, "z": -8.5, "s": 1.24, "kind": "green"},
		{"x": -20.0, "z": -31.0, "s": 1.30, "kind": "green"},
		{"x": -10.0, "z": -35.0, "s": 1.40, "kind": "olive"},
		{"x": 0.0, "z": -32.0, "s": 1.26, "kind": "green"},
		{"x": 11.0, "z": -34.0, "s": 1.36, "kind": "green"},
		{"x": 22.0, "z": -30.0, "s": 1.24, "kind": "olive"},
	]
	var trunk_st := SurfaceTool.new()
	trunk_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for spec in specs:
		var x: float = spec["x"]
		var z: float = spec["z"]
		var s: float = spec["s"]
		var y := height_at(x, z)
		var base := Vector3(x, y, z)
		_add_tree_trunk(trunk_st, base, s)
		var canopy := _make_canopy(Vector3.ZERO, s, String(spec["kind"]))
		if z > 6.0:
			canopy.surface_set_material(0, foreground_material)
		var node := MeshInstance3D.new()
		node.name = "Canopy_%d" % tree_count
		node.mesh = canopy
		node.position = base
		# 近景框景树不投影，避免长阴影压暗桥面与水面
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		node.rotation.y = _rng.randf() * TAU
		add_child(node)
		tree_count += 1
	var trunks := MeshInstance3D.new()
	trunks.name = "Trunks"
	trunks.mesh = MeshLib.commit(trunk_st, bark_material)
	trunks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(trunks)


func _add_tree_trunk(st: SurfaceTool, base: Vector3, s: float) -> void:
	var bark_a := lin("#7b4c2e")
	var bark_b := lin("#a26838")
	var bend := Vector3(_rng.randf_range(-0.5, 0.5) * s, 0, _rng.randf_range(-0.5, 0.5) * s)
	var p0 := base
	var p1 := base + Vector3(bend.x * 0.4, 2.2 * s, bend.z * 0.4)
	var p2 := base + Vector3(bend.x, 4.5 * s, bend.z)
	MeshLib.add_cylinder(st, p0, p1, 0.44 * s, 0.32 * s, 7, bark_a, _rng, false, 0.07)
	MeshLib.add_cylinder(st, p1, p2, 0.32 * s, 0.16 * s, 6, bark_a.lerp(bark_b, 0.4), _rng, true, 0.07)
	# 根部隆起
	for i in 4:
		var a := TAU * float(i) / 4.0 + _rng.randf_range(-0.3, 0.3)
		var tip := base + Vector3(cos(a) * 0.85 * s, -0.10, sin(a) * 0.85 * s)
		MeshLib.add_cylinder(st, base + Vector3(0, 0.45 * s, 0), tip, 0.20 * s, 0.05 * s, 5,
			bark_b.darkened(0.10), _rng, true, 0.05)
	# 主枝
	for i in 4:
		var t := _rng.randf_range(0.42, 0.86)
		var p := p1.lerp(p2, t)
		var a := _rng.randf() * TAU
		var len := _rng.randf_range(1.1, 1.9) * s
		var tip := p + Vector3(cos(a) * len, _rng.randf_range(0.55, 1.1) * s, sin(a) * len)
		MeshLib.add_cylinder(st, p, tip, 0.16 * s, 0.05 * s, 5, bark_b, _rng, false, 0.06)
	# 几处断枝/疤节
	for i in 2:
		var t := _rng.randf_range(0.3, 0.7)
		var p := p0.lerp(p1, t)
		MeshLib.add_cylinder(st, p, p + Vector3(_rng.randf_range(-0.3, 0.3), 0.15, _rng.randf_range(-0.3, 0.3)),
			0.12 * s, 0.02 * s, 4, bark_a.darkened(0.2), _rng, true, 0.04)


func _make_canopy(base: Vector3, s: float, kind: String) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var palettes := {
		"green": [lin("#315d23"), lin("#4f7a2e"), lin("#7a9b3c")],
		"olive": [lin("#3e5c26"), lin("#67822f"), lin("#8f9a3c")],
		"amber": [lin("#a45f23"), lin("#c9832f"), lin("#8c4a26"), lin("#5c732c")],
	}
	var pal: Array = palettes.get(kind, palettes["green"])
	var blobs := 7
	var top_y := _rng.randf_range(4.1, 4.5) * s
	for i in blobs:
		var a := _rng.randf() * TAU
		var rad := _rng.randf_range(0.1, 2.0) * s if i > 0 else 0.0
		var center := base + Vector3(cos(a) * rad, top_y + _rng.randf_range(0.0, 2.0) * s + (0.8 * s if i == 0 else 0.0),
			sin(a) * rad)
		var r := _rng.randf_range(1.05, 1.75) * s
		if i == 0:
			r = 2.0 * s
		var col_a: Color = pal[i % pal.size()]
		var col_b: Color = pal[(i + 1) % pal.size()]
		MeshLib.add_icosphere(st, center, r, _rng.randf_range(0.66, 0.86), _rng.randf() * 20.0,
			col_a, col_b, _rng, 1, 0.18)
	# 少量底部叶片束，丰富轮廓
	for i in 3:
		var a2 := _rng.randf() * TAU
		var center2 := base + Vector3(cos(a2) * 2.3 * s, _rng.randf_range(3.2, 4.4) * s, sin(a2) * 2.3 * s)
		MeshLib.add_icosphere(st, center2, _rng.randf_range(0.55, 0.9) * s, 0.7, _rng.randf() * 13.0,
			pal[0], pal[2], _rng, 1, 0.2)
	return MeshLib.commit(st, foliage_material)


# ---------------------------------------------------------------- 石头

func _build_rocks() -> void:
	var variants: Array[Mesh] = []
	for v in 3:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var col_a := lin("#77827f").lerp(lin("#5f6d70"), float(v) * 0.3)
		var col_b := lin("#a0a79a").lerp(lin("#7d8a88"), float(v) * 0.2)
		MeshLib.add_icosphere(st, Vector3.ZERO, 1.0, 0.62, 7.0 + v * 4.0,
			col_a, col_b, _rng, 1, 0.34)
		variants.append(MeshLib.commit(st, rock_material))
	# 每个变体一个 MultiMesh，控制 draw calls
	var placements: Array = []
	for i in 24:
		var z := _rng.randf_range(-24.0, 24.0)
		var c := stream_center(z)
		var in_stream := i < 11
		var x := c + _rng.randf_range(-4.2, 4.2) if in_stream else c + _rng.randf_range(2.6, 6.2) * (1.0 if i % 2 == 0 else -1.0)
		var sc := _rng.randf_range(0.32, 1.25)
		if i == 0 or i == 1:
			sc = _rng.randf_range(1.0, 1.45)
		var y := WATER_Y - sc * 0.32 if in_stream else height_at(x, z) + sc * 0.18
		placements.append({"x": x, "y": y, "z": z, "s": sc, "rot": _rng.randf() * TAU, "v": i % 3})
	# 桥边两块大石头
	placements.append({"x": -1.0, "y": WATER_Y - 0.15, "z": 5.2, "s": 1.3, "rot": 0.7, "v": 0})
	placements.append({"x": 5.4, "y": WATER_Y - 0.2, "z": 1.6, "s": 1.1, "rot": 2.0, "v": 1})
	for v in 3:
		var list: Array = []
		for p in placements:
			if int(p["v"]) == v:
				list.append(p)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = variants[v]
		mm.instance_count = list.size()
		for i in list.size():
			var p: Dictionary = list[i]
			var sc: float = p["s"]
			var basis := Basis(Vector3.UP, float(p["rot"])) * Basis(Vector3.RIGHT, _rng.randf_range(-0.15, 0.15))
			basis = basis.scaled(Vector3(sc, sc * _rng.randf_range(0.8, 1.15), sc))
			mm.set_instance_transform(i, Transform3D(basis, Vector3(p["x"], p["y"], p["z"])))
			mm.set_instance_color(i, Color(0.88 + _rng.randf() * 0.22, 0.90 + _rng.randf() * 0.18, 0.88 + _rng.randf() * 0.22))
			rock_count += 1
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Rocks_%d" % v
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mmi)


# ---------------------------------------------------------------- 草

func _build_grass() -> void:
	var tuft := MeshLib.make_grass_tuft(_rng)
	tuft.surface_set_material(0, grass_material)
	var target := 2200
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var attempts := 0
	while transforms.size() < target and attempts < target * 5:
		attempts += 1
		var x := _rng.randf_range(-30.0, 30.0)
		var z := _rng.randf_range(-30.0, 30.0)
		var c := stream_center(z)
		var d := absf(x - c)
		if d < 3.15:
			continue
		if path_distance(Vector2(x, z)) < 1.35:
			continue
		if Vector2(x + 5.2, z - 4.8).length() < 2.3:
			continue
		if x > -3.0 and x < 7.0 and z > 2.0 and z < 4.8:
			continue
		var h := height_at(x, z)
		if h > 5.2:
			continue
		var slope := absf(height_at(x + 0.4, z) - height_at(x - 0.4, z)) \
			+ absf(height_at(x, z + 0.4) - height_at(x, z - 0.4))
		if slope > 0.9:
			continue
		var reed := d < 4.3 and _rng.randf() < 0.30
		var s := _rng.randf_range(0.8, 1.5)
		if reed:
			s = _rng.randf_range(1.25, 2.1)
		var sy := s * _rng.randf_range(0.8, 1.2)
		var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, sy, s))
		transforms.append(Transform3D(basis, Vector3(x, h - 0.02, z)))
		var tint := Color(0.78, 0.96, 0.58).lerp(Color(1.05, 1.05, 0.72), _rng.randf())
		if reed:
			tint = Color(1.02, 0.98, 0.62)
		colors.append(tint)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = tuft
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_color(i, colors[i])
	grass_count = transforms.size()
	grass_multimesh = MultiMeshInstance3D.new()
	grass_multimesh.name = "Grass"
	grass_multimesh.multimesh = mm
	grass_multimesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grass_multimesh.extra_cull_margin = 2.0
	add_child(grass_multimesh)


# ---------------------------------------------------------------- 灌木 / 蘑菇 / 倒木

func _build_bushes() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 18:
		var x := _rng.randf_range(-20.0, 20.0)
		var z := _rng.randf_range(-22.0, 22.0)
		var c := stream_center(z)
		if absf(x - c) < 3.4:
			continue
		if path_distance(Vector2(x, z)) < 1.5:
			continue
		if Vector2(x + 5.2, z - 4.8).length() < 3.2:
			continue
		var h := height_at(x, z)
		for b in 3:
			var center := Vector3(x + _rng.randf_range(-0.5, 0.5), h + 0.25 + b * 0.18, z + _rng.randf_range(-0.5, 0.5))
			var r := _rng.randf_range(0.45, 0.85)
			MeshLib.add_icosphere(st, center, r, 0.7, _rng.randf() * 17.0,
				lin("#3f6128"), lin("#6f8836"), _rng, 1, 0.2)
		bush_count += 1
	var node := MeshInstance3D.new()
	node.name = "Bushes"
	node.mesh = MeshLib.commit(st, bush_material)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(node)


func _build_groundcover() -> void:
	# 低矮叶簇：补足草叶之间的裸地，形成更茂密的林下地表（单 draw call）。
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var placed := 0
	var attempts := 0
	while placed < 130 and attempts < 1200:
		attempts += 1
		var x := _rng.randf_range(-26.0, 26.0)
		var z := _rng.randf_range(-26.0, 26.0)
		var c := stream_center(z)
		if absf(x - c) < 3.35:
			continue
		if path_distance(Vector2(x, z)) < 1.2:
			continue
		if Vector2(x + 5.2, z - 4.8).length() < 3.0:
			continue
		var h := height_at(x, z)
		if h > 4.6:
			continue
		for b in 2:
			var center := Vector3(x + _rng.randf_range(-0.35, 0.35), h + 0.07 + b * 0.05,
				z + _rng.randf_range(-0.35, 0.35))
			MeshLib.add_icosphere(st, center, _rng.randf_range(0.14, 0.32), 0.58,
				_rng.randf() * 19.0, lin("#3f6b2b"), lin("#6e8f39"), _rng, 0, 0.24)
		placed += 1
	var node := MeshInstance3D.new()
	node.name = "Groundcover"
	node.mesh = MeshLib.commit(st, bush_material)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _build_mushrooms() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spots := [
		Vector3(-8.9, 0.0, 8.3), Vector3(-7.4, 0.0, 9.1), Vector3(-10.2, 0.0, 7.2),
		Vector3(-4.2, 0.0, 5.9), Vector3(-6.1, 0.0, 3.6), Vector3(-3.6, 0.0, 7.2),
		Vector3(1.2, 0.0, 6.2), Vector3(7.8, 0.0, 5.4), Vector3(8.6, 0.0, 4.7),
		Vector3(-1.6, 0.0, 1.6), Vector3(5.2, 0.0, 0.2), Vector3(9.0, 0.0, -2.0),
		Vector3(-9.6, 0.0, 5.0), Vector3(-6.8, 0.0, 0.8), Vector3(3.2, 0.0, 7.0),
	]
	for p in spots:
		var x: float = p.x
		var z: float = p.z
		var y := height_at(x, z)
		var cap := lin("#c25a37").lerp(lin("#d9773f"), _rng.randf())
		if _rng.randf() < 0.3:
			cap = lin("#d9a03f")
		MeshLib.add_mushroom(st, Vector3(x, y, z), _rng.randf_range(0.8, 1.35), _rng, cap)
		mushroom_count += 1
	var node := MeshInstance3D.new()
	node.name = "Mushrooms"
	node.mesh = MeshLib.commit(st, mushroom_material)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _build_log() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := -9.2
	var z := 8.6
	var y := height_at(x, z)
	var p0 := Vector3(x - 3.1, y + 0.52, z - 0.6)
	var p1 := Vector3(x + 3.1, y + 0.58, z + 0.6)
	var wood_a := lin("#744426")
	var wood_b := lin("#93603a")
	MeshLib.add_cylinder(st, p0, p1, 0.55, 0.48, 9, wood_a, _rng, true, 0.08)
	# 端面年轮
	MeshLib.add_disc(st, p1 + Vector3(0.012, 0, 0.002), (p1 - p0).normalized(), 0.40, 9, lin("#b98d5c"), _rng, 0.03)
	MeshLib.add_disc(st, p1 + Vector3(0.02, 0, 0.003), (p1 - p0).normalized(), 0.24, 9, lin("#8d6539"), _rng, 0.02)
	# 苔藓块
	var dir := (p1 - p0).normalized()
	for i in 6:
		var t := _rng.randf_range(0.15, 0.9)
		var p := p0.lerp(p1, t)
		var a := _rng.randf() * TAU
		var side := Vector3(cos(a), 0.55 + _rng.randf() * 0.4, sin(a)).normalized()
		MeshLib.add_icosphere(st, p + side * 0.42 + Vector3(0, 0.22, 0), _rng.randf_range(0.12, 0.25), 0.35,
			_rng.randf() * 10.0, lin("#5c7a35"), lin("#88a149"), _rng, 1, 0.22)
	log_node = MeshInstance3D.new()
	log_node.name = "FallenLog"
	log_node.mesh = MeshLib.commit(st, wood_material)
	log_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(log_node)


func _build_campfire_base() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Vector3(-5.2, height_at(-5.2, 4.8), 4.8)
	# 灰烬盘
	MeshLib.add_disc(st, c + Vector3(0, 0.02, 0), Vector3.UP, 0.72, 10, lin("#4a4036"), _rng, 0.05)
	# 石圈
	for i in 9:
		var a := TAU * float(i) / 9.0 + 0.2
		var pos := c + Vector3(cos(a) * 0.95, 0.12, sin(a) * 0.95)
		MeshLib.add_icosphere(st, pos, _rng.randf_range(0.16, 0.24), 0.55, 4.0 + i,
			lin("#747f7b"), lin("#9aa197"), _rng, 1, 0.28)
	# 柴火
	for i in 4:
		var a := TAU * float(i) / 4.0 + 0.4
		var p0 := c + Vector3(cos(a) * 0.55, 0.10, sin(a) * 0.55)
		var p1 := c + Vector3(cos(a + 2.3) * 0.15, 0.55, sin(a + 2.3) * 0.15)
		MeshLib.add_cylinder(st, p0, p1, 0.10, 0.06, 5, lin("#5e3c24"), _rng, true, 0.06)
	var node := MeshInstance3D.new()
	node.name = "CampfireBase"
	node.mesh = MeshLib.commit(st, surface_material)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(node)


# ---------------------------------------------------------------- 林间斑驳投影辅助




func _build_sparse_dapple() -> void:
	# 只投影、不渲染的稀疏小树冠：位于桥上游，让影子落在桥面/空地，形成叶隙光斑。
	var specs := [
		Vector3(-2.2, 6.1, 9.0), Vector3(1.2, 6.4, 9.8), Vector3(4.8, 6.0, 9.2),
	]
	for i in specs.size():
		var pos: Vector3 = specs[i]
		var canopy := _make_canopy(Vector3.ZERO, 0.46, "green")
		var node := MeshInstance3D.new()
		node.name = "SparseDappleCaster_%d" % i
		node.mesh = canopy
		node.position = pos
		node.rotation.y = _rng.randf() * TAU
		node.layers = 2
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(node)


func _build_overhead_canopy() -> void:
	# 画面上缘的框景树冠（树干在画外），模拟参考里近景枝叶与光斑。
	var specs := [
		{"x": -10.5, "y": 6.4, "z": 12.8, "s": 0.90, "kind": "green", "shadow": true},
		{"x": 12.0, "y": 6.5, "z": 11.8, "s": 0.85, "kind": "olive", "shadow": true},
		{"x": 0.0, "y": 7.4, "z": 15.5, "s": 0.70, "kind": "green", "shadow": false},
	]
	for i in specs.size():
		var spec: Dictionary = specs[i]
		var canopy := _make_canopy(Vector3.ZERO, spec["s"], String(spec["kind"]))
		canopy.surface_set_material(0, overhead_material)
		var node := MeshInstance3D.new()
		node.name = "OverheadCanopy_%d" % i
		node.mesh = canopy
		node.position = Vector3(spec["x"], spec["y"], spec["z"])
		node.rotation.y = _rng.randf() * TAU
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if spec["shadow"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


func _build_shadow_canopy() -> void:
	# 相机不可见、只投影的“叶隙”圆盘；补强桥面与空地的斑驳光。
	# 注意：投影面必须双面，否则背向光源的圆盘会被阴影 pass 剔除。
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 太阳从左前上方来，投影向 +X/-Z；把叶隙放在桥的上游 z≈9-10，影子才落在桥面/空地。
	var bridge_centers := [Vector2(0.0, 10.0), Vector2(-4.0, 9.0), Vector2(5.0, 10.0)]
	for ci in bridge_centers.size():
		var center: Vector2 = bridge_centers[ci]
		for i in 13:
			var a := _rng.randf() * TAU
			var r := sqrt(_rng.randf()) * 4.5
			var pos := Vector3(center.x + cos(a) * r, 8.4 + ci * 0.5, center.y + sin(a) * r)
			var radius := _rng.randf_range(0.24, 0.72)
			MeshLib.add_disc(st, pos, Vector3.UP, radius, 6, Color.WHITE, _rng, 0.0)
	var centers := [Vector2(0.6, 3.0), Vector2(-5.0, 6.0), Vector2(6.0, 0.0)]
	for ci in centers.size():
		var center: Vector2 = centers[ci]
		for i in 11:
			var a := _rng.randf() * TAU
			var r := sqrt(_rng.randf()) * 5.2
			var pos := Vector3(center.x + cos(a) * r, 11.5 + ci * 0.8, center.y + sin(a) * r)
			var radius := _rng.randf_range(0.32, 0.95)
			MeshLib.add_disc(st, pos, Vector3.UP, radius, 6, Color.WHITE, _rng, 0.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	shadow_canopy = MeshInstance3D.new()
	shadow_canopy.name = "ShadowCanopy"
	shadow_canopy.mesh = MeshLib.commit(st, mat)
	shadow_canopy.layers = 2
	shadow_canopy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(shadow_canopy)
# ---------------------------------------------------------------- 纯模型覆盖

func set_clay(active: bool, clay: Material) -> void:
	if clay_active == active:
		return
	clay_active = active
	_apply_clay_recursive(self, clay, active)


func _apply_clay_recursive(node: Node, clay: Material, active: bool) -> void:
	if node is MeshInstance3D or node is MultiMeshInstance3D:
		var geo := node as GeometryInstance3D
		if active:
			if geo.material_override != null:
				geo.set_meta("clay_orig", geo.material_override)
			geo.material_override = clay
		else:
			if geo.has_meta("clay_orig"):
				geo.material_override = geo.get_meta("clay_orig")
				geo.remove_meta("clay_orig")
			else:
				geo.material_override = null
	for child in node.get_children():
		_apply_clay_recursive(child, clay, active)
