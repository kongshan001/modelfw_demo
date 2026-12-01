class_name HsGame
extends Node3D

# 《灰潮 · 断锋》主控：三波潮骸割草 → 精英 → 潮骸君王三阶段。
# 默认 2.5D 斜俯视（正交近似，V 可切回第三人称）；锁定 Q/Tab；
# 轻重击四段/格挡/弹反/翻滚/完美闪避/处决与精力管理。
# 原创名称/关卡/UI/程序化资产；角色为 KayKit CC0（CREDITS.md）。

enum RunState { WAVE, BOSS, DEAD, VICTORY }
enum CameraMode { TOPDOWN, THIRD_PERSON }

# 每波 = 一段持续压力 + 清场：initial 只决定开场密度，target 是持续补位上限，
# duration 是刷怪时长；清空后进入下一波。5 分钟局总击杀目标 ≥1200。
const WAVE_SETUP := [
	{"initial": 40, "target": 52, "duration": 90.0, "cluster_min": 8, "cluster_max": 12, "elites": [], "radius_min": 4.5, "radius_max": 8.5},
	{"initial": 44, "target": 62, "duration": 100.0, "cluster_min": 9, "cluster_max": 12, "elites": ["shield"], "radius_min": 4.5, "radius_max": 8.5},
	{"initial": 48, "target": 72, "duration": 110.0, "cluster_min": 10, "cluster_max": 12, "elites": ["shield", "heavy"], "radius_min": 4.5, "radius_max": 8.5},
]
const SPAWN_INTERVAL := 0.9
const SPAWN_EDGE_MIN := 6.5
const SPAWN_EDGE_MAX := 9.5
const WAVE_CLEAR_DELAY := 2.6
const DEATH_RESPAWN_TIME := 3.0
const BOSS_VICTORY_DELAY := 2.2
const CAMERA_SENSITIVITY := 0.0028
const TOP_CAMERA_DISTANCE := 15.0
const TOP_CAMERA_PITCH := -0.96
const TOP_CAMERA_SIZE := 16.5
const TOP_CAMERA_SIZE_BOSS := 21.0
const TOP_PIVOT_HEIGHT := 0.9
const THIRD_CAMERA_DISTANCE := 6.3
const THIRD_CAMERA_PITCH := -0.44
const THIRD_CAMERA_FOV := 66.0
const THIRD_PIVOT_HEIGHT := 1.62
const FINISHER_DURATION := 2.6
const TOP_LOOKAHEAD := 0.3
const BOSS_LOOKAHEAD := 3.5
const SLOW_MOTION_SCALE := 0.35
const SLOW_MOTION_PERFECT := 0.5
const AUTOPLAY_LIMIT := 480.0
const KPI_SECONDS := 300.0

var player: HsPlayer
var horde: HsHorde
var level: HsLevel
var fx: HsFx
var hud: HsHud
var camera: Camera3D
var cam_pivot: Node3D
var cam_yaw_node: Node3D
var spring: SpringArm3D

var run_state: RunState = RunState.WAVE
var camera_mode: CameraMode = CameraMode.TOPDOWN
var paused := false
var capture_mode := false
var autoplay := false
var hold_mode := false
var hitstop_enabled := true
var spawner_enabled := true
var wave_index := 0
var checkpoint_wave := 0
var wave_clear_left := 0.0
var wave_time_left := 0.0
var death_timer := 0.0
var victory_timer := -1.0
var run_time := 0.0
var total_kills := 0
var deaths := 0
var combo_count := 0
var combo_timer := 0.0
var attack_token: HsEnemy = null
var enemies: Array[HsEnemy] = []
var boss: HsEnemy = null
var boss_phase_seen := 1
var autoplay_peak_alive := 0
var autoplay_peak_visible := 0
var autoplay_swing_hits: Array[int] = []
var break_count := 0
var autoplay_perfect_dodges := 0

var _mob_lock: Node3D
var _rng := RandomNumberGenerator.new()
var _cam_yaw := 0.0
var _cam_pitch := TOP_CAMERA_PITCH
var _shake := 0.0
var _shake_time := 0.0
var _hitstop_until_ms := 0
var _slowmo_until_ms := 0
var _base_time_scale := 1.0
var _spawn_accumulator := 0.0
var _wave_end_announced := false
var _kpi_sample_t := 0.0
var _kpi_300_logged := false
var _finisher_left := 0.0
var _finisher_active := false
var _finisher_saved_mode: CameraMode = CameraMode.TOPDOWN
var _bot_mob_block_left := 0.0
var _bot_mob_block_cd := 0.0
var _film_camera := false
var _film_pos := Vector3.ZERO
var _film_look := Vector3.ZERO
var _last_threat := {}
var _bot_attack_cd := 0.0
var _bot_heavy_tick := 0
var _bot_block_left := 0.0
var _bot_heal_cd := 0.0
var _bot_execute_cd := 0.0
var _bot_roll_cd := 0.0
var _autoplay_finished := false
var _autoplay_log_t := 0.0
var _bot_heal_tick := 0.0
var _bot_recover_left := 0.0
var _bot_no_attack_t := 0.0
var _bot_dbg_front := false
var boss_checkpoint_ratio := 1.0
var autoplay_swings := 0
var autoplay_hits := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 20261130
	autoplay = OS.get_cmdline_user_args().has("--autoplay")
	if autoplay and OS.get_cmdline_user_args().has("--autoplay-fast"):
		_base_time_scale = 2.5
		Engine.time_scale = 2.5
	_setup_input()
	_build_world()
	_build_camera()
	_build_hud()
	player.died.connect(_on_player_died)
	horde.mob_killed.connect(_on_mob_killed)
	if not autoplay and not capture_mode and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.show_banner("灰潮庭", Color(0.88, 0.84, 0.74), 2.8, "三波潮骸 · 一位君王 · 断锋者不留退路")
	hud.push_toast("左键轻击三连 · 右键举盾/弹反 · 空格翻滚", Color(0.84, 0.86, 0.8), 3.0)
	_begin_wave(0, false)


func _exit_tree() -> void:
	if get_tree() != null:
		get_tree().paused = false
	Engine.time_scale = 1.0


# ------------------------------------------------------------------ 输入

func _setup_input() -> void:
	_key("move_forward", KEY_W)
	_key("move_backward", KEY_S)
	_key("move_left", KEY_A)
	_key("move_right", KEY_D)
	_key("attack", KEY_J)
	_key("heavy", KEY_F)
	_key("dodge", KEY_SPACE)
	_key("sprint", KEY_SHIFT)
	_key("lock_on", KEY_Q)
	_key("lock_on", KEY_TAB)
	_key("execute", KEY_E)
	_key("heal", KEY_H)
	_key("heal", KEY_1)
	_key("restart", KEY_R)
	_key("pause", KEY_ESCAPE)
	_key("pause", KEY_P)
	_key("camera_mode", KEY_V)
	_mouse("attack", MOUSE_BUTTON_LEFT)
	_mouse("block", MOUSE_BUTTON_RIGHT)
	_mouse("lock_on", MOUSE_BUTTON_MIDDLE)
	for action in ["move_forward", "move_backward", "move_left", "move_right"]:
		InputMap.action_set_deadzone(action, 0.2)


func _ensure_action(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)


func _key(action: String, keycode: Key) -> void:
	_ensure_action(action)
	for existing in InputMap.action_get_events(action):
		if existing is InputEventKey and (existing as InputEventKey).physical_keycode == keycode:
			return
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	InputMap.action_add_event(action, event)


