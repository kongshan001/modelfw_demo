extends SceneTree
# 果冻泻湖岛 smoke：规格数字（5.2/1.3/0.3/蓝洞/8 礁/8 椰/5+1 别墅/4 分层）+ 约束 + 材质/开关/参数/时间/相机/UI/飞机日程/生物/自动演示。
# 用法：godot --headless --path godot-jelly-lagoon -s tools/smoke_jelly_lagoon.gd
# 末行 JELLY_LAGOON_SMOKE_OK checks=N failures=0；失败打印 FAIL 并以非 0 退出。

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
	print("— 基础 / 规格 —")
	_test_base()
	print("— 布局 / 计数 / 约束 —")
	_test_layout()
	print("— 材质 / 开关 / 参数 —")
	await _test_materials()
	print("— 时间 / 相机 / UI —")
	await _test_camera_ui()
	print("— 飞机日程 / 生物 —")
	_test_plane_creatures()
	print("— 自动演示 / 状态导出 —")
	await _test_autoplay_state()
	_scene.reset_demo(true)
	print("checks=%d failures=%d" % [_checks, _failures.size()])
	if _failures.is_empty():
		print("JELLY_LAGOON_SMOKE_OK")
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

func _test_base() -> void:
	_check(str(ProjectSettings.get_setting("rendering/renderer/rendering_method")) == "gl_compatibility", "渲染方法为 gl_compatibility")
	_check(int(ProjectSettings.get_setting("display/window/size/viewport_width")) == 1280, "视口宽 1280")
	_check(int(ProjectSettings.get_setting("display/window/size/viewport_height")) == 720, "视口高 720")
	_check(TerrainField.SIDE == 5.2, "方块边长 5.2")
	_check(TerrainField.HALF == 2.6, "方块半边长 2.6")
	_check(TerrainField.SEA_Y == 1.3, "海平面 1.3")
	_check(TerrainField.FLOOR_Y == 1.0, "泻湖底 1.0（水深 0.3）")
	_check(TerrainField.LAGOON_DEPTH == 0.3, "LAGOON_DEPTH 常量 0.3")
	var s: Dictionary = _scene.get_state()
	_check(str(s["gl"]["method"]) == "gl_compatibility", "state.gl.method = gl_compatibility")
	_check(s["gl"]["glow"] == true, "glow 开启")
	_check(s["gl"]["sky_shader"] == true, "自定义 sky shader")
	_check(s["gl"]["tonemap"] == true, "ACES 色调映射")
	_check(s["gl"]["direct_light_available"] == false, "GL 直射光 fallback 标注")
	_check(_scene.env.background_mode == Environment.BG_SKY, "WorldEnvironment BG_SKY")
	_check(_scene.sun is DirectionalLight3D and _scene.fill is DirectionalLight3D, "规范方向光节点存在（换机复测路径）")

