extends Node3D
## 灯湾旅店 · 场景：湖心小岛、旅店、露台餐桌、菜地、灶台、鸡舍、鱼群、花草、昼夜。
## 几何全部程序化（顶点色 + 假光照），角色/植被用 CC0 GLB。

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

var _base_sky_top := Color("#6ab8cf")
var _base_sky_horizon := Color("#d9eddf")
var _night_top := Color("#162444")
var _night_horizon := Color("#2d3a66")
var _dusk_horizon := Color("#f0a87c")
var _rng := RandomNumberGenerator.new()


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
	_build_fireflies()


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
	sky_mat.ground_bottom_color = Color("#3c6a74")
	sky_mat.ground_horizon_color = _base_sky_horizon
	sky_mat.sun_angle_max = 18.0
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#cfe8df")
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color("#cfe8df")
	env.fog_light_energy = 0.6
	env.fog_density = 0.004
	env.fog_sky_affect = 0.2
	world_env.environment = env
	add_child(world_env)


func _build_terrain() -> void:
	var st := InnMesh.builder()
	var seg := 56
	var radii := [0.0, 2.2, 4.2, 5.6, 6.6, 6.95, 7.3, 8.1, 9.4, 12.0]
	var heights := [0.37, 0.36, 0.35, 0.345, 0.34, 0.22, 0.04, -0.5, -1.3, -2.8]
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
			var col := _terrain_color((r0 + r1) * 0.5, (a0 + a1) * 0.5)
			for p in [p00, p10, p11, p00, p11, p01]:
				st.set_color(col)
				st.add_vertex(p)
	var mi := InnMesh.mesh_node(InnMesh.finish(st), "Island")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _terrain_color(r: float, angle: float) -> Color:
	var col: Color
	if r < 6.55:
		var g := 0.5 + 0.5 * sin(angle * 5.0 + r * 1.7)
		col = Color("#7cab4c").lerp(Color("#8fbf58"), g)
		col = col.lerp(Color("#93b85a"), 0.15)
	elif r < 6.95:
		col = Color("#b8ab6a")
	elif r < 7.35:
		col = Color("#d8b878")
	elif r < 8.2:
		col = Color("#8fc2b8")
	else:
		col = Color("#5f9aa8").lerp(Color("#2c5c70"), clampf((r - 8.0) / 4.0, 0.0, 1.0))
	col = col.srgb_to_linear()
	return Color(col.r * 0.95, col.g * 0.95, col.b * 0.95)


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


# ---------------------------------------------------------------- 旅店 / 露台

