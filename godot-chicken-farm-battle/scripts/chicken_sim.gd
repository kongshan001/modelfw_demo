class_name ChickenSim
extends RefCounted

## 咯咯农场 · 纯逻辑模拟（无 Node）
## - 农场：孵化 / 喂食 / 卖出 / 编队 / 阵型 / 羁绊
## - 战斗：扁平数组单位 + 固定 1/60 步进 + 事件总线，可在 headless 里跑完整局
## 复用 game-tech/GT-G01（扁平数组 + 定步长）与 GT-G03（RefCounted 逻辑/视图分离）。

const D = preload("res://scripts/chicken_data.gd")
const PHASE_FARM := 0
const PHASE_BATTLE := 1
const PHASE_RESULT := 2

const NEST_OFFSETS := [
	Vector2(-10, -15), Vector2(9, -5), Vector2(-8, 12), Vector2(9, 20)
]

var seed_value: int = 20261201
var rng := RandomNumberGenerator.new()

var phase: int = PHASE_FARM
var grain: int = D.START_GRAIN
var grain_earned: int = 0
var roster: Array[Dictionary] = []
var deployed_uids: Array[int] = []
var formation: int = 0
var next_uid: int = 1
var paused: bool = false
var speed: float = 1.0

var battle_time: float = 0.0
var wave_index: int = -1
var wave_active: bool = false
var wave_timer: float = 0.0
var spawn_queue: Array[Dictionary] = []
var coop_hp: int = D.COOP_MAX_HP
var kills: int = 0
var leaked: int = 0
var result: String = ""
var battle_bonus: int = 0
var boss_spawned: bool = false

# —— 扁平单位数组（GT-G01 结构）——
var chicken_pos := PackedVector2Array()
var chicken_prev := PackedVector2Array()
var chicken_hp := PackedFloat32Array()
var chicken_max_hp := PackedFloat32Array()
var chicken_atk := PackedFloat32Array()
var chicken_interval := PackedFloat32Array()
var chicken_range := PackedFloat32Array()
var chicken_cd := PackedFloat32Array()
var chicken_type := PackedInt32Array()
var chicken_nest := PackedInt32Array()
var chicken_alive := PackedByteArray()
var chicken_flash := PackedFloat32Array()
var chicken_attack_t := PackedFloat32Array()
var chicken_shield := PackedFloat32Array()
var chicken_shield_t := PackedFloat32Array()
var chicken_leech := PackedFloat32Array()
var chicken_haste_t := PackedFloat32Array()
var chicken_hurt_t := PackedFloat32Array()

var monster_pos := PackedVector2Array()
var monster_prev := PackedVector2Array()
var monster_hp := PackedFloat32Array()
var monster_max_hp := PackedFloat32Array()
var monster_atk := PackedFloat32Array()
var monster_interval := PackedFloat32Array()
var monster_range := PackedFloat32Array()
var monster_speed := PackedFloat32Array()
var monster_cd := PackedFloat32Array()
var monster_type := PackedInt32Array()
var monster_alive := PackedByteArray()
var monster_flash := PackedFloat32Array()
var monster_stun := PackedFloat32Array()
var monster_knock := PackedFloat32Array()
var monster_lane := PackedFloat32Array()
var monster_path := PackedInt32Array()
var monster_windup := PackedFloat32Array()
var monster_slam_cd := PackedFloat32Array()
var monster_summoned := PackedByteArray()
var monster_attack_t := PackedFloat32Array()

var proj_pos := PackedVector2Array()
var proj_prev := PackedVector2Array()
var proj_target_pos := PackedVector2Array()
var proj_dmg := PackedFloat32Array()
var proj_splash := PackedFloat32Array()
var proj_stun := PackedFloat32Array()
var proj_t := PackedFloat32Array()
var proj_dur := PackedFloat32Array()
var proj_kind := PackedInt32Array()   # 0 石子 / 1 蛋雷
var proj_target := PackedInt32Array()
var proj_alive := PackedByteArray()

# 每窝战斗信息
var nest_uid := PackedInt32Array()
var nest_type := PackedInt32Array()
var nest_level := PackedInt32Array()
var nest_cd := PackedFloat32Array()
var nest_heal_cd := PackedFloat32Array()
var nest_alive := PackedInt32Array()
var nest_anchor := PackedVector2Array()
var nest_count: int = 0

var events: Array[Dictionary] = []


func _init(p_seed: int = 20261201) -> void:
	seed_value = p_seed
	rng.seed = p_seed
	_reset_arrays()
	_new_run()


# ————————————————————————————————— 农场 —————————————————————————————————

func _new_run() -> void:
	phase = PHASE_FARM
	grain = D.START_GRAIN
	grain_earned = 0
	roster.clear()
	deployed_uids.clear()
	formation = 0
	next_uid = 1
	paused = false
	speed = 1.0
	_clear_battle()
	# 起手四窝，保证第一局可以直接出发；类型覆盖前排/近战/远程/辅助。
	for starter_type in ["iron", "pecker", "slinger", "healer"]:
		_add_nest(starter_type, 1, _roll_trait(), false)
	for nest in roster:
		deployed_uids.append(int(nest["uid"]))
	events.clear()


func restart_run() -> void:
	seed_value += 17
	rng.seed = seed_value
	_new_run()
	events.append({"kind": "toast", "text": "新的鸡舍开张了！"})


func hatch() -> Dictionary:
	if phase != PHASE_FARM:
		return {"ok": false, "reason": "战斗中不能孵化"}
	if roster.size() >= D.ROSTER_MAX:
		return {"ok": false, "reason": "鸡窝满了，先卖一只"}
	if grain < D.HATCH_COST:
		return {"ok": false, "reason": "谷粒不够，去打赢一波"}
	grain -= D.HATCH_COST
	var type_id := String(D.TYPES[rng.randi_range(0, D.TYPES.size() - 1)]["id"])
	var trait_id := _roll_trait()
	var nest := _add_nest(type_id, 1, trait_id, true)
	events.append({"kind": "hatch", "uid": int(nest["uid"]), "type": type_id, "trait": trait_id})
	return {"ok": true, "nest": nest}


func feed(uid: int) -> Dictionary:
	var idx := _roster_index(uid)
	if idx < 0:
		return {"ok": false, "reason": "找不到这只鸡"}
	var nest: Dictionary = roster[idx]
	var level := int(nest["level"])
	if level >= D.LEVEL_MAX:
		return {"ok": false, "reason": "已经满级了"}
	var cost := D.feed_cost(level)
	if grain < cost:
		return {"ok": false, "reason": "谷粒不够"}
	grain -= cost
	nest["level"] = level + 1
	roster[idx] = nest
	events.append({"kind": "feed", "uid": uid, "level": level + 1})
	return {"ok": true, "cost": cost}


