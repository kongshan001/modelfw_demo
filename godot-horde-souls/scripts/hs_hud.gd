class_name HsHud
extends Control

# 中文 HUD：生命 / 精力 / 余烬瓶、波次与余敌、锁定标记、连击、Boss 血条与阶段、
# 威胁提示、处决提示、暂停 / 陨落 / 胜利覆盖层。全部按 1280×720 设计并整体缩放。

const W := 1280.0
const H := 720.0

const COL_INK := Color(0.045, 0.062, 0.075, 0.82)
const COL_BORDER := Color(0.55, 0.5, 0.38, 0.65)
const COL_CREAM := Color(0.93, 0.90, 0.83)
const COL_MUTED := Color(0.56, 0.62, 0.64)
const COL_HP := Color(0.78, 0.34, 0.31)
const COL_STAMINA := Color(0.88, 0.68, 0.34)
const COL_EMBER := Color(0.93, 0.62, 0.3)
const COL_TEAL := Color(0.44, 0.86, 0.77)
const COL_PURPLE := Color(0.72, 0.55, 0.92)
const COL_DARK := Color(0.02, 0.028, 0.035)

var game: HsGame
var font_ui: SystemFont
var font_title: SystemFont
var show_fps := true
var hud_scale := 1.0

var _time := 0.0
var _hp_ghost := 1.0
var _banner_text := ""
var _banner_sub := ""
var _banner_color := COL_CREAM
var _banner_left := 0.0
var _banner_total := 1.0
var _toast_text := ""
var _toast_color := COL_CREAM
var _toast_left := 0.0
var _toast_total := 1.0
var _threat_text := ""
var _threat_sub := ""
var _threat_left := 0.0
var _threat_parryable := true
var _parry_flash := 0.0
var _hit_flash := 0.0
var _perfect_flash := 0.0
var _intro_left := 8.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	font_ui = HsMeshKit.chinese_font(500)
	font_title = _make_serif_font()


func _make_serif_font() -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Songti SC", "STSong", "Noto Serif CJK SC", "Source Han Serif SC", "serif"])
	font.font_weight = 700
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	font.allow_system_fallback = true
	return font


func push_toast(text: String, color: Color, duration := 1.4) -> void:
	_toast_text = text
	_toast_color = color
	_toast_total = duration
	_toast_left = duration


func show_banner(text: String, color: Color, duration: float, sub: String = "") -> void:
	_banner_text = text
	_banner_sub = sub
	_banner_color = color
	_banner_total = duration
	_banner_left = duration


func push_threat(text: String, parryable: bool) -> void:
	_threat_text = text
	_threat_parryable = parryable
	_threat_left = 1.1


func flash_parry() -> void:
	_parry_flash = 0.28


func flash_hit() -> void:
	_hit_flash = 0.35


func flash_perfect() -> void:
	_perfect_flash = 0.32


func clear_overlays() -> void:
	_banner_left = 0.0
	_banner_text = ""
	_banner_sub = ""
	_toast_left = 0.0
	_toast_text = ""
	_threat_left = 0.0
	_intro_left = 0.0


func _process(delta: float) -> void:
	_time += delta
	_intro_left = maxf(0.0, _intro_left - delta)
	_banner_left = maxf(0.0, _banner_left - delta)
	_toast_left = maxf(0.0, _toast_left - delta)
	_threat_left = maxf(0.0, _threat_left - delta)
	_parry_flash = maxf(0.0, _parry_flash - delta)
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_perfect_flash = maxf(0.0, _perfect_flash - delta)
	if game != null and game.player != null:
		var ratio := clampf(game.player.hp / HsPlayer.MAX_HP, 0.0, 1.0)
		_hp_ghost = lerpf(_hp_ghost, ratio, clampf(delta * 3.0, 0.0, 1.0))
	queue_redraw()


