extends Control
# 《星火暖屿》HUD：单 Control + _draw() 自绘（米色纸卡 + 深色胶囊 + 金色高亮 + 大按钮），
# 布局层级参考视频（左上品牌/返回、顶中步骤/进度/时钟、右上 ? 与资源、底部操作卡），
# 文案/配色/版式均为原创。世界内提示（E 键 / 浮漂气泡 … ! / 干草圈）用相机投影到 2D 画。

const GameSim = preload("res://scripts/game_sim.gd")
const SANS := ["PingFang SC", "Hiragino Sans GB", "Heiti SC", "Microsoft YaHei", "Noto Sans CJK SC", "Arial Unicode MS", "sans-serif"]
const SERIF := ["Songti SC", "STSong", "Noto Serif SC", "SimSun", "serif"]

const C_CREAM := Color("f7e8c8")
const C_BROWN := Color("7a4a26")
const C_BROWN_D := Color("5c3418")
const C_DARK := Color("263238")
const C_GOLD := Color("f2b33d")
const C_GOLD_L := Color("ffd76a")
const C_GREEN := Color("7bd389")
const C_GREEN_D := Color("4fae74")
const C_YELLOW := Color("f4c95d")
const C_RED := Color("e5573f")
const C_TEXT := Color("2f2418")
const C_TEXT_L := Color("f6f0e2")
const C_LIME := Color("c9f136")
const C_TEAL := Color("2e8b84")
const C_TRACK := Color("d9c294")
const C_SAFE := Color("8fce6a")
const C_STONE := Color("b6bcc0")
const C_WOOD_C := Color("c98d4f")
const C_STRAW := Color("deb662")
const C_FLAME := Color("f08a2e")
const ROOF_HEX := ["e0863c", "2f93b8", "4fa65b", "e07a8f"]

var sim: RefCounted
var world: Node3D
var cam: Camera3D
var flash := 0.0

var _font: SystemFont
var _font_b: SystemFont
var _font_title: SystemFont
var _sb_cache: Dictionary = {}

# 命中区域（每次 _draw 刷新）
var _reg_backs: Array[Rect2] = []
var _reg_help := Rect2()
var _reg_primary := Rect2()
var _reg_pull_l := Rect2()
var _reg_pull_r := Rect2()
var _reg_palette: Array[Rect2] = []
var _reg_restart := Rect2()
var _reg_has_primary := false
var _reg_has_pull := false
var _reg_has_restart := false
var _has_palette := false


func setup(sim_ref: RefCounted, world_ref: Node3D, cam_ref: Camera3D) -> void:
	sim = sim_ref
	world = world_ref
	cam = cam_ref
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(SANS)
	_font.allow_system_fallback = true
	_font_b = SystemFont.new()
	_font_b.font_names = PackedStringArray(SANS)
	_font_b.font_weight = 700
	_font_b.allow_system_fallback = true
	_font_title = SystemFont.new()
	_font_title.font_names = PackedStringArray(SERIF)
	_font_title.font_weight = 700
	_font_title.allow_system_fallback = true
	position = Vector2.ZERO
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


# ── 绘图基础 ──────────────────────────────────────────────────────
func _sb(color: Color, radius: int, border: Color = Color(0, 0, 0, 0), bw: int = 0) -> StyleBoxFlat:
	var key: String = "%s|%d|%s|%d" % [color.to_html(true), radius, border.to_html(true), bw]
	if _sb_cache.has(key):
		return _sb_cache[key]
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	if bw > 0:
		s.border_color = border
		s.set_border_width_all(bw)
	_sb_cache[key] = s
	return s


func _rr(rect: Rect2, color: Color, radius: int = 12, border: Color = Color(0, 0, 0, 0), bw: int = 0, shadow: bool = true) -> void:
	if shadow:
		draw_style_box(_sb(Color(0.08, 0.06, 0.04, 0.18), radius), Rect2(rect.position + Vector2(0, 4), rect.size))
	draw_style_box(_sb(color, radius, border, bw), rect)


func _font_of(bold: bool, title: bool = false) -> Font:
	if title:
		return _font_title
	return _font_b if bold else _font


func _tw(text: String, size: int, bold: bool = true, title: bool = false) -> float:
	return _font_of(bold, title).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _txt(pos: Vector2, text: String, size: int, color: Color, bold: bool = true, outline: int = 0, outline_color: Color = Color(0.1, 0.08, 0.06, 0.7), title: bool = false) -> void:
	var f: Font = _font_of(bold, title)
	if outline > 0:
		draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, outline_color)
	draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _tc(center: Vector2, text: String, size: int, color: Color, bold: bool = true, outline: int = 0, outline_color: Color = Color(0.1, 0.08, 0.06, 0.7), title: bool = false) -> void:
	var w: float = _tw(text, size, bold, title)
	_txt(Vector2(center.x - w * 0.5, center.y + float(size) * 0.36), text, size, color, bold, outline, outline_color, title)


