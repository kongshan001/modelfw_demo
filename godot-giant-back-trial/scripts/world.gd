extends Node3D
# 《眠岳脊行》世界：巨神「眠岳」体表的峡谷（地形 / 骨廊 / 栈道 / 火塘 / 瀑布 / 云海 /
# 复用植被 / 叶卡 / 眠光点 / 小守灯角色模型）。
# 几何全部程序化生成，或复用 game-assets（CC0/项目原创）；光照走 GT-R17 fallback：
# 本机 GL Compatibility 直射光不可用 → 所有世界材质 unshaded + 自算光照 + shader 距离雾。

const TAU_F := 6.283185307
const SEED := 20261216

const TERRAIN_X0 := -26.0
const TERRAIN_X1 := 26.0
const TERRAIN_Z0 := -36.0
const TERRAIN_Z1 := 12.0
const TERRAIN_NX := 84
const TERRAIN_NZ := 76

const FIRE_POS := Vector3(0.0, 0.0, 4.2)
const WATERFALL_POS := Vector3(2.5, -3.3, -11.8)
const ARCH_Z := -8.6

# 复用 game-assets（见 CREDITS.md）
const TREE_GLB := "res://assets/shared/foliage-tree-chunju/tree-chunju-lod0-merged.glb"
const ROCK_GLB := "res://assets/shared/foliage-rock-taiyan/rock-taiyan-lod0-merged.glb"
const BUSH_GLB := "res://assets/shared/foliage-bush-xiuqiu/bush-xiuqiu-lod0-merged.glb"
const PLAYER_GLB := "res://assets/shared/kaykit-rogue-hooded/Rogue_Hooded.glb"

const TEX_MOSS := "res://assets/textures/moss_path.png"
const TEX_ROCK := "res://assets/textures/canyon_rock.png"
const TEX_MOSS_V2 := "res://assets/textures/moss_path_v2.png"
const TEX_ROCK_V2 := "res://assets/textures/canyon_rock_v2.png"
const TEX_BARK := "res://assets/textures/ancient_bark.png"
const TEX_WATER := "res://assets/textures/waterfall.png"
const TEX_CLOUD := "res://assets/textures/cloud_sea.png"
const TEX_LEAF_RED := "res://assets/textures/leaf_card_red.png"
const TEX_LEAF_GREEN := "res://assets/textures/leaf_card_green.png"

# [x, z, scale, yaw]
const TREE_DEFS := [
	[-7.2, 4.6, 1.05, 0.4], [4.9, 3.0, 0.95, 1.7], [-5.8, -1.4, 1.12, 2.6],
	[6.1, -4.2, 1.02, 0.9], [-5.6, -6.6, 0.96, 3.4], [5.4, -8.4, 0.88, 4.2],
	[-8.6, 7.6, 1.28, 1.1], [8.8, 1.4, 1.16, 2.2], [-9.4, -4.8, 1.22, 0.2],
	[9.6, -5.6, 1.10, 5.0],
]

const ROCK_DEFS := [
	[-3.3, 7.6, 0.42, 0.3], [3.1, 1.2, 0.46, 1.4], [-2.9, -3.0, 0.40, 2.1],
	[3.5, -5.0, 0.46, 0.8], [-4.8, 8.4, 0.62, 0.5], [5.7, -1.0, 0.68, 2.9],
	[-6.2, 2.0, 0.72, 1.9], [7.2, 5.0, 0.74, 3.7], [-5.3, -7.6, 0.58, 0.1],
	[5.3, -6.8, 0.54, 4.4], [-8.6, -3.6, 0.85, 2.5], [8.4, -9.2, 0.80, 1.2],
]

const BUSH_DEFS := [
	[-2.15, 5.3, 0.92, 0.2], [2.25, 2.6, 0.86, 1.3], [-2.30, 0.2, 0.82, 2.4],
	[2.42, -2.8, 0.90, 0.7], [-2.25, -5.6, 0.86, 3.2], [2.55, -6.9, 0.80, 4.0],
]

# 骨廊：3 道完整肋骨拱 + 5 根侧肋（共 8）
const RIB_DEFS := [
	{"kind": "arch", "z": -8.4, "x": 3.3, "h": 4.9, "bow": -0.9, "r": 0.36},
	{"kind": "arch", "z": -9.4, "x": 3.6, "h": 5.6, "bow": -0.2, "r": 0.33},
	{"kind": "arch", "z": -10.3, "x": 3.0, "h": 4.4, "bow": 0.1, "r": 0.27},
	{"kind": "side", "x": -3.6, "z": -6.2, "tx": -5.6, "tz": -6.9, "h": 3.2, "r": 0.24, "bend": -0.4},
	{"kind": "side", "x": 3.9, "z": -3.2, "tx": 6.2, "tz": -3.8, "h": 3.6, "r": 0.26, "bend": 0.4},
	{"kind": "side", "x": -4.2, "z": 1.6, "tx": -6.4, "tz": 2.4, "h": 4.2, "r": 0.30, "bend": -0.5},
	{"kind": "side", "x": 4.4, "z": 6.8, "tx": 6.8, "tz": 6.2, "h": 3.8, "r": 0.28, "bend": 0.5},
	{"kind": "side", "x": -3.4, "z": -2.2, "tx": -4.6, "tz": -3.0, "h": 2.5, "r": 0.20, "bend": -0.2},
]

# 贴图材质注册（便于迭代切换 use_texture）
var terrain_mat: ShaderMaterial
var wood_mat: ShaderMaterial
var leaf_red_mat: ShaderMaterial
var leaf_green_mat: ShaderMaterial
var waterfall_mat: ShaderMaterial
var cloud_mat: ShaderMaterial
var rib_mat: ShaderMaterial
var rock_mat: ShaderMaterial
var star_mat: ShaderMaterial
var fire_active_mat: ShaderMaterial

var lit_mats: Array[ShaderMaterial] = []       # 含 lighting.gdshaderinc 的材质
var fog_mats: Array[ShaderMaterial] = []       # 所有带 fog_density/fog_color 的材质
var textured_mats: Array[ShaderMaterial] = []  # 带 use_texture 的材质

