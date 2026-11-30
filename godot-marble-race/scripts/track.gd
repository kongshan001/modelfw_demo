class_name RaceTrack
extends Node3D

# 原创蛇形峡谷赛道：手写控制点 → Catmull-Rom → 弧长采样 → 半管断面 + 护栏 + 跳台。
# 视觉与碰撞共用同一三角网；ConcavePolygonShape3D 开启 backface_collision 以保证球体
# 从任意一侧接触都能正确碰撞。赛道查询全部基于中心线局部坐标 (s, u, h)。

signal pad_touched(pad_index: int, body: Node3D)

const STEP := 1.0
const HALF_W := 5.2
const BOWL_DEPTH := 0.95
const WALL_H := 1.45
const BANK_MAX := 0.16
const BANK_GAIN := 6.0
const FINISH_BUFFER := 90.0
const ROAD_BANDS := 8
const LAT_COUNT := 13
const BALL_RADIUS := 0.55

const COL_ROAD_A := Color("b08a55")
const COL_ROAD_B := Color("9c7746")
const COL_ROAD_DARK := Color("7f6038")
const COL_ROAD_STRIPE := Color("c4a56a")
const COL_WALL_CORAL := Color("b84634")
const COL_WALL_TEAL := Color("1f6f63")
const COL_WALL_CAP := Color("4a3450")
const COL_GOLD := Color("ffc857")
const COL_TEAL := Color("46d6c0")
const COL_CORAL := Color("f4735f")
const COL_VIOLET := Color("8c6cf0")
const COL_CREAM := Color("f6e7c8")
const COL_TUNNEL := Color("3b2b45")
const COL_TUNNEL_RIB := Color("5b4266")
const COL_RING := Color(1.0, 0.48, 0.36, 0.72)
const COL_CONTRAST_A := Color("f7ecd2")
const COL_CONTRAST_B := Color("2a2235")

# 本机 GL Compatibility 下引擎直射光不生效（见 docs/TECH.md §5），
# 因此所有赛道材质使用 unshaded + 烘焙顶点光，保证跨驱动一致。
const FAKE_SUN := Vector3(-0.48, 0.62, 0.62)
const FAKE_FILL := Vector3(0.5, 0.3, -0.8)

const CONTROL_POINTS: Array[Vector3] = [
	Vector3(0, 118, 0), Vector3(4, 113, -42), Vector3(18, 108, -84),
	Vector3(40, 103, -120), Vector3(46, 98, -158), Vector3(28, 93, -194),
	Vector3(-4, 88, -228), Vector3(-30, 83, -266), Vector3(-44, 78, -308),
	Vector3(-30, 73, -350), Vector3(0, 68, -386), Vector3(28, 63, -424),
	Vector3(34, 58, -468), Vector3(16, 53, -510), Vector3(-16, 48, -548),
	Vector3(-40, 43, -588), Vector3(-36, 38, -634), Vector3(-8, 33, -674),
	Vector3(22, 28, -712), Vector3(34, 23, -756), Vector3(18, 18, -800),
	Vector3(-12, 13, -838), Vector3(-38, 8, -878), Vector3(-30, 3, -924),
	Vector3(-2, -1, -964), Vector3(22, -4, -1006), Vector3(34, -6, -1048),
	Vector3(28, -8, -1092), Vector3(6, -10, -1132), Vector3(-22, -12, -1170),
	Vector3(-38, -14, -1212), Vector3(-28, -16, -1258), Vector3(-2, -18, -1298),
	Vector3(24, -20, -1338), Vector3(30, -22, -1384), Vector3(12, -24, -1428),
	Vector3(-14, -26, -1468), Vector3(-34, -28, -1510), Vector3(-28, -30, -1556),
	Vector3(2, -32, -1596), Vector3(28, -34, -1638),
]