func _draw() -> void:
	var viewport_size := size
	if viewport_size.x <= 0.0:
		viewport_size = Vector2(W, H)
	hud_scale = viewport_size.x / W
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(hud_scale, hud_scale))
	_draw_frame_marks()
	if game == null:
		return
	if game.run_state == HsGame.RunState.VICTORY:
		_draw_victory()
		return
	if game.run_state == HsGame.RunState.DEAD:
		_draw_death()
		if game.paused:
			_draw_pause()
		return
	if game.paused:
		_draw_pause()
		return
	_draw_vitals()
	_draw_wave_panel()
	_draw_combo()
	_draw_lock_marker()
	_draw_threat()
	_draw_execute_prompt()
	_draw_boss_bar()
	_draw_damage_numbers()
	_draw_banner()
	_draw_toast()
	_draw_controls()
	_draw_intro()
	_draw_low_hp()
	_draw_flash()
	if show_fps:
		var fps := Engine.get_frames_per_second()
		_text(Vector2(1224, 20), "%d FPS · %d DC" % [fps, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)], 10, Color(0.55, 0.63, 0.64, 0.75), HORIZONTAL_ALIGNMENT_RIGHT, 160)


func _draw_frame_marks() -> void:
	draw_line(Vector2(0, 0), Vector2(W, 0), Color(0.6, 0.55, 0.4, 0.16), 1.0)
	draw_line(Vector2(0, H - 1), Vector2(W, H - 1), Color(0.6, 0.55, 0.4, 0.16), 1.0)
	for corner in [Vector2(16, 16), Vector2(W - 16, 16), Vector2(16, H - 16), Vector2(W - 16, H - 16)]:
		var dx := 1.0 if corner.x < W * 0.5 else -1.0
		var dy := 1.0 if corner.y < H * 0.5 else -1.0
		draw_line(corner, corner + Vector2(dx * 16.0, 0.0), Color(0.65, 0.56, 0.4, 0.3), 1.0)
		draw_line(corner, corner + Vector2(0.0, dy * 16.0), Color(0.65, 0.56, 0.4, 0.3), 1.0)


func _draw_vitals() -> void:
	var panel := Rect2(24.0, 22.0, 402.0, 128.0)
	_panel(panel)
	var player := game.player
	if player == null:
		return
	_text(Vector2(48.0, 48.0), "断锋行者", 19, COL_CREAM)
	_text(Vector2(48.0, 64.0), "灰潮庭 · 最后的守火人", 10, COL_MUTED)
	var hp_ratio := clampf(player.hp / HsPlayer.MAX_HP, 0.0, 1.0)
	var stamina_ratio := clampf(player.stamina / HsPlayer.MAX_STAMINA, 0.0, 1.0)
	_bar(Rect2(48.0, 76.0, 348.0, 15.0), hp_ratio, _hp_ghost, COL_HP, "生命 %d / %d" % [int(ceil(player.hp)), int(HsPlayer.MAX_HP)])
	_text(Vector2(48.0, 108.0), "精力", 9, COL_MUTED)
	_bar(Rect2(88.0, 101.0, 308.0, 9.0), stamina_ratio, stamina_ratio, COL_STAMINA, "%d" % int(player.stamina))
	# 余烬瓶
	_text(Vector2(48.0, 128.0), "余烬瓶", 9, COL_MUTED)
	for i in HsPlayer.MAX_HEAL_CHARGES:
		var filled := i < player.heal_charges
		var center := Vector2(104.0 + float(i) * 22.0, 124.0)
		if filled:
			draw_circle(center, 5.5, COL_EMBER)
			draw_circle(center, 3.0, Color(1.0, 0.85, 0.6))
		else:
			draw_arc(center, 5.0, 0.0, TAU, 12, Color(0.45, 0.42, 0.36, 0.8), 1.2)


func _draw_wave_panel() -> void:
	var center_x := W * 0.5
	var text := ""
	var sub := ""
	if game.run_state == HsGame.RunState.BOSS:
		text = "终局 · 潮骸君王"
		sub = "阶段 %d / 3 · 读招、弹反、处决" % game.boss_phase_display()
	else:
		text = "第 %d / 3 波" % (game.wave_index + 1)
		sub = "余敌 %d · 清场后进入下一波" % game.remaining_enemies()
		if game.wave_clear_left > 0.0:
			sub = "潮汐暂歇 · 下一波 %0.1fs" % game.wave_clear_left
	_text(Vector2(center_x - 200.0, 44.0), text, 20, COL_CREAM, HORIZONTAL_ALIGNMENT_CENTER, 400.0)
	_text(Vector2(center_x - 200.0, 63.0), sub, 11, COL_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 400.0)
	draw_line(Vector2(center_x - 90.0, 71.0), Vector2(center_x + 90.0, 71.0), Color(0.6, 0.52, 0.36, 0.3), 1.0)


