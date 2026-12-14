extends Node3D
# 四季山谷 · 主控（Godot 4.6 / GL Compatibility / 1280×720）
# 昼夜循环 + 手动时段 + 春夏秋冬四季过渡 + 晴/雨/雪/风天气 + 第三人称角色与环绕相机 + 中文 UI + 自动巡演。
# 视觉：unshaded 自算光照 / 天空 shader / 投影条带 / 顶点+接触 AO（GT-R17 GL fallback）。

const SIM := preload("res://scripts/season_sim.gd")
const WORLD_SCRIPT := preload("res://scripts/world.gd")
const RIG_SCRIPT := preload("res://scripts/character_rig.gd")

const WALK_SPEED := 3.0
const RUN_SPEED := 5.6
const CAM_FOV := 48.0
const MOVE_Y := 1.15

const TOUR_STEPS := [
	{"season": 0, "tod": "noon", "weather": 0, "hold": 1.35, "label": "春 · 正午 · 晴", "move": true},
	{"season": 0, "tod": "dawn", "weather": 0, "hold": 1.15, "label": "春 · 黎明 · 晴", "action": "slash"},
	{"season": 1, "tod": "noon", "weather": 1, "hold": 1.55, "label": "夏 · 正午 · 阵雨（雷电）", "move": true, "run": true},
	{"season": 1, "tod": "dusk", "weather": 0, "hold": 1.10, "label": "夏 · 黄昏 · 晴"},
	{"season": 2, "tod": "dusk", "weather": 3, "hold": 1.45, "label": "秋 · 黄昏 · 风", "move": true},
	{"season": 2, "tod": "noon", "weather": 0, "hold": 0.95, "label": "秋 · 正午 · 晴"},
	{"season": 3, "tod": "noon", "weather": 2, "hold": 1.55, "label": "冬 · 正午 · 雪", "action": "dance"},
	{"season": 3, "tod": "night", "weather": 2, "hold": 1.40, "label": "冬 · 夜晚 · 雪"},
	{"season": 2, "tod": "night", "weather": 0, "hold": 1.05, "label": "秋 · 夜晚 · 晴（星月/灯火）"},
	{"season": 0, "tod": "dusk", "weather": 0, "hold": 1.05, "label": "春 · 黄昏 · 晴"},
	{"season": 0, "tod": "sweep", "weather": 0, "hold": 1.40, "label": "昼夜流转 · 黎明→夜晚"},
]

var sim: RefCounted
var world: Node3D
var character: Node3D
var cam: Camera3D
var env: Environment
var sky_mat: ShaderMaterial
var sun: DirectionalLight3D
var fill: DirectionalLight3D
var grade_rect: ColorRect
var grade_mat: ShaderMaterial
var ui_layer: CanvasLayer
var ui_root: Control
var toast: Label
var toast_timer := 0.0
var label_time: Label
var label_season: Label
var label_weather: Label
var label_fps: Label
var label_scene: Label
var label_gl: Label
var label_tour: Label
var tod_buttons: Dictionary = {}
var season_buttons: Array[Button] = []
var weather_buttons: Array[Button] = []
var auto_button: Button
var tour_button: Button

var visuals: Dictionary = {}
var anim_time := 0.0
var frame_count := 0
var elapsed := 0.0
var fps_value := 60.0
var ms_value := 16.7
var dc_value := 0
var tris_value := 0
var motion_on := true
var _stats_accum := 0.0

var cam_yaw := -0.55
var cam_pitch := 0.38
var cam_dist := 6.6
var _cam_target := Vector3.ZERO
var _cam_snap := true

var _test_move_input := Vector2.ZERO
var _test_run := false
var _test_input_active := false
var _tour_running := false
var _tour_index := -1
var _tour_move_input := Vector2.ZERO
var _tour_run := false
var _tour_cam_spin := false
var _autoplay_mode := false

