extends Node3D
# 《河谷旅人营地 · 灯下渡口》主控（Godot 4.6 / GL Compatibility）。
# 复用 T-20261205-001 河谷场景与十层光照；新增玩家移动/相机/交互/养成循环/中文 UI。
# 逻辑在 day_sim.gd（纯数据），本文件只做 3D/UI 接线。

const GD = preload("res://scripts/game_data.gd")
const SIM = preload("res://scripts/day_sim.gd")
const WORLD = preload("res://scripts/world.gd")

const QUALITY_NAMES := {"high": "高", "medium": "中", "low": "低"}
const QUALITY_ORDER := ["high", "medium", "low"]
const COOK_RECIPE_IDS := ["fish_soup", "mushroom_soup", "sweet_fruit", "grilled_fish", "persimmon_mushroom"]
const PHOTO_CAMS := {
	"camp": {"pos": Vector3(1.2, 5.2, 20.2), "target": Vector3(3.9, 0.9, 12.6), "fov": 45.0},
	"camp_close": {"pos": Vector3(8.2, 3.2, 17.2), "target": Vector3(3.9, 1.15, 12.8), "fov": 40.0},
	"bridge": {"pos": Vector3(1.6, 2.6, 9.8), "target": Vector3(0.6, 1.05, 1.2), "fov": 44.0},
	"bridge_lamp": {"pos": Vector3(7.9, 3.4, 7.6), "target": Vector3(4.0, 1.6, 2.3), "fov": 44.0},
	"bridge_dusk": {"pos": Vector3(7.8, 4.4, 9.8), "target": Vector3(0.4, 1.35, 1.5), "fov": 50.0},
	"bridge_lit": {"pos": Vector3(7.4, 3.2, 5.2), "target": Vector3(-2.0, 1.2, 1.0), "fov": 52.0},
	"fish": {"pos": Vector3(-2.2, 3.2, 2.8), "target": Vector3(3.2, 0.6, 4.8), "fov": 48.0},
	"stones": {"pos": Vector3(2.0, 2.35, 12.6), "target": Vector3(0.05, 0.55, 2.4), "fov": 46.0},
	"ferry": {"pos": Vector3(7.4, 3.0, 12.0), "target": Vector3(2.2, 0.9, 6.0), "fov": 42.0},
	"wide": {"pos": Vector3(10.8, 6.4, 18.8), "target": Vector3(0.0, 1.3, 4.0), "fov": 52.0},
	"night_camp": {"pos": Vector3(8.4, 3.5, 18.2), "target": Vector3(4.1, 1.0, 12.2), "fov": 42.0},
	"festival": {"pos": Vector3(0.4, 4.3, 20.8), "target": Vector3(3.8, 1.35, 12.6), "fov": 46.0},
}

# ---------------------------------------------------------------- 场景 / 光照
var world: Node3D
var cam: Camera3D
var env: Environment
var sky_mat: ShaderMaterial
var sun: DirectionalLight3D
var fill: DirectionalLight3D
var grade_rect: ColorRect
var grade_mat: ShaderMaterial

var sim: RefCounted
var quality := "high"
var anim_time := 0.0
var frame_count := 0
var sim_speed := 1.0
var autoplay_running := false
var movie_running := false
var photo_mode := ""

var light_from: Dictionary = {}
var light_to: Dictionary = {}
var light_cur: Dictionary = {}
var light_t := 1.0

# ---------------------------------------------------------------- UI
var ui_layer: CanvasLayer
var ui_root: Control
var system_font: SystemFont
var pick_style: StyleBoxFlat
var phase_bar: ProgressBar
var day_label: Label
var goal_label: Label
var basket_label: Label
var basket_slots: Array[Dictionary] = []
var dish_labels: Dictionary = {}
var coin_label: Label
var oil_label: Label
var rep_label: Label
var wood_label: Label
var stats_label: Label
var quality_option: OptionButton
var prompt_panel: PanelContainer
var prompt_label: Label
var hint_label: Label
var toast: Label
var toast_timer := 0.0

var cook_panel: PanelContainer
var cook_queue_label: Label
var cook_bar: ProgressBar
var recipe_buttons: Dictionary = {}
var recipe_labels: Dictionary = {}

var night_panel: PanelContainer
var settlement_label: Label
var festival_label: Label
var upgrade_buttons: Dictionary = {}
var upgrade_level_labels: Dictionary = {}
var night_next_btn: Button
var night_oil_btn: Button
var night_restart_btn: Button

var result_panel: PanelContainer
var result_title: Label
var result_body: Label

var guest_panel: PanelContainer
var guest_cards_root: VBoxContainer
var guest_cards: Dictionary = {}
var guest_card_sig := ""

var btn_skip: Button
var btn_night: Button
var btn_nolamp: Button
var btn_oil: Button
var btn_restart: Button
var btn_hide: Button
var status_panel: PanelContainer
var resource_panel: PanelContainer
var inventory_panel: PanelContainer
var action_panel: PanelContainer
var show_world_labels := true

# ---------------------------------------------------------------- 世界交互物
var node_visuals: Dictionary = {}     # node id -> {data, prop, ring, label, pos}
var lamp_visuals: Dictionary = {}     # lamp key -> {ring, label, pos}
var stove_ring: MeshInstance3D
var stove_label: Label3D
var guest_visuals: Dictionary = {}    # guest id -> {root, parts, label, seat}
var active_interact: Dictionary = {}
var player_pos := Vector3.ZERO
var cam_look := Vector3.ZERO
var trauma := 0.0
var ui_accum := 0.0
var stats_accum := 0.0
var fps_value := 60.0
var ms_value := 16.7
var dc_value := 0
var tris_value := 0
var _panel_open_cache := false
var capture_mode := false

func _ready() -> void:
	sim = SIM.new()
	system_font = SystemFont.new()
	system_font.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB", "Heiti SC", "Microsoft YaHei", "Noto Sans CJK SC", "sans-serif"])
	system_font.allow_system_fallback = true
	_build_environment()
	_build_engine_lights()
	_build_world()
	_build_camera()
	_build_gatherables()
	_build_ui()
	_snap_lighting("morning")
	player_pos = world.traveler.position
	world.traveler.rotation.y = 0.0
	_sync_world_from_sim(true)
	_sync_ui(true)
	var args := OS.get_cmdline_user_args()
	print("VALLEY_LIFE_READY renderer=", RenderingServer.get_video_adapter_name(),
		" method=", ProjectSettings.get_setting("rendering/renderer/rendering_method"),
		" nodes=", node_visuals.size(), " lamps=", world.lamps.size())
	if args.has("--autoplay"):
		_start_autoplay()
	elif args.has("--movie"):
		_start_movie()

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
	env.glow_intensity = 0.9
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
	world = WORLD.new()
	world.name = "Valley"
	add_child(world)

func _build_camera() -> void:
	cam = Camera3D.new()
	cam.name = "Camera"
	cam.near = 0.08
	cam.far = 260.0
	cam.fov = 46.0
	add_child(cam)
	cam.current = true
	cam_look = player_pos + Vector3(0, 0.9, 0)
	cam.position = cam_look + Vector3(0, 4.6, 8.2)
	cam.look_at(cam_look, Vector3.UP)
	# 调色 + 暗角（与 ten-layer 工程相同的屏幕纹理后处理）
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

# ---------------------------------------------------------------- 四时段光照
func _lighting_target(phase_key: String) -> Dictionary:
	var d: Dictionary = (GD.LIGHTING[phase_key] as Dictionary).duplicate(true)
	var w: Dictionary = GD.weather_for(sim.day)
	d["fog"] = float(d["fog"]) + float(w["fog_add"])
	d["sky_top"] = Color(str(d["sky_top"]))
	d["sky_horizon"] = Color(str(d["sky_horizon"]))
	return d

func _snap_lighting(phase_key: String) -> void:
	light_to = _lighting_target(phase_key)
	light_cur = light_to.duplicate(true)
	light_from = light_to.duplicate(true)
	light_t = 1.0
	_apply_lighting()

func _set_phase_lighting(phase_key: String) -> void:
	light_from = light_cur.duplicate(true) if not light_cur.is_empty() else _lighting_target(phase_key)
	light_to = _lighting_target(phase_key)
	if light_cur.is_empty():
		light_cur = light_to.duplicate(true)
		light_t = 1.0
	else:
		light_t = 0.0
	_apply_lighting()

func _tick_lighting(delta: float) -> void:
	if light_t >= 1.0 or light_cur.is_empty():
		return
	light_t = minf(1.0, light_t + delta / 1.2)
	var e: float = light_t * light_t * (3.0 - 2.0 * light_t)
	var out: Dictionary = {}
	for k in light_to.keys():
		var a = light_from.get(k, light_to[k])
		var b = light_to[k]
		if b is float or b is int:
			out[k] = lerpf(float(a), float(b), e)
		elif b is Color:
			out[k] = (a as Color).lerp(b, e)
		else:
			out[k] = b
	light_cur = out
	_apply_lighting()

func _sun_dir() -> Vector3:
	var az := deg_to_rad(float(light_cur.get("sun_angle", 35.0)))
	var el := deg_to_rad(33.0)
	return Vector3(cos(az) * cos(el), sin(el), -sin(az) * cos(el)).normalized()