const PAD_FRACS: Array[float] = [0.05, 0.16, 0.27, 0.38, 0.49, 0.60, 0.71, 0.83]
const PAD_LANES: Array[float] = [-2.4, 2.4, 0.0, -2.4, 2.4, 0.0, -2.4, 2.4]
const BOULDER_FRACS: Array[float] = [0.10, 0.21, 0.32, 0.43, 0.54, 0.65, 0.76, 0.87]
const BOULDER_LANES: Array[float] = [1.8, -1.6, 2.0, -2.2, 1.5, -1.9, 2.2, -1.4]
const RAMP_DEFS: Array[Dictionary] = [
	{"frac": 0.135, "length": 18.0, "height": 1.25},
	{"frac": 0.585, "length": 20.0, "height": 1.45},
]
const TUNNEL_DEFS: Array[Dictionary] = [
	{"frac": 0.347, "length": 40.0},
	{"frac": 0.700, "length": 38.0},
]
const CP_FRACS: Array[float] = [0.25, 0.50, 0.75]
const GRID_S: Array[float] = [18.0, 18.0, 12.0, 12.0]
const GRID_U: Array[float] = [-1.8, 1.8, -1.8, 1.8]

var positions := PackedVector3Array()
var tangents := PackedVector3Array()
var rights := PackedVector3Array()
var ups := PackedVector3Array()
var ss := PackedFloat32Array()
var banks := PackedFloat32Array()

var total_length := 0.0
var finish_s := 0.0
var start_s := 30.0
var checkpoints: Array[float] = []
var pads: Array[Dictionary] = []
var boulders: Array[Dictionary] = []
var ramps: Array[Dictionary] = []
var tunnels: Array[Vector2] = []
var track_body: StaticBody3D
var road_mesh: ArrayMesh

var _labels: Array[Label3D] = []
var _rng := RandomNumberGenerator.new()
var _font: SystemFont

func _ready() -> void:
	_rng.seed = 20261130
	_font = SystemFont.new()
	_font.font_names = PackedStringArray([
		"PingFang SC", "Hiragino Sans GB", "Noto Sans CJK SC",
		"Microsoft YaHei", "Arial Unicode MS",
	])
	_build()

func _build() -> void:
	_build_centerline()
	_setup_features()
	_build_road()
	_build_collision()
	_build_paint()
	_build_gates()
	_build_boost_pads()
	_build_tunnels()
	_build_warning_rings()

# ---------------------------------------------------------------- centerline

func _catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)

func _build_centerline() -> void:
	var raw := PackedVector3Array()
	var n := CONTROL_POINTS.size()
	for i in range(n - 1):
		var p0: Vector3 = CONTROL_POINTS[maxi(i - 1, 0)]
		var p1: Vector3 = CONTROL_POINTS[i]
		var p2: Vector3 = CONTROL_POINTS[i + 1]
		var p3: Vector3 = CONTROL_POINTS[mini(i + 2, n - 1)]
		for k in range(16):
			raw.append(_catmull(p0, p1, p2, p3, float(k) / 16.0))
	raw.append(CONTROL_POINTS[n - 1])

	var raw_len := PackedFloat32Array()
	raw_len.resize(raw.size())
	raw_len[0] = 0.0
	for i in range(1, raw.size()):
		raw_len[i] = raw_len[i - 1] + raw[i - 1].distance_to(raw[i])
	total_length = raw_len[raw_len.size() - 1]

	var cursor := 0
	var s := 0.0
	while s < total_length:
		while cursor < raw.size() - 2 and raw_len[cursor + 1] < s:
			cursor += 1
		var span := raw_len[cursor + 1] - raw_len[cursor]
		var t := 0.0 if span < 0.0001 else (s - raw_len[cursor]) / span
		positions.append(raw[cursor].lerp(raw[cursor + 1], t))
		ss.append(s)
		s += STEP
	positions.append(raw[raw.size() - 1])
	ss.append(total_length)

	var count := positions.size()
	tangents.resize(count)
	rights.resize(count)
	ups.resize(count)
	banks.resize(count)
	for i in count:
		var prev := positions[maxi(i - 1, 0)]
		var next := positions[mini(i + 1, count - 1)]
		tangents[i] = (next - prev).normalized()
		rights[i] = tangents[i].cross(Vector3.UP).normalized()
		ups[i] = rights[i].cross(tangents[i]).normalized()
		banks[i] = 0.0

	var raw_bank := PackedFloat32Array()
	raw_bank.resize(count)
	for i in count:
		var a := tangents[maxi(i - 2, 0)]
		var b := tangents[mini(i + 2, count - 1)]
		var k := (b - a).dot(rights[i]) / 4.0
		raw_bank[i] = k
	for i in count:
		var acc := 0.0
		var w := 0.0
		for d in range(-3, 4):
			var j := clampi(i + d, 0, count - 1)
			var weight := 1.0 / (1.0 + absi(d))
			acc += raw_bank[j] * weight
			w += weight
		var k := acc / maxf(w, 0.001)
		banks[i] = clampf(k * BANK_GAIN, -BANK_MAX, BANK_MAX)
		rights[i] = rights[i].rotated(tangents[i], banks[i])
		ups[i] = ups[i].rotated(tangents[i], banks[i])