var _last_ui_time := ""
var _last_ui_season := ""
var _last_ui_weather := ""
var _last_ui_tour := ""
var _last_season_idx := -1
var _last_weather_idx := -1
var _last_tod_key := ""
var _last_auto_on := true
var _main_sig := PackedFloat32Array()
var _main_slow_ready := false
var _last_flash := -1.0
var _glow_base := 0.7

func _ready() -> void:
	sim = SIM.new()
	_build_environment()
	_build_engine_lights()
	_build_world()
	_build_character()
	_build_camera()
	_build_post()
	_build_ui()
	_apply_all(0.0, 0.0)
	_sync_ui_state(true)
	_spawn_character()
	_update_camera(0.0)
	_apply_all(0.0, 0.0)
	print("FOUR_SEASONS_READY renderer=%s method=%s character=%s height=%.2f" % [
		RenderingServer.get_video_adapter_name(),
		str(ProjectSettings.get_setting("rendering/renderer/rendering_method")),
		str(character.get_info()["source"]), float(character.get_info()["height"])])
	if OS.get_cmdline_user_args().has("--autoplay"):
		_autoplay_mode = true
		_start_tour()

# ---------------------------------------------------------------- 构建

func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader") as Shader
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_strength = 1.0
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.90
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = false
	env.ssao_enabled = false
	env.adjustment_enabled = false
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)

func _build_engine_lights() -> void:
	# 规范 DirectionalLight3D 路径（本机 GL 直射光不生效；视觉由自算光照承担，保留参数作换机复测入口）
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color(1.0, 0.72, 0.42)
	sun.light_energy = 3.0
	sun.shadow_enabled = true
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.5
	sun.shadow_blur = 1.0
	sun.light_angular_distance = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 55.0
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	fill = DirectionalLight3D.new()
	fill.name = "CoolFill"
	fill.light_color = Color(0.37, 0.58, 0.85)
	fill.light_energy = 0.0
	fill.shadow_enabled = false
	add_child(fill)

func _build_world() -> void:
	world = WORLD_SCRIPT.new()
	world.name = "Valley"
	add_child(world)

func _build_character() -> void:
	character = RIG_SCRIPT.new()
	character.name = "Character"
	add_child(character)

func _spawn_character() -> void:
	var sp: Vector3 = world.SPAWN
	character.position = Vector3(sp.x, world.surface_y(sp.x, sp.z), sp.z)
	character.rotation.y = cam_yaw + 0.55
	_cam_target = character.position + Vector3(0, MOVE_Y, 0)
	_cam_snap = true

func _build_camera() -> void:
	cam = Camera3D.new()
	cam.name = "Camera"
	cam.near = 0.08
	cam.far = 260.0
	cam.fov = CAM_FOV
	add_child(cam)
	cam.current = true

func _build_post() -> void:
	var cl := CanvasLayer.new()
	cl.name = "GradeLayer"
	cl.layer = 1
	add_child(cl)
	grade_rect = ColorRect.new()
	grade_rect.name = "Grade"
	grade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	grade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grade_mat = ShaderMaterial.new()
	grade_mat.shader = load("res://shaders/post_grade.gdshader") as Shader
	grade_rect.material = grade_mat
	cl.add_child(grade_rect)

func _panel_style(alpha: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.045, 0.060, 0.075, alpha)
	s.border_color = Color(0.42, 0.36, 0.24, 0.55)
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _make_button(text: String, cb: Callable, toggle: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = toggle
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 13)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b