func sell(uid: int) -> Dictionary:
	var idx := _roster_index(uid)
	if idx < 0:
		return {"ok": false, "reason": "找不到这只鸡"}
	var nest: Dictionary = roster[idx]
	var refund := D.sell_value(int(nest["level"]))
	grain += refund
	deployed_uids.erase(uid)
	roster.remove_at(idx)
	events.append({"kind": "sell", "uid": uid, "refund": refund})
	return {"ok": true, "refund": refund}


func deploy(uid: int) -> Dictionary:
	if phase != PHASE_FARM:
		return {"ok": false, "reason": "战斗中不能编队"}
	if deployed_uids.has(uid):
		return {"ok": false, "reason": "已经上阵"}
	if deployed_uids.size() >= D.DEPLOY_MAX:
		return {"ok": false, "reason": "上阵已满，先撤下一窝"}
	if _roster_index(uid) < 0:
		return {"ok": false, "reason": "找不到这只鸡"}
	deployed_uids.append(uid)
	events.append({"kind": "deploy", "uid": uid})
	return {"ok": true}


func undeploy(uid: int) -> void:
	deployed_uids.erase(uid)
	events.append({"kind": "undeploy", "uid": uid})


func is_deployed(uid: int) -> bool:
	return deployed_uids.has(uid)


func set_formation(index: int) -> void:
	formation = clampi(index, 0, D.FORMATIONS.size() - 1)
	events.append({"kind": "formation", "index": formation})


func start_battle() -> Dictionary:
	if phase != PHASE_FARM:
		return {"ok": false, "reason": "现在不能出发"}
	if deployed_uids.is_empty():
		return {"ok": false, "reason": "先上阵至少一窝鸡"}
	_clear_battle()
	phase = PHASE_BATTLE
	paused = false
	speed = 1.0
	battle_time = 0.0
	wave_index = -1
	wave_active = false
	wave_timer = D.FIRST_WAVE_DELAY
	coop_hp = D.COOP_MAX_HP
	kills = 0
	leaked = 0
	result = ""
	battle_bonus = 0
	boss_spawned = false
	grain_earned = 0
	_build_chickens()
	events.append({"kind": "battle_start", "waves": D.MAX_WAVES})
	return {"ok": true}


func return_to_farm() -> void:
	if phase == PHASE_BATTLE:
		# 主动撤退不结算额外奖励，已赚到的谷粒保留。
		grain += grain_earned
		grain_earned = 0
	phase = PHASE_FARM
	_clear_battle()
	result = ""
	events.append({"kind": "return_farm"})


func _add_nest(type_id: String, level: int, trait_id: String, record: bool) -> Dictionary:
	var tidx := D.type_index(type_id)
	var t: Dictionary = D.TYPES[tidx]
	var names: Array = D.NAMES[type_id]
	var nm := String(names[rng.randi_range(0, names.size() - 1)])
	var nest := {
		"uid": next_uid,
		"type": type_id,
		"type_idx": tidx,
		"level": level,
		"trait": trait_id,
		"name": nm
	}
	next_uid += 1
	roster.append(nest)
	if record:
		events.append({"kind": "toast", "text": "孵出了 %s · %s" % [String(t["name"]), nm]})
	return nest


func _roll_trait() -> String:
	return String(D.TRAITS[rng.randi_range(0, D.TRAITS.size() - 1)]["id"])


func _roster_index(uid: int) -> int:
	for i in roster.size():
		if int(roster[i]["uid"]) == uid:
			return i
	return -1


func roster_entry(uid: int) -> Dictionary:
	var idx := _roster_index(uid)
	return roster[idx] if idx >= 0 else {}


func trait_of(nest: Dictionary) -> Dictionary:
	return D.trait_by_id(String(nest.get("trait", "")))


func nest_display_name(nest: Dictionary) -> String:
	var t := D.type_by_id(String(nest.get("type", "")))
	return "%s · %s" % [String(t.get("name", "鸡")), String(nest.get("name", ""))]


func synergy_status() -> Array[Dictionary]:
	var counts := {"iron": 0, "slinger": 0, "healer": 0}
	var distinct := {}
	for uid in deployed_uids:
		var nest := roster_entry(uid)
		if nest.is_empty():
			continue
		var tid := String(nest["type"])
		distinct[tid] = true
		if counts.has(tid):
			counts[tid] = int(counts[tid]) + 1
	var out: Array[Dictionary] = []
	out.append({"id": "iron2", "name": "铁壁同心", "active": int(counts["iron"]) >= 2,
		"desc": "全队生命 +10%"})
	out.append({"id": "slinger2", "name": "万箭齐发", "active": int(counts["slinger"]) >= 2,
		"desc": "远程攻击 +18%"})
	out.append({"id": "healer2", "name": "妙手回春", "active": int(counts["healer"]) >= 2,
		"desc": "治疗量 +35%"})
	out.append({"id": "mixed3", "name": "百鸡争鸣", "active": distinct.size() >= 3,
		"desc": "全队攻速 +8%"})
	return out


# ————————————————————————————————— 战斗构建 —————————————————————————————————

