extends Node3D
# 十层光影 · 河谷光照对照（Godot 4.6 / GL Compatibility）
# 层状态/参数/机位 → 环境、天空、自算光照、投影影、接触 AO、辉光、调色后处理。

const WORLD_SCRIPT := preload("res://scripts/world.gd")

const LAYER_DEFS := [
	{"key": "sun", "title": "太阳和影子", "desc": "暖侧光 + 长影，给画面落点和方向"},
	{"key": "sky", "title": "天光", "desc": "天空蓝补进暗部，阴影有颜色"},
	{"key": "warmcool", "title": "冷暖分离", "desc": "亮面暖、暗面冷，前后层次拉开"},
	{"key": "ao", "title": "环境光遮蔽", "desc": "接触处压暗，物件像坐在地上"},
	{"key": "tonemap", "title": "色调映射", "desc": "ACES 高光滚降 + 曝光"},
	{"key": "fog", "title": "雾", "desc": "近处清晰、远山退淡，画面有纵深"},
	{"key": "rim", "title": "轮廓光", "desc": "菲涅尔边缘光，角色从背景跳出来"},
	{"key": "bloom", "title": "辉光", "desc": "灯笼与水面高光外溢，有空气感"},
	{"key": "motion", "title": "动起来", "desc": "水波/草/灯摆/小旅人/尘埃"},
	{"key": "grade", "title": "调色 + 暗角", "desc": "降绿饱和 + 冷暖分离 + 四角压暗"},
]

const SLIDER_DEFS := [
	{"key": "exposure", "label": "曝光", "min": 0.45, "max": 1.8, "step": 0.01, "default": 0.90},
	{"key": "fogDensity", "label": "雾密度", "min": 0.0, "max": 0.05, "step": 0.001, "default": 0.016},
	{"key": "bloomStrength", "label": "辉光强度", "min": 0.0, "max": 1.8, "step": 0.01, "default": 0.80},
	{"key": "aoRadius", "label": "AO 半径", "min": 0.15, "max": 1.2, "step": 0.01, "default": 0.45},
	{"key": "sunAngle", "label": "太阳角度", "min": 0.0, "max": 180.0, "step": 1.0, "default": 150.0},
	{"key": "warmth", "label": "冷暖色温", "min": 0.0, "max": 1.0, "step": 0.01, "default": 0.76},
]

const DEFAULT_PARAMS := {
	"exposure": 0.90, "fogDensity": 0.016, "bloomStrength": 0.80,
	"aoRadius": 0.45, "sunAngle": 150.0, "warmth": 0.76,
}

var layers: Dictionary = {}
var params: Dictionary = {}
var quality := "high"
var camera_name := "stones"
var anim_time := 0.0
var elapsed := 0.0
var frame_count := 0
var fps_value := 60.0
var ms_value := 16.7
var dc_value := 0
var tris_value := 0

var world: Node3D
var cam: Camera3D
var env: Environment
var sky_mat: ShaderMaterial
var sun: DirectionalLight3D
var fill: DirectionalLight3D
var grade_rect: ColorRect
var grade_mat: ShaderMaterial
var ui_layer: CanvasLayer
var ui_root: Control
var ui_panels: Array[Control] = []
var layer_buttons: Dictionary = {}
var camera_buttons: Dictionary = {}
var slider_controls: Dictionary = {}
var quality_option: OptionButton
var count_label: Label
var stats_fps: Label
var stats_scene: Label
var stats_quality: Label
var toast: Label
var toast_timer := 0.0

var cameras: Dictionary = {}
var cam_now_pos := Vector3.ZERO
var cam_now_target := Vector3.ZERO
var cam_now_fov := 46.0
var cam_tween_active := false
var cam_from_pos := Vector3.ZERO
var cam_from_target := Vector3.ZERO
var cam_from_fov := 46.0
var cam_to_pos := Vector3.ZERO
var cam_to_target := Vector3.ZERO
var cam_to_fov := 46.0
var cam_t := 0.0
var cam_dur := 1.15

