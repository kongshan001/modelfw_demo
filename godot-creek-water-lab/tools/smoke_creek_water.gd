extends SceneTree
# 同一条河 · 8 种 2D 水面做法 — headless smoke（>=80 checks）
# 用法：godot --headless --path godot-creek-water-lab -s tools/smoke_creek_water.gd
# 末行 CREEK_WATER_SMOKE_OK checks=N failures=0；失败打印 FAIL 并以非 0 退出。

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
	print("— A 配置 / 模式表 —")
	_test_config()
	print("— B 河道模型 / 数据纹理 —")
	_test_model()
	print("— C 8 种模式切换 / 可见性 —")
	await _test_modes()
	print("— D 参数 / clamp / 分层开关 / uniform —")
	_test_params_toggles()
	print("— E 交互 / 涟漪 / 雨 / 闸门 / 模拟 / 编辑 / 巡演 —")
	await _test_interactions()
	print("— F 性能配置 / 状态导出 —")
	await _test_perf_config()
	await _test_remediation()
	_scene.reset_all(true)
	print("checks=%d failures=%d" % [_checks, _failures.size()])
	if _failures.is_empty():
		print("CREEK_WATER_SMOKE_OK checks=%d failures=0" % _checks)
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


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _test_config() -> void:
	_check(str(ProjectSettings.get_setting("rendering/renderer/rendering_method")) == "gl_compatibility", "渲染方法为 gl_compatibility")
	_check(int(ProjectSettings.get_setting("display/window/size/viewport_width")) == 1280, "视口宽 1280")
	_check(int(ProjectSettings.get_setting("display/window/size/viewport_height")) == 720, "视口高 720")
	_check(str(ProjectSettings.get_setting("application/config/name")).find("8 种 2D 水面") >= 0, "项目名包含主题")
	_check(ModeInfo.COUNT == 8, "ModeInfo.COUNT == 8")
	_check(ModeInfo.LIST.size() == 8, "ModeInfo.LIST 8 条")
	_check(ModeInfo.SELECTION.size() == 8, "选型表 8 行")
	var all_ok := true
	for i in 8:
		var m: Dictionary = ModeInfo.get_mode(i)
		for k in ["id", "short", "title", "principle", "cost", "use"]:
			if str(m.get(k, "")).is_empty():
				all_ok = false
	_check(all_ok, "8 条模式均有 id/short/title/principle/cost/use")
	_check(ModeInfo.mode_title(0).find("序列帧") >= 0, "模式 1 标题含序列帧")
	_check(ModeInfo.mode_title(7).find("浅水") >= 0, "模式 8 标题含浅水")
	var ids := {}
	for i in 8:
		ids[str(ModeInfo.LIST[i]["id"])] = true
	_check(ids.size() == 8, "8 个模式 id 唯一")


func _open_center() -> Vector2:
	var m: RiverModel = _scene.model
	for k in RiverModel.SAMPLE_N + 1:
		var p: Vector2 = m.s_pos[k]
		if m.depth_at(p) < 0.6:
			continue
		var ok := true
		for r in m.rocks:
			if p.distance_to(r["pos"]) < float(r["r"]) + 40.0:
				ok = false
		if ok:
			return p
	return m.s_pos[10]


