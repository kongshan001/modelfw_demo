class_name FogSim
extends Node
## 2.5D 平流雾仿真控制：两张 256×256 SubViewport 乒乓渲染 fog_sim.gdshader。
## 每帧只渲染目标视口（读取上一张），主合成的雾纹理始终取“上一帧已完成”的那张，
## 避免同帧读写反馈。CPU 侧维护车辆推力参数、旋涡生命周期与鼠标搅动。

const RES := 256
const WORLD_SIZE := 72.0
const WORLD_ORIGIN := Vector2(-36.0, -36.0)
const MOVER_LIMIT := 8
const VORTEX_LIMIT := 8
const VORTEX_LIFE := 2.6

var time := 0.0
var frame := 0
var paused := false
var quality := 1
var update_hz := 60.0

var noise_scale := 0.9
var wind_strength := 0.35
var recovery := 0.24
var interact_radius := 2.8

var _sim_a: SubViewport
var _sim_b: SubViewport
var _rect_a: ColorRect
var _rect_b: ColorRect
var _current := 0
var _pending := -1
var _seed_steps := 3
var _accum := 0.0
var _headless := false

var _movers := PackedVector4Array()
var _mover_vel := PackedVector4Array()
var _mover_count := 0
var _vortices: Array[Dictionary] = []
var _vortex_pack := PackedVector4Array()

var _mouse_uv := Vector2(0.5, 0.5)
var _mouse_vel := Vector2.ZERO
var _mouse_strength := 0.0
var _mouse_radius_uv := 0.04


func setup() -> void:
	_headless = DisplayServer.get_name() == "headless"
	_movers.resize(MOVER_LIMIT)
	_mover_vel.resize(MOVER_LIMIT)
	_vortex_pack.resize(VORTEX_LIMIT)
	_build_viewport(true)
	_build_viewport(false)


func _build_viewport(first: bool) -> void:
	var vp := SubViewport.new()
	vp.name = "FogSimA" if first else "FogSimB"
	vp.size = Vector2i(RES, RES)
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.msaa_2d = Viewport.MSAA_DISABLED
	# 关键（与雾体 RT 同源）：非 HDR 的 2D SubViewport 是 RGB10_A2，A 只有 2 bit。
	# A 通道现在存尾流记忆，必须用 HDR 2D 才能平滑衰减（否则 0.667 永不下降）。
	vp.use_hdr_2d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var rect := ColorRect.new()
	rect.name = "SimPass"
	rect.position = Vector2.ZERO
	rect.size = Vector2(RES, RES)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/fog_sim.gdshader")
	rect.material = mat
	vp.add_child(rect)
	if first:
		_sim_a = vp
		_rect_a = rect
	else:
		_sim_b = vp
		_rect_b = rect


func get_texture() -> ViewportTexture:
	return (_sim_a if _current == 0 else _sim_b).get_texture()


func get_state() -> Dictionary:
	return {
		"frame": frame,
		"time": time,
		"paused": paused,
		"quality": quality,
		"update_hz": update_hz,
		"noise_scale": noise_scale,
		"wind_strength": wind_strength,
		"recovery": recovery,
		"interact_radius": interact_radius,
		"vortex_count": _vortices.size(),
		"mover_count": _mover_count,
		"seed_steps": _seed_steps,
	}


func set_quality(level: int) -> void:
	quality = clampi(level, 0, 2)
	update_hz = 30.0 if quality == 0 else 60.0


func set_param(key: String, value: Variant) -> void:
	match key:
		"noise_scale":
			noise_scale = clampf(float(value), 0.3, 6.0)
		"wind":
			wind_strength = clampf(float(value), 0.0, 3.0)
		"recovery":
			recovery = clampf(float(value), 0.02, 4.0)
		"interact_radius":
			interact_radius = clampf(float(value), 0.2, 12.0)


func set_mouse_world(world_pos: Vector3, world_vel: Vector3, strength: float, radius_m: float) -> void:
	var uv := (Vector2(world_pos.x, world_pos.z) - WORLD_ORIGIN) / WORLD_SIZE
	_mouse_uv = uv.clamp(Vector2(0.005, 0.005), Vector2(0.995, 0.995))
	_mouse_vel = Vector2(world_vel.x, world_vel.z)
	_mouse_strength = clampf(strength, 0.0, 3.0)
	_mouse_radius_uv = clampf(radius_m, 0.2, 12.0) / WORLD_SIZE


func clear_mouse() -> void:
	_mouse_strength = 0.0
	_mouse_vel = Vector2.ZERO


func spawn_vortex(world_pos: Vector3, radius_m: float, strength: float) -> void:
	if _vortices.size() >= VORTEX_LIMIT:
		_vortices.pop_front()
	var uv := (Vector2(world_pos.x, world_pos.z) - WORLD_ORIGIN) / WORLD_SIZE
	_vortices.append({
		"uv": uv,
		"radius": clampf(radius_m, 0.3, 8.0) / WORLD_SIZE,
		"strength": clampf(strength, 0.0, 12.0),
		"age": 0.0,
		"life": VORTEX_LIFE,
	})


func reset_fog() -> void:
	_seed_steps = 4
	_accum = 0.0
	_vortices.clear()
	clear_mouse()


