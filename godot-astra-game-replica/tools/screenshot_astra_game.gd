extends SceneTree
# 《星火暖屿》真实 GPU 截图矩阵（1280×720，SubViewport + own_world_3d）：
#   01 title / 02 overworld(char near fire, E prompt) / 03 fire drill / 04 fire blow 37% /
#   05 fire scatter 6% / 06 fire lit / 07 fish nibble(…) / 08 fish bite(!) / 09 build wall /
#   10 build 81 done + chimney smoke / 11 win / 12 pause-help(参数面板)
# 由 autoplay bot 驱动真实流程（非摆拍状态，除 02 用了同一条 PLAY 规则下的走位）。
# 用法：godot --path godot-astra-game-replica --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_astra_game.gd
# 末行 ASTRA_GAME_SHOTS_OK count=N / ASTRA_GAME_SHOTS_FAIL。

const OUT := "res://docs/shots"
const SIZE := Vector2i(1280, 720)
const GameSim = preload("res://scripts/game_sim.gd")
const AutoBot = preload("res://tools/autoplay_bot.gd")

var _vp: SubViewport
var _scene: Node
var _names: Array[String] = []
var _taken: Dictionary = {}


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	call_deferred("_run")


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.size_2d_override = SIZE
	_vp.size_2d_override_stretch = true
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	await _wait(40)
	print("GPU=", RenderingServer.get_video_adapter_name(), " method=", str(ProjectSettings.get_setting("rendering/renderer/rendering_method")))

	# 01 标题
	await _shot("01_title")

	# 02 大地图（PLAY + 走到篝火旁 → E 提示 + 活动任务）
	_scene.sim.begin_play()
	_scene.debug_set_player(-3.2, 4.35)
	_scene.debug_snap_camera()
	await _wait(20)
	await _shot("02_overworld")

	# 12 暂停/参数面板（在同一个大地图状态上打开）
	_scene.sim.paused = true
	await _wait(3)
	await _shot("12_pause_help")
	_scene.sim.paused = false

	# 复位到标题，交给 bot 走真实完整流程
	_scene.sim.reset_state()
	_scene.debug_snap_camera()
	await _wait(4)
	var bot: RefCounted = AutoBot.new()
	_scene.enable_bot(bot)

	var waits: Dictionary = {}
	var frames: int = 0
	while frames < 60 * 45 and _names.size() < 12:
		await process_frame
		frames += 1
		var sim: RefCounted = _scene.sim
		var m: int = int(sim.mode)

		if m == GameSim.Mode.FIRE and int(sim.fire_step) == 2 and float(sim.bow_heat) >= 0.55 and not _taken.has("03"):
			await _shot("03_fire_drill")
		if m == GameSim.Mode.FIRE and int(sim.fire_step) == 3 and bool(sim.spark_in_tinder) and int(sim.scatter_count) == 0 and float(sim.heat) >= 0.30 and not _taken.has("04"):
			await _shot("04_fire_blow_37")
		if m == GameSim.Mode.FIRE and float(sim.scatter_flash) > 0.6 and not _taken.has("05"):
			await _shot("05_fire_scatter_6")
		if m == GameSim.Mode.FIRE and bool(sim.fire_lit) and float(sim.fire_celebrate) > 0.3 and not _taken.has("06"):
			await _shot("06_fire_lit")
		if m == GameSim.Mode.FISH and int(sim.fish_state) == 1 and float(sim.fish_t) <= 0.42 and not _taken.has("07"):
			await _shot("07_fish_nibble")
		if m == GameSim.Mode.FISH and int(sim.fish_state) == 2 and float(sim.fish_t) <= 0.95 and not _taken.has("08"):
			await _shot("08_fish_bite")
		if m == GameSim.Mode.BUILD and int(sim.build_count) >= 39 and int(sim.build_count) <= 45 and not _taken.has("09"):
			await _shot("09_build_wall")
		if m == GameSim.Mode.BUILD and int(sim.build_count) >= 81 and float(sim.build_celebrate) > 0.38 and not _taken.has("10"):
			await _shot("10_build_done")
		if m == GameSim.Mode.WIN:
			waits["win"] = int(waits.get("win", 0)) + 1
			if int(waits["win"]) == 16 and not _taken.has("11"):
				await _shot("11_win")

	# 校验
	var ok: bool = _names.size() == 12
	for n in _names:
		var p: String = "%s/%s.png" % [OUT, n]
		if not FileAccess.file_exists(p):
			ok = false
			printerr("missing ", p)
			continue
		var img := Image.new()
		var err: int = img.load(ProjectSettings.globalize_path(p))
		if err != OK or img.get_width() != SIZE.x or img.get_height() != SIZE.y:
			ok = false
			printerr("bad image ", p, " err=", err)
	print("SHOT_NAMES=", ",".join(_names))
	print("ASTRA_GAME_SHOTS_OK count=%d" % _names.size() if ok else "ASTRA_GAME_SHOTS_FAIL count=%d" % _names.size())
	quit(0 if ok else 1)


func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = _vp.get_texture().get_image()
	var path: String = "%s/%s.png" % [OUT, nm]
	var err: int = img.save_png(ProjectSettings.globalize_path(path))
	if err != OK:
		printerr("FAILED save ", path, " err=", err)
	else:
		_names.append(nm)
		_taken[nm.substr(0, 2)] = true
		print("shot ", nm)
