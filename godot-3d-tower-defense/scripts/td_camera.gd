class_name TDCameraRig
extends Node3D

# 斜俯视战术相机：固定俯角、可小幅旋转、拖拽平移、滚轮缩放、受击轻震。
# 结构参考仓库内 godot-island-defense/scripts/camera_rig.gd（正交版），本作为透视版重写。

var camera: Camera3D
var pivot: Vector3 = Vector3(0, 0.6, 0)
var target_pivot: Vector3 = Vector3(0, 0.6, 0)
var base_yaw := -4.0
var yaw_deg := -4.0
var target_yaw := -4.0
var pitch_deg := 52.0
var distance := 51.0
var target_distance := 51.0
var min_distance := 34.0
var max_distance := 68.0
var pan_x := 15.0
var pan_z := 12.0
var _shake := 0.0
var _shake_time := 0.0
var _shake_rng := RandomNumberGenerator.new()


func _ready() -> void:
	_shake_rng.seed = 20261130
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 36.0
	camera.near = 0.5
	camera.far = 220.0
	camera.current = true
	add_child(camera)
	_apply()


func set_camera(pivot_pos: Vector3, zoom_value: float, yaw_value: float = -4.0) -> void:
	pivot = Vector3(pivot_pos.x, maxf(0.0, pivot_pos.y), pivot_pos.z)
	target_pivot = pivot
	distance = clampf(zoom_value, min_distance, max_distance)
	target_distance = distance
	base_yaw = yaw_value
	yaw_deg = yaw_value
	target_yaw = yaw_value
	_apply()


func pan_pixels(relative: Vector2) -> void:
	var basis := camera.global_transform.basis
	var right := Vector3(basis.x.x, 0.0, basis.x.z).normalized()
	var forward := Vector3(-basis.z.x, 0.0, -basis.z.z).normalized()
	var scale := distance / 720.0 * 0.95
	target_pivot += (-right * relative.x - forward * relative.y) * scale
	_clamp_pivot()


func pan_axis(input_vector: Vector2, dt: float) -> void:
	if input_vector.length_squared() < 0.001:
		return
	var basis := camera.global_transform.basis
	var right := Vector3(basis.x.x, 0.0, basis.x.z).normalized()
	var forward := Vector3(-basis.z.x, 0.0, -basis.z.z).normalized()
	target_pivot += (right * input_vector.x + forward * input_vector.y) * distance * 0.32 * dt
	_clamp_pivot()


func _clamp_pivot() -> void:
	target_pivot.x = clampf(target_pivot.x, -pan_x, pan_x)
	target_pivot.z = clampf(target_pivot.z, -pan_z, pan_z)
	target_pivot.y = 0.6


func zoom_step(steps: float) -> void:
	target_distance = clampf(target_distance * pow(0.9, steps), min_distance, max_distance)


func rotate_by(deg: float) -> void:
	target_yaw = clampf(target_yaw + deg, base_yaw - 13.0, base_yaw + 13.0)


func reset_yaw() -> void:
	target_yaw = base_yaw


func shake(amount: float = 0.16) -> void:
	_shake = maxf(_shake, amount)
	_shake_time = 0.34


func screen_to_ground(screen_pos: Vector2) -> Vector3:
	if camera == null:
		return Vector3.ZERO
	var origin := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.0001:
		return Vector3.ZERO
	var t := (0.16 - origin.y) / dir.y
	if t < 0.0:
		return Vector3.ZERO
	return origin + dir * t


func world_to_screen(pos: Vector3) -> Vector2:
	if camera == null:
		return Vector2.ZERO
	return camera.unproject_position(pos)


func _process(delta: float) -> void:
	pivot = pivot.lerp(target_pivot, clampf(delta * 6.0, 0.0, 1.0))
	yaw_deg = lerp_angle(deg_to_rad(yaw_deg), deg_to_rad(target_yaw), clampf(delta * 5.0, 0.0, 1.0)) * 180.0 / PI
	distance = lerpf(distance, target_distance, clampf(delta * 6.0, 0.0, 1.0))
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		_shake = maxf(0.0, _shake - delta * 0.55)
	_apply()


func _apply() -> void:
	if camera == null:
		return
	var yaw := deg_to_rad(yaw_deg)
	var pitch := deg_to_rad(pitch_deg)
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var shake_offset := Vector3.ZERO
	var look_shake := Vector3.ZERO
	if _shake > 0.0:
		shake_offset = Vector3(
			_shake_rng.randf_range(-_shake, _shake),
			_shake_rng.randf_range(-_shake * 0.35, _shake * 0.35),
			_shake_rng.randf_range(-_shake, _shake))
		look_shake = Vector3(
			_shake_rng.randf_range(-_shake, _shake) * 0.35,
			0.0,
			_shake_rng.randf_range(-_shake, _shake) * 0.35)
	camera.global_position = pivot + dir * distance + shake_offset
	camera.look_at(pivot + look_shake, Vector3.UP)
