extends SceneTree

# T-20261203-005 M 档「工程整合」出片 / 测量捕获（1280×720，真实 GPU，HUD 关闭，无调试视图）：
#   A) 俯视静止（23.5m）：01_topdown_still.png、03_tmap_still.png（雾体 RT alpha=T）、
#      3/4 静止（16.2m / 48.5°）：05_34_still.png；
#      静止 10s / 15fps 序列（/tmp/rework_m_static，供带通 std / 主波长 / 相关时间）。
#   B) 5 m/s 尾流：02_topdown_wake.png、06_34_wake.png、04_tmap_wake.png；
#      同步参考场景 B（双场景 lockstep：同一 fog seed/步长/机器人，车辆停在同一位置）
#      → 02b_topdown_wake_ref.png。A−B 的同一 ROI 差即尾流 ΔL*（隔离环境演化）。
#   C) 10s 主片（30fps / 300 帧，无调试帧）：
#      0–2s 俯视静止（呼吸）→ 2–5s 俯视 5 m/s 尾流 → 5–7.5s 3/4 中景（5 m/s）→
#      7.5–10s 俯视近景 17.5m（7 m/s 尾流卷动）。
# 用法：godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/capture_rework_m.gd
#       REWORK_M_FAST=1 只出 still/wake/T-map（不跑 10s 序列与主片），用于调参。
#       REWORK_M_ITER=1 以 640×360 出 still/T-map + 10s 静止序列后退出（动力学调参轮，
#       输出到 /tmp/rework_m_iter，不覆盖 1280 正式证据）。

const FIXED_DT := 1.0 / 60.0
const OUT_DIR := "res://docs/rework-M/engineer"
const ITER_DIR := "/tmp/rework_m_iter"
const FILM_DIR := "/tmp/rework_m_frames"
const STATIC_DIR := "/tmp/rework_m_static"
const DRIVE_SPEED := 5.0
const NEAR_SPEED := 7.0
const ACCEL := 7.0
const DRIVE_TIME := 3.0
const WARMUP := 150