func _mouse(action: String, button: MouseButton) -> void:
	_ensure_action(action)
	for existing in InputMap.action_get_events(action):
		if existing is InputEventMouseButton and (existing as InputEventMouseButton).button_index == button:
			return
	var event := InputEventMouseButton.new()
	event.button_index = button
	InputMap.action_add_event(action, event)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if run_state != RunState.VICTORY:
			toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if paused:
		if event.is_action_pressed("restart") and run_state != RunState.VICTORY:
			toggle_pause()
			respawn_at_checkpoint(false)
			get_viewport().set_input_as_handled()
		return
	if autoplay:
		return
	if event.is_action_pressed("restart"):
		if run_state == RunState.VICTORY:
			restart_run()
		elif run_state == RunState.DEAD:
			respawn_at_checkpoint(true)
		else:
			respawn_at_checkpoint(false)
			hud.push_toast("回到第 %d 波检查点" % (checkpoint_wave + 1), Color(0.7, 0.8, 0.8), 1.2)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not capture_mode:
		_cam_yaw -= (event as InputEventMouseMotion).relative.x * CAMERA_SENSITIVITY
		if camera_mode == CameraMode.THIRD_PERSON:
			_cam_pitch = clampf(_cam_pitch - (event as InputEventMouseMotion).relative.y * 0.0022, -0.95, -0.06)
		get_viewport().set_input_as_handled()
		return
	if run_state != RunState.WAVE and run_state != RunState.BOSS:
		return
	if run_state == RunState.DEAD:
		return
	if event.is_action_pressed("camera_mode"):
		toggle_camera_mode()
	elif event.is_action_pressed("lock_on"):
		toggle_lock()
	elif event.is_action_pressed("attack"):
		player.request_attack()
	elif event.is_action_pressed("heavy"):
		player.request_heavy()
	elif event.is_action_pressed("block"):
		player.set_block(true)
	elif event.is_action_released("block"):
		player.set_block(false)
	elif event.is_action_pressed("dodge"):
		player.request_roll()
	elif event.is_action_pressed("execute"):
		player.request_execute()
	elif event.is_action_pressed("heal"):
		player.request_heal()
	else:
		return
	get_viewport().set_input_as_handled()


func toggle_pause() -> void:
	if run_state == RunState.VICTORY:
		return
	paused = not paused
	player.set_block(false)
	get_tree().paused = paused
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused or capture_mode else Input.MOUSE_MODE_CAPTURED


func set_capture_mode(value: bool) -> void:
	capture_mode = value
	if value and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		player.set_move_input(Vector2.ZERO)
		player.set_sprint(false)
	elif not value and not paused and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ------------------------------------------------------------------ 构建

func _build_world() -> void:
	level = HsLevel.new()
	level.name = "Level"
	level.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(level)

	fx = HsFx.new()
	fx.name = "Fx"
	fx.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(fx)

	player = HsPlayer.new()
	player.name = "Player"
	player.game = self
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.position = HsLevel.PLAYER_SPAWN
	player.rotation.y = 0.0
	add_child(player)

	horde = HsHorde.new()
	horde.game = self
	horde.player = player
	horde.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(horde)

	_mob_lock = Node3D.new()
	_mob_lock.name = "MobLockMarker"
	_mob_lock.top_level = true
	add_child(_mob_lock)


func _build_camera() -> void:
	cam_pivot = Node3D.new()
	cam_pivot.name = "CameraPivot"
	cam_pivot.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(cam_pivot)
	cam_pivot.global_position = player.global_position + Vector3.UP * TOP_PIVOT_HEIGHT
	cam_yaw_node = Node3D.new()
	cam_yaw_node.name = "CameraYaw"
	cam_pivot.add_child(cam_yaw_node)
	spring = SpringArm3D.new()
	spring.name = "SpringArm3D"
	spring.spring_length = TOP_CAMERA_DISTANCE
	spring.margin = 0.24
	spring.collision_mask = 0
	spring.rotation.x = _cam_pitch
	cam_yaw_node.add_child(spring)
	spring.add_excluded_object(player.get_rid())
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = TOP_CAMERA_SIZE
	camera.fov = THIRD_CAMERA_FOV
	camera.near = 0.08
	camera.far = 220.0
	camera.current = true
	spring.add_child(camera)
	if level != null:
		level.set_camera_fog(camera_mode_name())


func _build_hud() -> void:
	hud = HsHud.new()
	hud.name = "Hud"
	hud.game = self
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)


# ------------------------------------------------------------------ 波次 / Boss

func _begin_wave(index: int, revive: bool) -> void:
	level.set_boss_mood(false)
	wave_index = clampi(index, 0, 2)
	checkpoint_wave = wave_index
	run_state = RunState.WAVE
	if camera_mode == CameraMode.TOPDOWN and camera != null:
		camera.size = TOP_CAMERA_SIZE
	wave_clear_left = 0.0
	victory_timer = -1.0
	death_timer = 0.0
	_set_combat_active(true)
	_clear_enemies()
	horde.clear()
	horde.set_combat_active(true)
	if revive:
		player.revive_full(HsLevel.PLAYER_SPAWN, 0.0)
	player.lock_target = null
	var setup: Dictionary = WAVE_SETUP[wave_index]
	var initial := int(setup["initial"])
	var radius_min := float(setup["radius_min"])
	var radius_max := float(setup["radius_max"])
	# 开场簇贴着玩家前方 1.5m 生成，保证 2.5D 视野内立即有可读的 40+ 敌。
	var center := player.global_position - player.get_facing() * 1.5
	center.y = 0.05
	var flat_center := Vector2(center.x, center.z)
	var center_limit := HsHorde.ARENA_LIMIT - 2.0
	if flat_center.length() > center_limit:
		flat_center = flat_center.normalized() * center_limit
		center.x = flat_center.x
		center.z = flat_center.y
	horde.spawn_batch(initial, center, radius_min, radius_max, wave_index)
	var elite_names: Array = setup["elites"]
	for i in elite_names.size():
		var kind: String = String(elite_names[i])
		var angle := -0.5 if i == 0 else 0.6
		var pos := center + Vector3(sin(angle) * 5.5, 0.0, -cos(angle) * 5.5)
		var elite := _spawn_elite(kind, pos)
		if elite != null:
			elite.global_rotation.y = atan2(-(player.global_position.x - pos.x), -(player.global_position.z - pos.z))
	wave_time_left = float(setup["duration"])
	_spawn_accumulator = SPAWN_INTERVAL * 0.5
	_wave_end_announced = false
	if wave_index > 0:
		player.heal_after_wave(30.0)
	var elite_hint := ""
	if wave_index == 1:
		elite_hint = "盾骸卫出现 · 正面免疫，弹反或绕背"
	elif wave_index == 2:
		elite_hint = "重骸与盾骸卫同场 · 先读招，再清群"
	hud.show_banner("第 %d 波 · 潮骸" % (wave_index + 1), Color(0.9, 0.78, 0.56), 2.4, "同屏 %d · 持续补位%s" % [horde.alive_count(), (" · " + elite_hint) if elite_hint != "" else ""])
	hud.push_toast("第 %d 波开始 · 检查点已记录" % (wave_index + 1), Color(0.8, 0.86, 0.82), 1.6)
	if autoplay:
		print("AUTOPLAY wave_start index=%d initial=%d target=%d elites=%d duration=%.0f" % [wave_index + 1, horde.alive_count(), int(setup["target"]), enemies.size(), wave_time_left])


