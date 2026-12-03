extends SceneTree

# 无头验收：项目/视口/着色器编译、28 个参数范围与接线、三层 RT、随机扰动、质量档、
# 交互遮罩衰减、旋涡生命周期、回弹参考模型、车辆打包、暂停/重置、相机/视图、HUD。
# 末行必须为 GROUND_FOG_SMOKE_OK。
# 用法：godot --headless --path godot-interactive-ground-fog -s tools/smoke_ground_fog.gd

const FogSimScript = preload("res://scripts/fog_sim.gd")

var _fails: Array[String] = []
var _checks := 0
var _scene


func _initialize() -> void:
	_run()


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails.append(msg)
		printerr("FAIL: ", msg)


func _near(a: float, b: float, eps := 0.001) -> bool:
	return absf(a - b) <= eps


func _run() -> void:
	# 渲染器/窗口设置。
	_check(ProjectSettings.get_setting("rendering/renderer/rendering_method") == "gl_compatibility",
			"renderer should be gl_compatibility")
	_check(int(ProjectSettings.get_setting("display/window/size/viewport_width")) == 1280,
			"viewport width should be 1280")
	_check(int(ProjectSettings.get_setting("display/window/size/viewport_height")) == 720,
			"viewport height should be 720")

	_scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(_scene)
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	await process_frame

	var hud = _scene.get_hud()
	var fog_sim = _scene.get_fog_sim()
	var player = _scene.get_player()
	var camera_rig = _scene.get_camera_rig()
	_check(hud != null, "hud missing")
	_check(fog_sim != null, "fog sim missing")
	_check(player != null, "player missing")
	_check(camera_rig != null, "camera rig missing")
	_check(_scene.world_viewport.size == Vector2i(1280, 720), "world viewport should be 1280x720")
	_check(_scene.fog_viewport.size == Vector2i(640, 360), "fog RT should be 640x360 at medium")
	_check(_scene.fog_viewport.use_hdr_2d, "fog RT must use HDR 2D for precise alpha (T)")
	_check(fog_sim._sim_a.use_hdr_2d and fog_sim._sim_b.use_hdr_2d,
			"sim ping-pong RTs must use HDR 2D for the wake-memory alpha")
	_check(fog_sim._layer_a.use_hdr_2d and fog_sim._layer_b.use_hdr_2d,
			"layer ping-pong RTs must use HDR 2D for mid/top densities")
	_check(fog_sim.get_layer_texture() != null, "layer texture missing")
	_check(_scene.composite_material != null, "composite material missing")
	_check(_scene.fog_material != null, "fog volume material missing")
	_check(_scene.composite_material.get_shader_parameter("u_fog_rt") != null,
			"composite must sample the fog RT")
	# T-20261203-005（M）：4 高杆灯 + 火盆 + 车头灯。
	_check(int(_scene.fog_material.get_shader_parameter("u_lamp_count")) == 6,
			"fog lights should be 4 static + brazier + truck headlight")

	# 着色器编译 + 代码检查（headless dummy renderer 仍会编译）。
	var shader_paths := _find_shaders("res://shaders")
	_check(shader_paths.size() >= 6, "expected at least 6 shaders, got %d" % shader_paths.size())
	for path in shader_paths:
		var shader := load(path) as Shader
		_check(shader != null, "cannot load shader " + path)
		if shader != null:
			var uniforms := shader.get_shader_uniform_list()
			_check(uniforms.size() > 0, "shader has no uniforms " + path)
			_check(not shader.code.contains("hint_depth_texture"),
					"shader must not depend on screen depth: " + path)
			_check(not shader.code.contains("hint_screen_texture"),
					"shader must not depend on screen texture: " + path)
	var sim_shader := load("res://shaders/fog_sim.gdshader") as Shader
	# T-20261203-002：大尺度覆盖 mask（brief P0-2）。
	_check(sim_shader.code.contains("coverage_mask"), "sim shader missing coverage_mask")
	# T-20261203-007（M 续跑）：覆盖 mask 两 octave + 0.64–2.10（T-map 浓雾 10%+）。
	_check(sim_shader.code.contains("mix(0.22, 2.10"), "coverage mask should map 0.22–2.10 (M soft)")
	_check(load("res://shaders/ground_fog_composite.gdshader").code.contains("* 1.32 + 0.5"),
			"composite grade should use the M 1.32x levels + shoulder")
	_check(sim_shader.code.contains("u_movers"), "sim shader missing u_movers")
	_check(sim_shader.code.contains("u_vortices"), "sim shader missing u_vortices")
	_check(sim_shader.code.contains("baseline_density"), "sim shader missing baseline field")
	_check(sim_shader.code.contains("u_relax"), "sim shader missing recovery uniform")
	# T-20261202-001 物理交互核心项。
	for token in ["u_momentum", "u_turbulence", "u_diffuse", "u_wake_floor", "u_pile"]:
		_check(sim_shader.code.contains(token), "sim shader missing physics uniform " + token)
	_check(sim_shader.code.contains("dip"), "sim shader missing dipole momentum source")
	_check(not sim_shader.code.contains("keep = 1.0 - 0.72 * clear_n")
			or sim_shader.code.contains("min(density, base * keep)"),
			"solid exclusion should cap density, not write a clearing target")
	# T-20261202-002 速度驱散 / 压缩带 / 分层。
	for token in ["u_disperse", "u_compress", "pressure", "compression"]:
		_check(sim_shader.code.contains(token), "sim shader missing dispersion token " + token)
	# T-20261202-003 随机扰动。
	for token in ["u_perturb", "u_perturb_scale", "u_perturb_freq", "u_gust",
			"u_perturb_time", "u_perturb_seed", "perturb_force", "wake_flutter",
			"wake_curl", "hash11"]:
		_check(sim_shader.code.contains(token), "sim shader missing perturb token " + token)
	var layer_shader := load("res://shaders/fog_layer_sim.gdshader") as Shader
	_check(layer_shader != null, "cannot load layer sim shader")
	_check(layer_shader.code.contains("coverage_mask"),
			"layer shader missing coverage_mask (three layers must share it)")
	for token in ["u_prev", "u_vel_tex", "u_mid_density", "u_top_density",
			"u_mid_interact", "u_top_interact", "u_layer_noise"]:
		_check(layer_shader.code.contains(token), "layer shader missing " + token)
	for token in ["u_perturb", "u_perturb_time", "u_perturb_seed", "u_layer_perturb",
			"perturb_vel", "near_diff"]:
		_check(layer_shader.code.contains(token), "layer shader missing perturb token " + token)
	var vol_shader := load("res://shaders/fog_volume.gdshader") as Shader
	_check(vol_shader.code.contains("u_steps"), "volume shader missing step count")
	_check(vol_shader.code.contains("smoothstep"), "volume shader missing height profile")
	_check(vol_shader.code.contains("exp(-sigma"), "volume shader missing Beer-Lambert")
	_check(vol_shader.code.contains("u_extinction"), "volume shader missing u_extinction")
	_check(vol_shader.code.contains("bayer4"), "volume shader missing stable Bayer dither")
	_check(vol_shader.code.contains("u_sun_phase"), "volume shader missing u_sun_phase")
	_check(vol_shader.code.contains("near_wake"), "volume shader missing wake tint channel")
	for token in ["u_layer_tex", "u_layer_mid_h", "u_layer_top_h", "w_mid", "w_top"]:
		_check(vol_shader.code.contains(token), "volume shader missing layer token " + token)
	for token in ["u_perturb", "u_perturb_time", "u_perturb_seed", "u_perturb_scale"]:
		_check(vol_shader.code.contains(token), "volume shader missing perturb token " + token)
	var composite_shader := load("res://shaders/ground_fog_composite.gdshader") as Shader
	_check(composite_shader.code.contains("u_layer_tex"), "composite missing layer debug tex")
	for token in ["u_view_mode == 8", "u_view_mode == 9", "perturb_force_dbg",
			"u_perturb_time", "u_perturb_seed"]:
		_check(composite_shader.code.contains(token), "composite missing perturb token " + token)

	# 参数默认值与范围夹取。
	var params: Dictionary = _scene.get_params()
	for key in ["height", "density", "noise_scale", "interact_radius", "recovery", "wind",
			"extinction", "detail", "fog_color",
			"momentum", "street_gain", "strouhal", "turbulence", "refill",
			"disperse", "compress", "layer_mid_h", "layer_top_h",
			"layer_mid_density", "layer_top_density", "layer_interact", "layer_noise",
			"perturb", "perturb_scale", "perturb_freq", "gust",
			"inject_rate", "inject_life", "layer_perturb", "perturb_seed"]:
		_check(params.has(key), "missing param " + key)
	# T-20261203-002 S 档默认光学/光照（brief §7）。
	_check(_near(float(params["density"]), 0.65), "density default should be 0.65")
	_check(_near(float(params["extinction"]), 0.65), "extinction default should be 0.65")
	_check(_near(float(_scene.fog_material.get_shader_parameter("u_sun_strength")), 0.15),
			"sun strength should reach fog volume uniform")
	_check(_near(float(_scene.fog_material.get_shader_parameter("u_sun_phase")), 5.0),
			"sun phase should reach fog volume uniform")
	_scene.set_param("height", 99.0)
	_check(_near(float(_scene.get_params()["height"]), 6.0), "height should clamp to 6.0")
	_scene.set_param("height", 0.01)
	_check(_near(float(_scene.get_params()["height"]), 0.4), "height should clamp to 0.4")
	_scene.set_param("density", -3.0)
	_check(_near(float(_scene.get_params()["density"]), 0.10), "density should clamp to 0.10")
	_scene.set_param("density", 9.0)
	_check(_near(float(_scene.get_params()["density"]), 2.0), "density should clamp to 2.0")
	_scene.set_param("noise_scale", 99.0)
	_check(_near(float(_scene.get_params()["noise_scale"]), 3.5), "noise should clamp to 3.5")
	_scene.set_param("interact_radius", 0.01)
	_check(_near(float(_scene.get_params()["interact_radius"]), 0.6), "radius should clamp to 0.6")
	_scene.set_param("recovery", 99.0)
	_check(_near(float(_scene.get_params()["recovery"]), 1.5), "recovery should clamp to 1.5")
	_scene.set_param("wind", 99.0)
	_check(_near(float(_scene.get_params()["wind"]), 1.2), "wind should clamp to 1.2")
	_scene.set_param("extinction", 9.0)
	_check(_near(float(_scene.get_params()["extinction"]), 1.80), "extinction should clamp to 1.80")
	_scene.set_param("extinction", 0.1)
	_check(_near(float(_scene.get_params()["extinction"]), 0.40), "extinction should clamp to 0.40")
	_scene.set_param("detail", 9.0)
	_check(_near(float(_scene.get_params()["detail"]), 0.60), "detail should clamp to 0.60")
	_scene.set_param("detail", -1.0)
	_check(_near(float(_scene.get_params()["detail"]), 0.0), "detail should clamp to 0.0")
	# 物理交互参数范围 + 接线（主控 → FogSim）。
	_scene.set_param("momentum", 99.0)
	_check(_near(float(_scene.get_params()["momentum"]), 3.0), "momentum should clamp to 3.0")
	_scene.set_param("street_gain", -1.0)
	_check(_near(float(_scene.get_params()["street_gain"]), 0.0), "street_gain should clamp to 0.0")
	_scene.set_param("strouhal", 5.0)
	_check(_near(float(_scene.get_params()["strouhal"]), 0.80), "strouhal should clamp to 0.80")
	_scene.set_param("turbulence", -2.0)
	_check(_near(float(_scene.get_params()["turbulence"]), 0.0), "turbulence should clamp to 0.0")
	_scene.set_param("refill", 9.0)
	_check(_near(float(_scene.get_params()["refill"]), 1.5), "refill should clamp to 1.5")
	_scene.set_param("momentum", 1.0)
	_scene.set_param("street_gain", 1.0)
	_scene.set_param("strouhal", 0.35)
	_scene.set_param("turbulence", 0.45)
	_scene.set_param("refill", 0.45)
	_check(_near(float(fog_sim.momentum), 1.0), "momentum should reach FogSim")
	_check(_near(float(fog_sim.street_gain), 1.0), "street_gain should reach FogSim")
	_check(_near(float(fog_sim.strouhal), 0.35), "strouhal should reach FogSim")
	_check(_near(float(fog_sim.turbulence), 0.45), "turbulence should reach FogSim")
	_check(_near(float(fog_sim.refill), 0.45), "refill should reach FogSim")
	# T-20261202-002 分层 / 驱散参数范围与接线。
	_scene.set_param("disperse", 9.0)
	_check(_near(float(_scene.get_params()["disperse"]), 2.0), "disperse should clamp to 2.0")
	_scene.set_param("compress", -1.0)
	_check(_near(float(_scene.get_params()["compress"]), 0.0), "compress should clamp to 0.0")
	_scene.set_param("layer_mid_h", 4.0)
	_check(_near(float(_scene.get_params()["layer_mid_h"]), 3.2),
			"layer_mid_h should clamp to 3.2")
	_scene.set_param("layer_top_h", 0.1)
	_check(float(_scene.get_params()["layer_top_h"]) >= 2.0,
			"layer_top_h should stay above layer_mid_h + 0.4")
	_scene.set_param("layer_mid_density", 9.0)
	_check(_near(float(_scene.get_params()["layer_mid_density"]), 1.0),
			"layer_mid_density should clamp to 1.0")
	_scene.set_param("layer_top_density", 9.0)
	_check(_near(float(_scene.get_params()["layer_top_density"]), 0.42),
			"layer_top_density should clamp to 0.42")
	_scene.set_param("layer_interact", 9.0)
	_check(_near(float(_scene.get_params()["layer_interact"]), 1.2),
			"layer_interact should clamp to 1.2")
	_scene.set_param("layer_noise", 0.0)
	_check(_near(float(_scene.get_params()["layer_noise"]), 0.4),
			"layer_noise should clamp to 0.4")
	_scene.set_param("disperse", 1.0)
	_scene.set_param("compress", 1.0)
	_scene.set_param("layer_mid_h", 1.9)
	_scene.set_param("layer_top_h", 3.5)
	_scene.set_param("layer_mid_density", 0.70)
	_scene.set_param("layer_top_density", 0.28)
	_scene.set_param("layer_interact", 1.0)
	_scene.set_param("layer_noise", 1.0)
	_check(_near(float(fog_sim.disperse), 1.0), "disperse should reach FogSim")
	_check(_near(float(fog_sim.compress), 1.0), "compress should reach FogSim")
	_check(_near(float(fog_sim.layer_mid_h), 1.9), "layer_mid_h should reach FogSim")
	_check(_near(float(fog_sim.layer_top_h), 3.5), "layer_top_h should reach FogSim")
	_check(_near(float(fog_sim.layer_mid_density), 0.70),
			"layer_mid_density should reach FogSim")
	_check(_near(float(fog_sim.layer_top_density), 0.28),
			"layer_top_density should reach FogSim")
	_check(_near(float(fog_sim.layer_interact), 1.0), "layer_interact should reach FogSim")
	_check(_near(float(fog_sim.layer_noise), 1.0), "layer_noise should reach FogSim")
	# T-20261202-003 随机扰动参数范围与接线。
	_scene.set_param("perturb", 99.0)
	_check(_near(float(_scene.get_params()["perturb"]), 2.0), "perturb should clamp to 2.0")
	_scene.set_param("perturb_scale", 0.0)
	_check(_near(float(_scene.get_params()["perturb_scale"]), 0.4),
			"perturb_scale should clamp to 0.4")
	_scene.set_param("perturb_freq", -1.0)
	_check(_near(float(_scene.get_params()["perturb_freq"]), 0.0),
			"perturb_freq should clamp to 0.0")
	_scene.set_param("gust", 9.0)
	_check(_near(float(_scene.get_params()["gust"]), 2.0), "gust should clamp to 2.0")
	_scene.set_param("inject_rate", 9.0)
	_check(_near(float(_scene.get_params()["inject_rate"]), 1.5),
			"inject_rate should clamp to 1.5")
	_scene.set_param("inject_life", 0.0)
	_check(_near(float(_scene.get_params()["inject_life"]), 1.0),
			"inject_life should clamp to 1.0")
	_scene.set_param("layer_perturb", 9.0)
	_check(_near(float(_scene.get_params()["layer_perturb"]), 1.5),
			"layer_perturb should clamp to 1.5")
	_scene.set_param("perturb_seed", 12345)
	_check(int(_scene.get_params()["perturb_seed"]) == 12345,
			"perturb_seed should reach params")
	_scene.set_param("perturb", 1.0)
	_scene.set_param("perturb_scale", 1.0)
	_scene.set_param("perturb_freq", 1.0)
	_scene.set_param("gust", 1.0)
	_scene.set_param("inject_rate", 0.55)
	_scene.set_param("inject_life", 3.5)
	_scene.set_param("layer_perturb", 1.0)
	_scene.set_param("perturb_seed", 20261202)
	_check(_near(float(fog_sim.perturb), 1.0), "perturb should reach FogSim")
	_check(_near(float(fog_sim.perturb_scale), 1.0), "perturb_scale should reach FogSim")
	_check(_near(float(fog_sim.perturb_freq), 1.0), "perturb_freq should reach FogSim")
	_check(_near(float(fog_sim.gust), 1.0), "gust should reach FogSim")
	_check(_near(float(fog_sim.inject_rate), 0.55), "inject_rate should reach FogSim")
	_check(_near(float(fog_sim.inject_life), 3.5), "inject_life should reach FogSim")
	_check(_near(float(fog_sim.layer_perturb), 1.0), "layer_perturb should reach FogSim")
	_check(int(fog_sim.perturb_seed) == 20261202, "perturb_seed should reach FogSim")
	_check(_near(float(_scene.fog_material.get_shader_parameter("u_perturb")), 1.0),
			"perturb should reach volume uniform")
	_check(_near(float(_scene.composite_material.get_shader_parameter("u_perturb")), 1.0),
			"perturb should reach composite debug uniform")
	_check(_near(float(_scene.fog_material.get_shader_parameter("u_layer_mid_h")), 1.9),
			"layer_mid_h should reach volume uniform")
	_check(_near(float(_scene.fog_material.get_shader_parameter("u_layer_top_h")), 3.5),
			"layer_top_h should reach volume uniform")

	_scene.set_param("height", 3.1)
	_scene.set_param("density", 1.05)
	_scene.set_param("noise_scale", 1.8)
	_scene.set_param("interact_radius", 2.8)
	_scene.set_param("recovery", 0.24)
	_scene.set_param("wind", 0.4)
	_scene.set_param("extinction", 1.2)
	_scene.set_param("detail", 0.4)
	_check(_near(float(_scene.fog_material.get_shader_parameter("u_max_height")), 3.1),
			"height should reach fog volume uniform")
	_check(_near(float(_scene.fog_material.get_shader_parameter("u_density")), 1.05),
			"density should reach fog volume uniform")
	_check(_near(float(_scene.fog_material.get_shader_parameter("u_noise_scale")), 1.8),
			"noise scale should reach fog volume uniform")
	_check(_near(float(_scene.fog_material.get_shader_parameter("u_extinction")), 1.2),
			"extinction should reach fog volume uniform")
	_check(_near(float(_scene.fog_material.get_shader_parameter("u_detail_amount")), 0.4),
			"detail should reach fog volume uniform")

	# 恢复常数与回弹参考模型（与 fog_sim.gdshader 的 mix(density, base, rate*dt) 同式）。
	_check(_near(FogSimScript.relaxation_alpha(0.5, 1.0 / 60.0), 0.5 / 60.0), "relax alpha formula wrong")
	# start=0、base=1：返回值即“已恢复比例”。
	var fast := _recover_value(0.0, 1.0, 0.5, 360)
	var slow := _recover_value(0.0, 1.0, 0.05, 360)
	_check(fast > slow, "faster recovery should recover more")
	_check(fast > 0.93, "recovery 0.5/s over 6 s should exceed 93%% (got %.3f)" % fast)
	_check(slow < 0.50, "recovery 0.05/s over 6 s should stay below 50%% (got %.3f)" % slow)

	# 交互遮罩：半径内推、半径外 0、单调衰减。
	var f0: float = FogSimScript.interaction_falloff(0.0, 4.0)
	var f2: float = FogSimScript.interaction_falloff(2.0, 4.0)
	var f4: float = FogSimScript.interaction_falloff(4.0, 4.0)
	_check(_near(f0, 1.0), "falloff at center should be 1")
	_check(_near(f4, 0.0), "falloff at radius should be 0")
	_check(f2 > 0.4 and f2 < 0.6, "falloff at half radius should be ~0.5")
	_check(f0 > f2 and f2 > f4, "falloff must be monotonic")

	# CPU 参考：交互清雾 / 回弹（T-015 目标清薄：保留 38–55%，不是黑洞）。
	var grid := _make_grid(32, 0.55)
	var center := Vector2i(16, 16)
	_apply_mover_reference(grid, center, 4.0, 0.35, 60)
	var center_d: float = grid[center.y * 32 + center.x]
	var edge_d: float = grid[(2) * 32 + 2]
	var keep_frac := center_d / maxf(edge_d, 0.001)
	_check(keep_frac >= 0.38 and keep_frac <= 0.55,
			"mover should keep 38-55%% density, got %.3f" % keep_frac)
	_check(center_d < edge_d - 0.20, "interaction should clear density at mover (%.3f vs %.3f)" % [
			center_d, edge_d])
	_relax_reference(grid, 0.55, 0.24, 600)
	center_d = grid[center.y * 32 + center.x]
	_check(absf(center_d - 0.55) < 0.05, "density should relax back to baseline (%.3f)" % center_d)
	# 参考模型与运行时公式一致（静止强度下限 0.8 → clear=1.76）。
	var keep_model := FogSimScript.mover_keep_fraction(1.76)
	_check(keep_model > 0.40 and keep_model < 0.46,
			"mover_keep_fraction(1.76) should be ~0.43, got %.3f" % keep_model)

	# Strouhal 涡街 / 尾流亏损参考模型（T-20261202-001）。
	var sf2 := FogSimScript.strouhal_frequency(2.0, 4.2, 0.35)
	var sf5 := FogSimScript.strouhal_frequency(5.0, 4.2, 0.35)
	var sf8 := FogSimScript.strouhal_frequency(8.0, 4.2, 0.35)
	_check(sf2 < sf5 and sf5 < sf8, "shedding frequency should grow with speed (%.3f/%.3f/%.3f)"
			% [sf2, sf5, sf8])
	_check(sf5 > 0.35 and sf5 < 0.50, "St=0.35 / U=5 / D=4.2 should shed at ~0.42 Hz")
	_check(_near(FogSimScript.strouhal_frequency(0.0, 4.2, 0.35), 0.05),
			"static mover should clamp to the minimum shedding frequency")
	var st2 := FogSimScript.street_strength(2.0, 4.2, 1.0)
	var st5 := FogSimScript.street_strength(5.0, 4.2, 1.0)
	var st8 := FogSimScript.street_strength(8.0, 4.2, 1.0)
	_check(st2 < st5 and st5 < st8, "street strength should grow with speed")
	_check(_near(FogSimScript.street_strength(5.0, 4.2, 2.0), st5 * 2.0),
			"street gain should scale strength")
	# T-20261203-007（M 续跑）：尾流亏损 5%（保留 ≥95%），长尾浅亏损，ΔL* −5…−8。
	_check(_near(FogSimScript.wake_deficit_floor(1.0), 0.95, 0.001),
			"wake deficit should cap at 5% (keep ≥95%, M subtle wake)")

	# 旋涡生命周期 / 符号 / 涡池上限。
	fog_sim.reset_fog()
	fog_sim.spawn_vortex(Vector3(0.0, 0.0, 6.0), 2.0, 4.0)
	_check(int(fog_sim.get_state()["vortex_count"]) == 1, "vortex should spawn")
	fog_sim.debug_update(1.2)
	_check(int(fog_sim.get_state()["vortex_count"]) == 1, "vortex should survive 1.2 s")
	fog_sim.debug_update(FogSimScript.VORTEX_LIFE)
	_check(int(fog_sim.get_state()["vortex_count"]) == 0, "vortex should expire after life")
	fog_sim.reset_fog()
	fog_sim.spawn_vortex(Vector3(0.0, 0.0, 6.0), 2.0, -4.0)
	_check(fog_sim._pack_vortices() == 1 and fog_sim._vortex_pack[0].z < 0.0,
			"vortex sign should be preserved for alternating street")
	fog_sim.reset_fog()
	for i in FogSimScript.VORTEX_LIMIT + 4:
		fog_sim.spawn_vortex(Vector3(float(i), 0.0, 2.0), 1.5, 3.0)
	_check(int(fog_sim.get_state()["vortex_count"]) == FogSimScript.VORTEX_LIMIT,
			"vortex pool should cap at VORTEX_LIMIT")
	fog_sim.reset_fog()
	_check(int(fog_sim.get_state()["vortex_count"]) == 0, "reset should clear vortices")
	_check(int(fog_sim.get_state()["seed_steps"]) > 0, "reset should reseed the field")

	# movers：玩家 + 4 台机器人。
	await process_frame
	var fs: Dictionary = fog_sim.get_state()
	_check(int(fs["mover_count"]) == 5, "expected 5 movers, got %d" % int(fs["mover_count"]))
	_check(_scene.get_bots().size() == 4, "expected 4 bots")

	# 随机扰动时钟 / 暂停 / 种子 / 环境涡团（T-20261202-003）。
	fog_sim.perturb_paused = false
	fog_sim.set_param("perturb", 1.0)
	var pt0 := float(fog_sim.perturb_time)
	for i in 12:
		await process_frame
	_check(float(fog_sim.perturb_time) > pt0 + 0.05, "perturb clock should advance")
	fog_sim.perturb_paused = true
	var pt1 := float(fog_sim.perturb_time)
	for i in 12:
		await process_frame
	_check(absf(float(fog_sim.perturb_time) - pt1) < 0.01, "paused perturb clock should freeze")
	fog_sim.perturb_paused = false
	_scene.reroll_perturb_seed()
	_check(int(_scene.get_params()["perturb_seed"]) != 20261202,
			"reroll should change the perturb seed")
	_scene.set_param("perturb_seed", 20261202)
	fog_sim.set_param("inject_rate", 1.5)
	fog_sim.reset_fog()
	for i in 70:
		fog_sim.step(1.0 / 60.0, [])
		await process_frame
	_check(int(fog_sim.get_state()["ambient_spawned"]) >= 1,
			"ambient vortex should be injected at high rate")
	_check(int(fog_sim.get_state()["ambient_vortices"]) >= 1,
			"ambient vortex should be alive")
	fog_sim.set_param("inject_rate", 0.55)
	fog_sim.reset_fog()
	_check(int(fog_sim.get_state()["ambient_spawned"]) == 0,
			"reset should clear the ambient injection counter")

	# 质量档：RT 分辨率 / 步数 / 仿真频率。
	_scene.set_quality(0)
	_check(_scene.fog_viewport.size == Vector2i(480, 270), "low quality fog RT should be 480x270")
	_check(int(_scene.get_render_state()["steps"]) == 12, "low quality steps should be 12")
	_check(_near(float(fog_sim.update_hz), 30.0), "low quality sim should run at 30 Hz")
	_scene.set_quality(2)
	_check(_scene.fog_viewport.size == Vector2i(672, 378), "high quality fog RT should be 672x378")
	_check(int(_scene.get_render_state()["steps"]) == 22, "high quality steps should be 22")
	_check(_near(float(fog_sim.update_hz), 60.0), "high quality sim should run at 60 Hz")
	_scene.set_quality(1)
	_check(_scene.fog_viewport.size == Vector2i(640, 360), "medium quality fog RT should be 640x360")
	_check(int(_scene.get_render_state()["steps"]) == 24, "medium quality steps should be 24")

	# 暂停 / 继续：仿真帧不应推进。
	_scene.toggle_pause()
	_check(_scene.is_paused(), "pause flag should be true")
	var frame0 := int(fog_sim.get_state()["frame"])
	for i in 12:
		await process_frame
	_check(int(fog_sim.get_state()["frame"]) == frame0, "paused sim should not advance")
	_scene.toggle_pause()
	for i in 8:
		await process_frame
	_check(int(fog_sim.get_state()["frame"]) > frame0, "sim should advance after unpause")

	# 相机模式与位置。
	_scene.set_camera_mode(1)
	await process_frame
	camera_rig.update(0.0, true)
	var cam: Camera3D = camera_rig.camera
	_check(cam.global_position.y > player.global_position.y + 10.0, "overhead camera should be high")
	_scene.set_camera_mode(2)
	camera_rig.update(0.0, true)
	# T-20261203-002（brief P0-5）：低机位若保留，须在雾层之上 y=2.6–3.0m。
	_check(cam.global_position.y >= 2.6 and cam.global_position.y <= 3.0,
			"low camera should sit above the fog slab (y 2.6-3.0, got %.2f)"
			% cam.global_position.y)
	_scene.set_camera_mode(3)
	camera_rig.update(0.0, true)
	_check(cam.global_position.y > 20.0, "top-down camera should be high and vertical")
	_scene.set_camera_mode(4)
	camera_rig.update(0.0, true)
	_check(cam.global_position.y > 16.0 and cam.global_position.y < 19.0,
			"near top-down should be ~17.5m (got %.2f)" % cam.global_position.y)
	_scene.set_camera_mode(0)
	_check(int(_scene.cycle_camera()) == 1, "cycle camera should go 0 -> 1")
	_scene.set_camera_mode(0)

	# 视图模式与 HUD 接线。
	_check(int(_scene.cycle_view_mode()) == 1, "view mode should cycle to density field")
	_scene.set_view_mode(99)
	_check(int(_scene.view_mode) == 9, "view mode should clamp to time-diff debug (9)")
	_scene.set_view_mode(0)
	for key in ["height", "density", "extinction", "noise_scale", "detail",
			"interact_radius", "recovery", "wind",
			"momentum", "street_gain", "strouhal", "turbulence", "refill",
			"disperse", "compress", "layer_mid_h", "layer_top_h",
			"layer_mid_density", "layer_top_density", "layer_interact", "layer_noise",
			"perturb", "perturb_scale", "perturb_freq", "gust",
			"inject_rate", "inject_life", "layer_perturb"]:
		_check(hud._sliders.has(key), "hud missing slider " + key)
	_check(hud._seed_button != null and hud._perturb_button != null,
			"hud missing perturb seed/pause buttons")
	_check(hud._quality_option.get_item_count() == 3, "quality option should have 3 items")
	_check(hud._view_button != null and hud._pause_button != null and hud._reset_button != null,
			"hud buttons missing")
	hud.set_panel_visible(false)
	_check(not hud.is_panel_visible(), "panel hide failed")
	hud.set_panel_visible(true)
	_check(hud.is_panel_visible(), "panel show failed")
	hud.set_ui_visible(false)
	_check(not hud.is_ui_visible(), "ui hide failed")
	hud.set_ui_visible(true)
	await create_timer(0.3).timeout
	_check(hud._stats_label.text.length() > 5, "stats label should update")

	# 自动演示与脚本驾驶 API 不影响结构。
	_scene.set_auto_demo(true)
	await create_timer(0.2).timeout
	_check(bool(_scene.get_state()["auto_demo"]), "auto demo flag should be set")
	_scene.set_auto_demo(false)
	_scene.set_player_pose(Vector3(2.0, 0.0, 4.0), 0.7)
	_check(_near(player.global_position.x, 2.0) and _near(player.global_position.z, 4.0),
			"set_player_pose should move the truck")

	if _fails.is_empty():
		print("GROUND_FOG_SMOKE_OK checks=%d shaders=%d" % [_checks, shader_paths.size()])
		quit(0)
	else:
		printerr("GROUND_FOG_SMOKE_FAIL checks=%d fails=%d" % [_checks, _fails.size()])
		for f in _fails:
			printerr(" - ", f)
		quit(1)