var terrain_mi: MeshInstance3D
var terrain_mesh: ArrayMesh
var terrain_tris := 0
var ribs_mi: MeshInstance3D
var rib_count := 0
var walkway_mi: MeshInstance3D
var plank_count := 0
var post_count := 0
var campfire: Node3D
var fire_light: OmniLight3D
var fire_flames: Array[MeshInstance3D] = []
var fire_halo_mat: ShaderMaterial
var fire_pool_mat: ShaderMaterial
var fire_halo_base := 0.28
var fire_pool_base := 0.30
var fire_group: Array[Node3D] = []
var waterfall_mi: MeshInstance3D
var mist_mi: MeshInstance3D
var cloud_mi: MeshInstance3D
var star_mm: MultiMeshInstance3D
var star_count_total := 150
var leaf_red_mm: MultiMeshInstance3D
var leaf_green_mm: MultiMeshInstance3D
var leaf_red_total := 64
var leaf_green_total := 56
var tree_nodes: Array[Node3D] = []
var rock_nodes: Array[Node3D] = []
var bush_nodes: Array[Node3D] = []
var point_light_canonical := 0

var foliage_mats: Array[ShaderMaterial] = []  # 供统计
var _foliage_cache: Dictionary = {}

var rng := RandomNumberGenerator.new()
var layers: Dictionary = {
	"fog": true, "textures": true, "leaf_cards": true, "stars": true,
	"fire": true, "cloud": true, "waterfall": true,
}
var fog_density_base := 0.020
var fog_color_base := Color(0.13, 0.20, 0.32, 1.0)
var current_iteration := 2


func _ready() -> void:
	rng.seed = SEED
	_build_materials()
	_build_terrain()
	_build_ribs()
	_build_walkway()
	_build_campfire()
	_build_waterfall()
	_build_cloud_sea()
	_build_foliage()
	_build_leaf_cards()
	_build_star_dots()
	_build_wisp()


# ---------------------------------------------------------------- 高度函数

func height_at(x: float, z: float) -> float:
	var ax: float = absf(x)
	var wall_t: float = smoothstep(2.2, 11.0, ax)
	var wall: float = wall_t * 4.8 + smoothstep(11.0, 22.0, ax) * 3.2
	# 眠岳皮肤：脊背褶皱 + 周期性肉褶隆起
	var skin: float = 0.45 * sin(z * 0.52 + x * 0.22) + 0.30 * cos(z * 0.33 - x * 0.45)
	skin += 0.55 * pow(absf(sin(z * 0.43 + ax * 0.18)), 3.0)
	var h: float = wall + skin * smoothstep(2.4, 7.0, ax) * 1.15
	# 中央走廊：近乎平缓
	var corridor: float = 1.0 - smoothstep(1.6, 3.0, ax)
	h += 0.05 * sin(z * 0.8) * corridor * (1.0 - smoothstep(0.9, 1.8, ax))
	# 路肩到岩壁的过渡隆起
	h += smoothstep(1.8, 4.2, ax) * 0.5
	# 栈道尽头（z < -10.4）：背缘断崖，中央给瀑布/云海让出缺口
	var cliff: float = smoothstep(-10.4, -13.2, z)
	var notch: float = 1.0 - smoothstep(3.2, 8.0, absf(x - 2.5))
	h -= cliff * notch * 8.0
	# 远处两侧脊背继续抬高，形成地平线
	h += smoothstep(-18.0, -32.0, z) * (2.5 + 2.0 * cos(x * 0.16)) * smoothstep(3.0, 12.0, ax)
	return h


func _col(hexv: int) -> Color:
	var r: float = float((hexv >> 16) & 0xFF) / 255.0
	var g: float = float((hexv >> 8) & 0xFF) / 255.0
	var b: float = float(hexv & 0xFF) / 255.0
	return Color(r, g, b, 1.0).srgb_to_linear()


# ---------------------------------------------------------------- 材质

func _new_mat(shader_path: String, in_lit: bool = true) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load(shader_path) as Shader
	if in_lit:
		lit_mats.append(mat)
		fog_mats.append(mat)
	return mat


func _build_materials() -> void:
	# 地形
	terrain_mat = _new_mat("res://shaders/terrain.gdshader")
	terrain_mat.set_shader_parameter("tex_moss", load(TEX_MOSS))
	terrain_mat.set_shader_parameter("tex_rock", load(TEX_ROCK))
	terrain_mat.set_shader_parameter("use_texture", 1.0)
	textured_mats.append(terrain_mat)
	# 栈道/木（古木树皮）
	wood_mat = _new_mat("res://shaders/lit_surface.gdshader")
	wood_mat.set_shader_parameter("albedo_tex", load(TEX_BARK))
	wood_mat.set_shader_parameter("use_texture", 1.0)
	wood_mat.set_shader_parameter("texture_gain", 2.6)
	wood_mat.set_shader_parameter("tex_scale", 0.7)
	wood_mat.set_shader_parameter("rim_mul", 0.55)
	wood_mat.set_shader_parameter("ao_from_color", 1.0)
	textured_mats.append(wood_mat)
	# 骨廊
	rib_mat = _new_mat("res://shaders/lit_surface.gdshader")
	rib_mat.set_shader_parameter("rim_mul", 0.75)
	rib_mat.set_shader_parameter("ao_from_color", 1.0)
	# 火塘石圈 / 通用石
	rock_mat = _new_mat("res://shaders/lit_surface.gdshader")
	rock_mat.set_shader_parameter("rim_mul", 0.35)
	rock_mat.set_shader_parameter("ao_from_color", 1.0)
	rock_mat.set_shader_parameter("emission_color", Color(1.0, 0.50, 0.22, 1.0))
	rock_mat.set_shader_parameter("emission_boost", 0.07)
	# 叶卡
	leaf_red_mat = _new_mat("res://shaders/leaf_card.gdshader")
	leaf_red_mat.set_shader_parameter("card_tex", load(TEX_LEAF_RED))
	leaf_red_mat.set_shader_parameter("card_tint", Color(1.15, 1.05, 1.0, 1.0))
	leaf_red_mat.set_shader_parameter("sway", 0.05)
	leaf_red_mat.set_shader_parameter("rim_mul", 0.35)
	leaf_green_mat = _new_mat("res://shaders/leaf_card.gdshader")
	leaf_green_mat.set_shader_parameter("card_tex", load(TEX_LEAF_GREEN))
	leaf_green_mat.set_shader_parameter("card_tint", Color(1.0, 1.10, 1.05, 1.0))
	leaf_green_mat.set_shader_parameter("sway", 0.04)
	leaf_green_mat.set_shader_parameter("rim_mul", 0.30)
	# 瀑布
	waterfall_mat = _new_mat("res://shaders/waterfall.gdshader", false)
	waterfall_mat.set_shader_parameter("flow_tex", load(TEX_WATER))
	waterfall_mat.set_shader_parameter("scroll_speed", 0.62)
	fog_mats.append(waterfall_mat)
	# 云海
	cloud_mat = _new_mat("res://shaders/cloud_sea.gdshader", false)
	cloud_mat.set_shader_parameter("cloud_tex", load(TEX_CLOUD))
	fog_mats.append(cloud_mat)
	# 眠光点
	star_mat = _new_mat("res://shaders/emissive.gdshader", false)
	star_mat.set_shader_parameter("color_a", Color(0.45, 0.92, 0.86, 1.0))
	star_mat.set_shader_parameter("color_b", Color(1.0, 0.86, 0.55, 1.0))
	star_mat.set_shader_parameter("brightness", 2.6)
	star_mat.set_shader_parameter("pulse", 0.35)
	star_mat.set_shader_parameter("pulse_speed", 1.4)


