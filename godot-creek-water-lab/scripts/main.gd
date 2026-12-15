extends Control
# 同一条河 · 8 种 2D 水面做法 — 主控（Godot 4.6 / GL Compatibility / 1280×720）
# 程序化河道模型 + 8 个水面节点（1–8 热键切换）+ 分层开关/参数/涟漪/雨/闸门/
# 高度场与浅水模拟/河道编辑/选型表/自动巡演（--autoplay）。

const DEFAULT_TOGGLES := {
	"refraction": true, "reflection": true, "caustics": true, "sparkle": true,
	"rain": false, "grid": false, "flow_arrows": false, "flow_heat": false,
}
const DEFAULT_PARAMS := {
	"wave_speed": 1.0, "scale": 1.0, "strength": 1.0,
	"flow_dir": 0.0, "opacity": 0.92, "rain": 0.65,
}
const PARAM_RANGES := {
	"wave_speed": [0.2, 3.0],
	"scale": [0.4, 2.5],
	"strength": [0.0, 2.0],
	"flow_dir": [0.0, 360.0],
	"opacity": [0.3, 1.0],
	"rain": [0.0, 1.0],
}
const AUTOPLAY_END := 14.5

var model: RiverModel
var art: CreekRiverArt
var edit_overlay: CreekEditOverlay
var ripple: RippleField
var wave_sim: WaveSim
var shallow_sim: ShallowSim
var hud: CreekHud

var ground_rect: TextureRect
var water_nodes: Array[CanvasItem] = []
var ribbon_node: MeshInstance2D
var mats: Dictionary = {}
var rain_rect: ColorRect
var post_rect: ColorRect
var noise_tex: ImageTexture
var sheet_tex: ImageTexture
var ring_img: Image

var mode := 0
var toggles: Dictionary = DEFAULT_TOGGLES.duplicate(true)
var params: Dictionary = DEFAULT_PARAMS.duplicate(true)
var time_paused := false
var gate_closed := false
var auto_tour := false
var show_selection := false
var edit_mode := false
var ui_visible := true
var wave_res_index := 1
var shallow_res_index := 1
var sim_time := 0.0
var frame_count := 0
var fps_value := 60.0
var dc_value := 0
var river_revision := 0
var click_count := 0
var water_click_count := 0
var auto_tour_interval := 2.4

var _tour_t := 0.0
var _rebuild_dirty := false
var _drag: Dictionary = {}
var _stats_accum := 0.0
var _autoplay := false
var _autoplay_t := 0.0
var _autoplay_stage := -1
var _ap_done: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	noise_tex = CreekTexLib.make_noise_tex()
	sheet_tex = CreekTexLib.make_sheet_tex()
	ring_img = CreekTexLib.make_ring_image()
	model = RiverModel.new()
	model.setup()
	_build_world()
	_build_sims()
	_build_hud()
	reset_all(true)
	print("CREEK_WATER_READY renderer=", RenderingServer.get_video_adapter_name(),
		" method=", str(ProjectSettings.get_setting("rendering/renderer/rendering_method")))
	if OS.get_cmdline_user_args().has("--autoplay"):
		_start_autoplay()


# ------------------------------------------------------------------ 构建