var _stats_accum := 0.0
var _autoplay_running := false
var _ready_done := false

func _ready() -> void:
	for d in LAYER_DEFS:
		layers[d["key"]] = true
	params = DEFAULT_PARAMS.duplicate(true)
	_build_environment()
	_build_engine_lights()
	_build_world()
	_build_camera()
	_build_post()
	_build_ui()
	_apply_lighting()
	_apply_quality()
	set_camera("stones", true)
	_sync_ui_all()
	_ready_done = true
	print("LIGHTING_LAYERS_READY renderer=", RenderingServer.get_video_adapter_name(),
		" method=", ProjectSettings.get_setting("rendering/renderer/rendering_method"))
	if OS.get_cmdline_user_args().has("--autoplay"):
		_start_autoplay()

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
	env.tonemap_exposure = 0.95
	env.tonemap_white = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.96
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
	# 规范的 DirectionalLight3D 阴影路径（本机 GL 直射光不生效；视觉由自算光照承担）
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color(1.0, 0.72, 0.42)
	sun.light_energy = 3.4
	sun.shadow_enabled = true
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.5
	sun.shadow_blur = 1.0
	sun.light_angular_distance = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 55.0
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = 0.8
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

func _build_camera() -> void:
	cam = Camera3D.new()
	cam.name = "Camera"
	cam.near = 0.08
	cam.far = 260.0
	add_child(cam)
	cam.current = true
	cameras = {
		"stones": {"pos": Vector3(2.0, 2.35, 12.6), "target": Vector3(0.05, 0.55, 2.4), "fov": 46.0},
		"bridge": {"pos": Vector3(0.9, 1.38, 4.5), "target": Vector3(3.1, 0.50, 1.60), "fov": 36.0},
	}
	var lw: Vector3 = world.lantern.global_position
	var lt := lw + Vector3(0.0, -0.55, 0.0)
	cameras["lantern"] = {"pos": lt + Vector3(-1.25, 0.30, 1.75), "target": lt + Vector3(0.0, 0.02, 0.0), "fov": 33.0}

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

	# 左侧：十层
	var left := PanelContainer.new()
	left.name = "LayerPanel"
	left.position = Vector2(16, 16)
	left.size = Vector2(326, 688)
	left.add_theme_stylebox_override("panel", _panel_style(0.88))
	ui_root.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 3)
	left.add_child(lv)
	var head := HBoxContainer.new()
	head.add_child(_label("十层光影 · 河谷", 17, Color(0.96, 0.88, 0.70)))
	head.add_child(_label("  净室复刻", 11, Color(0.62, 0.68, 0.72)))
	lv.add_child(head)
	var sub := _label("BV1wKkCz7EGF · Godot 4.6 GL Compatibility", 10, Color(0.55, 0.62, 0.66))
	lv.add_child(sub)
	var hline := HSeparator.new()
	lv.add_child(hline)
	count_label = _label("10 / 10 层", 11, Color(0.95, 0.72, 0.40))
	lv.add_child(count_label)

	for i in LAYER_DEFS.size():
		var def: Dictionary = LAYER_DEFS[i]
		var key: String = str(def["key"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var num := _label("%02d" % (i + 1), 11, Color(0.58, 0.64, 0.68))
		num.custom_minimum_size = Vector2(20, 0)
		row.add_child(num)
		var txt := VBoxContainer.new()
		txt.add_theme_constant_override("separation", 0)
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt.add_child(_label(str(def["title"]), 13, Color(0.93, 0.94, 0.92)))
		var d := _label(str(def["desc"]), 10, Color(0.58, 0.64, 0.66))
		d.clip_text = true
		txt.add_child(d)
		row.add_child(txt)
		var cb := CheckButton.new()
		cb.button_pressed = true
		cb.focus_mode = Control.FOCUS_NONE
		cb.toggled.connect(_on_layer_toggled.bind(key))
		row.add_child(cb)
		lv.add_child(row)
		layer_buttons[key] = cb

	var hline2 := HSeparator.new()
	lv.add_child(hline2)
	var allrow := HBoxContainer.new()
	allrow.add_theme_constant_override("separation", 6)
	for item in [["全关", "_on_all_off"], ["全开", "_on_all_on"], ["重置", "_on_reset"]]:
		var b := Button.new()
		b.text = str(item[0])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(Callable(self, str(item[1])))
		allrow.add_child(b)
	lv.add_child(allrow)

	var camrow := HBoxContainer.new()
	camrow.add_theme_constant_override("separation", 6)
	var cam_defs := [["踏脚石", "stones"], ["桥脚", "bridge"], ["提灯", "lantern"]]
	for cd in cam_defs:
		var b := Button.new()
		b.text = str(cd[0])
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_camera_pressed.bind(str(cd[1])))
		camrow.add_child(b)
		camera_buttons[str(cd[1])] = b
	lv.add_child(camrow)

	var qrow := HBoxContainer.new()
	qrow.add_theme_constant_override("separation", 6)
	qrow.add_child(_label("质量档", 11, Color(0.62, 0.67, 0.70)))
	quality_option = OptionButton.new()
	quality_option.focus_mode = Control.FOCUS_NONE
	quality_option.add_item("高 · 全效果", 0)
	quality_option.add_item("中 · 减阴影", 1)
	quality_option.add_item("低 · 关 AO 贴片", 2)
	quality_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quality_option.item_selected.connect(_on_quality_selected)
	qrow.add_child(quality_option)
	lv.add_child(qrow)

	ui_panels.append(left)

	# 底部：六参数
	var bottom := PanelContainer.new()
	bottom.name = "SliderPanel"
	bottom.position = Vector2(354, 610)
	bottom.size = Vector2(910, 94)
	bottom.add_theme_stylebox_override("panel", _panel_style(0.88))
	ui_root.add_child(bottom)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 2)
	bottom.add_child(grid)
	for def in SLIDER_DEFS:
		var key: String = str(def["key"])
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var top := HBoxContainer.new()
		top.add_child(_label(str(def["label"]), 11, Color(0.80, 0.84, 0.86)))
		var val := _label("", 11, Color(0.98, 0.76, 0.40))
		val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		top.add_child(val)
		col.add_child(top)
		var sl := HSlider.new()
		sl.min_value = float(def["min"])
		sl.max_value = float(def["max"])
		sl.step = float(def["step"])
		sl.value = float(params[key])
		sl.custom_minimum_size = Vector2(250, 18)
		sl.focus_mode = Control.FOCUS_NONE
		sl.value_changed.connect(_on_slider_changed.bind(key))
		col.add_child(sl)
		grid.add_child(col)
		slider_controls[key] = {"slider": sl, "label": val}
	ui_panels.append(bottom)

	# 右上：统计 + 隐藏
	var stats := PanelContainer.new()
	stats.name = "StatsPanel"
	stats.position = Vector2(990, 16)
	stats.size = Vector2(274, 112)
	stats.add_theme_stylebox_override("panel", _panel_style(0.82))
	ui_root.add_child(stats)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 2)
	stats.add_child(sv)
	stats_fps = _label("60 FPS · 16.7 ms", 13, Color(0.95, 0.88, 0.70))
	sv.add_child(stats_fps)
	stats_scene = _label("dc 0 · tris 0", 11, Color(0.68, 0.74, 0.76))
	sv.add_child(stats_scene)
	stats_quality = _label("质量 · 高 · GL fallback", 10, Color(0.60, 0.66, 0.68))
	sv.add_child(stats_quality)
	var hide_btn := Button.new()
	hide_btn.text = "隐藏界面 (H)"
	hide_btn.focus_mode = Control.FOCUS_NONE
	hide_btn.pressed.connect(toggle_ui)
	sv.add_child(hide_btn)
	ui_panels.append(stats)

	toast = _label("", 18, Color(1.0, 0.90, 0.72))
	toast.position = Vector2(340, 566)
	toast.size = Vector2(600, 30)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.modulate.a = 0.0
	ui_root.add_child(toast)

