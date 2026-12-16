extends Node3D
# 《眠岳脊行》主控：环境/天空/后处理/HUD/机位/迭代预设/概念 grade/autoplay/状态 API。
# 工具：tools/smoke_giant_back.gd、tools/screenshot_giant_back.gd、tools/perf_giant_back.gd。

const WorldScript := preload("res://scripts/world.gd")
const PlayerScript := preload("res://scripts/player.gd")

const PLAYER_START := Vector3(0.45, 0.35, 5.85)

const CAM_ORDER := ["follow", "fire", "ribs", "wide", "ledge"]
const CAM_NAMES_CN := {
	"follow": "跟随", "fire": "火塘近景", "ribs": "眠岳骨廊", "wide": "脊谷远景", "ledge": "断崖回望",
}
const CAM_DEFS := {
	"fire": {"pos": Vector3(-1.9, 1.35, 8.2), "target": Vector3(0.2, 0.95, 3.4), "fov": 52.0},
	"ribs": {"pos": Vector3(1.6, 1.15, -2.6), "target": Vector3(0.3, 2.8, -9.0), "fov": 58.0},
	"wide": {"pos": Vector3(-2.8, 3.4, 8.4), "target": Vector3(0.8, 1.6, -8.6), "fov": 56.0},
	"ledge": {"pos": Vector3(-2.4, 2.2, -6.0), "target": Vector3(1.2, 0.7, -12.2), "fov": 56.0},
}

# 迭代预设：00 = 白模 blockout，01 = 初版（贴图/叶卡/光照第一版），02 = 对照概念整改后（轮次 02/02）
# 每轮具体数值与改动说明见 docs/迭代记录.md
var ITERATION_DEFS: Array = []
var GRADE_DEFS: Dictionary = {}

var world: Node3D
var player: CharacterBody3D
var cam: Camera3D
var env: Environment
var sky_mat: ShaderMaterial
var grade_layer: CanvasLayer
var grade_rect: ColorRect
var grade_mat: ShaderMaterial
var ui_layer: CanvasLayer
var ui_root: Control
var title_panel: PanelContainer
var hint_panel: PanelContainer
var ui_cam_label: Label
var font_regular: SystemFont
var font_bold: SystemFont

var cam_mode := "follow"
var cam_pos := Vector3.ZERO
var cam_target := Vector3.ZERO
var cam_fov := 52.0
var cam_snap := true
var layer_post := true
var iteration := 2
var grade := "B"
var autoplay := false
var auto_t := 0.0
var elapsed := 0.0
var _current_state: Dictionary = {}
var _ui_cam_cache := ""


func _ready() -> void:
	_build_states()
	_setup_input()
	world = WorldScript.new()
	world.name = "World"
	add_child(world)

	_build_environment()

	player = PlayerScript.new()
	player.name = "Player"
	player.world = world
	add_child(player)
	player.global_position = PLAYER_START

	_build_camera()
	_build_post()
	_build_ui()

	apply_iteration(2)
	set_camera("follow", true)
	print("GIANT_BACK_READY gpu=", RenderingServer.get_video_adapter_name(),
		" method=", str(ProjectSettings.get_setting("rendering/renderer/rendering_method")))
	if OS.get_cmdline_user_args().has("--autoplay"):
		start_autoplay()


# ---------------------------------------------------------------- 状态表

func _merge(base: Dictionary, over: Dictionary) -> Dictionary:
	var s: Dictionary = base.duplicate(true)
	for k in over.keys():
		s[k] = over[k]
	return s