func _test_layout() -> void:
	var f: TerrainField = _scene.diorama.field
	var st: Dictionary = _scene.get_state()["stats"]
	# 高度场数字
	var center_depth: float = TerrainField.SEA_Y - f.height_at(0.0, 0.0)
	_check(absf(center_depth - 0.30) < 0.025, "泻湖中心水深约 0.30（实测 %.3f）" % center_depth)
	_check(f.depth_at(TerrainField.BLUE_HOLE.x, TerrainField.BLUE_HOLE.y) > 0.55, "蓝洞深 > 0.55")
	_check(f.depth_at(TerrainField.BLUE_HOLE.x, TerrainField.BLUE_HOLE.y) > center_depth + 0.3, "蓝洞明显比泻湖深")
	_check(TerrainField.BLUE_HOLE.x > 1.2 and TerrainField.BLUE_HOLE.y > 1.2, "蓝洞在前方角落附近")
	_check(f.island_top_y() > TerrainField.SEA_Y + 0.2, "沙岛高于海平面 0.2+")
	_check(absf(f.island_top_y() - 1.62) < 0.12, "岛顶高度约 1.6")
	_check(f.height_at(-1.48, -1.48) > f.height_at(-1.0, -1.0), "岛心比岛缘高")
	var edge_ok := true
	for e in [Vector2(2.5, 0.0), Vector2(-2.5, 0.0), Vector2(0.0, 2.5), Vector2(0.0, -2.5)]:
		var hh: float = f.height_at(e.x, e.y)
		if hh > TerrainField.SEA_Y or hh < 0.9:
			edge_ok = false
	_check(edge_ok, "方块四边高度在海平面以下（水层可见）")
	# 计数
	_check(int(st["palms"]) == 8, "8 棵椰子树")
	_check(int(st["reefs"]) == 8, "8 座珊瑚礁")
	_check(int(st["villas_small"]) == 5, "5 间小别墅")
	_check(int(st["villas_big"]) == 1, "1 间末端大别墅")
	_check(int(st["strata_layers"]) == 4, "4 层糖果切面")
	_check(int(st["brain_corals"]) >= 8, "脑珊瑚 >= 8（%d）" % int(st["brain_corals"]))
	_check(int(st["branch_corals"]) >= 8, "枝状珊瑚 >= 8（%d）" % int(st["branch_corals"]))
	_check(int(st["sea_fans"]) >= 8, "海扇 >= 8（%d）" % int(st["sea_fans"]))
	_check(int(st["umbrellas"]) >= 2, "茅草伞 >= 2")
	_check(int(st["loungers"]) >= 4, "躺椅 >= 4")
	_check(int(st["fish"]) >= 30, "鱼群 >= 30（%d）" % int(st["fish"]))
	_check(int(st["rays"]) >= 2, "鳐 >= 2")
	_check(int(st["starfish"]) >= 4, "海星 >= 4")
	_check(int(st["boardwalk_planks"]) >= 30, "栈桥木板 >= 30（%d）" % int(st["boardwalk_planks"]))
	_check(int(st["shadow_blobs"]) >= 20, "接触影 >= 20（%d）" % int(st["shadow_blobs"]))
	_check(int(st["props_verts"]) > 10000, "道具合并网格顶点 > 10000")
	_check(int(st["terrain_verts"]) > 5000, "地形顶点 > 5000")
	_check(int(st["water_verts"]) > 5000, "水面顶点 > 5000")
	# 栈桥与岛
	_check(TerrainField.boardwalk_length() > 2.0, "栈桥长度 > 2.0")
	_check(TerrainField.BOARDWALK_A.distance_to(TerrainField.ISLAND_CENTER) < 1.4, "栈桥起点贴近沙岛")
	_check(TerrainField.boardwalk_distance(0.3, 0.2) < 0.2, "栈桥斜穿泻湖（中点附近在线上）")
	# 礁约束
	var reef_ok_block := true
	var reef_ok_island := true
	var reef_ok_board := true
	var reef_ok_hole := true
	for r in f.reefs:
		var p: Vector2 = r["pos"]
		if absf(p.x) > 2.3 or absf(p.y) > 2.3 or absf(p.x) + float(r["r"]) > 2.6 or absf(p.y) + float(r["r"]) > 2.6:
			reef_ok_block = false
		if p.distance_to(TerrainField.ISLAND_CENTER) < 1.25:
			reef_ok_island = false
		if TerrainField.boardwalk_distance(p.x, p.y) < 0.5:
			reef_ok_board = false
		if p.distance_to(TerrainField.BLUE_HOLE) < 0.78:
			reef_ok_hole = false
	_check(reef_ok_block, "8 礁均在方块内")
	_check(reef_ok_island, "8 礁不压沙岛")
	_check(reef_ok_board, "8 礁不压栈桥")
	_check(reef_ok_hole, "8 礁不压蓝洞")
	# 别墅
	var vl: Array = _scene.get_state()["villa_list"]
	_check(vl.size() == 6, "别墅列表 6 间")
	var sides: Array[float] = []
	var all_in_block := true
	var small_deck := 0.0
	var big_deck := 0.0
	for v in vl:
		var c: Vector3 = v["center"]
		if absf(c.x) > 2.55 or absf(c.z) > 2.55:
			all_in_block = false
		if bool(v["big"]):
			big_deck = float(v["deck_w"]) * float(v["deck_d"])
		else:
			sides.append(float(v["side"]))
			small_deck = float(v["deck_w"]) * float(v["deck_d"])
	_check(all_in_block, "6 间别墅都在方块范围")
	var alt_ok := true
	for i in range(1, sides.size()):
		if sides[i] == sides[i - 1]:
			alt_ok = false
	_check(alt_ok and sides.size() == 5, "5 间小别墅左右两侧交错")
	_check(sides[0] == 1.0 and sides[1] == -1.0, "交错方向从 +1 开始")
	_check(big_deck > small_deck * 1.8, "末端大别墅甲板明显更大（%.2f vs %.2f）" % [big_deck, small_deck])
	# 椰树
	var palms: Array = _scene.get_state()["palm_positions"]
	_check(palms.size() == 8, "palm_positions 8 个")
	var palm_ok := true
	var palm_dist_ok := true
	for i in palms.size():
		var pp: Vector2 = palms[i]
		if pp.distance_to(TerrainField.ISLAND_CENTER) > 1.05:
			palm_ok = false
		if _scene.diorama.field.height_at(pp.x, pp.y) < TerrainField.SEA_Y + 0.03:
			palm_ok = false
		for j in range(i + 1, palms.size()):
			if pp.distance_to(palms[j]) < 0.3:
				palm_dist_ok = false
	_check(palm_ok, "8 棵椰树都在沙岛陆地上")
	_check(palm_dist_ok, "椰树间距 > 0.3")
	# 4 层
	var names := ""
	for d in TerrainField.STRATA:
		names += str(d["name"]) + " "
	_check(names.contains("白沙") and names.contains("贝壳") and names.contains("焦糖") and names.contains("巧克力"), "四层名称：沙/贝壳/焦糖/巧克力")
	_check(TerrainField.STRATA[0]["bottom"] == TerrainField.STRATA[1]["top"], "分层 1-2 连续")
	_check(TerrainField.STRATA[1]["bottom"] == TerrainField.STRATA[2]["top"], "分层 2-3 连续")
	_check(TerrainField.STRATA[2]["bottom"] == TerrainField.STRATA[3]["top"], "分层 3-4 连续")
	_check(float(TerrainField.STRATA[3]["bottom"]) == 0.0, "巧克力层到方块底 0")
	# 生物水域约束
	var cr: Creatures = _scene.diorama.creatures
	var fish_ok := true
	for sc in cr.fish_schools:
		var c2: Vector2 = sc["center"]
		var rad: float = float(sc["radius"]) * 1.06
		if absf(c2.x) + rad > 2.6 or absf(c2.y) + rad > 2.6:
			fish_ok = false
		for k in 12:
			var a := TAU * float(k) / 12.0
			var px := c2.x + cos(a) * rad
			var pz := c2.y + sin(a) * rad
			if f.height_at(px, pz) > TerrainField.SEA_Y - 0.10:
				fish_ok = false
	_check(fish_ok, "鱼群环游范围都在水下、方块内")
	var rays_ok := true
	for rd in cr.ray_list:
		var c: Vector2 = rd["center"]
		var rr: float = float(rd["radius"]) + 0.2
		if absf(c.x) + rr > 2.6 or absf(c.y) + rr > 2.6:
			rays_ok = false
		if f.height_at(c.x, c.y) > TerrainField.SEA_Y - 0.15:
			rays_ok = false
	_check(rays_ok, "2 条鳐在蓝洞/深水区")
	_check(_scene.diorama.seaplane._pts.size() >= 12, "水上飞机路径 >= 12 点")

