extends Node3D
# 果冻泻湖岛 · Atoll Jelly — 主控（Godot 4.6 / GL Compatibility）
# 环境/天空/后处理 + 世界构建 + 相机 + 中文 HUD + 开关/参数/时间 + 自动演示（--autoplay）。

const DEFAULT_TOGGLES := {"jelly": true, "waves": true, "plane": true, "cut_view": false, "auto_tour": false}
const DEFAULT_PARAMS := {"jelly_wobble": 1.0, "wave_height": 1.0, "jelly_opacity": 0.88, "gloss": 1.0}

var diorama: Diorama
var rig: CameraRig
var hud: JellyHud
var env: Environment
var sun: DirectionalLight3D
var fill: DirectionalLight3D
var grade_layer: CanvasLayer
var grade_rect: ColorRect

var toggles: Dictionary = DEFAULT_TOGGLES.duplicate(true)
var params: Dictionary = DEFAULT_PARAMS.duplicate(true)

var time_index := 0
var palette_cur: Dictionary = {}
var palette_from: Dictionary = {}
var palette_target: Dictionary = {}
var palette_blend := 1.0

var anim_elapsed := 0.0
var frame_count := 0
var fps_value := 60.0
var dc_value := 0
var tris_value := 0
var _stats_accum := 0.0
var _prev_preset := "overview"

var _autoplay := false
var _autoplay_t := 0.0
var _autoplay_stage := -1
const AUTOPLAY_END := 12.4

func _ready() -> void:
	_build_diorama()
	_build_environment()
	_build_camera()
	_build_post()
	_build_hud()
	reset_demo(true)
	print("JELLY_LAGOON_READY renderer=", RenderingServer.get_video_adapter_name(),
		" method=", str(ProjectSettings.get_setting("rendering/renderer/rendering_method")))
	if OS.get_cmdline_user_args().has("--autoplay"):
		_start_autoplay()

func _build_diorama() -> void:
	diorama = Diorama.new()
	diorama.name = "Diorama"
	add_child(diorama)
	diorama.build()

func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = diorama.mats["sky"]
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.52
	env.glow_strength = 1.0
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.92
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)
	# 规范路径灯（本机 GL Compatibility 直射光不可用；实际视觉由 unshaded 自算光照承担，
	# 保留节点便于换机/换驱动复测 —— 见 GT-R17）
	sun = DirectionalLight3D.new()
	sun.name = "SunCanonical"
	sun.rotation_degrees = Vector3(-52.0, -40.0, 0.0)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 30.0
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.5
	add_child(sun)
	fill = DirectionalLight3D.new()
	fill.name = "FillCanonical"
	fill.rotation_degrees = Vector3(-30.0, 140.0, 0.0)
	fill.light_energy = 0.4
	fill.shadow_enabled = false
	add_child(fill)

func _build_camera() -> void:
	rig = CameraRig.new()
	rig.name = "CameraRig"
	add_child(rig)
	rig.build()

func _build_post() -> void:
	grade_layer = CanvasLayer.new()
	grade_layer.name = "PostGrade"
	grade_layer.layer = 1
	add_child(grade_layer)
	grade_rect = ColorRect.new()
	grade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	grade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grade_rect.material = diorama.mats["post"]
	grade_layer.add_child(grade_rect)

func _build_hud() -> void:
	hud = JellyHud.new()
	hud.name = "HUD"
	add_child(hud)
	hud.build()
	hud.toggle_requested.connect(_on_hud_toggle)
	hud.action_requested.connect(_on_hud_action)
	hud.slider_changed.connect(_on_hud_slider)

func reset_demo(instant: bool = true) -> void:
	toggles = DEFAULT_TOGGLES.duplicate(true)
	params = DEFAULT_PARAMS.duplicate(true)
	for k in toggles.keys():
		hud.set_toggle(k, bool(toggles[k]))
	for k in params.keys():
		hud.set_slider_value(k, float(params[k]))
	hud.set_strata_visible(false)
	hud.set_params_visible(true)
	hud.visible = true
	hud.ui_visible = true
	rig.auto_tour = false
	_prev_preset = "overview"
	_apply_time_instant(0)
	set_camera_preset("overview", instant)
	diorama.seaplane.set_schedule_time(9.5)
	diorama.anim_time = 0.0
	_apply_palette_to_nodes()

# ------------------------------------------------------------------ 状态设置

