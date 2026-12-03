class_name FogSim
extends Node
## 2.5D 平流雾仿真控制：两张 256×256 SubViewport 乒乓渲染 fog_sim.gdshader；
## 另有一对中/上层 256×256 乒乓渲染 fog_layer_sim.gdshader（B=中层 A=上层）。
## 每帧只渲染目标视口（读取上一张），主合成的雾纹理始终取“上一帧已完成”的那张，
## 避免同帧读写反馈。CPU 侧维护 mover 动量参数、Strouhal 涡街调度、旋涡生命周期与鼠标搅动。

const RES := 256
const WORLD_SIZE := 72.0
const WORLD_ORIGIN := Vector2(-36.0, -36.0)
const MOVER_LIMIT := 8
# T-20261202-002：18 涡池 / 4.5s 寿命，让 2/5/8 m/s 的活跃涡数形成 2/4/6 的严格递增。
const VORTEX_LIMIT := 18
const VORTEX_LIFE := 4.5
const STREET_LIFE := 4.5
# T-20261202-003：环境随机涡团单独限 4 个，避免挤占街道涡池。
const AMBIENT_LIMIT := 4
const WIND_BASE := Vector2(0.62, 0.18)

var time := 0.0
var frame := 0
var paused := false
var quality := 1
var update_hz := 60.0

var noise_scale := 0.9
var wind_strength := 0.35
var recovery := 0.30
var interact_radius := 2.8
# T-20261202-001 物理交互参数（见 docs/TECH.md §3.4）。
var momentum := 1.0
var street_gain := 1.0
var strouhal := 0.35
var turbulence := 0.45
var refill := 0.45
var continuity := 0.60
var pile := 1.0
# T-20261202-002 速度驱散 / 分层参数（见 docs/TECH.md §3.5）。
var disperse := 1.0
var compress := 1.0
var layer_mid_h := 1.9
var layer_top_h := 3.5
var layer_mid_density := 0.70
var layer_top_density := 0.28
var layer_interact := 1.0
var layer_noise := 1.0
# T-20261202-003 随机扰动参数（见 docs/TECH.md §3.6）。
var perturb := 1.0
var perturb_scale := 1.0
var perturb_freq := 1.0
var gust := 1.0
var inject_rate := 0.55
var inject_life := 3.5
var layer_perturb := 1.0
var perturb_seed := 20261202
var perturb_paused := false
var perturb_time := 0.0

var _sim_a: SubViewport
var _sim_b: SubViewport
var _rect_a: ColorRect
var _rect_b: ColorRect
var _current := 0
var _pending := -1
var _layer_a: SubViewport
var _layer_b: SubViewport
var _rect_la: ColorRect
var _rect_lb: ColorRect
var _layer_current := 0
var _layer_pending := -1
var _seed_steps := 3
var _accum := 0.0
var _headless := false

var _movers := PackedVector4Array()
var _mover_vel := PackedVector4Array()
var _mover_yaw := PackedFloat32Array()
var _mover_count := 0
var _street_phase := PackedFloat32Array()
var _street_side := PackedInt32Array()
var _vortices: Array[Dictionary] = []
var _vortex_pack := PackedVector4Array()

var _mouse_uv := Vector2(0.5, 0.5)
var _mouse_vel := Vector2.ZERO
var _mouse_strength := 0.0
var _mouse_radius_uv := 0.04

# T-20261202-003：确定性的环境涡团注入（两套同步仿真同 seed 时保持一致）。
var _ambient_rng := RandomNumberGenerator.new()
var _ambient_timer := 0.0
var _ambient_spawned := 0


func setup() -> void:
	_headless = DisplayServer.get_name() == "headless"
	_movers.resize(MOVER_LIMIT)
	_mover_vel.resize(MOVER_LIMIT)
	_mover_yaw.resize(MOVER_LIMIT)
	_mover_yaw.fill(0.0)
	_street_phase.resize(MOVER_LIMIT)
	# 半相位起步：车辆启动后约半个 shedding 周期就出现第一对涡，中速即可读出结构。
	_street_phase.fill(0.5)
	_street_side.resize(MOVER_LIMIT)
	_street_side.fill(1)
	_vortex_pack.resize(VORTEX_LIMIT)
	_ambient_rng.seed = perturb_seed
	_build_viewport(true)
	_build_viewport(false)
	_build_layer_viewport(true)
	_build_layer_viewport(false)