func _build_inn() -> void:
	var cx := -2.3
	var cz := -2.9
	var w := 4.4
	var d := 2.8
	var base := PLATEAU_Y
	var wall_h := 1.85
	var front := cz + d * 0.5
	var st := InnMesh.builder()
	# 石基 + 墙
	InnMesh.add_box(st, Vector3(cx, base + 0.1, cz), Vector3(w + 0.3, 0.28, d + 0.3), Color("#9a968a"))
	InnMesh.add_box(st, Vector3(cx, base + 0.24 + wall_h * 0.5, cz), Vector3(w, wall_h, d), Color("#e8dcc0"))
	# 木构架
	for x in [-w * 0.5, 0.0, w * 0.5]:
		InnMesh.add_box(st, Vector3(cx + x, base + 0.24 + wall_h * 0.5, front + 0.02), Vector3(0.12, wall_h, 0.08), Color("#7a5230"))
	InnMesh.add_box(st, Vector3(cx, base + 0.24 + wall_h, front + 0.02), Vector3(w, 0.12, 0.08), Color("#7a5230"))
	InnMesh.add_box(st, Vector3(cx, base + 0.24 + 0.9, front + 0.02), Vector3(w, 0.1, 0.06), Color("#7a5230"))
	# 门与窗
	InnMesh.add_box(st, Vector3(cx, base + 0.24 + 0.62, front + 0.05), Vector3(0.9, 1.16, 0.08), Color("#6b4526"))
	InnMesh.add_box(st, Vector3(cx, base + 0.24 + 0.62, front + 0.09), Vector3(0.76, 1.02, 0.04), Color("#8a5a38"))
	InnMesh.add_box(st, Vector3(cx - 1.35, base + 0.24 + 1.05, front + 0.05), Vector3(0.72, 0.62, 0.06), Color("#8fd0e8"))
	InnMesh.add_box(st, Vector3(cx + 1.35, base + 0.24 + 1.05, front + 0.05), Vector3(0.72, 0.62, 0.06), Color("#8fd0e8"))
	InnMesh.add_box(st, Vector3(cx - 1.35, base + 0.24 + 1.05, front + 0.09), Vector3(0.06, 0.62, 0.03), Color("#7a5230"))
	InnMesh.add_box(st, Vector3(cx + 1.35, base + 0.24 + 1.05, front + 0.09), Vector3(0.06, 0.62, 0.03), Color("#7a5230"))
	# 屋顶 + 烟囱
	InnMesh.add_roof(st, Vector3(cx, base + 0.24 + wall_h, cz), Vector3(w + 0.7, 1.0, d + 0.7), Color("#a8442f"))
	InnMesh.add_box(st, Vector3(cx - 3.2, base + 0.24 + wall_h + 1.0, cz - 0.4), Vector3(0.45, 0.9, 0.45), Color("#8f8f86"))
	InnMesh.add_box(st, Vector3(cx - 3.2, base + 0.24 + wall_h + 1.48, cz - 0.4), Vector3(0.56, 0.1, 0.56), Color("#6f6f68"))
	# 门口招牌
	InnMesh.add_box(st, Vector3(cx, base + 2.02, front + 0.12), Vector3(2.1, 0.42, 0.1), Color("#7a5230"))
	InnMesh.add_box(st, Vector3(cx, base + 2.02, front + 0.16), Vector3(1.95, 0.32, 0.05), Color("#d8c9a4"))
	# 长凳
	InnMesh.add_box(st, Vector3(cx + 1.9, base + 0.28, front + 0.55), Vector3(1.0, 0.08, 0.34), Color("#a8744a"))
	for x in [-0.4, 0.4]:
		InnMesh.add_box(st, Vector3(cx + 1.9 + x, base + 0.14, front + 0.55), Vector3(0.07, 0.28, 0.3), Color("#7a5230"))
	var house := InnMesh.mesh_node(InnMesh.finish(st), "Inn")
	add_child(house)
	_add_static_box(Vector3(cx, base + 1.35, cz), Vector3(w + 0.3, 2.7, d + 0.3))

	for wx in [-1.35, 1.35]:
		var halo := Sprite3D.new()
		halo.texture = InnMesh.radial_texture()
		halo.modulate = Color(1.0, 0.78, 0.38, 0.0)
		halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		halo.pixel_size = 0.008
		halo.scale = Vector3(2.4, 2.4, 2.4)
		halo.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		halo.position = Vector3(cx + wx, base + 1.3, front + 0.25)
		add_child(halo)
		window_glows.append(halo)

	var sign := Label3D.new()
	sign.name = "InnSign"
	sign.text = "灯湾旅店"
	sign.font = InnAssets.ui_font()
	sign.font_size = 72
	sign.pixel_size = 0.0036
	sign.outline_size = 14
	sign.outline_modulate = Color("#4a3726")
	sign.modulate = Color("#f2e3c2")
	sign.position = Vector3(cx, base + 2.02, front + 0.20)
	sign.double_sided = false
	sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sign)


