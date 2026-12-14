class_name SideArt
extends RefCounted

# 原创 2D 矢量绘制：主角「绯影」、青岩傀 / 玄岩傀、灯符灵；全部用运行时多边形 / 胶囊 / 渐变带绘制。
# 所有坐标为节点局部空间；角色坐标约定：x 向右，y 向下，原点在脚底。

const OUT := Color(0.055, 0.045, 0.10, 1.0)
const H_COAT := Color(0.16, 0.15, 0.29)
const H_COAT_D := Color(0.10, 0.09, 0.19)
const H_COAT_L := Color(0.27, 0.25, 0.47)
const H_TRIM := Color(0.94, 0.74, 0.37)
const H_TUNIC := Color(0.95, 0.89, 0.79)
const H_SKIN := Color(0.96, 0.84, 0.72)
const H_SKIN_D := Color(0.82, 0.66, 0.55)
const H_HAIR := Color(0.90, 0.93, 1.0)
const H_HAIR_D := Color(0.63, 0.70, 0.90)
const H_SCARF := Color(0.88, 0.18, 0.29)
const H_SCARF_L := Color(1.0, 0.42, 0.38)
const H_BOOT := Color(0.12, 0.11, 0.21)
const H_BLADE := Color(0.80, 0.94, 1.0)
const H_BLADE_W := Color(0.98, 1.0, 1.0)
const H_HILT := Color(0.30, 0.26, 0.44)
const H_EYE := Color(0.30, 0.85, 1.0)

const B_ROCK_D := Color(0.11, 0.26, 0.28)
const B_ROCK := Color(0.17, 0.40, 0.40)
const B_ROCK_L := Color(0.30, 0.60, 0.56)
const B_OUT := Color(0.04, 0.11, 0.13)
const B_TUSK := Color(0.95, 0.90, 0.77)
const B_SASH := Color(0.62, 0.17, 0.17)
const B_EYE := Color(1.0, 0.95, 0.78)

const E_ROCK_D := Color(0.14, 0.13, 0.27)
const E_ROCK := Color(0.23, 0.21, 0.42)
const E_ROCK_L := Color(0.42, 0.38, 0.67)
const E_OUT := Color(0.05, 0.04, 0.11)
const E_GOLD := Color(0.95, 0.76, 0.38)
const E_SASH := Color(0.70, 0.16, 0.24)
const E_EYE := Color(1.0, 0.86, 0.50)


static func _f(p: Vector2, facing: int) -> Vector2:
	return Vector2(p.x * float(facing), p.y)


static func _tint(c: Color, flash: float, ghost: Color) -> Color:
	if ghost.a > 0.001:
		return Color(ghost.r, ghost.g, ghost.b, ghost.a)
	if flash <= 0.001:
		return c
	return c.lerp(Color(1.0, 1.0, 1.0, c.a), clampf(flash, 0.0, 1.0) * 0.8)


static func _cap_pts(a: Vector2, b: Vector2, ra: float, rb: float, seg: int = 5) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var d := b - a
	var l := d.length()
	if l < 0.001:
		for i in range(seg * 2):
			var ang := TAU * float(i) / float(seg * 2)
			pts.append(a + Vector2(cos(ang), sin(ang)) * ra)
		return pts
	var dir := d / l
	var n := Vector2(-dir.y, dir.x)
	var base_a := atan2(n.y, n.x)
	for i in range(seg + 1):
		var ang := base_a + PI * float(i) / float(seg)
		pts.append(a + Vector2(cos(ang), sin(ang)) * ra)
	var base_b := atan2(-n.y, -n.x)
	for i in range(seg + 1):
		var ang := base_b + PI * float(i) / float(seg)
		pts.append(b + Vector2(cos(ang), sin(ang)) * rb)
	return pts


static func _poly(ci: SideBatch, pts: PackedVector2Array, fill: Color, outline: Color = Color(0, 0, 0, 0), ow: float = 2.2) -> void:
	if pts.size() < 3:
		return
	ci.draw_colored_polygon(pts, fill)
	if outline.a > 0.01 and ow > 0.0:
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		ci.draw_polyline(closed, outline, ow, true)


static func _cap(ci: SideBatch, a: Vector2, b: Vector2, ra: float, rb: float, fill: Color, outline: Color, ow: float = 2.2) -> void:
	_poly(ci, _cap_pts(a, b, ra, rb), fill, outline, ow)


