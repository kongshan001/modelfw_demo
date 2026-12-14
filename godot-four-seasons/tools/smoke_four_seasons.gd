extends SceneTree
# 四季山谷 smoke：纯逻辑（昼夜/时段过渡/季节过渡/天气/闪电/视觉推导）
# + 主场景（角色/移动/相机/天气粒子/灯光/UI/巡演配置/shader 编译/GL fallback）。
# 用法：godot --headless --path godot-four-seasons -s tools/smoke_four_seasons.gd
# 末行 FOUR_SEASONS_SMOKE_OK。

const SIM := preload("res://scripts/season_sim.gd")
const RIG := preload("res://scripts/character_rig.gd")

var _checks := 0
var _failures: Array[String] = []
var _scene

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(_scene)
	await process_frame
	await process_frame
	print("— 纯逻辑：初始 / 时间 / 时段 —")
	_test_initial_and_time()
	_test_tod_presets()
	_test_day_curve()
	print("— 纯逻辑：季节 / 天气 / 闪电 —")
	_test_seasons()
	_test_weather()
	print("— 场景 / 角色 / 移动 / 相机 —")
	_test_character()
	_test_movement()
	_test_camera()
	print("— 世界节点 / 状态切换 / UI / 巡演 —")
	_test_world()
	_test_scene_states()
	_test_ui_and_tour()
	_test_gl_and_env()
	print("— Shader 编译 / 程序化回退 —")
	_test_shaders()
	_test_procedural_fallback()
	print("checks=%d failures=%d" % [_checks, _failures.size()])
	if _failures.is_empty():
		print("FOUR_SEASONS_SMOKE_OK")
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

func _approx(a: float, b: float, eps: float = 0.002) -> bool:
	return absf(a - b) <= eps

func _fresh():
	return SIM.new()

# ---------------------------------------------------------------- 纯逻辑

func _test_initial_and_time() -> void:
	var s = _fresh()
	_check(_approx(s.hour, 9.5), "初始 hour 9.5")
	_check(s.tod_name() == "noon", "初始 tod noon")
	_check(s.tod_display_name() == "正午", "tod 显示 正午")
	_check(s.season_target == 0 and s.weather_target == 0, "初始春/晴")
	_check(s.auto_cycle == true, "初始自动昼夜开")
	_check(_approx(SIM.SEASON_DURATION, 1.4) and _approx(SIM.WEATHER_DURATION, 1.0) and _approx(SIM.TOD_DURATION, 1.2), "过渡时长常量")
	_check(_approx(SIM.DAY_SECONDS, 180.0), "昼夜整轮 180s")
	_check(_approx(SIM.HOURS_PER_SECOND, 24.0 / 180.0), "HOURS_PER_SECOND")
	s.advance(10.0)
	_check(_approx(s.hour, 9.5 + 10.0 * 24.0 / 180.0), "advance(10) 推进 1.333h")
	s.advance(170.0)
	_check(_approx(s.hour, 9.5 + 1.0 * 24.0) or _approx(s.hour, 9.5), "advance 一整轮回到同一时刻")
	s.set_hour_instant(6.2)
	_check(s.tod_name() == "dawn", "6.2 → dawn")
	s.set_hour_instant(12.0)
	_check(s.tod_name() == "noon", "12 → noon")
	s.set_hour_instant(17.8)
	_check(s.tod_name() == "dusk", "17.8 → dusk")
	s.set_hour_instant(22.5)
	_check(s.tod_name() == "night", "22.5 → night")
	s.set_hour_instant(2.0)
	_check(s.tod_name() == "night", "2.0 → night")
	s.set_hour_instant(9.5)
	_check(s.time_string() == "09:30", "time_string 09:30")
	s.auto_cycle = false
	var h0: float = s.hour
	s.advance(5.0)
	_check(_approx(s.hour, h0), "自动昼夜关时不推进")
	s.auto_cycle = true
	s.advance(3.0)
	_check(s.hour > h0 + 0.3, "自动昼夜开时推进")

func _test_tod_presets() -> void:
	var s = _fresh()
	_check(s.set_tod_preset("dawn") == true, "set_tod_preset dawn 返回 true")
	_check(s.auto_cycle == false, "手动时段暂停自动昼夜")
	s.advance(0.6)
	_check(s.hour < 9.5 and s.hour > 6.2, "黎明过渡中途 hour 在两端之间")
	s.advance(2.0)
	_check(_approx(s.hour, 6.2), "黎明过渡完成 = 6.2")
	_check(s.set_tod_preset("noon", true) == true and _approx(s.hour, 12.0), "instant noon")
	_check(s.set_tod_preset("dusk", true) == true and _approx(s.hour, 17.8), "instant dusk")
	_check(s.set_tod_preset("night", true) == true and _approx(s.hour, 22.5), "instant night")
	_check(s.set_tod_preset("nope") == false, "未知时段返回 false")
	s.set_hour_instant(0.2)
	s.auto_cycle = false
	s.set_hour_target(1.0)
	s.advance(2.0)
	_check(_approx(s.hour, 1.0), "set_hour_target 过渡到 1.0")
	s.set_hour_instant(6.0)
	s.auto_cycle = false
	s.transition_scale = 0.5
	s.set_hour_target(12.0)
	s.advance(0.4)
	var mid: float = s.hour
	_check(mid > 6.5 and mid < 11.5, "transition_scale 0.5 缩短时段过渡")
	s.advance(0.8)
	_check(_approx(s.hour, 12.0), "时段过渡结束 12.0")

