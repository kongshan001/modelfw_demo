extends SceneTree

# Usage:
#   godot --path . -s tools/capture_character_ui.gd -- --shots
#   godot --path . --fixed-fps 30 -s tools/capture_character_ui.gd -- --video
#   godot --path . -s tools/capture_character_ui.gd -- --shots --video
#
# Screenshots are rendered through a 1920x1080 SubViewport with a 1280x720
# logical canvas override (1.5x). Video is captured at 30 fps into
# /tmp/char_ui_frames (1920x1080 JPEG frames -> ffmpeg MP4/GIF).

const SHOT_DIR := "res://docs/media/screenshots"
const FRAME_DIR := "/tmp/char_ui_frames"
const VIDEO_FRAMES := 300

var vp: SubViewport
var main_scene: Control
var ui: CharUI
var state: CharState


func _initialize() -> void:
	call_deferred("_run")


func _setup_viewport() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(1920, 1080)
	vp.size_2d_override = Vector2i(1280, 720)
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	main_scene = load("res://scenes/main.tscn").instantiate()
	vp.add_child(main_scene)
	await process_frame
	ui = main_scene.get("ui")
	state = main_scene.get("state")


func _save_shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path(SHOT_DIR)
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join(name)
	var img := vp.get_texture().get_image()
	img.save_png(path)
	print("SHOT ", path, " ", img.get_size())


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	await _setup_viewport()
	await create_timer(0.7).timeout
	if args.has("--video"):
		await _capture_video()
	if args.has("--shots") or not args.has("--video"):
		await _capture_shots()
	print("CAPTURE_DONE")
	quit()


func _capture_shots() -> void:
	# 1. default overview (matches the reference frame)
	ui.open_panel(true)
	await create_timer(0.45).timeout
	await _save_shot("01_overview_1920x1080.png")

	# 2. hover tooltip on 灵力 (same tooltip text as the reference frame)
	ui.show_tooltip("灵力", UILayout.row_left_label_rect(5))
	await create_timer(0.3).timeout
	await _save_shot("02_tooltip_1920x1080.png")
	ui.hide_tooltip()
	await create_timer(0.15).timeout

	# 3. F1 alignment overlay on the default view
	ui.set_align_overlay_visible(true)
	await create_timer(0.3).timeout
	await _save_shot("09_alignment_overlay_1920x1080.png")
	ui.set_align_overlay_visible(false)
	await create_timer(0.15).timeout

	# 4-6. 加点方案 popup: 推荐 / 自定义 / 其他
	ui.open_add_point(AddPointDialog.TAB_REC)
	await create_timer(0.75).timeout
	await _save_shot("03_addpoint_rec_1920x1080.png")

	# F1 overlay with popup open
	ui.set_align_overlay_visible(true)
	await create_timer(0.3).timeout
	await _save_shot("10_alignment_overlay_popup_1920x1080.png")
	ui.set_align_overlay_visible(false)
	await create_timer(0.15).timeout

	ui.add_dialog.select_pie(1)
	await create_timer(0.25).timeout
	await _save_shot("04_addpoint_rec_selected_1920x1080.png")

	ui.add_dialog.switch_tab(AddPointDialog.TAB_CUS)
	await create_timer(0.3).timeout
	ui.add_dialog.toggle_preview()
	await create_timer(0.3).timeout
	await _save_shot("05_addpoint_custom_1920x1080.png")
	ui.add_dialog.toggle_preview()
	ui.add_dialog.cancel()
	await create_timer(0.3).timeout

	ui.open_add_point(AddPointDialog.TAB_OTH)
	await create_timer(0.4).timeout
	await _save_shot("06_addpoint_other_1920x1080.png")
	ui.add_dialog.cancel()
	await create_timer(0.3).timeout

	# 7. level up -> potential 5, +/− allocation buttons appear, stats update
	ui.level_up()
	await create_timer(0.45).timeout
	state.add_point(2)
	state.add_point(2)
	state.add_point(4)
	await create_timer(0.5).timeout
	await _save_shot("07_levelup_alloc_1920x1080.png")

	# 8. detail card (↑) open
	ui.toggle_detail_card()
	await create_timer(0.3).timeout
	await _save_shot("08_detail_card_1920x1080.png")
	ui.toggle_detail_card()
	await create_timer(0.2).timeout

	# 9. 重置属性 confirm
	ui.request_reset()
	await create_timer(0.35).timeout
	await _save_shot("11_reset_dialog_1920x1080.png")
	ui.reset_dialog.confirm_for_test()
	await create_timer(0.5).timeout
	await _save_shot("12_after_reset_1920x1080.png")

	# 10. 官职 info dialog
	ui._open_info_rank()
	await create_timer(0.35).timeout
	await _save_shot("13_info_rank_1920x1080.png")
	ui.info_dialog.close()
	await create_timer(0.2).timeout

	# 11. closed / reopen state
	ui.close_panel()
	await create_timer(0.5).timeout
	await _save_shot("14_closed_reopen_1920x1080.png")
	ui.open_panel()
	await create_timer(0.5).timeout
	await _save_shot("15_reopened_1920x1080.png")


func _capture_video() -> void:
	var dir := FRAME_DIR
	DirAccess.make_dir_recursive_absolute(dir)
	var old := DirAccess.open(dir)
	if old != null:
		old.list_dir_begin()
		var fname := old.get_next()
		while fname != "":
			if fname.ends_with(".jpg") or fname.ends_with(".png"):
				old.remove(fname)
			fname = old.get_next()
		old.list_dir_end()

	# reset to the boot state so the clip reads as one session
	var fresh := (main_scene.get("ui") as CharUI)
	ui.open_panel(true)
	await create_timer(0.3).timeout

	var events := {
		12: func() -> void: ui.show_tooltip("攻击", UILayout.row_left_label_rect(2)),
		14: func() -> void: ui.show_tooltip("灵力", UILayout.row_left_label_rect(5)),
		40: func() -> void: ui.hide_tooltip(),
		52: func() -> void: ui.open_add_point(AddPointDialog.TAB_REC),
		78: func() -> void: ui.add_dialog.select_pie(1),
		92: func() -> void: ui.add_dialog.select_pie(2),
		104: func() -> void: ui.add_dialog.select_pie(0),
		118: func() -> void: ui.add_dialog.switch_tab(AddPointDialog.TAB_OTH),
		136: func() -> void: ui.add_dialog.select_other(1),
		150: func() -> void: ui.add_dialog.switch_tab(AddPointDialog.TAB_CUS),
		160: func() -> void: ui.add_dialog.toggle_preview(),
		178: func() -> void: ui.add_dialog.toggle_preview(),
		186: func() -> void: ui.add_dialog.custom_dec(2),
		190: func() -> void: ui.add_dialog.custom_inc(4),
		202: func() -> void: ui.add_dialog.confirm(),
		220: func() -> void: ui.level_up(),
		236: func() -> void: state.add_point(2),
		244: func() -> void: state.add_point(2),
		252: func() -> void: state.add_point(4),
		260: func() -> void: ui.request_reset(),
		272: func() -> void: ui.reset_dialog.confirm_for_test(),
		282: func() -> void: ui.close_panel(),
		291: func() -> void: ui.open_panel(),
		299: func() -> void: ui.hide_tooltip(),
	}
	var frame := 0
	while frame < VIDEO_FRAMES:
		if events.has(frame):
			events[frame].call()
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.save_jpg("%s/frame_%04d.jpg" % [dir, frame], 0.94)
		if frame % 60 == 0:
			print("video frame ", frame)
		frame += 1
		await process_frame
	print("VIDEO_DONE frames=", VIDEO_FRAMES)
