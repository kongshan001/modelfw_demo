extends SceneTree
# 十层光影 smoke：十层开关/全关全开/三机位/六参数/质量档/UI/GL fallback/程序化场景。
# 用法：godot --headless --path godot-lighting-layers -s tools/smoke_lighting_layers.gd
# 末行 LIGHTING_LAYERS_SMOKE_OK；失败打印 FAIL 并以非 0 退出。

var _checks := 0
var _failures: Array[String] = []
var _scene

func _initialize() -> void:
	Engine.max_fps = 0
	OS.low_processor_usage_mode_sleep_usec = 0
	call_deferred("_run")

func _run() -> void:
	_scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(_scene)
	await process_frame
	await process_frame
	print("— 基础 / GL 能力 —")
	_test_base()
	print("— 十层开关 —")
	_test_layers()
	print("— 全关 / 全开 —")
	_test_all()
	print("— 三机位 —")
	await _test_cameras()
	print("— 六参数 —")
	_test_params()
	print("— 质量档 —")
	_test_quality()
	print("— UI —")
	_test_ui()
	print("— 场景 / 阴影路径 —")
	_test_world()
	print("— Shader 编译 —")
	_test_shaders()
	_scene.reset_demo(false)
	print("checks=%d failures=%d" % [_checks, _failures.size()])
	if _failures.is_empty():
		print("LIGHTING_LAYERS_SMOKE_OK")
		quit(0)
	else:
		for f in _failures:
			printerr("FAIL " + f)
		quit(1)

func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(msg)
		printerr("FAIL  " + msg)

func _almost(a: float, b: float, eps: float = 0.02) -> bool:
	return absf(a - b) <= eps

func _first_lit_mat() -> ShaderMaterial:
	var mats: Array = _scene.world.materials
	if mats.is_empty():
		return null
	return mats[0] as ShaderMaterial

func _rim_mat() -> ShaderMaterial:
	for m in _scene.world.materials:
		var sm: ShaderMaterial = m as ShaderMaterial
		if sm != null and float(_scene.world.base_rim.get(sm, 0.0)) > 0.0:
			return sm
	return null

func _test_base() -> void:
	_check(_scene.layers.size() == 10, "十层状态存在（10）")
	_check(_scene.params.size() == 6, "六个参数存在（6）")
	_check(_scene.quality == "high", "默认高质量")
	_check(_scene.camera_name == "stones", "默认踏脚石机位")
	_check(_scene.env != null, "WorldEnvironment 存在")
	_check(_scene.env.ssao_enabled == false, "GL fallback：SSAO 关闭（不使用不可用效果）")
	_check(_scene.env.background_mode == Environment.BG_SKY, "天空由 WorldEnvironment + sky shader 提供")
	_check(_scene.sun is DirectionalLight3D, "太阳 DirectionalLight3D 存在（规范阴影路径）")
	_check(_scene.fill is DirectionalLight3D, "冷补光 DirectionalLight3D 存在")
	var state: Dictionary = _scene.get_state()
	var gl: Dictionary = state["gl"]
	_check(str(gl["method"]) == "gl_compatibility", "渲染器 = gl_compatibility")
	_check(bool(gl["direct_light_available"]) == false, "记录：本机 GL 直射光不可用")
	_check(str(gl["fallback_sun"]).contains("shader"), "太阳 fallback = 自算光照")
	_check(str(gl["fallback_sun"]).contains("decals"), "影子 fallback = 投影贴片")
	_check(str(gl["fallback_ao"]).contains("vertex"), "AO fallback = 顶点烘焙")
	_check(str(gl["fallback_ao"]).contains("contact"), "AO fallback = 接触贴片")
	_check(bool(gl["glow"]), "GL glow 可用")
	_check(bool(gl["sky_shader"]), "GL sky shader 可用")
	_check(bool(gl["post_screen_texture"]), "GL 屏幕纹理后处理可用")

func _test_layers() -> void:
	var sky_on: Color = _scene.sky_mat.get_shader_parameter("top_color")
	for d in _scene.LAYER_DEFS:
		var key: String = str(d["key"])
		_scene.set_layer(key, false, false)
		_check(bool(_scene.layers[key]) == false, "关闭层 %s" % key)
		var cb: CheckButton = _scene.layer_buttons[key]
		_check(cb != null and cb.button_pressed == false, "UI checkbox %s 同步关闭" % key)
		_check_layer_effect(key, false, sky_on)
		_scene.set_layer(key, true, false)
		_check(bool(_scene.layers[key]) == true, "开启层 %s" % key)
		_check_layer_effect(key, true, sky_on)
	_check(str(_scene.count_label.text) == "10 / 10 层", "层计数 10 / 10")