func _test_materials() -> void:
	var dm: Dictionary = _scene.diorama.mats
	for k in ["sky", "lit", "glow", "terrain", "strata", "water", "water_side", "creature", "ray", "shadow", "post"]:
		_check(dm.has(k) and dm[k] is ShaderMaterial, "材质存在：" + k)
	var water: ShaderMaterial = dm["water"]
	for u in ["time", "jelly_amp", "wave_amp", "gloss", "opacity_mult", "height_map", "poke_pos", "poke_time"]:
		_check(water.get_shader_parameter(u) != null or u == "time", "水面 uniform：" + u)
	var terrain: ShaderMaterial = dm["terrain"]
	var reefs_u = terrain.get_shader_parameter("reefs")
	_check(reefs_u != null and (reefs_u as Array).size() == 8, "地形 reefs[8] uniform")
	_check(float(terrain.get_shader_parameter("reef_count")) == 8.0, "reef_count = 8")
	_check(dm["strata"].get_shader_parameter("focus") != null, "strata focus uniform")
	_check(dm["post"].get_shader_parameter("saturation") != null, "post saturation uniform")
	_check(dm["sky"].get_shader_parameter("star_amount") != null, "sky star_amount uniform")
	_check(absf(float((dm["creature"] as ShaderMaterial).get_shader_parameter("wing_amp")) - 0.0) < 0.001, "鱼材质无翼扇")
	_check(float((dm["ray"] as ShaderMaterial).get_shader_parameter("wing_amp")) > 0.01, "鳐材质有翼扇")
	# shader 编译（headless 编译器）
	var shaders := ["sky", "lit_lowpoly", "terrain", "water", "water_side", "strata", "creature", "shadow_blob", "post_grade"]
	for nm in shaders:
		var sh := load("res://shaders/%s.gdshader" % nm) as Shader
		var ul := sh.get_shader_uniform_list() if sh != null else []
		_check(sh != null and ul.size() > 0, "shader 编译通过：" + nm)
	# 开关 / 参数 → uniform
	_scene.set_toggle("jelly", false)
	_scene.diorama.advance(0.016, _scene.toggles, _scene.params)
	_check(absf(float(water.get_shader_parameter("jelly_amp"))) < 0.001, "关果冻晃动 → jelly_amp = 0")
	_check(absf(float(water.get_shader_parameter("wave_amp")) - 1.0) < 0.001, "关果冻晃动不影响 wave_amp")
	_scene.set_toggle("jelly", true)
	_scene.set_toggle("waves", false)
	_scene.diorama.advance(0.016, _scene.toggles, _scene.params)
	_check(absf(float(water.get_shader_parameter("wave_amp"))) < 0.001, "关波浪 → wave_amp = 0")
	_check(absf(float(water.get_shader_parameter("jelly_amp")) - 1.0) < 0.001, "关波浪不影响 jelly_amp")
	_scene.set_toggle("waves", true)
	_scene.set_slider("jelly_wobble", 1.6)
	_scene.set_slider("wave_height", 0.5)
	_scene.set_slider("gloss", 1.4)
	_scene.set_slider("jelly_opacity", 0.6)
	_scene.diorama.advance(0.016, _scene.toggles, _scene.params)
	_check(absf(float(water.get_shader_parameter("jelly_amp")) - 1.6) < 0.001, "滑条 果冻弹性 1.6 → jelly_amp")
	_check(absf(float(water.get_shader_parameter("wave_amp")) - 0.5) < 0.001, "滑条 波浪高度 0.5 → wave_amp")
	_check(absf(float(water.get_shader_parameter("gloss")) - 1.4) < 0.001, "滑条 果冻高光 1.4 → gloss")
	_check(absf(float(water.get_shader_parameter("opacity_mult")) - 0.6) < 0.001, "滑条 果冻通透 0.6 → opacity_mult")
	_check(absf(float((dm["shadow"] as ShaderMaterial).get_shader_parameter("strength")) - 0.52) < 0.001, "白天接触影强度 0.52")
	# 点击果冻
	_scene.diorama.set_poke(0.4, -0.3)
	_scene.diorama.advance(0.016, _scene.toggles, _scene.params)
	var pp = water.get_shader_parameter("poke_pos")
	_check(pp is Vector2 and (pp as Vector2).distance_to(Vector2(0.4, -0.3)) < 0.001, "poke_pos 写入水面 uniform")
	_check(float(water.get_shader_parameter("poke_time")) > -10.0, "poke_time 更新")
	_scene.reset_demo(true)
	await process_frame
	await process_frame

