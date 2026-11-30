extends Node3D
# 体素夜营世界：程序化方块地形、树 / 石 / 木结构 / 火把 / 篝火 / 粒子与碰撞。
# 性能策略：所有静态方块按材质合并进 MultiMesh（约 10 个批次），只有可交互火把、
# 灯光和粒子使用节点；不生成逐方块 Node。

const VoxelBatch = preload("res://scripts/voxel_batch.gd")
const SOFT_SHADOW_SHADER = preload("res://shaders/soft_shadow.gdshader")

const GRID := 40
const HALF := 20
const CAMP_H := 3
const TORCH_RANGE := 2.8
const SEED := 20261130
const DEFAULT_LIT := [0, 1]

const GRASS_A := Color(0.21, 0.33, 0.18)
const GRASS_B := Color(0.29, 0.41, 0.21)
const GRASS_C := Color(0.19, 0.34, 0.24)
const SOIL := Color(0.27, 0.20, 0.13)
const SOIL_LIGHT := Color(0.36, 0.27, 0.18)
const ROCK_SIDE := Color(0.32, 0.34, 0.38)
const WOOD := Color(0.50, 0.34, 0.19)
const WOOD_DARK := Color(0.34, 0.23, 0.13)
const WOOD_LIGHT := Color(0.60, 0.43, 0.24)
const LEAF_A := Color(0.14, 0.28, 0.14)
const LEAF_B := Color(0.21, 0.37, 0.19)
const LEAF_C := Color(0.14, 0.32, 0.23)
const STONE := Color(0.46, 0.49, 0.54)
const STONE_DARK := Color(0.36, 0.39, 0.44)
const PATH_STONE := Color(0.36, 0.34, 0.30)
const PATH_STONE_B := Color(0.43, 0.40, 0.34)
const TUFT := Color(0.32, 0.51, 0.26)

var spawn_point := Vector3(0.0, float(CAMP_H), 11.6)
var bounds := Rect2(Vector2(-15.6, -15.6), Vector2(31.2, 31.2))
var campfire_position := Vector3.ZERO

var _rng := RandomNumberGenerator.new()
var _heights := PackedInt32Array()
var _torches: Array[Dictionary] = []
var _colliders: Array[Dictionary] = []
var _tree_spots: Array[Vector2] = []
var _rock_spots: Array[Dictionary] = []
var _shadow_xforms: Array[Transform3D] = []
var _shadow_mat: ShaderMaterial
var _halo_warm: StandardMaterial3D
var _halo_cyan: StandardMaterial3D
var _campfire_flames: Array[MeshInstance3D] = []
var _campfire_halo: MeshInstance3D
var _campfire_light: OmniLight3D
var _fireflies: CPUParticles3D
var _time := 0.0
var _instances := 0
var _multimesh_count := 0
var _tree_count := 0
var _rock_count := 0

var _mat_solid: StandardMaterial3D
var _mat_glow: StandardMaterial3D
var _mat_flame: StandardMaterial3D
var _mat_flame_core: StandardMaterial3D

var _top: VoxelBatch
var _soil: VoxelBatch
var _tuft: VoxelBatch
var _wood: VoxelBatch
var _leaf: VoxelBatch
var _stone: VoxelBatch
var _path: VoxelBatch
var _glow: VoxelBatch
var _batches: Array[VoxelBatch] = []


func _ready() -> void:
	_rng.seed = SEED
	_make_materials()
	_make_batches()
	_build_heightmap()
	_build_terrain()
	_build_night_sea()
	_build_paths()
	_build_campfire()
	_build_gate()
	_build_tower()
	_build_fence()
	_build_trees()
	_build_rocks()
	_build_clutter()
	_build_details()
	_build_torches()
	_build_fireflies()
	_build_embers()
	_build_contact_shadows()
	_flush_batches()
	_build_collision()
	campfire_position = Vector3(0.0, float(_surface_y(0.0, 0.0)), 0.0)


# ── 材质 / 批次 ─────────────────────────────────────────────────────────────

func _make_materials() -> void:
	_mat_solid = StandardMaterial3D.new()
	_mat_solid.vertex_color_use_as_albedo = true
	_mat_solid.roughness = 0.82
	_mat_solid.metallic = 0.0
	_mat_glow = StandardMaterial3D.new()
	_mat_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_glow.vertex_color_use_as_albedo = true
	_mat_glow.emission_enabled = true
	_mat_glow.emission = Color(0.42, 0.90, 1.0)
	_mat_glow.emission_energy_multiplier = 2.4
	_mat_glow.disable_receive_shadows = true
	_mat_flame = StandardMaterial3D.new()
	_mat_flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_flame.albedo_color = Color(1.0, 0.52, 0.16)
	_mat_flame.emission_enabled = true
	_mat_flame.emission = Color(1.0, 0.45, 0.10)
	_mat_flame.emission_energy_multiplier = 3.2
	_mat_flame.disable_receive_shadows = true
	_mat_flame_core = StandardMaterial3D.new()
	_mat_flame_core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_flame_core.albedo_color = Color(1.0, 0.88, 0.55)
	_mat_flame_core.emission_enabled = true
	_mat_flame_core.emission = Color(1.0, 0.80, 0.40)
	_mat_flame_core.emission_energy_multiplier = 4.0
	_mat_flame_core.disable_receive_shadows = true
	_halo_warm = _make_halo_material(Color(1.0, 0.58, 0.24))
	_halo_cyan = _make_halo_material(Color(0.45, 0.86, 1.0))
	_shadow_mat = ShaderMaterial.new()
	_shadow_mat.shader = SOFT_SHADOW_SHADER
	_shadow_mat.set_shader_parameter("tint", Color(0.004, 0.012, 0.010, 0.60))
	_shadow_mat.render_priority = -1


func _make_halo_material(tint: Color) -> StandardMaterial3D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.22, 0.50, 0.78, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.70),
		Color(1.0, 1.0, 1.0, 0.30), Color(1.0, 1.0, 1.0, 0.08),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = tex
	mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.62)
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = 1.2
	mat.disable_receive_shadows = true
	return mat