func _setup_features() -> void:
	finish_s = clampf(total_length - FINISH_BUFFER, 40.0, total_length - 10.0)
	checkpoints.clear()
	for frac in CP_FRACS:
		checkpoints.append(finish_s * frac)
	pads.clear()
	for i in PAD_FRACS.size():
		pads.append({"s": finish_s * PAD_FRACS[i], "lane": PAD_LANES[i]})
	boulders.clear()
	for i in BOULDER_FRACS.size():
		boulders.append({
			"s": finish_s * BOULDER_FRACS[i],
			"lane": BOULDER_LANES[i],
			"amp": 1.9 + 0.42 * float(i % 3),
			"speed": 0.6 + 0.11 * float(i % 4),
			"phase": float(i) * 0.9,
			"dir": 1.0 if i % 2 == 0 else -1.0,
		})
	ramps.clear()
	for ramp_def in RAMP_DEFS:
		var ramp_center: float = finish_s * float(ramp_def["frac"])
		var ramp_len: float = float(ramp_def["length"])
		ramps.append({"start": ramp_center - ramp_len * 0.5, "end": ramp_center + ramp_len * 0.5, "height": float(ramp_def["height"])})
	tunnels.clear()
	for tunnel_def in TUNNEL_DEFS:
		var tunnel_center: float = finish_s * float(tunnel_def["frac"])
		var tunnel_len: float = float(tunnel_def["length"])
		tunnels.append(Vector2(tunnel_center - tunnel_len * 0.5, tunnel_center + tunnel_len * 0.5))

func _ramp_lift(s: float) -> float:
	var lift := 0.0
	for ramp in ramps:
		var s0: float = ramp["start"]
		var s1: float = ramp["end"]
		if s < s0 or s > s1:
			continue
		var t := (s - s0) / maxf(s1 - s0, 0.001)
		var h: float = ramp["height"]
		var shape := 0.0
		if t < 0.12:
			shape = smoothstep(0.0, 0.12, t)
		elif t < 0.80:
			shape = 1.0
		else:
			shape = 1.0 - smoothstep(0.80, 1.0, t)
		lift = maxf(lift, shape * h)
	return lift

func _surface_height(s: float, u: float) -> float:
	var cu := clampf(absf(u) / HALF_W, 0.0, 1.0)
	return BOWL_DEPTH * cu * cu + _ramp_lift(s)

func _bowl_slope(u: float) -> float:
	var cu := clampf(absf(u) / HALF_W, 0.0, 1.0)
	return 2.0 * BOWL_DEPTH * cu / HALF_W

# ---------------------------------------------------------------- queries

func nearest_index(pos: Vector3, hint: int = -1) -> int:
	var count := positions.size()
	if count == 0:
		return 0
	var lo := 0
	var hi := count - 1
	if hint >= 0 and hint < count:
		lo = maxi(0, hint - 28)
		hi = mini(count - 1, hint + 28)
	var best := lo
	var best_d := INF
	for i in range(lo, hi + 1):
		var d := pos.distance_squared_to(positions[i])
		if d < best_d:
			best_d = d
			best = i
	if hint >= 0 and (best == lo or best == hi) and (lo != 0 or hi != count - 1):
		return nearest_index(pos, -1)
	return best

func query(pos: Vector3, hint: int = -1) -> Dictionary:
	var idx := nearest_index(pos, hint)
	var rel := pos - positions[idx]
	var along := rel.dot(tangents[idx])
	var u := rel.dot(rights[idx])
	var s := clampf(ss[idx] + along, 0.0, total_length)
	var surface := _surface_height(s, u)
	var lift := rel.dot(ups[idx])
	var height := lift - surface
	return {
		"s": s, "u": u, "h": height, "idx": idx,
		"surface": surface, "grounded": height < BALL_RADIUS + 0.22,
	}