func _draw_combo() -> void:
	if game.combo_count < 2 or game.combo_timer <= 0.0:
		return
	var alpha := clampf(game.combo_timer / 0.6, 0.0, 1.0)
	_text(Vector2(1010.0, 190.0), "×%d" % game.combo_count, 34, Color(COL_EMBER.r, COL_EMBER.g, COL_EMBER.b, alpha), HORIZONTAL_ALIGNMENT_RIGHT, 220.0)
	_text(Vector2(1010.0, 210.0), "断潮连击", 10, Color(COL_MUTED.r, COL_MUTED.g, COL_MUTED.b, alpha), HORIZONTAL_ALIGNMENT_RIGHT, 220.0)


func _draw_lock_marker() -> void:
	var target: Node3D = game.player.lock_target if game.player != null else null
	if target == null or not is_instance_valid(target):
		return
	var camera := game.camera
	if camera == null:
		return
	var boss_high := target.has_method("is_boss") and bool(target.call("is_boss"))
	var world_pos: Vector3 = target.global_position + Vector3.UP * (2.0 if boss_high else 1.15)
	if camera.is_position_behind(world_pos):
		return
	var screen := camera.unproject_position(world_pos)
	var scale := hud_scale
	screen /= scale
	var dist := game.player.global_position.distance_to(target.global_position)
	var color := COL_TEAL
	var radius := 15.0
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var p: Vector2 = screen + corner * radius
		draw_line(p, p + Vector2(-corner.x * 6.0, 0.0), color, 1.6)
		draw_line(p, p + Vector2(0.0, -corner.y * 6.0), color, 1.6)
	draw_circle(screen, 2.2, Color(color.r, color.g, color.b, 0.9))
	_text(screen + Vector2(-50.0, 34.0), "%0.1fm" % dist, 10, Color(color.r, color.g, color.b, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 100.0)


func _draw_threat() -> void:
	var hint: Dictionary = game.get_threat_hint()
	var text := ""
	var sub := ""
	var parryable := true
	if not hint.is_empty():
		text = String(hint.get("text", ""))
		sub = String(hint.get("sub", ""))
		parryable = bool(hint.get("parryable", true))
	elif _threat_left > 0.0:
		text = _threat_text
		sub = "弹反或翻滚" if _threat_parryable else "不可弹反 · 翻滚闪避"
		parryable = _threat_parryable
	if text == "":
		return
	var color := COL_EMBER if parryable else COL_PURPLE
	var alpha := 0.75 + 0.25 * sin(_time * 10.0)
	_text(Vector2(390.0, 566.0), text, 18, Color(color.r, color.g, color.b, alpha), HORIZONTAL_ALIGNMENT_CENTER, 500.0)
	_text(Vector2(390.0, 586.0), sub, 11, Color(COL_CREAM.r, COL_CREAM.g, COL_CREAM.b, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 500.0)


func _draw_execute_prompt() -> void:
	var target := game.find_execute_target(HsPlayer.EXECUTE_RANGE)
	if target == null:
		return
	var alpha := 0.7 + 0.3 * sin(_time * 7.0)
	draw_circle(Vector2(W * 0.5, 610.0), 16.0, Color(0.03, 0.04, 0.05, 0.7))
	draw_arc(Vector2(W * 0.5, 610.0), 16.0, 0.0, TAU, 24, Color(COL_EMBER.r, COL_EMBER.g, COL_EMBER.b, alpha), 2.0)
	_text(Vector2(W * 0.5 - 60.0, 616.0), "E", 15, Color(COL_CREAM.r, COL_CREAM.g, COL_CREAM.b, alpha), HORIZONTAL_ALIGNMENT_CENTER, 120.0)
	_text(Vector2(W * 0.5 - 120.0, 640.0), "处决窗口", 11, Color(COL_EMBER.r, COL_EMBER.g, COL_EMBER.b, alpha), HORIZONTAL_ALIGNMENT_CENTER, 240.0)


func _draw_boss_bar() -> void:
	if not game.is_boss_bar_visible():
		return
	var boss: HsEnemy = game.boss
	if boss == null:
		return
	var rect := Rect2(330.0, 650.0, 620.0, 18.0)
	draw_rect(Rect2(rect.position - Vector2(2.0, 2.0), rect.size + Vector2(4.0, 4.0)), Color(0.02, 0.03, 0.04, 0.86))
	draw_rect(Rect2(rect.position, rect.size), Color(0.12, 0.1, 0.11, 0.9))
	var ratio := clampf(boss.hp / boss.max_hp, 0.0, 1.0)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * ratio, rect.size.y)), Color(0.82, 0.36, 0.3, 0.95))
	draw_line(Vector2(rect.position.x + rect.size.x * 0.66, rect.position.y), Vector2(rect.position.x + rect.size.x * 0.66, rect.position.y + rect.size.y), Color(0.95, 0.85, 0.65, 0.55), 1.5)
	draw_line(Vector2(rect.position.x + rect.size.x * 0.33, rect.position.y), Vector2(rect.position.x + rect.size.x * 0.33, rect.position.y + rect.size.y), Color(0.95, 0.85, 0.65, 0.55), 1.5)
	_text(Vector2(rect.position.x, rect.position.y - 10.0), "潮骸君王 · 渊牙", 15, COL_CREAM)
	_text(Vector2(rect.position.x + rect.size.x, rect.position.y - 10.0), "阶段 %d / 3" % game.boss_phase_display(), 12, COL_EMBER, HORIZONTAL_ALIGNMENT_RIGHT, 220.0)
	for i in 3:
		var center := Vector2(rect.position.x + rect.size.x * (0.33 * float(i) + 0.165), rect.position.y + rect.size.y + 8.0)
		var active := (i + 1) <= game.boss_phase_display()
		draw_circle(center, 3.0, COL_EMBER if active else Color(0.4, 0.36, 0.32, 0.8))
	# Break 架势条 0–100
	var break_rect := Rect2(rect.position.x, rect.position.y + rect.size.y + 15.0, rect.size.x, 6.0)
	var break_ratio := clampf(boss.break_meter / HsEnemy.BREAK_MAX, 0.0, 1.0)
	draw_rect(Rect2(break_rect.position - Vector2(1.0, 1.0), break_rect.size + Vector2(2.0, 2.0)), Color(0.02, 0.03, 0.04, 0.9))
	draw_rect(break_rect, Color(0.12, 0.15, 0.16, 0.9))
	var break_color := Color(0.95, 0.78, 0.4, 0.95) if boss.broken_time > 0.0 else Color(0.36, 0.86, 0.9, 0.95)
	draw_rect(Rect2(break_rect.position, Vector2(break_rect.size.x * break_ratio, break_rect.size.y)), break_color)
	var break_label := "架势 %d%%" % int(round(break_ratio * 100.0))
	if boss.broken_time > 0.0:
		break_label = "破防 %.1fs · 伤害 +50%%" % boss.broken_time
	_text(Vector2(rect.position.x, break_rect.position.y + 16.0), break_label, 10, break_color, HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x)


