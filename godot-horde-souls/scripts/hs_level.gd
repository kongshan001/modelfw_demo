class_name HsLevel
extends Node3D

# 原创竞技场「灰潮庭」：灰白石板、断柱环墙、四座火盆、残火检查点、巨剑与月轮。
# 场景几何全部程序化合批（unshaded + 顶点色），环境光/雾负责气氛。

const ARENA_RADIUS := 21.0
const PLAYER_SPAWN := Vector3(0.0, 0.05, 13.5)
const BOSS_SPAWN := Vector3(0.0, 0.05, -7.5)
const CHECKPOINT_SPAWN := Vector3(0.0, 0.05, 16.5)
const BONFIRE_POS := Vector3(-11.0, 0.0, 19.2)

var braziers: Array[OmniLight3D] = []
var boss_lights: Array[OmniLight3D] = []
var bonfire_light: OmniLight3D
var boss_ring: MeshInstance3D
var boss_gate_glow: MeshInstance3D
var environment: Environment
var _ember_time := 0.0
var _boss_mood := false


func _ready() -> void:
	_build_environment()
	_build_floor()
	_build_walls()
	_build_pillars()
	_build_braziers()
	_build_north_gate()
	_build_banners()
	_build_giant_swords()
	_build_backdrop()
	_build_ash()


# ------------------------------------------------------------------ 环境

func _build_environment() -> void:
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.035, 0.055, 0.085)
	sky_mat.sky_horizon_color = Color(0.26, 0.22, 0.23)
	sky_mat.ground_bottom_color = Color(0.02, 0.028, 0.036)
	sky_mat.ground_horizon_color = Color(0.14, 0.13, 0.14)
	sky_mat.sun_angle_max = 12.0
	sky_mat.sun_curve = 0.08
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.52, 0.60, 0.66)
	env.ambient_light_energy = 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_light_color = Color(0.17, 0.21, 0.23)
	env.fog_light_energy = 0.7
	env.fog_density = 0.009
	env.fog_sky_affect = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.02
	world_env.environment = env
	environment = env
	add_child(world_env)

	var moon_light := DirectionalLight3D.new()
	moon_light.name = "MoonLight"
	moon_light.light_color = Color(0.68, 0.78, 0.9)
	moon_light.light_energy = 0.45
	moon_light.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
	moon_light.shadow_enabled = false
	add_child(moon_light)


func _build_floor() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.name = "FloorBody"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = ARENA_RADIUS + 1.5
	cylinder.height = 0.6
	shape.shape = cylinder
	shape.position = Vector3(0.0, -0.3, 0.0)
	floor_body.add_child(shape)
	add_child(floor_body)

	var plane := PlaneMesh.new()
	plane.size = Vector2(46.0, 46.0)
	var mesh := MeshInstance3D.new()
	mesh.name = "ArenaFloor"
	mesh.mesh = plane
	var shader_material := ShaderMaterial.new()
	shader_material.shader = load("res://shaders/hs_arena.gdshader")
	shader_material.set_shader_parameter("arena_radius", ARENA_RADIUS)
	mesh.material_override = shader_material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)


