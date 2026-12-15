class_name MechaHud
extends Control
## 1280×720 自绘 HUD：左上标题/区域、顶部罗盘+航点、右上图标+雷达、左下速度、
## 右下海拔/航程、底部状态条、准星/命中标记/伤害数字/波次横幅、标题/暂停/结束/参数面板。
## 全部 draw_* 自绘（无逐项 Control 节点），每帧读取 game 状态。

const W := 1280.0
const H := 720.0

var game: Node
var font: SystemFont
var font_bold: SystemFont

var COL_TEXT: Color = Color("#eef6fb")
var COL_DIM: Color = Color("#a4b9c9")
var COL_CYAN: Color = Color("#6fe0ff")
var COL_CYAN_D: Color = Color("#2f9cbe")
var COL_RED: Color = Color("#ff6a55")
var COL_GOLD: Color = Color("#ffd27a")
var COL_GREEN: Color = Color("#7ee08a")
var COL_PANEL: Color = Color(0.03, 0.07, 0.12, 0.38)
var _tick: int = 0


func _ready() -> void:
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = SystemFont.new()
	font.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB", "Noto Sans CJK SC", "Noto Sans SC", "Microsoft YaHei", "Heiti SC", "sans-serif"])
	font.font_weight = 500
	font_bold = SystemFont.new()
	font_bold.font_names = font.font_names
	font_bold.font_weight = 700


func _process(_delta: float) -> void:
	# 30Hz 重绘（HUD 数字/条不需要 60Hz；减半脚本绘制成本）
	_tick = (_tick + 1) & 1
	if _tick == 0:
		queue_redraw()


func _txt(x: float, y: float, text: String, size: int, col: Color, use_bold: bool = false) -> void:
	var f: Font = font_bold if use_bold else font
	draw_string(f, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _txt_w(text: String, size: int, use_bold: bool = false) -> float:
	var f: Font = font_bold if use_bold else font
	return f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _txt_right(xr: float, y: float, text: String, size: int, col: Color, use_bold: bool = false) -> void:
	var w: float = _txt_w(text, size, use_bold)
	_txt(xr - w, y, text, size, col, use_bold)


func _txt_center(cx: float, y: float, text: String, size: int, col: Color, use_bold: bool = false) -> void:
	var w: float = _txt_w(text, size, use_bold)
	_txt(cx - w * 0.5, y, text, size, col, use_bold)


func _outline_txt_center(cx: float, y: float, text: String, size: int, col: Color, use_bold: bool = true, outline: Color = Color(0, 0, 0, 0.65)) -> void:
	_txt_center(cx + 1.5, y + 1.5, text, size, outline, use_bold)
	_txt_center(cx, y, text, size, col, use_bold)


func _mline(pts: PackedVector2Array, col: Color, w: float) -> void:
	if pts.size() >= 2 and pts.size() % 2 == 0:
		draw_multiline(pts, col, w)


func _bar(x: float, y: float, w: float, h: float, frac: float, col: Color, bg: Color = Color(0.05, 0.1, 0.15, 0.65)) -> void:
	draw_rect(Rect2(x, y, w, h), bg, true)
	var f: float = clampf(frac, 0.0, 1.0)
	if f > 0.001:
		draw_rect(Rect2(x, y, w * f, h), col, true)


func _fmt_int(n: int) -> String:
	var s: String = str(n)
	var out: String = ""
	var c: int = 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "," + out
	return out


func _diamond(c: Vector2, r: float, col: Color, filled: bool = true) -> void:
	var pts: PackedVector2Array = PackedVector2Array([
		c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)
	])
	if filled:
		draw_colored_polygon(pts, col)
	else:
		pts.append(pts[0])
		draw_polyline(pts, col, 1.5, true)