func _tr(right_x: float, baseline_y: float, text: String, size: int, color: Color, bold: bool = true) -> void:
	_txt(Vector2(right_x - _tw(text, size, bold), baseline_y), text, size, color, bold)


func _pill(x: float, y: float, text: String, size: int, fg: Color, bg: Color, pad_x: float = 14.0, h: float = 32.0, border: Color = Color(0, 0, 0, 0), bw: int = 0, bold: bool = true, radius: int = 10) -> Rect2:
	var w: float = _tw(text, size, bold) + pad_x * 2.0
	var r := Rect2(x, y, w, h)
	_rr(r, bg, radius, border, bw, false)
	_txt(Vector2(x + pad_x, y + h * 0.5 + float(size) * 0.36), text, size, fg, bold)
	return r


func _bar(rect: Rect2, frac: float, fill: Color, radius: int = 7) -> void:
	draw_style_box(_sb(C_TRACK, radius), rect)
	var f: float = clampf(frac, 0.0, 1.0)
	if f > 0.0:
		draw_style_box(_sb(fill, radius), Rect2(rect.position, Vector2(maxf(float(rect.size.y), rect.size.x * f), rect.size.y)))


func _screen_of(world_pos: Vector3) -> Vector2:
	if cam == null:
		return Vector2(-999, -999)
	return cam.unproject_position(world_pos)


# ── 总入口 ────────────────────────────────────────────────────────
func _draw() -> void:
	if sim == null or world == null:
		return
	_reg_backs.clear()
	_reg_has_primary = false
	_reg_has_pull = false
	_reg_has_restart = false
	_has_palette = false
	_reg_palette.clear()
	var m: int = int(sim.mode)

	# 吹散/受伤红色闪屏
	if float(sim.scatter_flash) > 0.0:
		draw_rect(Rect2(0, 0, 1280, 720), Color(1.0, 0.32, 0.18, 0.13 * float(sim.scatter_flash)))
	# 进入小游戏切镜的暖白闪
	if flash > 0.0:
		draw_rect(Rect2(0, 0, 1280, 720), Color(1.0, 0.98, 0.92, 0.45 * flash))

	# 世界锚定提示（在 UI 之下）
	if m == GameSim.Mode.PLAY:
		_draw_world_prompt()
	elif m == GameSim.Mode.FISH:
		_draw_float_bubble()
	elif m == GameSim.Mode.FIRE:
		_draw_fire_ring_hint()

	match m:
		GameSim.Mode.TITLE:
			_draw_title()
		GameSim.Mode.PLAY:
			_draw_play()
		GameSim.Mode.FIRE:
			_draw_fire()
		GameSim.Mode.FISH:
			_draw_fish()
		GameSim.Mode.BUILD:
			_draw_build()
		GameSim.Mode.WIN:
			_draw_win()

	_draw_topbar(m)
	_draw_toast()
	if bool(sim.paused):
		_draw_pause()


func _draw_topbar(m: int) -> void:
	var has_back: bool = m == GameSim.Mode.FIRE or m == GameSim.Mode.FISH or m == GameSim.Mode.BUILD
	var top_y := 14.0
	if has_back:
		var label: String = "← 收竿" if m == GameSim.Mode.FISH else "← 退出"
		var br: Rect2 = _pill(16, 12, label, 16, C_TEXT_L, Color(C_DARK.r, C_DARK.g, C_DARK.b, 0.92), 14, 34, Color(1, 1, 1, 0.12), 1)
		_reg_backs.append(br)
		top_y = 56.0
	# 品牌胶囊
	var ctx: String = _context_label(m)
	var part1: String = "✦ 星火暖屿"
	var part2: String = "  /  " + ctx
	var w0: float = 26.0 + _tw(part1, 15, true) + _tw(part2, 15, false)
	_rr(Rect2(16, top_y, w0, 32), Color(C_DARK.r, C_DARK.g, C_DARK.b, 0.92), 10, Color(1, 1, 1, 0.10), 1, false)
	_txt(Vector2(29, top_y + 22), part1, 15, C_GOLD_L, true)
	_txt(Vector2(29 + _tw(part1, 15, true), top_y + 22), part2, 15, Color("e9e2d2"), false)

	if m == GameSim.Mode.TITLE:
		return

	match m:
		GameSim.Mode.FIRE:
			_draw_step_bar()
		GameSim.Mode.BUILD:
			_draw_build_top()
		_:
			_draw_clock()

	# 右上 ? 按钮
	_reg_help = Rect2(1280 - 16 - 36, 12, 36, 36)
	draw_circle(Vector2(1262, 30), 18.0, Color(C_DARK.r, C_DARK.g, C_DARK.b, 0.92))
	draw_arc(Vector2(1262, 30), 17.0, 0, TAU, 24, Color(1, 1, 1, 0.2), 1.5)
	_tc(Vector2(1262, 29), "?", 20, C_TEXT_L, true)

	if m == GameSim.Mode.PLAY:
		_draw_resource_chips()
	if m == GameSim.Mode.FISH:
		var rr: Rect2 = _pill(1280 - 16 - 108, 12, "收回鱼线", 15, C_TEXT_L, Color(C_DARK.r, C_DARK.g, C_DARK.b, 0.92), 12, 34, Color(1, 1, 1, 0.12), 1)
		_reg_backs.append(rr)


