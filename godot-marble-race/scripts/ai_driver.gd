class_name MarbleAI
extends RefCounted

# AI 驾驶：沿中心线前视点选道，主动吃加速带、绕开滚石与前方弹珠。
# 只输出 {steer, throttle, brake, jump}；物理与检查点仍由 MarbleRacer 统一处理。

const LOOK_MIN := 11.0
const LOOK_SPEED := 0.48

var skill := 1.0
var base_lane := 0.0
var phase := 0.0
var seed := 1
var _rng := RandomNumberGenerator.new()
var _avoid_side := 1.0

func configure(index: int, ai_skill: float, lane: float, random_seed: int) -> void:
	skill = ai_skill
	base_lane = lane
	phase = float(index) * 1.7
	seed = random_seed
	_rng.seed = random_seed + index * 977

func update(racer, track: RaceTrack, elapsed: float) -> Dictionary:
	if track == null:
		return {"steer": 0.0, "throttle": 0.6, "brake": 0.0, "jump": false}
	var q: Dictionary = racer.get_query()
	var progress: float = q["s"]
	var u: float = q["u"]
	var speed: float = racer.forward_speed()
	var look: float = LOOK_MIN + speed * LOOK_SPEED
	var lane: float = base_lane + sin(elapsed * 0.32 + phase) * 1.15

	# 加速带：在 4–34 m 内且横向距离可接受时瞄准。
	var pad_score := -1.0
	var pads: Array[Dictionary] = track.pads
	for i in pads.size():
		var pad_s: float = pads[i]["s"]
		var ahead: float = pad_s - progress
		if ahead < 3.0 or ahead > 34.0:
			continue
		var pad_lane: float = pads[i]["lane"]
		if absf(pad_lane - u) > 4.2:
			continue
		var score: float = (1.0 - ahead / 34.0) * (0.5 + skill * 0.5) + _rng.randf_range(-0.08, 0.08)
		if score > pad_score:
			pad_score = score
			lane = pad_lane

	# 滚石：预测 20 m 内可能撞上的车道并换到空侧。
	var boulders: Array[Dictionary] = []
	if racer.race_ref != null and racer.race_ref.has_method("get_boulder_states"):
		boulders = racer.race_ref.get_boulder_states()
	for b in boulders:
		var b_s: float = b["s"]
		var ahead: float = b_s - progress
		if ahead < -1.5 or ahead > 24.0:
			continue
		var b_u: float = b["u"]
		var eta: float = ahead / maxf(speed, 6.0)
		var predicted: float = b["u"] + b.get("vel", 0.0) * eta
		if absf(lane - predicted) < 1.55 + float(b.get("radius", 0.62)):
			var room_left: float = predicted - (-RaceTrack.HALF_W + 1.0)
			var room_right: float = (RaceTrack.HALF_W - 1.0) - predicted
			if room_left > room_right:
				lane = predicted - 2.1
			else:
				lane = predicted + 2.1
			_avoid_side = -1.0 if lane < predicted else 1.0

	# 前车避让。
	if racer.race_ref != null and racer.race_ref.has_method("get_racers"):
		var others: Array = racer.race_ref.get_racers()
		for other in others:
			if other == racer or not (other is MarbleRacer):
				continue
			var oq: Dictionary = other.get_query()
			var ahead: float = float(oq["s"]) - progress
			if ahead > 0.5 and ahead < 7.5 and absf(lane - float(oq["u"])) < 1.35:
				lane = float(oq["u"]) + _avoid_side * 1.7

	var lane_limit := RaceTrack.HALF_W - 1.0
	lane = clampf(lane, -lane_limit, lane_limit)
	var lat_speed: float = racer.lateral_speed()
	var steer := clampf((lane - u) * 0.62 - lat_speed * 0.085, -1.0, 1.0)
	var throttle := clampf(0.60 + 0.30 * skill + 0.10 * sin(elapsed * 0.63 + phase), 0.45, 1.0)
	var jump := false
	if speed < 5.0 and q["grounded"] and _rng.randf() < 0.01:
		jump = true
	return {"steer": steer, "throttle": throttle, "brake": 0.0, "jump": jump}
