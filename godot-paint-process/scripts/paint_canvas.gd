class_name PaintCanvas
extends Node2D

# One scheme's painting surface (design space 1000 x 1000, scaled into a screen rect).
#
# Incremental drawing without per-frame rebuilds:
#  * Each stage has a "frozen" layer (Node2D whose RenderingServer canvas item receives
#    triangle-array commands only when 64-stroke blocks complete) and a small "live" layer
#    (Node2D._draw, at most 63 strokes) so newly completed strokes show immediately.
#    Draw calls therefore stay bounded (~strokes / 64) no matter how long playback runs.
#  * Only the single active stroke ribbon + brush cursor are redrawn every frame.
#  * Layer order (bottom -> top): sketch, base colours, shading, ink lineart, detail.

const DESIGN := 1000.0
const PAINT_STAGES := 5
const FLUSH_STROKES := 64
# Bottom -> top paint order: sketch, base colours, shading, ink lineart, detail.
const LAYER_ORDER: Array[int] = [0, 2, 3, 1, 4]

static var _mat_cache: ShaderMaterial = null


class FrozenNode extends Node2D:
	var canvas = null


class LiveNode extends Node2D:
	var canvas = null
	var stage_idx: int = 0

	func _draw() -> void:
		if canvas != null:
			canvas.draw_live(stage_idx, self)


class OverlayNode extends Node2D:
	var canvas = null

	func _draw() -> void:
		if canvas != null:
			canvas.draw_active(self)


class CursorNode extends Node2D:
	var canvas = null

	func _draw() -> void:
		if canvas != null:
			canvas.draw_cursor(self)


var scheme: String = "A"
var plan: Dictionary = {}
var stage_strokes: Array = []
var stage_starts := PackedFloat64Array()
var stage_dur := PackedFloat64Array()
var total_duration: float = 52.0
var completed := PackedInt32Array([0, 0, 0, 0, 0])
var width_scale: float = 1.0
var show_cursor: bool = true
var accent_color := Color(0.18, 0.58, 0.80)
var triangles_total: int = 0

var _frozen_rids: Array[RID] = []
var _frozen_nodes: Array = []
var _live_nodes: Array = []
var _live_bufs: Array = []
var _live_counts := PackedInt32Array([0, 0, 0, 0, 0])
var _layers_ready: bool = false
var _overlay: Node2D = null
var _cursor: Node2D = null
var _active: Array = []
var _had_active: bool = false
var _last_t: float = -1.0
var _time: float = 0.0


static func _material() -> ShaderMaterial:
	if _mat_cache == null:
		_mat_cache = ShaderMaterial.new()
		_mat_cache.shader = load("res://shaders/brush_stroke.gdshader")
	return _mat_cache


func _ready() -> void:
	_ensure_layers()


func _ensure_layers() -> void:
	if _layers_ready:
		return
	_layers_ready = true
	var mat := _material()
	_frozen_rids.resize(PAINT_STAGES)
	_frozen_nodes.resize(PAINT_STAGES)
	_live_nodes.resize(PAINT_STAGES)
	_live_bufs.resize(PAINT_STAGES)
	for k in PAINT_STAGES:
		_live_bufs[k] = StrokeGeo.GeomBuf.new()
	for zi in LAYER_ORDER.size():
		var stage_idx: int = LAYER_ORDER[zi]
		var fz := FrozenNode.new()
		fz.name = "Frozen%d" % stage_idx
		fz.canvas = self
		fz.z_index = zi * 2
		fz.material = mat
		add_child(fz)
		_frozen_rids[stage_idx] = fz.get_canvas_item()
		_frozen_nodes[stage_idx] = fz
		var lv := LiveNode.new()
		lv.name = "Live%d" % stage_idx
		lv.canvas = self
		lv.stage_idx = stage_idx
		lv.z_index = zi * 2 + 1
		lv.material = mat
		add_child(lv)
		_live_nodes[stage_idx] = lv
	_overlay = OverlayNode.new()
	_overlay.name = "ActiveOverlay"
	_overlay.canvas = self
	_overlay.material = mat
	_overlay.z_index = 20
	add_child(_overlay)
	_cursor = CursorNode.new()
	_cursor.name = "BrushCursor"
	_cursor.canvas = self
	_cursor.z_index = 30
	add_child(_cursor)


func _exit_tree() -> void:
	_frozen_rids.clear()
	_frozen_nodes.clear()
	_live_nodes.clear()
	_live_bufs.clear()
	_layers_ready = false
	_overlay = null
	_cursor = null


func set_rect(rect: Rect2) -> void:
	var s := minf(rect.size.x, rect.size.y) / DESIGN
	scale = Vector2(s, s)
	position = rect.position + (rect.size - Vector2(DESIGN, DESIGN) * s) * 0.5