func _build_states() -> void:
	var b := {
		"sun_dir": Vector3(0.28, 0.52, -0.62), "sun_color": Color(0.60, 0.74, 1.0, 1.0), "sun_energy": 0.50,
		"fill_dir": Vector3(-0.50, 0.35, 0.45), "fill_color": Color(1.0, 0.60, 0.30, 1.0), "fill_energy": 0.30,
		"ambient_energy": 0.60, "ambient_sky": Color(0.30, 0.44, 0.68, 1.0), "ambient_ground": Color(0.10, 0.13, 0.20, 1.0),
		"top_energy": 0.16, "rim_strength": 0.55, "rim_color": Color(0.58, 0.78, 1.0, 1.0), "rim_power": 3.0,
		"fog_density": 0.020, "fog_color": Color(0.12, 0.19, 0.31, 1.0),
		"sky_top": Color(0.035, 0.07, 0.15, 1.0), "sky_horizon": Color(0.14, 0.22, 0.36, 1.0), "sky_ground": Color(0.06, 0.08, 0.13, 1.0),
		"moon_dir": Vector3(0.28, 0.52, -0.62), "moon_color": Color(0.74, 0.85, 1.0, 1.0), "moon_glow": 0.9, "stars": 0.65,
		"exposure": 1.0, "glow": 0.85,
		"post_saturation": 1.05, "post_contrast": 1.08, "post_vignette": 0.44,
		"post_shadow_tint": Color(-0.010, 0.012, 0.032, 0.0), "post_highlight_tint": Color(0.035, 0.015, -0.012, 0.0),
		"moss_gain": 1.75, "rock_gain": 1.95, "moss_tint": Color(1.0, 1.0, 1.0, 1.0),
		"rock_tint": Color(1.0, 1.0, 1.0, 1.0), "skin_tint": Color(1.12, 0.90, 1.10, 1.0),
		"leaf_sway": 0.05, "star_brightness": 2.1, "fire_brightness": 1.0,
		"water_brightness": 1.65, "cloud_tint": Color(0.82, 0.90, 1.0, 1.0), "cloud_brightness": 0.90,
		"terrain_uv_scale": 0.17, "rib_emission": 0.0, "rib_rim": 0.75,
	}
	# 概念三选一：同一 blockout 构图，只变光照/天空/雾/后处理
	var a_state := _merge(b, {
		"sun_dir": Vector3(-0.35, 0.78, -0.35), "sun_color": Color(1.0, 0.95, 0.85, 1.0), "sun_energy": 0.95,
		"fill_color": Color(0.75, 0.85, 1.0, 1.0), "fill_energy": 0.22,
		"ambient_energy": 0.85, "ambient_sky": Color(0.62, 0.76, 0.90, 1.0), "ambient_ground": Color(0.30, 0.32, 0.28, 1.0),
		"top_energy": 0.28, "rim_strength": 0.15,
		"fog_density": 0.007, "fog_color": Color(0.68, 0.78, 0.86, 1.0),
		"sky_top": Color(0.30, 0.52, 0.82, 1.0), "sky_horizon": Color(0.86, 0.80, 0.66, 1.0), "sky_ground": Color(0.42, 0.48, 0.44, 1.0),
		"moon_color": Color(1.0, 0.95, 0.80, 1.0), "moon_glow": 0.0, "stars": 0.0,
		"exposure": 0.95, "post_saturation": 1.0, "post_contrast": 1.02, "post_vignette": 0.22,
		"post_shadow_tint": Color(0.0, 0.010, 0.020, 0.0), "post_highlight_tint": Color(0.010, 0.010, 0.0, 0.0),
		"cloud_tint": Color(1.0, 1.0, 1.0, 1.0),
	})
	var c_state := _merge(b, {
		"sun_dir": Vector3(0.55, 0.22, -0.70), "sun_color": Color(1.0, 0.48, 0.26, 1.0), "sun_energy": 0.85,
		"fill_dir": Vector3(-0.55, 0.35, 0.40), "fill_color": Color(0.55, 0.42, 0.85, 1.0), "fill_energy": 0.25,
		"ambient_energy": 0.65, "ambient_sky": Color(0.45, 0.32, 0.50, 1.0), "ambient_ground": Color(0.16, 0.12, 0.16, 1.0),
		"top_energy": 0.20, "rim_strength": 0.60, "rim_color": Color(1.0, 0.56, 0.32, 1.0), "rim_power": 2.6,
		"fog_density": 0.018, "fog_color": Color(0.42, 0.28, 0.36, 1.0),
		"sky_top": Color(0.12, 0.10, 0.30, 1.0), "sky_horizon": Color(0.85, 0.42, 0.24, 1.0), "sky_ground": Color(0.14, 0.10, 0.16, 1.0),
		"moon_color": Color(1.0, 0.65, 0.42, 1.0), "moon_glow": 1.0, "stars": 0.25,
		"exposure": 1.0, "post_saturation": 1.08, "post_contrast": 1.06, "post_vignette": 0.40,
		"cloud_tint": Color(1.0, 0.82, 0.80, 1.0),
	})
	GRADE_DEFS = {
		"A": {"state": a_state, "star_count": 0, "label": "晴昼"},
		"B": {"state": b, "star_count": 150, "label": "手绘奇幻·夜蓝"},
		"C": {"state": c_state, "star_count": 50, "label": "暮色"},
	}
	# 迭代预设
	var r00_state := _merge(b, {"fog_density": 0.014})
	# r01 初版（第一轮：贴图/叶卡/光照第一版）
	var r01_state := _merge(b, {
		"fog_density": 0.023, "sun_energy": 0.42, "ambient_energy": 0.54, "top_energy": 0.14,
		"moss_gain": 1.60, "rock_gain": 1.75, "post_vignette": 0.40,
		"water_brightness": 1.50, "star_brightness": 2.4, "fire_brightness": 0.9, "cloud_brightness": 1.05,
	})
	# r02 第二轮（对照概念整改后；改动在 docs/迭代记录.md）：换 v2 贴图 + 骨色提亮 + 光/雾/密度整改
	var r02_state := _merge(b, {
		"fog_density": 0.016, "fog_color": Color(0.10, 0.17, 0.30, 1.0),
		"sun_energy": 0.58, "ambient_energy": 0.50, "ambient_sky": Color(0.26, 0.40, 0.64, 1.0),
		"fill_energy": 0.38, "rim_strength": 0.65, "top_energy": 0.15,
		"moss_gain": 1.30, "rock_gain": 1.45, "moss_tint": Color(0.80, 0.92, 0.94, 1.0),
		"rock_tint": Color(0.96, 0.98, 1.06, 1.0), "terrain_uv_scale": 0.24,
		"rib_emission": 0.085, "rib_rim": 1.0,
		"star_brightness": 2.1, "water_brightness": 1.75, "cloud_brightness": 0.78,
		"cloud_tint": Color(0.80, 0.88, 1.0, 1.0), "leaf_sway": 0.06,
		"post_saturation": 1.02, "post_contrast": 1.06, "post_vignette": 0.42,
		"exposure": 1.05,
	})
	ITERATION_DEFS = [
		{"id": "r00_blockout", "use_textures": false, "leaf_cards": false, "stars": false,
			"red": 0, "green": 0, "star_count": 0, "state": r00_state, "tex_variant": 1},
		{"id": "r01", "use_textures": true, "leaf_cards": true, "stars": true,
			"red": 44, "green": 34, "star_count": 110, "state": r01_state, "tex_variant": 1},
		{"id": "r02", "use_textures": true, "leaf_cards": true, "stars": true,
			"red": 64, "green": 56, "star_count": 150, "state": r02_state, "tex_variant": 2},
	]


