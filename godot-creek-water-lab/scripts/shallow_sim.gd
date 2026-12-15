class_name ShallowSim
extends RefCounted
# 模式 8：简化 2D 浅水方程（显式差分，固定 120Hz 子步，每帧 2 子步）
#   速度：u -= g*dt*∂eta/∂x ，v -= g*dt*∂eta/∂y ，带阻力（迎风/壁面零梯度 → 固定岸线）
#   水深：h -= dt*∇·(h*u)（迎风面通量）；左端定水头进水，右端零梯度出水；闸门关闭 → 拦住闸门面通量
# 输出纹理 RGBA：R=h/1.5, G=0.5+eta*0.5, B=0.5+u/24, A=0.5+v/24
# 性能：只遍历河道格列表（inner_cells / flux_cells），不扫全屏网格。

const RES_LIST: Array[Vector2i] = [Vector2i(80, 45), Vector2i(96, 54), Vector2i(128, 72)]
const RES_LABELS: PackedStringArray = ["低 80×45", "中 96×54", "高 128×72"]
const DT_SUB := 1.0 / 120.0
const G_ACCEL := 3600.0
const DRAG := 1.1
const INFLOW := 12.0
const VMAX := 12.0

var gw := 96
var gh := 54
var res_index := 1
var cell_x := 1280.0 / 96.0
var cell_y := 720.0 / 54.0
var h := PackedFloat32Array()
var h2 := PackedFloat32Array()
var u := PackedFloat32Array()
var v := PackedFloat32Array()
var bed := PackedFloat32Array()
var init_h := PackedFloat32Array()
var mask := PackedByteArray()
var fx := PackedFloat32Array()
var fy := PackedFloat32Array()
var river_cells := PackedInt32Array()
var inner_cells := PackedInt32Array()
var flux_cells := PackedInt32Array()
var up_cells := PackedInt32Array()
var down_cells := PackedInt32Array()
var inlet_cells := PackedInt32Array()
var outlet_cells := PackedInt32Array()
var gate_cells := PackedInt32Array()
var gate_faces_x := PackedInt32Array()
var gate_col := 66
var gate_closed := false
var gate_x := 892.0
var tex: ImageTexture
var steps_done := 0
var _accum := 0.0
var _bytes := PackedByteArray()
var _img: Image
var up_eta := 0.0
var down_eta := 0.0
var max_up_eta := 0.0
var min_down_eta := 0.0
var mean_speed := 0.0


func setup(model: RiverModel, res_i: int = 1) -> void:
	res_index = clampi(res_i, 0, RES_LIST.size() - 1)
	var r: Vector2i = RES_LIST[res_index]
	gw = r.x
	gh = r.y
	cell_x = RiverModel.W / float(gw)
	cell_y = RiverModel.H / float(gh)
	gate_x = model.gate_x
	gate_col = clampi(int(gate_x / cell_x), 4, gw - 6)
	var size := gw * gh
	h.resize(size)
	h2.resize(size)
	u.resize(size)
	v.resize(size)
	bed.resize(size)
	init_h.resize(size)
	mask.resize(size)
	fx.resize(size)
	fy.resize(size)
	fx.fill(0.0)
	fy.fill(0.0)
	river_cells = PackedInt32Array()
	inner_cells = PackedInt32Array()
	flux_cells = PackedInt32Array()
	up_cells = PackedInt32Array()
	down_cells = PackedInt32Array()
	inlet_cells = PackedInt32Array()
	outlet_cells = PackedInt32Array()
	for y in gh:
		for x in gw:
			var i := y * gw + x
			var wx := (float(x) + 0.5) * cell_x
			var wy := (float(y) + 0.5) * cell_y
			var depth01 := model.depth_at(Vector2(wx, wy)) if model.is_water(Vector2(wx, wy)) else 0.0
			var is_river := depth01 > 0.035 and y > 0 and y < gh - 1
			if is_river:
				mask[i] = 1
				bed[i] = -0.9 * depth01
				h[i] = 0.9 * depth01
				init_h[i] = h[i]
				u[i] = 0.0
				v[i] = 0.0
				river_cells.append(i)
				if x > 0 and x < gw - 1:
					inner_cells.append(i)
				if x < gw - 1:
					flux_cells.append(i)
				if x == 0:
					inlet_cells.append(i)
				if x == gw - 1:
					outlet_cells.append(i)
				if x < gate_col:
					up_cells.append(i)
				elif x > gate_col + 1:
					down_cells.append(i)
			else:
				mask[i] = 0
				bed[i] = 0.3
				h[i] = 0.0
				init_h[i] = 0.0
				u[i] = 0.0
				v[i] = 0.0
	h2.fill(0.0)
	gate_cells = PackedInt32Array()
	gate_faces_x = PackedInt32Array()
	for y in range(1, gh - 1):
		var i := y * gw + gate_col
		if mask[i] != 0:
			gate_cells.append(i)
		if mask[i] != 0 and mask[i + 1] != 0:
			gate_faces_x.append(i)
	_bytes = PackedByteArray()
	_bytes.resize(size * 4)
	_img = Image.create(gw, gh, false, Image.FORMAT_RGBA8)
	_accum = 0.0
	steps_done = 0
	up_eta = 0.0
	down_eta = 0.0
	max_up_eta = 0.0
	min_down_eta = 0.0
	mean_speed = 0.0
	_sync_tex(true)