func _make_water_material(shader_path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(shader_path)
	return m


func _make_water_rect(mat: ShaderMaterial) -> ColorRect:
	var r := ColorRect.new()
	r.position = Vector2.ZERO
	r.size = Vector2(RiverModel.W, RiverModel.H)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = mat
	r.visible = false
	add_child(r)
	return r


func _build_world() -> void:
	ground_rect = TextureRect.new()
	ground_rect.name = "Ground"
	ground_rect.position = Vector2.ZERO
	ground_rect.size = Vector2(RiverModel.W, RiverModel.H)
	ground_rect.texture = model.ground_tex
	ground_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ground_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ground_rect.stretch_mode = TextureRect.STRETCH_SCALE
	ground_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ground_rect)

	var shader_paths := [
		"res://shaders/mode1_sheet.gdshader",
		"res://shaders/mode2_scroll.gdshader",
		"res://shaders/mode3_noise.gdshader",
		"res://shaders/mode4_ribbon.gdshader",
		"res://shaders/mode5_flow.gdshader",
		"res://shaders/mode6_composite.gdshader",
		"res://shaders/mode7_height.gdshader",
		"res://shaders/mode8_shallow.gdshader",
	]
	for i in 8:
		var mat := _make_water_material(shader_paths[i])
		mats["m%d" % (i + 1)] = mat
		if i == 3:
			ribbon_node = MeshInstance2D.new()
			ribbon_node.name = "Mode4_Ribbon"
			ribbon_node.material = mat
			ribbon_node.mesh = model.build_ribbon_mesh(8)
			ribbon_node.visible = false
			add_child(ribbon_node)
			water_nodes.append(ribbon_node)
		else:
			var rect := _make_water_rect(mat)
			rect.name = "Mode%d" % (i + 1)
			water_nodes.append(rect)

	# 所有纹理绑定到 shader
	for i in 8:
		var m: ShaderMaterial = mats["m%d" % (i + 1)]
		if i != 3:
			m.set_shader_parameter("u_field", model.field_tex)
		if i in [1, 2, 3, 4, 5, 6, 7]:
			m.set_shader_parameter("u_noise", noise_tex)
	mats["m1"].set_shader_parameter("u_sheet", sheet_tex)
	mats["m4"].set_shader_parameter("u_across_seg", 8.0)
	mats["m5"].set_shader_parameter("u_flow", model.flow_tex)
	mats["m6"].set_shader_parameter("u_flow", model.flow_tex)
	mats["m6"].set_shader_parameter("u_ground", model.ground_tex)
	mats["m6"].set_shader_parameter("u_reflection", model.refl_tex)
	mats["m7"].set_shader_parameter("u_ground", model.ground_tex)
	mats["m7"].set_shader_parameter("u_reflection", model.refl_tex)

	ripple = RippleField.new()
	ripple.name = "Ripples"
	ripple.setup(ring_img)
	ripple.set_water_points(model.water_points())
	add_child(ripple)

	art = CreekRiverArt.new()
	art.name = "RiverArt"
	add_child(art)
	art.setup(model)

	# 雨丝覆盖层
	var rain_mat := _make_water_material("res://shaders/rain.gdshader")
	mats["rain"] = rain_mat
	rain_rect = ColorRect.new()
	rain_rect.name = "Rain"
	rain_rect.position = Vector2.ZERO
	rain_rect.size = Vector2(RiverModel.W, RiverModel.H)
	rain_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rain_rect.material = rain_mat
	rain_rect.visible = false
	add_child(rain_rect)

	# 后处理（P2-1）：暗角 + 左上暖主光 / 右下冷调的轻量调色（全屏 1 dc）
	var post_mat := _make_water_material("res://shaders/post.gdshader")
	mats["post"] = post_mat
	post_rect = ColorRect.new()
	post_rect.name = "Post"
	post_rect.position = Vector2.ZERO
	post_rect.size = Vector2(RiverModel.W, RiverModel.H)
	post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_rect.material = post_mat
	add_child(post_rect)

	edit_overlay = CreekEditOverlay.new()
	edit_overlay.name = "EditOverlay"
	add_child(edit_overlay)
	edit_overlay.setup(model)


func _build_sims() -> void:
	wave_sim = WaveSim.new()
	wave_sim.setup(model, wave_res_index)
	shallow_sim = ShallowSim.new()
	shallow_sim.setup(model, shallow_res_index)
	_bind_sim_textures()


func _bind_sim_textures() -> void:
	mats["m7"].set_shader_parameter("u_height", wave_sim.tex)
	mats["m7"].set_shader_parameter("u_grid_size", Vector2(float(wave_sim.gw), float(wave_sim.gh)))
	mats["m8"].set_shader_parameter("u_sw", shallow_sim.tex)
	mats["m8"].set_shader_parameter("u_grid_size", Vector2(float(shallow_sim.gw), float(shallow_sim.gh)))


