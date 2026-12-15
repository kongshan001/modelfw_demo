extends Node
## 铁穹无垠 · 无限地图机甲巡弋 — 主控：状态机 / 玩家移动 / 武器 / 敌机 FSM / 波次 / 相机 / 自动演示。
## 逻辑与渲染分离：扁平数组 + 对象池；advance(dt) 可直接被 smoke / 截图工具以固定步长驱动。

const STATE_TITLE := 0
const STATE_PLAYING := 1
const STATE_PAUSED := 2
const STATE_GAMEOVER := 3

const HOVER_BASE := 4.6
const SPEED_CRUISE := 16.0
const SPEED_BOOST := 32.0
const SPEED_DASH := 46.0
const ACCEL := 58.0
const BOOST_ENERGY_DRAIN := 20.0
const BOOST_ENERGY_REGEN := 14.0
const DASH_COST := 14.0
const DASH_TIME := 0.42
const DASH_CD := 1.6
const JUMP_TIME := 0.55
const JUMP_CD := 1.4
const JUMP_HEIGHT := 8.0
const DISPLAY_SPEED_FACTOR := 5.0

const E_CAP := 24
const E_DRONE := 0
const E_TURRET := 1
const E_MECH := 2
const ES_PATROL := 0
const ES_ALERT := 1
const ES_CHASE := 2
const ES_ATTACK := 3

const E_HP := [32.0, 70.0, 140.0]
const E_SPEED := [10.5, 0.0, 7.5]
const E_NOTICE := [48.0, 58.0, 58.0]
const E_ATTACK_RANGE := [26.0, 40.0, 34.0]
const E_FIRE_CD := [1.6, 2.1, 1.7]
const E_BULLET_SPEED := [24.0, 28.0, 30.0]
const E_BULLET_DMG := [8.0, 12.0, 14.0]
const E_HOVER := [7.0, 1.25, 4.0]
const E_RADIUS := [1.7, 2.3, 2.7]
const E_SCORE := [100, 150, 300]

const AREA_A := ["霜岭", "云脊", "翠岫", "苍岚", "流霞", "玄圃", "白露", "青冥", "铁崖", "浮光", "寒岬", "赤岩"]
const AREA_B := ["空台", "云渡", "石关", "风原", "星阙", "镜湖", "环门", "浮岛", "长川", "高垣"]

var mats: GameMats
var world: MechaWorld
var vfx: MechaVfx
var enemy_view: EnemyView
var mecha: MechaRig
var cam: Camera3D
var hud: MechaHud

var state: int = STATE_TITLE
var autoplay: bool = false
var debug_overlay: bool = false
var t: float = 0.0
var time_survived: float = 0.0
var gameover_t: float = 0.0

# 玩家
var spawn_pos: Vector3 = Vector3.ZERO
var player_pos: Vector3 = Vector3.ZERO
var player_vel: Vector3 = Vector3.ZERO
var player_yaw: float = 0.0
var player_speed: float = 0.0
var cam_yaw: float = 0.0
var cam_pitch: float = 0.22
var cam_pos_smooth: Vector3 = Vector3.ZERO
var cam_shake: float = 0.0
var _turn_rate: float = 0.0
var boost_cd: float = 0.0
var boost_t: float = 0.0
var boost_active: bool = false
var jump_t: float = 0.0
var jump_cd: float = 0.0
var _ghost_t: float = 0.0
var hp: float = 100.0
var shield: float = 60.0
var energy: float = 100.0
var shield_regen_delay: float = 0.0

# 武器
var heat: float = 0.0
var overheated: bool = false
var fire_cd: float = 0.0
var _fire_side: float = 1.0
var _firing_pose_t: float = 0.0
var ammo: int = 8
var missile_cd: float = 0.0
var missile_reload_t: float = 0.0
var shots_fired_total: int = 0
var missile_fired_total: int = 0
var explosions_total: int = 0
var hitstop_t: float = 0.0
var hit_marker_t: float = 0.0

# 输入
var in_move: Vector2 = Vector2.ZERO
var in_fire: bool = false
var in_boost: bool = false
var in_boost_edge: bool = false
var in_jump_edge: bool = false
var in_missile_edge: bool = false
var _prev_boost: bool = false
var _prev_jump: bool = false
var _prev_rmb: bool = false

# HUD 派生
var distance_m: float = 0.0
var display_speed: float = 0.0
var altitude_m: float = 3350.0
var bearing_deg: float = 0.0
var area_name: String = "霜岭·云渡"
var waypoint_name: String = "环门"
var waypoint_pos: Vector3 = Vector3.ZERO
var waypoint_dist: float = 0.0
var gates_visited: int = 0
var _gate_visited: Dictionary = {}
var banner_text: String = ""
var banner_sub: String = ""
var banner_t: float = 0.0
var damage_flash: float = 0.0
var crosshair_on_enemy: bool = false
var _aim_enemy_idx: int = -1
var _aim_point: Vector3 = Vector3.ZERO

# 波次
var wave: int = 0
var wave_state: int = 0
var wave_spawn_left: int = 0
var wave_clear_t: float = 0.0
var wave_queue: Array[int] = []
var wave_queue_pos: int = 0
var kills: int = 0
var score: int = 0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _last_area_chunk: Vector2i = Vector2i(999999, 999999)
var _stream_tick: int = 0
var _autoplay_boost_t: float = 0.0
var _autoplay_jump_t: float = 0.0
var _autoplay_dash_t: float = 0.0
var _autoplay_missile_t: float = 0.0

# 敌机扁平数组
var e_alive: PackedByteArray = PackedByteArray()
var e_type: PackedInt32Array = PackedInt32Array()
var e_pos: PackedVector3Array = PackedVector3Array()
var e_vel: PackedVector3Array = PackedVector3Array()
var e_yaw: PackedFloat32Array = PackedFloat32Array()
var e_hp: PackedFloat32Array = PackedFloat32Array()
var e_maxhp: PackedFloat32Array = PackedFloat32Array()
var e_state: PackedInt32Array = PackedInt32Array()
var e_state_t: PackedFloat32Array = PackedFloat32Array()
var e_cd: PackedFloat32Array = PackedFloat32Array()
var e_anchor: PackedVector3Array = PackedVector3Array()
var e_flash: PackedFloat32Array = PackedFloat32Array()
var e_phase: PackedFloat32Array = PackedFloat32Array()