func _test_day_curve() -> void:
	var s = _fresh()
	s.set_weather(0, true)
	s.set_season(0, true)
	s.set_hour_instant(12.0)
	var v_noon: Dictionary = s.compute_visuals()
	_check(s.sun_vector().y > 0.9, "正午太阳高悬 y>0.9")
	_check(s.key_is_moon() == false, "正午非月光")
	_check(s.key_direction().y > 0.8, "正午 key_dir 朝上")
	_check(float(v_noon["sun_disc"]) > 0.9, "正午 sun_disc>0.9")
	_check(_approx(float(v_noon["star"]), 0.0), "正午无星")
	_check(_approx(float(v_noon["lamp"]), 0.0), "正午灯灭")
	_check(_approx(float(v_noon["firefly"]), 0.0), "正午无萤火")
	_check((v_noon["sky_top"] as Color).b > (v_noon["sky_top"] as Color).r, "正午天顶偏蓝")
	_check(_approx((v_noon["moon_dir"] as Vector3).dot(s.sun_vector()), -1.0, 0.001), "月亮 = -太阳")
	s.set_hour_instant(22.5)
	var v_night: Dictionary = s.compute_visuals()
	_check(s.sun_vector().y < -0.5, "夜晚太阳在地平线下")
	_check(s.key_is_moon() == true, "夜晚用月光")
	_check(s.key_direction().y > 0.3, "月光 key_dir 朝上")
	_check(float(v_night["star"]) > 0.9, "夜晚星空 1")
	_check(float(v_night["moon_glow"]) > 0.9, "夜晚月亮辉光 1")
	_check(_approx(float(v_night["lamp"]), 1.0), "夜晚灯 1")
	_check(_approx(float(v_night["firefly"]), 1.0), "夜晚萤火 1")
	_check(_approx(float(v_night["sun_disc"]), 0.0), "夜晚无太阳盘")
	_check((v_night["sky_top"] as Color).get_luminance() < 0.1, "夜晚天顶很暗")
	_check((v_night["key_color"] as Color).b > (v_night["key_color"] as Color).r, "夜晚月光偏冷蓝")
	_check(float(v_night["exposure"]) > float(v_noon["exposure"]), "夜晚曝光 > 正午")
	s.set_hour_instant(6.2)
	var v_dawn: Dictionary = s.compute_visuals()
	_check(s.sun_vector().x > 0.8, "黎明太阳在东侧")
	_check(s.key_direction().y < 0.35, "黎明 key_dir 低角度")
	_check((v_dawn["key_color"] as Color).r > (v_dawn["key_color"] as Color).b, "黎明主光偏暖")
	_check((v_dawn["sky_horizon"] as Color).r > (v_dawn["sky_horizon"] as Color).b, "黎明地平线偏暖")
	s.set_hour_instant(17.8)
	var v_dusk: Dictionary = s.compute_visuals()
	_check(s.sun_vector().x < -0.8, "黄昏太阳在西侧")
	_check((v_dusk["key_color"] as Color).r > (v_dusk["key_color"] as Color).b, "黄昏主光偏暖")
	_check((v_dusk["sky_horizon"] as Color).r > (v_dusk["sky_horizon"] as Color).b, "黄昏地平线偏橙")
	_check(float(v_dusk["lamp"]) > 0.4, "黄昏灯已半亮")
	_check(float(v_noon["key_energy"]) > float(v_dusk["key_energy"]), "正午光能 > 黄昏")
	_check(float(v_dusk["key_energy"]) > float(v_night["key_energy"]), "黄昏光能 > 夜晚")
	_check(float(v_noon["key_energy"]) > float(v_dawn["key_energy"]), "正午光能 > 黎明")
	_check(float(v_noon["fog_density"]) < float(v_dawn["fog_density"]), "正午雾 < 黎明雾")
	_check(v_noon.size() >= 45, "visuals 字段数 >= 45 (实际 %d)" % v_noon.size())
	for k in ["hour", "tod", "season", "weather", "sun_dir", "key_dir", "key_color", "key_energy",
			"sky_top", "sky_horizon", "sky_ground", "fog_color", "fog_density", "exposure",
			"star", "lamp", "firefly", "moon_glow", "leaf_a", "leaf_b", "leaf_retention", "blossom",
			"ground_tint", "grass_target", "water_shallow", "water_deep", "flower_amount", "ice",
			"rain", "snowfall", "wind", "cloud", "snow_cover", "lightning", "petal_amount", "leaf_amount",
			"saturation", "contrast", "vignette", "fill_color", "fill_energy", "ambient_sky", "ambient_ground"]:
		_check(v_noon.has(k), "visuals 含字段 " + k)

