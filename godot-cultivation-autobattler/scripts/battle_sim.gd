class_name BattleSim
extends RefCounted
## 《拾烬行》headless deterministic battle simulation (T-20261128-003).
## Design-space pixels: 1080x2400, 1 m = 60 px. No rendering, no Node dependency,
## so tools/smoke_cultivation.gd can run full rounds headlessly.
##
## Rules follow docs/design/cultivation-autobattler-brief.md:
## - 3 allies, 4 mob types + boss, 5 waves (boss at 52s), 90s limit
## - greedy_on_cd skills, manual cast, trust/auto, x1/x2
## - armor %, burn ignores armor, ±5% damage variance with seeded RNG.

const M := 60.0
const DESIGN_W := 1080.0
const DESIGN_H := 2400.0
const MAX_ENEMIES := 14
const SEPARATION_PX := 36.0
const ARENA_MIN_X := 70.0
const ARENA_MAX_X := 1010.0
const ALLY_MIN_Y := 950.0
const ALLY_MAX_Y := 1780.0
const ENEMY_MIN_Y := 470.0
const ENEMY_MAX_Y := 1770.0
const ALLY_AGGRO_PX := 620.0

static var _cfg_cache: Dictionary = {}

var stage: Dictionary = {}
var ui: Dictionary = {}
var unit_cfg: Dictionary = {}
var skill_cfg: Dictionary = {}
var wave_cfg: Array = []

var allies: Array = []
var enemies: Array = []
var boss: Dictionary = {}
var projectiles: Array = []
var ground_burns: Array = []
var events: Array = []

var time := 0.0
var time_limit := 90.0
var speed := 1.0
var running := false
var result := ""
var result_reason := ""
var seed_value := 20261128
var auto_on := true
var trust_on := false
var boss_spawned := false
var boss_core_done := false
var stats := {}

var rng := RandomNumberGenerator.new()
var _wave_states: Array = []
var _pending_spawns: Array = []
var _prev_alive := 0
var _last_spawned_wave := 0
var _last_clear_wave := 0
var _wipe_timer := -1.0
var _wipe_reported := false
var _next_id := 0


func _init(seed_override: int = 0) -> void:
	var cfg := load_config()
	stage = cfg["stage"]
	ui = cfg["ui"]
	unit_cfg = cfg["units"]
	skill_cfg = cfg["skills"]
	wave_cfg = cfg["waves"]
	seed_value = seed_override if seed_override != 0 else int(stage.get("seed", 20261128))
	reset()


static func load_config() -> Dictionary:
	if not _cfg_cache.is_empty():
		return _cfg_cache
	var units: Dictionary = _read_json("res://data/units.json")
	var skills_doc: Dictionary = _read_json("res://data/skills.json")
	var waves_doc: Dictionary = _read_json("res://data/waves.json")
	var stage_doc: Dictionary = _read_json("res://data/stage_1_7.json")
	var ui_doc: Dictionary = _read_json("res://data/ui_text.json")
	var skills := {}
	for s in skills_doc.get("skills", []):
		skills[s["id"]] = s
	_cfg_cache = {
		"stage": stage_doc,
		"units": units,
		"skills": skills,
		"waves": waves_doc.get("waves", []),
		"ui": ui_doc,
	}
	return _cfg_cache


