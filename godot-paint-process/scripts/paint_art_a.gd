class_name PaintArtA
extends RefCounted

# Scheme A 「写意细线」 stroke recipes for 《云海星鲸》 (original artwork).
# Loose gesture sketch with coral guides -> sketchy double-pass ink lineart ->
# painterly brush fills -> hatched chiaroscuro -> steady fine detail.



static func _sk(ink: Color, dark: bool) -> Color:
	if dark:
		return ink.lerp(Color(0.80, 0.82, 0.88), 0.45)
	return ink.lerp(Color(0.50, 0.47, 0.53), 0.55)


static func _guide(dark: bool) -> Color:
	return Color(0.96, 0.58, 0.50) if dark else Color(0.92, 0.47, 0.42)


static func _pt(pts: PackedVector2Array, f: float) -> Vector2:
	return PaintScene._sample_frac(pts, f)


static func _short_search(buf: Array, rng: RandomNumberGenerator, curve: PackedVector2Array, count: int, col: Color, width: float, alpha: float, spread: float = 8.0, size_min: float = 16.0, size_max: float = 36.0) -> void:
	# Short loose "searching" arcs near a guide curve (gesture sketch energy).
	for _i in count:
		var f := rng.randf_range(0.03, 0.97)
		var p := _pt(curve, f) + Vector2(rng.randf_range(-spread, spread), rng.randf_range(-spread, spread))
		var p2 := _pt(curve, minf(1.0, f + rng.randf_range(0.02, 0.06)))
		var dir := (p2 - p)
		dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector2.RIGHT
		var half := rng.randf_range(size_min, size_max) * 0.5
		var nrm := Vector2(-dir.y, dir.x) * rng.randf_range(-5.0, 5.0)
		var mid := p + nrm
		var pts := PackedVector2Array([p - dir * half, mid, p + dir * half])
		PaintPlan.add_stroke(buf, PaintPlan.wobble(pts, 1.6, 0.2, rng), col, width, alpha, 0.8)