func _on_layer_toggled(on: bool, key: String) -> void:
	set_layer(key, on, true)

func _on_slider_changed(value: float, key: String) -> void:
	set_param(key, value)

func _on_camera_pressed(name: String) -> void:
	set_camera(name, false)

func _on_quality_selected(index: int) -> void:
	set_quality(["high", "medium", "low"][index])

func _on_all_off() -> void:
	set_all(false, true)

func _on_all_on() -> void:
	set_all(true, true)

func _on_reset() -> void:
	reset_demo(true)

# ---------------------------------------------------------------- 十层应用

func _sun_dir() -> Vector3:
	var az := deg_to_rad(float(params["sunAngle"]))
	var el := deg_to_rad(33.0)
	return Vector3(cos(az) * cos(el), sin(el), -sin(az) * cos(el)).normalized()

func _apply_lighting() -> void:
	var warm := clampf(float(params["warmth"]), 0.0, 1.0)
	var warm_on := bool(layers["warmcool"])
	var dir := _sun_dir()
	var sun_col := Color("fff2dd").lerp(Color("ffb160"), warm if warm_on else 0.0)
	var fill_col := Color("bccbd6").lerp(Color("5e94d8"), warm)
	var fill_energy := (0.36 + 0.42 * warm) if warm_on else 0.0
	var sky_energy := 0.64 if bool(layers["sky"]) else 0.30
	var amb_sky := Color("a9c0cc").lerp(Color("86c3ef"), warm if warm_on else 0.15)
	var amb_ground := Color("7a7468").lerp(Color("6a5238"), warm if warm_on else 0.10)
	var fog_density := float(params["fogDensity"]) if bool(layers["fog"]) else 0.0
	var fog_col := Color("afc0c4").lerp(Color("c6bda3"), warm * 0.8 if warm_on else 0.0)
	var rim_strength := 1.05 if bool(layers["rim"]) else 0.0
	var ao_strength := 0.0
	if bool(layers["ao"]):
		ao_strength = 0.35 if quality == "low" else 1.0

	var state := {
		"sun_on": bool(layers["sun"]),
		"sun_dir": dir,
		"sun_color": sun_col,
		"sun_energy": 1.70,
		"fill_dir": Vector3(-dir.x, 0.55, -dir.z).normalized(),
		"fill_color": fill_col,
		"fill_energy": fill_energy,
		"ambient_energy": sky_energy,
		"ambient_sky": amb_sky,
		"ambient_ground": amb_ground,
		"top_energy": 0.44,
		"fog_density": fog_density,
		"fog_color": fog_col,
		"rim_strength": rim_strength,
		"rim_color": Color("cfe8ff"),
		"ao_strength": ao_strength,
	}
	world.set_lighting(state)
	world.set_shadow_layer(bool(layers["sun"]))
	world.set_ao_layer(bool(layers["ao"]))
	world.set_ao_radius(float(params["aoRadius"]))
	world.set_bloom_layer(bool(layers["bloom"]), float(params["bloomStrength"]))

	# 天空
	var top := Color("9aacb4")
	var hor := Color("b6c0c2")
	if bool(layers["sky"]):
		top = Color("4f8fc9")
		hor = Color("e9cfa4")
		if warm_on:
			top = top.lerp(Color("3f86c8"), warm * 0.35)
			hor = hor.lerp(Color("f4c383"), warm * 0.55)
	sky_mat.set_shader_parameter("top_color", top)
	sky_mat.set_shader_parameter("horizon_color", hor)
	sky_mat.set_shader_parameter("ground_color", Color("6f7b7d"))
	sky_mat.set_shader_parameter("sun_dir", dir)
	sky_mat.set_shader_parameter("sun_color", sun_col)
	sky_mat.set_shader_parameter("sun_glow", 1.0 if bool(layers["sun"]) else 0.0)

	# 真实引擎光（本机 GL 直射光不生效；保留规范路径与阴影参数）
	sun.visible = bool(layers["sun"])
	sun.light_energy = 3.4 if bool(layers["sun"]) else 0.0
	sun.light_color = sun_col
	sun.global_position = dir * 30.0
	sun.look_at(Vector3.ZERO, Vector3.UP)
	fill.visible = warm_on
	fill.light_energy = fill_energy * 1.4
	fill.light_color = fill_col
	var fdir := Vector3(-dir.x, 0.55, -dir.z).normalized()
	fill.global_position = fdir * 18.0
	fill.look_at(Vector3.ZERO, Vector3.UP)

	# 色调映射
	if bool(layers["tonemap"]):
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = float(params["exposure"])
	else:
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		env.tonemap_exposure = 1.0

	# 辉光
	var glow_factor := 1.0 if quality == "high" else (0.85 if quality == "medium" else 0.45)
	env.glow_enabled = bool(layers["bloom"])
	env.glow_intensity = (0.20 + float(params["bloomStrength"]) * 0.80) * glow_factor
	env.glow_strength = 1.0
	env.glow_hdr_threshold = 0.90
	env.glow_bloom = 0.08

	# 第十层
	grade_rect.visible = bool(layers["grade"])
	grade_mat.set_shader_parameter("saturation", 0.88)
	grade_mat.set_shader_parameter("contrast", 1.08)
	grade_mat.set_shader_parameter("vignette", 0.55)
	grade_mat.set_shader_parameter("shadow_tint", Color(-0.014, 0.012, 0.030, 0.0))
	grade_mat.set_shader_parameter("highlight_tint", Color(0.034, 0.014, -0.018, 0.0))