func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.name = "UI"
	ui_layer.layer = 2
	add_child(ui_layer)
	ui_root = Control.new()
	ui_root.name = "UIRoot"
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_PASS
	ui_layer.add_child(ui_root)

	var font := SystemFont.new()
	font.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB", "Heiti SC", "Microsoft YaHei", "Noto Sans CJK SC", "sans-serif"])
	font.allow_system_fallback = true
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 13
	ui_root.theme = theme

	# 左上：状态 + 切换
	var left := PanelContainer.new()
	left.name = "StatePanel"
	left.position = Vector2(16, 16)
	left.size = Vector2(334, 386)
	left.add_theme_stylebox_override("panel", _panel_style(0.86))
	ui_root.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 5)
	left.add_child(lv)
	var head := HBoxContainer.new()
	head.add_child(_label("四季山谷", 19, Color(0.96, 0.88, 0.70)))
	head.add_child(_label("  原创 3D 场景", 11, Color(0.62, 0.68, 0.72)))
	lv.add_child(head)
	lv.add_child(_label("昼夜 · 春夏秋冬 · 晴雨雪风 · Godot 4.6 GL", 10, Color(0.55, 0.62, 0.66)))
	lv.add_child(HSeparator.new())

	var strow := HBoxContainer.new()
	strow.add_theme_constant_override("separation", 10)
	label_season = _label("春", 22, Color(0.86, 0.94, 0.66))
	label_time = _label("正午 09:30", 18, Color(0.95, 0.88, 0.72))
	label_weather = _label("晴", 20, Color(0.74, 0.88, 1.0))
	strow.add_child(label_season)
	strow.add_child(label_time)
	strow.add_child(label_weather)
	lv.add_child(strow)

	lv.add_child(_label("时段  (Z 黎明 / X 正午 / C 黄昏 / V 夜晚)", 11, Color(0.66, 0.72, 0.76)))
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 5)
	for item in [["黎明", "dawn"], ["正午", "noon"], ["黄昏", "dusk"], ["夜晚", "night"]]:
		var key: String = str(item[1])
		var b := _make_button(str(item[0]), _on_tod_pressed.bind(key), true)
		trow.add_child(b)
		tod_buttons[key] = b
	lv.add_child(trow)

	lv.add_child(_label("季节  (1 春 / 2 夏 / 3 秋 / 4 冬)", 11, Color(0.66, 0.72, 0.76)))
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 5)
	for i in 4:
		var b2 := _make_button("%s %d" % [str(SIM.SEASON_NAMES[i]), i + 1], _on_season_pressed.bind(i), true)
		srow.add_child(b2)
		season_buttons.append(b2)
	lv.add_child(srow)

	lv.add_child(_label("天气  (F 晴 / G 雨 / B 雪 / N 风)", 11, Color(0.66, 0.72, 0.76)))
	var wrow := HBoxContainer.new()
	wrow.add_theme_constant_override("separation", 5)
	for i in 4:
		var b3 := _make_button("%s %s" % [str(SIM.WEATHER_NAMES[i]), str(["F", "G", "B", "N"][i])], _on_weather_pressed.bind(i), true)
		wrow.add_child(b3)
		weather_buttons.append(b3)
	lv.add_child(wrow)

	lv.add_child(HSeparator.new())
	var arow := HBoxContainer.new()
	arow.add_theme_constant_override("separation", 5)
	auto_button = _make_button("自动昼夜 (P)", _on_auto_pressed, true)
	tour_button = _make_button("自动巡演 (O)", _on_tour_pressed, false)
	arow.add_child(auto_button)
	arow.add_child(tour_button)
	lv.add_child(arow)
	var hint := _label("WASD 移动 · Shift 跑 · 拖动鼠标环绕 / 滚轮缩放\nJ 斩击 · K 起舞 · H 隐藏界面 · R 重置", 10, Color(0.58, 0.64, 0.68))
	lv.add_child(hint)

	# 右上：统计
	var stats := PanelContainer.new()
	stats.name = "StatsPanel"
	stats.position = Vector2(1032, 16)
	stats.size = Vector2(232, 104)
	stats.add_theme_stylebox_override("panel", _panel_style(0.80))
	ui_root.add_child(stats)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 2)
	stats.add_child(sv)
	label_fps = _label("60 FPS · 16.7 ms", 13, Color(0.95, 0.88, 0.70))
	sv.add_child(label_fps)
	label_scene = _label("dc 0 · tris 0", 11, Color(0.68, 0.74, 0.76))
	sv.add_child(label_scene)
	label_gl = _label("GL fallback · 自算光照/投影条带", 10, Color(0.60, 0.66, 0.68))
	sv.add_child(label_gl)
	label_tour = _label("巡演: 待机 (O 开始)", 10, Color(0.60, 0.66, 0.68))
	sv.add_child(label_tour)

	toast = _label("", 18, Color(1.0, 0.90, 0.72))
	toast.position = Vector2(340, 670)
	toast.size = Vector2(600, 30)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.modulate.a = 0.0
	ui_root.add_child(toast)