static func _spiral(c: Vector2, r0: float, r1: float, turns: float, n: int, phase: float, sy: float = 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n + 1:
		var f := float(i) / float(n)
		var ang := phase + f * turns * TAU
		var rr := lerpf(r0, r1, f)
		out.append(c + Vector2(cos(ang) * rr, sin(ang) * rr * sy))
	return out


# ---------------------------------------------------------------------------
# Stage 1 — 构图草稿 (loose gesture sketch + coral guide curves)
# ---------------------------------------------------------------------------
static func sketch(rng: RandomNumberGenerator, ink: Color, dark: bool, Sx: Dictionary, dens: float) -> Array:
	var buf: Array = []
	var sk := _sk(ink, dark)
	var guide := _guide(dark)
	var sk_a := 0.62
	var moon_c: Vector2 = Sx["moon_c"]
	var moon_r: float = float(Sx["moon_r"])

	# 1) big gesture envelope + motion guides (coral, loose passes)
	var oval := PaintPlan.wobble(PaintPlan.arc(Vector2(540, 448), 326, 198, -155, 208, 46, -7.0), 9.0, 0.008, rng)
	for part in PaintPlan.split_poly(PaintPlan.extend_ends(oval, 0.02, rng), 2, 0.02):
		PaintPlan.add_stroke(buf, part, guide, 2.8, 0.4, 0.6)
	var oval2 := PaintPlan.wobble(PaintPlan.arc(Vector2(536, 452), 304, 180, -120, 176, 40, -5.0), 11.0, 0.01, rng)
	PaintPlan.add_stroke(buf, oval2, guide, 2.4, 0.3, 0.7)
	PaintPlan.add_stroke(buf, PaintPlan.wobble(Sx["spine"], 5.0, 0.012, rng), sk, 3.0, sk_a, 0.7)

	# 2) whale gesture passes (overshoot + jitter)
	for part in PaintPlan.split_poly(Sx["back"], 3, 0.04):
		PaintPlan.add_stroke(buf, PaintPlan.extend_ends(PaintPlan.jitter(part, 3.4, rng), 0.02, rng), sk, 2.9, sk_a, 0.75)
	for part in PaintPlan.split_poly(Sx["belly"], 3, 0.04):
		PaintPlan.add_stroke(buf, PaintPlan.extend_ends(PaintPlan.jitter(part, 3.6, rng), 0.02, rng), sk, 2.8, sk_a, 0.75)
	PaintPlan.add_stroke(buf, PaintPlan.extend_ends(PaintPlan.jitter(Sx["front"], 2.6, rng), 0.03, rng), sk, 2.8, sk_a, 0.75)

	# 3) tail / fin / dorsal / horn / eye / mouth
	for key in ["tail_up", "tail_lo", "fin"]:
		var closed_pts: PackedVector2Array = Sx[key]
		var loop_pts := closed_pts.duplicate()
		loop_pts.append(closed_pts[0])
		for part in PaintPlan.split_poly(loop_pts, 2, 0.05):
			PaintPlan.add_stroke(buf, PaintPlan.jitter(part, 3.0, rng), sk, 2.8, sk_a, 0.75)
	PaintPlan.add_stroke(buf, PaintPlan.jitter(Sx["dorsal"], 2.4, rng), sk, 2.7, sk_a, 0.75)
	PaintPlan.add_stroke(buf, PaintPlan.jitter(Sx["horn_up"], 2.0, rng), sk, 2.7, sk_a, 0.75)
	PaintPlan.add_stroke(buf, PaintPlan.jitter(Sx["horn_lo"], 2.0, rng), sk, 2.7, sk_a, 0.75)
	for band in Sx["horn_bands"]:
		PaintPlan.add_stroke(buf, PackedVector2Array([band[0], band[1]]), sk, 2.2, sk_a * 0.85, 0.7)
	PaintPlan.add_stroke(buf, PaintPlan.wobble(PaintPlan.arc(Sx["eye_c"], 15.0, 15.0, 20, 390, 18), 1.6, 0.15, rng), sk, 2.6, sk_a, 0.7)
	PaintPlan.add_stroke(buf, PackedVector2Array([Sx["eye_c"] + Vector2(-19, 0), Sx["eye_c"] + Vector2(19, 0)]), sk, 2.0, sk_a * 0.8, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([Sx["eye_c"] + Vector2(0, -19), Sx["eye_c"] + Vector2(0, 19)]), sk, 2.0, sk_a * 0.8, 0.6)
	PaintPlan.add_stroke(buf, PaintPlan.jitter(Sx["mouth"], 2.0, rng), sk, 2.6, sk_a, 0.75)

	# 4) moon: two loose circles + axes + ticks + crater scribbles
	for part in PaintPlan.split_poly(PaintPlan.wobble(PaintPlan.arc(moon_c, moon_r, moon_r, 0, 392, 44), 6.0, 0.01, rng), 2, 0.02):
		PaintPlan.add_stroke(buf, part, sk, 2.8, sk_a, 0.7)
	for part in PaintPlan.split_poly(PaintPlan.wobble(PaintPlan.arc(moon_c, moon_r - 4, moon_r + 2, 36, 384, 40), 7.0, 0.012, rng), 2, 0.02):
		PaintPlan.add_stroke(buf, part, sk, 2.2, sk_a * 0.7, 0.7)
	PaintPlan.add_stroke(buf, PackedVector2Array([moon_c + Vector2(-moon_r, 0), moon_c + Vector2(moon_r, 0)]), guide, 2.4, 0.42, 0.6)
	PaintPlan.add_stroke(buf, PackedVector2Array([moon_c + Vector2(0, -moon_r), moon_c + Vector2(0, moon_r)]), guide, 2.4, 0.42, 0.6)
	for k in 4:
		var ang := deg_to_rad(45.0 * float(k) + 20.0)
		var dir := Vector2(cos(ang), sin(ang))
		PaintPlan.add_stroke(buf, PackedVector2Array([moon_c + dir * (moon_r - 16), moon_c + dir * moon_r]), sk, 2.2, sk_a * 0.8, 0.6)
	for cr in Sx["craters"]:
		var cc: Vector2 = cr[0]
		var rx: float = float(cr[1])
		var ry: float = float(cr[2])
		PaintPlan.add_stroke(buf, PaintPlan.wobble(PaintPlan.arc(cc, rx, ry, 0, 380, 16), 2.0, 0.12, rng), sk, 2.4, sk_a * 0.85, 0.7)

	# 5) ribbons: center guide, edge guides, cross ticks
	for ridx in 2:
		var rib: PackedVector2Array = Sx["rib1"] if ridx == 0 else Sx["rib2"]
		var off: float = 14.0 if ridx == 0 else 8.0
		PaintPlan.add_stroke(buf, PaintPlan.wobble(rib, 5.0, 0.01, rng), guide, 2.8, 0.42, 0.7)
		PaintPlan.add_stroke(buf, PaintPlan.wobble(PaintPlan.offset_poly(rib, off), 4.0, 0.012, rng), sk, 2.3, sk_a * 0.8, 0.75)
		PaintPlan.add_stroke(buf, PaintPlan.wobble(PaintPlan.offset_poly(rib, -off * 0.8), 4.0, 0.012, rng), sk, 2.3, sk_a * 0.8, 0.75)
		for k in 4:
			var f := 0.12 + 0.24 * float(k)
			var c := _pt(rib, f)
			var tan := (_pt(rib, minf(1.0, f + 0.02)) - c).normalized()
			var nrm := Vector2(-tan.y, tan.x)
			PaintPlan.add_stroke(buf, PackedVector2Array([c - nrm * (off + 4), c + nrm * (off + 4)]), sk, 2.2, sk_a * 0.75, 0.65)

	# 6) clouds: bump arcs + baseline + scribble spirals
	for c in Sx["clouds"]:
		var bump := PaintScene.cloud_bump_arc(c, 0.0, 184.0, 356.0, 14)
		PaintPlan.add_stroke(buf, PaintPlan.wobble(bump, 5.0, 0.02, rng), sk, 2.8, sk_a, 0.75)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(40, 920), Vector2(500, 921)]), sk, 2.6, sk_a, 0.7)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(500, 921), Vector2(960, 920)]), sk, 2.6, sk_a, 0.7)
	for k in 2:
		var cc2: Vector2 = (Sx["clouds"][1 + k * 2][0] as Vector2)
		PaintPlan.add_stroke(buf, PaintPlan.wobble(_spiral(cc2 + Vector2(0, -6), 8.0, 46.0, 1.35, 26, rng.randf() * TAU, 0.72), 2.0, 0.1, rng), sk, 2.3, sk_a * 0.85, 0.75)

	# 7) lighthouse guides
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(828, 556), Vector2(828, 770)]), guide, 2.4, 0.45, 0.6)
	for gy in [624.0, 664.0, 764.0]:
		PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(794, gy), Vector2(858, gy)]), sk, 2.2, sk_a * 0.8, 0.6)
	for side in [[Vector2(814, 624), Vector2(802, 764)], [Vector2(836, 624), Vector2(850, 764)]]:
		PaintPlan.add_stroke(buf, PaintPlan.wobble(PackedVector2Array([side[0], side[1]]), 2.5, 0.05, rng), sk, 2.6, sk_a, 0.72)
	for side in [[Vector2(808, 592), Vector2(826, 566)], [Vector2(844, 592), Vector2(826, 566)]]:
		PaintPlan.add_stroke(buf, PackedVector2Array([side[0], side[1]]), sk, 2.6, sk_a, 0.72)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(820, 602), Vector2(618, 538)]), sk, 2.3, sk_a * 0.8, 0.7)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(820, 604), Vector2(632, 590)]), sk, 2.3, sk_a * 0.8, 0.7)

	# 8) searching arcs (gesture energy)
	_short_search(buf, rng, Sx["back"], 22, sk, 2.4, 0.45, 10.0, 18.0, 38.0)
	_short_search(buf, rng, Sx["belly"], 16, sk, 2.4, 0.45, 10.0, 18.0, 36.0)
	_short_search(buf, rng, Sx["fin"], 8, sk, 2.3, 0.42, 8.0, 14.0, 28.0)
	_short_search(buf, rng, Sx["rib1"], 12, guide, 2.2, 0.36, 14.0, 20.0, 44.0)
	_short_search(buf, rng, Sx["rib2"], 6, guide, 2.2, 0.34, 10.0, 18.0, 36.0)
	for k in 12:
		var c3: Vector2 = (Sx["clouds"][rng.randi() % Sx["clouds"].size()][0] as Vector2)
		var p3 := c3 + Vector2(rng.randf_range(-60, 60), rng.randf_range(-70, -18))
		PaintPlan.add_stroke(buf, PackedVector2Array([p3, p3 + Vector2(rng.randf_range(12, 26), rng.randf_range(-10, 10))]), sk, 2.2, 0.4, 0.7)

	# 9) sky decoration rough guides
	for k in 4:
		var st: Array = Sx["stars"][k]
		var sp: Vector2 = st[0]
		PaintPlan.add_stroke(buf, PackedVector2Array([sp + Vector2(-10, 0), sp + Vector2(10, 0)]), sk, 2.0, sk_a * 0.8, 0.6)
		PaintPlan.add_stroke(buf, PackedVector2Array([sp + Vector2(0, -10), sp + Vector2(0, 10)]), sk, 2.0, sk_a * 0.8, 0.6)
	for b in Sx["birds"]:
		var bp: Vector2 = b
		PaintPlan.add_stroke(buf, PackedVector2Array([bp + Vector2(-12, -5), bp, bp + Vector2(12, -5)]), sk, 2.0, sk_a * 0.8, 0.7)
	for ln in Sx["lanterns"]:
		var lc: Vector2 = ln[0]
		var lr: float = float(ln[1])
		PaintPlan.add_stroke(buf, PaintPlan.arc(lc, lr, lr * 0.8, 0, 380, 14), sk, 2.3, sk_a * 0.85, 0.7)
	return buf