func _apply_quality() -> void:
	world.set_quality(quality)
	_apply_lighting()
	if quality_option != null:
		quality_option.select(["high", "medium", "low"].find(quality))
	_sync_stats_text()

# ---------------------------------------------------------------- 机位 / 参数 / 状态

func set_layer(key: String, on: bool, show: bool = false) -> void:
	if not layers.has(key):
		return
	layers[key] = on
	var cb: CheckButton = layer_buttons.get(key)
	if cb != null:
		cb.set_pressed_no_signal(on)
	_sync_count()
	_apply_lighting()
	world.update(anim_time, bool(layers["motion"]))
	if show:
		var def := _layer_def(key)
		show_toast("%s · %s" % [def.get("title", key), "开" if on else "关"])

func set_all(on: bool, show: bool = false) -> void:
	for d in LAYER_DEFS:
		layers[d["key"]] = on
	for key in layer_buttons.keys():
		var cb: CheckButton = layer_buttons[key]
		cb.set_pressed_no_signal(on)
	_sync_count()
	_apply_lighting()
	world.update(anim_time, bool(layers["motion"]))
	if show:
		show_toast("十层全开 · 河谷亮起来" if on else "十层全关 · 只剩基础环境光 + 顶光")

func set_param(key: String, value: float, show: bool = false) -> void:
	if not params.has(key):
		return
	var def := _slider_def(key)
	var v := clampf(value, float(def["min"]), float(def["max"]))
	params[key] = v
	var row: Dictionary = slider_controls.get(key, {})
	if not row.is_empty():
		var sl: HSlider = row["slider"]
		sl.set_value_no_signal(v)
		var lab: Label = row["label"]
		lab.text = _fmt_param(key, v)
	if key == "aoRadius":
		world.set_ao_radius(v)
	_apply_lighting()
	if show:
		show_toast("%s · %s" % [def["label"], _fmt_param(key, v)])