func frame_at(s: float) -> Dictionary:
	var s_use := clampf(s, 0.0, total_length)
	var lo := 0
	var hi := ss.size() - 1
	while lo + 1 < hi:
		var mid := (lo + hi) / 2
		if ss[mid] <= s_use:
			lo = mid
		else:
			hi = mid
	var span := maxf(ss[hi] - ss[lo], 0.001)
	var t := clampf((s_use - ss[lo]) / span, 0.0, 1.0)
	var tangent := tangents[lo].lerp(tangents[hi], t).normalized()
	var base_right := tangent.cross(Vector3.UP)
	if base_right.length_squared() < 0.0001:
		base_right = rights[lo]
	base_right = base_right.normalized()
	var bank := lerpf(banks[lo], banks[hi], t)
	var right := base_right.rotated(tangent, bank)
	var up := right.cross(tangent).normalized()
	return {
		"pos": positions[lo].lerp(positions[hi], t),
		"tangent": tangent, "right": right, "up": up, "bank": bank,
	}

func point_at(s: float, u: float, lift: float = 0.0) -> Vector3:
	var frame := frame_at(s)
	var right: Vector3 = frame["right"]
	var up: Vector3 = frame["up"]
	return (frame["pos"] as Vector3) + right * u + up * (_surface_height(s, u) + lift)

func spawn_transform(s: float, u: float, lift: float = BALL_RADIUS + 0.12) -> Transform3D:
	var frame := frame_at(s)
	var tangent: Vector3 = frame["tangent"]
	var up: Vector3 = frame["up"]
	var origin := point_at(s, u, lift)
	var basis := Basis.looking_at(tangent, up)
	return Transform3D(basis, origin)

func progress_of(pos: Vector3, hint: int = -1) -> Dictionary:
	return query(pos, hint)

# ---------------------------------------------------------------- road mesh

func _normal_for_lateral(k: int, u: float, frame: Dictionary) -> Vector3:
	var up: Vector3 = frame["up"]
	var right: Vector3 = frame["right"]
	if k <= 1 or k >= 11:
		return up
	if k == 2:
		return right
	if k == 10:
		return -right
	var slope := _bowl_slope(u)
	return (up - right * slope).normalized()

func _bake_light(n: Vector3, c: Color) -> Color:
	var sun := clampf(n.normalized().dot(FAKE_SUN.normalized()), 0.0, 1.0)
	var fill := clampf(n.normalized().dot(FAKE_FILL.normalized()), 0.0, 1.0)
	var lit := c * (0.46 + 0.60 * sun)
	lit = lit.lerp(lit * Color(0.62, 0.70, 1.0, 1.0), fill * 0.12)
	lit.r = minf(lit.r * 1.02, 1.0)
	lit.g = minf(lit.g * 0.995, 1.0)
	lit.b = minf(lit.b * 0.97, 1.0)
	return lit

func _row_color(i: int, k: int, s: float, u: float) -> Color:
	if k == 0 or k == 12:
		return COL_WALL_CAP
	if k == 1 or k == 11:
		return COL_WALL_CAP.lightened(0.08)
	if k == 2 or k == 10:
		return COL_WALL_CORAL if int(s / 78.0) % 2 == 0 else COL_WALL_TEAL
	if i % 16 == 0:
		return COL_ROAD_STRIPE
	if absf(u) > HALF_W * 0.82:
		return COL_ROAD_DARK
	return COL_ROAD_A if int(i / 7.0) % 2 == 0 else COL_ROAD_B