func _build_viewport(first: bool) -> void:
	var vp := SubViewport.new()
	vp.name = "FogSimA" if first else "FogSimB"
	vp.size = Vector2i(RES, RES)
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.msaa_2d = Viewport.MSAA_DISABLED
	# 关键（与雾体 RT 同源）：非 HDR 的 2D SubViewport 是 RGB10_A2，A 只有 2 bit。
	# A 通道现在存尾流卷吸年龄，必须用 HDR 2D 才能平滑衰减（否则 0.667 永不下降）。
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


func _build_layer_viewport(first: bool) -> void:
	# 中层/上层密度共用一张 RGBA16F：B = 中层，A = 上层（TECH §3.5.2）。
	var vp := SubViewport.new()
	vp.name = "FogLayerA" if first else "FogLayerB"
	vp.size = Vector2i(RES, RES)
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.msaa_2d = Viewport.MSAA_DISABLED
	vp.use_hdr_2d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var rect := ColorRect.new()
	rect.name = "LayerPass"
	rect.position = Vector2.ZERO
	rect.size = Vector2(RES, RES)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/fog_layer_sim.gdshader")
	rect.material = mat
	vp.add_child(rect)
	if first:
		_layer_a = vp
		_rect_la = rect
	else:
		_layer_b = vp
		_rect_lb = rect


func get_texture() -> ViewportTexture:
	return (_sim_a if _current == 0 else _sim_b).get_texture()


func get_layer_texture() -> ViewportTexture:
	return (_layer_a if _layer_current == 0 else _layer_b).get_texture()


func get_state() -> Dictionary:
	var street := 0
	var ambient := 0
	for v in _vortices:
		var src := String(v.get("source", ""))
		if src.begins_with("street"):
			street += 1
		elif src == "ambient":
			ambient += 1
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
		"momentum": momentum,
		"street_gain": street_gain,
		"strouhal": strouhal,
		"turbulence": turbulence,
		"refill": refill,
		"disperse": disperse,
		"compress": compress,
		"layer_mid_h": layer_mid_h,
		"layer_top_h": layer_top_h,
		"layer_mid_density": layer_mid_density,
		"layer_top_density": layer_top_density,
		"layer_interact": layer_interact,
		"layer_noise": layer_noise,
		"layer_count": 3,
		"perturb": perturb,
		"perturb_scale": perturb_scale,
		"perturb_freq": perturb_freq,
		"gust": gust,
		"inject_rate": inject_rate,
		"inject_life": inject_life,
		"layer_perturb": layer_perturb,
		"perturb_seed": perturb_seed,
		"perturb_paused": perturb_paused,
		"perturb_time": perturb_time,
		"ambient_vortices": ambient,
		"ambient_spawned": _ambient_spawned,
		"vortex_count": _vortices.size(),
		"street_vortices": street,
		"vortex_limit": VORTEX_LIMIT,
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
		"momentum":
			momentum = clampf(float(value), 0.0, 3.0)
		"street_gain":
			street_gain = clampf(float(value), 0.0, 2.0)
		"strouhal":
			strouhal = clampf(float(value), 0.10, 0.80)
		"turbulence":
			turbulence = clampf(float(value), 0.0, 1.5)
		"refill":
			refill = clampf(float(value), 0.0, 1.5)
		"disperse":
			disperse = clampf(float(value), 0.0, 2.0)
		"compress":
			compress = clampf(float(value), 0.0, 2.0)
		"layer_mid_h":
			layer_mid_h = clampf(float(value), 0.8, 3.2)
			layer_top_h = maxf(layer_top_h, layer_mid_h + 0.4)
		"layer_top_h":
			layer_top_h = clampf(float(value), layer_mid_h + 0.4, 5.0)
		"layer_mid_density":
			layer_mid_density = clampf(float(value), 0.20, 1.0)
		"layer_top_density":
			layer_top_density = clampf(float(value), 0.06, 0.42)
		"layer_interact":
			layer_interact = clampf(float(value), 0.0, 1.2)
		"layer_noise":
			layer_noise = clampf(float(value), 0.4, 2.5)
		"perturb":
			perturb = clampf(float(value), 0.0, 2.0)
		"perturb_scale":
			perturb_scale = clampf(float(value), 0.4, 2.5)
		"perturb_freq":
			perturb_freq = clampf(float(value), 0.0, 2.0)
		"gust":
			gust = clampf(float(value), 0.0, 2.0)
		"inject_rate":
			inject_rate = clampf(float(value), 0.0, 1.5)
		"inject_life":
			inject_life = clampf(float(value), 1.0, 8.0)
		"layer_perturb":
			layer_perturb = clampf(float(value), 0.0, 1.5)
		"perturb_seed":
			perturb_seed = int(value)
			_ambient_rng.seed = perturb_seed
			_ambient_timer = 0.0
			# 只清旧种子的环境涡团；街道涡（车/机器人）保持连续。
			var keep: Array[Dictionary] = []
			for v in _vortices:
				if String(v.get("source", "")) != "ambient":
					keep.append(v)
			_vortices = keep
		"perturb_paused":
			perturb_paused = bool(value)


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
	var uv := (Vector2(world_pos.x, world_pos.z) - WORLD_ORIGIN) / WORLD_SIZE
	_add_vortex(uv, radius_m, strength, Vector2.ZERO, VORTEX_LIFE, "manual")