var _vp_a: SubViewport
var _scene_a
var _cam_a
var _vp_b: SubViewport
var _scene_b
var _cam_b
var _meta := {}
var _size := Vector2i(1280, 720)
var _out_dir := OUT_DIR
var _iter := false
const ITER_FOG_DIR := "/tmp/rework_m_fogrt"


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var fast := OS.get_environment("REWORK_M_FAST") == "1"
	var iter := OS.get_environment("REWORK_M_ITER") == "1"
	_iter = iter
	if iter:
		_size = Vector2i(640, 360)
		_out_dir = ITER_DIR
		_make_clean_dir(ITER_FOG_DIR)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	if not fast:
		if not iter:
			_make_clean_dir(FILM_DIR)
		_make_clean_dir(STATIC_DIR)
	# A/B 两个场景从同一帧开始 lockstep 处理：机器人相位一致，尾流 A−B 差分才只含车辆影响。
	_vp_a = _make_viewport()
	_scene_a = load("res://scenes/main.tscn").instantiate()
	_vp_a.add_child(_scene_a)
	_vp_b = _make_viewport()
	_scene_b = load("res://scenes/main.tscn").instantiate()
	_vp_b.add_child(_scene_b)
	await process_frame
	await create_timer(1.2).timeout
	_setup_scene(_scene_a)
	_setup_scene(_scene_b)
	_cam_a = _scene_a.get_camera_rig()
	_cam_b = _scene_b.get_camera_rig()
	await create_timer(0.6).timeout

	# ── A) 俯视静止 + 3/4 静止 + T-map + 10s 静止序列 ────────────────────
	_scene_a.reset_fog()
	_scene_a.set_player_pose(Vector3(0.0, 0.0, 8.0), 0.0)
	_scene_a.set_camera_mode(3)
	_scene_a.set_view_mode(0)
	_scene_a.clear_scripted_drive()
	_cam_a.update(0.0, true)
	await _frames(WARMUP)
	await _shot(_vp_a, "01_topdown_still")
	await _fog_alpha("03_tmap_still")
	_scene_a.set_player_pose(Vector3(0.0, 0.0, 7.0), 0.0)
	_scene_a.set_camera_mode(1)
	_cam_a.update(0.0, true)
	await _frames(90)
	await _shot(_vp_a, "05_34_still")
	_scene_a.set_player_pose(Vector3(0.0, 0.0, 8.0), 0.0)
	_scene_a.set_camera_mode(3)
	_cam_a.update(0.0, true)
	await _frames(30)
	if not fast:
		await _static_sequence(600, 4)   # 60Hz × 600 帧 = 10s，每 4 帧存一次 → 15fps

	# ── B) 5 m/s 尾流 + 同步参考 ──────────────────────────────────────
	var end_x := _drive_distance(DRIVE_TIME, DRIVE_SPEED, ACCEL)
	var start := Vector3(-16.0, 0.0, 0.0)
	var heading := -PI * 0.5
	_scene_a.reset_fog()
	_scene_b.reset_fog()
	_scene_a.set_player_pose(start, heading)
	_scene_a.set_camera_mode(3)
	_scene_a.set_view_mode(0)
	_scene_a.set_scripted_drive(DRIVE_SPEED / 7.0, 0.0)
	_scene_b.set_player_pose(Vector3(start.x + end_x, 0.0, start.z), heading)
	_scene_b.set_camera_mode(3)
	_scene_b.set_view_mode(0)
	_scene_b.clear_scripted_drive()
	_scene_b.get_player().speed = 0.0
	_scene_b.get_player().velocity = Vector3.ZERO
	_cam_a.update(0.0, true)
	_cam_b.update(0.0, true)
	for i in int(DRIVE_TIME / FIXED_DT):
		await process_frame
	_cam_a.update(0.0, true)
	_cam_b.update(0.0, true)
	var pa: Vector3 = _scene_a.get_player().global_position
	var pb: Vector3 = _scene_b.get_player().global_position
	print("REWORK_M_WAKE_POSE a=(%.3f, %.3f) b=(%.3f, %.3f) delta=%.3f expected_end=%.3f" % [
			pa.x, pa.z, pb.x, pb.z, absf(pa.x - pb.x), start.x + end_x])
	# 俯视相机参数必须在切 3/4 之前记录（T-20261203-007：修复 T-005 meta 用的是 3/4 机位，
	# 导致尾流 ROI 的 px/m 翻倍、量到车后 11–17m 的错误区域）。
	var cam3: Camera3D = _cam_a.camera
	var truck_screen: Vector2 = cam3.unproject_position(
			_scene_a.get_player().global_position + Vector3(0.0, 1.0, 0.0))
	print("REWORK_M_WAKE_CAM cam=(%.2f,%.2f,%.2f) fov=%.1f truck_screen=(%.0f,%.0f) player=(%.2f,%.2f)" % [
			cam3.global_position.x, cam3.global_position.y, cam3.global_position.z, cam3.fov,
			truck_screen.x, truck_screen.y,
			_scene_a.get_player().global_position.x, _scene_a.get_player().global_position.z])
	var wake_cam := {
		"camera_x": cam3.global_position.x,
		"camera_z": cam3.global_position.z,
		"camera_y": cam3.global_position.y,
		"camera_fov": cam3.fov,
	}
	await _shot_pair()
	await _fog_alpha("04_tmap_wake")
	await _sim_map("05_sim_wake")
	_scene_a.set_camera_mode(1)
	_cam_a.update(0.0, true)
	await _frames(20)
	await _shot(_vp_a, "06_34_wake")
	var wake_meta := {
		"player_a": [pa.x, pa.z],
		"player_b": [_scene_b.get_player().global_position.x,
				_scene_b.get_player().global_position.z],
		"drive_speed": DRIVE_SPEED,
	}
	wake_meta.merge(wake_cam)
	_meta = {
		"still": {"player": [0.0, 8.0], "camera_mode": 3},
		"still_34": {"player": [0.0, 7.0], "camera_mode": 1},
		"wake": wake_meta,
		"quality": 2,
		"size": [_size.x, _size.y],
		"fps_static": 15,
		"fps_film": 30,
		"fixed_dt": FIXED_DT,
	}
	_write_meta()
	if fast:
		print("REWORK_M_FAST_OK still/wake/34 captured (no static seq / film)")
		quit(0)
		return
	if iter:
		print("REWORK_M_ITER_OK still/wake/tmap/static captured -> %s" % _out_dir)
		quit(0)
		return

	# ── C) 10s 主片（30fps，无调试视图）───────────────────────────────
	# 参考场景只用于尾流测量；主片前停掉 B 的进程/视口更新以省 GPU。
	_scene_b.set_process(false)
	_scene_b.fog_sim.paused = true
	_scene_b.world_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp_b.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_scene_a.clear_scripted_drive()

	# 段 1（0–2s）：俯视静止呼吸。
	_scene_a.reset_fog()
	_scene_a.set_player_pose(Vector3(0.0, 0.0, 8.0), 0.0)
	_scene_a.set_camera_mode(3)
	_scene_a.set_view_mode(0)
	_cam_a.update(0.0, true)
	await _frames(WARMUP)
	await _film_frames(60)          # 2s @30fps

	# 段 2（2–5s）：俯视 5 m/s 尾流。
	_scene_a.reset_fog()
	_scene_a.set_player_pose(start, heading)
	_scene_a.set_camera_mode(3)
	_scene_a.set_scripted_drive(DRIVE_SPEED / 7.0, 0.0)
	_cam_a.update(0.0, true)
	await _frames(90)               # 1.5s 预热：尾流成形（不录）
	await _film_frames(90, 60)      # 3s @30fps，接在 0000–0059 之后

	# 段 3（5–7.5s）：3/4 中景，继续同一条直线行驶。
	_scene_a.set_camera_mode(1)
	_cam_a.update(0.0, true)
	await _film_frames(75, 150)     # 2.5s @30fps

	# 段 4（7.5–10s）：俯视近景 17.5m，7 m/s 尾流卷动（重置后从起点重新加速）。
	_scene_a.reset_fog()
	_scene_a.set_player_pose(start, heading)
	_scene_a.set_camera_mode(4)
	_scene_a.set_scripted_drive(NEAR_SPEED / 7.0, 0.0)
	_cam_a.update(0.0, true)
	await _frames(90)               # 1.5s 预热
	await _film_frames(75, 225)     # 2.5s @30fps

	print("REWORK_M_CAPTURE_OK still=01_topdown_still 34=05_34_still wake=02/06 ref=02b film=300 static=150")
	quit(0)