static func _ellipse_pts(center: Vector2, rx: float, ry: float, n: int = 16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(n):
		var a := TAU * float(i) / float(n)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


static func _circle(ci: SideBatch, center: Vector2, r: float, fill: Color, outline: Color = Color(0, 0, 0, 0), ow: float = 2.2) -> void:
	ci.draw_circle(center, r, fill, true, -1.0, true)
	if outline.a > 0.01:
		ci.draw_arc(center, r, 0.0, TAU, 20, outline, ow, true)


static func _blob_pts(center: Vector2, rx: float, ry: float, seed: int, n: int = 10) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(n):
		var a := TAU * float(i) / float(n)
		var wob := 1.0 + 0.14 * sin(float(i) * 2.1 + float(seed) * 1.7) + 0.08 * sin(float(i) * 4.7 + float(seed) * 0.9)
		pts.append(center + Vector2(cos(a) * rx * wob, sin(a) * ry * wob))
	return pts


static func shadow(ci: SideBatch, rx: float, ry: float = 8.0, alpha: float = 0.30) -> void:
	ci.draw_colored_polygon(_ellipse_pts(Vector2(0, 0), rx, ry, 20), Color(0.02, 0.02, 0.05, alpha))


# ---------------- 主角 ----------------

static func hero_blade_tip_local(pose: Dictionary, facing: int) -> Vector2:
	var r: Dictionary = SidePose.fk(pose, SidePose.HERO_RIG)
	var tip: Vector2 = r["blade_tip"]
	return _f(tip, facing)


static func draw_hero(ci: SideBatch, pose: Dictionary, facing: int, scarf: PackedVector2Array, opts: Dictionary = {}) -> void:
	var flash: float = float(opts.get("flash", 0.0))
	var ghost: Color = opts.get("ghost", Color(0, 0, 0, 0))
	var glow: Color = opts.get("glow", Color(0, 0, 0, 0))
	var sway: float = float(opts.get("sway", 0.0))
	var is_ghost: bool = ghost.a > 0.001
	var r: Dictionary = SidePose.fk(pose, SidePose.HERO_RIG)
	var out_col: Color = Color(0, 0, 0, 0) if is_ghost else OUT
	var ow: float = 0.0 if is_ghost else 2.2

	var hip: Vector2 = _f(r["hip"], facing)
	var shoulder: Vector2 = _f(r["shoulder"], facing)
	var head_c: Vector2 = _f(r["head"], facing)
	var elbow_f: Vector2 = _f(r["elbow_f"], facing)
	var hand_f: Vector2 = _f(r["hand_f"], facing)
	var elbow_b: Vector2 = _f(r["elbow_b"], facing)
	var hand_b: Vector2 = _f(r["hand_b"], facing)
	var knee_f: Vector2 = _f(r["knee_f"], facing)
	var ankle_f: Vector2 = _f(r["ankle_f"], facing)
	var knee_b: Vector2 = _f(r["knee_b"], facing)
	var ankle_b: Vector2 = _f(r["ankle_b"], facing)
	var bdir: Vector2 = r["blade_dir"]
	bdir = Vector2(bdir.x * float(facing), bdir.y)

	# 1) 披风缎带（世界局部偏移，不翻转）
	if scarf.size() >= 2:
		_draw_scarf(ci, scarf, ghost, flash)

	# 2) 后臂 / 后腿（暗面）
	_cap(ci, shoulder, elbow_b, 9.5, 8.0, _tint(H_COAT_D, flash, ghost), out_col, ow)
	_cap(ci, elbow_b, hand_b, 8.0, 7.0, _tint(H_COAT_D, flash, ghost), out_col, ow)
	if not is_ghost:
		_circle(ci, hand_b, 5.0, _tint(H_BOOT, flash, ghost), out_col, 1.8)
	_cap(ci, hip, knee_b, 11.5, 9.0, _tint(H_COAT_D, flash, ghost), out_col, ow)
	_cap(ci, knee_b, ankle_b, 9.0, 7.0, _tint(H_COAT_D, flash, ghost), out_col, ow)
	_draw_foot(ci, ankle_b, facing, _tint(H_COAT_D, flash, ghost), out_col, ow, knee_b)

	# 3) 后摆衣摆
	var tail_sw := sway * 0.7
	var back_dir := Vector2(float(-facing), 0.0)
	var t0 := hip + Vector2(-4.0 * float(facing), -20.0)
	var t1 := hip + Vector2((16.0 + tail_sw * 0.3) * float(-facing), 20.0)
	var t2 := hip + Vector2((30.0 + tail_sw * 0.9) * float(-facing), 40.0)
	var t3 := hip + Vector2((6.0 + tail_sw * 0.4) * float(-facing), 30.0)
	var t4 := hip + Vector2(8.0 * float(facing), -2.0)
	_poly(ci, PackedVector2Array([t0, t1, t2, t3, t4]), _tint(H_COAT_D, flash, ghost), out_col, ow)

	# 4) 前腿 + 靴
	_cap(ci, hip, knee_f, 12.5, 9.5, _tint(H_COAT, flash, ghost), out_col, ow)
	_cap(ci, knee_f, ankle_f, 9.5, 7.2, _tint(H_COAT, flash, ghost), out_col, ow)
	_draw_foot(ci, ankle_f, facing, _tint(H_BOOT, flash, ghost), out_col, ow, knee_f)

	# 5) 躯干（外套 + 内衬 + 腰带 + 斜襟）
	var tdir: Vector2 = (shoulder - hip).normalized()
	var perp: Vector2 = Vector2(-tdir.y, tdir.x) * float(facing)  # 躯干前方
	var waist_l := hip - perp * 11.0
	var waist_r := hip + perp * 11.5
	var chest_l := shoulder - perp * 15.0
	var chest_r := shoulder + perp * 15.0
	var neck_l := shoulder + tdir * 7.0 - perp * 8.0
	var neck_r := shoulder + tdir * 7.0 + perp * 8.0
	_poly(ci, PackedVector2Array([waist_l, waist_r, chest_r, neck_r, neck_l, chest_l]),
		_tint(H_COAT, flash, ghost), out_col, ow)
	if not is_ghost:
		# 内衬 V 领
		_poly(ci, PackedVector2Array([
			shoulder + tdir * 5.0 - perp * 6.0,
			shoulder + tdir * 5.0 + perp * 6.0,
			shoulder - tdir * 12.0 + perp * 1.0,
		]), _tint(H_TUNIC, flash, ghost), out_col, 1.4)
		# 腰带
		_poly(ci, PackedVector2Array([
			hip + tdir * 8.0 - perp * 12.0, hip + tdir * 8.0 + perp * 12.5,
			hip - tdir * 1.0 + perp * 12.5, hip - tdir * 1.0 - perp * 12.0,
		]), _tint(H_TRIM, flash, ghost), OUT, 1.6)
		# 斜襟金边
		ci.draw_line(shoulder + tdir * 3.0 + perp * 8.0, hip + tdir * 26.0 - perp * 9.0,
			_tint(H_TRIM, flash, ghost), 2.4, true)
		# 衣摆前片
		_poly(ci, PackedVector2Array([
			hip + Vector2(4.0 * float(facing), -6.0),
			hip + Vector2(16.0 * float(facing), 22.0 + sway * 0.2),
			hip + Vector2(2.0 * float(facing), 18.0),
		]), _tint(H_COAT_L, flash, ghost), OUT, 1.8)

	# 6) 头部
	_cap(ci, shoulder, head_c + Vector2(0.0, 6.0), 6.0, 5.5, _tint(H_SKIN_D, flash, ghost), out_col, ow)
	_circle(ci, head_c, 14.0, _tint(H_SKIN, flash, ghost), out_col, ow)
	# 头发（后脑 + 呆毛 + 马尾）
	var hair_d := _tint(H_HAIR_D, flash, ghost)
	var hair_l := _tint(H_HAIR, flash, ghost)
	var hs := deg_to_rad(sway)
	var back_v := Vector2(-float(facing), 0.0)
	var up_v := Vector2(0.0, -1.0)
	var hb := head_c + Vector2(-10.0 * float(facing), -8.0)
	for i in range(3):
		var ang := hs + (float(i) - 1.0) * 0.28 + 2.55
		var ln := 30.0 - absf(float(i) - 1.0) * 7.0
		var dirp := Vector2(cos(ang) * float(-facing), sin(ang))
		var tip := hb + dirp * ln + up_v * 6.0
		_poly(ci, PackedVector2Array([
			hb + Vector2(0.0, -5.0), hb + Vector2(0.0, 6.0), tip,
		]), hair_l if i == 1 else hair_d, out_col, ow * 0.8)
	# 发帽
	var cap_pts := PackedVector2Array([
		head_c + Vector2(-14.0 * float(facing), 2.0),
		head_c + Vector2(-15.0 * float(facing), -8.0),
		head_c + Vector2(-8.0 * float(facing), -16.0),
		head_c + Vector2(2.0 * float(facing), -17.0),
		head_c + Vector2(11.0 * float(facing), -13.0),
		head_c + Vector2(10.0 * float(facing), -8.0),
		head_c + Vector2(3.0 * float(facing), -11.0),
		head_c + Vector2(-3.0 * float(facing), -7.0),
		head_c + Vector2(-8.0 * float(facing), 0.0),
	])
	_poly(ci, cap_pts, hair_l, out_col, ow)
	# 刘海尖
	_poly(ci, PackedVector2Array([
		head_c + Vector2(6.0 * float(facing), -12.0),
		head_c + Vector2(16.0 * float(facing), -6.0),
		head_c + Vector2(7.0 * float(facing), -4.0),
	]), hair_l, out_col, ow * 0.8)
	# 红色面巾
	_poly(ci, PackedVector2Array([
		head_c + Vector2(-12.0 * float(facing), 2.0),
		head_c + Vector2(13.0 * float(facing), 3.0),
		head_c + Vector2(11.0 * float(facing), 12.0),
		head_c + Vector2(-6.0 * float(facing), 13.0),
	]), _tint(H_SCARF, flash, ghost), out_col, ow * 0.8)
	# 面巾结（脖子处）
	_circle(ci, head_c + Vector2(-6.0 * float(facing), 13.0), 5.0, _tint(H_SCARF_L, flash, ghost), out_col, 1.6)
	if not is_ghost:
		# 眼睛 + 眉
		var eye := head_c + Vector2(7.0 * float(facing), -1.0)
		ci.draw_colored_polygon(PackedVector2Array([
			eye + Vector2(-3.0 * float(facing), 0.0),
			eye + Vector2(2.0 * float(facing), -2.4),
			eye + Vector2(3.0 * float(facing), 0.8),
			eye + Vector2(-2.0 * float(facing), 1.8),
		]), Color(0.08, 0.08, 0.16, 1.0))
		ci.draw_circle(eye + Vector2(0.8 * float(facing), -0.2), 1.5, H_EYE, true, -1.0, true)
		ci.draw_line(head_c + Vector2(2.0 * float(facing), -7.0), head_c + Vector2(11.0 * float(facing), -8.5),
			Color(0.10, 0.10, 0.18, 1.0), 2.2, true)

	# 7) 前臂 + 手
	_cap(ci, shoulder, elbow_f, 10.5, 8.5, _tint(H_COAT, flash, ghost), out_col, ow)
	_cap(ci, elbow_f, hand_f, 8.5, 7.2, _tint(H_COAT, flash, ghost), out_col, ow)
	if not is_ghost:
		# 手腕金环
		var wdir: Vector2 = (hand_f - elbow_f).normalized()
		var wp: Vector2 = Vector2(-wdir.y, wdir.x)
		ci.draw_line(hand_f - wdir * 4.0 + wp * 7.0, hand_f - wdir * 4.0 - wp * 7.0, _tint(H_TRIM, flash, ghost), 3.0, true)
	_circle(ci, hand_f, 5.2, _tint(H_BOOT, flash, ghost), out_col, 1.8)

	# 8) 剑
	var perp_b := Vector2(-bdir.y, bdir.x)
	var base := hand_f + bdir * 4.0
	var tip := hand_f + bdir * 76.0
	var blade_pts := PackedVector2Array([
		base + perp_b * 4.2, base + bdir * 34.0 + perp_b * 4.0, tip,
		base + bdir * 34.0 - perp_b * 4.0, base - perp_b * 4.2,
	])
	if glow.a > 0.001 and not is_ghost:
		var glow_pts := PackedVector2Array([
			base + perp_b * 11.0, tip, base - perp_b * 11.0,
		])
		ci.draw_colored_polygon(glow_pts, Color(glow.r, glow.g, glow.b, minf(0.42, glow.a)))
	if is_ghost:
		var gpts := PackedVector2Array([
			hand_f - bdir * 12.0 + perp_b * 2.5, tip, hand_f - bdir * 12.0 - perp_b * 2.5,
		])
		ci.draw_colored_polygon(gpts, ghost)
	else:
		# 握柄 + 护手
		_cap(ci, hand_f - bdir * 14.0, hand_f + bdir * 2.0, 3.0, 3.0, _tint(H_HILT, flash, ghost), OUT, 1.8)
		ci.draw_line(hand_f + bdir * 3.0 + perp_b * 10.0, hand_f + bdir * 3.0 - perp_b * 10.0,
			_tint(H_TRIM, flash, ghost), 3.4, true)
		# 剑身（双色渐变）
		var bc := PackedColorArray([
			_tint(H_BLADE, flash, ghost), _tint(H_BLADE_W, flash, ghost), Color(1, 1, 1, 1),
			_tint(H_BLADE, flash, ghost), _tint(H_BLADE, flash, ghost),
		])
		ci.draw_polygon(blade_pts, bc)
		ci.draw_polyline(PackedVector2Array([base + perp_b * 4.2, base + bdir * 34.0 + perp_b * 4.0, tip,
			base + bdir * 34.0 - perp_b * 4.0, base - perp_b * 4.2, base + perp_b * 4.2]), OUT, 1.8, true)
		if glow.a > 0.001:
			ci.draw_line(base + bdir * 6.0, tip, Color(1, 1, 1, 0.9), 2.2, true)


static func _draw_foot(ci: SideBatch, ankle: Vector2, facing: int, fill: Color, outline: Color, ow: float, knee: Vector2) -> void:
	var fdir := Vector2(float(facing), 0.0)
	var shin_dir := (ankle - knee).normalized()
	var down := Vector2(0.0, 1.0) if shin_dir.y > 0.3 else Vector2(0.0, 0.6)
	var pts := PackedVector2Array([
		ankle + Vector2(-4.0 * float(facing), -6.0),
		ankle + fdir * 10.0 + Vector2(0.0, -5.0),
		ankle + fdir * 16.0 + Vector2(0.0, 2.0),
		ankle + Vector2(-4.0 * float(facing), 4.0),
	])
	_poly(ci, pts, fill, outline, ow)


static func _draw_scarf(ci: SideBatch, pts: PackedVector2Array, ghost: Color, flash: float) -> void:
	var n := pts.size()
	if n < 2:
		return
	var is_ghost := ghost.a > 0.001
	# 逐段粗线 + 关节点：任何弯曲都不会触发多边形三角化失败
	for i in range(n - 1):
		var seg := pts[i + 1] - pts[i]
		if seg.length() < 0.4:
			continue
		var t0 := float(i) / float(n - 1)
		var t1 := float(i + 1) / float(n - 1)
		var c0 := _scarf_color(t0, ghost, flash)
		var c1 := _scarf_color(t1, ghost, flash)
		var w0 := lerpf(9.0, 3.0, t0)
		var w1 := lerpf(9.0, 3.0, t1)
		ci.draw_line(pts[i], pts[i + 1], c0.lerp(c1, 0.5), (w0 + w1) * 0.5, true)
		ci.draw_circle(pts[i], w0 * 0.5, c0, true, -1.0, true)
		if i == n - 2:
			ci.draw_circle(pts[i + 1], w1 * 0.5, c1, true, -1.0, true)
	if not is_ghost:
		var hi := PackedVector2Array()
		for i in range(n):
			hi.append(pts[i] + Vector2(0.0, -1.5))
		ci.draw_polyline(hi, Color(1.0, 0.72, 0.55, 0.45), 1.5, true)


static func _scarf_color(t: float, ghost: Color, flash: float) -> Color:
	var is_ghost := ghost.a > 0.001
	var c := H_SCARF.lerp(H_SCARF_L, t)
	if is_ghost:
		c = ghost
	else:
		c = c.lerp(Color.WHITE, flash)
		c.a = 1.0 - t * 0.25
		return c
	c.a = ghost.a * (1.0 - t * 0.55)
	return c


# ---------------- 石傀（brute / elite） ----------------

static func draw_brute(ci: SideBatch, kind: String, pose: Dictionary, facing: int, flash: float, hp_ratio: float) -> void:
	var elite: bool = kind == "elite"
	var r: Dictionary = SidePose.fk(pose, SidePose.enemy_rig(kind))
	var out_col: Color = E_OUT if elite else B_OUT
	var c_d: Color = E_ROCK_D if elite else B_ROCK_D
	var c_m: Color = E_ROCK if elite else B_ROCK
	var c_l: Color = E_ROCK_L if elite else B_ROCK_L
	var c_sash: Color = E_SASH if elite else B_SASH
	var c_eye: Color = E_EYE if elite else B_EYE
	var ow: float = 2.6

	var hip: Vector2 = _f(r["hip"], facing)
	var shoulder: Vector2 = _f(r["shoulder"], facing)
	var head_c: Vector2 = _f(r["head"], facing)
	var elbow_f: Vector2 = _f(r["elbow_f"], facing)
	var hand_f: Vector2 = _f(r["hand_f"], facing)
	var elbow_b: Vector2 = _f(r["elbow_b"], facing)
	var hand_b: Vector2 = _f(r["hand_b"], facing)
	var knee_f: Vector2 = _f(r["knee_f"], facing)
	var ankle_f: Vector2 = _f(r["ankle_f"], facing)
	var knee_b: Vector2 = _f(r["knee_b"], facing)
	var ankle_b: Vector2 = _f(r["ankle_b"], facing)
	var tdir: Vector2 = (shoulder - hip).normalized()
	var mid := hip.lerp(shoulder, 0.55)
	var fwd := Vector2(float(facing), 0.0)

	shadow(ci, 64.0 if elite else 52.0, 10.0, 0.32)

	# 后腿 / 后臂
	_cap(ci, hip + Vector2(0, 4), knee_b, 14.0 if elite else 11.5, 12.0 if elite else 10.0, _tint(c_d, flash, Color(0, 0, 0, 0)), out_col, ow)
	_cap(ci, knee_b, ankle_b, 12.0 if elite else 10.0, 11.0 if elite else 9.0, _tint(c_d, flash, Color(0, 0, 0, 0)), out_col, ow)
	_cap(ci, shoulder, elbow_b, 13.0 if elite else 11.0, 12.0 if elite else 10.0, _tint(c_d, flash, Color(0, 0, 0, 0)), out_col, ow)
	_cap(ci, elbow_b, hand_b, 12.0 if elite else 10.0, 15.0 if elite else 13.0, _tint(c_d, flash, Color(0, 0, 0, 0)), out_col, ow)
	_circle(ci, hand_b, 20.0 if elite else 17.0, _tint(c_d, flash, Color(0, 0, 0, 0)), out_col, ow)

	# 下身岩块
	_poly(ci, _blob_pts(hip + Vector2(0, 2), 30.0 if elite else 25.0, 22.0 if elite else 19.0, 3 if elite else 1),
		_tint(c_m, flash, Color(0, 0, 0, 0)), out_col, ow)
	# 红色腰带/兜裆布
	var sway := sin(float(pose.get("hip_x", 0.0)) * 0.3 + 1.3) * 2.0
	var sash_pts := PackedVector2Array([
		hip + Vector2(-16.0 * float(facing), -6.0),
		hip + Vector2(18.0 * float(facing), -8.0),
		hip + Vector2(22.0 * float(facing), 8.0),
		hip + Vector2(6.0 * float(facing) + sway, 30.0),
		hip + Vector2(-12.0 * float(facing), 10.0),
	])
	_poly(ci, sash_pts, _tint(c_sash, flash, Color(0, 0, 0, 0)), out_col, ow * 0.8)

	# 前腿
	_cap(ci, hip + Vector2(0, 4), knee_f, 15.0 if elite else 12.5, 13.0 if elite else 11.0, _tint(c_m, flash, Color(0, 0, 0, 0)), out_col, ow)
	_cap(ci, knee_f, ankle_f, 13.0 if elite else 11.0, 12.0 if elite else 10.0, _tint(c_m, flash, Color(0, 0, 0, 0)), out_col, ow)
	# 脚掌
	var foot := PackedVector2Array([
		ankle_f + Vector2(-10.0 * float(facing), -4.0),
		ankle_f + Vector2(18.0 * float(facing), -2.0),
		ankle_f + Vector2(24.0 * float(facing), 6.0),
		ankle_f + Vector2(-12.0 * float(facing), 6.0),
	])
	_poly(ci, foot, _tint(c_l, flash, Color(0, 0, 0, 0)), out_col, ow)

	# 胸/背大岩块（不规则）
	_poly(ci, _blob_pts(mid, 38.0 if elite else 31.0, 34.0 if elite else 28.0, 7 if elite else 5, 11),
		_tint(c_m, flash, Color(0, 0, 0, 0)), out_col, ow)
	_poly(ci, _blob_pts(mid + Vector2(-8.0 * float(facing), -10.0), 20.0 if elite else 16.0, 18.0 if elite else 14.0, 11 if elite else 9, 8),
		_tint(c_l, flash, Color(0, 0, 0, 0)), Color(0, 0, 0, 0), 0.0)
	# 精英金裂纹
	if elite:
		ci.draw_polyline(PackedVector2Array([
			mid + Vector2(-18.0 * float(facing), -18.0),
			mid + Vector2(-4.0 * float(facing), -6.0),
			mid + Vector2(10.0 * float(facing), -14.0),
			mid + Vector2(22.0 * float(facing), 2.0),
		]), _tint(E_GOLD, flash, Color(0, 0, 0, 0)), 2.6, true)

	# 头部大岩块 + 角/牙 + 眼睛
	_poly(ci, _blob_pts(head_c, 24.0 if elite else 21.0, 21.0 if elite else 19.0, 13 if elite else 4, 9),
		_tint(c_l, flash, Color(0, 0, 0, 0)), out_col, ow)
	# 角
	var horn_l := PackedVector2Array([
		head_c + Vector2(-12.0 * float(facing), -14.0),
		head_c + Vector2(-18.0 * float(facing), -38.0 if elite else -32.0),
		head_c + Vector2(-2.0 * float(facing), -17.0),
	])
	_poly(ci, horn_l, _tint(B_TUSK, flash, Color(0, 0, 0, 0)), out_col, ow * 0.8)
	var horn_r := PackedVector2Array([
		head_c + Vector2(10.0 * float(facing), -16.0),
		head_c + Vector2(22.0 * float(facing), -36.0 if elite else -30.0),
		head_c + Vector2(20.0 * float(facing), -12.0),
	])
	_poly(ci, horn_r, _tint(B_TUSK, flash, Color(0, 0, 0, 0)), out_col, ow * 0.8)
	# 眼睛（发光缝隙）
	if elite:
		ci.draw_colored_polygon(PackedVector2Array([
			head_c + Vector2(4.0 * float(facing), -5.0),
			head_c + Vector2(20.0 * float(facing), -9.0),
			head_c + Vector2(19.0 * float(facing), -2.0),
			head_c + Vector2(6.0 * float(facing), 0.0),
		]), _tint(c_eye, flash, Color(0, 0, 0, 0)))
	else:
		ci.draw_colored_polygon(PackedVector2Array([
			head_c + Vector2(6.0 * float(facing), -4.0),
			head_c + Vector2(18.0 * float(facing), -7.0),
			head_c + Vector2(17.0 * float(facing), -1.0),
			head_c + Vector2(7.0 * float(facing), 1.0),
		]), _tint(c_eye, flash, Color(0, 0, 0, 0)))
	ci.draw_circle(head_c + Vector2(12.0 * float(facing), -3.0), 2.4, Color(0.90, 0.20, 0.20, 1.0), true, -1.0, true)
	# 下颌 + 獠牙
	_poly(ci, PackedVector2Array([
		head_c + Vector2(-4.0 * float(facing), 6.0),
		head_c + Vector2(22.0 * float(facing), 5.0),
		head_c + Vector2(16.0 * float(facing), 16.0),
		head_c + Vector2(0.0 * float(facing), 17.0),
	]), _tint(c_d, flash, Color(0, 0, 0, 0)), out_col, ow * 0.8)
	_poly(ci, PackedVector2Array([
		head_c + Vector2(18.0 * float(facing), 8.0),
		head_c + Vector2(24.0 * float(facing), 22.0),
		head_c + Vector2(10.0 * float(facing), 13.0),
	]), _tint(B_TUSK, flash, Color(0, 0, 0, 0)), out_col, ow * 0.7)
	_poly(ci, PackedVector2Array([
		head_c + Vector2(0.0 * float(facing), 9.0),
		head_c + Vector2(2.0 * float(facing), 22.0),
		head_c + Vector2(-8.0 * float(facing), 13.0),
	]), _tint(B_TUSK, flash, Color(0, 0, 0, 0)), out_col, ow * 0.7)

	# 前臂 + 大拳
	_cap(ci, shoulder, elbow_f, 14.0 if elite else 12.0, 13.0 if elite else 11.0, _tint(c_m, flash, Color(0, 0, 0, 0)), out_col, ow)
	_cap(ci, elbow_f, hand_f, 13.0 if elite else 11.0, 16.0 if elite else 14.0, _tint(c_m, flash, Color(0, 0, 0, 0)), out_col, ow)
	_poly(ci, _blob_pts(hand_f, 22.0 if elite else 18.0, 21.0 if elite else 17.0, 17 if elite else 6, 8),
		_tint(c_l, flash, Color(0, 0, 0, 0)), out_col, ow)
	if elite:
		ci.draw_polyline(PackedVector2Array([
			hand_f + Vector2(-10.0 * float(facing), -8.0),
			hand_f + Vector2(4.0 * float(facing), 0.0),
			hand_f + Vector2(12.0 * float(facing), -8.0),
		]), _tint(E_GOLD, flash, Color(0, 0, 0, 0)), 2.4, true)

	# 受压血条
	var bh: float = 214.0 if elite else 162.0
	var half: float = 46.0 if elite else 36.0
	var bar_y := -bh
	ci.draw_rect(Rect2(-half - 1.0, bar_y - 1.0, half * 2.0 + 2.0, 8.0), Color(0.03, 0.03, 0.06, 0.72))
	ci.draw_rect(Rect2(-half, bar_y, half * 2.0 * clampf(hp_ratio, 0.0, 1.0), 6.0),
		Color(1.0, 0.78, 0.36, 1.0) if elite else Color(0.35, 0.82, 0.72, 1.0))


# ---------------- 灯符灵（wisp） ----------------

static func draw_wisp(ci: SideBatch, t: float, tilt: float, flash: float, hp_ratio: float, aim: float, dead: float) -> void:
	var bob := sin(t * 2.4) * 6.0
	var base := Vector2(0.0, -34.0 + bob)
	var alpha := 1.0 - dead
	var paper := Color(0.96, 0.92, 0.82, alpha).lerp(Color(1, 1, 1, alpha), flash)
	var paper_d := Color(0.80, 0.74, 0.62, alpha).lerp(Color(1, 1, 1, alpha), flash)
	var red := Color(0.86, 0.28, 0.26, alpha)
	var gold := Color(1.0, 0.80, 0.42, alpha)
	var out_col := Color(0.08, 0.06, 0.12, alpha * 0.9)
	var rot := deg_to_rad(tilt)
	var f := Vector2(cos(rot), sin(rot))
	var up := Vector2(-sin(rot), cos(rot))

	shadow(ci, 22.0, 5.0, 0.20 * alpha)
	if dead > 0.0:
		# 死亡：纸片散开
		for i in range(6):
			var a := TAU * float(i) / 6.0 + t * 2.0
			var p := base + Vector2(cos(a), sin(a)) * (18.0 + 40.0 * dead)
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-5, -4), p + Vector2(5, -3), p + Vector2(4, 5), p + Vector2(-4, 4)]),
				Color(paper.r, paper.g, paper.b, paper.a * 0.8))
		return

	# 纸灯笼本体（六边形）
	var lantern := PackedVector2Array()
	for i in range(6):
		var a2 := TAU * float(i) / 6.0 + PI / 6.0
		lantern.append(base + f * (cos(a2) * 20.0) + up * (sin(a2) * 25.0))
	_poly(ci, lantern, paper, out_col, 2.2)
	# 灯笼上下盖
	ci.draw_colored_polygon(PackedVector2Array([
		base + up * 25.0 - f * 10.0, base + up * 29.0, base + up * 25.0 + f * 10.0,
	]), paper_d)
	ci.draw_colored_polygon(PackedVector2Array([
		base - up * 25.0 - f * 9.0, base - up * 30.0, base - up * 25.0 + f * 9.0,
	]), paper_d)
	# 红符带 + 符纹
	ci.draw_colored_polygon(PackedVector2Array([
		base - f * 21.0 + up * 4.0, base + f * 21.0 + up * 4.0,
		base + f * 21.0 - up * 4.0, base - f * 21.0 - up * 4.0,
	]), red)
	ci.draw_line(base + up * 13.0, base - up * 15.0, red, 2.6, true)
	ci.draw_line(base + up * 13.0 - f * 6.0, base + up * 13.0 + f * 6.0, red, 2.4, true)
	ci.draw_line(base - up * 8.0 - f * 5.0, base - up * 8.0 + f * 5.0, red, 2.2, true)
	# 芯火
	var pulse := 0.8 + 0.2 * sin(t * 7.0)
	ci.draw_circle(base, 7.0 * pulse, Color(gold.r, gold.g, gold.b, 0.85), true, -1.0, true)
	ci.draw_circle(base, 3.2 * pulse, Color(1, 1, 1, 0.95), true, -1.0, true)
	# 蓄力预告：变红/扩张光晕
	if aim > 0.01:
		ci.draw_arc(base, 22.0 + 12.0 * aim, 0.0, TAU, 20, Color(1.0, 0.45, 0.3, 0.75 * aim), 3.0, true)
	# 环绕符纸（3 张）
	for i in range(3):
		var a3 := t * 1.8 + float(i) * TAU / 3.0
		var p := base + Vector2(cos(a3) * 34.0, sin(a3) * 12.0 - 4.0)
		var sz := 6.0 + 1.5 * sin(a3 * 2.0)
		ci.draw_colored_polygon(PackedVector2Array([
			p + Vector2(-sz, -sz * 1.6), p + Vector2(sz, -sz * 1.4),
			p + Vector2(sz, sz * 1.6), p + Vector2(-sz, sz * 1.4),
		]), paper_d)
		ci.draw_line(p + Vector2(0, -sz * 1.2), p + Vector2(0, sz * 1.2), red, 1.6, true)

	# 血条
	var bar_y := -108.0
	ci.draw_rect(Rect2(-25.0, bar_y - 1.0, 52.0, 7.0), Color(0.03, 0.03, 0.06, 0.72))
	ci.draw_rect(Rect2(-24.0, bar_y, 48.0 * clampf(hp_ratio, 0.0, 1.0), 5.0), Color(0.95, 0.55, 0.35, 1.0))
