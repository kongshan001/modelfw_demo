class_name RaceWorld
extends Node3D

# 暮光峡谷环境：程序化天空/雾、两侧崖壁、崖顶针叶林、岩石与远山。
# 本机 GL Compatibility 的引擎直射光不生效（godot-garden/docs 已有记录），
# 因此所有材质使用 unshaded + 烘焙顶点光；天空、雾、glow 仍由 Environment 提供。

const SIDE_SEGMENT := 2.0
const CLIFF_OFFSETS: Array[float] = [0.0, 1.8, 4.8, 9.2, 16.0, 25.0]
const CLIFF_HEIGHTS: Array[float] = [0.0, 5.2, 9.8, 15.2, 21.0, 27.0]
const COL_CLIFF_BOTTOM := Color("5a3650")
const COL_CLIFF_LOW := Color("8d4a58")
const COL_CLIFF_MID := Color("c47a68")
const COL_CLIFF_TOP := Color("6c7a55")
const COL_CLIFF_RIM := Color("8b8a5d")
const COL_TREE := Color("2f5b4d")
const COL_TREE_LIGHT := Color("3f735d")
const COL_TREE_DARK := Color("203f36")
const COL_TRUNK := Color("4b3340")
const COL_ROCK := Color("6a5560")
const COL_ROCK_DARK := Color("4e3d49")
const COL_MOUNTAIN := Color("4d3352")
const FAKE_SUN := Vector3(-0.48, 0.62, 0.62)
const FAKE_FILL := Vector3(0.5, 0.3, -0.8)

var track: RaceTrack
var _rng := RandomNumberGenerator.new()
var _prop_mat: StandardMaterial3D

func build(track_ref: RaceTrack) -> void:
	track = track_ref
	_rng.seed = 20261130
	_prop_mat = StandardMaterial3D.new()
	_prop_mat.vertex_color_use_as_albedo = true
	_prop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_prop_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_build_environment()
	_build_lights()
	_build_cliffs()
	_build_flora()
	_build_mountains()

func _bake_light(n: Vector3, c: Color) -> Color:
	var sun := clampf(n.normalized().dot(FAKE_SUN.normalized()), 0.0, 1.0)
	var fill := clampf(n.normalized().dot(FAKE_FILL.normalized()), 0.0, 1.0)
	var lit := c * (0.46 + 0.62 * sun)
	lit = lit.lerp(lit * Color(0.62, 0.70, 1.0, 1.0), fill * 0.12)
	return lit

func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("241f47")
	sky_mat.sky_horizon_color = Color("f2a674")
	sky_mat.sky_curve = 0.18
	sky_mat.sky_energy_multiplier = 1.0
	sky_mat.ground_bottom_color = Color("1c1528")
	sky_mat.ground_horizon_color = Color("9e5f63")
	sky_mat.ground_curve = 0.12
	sky_mat.sun_angle_max = 26.0
	sky_mat.sun_curve = 0.10
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.9
	env.tonemap_white = 1.2
	env.fog_enabled = true
	env.fog_light_color = Color("e8a37c")
	env.fog_light_energy = 0.8
	env.fog_density = 0.0026
	env.fog_sky_affect = 0.42
	env.fog_height = 0.0
	env.fog_height_density = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.30
	env.glow_strength = 0.9
	env.glow_bloom = 0.10
	env.glow_hdr_threshold = 1.3
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

func _build_lights() -> void:
	# 保留灯光节点：在支持 GL 直射光的驱动 / Forward+ 下可用；当前场景材质为 unshaded，
	# 视觉主光来自烘焙顶点光，保证本机截图与玩家看到的一致。
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-36.0, -32.0, 0.0)
	sun.light_color = Color(1.0, 0.80, 0.60)
	sun.light_energy = 1.65
	sun.shadow_enabled = false
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.name = "Fill"
	fill.rotation_degrees = Vector3(-18.0, 152.0, 0.0)
	fill.light_color = Color(0.55, 0.66, 1.0)
	fill.light_energy = 0.32
	fill.shadow_enabled = false
	add_child(fill)

func _cliff_height(s: float, band: int, side: float) -> float:
	var base: float = CLIFF_HEIGHTS[band]
	if band == 0:
		return base
	var wobble := sin(s * 0.031 + side * 1.9 + float(band) * 0.7) * (0.6 + float(band) * 0.9)
	var spike := sin(s * 0.093 + float(band) * 2.1 + side) * (0.25 + float(band) * 0.5)
	return base + wobble + spike

func _cliff_point(s: float, side: float, band: int) -> Vector3:
	var offset: float = CLIFF_OFFSETS[band]
	if band > 1:
		offset += sin(s * 0.117 + float(band) * 1.9 + side) * 0.9
	var u := side * (RaceTrack.HALF_W + 0.5 + offset)
	var lift := RaceTrack.WALL_H + _cliff_height(s, band, side)
	return track.point_at(s, u, lift)