func _v(st: SurfaceTool, p: Vector3, n: Vector3, c: Color, uv: Vector2 = Vector2.ZERO) -> void:
	st.set_normal(n)
	st.set_color(c)
	st.set_uv(uv)
	st.add_vertex(p)


func _add_mesh_nx(st: SurfaceTool, mesh: Mesh, xform: Transform3D, color: Color, uv_scale: float = 1.0) -> void:
	var arrays: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var nb: Basis = xform.basis.inverse().transposed()
	var has_uv: bool = uvs.size() == verts.size()
	var tri_count: int = (idx.size() / 3) if idx.size() > 0 else (verts.size() / 3)
	for t in tri_count:
		for k in 3:
			var vi: int = idx[t * 3 + k] if idx.size() > 0 else (t * 3 + k)
			var p: Vector3 = xform * verts[vi]
			var nn: Vector3 = (nb * norms[vi]).normalized()
			var uv: Vector2 = uvs[vi] * uv_scale if has_uv else Vector2.ZERO
			_v(st, p, nn, color, uv)


# ---------------------------------------------------------------- 地形

func _build_terrain() -> void:
	terrain_mesh = ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var e: float = 0.35
	for iz in TERRAIN_NZ + 1:
		var z: float = TERRAIN_Z0 + (TERRAIN_Z1 - TERRAIN_Z0) * float(iz) / float(TERRAIN_NZ)
		for ix in TERRAIN_NX + 1:
			var x: float = TERRAIN_X0 + (TERRAIN_X1 - TERRAIN_X0) * float(ix) / float(TERRAIN_NX)
			var h: float = height_at(x, z)
			var n: Vector3 = Vector3(
				height_at(x - e, z) - height_at(x + e, z), 2.0 * e,
				height_at(x, z - e) - height_at(x, z + e)).normalized()
			var slope: float = 1.0 - n.y
			var v: float = 0.88 + 0.10 * sin(x * 0.9 + z * 0.6) + 0.06 * sin(x * 2.3 - z * 1.7)
			var ax: float = absf(x)
			var ao: float = 1.0
			ao -= 0.28 * smoothstep(0.10, 0.55, slope)
			ao -= 0.24 * exp(-pow((ax - 2.6) / 0.9, 2.0)) * (1.0 if z > -10.0 else 0.4)
			ao = clampf(ao, 0.35, 1.0)
			_v(st, Vector3(x, h, z), n, Color(v, v, v, ao))
	for iz in TERRAIN_NZ:
		for ix in TERRAIN_NX:
			var i0: int = iz * (TERRAIN_NX + 1) + ix
			var i1: int = i0 + 1
			var i2: int = i0 + (TERRAIN_NX + 1)
			var i3: int = i2 + 1
			# 正面朝上（Godot 顺时针 winding）：cross(b-a, c-a) = -Y 时从 +Y 看是正面
			st.add_index(i0); st.add_index(i1); st.add_index(i3)
			st.add_index(i0); st.add_index(i3); st.add_index(i2)
	terrain_mesh = st.commit() as ArrayMesh
	terrain_tris = TERRAIN_NX * TERRAIN_NZ * 2
	terrain_mesh.surface_set_material(0, terrain_mat)
	terrain_mi = MeshInstance3D.new()
	terrain_mi.name = "Terrain"
	terrain_mi.mesh = terrain_mesh
	terrain_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	terrain_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(terrain_mi)
	# 碰撞（CharacterBody3D 站在同一条地形上）
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	var shape := CollisionShape3D.new()
	var tri: ConcavePolygonShape3D = terrain_mesh.create_trimesh_shape()
	tri.backface_collision = true
	shape.shape = tri
	body.add_child(shape)
	add_child(body)


# ---------------------------------------------------------------- 骨廊