func _context_label(m: int) -> String:
	match m:
		GameSim.Mode.TITLE:
			return "荒岛生火手记"
		GameSim.Mode.PLAY:
			return "岛上漫步"
		GameSim.Mode.FIRE:
			if bool(sim.fire_lit):
				return "生火 · 完成"
			return "生火 · %d/5 %s" % [int(sim.fire_step) + 1, GameSim.FIRE_STEP_NAMES[int(sim.fire_step)]]
		GameSim.Mode.FISH:
			return "岸边垂钓"
		GameSim.Mode.BUILD:
			return "手工搭建 · 木屋"
		GameSim.Mode.WIN:
			return "小岛暖了"
	return ""


func _draw_step_bar() -> void:
	var items: Array = []
	var cur: int = int(sim.fire_step)
	var lit: bool = bool(sim.fire_lit)
	var total_w := 0.0
	for i in 5:
		var done: bool = lit or i < cur
		var txt: String = ("✓ " if done else "%d " % (i + 1)) + str(GameSim.FIRE_STEP_NAMES[i])
		var size: int = 15
		var w: float = _tw(txt, size, true) + 24.0
		items.append({"txt": txt, "w": w, "done": done, "cur": (i == cur and not lit)})
		total_w += w
	total_w += 8.0 * 4.0
	var x: float = 640.0 - total_w * 0.5
	for i in 5:
		var it: Dictionary = items[i]
		var w: float = it["w"]
		var bg: Color = Color(C_DARK.r, C_DARK.g, C_DARK.b, 0.88)
		var fg: Color = Color("cfc9bc")
		var bw := 0
		var bcol := Color(0, 0, 0, 0)
		if it["done"]:
			bg = C_TEAL
			fg = Color("f2fbf5")
		if it["cur"]:
			bg = C_GOLD
			fg = Color("2a2116")
			bcol = Color(1, 1, 1, 0.55)
			bw = 2
		_rr(Rect2(x, 12, w, 32), bg, 12, bcol, bw, false)
		_tc(Vector2(x + w * 0.5, 28), str(it["txt"]), 15, fg, true)
		x += w + 8.0


func _draw_clock() -> void:
	var total: int = 658 + int(float(sim.play_time) / 5.0)
	var hh: int = int(total / 60) % 24
	var mm: int = total % 60
	var txt: String = "%02d:%02d 白天" % [hh, mm]
	var w: float = _tw(txt, 14, true) + 28.0
	_rr(Rect2(640 - w * 0.5, 12, w, 30), Color(C_DARK.r, C_DARK.g, C_DARK.b, 0.88), 10, Color(1, 1, 1, 0.10), 1, false)
	_tc(Vector2(640, 27), txt, 14, C_TEXT_L, true)


func _draw_resource_chips() -> void:
	var labels: Array = [["木", int(sim.wood)], ["石", int(sim.stone)], ["草", int(sim.grass)]]
	var x: float = 1280 - 16 - 46
	for i in range(2, -1, -1):
		var txt: String = "%s %d" % [labels[i][0], labels[i][1]]
		var w: float = _tw(txt, 14, true) + 24.0
		x -= w
		_rr(Rect2(x, 14, w, 30), Color(C_DARK.r, C_DARK.g, C_DARK.b, 0.88), 10, Color(1, 1, 1, 0.10), 1, false)
		_tc(Vector2(x + w * 0.5, 29), txt, 14, C_TEXT_L, true)
		x -= 8.0


# ── 世界投影提示 ──────────────────────────────────────────────────
func _draw_world_prompt() -> void:
	var key: String = str(sim.near_target)
	if key == "":
		return
	var sp: Vector2 = _screen_of(world.get_prompt_world_pos(key))
	if sp.x < -500.0:
		return
	var label: String = "采集"
	if key == "fire":
		label = "生火"
	elif key == "fish":
		label = "钓鱼"
	elif key == "house":
		label = "搭建木屋"
	var cy: float = sp.y + 4.0 * sin(float(sim.time) * 4.0)
	draw_circle(Vector2(sp.x - 28, cy), 18.0, Color(C_DARK.r, C_DARK.g, C_DARK.b, 0.94))
	draw_arc(Vector2(sp.x - 28, cy), 18.0, 0, TAU, 24, C_GOLD_L, 2.5)
	_tc(Vector2(sp.x - 28, cy - 1), "E", 18, C_GOLD_L, true)
	var tw: float = _tw(label, 17, true)
	var r := Rect2(sp.x - 6, cy - 17, tw + 28, 34)
	_rr(r, Color(C_DARK.r, C_DARK.g, C_DARK.b, 0.94), 10, Color(1, 1, 1, 0.14), 1, false)
	_txt(Vector2(r.position.x + 14, cy + 6), label, 17, C_TEXT_L, true)


