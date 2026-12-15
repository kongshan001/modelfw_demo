class_name CameraRig
extends Node3D
# 轨道相机：左键拖拽旋转、滚轮缩放、右键平移；7 个机位平滑过渡；自动巡演；跟随水上飞机。

const PRESETS := {
	"overview": {"target": Vector3(0.0, 1.02, 0.0), "yaw": 45.0, "pitch": 30.0, "dist": 8.8, "fov": 36.0, "label": "全景"},
	"cut": {"target": Vector3(0.0, 0.60, 0.0), "yaw": 45.0, "pitch": 5.0, "dist": 6.6, "fov": 34.0, "label": "切面分层"},
	"island": {"target": Vector3(-1.45, 1.50, -1.42), "yaw": 38.0, "pitch": 24.0, "dist": 3.3, "fov": 36.0, "label": "沙岛"},
	"villas": {"target": Vector3(0.42, 1.30, 0.20), "yaw": 56.0, "pitch": 20.0, "dist": 4.1, "fov": 36.0, "label": "栈桥别墅"},
	"reef": {"target": Vector3(0.95, 1.12, -1.25), "yaw": 130.0, "pitch": 26.0, "dist": 2.5, "fov": 36.0, "label": "水下珊瑚"},
	"plane": {"target": Vector3(0.0, 2.2, 0.0), "yaw": 30.0, "pitch": 14.0, "dist": 3.1, "fov": 38.0, "label": "水上飞机", "follow": true},
	"jelly": {"target": Vector3(-1.0, 1.22, 1.05), "yaw": 42.0, "pitch": 14.0, "dist": 3.0, "fov": 32.0, "label": "果冻特写"},
}
const PRESET_ORDER := ["overview", "cut", "island", "villas", "reef", "plane", "jelly"]

var cam: Camera3D
var preset_name := "overview"
var auto_tour := false
var follow_plane := false

var target := Vector3(0.0, 1.02, 0.0)
var yaw := 45.0
var pitch := 30.0
var dist := 8.8
var fov := 36.0

var target_goal := Vector3(0.0, 1.02, 0.0)
var yaw_goal := 45.0
var pitch_goal := 30.0
var dist_goal := 8.8
var fov_goal := 36.0

var _dragging := false
var _panning := false
var _auto_speed := 0.16
var drag_distance := 0.0
var drag_time := 0.0

func build() -> void:
	cam = Camera3D.new()
	cam.name = "OrbitCamera"
	cam.near = 0.05
	cam.far = 80.0
	cam.fov = fov
	cam.current = true
	add_child(cam)
	_apply(0.0)

func set_preset(name: String, instant: bool = false) -> void:
	if not PRESETS.has(name):
		return
	preset_name = name
	var p: Dictionary = PRESETS[name]
	follow_plane = bool(p.get("follow", false))
	target_goal = p["target"]
	yaw_goal = deg_to_rad(float(p["yaw"]))
	pitch_goal = deg_to_rad(float(p["pitch"]))
	dist_goal = float(p["dist"])
	fov_goal = float(p["fov"])
	if instant:
		target = target_goal
		yaw = yaw_goal
		pitch = pitch_goal
		dist = dist_goal
		fov = fov_goal
		_apply(0.0)

func handle_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			if mb.pressed:
				drag_distance = 0.0
				drag_time = 0.0
			return true
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_panning = mb.pressed
			return true
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist_goal = clampf(dist_goal * 0.9, 1.8, 16.0)
			return true
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist_goal = clampf(dist_goal * 1.1, 1.8, 16.0)
			return true
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging:
			drag_distance += mm.relative.length()
			yaw_goal -= deg_to_rad(mm.relative.x * 0.28)
			pitch_goal = clampf(pitch_goal + deg_to_rad(mm.relative.y * 0.22), deg_to_rad(3.0), deg_to_rad(85.0))
			if drag_distance > 6.0:
				follow_plane = false
				preset_name = "free"
			return true
		if _panning:
			var right := Vector3(cos(yaw), 0.0, -sin(yaw))
			var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
			var k := dist * 0.0014
			target_goal += (-right * mm.relative.x + fwd * mm.relative.y) * k
			target_goal.x = clampf(target_goal.x, -3.2, 3.2)
			target_goal.z = clampf(target_goal.z, -3.2, 3.2)
			follow_plane = false
			preset_name = "free"
			return true
	return false

func update(delta: float, plane_pos: Vector3, plane_flying: bool = true) -> void:
	if _dragging:
		drag_time += delta
	if auto_tour:
		yaw_goal += _auto_speed * delta
	if follow_plane and plane_flying:
		target_goal = plane_pos + Vector3(0.0, -0.12, 0.0)
	# 指数平滑（~0.4–0.8 s 过渡）
	var k := 1.0 - exp(-delta * 6.5)
	target = target.lerp(target_goal, k)
	yaw = lerpf(yaw, yaw_goal, k)
	pitch = lerpf(pitch, pitch_goal, k)
	dist = lerpf(dist, dist_goal, k)
	fov = lerpf(fov, fov_goal, k)
	_apply(delta)

func _apply(_delta: float) -> void:
	if cam == null:
		return
	var cp := cos(pitch)
	var offset := Vector3(sin(yaw) * cp, sin(pitch), cos(yaw) * cp) * dist
	cam.position = target + offset
	cam.fov = fov
	cam.look_at(target, Vector3.UP)

func get_state() -> Dictionary:
	return {
		"preset": preset_name,
		"auto_tour": auto_tour,
		"follow_plane": follow_plane,
		"yaw_deg": rad_to_deg(yaw),
		"pitch_deg": rad_to_deg(pitch),
		"dist": dist,
		"fov": fov,
		"target": target,
		"position": cam.global_position if cam != null else Vector3.ZERO,
		"preset_count": PRESETS.size(),
	}