func _add_tube(st: SurfaceTool, pts: Array, radii: Array, col: Color, ao_base: float, ao_tip: float, sides: int = 7) -> void:
	var n: int = pts.size()
	for i in n - 1:
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var r0: float = float(radii[i])
		var r1: float = float(radii[i + 1])
		var dir: Vector3 = (p1 - p0).normalized()
		var side: Vector3 = dir.cross(Vector3.UP)
		if side.length_squared() < 0.0001:
			side = Vector3.RIGHT
		side = side.normalized()
		var up2: Vector3 = side.cross(dir).normalized()
		var t0: float = float(i) / float(n - 1)
		var t1: float = float(i + 1) / float(n - 1)
		var f0: float = 0.90 + 0.10 * sin(float(i) * 1.7 + float(i % 3))
		var f1: float = 0.90 + 0.10 * sin(float(i + 1) * 1.7 + float((i + 1) % 3))
		var c0: Color = Color(col.r * f0, col.g * f0, col.b * f0, lerpf(ao_base, ao_tip, t0))
		var c1: Color = Color(col.r * f1, col.g * f1, col.b * f1, lerpf(ao_base, ao_tip, t1))
		for s in sides:
			var a0: float = TAU_F * float(s) / float(sides)
			var a1: float = TAU_F * float(s + 1) / float(sides)
			var n00: Vector3 = (side * cos(a0) + up2 * sin(a0)).normalized()
			var n01: Vector3 = (side * cos(a1) + up2 * sin(a1)).normalized()
			var v00: Vector3 = p0 + n00 * r0
			var v01: Vector3 = p0 + n01 * r0
			var v10: Vector3 = p1 + n00 * r1
			var v11: Vector3 = p1 + n01 * r1
			_v(st, v00, n00, c0); _v(st, v10, n00, c1); _v(st, v01, n01, c0)
			_v(st, v01, n01, c0); _v(st, v10, n00, c1); _v(st, v11, n01, c1)


func _build_ribs() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bone: Color = _col(0xD7C8A8)
	rib_count = 0
	for d in RIB_DEFS:
		var kind: String = str(d.get("kind", "arch"))
		if kind == "arch":
			var half_w: float = float(d["x"])
			var z: float = float(d["z"])
			var hgt: float = float(d["h"])
			var bow: float = float(d["bow"])
			var base_r: float = float(d["r"])
			var yl: float = height_at(-half_w, z)
			var yr: float = height_at(half_w, z)
			var p0 := Vector3(-half_w, yl - 0.2, z)
			var p1 := Vector3(0.0, maxf(yl, yr) + hgt * 1.45, z + bow)
			var p2 := Vector3(half_w, yr - 0.2, z)
			var pts: Array = []
			var radii: Array = []
			for i in 17:
				var t: float = float(i) / 16.0
				var a: Vector3 = p0.lerp(p1, t)
				var b: Vector3 = p1.lerp(p2, t)
				pts.append(a.lerp(b, t))
				radii.append(base_r * (1.0 - 0.42 * sin(t * PI)))
			_add_tube(st, pts, radii, bone, 0.55, 1.0, 7)
			rib_count += 1
		else:
			var bx: float = float(d["x"])
			var bz: float = float(d["z"])
			var tx: float = float(d["tx"])
			var tz: float = float(d["tz"])
			var th: float = float(d["h"])
			var br: float = float(d["r"])
			var bend: float = float(d["bend"])
			var p0 := Vector3(bx, height_at(bx, bz) - 0.2, bz)
			var p2 := Vector3(tx, height_at(tx, tz) + th, tz)
			var p1 := (p0 + p2) * 0.5 + Vector3(bend, 0.0, -bend * 0.5)
			var pts: Array = []
			var radii: Array = []
			for i in 13:
				var t: float = float(i) / 12.0
				var a: Vector3 = p0.lerp(p1, t)
				var b: Vector3 = p1.lerp(p2, t)
				pts.append(a.lerp(b, t))
				radii.append(br * (1.0 - 0.72 * t))
			_add_tube(st, pts, radii, bone, 0.55, 1.0, 6)
			rib_count += 1
	ribs_mi = MeshInstance3D.new()
	ribs_mi.name = "RibCorridor"
	ribs_mi.mesh = st.commit() as ArrayMesh
	ribs_mi.material_override = rib_mat
	ribs_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ribs_mi)


# ---------------------------------------------------------------- 栈道

func _build_walkway() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plank_mesh := BoxMesh.new()
	plank_mesh.size = Vector3(1.55, 0.10, 0.40)
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.14, 0.62, 0.14)
	plank_count = 0
	for i in 22:
		var z: float = 3.5 - float(i) * 0.54
		var x: float = 0.16 * sin(z * 0.45)
		var y: float = height_at(x, z) - 0.035 + 0.012 * sin(float(i) * 2.1)
		var f: float = 0.88 + 0.14 * sin(float(i) * 1.3 + 0.5)
		var c := Color(f, f, f, 0.92 + 0.08 * sin(float(i) * 0.9))
		var xf := Transform3D(Basis(Vector3.UP, 0.05 * sin(z * 1.1)), Vector3(x, y, z))
		_add_mesh_nx(st, plank_mesh, xf, c, 0.7)
		plank_count += 1
		if i % 3 == 0 and i < 21:
			for sx in [-0.92, 0.92]:
				var py: float = height_at(x + sx, z) + 0.20
				var pxf := Transform3D(Basis().scaled(Vector3(1.0, 0.95 + 0.1 * sin(float(i)), 1.0)), Vector3(x + sx, py, z))
				_add_mesh_nx(st, post_mesh, pxf, Color(0.82, 0.80, 0.78, 0.85), 0.6)
				post_count += 1
	walkway_mi = MeshInstance3D.new()
	walkway_mi.name = "Walkway"
	walkway_mi.mesh = st.commit() as ArrayMesh
	walkway_mi.material_override = wood_mat
	walkway_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(walkway_mi)


# ---------------------------------------------------------------- 火塘