func _test_seasons() -> void:
	var s = _fresh()
	s.set_weather(0, true)
	_check(s.set_season(2) == true, "set_season autumn true")
	_check(s.season_target == 2, "season_target=2")
	s.advance(0.7)
	_check(s.season_weights[2] > 0.05 and s.season_weights[2] < 0.95, "季节过渡中途权重在 0..1")
	var wsum: float = s.season_weights[0] + s.season_weights[1] + s.season_weights[2] + s.season_weights[3]
	_check(_approx(wsum, 1.0, 0.01), "季节权重和=1")
	s.advance(1.0)
	_check(_approx(s.season_weights[2], 1.0, 0.001) and _approx(s.season_weights[0], 0.0, 0.001), "季节过渡完成=秋")
	_check(s.set_season(-1) == false and s.set_season(4) == false, "非法季节返回 false")
	_check(s.set_season(3, true) == true and _approx(s.season_weights[3], 1.0), "instant 冬")
	_check(SIM.SEASON_NAMES == ["春", "夏", "秋", "冬"], "季节中文名")

	s.set_season(0, true)
	s.set_hour_instant(12.0)
	var vs: Dictionary = s.compute_visuals()
	_check((vs["leaf_a"] as Color).g > (vs["leaf_a"] as Color).r, "春叶偏嫩绿")
	_check(float(vs["leaf_retention"]) >= 0.99, "春叶保留 1")
	_check(_approx(float(vs["flower_amount"]), 1.0), "春花满开 1.0")
	_check(float(vs["blossom"]) >= 0.1, "春 blossom 比例")
	_check(float(vs["petal_amount"]) > 0.3, "春花瓣雨 > 0")
	_check(_approx(float(vs["snow_cover"]), 0.0), "春无积雪")
	_check(_approx(float(vs["ice"]), 0.0), "春水不结冰")
	_check(vs["season_name"] == "春", "season_name 春")

	s.set_season(1, true)
	var vu: Dictionary = s.compute_visuals()
	_check((vu["leaf_a"] as Color).g > (vu["leaf_a"] as Color).r, "夏叶偏深绿")
	_check((vu["leaf_a"] as Color).get_luminance() < (vs["leaf_a"] as Color).get_luminance(), "夏叶比春叶深")
	_check(_approx(float(vu["leaf_retention"]), 1.0), "夏叶保留 1")
	_check(_approx(float(vu["flower_amount"]), 0.55), "夏花 0.55")
	_check(_approx(float(vu["snow_cover"]), 0.0), "夏无积雪")
	_check(_approx(float(vu["ice"]), 0.0), "夏不结冰")

	s.set_season(2, true)
	var va: Dictionary = s.compute_visuals()
	_check((va["leaf_a"] as Color).r > (va["leaf_a"] as Color).b, "秋叶偏红橙")
	_check((va["leaf_b"] as Color).r > (va["leaf_b"] as Color).g, "秋第二色偏金")
	_check(float(va["leaf_amount"]) > 0.5, "秋落叶量 > 0.5")
	_check((va["ground_tint"] as Color).r > (va["ground_tint"] as Color).g, "秋地表染色偏金")
	_check(float(va["flower_amount"]) < 0.3, "秋花稀少")
	_check(va["season_name"] == "秋", "season_name 秋")

	s.set_season(3, true)
	var vw: Dictionary = s.compute_visuals()
	_check(float(vw["leaf_retention"]) <= 0.1, "冬叶保留 <=0.1（枯枝）")
	_check(float(vw["snow_cover"]) >= 0.5, "冬基础积雪 >= 0.5")
	_check(float(vw["ice"]) >= 0.9, "冬水面结冰 >= 0.9")
	_check(_approx(float(vw["flower_amount"]), 0.0), "冬花 0")
	_check(vw["season_name"] == "冬", "season_name 冬")
	# 过渡中途再切目标不跳变
	s.set_season(0)
	s.advance(0.5)
	s.set_season(2)
	s.advance(0.05)
	_check(s.season_weights[2] < 0.2, "打断过渡切新目标不跳变")
	s.set_season(0, true)

func _test_weather() -> void:
	var s = _fresh()
	s.set_season(0, true)
	s.set_hour_instant(12.0)
	var vc: Dictionary = s.compute_visuals()
	_check(_approx(float(vc["rain"]), 0.0) and _approx(float(vc["snowfall"]), 0.0) and _approx(float(vc["wind"]), 0.0), "初始晴：雨雪风 0")
	_check(vc["weather_name"] == "晴", "weather_name 晴")
	var fog_clear: float = float(vc["fog_density"])

	_check(s.set_weather(1) == true and s.weather_target == 1, "set_weather rain")
	s.advance(0.5)
	_check(s.weather_weights[1] > 0.1 and s.weather_weights[1] < 0.9, "天气过渡中途")
	s.advance(1.0)
	var vr: Dictionary = s.compute_visuals()
	_check(_approx(float(vr["rain"]), 1.0, 0.001), "雨权重 1")
	_check(_approx(float(vr["snowfall"]), 0.0) and _approx(float(vr["wind"]), 0.0), "雨时无雪无风")
	_check(vr["weather_name"] == "雨", "weather_name 雨")
	_check(float(vr["fog_density"]) > fog_clear, "雨雾 > 晴雾")
	_check(float(vr["cloud"]) > 0.5, "雨云量 > 0.5")

	s.set_weather(2, true)
	var vn: Dictionary = s.compute_visuals()
	_check(_approx(float(vn["snowfall"]), 1.0), "雪权重 1")
	_check(float(vn["snow_cover"]) >= 0.99, "雪天气积雪=1")
	_check(float(vn["fog_density"]) > fog_clear, "雪雾 > 晴雾")
	_check(_approx(float(vn["ice"]), 0.0), "春天下雪不结冰")
	_check(vn["weather_name"] == "雪", "weather_name 雪")

	s.set_weather(0, true)
	var vw: Dictionary = s.compute_visuals()
	_check(_approx(float(vw["rain"]), 0.0) and _approx(float(vw["snowfall"]), 0.0), "切回晴清零")
	s.set_weather(3, true)
	var vv: Dictionary = s.compute_visuals()
	_check(_approx(float(vv["wind"]), 1.0), "风权重 1")
	_check(float(vv["fog_density"]) > fog_clear, "风雾 > 晴雾")
	_check(float(vv["petal_amount"]) > float(vc["petal_amount"]), "春风 > 春晴（花瓣更多）")
	_check(s.set_weather(9) == false, "非法天气返回 false")
	_check(SIM.WEATHER_NAMES == ["晴", "雨", "雪", "风"], "天气中文名")

	# 秋 + 风
	s.set_season(2, true)
	s.set_weather(0, true)
	var va_clear: Dictionary = s.compute_visuals()
	s.set_weather(3, true)
	var va_wind: Dictionary = s.compute_visuals()
	_check(float(va_wind["leaf_amount"]) > float(va_clear["leaf_amount"]), "秋风 > 秋晴（落叶更多）")
	# 冬 + 夜 + 雪 组合
	s.set_season(3, true)
	s.set_weather(2, true)
	s.set_hour_instant(22.5)
	var vwn: Dictionary = s.compute_visuals()
	_check(float(vwn["snow_cover"]) >= 0.99 and float(vwn["ice"]) >= 0.9, "冬夜雪：积雪/结冰")
	_check(float(vwn["lamp"]) >= 0.99 and float(vwn["star"]) >= 0.3, "冬夜雪：灯全亮 / 星被云削弱仍可见")
	_check(float(vwn["firefly"]) > 0.05, "雪夜仍有少量萤火（衰减）")
	# 闪电
	s.set_season(1, true)
	s.set_weather(1, true)
	_check(s.lightning_at(1.0) > 0.8, "夏季阵雨 t=1.0 闪电主脉冲")
	_check(s.lightning_at(3.0) < 0.01, "夏季阵雨 t=3.0 无闪")
	_check(_approx(s.lightning_at(1.0), s.lightning_at(1.0)), "闪电确定性")
	s.set_season(0, true)
	_check(s.lightning_at(1.0) < 0.01, "春雨无闪电")
	s.set_season(1, true)
	s.set_weather(0, true)
	_check(s.lightning_at(1.0) < 0.01, "夏晴无闪电")
	s.set_season(0, true)
	s.set_weather(0, true)
	s.set_hour_instant(12.0)

