class_name SideHud
extends Control

# 中文 HUD：血条 / 能量条（奥义就绪）/ 连击计数 / 区域横幅 / 按键提示 / 击破计数 / 伤害数字 / 全屏闪白 / 暗场。
# 1280×720 逻辑坐标，CanvasLayer 独立于相机（不随震屏抖动）。

const W := 1280.0
const H := 720.0

var game: SideGame
var font: SystemFont
var font_bold: SystemFont
var time: float = 0.0
var flash: float = 0.0
var hurt: float = 0.0
var combo_pop: float = 0.0
var banner_t: float = 0.0
var banner_name: String = ""
var banner_sub: String = ""
var banner_dur: float = 2.4
var show_help: bool = true
var _last_combo: int = 0
var _sb_panel: StyleBoxFlat
var _sb_bar_bg: StyleBoxFlat
var _sb_fill: StyleBoxFlat
var _sb_pill: StyleBoxFlat


func _ready() -> void:
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = SystemFont.new()
	font.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB", "Noto Sans CJK SC", "Microsoft YaHei", "sans-serif"])
	font.font_weight = 500
	font_bold = SystemFont.new()
	font_bold.font_names = font.font_names
	font_bold.font_weight = 800
	_sb_panel = StyleBoxFlat.new()
	_sb_panel.bg_color = Color(0.04, 0.04, 0.09, 0.62)
	_sb_panel.set_corner_radius_all(12)
	_sb_panel.set_border_width_all(1)
	_sb_panel.border_color = Color(1, 1, 1, 0.14)
	_sb_bar_bg = StyleBoxFlat.new()
	_sb_bar_bg.bg_color = Color(0.05, 0.05, 0.10, 0.78)
	_sb_bar_bg.set_corner_radius_all(6)
	_sb_bar_bg.set_border_width_all(2)
	_sb_bar_bg.border_color = Color(1, 1, 1, 0.18)
	_sb_fill = StyleBoxFlat.new()
	_sb_fill.set_corner_radius_all(4)
	_sb_pill = StyleBoxFlat.new()
	_sb_pill.bg_color = Color(0.08, 0.07, 0.14, 0.72)
	_sb_pill.set_corner_radius_all(14)
	_sb_pill.set_border_width_all(1)
	_sb_pill.border_color = Color(1.0, 0.78, 0.42, 0.55)


func show_banner(name_text: String, sub_text: String) -> void:
	banner_name = name_text
	banner_sub = sub_text
	banner_t = banner_dur


func advance(dt: float) -> void:
	time += dt
	flash = maxf(flash - dt * 3.0, 0.0)
	hurt = maxf(hurt - dt * 1.6, 0.0)
	combo_pop = maxf(combo_pop - dt * 4.0, 0.0)
	banner_t = maxf(banner_t - dt, 0.0)
	if game != null:
		if game.combo != _last_combo:
			if game.combo > _last_combo:
				combo_pop = 1.0
			_last_combo = game.combo
	queue_redraw()