func _spawn_elite(kind: String, pos: Vector3) -> HsEnemy:
	var enemy := HsEnemy.new()
	if kind == "shield":
		enemy.setup(HsEnemy.Kind.SHIELD, self)
	elif kind == "heavy":
		enemy.setup(HsEnemy.Kind.HEAVY, self)
	else:
		return null
	enemy.name = "Elite_%s_%d" % [kind, enemies.size()]
	enemy.position = pos + Vector3.UP * 0.05
	enemy.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(enemy)
	enemies.append(enemy)
	return enemy


func _begin_boss(preserve_progress: bool = false) -> void:
	wave_index = 3
	run_state = RunState.BOSS
	# 参考的 Boss 战镜头更远：俯视正交从 16.5m 拉到 21m，完整容纳 ×3.41 Boss 与 7.6m AoE。
	if camera_mode == CameraMode.TOPDOWN and camera != null:
		camera.size = TOP_CAMERA_SIZE_BOSS
	wave_clear_left = 0.0
	victory_timer = -1.0
	_clear_enemies()
	horde.clear()
	horde.set_combat_active(false)
	player.heal_after_wave(45.0)
	player.spawn_at(player.global_position, player.rotation.y)
	player.lock_target = null
	level.set_boss_mood(true)
	boss = HsEnemy.new()
	boss.setup(HsEnemy.Kind.BOSS, self)
	boss.name = "TideSovereign"
	boss.position = HsLevel.BOSS_SPAWN
	boss.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(boss)
	enemies.append(boss)
	boss_phase_seen = 1
	if preserve_progress and boss_checkpoint_ratio < 0.99:
		boss.hp = boss.max_hp * boss_checkpoint_ratio
		boss.phase = 3 if boss_checkpoint_ratio <= 0.33 else 2
		boss_phase_seen = boss.phase
		boss.poise = 0.0
	hud.show_banner("潮骸君王 · 渊牙", Color(0.86, 0.62, 0.9), 3.2, "三阶段 · 前摇可读 · 不可弹反的震荡必须翻滚")
	hud.push_toast("Boss 战 · 弹反或翻滚，贪刀会被惩罚", Color(0.86, 0.7, 0.9), 2.4)
	if autoplay:
		print("AUTOPLAY boss_start hp=%.0f" % boss.max_hp)


func _clear_enemies() -> void:
	for enemy in enemies:
		if enemy != null and is_instance_valid(enemy):
			enemy.queue_free()
	enemies.clear()
	boss = null
	attack_token = null


func _set_combat_active(value: bool) -> void:
	if horde != null:
		horde.set_combat_active(value)
	for enemy in enemies:
		if enemy != null and is_instance_valid(enemy):
			enemy.set_physics_process(value)
			enemy.set_process(value)


func remaining_enemies() -> int:
	var total := horde.alive_count() if horde != null else 0
	for enemy in enemies:
		if enemy != null and is_instance_valid(enemy) and enemy.is_alive():
			total += 1
	return total


func is_boss_bar_visible() -> bool:
	return boss != null and is_instance_valid(boss) and boss.is_alive() and run_state == RunState.BOSS


func boss_phase_display() -> int:
	if boss != null and is_instance_valid(boss):
		return boss.phase
	return boss_phase_seen


# ------------------------------------------------------------------ 主循环

func _physics_process(delta: float) -> void:
	if paused:
		return
	_update_time_scale()
	if run_state == RunState.WAVE or run_state == RunState.BOSS:
		run_time += delta
	combo_timer = maxf(0.0, combo_timer - delta)
	if combo_timer <= 0.0:
		combo_count = 0
	_setup_player_input()
	if run_state == RunState.DEAD:
		death_timer = maxf(0.0, death_timer - delta)
		if death_timer <= 0.0:
			respawn_at_checkpoint(true)
	elif run_state == RunState.WAVE and not hold_mode:
		_update_wave(delta)
	elif run_state == RunState.BOSS and not hold_mode:
		_update_boss(delta)
	_validate_lock()
	_update_mob_lock()
	if autoplay:
		_autoplay_tick(delta)


func _process(delta: float) -> void:
	_update_time_scale()
	if _finisher_active:
		_finisher_left = maxf(0.0, _finisher_left - delta)
		if _finisher_left <= 0.0:
			_finisher_active = false
			set_camera_mode(_finisher_saved_mode)
	_update_camera(delta)


func _setup_player_input() -> void:
	if player == null or not player.is_alive():
		return
	if autoplay:
		player.set_sprint(false)
		return
	if paused or capture_mode or (run_state != RunState.WAVE and run_state != RunState.BOSS):
		player.set_move_input(Vector2.ZERO)
		player.set_sprint(false)
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	player.set_move_input(input)
	player.set_sprint(Input.is_action_pressed("sprint"))


func _update_wave(delta: float) -> void:
	if wave_clear_left > 0.0:
		wave_clear_left = maxf(0.0, wave_clear_left - delta)
		if wave_clear_left <= 0.0:
			if wave_index < 2:
				_begin_wave(wave_index + 1, false)
			else:
				_begin_boss()
		return
	if wave_time_left > 0.0:
		wave_time_left = maxf(0.0, wave_time_left - delta)
		if spawner_enabled:
			_spawn_accumulator += delta
			if _spawn_accumulator >= SPAWN_INTERVAL:
				_spawn_accumulator = 0.0
				_pressure_spawn()
		if wave_time_left <= 0.0 and not _wave_end_announced:
			_wave_end_announced = true
			hud.push_toast("潮汐退去 · 清空余敌", Color(0.72, 0.86, 0.9), 1.6)
	if (wave_time_left <= 0.0 or not spawner_enabled) and horde.alive_count() == 0 and remaining_enemies() == 0:
		wave_clear_left = WAVE_CLEAR_DELAY
		player.heal_after_wave(22.0)
		if wave_index < 2:
			hud.show_banner("第 %d 波清空" % (wave_index + 1), Color(0.62, 0.9, 0.8), 2.2, "余烬瓶已补满 · 下一波即将到来")
		else:
			hud.show_banner("潮骸尽散", Color(0.72, 0.9, 0.82), 2.2, "大地在震动 · 君王即将苏醒")
		hud.push_toast("波次清空 · 检查点更新", Color(0.7, 0.92, 0.82), 1.4)


func _pressure_spawn() -> void:
	var setup: Dictionary = WAVE_SETUP[wave_index]
	var target := int(setup["target"])
	var alive := horde.alive_count()
	if alive >= target:
		return
	var amount := mini(target - alive, _rng.randi_range(int(setup["cluster_min"]), int(setup["cluster_max"])))
	if amount <= 0:
		return
	var angle := _rng.randf() * TAU
	var dist := _rng.randf_range(SPAWN_EDGE_MIN, SPAWN_EDGE_MAX)
	var center := player.global_position + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
	center.y = 0.05
	var flat := Vector2(center.x, center.z)
	var limit := HsHorde.ARENA_LIMIT - 2.0
	if flat.length() > limit:
		flat = flat.normalized() * limit
		center.x = flat.x
		center.z = flat.y
	horde.spawn_cluster(center, amount, wave_index, 2.0)


func _update_boss(delta: float) -> void:
	if boss == null or not is_instance_valid(boss) or not boss.is_alive():
		if victory_timer < 0.0:
			victory_timer = BOSS_VICTORY_DELAY
		victory_timer = maxf(0.0, victory_timer - delta)
		if victory_timer <= 0.0 and run_state == RunState.BOSS:
			_enter_victory()