# 调试相机（截图工具）
var debug_cam_override: bool = false
var debug_cam_pos: Vector3 = Vector3.ZERO
var debug_cam_look: Vector3 = Vector3.ZERO
var debug_cam_fov: float = 62.0


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for a in args:
		if a == "--autoplay":
			autoplay = true
	mats = GameMats.new()
	_setup_environment()
	cam = Camera3D.new()
	cam.name = "Camera"
	cam.fov = 62.0
	cam.near = 0.1
	cam.far = 700.0
	add_child(cam)
	cam.current = true
	world = MechaWorld.new()
	world.name = "World"
	add_child(world)
	world.setup(mats)
	vfx = MechaVfx.new()
	vfx.name = "Vfx"
	add_child(vfx)
	vfx.setup(mats)
	enemy_view = EnemyView.new()
	enemy_view.name = "EnemyView"
	add_child(enemy_view)
	enemy_view.setup(mats)
	mecha = MechaRig.new()
	mecha.name = "Mecha"
	add_child(mecha)
	mecha.setup(mats)
	_init_enemy_arrays()
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	hud = MechaHud.new()
	hud.name = "Hud"
	hud.game = self
	layer.add_child(hud)
	hud.position = Vector2.ZERO
	hud.size = Vector2(1280, 720)
	_pick_spawn()
	player_pos = spawn_pos
	player_yaw = 0.0
	cam_yaw = 0.0
	cam_pitch = 0.22
	world.prime_at(player_pos)
	world.update_cloud(player_pos)
	_last_area_chunk = world.chunk_of(player_pos)
	area_name = _area_name_for(_last_area_chunk)
	_update_waypoint()
	waypoint_dist = player_pos.distance_to(waypoint_pos)
	_init_cam_snap()
	_update_camera(0.016)
	_update_mecha_pose(0.016)
	mats.set_cam_pos(cam.global_position)
	state = STATE_TITLE
	_apply_mouse_mode()
	if autoplay:
		start_game()


func _setup_environment() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky: Sky = Sky.new()
	sky.sky_material = mats.sky
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8fb4dc")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_strength = 0.9
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	for lv in 7:
		env.set_glow_level(lv, 0.0)
	env.set_glow_level(1, 0.5)
	env.set_glow_level(2, 1.0)
	env.fog_enabled = false
	var we: WorldEnvironment = WorldEnvironment.new()
	we.name = "WorldEnv"
	we.environment = env
	add_child(we)
	# 保留规范光源（换机/驱动可复测）；本机 GL Compatibility 直射光无效，视觉来自 unshaded 自算光照。
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-48.0, -38.0, 0.0)
	sun.light_energy = 1.1
	add_child(sun)


func _init_enemy_arrays() -> void:
	e_alive.resize(E_CAP)
	e_type.resize(E_CAP)
	e_pos.resize(E_CAP)
	e_vel.resize(E_CAP)
	e_yaw.resize(E_CAP)
	e_hp.resize(E_CAP)
	e_maxhp.resize(E_CAP)
	e_state.resize(E_CAP)
	e_state_t.resize(E_CAP)
	e_cd.resize(E_CAP)
	e_anchor.resize(E_CAP)
	e_flash.resize(E_CAP)
	e_phase.resize(E_CAP)
	for i in E_CAP:
		e_alive[i] = 0


func _pick_spawn() -> void:
	var best: Vector2i = Vector2i.ZERO
	var found: bool = false
	for r in 3:
		if found:
			break
		for dz in range(-r, r + 1):
			if found:
				break
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				if MechaWorld.hash2i(dx, dz, 1) % 100 < 30:
					best = Vector2i(dx, dz)
					found = true
					break
	spawn_pos = Vector3(float(best.x) * MechaWorld.CHUNK_SIZE + 48.0, 0.0, float(best.y) * MechaWorld.CHUNK_SIZE + 48.0)
	spawn_pos.y = world.height_at(spawn_pos.x, spawn_pos.z) + HOVER_BASE


func _area_name_for(coord: Vector2i) -> String:
	var h: int = MechaWorld.hash2i(coord.x, coord.y, 91)
	var a: String = AREA_A[h % AREA_A.size()]
	var b: String = AREA_B[(h / 13) % AREA_B.size()]
	return "%s·%s" % [a, b]


func _apply_mouse_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if state == STATE_PLAYING and not autoplay:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# ---------------------------------------------------------------- 状态切换 / 输入

func start_game() -> void:
	_rng.seed = 20261215
	player_pos = spawn_pos
	player_vel = Vector3.ZERO
	player_speed = 0.0
	player_yaw = 0.0
	cam_yaw = 0.0
	cam_pitch = 0.22
	if not world.has_chunk(world.chunk_of(spawn_pos)) or world.live_count() < MechaWorld.POOL_SIZE:
		world.prime_at(spawn_pos)
	_last_area_chunk = Vector2i(999999, 999999)
	area_name = _area_name_for(world.chunk_of(player_pos))
	hp = 100.0
	shield = 60.0
	energy = 100.0
	heat = 0.0
	overheated = false
	ammo = 8
	fire_cd = 0.0
	missile_cd = 0.0
	missile_reload_t = 0.0
	boost_cd = 0.0
	boost_t = 0.0
	boost_active = false
	jump_t = 0.0
	jump_cd = 0.0
	shield_regen_delay = 0.0
	kills = 0
	score = 0
	wave = 0
	wave_state = 0
	wave_clear_t = 1.2
	wave_queue.clear()
	wave_queue_pos = 0
	wave_spawn_left = 0
	gates_visited = 0
	_gate_visited.clear()
	distance_m = 0.0
	time_survived = 0.0
	gameover_t = 0.0
	banner_t = 0.0
	damage_flash = 0.0
	hit_marker_t = 0.0
	hitstop_t = 0.0
	cam_shake = 0.0
	_turn_rate = 0.0
	crosshair_on_enemy = false
	_aim_enemy_idx = -1
	for i in E_CAP:
		e_alive[i] = 0
	vfx.reset()
	_autoplay_boost_t = 0.0
	_autoplay_jump_t = 0.0
	_autoplay_dash_t = 0.4
	_autoplay_missile_t = 0.8
	in_move = Vector2.ZERO
	in_fire = false
	in_boost = false
	in_boost_edge = false
	in_jump_edge = false
	in_missile_edge = false
	_prev_boost = false
	_prev_jump = false
	_prev_rmb = false
	state = STATE_PLAYING
	_init_cam_snap()
	_update_waypoint()
	waypoint_dist = player_pos.distance_to(waypoint_pos)
	_update_aim()
	_update_camera(0.016)
	_update_mecha_pose(0.016)
	_render_enemies()
	_apply_mouse_mode()