func _make_batches() -> void:
	_top = VoxelBatch.new(_mat_solid)
	_soil = VoxelBatch.new(_mat_solid)
	_tuft = VoxelBatch.new(_mat_solid, false)
	_wood = VoxelBatch.new(_mat_solid)
	_leaf = VoxelBatch.new(_mat_solid)
	_stone = VoxelBatch.new(_mat_solid)
	_path = VoxelBatch.new(_mat_solid, false)
	_glow = VoxelBatch.new(_mat_glow, false)
	_batches = [_top, _soil, _tuft, _wood, _leaf, _stone, _path, _glow]


# ── 高度图 ──────────────────────────────────────────────────────────────────

func _hash01(ix: int, iz: int, salt: int) -> float:
	var h := (ix * 374761393 + iz * 668265263 + salt * 1442695041 + SEED) & 0x7fffffff
	h = (h ^ (h >> 13)) * 1274126177
	h = (h ^ (h >> 16)) & 0x7fffffff
	return float(h) / 2147483647.0


func _vnoise(x: float, z: float, salt: int) -> float:
	var x0 := floori(x)
	var z0 := floori(z)
	var fx := x - float(x0)
	var fz := z - float(z0)
	fx = fx * fx * (3.0 - 2.0 * fx)
	fz = fz * fz * (3.0 - 2.0 * fz)
	var a := _hash01(x0, z0, salt)
	var b := _hash01(x0 + 1, z0, salt)
	var c := _hash01(x0, z0 + 1, salt)
	var d := _hash01(x0 + 1, z0 + 1, salt)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fz)


func _height_for(x: float, z: float) -> int:
	var d := Vector2(x, z).length()
	var coast := 17.0 + _vnoise(x * 0.16 + 3.0, z * 0.16 - 5.0, 1) * 1.8
	if d > coast:
		return 0
	var base := 1.5 + _vnoise(x * 0.21 + 11.0, z * 0.21 - 4.0, 2) * 2.7
	base += _vnoise(x * 0.58 - 7.0, z * 0.58 + 9.0, 3) * 0.8
	var edge := clampf((d - 11.0) / maxf(coast - 11.0, 0.001), 0.0, 1.0)
	base = lerpf(base, 1.0, edge * edge)
	var camp := 1.0 - clampf((d - 9.0) / 3.0, 0.0, 1.0)
	camp = camp * camp * (3.0 - 2.0 * camp)
	base = lerpf(base, float(CAMP_H), camp)
	if absf(x) < 3.6 and z > 8.5 and z < 14.8:
		base = lerpf(base, float(CAMP_H), 0.92)
	return clampi(int(round(base)), 1, 7)


func _build_heightmap() -> void:
	_heights.resize(GRID * GRID)
	for cz in GRID:
		for cx in GRID:
			var x := float(cx - HALF) + 0.5
			var z := float(cz - HALF) + 0.5
			_heights[cz * GRID + cx] = _height_for(x, z)


func _cell_h(cx: int, cz: int) -> int:
	if cx < 0 or cz < 0 or cx >= GRID or cz >= GRID:
		return 0
	return _heights[cz * GRID + cx]


func _surface_y(x: float, z: float) -> float:
	var cx := clampi(int(floor(x + float(HALF))), 0, GRID - 1)
	var cz := clampi(int(floor(z + float(HALF))), 0, GRID - 1)
	return float(_cell_h(cx, cz))


# ── 地形 / 海面 / 路径 ──────────────────────────────────────────────────────

func _build_terrain() -> void:
	for cz in GRID:
		for cx in GRID:
			var h := _cell_h(cx, cz)
			if h <= 0:
				continue
			var wx := float(cx - HALF) + 0.5
			var wz := float(cz - HALF) + 0.5
			_top.add(Vector3(wx, float(h) - 0.5, wz), Vector3.ONE, _grass_color(cx, cz, h))
			if h > 1:
				var body_col := SOIL.lerp(SOIL_LIGHT, _hash01(cx, cz, 9))
				if h >= 5:
					body_col = body_col.lerp(ROCK_SIDE, 0.55)
				_soil.add(Vector3(wx, float(h - 1) * 0.5, wz),
						Vector3(1.0, float(h - 1), 1.0), body_col)


func _grass_color(cx: int, cz: int, h: int) -> Color:
	var t := _vnoise(float(cx) * 0.34, float(cz) * 0.34, 7)
	var col := GRASS_A.lerp(GRASS_B, t)
	if (cx * 7 + cz * 13) % 31 == 0:
		col = GRASS_C
	if h >= 5:
		col = col.lerp(Color(0.23, 0.33, 0.24), 0.35)
	return col


func _build_night_sea() -> void:
	var sea := MeshInstance3D.new()
	sea.name = "NightSea"
	var plane := PlaneMesh.new()
	plane.size = Vector2(96.0, 96.0)
	sea.mesh = plane
	sea.position = Vector3(0.0, 0.35, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.018, 0.045, 0.082)
	mat.metallic = 0.55
	mat.roughness = 0.16
	sea.material_override = mat
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)