# ---------------------------------------------------------------- 角色 / 移动 / 相机

func _test_character() -> void:
	_scene.debug_apply(0, "noon", 0, {"char_pos": Vector2(3.6, 8.0), "char_yaw": -0.1, "ui": false, "toast_off": true})
	var ch = _scene.character
	var info: Dictionary = ch.get_info()
	_check(str(info["source"]) == "cc0_kaykit_rogue", "公开回退角色 = cc0_kaykit_rogue（实际 %s）" % str(info["source"]))
	_check(bool(info["fallback"]) == true, "fallback=true（非私有）")
	_check(bool(info["has_animation_player"]) == true, "有 AnimationPlayer")
	_check(_approx(float(info["height"]), 1.72, 0.04), "AABB 缩放后身高≈1.72 (实际 %.3f)" % float(info["height"]))
	_check(_approx(float(info["foot_y"]), 0.0, 0.04), "脚底 y≈0 (实际 %.3f)" % float(info["foot_y"]))
	_check(float(info["scale"]) > 0.1, "scale 有效")
	_check(_approx(float(info["yaw_fix_deg"]), 0.0, 0.01), "KayKit 无需 yaw 修正")
	_check(bool(info["custom_shader"]) == true and int(info["shader_materials"]) > 0, "角色使用自算光照 shader（不依赖 GL 直射光）")
	_check(_scene.character.char_materials.size() > 0 and _scene.character.char_materials[0].shader != null, "角色 shader 材质已覆盖")
	_check(_approx(float(_scene.character.char_materials[0].get_shader_parameter("sun_energy")), float(_scene.visuals["key_energy"]), 0.05), "角色 shader 跟随主光能量")
	var clips: Dictionary = info["clips"]
	for act in ["idle", "walk", "run", "slash", "dance"]:
		_check(clips.has(act) and str(clips[act]) != "", "动画映射 %s" % act)
	_check(str(clips.get("idle", "")) == "Idle", "idle clip = Idle")
	_check(str(clips.get("walk", "")) == "Walking_A", "walk clip = Walking_A")
	_check(str(clips.get("run", "")) == "Running_A", "run clip = Running_A")
	_check(str(clips.get("slash", "")).contains("Slice"), "slash clip 含 Slice")
	_check(str(clips.get("dance", "")) == "Cheer", "dance clip = Cheer")
	var ap: AnimationPlayer = ch.anim_player
	_check(ap != null, "anim_player 引用存在")
	if ap != null:
		for loop_act in ["idle", "walk", "run"]:
			var anim: Animation = ap.get_animation(str(clips[loop_act]))
			_check(anim != null and anim.loop_mode == Animation.LOOP_LINEAR, "%s 循环 LOOP_LINEAR" % loop_act)
	var pdir: String = str(info["private_dir"])
	_check(pdir != "" and not pdir.contains("modelfw_demo") and not pdir.begins_with("res://"), "私有目录在 repo 外")
	var cand: String = ch.resolve_private_candidate()
	_check(cand == "" or FileAccess.file_exists(cand), "私有候选路径存在或为空（当前空 = 阻塞回退）")
	_check(ch.find_glb_in_dir("") == "" and ch.find_glb_in_dir("/nonexistent_xyz_dir") == "", "空/不存在目录探测安全返回空")
	# normalize_plan 纯函数
	var plan: Dictionary = ch.normalize_plan(AABB(Vector3(-0.5, 0.5, -0.2), Vector3(1.0, 3.0, 0.8)), 1.72)
	_check(_approx(float(plan["scale"]), 1.72 / 3.0, 0.0001), "normalize_plan scale")
	_check(_approx(float(plan["offset"].y), -0.5, 0.0001), "normalize_plan 脚底 offset")
	_check(_approx(float(plan["offset"].z), -0.2, 0.0001), "normalize_plan 居中 offset z")
	_check(_approx(float(plan["height"]), 1.72, 0.0001), "normalize_plan height=1.72")
	# 动作 / 循环状态机
	_check(ch.play_action("slash") == true, "触发 slash")
	_check(ch.is_busy() == true and str(ch.get_info()["action"]) == "slash", "slash 期间 busy")
	_check(ch.play_action("dance") == false, "动作中不能再触发第二个动作")
	ch.debug_finish_action()
	_check(ch.is_busy() == false, "debug_finish_action 清除 busy")
	ch.set_locomotion("walk")
	_check(ap != null and ap.current_animation == "Walking_A", "set_locomotion walk → Walking_A")
	ch.set_locomotion("run")
	_check(ap != null and ap.current_animation == "Running_A", "set_locomotion run → Running_A")
	ch.set_locomotion("idle")
	_check(ap != null and ap.current_animation == "Idle", "set_locomotion idle → Idle")
	_check(ch.play_action("dance") == true and str(ch.get_info()["action"]) == "dance", "触发 dance")
	ch.debug_finish_action()

