extends Node2D

# Paint Process Lab — main controller (T-20261215-006).
# Dual-scheme stroke-by-stroke painting of an original artwork (《云海星鲸》):
# timeline, transport, stage jumps, parameters, themes, view modes, A/B compare.
# The UI talks to this controller through the set_* / toggle_* methods below;
# smoke and perf tools drive it deterministically via tick(dt) / snapshot_state().

const SPEEDS: Array[float] = [0.5, 1.0, 2.0, 4.0]
const VIEW_MODES: Array[String] = ["split", "A", "B"]
const STAGE_STARTS: Array[float] = [0.0, 5.0, 15.0, 24.0, 33.0, 49.0]
const TOTAL_DUR := 52.0
const LIMIT_STROKE_SPEED_MIN := 0.5
const LIMIT_STROKE_SPEED_MAX := 2.0
const LIMIT_WIDTH_MIN := 0.5
const LIMIT_WIDTH_MAX := 2.0
const LIMIT_DENSITY_MIN := 0.5
const LIMIT_DENSITY_MAX := 1.5
const SPEED_MIN := 0.25
const SPEED_MAX := 8.0

const C_BG := Color(0.945, 0.933, 0.902)
const C_BAR := Color(0.910, 0.893, 0.855)
const C_LINE := Color(0.80, 0.78, 0.72)

const THEMES: Array[Dictionary] = [
	{
		"name": "暖白纸",
		"paper": Color(0.978, 0.973, 0.957),
		"ink": Color(0.15, 0.14, 0.21),
		"dark": false,
		"border": Color(0.0, 0.0, 0.0, 0.12),
	},
	{
		"name": "雾青纸",
		"paper": Color(0.902, 0.941, 0.936),
		"ink": Color(0.11, 0.19, 0.23),
		"dark": false,
		"border": Color(0.0, 0.08, 0.10, 0.16),
	},
	{
		"name": "夜航纸",
		"paper": Color(0.086, 0.100, 0.133),
		"ink": Color(0.88, 0.91, 0.96),
		"dark": true,
		"border": Color(1.0, 1.0, 1.0, 0.14),
	},
]

const SPLIT_RECT_A := Rect2(86, 110, 468, 468)
const SPLIT_RECT_B := Rect2(726, 110, 468, 468)
const SINGLE_RECT := Rect2(406, 110, 468, 468)

var time: float = 0.0
var playing: bool = true
var finished: bool = false
var auto_demo: bool = true
var speed_mult: float = 1.0
var stroke_speed: float = 1.0
var width_scale: float = 1.0
var density: float = 1.0
var theme_index: int = 0
var show_cursor: bool = true
var view_mode: String = "split"

var plan_a: Dictionary = {}
var plan_b: Dictionary = {}
var canvas_a: PaintCanvas
var canvas_b: PaintCanvas
var ui: PaintUI

var _fps_acc: float = 0.0
var _fps_frames: int = 0
var _fps_value: float = 0.0
var _dc_value: int = 0
var _pending: Dictionary = {}
var _refresh_a: bool = false
var _refresh_b: bool = false
var _refresh_delay: int = 0


func _ready() -> void:
	_parse_user_args()
	_build_scene()
	_apply_initial_pending()
	_rebuild_plans()
	_apply_view_mode()
	_apply_time_all()
	_refresh_ui()


func _parse_user_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--speed="):
			_pending["speed"] = float(a.substr(8))
		elif a.begins_with("--view="):
			_pending["view"] = a.substr(7)
		elif a.begins_with("--time="):
			_pending["time"] = float(a.substr(7))
		elif a.begins_with("--theme="):
			_pending["theme"] = int(a.substr(8))
		elif a.begins_with("--density="):
			_pending["density"] = float(a.substr(10))
		elif a.begins_with("--width="):
			_pending["width"] = float(a.substr(8))
		elif a == "--no-autoplay":
			_pending["no_autoplay"] = true


func _build_scene() -> void:
	canvas_a = PaintCanvas.new()
	canvas_a.name = "CanvasA"
	add_child(canvas_a)
	canvas_b = PaintCanvas.new()
	canvas_b.name = "CanvasB"
	add_child(canvas_b)
	ui = PaintUI.new()
	ui.name = "UI"
	add_child(ui)
	ui.setup(self)


func _apply_initial_pending() -> void:
	if _pending.has("speed"):
		speed_mult = clampf(float(_pending["speed"]), SPEED_MIN, SPEED_MAX)
	if _pending.has("view") and VIEW_MODES.has(str(_pending["view"])):
		view_mode = str(_pending["view"])
	if _pending.has("theme"):
		theme_index = clampi(int(_pending["theme"]), 0, THEMES.size() - 1)
	if _pending.has("density"):
		density = clampf(float(_pending["density"]), LIMIT_DENSITY_MIN, LIMIT_DENSITY_MAX)
	if _pending.has("width"):
		width_scale = clampf(float(_pending["width"]), LIMIT_WIDTH_MIN, LIMIT_WIDTH_MAX)
	if _pending.has("time"):
		time = clampf(float(_pending["time"]), 0.0, TOTAL_DUR)
		playing = time < TOTAL_DUR
		finished = time >= TOTAL_DUR
	if _pending.has("no_autoplay"):
		auto_demo = false
		playing = false


