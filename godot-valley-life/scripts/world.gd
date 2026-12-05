extends Node3D
# 原创低模河谷 + 灯下渡口营地（T-20261205-003）。
# 复用 T-20261205-001 的地形/河/瀑布/踏脚石/木桥/岩石/秋树/草花/小旅人/吊灯；
# 新增：可操控玩家、营地（灶台/棚/桌凳/招牌）、6 个采集点道具、3 盏灯位、客人人形。
# 所有几何程序化生成；光照由 unshaded 自算（GL Compatibility 直射光不可用，见 docs/gl-probe.md）。

const GD = preload("res://scripts/game_data.gd")
const TAU := 6.283185307
const SEED := 20261205
const STONE_X := [-1.70, -0.98, -0.30, 0.38, 1.06, 1.74]
const STONE_Z := 8.1
const BRIDGE_DECK_Y := 1.18
const BRIDGE_Z := 1.0
const LAMP_X := 3.25
const LAMP_Z := 6.2

const TREE_DEFS := [
	[-5.1, 3.4, 1.35], [-7.6, -5.5, 1.1], [-6.4, 11.6, 0.95],
	[6.6, -7.4, 1.2], [7.6, 3.6, 1.0], [8.8, 14.3, 0.95],
	[-9.2, -14.0, 1.25], [-6.2, -10.2, 1.05], [5.4, -14.2, 1.1],
	[-8.8, 6.8, 0.95], [8.8, 0.4, 1.0], [3.65, 4.95, 0.78],
]
const BUSH_DEFS := [
	[-3.2, 5.2, 0.55, 0x697c43], [3.5, 10.4, 0.6, 0x7d8a48],
	[-4.0, -8.6, 0.7, 0x5f7440], [5.0, -1.2, 0.5, 0x6f7c44],
	[8.4, 7.5, 0.65, 0x8a7c42], [3.55, 4.75, 1.1, 0x46583a],
	[4.35, 5.3, 0.9, 0x594d36], [2.95, 5.55, 0.8, 0x4f6040],
]
const ROCK_DEFS := [
	[-3.2, -20.5, 2.3, 1.9], [2.8, -21.6, 2.6, 2.2], [-2.2, -18.8, 1.5, 1.3],
	[3.7, 0.55, 1.0, 0.75], [3.95, 1.25, 0.75, 0.55], [-3.9, 1.1, 1.4, 1.0],
	[-4.9, 8.5, 1.1, 0.8], [5.2, 9.6, 1.3, 1.0], [6.0, -4.2, 1.7, 1.3],
	[-7.0, -2.0, 1.9, 1.4], [4.4, -10.5, 1.5, 1.1], [-5.4, 13.0, 1.4, 1.1],
	[3.55, 6.85, 0.85, 0.6], [4.6, 7.4, 0.6, 0.45],
	[3.36, 1.95, 0.42, 0.34], [2.72, 1.62, 0.32, 0.26], [3.10, 2.20, 0.26, 0.20],
]
const LEAF_PALETTE := [0xa94e2b, 0xc26a33, 0xd18f42, 0x7d7a3c, 0x9a3e28, 0xb35a30]
const ROCK_TONES := [0x77828a, 0x6a757c, 0x8a948f, 0x5d686e]
const STONE_TONES := [0x69757a, 0x5b686d, 0x748186, 0x505c61]
const FLOWER_TONES := [0xf2e8c8, 0xe9b96b, 0xd97f86, 0xcfd9a8]

var rng := RandomNumberGenerator.new()
var materials: Array[ShaderMaterial] = []
var base_rim: Dictionary = {}      # ShaderMaterial -> base rim multiplier
var builders: Dictionary = {}      # key -> SurfaceTool

var water: MeshInstance3D
var water_mat: ShaderMaterial
var waterfall: MeshInstance3D
var fall_mat: ShaderMaterial
var grass: MultiMeshInstance3D
var grass_mat: ShaderMaterial
var flowers: MultiMeshInstance3D

var lantern: Node3D
var lantern_glass: MeshInstance3D
var lantern_core: MeshInstance3D
var lantern_halo: MeshInstance3D
var lantern_light: OmniLight3D
var halo_mat: ShaderMaterial
var lamps: Dictionary = {}          # key -> {root, glass, core, halo, light, materials, post_base, swing}
var bloom_on := true

var traveler: Node3D
var traveler_body: MeshInstance3D
var traveler_home := Vector3.ZERO
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var hand_lantern: Node3D
var hand_halo: MeshInstance3D
var player_moving := false
var player_walk := 0.0
var player_carry_lantern := false

var camp_root: Node3D
var stove_pos := Vector3.ZERO
var steam: CPUParticles3D
var stove_glow: MeshInstance3D
var stove_active := false
var sign_label: Label3D

var fireflies: CPUParticles3D
var guest_seq := 0
var prop_seq := 0

var stones: Array[Vector3] = []
var occluders: Array[Dictionary] = []
var quality_name := "high"

func _ready() -> void:
	rng.seed = SEED
	_build_occluders()
	_build_ground()
	_build_water()
	_build_far_and_rocks()
	_build_trees()
	_build_bridge()
	_build_stones()
	_build_lamp()
	_build_traveler()
	_build_camp()
	_build_grass_and_flowers()
	_build_fireflies()
	_build_decals()
	_commit_all_builders()
	set_lighting({})
	update(0.0, false)

# ---------------------------------------------------------------- 高度 / 工具

func height_at(x: float, z: float) -> float:
	var ax: float = absf(x)
	var h: float = 0.10 + smoothstep(2.05, 6.5, ax) * 1.15 + smoothstep(7.5, 13.5, ax) * 0.9
	h += sin(x * 0.55 + z * 0.32) * 0.11
	h += cos(x * 0.31 - z * 0.47) * 0.09
	h += sin((x + z) * 1.17) * 0.045
	h += (1.0 - smoothstep(-26.0, -8.0, z)) * 1.35
	return h

func _col(hex: int) -> Color:
	var r: float = float((hex >> 16) & 0xFF) / 255.0
	var g: float = float((hex >> 8) & 0xFF) / 255.0
	var b: float = float(hex & 0xFF) / 255.0
	return Color(r, g, b, 1.0).srgb_to_linear()

func _with_var(c: Color, f: float) -> Color:
	return Color(c.r * f, c.g * f, c.b * f, c.a)