func _draw_damage_numbers() -> void:
	var camera := game.camera
	if camera == null or game.fx == null:
		return
	var visible_count := 0
	for i in HsFx.DAMAGE_POOL:
		var life: float = game.fx.dn_life[i]
		if life <= 0.0:
			continue
		var max_life: float = maxf(game.fx.dn_max_life[i], 0.01)
		var t := clampf(life / max_life, 0.0, 1.0)
		var world: Vector3 = game.fx.dn_pos[i] + Vector3.UP * (1.1 * (1.0 - t))
		if camera.is_position_behind(world):
			continue
		var screen := camera.unproject_position(world) / maxf(hud_scale, 0.001)
		var alpha := clampf(t / 0.28, 0.0, 1.0)
		var size := 34 if game.fx.dn_crit[i] == 1 else 25
		var color: Color = game.fx.dn_color[i]
		color.a *= alpha
		var text := str(game.fx.dn_value[i])
		draw_string_outline(font_ui, screen + Vector2(-50.0, -6.0), text, HORIZONTAL_ALIGNMENT_CENTER, 100.0, size, 5, Color(0.02, 0.03, 0.04, 0.9 * alpha))
		draw_string(font_ui, screen + Vector2(-50.0, -6.0), text, HORIZONTAL_ALIGNMENT_CENTER, 100.0, size, color)
		visible_count += 1
	game.fx.note_visible_damage_numbers(visible_count)