func _build_paths() -> void:
	# 篝火下的泥地补丁
	for i in 3:
		for j in 3:
			var px := (float(i) - 1.0) * 1.05
			var pz := (float(j) - 1.0) * 1.05
			var py := _surface_y(px, pz) + 0.032
			_path.add(Vector3(px, py, pz), Vector3(1.08, 0.05, 1.08),
					SOIL.lerp(SOIL_LIGHT, _hash01(i, j, 31)), 0.0)
	# 营地石环：磨损缺口 + 苔藓
	for i in 20:
		if i % 5 == 3:
			continue
		var a := TAU * float(i) / 20.0
		var p := Vector3(cos(a) * 5.0, 0.0, sin(a) * 5.0)
		p.y = _surface_y(p.x, p.z) + 0.045
		var col := PATH_STONE.lerp(PATH_STONE_B, _hash01(i, 3, 11))
		if _hash01(i, 9, 13) < 0.3:
			col = col.lerp(GRASS_C, 0.55)
		_path.add(p, Vector3(1.06, 0.08, 0.88), col, -a + PI * 0.5)
	# 南侧入口石板路（穿过门）
	for i in 7:
		var z := 6.2 + float(i) * 1.22
		var p := Vector3(0.0, 0.0, z)
		p.y = _surface_y(p.x, p.z) + 0.045
		var col := PATH_STONE_B.lerp(PATH_STONE, _hash01(i, 17, 12))
		_path.add(p, Vector3(1.85, 0.08, 1.06), col, 0.0)
	# 通往瞭望塔的小径
	for i in 5:
		var t := float(i) / 4.0
		var p := Vector3(lerpf(-2.8, -5.6, t), 0.0, lerpf(-2.6, -3.9, t))
		p.y = _surface_y(p.x, p.z) + 0.045
		_path.add(p, Vector3(1.1, 0.08, 1.1), PATH_STONE, atan2(1.3, -1.2))


# ── 营地结构 ────────────────────────────────────────────────────────────────

func _build_campfire() -> void:
	var base_y := _surface_y(0.0, 0.0)
	# 石圈
	for i in 8:
		var a := TAU * float(i) / 8.0
		var p := Vector3(cos(a) * 1.35, base_y + 0.24, sin(a) * 1.35)
		_stone.add(p, Vector3(0.46, 0.42, 0.46),
				STONE.lerp(STONE_DARK, _hash01(i, 5, 21)), a * 0.5)
	# 交叉木柴
	for i in 3:
		var a := TAU * float(i) / 3.0 + 0.3
		_wood.add(Vector3(0.0, base_y + 0.30 + float(i) * 0.05, 0.0),
				Vector3(0.22, 0.22, 1.45), WOOD_DARK, a)
	_wood.add(Vector3(0.0, base_y + 0.46, 0.0), Vector3(0.30, 0.30, 0.30), WOOD_DARK, 0.4)
	# 火焰（节点，便于逐帧缩放 / 抖动）
	var flame_specs := [
		[Vector3(0.0, base_y + 0.70, 0.0), Vector3(0.50, 0.66, 0.50), false],
		[Vector3(0.15, base_y + 0.92, -0.10), Vector3(0.34, 0.48, 0.34), true],
		[Vector3(-0.15, base_y + 1.02, 0.12), Vector3(0.24, 0.34, 0.24), true],
		[Vector3(0.02, base_y + 0.62, 0.18), Vector3(0.26, 0.30, 0.26), false],
	]
	for i in flame_specs.size():
		var flame := MeshInstance3D.new()
		flame.name = "CampfireFlame%d" % i
		var box := BoxMesh.new()
		box.size = flame_specs[i][1]
		flame.mesh = box
		flame.material_override = _mat_flame_core if flame_specs[i][2] else _mat_flame
		flame.position = flame_specs[i][0]
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(flame)
		_campfire_flames.append(flame)
	_campfire_halo = _add_halo(Vector3(0.0, base_y + 1.05, 0.0), 3.4, _halo_warm, "CampfireHalo")
	_campfire_light = OmniLight3D.new()
	_campfire_light.name = "CampfireLight"
	_campfire_light.light_color = Color(1.0, 0.56, 0.24)
	_campfire_light.light_energy = 4.0
	_campfire_light.omni_range = 14.0
	_campfire_light.omni_attenuation = 1.1
	_campfire_light.shadow_enabled = false
	_campfire_light.position = Vector3(0.0, base_y + 1.15, 0.0)
	add_child(_campfire_light)
	campfire_position = Vector3(0.0, base_y, 0.0)


func _build_gate() -> void:
	var y := _surface_y(0.0, 8.8)
	var z := 8.8
	for side in [-1, 1]:
		var x := 2.35 * float(side)
		_wood.add(Vector3(x, y + 1.8, z), Vector3(0.52, 3.6, 0.52), WOOD_DARK)
		_wood.add(Vector3(x, y + 3.62, z), Vector3(0.72, 0.24, 0.72), WOOD)
		_add_collider(Vector3(x, y + 1.8, z), Vector3(0.6, 3.6, 0.6))
	_wood.add(Vector3(0.0, y + 3.32, z), Vector3(5.9, 0.44, 0.6), WOOD)
	_wood.add(Vector3(0.0, y + 2.92, z), Vector3(5.2, 0.24, 0.44), WOOD_DARK)
	_wood.add(Vector3(0.0, y + 3.72, z), Vector3(6.4, 0.20, 1.15), WOOD_DARK)
	_wood.add(Vector3(0.0, y + 3.92, z), Vector3(4.8, 0.20, 0.90), WOOD)
	# 门楣蓝色符文与吊灯
	_glow.add(Vector3(0.0, y + 3.32, z - 0.36), Vector3(0.62, 0.62, 0.10),
			Color(0.55, 0.95, 1.0))
	_add_halo(Vector3(0.0, y + 3.32, z - 0.5), 1.35, _halo_cyan, "GateRuneHalo")
	_wood.add(Vector3(0.0, y + 2.45, z), Vector3(0.16, 0.55, 0.16), WOOD_DARK)
	_glow.add(Vector3(0.0, y + 2.10, z), Vector3(0.28, 0.34, 0.28), Color(0.50, 0.92, 1.0))
	# 门牌
	_wood.add(Vector3(3.6, y + 1.15, z), Vector3(0.16, 2.3, 0.16), WOOD_DARK)
	_wood.add(Vector3(3.6, y + 1.95, z - 0.08), Vector3(1.15, 0.72, 0.12), WOOD_LIGHT)
	_add_collider(Vector3(3.6, y + 1.15, z), Vector3(0.4, 2.3, 0.4))