func _build_road() -> void:
	var lat_u := PackedFloat32Array()
	var lat_extra := PackedFloat32Array()
	lat_u.append(-HALF_W - 0.5)
	lat_extra.append(WALL_H + 0.02)
	lat_u.append(-HALF_W)
	lat_extra.append(WALL_H)
	lat_u.append(-HALF_W)
	lat_extra.append(0.0)
	for k in range(1, ROAD_BANDS):
		lat_u.append(-HALF_W + 2.0 * HALF_W * float(k) / float(ROAD_BANDS))
		lat_extra.append(0.0)
	lat_u.append(HALF_W)
	lat_extra.append(0.0)
	lat_u.append(HALF_W)
	lat_extra.append(WALL_H)
	lat_u.append(HALF_W + 0.5)
	lat_extra.append(WALL_H + 0.02)

	var count := positions.size()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	verts.resize(count * LAT_COUNT)
	normals.resize(count * LAT_COUNT)
	colors.resize(count * LAT_COUNT)
	for i in count:
		var frame := {
			"pos": positions[i], "tangent": tangents[i],
			"right": rights[i], "up": ups[i],
		}
		for k in LAT_COUNT:
			var u := lat_u[k]
			var bowl := BOWL_DEPTH * pow(clampf(absf(u) / HALF_W, 0.0, 1.0), 2.0)
			var p: Vector3 = positions[i] + rights[i] * u + ups[i] * (bowl + _ramp_lift(ss[i]) + lat_extra[k])
			var vi := i * LAT_COUNT + k
			verts[vi] = p
			var n := _normal_for_lateral(k, u, frame)
			normals[vi] = n
			colors[vi] = _bake_light(n, _row_color(i, k, ss[i], u))
	for i in range(count - 1):
		for k in range(LAT_COUNT - 1):
			var a := i * LAT_COUNT + k
			var b := i * LAT_COUNT + k + 1
			var c := (i + 1) * LAT_COUNT + k
			var d := (i + 1) * LAT_COUNT + k + 1
			indices.append(a)
			indices.append(c)
			indices.append(b)
			indices.append(b)
			indices.append(c)
			indices.append(d)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	road_mesh = ArrayMesh.new()
	road_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	road_mesh.surface_set_material(0, mat)
	var instance := MeshInstance3D.new()
	instance.name = "RoadMesh"
	instance.mesh = road_mesh
	add_child(instance)

func _build_collision() -> void:
	if road_mesh == null:
		return
	track_body = StaticBody3D.new()
	track_body.name = "TrackBody"
	track_body.collision_layer = 1
	track_body.collision_mask = 0
	var shape := road_mesh.create_trimesh_shape()
	shape.backface_collision = true
	var col := CollisionShape3D.new()
	col.shape = shape
	track_body.add_child(col)
	add_child(track_body)

# ---------------------------------------------------------------- paint

func _append_flat_quad(verts: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array,
		s0: float, s1: float, u0: float, u1: float, lift: float, color: Color) -> void:
	var base := verts.size()
	var corners := [
		point_at(s0, u0, lift), point_at(s0, u1, lift),
		point_at(s1, u0, lift), point_at(s1, u1, lift),
	]
	for p in corners:
		verts.append(p)
		colors.append(color)
	indices.append(base)
	indices.append(base + 2)
	indices.append(base + 1)
	indices.append(base + 1)
	indices.append(base + 2)
	indices.append(base + 3)

func _finish_flat_mesh(verts: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array,
		mesh_name: String, material: Material) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	var instance := MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = mesh
	add_child(instance)
	return instance

func _build_paint() -> void:
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	# 赛道边线：沿墙顶内外两侧的亮色护栏条，帮助在高速下读出边界。
	var rail_s := 0.0
	while rail_s < finish_s:
		var rail_s2 := minf(rail_s + 2.0, finish_s)
		var rail_color := COL_GOLD if int(rail_s / 64.0) % 2 == 0 else COL_TEAL
		_append_flat_quad(verts, colors, indices, rail_s, rail_s2, -HALF_W - 0.38, -HALF_W - 0.06, WALL_H + 0.04, rail_color)
		_append_flat_quad(verts, colors, indices, rail_s, rail_s2, HALF_W + 0.06, HALF_W + 0.38, WALL_H + 0.04, rail_color)
		rail_s = rail_s2
	# 中央虚线：每 14 m 一段，强化速度感与居中参考。
	var dash_s := start_s + 6.0
	while dash_s < finish_s - 3.0:
		_append_flat_quad(verts, colors, indices, dash_s, dash_s + 3.0, -0.17, 0.17, 0.045, COL_CREAM)
		dash_s += 14.0
	for i in checkpoints.size():
		_append_flat_quad(verts, colors, indices, checkpoints[i] - 0.55, checkpoints[i] + 0.55, -HALF_W, HALF_W, 0.04, COL_TEAL)
	_append_flat_quad(verts, colors, indices, finish_s - 0.9, finish_s + 0.9, -HALF_W, HALF_W, 0.04, COL_GOLD)
	for col in 6:
		var u0 := -HALF_W + 2.0 * HALF_W * float(col) / 6.0
		var u1 := -HALF_W + 2.0 * HALF_W * float(col + 1) / 6.0
		var col_a := COL_CONTRAST_A if col % 2 == 0 else COL_CONTRAST_B
		_append_flat_quad(verts, colors, indices, finish_s - 0.9, finish_s, u0, u1, 0.045, col_a)
	for i in GRID_S.size():
		var u: float = GRID_U[i]
		var color := COL_GOLD if i == 0 else (COL_CORAL if i == 1 else (COL_TEAL if i == 2 else COL_VIOLET))
		_append_flat_quad(verts, colors, indices, GRID_S[i] - 1.5, GRID_S[i] + 1.5, u - 0.9, u + 0.9, 0.04, color.darkened(0.42))
		_append_flat_quad(verts, colors, indices, GRID_S[i] - 1.5, GRID_S[i] + 1.5, u - 0.07, u + 0.07, 0.045, color.lightened(0.05))
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_finish_flat_mesh(verts, colors, indices, "PaintMarks", mat)