func set_toggle(key: String, on: bool) -> void:
	if not toggles.has(key):
		return
	toggles[key] = on
	hud.set_toggle(key, on)
	match key:
		"cut_view":
			hud.set_strata_visible(on)
			if on:
				if rig.preset_name != "cut":
					_prev_preset = rig.preset_name
				set_camera_preset("cut")
				hud.show_toast("切面分层 · 四层糖果色")
			else:
				if rig.preset_name == "cut":
					set_camera_preset(_prev_preset if _prev_preset != "cut" else "overview")
				hud.show_toast("切面分层：关")
		"auto_tour":
			rig.auto_tour = on
			hud.show_toast("自动巡演：开" if on else "自动巡演：关")
		"plane":
			hud.show_toast("水上飞机日程：开" if on else "水上飞机日程：暂停")
		"jelly":
			hud.show_toast("果冻晃动：开" if on else "果冻晃动：关")
		"waves":
			hud.show_toast("波浪：开" if on else "波浪：关")

func set_camera_preset(name: String, instant: bool = false) -> void:
	if not CameraRig.PRESETS.has(name):
		return
	if bool(toggles.get("cut_view", false)) and name != "cut":
		toggles["cut_view"] = false
		hud.set_toggle("cut_view", false)
		hud.set_strata_visible(false)
	rig.set_preset(name, instant)
	hud.set_camera_active(name)

func set_slider(key: String, v: float) -> void:
	if not params.has(key):
		return
	params[key] = v
	hud.set_slider_value(key, v)

func _apply_time_instant(idx: int) -> void:
	time_index = wrapi(idx, 0, 3)
	palette_cur = Palettes.get_mode(time_index).duplicate(true)
	palette_from = palette_cur.duplicate(true)
	palette_target = palette_cur.duplicate(true)
	palette_blend = 1.0
	hud.set_time_active(time_index)
	hud.plane_next_label.text = ""

func set_time_mode(idx: int, instant: bool = false) -> void:
	time_index = wrapi(idx, 0, 3)
	if instant or palette_cur.is_empty():
		_apply_time_instant(time_index)
		_apply_palette_to_nodes()
	else:
		palette_from = palette_cur.duplicate(true)
		palette_target = Palettes.get_mode(time_index).duplicate(true)
		palette_blend = 0.0
		hud.set_time_active(time_index)
	hud.show_toast("时间 / 光照：" + str(Palettes.get_mode(time_index)["name"]))

func _apply_palette_to_nodes() -> void:
	diorama.apply_palette(palette_cur)
	# 规范灯同步（非本机 GL 时作为参考）
	var sd: Vector3 = palette_cur["sun_dir"]
	sun.light_color = palette_cur["sun_color"]
	sun.light_energy = float(palette_cur["sun_energy"]) * 2.0
	var dir := -sd.normalized()
	sun.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP), Vector3.ZERO)
	fill.light_energy = 0.35 + 0.35 * float(palette_cur.get("star_amount", 0.0))
	env.glow_intensity = 0.52 + 0.30 * float(palette_cur.get("star_amount", 0.0))

func _on_hud_toggle(key: String, on: bool) -> void:
	set_toggle(key, on)

func _on_hud_action(action: String) -> void:
	if action == "reset":
		reset_demo(false)
		hud.show_toast("已重置默认")
	elif action.begins_with("camera:"):
		set_camera_preset(action.substr(7))
	elif action.begins_with("time:"):
		set_time_mode(int(action.substr(5)))

func _on_hud_slider(key: String, v: float) -> void:
	params[key] = v

# ------------------------------------------------------------------ 输入

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		match k:
			KEY_1: set_camera_preset("overview")
			KEY_2: set_camera_preset("cut")
			KEY_3: set_camera_preset("island")
			KEY_4: set_camera_preset("villas")
			KEY_5: set_camera_preset("reef")
			KEY_6: set_camera_preset("plane")
			KEY_7: set_camera_preset("jelly")
			KEY_J: set_toggle("jelly", not bool(toggles["jelly"]))
			KEY_W: set_toggle("waves", not bool(toggles["waves"]))
			KEY_P: set_toggle("plane", not bool(toggles["plane"]))
			KEY_C: set_toggle("cut_view", not bool(toggles["cut_view"]))
			KEY_T: set_toggle("auto_tour", not bool(toggles["auto_tour"]))
			KEY_SPACE: set_toggle("auto_tour", not bool(toggles["auto_tour"]))
			KEY_U:
				var vis := not hud.params_visible
				hud.set_params_visible(vis)
				hud.show_toast("参数面板：" + ("开" if vis else "关"))
			KEY_H: hud.toggle_ui()
			KEY_L: set_time_mode(time_index + 1)
			KEY_R: reset_demo(false)
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		rig.handle_input(event)
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			if rig.drag_distance < 6.0 and rig.drag_time < 0.4:
				_try_poke(mb.position)
		return
	if event is InputEventMouseMotion:
		rig.handle_input(event)

