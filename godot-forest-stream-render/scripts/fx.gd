extends Node3D
## 动态氛围：火堆（火苗/余烬/烟/暖光）、风动光尘、伪体积光束、雾片。
## 全部程序化与粒子；GL Compatibility 下的近似方案，细节见 docs/TECH.md。

const MeshLib = preload("res://scripts/mesh_lib.gd")
const WorldBuilder = preload("res://scripts/world_builder.gd")

var world: Node3D
var fire_group: Node3D
var fire_light: OmniLight3D
var flame_group: Node3D
var dust: CPUParticles3D
var embers: CPUParticles3D
var smoke: CPUParticles3D
var beams: MeshInstance3D
var fog_cards: MeshInstance3D
var beam_material: ShaderMaterial
var fog_material: ShaderMaterial
var fire_origin := Vector3.ZERO

var _time := 0.0
var _soft_tex: GradientTexture2D
var _beam_anchors := [
	Vector2(-2.5, 1.0), Vector2(4.5, -4.5), Vector2(8.0, -3.0),
]


func setup(world_ref: Node3D) -> void:
	world = world_ref
	fire_origin = world.fire_position
	_soft_tex = _make_soft_texture()
	_build_fire()
	_build_dust()
	_build_fog_cards()
	beams = MeshInstance3D.new()
	beams.name = "GodRays"
	beam_material = ShaderMaterial.new()
	beam_material.shader = load("res://shaders/beam.gdshader")
	beam_material.set_shader_parameter("beam_color", Color("#ffd9a0"))
	beam_material.set_shader_parameter("intensity", 0.075)
	beams.material_override = beam_material
	beams.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beams)


func _process(delta: float) -> void:
	_time += delta
	if fire_light != null:
		var flick := 0.82 + 0.10 * sin(_time * 11.0) + 0.06 * sin(_time * 23.0 + 1.3) + 0.04 * sin(_time * 41.0 + 0.4)
		fire_light.light_energy = 2.0 * flick
		fire_light.position = Vector3(0, 1.0 + 0.06 * sin(_time * 13.0), 0)


func set_sun(sun_dir: Vector3, sun_color: Color) -> void:
	rebuild_beams(sun_dir)
	if beam_material != null:
		beam_material.set_shader_parameter("beam_color", sun_color.lerp(Color("#fff2cf"), 0.55))
	if fog_material != null:
		fog_material.set_shader_parameter("fog_color", Color("#f4dbb0").lerp(sun_color, 0.18))


func rebuild_beams(sun_dir: Vector3) -> void:
	var dir := sun_dir.normalized()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for anchor in _beam_anchors:
		var ground := WorldBuilder.height_at(anchor.x, anchor.y)
		var center := Vector3(anchor.x, ground, anchor.y) + dir * 4.8
		var length := 10.5
		var width := 1.45 + 0.65 * absf(sin(anchor.x * 1.7 + anchor.y * 0.9))
		var side1 := dir.cross(Vector3.UP)
		if side1.length_squared() < 0.0001:
			side1 = Vector3.RIGHT
		side1 = side1.normalized()
		var side2 := side1.cross(dir).normalized()
		_add_beam_quad(st, center, side1, dir, width, length)
		_add_beam_quad(st, center, side2, dir, width * 0.82, length)
	beams.mesh = MeshLib.commit(st)


func _add_beam_quad(st: SurfaceTool, center: Vector3, side: Vector3, dir: Vector3,
		width: float, length: float) -> void:
	var half_side := side * width * 0.5
	var half_len := dir * length * 0.5
	var a := center - half_side - half_len
	var b := center + half_side - half_len
	var c := center + half_side + half_len
	var d := center - half_side + half_len
	var col := Color.WHITE
	MeshLib.add_quad(st, a, b, c, d, col,
		Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))


# ---------------------------------------------------------------- 火堆

