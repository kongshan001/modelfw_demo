extends Node3D

# Pond arena: water disc + shader, stone island, rim rocks, lilies, lanterns,
# moon, ambient particles. All unshaded / additive because the Intel GL
# Compatibility driver here ignores light nodes on standard materials.

const SEED := 20261213
const ISLAND_TOP := 0.36

var water_material: ShaderMaterial
var bubble_particles: CPUParticles3D
var petal_particles: CPUParticles3D
var _halos: Array[Sprite3D] = []
var _halo_phase: Array[float] = []
var _rng := RandomNumberGenerator.new()
var _glow_tex: Texture2D
var _soft_tex: Texture2D
var _petal_tex: Texture2D
var _water_mesh: MeshInstance3D


func _ready() -> void:
	_rng.seed = SEED
	_glow_tex = FxProcMeshes.make_soft_texture(64, Color(1, 1, 1, 1))
	_soft_tex = FxProcMeshes.make_soft_texture(64, Color(0.08, 0.10, 0.12, 0.9))
	_petal_tex = FxProcMeshes.make_petal_texture(32, Color(1, 1, 1, 1))
	_build_environment()
	_build_water()
	_build_island()
	_build_rim()
	_build_lilies()
	_build_lanterns()
	_build_moon()
	_build_stars()
	_build_particles()


func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for i in _halos.size():
		var halo := _halos[i]
		var f := 0.82 + 0.18 * sin(t * (2.1 + i * 0.37) + _halo_phase[i]) \
				+ 0.04 * sin(t * 11.0 + i)
		halo.modulate = Color(1.0, 0.74, 0.42, f * 0.62)
		halo.scale = Vector3(1.55, 1.55, 1.0) * (0.94 + 0.06 * f)


func set_fish_positions(positions: PackedVector2Array) -> void:
	if water_material == null:
		return
	var packed := PackedVector2Array()
	for i in 8:
		if i < positions.size():
			packed.append(positions[i])
		else:
			packed.append(Vector2(9999, 9999))
	water_material.set_shader_parameter("u_fish_pos", packed)


func set_brightness(value: float) -> void:
	if water_material:
		water_material.set_shader_parameter("u_brightness", value)


func set_tint(color: Color) -> void:
	if water_material:
		water_material.set_shader_parameter("u_tint", Color(
			lerpf(1.0, color.r, 0.35),
			lerpf(1.0, color.g, 0.35),
			lerpf(1.0, color.b, 0.35), 1.0))


func set_particle_count(count: float) -> void:
	var n := int(clampf(count, 0.0, 160.0))
	if bubble_particles:
		bubble_particles.amount = maxi(1, n)
		bubble_particles.emitting = n > 0
	if petal_particles:
		petal_particles.amount = maxi(1, int(n * 0.6))
		petal_particles.emitting = n > 0


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.010, 0.017, 0.032)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.20, 0.30, 0.40)
	env.ambient_light_energy = 0.25
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.045, 0.085, 0.135)
	env.fog_light_energy = 0.7
	env.fog_density = 0.012
	env.fog_sky_affect = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _build_water() -> void:
	_water_mesh = MeshInstance3D.new()
	_water_mesh.name = "PondWater"
	_water_mesh.mesh = FxProcMeshes.make_water_disc(10.4, 30, 96)
	water_material = ShaderMaterial.new()
	water_material.shader = load("res://shaders/water.gdshader")
	_water_mesh.material_override = water_material
	_water_mesh.position.y = 0.0
	add_child(_water_mesh)