func _build_tower() -> void:
	var cx := -6.8
	var cz := -4.8
	var y := _surface_y(cx, cz)
	var post_h := 4.9
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var px := cx + 1.25 * float(sx)
			var pz := cz + 1.25 * float(sz)
			_wood.add(Vector3(px, y + post_h * 0.5, pz),
					Vector3(0.42, post_h, 0.42), WOOD_DARK)
			_add_collider(Vector3(px, y + post_h * 0.5, pz), Vector3(0.5, post_h, 0.5))
	# 平台与护栏
	_wood.add(Vector3(cx, y + 4.72, cz), Vector3(3.55, 0.28, 3.55), WOOD)
	_add_collider(Vector3(cx, y + 4.72, cz), Vector3(3.55, 0.28, 3.55))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_wood.add(Vector3(cx + 1.55 * float(sx), y + 5.35, cz + 1.55 * float(sz)),
					Vector3(0.18, 1.0, 0.18), WOOD)
	for sx in [-1, 1]:
		_wood.add(Vector3(cx + 1.55 * float(sx), y + 5.30, cz),
				Vector3(0.16, 0.16, 3.3), WOOD)
		_wood.add(Vector3(cx, y + 5.30, cz + 1.55 * float(sx)),
				Vector3(3.3, 0.16, 0.16), WOOD)
	# 屋顶：三级方块收分
	_wood.add(Vector3(cx, y + 5.62, cz), Vector3(4.25, 0.24, 4.25), WOOD_DARK)
	_wood.add(Vector3(cx, y + 5.86, cz), Vector3(3.05, 0.24, 3.05), WOOD)
	_wood.add(Vector3(cx, y + 6.08, cz), Vector3(1.85, 0.22, 1.85), WOOD_LIGHT)
	# 悬挂灯笼
	_wood.add(Vector3(cx + 0.95, y + 4.35, cz + 1.45), Vector3(0.08, 0.55, 0.08), WOOD_DARK)
	_glow.add(Vector3(cx + 0.95, y + 4.02, cz + 1.45), Vector3(0.26, 0.34, 0.26),
			Color(0.62, 0.94, 1.0))
	_add_halo(Vector3(cx + 0.95, y + 4.02, cz + 1.45), 1.15, _halo_cyan, "TowerLanternHalo")
	# 爬梯（视觉）
	for sx in [-1, 1]:
		_wood.add(Vector3(cx + 0.42 * float(sx), y + 2.45, cz + 1.62),
				Vector3(0.10, 4.9, 0.10), WOOD_LIGHT)
	for i in 9:
		_wood.add(Vector3(cx, y + 0.55 + float(i) * 0.48, cz + 1.62),
				Vector3(1.0, 0.09, 0.09), WOOD_LIGHT)
	# 木箱
	_wood.add(Vector3(cx + 2.1, y + 0.35, cz + 1.4), Vector3(0.7, 0.7, 0.7), WOOD, 0.2)
	_wood.add(Vector3(cx + 2.1, y + 0.95, cz + 1.4), Vector3(0.5, 0.5, 0.5), WOOD_DARK, 0.5)
	_add_collider(Vector3(cx + 2.1, y + 0.5, cz + 1.4), Vector3(0.8, 1.0, 0.8))


func _build_fence() -> void:
	var radius := 8.2
	var posts: Array[Dictionary] = []
	for i in 20:
		var a := TAU * float(i) / 20.0
		var deg := rad_to_deg(a)
		var gap_gate := absf(deg - 90.0) < 24.0
		var tower_angle := rad_to_deg(atan2(-4.8, -6.8))
		var gap_tower := absf(angle_difference(a, deg_to_rad(tower_angle))) < deg_to_rad(24.0)
		if gap_gate or gap_tower:
			posts.append({})
			continue
		var x := cos(a) * radius
		var z := sin(a) * radius
		var y := _surface_y(x, z)
		_wood.add(Vector3(x, y + 0.55, z), Vector3(0.22, 1.1, 0.22), WOOD_DARK)
		posts.append({"pos": Vector3(x, y, z), "ok": true})
	for i in posts.size():
		var a: Dictionary = posts[i]
		var b: Dictionary = posts[(i + 1) % posts.size()]
		if not a.has("ok") or not b.has("ok"):
			continue
		var pa: Vector3 = a["pos"]
		var pb: Vector3 = b["pos"]
		var mid := (pa + pb) * 0.5
		var delta := pb - pa
		var length := delta.length()
		if length < 0.5:
			continue
		var yaw := atan2(delta.x, delta.z)
		for h in [0.45, 0.85]:
			_wood.add(Vector3(mid.x, mid.y + float(h), mid.z),
					Vector3(0.11, 0.10, length - 0.18), WOOD, yaw)
		_add_collider(Vector3(mid.x, mid.y + 0.55, mid.z),
				Vector3(0.22, 1.1, length - 0.1), yaw)


# ── 植被 / 石头 / 细节 ──────────────────────────────────────────────────────

func _build_trees() -> void:
	var attempts := 0
	while _tree_spots.size() < 16 and attempts < 400:
		attempts += 1
		var ang := _rng.randf() * TAU
		var rad := _rng.randf_range(11.0, 16.2)
		var x := cos(ang) * rad
		var z := sin(ang) * rad
		if absf(x) < 4.0 and z > 5.0:
			continue
		var h := int(_surface_y(x, z))
		if h < 2:
			continue
		if Vector2(x, z).distance_to(Vector2(-6.8, -4.8)) < 4.0:
			continue
		var ok := true
		for other in _tree_spots:
			if Vector2(x, z).distance_to(other) < 3.2:
				ok = false
				break
		if not ok:
			continue
		_tree_spots.append(Vector2(x, z))
		_make_tree(Vector3(x, float(h), z))
	_tree_count = _tree_spots.size()


