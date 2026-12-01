class_name HsHud
extends Control

# 《灰潮 · 断锋》P0-4 UI kit：8px 网格、360×96 玩家面板、52% 屏宽 Boss 条、
# 14×2px 敌人血条、12 个 40×40 图标 + 2px 品质框、OFL 中文字体与字号阶梯。
# 全部在单个 CanvasItem 上绘制；暗角/闪白/伤害数字共用这一层，不产生额外 Control 节点。

const W := 1280.0
const H := 720.0
const PAD := 24.0
const GRID := 8.0

# 美术 brief §1 UI 色板
const COL_GLASS := Color(0.047, 0.071, 0.078, 0.72)  # #0c1214 α0.72
const COL_HAIRLINE := Color(0.227, 0.275, 0.294)     # #3a464b
const COL_GOLD := Color(0.784, 0.702, 0.478, 0.50)   # #c8b37a α0.5
const COL_CREAM := Color(0.949, 0.937, 0.902)        # #f2efe6
const COL_SECONDARY := Color(0.725, 0.769, 0.761)    # #b9c4c2
const COL_HINT := Color(0.851, 0.886, 0.875)         # #d9e2df
const COL_HP := Color(0.78, 0.32, 0.29)
const COL_STAMINA := Color(0.85, 0.68, 0.34)
const COL_EMBER := Color(0.94, 0.62, 0.30)
const COL_TEAL := Color(0.31, 0.87, 0.76)
const COL_TEAL_HI := Color(0.73, 1.0, 0.94)
const COL_PURPLE := Color(0.69, 0.42, 1.0)
const COL_GOLD_HI := Color(1.0, 0.847, 0.42)         # #ffd86b
const COL_DARK := Color(0.02, 0.028, 0.035)

# 字号阶梯 @720p（brief §2 P0-4）
const FS_H1 := 24
const FS_H2 := 18
const FS_BODY := 13
const FS_NUM := 16
const FS_HINT := 12

const ICON_CELL := 44
const ICON_COLS := 6

var game: HsGame
var font_ui: Font
var font_title: Font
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
var _threat_left := 0.0
var _threat_parryable := true
var _parry_flash := 0.0
var _hit_flash := 0.0
var _perfect_flash := 0.0
var _break_flash := 0.0
var _execute_flash := 0.0
var _execute_dark := 0.0
var _intro_left := 8.0
var _boss_bar_t := 0.0
var _boss_bar_was_visible := false
var _icons: Texture2D
var _vignette: Texture2D
var _panel_styles: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	font_ui = _load_font("res://assets/ui/fonts/noto_sans_sc_500.ttf", 500)
	font_title = _load_font("res://assets/ui/fonts/noto_serif_sc_700.ttf", 700)
	_icons = _load_texture("res://assets/ui/hud_icons.png")
	_vignette = HsMeshKit.vignette_texture(256, 0.9)
	_build_styles()


func _load_font(path: String, fallback_weight: int) -> Font:
	if FileAccess.file_exists(path):
		var font := FontFile.new()
		var err := font.load_dynamic_font(path)
		if err == OK:
			return font
	return HsMeshKit.chinese_font(fallback_weight)


func _load_texture(path: String) -> Texture2D:
	if not FileAccess.file_exists(path):
		return null
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	if image == null or image.is_empty():
		return null
	return ImageTexture.create_from_image(image)


func _build_styles() -> void:
	# 9-patch 面板纹理：外金线 + 内发丝线 + 黑玻璃一次绘制（1 dc/面板）。
	var tex := _load_texture("res://assets/ui/panel_glass.png")
	if tex == null:
		return
	for a in [0.42, 0.55, 0.75, 0.8, 1.0]:
		var style := StyleBoxTexture.new()
		style.texture = tex
		style.set_texture_margin_all(8.0)
		style.modulate_color = Color(1.0, 1.0, 1.0, float(a))
		_panel_styles[a] = style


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


func flash_break() -> void:
	_break_flash = 0.5


func flash_execute() -> void:
	_execute_flash = 0.22
	_execute_dark = 0.4