func _init_cam_snap() -> void:
	var dir: Vector3 = Vector3(sin(cam_yaw) * cos(cam_pitch), sin(cam_pitch), cos(cam_yaw) * cos(cam_pitch))
	cam_pos_smooth = player_pos + Vector3(0, 2.0, 0) + dir * 12.5


func pause_game() -> void:
	if state != STATE_PLAYING:
		return
	state = STATE_PAUSED
	_apply_mouse_mode()


func resume_game() -> void:
	if state != STATE_PAUSED:
		return
	state = STATE_PLAYING
	_apply_mouse_mode()


func goto_title() -> void:
	state = STATE_TITLE
	_apply_mouse_mode()


func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	if state == STATE_PLAYING and not autoplay:
		_poll_input()
	advance(dt)


func _poll_input() -> void:
	if state != STATE_PLAYING:
		in_move = Vector2.ZERO
		in_fire = false
		in_boost = false
		in_boost_edge = false
		in_jump_edge = false
		in_missile_edge = false
		_prev_boost = false
		_prev_jump = false
		_prev_rmb = false
		return
	var mx: float = 0.0
	var my: float = 0.0
	if Input.is_key_pressed(KEY_D):
		mx += 1.0
	if Input.is_key_pressed(KEY_A):
		mx -= 1.0
	if Input.is_key_pressed(KEY_W):
		my += 1.0
	if Input.is_key_pressed(KEY_S):
		my -= 1.0
	in_move = Vector2(mx, my)
	in_fire = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var b: bool = Input.is_key_pressed(KEY_SHIFT)
	in_boost = b
	in_boost_edge = b and not _prev_boost
	_prev_boost = b
	var sp: bool = Input.is_key_pressed(KEY_SPACE)
	in_jump_edge = sp and not _prev_jump
	_prev_jump = sp
	var rmb: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	in_missile_edge = rmb and not _prev_rmb
	_prev_rmb = rmb


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ek: InputEventKey = event
		if ek.pressed and not ek.echo:
			_handle_key(ek.keycode)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if state == STATE_TITLE or state == STATE_GAMEOVER:
				start_game()
	elif event is InputEventMouseMotion:
		if state == STATE_PLAYING and not autoplay:
			var mm: InputEventMouseMotion = event
			cam_yaw -= mm.relative.x * 0.0032
			cam_pitch = clampf(cam_pitch + mm.relative.y * 0.0028, -0.12, 0.85)


func _handle_key(keycode: int) -> void:
	if keycode == KEY_F3:
		debug_overlay = not debug_overlay
		return
	match state:
		STATE_TITLE:
			if keycode == KEY_ENTER or keycode == KEY_KP_ENTER or keycode == KEY_SPACE:
				start_game()
			elif keycode == KEY_Q or keycode == KEY_ESCAPE:
				get_tree().quit()
		STATE_PLAYING:
			if keycode == KEY_ESCAPE or keycode == KEY_P:
				pause_game()
			elif keycode == KEY_R:
				start_game()
		STATE_PAUSED:
			if keycode == KEY_ESCAPE or keycode == KEY_P:
				resume_game()
			elif keycode == KEY_R:
				start_game()
			elif keycode == KEY_Q:
				goto_title()
		STATE_GAMEOVER:
			if keycode == KEY_R or keycode == KEY_ENTER or keycode == KEY_KP_ENTER:
				start_game()
			elif keycode == KEY_ESCAPE:
				goto_title()


# ---------------------------------------------------------------- 主步进

func advance(dt: float) -> void:
	t += dt
	if state == STATE_TITLE:
		_update_title(dt)
	elif state == STATE_PLAYING:
		_update_playing(dt)
	elif state == STATE_GAMEOVER:
		gameover_t += dt
		_update_camera(dt)
		_update_mecha_pose(dt)
		vfx.update(dt)
		if autoplay and gameover_t > 2.2:
			start_game()
	mats.set_cam_pos(cam.global_position)
	world.update_cloud(player_pos)


func _update_title(dt: float) -> void:
	var gy: float = world.height_at(player_pos.x, player_pos.z) + HOVER_BASE
	player_pos.y = lerpf(player_pos.y, gy, clampf(dt * 3.0, 0.0, 1.0))
	player_speed = 0.0
	display_speed = 0.0
	altitude_m = 3270.0 + player_pos.y * 6.0
	bearing_deg = 0.0
	_update_camera(dt)
	_update_mecha_pose(dt)


func _update_playing(dt: float) -> void:
	time_survived += dt
	hit_marker_t = maxf(0.0, hit_marker_t - dt)
	banner_t = maxf(0.0, banner_t - dt)
	damage_flash = maxf(0.0, damage_flash - dt * 2.4)
	boost_cd = maxf(0.0, boost_cd - dt)
	jump_cd = maxf(0.0, jump_cd - dt)
	fire_cd = maxf(0.0, fire_cd - dt)
	missile_cd = maxf(0.0, missile_cd - dt)
	_firing_pose_t = maxf(0.0, _firing_pose_t - dt)
	if shield_regen_delay > 0.0:
		shield_regen_delay -= dt
	elif shield < 60.0:
		shield = minf(60.0, shield + 12.0 * dt)
	var sdt: float = dt
	if hitstop_t > 0.0:
		hitstop_t = maxf(0.0, hitstop_t - dt)
		sdt = dt * 0.08
	if autoplay:
		_update_autoplay(dt)
	_update_player(sdt)
	# 每 2 帧最多构建 1 个分块，避免连续 5 帧建块造成连环卡顿
	_stream_tick = (_stream_tick + 1) & 1
	if _stream_tick == 0:
		world.update_streaming(player_pos, 1)
	_update_area_and_waypoint(dt)
	_update_aim()
	_update_weapons(sdt)
	vfx.update(dt)
	_update_bullet_hits(sdt)
	_update_missiles(sdt)
	_update_enemy_bullets_hit()
	_update_enemies(sdt)
	_update_waves(sdt)
	_update_camera(dt)
	_update_mecha_pose(dt)
	_render_enemies()
	display_speed = player_speed * 3.6 * DISPLAY_SPEED_FACTOR
	altitude_m = 3270.0 + player_pos.y * 6.0
	var fh: Vector3 = Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
	bearing_deg = fposmod(rad_to_deg(atan2(fh.x, -fh.z)), 360.0)
	crosshair_on_enemy = _aim_enemy_idx >= 0 and e_alive[_aim_enemy_idx] == 1
	if hp <= 0.0:
		_game_over()


