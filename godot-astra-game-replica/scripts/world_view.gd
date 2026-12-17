extends Node3D
# 《星火暖屿》世界视图（全程序化 low-poly，无贴图/无外部模型）：
#   地形（顶点色低模面片）/ 环岛海水 shader / 圆冠树·椰树·岩石·草丛·花·蘑菇 / 栈桥 /
#   篝火（细柴窝 + 石圈柴堆 + 火苗/火星/烟/被吹散的火星）/ 81 件木屋 + 幽灵预览 + 烟囱烟 /
#   鱼群 / 浮漂 / 鱼线 / 交互标记。
# 全部 unshaded（GL Compatibility + Intel HD 6000 无直射光 → 借鉴 GT-R17：自算明暗写进色值/顶点色）。

const GameSim = preload("res://scripts/game_sim.gd")

# ── 调色板（参考帧取色后原创微调）───────────────────────────────
const C_GRASS_A := Color("88cb44")
const C_GRASS_B := Color("68b037")
const C_GRASS_D := Color("4c8c2f")
const C_SAND := Color("efcd88")
const C_SAND_D := Color("dcb26a")
const C_WET := Color("c79a5d")
const C_UNDER := Color("b59f70")
const C_PATH := Color("ecc682")
const C_TRUNK := Color("96592f")
const C_TRUNK_D := Color("6d4022")
const C_LEAF_A := Color("7bc747")
const C_LEAF_B := Color("58a337")
const C_LEAF_D := Color("3d8231")
const C_PALM_LEAF := Color("41a55d")
const C_PALM_LEAF_D := Color("2f8649")
const C_COCONUT := Color("7a4a28")
const C_ROCK := Color("9ba2a8")
const C_ROCK_D := Color("7c838a")
const C_STONE := Color("b6bcc0")
const C_WOOD := Color("c98d4f")
const C_WOOD_L := Color("dba86c")
const C_WOOD_D := Color("87582f")
const C_CREAM := Color("f2e4c6")
const C_STRAW := Color("deb662")
const C_STRAW_D := Color("b88a40")
const C_WALL := Color("ecdbb8")
const C_BRICK := Color("b65a3e")
const C_GLASS := Color("c4e8ee")
const C_FISH := Color("f37a3c")
const C_FISH_W := Color("f7efe0")
const C_MARKER := Color("ffe066")
const C_FLAME_O := Color("ff8a2a")
const C_FLAME_M := Color("ffb23c")
const C_FLAME_C := Color("ffe27a")
const C_ROOFS: Array[Color] = [Color("e0863c"), Color("2f93b8"), Color("4fa65b"), Color("e07a8f")]
const C_FLOAT_R := Color("e5573f")
const C_FLOAT_W := Color("f5f1e6")
const C_PLOT := Color("cfa062")
const C_SAIL := Color("f3ead6")

const CF_POS := GameSim.CAMPFIRE_POS
const FIRE_RING_OFFSET := Vector2(1.5, -0.3)
const TINDER_LOCAL := Vector3(0.0, 0.0, 0.0)
const RING_LOCAL := Vector3(1.5, 0.0, -0.3)
const FLOAT_BASE := Vector3(1.0, 0.0, 15.0)
const FISH_CENTER := Vector2(1.0, 15.0)

var sim: RefCounted
var cam: Camera3D
var character: Node3D

var _mats: Dictionary = {}
var _vc_mat: StandardMaterial3D
var _radial: GradientTexture2D
var _streak: GradientTexture2D
var _t: float = 0.0

# 节点引用
var water_mat: ShaderMaterial
var campfire_root: Node3D
var tinder_flame_root: Node3D
var tinder_out: MeshInstance3D
var tinder_in: MeshInstance3D
var tinder_glow: MeshInstance3D
var spark_mi: MeshInstance3D
var big_fire_root: Node3D
var fire_outer: MeshInstance3D
var fire_mid: MeshInstance3D
var fire_core: MeshInstance3D
var fire_side_l: MeshInstance3D
var fire_side_r: MeshInstance3D
var glow_big: MeshInstance3D
var pool_big: MeshInstance3D
var embers_big: CPUParticles3D
var smoke_big: CPUParticles3D
var burst_sparks: CPUParticles3D
var wind_streaks: Array = []

var house_root: Node3D
var house_pieces: Array = []
var roof_pieces: Array = []
var roof_mat: StandardMaterial3D
var house_ghost: MeshInstance3D
var _ghost_mat: StandardMaterial3D
var chimney_root: Node3D
var chimney_smoke: CPUParticles3D
var window_glow: MeshInstance3D

var markers: Dictionary = {}
var marker_base: Dictionary = {}
var fish_root: Node3D
var fish_list: Array = []
var float_node: Node3D
var float_pos: Vector3 = FLOAT_BASE
var line_mi: MeshInstance3D
var line_im: ImmediateMesh
var line_mat: StandardMaterial3D
var scatter_dirty: bool = false


func build(sim_ref: RefCounted) -> void:
	sim = sim_ref
	_vc_mat = StandardMaterial3D.new()
	_vc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_vc_mat.vertex_color_use_as_albedo = true
	_vc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_radial = _make_radial_tex()
	_streak = _make_streak_tex()
	_build_water()
	_build_terrain()
	_build_flora()
	_build_campfire()
	_build_house()
	_build_fishing()
	_build_markers()
	_build_far_scenery()


# ── 基础工具 ──────────────────────────────────────────────────────
func mat(c: Color) -> StandardMaterial3D:
	var key: String = c.to_html(true)
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	_mats[key] = m
	return m


func tf(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, sc: Vector3 = Vector3.ONE) -> Transform3D:
	var b := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
	return Transform3D(b * Basis.from_scale(sc), pos)


func add_mi(mesh: Mesh, color: Color, parent: Node3D, xform: Transform3D = Transform3D.IDENTITY, nm: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color)
	mi.transform = xform
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if nm != "":
		mi.name = nm
	parent.add_child(mi)
	return mi


func add_box(parent: Node3D, size: Vector3, color: Color, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, nm: String = "") -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return add_mi(bm, color, parent, tf(pos, rot_deg), nm)


func add_sphere(parent: Node3D, radius: float, color: Color, pos: Vector3, sc: Vector3 = Vector3.ONE, segs: int = 10, rings: int = 5) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = segs
	sm.rings = rings
	return add_mi(sm, color, parent, tf(pos, Vector3.ZERO, sc))


func add_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, color: Color, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, segs: int = 8) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	return add_mi(cm, color, parent, tf(pos, rot_deg))


func _make_radial_tex() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	return t


func _make_streak_tex() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_LINEAR
	t.fill_from = Vector2(0.0, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 32
	return t


func _glow_mat(color: Color, additive: bool = true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.albedo_color = color
	m.albedo_texture = _radial
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_receive_shadows = true
	return m


func add_glow(parent: Node3D, pos: Vector3, size: float, color: Color) -> MeshInstance3D:
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	var mi := MeshInstance3D.new()
	mi.mesh = qm
	mi.material_override = _glow_mat(color)
	mi.position = pos
	mi.scale = Vector3(size, size, 1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _st_box(st: SurfaceTool, center: Vector3, size: Vector3, basis: Basis, color: Color) -> void:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var v: Array = [
		Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz),
		Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz),
	]
	var faces: Array = [[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2], [3, 2, 6, 7], [4, 5, 1, 0]]
	for f in faces:
		var a: Vector3 = center + basis * (v[f[0]] as Vector3)
		var b: Vector3 = center + basis * (v[f[1]] as Vector3)
		var c: Vector3 = center + basis * (v[f[2]] as Vector3)
		var d: Vector3 = center + basis * (v[f[3]] as Vector3)
		st.set_color(color.lightened(0.05))
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)
		st.set_color(color.darkened(0.06))
		st.add_vertex(a)
		st.add_vertex(c)
		st.add_vertex(d)


