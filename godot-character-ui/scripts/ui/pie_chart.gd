class_name PieChart
extends Control

# Ratio pie for the 加点方案 popup (recommended schemes). Slices are drawn from
# 12 o'clock clockwise; `progress` animates the sweep on open.

signal clicked

var slices: Array = []   # [{ratio: float, color: Color}]
var progress: float = 1.0
var selected: bool = false
var hovered: bool = false
var _target_progress: float = 1.0
var _pulse: float = 0.0


func setup(p_slices: Array, diameter: float) -> PieChart:
	slices = p_slices
	size = Vector2(diameter, diameter)
	custom_minimum_size = size
	pivot_offset = size * 0.5
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func() -> void:
		hovered = true
		queue_redraw())
	mouse_exited.connect(func() -> void:
		hovered = false
		queue_redraw())
	return self


func set_selected(v: bool) -> void:
	selected = v
	queue_redraw()


func animate_in(delay: float = 0.0) -> void:
	progress = 0.0
	_target_progress = 1.0
	queue_redraw()
	var tw := create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_method(_set_progress, 0.0, 1.0, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_progress(v: float) -> void:
	progress = v
	queue_redraw()


func pulse() -> void:
	_pulse = 1.0
	queue_redraw()


func _process(delta: float) -> void:
	if _pulse > 0.0:
		_pulse = maxf(0.0, _pulse - delta * 2.6)
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		clicked.emit()
		accept_event()


func click_for_test() -> void:
	clicked.emit()


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = minf(size.x, size.y) * 0.5
	# soft drop shadow
	draw_circle(c + Vector2(0, 2.5), r + 1.0, Color(0.04, 0.10, 0.22, 0.45))
	# hover / selected halo
	if selected:
		draw_arc(c, r + 2.5, 0, TAU, 48, Color(1.0, 0.88, 0.50, 0.95), 3.5, true)
		draw_arc(c, r + 6.0 + _pulse * 4.0, 0, TAU, 48, Color(1.0, 0.9, 0.6, 0.35 * _pulse), 4.0, true)
	elif hovered:
		draw_arc(c, r + 2.0, 0, TAU, 48, Color(0.75, 0.92, 1.0, 0.6), 2.5, true)
	# rim
	draw_circle(c, r, ThemeKit.PIE_RIM)
	draw_circle(c, r - 3.0, ThemeKit.PIE_RIM_LIGHT)
	draw_circle(c, r - 5.5, Color("e9f2ff"))
	var inner: float = r - 5.5
	# slices
	var total := 0.0
	for s in slices:
		total += float(s["ratio"])
	if total <= 0.0:
		total = 1.0
	var start: float = -PI * 0.5
	var remaining: float = clampf(progress, 0.0, 1.0) * TAU
	for s in slices:
		var ang: float = float(s["ratio"]) / total * TAU
		var a: float = minf(ang, remaining)
		if a > 0.0005:
			_fan(c, inner, start, a, s["color"])
			start += a
			remaining -= a
	# top-left light sheen
	draw_arc(c, inner - 6.0, PI * 1.08, PI * 1.55, 20, Color(1, 1, 1, 0.28), 5.0, true)
	# inner rim line
	draw_arc(c, inner - 1.0, 0, TAU, 44, Color(0.15, 0.26, 0.47, 0.5), 1.6, true)


func _fan(c: Vector2, r: float, start_ang: float, sweep: float, col: Color) -> void:
	var pts := PackedVector2Array()
	pts.append(c)
	var steps: int = maxi(3, int(ceil(sweep / 0.08)))
	for i in range(steps + 1):
		var a: float = start_ang + sweep * float(i) / float(steps)
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, col)
	# subtle darker outer edge for depth
	var edge_pts := PackedVector2Array()
	for i in range(steps + 1):
		var a2: float = start_ang + sweep * float(i) / float(steps)
		edge_pts.append(c + Vector2(cos(a2), sin(a2)) * (r - 1.0))
	if edge_pts.size() >= 2:
		draw_polyline(edge_pts, col.darkened(0.12), 2.0, true)