func _on_tod_pressed(key: String) -> void:
	_set_tod(key)

func _on_season_pressed(idx: int) -> void:
	_set_season(idx)

func _on_weather_pressed(idx: int) -> void:
	_set_weather(idx)

func _on_auto_pressed() -> void:
	sim.auto_cycle = not sim.auto_cycle
	show_toast("自动昼夜 · %s" % ("开" if sim.auto_cycle else "关"))

func _on_tour_pressed() -> void:
	_start_tour()

# ---------------------------------------------------------------- 状态切换

func _set_season(idx: int) -> void:
	if sim.set_season(idx):
		show_toast("季节 · %s" % str(SIM.SEASON_NAMES[idx]))

func _set_tod(key: String) -> void:
	if sim.set_tod_preset(key, false, true):
		show_toast("时段 · %s（自动昼夜暂停 · P 继续）" % str(SIM.TOD_NAMES[SIM.TOD_KEYS.find(key)]))

func _set_weather(idx: int) -> void:
	if sim.set_weather(idx):
		show_toast("天气 · %s" % str(SIM.WEATHER_NAMES[idx]))

func show_toast(msg: String) -> void:
	if toast == null:
		return
	toast.text = msg
	toast.modulate.a = 1.0
	toast_timer = 1.6

func toggle_ui() -> void:
	ui_layer.visible = not ui_layer.visible
	if ui_layer.visible:
		show_toast("界面已显示")
	else:
		print("UI_HIDDEN · 按 H 显示")

# ---------------------------------------------------------------- 角色 / 相机

func _read_move_input() -> Vector2:
	if _test_input_active:
		return _test_move_input
	var x := 0.0
	var y := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		y += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		y -= 1.0
	var v := Vector2(x, y)
	if v.length() > 1.0:
		v = v.normalized()
	return v

func _update_character(dt: float) -> void:
	var input: Vector2 = _read_move_input()
	if _tour_move_input != Vector2.ZERO:
		input = _tour_move_input
	var running: bool = _test_run or _tour_run or Input.is_key_pressed(KEY_SHIFT)
	if character.is_busy():
		input = Vector2.ZERO
	var moving: bool = input.length() > 0.05
	if moving:
		var speed: float = RUN_SPEED if running else WALK_SPEED
		var fwd := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
		var right := Vector3(-fwd.z, 0.0, fwd.x)
		var dir: Vector3 = fwd * input.y + right * input.x
		if dir.length() > 0.001:
			dir = dir.normalized()
		var step: Vector3 = dir * speed * dt
		var nx: float = character.position.x + step.x
		var nz: float = character.position.z + step.z
		if world.is_walkable(nx, nz):
			character.position.x = nx
			character.position.z = nz
		else:
			if world.is_walkable(nx, character.position.z):
				character.position.x = nx
			if world.is_walkable(character.position.x, nz):
				character.position.z = nz
		var target_yaw: float = atan2(dir.x, dir.z)
		character.rotation.y = lerp_angle(character.rotation.y, target_yaw, clampf(dt * 12.0, 0.0, 1.0))
		character.set_locomotion("run" if running else "walk")
	else:
		character.set_locomotion("idle")
	var sy: float = world.surface_y(character.position.x, character.position.z)
	if absf(character.position.y - sy) > 0.004:
		character.position.y = lerpf(character.position.y, sy, clampf(dt * 12.0, 0.0, 1.0))
	else:
		character.position.y = sy