func _build_campfire() -> void:
	campfire = Node3D.new()
	campfire.name = "Campfire"
	campfire.position = Vector3(FIRE_POS.x, height_at(FIRE_POS.x, FIRE_POS.z), FIRE_POS.z)
	add_child(campfire)

	# 石圈
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone_mesh := SphereMesh.new()
	stone_mesh.radius = 0.22
	stone_mesh.height = 0.44
	stone_mesh.radial_segments = 7
	stone_mesh.rings = 4
	var stone_col: Color = _col(0x8A8F96)
	stone_col = Color(stone_col.r * 1.35, stone_col.g * 1.3, stone_col.b * 1.3, 1.0)
	for i in 7:
		var a: float = TAU_F * float(i) / 7.0
		var p := Vector3(cos(a) * 0.62, 0.06, sin(a) * 0.62)
		var sc := Vector3(1.15, 0.72, 0.95)
		var b := Basis(Vector3.UP, a).scaled(sc)
		_add_mesh_nx(st, stone_mesh, Transform3D(b, p), Color(stone_col.r * (0.9 + 0.2 * sin(i)), stone_col.g * (0.9 + 0.2 * sin(i)), stone_col.b, 0.75), 1.0)
	var stones := MeshInstance3D.new()
	stones.name = "FireStones"
	stones.mesh = st.commit() as ArrayMesh
	stones.material_override = rock_mat
	stones.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	campfire.add_child(stones)

	# 柴堆（古木树皮）
	var lst := SurfaceTool.new()
	lst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var log_mesh := CylinderMesh.new()
	log_mesh.top_radius = 0.075
	log_mesh.bottom_radius = 0.085
	log_mesh.height = 0.95
	log_mesh.radial_segments = 6
	log_mesh.rings = 1
	for i in 4:
		var ang: float = 0.55 + float(i) * 0.78
		var b := Basis(Vector3.UP, ang) * Basis(Vector3.RIGHT, 1.15)
		_add_mesh_nx(lst, log_mesh, Transform3D(b, Vector3(cos(ang) * 0.06, 0.16, sin(ang) * 0.06)), Color(0.95, 0.9, 0.82, 0.85), 1.2)
	var logs := MeshInstance3D.new()
	logs.name = "FireLogs"
	logs.mesh = lst.commit() as ArrayMesh
	logs.material_override = wood_mat
	logs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	campfire.add_child(logs)

	# 火焰（外焰 / 内焰）
	var outer_mat := _new_mat("res://shaders/emissive.gdshader", false)
	outer_mat.set_shader_parameter("color_a", Color(1.0, 0.34, 0.08, 1.0))
	outer_mat.set_shader_parameter("color_b", Color(1.0, 0.40, 0.10, 1.0))
	outer_mat.set_shader_parameter("brightness", 1.15)
	outer_mat.set_shader_parameter("alpha", 0.85)
	var inner_mat := _new_mat("res://shaders/emissive.gdshader", false)
	inner_mat.set_shader_parameter("color_a", Color(1.0, 0.72, 0.32, 1.0))
	inner_mat.set_shader_parameter("color_b", Color(1.0, 0.78, 0.40, 1.0))
	inner_mat.set_shader_parameter("brightness", 1.55)
	inner_mat.set_shader_parameter("alpha", 0.95)
	var flame_mesh := SphereMesh.new()
	flame_mesh.radius = 0.34
	flame_mesh.height = 0.68
	flame_mesh.radial_segments = 8
	flame_mesh.rings = 5
	var f_out := MeshInstance3D.new()
	f_out.name = "FlameOuter"
	f_out.mesh = flame_mesh
	f_out.material_override = outer_mat
	f_out.position = Vector3(0.0, 0.56, 0.0)
	f_out.scale = Vector3(0.74, 1.55, 0.74)
	f_out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	campfire.add_child(f_out)
	var f_in := MeshInstance3D.new()
	f_in.name = "FlameInner"
	f_in.mesh = flame_mesh
	f_in.material_override = inner_mat
	f_in.position = Vector3(0.0, 0.48, 0.0)
	f_in.scale = Vector3(0.42, 1.15, 0.42)
	f_in.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	campfire.add_child(f_in)
	fire_flames = [f_out, f_in]

	# 光晕球 + 地面光池（加法）
	fire_halo_mat = _new_mat("res://shaders/emissive.gdshader", false)
	fire_halo_mat.set_shader_parameter("color_a", Color(1.0, 0.52, 0.20, 1.0))
	fire_halo_mat.set_shader_parameter("color_b", Color(1.0, 0.52, 0.20, 1.0))
	fire_halo_mat.set_shader_parameter("brightness", 0.28)
	fire_halo_mat.set_shader_parameter("alpha", 0.30)
	fire_halo_mat.set_shader_parameter("soft_sphere", 1.0)
	var halo_mesh := SphereMesh.new()
	halo_mesh.radius = 1.0
	halo_mesh.height = 2.0
	halo_mesh.radial_segments = 10
	halo_mesh.rings = 6
	var halo := MeshInstance3D.new()
	halo.name = "FireHalo"
	halo.mesh = halo_mesh
	halo.material_override = fire_halo_mat
	halo.position = Vector3(0.0, 0.75, 0.0)
	halo.scale = Vector3(1.35, 1.05, 1.35)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	campfire.add_child(halo)

	fire_pool_mat = _new_mat("res://shaders/emissive.gdshader", false)
	fire_pool_mat.set_shader_parameter("color_a", Color(1.0, 0.50, 0.18, 1.0))
	fire_pool_mat.set_shader_parameter("color_b", Color(1.0, 0.50, 0.18, 1.0))
	fire_pool_mat.set_shader_parameter("brightness", 0.30)
	fire_pool_mat.set_shader_parameter("alpha", 0.55)
	fire_pool_mat.set_shader_parameter("radial_fade", 1.0)
	var pool_mesh := PlaneMesh.new()
	pool_mesh.size = Vector2(5.2, 4.6)
	var pool := MeshInstance3D.new()
	pool.name = "FirePool"
	pool.mesh = pool_mesh
	pool.material_override = fire_pool_mat
	pool.position = Vector3(0.0, 0.06, 0.0)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	campfire.add_child(pool)

	# 规范引擎灯（换机/换驱动复测入口；本机 GL 直射光不可用，视觉不依赖它）
	fire_light = OmniLight3D.new()
	fire_light.name = "FireLightCanonical"
	fire_light.position = Vector3(0.0, 0.95, 0.0)
	fire_light.light_color = Color(1.0, 0.62, 0.32)
	fire_light.light_energy = 2.6
	fire_light.omni_range = 10.0
	fire_light.shadow_enabled = false
	campfire.add_child(fire_light)
	point_light_canonical += 1

	fire_group = [f_out, f_in, halo, pool, fire_light]