func _add_vortex(uv: Vector2, radius_m: float, strength: float, drift: Vector2,
		life: float, source: String) -> void:
	if _vortices.size() >= VORTEX_LIMIT:
		# 先淘汰最旧的环境涡团，避免随机扰动挤掉街道涡的 2/4/6 单调性。
		var removed := false
		for j in _vortices.size():
			if String(_vortices[j].get("source", "")) == "ambient":
				_vortices.remove_at(j)
				removed = true
				break
		if not removed:
			_vortices.pop_front()
	_vortices.append({
		"uv": uv.clamp(Vector2(0.005, 0.005), Vector2(0.995, 0.995)),
		"radius": clampf(radius_m, 0.3, 8.0) / WORLD_SIZE,
		"strength": clampf(strength, -12.0, 12.0),
		"age": 0.0,
		"life": maxf(life, 0.2),
		"drift": drift,
		"source": source,
	})


func reset_fog() -> void:
	_seed_steps = 4
	_accum = 0.0
	_vortices.clear()
	clear_mouse()
	# 随机扰动复位：同 seed 的同步参考场（探针）会得到完全相同的注入序列。
	_ambient_rng.seed = perturb_seed
	_ambient_timer = 0.0
	_ambient_spawned = 0
	# T-20261203-007（M）：重置也归零风/基准漂移时钟，保证尾流段与探针的
	# 环境雾相位可复现（此前只清 perturb_time，尾流 ΔL* 随场景总时长漂移）。
	time = 0.0
	perturb_time = 0.0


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


## 固体排除封顶：与 fog_sim.gdshader 的 keep = 1-0.72*(1-exp(-clear*0.9)) 同口径。
## 返回车身内允许保留的密度比例（0.38–1.0），用于 smoke 校验“软暗槽不是黑洞”。
static func mover_keep_fraction(clear_sum: float) -> float:
	return 1.0 - 0.72 * (1.0 - exp(-clear_sum * 0.9))


## Strouhal 涡街频率：f = St·U/D（Hz），夹在 0.05–2.0。
static func strouhal_frequency(speed: float, diameter: float, st: float) -> float:
	return clampf(st * absf(speed) / maxf(diameter, 0.05), 0.05, 2.0)


## 涡街强度：Γ ∝ U·D，再乘强度档位；与速度单调。
static func street_strength(speed: float, diameter: float, gain: float) -> float:
	return clampf(absf(speed) * maxf(diameter, 0.1) * 0.16, 0.4, 6.0) * maxf(gain, 0.0)


