extends SceneTree
## 无渲染数值跑测：5 局默认自动，用固定种子，输出胜负/时长/伤害/技能。
## 运行：godot --headless --path godot-cultivation-autobattler -s tools/balance_sim.gd

const SimScript = preload("res://scripts/battle_sim.gd")
const RUNS := 5


func _initialize() -> void:
	var wins := 0
	var durations: Array = []
	for i in RUNS:
		var sim = SimScript.new(20261128 + i)
		var real := 0.0
		while not sim.is_settled() and real < 100.0:
			sim.tick(1.0 / 30.0)
			real += 1.0 / 30.0
		var s: Dictionary = sim.get_run_summary()
		if s["result"] == "victory":
			wins += 1
			durations.append(float(s["time"]))
		print("RUN %d seed=%d result=%s reason=%s time=%.2f surv=%d kills=%d skills=%d dmg=%d heal=%d summon=%d" % [
			i + 1, int(s["seed"]), s["result"], s["reason"], float(s["time"]), int(s["survivors"]),
			int(s["kills"]), int(s["skills"]), int(s["damage"]), int(s["heal"]), int(s["boss_summon"])])
	print("BALANCE_SUMMARY wins=%d/%d durations=%s" % [wins, RUNS, str(durations)])
	print("BALANCE_DONE")
	quit(0)
