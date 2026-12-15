class_name PaintUI
extends CanvasLayer

# Chinese UI for Paint Process Lab (original layout, built in code; SystemFont fallback,
# no font files shipped). Top bar: title / stage / perf. Pane headers: scheme name,
# blurb, per-scheme stroke count and progress line. Bottom bar: transport, speed,
# scrubber, stage chips, view / cursor / paper-theme buttons, 3 parameter sliders.

const COL_TEXT := Color(0.135, 0.13, 0.18)
const COL_DIM := Color(0.42, 0.39, 0.35)
const COL_ACCENT_A := Color(0.16, 0.53, 0.76)
const COL_ACCENT_B := Color(0.20, 0.60, 0.40)
const COL_ACCENT_STAGE := Color(0.78, 0.36, 0.24)
const COL_BTN := Color(0.968, 0.958, 0.933, 0.92)
const COL_BTN_EDGE := Color(0.72, 0.68, 0.61)
const COL_BTN_HOVER := Color(1.0, 0.995, 0.98)
const COL_DARK_BTN := Color(0.22, 0.21, 0.26, 0.92)


class Bar extends Control:
	var fill: float = 0.0
	var col: Color = Color(0.16, 0.53, 0.76)
	var track: Color = Color(0.0, 0.0, 0.0, 0.10)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_fill(v: float) -> void:
		fill = clampf(v, 0.0, 1.0)
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(0, 0, size.x, size.y), track)
		draw_rect(Rect2(0, 0, size.x * fill, size.y), col)


class Scrubber extends Control:
	var progress: float = 0.0
	var segments: Array = []
	var accent: Color = Color(0.16, 0.53, 0.76)
	var dragging: bool = false
	var on_scrub: Callable

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func set_progress(p: float) -> void:
		progress = clampf(p, 0.0, 1.0)
		queue_redraw()

	func _emit(x: float) -> void:
		var p := clampf(x / maxf(size.x, 1.0), 0.0, 1.0)
		if on_scrub.is_valid():
			on_scrub.call(p)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mb := event as InputEventMouseButton
			if mb.pressed:
				dragging = true
				_emit(mb.position.x)
				accept_event()
			elif dragging:
				dragging = false
				_emit(mb.position.x)
				accept_event()
		elif event is InputEventMouseMotion and dragging:
			_emit((event as InputEventMouseMotion).position.x)
			accept_event()

	func _draw() -> void:
		var w := size.x
		var cy := size.y * 0.5
		draw_rect(Rect2(0, cy - 3.0, w, 6.0), Color(0.78, 0.75, 0.68))
		draw_rect(Rect2(0, cy - 3.0, w * progress, 6.0), accent)
		for s in segments:
			var x: float = w * float(s)
			draw_line(Vector2(x, cy - 8.0), Vector2(x, cy + 8.0), Color(0.48, 0.45, 0.40), 1.5)
		var kx := w * progress
		draw_circle(Vector2(kx, cy), 8.0, Color(1, 1, 1))
		draw_arc(Vector2(kx, cy), 8.0, 0.0, TAU, 20, accent, 2.6, true)
		draw_circle(Vector2(kx, cy), 3.0, accent)


var main = null
var root: Control
var font: SystemFont
var font_bold: SystemFont

var stage_big: Label
var stage_sub: Label
var perf_label: Label
var state_label: Label

var header_a: Control
var header_b: Control
var name_a: Label
var name_b: Label
var count_a_label: Label
var count_b_label: Label
var bar_a: Bar
var bar_b: Bar

var play_btn: Button
var replay_btn: Button
var speed_btns: Dictionary = {}
var stage_btns: Array = []
var view_btns: Dictionary = {}
var cursor_btn: Button
var theme_btns: Array = []
var auto_label: Label
var time_label: Label
var scrubber: Scrubber

var slider_speed: HSlider
var slider_width: HSlider
var slider_density: HSlider
var val_speed: Label
var val_width: Label
var val_density: Label

var _btn_styles: Dictionary = {}