static func _read_json(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("BattleSim: cannot read " + path)
		return {}
	var parsed = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	push_error("BattleSim: bad JSON " + path)
	return {}


# ---------------------------------------------------------------------------
# lifecycle
# ---------------------------------------------------------------------------
func reset() -> void:
	time = 0.0
	time_limit = float(stage.get("time_limit_sec", 90))
	running = true
	result = ""
	result_reason = ""
	boss_spawned = false
	boss_core_done = false
	allies.clear()
	enemies.clear()
	boss = {}
	projectiles.clear()
	ground_burns.clear()
	events.clear()
	_wave_states.clear()
	_pending_spawns.clear()
	_prev_alive = 0
	_last_spawned_wave = 0
	_last_clear_wave = 0
	_wipe_timer = -1.0
	_wipe_reported = false
	_next_id = 0
	stats = {"damage": 0.0, "heal": 0.0, "kills": 0, "skills": 0, "boss_summon": 0, "burns": 0}
	rng.seed = seed_value
	for a in unit_cfg.get("allies", []):
		allies.append(_make_ally(a))
	for w in wave_cfg:
		_wave_states.append({"wave": w, "fired": false, "spawned": false})
	events.append({"type": "battle_start"})


func reseed(new_seed: int) -> void:
	seed_value = new_seed
	reset()


func set_speed(v: float) -> void:
	speed = 2.0 if v >= 1.5 else 1.0


func set_auto(v: bool) -> void:
	auto_on = v
	if not auto_on and trust_on:
		trust_on = false


func set_trust(v: bool) -> void:
	trust_on = v
	if trust_on:
		auto_on = true


func is_settled() -> bool:
	return result != ""


func tick(real_dt: float) -> void:
	if not running:
		return
	var remaining := real_dt * speed
	if remaining <= 0.0:
		return
	# Large debug jumps are split into small steps; one frame never skips a hit.
	while remaining > 0.0001:
		var step := minf(remaining, 0.05)
		_step(step)
		remaining -= step
		if not running:
			break


func _step(dt: float) -> void:
	time = minf(time + dt, time_limit)
	_tick_wave_spawns(dt)
	if not running:
		return
	_tick_common_all(dt)
	_tick_allies(dt)
	if not running:
		return
	_tick_enemies(dt)
	_tick_boss(dt)
	_tick_projectiles(dt)
	_tick_ground_burns(dt)
	_separate_units()
	_check_wipe(dt)
	_check_result()
	var alive_now := alive_enemy_count()
	if alive_now == 0 and _prev_alive > 0:
		_on_all_enemies_cleared()
	_prev_alive = alive_now


func take_events() -> Array:
	var out := events.duplicate()
	events.clear()
	return out


# ---------------------------------------------------------------------------
# unit factories
# ---------------------------------------------------------------------------
func _make_ally(c: Dictionary) -> Dictionary:
	var nx := float(c["formation_norm"][0])
	var ny := float(c["formation_norm"][1])
	var x := nx * DESIGN_W
	var y := ny * DESIGN_H
	return {
		"id": str(c["id"]), "cfg": c, "cfg_id": str(c["id"]),
		"display_name": c["display_name"], "role": c.get("role", ""),
		"faction": "ally", "is_boss": false,
		"x": x, "y": y, "home_x": x, "home_y": y,
		"hp": float(c["max_hp"]), "max_hp": float(c["max_hp"]),
		"atk": float(c["atk"]), "armor": float(c.get("armor_pct", 0.0)),
		"atk_interval": float(c["attack_interval_sec"]), "attack_cd": 0.0,
		"range_px": float(c["range_m"]) * M, "speed_px": float(c["move_speed_mps"]) * M,
		"display_h": float(c.get("display_h", 220)),
		"alive": true, "target_id": "", "facing": 1.0,
		"skill_id": str(c.get("skill_id", "")), "skill_cd": 0.0, "cast": {},
		"shield": 0.0, "shield_t": 0.0, "dr": 0.0, "dr_t": 0.0,
		"taunt_t": 0.0, "taunt_src": "",
		"burn_dps": 0.0, "burn_t": 0.0, "burn_tick": 0.0, "burn_src": "",
		"windup_t": 0.0, "fuse_t": 0.0, "fuse_active": false,
		"dead_t": 0.0, "wave_index": -1,
	}


func _make_enemy(c: Dictionary, x: float, y: float, wave_index: int, is_boss: bool = false) -> Dictionary:
	var hp := float(c["max_hp"])
	var uid := "boss" if is_boss else "e%d" % _next_id
	_next_id += 1
	return {
		"id": uid, "cfg": c, "cfg_id": str(c["id"]),
		"display_name": c["display_name"], "role": c.get("role", ""),
		"faction": "enemy", "is_boss": is_boss,
		"x": x, "y": y, "home_x": x, "home_y": y,
		"hp": hp, "max_hp": hp,
		"atk": float(c["atk"]), "armor": float(c.get("armor_pct", 0.0)),
		"atk_interval": float(c.get("attack_interval_sec", 1.0)), "attack_cd": 0.0,
		"range_px": float(c.get("range_m", 1.0)) * M,
		"speed_px": float(c.get("move_speed_mps", 1.0)) * M,
		"display_h": float(c.get("display_h", 200)),
		"alive": true, "target_id": "", "facing": 1.0,
		"skill_id": "", "skill_cd": 0.0, "cast": {},
		"shield": 0.0, "shield_t": 0.0, "dr": 0.0, "dr_t": 0.0,
		"taunt_t": 0.0, "taunt_src": "",
		"burn_dps": 0.0, "burn_t": 0.0, "burn_tick": 0.0, "burn_src": "",
		"windup_t": 0.0, "fuse_t": 0.0, "fuse_active": false,
		"dead_t": 0.0, "wave_index": wave_index,
		"intro_t": 1.2 if is_boss else 0.0,
		"molten_cd": 0.0, "pulse_cd": 0.0,
	}


# ---------------------------------------------------------------------------
# waves / boss spawn
# ---------------------------------------------------------------------------
func _tick_wave_spawns(dt: float) -> void:
	for st in _wave_states:
		if st["fired"]:
			continue
		var w: Dictionary = st["wave"]
		if time + 0.00001 < float(w["at_sec"]):
			continue
		st["fired"] = true
		var telegraph := float(w.get("telegraph_sec", 1.0))
		var marks: Array = []
		for g in w.get("spawns", []):
			for slot in g.get("slots_norm", []):
				marks.append(Vector2(float(slot[0]) * DESIGN_W, float(slot[1]) * DESIGN_H))
		events.append({
			"type": "wave_warning", "wave": int(w.get("number", 0)),
			"marks": marks, "duration": telegraph, "boss": bool(w.get("boss", false)),
		})
		var num := int(w.get("number", 0))
		if w.get("boss", false):
			_report("report_boss", [])
		else:
			_report("report_wave", [num])
		_schedule_spawns(w, telegraph)
	# pending spawns with optional stagger
	if not _pending_spawns.is_empty():
		var keep: Array = []
		for p in _pending_spawns:
			if time + 0.00001 < float(p["at"]):
				keep.append(p)
				continue
			if p.get("boss", false):
				_spawn_boss(p["x"], p["y"])
				continue
			if alive_enemy_count() >= MAX_ENEMIES:
				p["at"] = time + 1.0
				keep.append(p)
				continue
			_spawn_enemy(p["enemy_id"], p["x"], p["y"], p["wave"])
		_pending_spawns = keep
	# mark wave as spawned once its body exists (or boss exists)
	for st in _wave_states:
		if st["spawned"] or not st["fired"]:
			continue
		var w: Dictionary = st["wave"]
		if time + 0.00001 < float(w["at_sec"]) + float(w.get("telegraph_sec", 1.0)):
			continue
		st["spawned"] = true
		_last_spawned_wave = int(w.get("number", 0))


func _schedule_spawns(w: Dictionary, telegraph: float) -> void:
	for g in w.get("spawns", []):
		var count := int(g.get("count", 1))
		for i in count:
			var slots: Array = g.get("slots_norm", [[0.5, 0.44]])
			var slot: Array = slots[i % slots.size()]
			var x := float(slot[0]) * DESIGN_W
			var y := float(slot[1]) * DESIGN_H
			var delay := telegraph + float(i) * float(g.get("interval_sec", 0.0))
			if w.get("boss", false):
				_pending_spawns.append({"boss": true, "x": x, "y": y, "at": time + delay, "wave": int(w.get("number", 0))})
			else:
				_pending_spawns.append({"boss": false, "enemy_id": g["enemy_id"], "x": x, "y": y, "at": time + delay, "wave": int(w.get("number", 0))})


func _spawn_enemy(enemy_id: String, x: float, y: float, wave_index: int) -> void:
	var c := _find_enemy_cfg(enemy_id)
	if c.is_empty():
		return
	var u := _make_enemy(c, x, y, wave_index)
	enemies.append(u)
	events.append({"type": "spawn", "unit": u["id"], "cfg_id": enemy_id, "x": x, "y": y, "boss": false})


func _spawn_boss(x: float, y: float) -> void:
	if boss_spawned:
		return
	var c: Dictionary = unit_cfg.get("boss", {})
	if c.is_empty():
		return
	var u := _make_enemy(c, x, y, int(_last_spawned_wave), true)
	var sk: Dictionary = c.get("skills", {})
	u["molten_cd"] = float(sk.get("molten", {}).get("first_cast_sec", 5.0))
	u["pulse_cd"] = float(sk.get("pulse", {}).get("first_cast_sec", 8.0))
	boss = u
	boss_spawned = true
	enemies.append(u)
	events.append({"type": "boss_spawn", "unit": u["id"], "x": x, "y": y})


func _spawn_add_at(enemy_id: String, x: float, y: float) -> void:
	if alive_enemy_count() >= MAX_ENEMIES:
		return
	_spawn_enemy(enemy_id, clampf(x, ARENA_MIN_X, ARENA_MAX_X), clampf(y, ENEMY_MIN_Y, ENEMY_MAX_Y), -1)


func _find_enemy_cfg(id: String) -> Dictionary:
	for c in unit_cfg.get("enemies", []):
		if c["id"] == id:
			return c
	return {}


func _find_skill(id: String) -> Dictionary:
	return skill_cfg.get(id, {})


# ---------------------------------------------------------------------------
# status ticks
# ---------------------------------------------------------------------------
func _tick_common_all(dt: float) -> void:
	for u in allies:
		if u["alive"]:
			_tick_common(u, dt)
	for e in enemies:
		if e["alive"]:
			_tick_common(e, dt)


func _tick_common(u: Dictionary, dt: float) -> void:
	u["attack_cd"] = maxf(0.0, float(u["attack_cd"]) - dt)
	u["skill_cd"] = maxf(0.0, float(u["skill_cd"]) - dt)
	if u.get("cast", {}).is_empty() == false:
		u["cast"]["left"] = float(u["cast"]["left"]) - dt
	if float(u["shield_t"]) > 0.0:
		u["shield_t"] = float(u["shield_t"]) - dt
		if u["shield_t"] <= 0.0:
			u["shield"] = 0.0
	if float(u["dr_t"]) > 0.0:
		u["dr_t"] = float(u["dr_t"]) - dt
		if u["dr_t"] <= 0.0:
			u["dr"] = 0.0
	if float(u["taunt_t"]) > 0.0:
		u["taunt_t"] = maxf(0.0, float(u["taunt_t"]) - dt)
	if float(u["burn_t"]) > 0.0:
		u["burn_t"] = float(u["burn_t"]) - dt
		u["burn_tick"] = float(u["burn_tick"]) - dt
		if u["burn_tick"] <= 0.0:
			u["burn_tick"] = float(u["burn_tick"]) + 0.5
			_deal_damage(u, float(u["burn_dps"]) * 0.5, "burn", str(u["burn_src"]))
		if u["burn_t"] <= 0.0:
			u["burn_dps"] = 0.0


# ---------------------------------------------------------------------------
# allies
# ---------------------------------------------------------------------------
func _tick_allies(dt: float) -> void:
	for u in allies:
		if not u["alive"]:
			u["dead_t"] = float(u["dead_t"]) + dt
			continue
		var cast: Dictionary = u.get("cast", {})
		if not cast.is_empty():
			if float(cast.get("left", 0.0)) <= 0.0:
				_resolve_skill(u, cast)
			continue
		if auto_on and float(u["skill_cd"]) <= 0.0:
			_try_cast_skill(u, false)
			if not u.get("cast", {}).is_empty():
				continue
		var target := _nearest_enemy(u, ALLY_AGGRO_PX)
		if target.is_empty():
			_move_home(u, dt)
			continue
		u["target_id"] = target["id"]
		var d := _dist(u, target)
		if d > float(u["range_px"]):
			_move_toward(u, target["x"], target["y"], dt)
		elif float(u["attack_cd"]) <= 0.0:
			_basic_attack(u, target)


func _basic_attack(u: Dictionary, target: Dictionary) -> void:
	u["attack_cd"] = float(u["atk_interval"])
	events.append({"type": "attack", "unit": u["id"], "target": target["id"]})
	_deal_damage(target, float(u["atk"]), "normal", str(u["id"]))


func cast_skill(unit_id: String) -> int:
	## Manual cast entry used by the card UI and smoke tests.
	## Returns 0=ok, 1=no legal target, 2=cooldown/casting, 3=dead/not found, 4=auto/trust blocked.
	var u := get_ally(unit_id)
	if u.is_empty() or not u["alive"]:
		return 3
	if auto_on:
		return 4
	if float(u["skill_cd"]) > 0.0 or not u.get("cast", {}).is_empty():
		return 2
	var sk := _find_skill(str(u["skill_id"]))
	if sk.is_empty():
		return 2
	if str(sk.get("target_rule", "")) == "densest_cluster":
		if _nearest_enemy(u, float(sk.get("range_m", 7.0)) * M).is_empty():
			return 1
	return 0 if _try_cast_skill(u, true) else 1


func _try_cast_skill(u: Dictionary, manual: bool) -> bool:
	if not u["alive"]:
		return false
	if float(u["skill_cd"]) > 0.0 or not u.get("cast", {}).is_empty():
		return false
	var sk := _find_skill(str(u["skill_id"]))
	if sk.is_empty():
		return false
	var primary := {}
	if str(sk.get("target_rule", "")) == "densest_cluster":
		if _nearest_enemy(u, float(sk.get("range_m", 7.0)) * M).is_empty():
			return false
		primary = _best_cluster_target(u, sk)
	u["skill_cd"] = float(sk.get("cooldown_sec", 10.0))
	u["cast"] = {
		"skill_id": str(sk["id"]), "skill": sk, "left": float(sk.get("cast_sec", 0.3)),
		"primary_id": str(primary.get("id", "")), "manual": manual,
	}
	stats["skills"] = int(stats["skills"]) + 1
	events.append({"type": "cast_start", "unit": u["id"], "skill_id": str(sk["id"])})
	return true


func _best_cluster_target(u: Dictionary, sk: Dictionary) -> Dictionary:
	var best := {}
	var best_count := -1
	var radius := float(sk.get("effects", [{}])[0].get("radius_m", 3.0)) * M
	for e in enemies:
		if not e["alive"]:
			continue
		if _dist(u, e) > float(sk.get("range_m", 7.0)) * M:
			continue
		var count := 0
		for o in enemies:
			if o["alive"] and _dist(e, o) <= radius:
				count += 1
		if count > best_count:
			best_count = count
			best = e
	return best


func _resolve_skill(u: Dictionary, cast: Dictionary) -> void:
	u["cast"] = {}
	if not u["alive"]:
		return
	var sk: Dictionary = cast.get("skill", {})
	var sid := str(sk.get("id", ""))
	match sid:
		"jinbi":
			var shield_v := 900.0
			var taunt_n := 0
			for eff in sk.get("effects", []):
				if eff.get("type", "") == "shield":
					shield_v = float(eff.get("value", 900))
				elif eff.get("type", "") == "damage_reduction":
					u["dr"] = float(eff.get("value", 0.3))
					u["dr_t"] = float(eff.get("duration_sec", 3.0))
				elif eff.get("type", "") == "taunt":
					var radius := float(eff.get("radius_m", 5.0)) * M
					for e in enemies:
						if e["alive"] and not e["is_boss"] and _dist(u, e) <= radius:
							e["taunt_t"] = float(eff.get("duration_sec", 2.5))
							e["taunt_src"] = u["id"]
							taunt_n += 1
			u["shield"] = maxf(float(u["shield"]), shield_v)
			u["shield_t"] = 4.0
			events.append({"type": "skill_impact", "skill_id": "jinbi", "unit": u["id"],
				"pos": Vector2(u["x"], u["y"] - u["display_h"] * 0.45), "vfx": "shield_hex", "radius": 0.0})
			_report("report_shield", [u["display_name"], taunt_n])
		"liuhuofu":
			var primary := get_enemy(str(cast.get("primary_id", "")))
			if primary.is_empty() or not primary["alive"]:
				primary = _nearest_enemy(u, float(sk.get("range_m", 7.0)) * M)
			if primary.is_empty():
				return
			var radius := 180.0
			var max_targets := 3
			var dmg := 420.0
			var burn_dps := 60.0
			var burn_sec := 3.0
			for eff in sk.get("effects", []):
				if eff.get("type", "") == "damage":
					dmg = float(eff.get("value", 420))
					radius = float(eff.get("radius_m", 3.0)) * M
					max_targets = int(eff.get("max_targets", 3))
				elif eff.get("type", "") == "burn":
					burn_dps = float(eff.get("dps", 60))
					burn_sec = float(eff.get("duration_sec", 3.0))
			var hits: Array = []
			for e in enemies:
				if e["alive"] and _dist(primary, e) <= radius:
					hits.append(e)
			hits.sort_custom(func(a, b): return _dist(primary, a) < _dist(primary, b))
			var hit_ids: Array = []
			for i in min(hits.size(), max_targets):
				var e: Dictionary = hits[i]
				_deal_damage(e, dmg, "skill", str(u["id"]))
				e["burn_dps"] = burn_dps
				e["burn_t"] = burn_sec
				e["burn_tick"] = 0.5
				e["burn_src"] = str(u["id"])
				stats["burns"] = int(stats["burns"]) + 1
				hit_ids.append(e["id"])
			events.append({"type": "skill_impact", "skill_id": "liuhuofu", "unit": u["id"],
				"pos": Vector2(primary["x"], primary["y"] - primary["display_h"] * 0.45),
				"vfx": "talisman_fire", "radius": radius, "targets": hit_ids})
			_report("report_burn", [hit_ids.size()])
		"huichun":
			var target := _lowest_hp_ally()
			if target.is_empty():
				return
			var missing := float(target["max_hp"]) - float(target["hp"])
			var heal_v := 700.0
			var shield_if_full := 350.0
			var shield_sec := 4.0
			for eff in sk.get("effects", []):
				if eff.get("type", "") == "heal":
					heal_v = float(eff.get("value", 700))
				elif eff.get("type", "") == "shield_if_full":
					shield_if_full = float(eff.get("value", 350))
					shield_sec = float(eff.get("duration_sec", 4.0))
			var gained := 0.0
			if missing > 1.0:
				gained = minf(heal_v, missing)
				_heal(target, gained)
				_report("report_heal", [u["display_name"], int(gained)])
			else:
				target["shield"] = maxf(float(target["shield"]), shield_if_full)
				target["shield_t"] = shield_sec
				events.append({"type": "shield", "unit": target["id"], "amount": int(shield_if_full),
					"pos": Vector2(target["x"], target["y"] - target["display_h"] * 0.55)})
			target["burn_t"] = 0.0
			target["burn_dps"] = 0.0
			events.append({"type": "skill_impact", "skill_id": "huichun", "unit": u["id"],
				"pos": Vector2(target["x"], target["y"] - target["display_h"] * 0.35),
				"vfx": "heal_petals", "radius": 0.0, "targets": [target["id"]]})


func _heal(target: Dictionary, amount: float) -> void:
	if not target["alive"]:
		return
	var before := float(target["hp"])
	target["hp"] = minf(float(target["max_hp"]), before + amount)
	var gained := float(target["hp"]) - before
	stats["heal"] = float(stats["heal"]) + gained
	if gained >= 1.0:
		events.append({"type": "heal", "unit": target["id"], "amount": int(round(gained)),
			"pos": Vector2(target["x"], target["y"] - target["display_h"] * 0.7)})


# ---------------------------------------------------------------------------
# enemies
# ---------------------------------------------------------------------------
func _tick_enemies(dt: float) -> void:
	for e in enemies.duplicate():
		if not e["alive"] or e["is_boss"]:
			continue
		if float(e["windup_t"]) > 0.0:
			e["windup_t"] = float(e["windup_t"]) - dt
			if float(e["windup_t"]) <= 0.0:
				_fire_projectile(e)
			continue
		var target := _enemy_target(e)
		if target.is_empty():
			continue
		e["target_id"] = target["id"]
		var d := _dist(e, target)
		if str(e["cfg_id"]) == "charcoal_puppet":
			_tick_puppet(e, target, d, dt)
		elif str(e["cfg_id"]) == "vein_spider":
			_tick_spider(e, target, d, dt)
		else:
			_melee_act(e, target, d, dt)


func _enemy_target(e: Dictionary) -> Dictionary:
	if float(e["taunt_t"]) > 0.0:
		var t := get_ally(str(e["taunt_src"]))
		if not t.is_empty() and t["alive"]:
			return t
	return _nearest_ally(e)


func _tick_puppet(e: Dictionary, target: Dictionary, d: float, dt: float) -> void:
	if bool(e["fuse_active"]):
		e["fuse_t"] = float(e["fuse_t"]) - dt
		if float(e["fuse_t"]) <= 0.0:
			_explode_puppet(e)
		return
	if d <= 72.0:
		e["fuse_active"] = true
		e["fuse_t"] = float(e["cfg"].get("fuse_sec", 1.2))
		events.append({"type": "fuse_start", "unit": e["id"], "pos": Vector2(e["x"], e["y"]),
			"duration": float(e["fuse_t"])})
		_report("report_fuse", [])
	else:
		_move_toward(e, target["x"], target["y"], dt)


func _explode_puppet(e: Dictionary) -> void:
	var radius := float(e["cfg"].get("blast_radius_m", 2.2)) * M
	events.append({"type": "fuse_explode", "unit": e["id"], "pos": Vector2(e["x"], e["y"]), "radius": radius})
	_report("report_fuse_boom", [])
	for a in allies:
		if a["alive"] and _dist(e, a) <= radius:
			_deal_damage(a, float(e["atk"]), "enemy_skill", str(e["id"]))
	_kill_unit(e, "self")


func _tick_spider(e: Dictionary, target: Dictionary, d: float, dt: float) -> void:
	var keep_min := float(e["cfg"].get("keep_min_m", 4.0)) * M
	var max_range := float(e["range_px"])
	if d < keep_min - 8.0:
		var dx := float(e["x"]) - float(target["x"])
		var dy := float(e["y"]) - float(target["y"])
		var l := maxf(0.001, sqrt(dx * dx + dy * dy))
		_move_toward(e, e["x"] + dx / l * 40.0, e["y"] + dy / l * 40.0, dt)
	elif d > max_range:
		_move_toward(e, target["x"], target["y"], dt)
	elif float(e["attack_cd"]) <= 0.0:
		e["windup_t"] = float(e["cfg"].get("windup_sec", 0.4))
		events.append({"type": "windup", "unit": e["id"], "pos": Vector2(e["x"], e["y"]),
			"duration": float(e["cfg"].get("windup_sec", 0.4))})


func _fire_projectile(e: Dictionary) -> void:
	var target := get_ally(str(e["target_id"]))
	if target.is_empty() or not target["alive"]:
		target = _nearest_ally(e)
	if target.is_empty():
		return
	e["attack_cd"] = float(e["atk_interval"])
	projectiles.append({
		"x": float(e["x"]), "y": float(e["y"]) - 90.0,
		"target_id": target["id"], "damage": float(e["atk"]), "speed": 900.0,
		"src": str(e["id"]), "alive": true,
	})
	events.append({"type": "shoot", "unit": e["id"], "target": target["id"],
		"from": Vector2(e["x"], e["y"] - 90.0), "to": Vector2(target["x"], target["y"] - 90.0)})


func _melee_act(e: Dictionary, target: Dictionary, d: float, dt: float) -> void:
	if d > float(e["range_px"]):
		_move_toward(e, target["x"], target["y"], dt)
	elif float(e["attack_cd"]) <= 0.0:
		e["attack_cd"] = float(e["atk_interval"])
		events.append({"type": "attack", "unit": e["id"], "target": target["id"]})
		_deal_damage(target, float(e["atk"]), "enemy", str(e["id"]))


# ---------------------------------------------------------------------------
# boss
# ---------------------------------------------------------------------------
func _tick_boss(dt: float) -> void:
	if boss.is_empty() or not boss["alive"]:
		return
	boss["molten_cd"] = maxf(0.0, float(boss["molten_cd"]) - dt)
	boss["pulse_cd"] = maxf(0.0, float(boss["pulse_cd"]) - dt)
	if float(boss.get("intro_t", 0.0)) > 0.0:
		boss["intro_t"] = maxf(0.0, float(boss["intro_t"]) - dt)
		if float(boss["intro_t"]) <= 0.0:
			events.append({"type": "shake", "strength": 2.0})
		return
	var cast: Dictionary = boss.get("cast", {})
	if not cast.is_empty():
		if float(cast.get("left", 0.0)) <= 0.0:
			_resolve_boss_cast(cast)
		return
	var sk: Dictionary = boss["cfg"].get("skills", {})
	var core: Dictionary = sk.get("core", {})
	if not boss_core_done and float(boss["hp"]) <= float(boss["max_hp"]) * float(core.get("hp_pct", 0.5)):
		boss_core_done = true
		boss["cast"] = {"kind": "core", "left": float(core.get("roar_sec", 1.5))}
		_report("report_boss_core", [])
		events.append({"type": "boss_cast", "unit": boss["id"], "kind": "core"})
		return
	# Boss prefers the captain while alive (brief §3.3).
	var target := get_ally("shen")
	if target.is_empty() or not target["alive"]:
		target = _nearest_ally(boss)
	if target.is_empty():
		return
	boss["target_id"] = target["id"]
	var molten: Dictionary = sk.get("molten", {})
	if float(boss["molten_cd"]) <= 0.0 and _dist(boss, target) <= 720.0:
		var radius := float(molten.get("radius_m", 3.2)) * M
		var pos := Vector2(target["x"], target["y"])
		boss["molten_cd"] = float(molten.get("cooldown_sec", 11.0))
		boss["cast"] = {"kind": "molten", "left": float(molten.get("telegraph_sec", 1.8)),
			"pos": pos, "radius": radius}
		events.append({"type": "telegraph", "vfx": "warn_circle", "pos": pos, "radius": radius,
			"duration": float(molten.get("telegraph_sec", 1.8)), "boss": true})
		events.append({"type": "boss_cast", "unit": boss["id"], "kind": "molten"})
		_report("report_molten", [])
		return
	var pulse: Dictionary = sk.get("pulse", {})
	if float(boss["pulse_cd"]) <= 0.0 and _any_ally_within(boss, 270.0):
		var pr := float(pulse.get("radius_m", 4.0)) * M
		boss["pulse_cd"] = float(pulse.get("cooldown_sec", 15.0))
		boss["cast"] = {"kind": "pulse", "left": float(pulse.get("telegraph_sec", 1.2)),
			"radius": pr}
		events.append({"type": "telegraph", "vfx": "warn_circle", "pos": Vector2(boss["x"], boss["y"]),
			"radius": pr, "duration": float(pulse.get("telegraph_sec", 1.2)), "boss": true})
		events.append({"type": "boss_cast", "unit": boss["id"], "kind": "pulse"})
		_report("report_pulse", [])
		return
	var d := _dist(boss, target)
	if d > float(boss["range_px"]):
		_move_toward(boss, target["x"], target["y"], dt)
	elif float(boss["attack_cd"]) <= 0.0:
		boss["attack_cd"] = float(boss["atk_interval"])
		events.append({"type": "attack", "unit": boss["id"], "target": target["id"]})
		_deal_damage(target, float(boss["atk"]), "enemy", str(boss["id"]))


func _resolve_boss_cast(cast: Dictionary) -> void:
	boss["cast"] = {}
	if not boss["alive"]:
		return
	var kind := str(cast.get("kind", ""))
	var sk: Dictionary = boss["cfg"].get("skills", {})
	if kind == "core":
		var core: Dictionary = sk.get("core", {})
		var count := int(core.get("summon_count", 2))
		for i in count:
			_spawn_add_at(str(core.get("summon", "gray_nightmare")),
				float(boss["x"]) + (-80.0 if i == 0 else 80.0), float(boss["y"]) + 120.0)
		boss["atk_interval"] = float(boss["atk_interval"]) / (1.0 + float(core.get("haste_pct", 0.2)))
		stats["boss_summon"] = int(stats["boss_summon"]) + count
		events.append({"type": "shake", "strength": 3.0})
		_report("report_boss_core", [])
	elif kind == "molten":
		var pos: Vector2 = cast.get("pos", Vector2(boss["x"], boss["y"]))
		var radius := float(cast.get("radius", 192.0))
		var molten: Dictionary = sk.get("molten", {})
		for a in allies:
			if a["alive"] and Vector2(a["x"], a["y"]).distance_to(pos) <= radius:
				_deal_damage(a, float(molten.get("damage", 520)), "boss_skill", str(boss["id"]))
		ground_burns.append({"pos": pos, "radius": radius, "expires": time + float(molten.get("burn_sec", 4.0)),
			"tick": 0.5, "dps": float(molten.get("burn_dps", 80))})
		events.append({"type": "ground_burn", "pos": pos, "radius": radius,
			"duration": float(molten.get("burn_sec", 4.0))})
		events.append({"type": "telegraph_end", "pos": pos})
		events.append({"type": "shake", "strength": 3.0})
	elif kind == "pulse":
		var pr := float(cast.get("radius", 240.0))
		var pulse: Dictionary = sk.get("pulse", {})
		var center := Vector2(float(boss["x"]), float(boss["y"]))
		for a in allies:
			if a["alive"] and Vector2(a["x"], a["y"]).distance_to(center) <= pr:
				_deal_damage(a, float(pulse.get("damage", 320)), "boss_skill", str(boss["id"]))
				var away := Vector2(a["x"], a["y"]) - center
				if away.length() < 0.1:
					away = Vector2(0, 1)
				away = away.normalized() * float(pulse.get("knockback_m", 1.5)) * M
				a["x"] = clampf(float(a["x"]) + away.x, ARENA_MIN_X, ARENA_MAX_X)
				a["y"] = clampf(float(a["y"]) + away.y, ALLY_MIN_Y, ALLY_MAX_Y)
		events.append({"type": "telegraph_end", "pos": center})
		events.append({"type": "shake", "strength": 3.0})


# ---------------------------------------------------------------------------
# projectiles / ground burn
# ---------------------------------------------------------------------------
func _tick_projectiles(dt: float) -> void:
	var keep: Array = []
	for p in projectiles:
		if not p["alive"]:
			continue
		var target := get_ally(str(p["target_id"]))
		if target.is_empty() or not target["alive"]:
			continue
		var from := Vector2(float(p["x"]), float(p["y"]))
		var to := Vector2(target["x"], target["y"] - 90.0)
		var d := from.distance_to(to)
		var step := float(p["speed"]) * dt
		if d <= maxf(step, 22.0):
			_deal_damage(target, float(p["damage"]), "enemy", str(p["src"]))
			events.append({"type": "hit", "unit": target["id"], "pos": to})
			continue
		var npos := from + (to - from).normalized() * step
		p["x"] = npos.x
		p["y"] = npos.y
		keep.append(p)
	projectiles = keep


func _tick_ground_burns(dt: float) -> void:
	var keep: Array = []
	for b in ground_burns:
		if time >= float(b["expires"]):
			events.append({"type": "ground_burn_end", "pos": b["pos"]})
			continue
		b["tick"] = float(b["tick"]) - dt
		if float(b["tick"]) <= 0.0:
			b["tick"] = float(b["tick"]) + 0.5
			var pos: Vector2 = b["pos"]
			var radius := float(b["radius"])
			for a in allies:
				if a["alive"] and Vector2(a["x"], a["y"]).distance_to(pos) <= radius:
					_deal_damage(a, float(b["dps"]) * 0.5, "burn", str(boss.get("id", "")))
		keep.append(b)
	ground_burns = keep


# ---------------------------------------------------------------------------
# damage / death / result
# ---------------------------------------------------------------------------
func _deal_damage(target: Dictionary, amount: float, kind: String, source_id: String) -> void:
	if not target["alive"]:
		return
	var dmg := amount * rng.randf_range(0.95, 1.05)
	if kind != "burn":
		dmg *= maxf(0.0, 1.0 - float(target["armor"]))
	var sh := float(target["shield"])
	if sh > 0.0:
		var absorbed := minf(sh, dmg)
		target["shield"] = sh - absorbed
		dmg -= absorbed
		if float(target["shield"]) <= 0.0:
			target["shield_t"] = 0.0
	if float(target["dr"]) > 0.0:
		dmg *= maxf(0.0, 1.0 - float(target["dr"]))
	dmg = maxf(0.0, dmg)
	target["hp"] = float(target["hp"]) - dmg
	stats["damage"] = float(stats["damage"]) + dmg
	if dmg >= 1.0:
		events.append({"type": "damage", "unit": target["id"], "faction": target["faction"],
			"amount": int(round(dmg)), "kind": kind,
			"pos": Vector2(target["x"], target["y"] - target["display_h"] * 0.55)})
	if float(target["hp"]) <= 0.0:
		_kill_unit(target, source_id)


func _kill_unit(u: Dictionary, source_id: String) -> void:
	if not u["alive"]:
		return
	u["alive"] = false
	u["hp"] = 0.0
	u["dead_t"] = 0.0
	u["cast"] = {}
	u["fuse_active"] = false
	u["shield"] = 0.0
	u["target_id"] = ""
	events.append({"type": "unit_died", "unit": u["id"], "faction": u["faction"],
		"boss": u["is_boss"], "pos": Vector2(u["x"], u["y"]),
		"by": source_id})
	if u["faction"] == "ally":
		_report("report_down", [u["display_name"]])
	else:
		stats["kills"] = int(stats["kills"]) + 1
		if u["is_boss"]:
			_report("report_boss_down", [])
			events.append({"type": "boss_defeated", "unit": u["id"]})


func _check_result() -> void:
	if result != "":
		return
	if _all_waves_spawned() and alive_enemy_count() == 0:
		_settle("victory", "clear")
		return
	if float(time) >= float(time_limit) - 0.0001:
		if _all_waves_spawned() and alive_enemy_count() == 0:
			_settle("victory", "clear")
		elif alive_ally_count() == 0:
			_settle("defeat", "wipe")
		else:
			_settle("defeat", "timeout")


func _check_wipe(dt: float) -> void:
	if result != "":
		return
	if alive_ally_count() > 0:
		return
	if _wipe_timer < 0.0:
		_wipe_timer = 1.5
		if not _wipe_reported:
			_wipe_reported = true
			events.append({"type": "wipe_pending", "delay": 1.5})
		return
	_wipe_timer -= dt
	if _wipe_timer <= 0.0:
		_settle("defeat", "wipe")


func _settle(kind: String, reason: String) -> void:
	if result != "":
		return
	result = kind
	result_reason = reason
	running = false
	events.append({
		"type": "result", "result": kind, "reason": reason, "time": time,
		"survivors": alive_ally_count(), "stats": stats.duplicate(),
	})


func _all_waves_spawned() -> bool:
	if not _pending_spawns.is_empty():
		return false
	for st in _wave_states:
		if not bool(st["spawned"]):
			return false
	return true


func _on_all_enemies_cleared() -> void:
	if _last_spawned_wave > _last_clear_wave and _last_spawned_wave < 5:
		_last_clear_wave = _last_spawned_wave
		_report("report_wave_clear", [_last_spawned_wave])
		events.append({"type": "wave_clear", "wave": _last_spawned_wave})


# ---------------------------------------------------------------------------
# movement / targeting helpers
# ---------------------------------------------------------------------------
func _move_toward(u: Dictionary, tx: float, ty: float, dt: float) -> void:
	var dx := tx - float(u["x"])
	var dy := ty - float(u["y"])
	var d := sqrt(dx * dx + dy * dy)
	if d < 1.0:
		return
	var step := float(u["speed_px"]) * dt
	var nx := float(u["x"])
	var ny := float(u["y"])
	if step >= d:
		nx = tx
		ny = ty
	else:
		nx += dx / d * step
		ny += dy / d * step
	var is_ally: bool = u["faction"] == "ally"
	u["x"] = clampf(nx, ARENA_MIN_X, ARENA_MAX_X)
	u["y"] = clampf(ny, ALLY_MIN_Y if is_ally else ENEMY_MIN_Y, ALLY_MAX_Y if is_ally else ENEMY_MAX_Y)


func _move_home(u: Dictionary, dt: float) -> void:
	var d := Vector2(float(u["x"]), float(u["y"])).distance_to(Vector2(float(u["home_x"]), float(u["home_y"])))
	if d > 8.0:
		_move_toward(u, float(u["home_x"]), float(u["home_y"]), dt * 0.9)


func _separate_units() -> void:
	_separate_group(allies)
	_separate_group(enemies)


func _separate_group(group: Array) -> void:
	for i in group.size():
		var a: Dictionary = group[i]
		if not a["alive"]:
			continue
		for j in range(i + 1, group.size()):
			var b: Dictionary = group[j]
			if not b["alive"]:
				continue
			var dx := float(b["x"]) - float(a["x"])
			var dy := float(b["y"]) - float(a["y"])
			var d2 := dx * dx + dy * dy
			if d2 >= SEPARATION_PX * SEPARATION_PX:
				continue
			var d := sqrt(d2)
			if d < 0.01:
				dx = 1.0
				dy = 0.0
				d = 1.0
			var push := (SEPARATION_PX - d) * 0.5
			var ox := dx / d * push
			var oy := dy / d * push
			a["x"] = clampf(float(a["x"]) - ox, ARENA_MIN_X, ARENA_MAX_X)
			a["y"] = clampf(float(a["y"]) - oy, ALLY_MIN_Y if a["faction"] == "ally" else ENEMY_MIN_Y,
				ALLY_MAX_Y if a["faction"] == "ally" else ENEMY_MAX_Y)
			b["x"] = clampf(float(b["x"]) + ox, ARENA_MIN_X, ARENA_MAX_X)
			b["y"] = clampf(float(b["y"]) + oy, ALLY_MIN_Y if b["faction"] == "ally" else ENEMY_MIN_Y,
				ALLY_MAX_Y if b["faction"] == "ally" else ENEMY_MAX_Y)


func _dist(a: Dictionary, b: Dictionary) -> float:
	var dx := float(a["x"]) - float(b["x"])
	var dy := float(a["y"]) - float(b["y"])
	return sqrt(dx * dx + dy * dy)


func _nearest_enemy(u: Dictionary, max_dist: float) -> Dictionary:
	var best := {}
	var best_d := max_dist
	for e in enemies:
		if not e["alive"]:
			continue
		var d := _dist(u, e)
		if d <= best_d:
			best_d = d
			best = e
	return best


func _nearest_ally(u: Dictionary) -> Dictionary:
	var best := {}
	var best_d := 1e20
	for a in allies:
		if not a["alive"]:
			continue
		var d := _dist(u, a)
		if d < best_d:
			best_d = d
			best = a
	return best


func _lowest_hp_ally() -> Dictionary:
	var best := {}
	var best_ratio := 2.0
	for a in allies:
		if not a["alive"]:
			continue
		var r := float(a["hp"]) / float(a["max_hp"])
		if r < best_ratio:
			best_ratio = r
			best = a
	return best


func _any_ally_within(u: Dictionary, radius: float) -> bool:
	for a in allies:
		if a["alive"] and _dist(u, a) <= radius:
			return true
	return false


func get_ally(id: String) -> Dictionary:
	for a in allies:
		if a["id"] == id:
			return a
	return {}


func get_enemy(id: String) -> Dictionary:
	for e in enemies:
		if e["id"] == id:
			return e
	return {}


func alive_enemy_count() -> int:
	var n := 0
	for e in enemies:
		if e["alive"]:
			n += 1
	return n


func alive_ally_count() -> int:
	var n := 0
	for a in allies:
		if a["alive"]:
			n += 1
	return n


func alive_allies() -> Array:
	return allies.filter(func(a): return a["alive"])


func get_run_summary() -> Dictionary:
	return {
		"result": result, "reason": result_reason, "time": time,
		"seed": seed_value, "survivors": alive_ally_count(),
		"kills": int(stats.get("kills", 0)), "skills": int(stats.get("skills", 0)),
		"damage": float(stats.get("damage", 0.0)), "heal": float(stats.get("heal", 0.0)),
		"boss_summon": int(stats.get("boss_summon", 0)),
	}


func boss_alive() -> bool:
	return not boss.is_empty() and bool(boss["alive"])


func current_wave_number() -> int:
	if boss_spawned:
		return 5
	return maxi(1, _last_spawned_wave)


func time_left() -> float:
	return maxf(0.0, time_limit - time)


func skill_state(unit_id: String) -> Dictionary:
	var u := get_ally(unit_id)
	if u.is_empty():
		return {}
	var sk := _find_skill(str(u["skill_id"]))
	var cd := float(u["skill_cd"])
	var total := float(sk.get("cooldown_sec", 1.0))
	return {
		"ready": cd <= 0.0 and bool(u["alive"]),
		"cooldown": cd, "total": total, "ratio": clampf(cd / maxf(total, 0.001), 0.0, 1.0),
		"casting": not u.get("cast", {}).is_empty(),
	}


# ---------------------------------------------------------------------------
# reports + test hooks
# ---------------------------------------------------------------------------
func _report(key: String, args: Array) -> void:
	events.append({"type": "report", "key": key, "args": args})


func debug_set_time(t: float) -> void:
	time = clampf(t, 0.0, time_limit)


func debug_damage_unit(id: String, amount: float) -> void:
	var u := get_ally(id)
	if not u.is_empty():
		_deal_damage(u, amount, "debug", "debug")
	else:
		u = get_enemy(id)
		if not u.is_empty():
			_deal_damage(u, amount, "debug", "debug")


func debug_kill_unit(id: String) -> void:
	var u := get_ally(id)
	if u.is_empty():
		u = get_enemy(id)
	if not u.is_empty():
		_kill_unit(u, "debug")


func debug_set_boss_hp_ratio(r: float) -> void:
	if not boss.is_empty():
		boss["hp"] = float(boss["max_hp"]) * clampf(r, 0.01, 1.0)


func debug_clear_enemies() -> void:
	for e in enemies:
		if e["alive"]:
			_kill_unit(e, "debug")


func debug_spawn_enemy(enemy_id: String, x: float, y: float) -> void:
	_spawn_enemy(enemy_id, x, y, 1)


func debug_advance_without_render(seconds: float, step: float = 1.0 / 60.0) -> void:
	## Smoke helper: advance using fixed steps irrespective of speed.
	var old_speed := speed
	speed = 1.0
	var left := seconds
	while left > 0.0001 and running:
		var s := minf(left, step)
		_step(s)
		left -= s
	speed = old_speed