func _builder(key: String, rim_base: float) -> SurfaceTool:
	if builders.has(key):
		return builders[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	builders[key] = st
	return st

func _lit_material(rim_base: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/lit_lowpoly.gdshader") as Shader
	return mat

func _set_vertex(st: SurfaceTool, p: Vector3, n: Vector3, c: Color) -> void:
	st.set_color(c)
	st.set_normal(n)
	st.add_vertex(p)

# 三角面（自动把法线朝向 up，避免地形/地面背光）
func _tri_up(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color, ao: float) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	if n.length_squared() < 0.0000001:
		return
	n = n.normalized()
	if n.y < 0.0:
		n = -n
	var col := Color(color.r, color.g, color.b, ao)
	_set_vertex(st, a, n, col)
	_set_vertex(st, b, n, col)
	_set_vertex(st, c, n, col)

# 任意 primitive：按面重算法线并朝外（flat shading + 逐面颜色变化）
func _add_primitive(key: String, mesh: Mesh, xform: Transform3D, color: Color,
		ao: float = 1.0, rim_base: float = 0.0, variation: float = 0.07, jitter: float = 0.0) -> void:
	var st := _builder(key, rim_base)
	var arrays: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var cache: Dictionary = {}
	var count: int = verts.size()
	if jitter > 0.0:
		var v2 := PackedVector3Array()
		v2.resize(count)
		for i in count:
			var v: Vector3 = verts[i]
			var k := Vector3i(roundi(v.x * 1000.0), roundi(v.y * 1000.0), roundi(v.z * 1000.0))
			var f: float = cache.get(k, 0.0)
			if f == 0.0:
				f = 1.0 + rng.randf_range(-jitter, jitter)
				cache[k] = f
			v2[i] = v * f
		verts = v2
	var tri_count: int = idx.size() / 3 if idx.size() > 0 else count / 3
	for t in tri_count:
		var i0: int = idx[t * 3] if idx.size() > 0 else t * 3
		var i1: int = idx[t * 3 + 1] if idx.size() > 0 else t * 3 + 1
		var i2: int = idx[t * 3 + 2] if idx.size() > 0 else t * 3 + 2
		var a: Vector3 = xform * verts[i0]
		var b: Vector3 = xform * verts[i1]
		var c: Vector3 = xform * verts[i2]
		var n: Vector3 = (b - a).cross(c - a)
		if n.length_squared() < 0.0000001:
			continue
		n = n.normalized()
		var fc: Vector3 = (a + b + c) / 3.0
		if n.dot(fc - xform.origin) < 0.0:
			n = -n
		var f: float = 1.0 + rng.randf_range(-variation, variation)
		var col := Color(color.r * f, color.g * f, color.b * f, ao)
		_set_vertex(st, a, n, col)
		_set_vertex(st, b, n, col)
		_set_vertex(st, c, n, col)

func _add_box(key: String, center: Vector3, size: Vector3, color: Color, rot_y: float = 0.0,
		ao: float = 1.0, rim_base: float = 0.0) -> void:
	var m := BoxMesh.new()
	m.size = size
	var b := Basis(Vector3.UP, rot_y)
	_add_primitive(key, m, Transform3D(b, center), color, ao, rim_base, 0.05)

func _add_cyl(key: String, a: Vector3, b: Vector3, r0: float, r1: float, color: Color,
		radial: int = 6, ao: float = 1.0, rim_base: float = 0.0) -> void:
	var d: Vector3 = b - a
	var l: float = d.length()
	if l < 0.0001:
		return
	var m := CylinderMesh.new()
	m.top_radius = r1
	m.bottom_radius = r0
	m.height = l
	m.radial_segments = radial
	m.rings = 1
	var q := Quaternion(Vector3.UP, d.normalized())
	_add_primitive(key, m, Transform3D(Basis(q), (a + b) * 0.5), color, ao, rim_base, 0.05)

func _add_sphere(key: String, center: Vector3, radius: float, color: Color, ao: float = 1.0,
		rim_base: float = 0.0, scale_y: float = 1.0, seg: int = 6) -> void:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = seg
	m.rings = maxi(3, seg / 2)
	var s := Vector3(1.0, scale_y, 1.0)
	_add_primitive(key, m, Transform3D(Basis().scaled(s), center), color, ao, rim_base, 0.08)

func _commit_builder(key: String, parent: Node3D, node_name: String, rim_base: float = 0.0) -> MeshInstance3D:
	var st: SurfaceTool = builders[key]
	builders.erase(key)
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = _lit_material(rim_base)
	base_rim[mi.material_override] = rim_base
	materials.append(mi.material_override)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mi)
	return mi

func _commit_mesh(key: String) -> ArrayMesh:
	var st: SurfaceTool = builders[key]
	builders.erase(key)
	return st.commit()

func _rim_for_key(kn: String) -> float:
	if kn.contains("wood") or kn.contains("rope") or kn == "lamp-post" or kn == "lantern-frame":
		return 0.7
	return 0.0

func _commit_all_builders() -> void:
	var keys: Array = builders.keys()
	for key in keys:
		var kn: String = str(key)
		if kn.begins_with("traveler-"):  # 角色单独提交
			builders.erase(kn)
			continue
		var mi := _commit_builder(kn, self, kn, _rim_for_key(kn))
		mi.name = kn

# ---------------------------------------------------------------- 地形 / 水体

func _build_occluders() -> void:
	occluders.clear()
	for t in TREE_DEFS:
		occluders.append({"x": float(t[0]), "z": float(t[1]), "r": 0.85 * float(t[2]), "s": 0.75})
	for b in BUSH_DEFS:
		occluders.append({"x": float(b[0]), "z": float(b[1]), "r": 0.55 * float(b[2]), "s": 0.5})
	for r in ROCK_DEFS:
		occluders.append({"x": float(r[0]), "z": float(r[1]), "r": maxf(0.5, float(r[2]) * 1.25), "s": 0.55})
	for sx in STONE_X:
		occluders.append({"x": float(sx), "z": STONE_Z, "r": 0.72, "s": 0.45})
	for px in [-3.0, 3.0]:
		for dz in [0.16, 1.84]:
			occluders.append({"x": px, "z": BRIDGE_Z - 1.0 + dz, "r": 0.5, "s": 0.8})
	occluders.append({"x": LAMP_X, "z": LAMP_Z, "r": 0.45, "s": 0.7})
	for key in ["bridge", "camp"]:
		var lp: Vector2 = (GD.LAMP_SPOTS[key] as Dictionary)["pos"]
		occluders.append({"x": lp.x, "z": lp.y, "r": 0.45, "s": 0.7})
	occluders.append({"x": GD.STOVE_POS.x, "z": GD.STOVE_POS.y, "r": 0.75, "s": 0.65})
	occluders.append({"x": GD.CAMP_POS.x, "z": GD.CAMP_POS.y, "r": 1.55, "s": 0.35})
	occluders.append({"x": GD.SIGN_POS.x, "z": GD.SIGN_POS.y, "r": 0.40, "s": 0.6})

func _baked_ao(x: float, z: float) -> float:
	var occ: float = 0.0
	for o in occluders:
		var dx: float = x - float(o["x"])
		var dz: float = z - float(o["z"])
		var d: float = sqrt(dx * dx + dz * dz)
		var rr: float = float(o["r"])
		if d >= rr:
			continue
		var v: float = 1.0 - d / rr
		occ = maxf(occ, v * v * float(o["s"]))
	return clampf(1.0 - occ, 0.28, 1.0)

func _build_ground() -> void:
	for sign in [-1.0, 1.0]:
		var nx: int = 26
		var nz: int = 52
		for ix in nx:
			for iz in nz:
				var x0: float = sign * 2.0 + sign * (13.0 * float(ix) / float(nx))
				var x1: float = sign * 2.0 + sign * (13.0 * float(ix + 1) / float(nx))
				var z0: float = -26.0 + 46.0 * float(iz) / float(nz)
				var z1: float = -26.0 + 46.0 * float(iz + 1) / float(nz)
				var p00 := Vector3(x0, height_at(x0, z0), z0)
				var p10 := Vector3(x1, height_at(x1, z1), z0)
				var p11 := Vector3(x1, height_at(x1, z1), z1)
				var p01 := Vector3(x0, height_at(x0, z1), z1)
				# 用真实高度重算四角，避免 p10 写错 z 的笔误
				p10 = Vector3(x1, height_at(x1, z0), z0)
				var tri := [[p00, p11, p10], [p00, p01, p11]]
				for tt in tri:
					var a: Vector3 = tt[0]
					var b: Vector3 = tt[1]
					var c: Vector3 = tt[2]
					var cx: float = (a.x + b.x + c.x) / 3.0
					var cz: float = (a.z + b.z + c.z) / 3.0
					var cy: float = (a.y + b.y + c.y) / 3.0
					var hx: float = height_at(cx + 0.3, cz) - height_at(cx - 0.3, cz)
					var hz: float = height_at(cx, cz + 0.3) - height_at(cx, cz - 0.3)
					var slope: float = sqrt(hx * hx + hz * hz) / 0.6
					var hex: int = 0x5f7244
					if cy < 0.34:
						hex = 0xb3a078
					elif slope > 0.55:
						hex = 0x74604a
					elif sin(cx * 1.3 + cz * 0.7) > 0.35:
						hex = 0x4f6338
					var cc: Color = _col(hex)
					var f: float = 0.9 + rng.randf() * 0.18
					var ao: float = _baked_ao(cx, cz)
					_tri_up(_builder("banks", 0.0), a, b, c, _with_var(cc, f), ao)
	# 河床
	var bed: SurfaceTool = _builder("bed", 0.0)
	var bx: int = 4
	var bz: int = 46
	for ix in bx:
		for iz in bz:
			var x0: float = -2.4 + 4.8 * float(ix) / float(bx)
			var x1: float = -2.4 + 4.8 * float(ix + 1) / float(bx)
			var z0: float = -26.0 + 46.0 * float(iz) / float(bz)
			var z1: float = -26.0 + 46.0 * float(iz + 1) / float(bz)
			var a := Vector3(x0, -0.38, z0)
			var b := Vector3(x1, -0.38, z0)
			var c := Vector3(x1, -0.38, z1)
			var d := Vector3(x0, -0.38, z1)
			var cc: Color = _with_var(_col(0x3f5a52), 0.96)
			_tri_up(bed, a, c, b, cc, 1.0)
			_tri_up(bed, a, d, c, cc, 1.0)

func _build_water() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx: int = 14
	var nz: int = 60
	for ix in nx:
		for iz in nz:
			var x0: float = -2.2 + 4.4 * float(ix) / float(nx)
			var x1: float = -2.2 + 4.4 * float(ix + 1) / float(nx)
			var z0: float = -26.0 + 46.0 * float(iz) / float(nz)
			var z1: float = -26.0 + 46.0 * float(iz + 1) / float(nz)
			var a := Vector3(x0, 0.0, z0)
			var b := Vector3(x1, 0.0, z0)
			var c := Vector3(x1, 0.0, z1)
			var d := Vector3(x0, 0.0, z1)
			var col := Color(1, 1, 1, 1)
			for v in [[a, c, b], [a, d, c]]:
				_set_vertex(st, v[0], Vector3.UP, col)
				_set_vertex(st, v[1], Vector3.UP, col)
				_set_vertex(st, v[2], Vector3.UP, col)
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://shaders/water.gdshader") as Shader
	water = MeshInstance3D.new()
	water.name = "Water"
	water.mesh = st.commit()
	water.material_override = water_mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(water)

	# 瀑布
	var fm := PlaneMesh.new()
	fm.size = Vector2(4.0, 6.0)
	fm.subdivide_width = 1
	fm.subdivide_depth = 8
	fall_mat = ShaderMaterial.new()
	fall_mat.shader = load("res://shaders/waterfall.gdshader") as Shader
	waterfall = MeshInstance3D.new()
	waterfall.name = "Waterfall"
	waterfall.mesh = fm
	waterfall.material_override = fall_mat
	waterfall.position = Vector3(0.2, 3.0, -23.4)
	waterfall.rotation.x = -PI * 0.5
	waterfall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	waterfall.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(waterfall)

func _build_far_and_rocks() -> void:
	# 远景渡槽
	for px in [-7.4, -1.2, 5.0]:
		_add_box("far", Vector3(px, 2.7, -31.5), Vector3(1.7, 5.4, 1.4), _col(0x69757a))
	_add_box("far", Vector3(-1.2, 5.9, -31.5), Vector3(16.6, 1.25, 1.5), _col(0x5b686d))
	for i in 7:
		_add_box("far", Vector3(-8.8 + i * 2.6, 6.85, -31.45), Vector3(0.55, 0.5, 0.9), _col(0x748186))
	# 瀑布后崖壁
	var cliff_defs := [
		[-5.4, -24.9, 6.4, 5.2, 3.2, 0.0], [-2.4, -25.3, 2.4, 6.0, 2.8, 0.0],
		[2.9, -25.3, 2.8, 5.7, 2.8, 0.0], [6.3, -24.9, 6.0, 4.8, 3.2, 0.0],
		[-1.1, -27.3, 3.4, 6.6, 2.4, 0.0], [1.9, -27.3, 3.4, 6.2, 2.4, 0.0],
	]
	for cd in cliff_defs:
		_add_box("cliff", Vector3(float(cd[0]), float(cd[3]) * 0.5 - 0.35, float(cd[1])),
			Vector3(float(cd[2]), float(cd[3]), float(cd[4])), _col(0x5b686d), rng.randf_range(-0.09, 0.09))
	for i in 8:
		var x: float = -8.0 + i * 2.2 + rng.randf_range(-0.5, 0.5)
		_add_rock_at("cliff", Vector3(x, 4.6 + rng.randf() * 1.3, -25.6 - rng.randf() * 1.2),
			0.9 + rng.randf() * 0.7, 1.0, _col(0x6a757c), 0.18)
	# 瀑布口湿石
	for wd in [[-2.0, 0.5, -23.6, 1.0], [2.3, 0.4, -23.6, 0.9], [-1.2, 5.0, -23.7, 0.7], [1.7, 5.1, -23.7, 0.65]]:
		_add_rock_at("cliff", Vector3(float(wd[0]), float(wd[1]), float(wd[2])), float(wd[3]), 0.9, _col(0x6f7d80), 0.16)

	# 岩石
	var defs: Array = ROCK_DEFS.duplicate()
	for i in 22:
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var z: float = -18.0 + rng.randf() * 34.0
		var x: float = side * (2.15 + rng.randf() * 0.5)
		var r: float = 0.10 + rng.randf() * 0.20
		defs.append([x, z, r, r * 0.8])
	for rd in defs:
		var x: float = float(rd[0])
		var z: float = float(rd[1])
		var r: float = float(rd[2])
		var h: float = float(rd[3])
		var c: Color = _col(ROCK_TONES[rng.randi_range(0, ROCK_TONES.size() - 1)])
		_add_rock_at("rocks", Vector3(x, height_at(x, z) + h * 0.30, z), r, h / maxf(r, 0.01) * 0.8, c, 0.16)

func _add_rock_at(key: String, center: Vector3, radius: float, sy: float, color: Color, jitter: float) -> void:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 6
	m.rings = 3
	var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.0, sy, 1.0))
	var tr := Transform3D(b, center)
	_add_primitive(key, m, tr, color, 1.0, 0.0, 0.08, jitter)

func _build_trees() -> void:
	for t in TREE_DEFS:
		_tree_at(float(t[0]), float(t[1]), float(t[2]))
	for b in BUSH_DEFS:
		var x: float = float(b[0])
		var z: float = float(b[1])
		var s: float = float(b[2])
		var c: Color = _col(int(b[3]))
		_add_sphere("tree-leaves", Vector3(x, height_at(x, z) + s * 0.5, z), s, c, 1.0, 0.0, 0.8, 5)

