extends Node3D
# 原创 3D 自然场景：溪流/池塘 / 木桥 / 石灯 / 树/灌木/岩石/花草 / 远山 / 天气粒子 / 投影条带 / 接触 AO。
# 全部几何程序化生成（SurfaceTool 合并 + MultiMesh）；光照由 unshaded 自算（GT-R17 GL fallback，见 docs/TECH.md）。
# 配色/布局/命名均为本项目原创；不复用参考作品素材。

const TAU := 6.283185307
const SEED := 20261214
const BRIDGE_Z := -4.0
const BRIDGE_DECK_Y := 0.72
const WATER_Y := 0.0
const SPAWN := Vector3(3.6, 0.0, 8.0)

const TREE_DEFS := [
	[-7.6, 3.6, 1.25], [-9.8, -5.8, 1.15], [-7.0, 11.6, 1.0], [-11.4, 14.8, 1.2],
	[8.2, -8.0, 1.2], [9.8, 4.0, 1.05], [8.0, 13.2, 0.95], [12.0, 10.6, 1.15],
	[-6.2, -14.4, 1.1], [6.4, -15.2, 1.2], [-13.0, -1.5, 1.3], [13.4, -2.6, 1.1],
	[5.2, 16.4, 0.9], [-6.0, 17.2, 1.0], [9.4, 18.4, 1.15], [-11.6, 8.6, 1.0],
	[6.8, 1.4, 0.85], [-6.8, -1.6, 0.9],
]
const BUSH_DEFS := [
	[-5.6, 1.4, 0.6], [5.6, 5.1, 0.62], [-5.3, 6.0, 0.55], [-3.2, -8.4, 0.65],
	[3.9, -9.6, 0.6], [7.4, 6.8, 0.55], [-8.0, 15.5, 0.7], [4.6, 11.4, 0.5],
	[-9.2, 0.4, 0.6], [10.6, -5.6, 0.65],
]
const ROCK_DEFS := [
	[-5.4, 3.4, 1.1, 0.8], [5.4, 1.6, 0.95, 0.7], [-5.2, -2.4, 1.3, 0.95], [4.9, -6.4, 1.2, 0.9],
	[-4.6, 8.6, 1.0, 0.75], [4.8, 9.6, 0.9, 0.65], [-3.4, -13.2, 1.6, 1.2], [4.2, -14.6, 1.5, 1.1],
	[7.8, -2.4, 1.5, 1.1], [-8.6, -9.6, 1.8, 1.3], [10.4, 7.6, 1.4, 1.0], [-10.2, 12.0, 1.5, 1.1],
	[2.4, 12.8, 0.75, 0.5], [-2.8, 14.6, 0.9, 0.65], [2.9, -10.8, 0.8, 0.6], [-3.1, -9.8, 0.7, 0.5],
	[-4.7, 0.4, 0.45, 0.3], [4.9, 6.9, 0.5, 0.35], [-4.9, 6.2, 0.4, 0.3], [-2.1, -1.4, 0.35, 0.25],
	[-1.7, 10.6, 0.4, 0.3], [1.6, 13.4, 0.4, 0.28], [4.4, -3.0, 0.42, 0.3], [-4.5, 10.2, 0.45, 0.3],
]
const LANTERN_DEFS := [[4.6, 2.6], [-4.4, 1.4]]
const MOUNTAIN_DEFS := [
	[-18.0, -31.0, 12.0, 13.0], [-2.0, -36.0, 15.0, 17.0], [16.0, -32.0, 12.0, 14.0],
	[-31.0, -12.0, 14.0, 15.0], [30.0, -14.0, 13.0, 13.0], [26.0, 14.0, 11.0, 10.0],
	[-28.0, 16.0, 12.0, 11.0],
]
const ROCK_TONES := [0x77828a, 0x6a757c, 0x8a948f, 0x5d686e]
const MOUNTAIN_TONES := [0x5b6a78, 0x62717f, 0x4f5d6c]
const FLOWER_TONES := [0xf2e8c8, 0xe9b96b, 0xd97f86, 0xcfd9a8]
const GRASS_COUNT := 1700
const FLOWER_COUNT := 80

var rng := RandomNumberGenerator.new()
var materials: Array[ShaderMaterial] = []
var base_rim: Dictionary = {}
var builders: Dictionary = {}

var leaves_mat: ShaderMaterial
var grass_mat: ShaderMaterial
var water_mat: ShaderMaterial
var water: MeshInstance3D
var grass: MultiMeshInstance3D
var flowers: MultiMeshInstance3D
var flower_mat: ShaderMaterial

var lamp_glass_mat: ShaderMaterial
var lamp_halo_mat: ShaderMaterial
var lamp_lights: Array[OmniLight3D] = []
var lamp_cores: Array[MeshInstance3D] = []
var lamp_halos: Array[MeshInstance3D] = []

var rain_fx: CPUParticles3D
var snow_fx: CPUParticles3D
var petal_fx: CPUParticles3D
var leaf_fx: CPUParticles3D
var firefly_fx: CPUParticles3D

var soft_tex: ImageTexture
var shadow_tex: ImageTexture
var shadow_root: Node3D
var shadow_full: MeshInstance3D
var shadow_mat: ShaderMaterial
var char_shadow: MeshInstance3D
var char_shadow_mat: ShaderMaterial
var shadow_specs: Array[Dictionary] = []
var _shadow_sun := Vector3(99.0, 99.0, 99.0)
var _shadow_rebuild_cd := 0.0
var _last_key_dir := Vector3(0.0, 1.0, 0.32)
var _slow_init := false
var _slow_sig := PackedFloat32Array()
var _last_lightning := -1.0
var _last_shadow_strength := 0.0

var ao_field: MultiMeshInstance3D
var ao_mat: ShaderMaterial
var ao_base_specs: Array[Dictionary] = []
var ao_radius := 0.45

var occluders: Array[Dictionary] = []

func _ready() -> void:
	rng.seed = SEED
	leaves_mat = ShaderMaterial.new()
	leaves_mat.shader = load("res://shaders/leaves.gdshader") as Shader
	_build_occluders()
	_build_ground()
	_build_water()
	_build_mountains()
	_build_rocks()
	_build_trees_and_bushes()
	_build_bridge()
	_build_lanterns()
	_build_grass_and_flowers()
	_build_fireflies_and_weather_fx()
	_build_decals()
	_commit_all_builders()
	update(0.0, true, 0.0)

# ---------------------------------------------------------------- 高度 / 可通行

func stream_x(z: float) -> float:
	return 0.35 * sin(z * 0.16)