func _build_walls() -> void:
	# 26 段断墙 + 碰撞，视觉合并为 1 个 mesh。
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := Color(0.23, 0.25, 0.255)
	var stone_dark := Color(0.15, 0.17, 0.18)
	var segments := 26
	var wall_body := StaticBody3D.new()
	wall_body.name = "ArenaWalls"
	wall_body.collision_layer = 1
	wall_body.collision_mask = 0
	add_child(wall_body)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261130
	for i in segments:
		var angle := float(i) / float(segments) * TAU
		var center := Vector3(cos(angle), 0.0, sin(angle)) * (ARENA_RADIUS + 0.6)
		var height := 1.5 if i % 5 != 0 else 3.8
		if i % 7 == 3:
			height = 0.7
		height += rng.randf_range(-0.25, 0.35)
		var width := 2.75
		var depth := 0.75
		var yaw := -angle + PI * 0.5
		_add_rotated_box(st, center + Vector3.UP * (height * 0.5), Vector3(width, height, depth), yaw, stone if i % 2 == 0 else stone_dark)
		var cap := Color(0.3, 0.29, 0.25)
		_add_rotated_box(st, center + Vector3.UP * (height + 0.08), Vector3(width * 1.04, 0.16, depth * 1.12), yaw, cap)
		var collider := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(width + 0.4, height + 0.4, depth + 0.4)
		collider.shape = box
		collider.position = center + Vector3.UP * (height * 0.5)
		collider.rotation.y = yaw
		wall_body.add_child(collider)
	var mesh := MeshInstance3D.new()
	mesh.name = "ArenaWallMesh"
	mesh.mesh = st.commit()
	mesh.material_override = HsMeshKit.vertex_color_material_double()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	# 连续隐形边界：视觉墙是断的，碰撞墙不能有缝，否则玩家会从缺口坠入虚空。
	var boundary := StaticBody3D.new()
	boundary.name = "ArenaBoundary"
	boundary.collision_layer = 1
	boundary.collision_mask = 0
	add_child(boundary)
	var boundary_segments := 48
	for i in boundary_segments:
		var angle := float(i) / float(boundary_segments) * TAU
		var center := Vector3(cos(angle), 0.0, sin(angle)) * (ARENA_RADIUS + 0.3)
		var collider := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(3.1, 6.0, 0.6)
		collider.shape = box
		collider.position = center + Vector3.UP * 3.0
		collider.rotation.y = -angle + PI * 0.5
		boundary.add_child(collider)


func _add_rotated_box(st: SurfaceTool, center: Vector3, size: Vector3, yaw: float, color: Color) -> void:
	var basis := Basis(Vector3.UP, yaw)
	var h := size * 0.5
	var corners: Array[Vector3] = []
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				corners.append(center + basis * Vector3(h.x * sx, h.y * sy, h.z * sz))
	# 顺序：0(-,-,-) 1(-,-,+) 2(-,+,-) 3(-,+,+) 4(+,-,-) 5(+,-,+) 6(+,+,-) 7(+,+,+)
	var faces := [
		[0, 1, 3, 2, 0.78, Vector3(0, 0, -1)],
		[5, 4, 6, 7, 0.82, Vector3(0, 0, 1)],
		[4, 0, 2, 6, 0.7, Vector3(-1, 0, 0)],
		[1, 5, 7, 3, 0.76, Vector3(1, 0, 0)],
		[2, 3, 7, 6, 1.0, Vector3(0, 1, 0)],
		[4, 5, 1, 0, 0.55, Vector3(0, -1, 0)],
	]
	for face in faces:
		var a: Vector3 = corners[face[0]]
		var b: Vector3 = corners[face[1]]
		var c: Vector3 = corners[face[2]]
		var d: Vector3 = corners[face[3]]
		var shade: float = face[4]
		var normal: Vector3 = (basis * (face[5] as Vector3)).normalized()
		var face_color := Color(color.r * shade, color.g * shade, color.b * shade, 1.0)
		for vertex in [a, b, c, a, c, d]:
			st.set_color(face_color)
			st.set_normal(normal)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(vertex)


func _build_pillars() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := Color(0.27, 0.27, 0.26)
	var cap := Color(0.34, 0.31, 0.27)
	var rune := Color(0.38, 0.7, 0.64)
	var spots := [
		Vector3(-11.0, 0.0, -3.5), Vector3(11.0, 0.0, -3.5),
		Vector3(-12.5, 0.0, 9.0), Vector3(12.5, 0.0, 9.0),
		Vector3(-7.5, 0.0, -14.0), Vector3(7.5, 0.0, -14.0),
	]
	var body_static := StaticBody3D.new()
	body_static.name = "PillarBodies"
	body_static.collision_layer = 1
	body_static.collision_mask = 0
	add_child(body_static)
	for spot in spots:
		HsMeshKit.add_cylinder(st, spot + Vector3(0.0, 1.65, 0.0), 0.52, 3.3, 8, body, cap)
		HsMeshKit.add_box(st, spot + Vector3(0.0, 3.35, 0.0), Vector3(1.35, 0.28, 1.35), cap)
		HsMeshKit.add_box(st, spot + Vector3(0.0, 0.32, 0.0), Vector3(1.2, 0.32, 1.2), cap * 0.9)
		HsMeshKit.add_box(st, spot + Vector3(0.0, 2.1, -0.53), Vector3(0.1, 0.5, 0.04), rune)
		var collider := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 0.62
		shape.height = 3.6
		collider.shape = shape
		collider.position = spot + Vector3.UP * 1.8
		body_static.add_child(collider)
	var mesh := MeshInstance3D.new()
	mesh.name = "PillarMesh"
	mesh.mesh = st.commit()
	mesh.material_override = HsMeshKit.vertex_color_material_double()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)