func set_quality(q: String) -> void:
	if not ["high", "medium", "low"].has(q):
		return
	quality = q
	_apply_quality()
	if quality_option != null:
		quality_option.select(["high", "medium", "low"].find(q))
	show_toast("质量 · %s" % {"high": "高（全效果）", "medium": "中（减阴影）", "low": "低（关 AO 贴片、辉光减弱）"}[q])

func reset_demo(show: bool = false) -> void:
	for d in LAYER_DEFS:
		layers[d["key"]] = true
	params = DEFAULT_PARAMS.duplicate(true)
	quality = "high"
	_sync_ui_all()
	_apply_quality()
	set_camera("stones", false)
	if show:
		show_toast("已重置 · 十层全开 / 默认参数 / 踏脚石机位")

func set_camera(name: String, instant: bool = false) -> void:
	if not cameras.has(name):
		return
	camera_name = name
	var c: Dictionary = cameras[name]
	for key in camera_buttons.keys():
		var b: Button = camera_buttons[key]
		b.set_pressed_no_signal(key == name)
	if instant:
		cam_now_pos = c["pos"]
		cam_now_target = c["target"]
		cam_now_fov = float(c["fov"])
		cam_tween_active = false
		_apply_camera()
	else:
		cam_from_pos = cam_now_pos
		cam_from_target = cam_now_target
		cam_from_fov = cam_now_fov
		cam_to_pos = c["pos"]
		cam_to_target = c["target"]
		cam_to_fov = float(c["fov"])
		cam_t = 0.0
		cam_tween_active = true