func _make_tree(base: Vector3) -> void:
	var trunk_h := _rng.randi_range(2, 3)
	var thick := _rng.randf_range(0.50, 0.68)
	_wood.add(base + Vector3(0.0, float(trunk_h) * 0.5, 0.0),
			Vector3(thick, float(trunk_h), thick), WOOD)
	var leaf_col := LEAF_A.lerp(LEAF_B, _rng.randf())
	if _rng.randf() < 0.18:
		leaf_col = LEAF_C
	var scale := _rng.randf_range(0.95, 1.32)
	var top := base.y + float(trunk_h)
	_leaf.add(Vector3(base.x, top + 0.65, base.z),
			Vector3(2.55, 1.20, 2.55) * scale, leaf_col)
	_leaf.add(Vector3(base.x, top + 1.60, base.z),
			Vector3(1.95, 1.05, 1.95) * scale, leaf_col.lerp(LEAF_B, 0.4))
	_leaf.add(Vector3(base.x, top + 2.35, base.z),
			Vector3(1.20, 0.90, 1.20) * scale, leaf_col.lerp(LEAF_B, 0.65))
	_leaf.add(Vector3(base.x, top + 2.78, base.z),
			Vector3(0.68, 0.40, 0.68) * scale,
			LEAF_B.lerp(Color(0.38, 0.58, 0.32), 0.45))
	var side := Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0))
	side = side.normalized() * (1.35 * scale)
	_leaf.add(Vector3(base.x + side.x, top + 1.10, base.z + side.z),
			Vector3(1.05, 0.90, 1.05) * scale, leaf_col.lerp(LEAF_C, 0.3))
	_add_collider(base + Vector3(0.0, float(trunk_h) * 0.5, 0.0),
			Vector3(0.85, float(trunk_h) + 0.4, 0.85))


func _build_rocks() -> void:
	var spots: Array[Vector2] = []
	var attempts := 0
	while spots.size() < 18 and attempts < 300:
		attempts += 1
		var ang := _rng.randf() * TAU
		var rad := _rng.randf_range(9.3, 16.4)
		var x := cos(ang) * rad
		var z := sin(ang) * rad
		if absf(x) < 3.8 and z > 4.0:
			continue
		var h := int(_surface_y(x, z))
		if h < 1:
			continue
		var ok := true
		for other in spots:
			if Vector2(x, z).distance_to(other) < 2.4:
				ok = false
				break
		if not ok:
			continue
		spots.append(Vector2(x, z))
		var rock_scale := _rng.randf_range(0.55, 1.5)
		_rock_spots.append({"pos": Vector2(x, z), "scale": rock_scale})
		_make_rock(Vector3(x, float(h), z), rock_scale)
	_rock_count = spots.size()


func _make_rock(base: Vector3, scale: float) -> void:
	var yaw := _rng.randf() * TAU
	var col := STONE.lerp(STONE_DARK, _rng.randf())
	_stone.add(base + Vector3(0.0, scale * 0.38, 0.0),
			Vector3(scale, scale * 0.78, scale * 0.88), col, yaw)
	if scale > 0.9:
		var off := Vector3(_rng.randf_range(-0.7, 0.7), 0.0, _rng.randf_range(-0.7, 0.7))
		_stone.add(base + off + Vector3(0.0, scale * 0.20, 0.0),
				Vector3(scale * 0.55, scale * 0.42, scale * 0.6),
				col.lerp(STONE, 0.35), yaw + 0.7)
		_add_collider(base + Vector3(0.0, scale * 0.38, 0.0),
				Vector3(scale * 0.95, scale * 0.8, scale * 0.95), yaw)


func _build_details() -> void:
	# 草丛：低矮方片，不做碰撞
	var placed := 0
	var attempts := 0
	while placed < 260 and attempts < 1600:
		attempts += 1
		var ang := _rng.randf() * TAU
		var rad := sqrt(_rng.randf()) * 16.2
		var x := cos(ang) * rad
		var z := sin(ang) * rad
		var h := _surface_y(x, z)
		if h <= 0.0:
			continue
		if Vector2(x, z).length() < 1.9:
			continue
		var s := _rng.randf_range(0.10, 0.26)
		_tuft.add(Vector3(x, h + s * 0.5, z), Vector3(s * 0.7, s, s * 0.7),
				TUFT.lerp(GRASS_B, _rng.randf()), _rng.randf() * TAU)
		placed += 1
	# 发光蘑菇：靠近树根，蓝色小点
	for i in 14:
		if _tree_spots.is_empty():
			break
		var t: Vector2 = _tree_spots[_rng.randi() % _tree_spots.size()]
		var off := Vector2(_rng.randf_range(-1.8, 1.8), _rng.randf_range(-1.8, 1.8))
		var p := t + off
		var h := _surface_y(p.x, p.y)
		if h <= 0.0:
			continue
		var stem := _rng.randf_range(0.10, 0.18)
		_wood.add(Vector3(p.x, h + stem * 0.5, p.y), Vector3(0.07, stem, 0.07), WOOD_DARK)
		_glow.add(Vector3(p.x, h + stem + 0.03, p.y),
				Vector3(0.18, 0.08, 0.18), Color(0.45, 0.92, 1.0), _rng.randf() * TAU)


func _build_clutter() -> void:
	# 篝火长凳
	_bench(Vector3(3.05, 0.0, 0.35), 0.25)
	_bench(Vector3(-2.55, 0.0, -1.55), 1.35)
	# 倒木（营地内外都有，呼应参考里的木质散落）
	_fallen_log(Vector3(4.6, 0.0, -3.2), 0.55, 2.8)
	_fallen_log(Vector3(-3.4, 0.0, 3.8), -0.95, 2.3)
	_fallen_log(Vector3(9.0, 0.0, 3.4), 2.25, 3.1)
	# 树桩
	_stump(Vector3(-6.0, 0.0, 3.2), 0.3)
	_stump(Vector3(2.6, 0.0, -6.3), 1.1)
	# 枯树剪影
	_dead_tree(Vector3(-10.6, 0.0, 2.8), 0.7)
	_dead_tree(Vector3(8.8, 0.0, -8.3), -0.4)


