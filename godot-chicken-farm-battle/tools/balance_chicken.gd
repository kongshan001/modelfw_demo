extends SceneTree

## 固定种子平衡回归（headless）：起手四窝 L1 / 两窝 / 演示阵容 / 六窝 L1 / 六窝弹弓 L3。
## godot --headless --path godot-chicken-farm-battle -s tools/balance_chicken.gd

var rows: Array[String] = []


func _initialize() -> void:
	run_case("A 起手四窝L1", func(sim: ChickenSim) -> void:
		for n in sim.roster:
			sim.deploy(int(n["uid"])))
	run_case("B 只上两窝L1", func(sim: ChickenSim) -> void:
		sim.deployed_uids.clear()
		sim.deploy(int(sim.roster[0]["uid"]))
		sim.deploy(int(sim.roster[1]["uid"])))
	run_case("C 演示名册6窝", func(sim: ChickenSim) -> void:
		sim.debug_setup_demo_roster())
	run_case("D 六窝L1", func(sim: ChickenSim) -> void:
		sim.debug_add_nest("bomber", 1, "sharp")
		sim.debug_add_nest("slinger", 1, "swift")
		for n in sim.roster:
			if sim.deployed_uids.size() < 6:
				sim.deploy(int(n["uid"])))
	run_case("E 六窝弹弓L3", func(sim: ChickenSim) -> void:
		sim.roster.clear(); sim.deployed_uids.clear()
		for i in 6:
			sim.debug_add_nest("slinger", 3, "sharp")
		for n in sim.roster:
			sim.deploy(int(n["uid"])))
	for r in rows:
		print(r)
	print("CHICKEN_BALANCE_OK cases=", rows.size())
	quit(0)


func run_case(label: String, setup: Callable) -> void:
	var sim := ChickenSim.new(1234)
	setup.call(sim)
	var st := sim.start_battle()
	if not bool(st.get("ok", false)):
		rows.append("%s: cannot start (%s)" % [label, String(st.get("reason", ""))])
		return
	var guard := 0
	while sim.phase == ChickenSim.PHASE_BATTLE and guard < 400:
		sim.advance(1.0)
		guard += 1
	rows.append("%s: result=%s t=%.1fs wave=%d kills=%d leaked=%d coop=%d alive=%d/24 earned=%d" % [
		label, sim.result, sim.battle_time, sim.wave_number(), sim.kills, sim.leaked,
		sim.coop_hp, sim.alive_chickens(), sim.grain_earned])
