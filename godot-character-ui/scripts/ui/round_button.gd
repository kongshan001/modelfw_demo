class_name RoundButton
extends Control

# Small circular / square icon buttons (close, help, refresh, gift, info,
# scheme slots, alloc +/-, popup X, stepper +/−, up-arrow). Everything is
# drawn with primitives in _draw(); no bitmap assets.

signal pressed
signal hover_changed(hovered: bool)

enum Style { BRONZE_CLOSE, BLUE_ROUND, CYAN_ROUND, TEAL_STEPPER, DARK_X, SQUARE_BLUE, SQUARE_CYAN }

var style: int = Style.BLUE_ROUND
var glyph: String = ""
var disabled: bool = false
var selected: bool = false
var _hovered: bool = false
var _down: bool = false
var _pulse: float = 0.0


func setup(p_style: int, glyph_text: String, size_px: Vector2) -> RoundButton:
	style = p_style
	glyph = glyph_text
	position = Vector2.ZERO
	size = size_px
	custom_minimum_size = size_px
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(_on_enter)
	mouse_exited.connect(_on_exit)
	return self


func set_glyph(g: String) -> void:
	glyph = g
	queue_redraw()


func set_disabled(v: bool) -> void:
	disabled = v
	mouse_default_cursor_shape = Control.CURSOR_ARROW if v else Control.CURSOR_POINTING_HAND
	queue_redraw()


func set_selected(v: bool) -> void:
	selected = v
	queue_redraw()


func pulse(amount: float = 1.0) -> void:
	_pulse = amount
	queue_redraw()


func _process(delta: float) -> void:
	if _pulse > 0.0:
		_pulse = maxf(0.0, _pulse - delta * 3.0)
		queue_redraw()


func _on_enter() -> void:
	if disabled:
		return
	_hovered = true
	queue_redraw()
	hover_changed.emit(true)


func _on_exit() -> void:
	_hovered = false
	_down = false
	queue_redraw()
	hover_changed.emit(false)


func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_down = true
		else:
			if _down and Rect2(Vector2.ZERO, size).has_point(event.position):
				_down = false
				pressed.emit()
			_down = false
		accept_event()


func click_for_test() -> void:
	if not disabled:
		pressed.emit()


static func _grad_circle(ci: CanvasItem, c: Vector2, r: float, top: Color, bottom: Color) -> void:
	# fakes a vertical gradient disc with horizontal bands clipped to the circle
	var steps := 14
	var ys := []
	for i in range(steps + 1):
		ys.append(c.y - r + 2.0 * r * float(i) / float(steps))
	for i in range(steps):
		var y0: float = ys[i]
		var y1: float = ys[i + 1]
		var ym: float = (y0 + y1) * 0.5
		var dy: float = ym - c.y
		if absf(dy) >= r:
			continue
		var half: float = sqrt(maxf(0.0, r * r - dy * dy))
		var col := top.lerp(bottom, float(i) / float(steps - 1))
		ci.draw_rect(Rect2(c.x - half, y0, half * 2.0, y1 - y0 + 0.5), col)