func _apply_camera() -> void:
	cam.position = cam_now_pos
	cam.fov = cam_now_fov
	cam.look_at(cam_now_target, Vector3.UP)

func _update_camera(dt: float) -> void:
	if not cam_tween_active:
		return
	cam_t = minf(1.0, cam_t + dt / cam_dur)
	var e: float = cam_t * cam_t * (3.0 - 2.0 * cam_t)
	cam_now_pos = cam_from_pos.lerp(cam_to_pos, e)
	cam_now_target = cam_from_target.lerp(cam_to_target, e)
	cam_now_fov = lerpf(cam_from_fov, cam_to_fov, e)
	_apply_camera()
	if cam_t >= 1.0:
		cam_tween_active = false

func toggle_ui() -> void:
	ui_layer.visible = not ui_layer.visible
	if ui_layer.visible:
		show_toast("界面已显示")
	else:
		print("UI_HIDDEN · 按 H 显示")

func show_toast(msg: String) -> void:
	if toast == null:
		return
	toast.text = msg
	toast.modulate.a = 1.0
	toast_timer = 1.6

func _layer_def(key: String) -> Dictionary:
	for d in LAYER_DEFS:
		if d["key"] == key:
			return d
	return {}

func _slider_def(key: String) -> Dictionary:
	for d in SLIDER_DEFS:
		if d["key"] == key:
			return d
	return {}

func _fmt_param(key: String, v: float) -> String:
	match key:
		"exposure": return "%.2f" % v
		"fogDensity": return "%.3f" % v
		"bloomStrength": return "%.2f" % v
		"aoRadius": return "%.2f" % v
		"sunAngle": return "%d°" % int(round(v))
		"warmth": return "%.2f" % v
	return str(v)

func _sync_count() -> void:
	var n := 0
	for d in LAYER_DEFS:
		if bool(layers[d["key"]]):
			n += 1
	if count_label != null:
		count_label.text = "%d / 10 层" % n