# ---------------------------------------------------------------- gates

func _append_box(verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray,
		indices: PackedInt32Array, center: Vector3, size: Vector3, basis: Basis, color: Color) -> void:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var corners: Array[Vector3] = []
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				corners.append(center + basis * Vector3(hx * sx, hy * sy, hz * sz))
	var faces := [
		[0, 1, 3, 2, basis * Vector3(0, 0, -1)],
		[4, 6, 7, 5, basis * Vector3(0, 0, 1)],
		[0, 4, 5, 1, basis * Vector3(0, -1, 0)],
		[2, 3, 7, 6, basis * Vector3(0, 1, 0)],
		[0, 2, 6, 4, basis * Vector3(-1, 0, 0)],
		[1, 5, 7, 3, basis * Vector3(1, 0, 0)],
	]
	for face in faces:
		var base := verts.size()
		var face_normal: Vector3 = face[4]
		var face_color := _bake_light(face_normal, color)
		for idx in [face[0], face[1], face[2], face[3]]:
			verts.append(corners[idx])
			normals.append(face_normal)
			colors.append(face_color)
		indices.append(base)
		indices.append(base + 1)
		indices.append(base + 2)
		indices.append(base)
		indices.append(base + 2)
		indices.append(base + 3)

func _gate_color(kind: int) -> Color:
	if kind == 0:
		return COL_CORAL
	if kind == 3:
		return COL_GOLD
	return COL_TEAL

func _gate_text(kind: int, index: int) -> String:
	if kind == 0:
		return "起点 · START"
	if kind == 3:
		return "终点 · FINISH"
	return "检查点 %d" % (index + 1)

func _build_gates() -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var gate_s: Array[float] = [start_s]
	for cp in checkpoints:
		gate_s.append(cp)
	gate_s.append(finish_s)
	for g in gate_s.size():
		var s: float = gate_s[g]
		var kind := 0 if g == 0 else (3 if g == gate_s.size() - 1 else 1)
		var frame := frame_at(s)
		var tangent: Vector3 = frame["tangent"]
		var right: Vector3 = frame["right"]
		var up: Vector3 = frame["up"]
		var basis := Basis(right, up, -tangent)
		var color := _gate_color(kind)
		var p_left := point_at(s, -HALF_W - 1.55, 0.0)
		var p_right := point_at(s, HALF_W + 1.55, 0.0)
		var top_y := 7.3
		_append_box(verts, normals, colors, indices, p_left + up * (top_y * 0.5), Vector3(0.72, top_y, 0.72), basis, color.darkened(0.2))
		_append_box(verts, normals, colors, indices, p_right + up * (top_y * 0.5), Vector3(0.72, top_y, 0.72), basis, color.darkened(0.2))
		_append_box(verts, normals, colors, indices, point_at(s, 0, 0.0) + up * top_y, Vector3(2.0 * (HALF_W + 1.55) + 0.72, 0.8, 0.8), basis, color)
		_append_box(verts, normals, colors, indices, point_at(s, 0, 0.0) + up * (top_y + 0.75), Vector3(2.0 * (HALF_W + 1.2), 0.28, 0.32), basis, COL_CREAM)
		for stripe in 8:
			var u0 := -HALF_W * 0.95 + 2.0 * HALF_W * 0.95 * float(stripe) / 8.0
			var u1 := -HALF_W * 0.95 + 2.0 * HALF_W * 0.95 * float(stripe + 1) / 8.0
			var sc := COL_CREAM if stripe % 2 == 0 else color
			_append_box(verts, normals, colors, indices, point_at(s, (u0 + u1) * 0.5, 0.0) + up * (top_y + 0.75), Vector3(u1 - u0, 0.30, 0.34), basis, sc)
		var label := Label3D.new()
		label.text = _gate_text(kind, g - 1)
		label.font = _font
		label.font_size = 92
		label.pixel_size = 0.0125
		label.outline_size = 18
		label.outline_modulate = Color(0.08, 0.05, 0.12, 0.95)
		label.modulate = COL_CREAM if kind != 3 else COL_GOLD
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = false
		label.position = point_at(s, 0, 0.0) + up * (top_y + 2.3)
		add_child(label)
		_labels.append(label)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_finish_flat_mesh(verts, colors, indices, "Gates", mat)

