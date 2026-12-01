extends SceneTree
## 1920×1080 无 HUD hero 图（P2-2，原创游戏内捕获，不含参考帧）。
## 用法：godot --path . --resolution 1280x720 -s tools/hero_shot.gd

const OUT := "res://docs/art-review/after/hero_1920x1080.png"
var vp: SubViewport
var scene


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/art-review/after"))
	call_deferred("_run")


func _run() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(1920, 1080)
	vp.size_2d_override = Vector2i(1920, 1080)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(vp)
	scene = load("res://scenes/main.tscn").instantiate()
	vp.add_child(scene)
	await _wait(30)
	scene.start_run(20261201)
	scene.debug_spawn_ordering_guest("soup", 0)
	scene.debug_spawn_ordering_guest("fish", 1)
	scene.debug_spawn_ordering_guest("platter", 2)
	scene.sim.dishes = {"soup": 2, "fish": 1, "platter": 1}
	scene.debug_teleport(Vector3(0.2, 0.34, 0.4))
	scene.ui.hud.visible = false
	scene.ui.title_panel.visible = false
	scene.ui.hide_prompt()
	scene.camera.size = 10.0
	scene.camera.position = Vector3(13.6, 15.5, 13.6)
	scene.camera.look_at(Vector3(0.2, 1.1, 0.1), Vector3.UP)
	await _wait(40)
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT))
	vp.queue_free()
	await process_frame
	InnMesh.cleanup()
	InnAssets.cleanup()
	print("HERO_SHOT_OK ", img.get_width(), "x", img.get_height())
	quit(0)


func _wait(n: int) -> void:
	for i in n:
		await process_frame