# ---------------------------------------------------------------- 瀑布 / 云海

func _build_waterfall() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(5.6, 9.4)
	waterfall_mi = MeshInstance3D.new()
	waterfall_mi.name = "Waterfall"
	waterfall_mi.mesh = q
	waterfall_mi.material_override = waterfall_mat
	waterfall_mi.position = WATERFALL_POS
	waterfall_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(waterfall_mi)
	# 底部水雾
	var mist_mat := _new_mat("res://shaders/emissive.gdshader", false)
	mist_mat.set_shader_parameter("color_a", Color(0.50, 0.70, 0.90, 1.0))
	mist_mat.set_shader_parameter("color_b", Color(0.55, 0.72, 0.92, 1.0))
	mist_mat.set_shader_parameter("brightness", 0.50)
	mist_mat.set_shader_parameter("alpha", 0.22)
	mist_mat.set_shader_parameter("pulse", 0.25)
	mist_mat.set_shader_parameter("pulse_speed", 0.8)
	mist_mat.set_shader_parameter("soft_sphere", 1.0)
	var ms := SphereMesh.new()
	ms.radius = 1.0
	ms.height = 2.0
	ms.radial_segments = 10
	ms.rings = 5
	mist_mi = MeshInstance3D.new()
	mist_mi.name = "WaterfallMist"
	mist_mi.mesh = ms
	mist_mi.material_override = mist_mat
	mist_mi.position = WATERFALL_POS + Vector3(0.0, -3.4, 0.5)
	mist_mi.scale = Vector3(2.6, 1.3, 1.6)
	mist_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mist_mi)


func _build_cloud_sea() -> void:
	var p := PlaneMesh.new()
	p.size = Vector2(220.0, 220.0)
	cloud_mi = MeshInstance3D.new()
	cloud_mi.name = "CloudSea"
	cloud_mi.mesh = p
	cloud_mi.material_override = cloud_mat
	cloud_mi.position = Vector3(0.0, -5.9, -30.0)
	cloud_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cloud_mi)


# ---------------------------------------------------------------- 复用 GLB 植被 / 岩石

func _override_foliage_materials(node: Node, rim_mul: float) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var mesh: Mesh = mi.mesh
		if mesh != null:
			for si in mesh.get_surface_count():
				var src: Material = mesh.surface_get_material(si)
				var base_col := Color(1.0, 1.0, 1.0, 1.0)
				var sm: StandardMaterial3D = src as StandardMaterial3D
				if sm != null:
					base_col = sm.albedo_color
				var key: String = "%s|%.3f|%.3f|%.3f|%.2f" % [str(rim_mul), base_col.r, base_col.g, base_col.b, 1.0]
				var mat: ShaderMaterial = _foliage_cache.get(key, null)
				if mat == null:
					mat = _new_mat("res://shaders/lit_foliage.gdshader")
					mat.set_shader_parameter("albedo_color", Color(base_col.r * 0.88, base_col.g * 0.98, base_col.b * 1.06, 1.0))
					mat.set_shader_parameter("rim_mul", rim_mul)
					_foliage_cache[key] = mat
					foliage_mats.append(mat)
				mi.set_surface_override_material(si, mat)
	for c in node.get_children():
		_override_foliage_materials(c, rim_mul)


func _spawn_glb(path: String, defs: Array, rim_mul: float, out: Array[Node3D], group_name: String) -> void:
	var scene: PackedScene = load(path) as PackedScene
	var holder := Node3D.new()
	holder.name = group_name
	add_child(holder)
	for i in defs.size():
		var d: Array = defs[i]
		var x: float = float(d[0])
		var z: float = float(d[1])
		var sc: float = float(d[2])
		var yaw: float = float(d[3])
		var inst: Node3D = scene.instantiate() as Node3D
		_override_foliage_materials(inst, rim_mul)
		inst.position = Vector3(x, height_at(x, z) - 0.06, z)
		inst.rotation.y = yaw
		inst.scale = Vector3.ONE * sc
		holder.add_child(inst)
		out.append(inst)


func _build_foliage() -> void:
	_spawn_glb(TREE_GLB, TREE_DEFS, 0.30, tree_nodes, "Trees")
	_spawn_glb(ROCK_GLB, ROCK_DEFS, 0.22, rock_nodes, "Rocks")
	_spawn_glb(BUSH_GLB, BUSH_DEFS, 0.25, bush_nodes, "Bushes")


# ---------------------------------------------------------------- 透明叶卡

func _make_leaf_card_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 两片十字交叉面片，底边锚在 y=0，高 1；UV：顶 v=0，底 v=1
	var quads := [
		[Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(0.5, 1, 0), Vector3(-0.5, 1, 0), Vector3(0, 0, 1)],
		[Vector3(0, 0, -0.5), Vector3(0, 0, 0.5), Vector3(0, 1, 0.5), Vector3(0, 1, -0.5), Vector3(1, 0, 0)],
	]
	var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for q in quads:
		var p0: Vector3 = q[0]
		var p1: Vector3 = q[1]
		var p2: Vector3 = q[2]
		var p3: Vector3 = q[3]
		var n: Vector3 = q[4]
		_v(st, p0, n, Color(1, 1, 1, 1), uvs[0]); _v(st, p1, n, Color(1, 1, 1, 1), uvs[1]); _v(st, p2, n, Color(1, 1, 1, 1), uvs[2])
		_v(st, p0, n, Color(1, 1, 1, 1), uvs[0]); _v(st, p2, n, Color(1, 1, 1, 1), uvs[2]); _v(st, p3, n, Color(1, 1, 1, 1), uvs[3])
	return st.commit() as ArrayMesh


func _leaf_xform(pos: Vector3, sc: float, yaw: float) -> Transform3D:
	var b := Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc))
	return Transform3D(b, pos)


func _near_fixed_cam(p: Vector3) -> bool:
	if Vector2(p.x + 2.9, p.z - 6.9).length() < 3.2:
		return true
	if Vector2(p.x + 2.8, p.z - 8.4).length() < 3.2:
		return true
	return false


