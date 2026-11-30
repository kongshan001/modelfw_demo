extends Node3D
## 环绕相机：围绕溪湾焦点做 yaw/pitch/dolly，带阻尼；截图工具可瞬移。
## 操作：左键拖拽旋转、滚轮缩放、R 重置。

const DEFAULT_YAW := 33.0
const DEFAULT_PITCH := 25.0
const DEFAULT_DIST := 24.0
const DEFAULT_FOCUS := Vector3(0.4, 1.45, 1.6)

var camera: Camera3D
var yaw := DEFAULT_YAW
var pitch := DEFAULT_PITCH
var distance := DEFAULT_DIST
var focus := DEFAULT_FOCUS
var target_yaw := DEFAULT_YAW
var target_pitch := DEFAULT_PITCH
var target_distance := DEFAULT_DIST
var target_focus := DEFAULT_FOCUS
var _dragging := false


func setup() -> void:
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 36.0
	camera.near = 0.08
	camera.far = 180.0
	camera.current = true
	camera.cull_mask = 1 # 只渲染 layer 1；layer 2 作为“只投影”的叶隙层
	add_child(camera)
	_apply()


func _process(delta: float) -> void:
	var k := 1.0 - exp(-delta * 9.0)
	yaw = lerpf(yaw, target_yaw, k)
	pitch = lerpf(pitch, target_pitch, k)
	distance = lerpf(distance, target_distance, k)
	focus = focus.lerp(target_focus, k)
	_apply()


func _apply() -> void:
	if camera == null:
		return
	position = focus
	rotation = Vector3(0.0, deg_to_rad(yaw), 0.0)
	var pr := deg_to_rad(pitch)
	camera.position = Vector3(0.0, sin(pr) * distance, cos(pr) * distance)
	camera.rotation = Vector3(-pr, 0.0, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			if mb.pressed:
				get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			target_distance = clampf(target_distance * 0.92, 8.0, 36.0)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			target_distance = clampf(target_distance * 1.08, 8.0, 36.0)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		target_yaw = clampf(target_yaw - mm.relative.x * 0.16, -35.0, 95.0)
		target_pitch = clampf(target_pitch + mm.relative.y * 0.12, 6.0, 60.0)
		get_viewport().set_input_as_handled()


func set_view(view_yaw: float, view_pitch: float, dist: float, view_focus: Vector3, immediate := false) -> void:
	target_yaw = clampf(view_yaw, -90.0, 120.0)
	target_pitch = clampf(view_pitch, 3.0, 72.0)
	target_distance = clampf(dist, 5.0, 50.0)
	target_focus = view_focus
	if immediate:
		yaw = target_yaw
		pitch = target_pitch
		distance = target_distance
		focus = target_focus
		_apply()


func reset(immediate := true) -> void:
	set_view(DEFAULT_YAW, DEFAULT_PITCH, DEFAULT_DIST, DEFAULT_FOCUS, immediate)


func state() -> Dictionary:
	return {
		"yaw": yaw, "pitch": pitch, "distance": distance,
		"focus": focus, "camera_position": camera.global_position if camera != null else Vector3.ZERO,
	}