func _enter_victory() -> void:
	run_state = RunState.VICTORY
	level.set_boss_mood(false)
	player.controls_enabled = false
	player.set_move_input(Vector2.ZERO)
	player.set_sprint(false)
	hud.show_banner("潮汐止息", Color(0.72, 0.95, 0.86), 3.0, "潮骸君王倒下了")
	if autoplay and not _autoplay_finished:
		_autoplay_finished = true
		print("HORDE_SOULS_AUTOPLAY_WIN time=%.1f deaths=%d kills=%d parries=%d" % [run_time, deaths, total_kills, player.parry_success_count])
		print(_kpi_line("WIN"))
		print("HORDE_SOULS_AUTOPLAY_KPI_%s" % ("PASS" if _kpi_pass() else "FAIL"))
		await get_tree().create_timer(1.6, true, false, true).timeout
		if is_inside_tree():
			get_tree().quit(0 if _kpi_pass() else 3)


func _on_player_died() -> void:
	if run_state == RunState.DEAD or run_state == RunState.VICTORY:
		return
	deaths += 1
	run_state = RunState.DEAD
	death_timer = DEATH_RESPAWN_TIME
	combo_count = 0
	_set_combat_active(false)
	horde.set_combat_active(false)
	player.set_block(false)
	hud.flash_hit()
	hud.push_toast("你已陨落", Color(0.82, 0.4, 0.36), 2.0)


func respawn_at_checkpoint(from_death: bool) -> void:
	if run_state == RunState.VICTORY:
		return
	death_timer = 0.0
	Engine.time_scale = 1.0
	_hitstop_until_ms = 0
	_clear_enemies()
	horde.clear()
	player.lock_target = null
	player.revive_full(HsLevel.PLAYER_SPAWN, 0.0)
	player.set_move_input(Vector2.ZERO)
	_set_combat_active(true)
	if wave_index >= 3:
		_begin_boss(true)
	else:
		_begin_wave(checkpoint_wave, false)
	if from_death:
		hud.push_toast("从残火醒来 · 波次检查点保留", Color(0.82, 0.9, 0.82), 1.6)
		if autoplay:
			print("AUTOPLAY respawn wave=%d hp=%.0f" % [checkpoint_wave + 1, player.hp])


func restart_run() -> void:
	get_tree().paused = false
	paused = false
	Engine.time_scale = 1.0
	_hitstop_until_ms = 0
	deaths = 0
	total_kills = 0
	run_time = 0.0
	combo_count = 0
	combo_timer = 0.0
	victory_timer = -1.0
	death_timer = 0.0
	wave_index = 0
	checkpoint_wave = 0
	boss_phase_seen = 1
	boss_checkpoint_ratio = 1.0
	autoplay_peak_alive = 0
	autoplay_peak_visible = 0
	autoplay_swing_hits.clear()
	break_count = 0
	autoplay_perfect_dodges = 0
	_kpi_300_logged = false
	_kpi_sample_t = 0.0
	if fx != null:
		fx.damage_numbers_peak = 0
		fx.damage_numbers_visible_peak = 0
	_clear_enemies()
	horde.clear()
	player.revive_full(HsLevel.PLAYER_SPAWN, 0.0)
	player.controls_enabled = true
	_begin_wave(0, false)
	hud.show_banner("灰潮庭", Color(0.88, 0.84, 0.74), 2.4, "新一轮 · 三波潮骸")


# ------------------------------------------------------------------ 战斗接线

func player_attack(source: HsPlayer, reach: float, half_angle: float, damage: float, poise: float, heavy: bool, spin: bool = false) -> void:
	if source == null:
		return
	if autoplay:
		autoplay_swings += 1
	var origin := source.global_position
	var forward := source.get_facing()
	var yaw := source.rotation.y
	# P0-3 刀光屏宽：轻击 1/2/3 段 40/55/75%，重击 60–85%（俯视 16.5m 正交）。
	var visual_mult := 1.4
	if heavy:
		visual_mult = 2.2
	elif spin:
		visual_mult = 2.2
	elif damage >= 30.0:
		visual_mult = 2.1
	elif damage >= 24.0:
		visual_mult = 1.75
	fx.slash(origin, yaw, HsMeshKit.PAL_EMBER_TEAL, reach, heavy, spin, visual_mult)
	var result := horde.damage_sector(origin, forward, reach, half_angle, damage)
	var hits := int(result["hits"])
	var killed := int(result["kills"])
	var hit_positions: Array = result["hit_positions"]
	var blocked_any := false
	for enemy in enemies:
		if enemy == null or not is_instance_valid(enemy) or not enemy.is_alive():
			continue
		var diff := enemy.global_position - origin
		diff.y = 0.0
		var dist := diff.length()
		if dist > reach + 0.6:
			continue
		if dist > 0.05 and forward.dot(diff / dist) < cos(half_angle):
			continue
		var enemy_result: Dictionary = enemy.take_damage(damage, poise, origin, heavy)
		var actual := float(enemy_result["damage"])
		if actual > 0.0:
			hits += 1
			hit_positions.append(enemy.global_position + Vector3.UP * (1.6 if enemy.is_boss() else 1.2))
			if bool(enemy_result["blocked"]):
				blocked_any = true
				hud.push_toast("盾骸卫格挡 · 绕背或弹反", Color(0.55, 0.9, 0.85), 0.9)
			if bool(enemy_result["killed"]):
				killed += 1
	if autoplay:
		autoplay_hits += hits
		autoplay_swing_hits.append(hits)
	if hits > 0:
		combo_count += hits
		combo_timer = 1.0
		hitstop(0.075 if heavy else 0.045)
		camera_shake(0.16 if heavy else 0.085)
		var crit := heavy or damage >= 35.0
		var number_color := Color(1.0, 0.847, 0.42) if crit else HsMeshKit.PAL_CREAM
		for i in mini(hit_positions.size(), 10):
			var pos: Vector3 = hit_positions[i]
			fx.damage_number(pos, int(damage), number_color, crit)
		var spark_count := 16 if heavy else 10
		for i in mini(hit_positions.size(), 8):
			fx.sparks(hit_positions[i], HsMeshKit.PAL_EMBER_TEAL if not blocked_any else HsMeshKit.PAL_GOLD, spark_count)
		if heavy:
			fx.dust(origin + forward * 1.2, Color(0.62, 0.58, 0.50), 8)
		if killed > 0:
			camera_shake(0.11 + minf(float(killed) * 0.008, 0.08))
	if blocked_any:
		camera_shake(0.06)


func player_receive_attack(damage: float, source_pos: Vector3, parryable: bool, kind: String) -> String:
	if player == null or not player.is_alive():
		return "ignored"
	var result: String = player.receive_attack(damage, source_pos, parryable, kind)
	match result:
		"parried":
			hud.flash_parry()
			hud.push_toast("完美弹反 · 处决窗口", Color(1.0, 0.82, 0.4), 1.2)
			hitstop(0.1)
			camera_shake(0.22)
			fx.parry_burst(player.global_position)
		"blocked":
			camera_shake(0.06)
			fx.sparks(source_pos, Color(0.45, 0.9, 0.85), 10, 3.0)
		"guard_broken":
			hud.flash_hit()
			camera_shake(0.26)
			hud.push_toast("破盾！精力耗尽", Color(0.95, 0.6, 0.45), 1.2)
			fx.sparks(player.global_position + Vector3.UP, Color(0.85, 0.72, 0.5), 18)
		"hit", "killed":
			hud.flash_hit()
			hitstop(0.05)
			camera_shake(0.2)
			fx.damage_number(player.global_position + Vector3.UP * 1.8, int(damage), Color(0.95, 0.5, 0.4), true)
			fx.sparks(player.global_position + Vector3.UP, Color(0.85, 0.4, 0.3), 12)
		_:
			pass
	return result


