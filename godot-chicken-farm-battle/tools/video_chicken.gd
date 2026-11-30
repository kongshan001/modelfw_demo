extends SceneTree

## 10 秒 1280×720 演示帧采集（15fps，150 帧）：农场 → 战斗 → 首领 → 胜利。
## godot --path godot-chicken-farm-battle --resolution 1280x720 -s tools/video_chicken.gd
## 帧输出 /tmp/chicken_video/frame_%04d.png；ffmpeg 再编码 MP4/GIF。

const OUT_DIR := "/tmp/chicken_video"
const FPS := 15
const FRAMES := 150

var vp: SubViewport
var scene: Node


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	scene = load("res://scenes/main.tscn").instantiate()
	vp.add_child(scene)
	await process_frame
	await create_timer(0.5).timeout
	scene.set_capture_mode(true)
	scene.tool_demo_farm()
	for i in 8:
		scene.capture_step(1.0 / FPS)
	var frame := 0
	var stage := 0
	while frame < FRAMES:
		if frame == 30 and stage == 0:
			stage = 1
			scene.tool_demo_battle()
			scene.tool_set_wave(3)
			scene.tool_advance(2.2)
			_stage([
				["slime", Vector2(880, 318)], ["slime", Vector2(926, 386)],
				["fang", Vector2(966, 344)], ["golem", Vector2(1010, 420)],
				["fang", Vector2(1062, 322)], ["slime", Vector2(1120, 390)],
				["slime", Vector2(1180, 344)]
			])
			scene.tool_advance(0.5)
		if frame == 78 and stage == 1:
			stage = 2
			scene.tool_set_wave(6)
			scene.sim.spawn_queue.clear()
			_stage([
				["boss", Vector2(872, 366)],
				["golem", Vector2(1032, 312)], ["golem", Vector2(1036, 440)],
				["fang", Vector2(958, 288)], ["fang", Vector2(972, 462)],
				["slime", Vector2(1108, 352)], ["slime", Vector2(1146, 418)]
			])
			var bidx := _boss_index()
			if bidx >= 0:
				scene.sim.monster_slam_cd[bidx] = 1.2
			scene.tool_advance(0.6)
		if frame == 118 and stage == 2:
			stage = 3
			scene.tool_kill_all_monsters()
			scene.tool_advance(0.45)
		scene.capture_step(1.0 / FPS)
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.save_png("%s/frame_%04d.png" % [OUT_DIR, frame])
		frame += 1
	print("CHICKEN_VIDEO_FRAMES_OK frames=", FRAMES, " fps=", FPS)
	quit(0)


func _stage(specs: Array) -> void:
	for s in specs:
		scene.tool_spawn(String(s[0]), s[1])


func _boss_index() -> int:
	for i in ChickenData.MONSTER_MAX:
		if scene.sim.monster_alive[i] == 1 and scene.sim.monster_type[i] == ChickenData.monster_index("boss"):
			return i
	return -1