func _draw_fire_ring_hint() -> void:
	var step: int = int(sim.fire_step)
	if bool(sim.fire_lit):
		return
	if step == 3 and not bool(sim.spark_in_tinder):
		var sp: Vector2 = _screen_of(world.get_tinder_world_pos())
		var r: float = 58.0 + 5.0 * sin(float(sim.time) * 5.0)
		draw_arc(sp, r, 0, TAU, 36, Color(1, 1, 1, 0.85), 3.0)
		draw_arc(sp, r + 8.0, 0, TAU, 36, Color(1, 0.9, 0.5, 0.35), 2.0)
	elif step == 4:
		var sp2: Vector2 = _screen_of(world.get_ring_world_pos())
		var r2: float = 78.0 + 6.0 * sin(float(sim.time) * 5.0)
		draw_arc(sp2, r2, 0, TAU, 40, Color(1.0, 0.92, 0.55, 0.9), 3.5)


func _draw_float_bubble() -> void:
	var st: int = int(sim.fish_state)
	var sp: Vector2 = _screen_of(world.get_float_world_pos())
	if sp.x < -500.0:
		return
	if st == 1:
		var c := Vector2(sp.x, sp.y - 46.0)
		_rr(Rect2(c.x - 30, c.y - 20, 60, 40), Color(0.16, 0.22, 0.26, 0.92), 16, Color(1, 1, 1, 0.25), 2, false)
		for i in 3:
			draw_circle(Vector2(c.x - 14 + 14 * i, c.y), 4.0, Color(0.95, 0.95, 0.9))
		draw_arc(sp, 40.0, 0, TAU, 32, Color(1, 1, 1, 0.35), 2.0)
	elif st == 2:
		var ring_r: float = 34.0 + 4.0 * sin(float(sim.time) * 16.0)
		draw_arc(sp, ring_r, 0, TAU, 36, Color(1, 1, 1, 0.95), 3.5)
		draw_circle(Vector2(sp.x, sp.y - 50.0), 21.0, C_RED)
		_tc(Vector2(sp.x, sp.y - 51.0), "!", 30, Color.WHITE, true)
	elif st == 3:
		draw_arc(sp, 26.0, 0, TAU, 28, Color(1, 1, 1, 0.75), 3.0)


# ── TITLE ─────────────────────────────────────────────────────────
func _draw_title() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.04, 0.12, 0.16, 0.14))
	draw_rect(Rect2(0, 0, 1280, 140), Color(0.04, 0.10, 0.13, 0.34))
	draw_rect(Rect2(0, 520, 1280, 200), Color(0.04, 0.10, 0.13, 0.42))
	_tc(Vector2(640, 196), "星火暖屿", 104, Color("fff6dd"), true, 14, Color(0.13, 0.08, 0.03, 0.82), true)
	_tc(Vector2(640, 284), "荒 岛 生 火 手 记", 30, C_GOLD_L, true, 8, Color(0.13, 0.08, 0.03, 0.82))
	draw_style_box(_sb(C_GOLD, 3), Rect2(640 - 110, 302, 220, 5))
	_tc(Vector2(640, 344), "原创程序化 3D 复刻 · 钻木取火 / 岸边垂钓 / 81 件木屋", 18, Color("f0e6cf"), false, 6, Color(0.1, 0.07, 0.03, 0.82))
	var a: float = 0.62 + 0.38 * sin(float(sim.time) * 3.2)
	_tc(Vector2(640, 470), "点击 或 按 空格 上岛", 30, Color(1.0, 0.93, 0.66, a), true, 10, Color(0.1, 0.07, 0.03, 0.88))
	_tc(Vector2(640, 664), "WASD 移动 · E 互动 · 空格 / 点击 主操作 · A / D 交替拉弓 · Esc 暂停 · R 重开", 17, Color("e9e2d2"), false, 6, Color(0.08, 0.06, 0.03, 0.82))
	_tc(Vector2(640, 694), "原创名称 / 程序化美术 / 代码合成音效 · 无外部素材", 14, Color("cfc7b4"), false, 5, Color(0.08, 0.06, 0.03, 0.82))


# ── PLAY ──────────────────────────────────────────────────────────
func _draw_play() -> void:
	var card := Rect2(380, 576, 520, 128)
	_rr(card, C_CREAM, 20, C_BROWN, 3, true)
	var x: float = card.position.x + 24
	var y: float = card.position.y
	_txt(Vector2(x, y + 28), "活动任务", 17, C_BROWN_D, true)
	_tr(card.position.x + card.size.x - 24, y + 28, "已完成 %d / 3 · 靠近圆环按 E" % int(sim.tasks_count()), 14, C_BROWN_D, true)
	var tasks: Array = [["生一堆篝火", bool(sim.tasks_done["fire"])], ["钓一条鱼", bool(sim.tasks_done["fish"])], ["盖一间木屋", bool(sim.tasks_done["house"])]]
	for i in 3:
		var yy: float = y + 58.0 + 26.0 * i
		draw_circle(Vector2(x + 10, yy - 6), 9.0, C_GREEN_D if tasks[i][1] else C_TRACK)
		if tasks[i][1]:
			draw_line(Vector2(x + 5, yy - 6), Vector2(x + 9, yy - 2), Color.WHITE, 2.6)
			draw_line(Vector2(x + 9, yy - 2), Vector2(x + 15, yy - 11), Color.WHITE, 2.6)
		else:
			draw_arc(Vector2(x + 10, yy - 6), 8.0, 0, TAU, 18, C_BROWN, 2.0)
		_txt(Vector2(x + 28, yy), str(tasks[i][0]), 17, C_TEXT, true)