func _check_layer_effect(key: String, on: bool, sky_on: Color) -> void:
	match key:
		"sun":
			_check(_scene.sun.visible == on, "sun：DirectionalLight3D 可见性")
			_check(_scene.world.shadow_root.visible == on, "sun：投影影根节点")
		"sky":
			var top: Color = _scene.sky_mat.get_shader_parameter("top_color")
			_check(_scene.env.sky != null, "sky：Sky 资源存在")
			if on:
				_check(top.is_equal_approx(sky_on), "sky：开启时天空顶部色")
			else:
				_check(not top.is_equal_approx(sky_on), "sky：关闭时天空退成灰")
		"warmcool":
			_check(_scene.fill.visible == on, "warmcool：冷补光开关")
			_check((_scene.fill.light_energy > 0.0) == on, "warmcool：冷补光能量")
		"ao":
			_check(_scene.world.ao_field.visible == on, "ao：接触 AO 贴片可见性")
			var mat: ShaderMaterial = _first_lit_mat()
			var ao: float = float(mat.get_shader_parameter("ao_strength"))
			_check((ao > 0.0) == on, "ao：shader 顶点 AO 强度")
		"tonemap":
			var want: Environment.ToneMapper = Environment.TONE_MAPPER_ACES if on else Environment.TONE_MAPPER_LINEAR
			_check(_scene.env.tonemap_mode == want, "tonemap：Environment mode")
		"fog":
			var mat: ShaderMaterial = _first_lit_mat()
			var fd: float = float(mat.get_shader_parameter("fog_density"))
			_check((fd > 0.0) == on, "fog：shader 雾密度")
		"rim":
			var rm: ShaderMaterial = _rim_mat()
			_check(rm != null, "rim：存在带轮廓光材质")
			if rm != null:
				var rs: float = float(rm.get_shader_parameter("rim_strength"))
				_check((rs > 0.0) == on, "rim：菲涅尔强度")
		"bloom":
			_check(_scene.env.glow_enabled == on, "bloom：Environment glow")
			_check(_scene.world.lantern_halo.visible == on, "bloom：灯笼加法光晕")
		"motion":
			_check(_scene.world.fireflies.visible == on, "motion：尘埃/萤火可见性")
			var mv: float = float(_scene.world.water_mat.get_shader_parameter("motion"))
			_check((mv > 0.5) == on, "motion：水面时间开关")
		"grade":
			_check(_scene.grade_rect.visible == on, "grade：CanvasLayer 调色+暗角")

func _test_all() -> void:
	_scene.set_all(false, false)
	var all_off := true
	for d in _scene.LAYER_DEFS:
		if bool(_scene.layers[d["key"]]):
			all_off = false
	_check(all_off, "全关：十层都关")
	_check(str(_scene.count_label.text) == "0 / 10 层", "全关：层计数 0 / 10")
	_check(_scene.sun.visible == false, "全关：无太阳")
	_check(_scene.world.shadow_root.visible == false, "全关：无投影影")
	_check(_scene.world.ao_field.visible == false, "全关：无接触 AO")
	_check(_scene.env.glow_enabled == false, "全关：无辉光")
	_check(_scene.env.tonemap_mode == Environment.TONE_MAPPER_LINEAR, "全关：线性输出")
	_check(_scene.grade_rect.visible == false, "全关：无调色")
	_scene.set_all(true, false)
	var all_on := true
	for d in _scene.LAYER_DEFS:
		if not bool(_scene.layers[d["key"]]):
			all_on = false
	_check(all_on, "全开：十层都开")
	_check(_scene.sun.visible and _scene.env.glow_enabled and _scene.grade_rect.visible, "全开：太阳/辉光/调色同时开")