func _build_cliffs() -> void:
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var band_colors: Array[Color] = [COL_CLIFF_BOTTOM, COL_CLIFF_LOW, COL_CLIFF_MID, COL_CLIFF_MID.lightened(0.08), COL_CLIFF_TOP, COL_CLIFF_RIM]
	for side in [-1.0, 1.0]:
		var s := 0.0
		while s < track.finish_s + 40.0:
			var s2 := minf(s + SIDE_SEGMENT, track.finish_s + 40.0)
			for band in range(CLIFF_HEIGHTS.size() - 1):
				var p00 := _cliff_point(s, side, band)
				var p01 := _cliff_point(s, side, band + 1)
				var p10 := _cliff_point(s2, side, band)
				var p11 := _cliff_point(s2, side, band + 1)
				var n := (p10 - p00).cross(p01 - p00)
				if n.length_squared() < 0.0001:
					n = Vector3.UP
				n = n.normalized()
				var frame_right: Vector3 = track.frame_at(s)["right"]
				if n.dot(frame_right) * side > 0.0:
					n = -n
				var c: Color = band_colors[band]
				c = c.darkened(0.10 * float(3 - band))
				c = c.lightened(0.05 * sin(s * 0.045 + side + float(band)) * 0.5 + 0.025)
				c = _bake_light(n, c)
				var base := verts.size()
				for p in [p00, p10, p01, p11]:
					verts.append(p)
					colors.append(c)
				indices.append(base)
				indices.append(base + 1)
				indices.append(base + 2)
				indices.append(base + 2)
				indices.append(base + 1)
				indices.append(base + 3)
			s = s2
	var mesh := _mesh_from_arrays(verts, colors, indices)
	var instance := MeshInstance3D.new()
	instance.name = "CanyonCliffs"
	instance.mesh = mesh
	instance.material_override = _prop_mat
	add_child(instance)

func _rim_point(s: float, side: float) -> Vector3:
	return _cliff_point(s, side, CLIFF_HEIGHTS.size() - 1)

