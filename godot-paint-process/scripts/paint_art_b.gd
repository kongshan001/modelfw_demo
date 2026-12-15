class_name PaintArtB
extends RefCounted

# Scheme B 「结构色块」 stroke recipes for 《云海星鲸》 (original artwork).
# Construction geometry sketch -> clean single-pass lineart (+ pastel washes) ->
# flat cel fills -> hard-edge shadow shapes -> late stipple/detail burst (warp 0.62).



static func _sk(ink: Color, dark: bool) -> Color:
	if dark:
		return ink.lerp(Color(0.60, 0.74, 0.92), 0.5)
	return ink.lerp(Color(0.30, 0.44, 0.62), 0.55)


static func _line_col(ink: Color, dark: bool) -> Color:
	if dark:
		return ink
	return ink.lerp(Color(0.16, 0.25, 0.42), 0.45)


static func _pt(pts: PackedVector2Array, f: float) -> Vector2:
	return PaintScene._sample_frac(pts, f)


static func _rot_pt(c: Vector2, offset: Vector2, deg: float) -> Vector2:
	return c + offset.rotated(deg_to_rad(deg))


static func _spiral(c: Vector2, r0: float, r1: float, turns: float, n: int, phase: float, sy: float = 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n + 1:
		var f := float(i) / float(n)
		var ang := phase + f * turns * TAU
		var rr := lerpf(r0, r1, f)
		out.append(c + Vector2(cos(ang) * rr, sin(ang) * rr * sy))
	return out


# ---------------------------------------------------------------------------
# Stage 1 — 构图草稿 (construction geometry: ellipses, axes, ticks)
# ---------------------------------------------------------------------------
static func sketch(rng: RandomNumberGenerator, ink: Color, dark: bool, Sx: Dictionary, dens: float) -> Array:
	var buf: Array = []
	var sk := _sk(ink, dark)
	var sa := 0.62
	var moon_c: Vector2 = Sx["moon_c"]
	var moon_r: float = float(Sx["moon_r"])

	# body construction: big ellipse + inner ellipse + axis + cross
	var bc := Vector2(560, 428)
	PaintPlan.add_stroke(buf, PaintPlan.arc(bc, 302, 170, 0, 368, 44, -7.0), sk, 2.6, sa, 0.6)
	PaintPlan.add_stroke(buf, PaintPlan.arc(bc + Vector2(-6, 26), 252, 108, 0, 360, 36, -5.0), sk, 2.2, sa * 0.85, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(236, 534), Vector2(884, 396)]), sk, 2.4, sa, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([_rot_pt(bc, Vector2(0, -196), -7.0), _rot_pt(bc, Vector2(0, 200), -7.0)]), sk, 2.2, sa * 0.85, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([_rot_pt(bc, Vector2(-300, 0), -7.0), _rot_pt(bc, Vector2(300, 0), -7.0)]), sk, 2.0, sa * 0.7, 0.6)
	PaintPlan.dot(buf, bc, 3.0, sk, sa)

	# head circle + crosshair + eye circle
	var hc := Vector2(742, 412)
	PaintPlan.add_stroke(buf, PaintPlan.arc(hc, 88, 88, 0, 362, 36), sk, 2.6, sa, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([hc + Vector2(-102, 0), hc + Vector2(102, 0)]), sk, 2.0, sa * 0.8, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([hc + Vector2(0, -102), hc + Vector2(0, 102)]), sk, 2.0, sa * 0.8, 0.6)
	PaintPlan.add_stroke(buf, PaintPlan.arc(Sx["eye_c"], 16, 16, 0, 360, 14), sk, 2.4, sa, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([Sx["eye_c"] + Vector2(-22, 0), Sx["eye_c"] + Vector2(22, 0)]), sk, 1.8, sa * 0.7, 0.6)

	# tail ellipse + flukes axes
	var tc := Vector2(196, 520)
	PaintPlan.add_stroke(buf, PaintPlan.arc(tc, 64, 46, 0, 360, 24, -25.0), sk, 2.4, sa, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(250, 514), Vector2(130, 450)]), sk, 2.2, sa * 0.85, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(250, 522), Vector2(126, 586)]), sk, 2.2, sa * 0.85, 0.6)

	# fin ellipse + axis; dorsal triangle; horn triangle + ticks
	PaintPlan.add_stroke(buf, PaintPlan.arc(Vector2(604, 606), 30, 78, 0, 360, 24, 24.0), sk, 2.4, sa, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(566, 536), Vector2(660, 680)]), sk, 2.0, sa * 0.8, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(498, 324), Vector2(456, 244), Vector2(540, 308), Vector2(498, 324)]), sk, 2.2, sa, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(812, 350), Vector2(903, 214)]), sk, 2.2, sa, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(830, 362), Vector2(904, 216)]), sk, 2.2, sa, 0.6)
	for k in 4:
		var f := 0.18 + 0.22 * float(k)
		PaintPlan.add_stroke(buf, PackedVector2Array([_pt(Sx["horn_up"], f), _pt(Sx["horn_lo"], f)]), sk, 2.0, sa * 0.8, 0.6)

	# moon: circle + diameters + inner arc + radius ticks
	PaintPlan.add_stroke(buf, PaintPlan.arc(moon_c, moon_r, moon_r, 0, 362, 46), sk, 2.6, sa, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([moon_c + Vector2(-moon_r, 0), moon_c + Vector2(moon_r, 0)]), sk, 2.0, sa * 0.8, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([moon_c + Vector2(0, -moon_r), moon_c + Vector2(0, moon_r)]), sk, 2.0, sa * 0.8, 0.6)
	PaintPlan.add_stroke(buf, PaintPlan.arc(moon_c, moon_r * 0.58, moon_r * 0.58, 190, 350, 20), sk, 2.0, sa * 0.75, 0.6)
	for k in 4:
		var ang := deg_to_rad(45.0 * float(k) + 20.0)
		var dir := Vector2(cos(ang), sin(ang))
		PaintPlan.add_stroke(buf, PackedVector2Array([moon_c + dir * 16, moon_c + dir * (moon_r + 16)]), sk, 1.8, sa * 0.65, 0.6)

	# ribbons: centerline + width ticks + offset guide arcs
	for ridx in 2:
		var rib: PackedVector2Array = Sx["rib1"] if ridx == 0 else Sx["rib2"]
		var half: float = 16.0 if ridx == 0 else 10.0
		PaintPlan.add_stroke(buf, rib, sk, 2.4, sa, 0.6)
		for k in 5:
			var f := 0.1 + 0.2 * float(k)
			var c := _pt(rib, f)
			var tan := (_pt(rib, minf(1.0, f + 0.02)) - c).normalized()
			var nrm := Vector2(-tan.y, tan.x)
			PaintPlan.add_stroke(buf, PackedVector2Array([c - nrm * half, c + nrm * half]), sk, 2.0, sa * 0.8, 0.6)
		for sgn in [-1.0, 1.0]:
			var sub := PaintPlan.sub_poly(PaintPlan.offset_poly(rib, half * float(sgn)), 0.06, 0.55)
			PaintPlan.add_stroke(buf, sub, sk, 2.0, sa * 0.7, 0.65)

	# clouds: circles + baseline + axis ticks
	for c in Sx["clouds"]:
		var cc: Vector2 = c[0]
		var rr: float = float(c[1])
		PaintPlan.add_stroke(buf, PaintPlan.arc(cc, rr, rr, 0, 360, 26), sk, 2.4, sa, 0.6)
		PaintPlan.add_stroke(buf, PackedVector2Array([cc + Vector2(0, -rr), cc + Vector2(0, 8)]), sk, 1.8, sa * 0.65, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(40, 920), Vector2(500, 920)]), sk, 2.2, sa * 0.85, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(500, 920), Vector2(960, 920)]), sk, 2.2, sa * 0.85, 0.6)

	# lighthouse: box edges + axis + roof + beam wedge
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(814, 624), Vector2(802, 764)]), sk, 2.4, sa, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(836, 624), Vector2(850, 764)]), sk, 2.4, sa, 0.6)
	for gy in [624.0, 614.0, 764.0]:
		PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(798, gy), Vector2(854, gy)]), sk, 2.0, sa * 0.85, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(808, 592), Vector2(826, 566), Vector2(844, 592)]), sk, 2.2, sa, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(808, 592), Vector2(844, 592)]), sk, 2.2, sa, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([Sx["beam_apex"], Sx["beam_top"]]), sk, 2.0, sa * 0.85, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([Sx["beam_apex"], Sx["beam_bot"]]), sk, 2.0, sa * 0.85, 0.6)
	var dr: Rect2 = Sx["lh_door"]
	PaintPlan.add_stroke(buf, PackedVector2Array([dr.position, Vector2(dr.end.x, dr.position.y), dr.end]), sk, 2.0, sa * 0.8, 0.6)

	# sky: crosses, birds, lantern circles
	for k in 5:
		var sp: Vector2 = Sx["stars"][k][0]
		var sz: float = float(Sx["stars"][k][1])
		PaintPlan.add_stroke(buf, PackedVector2Array([sp + Vector2(-sz, 0), sp + Vector2(sz, 0)]), sk, 2.0, sa * 0.85, 0.6)
		PaintPlan.add_stroke(buf, PackedVector2Array([sp + Vector2(0, -sz), sp + Vector2(0, sz)]), sk, 2.0, sa * 0.85, 0.6)
	for b in Sx["birds"]:
		var bp: Vector2 = b
		PaintPlan.add_stroke(buf, PackedVector2Array([bp + Vector2(-12, -5), bp, bp + Vector2(12, -5)]), sk, 2.0, sa * 0.85, 0.6)
	for ln in Sx["lanterns"]:
		var lc: Vector2 = ln[0]
		var lr: float = float(ln[1])
		PaintPlan.add_stroke(buf, PaintPlan.arc(lc, lr, lr * 0.9, 0, 360, 14), sk, 2.2, sa * 0.9, 0.6)
		PaintPlan.add_stroke(buf, PackedVector2Array([lc + Vector2(0, -lr - 4), lc + Vector2(0, lr + 4)]), sk, 1.8, sa * 0.7, 0.6)
	return buf