# ---------------------------------------------------------------------------
# Stage 2 — 正式线稿 (sketchy double-pass ink lineart + hatching)
# ---------------------------------------------------------------------------
static func line(rng: RandomNumberGenerator, ink: Color, dark: bool, Sx: Dictionary, dens: float) -> Array:
	var buf: Array = []
	var moon_c: Vector2 = Sx["moon_c"]
	var moon_r: float = float(Sx["moon_r"])

	# main outlines: split into overlapping strokes, variable width, slight re-trace
	var groups := [
		[Sx["back"], 3, 3.4], [Sx["belly"], 3, 3.4], [Sx["front"], 1, 3.6],
		[Sx["rib1"], 3, 3.0], [Sx["rib2"], 2, 2.8], [Sx["spine"], 1, 1.8],
	]
	for g in groups:
		var curve: PackedVector2Array = g[0]
		var n: int = int(g[1])
		var w: float = float(g[2])
		var parts: Array = PaintPlan.split_poly(curve, n, 0.04)
		for i in parts.size():
			var part: PackedVector2Array = parts[i]
			var wv := w * rng.randf_range(0.85, 1.18)
			PaintPlan.add_stroke(buf, part, ink, wv, 0.9, 0.75)
			if i % 2 == 0:
				# faint second pass, slightly offset (sketchy double line)
				PaintPlan.add_stroke(buf, PaintPlan.offset_poly(PaintPlan.sub_poly(part, 0.05, 0.95), rng.randf_range(1.6, 2.8)), ink, 1.5, 0.32, 0.8)

	for key in ["tail_up", "tail_lo", "fin", "dorsal"]:
		var closed_pts: PackedVector2Array = Sx[key]
		var loop_pts := closed_pts.duplicate()
		loop_pts.append(closed_pts[0])
		var parts2: Array = PaintPlan.split_poly(loop_pts, 2, 0.05)
		for part in parts2:
			PaintPlan.add_stroke(buf, part, ink, rng.randf_range(2.8, 3.8), 0.9, 0.75)
	PaintPlan.add_stroke(buf, Sx["horn_up"], ink, 3.2, 0.92, 0.7)
	PaintPlan.add_stroke(buf, Sx["horn_lo"], ink, 3.2, 0.92, 0.7)
	for band in Sx["horn_bands"]:
		PaintPlan.add_stroke(buf, PackedVector2Array([band[0], band[1]]), ink, 2.4, 0.85, 0.7)

	# face
	var eye_c: Vector2 = Sx["eye_c"]
	PaintPlan.add_stroke(buf, PaintPlan.arc(eye_c, 15.0, 15.0, 30, 350, 18), ink, 3.4, 0.95, 0.75)
	PaintPlan.add_stroke(buf, PaintPlan.arc(eye_c + Vector2(1, 1), 8.0, 8.5, 0, 360, 12), ink, 2.4, 0.9, 0.75)
	PaintPlan.add_stroke(buf, PaintPlan.arc(eye_c + Vector2(-2, -3), 6.0, 3.0, 200, 320, 6), ink, 2.2, 0.8, 0.7)
	PaintPlan.add_stroke(buf, PaintPlan.sub_poly(Sx["mouth"], 0.0, 1.0), ink, 3.2, 0.9, 0.75)
	PaintPlan.add_stroke(buf, PaintPlan.sub_poly(Sx["mouth"], 0.28, 0.95), ink, 1.6, 0.5, 0.8)
	for k in 3:
		var lp := eye_c + Vector2(-12 + k * 12, -15)
		PaintPlan.add_stroke(buf, PackedVector2Array([lp, lp + Vector2(-3 + k * 3, -8)]), ink, 2.2, 0.8, 0.8)

	# grooves (chin -> belly)
	for gr in Sx["grooves"]:
		for part in PaintPlan.split_poly(gr, 2, 0.03):
			PaintPlan.add_stroke(buf, part, ink, rng.randf_range(2.4, 3.0), 0.82, 0.8)

	# constellation + tiny spot rings
	var spots: Array = Sx["spots"]
	for i in range(1, spots.size()):
		if i % 2 == 1:
			PaintPlan.add_stroke(buf, PackedVector2Array([spots[i - 1], spots[i]]), ink, 1.5, 0.35, 0.6)
	for sp in spots:
		PaintPlan.add_stroke(buf, PaintPlan.arc(sp, 5.0, 5.0, 0, 360, 8), ink, 2.2, 0.85, 0.7)

	# moon + craters + rim ticks
	for part in PaintPlan.split_poly(PaintPlan.arc(moon_c, moon_r, moon_r, 0, 360, 46), 2, 0.03):
		PaintPlan.add_stroke(buf, part, ink, 3.6, 0.92, 0.7)
	for cr in Sx["craters"]:
		PaintPlan.add_stroke(buf, PaintPlan.arc(cr[0], float(cr[1]), float(cr[2]), 0, 360, 14), ink, 2.6, 0.85, 0.75)
		PaintPlan.add_stroke(buf, PaintPlan.arc(cr[0], float(cr[1]) * 0.55, float(cr[2]) * 0.55, 30, 210, 8), ink, 1.6, 0.45, 0.75)
	for k in 8:
		var ang := deg_to_rad(45.0 * float(k))
		var dir := Vector2(cos(ang), sin(ang))
		PaintPlan.add_stroke(buf, PackedVector2Array([moon_c + dir * (moon_r + 4), moon_c + dir * (moon_r + 18)]), ink, 2.0, 0.5, 0.7)

	# ribbon inner flow lines
	for ridx in 2:
		var rib: PackedVector2Array = Sx["rib1"] if ridx == 0 else Sx["rib2"]
		for i in 2:
			var sub := PaintPlan.sub_poly(PaintPlan.offset_poly(rib, rng.randf_range(-8, 8)), 0.08 + 0.18 * i, 0.62 + 0.18 * i)
			PaintPlan.add_stroke(buf, sub, ink, 1.8, 0.55, 0.8)

	# clouds: bumps + baseline + inner swirls
	for c in Sx["clouds"]:
		PaintPlan.add_stroke(buf, PaintScene.cloud_bump_arc(c, 0.0, 184.0, 356.0, 14), ink, 3.2, 0.9, 0.75)
		PaintPlan.add_stroke(buf, PaintScene.cloud_bump_arc(c, float(c[1]) * 0.62, 40.0, 140.0, 8), ink, 2.0, 0.55, 0.75)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(40, 920), Vector2(500, 920)]), ink, 3.2, 0.9, 0.7)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(500, 920), Vector2(960, 920)]), ink, 3.2, 0.9, 0.7)
	for k in 3:
		var cc: Vector2 = (Sx["clouds"][1 + k * 2][0] as Vector2)
		PaintPlan.add_stroke(buf, _spiral(cc + Vector2(0, -4), 6.0, 30.0, 1.1, 20, 0.5 + k, 0.7), ink, 2.2, 0.7, 0.8)

	# lighthouse
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(814, 624), Vector2(802, 764)]), ink, 3.2, 0.92, 0.7)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(836, 624), Vector2(850, 764)]), ink, 3.2, 0.92, 0.7)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(806, 614), Vector2(846, 614), Vector2(846, 624), Vector2(806, 624), Vector2(806, 614)]), ink, 2.8, 0.9, 0.7)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(816, 592), Vector2(836, 592), Vector2(836, 614), Vector2(816, 614), Vector2(816, 592)]), ink, 2.8, 0.9, 0.7)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(808, 592), Vector2(826, 566), Vector2(844, 592)]), ink, 3.2, 0.92, 0.7)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(826, 566), Vector2(826, 552)]), ink, 2.6, 0.9, 0.7)
	for gy in [662.0, 688.0, 712.0, 738.0]:
		var xr := _x_range_at_y(Sx["tower_poly"], gy)
		PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(xr.x, gy), Vector2(xr.y, gy)]), ink, 2.6, 0.88, 0.7)
	for wr in Sx["lh_windows"]:
		var rect: Rect2 = wr
		PaintPlan.add_stroke(buf, PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y), rect.position]), ink, 2.4, 0.88, 0.7)
	var door: Rect2 = Sx["lh_door"]
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(door.position.x, door.end.y), door.position, Vector2(door.end.x, door.position.y), Vector2(door.end.x, door.end.y)]), ink, 2.6, 0.88, 0.7)
	PaintPlan.add_stroke(buf, PackedVector2Array([Sx["beam_apex"], Sx["beam_top"]]), ink, 2.4, 0.75, 0.7)
	PaintPlan.add_stroke(buf, PackedVector2Array([Sx["beam_apex"], Sx["beam_bot"]]), ink, 2.4, 0.75, 0.7)
	PaintPlan.add_stroke(buf, PackedVector2Array([Sx["beam_apex"], Sx["beam_far"]]), ink, 1.8, 0.5, 0.75)

	# lantern jellyfish
	for ln in Sx["lanterns"]:
		var lc: Vector2 = ln[0]
		var lr: float = float(ln[1])
		PaintPlan.add_stroke(buf, PaintPlan.arc(lc, lr, lr * 0.82, 180, 360, 12), ink, 2.8, 0.9, 0.75)
		PaintPlan.add_stroke(buf, PackedVector2Array([lc + Vector2(-lr, 0), lc + Vector2(lr, 0)]), ink, 2.4, 0.85, 0.7)
		for k in 3:
			var tx := lc.x - lr * 0.5 + lr * 0.5 * k
			PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(tx, lc.y), Vector2(tx - 4 + k * 4, lc.y + lr * 1.4), Vector2(tx + 3 - k * 2, lc.y + lr * 2.4)]), ink, 2.0, 0.75, 0.8)

	# birds + small sparkle crosses
	for b in Sx["birds"]:
		var bp: Vector2 = b
		PaintPlan.add_stroke(buf, PackedVector2Array([bp + Vector2(-13, -5), bp, bp + Vector2(13, -5)]), ink, 2.2, 0.8, 0.8)
	for k in 6:
		var st: Array = Sx["stars"][k]
		var sp: Vector2 = st[0]
		var sz: float = float(st[1])
		PaintPlan.add_stroke(buf, PackedVector2Array([sp + Vector2(-sz, 0), sp + Vector2(sz, 0)]), ink, 2.2, 0.75, 0.75)
		PaintPlan.add_stroke(buf, PackedVector2Array([sp + Vector2(0, -sz), sp + Vector2(0, sz)]), ink, 2.2, 0.75, 0.75)

	# hatching (shadow-side texture in the line stage)
	_hatch_belly(buf, rng, Sx, 44, ink, 0.42)
	_hatch_clouds(buf, rng, Sx, 44, Color(0.42, 0.40, 0.55) if not dark else Color(0.72, 0.74, 0.82), 0.4)
	_hatch_moon(buf, rng, Sx, 28, Color(0.62, 0.46, 0.24) if not dark else Color(0.85, 0.74, 0.5), 0.42)
	for k in 14:
		var f := rng.randf_range(0.08, 0.86)
		var p := _pt(Sx["rib1"], f) + Vector2(rng.randf_range(-8, 8), rng.randf_range(4, 18))
		var ang := deg_to_rad(rng.randf_range(35, 65))
		var d := Vector2(cos(ang), sin(ang)) * rng.randf_range(9, 16)
		PaintPlan.add_stroke(buf, PackedVector2Array([p - d, p + d]), ink, 2.0, 0.38, 0.8)
	return buf


