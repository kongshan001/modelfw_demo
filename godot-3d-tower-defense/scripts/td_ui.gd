class_name TDUI
extends Control

# 1280×720 自绘 HUD：顶部资源/波次、右上控制、左下建造/升级面板、右下波次预览、
# 敌方血条、横幅、暂停/胜负模态与重开。全部图标为即时绘制，无外部图片。

const D := preload("res://scripts/td_data.gd")
const TARGET_LABELS := {"first": "最前", "closest": "最近", "strongest": "最强"}

const W := 1280.0
const H := 720.0

var game: Node = null
var pointer := Vector2(-9999, -9999)
var hover_action := ""
var actions: Dictionary = {}
var blocked_rects: Array[Rect2] = []

var _font: SystemFont
var _font_mono: SystemFont
var _font_bold: SystemFont
var _styles: Dictionary = {}
var _vignette: ImageTexture
var _flash := 0.0
var _banner_text := ""
var _banner_t := 0.0
var _banner_max := 0.0
var _toast_text := ""
var _toast_t := 0.0
var _toast_max := 0.0
var _redraw_t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "Hiragino Sans GB", "Microsoft YaHei", "Arial Unicode MS", "sans-serif"])
	_font_bold = SystemFont.new()
	_font_bold.font_names = _font.font_names
	_font_bold.font_weight = 700
	_font_mono = SystemFont.new()
	_font_mono.font_names = PackedStringArray(["SF Mono", "Menlo", "Consolas", "monospace"])
	_build_vignette()
	set_process(true)


func _build_vignette() -> void:
	var w := 320
	var h := 180
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var dx := (float(x) + 0.5 - float(w) * 0.5) / (float(w) * 0.5)
			var dy := (float(y) + 0.5 - float(h) * 0.5) / (float(h) * 0.5)
			var r := sqrt(dx * dx + dy * dy * 0.82)
			var a := clampf((r - 0.55) / 0.6, 0.0, 1.0)
			a = a * a * 0.62
			img.set_pixel(x, y, Color(0.03, 0.025, 0.045, a))
	_vignette = ImageTexture.create_from_image(img)


func _process(dt: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - dt)
	if _banner_t > 0.0:
		_banner_t = maxf(0.0, _banner_t - dt)
	if _toast_t > 0.0:
		_toast_t = maxf(0.0, _toast_t - dt)
	var new_hover := action_at(pointer)
	if new_hover != hover_action:
		hover_action = new_hover
		queue_redraw()
	_redraw_t += dt
	if _redraw_t >= 0.05 or _flash > 0.0:
		_redraw_t = 0.0
		queue_redraw()


func toast(text: String, dur: float = 2.6) -> void:
	_toast_text = text
	_toast_t = dur
	_toast_max = dur
	queue_redraw()


func banner(text: String, dur: float = 2.2) -> void:
	_banner_text = text
	_banner_t = dur
	_banner_max = dur
	queue_redraw()


func flash_red() -> void:
	_flash = 0.32
	queue_redraw()


func action_at(pos: Vector2) -> String:
	for key in actions:
		var r: Rect2 = actions[key]
		if r.has_point(pos):
			return str(key)
	return ""


func is_blocked(pos: Vector2) -> bool:
	for r in blocked_rects:
		if r.has_point(pos):
			return true
	return false


# ---------------------------------------------------------------- draw helpers

func _style(bg: Color, border: Color, radius: float = 8.0, bw: int = 1) -> StyleBoxFlat:
	var key := bg.to_html() + "|" + border.to_html() + "|" + str(radius) + "|" + str(bw)
	if _styles.has(key):
		return _styles[key]
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(int(radius))
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	_styles[key] = sb
	return sb


func _panel(rect: Rect2, bg: Color = Color(0.07, 0.062, 0.095, 0.93), border: Color = Color(0.26, 0.23, 0.3, 0.95), radius: float = 8.0, block: bool = true) -> void:
	draw_style_box(_style(bg, border, radius), rect)
	if block:
		blocked_rects.append(rect)


func _rect(rect: Rect2, color: Color) -> void:
	draw_rect(rect, color)