# ---------------------------------------------------------------------------
# Stage 2 — 正式线稿 (clean single-pass lineart + pastel washes)
# ---------------------------------------------------------------------------
static func line(rng: RandomNumberGenerator, ink: Color, dark: bool, Sx: Dictionary, dens: float) -> Array:
	var buf: Array = []
	var col := _line_col(ink, dark)
	var moon_c: Vector2 = Sx["moon_c"]
	var moon_r: float = float(Sx["moon_r"])

	# clean single-pass outlines
	PaintPlan.add_stroke(buf, Sx["back"], col, 2.4, 0.9, 0.55)
	PaintPlan.add_stroke(buf, Sx["front"], col, 2.4, 0.9, 0.55)
	PaintPlan.add_stroke(buf, Sx["belly"], col, 2.4, 0.9, 0.55)
	for key in ["tail_up", "tail_lo", "fin", "dorsal"]:
		var loop_pts: PackedVector2Array = (Sx[key] as PackedVector2Array).duplicate()
		loop_pts.append(loop_pts[0])
		PaintPlan.add_stroke(buf, loop_pts, col, 2.4, 0.9, 0.55)
	PaintPlan.add_stroke(buf, Sx["horn_up"], col, 2.4, 0.9, 0.55)
	PaintPlan.add_stroke(buf, Sx["horn_lo"], col, 2.4, 0.9, 0.55)
	for k in 4:
		var f := 0.18 + 0.22 * float(k)
		PaintPlan.add_stroke(buf, PackedVector2Array([_pt(Sx["horn_up"], f), _pt(Sx["horn_lo"], f)]), col, 2.0, 0.85, 0.6)
	var eye_c: Vector2 = Sx["eye_c"]
	PaintPlan.add_stroke(buf, PaintPlan.arc(eye_c, 15, 15, 0, 360, 20), col, 2.6, 0.92, 0.6)
	PaintPlan.add_stroke(buf, PaintPlan.arc(eye_c, 8, 8.5, 0, 360, 14), col, 2.0, 0.85, 0.6)
	PaintPlan.add_stroke(buf, PaintPlan.sub_poly(Sx["mouth"], 0.0, 1.0), col, 2.6, 0.88, 0.6)
	for gr in Sx["grooves"]:
		PaintPlan.add_stroke(buf, gr, col, 2.0, 0.75, 0.6)
	for i in range(1, Sx["spots"].size()):
		if i % 3 == 1:
			PaintPlan.add_stroke(buf, PackedVector2Array([Sx["spots"][i - 1], Sx["spots"][i]]), col, 1.4, 0.4, 0.6)
	for sp in Sx["spots"]:
		PaintPlan.add_stroke(buf, PaintPlan.arc(sp, 5, 5, 0, 360, 8), col, 2.0, 0.85, 0.6)

	PaintPlan.add_stroke(buf, PaintPlan.arc(moon_c, moon_r, moon_r, 0, 360, 46), col, 2.6, 0.9, 0.55)
	for cr in Sx["craters"]:
		PaintPlan.add_stroke(buf, PaintPlan.arc(cr[0], float(cr[1]), float(cr[2]), 0, 360, 14), col, 2.2, 0.85, 0.6)
	for rdix in 2:
		var rib: PackedVector2Array = Sx["rib1"] if rdix == 0 else Sx["rib2"]
		var half: float = 14.0 if rdix == 0 else 9.0
		PaintPlan.add_stroke(buf, PaintPlan.offset_poly(rib, half), col, 2.2, 0.85, 0.55)
		PaintPlan.add_stroke(buf, PaintPlan.offset_poly(rib, -half), col, 2.2, 0.85, 0.55)
		PaintPlan.add_stroke(buf, PaintPlan.sub_poly(rib, 0.1, 0.55), col, 1.8, 0.6, 0.65)
	for c in Sx["clouds"]:
		PaintPlan.add_stroke(buf, PaintScene.cloud_bump_arc(c, 0.0, 184.0, 356.0, 14), col, 2.4, 0.88, 0.55)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(40, 920), Vector2(500, 920)]), col, 2.4, 0.88, 0.55)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(500, 920), Vector2(960, 920)]), col, 2.4, 0.88, 0.55)
	for k in 3:
		var cc: Vector2 = Sx["clouds"][1 + k * 2][0]
		PaintPlan.add_stroke(buf, _spiral(cc + Vector2(0, -4), 6, 30, 1.05, 18, 0.4 + k, 0.7), col, 1.8, 0.6, 0.65)

	# lighthouse
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(814, 624), Vector2(802, 764)]), col, 2.6, 0.9, 0.55)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(836, 624), Vector2(850, 764)]), col, 2.6, 0.9, 0.55)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(806, 614), Vector2(846, 614), Vector2(846, 624), Vector2(806, 624), Vector2(806, 614)]), col, 2.2, 0.88, 0.55)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(816, 592), Vector2(836, 592), Vector2(836, 614), Vector2(816, 614), Vector2(816, 592)]), col, 2.2, 0.88, 0.55)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(808, 592), Vector2(826, 566), Vector2(844, 592), Vector2(808, 592)]), col, 2.6, 0.9, 0.55)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(826, 566), Vector2(826, 552)]), col, 2.0, 0.85, 0.6)
	for gy in [662.0, 688.0, 712.0, 738.0]:
		var xr := PaintArtA._x_range_at_y(Sx["tower_poly"], gy)
		PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(xr.x, gy), Vector2(xr.y, gy)]), col, 2.2, 0.85, 0.6)
	for wr in Sx["lh_windows"]:
		var rect: Rect2 = wr
		PaintPlan.add_stroke(buf, PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y), rect.position]), col, 2.0, 0.85, 0.6)
	var door: Rect2 = Sx["lh_door"]
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(door.position.x, door.end.y), door.position, Vector2(door.end.x, door.position.y), Vector2(door.end.x, door.end.y)]), col, 2.2, 0.85, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([Sx["beam_apex"], Sx["beam_top"]]), col, 2.0, 0.7, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([Sx["beam_apex"], Sx["beam_bot"]]), col, 2.0, 0.7, 0.6)
	for ln in Sx["lanterns"]:
		var lc: Vector2 = ln[0]
		var lr: float = float(ln[1])
		PaintPlan.add_stroke(buf, PaintPlan.arc(lc, lr, lr * 0.82, 180, 360, 12), col, 2.2, 0.85, 0.6)
		PaintPlan.add_stroke(buf, PackedVector2Array([lc + Vector2(-lr, 0), lc + Vector2(lr, 0)]), col, 2.0, 0.8, 0.6)
		for k in 2:
			var tx := lc.x - lr * 0.35 + lr * 0.35 * k
			PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(tx, lc.y), Vector2(tx - 2 + k * 4, lc.y + lr * 1.6)]), col, 1.8, 0.7, 0.65)
	for b in Sx["birds"]:
		var bp: Vector2 = b
		PaintPlan.add_stroke(buf, PackedVector2Array([bp + Vector2(-12, -5), bp, bp + Vector2(12, -5)]), col, 2.0, 0.8, 0.6)
	for k in 4:
		var sp2: Vector2 = Sx["stars"][k][0]
		var sz: float = float(Sx["stars"][k][1])
		PaintPlan.add_stroke(buf, PackedVector2Array([sp2 + Vector2(-sz, 0), sp2 + Vector2(sz, 0)]), col, 1.8, 0.7, 0.6)
		PaintPlan.add_stroke(buf, PackedVector2Array([sp2 + Vector2(0, -sz), sp2 + Vector2(0, sz)]), col, 1.8, 0.7, 0.6)

	# pastel washes (soft colour masses appear during lineart, like the reference right pane)
	var pink := Color(1.0, 0.74, 0.81)
	var peach := Color(1.0, 0.83, 0.63)
	var peri := Color(0.74, 0.80, 1.0)
	PaintPlan.add_stroke(buf, PaintPlan.sub_poly(Sx["rib1"], 0.02, 0.36), pink, 42.0, 0.24, 0.45, null, "fill")
	PaintPlan.add_stroke(buf, PaintPlan.sub_poly(Sx["rib1"], 0.36, 0.78), peach, 34.0, 0.22, 0.45, null, "fill")
	PaintPlan.add_stroke(buf, PaintPlan.sub_poly(Sx["rib2"], 0.04, 0.62), peri, 24.0, 0.22, 0.45, null, "fill")
	for k in 2:
		var c2: Array = Sx["clouds"][2 + k * 2]
		PaintPlan.add_stroke(buf, PaintPlan.arc(c2[0], float(c2[1]) - 12, float(c2[1]) - 12, 205, 335, 14), pink if k == 0 else peach, 22.0, 0.22, 0.45, null, "fill")
	PaintPlan.add_stroke(buf, PaintPlan.arc(moon_c, moon_r - 26, moon_r - 26, 20, 130, 14), peach, 30.0, 0.18, 0.45, null, "fill")
	PaintPlan.add_stroke(buf, PaintPlan.sub_poly(Sx["fin"], 0.0, 0.6), pink, 26.0, 0.2, 0.45, null, "fill")
	return buf


