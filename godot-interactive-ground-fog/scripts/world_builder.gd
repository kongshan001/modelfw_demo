extends Node3D
## 原创低模"雾港堆场"：程序化地面、围墙、仓库、灯柱、树、护栏与货箱。
## 全部几何由基本体组合；不加载任何外部模型/贴图。返回灯光数据供雾合成使用。

const BOUNDS := 26.0

var lamps := PackedVector4Array()   # xyz = 灯头世界坐标, w = 距离衰减
var lamp_count := 0

var _mat_concrete: ShaderMaterial
var _mat_concrete_dark: ShaderMaterial
var _mat_teal: ShaderMaterial
var _mat_cream: ShaderMaterial
var _mat_rust: ShaderMaterial
var _mat_dark: ShaderMaterial
var _mat_glass: ShaderMaterial
var _mat_lamp: StandardMaterial3D
var _mat_beacon: StandardMaterial3D
var _mat_canopy: ShaderMaterial
var _mat_trunk: ShaderMaterial
var _props_shader: Shader
var _ground_mat: ShaderMaterial
var _shadow_shapes: Array = []


func build() -> Dictionary:
	_make_materials()
	_build_environment()
	_build_ground()
	_build_perimeter()
	_build_warehouses()
	_build_lamps()
	_build_trees()
	_build_barriers_and_crates()
	_build_backdrop()
	_bake_shadow_texture()
	return {"lamps": lamps, "lamp_count": lamp_count, "bounds": BOUNDS}


func _make_materials() -> void:
	# T-20261203-001（brief P0-1/P1-1）：暗调色板——中间调物体 + 少量亮件。
	# 混凝土 #5A6462 / 深混凝土 #4A5553 / 青 #2F7F78 / 米白 #DCE6E2 /
	# 橙 #C98A3F / 深件 #1E2726 / 树冠 #2F4A3C；材质内假光 NdotL（见 props.gdshader）。
	_props_shader = load("res://shaders/props.gdshader")
	_mat_concrete = _mat(Color(0.353, 0.392, 0.384), 0.9)
	_mat_concrete_dark = _mat(Color(0.290, 0.333, 0.325), 0.92)
	_mat_teal = _mat(Color(0.184, 0.498, 0.471), 0.7)
	_mat_cream = _mat(Color(0.863, 0.902, 0.886), 0.8)
	_mat_rust = _mat(Color(0.788, 0.541, 0.247), 0.85)
	_mat_dark = _mat(Color(0.118, 0.153, 0.149), 0.75)
	_mat_glass = _mat(Color(0.086, 0.137, 0.149), 0.25)
	_mat_canopy = _mat(Color(0.184, 0.290, 0.235), 0.9)
	_mat_trunk = _mat(Color(0.231, 0.188, 0.149), 0.95)
	_mat_lamp = _emissive(Color(0.91, 0.79, 0.66), 1.8)
	_mat_beacon = _emissive(Color(1.0, 0.55, 0.22), 2.2)