func _text(pos: Vector2, text: String, size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0, bold: bool = false) -> void:
	var f: Font = _font_bold if bold else _font
	draw_string(f, pos + Vector2(1, 2), text, align, width, size, Color(0.02, 0.02, 0.03, 0.55))
	draw_string(f, pos, text, align, width, size, color)


func _num(pos: Vector2, text: String, size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	draw_string(_font_mono, pos + Vector2(1, 2), text, align, width, size, Color(0.02, 0.02, 0.03, 0.55))
	draw_string(_font_mono, pos, text, align, width, size, color)


func _button(action: String, rect: Rect2, label: String, primary: bool = false, enabled: bool = true, sub: String = "") -> void:
	var hot := rect.has_point(pointer)
	var bg := Color(0.11, 0.095, 0.14, 0.96)
	var border := Color(0.34, 0.29, 0.37, 0.95)
	if primary:
		bg = Color(0.22, 0.17, 0.1, 0.96)
		border = D.C_GOLD_DARK
	if hot and enabled:
		bg = bg.lightened(0.12)
		border = D.C_GOLD
	if not enabled:
		bg = Color(0.08, 0.075, 0.09, 0.85)
		border = Color(0.18, 0.17, 0.2, 0.9)
	draw_style_box(_style(bg, border, 7.0), rect)
	var col := D.C_TEXT if enabled else D.C_FAINT
	var fs := 17
	if label.length() >= 6:
		fs = 15
	draw_string(_font_bold, Vector2(rect.position.x, rect.position.y + rect.size.y * 0.5 + fs * 0.36), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fs, col)
	if sub != "":
		draw_string(_font, Vector2(rect.position.x, rect.position.y + rect.size.y - 6), sub, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 11, D.C_DIM if enabled else D.C_FAINT)
	if enabled:
		actions[action] = rect
	blocked_rects.append(rect)


func _icon(kind: String, center: Vector2, size: float, color: Color) -> void:
	var s := size
	match kind:
		"heart":
			draw_circle(center + Vector2(-s * 0.22, -s * 0.08), s * 0.26, color)
			draw_circle(center + Vector2(s * 0.22, -s * 0.08), s * 0.26, color)
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-s * 0.46, s * 0.02),
				center + Vector2(s * 0.46, s * 0.02),
				center + Vector2(0, s * 0.5)]), color)
		"coin":
			draw_circle(center, s * 0.42, color.darkened(0.28))
			draw_circle(center, s * 0.32, color)
			draw_circle(center + Vector2(-s * 0.08, -s * 0.08), s * 0.08, color.lightened(0.35))
		"flag":
			draw_line(center + Vector2(-s * 0.2, -s * 0.45), center + Vector2(-s * 0.2, s * 0.45), color, 2.0)
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-s * 0.16, -s * 0.4),
				center + Vector2(s * 0.42, -s * 0.24),
				center + Vector2(-s * 0.16, -s * 0.04)]), color)
		"bow":
			draw_arc(center + Vector2(-s * 0.16, 0), s * 0.42, -1.15, 1.15, 18, color, 2.2)
			draw_line(center + Vector2(s * 0.15, -s * 0.4), center + Vector2(s * 0.15, s * 0.4), color, 1.4)
			draw_line(center + Vector2(-s * 0.3, 0), center + Vector2(s * 0.45, 0), color, 2.0)
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(s * 0.46, 0),
				center + Vector2(s * 0.25, -s * 0.1),
				center + Vector2(s * 0.25, s * 0.1)]), color)
		"cannon":
			draw_circle(center + Vector2(-s * 0.12, s * 0.2), s * 0.2, color.darkened(0.2))
			draw_line(center + Vector2(-s * 0.25, s * 0.1), center + Vector2(s * 0.3, -s * 0.26), color, s * 0.22)
			draw_circle(center + Vector2(s * 0.32, -s * 0.3), s * 0.1, color.lightened(0.2))
		"bolt":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(s * 0.12, -s * 0.48),
				center + Vector2(-s * 0.3, s * 0.05),
				center + Vector2(-s * 0.02, s * 0.05),
				center + Vector2(-s * 0.12, s * 0.48),
				center + Vector2(s * 0.32, -s * 0.06),
				center + Vector2(s * 0.04, -s * 0.06)]), color)
		"frost":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(0, -s * 0.5),
				center + Vector2(s * 0.28, 0),
				center + Vector2(0, s * 0.5),
				center + Vector2(-s * 0.28, 0)]), color)
			draw_line(center + Vector2(0, -s * 0.28), center + Vector2(0, s * 0.28), color.lightened(0.4), 1.5)
		"pause":
			draw_rect(Rect2(center + Vector2(-s * 0.3, -s * 0.35), Vector2(s * 0.2, s * 0.7)), color)
			draw_rect(Rect2(center + Vector2(s * 0.1, -s * 0.35), Vector2(s * 0.2, s * 0.7)), color)
		"play":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-s * 0.24, -s * 0.38),
				center + Vector2(-s * 0.24, s * 0.38),
				center + Vector2(s * 0.38, 0)]), color)
		"sound":
			draw_rect(Rect2(center + Vector2(-s * 0.35, -s * 0.16), Vector2(s * 0.18, s * 0.32)), color)
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-s * 0.17, -s * 0.16),
				center + Vector2(s * 0.08, -s * 0.42),
				center + Vector2(s * 0.08, s * 0.42),
				center + Vector2(-s * 0.17, s * 0.16)]), color)
			draw_arc(center + Vector2(s * 0.12, 0), s * 0.28, -0.8, 0.8, 8, color, 1.6)
		"mute":
			draw_rect(Rect2(center + Vector2(-s * 0.35, -s * 0.16), Vector2(s * 0.18, s * 0.32)), color)
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-s * 0.17, -s * 0.16),
				center + Vector2(s * 0.08, -s * 0.42),
				center + Vector2(s * 0.08, s * 0.42),
				center + Vector2(-s * 0.17, s * 0.16)]), color)
			draw_line(center + Vector2(s * 0.2, -s * 0.2), center + Vector2(s * 0.46, s * 0.2), D.C_RED, 2.0)
			draw_line(center + Vector2(s * 0.46, -s * 0.2), center + Vector2(s * 0.2, s * 0.2), D.C_RED, 2.0)
		"walker":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(0, -s * 0.45),
				center + Vector2(s * 0.34, s * 0.36),
				center + Vector2(0, s * 0.14),
				center + Vector2(-s * 0.34, s * 0.36)]), color)
		"runner":
			draw_line(center + Vector2(-s * 0.4, s * 0.22), center + Vector2(s * 0.3, -s * 0.18), color, 2.5)
			draw_line(center + Vector2(-s * 0.15, s * 0.4), center + Vector2(s * 0.45, s * 0.0), color, 2.0)
		"iron":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(0, -s * 0.42),
				center + Vector2(s * 0.4, -s * 0.2),
				center + Vector2(s * 0.4, s * 0.22),
				center + Vector2(0, s * 0.45),
				center + Vector2(-s * 0.4, s * 0.22),
				center + Vector2(-s * 0.4, -s * 0.2)]), color)
			draw_line(center + Vector2(-s * 0.22, 0), center + Vector2(s * 0.22, 0), color.darkened(0.35), 1.5)
		"summoner":
			draw_circle(center, s * 0.18, color)
			draw_arc(center, s * 0.4, 0, TAU, 20, color, 1.4)
			draw_circle(center + Vector2(s * 0.34, -s * 0.24), s * 0.09, color.lightened(0.4))
		"boss":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-s * 0.42, s * 0.18),
				center + Vector2(-s * 0.3, -s * 0.3),
				center + Vector2(-s * 0.1, s * 0.0),
				center + Vector2(0, -s * 0.45),
				center + Vector2(s * 0.1, s * 0.0),
				center + Vector2(s * 0.3, -s * 0.3),
				center + Vector2(s * 0.42, s * 0.18),
				center + Vector2(0, s * 0.42)]), color)
		_:
			draw_circle(center, s * 0.3, color)