func _build_hud() -> void:
	hud = CreekHud.new()
	hud.name = "HUD"
	add_child(hud)
	hud.setup(self)
	hud.mode_requested.connect(_on_hud_mode)
	hud.toggle_requested.connect(_on_hud_toggle)
	hud.slider_changed.connect(_on_hud_slider)
	hud.action_requested.connect(_on_hud_action)


# ------------------------------------------------------------------ HUD 回调

func _on_hud_mode(idx: int) -> void:
	set_mode(idx)


func _on_hud_toggle(key: String, on: bool) -> void:
	set_toggle(key, on)


func _on_hud_slider(key: String, value: float) -> void:
	set_param(key, value)


func _on_hud_action(action: String) -> void:
	match action:
		"pause":
			toggle_pause()
		"tour":
			toggle_auto_tour()
		"gate":
			toggle_gate()
		"selection":
			toggle_selection()
		"edit":
			toggle_edit()
		"reset":
			reset_all(false)
		"cycle_res":
			cycle_sim_res()


# ------------------------------------------------------------------ 状态 / 参数

func set_mode(i: int, announce: bool = true) -> void:
	mode = wrapi(i, 0, ModeInfo.COUNT)
	_tour_t = 0.0
	_apply_mode_visibility()
	if announce:
		hud.show_toast("%d · %s" % [mode + 1, ModeInfo.mode_title(mode)])


func _apply_mode_visibility() -> void:
	for i in 8:
		water_nodes[i].visible = (i == mode)


func set_toggle(key: String, on: bool) -> void:
	if not toggles.has(key):
		return
	toggles[key] = bool(on)
	_push_params()


func toggle_layer(key: String) -> void:
	set_toggle(key, not bool(toggles.get(key, false)))


func set_param(key: String, value: float) -> void:
	if not PARAM_RANGES.has(key):
		return
	var r: Array = PARAM_RANGES[key]
	var v := clampf(float(value), float(r[0]), float(r[1]))
	if key == "flow_dir":
		v = fposmod(v, 360.0)
	params[key] = v
	_push_params()


func reset_params() -> void:
	params = DEFAULT_PARAMS.duplicate(true)
	_push_params()


func set_gate(closed: bool) -> void:
	gate_closed = closed
	shallow_sim.set_gate(closed)
	art.gate_closed = closed
	art.queue_redraw()


func toggle_gate() -> void:
	set_gate(not gate_closed)
	hud.show_toast("闸门：%s" % ("关闭（上游涨水）" if gate_closed else "开启"))


func toggle_pause() -> void:
	time_paused = not time_paused


func toggle_auto_tour() -> void:
	auto_tour = not auto_tour
	_tour_t = 0.0
	if auto_tour:
		hud.show_toast("自动巡演：每 %.1f s 切换做法" % auto_tour_interval)


func toggle_selection() -> void:
	show_selection = not show_selection


func toggle_edit() -> void:
	edit_mode = not edit_mode
	edit_overlay.set_active(edit_mode)
	_drag = {}
	if not edit_mode and _rebuild_dirty:
		_apply_rebuild_now()


func toggle_ui() -> void:
	ui_visible = not ui_visible


func rain_intensity() -> float:
	return float(params["rain"]) if bool(toggles["rain"]) else 0.0


func cycle_sim_res() -> void:
	if mode == 7:
		shallow_res_index = (shallow_res_index + 1) % ShallowSim.RES_LIST.size()
		shallow_sim.setup(model, shallow_res_index)
	else:
		wave_res_index = (wave_res_index + 1) % WaveSim.RES_LIST.size()
		wave_sim.setup(model, wave_res_index)
	_bind_sim_textures()