# ── FIRE ──────────────────────────────────────────────────────────
func _text_progress(x: float, base_y: float, right: float, title: String, frac: float, fill: Color, title_size: int = 17) -> void:
	_txt(Vector2(x, base_y), title, title_size, C_TEXT, true)
	var bar_x: float = x + _tw(title, title_size, true) + 12.0
	_bar(Rect2(bar_x, base_y - 13, right - bar_x - 54, 14), frac, fill)
	_tr(right, base_y, "%d%%" % int(round(clampf(frac, 0.0, 1.0) * 100.0)), 17, C_BROWN_D, true)


func _draw_big_pct(frac: float) -> void:
	var f: float = clampf(frac, 0.0, 1.0)
	var pct_txt: String = "%d%%" % int(round(f * 100.0))
	if f >= 0.999:
		pct_txt = "100%"
	var cx := 1150.0
	var y := 438.0
	_txt(Vector2(cx - _tw(pct_txt, 84, true) * 0.5, y), pct_txt, 84, C_LIME, true, 10, Color(0.1, 0.16, 0.06, 0.78))
	draw_style_box(_sb(C_LIME, 4), Rect2(cx - 64, y + 12, 128, 9))


func _draw_fire() -> void:
	var step: int = int(sim.fire_step)
	if bool(sim.fire_lit):
		var rc := Rect2(640 - 230, 604, 460, 56)
		_rr(rc, C_CREAM, 18, C_BROWN, 3, true)
		_tc(Vector2(640, rc.position.y + 28), "篝火点燃了 · 火苗引燃了木柴", 20, C_TEXT, true)
		return

	var card := Rect2(332, 592, 616, 112)
	_rr(card, C_CREAM, 20, C_BROWN, 3, true)
	var x: float = card.position.x + 22
	var y: float = card.position.y
	var text_right: float = card.position.x + card.size.x - 118

	# 右按钮（随状态换文案/颜色）
	var btn_label := ""
	var btn_color: Color = C_GREEN
	match step:
		0:
			btn_label = "按住"
		1:
			btn_label = "绑绳"
		2:
			btn_label = ""
		3:
			if not bool(sim.spark_in_tinder):
				btn_label = "放火星"
			elif bool(sim.blowing):
				btn_label = "松手换气"
				btn_color = C_YELLOW
			else:
				btn_label = "吹气"
		4:
			btn_label = "引火"
	if btn_label != "":
		var br := Rect2(card.position.x + card.size.x - 106, y + 20, 88, 72)
		_rr(br, btn_color, 18, btn_color.darkened(0.28), 2, false)
		var bs: int = 19 if btn_label.length() <= 2 else 15
		_tc(Vector2(br.position.x + 44, br.position.y + 35), btn_label, bs, Color("213a2a"), true)
		_reg_primary = br
		_reg_has_primary = true

	match step:
		0:
			_text_progress(x, y + 30, text_right, "开木孔", float(sim.hole), C_GOLD)
			_txt(Vector2(x, y + 72), "按住 空格 / 点击：围着钻尖刻深木孔", 16, C_TEXT, false)
			_txt(Vector2(x, y + 96), "松手会停下（已刻的深度保留）", 13, C_BROWN, false)
		1:
			_txt(Vector2(x, y + 32), "绑绳", 20, C_TEXT, true)
			_txt(Vector2(x, y + 68), "按 空格 / 点击：把弓弦绕紧木杆", 16, C_TEXT, false)
			_txt(Vector2(x, y + 94), "绕紧后就能开始拉弓钻木", 13, C_BROWN, false)
		2:
			_text_progress(x, y + 30, text_right, "摩擦生热", float(sim.bow_heat), C_GOLD)
			var k1 := Rect2(text_right - 100, y + 56, 44, 36)
			var k2 := Rect2(text_right - 48, y + 56, 44, 36)
			var hot: bool = float(sim.bow_flash) > 0.0
			_rr(k1, C_DARK if not hot else C_TEAL, 10, Color(1, 1, 1, 0.22), 1, false)
			_rr(k2, C_DARK, 10, Color(1, 1, 1, 0.22), 1, false)
			_tc(Vector2(k1.position.x + 22, k1.position.y + 18), "A", 18, C_GOLD_L, true)
			_tc(Vector2(k2.position.x + 22, k2.position.y + 18), "D", 18, C_GOLD_L, true)
			_reg_pull_l = k1
			_reg_pull_r = k2
			_reg_has_pull = true
			_txt(Vector2(x, y + 70), "左右交替按 A / D 拉动弓杆", 16, C_TEXT, false)
			_txt(Vector2(x, y + 94), "同一方向连按不加温 · 停手会回落", 13, C_BROWN, false)
		3:
			if not bool(sim.spark_in_tinder):
				_txt(Vector2(x, y + 34), "一颗火星", 20, C_TEXT, true)
				_txt(Vector2(x, y + 70), "点一下火星 / 干草窝：把火星移到干草里", 16, C_TEXT, false)
				_txt(Vector2(x, y + 96), "只给了你一颗火星，要护好", 13, C_BROWN, false)
			else:
				_text_progress(x, y + 28, text_right, "吹燃细柴", float(sim.heat), C_FLAME)
				_txt(Vector2(x, y + 58), "风力", 14, C_BROWN_D, true)
				var wr := Rect2(x + 40, y + 44, 250, 14)
				draw_style_box(_sb(C_TRACK, 7), wr)
				var sx0: float = wr.position.x + wr.size.x * GameSim.WIND_SAFE_MIN
				var sx1: float = wr.position.x + wr.size.x * GameSim.WIND_OVER
				draw_style_box(_sb(C_SAFE, 4), Rect2(sx0, wr.position.y + 2, sx1 - sx0, wr.size.y - 4))
				draw_style_box(_sb(Color(0.88, 0.36, 0.28, 0.88), 4), Rect2(sx1, wr.position.y + 2, wr.position.x + wr.size.x - sx1, wr.size.y - 4))
				var mx: float = wr.position.x + wr.size.x * clampf(float(sim.wind), 0.0, 1.0)
				draw_style_box(_sb(Color(1, 1, 1), 6, Color(0.25, 0.18, 0.1, 0.75), 2), Rect2(mx - 7, wr.position.y - 5, 14, wr.size.y + 10))
				_txt(Vector2(x, y + 88), sim.fire_body_text(), 16, C_TEXT, false)
				_draw_big_pct(float(sim.heat))
		4:
			_txt(Vector2(x, y + 34), "引火", 20, C_TEXT, true)
			_txt(Vector2(x, y + 70), "按 空格 / E：把燃起的干草放进石圈柴堆", 16, C_TEXT, false)
			_txt(Vector2(x, y + 96), "火种进柴堆，篝火就点着了", 13, C_BROWN, false)