func _make_box_mesh(items: Array) -> ArrayMesh:
	# items: [{p: Vector3, s: Vector3, r: Vector3(deg), c: Color}]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for it in items:
		var rot: Vector3 = it.get("r", Vector3.ZERO)
		var b := Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)))
		_st_box(st, it["p"], it["s"], b, it["c"])
	return st.commit()


func add_vc_mesh(mesh: Mesh, parent: Node3D, xform: Transform3D = Transform3D.IDENTITY, nm: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _vc_mat
	mi.transform = xform
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if nm != "":
		mi.name = nm
	parent.add_child(mi)
	return mi


# ── 海水 ──────────────────────────────────────────────────────────
func _build_water() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(96, 96)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.name = "Water"
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://shaders/water.gdshader")
	water_mat.set_shader_parameter("island_base", GameSim.ISLAND_BASE_R)
	water_mat.set_shader_parameter("shore_scale", 1.02)
	mi.material_override = water_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ── 地形：径向网格 + 逐三角顶点色（低模面片感）────────────────────
const RING_US: Array[float] = [0.0, 0.10, 0.22, 0.34, 0.46, 0.58, 0.68, 0.76, 0.82, 0.87, 0.91, 0.95, 0.985, 1.02, 1.06]
const TERRAIN_SEGS := 56
const PATH_SEGS := [
	[Vector2(0.0, 6.2), Vector2(-3.4, 2.4)],
	[Vector2(0.0, 6.2), Vector2(0.6, 9.6)],
	[Vector2(0.6, 6.4), Vector2(3.6, -1.6)],
	[Vector2(-0.2, 4.6), Vector2(0.6, 6.4)],
]


func _path_dist(p: Vector2) -> float:
	var best := 999.0
	for s in PATH_SEGS:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var ab: Vector2 = b - a
		var t: float = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best


func _terrain_color(p: Vector2, rngv: float) -> Color:
	var r: float = p.length()
	var th: float = atan2(p.y, p.x)
	var u: float = r / GameSim.island_radius(th)
	var c: Color
	var n: float = sin(p.x * 1.7 + 0.3) * sin(p.y * 2.1 - 0.7) * 0.5 + 0.5
	if u < 0.80:
		c = C_GRASS_B.lerp(C_GRASS_A, n)
		if u > 0.70:
			c = c.lerp(C_GRASS_D, smoothstep(0.70, 0.80, u) * 0.35)
		var pd: float = _path_dist(p)
		if pd < 0.66:
			var k: float = smoothstep(0.66, 0.44, pd)
			c = c.lerp(C_PATH, k)
		if u > 0.75:
			c = c.lerp(C_SAND, smoothstep(0.75, 0.80, u))
	elif u < 1.02:
		c = C_SAND.lerp(C_SAND_D, n * 0.5)
		if u < 0.87:
			c = c.lerp(C_GRASS_B, (0.87 - u) / 0.07 * 0.35)
		if u > 0.93:
			c = c.lerp(C_WET, smoothstep(0.93, 1.02, u))
	else:
		c = C_UNDER
	c = c.lerp(Color(1, 1, 1), rngv * 0.08)
	return c


func _terrain_point(u: float, th: float) -> Vector3:
	var r: float = u * GameSim.island_radius(th)
	var p := Vector2(cos(th) * r, sin(th) * r)
	return Vector3(p.x, GameSim.height_at(p), p.y)


func _build_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_us: int = RING_US.size()
	for i in n_us - 1:
		var u0: float = RING_US[i]
		var u1: float = RING_US[i + 1]
		for j in TERRAIN_SEGS:
			var th0: float = TAU * float(j) / float(TERRAIN_SEGS)
			var th1: float = TAU * float(j + 1) / float(TERRAIN_SEGS)
			var p00 := _terrain_point(u0, th0)
			var p10 := _terrain_point(u1, th0)
			var p11 := _terrain_point(u1, th1)
			var p01 := _terrain_point(u0, th1)
			var h0: float = fposmod(sin(float(j) * 12.9898 + float(i) * 78.233) * 43758.5453, 1.0)
			var h1: float = fposmod(sin(float(j) * 39.346 + float(i) * 11.135) * 24634.6345, 1.0)
			var c1: Color = _terrain_color(Vector2((p00.x + p10.x + p11.x) / 3.0, (p00.z + p10.z + p11.z) / 3.0), h0)
			var c2: Color = _terrain_color(Vector2((p00.x + p11.x + p01.x) / 3.0, (p00.z + p11.z + p01.z) / 3.0), h1)
			st.set_color(c1)
			st.add_vertex(p00)
			st.add_vertex(p10)
			st.add_vertex(p11)
			st.set_color(c2)
			st.add_vertex(p00)
			st.add_vertex(p11)
			st.add_vertex(p01)
	var mesh: ArrayMesh = st.commit()
	add_vc_mesh(mesh, self, Transform3D.IDENTITY, "Terrain")


# ── 植被与岩石 ────────────────────────────────────────────────────
func _make_tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols: Array[Color] = [Color("76c23c"), Color("5aa834"), Color("8bd44c")]
	for i in 3:
		var ang: float = float(i) * TAU / 3.0 + 0.4
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-sin(ang), 0.0, cos(ang)) * 0.06
		var base := dir * 0.02
		var mid := Vector3(0, 0.17, 0) + dir * 0.13
		var tip := Vector3(0, 0.36, 0) + dir * 0.27
		st.set_color(cols[i])
		st.add_vertex(base - side)
		st.add_vertex(base + side)
		st.add_vertex(mid + side)
		st.add_vertex(base - side)
		st.add_vertex(mid + side)
		st.add_vertex(mid - side)
		st.set_color(cols[i].lightened(0.08))
		st.add_vertex(mid - side)
		st.add_vertex(mid + side)
		st.add_vertex(tip)
	return st.commit()


func _make_flower_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 茎
	st.set_color(Color("4e9a35"))
	st.add_vertex(Vector3(-0.02, 0.0, 0.0))
	st.add_vertex(Vector3(0.02, 0.0, 0.0))
	st.add_vertex(Vector3(0.0, 0.20, 0.0))
	# 五瓣（平展小三角）
	var cy := 0.22
	for i in 5:
		var a0: float = float(i) * TAU / 5.0
		var a1: float = a0 + 0.55
		st.set_color(Color("fbf7ec"))
		st.add_vertex(Vector3(0, cy, 0))
		st.add_vertex(Vector3(cos(a0) * 0.11, cy + 0.01, sin(a0) * 0.11))
		st.add_vertex(Vector3(cos(a1) * 0.11, cy + 0.01, sin(a1) * 0.11))
	st.set_color(Color("f4c63c"))
	for i in 5:
		var a0b: float = float(i) * TAU / 5.0
		var a1b: float = a0b + TAU / 5.0
		st.add_vertex(Vector3(0, cy + 0.015, 0))
		st.add_vertex(Vector3(cos(a0b) * 0.05, cy + 0.015, sin(a0b) * 0.05))
		st.add_vertex(Vector3(cos(a1b) * 0.05, cy + 0.015, sin(a1b) * 0.05))
	return st.commit()