func _test_camera_ui() -> void:
	var rig: CameraRig = _scene.rig
	var hud: JellyHud = _scene.hud
	_check(_scene.toggles.size() == 5, "5 个开关")
	_check(_scene.params.size() == 4, "4 个参数滑条")
	_check(_scene.get_state()["toggles"]["jelly"] == true, "默认 果冻晃动 开")
	_check(_scene.get_state()["toggles"]["waves"] == true, "默认 波浪 开")
	_check(_scene.get_state()["toggles"]["plane"] == true, "默认 水上飞机 开")
	_check(_scene.get_state()["toggles"]["cut_view"] == false, "默认 切面分层 关")
	_check(CameraRig.PRESETS.size() == 7, "7 个机位预设")
	_check(rig.preset_name == "overview", "默认机位 overview")
	# 机位
	_scene.set_camera_preset("island", true)
	_check(rig.preset_name == "island" and rig.target.distance_to(CameraRig.PRESETS["island"]["target"]) < 0.01, "切机位 island（即时）")
	_scene.set_camera_preset("cut", true)
	_check(rig.preset_name == "cut" and absf(rig.pitch - deg_to_rad(5.0)) < 0.01, "切机位 cut（低角度 5°）")
	_scene.set_camera_preset("overview", true)
	# 切面分层
	_scene.set_toggle("cut_view", true)
	_check(hud.strata_visible == true and hud.strata_panel.visible, "切面分层：显示分层图例")
	_check(rig.preset_name == "cut", "切面分层：自动切到 cut 机位")
	_scene._process(0.1)
	_check(_scene.diorama.strata_focus > 0.05, "切面分层：strata focus 上升（%.2f）" % _scene.diorama.strata_focus)
	_scene.set_toggle("cut_view", false)
	await _wait(2)
	_check(hud.strata_visible == false, "关切面分层：隐藏图例")
	_check(rig.preset_name != "cut", "关切面分层：回到之前机位（%s）" % rig.preset_name)
	# 自动巡演
	var yaw0: float = rig.yaw_goal
	_scene.set_toggle("auto_tour", true)
	for _i in 6:
		_scene._process(0.05)
	_check(rig.auto_tour == true and absf(rig.yaw_goal - yaw0) > 0.01, "自动巡演：yaw 推进")
	var yaw1: float = rig.yaw_goal
	_scene.set_toggle("auto_tour", false)
	for _i in 4:
		_scene._process(0.05)
	_check(absf(rig.yaw_goal - yaw1) < 0.001, "关自动巡演：yaw 停止")
	# 鼠标输入
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(640, 360)
	rig.handle_input(press)
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(40, 10)
	motion.position = Vector2(680, 370)
	rig.handle_input(motion)
	_check(absf(rig.yaw_goal - yaw1) > 0.01, "左键拖拽改变 yaw")
	_check(rig.preset_name == "free", "拖拽后进入自由机位")
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = Vector2(680, 370)
	rig.handle_input(release)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	var d0: float = rig.dist_goal
	rig.handle_input(wheel)
	_check(rig.dist_goal < d0, "滚轮上滚拉近 zoom")
	rig.dist_goal = 1.0
	rig.handle_input(wheel)
	_check(rig.dist_goal >= 1.8, "zoom 下限 1.8")
	_scene.set_camera_preset("overview", true)
	# 时间
	_scene.set_time_mode(1, true)
	var st1: Dictionary = _scene.get_state()
	_check(st1["time_name"] == "黄昏", "时间切到 黄昏")
	var sd_dusk: Vector3 = _scene.palette_cur["sun_dir"]
	_scene.set_time_mode(2, true)
	var st2: Dictionary = _scene.get_state()
	_check(st2["time_name"] == "夜晚", "时间切到 夜晚")
	_check(float(_scene.palette_cur["star_amount"]) > 0.5, "夜晚星空开启")
	_check(float(_scene.palette_cur["sun_energy"]) < 0.7, "夜晚主光变弱")
	_scene.set_time_mode(0, true)
	_check(_scene.get_state()["time_name"] == "白天", "时间回到 白天")
	var sd_day: Vector3 = _scene.palette_cur["sun_dir"]
	_check(sd_dusk.y < sd_day.y, "黄昏太阳更低")
	# 非瞬时过渡
	_scene.set_time_mode(2, false)
	_check(_scene.palette_blend < 0.5, "切换时间开始平滑过渡")
	for _i in 8:
		_scene._process(0.2)
	_check(_scene.palette_blend >= 1.0, "时间过渡完成")
	await process_frame
	_scene.set_time_mode(0, true)
	# UI
	_check(hud.toggle_controls.size() == 5, "HUD 5 个开关控件")
	_check(hud.slider_controls.size() == 4, "HUD 4 个滑条")
	_check(hud.camera_buttons.size() == 7, "HUD 7 个机位按钮")
	_check(hud.time_buttons.size() == 3, "HUD 3 个时间按钮")
	_check(hud.plane_rows.size() == 4, "HUD 日程表 4 行")
	hud.toggle_ui()
	_check(hud.visible == false, "H 隐藏界面")
	hud.toggle_ui()
	_check(hud.visible == true, "H 恢复界面")
	_scene._on_hud_action("reset")
	await _wait(2)
	_check(rig.preset_name == "overview", "重置 → overview")
	# 参数面板
	_scene._on_hud_action("camera:island")
	_check(rig.preset_name == "island", "action camera:island 生效")
	_scene._on_hud_action("time:1")
	_check(_scene.time_index == 1, "action time:1 生效")
	_scene.reset_demo(true)
	await _wait(2)
	await _wait(20)
	_check(hud.stats_label.text.contains("FPS"), "HUD 统计文本更新")
	_check(str(hud.get_state()["plane_phase_text"]) != "", "HUD 日程阶段文本非空")