func _reset_arrays() -> void:
	chicken_pos = PackedVector2Array(); chicken_pos.resize(D.CHICKEN_MAX)
	chicken_prev = PackedVector2Array(); chicken_prev.resize(D.CHICKEN_MAX)
	chicken_hp = PackedFloat32Array(); chicken_hp.resize(D.CHICKEN_MAX)
	chicken_max_hp = PackedFloat32Array(); chicken_max_hp.resize(D.CHICKEN_MAX)
	chicken_atk = PackedFloat32Array(); chicken_atk.resize(D.CHICKEN_MAX)
	chicken_interval = PackedFloat32Array(); chicken_interval.resize(D.CHICKEN_MAX)
	chicken_range = PackedFloat32Array(); chicken_range.resize(D.CHICKEN_MAX)
	chicken_cd = PackedFloat32Array(); chicken_cd.resize(D.CHICKEN_MAX)
	chicken_type = PackedInt32Array(); chicken_type.resize(D.CHICKEN_MAX)
	chicken_nest = PackedInt32Array(); chicken_nest.resize(D.CHICKEN_MAX)
	chicken_alive = PackedByteArray(); chicken_alive.resize(D.CHICKEN_MAX)
	chicken_flash = PackedFloat32Array(); chicken_flash.resize(D.CHICKEN_MAX)
	chicken_attack_t = PackedFloat32Array(); chicken_attack_t.resize(D.CHICKEN_MAX)
	chicken_shield = PackedFloat32Array(); chicken_shield.resize(D.CHICKEN_MAX)
	chicken_shield_t = PackedFloat32Array(); chicken_shield_t.resize(D.CHICKEN_MAX)
	chicken_leech = PackedFloat32Array(); chicken_leech.resize(D.CHICKEN_MAX)
	chicken_haste_t = PackedFloat32Array(); chicken_haste_t.resize(D.CHICKEN_MAX)
	chicken_hurt_t = PackedFloat32Array(); chicken_hurt_t.resize(D.CHICKEN_MAX)

	monster_pos = PackedVector2Array(); monster_pos.resize(D.MONSTER_MAX)
	monster_prev = PackedVector2Array(); monster_prev.resize(D.MONSTER_MAX)
	monster_hp = PackedFloat32Array(); monster_hp.resize(D.MONSTER_MAX)
	monster_max_hp = PackedFloat32Array(); monster_max_hp.resize(D.MONSTER_MAX)
	monster_atk = PackedFloat32Array(); monster_atk.resize(D.MONSTER_MAX)
	monster_interval = PackedFloat32Array(); monster_interval.resize(D.MONSTER_MAX)
	monster_range = PackedFloat32Array(); monster_range.resize(D.MONSTER_MAX)
	monster_speed = PackedFloat32Array(); monster_speed.resize(D.MONSTER_MAX)
	monster_cd = PackedFloat32Array(); monster_cd.resize(D.MONSTER_MAX)
	monster_type = PackedInt32Array(); monster_type.resize(D.MONSTER_MAX)
	monster_alive = PackedByteArray(); monster_alive.resize(D.MONSTER_MAX)
	monster_flash = PackedFloat32Array(); monster_flash.resize(D.MONSTER_MAX)
	monster_stun = PackedFloat32Array(); monster_stun.resize(D.MONSTER_MAX)
	monster_knock = PackedFloat32Array(); monster_knock.resize(D.MONSTER_MAX)
	monster_lane = PackedFloat32Array(); monster_lane.resize(D.MONSTER_MAX)
	monster_path = PackedInt32Array(); monster_path.resize(D.MONSTER_MAX)
	monster_windup = PackedFloat32Array(); monster_windup.resize(D.MONSTER_MAX)
	monster_slam_cd = PackedFloat32Array(); monster_slam_cd.resize(D.MONSTER_MAX)
	monster_summoned = PackedByteArray(); monster_summoned.resize(D.MONSTER_MAX)
	monster_attack_t = PackedFloat32Array(); monster_attack_t.resize(D.MONSTER_MAX)

	proj_pos = PackedVector2Array(); proj_pos.resize(D.PROJECTILE_MAX)
	proj_prev = PackedVector2Array(); proj_prev.resize(D.PROJECTILE_MAX)
	proj_target_pos = PackedVector2Array(); proj_target_pos.resize(D.PROJECTILE_MAX)
	proj_dmg = PackedFloat32Array(); proj_dmg.resize(D.PROJECTILE_MAX)
	proj_splash = PackedFloat32Array(); proj_splash.resize(D.PROJECTILE_MAX)
	proj_stun = PackedFloat32Array(); proj_stun.resize(D.PROJECTILE_MAX)
	proj_t = PackedFloat32Array(); proj_t.resize(D.PROJECTILE_MAX)
	proj_dur = PackedFloat32Array(); proj_dur.resize(D.PROJECTILE_MAX)
	proj_kind = PackedInt32Array(); proj_kind.resize(D.PROJECTILE_MAX)
	proj_target = PackedInt32Array(); proj_target.resize(D.PROJECTILE_MAX)
	proj_alive = PackedByteArray(); proj_alive.resize(D.PROJECTILE_MAX)

	nest_uid = PackedInt32Array(); nest_uid.resize(D.DEPLOY_MAX)
	nest_type = PackedInt32Array(); nest_type.resize(D.DEPLOY_MAX)
	nest_level = PackedInt32Array(); nest_level.resize(D.DEPLOY_MAX)
	nest_cd = PackedFloat32Array(); nest_cd.resize(D.DEPLOY_MAX)
	nest_heal_cd = PackedFloat32Array(); nest_heal_cd.resize(D.DEPLOY_MAX)
	nest_alive = PackedInt32Array(); nest_alive.resize(D.DEPLOY_MAX)
	nest_anchor = PackedVector2Array(); nest_anchor.resize(D.DEPLOY_MAX)


func _clear_battle() -> void:
	_reset_arrays()
	nest_count = 0
	spawn_queue.clear()
	wave_index = -1
	wave_active = false
	wave_timer = 0.0
	coop_hp = D.COOP_MAX_HP
	battle_time = 0.0
	kills = 0
	leaked = 0
	boss_spawned = false