func _wing_logo(pos: Vector2, s: float, col: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array([
		pos + Vector2(0, 0) * s, pos + Vector2(18, -10) * s, pos + Vector2(14, 0) * s,
		pos + Vector2(30, -4) * s, pos + Vector2(14, 10) * s, pos + Vector2(0, 8) * s,
		pos + Vector2(4, 2) * s, pos + Vector2(-6, 5) * s
	])
	draw_colored_polygon(pts, col)


# ---------------------------------------------------------------- 主绘制

func _draw() -> void:
	if game == null:
		return
	if game.state == game.STATE_TITLE:
		_draw_title()
	elif game.state == game.STATE_PLAYING:
		_draw_hud()
	elif game.state == game.STATE_PAUSED:
		_draw_hud()
		_draw_pause()
	elif game.state == game.STATE_GAMEOVER:
		_draw_hud()
		_draw_gameover()
	if game.autoplay:
		_draw_autoplay_tag()
	if game.debug_overlay:
		_draw_debug()


func _draw_hud() -> void:
	# 顶部轻微压暗，保证白字在大片亮云上可读
	draw_rect(Rect2(0.0, 0.0, W, 76.0), Color(0.02, 0.06, 0.10, 0.22), true)
	_draw_topleft()
	_draw_compass()
	_draw_topright()
	_draw_radar()
	_draw_bottomleft()
	_draw_bottomright()
	_draw_bottomcenter()
	_draw_crosshair()
	_draw_damage_numbers()
	_draw_banners()
	_draw_damage_flash()


func _draw_topleft() -> void:
	_wing_logo(Vector2(26, 32), 1.0, COL_CYAN)
	_txt(65.5, 39.5, "铁穹无垠", 22, Color(0, 0, 0, 0.55), true)
	_txt(64, 38, "铁穹无垠", 22, COL_TEXT, true)
	draw_line(Vector2(166, 20), Vector2(166, 46), Color(1, 1, 1, 0.28), 1.0)
	_txt(179.5, 37.5, game.area_name, 15, Color(0, 0, 0, 0.5))
	_txt(178, 36, game.area_name, 15, COL_TEXT)
	var dots: PackedVector2Array = PackedVector2Array([
		Vector2(179, 44), Vector2(183, 44), Vector2(191, 44), Vector2(195, 44)
	])
	_mline(dots, Color(1, 1, 1, 0.3), 3.0)
	draw_line(Vector2(180, 45), Vector2(182, 45), COL_CYAN, 3.0)
	draw_line(Vector2(192, 45), Vector2(194, 45), COL_CYAN, 3.0)


func _draw_compass() -> void:
	var cx: float = 640.0
	var bearing: float = game.bearing_deg
	_outline_txt_center(cx, 24, "%03d°" % (int(round(bearing)) % 360), 15, COL_TEXT, true)
	# 刻度条（所有刻度合并成 1 次 draw_multiline）
	var span_deg: float = 55.0
	var half_w: float = 150.0
	var names: Array[String] = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	var d0: int = int(floor((bearing - span_deg) / 15.0)) * 15
	var tick_pts: PackedVector2Array = PackedVector2Array()
	var label_deg: Array[int] = []
	var label_x: Array[float] = []
	var label_a: Array[float] = []
	for deg_i in range(d0, d0 + int(span_deg * 2.0) + 15, 15):
		var delta: float = float(deg_i) - bearing
		if absf(delta) > span_deg:
			continue
		var x: float = cx + delta / span_deg * half_w
		var a: float = 1.0 - absf(delta) / span_deg * 0.75
		var deg_norm: int = ((deg_i % 360) + 360) % 360
		if deg_norm % 45 == 0:
			tick_pts.append(Vector2(x, 30))
			tick_pts.append(Vector2(x, 38))
			label_deg.append(deg_norm / 45)
			label_x.append(x)
			label_a.append(a)
		else:
			tick_pts.append(Vector2(x, 33))
			tick_pts.append(Vector2(x, 37))
	_mline(tick_pts, Color(1, 1, 1, 0.8), 1.5)
	for i in label_deg.size():
		_txt_center(label_x[i], 50, names[label_deg[i]], 11, Color(0.9, 0.96, 1.0, label_a[i]), true)
	draw_line(Vector2(cx - half_w, 29), Vector2(cx + half_w, 29), Color(1, 1, 1, 0.25), 1.0)
	var tri: PackedVector2Array = PackedVector2Array([Vector2(cx, 5), Vector2(cx - 5, 12), Vector2(cx + 5, 12)])
	draw_colored_polygon(tri, COL_CYAN)
	var wp_dist: float = game.waypoint_dist
	var dist_txt: String = ("%d m" % int(round(wp_dist))) if wp_dist < 1000.0 else ("%.2f km" % (wp_dist / 1000.0))
	_diamond(Vector2(cx - 62, 66), 4.5, COL_GOLD)
	_txt(cx - 52, 71, "%s  %s" % [game.waypoint_name, dist_txt], 13, COL_TEXT)


func _draw_topright() -> void:
	# 5 个图标：圆环合并为 1 次 draw_multiline，线框字形合并为 1 次
	var glyph: PackedVector2Array = PackedVector2Array()
	var circles: PackedVector2Array = PackedVector2Array()
	for i in 5:
		var c: Vector2 = Vector2(1150 + i * 26, 30)
		for k in 10:
			var a0: float = TAU * float(k) / 10.0
			var a1: float = TAU * float(k + 1) / 10.0
			circles.append(c + Vector2(cos(a0), sin(a0)) * 11.0)
			circles.append(c + Vector2(cos(a1), sin(a1)) * 11.0)
		var k2: int = i
		if k2 == 0:
			glyph.append(c + Vector2(-5, 3)); glyph.append(c + Vector2(5, -4))
			glyph.append(c + Vector2(5, -4)); glyph.append(c + Vector2(2, 5))
		elif k2 == 1:
			var mp: Array[Vector2] = [Vector2(-5, -4), Vector2(-1, -5), Vector2(2, -3), Vector2(5, -4), Vector2(5, 4), Vector2(1, 5), Vector2(-2, 3), Vector2(-5, 4), Vector2(-5, -4)]
			for k in mp.size() - 1:
				glyph.append(c + mp[k]); glyph.append(c + mp[k + 1])
		elif k2 == 2:
			var rc: Array[Vector2] = [Vector2(-6, -4), Vector2(6, -4), Vector2(6, 4), Vector2(-6, 4), Vector2(-6, -4)]
			for k in rc.size() - 1:
				glyph.append(c + rc[k]); glyph.append(c + rc[k + 1])
		elif k2 == 3:
			var vol: Array[Vector2] = [Vector2(-5, -2), Vector2(-2, -2), Vector2(2, -5), Vector2(2, 5), Vector2(-2, 2), Vector2(-5, 2)]
			for k in vol.size() - 1:
				glyph.append(c + vol[k]); glyph.append(c + vol[k + 1])
	_mline(circles, Color(1, 1, 1, 0.4), 1.2)
	_mline(glyph, COL_TEXT, 1.4)
	_txt_center(1150 + 4 * 26, 34, "?", 12, COL_TEXT, true)
	_txt_right(1263.5, 89.5, "第 %d 波" % game.wave, 19, Color(0, 0, 0, 0.55), true)
	_txt_right(1262, 88, "第 %d 波" % game.wave, 19, COL_TEXT, true)
	_txt_right(1263, 111, "击毁 %d · 分数 %d" % [game.kills, game.score], 13, Color(0, 0, 0, 0.5))
	_txt_right(1262, 110, "击毁 %d · 分数 %d" % [game.kills, game.score], 13, COL_TEXT)
	_txt_right(1263, 129, "环门 %d" % game.gates_visited, 13, Color(0, 0, 0, 0.45))
	_txt_right(1262, 128, "环门 %d" % game.gates_visited, 13, COL_DIM)


func _draw_radar() -> void:
	var c: Vector2 = Vector2(1200, 214)
	var r: float = 58.0
	draw_circle(c, r, Color(0.02, 0.06, 0.11, 0.62))
	draw_arc(c, r, 0, TAU, 32, Color(0.55, 0.85, 1.0, 0.75), 1.6, true)
	draw_arc(c, r * 0.55, 0, TAU, 24, Color(0.55, 0.85, 1.0, 0.22), 1.0, true)
	_mline(PackedVector2Array([
		c + Vector2(-r, 0), c + Vector2(r, 0), c + Vector2(0, -r), c + Vector2(0, r)
	]), Color(0.55, 0.85, 1.0, 0.16), 1.0)
	_txt_center(c.x, c.y - r - 6, "N", 11, COL_CYAN, true)
	var yaw: float = game.cam_yaw
	var fwd: Vector2 = Vector2(-sin(yaw), -cos(yaw))
	var right: Vector2 = Vector2(cos(yaw), -sin(yaw))
	var scale: float = (r - 5.0) / 130.0
	var origin: Vector3 = game.player_pos
	# 环门：1 次 draw_multiline 画所有菱形
	var gate_pts: PackedVector2Array = PackedVector2Array()
	for g in game.world.gate_list:
		var rel: Vector2 = Vector2(g.x - origin.x, g.z - origin.z)
		var p: Vector2 = c + Vector2(rel.dot(right), -rel.dot(fwd)) * scale
		var off: Vector2 = p - c
		var rr: float = 4.4
		if off.length() > r - 4.0:
			off = off.normalized() * (r - 4.0)
			p = c + off
			rr = 3.4
		gate_pts.append(p + Vector2(0, -rr)); gate_pts.append(p + Vector2(rr, 0))
		gate_pts.append(p + Vector2(rr, 0)); gate_pts.append(p + Vector2(0, rr))
		gate_pts.append(p + Vector2(0, rr)); gate_pts.append(p + Vector2(-rr, 0))
		gate_pts.append(p + Vector2(-rr, 0)); gate_pts.append(p + Vector2(0, -rr))
	_mline(gate_pts, COL_GOLD, 1.6)
	# 水晶：十字小标
	var cry_pts: PackedVector2Array = PackedVector2Array()
	for cr in game.world.crystal_list:
		var rel2: Vector2 = Vector2(cr.x - origin.x, cr.z - origin.z)
		var p2: Vector2 = c + Vector2(rel2.dot(right), -rel2.dot(fwd)) * scale
		if p2.distance_to(c) < r - 4.0:
			cry_pts.append(p2 + Vector2(-2.5, 0)); cry_pts.append(p2 + Vector2(2.5, 0))
			cry_pts.append(p2 + Vector2(0, -2.5)); cry_pts.append(p2 + Vector2(0, 2.5))
	_mline(cry_pts, Color(0.55, 0.92, 1.0, 0.85), 1.5)
	# 敌机
	var ecap: int = game.E_CAP
	for i in ecap:
		if game.e_alive[i] == 0:
			continue
		var ep: Vector3 = game.e_pos[i]
		var rel3: Vector2 = Vector2(ep.x - origin.x, ep.z - origin.z)
		var p3: Vector2 = c + Vector2(rel3.dot(right), -rel3.dot(fwd)) * scale
		var off3: Vector2 = p3 - c
		if off3.length() > r - 4.0:
			off3 = off3.normalized() * (r - 4.0)
			p3 = c + off3
		var etype: int = game.e_type[i]
		var colr: Color = COL_RED if etype != 2 else Color("#ff8a3c")
		draw_circle(p3, 3.6 if etype == 2 else 2.8, colr)
	var pyaw: float = game.player_yaw
	var facing: Vector2 = Vector2(-sin(pyaw), -cos(pyaw))
	var d2: Vector2 = Vector2(facing.dot(right), -facing.dot(fwd))
	if d2.length() < 0.01:
		d2 = Vector2(0, -1)
	d2 = d2.normalized()
	var perp: Vector2 = Vector2(-d2.y, d2.x)
	var arrow: PackedVector2Array = PackedVector2Array([
		c + d2 * 8.0, c - d2 * 5.0 + perp * 5.0, c - d2 * 2.0, c - d2 * 5.0 - perp * 5.0
	])
	draw_colored_polygon(arrow, COL_CYAN)
	_txt_center(c.x, c.y + r + 14, "130m", 10, COL_DIM)


func _draw_bottomleft() -> void:
	var speed: float = game.display_speed
	var tag: String = "悬停"
	if game.overheated:
		tag = "过热"
	elif game.boost_active:
		tag = "加力"
	elif game.jump_t > 0.0:
		tag = "喷跳"
	elif speed > 480.0:
		tag = "俯冲"
	elif speed > 30.0:
		tag = "巡航"
	draw_rect(Rect2(34, 628, 3, 12), COL_CYAN, true)
	_txt(44, 639, tag, 13, COL_TEXT)
	var sp_txt: String = str(int(round(speed)))
	_txt(34, 686, sp_txt, 40, COL_TEXT, true)
	var sw: float = _txt_w(sp_txt, 40, true)
	_txt(40 + sw, 684, "KM/H", 12, COL_DIM)
	# 分段条：1 次 draw_multiline 画填充 + 1 次画底槽
	var fill: int = clampi(int(speed / 420.0 * 16.0 + 0.5), 0, 16)
	var on_pts: PackedVector2Array = PackedVector2Array()
	var off_pts: PackedVector2Array = PackedVector2Array()
	for i in 16:
		var x: float = 37.0 + float(i) * 9.6
		if i < fill:
			on_pts.append(Vector2(x, 698)); on_pts.append(Vector2(x, 704))
		else:
			off_pts.append(Vector2(x, 698)); off_pts.append(Vector2(x, 704))
	if off_pts.size() > 0:
		_mline(off_pts, Color(1, 1, 1, 0.16), 6.5)
	if on_pts.size() > 0:
		_mline(on_pts, COL_CYAN, 6.5)


func _draw_bottomright() -> void:
	_txt_right(1246, 638, "海拔", 12, COL_DIM)
	var alt_txt: String = _fmt_int(int(round(game.altitude_m)))
	_txt_right(1228, 678, alt_txt, 36, COL_TEXT, true)
	_txt(1234, 676, "M", 13, COL_DIM)
	var dkm: float = game.distance_m / 1000.0
	draw_polyline(PackedVector2Array([
		Vector2(1122, 697), Vector2(1128, 692), Vector2(1134, 697)
	]), COL_CYAN, 1.6, true)
	_txt_right(1246, 702, "航程 %.2f KM" % dkm, 13, COL_TEXT)


func _draw_bottomcenter() -> void:
	var x0: float = 470.0
	var y0: float = 652.0
	draw_rect(Rect2(x0 - 14, y0 - 12, 392, 88), COL_PANEL, true)
	_txt(x0, y0 + 10, "机体", 11, COL_DIM)
	var hp_frac: float = game.hp / 100.0
	var hp_col: Color = COL_GREEN if hp_frac > 0.5 else (COL_GOLD if hp_frac > 0.25 else COL_RED)
	_bar(x0 + 40, y0 + 2, 150, 9, hp_frac, hp_col)
	_txt(x0 + 198, y0 + 11, "%d" % int(ceil(game.hp)), 12, COL_TEXT)
	_txt(x0, y0 + 29, "护盾", 11, COL_DIM)
	_bar(x0 + 40, y0 + 21, 150, 9, game.shield / 60.0, COL_CYAN)
	_txt(x0 + 198, y0 + 30, "%d" % int(ceil(game.shield)), 12, COL_TEXT)
	_txt(x0, y0 + 48, "能量", 11, COL_DIM)
	_bar(x0 + 40, y0 + 40, 150, 9, game.energy / 100.0, COL_GOLD)
	_txt(x0 + 198, y0 + 49, "%d" % int(round(game.energy)), 12, COL_TEXT)
	var x1: float = x0 + 246.0
	_txt(x1, y0 + 10, "过热", 11, COL_DIM)
	var heat_frac: float = game.heat / 100.0
	var heat_col: Color = COL_RED if game.overheated else (Color("#ff9b4a") if heat_frac > 0.7 else COL_CYAN)
	if game.overheated and int(game.t * 8.0) % 2 == 0:
		heat_col = Color(1, 1, 1, 0.95)
	_bar(x1 + 4, y0 + 16, 110, 7, heat_frac, heat_col)
	if game.overheated:
		_txt(x1, y0 + 40, "过热锁定", 11, COL_RED, true)
	else:
		_txt(x1, y0 + 40, "机炮就绪", 11, COL_DIM)
	_txt(x1, y0 + 58, "导弹", 11, COL_DIM)
	var on_pts: PackedVector2Array = PackedVector2Array()
	var off_pts: PackedVector2Array = PackedVector2Array()
	for i in 8:
		var px: float = x1 + 37.0 + float(i) * 10.0
		if i < game.ammo:
			on_pts.append(Vector2(px, y0 + 50)); on_pts.append(Vector2(px, y0 + 59))
		else:
			off_pts.append(Vector2(px, y0 + 50)); off_pts.append(Vector2(px, y0 + 59))
	if off_pts.size() > 0:
		_mline(off_pts, Color(1, 1, 1, 0.16), 6.0)
	if on_pts.size() > 0:
		_mline(on_pts, COL_GOLD, 6.0)


func _draw_crosshair() -> void:
	var c: Vector2 = Vector2(640, 360)
	var on_enemy: bool = game.crosshair_on_enemy
	var col: Color = COL_RED if on_enemy else Color(0.92, 0.98, 1.0, 0.9)
	if game.overheated:
		col = Color("#ff9b4a")
	var gap: float = 7.0
	var ln: float = 8.0
	_mline(PackedVector2Array([
		c + Vector2(-gap - ln, 0), c + Vector2(-gap, 0),
		c + Vector2(gap, 0), c + Vector2(gap + ln, 0),
		c + Vector2(0, -gap - ln), c + Vector2(0, -gap),
		c + Vector2(0, gap), c + Vector2(0, gap + ln)
	]), col, 1.8)
	draw_circle(c, 1.6, col)
	if on_enemy:
		draw_arc(c, 15.0, 0, TAU, 16, Color(col.r, col.g, col.b, 0.55), 1.2, true)
	if game.hit_marker_t > 0.0:
		var a: float = clampf(game.hit_marker_t / 0.14, 0.0, 1.0)
		var hc: Color = Color(1.0, 0.95, 0.85, a)
		_mline(PackedVector2Array([
			c + Vector2(-13, -13), c + Vector2(-6, -6),
			c + Vector2(13, -13), c + Vector2(6, -6),
			c + Vector2(-13, 13), c + Vector2(-6, 6),
			c + Vector2(13, 13), c + Vector2(6, 6)
		]), hc, 2.2)
	if game.overheated:
		_outline_txt_center(c.x, c.y + 34, "过热 · 冷却中", 13, COL_RED, true)


func _draw_damage_numbers() -> void:
	var vfx: MechaVfx = game.vfx
	var cam: Camera3D = game.cam
	for i in vfx.DMG_CAP:
		if vfx.dmg_alive[i] == 0:
			continue
		var wp: Vector3 = vfx.dmg_pos[i]
		if cam.is_position_behind(wp):
			continue
		var sp: Vector2 = cam.unproject_position(wp)
		var f: float = clampf(vfx.dmg_life[i] / vfx.dmg_maxlife[i], 0.0, 1.0)
		var col: Color = vfx.dmg_col[i]
		col.a = clampf(f * 1.8, 0.0, 1.0)
		_txt_center(sp.x, sp.y, str(vfx.dmg_val[i]), 18 if vfx.dmg_val[i] < 40 else 22, col, true)


func _draw_banners() -> void:
	if game.banner_t > 0.0:
		var a: float = clampf(game.banner_t / 0.5, 0.0, 1.0)
		var bcol: Color = Color(0.93, 0.98, 1.0, a)
		_outline_txt_center(640, 156, game.banner_text, 30, bcol, true)
		_outline_txt_center(640, 180, game.banner_sub, 13, Color(0.75, 0.9, 1.0, a * 0.9), false)
	if game.wave_state == 1 and game.wave_spawn_left > 0:
		_txt_center(640, 138, "来袭 · 剩余 %d" % (game.wave_spawn_left + game.alive_enemy_count()), 13, Color(1.0, 0.82, 0.6, 0.9))


func _draw_damage_flash() -> void:
	if game.damage_flash > 0.0:
		var a: float = clampf(game.damage_flash, 0.0, 1.0)
		draw_rect(Rect2(0, 0, W, H), Color(1.0, 0.18, 0.12, 0.16 * a), true)
		draw_rect(Rect2(0, 0, W, 5), Color(1.0, 0.25, 0.2, 0.5 * a), true)
		draw_rect(Rect2(0, H - 5, W, 5), Color(1.0, 0.25, 0.2, 0.5 * a), true)
	if game.hp < 30.0 and game.state == game.STATE_PLAYING:
		var p: float = 0.5 + 0.5 * sin(game.t * 6.0)
		draw_rect(Rect2(0, 0, W, 3), Color(1.0, 0.2, 0.15, 0.25 + 0.35 * p), true)
		draw_rect(Rect2(0, H - 3, W, 3), Color(1.0, 0.2, 0.15, 0.25 + 0.35 * p), true)


func _draw_autoplay_tag() -> void:
	draw_rect(Rect2(22, 58, 116, 22), Color(1.0, 0.62, 0.25, 0.85), true)
	_txt(30, 74, "AUTOPLAY 演示", 12, Color(0.08, 0.06, 0.03), true)


func _draw_title() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.07, 0.14, 0.40), true)
	# 左侧主标题
	draw_rect(Rect2(86, 150, 4, 250), COL_CYAN, true)
	_txt(110, 228, "铁穹无垠", 84, COL_TEXT, true)
	# 英文副标题（字距）
	var sub: String = "MECHA INFINITE"
	var sx: float = 116.0
	for i in sub.length():
		var ch: String = sub[i]
		_txt(sx, 274, ch, 22, COL_CYAN, true)
		sx += _txt_w(ch, 22, true) + 6.0
	_txt(114, 316, "无限地图 · 程序化机甲 · 云脊巡弋", 20, COL_TEXT)
	_txt(114, 348, "分块流式地形 · 过热机炮与追踪导弹 · 三种敌机波次", 15, COL_DIM)
	# 开始提示（呼吸）
	var pulse: float = 0.65 + 0.35 * sin(game.t * 3.2)
	draw_rect(Rect2(110, 398, 286, 46), Color(0.25, 0.65, 0.85, 0.22), true)
	draw_rect(Rect2(110, 398, 286, 46), Color(0.55, 0.88, 1.0, 0.85), false, 1.5)
	_txt(128, 428, "按 Enter / 点击 开始巡弋", 20, Color(0.92, 0.98, 1.0, pulse), true)
	_txt(128, 466, "按 Q 或 Esc 退出", 14, COL_DIM)
	# 操作说明面板
	draw_rect(Rect2(770, 150, 430, 292), Color(0.02, 0.06, 0.11, 0.55), true)
	draw_rect(Rect2(770, 150, 430, 292), Color(0.55, 0.85, 1.0, 0.35), false, 1.0)
	_txt(794, 184, "操作 / CONTROLS", 15, COL_CYAN, true)
	var rows: Array = [
		["WASD", "移动（相对镜头）"],
		["鼠标", "转动视角 / 瞄准"],
		["左键", "机炮（连续射击会过热）"],
		["右键", "追踪导弹（自动回补）"],
		["Shift", "加力冲刺（消耗能量 · 残影）"],
		["空格", "喷跳（短促升空）"],
		["Esc / R", "暂停 · 重新部署"],
		["F3", "参数 / 性能面板"],
	]
	for i in rows.size():
		var y: float = 216.0 + i * 27.0
		_txt(794, y, rows[i][0], 14, COL_GOLD, true)
		_txt(884, y, rows[i][1], 14, COL_TEXT)
	# 底部
	_txt(110, 684, "原创程序化 3D · 无外部模型/贴图/音频 · Godot 4.6 GL Compatibility · 1280×720", 12, Color(0.75, 0.86, 0.94, 0.75))
	_txt(110, 702, "灵感来源：公开视频的无限地图飞行机甲视觉语言；名称/造型/文案/代码均为本项目原创", 11, Color(0.75, 0.86, 0.94, 0.55))