func _test_movement() -> void:
	_scene.debug_apply(0, "noon", 0, {"char_pos": Vector2(3.6, 8.0), "char_yaw": -0.1, "ui": false, "toast_off": true})
	_scene.debug_set_camera(-0.55, 0.38, 6.6)
	var ch = _scene.character
	# 走路
	var p0: Vector3 = ch.position
	_scene.debug_set_move(Vector2(0, 1), false)
	_scene.debug_step_character(30, 1.0 / 30.0)
	_scene.debug_set_move(Vector2.ZERO, false)
	var d_walk: float = Vector2(ch.position.x - p0.x, ch.position.z - p0.z).length()
	_check(d_walk > 2.4 and d_walk < 3.6, "走路 1.0s 位移≈3.0m (实际 %.2f)" % d_walk)
	var fwd := Vector2(-sin(_scene.cam_yaw), -cos(_scene.cam_yaw))
	var mv := Vector2(ch.position.x - p0.x, ch.position.z - p0.z).normalized()
	_check(mv.dot(fwd) > 0.9, "W 沿相机前向移动")
	_check(str(ch.get_info()["locomotion"]) == "walk", "走路动画状态 walk")
	var yaw_err: float = absf(wrapf(ch.rotation.y - atan2(fwd.x, fwd.y), -PI, PI))
	_check(yaw_err < 0.4, "角色朝向跟随移动方向")
	# 跑
	_scene.debug_step_character(4, 1.0 / 30.0)  # idle 复位
	_scene.debug_apply(0, "noon", 0, {"char_pos": Vector2(3.6, 8.0), "ui": false, "toast_off": true})
	p0 = ch.position
	_scene.debug_set_move(Vector2(0, 1), true)
	_scene.debug_step_character(30, 1.0 / 30.0)
	_scene.debug_set_move(Vector2.ZERO, false)
	var d_run: float = Vector2(ch.position.x - p0.x, ch.position.z - p0.z).length()
	_check(d_run > 4.6 and d_run < 6.6, "跑步 1.0s 位移≈5.6m (实际 %.2f)" % d_run)
	_check(d_run > d_walk * 1.5, "跑比走快 >1.5x")
	_check(str(ch.get_info()["locomotion"]) == "run", "跑步动画状态 run")
	_scene.debug_step_character(4, 1.0 / 30.0)
	_check(str(ch.get_info()["locomotion"]) == "idle", "停下回 idle")
	# 水面阻挡
	_scene.debug_apply(0, "noon", 0, {"char_pos": Vector2(5.4, 4.0), "ui": false, "toast_off": true})
	_scene.debug_set_camera(PI * 0.5, 0.38, 6.6)  # 前向 = -X（朝池塘）
	_scene.debug_set_move(Vector2(0, 1), false)
	_scene.debug_step_character(90, 1.0 / 30.0)
	_scene.debug_set_move(Vector2.ZERO, false)
	var wpos: Vector3 = ch.position
	_check(wpos.x < 5.0, "朝池塘移动被岸边阻挡（x 减小并停住）")
	_check(_scene.world.is_walkable(wpos.x, wpos.z), "阻挡后仍在可行走区")
	_check(_scene.world.height_at(wpos.x, wpos.z) >= 0.06, "未进入水面")
	# 木桥通行
	_scene.debug_apply(0, "noon", 0, {"char_pos": Vector2(-2.6, -4.0), "ui": false, "toast_off": true})
	_scene.debug_set_camera(-PI * 0.5, 0.38, 6.6)  # 前向 = +X
	_check(_approx(_scene.world.surface_y(-2.6, -4.0), 0.72), "桥面高度 0.72")
	_scene.debug_set_move(Vector2(0, 1), false)
	for i in 15:
		_scene.debug_step_character(1, 1.0 / 30.0)
	var mid_pos: Vector3 = ch.position
	_check(_scene.world.surface_y(mid_pos.x, mid_pos.z) > 0.6, "走在桥上 y 跟随桥面")
	_check(mid_pos.y > 0.55, "桥上角色 y > 0.55 (实际 %.2f)" % mid_pos.y)
	_scene.debug_step_character(60, 1.0 / 30.0)
	_scene.debug_set_move(Vector2.ZERO, false)
	_check(ch.position.x > 1.5, "沿桥从西走到东 (x=%.2f)" % ch.position.x)
	# 动作锁定移动
	_scene.debug_apply(0, "noon", 0, {"char_pos": Vector2(3.6, 8.0), "ui": false, "toast_off": true})
	p0 = ch.position
	_scene.debug_play_action("slash")
	_scene.debug_set_move(Vector2(0, 1), false)
	_scene.debug_step_character(10, 1.0 / 30.0)
	_scene.debug_set_move(Vector2.ZERO, false)
	_check(Vector2(ch.position.x - p0.x, ch.position.z - p0.z).length() < 0.01, "slash 期间角色不移动")
	ch.debug_finish_action()
	_scene.debug_apply(0, "noon", 0, {"char_pos": Vector2(3.6, 8.0), "ui": false, "toast_off": true})

