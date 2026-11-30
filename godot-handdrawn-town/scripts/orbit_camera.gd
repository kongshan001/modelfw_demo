extends Camera3D

## 等轴/正交轨道相机：拖拽环绕、滚轮缩放、右键平移、自动环绕、视角预设。
## 正交投影保证手绘小镇的“等轴玩具感”，缩放改变 size 而不是距离。

signal zoom_changed(size: float)

const DEFAULT_YAW := 34.0
const DEFAULT_PITCH := 29.0
const DEFAULT_SIZE := 40.5
const DEFAULT_TARGET := Vector3(0.0, 3.6, 0.0)
const MIN_SIZE := 9.0
const MAX_SIZE := 54.0

var auto_orbit := false

var _yaw := DEFAULT_YAW
var _pitch := DEFAULT_PITCH
var _size := DEFAULT_SIZE
var _target := DEFAULT_TARGET
var _goal_yaw := DEFAULT_YAW
var _goal_pitch := DEFAULT_PITCH
var _goal_size := DEFAULT_SIZE
var _goal_target := DEFAULT_TARGET

var _dragging := false
var _panning := false
var _last_emitted := -1.0


func _ready() -> void:
	projection = PROJECTION_ORTHOGONAL
	current = true
	near = 0.1
	far = 500.0
	_apply(true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_panning = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_goal_size = clampf(_goal_size * 0.88, MIN_SIZE, MAX_SIZE)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_goal_size = clampf(_goal_size / 0.88, MIN_SIZE, MAX_SIZE)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging:
			_goal_yaw -= mm.relative.x * 0.26
			_goal_pitch = clampf(_goal_pitch + mm.relative.y * 0.20, 11.0, 78.0)
		elif _panning:
			var right := global_transform.basis.x
			right.y = 0.0
			right = right.normalized()
			var fwd := -global_transform.basis.z
			fwd.y = 0.0
			fwd = fwd.normalized()
			_goal_target += (-right * mm.relative.x + fwd * mm.relative.y) * (_goal_size / 760.0)
			_goal_target.x = clampf(_goal_target.x, -11.0, 11.0)
			_goal_target.z = clampf(_goal_target.z, -10.0, 11.0)
			_goal_target.y = clampf(_goal_target.y, 0.5, 15.0)


func _process(delta: float) -> void:
	if auto_orbit:
		_goal_yaw += 3.4 * delta
	var k := 1.0 - exp(-8.5 * delta)
	_yaw = lerpf(_yaw, _goal_yaw, k)
	_pitch = lerpf(_pitch, _goal_pitch, k)
	_size = lerpf(_size, _goal_size, k)
	_target = _target.lerp(_goal_target, k)
	_apply(false)


func _apply(instant: bool) -> void:
	if instant:
		_yaw = _goal_yaw
		_pitch = _goal_pitch
		_size = _goal_size
		_target = _goal_target
	var basis := Basis.from_euler(Vector3(-deg_to_rad(_pitch), deg_to_rad(_yaw), 0.0))
	global_position = _target + basis * Vector3(0.0, 0.0, 90.0)
	look_at(_target, Vector3.UP)
	size = _size
	if absf(_size - _last_emitted) > 0.002:
		_last_emitted = _size
		zoom_changed.emit(_size)


func go_to(new_target: Vector3, yaw: float, pitch: float, new_size: float, instant := false) -> void:
	_goal_target = new_target
	_goal_yaw = yaw
	_goal_pitch = clampf(pitch, 11.0, 78.0)
	_goal_size = clampf(new_size, MIN_SIZE, MAX_SIZE)
	if instant:
		_apply(true)


func reset_view(instant := false) -> void:
	auto_orbit = false
	go_to(DEFAULT_TARGET, DEFAULT_YAW, DEFAULT_PITCH, DEFAULT_SIZE, instant)


func set_auto(value: bool) -> void:
	auto_orbit = value


func get_state() -> Dictionary:
	return {"yaw": _yaw, "pitch": _pitch, "size": _size, "target": _target}