func set_plan(p: Dictionary) -> void:
	plan = p
	scheme = str(p.get("scheme", "A"))
	stage_strokes.clear()
	var sts: Array = p["sts"]
	for i in PAINT_STAGES:
		stage_strokes.append(sts[i])
	stage_starts = PackedFloat64Array(p["stage_starts"])
	stage_dur = PackedFloat64Array(p["stage_dur"])
	total_duration = float(p["total_duration"])
	accent_color = Color(0.18, 0.58, 0.80) if scheme == "A" else Color(0.23, 0.64, 0.42)
	completed = PackedInt32Array([0, 0, 0, 0, 0])
	_clear_layers()
	_last_t = -1.0
	_active.clear()
	_had_active = false
	_time = 0.0
	if is_inside_tree():
		_ensure_layers()


func _clear_layers() -> void:
	if not _layers_ready:
		return
	for rid in _frozen_rids:
		RenderingServer.canvas_item_clear(rid)
	for k in PAINT_STAGES:
		_live_bufs[k] = StrokeGeo.GeomBuf.new()
		_live_counts[k] = 0
		if _live_nodes[k] != null:
			(_live_nodes[k] as Node2D).queue_redraw()
	triangles_total = 0


func _count_t1_le(arr: Array, u: float) -> int:
	var lo := 0
	var hi := arr.size()
	while lo < hi:
		var mid := (lo + hi) >> 1
		if float(arr[mid]["t1"]) <= u:
			lo = mid + 1
		else:
			hi = mid
	return lo


func _first_t1_gt(arr: Array, u: float) -> int:
	var lo := 0
	var hi := arr.size()
	while lo < hi:
		var mid := (lo + hi) >> 1
		if float(arr[mid]["t1"]) <= u:
			lo = mid + 1
		else:
			hi = mid
	return lo


func _flush_live(stage_idx: int) -> void:
	var buf: StrokeGeo.GeomBuf = _live_bufs[stage_idx]
	if buf.indices.size() > 0:
		RenderingServer.canvas_item_add_triangle_array(_frozen_rids[stage_idx], buf.indices, buf.points, buf.colors, buf.uvs)
		_live_bufs[stage_idx] = StrokeGeo.GeomBuf.new()
		_live_counts[stage_idx] = 0
		if _live_nodes[stage_idx] != null:
			(_live_nodes[stage_idx] as Node2D).queue_redraw()


func _append_range(stage_idx: int, from_i: int, to_i: int) -> void:
	# Build geometry for newly completed strokes; blocks of FLUSH_STROKES go to the
	# retained frozen layer, the remainder stays in the small live layer.
	var arr: Array = stage_strokes[stage_idx]
	var i := from_i
	while i < to_i:
		var room := FLUSH_STROKES - _live_counts[stage_idx]
		var take := mini(room, to_i - i)
		if take > 0:
			var b := StrokeGeo.build_batch(arr, i, i + take, width_scale)
			if b.indices.size() > 0:
				StrokeGeo.merge_into(_live_bufs[stage_idx], b)
				_live_counts[stage_idx] += take
				triangles_total += b.indices.size() / 3
			i += take
		if _live_counts[stage_idx] >= FLUSH_STROKES:
			_flush_live(stage_idx)
	if _live_counts[stage_idx] > 0 and _live_nodes[stage_idx] != null:
		(_live_nodes[stage_idx] as Node2D).queue_redraw()


func seek(t: float) -> void:
	if stage_strokes.is_empty():
		return
	if not _layers_ready:
		_ensure_layers()
	var nt := clampf(t, 0.0, total_duration)
	if absf(nt - _last_t) < 0.0000005:
		return
	var targets := PackedInt32Array()
	targets.resize(PAINT_STAGES)
	for k in PAINT_STAGES:
		var arr: Array = stage_strokes[k]
		var u := (nt - stage_starts[k]) / maxf(stage_dur[k], 0.0001)
		var cnt := 0
		if u <= 0.0:
			cnt = 0
		elif u >= 1.0:
			cnt = arr.size()
		else:
			cnt = _count_t1_le(arr, u)
		targets[k] = cnt

	var rebuild := false
	for k in PAINT_STAGES:
		if targets[k] < completed[k]:
			rebuild = true
			break
	if rebuild:
		_clear_layers()
		for k in PAINT_STAGES:
			completed[k] = 0
	for k in PAINT_STAGES:
		if targets[k] > completed[k]:
			_append_range(k, completed[k], targets[k])
			completed[k] = targets[k]

	# active stroke (the only thing redrawn each frame)
	_active.clear()
	if nt < total_duration:
		for k in PAINT_STAGES:
			if nt >= stage_starts[k] and nt < stage_starts[k] + stage_dur[k]:
				var arr2: Array = stage_strokes[k]
				var u2 := (nt - stage_starts[k]) / maxf(stage_dur[k], 0.0001)
				var idx := _first_t1_gt(arr2, u2)
				if idx < arr2.size():
					var st: Dictionary = arr2[idx]
					var t0 := float(st["t0"])
					var t1 := float(st["t1"])
					if u2 >= t0 and u2 < t1:
						var head := clampf((u2 - t0) / maxf(t1 - t0, 0.000001), 0.0, 1.0)
						var ap: Dictionary = StrokeGeo.arc_point(st["pts"], head)
						_active.append({
							"stage": k,
							"index": idx,
							"head": head,
							"pos": ap["pos"],
							"tangent": ap["tangent"],
						})
				break

	# Construction sketch fades out once colour blocking starts (guides get cleaned up).
	var sketch_a := 1.0
	if stage_starts.size() > 2 and nt > stage_starts[2]:
		sketch_a = clampf(1.0 - (nt - stage_starts[2]) / 0.7, 0.0, 1.0)
	if not _frozen_nodes.is_empty() and _frozen_nodes[0] != null:
		var f0: Node2D = _frozen_nodes[0]
		f0.modulate = Color(1, 1, 1, sketch_a)
		f0.visible = sketch_a > 0.001
		var l0: Node2D = _live_nodes[0]
		l0.modulate = Color(1, 1, 1, sketch_a)
		l0.visible = sketch_a > 0.001

	_time = nt
	_last_t = nt
	if not _active.is_empty() or _had_active:
		_had_active = not _active.is_empty()
		if _overlay != null:
			_overlay.queue_redraw()
		if _cursor != null:
			_cursor.queue_redraw()


