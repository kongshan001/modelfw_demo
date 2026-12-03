extends Control
## 主控：两段式视口（3D 世界 → 雾合成 ColorRect）+ 2.5D 雾仿真 + 车辆/机器人 + HUD。
## 渲染路径（GL Compatibility，无屏幕深度依赖）：
##   WorldViewport(3D) ──texture──┐
##   FogSim A/B(256² 乒乓) ────────┼→ ground_fog_composite(全屏 raymarch) → HUD

const W := 1280
const H := 720
const BOUNDS := 25.0

var params := {
	"height": 5.2,
	# T-20261203-002（brief §7）：光学厚度 τ≈0.6–0.9，顶视 T 中位 0.45–0.60，地面可见。
	"density": 0.65,
	"noise_scale": 0.9,
	"interact_radius": 2.8,
	"recovery": 0.30,
	"wind": 0.35,
	"extinction": 0.65,
	"detail": 0.55,
	# T-20261202-001：动量驱动交互（TECH §3.4）。
	"momentum": 1.0,
	"street_gain": 1.0,
	"strouhal": 0.35,
	"turbulence": 0.45,
	"refill": 0.45,
	# T-20261202-002：速度驱散/压缩带/三层雾（TECH §3.5）。
	"disperse": 1.0,
	"compress": 1.0,
	"layer_mid_h": 1.9,
	"layer_top_h": 3.5,
	"layer_mid_density": 0.70,
	"layer_top_density": 0.28,
	"layer_interact": 1.0,
	"layer_noise": 1.0,
	# T-20261202-003：随机扰动（TECH §3.6）。
	"perturb": 1.0,
	"perturb_scale": 1.0,
	"perturb_freq": 1.0,
	"gust": 1.0,
	"inject_rate": 0.55,
	"inject_life": 3.5,
	"layer_perturb": 1.0,
	"perturb_seed": 20261202,
	# GL Compatibility 的 canvas pass 按 sRGB 直出：Color 分量即显示色。
	# T-20261203-002：低层 #AEB9B7（L*74）；高层在 _sync_fog_uniforms 里 +0.055/+0.051 → #BCC6C4（L*79）。
	"fog_color": Color(0.682, 0.725, 0.718),
	"quality": 1,
	"view_mode": 0,
}

var paused := false
var camera_mode := 0
var view_mode := 0

var world_viewport: SubViewport
var world_root: Node3D
var world_builder: Node3D
var fog_sim: Node
var player: Node3D
var bots: Array[Node3D] = []
var camera_rig: Node3D
var hud: CanvasLayer
var fog_viewport: SubViewport
var fog_rect: ColorRect
var fog_material: ShaderMaterial
var composite_rect: ColorRect
var composite_material: ShaderMaterial
var _static_lamps := PackedVector4Array()
var _fog_lamps := PackedVector4Array()

var _dragging := false
var _mouse_world := Vector3.ZERO
var _last_mouse_world := Vector3.ZERO
var _mouse_strength := 0.0
var _auto_demo := false
var _fixed_dt := 0.0
var _auto_time := 0.0
var _stir_timer := 0.0
var _script_drive := false
var _script_throttle := 0.0
var _script_steer := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "GroundFogLab"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.seed = 20261201
	_ensure_inputs()
	_build_pipeline()
	_build_world()
	_build_actors()
	hud = get_node("HUD")
	hud.setup(self)
	hud.sync_from_main()
	_apply_quality(int(params["quality"]))
	_sync_fog_uniforms()
	# P2-1：默认展示机位改为 3/4 高角度；HUD/按键仍可切回跟随。
	set_camera_mode(1)
	camera_rig.update(0.0, true)
	fog_sim.reset_fog()
	set_process(true)


func _ensure_inputs() -> void:
	_add_action("fog_forward", [KEY_W, KEY_UP])
	_add_action("fog_back", [KEY_S, KEY_DOWN])
	_add_action("fog_left", [KEY_A, KEY_LEFT])
	_add_action("fog_right", [KEY_D, KEY_RIGHT])


