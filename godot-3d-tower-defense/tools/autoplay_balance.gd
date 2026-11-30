extends SceneTree

## Headless balance autoplay: a reasonable player strategy (no micro), 0.05s fixed logic step.
## Run: godot --headless --path godot-3d-tower-defense -s tools/autoplay_balance.gd
## Prints wave times / lives / gold; last line TD_BALANCE_OK or TD_BALANCE_FAIL.

const D := preload("res://scripts/td_data.gd")

var game
var strategy := {
	0: "archer", 2: "cannon", 4: "frost", 6: "storm", 1: "archer",
	8: "cannon", 3: "storm", 5: "frost", 7: "archer",
}
var build_pads: Array[int] = [0, 2, 4, 6, 1, 8, 3, 5, 7]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 4:
		await process_frame
	game.set_process(false)
	game.start_run(20261130)
	var last_wave := -1
	var wave_start_t := 0.0
	var t := 0.0
	var next_decision := 0.0
	while not game.won_or_lost() and t < 600.0:
		if game.wave_index != last_wave:
			if last_wave >= 0:
				print("WAVE %d CLEAR  t=%.1fs  lives=%d gold=%d kills=%d" % [
					last_wave + 1, t, game.lives, game.gold, game.kills])
			last_wave = game.wave_index
		if t >= next_decision:
			next_decision = t + 0.5
			_decide()
		game.debug_tick(0.05)
		t += 0.05
	print("FINAL state=%s wave=%d lives=%d gold=%d kills=%d leaks=%d t=%.1fs towers=%d" % [
		game.state, game.wave_index + 1, game.lives, game.gold, game.kills,
		game.leaks_total, t, game.towers.size()])
	var levels := []
	for tw in game.towers:
		levels.append("%d:L%d" % [tw.pad_index, tw.level])
	print("TOWERS ", " ".join(levels))
	if game.state == "won" and t >= 240.0 and t <= 480.0:
		print("TD_BALANCE_OK t=%.1f" % t)
		quit(0)
	else:
		printerr("TD_BALANCE_FAIL state=%s t=%.1f" % [game.state, t])
		quit(1)


func _decide() -> void:
	# 0) Boss on the field: switch all towers to "strongest" so they focus the boss.
	if game.boss != null and is_instance_valid(game.boss) and game.boss.is_alive():
		for tw in game.towers:
			if tw.targeting != "strongest":
				tw.targeting = "strongest"
	# 1) First six towers: the high-coverage inner ring.
	var first_six: Array[int] = [0, 2, 4, 6, 1, 8]
	for pad in first_six:
		if game.occupied[pad] != null:
			continue
		var kind: String = strategy[pad]
		var cost := int(D.tower_def(kind)["cost"])
		if game.gold >= cost:
			game.select_pad(pad)
			if game.build_tower_at_selected(kind):
				return
	# 2) Upgrade the first six to Lv2 before spreading to the outer pads.
	for tw in game.towers:
		if tw.pad_index in first_six and tw.level < 2:
			var c2: int = tw.upgrade_cost()
			if c2 >= 0 and game.gold >= c2 + 25:
				game.select_tower(tw)
				game.upgrade_selected()
				return
	# 3) Build the remaining plan towers.
	for pad in build_pads:
		if game.occupied[pad] != null:
			continue
		var kind2: String = strategy[pad]
		var cost2 := int(D.tower_def(kind2)["cost"])
		if game.gold >= cost2:
			game.select_pad(pad)
			if game.build_tower_at_selected(kind2):
				return
	# 4) Upgrade the lowest-level tower if gold is comfortable.
	var best = null
	var best_cost := 99999
	for tw in game.towers:
		if tw.level >= 3:
			continue
		var c: int = tw.upgrade_cost()
		if c >= 0 and c < best_cost:
			best_cost = c
			best = tw
	if best != null and game.gold >= best_cost + 50:
		game.select_tower(best)
		game.upgrade_selected()
		return
	# 5) Otherwise upgrade another tower if rich.
	if game.gold > 260:
		for tw2 in game.towers:
			if tw2.level < 3:
				game.select_tower(tw2)
				game.upgrade_selected()
				return