func _enemy_icon(kind: String, center: Vector2, size: float, color: Color) -> void:
	_icon(kind, center, size, color)


func _fmt_time(sec: float) -> String:
	var s := int(maxf(0.0, sec))
	return "%d:%02d" % [s / 60, s % 60]


func _tower_color(kind: String) -> Color:
	var def: Dictionary = D.tower_def(kind)
	var acc: Color = def["accent"]
	return acc


# ---------------------------------------------------------------- draw

func _draw() -> void:
	actions.clear()
	blocked_rects.clear()
	if _vignette != null:
		draw_texture_rect(_vignette, Rect2(0, 0, W, H), false, Color(1, 1, 1, 1))
	if game == null:
		return
	_draw_health_bars()
	_draw_top()
	_draw_bottom_left()
	_draw_bottom_right()
	_draw_hints()
	_draw_banner_toast()
	_draw_modal()
	_draw_flash()


func _draw_health_bars() -> void:
	var enemies: Array = game.enemies
	for e in enemies:
		if e == null or not is_instance_valid(e) or not e.is_alive():
			continue
		if e.hp >= e.max_hp - 0.01:
			continue
		if e.is_boss:
			continue
		var wp: Vector3 = e.global_position + Vector3(0, e.height * 1.1 + 0.55, 0)
		var sp: Vector2 = game.world.world_to_screen(wp)
		if sp.x < -40 or sp.x > W + 40 or sp.y < -20 or sp.y > H + 20:
			continue
		var w := 30.0 if e.radius < 0.7 else 38.0
		var r := Rect2(sp.x - w * 0.5, sp.y - 2.5, w, 5)
		draw_rect(r.grow(1), Color(0.02, 0.02, 0.03, 0.72))
		var ratio: float = e.hp_ratio()
		var col := D.C_GREEN
		if ratio < 0.25:
			col = D.C_RED
		elif ratio < 0.55:
			col = D.C_GOLD
		draw_rect(Rect2(r.position, Vector2(w * ratio, 5)), col)
		if e.slow_timer > 0.0:
			draw_rect(Rect2(r.position.x, r.position.y - 3, w, 1.5), D.C_ICE)


