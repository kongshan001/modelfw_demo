class_name GradientBar
extends Control

# Glossy rounded progress bar (经验 / 活力). Drawn with primitives: a rounded
# track (empty gradient), a rounded filled portion (vertical gradient bands +
# thin highlight strip) and centred outlined text. Colours are calibrated to
# the sampled reference bars (see tools/quantify_similarity.py).

enum Kind { EXP, VIGOR }

var kind: int = Kind.EXP
var value: int = 0
var max_value: int = 1
var text: String = ""
var _font_size: int = 18


func setup(p_kind: int, p_text: String, size_px: Vector2, font_size: int = 18) -> GradientBar:
	kind = p_kind
	text = p_text
	size = size_px
	custom_minimum_size = size_px
	_font_size = font_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	return self


func set_values(v: int, m: int, t: String) -> void:
	value = v
	max_value = maxi(1, m)
	text = t
	queue_redraw()


func set_bar_text(t: String) -> void:
	text = t
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var rad: float = h * 0.42
	# drop shadow
	_round_band(Rect2(0.5, 1.5, w - 1.0, h - 1.0), rad, Color(0.1, 0.24, 0.45, 0.32))
	# track (empty)
	_round_band_v(Rect2(0.0, 0.0, w, h), rad, ThemeKit.BAR_EMPTY_TOP, ThemeKit.BAR_EMPTY_BOTTOM)
	# fill
	var frac: float = clampf(float(value) / float(max_value), 0.0, 1.0)
	var fw: float = maxf(h, w * frac) if frac > 0.001 else 0.0
	if fw > 0.5:
		var top := ThemeKit.EXP_TOP if kind == Kind.EXP else ThemeKit.VIGOR_TOP
		var bot := ThemeKit.EXP_BOTTOM if kind == Kind.EXP else ThemeKit.VIGOR_BOTTOM
		_round_band_v(Rect2(0.0, 0.0, fw, h), rad * 0.86, top, bot)
		# subtle gloss strip in the upper quarter
		draw_rect(Rect2(rad * 1.4, h * 0.12, maxf(0.0, fw - rad * 2.8), h * 0.14), Color(1, 1, 1, 0.18))
		# right cap shade when partially filled
		if fw < w - 1.0:
			draw_line(Vector2(fw, 2.0), Vector2(fw, h - 2.0), Color(0.08, 0.22, 0.42, 0.35), 1.5)
	# outline
	_round_outline(Rect2(0.5, 0.5, w - 1.0, h - 1.0), rad, Color(0.16, 0.34, 0.62, 0.55), 1.4)
	# text
	if text != "":
		ThemeKit.draw_text_c(self, ThemeKit.bold_font(), Vector2(w * 0.5, h * 0.5 + 0.5), text,
			_font_size, Color("ffffff"), 3, Color(0.13, 0.33, 0.60, 0.92))


func _round_band(r: Rect2, rad: float, col: Color) -> void:
	draw_rect(Rect2(r.position.x + rad, r.position.y, r.size.x - rad * 2.0, r.size.y), col)
	draw_circle(Vector2(r.position.x + rad, r.position.y + rad), rad, col)
	draw_circle(Vector2(r.position.x + rad, r.end.y - rad), rad, col)
	draw_circle(Vector2(r.end.x - rad, r.position.y + rad), rad, col)
	draw_circle(Vector2(r.end.x - rad, r.end.y - rad), rad, col)


func _round_band_v(r: Rect2, rad: float, top: Color, bottom: Color) -> void:
	# vertical gradient inside a rounded silhouette: horizontal slices
	var steps: int = maxi(8, int(r.size.y))
	for i in range(steps):
		var t: float = (float(i) + 0.5) / float(steps)
		var y: float = r.position.y + r.size.y * float(i) / float(steps)
		var hh: float = r.size.y / float(steps) + 0.6
		var col: Color = top.lerp(bottom, t)
		var dy_top: float = (y + hh * 0.5) - (r.position.y + rad)
		var dy_bot: float = (y + hh * 0.5) - (r.end.y - rad)
		var inset := 0.0
		if dy_top < 0.0:
			inset = rad - sqrt(maxf(0.0, rad * rad - dy_top * dy_top))
		elif dy_bot > 0.0:
			inset = rad - sqrt(maxf(0.0, rad * rad - dy_bot * dy_bot))
		draw_rect(Rect2(r.position.x + inset, y, r.size.x - inset * 2.0, hh), col)


func _round_outline(r: Rect2, rad: float, col: Color, wdt: float) -> void:
	draw_line(Vector2(r.position.x + rad, r.position.y), Vector2(r.end.x - rad, r.position.y), col, wdt)
	draw_line(Vector2(r.position.x + rad, r.end.y), Vector2(r.end.x - rad, r.end.y), col, wdt)
	draw_arc(Vector2(r.position.x + rad, r.position.y + rad), rad, PI * 0.5, PI * 1.5, 10, col, wdt, true)
	draw_arc(Vector2(r.end.x - rad, r.position.y + rad), rad, -PI * 0.5, PI * 0.5, 10, col, wdt, true)