func _bench(flat: Vector3, yaw: float) -> void:
	var y := _surface_y(flat.x, flat.z)
	var b := Basis(Vector3.UP, yaw)
	_wood.add_basis(Vector3(flat.x, y + 0.52, flat.z),
			b.scaled(Vector3(1.9, 0.16, 0.52)), WOOD_LIGHT)
	for sx in [-0.7, 0.7]:
		var leg: Vector3 = Vector3(flat.x, y + 0.25, flat.z) + b * Vector3(sx, 0.0, 0.0)
		_wood.add(leg, Vector3(0.16, 0.5, 0.44), WOOD_DARK, yaw)
	_add_collider(Vector3(flat.x, y + 0.52, flat.z), Vector3(1.9, 0.20, 0.52), yaw)
	_add_shadow(flat.x, flat.z, 2.2, 0.95)


func _fallen_log(flat: Vector3, yaw: float, length: float) -> void:
	var y := _surface_y(flat.x, flat.z)
	var b := Basis(Vector3.UP, yaw)
	var center := Vector3(flat.x, y + 0.26, flat.z)
	_wood.add(center, Vector3(length, 0.50, 0.50), WOOD_DARK, yaw)
	var end: Vector3 = center + b * Vector3(length * 0.5, 0.0, 0.0)
	_wood.add(end, Vector3(0.56, 0.56, 0.56), WOOD_LIGHT, yaw)
	_add_collider(center, Vector3(length, 0.54, 0.54), yaw)
	_add_shadow(flat.x, flat.z, length + 0.6, 0.95)


func _stump(flat: Vector3, yaw: float) -> void:
	var y := _surface_y(flat.x, flat.z)
	_wood.add(Vector3(flat.x, y + 0.28, flat.z), Vector3(0.74, 0.56, 0.74), WOOD_DARK, yaw)
	_wood.add(Vector3(flat.x, y + 0.58, flat.z), Vector3(0.62, 0.05, 0.62), WOOD_LIGHT, yaw)
	_add_collider(Vector3(flat.x, y + 0.28, flat.z), Vector3(0.8, 0.58, 0.8))
	_add_shadow(flat.x, flat.z, 1.0, 1.0)


func _dead_tree(flat: Vector3, yaw: float) -> void:
	var y := _surface_y(flat.x, flat.z)
	var h := 3.1
	_wood.add(Vector3(flat.x, y + h * 0.5, flat.z), Vector3(0.34, h, 0.34), WOOD_DARK)
	for i in 3:
		var ang := yaw + float(i) * 2.1
		var by := y + 1.55 + float(i) * 0.55
		var b := Basis.from_euler(Vector3(0.0, ang, 0.55 - float(i) * 0.2))
		var off := Vector3(cos(ang), 0.0, sin(ang)) * 0.55
		_wood.add_basis(Vector3(flat.x + off.x, by, flat.z + off.z),
				b.scaled(Vector3(1.1, 0.16, 0.16)), WOOD_DARK)
	_add_collider(Vector3(flat.x, y + 1.5, flat.z), Vector3(0.5, 3.0, 0.5))
	_add_shadow(flat.x, flat.z, 1.3, 1.3)


func _add_halo(pos: Vector3, size: float, mat: StandardMaterial3D,
		node_name: String) -> MeshInstance3D:
	var halo := MeshInstance3D.new()
	halo.name = node_name
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	halo.mesh = quad
	halo.material_override = mat
	halo.position = pos
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)
	return halo


func _add_shadow(x: float, z: float, sx: float, sz: float) -> void:
	var y := _surface_y(x, z) + 0.055
	_shadow_xforms.append(Transform3D(Basis.from_scale(Vector3(sx, 1.0, sz)),
			Vector3(x, y, z)))


func _build_contact_shadows() -> void:
	for spot in _tree_spots:
		_add_shadow(spot.x, spot.y, 2.7, 2.7)
	for rock in _rock_spots:
		var s: float = float(rock["scale"]) * 1.5
		var pos: Vector2 = rock["pos"]
		_add_shadow(pos.x, pos.y, s, s)
	_add_shadow(0.0, 8.8, 6.8, 2.2)
	_add_shadow(-6.8, -4.8, 5.6, 5.6)
	_add_shadow(0.0, 0.0, 2.9, 2.9)
	for torch in _torches:
		var p: Vector3 = torch["pos"]
		_add_shadow(p.x, p.z, 0.95, 0.95)