func set_sim_res(index: int) -> void:
	wave_res_index = clampi(index, 0, WaveSim.RES_LIST.size() - 1)
	shallow_res_index = clampi(index, 0, ShallowSim.RES_LIST.size() - 1)
	wave_sim.setup(model, wave_res_index)
	shallow_sim.setup(model, shallow_res_index)
	_bind_sim_textures()


func reset_all(initial: bool = false) -> void:
	params = DEFAULT_PARAMS.duplicate(true)
	toggles = DEFAULT_TOGGLES.duplicate(true)
	time_paused = false
	auto_tour = false
	_build_flags_reset()
	show_selection = false
	edit_mode = false
	edit_overlay.set_active(false)
	ui_visible = true
	gate_closed = false
	art.gate_closed = false
	wave_res_index = 1
	shallow_res_index = 1
	wave_sim.setup(model, wave_res_index)
	shallow_sim.setup(model, shallow_res_index)
	shallow_sim.set_gate(false)
	_bind_sim_textures()
	model.reset_river()
	ripple.clear()
	ripple.set_water_points(model.water_points())
	ribbon_node.mesh = model.build_ribbon_mesh(8)
	mats["m4"].set_shader_parameter("u_v_step", 8.0 * (model.center_len / 64.0) / float(RiverModel.SAMPLE_N))
	art.queue_redraw()
	edit_overlay.queue_redraw()
	sim_time = 0.0
	mode = 0
	_tour_t = 0.0
	_apply_mode_visibility()
	hud.set_expanded(false)
	if not initial:
		hud.set_compact(false)
	_push_params()
	_push_time_uniforms()
	river_revision += 1
	if not initial:
		hud.show_toast("已重置默认")


func _build_flags_reset() -> void:
	_drag = {}
	_rebuild_dirty = false


func _push_params() -> void:
	var scale_v: float = params["scale"]
	var speed_v: float = params["wave_speed"]
	var strength_v: float = params["strength"]
	var opacity_v: float = params["opacity"]
	var dir_v: float = params["flow_dir"]
	for k in ["m1", "m2", "m3", "m4", "m5", "m6", "m7", "m8"]:
		var m: ShaderMaterial = mats[k]
		m.set_shader_parameter("u_scale", scale_v)
		m.set_shader_parameter("u_speed", speed_v)
		m.set_shader_parameter("u_strength", strength_v)
		m.set_shader_parameter("u_opacity", opacity_v)
	mats["m2"].set_shader_parameter("u_dir_deg", dir_v)
	mats["m3"].set_shader_parameter("u_dir_deg", dir_v)
	mats["m4"].set_shader_parameter("u_grid", 1.0 if bool(toggles["grid"]) else 0.0)
	mats["m4"].set_shader_parameter("u_v_step", 8.0 * (model.center_len / 64.0) / float(RiverModel.SAMPLE_N))
	var flow_show := 0.0
	if bool(toggles.get("flow_heat", false)):
		flow_show = 2.0
	elif bool(toggles["flow_arrows"]):
		flow_show = 1.0
	mats["m5"].set_shader_parameter("u_show_flow", flow_show)
	mats["m6"].set_shader_parameter("u_refr", 1.0 if bool(toggles["refraction"]) else 0.0)
	mats["m6"].set_shader_parameter("u_depth_tint", 1.0)
	mats["m6"].set_shader_parameter("u_refl", 1.0 if bool(toggles["reflection"]) else 0.0)
	mats["m6"].set_shader_parameter("u_caustics", 1.0 if bool(toggles["caustics"]) else 0.0)
	mats["m6"].set_shader_parameter("u_sparkle", 1.0 if bool(toggles["sparkle"]) else 0.0)
	mats["m7"].set_shader_parameter("u_refr", 1.0 if bool(toggles["refraction"]) else 0.0)
	mats["m7"].set_shader_parameter("u_depth_tint", 1.0)
	mats["m7"].set_shader_parameter("u_refl", 1.0 if bool(toggles["reflection"]) else 0.0)
	mats["m7"].set_shader_parameter("u_sparkle", 1.0 if bool(toggles["sparkle"]) else 0.0)
	mats["m8"].set_shader_parameter("u_show_flow", 1.0 if bool(toggles["flow_arrows"]) else 0.0)


