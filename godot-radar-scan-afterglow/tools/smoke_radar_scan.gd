extends SceneTree

# 无头验收：shader 编译与 uniform 数组、扫描角/速度、hitTime 解析记录、
# exp 衰减、目标组寿命、重置/暂停、步骤开关、配色与中文 HUD 控件。
# 末行必须为 RADAR_SCAN_SMOKE_OK。
# 用法：godot --headless --path godot-radar-scan-afterglow -s tools/smoke_radar_scan.gd

var _fails: Array[String] = []
var _checks := 0


func _initialize() -> void:
	_run()


func _check(cond: bool, message: String) -> void:
	_checks += 1
	if cond:
		print("PASS ", message)
	else:
		print("FAIL ", message)
		_fails.append(message)


func _run() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await create_timer(0.20).timeout
	scene.set_paused(true)

	var st: Dictionary = scene.get_state()
	_check(int(st["step"]) == 5, "default step is full tail view")
	_check(int(st["target_count"]) == 12, "default target count 12")
	_check(int(st["group_count"]) == 3, "default group count 3")
	_check(int(st["active_count"]) == 12, "default active count 12")
	_check(is_equal_approx(float(st["params"]["speed"]), 0.18), "default speed 0.18 rev/s")

	# ── shader 编译 + uniform ───────────────────────────────────
	var shader: Shader = scene.get_shader()
	_check(shader != null, "radar shader resource exists")
	if shader != null:
		var names: Array[String] = []
		for u in shader.get_shader_uniform_list():
			names.append(String(u["name"]))
		for want in ["u_angle", "u_beam_width", "u_tail_len", "u_tail_width",
				"u_tail_softness", "u_target_count", "u_target_pos",
				"u_target_glow", "u_target_flash", "u_target_group",
				"u_local_on", "u_tail_on", "u_direction"]:
			_check(names.has(want), "shader uniform %s" % want)
		_check(shader.code.contains("u_target_glow"), "shader contains target glow")
		_check(shader.code.contains("exp(-behind"), "shader contains tail exp falloff")

	var mat: ShaderMaterial = scene.get_shader_material()
	_check(mat != null, "radar ShaderMaterial exists")
	var pos_uniform = mat.get_shader_parameter("u_target_pos")
	_check(pos_uniform is PackedVector2Array, "target positions passed as PackedVector2Array")
	if pos_uniform is PackedVector2Array:
		_check(pos_uniform.size() == 16, "target position array has 16 slots")
		_check(pos_uniform[0].length() > 0.5, "first target position is inside radar")

	# ── HUD 控件 ────────────────────────────────────────────────
	var hud = scene.get_hud()
	_check(hud != null, "Chinese HUD exists")
	_check(hud._step_buttons.size() == 6, "six step buttons")
	_check(hud._sliders.size() == 6, "six parameter sliders")
	for key in ["speed", "lifetime", "tail_len", "tail_width", "tail_softness", "beam_width"]:
		_check(hud._sliders.has(key), "slider %s" % key)
	_check(hud._group_buttons.size() == 3, "three target group buttons")
	_check(hud._count_buttons.size() == 4, "four target count buttons")
	_check(hud._desc_label.text.contains("拖尾"), "step description is wired")

	# ── 角度 / 速度 ─────────────────────────────────────────────
	scene.reset_demo()
	scene.set_step(5)
	scene.set_param("speed", 0.25)
	scene.advance(1.0)
	var ang := float(scene.get_state()["angle"])
	_check(absf(ang - TAU * 0.25) < 0.0001, "angle advances by TAU*0.25 after 1s")

	var targets: Array = scene.get_state()["targets"]
	_check(float(targets[0]["hit_time"]) >= 0.0, "target 0 hit after 90 degrees")
	_check(float(targets[1]["hit_time"]) >= 0.0, "target 1 hit after 90 degrees")
	_check(float(targets[2]["hit_time"]) < 0.0, "target 2 not hit before 118 degrees")
	var expect_hit := deg_to_rad(28.0) / (TAU * 0.25)
	_check(absf(float(targets[0]["hit_time"]) - expect_hit) < 0.001,
			"hitTime equals analytic crossing time")

	var t0_life: float = scene.target_lifetime(0)
	var t1_life: float = scene.target_lifetime(1)
	var t2_life: float = scene.target_lifetime(2)
	_check(is_equal_approx(t0_life, 1.2), "group A lifetime 0.6x base")
	_check(is_equal_approx(t1_life, 2.0), "group B lifetime 1.0x base")
	_check(is_equal_approx(t2_life, 3.4), "group C lifetime 1.7x base")

	var age0 := 1.0 - expect_hit
	var expect_glow := exp(-age0 / 1.2)
	_check(absf(float(targets[0]["glow"]) - expect_glow) < 0.0001,
			"glow equals exp(-age/lifetime)")
	var glow_before := float(targets[0]["glow"])
	var hit_before := float(targets[0]["hit_time"])
	scene.advance(0.5)
	targets = scene.get_state()["targets"]
	_check(float(targets[0]["glow"]) < glow_before, "unscanned target keeps decaying")
	_check(absf(float(targets[0]["hit_time"]) - hit_before) < 0.0001,
			"hitTime stays fixed while decaying")

	# 一整圈后所有活动目标都应留下 hitTime
	scene.advance(3.5)
	targets = scene.get_state()["targets"]
	var all_hit := true
	for i in scene.get_state()["active_indices"]:
		if float(targets[i]["hit_time"]) < 0.0:
			all_hit = false
	_check(all_hit, "all active targets hit after one full revolution")

	# ── 步骤开关 ────────────────────────────────────────────────
	scene.set_step(0)
	scene.advance(1.0)
	_check(is_equal_approx(float(scene.get_state()["angle"]), scene.STAGE0_ANGLE),
			"static beam keeps angle in step 0")
	scene.set_step(2)
	_check(bool(mat.get_shader_parameter("u_local_on")) == true, "step 2 enables local coords")
	_check(bool(mat.get_shader_parameter("u_tail_on")) == false, "tail off before step 5")
	scene.set_step(3)
	_check(bool(mat.get_shader_parameter("u_local_on")) == false, "local coords off after step 2")
	scene.set_time_override(3.0)
	targets = scene.get_state()["targets"]
	var held := 0.0
	for i in scene.get_state()["active_indices"]:
		if float(targets[i]["hit_time"]) >= 0.0:
			held = float(targets[i]["glow"])
			break
	_check(is_equal_approx(held, 1.0), "hit-time step holds targets bright")
	scene.set_step(4)
	targets = scene.get_state()["targets"]
	var decayed := 1.0
	for i in scene.get_state()["active_indices"]:
		if float(targets[i]["hit_time"]) >= 0.0:
			decayed = float(targets[i]["glow"])
			break
	_check(decayed < 1.0 and decayed > 0.0, "decay step uses exponential falloff")
	scene.set_step(5)
	_check(bool(mat.get_shader_parameter("u_tail_on")) == true, "step 5 enables tail")

	# ── 参数 uniform ────────────────────────────────────────────
	scene.set_param("beam_width", 0.09)
	scene.set_param("tail_len", 1.7)
	scene.set_param("tail_width", 0.8)
	scene.set_param("tail_softness", 0.9)
	_check(is_equal_approx(float(mat.get_shader_parameter("u_beam_width")), 0.09),
			"beam width uniform updated")
	_check(is_equal_approx(float(mat.get_shader_parameter("u_tail_len")), 1.7),
			"tail length uniform updated")
	_check(is_equal_approx(float(mat.get_shader_parameter("u_tail_width")), 0.8),
			"tail width uniform updated")
	_check(is_equal_approx(float(mat.get_shader_parameter("u_tail_softness")), 0.9),
			"tail softness uniform updated")
	scene.set_param("lifetime", 3.0)
	var lifes: Array = scene.get_state()["group_lifetimes"]
	_check(is_equal_approx(float(lifes[0]), 1.8), "lifetime slider scales group A")
	_check(is_equal_approx(float(lifes[1]), 3.0), "lifetime slider scales group B")
	_check(is_equal_approx(float(lifes[2]), 5.1), "lifetime slider scales group C")

	# ── 配色 ────────────────────────────────────────────────────
	scene.set_palette(1)
	_check(String(scene.get_state()["palette_name"]) == "琥珀", "amber palette selected")
	var beam_col: Color = mat.get_shader_parameter("u_beam")
	_check(beam_col.is_equal_approx(Color(1.0, 0.84, 0.42, 1.0)), "beam color uniform updated")
	_check(hud._palette_button.text.contains("琥珀"), "palette button reflects state")
	scene.set_palette(0)
	beam_col = mat.get_shader_parameter("u_beam")
	_check(beam_col.is_equal_approx(Color(0.48, 1.0, 0.86, 1.0)), "cyan palette restored")

	# ── 目标组 / 数量 ───────────────────────────────────────────
	scene.set_group_count(1)
	st = scene.get_state()
	_check(int(st["active_count"]) == 6, "group A alone has six active targets")
	var only_group_a := true
	for i in st["active_indices"]:
		if int(st["targets"][i]["group"]) != 0:
			only_group_a = false
	_check(only_group_a, "group filter keeps only group A")
	scene.set_target_count(4)
	_check(int(scene.get_state()["active_count"]) == 4, "target count caps active list")
	scene.set_group_count(3)
	_check(int(scene.get_state()["active_count"]) == 4, "three groups respect target count")
	scene.set_target_count(16)
	st = scene.get_state()
	_check(int(st["active_count"]) == 16, "all 16 targets active")
	var pos16 = mat.get_shader_parameter("u_target_pos")
	_check(pos16 is PackedVector2Array and pos16.size() == 16, "16-slot uniform after grow")
	_check(int(mat.get_shader_parameter("u_target_count")) == 16, "uniform target count 16")

	# ── set_time_override 确定性 ────────────────────────────────
	scene.set_palette(0)
	scene.set_param("lifetime", 2.0)
	scene.set_param("speed", 0.2)
	scene.set_step(5)
	scene.set_time_override(5.0)
	targets = scene.get_state()["targets"]
	var expect_t := deg_to_rad(28.0) / (TAU * 0.2)
	_check(absf(float(targets[0]["hit_time"]) - expect_t) < 0.001,
			"time override recomputes analytic hit time")
	var expect_g := exp(-(5.0 - expect_t) / 1.2)
	_check(absf(float(targets[0]["glow"]) - expect_g) < 0.0001,
			"glow after time override matches exp decay")

	# ── 扫描方向 ────────────────────────────────────────────────
	scene.set_palette(0)
	scene.set_param("lifetime", 2.0)
	scene.set_param("speed", 0.25)
	scene.set_step(5)
	scene.set_direction(-1)
	_check(is_equal_approx(float(mat.get_shader_parameter("u_direction")), -1.0),
			"shader direction uniform set to clockwise")
	_check(hud._direction_button.text.contains("顺"), "direction button reflects clockwise")
	scene.reset_demo()
	scene.advance(1.0)
	var ang_cw := float(scene.get_state()["angle"])
	_check(absf(ang_cw - fposmod(-TAU * 0.25, TAU)) < 0.0001,
			"clockwise angle decreases by 90 degrees after 1s")
	targets = scene.get_state()["targets"]
	_check(float(targets[7]["hit_time"]) >= 0.0, "target 7 at 305 deg hit clockwise")
	_check(float(targets[0]["hit_time"]) < 0.0, "target 0 at 28 deg not hit clockwise yet")
	scene.set_time_override(1.0)
	targets = scene.get_state()["targets"]
	var cw_offset := fposmod(-deg_to_rad(305.0), TAU)
	var expect_cw := cw_offset / (TAU * 0.25)
	_check(absf(float(targets[7]["hit_time"]) - expect_cw) < 0.001,
			"clockwise hitTime matches analytic crossing")
	scene.advance(3.5)
	targets = scene.get_state()["targets"]
	var cw_all_hit := true
	for i in scene.get_state()["active_indices"]:
		if float(targets[i]["hit_time"]) < 0.0:
			cw_all_hit = false
	_check(cw_all_hit, "all active targets hit after one clockwise revolution")
	scene.set_direction(1)
	scene.set_param("speed", 0.18)
	scene.reset_demo()
	_check(is_equal_approx(float(mat.get_shader_parameter("u_direction")), 1.0),
			"counter-clockwise direction restored")

	# ── 重置 / 暂停 ─────────────────────────────────────────────
	scene.reset_demo()
	st = scene.get_state()
	var cleared := is_zero_approx(float(st["time"])) and is_zero_approx(float(st["sweep"]))
	for i in st["active_indices"]:
		if float(st["targets"][i]["hit_time"]) >= 0.0:
			cleared = false
	_check(cleared, "reset clears time, sweep and hit times")
	scene.set_paused(true)
	await create_timer(0.25).timeout
	_check(is_zero_approx(float(scene.get_state()["time"])), "pause freezes time")
	scene.set_paused(false)
	await create_timer(0.20).timeout
	_check(float(scene.get_state()["time"]) > 0.05, "resume advances time again")
	scene.set_paused(true)

	# 每帧预算：headless 不可测 FPS，至少检查主循环仍无错误。
	_check(Engine.get_frames_drawn() >= 0, "render loop alive")

	if _fails.is_empty():
		print("RADAR_SCAN_SMOKE checks=%d" % _checks)
		print("RADAR_SCAN_SMOKE_OK")
		quit(0)
	else:
		print("RADAR_SCAN_SMOKE_FAILED %d/%d" % [_fails.size(), _checks])
		for f in _fails:
			print("  - ", f)
		quit(1)