func _stone_material(color: Color, rough: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.roughness = rough
	return m


func _build_island() -> void:
	var base := MeshInstance3D.new()
	base.name = "IslandBase"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 2.45
	cyl.bottom_radius = 2.75
	cyl.height = 0.62
	cyl.radial_segments = 48
	cyl.rings = 2
	base.mesh = cyl
	base.material_override = _stone_material(Color("#343b3a"))
	base.position.y = 0.05
	add_child(base)

	var moss := MeshInstance3D.new()
	moss.name = "IslandMoss"
	var top := CylinderMesh.new()
	top.top_radius = 2.30
	top.bottom_radius = 2.36
	top.height = 0.05
	top.radial_segments = 48
	moss.mesh = top
	moss.material_override = _stone_material(Color("#2c4a3a"))
	moss.position.y = ISLAND_TOP - 0.02
	add_child(moss)

	# island edge stones
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var box := BoxMesh.new()
	box.size = Vector3(0.62, 0.26, 0.34)
	mm.mesh = box
	mm.instance_count = 22
	for i in 22:
		var a := TAU * float(i) / 22.0
		var pos := Vector3(cos(a) * 2.55, 0.30, sin(a) * 2.55)
		var basis := Basis(Vector3.UP, -a + PI * 0.5)
		basis = basis * Basis.from_scale(Vector3(0.85 + _rng.randf() * 0.35,
			0.8 + _rng.randf() * 0.5, 1.0))
		mm.set_instance_transform(i, Transform3D(basis, pos))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "IslandEdgeStones"
	mmi.multimesh = mm
	mmi.material_override = _stone_material(Color("#48504c"))
	add_child(mmi)

	# flat stone tiles around the hero
	var tile_mesh := CylinderMesh.new()
	tile_mesh.top_radius = 0.24
	tile_mesh.bottom_radius = 0.26
	tile_mesh.height = 0.02
	tile_mesh.radial_segments = 7
	var tiles := MultiMesh.new()
	tiles.transform_format = MultiMesh.TRANSFORM_3D
	tiles.mesh = tile_mesh
	tiles.instance_count = 14
	for i in 14:
		var a := TAU * float(i) / 14.0 + 0.16
		var tr := 1.18 + float(i % 2) * 0.30
		var pos := Vector3(cos(a) * tr, ISLAND_TOP + 0.005, sin(a) * tr)
		var basis := Basis(Vector3.UP, _rng.randf_range(0, TAU))
		basis = basis * Basis.from_scale(Vector3.ONE * _rng.randf_range(0.75, 1.15))
		tiles.set_instance_transform(i, Transform3D(basis, pos))
	var tile_node := MultiMeshInstance3D.new()
	tile_node.name = "IslandTiles"
	tile_node.multimesh = tiles
	tile_node.material_override = _stone_material(Color("#4c5b4d"))
	add_child(tile_node)

	# soft contact shadow under the hero
	var shadow := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.1, 2.1)
	shadow.mesh = plane
	shadow.position = Vector3(0, ISLAND_TOP + 0.006, 0)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = _soft_tex
	sm.albedo_color = Color(1, 1, 1, 0.55)
	sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sm.no_depth_test = false
	shadow.material_override = sm
	add_child(shadow)


func _build_rim() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var box := BoxMesh.new()
	box.size = Vector3(0.75, 0.34, 0.52)
	mm.mesh = box
	mm.instance_count = 46
	for i in 46:
		var a := TAU * float(i) / 46.0 + _rng.randf_range(-0.04, 0.04)
		var r := 9.55 + _rng.randf_range(-0.18, 0.16)
		var pos := Vector3(cos(a) * r, -0.06 + _rng.randf_range(-0.04, 0.05), sin(a) * r)
		var basis := Basis(Vector3.UP, -a + _rng.randf_range(-0.3, 0.3))
		basis = basis * Basis.from_scale(Vector3(
			_rng.randf_range(0.65, 1.25), _rng.randf_range(0.55, 1.15),
			_rng.randf_range(0.65, 1.20)))
		mm.set_instance_transform(i, Transform3D(basis, pos))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "PondRimStones"
	mmi.multimesh = mm
	mmi.material_override = _stone_material(Color("#404a49"))
	add_child(mmi)

	# a few larger silhouettes outside the rim
	for i in 7:
		var a := TAU * float(i) / 7.0 + 0.31
		var rock := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		sphere.radial_segments = 12
		sphere.rings = 6
		rock.mesh = sphere
		rock.material_override = _stone_material(Color("#222d31"))
		rock.position = Vector3(cos(a) * (11.5 + _rng.randf() * 1.6), -0.8,
			sin(a) * (11.5 + _rng.randf() * 1.6))
		rock.scale = Vector3(_rng.randf_range(1.1, 2.0), _rng.randf_range(0.5, 1.3),
			_rng.randf_range(1.1, 2.0))
		add_child(rock)