func _near_ledge(p: Vector3) -> bool:
	return Vector2(p.x - 0.4, p.z + 9.4).length() < 2.6


func _near_any_cam_xz(x: float, z: float) -> bool:
	for c in [[-2.9, 6.9], [-2.8, 8.4], [1.6, -2.6], [-2.4, -6.0]]:
		if Vector2(x - float(c[0]), z - float(c[1])).length() < 2.8:
			return true
	return false


func _build_leaf_cards() -> void:
	var mesh := _make_leaf_card_mesh()
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = SEED + 7
	# 红叶卡：围绕复用树冠 + 崖边
	var red_xf: Array[Transform3D] = []
	for i in leaf_red_total * 4:
		if red_xf.size() >= leaf_red_total:
			break
		var pos: Vector3
		var sc: float
		var yaw: float = rng2.randf_range(0.0, TAU_F)
		if i < tree_nodes.size() * 5:
			var tn: Node3D = tree_nodes[i % tree_nodes.size()]
			var ang: float = rng2.randf_range(0.0, TAU_F)
			var rad: float = rng2.randf_range(0.4, 1.5)
			var x: float = tn.position.x + cos(ang) * rad
			var z: float = tn.position.z + sin(ang) * rad
			pos = Vector3(x, height_at(x, z) + rng2.randf_range(0.1, 0.5), z)
			sc = rng2.randf_range(1.1, 1.9)
		else:
			var z2: float = rng2.randf_range(-10.0, 8.0)
			var xmin: float = 4.2 if z2 > 1.2 else 2.6
			var x2: float = rng2.randf_range(xmin, 9.5) * (1.0 if rng2.randf() < 0.5 else -1.0)
			pos = Vector3(x2, height_at(x2, z2) + rng2.randf_range(0.1, 0.4), z2)
			sc = rng2.randf_range(0.9, 1.5)
		if _near_ledge(pos):
			continue
		if _near_fixed_cam(pos):
			# 避开固定机位正前方，防止大叶片糊镜头
			pos.x += 2.4 * (1.0 if pos.x >= 0.0 else -1.0)
		red_xf.append(_leaf_xform(pos, sc, yaw))
	leaf_red_mm = _make_leaf_mm(mesh, leaf_red_mat, red_xf, "LeafCardsRed")
	# 青叶卡：路肩/石缝/灌木边
	var green_xf: Array[Transform3D] = []
	for i in leaf_green_total * 4:
		if green_xf.size() >= leaf_green_total:
			break
		var x3: float
		var z3: float
		if i < 24:
			var ang2: float = rng2.randf_range(0.0, TAU_F)
			x3 = 0.2 + cos(ang2) * rng2.randf_range(2.1, 2.7)
			z3 = rng2.randf_range(-9.5, 0.8)
		else:
			z3 = rng2.randf_range(-10.2, 8.5)
			var xmin3: float = 4.2 if z3 > 1.2 else 2.6
			x3 = rng2.randf_range(xmin3, 8.5) * (1.0 if rng2.randf() < 0.5 else -1.0)
		var pos2 := Vector3(x3, height_at(x3, z3) + rng2.randf_range(0.05, 0.3), z3)
		if _near_ledge(pos2):
			continue
		if _near_fixed_cam(pos2):
			pos2.x += 2.2 * (1.0 if pos2.x >= 0.0 else -1.0)
		green_xf.append(_leaf_xform(pos2, rng2.randf_range(0.55, 0.95), rng2.randf_range(0.0, TAU_F)))
	leaf_green_mm = _make_leaf_mm(mesh, leaf_green_mat, green_xf, "LeafCardsGreen")


func _make_leaf_mm(mesh: Mesh, mat: ShaderMaterial, xfs: Array[Transform3D], node_name: String) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = node_name
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


# ---------------------------------------------------------------- 眠光点