func _apply_lighting() -> void:
	if light_cur.is_empty():
		return
	var warm := clampf(float(light_cur.get("warmth", 0.6)), 0.0, 1.0)
	var dir := _sun_dir()
	var sun_col := Color("fff2dd").lerp(Color("ffb160"), warm)
	var fill_col := Color("bccbd6").lerp(Color("5e94d8"), warm)
	var sun_energy := float(light_cur.get("sun_energy", 1.7))
	var nightness := 1.0 - clampf(sun_energy / 1.8, 0.0, 1.0)
	var fog_col := Color("afc0c4").lerp(Color("c6bda3"), warm * 0.8).darkened(nightness * 0.55)
	var glow_factor := 1.0 if quality == "high" else (0.85 if quality == "medium" else 0.45)
	var ao_strength := 0.35 if quality == "low" else 1.0
	var state := {
		"sun_on": true,
		"sun_dir": dir,
		"sun_color": sun_col,
		"sun_energy": sun_energy,
		"fill_dir": Vector3(-dir.x, 0.55, -dir.z).normalized(),
		"fill_color": fill_col,
		"fill_energy": float(light_cur.get("fill", 0.42)),
		"ambient_energy": float(light_cur.get("ambient", 0.58)),
		"ambient_sky": Color("a9c0cc").lerp(Color("86c3ef"), warm * 0.75).darkened(nightness * 0.45),
		"ambient_ground": Color("7a7468").lerp(Color("6a5238"), warm * 0.7).darkened(nightness * 0.5),
		"top_energy": 0.44,
		"fog_density": float(light_cur.get("fog", 0.016)),
		"fog_color": fog_col,
		"rim_strength": 1.05,
		"rim_color": Color("cfe8ff"),
		"ao_strength": ao_strength,
	}
	world.set_lighting(state)
	world.set_shadow_layer(true)
	world.set_ao_layer(true)
	world.set_ao_radius(0.45)
	world.set_bloom_layer(true, float(light_cur.get("bloom", 0.5)))
	# 天空
	var top: Color = light_cur.get("sky_top", Color("4f8fc9"))
	var hor: Color = light_cur.get("sky_horizon", Color("e9cfa4"))
	sky_mat.set_shader_parameter("top_color", top)
	sky_mat.set_shader_parameter("horizon_color", hor)
	sky_mat.set_shader_parameter("ground_color", Color("6f7b7d").darkened(nightness * 0.6))
	sky_mat.set_shader_parameter("sun_dir", dir)
	sky_mat.set_shader_parameter("sun_color", sun_col)
	sky_mat.set_shader_parameter("sun_glow", clampf(sun_energy / 1.8, 0.0, 1.0))
	# 规范引擎灯（本机 GL 直射光不生效，保留换机复测路径）
	sun.light_color = sun_col
	sun.light_energy = 3.4 * clampf(sun_energy / 1.7, 0.12, 1.3)
	sun.global_position = dir * 30.0
	sun.look_at(Vector3.ZERO, Vector3.UP)
	fill.visible = true
	fill.light_energy = float(light_cur.get("fill", 0.42)) * 1.4
	fill.light_color = fill_col
	var fdir := Vector3(-dir.x, 0.55, -dir.z).normalized()
	fill.global_position = fdir * 18.0
	fill.look_at(Vector3.ZERO, Vector3.UP)
	# 色调映射 / 辉光 / 调色
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = float(light_cur.get("exposure", 0.95))
	env.glow_enabled = true
	env.glow_intensity = (0.20 + float(light_cur.get("bloom", 0.5)) * 0.80) * glow_factor
	if grade_rect != null:
		grade_rect.visible = true
		grade_mat.set_shader_parameter("saturation", float(light_cur.get("sat", 0.9)))
		grade_mat.set_shader_parameter("contrast", 1.08)
		grade_mat.set_shader_parameter("vignette", float(light_cur.get("vignette", 0.5)))
		grade_mat.set_shader_parameter("shadow_tint", light_cur.get("grade_shadow", Color(-0.01, 0.01, 0.02, 0.0)))
		grade_mat.set_shader_parameter("highlight_tint", Color(0.034, 0.014, -0.018, 0.0))

func set_quality(q: String) -> void:
	if not QUALITY_ORDER.has(q):
		return
	quality = q
	world.set_quality(q)
	_apply_lighting()
	if quality_option != null:
		quality_option.select(QUALITY_ORDER.find(q))
	show_toast("画质 · %s" % str(QUALITY_NAMES[q]))
	_sync_ui(true)

func cycle_quality() -> void:
	var i: int = QUALITY_ORDER.find(quality)
	set_quality(str(QUALITY_ORDER[(i + 1) % QUALITY_ORDER.size()]))

# ---------------------------------------------------------------- UI 构建
func _panel_style(alpha: float = 0.90, border: Color = Color(0.54, 0.40, 0.25, 0.85)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.085, 0.065, 0.048, alpha)
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(8)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s

func _button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s

func _style_button(b: Button, size: int = 15) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_stylebox_override("normal", _button_style(Color(0.22, 0.16, 0.10, 0.95), Color(0.52, 0.38, 0.22)))
	b.add_theme_stylebox_override("hover", _button_style(Color(0.33, 0.24, 0.14, 0.98), Color(0.82, 0.61, 0.34)))
	b.add_theme_stylebox_override("pressed", _button_style(Color(0.16, 0.11, 0.07, 0.98), Color(0.82, 0.61, 0.34)))
	b.add_theme_stylebox_override("disabled", _button_style(Color(0.13, 0.12, 0.11, 0.75), Color(0.30, 0.27, 0.23, 0.6)))
	b.add_theme_color_override("font_color", Color(0.96, 0.89, 0.74))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.94, 0.80))
	b.add_theme_color_override("font_disabled_color", Color(0.52, 0.50, 0.46))

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _outline_label(text: String, size: int, color: Color) -> Label:
	var l := _label(text, size, color)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.95))
	l.add_theme_constant_override("outline_size", 4)
	return l

func _bar(bg: Color, fill: Color) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.min_value = 0.0
	p.max_value = 100.0
	p.value = 100.0
	p.custom_minimum_size = Vector2(0, 8)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(4)
	var sf := StyleBoxFlat.new()
	sf.bg_color = fill
	sf.set_corner_radius_all(4)
	p.add_theme_stylebox_override("background", sb)
	p.add_theme_stylebox_override("fill", sf)
	return p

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
	var theme := Theme.new()
	theme.default_font = system_font
	theme.default_font_size = 15
	ui_root.theme = theme

	# 左上：日/时段/目标
	status_panel = PanelContainer.new()
	status_panel.name = "StatusPanel"
	status_panel.position = Vector2(16, 14)
	status_panel.size = Vector2(474, 136)
	status_panel.add_theme_stylebox_override("panel", _panel_style(0.90))
	ui_root.add_child(status_panel)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 4)
	status_panel.add_child(sv)
	var title := _label("灯下渡口 · 河谷旅人营地", 18, Color(0.98, 0.86, 0.62))
	sv.add_child(title)
	day_label = _label("第 1 天 · 晨 08:00 · 秋 · 晴", 15, Color(0.95, 0.72, 0.40))
	sv.add_child(day_label)
	phase_bar = _bar(Color(0.12, 0.10, 0.08), Color(0.86, 0.58, 0.28))
	phase_bar.custom_minimum_size = Vector2(0, 6)
	sv.add_child(phase_bar)
	goal_label = _label("", 14, Color(0.88, 0.88, 0.82))
	goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal_label.custom_minimum_size = Vector2(440, 42)
	sv.add_child(goal_label)

	# 右上：资源 / 画质 / FPS
	resource_panel = PanelContainer.new()
	resource_panel.name = "ResourcePanel"
	resource_panel.position = Vector2(828, 14)
	resource_panel.size = Vector2(436, 104)
	resource_panel.add_theme_stylebox_override("panel", _panel_style(0.90))
	ui_root.add_child(resource_panel)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 5)
	resource_panel.add_child(rv)
	var rrow := HBoxContainer.new()
	rrow.add_theme_constant_override("separation", 18)
	coin_label = _label("铜钱 10", 16, Color(0.98, 0.82, 0.44))
	oil_label = _label("灯油 4/6", 16, Color(0.95, 0.74, 0.45))
	rep_label = _label("口碑 0/40", 16, Color(0.86, 0.80, 0.62))
	wood_label = _label("木柴 2", 16, Color(0.84, 0.72, 0.55))
	rrow.add_child(coin_label)
	rrow.add_child(oil_label)
	rrow.add_child(rep_label)
	rrow.add_child(wood_label)
	rv.add_child(rrow)
	var qrow := HBoxContainer.new()
	qrow.add_theme_constant_override("separation", 10)
	stats_label = _label("60 FPS · 16.7ms · dc 0", 13, Color(0.72, 0.76, 0.74))
	stats_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qrow.add_child(stats_label)
	quality_option = OptionButton.new()
	quality_option.focus_mode = Control.FOCUS_NONE
	quality_option.add_item("画质 高", 0)
	quality_option.add_item("画质 中", 1)
	quality_option.add_item("画质 低", 2)
	quality_option.add_theme_font_size_override("font_size", 13)
	quality_option.item_selected.connect(_on_quality_selected)
	qrow.add_child(quality_option)
	btn_hide = Button.new()
	btn_hide.text = "隐藏 UI (H)"
	_style_button(btn_hide, 13)
	btn_hide.pressed.connect(toggle_ui)
	qrow.add_child(btn_hide)
	rv.add_child(qrow)

	# 右侧：客人卡
	guest_panel = PanelContainer.new()
	guest_panel.name = "GuestPanel"
	guest_panel.position = Vector2(936, 128)
	guest_panel.size = Vector2(328, 330)
	guest_panel.add_theme_stylebox_override("panel", _panel_style(0.90))
	ui_root.add_child(guest_panel)
	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 6)
	guest_panel.add_child(gv)
	gv.add_child(_label("今晚的客人", 17, Color(0.98, 0.86, 0.62)))
	guest_cards_root = VBoxContainer.new()
	guest_cards_root.add_theme_constant_override("separation", 6)
	gv.add_child(guest_cards_root)

	# 左下：篮子 / 成品菜
	inventory_panel = PanelContainer.new()
	inventory_panel.name = "InventoryPanel"
	inventory_panel.position = Vector2(16, 560)
	inventory_panel.size = Vector2(560, 146)
	inventory_panel.add_theme_stylebox_override("panel", _panel_style(0.90))
	ui_root.add_child(inventory_panel)
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 5)
	inventory_panel.add_child(iv)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 10)
	basket_label = _label("篮子 0/6", 15, Color(0.96, 0.86, 0.64))
	basket_label.custom_minimum_size = Vector2(96, 0)
	brow.add_child(basket_label)
	for i in 6:
		var slot := Panel.new()
		slot.custom_minimum_size = Vector2(36, 34)
		var sl := StyleBoxFlat.new()
		sl.bg_color = Color(0.13, 0.11, 0.09, 0.9)
		sl.border_color = Color(0.38, 0.30, 0.20, 0.8)
		sl.set_border_width_all(1)
		sl.set_corner_radius_all(4)
		slot.add_theme_stylebox_override("panel", sl)
		var txt := _label("·", 14, Color(0.5, 0.48, 0.42))
		txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		txt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		txt.set_anchors_preset(Control.PRESET_FULL_RECT)
		slot.add_child(txt)
		brow.add_child(slot)
		basket_slots.append({"panel": slot, "label": txt, "style": sl})
	iv.add_child(brow)
	var drow := HBoxContainer.new()
	drow.add_theme_constant_override("separation", 8)
	var dl := _label("成品菜", 12, Color(0.70, 0.66, 0.58))
	dl.custom_minimum_size = Vector2(52, 0)
	drow.add_child(dl)
	for rid in COOK_RECIPE_IDS:
		var chip := _label("", 12, Color(0.62, 0.60, 0.54))
		chip.custom_minimum_size = Vector2(88, 0)
		drow.add_child(chip)
		dish_labels[rid] = chip
	iv.add_child(drow)

	# 右下：行动按钮
	action_panel = PanelContainer.new()
	action_panel.name = "ActionPanel"
	action_panel.position = Vector2(836, 602)
	action_panel.size = Vector2(428, 104)
	action_panel.add_theme_stylebox_override("panel", _panel_style(0.90))
	ui_root.add_child(action_panel)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 5)
	action_panel.add_child(av)
	var arow1 := HBoxContainer.new()
	arow1.add_theme_constant_override("separation", 8)
	btn_skip = Button.new()
	btn_skip.text = "收工 → 黄昏"
	_style_button(btn_skip, 14)
	btn_skip.pressed.connect(_on_skip_pressed)
	arow1.add_child(btn_skip)
	btn_night = Button.new()
	btn_night.text = "进入夜晚"
	_style_button(btn_night, 14)
	btn_night.pressed.connect(_on_end_dusk_pressed)
	arow1.add_child(btn_night)
	btn_nolamp = Button.new()
	btn_nolamp.text = "今晚不挂灯"
	_style_button(btn_nolamp, 14)
	btn_nolamp.pressed.connect(_on_nolamp_pressed)
	arow1.add_child(btn_nolamp)
	av.add_child(arow1)
	var arow2 := HBoxContainer.new()
	arow2.add_theme_constant_override("separation", 8)
	btn_oil = Button.new()
	btn_oil.text = "买灯油 2钱"
	_style_button(btn_oil, 14)
	btn_oil.pressed.connect(_on_buy_oil_pressed)
	arow2.add_child(btn_oil)
	btn_restart = Button.new()
	btn_restart.text = "重开 (R)"
	_style_button(btn_restart, 14)
	btn_restart.pressed.connect(_on_restart_pressed)
	arow2.add_child(btn_restart)
	av.add_child(arow2)

	# 交互提示 / 操作提示 / Toast
	prompt_panel = PanelContainer.new()
	prompt_panel.name = "PromptPanel"
	prompt_panel.position = Vector2(330, 486)
	prompt_panel.size = Vector2(620, 44)
	prompt_panel.add_theme_stylebox_override("panel", _panel_style(0.82, Color(0.78, 0.58, 0.30, 0.9)))
	prompt_panel.visible = false
	ui_root.add_child(prompt_panel)
	prompt_label = _label("", 18, Color(1.0, 0.92, 0.72))
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt_panel.add_child(prompt_label)
	hint_label = _outline_label("WASD 移动 · E 交互 · C 做饭 · 空格 收工 · Q 画质 · H 隐藏 UI", 14, Color(0.88, 0.88, 0.80))
	hint_label.position = Vector2(330, 534)
	hint_label.size = Vector2(620, 22)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui_root.add_child(hint_label)
	toast = _outline_label("", 18, Color(1.0, 0.90, 0.68))
	toast.position = Vector2(290, 70)
	toast.size = Vector2(700, 52)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast.modulate.a = 0.0
	ui_root.add_child(toast)

	_build_cook_panel()
	_build_night_panel()
	_build_result_panel()