func _build_chickens() -> void:
	var f: Dictionary = D.formation_at(formation)
	var counts := {"iron": 0, "slinger": 0, "healer": 0}
	var distinct := {}
	var brave := false
	for uid in deployed_uids:
		var nest := roster_entry(uid)
		if nest.is_empty():
			continue
		var tid := String(nest["type"])
		distinct[tid] = true
		if counts.has(tid):
			counts[tid] = int(counts[tid]) + 1
		if String(nest.get("trait", "")) == "brave":
			brave = true
	var syn_iron: bool = int(counts["iron"]) >= 2
	var syn_slinger: bool = int(counts["slinger"]) >= 2
	var syn_healer: bool = int(counts["healer"]) >= 2
	var syn_mixed: bool = distinct.size() >= 3
	nest_count = mini(deployed_uids.size(), D.DEPLOY_MAX)
	var anchors: Array = f["anchors"]
	for ni in nest_count:
		var uid := deployed_uids[ni]
		var nest := roster_entry(uid)
		var tid := String(nest["type"])
		var t: Dictionary = D.type_by_id(tid)
		var tr: Dictionary = D.trait_by_id(String(nest.get("trait", "")))
		var level := int(nest["level"])
		var anchor: Vector2 = anchors[ni]
		anchor.x += float(t["prefer_x"])
		nest_uid[ni] = uid
		nest_type[ni] = D.type_index(tid)
		nest_level[ni] = level
		nest_cd[ni] = float(t["skill_cd"]) * 0.65
		nest_heal_cd[ni] = 0.8
		nest_anchor[ni] = anchor
		var base_hp := float(t["hp"]) * (1.0 + 0.22 * (level - 1))
		var base_atk := float(t["atk"]) * (1.0 + 0.20 * (level - 1))
		var base_int := float(t["interval"]) * maxf(0.5, 1.0 - 0.02 * (level - 1))
		var base_range := float(t["range"]) + 3.0 * (level - 1)
		var base_heal := float(t["heal"]) * (1.0 + 0.25 * (level - 1))
		base_hp *= float(tr.get("hp", 1.0))
		base_atk *= float(tr.get("atk", 1.0))
		base_int *= float(tr.get("interval", 1.0))
		base_range *= float(tr.get("range", 1.0))
		base_hp *= float(f["hp"])
		base_atk *= float(f["atk"])
		var ranged := tid in ["slinger", "healer", "bomber"]
		if ranged:
			base_range += float(f["range_add"])
			base_atk *= float(f["ranged_atk"])
		if syn_iron:
			base_hp *= 1.10
		if syn_slinger and tid == "slinger":
			base_atk *= 1.18
		if syn_healer and tid == "healer":
			base_heal *= 1.35
		if syn_mixed:
			base_int *= 0.92
		if brave:
			base_atk *= 1.08
		base_int = maxf(0.32, base_int)
		for j in D.SQUAD_SIZE:
			var ci := ni * D.SQUAD_SIZE + j
			var off: Vector2 = NEST_OFFSETS[j]
			var pos := anchor + off
			chicken_pos[ci] = pos
			chicken_prev[ci] = pos
			chicken_max_hp[ci] = base_hp
			chicken_hp[ci] = base_hp
			chicken_atk[ci] = base_atk
			chicken_interval[ci] = base_int
			chicken_range[ci] = base_range
			chicken_type[ci] = nest_type[ni]
			chicken_nest[ci] = ni
			chicken_alive[ci] = 1
			chicken_cd[ci] = 0.2 + 0.08 * j
			chicken_flash[ci] = 0.0
			chicken_attack_t[ci] = 0.0
			chicken_shield[ci] = 0.0
			chicken_shield_t[ci] = 0.0
			chicken_leech[ci] = float(tr.get("leech", 0.0))
			chicken_haste_t[ci] = 0.0
			chicken_hurt_t[ci] = 0.0
			nest_alive[ni] = D.SQUAD_SIZE
	for i in range(nest_count * D.SQUAD_SIZE, D.CHICKEN_MAX):
		chicken_alive[i] = 0


# ————————————————————————————————— 主步进 —————————————————————————————————

func tick(delta: float) -> void:
	if phase != PHASE_BATTLE or paused:
		return
	var dt := minf(delta, 0.1) * speed
	var steps := 0
	while dt > 0.00001 and steps < 12:
		var step := minf(dt, 1.0 / 60.0)
		_step(step)
		dt -= step
		steps += 1
		if phase != PHASE_BATTLE:
			break


func advance(seconds: float, step: float = 1.0 / 60.0) -> void:
	var left := seconds
	while left > 0.00001 and phase == PHASE_BATTLE:
		var s := minf(left, step)
		_step(s)
		left -= s


func _step(dt: float) -> void:
	battle_time += dt
	_update_waves(dt)
	_update_nests(dt)
	_update_chickens(dt)
	_update_monsters(dt)
	_update_projectiles(dt)
	_update_decays(dt)
	_check_battle_end()


func _update_waves(dt: float) -> void:
	if not wave_active:
		if wave_timer > 0.0:
			wave_timer -= dt
			if wave_timer <= 0.0:
				_start_next_wave()
		return
	wave_timer += dt
	var i := 0
	while i < spawn_queue.size():
		var item: Dictionary = spawn_queue[i]
		if float(item["time"]) <= wave_timer:
			_spawn_monster(String(item["type"]))
			spawn_queue.remove_at(i)
		else:
			i += 1


func _start_next_wave() -> void:
	wave_index += 1
	if wave_index >= D.MAX_WAVES:
		return
	var wave: Dictionary = D.WAVES[wave_index]
	var groups: Array = wave["groups"]
	spawn_queue.clear()
	for g in groups:
		var count := int(g["count"])
		var gap := float(g["gap"])
		var start := float(g["start"])
		for k in count:
			spawn_queue.append({"type": String(g["type"]), "time": start + gap * k})
	spawn_queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["time"]) < float(b["time"]))
	wave_timer = 0.0
	wave_active = true
	events.append({"kind": "wave_start", "wave": wave_index + 1, "label": String(wave["label"]),
		"boss": wave_index == D.MAX_WAVES - 1})


func _spawn_monster(type_id: String) -> void:
	var slot := -1
	for i in D.MONSTER_MAX:
		if monster_alive[i] == 0:
			slot = i
			break
	if slot < 0:
		return
	var m: Dictionary = D.monster_by_id(type_id)
	var midx := D.monster_index(type_id)
	var hp_scale := 1.0 + 0.08 * maxi(0, wave_index)
	var atk_scale := 1.0 + 0.05 * maxi(0, wave_index)
	var spawn := D.PATH[0] + Vector2(0, rng.randf_range(-26.0, 26.0))
	monster_pos[slot] = spawn
	monster_prev[slot] = spawn
	monster_hp[slot] = float(m["hp"]) * hp_scale
	monster_max_hp[slot] = monster_hp[slot]
	monster_atk[slot] = float(m["atk"]) * atk_scale
	monster_interval[slot] = float(m["interval"])
	monster_range[slot] = float(m["range"])
	monster_speed[slot] = float(m["speed"])
	monster_cd[slot] = 0.5
	monster_type[slot] = midx
	monster_alive[slot] = 1
	monster_flash[slot] = 0.0
	monster_stun[slot] = 0.0
	monster_knock[slot] = 0.0
	monster_lane[slot] = rng.randf_range(-24.0, 24.0)
	monster_path[slot] = 1
	monster_windup[slot] = 0.0
	monster_slam_cd[slot] = 4.0
	monster_summoned[slot] = 0
	monster_attack_t[slot] = 0.0
	if type_id == "boss":
		boss_spawned = true
		monster_lane[slot] = 0.0
		monster_pos[slot] = Vector2(1250, 356)
	events.append({"kind": "spawn", "idx": slot, "type": midx, "pos": monster_pos[slot]})


# ————————————————————————————————— 鸡群 —————————————————————————————————