func _draw() -> void:
	var c := size * 0.5
	match style:
		Style.BRONZE_CLOSE:
			var r: float = minf(size.x, size.y) * 0.5 - 1.0
			draw_circle(c + Vector2(0, 2), r + 1.5, Color(0.02, 0.08, 0.16, 0.55))
			_grad_circle(self, c, r, Color("d9b26a") if _hovered else Color("c9a25e"), Color("8a5a2a"))
			draw_arc(c, r - 1.5, 0, TAU, 40, Color("6b4220"), 2.5, true)
			draw_circle(c, r - 5.5, Color("ecd5a3") if _hovered else Color("e3c790"))
			draw_arc(c, r - 5.5, 0, TAU, 40, Color("9a6a35"), 2.0, true)
			# X glyph
			var arm: float = r * 0.42
			draw_line(c + Vector2(-arm, -arm), c + Vector2(arm, arm), Color("6b4423"), maxf(3.5, r * 0.2), true)
			draw_line(c + Vector2(arm, -arm), c + Vector2(-arm, arm), Color("6b4423"), maxf(3.5, r * 0.2), true)
		Style.BLUE_ROUND, Style.CYAN_ROUND:
			var r2: float = minf(size.x, size.y) * 0.5 - 1.0
			var top := Color("8fd0fb") if style == Style.BLUE_ROUND else Color("7fe9ea")
			var bot := Color("3f8fe8") if style == Style.BLUE_ROUND else Color("2fbfc6")
			var rim := Color("1e4f9e") if style == Style.BLUE_ROUND else Color("1c8b9c")
			if _hovered and not disabled:
				top = top.lightened(0.16)
				bot = bot.lightened(0.12)
			draw_circle(c + Vector2(0, 2), r2 + 1.0, Color(0.05, 0.15, 0.32, 0.45))
			_grad_circle(self, c, r2, top, bot)
			draw_arc(c, r2 - 1.2, 0, TAU, 40, rim, 2.2, true)
			draw_arc(c, r2 - 5.0, PI * 1.08, PI * 1.92, 20, Color(1, 1, 1, 0.55), 2.4, true)
			_draw_glyph(c, r2)
		Style.TEAL_STEPPER:
			var r3: float = minf(size.x, size.y) * 0.5 - 1.0
			var t3 := Color("7de9d2")
			var b3 := Color("2aa898")
			if disabled:
				t3 = Color("9db4c6")
				b3 = Color("6b8199")
			elif _hovered:
				t3 = t3.lightened(0.15)
				b3 = b3.lightened(0.1)
			draw_circle(c + Vector2(0, 2), r3 + 1.0, Color(0.05, 0.15, 0.32, 0.45))
			_grad_circle(self, c, r3, t3, b3)
			draw_arc(c, r3 - 1.2, 0, TAU, 36, Color("176a63") if not disabled else Color("4a5c70"), 2.2, true)
			draw_arc(c, r3 - 4.6, PI * 1.08, PI * 1.92, 18, Color(1, 1, 1, 0.5), 2.0, true)
			var gcol := Color("ffffff") if not disabled else Color("dfe8f2")
			var bar := r3 * 0.52
			draw_line(c + Vector2(-bar, 0), c + Vector2(bar, 0), gcol, maxf(4.0, r3 * 0.24), true)
			if glyph == "+":
				draw_line(c + Vector2(0, -bar), c + Vector2(0, bar), gcol, maxf(4.0, r3 * 0.24), true)
		Style.DARK_X:
			var r4: float = 9.0
			var rect := Rect2(Vector2.ZERO, size)
			var top_x := Color("46679f") if _hovered else Color("3a5a92")
			var bot_x := Color("2a4576") if _hovered else Color("223a66")
			# square gradient background
			var bands := 10
			for i in range(bands):
				var col := top_x.lerp(bot_x, float(i) / float(bands - 1))
				draw_rect(Rect2(1.0, 1.0 + (size.y - 2.0) * float(i) / bands, size.x - 2.0, (size.y - 2.0) / bands + 0.6), col)
			draw_rect(Rect2(1.0, 1.0, size.x - 2.0, size.y - 2.0), Color("7fa6d8"), false, 2.0)
			_round_corner_cover(r4)
			var m: float = minf(size.x, size.y) * 0.24
			draw_line(c + Vector2(-m, -m), c + Vector2(m, m), Color("f2f9ff"), maxf(4.5, size.x * 0.11), true)
			draw_line(c + Vector2(m, -m), c + Vector2(-m, m), Color("f2f9ff"), maxf(4.5, size.x * 0.11), true)
		Style.SQUARE_BLUE, Style.SQUARE_CYAN:
			var rad: float = 8.0
			var top_s := Color("7fe9ea") if style == Style.SQUARE_CYAN else Color("7dbbf2")
			var bot_s := Color("2fbfc6") if style == Style.SQUARE_CYAN else Color("3f7fc8")
			if _hovered:
				top_s = top_s.lightened(0.15)
				bot_s = bot_s.lightened(0.12)
			if disabled:
				top_s = ThemeKit.DISABLED_TOP
				bot_s = ThemeKit.DISABLED_BOTTOM
			_draw_round_rect_grad(Rect2(Vector2.ZERO, size), rad, top_s, bot_s)
			var rimc := Color("1c8b9c") if style == Style.SQUARE_CYAN else Color("24579f")
			if selected:
				rimc = Color("ffe27a")
			_draw_round_outline(Rect2(Vector2.ZERO, size), rad, rimc, 2.4)
			# glossy top band
			draw_rect(Rect2(rad * 0.7, 2.5, size.x - rad * 1.4, size.y * 0.26), Color(1, 1, 1, 0.28))
			var fs: int = int(size.y * 0.56)
			var col_t := Color("ffffff") if not disabled else Color("e8eef5")
			ThemeKit.draw_text_c(self, ThemeKit.bold_font(), c, glyph, fs, col_t, 3, Color("1a4482") if style == Style.SQUARE_BLUE else Color("13606e"))
	if _pulse > 0.0:
		draw_arc(c, minf(size.x, size.y) * 0.5 + 4.0 * (1.0 - _pulse), 0, TAU, 32, Color(1.0, 0.9, 0.55, _pulse * 0.8), 3.0, true)


func _round_corner_cover(_r: float) -> void:
	# DARK_X keeps square corners like the reference popup close tab
	pass