## 尾流卷吸亏损下限：wake=1 时最多保留 95% 密度（M 的浅长尾；探针阈值按 4% 重标）。
## T-20261203-002：S 用 37% 亏损 + 1.65× levels 证明尾流可读（ΔL* −21）；
## T-20261203-005（M）：tone 回调后按目标 −5…−8 重定标为 45% 亏损；
## T-20261203-007（M 续跑）：新覆盖/密度分布下 45% 亏损仍过冲 −20 L*，收回 15%，涡核 0.65→0.30，
## 尾流的“形”交给 band 宽度/涡街/冷影，而不是继续挖深密度坑。
static func wake_deficit_floor(wake: float) -> float:
	return 1.0 - 0.05 * clampf(wake, 0.0, 1.0)


func debug_update(dt: float) -> void:
	# 仅推进 CPU 侧状态（旋涡年龄/漂移、鼠标衰减），供 smoke 验证生命周期。
	_update_vortices(dt)


func step(dt: float, mover_list: Array) -> void:
	if paused:
		return
	_pack_movers(mover_list, dt)
	_update_vortices(dt)
	_update_street(dt)
	_update_perturb(dt)
	time += dt
	_accum += dt
	var interval := 1.0 / maxf(update_hz, 1.0)
	if _accum + 0.00001 < interval:
		return
	var step_dt := minf(_accum, 0.05)
	_accum = 0.0
	_render_step(step_dt)


func _pack_movers(mover_list: Array, dt: float) -> void:
	var n := mini(mover_list.size(), MOVER_LIMIT)
	_mover_count = n
	for i in n:
		var m: Dictionary = mover_list[i]
		var pos: Vector3 = m.get("position", Vector3.ZERO)
		var vel: Vector3 = m.get("velocity", Vector3.ZERO)
		var uv := (Vector2(pos.x, pos.z) - WORLD_ORIGIN) / WORLD_SIZE
		var radius: float = float(m.get("radius", 2.0))
		var strength: float = float(m.get("strength", 1.0))
		var prev := _mover_vel[i]
		var prev2 := Vector2(prev.x, prev.y)
		var vel2 := Vector2(vel.x, vel.z)
		var spd := vel2.length()
		if spd > 0.3 and prev2.length() > 0.3:
			var cross := prev2.x * vel2.y - prev2.y * vel2.x
			var sin_turn := cross / maxf(spd * spd, 0.001)
			_mover_yaw[i] = clampf(sin_turn / maxf(dt, 0.005) * 0.60, -1.0, 1.0)
		else:
			_mover_yaw[i] = 0.0
		_movers[i] = Vector4(uv.x, uv.y, radius / WORLD_SIZE, strength)
		_mover_vel[i] = Vector4(vel.x, vel.z, 0.0, 0.0)
	for i in range(n, MOVER_LIMIT):
		_movers[i] = Vector4.ZERO
		_mover_vel[i] = Vector4.ZERO
		_mover_yaw[i] = 0.0


## Strouhal 涡街：每台 mover 独立相位，按 f=St·U/D 在两侧/后方注入交替符号涡量。
func _update_street(dt: float) -> void:
	if street_gain <= 0.0:
		return
	for i in _mover_count:
		var vel2 := Vector2(_mover_vel[i].x, _mover_vel[i].y)
		var speed := vel2.length()
		var radius_m := _movers[i].z * WORLD_SIZE
		if speed < 0.5 or radius_m < 0.2:
			continue
		var diameter := maxf(radius_m * 1.5, 0.9)
		var f := strouhal_frequency(speed, diameter, strouhal)
		_street_phase[i] += dt * f
		var guard := 0
		while _street_phase[i] >= 1.0 and guard < 4:
			_street_phase[i] -= 1.0
			guard += 1
			_shed_pair(i, speed, diameter, vel2)