func water_half_width(z: float) -> float:
	var dz: float = (z - 4.0) / 3.3
	return 2.0 + 2.3 * exp(-dz * dz)

func height_at(x: float, z: float) -> float:
	var ax: float = absf(x)
	var base: float = 0.18 + smoothstep(4.5, 15.0, ax) * 1.25 + smoothstep(7.0, 21.0, absf(z)) * 1.35
	base += sin(x * 0.42 + z * 0.30) * 0.09
	base += cos(x * 0.27 - z * 0.41) * 0.07
	base += (1.0 - smoothstep(-22.0, -8.0, z)) * 1.4
	var w: float = water_half_width(z)
	var d: float = absf(x - stream_x(z)) - w
	if d < 0.0:
		var wet: float = clampf(-d / 1.5, 0.0, 1.0)
		return base - wet * wet * (base + 0.62)
	return base

func surface_y(x: float, z: float) -> float:
	if absf(z - BRIDGE_Z) <= 0.95 and absf(x) <= 3.5:
		return BRIDGE_DECK_Y
	return height_at(x, z)

func is_walkable(x: float, z: float) -> bool:
	if absf(x) > 19.5 or z < -17.5 or z > 20.5:
		return false
	if absf(z - BRIDGE_Z) <= 0.95 and absf(x) <= 3.5:
		return true
	if height_at(x, z) < 0.06:
		return false
	return true

# ---------------------------------------------------------------- 工具

func _col(hex: int) -> Color:
	var r: float = float((hex >> 16) & 0xFF) / 255.0
	var g: float = float((hex >> 8) & 0xFF) / 255.0
	var b: float = float(hex & 0xFF) / 255.0
	return Color(r, g, b, 1.0).srgb_to_linear()

func _with_var(c: Color, f: float) -> Color:
	return Color(c.r * f, c.g * f, c.b * f, c.a)

func _builder(key: String) -> SurfaceTool:
	if builders.has(key):
		return builders[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	builders[key] = st
	return st

func _lit_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/lit_lowpoly.gdshader") as Shader
	return mat

func _set_vertex(st: SurfaceTool, p: Vector3, n: Vector3, c: Color,
		uv: Vector2 = Vector2.ZERO, uv2: Vector2 = Vector2(0.0, 1.0)) -> void:
	st.set_color(c)
	st.set_normal(n)
	st.set_uv(uv)
	st.set_uv2(uv2)
	st.add_vertex(p)

func _tri_up(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color,
		ao: float, uv2: Vector2) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	if n.length_squared() < 0.0000001:
		return
	n = n.normalized()
	if n.y < 0.0:
		n = -n
	var col := Color(color.r, color.g, color.b, ao)
	_set_vertex(st, a, n, col, Vector2.ZERO, uv2)
	_set_vertex(st, b, n, col, Vector2.ZERO, uv2)
	_set_vertex(st, c, n, col, Vector2.ZERO, uv2)

func _add_primitive(key: String, mesh: Mesh, xform: Transform3D, color: Color,
		ao: float = 1.0, variation: float = 0.07, jitter: float = 0.0,
		uv: Vector2 = Vector2.ZERO, uv2: Vector2 = Vector2(0.0, 1.0)) -> void:
	var st := _builder(key)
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
		var f: float = 1.0 + rng.randf_range(-variation, variation) if variation > 0.0 else 1.0
		var col := Color(color.r * f, color.g * f, color.b * f, ao)
		_set_vertex(st, a, n, col, uv, uv2)
		_set_vertex(st, b, n, col, uv, uv2)
		_set_vertex(st, c, n, col, uv, uv2)

func _add_box(key: String, center: Vector3, size: Vector3, color: Color, rot_y: float = 0.0,
		ao: float = 1.0, uv2: Vector2 = Vector2(0.0, 0.8)) -> void:
	var m := BoxMesh.new()
	m.size = size
	var b := Basis(Vector3.UP, rot_y)
	_add_primitive(key, m, Transform3D(b, center), color, ao, 0.05, 0.0, Vector2.ZERO, uv2)

func _add_cyl(key: String, a: Vector3, b: Vector3, r0: float, r1: float, color: Color,
		radial: int = 6, ao: float = 1.0, uv2: Vector2 = Vector2(0.0, 0.45)) -> void:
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
	_add_primitive(key, m, Transform3D(Basis(q), (a + b) * 0.5), color, ao, 0.05, 0.0, Vector2.ZERO, uv2)

func _add_sphere(key: String, center: Vector3, radius: float, color: Color, ao: float = 1.0,
		scale_y: float = 1.0, seg: int = 6, variation: float = 0.08,
		uv: Vector2 = Vector2.ZERO, uv2: Vector2 = Vector2(0.0, 1.0)) -> void:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = seg
	m.rings = maxi(3, seg / 2)
	var s := Vector3(1.0, scale_y, 1.0)
	_add_primitive(key, m, Transform3D(Basis().scaled(s), center), color, ao, variation, 0.0, uv, uv2)

func _commit_mesh(key: String) -> ArrayMesh:
	var st: SurfaceTool = builders[key]
	builders.erase(key)
	return st.commit()

func _rim_for_key(kn: String) -> float:
	if kn == "bridge-wood" or kn == "bridge-rope":
		return 0.7
	if kn == "lamp-stone":
		return 0.9
	if kn == "tree-trunks":
		return 0.25
	return 0.0

func _commit_builder(key: String, parent: Node3D, node_name: String, rim_base: float = 0.0,
		mat_override: ShaderMaterial = null) -> MeshInstance3D:
	var st: SurfaceTool = builders[key]
	builders.erase(key)
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	var mat: ShaderMaterial = mat_override
	if mat == null:
		mat = _lit_material()
		materials.append(mat)
		base_rim[mat] = rim_base
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mi)
	return mi

func _commit_all_builders() -> void:
	var keys: Array = builders.keys()
	for key in keys:
		var kn: String = str(key)
		if kn == "foliage":
			continue
		var mi := _commit_builder(kn, self, kn, _rim_for_key(kn))
		mi.name = kn
	if builders.has("foliage"):
		var fmi := _commit_builder("foliage", self, "Foliage", 0.0, leaves_mat)
		fmi.name = "Foliage"

# ---------------------------------------------------------------- 地形 / 水体 / 远山

