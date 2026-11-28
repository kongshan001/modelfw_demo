extends Node3D

# Godot 4.6 preview for Foliage Forge GLB exports.
# Loads three meshes produced by the web tool, stages them on low-poly discs,
# adds a 1 m ruler and labels, and captures a still via tools/screenshot_showcase.gd.

var MODELS: Array = [
	{
		"name": "Tree",
		"path": "res://assets/tree-chunju-lod0-merged.glb",
		"pos": Vector3(-2.35, 0.0, 0.15),
		"height": 2.9,
		"radius": 1.5,
		"label": "TREE  /  2.90 m  /  6,432 tris",
	},
	{
		"name": "Bamboo",
		"path": "res://assets/bamboo-qingyu-lod0-parts.glb",
		"pos": Vector3(0.35, 0.0, -0.15),
		"height": 2.4,
		"radius": 0.95,
		"label": "BAMBOO  /  2.40 m  /  4,746 tris",
	},
	{
		"name": "Bush",
		"path": "res://assets/bush-xiuqiu-lod0-merged.glb",
		"pos": Vector3(2.20, 0.0, 0.20),
		"height": 1.0,
		"radius": 0.9,
		"label": "BUSH  /  1.00 m  /  6,672 tris",
	},
]

var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 20261129
	_build_environment()
	_build_lights()
	_build_stage()
	_place_models()
	_build_ui()

func _build_environment() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("536a5a")
	sky_mat.sky_horizon_color = Color("9bae8b")
	sky_mat.ground_bottom_color = Color("536247")
	sky_mat.ground_horizon_color = Color("7a8b67")
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.12
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.9
	env.ambient_light_color = Color("b9cbaa")
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color("2b402c")
	env.fog_density = 0.008
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var cam := Camera3D.new()
	cam.name = "Camera"
	cam.position = Vector3(0.0, 2.15, 7.4)
	cam.fov = 38.0
	cam.near = 0.05
	cam.far = 60.0
	cam.current = true
	add_child(cam)
	cam.look_at(Vector3(0.0, 1.25, 0.0))

func _build_lights() -> void:
	var key := DirectionalLight3D.new()
	key.name = "Key"
	key.light_color = Color("ffe5bd")
	key.light_energy = 2.2
	key.rotation_degrees = Vector3(-48.0, -55.0, 0.0)
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 25.0
	key.shadow_bias = 0.04
	add_child(key)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color("a9c9e2")
	fill.light_energy = 1.5
	fill.rotation_degrees = Vector3(-28.0, 0.0, 0.0)
	add_child(fill)

	var rim := DirectionalLight3D.new()
	rim.light_color = Color("d9f4a6")
	rim.light_energy = 0.45
	rim.rotation_degrees = Vector3(-15.0, 18.0, 0.0)
	add_child(rim)