func _build_braziers() -> void:
	var spots := [
		Vector3(-8.5, 0.0, 8.5), Vector3(8.5, 0.0, 8.5),
		Vector3(-8.5, 0.0, -8.5), Vector3(8.5, 0.0, -8.5),
	]
	for i in spots.size():
		var spot: Vector3 = spots[i]
		var root := Node3D.new()
		root.name = "Brazier%d" % i
		root.position = spot
		add_child(root)
		var stone := HsMeshKit.lit_material(Color(0.25, 0.24, 0.22))
		var bowl := CylinderMesh.new()
		bowl.top_radius = 0.55
		bowl.bottom_radius = 0.34
		bowl.height = 0.42
		HsMeshKit.mesh_instance(root, bowl, stone, Vector3(0.0, 0.82, 0.0))
		var stem := CylinderMesh.new()
		stem.top_radius = 0.16
		stem.bottom_radius = 0.28
		stem.height = 0.8
		HsMeshKit.mesh_instance(root, stem, stone, Vector3(0.0, 0.4, 0.0))
		var coal := CylinderMesh.new()
		coal.top_radius = 0.42
		coal.bottom_radius = 0.42
		coal.height = 0.08
		var coal_mat := HsMeshKit.unshaded(Color(0.95, 0.38, 0.12), Color(0.9, 0.3, 0.08), 2.2)
		HsMeshKit.mesh_instance(root, coal, coal_mat, Vector3(0.0, 1.02, 0.0))
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.55, 0.26)
		light.light_energy = 1.35
		light.omni_range = 6.5
		light.shadow_enabled = false
		light.position = Vector3(0.0, 1.35, 0.0)
		root.add_child(light)
		braziers.append(light)
		_add_ember_particles(root, Vector3(0.0, 1.1, 0.0), 10, 0.7)
	# 残火（检查点）：更亮更大
	var bonfire := Node3D.new()
	bonfire.name = "Bonfire"
	bonfire.position = BONFIRE_POS
	add_child(bonfire)
	var bowl := CylinderMesh.new()
	bowl.top_radius = 0.62
	bowl.bottom_radius = 0.36
	bowl.height = 0.44
	HsMeshKit.mesh_instance(bonfire, bowl, HsMeshKit.lit_material(Color(0.3, 0.26, 0.22)), Vector3(0.0, 0.22, 0.0))
	var flame := CylinderMesh.new()
	flame.top_radius = 0.05
	flame.bottom_radius = 0.22
	flame.height = 0.6
	HsMeshKit.mesh_instance(bonfire, flame, HsMeshKit.unshaded(Color(1.0, 0.55, 0.18), Color(1.0, 0.34, 0.05), 2.2), Vector3(0.0, 0.74, 0.0))
	bonfire_light = OmniLight3D.new()
	bonfire_light.light_color = Color(1.0, 0.66, 0.3)
	bonfire_light.light_energy = 1.7
	bonfire_light.omni_range = 8.0
	bonfire_light.shadow_enabled = false
	bonfire_light.position = Vector3(0.0, 1.4, 0.0)
	bonfire.add_child(bonfire_light)
	_add_ember_particles(bonfire, Vector3(0.0, 1.0, 0.0), 12, 0.65)
	HsMeshKit.blob_shadow(bonfire, 1.8)

	# Boss 仪式环
	var ring_mesh := HsMeshKit.build_ring_mesh()
	boss_ring = MeshInstance3D.new()
	boss_ring.name = "BossRuneRing"
	boss_ring.mesh = ring_mesh
	boss_ring.material_override = HsMeshKit.additive_ring_material(Color(0.9, 0.42, 0.3, 0.65))
	boss_ring.position = BOSS_SPAWN + Vector3(0.0, 0.04, 0.0)
	boss_ring.scale = Vector3(9.0, 1.0, 9.0)
	boss_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(boss_ring)
	# Boss 门灯与门楣符文：阶段战时转为紫焰。
	for i in 2:
		var boss_light := OmniLight3D.new()
		boss_light.light_color = Color(0.62, 0.4, 1.0)
		boss_light.light_energy = 0.0
		boss_light.omni_range = 11.0
		boss_light.shadow_enabled = false
		boss_light.position = Vector3(-4.6 if i == 0 else 4.6, 3.2, -10.5)
		add_child(boss_light)
		boss_lights.append(boss_light)
	boss_gate_glow = MeshInstance3D.new()
	var glow_mesh := QuadMesh.new()
	glow_mesh.size = Vector2(9.0, 0.45)
	boss_gate_glow.mesh = glow_mesh
	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow_mat.albedo_color = Color(0.62, 0.4, 1.0, 0.0)
	glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	boss_gate_glow.material_override = glow_mat
	boss_gate_glow.position = Vector3(0.0, 5.55, -17.6)
	boss_gate_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(boss_gate_glow)