func _build_patio() -> void:
	var st := InnMesh.builder()
	InnMesh.add_disc(st, Vector3(0.2, PLATEAU_Y + 0.012, 0.35), 2.9, Color("#cdb98a"), 26)
	# 小径
	_add_path(st, Vector3(-2.3, 0, -1.35), Vector3(-1.4, 0, 0.2), 0.9)
	_add_path(st, Vector3(-0.6, 0, 0.8), Vector3(-3.6, 0, 1.6), 0.8)
	_add_path(st, Vector3(1.4, 0, 0.0), Vector3(3.0, 0, -1.6), 0.8)
	_add_path(st, Vector3(1.6, 0, 0.8), Vector3(3.9, 0, 1.1), 0.8)
	_add_path(st, Vector3(0.8, 0, 2.5), Vector3(1.3, 0, 4.7), 0.9)
	_add_path(st, Vector3(-1.9, 0, 1.2), Vector3(-5.4, 0, 1.5), 0.8)
	_add_path(st, Vector3(2.2, 0, 0.1), Vector3(5.5, 0, -0.2), 0.8)
	_add_path(st, Vector3(-2.4, 0, 2.2), Vector3(-3.7, 0, 4.6), 0.8)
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
	InnMesh.add_quad(st, pa + n, pb + n, pb - n, pa - n, Color("#c9b98a"))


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
		InnMesh.add_box(st, Vector3(-5.35, PLATEAU_Y + 0.24, z), Vector3(0.08, 0.48, 0.08), Color("#9a7448"))
	InnMesh.add_box(st, Vector3(-5.35, PLATEAU_Y + 0.34, 1.4), Vector3(0.06, 0.06, 4.0), Color("#8a6a44"))
	var fence := InnMesh.mesh_node(InnMesh.finish(st), "FarmFence")
	add_child(fence)


func _build_cooking() -> void:
	var c := Node3D.new()
	c.name = "CookingStation"
	c.set_script(load("res://scripts/cooking_station.gd"))
	c.position = Vector3(3.5, PLATEAU_Y, -2.3)
	add_child(c)
	c.setup(main)
	cooking = c
	_add_static_cylinder(Vector3(3.5, PLATEAU_Y + 0.6, -2.3), 0.75, 1.2)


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
	var tree1 := InnAssets.make_prop("tree", 1.05)
	tree1.position = Vector3(-5.3, PLATEAU_Y, -2.6)
	add_child(tree1)
	var tree2 := InnAssets.make_prop("tree", 0.92)
	tree2.position = Vector3(5.2, PLATEAU_Y, -2.2)
	tree2.rotation.y = 1.3
	add_child(tree2)
	var tree3 := InnAssets.make_prop("tree", 0.82)
	tree3.position = Vector3(1.7, PLATEAU_Y, -5.25)
	tree3.rotation.y = 2.1
	add_child(tree3)
	var bush1 := InnAssets.make_prop("bush", 0.7)
	bush1.position = Vector3(-5.7, PLATEAU_Y, 2.9)
	add_child(bush1)
	var bush2 := InnAssets.make_prop("bush", 0.55)
	bush2.position = Vector3(5.7, PLATEAU_Y, -3.9)
	add_child(bush2)
	var bush3 := InnAssets.make_prop("bush", 0.5)
	bush3.position = Vector3(-2.9, PLATEAU_Y, 5.7)
	add_child(bush3)
	var rock1 := InnAssets.make_prop("rock", 0.55)
	rock1.position = Vector3(6.1, PLATEAU_Y + 0.05, 4.3)
	add_child(rock1)
	var rock2 := InnAssets.make_prop("rock", 0.4)
	rock2.position = Vector3(-6.3, PLATEAU_Y, 4.8)
	add_child(rock2)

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

	_build_flower_field(Color("#f5f2e2"), 64)
	_build_flower_field(Color("#e88fb0"), 46)
	_build_flower_field(Color("#8c96dd"), 52)
	_build_reeds()
	_build_lilies()
	_build_grass()


func _flower_cluster_mesh(color: Color) -> ArrayMesh:
	var st := InnMesh.builder()
	for i in 3:
		var a := TAU * float(i) / 3.0
		var p := Vector3(cos(a) * 0.12, 0.0, sin(a) * 0.12)
		InnMesh.add_cyl(st, p + Vector3(0, 0.14, 0), 0.015, 0.28, Color("#5f8a3c"), 4)
		for j in 4:
			var b := TAU * float(j) / 4.0
			InnMesh.add_disc(st, p + Vector3(cos(b) * 0.055, 0.3, sin(b) * 0.055), 0.055, color, 6)
		InnMesh.add_disc(st, p + Vector3(0, 0.31, 0), 0.04, Color("#f2d06a"), 6)
	return InnMesh.finish(st)


