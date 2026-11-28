extends SceneTree
## 《拾烬行》acceptance smoke: real scene + deterministic UI/flow + headless balance passes.
## Run: godot --path godot-cultivation-autobattler -s tools/smoke_cultivation.gd
##      godot --headless --path godot-cultivation-autobattler -s tools/smoke_cultivation.gd
## Last line on success: CULTIVATION_SMOKE_OK

const BattleScene = preload("res://scenes/battle.tscn")
const SimScript = preload("res://scripts/battle_sim.gd")

var battle
var checks := 0
var failures: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String, detail: String = "") -> void:
	checks += 1
	if cond:
		print("SMOKE PASS | ", msg)
	else:
		failures.append(msg)
		print("SMOKE FAIL | ", msg, " | ", detail)


func _card(cards: Array, key: String) -> Dictionary:
	for c in cards:
		if str(c["key"]) == key:
			return c
	return {}


func _any_enemy_cfg(sim, id: String) -> bool:
	for e in sim.enemies:
		if str(e["cfg_id"]) == id:
			return true
	return false


func _layout_ok(s: Dictionary) -> bool:
	var lay: Dictionary = s["layout"]
	return int(lay["out_of_bounds"]) == 0 and int(lay["text_overflow"]) == 0 and float(lay["min_button"][0]) >= 88.0 and float(lay["min_button"][1]) >= 88.0