func _rebuild_plans() -> void:
	var theme: Dictionary = THEMES[theme_index]
	plan_a = PaintPlan.build("A", density, theme["ink"], bool(theme["dark"]))
	plan_b = PaintPlan.build("B", density, theme["ink"], bool(theme["dark"]))
	canvas_a.width_scale = width_scale
	canvas_b.width_scale = width_scale
	canvas_a.set_plan(plan_a)
	canvas_b.set_plan(plan_b)
	canvas_a.show_cursor = show_cursor
	canvas_b.show_cursor = show_cursor
	canvas_a.seek(time)
	canvas_b.seek(time)


func _apply_view_mode() -> void:
	var a_was := canvas_a.visible
	var b_was := canvas_b.visible
	match view_mode:
		"A":
			canvas_a.visible = true
			canvas_b.visible = false
			canvas_a.set_rect(SINGLE_RECT)
		"B":
			canvas_a.visible = false
			canvas_b.visible = true
			canvas_b.set_rect(SINGLE_RECT)
		_:
			canvas_a.visible = true
			canvas_b.visible = true
			canvas_a.set_rect(SPLIT_RECT_A)
			canvas_b.set_rect(SPLIT_RECT_B)
	# Re-showing a hidden CanvasItem drops its retained RS commands in GL Compat;
	# re-issue them one frame later once visibility has propagated.
	if canvas_a.visible and not a_was:
		_refresh_a = true
	if canvas_b.visible and not b_was:
		_refresh_b = true
	if _refresh_a or _refresh_b:
		_refresh_delay = 2
	if ui != null:
		ui.set_view(view_mode)
	queue_redraw()


func _apply_time_all() -> void:
	canvas_a.seek(time)
	canvas_b.seek(time)


func _refresh_ui() -> void:
	if ui != null:
		ui.update_state(snapshot_state())


func _process(delta: float) -> void:
	if _refresh_delay > 0:
		_refresh_delay -= 1
		if _refresh_delay == 0:
			if _refresh_a:
				_refresh_a = false
				canvas_a.refresh_geometry()
			if _refresh_b:
				_refresh_b = false
				canvas_b.refresh_geometry()
	if playing:
		tick(delta)
	_fps_acc += delta
	_fps_frames += 1
	if _fps_acc >= 0.25:
		_fps_value = float(_fps_frames) / maxf(_fps_acc, 0.0001)
		_dc_value = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		_fps_acc = 0.0
		_fps_frames = 0
		if ui != null:
			ui.set_perf(_fps_value, _dc_value)


func tick(dt: float) -> void:
	if not playing or finished:
		return
	time = minf(TOTAL_DUR, time + dt * speed_mult * stroke_speed)
	if time >= TOTAL_DUR - 0.00001:
		time = TOTAL_DUR
		playing = false
		finished = true
	_apply_time_all()
	_refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = (event as InputEventKey).keycode
		match k:
			KEY_SPACE:
				toggle_play()
			KEY_R:
				restart()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				jump_to_stage(k - KEY_1)
			KEY_6, KEY_0, KEY_END:
				jump_to_stage(5)
			KEY_V:
				var idx := VIEW_MODES.find(view_mode)
				set_view_mode(VIEW_MODES[(idx + 1) % VIEW_MODES.size()])
			KEY_A:
				set_view_mode("A")
			KEY_B:
				set_view_mode("B")
			KEY_C:
				toggle_cursor()
			KEY_LEFT:
				set_time(time - 1.5)
			KEY_RIGHT:
				set_time(time + 1.5)
			KEY_HOME:
				set_time(0.0)


# ---------------------------------------------------------------------------
# Public API (UI + smoke + tools)
# ---------------------------------------------------------------------------

func play() -> void:
	if finished or time >= TOTAL_DUR - 0.0001:
		restart()
		return
	playing = true
	_refresh_ui()


func pause() -> void:
	playing = false
	_refresh_ui()


func toggle_play() -> void:
	if playing:
		pause()
	else:
		play()


func restart() -> void:
	time = 0.0
	finished = false
	playing = true
	_apply_time_all()
	_refresh_ui()


func set_time(t: float) -> void:
	time = clampf(t, 0.0, TOTAL_DUR)
	finished = time >= TOTAL_DUR - 0.0001
	if finished:
		playing = false
	_apply_time_all()
	_refresh_ui()