func _make_viewport() -> SubViewport:
	var vp := SubViewport.new()
	vp.size = _size
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_2d = Viewport.MSAA_DISABLED
	root.add_child(vp)
	return vp


func _setup_scene(scene) -> void:
	scene.set_quality(2)
	scene.set_auto_demo(false)
	scene.set_ui_visible(false)
	scene.set_fixed_step(FIXED_DT)
	scene.set_view_mode(0)
	# 调参/证据隔离：局部对比增强分项增益（缺省 1，不影响正式出片）。
	if OS.get_environment("REWORK_M_SCENE_BOOST") != "":
		scene.composite_material.set_shader_parameter("u_scene_boost",
				float(OS.get_environment("REWORK_M_SCENE_BOOST")))
	if OS.get_environment("REWORK_M_DETAIL_BOOST") != "":
		scene.composite_material.set_shader_parameter("u_detail_boost",
				float(OS.get_environment("REWORK_M_DETAIL_BOOST")))


# 行驶距离解析：目标速度 v、加速度 a，先匀加速再匀速（player_vehicle 无阻力）。
func _drive_distance(t: float, v: float, a: float) -> float:
	var ramp := v / a
	if t <= ramp:
		return 0.5 * a * t * t
	return 0.5 * a * ramp * ramp + v * (t - ramp)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