func _build_star_dots() -> void:
	var dot := SphereMesh.new()
	dot.radius = 0.055
	dot.height = 0.11
	dot.radial_segments = 6
	dot.rings = 3
	var rng3 := RandomNumberGenerator.new()
	rng3.seed = SEED + 19
	var xfs: Array[Transform3D] = []
	var guard := 0
	while xfs.size() < star_count_total and guard < star_count_total * 20:
		guard += 1
		var x: float = rng3.randf_range(-17.0, 17.0)
		var z: float = rng3.randf_range(-29.0, 10.5)
		if absf(x) < 3.2 and z > -10.0 and z < 8.5:
			continue
		if _near_any_cam_xz(x, z):
			continue
		var h: float = height_at(x, z)
		if h < -2.8:
			continue
		var y: float = h + rng3.randf_range(0.16, 0.75)
		var s: float = rng3.randf_range(0.55, 1.45)
		if xfs.size() < 18:
			s *= 1.25  # 近处几颗大的“眠光簇”
		xfs.append(Transform3D(Basis().scaled(Vector3.ONE * s), Vector3(x, y, z)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = dot
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	star_mm = MultiMeshInstance3D.new()
	star_mm.name = "StarDots"
	star_mm.multimesh = mm
	star_mm.material_override = star_mat
	star_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(star_mm)


# ---------------------------------------------------------------- 小守灯的提灯微光（挂在角色上的暖光）

func _build_wisp() -> void:
	# 占位节点；player.gd 会把真实提灯光晕挂到自己身上（此处不生成几何）。
	pass


# ---------------------------------------------------------------- 角色模型（复用 KayKit Rogue + 自算光照材质）

func build_character_model(path: String) -> Node3D:
	var scene: PackedScene = load(path) as PackedScene
	var root: Node3D = scene.instantiate() as Node3D
	_override_character_materials(root)
	_hide_equipment(root)
	return root


func _override_character_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var mesh: Mesh = mi.mesh
		if mesh != null:
			for si in mesh.get_surface_count():
				var src: Material = mesh.surface_get_material(si)
				var tex: Texture2D = null
				var base_col := Color(1, 1, 1, 1)
				var sm: StandardMaterial3D = src as StandardMaterial3D
				if sm != null:
					tex = sm.albedo_texture
					base_col = sm.albedo_color
				var key: String = "char|%s|%.2f" % [str(tex != null), base_col.r]
				var mat: ShaderMaterial = _foliage_cache.get(key, null)
				if mat == null:
					mat = _new_mat("res://shaders/lit_surface.gdshader")
					mat.set_shader_parameter("albedo_tex", tex)
					mat.set_shader_parameter("use_texture", 1.0 if tex != null else 0.0)
					mat.set_shader_parameter("texture_gain", 1.35)
					mat.set_shader_parameter("albedo_color", base_col)
					mat.set_shader_parameter("rim_mul", 1.05)
					_foliage_cache[key] = mat
				mi.set_surface_override_material(si, mat)
	for c in node.get_children():
		_override_character_materials(c)


func _hide_equipment(node: Node) -> void:
	for c in node.get_children():
		var nm: String = str(c.name)
		if nm.contains("Knife") or nm.contains("Crossbow") or nm.contains("Throwable") or nm.begins_with("1H_") or nm.begins_with("2H_"):
			if c is Node3D:
				(c as Node3D).visible = false
		_hide_equipment(c)


# ---------------------------------------------------------------- 光照 / 图层 / 迭代

func set_lighting(state: Dictionary) -> void:
	var keys: Array = ["sun_dir", "sun_color", "sun_energy", "fill_dir", "fill_color", "fill_energy",
		"ambient_energy", "ambient_sky", "ambient_ground", "top_energy", "rim_strength", "rim_color", "rim_power"]
	for m in lit_mats:
		for k in keys:
			if state.has(k):
				m.set_shader_parameter(k, state[k])
	if state.has("fog_density"):
		fog_density_base = float(state["fog_density"])
	if state.has("fog_color"):
		fog_color_base = state["fog_color"]
	_apply_fog()
	# 地形专属参数
	for k in ["moss_tint", "rock_tint", "skin_tint", "moss_gain", "rock_gain"]:
		if state.has(k):
			terrain_mat.set_shader_parameter(k, state[k])
	if state.has("leaf_sway"):
		leaf_red_mat.set_shader_parameter("sway", float(state["leaf_sway"]))
		leaf_green_mat.set_shader_parameter("sway", float(state["leaf_sway"]) * 0.8)
	if state.has("star_brightness"):
		star_mat.set_shader_parameter("brightness", float(state["star_brightness"]))
	if state.has("fire_brightness"):
		fire_halo_base = 0.28 * float(state["fire_brightness"])
		fire_pool_base = 0.30 * float(state["fire_brightness"])
		fire_halo_mat.set_shader_parameter("brightness", fire_halo_base)
		fire_pool_mat.set_shader_parameter("brightness", fire_pool_base)
	if state.has("cloud_brightness"):
		cloud_mat.set_shader_parameter("brightness", float(state["cloud_brightness"]))
	if state.has("terrain_uv_scale"):
		terrain_mat.set_shader_parameter("uv_scale", float(state["terrain_uv_scale"]))
	if state.has("rib_emission"):
		rib_mat.set_shader_parameter("emission_color", Color(1.0, 0.88, 0.68, 1.0))
		rib_mat.set_shader_parameter("emission_boost", float(state["rib_emission"]))
	if state.has("rib_rim"):
		rib_mat.set_shader_parameter("rim_mul", float(state["rib_rim"]))
	if state.has("water_brightness"):
		waterfall_mat.set_shader_parameter("brightness", float(state["water_brightness"]))
	if state.has("cloud_tint"):
		cloud_mat.set_shader_parameter("tint", state["cloud_tint"])


func _apply_fog() -> void:
	var dens: float = fog_density_base if bool(layers.get("fog", true)) else 0.0
	for m in fog_mats:
		m.set_shader_parameter("fog_density", dens)
		m.set_shader_parameter("fog_color", fog_color_base)


func set_layer(key: String, on: bool) -> void:
	layers[key] = on
	match key:
		"fog":
			_apply_fog()
		"textures":
			for m in textured_mats:
				m.set_shader_parameter("use_texture", 1.0 if on else 0.0)
		"leaf_cards":
			leaf_red_mm.visible = on
			leaf_green_mm.visible = on
		"stars":
			star_mm.visible = on
		"fire":
			for n in fire_group:
				n.visible = on
		"cloud":
			cloud_mi.visible = on
		"waterfall":
			waterfall_mi.visible = on
			mist_mi.visible = on


func set_use_textures(on: bool) -> void:
	set_layer("textures", on)


func set_terrain_texture_variant(v: int) -> void:
	if v >= 2:
		terrain_mat.set_shader_parameter("tex_moss", load(TEX_MOSS_V2))
		terrain_mat.set_shader_parameter("tex_rock", load(TEX_ROCK_V2))
	else:
		terrain_mat.set_shader_parameter("tex_moss", load(TEX_MOSS))
		terrain_mat.set_shader_parameter("tex_rock", load(TEX_ROCK))


func set_leaf_counts(red: int, green: int) -> void:
	var rmm: MultiMesh = leaf_red_mm.multimesh
	rmm.visible_instance_count = clampi(red, -1, rmm.instance_count)
	var gmm: MultiMesh = leaf_green_mm.multimesh
	gmm.visible_instance_count = clampi(green, -1, gmm.instance_count)


func set_star_count(n: int) -> void:
	var mm: MultiMesh = star_mm.multimesh
	mm.visible_instance_count = clampi(n, -1, mm.instance_count)


func update(t: float) -> void:
	# 火焰跳动 + 光晕呼吸
	var f: float = 1.0 + 0.10 * sin(t * 9.0) + 0.06 * sin(t * 17.0 + 1.3)
	if fire_flames.size() >= 2:
		fire_flames[0].scale = Vector3(0.74, 1.55 * f, 0.74)
		fire_flames[1].scale = Vector3(0.42, 1.15 * (1.0 + 0.08 * sin(t * 11.0 + 0.7)), 0.42)
	if fire_halo_mat != null:
		fire_halo_mat.set_shader_parameter("brightness", fire_halo_base * (1.0 + 0.10 * sin(t * 7.0)))