func _update_nests(dt: float) -> void:
	for ni in nest_count:
		nest_cd[ni] -= dt
		if nest_alive[ni] <= 0:
			continue
		if nest_cd[ni] <= 0.0 and _try_nest_skill(ni):
			nest_cd[ni] = float(D.TYPES[nest_type[ni]]["skill_cd"])
		if nest_type[ni] == D.type_index("healer"):
			nest_heal_cd[ni] -= dt
			if nest_heal_cd[ni] <= 0.0:
				nest_heal_cd[ni] = 2.6
				_passive_heal(ni)


func _try_nest_skill(ni: int) -> bool:
	var tid := nest_type[ni]
	var anchor := nest_anchor[ni]
	var level := nest_level[ni]
	var base_atk := float(D.TYPES[tid]["atk"]) * (1.0 + 0.20 * (level - 1))
	if tid == D.type_index("iron"):
		if _nearest_monster(anchor, 360.0) < 0:
			return false
		for j in D.SQUAD_SIZE:
			var ci := ni * D.SQUAD_SIZE + j
			if chicken_alive[ci] == 1:
				chicken_shield[ci] = chicken_max_hp[ci] * 0.40
				chicken_shield_t[ci] = 4.0
		events.append({"kind": "skill", "type": tid, "pos": anchor, "skill": "铁壁"})
		events.append({"kind": "toast", "text": "铁羽卫：铁壁！"})
		return true
	if tid == D.type_index("pecker"):
		var target := _nearest_monster(anchor, 140.0)
		if target < 0:
			return false
		var dmg := base_atk * 3.2
		_damage_monster(target, dmg, -1)
		events.append({"kind": "skill", "type": tid, "pos": anchor, "skill": "三连啄",
			"target": monster_pos[target]})
		return true
	if tid == D.type_index("slinger"):
		var target := _nearest_monster(anchor, float(chicken_range[ni * D.SQUAD_SIZE]) + 40.0)
		if target < 0:
			return false
		var line_y := monster_pos[target].y
		var hits := 0
		for mi in D.MONSTER_MAX:
			if monster_alive[mi] == 0:
				continue
			var mp := monster_pos[mi]
			if mp.x >= anchor.x - 20.0 and mp.x <= anchor.x + 460.0 and absf(mp.y - line_y) <= 74.0:
				_damage_monster(mi, base_atk * 1.8, -1)
				hits += 1
				if hits >= 4:
					break
		events.append({"kind": "skill", "type": tid, "pos": anchor, "skill": "穿云箭",
			"target": monster_pos[target] if target >= 0 else anchor + Vector2(220, 0)})
		return true
	if tid == D.type_index("healer"):
		for ci in D.CHICKEN_MAX:
			if chicken_alive[ci] == 1:
				_heal_chicken(ci, chicken_max_hp[ci] * 0.15 + 8.0)
				chicken_haste_t[ci] = maxf(chicken_haste_t[ci], 4.0)
		events.append({"kind": "skill", "type": tid, "pos": anchor, "skill": "咕咕鼓舞"})
		events.append({"kind": "toast", "text": "药草鸡：咕咕鼓舞！"})
		return true
	if tid == D.type_index("bomber"):
		var best := -1
		var best_count := -1
		for mi in D.MONSTER_MAX:
			if monster_alive[mi] == 0:
				continue
			if monster_pos[mi].distance_to(anchor) > 360.0:
				continue
			var c := 0
			for mj in D.MONSTER_MAX:
				if monster_alive[mj] == 1 and monster_pos[mi].distance_to(monster_pos[mj]) <= 100.0:
					c += 1
			if c > best_count:
				best_count = c
				best = mi
		if best < 0:
			return false
		_spawn_bomb(anchor + Vector2(0, -6), monster_pos[best], base_atk * 2.2, 100.0, 0.8)
		events.append({"kind": "skill", "type": tid, "pos": anchor, "skill": "轰天大爆"})
		return true
	return false


func _update_chickens(dt: float) -> void:
	for ci in D.CHICKEN_MAX:
		if chicken_alive[ci] == 0:
			continue
		chicken_prev[ci] = chicken_pos[ci]
		chicken_cd[ci] -= dt
		chicken_flash[ci] = maxf(0.0, chicken_flash[ci] - dt)
		chicken_attack_t[ci] = maxf(0.0, chicken_attack_t[ci] - dt)
		chicken_shield_t[ci] = maxf(0.0, chicken_shield_t[ci] - dt)
		if chicken_shield_t[ci] <= 0.0:
			chicken_shield[ci] = 0.0
		chicken_haste_t[ci] = maxf(0.0, chicken_haste_t[ci] - dt)
		chicken_hurt_t[ci] = maxf(0.0, chicken_hurt_t[ci] - dt)
		var tid := chicken_type[ci]
		if tid == D.type_index("healer"):
			if chicken_cd[ci] <= 0.0:
				var target := _lowest_chicken()
				if target >= 0 and chicken_hp[target] < chicken_max_hp[target] - 0.5:
					var heal := float(D.TYPES[tid]["heal"]) * (1.0 + 0.25 * (nest_level[chicken_nest[ci]] - 1))
					_heal_chicken(target, heal * (1.35 if _syn_healer() else 1.0))
					chicken_cd[ci] = chicken_interval[ci]
					events.append({"kind": "heal", "from": ci, "to": target,
						"pos": chicken_pos[target]})
			continue
		var target := _nearest_monster(chicken_pos[ci], chicken_range[ci])
		if target < 0:
			continue
		if chicken_cd[ci] > 0.0:
			continue
		var haste_mult := 0.8 if chicken_haste_t[ci] > 0.0 else 1.0
		var interval := chicken_interval[ci] * haste_mult
		chicken_cd[ci] = interval
		chicken_attack_t[ci] = 0.22
		var dmg := chicken_atk[ci]
		if tid == D.type_index("slinger"):
			_spawn_arrow(chicken_pos[ci], target, dmg)
			events.append({"kind": "attack", "idx": ci, "type": tid, "target": target,
				"pos": chicken_pos[ci]})
		elif tid == D.type_index("bomber"):
			_spawn_bomb(chicken_pos[ci], monster_pos[target], dmg, 62.0, 0.0)
			events.append({"kind": "attack", "idx": ci, "type": tid, "target": target,
				"pos": chicken_pos[ci]})
		else:
			_damage_monster(target, dmg, ci)
			events.append({"kind": "attack", "idx": ci, "type": tid, "target": target,
				"pos": chicken_pos[ci]})
			if chicken_leech[ci] > 0.0:
				_heal_chicken(ci, dmg * chicken_leech[ci])


