extends SceneTree
## Headless 冒烟：场景/程序化资产、shader 编译、纯模型↔完整渲染、分层开关、日光时刻、重置、
## HUD 可见性、模式反复切换无节点泄漏。
## 用法：godot --headless --path . -s tools/smoke_forest_stream.gd
## 末行：FOREST_STREAM_SMOKE_OK

var checks := 0
var failures: Array[String] = []
var main


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(15)

	print("— 场景与程序化资产 —")
	_test_scene()
	print("— Shader 编译 —")
	_test_shaders()
	print("— 纯模型 / 完整渲染 —")
	_test_modes()
	print("— 分层效果 —")
	await _test_layers()
	print("— 日光时刻 —")
	await _test_time()
	print("— 重置与 HUD —")
	await _test_reset_hud()
	print("— 模式切换无泄漏 —")
	await _test_cleanup()

	print("checks=%d failures=%d" % [checks, failures.size()])
	if failures.is_empty():
		print("FOREST_STREAM_SMOKE_OK")
		quit(0)
	else:
		for failure in failures:
			printerr("FAIL " + failure)
		quit(1)


func _check(condition: bool, message: String) -> void:
	checks += 1
	if condition:
		print("PASS  " + message)
	else:
		failures.append(message)
		printerr("FAIL  " + message)


func _wait(frames: int) -> void:
	for _i in range(frames):
		await process_frame


func _count_named(root_node: Node, prefix: String) -> int:
	var count := 0
	for child in root_node.get_children():
		if String(child.name).begins_with(prefix):
			count += 1
	return count


func _test_scene() -> void:
	var w = main.world
	_check(w != null, "世界构建器存在")
	_check(w.ground != null and w.ground.mesh != null, "地形 MeshInstance 已生成")
	_check(w.water != null and w.water.mesh != null, "水面 MeshInstance 已生成")
	_check(w.caustics != null, "河床焦散层存在")
	_check(w.bridge != null, "木桥 MeshInstance 存在")
	_check(w.shadow_canopy != null and w.shadow_canopy.layers == 2, "叶隙投影层在 layer 2（只投影）")
	_check(w.grass_multimesh != null and w.grass_count >= 2000, "草叶 MultiMesh ≥2000")
	_check(w.tree_count >= 20, "树数量 ≥20（含远景树）")
	_check(w.rock_count == 26, "石头实例 =26")
	_check(w.mushroom_count == 15, "蘑菇 =15")
	_check(_count_named(w, "OverheadCanopy") == 3, "3 组画面上缘框景树冠")
	_check(_count_named(w, "SparseDappleCaster") == 3, "3 组只投影的桥头叶隙树冠")
	_check(w.water_material != null and w.water_material.shader != null \
		and w.water_material.shader.resource_path.ends_with("water.gdshader"), "水面 ShaderMaterial = water.gdshader")
	_check(w.caustics_material != null and w.caustics_material.shader != null, "焦散 ShaderMaterial 已加载")
	_check(main.rig != null and main.rig.camera != null and main.rig.camera.current, "相机已 current")
	_check(main.rig.camera.fov == 36.0, "相机 FOV = 36")
	_check(main.rig.camera.cull_mask == 1, "相机只渲染 layer 1")
	_check(main.sun != null and main.sun.shadow_enabled, "太阳 DirectionalLight3D 阴影开启")
	_check(main.sun.shadow_caster_mask == 3, "太阳阴影 caster mask 含 layer 2")
	_check(main.world_env != null and main.world_env.environment == main.full_env, "WorldEnvironment 初始为完整渲染环境")
	_check(main.full_env.fog_enabled, "深度雾已开启")
	_check(main.fx != null and main.fx.fire_group != null, "火堆 FX 组存在")
	_check(main.fx.embers != null and main.fx.smoke != null, "余烬/烟粒子存在")
	_check(main.fx.dust != null and main.fx.dust.amount >= 60, "风动光尘粒子存在")
	_check(main.fx.beams != null and main.fx.beams.mesh != null, "伪光束 Mesh 存在")
	_check(main.fx.fog_cards != null, "雾片 Mesh 存在")
	_check(main.post != null and main.post.material != null and main.post.material.shader != null, "后处理 Shader 存在")
	_check(main.hud != null and main.hud.title_label.text.contains("溪湾"), "HUD 标题已构建")
	_check(main.hud.checkboxes.size() == 6, "HUD 6 个分层开关")
	_check(main.render_mode_full, "默认模式 = 完整渲染")


