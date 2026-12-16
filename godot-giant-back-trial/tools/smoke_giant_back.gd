extends SceneTree
# 《眠岳脊行》headless smoke：场景加载 / 节点计数 / 地形与碰撞 / 贴图资产 / shader 编译 /
# 角色移动与动画 / 相机 / 迭代预设 / 概念 grade / 图层开关 / UI。
# 用法：godot --headless --path godot-giant-back-trial -s tools/smoke_giant_back.gd
# 末行：GIANT_BACK_SMOKE_OK checks=N failures=0（或 FAIL + 非 0 退出）。

var _checks := 0
var _failures: Array[String] = []
var _scene


func _initialize() -> void:
	Engine.max_fps = 0
	OS.low_processor_usage_mode_sleep_usec = 0
	call_deferred("_run")


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(msg)
		printerr("FAIL  " + msg)


func _wait_physics(n: int) -> void:
	for i in n:
		await physics_frame


func _wait_frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	_scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(_scene)
	await _wait_frames(4)
	await _wait_physics(30)

	print("— 基础 —")
	_test_base()
	print("— 场景计数 —")
	_test_counts()
	print("— 地形 / 碰撞 —")
	_test_terrain()
	print("— 贴图 / 材质 / shader —")
	_test_assets()
	print("— 角色移动 / 动画 —")
	await _test_player()
	print("— 相机 —")
	await _test_cameras()
	print("— 迭代预设 / 概念 grade —")
	_test_iterations()
	print("— 图层开关 / UI —")
	_test_layers_ui()
	# 复位
	_scene.apply_iteration(2)
	_scene.set_camera("follow", true)
	_scene.set_ui_visible(true)
	_scene.player.reset_to(Vector3(0.45, 0.35, 5.85))

	print("checks=%d failures=%d" % [_checks, _failures.size()])
	if _failures.is_empty():
		print("GIANT_BACK_SMOKE_OK checks=%d failures=0" % _checks)
		quit(0)
	else:
		for f in _failures:
			printerr("FAIL " + f)
		quit(1)


func _test_base() -> void:
	var st: Dictionary = _scene.get_state()
	_check(str(st["method"]) == "gl_compatibility", "渲染器 = gl_compatibility")
	_check(_scene.world != null, "World 节点存在")
	_check(_scene.player != null, "Player 节点存在")
	_check(_scene.cam != null and _scene.cam.current, "Camera3D 存在且 current")
	_check(_scene.env != null and _scene.env.background_mode == Environment.BG_SKY, "Environment 使用 sky 背景")
	_check(_scene.env.glow_enabled, "Environment glow 开启（GL 可用）")
	_check(_scene.env.ambient_light_source == Environment.AMBIENT_SOURCE_DISABLED, "Environment 环境光关闭（自算光照）")
	_check(_scene.sky_mat != null and _scene.sky_mat.shader != null, "sky shader 材质存在")
	_check(_scene.grade_mat != null and _scene.grade_rect != null, "屏幕后处理层存在")
	_check(_scene.autoplay == false, "默认非 autoplay")


func _test_counts() -> void:
	var w = _scene.world
	_check(w.terrain_tris == 12768, "地形三角数 = 12768（84×76×2）")
	_check(w.terrain_mesh.get_surface_count() == 1, "地形 1 个 surface")
	_check(w.rib_count == 8, "骨廊肋数 = 8（3 拱 + 5 侧肋）")
	_check(w.tree_nodes.size() == 10, "复用树 = 10")
	_check(w.rock_nodes.size() == 12, "复用岩石 = 12")
	_check(w.bush_nodes.size() == 6, "复用灌木 = 6")
	_check(w.plank_count == 22, "栈道木板 = 22")
	_check(w.post_count == 14, "栈道木桩 = 14")
	_check(w.leaf_red_mm.multimesh.instance_count == 64, "红叶卡实例 = 64")
	_check(w.leaf_green_mm.multimesh.instance_count == 56, "青叶卡实例 = 56")
	_check(w.star_mm.multimesh.instance_count == 150, "眠光点实例 = 150")
	_check(w.fire_group.size() == 5, "火塘可见组 = 5（外焰/内焰/光晕/光池/灯）")
	_check(w.campfire != null and w.waterfall_mi != null and w.cloud_mi != null, "火塘/瀑布/云海节点存在")
	_check(w.point_light_canonical >= 1, "保留规范 OmniLight3D（换机复测入口）")
	_check(w._foliage_cache.size() > 0, "复用植被材质已替换为自算光照")
	_check(w.lit_mats.size() >= 5, "自算光照材质已注册（>=5）")
	_check(_scene.get_state()["mesh_instances"] >= 25, "场景 MeshInstance3D 数量 >= 25")