# ── 参考模型（与 shader 同式，仅用于 headless 验证，不参与运行时渲染）────────

func _recover_value(start: float, base: float, rate: float, steps: int) -> float:
	var v := start
	var a := FogSimScript.relaxation_alpha(rate, 1.0 / 60.0)
	for i in steps:
		v = lerpf(v, base, a)
	return v


func _make_grid(size: int, value: float) -> PackedFloat32Array:
	var g := PackedFloat32Array()
	g.resize(size * size)
	g.fill(value)
	return g


func _apply_mover_reference(grid: PackedFloat32Array, center: Vector2i, radius_m: float,
		strength: float, steps: int) -> void:
	# 旧“目标清薄”口径参考（T-015 保留）：T-001 运行时改为固体排除封顶 + 平流/扩散回填。
	const WORLD := 72.0
	const BASE := 0.55
	var size := 32
	var cell_m := WORLD / float(size)
	var relax := FogSimScript.relaxation_alpha(0.24, 1.0 / 60.0)
	var approach := clampf((1.0 / 60.0) * 8.0, 0.0, 1.0)
	var w_clear := maxf(strength, 0.8)
	for i in steps:
		for y in size:
			for x in size:
				var dx := (float(x) - float(center.x)) * cell_m
				var dy := (float(y) - float(center.y)) * cell_m
				var d := sqrt(dx * dx + dy * dy)
				var f := FogSimScript.interaction_falloff(d, radius_m)
				var idx := y * size + x
				var keep := FogSimScript.mover_keep_fraction(f * w_clear * 2.2)
				grid[idx] = lerpf(grid[idx], BASE * keep, approach)
				grid[idx] = lerpf(grid[idx], BASE, relax)


func _relax_reference(grid: PackedFloat32Array, base: float, rate: float, steps: int) -> void:
	var a := FogSimScript.relaxation_alpha(rate, 1.0 / 60.0)
	for i in steps:
		for j in grid.size():
			grid[j] = lerpf(grid[j], base, a)


func _find_shaders(dir: String) -> PackedStringArray:
	var found := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() == "gdshader":
			found.append(dir.path_join(f))
	for sub in DirAccess.get_directories_at(dir):
		if not sub.begins_with("."):
			found.append_array(_find_shaders(dir.path_join(sub)))
	return found