func _draw_pause() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.05, 0.1, 0.62), true)
	_outline_txt_center(640, 310, "已暂停", 52, COL_TEXT, true)
	_txt_center(640, 356, "Esc 继续 · R 重新部署 · Q 返回标题", 18, COL_DIM)
	_txt_center(640, 392, "F3 参数 / 性能面板", 14, COL_DIM)


func _draw_gameover() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.08, 0.02, 0.03, 0.62), true)
	_outline_txt_center(640, 250, "机体损毁", 58, COL_RED, true)
	_txt_center(640, 292, "MISSION FAILED", 16, COL_DIM)
	draw_rect(Rect2(420, 320, 440, 160), Color(0.03, 0.06, 0.11, 0.62), true)
	draw_rect(Rect2(420, 320, 440, 160), Color(1.0, 0.5, 0.4, 0.45), false, 1.0)
	var rows: Array = [
		["抵达波次", "第 %d 波" % game.wave],
		["击毁敌机", "%d" % game.kills],
		["总分", _fmt_int(game.score)],
		["航程 / 时间", "%.2f KM · %d s" % [game.distance_m / 1000.0, int(game.time_survived)]],
		["激活环门", "%d" % game.gates_visited],
	]
	for i in rows.size():
		var y: float = 352.0 + i * 26.0
		_txt(446, y, rows[i][0], 15, COL_DIM)
		_txt_right(834, y, rows[i][1], 15, COL_TEXT, true)
	var pulse: float = 0.65 + 0.35 * sin(game.t * 3.2)
	_txt_center(640, 530, "按 R 重新部署 · 按 Esc 返回标题", 20, Color(0.95, 0.98, 1.0, pulse), true)


