extends SceneTree

## 真实 GPU 1920×1080 截图矩阵：全景 / 钟楼 / 房屋 / 喷泉 / 溪桥 / 细部 / 反向环绕 / HUD。
## 用法：godot --path godot-handdrawn-town -s tools/screenshot_town.gd

const OUT := "res://docs/shots"
const SIZE := Vector2i(1920, 1080)

var _scene
var _vp: SubViewport
var _shots := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	await process_frame
	await process_frame
	_scene.finish_fade()
	_scene.set_hud_scale(1.5)
	_scene.set_ui_visible(false)
	_scene.set_caption("")
	_scene.freeze_life(7.0)

	await _pose(0, 7.0)
	await _shot("00_overview")
	await _pose(1, 11.0)
	await _shot("01_clocktower")
	_scene.apply_custom_view(Vector3(-1.5, 3.2, 1.0), 58.0, 20.0, 22.0, true)
	_scene.freeze_life(9.0)
	await _settle()
	await _shot("02_houses")
	await _pose(2, 13.0)
	await _shot("03_fountain")
	await _pose(3, 15.0)
	await _shot("04_stream_bridge")
	_scene.apply_custom_view(Vector3(-1.0, 12.3, -7.2), 18.0, 6.0, 6.0, true)
	_scene.freeze_life(17.0)
	await _settle()
	await _shot("05_detail")
	_scene.apply_custom_view(Vector3(0, 3.6, 0), 214.0, 28.0, 40.5, true)
	_scene.freeze_life(21.0)
	await _settle()
	await _shot("06_reverse_orbit")
	_scene.set_ui_visible(true)
	_scene.set_ui_visible(false)
	_scene.set_caption("")
	_scene.apply_custom_view(Vector3(2.0, -1.0, 19.0), 42.0, 11.0, 22.0, true)
	_scene.freeze_life(26.0)
	await _settle()
	await _shot("07_island_falls")
	_scene.set_ui_visible(true)
	_scene.apply_view(0, true)
	_scene.freeze_life(29.0)
	_scene.set_caption("纸屿钟楼 · 手绘低模小镇")
	_vp.msaa_3d = Viewport.MSAA_2X
	await create_timer(1.2).timeout
	await _settle()
	await _shot("08_hud")
	print("TOWN_SHOTS_OK count=%d" % _shots)
	quit(0)


func _pose(index: int, life_t: float) -> void:
	_scene.set_ui_visible(false)
	_scene.set_caption("")
	_scene.apply_view(index, true)
	_scene.freeze_life(life_t)
	await _settle()


func _settle() -> void:
	await create_timer(0.6).timeout
	await process_frame
	await RenderingServer.frame_post_draw


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := _vp.get_texture().get_image()
	var path := "%s/%s.png" % [OUT, shot_name]
	var err := image.save_png(path)
	if err != OK:
		printerr("failed to save ", path, ": ", err)
	else:
		_shots += 1
		print("SHOT ", path, " ", image.get_width(), "x", image.get_height())