func _build_lilies() -> void:
	var pad_mesh := FxProcMeshes.make_lily_pad(0.36, 18)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = pad_mesh
	mm.instance_count = 15
	for i in 15:
		var a := TAU * float(i) / 15.0 + _rng.randf_range(-0.15, 0.15)
		var r := _rng.randf_range(3.2, 8.5)
		var pos := Vector3(cos(a) * r, 0.018, sin(a) * r)
		var basis := Basis(Vector3.UP, _rng.randf_range(0, TAU))
		basis = basis * Basis.from_scale(Vector3.ONE * _rng.randf_range(0.65, 1.25))
		mm.set_instance_transform(i, Transform3D(basis, pos))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "LilyPads"
	mmi.multimesh = mm
	mmi.material_override = _stone_material(Color("#316a4e"))
	add_child(mmi)

	for i in 3:
		var a := TAU * float(i) / 3.0 + 0.8
		var r := 3.6 + float(i) * 1.5
		var pos := Vector3(cos(a) * r, 0.10, sin(a) * r)
		var lotus := MeshInstance3D.new()
		var petal := SphereMesh.new()
		petal.radius = 0.13
		petal.height = 0.20
		petal.radial_segments = 8
		petal.rings = 4
		lotus.mesh = petal
		lotus.material_override = _stone_material(Color("#d96a86"))
		lotus.position = pos
		lotus.scale = Vector3(1.6, 0.65, 1.6)
		add_child(lotus)
		var core := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.06
		sphere.height = 0.12
		core.mesh = sphere
		core.material_override = _stone_material(Color("#f4c96b"))
		core.position = pos + Vector3(0, 0.09, 0)
		add_child(core)


func _build_lanterns() -> void:
	for i in 4:
		var a := TAU * float(i) / 4.0 + PI * 0.25
		var base_pos := Vector3(cos(a) * 7.1, 0.0, sin(a) * 7.1)
		var lantern := Node3D.new()
		lantern.name = "Lantern%d" % i
		lantern.position = base_pos
		add_child(lantern)

		var base := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.62, 0.20, 0.62)
		base.mesh = b
		base.material_override = _stone_material(Color("#3e4642"))
		base.position.y = 0.10
		lantern.add_child(base)

		var post := MeshInstance3D.new()
		var p := CylinderMesh.new()
		p.top_radius = 0.11
		p.bottom_radius = 0.14
		p.height = 0.86
		p.radial_segments = 8
		post.mesh = p
		post.material_override = _stone_material(Color("#4a534d"))
		post.position.y = 0.60
		lantern.add_child(post)

		var light_box := MeshInstance3D.new()
		var lb := BoxMesh.new()
		lb.size = Vector3(0.34, 0.34, 0.34)
		light_box.mesh = lb
		light_box.material_override = _stone_material(Color("#ffc76e"))
		light_box.position.y = 1.16
		lantern.add_child(light_box)

		var roof := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.02
		cone.bottom_radius = 0.36
		cone.height = 0.24
		cone.radial_segments = 4
		roof.mesh = cone
		roof.material_override = _stone_material(Color("#39413d"))
		roof.position.y = 1.46
		lantern.add_child(roof)

		var halo := Sprite3D.new()
		halo.texture = _glow_tex
		halo.pixel_size = 0.01
		halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		halo.position.y = 1.16
		halo.scale = Vector3(1.55, 1.55, 1.0)
		var hm := StandardMaterial3D.new()
		hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		hm.albedo_texture = _glow_tex
		hm.vertex_color_use_as_albedo = true
		hm.no_depth_test = true
		halo.material_override = hm
		lantern.add_child(halo)
		_halos.append(halo)
		_halo_phase.append(_rng.randf_range(0, TAU))