func draw_live(stage_idx: int, node: Node2D) -> void:
	var buf: StrokeGeo.GeomBuf = _live_bufs[stage_idx]
	if buf.indices.size() > 0:
		RenderingServer.canvas_item_add_triangle_array(node.get_canvas_item(), buf.indices, buf.points, buf.colors, buf.uvs)


func draw_active(node: Node2D) -> void:
	if _active.is_empty():
		return
	var rec: Dictionary = _active[0]
	var arr: Array = stage_strokes[int(rec["stage"])]
	var st: Dictionary = arr[int(rec["index"])]
	var buf := StrokeGeo.build_one(st, width_scale, float(rec["head"]))
	if buf.indices.size() > 0:
		RenderingServer.canvas_item_add_triangle_array(node.get_canvas_item(), buf.indices, buf.points, buf.colors, buf.uvs)


func draw_cursor(node: Node2D) -> void:
	if not show_cursor or _active.is_empty():
		return
	var rec: Dictionary = _active[0]
	var pos: Vector2 = rec["pos"]
	var tan: Vector2 = rec["tangent"]
	var c := accent_color
	node.draw_circle(pos, 15.0, Color(c.r, c.g, c.b, 0.14))
	node.draw_arc(pos, 12.5, 0.0, TAU, 28, Color(c.r, c.g, c.b, 0.95), 3.4, true)
	node.draw_circle(pos, 3.6, Color(c.r, c.g, c.b, 0.95))
	if tan.length_squared() > 0.0001:
		node.draw_line(pos, pos + tan * 20.0, Color(c.r, c.g, c.b, 0.75), 2.6, true)


func set_width_scale(ws: float) -> void:
	if absf(ws - width_scale) < 0.000001:
		return
	width_scale = ws
	if not _layers_ready:
		return
	_clear_layers()
	for k in PAINT_STAGES:
		completed[k] = 0
	_last_t = -1.0
	seek(_time)
	if _overlay != null:
		_overlay.queue_redraw()
	if _cursor != null:
		_cursor.queue_redraw()


func refresh_geometry() -> void:
	# Re-issue all completed strokes (used after show/hide or layout changes).
	if not _layers_ready or stage_strokes.is_empty():
		return
	_clear_layers()
	for k in PAINT_STAGES:
		completed[k] = 0
	_last_t = -1.0
	seek(_time)
	if _overlay != null:
		_overlay.queue_redraw()
	if _cursor != null:
		_cursor.queue_redraw()


func set_show_cursor(flag: bool) -> void:
	show_cursor = flag
	if _cursor != null:
		_cursor.queue_redraw()


func get_counts() -> PackedInt32Array:
	return completed.duplicate()


func get_total_completed() -> int:
	var s := 0
	for v in completed:
		s += v
	return s


func get_active_count() -> int:
	return _active.size()


func get_active_info() -> Dictionary:
	if _active.is_empty():
		return {}
	var rec: Dictionary = _active[0]
	var arr: Array = stage_strokes[int(rec["stage"])]
	var st: Dictionary = arr[int(rec["index"])]
	return {
		"stage": int(rec["stage"]),
		"index": int(rec["index"]),
		"head": float(rec["head"]),
		"pos": rec["pos"],
		"tangent": rec["tangent"],
		"stroke_width": float(st["width"]),
		"stroke_color": st["color"],
	}


func get_time() -> float:
	return _time
