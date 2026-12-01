extends SceneTree

# 灯湾旅店 · 真实 GPU 截图矩阵（1280×720，SubViewport 离屏渲染）。
# 用法：godot --path godot-launch-replica --resolution 1280x720 -s tools/screenshot_launch.gd
# 输出：shots/01_title.png … shots/08_result.png；末行 LANTERN_BAY_SHOTS_OK。

const OUT := "res://shots"

var vp: SubViewport
var scene


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	call_deferred("_run")


func _run() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.size_2d_override = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(vp)
	scene = load("res://scenes/main.tscn").instantiate()
	vp.add_child(scene)
	await _wait(30)
	await _shot("01_title")

	scene.start_run(20261201)
	await _wait(40)
	await _shot("02_patio")

	# 农场：收获 / 浇水提示
	scene.debug_teleport(Vector3(-3.6, 0.34, 1.45))
	await _wait(20)
	await _shot("03_farm")

	# 客人点单
	scene.debug_teleport(Vector3(0.3, 0.34, -1.6))
	var guest = scene.debug_spawn_ordering_guest("soup", 0)
	await _wait(25)
	await _shot("04_guest_order")

	# 近景检查角色与道具
	scene.set_process(false)
	var focus: Vector3 = guest.global_position + Vector3(0, 0.75, 0)
	scene.camera.size = 4.6
	scene.camera.position = focus + Vector3(4.2, 5.2, 4.2)
	scene.camera.look_at(focus, Vector3.UP)
	await _wait(6)
	await _shot("04b_closeup")
	scene.set_process(true)

	# 上菜 + 结账
	if guest != null:
		scene.sim.dishes["soup"] = 2
		var table = guest.table
		scene.debug_teleport(table.global_position + Vector3(0, 0.34, 1.5))
		await _wait(4)
		table.interact(scene.player)
		await _wait(8)
		scene.debug_finish_guest(guest)
		await _wait(16)
		await _shot("05_serve_pay")

	# 烹饪界面
	scene.debug_teleport(Vector3(2.9, 0.34, -1.6))
	await _wait(6)
	scene.open_cooking()
	await _wait(10)
	await _shot("06_cooking")
	scene.close_cooking()

	# 湖边射鱼
	scene.debug_teleport(Vector3(1.3, 0.34, 5.6))
	await _wait(10)
	var fish = scene.world.fish_spots[0]
	scene.vfx.arrow(scene.player.global_position + Vector3(0, 0.8, 0), fish.get_fish_position())
	await _wait(8)
	scene.resolve_arrow(fish.get_fish_position())
	await _wait(4)
	await _shot("07_fishing")

	# 夜晚湖景
	scene.sim.day = 2
	scene.debug_set_day_time(0.93)
	scene.debug_teleport(Vector3(0.6, 0.34, 5.4))
	await _wait(30)
	await _shot("08_night")

	# 结算
	scene.sim.gold = 168
	scene.sim.served = 11
	scene.sim.health = 74
	scene.sim.mood = 82
	scene.sim.day_time = InnSim.DAY_LENGTH
	scene.end_day()
	await _wait(20)
	await _shot("09_result")

	scene.queue_free()
	vp.queue_free()
	await process_frame
	InnMesh.cleanup()
	InnAssets.cleanup()
	print("LANTERN_BAY_SHOTS_OK")
	quit(0)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := vp.get_texture().get_image()
	var path := ProjectSettings.globalize_path("%s/%s.png" % [OUT, name])
	var err := image.save_png(path)
	if err != OK:
		printerr("SHOT_FAIL ", name, " err=", err)
		quit(1)
	else:
		print("SHOT ", name, " ", image.get_width(), "x", image.get_height())


func _wait(n: int) -> void:
	for i in n:
		await process_frame