func _update_autoplay(dt: float) -> void:
	var target: int = _nearest_enemy(player_pos, 160.0)
	var has_t: bool = target >= 0
	in_move = Vector2.ZERO
	in_fire = false
	in_boost = false
	in_boost_edge = false
	in_jump_edge = false
	in_missile_edge = false
	_autoplay_boost_t -= dt
	_autoplay_jump_t -= dt
	_autoplay_dash_t -= dt
	_autoplay_missile_t -= dt
	if has_t:
		var ep: Vector3 = e_pos[target]
		var to: Vector3 = ep - (player_pos + Vector3(0, 1.2, 0))
		var dist: float = to.length()
		var yaw_des: float = atan2(-to.x, -to.z)
		var elev_des: float = clampf(-asin(clampf(to.normalized().y, -0.85, 0.85)), -0.1, 0.7)
		cam_yaw = lerp_angle(cam_yaw, yaw_des, clampf(dt * 4.5, 0.0, 1.0))
		cam_pitch = lerpf(cam_pitch, elev_des, clampf(dt * 4.5, 0.0, 1.0))
		var ang_err: float = absf(angle_difference(cam_yaw, yaw_des))
		if dist > 26.0:
			in_move = Vector2(0.35 * sin(t * 0.9), 1.0)
		elif dist < 12.0:
			in_move = Vector2(0.6 * sin(t * 0.7), -0.8)
		else:
			in_move = Vector2(sin(t * 0.7) * 0.9, 0.1)
		if ang_err < 0.22 and dist < 46.0 and not overheated and heat < 86.0:
			in_fire = true
		if dist > 36.0 and energy > 20.0:
			in_boost = true
		if _autoplay_dash_t <= 0.0 and energy > 30.0 and dist > 26.0:
			in_boost_edge = true
			_autoplay_dash_t = 3.6
		if _autoplay_missile_t <= 0.0 and ammo > 0 and dist < 55.0 and missile_cd <= 0.0 and ang_err < 0.5:
			in_missile_edge = true
			_autoplay_missile_t = 2.4
	else:
		var gate: Vector3 = world.nearest_gate(player_pos, 150.0)
		if gate.x < 1e8:
			var to_g: Vector3 = gate - player_pos
			if Vector2(to_g.x, to_g.z).length() > 16.0:
				var yaw_g: float = atan2(-to_g.x, -to_g.z)
				cam_yaw = lerp_angle(cam_yaw, yaw_g, clampf(dt * 0.9, 0.0, 1.0))
		else:
			cam_yaw += dt * 0.10 * sin(t * 0.35)
		cam_pitch = lerpf(cam_pitch, 0.24, clampf(dt * 1.5, 0.0, 1.0))
		in_move = Vector2(0.25 * sin(t * 0.5), 1.0)
		if energy > 40.0:
			in_boost = true
		if _autoplay_dash_t <= 0.0 and energy > 45.0 and _autoplay_boost_t <= 0.0:
			in_boost_edge = true
			_autoplay_dash_t = 3.2
			_autoplay_boost_t = 1.5
	if _autoplay_jump_t <= 0.0 and jump_cd <= 0.0:
		in_jump_edge = true
		_autoplay_jump_t = 3.8


func _update_player(sdt: float) -> void:
	if in_boost_edge and boost_cd <= 0.0 and energy >= DASH_COST:
		boost_t = DASH_TIME
		boost_cd = DASH_CD
		energy -= DASH_COST
		_ghost_t = 0.0
		vfx.burst(player_pos, 7, Color(0.5, 0.88, 1.0), 6.0, 0.3, 0.25, 0.0)
	in_boost_edge = false
	if in_jump_edge and jump_cd <= 0.0:
		jump_t = JUMP_TIME
		jump_cd = JUMP_CD
		energy = maxf(0.0, energy - 5.0)
		vfx.burst(player_pos + Vector3(0, -1.5, 0), 8, Color(0.55, 0.85, 1.0), 5.0, 0.35, 0.3, 4.0)
	in_jump_edge = false
	var dashing: bool = boost_t > 0.0
	var want_boost: bool = in_boost and energy > 0.5
	boost_active = want_boost or dashing
	if boost_t > 0.0:
		boost_t = maxf(0.0, boost_t - sdt)
		energy = maxf(0.0, energy - 8.0 * sdt)
	elif want_boost:
		energy = maxf(0.0, energy - BOOST_ENERGY_DRAIN * sdt)
	else:
		energy = minf(100.0, energy + BOOST_ENERGY_REGEN * sdt)
	if energy <= 0.0:
		boost_active = false
	var fwd_h: Vector3 = Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
	var right_h: Vector3 = Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
	var wish: Vector3 = right_h * in_move.x + fwd_h * in_move.y
	var wish_len: float = minf(1.0, wish.length())
	if wish_len > 0.001:
		wish = wish.normalized()
	var top_speed: float = SPEED_CRUISE
	if dashing:
		top_speed = SPEED_DASH
	elif boost_active:
		top_speed = SPEED_BOOST
	var target_vel: Vector3 = wish * top_speed * wish_len
	if dashing and wish_len < 0.001:
		target_vel = Vector3(-sin(player_yaw), 0.0, -cos(player_yaw)) * SPEED_DASH
	player_vel = player_vel.move_toward(target_vel, ACCEL * sdt * (2.2 if dashing else 1.0))
	player_pos.x += player_vel.x * sdt
	player_pos.z += player_vel.z * sdt
	player_speed = Vector3(player_vel.x, 0.0, player_vel.z).length()
	distance_m += player_speed * sdt
	var desired_yaw: float = player_yaw
	if wish_len > 0.05:
		desired_yaw = atan2(-wish.x, -wish.z)
	elif dashing:
		desired_yaw = atan2(-player_vel.x, -player_vel.z) if player_speed > 0.1 else player_yaw
	else:
		desired_yaw = cam_yaw
	var new_yaw: float = lerp_angle(player_yaw, desired_yaw, clampf(sdt * 7.0, 0.0, 1.0))
	var dyaw: float = angle_difference(player_yaw, new_yaw)
	_turn_rate = lerpf(_turn_rate, dyaw / maxf(sdt, 0.001), clampf(sdt * 10.0, 0.0, 1.0))
	player_yaw = new_yaw
	var jump_extra: float = 0.0
	if jump_t > 0.0:
		jump_t = maxf(0.0, jump_t - sdt)
		var jf: float = 1.0 - jump_t / JUMP_TIME
		jump_extra = sin(jf * PI) * JUMP_HEIGHT
	var ground: float = world.height_at(player_pos.x, player_pos.z)
	var target_y: float = ground + HOVER_BASE + jump_extra
	if absf(player_pos.y - target_y) > 30.0:
		player_pos.y = target_y
	else:
		player_pos.y = lerpf(player_pos.y, target_y, clampf(sdt * 10.0, 0.0, 1.0))
	if dashing:
		_ghost_t -= sdt
		if _ghost_t <= 0.0:
			_ghost_t = 0.09
			vfx.spawn_ghost(Transform3D(Basis(Vector3.UP, player_yaw), player_pos))
		vfx.spawn_particle(player_pos + Vector3(0, 0.4, 0), -player_vel.normalized() * 4.0 + Vector3(0, 0.5, 0), 0.28, 0.32, Color(0.45, 0.85, 1.0), 0.0)
	elif boost_active and int(t * 30.0) % 2 == 0:
		vfx.spawn_particle(player_pos + Vector3(0, -0.4, 0.6), -player_vel * 0.08, 0.25, 0.26, Color(0.4, 0.75, 1.0), 0.0)