func _build_flower_field(color: Color, count: int) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = count
	mm.mesh = _flower_cluster_mesh(color)
	for i in count:
		var a := _rng.randf_range(0.0, TAU)
		var r := _rng.randf_range(5.0, 6.4)
		var pos := Vector3(cos(a) * r, PLATEAU_Y + 0.005, sin(a) * r)
		var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * _rng.randf_range(0.75, 1.25))
		mm.set_instance_transform(i, Transform3D(basis, pos))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Flowers_%s" % color.to_html()
	mmi.multimesh = mm
	mmi.material_override = InnMesh.vc_material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _build_reeds() -> void:
	var st := InnMesh.builder()
	for i in 3:
		var a := TAU * float(i) / 3.0
		InnMesh.add_cone(st, Vector3(cos(a) * 0.08, 0.0, sin(a) * 0.08), 0.03, _rng.randf_range(0.5, 0.85), Color("#6f9a4d"), 5)
	InnMesh.add_cyl(st, Vector3(0, 0.15, 0), 0.02, 0.05, Color("#8a6a44"), 4)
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
	mmi.material_override = InnMesh.vc_material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _lily_pad_mesh() -> ArrayMesh:
	var st := InnMesh.builder()
	InnMesh.add_cyl(st, Vector3(0, 0.0, 0), 0.32, 0.03, Color("#4f8a46"), 9)
	InnMesh.add_box(st, Vector3(0.14, 0.02, 0), Vector3(0.22, 0.02, 0.08), Color("#6aa457"))
	return InnMesh.finish(st)


func _lotus_mesh(color: Color) -> ArrayMesh:
	var st := InnMesh.builder()
	for i in 6:
		var a := TAU * float(i) / 6.0
		InnMesh.add_disc(st, Vector3(cos(a) * 0.1, 0.1, sin(a) * 0.1), 0.085, color, 7)
	InnMesh.add_cyl(st, Vector3(0, 0.11, 0), 0.055, 0.04, Color("#f2d06a"), 8)
	return InnMesh.finish(st)


func _build_lilies() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = 52
	mm.mesh = _lily_pad_mesh()
	for i in 52:
		var a := _rng.randf_range(-PI * 0.15, PI * 1.15)
		var r := _rng.randf_range(7.5, 9.6)
		var pos := Vector3(cos(a) * r, 0.05, sin(a) * r)
		var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * _rng.randf_range(0.7, 1.25))
		mm.set_instance_transform(i, Transform3D(basis, pos))
	var pads := MultiMeshInstance3D.new()
	pads.name = "LilyPads"
	pads.multimesh = mm
	pads.material_override = InnMesh.vc_material()
	pads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pads)

	for color in [Color("#f5f2e2"), Color("#e88fb0")]:
		var fm := MultiMesh.new()
		fm.transform_format = MultiMesh.TRANSFORM_3D
		fm.instance_count = 20
		fm.mesh = _lotus_mesh(color)
		for i in 20:
			var a := _rng.randf_range(-PI * 0.1, PI * 1.1)
			var r := _rng.randf_range(7.6, 9.2)
			var pos := Vector3(cos(a) * r, 0.06, sin(a) * r)
			var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.3))
			fm.set_instance_transform(i, Transform3D(basis, pos))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Lotus_%s" % color.to_html()
		mmi.multimesh = fm
		mmi.material_override = InnMesh.vc_material()
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)

	# 夜晚发光的睡莲（参考视频夜湖的荧光感，抽象化为几朵发光花）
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
		mi.material_override = InnMesh.glow_material(Color("#8ff5ea"), 1.0)
		glow.add_child(mi)
		var halo := Sprite3D.new()
		halo.texture = InnMesh.radial_texture()
		halo.modulate = Color(0.55, 1.0, 0.95, 0.75)
		halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		halo.pixel_size = 0.006
		halo.scale = Vector3(1.3, 1.3, 1.3)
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
		InnMesh.add_cyl(st, Vector3(0, 0.8, 0), 0.05, 1.6, Color("#7a5230"), 6)
		InnMesh.add_box(st, Vector3(0, 1.55, 0), Vector3(0.3, 0.36, 0.3), Color("#4a3726"))
		InnMesh.add_box(st, Vector3(0, 1.56, 0), Vector3(0.22, 0.28, 0.22), Color("#ffcf6a"))
		InnMesh.add_roof(st, Vector3(0, 1.72, 0), Vector3(0.46, 0.18, 0.46), Color("#8a5a38"))
		var node := Node3D.new()
		node.name = "Lantern%d" % i
		node.position = spots[i]
		var mi := InnMesh.mesh_node(InnMesh.finish(st), "Post")
		node.add_child(mi)
		var halo := Sprite3D.new()
		halo.texture = InnMesh.radial_texture()
		halo.modulate = Color(1.0, 0.82, 0.45, 0.55)
		halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		halo.pixel_size = 0.007
		halo.scale = Vector3(1.5, 1.5, 1.5)
		halo.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		halo.position.y = 1.58
		node.add_child(halo)
		lantern_glows.append(halo)
		add_child(node)
		_add_static_cylinder(spots[i] + Vector3(0, 0.8, 0), 0.08, 1.6)