func _passive_heal(ni: int) -> void:
	var target := _lowest_chicken()
	if target < 0:
		return
	if chicken_hp[target] >= chicken_max_hp[target] - 0.5:
		return
	var heal := 14.0 * (1.0 + 0.25 * (nest_level[ni] - 1))
	if _syn_healer():
		heal *= 1.35
	_heal_chicken(target, heal)
	events.append({"kind": "heal", "from": -1, "to": target, "pos": chicken_pos[target]})


func _syn_healer() -> bool:
	for s in synergy_status():
		if String(s["id"]) == "healer2":
			return bool(s["active"])
	return false


func _lowest_chicken() -> int:
	var best := -1
	var best_frac := 2.0
	for ci in D.CHICKEN_MAX:
		if chicken_alive[ci] == 0:
			continue
		var frac := chicken_hp[ci] / maxf(1.0, chicken_max_hp[ci])
		if frac < best_frac:
			best_frac = frac
			best = ci
	return best


func _heal_chicken(ci: int, amount: float) -> void:
	if chicken_alive[ci] == 0:
		return
	chicken_hp[ci] = minf(chicken_max_hp[ci], chicken_hp[ci] + amount)


func _nearest_monster(from: Vector2, radius: float) -> int:
	var best := -1
	var best_d := radius * radius
	for mi in D.MONSTER_MAX:
		if monster_alive[mi] == 0:
			continue
		var d := from.distance_squared_to(monster_pos[mi])
		if d <= best_d:
			best_d = d
			best = mi
	return best


func _damage_chicken(ci: int, amount: float) -> void:
	if chicken_alive[ci] == 0:
		return
	chicken_flash[ci] = 0.12
	chicken_hurt_t[ci] = 0.25
	var left := amount
	if chicken_shield[ci] > 0.0:
		var absorbed := minf(chicken_shield[ci], left)
		chicken_shield[ci] -= absorbed
		left -= absorbed
		if chicken_shield[ci] <= 0.0:
			chicken_shield_t[ci] = 0.0
	chicken_hp[ci] -= left
	events.append({"kind": "chicken_hit", "idx": ci, "pos": chicken_pos[ci]})
	if chicken_hp[ci] <= 0.0:
		chicken_hp[ci] = 0.0
		chicken_alive[ci] = 0
		var ni := chicken_nest[ci]
		nest_alive[ni] = maxi(0, nest_alive[ni] - 1)
		events.append({"kind": "chicken_dead", "idx": ci, "type": chicken_type[ci],
			"pos": chicken_pos[ci]})


# ————————————————————————————————— 魔物 —————————————————————————————————

func _update_monsters(dt: float) -> void:
	for mi in D.MONSTER_MAX:
		if monster_alive[mi] == 0:
			continue
		monster_prev[mi] = monster_pos[mi]
		monster_flash[mi] = maxf(0.0, monster_flash[mi] - dt)
		monster_attack_t[mi] = maxf(0.0, monster_attack_t[mi] - dt)
		var stun := monster_stun[mi]
		if stun > 0.0:
			monster_stun[mi] = maxf(0.0, stun - dt)
			continue
		if monster_knock[mi] > 0.0:
			monster_pos[mi].x += monster_knock[mi] * dt * 6.0
			monster_knock[mi] = maxf(0.0, monster_knock[mi] - dt * 4.0)
			continue
		var tid := monster_type[mi]
		if tid == D.monster_index("boss"):
			_update_boss(mi, dt)
			continue
		var block := _nearest_chicken(monster_pos[mi], monster_range[mi] + 16.0)
		if block >= 0:
			monster_cd[mi] -= dt
			if monster_cd[mi] <= 0.0:
				monster_cd[mi] = monster_interval[mi]
				monster_attack_t[mi] = 0.25
				_damage_chicken(block, monster_atk[mi])
				events.append({"kind": "monster_attack", "idx": mi, "type": tid,
					"target": block, "pos": monster_pos[mi]})
		else:
			_move_monster(mi, dt)


func _update_boss(mi: int, dt: float) -> void:
	var boss_pos := monster_pos[mi]
	# 50% 召小弟（只一次）
	if monster_summoned[mi] == 0 and monster_hp[mi] <= monster_max_hp[mi] * 0.5:
		monster_summoned[mi] = 1
		for k in 4:
			var slot := _free_monster_slot()
			if slot < 0:
				break
			var off := Vector2(-46 + 28 * k, (k % 2) * 30 - 14)
			_spawn_summon(slot, "slime", boss_pos + off)
		events.append({"kind": "boss_summon", "pos": boss_pos})
		events.append({"kind": "toast", "text": "荒原角王咆哮，召唤了帮手！"})
	# 近身重砸（先判超大范围，抬手期间不移动）
	var slam_near := _nearest_chicken(boss_pos, 165.0)
	if slam_near >= 0:
		monster_slam_cd[mi] -= dt
		if monster_slam_cd[mi] <= 0.0 and monster_windup[mi] <= 0.0:
			monster_windup[mi] = 0.85
			events.append({"kind": "boss_telegraph", "pos": boss_pos})
			events.append({"kind": "shake", "mag": 4.0})
		if monster_windup[mi] > 0.0:
			monster_windup[mi] -= dt
			if monster_windup[mi] <= 0.0:
				monster_slam_cd[mi] = 5.5
				for ci in D.CHICKEN_MAX:
					if chicken_alive[ci] == 1 and chicken_pos[ci].distance_to(boss_pos) <= 140.0:
						_damage_chicken(ci, monster_atk[mi] * 0.9)
				events.append({"kind": "boss_slam", "pos": boss_pos})
				events.append({"kind": "shake", "mag": 9.0})
			return
	# 近战：只有真正进范围才停步，否则继续沿路压上
	var near := _nearest_chicken(boss_pos, monster_range[mi] + 20.0)
	if near >= 0:
		monster_cd[mi] -= dt
		if monster_cd[mi] <= 0.0:
			monster_cd[mi] = monster_interval[mi]
			monster_attack_t[mi] = 0.3
			_damage_chicken(near, monster_atk[mi])
			events.append({"kind": "monster_attack", "idx": mi, "type": monster_type[mi],
				"target": near, "pos": boss_pos})
	else:
		_move_monster(mi, dt)


func _nearest_chicken(from: Vector2, radius: float) -> int:
	var best := -1
	var best_d := radius * radius
	for ci in D.CHICKEN_MAX:
		if chicken_alive[ci] == 0:
			continue
		var d := from.distance_squared_to(chicken_pos[ci])
		if d <= best_d:
			best_d = d
			best = ci
	return best


