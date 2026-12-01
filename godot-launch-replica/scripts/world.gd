extends Node3D
## 灯湾旅店 · 场景（T-008 美术整改版）：暖光手绘玩具箱。
## 目标色板 + 手绘图集 UV + 3 阶 toon 光 + 合并静态方向影 + 旅店重建 + 18 件微道具 + 土路/草簇。
## 玩法坐标 / 交互物数量 / 碰撞与 T-006 保持一致，只改视觉层。

const PLATEAU_Y := 0.34
const ARENA_RADIUS := 6.45
const GRASS_R := 6.6

var main
var tables: Array = []
var plots: Array = []
var herbs: Array = []
var fish_spots: Array = []
var coop = null
var cooking = null
var water_mat: ShaderMaterial
var sky_mat: ProceduralSkyMaterial
var env: Environment
var night_lilies: Array[Node3D] = []
var lantern_glows: Array[Sprite3D] = []
var window_glows: Array[Sprite3D] = []
var fireflies: CPUParticles3D
var guest_spawn_points: Array[Vector3] = []
var player_spawn := Vector3(0.4, PLATEAU_Y, 0.9)

var _base_sky_top := Color("#7fb3c4")
var _base_sky_horizon := Color("#f2e2c4")
var _night_top := Color("#1c2146")
var _night_horizon := Color("#3a3a6e")
var _dusk_horizon := Color("#e8a878")
var _rng := RandomNumberGenerator.new()
var _shadow_specs: Array = []
var _inn_cx := -2.3
var _inn_cz := -2.9


func setup(p_main) -> void:
	main = p_main
	name = "World"
	_rng.seed = 20261201
	guest_spawn_points = [
		Vector3(-6.0, PLATEAU_Y, 1.0),
		Vector3(6.0, PLATEAU_Y, -0.4),
		Vector3(-3.7, PLATEAU_Y, 4.8),
	]
	_build_environment()
	_build_terrain()
	_build_water()
	_build_inn()
	_build_patio()
	_build_tables()
	_build_farm()
	_build_cooking()
	_build_coop()
	_build_herbs()
	_build_fishing()
	_build_nature()
	_build_lanterns()
	_build_displays()
	_build_props()
	_build_fireflies()
	_build_static_shadows()


# ---------------------------------------------------------------- 环境/地形

func _build_environment() -> void:
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = _base_sky_top
	sky_mat.sky_horizon_color = _base_sky_horizon
	sky_mat.ground_bottom_color = Color("#46645e")
	sky_mat.ground_horizon_color = _base_sky_horizon
	sky_mat.sun_angle_max = 18.0
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#f2e4c8")
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color("#f2e2c4")
	env.fog_light_energy = 0.4
	env.fog_density = 0.0045
	env.fog_sky_affect = 0.15
	world_env.environment = env
	add_child(world_env)


func _build_terrain() -> void:
	var st := InnMesh.builder()
	var seg := 56
	var radii := [0.0, 2.2, 4.2, 5.6, 6.6, 6.95, 7.3, 8.1, 9.4, 12.0]
	var heights := [0.335, 0.336, 0.337, 0.338, 0.34, 0.22, 0.04, -0.5, -1.3, -2.8]
	for ri in radii.size() - 1:
		var r0: float = radii[ri]
		var r1: float = radii[ri + 1]
		var h0: float = heights[ri]
		var h1: float = heights[ri + 1]
		for i in seg:
			var a0 := TAU * float(i) / float(seg)
			var a1 := TAU * float(i + 1) / float(seg)
			var p00 := Vector3(cos(a0) * r0, h0, sin(a0) * r0)
			var p10 := Vector3(cos(a0) * r1, h1, sin(a0) * r1)
			var p11 := Vector3(cos(a1) * r1, h1, sin(a1) * r1)
			var p01 := Vector3(cos(a1) * r0, h0, sin(a1) * r0)
			var cell := _terrain_cell((r0 + r1) * 0.5)
			var ca := _terrain_color(r0, a0)
			var cb := _terrain_color(r1, a0)
			var cc := _terrain_color(r1, a1)
			var cd := _terrain_color(r0, a1)
			InnMesh.add_tri_grad(st, p00, p10, p11, ca, cb, cc, Vector3.UP, cell)
			InnMesh.add_tri_grad(st, p00, p11, p01, ca, cc, cd, Vector3.UP, cell)
	var mi := InnMesh.mesh_node(InnMesh.finish(st), "Island")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _terrain_cell(r: float) -> int:
	if r < 6.55:
		return 4
	if r < 7.35:
		return 6
	return 14


func _terrain_color(r: float, angle: float) -> Color:
	var col: Color
	if r < 6.55:
		var x := cos(angle) * r
		var z := sin(angle) * r
		var g := 0.5 + 0.5 * sin(x * 1.35 + z * 0.9)
		col = Color("#a4bd5c").lerp(Color("#b9cd70"), g * 0.16)
		col = col.lerp(Color("#73873f"), (0.5 + 0.5 * sin(x * 2.1 - z * 1.6)) * 0.10)
		# 径向微渐变 + 低频土斑（避免放射扇面）
		col = col.lerp(Color("#96b250"), clampf(r / 6.6, 0.0, 1.0) * 0.22)
		var patch := sin(x * 0.9 + 1.3) * cos(z * 1.1 - 0.6)
		if patch > 0.8:
			col = col.lerp(Color("#7a9444"), 0.28)
	elif r < 6.95:
		col = Color("#e0c890").lerp(Color("#eed8a6"), 0.5 + 0.5 * sin(angle * 9.0))
	elif r < 7.35:
		col = Color("#d4b57c").lerp(Color("#c0a56d"), clampf((r - 6.95) / 0.4, 0.0, 1.0))
	elif r < 8.2:
		col = Color("#c2aa78").lerp(Color("#9a9f72"), clampf((r - 7.35) / 0.85, 0.0, 1.0))
	else:
		col = Color("#6f8060").lerp(Color("#4e6658"), clampf((r - 8.2) / 4.0, 0.0, 1.0))
	return col


func _build_water() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	var water := MeshInstance3D.new()
	water.name = "Lake"
	water.mesh = plane
	water.position.y = 0.02
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://shaders/water.gdshader")
	water.material_override = water_mat
	add_child(water)


# ---------------------------------------------------------------- 旅店（重建：檐口/瓦/木构/烟囱/招牌/花箱/灯笼）