# ---------------------------------------------------------------- 环境

func _build_environment() -> void:
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader") as Shader
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.85
	env.glow_strength = 1.0
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 1.0
	env.glow_hdr_scale = 2.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)


func _build_camera() -> void:
	cam = Camera3D.new()
	cam.name = "Camera3D"
	cam.current = true
	cam.near = 0.08
	cam.far = 180.0
	cam.fov = 52.0
	add_child(cam)


func _build_post() -> void:
	grade_layer = CanvasLayer.new()
	grade_layer.name = "PostGradeLayer"
	grade_layer.layer = 1
	add_child(grade_layer)
	grade_mat = ShaderMaterial.new()
	grade_mat.shader = load("res://shaders/post_grade.gdshader") as Shader
	grade_rect = ColorRect.new()
	grade_rect.name = "GradeRect"
	grade_rect.color = Color(1, 1, 1, 1)
	grade_rect.material = grade_mat
	grade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	grade_layer.add_child(grade_rect)


# ---------------------------------------------------------------- UI

func _make_font(bold: bool) -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB", "Heiti SC", "STHeiti",
		"Microsoft YaHei", "Noto Sans CJK SC", "sans-serif"])
	if bold:
		f.font_weight = 700
	return f


func _make_label(text: String, size: int, col: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l


func _panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.09, 0.62)
	sb.border_color = Color(0.55, 0.72, 0.90, 0.28)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 9
	sb.content_margin_bottom = 9
	return sb