func _tree_at(x: float, z: float, scale: float) -> void:
	var base: float = height_at(x, z) - 0.05
	var h: float = 2.5 * scale
	var top := Vector3(x + rng.randf_range(-0.15, 0.15), base + h, z + rng.randf_range(-0.15, 0.15))
	_add_cyl("tree-trunks", Vector3(x, base, z), top, 0.24 * scale, 0.11 * scale, _col(0x4b3828), 5)
	for b in 3:
		var a: float = rng.randf() * TAU
		var start := Vector3(x, base + h * (0.45 + float(b) * 0.13), z)
		var end := Vector3(
			x + cos(a) * (0.8 + rng.randf() * 0.5) * scale,
			start.y + (0.5 + rng.randf() * 0.4) * scale,
			z + sin(a) * (0.8 + rng.randf() * 0.5) * scale)
		_add_cyl("tree-trunks", start, end, 0.10 * scale, 0.045 * scale, _col(0x53402e), 4)
	var blobs: int = 6 + rng.randi_range(0, 2)
	for i in blobs:
		var a: float = rng.randf() * TAU
		var rr: float = (0.45 + rng.randf() * 0.55) * scale
		var c: Color = _col(LEAF_PALETTE[rng.randi_range(0, LEAF_PALETTE.size() - 1)])
		var p := Vector3(x + cos(a) * rr, base + h + rng.randf_range(-0.3, 0.6) * scale, z + sin(a) * rr)
		_add_sphere("tree-leaves", p, (0.65 + rng.randf() * 0.4) * scale, c, 1.0, 0.0, 0.78, 6)

func _build_bridge() -> void:
	for i in 20:
		var x: float = -4.0 + float(i) * 0.42
		var c: Color = _col(0x9a724c if i % 3 == 0 else 0x866044)
		_add_box("bridge-wood", Vector3(x, BRIDGE_DECK_Y + rng.randf_range(-0.01, 0.01), BRIDGE_Z),
			Vector3(0.36, 0.09, 2.0), c, rng.randf_range(-0.01, 0.01))
	for dz in [0.16, 1.84]:
		_add_box("bridge-wood", Vector3(0.0, BRIDGE_DECK_Y - 0.14, BRIDGE_Z - 1.0 + float(dz)),
			Vector3(8.6, 0.16, 0.17), _col(0x704c30))
	var post_tops: Array[Vector3] = []
	for px in [-3.0, 3.0]:
		for dz in [0.16, 1.84]:
			var pz: float = BRIDGE_Z - 1.0 + float(dz)
			var base: float = height_at(px, pz) - 0.25
			var top: float = BRIDGE_DECK_Y + 1.02
			_add_box("bridge-wood", Vector3(px, (top + base) * 0.5, pz), Vector3(0.16, top - base, 0.16), _col(0x6a4830))
			post_tops.append(Vector3(px, top, pz))
			_add_cyl("bridge-wood", Vector3(px, base + 0.35, pz), Vector3(px * 0.86, BRIDGE_DECK_Y - 0.10, pz),
				0.05, 0.05, _col(0x5a3c26), 4)
	# 绳
	for dz in [0.16, 1.84]:
		var pz2: float = BRIDGE_Z - 1.0 + float(dz)
		var pts: Array[Vector3] = []
		for k in 5:
			var x: float = -3.0 + 1.5 * float(k)
			var y: float = BRIDGE_DECK_Y + 1.0 - (1.0 if k == 0 or k == 4 else (0.06 + (0.12 if k == 2 else 0.0)))
			pts.append(Vector3(x, y, pz2))
		for k in 4:
			_add_cyl("bridge-rope", pts[k], pts[k + 1], 0.032, 0.032, _col(0xbfa77f), 4)
		for px in [-2.2, -0.8, 0.8, 2.2]:
			var y2: float = BRIDGE_DECK_Y + 0.94 - cos((px / 3.0) * PI * 0.5) * 0.10
			_add_cyl("bridge-rope", Vector3(px, y2 - 0.75, pz2), Vector3(px, y2, pz2), 0.018, 0.018, _col(0xa8906d), 4)

func _build_stones() -> void:
	var st: SurfaceTool = _builder("stepping-stones", 0.0)
	for i in STONE_X.size():
		var x: float = STONE_X[i]
		var r: float = 0.51 + float(i % 3) * 0.035
		var m := CylinderMesh.new()
		m.top_radius = r
		m.bottom_radius = r * 1.1
		m.height = 0.36
		m.radial_segments = 6
		var tr := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.0, 1.0, 0.72 + 0.1 * float(i % 2))), Vector3(x, 0.16, STONE_Z))
		var c: Color = _col(0xb7ae94 if i % 2 == 0 else 0xa9a68f)
		_add_primitive("stepping-stones", m, tr, c, 1.0, 0.0, 0.05)
		stones.append(Vector3(x, 0.34, STONE_Z))

# ---------------------------------------------------------------- 灯笼 / 角色

var glass_mat: ShaderMaterial
var core_mat: ShaderMaterial

func _build_lamp() -> void:
	# 三盏灯位：渡口沿用 T-20261205-001 的既有吊灯；桥头/营地为新增同款灯柱。
	lamps.clear()
	for key in ["ferry", "bridge", "camp"]:
		var p: Vector2 = (GD.LAMP_SPOTS[key] as Dictionary)["pos"]
		lamps[key] = _build_lamp_at(key, p.x, p.y)
	var ferry: Dictionary = lamps["ferry"]
	lantern = ferry["root"]
	lantern_glass = ferry["glass"]
	lantern_core = ferry["core"]
	lantern_halo = ferry["halo"]
	lantern_light = ferry["light"]
	glass_mat = ferry["glass_mat"]
	core_mat = ferry["core_mat"]
	halo_mat = ferry["halo_mat"]
	_refresh_lamp_visuals()

func _build_lamp_at(key: String, x: float, z: float) -> Dictionary:
	var base: float = height_at(x, z)
	var top: float = base + 2.35
	var post_key := "lamp-post-" + key
	_add_cyl(post_key, Vector3(x, base, z), Vector3(x, top, z), 0.10, 0.075, _col(0x5a402a), 6)
	_add_box(post_key, Vector3(x - 0.4, top - 0.05, z), Vector3(0.8, 0.09, 0.09), _col(0x5a402a))
	_add_cyl(post_key, Vector3(x, top - 0.45, z), Vector3(x - 0.52, top - 0.02, z), 0.035, 0.035, _col(0x4e3624), 4)
	_commit_builder(post_key, self, "LampPost_" + key, 0.7)

	var root := Node3D.new()
	root.name = "Lantern" if key == "ferry" else "Lantern_" + key
	root.position = Vector3(x - 0.78, top - 0.10, z)
	add_child(root)

	var frame_key := "lantern-frame-" + key
	_add_cyl(frame_key, Vector3(0, 0, 0), Vector3(0, -0.22, 0), 0.014, 0.014, _col(0x3d3228), 4)
	var cap := CylinderMesh.new()
	cap.top_radius = 0.0
	cap.bottom_radius = 0.22
	cap.height = 0.12
	cap.radial_segments = 6
	_add_primitive(frame_key, cap, Transform3D(Basis(), Vector3(0, -0.25, 0)), _col(0x3d3228), 1.0, 1.0)
	var bottom := CylinderMesh.new()
	bottom.top_radius = 0.16
	bottom.bottom_radius = 0.19
	bottom.height = 0.06
	bottom.radial_segments = 6
	_add_primitive(frame_key, bottom, Transform3D(Basis(), Vector3(0, -0.66, 0)), _col(0x3d3228), 1.0, 1.0)
	for a in [0.0, PI * 0.5, PI, PI * 1.5]:
		var bar := BoxMesh.new()
		bar.size = Vector3(0.022, 0.38, 0.022)
		_add_primitive(frame_key, bar, Transform3D(Basis(), Vector3(cos(a) * 0.165, -0.47, sin(a) * 0.165)), _col(0x3d3228), 1.0, 1.0)
	for y in [-0.31, -0.48, -0.65]:
		var tor := TorusMesh.new()
		tor.inner_radius = 0.146
		tor.outer_radius = 0.17
		tor.rings = 12
		tor.ring_segments = 6
		_add_primitive(frame_key, tor, Transform3D(Basis(), Vector3(0, y, 0)), _col(0x3d3228), 1.0, 1.0)
	_commit_builder(frame_key, root, "LanternFrame", 1.0)

	var gmesh := CylinderMesh.new()
	gmesh.top_radius = 0.145
	gmesh.bottom_radius = 0.155
	gmesh.height = 0.34
	gmesh.radial_segments = 6
	var gm := ShaderMaterial.new()
	gm.shader = load("res://shaders/lantern_glass.gdshader") as Shader
	gm.set_shader_parameter("glow_color", Color(1.0, 0.62, 0.25))
	gm.set_shader_parameter("emission", 0.12)
	gm.set_shader_parameter("alpha", 0.72)
	var glass := MeshInstance3D.new()
	glass.name = "LanternGlass"
	glass.mesh = gmesh
	glass.material_override = gm
	glass.position = Vector3(0, -0.48, 0)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glass)

	var cmesh := CylinderMesh.new()
	cmesh.top_radius = 0.07
	cmesh.bottom_radius = 0.07
	cmesh.height = 0.20
	cmesh.radial_segments = 6
	var cm := ShaderMaterial.new()
	cm.shader = load("res://shaders/lantern_glass.gdshader") as Shader
	cm.set_shader_parameter("glow_color", Color(1.0, 0.78, 0.38))
	cm.set_shader_parameter("emission", 0.35)
	cm.set_shader_parameter("alpha", 1.0)
	var core := MeshInstance3D.new()
	core.name = "LanternCore"
	core.mesh = cmesh
	core.material_override = cm
	core.position = Vector3(0, -0.50, 0)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(core)

	var hm := ShaderMaterial.new()
	hm.shader = load("res://shaders/halo.gdshader") as Shader
	hm.set_shader_parameter("color", Color(1.0, 0.62, 0.24))
	hm.set_shader_parameter("strength", 0.65)
	var q := SphereMesh.new()
	q.radius = 0.48
	q.height = 0.96
	q.radial_segments = 24
	q.rings = 16
	var halo := MeshInstance3D.new()
	halo.name = "LanternHalo"
	halo.mesh = q
	halo.material_override = hm
	halo.position = Vector3(0, -0.48, 0)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.visible = false
	root.add_child(halo)

	var light := OmniLight3D.new()
	light.name = "LanternLight"
	light.light_color = Color(1.0, 0.70, 0.36)
	light.light_energy = 0.0
	light.omni_range = 9.0
	light.omni_attenuation = 2.0
	light.shadow_enabled = false
	light.position = Vector3(0, -0.47, 0)
	root.add_child(light)

	return {
		"key": key, "root": root, "glass": glass, "core": core, "halo": halo, "light": light,
		"glass_mat": gm, "core_mat": cm, "halo_mat": hm,
		"post_base": Vector3(x, base, z), "lit": false,
	}

