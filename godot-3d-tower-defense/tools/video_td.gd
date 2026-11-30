extends SceneTree

## 10s / 30fps / 1280×720 真实 GPU 帧序列（含建塔、战斗、Boss、胜利）。
## Run: godot --path godot-3d-tower-defense --resolution 1280x720 -s tools/video_td.gd
## Output frames: /tmp/td_video_frames/frame_%04d.png ; last line TD_VIDEO_OK

const D := preload("res://scripts/td_data.gd")
const OUT := "/tmp/td_video_frames/"

var sv: SubViewport
var game
var frame := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(OUT)
	sv = SubViewport.new()
	sv.size = Vector2i(1280, 720)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	root.add_child(sv)
	game = load("res://scenes/main.tscn").instantiate()
	sv.add_child(game)
	for i in 12:
		await process_frame
	game.set_process(false)
	game.ui.pointer = Vector2(-9999, -9999)
	game.start_run(20261130)
	game.debug_add_gold(1700)
	var built := false
	var boss_spawned := false
	var won := false
	for f in range(300):
		frame = f
		if f == 4:
			game.ui.banner("暮苔隘口 · 守住灯火", 2.2)
		if f == 14:
			game.world.set_camera(Vector3(0.2, 0.6, 1.4), 48.0, -4.0)
		if f == 18:
			game.select_pad(0)
			game.build_tower_at_selected("archer")
		if f == 26:
			game.select_pad(2)
			game.build_tower_at_selected("cannon")
		if f == 34:
			game.select_pad(4)
			game.build_tower_at_selected("frost")
			built = true
		if f == 42:
			game.select_pad(6)
			game.build_tower_at_selected("storm")
			game.clear_selection()
			game.fx.clear_all()
		if f == 48:
			game.debug_start_wave(5)
			game.world.set_camera(Vector3(0.5, 0.6, 2.0), 45.0, -5.0)
		if built and f > 52 and f < 150 and f % 10 == 0:
			var d := 14.0 + float((f / 10) % 9) * 5.0
			var k := "walker"
			if f % 30 == 0:
				k = "iron"
			elif f % 20 == 0:
				k = "runner"
			game.debug_spawn_enemy(k, d, 1.0, 1.0)
		if f == 150:
			game.debug_clear_spawn_queue()
			game.wave_index = 5
			game.state = "wave"
			game.wave_total = 18
			game.wave_cleared = 0
			game.spawn_queue.clear()
			game.debug_spawn_enemy("boss", 4.0, 1.0, 1.0)
			for i in range(8):
				game.debug_spawn_enemy("iron" if i % 2 == 0 else "runner", 9.0 + float(i) * 1.5, 1.0, 1.0)
			game.ui.banner("终局 · 熔心巨像", 2.0)
			game.fx.clear_all()
			boss_spawned = true
			game.world.set_camera(Vector3(2.0, 0.6, 2.0), 44.0, -5.0)
		if boss_spawned and f >= 150 and f < 255:
			if f % 26 == 0:
				game.debug_spawn_enemy("walker", 20.0 + float((f / 26) % 5) * 4.0, 1.0, 1.0)
			if game.boss != null and is_instance_valid(game.boss):
				var bp: Vector3 = game.boss.global_position
				game.world.camera_rig.target_pivot = Vector3(bp.x * 0.35, 0.6, clampf(bp.z + 3.0, -8.0, 12.0))
		if f == 255:
			game.debug_clear_spawn_queue()
			game.debug_kill_all_enemies()
			game.debug_tick(1.2)
			game.wave_index = 5
			game.kills = 114
			game.leaks_total = 0
			game.elapsed_run = 326.9
			game.lives = 20
			game.gold = 198
			game.best_wave = 6
			game.ui._banner_t = 0.0
			game.ui._toast_t = 0.0
			game.ui.queue_redraw()
			won = true
			game.world.set_camera(Vector3(0.2, 0.6, 1.4), 51.0, -4.0)
		if not won:
			game.debug_tick(1.0 / 15.0)
		if f % 6 == 0:
			game.ui.queue_redraw()
		if f % 45 == 0:
			game.fx.clear_all()
		for i in range(1):
			await process_frame
		await RenderingServer.frame_post_draw
		var img: Image = sv.get_texture().get_image()
		img.save_png(OUT + "frame_%04d.png" % f)
		if f in [48, 150, 255]:
			print("VIDEO_MARK frame=", f, " state=", game.state, " enemies=", game.enemies.size())
	print("FRAMES=", frame + 1)
	print("TD_VIDEO_OK")
	game.queue_free()
	await process_frame
	sv.queue_free()
	await process_frame
	quit(0)