static func _x_range_at_y(poly: PackedVector2Array, y: float) -> Vector2:
	var xs := PackedFloat64Array()
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		if (a.y <= y and b.y > y) or (b.y <= y and a.y > y):
			var t := (y - a.y) / (b.y - a.y)
			xs.append(a.x + (b.x - a.x) * t)
	if xs.is_empty():
		return Vector2.ZERO
	xs.sort()
	return Vector2(xs[0], xs[xs.size() - 1])


static func _hatch_belly(buf: Array, rng: RandomNumberGenerator, Sx: Dictionary, count: int, col: Color, alpha: float) -> void:
	var belly: PackedVector2Array = Sx["belly"]
	for _i in count:
		var f := rng.randf_range(0.04, 0.82)
		var d := PaintPlan.offset_poly(belly, rng.randf_range(10, 46))
		var p := _pt(d, f)
		var ang := deg_to_rad(rng.randf_range(18, 34))
		var dv := Vector2(cos(ang), sin(ang)) * rng.randf_range(6.0, 12.0) * 0.5
		PaintPlan.add_stroke(buf, PackedVector2Array([p - dv, p + dv]), col, rng.randf_range(1.8, 2.6), alpha, 0.85, null, "hatch")


static func _hatch_clouds(buf: Array, rng: RandomNumberGenerator, Sx: Dictionary, count: int, col: Color, alpha: float) -> void:
	for _i in count:
		var c: Array = Sx["clouds"][rng.randi() % Sx["clouds"].size()]
		var cc: Vector2 = c[0]
		var rr: float = float(c[1])
		var ang := deg_to_rad(rng.randf_range(25, 155))
		var rad := rr - rng.randf_range(14, 44)
		var p := cc + Vector2(cos(ang), sin(ang)) * rad
		var dv := Vector2(cos(ang + 1.2), sin(ang + 1.2)) * rng.randf_range(8, 16) * 0.5
		PaintPlan.add_stroke(buf, PackedVector2Array([p - dv, p + dv]), col, rng.randf_range(1.8, 2.6), alpha, 0.85, null, "hatch")


static func _hatch_moon(buf: Array, rng: RandomNumberGenerator, Sx: Dictionary, count: int, col: Color, alpha: float) -> void:
	var moon_c: Vector2 = Sx["moon_c"]
	var moon_r: float = float(Sx["moon_r"])
	for _i in count:
		var ang := deg_to_rad(rng.randf_range(-20, 110))
		var rad := rng.randf_range(moon_r * 0.35, moon_r - 18)
		var p := moon_c + Vector2(cos(ang), sin(ang)) * rad
		var dv := Vector2(cos(ang + 1.1), sin(ang + 1.1)) * rng.randf_range(8, 16) * 0.5
		PaintPlan.add_stroke(buf, PackedVector2Array([p - dv, p + dv]), col, rng.randf_range(1.8, 2.6), alpha, 0.85, null, "hatch")