func _build_inn() -> void:
	var cx := _inn_cx
	var cz := _inn_cz
	var w := 3.4
	var d := 2.4
	var base := PLATEAU_Y
	var wall_h := 2.2
	var front := cz + d * 0.5
	var st := InnMesh.builder()

	# 石基 + 灰泥墙
	InnMesh.add_box(st, Vector3(cx, base + 0.14, cz), Vector3(w + 0.28, 0.28, d + 0.28), Color("#8c8a7e"), 5)
	InnMesh.add_box(st, Vector3(cx, base + 0.28 + wall_h * 0.5, cz), Vector3(w, wall_h, d), Color("#e6d2ac"), 0)

	# 木构：4 根前柱 + 2 根横梁 + 2 根角柱 = 8 根
	for x in [-1.6, -0.62, 0.62, 1.6]:
		InnMesh.add_box(st, Vector3(cx + x, base + 0.28 + wall_h * 0.5, front + 0.045), Vector3(0.1, wall_h, 0.09), Color("#5b3d27"), 1)
	for y in [0.28 + wall_h - 0.08, 0.28 + 1.18]:
		InnMesh.add_box(st, Vector3(cx, base + y, front + 0.045), Vector3(w + 0.04, 0.11, 0.08), Color("#5b3d27"), 1)
	for x in [-w * 0.5, w * 0.5]:
		for z in [-d * 0.5, d * 0.5]:
			InnMesh.add_box(st, Vector3(cx + x, base + 0.28 + wall_h * 0.5, cz + z), Vector3(0.1, wall_h, 0.1), Color("#5b3d27"), 1)

	# 门：5 条竖板 + 2 条铁铰链 + 门框
	InnMesh.add_box(st, Vector3(cx, base + 0.28 + 0.98, front + 0.075), Vector3(1.02, 1.96, 0.06), Color("#140d08"), 1)
	for i in 5:
		var x := -0.36 + i * 0.18
		InnMesh.add_box(st, Vector3(cx + x, base + 0.28 + 0.93, front + 0.105), Vector3(0.155, 1.78, 0.035), Color("#140d08"), 1)
	for y in [0.55, 1.45]:
		InnMesh.add_box(st, Vector3(cx, base + 0.28 + y, front + 0.135), Vector3(0.72, 0.05, 0.02), Color("#3f3a34"), 15)
	InnMesh.add_cyl(st, Vector3(cx + 0.34, base + 0.28 + 0.9, front + 0.15), 0.035, 0.025, Color("#d9a441"), 8, 15)
	# 台阶
	InnMesh.add_box(st, Vector3(cx, base + 0.06, front + 0.36), Vector3(1.3, 0.14, 0.44), Color("#9a968a"), 5)
	InnMesh.add_box(st, Vector3(cx, base + 0.02, front + 0.68), Vector3(1.5, 0.1, 0.36), Color("#8c8a7e"), 5)

	# 窗：2 扇、2×2 玻璃 + 木框 + 花箱
	for wx in [-1.12, 1.12]:
		var wy := base + 0.28 + 1.40
		InnMesh.add_box(st, Vector3(cx + wx, wy, front + 0.075), Vector3(0.8, 0.9, 0.07), Color("#5b3d27"), 1)
		for px in [-0.17, 0.17]:
			for py in [-0.19, 0.19]:
				InnMesh.add_box(st, Vector3(cx + wx + px, wy + py, front + 0.115), Vector3(0.3, 0.32, 0.03), Color("#3f6670"), 15)
		InnMesh.add_box(st, Vector3(cx + wx, wy, front + 0.14), Vector3(0.06, 0.72, 0.025), Color("#d8c9a4"), 7)
		InnMesh.add_box(st, Vector3(cx + wx, wy, front + 0.14), Vector3(0.66, 0.05, 0.025), Color("#d8c9a4"), 7)
		InnMesh.add_box(st, Vector3(cx + wx, wy - 0.53, front + 0.17), Vector3(0.9, 0.2, 0.24), Color("#7a4b2a"), 1)
		for i in 4:
			InnMesh.add_cone(st, Vector3(cx + wx - 0.3 + i * 0.2, wy - 0.4, front + 0.19), 0.035, 0.14, Color("#6f8a3f"), 5, 4)
			InnMesh.add_disc(st, Vector3(cx + wx - 0.3 + i * 0.2, wy - 0.26, front + 0.19), 0.045, Color("#f3ecd7"), 6, 0)

	# 侧墙木构 + 侧窗（相机可见东侧）
	for side_x: float in [cx + w * 0.5, cx - w * 0.5]:
		for z in [-0.82, 0.0, 0.82]:
			InnMesh.add_box(st, Vector3(side_x + (0.03 if side_x > cx else -0.03), base + 0.28 + wall_h * 0.5, cz + z), Vector3(0.08, wall_h, 0.1), Color("#5b3d27"), 1)
		InnMesh.add_box(st, Vector3(side_x + (0.03 if side_x > cx else -0.03), base + 0.28 + wall_h - 0.09, cz), Vector3(0.08, 0.1, d), Color("#5b3d27"), 1)
		var sx: float = side_x + (0.05 if side_x > cx else -0.05)
		var swy := base + 0.28 + 1.38
		InnMesh.add_box(st, Vector3(sx, swy, cz + 0.12), Vector3(0.07, 0.82, 0.74), Color("#5b3d27"), 1)
		for py in [-0.18, 0.18]:
			for pz in [-0.17, 0.17]:
				InnMesh.add_box(st, Vector3(sx + (0.05 if side_x > cx else -0.05), swy + py, cz + 0.12 + pz), Vector3(0.03, 0.32, 0.3), Color("#3f6670"), 15)
		InnMesh.add_box(st, Vector3(sx + (0.06 if side_x > cx else -0.06), swy, cz + 0.12), Vector3(0.025, 0.7, 0.05), Color("#d8c9a4"), 7)
		InnMesh.add_box(st, Vector3(sx + (0.06 if side_x > cx else -0.06), swy, cz + 0.12), Vector3(0.025, 0.05, 0.66), Color("#d8c9a4"), 7)
		InnMesh.add_box(st, Vector3(sx + (0.09 if side_x > cx else -0.09), swy - 0.48, cz + 0.12), Vector3(0.2, 0.2, 0.86), Color("#7a4b2a"), 1)
		for i in 4:
			InnMesh.add_cone(st, Vector3(sx + (0.12 if side_x > cx else -0.12), swy - 0.36, cz - 0.18 + i * 0.2), 0.035, 0.14, Color("#6f8a3f"), 5, 4)
			InnMesh.add_disc(st, Vector3(sx + (0.12 if side_x > cx else -0.12), swy - 0.22, cz - 0.18 + i * 0.2), 0.045, Color("#f3ecd7"), 6, 0)

	var eave_y := base + 0.28 + wall_h
	var roof_h := 1.2
	var roof_w := w + 1.0
	var roof_d := d + 1.0
	InnMesh.add_box(st, Vector3(cx, eave_y - 0.06, cz), Vector3(w + 0.5, 0.12, d + 0.5), Color("#5b3d27"), 1)
	InnMesh.add_roof(st, Vector3(cx, eave_y, cz), Vector3(roof_w, roof_h, roof_d), Color("#d07a56"), 2)
	# 瓦排压条（8 排，剪影层次）
	for row in range(1, 8):
		var t := float(row) / 8.0
		var y := eave_y + t * roof_h
		var hz := roof_d * 0.5 * (1.0 - t)
		for side: float in [-1.0, 1.0]:
			var z: float = cz + hz * side
			var col := Color("#dd8f68") if row % 2 == 0 else Color("#c4684a")
			var t2 := minf(t + 0.075, 1.0)
			var y2 := eave_y + t2 * roof_h
			var hz2 := roof_d * 0.5 * (1.0 - t2)
			var z2: float = cz + hz2 * side
			InnMesh.add_quad(st,
				Vector3(cx - roof_w * 0.5 + 0.04, y + 0.018, z + 0.02 * side),
				Vector3(cx + roof_w * 0.5 - 0.04, y + 0.018, z + 0.02 * side),
				Vector3(cx + roof_w * 0.5 - 0.04, y2 + 0.018, z2 + 0.02 * side),
				Vector3(cx - roof_w * 0.5 + 0.04, y2 + 0.018, z2 + 0.02 * side),
				col, 2)
	# 屋脊 / 檐口封板 / 山墙压边
	InnMesh.add_box(st, Vector3(cx, eave_y + roof_h + 0.02, cz), Vector3(roof_w + 0.06, 0.12, 0.16), Color("#7b3423"), 2)
	for side in [-1.0, 1.0]:
		InnMesh.add_box(st, Vector3(cx, eave_y - 0.05, cz + roof_d * 0.5 * side), Vector3(roof_w + 0.04, 0.16, 0.08), Color("#5b3d27"), 1)
	for x in [-roof_w * 0.5, roof_w * 0.5]:
		InnMesh.add_box(st, Vector3(cx + x, eave_y - 0.05, cz), Vector3(0.08, 0.16, roof_d), Color("#5b3d27"), 1)
	# 山墙木构
	InnMesh.add_box(st, Vector3(cx - w * 0.5 - 0.005, eave_y + roof_h * 0.45, cz), Vector3(0.06, roof_h * 0.9, 0.1), Color("#5b3d27"), 1)
	InnMesh.add_box(st, Vector3(cx + w * 0.5 + 0.005, eave_y + roof_h * 0.45, cz), Vector3(0.06, roof_h * 0.9, 0.1), Color("#5b3d27"), 1)

	# 烟囱
	InnMesh.add_box(st, Vector3(cx + 1.15, base + 3.55, cz - 0.35), Vector3(0.42, 1.0, 0.42), Color("#8c8a7e"), 5)
	InnMesh.add_box(st, Vector3(cx + 1.15, base + 4.06, cz - 0.35), Vector3(0.52, 0.12, 0.52), Color("#6a685e"), 13)
	# 店招：木框 + 羊皮纸
	InnMesh.add_box(st, Vector3(cx, base + 2.55, front + 0.28), Vector3(1.5, 0.42, 0.08), Color("#5b3d27"), 1)
	InnMesh.add_box(st, Vector3(cx, base + 2.55, front + 0.33), Vector3(1.36, 0.32, 0.03), Color("#e3d1b0"), 7)
	InnMesh.add_box(st, Vector3(cx - 0.6, base + 2.74, front + 0.1), Vector3(0.05, 0.05, 0.42), Color("#3f3a34"), 15)
	InnMesh.add_box(st, Vector3(cx + 0.6, base + 2.74, front + 0.1), Vector3(0.05, 0.05, 0.42), Color("#3f3a34"), 15)
	# 门口壁灯
	for wx in [-0.8, 0.8]:
		InnMesh.add_box(st, Vector3(cx + wx, base + 2.12, front + 0.16), Vector3(0.16, 0.24, 0.16), Color("#4a3726"), 1)
		InnMesh.add_box(st, Vector3(cx + wx, base + 2.12, front + 0.16), Vector3(0.1, 0.16, 0.1), Color("#ffcf6a"), 15)
		InnMesh.add_roof(st, Vector3(cx + wx, base + 2.25, front + 0.16), Vector3(0.26, 0.12, 0.26), Color("#7b3423"), 2)

	var house := InnMesh.mesh_node(InnMesh.finish(st), "Inn")
	add_child(house)
	_add_static_box(Vector3(cx, base + 1.45, cz), Vector3(w + 0.3, 2.9, d + 0.3))

	for wx in [-1.12, 1.12, -0.8, 0.8]:
		var halo := Sprite3D.new()
		halo.texture = InnMesh.radial_texture()
		halo.modulate = Color(1.0, 0.76, 0.36, 0.0)
		halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		halo.pixel_size = 0.007
		halo.scale = Vector3(1.8, 1.8, 1.8)
		halo.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		halo.position = Vector3(cx + wx, base + (1.62 if absf(wx) > 1.0 else 2.12), front + 0.35)
		add_child(halo)
		window_glows.append(halo)

	var sign := Label3D.new()
	sign.name = "InnSign"
	sign.text = "灯湾旅店"
	sign.font = InnAssets.ui_font()
	sign.font_size = 64
	sign.pixel_size = 0.0032
	sign.outline_size = 10
	sign.outline_modulate = Color("#4a3726")
	sign.modulate = Color("#3d2b1c")
	sign.position = Vector3(cx, base + 2.55, front + 0.36)
	sign.double_sided = false
	sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sign)

	# 近黑门洞（独立 fog_disabled 材质：给场景一个真正的深色核心 / P0-1 Lmin）
	var door_mat := ShaderMaterial.new()
	door_mat.shader = load("res://shaders/flat_dark.gdshader")
	door_mat.set_shader_parameter("color", Color("#0a0705"))
	var door_panel := MeshInstance3D.new()
	door_panel.name = "DoorPanel"
	var dbox := BoxMesh.new()
	dbox.size = Vector3(0.82, 1.72, 0.03)
	door_panel.mesh = dbox
	door_panel.material_override = door_mat
	door_panel.position = Vector3(cx, base + 0.28 + 0.91, front + 0.145)
	door_panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(door_panel)
	for i in 5:
		var groove := MeshInstance3D.new()
		var gbox := BoxMesh.new()
		gbox.size = Vector3(0.012, 1.6, 0.01)
		groove.mesh = gbox
		groove.material_override = door_mat
		groove.position = Vector3(cx - 0.32 + i * 0.16, base + 0.28 + 0.9, front + 0.165)
		add_child(groove)
	var knob := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.045
	sphere.height = 0.09
	knob.mesh = sphere
	knob.material_override = InnMesh.flat_material(Color("#d9a441"))
	knob.position = Vector3(cx + 0.29, base + 0.28 + 0.95, front + 0.18)
	add_child(knob)

	# 烟囱炊烟（对象少、一次性 emitter，不新增每帧节点）
	var smoke := CPUParticles3D.new()
	smoke.name = "ChimneySmoke"
	smoke.amount = 12
	smoke.lifetime = 3.2
	smoke.preprocess = 1.0
	smoke.emitting = true
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 0.16
	smoke.direction = Vector3(0, 1, 0)
	smoke.spread = 12.0
	smoke.gravity = Vector3(0.06, 0.12, 0)
	smoke.initial_velocity_min = 0.12
	smoke.initial_velocity_max = 0.3
	smoke.scale_amount_min = 0.05
	smoke.scale_amount_max = 0.13
	var quad := QuadMesh.new()
	quad.size = Vector2(0.5, 0.5)
	smoke.mesh = quad
	smoke.material_override = InnMesh.soft_material(Color(0.92, 0.9, 0.86), 0.18)
	smoke.position = Vector3(cx + 1.15, base + 4.12, cz - 0.35)
	add_child(smoke)

	_shadow_specs.append([Vector3(cx + 0.2, base, cz + 0.5), 2.1])
	_shadow_specs.append([Vector3(cx - 1.4, base, cz - 0.2), 1.5])