# ── FISH ──────────────────────────────────────────────────────────
func _draw_fish() -> void:
	var card := Rect2(332, 592, 616, 112)
	_rr(card, C_CREAM, 20, C_BROWN, 3, true)
	var x: float = card.position.x + 22
	var y: float = card.position.y
	var right: float = card.position.x + card.size.x - 118
	var st: int = int(sim.fish_state)

	var label := "提竿"
	var col: Color = C_GREEN
	if st == 2:
		label = "收竿！"
		col = C_YELLOW
	elif st == 3:
		label = "按住收线"
	elif st == 4:
		label = "已钓到"
	var br := Rect2(card.position.x + card.size.x - 106, y + 20, 88, 72)
	_rr(br, col, 18, col.darkened(0.28), 2, false)
	_tc(Vector2(br.position.x + 44, br.position.y + 35), label, 19 if label.length() <= 2 else 15, Color("213a2a"), true)
	_reg_primary = br
	_reg_has_primary = true

	_txt(Vector2(x, y + 30), "鱼线张力", 17, C_TEXT, true)
	_tr(right, y + 30, "%d%%   余距 %.1f m" % [int(round(clampf(float(sim.tension), 0.0, 1.0) * 100.0)), float(sim.distance)], 16, C_BROWN_D, true)
	var tr := Rect2(x, y + 42, right - x, 14)
	draw_style_box(_sb(C_TRACK, 7), tr)
	draw_style_box(_sb(Color(0.56, 0.81, 0.42), 4), Rect2(tr.position.x + 2, tr.position.y + 2, (tr.size.x - 4) * 0.72, tr.size.y - 4))
	draw_style_box(_sb(Color(0.95, 0.76, 0.36), 4), Rect2(tr.position.x + 2 + (tr.size.x - 4) * 0.72, tr.position.y + 2, (tr.size.x - 4) * 0.17, tr.size.y - 4))
	draw_style_box(_sb(Color(0.88, 0.36, 0.28, 0.88), 4), Rect2(tr.position.x + 2 + (tr.size.x - 4) * 0.89, tr.position.y + 2, (tr.size.x - 4) * 0.11, tr.size.y - 4))
	var mx: float = tr.position.x + tr.size.x * clampf(float(sim.tension), 0.0, 1.0)
	draw_style_box(_sb(Color(1, 1, 1), 6, Color(0.25, 0.18, 0.1, 0.75), 2), Rect2(mx - 7, tr.position.y - 5, 14, tr.size.y + 10))
	_txt(Vector2(x, y + 84), sim.fish_hint(), 16, C_TEXT, false)
	_tr(right, y + 84, "浮漂 · " + sim.fish_phase_label(), 13, C_BROWN, true)