func clear_overlays() -> void:
	_banner_left = 0.0
	_banner_text = ""
	_banner_sub = ""
	_toast_left = 0.0
	_toast_text = ""
	_threat_left = 0.0
	_intro_left = 0.0
	_execute_flash = 0.0
	_execute_dark = 0.0
	_break_flash = 0.0
	_boss_bar_t = 0.0
	_boss_bar_was_visible = false


func _process(delta: float) -> void:
	_time += delta
	_intro_left = maxf(0.0, _intro_left - delta)
	_banner_left = maxf(0.0, _banner_left - delta)
	_toast_left = maxf(0.0, _toast_left - delta)
	_threat_left = maxf(0.0, _threat_left - delta)
	_parry_flash = maxf(0.0, _parry_flash - delta)
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_perfect_flash = maxf(0.0, _perfect_flash - delta)
	_break_flash = maxf(0.0, _break_flash - delta)
	_execute_flash = maxf(0.0, _execute_flash - delta)
	_execute_dark = maxf(0.0, _execute_dark - delta * 2.0)
	if game != null and game.player != null:
		var ratio := clampf(game.player.hp / HsPlayer.MAX_HP, 0.0, 1.0)
		_hp_ghost = lerpf(_hp_ghost, ratio, clampf(delta * 3.0, 0.0, 1.0))
	# Boss 条 0.6s 展开（P0-4）
	var boss_visible := game != null and game.is_boss_bar_visible()
	if boss_visible:
		if not _boss_bar_was_visible:
			_boss_bar_t = 0.0
		_boss_bar_t = minf(1.0, _boss_bar_t + delta / 0.6)
	else:
		_boss_bar_t = 0.0
	_boss_bar_was_visible = boss_visible
	queue_redraw()


func _draw() -> void:
	var viewport_size := size
	if viewport_size.x <= 0.0:
		viewport_size = Vector2(W, H)
	hud_scale = viewport_size.x / W
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(hud_scale, hud_scale))
	_draw_vignette()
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
	_draw_frame_marks()
	_draw_vitals()
	_draw_wave_panel()
	_draw_combo()
	_draw_enemy_bars()
	_draw_lock_marker()
	_draw_threat()
	_draw_execute_prompt()
	_draw_boss_bar()
	_draw_damage_numbers()
	_draw_banner()
	_draw_toast()
	_draw_hotbar()
	_draw_controls()
	_draw_intro()
	_draw_low_hp()
	_draw_flash()
	if show_fps:
		var fps := Engine.get_frames_per_second()
		var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		_text(Vector2(1256.0 - 180.0, 20.0), "%d FPS · %d DC" % [fps, dc], FS_HINT, Color(COL_SECONDARY.r, COL_SECONDARY.g, COL_SECONDARY.b, 0.7), HORIZONTAL_ALIGNMENT_RIGHT, 180.0)


func _draw_vignette() -> void:
	if _vignette == null:
		return
	var tint := Color(0.02, 0.03, 0.05, 0.16)
	if game != null and (game.run_state == HsGame.RunState.BOSS or game.level.is_boss_mood()):
		tint = Color(0.10, 0.05, 0.16, 0.20)
	tint.a += _execute_dark * 0.25
	draw_texture_rect(_vignette, Rect2(0.0, 0.0, W, H), false, tint)


func _draw_frame_marks() -> void:
	for corner in [Vector2(PAD, PAD), Vector2(W - PAD, PAD), Vector2(PAD, H - PAD), Vector2(W - PAD, H - PAD)]:
		var dx := 1.0 if corner.x < W * 0.5 else -1.0
		var dy := 1.0 if corner.y < H * 0.5 else -1.0
		draw_line(corner, corner + Vector2(dx * 16.0, 0.0), Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.28), 1.0)
		draw_line(corner, corner + Vector2(0.0, dy * 16.0), Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.28), 1.0)


# ------------------------------------------------------------------ 玩家面板 360×96