func _test_plane_creatures() -> void:
	var sp: Seaplane = _scene.diorama.seaplane
	var cr: Creatures = _scene.diorama.creatures
	_check(sp.CYCLE == 34.0 and sp.DOCK_TIME == 3.0 and sp.FLIGHT_TIME == 28.0, "飞机日程 34 s（停泊 3 + 飞行 28）")
	sp.set_schedule_time(1.0)
	sp.update(0.0)
	var i0: Dictionary = sp.schedule_info()
	_check(i0["phase"] == "停泊" and float(i0["altitude_above_sea"]) < 0.1, "t=1 s 停泊在水面")
	sp.set_schedule_time(8.0)
	sp.update(0.0)
	var i1: Dictionary = sp.schedule_info()
	_check(i1["phase"] == "滑行起飞" and float(i1["altitude_above_sea"]) > 0.05, "t=8 s 滑行起飞（离水 %.2f）" % float(i1["altitude_above_sea"]))
	sp.set_schedule_time(10.0)
	sp.update(0.0)
	_check(float(sp.schedule_info()["altitude_above_sea"]) > 0.3, "t=10 s 已爬升（离水 %.2f）" % float(sp.schedule_info()["altitude_above_sea"]))
	sp.set_schedule_time(16.0)
	sp.update(0.0)
	var i2: Dictionary = sp.schedule_info()
	_check(i2["phase"] == "绕场巡航" and float(i2["altitude_above_sea"]) > 1.5, "t=16 s 绕场巡航（高度 %.2f）" % float(i2["altitude_above_sea"]))
	sp.set_schedule_time(28.0)
	sp.update(0.0)
	var i3: Dictionary = sp.schedule_info()
	_check(i3["phase"] == "降落进场" and float(i3["altitude_above_sea"]) < 1.5, "t=28 s 降落进场")
	var p_a: Vector3 = sp.position
	sp.set_schedule_time(16.3)
	sp.update(0.0)
	var p_b: Vector3 = sp.position
	_check(p_a.distance_to(p_b) > 0.01, "飞机沿路径移动")
	var pa0: float = sp.prop_angle
	sp.set_schedule_time(16.0)
	sp.update(0.2)
	_check(sp.prop_angle != pa0, "螺旋桨旋转")
	_check(sp.prop_mi != null and sp.body_mi != null, "飞机网格/螺旋桨节点存在")
	# 开关飞机
	_scene.set_toggle("plane", false)
	_scene.diorama.advance(0.2, _scene.toggles, _scene.params)
	_check(sp.running == false and sp.schedule_info()["phase"] == "日程暂停", "关水上飞机 → 日程暂停")
	_check(float(sp.schedule_time) == 0.0 and sp.altitude_above_sea < 0.1, "关飞机 → 停泊在水面")
	_scene.set_toggle("plane", true)
	_scene.diorama.advance(0.2, _scene.toggles, _scene.params)
	_check(sp.running == true, "开水上飞机 → 日程恢复")
	# 生物
	_check(cr.fish_schools.size() == 3, "3 群鱼")
	_check(cr.fish_total == 46, "46 条鱼")
	_check(cr.ray_list.size() == 2, "2 条鳐")
	var mm: MultiMesh = cr.fish_schools[0]["mm"]
	_check(mm.instance_count == 16 and (cr.fish_schools[0]["phase"] as Array).size() == 16, "MultiMesh 鱼群实例 16（相位/缩放数据完整）")
	cr.update(1.0)
	cr.update(2.5)
	var ray_node: MeshInstance3D = cr.ray_list[0]["node"]
	cr.update(1.0)
	var rp_a: Vector3 = ray_node.position
	cr.update(2.0)
	var rp_b: Vector3 = ray_node.position
	_check(rp_a.distance_to(rp_b) > 0.01, "鳐鱼节点移动")
	_check(cr.fish_material != null and cr.ray_material != null, "生物材质存在")

