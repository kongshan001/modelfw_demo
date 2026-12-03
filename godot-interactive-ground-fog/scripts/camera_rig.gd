extends Node3D
## 相机：0 第三人称 / 1 高角度 3/4 / 2 贴地低机位 / 3 垂直俯视 / 4 垂直俯视近景。
## 位置与注视点做指数平滑，切换模式也保持连续；截图工具可用 snap=true 立即到位。

var camera: Camera3D
var target: Node3D
var mode := 0
var follow_distance := 10.5
var follow_height := 6.0

var _pos := Vector3.ZERO
var _look := Vector3.ZERO
var _initialized := false


func setup(p_target: Node3D) -> void:
	target = p_target
	camera = Camera3D.new()
	camera.name = "WorldCamera"
	camera.near = 0.05
	camera.far = 240.0
	camera.fov = 54.0
	camera.current = true
	add_child(camera)


func set_mode(p_mode: int) -> void:
	mode = clampi(p_mode, 0, 4)


func cycle_mode() -> int:
	set_mode((mode + 1) % 5)
	return mode


func update(dt: float, snap := false) -> void:
	if target == null or camera == null:
		return
	var forward := Vector3(-sin(float(target.get("heading"))), 0.0,
			-cos(float(target.get("heading"))))
	var tpos: Vector3 = target.global_position
	var desired_pos := Vector3.ZERO
	var desired_look := Vector3.ZERO
	match mode:
		1:
			# T-20261203-005（M / brief P0-5）：3/4 从 24.2m 降到 16.2m 视距、俯角 48.5°、
			# fov48；16–18m 视距与 48–52° 同时满足（受几何约束相机高 12.4m，略高于 10–12m）。
			desired_pos = tpos + Vector3(6.2, 12.4, 8.3)
			desired_look = tpos + Vector3(0.0, 0.7, 0.0)
			camera.fov = 48.0
		2:
			# T-20261203-002（brief P0-5）：低机位若保留须在雾层之上（y 2.6–3.0m、fov 45、
			# 向下 10–15°），避免 y=1.06 时整屏白墙横带；M 主片不使用。
			desired_pos = tpos + Vector3(0.0, 2.8, 0.0) - forward * 5.6
			desired_look = tpos + Vector3(0.0, 1.30, 0.0) + forward * 2.4
			camera.fov = 45.0
		3:
			# 垂直俯视：S/M 主片 23.5m（brief P0-5：27→23–24m），北朝上。
			desired_pos = tpos + Vector3(0.0, 23.5, 0.02)
			desired_look = tpos + Vector3(0.0, 0.4, 0.0)
			camera.fov = 50.0
		4:
			# 垂直俯视近景（M 成片第 4 段）：17.5m，尾流卷动/涡街在 25% 缩略图可读。
			desired_pos = tpos + Vector3(0.0, 17.5, 0.02)
			desired_look = tpos + Vector3(0.0, 0.4, 0.0)
			camera.fov = 50.0
		_:
			desired_pos = tpos + Vector3(0.0, follow_height, 0.0) - forward * follow_distance
			desired_look = tpos + Vector3(0.0, 1.05, 0.0) + forward * 2.2
			camera.fov = 54.0
	if snap or not _initialized:
		_pos = desired_pos
		_look = desired_look
		_initialized = true
	else:
		var k := 1.0 - exp(-dt * 4.2)
		_pos = _pos.lerp(desired_pos, k)
		_look = _look.lerp(desired_look, k)
	if _pos.distance_to(_look) > 0.05:
		var up := Vector3(0.0, 0.0, -1.0) if mode == 3 else Vector3.UP
		camera.look_at_from_position(_pos, _look, up)
