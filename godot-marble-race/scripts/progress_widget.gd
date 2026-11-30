class_name RaceProgress
extends Control

# 底部进度条：检查点刻度 + 终点 + 四颗弹珠位置。
# 性能：全部由 ColorRect / TextureRect 组成，更新只改 position/size，不重绘 CanvasItem。

const INK := Color(0.05, 0.035, 0.09, 0.86)
const CREAM := Color(0.96, 0.90, 0.78)
const GOLD := Color(1.0, 0.78, 0.34)
const TEAL := Color(0.27, 0.84, 0.75)

var _bg: ColorRect
var _bar: ColorRect
var _fill: ColorRect
var _top: ColorRect
var _finish: ColorRect
var _ticks: Array[ColorRect] = []
var _dots: Array[TextureRect] = []
var _fraction := 0.0
var _cp_fracs: Array[float] = []
var _rows: Array[Dictionary] = []
var _built := false

func _ready() -> void:
	custom_minimum_size = Vector2(560, 26)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg = _rect(Color(0.04, 0.03, 0.07, 0.55))
	_bar = _rect(INK)
	_fill = _rect(CREAM)
	_top = _rect(GOLD)
	_finish = _rect(GOLD)
	for i in 3:
		var tick := _rect(TEAL)
		tick.custom_minimum_size = Vector2(2, 18)
		_ticks.append(tick)
	for i in 4:
		var dot := TextureRect.new()
		dot.texture = TexKit.radial()
		dot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		dot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(dot)
		_dots.append(dot)
	_built = true
	_relayout()

func _rect(color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r

func set_data(progress_fraction: float, cps: Array[float], marble_rows: Array[Dictionary]) -> void:
	_fraction = clampf(progress_fraction, 0.0, 1.0)
	_cp_fracs = cps
	_rows = marble_rows
	if _built:
		_relayout()

func _relayout() -> void:
	var w := maxf(size.x, 1.0)
	var h := maxf(size.y, 1.0)
	_bg.position = Vector2.ZERO
	_bg.size = Vector2(w, h)
	var bar_x := 6.0
	var bar_y := h * 0.5 - 4.0
	var bar_w := maxf(w - 12.0, 1.0)
	_bar.position = Vector2(bar_x, bar_y)
	_bar.size = Vector2(bar_w, 8.0)
	var fill_w := bar_w * clampf(_fraction, 0.0, 1.0)
	_fill.position = Vector2(bar_x, bar_y)
	_fill.size = Vector2(maxf(fill_w, 0.0), 8.0)
	_top.position = Vector2(bar_x, bar_y)
	_top.size = Vector2(maxf(fill_w, 0.0), 2.0)
	for i in _ticks.size():
		var frac := 1.0
		if i < _cp_fracs.size():
			frac = clampf(_cp_fracs[i], 0.0, 1.0)
		_ticks[i].position = Vector2(bar_x + bar_w * frac - 1.0, h * 0.5 - 9.0)
		_ticks[i].size = Vector2(2.0, 18.0)
	_finish.position = Vector2(bar_x + bar_w - 3.0, h * 0.5 - 10.0)
	_finish.size = Vector2(3.0, 20.0)
	for i in _dots.size():
		var dot := _dots[i]
		if i >= _rows.size():
			dot.visible = false
			continue
		var row: Dictionary = _rows[i]
		var player := bool(row.get("player", false))
		var dot_size := 10.0 if player else 7.5
		dot.visible = true
		dot.size = Vector2(dot_size, dot_size)
		dot.modulate = row.get("color", CREAM)
		var x := bar_x + bar_w * clampf(float(row.get("fraction", 0.0)), 0.0, 1.0)
		dot.position = Vector2(x - dot_size * 0.5, h * 0.5 - dot_size * 0.5)
		dot.z_index = 2 if player else 1