func _draw_vitals() -> void:
	var panel := Rect2(PAD, PAD, 360.0, 96.0)
	_round_panel(panel)
	var player := game.player
	if player == null:
		return
	_text(Vector2(48.0, 46.0), "断锋行者", FS_H2, COL_CREAM)
	_text(Vector2(48.0, 62.0), "灰潮庭 · 最后的守火人", FS_HINT, COL_SECONDARY)
	_text(Vector2(160.0, 46.0), "%d / %d" % [int(ceil(player.hp)), int(HsPlayer.MAX_HP)], FS_NUM, COL_CREAM, HORIZONTAL_ALIGNMENT_RIGHT, 200.0)
	var hp_ratio := clampf(player.hp / HsPlayer.MAX_HP, 0.0, 1.0)
	var stamina_ratio := clampf(player.stamina / HsPlayer.MAX_STAMINA, 0.0, 1.0)
	_bar(Rect2(48.0, 70.0, 312.0, 12.0), hp_ratio, _hp_ghost, COL_HP)
	_bar(Rect2(48.0, 90.0, 232.0, 8.0), stamina_ratio, stamina_ratio, COL_STAMINA)
	_text(Vector2(288.0, 100.0), "精力 %d" % int(player.stamina), FS_HINT, COL_SECONDARY, HORIZONTAL_ALIGNMENT_RIGHT, 72.0)
	# 余烬瓶 12px
	_text(Vector2(48.0, 112.0), "余烬瓶", FS_HINT, COL_SECONDARY)
	for i in HsPlayer.MAX_HEAL_CHARGES:
		var filled := i < player.heal_charges
		var center := Vector2(100.0 + float(i) * 16.0, 107.0)
		if filled:
			draw_circle(center, 5.0, COL_EMBER)
			draw_circle(center, 2.6, Color(1.0, 0.88, 0.68))
		else:
			draw_arc(center, 4.6, 0.0, TAU, 12, Color(COL_SECONDARY.r, COL_SECONDARY.g, COL_SECONDARY.b, 0.8), 1.2)
	_text(Vector2(160.0, 112.0), "%d / %d" % [player.heal_charges, HsPlayer.MAX_HEAL_CHARGES], FS_HINT, COL_SECONDARY, HORIZONTAL_ALIGNMENT_RIGHT, 200.0)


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
	_text(Vector2(center_x - 200.0, 44.0), text, FS_H2, COL_CREAM, HORIZONTAL_ALIGNMENT_CENTER, 400.0)
	_text(Vector2(center_x - 200.0, 62.0), sub, FS_HINT, COL_SECONDARY, HORIZONTAL_ALIGNMENT_CENTER, 400.0)
	draw_line(Vector2(center_x - 96.0, 70.0), Vector2(center_x + 96.0, 70.0), Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.32), 1.0)


func _draw_combo() -> void:
	if game.combo_count < 2 or game.combo_timer <= 0.0:
		return
	var alpha := clampf(game.combo_timer / 0.6, 0.0, 1.0)
	_text(Vector2(1010.0, 190.0), "×%d" % game.combo_count, FS_H1, Color(COL_EMBER.r, COL_EMBER.g, COL_EMBER.b, alpha), HORIZONTAL_ALIGNMENT_RIGHT, 220.0)
	_text(Vector2(1010.0, 208.0), "断潮连击", FS_HINT, Color(COL_SECONDARY.r, COL_SECONDARY.g, COL_SECONDARY.b, alpha), HORIZONTAL_ALIGNMENT_RIGHT, 220.0)


func _draw_lock_marker() -> void:
	var target: Node3D = game.player.lock_target if game.player != null else null
	if target == null or not is_instance_valid(target):
		return
	var camera := game.camera
	if camera == null:
		return
	var boss_high := target.has_method("is_boss") and bool(target.call("is_boss"))
	var world_pos: Vector3 = target.global_position + Vector3.UP * (2.8 if boss_high else 1.25)
	if camera.is_position_behind(world_pos):
		return
	var screen := camera.unproject_position(world_pos) / maxf(hud_scale, 0.001)
	var dist := game.player.global_position.distance_to(target.global_position)
	var color := COL_TEAL
	var radius := 15.0
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var p: Vector2 = screen + corner * radius
		draw_line(p, p + Vector2(-corner.x * 6.0, 0.0), color, 1.6)
		draw_line(p, p + Vector2(0.0, -corner.y * 6.0), color, 1.6)
	draw_circle(screen, 2.2, Color(color.r, color.g, color.b, 0.9))
	_text(screen + Vector2(-50.0, 34.0), "%0.1fm" % dist, FS_HINT, Color(color.r, color.g, color.b, 0.9), HORIZONTAL_ALIGNMENT_CENTER, 100.0)