func _build_ui() -> void:
	font_regular = _make_font(false)
	font_bold = _make_font(true)
	ui_layer = CanvasLayer.new()
	ui_layer.name = "UILayer"
	ui_layer.layer = 2
	add_child(ui_layer)
	ui_root = Control.new()
	ui_root.name = "UIRoot"
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(ui_root)

	title_panel = PanelContainer.new()
	title_panel.name = "TitlePanel"
	title_panel.add_theme_stylebox_override("panel", _panel_style())
	title_panel.position = Vector2(20, 18)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_panel.add_child(vb)
	vb.add_child(_make_label("眠岳脊行 · 巨神背上峡谷", 22, Color(0.93, 0.96, 1.0), font_bold))
	vb.add_child(_make_label("最小 3D 美术原型 · 工作流试验 T-20261216-004", 13, Color(0.70, 0.80, 0.92), font_regular))
	ui_root.add_child(title_panel)

	hint_panel = PanelContainer.new()
	hint_panel.name = "HintPanel"
	hint_panel.add_theme_stylebox_override("panel", _panel_style())
	hint_panel.position = Vector2(20, 656)
	hint_panel.add_child(_make_label("WASD 移动 · Shift 奔跑 · C 切换机位 · 1/2/3 迭代 · H 隐藏界面", 15, Color(0.88, 0.92, 0.98), font_regular))
	ui_root.add_child(hint_panel)

	ui_cam_label = _make_label("机位：跟随 · 迭代 02/02", 14, Color(0.86, 0.92, 1.0), font_regular)
	ui_cam_label.name = "CamLabel"
	ui_cam_label.position = Vector2(960, 22)
	ui_cam_label.size = Vector2(300, 24)
	ui_cam_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ui_root.add_child(ui_cam_label)
	_update_ui()


func _update_ui() -> void:
	if ui_cam_label == null:
		return
	var cn: String = str(CAM_NAMES_CN.get(cam_mode, cam_mode))
	var it: String = "%02d/02" % iteration if iteration > 0 else "00"
	ui_cam_label.text = "机位：%s · 迭代 %s · 概念 %s" % [cn, it, grade]


func toggle_ui() -> void:
	ui_layer.visible = not ui_layer.visible


func set_ui_visible(v: bool) -> void:
	ui_layer.visible = v


# ---------------------------------------------------------------- 输入

func _add_key_action(action: String, keycode: int) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(action, ev)


func _setup_input() -> void:
	_add_key_action("move_forward", KEY_W)
	_add_key_action("move_back", KEY_S)
	_add_key_action("move_left", KEY_A)
	_add_key_action("move_right", KEY_D)
	_add_key_action("run", KEY_SHIFT)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			var k: int = ke.physical_keycode
			if k == KEY_C:
				_cycle_camera()
			elif k == KEY_H:
				toggle_ui()
			elif k == KEY_1:
				apply_iteration(0)
			elif k == KEY_2:
				apply_iteration(1)
			elif k == KEY_3:
				apply_iteration(2)