func _build_patio() -> void:
	var st := InnMesh.builder()
	# 泥土地面 + 石台阶
	InnMesh.add_disc(st, Vector3(0.2, PLATEAU_Y + 0.012, 0.35), 2.72, Color("#c29a6b"), 26, 3)
	InnMesh.add_disc(st, Vector3(0.2, PLATEAU_Y + 0.016, 0.35), 2.2, Color("#b58a5c"), 24, 3)
	# 土路网络（宽 0.9–1.15m）
	_add_path(st, Vector3(-2.3, 0, -1.35), Vector3(-1.35, 0, 0.2), 1.05)
	_add_path(st, Vector3(-0.6, 0, 0.8), Vector3(-3.6, 0, 1.6), 1.0)
	_add_path(st, Vector3(1.4, 0, 0.0), Vector3(3.0, 0, -1.6), 1.0)
	_add_path(st, Vector3(1.6, 0, 0.8), Vector3(3.9, 0, 1.1), 1.0)
	_add_path(st, Vector3(0.8, 0, 2.5), Vector3(1.4, 0, 5.1), 1.1)
	_add_path(st, Vector3(-1.9, 0, 1.2), Vector3(-5.5, 0, 1.6), 1.0)
	_add_path(st, Vector3(2.2, 0, 0.1), Vector3(5.6, 0, -0.3), 1.0)
	_add_path(st, Vector3(-2.4, 0, 2.2), Vector3(-3.8, 0, 4.8), 1.0)
	_add_path(st, Vector3(2.9, 0, -1.5), Vector3(4.5, 0, -2.9), 0.95)
	_add_path(st, Vector3(-4.3, 0, 1.8), Vector3(-4.3, 0, 4.9), 0.9)
	# 路边碎石，打断平涂感
	for i in 18:
		var a := _rng.randf_range(0.0, TAU)
		var r := _rng.randf_range(2.9, 5.9)
		var p := Vector3(cos(a) * r, PLATEAU_Y + 0.02, sin(a) * r)
		InnMesh.add_box(st, p, Vector3(0.12, 0.05, 0.1), Color("#8c8a7e"), 5)
	var patio := InnMesh.mesh_node(InnMesh.finish(st), "Patio")
	patio.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(patio)