func _test_shaders() -> void:
	var paths := _find_shaders("res://shaders")
	var compiled := 0
	for path in paths:
		var shader := load(path) as Shader
		if shader == null:
			failures.append("shader 加载失败: " + path)
			continue
		var uniforms := shader.get_shader_uniform_list()
		compiled += 1
		print("COMPILED ", path, " uniforms=", uniforms.size())
	_check(compiled == paths.size() and compiled >= 10, "全部 %d 个 .gdshader 编译成功" % compiled)


func _find_shaders(dir: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() == "gdshader":
			found.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		if not sub.begins_with("."):
			found.append_array(_find_shaders(dir.path_join(sub)))
	return found


func _test_modes() -> void:
	var w = main.world
	main.demo_set_mode(true)
	_check(main.world_env.environment == main.full_env and main.post.visible, "完整渲染环境 + 后处理可见")
	_check(main.sun.shadow_enabled, "完整渲染太阳阴影开启")
	_check(w.water.visible and w.caustics.visible, "完整渲染溪水 + 焦散可见")
	_check(main.fx.fire_group.visible, "完整渲染火堆可见")
	_check(main.hud.mode_button.text.contains("完整"), "HUD 徽标 = 完整渲染")

	main.demo_set_mode(false)
	_check(main.world_env.environment == main.clay_env, "纯模型环境 = 陶土环境")
	_check(not main.post.visible, "纯模型后处理隐藏（无 DOF/调色）")
	_check(not main.sun.shadow_enabled, "纯模型太阳阴影关闭")
	_check(w.clay_active and w.ground.material_override == main.clay_material, "纯模型材质覆盖生效")
	_check(not w.water.visible and not w.caustics.visible, "纯模型溪水/焦散隐藏")
	_check(not main.fx.fire_group.visible and not main.fx.dust.visible \
		and not main.fx.beams.visible and not main.fx.fog_cards.visible, "纯模型火/尘/光束/雾片隐藏")
	_check(main.hud.mode_button.text.contains("纯模型"), "HUD 徽标 = 纯模型")
	_check(main.hud.layers_note.visible, "纯模型 HUD 提示分层暂停")
	_check(main.hud.checkboxes["fog"].disabled, "纯模型分层开关禁用")

	# 在纯模型下切换分层状态，仅记录，效果仍隐藏
	main.demo_set_layer("water", false)
	_check(not w.water.visible and main.layer_state["water"] == false, "纯模型下水开关只更新状态，不显示水面")
	main.demo_set_layer("water", true)

	main.demo_set_mode(true)
	_check(main.world_env.environment == main.full_env and main.post.visible, "切回完整渲染恢复环境/后处理")
	_check(main.sun.shadow_enabled and not w.clay_active and w.ground.material_override == null, "切回完整渲染恢复阴影/材质")
	_check(main.hud.checkboxes["fog"].disabled == false, "切回完整渲染启用分层开关")


func _test_layers() -> void:
	main.demo_set_mode(true)
	var w = main.world
	var fx = main.fx
	# 先全部打开
	main.demo_set_layers_all(true)
	_check(w.water.visible and main.full_env.fog_enabled, "全部分层默认开启")
	for key in ["fog", "beams", "dof", "water", "fire", "dust"]:
		main.demo_set_layer(key, false)
		await _wait(1)
		match key:
			"fog":
				_check(not main.full_env.fog_enabled and not fx.fog_cards.visible, "雾关闭 → env fog + 雾片隐藏")
			"beams":
				_check(not fx.beams.visible, "光束关闭 → 光束 Mesh 隐藏")
			"dof":
				_check(is_zero_approx(float(main.post.material.get_shader_parameter("dof_amount"))), "DOF 关闭 → dof_amount=0")
			"water":
				_check(not w.water.visible and not w.caustics.visible, "水关闭 → 水面/焦散隐藏")
			"fire":
				_check(not fx.fire_group.visible, "火关闭 → 火苗/光/粒子隐藏")
			"dust":
				_check(not fx.dust.visible, "风尘关闭 → 光尘粒子隐藏")
		main.demo_set_layer(key, true)
		await _wait(1)
	_check(w.water.visible and w.caustics.visible and fx.fire_group.visible \
		and fx.dust.visible and fx.beams.visible and fx.fog_cards.visible and main.full_env.fog_enabled,
		"六层重新开启后全部恢复")
	_check(is_equal_approx(float(main.post.material.get_shader_parameter("dof_amount")), 1.0), "DOF 恢复 dof_amount=1")


func _test_time() -> void:
	main.demo_set_mode(true)
	main.demo_set_time(9.0)
	await _wait(2)
	var morning_dir: Vector3 = main.sun_dir
	_check(is_equal_approx(main.time_hours, 9.0), "日光参数 = 09:00")
	_check(main.hud.sun_value.text == "09:00", "HUD 时间文本 = 09:00")
	main.demo_set_time(17.5)
	await _wait(2)
	var evening_dir: Vector3 = main.sun_dir
	_check(is_equal_approx(main.time_hours, 17.5), "日光参数 = 17:30")
	_check(main.hud.sun_value.text == "17:30", "HUD 时间文本 = 17:30")
	_check(morning_dir.distance_to(evening_dir) > 0.05, "太阳方向随时刻变化")
	_check(main.world.water_material.get_shader_parameter("sun_dir") != null, "水面 sun_dir uniform 已写入")
	_check(main.fx.beams.mesh != null, "光束几何随太阳方向重建")
	main.demo_set_time(15.5)


func _test_reset_hud() -> void:
	main.demo_set_mode(false)
	main.demo_set_layers_all(false)
	main.demo_set_time(9.0)
	main.demo_set_view(60.0, 40.0, 15.0, Vector3(5, 5, 5))
	main.demo_set_hud_visible(false)
	main.demo_set_overlay("测试覆盖层", true)
	await _wait(3)
	_check(main.demo_label.visible and main.demo_label.text == "测试覆盖层", "演示覆盖层可显示/写文本")
	main.reset_demo()
	await _wait(5)
	var st: Dictionary = main.demo_get_state()
	_check(bool(st["full"]), "重置 → 完整渲染")
	_check(bool(st["layers"]["fog"]) and bool(st["layers"]["water"]) and bool(st["layers"]["fire"]) \
		and bool(st["layers"]["dust"]) and bool(st["layers"]["beams"]) and bool(st["layers"]["dof"]), "重置 → 六层全开")
	_check(is_equal_approx(float(st["time"]), 15.5), "重置 → 默认日光 15:30")
	var cam: Dictionary = st["camera"]
	_check(is_equal_approx(float(cam["yaw"]), 33.0), "重置 → 相机默认 yaw")
	_check(is_equal_approx(float(cam["pitch"]), 25.0), "重置 → 相机默认 pitch")
	_check(main.hud.root_control.visible, "重置 → HUD 可见")
	_check(main.demo_label.visible, "演示覆盖层保持单独控制")
	main.demo_set_overlay("", false)
	_check(not main.demo_label.visible, "演示覆盖层可隐藏")


func _test_cleanup() -> void:
	var world_children: int = main.world.get_child_count()
	var fx_children: int = main.fx.get_child_count()
	var node_before := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	for i in 4:
		main.demo_set_mode(false)
		await _wait(1)
		main.demo_set_mode(true)
		await _wait(1)
	_check(main.world.get_child_count() == world_children, "模式 4 次切换后 world 子节点数不变")
	_check(main.fx.get_child_count() == fx_children, "模式 4 次切换后 FX 子节点数不变")
	var node_after := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	_check(node_after <= node_before + 4, "模式切换无节点泄漏（%d → %d）" % [node_before, node_after])
	main.queue_free()
	await _wait(3)