func _test_model() -> void:
	var m: RiverModel = _scene.model
	_check(m.points.size() == 7, "控制点 7 个")
	_check(m.half_widths.size() == 7, "每点半宽 7 个")
	_check(m.rocks.size() == 11, "石头 11 块（3 主石 + 4 次石 + 4 岸石）")
	_check(absf(m.width_scale - 1.0) < 0.001, "默认 width_scale = 1")
	_check(m.center_len > 1200.0 and m.center_len < 1500.0, "中心线长度约 1338（实测 %.1f）" % m.center_len)
	_check(RiverModel.FW == 256 and RiverModel.FH == 144, "场纹理 256×144")
	_check(m.g_depth.size() == RiverModel.FW * RiverModel.FH, "g_depth 尺寸 256×144")
	_check(m.field_tex != null and m.flow_tex != null and m.refl_tex != null and m.ground_tex != null, "4 张数据纹理已创建")
	_check(m.ground_img != null and m.ground_img.get_width() == 640 and m.ground_img.get_height() == 360, "河床美术 640×360")
	var mid: Vector2 = m.s_pos[80]
	_check(m.depth_at(mid) > 0.8, "中心线水深 > 0.8（实测 %.2f）" % m.depth_at(mid))
	_check(m.is_water(mid), "中心线 is_water = true")
	_check(not m.is_water(Vector2(8, 8)), "左上角是陆地")
	_check(not m.is_water(Vector2(1272, 712)), "右下角是陆地")
	_check(m.is_water(Vector2(m.gate_x, mid.y)) or m.is_water(Vector2(m.gate_x, m.s_pos[m.nearest_sample_x(m.gate_x)].y)), "闸门 x 在河道内")
	var rocks_in := true
	for r in m.rocks:
		if str(r.get("kind", "")) != "bank" and (not m.is_water(r["pos"]) or m.depth_at(r["pos"]) < 0.3):
			rocks_in = false
	_check(rocks_in, "7 块水内石头（主/次）都落在河内且水深 > 0.3")
	var bank_near := true
	for r in m.rocks:
		if str(r.get("kind", "")) == "bank" and m.depth_at(r["pos"]) < 0.02:
			bank_near = false
	_check(bank_near, "4 块岸石位于水线附近（水深 > 0.02）")
	# 流场：开阔河心方向 ≈ 切线
	var open_mid := _open_center()
	var tan_open: Vector2 = m.s_tan[m.nearest_sample_x(open_mid.x)]
	var fl: Vector2 = m.flow_at(open_mid)
	_check(fl.dot(tan_open) > 0.8, "河心流场方向与河道切线一致（dot=%.2f）" % fl.dot(tan_open))
	# 绕流：石头侧边流向被推开 + 水花 + 尾流
	var rock: Dictionary = m.rocks[0]
	var rp: Vector2 = rock["pos"]
	var rr: float = rock["r"]
	var side_pos := rp + Vector2(0, -(rr + 8.0))
	var side_flow := m.flow_at(side_pos)
	var side_tan: Vector2 = m.s_tan[m.nearest_sample_x(side_pos.x)]
	_check(side_flow.dot(side_tan) < 0.96, "石头侧边流场发生偏转（dot=%.2f）" % side_flow.dot(side_tan))
	_check(m.foam_at(rp + Vector2(rr * 0.7, 0)) > 0.3, "石头附近 foam > 0.3（实测 %.2f）" % m.foam_at(rp + Vector2(rr * 0.7, 0)))
	var tan_rock: Vector2 = m.s_tan[m.nearest_sample_x(rp.x)]
	var wake_pos := rp + tan_rock * (rr * 1.6)
	_check(m.is_water(wake_pos) and m.speed_at(wake_pos) < m.speed_at(open_mid) - 0.1, "石头下游尾流速度低于开阔河心（%.2f vs %.2f）" % [m.speed_at(wake_pos), m.speed_at(open_mid)])
	# 倒影图：近岸 alpha 高、河心低
	var refl_bytes: PackedByteArray = m.refl_img.get_data()
	var near_bank_alpha := 0
	var center_alpha := 0
	for ty in RiverModel.FH:
		for tx in RiverModel.FW:
			var idx := ty * RiverModel.FW + tx
			var a := refl_bytes[idx * 4 + 3]
			var d := m.g_depth[idx]
			if d > 0.02 and d < 0.12:
				near_bank_alpha = maxi(near_bank_alpha, a)
			if d > 0.85:
				center_alpha = maxi(center_alpha, a)
	_check(near_bank_alpha > 80, "离线倒影近岸 alpha 高（%d）" % near_bank_alpha)
	_check(center_alpha < 60, "离线倒影河心 alpha 低（%d）" % center_alpha)
	_check(m.water_points().size() > 80, "water_points 采样点 > 80（实测 %d）" % m.water_points().size())
	_check(m.bank_edge_y(m.gate_x, true) < m.s_pos[m.nearest_sample_x(m.gate_x)].y, "上岸 y 在中心线上方")
	_check(m.bank_edge_y(m.gate_x, false) > m.s_pos[m.nearest_sample_x(m.gate_x)].y, "下岸 y 在中心线下方")
	_check(_scene.noise_tex != null and _scene.sheet_tex != null and _scene.ring_img != null, "噪声/图集/涟漪贴图已生成")


func _test_modes() -> void:
	for i in 8:
		_scene.set_mode(i, false)
		var st: Dictionary = _scene.get_state()
		_check(int(st["mode"]) == i, "set_mode(%d) 生效" % i)
		var vis: Array = st["visibility"]
		var only_one := true
		for j in 8:
			if bool(vis[j]) != (j == i):
				only_one = false
		_check(only_one, "模式 %d 只显示自己的水面节点" % (i + 1))
		_check(_scene.get_mode_material(i) != null and _scene.get_mode_material(i).shader != null, "模式 %d 材质/s shader 存在" % (i + 1))
		_check(not str(st["mode_name"]).is_empty(), "模式 %d 有名称" % (i + 1))
	_scene.set_mode(13, false)
	_check(_scene.mode == 5, "set_mode(13) 回绕到 5")
	_scene.set_mode(-1, false)
	_check(_scene.mode == 7, "set_mode(-1) 回绕到 7")
	_scene.set_mode(0, false)
	await _wait(2)
	_check(str(_scene.hud.get_state()["card_title"]).begins_with("01"), "HUD 卡片标题随模式更新")
	_scene.set_mode(5, false)
	await _wait(2)
	_check(str(_scene.hud.get_state()["card_title"]).begins_with("06"), "HUD 卡片标题模式 6")
	_check(str(_scene.hud.get_state()["card_title"]).find("综合") >= 0, "HUD 卡片标题为综合渲染")
	# ribbon 节点网格
	_check(_scene.ribbon_node.mesh != null, "模式 4 曲线网格 mesh 存在")
	_check(_scene.model.ribbon_vertex_count == 1449, "曲线网格 161×9=1449 顶点（横段 8）")
	_check(_scene.water_nodes[3] is MeshInstance2D, "模式 4 使用 MeshInstance2D")
	for i in 7:
		if i != 3:
			_check(_scene.water_nodes[i] is ColorRect, "模式 %d 使用全屏 ColorRect" % (i + 1))