# ---------------------------------------------------------------------------
# Stage 3 — 铺设底色 (flat cel colour blocks)
# ---------------------------------------------------------------------------
static func base(rng: RandomNumberGenerator, ink: Color, Sx: Dictionary, dens: float) -> Array:
	var buf: Array = []
	var body_poly: PackedVector2Array = Sx["body_poly"]
	for c in PaintPlan.chords(body_poly, 21.0, 12.0):
		PaintPlan.add_stroke(buf, PackedVector2Array([c[0], c[1]]), PaintPlan.B_WHALE, 38.0, 1.0, 0.05, null, "fill")
	for k in 2:
		var d := 28.0 + 36.0 * float(k)
		PaintPlan.add_stroke(buf, PaintPlan.sub_poly(PaintPlan.offset_poly(Sx["belly"], d), 0.02, 0.94), PaintPlan.B_WHALE_BELLY, 28.0 - 6.0 * float(k), 1.0, 0.15, null, "fill")
	for key in ["fin", "tail_up", "tail_lo", "dorsal"]:
		for c in PaintPlan.chords(Sx[key], 16.0, 5.0):
			PaintPlan.add_stroke(buf, PackedVector2Array([c[0], c[1]]), PaintPlan.B_WHALE, 28.0, 1.0, 0.05, null, "fill")
	PaintPlan.add_stroke(buf, Sx["horn_mid"], PaintPlan.B_HORN, 14.0, 1.0, 0.2, null, "fill")
	PaintPlan.dot(buf, Sx["eye_c"], 9.0, PaintPlan.B_IRIS, 1.0)
	PaintPlan.dot(buf, Sx["eye_c"], 4.8, PaintPlan.B_EYE, 1.0)
	PaintPlan.dot(buf, Sx["eye_c"] + Vector2(-3.5, -3.5), 2.4, PaintPlan.A_WHITE, 1.0)

	var moon_c: Vector2 = Sx["moon_c"]
	var moon_r: float = float(Sx["moon_r"])
	for k in 4:
		var rr := moon_r * (0.88 - 0.225 * float(k))
		var ring := PaintPlan.arc(moon_c, rr, rr, 10.0 + 70.0 * float(k), 370.0 + 70.0 * float(k), 28)
		PaintPlan.add_stroke(buf, ring, PaintPlan.B_MOON, 46.0, 1.0, 0.12, null, "fill")
	PaintPlan.add_stroke(buf, PaintPlan.arc(moon_c, moon_r, moon_r, 0, 360, 44), PaintPlan.B_MOON, 10.0, 1.0, 0.12, null, "fill")

	PaintPlan.add_stroke(buf, Sx["rib1"], PaintPlan.B_RIB1, 30.0, 1.0, 0.22, null, "fill")
	PaintPlan.add_stroke(buf, Sx["rib2"], PaintPlan.B_RIB2, 20.0, 1.0, 0.22, null, "fill")
	PaintPlan.add_stroke(buf, PaintPlan.sub_poly(Sx["rib1"], 0.04, 0.55), PaintPlan.A_WHITE, 7.0, 0.35, 0.3, null, "fill")
	PaintPlan.add_stroke(buf, PaintPlan.sub_poly(Sx["rib2"], 0.06, 0.5), PaintPlan.A_WHITE, 5.0, 0.35, 0.3, null, "fill")

	for c in PaintPlan.union_chords(Sx["clouds"], 22.0, 916.0, 12.0):
		PaintPlan.add_stroke(buf, PackedVector2Array([c[0], c[1]]), PaintPlan.B_CLOUD, 38.0, 1.0, 0.05, null, "fill")
	for k in 2:
		var circ: Array = Sx["clouds"][k + 1]
		PaintPlan.add_stroke(buf, PaintPlan.arc(circ[0], float(circ[1]) - 6, float(circ[1]) - 6, 210, 325, 12), PaintPlan.B_CLOUD_HI, 10.0, 0.85, 0.3, null, "fill")

	for c in PaintPlan.chords(Sx["tower_poly"], 16.0, 3.0):
		PaintPlan.add_stroke(buf, PackedVector2Array([c[0], c[1]]), PaintPlan.B_LH_CREAM, 26.0, 1.0, 0.05, null, "fill")
	for gy in [675.0, 725.0]:
		var xr := PaintArtA._x_range_at_y(Sx["tower_poly"], gy)
		PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(xr.x + 1, gy), Vector2(xr.y - 1, gy)]), PaintPlan.B_LH_CORAL, 20.0, 1.0, 0.1, null, "fill")
	for c in PaintPlan.chords(Sx["roof"], 7.0, 2.0):
		PaintPlan.add_stroke(buf, PackedVector2Array([c[0], c[1]]), PaintPlan.A_LH_ROOF, 20.0, 1.0, 0.05, null, "fill")
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(808, 618), Vector2(844, 618)]), PaintPlan.A_LH_ROOF, 10.0, 1.0, 0.1, null, "fill")
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(818, 603), Vector2(834, 603)]), PaintPlan.B_WIN, 18.0, 1.0, 0.1, null, "fill")
	for wr in Sx["lh_windows"]:
		var rect: Rect2 = wr
		PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(rect.position.x, rect.get_center().y), Vector2(rect.end.x, rect.get_center().y)]), PaintPlan.B_WIN, 8.0, 1.0, 0.1, null, "fill")
	var door: Rect2 = Sx["lh_door"]
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(door.position.x + 1, door.position.y + 9), Vector2(door.end.x - 1, door.position.y + 9)]), PaintPlan.A_LH_ROOF.lightened(0.14), 10.0, 1.0, 0.1, null, "fill")
	PaintPlan.add_stroke(buf, PackedVector2Array([Sx["beam_apex"], Sx["beam_far"]]), PaintPlan.B_WIN, 34.0, 0.22, 0.25, null, "fill")
	PaintPlan.add_stroke(buf, PackedVector2Array([Sx["beam_apex"], Sx["beam_far"]]), PaintPlan.B_MOON_HI, 14.0, 0.3, 0.3, null, "fill")

	for ln in Sx["lanterns"]:
		var lc: Vector2 = ln[0]
		var lr: float = float(ln[1])
		PaintPlan.dot(buf, lc + Vector2(0, -lr * 0.25), lr * 1.2, PaintPlan.B_RIB1, 0.35)
		PaintPlan.dot(buf, lc + Vector2(0, -lr * 0.25), lr * 0.7, PaintPlan.B_RIB1.lightened(0.25), 1.0)
	for k in 6:
		PaintPlan.dot(buf, Sx["stars"][k][0], 3.2, PaintPlan.A_STAR, 0.95)
	return buf


