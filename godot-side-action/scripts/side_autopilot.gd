class_name SideAutopilot
extends RefCounted

# 自动演示（AUTO）机器人：接近最近敌人 → 冲刺/跳斩/四连+空中追打+重击 → 能量满放奥义。
# 与手动输入共用同一套 player.press_*() 接口（走输入缓冲/连段/取消窗口）。

var action_cd: float = 0.0
var heavy_cd: float = 0.0
var dash_cd: float = 0.0
var jump_cd: float = 0.0
var ult_cd: float = 0.0
var jump_hold_t: float = 0.0
var combo_step: int = 0


func reset() -> void:
	action_cd = 0.0
	heavy_cd = 0.0
	dash_cd = 0.0
	jump_cd = 0.0
	ult_cd = 0.0
	jump_hold_t = 0.0
	combo_step = 0


func _nearest(game: SideGame) -> SideEnemy:
	var best: SideEnemy = null
	var best_d: float = 99999.0
	var px: float = game.player.position.x
	for e in game.enemies:
		if not e.is_alive():
			continue
		var d: float = absf(e.position.x - px) + absf(e.position.y - game.player.position.y) * 0.5
		if d < best_d:
			best_d = d
			best = e
	return best


func think(game: SideGame, dt: float) -> void:
	action_cd = maxf(action_cd - dt, 0.0)
	heavy_cd = maxf(heavy_cd - dt, 0.0)
	dash_cd = maxf(dash_cd - dt, 0.0)
	jump_cd = maxf(jump_cd - dt, 0.0)
	ult_cd = maxf(ult_cd - dt, 0.0)
	jump_hold_t = maxf(jump_hold_t - dt, 0.0)
	var p: SidePlayer = game.player
	if p.state == SidePlayer.State.DEAD:
		p.set_input_axis(0.0)
		return
	if p.state == SidePlayer.State.JUMP:
		p.jump_held = jump_hold_t > 0.0
	var target: SideEnemy = _nearest(game)
	if target == null:
		p.set_input_axis(1.0 if p.position.x < SideData.STAGE_W - 240.0 else 0.0)
		return
	if p.state == SidePlayer.State.ULT or p.state == SidePlayer.State.DASH:
		return
	var dx: float = target.position.x - p.position.x
	var adx: float = absf(dx)
	var dir: float = 1.0 if dx >= 0.0 else -1.0
	var is_wisp: bool = target.kind == "wisp"
	var target_high: bool = is_wisp or target.state == "air"

	# 奥义：能量满且目标在范围内
	if game.energy >= SideData.P_ENERGY_MAX and ult_cd <= 0.0 and adx < 330.0 and p.on_floor:
		p.press_ult()
		ult_cd = 2.2
		action_cd = 0.4
		return

	# 空中阶段：追打 / 空中下劈
	if not p.on_floor:
		p.set_input_axis(dir if adx > 55.0 else 0.0)
		if adx < 150.0 and action_cd <= 0.0:
			if not (target_high and p.vy > 0.0 and p.position.y > 485.0):
				p.press_light()
				action_cd = 0.15
		if p.vy > 90.0 and heavy_cd <= 0.0 and adx < 135.0 and p.position.y < target.position.y - 90.0:
			p.press_heavy()
			heavy_cd = 1.6
			return
		if p.state == SidePlayer.State.AIR_ATTACK and p.vy > 0.0 and heavy_cd <= 0.0 and adx < 130.0 and p.position.y < 450.0:
			p.press_heavy()
			heavy_cd = 1.6
		return

	# 地面：远距离接近
	if adx > 112.0:
		p.set_input_axis(dir)
		if adx > 185.0 and dash_cd <= 0.0 and action_cd <= 0.0:
			p.press_dash()
			dash_cd = 0.75
			action_cd = 0.12
			return
		if target_high and adx < 190.0 and jump_cd <= 0.0 and action_cd <= 0.0:
			p.press_jump()
			jump_hold_t = 0.24
			jump_cd = 0.85
			action_cd = 0.05
		return

	# 地面：贴身输出
	p.set_input_axis(dir if adx > 84.0 else 0.0)
	if target_high:
		if p.state == SidePlayer.State.ATTACK and action_cd <= 0.0:
			p.press_light()
			action_cd = 0.17
			return
		if jump_cd <= 0.0 and action_cd <= 0.0:
			p.press_jump()
			jump_hold_t = 0.24
			jump_cd = 0.75
			action_cd = 0.05
		return
	if action_cd <= 0.0:
		combo_step += 1
		var use_heavy: bool = heavy_cd <= 0.0 and (target.state == "stagger" or target.state == "recover" or combo_step % 9 == 0)
		if use_heavy:
			p.press_heavy()
			heavy_cd = 1.7
			action_cd = 0.55
		else:
			p.press_light()
			action_cd = 0.17