func _draw_debug() -> void:
	var x: float = 22.0
	var y: float = 92.0
	draw_rect(Rect2(x, y, 352, 258), Color(0.02, 0.05, 0.09, 0.72), true)
	draw_rect(Rect2(x, y, 352, 258), Color(0.55, 0.85, 1.0, 0.35), false, 1.0)
	_txt(x + 12, y + 24, "参数 / 性能面板  (F3)", 14, COL_CYAN, true)
	var w: MechaWorld = game.world
	var lines: Array[String] = [
		"种子 %d · 块 %.0fm × %d 格 · 视野半径 %d" % [MechaWorld.WORLD_SEED, MechaWorld.CHUNK_SIZE, MechaWorld.CHUNK_SEG, MechaWorld.VIEW_RADIUS],
		"块池 %d 槽 · 树 %d · 阔叶 %d · 岩 %d" % [MechaWorld.POOL_SIZE, MechaWorld.MAX_TREES, MechaWorld.MAX_BROAD, MechaWorld.MAX_ROCKS],
		"当前块 (%d,%d) · 存活 %d · 生成 %d · 回收 %d" % [w._center_coord.x, w._center_coord.y, w.live_count(), w.chunks_generated_total, w.chunks_recycled_total],
		"敌机 %d · 玩家弹 %d · 敌弹 %d · 粒子 %d" % [game.alive_enemy_count(), game.vfx.pb_peak_alive, game.vfx.eb_fired_total, game.vfx.alive_particle_count()],
		"FPS %.1f · dc %d · 三角面 %d · 节点 %d" % [
			Performance.get_monitor(Performance.TIME_FPS),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))],
		"相机 (%.0f, %.0f, %.0f) · 机甲 (%.0f, %.0f, %.0f)" % [game.cam.global_position.x, game.cam.global_position.y, game.cam.global_position.z, game.player_pos.x, game.player_pos.y, game.player_pos.z],
		"速度档: 巡航 16 m/s · 加力 32 m/s · 显示 ×5 街机换算",
		"光照: GL fallback 自算 unshaded + 距离雾 + 云海",
		"autoplay=%s · 状态=%d · 波次=%d" % [str(game.autoplay), game.state, game.wave],
	]
	for i in lines.size():
		_txt(x + 12, y + 50 + i * 21.5, lines[i], 11, COL_TEXT)