func _move_monster(mi: int, dt: float) -> void:
	var path_idx := monster_path[mi]
	if path_idx >= D.PATH.size():
		_reach_coop(mi)
		return
	var target: Vector2 = D.PATH[path_idx] + Vector2(0, monster_lane[mi])
	var pos := monster_pos[mi]
	var to := target - pos
	var dist := to.length()
	var step := monster_speed[mi] * dt
	if dist <= step or dist < 4.0:
		monster_pos[mi] = target
		monster_path[mi] = path_idx + 1
	else:
		monster_pos[mi] = pos + to / dist * step
	if monster_pos[mi].x <= 180.0:
		_reach_coop(mi)


func _reach_coop(mi: int) -> void:
	if monster_alive[mi] == 0:
		return
	var tid := monster_type[mi]
	var m: Dictionary = D.MONSTERS[tid]
	var dmg := int(m["leak"])
	coop_hp = maxi(0, coop_hp - dmg)
	leaked += 1
	monster_alive[mi] = 0
	events.append({"kind": "leak", "idx": mi, "type": tid, "damage": dmg,
		"pos": Vector2(178, 360)})
	events.append({"kind": "shake", "mag": 7.0})
	if coop_hp <= 0:
		_finish(false)


func _free_monster_slot() -> int:
	for i in D.MONSTER_MAX:
		if monster_alive[i] == 0:
			return i
	return -1


func _spawn_summon(slot: int, type_id: String, pos: Vector2) -> void:
	var m: Dictionary = D.monster_by_id(type_id)
	var midx := D.monster_index(type_id)
	var hp_scale := 1.0 + 0.08 * maxi(0, wave_index)
	monster_pos[slot] = pos
	monster_prev[slot] = pos
	monster_hp[slot] = float(m["hp"]) * hp_scale
	monster_max_hp[slot] = monster_hp[slot]
	monster_atk[slot] = float(m["atk"]) * (1.0 + 0.05 * maxi(0, wave_index))
	monster_interval[slot] = float(m["interval"])
	monster_range[slot] = float(m["range"])
	monster_speed[slot] = float(m["speed"])
	monster_cd[slot] = 0.6
	monster_type[slot] = midx
	monster_alive[slot] = 1
	monster_flash[slot] = 0.0
	monster_stun[slot] = 0.0
	monster_knock[slot] = 0.0
	monster_lane[slot] = 0.0
	monster_path[slot] = D.PATH.size() - 2
	monster_windup[slot] = 0.0
	monster_slam_cd[slot] = 99.0
	monster_summoned[slot] = 1
	monster_attack_t[slot] = 0.0
	events.append({"kind": "spawn", "idx": slot, "type": midx, "pos": pos})


func _damage_monster(mi: int, amount: float, source_ci: int) -> void:
	if monster_alive[mi] == 0:
		return
	monster_hp[mi] -= amount
	monster_flash[mi] = 0.1
	var dir := 1.0
	if source_ci >= 0 and source_ci < D.CHICKEN_MAX:
		dir = signf(monster_pos[mi].x - chicken_pos[source_ci].x)
	if monster_type[mi] == D.monster_index("boss"):
		monster_knock[mi] = 0.0   # 首领不吃击退/硬直，否则会被远程永久钉在射程边缘
	else:
		monster_knock[mi] = dir * 1.2
	events.append({"kind": "hit", "idx": mi, "dmg": amount, "pos": monster_pos[mi]})
	if monster_hp[mi] <= 0.0:
		monster_hp[mi] = 0.0
		monster_alive[mi] = 0
		var m: Dictionary = D.MONSTERS[monster_type[mi]]
		kills += 1
		var reward := int(m["reward"])
		grain_earned += reward
		events.append({"kind": "monster_dead", "idx": mi, "type": monster_type[mi],
			"pos": monster_pos[mi], "reward": reward})
		if monster_type[mi] == D.monster_index("boss"):
			events.append({"kind": "boss_dead", "pos": monster_pos[mi]})
			events.append({"kind": "shake", "mag": 12.0})


# ————————————————————————————————— 投射物 —————————————————————————————————

func _spawn_arrow(from: Vector2, target: int, dmg: float) -> void:
	var slot := _free_proj_slot()
	if slot < 0:
		return
	proj_pos[slot] = from + Vector2(20, -12)
	proj_prev[slot] = proj_pos[slot]
	proj_target[slot] = target
	proj_target_pos[slot] = monster_pos[target]
	proj_dmg[slot] = dmg
	proj_splash[slot] = 0.0
	proj_stun[slot] = 0.0
	proj_t[slot] = 0.0
	proj_dur[slot] = 0.0
	proj_kind[slot] = 0
	proj_alive[slot] = 1


func _spawn_bomb(from: Vector2, target: Vector2, dmg: float, splash: float, stun: float) -> void:
	var slot := _free_proj_slot()
	if slot < 0:
		return
	proj_pos[slot] = from
	proj_prev[slot] = from
	proj_target[slot] = -1
	proj_target_pos[slot] = target
	proj_dmg[slot] = dmg
	proj_splash[slot] = splash
	proj_stun[slot] = stun
	proj_t[slot] = 0.0
	proj_dur[slot] = maxf(0.35, from.distance_to(target) / 520.0)
	proj_kind[slot] = 1
	proj_alive[slot] = 1
	events.append({"kind": "lob", "pos": from, "target": target})


func _free_proj_slot() -> int:
	for i in D.PROJECTILE_MAX:
		if proj_alive[i] == 0:
			return i
	return -1


func _update_projectiles(dt: float) -> void:
	for pi in D.PROJECTILE_MAX:
		if proj_alive[pi] == 0:
			continue
		proj_prev[pi] = proj_pos[pi]
		if proj_kind[pi] == 0:
			var mi := proj_target[pi]
			if mi < 0 or monster_alive[mi] == 0:
				proj_alive[pi] = 0
				continue
			var dest := monster_pos[mi] + Vector2(0, -10)
			var to := dest - proj_pos[pi]
			var step := 560.0 * dt
			if to.length() <= step:
				proj_pos[pi] = dest
				_damage_monster(mi, proj_dmg[pi], -1)
				proj_alive[pi] = 0
				events.append({"kind": "arrow_hit", "pos": dest})
			else:
				proj_pos[pi] += to.normalized() * step
		else:
			proj_t[pi] += dt
			var f := clampf(proj_t[pi] / maxf(0.01, proj_dur[pi]), 0.0, 1.0)
			proj_pos[pi] = proj_prev[pi].lerp(proj_target_pos[pi], f)
			if f >= 1.0:
				proj_alive[pi] = 0
				var center := proj_target_pos[pi]
				for mi in D.MONSTER_MAX:
					if monster_alive[mi] == 0:
						continue
					if monster_pos[mi].distance_to(center) <= proj_splash[pi]:
						_damage_monster(mi, proj_dmg[pi], -1)
						if proj_stun[pi] > 0.0:
							monster_stun[mi] = maxf(monster_stun[mi], proj_stun[pi])
				events.append({"kind": "explode", "pos": center,
					"splash": proj_splash[pi]})


