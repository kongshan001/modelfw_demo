class_name StrokeGeo
extends RefCounted

# Ribbon geometry builder for brush strokes (original, design-space coords 0..1000).
# A stroke dict: { pts: PackedVector2Array, color: Color, col2?: Color, width: float,
#                  alpha: float, taper: float, t0: float, t1: float, ... }
# Output: triangle strip with width profile (taper), optional gradient (col -> col2),
# per-vertex alpha fade at both ends, UV.x = across (0..1), UV.y = arc length.

const STEP := 7.0          # target sample spacing along the stroke (design units)
const MIN_HALF_WIDTH := 0.45

class GeomBuf extends RefCounted:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()


static func polyline_length(pts: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i].distance_to(pts[i - 1])
	return total


static func resample(pts: PackedVector2Array, step: float, limit: float = -1.0) -> PackedVector2Array:
	# Resample at ~step spacing (always keeping both ends). limit >= 0 cuts at arc length.
	var out := PackedVector2Array()
	if pts.size() == 0:
		return out
	if pts.size() == 1:
		out.append(pts[0])
		return out
	var segs := PackedFloat64Array()
	segs.resize(pts.size())
	segs[0] = 0.0
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i].distance_to(pts[i - 1])
		segs[i] = total
	if total <= 0.0001:
		out.append(pts[0])
		return out
	var lim := total if limit < 0.0 else minf(total, limit)
	if lim <= 0.0001:
		return out
	var count := maxi(1, int(ceil(lim / step)))
	out.append(pts[0])
	var seg_i := 0
	for k in range(1, count + 1):
		var target := lim * float(k) / float(count)
		while seg_i < pts.size() - 2 and segs[seg_i + 1] < target:
			seg_i += 1
		var a := pts[seg_i]
		var b := pts[seg_i + 1]
		var seg_len := segs[seg_i + 1] - segs[seg_i]
		var t := 0.0 if seg_len <= 0.0001 else (target - segs[seg_i]) / seg_len
		out.append(a.lerp(b, clampf(t, 0.0, 1.0)))
	return out


static func arc_point(pts: PackedVector2Array, frac: float) -> Dictionary:
	# Position + tangent on the polyline at arc-length fraction frac (0..1).
	var total := polyline_length(pts)
	if pts.size() == 0 or total <= 0.0001:
		return {"pos": Vector2.ZERO, "tangent": Vector2.RIGHT}
	var target := clampf(frac, 0.0, 1.0) * total
	var acc := 0.0
	for i in range(1, pts.size()):
		var seg_len := pts[i].distance_to(pts[i - 1])
		if acc + seg_len >= target or i == pts.size() - 1:
			var t := 0.0 if seg_len <= 0.0001 else (target - acc) / seg_len
			var dir := (pts[i] - pts[i - 1])
			var tan := dir.normalized() if dir.length_squared() > 0.0001 else Vector2.RIGHT
			return {"pos": pts[i - 1].lerp(pts[i], clampf(t, 0.0, 1.0)), "tangent": tan}
		acc += seg_len
	return {"pos": pts[pts.size() - 1], "tangent": Vector2.RIGHT}


static func _append_one(buf: GeomBuf, stroke: Dictionary, width_scale: float, partial: float) -> void:
	var pts: PackedVector2Array = stroke["pts"]
	if pts.size() < 2:
		return
	var total := polyline_length(pts)
	if total <= 0.0001:
		return
	var limit := -1.0
	if partial < 0.999:
		limit = total * clampf(partial, 0.0, 1.0)
		if limit < 0.6:
			return
	var samples := resample(pts, STEP, limit)
	var ns := samples.size()
	if ns < 2:
		return

	var base_color: Color = stroke["color"]
	var has_grad: bool = stroke.has("col2")
	var color2: Color = stroke["col2"] if has_grad else base_color
	var alpha := float(stroke["alpha"])
	var half_w := float(stroke["width"]) * 0.5 * width_scale
	var taper := float(stroke.get("taper", 0.85))
	var full_alpha := partial >= 0.999

	var base_idx := buf.points.size()
	var arc := 0.0
	for i in ns:
		if i > 0:
			arc += samples[i].distance_to(samples[i - 1])
		var a := samples[maxi(i - 1, 0)]
		var b := samples[mini(i + 1, ns - 1)]
		var tan := b - a
		if tan.length_squared() < 0.000001:
			tan = Vector2.RIGHT
		tan = tan.normalized()
		var normal := Vector2(-tan.y, tan.x)
		var t := clampf(arc / total, 0.0, 1.0)   # fraction of the FULL stroke (taper shape)
		var prof := 1.0
		if taper > 0.0:
			prof = lerpf(1.0, pow(sin(PI * t), 0.42), taper)
			prof = maxf(prof, 0.16)
		var hw := maxf(MIN_HALF_WIDTH, half_w * prof)
		var p := samples[i]
		buf.points.append(p + normal * hw)
		buf.points.append(p - normal * hw)

		var c := base_color.lerp(color2, t)
		var af := smoothstep(0.0, 0.045, t)
		if full_alpha:
			af *= smoothstep(1.0, 0.94, t)
		var va := clampf(alpha * af, 0.0, 1.0)
		buf.colors.append(Color(c.r, c.g, c.b, va))
		buf.colors.append(Color(c.r, c.g, c.b, va))
		var uv_y := arc
		if str(stroke.get("kind", "line")) == "fill":
			uv_y = -arc - 1.0
		buf.uvs.append(Vector2(0.0, uv_y))
		buf.uvs.append(Vector2(1.0, uv_y))

	for i in range(ns - 1):
		var v := base_idx + i * 2
		buf.indices.append(v)
		buf.indices.append(v + 1)
		buf.indices.append(v + 2)
		buf.indices.append(v + 1)
		buf.indices.append(v + 3)
		buf.indices.append(v + 2)


static func build_batch(strokes: Array, from_i: int, to_i: int, width_scale: float) -> GeomBuf:
	var buf := GeomBuf.new()
	for i in range(from_i, to_i):
		_append_one(buf, strokes[i], width_scale, 1.0)
	return buf


static func build_one(stroke: Dictionary, width_scale: float, partial: float = 1.0) -> GeomBuf:
	var buf := GeomBuf.new()
	_append_one(buf, stroke, width_scale, partial)
	return buf


static func merge_into(dst: GeomBuf, src: GeomBuf) -> void:
	# Append src geometry (with index offset) into dst.
	var base := dst.points.size()
	if src.points.size() == 0:
		return
	dst.points.append_array(src.points)
	dst.colors.append_array(src.colors)
	dst.uvs.append_array(src.uvs)
	if base == 0:
		dst.indices.append_array(src.indices)
	else:
		for idx in src.indices:
			dst.indices.append(idx + base)
