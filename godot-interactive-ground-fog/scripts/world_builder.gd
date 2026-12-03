extends Node3D
## 原创低模"雾港堆场"（M 档场景/遮挡版，T-20261203-004）：
## 程序化地面、围墙、仓库、服务道路/大门引道、货架、集装箱、树列、围栏、
## 灯柱/火盆、守卫办公室与散件杂物。全部几何由基本体组合；不加载外部模型/贴图。
## 同材质/同基本体的静态件合并进 MultiMesh（每批 1 draw call），接触影烘焙进地面 AO。
## 返回灯光数据供雾合成使用。

const BOUNDS := 26.0

var lamps := PackedVector4Array()   # xyz = 灯头世界坐标, w = 距离衰减（只含原有 4 根高杆灯）
var lamp_count := 0

var _mats: Dictionary = {}
var _props_shader: Shader
var _ground_mat: ShaderMaterial
var _shadow_shapes: Array = []      # [Vector2(center), Vector2(size), strength, angle]
var _batches: Dictionary = {}       # "box:concrete" -> Array[Transform3D]
var _stats: Dictionary = {}
var _unit_meshes: Dictionary = {}


func build() -> Dictionary:
	_make_materials()
	_build_environment()
	_build_ground()
	_build_perimeter()
	_build_warehouses()
	_build_warehouse_details()
	_build_lamps()
	_build_trees()
	_build_fences()
	_build_racks()
	_build_containers()
	_build_barriers_and_crates()
	_build_office()
	_build_debris()
	_build_backdrop()
	_commit_batches()
	_bake_shadow_texture()
	return {"lamps": lamps, "lamp_count": lamp_count, "bounds": BOUNDS,
			"stats": _stats.duplicate()}


func get_stats() -> Dictionary:
	return _stats.duplicate()


func _make_materials() -> void:
	# T-20261203-001 调色板（brief P0-1/P1-1）：暗地 + 中间调物体 + 少量亮件。
	# 混凝土 #5A6462 / 深混凝土 #4A5553 / 青 #2F7F78 / 米白 #DCE6E2 /
	# 橙 #C98A3F / 深件 #1E2726 / 树冠 #2F4A3C；材质内假光 NdotL（props.gdshader）。
	# M 档只做材质分区与场景资产，不改雾/相机/玩法。
	_props_shader = load("res://shaders/props.gdshader")
	_mats["concrete"] = _mat(Color(0.353, 0.392, 0.384), 0.9)
	_mats["concrete_dark"] = _mat(Color(0.290, 0.333, 0.325), 0.92)
	_mats["teal"] = _mat(Color(0.184, 0.498, 0.471), 0.7)
	_mats["cream"] = _mat(Color(0.863, 0.902, 0.886), 0.8)
	_mats["rust"] = _mat(Color(0.788, 0.541, 0.247), 0.85)
	_mats["dark"] = _mat(Color(0.118, 0.153, 0.149), 0.75)
	_mats["glass"] = _mat(Color(0.086, 0.137, 0.149), 0.25)
	_mats["canopy"] = _mat(Color(0.169, 0.275, 0.220), 0.9)
	_mats["canopy_light"] = _mat(Color(0.298, 0.443, 0.337), 0.9)
	_mats["trunk"] = _mat(Color(0.231, 0.188, 0.149), 0.95)
	_mats["far"] = _mat(Color(0.220, 0.260, 0.250), 0.95)
	_mats["far2"] = _mat(Color(0.270, 0.310, 0.300), 0.95)
	_mats["lamp"] = _emissive(Color(0.91, 0.79, 0.66), 1.8)
	_mats["beacon"] = _emissive(Color(1.0, 0.55, 0.22), 2.2)
	_mats["coal"] = _emissive(Color(1.0, 0.52, 0.18), 2.4)

	_unit_meshes["box"] = BoxMesh.new()
	_unit_meshes["box"].size = Vector3.ONE
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 1.0
	cyl.radial_segments = 10
	cyl.rings = 1
	_unit_meshes["cyl"] = cyl
	var cone := CylinderMesh.new()
	cone.top_radius = 0.02
	cone.bottom_radius = 0.5
	cone.height = 1.0
	cone.radial_segments = 8
	cone.rings = 1
	_unit_meshes["cone"] = cone
	var sph := SphereMesh.new()
	sph.radius = 0.5
	sph.height = 1.0
	sph.radial_segments = 7
	sph.rings = 4
	_unit_meshes["sphere"] = sph

	_stats["trees"] = 0
	_stats["containers"] = 0
	_stats["rack_bays"] = 0
	_stats["fence_posts"] = 0
	_stats["lamp_masts"] = 0
	_stats["crates"] = 0
	_stats["debris"] = 0
	_stats["barrier_segments"] = 0
	_stats["warehouses"] = 2
	_stats["perimeter_walls"] = 5
	_stats["office"] = 1
	_stats["shadow_shapes"] = 0


