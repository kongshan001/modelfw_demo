extends RefCounted
## 单局规则（纯 RefCounted，可 headless 测试）：
## 5 分钟行动时间；90 秒后或搜完 2 个箱子激活撤离点；站入撤离圈累计 3 秒完成撤离；超时失败。

const RAID_TIME := 300.0
const UNLOCK_TIME := 90.0
const UNLOCK_CHESTS := 2
const EXTRACT_HOLD := 3.0

var elapsed := 0.0
var activated := false
var progress := 0.0
var finished := false
var success := false
var reason := ""
var chests_searched := 0


func reset() -> void:
	elapsed = 0.0
	activated = false
	progress = 0.0
	finished = false
	success = false
	reason = ""
	chests_searched = 0


func register_chest_search() -> bool:
	chests_searched += 1
	if not activated and chests_searched >= UNLOCK_CHESTS:
		activated = true
		return true
	return false


func time_left() -> float:
	return maxf(0.0, RAID_TIME - elapsed)


func progress_ratio() -> float:
	return clampf(progress / EXTRACT_HOLD, 0.0, 1.0)


func force_progress(seconds: float) -> void:
	progress = clampf(seconds, 0.0, EXTRACT_HOLD)


func tick(delta: float, in_zone: bool) -> Dictionary:
	var out := {"activated": false, "extracted": false, "timeout": false}
	if finished:
		return out
	elapsed = minf(elapsed + delta, RAID_TIME)
	if not activated and (elapsed >= UNLOCK_TIME or chests_searched >= UNLOCK_CHESTS):
		activated = true
		out["activated"] = true
	if activated and in_zone:
		progress += delta
		if progress >= EXTRACT_HOLD:
			finished = true
			success = true
			reason = "撤离成功"
			out["extracted"] = true
			return out
	else:
		progress = 0.0
	if not finished and elapsed >= RAID_TIME:
		finished = true
		success = false
		reason = "超时"
		out["timeout"] = true
	return out