func _update_decays(dt: float) -> void:
	for mi in D.MONSTER_MAX:
		if monster_alive[mi] == 0:
			continue
		if monster_type[mi] == D.monster_index("boss"):
			continue
		# 小怪被击退后仍然要能回到路径；这里不做额外处理，x 由移动自然修正。
	pass


# ————————————————————————————————— 结算 —————————————————————————————————

func _check_battle_end() -> void:
	if phase != PHASE_BATTLE:
		return
	if coop_hp <= 0:
		_finish(false)
		return
	if not wave_active:
		return
	if not spawn_queue.is_empty():
		return
	if _alive_monsters() > 0:
		return
	wave_active = false
	wave_timer = D.WAVE_GAP
	var wave_bonus := 4 + wave_index + 1
	grain_earned += wave_bonus
	events.append({"kind": "wave_clear", "wave": wave_index + 1, "bonus": wave_bonus})
	if wave_index >= D.MAX_WAVES - 1:
		_finish(true)


func _finish(win: bool) -> void:
	if phase != PHASE_BATTLE:
		return
	phase = PHASE_RESULT
	result = "win" if win else "lose"
	battle_bonus = 20 if win else 0
	grain += grain_earned + battle_bonus
	events.append({"kind": "battle_end", "win": win, "earned": grain_earned,
		"bonus": battle_bonus, "time": battle_time, "kills": kills, "leaked": leaked})
	events.append({"kind": "result", "win": win})


func _alive_monsters() -> int:
	var n := 0
	for i in D.MONSTER_MAX:
		if monster_alive[i] == 1:
			n += 1
	return n


func alive_monsters() -> int:
	return _alive_monsters()


func alive_chickens() -> int:
	var n := 0
	for i in D.CHICKEN_MAX:
		if chicken_alive[i] == 1:
			n += 1
	return n


func peak_units() -> int:
	return D.CHICKEN_MAX + _alive_monsters()


func wave_number() -> int:
	return clampi(wave_index + 1, 0, D.MAX_WAVES)


func nest_hp_frac(ni: int) -> float:
	if ni < 0 or ni >= nest_count:
		return 0.0
	var total := 0.0
	var mx := 0.0
	for j in D.SQUAD_SIZE:
		var ci := ni * D.SQUAD_SIZE + j
		total += maxf(0.0, chicken_hp[ci])
		mx += chicken_max_hp[ci]
	return clampf(total / maxf(1.0, mx), 0.0, 1.0)


func battle_squad_info() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ni in nest_count:
		var uid := nest_uid[ni]
		var nest := roster_entry(uid)
		if nest.is_empty():
			continue
		out.append({
			"uid": uid, "type": String(nest["type"]), "type_idx": nest_type[ni],
			"name": String(nest["name"]), "level": nest_level[ni],
			"alive": nest_alive[ni], "size": D.SQUAD_SIZE,
			"trait": String(nest.get("trait", ""))
		})
	return out


func take_events() -> Array[Dictionary]:
	var out := events
	events = []
	return out


# ————————————————————————————————— 调试 / 工具 —————————————————————————————————

func debug_grant(amount: int) -> void:
	grain += amount


func debug_add_nest(type_id: String, level: int = 1, trait_id: String = "") -> Dictionary:
	var t := trait_id if trait_id != "" else _roll_trait()
	return _add_nest(type_id, level, t, false)


func debug_setup_demo_roster() -> void:
	roster.clear()
	deployed_uids.clear()
	grain = 180
	var demo := [
		["iron", 3, "sturdy"], ["pecker", 3, "swift"], ["slinger", 3, "sharp"],
		["healer", 2, "farsight"], ["bomber", 3, "leech"], ["iron", 2, "brave"],
		["pecker", 2, "sharp"], ["healer", 2, "sturdy"]
	]
	for d in demo:
		_add_nest(String(d[0]), int(d[1]), String(d[2]), false)
	for i in mini(6, roster.size()):
		deployed_uids.append(int(roster[i]["uid"]))
	events.clear()


func debug_start_wave(wave: int) -> void:
	if phase != PHASE_BATTLE:
		return
	wave_index = clampi(wave - 2, -1, D.MAX_WAVES - 2)
	wave_active = false
	wave_timer = 0.0
	spawn_queue.clear()
	for i in D.MONSTER_MAX:
		monster_alive[i] = 0
	_start_next_wave()
	wave_timer = 0.0


func debug_spawn_monster(type_id: String, at: Vector2) -> int:
	var slot := _free_monster_slot()
	if slot < 0:
		return -1
	_spawn_monster(type_id)
	# _spawn_monster 会找空位；把刚生成的那只挪到指定位置。
	var mi := -1
	for i in D.MONSTER_MAX:
		if monster_alive[i] == 1 and monster_pos[i].distance_to(D.PATH[0]) < 80.0:
			mi = i
	if mi >= 0:
		monster_pos[mi] = at
		monster_prev[mi] = at
		monster_path[mi] = D.PATH.size() - 1
		monster_lane[mi] = 0.0
	return mi


func debug_damage_monster(idx: int, dmg: float) -> void:
	_damage_monster(idx, dmg, -1)


func debug_damage_chicken(idx: int, dmg: float) -> void:
	_damage_chicken(idx, dmg)


func debug_kill_all_monsters() -> void:
	for i in D.MONSTER_MAX:
		if monster_alive[i] == 1:
			_damage_monster(i, 999999.0, -1)
	spawn_queue.clear()


func debug_set_coop_hp(value: int) -> void:
	coop_hp = clampi(value, 0, D.COOP_MAX_HP)
	if coop_hp <= 0:
		_finish(false)


func debug_finish(win: bool) -> void:
	_finish(win)


func debug_time_scale(value: float) -> void:
	speed = value