# 10s 静止序列：dwell 帧推进后存一帧 640×360（供 Python 带通/主波长/相关时间分析）。
func _static_sequence(process_frames: int, sample_every: int) -> void:
	var idx := 0
	for i in process_frames:
		await process_frame
		if i % sample_every != sample_every - 1:
			continue
		await RenderingServer.frame_post_draw
		var img: Image = _vp_a.get_texture().get_image()
		img.resize(640, 360, Image.INTERPOLATE_BILINEAR)
		img.save_png("%s/s_%03d.png" % [STATIC_DIR, idx])
		if _iter:
			# 诊断用：同步存雾体 RT（RGB=散射、A=T），隔离“雾场 vs 合成增强”的演化尺度。
			var fimg: Image = _scene_a.fog_viewport.get_texture().get_image()
			fimg.convert(Image.FORMAT_RGBA8)
			fimg.save_png("%s/f_%03d.png" % [ITER_FOG_DIR, idx])
		idx += 1
	print("REWORK_M_STATIC_SEQ frames=%d" % idx)


# 30fps 主片：每输出帧推进 2 个 60Hz 仿真帧；start_index 用于接在上一段之后。
func _film_frames(count: int, start_index := 0) -> void:
	for i in count:
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var img: Image = _vp_a.get_texture().get_image()
		img.save_png("%s/frame_%04d.png" % [FILM_DIR, start_index + i])


func _shot(vp: SubViewport, shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	var path := "%s/%s.png" % [_out_dir, shot_name]
	var err := img.save_png(path)
	if err != OK:
		printerr("save failed ", path, " err=", err)
	print("SHOT %s %dx%d" % [shot_name, img.get_width(), img.get_height()])


# 尾流/参考必须在同一渲染帧读取，避免 A/B 之间多走一帧环境演化。
func _shot_pair() -> void:
	await RenderingServer.frame_post_draw
	var img_a: Image = _vp_a.get_texture().get_image()
	var img_b: Image = _vp_b.get_texture().get_image()
	var err_a := img_a.save_png("%s/02_topdown_wake.png" % _out_dir)
	var err_b := img_b.save_png("%s/02b_topdown_wake_ref.png" % _out_dir)
	if err_a != OK or err_b != OK:
		printerr("save pair failed err=", err_a, "/", err_b)
	print("SHOT 02_topdown_wake+ref %dx%d" % [img_a.get_width(), img_a.get_height()])


# 雾体 RT 读回：RGB=散射（截断），A=T（0–1）。Python 只读 alpha。
func _fog_alpha(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = _scene_a.fog_viewport.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var path := "%s/%s.png" % [_out_dir, shot_name]
	var err := img.save_png(path)
	if err != OK:
		printerr("save failed ", path, " err=", err)
	print("TMAP %s %dx%d" % [shot_name, img.get_width(), img.get_height()])


# 仿真纹理读回（256²）：B=近地密度、A=尾流年龄；用于核对尾流 ROI 的密度/亏损是否真正到达。
func _sim_map(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = _scene_a.fog_sim.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var path := "%s/%s.png" % [_out_dir, shot_name]
	var err := img.save_png(path)
	if err != OK:
		printerr("save failed ", path, " err=", err)
	print("SIMMAP %s %dx%d" % [shot_name, img.get_width(), img.get_height()])

func _write_meta() -> void:
	var f := FileAccess.open("%s/rework_m_meta.json" % _out_dir, FileAccess.WRITE)
	if f == null:
		printerr("cannot write meta json")
		return
	f.store_string(JSON.stringify(_meta, "  "))
	f.close()


func _make_clean_dir(path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path)
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for f in dir.get_files():
		if f.ends_with(".png"):
			dir.remove(f)