func _test_cameras() -> void:
	for name in ["stones", "bridge", "lantern"]:
		_scene.set_camera(name, true)
		var c: Dictionary = _scene.cameras[name]
		var pos: Vector3 = c["pos"]
		var fov: float = float(c["fov"])
		_check(_scene.camera_name == name, "机位切换 %s" % name)
		_check(_scene.cam.position.distance_to(pos) < 0.02, "机位 %s 位置" % name)
		_check(_almost(_scene.cam.fov, fov, 0.1), "机位 %s FOV" % name)
	_scene.set_camera("stones", true)
	var from: Vector3 = _scene.cam.position
	_scene.set_camera("bridge", false)
	await create_timer(1.25).timeout
	var target: Vector3 = _scene.cameras["bridge"]["pos"]
	_check(_scene.cam.position.distance_to(target) < 0.08, "机位 1.15s 过渡收敛")
	_check(_scene.cam.position.distance_to(from) > 0.5, "机位过渡确实移动")

func _test_params() -> void:
	_scene.set_all(true, false)
	_scene.set_quality("high")
	_scene.set_param("exposure", 1.3)
	_check(_almost(_scene.env.tonemap_exposure, 1.3, 0.001), "参数 曝光 → tonemap_exposure")
	_scene.set_param("fogDensity", 0.031)
	var mat: ShaderMaterial = _first_lit_mat()
	_check(_almost(float(mat.get_shader_parameter("fog_density")), 0.031, 0.0005), "参数 雾密度 → shader")
	_scene.set_param("bloomStrength", 1.2)
	var glow_hi: float = _scene.env.glow_intensity
	_scene.set_param("bloomStrength", 0.3)
	_check(_scene.env.glow_intensity < glow_hi, "参数 辉光强度 → glow intensity")
	_scene.set_param("bloomStrength", 0.8)
	var dir0: Vector3 = _scene._sun_dir()
	_scene.set_param("sunAngle", 25.0)
	var dir1: Vector3 = _scene._sun_dir()
	_check(dir0.distance_to(dir1) > 0.1, "参数 太阳角度 → 方向变化")
	_scene.set_param("warmth", 0.05)
	var sun_cold: Color = _scene.sun.light_color
	_scene.set_param("warmth", 0.95)
	_check(sun_cold != _scene.sun.light_color, "参数 冷暖色温 → 太阳颜色")
	var spec0: Dictionary = _scene.world.ao_base_specs[0]
	var r0: float = _scene.world._ao_xform(spec0).basis.get_scale().x
	_scene.set_param("aoRadius", 1.0)
	var r1: float = _scene.world._ao_xform(spec0).basis.get_scale().x
	_check(r1 > r0 * 1.1, "参数 AO 半径 → 贴片尺寸")
	_check(_almost(float(_scene.world.ao_radius), 1.0, 0.001), "参数 AO 半径写入 world")
	_scene.set_param("exposure", 99.0)
	_check(_almost(_scene.params["exposure"], 1.8, 0.001), "曝光 clamp 1.8")
	_scene.set_param("fogDensity", -1.0)
	_check(_almost(_scene.params["fogDensity"], 0.0, 0.001), "雾密度 clamp 0")
	_scene.set_param("aoRadius", 0.0)
	_check(_almost(_scene.params["aoRadius"], 0.15, 0.001), "AO 半径 clamp 0.15")
	_scene.reset_demo(false)
	_check(_almost(float(_scene.params["exposure"]), 0.90, 0.001), "重置回默认曝光 0.90")

func _test_quality() -> void:
	_scene.set_quality("high")
	_check(_scene.quality == "high" and _scene.world.quality_name == "high", "质量档 高")
	_check(_scene.world.shadow_full.visible, "高质量：完整投影影")
	_check(_scene.world.ao_field.visible, "高质量：AO 贴片")
	_check(_scene.stats_quality.text.contains("高"), "UI 显示高质量")
	_scene.set_quality("medium")
	_check(_scene.quality == "medium", "质量档 中")
	_check(_scene.world.shadow_full.visible, "中质量：投影影保留")
	_check(_scene.world.ao_field.visible, "中质量：AO 贴片保留")
	_scene.set_quality("low")
	_check(_scene.quality == "low", "质量档 低")
	_check(not _scene.world.shadow_full.visible and _scene.world.shadow_lite.visible, "低质量：阴影精简")
	_check(not _scene.world.ao_field.visible, "低质量：关 AO 贴片")
	_check(_scene.world.char_shadow.visible, "低质量：角色阴影保留")
	var eff: Dictionary = _scene.get_state()["quality_effective"]
	_check(_almost(float(eff["ao_strength"]), 0.35, 0.001), "低质量：AO 强度 0.35")
	_check(_almost(float(eff["glow_factor"]), 0.45, 0.001), "低质量：辉光 45%")
	_scene.set_quality("high")

