extends SceneTree
## 10 秒 / 30fps 源帧采集（1280×720 JPEG）：
## 基地 → 部署/移动 → 搜箱 → 交火 → 背包 → 撤离 → 结算成功。
## 用法：godot --path . --fixed-fps 30 -s tools/capture_extraction.gd
## 输出：/tmp/extraction_frames/frame_0000.jpg … frame_0299.jpg
## 之后用 ffmpeg 编码 MP4/GIF（命令见 README）。

const FRAME_DIR := "/tmp/extraction_frames"
const FRAME_COUNT := 300
const SIZE := Vector2i(1280, 720)
const SAVE := "user://afterwave_video_save.json"

var vp: SubViewport
var main
var _chest_pos := Vector2.ZERO
var _frame := 0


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
	for _i in range(6):
		await process_frame

	var chests: Array = []
	for f in range(FRAME_COUNT):
		_frame = f
		if f == 29:
			main.demo_start_raid()
			main.demo_set_god(true)
			chests = main.demo_get_chests()
			_chest_pos = chests[0].global_position
		elif f >= 31 and f <= 74:
			# 沿安全路径移动：出生点 → 播音室门口 → 补给箱旁
			var t := float(f - 31) / 43.0
			var pos := Vector2.ZERO
			if t < 0.35:
				pos = Vector2(300, 760).lerp(Vector2(470, 652), t / 0.35)
			elif t < 0.7:
				pos = Vector2(470, 652).lerp(Vector2(470, 532), (t - 0.35) / 0.35)
			else:
				pos = Vector2(470, 532).lerp(Vector2(270, 518), (t - 0.7) / 0.3)
			main.demo_move(pos)
			main.demo_aim_at(_chest_pos)
			if f > 36:
				main.demo_set_crosshair(_screen_of(_chest_pos))
		elif f == 75:
			main.demo_set_manual_interaction(true)
			main.demo_aim_at(_chest_pos)
			main.demo_prompt("按住 E 搜索补给箱", -1.0, "箱内约 %d 件 · 背包 1 / 24 格" % chests[0].loot_count())
		elif f >= 76 and f <= 95:
			if chests[0].has_loot():
				main.demo_search_chest(0, 0.058)
			main.demo_set_crosshair(_screen_of(_chest_pos))
		elif f == 96:
			main.demo_aim_at(_chest_pos)
		elif f == 104:
			main.demo_set_manual_interaction(false)
			main.demo_set_crosshair(Vector2(-1, -1))
			main.demo_stage_combat()
		elif f >= 104 and f <= 186:
			var enemies: Array = main.demo_get_enemies()
			var t2 := float(f - 104) * 0.09
			main.demo_move(Vector2(1000, 800) + Vector2(sin(t2 * 1.6) * 46.0, cos(t2 * 1.15) * 22.0))
			var target = null
			for idx in [0, 1, 6]:
				if idx < enemies.size() and is_instance_valid(enemies[idx]) and enemies[idx].is_alive():
					target = enemies[idx]
					break
			if target != null:
				main.demo_aim_at(target.global_position)
				main.demo_set_crosshair(_screen_of(target.global_position))
				if f >= 108 and (f - 108) % 4 == 0:
					main.demo_fire_at(target.global_position)
		elif f == 187:
			main.hud.announce_time = 0.0
			main.demo_add_demo_loot()
			main.demo_open_backpack()
			var pack = main.demo_get_backpack()
			var inv = main.demo_get_inventory()
			if pack != null and inv != null:
				var sel := 0
				for i in range(inv.entries.size()):
					if inv.entries[i]["id"] == "scope_mini":
						sel = int(inv.entries[i]["y"]) * 6 + int(inv.entries[i]["x"])
				pack.selected_index = sel
				pack.refresh()
		elif f == 217:
			main.demo_close_backpack()
		elif f == 218:
			main.hud.announce_time = 0.0
			main.demo_set_manual_interaction(false)
			main.demo_freeze_rules(false)
			for en in main.demo_get_enemies():
				if is_instance_valid(en) and en.is_alive():
					en.player = null
					en.state = "PATROL"
					en.target_visible = false
					en.alert_flash = 0.0
			main.demo_extraction_setup()
			main.demo_set_manual_interaction(false)
			main.demo_set_crosshair(Vector2(640, 300))
		elif f >= 240 and f <= 244:
			var ex = main.demo_get_extraction()
			main.demo_set_crosshair(_screen_of(ex.global_position) + Vector2(0, -40))
		elif f == 252:
			main.demo_force_extraction_progress(2.5)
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
	print("EXTRACTION_VIDEO_FRAMES_OK frames=%d" % FRAME_COUNT)
	quit(0)
