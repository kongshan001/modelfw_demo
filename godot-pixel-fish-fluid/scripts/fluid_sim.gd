extends RefCounted

# 2D 网格流体：半拉格朗日平流 + 涡量约束 + 粘性扩散 + 阻力 + 染料。
# 网格 64×36（每格 10 世界像素，世界 640×360），CPU 每 1/30 s 步进一次。
# 速度单位：世界像素/秒；curl 单位 1/s。绘制纹理 RG = 速度，B = 涡量，A = 染料。
# 热点循环全部内联（无逐格函数调用），环境流预计算；headless 30Hz 步进 < 10ms 量级。

const NX := 64
const NY := 36
const CELL := 10.0
const VMAX := 90.0
const CURL_MAX := 6.0
const SIM_HZ := 30.0

var u := PackedFloat32Array()
var v := PackedFloat32Array()
var u_prev := PackedFloat32Array()
var v_prev := PackedFloat32Array()
var curl := PackedFloat32Array()
var dye := PackedFloat32Array()
var dye_prev := PackedFloat32Array()
var blocked := PackedByteArray()
var ambient_u := PackedFloat32Array()
var ambient_v := PackedFloat32Array()

var viscosity := 0.18
var vorticity := 0.45
var drag := 0.30
var ambient := 1.0
var time := 0.0
var steps := 0
var last_step_ms := 0.0
var texture: ImageTexture
var _image: Image
var _bytes := PackedByteArray()
var _obstacles: Array[Dictionary] = []


func _init() -> void:
	setup()


func setup() -> void:
	var n := NX * NY
	u.resize(n)
	v.resize(n)
	u_prev.resize(n)
	v_prev.resize(n)
	curl.resize(n)
	dye.resize(n)
	dye_prev.resize(n)
	blocked.resize(n)
	ambient_u.resize(n)
	ambient_v.resize(n)
	for i in range(n):
		u[i] = 0.0
		v[i] = 0.0
		u_prev[i] = 0.0
		v_prev[i] = 0.0
		curl[i] = 0.0
		dye[i] = 0.0
		dye_prev[i] = 0.0
		blocked[i] = 0
	_bytes.resize(n * 4)
	_image = Image.create_empty(NX, NY, false, Image.FORMAT_RGBA8)
	texture = ImageTexture.create_from_image(_image)
	_build_ambient_field()
	time = 0.0
	steps = 0
	last_step_ms = 0.0


func _build_ambient_field() -> void:
	for y in range(NY):
		var cy := (y + 0.5) * CELL
		var row := y * NX
		for x in range(NX):
			var cx := (x + 0.5) * CELL
			var i := row + x
			ambient_u[i] = 3.5 * sin(cy * 0.045) + 1.5 * cos(cx * 0.030)
			ambient_v[i] = 1.2 * sin(cx * 0.035) + 0.8 * cos(cy * 0.050)


func reset() -> void:
	var n := NX * NY
	for i in range(n):
		u[i] = 0.0
		v[i] = 0.0
		u_prev[i] = 0.0
		v_prev[i] = 0.0
		curl[i] = 0.0
		dye[i] = 0.0
		dye_prev[i] = 0.0
		blocked[i] = 0
	time = 0.0
	steps = 0
	last_step_ms = 0.0
	_rebuild_blocked()
	upload_texture()


func add_obstacle(pos: Vector2, radius: float) -> void:
	_obstacles.append({"pos": pos, "radius": radius})
	_rebuild_blocked()


func clear_obstacles() -> void:
	_obstacles.clear()
	_rebuild_blocked()


func _rebuild_blocked() -> void:
	blocked.fill(0)
	for o in _obstacles:
		var c: Vector2 = o["pos"]
		var r: float = o["radius"]
		var x0: int = maxi(0, int(floor((c.x - r) / CELL)))
		var x1: int = mini(NX - 1, int(ceil((c.x + r) / CELL)))
		var y0: int = maxi(0, int(floor((c.y - r) / CELL)))
		var y1: int = mini(NY - 1, int(ceil((c.y + r) / CELL)))
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var p := Vector2((x + 0.5) * CELL, (y + 0.5) * CELL)
				if p.distance_to(c) <= r:
					blocked[y * NX + x] = 1
	for i in range(NX * NY):
		if blocked[i] == 1:
			u[i] = 0.0
			v[i] = 0.0
			dye[i] = 0.0