func _add_ember_particles(parent: Node3D, pos: Vector3, amount: int, size: float) -> void:
	var particles := CPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = 1.6
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.28
	particles.direction = Vector3.UP
	particles.spread = 24.0
	particles.initial_velocity_min = 0.4
	particles.initial_velocity_max = 1.2
	particles.gravity = Vector3(0.0, 0.35, 0.0)
	particles.scale_amount_min = 0.5 * size
	particles.scale_amount_max = 1.1 * size
	var quad := QuadMesh.new()
	quad.size = Vector2(0.06, 0.06)
	particles.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color(1.0, 0.6, 0.22, 0.8)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	particles.material_override = mat
	particles.position = pos
	particles.emitting = true
	parent.add_child(particles)


func _build_giant_swords() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steel := Color(0.31, 0.34, 0.36)
	var gold := Color(0.52, 0.4, 0.22)
	_add_blade_blade(st, Vector3(-15.0, 0.0, -4.0), -0.55, 7.2, steel, gold)
	_add_blade_blade(st, Vector3(15.0, 0.0, 10.0), 0.7, 5.8, steel * 0.9, gold)
	var mesh := MeshInstance3D.new()
	mesh.name = "GiantSwords"
	mesh.mesh = st.commit()
	mesh.material_override = HsMeshKit.vertex_color_material_double()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)


func _add_blade_blade(st: SurfaceTool, base: Vector3, yaw: float, length: float, steel: Color, gold: Color) -> void:
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, 0.42)
	# 剑身：沿局部 +Y 的锥形长条（用 3 段 box 近似）
	var segments := 4
	for i in segments:
		var t := float(i) / float(segments)
		var w := lerpf(0.62, 0.24, t)
		var center := base + basis * Vector3(0.0, length * (t + 0.5 / float(segments)), 0.0)
		_add_box_basis(st, center, basis, Vector3(w, length / float(segments), 0.18), steel * (0.92 - 0.05 * t))
	_add_box_basis(st, base + basis * Vector3(0.0, 0.15, 0.0), basis, Vector3(1.5, 0.28, 0.36), gold)
	_add_box_basis(st, base + basis * Vector3(0.0, -0.4, 0.0), basis, Vector3(0.22, 1.0, 0.22), gold * 0.8)
	# 周围碎石
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + int(length)
	for i in 7:
		var offset := basis * Vector3(rng.randf_range(-1.8, 1.8), rng.randf_range(-0.2, 0.6), rng.randf_range(-1.2, 1.2))
		_add_box_basis(st, base + offset + Vector3(0.0, 0.15, 0.0), Basis(Vector3.UP, rng.randf() * TAU), Vector3(rng.randf_range(0.2, 0.65), rng.randf_range(0.12, 0.35), rng.randf_range(0.2, 0.6)), Color(0.24, 0.24, 0.23))