# ------------------------------------------------------------------ 敌人血条 14×2px

func _draw_enemy_bars() -> void:
	var camera := game.camera
	if camera == null or game.enemies == null:
		return
	for enemy in game.enemies:
		if enemy == null or not is_instance_valid(enemy) or not enemy.is_alive() or enemy.is_boss():
			continue
		var dist := game.player.global_position.distance_to(enemy.global_position)
		var ratio := clampf(enemy.hp / enemy.max_hp, 0.0, 1.0)
		if ratio > 0.995 and dist > 6.0:
			continue
		var world := enemy.global_position + Vector3.UP * (1.85 * enemy._model_scale + 0.35)
		if camera.is_position_behind(world):
			continue
		var screen := camera.unproject_position(world) / maxf(hud_scale, 0.001)
		var rect := Rect2(screen.x - 7.0, screen.y, 14.0, 2.0)
		draw_rect(Rect2(rect.position - Vector2(1.0, 1.0), rect.size + Vector2(2.0, 2.0)), Color(0.02, 0.03, 0.04, 0.8))
		draw_rect(rect, Color(0.08, 0.10, 0.11, 0.8))
		var fill_color := Color(0.82, 0.36, 0.30, 0.95)
		if enemy.broken_time > 0.0:
			fill_color = COL_GOLD_HI
		elif enemy.state == HsEnemy.State.STAGGER:
			fill_color = COL_TEAL
		draw_rect(Rect2(rect.position, Vector2(maxf(1.0, rect.size.x * ratio), rect.size.y)), fill_color)
		if dist <= 8.0:
			_text(Vector2(screen.x - 60.0, screen.y - 5.0), enemy.display_name, FS_HINT, Color(COL_CREAM.r, COL_CREAM.g, COL_CREAM.b, 0.9), HORIZONTAL_ALIGNMENT_CENTER, 120.0)
		var break_ratio := clampf(enemy.break_meter / HsEnemy.BREAK_MAX, 0.0, 1.0)
		if break_ratio > 0.02:
			var break_rect := Rect2(screen.x - 7.0, screen.y + 4.0, 14.0, 1.0)
			draw_rect(break_rect, Color(0.06, 0.08, 0.09, 0.8))
			draw_rect(Rect2(break_rect.position, Vector2(maxf(1.0, 14.0 * break_ratio), 1.0)), COL_TEAL if enemy.broken_time <= 0.0 else COL_GOLD_HI)


# ------------------------------------------------------------------ 提示 / 处决 / Boss 条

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
	var alpha := 0.8 + 0.2 * sin(_time * 10.0)
	_text(Vector2(390.0, 556.0), text, FS_H2, Color(color.r, color.g, color.b, alpha), HORIZONTAL_ALIGNMENT_CENTER, 500.0, 4)
	_text(Vector2(390.0, 576.0), sub, FS_HINT, Color(COL_CREAM.r, COL_CREAM.g, COL_CREAM.b, 0.9), HORIZONTAL_ALIGNMENT_CENTER, 500.0, 3)


func _draw_execute_prompt() -> void:
	var target := game.find_execute_target(HsPlayer.EXECUTE_RANGE)
	if target == null:
		return
	var alpha := 0.75 + 0.25 * sin(_time * 7.0)
	var base := Vector2(W * 0.5 - 70.0, 600.0)
	_round_panel(Rect2(base.x - 12.0, base.y - 6.0, 164.0, 40.0), 0.55)
	_keycap(Vector2(base.x, base.y), "E")
	_text(Vector2(base.x + 30.0, base.y + 15.0), "处决窗口", FS_BODY, Color(COL_GOLD_HI.r, COL_GOLD_HI.g, COL_GOLD_HI.b, alpha))
	_text(Vector2(base.x + 30.0, base.y + 29.0), "失衡/Break 目标", FS_HINT, COL_SECONDARY)


