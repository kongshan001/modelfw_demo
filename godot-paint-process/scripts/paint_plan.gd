class_name PaintPlan
extends RefCounted

# Deterministic stroke plans for the two painting schemes (original artwork: 《云海星鲸》).
# Design space is 1000 x 1000 (y down). A stroke dict: pts / color / col2? / width / alpha /
# taper / kind, plus t0 / t1 (fractions of its stage duration).
# Runtime and headless smoke build the exact same plans.
#
# Scheme A 「写意细线」: loose gesture sketch with coral guide curves, sketchy double-pass
#   ink lineart, painterly brush fills, hatched chiaroscuro, steady high detail count.
# Scheme B 「结构色块」: construction geometry (ellipses / axes), clean single-pass lineart
#   with pastel washes, flat cel fills, hard-shadow shapes, late detail burst (warp 0.62).

const DESIGN := 1000.0
const STAGE_NAMES: Array[String] = ["构图草稿", "正式线稿", "铺设底色", "明暗塑造", "深入刻画", "终稿对照"]
const STAGE_CODES: Array[String] = ["01", "02", "03", "04", "05", "—"]
const STAGE_DUR: Array[float] = [5.0, 10.0, 9.0, 9.0, 16.0, 3.0]
const TOTAL_DUR := 52.0

# --- Scheme A palette ---------------------------------------------------------
const A_WHALE_BACK := Color(0.20, 0.25, 0.52)
const A_WHALE_MID := Color(0.30, 0.37, 0.69)
const A_WHALE_BELLY := Color(0.71, 0.77, 0.97)
const A_WHALE_DEEP := Color(0.13, 0.17, 0.40)
const A_MOON := Color(0.97, 0.85, 0.55)
const A_MOON_DEEP := Color(0.86, 0.64, 0.30)
const A_MOON_HI := Color(1.0, 0.96, 0.79)
const A_RIB_TEAL := Color(0.26, 0.83, 0.75)
const A_RIB_GOLD := Color(1.0, 0.80, 0.41)
const A_RIB_CORAL := Color(1.0, 0.53, 0.37)
const A_RIB_PERI := Color(0.54, 0.64, 1.0)
const A_RIB_PINK := Color(1.0, 0.66, 0.81)
const A_CLOUD := Color(0.99, 0.95, 0.87)
const A_CLOUD_SH := Color(0.79, 0.73, 0.89)
const A_CLOUD_HI := Color(1.0, 0.99, 0.96)
const A_LH_CREAM := Color(0.97, 0.92, 0.83)
const A_LH_CORAL := Color(0.89, 0.39, 0.31)
const A_LH_ROOF := Color(0.17, 0.23, 0.38)
const A_WINDOW := Color(1.0, 0.89, 0.54)
const A_GLOW := Color(0.56, 0.95, 0.90)
const A_HORN := Color(0.96, 0.90, 0.75)
const A_HORN_SH := Color(0.78, 0.69, 0.55)
const A_EYE := Color(0.10, 0.10, 0.20)
const A_IRIS := Color(0.25, 0.85, 0.82)
const A_WHITE := Color(1.0, 0.99, 0.96)
const A_STAR := Color(1.0, 0.92, 0.62)

# --- Scheme B palette (flat cel) ----------------------------------------------
const B_WHALE := Color(0.48, 0.53, 0.85)
const B_WHALE_BELLY := Color(0.92, 0.93, 1.0)
const B_WHALE_SH := Color(0.29, 0.33, 0.64)
const B_MOON := Color(1.0, 0.88, 0.56)
const B_MOON_SH := Color(0.94, 0.72, 0.38)
const B_MOON_HI := Color(1.0, 0.97, 0.82)
const B_RIB1 := Color(1.0, 0.70, 0.36)
const B_RIB1_SH := Color(0.88, 0.52, 0.24)
const B_RIB2 := Color(0.66, 0.73, 1.0)
const B_RIB2_SH := Color(0.49, 0.56, 0.88)
const B_CLOUD := Color(0.96, 0.90, 0.80)
const B_CLOUD_SH := Color(0.85, 0.78, 0.90)
const B_CLOUD_HI := Color(1.0, 0.98, 0.94)
const B_LH_CREAM := Color(0.96, 0.91, 0.80)
const B_LH_CORAL := Color(0.86, 0.37, 0.30)
const B_WIN := Color(1.0, 0.90, 0.58)
const B_HORN := Color(1.0, 0.94, 0.78)
const B_EYE := Color(0.22, 0.18, 0.35)
const B_IRIS := Color(0.35, 0.72, 0.95)