func on_dodge_success() -> void:
	hud.push_toast("翻滚无敌帧", Color(0.6, 0.9, 0.94), 0.45)


func on_perfect_dodge(source_pos: Vector3) -> void:
	autoplay_perfect_dodges += 1
	slow_motion(SLOW_MOTION_PERFECT)
	camera_shake(0.12)
	hud.flash_perfect()
	hud.push_toast("完美闪避 · 反击 +30 架势 · 精力 +10", Color(0.62, 0.95, 0.9), 1.3)
	fx.ring(player.global_position + Vector3.UP * 0.9, Color(0.45, 0.95, 0.88), 1.5, 0.4)
	fx.sparks(player.global_position + Vector3.UP, Color(0.55, 0.95, 0.9), 16, 5.0)
	var target := _nearest_enemy_to(source_pos, 4.5)
	if target != null:
		target.add_break(HsEnemy.BREAK_PERFECT_DODGE_GAIN)
		if boss == target:
			hud.push_toast("Flash Counter · Boss 架势 +30", Color(0.7, 0.92, 0.98), 1.2)


func on_enemy_broken(enemy: HsEnemy) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	break_count += 1
	slow_motion(0.35)
	camera_shake(0.22)
	hud.show_banner("架势崩溃", Color(0.62, 0.92, 0.95), 1.8, "%s · 3s 内受到伤害 +50%%" % enemy.display_name)
	fx.break_burst(enemy.global_position, 1.35 if enemy.is_boss() else 1.0)
	hud.flash_break()


func _nearest_enemy_to(point: Vector3, max_dist: float) -> HsEnemy:
	var best: HsEnemy = null
	var best_dist := max_dist
	for enemy in enemies:
		if enemy == null or not is_instance_valid(enemy) or not enemy.is_alive():
			continue
		var dist := point.distance_to(enemy.global_position)
		if dist < best_dist:
			best_dist = dist
			best = enemy
	return best


func on_enemy_died(enemy: HsEnemy) -> void:
	total_kills += 1
	if enemy == boss:
		boss_phase_seen = enemy.phase
		hud.show_banner("君王陨落", Color(0.9, 0.74, 0.5), 2.4, "潮汐失去主人")
		play_finisher_camera(enemy)
		victory_timer = BOSS_VICTORY_DELAY
	else:
		hud.push_toast("精英击破 · +1 余烬瓶", Color(0.95, 0.78, 0.45), 1.2)
		player.heal_charges = mini(HsPlayer.MAX_HEAL_CHARGES, player.heal_charges + 1)


func on_boss_phase(phase: int) -> void:
	boss_phase_seen = phase
	boss_checkpoint_ratio = 0.33 if phase >= 3 else 0.66
	camera_shake(0.32)
	if phase == 2:
		hud.show_banner("第二阶段 · 君王怒潮", Color(0.82, 0.6, 0.95), 2.6, "攻击更快 · 新增不可弹反的潮涌震荡")
	else:
		hud.show_banner("第三阶段 · 断锋终式", Color(0.92, 0.56, 0.72), 2.6, "三连断潮 · 别贪刀")
	hud.push_toast("阶段 %d / 3" % phase, Color(0.86, 0.7, 0.95), 1.2)


func _on_mob_killed(pos: Vector3) -> void:
	total_kills += 1
	fx.death_burst(pos, Color(0.62, 0.72, 0.68))


func request_attack_token(enemy: HsEnemy) -> bool:
	if attack_token == null or not is_instance_valid(attack_token) or not attack_token.is_alive() or attack_token == enemy:
		attack_token = enemy
		return true
	return false


func release_attack_token(enemy: HsEnemy) -> void:
	if attack_token == enemy:
		attack_token = null


func find_execute_target(max_range: float) -> Node3D:
	var best: Node3D = null
	var best_dist := max_range
	for enemy in enemies:
		if enemy == null or not is_instance_valid(enemy) or not enemy.is_alive():
			continue
		if not enemy.is_staggered():
			continue
		var dist := player.global_position.distance_to(enemy.global_position)
		if dist < best_dist:
			best_dist = dist
			best = enemy
	return best


func get_threat_hint() -> Dictionary:
	if run_state != RunState.WAVE and run_state != RunState.BOSS:
		return {}
	if player == null or not player.is_alive():
		return {}
	var best: Dictionary = {}
	var best_dist := 12.0
	for enemy in enemies:
		if enemy == null or not is_instance_valid(enemy) or not enemy.is_alive():
			continue
		var hint: Dictionary = enemy.threat_hint()
		if hint.is_empty():
			continue
		var dist := player.global_position.distance_to(enemy.global_position)
		if dist < best_dist:
			best_dist = dist
			best = hint
	if not best.is_empty():
		return best
	if horde.windup_near(player.global_position, 3.4):
		return {"text": "潮骸扑击", "sub": "可弹反 · 右键举盾或空格翻滚", "parryable": true}
	return {}


# ------------------------------------------------------------------ 锁定

func _lock_candidates() -> Array[Node3D]:
	var result: Array[Node3D] = []
	for enemy in enemies:
		if enemy != null and is_instance_valid(enemy) and enemy.is_alive():
			result.append(enemy)
	if horde.alive_count() > 0 and _mob_lock != null:
		result.append(_mob_lock)
	return result


func toggle_lock() -> void:
	if player == null:
		return
	var candidates := _lock_candidates()
	if candidates.is_empty():
		player.lock_target = null
		hud.push_toast("没有可锁定的目标", Color(0.7, 0.74, 0.72), 0.7)
		return
	var current := player.lock_target
	var next: Node3D = null
	if current != null and candidates.has(current):
		var index := candidates.find(current)
		next = candidates[(index + 1) % candidates.size()]
	else:
		var best_dist := 1e9
		for candidate in candidates:
			var pos := _candidate_position(candidate)
			var dist := player.global_position.distance_squared_to(pos)
			if dist < best_dist:
				best_dist = dist
				next = candidate
	if next == _mob_lock and horde.alive_count() > 0:
		_mob_lock.global_position = horde.nearest_position(player.global_position)
	player.lock_target = next
	if next != null:
		hud.push_toast("锁定 %s" % _candidate_label(next), Color(0.62, 0.9, 0.86), 0.7)


func _candidate_position(candidate: Node3D) -> Vector3:
	if candidate == _mob_lock:
		return horde.nearest_position(player.global_position)
	return candidate.global_position


func _candidate_label(candidate: Node3D) -> String:
	if candidate == _mob_lock:
		return "潮骸"
	if candidate is HsEnemy:
		return (candidate as HsEnemy).display_name
	return "目标"


func _validate_lock() -> void:
	if player == null:
		return
	var target := player.lock_target
	if target == null:
		return
	if target == _mob_lock:
		if horde.alive_count() == 0:
			player.lock_target = null
		return
	if not is_instance_valid(target) or not (target is HsEnemy) or not (target as HsEnemy).is_alive():
		player.lock_target = null