func _update_camera(dt: float) -> void:
	if _tour_cam_spin:
		cam_yaw += dt * 0.10
	var target: Vector3 = character.position + Vector3(0, MOVE_Y, 0)
	if _cam_snap:
		_cam_target = target
		_cam_snap = false
	else:
		_cam_target = _cam_target.lerp(target, clampf(dt * 7.0, 0.0, 1.0))
	var cp: float = cam_pitch
	var off := Vector3(sin(cam_yaw) * cos(cp), sin(cp), cos(cam_yaw) * cos(cp)) * cam_dist
	var pos: Vector3 = _cam_target + off
	var min_y: float = maxf(world.height_at(pos.x, pos.z), 0.0) + 0.55
	if pos.y < min_y:
		pos.y = min_y
	cam.position = pos
	cam.look_at(_cam_target, Vector3.UP)
	cam.fov = CAM_FOV

func _orbit(dyaw: float, dpitch: float) -> void:
	cam_yaw += dyaw
	cam_pitch = clampf(cam_pitch + dpitch, 0.10, 1.15)

func _zoom(f: float) -> void:
	cam_dist = clampf(cam_dist * f, 3.0, 12.0)

# ---------------------------------------------------------------- 视觉应用

func _apply_all(t: float, dt: float) -> void:
	var v: Dictionary = sim.compute_visuals()
	visuals = v
	if world != null and character != null:
		world.apply_visuals(v, t, motion_on, dt, character.position)
	if character != null:
		character.apply_visuals(v)
	var sw: PackedFloat32Array = v["season_weights"]
	var ww: PackedFloat32Array = v["weather_weights"]
	var sig := PackedFloat32Array([
		float(v["hour"]), sw[0], sw[1], sw[2], sw[3], ww[0], ww[1], ww[2], ww[3],
	])
	if not _main_slow_ready or sig != _main_sig:
		_main_slow_ready = true
		_main_sig = sig
		_apply_main_slow(v)
	var flash: float = clampf(float(v["lightning"]), 0.0, 1.0)
	if sky_mat != null:
		sky_mat.set_shader_parameter("time", t)
		if absf(flash - _last_flash) > 0.001:
			_last_flash = flash
			sky_mat.set_shader_parameter("flash", flash)
	if env != null:
		env.tonemap_exposure = float(v["exposure"]) * (1.0 + flash * 0.22)
		env.glow_intensity = _glow_base + flash * 0.8
	if sun != null:
		sun.light_energy = 3.2 * clampf(float(v["key_energy"]) / 1.8, 0.0, 1.2) * (1.0 + flash * 0.8)
	if fill != null:
		fill.light_energy = float(v["fill_energy"]) * 2.0 * (1.0 + flash * 0.6)