func _draw_top() -> void:
	# 资源
	var chip_y := 16.0
	_chip(Rect2(18, chip_y, 102, 38), "heart", str(game.lives), D.C_RED)
	_chip(Rect2(128, chip_y, 118, 38), "coin", str(game.gold), D.C_GOLD)
	_chip(Rect2(254, chip_y, 132, 38), "flag", "第 %d/%d 波" % [game.wave_index + 1, D.WAVES.size()], D.C_CYAN)
	# 波次状态
	var panel := Rect2(470, 14, 340, 64)
	_panel(panel, Color(0.06, 0.055, 0.08, 0.94), Color(0.32, 0.27, 0.24, 0.9))
	var wave_name := "准备阶段"
	if game.wave_index >= 0:
		wave_name = str(D.wave_def(game.wave_index + 1)["name"])
	var line1 := "第 %d / %d 波 · %s" % [game.wave_index + 1, D.WAVES.size(), wave_name]
	_text(Vector2(panel.position.x + 12, panel.position.y + 26), line1, 18, D.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x - 24, true)
	var line2 := ""
	var l2col := D.C_DIM
	if game.state == "prep":
		line2 = "下一波 %s 秒 · 可提前开波" % ("%.1f" % game.prep_timer)
		l2col = D.C_GOLD
	elif game.state == "wave":
		line2 = "场上 %d 只 · 已清除 %d / %d" % [game.enemies.size(), game.wave_cleared, game.wave_total]
		l2col = D.C_TEXT
	elif game.state == "won":
		line2 = "隘口守住了"
		l2col = D.C_GREEN
	elif game.state == "lost":
		line2 = "隘口失守"
		l2col = D.C_RED
	else:
		line2 = "已暂停"
	_text(Vector2(panel.position.x + 12, panel.position.y + 50), line2, 14, l2col, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x - 24)
	# Boss 血条
	var boss = game.boss
	if boss != null and is_instance_valid(boss) and boss.is_alive():
		var br := Rect2(470, 84, 340, 34)
		_panel(br, Color(0.1, 0.05, 0.05, 0.94), Color(0.55, 0.25, 0.2, 0.95))
		_text(Vector2(br.position.x + 10, br.position.y + 15), "熔心巨像", 13, D.C_EMBER, HORIZONTAL_ALIGNMENT_LEFT, 120, true)
		var ratio: float = boss.hp_ratio()
		draw_rect(Rect2(br.position.x + 10, br.position.y + 20, br.size.x - 20, 8), Color(0.05, 0.03, 0.03, 0.9))
		draw_rect(Rect2(br.position.x + 10, br.position.y + 20, (br.size.x - 20) * ratio, 8), D.C_EMBER)
		if boss.enraged:
			_text(Vector2(br.position.x + 260, br.position.y + 15), "暴怒", 12, D.C_RED, HORIZONTAL_ALIGNMENT_RIGHT, 70, true)
	# 右上控制
	var bx := W - 18.0 - 3.0 * 44.0 - 2.0 * 6.0
	var by := 16.0
	_button("pause", Rect2(bx, by, 44, 34), "", false, true)
	var pc := Vector2(bx + 22, by + 17)
	if game.paused:
		_icon("play", pc, 18, D.C_TEXT)
	else:
		_icon("pause", pc, 18, D.C_TEXT)
	_button("speed", Rect2(bx + 50, by, 44, 34), "%d×" % int(D.SPEEDS[game.speed_index]), false, true)
	_button("mute", Rect2(bx + 100, by, 44, 34), "", false, true)
	_icon("sound" if not game.muted else "mute", Vector2(bx + 122, by + 17), 18, D.C_TEXT if not game.muted else D.C_FAINT)