func _push_time_uniforms() -> void:
	for k in ["m1", "m2", "m3", "m4", "m5", "m6", "m7", "m8"]:
		var m: ShaderMaterial = mats[k]
		m.set_shader_parameter("u_time", sim_time)
	var rmat: ShaderMaterial = mats["rain"]
	rmat.set_shader_parameter("u_time", sim_time)
	rmat.set_shader_parameter("u_rain", rain_intensity())
	rain_rect.visible = rain_intensity() > 0.005


# ------------------------------------------------------------------ 输入

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = event.keycode
		if kc >= KEY_1 and kc <= KEY_8:
			set_mode(kc - KEY_1)
			return
		match kc:
			KEY_SPACE:
				toggle_pause()
			KEY_T:
				toggle_auto_tour()
			KEY_G:
				toggle_gate()
			KEY_V:
				toggle_selection()
			KEY_E:
				toggle_edit()
			KEY_Q:
				set_toggle("rain", not bool(toggles["rain"]))
			KEY_R:
				reset_all(false)
			KEY_H:
				toggle_ui()
			KEY_TAB:
				hud.toggle_expand()
			KEY_ESCAPE:
				if show_selection:
					show_selection = false
				elif edit_mode:
					toggle_edit()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = event.position
		if event.pressed:
			if edit_mode and not show_selection:
				var hit: Dictionary = edit_overlay.hit(pos)
				if not hit.is_empty():
					_drag = hit
					edit_overlay.selected_point = int(hit.get("index", -1)) if hit.get("kind", "") == "point" else -1
					edit_overlay.dragging_width = hit.get("kind", "") == "width"
					edit_overlay.queue_redraw()
					return
			if not show_selection:
				click_at(pos)
		else:
			if not _drag.is_empty():
				_drag = {}
				edit_overlay.selected_point = -1
				edit_overlay.dragging_width = false
				edit_overlay.queue_redraw()
				if _rebuild_dirty:
					_apply_rebuild_now()
		return
	if event is InputEventMouseMotion and not _drag.is_empty():
		_drag_to(event.position)


func click_at(pos: Vector2) -> bool:
	click_count += 1
	if not model.is_water(pos):
		return false
	water_click_count += 1
	ripple.spawn(pos, 66.0, 1.4, 0.85)
	if mode == 6:
		wave_sim.inject(pos, 52.0, 1.0)
	return true


func _drag_to(pos: Vector2) -> void:
	var kind: String = str(_drag.get("kind", ""))
	if kind == "point":
		var i: int = int(_drag["index"])
		var p := pos
		if i == 0:
			p.x = 0.0
		elif i == model.points.size() - 1:
			p.x = RiverModel.W
		else:
			p.x = clampf(p.x, model.points[i - 1].x + 110.0, model.points[i + 1].x - 110.0)
		p.y = clampf(p.y, 96.0, 624.0)
		model.points[i] = p
		model.sample_curve()
		edit_overlay.queue_redraw()
		_rebuild_dirty = true
	elif kind == "width":
		var ci := CreekEditOverlay.WIDTH_POINT_INDEX
		var c: Vector2 = model.points[ci]
		var d := edit_overlay.width_dir()
		var proj := absf((pos - c).dot(d))
		model.width_scale = clampf(proj / maxf(model.half_widths[ci], 1.0), 0.5, 1.6)
		model.sample_curve()
		edit_overlay.queue_redraw()
		_rebuild_dirty = true


func _apply_rebuild_now() -> void:
	_rebuild_dirty = false
	model.rebuild_all()
	ribbon_node.mesh = model.build_ribbon_mesh(8)
	mats["m4"].set_shader_parameter("u_v_step", 8.0 * (model.center_len / 64.0) / float(RiverModel.SAMPLE_N))
	wave_sim.setup(model, wave_res_index)
	shallow_sim.setup(model, shallow_res_index)
	shallow_sim.set_gate(gate_closed)
	_bind_sim_textures()
	ripple.set_water_points(model.water_points())
	art.queue_redraw()
	edit_overlay.queue_redraw()
	river_revision += 1