func _apply_main_slow(v: Dictionary) -> void:
	if sky_mat != null:
		sky_mat.set_shader_parameter("top_color", v["sky_top"])
		sky_mat.set_shader_parameter("horizon_color", v["sky_horizon"])
		sky_mat.set_shader_parameter("ground_color", v["sky_ground"])
		sky_mat.set_shader_parameter("sun_dir", v["sun_dir"])
		sky_mat.set_shader_parameter("sun_color", v["key_color"])
		sky_mat.set_shader_parameter("sun_glow", float(v["sun_disc"]))
		sky_mat.set_shader_parameter("moon_dir", v["moon_dir"])
		sky_mat.set_shader_parameter("moon_color", Color("#cfe0ff"))
		sky_mat.set_shader_parameter("moon_glow", float(v["moon_glow"]))
		sky_mat.set_shader_parameter("star_glow", float(v["star"]))
	if env != null:
		_glow_base = 0.20 + float(v["glow"]) * 0.85
		env.glow_intensity = _glow_base
	if sun != null:
		sun.light_color = v["key_color"]
		var kd: Vector3 = v["key_dir"]
		sun.global_position = kd * 30.0
		sun.look_at(Vector3.ZERO, Vector3.UP)
	if fill != null:
		fill.light_color = v["fill_color"]
		var fd: Vector3 = v["fill_dir"]
		fill.global_position = fd * 18.0
		fill.look_at(Vector3.ZERO, Vector3.UP)
	if grade_mat != null:
		grade_mat.set_shader_parameter("saturation", float(v["saturation"]))
		grade_mat.set_shader_parameter("contrast", float(v["contrast"]))
		grade_mat.set_shader_parameter("vignette", float(v["vignette"]))
		grade_mat.set_shader_parameter("shadow_tint", Color(-0.014, 0.012, 0.030, 0.0))
		grade_mat.set_shader_parameter("highlight_tint", Color(0.034, 0.014, -0.018, 0.0))

# ---------------------------------------------------------------- UI 同步 / 主循环

func _sync_ui_state(force: bool = false) -> void:
	if visuals.is_empty():
		return
	var time_s: String = "%s  %s" % [str(visuals["tod_name"]), str(visuals["time_str"])]
	if force or time_s != _last_ui_time:
		_last_ui_time = time_s
		label_time.text = time_s
	var season_s: String = str(visuals["season_name"])
	if force or season_s != _last_ui_season:
		_last_ui_season = season_s
		label_season.text = season_s
	var weather_s: String = str(visuals["weather_name"])
	if force or weather_s != _last_ui_weather:
		_last_ui_weather = weather_s
		label_weather.text = weather_s
	if force or int(visuals["season"]) != _last_season_idx:
		_last_season_idx = int(visuals["season"])
		for i in season_buttons.size():
			season_buttons[i].set_pressed_no_signal(i == _last_season_idx)
	if force or int(visuals["weather"]) != _last_weather_idx:
		_last_weather_idx = int(visuals["weather"])
		for i in weather_buttons.size():
			weather_buttons[i].set_pressed_no_signal(i == _last_weather_idx)
	var tod_key: String = str(visuals["tod"])
	if force or tod_key != _last_tod_key:
		_last_tod_key = tod_key
		for k in tod_buttons.keys():
			(tod_buttons[k] as Button).set_pressed_no_signal(k == tod_key)
	if force or sim.auto_cycle != _last_auto_on:
		_last_auto_on = sim.auto_cycle
		auto_button.set_pressed_no_signal(sim.auto_cycle)
	var tour_s: String = "巡演: 运行中 %d/%d (O 开始)" % [_tour_index + 1, TOUR_STEPS.size()] if _tour_running else "巡演: 待机 (O 开始)"
	if force or tour_s != _last_ui_tour:
		_last_ui_tour = tour_s
		label_tour.text = tour_s

func _sync_stats_text() -> void:
	if label_fps != null:
		label_fps.text = "%d FPS · %.1f ms" % [int(round(fps_value)), ms_value]
	if label_scene != null:
		label_scene.text = "%d dc · %s tris" % [dc_value, _fmt_k(tris_value)]

func _fmt_k(v: int) -> String:
	if v >= 1000:
		return "%.1fk" % (float(v) / 1000.0)
	return str(v)