## 交互遮罩的参考衰减（与 fog_sim.gdshader 的 1 - smoothstep(0, radius, dist) 同口径），
## 供 smoke 直接验证“半径内推、半径外为 0”。
static func interaction_falloff(dist_m: float, radius_m: float) -> float:
	if radius_m <= 0.0:
		return 0.0
	var t := clampf(dist_m / radius_m, 0.0, 1.0)
	return 1.0 - t * t * (3.0 - 2.0 * t)


## 回弹模型参考：每帧按 clamp(rate*dt, 0, 1) 向基准密度混合。
static func relaxation_alpha(rate: float, dt: float) -> float:
	return clampf(rate * dt, 0.0, 1.0)


## 清薄目标：与 fog_sim.gdshader 的 1-0.72*(1-exp(-clear*0.9)) 同口径。
## 返回车下保留的密度比例（0.38–1.0），用于 smoke 校验“软暗槽不是黑洞”。
static func mover_keep_fraction(clear_sum: float) -> float:
	return 1.0 - 0.72 * (1.0 - exp(-clear_sum * 0.9))


func debug_update(dt: float) -> void:
	# 仅推进 CPU 侧状态（旋涡年龄、鼠标衰减），供 smoke 验证生命周期。
	_update_vortices(dt)


func step(dt: float, mover_list: Array) -> void:
	if paused:
		return
	_pack_movers(mover_list)
	_update_vortices(dt)
	time += dt
	_accum += dt
	var interval := 1.0 / maxf(update_hz, 1.0)
	if _accum + 0.00001 < interval:
		return
	var step_dt := minf(_accum, 0.05)
	_accum = 0.0
	_render_step(step_dt)


func _pack_movers(mover_list: Array) -> void:
	var n := mini(mover_list.size(), MOVER_LIMIT)
	_mover_count = n
	for i in n:
		var m: Dictionary = mover_list[i]
		var pos: Vector3 = m.get("position", Vector3.ZERO)
		var vel: Vector3 = m.get("velocity", Vector3.ZERO)
		var uv := (Vector2(pos.x, pos.z) - WORLD_ORIGIN) / WORLD_SIZE
		var radius: float = float(m.get("radius", 2.0))
		var strength: float = float(m.get("strength", 1.0))
		_movers[i] = Vector4(uv.x, uv.y, radius / WORLD_SIZE, strength)
		_mover_vel[i] = Vector4(vel.x, vel.z, 0.0, 0.0)
	for i in range(n, MOVER_LIMIT):
		_movers[i] = Vector4.ZERO
		_mover_vel[i] = Vector4.ZERO


func _update_vortices(dt: float) -> void:
	var i := 0
	while i < _vortices.size():
		var v: Dictionary = _vortices[i]
		v["age"] = float(v["age"]) + dt
		if float(v["age"]) >= float(v["life"]):
			_vortices.remove_at(i)
			continue
		i += 1
	_mouse_strength *= exp(-dt * 9.0)
	if _mouse_strength < 0.002:
		_mouse_strength = 0.0


func _pack_vortices() -> int:
	var n := _vortices.size()
	for i in n:
		var v: Dictionary = _vortices[i]
		var life_fade := 1.0 - clampf(float(v["age"]) / float(v["life"]), 0.0, 1.0)
		life_fade = pow(life_fade, 1.5)
		var uv: Vector2 = v["uv"]
		_vortex_pack[i] = Vector4(uv.x, uv.y, float(v["strength"]) * life_fade,
				float(v["radius"]) * (1.0 + 0.35 * (1.0 - life_fade)))
	return n


func _render_step(dt: float) -> void:
	if _pending >= 0:
		_current = _pending
		_pending = -1
	if _headless:
		# dummy renderer 无像素输出；仍交替乒乓索引以保持状态一致。
		_current = 1 - _current
		frame += 1
		if _seed_steps > 0:
			_seed_steps -= 1
		return
	var target := 1 - _current
	var vp := _sim_b if target == 1 else _sim_a
	var rect := _rect_b if target == 1 else _rect_a
	var mat: ShaderMaterial = rect.material
	mat.set_shader_parameter("u_prev", get_texture())
	mat.set_shader_parameter("u_seed", _seed_steps > 0)
	mat.set_shader_parameter("u_dt", dt)
	mat.set_shader_parameter("u_time", time)
	mat.set_shader_parameter("u_noise_scale", noise_scale)
	mat.set_shader_parameter("u_wind_strength", wind_strength)
	mat.set_shader_parameter("u_relax", recovery)
	mat.set_shader_parameter("u_movers", _movers)
	mat.set_shader_parameter("u_mover_vel", _mover_vel)
	mat.set_shader_parameter("u_mover_count", _mover_count)
	mat.set_shader_parameter("u_vortices", _vortex_pack)
	mat.set_shader_parameter("u_vortex_count", _pack_vortices())
	mat.set_shader_parameter("u_mouse", Vector4(_mouse_uv.x, _mouse_uv.y, _mouse_strength,
			_mouse_radius_uv))
	mat.set_shader_parameter("u_mouse_vel", _mouse_vel)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_pending = target
	frame += 1
	if _seed_steps > 0:
		_seed_steps -= 1