func set_lamp_lit(key: String, on: bool) -> void:
	if not lamps.has(key):
		return
	lamps[key]["lit"] = on
	_refresh_lamp_visuals()

func lit_lamp_key() -> String:
	for key in lamps.keys():
		if bool(lamps[key]["lit"]):
			return str(key)
	return ""

func _refresh_lamp_visuals() -> void:
	for key in lamps.keys():
		var e: Dictionary = lamps[key]
		var on: bool = bool(e["lit"])
		(e["glass_mat"] as ShaderMaterial).set_shader_parameter("emission", 1.35 if on else 0.12)
		(e["core_mat"] as ShaderMaterial).set_shader_parameter("emission", 2.80 if on else 0.35)
		(e["halo"] as MeshInstance3D).visible = on and bloom_on
		(e["halo"] as MeshInstance3D).scale = Vector3.ONE * (1.16 if on else 1.0)
		(e["halo_mat"] as ShaderMaterial).set_shader_parameter("strength", 0.80 if on else 0.0)
		(e["light"] as OmniLight3D).light_energy = 7.0 if on else 0.0

func set_bloom_layer(on: bool, strength: float) -> void:
	bloom_on = on
	for key in lamps.keys():
		if not bool(lamps[key]["lit"]):
			continue
		var hm: ShaderMaterial = lamps[key]["halo_mat"]
		hm.set_shader_parameter("strength", 0.55 + clampf(strength, 0.0, 1.8) * 0.30)
	_refresh_lamp_visuals()

func _build_traveler() -> void:
	traveler = Node3D.new()
	traveler.name = "Traveler"
	traveler_home = Vector3(GD.PLAYER_START.x, height_at(GD.PLAYER_START.x, GD.PLAYER_START.y) + 0.02, GD.PLAYER_START.y)
	traveler.position = traveler_home
	traveler.rotation.y = 0.0
	add_child(traveler)

	var skin: Color = _col(0xe8bb8e)
	var coat: Color = _col(0xd6a63f)
	var coat_dark: Color = _col(0x8d6c34)
	var scarf: Color = _col(0x4f8f8a)
	var hat: Color = _col(0x6d8a4f)
	var boot: Color = _col(0x4a3a2c)
	var pack: Color = _col(0x9d5a3a)
	var eye: Color = _col(0x2a211b)

	_add_cyl("traveler-body", Vector3(0, 0.38, 0), Vector3(0, 0.94, 0), 0.24, 0.155, coat, 7)
	_add_cyl("traveler-body", Vector3(0, 0.38, 0), Vector3(0, 0.50, 0), 0.26, 0.235, coat_dark, 7)
	_add_sphere("traveler-body", Vector3(0, 1.04, 0), 0.205, skin, 1.0, 1.0, 1.0, 10)
	_add_cyl("traveler-body", Vector3(0, 0.83, 0), Vector3(0, 0.92, 0), 0.22, 0.20, scarf, 8)
	_add_box("traveler-body", Vector3(0.13, 0.75, -0.13), Vector3(0.11, 0.25, 0.055), scarf, 0.2)
	_add_cyl("traveler-body", Vector3(0, 1.156, 0), Vector3(0, 1.184, 0), 0.33, 0.33, hat, 9)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.17
	cone.height = 0.16
	cone.radial_segments = 8
	_add_primitive("traveler-body", cone, Transform3D(Basis(), Vector3(0, 1.26, 0)), hat, 1.0, 1.0)
	_add_sphere("traveler-body", Vector3(-0.066, 1.065, 0.188), 0.024, eye, 1.0, 1.0, 1.0, 5)
	_add_sphere("traveler-body", Vector3(0.066, 1.065, 0.188), 0.024, eye, 1.0, 1.0, 1.0, 5)
	_add_box("traveler-body", Vector3(0, 0.72, -0.21), Vector3(0.26, 0.30, 0.16), pack)
	_add_box("traveler-body", Vector3(-0.12, 0.75, 0.14), Vector3(0.05, 0.34, 0.02), coat_dark, 0.0)
	_add_box("traveler-body", Vector3(0.12, 0.75, 0.14), Vector3(0.05, 0.34, 0.02), coat_dark, 0.0)
	traveler_body = _commit_builder("traveler-body", traveler, "TravelerBody", 1.0)

	arm_l = Node3D.new()
	arm_l.name = "ArmL"
	arm_l.position = Vector3(-0.235, 0.83, 0)
	traveler.add_child(arm_l)
	_add_cyl("traveler-arm-l", Vector3.ZERO, Vector3(0, -0.34, 0), 0.055, 0.055, coat, 5)
	_add_sphere("traveler-arm-l", Vector3(0, -0.36, 0), 0.055, skin, 1.0, 1.0, 1.0, 5)
	_commit_builder("traveler-arm-l", arm_l, "ArmLMesh", 1.0)
	arm_r = Node3D.new()
	arm_r.name = "ArmR"
	arm_r.position = Vector3(0.235, 0.83, 0)
	traveler.add_child(arm_r)
	_add_cyl("traveler-arm-r", Vector3.ZERO, Vector3(0, -0.34, 0), 0.055, 0.055, coat, 5)
	_add_sphere("traveler-arm-r", Vector3(0, -0.36, 0), 0.055, skin, 1.0, 1.0, 1.0, 5)
	_commit_builder("traveler-arm-r", arm_r, "ArmRMesh", 1.0)

	leg_l = Node3D.new()
	leg_l.name = "LegL"
	leg_l.position = Vector3(-0.10, 0.44, 0)
	traveler.add_child(leg_l)
	_add_cyl("traveler-leg-l", Vector3.ZERO, Vector3(0, -0.32, 0), 0.058, 0.05, boot, 5)
	_add_box("traveler-leg-l", Vector3(0, -0.34, 0.035), Vector3(0.12, 0.09, 0.20), boot)
	_commit_builder("traveler-leg-l", leg_l, "LegLMesh", 1.0)
	leg_r = Node3D.new()
	leg_r.name = "LegR"
	leg_r.position = Vector3(0.10, 0.44, 0)
	traveler.add_child(leg_r)
	_add_cyl("traveler-leg-r", Vector3.ZERO, Vector3(0, -0.32, 0), 0.058, 0.05, boot, 5)
	_add_box("traveler-leg-r", Vector3(0, -0.34, 0.035), Vector3(0.12, 0.09, 0.20), boot)
	_commit_builder("traveler-leg-r", leg_r, "LegRMesh", 1.0)

	# 提灯（黄昏挂灯前可见）：小灯笼 + 加法光晕，挂在右手侧
	hand_lantern = Node3D.new()
	hand_lantern.name = "HandLantern"
	hand_lantern.position = Vector3(0.33, 0.58, 0.17)
	traveler.add_child(hand_lantern)
	var hq := SphereMesh.new()
	hq.radius = 0.075
	hq.height = 0.15
	hq.radial_segments = 8
	hq.rings = 6
	var hcore := MeshInstance3D.new()
	hcore.name = "HandLanternCore"
	hcore.mesh = hq
	var hcm := ShaderMaterial.new()
	hcm.shader = load("res://shaders/lantern_glass.gdshader") as Shader
	hcm.set_shader_parameter("glow_color", Color(1.0, 0.78, 0.38))
	hcm.set_shader_parameter("emission", 1.8)
	hcm.set_shader_parameter("alpha", 1.0)
	hcore.material_override = hcm
	hcore.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hand_lantern.add_child(hcore)
	var hhq := SphereMesh.new()
	hhq.radius = 0.20
	hhq.height = 0.40
	hhq.radial_segments = 16
	hhq.rings = 12
	hand_halo = MeshInstance3D.new()
	hand_halo.name = "HandLanternHalo"
	hand_halo.mesh = hhq
	var hhm := ShaderMaterial.new()
	hhm.shader = load("res://shaders/halo.gdshader") as Shader
	hhm.set_shader_parameter("color", Color(1.0, 0.64, 0.28))
	hhm.set_shader_parameter("strength", 0.55)
	hand_halo.material_override = hhm
	hand_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hand_lantern.add_child(hand_halo)
	hand_lantern.visible = false

# ---------------------------------------------------------------- 草 / 花 / 萤火

func _tri_any(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	if n.length_squared() < 0.0000001:
		return
	n = n.normalized()
	_set_vertex(st, a, n, color)
	_set_vertex(st, b, n, color)
	_set_vertex(st, c, n, color)

func _build_grass_and_flowers() -> void:
	var st: SurfaceTool = _builder("grass-blade", 0.0)
	for b in 3:
		var a: float = (float(b) / 3.0) * TAU + 0.35
		var dx: float = cos(a)
		var dz: float = sin(a)
		var px: float = -dz
		var pz: float = dx
		var h: float = 0.33 + float(b) * 0.035
		var bw: float = 0.028
		var tw: float = 0.009
		var lean: float = 0.055
		var v0 := Vector3(-px * bw, 0.0, -pz * bw)
		var v1 := Vector3(px * bw, 0.0, pz * bw)
		var v2 := Vector3(dx * lean + px * tw, h, dz * lean + pz * tw)
		var v3 := Vector3(dx * lean - px * tw, h, dz * lean - pz * tw)
		var white := Color(1, 1, 1, 1)
		_tri_any(st, v0, v1, v2, white)
		_tri_any(st, v0, v2, v3, white)
	var blade_mesh: ArrayMesh = _commit_mesh("grass-blade")

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = blade_mesh
	var count: int = 2600
	mm.instance_count = count
	grass_mat = ShaderMaterial.new()
	grass_mat.shader = load("res://shaders/grass.gdshader") as Shader
	var gi: int = 0
	var guard: int = 0
	while gi < count and guard < count * 8:
		guard += 1
		var x: float = rng.randf_range(-10.5, 10.5)
		var z: float = rng.randf_range(-14.0, 16.0)
		if absf(x) < 2.35:
			continue
		if absf(x) < 3.2 and z > 4.5 and z < 9.2:
			continue
		var y: float = height_at(x, z)
		var s: float = rng.randf_range(0.6, 1.3)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.75, 1.35), s))
		mm.set_instance_transform(gi, Transform3D(basis, Vector3(x, y - 0.02, z)))
		var hc := Color.from_hsv(0.22 + rng.randf() * 0.08, 0.28 + rng.randf() * 0.16, 0.15 + rng.randf() * 0.10)
		mm.set_instance_color(gi, hc)
		gi += 1
	mm.visible_instance_count = gi
	grass = MultiMeshInstance3D.new()
	grass.name = "Grass"
	grass.multimesh = mm
	grass.material_override = grass_mat
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grass.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(grass)

	# 花
	var fm := SphereMesh.new()
	fm.radius = 0.038
	fm.height = 0.076
	fm.radial_segments = 5
	fm.rings = 3
	var fst: SurfaceTool = _builder("flower-blob", 0.0)
	_add_primitive("flower-blob", fm, Transform3D(), Color(1, 1, 1, 1), 1.0, 0.0, 0.0)
	var flower_mesh: ArrayMesh = _commit_mesh("flower-blob")
	var fmm := MultiMesh.new()
	fmm.transform_format = MultiMesh.TRANSFORM_3D
	fmm.use_colors = true
	fmm.mesh = flower_mesh
	fmm.instance_count = 90
	var flower_mat := _lit_material(0.0)
	materials.append(flower_mat)
	for i in 90:
		var x: float = rng.randf_range(-9.5, 9.5)
		var z: float = rng.randf_range(-12.0, 15.0)
		if absf(x) < 2.5:
			x += 3.0 * signf(x) if x != 0.0 else 3.0
		var y: float = height_at(x, z) + rng.randf_range(0.14, 0.26)
		var s: float = rng.randf_range(0.55, 1.15)
		fmm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s, s)), Vector3(x, y, z)))
		fmm.set_instance_color(i, _col(FLOWER_TONES[rng.randi_range(0, FLOWER_TONES.size() - 1)]))
	flowers = MultiMeshInstance3D.new()
	flowers.name = "Flowers"
	flowers.multimesh = fmm
	flowers.material_override = flower_mat
	flowers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flowers.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(flowers)

