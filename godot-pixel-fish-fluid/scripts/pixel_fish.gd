extends RefCounted

# 单条像素鱼的逻辑（纯 RefCounted，无 Node，便于 headless smoke）。
# 器官：7 节脊柱链 + 沿身体传播的正弦行波 + 转向 C 弯 + 鱼群 boids + 食物/惊吓/避障。
# 侧视剪影 360°：背鳍恒朝屏幕上方；接近竖直游动时体宽收窄（0.54x）；左右朝向时行波镜像。
# 参考视频 BV1gTkkzoEE7 只用于抽象机制研究；本实现为原创。

const BODY_N := 7
const SEG_LEN := 5.4
# 半宽（世界像素），从头到尾收细。
const HALF_WIDTHS := [4.2, 5.2, 4.8, 4.0, 3.1, 2.2, 1.4]

var pos := Vector2.ZERO
var vel := Vector2.ZERO
var move_vel := Vector2.ZERO
var heading := 0.0
var phase := 0.0
var palette := 0
var state := "glide"
var age := 0.0
var facing := 1.0
var width_scale := 1.0
var speed_now := 0.0
var turn_rate := 0.0
var noise_phase := 0.0
var spine := PackedVector2Array()
var draw_spine := PackedVector2Array()
var seg_dirs := PackedVector2Array()


func setup(p: Vector2, angle: float, pal: int, seed_v: float) -> void:
	pos = p
	heading = angle
	vel = Vector2.from_angle(angle) * 18.0
	move_vel = vel
	palette = pal
	noise_phase = seed_v * TAU
	phase = seed_v * 10.0
	age = seed_v * 3.0
	spine.resize(BODY_N)
	draw_spine.resize(BODY_N)
	seg_dirs.resize(BODY_N)
	var back := Vector2.from_angle(angle + PI)
	for i in range(BODY_N):
		seg_dirs[i] = back
		spine[i] = p + back * SEG_LEN * float(i)
		draw_spine[i] = spine[i]