func _update_aim() -> void:
	var fwd: Vector3 = _cam_forward()
	var cpos: Vector3 = cam_pos_smooth
	var best_d: float = 0.982
	var best_i: int = -1
	for i in E_CAP:
		if e_alive[i] == 0:
			continue
		var v: Vector3 = e_pos[i] - cpos
		var l: float = v.length()
		if l > 150.0 or l < 1.0:
			continue
		var d: float = v.dot(fwd) / l
		if d > best_d:
			best_d = d
			best_i = i
	_aim_enemy_idx = best_i
	if best_i >= 0:
		# 双炮收敛到准星锁定的敌机中心
		_aim_point = e_pos[best_i]
	else:
		_aim_point = cpos + fwd * 120.0


func _update_weapons(sdt: float) -> void:
	var fired: bool = false
	var auto_tgt: int = -1
	if autoplay:
		auto_tgt = _nearest_enemy(player_pos, 160.0)
	if in_fire and not overheated and fire_cd <= 0.0:
		fire_cd = 0.085
		_fire_side = -_fire_side
		var muzzle: Vector3 = mecha.muzzle_pos(_fire_side)
		var aim_target: Vector3
		if autoplay and auto_tgt >= 0:
			aim_target = e_pos[auto_tgt]
		else:
			aim_target = _aim_point
		var dir: Vector3 = aim_target - muzzle
		if dir.length_squared() < 0.25:
			dir = _cam_forward()
		dir = dir.normalized()
		vfx.spawn_player_bullet(muzzle, dir * 115.0)
		shots_fired_total += 1
		heat = minf(100.0, heat + 4.6)
		_firing_pose_t = 0.09
		fired = true
		if heat >= 100.0 and not overheated:
			overheated = true
			_banner("机炮过热", "冷却至 35 以下才能再次开火", 1.3)
		if (shots_fired_total & 1) == 0:
			vfx.spawn_particle(muzzle, dir * 6.0 + Vector3(0, 0.4, 0), 0.12, 0.18, Color(0.55, 0.9, 1.0), 0.0)
	if not fired:
		if overheated:
			heat = maxf(0.0, heat - 16.0 * sdt)
			if heat <= 35.0:
				overheated = false
		else:
			heat = maxf(0.0, heat - 26.0 * sdt)
	if in_missile_edge:
		if missile_cd <= 0.0 and ammo > 0:
			var ti: int = _nearest_enemy(player_pos, 95.0)
			var mdir: Vector3 = _cam_forward()
			var fwd_p: Vector3 = Vector3(-sin(player_yaw), 0.0, -cos(player_yaw))
			var mpos: Vector3 = player_pos + Vector3(0, -0.8, 0) + fwd_p * 1.0
			vfx.spawn_missile(mpos, mdir * 36.0, ti)
			ammo -= 1
			missile_cd = 0.85
			missile_reload_t = 2.4
			missile_fired_total += 1
			heat = minf(100.0, heat + 6.0)
		in_missile_edge = false
	if ammo < 8:
		missile_reload_t -= sdt
		if missile_reload_t <= 0.0:
			ammo += 1
			missile_reload_t = 2.4


func _update_bullet_hits(sdt: float) -> void:
	for i in MechaVfx.PB_CAP:
		if vfx.pb_alive[i] == 0:
			continue
		var b: Vector3 = vfx.pb_pos[i]
		var a: Vector3 = b - vfx.pb_vel[i] * sdt
		var ab: Vector3 = b - a
		var ab_len2: float = maxf(ab.length_squared(), 0.0001)
		for j in E_CAP:
			if e_alive[j] == 0:
				continue
			var r: float = float(E_RADIUS[e_type[j]]) + 0.35
			var ep: Vector3 = e_pos[j]
			var tpar: float = clampf((ep - a).dot(ab) / ab_len2, 0.0, 1.0)
			var closest: Vector3 = a + ab * tpar
			if closest.distance_squared_to(ep) <= r * r:
				vfx.kill_player_bullet(i)
				_damage_enemy(j, 7.0, closest, false)
				break