func _add_path(st: SurfaceTool, a: Vector3, b: Vector3, width: float) -> void:
	var ya := PLATEAU_Y + 0.018
	var dir := b - a
	dir.y = 0.0
	if dir.length() < 0.01:
		return
	dir = dir.normalized()
	var n := Vector3(-dir.z, 0, dir.x) * width * 0.5
	var pa := Vector3(a.x, ya, a.z)
	var pb := Vector3(b.x, ya, b.z)
	InnMesh.add_quad(st, pa + n, pb + n, pb - n, pa - n, Color("#b58a5c"), 3)


func _build_tables() -> void:
	var script := load("res://scripts/table_spot.gd")
	var spots := [
		Vector3(-1.0, PLATEAU_Y, -0.35),
		Vector3(1.8, PLATEAU_Y, -0.35),
		Vector3(0.45, PLATEAU_Y, 1.7),
	]
	for i in spots.size():
		var t := Node3D.new()
		t.name = "Table%d" % i
		t.set_script(script)
		t.position = spots[i]
		add_child(t)
		t.setup(main)
		tables.append(t)
		_shadow_specs.append([spots[i], 1.0])


# ---------------------------------------------------------------- 生产设施

func _build_farm() -> void:
	var script := load("res://scripts/crop_plot.gd")
	var data := [
		[Vector3(-4.5, PLATEAU_Y, 0.5), "radish", true],
		[Vector3(-3.2, PLATEAU_Y, 0.5), "tomato", false],
		[Vector3(-4.5, PLATEAU_Y, 1.85), "radish", true],
		[Vector3(-3.2, PLATEAU_Y, 1.85), "tomato", true],
		[Vector3(-4.5, PLATEAU_Y, 3.2), "tomato", false],
		[Vector3(-3.2, PLATEAU_Y, 3.2), "radish", false],
	]
	for i in data.size():
		var plot := Node3D.new()
		plot.name = "Plot%d" % i
		plot.set_script(script)
		plot.position = data[i][0]
		add_child(plot)
		plot.setup(main, data[i][1], data[i][2])
		plots.append(plot)
	# 篱笆
	var st := InnMesh.builder()
	for i in 7:
		var z := -0.4 + i * 0.62
		InnMesh.add_box(st, Vector3(-5.35, PLATEAU_Y + 0.24, z), Vector3(0.08, 0.48, 0.08), Color("#8a6a44"), 1)
	InnMesh.add_box(st, Vector3(-5.35, PLATEAU_Y + 0.34, 1.4), Vector3(0.06, 0.06, 4.0), Color("#7a5230"), 1)
	var fence := InnMesh.mesh_node(InnMesh.finish(st), "FarmFence")
	add_child(fence)
	_shadow_specs.append([Vector3(-4.1, PLATEAU_Y, 1.9), 1.5])


func _build_cooking() -> void:
	var c := Node3D.new()
	c.name = "CookingStation"
	c.set_script(load("res://scripts/cooking_station.gd"))
	c.position = Vector3(3.5, PLATEAU_Y, -2.3)
	add_child(c)
	c.setup(main)
	cooking = c
	_add_static_cylinder(Vector3(3.5, PLATEAU_Y + 0.6, -2.3), 0.75, 1.2)
	_shadow_specs.append([Vector3(3.5, PLATEAU_Y, -2.3), 1.55])