func _build_cook_panel() -> void:
	cook_panel = PanelContainer.new()
	cook_panel.name = "CookPanel"
	cook_panel.position = Vector2(350, 140)
	cook_panel.size = Vector2(580, 420)
	cook_panel.add_theme_stylebox_override("panel", _panel_style(0.97, Color(0.82, 0.60, 0.30, 0.95)))
	cook_panel.visible = false
	ui_root.add_child(cook_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	cook_panel.add_child(v)
	var head := HBoxContainer.new()
	head.add_child(_label("灶台 · 今晚做什么？", 20, Color(1.0, 0.88, 0.62)))
	var close := Button.new()
	close.text = "关闭 (Esc)"
	_style_button(close, 13)
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.pressed.connect(_close_cook_panel)
	head.add_child(close)
	v.add_child(head)
	cook_queue_label = _label("锅是空的", 13, Color(0.82, 0.78, 0.68))
	v.add_child(cook_queue_label)
	cook_bar = _bar(Color(0.12, 0.10, 0.08), Color(0.90, 0.52, 0.22))
	cook_bar.custom_minimum_size = Vector2(0, 7)
	cook_bar.value = 0.0
	v.add_child(cook_bar)
	var hline := HSeparator.new()
	v.add_child(hline)
	for i in COOK_RECIPE_IDS.size():
		var rid := str(COOK_RECIPE_IDS[i])
		var rec := GD.recipe(rid)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var key := _label(str(i + 1), 15, Color(0.98, 0.78, 0.38))
		key.custom_minimum_size = Vector2(20, 0)
		row.add_child(key)
		var info := _label("", 14, Color(0.92, 0.90, 0.84))
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var b := Button.new()
		b.text = "开火"
		b.custom_minimum_size = Vector2(82, 28)
		_style_button(b, 13)
		b.pressed.connect(_on_cook_pressed.bind(rid))
		row.add_child(b)
		v.add_child(row)
		recipe_labels[rid] = info
		recipe_buttons[rid] = b
	var foot := _label("食材在开火时扣除；锅里的菜跨夜会完成。", 12, Color(0.66, 0.64, 0.58))
	v.add_child(foot)

func _build_night_panel() -> void:
	night_panel = PanelContainer.new()
	night_panel.name = "NightPanel"
	night_panel.position = Vector2(270, 100)
	night_panel.size = Vector2(740, 520)
	night_panel.add_theme_stylebox_override("panel", _panel_style(0.97, Color(0.82, 0.60, 0.30, 0.95)))
	night_panel.visible = false
	ui_root.add_child(night_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	night_panel.add_child(v)
	var head := HBoxContainer.new()
	head.add_child(_label("收摊 · 炉火还亮着", 22, Color(1.0, 0.88, 0.62)))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	night_restart_btn = Button.new()
	night_restart_btn.text = "重开"
	_style_button(night_restart_btn, 13)
	night_restart_btn.pressed.connect(_on_restart_pressed)
	head.add_child(night_restart_btn)
	v.add_child(head)
	settlement_label = _label("", 15, Color(0.92, 0.88, 0.78))
	settlement_label.custom_minimum_size = Vector2(0, 54)
	settlement_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(settlement_label)
	festival_label = _label("", 15, Color(0.98, 0.76, 0.40))
	festival_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	festival_label.custom_minimum_size = Vector2(0, 36)
	v.add_child(festival_label)
	v.add_child(_label("今晚可以升一条设施线（三选一）", 14, Color(0.82, 0.78, 0.68)))
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 10)
	for key in GD.UPGRADE_ORDER:
		var def: Dictionary = GD.UPGRADES[key]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _panel_style(0.65, Color(0.44, 0.34, 0.22, 0.8)))
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)
		cv.add_child(_label(str(def["name"]), 16, Color(0.98, 0.86, 0.62)))
		var lv := _label("L1", 12, Color(0.78, 0.74, 0.64))
		cv.add_child(lv)
		upgrade_level_labels[key] = lv
		var desc := _label(str(def["desc"]), 12, Color(0.82, 0.80, 0.72))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(200, 52)
		cv.add_child(desc)
		var cost := _label(GD.fmt_cost(def["cost"]), 13, Color(0.95, 0.72, 0.38))
		cv.add_child(cost)
		var b := Button.new()
		b.text = "升级 L2"
		_style_button(b, 13)
		b.pressed.connect(_on_upgrade_pressed.bind(key))
		cv.add_child(b)
		upgrade_buttons[key] = b
		cards.add_child(card)
	v.add_child(cards)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	night_oil_btn = Button.new()
	night_oil_btn.text = "向柳担买灯油 · 2 钱"
	_style_button(night_oil_btn, 14)
	night_oil_btn.pressed.connect(_on_buy_oil_pressed)
	foot.add_child(night_oil_btn)
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp2)
	night_next_btn = Button.new()
	night_next_btn.text = "开始第 2 天"
	_style_button(night_next_btn, 15)
	night_next_btn.pressed.connect(_on_next_day_pressed)
	foot.add_child(night_next_btn)
	v.add_child(foot)

func _build_result_panel() -> void:
	result_panel = PanelContainer.new()
	result_panel.name = "ResultPanel"
	result_panel.position = Vector2(320, 150)
	result_panel.size = Vector2(640, 420)
	result_panel.add_theme_stylebox_override("panel", _panel_style(0.97, Color(0.92, 0.68, 0.30, 0.95)))
	result_panel.visible = false
	ui_root.add_child(result_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	result_panel.add_child(v)
	result_title = _label("河灯会 · 成", 28, Color(1.0, 0.86, 0.52))
	result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(result_title)
	result_body = _label("", 16, Color(0.94, 0.90, 0.80))
	result_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_body.custom_minimum_size = Vector2(580, 180)
	v.add_child(result_body)
	var again := Button.new()
	again.text = "重新开张 · 第 1 天"
	again.custom_minimum_size = Vector2(0, 44)
	_style_button(again, 17)
	again.pressed.connect(_on_restart_pressed)
	v.add_child(again)

func _on_quality_selected(index: int) -> void:
	set_quality(str(QUALITY_ORDER[index]))

func _on_hide_pressed() -> void:
	toggle_ui()

func toggle_ui() -> void:
	ui_layer.visible = not ui_layer.visible
	if ui_layer.visible:
		show_toast("界面已显示")
	else:
		print("VALLEY_LIFE_UI_HIDDEN · 按 H 显示")

func show_toast(msg: String) -> void:
	if toast == null:
		return
	toast.text = msg
	toast.modulate.a = 1.0
	toast_timer = 2.2

# ---------------------------------------------------------------- 世界交互物
func _make_world_label(text: String, color: Color, pos: Vector3, size: int = 34, pixel: float = 0.0040) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = system_font
	l.font_size = size
	l.pixel_size = pixel
	l.outline_size = 8
	l.outline_modulate = Color(0.05, 0.04, 0.03, 0.95)
	l.modulate = color
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = pos
	add_child(l)
	return l

func _build_gatherables() -> void:
	for n in GD.NODES:
		var id := str(n["id"])
		var x: float = (n["pos"] as Vector2).x
		var z: float = (n["pos"] as Vector2).y
		var res := str(n["res"])
		var gy: float = world.ground_y(x, z)
		var prop: Node3D = world.build_gather_prop(res, x, z)
		var col := Color(str((GD.RESOURCES[res] as Dictionary)["color"]))
		var ring: MeshInstance3D = world.make_ring(0.52, col)
		ring.position = Vector3(x, gy + 0.035, z)
		add_child(ring)
		var label := _make_world_label(str(n["name"]), Color(1.0, 0.92, 0.74), Vector3(x, gy + 1.05, z), 34, 0.0038)
		node_visuals[id] = {
			"data": n, "prop": prop, "ring": ring, "label": label,
			"pos": Vector3(x, gy, z),
		}
	for key in world.lamps.keys():
		var e: Dictionary = world.lamps[key]
		var base: Vector3 = e["post_base"]
		var name: String = str((GD.LAMP_SPOTS[key] as Dictionary)["name"])
		var ring: MeshInstance3D = world.make_ring(0.46, Color(1.0, 0.68, 0.30))
		ring.position = base + Vector3(0, 0.035, 0)
		ring.visible = false
		add_child(ring)
		var label := _make_world_label(name + "灯位", Color(1.0, 0.78, 0.44), base + Vector3(0, 2.72, 0), 34, 0.0040)
		lamp_visuals[key] = {"ring": ring, "label": label, "pos": base}
	stove_ring = world.make_ring(0.62, Color(1.0, 0.58, 0.28))
	stove_ring.position = world.stove_pos + Vector3(0, 0.035, 0)
	add_child(stove_ring)
	stove_label = _make_world_label("灶台", Color(1.0, 0.88, 0.66), world.stove_pos + Vector3(0, 1.62, 0), 36, 0.0040)

func _panel_open() -> bool:
	return (cook_panel != null and cook_panel.visible) or (night_panel != null and night_panel.visible) or (result_panel != null and result_panel.visible)

func _update_player(delta: float) -> void:
	var dir := Vector3.ZERO
	if not _panel_open() and sim.run_state == "playing" and not movie_running:
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			dir.z -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			dir.z += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			dir.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			dir.x += 1.0
	dir.y = 0.0
	var moving := dir.length_squared() > 0.001
	if moving:
		dir = dir.normalized()
		var step: float = 3.4 * delta
		var nx: float = player_pos.x + dir.x * step
		var nz: float = player_pos.z + dir.z * step
		if _walkable(nx, nz):
			player_pos.x = nx
			player_pos.z = nz
		elif _walkable(nx, player_pos.z):
			player_pos.x = nx
		elif _walkable(player_pos.x, nz):
			player_pos.z = nz
		var target_rot := atan2(dir.x, dir.z)
		world.traveler.rotation.y = lerp_angle(world.traveler.rotation.y, target_rot, clampf(delta * 14.0, 0.0, 1.0))
	var ty: float = world.surface_y(player_pos.x, player_pos.z)
	player_pos.y = lerpf(player_pos.y, ty, clampf(delta * 12.0, 0.0, 1.0))
	world.traveler.position = player_pos
	world.animate_player(delta, moving)

func _walkable(x: float, z: float) -> bool:
	if x < -9.7 or x > 9.7 or z < -11.0 or z > 14.9:
		return false
	if absf(x) < 2.22:
		var on_bridge: bool = absf(z - 1.0) < 0.86 and absf(x) < 4.4
		var on_stones: bool = absf(z - 8.1) < 0.64 and absf(x) < 2.36
		if not (on_bridge or on_stones):
			return false
	return true

func _update_camera(delta: float) -> void:
	if photo_mode != "":
		return
	var target := player_pos + Vector3(0, 0.9, 0)
	var desired := target + Vector3(0, 4.6, 8.2)
	desired.y = maxf(desired.y, world.height_at(desired.x, desired.z) + 1.2)
	var k: float = 1.0 - exp(-delta * 3.0)
	cam.position = cam.position.lerp(desired, k)
	cam_look = cam_look.lerp(target, 1.0 - exp(-delta * 4.0))
	cam.look_at(cam_look, Vector3.UP)
	if trauma > 0.0:
		trauma = maxf(0.0, trauma - delta * 1.7)
		var s: float = trauma * trauma
		cam.h_offset = sin(anim_time * 37.0) * 0.055 * s
		cam.v_offset = sin(anim_time * 31.0 + 1.3) * 0.040 * s
	else:
		cam.h_offset = 0.0
		cam.v_offset = 0.0

func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)