# ---------------------------------------------------------------------------
# Stage 3 — 铺设底色 (painterly brush fills)
# ---------------------------------------------------------------------------
static func base(rng: RandomNumberGenerator, ink: Color, Sx: Dictionary, dens: float) -> Array:
	var buf: Array = []
	var body_poly: PackedVector2Array = Sx["body_poly"]
	# whale body: horizontal brush chords + lighter strokes + belly overlay
	var cs: Array = PaintPlan.chords(body_poly, 20.0, 12.0)
	for c in cs:
		var a: Vector2 = c[0]
		var b: Vector2 = c[1]
		var y: float = float(c[2])
		var t := clampf((y - 312.0) / 220.0, 0.0, 1.0)
		var col := PaintPlan.A_WHALE_BACK.lerp(PaintPlan.A_WHALE_MID, t)
		col = col.lightened(rng.randf_range(-0.02, 0.025))
		PaintPlan.add_stroke(buf, PaintPlan.wobble(PackedVector2Array([a, b]), 2.2, 0.05, rng), col, 32.0, 0.95, 0.25, null, "fill")
	for i in cs.size():
		if i % 2 == 0:
			var c: Array = cs[i]
			var a: Vector2 = (c[0] as Vector2).lerp(c[1], 0.18)
			var b: Vector2 = (c[0] as Vector2).lerp(c[1], 0.72)
			PaintPlan.add_stroke(buf, PackedVector2Array([a, b]), PaintPlan.A_WHALE_MID.lightened(0.16), 10.0, 0.5, 0.6, null, "fill")
	# belly overlay (3 interior curves)
	for k in 3:
		var d := 26.0 + 26.0 * float(k)
		var curve := PaintPlan.sub_poly(PaintPlan.offset_poly(Sx["belly"], d), 0.02, 0.93)
		PaintPlan.add_stroke(buf, curve, PaintPlan.A_WHALE_BELLY, [25.0, 22.0, 15.0][k], [0.88, 0.8, 0.7][k], 0.4, null, "fill")

	# fin / tail / dorsal fills
	for key in ["fin", "tail_up", "tail_lo", "dorsal"]:
		var poly: PackedVector2Array = Sx[key]
		var chords: Array = PaintPlan.chords(poly, 16.0, 5.0)
		for c in chords:
			PaintPlan.add_stroke(buf, PackedVector2Array([c[0], c[1]]), PaintPlan.A_WHALE_MID.lightened(rng.randf_range(-0.01, 0.04)), 26.0, 0.92, 0.25, null, "fill")
	# horn fill
	PaintPlan.add_stroke(buf, Sx["horn_mid"], PaintPlan.A_HORN, 13.0, 0.92, 0.4, null, "fill")
	PaintPlan.add_stroke(buf, PaintPlan.sub_poly(Sx["horn_mid"], 0.05, 0.75), PaintPlan.A_MOON_HI, 6.0, 0.7, 0.5, null, "fill")

	# face fills
	PaintPlan.dot(buf, Sx["eye_c"], 9.0, PaintPlan.A_IRIS, 0.95)
	PaintPlan.dot(buf, Sx["eye_c"], 4.8, PaintPlan.A_EYE, 0.95)
	PaintPlan.dot(buf, Sx["eye_c"] + Vector2(-3.5, -3.5), 2.4, PaintPlan.A_WHITE, 0.95)

	# moon: spiral/concentric broad brush rings
	var moon_c: Vector2 = Sx["moon_c"]
	var moon_r: float = float(Sx["moon_r"])
	for k in 4:
		var rr := moon_r * (0.88 - 0.225 * float(k))
		var ang0 := 15.0 + 80.0 * float(k)
		var ring := PaintPlan.arc(moon_c, rr, rr, ang0, ang0 + 368.0, 30)
		PaintPlan.add_stroke(buf, ring, PaintPlan.A_MOON.lightened(0.03 * float(k)), 44.0, 0.92, 0.3, null, "fill")
	PaintPlan.add_stroke(buf, PaintPlan.arc(moon_c, moon_r, moon_r, 0, 360, 44), PaintPlan.A_MOON, 10.0, 0.9, 0.3, null, "fill")
	PaintPlan.add_stroke(buf, PaintPlan.arc(moon_c, moon_r * 0.72, moon_r * 0.72, 200, 310, 14), PaintPlan.A_MOON_HI, 18.0, 0.55, 0.4, null, "fill")

	# ribbons: gradient segments (teal -> gold -> coral)
	_ribbon_base(buf, Sx["rib1"], 0.0, 0.30, PaintPlan.A_RIB_TEAL, PaintPlan.A_RIB_GOLD, 38.0)
	_ribbon_base(buf, Sx["rib1"], 0.27, 0.57, PaintPlan.A_RIB_GOLD, PaintPlan.A_RIB_CORAL, 32.0)
	_ribbon_base(buf, Sx["rib1"], 0.54, 0.81, PaintPlan.A_RIB_CORAL, PaintPlan.A_RIB_CORAL.lightened(0.12), 26.0)
	_ribbon_base(buf, Sx["rib1"], 0.78, 1.0, PaintPlan.A_RIB_CORAL, PaintPlan.A_RIB_PINK, 16.0)
	PaintPlan.add_stroke(buf, PaintPlan.sub_poly(Sx["rib1"], 0.04, 0.62), PaintPlan.A_WHITE, 12.0, 0.32, 0.5, null, "fill")
	PaintPlan.add_stroke(buf, PaintPlan.sub_poly(Sx["rib1"], 0.5, 0.96), PaintPlan.A_WHITE, 8.0, 0.28, 0.5, null, "fill")
	_ribbon_base(buf, Sx["rib2"], 0.0, 0.42, PaintPlan.A_RIB_PERI, PaintPlan.A_RIB_PINK, 22.0)
	_ribbon_base(buf, Sx["rib2"], 0.4, 0.78, PaintPlan.A_RIB_PINK, PaintPlan.A_RIB_GOLD, 20.0)
	_ribbon_base(buf, Sx["rib2"], 0.76, 1.0, PaintPlan.A_RIB_GOLD, PaintPlan.A_RIB_GOLD.lightened(0.15), 12.0)

	# clouds: union fill chords + pink underlight + top highlight
	for c in PaintPlan.union_chords(Sx["clouds"], 19.0, 916.0, 12.0):
		PaintPlan.add_stroke(buf, PackedVector2Array([c[0], c[1]]), PaintPlan.A_CLOUD.lightened(rng.randf_range(-0.015, 0.015)), 30.0, 0.95, 0.25, null, "fill")
	for k in 5:
		var circle: Array = Sx["clouds"][k]
		var cc: Vector2 = circle[0]
		var rr2: float = float(circle[1])
		PaintPlan.add_stroke(buf, PaintPlan.arc(cc, rr2 * 0.72, rr2 * 0.72, 35, 145, 12), Color(0.98, 0.82, 0.86), 16.0, 0.55, 0.4, null, "fill")
	for k in 3:
		var circle: Array = Sx["clouds"][k + 1]
		var cc2: Vector2 = circle[0]
		var rr3: float = float(circle[1])
		PaintPlan.add_stroke(buf, PaintPlan.arc(cc2, rr3 - 5, rr3 - 5, 205, 330, 13), PaintPlan.A_CLOUD_HI, 11.0, 0.75, 0.4, null, "fill")

	# lighthouse fills
	for c in PaintPlan.chords(Sx["tower_poly"], 16.0, 3.0):
		PaintPlan.add_stroke(buf, PackedVector2Array([c[0], c[1]]), PaintPlan.A_LH_CREAM, 24.0, 0.95, 0.2, null, "fill")
	for gy in [675.0, 725.0]:
		var xr: Vector2 = _x_range_at_y(Sx["tower_poly"], gy)
		PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(xr.x + 2, gy), Vector2(xr.y - 2, gy)]), PaintPlan.A_LH_CORAL, 18.0, 0.92, 0.2, null, "fill")
	for c in PaintPlan.chords(Sx["roof"], 7.0, 2.0):
		PaintPlan.add_stroke(buf, PackedVector2Array([c[0], c[1]]), PaintPlan.A_LH_ROOF, 18.0, 0.95, 0.15, null, "fill")
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(808, 618), Vector2(844, 618)]), PaintPlan.A_LH_ROOF, 10.0, 0.9, 0.2, null, "fill")
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(818, 603), Vector2(834, 603)]), PaintPlan.A_WINDOW, 18.0, 0.95, 0.2, null, "fill")
	for wr in Sx["lh_windows"]:
		var rect: Rect2 = wr
		PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(rect.position.x, rect.get_center().y), Vector2(rect.end.x, rect.get_center().y)]), PaintPlan.A_WINDOW, 8.0, 0.94, 0.15, null, "fill")
	var door: Rect2 = Sx["lh_door"]
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(door.position.x + 1, door.position.y + 9), Vector2(door.end.x - 1, door.position.y + 9)]), PaintPlan.A_LH_ROOF.lightened(0.12), 10.0, 0.9, 0.2, null, "fill")
	# beam wash
	PaintPlan.add_stroke(buf, PackedVector2Array([Sx["beam_apex"], Sx["beam_far"]]), PaintPlan.A_WINDOW, 34.0, 0.16, 0.3, null, "fill")
	PaintPlan.add_stroke(buf, PackedVector2Array([Sx["beam_apex"], Sx["beam_far"]]), PaintPlan.A_MOON_HI, 16.0, 0.24, 0.35, null, "fill")

	# lantern jellyfish glows
	for ln in Sx["lanterns"]:
		var lc: Vector2 = ln[0]
		var lr: float = float(ln[1])
		PaintPlan.dot(buf, lc + Vector2(0, -lr * 0.25), lr * 1.35, PaintPlan.A_RIB_GOLD, 0.25)
		PaintPlan.dot(buf, lc + Vector2(0, -lr * 0.25), lr * 0.72, PaintPlan.A_RIB_GOLD.lightened(0.2), 0.92)

	# a few warm color specks
	for k in 6:
		var st: Array = Sx["stars"][k]
		PaintPlan.dot(buf, st[0], 3.0, PaintPlan.A_STAR, 0.85)
	return buf


static func _ribbon_base(buf: Array, rib: PackedVector2Array, f0: float, f1: float, c0: Color, c1: Color, width: float) -> void:
	var part := PaintPlan.sub_poly(rib, f0, f1)
	PaintPlan.add_stroke(buf, part, c0, width, 0.88, 0.32, c1, "fill")