func _cycle_camera() -> void:
	var idx: int = CAM_ORDER.find(cam_mode)
	if idx < 0:
		idx = 0
	set_camera(str(CAM_ORDER[(idx + 1) % CAM_ORDER.size()]), false)


# ---------------------------------------------------------------- 状态应用

func _apply_state(state: Dictionary) -> void:
	_current_state = state
	world.set_lighting(state)
	sky_mat.set_shader_parameter("top_color", state["sky_top"])
	sky_mat.set_shader_parameter("horizon_color", state["sky_horizon"])
	sky_mat.set_shader_parameter("ground_color", state["sky_ground"])
	sky_mat.set_shader_parameter("moon_dir", state["moon_dir"])
	sky_mat.set_shader_parameter("moon_color", state["moon_color"])
	sky_mat.set_shader_parameter("moon_glow", float(state["moon_glow"]))
	sky_mat.set_shader_parameter("stars", float(state["stars"]))
	env.tonemap_exposure = float(state["exposure"])
	env.glow_intensity = float(state["glow"])
	grade_mat.set_shader_parameter("saturation", float(state["post_saturation"]))
	grade_mat.set_shader_parameter("contrast", float(state["post_contrast"]))
	grade_mat.set_shader_parameter("vignette", float(state["post_vignette"]))
	grade_mat.set_shader_parameter("shadow_tint", state["post_shadow_tint"])
	grade_mat.set_shader_parameter("highlight_tint", state["post_highlight_tint"])


func set_layer(key: String, on: bool) -> void:
	if key == "post":
		layer_post = on
		grade_rect.visible = on
		return
	world.set_layer(key, on)


func apply_iteration(n: int) -> void:
	iteration = clampi(n, 0, ITERATION_DEFS.size() - 1)
	var def: Dictionary = ITERATION_DEFS[iteration]
	grade = "B"
	world.set_layer("textures", bool(def["use_textures"]))
	world.set_layer("leaf_cards", bool(def["leaf_cards"]))
	world.set_layer("stars", bool(def["stars"]))
	world.set_layer("fog", true)
	world.set_layer("fire", true)
	world.set_layer("cloud", true)
	world.set_layer("waterfall", true)
	set_layer("post", true)
	world.set_leaf_counts(int(def["red"]), int(def["green"]))
	world.set_star_count(int(def["star_count"]))
	world.set_terrain_texture_variant(int(def.get("tex_variant", 1)))
	_apply_state(def["state"])
	_update_ui()


func apply_grade(key: String) -> void:
	if not GRADE_DEFS.has(key):
		return
	grade = key
	var g: Dictionary = GRADE_DEFS[key]
	world.set_layer("textures", false)
	world.set_layer("leaf_cards", false)
	world.set_layer("fog", true)
	var sc: int = int(g["star_count"])
	world.set_star_count(sc)
	world.set_layer("stars", sc > 0)
	_apply_state(g["state"])
	_update_ui()


# ---------------------------------------------------------------- 机位

func set_camera(mode_name: String, snap: bool = true) -> void:
	if mode_name != "follow" and not CAM_DEFS.has(mode_name):
		return
	cam_mode = mode_name
	if snap:
		cam_snap = true
		_update_camera(0.0)
	_update_ui()


func _desired_cam() -> Dictionary:
	if cam_mode == "follow":
		var p: Vector3 = player.global_position
		return {"pos": p + Vector3(0.85, 1.30, 4.1), "target": p + Vector3(0.0, 1.05, -1.6), "fov": 56.0}
	return CAM_DEFS[cam_mode]