func _update_missiles(sdt: float) -> void:
	for i in MechaVfx.MS_CAP:
		if vfx.ms_alive[i] == 0:
			continue
		vfx.ms_life[i] -= sdt
		var p: Vector3 = vfx.ms_pos[i]
		var vel: Vector3 = vfx.ms_vel[i]
		var sp: float = maxf(vel.length(), 0.001)
		var dir: Vector3 = vel / sp
		var tgt: int = vfx.ms_target[i]
		if tgt >= 0 and tgt < E_CAP and e_alive[tgt] == 1:
			var want: Vector3 = (e_pos[tgt] - p).normalized()
			dir = (dir + want * (4.2 * sdt)).normalized()
		sp = minf(sp + 55.0 * sdt, 72.0)
		vel = dir * sp
		p += vel * sdt
		vfx.ms_pos[i] = p
		vfx.ms_vel[i] = vel
		if int(t * 40.0 + float(i) * 7.0) % 2 == 0:
			vfx.spawn_particle(p - dir * 0.8, -dir * 3.0 + Vector3(0, 0.3, 0), 0.3, 0.22, Color(1.0, 0.72, 0.35), 0.0)
		var hit: bool = false
		for j in E_CAP:
			if e_alive[j] == 0:
				continue
			var r: float = float(E_RADIUS[e_type[j]]) + 0.6
			if p.distance_squared_to(e_pos[j]) <= r * r:
				hit = true
				break
		if hit or vfx.ms_life[i] <= 0.0:
			_explode_missile(i, p)


func _explode_missile(i: int, pos: Vector3) -> void:
	vfx.kill_missile(i)
	explosions_total += 1
	var radius: float = 7.5
	for j in E_CAP:
		if e_alive[j] == 0:
			continue
		if e_pos[j].distance_to(pos) <= radius + float(E_RADIUS[e_type[j]]):
			_damage_enemy(j, 45.0, e_pos[j], true)
	vfx.burst(pos, 26, Color(1.0, 0.62, 0.22), 18.0, 0.75, 0.5, 6.0)
	vfx.burst(pos, 14, Color(0.75, 0.95, 1.0), 12.0, 0.55, 0.4, 2.0)
	vfx.spawn_particle(pos, Vector3.ZERO, 0.18, 2.0, Color(1.0, 0.88, 0.6), 0.0)
	cam_shake = minf(1.2, cam_shake + 0.7)
	hitstop_t = 0.05


func _damage_enemy(j: int, dmg: float, hit_pos: Vector3, from_missile: bool) -> void:
	if e_alive[j] == 0:
		return
	e_hp[j] -= dmg
	e_flash[j] = 1.0
	var dcol: Color = Color(1.0, 0.78, 0.45) if from_missile else Color(0.65, 0.95, 1.0)
	vfx.spawn_damage(hit_pos + Vector3(0, 0.6, 0), int(round(dmg)), dcol)
	if not from_missile:
		hitstop_t = 0.035
		hit_marker_t = 0.14
		vfx.burst(hit_pos, 4, Color(0.75, 0.92, 1.0), 8.0, 0.25, 0.16, 3.0)
	if e_hp[j] <= 0.0:
		_kill_enemy(j, hit_pos)


func _kill_enemy(j: int, pos: Vector3) -> void:
	var et: int = e_type[j]
	e_alive[j] = 0
	kills += 1
	var sc: int = int(E_SCORE[et])
	score += sc
	explosions_total += 1
	vfx.burst(pos, 18, Color(1.0, 0.7, 0.28), 15.0, 0.65, 0.42, 7.0)
	vfx.burst(pos, 12, Color(0.55, 0.9, 1.0), 11.0, 0.55, 0.36, 3.0)
	vfx.spawn_particle(pos, Vector3.ZERO, 0.15, 1.5, Color(1.0, 0.92, 0.75), 0.0)
	vfx.spawn_damage(pos + Vector3(0, 1.4, 0), sc, Color(1.0, 0.85, 0.5))
	cam_shake = minf(1.0, cam_shake + 0.35)
	hitstop_t = 0.06


func _update_enemy_bullets_hit() -> void:
	var c: Vector3 = player_pos + Vector3(0, -0.3, 0)
	for i in MechaVfx.EB_CAP:
		if vfx.eb_alive[i] == 0:
			continue
		var p: Vector3 = vfx.eb_pos[i]
		if p.distance_squared_to(c) <= 2.2 * 2.2:
			var dmg: float = vfx.eb_dmg[i]
			vfx.kill_enemy_bullet(i)
			_damage_player(dmg)
			vfx.burst(p, 6, Color(1.0, 0.55, 0.3), 7.0, 0.25, 0.2, 2.0)


func _damage_player(dmg: float) -> void:
	if state != STATE_PLAYING:
		return
	var d: float = dmg
	if shield > 0.0:
		var ab: float = minf(shield, d)
		shield -= ab
		d -= ab
	if d > 0.0:
		hp -= d
	shield_regen_delay = 3.5
	damage_flash = 1.0
	cam_shake = minf(1.2, cam_shake + 0.45)
	vfx.spawn_damage(player_pos + Vector3(0, 1.8, 0), int(round(dmg)), Color(1.0, 0.45, 0.35))