# ---------------------------------------------------------------------------
# Stage 4 — 明暗塑造 (hard-edge cel shadows + rim light)
# ---------------------------------------------------------------------------
static func shade(rng: RandomNumberGenerator, ink: Color, dark: bool, Sx: Dictionary, dens: float) -> Array:
	var buf: Array = []
	var belly: PackedVector2Array = Sx["belly"]
	var back: PackedVector2Array = Sx["back"]
	var moon_c: Vector2 = Sx["moon_c"]
	var moon_r: float = float(Sx["moon_r"])

	# whale hard shadow band under the belly + rim light on the back
	for part in PaintPlan.split_poly(PaintPlan.sub_poly(PaintPlan.offset_poly(belly, 34.0), 0.04, 0.96), 2, 0.02):
		PaintPlan.add_stroke(buf, part, PaintPlan.B_WHALE_SH, 40.0, 0.94, 0.15, null, "fill")
	for part in PaintPlan.split_poly(PaintPlan.sub_poly(PaintPlan.offset_poly(Sx["fin"], 0.0), 0.0, 0.72), 2, 0.02):
		PaintPlan.add_stroke(buf, part, PaintPlan.B_WHALE_SH, 16.0, 0.85, 0.2, null, "fill")
	for k in 8:
		var bp := Vector2(rng.randf_range(300, 470), rng.randf_range(320, 400))
		if PaintPlan.point_in_poly(bp, Sx["body_poly"]):
			PaintPlan.dot(buf, bp, 7.0, PaintPlan.B_WHALE_SH, 0.55)
	for part in PaintPlan.split_poly(PaintPlan.sub_poly(PaintPlan.offset_poly(back, 9.0), 0.05, 0.95), 2, 0.03):
		PaintPlan.add_stroke(buf, part, Color(0.86, 0.90, 1.0), 8.0, 0.9, 0.4, null, "fill")
	for poly_key in ["tail_up", "tail_lo", "dorsal"]:
		var cs: Array = PaintPlan.chords(Sx[poly_key], 26.0, 10.0)
		if cs.size() > 0:
			PaintPlan.add_stroke(buf, PackedVector2Array([cs[cs.size() - 1][0], cs[cs.size() - 1][1]]), PaintPlan.B_WHALE_SH, 16.0, 0.85, 0.2, null, "fill")
	PaintPlan.add_stroke(buf, PaintPlan.sub_poly(Sx["horn_lo"], 0.08, 0.94), PaintPlan.B_MOON_SH, 8.0, 0.85, 0.3, null, "fill")

	# moon hard terminator + crater shade
	var tc: Vector2 = moon_c + Vector2(-28, -22)
	for k in 2:
		var rr := moon_r * (0.88 - 0.26 * float(k))
		PaintPlan.add_stroke(buf, PaintPlan.arc(tc, rr, rr, 2.0, 124.0, 16), PaintPlan.B_MOON_SH, 40.0 - 8.0 * float(k), 0.92, 0.2, null, "fill")
	for cr in Sx["craters"]:
		PaintPlan.add_stroke(buf, PaintPlan.arc(cr[0], float(cr[1]), float(cr[2]), 20, 160, 8), PaintPlan.B_MOON_SH, 8.0, 0.7, 0.3, null, "fill")

	# ribbons hard shade
	for part in PaintPlan.split_poly(PaintPlan.sub_poly(PaintPlan.offset_poly(Sx["rib1"], 10.0), 0.05, 0.94), 2, 0.03):
		PaintPlan.add_stroke(buf, part, PaintPlan.B_RIB1_SH, 13.0, 0.9, 0.25, null, "fill")
	PaintPlan.add_stroke(buf, PaintPlan.sub_poly(PaintPlan.offset_poly(Sx["rib2"], 7.0), 0.06, 0.9), PaintPlan.B_RIB2_SH, 10.0, 0.9, 0.25, null, "fill")
	PaintPlan.add_stroke(buf, PaintPlan.sub_poly(PaintPlan.offset_poly(Sx["rib1"], -11.0), 0.06, 0.6), PaintPlan.A_WHITE, 4.0, 0.6, 0.4, null, "line")

	# cloud shadow arcs + floor band
	for c in Sx["clouds"]:
		var cc: Vector2 = c[0]
		var rr2: float = float(c[1])
		PaintPlan.add_stroke(buf, PaintPlan.arc(cc, rr2 - 20, rr2 - 20, 24, 156, 12), PaintPlan.B_CLOUD_SH, 24.0, 0.88, 0.2, null, "fill")
	for k in 2:
		var x0 := 120.0 + 380.0 * float(k)
		PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(x0, 908), Vector2(x0 + 300, 908)]), PaintPlan.B_CLOUD_SH, 16.0, 0.8, 0.25, null, "fill")

	# lighthouse shadow + beam
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(840, 630), Vector2(846, 758)]), PaintPlan.B_WHALE_SH, 14.0, 0.3, 0.25, null, "fill")
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(832, 584), Vector2(838, 590)]), PaintPlan.B_WHALE_SH, 12.0, 0.3, 0.25, null, "fill")
	PaintPlan.add_stroke(buf, PackedVector2Array([Sx["beam_apex"], Sx["beam_far"]]), PaintPlan.B_WIN, 2.6, 0.7, 0.4, null, "line")
	return buf