func _build_displays() -> void:
	var st := InnMesh.builder()
	# 西侧展示台
	InnMesh.add_box(st, Vector3(-1.55, PLATEAU_Y + 0.55, 2.75), Vector3(1.5, 0.1, 0.6), Color("#a8744a"))
	for x in [-0.6, 0.6]:
		for z in [-0.2, 0.2]:
			InnMesh.add_box(st, Vector3(-1.55 + x, PLATEAU_Y + 0.26, 2.75 + z), Vector3(0.08, 0.5, 0.08), Color("#7a5230"))
	InnMesh.add_box(st, Vector3(-1.55, PLATEAU_Y + 0.82, 2.75), Vector3(1.2, 0.06, 0.4), Color("#8a5a38"))
	InnMesh.add_cyl(st, Vector3(-1.9, PLATEAU_Y + 0.88, 2.75), 0.14, 0.03, Color("#f0e9d0"), 8)
	InnMesh.add_box(st, Vector3(-1.9, PLATEAU_Y + 0.93, 2.75), Vector3(0.16, 0.08, 0.16), Color("#e39a52"))
	InnMesh.add_cyl(st, Vector3(-1.2, PLATEAU_Y + 0.88, 2.75), 0.14, 0.03, Color("#f0e9d0"), 8)
	InnMesh.add_box(st, Vector3(-1.2, PLATEAU_Y + 0.93, 2.75), Vector3(0.16, 0.08, 0.16), Color("#5fb6c9"))
	# 东侧货架
	InnMesh.add_box(st, Vector3(3.0, PLATEAU_Y + 0.55, 0.9), Vector3(1.2, 0.1, 0.5), Color("#a8744a"))
	for x in [-0.45, 0.45]:
		for z in [-0.15, 0.15]:
			InnMesh.add_box(st, Vector3(3.0 + x, PLATEAU_Y + 0.26, 0.9 + z), Vector3(0.08, 0.5, 0.08), Color("#7a5230"))
	InnMesh.add_cyl(st, Vector3(2.7, PLATEAU_Y + 0.66, 0.9), 0.09, 0.24, Color("#8fbf5a"), 7)
	InnMesh.add_cyl(st, Vector3(3.15, PLATEAU_Y + 0.66, 0.9), 0.09, 0.24, Color("#d9553f"), 7)
	var display := InnMesh.mesh_node(InnMesh.finish(st), "Displays")
	add_child(display)
	_add_static_box(Vector3(-1.55, PLATEAU_Y + 0.4, 2.75), Vector3(1.6, 0.8, 0.7))
	_add_static_box(Vector3(3.0, PLATEAU_Y + 0.4, 0.9), Vector3(1.3, 0.8, 0.6))

	# 菜单牌
	var board := Node3D.new()
	board.name = "MenuBoard"
	board.position = Vector3(2.4, PLATEAU_Y, 2.15)
	board.rotation.y = -0.5
	var bst := InnMesh.builder()
	InnMesh.add_box(bst, Vector3(0, 0.55, 0), Vector3(0.7, 0.9, 0.06), Color("#7a5230"))
	InnMesh.add_box(bst, Vector3(0, 0.58, 0.04), Vector3(0.58, 0.72, 0.02), Color("#3c3c40"))
	for x in [-0.28, 0.28]:
		InnMesh.add_box(bst, Vector3(x, 0.12, 0.1), Vector3(0.06, 0.72, 0.06), Color("#7a5230"))
	var bmi := InnMesh.mesh_node(InnMesh.finish(bst), "Board")
	board.add_child(bmi)
	var lbl := Label3D.new()
	lbl.text = "今日菜单\n蔬菜汤\n香草烤鱼\n田园拼盘"
	lbl.font = InnAssets.ui_font()
	lbl.font_size = 30
	lbl.pixel_size = 0.0032
	lbl.outline_size = 8
	lbl.outline_modulate = Color("#1f1a12")
	lbl.modulate = Color("#f2e3c2")
	lbl.position = Vector3(0, 0.6, 0.06)
	board.add_child(lbl)
	add_child(board)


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
	var mesh_a := _tuft_mesh(Color("#5f9a3f"))
	var mesh_b := _tuft_mesh(Color("#7fb44c"))
	for pair in [[mesh_a, 150], [mesh_b, 150]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = int(pair[1])
		mm.mesh = pair[0]
		var placed := 0
		var guard := 0
		while placed < int(pair[1]) and guard < 4000:
			guard += 1
			var a := _rng.randf_range(0.0, TAU)
			var r := _rng.randf_range(2.9, 6.3)
			var pos := Vector3(cos(a) * r, PLATEAU_Y + 0.004, sin(a) * r)
			if Vector2(pos.x - 0.2, pos.z - 0.35).length() < 3.0:
				continue
			if pos.x > -5.5 and pos.x < -2.5 and pos.z > -0.1 and pos.z < 3.9:
				continue
			if pos.x > -4.9 and pos.x < 0.2 and pos.z > -4.7 and pos.z < -1.2:
				continue
			if Vector2(pos.x - 3.5, pos.z + 2.3).length() < 1.5:
				continue
			if Vector2(pos.x - 4.45, pos.z - 0.95).length() < 1.6:
				continue
			var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * _rng.randf_range(0.7, 1.3))
			mm.set_instance_transform(placed, Transform3D(basis, pos))
			placed += 1
		mm.instance_count = placed
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Grass"
		mmi.multimesh = mm
		mmi.material_override = InnMesh.vc_material()
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