func _draw_boss_bar() -> void:
	if not game.is_boss_bar_visible():
		return
	var boss: HsEnemy = game.boss
	if boss == null:
		return
	var t := _boss_bar_t
	var ease_t := 1.0 - pow(1.0 - t, 3.0)
	var full_w := W * 0.52
	var bar_w := maxf(24.0, full_w * ease_t)
	var rect := Rect2((W - full_w) * 0.5, 662.0, bar_w, 16.0)
	_text(Vector2((W - full_w) * 0.5, 646.0), "潮骸君王 · 渊牙", FS_H2, COL_CREAM)
	var ratio := clampf(boss.hp / boss.max_hp, 0.0, 1.0)
	_text(Vector2((W + full_w) * 0.5, 646.0), "%d / %d" % [int(ceil(boss.hp)), int(boss.max_hp)], 14, COL_CREAM, HORIZONTAL_ALIGNMENT_RIGHT, 220.0)
	draw_rect(Rect2(rect.position - Vector2(2.0, 2.0), rect.size + Vector2(4.0, 4.0)), Color(0.02, 0.03, 0.04, 0.88))
	draw_rect(rect, Color(0.07, 0.06, 0.075, 0.92))
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * ratio, rect.size.y)), Color(0.76, 0.30, 0.30, 0.96))
	draw_line(rect.position, rect.position + Vector2(rect.size.x, 0.0), Color(COL_GOLD_HI.r, COL_GOLD_HI.g, COL_GOLD_HI.b, 0.45), 1.0)
	for f in [0.33, 0.66]:
		var x := rect.position.x + full_w * float(f)
		if x <= rect.position.x + bar_w:
			draw_line(Vector2(x, rect.position.y - 1.0), Vector2(x, rect.position.y + rect.size.y + 1.0), Color(COL_GOLD_HI.r, COL_GOLD_HI.g, COL_GOLD_HI.b, 0.65), 1.0)
	for i in 3:
		var center := Vector2(rect.position.x + full_w * (0.33 * float(i) + 0.165), rect.position.y + rect.size.y + 9.0)
		var active := (i + 1) <= game.boss_phase_display()
		draw_circle(center, 3.0, COL_EMBER if active else Color(0.4, 0.36, 0.32, 0.8))
	var break_rect := Rect2(rect.position.x, rect.position.y + rect.size.y + 15.0, bar_w, 6.0)
	var break_ratio := clampf(boss.break_meter / HsEnemy.BREAK_MAX, 0.0, 1.0)
	draw_rect(Rect2(break_rect.position - Vector2(1.0, 1.0), break_rect.size + Vector2(2.0, 2.0)), Color(0.02, 0.03, 0.04, 0.9))
	draw_rect(break_rect, Color(0.10, 0.13, 0.14, 0.9))
	var break_color := COL_GOLD_HI if boss.broken_time > 0.0 else COL_TEAL
	draw_rect(Rect2(break_rect.position, Vector2(break_rect.size.x * break_ratio, break_rect.size.y)), break_color)
	var break_label := "架势 %d%%" % int(round(break_ratio * 100.0))
	if boss.broken_time > 0.0:
		break_label = "破防 %.1fs · 伤害 +50%%" % boss.broken_time
	_text(Vector2(rect.position.x, break_rect.position.y + 16.0), break_label, FS_HINT, break_color, HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x)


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
		var crit := game.fx.dn_crit[i] == 1
		var base_size := 36 if crit else 24
		var age := 1.0 - t
		var pop := clampf(1.0 - age / 0.16, 0.0, 1.0)
		var size := int(round(float(base_size) * (1.0 + 0.2 * pop)))
		var color: Color = game.fx.dn_color[i]
		color.a *= alpha
		var text := str(game.fx.dn_value[i])
		draw_string_outline(font_ui, screen + Vector2(-60.0, -6.0), text, HORIZONTAL_ALIGNMENT_CENTER, 120.0, size, 3, Color(0.02, 0.03, 0.04, 0.92 * alpha))
		draw_string(font_ui, screen + Vector2(-60.0, -6.0), text, HORIZONTAL_ALIGNMENT_CENTER, 120.0, size, color)
		visible_count += 1
	game.fx.note_visible_damage_numbers(visible_count)


