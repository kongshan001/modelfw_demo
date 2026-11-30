extends SceneTree

## 真实 GPU 全流程自动对局（离屏 1280×720，真实渲染）：演示阵容 → ×3 → 结算截图。
## godot --path godot-chicken-farm-battle --resolution 1280x720 -s tools/autoplay_chicken.gd

var vp: SubViewport
var scene: Node


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	scene = load("res://scenes/main.tscn").instantiate()
	vp.add_child(scene)
	await process_frame
	await create_timer(0.4).timeout
	scene.tool_demo_battle()
	scene.tool_set_speed(3.0)
	var t0 := Time.get_ticks_msec()
	var last_log := -1
	print("AUTOPLAY_START speed=3 roster=", scene.sim.roster.size(),
		" deployed=", scene.sim.deployed_uids.size())
	while true:
		await create_timer(0.5).timeout
		var elapsed := (Time.get_ticks_msec() - t0) / 1000.0
		var whole := int(elapsed / 2.0)
		if whole != last_log:
			last_log = whole
			print("AUTOPLAY_PROGRESS real=%.1f phase=%d wave=%d battle=%.1f kills=%d monsters=%d fps=%.0f" % [
				elapsed, scene.sim.phase, scene.sim.wave_number(), scene.sim.battle_time,
				scene.sim.kills, scene.sim.alive_monsters(), Engine.get_frames_per_second()])
		if scene.sim.phase == ChickenSim.PHASE_RESULT:
			await create_timer(0.7).timeout
			await RenderingServer.frame_post_draw
			var img := vp.get_texture().get_image()
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/shots"))
			img.save_png(ProjectSettings.globalize_path("res://docs/shots/09_autoplay_victory.png"))
			var sim: ChickenSim = scene.sim
			var win: bool = sim.result == "win"
			print("CHICKEN_AUTOPLAY_OK win=%s real_sec=%.1f battle_sec=%.1f waves=%d kills=%d leaked=%d coop=%d grain=%d" % [
				str(win), elapsed, sim.battle_time, sim.wave_number(), sim.kills, sim.leaked,
				sim.coop_hp, sim.grain])
			quit(0 if win else 1)
			return
		if elapsed > 180.0:
			print("CHICKEN_AUTOPLAY_FAIL timeout real=%.1f battle=%.1f wave=%d kills=%d" % [
				elapsed, scene.sim.battle_time, scene.sim.wave_number(), scene.sim.kills])
			quit(1)
			return