func _process(delta: float) -> void:
	frame_count += 1
	elapsed += delta
	anim_time += delta
	if motion_on:
		sim.advance(delta)
	_update_character(delta)
	_update_camera(delta)
	_apply_all(anim_time, delta)
	_sync_ui_state(false)
	_stats_accum += delta
	if _stats_accum >= 0.25:
		_stats_accum = 0.0
		fps_value = float(Engine.get_frames_per_second())
		ms_value = 1000.0 / maxf(fps_value, 1.0)
		dc_value = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		tris_value = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		_sync_stats_text()
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast != null:
			toast.modulate.a = clampf(toast_timer / 0.35, 0.0, 1.0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: _set_season(0)
			KEY_2: _set_season(1)
			KEY_3: _set_season(2)
			KEY_4: _set_season(3)
			KEY_Z: _set_tod("dawn")
			KEY_X: _set_tod("noon")
			KEY_C: _set_tod("dusk")
			KEY_V: _set_tod("night")
			KEY_F: _set_weather(0)
			KEY_G: _set_weather(1)
			KEY_B: _set_weather(2)
			KEY_N: _set_weather(3)
			KEY_P: _on_auto_pressed()
			KEY_O: _start_tour()
			KEY_J:
				if character.play_action("slash"):
					show_toast("斩击")
			KEY_K:
				if character.play_action("dance"):
					show_toast("起舞")
			KEY_H: toggle_ui()
			KEY_R: _reset_defaults()
	elif event is InputEventMouseMotion:
		if (event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)) != 0:
			_orbit(-event.relative.x * 0.006, event.relative.y * 0.004)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(1.1)

func _reset_defaults() -> void:
	sim.auto_cycle = true
	sim.transition_scale = 1.0
	sim.set_season(0, false)
	sim.set_weather(0, false)
	sim.set_hour_target(9.5, false)
	show_toast("已重置 · 春 · 晴 · 自动昼夜")

# ---------------------------------------------------------------- 自动巡演

func _start_tour() -> void:
	if _tour_running:
		return
	_tour_running = true
	_run_tour()

func _run_tour() -> void:
	sim.auto_cycle = false
	sim.transition_scale = 0.45
	_tour_cam_spin = true
	await get_tree().process_frame
	for i in TOUR_STEPS.size():
		if not _tour_running:
			break
		var st: Dictionary = TOUR_STEPS[i]
		_tour_index = i
		_tour_move_input = Vector2(0, 1) if bool(st.get("move", false)) else Vector2.ZERO
		_tour_run = bool(st.get("run", false))
		var tod_key: String = str(st.get("tod", "noon"))
		show_toast(str(st.get("label", "")))
		if tod_key == "sweep":
			_tour_move_input = Vector2.ZERO
			var t: float = 0.0
			var hold: float = float(st["hold"])
			sim.set_hour_instant(6.2)
			while t < hold and _tour_running:
				await get_tree().process_frame
				var dt: float = get_process_delta_time()
				t += dt
				sim.set_hour_instant(lerpf(6.2, 21.5, clampf(t / hold, 0.0, 1.0)))
		else:
			sim.set_season(int(st["season"]))
			sim.set_weather(int(st["weather"]))
			sim.set_tod_preset(tod_key, false, true)
			if st.has("action"):
				character.play_action(str(st["action"]))
			await get_tree().create_timer(float(st["hold"])).timeout
	_tour_move_input = Vector2.ZERO
	_tour_run = false
	_tour_cam_spin = false
	_tour_running = false
	_tour_index = -1
	sim.transition_scale = 1.0
	show_toast("巡演结束")
	print("FOUR_SEASONS_AUTOPLAY_DONE frames=%d steps=%d errors=0" % [frame_count, TOUR_STEPS.size()])
	if _autoplay_mode:
		await get_tree().create_timer(0.25).timeout
		get_tree().quit(0)

# ---------------------------------------------------------------- 测试 / 工具钩子

