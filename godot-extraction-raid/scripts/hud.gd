extends Node2D
## 行动 HUD：任务/计时/小地图/生命与凝胶/弹药与冲刺/交互提示/播报/受击红边。
## 15–20 Hz 重绘以压低 draw calls；准星由独立 Crosshair 每帧绘制。

const UI = preload("res://scripts/ui_theme.gd")
const ItemsScript = preload("res://scripts/items.gd")
const ItemArt = preload("res://scripts/item_art.gd")
const MapScript = preload("res://scripts/station_map.gd")

var player = null
var rules = null
var inventory = null
var enemies: Array = []
var chests: Array = []
var extraction = null
var kills := 0
var chests_opened := 0
var zone_name := ""
var prompt_text := ""
var prompt_ratio := -1.0
var prompt_hint := ""
var announce_text := ""
var announce_color := UI.MINT
var announce_time := 0.0
var announce_max := 3.0
var hurt_flash := 0.0
var flash_on := true
var stealth_exposure := 0.0
var stealth_seen := false
var debug_mode := 0
var lighting_mode := "sdf"

var _accum := 0.0


func _process(delta: float) -> void:
	_accum += delta
	if hurt_flash > 0.0:
		hurt_flash = maxf(0.0, hurt_flash - delta * 2.4)
	if announce_time > 0.0:
		announce_time = maxf(0.0, announce_time - delta)
	if _accum >= 0.05:
		_accum = 0.0
		queue_redraw()


func set_prompt(text: String, ratio := -1.0, hint := "") -> void:
	if prompt_text != text or absf(prompt_ratio - ratio) > 0.005 or prompt_hint != hint:
		prompt_text = text
		prompt_ratio = ratio
		prompt_hint = hint
		queue_redraw()


func announce(text: String, color := UI.MINT, duration := 3.0) -> void:
	announce_text = text
	announce_color = color
	announce_time = duration
	announce_max = duration
	queue_redraw()


