extends RefCounted
# 《星火暖屿》自动演示 bot（状态驱动，确定性）：
# 标题 → 生火（5 步：按住钻孔 → 绑绳 → A/D 交替拉弓 → 火星入干草 → 故意按住吹到 ~37% 过猛吹散到 6%
#   → 分次轻吹到 100% → 引火）→ 钓鱼（等待 → 试探 … → 咬钩 ! → 刺鱼 → 滞回收线）→ 搭木屋 81 件 → 胜利。
# 只在站与站之间做一次切镜（sim.debug_warp），不改任何规则；也供截图 / 探针 / 录屏复用。

const GameSim = preload("res://scripts/game_sim.gd")

var finished: bool = false
var _pull_cd: float = 0.0
var _pull_dir: int = 0
var _win_t: float = 0.0
var _spark_cd: float = 0.0


func decide(sim: RefCounted, dt: float) -> Dictionary:
	var inp: Dictionary = {
		"move": Vector2.ZERO,
		"interact_pressed": false,
		"action_pressed": false,
		"action_held": false,
		"pull_left_pressed": false,
		"pull_right_pressed": false,
		"exit_pressed": false,
		"pause_pressed": false,
		"restart_pressed": false,
	}
	_pull_cd = maxf(0.0, _pull_cd - dt)
	_spark_cd = maxf(0.0, _spark_cd - dt)
	match int(sim.mode):
		GameSim.Mode.TITLE:
			if float(sim.time) > 0.45:
				inp["action_pressed"] = true
		GameSim.Mode.PLAY:
			if not bool(sim.tasks_done["fire"]):
				sim.debug_warp("fire")
			elif not bool(sim.tasks_done["fish"]):
				sim.debug_warp("fish")
			elif not bool(sim.tasks_done["house"]):
				sim.debug_warp("house")
		GameSim.Mode.FIRE:
			if not bool(sim.fire_lit):
				match int(sim.fire_step):
					0:
						inp["action_held"] = true
					1:
						if not bool(sim.rope_bound):
							inp["action_pressed"] = true
					2:
						if _pull_cd <= 0.0 and float(sim.bow_heat) < 1.0:
							_pull_dir = 1 if _pull_dir <= 0 else -1
							if _pull_dir < 0:
								inp["pull_left_pressed"] = true
							else:
								inp["pull_right_pressed"] = true
							_pull_cd = 0.08
					3:
						if not bool(sim.spark_in_tinder):
							if _spark_cd <= 0.0:
								inp["action_pressed"] = true
								_spark_cd = 0.15
						else:
							_blow_bot(sim, inp)
					4:
						inp["action_pressed"] = true
		GameSim.Mode.FISH:
			match int(sim.fish_state):
				2:
					# 咬钩（!）出现后停 0.32 s 再提竿，让观众看清气泡
					if float(sim.fish_t) <= GameSim.FISH_BITE_TIME - 0.32:
						inp["action_pressed"] = true
				3:
					var tension: float = float(sim.tension)
					if bool(sim.reeling):
						inp["action_held"] = tension < 0.85
					else:
						inp["action_held"] = tension <= 0.30
		GameSim.Mode.BUILD:
			if int(sim.build_count) < GameSim.BUILD_TOTAL:
				inp["action_held"] = true
		GameSim.Mode.WIN:
			_win_t += dt
			if _win_t > 1.25:
				finished = true
	return inp


func _blow_bot(sim: RefCounted, inp: Dictionary) -> void:
	if int(sim.scatter_count) == 0:
		# 第一次：一直按住 —— 吹到 ~37% 时风力过猛 → 触发挥散（37% → 6%）
		inp["action_held"] = true
	else:
		# 之后：分次轻吹（滞回控制：风力 ≥0.84 松手，≤0.27 再按住）
		if bool(sim.blowing):
			inp["action_held"] = float(sim.wind) < 0.84
		else:
			inp["action_held"] = float(sim.wind) <= 0.27