func _build_fireflies() -> void:
	soft_tex = _radial_texture(32, 1.6)
	var p := CPUParticles3D.new()
	p.name = "Fireflies"
	p.amount = 26
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 3.0
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.04
	p.initial_velocity_max = 0.20
	p.scale_amount_min = 0.35
	p.scale_amount_max = 0.9
	p.color = Color(1.0, 0.62, 0.30, 0.75)
	var q := QuadMesh.new()
	q.size = Vector2(0.10, 0.10)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = soft_tex
	m.albedo_color = Color(1.0, 0.62, 0.30, 0.75)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	p.mesh = q
	p.position = Vector3(1.2, 1.4, 5.8)
	p.visible = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	fireflies = p

# ---------------------------------------------------------------- 投影影 / 接触 AO

var shadow_on := false
var ao_on := false
var last_sun_dir := Vector3(0.35, 0.55, -0.5)
var _shadow_sun := Vector3(99.0, 99.0, 99.0)
var ao_radius := 0.45
var ao_base_specs: Array[Dictionary] = []
var shadow_specs: Array[Dictionary] = []
var shadow_root: Node3D
var shadow_full: MeshInstance3D
var shadow_lite: MeshInstance3D
var char_shadow: MeshInstance3D
var shadow_mat: ShaderMaterial
var char_shadow_mat: ShaderMaterial
var ao_field: MultiMeshInstance3D
var ao_mat: ShaderMaterial
var shadow_tex: ImageTexture
var soft_tex: ImageTexture

func _radial_texture(size: int, power: float) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := float(size - 1) * 0.5
	for y in size:
		for x in size:
			var dx: float = (float(x) - c) / c
			var dy: float = (float(y) - c) / c
			var d: float = sqrt(dx * dx + dy * dy)
			var a: float = pow(clampf(1.0 - d, 0.0, 1.0), power)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)

func _make_decal_quad() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var verts := [
		Vector3(-0.5, 0.0, -0.5), Vector3(0.5, 0.0, -0.5),
		Vector3(0.5, 0.0, 0.5), Vector3(-0.5, 0.0, 0.5),
	]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for idx in [[0, 2, 1], [0, 3, 2]]:
		for k in idx:
			st.set_uv(uvs[k])
			st.set_normal(Vector3.UP)
			st.set_color(Color(1, 1, 1, 1))
			st.add_vertex(verts[k])
	return st.commit()

func _shadow_spec(base: Vector3, width: float, height: float, kind: String, opacity: float,
		length_mul: float = 1.25) -> void:
	shadow_specs.append({
		"base": base, "width": width, "height": height, "kind": kind,
		"opacity": opacity, "length_mul": length_mul,
	})

func _build_decals() -> void:
	shadow_tex = _radial_texture(64, 1.35)

	# 太阳投影影：沿太阳反方向、贴合地形/水面的条带
	for t in TREE_DEFS:
		var x: float = float(t[0])
		var z: float = float(t[1])
		var sc: float = float(t[2])
		_shadow_spec(Vector3(x, height_at(x, z) + 0.03, z), 1.15 * sc, 2.6 * sc + 0.4, "tree", 0.70)
	for b in BUSH_DEFS:
		var x: float = float(b[0])
		var z: float = float(b[1])
		var sc: float = float(b[2])
		_shadow_spec(Vector3(x, height_at(x, z) + 0.03, z), 0.9 * sc, 1.3 * sc, "bush", 0.52)
	for r in ROCK_DEFS:
		var x: float = float(r[0])
		var z: float = float(r[1])
		var rr: float = float(r[2])
		var hh: float = float(r[3])
		_shadow_spec(Vector3(x, height_at(x, z) + 0.03, z), rr * 1.45, hh * 1.4, "rock", 0.55)
	for sx in STONE_X:
		_shadow_spec(Vector3(float(sx), 0.035, STONE_Z), 0.62, 0.4, "stone", 0.45, 1.1)
	for px in [-3.0, 3.0]:
		for dz in [0.16, 1.84]:
			var pz: float = BRIDGE_Z - 1.0 + float(dz)
			_shadow_spec(Vector3(px, height_at(px, pz) + 0.03, pz), 0.30, 2.4, "bridge", 0.68, 1.1)
	_shadow_spec(Vector3(0.0, 0.05, BRIDGE_Z), 1.35, 1.15, "bridge", 0.55, 1.0)
	_shadow_spec(Vector3(LAMP_X, height_at(LAMP_X, LAMP_Z) + 0.03, LAMP_Z), 0.38, 2.4, "lamp", 0.62)
	for key in ["bridge", "camp"]:
		var lp: Vector2 = (GD.LAMP_SPOTS[key] as Dictionary)["pos"]
		_shadow_spec(Vector3(lp.x, height_at(lp.x, lp.y) + 0.03, lp.y), 0.38, 2.4, "lamp", 0.62)
	_shadow_spec(Vector3(GD.CAMP_POS.x, height_at(GD.CAMP_POS.x, GD.CAMP_POS.y) + 0.03, GD.CAMP_POS.y), 2.4, 2.0, "camp", 0.42)
	_shadow_spec(Vector3(GD.STOVE_POS.x, height_at(GD.STOVE_POS.x, GD.STOVE_POS.y) + 0.03, GD.STOVE_POS.y), 0.8, 0.6, "stove", 0.5)
	_shadow_spec(Vector3(0.0, 0.04, STONE_Z), 0.55, 1.25, "char", 0.72, 1.2)

	shadow_mat = ShaderMaterial.new()
	shadow_mat.shader = load("res://shaders/shadow_strip.gdshader") as Shader
	shadow_mat.set_shader_parameter("decal_color", Color(0.015, 0.025, 0.035, 0.80))
	shadow_mat.set_shader_parameter("opacity", 1.0)
	shadow_root = Node3D.new()
	shadow_root.name = "SunShadows"
	shadow_root.visible = false
	add_child(shadow_root)
	shadow_full = _build_shadow_strips(_filter_shadow_specs(false), "ShadowFull")
	shadow_lite = _build_shadow_strips(_filter_shadow_specs(true), "ShadowLow")
	shadow_root.add_child(shadow_full)
	shadow_root.add_child(shadow_lite)

	char_shadow_mat = ShaderMaterial.new()
	char_shadow_mat.shader = load("res://shaders/decal.gdshader") as Shader
	char_shadow_mat.set_shader_parameter("decal_color", Color(0.015, 0.025, 0.035, 0.68))
	char_shadow_mat.set_shader_parameter("opacity", 1.0)
	char_shadow = MeshInstance3D.new()
	char_shadow.name = "CharacterShadow"
	char_shadow.mesh = _make_decal_quad()
	char_shadow.material_override = char_shadow_mat
	char_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	char_shadow.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	shadow_root.add_child(char_shadow)

	# 接触 AO：每个接地物一圈小暗斑
	ao_base_specs.clear()
	for o in occluders:
		var x: float = float(o["x"])
		var z: float = float(o["z"])
		var y: float = 0.055
		if absf(x) > 2.2:
			y = height_at(x, z) + 0.07
		ao_base_specs.append({"base": Vector3(x, y, z), "r": maxf(0.34, float(o["r"]) * 1.45)})
	ao_mat = ShaderMaterial.new()
	ao_mat.shader = load("res://shaders/decal.gdshader") as Shader
	ao_mat.set_shader_parameter("decal_color", Color(0.006, 0.012, 0.016, 0.92))
	ao_mat.set_shader_parameter("opacity", 1.0)
	ao_field = MultiMeshInstance3D.new()
	ao_field.name = "ContactAO"
	ao_field.material_override = ao_mat
	ao_field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ao_field.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	ao_field.visible = false
	add_child(ao_field)
	ao_field.set_meta("quad_mesh", _make_decal_quad())
	_rebuild_ao()
	_shadow_sun = Vector3(99.0, 99.0, 99.0)