static func stage_start_times() -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(6)
	var acc := 0.0
	for i in 6:
		out[i] = acc
		acc += STAGE_DUR[i]
	return out


static func stage_index_at(t: float) -> int:
	if t >= TOTAL_DUR:
		return 5
	var acc := 0.0
	for i in 5:
		acc += STAGE_DUR[i]
		if t < acc:
			return i
	return 5


static func build(scheme: String, density: float = 1.0, ink: Color = Color(0.16, 0.15, 0.22), dark_paper: bool = false) -> Dictionary:
	var is_a := scheme == "A"
	var dens := clampf(density, 0.5, 1.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261215 + (101 if is_a else 307)
	var scene := PaintScene.build()
	var stages: Array = []
	if is_a:
		stages.append(PaintArtA.sketch(rng, ink, dark_paper, scene, dens))
		stages.append(PaintArtA.line(rng, ink, dark_paper, scene, dens))
		stages.append(PaintArtA.base(rng, ink, scene, dens))
		stages.append(PaintArtA.shade(rng, ink, dark_paper, scene, dens))
		stages.append(PaintArtA.detail(rng, ink, dark_paper, scene, dens))
	else:
		stages.append(PaintArtB.sketch(rng, ink, dark_paper, scene, dens))
		stages.append(PaintArtB.line(rng, ink, dark_paper, scene, dens))
		stages.append(PaintArtB.base(rng, ink, scene, dens))
		stages.append(PaintArtB.shade(rng, ink, dark_paper, scene, dens))
		stages.append(PaintArtB.detail(rng, ink, dark_paper, scene, dens))
	stages.append([])  # stage 5 = 终稿对照 hold, no new strokes

	# warp < 1 front-loads strokes inside a stage (B's detail burst), > 1 back-loads.
	var warps: Array[float] = [1.0, 1.0, 1.0, 1.0, 0.62 if not is_a else 1.0]
	var out_stages: Array = []
	var total := 0
	var acc_t := 0.0
	for i in 6:
		var arr: Array = stages[i]
		if i < 5:
			_schedule(arr, warps[i])
		if i == 1:
			# ink lineart reads better at 1280x720 (design -> ~0.47x screen scale)
			for st in arr:
				st["width"] = float(st["width"]) * 1.35
		var cnt := arr.size()
		total += cnt
		out_stages.append(arr)
	var stage_info: Array = []
	for i in 6:
		var info := {
			"code": STAGE_CODES[i],
			"name": STAGE_NAMES[i],
			"dur": STAGE_DUR[i],
			"start": acc_t,
			"end": acc_t + STAGE_DUR[i],
			"count": (stages[i] as Array).size(),
		}
		stage_info.append(info)
		acc_t += STAGE_DUR[i]
	return {
		"scheme": scheme,
		"density": dens,
		"ink": ink,
		"dark_paper": dark_paper,
		"total_duration": TOTAL_DUR,
		"stages": stage_info,
		"sts": out_stages,     # strokes per stage (6 entries; stage 5 empty)
		"total_strokes": total,
		"stage_starts": stage_start_times(),
		"stage_dur": PackedFloat64Array(STAGE_DUR),
	}


static func _schedule(arr: Array, warp: float) -> void:
	if arr.is_empty():
		return
	var weights := PackedFloat64Array()
	weights.resize(arr.size())
	var total_w := 0.0
	for i in arr.size():
		var st: Dictionary = arr[i]
		var pts: PackedVector2Array = st["pts"]
		var length := poly_len(pts)
		var w := clampf(0.16 + length / 85.0, 0.20, 2.2)
		if str(st.get("kind", "line")) == "dot":
			w = 0.20
		weights[i] = w
		total_w += w
	var cum := 0.0
	for i in arr.size():
		var f0 := cum / total_w
		cum += weights[i]
		var f1 := cum / total_w
		var t0 := pow(f0, warp)
		var t1 := pow(f1, warp)
		var st: Dictionary = arr[i]
		st["t0"] = t0
		st["t1"] = maxf(t1, t0 + 0.00001)
	# last stroke always finishes at 1.0
	var last: Dictionary = arr[arr.size() - 1]
	last["t1"] = 1.0


# ---------------------------------------------------------------------------
# Geometry utilities shared by PaintScene / PaintArtA / PaintArtB
# ---------------------------------------------------------------------------

static func add_stroke(buf: Array, pts: PackedVector2Array, col: Color, width: float, alpha: float, taper: float = 0.85, col2: Variant = null, kind: String = "line") -> void:
	if pts.size() < 2:
		return
	var d := {
		"pts": pts,
		"color": col,
		"width": width,
		"alpha": clampf(alpha, 0.0, 1.0),
		"taper": taper,
		"kind": kind,
	}
	if col2 != null:
		d["col2"] = col2
	buf.append(d)


static func poly_len(pts: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i].distance_to(pts[i - 1])
	return total


static func cr(ctrl: PackedVector2Array, seg: int = 8, closed: bool = false) -> PackedVector2Array:
	# Catmull-Rom through control points.
	var out := PackedVector2Array()
	var n := ctrl.size()
	if n < 2:
		return ctrl
	var last := n if closed else n - 1
	for i in last:
		var p0: Vector2 = ctrl[(i - 1 + n) % n] if closed else ctrl[maxi(i - 1, 0)]
		var p1: Vector2 = ctrl[i]
		var p2: Vector2 = ctrl[(i + 1) % n] if closed else ctrl[mini(i + 1, n - 1)]
		var p3: Vector2 = ctrl[(i + 2) % n] if closed else ctrl[mini(i + 2, n - 1)]
		for s in seg:
			var t := float(s) / float(seg)
			var t2 := t * t
			var t3 := t2 * t
			var q := 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)
			out.append(q)
	if not closed:
		out.append(ctrl[n - 1])
	return out