func _mesh_from_arrays(verts: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _append_lit_tri(verts: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array,
		a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 0.000001:
		n = Vector3.UP
	var shaded := _bake_light(n.normalized(), color)
	var base := verts.size()
	verts.append(a)
	verts.append(b)
	verts.append(c)
	for i in 3:
		colors.append(shaded)
	indices.append(base)
	indices.append(base + 1)
	indices.append(base + 2)

func _append_lit_quad(verts: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array,
		a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 0.000001:
		n = Vector3.UP
	var shaded := _bake_light(n.normalized(), color)
	var base := verts.size()
	for p in [a, b, c, d]:
		verts.append(p)
		colors.append(shaded)
	indices.append(base)
	indices.append(base + 1)
	indices.append(base + 2)
	indices.append(base)
	indices.append(base + 2)
	indices.append(base + 3)

func _append_cone(verts: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array,
		base_y: float, radius: float, height: float, segments: int, color: Color) -> void:
	var apex := Vector3(0.0, base_y + height, 0.0)
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var p0 := Vector3(cos(a0) * radius, base_y, sin(a0) * radius)
		var p1 := Vector3(cos(a1) * radius, base_y, sin(a1) * radius)
		var shade := color.lightened(0.05 * sin(float(i) * 1.7))
		_append_lit_tri(verts, colors, indices, p0, apex, p1, shade)

func _append_prism(verts: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array,
		base_y: float, radius: float, height: float, segments: int, color: Color) -> void:
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var p0 := Vector3(cos(a0) * radius, base_y, sin(a0) * radius)
		var p1 := Vector3(cos(a1) * radius, base_y, sin(a1) * radius)
		var p2 := p1 + Vector3.UP * height
		var p3 := p0 + Vector3.UP * height
		_append_lit_quad(verts, colors, indices, p0, p1, p2, p3, color)

func _tree_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	_append_prism(verts, colors, indices, 0.0, 0.24, 1.2, 4, COL_TRUNK)
	_append_cone(verts, colors, indices, 0.75, 1.55, 3.1, 6, COL_TREE)
	_append_cone(verts, colors, indices, 2.55, 1.10, 2.5, 6, COL_TREE_LIGHT)
	_append_cone(verts, colors, indices, 4.05, 0.62, 1.7, 6, COL_TREE)
	return _mesh_from_arrays(verts, colors, indices)

func _rock_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var top := Vector3(0.0, 1.0, 0.0)
	var bottom := Vector3(0.0, -0.9, 0.0)
	var ring: Array[Vector3] = []
	for i in 5:
		var a := TAU * float(i) / 5.0
		ring.append(Vector3(cos(a) * 0.9, 0.05 + 0.15 * sin(float(i) * 2.3), sin(a) * 0.9))
	for i in 5:
		var p0: Vector3 = ring[i]
		var p1: Vector3 = ring[(i + 1) % 5]
		_append_lit_tri(verts, colors, indices, p0, top, p1, COL_ROCK)
		_append_lit_tri(verts, colors, indices, p0, p1, bottom, COL_ROCK_DARK)
	return _mesh_from_arrays(verts, colors, indices)

func _mountain_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	_append_cone(verts, colors, indices, 0.0, 90.0, 160.0, 7, COL_MOUNTAIN)
	return _mesh_from_arrays(verts, colors, indices)

func _build_flora() -> void:
	var tree_mesh := _tree_mesh()
	var rock_mesh := _rock_mesh()
	var trees: Array[Transform3D] = []
	var rocks: Array[Transform3D] = []
	var s := 6.0
	while s < track.finish_s + 60.0:
		for side in [-1.0, 1.0]:
			if _rng.randf() < 0.78:
				var rim := _rim_point(s + _rng.randf_range(-3.0, 3.0), side)
				var scale := _rng.randf_range(0.9, 2.1)
				var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(scale, scale, scale))
				var right_vec: Vector3 = track.frame_at(s)["right"]
				var base: Vector3 = rim + right_vec * side * _rng.randf_range(0.5, 4.0)
				trees.append(Transform3D(basis, base))
			if _rng.randf() < 0.42:
				var rim2 := _rim_point(s + _rng.randf_range(-4.0, 4.0), side)
				var rock_scale := _rng.randf_range(0.5, 1.7)
				var right_vec2: Vector3 = track.frame_at(s)["right"]
				rocks.append(Transform3D(
					Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(rock_scale, rock_scale * 0.7, rock_scale)),
					rim2 + right_vec2 * side * _rng.randf_range(1.0, 5.0) + Vector3.UP * 0.3
				))
			if _rng.randf() < 0.5:
				var band := _rng.randi_range(1, 3)
				var ledge := _cliff_point(s + _rng.randf_range(-2.0, 2.0), side, band)
				var ledge_scale := _rng.randf_range(0.35, 1.1)
				rocks.append(Transform3D(
					Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(ledge_scale, ledge_scale * 0.8, ledge_scale)),
					ledge + Vector3.UP * 0.4
				))
		s += 6.5

	var tree_mm := MultiMesh.new()
	tree_mm.transform_format = MultiMesh.TRANSFORM_3D
	tree_mm.mesh = tree_mesh
	tree_mm.instance_count = trees.size()
	for i in trees.size():
		tree_mm.set_instance_transform(i, trees[i])
	var tree_instance := MultiMeshInstance3D.new()
	tree_instance.name = "CliffTrees"
	tree_instance.multimesh = tree_mm
	tree_instance.material_override = _prop_mat
	add_child(tree_instance)

	var rock_mm := MultiMesh.new()
	rock_mm.transform_format = MultiMesh.TRANSFORM_3D
	rock_mm.mesh = rock_mesh
	rock_mm.instance_count = rocks.size()
	for i in rocks.size():
		rock_mm.set_instance_transform(i, rocks[i])
	var rock_instance := MultiMeshInstance3D.new()
	rock_instance.name = "CliffRocks"
	rock_instance.multimesh = rock_mm
	rock_instance.material_override = _prop_mat
	add_child(rock_instance)

func _build_mountains() -> void:
	var mesh := _mountain_mesh()
	var positions: Array[Transform3D] = []
	var finish_frame: Dictionary = track.frame_at(track.finish_s)
	var finish_pos: Vector3 = finish_frame["pos"]
	var right: Vector3 = finish_frame["right"]
	var tangent: Vector3 = finish_frame["tangent"]
	var offsets: Array[Vector3] = [
		tangent * 240.0 + right * -160.0 + Vector3.UP * -20.0,
		tangent * 300.0 + right * 60.0 + Vector3.UP * -30.0,
		tangent * 210.0 + right * 210.0 + Vector3.UP * -16.0,
		tangent * 380.0 + right * -300.0 + Vector3.UP * -40.0,
		tangent * -80.0 + right * 290.0 + Vector3.UP * -18.0,
	]
	for i in offsets.size():
		var scale := 0.8 + 0.35 * float(i % 3)
		positions.append(Transform3D(
			Basis(Vector3.UP, float(i) * 1.7).scaled(Vector3(scale, 0.75 + 0.2 * float(i % 2), scale)),
			finish_pos + offsets[i] + tangent * float(i) * 30.0
		))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = positions.size()
	for i in positions.size():
		mm.set_instance_transform(i, positions[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = "DistantMountains"
	instance.multimesh = mm
	instance.material_override = _prop_mat
	add_child(instance)

func get_stats() -> Dictionary:
	return {
		"cliff_segments": int(track.total_length / SIDE_SEGMENT),
		"trees": _count_mm("CliffTrees"),
		"rocks": _count_mm("CliffRocks"),
	}

func _count_mm(node_name: String) -> int:
	var node := get_node_or_null(node_name) as MultiMeshInstance3D
	if node == null or node.multimesh == null:
		return 0
	return node.multimesh.instance_count
