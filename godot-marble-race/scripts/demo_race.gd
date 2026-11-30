extends Node

# 10 秒演示时间线（供 30fps 帧采集 / Movie Maker）：
# 直接切到 31% 处的中段峡谷 → 倒计时 → 隧道 → 高空视角 → 加速带 → 滚石。
# 不改变任何玩法规则，只调用 race_scene 的验收接口。

const RACE_SCENE = preload("res://scenes/race.tscn")
const SHOWCASE_FRAC := 0.315

var race
var _t := 0.0
var _started := false
var _aerial := false
var _wind_done := false
var _boost_done := false

func _ready() -> void:
	Engine.max_fps = 0
	race = RACE_SCENE.instantiate()
	add_child(race)
	await get_tree().process_frame
	await get_tree().process_frame

func _process(delta: float) -> void:
	_t += delta
	if _t >= 1.60 and not _started:
		_started = true
		race.set_seed(20261130)
		race.set_player_autopilot(true)
		race.start_race()
		var base: float = race.track.finish_s * SHOWCASE_FRAC
		var offsets := [0.0, 3.0, -2.0, 6.0]
		var lanes := [-1.8, 1.6, -2.4, 2.2]
		for i in 4:
			race.debug_place_racer(i, base + offsets[i], lanes[i])
			race.debug_preset_progress(i, 1, 30.0)
		race.skip_countdown()
		race.debug_set_race_time(30.0)
		race.clear_transient_ui()
		race.snap_camera()
	if _t >= 2.60 and not _wind_done:
		_wind_done = true
		race.debug_trigger_wind(1.0)
	if _t >= 7.80 and not _aerial:
		_aerial = true
		race.camera_mode = 1
		race.snap_camera()
	if _t >= 9.00 and _aerial:
		_aerial = false
		race.camera_mode = 0
		race.snap_camera()
	if _t >= 9.15 and not _boost_done:
		_boost_done = true
		race.debug_trigger_boost(0)