func set_photo_mode(preset: String) -> void:
	if preset == "" or preset == "follow":
		photo_mode = ""
		cam_look = player_pos + Vector3(0, 0.9, 0)
		cam.position = cam_look + Vector3(0, 4.6, 8.2)
		return
	if not PHOTO_CAMS.has(preset):
		return
	photo_mode = preset
	var d: Dictionary = PHOTO_CAMS[preset]
	cam.position = d["pos"]
	cam.fov = float(d["fov"])
	cam_look = d["target"]
	cam.look_at(cam_look, Vector3.UP)
	cam.h_offset = 0.0
	cam.v_offset = 0.0

func _update_interactions() -> void:
	active_interact = {}
	if _panel_open() or not show_world_labels:
		_set_prompt("")
		_refresh_world_label_visibility()
		return
	var best_d := 2.55
	var best: Dictionary = {}
	for id in node_visuals.keys():
		var v: Dictionary = node_visuals[id]
		var d: float = _flat_dist(player_pos, v["pos"])
		if d < best_d:
			best_d = d
			best = {"kind": "node", "id": id}
	if stove_ring != null:
		var d2: float = _flat_dist(player_pos, world.stove_pos)
		if d2 < best_d:
			best_d = d2
			best = {"kind": "stove"}
	if sim.phase == 2 and not sim.lamp_chosen:
		for key in lamp_visuals.keys():
			var d3: float = _flat_dist(player_pos, lamp_visuals[key]["pos"])
			if d3 < best_d:
				best_d = d3
				best = {"kind": "lamp", "id": key}
	for g in sim.guests:
		if str(g["state"]) != "waiting":
			continue
		var gid := str(g["id"])
		if not guest_visuals.has(gid):
			continue
		var d4: float = _flat_dist(player_pos, (guest_visuals[gid]["root"] as Node3D).position)
		if d4 < best_d:
			best_d = d4
			best = {"kind": "guest", "id": gid}
	active_interact = best
	_set_prompt(_prompt_for(best))
	_refresh_world_label_visibility()

func _flat_dist(a: Vector3, b: Vector3) -> float:
	var dx := a.x - b.x
	var dz := a.z - b.z
	return sqrt(dx * dx + dz * dz)

func _prompt_for(best: Dictionary) -> String:
	if best.is_empty():
		if sim.phase == 2:
			if not sim.lamp_chosen:
				return "黄昏了：走到桥头/渡口/营地灯柱旁按 E 挂灯，或点右下「今晚不挂灯」"
			if not sim.all_guests_resolved():
				return "客人到了：走到客人身边按 E 上菜"
			return "今晚忙完了：点右下「进入夜晚」收摊"
		if sim.phase == 3:
			return ""
		return ""
	match str(best["kind"]):
		"node":
			var v: Dictionary = node_visuals[str(best["id"])]
			var n: Dictionary = v["data"]
			var res := str(n["res"])
			var rname := str((GD.RESOURCES[res] as Dictionary)["name"])
			return "[E] 采集 · %s（%s 剩 %d）" % [str(n["name"]), rname, sim.node_charge(str(n["id"]))]
		"stove":
			var extra := ""
			if not sim.cook_queue.is_empty():
				extra = " · 锅里 %s（%.0fs）" % [str(GD.recipe(str(sim.cook_queue[0]["id"]))["name"]), sim.cook_time_left]
			return "[E] 灶台 · 做菜 / 看锅%s" % extra
		"lamp":
			var lname := str((GD.LAMP_SPOTS[str(best["id"])] as Dictionary)["name"])
			return "[E] 挂灯 · %s（灯油 %d，一晚一盏）" % [lname, sim.oil]
		"guest":
			for g in sim.guests:
				if str(g["id"]) == str(best["id"]):
					var wants: Array[String] = []
					for wid in g["want"]:
						wants.append(str(GD.recipe(str(wid))["name"]))
					return "[E] 上菜 · %s 想吃 %s（耐心 %.0fs）" % [str(g["short"]), " / ".join(wants), float(g["patience"])]
	return ""

func _set_prompt(text: String) -> void:
	if prompt_label == null:
		return
	prompt_panel.visible = text != "" and not _panel_open()
	prompt_label.text = text

func _refresh_world_label_visibility() -> void:
	var show := show_world_labels and not _panel_open()
	var a_kind := str(active_interact.get("kind", ""))
	var a_id := str(active_interact.get("id", ""))
	for id in node_visuals.keys():
		var v: Dictionary = node_visuals[id]
		var d: float = _flat_dist(player_pos, v["pos"])
		var active: bool = a_kind == "node" and a_id == id
		if is_instance_valid(v["label"]):
			(v["label"] as Label3D).visible = show and active
		if is_instance_valid(v["ring"]):
			(v["ring"] as MeshInstance3D).visible = show and int(sim.node_charge(id)) > 0 and (active or d < 8.0)
	for key in lamp_visuals.keys():
		var lv: Dictionary = lamp_visuals[key]
		var d2: float = _flat_dist(player_pos, lv["pos"])
		var active2: bool = a_kind == "lamp" and a_id == key
		var lit: bool = sim.lamp_chosen and sim.lamp_spot == key
		if is_instance_valid(lv["label"]):
			(lv["label"] as Label3D).visible = show and (active2 or (lit and d2 < 8.0))
		if is_instance_valid(lv["ring"]):
			(lv["ring"] as MeshInstance3D).visible = show and sim.phase == 2 and not sim.lamp_chosen and d2 < 8.0
	if stove_label != null and is_instance_valid(stove_label):
		stove_label.visible = show and a_kind == "stove"
	if stove_ring != null and is_instance_valid(stove_ring):
		stove_ring.visible = show
	for gid in guest_visuals.keys():
		var ent: Dictionary = guest_visuals[gid]
		var active3: bool = a_kind == "guest" and a_id == gid
		if is_instance_valid(ent["label"]):
			(ent["label"] as Label3D).visible = show and active3 and str((ent["label"] as Label3D).text) != ""
	if not show:
		prompt_panel.visible = false

func _sync_modal_hud() -> void:
	if status_panel == null:
		return
	var modal: bool = night_panel.visible or result_panel.visible
	status_panel.visible = not modal
	resource_panel.visible = not modal
	inventory_panel.visible = not modal
	action_panel.visible = not modal
	var cook := cook_panel.visible
	guest_panel.visible = sim.phase == 2 and not modal and not cook
	hint_label.visible = not modal and not cook
	if modal:
		prompt_panel.visible = false

func _update_rings(delta: float) -> void:
	var t := anim_time
	for id in node_visuals.keys():
		var v: Dictionary = node_visuals[id]
		var ring_ref = v["ring"]
		if not is_instance_valid(ring_ref):
			continue
		var ring: MeshInstance3D = ring_ref
		var mat := ring.material_override as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("time", t)
		var active: bool = not active_interact.is_empty() and str(active_interact.get("kind", "")) == "node" and str(active_interact.get("id", "")) == id
		var s: float = 1.0 + (0.10 + 0.06 * sin(t * 3.2)) if active else 1.0
		ring.scale = Vector3.ONE * s
	for key in lamp_visuals.keys():
		var ring2_ref = lamp_visuals[key]["ring"]
		if not is_instance_valid(ring2_ref):
			continue
		var ring2: MeshInstance3D = ring2_ref
		var mat2 := ring2.material_override as ShaderMaterial
		if mat2 != null:
			mat2.set_shader_parameter("time", t)
		var active2: bool = not active_interact.is_empty() and str(active_interact.get("kind", "")) == "lamp" and str(active_interact.get("id", "")) == key
		ring2.scale = Vector3.ONE * (1.0 + (0.10 + 0.06 * sin(t * 3.2)) if active2 else 1.0)
	if stove_ring != null and is_instance_valid(stove_ring):
		var mat3 := stove_ring.material_override as ShaderMaterial
		if mat3 != null:
			mat3.set_shader_parameter("time", t)
		var active3: bool = not active_interact.is_empty() and str(active_interact.get("kind", "")) == "stove"
		stove_ring.scale = Vector3.ONE * (1.0 + (0.10 + 0.06 * sin(t * 3.2)) if active3 else 1.0)
	_refresh_world_label_visibility()

