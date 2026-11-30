class_name MarbleRacer
extends RigidBody3D

# RigidBody3D 弹珠：重力滚动 + 沿赛道切向的俯冲/刹车 + 横向转向 + 跳跃 + 加速带。
# 检查点/终点/出界由本脚本按赛道弧长 s 判定，保证 headless 与实机共用同一套规则。

signal checkpoint_passed(racer: MarbleRacer, index: int, split_time: float)
signal finished_race(racer: MarbleRacer, finish_time: float)
signal oob_reset(racer: MarbleRacer)
signal landed_hard(racer: MarbleRacer, speed: float)
signal hit_spark(racer: MarbleRacer, world_pos: Vector3)
signal boost_started(racer: MarbleRacer)

const RADIUS := 0.55
const TUCK_FORCE := 4.2
const THROTTLE_FORCE := 3.3
const BRAKE_FORCE := 8.5
const STEER_FORCE := 11.0
const AIR_STEER := 0.34
const MAX_LATERAL := 8.5
const LATERAL_DAMP := 6.0
const MAX_SPEED := 44.0
const JUMP_SPEED := 7.2
const BOOST_FORCE := 13.5
const DRAG_COEFF := 0.006
const WIND_FORCE := 7.4

var racer_index := 0
var racer_name := "你"
var is_player := false
var base_color := Color("ffc857")
var accent_color := Color("8c4a2f")
var track: RaceTrack
var race_ref: Node

var ai_driver: MarbleAI
var autopilot := false
var controls_enabled := false
var input_override: Dictionary = {}
var input_override_enabled := false
var request_jump_flag := false

var progress_s := 0.0
var checkpoint_index := 0
var splits: Array[float] = []
var finished := false
var finish_time := 0.0
var oob_count := 0
var rank := 1
var boost_timer := 0.0
var burst_timer := 0.0
var pad_cooldown := 0.0
var jump_cooldown := 0.0
var wind_strength := 0.0
var spark_cooldown := 0.0
var last_grounded := true
var last_height := RADIUS

var _query: Dictionary = {}
var _hint := -1
var _last_s := 0.0
var _respawn_s := 10.0
var _reset_cd := 0.0
var _air_time := 0.0
var _stuck_time := 0.0
var _was_grounded := true
var _prev_vertical := 0.0
var _steer_input := 0.0
var _throttle_input := 0.0
var _brake_input := 0.0

var _visual: MeshInstance3D
var _shadow: MeshInstance3D
var _shadow_mat: StandardMaterial3D
var _dust: CPUParticles3D
var _boost_fx: CPUParticles3D
var _marble_mat: ShaderMaterial

func setup(index: int, display_name: String, player: bool, track_ref: RaceTrack,
		race_node: Node, color: Color, accent: Color, start_s: float, start_u: float) -> void:
	racer_index = index
	racer_name = display_name
	is_player = player
	track = track_ref
	race_ref = race_node
	base_color = color
	accent_color = accent
	_respawn_s = start_s
	global_transform = track.spawn_transform(start_s, start_u)
	name = "Marble_%s" % display_name
	collision_layer = 2
	collision_mask = 1 | 2 | 4
	mass = 1.0
	gravity_scale = 1.0
	linear_damp = 0.02
	angular_damp = 0.04
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	can_sleep = false
	var pm := PhysicsMaterial.new()
	pm.friction = 0.78
	pm.bounce = 0.08
	physics_material_override = pm
	var shape := SphereShape3D.new()
	shape.radius = RADIUS
	var col := CollisionShape3D.new()
	col.shape = shape
	add_child(col)
	freeze = true
	visible = true
	add_to_group("marbles")

func _ready() -> void:
	_build_visual()
	_build_effects()
	_refresh_query()
	_last_s = progress_s
	body_entered.connect(_on_body_entered)