func _test_camera() -> void:
	_scene.debug_apply(0, "noon", 0, {"char_pos": Vector2(3.6, 8.0), "ui": false, "toast_off": true})
	_scene.debug_set_camera(-0.55, 0.38, 6.6)
	var s0: Dictionary = _scene.get_state()
	_check(_approx(float(s0["camera"]["yaw"]), -0.55, 0.001), "相机初始 yaw")
	var sc = _scene
	sc._update_camera(0.0)
	var cp: Vector3 = (sc.get_state()["camera"]["pos"] as Vector3)
	var chp: Vector3 = sc.character.position
	var dist: float = cp.distance_to(chp + Vector3(0, 1.15, 0))
	_check(dist > 3.0 and dist < 10.0, "相机与角色距离合理 (%.2f)" % dist)
	var r1: Dictionary = _scene.debug_orbit(0.4, 0.2, 0.9)
	_check(_approx(float(r1["yaw"]), -0.15, 0.001), "环绕 yaw 变化")
	_check(float(r1["pitch"]) > 0.5, "环绕 pitch 增加")
	_check(_approx(float(r1["dist"]), 6.6 * 0.9, 0.01), "滚轮缩放 dist")
	var r2: Dictionary = _scene.debug_orbit(0.0, 5.0, 1.0)
	_check(float(r2["pitch"]) <= 1.15 + 0.001, "pitch 上限 1.15")
	var r3: Dictionary = _scene.debug_orbit(0.0, -5.0, 1.0)
	_check(float(r3["pitch"]) >= 0.10 - 0.001, "pitch 下限 0.10")
	var r4: Dictionary = _scene.debug_orbit(0.0, 0.0, 0.001)
	_check(float(r4["dist"]) >= 3.0 - 0.001, "dist 下限 3.0")
	var r5: Dictionary = _scene.debug_orbit(0.0, 0.0, 100.0)
	_check(float(r5["dist"]) <= 12.0 + 0.001, "dist 上限 12.0")
	_scene.debug_set_camera(-0.55, 0.38, 6.6)

# ---------------------------------------------------------------- 世界 / 场景状态 / UI

func _test_world() -> void:
	var w = _scene.world
	_check(w.height_at(0.0, 4.0) < 0.0, "池塘中心低于水面")
	_check(w.height_at(3.6, 8.0) > 0.06, "出生点高于水面")
	_check(_approx(w.surface_y(0.0, -4.0), 0.72), "桥面 surface_y 0.72")
	_check(w.is_walkable(3.6, 8.0) == true, "出生点可行走")
	_check(w.is_walkable(0.0, 4.0) == false, "池塘中心不可行走")
	_check(w.is_walkable(0.0, -4.0) == true, "桥面可行走")
	_check(w.is_walkable(25.0, 0.0) == false, "越界不可行走")
	_check(w.is_walkable(0.0, 25.0) == false, "南越界不可行走")
	_check(w.water_half_width(4.0) > w.water_half_width(-18.0), "池塘比上游溪流宽")
	_check(absf(w.stream_x(0.0)) < 1.0, "溪流中心线有界")
	_check(w.water != null and w.water.mesh != null and w.water.mesh.get_surface_count() >= 1, "水面网格存在")
	_check(w.grass != null and w.grass.multimesh != null and w.grass.multimesh.instance_count == 1700, "草 MultiMesh 1700")
	_check(w.grass.multimesh.visible_instance_count > 100, "草可见实例 > 100")
	_check(w.flowers != null and w.flowers.multimesh.instance_count == 80, "花 MultiMesh 80")
	_check(w.rain_fx != null and w.rain_fx.amount >= 500, "雨粒子 >= 500")
	_check(w.snow_fx != null and w.snow_fx.amount >= 300, "雪粒子 >= 300")
	_check(w.petal_fx != null and w.petal_fx.amount >= 60, "花瓣粒子 >= 60")
	_check(w.leaf_fx != null and w.leaf_fx.amount >= 70, "落叶粒子 >= 70")
	_check(w.firefly_fx != null and w.firefly_fx.amount >= 25, "萤火虫粒子 >= 25")
	_check(w.shadow_root != null and w.shadow_full != null and w.shadow_full.mesh.get_surface_count() >= 1, "投影条带网格存在")
	_check(w.shadow_specs.size() >= 30, "投影条带投影物 >= 30 (实际 %d)" % w.shadow_specs.size())
	_check(w.ao_field != null and w.ao_field.multimesh != null and w.ao_field.multimesh.instance_count >= 30, "接触 AO 实例 >= 30")
	_check(w.occluders.size() >= 30, "遮蔽体 >= 30")
	_check(w.lamp_cores.size() == 2 and w.lamp_halos.size() == 2 and w.lamp_lights.size() == 2, "2 座石灯（芯/晕/OmniLight）")
	_check(w.materials.size() >= 6, "lit 材质数 >= 6")
	_check(w.leaves_mat != null and w.grass_mat != null and w.water_mat != null and w.flower_mat != null, "树叶/草/水/花材质存在")
	for n in ["ground", "tree-trunks", "Foliage", "rocks", "bridge-wood", "bridge-rope", "lamp-stone", "far"]:
		_check(w.get_node_or_null(n) != null, "世界网格节点 %s" % n)