func _add_action(action: String, keys: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		InputMap.action_add_event(action, ev)


func _build_pipeline() -> void:
	world_viewport = SubViewport.new()
	world_viewport.name = "WorldViewport"
	world_viewport.size = Vector2i(W, H)
	world_viewport.own_world_3d = true
	world_viewport.transparent_bg = false
	world_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world_viewport.msaa_3d = Viewport.MSAA_DISABLED
	add_child(world_viewport)
	world_root = Node3D.new()
	world_root.name = "World"
	world_viewport.add_child(world_root)

	var fog := preload("res://scripts/fog_sim.gd").new()
	fog.name = "FogSim"
	add_child(fog)
	fog.setup()
	fog_sim = fog

	# 半分辨率雾体 pass：640×360 raymarch，质量档可调分辨率与步数。
	fog_viewport = SubViewport.new()
	fog_viewport.name = "FogVolumeViewport"
	fog_viewport.size = Vector2i(640, 360)
	fog_viewport.disable_3d = true
	fog_viewport.transparent_bg = false
	# 关键：GL Compatibility 下非 HDR 的 2D SubViewport 是 RGB10_A2，alpha 仅 2 bit
	# 且带伪随机抖动；半分辨率雾体必须用 HDR 2D 才能精确存透射率。
	fog_viewport.use_hdr_2d = true
	fog_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	fog_viewport.msaa_2d = Viewport.MSAA_DISABLED
	add_child(fog_viewport)
	fog_rect = ColorRect.new()
	fog_rect.name = "FogVolumePass"
	fog_rect.position = Vector2.ZERO
	fog_rect.size = Vector2(640, 360)
	fog_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fog_material = ShaderMaterial.new()
	fog_material.shader = load("res://shaders/fog_volume.gdshader")
	fog_rect.material = fog_material
	fog_viewport.add_child(fog_rect)

	var layer := CanvasLayer.new()
	layer.name = "CompositeLayer"
	layer.layer = 0
	add_child(layer)
	composite_rect = ColorRect.new()
	composite_rect.name = "FogComposite"
	composite_rect.position = Vector2.ZERO
	composite_rect.size = Vector2(W, H)
	composite_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	composite_material = ShaderMaterial.new()
	composite_material.shader = load("res://shaders/ground_fog_composite.gdshader")
	composite_material.set_shader_parameter("u_scene_tex", world_viewport.get_texture())
	composite_material.set_shader_parameter("u_fog_rt", fog_viewport.get_texture())
	composite_material.set_shader_parameter("u_layer_tex", fog_sim.get_layer_texture())
	composite_material.set_shader_parameter("u_resolution", Vector2(W, H))
	fog_material.set_shader_parameter("u_resolution", Vector2(640, 360))
	fog_material.set_shader_parameter("u_layer_tex", fog_sim.get_layer_texture())
	composite_rect.material = composite_material
	layer.add_child(composite_rect)


func _build_world() -> void:
	world_builder = preload("res://scripts/world_builder.gd").new()
	world_builder.name = "Depot"
	world_root.add_child(world_builder)
	var data: Dictionary = world_builder.build()
	_static_lamps = data["lamps"]
	# 雾内灯：4 根高杆灯 + 火盆 + 车头灯（T-20261203-005：M 档把火盆暖池接进雾体）。
	_fog_lamps.resize(_static_lamps.size() + 2)
	for i in _static_lamps.size():
		# P1-2：静态灯在雾里的加色压到 1/5；车头灯/火盆提供局部暖池。
		var lamp := _static_lamps[i]
		_fog_lamps[i] = Vector4(lamp.x, lamp.y, lamp.z, lamp.w * 0.35)
	# 火盆位置与 world_builder 的 BrazierLight 对齐（−5.7, 1.25, 17.3）；衰减更陡 → 5m 光池。
	_fog_lamps[_static_lamps.size()] = Vector4(-5.7, 1.25, 17.3, 0.090)
	fog_material.set_shader_parameter("u_lamp_count", _static_lamps.size() + 2)

	camera_rig = preload("res://scripts/camera_rig.gd").new()
	camera_rig.name = "CameraRig"
	world_root.add_child(camera_rig)


func _build_actors() -> void:
	player = preload("res://scripts/player_vehicle.gd").new()
	player.name = "FogTruck"
	world_root.add_child(player)
	player.build()
	player.position = Vector3(0.0, 0.0, 7.0)
	player.heading = 0.0
	player.rotation.y = 0.0
	camera_rig.setup(player)

	var paths := [
		{"speed": 3.2, "points": [
			Vector3(-13.0, 0.0, -6.5), Vector3(13.0, 0.0, -6.5),
			Vector3(13.0, 0.0, 11.0), Vector3(-13.0, 0.0, 11.0)]},
		{"speed": 2.2, "points": [
			Vector3(-17.0, 0.0, 3.0), Vector3(17.0, 0.0, 3.0)]},
		{"speed": 2.7, "points": [
			Vector3(16.0, 0.0, 13.0), Vector3(-16.0, 0.0, 13.0),
			Vector3(-16.0, 0.0, -6.0), Vector3(16.0, 0.0, -6.0)]},
		{"speed": 1.8, "points": [
			Vector3(-8.0, 0.0, 16.0), Vector3(-3.5, 0.0, 13.0),
			Vector3(-4.5, 0.0, 8.0), Vector3(-11.0, 0.0, 7.5),
			Vector3(-14.0, 0.0, 11.5)]},
	]
	for i in paths.size():
		var bot: Node3D = preload("res://scripts/fog_bot.gd").new()
		bot.name = "FogBot%d" % i
		world_root.add_child(bot)
		bot.setup(paths[i]["points"], float(paths[i]["speed"]))
		bot.build()
		# 错开出发位置，避免四台同时挤在路点起点。
		bot.position = _path_offset(paths[i]["points"], 3.5 * float(i))
		bots.append(bot)


func _path_offset(points: Array, distance: float) -> Vector3:
	var p: Vector3 = points[0]
	var remain := distance
	var i := 0
	while remain > 0.0 and i + 1 < points.size():
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var seg := a.distance_to(b)
		if remain <= seg:
			return a.lerp(b, remain / maxf(seg, 0.001))
		remain -= seg
		i += 1
	return p


func _process(delta: float) -> void:
	var dt := _fixed_dt if _fixed_dt > 0.0 else minf(delta, 0.05)
	if _auto_demo:
		_auto_time += dt
		_drive_auto(_auto_time)
	else:
		_drive_player(dt)
	for bot in bots:
		bot.step(dt)
	_update_mouse_force(dt)
	var movers := _collect_movers()
	# 涡街（Strouhal f=St·U/D）由 FogSim 统一调度，每台 mover 独立相位。
	fog_sim.step(dt, movers)
	camera_rig.update(dt)
	_update_composite_uniforms()
	if _stir_timer > 0.0:
		_stir_timer -= dt
		if _stir_timer <= 0.0:
			fog_sim.clear_mouse()


func _drive_player(dt: float) -> void:
	if _auto_demo:
		player.step(dt)
		return
	if _script_drive:
		player.set_input(_script_throttle, _script_steer)
		player.step(dt)
		return
	var throttle := 0.0
	var steer := 0.0
	if Input.is_action_pressed("fog_forward"):
		throttle += 1.0
	if Input.is_action_pressed("fog_back"):
		throttle -= 1.0
	if Input.is_action_pressed("fog_left"):
		steer += 1.0
	if Input.is_action_pressed("fog_right"):
		steer -= 1.0
	player.set_input(throttle, steer)
	player.step(dt)


func _drive_auto(t: float) -> void:
	# 演示用固定圆弧路线：始终留在开阔场坪内，尾流清晰、可复现。
	# 1.8–2.9s 额外模拟一段鼠标横向拖拽，展示鼠标搅动。
	if t > 1.8 and t < 2.9:
		var u := (t - 1.8) / 1.1
		fog_sim.set_mouse_world(Vector3(-6.0 + u * 12.0, 0.0, 6.5),
				Vector3(10.0, 0.0, 1.5), 1.1,
				float(params["interact_radius"]) * 1.1)
	var center := Vector3(0.0, 0.0, 4.0)
	var radius := 8.5
	var omega := 0.38
	var ang := -PI * 0.5 + t * omega
	var pos := center + Vector3(cos(ang) * radius, 0.0, sin(ang) * radius)
	var tangent := Vector3(-sin(ang), 0.0, cos(ang))
	var heading := atan2(-tangent.x, -tangent.z)
	player.position = pos
	player.heading = heading
	player.rotation.y = heading
	player.speed = radius * omega
	player.velocity = tangent * player.speed
	player.interact_strength = 1.0
	# T-015：以 3/4 高角度 / 垂直俯视 / 低机位展示覆盖与尾流（参考式高角度优先）。
	if t < 3.6:
		set_camera_mode(1)
	elif t < 7.2:
		set_camera_mode(3)
	else:
		set_camera_mode(2)


func _collect_movers() -> Array:
	var movers: Array = []
	var radius := float(params["interact_radius"])
	player.interact_radius = radius
	movers.append(player.get_mover())
	for i in bots.size():
		bots[i].interact_radius = clampf(radius * 0.55, 0.8, 3.6)
		var m: Dictionary = bots[i].get_mover()
		m["strength"] = float(m["strength"]) * 0.8
		movers.append(m)
	return movers


func _update_mouse_force(dt: float) -> void:
	if not _dragging:
		return
	var hit: Variant = _pick_ground(get_viewport().get_mouse_position())
	if hit == null:
		return
	var world: Vector3 = hit
	_mouse_world = world
	var vel := (_mouse_world - _last_mouse_world) / maxf(dt, 0.001)
	vel.y = 0.0
	_mouse_strength = clampf(_mouse_strength + dt * 4.0, 0.0, 1.4)
	fog_sim.set_mouse_world(_mouse_world, vel.limit_length(9.0), _mouse_strength,
			float(params["interact_radius"]) * 1.15)
	_last_mouse_world = _mouse_world


func _pick_ground(screen_pos: Vector2) -> Variant:
	if camera_rig == null or camera_rig.camera == null:
		return null
	var cam: Camera3D = camera_rig.camera
	var view_size := get_viewport().get_visible_rect().size
	var scaled := Vector2(screen_pos.x / maxf(view_size.x, 1.0) * W,
			screen_pos.y / maxf(view_size.y, 1.0) * H)
	var origin := cam.project_ray_origin(scaled)
	var dir := cam.project_ray_normal(scaled)
	if absf(dir.y) < 0.0001:
		return null
	var t := (0.6 - origin.y) / dir.y
	if t < 0.0 or t > 200.0:
		return null
	return origin + dir * t


func _update_composite_uniforms() -> void:
	var cam: Camera3D = camera_rig.camera
	var basis := cam.global_transform.basis
	fog_material.set_shader_parameter("u_cam_pos", cam.global_position)
	fog_material.set_shader_parameter("u_cam_forward", -basis.z)
	fog_material.set_shader_parameter("u_cam_right", basis.x)
	fog_material.set_shader_parameter("u_cam_up", basis.y)
	fog_material.set_shader_parameter("u_tan_half_fov", tan(deg_to_rad(cam.fov) * 0.5))
	fog_material.set_shader_parameter("u_aspect", float(W) / float(H))
	fog_material.set_shader_parameter("u_fog_tex", fog_sim.get_texture())
	fog_material.set_shader_parameter("u_layer_tex", fog_sim.get_layer_texture())
	fog_material.set_shader_parameter("u_time", fog_sim.time)
	fog_material.set_shader_parameter("u_enabled", 1.0 if view_mode == 0 or view_mode == 3 else 0.0)
	fog_material.set_shader_parameter("u_perturb_time", fog_sim.perturb_time)
	# 车头灯作为动态雾内光源（最后一盏），在雾中拖出暖色光池。
	var fwd := Vector3(-sin(player.heading), 0.0, -cos(player.heading))
	var head := player.global_position + fwd * 2.0 + Vector3(0.0, 0.9, 0.0)
	_fog_lamps[_static_lamps.size() + 1] = Vector4(head.x, head.y, head.z, 0.050)
	fog_material.set_shader_parameter("u_lamps", _fog_lamps)
	composite_material.set_shader_parameter("u_fog_tex", fog_sim.get_texture())
	composite_material.set_shader_parameter("u_layer_tex", fog_sim.get_layer_texture())
	composite_material.set_shader_parameter("u_time", fog_sim.time)
	composite_material.set_shader_parameter("u_view_mode", view_mode)
	composite_material.set_shader_parameter("u_dither", 1.0)
	composite_material.set_shader_parameter("u_perturb_time", fog_sim.perturb_time)


func _sync_fog_uniforms() -> void:
	var color: Color = params["fog_color"]
	fog_material.set_shader_parameter("u_max_height", float(params["height"]))
	fog_material.set_shader_parameter("u_density", float(params["density"]))
	fog_material.set_shader_parameter("u_extinction", float(params["extinction"]))
	fog_material.set_shader_parameter("u_detail_amount", float(params["detail"]))
	fog_material.set_shader_parameter("u_noise_scale", float(params["noise_scale"]))
	fog_material.set_shader_parameter("u_layer_mid_h", float(params["layer_mid_h"]))
	fog_material.set_shader_parameter("u_layer_top_h", float(params["layer_top_h"]))
	# 选中的颜色是低层雾色；高层固定 +0.055/+0.051（#AEB9B7 → #BCC6C4，L*74 → 79）。
	fog_material.set_shader_parameter("u_color_low", color)
	fog_material.set_shader_parameter("u_color_high", Color(
			minf(color.r + 0.055, 1.0), minf(color.g + 0.051, 1.0),
			minf(color.b + 0.051, 1.0)))
	fog_material.set_shader_parameter("u_color_lift", 0.0)
	fog_material.set_shader_parameter("u_sun_dir", Vector3(-0.40, 0.30, 0.86).normalized())
	fog_material.set_shader_parameter("u_sun_color", Color(0.949, 0.890, 0.788))
	fog_material.set_shader_parameter("u_sun_strength", 0.15)
	fog_material.set_shader_parameter("u_sun_phase", 5.0)
	fog_material.set_shader_parameter("u_lamp_color", Color(0.91, 0.79, 0.66))
	# T-20261203-005：0.10→0.12；火盆/车头灯在雾里留下可读的局部暖池。
	fog_material.set_shader_parameter("u_lamp_strength", 0.09)
	fog_material.set_shader_parameter("u_wind", Vector2(0.62, 0.18))
	# T-20261202-003 体积细节扰动（u_perturb_time 每帧在 _update_composite_uniforms 更新）。
	fog_material.set_shader_parameter("u_perturb", float(params["perturb"]))
	fog_material.set_shader_parameter("u_perturb_scale", float(params["perturb_scale"]))
	fog_material.set_shader_parameter("u_perturb_freq", float(params["perturb_freq"]))
	fog_material.set_shader_parameter("u_perturb_seed", float(params["perturb_seed"]))
	# 扰动场调试（view 8）参数；u_perturb_time 每帧在 _update_composite_uniforms 更新。
	composite_material.set_shader_parameter("u_perturb", float(params["perturb"]))
	composite_material.set_shader_parameter("u_perturb_scale", float(params["perturb_scale"]))
	composite_material.set_shader_parameter("u_perturb_freq", float(params["perturb_freq"]))
	composite_material.set_shader_parameter("u_gust", float(params["gust"]))
	composite_material.set_shader_parameter("u_perturb_seed", float(params["perturb_seed"]))
	composite_material.set_shader_parameter("u_world_origin", Vector2(-36.0, -36.0))
	composite_material.set_shader_parameter("u_world_size", 72.0)


func _apply_quality(level: int) -> void:
	params["quality"] = clampi(level, 0, 2)
	# T-015：中 24 步 / 高 24 步；T-20261203-002 把高档 688×387/24 → 672×378/22；
	# T-20261203-007（M）：场景 + 合成局部对比 taps 后，中档 640×360/24 在 Intel HD 6000
	# 实测 28.3 FPS/P95 40.7ms → 中 18 步 41.2fps/34.5ms；再收中 16 / 高 20 步，
	# 目标 P95 ≤33.3ms（Intel HD 6000，1280×720）。
	var size := Vector2i(640, 360)
	var steps := 16
	var detail := 1
	match int(params["quality"]):
		0:
			size = Vector2i(480, 270)
			steps = 12
			detail = 1
		2:
			size = Vector2i(672, 378)
			steps = 20
			detail = 2
	if composite_material != null:
		composite_material.set_shader_parameter("u_detail_taps",
				1.0 if int(params["quality"]) == 2 else 0.0)
	if fog_viewport != null:
		fog_viewport.size = size
		fog_rect.size = Vector2(size)
		fog_material.set_shader_parameter("u_resolution", Vector2(size))
	fog_material.set_shader_parameter("u_steps", steps)
	fog_material.set_shader_parameter("u_detail", detail)
	fog_sim.set_quality(int(params["quality"]))
	if hud != null:
		hud.sync_from_main()


func set_quality(level: int) -> void:
	_apply_quality(level)


func set_param(key: String, value: Variant) -> void:
	if not params.has(key):
		return
	match key:
		"height":
			params["height"] = clampf(float(value), 0.4, 6.0)
		"density":
			params["density"] = clampf(float(value), 0.10, 2.0)
		"noise_scale":
			params["noise_scale"] = clampf(float(value), 0.5, 3.5)
			fog_sim.set_param("noise_scale", params["noise_scale"])
		"interact_radius":
			params["interact_radius"] = clampf(float(value), 0.6, 6.0)
			fog_sim.set_param("interact_radius", params["interact_radius"])
		"recovery":
			params["recovery"] = clampf(float(value), 0.05, 1.5)
			fog_sim.set_param("recovery", params["recovery"])
		"wind":
			params["wind"] = clampf(float(value), 0.0, 1.2)
			fog_sim.set_param("wind", params["wind"])
		"extinction":
			params["extinction"] = clampf(float(value), 0.40, 1.80)
		"detail":
			params["detail"] = clampf(float(value), 0.0, 0.60)
		"momentum":
			params["momentum"] = clampf(float(value), 0.0, 3.0)
			fog_sim.set_param("momentum", params["momentum"])
		"street_gain":
			params["street_gain"] = clampf(float(value), 0.0, 2.0)
			fog_sim.set_param("street_gain", params["street_gain"])
		"strouhal":
			params["strouhal"] = clampf(float(value), 0.10, 0.80)
			fog_sim.set_param("strouhal", params["strouhal"])
		"turbulence":
			params["turbulence"] = clampf(float(value), 0.0, 1.5)
			fog_sim.set_param("turbulence", params["turbulence"])
		"refill":
			params["refill"] = clampf(float(value), 0.0, 1.5)
			fog_sim.set_param("refill", params["refill"])
		"disperse":
			params["disperse"] = clampf(float(value), 0.0, 2.0)
			fog_sim.set_param("disperse", params["disperse"])
		"compress":
			params["compress"] = clampf(float(value), 0.0, 2.0)
			fog_sim.set_param("compress", params["compress"])
		"layer_mid_h":
			params["layer_mid_h"] = clampf(float(value), 0.8, 3.2)
			fog_sim.set_param("layer_mid_h", params["layer_mid_h"])
			if float(params["layer_top_h"]) < float(params["layer_mid_h"]) + 0.4:
				params["layer_top_h"] = float(params["layer_mid_h"]) + 0.4
				fog_sim.set_param("layer_top_h", params["layer_top_h"])
		"layer_top_h":
			params["layer_top_h"] = clampf(float(value), float(params["layer_mid_h"]) + 0.4, 5.0)
			fog_sim.set_param("layer_top_h", params["layer_top_h"])
		"layer_mid_density":
			params["layer_mid_density"] = clampf(float(value), 0.20, 1.0)
			fog_sim.set_param("layer_mid_density", params["layer_mid_density"])
		"layer_top_density":
			params["layer_top_density"] = clampf(float(value), 0.06, 0.42)
			fog_sim.set_param("layer_top_density", params["layer_top_density"])
		"layer_interact":
			params["layer_interact"] = clampf(float(value), 0.0, 1.2)
			fog_sim.set_param("layer_interact", params["layer_interact"])
		"layer_noise":
			params["layer_noise"] = clampf(float(value), 0.4, 2.5)
			fog_sim.set_param("layer_noise", params["layer_noise"])
		"perturb":
			params["perturb"] = clampf(float(value), 0.0, 2.0)
			fog_sim.set_param("perturb", params["perturb"])
		"perturb_scale":
			params["perturb_scale"] = clampf(float(value), 0.4, 2.5)
			fog_sim.set_param("perturb_scale", params["perturb_scale"])
		"perturb_freq":
			params["perturb_freq"] = clampf(float(value), 0.0, 2.0)
			fog_sim.set_param("perturb_freq", params["perturb_freq"])
		"gust":
			params["gust"] = clampf(float(value), 0.0, 2.0)
			fog_sim.set_param("gust", params["gust"])
		"inject_rate":
			params["inject_rate"] = clampf(float(value), 0.0, 1.5)
			fog_sim.set_param("inject_rate", params["inject_rate"])
		"inject_life":
			params["inject_life"] = clampf(float(value), 1.0, 8.0)
			fog_sim.set_param("inject_life", params["inject_life"])
		"layer_perturb":
			params["layer_perturb"] = clampf(float(value), 0.0, 1.5)
			fog_sim.set_param("layer_perturb", params["layer_perturb"])
		"perturb_seed":
			params["perturb_seed"] = int(value)
			fog_sim.set_param("perturb_seed", params["perturb_seed"])
		_:
			params[key] = value
	_sync_fog_uniforms()


func set_fog_color(color: Color) -> void:
	params["fog_color"] = color
	_sync_fog_uniforms()
	if hud != null:
		hud.sync_from_main()


func get_params() -> Dictionary:
	return params.duplicate()


func get_state() -> Dictionary:
	return {
		"params": params.duplicate(),
		"paused": paused,
		"camera_mode": camera_mode,
		"view_mode": view_mode,
		"auto_demo": _auto_demo,
		"fog": fog_sim.get_state(),
	}


func get_render_state() -> Dictionary:
	var qnames := ["低", "中", "高"]
	var steps: int = [12, 24, 22][int(params["quality"])]
	var rt: Vector2i = [Vector2i(480, 270), Vector2i(640, 360), Vector2i(672, 378)][int(params["quality"])]
	var fs: Dictionary = fog_sim.get_state()
	return {
		"sim_res": "256²",
		"sim_hz": int(fog_sim.update_hz),
		"steps": steps,
		"rt": "%d×%d" % [rt.x, rt.y],
		"quality": qnames[int(params["quality"])],
		"vortices": int(fs.get("vortex_count", 0)),
		"perturb_vortices": int(fs.get("ambient_vortices", 0)),
		"perturb_paused": bool(fs.get("perturb_paused", false)),
	}


func toggle_pause() -> void:
	paused = not paused
	fog_sim.paused = paused


func is_paused() -> bool:
	return paused


func reset_fog() -> void:
	fog_sim.reset_fog()


func toggle_perturb_pause() -> bool:
	fog_sim.perturb_paused = not fog_sim.perturb_paused
	return fog_sim.perturb_paused


func is_perturb_paused() -> bool:
	return fog_sim.perturb_paused


func reroll_perturb_seed() -> int:
	var next := int(params["perturb_seed"]) + 7919
	if next > 2000000000:
		next = 20261202
	params["perturb_seed"] = next
	fog_sim.set_param("perturb_seed", next)
	return next


func cycle_view_mode() -> int:
	view_mode = (view_mode + 1) % 10
	return view_mode


func set_view_mode(mode: int) -> void:
	view_mode = clampi(mode, 0, 9)


func cycle_camera() -> int:
	camera_mode = camera_rig.cycle_mode()
	return camera_mode


func set_camera_mode(mode: int) -> void:
	# 0 第三人称 / 1 3-4 hero / 2 低机位 / 3 俯视 / 4 俯视近景（T-20261203-005）。
	camera_mode = clampi(mode, 0, 4)
	camera_rig.set_mode(camera_mode)


func set_ui_visible(v: bool) -> void:
	hud.set_ui_visible(v)


func set_panel_visible(v: bool) -> void:
	hud.set_panel_visible(v)


func get_hud() -> CanvasLayer:
	return hud


func get_player() -> Node3D:
	return player


func get_bots() -> Array:
	return bots


func get_fog_sim() -> Node:
	return fog_sim


func get_camera_rig() -> Node3D:
	return camera_rig


func set_player_pose(pos: Vector3, heading: float) -> void:
	player.position = Vector3(pos.x, 0.0, pos.z)
	player.heading = heading
	player.speed = 0.0
	player.rotation.y = heading
	camera_rig.update(0.0, true)


func set_auto_demo(enabled: bool) -> void:
	_auto_demo = enabled
	_auto_time = 0.0


func set_fixed_step(dt: float) -> void:
	_fixed_dt = maxf(dt, 0.0)


func set_scripted_drive(throttle: float, steer: float) -> void:
	_script_drive = true
	_script_throttle = throttle
	_script_steer = steer


func clear_scripted_drive() -> void:
	_script_drive = false
	_script_throttle = 0.0
	_script_steer = 0.0


func apply_fog_stir(world_pos: Vector3, direction: Vector3, strength: float) -> void:
	fog_sim.set_mouse_world(world_pos, direction * 4.5, clampf(strength, 0.2, 1.4),
			float(params["interact_radius"]) * 1.2)
	_stir_timer = 0.35


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
			if _dragging:
				var w = _pick_ground(event.position)
				if w != null:
					_mouse_world = w
					_last_mouse_world = w
					_mouse_strength = 0.0
			else:
				_mouse_strength = 0.0
				fog_sim.clear_mouse()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_C:
				cycle_camera()
			KEY_SPACE:
				toggle_pause()
				if hud != null:
					hud.sync_pause(paused)
			KEY_R:
				reset_fog()
			KEY_H:
				if hud != null:
					hud.set_panel_visible(not hud.is_panel_visible())
			KEY_1:
				_apply_quality(0)
			KEY_2:
				_apply_quality(1)
			KEY_3:
				_apply_quality(2)
			KEY_F1:
				cycle_view_mode()
				if hud != null:
					hud.sync_from_main()