func _build_shadow_batch() -> void:
	if _shadow_xforms.is_empty():
		return
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = plane
	mm.instance_count = _shadow_xforms.size()
	for i in _shadow_xforms.size():
		mm.set_instance_transform(i, _shadow_xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "BatchContactShadows"
	mmi.multimesh = mm
	mmi.material_override = _shadow_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	_multimesh_count += 1


func _make_dot_texture() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.6),
		Color(1.0, 1.0, 1.0, 0.15), Color(1.0, 1.0, 1.0, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 32
	tex.height = 32
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex


# ── 火把 / 粒子 ─────────────────────────────────────────────────────────────

func _build_torches() -> void:
	var spots := [
		Vector2(-2.9, 8.0), Vector2(2.9, 8.0),
		Vector2(-7.0, 1.2), Vector2(7.0, 1.2),
		Vector2(-5.2, -6.6), Vector2(0.0, -8.0),
	]
	for i in spots.size():
		var p: Vector2 = spots[i]
		var y := _surface_y(p.x, p.y)
		var base := Vector3(p.x, y, p.y)
		var torch := _make_torch(i, base)
		torch["lit"] = DEFAULT_LIT.has(i)
		_torches.append(torch)
	for i in _torches.size():
		set_torch_lit(i, bool(_torches[i]["lit"]))


func _make_torch(index: int, base: Vector3) -> Dictionary:
	_wood.add(base + Vector3(0.0, 1.0, 0.0), Vector3(0.18, 2.0, 0.18), WOOD_DARK)
	_wood.add(base + Vector3(0.0, 1.92, 0.0), Vector3(0.52, 0.12, 0.52), WOOD_LIGHT)
	_wood.add(base + Vector3(0.0, 2.02, 0.0), Vector3(0.26, 0.24, 0.26), WOOD_DARK)
	_add_collider(base + Vector3(0.0, 1.0, 0.0), Vector3(0.35, 2.0, 0.35))
	var head := base + Vector3(0.0, 2.24, 0.0)
	var flames: Array[MeshInstance3D] = []
	for j in 2:
		var flame := MeshInstance3D.new()
		flame.name = "Torch%dFlame%d" % [index, j]
		var box := BoxMesh.new()
		box.size = Vector3(0.30, 0.40, 0.30) if j == 0 else Vector3(0.16, 0.22, 0.16)
		flame.mesh = box
		flame.material_override = _mat_flame if j == 0 else _mat_flame_core
		flame.position = head + Vector3(0.0, 0.12 + float(j) * 0.15, 0.0)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(flame)
		flames.append(flame)
	var halo := _add_halo(head + Vector3(0.0, 0.30, 0.0), 1.9, _halo_warm,
			"Torch%dHalo" % index)
	var light := OmniLight3D.new()
	light.name = "Torch%dLight" % index
	light.light_color = Color(1.0, 0.62, 0.30)
	light.light_energy = 2.85
	light.omni_range = 9.0
	light.omni_attenuation = 1.1
	light.shadow_enabled = false
	light.position = head + Vector3(0.0, 0.35, 0.0)
	add_child(light)
	return {
		"pos": base,
		"head": head,
		"lit": false,
		"light": light,
		"flames": flames,
		"halo": halo,
	}


func _build_fireflies() -> void:
	_fireflies = CPUParticles3D.new()
	_fireflies.name = "Fireflies"
	_fireflies.amount = 42
	_fireflies.lifetime = 7.5
	_fireflies.preprocess = 4.0
	_fireflies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_fireflies.emission_box_extents = Vector3(11.5, 3.2, 11.5)
	_fireflies.position = Vector3(0.0, 3.0, 0.0)
	_fireflies.direction = Vector3(0.0, 1.0, 0.0)
	_fireflies.spread = 180.0
	_fireflies.initial_velocity_min = 0.04
	_fireflies.initial_velocity_max = 0.26
	_fireflies.gravity = Vector3(0.0, 0.015, 0.0)
	_fireflies.scale_amount_min = 0.5
	_fireflies.scale_amount_max = 1.3
	_fireflies.color = Color(0.72, 1.0, 0.55)
	_fireflies.local_coords = false
	var quad := QuadMesh.new()
	quad.size = Vector2(0.14, 0.14)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = _make_dot_texture()
	mat.emission_enabled = true
	mat.emission = Color(0.72, 1.0, 0.5)
	mat.emission_energy_multiplier = 1.8
	mat.disable_receive_shadows = true
	quad.material = mat
	_fireflies.mesh = quad
	_fireflies.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_fireflies)


func _build_embers() -> void:
	var embers := CPUParticles3D.new()
	embers.name = "CampfireEmbers"
	embers.amount = 18
	embers.lifetime = 1.25
	embers.preprocess = 0.8
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	embers.emission_sphere_radius = 0.26
	embers.position = campfire_position + Vector3(0.0, 0.55, 0.0)
	embers.direction = Vector3(0.0, 1.0, 0.0)
	embers.spread = 22.0
	embers.initial_velocity_min = 0.7
	embers.initial_velocity_max = 1.7
	embers.gravity = Vector3(0.0, 0.35, 0.0)
	embers.scale_amount_min = 0.4
	embers.scale_amount_max = 1.1
	embers.color = Color(1.0, 0.62, 0.24)
	embers.local_coords = false
	var quad := QuadMesh.new()
	quad.size = Vector2(0.12, 0.12)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = _make_dot_texture()
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.52, 0.16)
	mat.emission_energy_multiplier = 3.0
	mat.disable_receive_shadows = true
	quad.material = mat
	embers.mesh = quad
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(embers)


# ── 批次刷新 / 碰撞 ─────────────────────────────────────────────────────────

func _flush_batches() -> void:
	var names := ["TerrainTops", "TerrainSides", "GrassTufts", "Woodwork", "Foliage",
			"Rocks", "PathTiles", "BlueGlow"]
	for i in _batches.size():
		var mmi := _batches[i].build(self, "Batch" + names[i])
		_instances += _batches[i].count()
		if mmi != null:
			_multimesh_count += 1
	_build_shadow_batch()


func _add_collider(center: Vector3, size: Vector3, yaw := 0.0) -> void:
	_colliders.append({"center": center, "size": size, "yaw": yaw})


var _faces := PackedVector3Array()