func _shed_pair(index: int, speed: float, diameter: float, vel2: Vector2) -> void:
	var dir := vel2 / maxf(speed, 0.001)
	var side := Vector2(-dir.y, dir.x)
	var radius_m := maxf(_movers[index].z * WORLD_SIZE, 0.3)
	var w := clampf(_movers[index].w, 0.2, 1.4)
	var base := street_strength(speed, diameter, street_gain) * w
	var yaw := _mover_yaw[index]
	var sign := float(_street_side[index])
	_street_side[index] = -_street_side[index]
	# 转向不对称：外侧强度高、内侧低（±40%），符号仍按周期交替。
	var left := base * clampf(1.0 - 0.60 * yaw, 0.35, 1.65)
	var right := base * clampf(1.0 + 0.60 * yaw, 0.35, 1.65)
	var center := Vector2(_movers[index].x, _movers[index].y)
	# 涡核放在固体排除半径之外（1.0R），密度卷动才不会被车身封顶抹平。
	var offset_side := side * (radius_m * 1.00 / WORLD_SIZE)
	var offset_rear := -dir * (radius_m * 0.55 / WORLD_SIZE)
	var drift := vel2 * 0.35 + WIND_BASE * (wind_strength * 0.30)
	_add_vortex(center + offset_side + offset_rear, radius_m * 0.62, sign * left,
			drift, STREET_LIFE, "street_left")
	_add_vortex(center - offset_side + offset_rear, radius_m * 0.62, -sign * right,
			drift, STREET_LIFE, "street_right")


## 随机扰动时钟 + 环境涡团注入（T-20261202-003）。暂停或强度为 0 时冻结。
func _update_perturb(dt: float) -> void:
	if perturb_paused or perturb <= 0.001:
		return
	perturb_time += dt
	_ambient_timer += dt * inject_rate * perturb
	while _ambient_timer >= 1.0:
		_ambient_timer -= 1.0
		_spawn_ambient_vortex()


## 环境涡团：随机位置/符号/半径/寿命，强度小于街道涡；限 4 个活跃。
func _spawn_ambient_vortex() -> void:
	var ambient_count := 0
	var oldest := -1
	for i in _vortices.size():
		if String(_vortices[i].get("source", "")) == "ambient":
			ambient_count += 1
			if oldest < 0:
				oldest = i
	if ambient_count >= AMBIENT_LIMIT and oldest >= 0:
		_vortices.remove_at(oldest)
	var uv := Vector2(_ambient_rng.randf_range(0.06, 0.94),
			_ambient_rng.randf_range(0.06, 0.94))
	var sign := 1.0 if _ambient_rng.randf() > 0.5 else -1.0
	var radius_m := _ambient_rng.randf_range(1.4, 3.6)
	var strength := _ambient_rng.randf_range(0.9, 2.6) * perturb
	var life := inject_life * _ambient_rng.randf_range(0.7, 1.3)
	var drift := WIND_BASE * (wind_strength * 0.35) + Vector2(
			_ambient_rng.randf_range(-0.06, 0.06),
			_ambient_rng.randf_range(-0.06, 0.06))
	_add_vortex(uv, radius_m, sign * strength, drift, life, "ambient")
	_ambient_spawned += 1


func _update_vortices(dt: float) -> void:
	var i := 0
	while i < _vortices.size():
		var v: Dictionary = _vortices[i]
		v["age"] = float(v["age"]) + dt
		if float(v["age"]) >= float(v["life"]):
			_vortices.remove_at(i)
			continue
		var uv: Vector2 = v["uv"]
		var drift: Vector2 = v.get("drift", Vector2.ZERO)
		v["uv"] = (uv + drift * dt / WORLD_SIZE).clamp(
				Vector2(0.005, 0.005), Vector2(0.995, 0.995))
		v["drift"] = drift * exp(-0.6 * dt)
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
		# 环境涡团用负半径编码（shader 里 abs() 取半径）：其切向力保留，
		# 直接密度核/外环/卷吸只留 15%，避免随机涡团改变 T-002 车下保留率。
		var radius_sign := -1.0 if String(v.get("source", "")) == "ambient" else 1.0
		_vortex_pack[i] = Vector4(uv.x, uv.y, float(v["strength"]) * life_fade,
				float(v["radius"]) * (1.0 + 0.35 * (1.0 - life_fade)) * radius_sign)
	return n


