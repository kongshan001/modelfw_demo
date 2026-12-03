extends SceneTree

# 真实 GPU 截图：正常画面 / 水流 / 喂食 / 惊吓 / 速度场 / 涡量场 / 染料 / 20 鱼 / 无 HUD。
# 运行：godot --path godot-pixel-fish-fluid -s tools/capture_pixel_fish.gd

const SHOT_DIR := "res://docs/shots"

var main: Node


func _initialize() -> void:
	_run()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	await process_frame
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in range(40):
		await process_frame
	await _shot("01_wide_idle.png")

	# 水流：连续扰动 + 涡旋
	main.fluid.add_impulse(Vector2(300, 170), Vector2(58, -20), 36.0, 0.55)
	main.fluid.add_impulse(Vector2(380, 150), Vector2(-34, 26), 32.0, 0.45)
	main.fluid.add_vortex(Vector2(340, 170), 75.0, 32.0)
	for i in range(12):
		await process_frame
	await _shot("02_flow_vortex.png")

	# 喂食：在鱼群附近放 3 颗食物
	var fpos: Vector2 = main.sim.fish[0].pos
	main.sim.add_food(fpos + Vector2(40, -6))
	main.sim.add_food(fpos + Vector2(-30, 20))
	main.sim.add_food(Vector2(420, 140))
	for i in range(22):
		await process_frame
	await _shot("03_feeding.png")

	# 惊吓：中心冲击 + 鱼群散开
	main.sim.scare(Vector2(320, 180))
	main.fluid.add_impulse(Vector2(320, 180), Vector2(0, -30), 34.0, 0.45)
	main.fluid.add_vortex(Vector2(320, 180), 95.0, 34.0)
	for i in range(12):
		await process_frame
	await _shot("04_scare.png")

	# 调试视图：先制造一个明显涡旋
	main.fluid.add_vortex(Vector2(330, 160), 95.0, 36.0)
	main.set_debug_mode(1)
	for i in range(8):
		await process_frame
	await _shot("05_debug_speed.png")
	main.set_debug_mode(2)
	for i in range(8):
		await process_frame
	await _shot("06_debug_vorticity.png")

	main.set_debug_mode(3)
	main.fluid.add_impulse(Vector2(220, 120), Vector2(44, 32), 42.0, 0.9)
	main.fluid.add_impulse(Vector2(430, 240), Vector2(-40, -22), 38.0, 0.8)
	for i in range(8):
		await process_frame
	await _shot("07_debug_dye.png")

	# 回到正常 + 20 鱼
	main.set_debug_mode(0)
	main.sim.apply_params({"fish_count": 20})
	for i in range(40):
		await process_frame
	await _shot("08_many_fish.png")

	# 重置后无 HUD 的干净构图
	main._reset_all()
	main.sim.apply_params({"fish_count": 16})
	for i in range(80):
		await process_frame
	main.set_hud_visible(false)
	for i in range(8):
		await process_frame
	await _shot("09_clean_no_hud.png")

	print("PIXEL_FISH_CAPTURE_OK shots=9")
	quit(0)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var path := ProjectSettings.globalize_path(SHOT_DIR.path_join(name))
	var err := img.save_png(path)
	print("SHOT %s %dx%d err=%d" % [name, img.get_width(), img.get_height(), err])