func _build_visual() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = RADIUS
	sphere.height = RADIUS * 2.0
	sphere.radial_segments = 24
	sphere.rings = 14
	_visual = MeshInstance3D.new()
	_visual.name = "Ball"
	_visual.mesh = sphere
	_marble_mat = ShaderMaterial.new()
	_marble_mat.shader = load("res://shaders/marble.gdshader")
	_marble_mat.set_shader_parameter("base_color", base_color)
	_marble_mat.set_shader_parameter("accent_color", accent_color)
	_marble_mat.set_shader_parameter("band_color", Color("ffd77a"))
	_marble_mat.set_shader_parameter("band_width", 0.045 if is_player else 0.0)
	_marble_mat.set_shader_parameter("swirl_strength", 0.74 if is_player else 0.62)
	_marble_mat.set_shader_parameter("gloss", 0.75)
	_visual.material_override = _marble_mat
	_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_visual)

	var quad := QuadMesh.new()
	quad.size = Vector2(1.7, 1.7)
	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.albedo_texture = TexKit.radial()
	_shadow_mat.albedo_color = Color(0.05, 0.02, 0.06, 0.52)
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = _shadow_mat
	_shadow = MeshInstance3D.new()
	_shadow.name = "SoftShadow"
	_shadow.mesh = quad
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)

func _particle_mesh() -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.5, 0.5)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = TexKit.radial()
	mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = mat
	return quad

func _build_effects() -> void:
	_dust = CPUParticles3D.new()
	_dust.name = "Dust"
	_dust.mesh = _particle_mesh()
	_dust.amount = 18
	_dust.lifetime = 0.55
	_dust.local_coords = false
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_dust.emission_sphere_radius = 0.35
	_dust.direction = Vector3(0, 1, 0)
	_dust.spread = 80.0
	_dust.initial_velocity_min = 0.6
	_dust.initial_velocity_max = 1.9
	_dust.gravity = Vector3(0, -1.4, 0)
	_dust.scale_amount_min = 0.35
	_dust.scale_amount_max = 0.95
	_dust.color = Color(0.80, 0.66, 0.46, 0.5)
	_dust.emitting = false
	add_child(_dust)

	_boost_fx = CPUParticles3D.new()
	_boost_fx.name = "BoostTrail"
	_boost_fx.mesh = _particle_mesh()
	_boost_fx.amount = 28
	_boost_fx.lifetime = 0.45
	_boost_fx.local_coords = false
	_boost_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_boost_fx.emission_sphere_radius = 0.42
	_boost_fx.direction = Vector3(0, 0.6, 0)
	_boost_fx.spread = 70.0
	_boost_fx.initial_velocity_min = 0.4
	_boost_fx.initial_velocity_max = 1.6
	_boost_fx.gravity = Vector3(0, -0.6, 0)
	_boost_fx.scale_amount_min = 0.22
	_boost_fx.scale_amount_max = 0.62
	_boost_fx.color = Color(1.0, 0.80, 0.34, 0.9)
	_boost_fx.emitting = false
	add_child(_boost_fx)

# ---------------------------------------------------------------- state

func refresh_query() -> void:
	_refresh_query()

func _refresh_query() -> void:
	if track == null:
		return
	if _hint < 0:
		_query = track.query(global_position, -1)
	else:
		_query = track.query(global_position, _hint)
	_hint = int(_query["idx"])
	progress_s = float(_query["s"])
	last_height = float(_query["h"])
	last_grounded = bool(_query["grounded"])

func get_query() -> Dictionary:
	return _query

func lateral_speed() -> float:
	if track == null or _hint < 0:
		return 0.0
	return linear_velocity.dot(track.rights[_hint])

func forward_speed() -> float:
	if track == null or _hint < 0:
		return 0.0
	return linear_velocity.dot(track.tangents[_hint])

func speed_kmh() -> float:
	return linear_velocity.length() * 3.6

func is_boosting() -> bool:
	return boost_timer > 0.0

func progress_fraction() -> float:
	if track == null:
		return 0.0
	return clampf(progress_s / maxf(track.finish_s, 1.0), 0.0, 1.0)

func start_burst(duration: float) -> void:
	burst_timer = maxf(burst_timer, duration)

func set_wind(strength: float) -> void:
	wind_strength = strength

func request_jump() -> void:
	request_jump_flag = true

func set_race_controls(enabled: bool) -> void:
	controls_enabled = enabled
	if not enabled:
		_steer_input = 0.0

func set_autopilot(enabled: bool) -> void:
	autopilot = enabled
	if enabled and ai_driver == null:
		ai_driver = MarbleAI.new()
		ai_driver.configure(racer_index, 1.0, 0.0, 20261130)
	elif enabled:
		ai_driver.skill = 1.0

func apply_boost(impulse: float, duration: float) -> void:
	if pad_cooldown > 0.0 or finished:
		return
	pad_cooldown = 1.6
	boost_timer = maxf(boost_timer, duration)
	var idx := _hint
	if idx >= 0 and idx < track.tangents.size():
		apply_central_impulse(track.tangents[idx] * impulse)
	boost_started.emit(self)