func _update_mob_lock() -> void:
	if _mob_lock == null or player == null:
		return
	if player.lock_target == _mob_lock:
		_mob_lock.global_position = horde.nearest_position(player.global_position)


# ------------------------------------------------------------------ 相机 / 反馈

func _update_camera(delta: float) -> void:
	if camera == null or player == null:
		return
	if _film_camera:
		camera.global_position = _film_pos
		camera.look_at(_film_look, Vector3.UP)
		return
	var target_pos := player.global_position + Vector3.UP * _pivot_height()
	if camera_mode == CameraMode.TOPDOWN:
		target_pos += _camera_lookahead()
	cam_pivot.global_position = cam_pivot.global_position.lerp(target_pos, clampf(delta * 10.0, 0.0, 1.0))
	var locked := player.lock_target
	if camera_mode == CameraMode.THIRD_PERSON and locked != null and is_instance_valid(locked):
		var pos := _candidate_position(locked)
		var dx := pos.x - player.global_position.x
		var dz := pos.z - player.global_position.z
		if absf(dx) + absf(dz) > 0.01:
			var desired_yaw := atan2(-dx, -dz)
			_cam_yaw = lerp_angle(_cam_yaw, desired_yaw, clampf(delta * 4.0, 0.0, 1.0))
	cam_yaw_node.rotation.y = _cam_yaw
	spring.rotation.x = _cam_pitch
	if _shake > 0.0:
		_shake_time += delta
		_shake = maxf(0.0, _shake - delta * 0.65)
		var amp := _shake * 0.06
		camera.h_offset = sin(_shake_time * 71.0) * amp
		camera.v_offset = cos(_shake_time * 53.0) * amp
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0


func _pivot_height() -> float:
	if camera_mode == CameraMode.THIRD_PERSON:
		return THIRD_PIVOT_HEIGHT
	return TOP_PIVOT_HEIGHT


func _camera_lookahead() -> Vector3:
	# 常规割草只前探 0.3m；Boss 战把镜头目标前移到 Boss 方向 3.5m，
	# 让 ×3.41 Boss 与 7.6m AoE 完整入画（参考的 Boss 镜头也更远）。
	if run_state == RunState.BOSS and boss != null and is_instance_valid(boss):
		var diff := boss.global_position - player.global_position
		diff.y = 0.0
		if diff.length_squared() > 0.01:
			return diff.normalized() * BOSS_LOOKAHEAD
		return Vector3.ZERO
	return player.get_facing() * TOP_LOOKAHEAD


func set_camera_mode(mode: CameraMode) -> void:
	camera_mode = mode
	_finisher_active = false
	_finisher_left = 0.0
	if camera == null or spring == null:
		return
	if mode == CameraMode.THIRD_PERSON:
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.fov = THIRD_CAMERA_FOV
		spring.spring_length = THIRD_CAMERA_DISTANCE
		spring.collision_mask = 1
		_cam_pitch = THIRD_CAMERA_PITCH
	else:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = TOP_CAMERA_SIZE_BOSS if run_state == RunState.BOSS else TOP_CAMERA_SIZE
		spring.spring_length = TOP_CAMERA_DISTANCE
		spring.collision_mask = 0
		_cam_pitch = TOP_CAMERA_PITCH
	spring.rotation.x = _cam_pitch
	# P0-2：雾密度随镜头切换（俯视 0.018 / 三人称 0.012）；Boss 战由 level mood 覆盖。
	if level != null:
		level.set_camera_fog(camera_mode_name())


func toggle_camera_mode() -> void:
	if _finisher_active:
		return
	if camera_mode == CameraMode.TOPDOWN:
		set_camera_mode(CameraMode.THIRD_PERSON)
		hud.push_toast("镜头 · 第三人称", Color(0.7, 0.86, 0.9), 1.1)
	else:
		set_camera_mode(CameraMode.TOPDOWN)
		hud.push_toast("镜头 · 2.5D 俯视", Color(0.7, 0.86, 0.9), 1.1)


func camera_mode_name() -> String:
	return "third" if camera_mode == CameraMode.THIRD_PERSON else "top"


func play_finisher_camera(target: Node3D) -> void:
	# Boss 处决/终结专用第三人称演出：2.6s 后回到原镜头模式。
	if target == null or not is_instance_valid(target) or _finisher_active:
		return
	_finisher_saved_mode = camera_mode
	_finisher_active = true
	_finisher_left = FINISHER_DURATION
	set_camera_mode(CameraMode.THIRD_PERSON)
	_finisher_active = true
	_finisher_left = FINISHER_DURATION
	spring.spring_length = 7.0
	_cam_pitch = -0.35
	spring.rotation.x = _cam_pitch
	camera.fov = 62.0
	var dx := target.global_position.x - player.global_position.x
	var dz := target.global_position.z - player.global_position.z
	if absf(dx) + absf(dz) > 0.01:
		_cam_yaw = atan2(-dx, -dz)
	hud.push_toast("终结镜头", Color(0.92, 0.72, 0.4), 1.2)


func camera_shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func hitstop(seconds: float) -> void:
	if not hitstop_enabled or seconds <= 0.0:
		return
	_hitstop_until_ms = maxi(_hitstop_until_ms, Time.get_ticks_msec() + int(seconds * 1000.0))
	_update_time_scale()


func slow_motion(seconds: float) -> void:
	_slowmo_until_ms = maxi(_slowmo_until_ms, Time.get_ticks_msec() + int(seconds * 1000.0))
	_update_time_scale()


func _update_time_scale() -> void:
	var now := Time.get_ticks_msec()
	if _hitstop_until_ms > 0 and now >= _hitstop_until_ms:
		_hitstop_until_ms = 0
	if _slowmo_until_ms > 0 and now >= _slowmo_until_ms:
		_slowmo_until_ms = 0
	if _hitstop_until_ms > 0:
		Engine.time_scale = 0.08
	elif _slowmo_until_ms > 0:
		Engine.time_scale = SLOW_MOTION_SCALE
	else:
		Engine.time_scale = _base_time_scale


func get_move_direction(input: Vector2) -> Vector3:
	var basis := cam_yaw_node.global_transform.basis if cam_yaw_node != null else Basis()
	var forward := -basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := basis.x
	right.y = 0.0
	right = right.normalized()
	var dir := right * input.x + forward * (-input.y)
	if dir.length_squared() > 0.0001:
		return dir.normalized()
	return Vector3.ZERO


func set_film_camera(pos: Vector3, look: Vector3) -> void:
	_film_camera = true
	_film_pos = pos
	_film_look = look
	camera.global_position = pos
	camera.look_at(look, Vector3.UP)


func clear_film_camera() -> void:
	_film_camera = false
	# set_film_camera 直接改 camera 的 global transform；回到 SpringArm 时必须复位本地变换，
	# 否则相机会带着电影机位偏移继续跟随（旧证据截图 05–08 的地平线问题）。
	if camera != null:
		camera.position = Vector3.ZERO
		camera.rotation = Vector3.ZERO


# ------------------------------------------------------------------ 自动验收机器人