func _draw_banner() -> void:
	if _banner_left <= 0.0:
		return
	var t := _banner_left / maxf(_banner_total, 0.01)
	var alpha := clampf(t * 3.0, 0.0, 1.0) * clampf((1.0 - t) * 6.0 + 0.25, 0.0, 1.0)
	alpha = minf(alpha, 1.0)
	draw_rect(Rect2(0.0, 214.0, W, 92.0), Color(0.02, 0.03, 0.04, 0.42 * alpha))
	draw_line(Vector2(430.0, 214.0), Vector2(850.0, 214.0), Color(0.65, 0.56, 0.4, 0.5 * alpha), 1.0)
	draw_line(Vector2(430.0, 306.0), Vector2(850.0, 306.0), Color(0.65, 0.56, 0.4, 0.5 * alpha), 1.0)
	_text(Vector2(240.0, 264.0), _banner_text, 30, Color(_banner_color.r, _banner_color.g, _banner_color.b, alpha), HORIZONTAL_ALIGNMENT_CENTER, 800.0)
	if _banner_sub != "":
		_text(Vector2(240.0, 290.0), _banner_sub, 12, Color(COL_CREAM.r, COL_CREAM.g, COL_CREAM.b, 0.8 * alpha), HORIZONTAL_ALIGNMENT_CENTER, 800.0)


func _draw_toast() -> void:
	if _toast_left <= 0.0 or _toast_text == "":
		return
	var alpha := clampf(_toast_left / minf(_toast_total, 0.3), 0.0, 1.0)
	_text(Vector2(390.0, 94.0), _toast_text, 13, Color(_toast_color.r, _toast_color.g, _toast_color.b, alpha), HORIZONTAL_ALIGNMENT_CENTER, 500.0)


func _draw_controls() -> void:
	var base := Vector2(24.0, 690.0)
	_text(base, "WASD 移动 · 鼠标环绕 · V 切换 2.5D/三人称 · Q/Tab 锁定 · Shift 冲刺", 10, Color(COL_MUTED.r, COL_MUTED.g, COL_MUTED.b, 0.9))
	_text(base + Vector2(0.0, 15.0), "左键 四段轻击（末段回旋斩）· F 重击 · 右键 举盾/弹反 · 空格 翻滚 · E 处决 · H 余烬 · R 重试 · Esc 暂停", 10, Color(COL_MUTED.r, COL_MUTED.g, COL_MUTED.b, 0.75))


func _draw_intro() -> void:
	if _intro_left <= 0.0:
		return
	var alpha := clampf(_intro_left / 2.0, 0.0, 1.0) * 0.85
	_text(Vector2(W * 0.5 - 300.0, 120.0), "灰潮庭 · 三波潮骸之后，君王苏醒", 14, Color(COL_CREAM.r, COL_CREAM.g, COL_CREAM.b, alpha), HORIZONTAL_ALIGNMENT_CENTER, 600.0)


func _draw_low_hp() -> void:
	if game.player == null:
		return
	var ratio := game.player.hp / HsPlayer.MAX_HP
	if ratio > 0.32:
		return
	var strength := (0.32 - ratio) / 0.32
	var pulse := 0.5 + 0.5 * sin(_time * 5.0)
	var color := Color(0.55, 0.08, 0.08, 0.35 * strength * (0.5 + pulse * 0.5))
	draw_rect(Rect2(0.0, 0.0, W, H), color)


func _draw_flash() -> void:
	if _parry_flash > 0.0:
		var a := clampf(_parry_flash / 0.28, 0.0, 1.0)
		draw_rect(Rect2(0.0, 0.0, W, H), Color(1.0, 0.86, 0.55, 0.16 * a))
		draw_arc(Vector2(W * 0.5, H * 0.45), 140.0 * (1.4 - a), 0.0, TAU, 48, Color(1.0, 0.8, 0.4, 0.5 * a), 2.0)
	if _hit_flash > 0.0:
		var a2 := clampf(_hit_flash / 0.35, 0.0, 1.0)
		draw_rect(Rect2(0.0, 0.0, W, H), Color(0.6, 0.05, 0.05, 0.2 * a2))
	if _perfect_flash > 0.0:
		var a3 := clampf(_perfect_flash / 0.32, 0.0, 1.0)
		draw_rect(Rect2(0.0, 0.0, W, H), Color(0.25, 0.9, 0.82, 0.08 * a3))
		draw_arc(Vector2(W * 0.5, H * 0.5), 170.0 * (1.5 - a3), 0.0, TAU, 56, Color(0.5, 0.95, 0.9, 0.55 * a3), 2.0)