# ── BUILD ─────────────────────────────────────────────────────────
func _draw_build_top() -> void:
	var count: int = int(sim.build_count)
	var main_txt: String
	if count >= 81:
		main_txt = "81 / 81   落成"
	else:
		main_txt = "%d / 81   %s" % [count, sim.build_stage_name()]
	var w := 300.0
	var r := Rect2(640 - w * 0.5, 10, w, 52)
	_rr(r, Color(C_DARK.r, C_DARK.g, C_DARK.b, 0.92), 14, Color(1, 1, 1, 0.12), 1, false)
	_tc(Vector2(640, 30), main_txt, 17, C_TEXT_L, true)
	var tr := Rect2(r.position.x + 18, r.position.y + 39, w - 36, 6)
	draw_style_box(_sb(Color(1, 1, 1, 0.14), 3), tr)
	if count > 0:
		draw_style_box(_sb(C_GOLD, 3), Rect2(tr.position.x, tr.position.y, maxf(6.0, tr.size.x * float(mini(count, 81)) / 81.0), tr.size.y))


func _draw_build() -> void:
	# 左：屋顶色板（4 色）
	var px := 16.0
	var py := 236.0
	_rr(Rect2(px, py, 74, 196), Color(C_DARK.r, C_DARK.g, C_DARK.b, 0.90), 16, Color(1, 1, 1, 0.12), 1, false)
	_tc(Vector2(px + 37, py + 22), "屋顶", 15, C_GOLD_L, true)
	_has_palette = true
	for i in 4:
		var c := Vector2(px + 37, py + 54 + 34 * i)
		var col := Color(ROOF_HEX[i])
		draw_circle(c, 12.0, col)
		if i == int(sim.roof_color):
			draw_arc(c, 15.5, 0, TAU, 24, Color(1, 1, 1, 0.95), 3.0)
		_reg_palette.append(Rect2(c.x - 17, c.y - 17, 34, 34))

	# 底部：提示胶囊 + 3 张材料卡
	var hint_txt: String = sim.build_hint()
	if int(sim.build_count) < GameSim.BUILD_TOTAL:
		hint_txt = "按住 空格 / 点击 连续安放 · 本层余 %d 件" % (int(sim.build_stage_range().y) - int(sim.build_count))
	var hw: float = _tw(hint_txt, 15, true) + 32.0
	_rr(Rect2(640 - hw * 0.5, 574, hw, 34), Color(C_DARK.r, C_DARK.g, C_DARK.b, 0.90), 10, Color(1, 1, 1, 0.12), 1, false)
	_tc(Vector2(640, 591), hint_txt, 15, C_TEXT_L, true)

	var kit: Dictionary = sim.kit_remaining()
	var names: Array = ["木构件", "石块", "草绳"]
	var counts: Array = [int(kit["wood"]), int(kit["stone"]), int(kit["rope"])]
	var cols: Array[Color] = [C_WOOD_C, C_STONE, C_STRAW]
	var icons: Array = ["木", "石", "绳"]
	for i in 3:
		var r := Rect2(374 + 180 * i, 618, 172, 66)
		_rr(r, C_CREAM, 16, C_BROWN, 3, true)
		draw_circle(Vector2(r.position.x + 34, r.position.y + 33), 19.0, cols[i])
		_tc(Vector2(r.position.x + 34, r.position.y + 32), str(icons[i]), 17, Color("2f2418"), true)
		_txt(Vector2(r.position.x + 62, r.position.y + 30), str(names[i]), 17, C_TEXT, true)
		_txt(Vector2(r.position.x + 62, r.position.y + 52), "余 %d 件" % int(counts[i]), 14, C_BROWN_D, false)


