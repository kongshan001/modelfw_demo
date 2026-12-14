extends SceneTree
## 10 秒 / 30fps 源帧采集（1280×720 JPEG）：SDF 手电软阴影演示
## 基地 → 手电光束扫过墙角/木箱 → 关灯/开灯 → 潜行暴露/交火 → SDF 调试 → A/B 暮色 → 光束收尾。
## 用法：godot --path . --fixed-fps 30 -s tools/capture_stealth.gd
## 输出：/tmp/stealth_frames/frame_0000.jpg … frame_0299.jpg

const FRAME_DIR := "/tmp/stealth_frames"
const FRAME_COUNT := 300
const SIZE := Vector2i(1280, 720)
const SAVE := "user://afterwave_stealth_video_save.json"

var vp: SubViewport
var main
var _enemies: Array = []


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(FRAME_DIR)
	_clean_frames()
	call_deferred("_run")


func _clean_frames() -> void:
	var dir := DirAccess.open(FRAME_DIR)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name.ends_with(".jpg") or name.ends_with(".png"):
			dir.remove(name)
		name = dir.get_next()
	dir.list_dir_end()


func _screen_of(world_pos: Vector2) -> Vector2:
	var cam: Camera2D = main.camera
	return (world_pos - cam.get_screen_center_position()) * cam.zoom + Vector2(640, 360)


func _stash_enemies() -> void:
	for en in _enemies:
		if is_instance_valid(en):
			en.player = null
			en.state = "PATROL"
			en.target_visible = false
			en.alert_flash = 0.0
			en.global_position = Vector2(2200, 1320)


func _restore_enemies() -> void:
	var pl = main.demo_get_player()
	for en in _enemies:
		if is_instance_valid(en):
			en.player = pl


func _run() -> void:
	vp = SubViewport.new()
	vp.size = SIZE
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	root.add_child(vp)
	main = load("res://scenes/main.tscn").instantiate()
	vp.add_child(main)
	for _i in range(10):
		await process_frame
	main.demo_use_save_path(SAVE)
	main.demo_seed_state()
	for _i in range(8):
		await process_frame

	for f in range(FRAME_COUNT):
		if f == 22:
			main.demo_start_raid()
			main.demo_set_god(true)
			main.demo_freeze_rules(true)
			main.demo_set_manual_interaction(true)
			_enemies = main.demo_get_enemies()
			_stash_enemies()
		elif f >= 24 and f <= 88:
			# 中庭：光束从北向南扫过基座与木箱，软阴影随手电移动
			var t := float(f - 24) / 64.0
			var pos := Vector2(860.0 + 60.0 * t, 760.0)
			var ang := lerpf(-0.16, 0.14, t)
			var aim := pos + Vector2(cos(ang), sin(ang)) * 420.0
			main.demo_move(pos)
			main.demo_aim_at(aim)
			main.demo_set_crosshair(_screen_of(aim))
		elif f >= 89 and f <= 126:
			# 绕过隔断墙去木箱下角（避开 x=900..924 的竖墙）
			var t2 := float(f - 89) / 37.0
			var pos2 := Vector2.ZERO
			if t2 < 0.4:
				pos2 = Vector2(920, 760).lerp(Vector2(960, 845), t2 / 0.4)
			else:
				pos2 = Vector2(960, 845).lerp(Vector2(950, 1105), (t2 - 0.4) / 0.6)
			var aim2 := pos2 + Vector2(0.82, -0.57) * 300.0
			main.demo_move(pos2)
			main.demo_aim_at(aim2)
			main.demo_set_crosshair(Vector2(-1, -1))
		elif f >= 127 and f <= 150:
			# 墙角半影：光擦木箱上角
			var t3 := float(f - 127) / 23.0
			var pos3 := Vector2(950, 1105)
			var base_ang := Vector2(1150.0 - pos3.x, 970.0 - pos3.y).angle()
			var aim3 := pos3 + Vector2.from_angle(base_ang + 0.06 * sin(t3 * TAU)) * 300.0
			main.demo_move(pos3)
			main.demo_aim_at(aim3)
			main.demo_set_crosshair(Vector2(-1, -1))
		elif f == 151:
			main.demo_set_flashlight(false)
			main.hud.announce_time = 0.0
		elif f == 159:
			main.demo_set_flashlight(true)
			main.hud.announce_time = 0.0
		elif f >= 160 and f <= 165:
			main.hud.announce_time = 0.0
		elif f == 166:
			# 潜行暴露：交火站位（哨兵/猎犬/守夜人警觉）
			_restore_enemies()
			main.demo_set_manual_interaction(false)
			main.demo_stage_combat()
			main.hud.announce_time = 0.0
		elif f >= 167 and f <= 212:
			var t4 := float(f - 167) / 45.0
			var pl_pos := Vector2(1000, 800) + Vector2(sin(t4 * 5.0) * 26.0, cos(t4 * 3.6) * 12.0)
			main.demo_move(pl_pos)
			var target = null
			for idx in [1, 0, 6]:
				if idx < _enemies.size() and is_instance_valid(_enemies[idx]) and _enemies[idx].is_alive():
					target = _enemies[idx]
					break
			if target != null:
				main.demo_aim_at(target.global_position)
				main.demo_set_crosshair(_screen_of(target.global_position))
				if f == 180 or f == 187 or f == 194:
					main.demo_fire_at(target.global_position)
			main.hud.announce_time = 0.0
		elif f == 213:
			main.demo_set_debug(1)
			main.hud.announce_time = 0.0
		elif f == 225:
			main.demo_set_debug(0)
			main.demo_set_lighting_mode("dusk")
			main.hud.announce_time = 0.0
		elif f == 243:
			main.demo_set_lighting_mode("sdf")
			_stash_enemies()
			main.demo_set_manual_interaction(true)
			main.demo_teleport(Vector2(860, 760))
			main.demo_aim_at(Vector2(1250, 720))
			main.demo_set_crosshair(Vector2(-1, -1))
			main.hud.announce_time = 0.0
		elif f >= 244 and f <= 299:
			var t5 := float(f - 244) / 55.0
			var pos5 := Vector2(860.0 + 40.0 * t5, 760.0)
			var ang5 := lerpf(0.16, -0.14, t5)
			var aim5 := pos5 + Vector2(cos(ang5), sin(ang5)) * 420.0
			main.demo_move(pos5)
			main.demo_aim_at(aim5)
			main.demo_set_crosshair(_screen_of(aim5))
		await RenderingServer.frame_post_draw
		var image: Image = vp.get_texture().get_image()
		var path := "%s/frame_%04d.jpg" % [FRAME_DIR, f]
		var err := image.save_jpg(path, 0.9)
		if err != OK:
			printerr("FAILED frame ", f, " err=", err)
			quit(1)
			return
		if f % 30 == 0:
			print("FRAME ", f)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("EXTRACTION_STEALTH_VIDEO_FRAMES_OK frames=%d" % FRAME_COUNT)
	quit(0)