# ---------------------------------------------------------------- boost pads

func _build_boost_pads() -> void:
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for i in pads.size():
		var s: float = pads[i]["s"]
		var lane: float = pads[i]["lane"]
		for bar in 4:
			var s0 := s - 2.4 + float(bar) * 1.22
			var u0 := lane - 1.45
			var u1 := lane + 1.45
			var c := COL_GOLD if bar % 2 == 0 else Color("a86a22")
			_append_flat_quad(verts, colors, indices, s0, s0 + 0.62, u0, u1, 0.055, c)
		_append_flat_quad(verts, colors, indices, s + 1.4, s + 2.7, lane - 0.18, lane + 0.18, 0.06, COL_GOLD)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = COL_GOLD
	mat.emission_energy_multiplier = 1.35
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_finish_flat_mesh(verts, colors, indices, "BoostPads", mat)

	for i in pads.size():
		var s: float = pads[i]["s"]
		var lane: float = pads[i]["lane"]
		var frame := frame_at(s)
		var right: Vector3 = frame["right"]
		var up: Vector3 = frame["up"]
		var tangent: Vector3 = frame["tangent"]
		var area := Area3D.new()
		area.name = "BoostPad%d" % i
		area.collision_layer = 0
		area.collision_mask = 2
		area.monitoring = true
		var box := BoxShape3D.new()
		box.size = Vector3(3.2, 1.5, 5.6)
		var col := CollisionShape3D.new()
		col.shape = box
		area.add_child(col)
		area.transform = Transform3D(
			Basis(right, up, -tangent),
			point_at(s, lane, 0.62)
		)
		area.body_entered.connect(_on_pad_body_entered.bind(i))
		add_child(area)

func _on_pad_body_entered(body: Node3D, pad_index: int) -> void:
	if body.has_method("apply_boost"):
		body.call("apply_boost", 6.2, 1.35)
		pad_touched.emit(pad_index, body)

# ---------------------------------------------------------------- tunnels

