extends Node3D

# 滚珠冲刺主控：赛道/世界/弹珠/AI/检查点/排名/变数/相机/UI 接线。
# 逻辑与视图分离：RigidBody3D 负责物理，MarbleRacer 负责进度与检查点，
# 本脚本只做状态机、事件、排名、相机和验收接口。

enum Phase { MENU, COUNTDOWN, RACING, FINISHED }

const RACER_DEFS: Array[Dictionary] = [
	{"name": "你", "player": true, "color": Color("ffc857"), "accent": Color("8c4a2f"), "skill": 1.00},
	{"name": "琥珀", "player": false, "color": Color("f4735f"), "accent": Color("712c2a"), "skill": 1.02},
	{"name": "青瓷", "player": false, "color": Color("46d6c0"), "accent": Color("1c5e57"), "skill": 0.99},
	{"name": "夜蓝", "player": false, "color": Color("8c6cf0"), "accent": Color("352a63"), "skill": 0.96},
]
const WIND_FORCE := 7.4
const COUNTDOWN_SECONDS := 3.0

var phase: int = Phase.MENU
var race_time := 0.0
var countdown := 0.0
var finish_hold := 0.0
var results_finalized := false
var race_seed := 20261130
var fixed_seed := false
var autopilot_player := false
var camera_mode := 0

var track: RaceTrack
var world: RaceWorld
var camera: Camera3D
var player: MarbleRacer
var racers: Array[MarbleRacer] = []
var boulders: Array[TrackBoulder] = []
var ui: Node = null
var fx: Node = null

var wind_strength := 0.0
var wind_timer := 0.0
var wind_cooldown := 13.0
var burst_cooldown := 9.0

var _rng := RandomNumberGenerator.new()
var _menu_time := 0.0
var _rank_timer := 0.0
var _ui_timer := 0.0
var _camera_shake := 0.0
var _camera_snap := true
var _camera_mode_saved := 0
var _finish_orbit := 0.0
var _results: Array[MarbleRacer] = []
var _toast_text := ""
var _toast_timer := 0.0
var _banner_text := ""
var _banner_timer := 0.0
var _wind_dir := 1.0
var _marker: Node3D

func _ready() -> void:
	_ensure_inputs()
	_parse_cmdline()
	_rng.seed = race_seed
	track = RaceTrack.new()
	track.name = "Track"
	add_child(track)
	world = RaceWorld.new()
	world.name = "World"
	add_child(world)
	world.build(track)
	_build_camera()
	_build_boulders()
	_build_racers()
	_build_marker()
	_build_ui_fx()
	phase = Phase.MENU
	_update_camera(1.0 / 60.0, true)
	if ui != null and ui.has_method("show_menu"):
		ui.call("show_menu")

# ---------------------------------------------------------------- build

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "RaceCamera"
	camera.fov = 66.0
	camera.near = 0.12
	camera.far = 900.0
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	camera.current = true

func _build_boulders() -> void:
	for def in track.boulders:
		var b := TrackBoulder.new()
		b.setup(track, def)
		add_child(b)
		boulders.append(b)

func _build_racers() -> void:
	for i in RACER_DEFS.size():
		var def: Dictionary = RACER_DEFS[i]
		var racer := MarbleRacer.new()
		racer.setup(i, String(def["name"]), bool(def["player"]), track, self,
			def["color"] as Color, def["accent"] as Color, RaceTrack.GRID_S[i], RaceTrack.GRID_U[i])
		add_child(racer)
		racer.checkpoint_passed.connect(_on_checkpoint)
		racer.finished_race.connect(_on_racer_finished)
		racer.oob_reset.connect(_on_oob_reset)
		racer.hit_spark.connect(_on_hit_spark)
		racer.landed_hard.connect(_on_landed)
		racer.boost_started.connect(_on_boost_started)
		if bool(def["player"]):
			racer.set_autopilot(false)
			player = racer
		else:
			var ai := MarbleAI.new()
			ai.configure(i, float(def["skill"]), RaceTrack.GRID_U[i], race_seed + i * 7919)
			racer.ai_driver = ai
			racer.autopilot = true
		racers.append(racer)