func _add_box_basis(st: SurfaceTool, center: Vector3, basis: Basis, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	var corners: Array[Vector3] = []
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				corners.append(center + basis * Vector3(h.x * sx, h.y * sy, h.z * sz))
	var faces := [
		[0, 1, 3, 2, 0.8], [5, 4, 6, 7, 0.84], [4, 0, 2, 6, 0.72],
		[1, 5, 7, 3, 0.78], [2, 3, 7, 6, 1.0], [4, 5, 1, 0, 0.55],
	]
	for face in faces:
		var a: Vector3 = corners[face[0]]
		var b: Vector3 = corners[face[1]]
		var c: Vector3 = corners[face[2]]
		var d: Vector3 = corners[face[3]]
		var shade: float = face[4]
		var face_color := Color(color.r * shade, color.g * shade, color.b * shade, 1.0)
		for vertex in [a, b, c, a, c, d]:
			st.set_color(face_color)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(vertex)


func _build_north_gate() -> void:
	# 北侧君王门：两根巨柱 + 门楣 + 青色符文，强化 Boss 方向的构图焦点。
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := Color(0.22, 0.235, 0.235)
	var cap := Color(0.3, 0.29, 0.255)
	var rune := Color(0.45, 0.86, 0.78)
	for x in [-5.4, 5.4]:
		HsMeshKit.add_cylinder(st, Vector3(x, 3.1, -18.4), 0.85, 6.2, 8, stone, cap)
		HsMeshKit.add_box(st, Vector3(x, 6.35, -18.4), Vector3(2.1, 0.5, 2.1), cap)
		HsMeshKit.add_box(st, Vector3(x, 3.0, -17.55), Vector3(0.18, 2.8, 0.06), rune)
	HsMeshKit.add_box(st, Vector3(0.0, 6.05, -18.4), Vector3(9.4, 0.9, 1.3), stone)
	HsMeshKit.add_box(st, Vector3(0.0, 6.55, -18.4), Vector3(10.0, 0.22, 1.55), cap)
	HsMeshKit.add_box(st, Vector3(0.0, 5.55, -17.66), Vector3(3.2, 0.11, 0.05), rune)
	var mesh := MeshInstance3D.new()
	mesh.name = "NorthGate"
	mesh.mesh = st.commit()
	mesh.material_override = HsMeshKit.vertex_color_material_double()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	var gate_body := StaticBody3D.new()
	gate_body.name = "GateBodies"
	gate_body.collision_layer = 1
	gate_body.collision_mask = 0
	add_child(gate_body)
	for x in [-5.4, 5.4]:
		var collider := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 0.95
		shape.height = 6.4
		collider.shape = shape
		collider.position = Vector3(x, 3.2, -18.4)
		gate_body.add_child(collider)


func _build_banners() -> void:
	# 四面原创纹章旗：深青底 + 余烬环，不复制任何参考图案。
	var spots := [
		Vector3(-19.4, 4.3, -6.0), Vector3(19.4, 4.3, -6.0),
		Vector3(-15.0, 4.3, 13.4), Vector3(15.0, 4.3, 13.4),
	]
	for i in spots.size():
		var spot: Vector3 = spots[i]
		var root := Node3D.new()
		root.name = "Banner%d" % i
		root.position = spot
		root.rotation.y = atan2(-spot.x, -spot.z)
		add_child(root)
		var cloth := QuadMesh.new()
		cloth.size = Vector2(1.45, 3.0)
		var cloth_mat := StandardMaterial3D.new()
		cloth_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cloth_mat.albedo_color = Color(0.10, 0.18, 0.20)
		cloth_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		HsMeshKit.mesh_instance(root, cloth, cloth_mat, Vector3.ZERO)
		var ring := MeshInstance3D.new()
		ring.mesh = HsMeshKit.build_ring_mesh()
		ring.material_override = HsMeshKit.additive_ring_material(Color(0.55, 0.85, 0.7, 0.55))
		ring.position = Vector3(0.0, 0.35, 0.03)
		ring.scale = Vector3(1.05, 1.0, 1.05)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring)
		var bar := BoxMesh.new()
		bar.size = Vector3(1.7, 0.09, 0.09)
		HsMeshKit.mesh_instance(root, bar, HsMeshKit.unshaded(Color(0.45, 0.4, 0.28)), Vector3(0.0, 1.58, 0.0))