# ------------------------------------------------------------------ 横幅 / 控制 / 覆盖层

func _draw_banner() -> void:
	if _banner_left <= 0.0:
		return
	var t := _banner_left / maxf(_banner_total, 0.01)
	var alpha := clampf(t * 3.0, 0.0, 1.0) * clampf((1.0 - t) * 6.0 + 0.25, 0.0, 1.0)
	alpha = minf(alpha, 1.0)
	_round_panel(Rect2(300.0, 206.0, 680.0, 96.0), 0.55 * alpha)
	draw_line(Vector2(420.0, 214.0), Vector2(860.0, 214.0), Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.6 * alpha), 1.0)
	draw_line(Vector2(420.0, 294.0), Vector2(860.0, 294.0), Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.6 * alpha), 1.0)
	draw_string(font_title, Vector2(300.0, 258.0), _banner_text, HORIZONTAL_ALIGNMENT_CENTER, 680.0, FS_H1 + 6, Color(_banner_color.r, _banner_color.g, _banner_color.b, alpha))
	if _banner_sub != "":
		_text(Vector2(300.0, 286.0), _banner_sub, FS_BODY, Color(COL_CREAM.r, COL_CREAM.g, COL_CREAM.b, 0.85 * alpha), HORIZONTAL_ALIGNMENT_CENTER, 680.0)


func _draw_toast() -> void:
	if _toast_left <= 0.0 or _toast_text == "":
		return
	var alpha := clampf(_toast_left / minf(_toast_total, 0.3), 0.0, 1.0)
	_text(Vector2(390.0, 94.0), _toast_text, FS_BODY, Color(_toast_color.r, _toast_color.g, _toast_color.b, alpha), HORIZONTAL_ALIGNMENT_CENTER, 500.0, 4)


func _draw_controls() -> void:
	var top := 662.0
	draw_rect(Rect2(16.0, top - 8.0, 960.0, 48.0), Color(0.02, 0.03, 0.04, 0.35))
	_round_panel(Rect2(16.0, top - 8.0, 960.0, 48.0), 0.42)
	var entries := [
		["WASD", "移动"], ["LMB", "四段轻击"], ["RMB", "格挡/弹反"], ["空格", "翻滚"],
		["F", "重击"], ["E", "处决"], ["H", "余烬"], ["Q", "锁定"], ["V", "镜头"],
	]
	var x := 28.0
	for entry in entries:
		var key: String = entry[0]
		var cap_w := maxf(20.0, 10.0 + 7.0 * float(key.length()))
		_keycap(Vector2(x, top), key, cap_w)
		x += cap_w + 6.0
		_text(Vector2(x, top + 15.0), String(entry[1]), FS_BODY, COL_HINT)
		x += 14.0 + 13.0 * float(String(entry[1]).length())
	_text(Vector2(28.0, top + 36.0), "Shift 冲刺 · 1 余烬瓶 · R 重试 · Esc 暂停 · 默认 2.5D 俯视", FS_HINT, COL_SECONDARY)


func _draw_hotbar() -> void:
	if _icons == null:
		return
	var cell := 44.0
	var start := Vector2(W - PAD - float(ICON_COLS) * cell, 470.0)
	# 整个 264×88 图集一次绘制（12 个 40×40 图标 + 2px 品质框）= 1 draw call；
	# 键位标签仍逐个绘制，但不再为每个图标单独打一次纹理 draw。
	draw_texture_rect(_icons, Rect2(start, Vector2(float(ICON_COLS) * cell, 88.0)), false, Color.WHITE)
	var keys := ["LMB", "F", "空格", "RMB", "E", "H", "Q", "冲刺", "Esc", "生命", "精力", "波次"]
	for i in 12:
		var col := i % ICON_COLS
		var row := i / ICON_COLS
		var pos := start + Vector2(float(col) * cell, float(row) * (cell + 14.0))
		_text(pos + Vector2(0.0, cell + 11.0), String(keys[i]), FS_HINT, COL_HINT, HORIZONTAL_ALIGNMENT_CENTER, cell)