func _autoplay_tick(delta: float) -> void:
	if _autoplay_finished or player == null or not player.is_alive():
		return
	if run_time > AUTOPLAY_LIMIT:
		_autoplay_finished = true
		print("HORDE_SOULS_AUTOPLAY_FAIL timeout wave=%d kills=%d deaths=%d hp=%.0f" % [wave_index + 1, total_kills, deaths, player.hp])
		print(_kpi_line("TIMEOUT"))
		get_tree().quit(2)
		return
	if deaths > 8:
		_autoplay_finished = true
		print("HORDE_SOULS_AUTOPLAY_FAIL deaths=%d wave=%d kills=%d" % [deaths, wave_index + 1, total_kills])
		print(_kpi_line("DEATHS"))
		get_tree().quit(2)
		return
	_bot_attack_cd = maxf(0.0, _bot_attack_cd - delta)
	_bot_block_left = maxf(0.0, _bot_block_left - delta)
	_bot_heal_cd = maxf(0.0, _bot_heal_cd - delta)
	_bot_execute_cd = maxf(0.0, _bot_execute_cd - delta)
	_bot_roll_cd = maxf(0.0, _bot_roll_cd - delta)
	_autoplay_log_t += delta
	_bot_heal_tick = maxf(0.0, _bot_heal_tick - delta)
	_bot_recover_left = maxf(0.0, _bot_recover_left - delta)
	_bot_mob_block_left = maxf(0.0, _bot_mob_block_left - delta)
	_bot_mob_block_cd = maxf(0.0, _bot_mob_block_cd - delta)
	_kpi_sample_t += delta
	if _kpi_sample_t >= 0.25:
		_kpi_sample_t = 0.0
		autoplay_peak_alive = maxi(autoplay_peak_alive, horde.alive_count())
		autoplay_peak_visible = maxi(autoplay_peak_visible, _visible_horde_count())
	if not _kpi_300_logged and run_time >= KPI_SECONDS:
		_kpi_300_logged = true
		print(_kpi_line("T300"))
	if player.state == HsPlayer.State.ATTACK or player.state == HsPlayer.State.ROLL or player.state == HsPlayer.State.EXECUTE or player.state == HsPlayer.State.HEAL:
		_bot_no_attack_t = 0.0
	else:
		_bot_no_attack_t += delta
	if player.state == HsPlayer.State.FREE and player.hp < 80.0 and player.stamina > 12.0 and _bot_mob_block_left <= 0.0 and _bot_mob_block_cd <= 0.0:
		if horde.windup_min(player.global_position, 3.2) < 0.16:
			_bot_mob_block_left = 0.32
			_bot_mob_block_cd = 1.6
	if player.stamina < 22.0 and player.state == HsPlayer.State.FREE and _bot_recover_left <= 0.0:
		_bot_recover_left = 0.75
	if _autoplay_log_t >= 10.0:
		_autoplay_log_t = 0.0
		var elite_info := ""
		for enemy in enemies:
			if enemy != null and is_instance_valid(enemy) and enemy.is_alive():
				elite_info += "k%d:s%d:hp%d:d%.1f " % [enemy.kind, enemy.state, int(enemy.hp), player.global_position.distance_to(enemy.global_position)]
		var tgt := _nearest_enemy_node()
		print("AUTOPLAY t=%.0f wave=%d/%s kills=%d deaths=%d hp=%.0f sta=%.0f boss_hp=%.0f alive=%d swings=%d hits=%d state=%d noatk=%.1f front=%s tgt=%s mv=(%.2f,%.2f) rec=%.2f mobblk=%.2f heal=%d pos=(%.1f,%.1f) elites=[%s]" % [
			run_time, wave_index + 1, "BOSS" if run_state == RunState.BOSS else "WAVE",
			total_kills, deaths, player.hp, player.stamina,
			(boss.hp if boss != null and is_instance_valid(boss) else 0.0),
			horde.alive_count(), autoplay_swings, autoplay_hits, player.state, _bot_no_attack_t, str(_bot_dbg_front),
			("enemy" if tgt is HsEnemy else ("mob" if tgt != null else "null")),
			player._bot_move.x, player._bot_move.z, _bot_recover_left, _bot_mob_block_left, player.heal_charges,

			player.global_position.x, player.global_position.z, elite_info,
		])
	if player.state == HsPlayer.State.FREE and _bot_execute_cd <= 0.0:
		var exec_target := find_execute_target(HsPlayer.EXECUTE_RANGE)
		if exec_target != null:
			player.request_execute()
			_bot_execute_cd = 0.7
	var threat_enemy: HsEnemy = _winding_enemy()
	if threat_enemy != null:
		var tdist := player.global_position.distance_to(threat_enemy.global_position)
		var parryable := bool(threat_enemy.threat_hint().get("parryable", true))
		if tdist < 9.0:
			if not parryable and _bot_roll_cd <= 0.0 and threat_enemy.windup_left < 0.2:
				player.request_roll()
				_bot_roll_cd = 0.7
			elif parryable and _bot_block_left <= 0.0 and threat_enemy.windup_left < 0.2:
				_bot_block_left = 0.85 if threat_enemy.current_attack == "boss_combo" else 0.34
	var target: Node3D = _nearest_enemy_node()
	var target_pos := _autoplay_target_position(target)
	var to_target := target_pos - player.global_position
	to_target.y = 0.0
	var dist := to_target.length()
	var move_dir := Vector3.ZERO
	var threat_dist := 99.0
	if threat_enemy != null:
		threat_dist = player.global_position.distance_to(threat_enemy.global_position)
	var retreating := player.hp < 50.0 and player.heal_charges > 0
	if retreating and target != null and dist > 0.1:
		move_dir = -to_target.normalized()
		# 高压下“退到 5m 外再喝药”不可达：2.2m 外、附近没有起手就喝。
		if dist > 2.2 and _bot_heal_cd <= 0.0 and player.state == HsPlayer.State.FREE:
			if horde.windup_min(player.global_position, 3.0) > 0.3 and (threat_enemy == null or threat_dist > 3.0):
				player.request_heal()
				_bot_heal_cd = 4.0
	if _bot_recover_left > 0.0 and not retreating:
		if target != null and dist > 0.1 and dist < 3.4:
			move_dir = -to_target.normalized()
	if target != null:
		if target is HsEnemy:
			var enemy := target as HsEnemy
			if enemy.is_staggered() and dist < HsPlayer.EXECUTE_RANGE + 0.3 and _bot_execute_cd <= 0.0:
				player.request_execute()
				_bot_execute_cd = 0.6
			var shield_front := false
			if enemy.kind == HsEnemy.Kind.SHIELD and not enemy.is_staggered():
				var forward := Vector3(-sin(enemy.rotation.y), 0.0, -cos(enemy.rotation.y))
				var to_player := player.global_position - enemy.global_position
				to_player.y = 0.0
				if to_player.length() > 0.01 and forward.dot(to_player.normalized()) > 0.25 and dist < 3.6:
					shield_front = true
					if _bot_no_attack_t > 2.0:
						# 长时间无法下手：停在正面引诱盾击，用弹反打破僵局
						move_dir = Vector3.ZERO
					else:
						var right := Vector3(-forward.z, 0.0, forward.x)
						move_dir = right * (1.0 if sin(run_time * 0.7) >= 0.0 else -1.0)
						move_dir += to_target.normalized() * 0.55
			_bot_dbg_front = shield_front
			if move_dir == Vector3.ZERO:
				if dist > 2.35:
					move_dir = to_target.normalized()
				elif dist < 1.1:
					move_dir = -to_target.normalized() * 0.6
			if dist <= 2.9 and _bot_attack_cd <= 0.0 and player.state == HsPlayer.State.FREE and not shield_front:
				_bot_heavy_tick += 1
				if _bot_heavy_tick % 5 == 0:
					player.request_heavy()
					_bot_attack_cd = 0.75
				else:
					player.request_attack()
					_bot_attack_cd = 0.26
		else:
			if dist > 2.35 and not retreating:
				move_dir = to_target.normalized()
			if dist <= 2.8 and _bot_attack_cd <= 0.0 and player.state == HsPlayer.State.FREE:
				player.request_attack()
				_bot_attack_cd = 0.24
		if horde.count_near(player.global_position, 1.7) >= 3 and player.hp < 42.0 and _bot_roll_cd <= 0.0 and player.state == HsPlayer.State.FREE:
			player.request_roll()
			_bot_roll_cd = 1.4
		if player.state == HsPlayer.State.BLOCK and _bot_block_left <= 0.0:
			player.set_block(false)
	else:
		# 无目标：向场中残火靠近，等待下一波
		var home := HsLevel.BONFIRE_POS
		var to_home := home - player.global_position
		to_home.y = 0.0
		if to_home.length() > 2.0:
			move_dir = to_home.normalized()
	player.set_bot_move(move_dir)
	# 持续高压下不冲刺：冲刺会在 0 精力时锁死回复，机器人必须保持可攻击。
	player.set_sprint(false)
	if _bot_block_left > 0.0 or _bot_mob_block_left > 0.0:
		player.set_block(true)
	elif player.state == HsPlayer.State.BLOCK:
		player.set_block(false)
	if player.hp < 62.0 and player.heal_charges > 0 and _bot_heal_cd <= 0.0 and player.state == HsPlayer.State.FREE and not retreating:
		if (threat_enemy == null or threat_dist > 4.5) and dist > 4.0:
			player.request_heal()
			_bot_heal_cd = 4.0
	# 高压补位下允许“空窗喝药”：附近没有起手时才读 0.5s 条。
	if player.hp < 50.0 and player.heal_charges > 0 and _bot_heal_cd <= 0.0 and player.state == HsPlayer.State.FREE:
		if horde.windup_min(player.global_position, 3.2) > 0.38 and (threat_enemy == null or threat_dist > 3.6):
			player.request_heal()
			_bot_heal_cd = 3.5
	if wave_clear_left > 0.0 and player.state == HsPlayer.State.FREE and player.hp < 100.0 and player.heal_charges > 0 and _bot_heal_tick <= 0.0:
		player.request_heal()
		_bot_heal_tick = 1.2
	if move_dir.length_squared() > 0.01:
		var desired_yaw := atan2(-move_dir.x, -move_dir.z)
		_cam_yaw = lerp_angle(_cam_yaw, desired_yaw, clampf(delta * 3.0, 0.0, 1.0))
	if player.lock_target == null:
		var nearest := _nearest_enemy_node()
		if nearest != null:
			player.lock_target = nearest


