extends Camera3D
# 正交俯视 / 等轴跟随相机：右键拖动环绕、滚轮缩放正交视野、平滑跟随目标。
# yaw=0 时相机位于目标 +Z 侧、朝 -Z 看；WASD 以当前 yaw 作屏幕相对移动。

var target: Node3D
var yaw := 28.0
var pitch := 62.0
var view_size := 19.5
var distance := 30.0
var follow := 6.5
var target_offset := Vector3(0.0, 1.05, 0.0)

var _orbit := false
var _current := Vector3.ZERO
var _initialized := false


func _ready() -> void:
	projection = Camera3D.PROJECTION_ORTHOGONAL
	size = view_size
	near = 0.05
	far = 180.0
	current = true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_orbit = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			view_size = clampf(view_size * 0.9, 6.5, 32.0)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			view_size = clampf(view_size * 1.1, 6.5, 32.0)
	elif event is InputEventMouseMotion and _orbit:
		var mm := event as InputEventMouseMotion
		yaw -= mm.relative.x * 0.25
		pitch = clampf(pitch + mm.relative.y * 0.18, 34.0, 78.0)


func _process(delta: float) -> void:
	if target == null:
		return
	size = view_size
	var focus := target.global_position + target_offset
	var y := deg_to_rad(yaw)
	var p := deg_to_rad(pitch)
	var offset := Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p)) * distance
	var desired := focus + offset
	if not _initialized:
		_current = desired
		_initialized = true
	else:
		_current = _current.lerp(desired, 1.0 - exp(-follow * delta))
	global_position = _current
	look_at(focus, Vector3.UP)


func get_yaw_rad() -> float:
	return deg_to_rad(yaw)


func set_view(new_yaw: float, new_pitch: float, new_view_size: float) -> void:
	yaw = new_yaw
	pitch = clampf(new_pitch, 34.0, 78.0)
	view_size = clampf(new_view_size, 6.5, 32.0)
	snap()


func snap() -> void:
	_initialized = false


func place_now() -> void:
	if target == null:
		return
	size = view_size
	var focus := target.global_position + target_offset
	var y := deg_to_rad(yaw)
	var p := deg_to_rad(pitch)
	_current = focus + Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p)) * distance
	global_position = _current
	look_at(focus, Vector3.UP)
	_initialized = true