func _build_coop() -> void:
	var c := Node3D.new()
	c.name = "ChickenCoop"
	c.set_script(load("res://scripts/chicken_coop.gd"))
	c.position = Vector3(4.45, PLATEAU_Y, 0.95)
	c.rotation.y = -0.25
	add_child(c)
	c.setup(main)
	coop = c
	_add_static_box(Vector3(4.45, PLATEAU_Y + 0.7, 0.7), Vector3(3.0, 1.4, 2.3))
	_shadow_specs.append([Vector3(4.45, PLATEAU_Y, 0.95), 1.55])


func _build_herbs() -> void:
	var colors := [Color("#f0e9d0"), Color("#e88fb0")]
	var positions := [Vector3(-2.0, PLATEAU_Y, 4.15), Vector3(4.9, PLATEAU_Y, 2.9)]
	for i in 2:
		var h := Node3D.new()
		h.name = "HerbPatch%d" % i
		h.set_script(load("res://scripts/herb_patch.gd"))
		h.position = positions[i]
		add_child(h)
		h.setup(main, colors[i])
		herbs.append(h)
		_shadow_specs.append([positions[i], 0.55])


func _build_fishing() -> void:
	var positions := [Vector3(1.5, 0.0, 7.6), Vector3(-2.6, 0.0, 7.4), Vector3(4.6, 0.0, 6.6)]
	for i in positions.size():
		var f := Node3D.new()
		f.name = "FishingSpot%d" % i
		f.set_script(load("res://scripts/fishing_spot.gd"))
		f.position = positions[i]
		add_child(f)
		f.setup(main)
		fish_spots.append(f)


# ---------------------------------------------------------------- 自然/装饰

func _build_nature() -> void:
	var tree1 := InnAssets.make_prop("tree", 1.05, Color(0.92, 0.92, 0.82))
	tree1.position = Vector3(-5.3, PLATEAU_Y, -2.6)
	add_child(tree1)
	var tree2 := InnAssets.make_prop("tree", 0.92, Color(0.92, 0.95, 0.84))
	tree2.position = Vector3(5.2, PLATEAU_Y, -2.2)
	tree2.rotation.y = 1.3
	add_child(tree2)
	var tree3 := InnAssets.make_prop("tree", 0.82, Color(0.95, 0.92, 0.8))
	tree3.position = Vector3(1.7, PLATEAU_Y, -5.25)
	tree3.rotation.y = 2.1
	add_child(tree3)
	var bush1 := InnAssets.make_prop("bush", 0.7, Color(0.95, 0.93, 0.85))
	bush1.position = Vector3(-5.7, PLATEAU_Y, 2.9)
	add_child(bush1)
	var bush2 := InnAssets.make_prop("bush", 0.55, Color(0.92, 0.96, 0.86))
	bush2.position = Vector3(5.7, PLATEAU_Y, -3.9)
	add_child(bush2)
	var bush3 := InnAssets.make_prop("bush", 0.5, Color(0.96, 0.9, 0.84))
	bush3.position = Vector3(-2.9, PLATEAU_Y, 5.7)
	add_child(bush3)
	var rock1 := InnAssets.make_prop("rock", 0.55)
	rock1.position = Vector3(6.1, PLATEAU_Y + 0.05, 4.3)
	add_child(rock1)
	var rock2 := InnAssets.make_prop("rock", 0.4)
	rock2.position = Vector3(-6.3, PLATEAU_Y, 4.8)
	add_child(rock2)

	_shadow_specs.append([Vector3(-5.3, PLATEAU_Y, -2.6), 1.15])
	_shadow_specs.append([Vector3(5.2, PLATEAU_Y, -2.2), 0.95])
	_shadow_specs.append([Vector3(1.7, PLATEAU_Y, -5.25), 0.85])
	_shadow_specs.append([Vector3(-5.7, PLATEAU_Y, 2.9), 0.65])
	_shadow_specs.append([Vector3(5.7, PLATEAU_Y, -3.9), 0.55])
	_shadow_specs.append([Vector3(-2.9, PLATEAU_Y, 5.7), 0.5])
	_shadow_specs.append([Vector3(6.1, PLATEAU_Y, 4.3), 0.55])
	_shadow_specs.append([Vector3(-6.3, PLATEAU_Y, 4.8), 0.42])

	# 狐狸（CC-BY，见 CREDITS）
	var fox := InnAssets.make_prop("fox", 0.0065)
	fox.name = "Fox"
	fox.position = Vector3(-3.9, PLATEAU_Y + 0.02, 4.9)
	fox.rotation.y = -2.2
	add_child(fox)
	var fox_ap := InnAssets.find_animation_player(fox)
	if fox_ap != null:
		InnAssets.play(fox_ap, "Survey")
	fox.set_meta("ap", fox_ap)
	var fshadow := InnMesh.blob_shadow(0.38)
	fshadow.position = fox.position + Vector3(0, 0.006, 0)
	add_child(fshadow)

	_build_clustered_flowers()
	_build_reeds()
	_build_lilies()
	_build_grass()
	_build_shore_rocks()


func _build_clustered_flowers() -> void:
	# 7 个花簇，白/奶油为主，粉 ≤10%，不再撒蓝花
	var defs := [
		[Color("#f5f0dd"), 34], [Color("#f7e6b4"), 26], [Color("#e8a0b0"), 14],
	]
	var cluster_centers: Array[Vector3] = []
	for i in 7:
		var a := TAU * float(i) / 7.0 + 0.37
		var r := _rng.randf_range(5.0, 6.2)
		cluster_centers.append(Vector3(cos(a) * r, PLATEAU_Y + 0.005, sin(a) * r))
	for def in defs:
		var color: Color = def[0]
		var count: int = def[1]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = count
		mm.mesh = _flower_cluster_mesh(color)
		for i in count:
			var c: Vector3 = cluster_centers[_rng.randi_range(0, cluster_centers.size() - 1)]
			var a := _rng.randf_range(0.0, TAU)
			var r := _rng.randf_range(0.2, 1.0)
			var pos := c + Vector3(cos(a) * r, 0.0, sin(a) * r)
			var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * _rng.randf_range(0.7, 1.15))
			mm.set_instance_transform(i, Transform3D(basis, pos))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Flowers_%s" % color.to_html()
		mmi.multimesh = mm
		mmi.material_override = InnMesh.flat_toon_material()
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