func _build_fire() -> void:
	fire_group = Node3D.new()
	fire_group.name = "CampfireFX"
	fire_group.position = fire_origin
	add_child(fire_group)

	flame_group = Node3D.new()
	flame_group.name = "Flames"
	fire_group.add_child(flame_group)

	var outer := ShaderMaterial.new()
	outer.shader = load("res://shaders/flame.gdshader")
	outer.set_shader_parameter("outer_color", Color("#ff5a18"))
	outer.set_shader_parameter("inner_color", Color("#ffc247"))
	outer.set_shader_parameter("core_color", Color("#ffe0a0"))
	outer.set_shader_parameter("intensity", 0.52)
	var inner := ShaderMaterial.new()
	inner.shader = outer.shader
	inner.set_shader_parameter("outer_color", Color("#ffa02e"))
	inner.set_shader_parameter("inner_color", Color("#ffd074"))
	inner.set_shader_parameter("core_color", Color("#fff0c0"))
	inner.set_shader_parameter("intensity", 0.62)
	for i in 3:
		_add_flame_quad(Vector3(0, 0.26, 0), 1.22, 0.92, TAU * i / 3.0, outer, 0.0)
	_add_flame_quad(Vector3(0.24, 0.18, 0.10), 0.62, 0.62, 0.9, outer, 2.6)
	_add_flame_quad(Vector3(-0.26, 0.16, -0.06), 0.58, 0.54, 2.4, outer, 5.2)
	_add_flame_quad(Vector3(0, 0.23, 0), 0.68, 0.72, 0.5, inner, 1.7)
	_add_flame_quad(Vector3(0, 0.23, 0), 0.68, 0.72, 2.1, inner, 4.1)

	# 火堆光晕（GL glow 的补充）
	var halo_mat := StandardMaterial3D.new()
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	halo_mat.albedo_texture = _soft_tex
	halo_mat.albedo_color = Color(1.0, 0.55, 0.22, 0.16)
	halo_mat.disable_receive_shadows = true
	halo_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	halo_mat.render_priority = 3
	var halo := MeshInstance3D.new()
	var halo_mesh := QuadMesh.new()
	halo_mesh.size = Vector2(2.8, 2.5)
	halo_mesh.material = halo_mat
	halo.mesh = halo_mesh
	halo.position = Vector3(0, 0.9, 0)
	fire_group.add_child(halo)

	# 地面暖光斑（GL 无真实点光 GI 的补充）
	var pool_mat := StandardMaterial3D.new()
	pool_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pool_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pool_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pool_mat.albedo_texture = _soft_tex
	pool_mat.albedo_color = Color(1.0, 0.48, 0.16, 0.18)
	pool_mat.disable_receive_shadows = true
	pool_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	pool_mat.render_priority = 2
	var pool := MeshInstance3D.new()
	var pool_mesh := QuadMesh.new()
	pool_mesh.size = Vector2(4.2, 4.2)
	pool_mesh.material = pool_mat
	pool.mesh = pool_mesh
	pool.rotation.x = -PI * 0.5
	pool.position = Vector3(0, 0.04, 0)
	fire_group.add_child(pool)

	fire_light = OmniLight3D.new()
	fire_light.name = "FireLight"
	fire_light.position = Vector3(0, 1.0, 0)
	fire_light.light_color = WorldBuilder.lin("#ff9a45")
	fire_light.light_energy = 2.0
	fire_light.omni_range = 8.5
	fire_light.omni_attenuation = 1.3
	fire_light.shadow_enabled = false
	fire_group.add_child(fire_light)

	embers = _make_particles("Embers", 36, 1.6, 0.2, Vector3(0, 0.26, 0), 0.32)
	embers.direction = Vector3.UP
	embers.spread = 28.0
	embers.initial_velocity_min = 0.55
	embers.initial_velocity_max = 1.55
	embers.gravity = Vector3(0, 0.32, 0)
	embers.scale_amount_min = 0.45
	embers.scale_amount_max = 0.95
	embers.color_ramp = _gradient_ramp([
		Color(1.0, 0.72, 0.25, 1.0), Color(1.0, 0.38, 0.10, 0.75), Color(0.55, 0.10, 0.03, 0.0)
	])
	var ember_mat := StandardMaterial3D.new()
	ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ember_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ember_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	ember_mat.albedo_texture = _soft_tex
	ember_mat.albedo_color = Color(1, 1, 1, 1)
	ember_mat.vertex_color_use_as_albedo = true
	ember_mat.disable_receive_shadows = true
	embers.mesh = _sized_quad(0.085, ember_mat)
	embers.visibility_aabb = AABB(Vector3(-3, -2, -3), Vector3(6, 8, 6))
	fire_group.add_child(embers)

	smoke = _make_particles("Smoke", 16, 3.4, 0.1, Vector3(0, 0.45, 0), 0.22)
	smoke.direction = Vector3.UP
	smoke.spread = 14.0
	smoke.initial_velocity_min = 0.22
	smoke.initial_velocity_max = 0.48
	smoke.gravity = Vector3(0, 0.10, 0)
	smoke.scale_amount_min = 0.55
	smoke.scale_amount_max = 1.25
	smoke.color_ramp = _gradient_ramp([
		Color(0.55, 0.52, 0.47, 0.28), Color(0.62, 0.60, 0.56, 0.16), Color(0.70, 0.68, 0.64, 0.0)
	])
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smoke_mat.albedo_texture = _soft_tex
	smoke_mat.albedo_color = Color(1, 1, 1, 1)
	smoke_mat.vertex_color_use_as_albedo = true
	smoke_mat.disable_receive_shadows = true
	smoke_mat.render_priority = -1
	smoke.mesh = _sized_quad(0.75, smoke_mat)
	smoke.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 9, 6))
	fire_group.add_child(smoke)