func _nearest_enemy_node() -> Node3D:
	var best: Node3D = null
	var best_dist := 1e9
	for enemy in enemies:
		if enemy == null or not is_instance_valid(enemy) or not enemy.is_alive():
			continue
		var dist := player.global_position.distance_squared_to(enemy.global_position)
		if dist < best_dist:
			best_dist = dist
			best = enemy
	if horde.alive_count() > 0 and _mob_lock != null:
		var mob_pos := horde.nearest_position(player.global_position)
		_mob_lock.global_position = mob_pos
		var mob_dist := player.global_position.distance_squared_to(mob_pos)
		if mob_dist < best_dist:
			best_dist = mob_dist
			best = _mob_lock
	return best


func _winding_enemy() -> HsEnemy:
	var best: HsEnemy = null
	var best_left := 1e9
	for enemy in enemies:
		if enemy == null or not is_instance_valid(enemy) or not enemy.is_alive():
			continue
		if enemy.state != HsEnemy.State.WINDUP:
			continue
		var dist := player.global_position.distance_to(enemy.global_position)
		if dist > 9.0:
			continue
		if enemy.windup_left < best_left:
			best_left = enemy.windup_left
			best = enemy
	return best


func _autoplay_target_position(target: Node3D) -> Vector3:
	if target == null:
		return HsLevel.BONFIRE_POS
	if target == _mob_lock:
		return _mob_lock.global_position
	return target.global_position


func _visible_horde_count() -> int:
	if camera == null:
		return 0
	var view := get_viewport().get_visible_rect().size
	var total := 0
	for i in horde.count:
		if horde.state[i] == HsHorde.MobState.DYING:
			continue
		var point := horde.pos[i] + Vector3.UP * 0.8
		if camera.is_position_behind(point):
			continue
		var screen := camera.unproject_position(point)
		if screen.x >= -48.0 and screen.x <= view.x + 48.0 and screen.y >= -48.0 and screen.y <= view.y + 48.0:
			total += 1
	return total


func _median_swing_hits() -> float:
	if autoplay_swing_hits.is_empty():
		return 0.0
	var sorted_hits := autoplay_swing_hits.duplicate()
	sorted_hits.sort()
	return float(sorted_hits[sorted_hits.size() / 2])


func _kpi_line(label: String) -> String:
	return "HORDE_SOULS_AUTOPLAY_KPI %s time=%.1f kills=%d peak_alive=%d peak_visible=%d median_hits=%.1f dn_peak=%d dn_visible_peak=%d swings=%d hits=%d parries=%d perfect=%d breaks=%d deaths=%d" % [
		label, run_time, total_kills, autoplay_peak_alive, autoplay_peak_visible,
		_median_swing_hits(), fx.damage_numbers_peak, fx.damage_numbers_visible_peak,
		autoplay_swings, autoplay_hits, player.parry_success_count,
		player.perfect_dodge_count, break_count, deaths,
	]


func _kpi_pass() -> bool:
	return total_kills >= 1200 and autoplay_peak_alive >= 60 and _median_swing_hits() >= 8.0 and fx.damage_numbers_visible_peak >= 12


func _incoming_threat(target: Node3D) -> float:
	if target == null or target == _mob_lock:
		# 普通潮骸：近距离起手时降低进攻频率
		if horde.windup_near(player.global_position, 3.0):
			return 0.4
		return -1.0
	if target is HsEnemy:
		var enemy := target as HsEnemy
		if enemy.state == HsEnemy.State.WINDUP:
			return enemy.windup_left
	return -1.0


# ------------------------------------------------------------------ 调试 / 验收钩子

func debug_teleport_player(pos: Vector3, yaw: float = 0.0) -> void:
	player.spawn_at(pos, yaw)
	player.lock_target = null
	if cam_pivot != null:
		cam_pivot.global_position = player.global_position + Vector3.UP * _pivot_height()
	_cam_yaw = yaw


func debug_clear_wave() -> void:
	horde.clear()
	for enemy in enemies:
		if enemy != null and is_instance_valid(enemy):
			enemy.queue_free()
	enemies.clear()
	boss = null


func debug_spawn_horde(count: int, center: Vector3, radius_min: float = 3.0, radius_max: float = 6.0) -> void:
	horde.spawn_batch(count, center, radius_min, radius_max, wave_index)


func debug_spawn_elite(kind: String, pos: Vector3) -> HsEnemy:
	return _spawn_elite(kind, pos)


func debug_start_boss() -> void:
	_begin_boss()


func debug_set_boss_hp(ratio: float) -> void:
	if boss != null and is_instance_valid(boss):
		boss.hp = boss.max_hp * clampf(ratio, 0.01, 1.0)
		boss._check_phase()


func debug_set_wave(index: int, revive: bool = true) -> void:
	_begin_wave(index, revive)