# ---------------------------------------------------------------- 客人可视化
func _sync_guest_visuals(delta: float) -> void:
	var ids: Dictionary = {}
	for g in sim.guests:
		ids[str(g["id"])] = true
	for gid in guest_visuals.keys():
		if not ids.has(gid):
			var stale: Dictionary = guest_visuals[gid]
			(stale["root"] as Node3D).queue_free()
			guest_visuals.erase(gid)
	for g in sim.guests:
		var gid := str(g["id"])
		if not guest_visuals.has(gid):
			var seat_i: int = clampi(int(g["seat"]), 0, GD.GUEST_SEATS.size() - 1)
			var parts: Dictionary = world.create_guest(g, gid)
			var root: Node3D = parts["root"]
			var label := _make_world_label("", Color(1.0, 0.90, 0.70), Vector3(0, 1.62, 0), 30, 0.0036)
			# Label3D 加到 guest 下，随客人移动
			remove_child(label)
			root.add_child(label)
			label.position = Vector3(0, 1.62, 0)
			root.add_child(_make_guest_shadow())
			guest_visuals[gid] = {"root": root, "parts": parts, "label": label, "seat": seat_i}
		var ent: Dictionary = guest_visuals[gid]
		var root2: Node3D = ent["root"]
		var seat: Vector2 = GD.GUEST_SEATS[int(ent["seat"])]
		var path := _guest_path(seat)
		var p2 := seat
		var facing := 0.0
		var st := str(g["state"])
		if st == "walking":
			var total: float = maxf(0.01, float(g["arrive_total"]))
			var f: float = 1.0 - clampf(float(g["arrive_left"]) / total, 0.0, 1.0)
			p2 = _sample_path(path, f)
			var p3 := _sample_path(path, minf(1.0, f + 0.04))
			facing = atan2(p3.x - p2.x, p3.y - p2.y)
		elif st == "leaving":
			var f2: float = clampf(float(g["leave_left"]) / 3.0, 0.0, 1.0)
			p2 = _sample_path(path, f2)
			var p4 := _sample_path(path, maxf(0.0, f2 - 0.04))
			facing = atan2(p4.x - p2.x, p4.y - p2.y)
		else:
			p2 = seat
			facing = atan2(GD.CAMP_POS.x - seat.x, GD.CAMP_POS.y - seat.y)
		var y: float = world.surface_y(p2.x, p2.y)
		root2.position = Vector3(p2.x, y, p2.y)
		root2.rotation.y = facing
		world.animate_guest(ent["parts"], delta, st == "walking" or st == "leaving")
		var lab: Label3D = ent["label"]
		match st:
			"walking":
				lab.text = "%s 过桥中…" % str(g["short"])
				lab.modulate = Color(0.94, 0.90, 0.80)
			"waiting":
				var wants: Array[String] = []
				for wid in g["want"]:
					wants.append(str(GD.recipe(str(wid))["name"]))
				lab.text = "%s · 想吃 %s" % [str(g["short"]), " / ".join(wants)]
				lab.modulate = Color(1.0, 0.88, 0.62)
			"leaving":
				if bool(g["satisfied"]):
					lab.text = "满足 · +%d 钱" % int(g["paid"])
					lab.modulate = Color(0.62, 0.95, 0.66)
				else:
					lab.text = "等太久，走了…"
					lab.modulate = Color(0.86, 0.62, 0.56)