func _build_tunnels() -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var strip_verts := PackedVector3Array()
	var strip_colors := PackedColorArray()
	var strip_indices := PackedInt32Array()
	for tunnel in tunnels:
		var s0: float = tunnel.x
		var s1: float = tunnel.y
		var s_count := int(maxf(8.0, (s1 - s0) / 3.0))
		var lat := 9
		for i in range(s_count + 1):
			var s := lerpf(s0, s1, float(i) / float(s_count))
			var frame := frame_at(s)
			var right: Vector3 = frame["right"]
			var up: Vector3 = frame["up"]
			var base := verts.size()
			for k in lat:
				var u := lerpf(-HALF_W - 0.4, HALF_W + 0.4, float(k) / float(lat - 1))
				var arch := 5.6 + 1.9 * (1.0 - pow(u / (HALF_W + 0.4), 2.0))
				var p := point_at(s, u, 0.0) + up * arch
				verts.append(p)
				normals.append(-up)
				colors.append(_bake_light(-up, COL_TUNNEL_RIB if k == 0 or k == lat - 1 else COL_TUNNEL))
			if i > 0:
				var prev := base - lat
				for k in range(lat - 1):
					var a := prev + k
					var b := prev + k + 1
					var c := base + k
					var d := base + k + 1
					indices.append(a)
					indices.append(c)
					indices.append(b)
					indices.append(b)
					indices.append(c)
					indices.append(d)
			if i == 0 or i == s_count:
				for k in range(lat - 1):
					var u0 := lerpf(-HALF_W - 0.4, HALF_W + 0.4, float(k) / float(lat - 1))
					var u1 := lerpf(-HALF_W - 0.4, HALF_W + 0.4, float(k + 1) / float(lat - 1))
					var arch0 := 5.6 + 1.9 * (1.0 - pow(u0 / (HALF_W + 0.4), 2.0))
					var arch1 := 5.6 + 1.9 * (1.0 - pow(u1 / (HALF_W + 0.4), 2.0))
					var rib_base := verts.size()
					var rib_w := 0.35
					for corner in [
						point_at(s, u0, 0.0) + up * (arch0 - rib_w),
						point_at(s, u1, 0.0) + up * (arch1 - rib_w),
						point_at(s, u0, 0.0) + up * (arch0 + rib_w),
						point_at(s, u1, 0.0) + up * (arch1 + rib_w),
					]:
						verts.append(corner)
						normals.append(-up)
						colors.append(_bake_light(-up, COL_TUNNEL_RIB))
					indices.append(rib_base)
					indices.append(rib_base + 2)
					indices.append(rib_base + 1)
					indices.append(rib_base + 1)
					indices.append(rib_base + 2)
					indices.append(rib_base + 3)
		for i in range(2):
			var u := -HALF_W + 0.5 if i == 0 else HALF_W - 0.5
			var s_count2 := 12
			for j in range(s_count2):
				var sa := lerpf(s0 + 0.5, s1 - 0.5, float(j) / float(s_count2))
				var sb := lerpf(s0 + 0.5, s1 - 0.5, float(j + 1) / float(s_count2))
				_append_flat_quad(strip_verts, strip_colors, strip_indices, sa, sb, u - 0.12, u + 0.12, 4.2, COL_GOLD)
		var mid := (s0 + s1) * 0.5
		var light := OmniLight3D.new()
		light.position = point_at(mid, 0, 0.0) + (frame_at(mid)["up"] as Vector3) * 2.4
		light.light_color = Color(1.0, 0.72, 0.44)
		light.light_energy = 1.15
		light.omni_range = 11.0
		light.shadow_enabled = false
		add_child(light)

	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_finish_flat_mesh(verts, colors, indices, "TunnelShell", mat)
	var strip_mat := StandardMaterial3D.new()
	strip_mat.vertex_color_use_as_albedo = true
	strip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	strip_mat.emission_enabled = true
	strip_mat.emission = COL_GOLD
	strip_mat.emission_energy_multiplier = 1.2
	strip_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_finish_flat_mesh(strip_verts, strip_colors, strip_indices, "TunnelLights", strip_mat)

# ---------------------------------------------------------------- warning rings

func _build_warning_rings() -> void:
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for b in boulders:
		var s: float = b["s"]
		var lane: float = b["lane"]
		var segments := 22
		var base := verts.size()
		for j in range(segments + 1):
			var a := TAU * float(j) / float(segments)
			for r in [0.88, 1.28]:
				var s_use: float = s + cos(a) * r
				var u_use: float = lane + sin(a) * r
				verts.append(point_at(s_use, u_use, 0.06))
				colors.append(COL_RING)
		for j in range(segments):
			var v0 := base + j * 2
			var v1 := base + j * 2 + 1
			var v2 := base + j * 2 + 2
			var v3 := base + j * 2 + 3
			indices.append(v0)
			indices.append(v2)
			indices.append(v1)
			indices.append(v1)
			indices.append(v2)
			indices.append(v3)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_finish_flat_mesh(verts, colors, indices, "WarningRings", mat)

# ---------------------------------------------------------------- helpers

func get_labels() -> Array[Label3D]:
	return _labels

func get_checkpoint_index(s: float) -> int:
	var idx := 0
	for i in checkpoints.size():
		if s >= checkpoints[i]:
			idx = i + 1
	return idx

func get_ramp_hint(s: float) -> bool:
	for ramp in ramps:
		var s0: float = ramp["start"]
		var s1: float = ramp["end"]
		if s >= s0 - 8.0 and s <= s1 + 4.0:
			return true
	return false