func _build_backdrop() -> void:
	# 月轮
	var moon := MeshInstance3D.new()
	moon.name = "Moon"
	var disc := CylinderMesh.new()
	disc.top_radius = 7.0
	disc.bottom_radius = 7.0
	disc.height = 0.4
	moon.mesh = disc
	var moon_mat := HsMeshKit.unshaded(Color(0.84, 0.86, 0.8), Color(0.55, 0.62, 0.58), 0.55)
	moon.material_override = moon_mat
	moon.position = Vector3(17.0, 10.5, -62.0)
	moon.rotation = Vector3(PI * 0.5, 0.0, 0.1)
	moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(moon)
	# 远景断塔：合并为 1 个 mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 991
	for i in 14:
		var angle := float(i) / 14.0 * TAU + rng.randf_range(-0.18, 0.18)
		var dist := rng.randf_range(34.0, 52.0)
		var height := rng.randf_range(7.0, 19.0)
		var center := Vector3(cos(angle) * dist, height * 0.5 - 1.0, sin(angle) * dist)
		var width := rng.randf_range(2.2, 5.4)
		var color := Color(0.075, 0.095, 0.11)
		_add_box_basis(st, center, Basis(Vector3.UP, rng.randf() * TAU), Vector3(width, height, width * 0.7), color)
	var mesh := MeshInstance3D.new()
	mesh.name = "FarSpires"
	mesh.mesh = st.commit()
	mesh.material_override = HsMeshKit.vertex_color_material_double()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)


func _build_ash() -> void:
	var ash := CPUParticles3D.new()
	ash.name = "AshFall"
	ash.amount = 90
	ash.lifetime = 9.0
	ash.preprocess = 4.0
	ash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ash.emission_box_extents = Vector3(20.0, 3.0, 20.0)
	ash.direction = Vector3(0.35, -1.0, 0.15)
	ash.spread = 20.0
	ash.initial_velocity_min = 0.15
	ash.initial_velocity_max = 0.5
	ash.gravity = Vector3(0.12, -0.16, 0.05)
	ash.scale_amount_min = 0.35
	ash.scale_amount_max = 1.1
	var quad := QuadMesh.new()
	quad.size = Vector2(0.05, 0.05)
	ash.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color(0.72, 0.72, 0.66, 0.5)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ash.material_override = mat
	ash.position = Vector3(0.0, 8.0, 0.0)
	ash.emitting = true
	add_child(ash)


func set_boss_mood(active: bool) -> void:
	_boss_mood = active
	if environment != null:
		if active:
			environment.fog_light_color = Color(0.17, 0.11, 0.20)
			environment.ambient_light_color = Color(0.58, 0.5, 0.66)
			environment.ambient_light_energy = 0.82
		else:
			environment.fog_light_color = Color(0.17, 0.21, 0.23)
			environment.ambient_light_color = Color(0.52, 0.60, 0.66)
			environment.ambient_light_energy = 0.9


func _process(delta: float) -> void:
	_ember_time += delta
	for i in braziers.size():
		var light := braziers[i]
		if is_instance_valid(light):
			light.light_energy = 1.25 + sin(_ember_time * 7.0 + float(i) * 1.7) * 0.18 + sin(_ember_time * 13.0 + float(i)) * 0.07
	if is_instance_valid(bonfire_light):
		bonfire_light.light_energy = 2.05 + sin(_ember_time * 5.0) * 0.25 + sin(_ember_time * 11.0) * 0.1
	if is_instance_valid(boss_ring):
		var pulse := 0.88 + 0.12 * sin(_ember_time * 1.4)
		boss_ring.scale = Vector3(9.0 * pulse, 1.0, 9.0 * pulse)
		var ring_mat := boss_ring.material_override as StandardMaterial3D
		if ring_mat != null:
			ring_mat.albedo_color = Color(0.95, 0.55, 0.95, 0.30) if _boss_mood else Color(0.0, 0.0, 0.0, 0.0)
	for light in boss_lights:
		if is_instance_valid(light):
			var base := 2.4 if _boss_mood else 0.0
			light.light_energy = base + (0.3 * sin(_ember_time * 3.1) if _boss_mood else 0.0)
	if is_instance_valid(boss_gate_glow):
		var glow_mat := boss_gate_glow.material_override as StandardMaterial3D
		if glow_mat != null:
			glow_mat.albedo_color = Color(0.72, 0.44, 1.0, 0.55 + 0.2 * sin(_ember_time * 2.3)) if _boss_mood else Color(0.4, 0.85, 0.75, 0.18)