func _render_step(dt: float) -> void:
	if _pending >= 0:
		_current = _pending
		_pending = -1
	if _layer_pending >= 0:
		_layer_current = _layer_pending
		_layer_pending = -1
	if _headless:
		# dummy renderer 无像素输出；仍交替乒乓索引以保持状态一致。
		_current = 1 - _current
		_layer_current = 1 - _layer_current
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
	mat.set_shader_parameter("u_momentum", momentum)
	mat.set_shader_parameter("u_disperse", disperse)
	mat.set_shader_parameter("u_compress", compress)
	# T-20261203-007（M 续跑）：S 0.37 → T-005 0.45 → M 实测 −20 L*，收回 0.15
	#（保留 ≥85%），目标 5 m/s ΔL* −5…−8。
	mat.set_shader_parameter("u_wake_floor", 0.05)
	mat.set_shader_parameter("u_perturb", perturb)
	mat.set_shader_parameter("u_perturb_scale", perturb_scale)
	mat.set_shader_parameter("u_perturb_freq", perturb_freq)
	mat.set_shader_parameter("u_gust", gust)
	mat.set_shader_parameter("u_perturb_time", perturb_time)
	mat.set_shader_parameter("u_perturb_seed", float(perturb_seed))
	# 低质量档降湍流/涡街步数（核心动量与密度响应不砍）。
	var turb := turbulence * (0.0 if quality == 0 else 1.0)
	mat.set_shader_parameter("u_turbulence", turb)
	mat.set_shader_parameter("u_diffuse", refill)
	mat.set_shader_parameter("u_continuity", continuity)
	mat.set_shader_parameter("u_pile", pile)
	mat.set_shader_parameter("u_movers", _movers)
	mat.set_shader_parameter("u_mover_vel", _mover_vel)
	mat.set_shader_parameter("u_mover_count", _mover_count)
	var vortex_cap := 10 if quality == 0 else VORTEX_LIMIT
	mat.set_shader_parameter("u_vortices", _vortex_pack)
	mat.set_shader_parameter("u_vortex_count", mini(_pack_vortices(), vortex_cap))
	mat.set_shader_parameter("u_mouse", Vector4(_mouse_uv.x, _mouse_uv.y, _mouse_strength,
			_mouse_radius_uv))
	mat.set_shader_parameter("u_mouse_vel", _mouse_vel)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_pending = target

	# 中层/上层：读取主仿真的上一帧速度场（当前纹理，不是本步写入目标）。
	var layer_target := 1 - _layer_current
	var layer_vp := _layer_b if layer_target == 1 else _layer_a
	var layer_rect := _rect_lb if layer_target == 1 else _rect_la
	var layer_mat: ShaderMaterial = layer_rect.material
	layer_mat.set_shader_parameter("u_prev", get_layer_texture())
	layer_mat.set_shader_parameter("u_vel_tex", get_texture())
	layer_mat.set_shader_parameter("u_seed", _seed_steps > 0)
	layer_mat.set_shader_parameter("u_dt", dt)
	layer_mat.set_shader_parameter("u_time", time)
	layer_mat.set_shader_parameter("u_noise_scale", noise_scale)
	layer_mat.set_shader_parameter("u_wind_strength", wind_strength)
	layer_mat.set_shader_parameter("u_relax", recovery)
	layer_mat.set_shader_parameter("u_mid_density", layer_mid_density)
	layer_mat.set_shader_parameter("u_top_density", layer_top_density)
	layer_mat.set_shader_parameter("u_mid_interact", layer_interact * 0.55)
	layer_mat.set_shader_parameter("u_top_interact", layer_interact * 0.18)
	layer_mat.set_shader_parameter("u_layer_noise", layer_noise)
	layer_mat.set_shader_parameter("u_disperse", disperse)
	layer_mat.set_shader_parameter("u_perturb", perturb)
	layer_mat.set_shader_parameter("u_perturb_scale", perturb_scale)
	layer_mat.set_shader_parameter("u_perturb_freq", perturb_freq)
	layer_mat.set_shader_parameter("u_perturb_time", perturb_time)
	layer_mat.set_shader_parameter("u_perturb_seed", float(perturb_seed))
	layer_mat.set_shader_parameter("u_layer_perturb", layer_perturb)
	layer_mat.set_shader_parameter("u_movers", _movers)
	layer_mat.set_shader_parameter("u_mover_vel", _mover_vel)
	layer_mat.set_shader_parameter("u_mover_count", _mover_count)
	layer_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_layer_pending = layer_target

	frame += 1
	if _seed_steps > 0:
		_seed_steps -= 1
