extends SceneTree

## 真实 GPU 完整一局 autoplay（同一条 _step 逻辑，0.1s/帧加速渲染）。
## Run: godot --path godot-3d-tower-defense --resolution 1280x720 -s tools/autoplay_gpu.gd
## Last line: TD_AUTOPLAY_OK

const D := preload("res://scripts/td_data.gd")

var game
var strategy := {
	0: "archer", 2: "cannon", 4: "frost", 6: "storm", 1: "archer",
	8: "cannon", 3: "storm", 5: "frost", 7: "archer",
}
var first_six: Array[int] = [0, 2, 4, 6, 1, 8]
var build_pads: Array[int] = [0, 2, 4, 6, 1, 8, 3, 5, 7]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 10:
		await process_frame
	game.set_process(false)
	game.start_run(20261130)
	var t := 0.0
	var next_decision := 0.0
	var last_wave := -1
	var wall0 := Time.get_ticks_msec()
	while not game.won_or_lost() and t < 600.0:
		if game.wave_index != last_wave:
			last_wave = game.wave_index
			print("WAVE  ", last_wave + 1, "  t=", "%.1f" % t, "  lives=", game.lives, " gold=", game.gold)
		if t >= next_decision:
			next_decision = t + 0.5
			_decide()
		game.debug_tick(0.1)
		t += 0.1
		await process_frame
	print("AUTOPLAY state=%s wave=%d lives=%d gold=%d kills=%d leaks=%d time=%.1fs wall=%.1fs towers=%d" % [
		game.state, game.wave_index + 1, game.lives, game.gold, game.kills,
		game.leaks_total, t, float(Time.get_ticks_msec() - wall0) / 1000.0, game.towers.size()])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/shots/"))
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.save_png("res://docs/shots/09_autoplay_final.png")
	print("AUTOPLAY_SHOT ", img.get_size())
	if game.state == "won" and t >= 240.0 and t <= 480.0:
		print("TD_AUTOPLAY_OK")
		game.queue_free()
		await process_frame
		quit(0)
	else:
		printerr("TD_AUTOPLAY_FAIL state=%s t=%.1f" % [game.state, t])
		quit(1)


func _decide() -> void:
	if game.boss != null and is_instance_valid(game.boss) and game.boss.is_alive():
		for tw in game.towers:
			if tw.targeting != "strongest":
				tw.targeting = "strongest"
	for pad in first_six:
		if game.occupied[pad] != null:
			continue
		var kind: String = strategy[pad]
		var cost := int(D.tower_def(kind)["cost"])
		if game.gold >= cost:
			game.select_pad(pad)
			if game.build_tower_at_selected(kind):
				return
	for tw in game.towers:
		if tw.pad_index in first_six and tw.level < 2:
			var c2: int = tw.upgrade_cost()
			if c2 >= 0 and game.gold >= c2 + 25:
				game.select_tower(tw)
				game.upgrade_selected()
				return
	for pad in build_pads:
		if game.occupied[pad] != null:
			continue
		var kind2: String = strategy[pad]
		var cost2 := int(D.tower_def(kind2)["cost"])
		if game.gold >= cost2:
			game.select_pad(pad)
			if game.build_tower_at_selected(kind2):
				return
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
	if game.gold > 260:
		for tw2 in game.towers:
			if tw2.level < 3:
				game.select_tower(tw2)
				game.upgrade_selected()
				return
