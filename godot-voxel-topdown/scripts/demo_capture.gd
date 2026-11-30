extends Node
# 10 秒演示时间线（供 Movie Maker 以固定 30fps 录制）：
# 机器人穿过门廊 → 环绕镜头 → 依次点亮火把 → 拉远展示营地夜景。
# 用法见 tools/build_media.sh。固定帧率下时间由 delta 驱动，离线渲染耗时不影响节奏。

const MAIN_SCENE = preload("res://scenes/main.tscn")

var main
var _t := 0.0
var _walking := false
var _torch_plan := [
	[3.40, 2], [4.00, 3], [4.60, 4], [5.20, 5],
]
var _toast_done := false


func _ready() -> void:
	Engine.max_fps = 0
	main = MAIN_SCENE.instantiate()
	add_child(main)
	main.set_ui_visible(true)
	main.get_hud().set_debug_visible(false)
	main.get_hud().set_stats_visible(false)
	main.teleport_robot(Vector3(0.0, 3.0, 11.4))
	main.get_robot().rotation.y = 0.0
	main.set_view(20.0, 62.0, 20.5)


func _process(delta: float) -> void:
	_t += delta
	var yaw := 20.0
	var pitch := 62.0
	var vsize := 20.5
	var move := Vector3.ZERO
	if _t < 0.85:
		yaw = lerpf(20.0, 24.0, _smooth(0.0, 0.85))
		vsize = lerpf(20.5, 19.5, _smooth(0.0, 0.85))
	elif _t < 3.20:
		move = Vector3(0.0, 0.0, -1.0)
		var k := _smooth(0.85, 3.20)
		yaw = lerpf(24.0, 31.0, k)
		pitch = lerpf(62.0, 57.0, k)
		vsize = lerpf(19.5, 17.0, k)
	elif _t < 5.40:
		var k := _smooth(3.20, 5.40)
		yaw = lerpf(31.0, -8.0, k)
		pitch = lerpf(57.0, 42.0, k)
		vsize = lerpf(17.0, 10.5, k)
	elif _t < 6.50:
		move = Vector3(1.0, 0.0, 0.0)
		var k := _smooth(5.40, 6.50)
		yaw = lerpf(-8.0, 24.0, k)
		pitch = lerpf(42.0, 46.0, k)
		vsize = lerpf(10.5, 12.0, k)
	elif _t < 8.40:
		var k := _smooth(6.50, 8.40)
		yaw = lerpf(24.0, 55.0, k)
		pitch = lerpf(46.0, 52.0, k)
		vsize = lerpf(12.0, 14.0, k)
	else:
		var k := _smooth(8.40, 10.0)
		yaw = lerpf(55.0, 34.0, k)
		pitch = lerpf(52.0, 70.0, k)
		vsize = lerpf(14.0, 29.0, k)

	if move != Vector3.ZERO:
		if not _walking:
			_walking = true
		main.get_robot().set_scripted_world_dir(move)
	elif _walking:
		_walking = false
		main.get_robot().set_scripted_world_dir(Vector3.ZERO)
	main.set_view(yaw, pitch, vsize)

	for pair in _torch_plan:
		var when: float = pair[0]
		var idx: int = pair[1]
		if _t >= when and not main.get_world().is_torch_lit(idx):
			main.set_torch(idx, true)
	if _t >= 5.30 and not _toast_done:
		_toast_done = true
		main.get_hud().toast("营地已全部点亮！")


func _smooth(a: float, b: float) -> float:
	var k := clampf((_t - a) / maxf(b - a, 0.001), 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)