func _test_params_toggles() -> void:
	var p: Dictionary = _scene.params
	_check(absf(float(p["wave_speed"]) - 1.0) < 0.001, "默认 wave_speed=1.0")
	_check(absf(float(p["scale"]) - 1.0) < 0.001, "默认 scale=1.0")
	_check(absf(float(p["strength"]) - 1.0) < 0.001, "默认 strength=1.0")
	_check(absf(float(p["flow_dir"])) < 0.001, "默认 flow_dir=0")
	_check(absf(float(p["opacity"]) - 0.92) < 0.001, "默认 opacity=0.92")
	_check(absf(float(p["rain"]) - 0.65) < 0.001, "默认 rain=0.65")
	_scene.set_param("wave_speed", 999.0)
	_check(absf(float(_scene.params["wave_speed"]) - 3.0) < 0.001, "wave_speed 上限 clamp 3.0")
	_scene.set_param("wave_speed", -3.0)
	_check(absf(float(_scene.params["wave_speed"]) - 0.2) < 0.001, "wave_speed 下限 clamp 0.2")
	_scene.set_param("scale", 99.0)
	_check(absf(float(_scene.params["scale"]) - 2.5) < 0.001, "scale 上限 clamp 2.5")
	_scene.set_param("scale", 0.0)
	_check(absf(float(_scene.params["scale"]) - 0.4) < 0.001, "scale 下限 clamp 0.4")
	_scene.set_param("strength", 99.0)
	_check(absf(float(_scene.params["strength"]) - 2.0) < 0.001, "strength 上限 clamp 2.0")
	_scene.set_param("strength", -1.0)
	_check(absf(float(_scene.params["strength"])) < 0.001, "strength 下限 clamp 0.0")
	_scene.set_param("flow_dir", 450.0)
	_check(absf(float(_scene.params["flow_dir"])) < 0.001, "flow_dir 450 回绕到 0")
	_scene.set_param("flow_dir", -30.0)
	_check(absf(float(_scene.params["flow_dir"])) < 0.001, "flow_dir -30 clamp 到 0")
	_scene.set_param("flow_dir", 90.0)
	_check(absf(float(_scene.params["flow_dir"]) - 90.0) < 0.001, "flow_dir 90 保留")
	_scene.set_param("opacity", 5.0)
	_check(absf(float(_scene.params["opacity"]) - 1.0) < 0.001, "opacity 上限 clamp 1.0")
	_scene.set_param("opacity", 0.0)
	_check(absf(float(_scene.params["opacity"]) - 0.3) < 0.001, "opacity 下限 clamp 0.3")
	_scene.set_param("rain", 9.0)
	_check(absf(float(_scene.params["rain"]) - 1.0) < 0.001, "rain 上限 clamp 1.0")
	_scene.set_param("rain", -2.0)
	_check(absf(float(_scene.params["rain"])) < 0.001, "rain 下限 clamp 0.0")
	# uniforms 下发
	_scene.set_param("scale", 1.5)
	_scene.set_param("strength", 1.25)
	_scene.set_param("opacity", 0.8)
	_scene.set_param("flow_dir", 45.0)
	_scene.set_param("wave_speed", 1.1)
	var m1: ShaderMaterial = _scene.get_mode_material(0)
	var m2: ShaderMaterial = _scene.get_mode_material(1)
	var m4: ShaderMaterial = _scene.get_mode_material(3)
	var m6: ShaderMaterial = _scene.get_mode_material(5)
	_check(absf(float(m1.get_shader_parameter("u_scale")) - 1.5) < 0.001, "u_scale 下发到模式 1")
	_check(absf(float(m6.get_shader_parameter("u_scale")) - 1.5) < 0.001, "u_scale 下发到模式 6")
	_check(absf(float(m6.get_shader_parameter("u_strength")) - 1.25) < 0.001, "u_strength 下发到模式 6")
	_check(absf(float(m4.get_shader_parameter("u_opacity")) - 0.8) < 0.001, "u_opacity 下发到模式 4")
	_check(absf(float(m2.get_shader_parameter("u_dir_deg")) - 45.0) < 0.001, "u_dir_deg 下发到模式 2")
	_check(absf(float(m1.get_shader_parameter("u_speed")) - 1.1) < 0.001, "u_speed 下发到模式 1")
	_scene.reset_params()
	_check(absf(float(_scene.params["scale"]) - 1.0) < 0.001 and absf(float(_scene.params["opacity"]) - 0.92) < 0.001, "reset_params 恢复默认")
	# 分层 / 附加开关
	_scene.set_toggle("refraction", false)
	_check(absf(float(m6.get_shader_parameter("u_refr"))) < 0.001, "折射开关 → u_refr=0")
	_scene.set_toggle("reflection", false)
	_check(absf(float(m6.get_shader_parameter("u_refl"))) < 0.001, "倒影开关 → u_refl=0")
	_scene.set_toggle("caustics", false)
	_check(absf(float(m6.get_shader_parameter("u_caustics"))) < 0.001, "焦散开关 → u_caustics=0")
	_scene.set_toggle("sparkle", false)
	_check(absf(float(m6.get_shader_parameter("u_sparkle"))) < 0.001, "波光开关 → u_sparkle=0")
	_check(absf(float(_scene.get_mode_material(6).get_shader_parameter("u_refl"))) < 0.001, "模式 7 同步 u_refl=0")
	_scene.set_toggle("grid", true)
	_check(absf(float(m4.get_shader_parameter("u_grid")) - 1.0) < 0.001, "网格线开关 → 模式 4 u_grid=1")
	_scene.set_toggle("flow_arrows", true)
	_check(absf(float(_scene.get_mode_material(4).get_shader_parameter("u_show_flow")) - 1.0) < 0.001, "流场箭头 → 模式 5 u_show_flow=1")
	_check(absf(float(_scene.get_mode_material(7).get_shader_parameter("u_show_flow")) - 1.0) < 0.001, "流场箭头 → 模式 8 u_show_flow=1")
	_scene.set_toggle("rain", true)
	_scene.set_param("rain", 0.8)
	_check(absf(_scene.rain_intensity() - 0.8) < 0.001, "rain_intensity=0.8")
	_scene._push_time_uniforms()
	_check(_scene.rain_rect.visible, "雨开关 → 雨层可见")
	_check(absf(float(_scene.mats["rain"].get_shader_parameter("u_rain")) - 0.8) < 0.001, "雨层 u_rain=0.8")
	_scene.set_toggle("rain", false)
	_scene._push_time_uniforms()
	_check(absf(_scene.rain_intensity()) < 0.001, "关雨后 rain_intensity=0")
	_check(not _scene.rain_rect.visible, "关雨后雨层隐藏")
	_scene.set_toggle("refraction", true)
	_scene.set_toggle("reflection", true)
	_scene.set_toggle("caustics", true)
	_scene.set_toggle("sparkle", true)
	_scene.set_toggle("grid", false)
	_scene.set_toggle("flow_arrows", false)
	# toggle_layer 与未知 key
	_scene.toggle_layer("caustics")
	_check(_scene.toggles["caustics"] == false, "toggle_layer 翻转 caustics")
	_scene.toggle_layer("caustics")
	_check(_scene.toggles["caustics"] == true, "toggle_layer 再次翻转 caustics")
	var before: Dictionary = _scene.toggles.duplicate(true)
	_scene.set_toggle("not_a_key", true)
	_check(_scene.toggles == before, "未知 toggle key 被忽略")


