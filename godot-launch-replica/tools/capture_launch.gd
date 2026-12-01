extends SceneTree

# 10 秒 / 30fps / 1280×720 演示帧采集（标题→农场→点单→烹饪→上菜→射鱼→夜湖）。
# 用法：godot --path godot-launch-replica --fixed-fps 30 -s tools/capture_launch.gd
# 输出：/tmp/lantern_frames/frame_0000.jpg … frame_0299.jpg，之后用 tools/build_media.sh 编码。

const FRAME_DIR := "/tmp/lantern_frames"
const FRAME_COUNT := 300

var vp: SubViewport
var scene
var guest


func _initialize() -> void:
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(FRAME_DIR)
	_clean()
	call_deferred("_run")


func _clean() -> void:
	var dir := DirAccess.open(FRAME_DIR)
	if dir == null:
		return
	dir.list_dir_begin()
	var file := dir.get_next()
	while file != "":
		if file.ends_with(".jpg") or file.ends_with(".png"):
			dir.remove(file)
		file = dir.get_next()
	dir.list_dir_end()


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
	await _wait(12)

	for frame in FRAME_COUNT:
		_stage(frame)
		await process_frame
		await RenderingServer.frame_post_draw
		var image := vp.get_texture().get_image()
		var path := "%s/frame_%04d.jpg" % [FRAME_DIR, frame]
		var err := image.save_jpg(path, 0.93)
		if err != OK:
			printerr("FRAME_FAIL ", frame, " err=", err)
			quit(1)
			return
		if frame % 30 == 0:
			print("FRAME ", frame)
	vp.queue_free()
	await process_frame
	InnMesh.cleanup()
	InnAssets.cleanup()
	print("LANTERN_BAY_CAPTURE_OK frames=%d" % FRAME_COUNT)
	quit(0)


func _stage(frame: int) -> void:
	match frame:
		30:
			scene.start_run(20261201)
			scene.debug_teleport(Vector3(0.4, 0.34, 0.9))
		66:
			scene.debug_teleport(Vector3(-3.7, 0.34, 1.5))
		75:
			scene.world.plots[0].interact(scene.player)
		81:
			scene.world.plots[1].interact(scene.player)
		92:
			scene.debug_teleport(Vector3(0.3, 0.34, -1.4))
			guest = scene.debug_spawn_ordering_guest("soup", 0)
		138:
			scene.debug_teleport(Vector3(2.9, 0.34, -1.6))
			scene.open_cooking()
		150:
			scene.ui.select_recipe(0)
			scene.request_cook()
		190:
			scene.close_cooking()
			scene.sim.dishes["soup"] = 1
			if guest != null:
				scene.debug_teleport(guest.table.global_position + Vector3(0, 0.34, 1.6))
		200:
			if guest != null and guest.state == "ordering":
				guest.table.interact(scene.player)
		208:
			if guest != null and guest.state == "eating":
				guest.eat_timer = 0.05
		240:
			scene.debug_teleport(Vector3(1.3, 0.34, 5.6))
		248:
			var fish = scene.world.fish_spots[0]
			scene.vfx.arrow(scene.player.global_position + Vector3(0, 0.8, 0), fish.get_fish_position())
			scene.resolve_arrow(fish.get_fish_position())
		262:
			scene.sim.day = 2
			scene.debug_set_day_time(0.93)
			scene.debug_teleport(Vector3(0.6, 0.34, 5.4))


func _wait(n: int) -> void:
	for i in n:
		await process_frame