func _build_collision() -> void:
	_faces.clear()
	for cz in GRID:
		for cx in GRID:
			var h := _cell_h(cx, cz)
			if h <= 0:
				continue
			var x0 := float(cx - HALF)
			var x1 := x0 + 1.0
			var z0 := float(cz - HALF)
			var z1 := z0 + 1.0
			var y := float(h)
			# 顶面 +Y
			_quad(Vector3(x0, y, z1), Vector3(x1, y, z1),
					Vector3(x1, y, z0), Vector3(x0, y, z0))
			# 暴露的侧面（与邻格高差）
			var north := _cell_h(cx, cz - 1)
			if north < h:
				_quad(Vector3(x1, float(north), z0), Vector3(x0, float(north), z0),
						Vector3(x0, y, z0), Vector3(x1, y, z0))
			var south := _cell_h(cx, cz + 1)
			if south < h:
				_quad(Vector3(x0, float(south), z1), Vector3(x1, float(south), z1),
						Vector3(x1, y, z1), Vector3(x0, y, z1))
			var west := _cell_h(cx - 1, cz)
			if west < h:
				_quad(Vector3(x0, float(west), z0), Vector3(x0, float(west), z1),
						Vector3(x0, y, z1), Vector3(x0, y, z0))
			var east := _cell_h(cx + 1, cz)
			if east < h:
				_quad(Vector3(x1, float(east), z1), Vector3(x1, float(east), z0),
						Vector3(x1, y, z0), Vector3(x1, y, z1))
	var body := StaticBody3D.new()
	body.name = "TerrainCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var concave := ConcavePolygonShape3D.new()
	concave.set_faces(_faces)
	shape.shape = concave
	body.add_child(shape)
	add_child(body)
	# 道具碰撞
	var props := StaticBody3D.new()
	props.name = "PropCollision"
	props.collision_layer = 1
	props.collision_mask = 0
	for c in _colliders:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = c["size"]
		cs.shape = box
		cs.position = c["center"]
		cs.rotation = Vector3(0.0, c["yaw"], 0.0)
		props.add_child(cs)
	add_child(props)
	# 边界墙：阻止离开可玩区
	var walls := StaticBody3D.new()
	walls.name = "BoundaryWalls"
	walls.collision_layer = 1
	walls.collision_mask = 0
	var rect := bounds
	var mid := rect.get_center()
	var wall_specs := [
		[Vector3(mid.x, 6.0, rect.position.y - 0.3), Vector3(rect.size.x + 2.0, 12.0, 0.6)],
		[Vector3(mid.x, 6.0, rect.end.y + 0.3), Vector3(rect.size.x + 2.0, 12.0, 0.6)],
		[Vector3(rect.position.x - 0.3, 6.0, mid.y), Vector3(0.6, 12.0, rect.size.y + 2.0)],
		[Vector3(rect.end.x + 0.3, 6.0, mid.y), Vector3(0.6, 12.0, rect.size.y + 2.0)],
	]
	for spec in wall_specs:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = spec[1]
		cs.shape = box
		cs.position = spec[0]
		walls.add_child(cs)
	add_child(walls)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	# 绕序按 Godot 三角面前向（由上向下看为顺时针），保证顶面 +Y 可碰撞。
	_faces.append(a)
	_faces.append(c)
	_faces.append(b)
	_faces.append(a)
	_faces.append(d)
	_faces.append(c)


# ── 火把交互 / 每帧火光 ────────────────────────────────────────────────────

func _process(delta: float) -> void:
	_time += delta
	for i in _torches.size():
		var torch: Dictionary = _torches[i]
		if not bool(torch["lit"]):
			continue
		var light: OmniLight3D = torch["light"]
		light.light_energy = 1.85 + sin(_time * 8.5 + float(i) * 1.7) * 0.16 \
				+ sin(_time * 21.0 + float(i)) * 0.07
		for j in torch["flames"].size():
			var flame: MeshInstance3D = torch["flames"][j]
			var s := 1.0 + sin(_time * 12.0 + float(i) * 2.1 + float(j)) * 0.08
			flame.scale = Vector3(s, 1.0 + sin(_time * 15.0 + float(i) + float(j)) * 0.12, s)
		var halo: MeshInstance3D = torch["halo"]
		var hs := 1.0 + sin(_time * 9.0 + float(i) * 1.3) * 0.06
		halo.scale = Vector3(hs, hs, hs)
	if _campfire_light != null:
		_campfire_light.light_energy = 3.1 + sin(_time * 7.0) * 0.24 \
				+ sin(_time * 17.0 + 1.3) * 0.11
		for i in _campfire_flames.size():
			var flame: MeshInstance3D = _campfire_flames[i]
			flame.rotation.y = _time * 0.7 + float(i) * 0.9
			flame.scale = Vector3(1.0 + sin(_time * 9.0 + float(i)) * 0.10,
					1.0 + sin(_time * 11.0 + float(i) * 1.4) * 0.16,
					1.0 + cos(_time * 8.0 + float(i)) * 0.10)
		if _campfire_halo != null:
			var chs := 1.0 + sin(_time * 6.0) * 0.07 + sin(_time * 13.0) * 0.03
			_campfire_halo.scale = Vector3(chs, chs, chs)
	if _fireflies != null:
		_fireflies.position.x = sin(_time * 0.18) * 1.4
		_fireflies.position.z = cos(_time * 0.14) * 1.4


func torch_count() -> int:
	return _torches.size()


func torch_position(index: int) -> Vector3:
	if index < 0 or index >= _torches.size():
		return Vector3.ZERO
	return _torches[index]["pos"]


func is_torch_lit(index: int) -> bool:
	if index < 0 or index >= _torches.size():
		return false
	return bool(_torches[index]["lit"])


func set_torch_lit(index: int, lit: bool) -> void:
	if index < 0 or index >= _torches.size():
		return
	var torch: Dictionary = _torches[index]
	torch["lit"] = lit
	for flame in torch["flames"]:
		(flame as MeshInstance3D).visible = lit
	(torch["light"] as OmniLight3D).visible = lit
	(torch["halo"] as MeshInstance3D).visible = lit


func toggle_torch(index: int) -> bool:
	if index < 0 or index >= _torches.size():
		return false
	var want := not is_torch_lit(index)
	set_torch_lit(index, want)
	return want


func set_all_torches(lit: bool) -> void:
	for i in _torches.size():
		set_torch_lit(i, lit)


func lit_torch_count() -> int:
	var n := 0
	for t in _torches:
		if bool(t["lit"]):
			n += 1
	return n


func nearest_torch(pos: Vector3, max_dist := TORCH_RANGE) -> int:
	var best := -1
	var best_d := max_dist
	for i in _torches.size():
		var p: Vector3 = _torches[i]["pos"]
		var d := Vector2(pos.x - p.x, pos.z - p.z).length()
		if d < best_d:
			best_d = d
			best = i
	return best


func stats() -> Dictionary:
	return {
		"voxel_instances": _instances,
		"multimesh_count": _multimesh_count,
		"tree_count": _tree_count,
		"rock_count": _rock_count,
		"torch_total": _torches.size(),
		"torch_lit": lit_torch_count(),
		"prop_colliders": _colliders.size(),
	}