# ---------------------------------------------------------------------------
# Stage 5 — 深入刻画 (late detail burst: stipple, scales, stars, dashes)
# ---------------------------------------------------------------------------
static func detail(rng: RandomNumberGenerator, ink: Color, dark: bool, Sx: Dictionary, dens: float) -> Array:
	var buf: Array = []
	var body_poly: PackedVector2Array = Sx["body_poly"]
	var moon_c: Vector2 = Sx["moon_c"]
	var moon_r: float = float(Sx["moon_r"])

	# 1) crisp highlights first
	for k in 4:
		var sub := PaintPlan.sub_poly(PaintPlan.offset_poly(Sx["back"], 7.0), 0.06 + 0.22 * float(k), 0.18 + 0.22 * float(k))
		PaintPlan.add_stroke(buf, sub, PaintPlan.A_WHITE, 4.0, 0.9, 0.6, null, "line")
	PaintPlan.add_stroke(buf, PaintPlan.arc(moon_c, moon_r - 10, moon_r - 10, 200, 300, 14), PaintPlan.A_WHITE, 4.5, 0.85, 0.5, null, "line")
	for cr in Sx["craters"]:
		PaintPlan.add_stroke(buf, PaintPlan.arc(cr[0], float(cr[1]), float(cr[2]), 200, 340, 10), PaintPlan.A_WHITE, 2.2, 0.65, 0.6, null, "line")
	for ridx in 2:
		var rib: PackedVector2Array = Sx["rib1"] if ridx == 0 else Sx["rib2"]
		PaintPlan.add_stroke(buf, PaintPlan.sub_poly(PaintPlan.offset_poly(rib, -8.0 if ridx == 0 else -5.0), 0.04, 0.72), PaintPlan.A_WHITE, 3.0, 0.65, 0.5, null, "line")
	PaintPlan.add_stroke(buf, Sx["horn_mid"], PaintPlan.A_WHITE, 3.0, 0.65, 0.6, null, "line")
	PaintPlan.dot(buf, Sx["eye_c"] + Vector2(-4, -4), 2.8, PaintPlan.A_WHITE, 0.95)

	# 2) constellation + spot glows
	var spots: Array = Sx["spots"]
	for i in range(1, spots.size()):
		PaintPlan.add_stroke(buf, PackedVector2Array([spots[i - 1], spots[i]]), PaintPlan.A_GLOW, 1.5, 0.55, 0.7)
	for sp in spots:
		PaintPlan.dot(buf, sp, 5.2, PaintPlan.A_GLOW, 0.95)
		PaintPlan.dot(buf, sp, 2.2, PaintPlan.A_WHITE, 0.95)

	# 3) body stipple (big burst) + belly scale arcs + glow specks
	var n_stip := int(600.0 * dens)
	for _i in n_stip:
		var p := PaintPlan.random_in_poly(body_poly, rng)
		var c: Color = [PaintPlan.B_WHALE_BELLY, PaintPlan.A_WHITE, Color(0.72, 0.94, 0.96)][rng.randi() % 3]
		PaintPlan.dot(buf, p, rng.randf_range(1.2, 2.8), c, rng.randf_range(0.35, 0.7))
	var n_scale := int(250.0 * dens)
	for _i in n_scale:
		var p2 := PaintPlan.random_in_poly(body_poly, rng)
		if p2.y < 392.0:
			p2.y = 396.0 + rng.randf_range(0, 120)
		var sr := rng.randf_range(5.0, 10.0)
		PaintPlan.add_stroke(buf, PaintPlan.arc(p2, sr, sr * 0.65, 205, 335, 5), PaintPlan.B_WHALE_SH.lightened(0.25), 1.8, 0.5, 0.7)
	for _i in int(40.0 * dens):
		PaintPlan.dot(buf, PaintPlan.random_in_poly(body_poly, rng), rng.randf_range(1.4, 2.4), PaintPlan.A_GLOW, 0.6)

	# 4) grooves + fin rays + horn bands + bubbles
	for gr in Sx["grooves"]:
		PaintPlan.add_stroke(buf, gr, PaintPlan.B_WHALE_SH, 2.0, 0.75, 0.7)
	for k in 6:
		var base := Vector2(568, 540)
		var tip := Vector2(606 + k * 8, 618 + k * 9)
		PaintPlan.add_stroke(buf, PackedVector2Array([base, base.lerp(tip, 0.5), tip]), PaintPlan.B_WHALE_SH, 2.0, 0.6, 0.75)
	for k in 4:
		var f := 0.18 + 0.22 * float(k)
		PaintPlan.add_stroke(buf, PackedVector2Array([_pt(Sx["horn_up"], f), _pt(Sx["horn_lo"], f)]), PaintPlan.B_MOON_SH, 2.2, 0.85, 0.7)
	for k in 8:
		var bp := Vector2(872 + rng.randf_range(0, 46), 402 + rng.randf_range(-18, 56))
		var br := rng.randf_range(3.0, 6.5)
		PaintPlan.add_stroke(buf, PaintPlan.arc(bp, br, br, 0, 360, 8), PaintPlan.A_GLOW, 1.8, 0.6, 0.65)

	# 5) moon stipple + crater hatch + sparkles
	for _i in int(150.0 * dens):
		var ang := rng.randf_range(0, TAU)
		var rad := sqrt(rng.randf()) * (moon_r - 14)
		PaintPlan.dot(buf, moon_c + Vector2(cos(ang), sin(ang)) * rad, rng.randf_range(1.4, 2.8), PaintPlan.B_MOON_HI, 0.7)
	for _i in int(50.0 * dens):
		var ang2 := rng.randf_range(0, TAU)
		var rad2 := sqrt(rng.randf()) * (moon_r - 20)
		var p3 := moon_c + Vector2(cos(ang2), sin(ang2)) * rad2
		var dv := Vector2(cos(1.25), sin(1.25)) * rng.randf_range(3.5, 7.0)
		PaintPlan.add_stroke(buf, PackedVector2Array([p3 - dv, p3 + dv]), PaintPlan.B_MOON_SH, 1.6, 0.4, 0.8, null, "hatch")

	# 6) ribbons: dots + hatch + curls
	for ridx in 2:
		var rib: PackedVector2Array = Sx["rib1"] if ridx == 0 else Sx["rib2"]
		for _i in int((70.0 if ridx == 0 else 34.0) * dens):
			var f2 := rng.randf_range(0.02, 0.97)
			var c2 := _pt(rib, f2)
			var tan := (_pt(rib, minf(1.0, f2 + 0.02)) - c2).normalized()
			var nrm := Vector2(-tan.y, tan.x)
			var p4 := c2 + nrm * rng.randf_range(-14, 14)
			PaintPlan.dot(buf, p4, rng.randf_range(1.4, 3.0), [PaintPlan.B_MOON_HI, PaintPlan.A_WHITE, PaintPlan.B_RIB1][rng.randi() % 3] if ridx == 0 else [PaintPlan.A_WHITE, PaintPlan.B_RIB2, PaintPlan.B_MOON_HI][rng.randi() % 3], 0.75)
		for _i in int((54.0 if ridx == 0 else 24.0) * dens):
			var f3 := rng.randf_range(0.03, 0.96)
			var c3 := _pt(rib, f3) + Vector2(rng.randf_range(-10, 10), rng.randf_range(-10, 10))
			var a := rng.randf_range(0, TAU)
			var dv2 := Vector2(cos(a), sin(a)) * rng.randf_range(3.5, 7.0)
			PaintPlan.add_stroke(buf, PackedVector2Array([c3 - dv2, c3 + dv2]), PaintPlan.B_RIB1_SH if ridx == 0 else PaintPlan.B_RIB2_SH, 1.8, 0.45, 0.8, null, "hatch")

	# 7) clouds: dots, curls, dashes
	for _i in int(170.0 * dens):
		var circ: Array = Sx["clouds"][rng.randi() % Sx["clouds"].size()]
		var cc: Vector2 = circ[0]
		var rr: float = float(circ[1])
		var ang3 := deg_to_rad(rng.randf_range(190, 350))
		var rad3 := (rr - rng.randf_range(4, 40)) * sqrt(rng.randf())
		PaintPlan.dot(buf, cc + Vector2(cos(ang3), sin(ang3)) * rad3, rng.randf_range(1.2, 2.6), [PaintPlan.A_WHITE, PaintPlan.B_CLOUD_HI, PaintPlan.B_CLOUD][rng.randi() % 3], 0.65)
	for k in 5:
		var circ2: Array = Sx["clouds"][k]
		PaintPlan.add_stroke(buf, _spiral(circ2[0] + Vector2(0, -16), 5, 28, 1.1, 14, rng.randf() * TAU, 0.65), PaintPlan.A_WHITE, 2.0, 0.6, 0.7)
	for _i in int(50.0 * dens):
		var circ3: Array = Sx["clouds"][rng.randi() % Sx["clouds"].size()]
		var cc3: Vector2 = circ3[0]
		var rr3: float = float(circ3[1])
		var ang4 := deg_to_rad(rng.randf_range(25, 155))
		var rad4 := rr3 - rng.randf_range(12, 44)
		var p5 := cc3 + Vector2(cos(ang4), sin(ang4)) * rad4
		PaintPlan.add_stroke(buf, PackedVector2Array([p5, p5 + Vector2(rng.randf_range(8, 16), rng.randf_range(-3, 3))]), PaintPlan.B_CLOUD_SH, 2.0, 0.5, 0.8)

	# 8) lighthouse details + lanterns
	for k in 10:
		var py := 634.0 + 13.0 * float(k)
		var xr := PaintArtA._x_range_at_y(Sx["tower_poly"], py)
		var x0 := xr.x + 5.0 + rng.randf_range(0, 8)
		PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(x0, py), Vector2(x0 + rng.randf_range(7, 13), py)]), PaintPlan.B_LH_CORAL.darkened(0.25), 1.8, 0.55, 0.8)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(818, 603), Vector2(834, 603)]), PaintPlan.A_WHITE, 2.0, 0.85, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(826, 598), Vector2(826, 608)]), PaintPlan.A_WHITE, 2.0, 0.85, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(808, 592), Vector2(844, 592)]), PaintPlan.A_WHITE, 2.2, 0.6, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(826, 552), Vector2(840, 548)]), PaintPlan.B_WHALE_SH, 2.2, 0.85, 0.6)
	for _i in 22:
		var f4 := rng.randf_range(0.05, 0.98)
		var bp0: Vector2 = Sx["beam_apex"]
		var bf0: Vector2 = Sx["beam_far"]
		var pb: Vector2 = bp0.lerp(bf0, f4) + Vector2(rng.randf_range(-12, 12), rng.randf_range(-16, 16))
		PaintPlan.dot(buf, pb, rng.randf_range(1.4, 2.6), PaintPlan.B_MOON_HI, 0.75)
	for ln in Sx["lanterns"]:
		var lc: Vector2 = ln[0]
		var lr: float = float(ln[1])
		PaintPlan.add_stroke(buf, PaintPlan.arc(lc, lr * 0.62, lr * 0.52, 190, 350, 8), PaintPlan.A_WHITE, 2.0, 0.75, 0.7)
		for k in 3:
			var tx := lc.x - lr * 0.45 + lr * 0.45 * k
			PaintPlan.add_stroke(buf, PaintPlan.wobble(PackedVector2Array([Vector2(tx, lc.y + 2), Vector2(tx - 3 + k * 3, lc.y + lr * 1.3), Vector2(tx + 2 - k * 2, lc.y + lr * 2.1)]), 2.0, 0.15, rng), PaintPlan.B_RIB1, 1.9, 0.7, 0.75)

	# 9) sky sparkles + stipple + birds
	for idx in 20:
		var st: Array = Sx["stars"][idx % Sx["stars"].size()]
		var sp2: Vector2 = st[0] + (Vector2.ZERO if idx < Sx["stars"].size() else Vector2(rng.randf_range(-18, 18), rng.randf_range(-18, 18)))
		PaintPlan.star(buf, sp2, float(st[1]) * (1.0 if idx < Sx["stars"].size() else 0.6), PaintPlan.A_STAR, 0.95, 2.6)
	for _i in int(300.0 * dens):
		var ps := Vector2(rng.randf_range(28, 972), rng.randf_range(36, 760))
		PaintPlan.dot(buf, ps, rng.randf_range(1.0, 2.3), PaintPlan.A_STAR.lerp(PaintPlan.A_WHITE, rng.randf_range(0.0, 0.7)), 0.65)
	for _i in int(24.0 * dens):
		var pc := Vector2(rng.randf_range(40, 960), rng.randf_range(50, 740))
		PaintPlan.add_stroke(buf, PackedVector2Array([pc + Vector2(-4, 0), pc + Vector2(4, 0)]), PaintPlan.A_WHITE, 1.6, 0.55, 0.8)
		PaintPlan.add_stroke(buf, PackedVector2Array([pc + Vector2(0, -4), pc + Vector2(0, 4)]), PaintPlan.A_WHITE, 1.6, 0.55, 0.8)
	for b in Sx["birds"]:
		var bp2: Vector2 = b
		PaintPlan.add_stroke(buf, PackedVector2Array([bp2 + Vector2(-12, -5), bp2, bp2 + Vector2(12, -5)]), ink, 2.0, 0.8, 0.7)
	return buf