func setup(main_node) -> void:
	main = main_node
	layer = 10
	font = SystemFont.new()
	font.font_names = PackedStringArray([
		"PingFang SC", "Hiragino Sans GB", "Heiti SC", "Microsoft YaHei",
		"Noto Sans CJK SC", "Arial Unicode MS", "sans-serif",
	])
	font.allow_system_fallback = true
	font_bold = SystemFont.new()
	font_bold.font_names = font.font_names
	font_bold.allow_system_fallback = true
	font_bold.font_weight = 700

	root = Control.new()
	root.position = Vector2.ZERO
	root.size = Vector2(1280, 720)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_top()
	_build_headers()
	_build_bottom()


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _sb(bg: Color, edge: Color, bw: int = 1, radius: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 6
	s.content_margin_right = 6
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	return s


func _mk_label(text: String, fsize: int, color: Color, pos: Vector2, sz: Vector2, parent: Control, align: int = HORIZONTAL_ALIGNMENT_LEFT, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font_bold if bold else font)
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", color)
	l.position = pos
	l.size = sz
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _mk_button(text: String, pos: Vector2, sz: Vector2, cb: Callable, fsize: int = 12, parent: Control = null) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.position = pos
	b.size = sz
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", fsize)
	b.pressed.connect(cb)
	(parent if parent != null else root).add_child(b)
	var st := {
		"normal": _sb(COL_BTN, COL_BTN_EDGE, 1, 6),
		"hover": _sb(COL_BTN_HOVER, COL_BTN_EDGE, 1, 6),
		"pressed": _sb(Color(0.90, 0.87, 0.80), COL_BTN_EDGE, 1, 6),
		"active": _sb(Color(0.20, 0.42, 0.62), Color(0.13, 0.30, 0.46), 1, 6),
		"active_hover": _sb(Color(0.24, 0.47, 0.68), Color(0.13, 0.30, 0.46), 1, 6),
	}
	_btn_styles[b] = st
	_apply_btn(b, false)
	return b


func _apply_btn(b: Button, active: bool) -> void:
	var st: Dictionary = _btn_styles[b]
	if active:
		b.add_theme_stylebox_override("normal", st["active"])
		b.add_theme_stylebox_override("hover", st["active_hover"])
		b.add_theme_stylebox_override("pressed", st["active_hover"])
		b.add_theme_color_override("font_color", Color(1, 1, 1))
		b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
		b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	else:
		b.add_theme_stylebox_override("normal", st["normal"])
		b.add_theme_stylebox_override("hover", st["hover"])
		b.add_theme_stylebox_override("pressed", st["pressed"])
		b.add_theme_color_override("font_color", COL_TEXT)
		b.add_theme_color_override("font_hover_color", Color(0.08, 0.08, 0.12))
		b.add_theme_color_override("font_pressed_color", Color(0.08, 0.08, 0.12))


func _mk_slider(pos: Vector2, sz: Vector2, minv: float, maxv: float, step: float, cb: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = minv
	s.max_value = maxv
	s.step = step
	s.position = pos
	s.size = sz
	s.focus_mode = Control.FOCUS_NONE
	s.add_theme_stylebox_override("slider", _sb(Color(0.78, 0.75, 0.68), Color(0, 0, 0, 0), 0, 3))
	s.add_theme_stylebox_override("grabber_area", _sb(Color(0.24, 0.55, 0.74), Color(0, 0, 0, 0), 0, 3))
	s.add_theme_stylebox_override("grabber_area_highlight", _sb(Color(0.30, 0.62, 0.82), Color(0, 0, 0, 0), 0, 3))
	s.value_changed.connect(cb)
	root.add_child(s)
	return s


func _fmt_int(n: int) -> String:
	var s := str(n)
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out


# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------

func _build_top() -> void:
	_mk_label("直出绘画过程 · 双方案同题对照", 20, COL_TEXT, Vector2(16, 3), Vector2(520, 28), root, HORIZONTAL_ALIGNMENT_LEFT, true)
	_mk_label("原创程序化笔触《云海星鲸》 · Godot 4.6 GL Compatibility · 1280×720", 11, COL_DIM, Vector2(18, 30), Vector2(560, 18), root)
	stage_big = _mk_label("01 构图草稿", 21, COL_TEXT, Vector2(440, 1), Vector2(400, 30), root, HORIZONTAL_ALIGNMENT_CENTER, true)
	stage_sub = _mk_label("阶段 1 / 5 · 进度 0%", 11, COL_DIM, Vector2(440, 30), Vector2(400, 18), root, HORIZONTAL_ALIGNMENT_CENTER)
	perf_label = _mk_label("FPS 60 · DC 0", 11, COL_DIM, Vector2(1010, 4), Vector2(254, 18), root, HORIZONTAL_ALIGNMENT_RIGHT)
	state_label = _mk_label("自动演示 · 1.0×", 12, COL_TEXT, Vector2(1010, 27), Vector2(254, 20), root, HORIZONTAL_ALIGNMENT_RIGHT, true)


func _build_pane_header(left: bool) -> Control:
	var h := Control.new()
	h.position = Vector2(0 if left else 640, 52)
	h.size = Vector2(640, 42)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(h)
	var accent := ColorRect.new()
	accent.color = COL_ACCENT_A if left else COL_ACCENT_B
	accent.position = Vector2(16, 10)
	accent.size = Vector2(4, 30)
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(accent)
	_mk_label("方案 A · 写意细线" if left else "方案 B · 结构色块", 17, COL_TEXT, Vector2(28, 2), Vector2(360, 24), h, HORIZONTAL_ALIGNMENT_LEFT, true)
	_mk_label("自由笔触 · 厚涂 · 早密高笔数" if left else "几何构造 · 赛璐璐 · 后期爆发", 11, COL_DIM, Vector2(29, 27), Vector2(360, 18), h)
	var cnt := _mk_label("0 笔", 17, COL_TEXT, Vector2(400, 2), Vector2(224, 24), h, HORIZONTAL_ALIGNMENT_RIGHT, true)
	var bar := Bar.new()
	bar.position = Vector2(16, 44)
	bar.size = Vector2(608, 4)
	bar.col = COL_ACCENT_A if left else COL_ACCENT_B
	h.add_child(bar)
	if left:
		name_a = cnt
		bar_a = bar
	else:
		name_b = cnt
		bar_b = bar
	return h


func _build_headers() -> void:
	header_a = _build_pane_header(true)
	header_b = _build_pane_header(false)


func _build_bottom() -> void:
	# Row 1 — transport
	play_btn = _mk_button("暂停", Vector2(16, 596), Vector2(94, 34), _on_play, 13)
	replay_btn = _mk_button("重播", Vector2(116, 596), Vector2(74, 34), _on_replay, 13)
	_mk_label("速度", 11, COL_DIM, Vector2(200, 602), Vector2(36, 22), root, HORIZONTAL_ALIGNMENT_RIGHT)
	var speeds := [0.5, 1.0, 2.0, 4.0]
	var x := 240.0
	for v in speeds:
		var label := ("0.5×" if float(v) < 1.0 else "%d×" % int(v))
		var b := _mk_button(label, Vector2(x, 596), Vector2(48, 34), _on_speed.bind(float(v)), 12)
		speed_btns[float(v)] = b
		x += 52.0
	scrubber = Scrubber.new()
	scrubber.position = Vector2(458, 597)
	scrubber.size = Vector2(622, 34)
	scrubber.segments = [0.096, 0.288, 0.462, 0.635, 0.942]
	scrubber.accent = COL_ACCENT_A
	scrubber.on_scrub = _on_scrub
	root.add_child(scrubber)
	time_label = _mk_label("00:00 / 00:52", 13, COL_TEXT, Vector2(1090, 602), Vector2(174, 22), root, HORIZONTAL_ALIGNMENT_RIGHT, true)

	# Row 2 — stage chips / view / cursor / paper theme / auto state
	var stage_texts := ["01 构图草稿", "02 正式线稿", "03 铺设底色", "04 明暗塑造", "05 深入刻画", "终稿对照"]
	var sx := 16.0
	var widths := [96.0, 96.0, 96.0, 96.0, 96.0, 72.0]
	for i in 6:
		var b := _mk_button(stage_texts[i], Vector2(sx, 638), Vector2(widths[i], 32), _on_stage.bind(i), 12)
		stage_btns.append(b)
		sx += widths[i] + 4.0
	var vb := _mk_button("并排对比", Vector2(606, 638), Vector2(74, 32), _on_view.bind("split"), 12)
	view_btns["split"] = vb
	var va := _mk_button("方案 A", Vector2(684, 638), Vector2(62, 32), _on_view.bind("A"), 12)
	view_btns["A"] = va
	var vbb := _mk_button("方案 B", Vector2(750, 638), Vector2(62, 32), _on_view.bind("B"), 12)
	view_btns["B"] = vbb
	cursor_btn = _mk_button("笔刷指示：开", Vector2(820, 638), Vector2(108, 32), _on_cursor, 12)
	_mk_label("纸色", 11, COL_DIM, Vector2(938, 643), Vector2(34, 22), root, HORIZONTAL_ALIGNMENT_RIGHT)
	var tx := 976.0
	for i in 3:
		var tb := _mk_button(["暖白", "雾青", "夜航"][i], Vector2(tx, 638), Vector2(50, 32), _on_theme.bind(i), 12)
		theme_btns.append(tb)
		tx += 54.0
	auto_label = _mk_label("● 自动演示中", 12, COL_TEXT, Vector2(1136, 638), Vector2(128, 32), root, HORIZONTAL_ALIGNMENT_RIGHT, true)

	# Row 3 — parameter sliders + hints
	_mk_label("笔触速度", 12, COL_TEXT, Vector2(16, 682), Vector2(62, 22), root)
	slider_speed = _mk_slider(Vector2(80, 682), Vector2(140, 24), 0.5, 2.0, 0.05, _on_speed_slider)
	val_speed = _mk_label("×1.00", 11, COL_DIM, Vector2(224, 682), Vector2(52, 22), root)

	_mk_label("笔触粗细", 12, COL_TEXT, Vector2(292, 682), Vector2(62, 22), root)
	slider_width = _mk_slider(Vector2(356, 682), Vector2(140, 24), 0.5, 2.0, 0.05, _on_width_slider)
	val_width = _mk_label("×1.00", 11, COL_DIM, Vector2(500, 682), Vector2(52, 22), root)

	_mk_label("笔触数量", 12, COL_TEXT, Vector2(568, 682), Vector2(62, 22), root)
	slider_density = _mk_slider(Vector2(632, 682), Vector2(140, 24), 0.5, 1.5, 0.05, _on_density_slider)
	val_density = _mk_label("×1.00", 11, COL_DIM, Vector2(776, 682), Vector2(52, 22), root)

	_mk_label("空格 播放/暂停 · R 重播 · 1–5 阶段 · V 视图 · C 光标", 11, COL_DIM, Vector2(840, 682), Vector2(424, 22), root, HORIZONTAL_ALIGNMENT_RIGHT)


# ---------------------------------------------------------------------------
# Callbacks
# ---------------------------------------------------------------------------

func _on_play() -> void:
	main.toggle_play()


func _on_replay() -> void:
	main.restart()


func _on_speed(v: float) -> void:
	main.set_speed_mult(v)


func _on_scrub(p: float) -> void:
	main.seek_progress(p)


func _on_stage(i: int) -> void:
	main.jump_to_stage(i)


func _on_view(m: String) -> void:
	main.set_view_mode(m)


func _on_cursor() -> void:
	main.toggle_cursor()


func _on_theme(i: int) -> void:
	main.set_theme(i)


func _on_speed_slider(v: float) -> void:
	if main != null:
		main.set_stroke_speed(v)


func _on_width_slider(v: float) -> void:
	if main != null:
		main.set_width_scale(v)


func _on_density_slider(v: float) -> void:
	if main != null:
		main.set_density(v)


# ---------------------------------------------------------------------------
# State sync
# ---------------------------------------------------------------------------

func set_view(view: String) -> void:
	if header_a == null:
		return
	if view == "split":
		header_a.visible = true
		header_b.visible = true
		header_a.position.x = 0.0
		header_b.position.x = 640.0
	elif view == "A":
		header_a.visible = true
		header_b.visible = false
		header_a.position.x = 0.0
	else:
		header_a.visible = false
		header_b.visible = true
		header_b.position.x = 0.0
	if scrubber != null:
		scrubber.accent = COL_ACCENT_A if view != "B" else COL_ACCENT_B
		scrubber.queue_redraw()


func set_perf(fps: float, dc: int) -> void:
	if perf_label != null:
		perf_label.text = "FPS %d · DC %d" % [int(round(fps)), dc]


var _cache: Dictionary = {}


func _set_text(l, key: String, txt: String) -> void:
	if str(_cache.get(key, "__unset__")) != txt:
		_cache[key] = txt
		l.text = txt


func _set_btn(b: Button, key: String, active: bool) -> void:
	if not _cache.has(key) or bool(_cache[key]) != active:
		_cache[key] = active
		_apply_btn(b, active)


func _set_slider(s: HSlider, key: String, v: float) -> void:
	if absf(float(_cache.get(key, -999.0)) - v) > 0.0004:
		_cache[key] = v
		s.set_value_no_signal(v)


func update_state(st: Dictionary) -> void:
	if stage_big == null:
		return
	var idx: int = int(st["stage_index"])
	var prog: float = float(st["progress"])
	if idx < 5:
		_set_text(stage_big, "stage_big", "%s %s" % [PaintPlan.STAGE_CODES[idx], PaintPlan.STAGE_NAMES[idx]])
		_set_text(stage_sub, "stage_sub", "阶段 %d / 5 · 进度 %d%%" % [idx + 1, int(round(prog * 100.0))])
	else:
		_set_text(stage_big, "stage_big", "终稿对照")
		_set_text(stage_sub, "stage_sub", "终稿对照 · 定格 · 进度 100%")

	var t: float = float(st["time"])
	var secs := int(floor(t))
	_set_text(time_label, "time", "%02d:%02d / 00:%02d" % [secs / 60, secs % 60, int(PaintPlan.TOTAL_DUR)])

	var playing: bool = bool(st["playing"])
	var finished: bool = bool(st["finished"])
	_set_text(play_btn, "play_txt", "暂停" if playing else "播放")
	_set_btn(play_btn, "play_on", playing)

	var sm: float = float(st["speed_mult"])
	for k in speed_btns:
		_set_btn(speed_btns[k], "sp_%s" % str(k), absf(float(k) - sm) < 0.011)

	for i in stage_btns.size():
		_set_btn(stage_btns[i], "st_%d" % i, i == idx)
	for m in view_btns:
		_set_btn(view_btns[m], "view_" + str(m), str(st["view_mode"]) == str(m))
	var cur: bool = bool(st["show_cursor"])
	_set_text(cursor_btn, "cur_txt", "笔刷指示：%s" % ("开" if cur else "关"))
	_set_btn(cursor_btn, "cur_on", cur)
	for i in theme_btns.size():
		_set_btn(theme_btns[i], "th_%d" % i, int(st["theme_index"]) == i)

	var ss: float = float(st["stroke_speed"])
	var ws: float = float(st["width_scale"])
	var de: float = float(st["density"])
	_set_slider(slider_speed, "sl_speed", ss)
	_set_slider(slider_width, "sl_width", ws)
	_set_slider(slider_density, "sl_density", de)
	_set_text(val_speed, "val_speed", "×%.2f" % ss)
	_set_text(val_width, "val_width", "×%.2f" % ws)
	_set_text(val_density, "val_density", "×%.2f" % de)

	var ca: int = int(st["count_a"])
	var cb: int = int(st["count_b"])
	_set_text(name_a, "count_a", "%s 笔" % _fmt_int(ca))
	_set_text(name_b, "count_b", "%s 笔" % _fmt_int(cb))
	var fa := float(ca) / maxf(1.0, float(st["total_a"]))
	var fb := float(cb) / maxf(1.0, float(st["total_b"]))
	if absf(float(_cache.get("bar_a", -1.0)) - fa) > 0.0004:
		_cache["bar_a"] = fa
		bar_a.set_fill(fa)
	if absf(float(_cache.get("bar_b", -1.0)) - fb) > 0.0004:
		_cache["bar_b"] = fb
		bar_b.set_fill(fb)

	if not scrubber.dragging and absf(float(_cache.get("scrub", -1.0)) - prog) > 0.0004:
		_cache["scrub"] = prog
		scrubber.set_progress(prog)

	if finished:
		_set_text(auto_label, "auto", "■ 已定格")
	elif playing:
		_set_text(auto_label, "auto", "● 自动演示中")
	else:
		_set_text(auto_label, "auto", "❚❚ 已暂停")
	_set_text(state_label, "state", "%s · %.1f×" % ["自动演示" if bool(st["auto_demo"]) else "手动模式", sm])