func _tuft_mesh(color: Color) -> ArrayMesh:
	var st := InnMesh.builder()
	for i in 3:
		var a := TAU * float(i) / 3.0 + 0.3
		InnMesh.add_cone(st, Vector3(cos(a) * 0.07, 0.0, sin(a) * 0.07), 0.05, 0.34, color, 4)
	InnMesh.add_cone(st, Vector3(0, 0.0, 0), 0.05, 0.24, color.lightened(0.1), 4)
	return InnMesh.finish(st)


# ---------------------------------------------------------------- 状态

func set_daylight(t: float, day: int) -> void:
	if water_mat == null or sky_mat == null:
		return
	var dusk := smoothstep(0.55, 1.0, t) * 0.6
	var night := 0.0
	if day >= 2:
		night = smoothstep(0.5, 0.9, t)
	var top := _base_sky_top.lerp(_night_top, night).lerp(Color("#e8a37c"), dusk * 0.25)
	var horizon := _base_sky_horizon.lerp(_night_horizon, night)
	horizon = horizon.lerp(_dusk_horizon, dusk * 0.55 * (1.0 - night))
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = horizon
	sky_mat.ground_horizon_color = horizon
	water_mat.set_shader_parameter("night", night)
	var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.0025) * 0.06
	for i in lantern_glows.size():
		var halo := lantern_glows[i]
		var a := 0.25 + night * 0.6
		halo.modulate.a = a
		var s := (1.25 + night * 0.85) * pulse
		halo.scale = Vector3(s, s, s)
	for halo in window_glows:
		halo.modulate.a = night * 0.75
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