func _mat(color: Color, _rough: float, _metallic := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _props_shader
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("ambient", 0.70)
	m.set_shader_parameter("sun_gain", 0.30)
	m.set_shader_parameter("sun_dir", Vector3(-0.42, 0.42, 0.80).normalized())
	return m


func _add_contact_shadow(_parent: Node3D, pos: Vector3, size: Vector2,
		strength: float, _y_offset := 0.0) -> void:
	# 仅记录接触影形状；build() 末尾统一烘焙进地面 AO 贴图（0 额外 draw call）。
	_shadow_shapes.append([Vector2(pos.x, pos.z), size, strength])


func _bake_shadow_texture() -> void:
	# 90×90m 地面 → 512² R8 AO 贴图；乘算暗化，中心 1−u_strength（0.30–0.40）。
	const N := 512
	var img := Image.create(N, N, false, Image.FORMAT_R8)
	img.fill(Color(1, 1, 1, 1))
	for spec in _shadow_shapes:
		var center: Vector2 = spec[0]
		var size: Vector2 = spec[1]
		var strength: float = spec[2]
		var half := size * 0.5
		var x0 := int(maxf(0.0, floorf((center.x - half.x + 45.0) / 90.0 * (N - 1))))
		var x1 := int(minf(N - 1.0, ceilf((center.x + half.x + 45.0) / 90.0 * (N - 1))))
		var y0 := int(maxf(0.0, floorf((center.y - half.y + 45.0) / 90.0 * (N - 1))))
		var y1 := int(minf(N - 1.0, ceilf((center.y + half.y + 45.0) / 90.0 * (N - 1))))
		for py in range(y0, y1 + 1):
			var wz := float(py) / float(N - 1) * 90.0 - 45.0
			for px in range(x0, x1 + 1):
				var wx := float(px) / float(N - 1) * 90.0 - 45.0
				var q := Vector2((wx - center.x) / maxf(half.x, 0.001),
						(wz - center.y) / maxf(half.y, 0.001))
				var fall := 1.0 - smoothstep(0.55, 1.0, q.length())
				if fall <= 0.0:
					continue
				var factor := 1.0 - strength * fall
				var cur := img.get_pixel(px, py).r
				if factor < cur:
					img.set_pixel(px, py, Color(factor, 0, 0, 1))
	var tex := ImageTexture.create_from_image(img)
	_ground_mat.set_shader_parameter("u_shadow_tex", tex)


func _emissive(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.5
	return m


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# 本机 GL Compatibility 下直接光贡献≈0（见 docs/art-review/T-015 计划 §1），
	# 高调化主要靠环境光；0.70×1.15 对应地面 L* 38–45 的目标。
	env.ambient_light_color = Color(0.70, 0.74, 0.72)
	env.ambient_light_energy = 1.22
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.02
	env.glow_enabled = true
	env.glow_intensity = 0.18
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	# 远景空气透视：与体积雾同色系；薄板以上的远景仓库/吊机由它压低对比，
	# 避免低机位出现“雾顶以上一条暗带”（P0-2）。密度按 30–50m 距离校准。
	env.fog_light_color = Color(0.62, 0.68, 0.65)
	env.fog_light_energy = 0.75
	env.fog_density = 0.0045
	env.fog_sky_affect = 0.25
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "MorningSun"
	sun.rotation_degrees = Vector3(-38.0, 208.0, 0.0)
	sun.light_color = Color(1.0, 0.94, 0.86)
	sun.light_energy = 1.2
	sun.shadow_enabled = false
	add_child(sun)


func _build_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(90.0, 90.0)
	plane.subdivide_width = 1
	plane.subdivide_depth = 1
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = plane
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ground.gdshader")
	mi.material_override = mat
	_ground_mat = mat
	add_child(mi)


func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3,
		mat: Material, rot_y := 0.0) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = box
	mi.position = pos
	mi.rotation.y = rot_y
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, node_name: String, radius: float, height: float,
		pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 10
	cyl.rings = 1
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = cyl
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_sphere(parent: Node3D, node_name: String, radius: float, pos: Vector3,
		mat: Material, scale := Vector3.ONE) -> MeshInstance3D:
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	sph.radial_segments = 7
	sph.rings = 4
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = sph
	mi.position = pos
	mi.scale = scale
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _build_perimeter() -> void:
	var walls := Node3D.new()
	walls.name = "Perimeter"
	add_child(walls)
	var h := 2.1
	var t := 0.38
	# 南墙留 6m 大门。
	_add_box(walls, "WallS_W", Vector3(25.0, h, t), Vector3(-15.5, h * 0.5, 27.8), _mat_concrete)
	_add_box(walls, "WallS_E", Vector3(25.0, h, t), Vector3(15.5, h * 0.5, 27.8), _mat_concrete)
	_add_box(walls, "WallN", Vector3(56.0, h, t), Vector3(0.0, h * 0.5, -27.8), _mat_concrete)
	_add_box(walls, "WallW", Vector3(t, h, 56.0), Vector3(-27.8, h * 0.5, 0.0), _mat_concrete)
	_add_box(walls, "WallE", Vector3(t, h, 56.0), Vector3(27.8, h * 0.5, 0.0), _mat_concrete)
	# 压顶带，暖色呼应灯。
	for spec in [
		[Vector3(25.0, 0.16, 0.5), Vector3(-15.5, h, 27.8)],
		[Vector3(25.0, 0.16, 0.5), Vector3(15.5, h, 27.8)],
		[Vector3(56.0, 0.16, 0.5), Vector3(0.0, h, -27.8)],
		[Vector3(0.5, 0.16, 56.0), Vector3(-27.8, h, 0.0)],
		[Vector3(0.5, 0.16, 56.0), Vector3(27.8, h, 0.0)],
	]:
		_add_box(walls, "WallCap", spec[0], spec[1], _mat_concrete_dark)
	# 大门门柱 + 青色灯带。
	_add_box(walls, "GatePostL", Vector3(0.55, 3.4, 0.55), Vector3(-3.2, 1.7, 27.8), _mat_concrete_dark)
	_add_box(walls, "GatePostR", Vector3(0.55, 3.4, 0.55), Vector3(3.2, 1.7, 27.8), _mat_concrete_dark)
	_add_box(walls, "GateGlowL", Vector3(0.12, 1.5, 0.12), Vector3(-3.2, 2.1, 27.5), _mat_beacon)
	_add_box(walls, "GateGlowR", Vector3(0.12, 1.5, 0.12), Vector3(3.2, 2.1, 27.5), _mat_beacon)
	# 墙角柱。
	for p in [Vector3(-27.8, 1.3, -27.8), Vector3(27.8, 1.3, -27.8),
			Vector3(-27.8, 1.3, 27.8), Vector3(27.8, 1.3, 27.8)]:
		_add_box(walls, "Corner", Vector3(0.7, 2.6, 0.7), p, _mat_concrete_dark)


func _build_warehouses() -> void:
	var group := Node3D.new()
	group.name = "Warehouses"
	add_child(group)
	# 西仓库。
	_add_box(group, "WestBody", Vector3(7.0, 4.6, 18.0), Vector3(-23.0, 2.3, -1.0), _mat_concrete_dark)
	_add_box(group, "WestRoof", Vector3(7.8, 0.35, 18.8), Vector3(-23.0, 4.75, -1.0), _mat_teal)
	_add_box(group, "WestBand", Vector3(7.15, 0.45, 18.15), Vector3(-23.0, 4.2, -1.0), _mat_teal)
	for z in [-5.5, 3.5]:
		_add_box(group, "WestDoor", Vector3(0.16, 3.4, 3.4), Vector3(-19.42, 1.7, z), _mat_dark)
	# 北仓库。
	_add_box(group, "NorthBody", Vector3(18.0, 4.3, 7.0), Vector3(4.0, 2.15, -23.0), _mat_concrete_dark)
	_add_box(group, "NorthRoof", Vector3(18.8, 0.35, 7.8), Vector3(4.0, 4.45, -23.0), _mat_teal)
	_add_box(group, "NorthBand", Vector3(18.15, 0.4, 7.15), Vector3(4.0, 3.9, -23.0), _mat_teal)
	_add_box(group, "NorthDoor", Vector3(5.5, 3.2, 0.16), Vector3(3.0, 1.6, -19.42), _mat_dark)
	# 屋顶通风。
	for x in [-2.0, 4.0, 10.0]:
		_add_cyl(group, "Vent", 0.32, 0.9, Vector3(x, 5.0, -23.0), _mat_dark)
	# 深色窗带：给大面积混凝土墙一个暗值锚点（brief P1-1）。
	_add_box(group, "WestWindowBand", Vector3(0.10, 0.55, 12.0), Vector3(-19.43, 3.30, -1.0), _mat_glass)
	_add_box(group, "NorthWindowBand", Vector3(12.0, 0.50, 0.10), Vector3(4.0, 3.05, -19.43), _mat_glass)
	# 仓库落地接触影（长边软带，替代实时阴影）。
	_add_contact_shadow(group, Vector3(-18.55, 0.0, -1.0), Vector2(1.8, 18.4), 0.40, 0.011)
	_add_contact_shadow(group, Vector3(4.0, 0.0, -18.55), Vector2(18.4, 1.8), 0.40, 0.012)
	# 仓库门灯。
	_add_box(group, "WestLamp", Vector3(0.25, 0.25, 0.25), Vector3(-19.2, 3.6, 0.0), _mat_lamp)
	_add_box(group, "NorthLamp", Vector3(0.25, 0.25, 0.25), Vector3(3.0, 3.4, -19.2), _mat_lamp)


func _build_lamps() -> void:
	var group := Node3D.new()
	group.name = "Lamps"
	add_child(group)
	var positions: Array[Vector3] = [
		Vector3(-15.0, 0.0, -7.0),
		Vector3(13.0, 0.0, -7.0),
		Vector3(-15.0, 0.0, 13.0),
		Vector3(13.0, 0.0, 13.0),
	]
	for i in positions.size():
		var base := positions[i]
		_add_cyl(group, "Mast%d" % i, 0.11, 6.2, base + Vector3(0.0, 3.1, 0.0), _mat_dark)
		_add_box(group, "Arm%d" % i, Vector3(1.1, 0.12, 0.12), base + Vector3(0.35, 6.2, 0.0), _mat_dark)
		_add_box(group, "Head%d" % i, Vector3(0.8, 0.18, 0.42), base + Vector3(0.75, 6.05, 0.0), _mat_lamp)
		var light := OmniLight3D.new()
		light.name = "LampLight%d" % i
		light.position = base + Vector3(0.7, 5.9, 0.0)
		# 去强暖黄：灯色 #E8C9A8；场景光 1.35→0.35（本机直接光≈0，主要影响编辑/其它驱动）。
		light.light_color = Color(0.79, 0.58, 0.40)
		light.light_energy = 0.35
		light.omni_range = 15.0
		light.shadow_enabled = false
		group.add_child(light)
		lamps.append(Vector4(light.position.x, light.position.y, light.position.z, 0.030))
	lamp_count = lamps.size()


func _build_trees() -> void:
	var group := Node3D.new()
	group.name = "Trees"
	add_child(group)
	var spots: Array[Vector3] = [
		Vector3(23.5, 0.0, -16.0), Vector3(23.5, 0.0, -8.0), Vector3(23.5, 0.0, 0.0),
		Vector3(23.5, 0.0, 8.0), Vector3(23.5, 0.0, 16.0),
		Vector3(-12.0, 0.0, 21.5), Vector3(-1.0, 0.0, 21.5), Vector3(10.0, 0.0, 21.5),
		# 北侧草带树列（3/4 取景里与白护栏形成暗/亮/中间调三层）。
		Vector3(-16.0, 0.0, -17.2), Vector3(-6.0, 0.0, -17.4),
		Vector3(4.0, 0.0, -17.2), Vector3(14.0, 0.0, -17.4),
	]
	for i in spots.size():
		var p := spots[i]
		var scale := 0.9 + 0.15 * float(i % 3)
		_add_box(group, "Planter%d" % i, Vector3(1.7, 0.35, 1.7), p + Vector3(0.0, 0.175, 0.0), _mat_concrete_dark)
		_add_cyl(group, "Trunk%d" % i, 0.13, 1.5 * scale, p + Vector3(0.0, 0.75 * scale + 0.3, 0.0), _mat_trunk)
		_add_sphere(group, "CanopyA%d" % i, 1.15 * scale, p + Vector3(0.0, 2.2 * scale + 0.3, 0.0),
				_mat_canopy, Vector3(1.0, 1.15, 1.0))
		_add_sphere(group, "CanopyB%d" % i, 0.78 * scale, p + Vector3(0.42, 1.75 * scale + 0.3, 0.18),
				_mat_canopy, Vector3(1.0, 0.9, 1.0))
		_add_contact_shadow(group, p, Vector2(2.4, 2.4) * scale, 0.40, 0.013 + 0.001 * float(i % 4))


func _build_backdrop() -> void:
	# 围墙外的远景剪影：货柜堆场/吊机，只做轮廓，不参与玩法。
	var group := Node3D.new()
	group.name = "Backdrop"
	add_child(group)
	var far_mat := _mat(Color(0.220, 0.260, 0.250), 0.95)
	var far_mat2 := _mat(Color(0.270, 0.310, 0.300), 0.95)
	var stacks := [
		[Vector3(9.0, 5.0, 6.0), Vector3(-40.0, 2.5, -34.0), far_mat],
		[Vector3(7.0, 7.2, 5.0), Vector3(-30.0, 3.6, -37.0), far_mat2],
		[Vector3(12.0, 4.4, 5.0), Vector3(-14.0, 2.2, -39.0), far_mat],
		[Vector3(8.0, 6.0, 5.0), Vector3(2.0, 3.0, -42.0), far_mat2],
		[Vector3(10.0, 5.2, 5.0), Vector3(18.0, 2.6, -38.0), far_mat],
		[Vector3(7.0, 8.0, 5.0), Vector3(34.0, 4.0, -36.0), far_mat2],
		[Vector3(6.0, 4.0, 18.0), Vector3(41.0, 2.0, -8.0), far_mat],
		[Vector3(6.0, 5.0, 14.0), Vector3(-43.0, 2.5, 8.0), far_mat2],
	]
	for i in stacks.size():
		_add_box(group, "Stack%d" % i, stacks[i][0], stacks[i][1], stacks[i][2])
	# 吊机剪影：立柱 + 横臂。
	_add_box(group, "CraneMast", Vector3(1.2, 16.0, 1.2), Vector3(-47.0, 8.0, -18.0), far_mat)
	_add_box(group, "CraneArm", Vector3(1.0, 1.0, 14.0), Vector3(-47.0, 15.0, -12.0), far_mat2)
	_add_box(group, "CraneArm2", Vector3(1.0, 1.0, 8.0), Vector3(-47.0, 15.0, -24.0), far_mat2)


func _build_barriers_and_crates() -> void:
	var group := Node3D.new()
	group.name = "Props"
	add_child(group)
	# 北侧白/青护栏：沿 x 递增方向轻斜 6.8°，形成斜线构图（通用道路构件，非参考场景复刻）。
	var barrier_rot := -atan(0.12)
	for i in 7:
		var x := -15.0 + 5.0 * float(i)
		var z := -9.6 + 0.12 * (x + 15.0)
		_add_box(group, "Barrier%d" % i, Vector3(3.4, 0.52, 0.34), Vector3(x, 0.26, z),
				_mat_cream, barrier_rot)
		_add_box(group, "BarrierTop%d" % i, Vector3(3.4, 0.12, 0.40), Vector3(x, 0.55, z),
				_mat_teal, barrier_rot)
	# 货箱：不同尺寸与色块；基底箱配接触影（堆叠箱不再重复加影）。
	var crates := [
		[Vector3(2.4, 1.6, 2.4), Vector3(-13.0, 0.8, 14.0), _mat_teal],
		[Vector3(1.8, 1.2, 1.8), Vector3(-10.8, 0.6, 15.4), _mat_cream],
		[Vector3(1.4, 1.0, 1.4), Vector3(-12.6, 0.5, 16.8), _mat_rust],
		[Vector3(2.0, 1.3, 2.0), Vector3(17.5, 0.65, 17.5), _mat_cream],
		[Vector3(1.5, 1.1, 1.5), Vector3(19.6, 0.55, 16.2), _mat_teal],
		[Vector3(1.2, 0.9, 1.2), Vector3(-13.2, 2.0, 14.0), _mat_rust],
		# 开阔区 hero 箱堆（3/4 与俯视都能看到青/橙/白三层）。
		[Vector3(2.0, 1.3, 2.0), Vector3(10.5, 0.65, -3.0), _mat_teal],
		[Vector3(1.4, 1.0, 1.4), Vector3(10.3, 0.5, -4.3), _mat_rust],
		[Vector3(1.3, 0.9, 1.3), Vector3(10.6, 1.75, -3.1), _mat_cream],
	]
	for i in crates.size():
		var size: Vector3 = crates[i][0]
		var cpos: Vector3 = crates[i][1]
		_add_box(group, "Crate%d" % i, size, cpos, crates[i][2], 0.2 * float(i))
		if cpos.y <= 1.0:
			_add_contact_shadow(group, Vector3(cpos.x, 0.0, cpos.z),
					Vector2(size.x * 1.20, size.z * 1.20), 0.40, 0.014 + 0.001 * float(i % 4))
	# 场内小地标：橙色系缆桩。
	for i in 4:
		var p := Vector3(-8.0 + 5.3 * float(i), 0.3, 8.0)
		_add_cyl(group, "Bollard%d" % i, 0.16, 0.6, p, _mat_rust)