func _sync_ui_all() -> void:
	for d in LAYER_DEFS:
		var key: String = str(d["key"])
		var cb: CheckButton = layer_buttons.get(key)
		if cb != null:
			cb.set_pressed_no_signal(bool(layers[key]))
	for key in slider_controls.keys():
		var row: Dictionary = slider_controls[key]
		var sl: HSlider = row["slider"]
		sl.set_value_no_signal(float(params[key]))
		var lab: Label = row["label"]
		lab.text = _fmt_param(key, float(params[key]))
	if quality_option != null:
		quality_option.select(["high", "medium", "low"].find(quality))
	_sync_count()
	_sync_stats_text()

func _sync_stats_text() -> void:
	if stats_fps != null:
		stats_fps.text = "%d FPS · %.1f ms" % [int(round(fps_value)), ms_value]
	if stats_scene != null:
		stats_scene.text = "%d dc · %s tris" % [dc_value, _fmt_k(tris_value)]
	if stats_quality != null:
		var qmap: Dictionary = {"high": "高", "medium": "中", "low": "低"}
		var qn: String = str(qmap.get(quality, quality))
		var eff: String = "AO 贴片 + 全阴影 + 辉光" if quality == "high" else ("AO 贴片 + 减阴影" if quality == "medium" else "关 AO 贴片 / 辉光 45% / 阴影精简")
		stats_quality.text = "GL fallback · 质量 %s · %s" % [qn, eff]

func _fmt_k(v: int) -> String:
	if v >= 1000:
		return "%.1fk" % (float(v) / 1000.0)
	return str(v)

# ---------------------------------------------------------------- 主循环 / 测试钩子

func _process(delta: float) -> void:
	frame_count += 1
	elapsed += delta
	if bool(layers["motion"]):
		anim_time += delta
	else:
		anim_time = 0.0
	world.update(anim_time, bool(layers["motion"]))
	_update_camera(delta)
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

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: set_camera("stones", false)
			KEY_2: set_camera("bridge", false)
			KEY_3: set_camera("lantern", false)
			KEY_A: set_all(false, true)
			KEY_F: set_all(true, true)
			KEY_R: reset_demo(true)
			KEY_H: toggle_ui()

func get_state() -> Dictionary:
	return {
		"layers": layers.duplicate(true),
		"params": params.duplicate(true),
		"camera": camera_name,
		"quality": quality,
		"quality_effective": {
			"ao_decals": bool(layers["ao"]) and quality != "low",
			"ao_strength": 0.35 if quality == "low" else 1.0,
			"shadow_mode": quality,
			"glow_factor": 1.0 if quality == "high" else (0.85 if quality == "medium" else 0.45),
		},
		"perf": {"fps": fps_value, "ms": ms_value, "dc": dc_value, "tris": tris_value},
		"frames": frame_count,
		"anim_time": anim_time,
		"sun_dir": _sun_dir(),
		"gl": {
			"renderer": RenderingServer.get_video_adapter_name(),
			"method": str(ProjectSettings.get_setting("rendering/renderer/rendering_method")),
			"direct_light_available": false,
			"fallback_sun": "unshaded shader sun + projected shadow decals",
			"fallback_ao": "baked vertex AO + contact decals",
			"ssao": false,
			"glow": true,
			"sky_shader": true,
			"tonemap": true,
			"post_screen_texture": true,
		},
	}

func _start_autoplay() -> void:
	if _autoplay_running:
		return
	_autoplay_running = true
	_run_autoplay()

func _run_autoplay() -> void:
	await get_tree().create_timer(0.6).timeout
	set_all(false, false)
	await get_tree().create_timer(0.45).timeout
	for d in LAYER_DEFS:
		set_layer(str(d["key"]), true, false)
		await get_tree().create_timer(0.42).timeout
	await get_tree().create_timer(0.5).timeout
	toggle_ui()
	set_camera("bridge", false)
	await get_tree().create_timer(1.35).timeout
	set_camera("lantern", false)
	await get_tree().create_timer(1.35).timeout
	set_camera("stones", false)
	await get_tree().create_timer(1.1).timeout
	print("LIGHTING_LAYERS_AUTOPLAY_DONE frames=", frame_count)