func _draw() -> void:
	if player == null or rules == null:
		return
	# —— 受击红边 ——
	if hurt_flash > 0.0:
		var a := clampf(hurt_flash, 0.0, 1.0) * 0.42
		var hc := Color(1.0, 0.36, 0.32, a)
		draw_rect(Rect2(0, 0, 1280, 22), hc, true)
		draw_rect(Rect2(0, 698, 1280, 22), hc, true)
		draw_rect(Rect2(0, 22, 22, 676), hc, true)
		draw_rect(Rect2(1258, 22, 22, 676), hc, true)

	# —— 左上：任务面板 ——
	UI.draw_panel(self, Rect2(24, 14, 318, 94), UI.PANEL, UI.BORDER_SOFT, 10.0, 1.5)
	UI.draw_text(self, Vector2(42, 38), "AV-07 · 残响中继站", 13, UI.MINT, true)
	UI.draw_text(self, Vector2(42, 64), "搜刮补给箱 %d / 2 · 击杀 %d" % [chests_opened, kills], 17, UI.TEXT, true)
	var zone_line := "当前区域：%s" % (zone_name if zone_name != "" else "站内通道")
	UI.draw_text(self, Vector2(42, 88), zone_line, 13, UI.DIM)

	# —— 左上：潜行状态（手电 / 暴露度） ——
	UI.draw_panel(self, Rect2(24, 118, 318, 64), UI.PANEL, UI.BORDER_SOFT, 10.0, 1.5)
	var fl_col := UI.AMBER if flash_on else UI.MINT
	UI.draw_text(self, Vector2(42, 141), "手电 %s" % ("● 开" if flash_on else "○ 关"), 14, fl_col, true)
	UI.draw_text(self, Vector2(136, 141), "[F] 开关", 11, UI.DIM)
	var exp_clamped := clampf(stealth_exposure, 0.0, 1.0)
	var st_text := "暴露" if stealth_seen else ("警戒" if exp_clamped > 0.45 else "隐蔽")
	var st_col := UI.CORAL if stealth_seen else (UI.AMBER if exp_clamped > 0.45 else UI.MINT)
	UI.draw_text_right(self, Rect2(190, 126, 136, 20), "潜行 · " + st_text, 12, st_col, true)
	UI.draw_bar(self, Rect2(42, 153, 282, 10), exp_clamped, st_col)
	if debug_mode > 0:
		var dbg_names := ["", "SDF 距离场", "360° 软阴影可见度", "手电光锥与半影"]
		UI.draw_panel(self, Rect2(470, 96, 376, 28), Color(0.07, 0.085, 0.1, 0.92), UI.AMBER, 8.0, 1.5)
		UI.draw_text_center(self, Rect2(470, 96, 376, 28), "调试视图：%s [F3]" % dbg_names[clampi(debug_mode, 0, 3)], 13, UI.AMBER, true)

	# —— 中上：计时 ——
	var time_left: float = rules.time_left()
	var urgent := time_left <= 60.0
	UI.draw_panel(self, Rect2(560, 14, 160, 78), UI.PANEL, UI.CORAL if urgent else UI.BORDER_SOFT, 10.0, 1.5)
	UI.draw_text_center(self, Rect2(560, 20, 160, 18), "剩余时间", 11, UI.DIM, false, false)
	UI.draw_text_center(self, Rect2(560, 36, 160, 40), UI.fmt_time(time_left), 30, UI.CORAL if urgent else UI.TEXT, true)
	var extracting := prompt_text.begins_with("撤离中")
	if rules.activated and not extracting and extraction != null and not extraction.in_zone:
		UI.draw_text_center(self, Rect2(440, 96, 400, 20), "撤离点已激活 · 前往南侧升降台", 13, UI.MINT, true)

	# —— 右上：小地图 ——
	_draw_minimap()

	# —— 撤离倒计时（替换底部提示，位于计时器下方） ——
	if extracting:
		UI.draw_panel(self, Rect2(410, 98, 460, 74), Color(0.07, 0.085, 0.1, 0.94), Color(0.37, 0.89, 0.75, 0.9), 10.0, 1.8)
		UI.draw_text(self, Vector2(430, 126), prompt_text, 18, UI.TEXT, true)
		UI.draw_bar(self, Rect2(430, 136, 420, 12), prompt_ratio, UI.MINT)
		if prompt_hint != "":
			UI.draw_text(self, Vector2(430, 162), prompt_hint, 11, UI.DIM)

	# —— 播报 ——
	if announce_time > 0.0 and not extracting:
		var fade := clampf(announce_time / 0.35, 0.0, 1.0)
		var ac: Color = announce_color
		UI.draw_panel(self, Rect2(390, 120, 500, 40), Color(0.07, 0.065, 0.12, 0.88 * fade), Color(ac.r, ac.g, ac.b, 0.8 * fade), 8.0, 1.5)
		UI.draw_text_center(self, Rect2(390, 120, 500, 40), announce_text, 17, Color(ac.r, ac.g, ac.b, fade), true)

	# —— 左下：生命 / 凝胶 ——
	UI.draw_panel(self, Rect2(24, 618, 318, 82), UI.PANEL, UI.BORDER_SOFT, 10.0, 1.5)
	var hp_ratio := clampf(float(player.hp) / maxf(1.0, float(player.max_hp)), 0.0, 1.0)
	UI.draw_text(self, Vector2(42, 642), "生命", 13, UI.DIM, true)
	UI.draw_text_right(self, Rect2(140, 624, 126, 24), "%d / %d" % [int(ceil(float(player.hp))), int(player.max_hp)], 16, UI.CORAL if hp_ratio < 0.3 else UI.TEXT, true)
	UI.draw_bar(self, Rect2(42, 650, 206, 16), hp_ratio, UI.CORAL if hp_ratio < 0.3 else UI.MINT)
	var gel_count := int(inventory.count_of("medgel")) if inventory != null else 0
	ItemArt.draw_icon(self, "medgel", Rect2(272, 632, 26, 26))
	UI.draw_text(self, Vector2(300, 653), "×%d" % gel_count, 16, UI.TEXT, true)
	UI.draw_text(self, Vector2(272, 676), "背包中按 U 使用", 11, UI.DIM)

	# —— 右下：弹药 / 冲刺 ——
	UI.draw_panel(self, Rect2(938, 604, 318, 96), UI.PANEL, UI.BORDER_SOFT, 10.0, 1.5)
	UI.draw_text(self, Vector2(956, 630), "脉冲发射器", 14, UI.DIM, true)
	var mag_color := UI.CORAL if int(player.mag) <= 3 else UI.TEXT
	UI.draw_text_right(self, Rect2(1040, 634, 200, 40), "%d / %d" % [int(player.mag), int(player.reserve)], 28, mag_color, true)
	if player.reloading:
		UI.draw_bar(self, Rect2(956, 678, 282, 10), float(player.reload_t) / float(player.RELOAD_TIME), UI.MINT)
		UI.draw_text(self, Vector2(956, 704), "换弹中…", 11, UI.MINT)
	else:
		UI.draw_text(self, Vector2(956, 696), "冲刺", 11, UI.DIM)
		var dash_ratio := 1.0 - clampf(float(player.dash_cd) / float(player.DASH_COOLDOWN), 0.0, 1.0)
		UI.draw_bar(self, Rect2(990, 686, 86, 10), dash_ratio, UI.MINT if dash_ratio >= 1.0 else UI.MINT_DIM)
		UI.draw_text_right(self, Rect2(1084, 680, 156, 20), "R 换弹 · Shift 冲刺", 12, UI.DIM)

	# —— 底部提示 ——
	if prompt_text != "" and not extracting:
		var ph := 76.0 if prompt_ratio >= 0.0 else 58.0
		var pr := Rect2(396, 630.0 - ph, 488, ph)
		UI.draw_panel(self, pr, Color(0.075, 0.07, 0.13, 0.94), UI.BORDER, 10.0, 1.5)
		UI.draw_text(self, Vector2(pr.position.x + 20, pr.position.y + 27), prompt_text, 18, UI.TEXT, true)
		if prompt_hint != "":
			var hint_y := pr.position.y + (64.0 if prompt_ratio >= 0.0 else 47.0)
			UI.draw_text(self, Vector2(pr.position.x + 20, hint_y), prompt_hint, 12, UI.DIM)
		if prompt_ratio >= 0.0:
			UI.draw_bar(self, Rect2(pr.position.x + 20, pr.position.y + 36, pr.size.x - 40, 12), prompt_ratio, UI.MINT)