func _test_scene_states() -> void:
	var w = _scene.world
	# 春 · 正午 · 晴
	_scene.debug_apply(0, "noon", 0, {"ui": false, "toast_off": true})
	var v: Dictionary = _scene.visuals
	_check(_approx(float(v["star"]), 0.0) and _approx(float(v["lamp"]), 0.0), "春正午：无星/灯灭")
	_check(float(v["flower_amount"]) > 0.99, "春正午花满开")
	_check(w.rain_fx.visible == false and w.snow_fx.visible == false, "晴：雨雪粒子隐藏")
	_check(w.petal_fx.visible == true and w.leaf_fx.visible == false and w.firefly_fx.visible == false, "春晴：花瓣开/落叶萤火关")
	_check(w.flowers.multimesh.visible_instance_count == 80, "春花可见 80")
	_check(_approx(float(w.water_mat.get_shader_parameter("ice")), 0.0), "春水 ice=0")
	_check(_approx(float(w.leaves_mat.get_shader_parameter("leaf_retention")), 1.0), "春 leaf_retention=1")
	_check(float(_scene.sky_mat.get_shader_parameter("star_glow")) < 0.01, "春正午 sky star=0")
	_check(w.shadow_root.visible == true, "白天投影条带可见")
	_check(float(w.lamp_glass_mat.get_shader_parameter("emission")) < 0.5, "白天石灯低发光")
	var fog_clear: float = float(v["fog_density"])

	# 夏 · 正午 · 雨
	_scene.debug_apply(1, "noon", 1, {"ui": false, "toast_off": true})
	v = _scene.visuals
	_check(_approx(float(v["rain"]), 1.0, 0.001), "夏雨 rain=1")
	_check(w.rain_fx.visible == true and w.rain_fx.emitting == true, "雨粒子显示并发射")
	_check(w.snow_fx.visible == false and w.petal_fx.visible == false, "雨时无雪/花瓣")
	_check(_approx(float(w.water_mat.get_shader_parameter("rain")), 1.0), "水面 rain=1（涟漪）")
	_check(float(v["fog_density"]) > fog_clear, "雨雾变浓")
	_check(w.flowers.multimesh.visible_instance_count == 44, "夏花可见 44 (55%)")
	_scene.debug_set_anim_time(1.0)
	v = _scene.visuals
	_check(float(v["lightning"]) > 0.7, "夏雨 t=1.0 闪电 > 0.7")
	_check(float(_scene.sky_mat.get_shader_parameter("flash")) > 0.5, "天空 flash 参数")
	_check(_scene.env.tonemap_exposure > float(v["exposure"]) * 1.1, "闪电曝光提亮")

	# 秋 · 黄昏 · 风
	_scene.debug_apply(2, "dusk", 3, {"ui": false, "toast_off": true})
	v = _scene.visuals
	_check(_approx(float(v["wind"]), 1.0), "秋风 wind=1")
	_check(w.leaf_fx.visible == true and w.petal_fx.visible == false and w.rain_fx.visible == false, "秋风：落叶开")
	_check(float(v["fog_density"]) > fog_clear, "秋风雾 > 晴雾")
	_check((v["ground_tint"] as Color).r > (v["ground_tint"] as Color).g, "秋地面染色偏金")
	_check((w.leaves_mat.get_shader_parameter("leaf_a") as Color).r > (w.leaves_mat.get_shader_parameter("leaf_a") as Color).b, "秋叶 shader leaf_a 偏红")
	_check(float(v["lamp"]) > 0.5, "黄昏石灯已亮")

	# 冬 · 夜 · 雪
	_scene.debug_apply(3, "night", 2, {"ui": false, "toast_off": true})
	v = _scene.visuals
	_check(w.snow_fx.visible == true and w.snow_fx.emitting == true, "冬夜雪粒子显示")
	_check(float(v["snow_cover"]) >= 0.99 and _approx(float(w.leaves_mat.get_shader_parameter("snow_cover")), 1.0), "积雪参数=1")
	_check(_approx(float(w.water_mat.get_shader_parameter("ice")), 1.0), "冬水 ice=1")
	_check(float(v["star"]) >= 0.3 and float(_scene.sky_mat.get_shader_parameter("star_glow")) >= 0.3, "冬夜雪：星空被云削弱仍可见")
	_check(_approx(float(v["lamp"]), 1.0), "冬夜灯 1")
	_check(float(w.lamp_glass_mat.get_shader_parameter("emission")) > 2.0, "冬夜石灯发光 > 2.0")
	_check(w.lamp_lights[0].light_energy > 4.0 and w.lamp_lights[0].visible == true, "冬夜 OmniLight 能量/可见")
	_check(w.lamp_halos[0].visible == true, "冬夜石灯光晕可见")
	_check(float(w.leaves_mat.get_shader_parameter("leaf_retention")) < 0.2, "冬叶 shader retention < 0.2（枯枝）")
	_check(w.flowers.multimesh.visible_instance_count == 0, "冬花可见 0")
	_check(w.firefly_fx.visible == true, "雪夜仍有少量萤火可见")
	_check(w.shadow_root.visible == true, "月夜投影条带可见")

	# 夏 · 夜 · 晴（萤火虫）
	_scene.debug_apply(1, "night", 0, {"ui": false, "toast_off": true})
	v = _scene.visuals
	_check(_approx(float(v["firefly"]), 1.0) and w.firefly_fx.visible == true, "夏夜萤火虫开")
	_check(w.snow_fx.visible == false, "夏夜无雪")
	_check(w.flowers.multimesh.visible_instance_count == 44, "夏夜花 44")
	_check(float(w.water_mat.get_shader_parameter("ice")) < 0.05, "夏夜水不结冰")

	# 场景内平滑过渡（非 instant）
	_scene.debug_apply(0, "noon", 0, {"ui": false, "toast_off": true})
	var sim = _scene.sim
	sim.set_weather(1)
	sim.advance(0.5)
	_scene._apply_all(0.0, 0.0)
	v = _scene.visuals
	_check(float(v["rain"]) > 0.1 and float(v["rain"]) < 0.9, "场景内天气过渡中途 rain∈(0.1,0.9)")
	sim.advance(1.0)
	_scene._apply_all(0.0, 0.0)
	_check(_approx(float(_scene.visuals["rain"]), 1.0, 0.001), "场景内天气过渡完成 rain=1")
	_scene.debug_apply(0, "noon", 0, {"ui": true, "toast_off": true})