func _build_stage() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(120.0, 120.0)
	ground.mesh = plane
	ground.material_override = _mat(Color("5b6a4a"), 1.0)
	ground.position.y = -0.24
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)

	for spec in MODELS:
		var disc := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = spec.radius
		cyl.bottom_radius = spec.radius * 1.035
		cyl.height = 0.24
		cyl.radial_segments = 24
		cyl.rings = 1
		disc.mesh = cyl
		disc.material_override = _mat(Color("829568"), 1.0)
		disc.position = Vector3(spec.pos.x, -0.12, spec.pos.z)
		add_child(disc)

	for spec in MODELS:
		_add_contact_shadow(Vector3(spec.pos.x, 0.004, spec.pos.z), spec.radius * 1.02)

	# low-poly stones
	var stone_mesh := SphereMesh.new()
	stone_mesh.radial_segments = 5
	stone_mesh.rings = 3
	stone_mesh.radius = 1.0
	stone_mesh.height = 1.5
	var stones := MultiMesh.new()
	stones.transform_format = MultiMesh.TRANSFORM_3D
	stones.mesh = stone_mesh
	stones.instance_count = 38
	for i in stones.instance_count:
		var a := _rng.randf_range(0.0, TAU)
		var r := _rng.randf_range(3.8, 12.0)
		var s := _rng.randf_range(0.07, 0.28)
		var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(s * 1.35, s * 0.7, s))
		stones.set_instance_transform(i, Transform3D(basis, Vector3(cos(a) * r, -0.22 + s * 0.2, sin(a) * r)))
	var stone_node := MultiMeshInstance3D.new()
	stone_node.multimesh = stones
	stone_node.material_override = _mat(Color("5e6457"), 1.0)
	add_child(stone_node)

	# grass tufts
	var blade_mesh := CylinderMesh.new()
	blade_mesh.top_radius = 0.0
	blade_mesh.bottom_radius = 0.045
	blade_mesh.height = 1.0
	blade_mesh.radial_segments = 3
	blade_mesh.rings = 1
	var tufts := MultiMesh.new()
	tufts.transform_format = MultiMesh.TRANSFORM_3D
	tufts.mesh = blade_mesh
	tufts.instance_count = 110
	for i in tufts.instance_count:
		var a := _rng.randf_range(0.0, TAU)
		var r := _rng.randf_range(3.4, 13.0)
		var s := _rng.randf_range(0.25, 0.85)
		var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(s * 0.8, s, s * 0.8))
		tufts.set_instance_transform(i, Transform3D(basis, Vector3(cos(a) * r, -0.2, sin(a) * r)))
	var tuft_node := MultiMeshInstance3D.new()
	tuft_node.multimesh = tufts
	var grass_mat := _mat(Color("6c8a51"), 1.0)
	grass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	tuft_node.material_override = grass_mat
	add_child(tuft_node)

	# 1 m reference pole on a small plinth beside the tree
	var plinth := MeshInstance3D.new()
	var plinth_mesh := CylinderMesh.new()
	plinth_mesh.top_radius = 0.34
	plinth_mesh.bottom_radius = 0.38
	plinth_mesh.height = 0.24
	plinth_mesh.radial_segments = 16
	plinth.mesh = plinth_mesh
	plinth.material_override = _mat(Color("829568"), 1.0)
	plinth.position = Vector3(3.55, -0.12, 1.05)
	add_child(plinth)
	var pole := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.035, 1.0, 0.035)
	pole.mesh = box
	pole.material_override = _mat(Color("d7cfae"), 0.7)
	pole.position = Vector3(3.55, 0.5, 1.05)
	add_child(pole)
	var pole_label := _label("1 m", Vector3(3.55, 1.2, 1.05), 26, 0.0042)
	pole_label.name = "Ruler"

func _add_contact_shadow(pos: Vector3, radius: float) -> void:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([
		Color(0.0, 0.0, 0.0, 0.34),
		Color(0.0, 0.0, 0.0, 0.13),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 128
	tex.height = 128
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = Color(1, 1, 1, 1)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var quad := QuadMesh.new()
	quad.size = Vector2(radius * 2.0, radius * 2.0)
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _place_models() -> void:
	for spec in MODELS:
		var packed := load(spec.path) as PackedScene
		if packed == null:
			push_error("Foliage Forge preview: missing %s" % spec.path)
			continue
		var inst := packed.instantiate()
		inst.name = spec.name
		inst.position = spec.pos
		add_child(inst)
		for node in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var label := _label(spec.label, spec.pos + Vector3(0.62, 0.42, 0.85), 32, 0.0034)
		label.name = "%sLabel" % spec.name

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var panel := ColorRect.new()
	panel.color = Color(0.035, 0.065, 0.05, 0.78)
	panel.position = Vector2(22.0, 20.0)
	panel.size = Vector2(620.0, 88.0)
	layer.add_child(panel)

	var title := Label.new()
	title.text = "FOLIAGE FORGE  /  GODOT 4.6 IMPORT"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color("f2edde"))
	title.position = Vector2(42.0, 30.0)
	layer.add_child(title)

	var sub := Label.new()
	sub.text = "Clean-room GLB  /  meters  /  Y-up  /  palette materials, no textures"
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color("a9bb9f"))
	sub.position = Vector2(44.0, 64.0)
	layer.add_child(sub)

	var foot := Label.new()
	foot.text = "three.js r180 exporter  /  merged + parts  /  1 m ruler right"
	foot.add_theme_font_size_override("font_size", 12)
	foot.add_theme_color_override("font_color", Color("7f9478"))
	foot.position = Vector2(24.0, 690.0)
	layer.add_child(foot)

func _label(text: String, pos: Vector3, size: int, pixel: float) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = size
	label.pixel_size = pixel
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.outline_size = 9
	label.modulate = Color("f2edde")
	label.outline_modulate = Color("0b1610")
	label.position = pos
	add_child(label)
	return label

func _mat(color: Color, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	return mat