func _update_enemies(dt: float) -> void:
	for i in E_CAP:
		if e_alive[i] == 0:
			continue
		var et: int = e_type[i]
		var pos: Vector3 = e_pos[i]
		e_flash[i] = maxf(0.0, e_flash[i] - dt * 5.0)
		e_phase[i] += dt
		var to_p: Vector3 = player_pos - pos
		var dist: float = to_p.length()
		var st: int = e_state[i]
		e_state_t[i] -= dt
		e_cd[i] -= dt
		var yaw_to: float = atan2(-to_p.x, -to_p.z)
		var move: Vector3 = Vector3.ZERO
		var spd: float = float(E_SPEED[et])
		if st == ES_PATROL:
			if dist < float(E_NOTICE[et]):
				st = ES_ALERT
				e_state_t[i] = 0.45
			elif et != E_TURRET:
				var wa: float = e_phase[i] * 0.5 + float(i) * 1.3
				var tgt: Vector3 = e_anchor[i] + Vector3(cos(wa) * 7.0, 0.0, sin(wa) * 7.0)
				var dirp: Vector3 = tgt - pos
				dirp.y = 0.0
				if dirp.length() > 0.6:
					move = dirp.normalized() * spd * 0.55
					yaw_to = atan2(-move.x, -move.z)
				else:
					yaw_to = e_yaw[i]
		if st == ES_ALERT:
			yaw_to = atan2(-to_p.x, -to_p.z)
			if e_state_t[i] <= 0.0:
				st = ES_CHASE
				e_state_t[i] = 0.2
		if st == ES_CHASE:
			yaw_to = atan2(-to_p.x, -to_p.z)
			var pref: float = 16.0 if et == E_DRONE else (18.0 if et == E_MECH else 0.0)
			if et != E_TURRET and dist > pref:
				var dv: Vector3 = Vector3(to_p.x, 0.0, to_p.z)
				if dv.length() > 0.01:
					move = dv.normalized() * spd
			if dist < float(E_ATTACK_RANGE[et]) and e_state_t[i] <= 0.0:
				st = ES_ATTACK
				if e_cd[i] < 0.35:
					e_cd[i] = 0.35
		if st == ES_ATTACK:
			yaw_to = atan2(-to_p.x, -to_p.z)
			if et != E_TURRET:
				var pref2: float = 14.0 if et == E_DRONE else 17.0
				var rad: Vector3 = Vector3(to_p.x, 0.0, to_p.z)
				if rad.length() > 0.01:
					var nrm: Vector3 = rad.normalized()
					var tang: Vector3 = Vector3(-nrm.z, 0.0, nrm.x)
					var radial: float = (dist - pref2) * 0.6
					var orbit: float = (0.7 if et == E_DRONE else 0.35) * (1.0 if (i % 2) == 0 else -1.0)
					move = (nrm * clampf(radial, -1.0, 1.0) + tang * orbit) * spd * 0.8
			if e_cd[i] <= 0.0:
				e_cd[i] = float(E_FIRE_CD[et])
				var aim: Vector3 = player_pos + Vector3(0, -0.3, 0) - pos
				aim = aim.normalized()
				aim = (aim + Vector3(_rng.randf_range(-0.035, 0.035), _rng.randf_range(-0.02, 0.02), _rng.randf_range(-0.035, 0.035))).normalized()
				vfx.spawn_enemy_bullet(pos + aim * (float(E_RADIUS[et]) * 0.8), aim * float(E_BULLET_SPEED[et]), float(E_BULLET_DMG[et]), 4.5)
			if dist > float(E_ATTACK_RANGE[et]) * 1.3:
				st = ES_CHASE
		e_state[i] = st
		if move.length_squared() > 0.0001:
			pos += move * dt
		var gy: float = world.height_at(pos.x, pos.z) + float(E_HOVER[et])
		if et == E_TURRET:
			pos.y = gy
		else:
			pos.y = lerpf(pos.y, gy + sin(e_phase[i] * 2.0 + float(i)) * 0.35, clampf(dt * 4.0, 0.0, 1.0))
		e_pos[i] = pos
		e_yaw[i] = lerp_angle(e_yaw[i], yaw_to, clampf(dt * 5.0, 0.0, 1.0))


func _render_enemies() -> void:
	enemy_view.begin()
	for i in E_CAP:
		if e_alive[i] == 0:
			continue
		var et: int = e_type[i]
		if et == E_DRONE:
			var b: Basis = Basis(Vector3.UP, e_yaw[i]) * Basis(Vector3.RIGHT, -0.12)
			enemy_view.add_drone(Transform3D(b, e_pos[i]), e_flash[i])
		elif et == E_TURRET:
			enemy_view.add_turret(Transform3D(Basis(Vector3.UP, e_yaw[i]), e_pos[i]), e_flash[i])
		else:
			enemy_view.add_mech(Transform3D(Basis(Vector3.UP, e_yaw[i]), e_pos[i]), e_flash[i])
	enemy_view.end()


func _update_waves(dt: float) -> void:
	if wave_state == 0:
		wave_clear_t -= dt
		if wave_clear_t <= 0.0:
			_start_wave(wave + 1)
	elif wave_state == 1:
		if wave_spawn_left > 0:
			wave_clear_t -= dt
			if wave_clear_t <= 0.0:
				wave_clear_t = 0.55
				_spawn_from_queue()
		if wave_spawn_left <= 0 and alive_enemy_count() == 0:
			wave_state = 0
			wave_clear_t = 2.0
			_banner("空域肃清", "第 %d 波即将来袭" % (wave + 1), 1.6)
			score += 25


func _start_wave(n: int) -> void:
	wave = n
	wave_queue.clear()
	var total: int = mini(4 + n, 10)
	var turrets: int = 0
	var mechs: int = 0
	if n >= 2:
		turrets = mini(1 + (n - 2) / 2, 3)
	if n >= 3:
		mechs = mini(1 + (n - 3) / 3, 2)
	var drones: int = maxi(1, total - turrets - mechs)
	for i in drones:
		wave_queue.append(E_DRONE)
	for i in turrets:
		wave_queue.append(E_TURRET)
	for i in mechs:
		wave_queue.append(E_MECH)
	wave_queue_pos = 0
	wave_spawn_left = wave_queue.size()
	wave_state = 1
	wave_clear_t = 0.2
	var sub: String = "无人机 ×%d" % drones
	if turrets > 0:
		sub += " · 炮塔 ×%d" % turrets
	if mechs > 0:
		sub += " · 敌机甲 ×%d" % mechs
	_banner("第 %d 波 来袭" % wave, sub, 1.8)


func _spawn_from_queue() -> void:
	if wave_queue_pos >= wave_queue.size():
		return
	var et: int = wave_queue[wave_queue_pos]
	wave_queue_pos += 1
	wave_spawn_left -= 1
	var ang: float = _rng.randf() * TAU
	var rad: float = 30.0 + _rng.randf() * 14.0
	var sx: float = player_pos.x + cos(ang) * rad
	var sz: float = player_pos.z + sin(ang) * rad
	var sy: float = world.height_at(sx, sz) + float(E_HOVER[et])
	spawn_enemy_at(et, Vector3(sx, sy, sz))


func spawn_enemy_at(et: int, pos: Vector3) -> int:
	for i in E_CAP:
		if e_alive[i] == 0:
			e_alive[i] = 1
			e_type[i] = et
			e_pos[i] = pos
			e_vel[i] = Vector3.ZERO
			e_yaw[i] = _rng.randf_range(-PI, PI)
			e_maxhp[i] = float(E_HP[et])
			e_hp[i] = float(E_HP[et])
			e_state[i] = ES_PATROL
			e_state_t[i] = 0.0
			e_cd[i] = float(E_FIRE_CD[et]) * _rng.randf_range(0.5, 1.0)
			e_anchor[i] = pos
			e_flash[i] = 0.0
			e_phase[i] = _rng.randf_range(0.0, TAU)
			return i
	return -1


