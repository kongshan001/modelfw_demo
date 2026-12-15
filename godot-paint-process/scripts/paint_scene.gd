class_name PaintScene
extends RefCounted

# Shared geometry for the original artwork 《云海星鲸》 (Sky-whale over the cloud sea).
# All coordinates are in a 1000 x 1000 design box (y down). Both painting schemes draw
# the same composition with different stroke language; this file only holds geometry.



static func build() -> Dictionary:
	var s := {}

	# --- Whale body (closed outline) ---
	var back_ctrl := PackedVector2Array([
		Vector2(250, 520), Vector2(300, 452), Vector2(372, 386), Vector2(468, 342),
		Vector2(572, 318), Vector2(676, 312), Vector2(764, 330), Vector2(830, 366),
		Vector2(862, 406),
	])
	var front_ctrl := PackedVector2Array([
		Vector2(862, 406), Vector2(858, 428), Vector2(834, 444), Vector2(796, 448),
	])
	var belly_ctrl := PackedVector2Array([
		Vector2(796, 448), Vector2(742, 476), Vector2(668, 508), Vector2(584, 528),
		Vector2(492, 538), Vector2(396, 536), Vector2(316, 530), Vector2(250, 520),
	])
	var back := PaintPlan.cr(back_ctrl, 9)
	var front := PaintPlan.cr(front_ctrl, 6)
	var belly := PaintPlan.cr(belly_ctrl, 9)
	var body_poly := PackedVector2Array()
	body_poly.append_array(back)
	for i in range(1, front.size()):
		body_poly.append(front[i])
	for i in range(1, belly.size() - 1):
		body_poly.append(belly[i])
	s["back"] = back
	s["front"] = front
	s["belly"] = belly
	s["body_poly"] = body_poly

	# --- Tail flukes, fin, dorsal fin (closed outlines) ---
	var tail_up_ctrl := PackedVector2Array([
		Vector2(248, 512), Vector2(210, 478), Vector2(168, 448), Vector2(130, 450),
		Vector2(128, 482), Vector2(168, 510), Vector2(222, 518),
	])
	var tail_lo_ctrl := PackedVector2Array([
		Vector2(248, 522), Vector2(210, 550), Vector2(170, 582), Vector2(130, 588),
		Vector2(122, 560), Vector2(164, 532), Vector2(214, 518),
	])
	var tail_up := PaintPlan.cr(tail_up_ctrl, 7, true)
	var tail_lo := PaintPlan.cr(tail_lo_ctrl, 7, true)
	var fin_ctrl := PackedVector2Array([
		Vector2(556, 520), Vector2(596, 556), Vector2(632, 610), Vector2(668, 684),
		Vector2(636, 678), Vector2(590, 622), Vector2(548, 560),
	])
	var dorsal_ctrl := PackedVector2Array([
		Vector2(498, 324), Vector2(474, 282), Vector2(456, 244), Vector2(486, 264),
		Vector2(540, 308),
	])
	var fin := PaintPlan.cr(fin_ctrl, 7, true)
	var dorsal := PaintPlan.cr(dorsal_ctrl, 6, true)
	s["tail_up"] = tail_up
	s["tail_lo"] = tail_lo
	s["fin"] = fin
	s["dorsal"] = dorsal

	# --- Horn (narwhal-like spiral tusk, upper-right) ---
	var horn_up := PaintPlan.cr(PackedVector2Array([
		Vector2(812, 350), Vector2(846, 310), Vector2(874, 268), Vector2(895, 230),
		Vector2(902, 212),
	]), 6)
	var horn_lo := PaintPlan.cr(PackedVector2Array([
		Vector2(830, 362), Vector2(860, 322), Vector2(884, 282), Vector2(900, 240),
		Vector2(904, 216),
	]), 6)
	var horn_mid := PaintPlan.cr(PackedVector2Array([
		Vector2(821, 356), Vector2(853, 316), Vector2(879, 275), Vector2(897, 235),
		Vector2(903, 214),
	]), 6)
	s["horn_up"] = horn_up
	s["horn_lo"] = horn_lo
	s["horn_mid"] = horn_mid
	s["horn_base"] = Vector2(820, 356)
	s["horn_tip"] = Vector2(903, 214)

	# --- Spirals bands across the horn (precomputed pairs) ---
	var horn_bands: Array = []
	for k in 6:
		var f := 0.14 + 0.80 * float(k) / 5.0
		var up_pt := _sample_frac(horn_up, f)
		var lo_pt := _sample_frac(horn_lo, f)
		horn_bands.append([up_pt, lo_pt])
	s["horn_bands"] = horn_bands

	# --- Eye / face ---
	s["eye_c"] = Vector2(776, 400)
	s["eye_r"] = 15.0
	s["iris_r"] = 8.0
	s["mouth"] = PaintPlan.cr(PackedVector2Array([
		Vector2(856, 424), Vector2(820, 441), Vector2(770, 451), Vector2(716, 448),
	]), 5)

	# --- Moon ---
	s["moon_c"] = Vector2(322, 292)
	s["moon_r"] = 170.0
	s["craters"] = [
		[Vector2(272, 248), 26.0, 16.0],
		[Vector2(372, 224), 18.0, 11.0],
		[Vector2(340, 352), 22.0, 13.0],
	]

	# --- Aurora ribbons (two swirling energy ribbons around the whale) ---
	var rib1_ctrl := PackedVector2Array([
		Vector2(88, 604), Vector2(150, 694), Vector2(290, 744), Vector2(470, 754),
		Vector2(640, 722), Vector2(780, 652), Vector2(870, 552), Vector2(904, 452),
		Vector2(862, 390), Vector2(792, 398),
	])
	var rib2_ctrl := PackedVector2Array([
		Vector2(392, 216), Vector2(496, 152), Vector2(626, 124), Vector2(756, 132),
		Vector2(860, 178), Vector2(920, 258), Vector2(930, 346), Vector2(908, 386),
	])
	var rib1 := PaintPlan.cr(rib1_ctrl, 8)
	var rib2 := PaintPlan.cr(rib2_ctrl, 8)
	s["rib1"] = rib1
	s["rib2"] = rib2

	# --- Cloud bank (union of circles above a flat baseline) ---
	s["clouds"] = [
		[Vector2(190, 846), 78.0],
		[Vector2(326, 876), 92.0],
		[Vector2(492, 898), 90.0],
		[Vector2(664, 880), 86.0],
		[Vector2(812, 842), 76.0],
		[Vector2(80, 894), 56.0],
		[Vector2(930, 902), 52.0],
	]
	s["cloud_floor"] = 920.0

	# --- Lighthouse on the cloud bump (bottom-right) ---
	s["tower_poly"] = PackedVector2Array([
		Vector2(814, 624), Vector2(836, 624), Vector2(850, 764), Vector2(802, 764),
	])
	s["gallery"] = PackedVector2Array([
		Vector2(806, 614), Vector2(846, 614), Vector2(846, 624), Vector2(806, 624),
	])
	s["lantern"] = PackedVector2Array([
		Vector2(816, 592), Vector2(836, 592), Vector2(836, 614), Vector2(816, 614),
	])
	s["roof"] = PackedVector2Array([Vector2(808, 592), Vector2(844, 592), Vector2(826, 566)])
	s["lh_windows"] = [Rect2(821, 678, 10, 16), Rect2(821, 722, 10, 14)]
	s["lh_door"] = Rect2(819, 742, 12, 22)
	s["beam_apex"] = Vector2(820, 602)
	s["beam_far"] = Vector2(622, 562)
	s["beam_top"] = Vector2(616, 536)
	s["beam_bot"] = Vector2(632, 590)

	# --- Sky decoration ---
	s["stars"] = [
		[Vector2(150, 190), 13.0], [Vector2(430, 120), 10.0], [Vector2(540, 86), 8.0],
		[Vector2(688, 196), 11.0], [Vector2(915, 138), 9.0], [Vector2(936, 430), 8.0],
		[Vector2(92, 376), 9.0], [Vector2(120, 296), 6.0], [Vector2(332, 612), 7.0],
		[Vector2(626, 646), 8.0], [Vector2(900, 700), 7.0], [Vector2(248, 238), 6.0],
		[Vector2(980, 548), 6.0], [Vector2(704, 86), 6.0], [Vector2(84, 170), 6.0],
		[Vector2(958, 640), 6.0],
	]
	s["lanterns"] = [
		[Vector2(612, 206), 14.0],
		[Vector2(906, 318), 10.0],
	]
	s["birds"] = [Vector2(220, 170), Vector2(262, 146), Vector2(482, 128)]
	s["spots"] = [
		Vector2(342, 435), Vector2(388, 398), Vector2(434, 370), Vector2(482, 348),
		Vector2(530, 332), Vector2(580, 322), Vector2(630, 318), Vector2(678, 322),
		Vector2(716, 334),
	]
	s["spine"] = PaintPlan.cr(PackedVector2Array([
		Vector2(272, 516), Vector2(352, 442), Vector2(472, 396), Vector2(600, 386),
		Vector2(720, 392), Vector2(822, 418),
	]), 8)

	# --- Belly grooves (inner offset curves of the belly) ---
	var grooves: Array = []
	for k in 5:
		var d := 14.0 + float(k) * 14.0
		grooves.append(PaintPlan.sub_poly(PaintPlan.offset_poly(belly, d), 0.03, 0.74))
	s["grooves"] = grooves

	return s


static func _sample_frac(pts: PackedVector2Array, frac: float) -> Vector2:
	var total := PaintPlan.poly_len(pts)
	if total <= 0.0001:
		return pts[0] if pts.size() > 0 else Vector2.ZERO
	var target := clampf(frac, 0.0, 1.0) * total
	var acc := 0.0
	for i in range(1, pts.size()):
		var seg := pts[i].distance_to(pts[i - 1])
		if acc + seg >= target or i == pts.size() - 1:
			var t := 0.0 if seg <= 0.0001 else (target - acc) / seg
			return pts[i - 1].lerp(pts[i], clampf(t, 0.0, 1.0))
		acc += seg
	return pts[pts.size() - 1]


static func cloud_bump_arc(circle: Array, inset: float = 0.0, a0: float = 186.0, a1: float = 354.0, steps: int = 14) -> PackedVector2Array:
	var c: Vector2 = circle[0]
	var r: float = float(circle[1]) - inset
	return PaintPlan.arc(c, r, r, a0, a1, steps)