# ── WIN ───────────────────────────────────────────────────────────
func _draw_win() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.04, 0.09, 0.11, 0.40))
	var r := Rect2(682, 150, 560, 432)
	_rr(r, C_CREAM, 26, C_BROWN, 4, true)
	_tc(Vector2(962, 208), "小岛暖起来了！", 44, C_TEXT, true, 0, Color(), true)
	_tc(Vector2(962, 250), "篝火 · 鱼汤 · 木屋，荒岛的一天圆满了", 17, C_BROWN_D, false)
	var tasks: Array = [["生一堆篝火", bool(sim.tasks_done["fire"])], ["钓一条鱼", bool(sim.tasks_done["fish"])], ["盖一间木屋", bool(sim.tasks_done["house"])]]
	for i in 3:
		var yy := 302.0 + 34.0 * i
		draw_circle(Vector2(738, yy), 12.0, C_GREEN_D if tasks[i][1] else C_TRACK)
		if tasks[i][1]:
			draw_line(Vector2(732, yy), Vector2(737, yy + 5), Color.WHITE, 3.0)
			draw_line(Vector2(737, yy + 5), Vector2(745, yy - 5), Color.WHITE, 3.0)
		_txt(Vector2(762, yy + 7), str(tasks[i][0]), 20, C_TEXT, true)
	var mm: int = int(float(sim.win_time) / 60.0)
	var ss: int = int(float(sim.win_time)) % 60
	_tc(Vector2(962, 432), "用时 %02d:%02d    得分 %d" % [mm, ss, int(sim.score)], 24, C_BROWN_D, true)
	_tc(Vector2(962, 462), "钓鱼 %d 次 · 吹散 %d 次 · 早提竿 %d 次 · 断线/跑鱼 %d 次" % [int(sim.fish_catches), int(sim.scatter_count), int(sim.fish_early), int(sim.fish_escapes)], 13, C_BROWN_D, false)
	var br := Rect2(962 - 118, 492, 236, 52)
	_rr(br, C_GREEN_D, 16, C_GREEN_D.darkened(0.28), 2, false)
	_tc(Vector2(962, 518), "再来一局  (R)", 22, Color("f7fbf0"), true)
	_reg_restart = br
	_reg_has_restart = true


# ── Toast / Pause ─────────────────────────────────────────────────
func _draw_toast() -> void:
	if float(sim.toast_t) <= 0.0 or str(sim.toast) == "":
		return
	var a: float = clampf(float(sim.toast_t) / 0.35, 0.0, 1.0)
	var txt: String = str(sim.toast)
	var w: float = _tw(txt, 18, true) + 44.0
	_rr(Rect2(640 - w * 0.5, 78, w, 40), Color(0.12, 0.15, 0.17, 0.86 * a), 14, Color(1, 0.86, 0.45, 0.5 * a), 2, false)
	_tc(Vector2(640, 98), txt, 18, Color(1, 0.95, 0.82, a), true)


func _draw_pause() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.03, 0.07, 0.09, 0.62))
	var r := Rect2(200, 84, 880, 552)
	_rr(r, C_CREAM, 26, C_BROWN, 4, true)
	_tc(Vector2(640, 134), "暂停 · 操作与手感参数", 34, C_TEXT, true)
	draw_line(Vector2(240, 162), Vector2(1040, 162), C_BROWN, 2.0)
	_txt(Vector2(240, 198), "操作", 20, C_BROWN_D, true)
	var ops: Array = [
		["W A S D / 方向键", "岛上移动"],
		["E", "互动：生火 / 钓鱼 / 搭木屋 / 采集"],
		["空格 · E · 点击", "主操作：按住吹气 / 收线 / 安放"],
		["A / D 交替", "步骤 3 拉弓（需左右交替）"],
		["Esc", "退出小游戏 / 暂停 / 继续"],
		["R", "结算或暂停时重开一局"],
		["1–4 / 点色板", "搭木屋时切换屋顶颜色"],
	]
	for i in ops.size():
		var yy := 236.0 + 32.0 * i
		_txt(Vector2(240, yy), str(ops[i][0]), 16, C_TEXT, true)
		_txt(Vector2(406, yy), str(ops[i][1]), 15, C_BROWN_D, false)
	_txt(Vector2(676, 198), "核心手感参数", 20, C_BROWN_D, true)
	var prm: Array = [
		"吹火：风力 +0.85/s · 松开 −1.35/s",
		"　　　安全区 0.25–0.86 · 加热 +0.516/s",
		"　　　过猛 0.10s → 吹散 ×0.165（下限 6%）",
		"钓鱼：试探 0.50s → 咬钩窗 1.10s",
		"　　　余距 3.6 m · 张力 ≥0.95 断线",
		"　　　收线 4.0 m/s · 松手 −0.65/s",
		"木屋：81 件 / 6 阶段 · 木 75 石 5 绳 1",
		"　　　按住 0.024 s/件（约 1.94 s 落成）",
		"取火：开木孔 2.2/s · 拉弓 +0.135/次（8 次）",
	]
	for i in prm.size():
		var yy2 := 236.0 + 29.0 * i
		_txt(Vector2(676, yy2), str(prm[i]), 14, C_TEXT, false)
	_tc(Vector2(640, 604), "点 ? 或按 Esc 继续", 16, C_BROWN_D, true)


# ── 命中测试 ──────────────────────────────────────────────────────
func hit_test(p: Vector2) -> String:
	for r in _reg_backs:
		if r.has_point(p):
			return "back"
	if _reg_help.has_point(p):
		return "help"
	if _reg_has_restart and _reg_restart.has_point(p):
		return "restart"
	if _reg_has_primary and _reg_primary.has_point(p):
		return "primary"
	if _reg_has_pull:
		if _reg_pull_l.has_point(p):
			return "pull_left"
		if _reg_pull_r.has_point(p):
			return "pull_right"
	if _has_palette:
		for i in _reg_palette.size():
			if _reg_palette[i].has_point(p):
				return "palette:%d" % i
	return ""