func _draw_minimap() -> void:
	var panel := Rect2(1048, 14, 212, 140)
	UI.draw_panel(self, panel, UI.PANEL, UI.BORDER_SOFT, 10.0, 1.5)
	UI.draw_text(self, Vector2(1062, 32), "中继站平面图", 12, UI.DIM, true)
	var s := 0.079
	var origin := Vector2(1072, 38)
	var base := MapScript.INNER_RECT.position
	# 区域底色
	for z in MapScript.ZONES:
		var zr: Rect2 = z["rect"]
		var acc: Color = z["accent"]
		var r := Rect2(origin + (zr.position - base) * s, zr.size * s)
		draw_rect(r, Color(acc.r, acc.g, acc.b, 0.13), true)
	# 墙与掩体
	for raw in MapScript.STRUCT_WALLS:
		var wr: Rect2 = raw
		var rr := Rect2(origin + (wr.position - base) * s, Vector2(maxf(wr.size.x * s, 1.5), maxf(wr.size.y * s, 1.5)))
		draw_rect(rr, Color("6c7099"), true)
	for c in MapScript.COVERS:
		var cr: Rect2 = c["rect"]
		var rc := Rect2(origin + (cr.position - base) * s, Vector2(maxf(cr.size.x * s, 1.5), maxf(cr.size.y * s, 1.5)))
		draw_rect(rc, Color("474465"), true)
	# 撤离点
	if extraction != null:
		var er := Rect2(origin + (extraction.rect.position - base) * s, extraction.rect.size * s)
		var ecol: Color = Color("5fe3c0") if extraction.activated else Color("ffc978")
		draw_rect(er, Color(ecol.r, ecol.g, ecol.b, 0.35), true)
		draw_rect(er, Color(ecol.r, ecol.g, ecol.b, 0.95), false, 1.5)
	# 补给箱
	for ch in chests:
		if not is_instance_valid(ch):
			continue
		var cp: Vector2 = origin + (ch.global_position - base) * s
		if ch.has_loot():
			draw_circle(cp, 2.6 if ch.tier == 0 else 3.2, Color("5fe3c0") if ch.tier == 0 else Color("ffc978"))
		else:
			draw_circle(cp, 2.0, Color(0.5, 0.5, 0.62, 0.55))
	# 警觉的敌人
	for en in enemies:
		if not is_instance_valid(en):
			continue
		if en.state == "PATROL" or en.state == "DEAD":
			continue
		var ep: Vector2 = origin + (en.global_position - base) * s
		draw_circle(ep, 2.6, Color("ff6b5e"))
	# 玩家
	if player != null:
		var pp: Vector2 = origin + (player.global_position - base) * s
		draw_circle(pp, 4.2, Color(0.07, 0.06, 0.11, 0.9))
		draw_circle(pp, 3.2, Color("f2ead8"))
		draw_line(pp, pp + player.aim_dir * 7.0, Color("5fe3c0"), 2.0, true)