func set_river_point(i: int, pos: Vector2) -> void:
	var idx := clampi(i, 0, model.points.size() - 1)
	var p := pos
	if idx == 0:
		p.x = 0.0
	elif idx == model.points.size() - 1:
		p.x = RiverModel.W
	else:
		p.x = clampf(p.x, model.points[idx - 1].x + 110.0, model.points[idx + 1].x - 110.0)
	p.y = clampf(p.y, 96.0, 624.0)
	model.points[idx] = p
	model.sample_curve()
	_apply_rebuild_now()


func set_width_scale(v: float) -> void:
	model.width_scale = clampf(v, 0.5, 1.6)
	model.sample_curve()
	_apply_rebuild_now()


func reset_river() -> void:
	model.reset_river()
	_apply_rebuild_now()


func _nearest_water(pos: Vector2) -> Vector2:
	var pts := model.water_points()
	if pts.is_empty():
		return pos
	var best := pts[0]
	var bd := 1e9
	for p in pts:
		var d := p.distance_squared_to(pos)
		if d >= bd:
			continue
		var blocked := false
		for rock in model.rocks:
			var rp: Vector2 = rock["pos"]
			if p.distance_to(rp) < float(rock["r"]) + 22.0:
				blocked = true
				break
		if blocked:
			continue
		bd = d
		best = p
	return best


# ------------------------------------------------------------------ 每帧

func _process(delta: float) -> void:
	frame_count += 1
	if not time_paused:
		sim_time += delta
		if mode == 6:
			wave_sim.advance(delta, float(params["wave_speed"]))
			if rain_intensity() > 0.01:
				wave_sim.rain(delta, rain_intensity())
		elif mode == 7:
			shallow_sim.advance(delta)
		if rain_intensity() > 0.01:
			ripple.rain(delta, rain_intensity())
		ripple.step(delta)
		if auto_tour:
			_tour_t += delta
			if _tour_t >= auto_tour_interval:
				set_mode(mode + 1)
	if _rebuild_dirty and _drag.is_empty():
		_apply_rebuild_now()
	_push_time_uniforms()
	_tick_autoplay(delta)
	_stats_accum += delta
	if _stats_accum >= 0.25:
		_stats_accum = 0.0
		fps_value = Engine.get_frames_per_second()
		dc_value = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	hud.set_stats(fps_value, dc_value, sim_time, time_paused)
	hud.set_levels(shallow_sim.up_eta * 100.0, shallow_sim.down_eta * 100.0, gate_closed, mode == 7)


# ------------------------------------------------------------------ 自动演示（--autoplay，14.5 s）

func _start_autoplay() -> void:
	_autoplay = true
	_autoplay_t = 0.0
	_autoplay_stage = -1
	_ap_done = {}
	reset_all(true)
	show_selection = false
	hud.set_expanded(false)
	hud.set_compact(true)
	set_mode(0, false)
	print("CREEK_WATER_AUTOPLAY_START")


func _ap_flag(tag: String) -> bool:
	if _ap_done.has(tag):
		return false
	_ap_done[tag] = true
	return true


func _autoplay_enter(stage: int) -> void:
	match stage:
		0:
			set_mode(0, false)
		1:
			set_mode(1, false)
		2:
			set_mode(2, false)
		3:
			set_mode(3, false)
			set_toggle("grid", true)
		4:
			set_toggle("grid", false)
			set_mode(4, false)
			set_toggle("flow_arrows", true)
		5:
			set_toggle("flow_arrows", false)
			set_mode(5, false)
		6:
			set_toggle("rain", false)
			set_mode(6, false)
		7:
			set_mode(7, false)
			set_gate(false)
		8:
			set_mode(5, false)
			show_selection = true
			set_toggle("rain", false)
		9:
			show_selection = false
			set_toggle("grid", true)
			set_mode(3, false)
			edit_mode = true
			edit_overlay.set_active(true)