func reset() -> void:
	for i in river_cells:
		h[i] = init_h[i]
		u[i] = 0.0
		v[i] = 0.0
	_accum = 0.0
	steps_done = 0
	up_eta = 0.0
	down_eta = 0.0
	max_up_eta = 0.0
	min_down_eta = 0.0
	mean_speed = 0.0
	_sync_tex()


func set_gate(closed: bool) -> void:
	gate_closed = closed


func advance(dt: float) -> void:
	if dt <= 0.0:
		return
	_accum += dt
	var n := 0
	while _accum >= DT_SUB and n < 4:
		_substep(DT_SUB)
		_accum -= DT_SUB
		n += 1
	if n > 0:
		_update_levels()
		_sync_tex()


func step_n(n: int) -> void:
	for _i in n:
		_substep(DT_SUB)
	_update_levels()
	_sync_tex()


func _substep(dt: float) -> void:
	var w := gw
	var hh := h
	var bb := bed
	var mm := mask
	var uu := u
	var vv := v
	var ffx := fx
	var ffy := fy
	var gdt := G_ACCEL * dt
	var df := 1.0 / (1.0 + dt * DRAG)

	# 1) 加速度（只遍历内河格；邻居是陆地时用自身 eta → 零梯度壁面）
	for c in inner_cells:
		var i: int = c
		var eta_c: float = hh[i] + bb[i]
		var eta_l := eta_c
		var eta_r := eta_c
		var eta_u := eta_c
		var eta_d := eta_c
		if mm[i - 1] != 0:
			eta_l = hh[i - 1] + bb[i - 1]
		if mm[i + 1] != 0:
			eta_r = hh[i + 1] + bb[i + 1]
		if mm[i - w] != 0:
			eta_u = hh[i - w] + bb[i - w]
		if mm[i + w] != 0:
			eta_d = hh[i + w] + bb[i + w]
		var nu: float = (uu[i] - gdt * (eta_r - eta_l) * 0.5) * df
		var nv: float = (vv[i] - gdt * (eta_d - eta_u) * 0.5) * df
		if nu > VMAX:
			nu = VMAX
		elif nu < -VMAX:
			nu = -VMAX
		if nv > VMAX:
			nv = VMAX
		elif nv < -VMAX:
			nv = -VMAX
		uu[i] = nu
		vv[i] = nv
	if gate_closed:
		for i in gate_cells:
			uu[i] = 0.0
			uu[i + 1] = 0.0

	# 2) 迎风面通量
	ffx.fill(0.0)
	ffy.fill(0.0)
	for c in flux_cells:
		var i: int = c
		if mm[i + 1] != 0:
			var uf: float = 0.5 * (uu[i] + uu[i + 1])
			if uf > 0.0:
				ffx[i] = uf * hh[i]
			else:
				ffx[i] = uf * hh[i + 1]
		if mm[i + w] != 0:
			var vf: float = 0.5 * (vv[i] + vv[i + w])
			if vf > 0.0:
				ffy[i] = vf * hh[i]
			else:
				ffy[i] = vf * hh[i + w]
	if gate_closed:
		for i in gate_faces_x:
			ffx[i] = 0.0

	# 3) 水深更新（只写内河格；陆地/边界两侧数组始终为 0）
	for c in inner_cells:
		var i: int = c
		var hv: float = hh[i] - dt * ((ffx[i] - ffx[i - 1]) + (ffy[i] - ffy[i - w]))
		h2[i] = hv if hv > 0.0 else 0.0
	var tmp := h
	h = h2
	h2 = tmp
	var nh := h

	# 4) 左端定水头 + 入流；右端零梯度出流
	for i in inlet_cells:
		nh[i] = init_h[i]
		u[i] = INFLOW
		v[i] = 0.0
	for i in outlet_cells:
		nh[i] = nh[i - 1]
		var un: float = u[i - 1]
		u[i] = un if un > 0.0 else 0.0
		v[i] = 0.0
	steps_done += 1