func _build_occluders() -> void:
	occluders.clear()
	for t in TREE_DEFS:
		occluders.append({"x": float(t[0]), "z": float(t[1]), "r": 0.85 * float(t[2]), "s": 0.75})
	for b in BUSH_DEFS:
		occluders.append({"x": float(b[0]), "z": float(b[1]), "r": 0.55 * float(b[2]), "s": 0.5})
	for r in ROCK_DEFS:
		occluders.append({"x": float(r[0]), "z": float(r[1]), "r": maxf(0.5, float(r[2]) * 1.25), "s": 0.55})
	for cd in LANTERN_DEFS:
		occluders.append({"x": float(cd[0]), "z": float(cd[1]), "r": 0.5, "s": 0.7})
	for px in [-3.1, 3.1]:
		for dz in [-0.8, 0.8]:
			occluders.append({"x": px, "z": BRIDGE_Z + dz, "r": 0.45, "s": 0.8})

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
	var st: SurfaceTool = _builder("ground")
	var nx: int = 44
	var nz: int = 42
	for ix in nx:
		for iz in nz:
			var x0: float = -22.0 + 44.0 * float(ix) / float(nx)
			var x1: float = -22.0 + 44.0 * float(ix + 1) / float(nx)
			var z0: float = -20.0 + 42.0 * float(iz) / float(nz)
			var z1: float = -20.0 + 42.0 * float(iz + 1) / float(nz)
			var p00 := Vector3(x0, height_at(x0, z0), z0)
			var p10 := Vector3(x1, height_at(x1, z0), z0)
			var p11 := Vector3(x1, height_at(x1, z1), z1)
			var p01 := Vector3(x0, height_at(x0, z1), z1)
			for tt in [[p00, p11, p10], [p00, p01, p11]]:
				var a: Vector3 = tt[0]
				var b: Vector3 = tt[1]
				var c: Vector3 = tt[2]
				var cx: float = (a.x + b.x + c.x) / 3.0
				var cy: float = (a.y + b.y + c.y) / 3.0
				var cz: float = (a.z + b.z + c.z) / 3.0
				var hx: float = height_at(cx + 0.3, cz) - height_at(cx - 0.3, cz)
				var hz: float = height_at(cx, cz + 0.3) - height_at(cx, cz - 0.3)
				var slope: float = sqrt(hx * hx + hz * hz) / 0.6
				var hex: int = 0x5f7244
				var uv2 := Vector2(1.0, 1.0)
				if cy < 0.03:
					hex = 0x4a5a50
					uv2 = Vector2(0.0, 0.15)
				elif cy < 0.14:
					hex = 0x9c8a66
					uv2 = Vector2(0.2, 0.35)
				elif slope > 0.62:
					hex = 0x74604a
					uv2 = Vector2(0.45, 0.55)
				elif sin(cx * 1.3 + cz * 0.7) > 0.35:
					hex = 0x4f6338
				elif sin(cx * 0.6 - cz * 1.1) > 0.5:
					hex = 0x6c8048
				var cc: Color = _col(hex)
				var f: float = 0.9 + rng.randf() * 0.18
				var ao: float = _baked_ao(cx, cz)
				_tri_up(st, a, b, c, _with_var(cc, f), ao, uv2)

func _build_water() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nz: int = 46
	var cols: int = 6
	for iz in nz:
		var z0: float = -20.0 + 42.0 * float(iz) / float(nz)
		var z1: float = -20.0 + 42.0 * float(iz + 1) / float(nz)
		for j in cols:
			var u0: float = float(j) / float(cols)
			var u1: float = float(j + 1) / float(cols)
			var c0: float = stream_x(z0)
			var c1: float = stream_x(z1)
			var w0: float = water_half_width(z0) + 0.45
			var w1: float = water_half_width(z1) + 0.45
			var a := Vector3(c0 + (u0 * 2.0 - 1.0) * w0, WATER_Y, z0)
			var b := Vector3(c0 + (u1 * 2.0 - 1.0) * w0, WATER_Y, z0)
			var c := Vector3(c1 + (u1 * 2.0 - 1.0) * w1, WATER_Y, z1)
			var d := Vector3(c1 + (u0 * 2.0 - 1.0) * w1, WATER_Y, z1)
			var white := Color(1, 1, 1, 1)
			for tri in [[a, c, b, u0, u1, u1, z0, z1, z0], [a, d, c, u0, u0, u1, z0, z1, z1]]:
				var vs: Array = tri
				var pts := [vs[0], vs[1], vs[2]]
				var us := [vs[3], vs[4], vs[5]]
				var zs := [vs[6], vs[7], vs[8]]
				for k in 3:
					var vv: Vector3 = pts[k]
					var p2: Vector2 = Vector2(float(us[k]), float(zs[k]) * 0.1)
					st.set_color(white)
					st.set_normal(Vector3.UP)
					st.set_uv(p2)
					st.set_uv2(Vector2(0, 1))
					st.add_vertex(vv)
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://shaders/water.gdshader") as Shader
	water = MeshInstance3D.new()
	water.name = "Water"
	water.mesh = st.commit()
	water.material_override = water_mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(water)

func _build_mountains() -> void:
	for i in MOUNTAIN_DEFS.size():
		var md: Array = MOUNTAIN_DEFS[i]
		var m := CylinderMesh.new()
		m.top_radius = 0.35
		m.bottom_radius = float(md[2])
		m.height = float(md[3])
		m.radial_segments = 7
		m.rings = 2
		var c: Color = _col(MOUNTAIN_TONES[i % MOUNTAIN_TONES.size()])
		var tr := Transform3D(Basis(Vector3.UP, float(i) * 0.7), Vector3(float(md[0]), float(md[3]) * 0.5 - 1.2, float(md[1])))
		_add_primitive("far", m, tr, c, 1.0, 0.08, 0.0, Vector2.ZERO, Vector2(0.0, 1.0))

func _build_rocks() -> void:
	for rd in ROCK_DEFS:
		var x: float = float(rd[0])
		var z: float = float(rd[1])
		var r: float = float(rd[2])
		var h: float = float(rd[3])
		var c: Color = _col(ROCK_TONES[rng.randi_range(0, ROCK_TONES.size() - 1)])
		_add_rock_at(Vector3(x, height_at(x, z) + h * 0.30, z), r, h / maxf(r, 0.01) * 0.8, c, 0.16)

func _add_rock_at(center: Vector3, radius: float, sy: float, color: Color, jitter: float) -> void:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 6
	m.rings = 3
	var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.0, sy, 1.0))
	_add_primitive("rocks", m, Transform3D(b, center), color, 1.0, 0.08, jitter, Vector2.ZERO, Vector2(0.25, 1.0))

# ---------------------------------------------------------------- 树 / 灌木 / 桥 / 石灯