func _run() -> void:
	battle = BattleScene.instantiate()
	root.add_child(battle)
	await process_frame
	await process_frame
	battle.set_capture_mode(true)

	# ---------------------------------------------------------------- boot/title
	var s: Dictionary = battle.get_ui_snapshot()
	_check(str(s["screen"]) == "title", "boot: title screen active")
	_check(bool(s["title_visible"]), "boot: title layer visible")
	_check(not bool(s["result_open"]), "boot: result closed")
	_check((s["cards"] as Array).size() == 3, "boot: three ally cards built")
	_check(bool(_card(s["cards"], "shen")["captain_seal"]), "boot: captain seal on shen")
	_check(not bool(_card(s["cards"], "cen")["captain_seal"]), "boot: no captain seal on cen")
	_check(not bool(_card(s["cards"], "sang")["captain_seal"]), "boot: no captain seal on sang")
	var lay: Dictionary = s["layout"]
	_check(int(lay["out_of_bounds"]) == 0, "title layout: no overflow", str(lay))
	_check(int(lay["text_overflow"]) == 0, "title layout: no text truncation", str(lay))
	_check(is_equal_approx(1080.0 / 2400.0, 720.0 / 1600.0), "portrait: 720x1600 is exact 2/3 of 1080x2400")

	# ---------------------------------------------------------------- run A: auto battle
	battle.debug_start(91001)
	battle.sim.set_auto(true)
	battle.sim.set_trust(false)
	battle.sim.set_speed(1.0)
	battle._refresh_ui()
	await process_frame
	s = battle.get_ui_snapshot()
	_check(str(s["screen"]) == "battle" and not bool(s["title_visible"]), "auto: battle screen entered")
	_check(str(s["timer_text"]) == "01:30", "auto: timer starts 01:30", str(s["timer_text"]))
	_check(bool(s["auto_on"]) and not bool(s["trust_on"]), "auto: default auto ON / trust OFF")
	_check(str(s["auto_button_text"]) == "自动" and str(s["trust_button_text"]) == "托管", "auto: button labels")
	_check(str(s["speed_button_text"]) == "×1", "auto: speed label x1")
	_check(not bool(s["boss_bar_visible"]), "auto: boss bar hidden before boss")
	for c in s["cards"]:
		_check(is_equal_approx(float(c["hp_ratio"]), 1.0), "auto: card %s starts full HP" % str(c["key"]))
	_check(_layout_ok(s), "battle layout: bounds/readability", str(s["layout"]))

	_check(int(battle.sim.cast_skill("shen")) == 4, "auto: manual cast blocked while auto ON")

	battle.debug_advance(3.0)
	_check((battle.sim.enemies as Array).size() >= 3, "auto: wave 1 spawned three enemies",
		str((battle.sim.enemies as Array).size()))
	_check(int(battle.sim.alive_enemy_count()) >= 1, "auto: wave 1 enemies alive at 3s")
	var moved := false
	var has_target := false
	for a in battle.sim.allies:
		if float(a["y"]) < float(a["home_y"]) - 10.0:
			moved = true
		if str(a["target_id"]) != "":
			has_target = true
	_check(moved, "auto: allies advance from formation")
	_check(has_target, "auto: allies acquire targets")
	battle.debug_advance(2.0)
	var tpos := float(battle.sim.time)
	_check(tpos > 4.9 and tpos < 5.2, "auto: sim time advances at x1", str(tpos))
	_check(float(battle.sim.stats["damage"]) > 0.0, "auto: damage dealt", str(battle.sim.stats["damage"]))
	_check(int(battle.sim.stats["skills"]) >= 2, "auto: skills auto-cast (greedy)", str(battle.sim.stats["skills"]))
	_check(int(battle.sim.stats["kills"]) >= 1, "auto: enemies killed", str(battle.sim.stats["kills"]))
	var guard := 0.0
	while guard < 12.0 and int(battle.sim.stats.get("burns", 0)) == 0:
		battle.debug_advance(0.5)
		guard += 0.5
	_check(int(battle.sim.stats.get("burns", 0)) > 0, "auto: liuhuofu applies burn",
		str(battle.sim.stats.get("burns", 0)))
	s = battle.get_ui_snapshot()
	_check(str(_card(s["cards"], "shen")["cd_text"]).begins_with("冷却"), "ui: shen card shows cooldown",
		str(_card(s["cards"], "shen")["cd_text"]))
	_check(str(s["timer_text"]) != "01:30", "ui: timer counts down", str(s["timer_text"]))
	_check(_layout_ok(s), "battle layout after HUD updates", str(s["layout"]) + " " + str(battle.list_text_overflow()))

	# ---------------------------------------------------------------- run B: manual / trust / speed
	battle.debug_start(91002)
	battle.sim.set_auto(false)
	battle.sim.set_trust(false)
	battle.sim.set_speed(1.0)
	battle._refresh_ui()
	s = battle.get_ui_snapshot()
	_check(not bool(s["auto_on"]) and str(s["auto_button_text"]) == "手动", "manual: auto OFF label")
	_check(int(battle.sim.cast_skill("cen")) == 1, "manual: liuhuofu rejects no-target at t0")
	_check(int(battle.sim.cast_skill("shen")) == 0, "manual: jinbi casts at t0")
	battle._refresh_ui()
	s = battle.get_ui_snapshot()
	_check(str(_card(s["cards"], "shen")["cd_text"]).begins_with("冷却"), "manual: cooldown text after cast")
	var skills_before := int(battle.sim.stats["skills"])
	battle.debug_advance(0.5)
	_check(float(battle.sim.get_ally("shen")["shield"]) > 0.0, "manual: jinbi shield applied after cast time")
	battle._on_card_pressed("sang")
	battle._refresh_ui()
	s = battle.get_ui_snapshot()
	_check(int(battle.sim.stats["skills"]) == skills_before + 1, "manual: card tap casts huichun")
	_check(str(_card(s["cards"], "sang")["cd_text"]).begins_with("冷却"), "manual: sang cooldown text")
	battle._on_card_pressed("sang")
	_check(battle.toast_label.text == "技能冷却中", "manual: tap on cooldown shows toast", battle.toast_label.text)
	var skills_now := int(battle.sim.stats["skills"])
	battle.debug_advance(3.0)
	_check(int(battle.sim.stats["skills"]) == skills_now, "manual: no auto casts while auto OFF")
	battle._on_auto_pressed()
	s = battle.get_ui_snapshot()
	_check(bool(s["auto_on"]) and str(s["auto_button_text"]) == "自动", "auto toggle: back ON")
	battle._on_trust_pressed()
	s = battle.get_ui_snapshot()
	_check(bool(s["trust_on"]) and bool(s["auto_on"]), "trust: forces auto ON")
	_check(str(s["trust_button_text"]) == "托管中", "trust: label 托管中")
	battle._on_auto_pressed()
	s = battle.get_ui_snapshot()
	_check(not bool(s["trust_on"]) and not bool(s["auto_on"]), "trust: auto tap exits trust+auto")
	battle.sim.set_auto(false)
	battle.sim.set_trust(false)
	battle.sim.set_speed(1.0)
	battle._refresh_ui()
	var t0 := float(battle.sim.time)
	battle.debug_advance(1.0)
	var d1 := float(battle.sim.time) - t0
	_check(d1 > 0.9 and d1 < 1.1, "speed: x1 advances 1s per real second", str(d1))
	battle._on_speed_pressed()
	s = battle.get_ui_snapshot()
	_check(is_equal_approx(float(s["speed"]), 2.0) and str(s["speed_button_text"]) == "×2", "speed: x2 selected")
	t0 = float(battle.sim.time)
	battle.debug_advance(1.0)
	var d2 := float(battle.sim.time) - t0
	_check(d2 > 1.8 and d2 < 2.2, "speed: x2 advances 2s per real second", str(d2))
	battle._on_speed_pressed()
	s = battle.get_ui_snapshot()
	_check(is_equal_approx(float(s["speed"]), 1.0) and str(s["speed_button_text"]) == "×1", "speed: back to x1")
	_check(_layout_ok(s), "manual layout: bounds/readability", str(s["layout"]))

	# ---------------------------------------------------------------- run C: boss / victory / trust restart
	battle.debug_start(91003)
	battle.sim.set_auto(true)
	battle.sim.set_trust(false)
	battle.sim.set_speed(2.0)
	battle._refresh_ui()
	battle.debug_advance(27.0, 1.0 / 15.0)
	_check(float(battle.sim.time) > 53.0, "wave: reaches boss spawn window", str(battle.sim.time))
	_check(bool(battle.sim.boss_spawned), "boss: spawned at 52s wave")
	battle.debug_advance(1.5, 1.0 / 15.0)
	s = battle.get_ui_snapshot()
	_check(bool(s["boss_bar_visible"]), "boss: HUD bar visible")
	_check(str(s["boss_name_text"]) == "噬脉傀·赤炉", "boss: HUD name", str(s["boss_name_text"]))
	_check(bool(s["boss_alive"]), "boss: alive before test damage")
	battle.sim.debug_set_boss_hp_ratio(0.49)
	battle.debug_advance(3.0, 1.0 / 15.0)
	_check(bool(battle.sim.boss_core_done), "boss: core phase triggers at 50%")
	_check(int(battle.sim.stats["boss_summon"]) == 2, "boss: summons two adds", str(battle.sim.stats["boss_summon"]))
	battle._on_trust_pressed()
	s = battle.get_ui_snapshot()
	_check(bool(s["trust_on"]), "victory: trust armed before result")
	battle.sim.debug_clear_enemies()
	battle.debug_advance(0.2)
	s = battle.get_ui_snapshot()
	_check(bool(s["result_open"]) and bool(s["result_visible"]), "victory: result overlay opens")
	_check(str(s["result_title"]) == "炉火不熄", "victory: title", str(s["result_title"]))
	_check(str(s["result_big"]).begins_with("通关"), "victory: clear time shown", str(s["result_big"]))
	_check(bool(s["trust_countdown_visible"]), "victory+trust: 3s countdown visible")
	_check(bool(s["next_locked_visible"]), "victory: next-stage placeholder visible")
	_check(_layout_ok(s), "result layout: bounds/readability", str(s["layout"]))
	var frozen := float(battle.sim.time)
	battle.debug_advance(1.0)
	_check(is_equal_approx(float(battle.sim.time), frozen), "victory: battle timer frozen at result")
	battle.debug_advance(2.6)
	s = battle.get_ui_snapshot()
	_check(not bool(s["result_open"]), "trust: auto-restart after countdown")
	_check(float(s["time"]) < 2.0, "trust: restarted run is fresh", str(s["time"]))
	_check(bool(s["trust_on"]), "trust: remains ON across auto restart")
	battle._on_trust_pressed()
	_check(not bool(battle.sim.trust_on), "trust: can be turned off after restart")

	# ---------------------------------------------------------------- timeout defeat / retry
	battle.debug_prepare_timeout_defeat()
	battle.debug_advance(0.4)
	s = battle.get_ui_snapshot()
	_check(bool(s["result_open"]), "defeat: timeout reaches result")
	_check(str(s["result_title"]) == "灯火黯灭", "defeat: title", str(s["result_title"]))
	_check(str(s["result_big"]).find("时限") >= 0, "defeat: timeout reason", str(s["result_big"]))
	_check(not bool(s["trust_countdown_visible"]), "defeat: no trust auto-restart")
	_check(_layout_ok(s), "defeat layout: bounds/readability", str(s["layout"]))
	battle._on_retry_pressed()
	s = battle.get_ui_snapshot()
	_check(not bool(s["result_open"]) and bool(s["hud_visible"]), "retry: overlay closed, HUD back")
	_check(str(s["timer_text"]) == "01:30", "retry: timer reset")
	_check(int(battle.sim.alive_enemy_count()) == 0, "retry: no leftover enemies")
	_check(int(battle.sim.alive_ally_count()) == 3, "retry: all allies alive")
	_check(not bool(s["boss_bar_visible"]), "retry: boss bar hidden")
	for c in s["cards"]:
		_check(is_equal_approx(float(c["hp_ratio"]), 1.0) and str(c["cd_text"]) == "就绪",
			"retry: card %s reset" % str(c["key"]))

	# ---------------------------------------------------------------- card death UI
	battle.sim.debug_damage_unit("shen", 99999.0)
	battle.debug_advance(0.2)
	s = battle.get_ui_snapshot()
	var shen_card := _card(s["cards"], "shen")
	_check(bool(shen_card["dead"]), "death: shen card marked down")
	_check(str(shen_card["cd_text"]) == "倒地", "death: card shows 倒地", str(shen_card["cd_text"]))
	_check(is_equal_approx(float(shen_card["hp_ratio"]), 0.0), "death: card HP zero")
	battle._on_retry_pressed()
	battle.debug_advance(0.1)

	# ---------------------------------------------------------------- sim-only: waves / death / wipe
	var w = SimScript.new(555)
	w.debug_advance_without_render(3.0)
	_check(_any_enemy_cfg(w, "gray_nightmare"), "wave: w1 gray nightmares spawned")
	w.debug_advance_without_render(12.0)
	_check(_any_enemy_cfg(w, "vein_spider"), "wave: w2 spiders spawned")
	w.debug_advance_without_render(14.0)
	_check(_any_enemy_cfg(w, "molten_lizard") and _any_enemy_cfg(w, "charcoal_puppet"), "wave: w3 elite+puppet spawned")
	w.debug_advance_without_render(26.0)
	_check(bool(w.boss_spawned), "wave: boss spawned at 52s")
	w.debug_set_boss_hp_ratio(0.49)
	w.debug_advance_without_render(2.0)
	_check(bool(w.boss_core_done) and int(w.stats["boss_summon"]) == 2, "boss sim: 50% summons two adds")

	var d = SimScript.new(556)
	d.debug_advance_without_render(3.0)
	d.take_events()
	var victim_id := ""
	for e in d.enemies:
		if bool(e["alive"]):
			victim_id = str(e["id"])
			break
	_check(victim_id != "", "death sim: enemy available")
	d.debug_kill_unit(victim_id)
	var evs: Array = d.take_events()
	var got_death := false
	for ev in evs:
		if str(ev.get("type", "")) == "unit_died":
			got_death = true
	_check(got_death, "death sim: unit_died event emitted")
	_check(not bool(d.get_enemy(victim_id)["alive"]), "death sim: dead unit not targetable/alive")
	d.debug_kill_unit("shen")
	d.debug_kill_unit("cen")
	d.debug_kill_unit("sang")
	d.debug_advance_without_render(1.7)
	_check(str(d.result) == "defeat" and str(d.result_reason) == "wipe", "defeat sim: all allies down -> wipe defeat",
		str(d.result) + "/" + str(d.result_reason))

	# ---------------------------------------------------------------- sim-only: 5 auto rounds
	var wins := 0
	var durations: Array = []
	for i in 5:
		var sim5 = SimScript.new(20261128 + i)
		var steps := 0
		while not sim5.is_settled() and steps < 6000:
			sim5.tick(1.0 / 30.0)
			steps += 1
		var summary: Dictionary = sim5.get_run_summary()
		var won := str(summary["result"]) == "victory"
		if won:
			wins += 1
			durations.append(float(summary["time"]))
		print("SMOKE RUN | seed=%d result=%s time=%.2f skills=%d dmg=%d summon=%d" % [
			int(summary["seed"]), str(summary["result"]), float(summary["time"]),
			int(summary["skills"]), int(summary["damage"]), int(summary["boss_summon"])])
		_check(bool(sim5.is_settled()), "balance run %d settled" % (i + 1))
		_check(int(summary["skills"]) > 0 and float(summary["damage"]) > 0.0, "balance run %d has skills/damage" % (i + 1))
	_check(wins >= 4, "balance: auto wins >=4/5", str(wins))
	_check(durations.size() >= 4, "balance: durations recorded", str(durations))
	if durations.size() > 0:
		var all_range := true
		for dur in durations:
			if float(dur) < 45.0 or float(dur) > 90.0:
				all_range = false
		_check(all_range, "balance: every win 45-90s", str(durations))
		durations.sort()
		var med := float(durations[int(durations.size() / 2.0)])
		_check(med >= 55.0 and med <= 85.0, "balance: median 55-85s", str(med))

	# ---------------------------------------------------------------- back to title / final layout
	battle._show_title()
	s = battle.get_ui_snapshot()
	_check(str(s["screen"]) == "title" and bool(s["title_visible"]) and not bool(s["hud_visible"]), "title: return from battle")
	lay = s["layout"]
	_check(int(lay["out_of_bounds"]) == 0 and int(lay["text_overflow"]) == 0, "title layout final", str(lay))

	# ---------------------------------------------------------------- verdict
	if failures.is_empty():
		print("SMOKE_CHECKS ", checks)
		print("CULTIVATION_SMOKE_OK")
		quit(0)
	else:
		print("SMOKE_FAILURES ", failures.size(), " ", str(failures))
		print("CULTIVATION_SMOKE_FAIL")
		quit(1)