func _build_moon() -> void:
	var moon := Sprite3D.new()
	moon.texture = _glow_tex
	moon.pixel_size = 0.04
	moon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	moon.position = Vector3(-11.0, 4.7, -16.0)
	moon.scale = Vector3(2.6, 2.6, 1.0)
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mm.albedo_texture = _glow_tex
	mm.albedo_color = Color(0.62, 0.75, 0.92, 0.75)
	mm.vertex_color_use_as_albedo = true
	mm.no_depth_test = true
	moon.material_override = mm
	add_child(moon)

	var core := Sprite3D.new()
	core.texture = _glow_tex
	core.pixel_size = 0.022
	core.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	core.position = Vector3(-10.96, 4.72, -15.9)
	core.scale = Vector3(1.9, 1.9, 1.0)
	var cm := mm.duplicate() as StandardMaterial3D
	cm.albedo_color = Color(0.96, 0.97, 1.0, 1.0)
	core.material_override = cm
	add_child(core)


func _build_stars() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.55, 0.55)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = 84
	for i in 64:
		var a := _rng.randf_range(0, TAU)
		var elev := _rng.randf_range(0.06, 1.10)
		var r := 26.0
		var pos := Vector3(cos(a) * r * cos(elev), 3.0 + sin(elev) * r,
			sin(a) * r * cos(elev))
		var basis := Basis.from_scale(Vector3.ONE * _rng.randf_range(0.5, 1.6))
		mm.set_instance_transform(i, Transform3D(basis, pos))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Starfield"
	mmi.multimesh = mm
	mmi.custom_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = _glow_tex
	m.albedo_color = Color(0.70, 0.84, 1.0, 0.70)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = false
	mmi.material_override = m
	add_child(mmi)


func _particle_material(additive: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.albedo_texture = _glow_tex if additive else _petal_tex
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = additive
	return m


func _build_particles() -> void:
	bubble_particles = CPUParticles3D.new()
	bubble_particles.name = "Bubbles"
	bubble_particles.amount = 70
	bubble_particles.lifetime = 6.0
	bubble_particles.preprocess = 4.0
	bubble_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	bubble_particles.emission_sphere_radius = 8.8
	bubble_particles.direction = Vector3(0, 1, 0)
	bubble_particles.spread = 16.0
	bubble_particles.initial_velocity_min = 0.05
	bubble_particles.initial_velocity_max = 0.24
	bubble_particles.gravity = Vector3(0, 0.05, 0)
	bubble_particles.scale_amount_min = 0.25
	bubble_particles.scale_amount_max = 0.75
	bubble_particles.color = Color(0.55, 0.92, 0.92, 0.55)
	var bubble_mesh := QuadMesh.new()
	bubble_mesh.size = Vector2(0.16, 0.16)
	bubble_particles.mesh = bubble_mesh
	bubble_particles.material_override = _particle_material(true)
	bubble_particles.position = Vector3(0, -0.28, 0)
	add_child(bubble_particles)

	petal_particles = CPUParticles3D.new()
	petal_particles.name = "Petals"
	petal_particles.amount = 42
	petal_particles.lifetime = 13.0
	petal_particles.preprocess = 6.0
	petal_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	petal_particles.emission_box_extents = Vector3(10.0, 2.5, 10.0)
	petal_particles.direction = Vector3(0, -1, 0)
	petal_particles.spread = 28.0
	petal_particles.initial_velocity_min = 0.08
	petal_particles.initial_velocity_max = 0.22
	petal_particles.gravity = Vector3(0.03, -0.10, 0.02)
	petal_particles.scale_amount_min = 0.35
	petal_particles.scale_amount_max = 0.8
	petal_particles.angular_velocity_min = -60.0
	petal_particles.angular_velocity_max = 60.0
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.95, 0.58, 0.66, 0.9),
		Color(1.0, 0.82, 0.62, 0.8),
		Color(0.90, 0.45, 0.60, 0.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	petal_particles.color_ramp = grad
	var petal_mesh := QuadMesh.new()
	petal_mesh.size = Vector2(0.22, 0.16)
	petal_particles.mesh = petal_mesh
	petal_particles.material_override = _particle_material(false)
	petal_particles.position = Vector3(0, 4.0, 0)
	add_child(petal_particles)