func reset_to_checkpoint(manual: bool) -> void:
	if finished:
		return
	var s := clampf(_respawn_s + 1.0, 0.0, track.finish_s - 2.0)
	var xf := track.spawn_transform(s, 0.0)
	global_transform = xf
	reset_physics_interpolation()
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_hint = track.nearest_index(xf.origin, -1)
	_refresh_query()
	_last_s = progress_s
	boost_timer = 0.0
	burst_timer = 0.0
	wind_strength = 0.0
	_reset_cd = 0.8
	_stuck_time = 0.0
	if not manual:
		oob_count += 1
	oob_reset.emit(self)

func freeze_for_start() -> void:
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	boost_timer = 0.0
	burst_timer = 0.0
	wind_strength = 0.0
	_refresh_query()

func launch() -> void:
	freeze = false
	var idx := _hint
	if idx >= 0:
		apply_central_impulse(track.tangents[idx] * 1.8)

func reset_progress_state() -> void:
	checkpoint_index = 0
	splits.clear()
	finished = false
	finish_time = 0.0
	oob_count = 0
	rank = 1
	_last_s = progress_s
	_respawn_s = progress_s
	_reset_cd = 1.0
	_stuck_time = 0.0
	boost_timer = 0.0
	burst_timer = 0.0
	pad_cooldown = 0.0
	jump_cooldown = 0.0
	wind_strength = 0.0
	spark_cooldown = 0.0

# ---------------------------------------------------------------- physics

func _physics_process(delta: float) -> void:
	if track == null:
		return
	boost_timer = maxf(boost_timer - delta, 0.0)
	burst_timer = maxf(burst_timer - delta, 0.0)
	pad_cooldown = maxf(pad_cooldown - delta, 0.0)
	jump_cooldown = maxf(jump_cooldown - delta, 0.0)
	spark_cooldown = maxf(spark_cooldown - delta, 0.0)
	_reset_cd = maxf(_reset_cd - delta, 0.0)
	_refresh_query()

	if freeze:
		_check_progress()
		return

	if not controls_enabled and not finished:
		return

	var idx := _hint
	if idx < 0:
		return
	var tangent := track.tangents[idx]
	var right := track.rights[idx]
	var up := track.ups[idx]
	var grounded := last_grounded
	var input := _gather_input(delta)
	var throttle: float = clampf(float(input.get("throttle", 0.0)), 0.0, 1.0)
	var brake: float = clampf(float(input.get("brake", 0.0)), 0.0, 1.0)
	var steer: float = clampf(float(input.get("steer", 0.0)), -1.0, 1.0)
	_steer_input = steer
	_throttle_input = throttle
	_brake_input = brake

	if not finished:
		var fwd_force := TUCK_FORCE + THROTTLE_FORCE * throttle
		if burst_timer > 0.0:
			fwd_force += 3.4
		if boost_timer > 0.0:
			fwd_force += BOOST_FORCE
		apply_central_force(tangent * fwd_force)
		if brake > 0.01:
			apply_central_force(-tangent * BRAKE_FORCE * brake)
		var steer_scale := 1.0 if grounded else AIR_STEER
		apply_central_force(right * steer * STEER_FORCE * steer_scale)
		if grounded:
			var lat := linear_velocity.dot(right)
			if absf(lat) > MAX_LATERAL:
				apply_central_force(-right * signf(lat) * (absf(lat) - MAX_LATERAL) * LATERAL_DAMP)
		if absf(wind_strength) > 0.01:
			apply_central_force(right * wind_strength)
		var speed := linear_velocity.length()
		if speed > 0.1:
			apply_central_force(-linear_velocity.normalized() * DRAG_COEFF * speed * speed)
		if speed > MAX_SPEED:
			linear_velocity = linear_velocity.normalized() * MAX_SPEED

		if (bool(input.get("jump", false)) or request_jump_flag) and grounded and jump_cooldown <= 0.0:
			apply_central_impulse(up * JUMP_SPEED + tangent * 0.8)
			jump_cooldown = 0.85
		request_jump_flag = false

		if grounded:
			_air_time = 0.0
		else:
			_air_time += delta

		if _was_grounded and not grounded:
			_was_grounded = false
		elif not _was_grounded and grounded:
			_was_grounded = true
			var vertical := absf(_prev_vertical)
			if _air_time > 0.15 and vertical > 1.5:
				landed_hard.emit(self, vertical)
		_prev_vertical = linear_velocity.y
		_check_progress()
		_check_oob()
		_check_stuck(delta)
	else:
		# 冲线后自然滑行，只保留少量阻尼。
		apply_central_force(-linear_velocity * 0.35)