func _build_trees_and_bushes() -> void:
	for t in TREE_DEFS:
		_tree_at(float(t[0]), float(t[1]), float(t[2]))
	for b in BUSH_DEFS:
		var x: float = float(b[0])
		var z: float = float(b[1])
		var s: float = float(b[2])
		var v: float = rng.randf()
		var br: float = 0.85 + rng.randf() * 0.2
		_add_sphere("foliage", Vector3(x, height_at(x, z) + s * 0.5, z), s, Color(br, br, br, 1.0),
			1.0, 0.8, 5, 0.0, Vector2(v, 0.0), Vector2(0.0, 0.9))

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
		var p := Vector3(x + cos(a) * rr, base + h + rng.randf_range(-0.3, 0.6) * scale, z + sin(a) * rr)
		var v: float = rng.randf()
		var br: float = 0.85 + rng.randf() * 0.2
		_add_sphere("foliage", p, (0.65 + rng.randf() * 0.4) * scale, Color(br, br, br, 1.0),
			1.0, 0.78, 6, 0.0, Vector2(v, 0.0), Vector2(0.0, 0.9))

func _build_bridge() -> void:
	for i in 17:
		var x: float = -3.36 + float(i) * 0.42
		var c: Color = _col(0x9a724c if i % 3 == 0 else 0x866044)
		_add_box("bridge-wood", Vector3(x, BRIDGE_DECK_Y + rng.randf_range(-0.01, 0.01), BRIDGE_Z),
			Vector3(0.37, 0.09, 1.85), c, rng.randf_range(-0.01, 0.01), 1.0, Vector2(0.0, 0.75))
	for dz in [-0.68, 0.68]:
		_add_box("bridge-wood", Vector3(0.0, BRIDGE_DECK_Y - 0.13, BRIDGE_Z + float(dz)),
			Vector3(7.2, 0.16, 0.17), _col(0x704c30), 0.0, 1.0, Vector2(0.0, 0.6))
	var post_tops: Array[Vector3] = []
	for px in [-3.1, 3.1]:
		for dz in [-0.8, 0.8]:
			var pz: float = BRIDGE_Z + float(dz)
			var base: float = height_at(px, pz) - 0.25
			var top: float = BRIDGE_DECK_Y + 0.95
			_add_box("bridge-wood", Vector3(px, (top + base) * 0.5, pz),
				Vector3(0.15, top - base, 0.15), _col(0x6a4830), 0.0, 1.0, Vector2(0.0, 0.7))
			post_tops.append(Vector3(px, top, pz))
			_add_cyl("bridge-wood", Vector3(px, base + 0.35, pz), Vector3(px * 0.86, BRIDGE_DECK_Y - 0.10, pz),
				0.05, 0.05, _col(0x5a3c26), 4)
	for dz2 in [-0.8, 0.8]:
		var pz2: float = BRIDGE_Z + float(dz2)
		var pts: Array[Vector3] = []
		for k in 5:
			var x2: float = -3.1 + 1.55 * float(k)
			var y2: float = BRIDGE_DECK_Y + 0.92 - (0.0 if k == 0 or k == 4 else (0.05 + (0.10 if k == 2 else 0.0)))
			pts.append(Vector3(x2, y2, pz2))
		for k in 4:
			_add_cyl("bridge-rope", pts[k], pts[k + 1], 0.03, 0.03, _col(0xbfa77f), 4, 1.0, Vector2(0.0, 0.5))
		for px2 in [-2.3, -0.78, 0.78, 2.3]:
			var y3: float = BRIDGE_DECK_Y + 0.85 - cos((px2 / 3.1) * PI * 0.5) * 0.08
			_add_cyl("bridge-rope", Vector3(px2, y3 - 0.68, pz2), Vector3(px2, y3, pz2), 0.017, 0.017, _col(0xa8906d), 4, 1.0, Vector2(0.0, 0.5))

func _build_lanterns() -> void:
	lamp_glass_mat = ShaderMaterial.new()
	lamp_glass_mat.shader = load("res://shaders/lantern_glass.gdshader") as Shader
	lamp_glass_mat.set_shader_parameter("glow_color", Color(1.0, 0.64, 0.26))
	lamp_glass_mat.set_shader_parameter("emission", 0.15)
	lamp_glass_mat.set_shader_parameter("alpha", 0.82)
	lamp_halo_mat = ShaderMaterial.new()
	lamp_halo_mat.shader = load("res://shaders/halo.gdshader") as Shader
	lamp_halo_mat.set_shader_parameter("color", Color(1.0, 0.62, 0.24))
	lamp_halo_mat.set_shader_parameter("strength", 0.0)
	for i in LANTERN_DEFS.size():
		var ld: Array = LANTERN_DEFS[i]
		var x: float = float(ld[0])
		var z: float = float(ld[1])
		var by: float = height_at(x, z)
		var stone: Color = _col(0x7d837f)
		var stone2: Color = _col(0x8a908b)
		var stone_dark: Color = _col(0x6f7672)
		_add_cyl("lamp-stone", Vector3(x, by - 0.05, z), Vector3(x, by + 0.16, z), 0.34, 0.30, stone, 6, 1.0, Vector2(0.0, 0.9))
		_add_cyl("lamp-stone", Vector3(x, by + 0.16, z), Vector3(x, by + 0.95, z), 0.13, 0.11, stone2, 6, 1.0, Vector2(0.0, 0.9))
		_add_box("lamp-stone", Vector3(x, by + 1.0, z), Vector3(0.52, 0.09, 0.52), stone, 0.0, 1.0, Vector2(0.0, 0.85))
		for dx in [-0.19, 0.19]:
			for dz in [-0.19, 0.19]:
				_add_box("lamp-stone", Vector3(x + float(dx), by + 1.25, z + float(dz)),
					Vector3(0.06, 0.40, 0.06), stone_dark, 0.0, 1.0, Vector2(0.0, 0.8))
		var cap := CylinderMesh.new()
		cap.top_radius = 0.03
		cap.bottom_radius = 0.44
		cap.height = 0.24
		cap.radial_segments = 6
		_add_primitive("lamp-stone", cap, Transform3D(Basis(), Vector3(x, by + 1.58, z)),
			stone_dark, 1.0, 0.06, 0.0, Vector2.ZERO, Vector2(0.0, 1.0))
		_add_sphere("lamp-stone", Vector3(x, by + 1.74, z), 0.075, stone_dark, 1.0, 1.0, 5, 0.05,
			Vector2.ZERO, Vector2(0.0, 1.0))
		var core_mesh := CylinderMesh.new()
		core_mesh.top_radius = 0.085
		core_mesh.bottom_radius = 0.10
		core_mesh.height = 0.28
		core_mesh.radial_segments = 6
		var core := MeshInstance3D.new()
		core.name = "LanternCore%d" % i
		core.mesh = core_mesh
		core.material_override = lamp_glass_mat
		core.position = Vector3(x, by + 1.26, z)
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(core)
		lamp_cores.append(core)
		var halo_mesh := SphereMesh.new()
		halo_mesh.radius = 0.56
		halo_mesh.height = 1.12
		halo_mesh.radial_segments = 20
		halo_mesh.rings = 12
		var halo := MeshInstance3D.new()
		halo.name = "LanternHalo%d" % i
		halo.mesh = halo_mesh
		halo.material_override = lamp_halo_mat
		halo.position = Vector3(x, by + 1.26, z)
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(halo)
		lamp_halos.append(halo)
		var light := OmniLight3D.new()
		light.name = "LanternLight%d" % i
		light.light_color = Color(1.0, 0.70, 0.36)
		light.light_energy = 0.0
		light.omni_range = 8.0
		light.omni_attenuation = 2.0
		light.shadow_enabled = false
		light.position = Vector3(x, by + 1.26, z)
		add_child(light)
		lamp_lights.append(light)