func _build_marker() -> void:
	_marker = Node3D.new()
	_marker.name = "PlayerMarker"
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = 0.34
	mesh.height = 0.5
	mesh.radial_segments = 5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("ffd77a")
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = Color("ffc857")
	mat.emission_energy_multiplier = 1.2
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mat
	inst.rotation_degrees = Vector3(180, 0, 0)
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.add_child(inst)
	_marker.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_marker)

func _build_ui_fx() -> void:
	var ui_script = load("res://scripts/race_ui.gd")
	var fx_script = load("res://scripts/race_fx.gd")
	if ui_script != null:
		ui = ui_script.new()
		ui.name = "RaceUI"
		add_child(ui)
		if ui.has_method("setup"):
			ui.call("setup", self)
		if ui.has_signal("start_pressed"):
			ui.connect("start_pressed", start_race)
		if ui.has_signal("restart_pressed"):
			ui.connect("restart_pressed", restart_race)
		if ui.has_signal("camera_pressed"):
			ui.connect("camera_pressed", toggle_camera)
		if ui.has_signal("menu_pressed"):
			ui.connect("menu_pressed", return_to_menu)
	if fx_script != null:
		fx = fx_script.new()
		fx.name = "RaceFX"
		add_child(fx)
		if fx.has_method("setup"):
			fx.call("setup", self)

# ---------------------------------------------------------------- input

func _ensure_inputs() -> void:
	_add_action("steer_left", [KEY_A, KEY_LEFT])
	_add_action("steer_right", [KEY_D, KEY_RIGHT])
	_add_action("accelerate", [KEY_W, KEY_UP])
	_add_action("brake", [KEY_S, KEY_DOWN])
	_add_action("jump", [KEY_SPACE])
	_add_action("reset_race", [KEY_R])
	_add_action("toggle_camera", [KEY_C])