func _tick_autoplay(delta: float) -> void:
	if not _autoplay:
		return
	_autoplay_t += delta
	var t := _autoplay_t
	var stage := 0
	if t < 1.35:
		stage = 0
	elif t < 2.7:
		stage = 1
	elif t < 4.05:
		stage = 2
	elif t < 5.4:
		stage = 3
	elif t < 6.75:
		stage = 4
	elif t < 8.1:
		stage = 5
	elif t < 9.6:
		stage = 6
	elif t < 11.8:
		stage = 7
	elif t < 13.0:
		stage = 8
	else:
		stage = 9
	if stage != _autoplay_stage:
		_autoplay_stage = stage
		_autoplay_enter(stage)
	match stage:
		5:
			if t > 7.35 and _ap_flag("rain_on"):
				set_toggle("rain", true)
		6:
			if t > 8.25 and _ap_flag("c1"):
				click_at(_nearest_water(Vector2(470, 372)))
			if t > 8.55 and _ap_flag("c2"):
				click_at(_nearest_water(Vector2(590, 418)))
		7:
			if t > 9.72 and _ap_flag("gate_close"):
				set_gate(true)
		9:
			if t > 13.35 and _ap_flag("move_pt"):
				set_river_point(3, Vector2(640, 396))
			if t > 13.6 and _ap_flag("width"):
				set_width_scale(1.22)
	if t >= AUTOPLAY_END:
		_autoplay = false
		print("CREEK_WATER_AUTOPLAY_DONE frames=", frame_count, " elapsed=%.2f" % sim_time)
		get_tree().quit()


# ------------------------------------------------------------------ 状态导出（smoke / 工具）

func get_mode_material(i: int) -> ShaderMaterial:
	return mats["m%d" % (clampi(i, 0, 7) + 1)]


func get_state() -> Dictionary:
	var vis: Array[bool] = []
	for n in water_nodes:
		vis.append(n.visible)
	return {
		"mode": mode,
		"mode_id": str(ModeInfo.LIST[mode]["id"]),
		"mode_name": str(ModeInfo.LIST[mode]["title"]),
		"toggles": toggles.duplicate(true),
		"params": params.duplicate(true),
		"time_paused": time_paused,
		"sim_time": sim_time,
		"gate_closed": gate_closed,
		"auto_tour": auto_tour,
		"show_selection": show_selection,
		"edit_mode": edit_mode,
		"ui_visible": ui_visible,
		"wave_res": wave_res_index,
		"shallow_res": shallow_res_index,
		"river_revision": river_revision,
		"click_count": click_count,
		"water_click_count": water_click_count,
		"ripple_active": ripple.active_count(),
		"ripple_spawned": ripple.total_spawned,
		"wave_max": wave_sim.max_abs(),
		"wave_steps": wave_sim.steps_done,
		"wave_injections": wave_sim.total_injections,
		"wave_grid": Vector2i(wave_sim.gw, wave_sim.gh),
		"up_eta": shallow_sim.up_eta,
		"down_eta": shallow_sim.down_eta,
		"max_up_eta": shallow_sim.max_up_eta,
		"min_down_eta": shallow_sim.min_down_eta,
		"shallow_steps": shallow_sim.steps_done,
		"shallow_grid": Vector2i(shallow_sim.gw, shallow_sim.gh),
		"outlet_flux": shallow_sim.outlet_flux(),
		"mean_speed": shallow_sim.mean_speed,
		"visibility": vis,
		"hud": hud.get_state(),
		"stats": {"fps": fps_value, "dc": dc_value},
		"frames": frame_count,
		"model": {
			"points": model.points.size(),
			"center_len": model.center_len,
			"ribbon_vertices": model.ribbon_vertex_count,
			"width_scale": model.width_scale,
			"gate_x": model.gate_x,
		},
	}