func update(dt: float, env: Dictionary) -> void:
	dt = clampf(dt, 0.0001, 0.05)
	age += dt
	var params: Dictionary = env["params"]
	var others: Array = env["fish"]
	var rocks: Array = env["rocks"]
	var food_list: Array = env["food"]
	var bounds: Rect2 = env["bounds"]
	var fluid: RefCounted = env.get("fluid")
	var base_speed: float = float(params["speed"])

	var flow := Vector2.ZERO
	if fluid != null:
		flow = fluid.sample_velocity(pos)

	# --- boids：分离 / 对齐 / 聚合 ---
	var steer := Vector2.ZERO
	var sep := Vector2.ZERO
	var ali := Vector2.ZERO
	var coh := Vector2.ZERO
	var ali_n := 0
	var coh_n := 0
	for other in others:
		if other == self:
			continue
		var d: Vector2 = pos - other.pos
		var dist := d.length()
		if dist < 0.001:
			d = Vector2.from_angle(noise_phase + age)
			dist = 0.001
		if dist < 18.0:
			sep += d / dist * (1.0 - dist / 18.0)
		if dist < 64.0:
			ali += other.vel
			ali_n += 1
		if dist < 96.0:
			coh += other.pos
			coh_n += 1
	steer += sep * 2.6
	if ali_n > 0:
		steer += (ali / float(ali_n) - vel) * 0.06
	if coh_n > 0:
		steer += (coh / float(coh_n) - pos) * 0.012

	# --- 池壁与石头避障 ---
	var margin := 24.0
	var left := bounds.position.x + margin
	var right := bounds.end.x - margin
	var top := bounds.position.y + margin
	var bottom := bounds.end.y - margin
	if pos.x < left:
		steer.x += (left - pos.x) / margin * 3.4
	elif pos.x > right:
		steer.x -= (pos.x - right) / margin * 3.4
	if pos.y < top:
		steer.y += (top - pos.y) / margin * 3.4
	elif pos.y > bottom:
		steer.y -= (pos.y - bottom) / margin * 3.4
	for rock in rocks:
		var rp: Vector2 = rock["pos"]
		var rr: float = float(rock["radius"]) + 15.0
		var rd: Vector2 = pos - rp
		var rdist := rd.length()
		if rdist < rr:
			steer += rd / maxf(rdist, 0.001) * (1.0 - rdist / rr) * 7.0

	# --- 惊吓 ---
	var scare_ttl: float = float(env["scare_ttl"])
	var scare_pos: Vector2 = env["scare_pos"]
	var scared := false
	if scare_ttl > 0.0:
		var sd: Vector2 = pos - scare_pos
		var sdist := sd.length()
		if sdist < 210.0:
			scared = true
			steer += sd / maxf(sdist, 0.001) * (1.0 - sdist / 210.0) * 9.0

	# --- 食物 ---
	var food_target := Vector2.ZERO
	var has_food := false
	var best := 250.0
	for f in food_list:
		if f.get("eaten", false):
			continue
		var fp: Vector2 = f["pos"]
		var fd: Vector2 = fp - pos
		var fdist := fd.length()
		if fdist < best:
			best = fdist
			food_target = fp
			has_food = true
	if has_food:
		steer += (food_target - pos).normalized() * 3.2
		if best < 70.0:
			scared = false

	# --- 三态：悬停 / 滑行 / 冲刺 + 惊吓 ---
	if scared:
		state = "flee"
	elif has_food:
		state = "dart"
	elif speed_now < base_speed * 0.35:
		state = "hover"
	else:
		state = "glide"
	var target_speed := base_speed
	if state == "dart":
		target_speed = base_speed * 2.1
	elif state == "flee":
		target_speed = base_speed * 2.5
	elif state == "hover":
		target_speed = base_speed * 0.22

	# --- 巡航推力 + 轻微游荡，避免原地打转/完全直线 ---
	steer += Vector2.from_angle(heading) * 1.4
	steer += Vector2.from_angle(heading + PI * 0.5) * sin(age * 0.8 + noise_phase) * 0.45
	# 侧视像素鱼偏好水平巡游；竖直只作为转向过渡（对应参考的 0.54x 收窄）
	steer.x += 0.45 * (1.0 if cos(heading) >= 0.0 else -1.0)

	if steer.length() < 0.15:
		steer = vel.normalized() if vel.length() > 0.1 else Vector2.from_angle(heading)
	var desired := steer.normalized() * target_speed
	var response := 2.8 if scared else 1.8
	vel = vel.lerp(desired, 1.0 - exp(-response * dt))

	# 速度场参与位置与朝向：鱼头顺着「自身速度 + 局部水流」
	move_vel = vel + flow * 0.30
	if move_vel.length() > 95.0:
		move_vel = move_vel.normalized() * 95.0
	pos += move_vel * dt
	pos.x = clampf(pos.x, bounds.position.x + 10.0, bounds.end.x - 10.0)
	pos.y = clampf(pos.y, bounds.position.y + 10.0, bounds.end.y - 6.0)

	var look := move_vel if move_vel.length() > 2.0 else vel
	if look.length() > 1.0:
		var want := look.angle()
		var diff := angle_difference(heading, want)
		var step := clampf(diff, -2.4 * dt, 2.4 * dt)
		heading = wrapf(heading + step, -PI, PI)
		turn_rate = lerpf(turn_rate, diff / maxf(dt, 0.001), 1.0 - exp(-10.0 * dt))
	else:
		turn_rate = lerpf(turn_rate, 0.0, 1.0 - exp(-6.0 * dt))
	speed_now = move_vel.length()

	# --- 脊柱链：方向从头部向尾部传播滞后 ---
	facing = 1.0 if cos(heading) >= 0.0 else -1.0
	width_scale = lerpf(0.66, 1.0, smoothstep(0.0, 0.44, absf(cos(heading))))
	seg_dirs[0] = Vector2.from_angle(heading + PI)
	var follow := 1.0 - exp(-9.0 * dt)
	for i in range(1, BODY_N):
		var d := seg_dirs[i].lerp(seg_dirs[i - 1], follow)
		if d.length_squared() < 0.0001:
			d = seg_dirs[i - 1]
		seg_dirs[i] = d.normalized()
	spine[0] = pos
	for i in range(1, BODY_N):
		spine[i] = spine[i - 1] + seg_dirs[i] * SEG_LEN

	# --- 正弦行波（尾重）+ 转向 C 弯 ---
	var wave_len := maxf(float(params["wavelength"]), 12.0)
	var k := TAU * SEG_LEN / wave_len
	var speed_ratio := clampf(speed_now / maxf(base_speed * 2.2, 1.0), 0.0, 1.0)
	var amp := float(params["amplitude"]) * (0.30 + 0.70 * speed_ratio)
	var tail_hz := lerpf(4.6, 11.0, speed_ratio)
	phase = fmod(phase + TAU * tail_hz * dt, TAU)
	var bend := clampf(turn_rate * 0.32, -1.0, 1.0)
	for i in range(BODY_N):
		var s := float(i) / float(BODY_N - 1)
		var lateral := sin(phase - i * k) * amp * pow(s, 1.35)
		var curve := bend * 7.5 * (2.2 * pow(s - 0.45, 2.0) - 0.20) * smoothstep(0.0, 0.3, s)
		draw_spine[i] = spine[i] + seg_dirs[i].orthogonal() * ((lateral + curve) * facing)


func half_width(i: int) -> float:
	return float(HALF_WIDTHS[clampi(i, 0, BODY_N - 1)]) * width_scale