func _update_camera(dt: float) -> void:
	if cam == null or player == null:
		return
	var d: Dictionary = _desired_cam()
	var dp: Vector3 = d["pos"]
	var dtar: Vector3 = d["target"]
	var dfov: float = float(d["fov"])
	if cam_snap:
		cam_pos = dp
		cam_target = dtar
		cam_fov = dfov
		cam_snap = false
	else:
		var k: float = 7.0 if cam_mode == "follow" else 4.5
		var a: float = 1.0 - exp(-k * maxf(dt, 0.0001))
		cam_pos = cam_pos.lerp(dp, a)
		cam_target = cam_target.lerp(dtar, a)
		cam_fov = lerpf(cam_fov, dfov, a)
	cam.position = cam_pos
	cam.fov = cam_fov
	if cam_pos.distance_squared_to(cam_target) > 0.01:
		cam.look_at(cam_target, Vector3.UP)


# ---------------------------------------------------------------- autoplay（12s 跑图视频）

func start_autoplay() -> void:
	autoplay = true
	auto_t = 0.0
	apply_iteration(2)
	world.set_layer("fire", true)
	player.reset_to(Vector3(0.45, 0.35, 5.85))
	player.auto_mode = true
	player.auto_input = Vector2.ZERO
	player.auto_run = false
	set_camera("fire", true)


func stop_autoplay() -> void:
	autoplay = false
	if player != null:
		player.auto_mode = false
		player.auto_input = Vector2.ZERO


func _autoplay_step(dt: float) -> void:
	auto_t += dt
	var t: float = auto_t
	player.auto_mode = true
	if t < 1.7:
		cam_mode = "fire"
		player.auto_input = Vector2.ZERO
		player.auto_run = false
	elif t < 2.2:
		cam_mode = "follow"
		player.auto_input = Vector2.ZERO
		player.auto_run = false
	elif t < 6.3:
		cam_mode = "follow"
		player.auto_input = Vector2(0.0, -1.0)
		player.auto_run = false
	elif t < 7.15:
		cam_mode = "follow"
		player.auto_input = Vector2(0.0, -1.0)
		player.auto_run = true
	elif t < 9.4:
		cam_mode = "follow"
		player.auto_input = Vector2.ZERO
		player.auto_run = false
	else:
		cam_mode = "ledge"
		player.auto_input = Vector2.ZERO
		player.auto_run = false
	if _ui_cam_cache != cam_mode:
		_ui_cam_cache = cam_mode
		_update_ui()


# ---------------------------------------------------------------- 主循环 / 状态

func _process(delta: float) -> void:
	elapsed += delta
	if autoplay:
		_autoplay_step(delta)
	world.update(elapsed)
	_update_camera(delta)


func get_state() -> Dictionary:
	var gpu: String = RenderingServer.get_video_adapter_name()
	return {
		"gpu": gpu,
		"vendor": RenderingServer.get_video_adapter_vendor(),
		"method": str(ProjectSettings.get_setting("rendering/renderer/rendering_method")),
		"terrain_tris": world.terrain_tris,
		"terrain_surfaces": world.terrain_mesh.get_surface_count(),
		"ribs": world.rib_count,
		"trees": world.tree_nodes.size(),
		"rocks": world.rock_nodes.size(),
		"bushes": world.bush_nodes.size(),
		"planks": world.plank_count,
		"posts": world.post_count,
		"leaf_red": world.leaf_red_mm.multimesh.instance_count,
		"leaf_green": world.leaf_green_mm.multimesh.instance_count,
		"leaf_red_visible": world.leaf_red_mm.multimesh.visible_instance_count,
		"leaf_green_visible": world.leaf_green_mm.multimesh.visible_instance_count,
		"stars": world.star_mm.multimesh.instance_count,
		"stars_visible": world.star_mm.multimesh.visible_instance_count,
		"layers": world.layers.duplicate(),
		"post_visible": grade_rect.visible,
		"iteration": iteration,
		"grade": grade,
		"cam_mode": cam_mode,
		"player_pos": player.global_position,
		"cam_pos": cam.position,
		"fog_density_base": world.fog_density_base,
		"mesh_instances": _count_meshes(self),
	}


func _count_meshes(node: Node) -> int:
	var n: int = 1 if node is MeshInstance3D else 0
	for c in node.get_children():
		n += _count_meshes(c)
	return n