func _add_action(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for key in keys:
		var ev := InputEventKey.new()
		ev.keycode = int(key)
		InputMap.action_add_event(action, ev)

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := (event as InputEventKey).keycode
	if key == KEY_ENTER or key == KEY_KP_ENTER:
		if phase == Phase.MENU:
			start_race()
		elif phase == Phase.FINISHED:
			restart_race()
		get_viewport().set_input_as_handled()
	elif key == KEY_SPACE and phase == Phase.MENU:
		start_race()
		get_viewport().set_input_as_handled()
	elif key == KEY_R:
		if phase == Phase.FINISHED:
			restart_race()
		elif phase == Phase.RACING and player != null:
			player.reset_to_checkpoint(true)
			_show_toast("回到检查点", 1.4)
		get_viewport().set_input_as_handled()
	elif key == KEY_C:
		if phase != Phase.MENU:
			toggle_camera()
		get_viewport().set_input_as_handled()

func toggle_camera() -> void:
	camera_mode = 1 - camera_mode
	_camera_snap = true
	_show_banner("高空跟随" if camera_mode == 1 else "追尾视角", 1.2)

# ---------------------------------------------------------------- state

func start_race() -> void:
	if track == null:
		return
	if not fixed_seed:
		race_seed = int(Time.get_ticks_usec() & 0x7fffffff)
	_rng.seed = race_seed
	race_time = 0.0
	countdown = COUNTDOWN_SECONDS
	finish_hold = 0.0
	results_finalized = false
	wind_strength = 0.0
	wind_timer = 0.0
	wind_cooldown = _rng.randf_range(12.0, 16.0)
	burst_cooldown = _rng.randf_range(8.0, 12.0)
	_camera_shake = 0.0
	finish_orbit_reset()
	_results.clear()
	for i in racers.size():
		var racer := racers[i]
		racer.global_transform = track.spawn_transform(RaceTrack.GRID_S[i], RaceTrack.GRID_U[i])
		racer.reset_physics_interpolation()
		racer.linear_velocity = Vector3.ZERO
		racer.angular_velocity = Vector3.ZERO
		racer.freeze_for_start()
		racer.reset_progress_state()
		racer.set_race_controls(false)
		racer.set_autopilot((racer == player and autopilot_player) or racer != player)
		if racer != player:
			var def: Dictionary = RACER_DEFS[i]
			racer.ai_driver.skill = float(def["skill"])
			racer.ai_driver.base_lane = RaceTrack.GRID_U[i]
	for b in boulders:
		b.reset_time()
	phase = Phase.COUNTDOWN
	_camera_snap = true
	_update_ranks()
	if ui != null and ui.has_method("on_race_started"):
		ui.call("on_race_started")
	_update_ui_now()

func _go() -> void:
	phase = Phase.RACING
	countdown = 0.0
	race_time = 0.0
	for racer in racers:
		racer.set_race_controls(true)
		racer.launch()
	_show_banner("冲！", 0.9)
	if ui != null and ui.has_method("on_countdown_finished"):
		ui.call("on_countdown_finished")

func skip_countdown() -> void:
	if phase == Phase.COUNTDOWN:
		_go()

func restart_race() -> void:
	start_race()

func return_to_menu() -> void:
	phase = Phase.MENU
	for i in racers.size():
		var racer := racers[i]
		racer.global_transform = track.spawn_transform(RaceTrack.GRID_S[i], RaceTrack.GRID_U[i])
		racer.reset_physics_interpolation()
		racer.freeze_for_start()
		racer.set_race_controls(false)
	race_time = 0.0
	_results.clear()
	if ui != null and ui.has_method("show_menu"):
		ui.call("show_menu")

func finish_orbit_reset() -> void:
	_finish_orbit = 0.0

# ---------------------------------------------------------------- physics / events

func _physics_process(delta: float) -> void:
	if phase == Phase.COUNTDOWN:
		countdown -= delta
		if ui != null and ui.has_method("on_countdown"):
			ui.call("on_countdown", maxf(countdown, 0.0))
		if countdown <= 0.0:
			_go()
		return
	if phase == Phase.RACING:
		race_time += delta
		_tick_events(delta)
		_rank_timer += delta
		if _rank_timer >= 0.12:
			_rank_timer = 0.0
			_update_ranks()
	elif phase == Phase.FINISHED:
		race_time += delta
		finish_hold += delta
		_rank_timer += delta
		if _rank_timer >= 0.25:
			_rank_timer = 0.0
			_update_ranks()
		if not results_finalized:
			var all_done := true
			for racer in racers:
				if not racer.finished:
					all_done = false
					break
			if all_done or finish_hold > 10.0:
				results_finalized = true
				if ui != null and ui.has_method("set_results_finalized"):
					ui.call("set_results_finalized", true)

func _tick_events(delta: float) -> void:
	if wind_timer > 0.0:
		wind_timer -= delta
		for racer in racers:
			racer.set_wind(wind_strength)
		if wind_timer <= 0.0:
			wind_strength = 0.0
			for racer in racers:
				racer.set_wind(0.0)
	else:
		wind_cooldown -= delta
		if wind_cooldown <= 0.0:
			_wind_dir = -1.0 if _rng.randf() < 0.5 else 1.0
			wind_strength = WIND_FORCE * _wind_dir
			wind_timer = 3.2
			wind_cooldown = _rng.randf_range(16.0, 22.0)
			_show_banner("侧风来袭 " + ("→" if _wind_dir > 0.0 else "←"), 2.6)
			if ui != null and ui.has_method("on_wind"):
				ui.call("on_wind", _wind_dir)
	burst_cooldown -= delta
	if burst_cooldown <= 0.0:
		burst_cooldown = _rng.randf_range(9.0, 15.0)
		var candidates: Array[MarbleRacer] = []
		for racer in racers:
			if racer != player and not racer.finished:
				candidates.append(racer)
		if candidates.size() > 0:
			var pick := candidates[_rng.randi_range(0, candidates.size() - 1)]
			pick.start_burst(1.6)
			_show_banner(pick.racer_name + " 加速了！", 1.8)
			if ui != null and ui.has_method("on_burst"):
				ui.call("on_burst", pick.racer_name)

func _update_ranks() -> void:
	var arr: Array[MarbleRacer] = racers.duplicate()
	arr.sort_custom(_sort_racers)
	for i in arr.size():
		arr[i].rank = i + 1
	_results = arr

func _sort_racers(a: MarbleRacer, b: MarbleRacer) -> bool:
	if a.finished and b.finished:
		return a.finish_time < b.finish_time
	if a.finished:
		return true
	if b.finished:
		return false
	return a.progress_s > b.progress_s

func _on_checkpoint(racer: MarbleRacer, index: int, split_time: float) -> void:
	if racer == player:
		_show_toast("检查点 %d · %s" % [index + 1, format_time(split_time)], 2.0)
	if ui != null and ui.has_method("on_checkpoint"):
		ui.call("on_checkpoint", index, split_time)

func _on_racer_finished(racer: MarbleRacer, finish_time: float) -> void:
	if racer == player:
		phase = Phase.FINISHED
		finish_hold = 0.0
		results_finalized = false
		player.set_race_controls(false)
		_camera_shake = maxf(_camera_shake, 0.25)
		if fx != null and fx.has_method("finish_burst"):
			fx.call("finish_burst", player.global_position)
		if ui != null and ui.has_method("show_results"):
			ui.call("show_results")
	_update_ranks()
	if ui != null and ui.has_method("on_racer_finished"):
		ui.call("on_racer_finished", racer)

func _on_oob_reset(racer: MarbleRacer) -> void:
	if racer == player:
		_show_toast("出界 · 回到检查点", 2.0)
		_camera_shake = maxf(_camera_shake, 0.3)
	if ui != null and ui.has_method("on_oob"):
		ui.call("on_oob", racer)

func _on_hit_spark(racer: MarbleRacer, pos: Vector3) -> void:
	if fx != null and fx.has_method("spark_burst"):
		fx.call("spark_burst", pos, racer.linear_velocity.length())
	if racer == player:
		_camera_shake = maxf(_camera_shake, 0.18)

func _on_landed(racer: MarbleRacer, speed: float) -> void:
	if fx != null and fx.has_method("dust_burst"):
		fx.call("dust_burst", racer.global_position, speed)
	if racer == player and speed > 3.0:
		_camera_shake = maxf(_camera_shake, 0.10)

func _on_boost_started(racer: MarbleRacer) -> void:
	if fx != null and fx.has_method("boost_burst"):
		fx.call("boost_burst", racer.global_position)
	if racer == player:
		_camera_shake = maxf(_camera_shake, 0.08)

# ---------------------------------------------------------------- process / camera

func _process(delta: float) -> void:
	_menu_time += delta
	_toast_timer = maxf(_toast_timer - delta, 0.0)
	_banner_timer = maxf(_banner_timer - delta, 0.0)
	_camera_shake = maxf(_camera_shake - delta * 1.8, 0.0)
	_update_marker(delta)
	_update_camera(delta, false)
	_ui_timer += delta
	if _ui_timer >= 0.10:
		_ui_timer = 0.0
		_update_ui_now()
	if fx != null and fx.has_method("sync_racers"):
		fx.call("sync_racers", racers, track, delta)

func _update_marker(delta: float) -> void:
	if _marker == null or player == null:
		return
	var frame := track.frame_at(player.progress_s)
	var up: Vector3 = frame["up"]
	var bob := sin(_menu_time * 2.1) * 0.10
	_marker.global_position = player.global_position + up * (1.05 + bob)
	_marker.rotate_y(delta * 2.2)
	_marker.visible = phase != Phase.MENU or true

func _update_camera(delta: float, instant: bool) -> void:
	if track == null or camera == null:
		return
	var target := Vector3.ZERO
	var desired := Vector3.ZERO
	var up := Vector3.UP
	var fov := 66.0
	var speed := 0.0
	if phase == Phase.MENU:
		var frame := track.frame_at(track.start_s)
		var pos: Vector3 = frame["pos"]
		var right: Vector3 = frame["right"]
		var tangent: Vector3 = frame["tangent"]
		up = frame["up"]
		var angle := _menu_time * 0.16
		desired = pos + right * sin(angle) * 17.0 - tangent * cos(angle) * 18.0 + up * 8.0
		target = pos + tangent * 24.0 + up * 2.0
		fov = 64.0
	elif player != null:
		speed = player.linear_velocity.length()
		var frame := track.frame_at(player.progress_s)
		var tangent: Vector3 = frame["tangent"]
		var right: Vector3 = frame["right"]
		up = frame["up"]
		var p := player.global_position
		if phase == Phase.FINISHED:
			_finish_orbit += delta * 0.35
			desired = p + right * cos(_finish_orbit) * 9.0 + tangent * sin(_finish_orbit) * 9.0 + up * 6.0
			target = p + up * 0.9
			fov = 63.0
		elif camera_mode == 1:
			var cam_s := player.progress_s - (13.0 + speed * 0.06)
			desired = track.point_at(cam_s, clampf(float(player.get_query().get("u", 0.0)) * 0.3, -1.6, 1.6), 12.5)
			target = p + tangent * 8.0 + up * 1.0
			fov = 62.0
		else:
			var cam_s := player.progress_s - (8.4 + speed * 0.055)
			var cam_u := clampf(float(player.get_query().get("u", 0.0)) * 0.55, -2.4, 2.4)
			desired = track.point_at(cam_s, cam_u, 5.0 + speed * 0.018)
			target = p + tangent * (3.0 + speed * 0.045) + up * 1.0
			fov = clampf(66.0 + speed * 0.16, 66.0, 78.0)
	if _camera_shake > 0.001:
		var shake := Vector3(sin(_menu_time * 63.0), cos(_menu_time * 51.0), sin(_menu_time * 44.0)) * _camera_shake
		desired += shake
	var snap_now := instant or _camera_snap
	if snap_now:
		camera.global_position = desired
		_camera_snap = false
	else:
		var k := 1.0 - exp(-7.5 * delta)
		camera.global_position = camera.global_position.lerp(desired, k)
	camera.fov = fov if snap_now else lerpf(camera.fov, fov, 1.0 - exp(-4.0 * delta))
	if camera.global_position.distance_squared_to(target) > 0.0001:
		camera.look_at(target, up)

func snap_camera() -> void:
	_camera_snap = true
	_update_camera(1.0 / 60.0, true)

# ---------------------------------------------------------------- UI plumbing

func _show_toast(text: String, duration: float) -> void:
	_toast_text = text
	_toast_timer = duration
	if ui != null and ui.has_method("toast"):
		ui.call("toast", text, duration)

func _show_banner(text: String, duration: float) -> void:
	_banner_text = text
	_banner_timer = duration
	if ui != null and ui.has_method("banner"):
		ui.call("banner", text, duration)

func _update_ui_now() -> void:
	if ui == null or not ui.has_method("sync_state"):
		return
	var sorted: Array[MarbleRacer] = _results if not _results.is_empty() else racers
	var rows: Array[Dictionary] = []
	for racer in sorted:
		rows.append({
			"rank": racer.rank,
			"name": racer.racer_name,
			"color": racer.base_color,
			"finished": racer.finished,
			"time": racer.finish_time,
			"progress": racer.progress_s,
			"fraction": racer.progress_fraction(),
			"map": Vector2(-racer.global_position.z, racer.global_position.x),
			"player": racer == player,
			"oob": racer.oob_count,
		})
	var data := {
		"phase": phase,
		"race_time": race_time,
		"countdown": countdown,
		"player_rank": player.rank if player != null else 4,
		"player_s": player.progress_s if player != null else 0.0,
		"player_fraction": player.progress_fraction() if player != null else 0.0,
		"player_speed": player.speed_kmh() if player != null else 0.0,
		"player_boost": player.is_boosting() if player != null else false,
		"player_checkpoint": player.checkpoint_index if player != null else 0,
		"player_splits": player.splits.duplicate() if player != null else [],
		"player_finished": player.finished if player != null else false,
		"player_finish_time": player.finish_time if player != null else 0.0,
		"checkpoints": track.checkpoints.duplicate() if track != null else [],
		"finish_s": track.finish_s if track != null else 0.0,
		"track": track,
		"rows": rows,
		"finalized": results_finalized,
		"wind": wind_strength,
		"wind_timer": wind_timer,
		"toast": _toast_text if _toast_timer > 0.0 else "",
		"banner": _banner_text if _banner_timer > 0.0 else "",
		"camera_mode": camera_mode,
	}
	ui.call("sync_state", data)

func format_time(seconds: float) -> String:
	var t := maxf(seconds, 0.0)
	var minutes := int(t / 60.0)
	var secs := int(t) % 60
	var tenths := int((t - floor(t)) * 10.0)
	return "%d:%02d.%d" % [minutes, secs, tenths]

# ---------------------------------------------------------------- tool hooks

func set_seed(value: int) -> void:
	race_seed = value
	fixed_seed = true
	_rng.seed = value

func set_player_autopilot(enabled: bool) -> void:
	autopilot_player = enabled
	if player != null:
		player.set_autopilot(enabled)

func set_control_override(values: Dictionary) -> void:
	if player == null:
		return
	player.input_override = values
	player.input_override_enabled = true

func clear_control_override() -> void:
	if player != null:
		player.input_override_enabled = false

func debug_place_racer(index: int, s: float, u: float) -> void:
	if index < 0 or index >= racers.size():
		return
	var racer := racers[index]
	racer.global_transform = track.spawn_transform(s, u)
	racer.reset_physics_interpolation()
	racer.linear_velocity = Vector3.ZERO
	racer.angular_velocity = Vector3.ZERO
	racer.refresh_query()

func debug_place_player(s: float, u: float) -> void:
	debug_place_racer(0, s, u)

func debug_teleport_near_finish() -> void:
	if player == null:
		return
	var s := maxf(track.finish_s - 4.0, 0.0)
	debug_place_player(s, 0.0)
	var frame := track.frame_at(s)
	player.linear_velocity = (frame["tangent"] as Vector3) * 16.0

func debug_freeze_racers(flag: bool) -> void:
	for racer in racers:
		racer.freeze = flag
		racer.set_race_controls(not flag and phase == Phase.RACING)

func debug_trigger_boost(index: int = 0) -> void:
	if index >= 0 and index < racers.size():
		racers[index].apply_boost(6.2, 1.35)

func debug_trigger_wind(direction: float = 1.0) -> void:
	_wind_dir = signf(direction) if absf(direction) > 0.01 else 1.0
	wind_strength = WIND_FORCE * _wind_dir
	wind_timer = 3.2
	for racer in racers:
		racer.set_wind(wind_strength)
	_show_banner("侧风来袭 " + ("→" if _wind_dir > 0.0 else "←"), 2.6)

func debug_trigger_burst(index: int = 1) -> void:
	if index >= 0 and index < racers.size():
		racers[index].start_burst(1.6)
		_show_banner(racers[index].racer_name + " 加速了！", 1.8)

func debug_set_race_time(value: float) -> void:
	race_time = maxf(value, 0.0)

func clear_transient_ui() -> void:
	_toast_timer = 0.0
	_toast_text = ""
	_banner_timer = 0.0
	_banner_text = ""
	_update_ui_now()

func debug_preset_progress(index: int, cp_count: int, split_time: float) -> void:
	if index < 0 or index >= racers.size() or cp_count <= 0:
		return
	var racer := racers[index]
	racer.checkpoint_index = clampi(cp_count, 0, track.checkpoints.size())
	racer.splits.clear()
	for i in racer.checkpoint_index:
		racer.splits.append(split_time)
	racer._last_s = racer.progress_s
	racer._respawn_s = float(track.checkpoints[maxi(racer.checkpoint_index - 1, 0)])

func get_race_time() -> float:
	return race_time

func get_racers() -> Array:
	return racers

func get_boulder_states() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b in boulders:
		out.append(b.get_state())
	return out

func get_state() -> Dictionary:
	var racer_states: Array[Dictionary] = []
	for racer in racers:
		racer_states.append({
			"name": racer.racer_name,
			"player": racer == player,
			"rank": racer.rank,
			"s": racer.progress_s,
			"u": float(racer.get_query().get("u", 0.0)),
			"speed": racer.linear_velocity.length(),
			"finished": racer.finished,
			"finish_time": racer.finish_time,
			"checkpoint": racer.checkpoint_index,
			"splits": racer.splits.duplicate(),
			"oob": racer.oob_count,
			"boosting": racer.boost_timer > 0.0,
		})
	return {
		"phase": phase,
		"race_time": race_time,
		"countdown": countdown,
		"wind": wind_strength,
		"results_finalized": results_finalized,
		"racers": racer_states,
		"checkpoints": track.checkpoints.duplicate(),
		"finish_s": track.finish_s,
		"total_length": track.total_length,
		"seed": race_seed,
		"oob_total": _oob_total(),
	}

func _oob_total() -> int:
	var total := 0
	for racer in racers:
		total += racer.oob_count
	return total

func get_draw_calls() -> int:
	return int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

func get_triangles() -> int:
	return int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

func _parse_cmdline() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			set_seed(int(arg.trim_prefix("--seed=")))
		elif arg == "--autoplay":
			autopilot_player = true
			start_race()
			skip_countdown()