func _test_ui_and_tour() -> void:
	_scene.debug_apply(3, "night", 2, {"ui": true, "toast_off": true})
	var st: Dictionary = _scene.get_state()
	_check(st["ui_visible"] == true, "UI 可见")
	_check(str(st["ui"]["season_text"]) == "冬", "UI 季节文本 冬")
	_check(str(st["ui"]["weather_text"]) == "雪", "UI 天气文本 雪")
	_check(str(st["ui"]["time_text"]).contains("夜晚"), "UI 时段文本 夜晚")
	_check(str(st["ui"]["time_text"]).contains("22:30"), "UI 时钟 22:30")
	_check(int(st["ui"]["buttons"]) == 14, "UI 按钮 14 个（4 时段+4 季+4 天气+2）")
	_check(_scene.season_buttons[3].button_pressed == true, "冬按钮高亮")
	_check(_scene.weather_buttons[2].button_pressed == true, "雪按钮高亮")
	_check((_scene.tod_buttons["night"] as Button).button_pressed == true, "夜晚按钮高亮")
	_check(_scene.auto_button.button_pressed == false, "手动时段后自动昼夜按钮为关")
	_check(_scene.label_gl.text.contains("GL fallback"), "UI 标注 GL fallback")
	_scene.toggle_ui()
	_check(bool(_scene.get_state()["ui_visible"]) == false, "toggle_ui 隐藏")
	_scene.toggle_ui()
	_check(bool(_scene.get_state()["ui_visible"]) == true, "toggle_ui 显示")
	var auto0: bool = _scene.sim.auto_cycle
	_scene._on_auto_pressed()
	_check(_scene.sim.auto_cycle == (not auto0), "自动昼夜按钮切换")
	_scene._on_auto_pressed()
	_check(_scene.sim.auto_cycle == auto0, "自动昼夜按钮切回")
	# 切换函数
	_scene.debug_apply(0, "noon", 0, {"ui": true, "toast_off": true})
	_scene._set_season(2)
	_check(_scene.sim.season_target == 2, "_set_season 切到秋")
	_scene._set_tod("dawn")
	_check(_scene.sim.auto_cycle == false, "_set_tod 暂停自动昼夜")
	_check(_scene.sim.tod_name() == "noon", "_set_tod 立即进入过渡（起点仍 noon）")
	_scene.sim.advance(1.5)
	_check(_scene.sim.tod_name() == "dawn", "_set_tod 过渡完成到黎明")
	_scene._set_weather(3)
	_check(_scene.sim.weather_target == 3, "_set_weather 切到风")
	# 巡演配置
	var steps: Array = _scene.TOUR_STEPS
	_check(steps.size() >= 10, "巡演步骤 >= 10 (实际 %d)" % steps.size())
	var total: float = 0.0
	var seasons_seen := {}
	var weathers_seen := {}
	var tods_seen := {}
	for stp in steps:
		total += float(stp["hold"])
		seasons_seen[int(stp["season"])] = true
		weathers_seen[int(stp["weather"])] = true
		tods_seen[str(stp["tod"])] = true
		_check(str(stp.get("label", "")) != "", "巡演步骤有中文标签")
	_check(_approx(total, 14.0, 0.2), "巡演总时长 14.0s (实际 %.2f)" % total)
	_check(seasons_seen.size() == 4, "巡演覆盖四季")
	_check(weathers_seen.size() == 4, "巡演覆盖晴雨雪风")
	_check(tods_seen.has("dawn") and tods_seen.has("noon") and tods_seen.has("dusk") and tods_seen.has("night") and tods_seen.has("sweep"), "巡演覆盖时段+昼夜流转")

func _test_gl_and_env() -> void:
	var st: Dictionary = _scene.get_state()
	_check(str(st["gl"]["method"]) == "gl_compatibility", "渲染方式 gl_compatibility")
	_check(st["gl"]["direct_light_available"] == false, "记录 GL 直射光不可用")
	_check(str(st["gl"]["fallback_sun"]) != "" and str(st["gl"]["fallback_ao"]) != "", "fallback 说明存在")
	_check(_scene.env.tonemap_mode == Environment.TONE_MAPPER_ACES, "ACES 色调映射")
	_check(_scene.env.glow_enabled == true, "glow 开启")
	_check(_scene.grade_rect.visible == true, "调色后处理可见")
	_check(_scene.sun is DirectionalLight3D and _scene.sun.shadow_enabled == true, "规范 DirectionalLight3D 保留")
	_check(_scene.fill is DirectionalLight3D, "补光 DirectionalLight3D 保留")
	_check(_scene.world.lamp_lights[0] is OmniLight3D, "石灯 OmniLight3D 保留")
	_check(_scene.world.get_parent() == _scene, "世界挂在主场景下")

func _test_shaders() -> void:
	var paths := [
		"res://shaders/lit_lowpoly.gdshader", "res://shaders/leaves.gdshader",
		"res://shaders/grass.gdshader", "res://shaders/water.gdshader",
		"res://shaders/sky.gdshader", "res://shaders/shadow_strip.gdshader",
		"res://shaders/decal.gdshader", "res://shaders/lantern_glass.gdshader",
		"res://shaders/halo.gdshader", "res://shaders/post_grade.gdshader",
	]
	for p in paths:
		var sh: Shader = load(p) as Shader
		var ulist: Array = sh.get_shader_uniform_list() if sh != null else []
		_check(sh != null and ulist.size() > 0, "shader 编译: " + p.get_file())

func _test_procedural_fallback() -> void:
	var rig = RIG.new()
	rig.debug_force_procedural()
	var info: Dictionary = rig.get_info()
	_check(str(info["source"]) == "procedural", "程序化回退 source=procedural")
	_check(_approx(float(info["height"]), 1.72), "程序化回退身高 1.72")
	_check(_approx(float(info["foot_y"]), 0.0), "程序化回退脚底 0")
	_check(rig.get_child_count() > 0, "程序化回退有子节点")
	_check(rig.get("_proc") != null and (rig.get("_proc") as Dictionary).size() >= 5, "程序化回退部件表")
	_check(rig.play_action("slash") == true and rig.is_busy(), "程序化回退可触发 slash")
	rig.debug_finish_action()
	rig.set_locomotion("walk")
	_check(str(rig.get_info()["locomotion"]) == "walk", "程序化回退 locomotion walk")
	rig.free()
	# 主场景角色切换为程序化回退后仍可查询
	_scene.debug_force_procedural_character()
	var ci: Dictionary = _scene.character.get_info()
	_check(str(ci["source"]) == "procedural" and bool(ci["fallback"]) == true, "主场景角色可切到程序化回退")
	_check(_scene.debug_play_action("dance") == true, "程序化回退可触发 dance")
	_scene.character.debug_finish_action()
	_scene.debug_apply(0, "noon", 0, {"ui": true, "toast_off": true})