func _chip(rect: Rect2, icon: String, value: String, color: Color) -> void:
	_panel(rect, Color(0.07, 0.06, 0.09, 0.93), Color(0.29, 0.25, 0.27, 0.9), 9.0)
	_icon(icon, rect.position + Vector2(21, 19), 22, color)
	_num(Vector2(rect.position.x + 42, rect.position.y + 25), value, 18, D.C_TEXT)


func _draw_bottom_left() -> void:
	if game.won_or_lost():
		return
	var idx: int = game.selected_pad
	if idx >= 0 and idx < D.PAD_POSITIONS.size():
		if game.selected_tower != null and is_instance_valid(game.selected_tower):
			_draw_tower_panel()
		else:
			_draw_build_panel()
	else:
		if game.state != "wave":
			_draw_help_panel()


func _draw_build_panel() -> void:
	var p := Rect2(18, 535, 526, 167)
	_panel(p, Color(0.065, 0.058, 0.086, 0.95), Color(0.34, 0.29, 0.25, 0.95))
	_text(Vector2(p.position.x + 14, p.position.y + 26), "建造位 · 空", 19, D.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, true)
	_text(Vector2(p.position.x + 200, p.position.y + 25), "按 1–4 或点击选择塔种", 13, D.C_DIM)
	var card_y := p.position.y + 38.0
	for i in range(D.TOWER_ORDER.size()):
		var kind: String = D.TOWER_ORDER[i]
		var def: Dictionary = D.tower_def(kind)
		var cost := int(def["cost"])
		var afford: bool = game.gold >= cost
		var rect := Rect2(p.position.x + 12 + i * 127, card_y, 118, 116)
		var hot := rect.has_point(pointer)
		var bg := Color(0.09, 0.082, 0.11, 0.97)
		var border := Color(0.3, 0.27, 0.3, 0.95)
		if afford:
			border = Color(def["accent"].r * 0.55, def["accent"].g * 0.55, def["accent"].b * 0.55, 0.95)
		if hot and afford:
			bg = bg.lightened(0.09)
			border = D.C_GOLD
		if not afford:
			bg = Color(0.06, 0.055, 0.065, 0.94)
			border = Color(0.17, 0.16, 0.18, 0.9)
		draw_style_box(_style(bg, border, 7.0), rect)
		blocked_rects.append(rect)
		var ik: String = def["icon"]
		_icon(ik, rect.position + Vector2(59, 36), 38, D.C_FAINT if not afford else def["accent"])
		_text(Vector2(rect.position.x, rect.position.y + 65), str(def["name"]), 14, D.C_TEXT if afford else D.C_FAINT, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, true)
		_icon("coin", rect.position + Vector2(28, 88), 12, D.C_GOLD if afford else D.C_FAINT)
		_num(Vector2(rect.position.x + 38, rect.position.y + 93), str(cost), 14, D.C_GOLD if afford else D.C_FAINT)
		draw_string(_font, Vector2(rect.position.x + rect.size.x - 22, rect.position.y + 18), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, 14, 12, D.C_DIM)
		_text(Vector2(rect.position.x, rect.position.y + 111), str(def["role"]), 10, D.C_DIM if afford else D.C_FAINT, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
		if afford:
			actions["build:" + kind] = rect
	# 悬停说明
	if hover_action.begins_with("build:"):
		var hk := hover_action.substr(6)
		var def: Dictionary = D.tower_def(hk)
		var tr := Rect2(18, 386, 420, 136)
		_panel(tr, Color(0.055, 0.05, 0.075, 0.97), Color(def["accent"].r * 0.8, def["accent"].g * 0.8, def["accent"].b * 0.8, 0.95))
		_text(Vector2(tr.position.x + 12, tr.position.y + 24), str(def["name"]) + " · " + str(def["role"]), 17, def["accent"], HORIZONTAL_ALIGNMENT_LEFT, -1, true)
		var dmg := D.tower_damage(hk, 1)
		var rng := D.tower_range(hk, 1)
		var itv := D.tower_interval(hk, 1)
		var stat := "伤害 %.1f   射程 %.1f   间隔 %.2fs" % [dmg, rng, itv]
		if hk == "cannon" or hk == "frost":
			stat += "   范围 %.1f" % D.tower_aoe(hk, 1)
		if hk == "storm":
			stat += "   链数 %d" % D.tower_chain(hk, 1)
		if hk == "frost":
			stat += "   减速 %d%%" % int(D.tower_slow(hk, 1) * 100.0)
		_num(Vector2(tr.position.x + 12, tr.position.y + 49), stat, 12, D.C_TEXT)
		_text(Vector2(tr.position.x + 12, tr.position.y + 72), str(def["desc"]), 12, D.C_DIM, HORIZONTAL_ALIGNMENT_LEFT, tr.size.x - 24)
		_text(Vector2(tr.position.x + 12, tr.position.y + 112), str(def["tips"]), 12, D.C_GOLD)


func _draw_tower_panel() -> void:
	var t = game.selected_tower
	var p := Rect2(18, 535, 526, 167)
	_panel(p, Color(0.065, 0.058, 0.086, 0.95), Color(0.34, 0.29, 0.25, 0.95))
	var def: Dictionary = D.tower_def(t.kind)
	var accent: Color = def["accent"]
	_text(Vector2(p.position.x + 14, p.position.y + 27), "%s  Lv.%d" % [str(def["name"]), t.level], 21, accent, HORIZONTAL_ALIGNMENT_LEFT, -1, true)
	_text(Vector2(p.position.x + 235, p.position.y + 26), str(def["role"]), 13, D.C_DIM)
	var stats := "伤害 %.1f    射程 %.1f    间隔 %.2fs" % [t.effective_damage(), t.effective_range(), t.effective_interval()]
	if t.kind == "cannon" or t.kind == "frost":
		stats += "    范围 %.1f" % t.effective_aoe()
	if t.kind == "storm":
		stats += "    链数 %d" % t.effective_chain()
	if t.kind == "frost":
		stats += "    减速 %d%%" % int(t.effective_slow() * 100.0)
	_num(Vector2(p.position.x + 14, p.position.y + 53), stats, 13, D.C_TEXT)
	_text(Vector2(p.position.x + 14, p.position.y + 76), "索敌：%s（T 切换）    总伤害 %d    击杀 %d" % [str(TARGET_LABELS[t.targeting]), int(t.total_damage), t.kills], 12, D.C_DIM)
	var cost: int = t.upgrade_cost()
	var upgrade_rect := Rect2(p.position.x + 14, p.position.y + 96, 180, 54)
	if cost >= 0:
		_button("upgrade", upgrade_rect, "升级  %d 金" % cost, true, game.gold >= cost, "伤害/射程/射速提升")
	else:
		_button("upgrade", upgrade_rect, "已满级", true, false, "Lv.3")
	var sell: int = t.sell_value()
	_button("sell", Rect2(p.position.x + 206, p.position.y + 96, 150, 54), "出售  +%d 金" % sell, false, true, "返还 70%")
	_button("target", Rect2(p.position.x + 368, p.position.y + 96, 144, 54), "索敌：%s" % str(TARGET_LABELS[t.targeting]), false, true, "按 T 切换")


func _draw_help_panel() -> void:
	var p := Rect2(18, 575, 526, 127)
	_panel(p, Color(0.06, 0.055, 0.078, 0.9), Color(0.25, 0.23, 0.27, 0.9))
	_text(Vector2(p.position.x + 16, p.position.y + 30), "点击金色圆台开始建造", 20, D.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, true)
	_text(Vector2(p.position.x + 16, p.position.y + 58), "四种塔：弩·单体 / 炮·范围 / 雷·链式 / 霜·减速", 13, D.C_TEXT)
	_text(Vector2(p.position.x + 16, p.position.y + 82), "内侧圆台能覆盖两段路，外侧只覆盖单段——位置就是收益。", 12, D.C_DIM)
	_text(Vector2(p.position.x + 16, p.position.y + 106), "右键拖拽平移 · 滚轮缩放 · Q/E 微转视角", 12, D.C_FAINT)


func _draw_bottom_right() -> void:
	if game.won_or_lost():
		return
	var p := Rect2(942, 535, 320, 167)
	_panel(p, Color(0.065, 0.058, 0.086, 0.95), Color(0.34, 0.29, 0.25, 0.95))
	if game.state == "prep":
		var wd: Dictionary = D.wave_def(game.wave_index + 1)
		_text(Vector2(p.position.x + 14, p.position.y + 25), "下一波 · %s" % str(wd["name"]), 17, D.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, true)
		_num(Vector2(p.position.x + 200, p.position.y + 24), "%.1fs" % game.prep_timer, 14, D.C_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 104)
		_draw_preview(wd["preview"], game.wave_index + 1, Vector2(p.position.x + 16, p.position.y + 40))
		var bonus: int = game.early_call_bonus()
		_button("early", Rect2(p.position.x + 12, p.position.y + 106, 296, 48), "提前开波  +%d 金" % bonus, true, true, "Space")
	else:
		var wd: Dictionary = D.wave_def(game.wave_index + 1)
		_text(Vector2(p.position.x + 14, p.position.y + 25), "本波 · %s" % str(wd["name"]), 17, D.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, true)
		var total := maxi(1, game.wave_total)
		var ratio := clampf(float(game.wave_cleared) / float(total), 0.0, 1.0)
		draw_rect(Rect2(p.position.x + 14, p.position.y + 38, 292, 8), Color(0.04, 0.04, 0.05, 0.9))
		draw_rect(Rect2(p.position.x + 14, p.position.y + 38, 292 * ratio, 8), D.C_GOLD)
		_text(Vector2(p.position.x + 14, p.position.y + 65), "场上 %d 只 · 已清除 %d / %d" % [game.enemies.size(), game.wave_cleared, game.wave_total], 13, D.C_TEXT)
		var next_wave := clampi(game.wave_index + 2, 1, D.WAVES.size())
		var nw: Dictionary = D.wave_def(next_wave)
		if next_wave == game.wave_index + 1:
			_text(Vector2(p.position.x + 14, p.position.y + 94), "最后一波 · 守住灯火", 13, D.C_EMBER)
		else:
			_text(Vector2(p.position.x + 14, p.position.y + 94), "下一波 · %s" % str(nw["name"]), 13, D.C_DIM)
		_draw_preview(nw["preview"], next_wave, Vector2(p.position.x + 16, p.position.y + 108))


func _draw_preview(kinds: Array, wave_1based: int, base: Vector2) -> void:
	var wd: Dictionary = D.wave_def(wave_1based)
	var x := base.x
	for k in kinds:
		var kind := str(k)
		var def: Dictionary = D.enemy_def(kind)
		var col: Color = def["accent"]
		if kind == "boss":
			col = D.C_EMBER
		_icon(kind, Vector2(x + 13, base.y + 14), 26, col)
		var count := 0
		for g in wd["groups"]:
			if str(g["kind"]) == kind:
				count += int(g["count"])
		_num(Vector2(x + 30, base.y + 21), "×%d" % maxi(1, count), 12, D.C_TEXT)
		x += 88


func _draw_hints() -> void:
	var txt := "Space 提前开波 · Tab 倍速 · 滚轮缩放 · 右键拖拽 · Q/E 旋转"
	_text(Vector2(W * 0.5 - 190, H - 9), txt, 12, Color(D.C_DIM.r, D.C_DIM.g, D.C_DIM.b, 0.72), HORIZONTAL_ALIGNMENT_CENTER, 380)


func _draw_banner_toast() -> void:
	if _banner_t > 0.0:
		var k := clampf(_banner_t / maxf(0.001, _banner_max), 0.0, 1.0)
		var a := minf(1.0, k * 2.2)
		var w := 420.0
		var rect := Rect2(W * 0.5 - w * 0.5, 126, w, 46)
		draw_style_box(_style(Color(0.055, 0.05, 0.075, 0.94 * a), Color(D.C_GOLD.r, D.C_GOLD.g, D.C_GOLD.b, 0.9 * a), 9.0), rect)
		draw_string(_font_bold, Vector2(rect.position.x, rect.position.y + 30), _banner_text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 20, Color(D.C_TEXT.r, D.C_TEXT.g, D.C_TEXT.b, a))
	if _toast_t > 0.0:
		var k := clampf(_toast_t / maxf(0.001, _toast_max), 0.0, 1.0)
		var a := minf(1.0, k * 2.5)
		var w := 440.0
		var rect := Rect2(W * 0.5 - w * 0.5, 178, w, 38)
		draw_style_box(_style(Color(0.05, 0.045, 0.065, 0.92 * a), Color(0.3, 0.27, 0.32, 0.9 * a), 8.0), rect)
		draw_string(_font, Vector2(rect.position.x, rect.position.y + 26), _toast_text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 15, Color(D.C_TEXT.r, D.C_TEXT.g, D.C_TEXT.b, a))


func _draw_modal() -> void:
	if game.paused and not game.won_or_lost():
		draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.02, 0.03, 0.45))
		var p := Rect2(440, 280, 400, 160)
		_panel(p, Color(0.07, 0.062, 0.09, 0.97), D.C_GOLD_DARK, 10.0)
		_text(Vector2(p.position.x, p.position.y + 52), "已暂停", 28, D.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, p.size.x, true)
		_text(Vector2(p.position.x, p.position.y + 80), "P / Esc 继续", 14, D.C_DIM, HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
		_button("resume", Rect2(p.position.x + 110, p.position.y + 100, 180, 44), "继续", true, true)
		return
	if game.won_or_lost():
		draw_rect(Rect2(0, 0, W, H), Color(0.015, 0.015, 0.025, 0.68))
		var p := Rect2(360, 170, 560, 360)
		_panel(p, Color(0.07, 0.062, 0.09, 0.98), D.C_GOLD_DARK if game.state == "won" else Color(0.5, 0.23, 0.2, 0.95), 12.0)
		var title := "隘口守住了" if game.state == "won" else "隘口失守"
		var tcol := D.C_GOLD if game.state == "won" else D.C_RED
		_text(Vector2(p.position.x, p.position.y + 62), title, 34, tcol, HORIZONTAL_ALIGNMENT_CENTER, p.size.x, true)
		var sub := "六波来客尽数退去，灯火未熄。" if game.state == "won" else "熔心巨像踏破了最后的灯。"
		_text(Vector2(p.position.x, p.position.y + 94), sub, 15, D.C_DIM, HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
		var stats := "波次 %d / %d      击杀 %d      漏怪 %d      用时 %s" % [
			game.wave_index + 1, D.WAVES.size(), game.kills, game.leaks_total, _fmt_time(game.elapsed_run)]
		_text(Vector2(p.position.x + 40, p.position.y + 146), stats, 16, D.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, p.size.x - 80)
		var score: int = game.kills * 10 + game.lives * 15 + game.gold
		_text(Vector2(p.position.x + 40, p.position.y + 178), "灯火评分  %d" % score, 20, D.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, true)
		var best := "最佳：第 %d 波" % game.best_wave
		_text(Vector2(p.position.x + 40, p.position.y + 206), best, 13, D.C_DIM)
		_button("restart", Rect2(p.position.x + 170, p.position.y + 250, 220, 52), "再守一次  (R)", true, true)
		_text(Vector2(p.position.x, p.position.y + 336), "金色圆台 + 四种塔 + 索敌策略 = 不同的解", 12, D.C_FAINT, HORIZONTAL_ALIGNMENT_CENTER, p.size.x)


func _draw_flash() -> void:
	if _flash <= 0.0:
		return
	draw_rect(Rect2(0, 0, W, H), Color(0.8, 0.12, 0.08, _flash * 0.36))