func _make_mushroom_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_box(st, Vector3(0, 0.10, 0), Vector3(0.10, 0.20, 0.10), Basis.IDENTITY, Color("f1e2c2"))
	# 伞盖：八面体
	var top := Vector3(0, 0.34, 0)
	var ring: Array = []
	for i in 6:
		var a: float = float(i) * TAU / 6.0
		ring.append(Vector3(cos(a) * 0.22, 0.22, sin(a) * 0.22))
	for i in 6:
		var p0: Vector3 = ring[i]
		var p1: Vector3 = ring[(i + 1) % 6]
		st.set_color(Color("e2563f"))
		st.add_vertex(top)
		st.add_vertex(p1)
		st.add_vertex(p0)
		st.set_color(Color("c94834"))
		st.add_vertex(Vector3(0, 0.22, 0))
		st.add_vertex(p0)
		st.add_vertex(p1)
	return st.commit()


func _is_clear_of_path(p: Vector2, r: float) -> bool:
	return _path_dist(p) > r


func _build_flora() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99117

	# 草丛（MultiMesh，1 dc）
	var tuft_mesh: ArrayMesh = _make_tuft_mesh()
	var tuft_mm := MultiMesh.new()
	tuft_mm.transform_format = MultiMesh.TRANSFORM_3D
	tuft_mm.mesh = tuft_mesh
	var tuft_xf: Array[Transform3D] = []
	for i in 90:
		var ang: float = rng.randf() * TAU
		var u: float = sqrt(rng.randf()) * 0.78
		var r: float = u * GameSim.island_radius(ang) * 0.97
		var p := Vector2(cos(ang) * r, sin(ang) * r)
		if not _is_clear_of_path(p, 0.55):
			continue
		if p.distance_to(GameSim.CAMPFIRE_POS) < 1.9 or p.distance_to(GameSim.HOUSE_POS) < 2.6 or p.distance_to(GameSim.PLAYER_START) < 1.2:
			continue
		var y: float = GameSim.height_at(p)
		var s: float = rng.randf_range(0.75, 1.35)
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(s, s, s))
		tuft_xf.append(Transform3D(b, Vector3(p.x, y, p.y)))
	tuft_mm.instance_count = tuft_xf.size()
	for i in tuft_xf.size():
		tuft_mm.set_instance_transform(i, tuft_xf[i])
	var tuft_mmi := MultiMeshInstance3D.new()
	tuft_mmi.multimesh = tuft_mm
	tuft_mmi.material_override = _vc_mat
	tuft_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tuft_mmi)

	# 小花（MultiMesh，1 dc）
	var flower_mesh: ArrayMesh = _make_flower_mesh()
	var fl_mm := MultiMesh.new()
	fl_mm.transform_format = MultiMesh.TRANSFORM_3D
	fl_mm.mesh = flower_mesh
	var fl_xf: Array[Transform3D] = []
	for i in 46:
		var ang: float = rng.randf() * TAU
		var u: float = sqrt(rng.randf()) * 0.74
		var r: float = u * GameSim.island_radius(ang) * 0.97
		var p := Vector2(cos(ang) * r, sin(ang) * r)
		if not _is_clear_of_path(p, 0.5):
			continue
		if p.distance_to(GameSim.HOUSE_POS) < 2.4 or p.distance_to(GameSim.CAMPFIRE_POS) < 1.7:
			continue
		var y: float = GameSim.height_at(p)
		var s: float = rng.randf_range(0.8, 1.3)
		fl_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(s, s, s)), Vector3(p.x, y, p.y)))
	fl_mm.instance_count = fl_xf.size()
	for i in fl_xf.size():
		fl_mm.set_instance_transform(i, fl_xf[i])
	var fl_mmi := MultiMeshInstance3D.new()
	fl_mmi.multimesh = fl_mm
	fl_mmi.material_override = _vc_mat
	fl_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fl_mmi)

	# 红蘑菇（MultiMesh，1 dc）
	var mush_mesh: ArrayMesh = _make_mushroom_mesh()
	var mu_mm := MultiMesh.new()
	mu_mm.transform_format = MultiMesh.TRANSFORM_3D
	mu_mm.mesh = mush_mesh
	var mu_pos: Array[Vector2] = [Vector2(-1.0, 1.2), Vector2(5.9, -0.4), Vector2(1.1, -3.2), Vector2(-4.6, -0.9), Vector2(4.4, 3.9), Vector2(-2.2, 5.4)]
	mu_mm.instance_count = mu_pos.size()
	for i in mu_pos.size():
		var p: Vector2 = mu_pos[i]
		var s: float = 0.85 + 0.25 * float(i % 3)
		mu_mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(i) * 1.3) * Basis.from_scale(Vector3(s, s, s)), Vector3(p.x, GameSim.height_at(p), p.y)))
	var mu_mmi := MultiMeshInstance3D.new()
	mu_mmi.multimesh = mu_mm
	mu_mmi.material_override = _vc_mat
	mu_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mu_mmi)

	# 圆冠树：5 棵采集树（GATHER_POINTS 中 kind=0 的位置）+ 2 棵装饰树
	for i in GameSim.GATHER_POINTS.size():
		var g: Vector3 = GameSim.GATHER_POINTS[i]
		if int(g.z) == 0:
			_round_tree(Vector2(g.x, g.y), 1.0, rng)
	_round_tree(Vector2(-4.4, -4.8), 1.15, rng)
	_round_tree(Vector2(5.0, -2.9), 0.95, rng)

	# 椰树 ×2（南岸木栈桥两侧）
	for ang_u in [[1.42, 0.86], [2.36, 0.86]]:
		var th: float = float(ang_u[0]) * PI
		var r2: float = float(ang_u[1]) * GameSim.island_radius(th)
		_palm(Vector2(cos(th) * r2, sin(th) * r2), rng)

	# 岩石：3 块采集石 + 3 块装饰石
	for i in GameSim.GATHER_POINTS.size():
		var g: Vector3 = GameSim.GATHER_POINTS[i]
		if int(g.z) == 1:
			_rock(Vector2(g.x, g.y), 0.62, rng)
	_rock(Vector2(-5.4, -1.3), 0.8, rng)
	_rock(Vector2(4.9, 5.5), 0.75, rng)
	_rock(Vector2(-2.4, -6.9), 0.7, rng)