func _draw_glyph(c: Vector2, r: float) -> void:
	var gcol := Color("ffffff")
	match glyph:
		"?":
			ThemeKit.draw_text_c(self, ThemeKit.bold_font(), c + Vector2(0, -1), "?", int(r * 1.45), gcol, 2, Color("1a4482"))
		"!":
			draw_line(c + Vector2(0, -r * 0.52), c + Vector2(0, r * 0.12), gcol, maxf(4.0, r * 0.22), true)
			draw_circle(c + Vector2(0, r * 0.48), maxf(2.6, r * 0.14), gcol)
		"↑":
			var s: float = r * 0.46
			draw_polyline(PackedVector2Array([c + Vector2(-s, 0), c + Vector2(0, -s), c + Vector2(s, 0)]), gcol, maxf(5.0, r * 0.26), true)
			draw_line(c + Vector2(0, -s * 0.9), c + Vector2(0, s * 0.95), gcol, maxf(5.0, r * 0.26), true)
		"↓":
			var s2: float = r * 0.46
			draw_polyline(PackedVector2Array([c + Vector2(-s2, 0), c + Vector2(0, s2), c + Vector2(s2, 0)]), gcol, maxf(5.0, r * 0.26), true)
			draw_line(c + Vector2(0, s2 * 0.9), c + Vector2(0, -s2 * 0.95), gcol, maxf(5.0, r * 0.26), true)
		"gift":
			var w: float = r * 0.86
			var h: float = r * 0.62
			draw_rect(Rect2(c.x - w * 0.5, c.y - h * 0.32, w, h * 0.86), gcol, false, 3.2)
			draw_rect(Rect2(c.x - w * 0.5, c.y - h * 0.32, w, h * 0.26), gcol, true)
			draw_line(c + Vector2(0, -h * 0.32), c + Vector2(0, h * 0.54), Color("3f8fe8"), 3.4)
			draw_arc(c + Vector2(-w * 0.18, -h * 0.52), w * 0.2, PI * 0.1, PI * 1.55, 12, gcol, 3.2, true)
			draw_arc(c + Vector2(w * 0.18, -h * 0.52), w * 0.2, PI * 1.45, PI * 2.9, 12, gcol, 3.2, true)
		"refresh":
			draw_arc(c, r * 0.5, -PI * 0.35, PI * 1.35, 24, gcol, maxf(4.0, r * 0.22), true)
			var tip := c + Vector2(cos(-PI * 0.35), sin(-PI * 0.35)) * r * 0.5
			draw_colored_polygon(PackedVector2Array([tip + Vector2(r * 0.26, -r * 0.06), tip + Vector2(-r * 0.14, -r * 0.3), tip + Vector2(-r * 0.02, r * 0.2)]), gcol)
		"star":
			_draw_star4(c, r * 0.6, gcol)
		"dress":
			# simple robe glyph for the 时装 badge
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.5, r * 0.55), c + Vector2(-r * 0.2, -r * 0.5), c + Vector2(r * 0.2, -r * 0.5), c + Vector2(r * 0.5, r * 0.55)]), gcol)
			draw_rect(Rect2(c.x - r * 0.24, c.y - r * 0.62, r * 0.48, r * 0.2), gcol)
		"pencil":
			var a := c + Vector2(-r * 0.55, r * 0.55)
			var b := c + Vector2(r * 0.45, -r * 0.45)
			draw_line(a, b, gcol, maxf(4.5, r * 0.3), true)
			draw_colored_polygon(PackedVector2Array([a + Vector2(-r * 0.22, -r * 0.04), a + Vector2(r * 0.08, r * 0.26), a + Vector2(-r * 0.3, r * 0.32)]), gcol)


func _draw_star4(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(8):
		var ang: float = -PI * 0.5 + float(i) * PI * 0.25
		var rr: float = r if i % 2 == 0 else r * 0.36
		pts.append(c + Vector2(cos(ang), sin(ang)) * rr)
	draw_colored_polygon(pts, col)


func _draw_round_rect_grad(r: Rect2, rad: float, top: Color, bottom: Color) -> void:
	# banded gradient with rounded silhouette (approximated by corner discs)
	var bands := 10
	for i in range(bands):
		var t0: float = float(i) / float(bands)
		var col := top.lerp(bottom, t0)
		var y0: float = r.position.y + r.size.y * t0
		var inset := rad * (1.0 - sqrt(maxf(0.0, 1.0 - pow(2.0 * t0 - 1.0, 2.0)))) if (t0 < rad / r.size.y or t0 > 1.0 - rad / r.size.y) else 0.0
		draw_rect(Rect2(r.position.x + inset, y0, r.size.x - inset * 2.0, r.size.y / bands + 0.6), col)


func _draw_round_outline(r: Rect2, rad: float, col: Color, w: float) -> void:
	draw_line(Vector2(r.position.x + rad, r.position.y), Vector2(r.end.x - rad, r.position.y), col, w)
	draw_line(Vector2(r.position.x + rad, r.end.y), Vector2(r.end.x - rad, r.end.y), col, w)
	draw_line(Vector2(r.position.x, r.position.y + rad), Vector2(r.position.x, r.end.y - rad), col, w)
	draw_line(Vector2(r.end.x, r.position.y + rad), Vector2(r.end.x, r.end.y - rad), col, w)
	draw_arc(Vector2(r.position.x + rad, r.position.y + rad), rad, PI, PI * 1.5, 8, col, w, true)
	draw_arc(Vector2(r.end.x - rad, r.position.y + rad), rad, PI * 1.5, TAU, 8, col, w, true)
	draw_arc(Vector2(r.end.x - rad, r.end.y - rad), rad, 0, PI * 0.5, 8, col, w, true)
	draw_arc(Vector2(r.position.x + rad, r.end.y - rad), rad, PI * 0.5, PI, 8, col, w, true)