func _filter_shadow_specs(low_only: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for spec in shadow_specs:
		var kind: String = str(spec["kind"])
		if kind == "char":
			continue
		if low_only:
			if kind == "bridge":
				out.append(spec)
		else:
			out.append(spec)
	return out

func _shadow_surface_y(x: float, z: float) -> float:
	if absf(x) < 2.24 and z > -26.0 and z < 20.0:
		return 0.055
	return height_at(x, z) + 0.12

func _add_strip_vertex(st: SurfaceTool, p: Vector3, uv: Vector2, alpha: float) -> void:
	st.set_uv(uv)
	st.set_normal(Vector3.UP)
	st.set_color(Color(1, 1, 1, alpha))
	st.add_vertex(p)

func _build_shadow_strips(specs: Array[Dictionary], node_name: String) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dir := Vector3(-last_sun_dir.x, 0.0, -last_sun_dir.z)
	if dir.length_squared() < 0.0001:
		dir = Vector3(1, 0, 0)
	dir = dir.normalized()
	var side := Vector3(-dir.z, 0.0, dir.x)
	for spec in specs:
		var base: Vector3 = spec["base"]
		var width: float = float(spec["width"])
		var length: float = maxf(0.45, float(spec["height"]) * float(spec["length_mul"]))
		var alpha: float = float(spec["opacity"])
		var seg: int = 8
		for i in seg:
			var t0: float = 0.05 + 0.95 * (float(i) / float(seg))
			var t1: float = 0.05 + 0.95 * (float(i + 1) / float(seg))
			var c0 := Vector3(base.x + dir.x * length * t0, 0.0, base.z + dir.z * length * t0)
			var c1 := Vector3(base.x + dir.x * length * t1, 0.0, base.z + dir.z * length * t1)
			var lx0: float = c0.x + side.x * width * 0.5
			var lz0: float = c0.z + side.z * width * 0.5
			var rx0: float = c0.x - side.x * width * 0.5
			var rz0: float = c0.z - side.z * width * 0.5
			var lx1: float = c1.x + side.x * width * 0.5
			var lz1: float = c1.z + side.z * width * 0.5
			var rx1: float = c1.x - side.x * width * 0.5
			var rz1: float = c1.z - side.z * width * 0.5
			var l0 := Vector3(lx0, _shadow_surface_y(lx0, lz0), lz0)
			var r0 := Vector3(rx0, _shadow_surface_y(rx0, rz0), rz0)
			var l1 := Vector3(lx1, _shadow_surface_y(lx1, lz1), lz1)
			var r1 := Vector3(rx1, _shadow_surface_y(rx1, rz1), rz1)
			var v0: float = float(i) / float(seg)
			var v1: float = float(i + 1) / float(seg)
			_add_strip_vertex(st, l0, Vector2(0, v0), alpha)
			_add_strip_vertex(st, r0, Vector2(1, v0), alpha)
			_add_strip_vertex(st, r1, Vector2(1, v1), alpha)
			_add_strip_vertex(st, l0, Vector2(0, v0), alpha)
			_add_strip_vertex(st, r1, Vector2(1, v1), alpha)
			_add_strip_vertex(st, l1, Vector2(0, v1), alpha)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = shadow_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return mi

func _rebuild_static_shadows() -> void:
	if shadow_root == null:
		return
	if shadow_full != null and is_instance_valid(shadow_full):
		shadow_full.queue_free()
	if shadow_lite != null and is_instance_valid(shadow_lite):
		shadow_lite.queue_free()
	shadow_full = _build_shadow_strips(_filter_shadow_specs(false), "ShadowFull")
	shadow_lite = _build_shadow_strips(_filter_shadow_specs(true), "ShadowLow")
	shadow_root.add_child(shadow_full)
	shadow_root.add_child(shadow_lite)
	shadow_full.visible = quality_name != "low"
	shadow_lite.visible = quality_name == "low"
	shadow_root.visible = shadow_on

func _update_char_shadow() -> void:
	if char_shadow == null:
		return
	var x: float = traveler.position.x
	var z: float = traveler.position.z
	var gy: float = _shadow_surface_y(x, z)
	if absf(z - STONE_Z) < 0.95 and absf(x) < 2.45:
		gy = 0.375
	if absf(x) < 4.15 and z > 0.25 and z < 1.75:
		gy = BRIDGE_DECK_Y + 0.03
	var dir := Vector3(-last_sun_dir.x, 0.0, -last_sun_dir.z)
	if dir.length_squared() < 0.0001:
		dir = Vector3(1, 0, 0)
	dir = dir.normalized()
	var side := Vector3(-dir.z, 0.0, dir.x)
	var hop: float = maxf(0.0, traveler.position.y - 0.34)
	var shrink: float = clampf(1.0 - hop * 0.75, 0.45, 1.0)
	var length: float = 1.25 * 1.2 * shrink
	var width: float = 0.62 * shrink
	var pos := Vector3(x + dir.x * length * 0.5, gy, z + dir.z * length * 0.5)
	char_shadow.transform = Transform3D(Basis(dir * length, Vector3.UP, side * width), pos)

func _ao_xform(spec: Dictionary) -> Transform3D:
	var base: Vector3 = spec["base"]
	var r: float = float(spec["r"]) * (0.70 + ao_radius * 1.50)
	var b := Basis().scaled(Vector3(r * 2.0, 1.0, r * 2.0))
	return Transform3D(b, base)

func _rebuild_ao() -> void:
	var quad: ArrayMesh = ao_field.get_meta("quad_mesh") if ao_field != null else null
	if quad == null:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = ao_base_specs.size()
	ao_field.multimesh = mm
	for i in ao_base_specs.size():
		mm.set_instance_transform(i, _ao_xform(ao_base_specs[i]))
		mm.set_instance_color(i, Color(1, 1, 1, 1.0))
	ao_field.visible = ao_on and quality_name != "low"

func set_ao_radius(r: float) -> void:
	ao_radius = clampf(r, 0.15, 1.2)
	if ao_field != null and ao_field.multimesh != null:
		for i in ao_base_specs.size():
			ao_field.multimesh.set_instance_transform(i, _ao_xform(ao_base_specs[i]))

func set_shadow_layer(on: bool) -> void:
	shadow_on = on
	if shadow_root != null:
		shadow_root.visible = on
		if on:
			_update_char_shadow()

func set_ao_layer(on: bool) -> void:
	ao_on = on
	if ao_field != null:
		ao_field.visible = on and quality_name != "low"

func set_quality(q: String) -> void:
	quality_name = q
	if shadow_full != null:
		shadow_full.visible = q != "low"
	if shadow_lite != null:
		shadow_lite.visible = q == "low"
	if ao_field != null:
		ao_field.visible = ao_on and q != "low"

# ---------------------------------------------------------------- 光照状态 / 动画

func set_lighting(state: Dictionary) -> void:
	var sun_on: bool = bool(state.get("sun_on", true))
	var sun_dir: Vector3 = state.get("sun_dir", Vector3(0.35, 0.55, -0.5))
	var sun_color: Color = state.get("sun_color", Color(1.0, 0.78, 0.48))
	var sun_energy: float = float(state.get("sun_energy", 2.2)) if sun_on else 0.0
	var fill_energy: float = float(state.get("fill_energy", 0.0))
	var fill_color: Color = state.get("fill_color", Color(0.35, 0.55, 0.85))
	var fill_dir: Vector3 = state.get("fill_dir", Vector3(-0.55, 0.45, 0.55))
	var ambient_energy: float = float(state.get("ambient_energy", 0.30))
	var ambient_sky: Color = state.get("ambient_sky", Color(0.86, 0.90, 0.91))
	var ambient_ground: Color = state.get("ambient_ground", Color(0.55, 0.53, 0.50))
	var top_energy: float = float(state.get("top_energy", 0.48))
	var fog_density: float = float(state.get("fog_density", 0.0))
	var fog_color: Color = state.get("fog_color", Color(0.69, 0.75, 0.77))
	var rim_strength: float = float(state.get("rim_strength", 0.0))
	var rim_color: Color = state.get("rim_color", Color(0.81, 0.91, 1.0))
	var ao_strength: float = float(state.get("ao_strength", 0.0))
	var new_sun := sun_dir.normalized()
	if new_sun.distance_to(last_sun_dir) > 0.00001 and _shadow_sun.distance_to(new_sun) > 0.00001:
		last_sun_dir = new_sun
		_shadow_sun = new_sun
		_rebuild_static_shadows()
	else:
		last_sun_dir = new_sun

	for mat in materials:
		if mat == null:
			continue
		mat.set_shader_parameter("sun_dir", last_sun_dir)
		mat.set_shader_parameter("sun_color", sun_color)
		mat.set_shader_parameter("sun_energy", sun_energy)
		mat.set_shader_parameter("fill_dir", fill_dir.normalized())
		mat.set_shader_parameter("fill_color", fill_color)
		mat.set_shader_parameter("fill_energy", fill_energy)
		mat.set_shader_parameter("ambient_energy", ambient_energy)
		mat.set_shader_parameter("ambient_sky", ambient_sky)
		mat.set_shader_parameter("ambient_ground", ambient_ground)
		mat.set_shader_parameter("top_energy", top_energy)
		mat.set_shader_parameter("fog_density", fog_density)
		mat.set_shader_parameter("fog_color", fog_color)
		mat.set_shader_parameter("ao_strength", ao_strength)
		var brim: float = float(base_rim.get(mat, 0.0))
		mat.set_shader_parameter("rim_strength", rim_strength * brim)
		mat.set_shader_parameter("rim_color", rim_color)

	if grass_mat != null:
		grass_mat.set_shader_parameter("sun_dir", last_sun_dir)
		grass_mat.set_shader_parameter("sun_color", sun_color)
		grass_mat.set_shader_parameter("sun_energy", sun_energy)
		grass_mat.set_shader_parameter("fill_dir", fill_dir.normalized())
		grass_mat.set_shader_parameter("fill_color", fill_color)
		grass_mat.set_shader_parameter("fill_energy", fill_energy)
		grass_mat.set_shader_parameter("ambient_energy", ambient_energy)
		grass_mat.set_shader_parameter("ambient_sky", ambient_sky)
		grass_mat.set_shader_parameter("ambient_ground", ambient_ground)
		grass_mat.set_shader_parameter("top_energy", top_energy)
		grass_mat.set_shader_parameter("fog_density", fog_density)
		grass_mat.set_shader_parameter("fog_color", fog_color)

	if water_mat != null:
		water_mat.set_shader_parameter("sun_dir", last_sun_dir)
		water_mat.set_shader_parameter("sun_color", sun_color)
		water_mat.set_shader_parameter("sun_on", 1.0 if sun_on else 0.0)
		water_mat.set_shader_parameter("fog_density", fog_density)
		water_mat.set_shader_parameter("fog_color", fog_color)
		water_mat.set_shader_parameter("ambient_energy", ambient_energy)
	if fall_mat != null:
		fall_mat.set_shader_parameter("fog_density", fog_density)
		fall_mat.set_shader_parameter("fog_color", fog_color)
	if glass_mat != null:
		glass_mat.set_shader_parameter("rim_strength", rim_strength * 1.2)
		glass_mat.set_shader_parameter("rim_color", rim_color)
	if core_mat != null:
		core_mat.set_shader_parameter("rim_strength", rim_strength * 0.8)
		core_mat.set_shader_parameter("rim_color", rim_color)
	_update_char_shadow()

func update(t: float, motion: bool) -> void:
	var m: float = 1.0 if motion else 0.0
	if water_mat != null:
		water_mat.set_shader_parameter("time", t)
		water_mat.set_shader_parameter("motion", m)
	if fall_mat != null:
		fall_mat.set_shader_parameter("time", t)
		fall_mat.set_shader_parameter("motion", m)
	if grass_mat != null:
		grass_mat.set_shader_parameter("time", t)
		grass_mat.set_shader_parameter("motion", m)
	if fireflies != null:
		fireflies.visible = motion

	var lamp_i := 0
	for key in lamps.keys():
		var lroot: Node3D = lamps[key]["root"]
		if motion:
			lroot.rotation.z = sin(t * 1.25 + float(lamp_i) * 1.7) * 0.075
			lroot.rotation.x = sin(t * 0.9 + 1.1 + float(lamp_i)) * 0.045
		else:
			lroot.rotation = Vector3.ZERO
		lamp_i += 1

	if not motion:
		player_walk = 0.0
	if hand_lantern != null:
		hand_lantern.rotation.z = sin(t * 2.1) * 0.16 if motion else 0.0
	_update_char_shadow()

# ---------------------------------------------------------------- 营地 / 采集道具 / 客人 / 交互（T-20261205-003 新增）

func _hex_col(hexs: String) -> Color:
	return Color(hexs).srgb_to_linear()

func ground_y(x: float, z: float) -> float:
	return height_at(x, z) + 0.02

func surface_y(x: float, z: float) -> float:
	# 桥面 / 踏脚石 / 地面：给玩家与客人踩点
	if absf(x) < 4.15 and z > 0.25 and z < 1.75:
		return BRIDGE_DECK_Y + 0.05
	if absf(z - STONE_Z) < 0.62 and absf(x) < 2.35:
		return 0.36
	return ground_y(x, z)

func animate_player(dt: float, moving: bool) -> void:
	player_moving = moving
	if traveler == null:
		return
	if moving:
		player_walk += dt * 9.0
		var gait: float = sin(player_walk)
		if leg_l != null:
			leg_l.rotation.x = gait * 0.55
			leg_r.rotation.x = -gait * 0.55
		if arm_l != null:
			arm_l.rotation.x = (-0.95 + gait * 0.08) if player_carry_lantern else (-gait * 0.42)
			arm_r.rotation.x = gait * 0.45
		if traveler_body != null:
			traveler_body.position.y = absf(sin(player_walk)) * 0.025
		traveler.rotation.z = sin(player_walk * 2.0) * 0.02
	else:
		var k: float = clampf(dt * 10.0, 0.0, 1.0)
		if leg_l != null:
			leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.0, k)
			leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.0, k)
		if arm_l != null:
			arm_l.rotation.x = lerpf(arm_l.rotation.x, -0.85 if player_carry_lantern else 0.0, k)
			arm_r.rotation.x = lerpf(arm_r.rotation.x, 0.0, k)
		if traveler_body != null:
			traveler_body.position.y = lerpf(traveler_body.position.y, 0.0, k)
		traveler.rotation.z = lerpf(traveler.rotation.z, 0.0, k)