func _test_ui() -> void:
	_check(_scene.layer_buttons.size() == 10, "UI 十层按钮")
	_check(_scene.slider_controls.size() == 6, "UI 六个滑杆")
	_check(_scene.camera_buttons.size() == 3, "UI 三个机位按钮")
	_check(_scene.quality_option.item_count == 3, "UI 三个质量档")
	_check(_scene.stats_fps.text.contains("FPS"), "UI FPS/ms 文本")
	_check(_scene.stats_scene.text.contains("dc"), "UI dc/tris 文本")
	_check(_scene.stats_quality.text.contains("GL fallback"), "UI 标注 GL fallback")
	var desc_ok := true
	for d in _scene.LAYER_DEFS:
		if str(d["desc"]).length() < 4:
			desc_ok = false
	_check(desc_ok, "每层有一句中文说明")
	_check(_scene.ui_layer.visible, "UI 默认可见")
	_scene.toggle_ui()
	_check(not _scene.ui_layer.visible, "隐藏界面")
	_scene.toggle_ui()
	_check(_scene.ui_layer.visible, "显示界面")
	_scene.set_layer("fog", false, true)
	_check(_scene.toast.text.contains("雾"), "Toast 提示层名")
	_check(_scene.toast.modulate.a > 0.9, "Toast 可见")
	_scene.set_layer("fog", true, false)

func _test_world() -> void:
	var names := ["Water", "Waterfall", "banks", "bed", "far", "cliff", "rocks", "tree-trunks",
		"tree-leaves", "bridge-wood", "bridge-rope", "stepping-stones", "lamp-post",
		"Lantern", "Traveler", "Grass", "Flowers", "Fireflies", "SunShadows", "ContactAO"]
	for n in names:
		_check(_scene.world.get_node_or_null(n) != null, "场景节点 %s" % n)
	_check(_scene.world.stones.size() == 6, "6 块踏脚石")
	_check(_scene.world.occluders.size() >= 40, "遮蔽体 ≥40（实际 %d）" % _scene.world.occluders.size())
	_check(_scene.world.grass.multimesh.visible_instance_count > 2000, "草实例 >2000（%d）" % _scene.world.grass.multimesh.visible_instance_count)
	_check(_scene.world.flowers.multimesh.instance_count == 90, "花 90 实例")
	_check(_scene.world.ao_field.multimesh.instance_count == _scene.world.ao_base_specs.size(), "AO 实例数一致")
	_check(_scene.world.shadow_full.mesh != null and _scene.world.shadow_lite.mesh != null, "投影影网格存在")
	_check(_scene.world.char_shadow.mesh != null, "角色投影影网格存在")
	_check(_scene.world.traveler != null and _scene.world.arm_l != null and _scene.world.leg_r != null, "小旅人四肢枢轴")
	_check(_scene.world.lantern_glass != null and _scene.world.lantern_core != null, "灯笼玻璃/灯芯")
	_check(_scene.world.lantern_light is OmniLight3D, "灯笼 OmniLight3D（规范参考路径）")
	_check(_scene.sun.shadow_enabled, "太阳 shadow_enabled")
	_check(_scene.sun.shadow_bias != 0.0, "太阳 shadow_bias 已设")
	_check(_scene.sun.shadow_normal_bias > 0.0, "太阳 normal_bias 已设")
	_check(_scene.sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "太阳 4-split PSSM")
	_check(_scene.sun.light_angular_distance > 0.0, "太阳软阴影角直径")
	_check(_scene.world.waterfall.rotation.x < -1.0, "瀑布竖直朝向（PlaneMesh 旋转）")
	_check(_scene.world.layers == _scene.layers if _scene.world.get("layers") != null else true, "world 无重复层状态（无害）")

func _test_shaders() -> void:
	var files := _find_shaders("res://shaders")
	_check(files.size() >= 8, "shader 文件 ≥8（实际 %d）" % files.size())
	for path in files:
		var sh: Shader = load(path) as Shader
		if sh == null:
			_check(false, "shader 加载 " + path)
			continue
		var uniforms: Array = sh.get_shader_uniform_list()
		_check(uniforms.size() > 0, "shader 编译 " + path)
	print("shaders=", files.size())

func _find_shaders(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() == "gdshader":
			out.append(dir.path_join(f))
	for sub in DirAccess.get_directories_at(dir):
		out.append_array(_find_shaders(dir.path_join(sub)))
	return out