func _draw_intro() -> void:
	if _intro_left <= 0.0:
		return
	var alpha := clampf(_intro_left / 2.0, 0.0, 1.0) * 0.85
	_text(Vector2(W * 0.5 - 300.0, 120.0), "灰潮庭 · 三波潮骸之后，君王苏醒", FS_BODY, Color(COL_CREAM.r, COL_CREAM.g, COL_CREAM.b, alpha), HORIZONTAL_ALIGNMENT_CENTER, 600.0)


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
		# 弹反：1 帧白金屏闪（α 0.12）+ 金环
		draw_rect(Rect2(0.0, 0.0, W, H), Color(1.0, 0.94, 0.76, 0.12 * a))
		draw_arc(Vector2(W * 0.5, H * 0.45), 150.0 * (1.6 - a), 0.0, TAU, 64, Color(1.0, 0.86, 0.55, 0.55 * a), 3.0)
	if _hit_flash > 0.0:
		var a2 := clampf(_hit_flash / 0.35, 0.0, 1.0)
		draw_rect(Rect2(0.0, 0.0, W, H), Color(0.72, 0.92, 1.0, 0.10 * a2))
		draw_rect(Rect2(0.0, 0.0, W, H), Color(0.6, 0.05, 0.05, 0.16 * a2))
	if _perfect_flash > 0.0:
		var a3 := clampf(_perfect_flash / 0.32, 0.0, 1.0)
		draw_rect(Rect2(0.0, 0.0, W, H), Color(0.25, 0.9, 0.82, 0.08 * a3))
		draw_arc(Vector2(W * 0.5, H * 0.5), 170.0 * (1.5 - a3), 0.0, TAU, 64, Color(0.5, 0.95, 0.9, 0.55 * a3), 2.0)
	if _break_flash > 0.0:
		var ab := clampf(_break_flash / 0.5, 0.0, 1.0)
		draw_rect(Rect2(0.0, 0.0, W, H), Color(0.18, 0.86, 0.78, 0.26 * ab))
		draw_arc(Vector2(W * 0.5, H * 0.5), 240.0 * (1.6 - ab), 0.0, TAU, 72, Color(0.55, 1.0, 0.92, 0.5 * ab), 3.0)
	if _execute_flash > 0.0:
		var a4 := clampf(_execute_flash / 0.22, 0.0, 1.0)
		draw_rect(Rect2(0.0, 0.0, W, H), Color(1.0, 0.98, 0.94, 0.16 * a4))
	if _execute_dark > 0.0:
		draw_rect(Rect2(0.0, 0.0, W, H), Color(0.02, 0.01, 0.03, 0.10 * _execute_dark))


func _draw_death() -> void:
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.03, 0.01, 0.015, 0.62))
	_round_panel(Rect2(340.0, 276.0, 600.0, 168.0), 0.75)
	draw_string(font_title, Vector2(340.0, 330.0), "你已陨落", HORIZONTAL_ALIGNMENT_CENTER, 600.0, FS_H1 + 8, Color(0.88, 0.72, 0.64, 0.98))
	_text(Vector2(340.0, 362.0), "按 R 立即重试 · %0.1fs 后回到第 %d 波检查点" % [game.death_timer, game.checkpoint_wave + 1], FS_BODY, COL_SECONDARY, HORIZONTAL_ALIGNMENT_CENTER, 600.0)
	_text(Vector2(340.0, 386.0), "潮骸会重置，已击败的波次保留", FS_HINT, Color(COL_SECONDARY.r, COL_SECONDARY.g, COL_SECONDARY.b, 0.75), HORIZONTAL_ALIGNMENT_CENTER, 600.0)