func _flower_cluster_mesh(color: Color) -> ArrayMesh:
	var st := InnMesh.builder()
	for i in 3:
		var a := TAU * float(i) / 3.0
		var p := Vector3(cos(a) * 0.12, 0.0, sin(a) * 0.12)
		InnMesh.add_cyl(st, p + Vector3(0, 0.14, 0), 0.015, 0.28, Color("#5f7a33"), 4)
		for j in 4:
			var b := TAU * float(j) / 4.0
			InnMesh.add_disc(st, p + Vector3(cos(b) * 0.055, 0.3, sin(b) * 0.055), 0.055, color, 6)
		InnMesh.add_disc(st, p + Vector3(0, 0.31, 0), 0.04, Color("#e8c34a"), 6)
	return InnMesh.finish(st)


func _build_reeds() -> void:
	var st := InnMesh.builder()
	for i in 3:
		var a := TAU * float(i) / 3.0
		InnMesh.add_cone(st, Vector3(cos(a) * 0.08, 0.0, sin(a) * 0.08), 0.03, _rng.randf_range(0.5, 0.85), Color("#637a3a"), 5)
	InnMesh.add_cyl(st, Vector3(0, 0.15, 0), 0.02, 0.05, Color("#7a5230"), 4)
	var mesh := InnMesh.finish(st)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = 84
	mm.mesh = mesh
	for i in 84:
		var a := _rng.randf_range(0.0, TAU)
		var r := _rng.randf_range(6.55, 6.95)
		var pos := Vector3(cos(a) * r, PLATEAU_Y - 0.08, sin(a) * r)
		var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.3))
		mm.set_instance_transform(i, Transform3D(basis, pos))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Reeds"
	mmi.multimesh = mm
	mmi.material_override = InnMesh.flat_toon_material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _lily_pad_mesh() -> ArrayMesh:
	var st := InnMesh.builder()
	InnMesh.add_cyl(st, Vector3(0, 0.0, 0), 0.24, 0.03, Color("#4f7a3f"), 9)
	InnMesh.add_box(st, Vector3(0.14, 0.02, 0), Vector3(0.22, 0.02, 0.08), Color("#628f4c"), 4)
	return InnMesh.finish(st)


func _lotus_mesh(color: Color) -> ArrayMesh:
	var st := InnMesh.builder()
	for i in 6:
		var a := TAU * float(i) / 6.0
		InnMesh.add_disc(st, Vector3(cos(a) * 0.075, 0.1, sin(a) * 0.075), 0.065, color, 7)
	InnMesh.add_cyl(st, Vector3(0, 0.11, 0), 0.055, 0.04, Color("#e8c34a"), 8)
	return InnMesh.finish(st)


func _build_lilies() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = 64
	mm.mesh = _lily_pad_mesh()
	for i in 64:
		var a := _rng.randf_range(-PI * 0.15, PI * 1.15)
		var r := _rng.randf_range(7.5, 9.6)
		var pos := Vector3(cos(a) * r, 0.05, sin(a) * r)
		var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * _rng.randf_range(0.7, 1.25))
		mm.set_instance_transform(i, Transform3D(basis, pos))
	var pads := MultiMeshInstance3D.new()
	pads.name = "LilyPads"
	pads.multimesh = mm
	pads.material_override = InnMesh.flat_toon_material()
	pads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pads)

	for color in [Color("#f5f0dd"), Color("#e8a0b0")]:
		var fm := MultiMesh.new()
		fm.transform_format = MultiMesh.TRANSFORM_3D
		fm.instance_count = 18
		fm.mesh = _lotus_mesh(color)
		for i in 18:
			var a := _rng.randf_range(-PI * 0.1, PI * 1.1)
			var r := _rng.randf_range(7.6, 9.2)
			var pos := Vector3(cos(a) * r, 0.06, sin(a) * r)
			var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.3))
			fm.set_instance_transform(i, Transform3D(basis, pos))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Lotus_%s" % color.to_html()
		mmi.multimesh = fm
		mmi.material_override = InnMesh.flat_toon_material()
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)

	# 夜晚发光的睡莲
	var spots := [
		Vector3(1.8, 0.06, 8.4), Vector3(-1.2, 0.06, 8.9), Vector3(3.9, 0.06, 7.4),
		Vector3(-3.6, 0.06, 7.6), Vector3(5.2, 0.06, 5.6), Vector3(0.2, 0.06, 9.3),
	]
	for i in spots.size():
		var glow := Node3D.new()
		glow.name = "GlowLotus%d" % i
		glow.position = spots[i]
		var mi := MeshInstance3D.new()
		mi.mesh = _lotus_mesh(Color("#9ff2e8"))
		mi.material_override = InnMesh.glow_material(Color("#7fe6ff"), 0.85)
		glow.add_child(mi)
		var halo := Sprite3D.new()
		halo.texture = InnMesh.radial_texture()
		halo.modulate = Color(0.55, 1.0, 0.95, 0.65)
		halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		halo.pixel_size = 0.006
		halo.scale = Vector3(1.25, 1.25, 1.25)
		halo.position.y = 0.16
		halo.no_depth_test = false
		halo.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		glow.add_child(halo)
		glow.visible = false
		add_child(glow)
		night_lilies.append(glow)


func _build_lanterns() -> void:
	var spots := [
		Vector3(-2.3, PLATEAU_Y, -1.15),
		Vector3(2.9, PLATEAU_Y, -1.0),
		Vector3(0.2, PLATEAU_Y, 3.1),
	]
	for i in spots.size():
		var st := InnMesh.builder()
		InnMesh.add_cyl(st, Vector3(0, 0.8, 0), 0.05, 1.6, Color("#5b3d27"), 6, 1)
		InnMesh.add_box(st, Vector3(0, 1.55, 0), Vector3(0.3, 0.36, 0.3), Color("#4a3726"), 1)
		InnMesh.add_box(st, Vector3(0, 1.56, 0), Vector3(0.22, 0.28, 0.22), Color("#ffcf6a"), 15)
		InnMesh.add_roof(st, Vector3(0, 1.72, 0), Vector3(0.46, 0.18, 0.46), Color("#7b3423"), 2)
		var node := Node3D.new()
		node.name = "Lantern%d" % i
		node.position = spots[i]
		var mi := InnMesh.mesh_node(InnMesh.finish(st), "Post")
		node.add_child(mi)
		var halo := Sprite3D.new()
		halo.texture = InnMesh.radial_texture()
		halo.modulate = Color(1.0, 0.82, 0.45, 0.5)
		halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		halo.pixel_size = 0.007
		halo.scale = Vector3(1.35, 1.35, 1.35)
		halo.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		halo.position.y = 1.58
		node.add_child(halo)
		lantern_glows.append(halo)
		add_child(node)
		_add_static_cylinder(spots[i] + Vector3(0, 0.8, 0), 0.08, 1.6)
		_shadow_specs.append([spots[i], 0.28])