func _draw_death() -> void:
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.05, 0.01, 0.015, 0.55))
	_text(Vector2(240.0, 330.0), "你已陨落", 54, Color(0.86, 0.72, 0.62, 0.96), HORIZONTAL_ALIGNMENT_CENTER, 800.0)
	_text(Vector2(240.0, 364.0), "按 R 立即重试 · %0.1fs 后回到第 %d 波检查点" % [game.death_timer, game.checkpoint_wave + 1], 13, COL_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 800.0)
	_text(Vector2(240.0, 390.0), "潮骸会重置，已击败的波次保留", 10, Color(COL_MUTED.r, COL_MUTED.g, COL_MUTED.b, 0.7), HORIZONTAL_ALIGNMENT_CENTER, 800.0)


func _draw_victory() -> void:
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.015, 0.035, 0.04, 0.72))
	_text(Vector2(240.0, 240.0), "潮汐止息", 56, Color(0.72, 0.95, 0.86), HORIZONTAL_ALIGNMENT_CENTER, 800.0)
	_text(Vector2(240.0, 274.0), "潮骸君王倒下了，灰潮庭重归寂静", 14, COL_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 800.0)
	var stats := [
		"用时 %s" % _format_time(game.run_time),
		"击杀 %d" % game.total_kills,
		"陨落 %d" % game.deaths,
		"弹反 %d" % game.player.parry_success_count,
		"完美闪避 %d" % game.player.perfect_dodge_count,
		"处决 %d" % game.player.executions,
		"破防 %d" % game.break_count,
	]
	for i in stats.size():
		var col := i % 2
		var row := i / 2
		_text(Vector2(430.0 + float(col) * 230.0, 342.0 + float(row) * 34.0), String(stats[i]), 15, COL_CREAM, HORIZONTAL_ALIGNMENT_LEFT, 220.0)
	_text(Vector2(240.0, 470.0), "按 R 开始新一轮", 13, COL_EMBER, HORIZONTAL_ALIGNMENT_CENTER, 800.0)


func _draw_pause() -> void:
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.02, 0.03, 0.04, 0.62))
	_text(Vector2(240.0, 320.0), "暂停", 46, COL_CREAM, HORIZONTAL_ALIGNMENT_CENTER, 800.0)
	_text(Vector2(240.0, 356.0), "Esc 继续 · R 回到本波检查点", 13, COL_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 800.0)
	_text(Vector2(240.0, 382.0), "左键轻击 / F 重击 / 右键格挡·弹反 / 空格翻滚 / E 处决 / H 余烬", 11, Color(COL_MUTED.r, COL_MUTED.g, COL_MUTED.b, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 800.0)


func _format_time(seconds: float) -> String:
	var total := int(seconds)
	return "%02d:%02d" % [total / 60, total % 60]


# ------------------------------------------------------------------ 绘制工具

func _panel(rect: Rect2) -> void:
	draw_rect(rect, COL_INK)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, 1.0)), Color(COL_BORDER.r, COL_BORDER.g, COL_BORDER.b, 0.55))
	draw_rect(Rect2(rect.position + Vector2(0.0, rect.size.y - 1.0), Vector2(rect.size.x, 1.0)), Color(COL_BORDER.r, COL_BORDER.g, COL_BORDER.b, 0.35))
	draw_line(rect.position + Vector2(8.0, 7.0), rect.position + Vector2(22.0, 7.0), Color(0.75, 0.62, 0.4, 0.6), 1.0)


func _bar(rect: Rect2, ratio: float, ghost: float, color: Color, label: String) -> void:
	draw_rect(Rect2(rect.position - Vector2(1.0, 1.0), rect.size + Vector2(2.0, 2.0)), Color(0.02, 0.03, 0.04, 0.9))
	draw_rect(rect, Color(0.13, 0.14, 0.15, 0.9))
	if ghost > ratio:
		draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(ghost, 0.0, 1.0), rect.size.y)), Color(0.78, 0.74, 0.66, 0.35))
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(ratio, 0.0, 1.0), rect.size.y)), color)
	draw_line(rect.position + Vector2(0.0, 1.0), rect.position + Vector2(rect.size.x, 1.0), Color(1.0, 0.95, 0.85, 0.22), 1.0)
	_text(rect.position + Vector2(6.0, rect.size.y + 4.0), label, 9, COL_CREAM)


func _text(pos: Vector2, text: String, font_size: int, color: Color, alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	draw_string(font_ui, pos, text, alignment, width, font_size, color)