func step(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	dt = clampf(dt, 0.001, 0.05)
	time += dt
	_advect(dt)
	_apply_vorticity(dt)
	_diffuse(dt)
	_drag_and_boundaries(dt)
	_compute_curl()
	steps += 1
	last_step_ms = float(Time.get_ticks_usec() - t0) / 1000.0


func add_impulse(pos: Vector2, vel: Vector2, radius_px: float, dye_amount: float) -> void:
	var gx := pos.x / CELL
	var gy := pos.y / CELL
	var r := maxf(1.0, radius_px / CELL)
	var rr := r * r * 0.55
	var x0: int = maxi(0, int(floor(gx - r)))
	var x1: int = mini(NX - 1, int(ceil(gx + r)))
	var y0: int = maxi(0, int(floor(gy - r)))
	var y1: int = mini(NY - 1, int(ceil(gy + r)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var i := y * NX + x
			if blocked[i] == 1:
				continue
			var dx := (x + 0.5) - gx
			var dy := (y + 0.5) - gy
			var w := exp(-(dx * dx + dy * dy) / rr)
			if w < 0.02:
				continue
			u[i] = clampf(u[i] + vel.x * w, -VMAX * 1.4, VMAX * 1.4)
			v[i] = clampf(v[i] + vel.y * w, -VMAX * 1.4, VMAX * 1.4)
			dye[i] = minf(1.0, dye[i] + dye_amount * w)


func add_vortex(pos: Vector2, strength: float, radius_px: float) -> void:
	var gx := pos.x / CELL
	var gy := pos.y / CELL
	var r := maxf(1.0, radius_px / CELL)
	var rr := r * r * 0.55
	var x0: int = maxi(0, int(floor(gx - r)))
	var x1: int = mini(NX - 1, int(ceil(gx + r)))
	var y0: int = maxi(0, int(floor(gy - r)))
	var y1: int = mini(NY - 1, int(ceil(gy + r)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var i := y * NX + x
			if blocked[i] == 1:
				continue
			var dx := (x + 0.5) - gx
			var dy := (y + 0.5) - gy
			var d2 := dx * dx + dy * dy
			var w := exp(-d2 / rr)
			var len := sqrt(d2) + 0.0001
			u[i] = clampf(u[i] + (-dy / len) * strength * w, -VMAX * 1.4, VMAX * 1.4)
			v[i] = clampf(v[i] + (dx / len) * strength * w, -VMAX * 1.4, VMAX * 1.4)
			dye[i] = minf(1.0, dye[i] + 0.02 * w)


func sample_velocity(pos: Vector2) -> Vector2:
	var gx := clampf(pos.x / CELL - 0.5, 0.0, NX - 1.0)
	var gy := clampf(pos.y / CELL - 0.5, 0.0, NY - 1.0)
	return Vector2(_bilinear(u, gx, gy), _bilinear(v, gx, gy))


func sample_dye(pos: Vector2) -> float:
	var gx := clampf(pos.x / CELL - 0.5, 0.0, NX - 1.0)
	var gy := clampf(pos.y / CELL - 0.5, 0.0, NY - 1.0)
	return _bilinear(dye, gx, gy)


func upload_texture() -> void:
	if texture == null:
		return
	var inv := 255.0 / VMAX * 0.5
	var inv_curl := 255.0 / CURL_MAX * 0.5
	for i in range(NX * NY):
		var b := i * 4
		_bytes[b] = clampi(int(u[i] * inv + 127.5), 0, 255)
		_bytes[b + 1] = clampi(int(v[i] * inv + 127.5), 0, 255)
		_bytes[b + 2] = clampi(int(curl[i] * inv_curl + 127.5), 0, 255)
		_bytes[b + 3] = clampi(int(dye[i] * 255.0), 0, 255)
	_image.set_data(NX, NY, false, Image.FORMAT_RGBA8, _bytes)
	texture.update(_image)


func stats() -> Dictionary:
	var max_speed := 0.0
	var sum_speed := 0.0
	var max_curl := 0.0
	var sum_dye := 0.0
	var count := 0
	for i in range(NX * NY):
		if blocked[i] == 1:
			continue
		var s := sqrt(u[i] * u[i] + v[i] * v[i])
		max_speed = maxf(max_speed, s)
		sum_speed += s
		max_curl = maxf(max_curl, absf(curl[i]))
		sum_dye += dye[i]
		count += 1
	if count == 0:
		count = 1
	return {
		"max_speed": max_speed,
		"mean_speed": sum_speed / float(count),
		"max_curl": max_curl,
		"dye_mean": sum_dye / float(count),
		"steps": steps,
		"step_ms": last_step_ms,
	}


func _advect(dt: float) -> void:
	var step_x := dt / CELL
	var amb_k := minf(1.0, dt * 0.35 * ambient) if ambient > 0.001 else 0.0
	var pulse := 0.8 + 0.2 * sin(time * 0.2)
	for y in range(NY):
		var row := y * NX
		for x in range(NX):
			var i := row + x
			if blocked[i] == 1:
				u_prev[i] = 0.0
				v_prev[i] = 0.0
				dye_prev[i] = 0.0
				continue
			if amb_k > 0.0:
				u[i] = lerpf(u[i], ambient_u[i] * pulse, amb_k)
				v[i] = lerpf(v[i], ambient_v[i] * pulse, amb_k)
			var gx := (x + 0.5) - u[i] * step_x - 0.5
			var gy := (y + 0.5) - v[i] * step_x - 0.5
			if gx < 0.0:
				gx = 0.0
			elif gx > NX - 1:
				gx = NX - 1
			if gy < 0.0:
				gy = 0.0
			elif gy > NY - 1:
				gy = NY - 1
			var x0 := int(gx)
			var y0 := int(gy)
			var x1 := x0 + 1 if x0 < NX - 1 else x0
			var y1 := y0 + 1 if y0 < NY - 1 else y0
			var fx := gx - x0
			var fy := gy - y0
			var i00 := y0 * NX + x0
			var i10 := y0 * NX + x1
			var i01 := y1 * NX + x0
			var i11 := y1 * NX + x1
			var w00 := (1.0 - fx) * (1.0 - fy)
			var w10 := fx * (1.0 - fy)
			var w01 := (1.0 - fx) * fy
			var w11 := fx * fy
			u_prev[i] = u[i00] * w00 + u[i10] * w10 + u[i01] * w01 + u[i11] * w11
			v_prev[i] = v[i00] * w00 + v[i10] * w10 + v[i01] * w01 + v[i11] * w11
			dye_prev[i] = dye[i00] * w00 + dye[i10] * w10 + dye[i01] * w01 + dye[i11] * w11
	var tu := u
	u = u_prev
	u_prev = tu
	var tv := v
	v = v_prev
	v_prev = tv
	var td := dye
	dye = dye_prev
	dye_prev = td


func _apply_vorticity(dt: float) -> void:
	if vorticity <= 0.001:
		return
	var strength := vorticity * 55.0
	for y in range(1, NY - 1):
		var row := y * NX
		for x in range(1, NX - 1):
			var i := row + x
			if blocked[i] == 1:
				continue
			var dwdx := absf(curl[i + 1]) - absf(curl[i - 1])
			var dwdy := absf(curl[i + NX]) - absf(curl[i - NX])
			var dl := sqrt(dwdx * dwdx + dwdy * dwdy)
			if dl < 0.0001:
				continue
			var nx := dwdx / dl
			var ny := dwdy / dl
			u[i] = clampf(u[i] + ny * curl[i] * strength * dt, -VMAX * 1.4, VMAX * 1.4)
			v[i] = clampf(v[i] - nx * curl[i] * strength * dt, -VMAX * 1.4, VMAX * 1.4)


func _diffuse(dt: float) -> void:
	var amount := clampf(viscosity, 0.0, 1.0) * minf(1.0, dt * 8.0) * 0.35
	var dye_amount := clampf(viscosity, 0.0, 1.0) * minf(1.0, dt * 8.0) * 0.18
	if amount <= 0.0001:
		return
	for y in range(NY):
		var row := y * NX
		var row_up := (y - 1 if y > 0 else 0) * NX
		var row_dn := (y + 1 if y < NY - 1 else NY - 1) * NX
		for x in range(NX):
			var i := row + x
			if blocked[i] == 1:
				u_prev[i] = 0.0
				v_prev[i] = 0.0
				dye_prev[i] = dye[i]
				continue
			var xl := x - 1 if x > 0 else 0
			var xr := x + 1 if x < NX - 1 else NX - 1
			var l := row + xl
			var r := row + xr
			var up := row_up + x
			var dn := row_dn + x
			u_prev[i] = lerpf(u[i], (u[l] + u[r] + u[up] + u[dn]) * 0.25, amount)
			v_prev[i] = lerpf(v[i], (v[l] + v[r] + v[up] + v[dn]) * 0.25, amount)
			dye_prev[i] = lerpf(dye[i], (dye[l] + dye[r] + dye[up] + dye[dn]) * 0.25, dye_amount)
	var tu := u
	u = u_prev
	u_prev = tu
	var tv := v
	v = v_prev
	v_prev = tv
	var td := dye
	dye = dye_prev
	dye_prev = td


func _drag_and_boundaries(dt: float) -> void:
	var f := exp(-drag * dt)
	var fd := exp(-0.20 * dt)
	for y in range(NY):
		var row := y * NX
		for x in range(NX):
			var i := row + x
			if blocked[i] == 1:
				u[i] = 0.0
				v[i] = 0.0
				dye[i] = 0.0
				continue
			u[i] *= f
			v[i] *= f
			dye[i] *= fd
			if x == 0 or x == NX - 1:
				u[i] = 0.0
				v[i] *= 0.82
			if y == 0 or y == NY - 1:
				v[i] = 0.0
				u[i] *= 0.82


func _compute_curl() -> void:
	curl.fill(0.0)
	var inv := 1.0 / (2.0 * CELL)
	for y in range(1, NY - 1):
		var row := y * NX
		for x in range(1, NX - 1):
			var i := row + x
			if blocked[i] == 1:
				continue
			curl[i] = (v[i + 1] - v[i - 1]) * inv - (u[i + NX] - u[i - NX]) * inv


func _bilinear(field: PackedFloat32Array, gx: float, gy: float) -> float:
	var x0 := int(floor(gx))
	var y0 := int(floor(gy))
	var x1 := mini(x0 + 1, NX - 1)
	var y1 := mini(y0 + 1, NY - 1)
	x0 = clampi(x0, 0, NX - 1)
	y0 = clampi(y0, 0, NY - 1)
	var fx := gx - float(x0)
	var fy := gy - float(y0)
	var a := lerpf(field[y0 * NX + x0], field[y0 * NX + x1], fx)
	var b := lerpf(field[y1 * NX + x0], field[y1 * NX + x1], fx)
	return lerpf(a, b, fy)
