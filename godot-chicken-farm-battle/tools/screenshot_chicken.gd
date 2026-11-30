extends SceneTree

## 真实 GPU 截图（1280×720）：农场 / 说明 / 战斗 / 首领 / 胜利 / 失败 / 暂停 / 孵化
## godot --path godot-chicken-farm-battle --resolution 1280x720 -s tools/screenshot_chicken.gd

const OUT := "res://docs/shots"
const D = preload("res://scripts/chicken_data.gd")

var vp: SubViewport
var scene: Node


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	scene = load("res://scenes/main.tscn").instantiate()
	vp.add_child(scene)
	await process_frame
	await create_timer(0.5).timeout
	scene.set_capture_mode(true)

	# 01 农场总览（演示名册 8 窝 / 上阵 6）
	scene.tool_demo_farm()
	for i in 20:
		scene.capture_step(1.0 / 30.0)
	await _shot("01_farm")

	# 02 玩法说明
	scene._toggle_help()
	await _shot("02_help")
	scene.help_overlay.visible = false

	# 03 战斗中段（第 3 波 + 额外摆位，保证画面有交战）
	scene.tool_demo_battle()
	scene.tool_set_wave(3)
	scene.tool_advance(2.2)
	_stage_monsters([
		["slime", Vector2(880, 318)], ["slime", Vector2(926, 386)],
		["fang", Vector2(966, 344)], ["golem", Vector2(1010, 420)],
		["fang", Vector2(1062, 322)], ["slime", Vector2(1120, 390)],
		["slime", Vector2(1180, 344)]
	])
	scene.tool_advance(0.9)
	await _shot("03_battle")

	# 04 首领波（重砸预警圈）
	scene.tool_set_wave(6)
	scene.sim.spawn_queue.clear()
	_stage_monsters([
		["boss", Vector2(858, 368)],
		["golem", Vector2(1032, 312)], ["golem", Vector2(1036, 440)],
		["fang", Vector2(958, 288)], ["fang", Vector2(972, 462)],
		["slime", Vector2(1108, 352)], ["slime", Vector2(1146, 418)]
	])
	var bidx := _boss_index()
	if bidx >= 0:
		scene.sim.monster_slam_cd[bidx] = 0.0
	scene.tool_advance(0.42)
	await _shot("04_boss")

	# 05 胜利结算（真实清场，等漂浮数字散掉）
	scene.tool_kill_all_monsters()
	scene.tool_advance(1.2)
	await _shot("05_victory")

	# 06 失败结算（鸡舍被偷家）
	scene.tool_return_farm()
	scene.tool_demo_battle()
	scene.tool_set_wave(2)
	scene.tool_advance(7.0)
	scene.sim.debug_set_coop_hp(1)
	scene.tool_spawn("golem", Vector2(196, 360))
	scene.tool_advance(1.3)
	await _shot("06_defeat")

	# 07 暂停界面
	scene.tool_return_farm()
	scene.tool_demo_battle()
	scene.tool_advance(5.0)
	scene._toggle_pause()
	await _shot("07_pause")
	scene._toggle_pause()

	# 08 孵化一只新鸡（卖出一窝 -> 孵化 -> 提示）
	scene.tool_return_farm()
	scene.tool_demo_farm()
	scene.sim.debug_grant(40)
	scene.sim.sell(int(scene.sim.roster[7]["uid"]))
	scene._consume_events()
	scene._rebuild_farm_ui()
	scene._on_hatch()
	for i in 12:
		scene.capture_step(1.0 / 30.0)
	await _shot("08_hatch")

	print("CHICKEN_SHOTS_OK")
	quit(0)


func _stage_monsters(specs: Array) -> void:
	for s in specs:
		scene.tool_spawn(String(s[0]), s[1])


func _boss_index() -> int:
	for i in D.MONSTER_MAX:
		if scene.sim.monster_alive[i] == 1 and scene.sim.monster_type[i] == D.monster_index("boss"):
			return i
	return -1


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT) + "/" + name + ".png")
	print("SHOT ", name)