func _build_displays() -> void:
	var st := InnMesh.builder()
	InnDeco.food_table(st, Vector3(-1.55, PLATEAU_Y, 2.75))
	InnDeco.food_table(st, Vector3(3.0, PLATEAU_Y, 0.9))
	# 菜单牌
	InnMesh.add_box(st, Vector3(2.4, PLATEAU_Y + 0.72, 2.15), Vector3(0.82, 1.08, 0.07), Color("#5b3d27"), 1)
	InnMesh.add_box(st, Vector3(2.4, PLATEAU_Y + 0.76, 2.2), Vector3(0.68, 0.88, 0.02), Color("#e3d1b0"), 7)
	for x in [-0.3, 0.3]:
		InnMesh.add_box(st, Vector3(2.4 + x, PLATEAU_Y + 0.18, 2.28), Vector3(0.06, 0.6, 0.06), Color("#4c3423"), 1)
	var display := InnMesh.mesh_node(InnMesh.finish(st), "Displays")
	add_child(display)
	_add_static_box(Vector3(-1.55, PLATEAU_Y + 0.4, 2.75), Vector3(1.2, 0.8, 0.55))
	_add_static_box(Vector3(3.0, PLATEAU_Y + 0.4, 0.9), Vector3(1.2, 0.8, 0.55))
	_shadow_specs.append([Vector3(-1.55, PLATEAU_Y, 2.75), 0.75])
	_shadow_specs.append([Vector3(3.0, PLATEAU_Y, 0.9), 0.75])
	_shadow_specs.append([Vector3(2.4, PLATEAU_Y, 2.15), 0.55])

	var board := Node3D.new()
	board.name = "MenuBoard"
	var lbl := Label3D.new()
	lbl.text = "今日菜单\n蔬菜汤\n香草烤鱼\n田园拼盘"
	lbl.font = InnAssets.ui_font()
	lbl.font_size = 26
	lbl.pixel_size = 0.0030
	lbl.outline_size = 6
	lbl.outline_modulate = Color("#3d2b1c")
	lbl.modulate = Color("#3d2b1c")
	lbl.position = Vector3(2.4, PLATEAU_Y + 0.74, 2.225)
	lbl.rotation.y = 0.0
	board.add_child(lbl)
	add_child(board)


func _build_props() -> void:
	var st := InnMesh.builder()
	# 18+ 件微道具：酒桶/木箱/麻袋/凳/柴堆/水桶/锅架/香草串/晾鱼架/花盆
	var barrels := [
		[Vector3(-3.55, PLATEAU_Y, -1.0), 0.58, 0.23, 0.0],
		[Vector3(-3.2, PLATEAU_Y, -0.56), 0.52, 0.2, 0.1],
		[Vector3(0.95, PLATEAU_Y, -2.55), 0.6, 0.24, 0.2],
		[Vector3(4.0, PLATEAU_Y, -0.15), 0.5, 0.2, 0.05],
	]
	for b in barrels:
		InnDeco.barrel(st, b[0], b[1], b[2], b[3])
		_shadow_specs.append([b[0], 0.34])
	var crates := [
		[Vector3(2.95, PLATEAU_Y, -1.62), 0.5],
		[Vector3(2.58, PLATEAU_Y, -1.18), 0.42],
		[Vector3(4.65, PLATEAU_Y, -1.85), 0.55],
	]
	for c in crates:
		InnDeco.crate(st, c[0], c[1])
		_shadow_specs.append([c[0], c[1] * 0.8])
	var sacks := [Vector3(-2.95, PLATEAU_Y, 2.55), Vector3(2.55, PLATEAU_Y, 2.62)]
	for s in sacks:
		InnDeco.sack(st, s, 0.42)
		_shadow_specs.append([s, 0.32])
	var stools := [Vector3(0.6, PLATEAU_Y, 1.12), Vector3(2.55, PLATEAU_Y, 0.45), Vector3(-1.65, PLATEAU_Y, 0.6)]
	for s in stools:
		InnDeco.stool(st, s)
		_shadow_specs.append([s, 0.26])
	InnDeco.firewood(st, Vector3(4.3, PLATEAU_Y, -2.75))
	InnDeco.bucket(st, Vector3(0.15, PLATEAU_Y, -0.95))
	InnDeco.pot_rack(st, Vector3(2.78, PLATEAU_Y, -2.8))
	InnDeco.herb_string(st, Vector3(-3.35, PLATEAU_Y + 2.05, -1.53))
	InnDeco.herb_string(st, Vector3(-2.05, PLATEAU_Y + 2.05, -1.53))
	InnDeco.fish_rack(st, Vector3(4.35, PLATEAU_Y, 3.3))
	InnDeco.flower_pot(st, Vector3(_inn_cx - 0.82, PLATEAU_Y, -1.55), Color("#f5f0dd"))
	InnDeco.flower_pot(st, Vector3(_inn_cx + 0.82, PLATEAU_Y, -1.55), Color("#e8a0b0"))
	# 码头式小栈桥（岸线处，活动范围外）
	for i in 5:
		InnMesh.add_box(st, Vector3(0.6 + i * 0.45, 0.06, 7.55), Vector3(0.42, 0.08, 1.1), Color("#8a6a44"), 9)
		InnMesh.add_cyl(st, Vector3(0.6 + i * 0.45, -0.1, 7.15), 0.06, 0.5, Color("#5b3d27"), 6, 1)
		InnMesh.add_cyl(st, Vector3(0.6 + i * 0.45, -0.1, 7.95), 0.06, 0.5, Color("#5b3d27"), 6, 1)
	_shadow_specs.append([Vector3(4.3, PLATEAU_Y, -2.75), 0.45])
	_shadow_specs.append([Vector3(0.15, PLATEAU_Y, -0.95), 0.22])
	_shadow_specs.append([Vector3(2.78, PLATEAU_Y, -2.8), 0.55])
	_shadow_specs.append([Vector3(4.35, PLATEAU_Y, 3.3), 0.4])
	var props := InnMesh.mesh_node(InnMesh.finish(st), "Props")
	add_child(props)
	# 微道具不额外加碰撞：保持 bot/人类原有可走路径（只做视觉密度）


func _build_shore_rocks() -> void:
	var st := InnMesh.builder()
	var spots := [
		Vector3(-6.1, 0.18, 2.2), Vector3(-4.9, 0.16, 5.8), Vector3(5.9, 0.2, 2.4),
		Vector3(6.4, 0.16, -0.8), Vector3(-6.4, 0.16, -1.5), Vector3(2.6, 0.18, 6.5),
	]
	for i in spots.size():
		var s := _rng.randf_range(0.18, 0.34)
		InnMesh.add_box(st, spots[i] + Vector3(0, s * 0.25, 0), Vector3(s * 1.4, s * 0.6, s), Color("#8c8a7e"), 5)
		InnMesh.add_box(st, spots[i] + Vector3(s * 0.35, s * 0.15, s * 0.2), Vector3(s * 0.7, s * 0.4, s * 0.6), Color("#6a685e"), 13)
	var mesh := InnMesh.mesh_node(InnMesh.finish(st), "ShoreRocks")
	add_child(mesh)