func _make_guest_shadow() -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(0.60, 0.44)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/decal.gdshader") as Shader
	mat.set_shader_parameter("decal_color", Color(0.015, 0.025, 0.035, 0.62))
	mat.set_shader_parameter("opacity", 1.0)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mat
	mi.rotation.x = -PI * 0.5
	mi.position = Vector3(0, 0.025, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return mi

func _guest_path(seat: Vector2) -> Array:
	var pts: Array = GD.GUEST_PATH.duplicate()
	pts.append(seat)
	return pts

func _sample_path(points: Array, t: float) -> Vector2:
	t = clampf(t, 0.0, 1.0)
	if points.size() < 2:
		return points[0] if not points.is_empty() else Vector2.ZERO
	var total := 0.0
	for i in range(points.size() - 1):
		total += (points[i + 1] as Vector2).distance_to(points[i])
	if total < 0.0001:
		return points[0]
	var want := total * t
	var acc := 0.0
	for i in range(points.size() - 1):
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var seg: float = a.distance_to(b)
		if acc + seg >= want:
			var f: float = (want - acc) / maxf(seg, 0.0001)
			return a.lerp(b, f)
		acc += seg
	return points[points.size() - 1]

# ---------------------------------------------------------------- 世界状态同步
var _last_lit_key := ""

func _sync_world_from_sim(force: bool = false) -> void:
	if world == null or sim == null:
		return
	var lit_key := ""
	if sim.lamp_chosen and sim.lamp_spot != "" and sim.lamp_spot != GD.LAMP_NONE:
		lit_key = sim.lamp_spot
	if force or lit_key != _last_lit_key:
		_last_lit_key = lit_key
		for key in world.lamps.keys():
			world.set_lamp_lit(key, key == lit_key)
	var carrying: bool = sim.phase == 2 and not sim.lamp_chosen
	world.set_player_carry_lantern(carrying)
	world.set_stove_active(not sim.cook_queue.is_empty())
	for id in node_visuals.keys():
		var v: Dictionary = node_visuals[id]
		var ch: int = sim.node_charge(id)
		var res := str((v["data"] as Dictionary)["res"])
		var rname := str((GD.RESOURCES[res] as Dictionary)["name"])
		(v["label"] as Label3D).text = "%s ×%d" % [rname, ch] if ch > 0 else "%s · 明日" % rname
		(v["label"] as Label3D).modulate = Color(1.0, 0.92, 0.74) if ch > 0 else Color(0.60, 0.58, 0.52)
		if is_instance_valid(v["ring"]):
			(v["ring"] as MeshInstance3D).visible = show_world_labels and ch > 0
	for key in lamp_visuals.keys():
		var lv: Dictionary = lamp_visuals[key]
		var lname := str((GD.LAMP_SPOTS[key] as Dictionary)["name"])
		var can_hang: bool = sim.phase == 2 and not sim.lamp_chosen
		if is_instance_valid(lv["ring"]):
			(lv["ring"] as MeshInstance3D).visible = show_world_labels and can_hang
		var lab: Label3D = lv["label"]
		if key == lit_key:
			lab.text = lname + "灯 · 已挂"
			lab.modulate = Color(1.0, 0.78, 0.38)
		elif sim.phase == 2 and not sim.lamp_chosen:
			lab.text = lname + "灯 · 可挂"
			lab.modulate = Color(1.0, 0.90, 0.64)
		else:
			lab.text = lname + "灯位"
			lab.modulate = Color(0.82, 0.80, 0.70)
	if stove_ring != null and is_instance_valid(stove_ring):
		stove_ring.visible = show_world_labels
	if stove_label != null:
		stove_label.text = "灶台" if sim.cook_queue.is_empty() else "灶台 · 烹饪中"

# ---------------------------------------------------------------- 主循环 / 事件
func _process(delta: float) -> void:
	frame_count += 1
	anim_time += delta
	if sim != null:
		sim.update(delta * sim_speed)
		_drain_events()
		_update_player(delta)
		_update_camera(delta)
		_tick_lighting(delta)
		_sync_guest_visuals(delta)
		_update_interactions()
		_update_rings(delta)
		ui_accum += delta
		if ui_accum >= 0.1:
			ui_accum = 0.0
			_sync_ui(false)
		stats_accum += delta
		if stats_accum >= 0.25:
			stats_accum = 0.0
			fps_value = float(Engine.get_frames_per_second())
			ms_value = 1000.0 / maxf(fps_value, 1.0)
			dc_value = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			tris_value = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			if stats_label != null:
				if capture_mode:
					stats_label.text = "真实 GPU · 1280×720 · 截图"
				else:
					stats_label.text = "%d FPS · %.1fms · %d dc · %s tris" % [int(round(fps_value)), ms_value, dc_value, _fmt_k(tris_value)]
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast != null:
			toast.modulate.a = clampf(toast_timer / 0.4, 0.0, 1.0)

func _drain_events() -> void:
	for e in sim.take_events():
		var typ := str(e.get("type", ""))
		match typ:
			"phase":
				_on_phase_event()
			"gather":
				_pop_node_ring(str(e.get("node", "")))
				_flash_basket()
			"cook_start", "cook_done":
				world.set_stove_active(not sim.cook_queue.is_empty())
				_flash_stove()
			"lamp_lit":
				_last_lit_key = ""
				_sync_world_from_sim(true)
				add_trauma(0.22)
			"lamp_none":
				_last_lit_key = ""
				_sync_world_from_sim(true)
				add_trauma(0.10)
			"guests_spawn":
				_refresh_guest_cards(true)
			"serve":
				add_trauma(0.16)
				_flash_coins()
				_refresh_guest_cards(true)
			"guest_timeout":
				add_trauma(0.12)
				_refresh_guest_cards(true)
			"upgrade":
				add_trauma(0.12)
				_flash_coins()
			"night":
				_close_cook_panel()
				_populate_night_panel()
				night_panel.visible = sim.run_state == "playing"
				_refresh_guest_cards(true)
			"festival_win":
				add_trauma(0.35)
				_show_result()
			"festival_fail":
				add_trauma(0.18)
				_populate_night_panel()
			"day":
				_on_day_event()
			"restart":
				_after_restart()
		if e.has("text"):
			show_toast(str(e["text"]))
	if night_panel != null and night_panel.visible and sim.phase == 3:
		_populate_night_panel()
	_sync_world_from_sim(false)

func _on_phase_event() -> void:
	var key: String = sim.phase_key()
	_set_phase_lighting(key)
	world.set_player_carry_lantern(key == "dusk" and not sim.lamp_chosen)
	if key == "night":
		_close_cook_panel()
		if sim.run_state == "playing":
			_populate_night_panel()
			night_panel.visible = true
		else:
			_show_result()
	if key == "morning" or key == "noon":
		night_panel.visible = false
		_end_dusk_armed = false
	_sync_world_from_sim(true)
	_refresh_guest_cards(true)

func _on_day_event() -> void:
	_close_cook_panel()
	night_panel.visible = false
	result_panel.visible = false
	_clear_guest_visuals()
	_last_lit_key = ""
	for key in world.lamps.keys():
		world.set_lamp_lit(key, false)
	world.set_player_carry_lantern(false)
	world.set_stove_active(false)
	_snap_lighting(sim.phase_key())
	_end_dusk_armed = false
	player_pos.y = world.surface_y(player_pos.x, player_pos.z)
	world.traveler.position = player_pos
	_sync_world_from_sim(true)
	_refresh_guest_cards(true)
	_sync_ui(true)
	show_toast("第 %d 天 · %s" % [sim.day, str(GD.day_info(sim.day)["title"])])

func _clear_guest_visuals() -> void:
	for gid in guest_visuals.keys():
		(guest_visuals[gid]["root"] as Node3D).queue_free()
	guest_visuals.clear()
	guest_card_sig = ""
	for c in guest_cards_root.get_children():
		c.queue_free()
	guest_cards.clear()

func _after_restart() -> void:
	_close_cook_panel()
	night_panel.visible = false
	result_panel.visible = false
	_clear_guest_visuals()
	_last_lit_key = ""
	for key in world.lamps.keys():
		world.set_lamp_lit(key, false)
	world.set_player_carry_lantern(false)
	world.set_stove_active(false)
	_snap_lighting("morning")
	photo_mode = ""
	player_pos = Vector3(GD.PLAYER_START.x, world.surface_y(GD.PLAYER_START.x, GD.PLAYER_START.y), GD.PLAYER_START.y)
	world.traveler.position = player_pos
	world.traveler.rotation.y = 0.0
	cam_look = player_pos + Vector3(0, 0.9, 0)
	cam.position = cam_look + Vector3(0, 4.6, 8.2)
	_end_dusk_armed = false
	_sync_world_from_sim(true)
	_refresh_guest_cards(true)
	_sync_ui(true)
	show_toast("重新开张 · 第 1 天")

func _pop_node_ring(id: String) -> void:
	if id == "" or not node_visuals.has(id):
		return
	var ring: MeshInstance3D = node_visuals[id]["ring"]
	ring.scale = Vector3.ONE * 1.35
	var tw := create_tween()
	tw.tween_property(ring, "scale", Vector3.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _flash_basket() -> void:
	if basket_label == null:
		return
	basket_label.modulate = Color(1.5, 1.3, 0.8)
	var tw := create_tween()
	tw.tween_property(basket_label, "modulate", Color.WHITE, 0.35)

func _flash_coins() -> void:
	if coin_label == null:
		return
	coin_label.modulate = Color(1.6, 1.4, 0.7)
	var tw := create_tween()
	tw.tween_property(coin_label, "modulate", Color.WHITE, 0.45)

func _flash_stove() -> void:
	if cook_bar == null:
		return
	cook_bar.modulate = Color(1.4, 1.2, 0.7)
	var tw := create_tween()
	tw.tween_property(cook_bar, "modulate", Color.WHITE, 0.3)

func _fmt_k(v: int) -> String:
	if v >= 1000:
		return "%.1fk" % (float(v) / 1000.0)
	return str(v)

# ---------------------------------------------------------------- UI 同步
func _sync_ui(force: bool = false) -> void:
	if sim == null or day_label == null:
		return
	var st: Dictionary = sim.get_state()
	var day_n: int = int(st["day"])
	var phase_name := str(st["phase_name"])
	var weather_name := str((st["weather"] as Dictionary)["name"])
	var fest := bool(st["festival"])
	day_label.text = "第 %d 天 · %s %s · 秋 · %s%s" % [
		day_n, phase_name, str(st["clock"]), weather_name, " · 河灯会" if fest else ""
	]
	var dur: float = maxf(0.01, float(st["duration"]))
	phase_bar.value = 100.0 if int(st["phase"]) == 3 else clampf(float(st["time_left"]) / dur * 100.0, 0.0, 100.0)
	goal_label.text = _objective_text(st)
	coin_label.text = "铜钱 %d" % int(st["coins"])
	oil_label.text = "灯油 %d/%d" % [int(st["oil"]), int(st["oil_max"])]
	rep_label.text = "口碑 %d/%d" % [int(st["rep"]), GD.REP_MAX]
	rep_label.modulate = Color(1.0, 0.84, 0.38) if int(st["rep"]) >= GD.FESTIVAL_REP else Color.WHITE
	wood_label.text = "木柴 %d" % int(st["wood"])
	basket_label.text = "篮子 %d/%d" % [int(st["basket_count"]), int(st["basket_cap"])]
	_update_basket_slots(st)
	_update_dish_labels(st)
	_update_guest_panel(st, force)
	btn_skip.visible = int(st["phase"]) <= 1 and str(st["run_state"]) == "playing"
	btn_night.visible = int(st["phase"]) == 2
	btn_nolamp.visible = int(st["phase"]) == 2 and not bool(st["lamp_chosen"])
	btn_oil.disabled = not bool(st["oil_shop_unlocked"]) or int(st["oil"]) >= int(st["oil_max"]) or int(st["coins"]) < int(st["oil_price"])
	btn_oil.text = "买灯油 %d钱" % int(st["oil_price"])
	if cook_panel.visible:
		_refresh_cook_panel(st)
	if night_panel.visible:
		_populate_night_panel()
	_sync_modal_hud()
	_sync_world_from_sim(false)

func _objective_text(st: Dictionary) -> String:
	var info: Dictionary = GD.day_info(int(st["day"]))
	var head := "【%s】%s" % [str(info["title"]), str(info["goal"])]
	var dyn := ""
	if str(st["run_state"]) == "won":
		dyn = "河灯会成功：你的小店在这一晚被看见。"
	elif int(st["phase"]) == 3:
		dyn = "收摊：今日 +%d 钱 · 招待 %d 位 · 错过 %d 位。选一条设施升级，或直接开始下一天。" % [int(st["day_income"]), int(st["day_served"]), int(st["day_missed"])]
	elif int(st["phase"]) == 2:
		if not bool(st["lamp_chosen"]):
			dyn = "黄昏：走到灯柱旁按 E 挂灯；灯决定今晚谁先来。"
		elif not bool(st["guests_resolved"]):
			dyn = "上菜：靠近客人按 E；不匹配的菜只付 60%。"
		else:
			dyn = "客人安顿好了：点『进入夜晚』收摊。"
	else:
		if int(st["basket_count"]) == 0:
			dyn = "先去采集：营地附近有鱼篓、野菜；过桥有柿子树与柴堆。"
		elif _dish_total(st) == 0:
			dyn = "篮子有食材：回营地灶台按 E 做菜。"
		else:
			dyn = "备好菜就挂灯待客；还能再采 %d 件。" % (int(st["basket_cap"]) - int(st["basket_count"]))
	return head + "\n" + dyn

func _dish_total(st: Dictionary) -> int:
	var n := 0
	for rid in COOK_RECIPE_IDS:
		n += int((st["dishes"] as Dictionary).get(str(rid), 0))
	return n

func _update_basket_slots(st: Dictionary) -> void:
	var items: Array[String] = []
	for k in GD.FOOD_KEYS:
		for i in int((st["basket"] as Dictionary).get(k, 0)):
			items.append(str(k))
	for i in 6:
		var slot: Dictionary = basket_slots[i]
		var lab: Label = slot["label"]
		var style: StyleBoxFlat = slot["style"]
		if i < items.size():
			var res := items[i]
			var col := Color(str((GD.RESOURCES[res] as Dictionary)["color"]))
			lab.text = str((GD.RESOURCES[res] as Dictionary)["short"])
			lab.add_theme_color_override("font_color", Color(0.12, 0.09, 0.06))
			style.bg_color = col.darkened(0.10)
			style.border_color = col.lightened(0.25)
		else:
			lab.text = "·"
			lab.add_theme_color_override("font_color", Color(0.48, 0.45, 0.38))
			style.bg_color = Color(0.13, 0.11, 0.09, 0.9)
			style.border_color = Color(0.38, 0.30, 0.20, 0.8)

func _update_dish_labels(st: Dictionary) -> void:
	var dishes: Dictionary = st["dishes"]
	for rid in COOK_RECIPE_IDS:
		var rid2 := str(rid)
		var n: int = int(dishes.get(rid2, 0))
		var lab: Label = dish_labels[rid2]
		var name := str(GD.recipe(rid2)["name"])
		lab.text = "%s ×%d" % [name, n]
		lab.add_theme_color_override("font_color", Color(0.96, 0.86, 0.64) if n > 0 else Color(0.52, 0.50, 0.44))

func _update_guest_panel(st: Dictionary, force: bool) -> void:
	var phase: int = int(st["phase"])
	guest_panel.visible = phase == 2
	if not guest_panel.visible:
		return
	_refresh_guest_cards(force)

func _refresh_guest_cards(force: bool = false) -> void:
	if guest_cards_root == null or sim == null:
		return
	var ids: Array[String] = []
	for g in sim.guests:
		ids.append(str(g["id"]))
	var sig := ",".join(ids)
	if sig != guest_card_sig or force:
		guest_card_sig = sig
		for c in guest_cards_root.get_children():
			c.queue_free()
		guest_cards.clear()
		if ids.is_empty():
			var ph := _label("挂灯后，客人会从桥那头过来。", 13, Color(0.70, 0.68, 0.60))
			ph.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ph.custom_minimum_size = Vector2(280, 56)
			guest_cards_root.add_child(ph)
		for g in sim.guests:
			var gid := str(g["id"])
			var card := PanelContainer.new()
			card.custom_minimum_size = Vector2(0, 82)
			card.add_theme_stylebox_override("panel", _panel_style(0.55, Color(0.40, 0.32, 0.22, 0.8)))
			var cv := VBoxContainer.new()
			cv.add_theme_constant_override("separation", 3)
			card.add_child(cv)
			var top := HBoxContainer.new()
			var name_l := _label(str(g["short"]), 15, Color(0.98, 0.88, 0.66))
			name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			top.add_child(name_l)
			var status_l := _label("", 12, Color(0.80, 0.78, 0.68))
			top.add_child(status_l)
			cv.add_child(top)
			var want_l := _label("", 12, Color(0.82, 0.82, 0.74))
			cv.add_child(want_l)
			var bar := _bar(Color(0.12, 0.10, 0.08), Color(0.84, 0.56, 0.26))
			bar.custom_minimum_size = Vector2(0, 6)
			cv.add_child(bar)
			guest_cards_root.add_child(card)
			guest_cards[gid] = {"name": name_l, "status": status_l, "want": want_l, "bar": bar}
	for g in sim.guests:
		var gid := str(g["id"])
		if not guest_cards.has(gid):
			continue
		var card: Dictionary = guest_cards[gid]
		var wants: Array[String] = []
		for wid in g["want"]:
			wants.append(str(GD.recipe(str(wid))["name"]))
		(card["want"] as Label).text = "想吃：%s" % " / ".join(wants)
		var stt := str(g["state"])
		var status := ""
		match stt:
			"walking": status = "过桥中"
			"waiting": status = "等待点菜"
			"leaving": status = "满足" if bool(g["satisfied"]) else "离开"
		(card["status"] as Label).text = status
		var ratio: float = clampf(float(g["patience"]) / maxf(0.01, float(g["patience_max"])), 0.0, 1.0)
		var bar2: ProgressBar = card["bar"]
		bar2.value = ratio * 100.0
		if stt == "leaving" and bool(g["satisfied"]):
			bar2.add_theme_stylebox_override("fill", _fill_style(Color(0.42, 0.78, 0.42)))
			(card["status"] as Label).add_theme_color_override("font_color", Color(0.62, 0.92, 0.62))
		elif stt == "leaving":
			bar2.add_theme_stylebox_override("fill", _fill_style(Color(0.72, 0.34, 0.30)))
			(card["status"] as Label).add_theme_color_override("font_color", Color(0.92, 0.58, 0.52))
		else:
			var fc := Color(0.42, 0.78, 0.42) if ratio > 0.55 else (Color(0.90, 0.72, 0.28) if ratio > 0.28 else Color(0.88, 0.36, 0.28))
			bar2.add_theme_stylebox_override("fill", _fill_style(fc))
			(card["status"] as Label).add_theme_color_override("font_color", Color(0.80, 0.78, 0.68))

func _fill_style(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(4)
	return s

func _refresh_cook_panel(st: Dictionary) -> void:
	if not sim.cook_queue.is_empty():
		var first: Dictionary = sim.cook_queue[0]
		var rid := str(first["id"])
		cook_queue_label.text = "烹饪中：%s（%.1fs） · 排队 %d/%d" % [str(GD.recipe(rid)["name"]), sim.cook_time_left, sim.cook_queue.size(), sim.cook_capacity()]
		cook_bar.value = (1.0 - clampf(sim.cook_time_left / maxf(0.01, sim.cook_total), 0.0, 1.0)) * 100.0
	else:
		cook_queue_label.text = "锅是空的 · 做好的菜会留在柜台上"
		cook_bar.value = 0.0
	for rid in COOK_RECIPE_IDS:
		var id := str(rid)
		var rec := GD.recipe(id)
		var inputs: Array[String] = []
		for k in (rec["inputs"] as Dictionary).keys():
			inputs.append("%s×%d" % [str((GD.RESOURCES[k] as Dictionary)["name"]), int(rec["inputs"][k])])
		var lab: Label = recipe_labels[id]
		var lock := ""
		if not sim.recipe_unlocked(id):
			lock = " · 灶台 L2 解锁"
		lab.text = "%s · %s · 卖 %d 钱%s" % [str(rec["name"]), " + ".join(inputs), int(rec["price"]), lock]
		lab.add_theme_color_override("font_color", Color(0.92, 0.90, 0.84) if sim.recipe_unlocked(id) else Color(0.52, 0.50, 0.46))
		var btn: Button = recipe_buttons[id]
		btn.disabled = not sim.can_cook(id)
		btn.text = "开火" if sim.recipe_unlocked(id) else "未解锁"

# ---------------------------------------------------------------- 占位状态 / 面板与输入
var _end_dusk_armed := false

func _toggle_cook_panel() -> void:
	if cook_panel == null:
		return
	if sim.phase == 3:
		show_toast("灶台已经封火了；明天再做饭")
		return
	cook_panel.visible = not cook_panel.visible
	if cook_panel.visible:
		night_panel.visible = false
		_refresh_cook_panel(sim.get_state())
	_sync_ui(true)

func _close_cook_panel() -> void:
	if cook_panel != null:
		cook_panel.visible = false

func _on_cook_pressed(id: String) -> void:
	sim.start_cook(id)
	_drain_events()
	_sync_ui(true)

func _on_skip_pressed() -> void:
	sim.skip_to_dusk()
	_drain_events()
	_sync_ui(true)

func _on_end_dusk_pressed() -> void:
	if sim.phase != 2:
		return
	if not sim.lamp_chosen:
		if not _end_dusk_armed:
			_end_dusk_armed = true
			show_toast("还没挂灯：再点一次『进入夜晚』会摸黑收摊（口碑 −1）")
			return
	_end_dusk_armed = false
	sim.end_dusk()
	_drain_events()
	_sync_ui(true)

func _on_nolamp_pressed() -> void:
	sim.choose_lamp(GD.LAMP_NONE)
	_drain_events()
	_sync_ui(true)

func _on_buy_oil_pressed() -> void:
	sim.buy_oil()
	_drain_events()
	_sync_ui(true)

func _on_upgrade_pressed(key: String) -> void:
	sim.buy_upgrade(key)
	_drain_events()
	_populate_night_panel()
	_sync_ui(true)

func _on_next_day_pressed() -> void:
	sim.start_next_day()
	_drain_events()
	_sync_ui(true)

func _on_restart_pressed() -> void:
	sim.restart()
	_drain_events()
	_sync_ui(true)

func _populate_night_panel() -> void:
	if night_panel == null or sim == null:
		return
	var st: Dictionary = sim.get_state()
	var sum: Dictionary = st["day_summary"]
	if sum.is_empty():
		sum = {"day": st["day"], "income": st["day_income"], "served": st["day_served"], "missed": st["day_missed"], "tips": st["day_tips"]}
	var lines: Array[String] = []
	lines.append("第 %d 天 · 今日收入 +%d 钱（小费 %d） · 招待 %d 位 · 错过 %d 位" % [
		int(sum.get("day", st["day"])), int(sum.get("income", 0)), int(sum.get("tips", 0)),
		int(sum.get("served", 0)), int(sum.get("missed", 0))
	])
	lines.append("铜钱 %d · 木柴 %d · 灯油 %d/%d · 口碑 %d/%d（河灯会门槛 %d）" % [
		int(st["coins"]), int(st["wood"]), int(st["oil"]), int(st["oil_max"]), int(st["rep"]), GD.REP_MAX, GD.FESTIVAL_REP
	])
	settlement_label.text = "\n".join(lines)
	if bool(st["festival"]):
		var prog: Dictionary = st["festival_progress"]
		var result := str(st["festival_result"])
		var tail := ""
		if result == "win":
			tail = " · 河灯会成了！"
		elif result == "fail":
			tail = " · 未过，第 %d 天补办。" % (int(st["day"]) + 1)
		festival_label.text = "河灯会：满意 %d/%d · 口碑 %d/%d%s" % [
			int(prog["satisfied"]), int(prog["need"]), int(st["rep"]), int(prog["rep_need"]), tail
		]
	else:
		festival_label.text = ""
	for key in GD.UPGRADE_ORDER:
		var lvl: int = int((st["upgrades"] as Dictionary).get(key, 1))
		var lvlab: Label = upgrade_level_labels[key]
		var btn: Button = upgrade_buttons[key]
		lvlab.text = "L%d / L2" % lvl
		lvlab.add_theme_color_override("font_color", Color(0.62, 0.92, 0.62) if lvl >= 2 else Color(0.78, 0.74, 0.64))
		if lvl >= 2:
			btn.text = "已 L2"
			btn.disabled = true
		elif int(st["upgrades_bought_tonight"]) >= 1:
			btn.text = "今晚已升级"
			btn.disabled = true
		else:
			var cost: Dictionary = GD.UPGRADES[key]["cost"]
			var affordable: bool = int(st["coins"]) >= int(cost["coins"]) and int(st["wood"]) >= int(cost["wood"])
			btn.text = "升级 L2 · %s" % GD.fmt_cost(cost)
			btn.disabled = not affordable
	night_oil_btn.disabled = not bool(st["oil_shop_unlocked"]) or int(st["oil"]) >= int(st["oil_max"]) or int(st["coins"]) < int(st["oil_price"])
	if bool(st["festival"]) and str(st["festival_result"]) == "fail":
		night_next_btn.text = "第 %d 天 · 补办河灯会" % (int(st["day"]) + 1)
	else:
		night_next_btn.text = "开始第 %d 天" % (int(st["day"]) + 1)
	night_next_btn.disabled = false
	var head := "收摊 · 炉火还亮着"
	if bool(st["festival"]):
		head = "河灯会 · 收摊"
	if str(st["festival_result"]) == "fail":
		head = "河灯会未过 · 明天补办"
	# 标题在 _build_night_panel 中是第一个 Label；这里只改它
	var first := night_panel.get_child(0).get_child(0).get_child(0) as Label
	if first != null:
		first.text = head

func _show_result() -> void:
	if result_panel == null:
		return
	night_panel.visible = false
	result_panel.visible = true
	var st: Dictionary = sim.get_state()
	result_title.text = "河灯会 · 成"
	result_body.text = "第 %d 天 · 口碑 %d/%d · 铜钱 %d\n招待 %d 位客人 · 错过 %d 位 · 今日 +%d 钱\n设施：灶台 L%d · 客房 L%d · 渡口 L%d\n\n三条流派都能再来：换一盏灯，换一条采集路线。" % [
		int(st["day"]), int(st["rep"]), GD.FESTIVAL_REP, int(st["coins"]),
		int(st["day_served"]), int(st["day_missed"]), int(st["day_income"]),
		int((st["upgrades"] as Dictionary)["stove"]), int((st["upgrades"] as Dictionary)["room"]), int((st["upgrades"] as Dictionary)["ferry"])
	]

func _interact() -> void:
	if active_interact.is_empty():
		return
	var kind := str(active_interact.get("kind", ""))
	match kind:
		"node":
			var id := str(active_interact.get("id", ""))
			sim.gather(id)
		"stove":
			_toggle_cook_panel()
		"lamp":
			sim.choose_lamp(str(active_interact.get("id", "")))
		"guest":
			var gid := str(active_interact.get("id", ""))
			for i in range(sim.guests.size() - 1, -1, -1):
				if str(sim.guests[i]["id"]) == gid and str(sim.guests[i]["state"]) == "waiting":
					sim.serve_guest(i)
					add_trauma(0.16)
					_flash_coins()
					break
	_drain_events()
	_sync_ui(true)

func _input(event: InputEvent) -> void:
	if movie_running:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_E:
				if cook_panel.visible:
					_close_cook_panel()
					_sync_ui(true)
				elif result_panel.visible or night_panel.visible:
					pass
				else:
					_interact()
			KEY_C:
				var d := _flat_dist(player_pos, world.stove_pos)
				if d < 2.6:
					_toggle_cook_panel()
				else:
					show_toast("离灶台太远：回营地再按 C")
			KEY_ESCAPE:
				if cook_panel.visible:
					_close_cook_panel()
					_sync_ui(true)
			KEY_SPACE:
				if sim.phase <= 1:
					_on_skip_pressed()
				elif sim.phase == 2:
					_on_end_dusk_pressed()
				elif sim.phase == 3 and night_panel.visible:
					_on_next_day_pressed()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				if cook_panel.visible:
					var idx: int = event.keycode - KEY_1
					if idx >= 0 and idx < COOK_RECIPE_IDS.size():
						_on_cook_pressed(str(COOK_RECIPE_IDS[idx]))
			KEY_Q:
				cycle_quality()
			KEY_H:
				toggle_ui()
			KEY_R:
				_on_restart_pressed()

# ---------------------------------------------------------------- Autoplay / 媒体 / 测试钩子
func _auto_teleport(x: float, z: float) -> void:
	player_pos = Vector3(x, world.surface_y(x, z), z)
	world.traveler.position = player_pos
	_update_interactions()

func _auto_teleport_node(id: String) -> void:
	if not node_visuals.has(id):
		return
	var p: Vector3 = node_visuals[id]["pos"]
	_auto_teleport(p.x + 0.75, p.z + 0.75)

func _auto_teleport_lamp(key: String) -> void:
	if not lamp_visuals.has(key):
		return
	var p: Vector3 = lamp_visuals[key]["pos"]
	_auto_teleport(p.x + 0.55, p.z + 0.55)

func _auto_interact() -> void:
	_sync_guest_visuals(0.016)
	_update_interactions()
	_interact()

func _auto_wait(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if bool(cond.call()):
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return false

func _waiting_count() -> int:
	var n := 0
	for g in sim.guests:
		if str(g["state"]) == "waiting":
			n += 1
	return n

func _start_autoplay() -> void:
	if autoplay_running:
		return
	autoplay_running = true
	sim_speed = 4.0
	_run_autoplay()

func _run_autoplay() -> void:
	await get_tree().create_timer(0.5).timeout
	var ok := true
	for item in [["fish_east", 2], ["veg_east", 2], ["persimmon_west", 2]]:
		_auto_teleport_node(str(item[0]))
		for i in int(item[1]):
			_auto_interact()
			await get_tree().process_frame
	print("AUTOPLAY basket=", sim.basket_count(), " ", sim.basket)
	_auto_teleport(GD.STOVE_POS.x + 0.65, GD.STOVE_POS.y + 0.65)
	_auto_interact()   # 打开灶台面板
	await get_tree().process_frame
	_on_cook_pressed("fish_soup")
	ok = ok and await _auto_wait(func(): return int(sim.dishes.get("fish_soup", 0)) >= 1, 8.0)
	_on_cook_pressed("sweet_fruit")
	ok = ok and await _auto_wait(func(): return int(sim.dishes.get("sweet_fruit", 0)) >= 1, 8.0)
	_close_cook_panel()
	print("AUTOPLAY dishes=", sim.dishes, " ok=", ok)
	sim.skip_to_dusk()
	_drain_events()
	_sync_ui(true)
	_auto_teleport_lamp("bridge")
	_auto_interact()   # 挂桥头灯
	ok = ok and await _auto_wait(func(): return _waiting_count() >= 2, 8.0)
	print("AUTOPLAY guests=", sim.guests.size(), " waiting=", _waiting_count(), " oil=", sim.oil)
	var guard := 0
	while _waiting_count() > 0 and guard < 6:
		guard += 1
		var gid := ""
		for g in sim.guests:
			if str(g["state"]) == "waiting":
				gid = str(g["id"])
				break
		if gid == "":
			break
		if guest_visuals.has(gid):
			var gp: Vector3 = (guest_visuals[gid]["root"] as Node3D).position
			_auto_teleport(gp.x + 0.7, gp.z + 0.7)
			_auto_interact()
		await get_tree().create_timer(0.4).timeout
	_drain_events()
	_sync_ui(true)
	await get_tree().create_timer(0.3).timeout
	sim.end_dusk()
	_drain_events()
	_sync_ui(true)
	await get_tree().create_timer(0.4).timeout
	print("AUTOPLAY night day=", sim.day, " income=", sim.day_income, " served=", sim.day_served, " rep=", sim.rep, " coins=", sim.coins)
	sim.start_next_day()
	_drain_events()
	_sync_ui(true)
	await get_tree().create_timer(0.3).timeout
	print("VALLEY_LIFE_AUTOPLAY_DONE ok=%s day=%d coins=%d rep=%d" % [str(ok), sim.day, sim.coins, sim.rep])

func _start_movie() -> void:
	if movie_running:
		return
	movie_running = true
	sim_speed = 0.0
	_run_movie()

func _run_movie() -> void:
	debug_capture_mode(true)
	await get_tree().create_timer(0.45).timeout
	# 1) 晨 · 河湾采鱼（第三人称跟随）
	sim.reset()
	sim.basket = {"fish": 0, "persimmon": 0, "mushroom": 0, "veg": 0}
	_auto_teleport_node("fish_east")
	sim.gather("fish_east")
	sim.gather("fish_east")
	_drain_events()
	set_photo_mode("follow")
	show_toast("晨 · 河湾采鱼：篮子 2/6")
	_sync_ui(true)
	await get_tree().create_timer(2.0).timeout
	# 2) 午 · 灶台开火
	sim.basket = {"fish": 2, "persimmon": 2, "mushroom": 0, "veg": 2}
	_auto_teleport(GD.STOVE_POS.x + 0.65, GD.STOVE_POS.y + 0.65)
	_toggle_cook_panel()
	sim.start_cook("fish_soup")
	_drain_events()
	set_photo_mode("camp")
	show_toast("午 · 灶台开火：清汤鱼")
	_sync_ui(true)
	await get_tree().create_timer(2.0).timeout
	# 3) 暮 · 挂灯，客人过桥
	sim._tick_cook(60.0)
	_close_cook_panel()
	sim.skip_to_dusk()
	_drain_events()
	_auto_teleport_lamp("bridge")
	sim.choose_lamp("bridge")
	_drain_events()
	var walk_i := 0
	for g in sim.guests:
		g["arrive_left"] = float(g["arrive_total"]) * (0.68 + 0.10 * float(walk_i))
		walk_i += 1
	_sync_guest_visuals(0.016)
	set_photo_mode("stones")
	show_toast("暮 · 桥头挂灯：灯亮，客人过桥")
	_sync_ui(true)
	await get_tree().create_timer(2.2).timeout
	# 4) 上菜 · 客人落座
	for g in sim.guests:
		g["state"] = "waiting"
		g["arrive_left"] = 0.0
	sim.dishes["fish_soup"] = 2
	sim.dishes["sweet_fruit"] = 1
	_sync_guest_visuals(0.016)
	for i in range(sim.guests.size() - 1, -1, -1):
		sim.serve_guest(i)
	_drain_events()
	_auto_teleport(6.2, 14.6)
	set_photo_mode("follow")
	show_toast("上菜 · 两位客人都满意：铜钱 + 口碑")
	_sync_ui(true)
	await get_tree().create_timer(2.0).timeout
	# 5) 夜 · 收摊升级
	sim.end_dusk()
	_drain_events()
	sim.coins = 96
	sim.wood = 9
	sim.rep = 32
	_populate_night_panel()
	set_photo_mode("night_camp")
	toast_timer = 0.0
	if toast != null:
		toast.modulate.a = 0.0
	_sync_ui(true)
	await get_tree().create_timer(2.2).timeout
	print("VALLEY_LIFE_MOVIE_DONE frames=", frame_count)

# ---------------------------------------------------------------- 工具钩子
func debug_capture_mode(on: bool) -> void:
	capture_mode = on
	if on and stats_label != null:
		stats_label.text = "真实 GPU · 1280×720 · 截图"

func debug_set_clean(on: bool) -> void:
	show_world_labels = not on
	if on:
		_set_prompt("")
		for id in node_visuals.keys():
			if is_instance_valid(node_visuals[id]["ring"]):
				(node_visuals[id]["ring"] as MeshInstance3D).visible = false
		for key in lamp_visuals.keys():
			if is_instance_valid(lamp_visuals[key]["ring"]):
				(lamp_visuals[key]["ring"] as MeshInstance3D).visible = false
		if stove_ring != null and is_instance_valid(stove_ring):
			stove_ring.visible = false
	_refresh_world_label_visibility()

func debug_setup(day: int, phase_key: String, opts: Dictionary = {}) -> void:
	sim.reset()
	if toast != null:
		toast_timer = 0.0
		toast.modulate.a = 0.0
	sim.day = day
	sim.coins = int(opts.get("coins", GD.COINS_START))
	sim.wood = int(opts.get("wood", GD.WOOD_START))
	sim.oil = int(opts.get("oil", GD.OIL_START))
	sim.rep = int(opts.get("rep", 0))
	sim.upgrades = {
		"stove": int(opts.get("stove", 1)),
		"room": int(opts.get("room", 1)),
		"ferry": int(opts.get("ferry", 1)),
	}
	var basket_in: Dictionary = opts.get("basket", {})
	for k in GD.FOOD_KEYS:
		sim.basket[k] = int(basket_in.get(k, 0))
	var dishes_in: Dictionary = opts.get("dishes", {})
	for r in GD.RECIPES:
		sim.dishes[str(r["id"])] = int(dishes_in.get(str(r["id"]), 0))
	var pidx := 0
	for i in GD.PHASES.size():
		if str(GD.PHASES[i]["key"]) == phase_key:
			pidx = i
	sim.phase = pidx
	sim.phase_duration = float(GD.PHASES[pidx]["duration"])
	sim.phase_time_left = sim.phase_duration
	sim._reset_nodes()
	if opts.has("lamp"):
		sim.phase = 2
		sim.phase_duration = float(GD.PHASES[2]["duration"])
		sim.phase_time_left = sim.phase_duration
		sim.choose_lamp(str(opts["lamp"]))
		if bool(opts.get("walking", false)):
			var wi := 0
			for g in sim.guests:
				var frac: float = clampf(float(opts.get("walk_frac", 0.45)) - 0.06 * float(wi), 0.05, 0.95)
				g["state"] = "walking"
				g["arrive_left"] = float(g["arrive_total"]) * (1.0 - frac)
				wi += 1
		elif bool(opts.get("waiting", true)):
			for g in sim.guests:
				g["state"] = "waiting"
				g["arrive_left"] = 0.0
	if pidx == 3:
		sim.upgrades_bought_tonight = 0
		sim._build_summary()
		if opts.has("festival_result"):
			sim.festival_result = str(opts["festival_result"])
			sim.run_state = "won" if sim.festival_result == "win" else "playing"
	_close_cook_panel()
	night_panel.visible = false
	result_panel.visible = false
	_clear_guest_visuals()
	_last_lit_key = ""
	for key in world.lamps.keys():
		world.set_lamp_lit(key, false)
	world.set_stove_active(false)
	var pp: Vector2 = opts.get("player", GD.PLAYER_START)
	player_pos = Vector3(pp.x, world.surface_y(pp.x, pp.y), pp.y)
	world.traveler.position = player_pos
	_snap_lighting(phase_key)
	_sync_guest_visuals(0.016)
	_sync_world_from_sim(true)
	_refresh_guest_cards(true)
	_sync_ui(true)
	if pidx == 3:
		_populate_night_panel()
		night_panel.visible = sim.run_state != "won"
		if sim.run_state == "won":
			_show_result()
	if bool(opts.get("open_cook", false)):
		cook_panel.visible = true
		_refresh_cook_panel(sim.get_state())
	if opts.has("photo"):
		set_photo_mode(str(opts["photo"]))
	if opts.has("quality"):
		set_quality(str(opts["quality"]))
	if opts.has("ui"):
		ui_layer.visible = bool(opts["ui"])
	if opts.has("clean"):
		debug_set_clean(bool(opts["clean"]))
	_drain_events()
	if toast != null:
		toast_timer = 0.0
		toast.modulate.a = 0.0

func debug_serve_waiting() -> void:
	for i in range(sim.guests.size() - 1, -1, -1):
		if str(sim.guests[i]["state"]) == "waiting":
			sim.serve_guest(i)
	_drain_events()
	_sync_ui(true)

func debug_end_dusk() -> void:
	sim.end_dusk()
	_drain_events()
	_sync_ui(true)

func debug_next_day() -> void:
	sim.start_next_day()
	_drain_events()
	_sync_ui(true)

func debug_advance(dt: float) -> void:
	sim.update(dt)
	_drain_events()
	_sync_ui(true)

func get_state() -> Dictionary:
	var sim_state: Dictionary = sim.get_state() if sim != null else {}
	return {
		"sim": sim_state,
		"day": sim.day if sim != null else 0,
		"phase": sim.phase_key() if sim != null else "",
		"run_state": sim.run_state if sim != null else "",
		"festival_result": sim.festival_result if sim != null else "",
		"player": [player_pos.x, player_pos.y, player_pos.z],
		"nodes": node_visuals.size(),
		"lamps": world.lamps.size() if world != null else 0,
		"guests_visual": guest_visuals.size(),
		"quality": quality,
		"photo": photo_mode,
		"panels": {
			"cook": cook_panel.visible if cook_panel != null else false,
			"night": night_panel.visible if night_panel != null else false,
			"result": result_panel.visible if result_panel != null else false,
		},
		"ui": {
			"visible": ui_layer.visible if ui_layer != null else false,
			"prompt": prompt_label.text if prompt_label != null else "",
			"day": day_label.text if day_label != null else "",
			"coins": coin_label.text if coin_label != null else "",
			"oil": oil_label.text if oil_label != null else "",
			"rep": rep_label.text if rep_label != null else "",
			"basket": basket_label.text if basket_label != null else "",
		},
		"perf": {"fps": fps_value, "ms": ms_value, "dc": dc_value, "tris": tris_value},
		"frames": frame_count,
		"gl": {
			"renderer": RenderingServer.get_video_adapter_name(),
			"method": str(ProjectSettings.get_setting("rendering/renderer/rendering_method")),
			"direct_light_available": false,
			"fallback_sun": "unshaded shader sun + projected shadow decals",
			"fallback_ao": "baked vertex AO + contact decals",
		},
	}