func seek_progress(p: float) -> void:
	set_time(clampf(p, 0.0, 1.0) * TOTAL_DUR)


func jump_to_stage(idx: int) -> void:
	var i := clampi(idx, 0, 5)
	set_time(STAGE_STARTS[i])


func set_speed_mult(v: float) -> void:
	speed_mult = clampf(v, SPEED_MIN, SPEED_MAX)
	_refresh_ui()


func set_stroke_speed(v: float) -> void:
	stroke_speed = clampf(v, LIMIT_STROKE_SPEED_MIN, LIMIT_STROKE_SPEED_MAX)
	_refresh_ui()


func set_width_scale(v: float) -> void:
	var ws := clampf(v, LIMIT_WIDTH_MIN, LIMIT_WIDTH_MAX)
	if absf(ws - width_scale) < 0.00001:
		return
	width_scale = ws
	canvas_a.set_width_scale(ws)
	canvas_b.set_width_scale(ws)
	_refresh_ui()


func set_density(v: float) -> void:
	var d := clampf(v, LIMIT_DENSITY_MIN, LIMIT_DENSITY_MAX)
	if absf(d - density) < 0.00001:
		return
	density = d
	_rebuild_plans()
	_refresh_ui()


func set_theme(i: int) -> void:
	var ti := clampi(i, 0, THEMES.size() - 1)
	if ti == theme_index:
		return
	theme_index = ti
	_rebuild_plans()
	queue_redraw()
	_refresh_ui()


func set_show_cursor(flag: bool) -> void:
	show_cursor = flag
	canvas_a.set_show_cursor(flag)
	canvas_b.set_show_cursor(flag)
	_refresh_ui()


func toggle_cursor() -> void:
	set_show_cursor(not show_cursor)


func set_view_mode(m: String) -> void:
	if not VIEW_MODES.has(m) or m == view_mode:
		return
	view_mode = m
	_apply_view_mode()
	_refresh_ui()


func get_stage_index() -> int:
	return PaintPlan.stage_index_at(time)


func get_progress() -> float:
	return clampf(time / TOTAL_DUR, 0.0, 1.0)


func is_finished() -> bool:
	return finished


func get_paint_canvas(scheme: String) -> PaintCanvas:
	return canvas_a if scheme == "A" else canvas_b


func snapshot_state() -> Dictionary:
	var ca: PackedInt32Array = canvas_a.get_counts()
	var cb: PackedInt32Array = canvas_b.get_counts()
	return {
		"time": time,
		"progress": get_progress(),
		"stage_index": get_stage_index(),
		"playing": playing,
		"finished": finished,
		"auto_demo": auto_demo,
		"speed_mult": speed_mult,
		"stroke_speed": stroke_speed,
		"width_scale": width_scale,
		"density": density,
		"theme_index": theme_index,
		"show_cursor": show_cursor,
		"view_mode": view_mode,
		"counts_a": ca,
		"counts_b": cb,
		"count_a": canvas_a.get_total_completed(),
		"count_b": canvas_b.get_total_completed(),
		"total_a": int(plan_a.get("total_strokes", 0)),
		"total_b": int(plan_b.get("total_strokes", 0)),
		"active_a": canvas_a.get_active_count(),
		"active_b": canvas_b.get_active_count(),
		"visible_a": canvas_a.visible,
		"visible_b": canvas_b.visible,
		"triangles_a": canvas_a.triangles_total,
		"triangles_b": canvas_b.triangles_total,
		"fps": _fps_value,
		"dc": _dc_value,
	}


# ---------------------------------------------------------------------------
# Backdrop (drawn behind both canvases and the UI CanvasLayer)
# ---------------------------------------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), C_BG)
	var theme: Dictionary = THEMES[theme_index]
	var paper: Color = theme["paper"]
	var border: Color = theme["border"]
	var rects: Array = []
	if view_mode == "split":
		rects.append([canvas_a, SPLIT_RECT_A])
		rects.append([canvas_b, SPLIT_RECT_B])
	elif view_mode == "A":
		rects.append([canvas_a, SINGLE_RECT])
	else:
		rects.append([canvas_b, SINGLE_RECT])
	for item in rects:
		var r: Rect2 = item[1]
		var card := Rect2(r.position - Vector2(8, 8), r.size + Vector2(16, 16))
		draw_rect(card, paper)
		draw_rect(card, border, false, 1.0)
	if view_mode == "split":
		draw_line(Vector2(640, 56), Vector2(640, 584), C_LINE, 1.0)
	# bottom transport bar
	draw_rect(Rect2(0, 588, 1280, 132), C_BAR)
	draw_line(Vector2(0, 588), Vector2(1280, 588), C_LINE, 1.0)
	# top bar hairline
	draw_line(Vector2(0, 52), Vector2(1280, 52), C_LINE, 1.0)