func _round_tree(p: Vector2, s: float, rng: RandomNumberGenerator) -> void:
	var h: float = GameSim.height_at(p)
	var root := Node3D.new()
	root.position = Vector3(p.x, h, p.y)
	root.rotation.y = rng.randf() * TAU
	root.scale = Vector3(s, s, s)
	add_child(root)
	add_cyl(root, 0.17, 0.27, 1.3, C_TRUNK, Vector3(0, 0.65, 0), Vector3.ZERO, 7)
	add_sphere(root, 1.05, C_LEAF_B, Vector3(0, 2.0, 0), Vector3(1.0, 0.84, 1.0), 9, 5)
	add_sphere(root, 0.74, C_LEAF_A, Vector3(0.42, 2.46, 0.28), Vector3(1.0, 0.85, 1.0), 8, 4)
	add_sphere(root, 0.66, C_LEAF_D, Vector3(-0.52, 1.74, 0.34), Vector3(1.0, 0.85, 1.0), 8, 4)
	add_sphere(root, 0.56, C_LEAF_B, Vector3(-0.12, 1.82, -0.58), Vector3(1.0, 0.85, 1.0), 8, 4)
	# 假阴影
	add_shadow_blob(root, Vector3(0, 0.02, 0), 2.6)


func _palm(p: Vector2, rng: RandomNumberGenerator) -> void:
	var h: float = GameSim.height_at(p)
	var root := Node3D.new()
	root.position = Vector3(p.x, h, p.y)
	root.rotation.y = rng.randf() * TAU
	add_child(root)
	add_cyl(root, 0.13, 0.17, 1.15, C_TRUNK, Vector3(0, 0.57, 0), Vector3.ZERO, 7)
	add_cyl(root, 0.11, 0.13, 1.0, C_TRUNK, Vector3(0.13, 1.6, 0), Vector3(0, 0, -9), 7)
	add_cyl(root, 0.09, 0.11, 0.95, C_TRUNK, Vector3(0.36, 2.5, 0), Vector3(0, 0, -16), 7)
	var top := Vector3(0.62, 3.0, 0.0)
	for i in 6:
		var a: float = float(i) * TAU / 6.0 + 0.2
		var b := Basis(Vector3.UP, -a) * Basis(Vector3.FORWARD, deg_to_rad(20.0))
		var c := top + Vector3(cos(a), 0.0, sin(a)) * 0.82 + Vector3(0, -0.18, 0)
		var col: Color = C_PALM_LEAF if i % 2 == 0 else C_PALM_LEAF_D
		var bm := BoxMesh.new()
		bm.size = Vector3(1.72, 0.055, 0.34)
		add_mi(bm, col, root, Transform3D(b, c))
	add_sphere(root, 0.11, C_COCONUT, top + Vector3(0.14, -0.16, 0.1), Vector3.ONE, 6, 3)
	add_sphere(root, 0.11, C_COCONUT, top + Vector3(-0.12, -0.18, -0.08), Vector3.ONE, 6, 3)
	add_shadow_blob(root, Vector3(0, 0.02, 0), 2.2)


func _rock(p: Vector2, s: float, rng: RandomNumberGenerator) -> void:
	var h: float = GameSim.height_at(p)
	var root := Node3D.new()
	root.position = Vector3(p.x, h, p.y)
	root.rotation.y = rng.randf() * TAU
	add_child(root)
	add_sphere(root, 0.5 * s, C_ROCK, Vector3(0, 0.28 * s, 0), Vector3(1.25, 0.72, 1.0), 7, 4)
	add_sphere(root, 0.3 * s, C_ROCK_D, Vector3(0.36 * s, 0.2 * s, 0.22 * s), Vector3(1.1, 0.7, 1.0), 6, 3)
	add_shadow_blob(root, Vector3(0, 0.02, 0), 1.3 * s)


var _shadow_mat: StandardMaterial3D

func add_shadow_blob(parent: Node3D, pos: Vector3, size: float) -> MeshInstance3D:
	if _shadow_mat == null:
		_shadow_mat = StandardMaterial3D.new()
		_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow_mat.albedo_color = Color(0.05, 0.1, 0.08, 0.18)
		_shadow_mat.albedo_texture = _radial
		_shadow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	var mi := MeshInstance3D.new()
	mi.mesh = qm
	mi.material_override = _shadow_mat
	mi.position = pos
	mi.rotation.x = -PI / 2.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# ── 粒子辅助 ──────────────────────────────────────────────────────