static func arc(c: Vector2, rx: float, ry: float, a0_deg: float, a1_deg: float, n: int = 24, rot_deg: float = 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var rot := deg_to_rad(rot_deg)
	for i in n + 1:
		var a := deg_to_rad(lerpf(a0_deg, a1_deg, float(i) / float(n)))
		out.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	return out


static func jitter(pts: PackedVector2Array, amp: float, rng: RandomNumberGenerator) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(pts.size())
	for i in pts.size():
		out[i] = pts[i] + Vector2(rng.randf_range(-amp, amp), rng.randf_range(-amp, amp))
	return out


static func wobble(pts: PackedVector2Array, amp: float, freq: float, rng: RandomNumberGenerator) -> PackedVector2Array:
	# Smooth perpendicular displacement (low-frequency, sketch-like).
	var out := PackedVector2Array()
	var phase := rng.randf() * TAU
	var phase2 := rng.randf() * TAU
	var acc := 0.0
	for i in pts.size():
		if i > 0:
			acc += pts[i].distance_to(pts[i - 1])
		var a := pts[maxi(i - 1, 0)]
		var b := pts[mini(i + 1, pts.size() - 1)]
		var tan := (b - a)
		tan = tan.normalized() if tan.length_squared() > 0.0001 else Vector2.RIGHT
		var nrm := Vector2(-tan.y, tan.x)
		var off := amp * (0.65 * sin(acc * freq + phase) + 0.35 * sin(acc * freq * 2.3 + phase2))
		out.append(pts[i] + nrm * off)
	return out


static func extend_ends(pts: PackedVector2Array, frac: float, rng: RandomNumberGenerator) -> PackedVector2Array:
	if pts.size() < 2 or frac <= 0.0:
		return pts
	var out := pts.duplicate()
	var d0 := (pts[0] - pts[1]).normalized()
	var d1 := (pts[pts.size() - 1] - pts[pts.size() - 2]).normalized()
	var ext0 := pts[0].distance_to(pts[1]) * frac * rng.randf_range(0.4, 1.0)
	var ext1 := pts[pts.size() - 1].distance_to(pts[pts.size() - 2]) * frac * rng.randf_range(0.4, 1.0)
	out[0] = pts[0] + d0 * ext0
	out[out.size() - 1] = pts[pts.size() - 1] + d1 * ext1
	return out


static func split_poly(pts: PackedVector2Array, parts: int, overlap: float = 0.03) -> Array:
	# Split a polyline into `parts` sub-strokes by arc fraction (with slight overlap).
	var out: Array = []
	if pts.size() < 2 or parts <= 1:
		out.append(pts)
		return out
	for k in parts:
		var f0 := maxf(0.0, float(k) / float(parts) - overlap)
		var f1 := minf(1.0, float(k + 1) / float(parts) + overlap)
		out.append(sub_poly(pts, f0, f1))
	return out


static func sub_poly(pts: PackedVector2Array, f0: float, f1: float) -> PackedVector2Array:
	var total := poly_len(pts)
	if total <= 0.0001 or pts.size() < 2:
		return pts
	var a := clampf(f0, 0.0, 1.0) * total
	var b := clampf(f1, 0.0, 1.0) * total
	if b <= a + 0.001:
		return PackedVector2Array()
	var out := PackedVector2Array()
	var acc := 0.0
	for i in range(1, pts.size()):
		var seg := pts[i].distance_to(pts[i - 1])
		var s0 := acc
		var s1 := acc + seg
		acc = s1
		if s1 < a or s0 > b:
			continue
		if s0 < a and seg > 0.0:
			out.append(pts[i - 1].lerp(pts[i], (a - s0) / seg))
		elif out.is_empty():
			out.append(pts[i - 1])
		if s1 > b and seg > 0.0:
			out.append(pts[i - 1].lerp(pts[i], (b - s0) / seg))
		else:
			out.append(pts[i])
	return out


static func offset_poly(pts: PackedVector2Array, dist: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(pts.size())
	for i in pts.size():
		var a := pts[maxi(i - 1, 0)]
		var b := pts[mini(i + 1, pts.size() - 1)]
		var tan := b - a
		tan = tan.normalized() if tan.length_squared() > 0.0001 else Vector2.RIGHT
		out[i] = pts[i] + Vector2(-tan.y, tan.x) * dist
	return out


static func _interval_insert(list: Array, x0: float, x1: float) -> void:
	# Insertion-keep-sorted helper for scanline intervals.
	var i := list.size()
	list.append([x0, x1])
	while i > 0 and float(list[i - 1][0]) > x0:
		list[i] = list[i - 1]
		i -= 1
	list[i] = [x0, x1]


static func chords(poly: PackedVector2Array, y_step: float, inset_x: float = 8.0) -> Array:
	# Horizontal scanline chords inside a closed polygon -> Array of [Vector2 a, Vector2 b, float y].
	var out: Array = []
	var n := poly.size()
	if n < 3:
		return out
	var lo := INF
	var hi := -INF
	for p in poly:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	var y := ceilf(lo / y_step) * y_step
	while y < hi:
		var xs := PackedFloat64Array()
		for i in n:
			var a := poly[i]
			var b := poly[(i + 1) % n]
			if (a.y <= y and b.y > y) or (b.y <= y and a.y > y):
				var t := (y - a.y) / (b.y - a.y)
				xs.append(a.x + (b.x - a.x) * t)
		xs.sort()
		var k := 0
		while k + 1 < xs.size():
			var x0 := xs[k] + inset_x
			var x1 := xs[k + 1] - inset_x
			if x1 - x0 > 14.0:
				out.append([Vector2(x0, y), Vector2(x1, y), y])
			k += 2
		y += y_step
	return out


static func union_chords(circles: Array, y_step: float, y_bottom: float, inset_x: float = 10.0) -> Array:
	# Horizontal chords inside a union of [center: Vector2, r: float] circles, clipped at y_bottom.
	var out: Array = []
	var y_min := INF
	for c in circles:
		y_min = minf(y_min, (c[0] as Vector2).y - float(c[1]))
	var y := ceilf(y_min / y_step) * y_step
	while y < y_bottom:
		var iv: Array = []
		for c in circles:
			var cc: Vector2 = c[0]
			var rr: float = float(c[1])
			var dy := y - cc.y
			if absf(dy) < rr:
				var dx := sqrt(rr * rr - dy * dy)
				_interval_insert(iv, cc.x - dx, cc.x + dx)
		# merge overlapping intervals
		var merged: Array = []
		for it in iv:
			var a: float = it[0]
			var b: float = it[1]
			if merged.is_empty() or a > float(merged[merged.size() - 1][1]):
				merged.append([a, b])
			elif b > float(merged[merged.size() - 1][1]):
				merged[merged.size() - 1][1] = b
		for m in merged:
			var x0: float = float(m[0]) + inset_x
			var x1: float = float(m[1]) - inset_x
			if x1 - x0 > 14.0:
				out.append([Vector2(x0, y), Vector2(x1, y), y])
		y += y_step
	return out


static func point_in_poly(pt: Vector2, poly: PackedVector2Array) -> bool:
	return Geometry2D.is_point_in_polygon(pt, poly)


static func random_in_poly(poly: PackedVector2Array, rng: RandomNumberGenerator) -> Vector2:
	for _i in 40:
		var p := Vector2(rng.randf_range(0.0, DESIGN), rng.randf_range(0.0, DESIGN))
		if point_in_poly(p, poly):
			return p
	return poly[0]


static func star(buf: Array, center: Vector2, size: float, col: Color, alpha: float = 0.95, width: float = 3.2) -> void:
	# Four-point sparkle: 4 tapered rays + a small centre dot.
	var dirs := [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]
	for d in dirs:
		var dv: Vector2 = d
		add_stroke(buf, PackedVector2Array([center + dv * size * 0.12, center + dv * size]), col, width, alpha, 0.9, null, "line")
	add_stroke(buf, PackedVector2Array([center + Vector2(-0.8, 0.8), center + Vector2(0.8, -0.8)]), col, width * 0.8, alpha * 0.85, 0.85, null, "line")
	add_stroke(buf, PackedVector2Array([center + Vector2(-1.2, 1.2), center + Vector2(0.3, 0.3)]), col, width * 0.9, alpha, 0.0, null, "dot")
	# diagonal short rays
	for d in [Vector2(0.7, 0.7), Vector2(-0.7, 0.7), Vector2(0.7, -0.7), Vector2(-0.7, -0.7)]:
		var dv2: Vector2 = d
		add_stroke(buf, PackedVector2Array([center + dv2 * size * 0.25, center + dv2 * size * 0.62]), col, width * 0.7, alpha * 0.8, 0.8, null, "line")


static func dot(buf: Array, p: Vector2, r: float, col: Color, alpha: float = 0.9) -> void:
	add_stroke(buf, PackedVector2Array([p, p + Vector2(0.8, 0.2)]), col, r * 2.0, alpha, 0.0, null, "dot")