# ---------------------------------------------------------------------------
# Stage 4 — 明暗塑造 (shading, rim light, hatching)
# ---------------------------------------------------------------------------
static func shade(rng: RandomNumberGenerator, ink: Color, dark: bool, Sx: Dictionary, dens: float) -> Array:
	var buf: Array = []
	var belly: PackedVector2Array = Sx["belly"]
	var back: PackedVector2Array = Sx["back"]
	var moon_c: Vector2 = Sx["moon_c"]
	var moon_r: float = float(Sx["moon_r"])

	# whale: belly shadow bands + back under-shadow + rim light
	for k in 2:
		var d := 11.0 + 15.0 * float(k)
		var curve := PaintPlan.sub_poly(PaintPlan.offset_poly(belly, d), 0.03, 0.96)
		for part in PaintPlan.split_poly(curve, 2, 0.03):
			PaintPlan.add_stroke(buf, part, PaintPlan.A_WHALE_DEEP, 24.0 - 6.0 * float(k), 0.5 - 0.1 * float(k), 0.5, null, "fill")
	for part in PaintPlan.split_poly(PaintPlan.sub_poly(PaintPlan.offset_poly(back, 32.0), 0.02, 0.86), 2, 0.03):
		PaintPlan.add_stroke(buf, part, PaintPlan.A_WHALE_BACK.darkened(0.12), 28.0, 0.42, 0.5, null, "fill")
	for part in PaintPlan.split_poly(PaintPlan.sub_poly(PaintPlan.offset_poly(back, 7.0), 0.04, 0.96), 2, 0.03):
		PaintPlan.add_stroke(buf, part, PaintPlan.A_GLOW, 7.0, 0.85, 0.5, null, "fill")
	for part in PaintPlan.split_poly(PaintPlan.sub_poly(PaintPlan.offset_poly(back, 13.0), 0.1, 0.9), 2, 0.03):
		PaintPlan.add_stroke(buf, part, PaintPlan.A_WHITE, 3.0, 0.75, 0.6, null, "line")

	# fin / tail / dorsal / horn shadows + highlights
	PaintPlan.add_stroke(buf, PaintPlan.sub_poly(Sx["horn_lo"], 0.05, 0.95), PaintPlan.A_HORN_SH, 8.0, 0.75, 0.45, null, "fill")
	PaintPlan.add_stroke(buf, PaintPlan.sub_poly(Sx["horn_up"], 0.12, 0.9), PaintPlan.A_WHITE, 3.2, 0.7, 0.6, null, "line")
	for poly_key in ["fin", "tail_up", "tail_lo", "dorsal"]:
		var chords: Array = PaintPlan.chords(Sx[poly_key], 26.0, 12.0)
		for i in chords.size():
			if i >= chords.size() - 1:
				PaintPlan.add_stroke(buf, PackedVector2Array([chords[i][0], chords[i][1]]), PaintPlan.A_WHALE_DEEP, 15.0, 0.4, 0.5, null, "fill")
	for sp in Sx["spots"]:
		if rng.randf() < 0.65:
			PaintPlan.dot(buf, sp + Vector2(2, 3), 7.5, PaintPlan.A_WHALE_BACK, 0.4)

	# moon terminator (lower-right shadow crescents) + craters + rim shadow
	var tc: Vector2 = moon_c + Vector2(-26, -20)
	for k in 3:
		var rr := moon_r * (0.9 - 0.22 * float(k))
		PaintPlan.add_stroke(buf, PaintPlan.arc(tc, rr, rr, 0.0, 128.0, 16), PaintPlan.A_MOON_DEEP, 28.0 - 5.0 * float(k), 0.5, 0.45, null, "fill")
	for cr in Sx["craters"]:
		PaintPlan.add_stroke(buf, PaintPlan.arc(cr[0], float(cr[1]) * 0.9, float(cr[2]) * 0.9, 10, 170, 8), PaintPlan.A_MOON_DEEP, 6.0, 0.6, 0.5, null, "fill")
	PaintPlan.add_stroke(buf, PaintPlan.arc(moon_c, moon_r - 12, moon_r - 12, 15, 115, 14), PaintPlan.A_MOON_DEEP, 14.0, 0.42, 0.4, null, "fill")

	# ribbons: inner shadow + rim highlight
	for ridx in 2:
		var rib: PackedVector2Array = Sx["rib1"] if ridx == 0 else Sx["rib2"]
		var darkcol := Color(0.15, 0.28, 0.42) if ridx == 0 else Color(0.30, 0.34, 0.62)
		for part in PaintPlan.split_poly(PaintPlan.sub_poly(PaintPlan.offset_poly(rib, 9.0 if ridx == 0 else 6.0), 0.06, 0.94), 2, 0.03):
			PaintPlan.add_stroke(buf, part, darkcol, 12.0, 0.32, 0.5, null, "fill")
		for part in PaintPlan.split_poly(PaintPlan.sub_poly(PaintPlan.offset_poly(rib, -(10.0 if ridx == 0 else 7.0)), 0.02, 0.78), 2, 0.03):
			PaintPlan.add_stroke(buf, part, PaintPlan.A_WHITE, 4.5, 0.55, 0.55, null, "line")

	# clouds: bottom shadow arcs + top highlights
	for c in Sx["clouds"]:
		var cc: Vector2 = c[0]
		var rr2: float = float(c[1])
		PaintPlan.add_stroke(buf, PaintPlan.arc(cc, rr2 - 18, rr2 - 18, 24, 156, 12), PaintPlan.A_CLOUD_SH, 20.0, 0.5, 0.45, null, "fill")
	for k in 4:
		var c2: Array = Sx["clouds"][k]
		var cc2: Vector2 = c2[0]
		var rr3: float = float(c2[1])
		PaintPlan.add_stroke(buf, PaintPlan.arc(cc2, rr3 - 8, rr3 - 8, 212, 322, 12), PaintPlan.A_CLOUD_HI, 9.0, 0.78, 0.45, null, "fill")
	# cloud floor shadow band
	for k in 3:
		var x0 := 80.0 + 280.0 * float(k)
		PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(x0, 908), Vector2(x0 + 250, 908)]), PaintPlan.A_CLOUD_SH, 16.0, 0.45, 0.5, null, "fill")

	# lighthouse shadows
	var xr: Vector2 = _x_range_at_y(Sx["tower_poly"], 700.0)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(xr.y - 9, 630), Vector2(xr.y - 1, 758)]), PaintPlan.A_WHALE_BACK, 14.0, 0.22, 0.4, null, "fill")
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(830, 580), Vector2(840, 590)]), PaintPlan.A_WHALE_BACK, 11.0, 0.3, 0.4, null, "fill")
	PaintPlan.add_stroke(buf, PackedVector2Array([Sx["beam_apex"], Sx["beam_far"]]), PaintPlan.A_WINDOW, 2.5, 0.65, 0.5, null, "line")

	# hatching in shadow regions
	_hatch_belly(buf, rng, Sx, 56, ink.lerp(PaintPlan.A_WHALE_DEEP, 0.35), 0.46)
	_hatch_clouds(buf, rng, Sx, 52, PaintPlan.A_CLOUD_SH.darkened(0.28), 0.42)
	_hatch_moon(buf, rng, Sx, 30, PaintPlan.A_MOON_DEEP.darkened(0.15), 0.44)
	for k in 22:
		var f := rng.randf_range(0.06, 0.9)
		var p := _pt(Sx["rib1"], f) + Vector2(rng.randf_range(-10, 10), rng.randf_range(2, 16))
		var ang := deg_to_rad(rng.randf_range(20, 60))
		var dv := Vector2(cos(ang), sin(ang)) * rng.randf_range(8, 15) * 0.5
		PaintPlan.add_stroke(buf, PackedVector2Array([p - dv, p + dv]), ink.lerp(PaintPlan.A_RIB_CORAL, 0.25), 2.2, 0.4, 0.85, null, "hatch")
	for k in 6:
		var py := rng.randf_range(640, 756)
		var xrr := _x_range_at_y(Sx["tower_poly"], py)
		var px := rng.randf_range(xrr.x + 12, xrr.y - 10)
		PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(px - 6, py), Vector2(px + 6, py - 5)]), ink, 1.8, 0.35, 0.85, null, "hatch")
	return buf