func alive_enemy_count() -> int:
	var c: int = 0
	for i in E_CAP:
		if e_alive[i] == 1:
			c += 1
	return c


func _update_area_and_waypoint(_dt: float) -> void:
	var cc: Vector2i = world.chunk_of(player_pos)
	if cc != _last_area_chunk:
		_last_area_chunk = cc
		area_name = _area_name_for(cc)
	_update_waypoint()
	var g: Vector3 = world.nearest_gate(player_pos, 14.0)
	if g.x < 1e8:
		var key: Vector3i = Vector3i(roundi(g.x), roundi(g.y), roundi(g.z))
		if not _gate_visited.has(key):
			_gate_visited[key] = true
			gates_visited += 1
			score += 50
			_banner("环门激活 +50", "已记录第 %d 座环门" % gates_visited, 1.5)
			vfx.burst(g + Vector3(0, 4.0, 0), 18, Color(0.55, 0.9, 1.0), 12.0, 0.7, 0.35, 1.0)
	waypoint_dist = player_pos.distance_to(waypoint_pos)


func _update_waypoint() -> void:
	var g: Vector3 = world.nearest_gate(player_pos, 100000.0)
	if g.x < 1e8:
		waypoint_pos = g
		waypoint_name = "环门 · " + _area_name_for(world.chunk_of(g))
	else:
		var fh: Vector3 = Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
		waypoint_pos = player_pos + fh * 192.0
		waypoint_name = "空域信标"


func _banner(text: String, sub: String, dur: float) -> void:
	banner_text = text
	banner_sub = sub
	banner_t = dur


func _game_over() -> void:
	state = STATE_GAMEOVER
	gameover_t = 0.0
	hp = 0.0
	vfx.burst(player_pos, 30, Color(1.0, 0.65, 0.3), 16.0, 0.9, 0.5, 6.0)
	vfx.burst(player_pos, 16, Color(0.55, 0.88, 1.0), 10.0, 0.8, 0.4, 2.0)
	cam_shake = 1.2
	_apply_mouse_mode()


func _cam_forward() -> Vector3:
	var cp: float = cos(cam_pitch)
	return Vector3(-sin(cam_yaw) * cp, -sin(cam_pitch), -cos(cam_yaw) * cp)


func minimap_blip_count() -> int:
	var c: int = world.gate_list.size() + world.crystal_list.size()
	for i in E_CAP:
		if e_alive[i] == 1:
			c += 1
	return c


func _nearest_enemy(from: Vector3, max_dist: float) -> int:
	var best: int = -1
	var bd: float = max_dist * max_dist
	for i in E_CAP:
		if e_alive[i] == 0:
			continue
		var d: float = e_pos[i].distance_squared_to(from)
		if d < bd:
			bd = d
			best = i
	return best


func _update_camera(dt: float) -> void:
	if debug_cam_override:
		cam.fov = debug_cam_fov
		cam.global_position = debug_cam_pos
		cam.look_at(debug_cam_look, Vector3.UP)
		return
	cam.fov = 62.0
	if state == STATE_TITLE:
		var yaw_t: float = t * 0.12 + 0.95
		var dir_t: Vector3 = Vector3(sin(yaw_t) * cos(0.17), sin(0.17), cos(yaw_t) * cos(0.17))
		var tgt_t: Vector3 = player_pos + Vector3(0, 0.9, 0)
		var desired_t: Vector3 = tgt_t + dir_t * 11.0
		cam_pos_smooth = cam_pos_smooth.lerp(desired_t, clampf(dt * 3.5, 0.0, 1.0))
		cam.global_position = cam_pos_smooth
		cam.look_at(tgt_t, Vector3.UP)
		return
	var dir: Vector3 = Vector3(sin(cam_yaw) * cos(cam_pitch), sin(cam_pitch), cos(cam_yaw) * cos(cam_pitch))
	var tgt: Vector3 = player_pos + Vector3(0, 2.0, 0)
	var desired: Vector3 = tgt + dir * 12.5
	cam_pos_smooth = cam_pos_smooth.lerp(desired, clampf(dt * 9.0, 0.0, 1.0))
	var shake_off: Vector3 = Vector3.ZERO
	if cam_shake > 0.01:
		shake_off = Vector3(sin(t * 61.0), cos(t * 53.0), sin(t * 47.0)) * (cam_shake * 0.35)
		cam_shake = maxf(0.0, cam_shake - dt * 2.2)
	cam.global_position = cam_pos_smooth + shake_off
	var look: Vector3 = tgt + (-dir) * 5.0
	cam.look_at(look, Vector3.UP)


func _update_mecha_pose(dt: float) -> void:
	if mecha == null:
		return
	mecha.position = player_pos
	mecha.rotation.y = player_yaw
	var speed_frac: float = clampf(player_speed / SPEED_BOOST, 0.0, 1.4)
	var boost_frac: float = 1.0 if (boost_active or boost_t > 0.0) else 0.0
	var moving: float = clampf(player_speed / SPEED_CRUISE, 0.0, 1.0)
	var jump_frac: float = clampf(jump_t / JUMP_TIME, 0.0, 1.0)
	mecha.update_pose(dt, t, speed_frac, boost_frac, _turn_rate, _firing_pose_t > 0.0, moving, jump_frac)


# ---------------------------------------------------------------- 调试/截图辅助

func debug_clear_enemies() -> void:
	for i in E_CAP:
		e_alive[i] = 0


func debug_spawn_enemy(et: int, offset: Vector3) -> int:
	var p: Vector3 = player_pos + offset
	p.y = world.height_at(p.x, p.z) + float(E_HOVER[et])
	return spawn_enemy_at(et, p)


func debug_photo_cam(pos: Vector3, look: Vector3, fov: float = 58.0) -> void:
	debug_cam_override = true
	debug_cam_pos = pos
	debug_cam_look = look
	debug_cam_fov = fov


func debug_clear_cam() -> void:
	debug_cam_override = false


func debug_force_game_over() -> void:
	hp = 0.0
	_game_over()