func _txt(fnt: Font, pos: Vector2, text: String, sz: int, col: Color, outline: int = 4) -> void:
	if outline > 0:
		draw_string_outline(fnt, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, outline, Color(0.02, 0.02, 0.05, 0.82))
	draw_string(fnt, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func _txt_c(fnt: Font, cx: float, baseline: float, text: String, sz: int, col: Color, outline: int = 4) -> void:
	var w: float = fnt.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	_txt(fnt, Vector2(cx - w * 0.5, baseline), text, sz, col, outline)


func _txt_r(fnt: Font, rx: float, baseline: float, text: String, sz: int, col: Color, outline: int = 4) -> void:
	var w: float = fnt.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	_txt(fnt, Vector2(rx - w, baseline), text, sz, col, outline)


func _draw() -> void:
	if game == null:
		return
	var p: SidePlayer = game.player
	# ---- 全屏叠加 ----
	if game.ult_dim > 0.001:
		draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.01, 0.05, 0.44 * game.ult_dim))
	if hurt > 0.001:
		draw_rect(Rect2(0, 0, W, H), Color(0.75, 0.10, 0.14, 0.13 * hurt))
		draw_rect(Rect2(0, 0, W, 26.0), Color(0.8, 0.12, 0.14, 0.30 * hurt))
		draw_rect(Rect2(0, H - 26.0, W, 26.0), Color(0.8, 0.12, 0.14, 0.30 * hurt))
	if flash > 0.001:
		draw_rect(Rect2(0, 0, W, H), Color(1.0, 0.97, 0.92, minf(flash, 0.55)))

	# ---- 左上：角色 / 血条 / 能量 ----
	_txt(font_bold, Vector2(36, 46), "绯影", 26, Color(0.98, 0.97, 0.95))
	_txt(font, Vector2(104, 45), "赤绫剑客", 15, Color(0.94, 0.78, 0.48, 0.9))
	var hp_ratio: float = clampf(p.hp / SideData.P_MAX_HP, 0.0, 1.0)
	draw_style_box(_sb_bar_bg, Rect2(34, 56, 284, 20))
	_sb_fill.bg_color = Color(1.0, 0.34, 0.42, 0.95) if hp_ratio > 0.3 else Color(1.0, 0.24, 0.28, 0.98)
	if hp_ratio > 0.005:
		draw_style_box(_sb_fill, Rect2(37, 59, maxf(4.0, 278.0 * hp_ratio), 14))
	draw_rect(Rect2(40, 60.5, maxf(0.0, 272.0 * hp_ratio), 2.6), Color(1, 1, 1, 0.22))
	_txt_r(font, 316, 72, "%d / %d" % [int(ceil(p.hp)), int(SideData.P_MAX_HP)], 13, Color(0.96, 0.95, 0.98))
	# 能量条
	var e_ratio: float = clampf(game.energy / SideData.P_ENERGY_MAX, 0.0, 1.0)
	var full: bool = e_ratio >= 0.999
	draw_style_box(_sb_bar_bg, Rect2(34, 82, 240, 14))
	if e_ratio > 0.005:
		_sb_fill.bg_color = Color(0.56, 0.93, 1.0, 0.95) if not full else Color(1.0, 0.82, 0.46, 0.98) \
			.lerp(Color(1, 1, 1, 0.98), 0.5 + 0.5 * sin(time * 8.0))
		_sb_fill.set_corner_radius_all(4)
		draw_style_box(_sb_fill, Rect2(37, 85, maxf(4.0, 234.0 * e_ratio), 8))
	if full:
		_txt(font_bold, Vector2(286, 96), "奥义就绪 [I]", 15, Color(1.0, 0.86, 0.5, 0.75 + 0.25 * sin(time * 7.0)))
	else:
		_txt(font, Vector2(286, 94), "能量 %d" % int(game.energy), 13, Color(0.72, 0.90, 0.98, 0.85))

	# ---- 右上：连击 / 自动演示 ----
	if game.autopilot_on:
		draw_style_box(_sb_pill, Rect2(1080, 26, 164, 30))
		_txt_c(font_bold, 1162, 47, "自动演示 · Tab", 15, Color(1.0, 0.86, 0.56))
	if game.combo >= 2:
		var pop: float = combo_pop * combo_pop
		var sz: int = 54 + int(pop * 14.0)
		var col: Color = Color(1.0, 0.93, 0.72).lerp(Color(1.0, 0.70, 0.36), clampf(float(game.combo) / 20.0, 0.0, 1.0))
		_txt_r(font_bold, 1228, 106, str(game.combo), sz, col, 6)
		_txt_r(font_bold, 1244, 132, "连击", 20, Color(1.0, 0.88, 0.66))
		_txt_r(font, 1244, 154, "最高 x %d" % game.max_combo, 13, Color(0.9, 0.88, 0.9, 0.8))

	# ---- 顶部中央：区域横幅 ----
	if banner_t > 0.001 and banner_name != "":
		var elapsed: float = banner_dur - banner_t
		var a_in: float = clampf(elapsed / 0.25, 0.0, 1.0)
		var a_out: float = clampf(banner_t / 0.5, 0.0, 1.0)
		var a: float = a_in * a_out
		draw_rect(Rect2(0, 74, W, 96), Color(0.03, 0.03, 0.07, 0.30 * a))
		draw_line(Vector2(380, 78), Vector2(900, 78), Color(1.0, 0.82, 0.5, 0.45 * a), 1.6, true)
		draw_line(Vector2(380, 166), Vector2(900, 166), Color(1.0, 0.82, 0.5, 0.45 * a), 1.6, true)
		_txt_c(font_bold, 640, 128, banner_name, 42, Color(1.0, 0.96, 0.88, a), 5)
		_txt_c(font, 640, 156, banner_sub, 17, Color(0.95, 0.86, 0.72, a * 0.92), 3)

	# ---- 左下：按键提示 ----
	if show_help:
		draw_style_box(_sb_panel, Rect2(30, 632, 620, 64))
		_txt(font, Vector2(46, 658), "A/D 移动 · Space 跳跃 · J 轻击四连 · L 重击/下劈 · K 冲刺(无敌帧)", 14, Color(0.93, 0.93, 0.97), 3)
		_txt(font, Vector2(46, 684), "I 奥义(能量满) · Tab 自动演示 · R 重置 · P 暂停 · H 隐藏提示", 14, Color(0.93, 0.93, 0.97), 3)

	# ---- 右下：击破 / 用时 ----
	var alive_kills: int = game.kills
	var total: int = game.total_enemies
	_txt_r(font_bold, 1248, 660, "击破 %d / %d" % [alive_kills, total], 19, Color(0.98, 0.95, 0.9))
	var secs: int = int(game.game_time)
	_txt_r(font, 1248, 686, "最高连击 x%d  ·  %02d:%02d" % [game.max_combo, secs / 60, secs % 60], 14, Color(0.86, 0.86, 0.92, 0.85))

	# ---- 伤害数字 ----
	for n in game.fx.numbers:
		var age: float = float(n["age"])
		var life: float = float(n["life"])
		var p2: float = clampf(age / life, 0.0, 1.0)
		var alpha: float = 1.0 if p2 < 0.6 else (1.0 - p2) / 0.4
		var sp: Vector2 = game.world_to_screen(Vector2(n["pos"]))
		var sz2: int = int(float(n["size"]) * (1.0 + 0.45 * maxf(0.0, 1.0 - age / 0.12)))
		var col2: Color = n["color"]
		col2.a = alpha
		_txt_c(font_bold, sp.x, sp.y, str(n["text"]), sz2, col2, 5)

	# ---- 暂停 / 死亡 ----
	if game.paused:
		draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.02, 0.05, 0.58))
		_txt_c(font_bold, 640, 340, "暂 停", 56, Color(0.98, 0.96, 0.92), 6)
		_txt_c(font, 640, 390, "P 继续  ·  R 重置关卡  ·  Tab 自动演示", 20, Color(0.9, 0.86, 0.8), 4)
	elif p.state == SidePlayer.State.DEAD:
		_txt_c(font_bold, 640, 330, "重整旗鼓…", 44, Color(1.0, 0.86, 0.82, 0.7 + 0.3 * sin(time * 6.0)), 6)
		_txt_c(font, 640, 370, "即将在起点复苏", 18, Color(0.95, 0.88, 0.86, 0.8), 4)