# ---------------------------------------------------------------------------
# Stage 5 — 深入刻画 (highlights, stars, texture, sparkles)
# ---------------------------------------------------------------------------
static func detail(rng: RandomNumberGenerator, ink: Color, dark: bool, Sx: Dictionary, dens: float) -> Array:
	var buf: Array = []
	var body_poly: PackedVector2Array = Sx["body_poly"]
	var moon_c: Vector2 = Sx["moon_c"]
	var moon_r: float = float(Sx["moon_r"])
	var groove_col := ink.lerp(PaintPlan.A_WHALE_DEEP, 0.45)

	# grooves + highlights
	for gr in Sx["grooves"]:
		for part in PaintPlan.split_poly(gr, 2, 0.03):
			PaintPlan.add_stroke(buf, part, groove_col, 2.4, 0.72, 0.8)
	for k in 5:
		var g: PackedVector2Array = Sx["grooves"][k]
		PaintPlan.add_stroke(buf, PaintPlan.sub_poly(PaintPlan.offset_poly(g, -5.0), 0.15, 0.7), PaintPlan.A_WHALE_BELLY, 2.2, 0.5, 0.8)

	# constellation + glowing spots
	var spots: Array = Sx["spots"]
	for i in range(1, spots.size()):
		PaintPlan.add_stroke(buf, PackedVector2Array([spots[i - 1], spots[i]]), ink.lightened(0.1), 1.5, 0.4, 0.7)
	for sp in spots:
		PaintPlan.dot(buf, sp, 5.4, PaintPlan.A_GLOW, 0.95)
		PaintPlan.dot(buf, sp, 2.2, PaintPlan.A_WHITE, 0.95)

	# back rim highlights (short accents)
	for k in 4:
		var part := PaintPlan.sub_poly(PaintPlan.offset_poly(Sx["back"], 6.0), 0.08 + 0.22 * float(k), 0.2 + 0.22 * float(k))
		PaintPlan.add_stroke(buf, part, PaintPlan.A_WHITE, 4.5, 0.85, 0.8)
	for k in 3:
		var part2 := PaintPlan.sub_poly(PaintPlan.offset_poly(Sx["back"], 11.0), 0.16 + 0.25 * float(k), 0.28 + 0.25 * float(k))
		PaintPlan.add_stroke(buf, part2, PaintPlan.A_GLOW, 3.0, 0.7, 0.8)

	# fin rays / tail lines / horn spiral
	var fin_base := Vector2(568, 540)
	for k in 6:
		var tip: Vector2 = Vector2(608 + k * 8, 620 + k * 9)
		PaintPlan.add_stroke(buf, PaintPlan.wobble(PackedVector2Array([fin_base, fin_base.lerp(tip, 0.5) + Vector2(4, -4), tip]), 3.0, 0.06, rng), ink, 2.2, 0.55, 0.8)
	for k in 4:
		var p := Vector2(150 + k * 22, 470 + k * 26)
		PaintPlan.add_stroke(buf, PackedVector2Array([p, p + Vector2(-20, 10)]), ink, 1.8, 0.45, 0.8)
	PaintPlan.add_stroke(buf, PaintPlan.sub_poly(Sx["dorsal"], 0.2, 0.8), ink, 2.0, 0.5, 0.8)
	for band in Sx["horn_bands"]:
		PaintPlan.add_stroke(buf, PackedVector2Array([band[0], band[1]]), PaintPlan.A_HORN_SH.darkened(0.15), 2.4, 0.8, 0.75)
	PaintPlan.add_stroke(buf, PaintPlan.sub_poly(Sx["horn_up"], 0.1, 0.85), PaintPlan.A_WHITE, 2.6, 0.7, 0.8)

	# eye sparkle + lashes + mouth line
	var eye_c: Vector2 = Sx["eye_c"]
	PaintPlan.dot(buf, eye_c + Vector2(-4, -4), 2.6, PaintPlan.A_WHITE, 0.95)
	PaintPlan.dot(buf, eye_c + Vector2(4, 3), 1.4, PaintPlan.A_WHITE, 0.8)
	PaintPlan.add_stroke(buf, PaintPlan.sub_poly(Sx["mouth"], 0.1, 0.8), PaintPlan.A_WHALE_BELLY, 2.0, 0.6, 0.8)
	# bubbles near the snout
	for k in 12:
		var bp := Vector2(878 + rng.randf_range(0, 50), 400 + rng.randf_range(-26, 70))
		var br := rng.randf_range(3.5, 8.0)
		PaintPlan.add_stroke(buf, PaintPlan.arc(bp, br, br, rng.randf_range(0, 90), 360, 8), PaintPlan.A_GLOW, 2.0, 0.6, 0.7)

	# body texture: short strokes, belly scale arcs, glow specks
	var n_tex := int(150.0 * dens)
	for _i in n_tex:
		var p := PaintPlan.random_in_poly(body_poly, rng)
		var ang := rng.randf_range(-0.5, 0.5)
		var dv := Vector2(cos(ang), sin(ang)) * rng.randf_range(5, 11)
		PaintPlan.add_stroke(buf, PackedVector2Array([p - dv, p + dv]), PaintPlan.A_WHALE_BELLY.lerp(PaintPlan.A_WHALE_MID, 0.4), 2.0, 0.32, 0.85)
	var n_scale := int(110.0 * dens)
	for _i in n_scale:
		var p2 := PaintPlan.random_in_poly(body_poly, rng)
		if p2.y < 400.0:
			p2.y = 400.0 + rng.randf_range(0, 120)
		var sr := rng.randf_range(5.0, 9.0)
		PaintPlan.add_stroke(buf, PaintPlan.arc(p2, sr, sr * 0.7, 200, 340, 5), PaintPlan.A_WHALE_BELLY, 1.8, 0.3, 0.75)
	var n_glow := int(50.0 * dens)
	for _i in n_glow:
		var p3 := PaintPlan.random_in_poly(body_poly, rng)
		PaintPlan.dot(buf, p3, rng.randf_range(1.2, 2.2), PaintPlan.A_GLOW, 0.6)

	# moon: rim highlight, crater rings, hatch, dots, sparkles
	PaintPlan.add_stroke(buf, PaintPlan.arc(moon_c, moon_r - 9, moon_r - 9, 196, 302, 16), PaintPlan.A_WHITE, 5.0, 0.85, 0.7)
	PaintPlan.add_stroke(buf, PaintPlan.arc(moon_c, moon_r - 16, moon_r - 16, 210, 286, 12), PaintPlan.A_MOON_HI, 3.0, 0.7, 0.7)
	for cr in Sx["craters"]:
		PaintPlan.add_stroke(buf, PaintPlan.arc(cr[0], float(cr[1]), float(cr[2]), 200, 340, 10), PaintPlan.A_MOON_HI, 2.4, 0.7, 0.75)
		PaintPlan.add_stroke(buf, PaintPlan.arc(cr[0], float(cr[1]) * 0.7, float(cr[2]) * 0.7, 20, 150, 8), PaintPlan.A_MOON_DEEP, 2.0, 0.55, 0.75)
	for _i in int(36.0 * dens):
		var m := _hatch_moon_point(rng, Sx)
		var dv2 := Vector2(cos(1.25), sin(1.25)) * rng.randf_range(4, 8)
		PaintPlan.add_stroke(buf, PackedVector2Array([m - dv2, m + dv2]), PaintPlan.A_MOON_DEEP, 1.8, 0.35, 0.85, null, "hatch")
	for _i in int(40.0 * dens):
		var ang := rng.randf_range(0, TAU)
		var rad := sqrt(rng.randf()) * (moon_r - 14)
		PaintPlan.dot(buf, moon_c + Vector2(cos(ang), sin(ang)) * rad, rng.randf_range(1.4, 2.8), PaintPlan.A_MOON_HI, 0.65)

	# ribbons: highlights, swirls, sparks, dashes
	for ridx in 2:
		var rib: PackedVector2Array = Sx["rib1"] if ridx == 0 else Sx["rib2"]
		for k in 4:
			var sub := PaintPlan.sub_poly(PaintPlan.offset_poly(rib, rng.randf_range(-6, 6)), 0.05 + 0.2 * float(k), 0.2 + 0.2 * float(k))
			PaintPlan.add_stroke(buf, sub, PaintPlan.A_WHITE, 2.6, 0.6, 0.8)
		for k in 3:
			var c := _pt(rib, rng.randf_range(0.15, 0.85))
			PaintPlan.add_stroke(buf, _spiral(c, 2.0, rng.randf_range(14, 24), 1.1, 14, rng.randf() * TAU, 0.8), PaintPlan.A_WHITE, 2.2, 0.55, 0.8)
	for _i in int(46.0 * dens):
		var f := rng.randf_range(0.02, 0.98)
		var p := _pt(Sx["rib1"], f) + Vector2(rng.randf_range(-16, 16), rng.randf_range(-14, 14))
		PaintPlan.dot(buf, p, rng.randf_range(1.6, 3.4), [PaintPlan.A_RIB_GOLD, PaintPlan.A_RIB_TEAL, PaintPlan.A_WHITE][rng.randi() % 3], 0.85)
	for _i in int(50.0 * dens):
		var f2 := rng.randf_range(0.02, 0.97)
		var c2 := _pt(Sx["rib1"], f2)
		var tan := (_pt(Sx["rib1"], minf(1.0, f2 + 0.02)) - c2).normalized()
		var off := Vector2(-tan.y, tan.x) * rng.randf_range(-12, 12)
		var dv3 := tan * rng.randf_range(6, 14) * 0.5
		PaintPlan.add_stroke(buf, PackedVector2Array([c2 + off - dv3, c2 + off + dv3]), PaintPlan.A_WHITE, 2.0, 0.55, 0.85)

	# clouds: swirls, dashes, highlight strokes, dots
	for k in 6:
		var circ: Array = Sx["clouds"][k]
		var cc: Vector2 = circ[0]
		PaintPlan.add_stroke(buf, _spiral(cc + Vector2(rng.randf_range(-20, 20), -18), 5.0, rng.randf_range(20, 34), 1.2, 16, rng.randf() * TAU, 0.65), PaintPlan.A_CLOUD_HI, 2.2, 0.6, 0.8)
	for _i in int(54.0 * dens):
		var circ2: Array = Sx["clouds"][rng.randi() % Sx["clouds"].size()]
		var cc2: Vector2 = circ2[0]
		var rr: float = float(circ2[1])
		var ang := deg_to_rad(rng.randf_range(20, 160))
		var rad := rr - rng.randf_range(8, 46)
		var p := cc2 + Vector2(cos(ang), sin(ang)) * rad
		PaintPlan.add_stroke(buf, PackedVector2Array([p, p + Vector2(rng.randf_range(8, 18), rng.randf_range(-4, 4))]), PaintPlan.A_CLOUD_SH, 2.0, 0.42, 0.8)
	for _i in int(40.0 * dens):
		var circ3: Array = Sx["clouds"][rng.randi() % Sx["clouds"].size()]
		var cc3: Vector2 = circ3[0]
		var rr3: float = float(circ3[1])
		var ang3 := deg_to_rad(rng.randf_range(200, 340))
		var p3 := cc3 + Vector2(cos(ang3), sin(ang3)) * (rr3 - rng.randf_range(6, 28))
		PaintPlan.add_stroke(buf, PackedVector2Array([p3, p3 + Vector2(rng.randf_range(8, 16), rng.randf_range(-3, 3))]), PaintPlan.A_CLOUD_HI, 2.2, 0.65, 0.8)
	for _i in int(36.0 * dens):
		var c4: Vector2 = Sx["clouds"][rng.randi() % Sx["clouds"].size()][0]
		PaintPlan.dot(buf, c4 + Vector2(rng.randf_range(-70, 70), rng.randf_range(-70, 20)), rng.randf_range(1.4, 2.4), PaintPlan.A_WHITE, 0.55)

	# lighthouse details
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(818, 603), Vector2(834, 603)]), PaintPlan.A_WHITE, 2.0, 0.8, 0.7)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(826, 598), Vector2(826, 608)]), PaintPlan.A_WHITE, 2.0, 0.8, 0.7)
	for k in 8:
		var py := 638.0 + 16.0 * float(k)
		var xr := _x_range_at_y(Sx["tower_poly"], py)
		var x0 := xr.x + 6.0 + rng.randf_range(0, 8)
		PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(x0, py), Vector2(x0 + rng.randf_range(8, 14), py)]), PaintPlan.A_LH_CORAL.darkened(0.25), 1.8, 0.5, 0.8)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(808, 592), Vector2(844, 592)]), PaintPlan.A_WHITE, 2.4, 0.6, 0.7)
	PaintPlan.add_stroke(buf, PackedVector2Array([Vector2(826, 552), Vector2(840, 548)]), PaintPlan.A_LH_ROOF, 2.2, 0.85, 0.7)
	for _i in 20:
		var f := rng.randf_range(0.05, 0.98)
		var bp: Vector2 = Sx["beam_apex"]
		var bf: Vector2 = Sx["beam_far"]
		var p: Vector2 = bp.lerp(bf, f) + Vector2(rng.randf_range(-12, 12), rng.randf_range(-16, 16))
		PaintPlan.dot(buf, p, rng.randf_range(1.4, 2.6), PaintPlan.A_MOON_HI, 0.7)

	# lanterns: dome lines, tentacles, glows
	for ln in Sx["lanterns"]:
		var lc: Vector2 = ln[0]
		var lr: float = float(ln[1])
		PaintPlan.add_stroke(buf, PaintPlan.arc(lc, lr * 0.62, lr * 0.52, 190, 350, 8), PaintPlan.A_WHITE, 2.2, 0.75, 0.8)
		for k in 3:
			var tx := lc.x - lr * 0.45 + lr * 0.45 * k
			PaintPlan.add_stroke(buf, PaintPlan.wobble(PackedVector2Array([Vector2(tx, lc.y + 2), Vector2(tx - 3 + k * 3, lc.y + lr * 1.3), Vector2(tx + 2 - k * 2, lc.y + lr * 2.2)]), 2.0, 0.15, rng), PaintPlan.A_RIB_GOLD, 2.0, 0.7, 0.8)
		for k in 3:
			PaintPlan.dot(buf, lc + Vector2(rng.randf_range(-lr, lr), rng.randf_range(lr, lr * 2.2)), rng.randf_range(1.2, 2.2), PaintPlan.A_WHITE, 0.7)

	# sky sparkles (4-point stars) + tiny dots + birds
	for st in Sx["stars"]:
		PaintPlan.star(buf, st[0], float(st[1]), PaintPlan.A_STAR, 0.95, 2.8)
	for _i in int(90.0 * dens):
		var p := Vector2(rng.randf_range(28, 972), rng.randf_range(36, 760))
		PaintPlan.dot(buf, p, rng.randf_range(1.0, 2.4), PaintPlan.A_STAR.lerp(PaintPlan.A_WHITE, rng.randf_range(0.0, 0.6)), 0.7)
	for b in Sx["birds"]:
		var bp: Vector2 = b
		PaintPlan.add_stroke(buf, PackedVector2Array([bp + Vector2(-12, -5), bp, bp + Vector2(12, -5)]), ink, 2.2, 0.8, 0.8)
	return buf


static func _hatch_moon_point(rng: RandomNumberGenerator, Sx: Dictionary) -> Vector2:
	var moon_c: Vector2 = Sx["moon_c"]
	var moon_r: float = float(Sx["moon_r"])
	var ang := rng.randf_range(-0.4, 2.0)
	var rad := rng.randf_range(moon_r * 0.3, moon_r - 16)
	return moon_c + Vector2(cos(ang), sin(ang)) * rad