func _test_interactions() -> void:
	# 点击水面 / 陆地涟漪
	_scene.set_mode(0, false)
	var wp: Vector2 = _scene._nearest_water(Vector2(300, 360))
	var spawned0: int = _scene.ripple.total_spawned
	var wc0: int = _scene.water_click_count
	var cc0: int = _scene.click_count
	var ok_click: bool = _scene.click_at(wp)
	_check(ok_click, "点击水面返回 true")
	_check(_scene.water_click_count == wc0 + 1, "点击水面 water_click_count +1")
	_check(_scene.ripple.total_spawned == spawned0 + 1, "点击水面生成 1 个涟漪")
	_check(_scene.ripple.active_count() >= 1, "点击后 active_count >= 1")
	_check(not _scene.click_at(Vector2(4, 4)), "点击陆地返回 false")
	_check(_scene.click_count == cc0 + 2, "click_count 计入陆地点击")
	_check(_scene.water_click_count == wc0 + 1, "点击陆地不计 water_click_count")
	# 涟漪动画步进与衰减
	_scene.ripple.step(0.2)
	_check(_scene.ripple.active_count() >= 1, "ripple.step 后仍活跃")
	_scene.ripple.step(2.0)
	_check(_scene.ripple.active_count() == 0, "超过生命周期后涟漪回收")
	# 雨滴涟漪
	_scene.ripple.clear()
	_scene.ripple.set_water_points(_scene.model.water_points())
	var rs0: int = _scene.ripple.total_spawned
	var sp: int = _scene.ripple.rain(1.0, 1.0)
	_check(sp >= 1 and _scene.ripple.total_spawned > rs0, "ripple.rain 生成雨滴涟漪")
	_scene.set_toggle("rain", true)
	_scene.set_param("rain", 1.0)
	_check(_scene.rain_intensity() > 0.9, "雨强 1.0")
	_scene.ripple.clear()
	_scene._process(0.016)
	_scene._process(0.016)
	_scene._process(0.016)
	_check(_scene.ripple.total_spawned > rs0, "_process 在雨天自动生成涟漪")
	_scene.set_toggle("rain", false)
	_scene.set_param("rain", 0.65)
	# 暂停 / 继续
	_scene.time_paused = false
	_scene.set_mode(0, false)
	var t_before: float = _scene.sim_time
	_scene._process(0.016)
	_check(_scene.sim_time > t_before, "未暂停时 _process 推进 sim_time")
	_scene.toggle_pause()
	_check(_scene.time_paused, "toggle_pause 进入暂停")
	var t_p: float = _scene.sim_time
	_scene._process(0.05)
	_check(absf(_scene.sim_time - t_p) < 0.000001, "暂停时 sim_time 不变")
	_scene.toggle_pause()
	_scene._process(0.016)
	_check(_scene.sim_time > t_p, "继续后 sim_time 恢复推进")
	# 闸门
	_check(_scene.gate_closed == false, "默认闸门开启")
	_scene.toggle_gate()
	_check(_scene.gate_closed and _scene.shallow_sim.gate_closed and _scene.art.gate_closed, "toggle_gate 同步到 sim 与美术")
	_scene.toggle_gate()
	_check(not _scene.gate_closed and not _scene.shallow_sim.gate_closed, "toggle_gate 再切回开启")
	# 高度场波纹（模式 7）
	_scene.set_mode(6, false)
	_scene.wave_sim.reset()
	_check(_scene.wave_sim.gw == 128 and _scene.wave_sim.gh == 72, "波场默认 128×72")
	_check(_scene.wave_sim.steps_done == 0, "reset 后 steps_done=0")
	var p1: Vector2 = _scene._nearest_water(Vector2(470, 372))
	var p2: Vector2 = _scene._nearest_water(Vector2(590, 418))
	var inj0: int = _scene.wave_sim.total_injections
	_scene.click_at(p1)
	_check(_scene.wave_sim.total_injections == inj0 + 1, "模式 7 点击注入高度场波包")
	_scene.wave_sim.step_n(24, 1.0)
	_check(_scene.wave_sim.max_abs() > 0.05, "波包扩散 max|h| > 0.05（%.3f）" % _scene.wave_sim.max_abs())
	var h_mid_a: float = _scene.wave_sim.height_at(p1.lerp(p2, 0.5))
	# 单源 vs 双源对比（同一模型另建两个模拟器）
	var ws_a := WaveSim.new()
	ws_a.setup(_scene.model, 1)
	var ws_b := WaveSim.new()
	ws_b.setup(_scene.model, 1)
	ws_a.inject(p1, 52.0, 1.0)
	ws_b.inject(p1, 52.0, 1.0)
	ws_b.inject(p2, 52.0, 1.0)
	ws_a.step_n(30, 1.0)
	ws_b.step_n(30, 1.0)
	var ha: float = ws_a.height_at(p1.lerp(p2, 0.5))
	var hb: float = ws_b.height_at(p1.lerp(p2, 0.5))
	_check(absf(hb - ha) > 0.005, "双波源叠加与单波源在 midpoint 不同（干涉，Δ=%.3f）" % absf(hb - ha))
	_check(absf(h_mid_a) > 0.0001 or absf(ws_a.height_at(p1)) > 0.02, "波前传播到远处点")
	var far_probe: Vector2 = p1 + Vector2(150, 0)
	_check(ws_a.height_at(far_probe) != 0.0 or absf(ws_a.height_at(p1 + Vector2(100, 0))) > 0.001, "波前已传到 100px 外")
	ws_a.step_n(200, 1.0)
	_check(ws_a.max_abs() < 0.5, "长时间步进保持稳定（max=%.3f）" % ws_a.max_abs())
	# 波场雨滴
	var w_r0: int = ws_b.total_injections
	var r_sp: int = ws_b.rain(1.0, 1.0)
	_check(r_sp >= 1 and ws_b.total_injections > w_r0, "波场 rain 注入雨滴小波")
	# 模式 7 参数速度影响 k
	var ws_c := WaveSim.new()
	ws_c.setup(_scene.model, 0)
	_check(ws_c.gw == 96 and ws_c.gh == 54, "波场低分辨率 96×54")
	ws_c.advance(1.0 / 60.0, 2.0)
	_check(absf(ws_c.last_k - 0.22) < 0.001, "波速参数 → k=0.11*speed")
	ws_c.reset()
	_check(ws_c.max_abs() == 0.0 and ws_c.total_injections == 0, "波场 reset 清空")
	# 浅水模拟（模式 8）
	_scene.set_mode(7, false)
	_scene.shallow_sim.reset()
	_check(_scene.shallow_sim.gw == 96 and _scene.shallow_sim.gh == 54, "浅水默认 96×54")
	_check(absf(_scene.shallow_sim.up_eta) < 0.001 and absf(_scene.shallow_sim.down_eta) < 0.001, "初始上/下游 eta = 0")
	_scene.shallow_sim.set_gate(false)
	_scene.shallow_sim.step_n(120)
	_check(_scene.shallow_sim.outlet_flux() > 1.0, "开闸后出水口有流量（%.2f）" % _scene.shallow_sim.outlet_flux())
	_check(_scene.shallow_sim.mean_speed > 0.5, "开闸后平均流速 > 0.5（%.2f）" % _scene.shallow_sim.mean_speed)
	var up_open: float = _scene.shallow_sim.up_eta
	var dn_open: float = _scene.shallow_sim.down_eta
	_check(up_open > -0.01 and dn_open < 0.01, "开闸水位接近初始（up=%.3f down=%.3f）" % [up_open, dn_open])
	_scene.shallow_sim.set_gate(true)
	_scene.shallow_sim.step_n(300)
	var up_closed: float = _scene.shallow_sim.up_eta
	var dn_closed: float = _scene.shallow_sim.down_eta
	_check(up_closed > up_open + 0.015, "关闸后上游水位升高（%.3f → %.3f）" % [up_open, up_closed])
	_check(dn_closed < dn_open - 0.05, "关闸后下游水位降低（%.3f → %.3f）" % [dn_open, dn_closed])
	_check(up_closed - dn_closed > 0.08, "关闸形成明显水位差（%.3f）" % (up_closed - dn_closed))
	_check(_scene.shallow_sim.max_up_eta >= up_closed - 0.0001, "记录 max_up_eta")
	_check(_scene.shallow_sim.min_down_eta <= dn_closed + 0.0001, "记录 min_down_eta")
	_scene.shallow_sim.set_gate(false)
	_scene.shallow_sim.step_n(120)
	_check(_scene.shallow_sim.up_eta < up_closed, "开闸后上游水位回落（%.3f → %.3f）" % [up_closed, _scene.shallow_sim.up_eta])
	_check(_scene.shallow_sim.down_eta > dn_closed, "开闸后下游水位回升（%.3f → %.3f）" % [dn_closed, _scene.shallow_sim.down_eta])
	var nan_found := false
	for i in _scene.shallow_sim.h.size():
		var hh: float = _scene.shallow_sim.h[i]
		if is_nan(hh) or is_inf(hh) or is_nan(_scene.shallow_sim.u[i]):
			nan_found = true
			break
	_check(not nan_found, "浅水模拟无 NaN/Inf")
	_check(_scene.shallow_sim.tex != null, "浅水纹理已生成")
	# 通过 _process 驱动模式 8（固定步长）
	_scene.shallow_sim.reset()
	var st0: int = _scene.shallow_sim.steps_done
	_scene._process(1.0 / 60.0)
	_check(_scene.shallow_sim.steps_done == st0 + 2, "模式 8 _process(1/60) 推进 2 子步")
	_scene.shallow_sim.reset()
	# 河道编辑
	_scene.set_mode(3, false)
	_scene.toggle_edit()
	_check(_scene.edit_mode and _scene.edit_overlay.active, "toggle_edit 开启编辑叠加层")
	var rev0: int = _scene.river_revision
	var old_center: float = _scene.model.center_len
	var old_p3: Vector2 = _scene.model.points[3]
	var old_w3: float = _scene.model.half_widths[3]
	_scene.set_river_point(3, Vector2(640, 360))
	_check(_scene.river_revision == rev0 + 1, "改控制点后 river_revision +1")
	_check(_scene.model.points[3].distance_to(Vector2(640, 360)) < 0.01, "控制点 3 位置更新")
	_check(absf(_scene.model.center_len - old_center) > 1.0, "中心线长度随改道变化（%.1f → %.1f）" % [old_center, _scene.model.center_len])
	_scene.set_width_scale(1.25)
	_check(absf(_scene.model.width_scale - 1.25) < 0.001, "河宽倍率 1.25 生效")
	var w_scaled: float = _scene.model.s_w[_scene.edit_overlay._sample_index_for_point(3)]
	_check(w_scaled > old_w3 * 1.15, "河宽 s_w 随倍率增大")
	_scene.set_width_scale(99.0)
	_check(absf(_scene.model.width_scale - 1.6) < 0.001, "河宽 clamp 上限 1.6")
	_scene.set_width_scale(-5.0)
	_check(absf(_scene.model.width_scale - 0.5) < 0.001, "河宽 clamp 下限 0.5")
	_check(_scene.model.ribbon_vertex_count == 1449, "重建后曲线网格仍 1449 顶点（横段 8）")
	# 编辑叠加层命中测试
	_scene.set_width_scale(1.0)
	_scene.toggle_edit()
	_scene.edit_overlay.set_active(true)
	var hit_p: Dictionary = _scene.edit_overlay.hit(_scene.model.points[2])
	_check(str(hit_p.get("kind", "")) == "point" and int(hit_p.get("index", -1)) == 2, "控制点命中测试")
	var wh: Array = _scene.edit_overlay.width_handles()
	var hit_w: Dictionary = _scene.edit_overlay.hit(wh[0])
	_check(str(hit_w.get("kind", "")) == "width", "河宽手柄命中测试")
	_check(_scene.edit_overlay.hit(Vector2(4, 4)).is_empty(), "空白处不命中手柄")
	_scene.edit_overlay.set_active(false)
	# 重置河道
	_scene.reset_river()
	_check(_scene.model.points[3].distance_to(old_p3) < 0.01, "reset_river 恢复控制点")
	_check(absf(_scene.model.width_scale - 1.0) < 0.001, "reset_river 恢复河宽 1.0")
	# 自动巡演
	_scene.set_mode(0, false)
	_scene.auto_tour = true
	_scene._tour_t = 0.0
	_scene._process(2.5)
	_check(_scene.mode == 1, "自动巡演 2.4s 后切到下一个模式（mode=%d）" % _scene.mode)
	_scene._process(2.5)
	_check(_scene.mode == 2, "自动巡演继续到模式 3")
	_scene.toggle_auto_tour()
	_check(not _scene.auto_tour, "toggle_auto_tour 关闭")
	_scene.set_mode(0, false)
	# 选型表 / UI / 重置
	_scene.toggle_selection()
	await _wait(2)
	_check(_scene.show_selection and _scene.hud.get_state()["selection_visible"], "选型表浮层可见")
	_scene.toggle_selection()
	await _wait(2)
	_check(not _scene.show_selection and not _scene.hud.get_state()["selection_visible"], "选型表关闭")
	_scene.toggle_ui()
	await _wait(2)
	_check(not _scene.ui_visible and not _scene.hud.get_state()["ui_visible"], "H 隐藏 UI")
	_scene.toggle_ui()
	await _wait(2)
	_check(_scene.ui_visible and _scene.hud.get_state()["ui_visible"], "再按恢复 UI")
	# 改乱状态后 reset_all
	_scene.set_mode(5, false)
	_scene.set_param("scale", 2.0)
	_scene.set_toggle("rain", true)
	_scene.toggle_gate()
	_scene.toggle_selection()
	_scene.toggle_edit()
	_scene.set_sim_res(2)
	_scene.reset_all(false)
	_check(_scene.mode == 0, "reset_all 回到模式 1")
	_check(absf(float(_scene.params["scale"]) - 1.0) < 0.001, "reset_all 恢复参数")
	_check(_scene.toggles["rain"] == false, "reset_all 恢复雨开关")
	_check(not _scene.gate_closed and not _scene.shallow_sim.gate_closed, "reset_all 恢复闸门开启")
	_check(not _scene.show_selection and not _scene.edit_mode and _scene.ui_visible, "reset_all 恢复浮层/编辑/UI")
	_check(_scene.wave_res_index == 1 and _scene.shallow_res_index == 1, "reset_all 恢复默认分辨率")
	_check(absf(_scene.sim_time) < 0.000001, "reset_all 清空 sim_time")