func _build_fireflies() -> void:
	fireflies = CPUParticles3D.new()
	fireflies.name = "Fireflies"
	fireflies.amount = 40
	fireflies.lifetime = 5.0
	fireflies.preprocess = 2.0
	fireflies.emitting = false
	fireflies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fireflies.emission_box_extents = Vector3(8.0, 0.6, 7.0)
	fireflies.direction = Vector3(0, 1, 0)
	fireflies.spread = 60.0
	fireflies.gravity = Vector3.ZERO
	fireflies.initial_velocity_min = 0.05
	fireflies.initial_velocity_max = 0.2
	fireflies.scale_amount_min = 0.02
	fireflies.scale_amount_max = 0.05
	var quad := QuadMesh.new()
	quad.size = Vector2(0.12, 0.12)
	fireflies.mesh = quad
	fireflies.material_override = InnMesh.soft_material(Color("#e8ff9a"), 0.8)
	fireflies.position.y = 0.9
	add_child(fireflies)


func _build_grass() -> void:
	var mesh_a := _tuft_mesh(Color("#6f8a3c"))
	var mesh_b := _tuft_mesh(Color("#8fa84c"))
	for pair in [[mesh_a, 210], [mesh_b, 210]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = int(pair[1])
		mm.mesh = pair[0]
		var placed := 0
		var guard := 0
		while placed < int(pair[1]) and guard < 6000:
			guard += 1
			var a := _rng.randf_range(0.0, TAU)
			var r := _rng.randf_range(2.9, 6.3)
			var pos := Vector3(cos(a) * r, PLATEAU_Y + 0.004, sin(a) * r)
			if Vector2(pos.x - 0.2, pos.z - 0.35).length() < 2.95:
				continue
			if pos.x > -5.5 and pos.x < -2.5 and pos.z > -0.1 and pos.z < 3.9:
				continue
			if pos.x > -4.9 and pos.x < 0.2 and pos.z > -4.7 and pos.z < -1.2:
				continue
			if Vector2(pos.x - 3.5, pos.z + 2.3).length() < 1.6:
				continue
			if Vector2(pos.x - 4.45, pos.z - 0.95).length() < 1.7:
				continue
			var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * _rng.randf_range(0.55, 1.05))
			mm.set_instance_transform(placed, Transform3D(basis, pos))
			placed += 1
		mm.instance_count = placed
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Grass"
		mmi.multimesh = mm
		mmi.material_override = InnMesh.flat_toon_material()
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


func _tuft_mesh(color: Color) -> ArrayMesh:
	var st := InnMesh.builder()
	for i in 3:
		var a := TAU * float(i) / 3.0 + 0.3
		InnMesh.add_cone(st, Vector3(cos(a) * 0.07, 0.0, sin(a) * 0.07), 0.05, 0.34, color, 4)
	InnMesh.add_cone(st, Vector3(0, 0.0, 0), 0.05, 0.24, color.lightened(0.08), 4)
	return InnMesh.finish(st)


func _terrain_height(r: float) -> float:
	var radii := [0.0, 2.2, 4.2, 5.6, 6.6, 6.95, 7.3, 8.1, 9.4, 12.0]
	var heights := [0.335, 0.336, 0.337, 0.338, 0.34, 0.22, 0.04, -0.5, -1.3, -2.8]
	for i in radii.size() - 1:
		if r <= radii[i + 1]:
			var t: float = (r - float(radii[i])) / maxf(float(radii[i + 1]) - float(radii[i]), 0.001)
			return lerpf(heights[i], heights[i + 1], clampf(t, 0.0, 1.0))
	return heights[heights.size() - 1]


func _build_static_shadows() -> void:
	var st := InnMesh.builder()
	for spec in _shadow_specs:
		var pos: Vector3 = spec[0]
		var radius: float = spec[1]
		var r := Vector2(pos.x, pos.z).length()
		var y: float = 0.362 if r < 6.5 else _terrain_height(r) + 0.01
		InnMesh.add_shadow_ellipse(st, Vector3(pos.x, y, pos.z), radius)
	var shadows := InnMesh.shadow_mesh(st)
	add_child(shadows)


# ---------------------------------------------------------------- 状态

func set_daylight(t: float, day: int) -> void:
	if water_mat == null or sky_mat == null:
		return
	var dusk := smoothstep(0.55, 1.0, t) * 0.55
	var night := 0.0
	if day >= 2:
		night = smoothstep(0.5, 0.9, t)
	var top := _base_sky_top.lerp(_night_top, night).lerp(Color("#e8a37c"), dusk * 0.22)
	var horizon := _base_sky_horizon.lerp(_night_horizon, night)
	horizon = horizon.lerp(_dusk_horizon, dusk * 0.5 * (1.0 - night))
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = horizon
	sky_mat.ground_horizon_color = horizon
	water_mat.set_shader_parameter("night", night)
	InnMesh.set_night(night)
	InnAssets.set_night(night)
	env.fog_light_color = Color("#f2e2c4").lerp(Color("#2a3058"), night)
	var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.0025) * 0.06
	for i in lantern_glows.size():
		var halo := lantern_glows[i]
		var a := 0.22 + night * 0.75
		halo.modulate.a = a
		var s := (1.2 + night * 1.25) * pulse
		halo.scale = Vector3(s, s, s)
	for halo in window_glows:
		halo.modulate.a = night * 0.9
	for i in night_lilies.size():
		var lily := night_lilies[i]
		lily.visible = night > 0.06
		var s2 := 0.9 + night * 0.75 + sin(Time.get_ticks_msec() * 0.003 + i) * 0.07
		lily.scale = Vector3(s2, s2, s2)
	if fireflies != null:
		fireflies.emitting = night > 0.12


func get_free_table():
	for t in tables:
		if t.is_free():
			return t
	return null


func occupied_table_count() -> int:
	var n := 0
	for t in tables:
		if t.guest != null:
			n += 1
	return n


func reset_tables() -> void:
	for t in tables:
		t.reset_for_day()


func reset_run() -> void:
	for t in tables:
		t.reset_for_day()
	for p in plots:
		p.reset_plot()
	for h in herbs:
		h.reset_patch()
	if coop != null:
		coop.reset_coop()
	for f in fish_spots:
		f.reset_spot()


# ---------------------------------------------------------------- 碰撞

func _add_static_box(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = pos
	add_child(body)


func _add_static_cylinder(pos: Vector3, radius: float, height: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	shape.shape = cyl
	body.add_child(shape)
	body.position = pos
	add_child(body)