# ---------------------------------------------------------------- 草 / 花

func _tri_any(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	if n.length_squared() < 0.0000001:
		return
	n = n.normalized()
	_set_vertex(st, a, n, color, Vector2.ZERO, Vector2(0.0, 0.9))
	_set_vertex(st, b, n, color, Vector2.ZERO, Vector2(0.0, 0.9))
	_set_vertex(st, c, n, color, Vector2.ZERO, Vector2(0.0, 0.9))

func _build_grass_and_flowers() -> void:
	var st: SurfaceTool = _builder("grass-blade")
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
	mm.instance_count = GRASS_COUNT
	grass_mat = ShaderMaterial.new()
	grass_mat.shader = load("res://shaders/grass.gdshader") as Shader
	var gi: int = 0
	var guard: int = 0
	while gi < GRASS_COUNT and guard < GRASS_COUNT * 8:
		guard += 1
		var x: float = rng.randf_range(-14.5, 14.5)
		var z: float = rng.randf_range(-15.5, 19.5)
		if height_at(x, z) < 0.12:
			continue
		if absf(z - BRIDGE_Z) < 1.25 and absf(x) < 3.9:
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

	# 花：MultiMesh，按季节控制 visible_instance_count（春满开 → 冬 0）
	var fm := SphereMesh.new()
	fm.radius = 0.042
	fm.height = 0.084
	fm.radial_segments = 5
	fm.rings = 3
	_add_primitive("flower-blob", fm, Transform3D(), Color(1, 1, 1, 1), 1.0, 0.0, 0.0,
		Vector2.ZERO, Vector2(0.0, 0.75))
	var flower_mesh: ArrayMesh = _commit_mesh("flower-blob")
	var fmm := MultiMesh.new()
	fmm.transform_format = MultiMesh.TRANSFORM_3D
	fmm.use_colors = true
	fmm.mesh = flower_mesh
	fmm.instance_count = FLOWER_COUNT
	flower_mat = _lit_material()
	materials.append(flower_mat)
	base_rim[flower_mat] = 0.0
	var fi: int = 0
	var fguard: int = 0
	while fi < FLOWER_COUNT and fguard < FLOWER_COUNT * 10:
		fguard += 1
		var x: float = rng.randf_range(-10.0, 10.0)
		var z: float = rng.randf_range(-12.0, 17.0)
		if height_at(x, z) < 0.16:
			continue
		if absf(z - BRIDGE_Z) < 1.4 and absf(x) < 4.2:
			continue
		var y: float = height_at(x, z) + rng.randf_range(0.14, 0.26)
		var s: float = rng.randf_range(0.55, 1.15)
		fmm.set_instance_transform(fi, Transform3D(Basis().scaled(Vector3(s, s, s)), Vector3(x, y, z)))
		fmm.set_instance_color(fi, _col(FLOWER_TONES[rng.randi_range(0, FLOWER_TONES.size() - 1)]))
		fi += 1
	fmm.visible_instance_count = fi
	flowers = MultiMeshInstance3D.new()
	flowers.name = "Flowers"
	flowers.multimesh = fmm
	flowers.material_override = flower_mat
	flowers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flowers.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(flowers)

# ---------------------------------------------------------------- 粒子 / 天气 FX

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

func _make_fx(node_name: String, amount: int, lifetime: float, quad: QuadMesh, mat: StandardMaterial3D) -> CPUParticles3D:
	quad.material = mat
	var p := CPUParticles3D.new()
	p.name = node_name
	p.amount = amount
	p.lifetime = lifetime
	p.preprocess = lifetime
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	p.visible = false
	add_child(p)
	return p

func _fx_material(color: Color, additive: bool, billboard: int, texture: Texture2D = null) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = billboard
	m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	m.vertex_color_use_as_albedo = true
	if texture != null:
		m.albedo_texture = texture
	return m

func _build_fireflies_and_weather_fx() -> void:
	soft_tex = _radial_texture(32, 1.6)
	shadow_tex = _radial_texture(64, 1.35)

	# 雨丝：细长竖 quad（billboard fixed Y），从高空落下
	var rq := QuadMesh.new()
	rq.size = Vector2(0.03, 0.68)
	var rmat := _fx_material(Color(0.72, 0.83, 0.96, 0.58), false, BaseMaterial3D.BILLBOARD_FIXED_Y)
	rain_fx = _make_fx("RainFX", 640, 1.05, rq, rmat)
	rain_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain_fx.emission_box_extents = Vector3(11.0, 0.25, 11.0)
	rain_fx.position = Vector3(1.5, 9.0, 3.0)
	rain_fx.direction = Vector3(0.14, -1.0, 0.06)
	rain_fx.spread = 3.0
	rain_fx.gravity = Vector3(0.6, -4.0, 0.0)
	rain_fx.initial_velocity_min = 10.0
	rain_fx.initial_velocity_max = 14.0
	rain_fx.scale_amount_min = 0.8
	rain_fx.scale_amount_max = 1.35
	rain_fx.color = Color(0.72, 0.83, 0.96, 0.58)

	# 雪：圆软片，慢落带漂移
	var sq := QuadMesh.new()
	sq.size = Vector2(0.085, 0.085)
	var smat := _fx_material(Color(0.94, 0.97, 1.0, 0.92), false, BaseMaterial3D.BILLBOARD_ENABLED, soft_tex)
	snow_fx = _make_fx("SnowFX", 300, 6.0, sq, smat)
	snow_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow_fx.emission_box_extents = Vector3(11.0, 0.5, 11.0)
	snow_fx.position = Vector3(1.5, 7.2, 3.0)
	snow_fx.direction = Vector3(0.12, -1.0, 0.08)
	snow_fx.spread = 28.0
	snow_fx.gravity = Vector3(0.35, -0.25, 0.15)
	snow_fx.initial_velocity_min = 0.55
	snow_fx.initial_velocity_max = 1.35
	snow_fx.scale_amount_min = 0.55
	snow_fx.scale_amount_max = 1.25
	snow_fx.angle_min = 0.0
	snow_fx.angle_max = 360.0
	snow_fx.color = Color(0.94, 0.97, 1.0, 0.92)

	# 花瓣（春）：粉白小片
	var pq := QuadMesh.new()
	pq.size = Vector2(0.095, 0.07)
	var pmat := _fx_material(Color(1.0, 0.74, 0.84, 0.92), false, BaseMaterial3D.BILLBOARD_ENABLED, soft_tex)
	petal_fx = _make_fx("PetalFX", 72, 6.0, pq, pmat)
	petal_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	petal_fx.emission_box_extents = Vector3(9.0, 0.4, 9.0)
	petal_fx.position = Vector3(1.5, 5.4, 3.0)
	petal_fx.direction = Vector3(0.25, -1.0, 0.12)
	petal_fx.spread = 34.0
	petal_fx.gravity = Vector3(0.45, -0.55, 0.20)
	petal_fx.initial_velocity_min = 0.30
	petal_fx.initial_velocity_max = 0.95
	petal_fx.scale_amount_min = 0.6
	petal_fx.scale_amount_max = 1.25
	petal_fx.angle_min = 0.0
	petal_fx.angle_max = 360.0
	petal_fx.angular_velocity_min = -90.0
	petal_fx.angular_velocity_max = 90.0
	petal_fx.color = Color(1.0, 0.74, 0.84, 0.92)

	# 落叶（秋 / 风）：橙黄小片
	var lq := QuadMesh.new()
	lq.size = Vector2(0.115, 0.085)
	var lmat := _fx_material(Color(0.90, 0.55, 0.22, 0.94), false, BaseMaterial3D.BILLBOARD_ENABLED, soft_tex)
	leaf_fx = _make_fx("LeafFX", 84, 5.5, lq, lmat)
	leaf_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	leaf_fx.emission_box_extents = Vector3(9.0, 0.4, 9.0)
	leaf_fx.position = Vector3(1.5, 5.6, 3.0)
	leaf_fx.direction = Vector3(0.4, -1.0, 0.18)
	leaf_fx.spread = 36.0
	leaf_fx.gravity = Vector3(0.75, -0.65, 0.30)
	leaf_fx.initial_velocity_min = 0.3
	leaf_fx.initial_velocity_max = 1.0
	leaf_fx.scale_amount_min = 0.6
	leaf_fx.scale_amount_max = 1.3
	leaf_fx.angle_min = 0.0
	leaf_fx.angle_max = 360.0
	leaf_fx.angular_velocity_min = -120.0
	leaf_fx.angular_velocity_max = 120.0
	leaf_fx.color = Color(0.90, 0.55, 0.22, 0.94)

	# 萤火虫（夜）：加法软点
	var fq := QuadMesh.new()
	fq.size = Vector2(0.13, 0.13)
	var fmat := _fx_material(Color(1.0, 0.72, 0.32, 0.85), true, BaseMaterial3D.BILLBOARD_ENABLED, soft_tex)
	firefly_fx = _make_fx("FireflyFX", 30, 7.0, fq, fmat)
	firefly_fx.preprocess = 7.0
	firefly_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	firefly_fx.emission_sphere_radius = 4.2
	firefly_fx.position = Vector3(1.0, 1.5, 4.0)
	firefly_fx.direction = Vector3(0.0, 1.0, 0.0)
	firefly_fx.spread = 180.0
	firefly_fx.gravity = Vector3.ZERO
	firefly_fx.initial_velocity_min = 0.05
	firefly_fx.initial_velocity_max = 0.22
	firefly_fx.scale_amount_min = 0.35
	firefly_fx.scale_amount_max = 0.9
	firefly_fx.color = Color(1.0, 0.72, 0.32, 0.85)

# ---------------------------------------------------------------- 投影影 / 接触 AO（GT-R17 fallback）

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

func _shadow_surface_y(x: float, z: float) -> float:
	if height_at(x, z) < 0.03:
		return 0.055
	return height_at(x, z) + 0.10

func _build_decals() -> void:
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
	for cd in LANTERN_DEFS:
		_shadow_spec(Vector3(float(cd[0]), height_at(float(cd[0]), float(cd[1])) + 0.03, float(cd[1])),
			0.45, 2.3, "lamp", 0.62)
	for px in [-3.1, 3.1]:
		for dz in [-0.8, 0.8]:
			var pz: float = BRIDGE_Z + float(dz)
			_shadow_spec(Vector3(px, height_at(px, pz) + 0.03, pz), 0.32, 2.0, "bridge", 0.66, 1.1)
	_shadow_spec(Vector3(0.0, 0.05, BRIDGE_Z), 1.35, 1.1, "bridge", 0.5, 1.0)

	shadow_mat = ShaderMaterial.new()
	shadow_mat.shader = load("res://shaders/shadow_strip.gdshader") as Shader
	shadow_mat.set_shader_parameter("decal_color", Color(0.015, 0.025, 0.035, 0.80))
	shadow_mat.set_shader_parameter("opacity", 1.0)
	shadow_root = Node3D.new()
	shadow_root.name = "SunShadows"
	add_child(shadow_root)
	shadow_full = _build_shadow_strips(shadow_specs, "ShadowStrips")
	shadow_root.add_child(shadow_full)

	char_shadow_mat = ShaderMaterial.new()
	char_shadow_mat.shader = load("res://shaders/decal.gdshader") as Shader
	char_shadow_mat.set_shader_parameter("decal_color", Color(0.015, 0.025, 0.035, 0.72))
	char_shadow_mat.set_shader_parameter("opacity", 1.0)
	char_shadow = MeshInstance3D.new()
	char_shadow.name = "CharacterShadow"
	char_shadow.mesh = _make_decal_quad()
	char_shadow.material_override = char_shadow_mat
	char_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	char_shadow.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	shadow_root.add_child(char_shadow)

	ao_base_specs.clear()
	for o in occluders:
		var x: float = float(o["x"])
		var z: float = float(o["z"])
		var y: float = 0.055
		if height_at(x, z) > 0.05:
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
	add_child(ao_field)
	ao_field.set_meta("quad_mesh", _make_decal_quad())
	_rebuild_ao()

func _add_strip_vertex(st: SurfaceTool, p: Vector3, uv: Vector2, alpha: float) -> void:
	st.set_uv(uv)
	st.set_normal(Vector3.UP)
	st.set_color(Color(1, 1, 1, alpha))
	st.add_vertex(p)

func _build_shadow_strips(specs: Array[Dictionary], node_name: String) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dir := Vector3(-_last_key_dir.x, 0.0, -_last_key_dir.z)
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
	shadow_full = _build_shadow_strips(shadow_specs, "ShadowStrips")
	shadow_root.add_child(shadow_full)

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
	ao_field.visible = true

func update_character_shadow(pos: Vector3, strength: float) -> void:
	if char_shadow == null:
		return
	var x: float = pos.x
	var z: float = pos.z
	var gy: float = _shadow_surface_y(x, z)
	if absf(z - BRIDGE_Z) <= 0.95 and absf(x) <= 3.5:
		gy = BRIDGE_DECK_Y + 0.035
		strength *= 0.55
	var dir := Vector3(-_last_key_dir.x, 0.0, -_last_key_dir.z)
	if dir.length_squared() < 0.0001:
		dir = Vector3(1, 0, 0)
	dir = dir.normalized()
	var side := Vector3(-dir.z, 0.0, dir.x)
	var length: float = 1.75 + 0.85 * clampf(1.0 - _last_key_dir.y, 0.0, 1.0)
	var width: float = 0.74
	var cp := Vector3(x + dir.x * length * 0.5, gy, z + dir.z * length * 0.5)
	char_shadow.transform = Transform3D(Basis(dir * length, Vector3.UP, side * width), cp)
	char_shadow_mat.set_shader_parameter("opacity", clampf(strength, 0.0, 1.0))
	char_shadow.visible = strength > 0.04

# ---------------------------------------------------------------- 视觉状态应用

func apply_visuals(v: Dictionary, t: float, motion: bool, dt: float, char_pos: Vector3) -> void:
	var sw: PackedFloat32Array = v["season_weights"]
	var ww: PackedFloat32Array = v["weather_weights"]
	var sig := PackedFloat32Array([
		float(v["hour"]), sw[0], sw[1], sw[2], sw[3], ww[0], ww[1], ww[2], ww[3],
		1.0 if motion else 0.0,
	])
	# 慢速 uniform（光照/季节/天气色）：仅当小时或权重变化时重发，暂停态/采样态大幅降低 CPU set 调用
	if not _slow_init or sig != _slow_sig:
		_slow_init = true
		_slow_sig = sig
		_apply_slow(v, motion, dt)
	# 快速 uniform：时间相位（水波/草/叶风摆）与闪电脉冲
	if leaves_mat != null:
		leaves_mat.set_shader_parameter("time", t)
	if grass_mat != null:
		grass_mat.set_shader_parameter("time", t)
	if water_mat != null:
		water_mat.set_shader_parameter("time", t)
	var lightning: float = float(v["lightning"])
	if absf(lightning - _last_lightning) > 0.001:
		_last_lightning = lightning
		for mat in materials:
			if mat != null:
				mat.set_shader_parameter("lightning", lightning)
		if leaves_mat != null:
			leaves_mat.set_shader_parameter("lightning", lightning)
		if grass_mat != null:
			grass_mat.set_shader_parameter("lightning", lightning)
		if water_mat != null:
			water_mat.set_shader_parameter("lightning", lightning)
	update_character_shadow(char_pos, _last_shadow_strength)

func _apply_slow(v: Dictionary, motion: bool, dt: float) -> void:
	var key_dir: Vector3 = v["key_dir"]
	var key_col: Color = v["key_color"]
	var key_energy: float = float(v["key_energy"])
	var fill_dir: Vector3 = v["fill_dir"]
	var fill_col: Color = v["fill_color"]
	var fill_energy: float = float(v["fill_energy"])
	var ambient_energy: float = float(v["ambient_energy"])
	var ambient_sky: Color = v["ambient_sky"]
	var ambient_ground: Color = v["ambient_ground"]
	var top_energy: float = float(v["top_energy"])
	var fog_density: float = float(v["fog_density"])
	var fog_col: Color = v["fog_color"]
	var snow_cover: float = float(v["snow_cover"])
	var ground_tint_c: Color = v["ground_tint"]
	var ground_tint := Vector3(ground_tint_c.r, ground_tint_c.g, ground_tint_c.b)
	var lightning: float = float(v["lightning"])
	var wind: float = float(v["wind"])
	var rain: float = float(v["rain"])
	var snowfall: float = float(v["snowfall"])
	var ice: float = float(v["ice"])
	var lamp: float = float(v["lamp"])
	var firefly: float = float(v["firefly"])
	var cloud: float = float(v["cloud"])
	var is_moon: bool = bool(v["is_moon"])
	var rim_col := Color("cfe8ff")
	_last_key_dir = key_dir
	_last_lightning = lightning

	for mat in materials:
		if mat == null:
			continue
		mat.set_shader_parameter("sun_dir", key_dir)
		mat.set_shader_parameter("sun_color", key_col)
		mat.set_shader_parameter("sun_energy", key_energy)
		mat.set_shader_parameter("fill_dir", fill_dir)
		mat.set_shader_parameter("fill_color", fill_col)
		mat.set_shader_parameter("fill_energy", fill_energy)
		mat.set_shader_parameter("ambient_energy", ambient_energy)
		mat.set_shader_parameter("ambient_sky", ambient_sky)
		mat.set_shader_parameter("ambient_ground", ambient_ground)
		mat.set_shader_parameter("top_energy", top_energy)
		mat.set_shader_parameter("fog_density", fog_density)
		mat.set_shader_parameter("fog_color", fog_col)
		mat.set_shader_parameter("snow_cover", snow_cover)
		mat.set_shader_parameter("ground_tint", ground_tint)
		mat.set_shader_parameter("ao_strength", 1.0)
		mat.set_shader_parameter("lightning", lightning)
		mat.set_shader_parameter("rim_strength", 0.95 * float(base_rim.get(mat, 0.0)))
		mat.set_shader_parameter("rim_color", rim_col)

	if leaves_mat != null:
		leaves_mat.set_shader_parameter("wind", wind)
		leaves_mat.set_shader_parameter("sun_dir", key_dir)
		leaves_mat.set_shader_parameter("sun_color", key_col)
		leaves_mat.set_shader_parameter("sun_energy", key_energy)
		leaves_mat.set_shader_parameter("fill_dir", fill_dir)
		leaves_mat.set_shader_parameter("fill_color", fill_col)
		leaves_mat.set_shader_parameter("fill_energy", fill_energy)
		leaves_mat.set_shader_parameter("ambient_energy", ambient_energy)
		leaves_mat.set_shader_parameter("ambient_sky", ambient_sky)
		leaves_mat.set_shader_parameter("ambient_ground", ambient_ground)
		leaves_mat.set_shader_parameter("top_energy", top_energy)
		leaves_mat.set_shader_parameter("fog_density", fog_density)
		leaves_mat.set_shader_parameter("fog_color", fog_col)
		leaves_mat.set_shader_parameter("leaf_a", v["leaf_a"])
		leaves_mat.set_shader_parameter("leaf_b", v["leaf_b"])
		leaves_mat.set_shader_parameter("blossom_color", v["leaf_blossom"])
		leaves_mat.set_shader_parameter("blossom", float(v["blossom"]))
		leaves_mat.set_shader_parameter("leaf_retention", float(v["leaf_retention"]))
		leaves_mat.set_shader_parameter("snow_cover", snow_cover)
		leaves_mat.set_shader_parameter("lightning", lightning)
		leaves_mat.set_shader_parameter("rim_strength", 0.35)
		leaves_mat.set_shader_parameter("rim_color", rim_col)

	if grass_mat != null:
		grass_mat.set_shader_parameter("wind", wind)
		grass_mat.set_shader_parameter("sun_dir", key_dir)
		grass_mat.set_shader_parameter("sun_color", key_col)
		grass_mat.set_shader_parameter("sun_energy", key_energy)
		grass_mat.set_shader_parameter("fill_dir", fill_dir)
		grass_mat.set_shader_parameter("fill_color", fill_col)
		grass_mat.set_shader_parameter("fill_energy", fill_energy)
		grass_mat.set_shader_parameter("ambient_energy", ambient_energy)
		grass_mat.set_shader_parameter("ambient_sky", ambient_sky)
		grass_mat.set_shader_parameter("ambient_ground", ambient_ground)
		grass_mat.set_shader_parameter("top_energy", top_energy)
		grass_mat.set_shader_parameter("fog_density", fog_density)
		grass_mat.set_shader_parameter("fog_color", fog_col)
		grass_mat.set_shader_parameter("grass_target", v["grass_target"])
		grass_mat.set_shader_parameter("snow_cover", snow_cover)
		grass_mat.set_shader_parameter("lightning", lightning)

	if water_mat != null:
		water_mat.set_shader_parameter("motion", 1.0 if motion else 0.0)
		water_mat.set_shader_parameter("wind", wind)
		water_mat.set_shader_parameter("rain", rain)
		water_mat.set_shader_parameter("ice", ice)
		water_mat.set_shader_parameter("lightning", lightning)
		water_mat.set_shader_parameter("sun_dir", key_dir)
		water_mat.set_shader_parameter("sun_color", key_col)
		water_mat.set_shader_parameter("sun_energy", key_energy)
		water_mat.set_shader_parameter("shallow_color", v["water_shallow"])
		water_mat.set_shader_parameter("deep_color", v["water_deep"])
		water_mat.set_shader_parameter("sky_tint", v["sky_horizon"] if not is_moon else Color("#2a3c66"))
		water_mat.set_shader_parameter("ambient_energy", ambient_energy)
		water_mat.set_shader_parameter("fog_density", fog_density)
		water_mat.set_shader_parameter("fog_color", fog_col)

	# 石灯：夜间发光 + 光晕 + 规范 OmniLight3D
	lamp_glass_mat.set_shader_parameter("emission", 0.12 + lamp * 2.7)
	lamp_glass_mat.set_shader_parameter("rim_strength", 0.9)
	lamp_halo_mat.set_shader_parameter("strength", lamp * 0.95)
	for i in lamp_halos.size():
		lamp_halos[i].visible = lamp > 0.05
	for i in lamp_lights.size():
		lamp_lights[i].light_energy = lamp * 6.0
		lamp_lights[i].visible = lamp > 0.05

	# 粒子：按季节/天气启停
	var precip: float = maxf(rain, snowfall)
	var rain_on: bool = rain > 0.02
	rain_fx.visible = rain_on
	rain_fx.emitting = rain_on
	var snow_on: bool = snowfall > 0.02
	snow_fx.visible = snow_on
	snow_fx.emitting = snow_on
	var petal_on: bool = float(v["petal_amount"]) > 0.05 and precip < 0.5
	petal_fx.visible = petal_on
	petal_fx.emitting = petal_on
	var leaves_on: bool = float(v["leaf_amount"]) > 0.05 and precip < 0.5
	leaf_fx.visible = leaves_on
	leaf_fx.emitting = leaves_on
	var firefly_on: bool = firefly > 0.05
	firefly_fx.visible = firefly_on
	firefly_fx.emitting = firefly_on

	# 花：按季节数量
	if flowers != null and flowers.multimesh != null:
		var total: int = flowers.multimesh.instance_count
		flowers.multimesh.visible_instance_count = clampi(int(round(float(total) * float(v["flower_amount"]))), 0, total)

	# 投影影：随关键光方向滑移（节流重建）+ 阴雨/雪减弱
	var shadow_strength: float = clampf(0.25 + 0.75 * clampf(key_energy / 1.4, 0.0, 1.0), 0.0, 1.0)
	shadow_strength *= (1.0 - cloud * 0.8) * (0.55 if is_moon else 1.0)
	_last_shadow_strength = shadow_strength
	shadow_mat.set_shader_parameter("opacity", shadow_strength)
	shadow_root.visible = shadow_strength > 0.04
	_shadow_rebuild_cd = maxf(0.0, _shadow_rebuild_cd - dt)
	if _shadow_sun.distance_to(key_dir) > 0.06 and _shadow_rebuild_cd <= 0.0:
		_shadow_sun = key_dir
		_shadow_rebuild_cd = 0.5
		_rebuild_static_shadows()

func update(t: float, motion: bool, dt: float) -> void:
	# 兼容初始调用：使用默认正午光照，初始视觉由 main 的 apply_visuals 覆盖
	if water_mat == null:
		return
	water_mat.set_shader_parameter("time", t)
	water_mat.set_shader_parameter("motion", 1.0 if motion else 0.0)
	if grass_mat != null:
		grass_mat.set_shader_parameter("time", t)
	if leaves_mat != null:
		leaves_mat.set_shader_parameter("time", t)