func _test_remediation() -> void:
	print("— G 第二轮整改（T-20261215-011）—")
	var m: RiverModel = _scene.model
	# P0-3 河道加宽/加大弯曲
	_check(absf(m.half_widths[0] - 128.0) < 0.01 and absf(m.half_widths[2] - 150.0) < 0.01, "默认半宽 128–150（加宽 ×1.45）")
	var wsum := 0.0
	for w in m.half_widths:
		wsum += w
	_check(wsum / float(m.half_widths.size()) > 130.0, "平均半宽 > 130px（%.1f）" % (wsum / float(m.half_widths.size())))
	_check(absf(m.points[3].y - 452.0) < 0.01, "控制点 3 y 振幅 452（加弯）")
	# P0-1 石头分类
	var nmain := 0
	var nsecond := 0
	var nbank := 0
	var main_r_ok := true
	for r in m.rocks:
		match str(r.get("kind", "")):
			"main":
				nmain += 1
				if float(r["r"]) < 44.0:
					main_r_ok = false
			"second":
				nsecond += 1
			"bank":
				nbank += 1
	_check(nmain == 3 and nsecond == 4 and nbank == 4, "石头分类 3 主石 / 4 次石 / 4 岸石")
	_check(main_r_ok, "主石半径 ≥ 44px")
	_check(m.ribbon_vertex_count == 1449, "曲线网格 161×9=1449 顶点（横段 8，P2-2）")
	# 统一水色 ramp / 模式 6 泡沫层 / 模式 7 / 模式 8
	_check(str(_scene.get_mode_material(5).shader.code).find("cw_water_ramp") >= 0, "模式 6 使用统一水色 ramp")
	_check(_scene.get_mode_material(5).get_shader_parameter("u_flow") != null, "模式 6 已绑定 u_flow（泡沫层）")
	_check(str(_scene.get_mode_material(6).shader.code).find("cw_water_ramp") >= 0, "模式 7 使用统一水色 ramp")
	var code2: String = str(_scene.get_mode_material(1).shader.code)
	_check(code2.find("uv1 = p - dir * u_time * 0.47") >= 0, "模式 2 采样左移（画面向右流动，≈57 px/s）")
	_check(_scene.sheet_tex.get_width() == 512 and _scene.sheet_tex.get_height() == 512, "序列帧图集 512×512（128px/帧）")
	var code8: String = str(_scene.get_mode_material(7).shader.code)
	_check(code8.find("c_shal") >= 0 and code8.find("edgeLine") < 0, "模式 8 专属浅青绿 ramp 且去掉白色虚线岸缘")
	# HUD 瘦身 + 可读性
	_scene.reset_all(true)
	await _wait(1)
	var hs: Dictionary = _scene.hud.get_state()
	_check(hs["expanded"] == false, "HUD 右面板默认折叠")
	_check(not _scene.hud.right_body.visible and _scene.hud.right_panel.visible, "折叠态仅显示右面板标题条")
	_scene.hud.toggle_expand()
	await _wait(1)
	_check(_scene.hud.expanded and _scene.hud.right_body.visible, "toggle_expand 展开参数面板")
	_scene.hud.toggle_expand()
	await _wait(1)
	_check(not _scene.hud.expanded and not _scene.hud.right_body.visible, "再次 toggle_expand 折叠")
	var mb: Button = _scene.hud.mode_btns[0]
	_check(mb.custom_minimum_size.y >= 32.0, "底章节条模式按钮高 ≥32px（%.0f）" % mb.custom_minimum_size.y)
	_check(mb.get_theme_font_size("font_size") >= 14, "模式按钮字号 ≥14px")
	_check(_scene.hud.action_btns["pause"].custom_minimum_size.y >= 32.0, "动作按钮高 ≥32px")
	var hint_l: Label = _scene.hud.hint_panel.get_child(0)
	_check(hint_l.get_theme_font_size("font_size") >= 13, "提示条字号 ≥13px")
	var hsb: StyleBoxFlat = _scene.hud.hint_panel.get_theme_stylebox("panel")
	_check(absf(hsb.bg_color.a - 0.55) < 0.02, "提示条暗底 α0.55（%.2f）" % hsb.bg_color.a)
	_check(_scene.hud.chapter_bar.position.y >= 676.0 and _scene.hud.chapter_bar.custom_minimum_size.x >= 1280.0, "底部横向章节条 1280×42")
	# 后处理 / 热图
	_check(_scene.post_rect != null and _scene.post_rect.material != null, "后处理节点存在（暗角+暖冷调）")
	_check(str(_scene.post_rect.material.shader.code).find("u_vignette") >= 0, "后处理 shader 含 u_vignette")
	_scene.set_mode(4, false)
	_scene.set_toggle("flow_heat", true)
	_check(absf(float(_scene.get_mode_material(4).get_shader_parameter("u_show_flow")) - 2.0) < 0.001, "flow_heat → 模式 5 u_show_flow=2（速度热图）")
	_scene.set_toggle("flow_heat", false)
	_check(absf(float(_scene.get_mode_material(4).get_shader_parameter("u_show_flow"))) < 0.001, "关热图 → u_show_flow=0")
	# P1-3 高度场石头挡波
	_scene.set_mode(6, false)
	var ws := WaveSim.new()
	ws.setup(m, 1)
	var rock: Dictionary = m.rocks[0]
	var rp: Vector2 = rock["pos"]
	var rr: float = float(rock["r"])
	var inside_idx := int(int(rp.y / RiverModel.H * float(ws.gh)) * ws.gw + int(rp.x / RiverModel.W * float(ws.gw)))
	_check(ws.mask[inside_idx] == 0, "WaveSim 石心格 mask=0（Dirichlet 挡波）")
	var probe_out := rp + Vector2(rr * 1.9, 0.0)
	_check(m.is_water(probe_out), "石外 1.9r 探针在水内")
	ws.inject(probe_out, 52.0, 1.0)
	ws.step_n(30, 1.0)
	_check(absf(ws.height_at(rp)) < 0.02, "波碰石 30 步后石心 |h|≈0（%.4f）" % absf(ws.height_at(rp)))
	_check(absf(ws.height_at(probe_out)) > 0.05, "石外 1.9r 处 |h| > 0.05（%.3f）" % absf(ws.height_at(probe_out)))
	var in_wc := false
	for ci in ws.water_cells:
		if ci == inside_idx:
			in_wc = true
	_check(not in_wc, "WaveSim water_cells 不含石心格（雨滴不落石内）")
	# 地表纹理：暖色占比（CPU 可测）
	var gb: PackedByteArray = m.ground_img.get_data()
	var warm_n := 0
	var samples := 0
	for i in range(0, RiverModel.GW * RiverModel.GH * 4, 16):
		samples += 1
		var cr := float(gb[i]) / 255.0
		var cg := float(gb[i + 1]) / 255.0
		var cb := float(gb[i + 2]) / 255.0
		if cr > cg + 12.0 / 255.0 and cr > cb + 25.0 / 255.0 and cr > 0.35:
			warm_n += 1
	var warm_frac := float(warm_n) / float(samples)
	_check(warm_frac > 0.08, "地表暖色占比 >8%%（实测 %.1f%%）" % (warm_frac * 100.0))