func _add_flame_quad(offset: Vector3, width: float, height: float, yaw: float,
		mat: Material, seed: float) -> void:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(width, height)
	quad.material = mat
	mi.mesh = quad
	mi.position = offset + Vector3(0, height * 0.5, 0)
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame_group.add_child(mi)


func _make_particles(node_name: String, amount: int, lifetime: float, explosiveness: float,
		pos: Vector3, radius: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = node_name
	p.amount = amount
	p.lifetime = lifetime
	p.preprocess = lifetime * 0.6
	p.explosiveness = explosiveness
	p.randomness = 0.55
	p.emitting = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.position = pos
	p.local_coords = true
	return p


# ---------------------------------------------------------------- 风动光尘

func _build_dust() -> void:
	dust = CPUParticles3D.new()
	dust.name = "WindDust"
	dust.amount = 90
	dust.lifetime = 12.0
	dust.preprocess = 6.0
	dust.randomness = 0.9
	dust.emitting = true
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(16, 4.0, 14)
	dust.position = Vector3(0, 4.2, 0)
	dust.direction = Vector3(0.25, 1.0, 0.15)
	dust.spread = 180.0
	dust.initial_velocity_min = 0.02
	dust.initial_velocity_max = 0.10
	dust.gravity = Vector3(0.01, 0.015, 0.0)
	dust.scale_amount_min = 0.55
	dust.scale_amount_max = 1.15
	dust.color_ramp = _gradient_ramp([
		Color(1.0, 0.93, 0.72, 0.0), Color(1.0, 0.94, 0.74, 0.85),
		Color(1.0, 0.90, 0.66, 0.65), Color(1.0, 0.88, 0.62, 0.0)
	])
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = _soft_tex
	mat.albedo_color = Color(1, 1, 1, 1)
	mat.vertex_color_use_as_albedo = true
	mat.disable_receive_shadows = true
	mat.render_priority = 4
	dust.mesh = _sized_quad(0.075, mat)
	dust.visibility_aabb = AABB(Vector3(-24, -4, -24), Vector3(48, 20, 48))
	add_child(dust)


# ---------------------------------------------------------------- 雾片

func _build_fog_cards() -> void:
	fog_material = ShaderMaterial.new()
	fog_material.shader = load("res://shaders/fog_card.gdshader")
	fog_material.set_shader_parameter("fog_color", Color("#f4dbb0"))
	fog_material.set_shader_parameter("opacity", 0.06)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_vertical_card(st, Vector3(-5, 4.5, -14), 20.0, 9.0, deg_to_rad(32.0))
	_add_vertical_card(st, Vector3(7, 4.0, -9), 14.0, 8.0, deg_to_rad(38.0))
	_add_vertical_card(st, Vector3(0, 5.5, -22), 24.0, 12.0, deg_to_rad(28.0))
	fog_cards = MeshInstance3D.new()
	fog_cards.name = "FogCards"
	fog_cards.mesh = MeshLib.commit(st, fog_material)
	fog_cards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fog_cards)


func _add_vertical_card(st: SurfaceTool, center: Vector3, width: float, height: float, yaw: float) -> void:
	var right := Vector3(cos(yaw), 0, -sin(yaw)) * width * 0.5
	var up := Vector3.UP * height * 0.5
	var a := center - right - up
	var b := center + right - up
	var c := center + right + up
	var d := center - right + up
	MeshLib.add_quad(st, a, b, c, d, Color.WHITE,
		Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))


func _add_ground_card(st: SurfaceTool, center: Vector3, width: float, depth: float) -> void:
	var right := Vector3.RIGHT * width * 0.5
	var fwd := Vector3.BACK * depth * 0.5
	var a := center - right - fwd
	var b := center + right - fwd
	var c := center + right + fwd
	var d := center - right + fwd
	MeshLib.add_quad(st, a, b, c, d, Color(1, 1, 1, 0.30),
		Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))


# ---------------------------------------------------------------- 工具

func _make_soft_texture() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	g.colors = PackedColorArray([
		Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.0)
	])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex


func _gradient_ramp(colors: Array) -> Gradient:
	var g := Gradient.new()
	var offsets := PackedFloat32Array()
	var packed := PackedColorArray()
	for i in colors.size():
		offsets.append(float(i) / maxf(1.0, float(colors.size() - 1)))
		packed.append(colors[i])
	g.offsets = offsets
	g.colors = packed
	return g


func _sized_quad(size: float, mat: Material) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = mat
	return q