func _particle_quad_mat(additive: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.albedo_color = Color(1, 1, 1, 1)
	m.albedo_texture = _radial
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _new_particle_quad(additive: bool) -> QuadMesh:
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	qm.material = _particle_quad_mat(additive)
	return qm


func _make_embers(parent: Node3D, pos: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 14
	p.lifetime = 0.9
	p.preprocess = 0.4
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.26
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 28.0
	p.gravity = Vector3(0.0, 0.9, 0.0)
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.5
	p.scale_amount_min = 0.07
	p.scale_amount_max = 0.16
	p.color = Color(1.0, 0.70, 0.26, 1.0)
	p.mesh = _new_particle_quad(true)
	p.position = pos
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p


func _make_smoke(parent: Node3D, pos: Vector3, amount: int = 8) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 2.2
	p.preprocess = 1.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.12
	p.direction = Vector3(0.18, 1.0, 0.05)
	p.spread = 14.0
	p.gravity = Vector3(0.04, 0.26, 0.0)
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 0.6
	p.scale_amount_min = 0.5
	p.scale_amount_max = 0.95
	p.color = Color(0.95, 0.94, 0.88, 0.55)
	p.mesh = _new_particle_quad(false)
	p.position = pos
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p


func _make_burst(parent: Node3D, pos: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 18
	p.lifetime = 0.55
	p.one_shot = true
	p.explosiveness = 0.95
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.18
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 179.0
	p.gravity = Vector3(0.0, 0.7, 0.0)
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.6
	p.scale_amount_min = 0.07
	p.scale_amount_max = 0.17
	p.color = Color(1.0, 0.62, 0.22, 1.0)
	p.mesh = _new_particle_quad(true)
	p.position = pos
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p


func add_ground_glow(parent: Node3D, pos: Vector3, size: float, color: Color) -> MeshInstance3D:
	var op := _glow_mat(color)
	op.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	var mi := MeshInstance3D.new()
	mi.mesh = qm
	mi.material_override = op
	mi.position = pos
	mi.rotation.x = -PI / 2.0
	mi.scale = Vector3(size, size, 1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# ── 篝火：细柴窝 + 石圈柴堆 + 火苗 / 火星 / 烟 ─────────────────────
func _build_campfire() -> void:
	var h: float = GameSim.height_at(CF_POS)
	campfire_root = Node3D.new()
	campfire_root.position = Vector3(CF_POS.x, h, CF_POS.y)
	add_child(campfire_root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404

	# 细柴窝（干草）
	var nest: Array = []
	for i in 10:
		var a: float = float(i) * 0.63 + 0.25
		nest.append({
			"p": Vector3(cos(a) * 0.15, 0.05 + 0.012 * float(i % 3), sin(a) * 0.15),
			"s": Vector3(0.66, 0.05, 0.055),
			"r": Vector3(rng.randf_range(-14.0, 14.0), rad_to_deg(a), rng.randf_range(-12.0, 12.0)),
			"c": C_STRAW if i % 2 == 0 else C_STRAW_D,
		})
	add_vc_mesh(_make_box_mesh(nest), campfire_root, Transform3D.IDENTITY, "TinderNest")
	add_shadow_blob(campfire_root, Vector3(0, 0.015, 0), 1.5)

	# 石圈（柴堆）
	for i in 9:
		var a: float = float(i) * TAU / 9.0
		var p: Vector3 = RING_LOCAL + Vector3(cos(a) * 0.93, 0.12, sin(a) * 0.93)
		add_sphere(campfire_root, 0.22, C_ROCK if i % 2 == 0 else C_STONE, p, Vector3(1.2, 0.72, 1.0), 7, 4)
	# 柴堆（斜靠的 5 根 + 3 根横柴）
	var logs: Array = []
	for i in 5:
		var a: float = float(i) * TAU / 5.0 + 0.5
		logs.append({
			"p": RING_LOCAL + Vector3(cos(a) * 0.2, 0.42, sin(a) * 0.2),
			"s": Vector3(0.15, 0.95, 0.15),
			"r": Vector3(cos(a) * 20.0, 0.0, sin(a) * 20.0),
			"c": C_WOOD_D if i % 2 == 0 else C_TRUNK,
		})
	for i in 3:
		var a2: float = float(i) * 1.05 + 0.2
		logs.append({
			"p": RING_LOCAL + Vector3(0.0, 0.1 + 0.02 * float(i), 0.0),
			"s": Vector3(0.7, 0.13, 0.13),
			"r": Vector3(0.0, rad_to_deg(a2), 0.0),
			"c": C_WOOD,
		})
	add_vc_mesh(_make_box_mesh(logs), campfire_root, Transform3D.IDENTITY, "LogPile")
	add_shadow_blob(campfire_root, RING_LOCAL + Vector3(0, 0.015, 0), 2.5)

	# 长凳木（参考画面的倒木）
	add_cyl(campfire_root, 0.25, 0.27, 1.9, C_TRUNK, Vector3(-0.35, 0.25, -1.3), Vector3(0, 18, 90), 8)
	add_cyl(campfire_root, 0.26, 0.26, 0.06, C_WOOD_L, Vector3(-0.35 + 0.94 * cos(deg_to_rad(18.0)) * 1.0, 0.25, -1.3 + 0.94 * sin(deg_to_rad(18.0)) * -1.0), Vector3(0, 18, 90), 8)

	# 细柴火苗（吹燃中）
	tinder_flame_root = Node3D.new()
	tinder_flame_root.position = Vector3(0, 0.1, 0.0)
	campfire_root.add_child(tinder_flame_root)
	tinder_out = add_cyl(tinder_flame_root, 0.03, 0.24, 0.46, C_FLAME_O, Vector3(0, 0.22, 0), Vector3.ZERO, 8)
	tinder_in = add_cyl(tinder_flame_root, 0.025, 0.14, 0.32, C_FLAME_C, Vector3(0, 0.18, 0), Vector3.ZERO, 8)
	tinder_glow = add_glow(tinder_flame_root, Vector3(0, 0.3, 0), 1.6, Color(1.0, 0.58, 0.2, 0.5))
	tinder_flame_root.visible = false

	# 一颗火星（步骤 3 未入干草时可见）
	spark_mi = add_sphere(campfire_root, 0.085, Color("ffd76a"), Vector3(0, 0.55, 0))
	add_glow(spark_mi, Vector3.ZERO, 1.1, Color(1.0, 0.78, 0.32, 0.9))

	# 大火（石圈柴堆）
	big_fire_root = Node3D.new()
	big_fire_root.position = RING_LOCAL
	campfire_root.add_child(big_fire_root)
	fire_outer = add_cyl(big_fire_root, 0.04, 0.46, 1.15, C_FLAME_O, Vector3(0, 0.72, 0), Vector3.ZERO, 9)
	fire_mid = add_cyl(big_fire_root, 0.03, 0.30, 0.84, C_FLAME_M, Vector3(0, 0.60, 0.18), Vector3.ZERO, 8)
	fire_core = add_cyl(big_fire_root, 0.02, 0.17, 0.58, C_FLAME_C, Vector3(0, 0.50, 0.30), Vector3.ZERO, 8)
	fire_side_l = add_cyl(big_fire_root, 0.02, 0.2, 0.62, C_FLAME_M, Vector3(-0.28, 0.42, 0.08), Vector3(0, 0, 14), 7)
	fire_side_r = add_cyl(big_fire_root, 0.02, 0.18, 0.54, C_FLAME_O, Vector3(0.28, 0.38, -0.06), Vector3(0, 0, -14), 7)
	glow_big = add_glow(big_fire_root, Vector3(0, 0.62, 0), 2.9, Color(1.0, 0.56, 0.18, 0.30))
	pool_big = add_ground_glow(campfire_root, RING_LOCAL + Vector3(0, 0.03, 0), 4.8, Color(1.0, 0.62, 0.22, 0.20))
	embers_big = _make_embers(big_fire_root, Vector3(0, 0.55, 0))
	smoke_big = _make_smoke(big_fire_root, Vector3(0, 1.35, 0), 8)
	burst_sparks = _make_burst(campfire_root, Vector3(0, 0.42, 0))
	big_fire_root.visible = false
	pool_big.visible = false

	# 吹气风痕（3 条细白线）
	for i in 3:
		var qm := QuadMesh.new()
		qm.size = Vector2(1, 1)
		var m := _glow_mat(Color(1, 1, 1, 0.0), true)
		m.albedo_texture = _streak
		m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
		m.albedo_color = Color(1, 1, 1, 0.0)
		var mi := MeshInstance3D.new()
		mi.mesh = qm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		wind_streaks.append(mi)


# ── 木屋（81 件，阈值 = 件号 1..81）──────────────────────────────
func _add_piece(size: Vector3, color: Color, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, is_roof: bool = false) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = roof_mat if is_roof else mat(color)
	mi.transform = tf(pos, rot_deg)
	mi.visible = false
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	house_root.add_child(mi)
	house_pieces.append({"node": mi, "threshold": house_pieces.size() + 1})
	if is_roof:
		roof_pieces.append(mi)


func _build_house() -> void:
	var hp := GameSim.HOUSE_POS
	var bh: float = GameSim.height_at(hp)
	house_root = Node3D.new()
	house_root.position = Vector3(hp.x, bh, hp.y)
	add_child(house_root)
	roof_mat = StandardMaterial3D.new()
	roof_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	roof_mat.albedo_color = C_ROOFS[1]
	house_pieces.clear()
	roof_pieces.clear()

	# 地块底板（始终可见）
	add_box(house_root, Vector3(4.4, 0.05, 3.8), C_PLOT, Vector3(0, 0.005, 0.2))
	add_shadow_blob(house_root, Vector3(0, 0.03, 0.1), 5.4)

	# 1) 安放基石（10 = 4 边梁 + 6 根龙骨）
	_add_piece(Vector3(3.36, 0.14, 0.18), C_WOOD_D, Vector3(0, 0.09, -1.15))
	_add_piece(Vector3(3.36, 0.14, 0.18), C_WOOD_D, Vector3(0, 0.09, 1.15))
	_add_piece(Vector3(0.18, 0.14, 2.3), C_WOOD_D, Vector3(-1.56, 0.09, 0))
	_add_piece(Vector3(0.18, 0.14, 2.3), C_WOOD_D, Vector3(1.56, 0.09, 0))
	for k in 4:
		_add_piece(Vector3(0.14, 0.12, 2.24), C_WOOD, Vector3(-0.9 + 0.6 * float(k), 0.17, 0))
	_add_piece(Vector3(3.0, 0.1, 0.14), C_WOOD, Vector3(0, 0.17, -0.55))
	_add_piece(Vector3(3.0, 0.1, 0.14), C_WOOD, Vector3(0, 0.17, 0.55))

	# 2) 铺地板（24 = 6×4 木砖）
	for r in 4:
		for c in 6:
			var col: Color = C_WOOD_L if (c + r) % 2 == 0 else C_WOOD
			if (c * 7 + r * 3) % 5 == 0:
				col = C_WOOD_L.lightened(0.08)
			_add_piece(Vector3(0.48, 0.08, 0.56), col, Vector3(-1.25 + 0.5 * float(c), 0.21, -0.87 + 0.58 * float(r)))

	# 3) 立墙壁（9 = 后墙 4 + 左墙 3 + 右墙 2）
	for k in 4:
		_add_piece(Vector3(0.76, 1.5, 0.1), C_WALL, Vector3(-1.17 + 0.78 * float(k), 1.0, -1.16))
	for k in 3:
		_add_piece(Vector3(0.1, 1.5, 0.76), C_WALL, Vector3(-1.56, 1.0, -0.77 + 0.77 * float(k)))
	_add_piece(Vector3(0.1, 1.5, 0.76), C_WALL, Vector3(1.56, 1.0, -0.77))
	_add_piece(Vector3(0.1, 1.5, 0.76), C_WALL, Vector3(1.56, 1.0, 0.0))

	# 4) 立墙壁·石基（5）
	_add_piece(Vector3(0.84, 0.34, 0.2), C_STONE, Vector3(-1.05, 0.42, 1.18))
	_add_piece(Vector3(0.84, 0.34, 0.2), C_STONE, Vector3(1.05, 0.42, 1.18))
	_add_piece(Vector3(0.84, 0.34, 0.2), C_STONE, Vector3(-1.05, 0.42, -1.18))
	_add_piece(Vector3(0.84, 0.34, 0.2), C_STONE, Vector3(1.05, 0.42, -1.18))
	_add_piece(Vector3(0.2, 0.34, 0.84), C_STONE, Vector3(1.62, 0.42, 0.4))

	# 5) 门边短木（7 = 前墙左 2 + 门柱 2 + 门楣 + 台阶 + 右墙剩 1）
	_add_piece(Vector3(0.76, 1.5, 0.1), C_WALL, Vector3(-1.17, 1.0, 1.16))
	_add_piece(Vector3(0.76, 1.5, 0.1), C_WALL, Vector3(-0.39, 1.0, 1.16))
	_add_piece(Vector3(0.12, 1.5, 0.14), C_WOOD_D, Vector3(-0.02, 1.0, 1.16))
	_add_piece(Vector3(0.12, 1.5, 0.14), C_WOOD_D, Vector3(0.84, 1.0, 1.16))
	_add_piece(Vector3(1.0, 0.14, 0.16), C_WOOD_D, Vector3(0.41, 1.78, 1.16))
	_add_piece(Vector3(0.78, 0.14, 0.36), C_WOOD, Vector3(0.41, 0.12, 1.42))
	_add_piece(Vector3(0.1, 1.5, 0.76), C_WALL, Vector3(1.56, 1.0, 0.77))

	# 6) 草绳（1）
	_add_piece(Vector3(0.94, 0.09, 0.18), C_STRAW, Vector3(0.41, 1.56, 1.16))

	# 7) 铺垫盖（15 = 前坡 5 + 后坡 5 + 脊瓦 5）
	for k in 5:
		var x: float = -1.36 + 0.68 * float(k)
		_add_piece(Vector3(0.68, 0.09, 1.8), C_WOOD, Vector3(x, 2.56, 0.75), Vector3(28.1, 0, 0), true)
		_add_piece(Vector3(0.68, 0.09, 1.8), C_WOOD, Vector3(x, 2.56, -0.75), Vector3(-28.1, 0, 0), true)
		_add_piece(Vector3(0.68, 0.11, 0.28), C_WOOD_D, Vector3(x, 2.97, 0), Vector3.ZERO, true)

	# 8) 封墙面（10 = 左右山墙各 3 + 门 + 窗 + 2 角柱）
	for side in [-1.0, 1.0]:
		_add_piece(Vector3(0.1, 0.46, 2.24), C_WALL, Vector3(1.56 * side, 1.96, 0))
		_add_piece(Vector3(0.1, 0.42, 1.56), C_WALL, Vector3(1.56 * side, 2.36, 0))
		_add_piece(Vector3(0.1, 0.4, 0.8), C_WALL, Vector3(1.56 * side, 2.74, 0))
	_add_piece(Vector3(0.66, 1.28, 0.08), C_WOOD_D, Vector3(0.41, 0.92, 1.21))
	_add_piece(Vector3(0.52, 0.52, 0.12), C_GLASS, Vector3(-1.62, 1.15, 0.05))
	_add_piece(Vector3(0.16, 1.56, 0.16), C_WOOD_D, Vector3(-1.56, 1.02, 1.16))
	_add_piece(Vector3(0.16, 1.56, 0.16), C_WOOD_D, Vector3(1.56, 1.02, -1.16))

	# 烟囱（第 81 件完成后出现）+ 窗内暖光 + 幽灵预览
	chimney_root = Node3D.new()
	chimney_root.position = Vector3(-0.95, 2.72, -0.62)
	house_root.add_child(chimney_root)
	add_box(chimney_root, Vector3(0.42, 1.15, 0.42), C_BRICK, Vector3(0, 0.25, 0))
	add_box(chimney_root, Vector3(0.56, 0.14, 0.56), C_WOOD_D, Vector3(0, 0.88, 0))
	chimney_smoke = _make_smoke(chimney_root, Vector3(0, 1.0, 0), 9)
	chimney_root.visible = false
	window_glow = add_glow(house_root, Vector3(-1.78, 1.15, 0.05), 1.5, Color(1.0, 0.82, 0.42, 0.8))
	window_glow.visible = false

	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.albedo_color = Color(1.0, 0.98, 0.86, 0.42)
	_ghost_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	house_ghost = MeshInstance3D.new()
	house_ghost.material_override = _ghost_mat
	house_ghost.visible = false
	house_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	house_root.add_child(house_ghost)


# ── 钓鱼区：栈桥 / 鱼群 / 浮漂 / 鱼线 / 浮标 ──────────────────────
func _build_fishing() -> void:
	for i in 7:
		var z: float = 9.6 + 0.52 * float(i)
		add_box(self, Vector3(1.24, 0.09, 0.5), C_WOOD if i % 2 == 0 else C_WOOD_L, Vector3(0.6, 0.075, z))
	for z2 in [9.5, 10.8, 12.1, 12.85]:
		add_cyl(self, 0.07, 0.08, 0.95, C_WOOD_D, Vector3(0.04, -0.06, float(z2)), Vector3.ZERO, 6)
		add_cyl(self, 0.07, 0.08, 0.95, C_WOOD_D, Vector3(1.16, -0.06, float(z2)), Vector3.ZERO, 6)

	fish_root = Node3D.new()
	fish_root.position = Vector3(FISH_CENTER.x, 0.0, FISH_CENTER.y)
	add_child(fish_root)
	for i in 5:
		var f := Node3D.new()
		fish_root.add_child(f)
		add_sphere(f, 0.20, C_FISH, Vector3(0, 0, 0), Vector3(1.3, 0.72, 0.6), 8, 4)
		add_sphere(f, 0.205, C_FISH_W, Vector3(0.03, 0, 0), Vector3(0.36, 0.76, 0.63), 8, 4)
		add_sphere(f, 0.11, C_FISH, Vector3(-0.28, 0, 0), Vector3(0.9, 0.75, 0.3), 6, 3)
		fish_list.append({"n": f, "r": 1.15 + 0.42 * float(i), "spd": 0.5 + 0.07 * float(i), "ph": 1.7 * float(i)})

	float_node = Node3D.new()
	float_node.position = FLOAT_BASE
	add_child(float_node)
	add_cyl(float_node, 0.014, 0.014, 0.42, C_FLOAT_R, Vector3(0, 0.30, 0), Vector3.ZERO, 5)
	add_sphere(float_node, 0.085, C_FLOAT_R, Vector3(0, 0.42, 0), Vector3.ONE, 8, 4)
	add_sphere(float_node, 0.07, C_FLOAT_W, Vector3(0, 0.16, 0), Vector3.ONE, 8, 4)
	float_node.visible = false

	line_im = ImmediateMesh.new()
	line_mi = MeshInstance3D.new()
	line_mi.mesh = line_im
	line_mat = StandardMaterial3D.new()
	line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_mat.albedo_color = Color(0.96, 0.94, 0.86)
	line_mi.material_override = line_mat
	line_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line_mi)
	line_mi.visible = false

	# 浮标（钓鱼视角右侧构图）
	var buoy := Node3D.new()
	buoy.position = Vector3(5.4, 0.0, 16.4)
	add_child(buoy)
	add_cyl(buoy, 0.05, 0.07, 0.9, C_FLOAT_W, Vector3(0, 0.45, 0), Vector3.ZERO, 6)
	add_sphere(buoy, 0.2, C_FLOAT_R, Vector3(0, 0.58, 0), Vector3(1, 0.8, 1), 8, 4)


# ── 交互标记 ──────────────────────────────────────────────────────
func _add_station_marker(key: String, pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.46
	tm.outer_radius = 0.60
	tm.rings = 26
	tm.ring_segments = 6
	add_mi(tm, C_MARKER, n, tf(Vector3(0, 0.06, 0)))
	add_glow(n, Vector3(0, 0.35, 0), 1.9, Color(1.0, 0.86, 0.35, 0.5))
	var sm := SphereMesh.new()
	sm.radius = 0.13
	sm.height = 0.26
	sm.radial_segments = 6
	sm.rings = 3
	add_mi(sm, C_MARKER, n, tf(Vector3(0, 0.95, 0)))
	markers[key] = n
	marker_base[key] = pos


func _add_gather_marker(key: String, pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.28
	sm.radial_segments = 6
	sm.rings = 3
	add_mi(sm, C_MARKER, n, tf(Vector3(0, 0.3, 0)))
	add_glow(n, Vector3(0, 0.36, 0), 1.1, Color(1.0, 0.88, 0.4, 0.45))
	markers[key] = n
	marker_base[key] = pos


func _build_markers() -> void:
	_add_station_marker("fire", Vector3(CF_POS.x, GameSim.height_at(CF_POS), CF_POS.y + 1.25))
	_add_station_marker("fish", Vector3(GameSim.FISH_POS.x, 0.13, GameSim.FISH_POS.y - 0.9))
	_add_station_marker("house", Vector3(GameSim.HOUSE_POS.x, GameSim.height_at(GameSim.HOUSE_POS), GameSim.HOUSE_POS.y + 2.6))
	for i in GameSim.GATHER_POINTS.size():
		var g: Vector3 = GameSim.GATHER_POINTS[i]
		var p := Vector2(g.x, g.y)
		_add_gather_marker("gather:%d" % i, Vector3(p.x, GameSim.height_at(p) + 0.15, p.y + 0.32))


func _build_far_scenery() -> void:
	var boat := Node3D.new()
	boat.position = Vector3(17.0, 0.0, 3.0)
	boat.rotation.y = -0.5
	add_child(boat)
	add_box(boat, Vector3(2.6, 0.5, 0.9), C_TRUNK, Vector3(0, 0.25, 0))
	add_cyl(boat, 0.05, 0.06, 2.4, C_TRUNK_D, Vector3(0, 1.6, 0), Vector3.ZERO, 5)
	add_box(boat, Vector3(1.6, 1.7, 0.05), C_SAIL, Vector3(0.45, 1.9, 0.0))
	add_box(boat, Vector3(0.5, 0.2, 0.8), C_WOOD, Vector3(-0.2, 0.55, 0))


# ── 每帧更新（视图只读 sim）──────────────────────────────────────
func burst_scatter() -> void:
	if burst_sparks != null:
		burst_sparks.restart()


func update(dt: float, sim_ref: RefCounted) -> void:
	sim = sim_ref
	_t += dt
	_update_fire_fx()
	_update_house_fx()
	_update_markers()
	_update_fishing()


func _update_fire_fx() -> void:
	var burning: bool = bool(sim.fire_done) or bool(sim.fire_lit)
	big_fire_root.visible = burning
	pool_big.visible = burning
	if burning:
		var fl: float = 1.0 + 0.07 * sin(_t * 15.0) + 0.04 * sin(_t * 9.7)
		fire_outer.scale = Vector3(fl, 1.0 + 0.20 * sin(_t * 12.0), fl)
		fire_mid.scale = Vector3(0.95 - 0.05 * sin(_t * 13.0), 1.0 + 0.18 * sin(_t * 16.0 + 1.0), 0.95)
		fire_core.scale = Vector3(1.0 + 0.06 * sin(_t * 18.0), 1.0 + 0.16 * sin(_t * 14.0 + 2.0), 1.0)
		fire_side_l.scale = Vector3(1.0, 1.0 + 0.25 * sin(_t * 14.0 + 0.7), 1.0)
		fire_side_r.scale = Vector3(1.0, 1.0 + 0.25 * sin(_t * 17.0 + 2.1), 1.0)
		glow_big.scale = Vector3.ONE * (2.7 + 0.25 * sin(_t * 11.0))
		embers_big.emitting = true
		smoke_big.emitting = true
	else:
		embers_big.emitting = false
		smoke_big.emitting = false

	var tinder_on: bool = sim.mode == GameSim.Mode.FIRE and bool(sim.spark_in_tinder) and not burning
	tinder_flame_root.visible = tinder_on
	if tinder_on:
		var k: float = 0.26 + 0.85 * clampf(float(sim.heat), 0.0, 1.0)
		var fl2: float = 1.0 + 0.1 * sin(_t * 17.0)
		tinder_out.scale = Vector3(k * fl2, k * (1.0 + 0.2 * sin(_t * 13.0)), k * fl2)
		tinder_in.scale = Vector3(k, k, k)
		tinder_glow.scale = Vector3.ONE * (0.8 + 1.1 * k + (0.4 * float(sim.wind) if bool(sim.blowing) else 0.0))

	spark_mi.visible = sim.mode == GameSim.Mode.FIRE and int(sim.fire_step) == 3 and not bool(sim.spark_in_tinder)
	if spark_mi.visible:
		spark_mi.position = Vector3(0, 0.52 + 0.06 * sin(_t * 4.0), 0)
		var ks: float = 1.0 + 0.18 * sin(_t * 9.0)
		spark_mi.scale = Vector3(ks, ks, ks)

	# 吹气风痕：从角色口边吹向细柴窝
	var char_p := Vector3(CF_POS.x - 1.0, GameSim.height_at(CF_POS) + 0.72, CF_POS.y + 0.62)
	var tinder_p := Vector3(CF_POS.x, GameSim.height_at(CF_POS) + 0.35, CF_POS.y)
	var streak_on: bool = sim.mode == GameSim.Mode.FIRE and int(sim.fire_step) == 3 and bool(sim.spark_in_tinder) and bool(sim.blowing) and float(sim.wind) > 0.08
	for i in wind_streaks.size():
		var s: MeshInstance3D = wind_streaks[i]
		s.visible = streak_on
		if streak_on:
			var ph: float = fposmod(_t * 1.7 + float(i) * 0.33, 1.0)
			s.position = char_p.lerp(tinder_p, 0.25 + 0.75 * ph) + Vector3(0, 0.05 * sin(_t * 5.0 + float(i)), 0)
			var sc: float = 0.42 + 0.36 * float(sim.wind)
			s.scale = Vector3(sc, 0.07 + 0.04 * float(sim.wind), 1.0)
			var m: StandardMaterial3D = s.material_override
			m.albedo_color = Color(1, 1, 1, 0.75 * clampf(float(sim.wind) * 1.5, 0.0, 1.0) * (1.0 - absf(ph - 0.5) * 1.1))


func _update_house_fx() -> void:
	var count: int = int(sim.build_count)
	for i in house_pieces.size():
		var p: Dictionary = house_pieces[i]
		var node: MeshInstance3D = p["node"]
		node.visible = count >= int(p["threshold"])
	roof_mat.albedo_color = C_ROOFS[clampi(int(sim.roof_color), 0, C_ROOFS.size() - 1)]
	var done: bool = count >= GameSim.BUILD_TOTAL
	chimney_root.visible = done
	chimney_smoke.emitting = done
	window_glow.visible = done
	var show_ghost: bool = sim.mode == GameSim.Mode.BUILD and count < GameSim.BUILD_TOTAL
	house_ghost.visible = show_ghost
	if show_ghost:
		var p2: Dictionary = house_pieces[count]
		var src: MeshInstance3D = p2["node"]
		house_ghost.mesh = src.mesh
		var k: float = 1.04 + 0.04 * sin(_t * 7.0)
		var b := src.transform.basis * Basis.from_scale(Vector3.ONE * k)
		house_ghost.transform = Transform3D(b, src.transform.origin)


func _update_markers() -> void:
	var play: bool = sim.mode == GameSim.Mode.PLAY
	var keys: Array = markers.keys()
	for ki in keys.size():
		var key: String = str(keys[ki])
		var n: Node3D = markers[key]
		var show: bool = play
		if key == "fire":
			show = play and not bool(sim.fire_done)
		elif key == "fish":
			show = play and not bool(sim.fish_done)
		elif key == "house":
			show = play and not bool(sim.house_done)
		elif key.begins_with("gather:"):
			show = play and not bool(sim.gathered[int(key.substr(7))])
		n.visible = show
		if show:
			var base: Vector3 = marker_base[key]
			n.position = Vector3(base.x, base.y + 0.04 * sin(_t * 2.6 + float(ki) * 1.3), base.z)
			var s: float = 1.0 + 0.09 * sin(_t * 3.4 + float(ki) * 0.9)
			n.scale = Vector3(s, 1.0, s)
			n.rotation.y = _t * 0.9 + float(ki) * 0.4


func _update_fishing() -> void:
	for i in fish_list.size():
		var f: Dictionary = fish_list[i]
		var n: Node3D = f["n"]
		var r: float = float(f["r"])
		var spd: float = float(f["spd"])
		var a: float = _t * spd + float(f["ph"])
		n.position = Vector3(cos(a) * r * 0.9, 0.04 + 0.015 * sin(_t * 2.0 + a), sin(a) * r)
		var vx: float = -sin(a) * r * 0.9 * spd
		var vz: float = cos(a) * r * spd
		n.rotation.y = atan2(-vz, vx)
		n.rotation.z = 0.1 * sin(_t * 8.0 + a)

	var in_fish: bool = sim.mode == GameSim.Mode.FISH
	float_node.visible = in_fish
	if in_fish:
		var st: int = int(sim.fish_state)
		var bob_y: float = 0.02 * sin(_t * 2.4)
		if st == 1:
			bob_y = -0.015 + 0.035 * sin(_t * 21.0)
		elif st == 2:
			bob_y = -0.11 + 0.015 * sin(_t * 24.0)
		elif st == 3:
			bob_y = 0.02 * sin(_t * 16.0)
		elif st == 4:
			bob_y = 0.03
		float_node.position = FLOAT_BASE + Vector3(0.02 * sin(_t * 1.3), bob_y, 0)
	line_mi.visible = in_fish
	if in_fish:
		line_im.clear_surfaces()
		var a_pt := Vector3(0.6, 1.4, 12.8)
		if character != null and character.has_method("get_rod_tip"):
			a_pt = character.get_rod_tip()
		var b_pt: Vector3 = float_node.position + Vector3(0, 0.45, 0)
		var mid_pt: Vector3 = a_pt.lerp(b_pt, 0.5) + Vector3(0, -0.3, 0)
		line_im.surface_begin(Mesh.PRIMITIVE_LINES, line_mat)
		line_im.surface_add_vertex(a_pt)
		line_im.surface_add_vertex(mid_pt)
		line_im.surface_add_vertex(mid_pt)
		line_im.surface_add_vertex(b_pt)
		line_im.surface_end()


# ── 给 HUD 的世界坐标投影 / 提示点 ────────────────────────────────
func get_prompt_world_pos(key: String) -> Vector3:
	if key == "fire":
		return Vector3(CF_POS.x, GameSim.height_at(CF_POS) + 1.6, CF_POS.y + 0.2)
	if key == "fish":
		return Vector3(GameSim.FISH_POS.x, 1.5, GameSim.FISH_POS.y)
	if key == "house":
		return Vector3(GameSim.HOUSE_POS.x, GameSim.height_at(GameSim.HOUSE_POS) + 2.5, GameSim.HOUSE_POS.y + 0.4)
	if key.begins_with("gather:"):
		var i: int = int(key.substr(7))
		var g: Vector3 = GameSim.GATHER_POINTS[i]
		return Vector3(g.x, GameSim.height_at(Vector2(g.x, g.y)) + 1.25, g.y)
	return Vector3.ZERO


func get_float_world_pos() -> Vector3:
	return float_node.position + Vector3(0, 0.55, 0)


func get_tinder_world_pos() -> Vector3:
	return Vector3(CF_POS.x, GameSim.height_at(CF_POS) + 0.42, CF_POS.y)


func get_ring_world_pos() -> Vector3:
	return Vector3(CF_POS.x + FIRE_RING_OFFSET.x, GameSim.height_at(CF_POS) + 0.5, CF_POS.y + FIRE_RING_OFFSET.y)