func _try_poke(screen_pos: Vector2) -> void:
	if rig == null or rig.cam == null:
		return
	var o := rig.cam.project_ray_origin(screen_pos)
	var d := rig.cam.project_ray_normal(screen_pos)
	if d.y >= -0.001:
		return
	var t := (TerrainField.SEA_Y - o.y) / d.y
	if t <= 0.0:
		return
	var p := o + d * t
	if absf(p.x) > TerrainField.HALF - 0.02 or absf(p.z) > TerrainField.HALF - 0.02:
		return
	if diorama.field.depth_at(p.x, p.z) < 0.04:
		return
	if not bool(toggles["jelly"]):
		set_toggle("jelly", true)
	diorama.set_poke(p.x, p.z)
	hud.show_toast("果冻晃了一下 ✦")

# ------------------------------------------------------------------ 主循环 / 自动演示

func _process(delta: float) -> void:
	frame_count += 1
	anim_elapsed += delta
	if palette_blend < 1.0:
		palette_blend = minf(palette_blend + delta / 0.9, 1.0)
		var e := palette_blend * palette_blend * (3.0 - 2.0 * palette_blend)
		palette_cur = Palettes.blend(palette_from, palette_target, e)
		_apply_palette_to_nodes()
	diorama.advance(delta, toggles, params)
	rig.auto_tour = bool(toggles.get("auto_tour", false))
	var plane_flying := diorama.seaplane.altitude_above_sea > 0.30
	rig.update(delta, diorama.seaplane.global_position, plane_flying)
	_stats_accum += delta
	if _stats_accum >= 0.25:
		_stats_accum = 0.0
		fps_value = Engine.get_frames_per_second()
		dc_value = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		tris_value = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		hud.set_stats(fps_value, dc_value, tris_value)
		hud.set_plane_info(diorama.seaplane.schedule_info())
	if _autoplay:
		_tick_autoplay(delta)

func _start_autoplay() -> void:
	_autoplay = true
	_autoplay_t = 0.0
	_autoplay_stage = -1
	reset_demo(true)
	diorama.seaplane.set_schedule_time(9.5)
	hud.show_toast("自动演示：12 s 巡演")
	print("JELLY_LAGOON_AUTOPLAY_START")

func _tick_autoplay(delta: float) -> void:
	_autoplay_t += delta
	var stage := 0
	if _autoplay_t < 2.2:
		stage = 0
	elif _autoplay_t < 4.0:
		stage = 1
	elif _autoplay_t < 5.6:
		stage = 2
	elif _autoplay_t < 7.2:
		stage = 3
	elif _autoplay_t < 8.8:
		stage = 4
	elif _autoplay_t < 10.2:
		stage = 5
	elif _autoplay_t < 11.1:
		stage = 6
	else:
		stage = 7
	if stage != _autoplay_stage:
		_autoplay_stage = stage
		match stage:
			0:
				set_camera_preset("overview")
			1:
				set_toggle("cut_view", true)
			2:
				set_toggle("cut_view", false)
				set_camera_preset("island")
			3:
				set_camera_preset("villas")
			4:
				set_camera_preset("reef")
			5:
				set_camera_preset("jelly")
			6:
				set_camera_preset("plane")
			7:
				set_camera_preset("overview")
	if _autoplay_t >= AUTOPLAY_END:
		_autoplay = false
		print("JELLY_LAGOON_AUTOPLAY_DONE frames=", frame_count, " elapsed=%.2f" % anim_elapsed)
		get_tree().quit()

# ------------------------------------------------------------------ 状态导出（smoke / 工具）

func get_state() -> Dictionary:
	var st := diorama.get_state()
	st["toggles"] = toggles.duplicate(true)
	st["params"] = params.duplicate(true)
	st["time_index"] = time_index
	st["time_name"] = str(Palettes.get_mode(time_index)["name"])
	st["camera"] = rig.get_state()
	st["hud"] = hud.get_state()
	st["perf"] = {"fps": fps_value, "dc": dc_value, "tris": tris_value}
	st["frames"] = frame_count
	st["elapsed"] = anim_elapsed
	st["gl"] = {
		"renderer": RenderingServer.get_video_adapter_name(),
		"vendor": RenderingServer.get_video_adapter_vendor(),
		"method": str(ProjectSettings.get_setting("rendering/renderer/rendering_method")),
		"direct_light_available": false,
		"fallback": "unshaded self-lit shaders + contact shadow blobs (GT-R17)",
		"glow": env.glow_enabled,
		"sky_shader": true,
		"tonemap": env.tonemap_mode == Environment.TONE_MAPPER_ACES,
		"post_screen_texture": true,
	}
	return st
