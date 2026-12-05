extends SceneTree
# 真实 GPU 截图：晨采/烹饪/黄昏挂灯/客人过桥/上菜/夜间升级/河灯会/干净宽景。
# 用法：godot --path . --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_valley_life.gd
# 末行 VALLEY_LIFE_SHOTS_OK。

const OUT := "res://shots"
const SIZE := Vector2i(1280, 720)
const NODE_POS := {
	"fish_east": Vector2(2.95, 4.55),
	"veg_east": Vector2(2.9, 14.4),
	"persimmon_west": Vector2(-5.25, 4.05),
}
var _vp: SubViewport
var _scene

func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	call_deferred("_run")

func _run() -> void:
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.size_2d_override = Vector2i(1280, 720)
	_vp.size_2d_override_stretch = true
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	await _wait(24)
	_scene.debug_capture_mode(true)
	var st: Dictionary = _scene.get_state()
	print("GPU=", st["gl"]["renderer"], " method=", st["gl"]["method"])

	# 01 晨 · 营地
	_scene.debug_setup(1, "morning", {
		"basket": {"fish": 1, "veg": 1}, "photo": "follow",
	})
	_scene.sim_speed = 0.0
	await _wait(8)
	await _shot("01_morning_camp")

	# 02 晨 · 河湾采集（交互提示 + 光圈）
	_scene.debug_setup(1, "morning", {
		"basket": {"fish": 2, "veg": 1},
		"player": Vector2(NODE_POS["fish_east"].x + 0.75, NODE_POS["fish_east"].y + 0.75),
		"photo": "fish",
	})
	_scene.sim_speed = 0.0
	await _wait(8)
	_scene._update_interactions()
	await _wait(2)
	await _shot("02_gather_fish")

	# 03 午 · 灶台烹饪（面板 + 蒸汽）
	_scene.debug_setup(1, "noon", {
		"basket": {"fish": 2, "persimmon": 2, "veg": 2},
		"photo": "camp", "open_cook": true,
		"player": Vector2(4.25, 14.4),
	})
	_scene._on_cook_pressed("fish_soup")
	_scene.sim.cook_time_left = 5.6
	_scene.sim.cook_total = 10.0
	_scene.sim_speed = 0.0
	await _wait(10)
	await _shot("03_cook_panel")

	# 04 暮 · 桥头挂灯前（提灯 + 提示）
	_scene.debug_setup(1, "dusk", {
		"basket": {"fish": 2, "veg": 1},
		"player": Vector2(5.0, 3.0),
		"photo": "bridge_lamp",
	})
	_scene.sim_speed = 0.0
	await _wait(8)
	_scene._update_interactions()
	await _wait(2)
	await _shot("04_dusk_lamp_prompt")

	# 05 暮 · 灯亮，客人过桥
	_scene.debug_setup(1, "dusk", {
		"lamp": "bridge", "walking": true, "walk_frac": 0.22,
		"player": Vector2(5.2, 2.2), "photo": "stones",
		"basket": {"fish": 2, "veg": 1},
	})
	_scene.sim_speed = 0.0
	await _wait(8)
	await _shot("05_dusk_guests_crossing")

	# 06 暮 · 营地待客（客人卡 + 上菜提示）
	_scene.debug_setup(1, "dusk", {
		"lamp": "camp", "waiting": true,
		"dishes": {"fish_soup": 1, "sweet_fruit": 1},
		"player": Vector2(6.4, 14.4), "photo": "camp",
		"basket": {"fish": 1},
	})
	_scene.sim_speed = 0.0
	await _wait(8)
	_scene._update_interactions()
	await _wait(2)
	await _shot("06_dusk_serve")

	# 07 夜 · 收摊升级（真实招待 3 位后结算）
	_scene.debug_setup(5, "dusk", {
		"lamp": "camp", "waiting": true, "room": 2, "ferry": 2,
		"coins": 60, "wood": 6, "rep": 20,
		"dishes": {"mushroom_soup": 1, "sweet_fruit": 1, "fish_soup": 1},
		"player": Vector2(6.4, 14.4), "photo": "night_camp",
	})
	_scene.sim_speed = 0.0
	_scene.debug_serve_waiting()
	_scene.debug_end_dusk()
	_scene.toast_timer = 0.0
	if _scene.toast != null:
		_scene.toast.modulate.a = 0.0
	await _wait(12)
	await _shot("07_night_upgrade")

	# 08 河灯会 · 三位客人
	_scene.debug_setup(7, "dusk", {
		"lamp": "camp", "waiting": true, "room": 2, "stove": 2, "ferry": 2,
		"rep": 31, "coins": 120, "wood": 10,
		"dishes": {"mushroom_soup": 1, "grilled_fish": 1, "persimmon_mushroom": 1},
		"player": Vector2(6.1, 14.7), "photo": "festival",
	})
	_scene.sim_speed = 0.0
	await _wait(10)
	await _shot("08_festival_guests")

	# 09 河灯会 · 结算重开（真实走一遍上菜→结算）
	_scene.debug_setup(7, "dusk", {
		"lamp": "camp", "waiting": true, "room": 2, "stove": 2, "ferry": 2,
		"rep": 31, "coins": 120, "wood": 10,
		"dishes": {"mushroom_soup": 1, "grilled_fish": 1, "persimmon_mushroom": 1},
		"player": Vector2(6.5, 14.5), "photo": "night_camp",
	})
	_scene.sim_speed = 0.0
	_scene.debug_serve_waiting()
	_scene.debug_end_dusk()
	_scene.toast_timer = 0.0
	if _scene.toast != null:
		_scene.toast.modulate.a = 0.0
	await _wait(12)
	await _shot("09_festival_result")

	# 10 干净展示（隐藏 UI 与世界标签，黄昏营地）
	_scene.debug_setup(7, "dusk", {
		"lamp": "camp", "waiting": true, "room": 2, "stove": 2, "ferry": 2,
		"rep": 31, "coins": 120, "wood": 10,
		"dishes": {"mushroom_soup": 1, "grilled_fish": 1, "persimmon_mushroom": 1},
		"player": Vector2(6.1, 14.7), "photo": "festival", "clean": true,
	})
	_scene.sim_speed = 0.0
	await _wait(8)
	_scene.toggle_ui()
	for id in _scene.node_visuals.keys():
		(_scene.node_visuals[id]["ring"] as MeshInstance3D).queue_free()
	for key in _scene.lamp_visuals.keys():
		(_scene.lamp_visuals[key]["ring"] as MeshInstance3D).queue_free()
	if _scene.stove_ring != null:
		_scene.stove_ring.queue_free()
	await _wait(6)
	await _shot("10_clean_dusk_wide")
	_scene.toggle_ui()
	_scene.debug_set_clean(false)

	var names := ["01_morning_camp", "02_gather_fish", "03_cook_panel", "04_dusk_lamp_prompt",
		"05_dusk_guests_crossing", "06_dusk_serve", "07_night_upgrade",
		"08_festival_guests", "09_festival_result", "10_clean_dusk_wide"]
	var ok := true
	for n in names:
		if not FileAccess.file_exists("%s/%s.png" % [OUT, n]):
			ok = false
			printerr("missing ", n)
	print("VALLEY_LIFE_SHOTS_OK" if ok else "VALLEY_LIFE_SHOTS_FAIL")
	quit(0 if ok else 1)

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = _vp.get_texture().get_image()
	var path := "%s/%s.png" % [OUT, name]
	var err: int = img.save_png(ProjectSettings.globalize_path(path))
	if err != OK:
		printerr("FAILED save ", path, " err=", err)
	else:
		print("SHOT ", path, " ", img.get_width(), "x", img.get_height())