func _draw_victory() -> void:
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.012, 0.03, 0.035, 0.74))
	_round_panel(Rect2(280.0, 176.0, 720.0, 368.0), 0.8)
	draw_string(font_title, Vector2(280.0, 238.0), "潮汐止息", HORIZONTAL_ALIGNMENT_CENTER, 720.0, FS_H1 + 10, Color(0.72, 0.95, 0.86))
	_text(Vector2(280.0, 268.0), "潮骸君王倒下了，灰潮庭重归寂静", FS_BODY, COL_SECONDARY, HORIZONTAL_ALIGNMENT_CENTER, 720.0)
	draw_line(Vector2(420.0, 286.0), Vector2(860.0, 286.0), Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.5), 1.0)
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
		_text(Vector2(400.0 + float(col) * 250.0, 330.0 + float(row) * 32.0), String(stats[i]), FS_NUM, COL_CREAM, HORIZONTAL_ALIGNMENT_LEFT, 240.0)
	_text(Vector2(280.0, 500.0), "按 R 开始新一轮", FS_BODY, COL_EMBER, HORIZONTAL_ALIGNMENT_CENTER, 720.0)


func _draw_pause() -> void:
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.02, 0.03, 0.04, 0.64))
	_round_panel(Rect2(420.0, 264.0, 440.0, 176.0), 0.8)
	draw_string(font_title, Vector2(420.0, 318.0), "暂停", HORIZONTAL_ALIGNMENT_CENTER, 440.0, FS_H1 + 4, COL_CREAM)
	_text(Vector2(420.0, 350.0), "Esc 继续 · R 回到本波检查点", FS_BODY, COL_SECONDARY, HORIZONTAL_ALIGNMENT_CENTER, 440.0)
	_text(Vector2(420.0, 380.0), "左键轻击 / F 重击 / 右键格挡·弹反 / 空格翻滚 / E 处决 / H 余烬", FS_HINT, Color(COL_SECONDARY.r, COL_SECONDARY.g, COL_SECONDARY.b, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 440.0)


func _format_time(seconds: float) -> String:
	var total := int(seconds)
	return "%02d:%02d" % [total / 60, total % 60]


# ------------------------------------------------------------------ 绘制工具

func _round_panel(rect: Rect2, alpha_boost: float = 1.0) -> void:
	if _panel_styles.is_empty():
		return
	var best := 1.0
	var best_diff := 99.0
	for key in _panel_styles:
		var diff: float = absf(float(key) - alpha_boost)
		if diff < best_diff:
			best_diff = diff
			best = float(key)
	draw_style_box(_panel_styles[best], rect)


func _bar(rect: Rect2, ratio: float, ghost: float, color: Color) -> void:
	draw_rect(Rect2(rect.position - Vector2(1.0, 1.0), rect.size + Vector2(2.0, 2.0)), Color(0.02, 0.03, 0.04, 0.9))
	draw_rect(rect, Color(0.10, 0.12, 0.13, 0.9))
	if ghost > ratio:
		draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(ghost, 0.0, 1.0), rect.size.y)), Color(0.78, 0.74, 0.66, 0.35))
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(ratio, 0.0, 1.0), rect.size.y)), color)
	draw_line(rect.position + Vector2(0.0, 1.0), rect.position + Vector2(rect.size.x, 1.0), Color(1.0, 0.95, 0.85, 0.20), 1.0)


func _keycap(pos: Vector2, label: String, width: float = 20.0) -> void:
	var rect := Rect2(pos, Vector2(width, 20.0))
	draw_rect(rect, Color(0.03, 0.045, 0.05, 0.9))
	draw_rect(rect, Color(COL_HAIRLINE.r, COL_HAIRLINE.g, COL_HAIRLINE.b, 0.95), false, 1.0)
	_text(pos + Vector2(0.0, 14.0), label, FS_HINT, COL_HINT, HORIZONTAL_ALIGNMENT_CENTER, width)


func _icon(index: int, pos: Vector2, size: float, modulate: Color = Color.WHITE) -> void:
	if _icons == null:
		return
	var region := Rect2(float((index % ICON_COLS) * ICON_CELL), float((index / ICON_COLS) * ICON_CELL), ICON_CELL, ICON_CELL)
	draw_texture_rect_region(_icons, Rect2(pos, Vector2(size, size)), region, modulate)


func _text(pos: Vector2, text: String, font_size: int, color: Color, alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0, outline: int = 0) -> void:
	if outline > 0:
		draw_string_outline(font_ui, pos, text, alignment, width, font_size, outline, Color(0.015, 0.02, 0.025, 0.85 * color.a))
	draw_string(font_ui, pos, text, alignment, width, font_size, color)