func _update_levels() -> void:
	var su := 0.0
	var hh := h
	var bb := bed
	for i in up_cells:
		su += hh[i] + bb[i]
	var sd := 0.0
	for i in down_cells:
		sd += hh[i] + bb[i]
	up_eta = su / maxf(float(up_cells.size()), 1.0)
	down_eta = sd / maxf(float(down_cells.size()), 1.0)
	if up_eta > max_up_eta:
		max_up_eta = up_eta
	if down_eta < min_down_eta:
		min_down_eta = down_eta
	var sv := 0.0
	var uu := u
	var vv := v
	for i in river_cells:
		sv += absf(uu[i]) + absf(vv[i])
	mean_speed = sv / maxf(float(river_cells.size()), 1.0)


func _sync_tex(force: bool = false) -> void:
	var bytes := _bytes
	var hh := h
	var bb := bed
	var uu := u
	var vv := v
	for c in river_cells:
		var i: int = c
		var bi: int = i * 4
		var rv: float = hh[i] * 170.0  # 255/1.5
		var eta: float = hh[i] + bb[i]
		var gv: float = 127.5 + eta * 127.5
		var bv: float = 127.5 + uu[i] * 10.625  # 255/24
		var av: float = 127.5 + vv[i] * 10.625
		bytes[bi] = 255 if rv > 255.0 else int(rv)
		bytes[bi + 1] = 255 if gv > 255.0 else (0 if gv < 0.0 else int(gv))
		bytes[bi + 2] = 255 if bv > 255.0 else (0 if bv < 0.0 else int(bv))
		bytes[bi + 3] = 255 if av > 255.0 else (0 if av < 0.0 else int(av))
	_img.set_data(gw, gh, false, Image.FORMAT_RGBA8, bytes)
	if tex == null or force:
		tex = ImageTexture.create_from_image(_img)
	else:
		tex.update(_img)


func eta_at(pos: Vector2) -> float:
	if h.is_empty():
		return 0.0
	var fx_i := clampi(int(pos.x / cell_x), 0, gw - 1)
	var fy_i := clampi(int(pos.y / cell_y), 0, gh - 1)
	var i := fy_i * gw + fx_i
	if mask[i] == 0:
		return 0.0
	return h[i] + bed[i]


func depth_at(pos: Vector2) -> float:
	if h.is_empty():
		return 0.0
	var fx_i := clampi(int(pos.x / cell_x), 0, gw - 1)
	var fy_i := clampi(int(pos.y / cell_y), 0, gh - 1)
	return h[fy_i * gw + fx_i]


func outlet_flux() -> float:
	var total := 0.0
	var w := gw
	for y in range(1, gh - 1):
		var i := y * w + (w - 2)
		if mask[i] != 0 and mask[i + 1] != 0:
			var uf: float = 0.5 * (u[i] + u[i + 1])
			total += uf * (h[i] if uf > 0.0 else h[i + 1])
	return total