func _mat(color: Color, _rough: float, _metallic := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _props_shader
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("ambient", 0.70)
	m.set_shader_parameter("sun_gain", 0.30)
	m.set_shader_parameter("sun_dir", Vector3(-0.42, 0.42, 0.80).normalized())
	return m


func _emissive(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.5
	return m


# ---------- 合批工具：同材质/同基本体 → 1 个 MultiMesh ----------

func _push_vec(key: String, xform: Transform3D) -> void:
	if not _batches.has(key):
		_batches[key] = []
	_batches[key].append(xform)


func _add_box(key: String, size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> void:
	var basis := Basis.from_euler(rot) * Basis.from_scale(size)
	_push_vec("box:" + key, Transform3D(basis, pos))


func _add_cyl(key: String, radius: float, height: float, pos: Vector3, rot := Vector3.ZERO) -> void:
	var basis := Basis.from_euler(rot) * Basis.from_scale(Vector3(radius * 2.0, height, radius * 2.0))
	_push_vec("cyl:" + key, Transform3D(basis, pos))


func _add_cone(key: String, radius: float, height: float, pos: Vector3) -> void:
	var basis := Basis.from_scale(Vector3(radius * 2.0, height, radius * 2.0))
	_push_vec("cone:" + key, Transform3D(basis, pos))


func _add_sphere(key: String, radius: float, pos: Vector3, scl := Vector3.ONE) -> void:
	var basis := Basis.from_scale(Vector3(radius * 2.0, radius * 2.0, radius * 2.0) * scl)
	_push_vec("sphere:" + key, Transform3D(basis, pos))


func _commit_batches() -> void:
	var root := Node3D.new()
	root.name = "StaticBatches"
	add_child(root)
	var batches := 0
	var instances := 0
	for key in _batches.keys():
		var parts: PackedStringArray = String(key).split(":")
		var mesh: Mesh = _unit_meshes[parts[0]]
		var mat: Material = _mats[parts[1]]
		var xforms: Array = _batches[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = xforms.size()
		var bounds := AABB()
		for i in xforms.size():
			var xf: Transform3D = xforms[i]
			mm.set_instance_transform(i, xf)
			var box: AABB = xf * mesh.get_aabb()
			bounds = box if i == 0 else bounds.merge(box)
		mm.custom_aabb = bounds
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Batch_%s_%s" % [parts[0], parts[1]]
		mmi.multimesh = mm
		mmi.material_override = mat
		root.add_child(mmi)
		batches += 1
		instances += xforms.size()
	_stats["multimesh_batches"] = batches
	_stats["multimesh_instances"] = instances
	var occluders: int = int(_stats["trees"]) + int(_stats["containers"]) \
			+ int(_stats["rack_bays"]) + int(_stats["lamp_masts"]) \
			+ int(_stats["warehouses"]) + int(_stats["perimeter_walls"]) \
			+ int(_stats["office"]) + int(_stats["barrier_segments"]) + 2
	_stats["occluders_total"] = occluders


func _add_contact_shadow(center: Vector3, size: Vector2, strength: float, angle := 0.0) -> void:
	# 仅记录接触影形状；build() 末尾统一烘焙进地面 AO 贴图（0 额外 draw call）。
	_shadow_shapes.append([Vector2(center.x, center.z), size, strength, angle])


func _bake_shadow_texture() -> void:
	# 90×90m 地面 → 512² R8 AO 贴图；乘算暗化，中心 1−u_strength（0.30–0.45）。
	const N := 512
	var img := Image.create(N, N, false, Image.FORMAT_R8)
	img.fill(Color(1, 1, 1, 1))
	for spec in _shadow_shapes:
		var center: Vector2 = spec[0]
		var size: Vector2 = spec[1]
		var strength: float = spec[2]
		var angle: float = spec[3]
		var half := size * 0.5
		var ca := cos(angle)
		var sa := sin(angle)
		var ext := Vector2(absf(ca) * half.x + absf(sa) * half.y,
				absf(sa) * half.x + absf(ca) * half.y)
		var x0 := int(maxf(0.0, floorf((center.x - ext.x + 45.0) / 90.0 * (N - 1))))
		var x1 := int(minf(N - 1.0, ceilf((center.x + ext.x + 45.0) / 90.0 * (N - 1))))
		var y0 := int(maxf(0.0, floorf((center.y - ext.y + 45.0) / 90.0 * (N - 1))))
		var y1 := int(minf(N - 1.0, ceilf((center.y + ext.y + 45.0) / 90.0 * (N - 1))))
		for py in range(y0, y1 + 1):
			var wz := float(py) / float(N - 1) * 90.0 - 45.0
			for px in range(x0, x1 + 1):
				var wx := float(px) / float(N - 1) * 90.0 - 45.0
				var lx := (wx - center.x) * ca + (wz - center.y) * sa
				var lz := -(wx - center.x) * sa + (wz - center.y) * ca
				var q := Vector2(lx / maxf(half.x, 0.001), lz / maxf(half.y, 0.001))
				var fall := 1.0 - smoothstep(0.55, 1.0, q.length())
				if fall <= 0.0:
					continue
				var factor := 1.0 - strength * fall
				var cur := img.get_pixel(px, py).r
				if factor < cur:
					img.set_pixel(px, py, Color(factor, 0, 0, 1))
	var tex := ImageTexture.create_from_image(img)
	_ground_mat.set_shader_parameter("u_shadow_tex", tex)
	_stats["shadow_shapes"] = _shadow_shapes.size()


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


# ---------- 场景 ----------

func _build_perimeter() -> void:
	var h := 2.1
	var t := 0.38
	_add_box("concrete", Vector3(25.0, h, t), Vector3(-15.5, h * 0.5, 27.8))
	_add_box("concrete", Vector3(25.0, h, t), Vector3(15.5, h * 0.5, 27.8))
	_add_box("concrete", Vector3(56.0, h, t), Vector3(0.0, h * 0.5, -27.8))
	_add_box("concrete", Vector3(t, h, 56.0), Vector3(-27.8, h * 0.5, 0.0))
	_add_box("concrete", Vector3(t, h, 56.0), Vector3(27.8, h * 0.5, 0.0))
	for spec in [
		[Vector3(25.0, 0.16, 0.5), Vector3(-15.5, h, 27.8)],
		[Vector3(25.0, 0.16, 0.5), Vector3(15.5, h, 27.8)],
		[Vector3(56.0, 0.16, 0.5), Vector3(0.0, h, -27.8)],
		[Vector3(0.5, 0.16, 56.0), Vector3(-27.8, h, 0.0)],
		[Vector3(0.5, 0.16, 56.0), Vector3(27.8, h, 0.0)],
	]:
		_add_box("concrete_dark", spec[0], spec[1])
	_add_box("concrete_dark", Vector3(0.55, 3.4, 0.55), Vector3(-3.2, 1.7, 27.8))
	_add_box("concrete_dark", Vector3(0.55, 3.4, 0.55), Vector3(3.2, 1.7, 27.8))
	_add_box("beacon", Vector3(0.12, 1.5, 0.12), Vector3(-3.2, 2.1, 27.5))
	_add_box("beacon", Vector3(0.12, 1.5, 0.12), Vector3(3.2, 2.1, 27.5))
	for p in [Vector3(-27.8, 1.3, -27.8), Vector3(27.8, 1.3, -27.8),
			Vector3(-27.8, 1.3, 27.8), Vector3(27.8, 1.3, 27.8)]:
		_add_box("concrete_dark", Vector3(0.7, 2.6, 0.7), p)


func _build_warehouses() -> void:
	_add_box("concrete_dark", Vector3(7.0, 4.6, 18.0), Vector3(-23.0, 2.3, -1.0))
	_add_box("teal", Vector3(7.8, 0.35, 18.8), Vector3(-23.0, 4.75, -1.0))
	_add_box("teal", Vector3(7.15, 0.45, 18.15), Vector3(-23.0, 4.2, -1.0))
	for z in [-5.5, 3.5]:
		_add_box("dark", Vector3(0.16, 3.4, 3.4), Vector3(-19.42, 1.7, z))
	_add_box("concrete_dark", Vector3(18.0, 4.3, 7.0), Vector3(4.0, 2.15, -23.0))
	_add_box("teal", Vector3(18.8, 0.35, 7.8), Vector3(4.0, 4.45, -23.0))
	_add_box("teal", Vector3(18.15, 0.4, 7.15), Vector3(4.0, 3.9, -23.0))
	_add_box("dark", Vector3(5.5, 3.2, 0.16), Vector3(3.0, 1.6, -19.42))
	for x in [-2.0, 4.0, 10.0]:
		_add_cyl("dark", 0.32, 0.9, Vector3(x, 5.0, -23.0))
	_add_box("glass", Vector3(0.10, 0.55, 12.0), Vector3(-19.43, 3.30, -1.0))
	_add_box("glass", Vector3(12.0, 0.50, 0.10), Vector3(4.0, 3.05, -19.43))
	_add_contact_shadow(Vector3(-18.55, 0.0, -1.0), Vector2(1.8, 18.4), 0.40)
	_add_contact_shadow(Vector3(4.0, 0.0, -18.55), Vector2(18.4, 1.8), 0.40)
	_add_box("lamp", Vector3(0.25, 0.25, 0.25), Vector3(-19.2, 3.6, 0.0))
	_add_box("lamp", Vector3(0.25, 0.25, 0.25), Vector3(3.0, 3.4, -19.2))


func _build_warehouse_details() -> void:
	# 西仓库：雨棚 + 门头招牌 + 落水管 + 墙面通风口、壁灯。
	for z in [-5.5, 3.5]:
		_add_box("teal", Vector3(2.1, 0.14, 4.0), Vector3(-18.55, 3.65, z))
		_add_box("dark", Vector3(0.12, 3.5, 0.12), Vector3(-17.62, 1.75, z - 1.75))
		_add_box("dark", Vector3(0.12, 3.5, 0.12), Vector3(-17.62, 1.75, z + 1.75))
		_add_box("dark", Vector3(0.10, 0.72, 2.3), Vector3(-19.34, 3.92, z))
		_add_box("teal", Vector3(0.06, 0.16, 1.7), Vector3(-19.28, 4.02, z))
		_add_box("lamp", Vector3(0.22, 0.16, 0.34), Vector3(-19.20, 3.34, z))
	for z in [-9.6, 7.6]:
		_add_cyl("dark", 0.07, 4.6, Vector3(-19.36, 2.3, z))
	for z in [-2.8, 0.8]:
		_add_box("dark", Vector3(0.18, 0.62, 0.95), Vector3(-19.42, 2.7, z))
	# 北仓库：南面雨棚 + 通风口 + 壁灯。
	_add_box("teal", Vector3(5.2, 0.14, 1.9), Vector3(3.0, 3.62, -18.5))
	_add_box("dark", Vector3(0.12, 3.5, 0.12), Vector3(0.7, 1.75, -17.75))
	_add_box("dark", Vector3(0.12, 3.5, 0.12), Vector3(5.3, 1.75, -17.75))
	for x in [-1.2, 7.2]:
		_add_box("dark", Vector3(0.9, 0.6, 0.18), Vector3(x, 2.65, -19.42))
	_add_box("lamp", Vector3(0.3, 0.18, 0.22), Vector3(3.0, 3.3, -19.3))
	# 仓库外侧堆放的托盘/木箱（给墙体一个前景层）。
	for i in 3:
		_add_box("rust", Vector3(1.2, 0.14, 1.0), Vector3(-18.2, 0.07 + 0.15 * float(i), 6.9))
	_add_box("cream", Vector3(1.0, 0.9, 0.9), Vector3(-18.4, 0.45, 8.1), Vector3(0, 0.12, 0))
	_add_contact_shadow(Vector3(-18.2, 0.0, 7.2), Vector2(1.6, 1.6), 0.34)


func _build_lamps() -> void:
	# 原有 4 根高杆灯（参与雾内灯光；保持原参数与位置）。
	var positions: Array[Vector3] = [
		Vector3(-15.0, 0.0, -7.0),
		Vector3(13.0, 0.0, -7.0),
		Vector3(-15.0, 0.0, 13.0),
		Vector3(13.0, 0.0, 13.0),
	]
	for i in positions.size():
		var base := positions[i]
		_add_cyl("dark", 0.11, 6.2, base + Vector3(0.0, 3.1, 0.0))
		_add_box("dark", Vector3(1.1, 0.12, 0.12), base + Vector3(0.35, 6.2, 0.0))
		_add_box("lamp", Vector3(0.8, 0.18, 0.42), base + Vector3(0.75, 6.05, 0.0))
		var light := OmniLight3D.new()
		light.name = "LampLight%d" % i
		light.position = base + Vector3(0.7, 5.9, 0.0)
		light.light_color = Color(0.79, 0.58, 0.40)
		light.light_energy = 0.35
		light.omni_range = 15.0
		light.shadow_enabled = false
		add_child(light)
		lamps.append(Vector4(light.position.x, light.position.y, light.position.z, 0.030))
	_stats["lamp_masts"] = 4
	# 新增 4 根短灯（不参与雾内灯光，只做场景参照/前景/中场垂直锚点）。
	for base in [Vector3(17.0, 0.0, 16.9), Vector3(-17.2, 0.0, 14.4),
			Vector3(8.6, 0.0, -1.6), Vector3(-8.8, 0.0, -3.2)]:
		_add_cyl("dark", 0.09, 4.2, base + Vector3(0.0, 2.1, 0.0))
		_add_box("dark", Vector3(0.9, 0.10, 0.10), base + Vector3(0.3, 4.2, 0.0))
		_add_box("lamp", Vector3(0.6, 0.14, 0.34), base + Vector3(0.62, 4.08, 0.0))
		_add_contact_shadow(base, Vector2(0.9, 0.9), 0.30)
		_stats["lamp_masts"] = int(_stats["lamp_masts"]) + 1
	lamp_count = lamps.size()


func _tree(p: Vector3, s: float) -> void:
	# 花池 + 树干 + 双球树冠：冠幅 3.2–3.7m（25% 缩略图可辨），双色差让树在暗地上可读。
	_add_box("concrete_dark", Vector3(1.7, 0.35, 1.7), p + Vector3(0.0, 0.175, 0.0))
	_add_cyl("trunk", 0.14, 1.7 * s, p + Vector3(0.0, 0.85 * s + 0.3, 0.0))
	_add_sphere("canopy", 1.55 * s, p + Vector3(0.0, 2.75 * s + 0.3, 0.0), Vector3(1.0, 1.08, 1.0))
	_add_sphere("canopy_light", 1.0 * s, p + Vector3(0.62, 2.15 * s + 0.3, 0.24), Vector3(1.0, 0.9, 1.0))
	_add_contact_shadow(p, Vector2(3.0, 3.0) * s, 0.43)
	_stats["trees"] = int(_stats["trees"]) + 1


func _bush(p: Vector3, s: float) -> void:
	_add_sphere("canopy", 1.1 * s, p + Vector3(0.0, 0.55 * s, 0.0), Vector3(1.25, 0.62, 1.25))
	_add_sphere("canopy_light", 0.72 * s, p + Vector3(0.5, 0.45 * s, 0.3), Vector3(1.1, 0.6, 1.1))
	_add_contact_shadow(p, Vector2(2.2, 2.2) * s, 0.36)
	_stats["trees"] = int(_stats["trees"]) + 1


func _build_trees() -> void:
	var spots: Array[Vector3] = [
		# 东侧场内树列（种在花池里；避开机器人 x=16 纵向路线，冠幅留在俯视画面内）
		Vector3(17.9, 0.0, -5.0), Vector3(17.9, 0.0, -1.0), Vector3(17.9, 0.0, 3.0),
		Vector3(17.9, 0.0, 7.0), Vector3(17.9, 0.0, 11.0),
		# 场内绿化岛（停车区一侧，避开机器人路线；冠幅在 2.3m 以上）
		Vector3(10.2, 0.0, 7.8),
		# 原东墙外树列
		Vector3(23.5, 0.0, -16.0), Vector3(23.5, 0.0, -8.0), Vector3(23.5, 0.0, 0.0),
		Vector3(23.5, 0.0, 8.0), Vector3(23.5, 0.0, 16.0),
		# 南缘
		Vector3(-12.0, 0.0, 21.5), Vector3(-1.0, 0.0, 21.5), Vector3(10.0, 0.0, 21.5),
		# 北侧草带双排树列（3/4 取景的暗色背景 + 雾的遮挡物）
		Vector3(-21.0, 0.0, -17.2), Vector3(-16.0, 0.0, -17.2), Vector3(-6.0, 0.0, -17.4),
		Vector3(4.0, 0.0, -17.2), Vector3(14.0, 0.0, -17.4), Vector3(19.0, 0.0, -17.2),
		Vector3(-20.0, 0.0, -15.2), Vector3(-12.0, 0.0, -15.4), Vector3(-4.0, 0.0, -15.2),
		Vector3(4.0, 0.0, -15.4), Vector3(12.0, 0.0, -15.2), Vector3(20.0, 0.0, -15.4),
	]
	for i in spots.size():
		var s := 0.9 + 0.12 * float(i % 3)
		_tree(spots[i], s)
	# 机器人路线 P3 x=16 纵向；东侧树列花池外缘 17.05，净距 1.05m（树冠在 2.3m 以上，不挡车）。
	# 西南草地只留一丛低矮灌木，避免近景出现大块暗色剪影。
	_bush(Vector3(21.5, 0.0, 19.8), 1.0)


func _fence_line_x(x0: float, x1: float, z: float) -> void:
	var length := x1 - x0
	var mid := (x0 + x1) * 0.5
	_add_box("teal", Vector3(length, 0.08, 0.06), Vector3(mid, 1.62, z))
	_add_box("cream", Vector3(length, 0.07, 0.05), Vector3(mid, 0.95, z))
	var n := int(round(length / 2.5))
	for i in n + 1:
		var x := x0 + length * float(i) / float(maxi(n, 1))
		_add_box("cream", Vector3(0.09, 1.7, 0.09), Vector3(x, 0.85, z))
		_stats["fence_posts"] = int(_stats["fence_posts"]) + 1


func _build_fences() -> void:
	# 南缘围栏（大门两侧留口）；白柱 + 青色上横杆，呼应场内白/青挡板。
	_fence_line_x(-20.0, -4.6, 18.9)
	_fence_line_x(4.6, 20.0, 18.9)
	_add_contact_shadow(Vector3(-12.3, 0.0, 18.9), Vector2(15.0, 0.9), 0.26)
	_add_contact_shadow(Vector3(12.3, 0.0, 18.9), Vector2(15.0, 0.9), 0.26)


func _rack_bay(cx: float, cz: float) -> void:
	var hx := 0.52
	var hz := 2.2
	for dx in [-hx, hx]:
		for dz in [-hz, 0.0, hz]:
			_add_box("dark", Vector3(0.10, 2.9, 0.10), Vector3(cx + dx, 1.45, cz + dz))
	for dy in [1.22, 2.42]:
		_add_box("teal", Vector3(0.10, 0.12, hz * 2.0), Vector3(cx - hx, dy, cz))
		_add_box("teal", Vector3(0.10, 0.12, hz * 2.0), Vector3(cx + hx, dy, cz))
	# 货位：托盘 + 箱；只放 3 个位置，避免读成噪点。
	_add_box("rust", Vector3(1.0, 0.12, 1.2), Vector3(cx, 1.34, cz - 1.3))
	_add_box("teal", Vector3(0.9, 0.72, 1.0), Vector3(cx, 1.78, cz - 1.3), Vector3(0, 0.06, 0))
	_add_box("cream", Vector3(0.95, 0.62, 1.05), Vector3(cx, 2.79, cz + 0.9), Vector3(0, -0.05, 0))
	_add_box("rust", Vector3(0.8, 0.5, 0.9), Vector3(cx, 2.73, cz - 0.9), Vector3(0, 0.1, 0))
	_add_contact_shadow(Vector3(cx, 0.0, cz), Vector2(1.6, 5.0), 0.44)
	_stats["rack_bays"] = int(_stats["rack_bays"]) + 1


func _build_racks() -> void:
	# 西侧装卸带（服务道路 x −20…−16.1）旁的托盘货架，给西边缘一个 2.9m 高的暗色遮挡层。
	_rack_bay(-18.35, -9.0)
	_rack_bay(-18.35, 0.6)
	_rack_bay(-18.35, 8.2)


func _container(pos: Vector3, mat: String, rot_y: float, size := Vector3(6.1, 2.6, 2.45)) -> void:
	var basis_y := Basis(Vector3.UP, rot_y)
	_add_box(mat, size, pos, Vector3(0.0, rot_y, 0.0))
	_add_box("dark", Vector3(size.x + 0.10, 0.12, size.z + 0.10),
			pos + basis_y * Vector3(0.0, size.y * 0.5 + 0.06, 0.0), Vector3(0.0, rot_y, 0.0))
	# 门缝/角柱（朝场内的长边两条竖带）
	for dx in [-size.x * 0.28, size.x * 0.28]:
		_add_box("dark", Vector3(0.08, size.y - 0.1, 0.06),
				pos + basis_y * Vector3(dx, 0.0, size.z * 0.5 + 0.02), Vector3(0.0, rot_y, 0.0))
	_add_contact_shadow(Vector3(pos.x, 0.0, pos.z), Vector2(size.x * 1.06, size.z * 1.3), 0.44, rot_y)
	_stats["containers"] = int(_stats["containers"]) + 1


func _build_containers() -> void:
	# 北缘集装箱堆场（在挡板线后、草带前）：青/橙/白 + 一组两层，最高 5.2m 穿出雾层。
	_container(Vector3(-3.9, 1.3, -10.9), "teal", 0.0)
	_container(Vector3(2.8, 1.3, -10.9), "cream", 0.035)
	_container(Vector3(2.75, 3.95, -10.92), "teal", -0.025)
	_container(Vector3(9.5, 1.3, -10.9), "rust", 0.0)


func _build_barriers_and_crates() -> void:
	# 北侧白/青挡板：沿 x 递增方向轻斜（约 5.7°），与集装箱平行错开；避开机器人 P1（z=-6.5）。
	var barrier_rot := -atan(0.10)
	for i in 5:
		var x := -14.0 + 6.0 * float(i)
		var z := -9.8 + 0.10 * (x + 15.0)
		_add_box("cream", Vector3(3.4, 0.52, 0.34), Vector3(x, 0.26, z), Vector3(0, barrier_rot, 0))
		_add_box("teal", Vector3(3.4, 0.12, 0.40), Vector3(x, 0.55, z), Vector3(0, barrier_rot, 0))
		_add_contact_shadow(Vector3(x, 0.0, z), Vector2(3.6, 0.9), 0.30, barrier_rot)
		_stats["barrier_segments"] = int(_stats["barrier_segments"]) + 1
	# 货箱：不同尺寸与色块；基底箱配接触影（堆叠箱不再重复加影）。
	var crates := [
		[Vector3(2.4, 1.6, 2.4), Vector3(-13.0, 0.8, 14.0), "teal", 0.0],
		[Vector3(1.8, 1.2, 1.8), Vector3(-10.8, 0.6, 15.4), "cream", 0.2],
		[Vector3(1.4, 1.0, 1.4), Vector3(-12.6, 0.5, 16.8), "rust", 0.4],
		[Vector3(2.0, 1.3, 2.0), Vector3(17.5, 0.65, 17.5), "cream", 0.15],
		[Vector3(1.5, 1.1, 1.5), Vector3(19.6, 0.55, 16.2), "teal", 0.6],
		[Vector3(1.2, 0.9, 1.2), Vector3(-13.2, 2.0, 14.0), "rust", 0.8],
		[Vector3(2.0, 1.3, 2.0), Vector3(10.5, 0.65, -3.0), "teal", 0.3],
		[Vector3(1.4, 1.0, 1.4), Vector3(10.3, 0.5, -4.3), "rust", 0.5],
		[Vector3(1.3, 0.9, 1.3), Vector3(10.6, 1.75, -3.1), "cream", 0.1],
		[Vector3(1.1, 0.85, 1.1), Vector3(-17.4, 0.425, -1.9), "cream", 0.25],
		[Vector3(0.9, 0.7, 0.9), Vector3(-16.8, 0.35, -0.9), "teal", 0.7],
	]
	for i in crates.size():
		var size: Vector3 = crates[i][0]
		var cpos: Vector3 = crates[i][1]
		var rot: float = crates[i][3]
		_add_box(crates[i][2], size, cpos, Vector3(0, rot, 0))
		if cpos.y <= 1.0:
			_add_contact_shadow(Vector3(cpos.x, 0.0, cpos.z),
					Vector2(size.x * 1.20, size.z * 1.20), 0.40)
		_stats["crates"] = int(_stats["crates"]) + 1
	# 场内小地标：橙色系缆桩。
	for i in 4:
		var p := Vector3(-8.0 + 5.3 * float(i), 0.3, 8.0)
		_add_cyl("rust", 0.16, 0.6, p)


func _build_office() -> void:
	# 东南角守卫/调度办公室（米白集装箱 + 青顶），给南缘一个 2.6m 高的亮/暗参照。
	var p := Vector3(14.0, 0.0, 17.2)
	_add_box("cream", Vector3(3.0, 2.5, 2.5), p + Vector3(0, 1.25, 0), Vector3(0, -0.05, 0))
	_add_box("teal", Vector3(3.16, 0.12, 2.66), p + Vector3(0, 2.56, 0), Vector3(0, -0.05, 0))
	_add_box("dark", Vector3(0.06, 1.95, 0.9), p + Vector3(-1.53, 1.0, 0.0))
	_add_box("glass", Vector3(1.3, 0.55, 0.06), p + Vector3(0.2, 1.55, 1.27))
	_add_box("lamp", Vector3(0.18, 0.14, 0.3), p + Vector3(-1.45, 2.25, 0.0))
	_add_box("concrete", Vector3(0.9, 0.16, 0.6), p + Vector3(-2.0, 0.08, 0.0))
	_add_contact_shadow(p, Vector2(3.6, 3.2), 0.44, -0.05)


func _build_debris() -> void:
	# 火盆（暖色唯一强点，呼应雾内灯色；不参与雾内灯光参数）。
	var brazier := Vector3(-5.7, 0.0, 17.3)
	_add_cyl("dark", 0.42, 0.75, brazier + Vector3(0, 0.375, 0))
	_add_box("coal", Vector3(0.5, 0.06, 0.5), brazier + Vector3(0, 0.76, 0))
	_add_box("rust", Vector3(0.5, 0.10, 0.10), brazier + Vector3(0, 0.70, 0), Vector3(0, 0.6, 0))
	_add_contact_shadow(brazier, Vector2(1.4, 1.4), 0.35)
	var fire := OmniLight3D.new()
	fire.name = "BrazierLight"
	fire.position = brazier + Vector3(0, 1.25, 0)
	fire.light_color = Color(1.0, 0.63, 0.35)
	fire.light_energy = 0.30
	fire.omni_range = 5.0
	fire.shadow_enabled = false
	add_child(fire)
	# 垃圾桶 / 料斗。
	_add_box("teal", Vector3(1.7, 1.1, 1.15), Vector3(6.2, 0.55, 17.2), Vector3(0, 0.03, 0))
	_add_box("dark", Vector3(1.76, 0.10, 1.2), Vector3(6.2, 1.13, 17.2), Vector3(0, 0.03, 0))
	_add_contact_shadow(Vector3(6.2, 0.0, 17.2), Vector2(2.0, 1.5), 0.36)
	# 油桶（货架旁）。
	for spec in [[Vector3(-18.6, 0.0, 6.3), "rust"], [Vector3(-18.1, 0.0, 7.0), "teal"],
			[Vector3(-18.9, 0.0, 7.2), "dark"]]:
		var dp: Vector3 = spec[0]
		_add_cyl(spec[1], 0.28, 0.85, dp + Vector3(0, 0.425, 0))
		_stats["debris"] = int(_stats["debris"]) + 1
	_add_cyl("rust", 0.28, 0.85, Vector3(-17.9, 0.28, 5.0), Vector3(0, 0.0, PI * 0.5))
	_add_contact_shadow(Vector3(-18.3, 0.0, 6.7), Vector2(1.8, 1.6), 0.32)
	# 轮胎堆。
	for i in 4:
		_add_cyl("dark", 0.34, 0.22, Vector3(-17.4, 0.11 + 0.22 * float(i), 11.2))
	_add_contact_shadow(Vector3(-17.4, 0.0, 11.2), Vector2(1.1, 1.1), 0.34)
	# 托盘堆。
	for spec in [Vector3(-17.6, 0.0, -7.4), Vector3(-18.0, 0.0, 9.9)]:
		for i in 3:
			_add_box("rust", Vector3(1.2, 0.13, 1.0), spec + Vector3(0, 0.065 + 0.14 * float(i), 0),
					Vector3(0, 0.1 * float(i), 0))
		_add_contact_shadow(spec, Vector2(1.5, 1.3), 0.32)
	# 大门引道锥桶。
	for spec in [[Vector3(1.9, 0.0, 14.9)], [Vector3(-1.9, 0.0, 15.5)],
			[Vector3(2.2, 0.0, 13.4)], [Vector3(-2.3, 0.0, 12.9)]]:
		var cp: Vector3 = spec[0]
		_add_box("dark", Vector3(0.38, 0.04, 0.38), cp + Vector3(0, 0.02, 0))
		_add_cone("rust", 0.19, 0.52, cp + Vector3(0, 0.30, 0))
		_stats["debris"] = int(_stats["debris"]) + 1


func _build_backdrop() -> void:
	# 围墙外的远景剪影：货柜堆场/吊机，只做轮廓，不参与玩法。
	var stacks := [
		[Vector3(9.0, 5.0, 6.0), Vector3(-40.0, 2.5, -34.0), "far"],
		[Vector3(7.0, 7.2, 5.0), Vector3(-30.0, 3.6, -37.0), "far2"],
		[Vector3(12.0, 4.4, 5.0), Vector3(-14.0, 2.2, -39.0), "far"],
		[Vector3(8.0, 6.0, 5.0), Vector3(2.0, 3.0, -42.0), "far2"],
		[Vector3(10.0, 5.2, 5.0), Vector3(18.0, 2.6, -38.0), "far"],
		[Vector3(7.0, 8.0, 5.0), Vector3(34.0, 4.0, -36.0), "far2"],
		[Vector3(6.0, 4.0, 18.0), Vector3(41.0, 2.0, -8.0), "far"],
		[Vector3(6.0, 5.0, 14.0), Vector3(-43.0, 2.5, 8.0), "far2"],
		[Vector3(7.0, 6.0, 12.0), Vector3(45.0, 3.0, 24.0), "far"],
	]
	for spec in stacks:
		_add_box(spec[2], spec[0], spec[1])
	_add_box("far", Vector3(1.2, 16.0, 1.2), Vector3(-47.0, 8.0, -18.0))
	_add_box("far2", Vector3(1.0, 1.0, 14.0), Vector3(-47.0, 15.0, -12.0))
	_add_box("far2", Vector3(1.0, 1.0, 8.0), Vector3(-47.0, 15.0, -24.0))
	_add_box("far2", Vector3(1.0, 1.0, 12.0), Vector3(48.0, 13.0, 6.0))
