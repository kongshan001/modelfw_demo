extends SceneTree

## Boss-only probe: 9 towers, boss walks the whole path; prints HP / slow / tower damage.
## Run: godot --headless --path godot-3d-tower-defense -s tools/probe_boss.gd

const D := preload("res://scripts/td_data.gd")
const BUILD := {0: "archer", 2: "cannon", 4: "frost", 6: "storm", 1: "archer", 8: "cannon", 3: "storm", 5: "frost", 7: "archer"}

var game


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 4:
		await process_frame
	game.set_process(false)
	game.start_run(998877)
	game.debug_add_gold(5000)
	for pad in BUILD:
		game.select_pad(pad)
		game.build_tower_at_selected(BUILD[pad])
	for tw in game.towers:
		var want := 2 if tw.pad_index in [0, 2, 1, 4, 6] else 1
		while tw.level < want:
			game.select_tower(tw)
			game.upgrade_selected()
	for tw in game.towers:
		tw.targeting = "strongest"
	game.state = "wave"
	game.wave_index = 5
	var boss = game.debug_spawn_enemy("boss", 0.0, 1.0, 1.0)
	var t := 0.0
	while t < 90.0 and boss != null and is_instance_valid(boss) and boss.is_alive():
		game.debug_tick(0.05)
		t += 0.05
		if int(t * 10.0) % 50 == 0:
			var dmg := 0.0
			for tw in game.towers:
				dmg += tw.total_damage
			print("t=%.1f boss_hp=%.0f dist=%.1f slow=%.2f total_tower_dmg=%.0f" % [
				t, boss.hp, boss.dist, boss.slow_factor, dmg])
	if boss != null and is_instance_valid(boss):
		if boss.is_alive():
			print("BOSS LEAKED t=%.1f hp=%.0f dist=%.1f lives=%d" % [t, boss.hp, boss.dist, game.lives])
		else:
			print("BOSS DEAD t=%.1f" % t)
	print("TOWER_DMG ", _dmg_list())
	quit(0)


func _dmg_list() -> String:
	var parts := []
	for tw in game.towers:
		parts.append("%s L%d dmg=%.0f" % [tw.kind, tw.level, tw.total_damage])
	return " | ".join(parts)