func _gather_input(delta: float) -> Dictionary:
	if finished:
		return {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "jump": false}
	if autopilot and ai_driver != null:
		var elapsed: float = 0.0
		if race_ref != null and race_ref.has_method("get_race_time"):
			elapsed = float(race_ref.get_race_time())
		return ai_driver.update(self, track, elapsed)
	if is_player and not input_override_enabled:
		var steer := Input.get_axis("steer_left", "steer_right")
		var throttle := 1.0 if Input.is_action_pressed("accelerate") else 0.0
		var brake := 1.0 if Input.is_action_pressed("brake") else 0.0
		var jump := Input.is_action_just_pressed("jump")
		return {"steer": steer, "throttle": throttle, "brake": brake, "jump": jump}
	if input_override_enabled:
		return input_override.duplicate()
	return {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "jump": false}

func _check_progress() -> void:
	if track == null or finished:
		return
	var s := progress_s
	if s > _last_s + 0.001:
		for i in range(checkpoint_index, track.checkpoints.size()):
			var cp_s: float = track.checkpoints[i]
			if s >= cp_s and _last_s < cp_s:
				checkpoint_index = i + 1
				var split: float = 0.0
				if race_ref != null and race_ref.has_method("get_race_time"):
					split = float(race_ref.get_race_time())
				splits.append(split)
				_respawn_s = cp_s
				checkpoint_passed.emit(self, i, split)
		if s >= track.finish_s and _last_s < track.finish_s:
			finished = true
			if race_ref != null and race_ref.has_method("get_race_time"):
				finish_time = float(race_ref.get_race_time())
			boost_timer = 0.0
			burst_timer = 0.0
			wind_strength = 0.0
			finished_race.emit(self, finish_time)
	_last_s = s

func _check_oob() -> void:
	if finished or _reset_cd > 0.0:
		return
	var frame := track.frame_at(progress_s)
	var frame_pos: Vector3 = frame["pos"]
	var below := global_position.y < frame_pos.y - 16.0
	var side := absf(float(_query["u"])) > RaceTrack.HALF_W + 7.0
	var under := float(_query["h"]) < -8.0
	if below or side or under:
		reset_to_checkpoint(false)

func _check_stuck(delta: float) -> void:
	if finished:
		return
	if linear_velocity.length() < 1.4:
		_stuck_time += delta
		if _stuck_time > 4.0:
			var idx := _hint
			if idx >= 0:
				apply_central_impulse(track.tangents[idx] * 2.4)
			_stuck_time = 0.0
	else:
		_stuck_time = 0.0

# ---------------------------------------------------------------- visuals

func _process(_delta: float) -> void:
	if track == null:
		return
	_refresh_query()
	var idx := _hint
	if idx >= 0:
		var s := progress_s
		var u := float(_query["u"])
		var frame := track.frame_at(s)
		var right: Vector3 = frame["right"]
		var tangent: Vector3 = frame["tangent"]
		var up: Vector3 = frame["up"]
		var surface := track.point_at(s, u, 0.035)
		_shadow.global_transform = Transform3D(Basis(right, tangent, up), surface)
		var height := maxf(float(_query["h"]), 0.0)
		var scale := clampf(1.05 - (height - RADIUS) * 0.035, 0.55, 1.05)
		_shadow.scale = Vector3(scale, scale, scale)
		_shadow_mat.albedo_color = Color(0.05, 0.02, 0.06, clampf(0.55 - (height - RADIUS) * 0.05, 0.16, 0.55))
		var speed := linear_velocity.length()
		_dust.emitting = (last_grounded and speed > 6.0 and not freeze)
		_boost_fx.emitting = boost_timer > 0.0
	else:
		_shadow.global_transform = global_transform

func _on_body_entered(body: Node) -> void:
	if body == null or spark_cooldown > 0.0:
		return
	var other := body as MarbleRacer
	if other != null:
		var rel := (linear_velocity - other.linear_velocity).length()
		if rel > 4.0:
			spark_cooldown = 0.35
			hit_spark.emit(self, global_position)
	elif body.is_in_group("boulders"):
		if linear_velocity.length() > 5.0:
			spark_cooldown = 0.35
			hit_spark.emit(self, global_position)