func _test_terrain() -> void:
	var w = _scene.world
	_check(absf(w.height_at(0.0, 0.0)) < 0.2, "走廊中心高度接近 0")
	_check(absf(w.height_at(0.4, -5.0)) < 0.2, "栈道处走廊高度接近 0")
	_check(w.height_at(7.0, 0.0) > 2.0, "峡谷壁隆起（x=7 高度 > 2）")
	_check(w.height_at(0.0, -14.0) < -3.0, "背缘断崖下切（z=-14 高度 < -3）")
	# 碰撞：向下射线命中 TerrainBody，且玩家落地
	var body = w.get_node_or_null("TerrainBody")
	_check(body != null and body is StaticBody3D, "TerrainBody StaticBody3D 存在")
	var space: PhysicsDirectSpaceState3D = _scene.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(0.45, 3.0, 5.85), Vector3(0.45, -3.0, 5.85))
	q.exclude = [_scene.player.get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	_check(hit.size() > 0 and hit.get("collider") == body, "射线命中地形碰撞体")
	var p: Vector3 = _scene.player.global_position
	_check(p.y > -0.3 and p.y < 0.4, "玩家落在地面（y 在 -0.3..0.4）")
	_check(absf(p.z - 5.85) < 1.0, "玩家初始位置在火塘起点附近")


func _test_assets() -> void:
	var base := "res://assets/textures/"
	for f in ["moss_path.png", "canyon_rock.png", "ancient_bark.png", "waterfall.png", "cloud_sea.png",
			"leaf_card_red.png", "leaf_card_green.png", "moss_path_v2.png", "canyon_rock_v2.png"]:
		_check(FileAccess.file_exists(base + f), "贴图文件存在 " + f)
	for f in ["moss_path.png", "canyon_rock.png", "moss_path_v2.png", "canyon_rock_v2.png"]:
		var img := Image.new()
		var err: int = img.load(ProjectSettings.globalize_path(base + f))
		_check(err == OK and img.get_width() == 512 and img.get_height() == 512, "贴图 512² " + f)
	for f in ["leaf_card_red.png", "leaf_card_green.png"]:
		var img2 := Image.new()
		var err2: int = img2.load(ProjectSettings.globalize_path(base + f))
		_check(err2 == OK and img2.get_width() == 256 and img2.detect_alpha() != Image.ALPHA_NONE, "叶卡 256² 且带 alpha " + f)
	# shader 编译（headless dummy 渲染器仍跑编译）
	var shaders_ok := true
	var shader_list: Array = [_scene.sky_mat, _scene.grade_mat]
	for m in _scene.world.lit_mats:
		shader_list.append(m)
	for m in _scene.world.fog_mats:
		if not shader_list.has(m):
			shader_list.append(m)
	for sm in shader_list:
		var sh: Shader = sm.shader
		if sh == null or sh.get_shader_uniform_list().is_empty():
			shaders_ok = false
	_check(shaders_ok, "全部 world/sky/post shader 可编译（%d 个材质）" % shader_list.size())
	var w = _scene.world
	_check(w.terrain_mat.get_shader_parameter("tex_moss") != null, "地形材质已绑定苔藓贴图")
	_check(w.terrain_mat.get_shader_parameter("tex_rock") != null, "地形材质已绑定岩壁贴图")
	_check(w.wood_mat.get_shader_parameter("albedo_tex") != null, "栈道木材质已绑定树皮贴图")
	_check(w.leaf_red_mat.get_shader_parameter("card_tex") != null, "红叶卡材质已绑定贴图")
	_check(w.waterfall_mat.get_shader_parameter("flow_tex") != null, "瀑布材质已绑定水流贴图")
	_check(w.cloud_mat.get_shader_parameter("cloud_tex") != null, "云海材质已绑定云海贴图")
	_check(float(w.waterfall_mat.get_shader_parameter("scroll_speed")) > 0.0, "瀑布 UV 滚动速度 > 0")
	_check(float(w.leaf_red_mat.get_shader_parameter("sway")) > 0.0, "叶卡风摆 > 0")


func _test_player() -> void:
	var p = _scene.player
	_check(p.fallback_used == false, "主角使用复用 GLB（未走程序化回退）")
	_check(p.anim != null, "AnimationPlayer 存在")
	for n in ["Idle", "Walking_A", "Running_A"]:
		_check(p.anim_names.has(n), "动画存在 " + n)
	_check(p.current_anim == "Idle", "初始动画 = Idle")
	_check(p.find_child("LanternCore", true, false) != null, "提灯微光节点存在")
	# 前进
	var z0: float = p.global_position.z
	Input.action_press("move_forward")
	await _wait_physics(50)
	_check(p.global_position.z < z0 - 0.5, "按 W 前进（z 减小 > 0.5）")
	_check(p.current_anim == "Walking_A", "前进时切到 Walking_A")
	_check(p.pivot.rotation.y > 2.5 or p.pivot.rotation.y < -2.5, "角色朝 -Z（朝向随移动）")
	# 奔跑
	Input.action_press("run")
	await _wait_physics(25)
	_check(p.current_anim == "Running_A", "按 Shift 时切到 Running_A")
	Input.action_release("run")
	Input.action_release("move_forward")
	await _wait_physics(40)
	_check(p.current_anim == "Idle", "松开后回到 Idle")
	# 相机跟随
	_scene.set_camera("follow", true)
	await _wait_frames(2)
	var dx: float = _scene.cam.position.x - (p.global_position.x + 0.85)
	var dz: float = _scene.cam.position.z - (p.global_position.z + 4.1)
	_check(absf(dx) < 0.2 and absf(dz) < 0.2, "跟随相机相对主角偏移正确")


func _test_cameras() -> void:
	for name in ["fire", "ribs", "wide", "ledge"]:
		_scene.set_camera(name, true)
		await _wait_frames(2)
		var d: Dictionary = _scene.CAM_DEFS[name]
		var want: Vector3 = d["pos"]
		_check(_scene.cam.position.distance_to(want) < 0.05, "机位 %s 位置正确" % name)
	_scene.set_camera("follow", true)
	await _wait_frames(2)
	_check(_scene.cam_mode == "follow", "切回 follow 机位")


func _test_iterations() -> void:
	var w = _scene.world
	_scene.apply_iteration(1)
	_check(_scene.iteration == 1, "apply_iteration(1)")
	_check(bool(w.layers["textures"]) and bool(w.layers["leaf_cards"]), "r01：贴图/叶卡开启")
	_check(absf(w.fog_density_base - 0.023) < 0.0001, "r01：雾密度 0.023")
	_check(w.leaf_red_mm.multimesh.visible_instance_count == 44, "r01：红叶卡可见 44")
	_check(w.leaf_green_mm.multimesh.visible_instance_count == 34, "r01：青叶卡可见 34")
	_check(w.star_mm.multimesh.visible_instance_count == 110, "r01：眠光点可见 110")
	_check(w.terrain_mat.get_shader_parameter("tex_moss") == load("res://assets/textures/moss_path.png"), "r01：使用 v1 苔藓贴图")

	_scene.apply_iteration(2)
	_check(_scene.iteration == 2, "apply_iteration(2)")
	_check(absf(w.fog_density_base - 0.016) < 0.0001, "r02：雾密度 0.016")
	_check(w.leaf_red_mm.multimesh.visible_instance_count == 64, "r02：红叶卡可见 64")
	_check(w.leaf_green_mm.multimesh.visible_instance_count == 56, "r02：青叶卡可见 56")
	_check(w.star_mm.multimesh.visible_instance_count == 150, "r02：眠光点可见 150")
	_check(w.terrain_mat.get_shader_parameter("tex_moss") == load("res://assets/textures/moss_path_v2.png"), "r02：使用 v2 苔藓贴图")
	_check(w.terrain_mat.get_shader_parameter("tex_rock") == load("res://assets/textures/canyon_rock_v2.png"), "r02：使用 v2 岩壁贴图")
	_check(float(w.rib_mat.get_shader_parameter("emission_boost")) > 0.05, "r02：骨廊有提亮 emission")
	_check(absf(float(w.terrain_mat.get_shader_parameter("uv_scale")) - 0.24) < 0.001, "r02：地形 UV 缩放 0.24")

	_scene.apply_iteration(0)
	_check(_scene.iteration == 0, "apply_iteration(0) blockout")
	_check(not bool(w.layers["textures"]) and not bool(w.layers["leaf_cards"]) and not bool(w.layers["stars"]), "r00：贴图/叶卡/星点关闭")
	_check(w.leaf_red_mm.multimesh.visible_instance_count == 0, "r00：叶卡可见 0")
	_check(w.star_mm.multimesh.visible_instance_count == 0, "r00：星点可见 0")

	_scene.apply_grade("A")
	var a_top: Color = _scene.sky_mat.get_shader_parameter("top_color")
	_check(_scene.grade == "A" and not bool(w.layers["stars"]), "grade A：晴昼，无星点")
	_check(not bool(w.layers["textures"]), "grade：blockout 上用光照 grade（无贴图）")
	_scene.apply_grade("C")
	var c_top: Color = _scene.sky_mat.get_shader_parameter("top_color")
	_check(_scene.grade == "C" and not a_top.is_equal_approx(c_top), "grade C：暮色天空不同于 A")
	_scene.apply_grade("B")
	var b_top: Color = _scene.sky_mat.get_shader_parameter("top_color")
	_check(_scene.grade == "B" and not b_top.is_equal_approx(c_top), "grade B：夜蓝天空不同于 C")
	_check(bool(w.layers["stars"]), "grade B：星点开启")


func _test_layers_ui() -> void:
	var w = _scene.world
	_scene.apply_iteration(2)
	# 贴图开关
	_scene.set_layer("textures", false)
	_check(float(w.terrain_mat.get_shader_parameter("use_texture")) == 0.0, "图层 textures 关：地形 use_texture=0")
	_check(float(w.wood_mat.get_shader_parameter("use_texture")) == 0.0, "图层 textures 关：木材质 use_texture=0")
	_scene.set_layer("textures", true)
	_check(float(w.terrain_mat.get_shader_parameter("use_texture")) == 1.0, "图层 textures 开：恢复 1")
	# 雾开关
	_scene.set_layer("fog", false)
	_check(float(w.terrain_mat.get_shader_parameter("fog_density")) == 0.0, "图层 fog 关：雾密度 0")
	_scene.set_layer("fog", true)
	_check(absf(float(w.terrain_mat.get_shader_parameter("fog_density")) - 0.016) < 0.0001, "图层 fog 开：恢复 0.016")
	# 叶卡 / 星点 / 火塘 / 云海 / 瀑布
	_scene.set_layer("leaf_cards", false)
	_check(not w.leaf_red_mm.visible and not w.leaf_green_mm.visible, "图层 leaf_cards 关")
	_scene.set_layer("leaf_cards", true)
	_check(w.leaf_red_mm.visible and w.leaf_green_mm.visible, "图层 leaf_cards 开")
	_scene.set_layer("stars", false)
	_check(not w.star_mm.visible, "图层 stars 关")
	_scene.set_layer("stars", true)
	_check(w.star_mm.visible, "图层 stars 开")
	_scene.set_layer("fire", false)
	_check(not w.fire_group[0].visible, "图层 fire 关")
	_scene.set_layer("fire", true)
	_check(w.fire_group[0].visible, "图层 fire 开")
	_scene.set_layer("cloud", false)
	_check(not w.cloud_mi.visible, "图层 cloud 关")
	_scene.set_layer("cloud", true)
	_check(w.cloud_mi.visible, "图层 cloud 开")
	_scene.set_layer("waterfall", false)
	_check(not w.waterfall_mi.visible, "图层 waterfall 关")
	_scene.set_layer("waterfall", true)
	_check(w.waterfall_mi.visible, "图层 waterfall 开")
	# 后处理层
	_scene.set_layer("post", false)
	_check(_scene.grade_rect.visible == false, "图层 post 关")
	_scene.set_layer("post", true)
	_check(_scene.grade_rect.visible == true, "图层 post 开")
	# UI
	var st: Dictionary = _scene.get_state()
	_check(_scene.ui_layer != null and _scene.ui_cam_label != null, "HUD 层与机位标签存在")
	_check(_scene.ui_cam_label.text.contains("迭代 02/02"), "HUD 机位标签显示迭代进度")
	_scene.toggle_ui()
	_check(not _scene.ui_layer.visible, "toggle_ui 隐藏 UI")
	_scene.toggle_ui()
	_check(_scene.ui_layer.visible, "toggle_ui 恢复 UI")
	_check(st["iteration"] == 2, "get_state 返回 iteration=2")
	# 输入映射
	_check(InputMap.has_action("move_forward") and InputMap.has_action("run"), "输入动作已注册（WASD/Shift）")