func set_player_carry_lantern(on: bool) -> void:
	player_carry_lantern = on
	if hand_lantern != null:
		hand_lantern.visible = on

func set_stove_active(on: bool) -> void:
	stove_active = on
	if steam != null:
		steam.visible = on
	if stove_glow != null:
		stove_glow.visible = on

func make_ring(radius: float, color: Color) -> MeshInstance3D:
	var tor := TorusMesh.new()
	tor.inner_radius = radius * 0.82
	tor.outer_radius = radius
	tor.rings = 20
	tor.ring_segments = 4
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/marker.gdshader") as Shader
	mat.set_shader_parameter("color", color)
	mat.set_shader_parameter("strength", 1.0)
	var mi := MeshInstance3D.new()
	mi.mesh = tor
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return mi

func _build_camp() -> void:
	var cx: float = GD.CAMP_POS.x
	var cz: float = GD.CAMP_POS.y
	var cy: float = height_at(cx, cz)
	camp_root = Node3D.new()
	camp_root.name = "Camp"
	add_child(camp_root)

	# 四柱单坡棚
	var post_h := 2.25
	var corners := [Vector2(-1.55, -1.25), Vector2(1.55, -1.25), Vector2(-1.55, 1.25), Vector2(1.55, 1.25)]
	for c in corners:
		var px: float = cx + c.x
		var pz: float = cz + c.y
		var pb: float = height_at(px, pz)
		_add_cyl("camp-wood", Vector3(px, pb, pz), Vector3(px, pb + post_h, pz),
			0.06, 0.045, _col(0x6b4a2f), 5)
	# 只保留后梁 + 北侧斜布篷：南向视线保持通透（避免遮挡玩家/客人）
	_add_box("camp-wood", Vector3(cx, cy + post_h + 0.02, cz - 1.25), Vector3(3.34, 0.09, 0.09), _col(0x6b4a2f))
	# 后梁挂布
	for i in 3:
		var fx: float = cx - 1.15 + float(i) * 1.15
		_add_box("camp-cloth", Vector3(fx, cy + post_h - 0.34, cz - 1.26), Vector3(0.62, 0.62, 0.025),
			_col([0xc98a5a, 0xb8784a, 0xd09a66][i]), 1.0, 0.0, 0.02)
		_add_box("camp-cloth", Vector3(fx, cy + post_h - 0.66, cz - 1.26), Vector3(0.62, 0.03, 0.028),
			_col(0xe8c48a), 1.0, 0.0)

	# 柜台
	var tx: float = cx + 1.25
	var tz: float = cz + 0.55
	var ty: float = height_at(tx, tz)
	_add_box("camp-wood", Vector3(tx, ty + 0.72, tz), Vector3(1.15, 0.09, 0.72), _col(0x8a5f3d))
	for ox in [-0.46, 0.46]:
		for oz in [-0.24, 0.24]:
			_add_box("camp-wood", Vector3(tx + ox, ty + 0.36, tz + oz), Vector3(0.07, 0.72, 0.07), _col(0x6b4a2f))
	# 柜台上的碗与壶
	_add_cyl("camp-wood", Vector3(tx - 0.22, ty + 0.79, tz), Vector3(tx - 0.22, ty + 0.90, tz),
		0.10, 0.13, _col(0xd9c9a0), 7)
	_add_sphere("camp-wood", Vector3(tx + 0.26, ty + 0.88, tz), 0.12, _col(0x8f5b3e), 1.0, 0.0, 1.15, 7)

	# 三张客凳（位置与 DaySim 座位一致）
	for i in GD.GUEST_SEATS.size():
		var sp: Vector2 = GD.GUEST_SEATS[i]
		var sy: float = height_at(sp.x, sp.y)
		var stool := CylinderMesh.new()
		stool.top_radius = 0.25
		stool.bottom_radius = 0.30
		stool.height = 0.42
		stool.radial_segments = 7
		_add_primitive("camp-wood", stool, Transform3D(Basis(), Vector3(sp.x, sy + 0.21, sp.y)),
			_col(0x7a5636), 1.0, 0.0)
	# 棚下挂的干果串
	for i in 2:
		var hx: float = cx - 0.9 + float(i) * 0.5
		_add_sphere("camp-wood", Vector3(hx, cy + post_h - 0.28, cz - 0.55), 0.07, _col(0xe0a24e), 1.0, 0.0, 1.4, 5)
		_add_sphere("camp-wood", Vector3(hx, cy + post_h - 0.46, cz - 0.55), 0.065, _col(0xd98a3e), 1.0, 0.0, 1.4, 5)

	# 木招牌：灯下渡口
	var sx: float = GD.SIGN_POS.x
	var sz: float = GD.SIGN_POS.y
	var sy: float = height_at(sx, sz)
	_add_cyl("camp-wood", Vector3(sx, sy, sz), Vector3(sx, sy + 1.55, sz), 0.055, 0.05, _col(0x5e422a), 5)
	_add_box("camp-wood", Vector3(sx, sy + 1.48, sz), Vector3(0.96, 0.44, 0.07), _col(0x7d5735))
	_add_box("camp-wood", Vector3(sx, sy + 1.48, sz + 0.045), Vector3(0.84, 0.32, 0.02), _col(0x9a724c))
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB", "Heiti SC", "Microsoft YaHei", "Noto Sans CJK SC", "sans-serif"])
	font.allow_system_fallback = true
	sign_label = Label3D.new()
	sign_label.name = "SignLabel"
	sign_label.text = "灯下渡口"
	sign_label.font = font
	sign_label.font_size = 48
	sign_label.pixel_size = 0.0042
	sign_label.outline_size = 8
	sign_label.modulate = Color(1.0, 0.90, 0.68)
	sign_label.position = Vector3(sx, sy + 1.48, sz + 0.075)
	camp_root.add_child(sign_label)

	_commit_builder("camp-wood", camp_root, "CampWood", 0.7)
	_commit_builder("camp-cloth", camp_root, "CampCloth", 0.0)

	# 灶台
	_build_stove()

func _build_stove() -> void:
	var sx: float = GD.STOVE_POS.x
	var sz: float = GD.STOVE_POS.y
	var sy: float = height_at(sx, sz)
	stove_pos = Vector3(sx, sy, sz)
	var stove := Node3D.new()
	stove.name = "Stove"
	stove.position = Vector3.ZERO
	add_child(stove)
	# 围灶石
	for i in 6:
		var a: float = TAU * float(i) / 6.0
		var px: float = sx + cos(a) * 0.56
		var pz: float = sz + sin(a) * 0.56
		_add_sphere("stove-stone", Vector3(px, height_at(px, pz) + 0.10, pz), 0.18,
			_col(0x6f7a80), 1.0, 0.0, 0.62, 5)
	# 柴火
	for i in 3:
		var a2: float = TAU * float(i) / 3.0 + 0.4
		_add_cyl("stove-wood", Vector3(sx, sy + 0.10, sz),
			Vector3(sx + cos(a2) * 0.34, sy + 0.12, sz + sin(a2) * 0.34),
			0.06, 0.05, _col(0x5d4028), 4)
	# 吊锅三脚架
	for i in 3:
		var a3: float = TAU * float(i) / 3.0 + 0.15
		_add_cyl("stove-wood", Vector3(sx + cos(a3) * 0.42, sy + 0.02, sz + sin(a3) * 0.42),
			Vector3(sx, sy + 1.35, sz), 0.028, 0.022, _col(0x4e3624), 4)
	_add_cyl("stove-wood", Vector3(sx, sy + 1.33, sz), Vector3(sx, sy + 1.36, sz), 0.09, 0.09, _col(0x4e3624), 5)
	# 锅
	var pot := SphereMesh.new()
	pot.radius = 0.31
	pot.height = 0.62
	pot.radial_segments = 8
	pot.rings = 4
	_add_primitive("stove-pot", pot, Transform3D(Basis().scaled(Vector3(1.0, 0.72, 1.0)), Vector3(sx, sy + 0.62, sz)),
		_col(0x3a3f42), 1.0, 0.6, 0.04)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.20
	rim.outer_radius = 0.25
	rim.rings = 12
	rim.ring_segments = 4
	_add_primitive("stove-pot", rim, Transform3D(Basis(), Vector3(sx, sy + 0.82, sz)), _col(0x596165), 1.0, 0.5)
	_commit_builder("stove-stone", stove, "StoveStones", 0.0)
	_commit_builder("stove-wood", stove, "StoveWood", 0.7)
	_commit_builder("stove-pot", stove, "StovePot", 0.6)

	# 火光（加法光晕，随烹饪开合）
	var glow := SphereMesh.new()
	glow.radius = 0.34
	glow.height = 0.68
	glow.radial_segments = 18
	glow.rings = 12
	var gm := ShaderMaterial.new()
	gm.shader = load("res://shaders/halo.gdshader") as Shader
	gm.set_shader_parameter("color", Color(1.0, 0.52, 0.20))
	gm.set_shader_parameter("strength", 0.85)
	stove_glow = MeshInstance3D.new()
	stove_glow.name = "StoveGlow"
	stove_glow.mesh = glow
	stove_glow.material_override = gm
	stove_glow.position = Vector3(sx, sy + 0.24, sz)
	stove_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stove_glow.visible = false
	add_child(stove_glow)

	var fire_light := OmniLight3D.new()
	fire_light.name = "StoveLight"
	fire_light.light_color = Color(1.0, 0.58, 0.25)
	fire_light.light_energy = 2.2
	fire_light.omni_range = 5.0
	fire_light.position = Vector3(sx, sy + 0.35, sz)
	fire_light.shadow_enabled = false
	add_child(fire_light)

	# 热气
	var tex := _radial_texture(32, 1.8)
	var p := CPUParticles3D.new()
	p.name = "Steam"
	p.amount = 16
	p.lifetime = 1.7
	p.preprocess = 1.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.16
	p.direction = Vector3(0, 1, 0)
	p.spread = 12.0
	p.gravity = Vector3(0, 0.22, 0)
	p.initial_velocity_min = 0.22
	p.initial_velocity_max = 0.48
	p.scale_amount_min = 0.25
	p.scale_amount_max = 0.75
	p.color = Color(1.0, 0.96, 0.88, 0.34)
	var q := QuadMesh.new()
	q.size = Vector2(0.22, 0.22)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = tex
	m.albedo_color = Color(1.0, 0.96, 0.88, 0.34)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	p.mesh = q
	p.position = Vector3(sx, sy + 0.92, sz)
	p.visible = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	steam = p