func _test_perf_config() -> void:
	_check(WaveSim.RES_LIST.size() == 3, "波场 3 档分辨率")
	_check(ShallowSim.RES_LIST.size() == 3, "浅水 3 档分辨率")
	_check(WaveSim.RES_LIST[1] == Vector2i(128, 72), "波场中档 128×72")
	_check(ShallowSim.RES_LIST[1] == Vector2i(96, 54), "浅水中档 96×54")
	_check(WaveSim.RES_LIST[0].x < WaveSim.RES_LIST[2].x, "波场低→高分辨率递增")
	_check(ShallowSim.RES_LIST[0].x < ShallowSim.RES_LIST[2].x, "浅水低→高分辨率递增")
	_scene.set_mode(6, false)
	_scene.set_sim_res(0)
	await _wait(1)
	_check(_scene.wave_sim.gw == 96 and _scene.shallow_sim.gw == 80, "set_sim_res(0) 切到低分辨率")
	var st0: Dictionary = _scene.get_state()
	_check(st0["wave_grid"] == Vector2i(96, 54), "state.wave_grid 低档")
	_check(st0["shallow_grid"] == Vector2i(80, 45), "state.shallow_grid 低档")
	_scene.set_sim_res(2)
	await _wait(1)
	var st2: Dictionary = _scene.get_state()
	_check(st2["wave_grid"] == Vector2i(160, 90), "set_sim_res(2) 波场高档")
	_check(st2["shallow_grid"] == Vector2i(128, 72), "set_sim_res(2) 浅水高档")
	# cycle_sim_res 在模式 7 / 8 切换各自分辨率
	_scene.set_sim_res(1)
	_scene.set_mode(6, false)
	var wr0: int = _scene.wave_res_index
	_scene.cycle_sim_res()
	_check(_scene.wave_res_index == (wr0 + 1) % 3, "模式 7 cycle_sim_res 切换波场分辨率")
	_check(_scene.wave_sim.gw == WaveSim.RES_LIST[_scene.wave_res_index].x, "波场网格尺寸跟随档位")
	_scene.set_mode(7, false)
	var sr0: int = _scene.shallow_res_index
	_scene.cycle_sim_res()
	_check(_scene.shallow_res_index == (sr0 + 1) % 3, "模式 8 cycle_sim_res 切换浅水分辨率")
	_check(_scene.shallow_sim.gw == ShallowSim.RES_LIST[_scene.shallow_res_index].x, "浅水网格尺寸跟随档位")
	_scene.set_sim_res(1)
	await _wait(1)
	# state / HUD 结构
	var st: Dictionary = _scene.get_state()
	for k in ["mode", "toggles", "params", "visibility", "hud", "stats", "model", "ripple_active", "wave_max", "up_eta", "down_eta", "river_revision"]:
		_check(st.has(k), "state 包含 key: " + k)
	_check((st["visibility"] as Array).size() == 8, "state.visibility 8 项")
	_check((st["toggles"] as Dictionary).size() == 8, "toggles 8 项（5 分层 + 网格线 + 流场箭头 + 速度热图）")
	_check((st["params"] as Dictionary).size() == 6, "params 6 项")
	var hs: Dictionary = _scene.hud.get_state()
	_check(int(hs["mode_buttons"]) == 8, "HUD 8 个模式按钮")
	_check(int(hs["sliders"]) == 6, "HUD 6 个参数滑条")
	_check(int(hs["toggles"]) == 8, "HUD 8 个开关按钮")
	_check(str(hs["stats_text"]).find("FPS") >= 0, "HUD 统计文本含 FPS")
	# 绑定纹理检查
	_check(_scene.get_mode_material(6).get_shader_parameter("u_height") != null, "模式 7 u_height 已绑定")
	_check(_scene.get_mode_material(7).get_shader_parameter("u_sw") != null, "模式 8 u_sw 已绑定")
	_check(_scene.get_mode_material(4).get_shader_parameter("u_flow") != null, "模式 5 u_flow 已绑定")
	_check(_scene.get_mode_material(0).get_shader_parameter("u_sheet") != null, "模式 1 u_sheet 已绑定")
	_check(_scene.ripple.multimesh != null and _scene.ripple.multimesh.instance_count == 64, "涟漪池 64 实例")
	_check(_scene.hud.ui_visible, "默认 UI 可见")