func _test_autoplay_state() -> void:
	var st: Dictionary = _scene.get_state()
	_check(st.has("gl") and st["gl"]["method"] == "gl_compatibility", "get_state 导出 gl 信息")
	_check(st["stats"]["palms"] == 8 and st["stats"]["reefs"] == 8, "get_state stats 计数正确")
	_check(_scene.AUTOPLAY_END >= 10.0 and _scene.AUTOPLAY_END <= 15.0, "自动演示时长在 10–15 s")
	_check(_scene.has_method("_start_autoplay") and _scene.has_method("_tick_autoplay"), "自动演示入口存在")
	_scene._autoplay = false
	_check(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME) >= 0, "性能监视器可用")
	_check(CameraRig.PRESET_ORDER.size() == 7, "PRESET_ORDER 7 项")
	_check(CameraRig.PRESET_ORDER.has("cut") and CameraRig.PRESET_ORDER.has("plane") and CameraRig.PRESET_ORDER.has("jelly"), "机位含 cut/plane/jelly")
	_check(TerrainField.STRATA.size() == 4, "STRATA 4 条")
	_check(int(_scene.get_state()["hud"]["toggle_count"]) == 5, "state.hud.toggle_count = 5")
	_check(_scene.hud.schedule_panel != null and _scene.hud.params_panel != null, "HUD 面板节点存在")