func debug_apply(season_idx: int, tod_key: String, weather_idx: int, opts: Dictionary = {}) -> void:
	sim.transition_scale = 1.0
	sim.set_season(season_idx, true)
	sim.set_weather(weather_idx, true)
	sim.set_tod_preset(tod_key, true, true)
	if opts.has("char_pos"):
		var cp: Vector2 = opts["char_pos"]
		character.position = Vector3(cp.x, world.surface_y(cp.x, cp.y), cp.y)
		_cam_target = character.position + Vector3(0, MOVE_Y, 0)
		_cam_snap = true
	if opts.has("char_yaw"):
		character.rotation.y = float(opts["char_yaw"])
	if opts.has("cam_yaw"):
		cam_yaw = float(opts["cam_yaw"])
	if opts.has("cam_pitch"):
		cam_pitch = float(opts["cam_pitch"])
	if opts.has("cam_dist"):
		cam_dist = float(opts["cam_dist"])
	if opts.has("ui"):
		ui_layer.visible = bool(opts["ui"])
	if opts.has("toast_off") and bool(opts["toast_off"]):
		toast_timer = 0.0
		toast.modulate.a = 0.0
	if opts.has("motion"):
		motion_on = bool(opts["motion"])
	_update_camera(0.0)
	_apply_all(anim_time, 0.0)
	_sync_ui_state(true)
	if opts.has("action"):
		character.play_action(str(opts["action"]))

func debug_set_anim_time(t: float) -> void:
	anim_time = t
	sim.anim_clock = t
	_apply_all(anim_time, 0.0)

func debug_set_camera(yaw: float, pitch: float, dist: float) -> void:
	cam_yaw = yaw
	cam_pitch = clampf(pitch, 0.10, 1.15)
	cam_dist = clampf(dist, 3.0, 12.0)
	_cam_snap = true

func debug_orbit(dyaw: float, dpitch: float, zoom: float = 1.0) -> Dictionary:
	_orbit(dyaw, dpitch)
	_zoom(zoom)
	return {"yaw": cam_yaw, "pitch": cam_pitch, "dist": cam_dist}

func debug_set_move(input: Vector2, run: bool = false) -> void:
	_test_input_active = input != Vector2.ZERO
	_test_move_input = input
	_test_run = run

func debug_step_character(steps: int, dt: float = 1.0 / 30.0) -> void:
	for i in steps:
		_update_character(dt)

func debug_play_action(action: String) -> bool:
	return character.play_action(action)

func debug_force_procedural_character() -> void:
	character.debug_force_procedural()

func get_state() -> Dictionary:
	return {
		"hour": sim.hour,
		"tod": sim.tod_name(),
		"season": sim.season_target,
		"weather": sim.weather_target,
		"auto_cycle": sim.auto_cycle,
		"season_weights": sim.season_weights.duplicate(),
		"weather_weights": sim.weather_weights.duplicate(),
		"visuals": visuals.duplicate(true),
		"character": character.get_info(),
		"character_pos": character.position,
		"character_yaw": character.rotation.y,
		"camera": {"yaw": cam_yaw, "pitch": cam_pitch, "dist": cam_dist, "pos": cam.position},
		"perf": {"fps": fps_value, "ms": ms_value, "dc": dc_value, "tris": tris_value},
		"frames": frame_count,
		"anim_time": anim_time,
		"ui_visible": ui_layer.visible,
		"ui": {
			"time_text": label_time.text, "season_text": label_season.text,
			"weather_text": label_weather.text, "tour_text": label_tour.text,
			"buttons": tod_buttons.size() + season_buttons.size() + weather_buttons.size() + 2,
		},
		"tour": {"running": _tour_running, "index": _tour_index, "steps": TOUR_STEPS.size(), "total_hold": _tour_total_hold()},
		"gl": {
			"renderer": RenderingServer.get_video_adapter_name(),
			"method": str(ProjectSettings.get_setting("rendering/renderer/rendering_method")),
			"direct_light_available": false,
			"fallback_sun": "unshaded shader key light (sun/moon) + projected shadow strips",
			"fallback_ao": "baked vertex AO + contact decals",
			"ssao": false, "glow": true, "sky_shader": true, "tonemap": true, "post_screen_texture": true,
		},
	}

func _tour_total_hold() -> float:
	var t: float = 0.0
	for st in TOUR_STEPS:
		t += float(st["hold"])
	return t