func build_gather_prop(res: String, x: float, z: float) -> Node3D:
	prop_seq += 1
	var root := Node3D.new()
	root.name = "Prop_%s_%d" % [res, prop_seq]
	root.position = Vector3(x, height_at(x, z), z)
	add_child(root)
	var key := "prop-%d" % prop_seq
	var rim := 0.55 if res == "wood" else 0.0
	match res:
		"fish":
			var basket := CylinderMesh.new()
			basket.top_radius = 0.27
			basket.bottom_radius = 0.20
			basket.height = 0.28
			basket.radial_segments = 7
			basket.rings = 1
			_add_primitive(key, basket, Transform3D(Basis(), Vector3(0, 0.14, 0)), _col(0x9a7246), 1.0, 0.0, 0.05)
			var rim_mesh := TorusMesh.new()
			rim_mesh.inner_radius = 0.23
			rim_mesh.outer_radius = 0.28
			rim_mesh.rings = 12
			rim_mesh.ring_segments = 4
			_add_primitive(key, rim_mesh, Transform3D(Basis(), Vector3(0, 0.28, 0)), _col(0x6f4f2e), 1.0, 0.0)
			for i in 2:
				var fish := SphereMesh.new()
				fish.radius = 0.10
				fish.height = 0.20
				fish.radial_segments = 6
				fish.rings = 3
				var b := Basis().scaled(Vector3(1.5, 0.42, 0.55))
				_add_primitive(key, fish, Transform3D(b, Vector3(-0.11 + float(i) * 0.20, 0.31, 0.03)),
					_col(0x8fc9d2 if i == 0 else 0xa9d6c8), 1.0, 0.0, 0.06)
			_add_cyl(key, Vector3(0.28, 0.02, 0.1), Vector3(0.36, 0.82, 0.16), 0.018, 0.012, _col(0x5a402a), 4)
		"veg":
			for i in 4:
				var a: float = TAU * float(i) / 4.0 + 0.3
				var px: float = cos(a) * (0.12 + 0.05 * float(i % 2))
				var pz: float = sin(a) * (0.12 + 0.04 * float(i % 2))
				_add_sphere(key, Vector3(px, 0.10, pz), 0.13, _col(0x6f8f43 if i % 2 == 0 else 0x88a94f), 1.0, 0.0, 0.55, 5)
				_add_cyl(key, Vector3(px * 0.5, 0.0, pz * 0.5), Vector3(px, 0.14, pz), 0.012, 0.008, _col(0x5f7a38), 4)
		"persimmon":
			_add_box(key, Vector3(0, 0.10, 0), Vector3(0.52, 0.20, 0.38), _col(0x8a5f3b), 0.0)
			for i in 3:
				var a2: float = TAU * float(i) / 3.0
				_add_sphere(key, Vector3(cos(a2) * 0.14, 0.27, sin(a2) * 0.10), 0.10, _col(0xe08a3c), 1.0, 0.0, 1.2, 5)
				_add_box(key, Vector3(cos(a2) * 0.14, 0.34, sin(a2) * 0.10), Vector3(0.07, 0.02, 0.07), _col(0x627a3c))
		"mushroom":
			for i in 3:
				var a3: float = TAU * float(i) / 3.0 + 0.4
				var px3: float = cos(a3) * 0.16
				var pz3: float = sin(a3) * 0.14
				var h: float = 0.18 + 0.05 * float(i)
				_add_cyl(key, Vector3(px3, 0.0, pz3), Vector3(px3, h, pz3), 0.035, 0.028, _col(0xe5d7b8), 5)
				_add_sphere(key, Vector3(px3, h + 0.02, pz3), 0.12, _col(0xc98a52 if i % 2 == 0 else 0xb67744), 1.0, 0.0, 0.5, 6)
				_add_sphere(key, Vector3(px3, h + 0.02, pz3), 0.045, _col(0xe8dcc0), 1.0, 0.0, 0.5, 4)
		"wood":
			for i in 3:
				var ly: float = 0.12 + (0.0 if i < 2 else 0.22)
				var lz: float = 0.0 if i < 2 else 0.09
				var lx: float = -0.18 if i == 0 else (0.18 if i == 1 else 0.0)
				_add_cyl(key, Vector3(lx - 0.38, ly, lz), Vector3(lx + 0.38, ly, lz + 0.02),
					0.10, 0.09, _col(0x7d5636 if i != 1 else 0x8a6040), 6)
			_add_cyl(key, Vector3(-0.30, 0.05, 0.30), Vector3(-0.30, 0.42, 0.30), 0.045, 0.035, _col(0x5a402a), 5)
	_commit_builder(key, root, "PropMesh", rim)
	return root

func create_guest(colors: Dictionary, tag: String) -> Dictionary:
	guest_seq += 1
	var key := "guest-%d" % guest_seq
	var root := Node3D.new()
	root.name = "Guest_" + tag
	add_child(root)
	var skin: Color = _col(0xe8bb8e)
	var coat: Color = _hex_col(str(colors.get("coat", "#d6a63f")))
	var scarf: Color = _hex_col(str(colors.get("scarf", "#4f8f8a")))
	var hat: Color = _hex_col(str(colors.get("hat", "#6d8a4f")))
	var pack: Color = _hex_col(str(colors.get("pack", "#9d5a3a")))
	var boot: Color = _col(0x4a3a2c)
	var eye: Color = _col(0x2a211b)
	var body_key := key + "-body"
	_add_cyl(body_key, Vector3(0, 0.36, 0), Vector3(0, 0.90, 0), 0.22, 0.145, coat, 7)
	_add_cyl(body_key, Vector3(0, 0.36, 0), Vector3(0, 0.47, 0), 0.24, 0.215, _with_var(coat, 0.82), 7)
	_add_sphere(body_key, Vector3(0, 0.99, 0), 0.19, skin, 1.0, 1.0, 1.0, 9)
	_add_cyl(body_key, Vector3(0, 0.79, 0), Vector3(0, 0.88, 0), 0.205, 0.19, scarf, 8)
	_add_box(body_key, Vector3(0.12, 0.72, -0.12), Vector3(0.10, 0.23, 0.05), scarf, 0.2)
	_add_cyl(body_key, Vector3(0, 1.10, 0), Vector3(0, 1.13, 0), 0.31, 0.31, hat, 9)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.16
	cone.height = 0.15
	cone.radial_segments = 8
	_add_primitive(body_key, cone, Transform3D(Basis(), Vector3(0, 1.20, 0)), hat, 1.0, 1.0)
	_add_sphere(body_key, Vector3(-0.062, 1.015, 0.173), 0.022, eye, 1.0, 1.0, 1.0, 5)
	_add_sphere(body_key, Vector3(0.062, 1.015, 0.173), 0.022, eye, 1.0, 1.0, 1.0, 5)
	_add_box(body_key, Vector3(0, 0.69, -0.19), Vector3(0.24, 0.28, 0.14), pack)
	var body := _commit_builder(body_key, root, "GuestBody", 1.0)

	var al := Node3D.new()
	al.name = "ArmL"
	al.position = Vector3(-0.215, 0.80, 0)
	root.add_child(al)
	var arm_key_l := key + "-arm-l"
	_add_cyl(arm_key_l, Vector3.ZERO, Vector3(0, -0.31, 0), 0.05, 0.05, coat, 5)
	_add_sphere(arm_key_l, Vector3(0, -0.33, 0), 0.05, skin, 1.0, 1.0, 1.0, 5)
	_commit_builder(arm_key_l, al, "ArmLMesh", 1.0)
	var ar := Node3D.new()
	ar.name = "ArmR"
	ar.position = Vector3(0.215, 0.80, 0)
	root.add_child(ar)
	var arm_key_r := key + "-arm-r"
	_add_cyl(arm_key_r, Vector3.ZERO, Vector3(0, -0.31, 0), 0.05, 0.05, coat, 5)
	_add_sphere(arm_key_r, Vector3(0, -0.33, 0), 0.05, skin, 1.0, 1.0, 1.0, 5)
	_commit_builder(arm_key_r, ar, "ArmRMesh", 1.0)

	var ll := Node3D.new()
	ll.name = "LegL"
	ll.position = Vector3(-0.09, 0.42, 0)
	root.add_child(ll)
	var leg_key_l := key + "-leg-l"
	_add_cyl(leg_key_l, Vector3.ZERO, Vector3(0, -0.30, 0), 0.055, 0.048, boot, 5)
	_add_box(leg_key_l, Vector3(0, -0.32, 0.032), Vector3(0.11, 0.085, 0.19), boot)
	_commit_builder(leg_key_l, ll, "LegLMesh", 1.0)
	var lr := Node3D.new()
	lr.name = "LegR"
	lr.position = Vector3(0.09, 0.42, 0)
	root.add_child(lr)
	var leg_key_r := key + "-leg-r"
	_add_cyl(leg_key_r, Vector3.ZERO, Vector3(0, -0.30, 0), 0.055, 0.048, boot, 5)
	_add_box(leg_key_r, Vector3(0, -0.32, 0.032), Vector3(0.11, 0.085, 0.19), boot)
	_commit_builder(leg_key_r, lr, "LegRMesh", 1.0)

	return {"root": root, "body": body, "arm_l": al, "arm_r": ar, "leg_l": ll, "leg_r": lr, "walk": 0.0}

func animate_guest(entry: Dictionary, dt: float, moving: bool) -> void:
	if entry.is_empty():
		return
	if moving:
		entry["walk"] = float(entry["walk"]) + dt * 8.0
		var gait: float = sin(float(entry["walk"]))
		(entry["leg_l"] as Node3D).rotation.x = gait * 0.5
		(entry["leg_r"] as Node3D).rotation.x = -gait * 0.5
		(entry["arm_l"] as Node3D).rotation.x = -gait * 0.4
		(entry["arm_r"] as Node3D).rotation.x = gait * 0.4
		(entry["body"] as MeshInstance3D).position.y = absf(gait) * 0.02
	else:
		(entry["leg_l"] as Node3D).rotation.x = 0.0
		(entry["leg_r"] as Node3D).rotation.x = 0.0
		(entry["arm_l"] as Node3D).rotation.x = 0.0
		(entry["arm_r"] as Node3D).rotation.x = 0.0
		(entry["body"] as MeshInstance3D).position.y = 0.0
