extends SceneTree
## T-20261128-004 independent QA harness (QA-owned; no game-logic changes).
## Real GUI click path, real-time unattended trust run, focus pause, wave/readability
## probes, 1080x2400 / 720x1600 / 9:19.5 screenshots.
## Run: godot --path godot-cultivation-autobattler -s tools/qa_acceptance.gd
## Last line on success: QA_ACCEPTANCE_OK

const BattleScene = preload("res://scenes/battle.tscn")
const SimScript = preload("res://scripts/battle_sim.gd")
const OUT_DIR := "res://docs/qa_T-20261128-004/shots/"

var battle
var checks := 0
var failures: Array = []
var evidence: Array = []
var views: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String, detail: String = "") -> void:
	checks += 1
	if cond:
		print("QA PASS | ", msg, (" | " + detail) if detail != "" else "")
	else:
		failures.append(msg)
		print("QA FAIL | ", msg, " | ", detail)


func _ev(label: String, value: String) -> void:
	evidence.append("%s = %s" % [label, value])
	print("QA EVIDENCE | ", label, " = ", value)


func _snap() -> Dictionary:
	return battle.get_ui_snapshot()


func _card(s: Dictionary, key: String) -> Dictionary:
	for c in (s["cards"] as Array):
		if str(c["key"]) == key:
			return c
	return {}


func _collect_labels(node: Node, out: Array) -> void:
	if node is Label and (node as Label).visible:
		out.append((node as Label).text)
	for c in node.get_children():
		_collect_labels(c, out)


func _find_texture_button(node: Node, w: float, h: float) -> TextureButton:
	for c in node.get_children():
		if c is TextureButton:
			var tb := c as TextureButton
			if is_equal_approx(tb.size.x, w) and is_equal_approx(tb.size.y, h) and tb.visible:
				return tb
		var nested := _find_texture_button(c, w, h)
		if nested != null:
			return nested
	return null


func _find_result_button(x: float) -> TextureButton:
	for c in (battle.result_layer as Node).get_children():
		if c is TextureButton:
			var tb := c as TextureButton
			if tb.visible and is_equal_approx(tb.size.x, 320.0) and is_equal_approx(tb.size.y, 110.0) \
					and is_equal_approx(tb.position.x, x):
				return tb
	return null


func _hover_click(c: Control) -> void:
	var center: Vector2 = c.get_global_rect().get_center()
	var vp: Viewport = root
	var m := InputEventMouseMotion.new()
	m.position = center
	vp.push_input(m, true)
	await process_frame
	var p := InputEventMouseButton.new()
	p.button_index = MOUSE_BUTTON_LEFT
	p.pressed = true
	p.position = center
	vp.push_input(p, true)
	var r := InputEventMouseButton.new()
	r.button_index = MOUSE_BUTTON_LEFT
	r.pressed = false
	r.position = center
	vp.push_input(r, true)
	await process_frame
	await process_frame


func _wait(sec: float) -> void:
	var end := Time.get_ticks_usec() + int(sec * 1000000.0)
	while Time.get_ticks_usec() < end:
		await process_frame


func _sim_advance(sim, seconds: float, data: Dictionary) -> void:
	var left := seconds
	while left > 0.0001:
		var step := minf(0.05, left)
		sim.tick(step)
		left -= step
		sim_time_now = float(sim.time)
		for ev in sim.take_events():
			_collect_sim_event(ev, data)


func _probe_targets(sim, tag: String) -> void:
	var targeted := 0
	var moved := 0
	for a in (sim.allies as Array):
		if bool(a["alive"]) and str(a["target_id"]) != "":
			targeted += 1
		if float(a["y"]) < float(a["home_y"]) - 10.0:
			moved += 1
	_ev(tag + "_targets_moved", "targeted=%d moved=%d" % [targeted, moved])
	_check(targeted >= 2, tag + " auto target acquisition", "targeted=%d" % targeted)
	_check(moved >= 1, tag + " allies advance from formation", "moved=%d" % moved)


func _collect_sim_event(ev: Dictionary, data: Dictionary) -> void:
	var t := str(ev.get("type", ""))
	if t == "wave_warning":
		var w := int(ev.get("wave", 0))
		if not (data["warn_t"] as Dictionary).has(w):
			(data["warn_t"] as Dictionary)[w] = float(sim_time_now)
	elif t == "spawn":
		var cfgs: Array = data["spawns"]
		cfgs.append([float(sim_time_now), str(ev.get("cfg_id", ""))])
	elif t == "boss_spawn":
		data["boss_t"] = float(sim_time_now)
	elif t == "damage":
		if str(ev.get("faction", "")) == "ally":
			data["ally_hits"] = int(data["ally_hits"]) + 1
		else:
			data["enemy_hits"] = int(data["enemy_hits"]) + 1
	elif t == "unit_died":
		data["deaths"] = int(data["deaths"]) + 1
	elif t == "result":
		data["result_events"] = int(data["result_events"]) + 1


var sim_time_now := 0.0


func _wave_units(sim, idx: int) -> Array:
	var out: Array = []
	for e in (sim.enemies as Array):
		if bool(e["alive"]) and int(e["wave_index"]) == idx:
			out.append(e)
	return out


func _shot(v: Dictionary, name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = (v["sv"] as SubViewport).get_texture().get_image()
	if img == null or img.is_empty():
		_check(false, "screenshot " + name, "empty image")
		return
	img.save_png(ProjectSettings.globalize_path(OUT_DIR + name))
	print("QA SHOT | ", name, " ", img.get_width(), "x", img.get_height())


func _capture_sv(sv: SubViewport, name: String) -> Image:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = sv.get_texture().get_image()
	if img == null or img.is_empty():
		_check(false, "screenshot " + name, "empty image")
		return null
	img.save_png(ProjectSettings.globalize_path(OUT_DIR + name))
	print("QA SHOT | ", name, " ", img.get_width(), "x", img.get_height())
	return img


func _make_view(size: Vector2i) -> Dictionary:
	var sv := SubViewport.new()
	sv.size = size
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	sv.transparent_bg = false
	if size != Vector2i(1080, 2400):
		sv.size_2d_override = Vector2i(1080, 2400)
		sv.size_2d_override_stretch = true
	root.add_child(sv)
	var b = BattleScene.instantiate()
	sv.add_child(b)
	views.append({"sv": sv, "b": b})
	return {"sv": sv, "b": b}


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	# QA capture uses debug victories; do not leave a fake best time in user://.
	var best_path := ProjectSettings.globalize_path("user://shijinxing_best_time_1_7.txt")
	if FileAccess.file_exists(best_path):
		DirAccess.remove_absolute(best_path)
	battle = BattleScene.instantiate()
	root.add_child(battle)
	await process_frame
	await process_frame
	battle.set_capture_mode(true)

	# ================================================================ A. title / GUI
	var s: Dictionary = _snap()
	var lay: Dictionary = s["layout"]
	_check(str(s["screen"]) == "title", "A00 boot: title screen")
	_check(bool(s["title_visible"]) and not bool(s["result_open"]), "A01 boot: title visible, result closed")
	_check((s["cards"] as Array).size() == 3, "A02 three ally cards built")
	_check(bool(_card(s, "shen")["captain_seal"]) and not bool(_card(s, "cen")["captain_seal"]) \
		and not bool(_card(s, "sang")["captain_seal"]), "A03 captain seal only on shen")
	_check(int(lay["out_of_bounds"]) == 0 and int(lay["text_overflow"]) == 0,
		"A04 title layout: 0 overflow / 0 truncation", str(lay))
	_ev("title_layout", str(lay))
	var title_enter := _find_texture_button(battle.title_layer, 480.0, 150.0)
	_check(title_enter != null, "A05 title enter button found")
	if title_enter != null:
		await _hover_click(title_enter)
	s = _snap()
	_check(str(s["screen"]) == "battle" and bool(s["hud_visible"]), "A06 real GUI click starts battle")
	_check(str(s["timer_text"]) == "01:30", "A07 timer starts 01:30", str(s["timer_text"]))
	_check(bool(s["auto_on"]) and not bool(s["trust_on"]) and is_equal_approx(float(s["speed"]), 1.0),
		"A08 defaults auto ON / trust OFF / x1")
	_ev("battle_layout", str(s["layout"]))

	var hud_labels: Array = []
	_collect_labels(battle.hud, hud_labels)
	for want in ["炼气七层", "蚀灵 · 炼气六层", "12,480", "9,760", "1-7", "长明炉道", "01:30"]:
		_check(hud_labels.has(want), "A09 HUD text present: " + want, str(hud_labels))
	for key in ["shen", "cen", "sang"]:
		var cv: Dictionary = battle.card_views[key]
		var root_c: Control = cv["root"]
		var btn: Button = cv["button"]
		var hp: Control = cv["hp"]
		_check(root_c.size.x >= 300.0 - 0.5 and root_c.size.y >= 260.0 - 0.5,
			"A10 card %s size 300x260" % key, str(root_c.size))
		_check(btn.size.x >= 88.0 and btn.size.y >= 88.0, "A11 card %s touch area >=88x88" % key, str(btn.size))
		_check(hp.size.x >= 160.0 - 0.5 and hp.size.y >= 14.0 - 0.5, "A12 card %s HP bar 160x14" % key, str(hp.size))
	for key in ["trust", "auto", "speed", "back"]:
		var b: TextureButton = battle.button_views[key]["btn"]
		_check(b.size.x >= 88.0 and b.size.y >= 88.0, "A13 button %s >=88x88" % key, str(b.size))

	# ================================================================ B. click semantics
	await _hover_click(battle.button_views["auto"]["btn"] as Control)
	s = _snap()
	_check(not bool(s["auto_on"]) and str(s["auto_button_text"]) == "手动", "B00 click auto -> manual, label 手动")
	var skills_before := int(battle.sim.stats["skills"])
	await _hover_click(battle.card_views["cen"]["button"] as Control)
	_check(battle.toast_label.text == str(battle.ui_text.get("toast_target", "")),
		"B01 click cen card at t0 -> no-target toast", battle.toast_label.text)
	_check(int(battle.sim.stats["skills"]) == skills_before, "B02 illegal manual cast does not consume skill")
	await _hover_click(battle.card_views["shen"]["button"] as Control)
	battle.debug_advance(0.5, 1.0 / 60.0)
	_check(int(battle.sim.stats["skills"]) == skills_before + 1, "B03 click shen card -> manual cast accepted")
	_check(float(battle.sim.get_ally("shen")["shield"]) > 0.0, "B04 shen shield applied after 0.3s cast")
	await _hover_click(battle.card_views["sang"]["button"] as Control)
	battle.debug_advance(0.5, 1.0 / 60.0)
	_check(int(battle.sim.stats["skills"]) >= skills_before + 2, "B05 click sang card -> manual cast accepted")
	var shield_any := false
	for key in ["shen", "cen", "sang"]:
		if float(battle.sim.get_ally(key)["shield"]) > 0.0:
			shield_any = true
	_check(shield_any, "B06 huichun full-HP fallback gives a shield")
	await _hover_click(battle.button_views["speed"]["btn"] as Control)
	s = _snap()
	_check(is_equal_approx(float(s["speed"]), 2.0) and str(s["speed_button_text"]) == "×2", "B07 click speed -> x2")
	await _hover_click(battle.button_views["speed"]["btn"] as Control)
	s = _snap()
	_check(is_equal_approx(float(s["speed"]), 1.0) and str(s["speed_button_text"]) == "×1", "B08 click speed -> back x1")
	await _hover_click(battle.button_views["trust"]["btn"] as Control)
	s = _snap()
	_check(bool(s["trust_on"]) and bool(s["auto_on"]) and str(s["trust_button_text"]) == "托管中",
		"B09 click trust -> trust ON forces auto ON")
	await _hover_click(battle.button_views["auto"]["btn"] as Control)
	s = _snap()
	_check(not bool(s["trust_on"]) and not bool(s["auto_on"]) and str(s["auto_button_text"]) == "手动",
		"B10 auto tap while trust -> exits trust+auto")
	await _hover_click(battle.button_views["back"]["btn"] as Control)
	s = _snap()
	_check(str(s["screen"]) == "title" and bool(s["title_visible"]), "B11 back button returns to title")
	if title_enter != null:
		await _hover_click(title_enter)
	_check(str(battle.screen) == "battle", "B12 title click re-enters battle")

	# ================================================================ C. real-time speed / focus pause
	battle.set_capture_mode(false)
	Engine.max_fps = 60
	battle.debug_start(93001)
	battle.sim.set_auto(true)
	battle.sim.set_trust(false)
	battle.sim.set_speed(1.0)
	battle.focus_paused = false
	battle._refresh_ui()
	await _wait(0.4)
	var t0 := float(battle.sim.time)
	await _wait(0.5)
	var t1 := float(battle.sim.time)
	_ev("realtime_x1_delta_0.5s", "%.3f sim seconds" % (t1 - t0))
	_check(t1 - t0 > 0.35 and t1 - t0 < 0.75, "C00 real-time x1 advances ~0.5s")
	battle.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _wait(0.6)
	var t2 := float(battle.sim.time)
	_ev("focus_out_delta_0.6s", "%.3f sim seconds" % (t2 - t1))
	_check(absf(t2 - t1) < 0.08, "C01 focus-out pauses battle sim")
	_check(bool(battle.focus_paused), "C02 focus_paused flag set on focus-out")
	battle.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await _wait(0.5)
	var t3 := float(battle.sim.time)
	_ev("focus_in_delta_0.5s", "%.3f sim seconds" % (t3 - t2))
	_check(t3 - t2 > 0.3, "C03 focus-in resumes battle sim")
	battle.sim.set_speed(2.0)
	battle._refresh_ui()
	await _wait(0.5)
	var t4 := float(battle.sim.time)
	_ev("realtime_x2_delta_0.5s", "%.3f sim seconds" % (t4 - t3))
	_check(t4 - t3 > 0.75 and t4 - t3 < 1.5, "C04 real-time x2 advances ~1.0s")
	battle.sim.set_speed(1.0)
	battle._refresh_ui()

	# ================================================================ D. unattended trust run (real-time)
	battle.debug_start(93002)
	battle.sim.set_auto(true)
	battle.sim.set_trust(true)
	battle.sim.set_speed(2.0)
	battle.focus_paused = false
	battle._refresh_ui()
	var wall0 := Time.get_ticks_usec()
	var open_count := 0
	var last_open := false
	var first_result_time := 0.0
	var first_result_title := ""
	var countdown_before_pause := ""
	var restart_time := 0.0
	var restart_snapshot: Dictionary = {}
	var forced_focus := 0
	var saw_restart := false
	var paused_checked := false
	while Time.get_ticks_usec() - wall0 < 70000000:
		await process_frame
		if bool(battle.focus_paused):
			forced_focus += 1
			battle.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
		var now_open := bool(battle.result_open)
		if now_open and not last_open:
			open_count += 1
			if open_count == 1:
				first_result_time = float(battle.sim.time)
				first_result_title = str(battle.result_title.text)
				_ev("trust_result", "%s at sim %.2fs (wall %.1fs)" % [
					str(battle.sim.result), first_result_time,
					float(Time.get_ticks_usec() - wall0) / 1000000.0])
				_check(str(battle.sim.result) == "victory", "D00 unattended trust run wins")
				_check(str(battle.result_title.text) == "炉火不熄", "D01 victory title 炉火不熄",
					str(battle.result_title.text))
				_check(bool(battle.trust_countdown_label.visible), "D02 trust countdown visible")
				await _wait(0.2)
				countdown_before_pause = str(battle.trust_countdown_label.text)
				_check(countdown_before_pause.find("自动再战") >= 0, "D02b countdown text populated",
					countdown_before_pause)
				battle.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
				await _wait(1.0)
				_check(str(battle.trust_countdown_label.text) == countdown_before_pause,
					"D03 focus-out pauses trust countdown", str(battle.trust_countdown_label.text))
				_check(bool(battle.result_open), "D04 no auto-restart while focus paused")
				battle.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
				paused_checked = true
		if last_open and not now_open:
			saw_restart = true
			restart_time = float(battle.sim.time)
			restart_snapshot = _snap()
			break
		last_open = now_open
	_check(open_count == 1, "D05 no duplicate result overlay (open_count=1)", str(open_count))
	_check(paused_checked, "D06 countdown pause branch executed")
	_check(saw_restart, "D07 trust auto-restarts after victory countdown")
	_check(restart_time < 1.0, "D08 restarted run is fresh (sim time <1s)", "%.3f" % restart_time)
	_check(bool(restart_snapshot.get("trust_on", false)), "D09 trust stays ON across auto-restart")
	_check(str(restart_snapshot.get("timer_text", "")) in ["01:30", "01:29"], "D10 timer reset after restart",
		str(restart_snapshot.get("timer_text", "")))
	_check(int(battle.sim.alive_enemy_count()) == 0 and int(battle.sim.alive_ally_count()) == 3,
		"D11 restart has 3 allies / 0 enemies")
	_ev("trust_wall_seconds", "%.1f" % (float(Time.get_ticks_usec() - wall0) / 1000000.0))
	if forced_focus > 0:
		_ev("forced_focus_events", str(forced_focus))
	battle.set_capture_mode(true)
	await _hover_click(battle.button_views["trust"]["btn"] as Control)
	_check(not bool(battle.sim.trust_on), "D12 trust can be turned off after restart")

	# ================================================================ E. defeat / retry / home
	battle.debug_prepare_timeout_defeat()
	battle.debug_advance(0.5, 1.0 / 30.0)
	s = _snap()
	_check(bool(s["result_open"]) and str(s["result_title"]) == "灯火黯灭", "E00 timeout defeat result")
	_check(str(s["result_big"]).find("时限") >= 0, "E01 timeout reason text", str(s["result_big"]))
	_check(not bool(s["trust_countdown_visible"]), "E02 no trust countdown on defeat")
	_check(int(s["layout"]["out_of_bounds"]) == 0 and int(s["layout"]["text_overflow"]) == 0,
		"E03 defeat layout clean", str(s["layout"]))
	battle.debug_advance(2.0, 1.0 / 30.0)
	s = _snap()
	_check(bool(s["result_open"]) and str(s["result_title"]) == "灯火黯灭",
		"E04 no duplicate settlement after 2s on defeat", str(s))
	var retry_btn := _find_result_button(140.0)
	_check(retry_btn != null, "E05 retry button found")
	if retry_btn != null:
		await _hover_click(retry_btn)
	s = _snap()
	_check(not bool(s["result_open"]) and bool(s["hud_visible"]) and str(s["timer_text"]) == "01:30",
		"E06 GUI retry resets battle")
	_check(int(battle.sim.alive_enemy_count()) == 0 and int(battle.sim.alive_ally_count()) == 3,
		"E07 retry has no leftover enemies / 3 allies")
	for key in ["shen", "cen", "sang"]:
		_check(is_equal_approx(float(_card(s, key)["hp_ratio"]), 1.0) and str(_card(s, key)["cd_text"]) == "就绪",
			"E08 retry card %s full HP / 就绪" % key)
	battle.sim.debug_kill_unit("shen")
	battle.sim.debug_kill_unit("cen")
	battle.sim.debug_kill_unit("sang")
	battle.debug_advance(1.6, 1.0 / 30.0)
	s = _snap()
	_check(bool(s["result_open"]) and str(s["result_title"]) == "灯火黯灭", "E09 wipe defeat result")
	_check(str(s["result_big"]).find("全员") >= 0, "E10 wipe reason text", str(s["result_big"]))
	for key in ["shen", "cen", "sang"]:
		_check(bool(_card(s, key)["dead"]) and str(_card(s, key)["cd_text"]) == "倒地",
			"E11 card %s shows 倒地" % key)
	var home_btn := _find_result_button(620.0)
	_check(home_btn != null, "E12 home button found")
	if home_btn != null:
		await _hover_click(home_btn)
	_check(str(battle.screen) == "title", "E13 GUI home returns to title")

	# ================================================================ F. wave / combat probe (sim)
	var probe = SimScript.new(92001)
	probe.set_auto(true)
	probe.set_trust(false)
	probe.set_speed(1.0)
	var data := {"warn_t": {}, "spawns": [], "boss_t": -1.0, "ally_hits": 0, "enemy_hits": 0,
		"deaths": 0, "result_events": 0}
	sim_time_now = 0.0
	_sim_advance(probe, 1.1, data)
	_check(_wave_units(probe, 1).size() == 3, "F00 W1 has 3 enemies", str(_wave_units(probe, 1).size()))
	_sim_advance(probe, 12.0, data)
	_check(_wave_units(probe, 2).size() == 4, "F01 W2 has 4 enemies", str(_wave_units(probe, 2).size()))
	_sim_advance(probe, 14.0, data)
	_check(_wave_units(probe, 3).size() == 4, "F02 W3 has 4 enemies", str(_wave_units(probe, 3).size()))
	_sim_advance(probe, 14.5, data)
	_check(_wave_units(probe, 4).size() == 5, "F03 W4 has 5 enemies", str(_wave_units(probe, 4).size()))
	_sim_advance(probe, 12.0, data)
	_check(bool(probe.boss_spawned), "F04 boss spawned", "t=%.2f" % float(probe.time))
	_check(not (probe.boss as Dictionary).is_empty() and str(probe.boss["display_name"]) == "噬脉傀·赤炉",
		"F05 boss name", str(probe.boss.get("display_name", "")))
	_check(is_equal_approx(float(probe.boss["display_h"]), 420.0), "F06 boss display height 420")
	var warn_t: Dictionary = data["warn_t"]
	_ev("wave_warning_times", str(warn_t))
	_check(warn_t.has(1) and absf(float(warn_t[1]) - 0.0) <= 0.6, "F07 W1 warning at 0s", str(warn_t.get(1)))
	_check(warn_t.has(2) and absf(float(warn_t[2]) - 12.0) <= 0.6, "F08 W2 warning at 12s", str(warn_t.get(2)))
	_check(warn_t.has(3) and absf(float(warn_t[3]) - 26.0) <= 0.6, "F09 W3 warning at 26s", str(warn_t.get(3)))
	_check(warn_t.has(4) and absf(float(warn_t[4]) - 40.0) <= 0.6, "F10 W4 warning at 40s", str(warn_t.get(4)))
	_check(warn_t.has(5) and absf(float(warn_t[5]) - 52.0) <= 0.6, "F11 boss warning at 52s", str(warn_t.get(5)))
	var cfg_counts := {}
	for row in (data["spawns"] as Array):
		var cid := str(row[1])
		cfg_counts[cid] = int(cfg_counts.get(cid, 0)) + 1
	for cid in ["gray_nightmare", "vein_spider", "molten_lizard", "charcoal_puppet"]:
		_check(int(cfg_counts.get(cid, 0)) > 0, "F12 enemy type spawned: " + cid,
			str(cfg_counts))
	_ev("spawn_counts", str(cfg_counts))
	_check(int(data["ally_hits"]) > 0, "F14 allies take damage (受击)", str(data["ally_hits"]))
	_check(int(data["enemy_hits"]) > 0, "F15 enemies take damage", str(data["enemy_hits"]))
	_check(int(data["deaths"]) > 0, "F16 unit death events occur", str(data["deaths"]))
	_check(int(probe.stats["skills"]) > 0, "F17 auto skills cast", str(probe.stats["skills"]))
	probe.debug_set_boss_hp_ratio(0.49)
	_sim_advance(probe, 2.5, data)
	_check(bool(probe.boss_core_done), "F18 boss 50% core phase triggers")
	_check(int(probe.stats["boss_summon"]) == 2, "F19 boss core summons 2 adds", str(probe.stats["boss_summon"]))
	var haste := float(probe.boss["atk_interval"])
	_ev("boss_atk_interval_after_core", "%.3f" % haste)
	_check(absf(haste - 1.667 / 1.2) < 0.02, "F20 boss +20% attack speed after core", "%.3f" % haste)
	var result_before := str(probe.result)
	probe.tick(1.0)
	var result_events_after := 0
	for ev in probe.take_events():
		if str(ev.get("type", "")) == "result":
			result_events_after += 1
	_check(result_events_after == 0, "F21 no repeated settlement while fighting")
	_ev("sim_result_before_after_1s", "%s/%s" % [result_before, str(probe.result)])

	# wipe timing + timeout checks
	var wipe = SimScript.new(92002)
	wipe.debug_advance_without_render(3.0)
	wipe.debug_kill_unit("shen")
	wipe.debug_kill_unit("cen")
	wipe.debug_kill_unit("sang")
	wipe.debug_advance_without_render(1.4)
	_check(str(wipe.result) == "", "F22 wipe not settled before 1.5s", str(wipe.result))
	wipe.debug_advance_without_render(0.2)
	_check(str(wipe.result) == "defeat" and str(wipe.result_reason) == "wipe",
		"F23 wipe settles at ~1.5s", str(wipe.result) + "/" + str(wipe.result_reason))

	# early-run movement/targeting (3.5s, W1 on field) — independent of late-fight positions
	var move_sim = SimScript.new(92003)
	move_sim.set_auto(true)
	move_sim.set_trust(false)
	move_sim.set_speed(1.0)
	var mdata := {"warn_t": {}, "spawns": [], "boss_t": -1.0, "ally_hits": 0, "enemy_hits": 0,
		"deaths": 0, "result_events": 0}
	_sim_advance(move_sim, 3.5, mdata)
	_probe_targets(move_sim, "F13a")

	# ================================================================ G. readability
	battle.debug_start(93005)
	battle.sim.set_auto(true)
	battle.sim.set_trust(false)
	battle._refresh_ui()
	var float_sizes := {}
	var max_floats := 0
	for i in 80:
		battle.debug_advance(0.05, 0.05)
		var vis := 0
		for p in battle.float_pool:
			var l: Label = p["label"]
			if l.visible:
				vis += 1
				float_sizes[int(l.get_theme_font_size("font_size"))] = true
		max_floats = maxi(max_floats, vis)
	_ev("float_font_sizes", str(float_sizes.keys()))
	_ev("max_visible_floats", str(max_floats))
	_check(int(battle.float_pool.size()) == 8, "G00 float pool size 8", str(battle.float_pool.size()))
	_check(max_floats <= 8, "G01 max simultaneous floats <=8", str(max_floats))
	_check(float_sizes.has(46) or float_sizes.has(54), "G02 damage float >=46px", str(float_sizes.keys()))
	var ally_bar_ok := true
	var enemy_bar_ok := true
	for id in battle.unit_views.keys():
		var v: Dictionary = battle.unit_views[id]
		if v["bar"] != null:
			var mb: Control = v["bar"]
			var u: Dictionary = battle.sim.get_enemy(str(id)) if str(id).begins_with("e") or str(id) == "boss" else battle.sim.get_ally(str(id))
			if not u.is_empty() and str(u["faction"]) == "ally":
				if mb.size.x < 120.0 - 0.5 or mb.size.y < 12.0 - 0.5:
					ally_bar_ok = false
			elif not u.is_empty():
				if mb.size.x < 96.0 - 0.5 or mb.size.y < 10.0 - 0.5:
					enemy_bar_ok = false
	_check(ally_bar_ok, "G03 ally HP bars >=120x12")
	_check(enemy_bar_ok, "G04 enemy HP bars >=96x10")
	_check(battle.boss_bar.size.x >= 520.0 - 0.5 and battle.boss_bar.size.y >= 18.0 - 0.5,
		"G05 boss HUD bar 520x18", str(battle.boss_bar.size))

	battle.debug_start(93006)
	battle.sim.set_auto(true)
	battle.sim.set_trust(false)
	battle._refresh_ui()
	battle.debug_advance(55.8, 1.0 / 30.0)
	var guard := 0
	var boss_cast_kind := ""
	var report_at_cast := ""
	while guard < 40:
		var cast: Dictionary = battle.sim.boss.get("cast", {}) if not (battle.sim.boss as Dictionary).is_empty() else {}
		boss_cast_kind = str(cast.get("kind", ""))
		if boss_cast_kind == "molten" or boss_cast_kind == "pulse":
			report_at_cast = str(battle.report_latest.text)
			battle.debug_advance(0.35, 1.0 / 30.0)
			break
		battle.debug_advance(0.25, 1.0 / 30.0)
		guard += 1
	_check(boss_cast_kind in ["molten", "pulse"], "G06 boss telegraph cast starts", boss_cast_kind)
	var warn_names: Array = []
	for item in battle.vfx_pool.get("warn_circle", []):
		if bool(item["active"]) and float(item["ttl"]) > 0.0:
			warn_names.append("%s ttl=%.2f scale=%.2f" % [
				str(item["name"]), float(item["ttl"]), (item["node"] as Node2D).scale.x])
	_ev("active_boss_warn_vfx", str(warn_names))
	var warn_ok := false
	for item in battle.vfx_pool.get("warn_circle", []):
		if bool(item["active"]) and float(item["ttl"]) >= 0.7:
			warn_ok = true
	_check(warn_ok, "G07 boss telegraph >=0.8s visible (remaining ttl>=0.7 after 0.35s)")
	var report_has_warn := report_at_cast.find("预警") >= 0
	for line in battle.report_lines:
		if str(line).find("预警") >= 0:
			report_has_warn = true
	_check(report_has_warn, "G08 telegraph report line",
		report_at_cast + " | " + str(battle.report_lines))

	# ================================================================ H. screenshots
	var main := _make_view(Vector2i(1080, 2400))
	var mb = main["b"]
	await process_frame
	await process_frame
	mb.set_capture_mode(true)
	await _shot(main, "qa_01_title_1080x2400.png")
	mb.debug_start(94001)
	mb.sim.set_auto(true)
	mb.sim.set_trust(false)
	mb._refresh_ui()
	mb.debug_advance(3.6, 1.0 / 60.0)
	await _shot(main, "qa_02_w1_1080x2400.png")
	mb.debug_start(94002)
	mb.sim.set_auto(true)
	mb.sim.set_trust(false)
	mb._refresh_ui()
	mb.debug_advance(29.5, 1.0 / 30.0)
	await _shot(main, "qa_03_w3_1080x2400.png")
	mb.debug_start(94003)
	mb.sim.set_auto(true)
	mb.sim.set_trust(false)
	mb._refresh_ui()
	mb.debug_advance(55.8, 1.0 / 30.0)
	var g2 := 0
	while g2 < 40:
		var cast2: Dictionary = mb.sim.boss.get("cast", {}) if not (mb.sim.boss as Dictionary).is_empty() else {}
		var ck := str(cast2.get("kind", ""))
		if ck == "molten" or ck == "pulse":
			mb.debug_advance(0.5, 1.0 / 30.0)
			break
		mb.debug_advance(0.25, 1.0 / 30.0)
		g2 += 1
	await _shot(main, "qa_04_boss_telegraph_1080x2400.png")
	mb.sim.debug_set_boss_hp_ratio(0.49)
	mb.debug_advance(2.5, 1.0 / 30.0)
	mb.sim.debug_clear_enemies()
	mb.debug_advance(0.4, 1.0 / 30.0)
	await _shot(main, "qa_05_victory_1080x2400.png")
	mb.debug_prepare_timeout_defeat()
	mb.debug_advance(0.5, 1.0 / 30.0)
	await _shot(main, "qa_06_defeat_1080x2400.png")

	var small := _make_view(Vector2i(720, 1600))
	var sb = small["b"]
	await process_frame
	await process_frame
	sb.set_capture_mode(true)
	sb.debug_start(94011)
	sb.sim.set_auto(true)
	sb.sim.set_trust(false)
	sb._refresh_ui()
	sb.debug_advance(29.5, 1.0 / 30.0)
	await _shot(small, "qa_07_w3_720x1600.png")
	var s_layout: Dictionary = sb.get_ui_snapshot()["layout"]
	_check(int(s_layout["out_of_bounds"]) == 0 and int(s_layout["text_overflow"]) == 0 \
		and float(s_layout["min_button"][0]) >= 88.0 and float(s_layout["min_button"][1]) >= 88.0,
		"H00 720x1600 layout audit clean", str(s_layout))
	_ev("layout_720", str(s_layout))
	sb.debug_start(94012)
	sb.sim.set_auto(true)
	sb.sim.set_trust(false)
	sb._refresh_ui()
	sb.debug_advance(55.8, 1.0 / 30.0)
	await _shot(small, "qa_08_boss_720x1600.png")
	var sb_layout: Dictionary = sb.get_ui_snapshot()["layout"]
	_check(int(sb_layout["out_of_bounds"]) == 0 and int(sb_layout["text_overflow"]) == 0,
		"H01 720x1600 boss layout audit clean", str(sb_layout))

	# 9:19.5 (1080x2340): actual 1080x2400 render -> aspect=keep letterbox (same rule as
	# project.godot stretch/aspect="keep"). Inner 1080x2400 viewport + keep-aspect-centered
	# TextureRect in a 1080x2340 viewport; side bars prove no horizontal crop.
	var inner95 := _make_view(Vector2i(1080, 2400))
	var ib95 = inner95["b"]
	await process_frame
	await process_frame
	ib95.set_capture_mode(true)
	var outer := SubViewport.new()
	outer.size = Vector2i(1080, 2340)
	outer.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	outer.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	outer.transparent_bg = false
	root.add_child(outer)
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 1)
	black.position = Vector2.ZERO
	black.size = Vector2(1080, 2340)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(black)
	var keep_rect := TextureRect.new()
	keep_rect.texture = (inner95["sv"] as SubViewport).get_texture()
	keep_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	keep_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	keep_rect.position = Vector2.ZERO
	keep_rect.size = Vector2(1080, 2340)
	keep_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(keep_rect)
	views.append({"sv": outer, "b": null})
	var img95: Image = await _capture_sv(outer, "qa_09_title_9x19_5_1080x2340.png")
	if img95 != null:
		_check(img95.get_width() == 1080 and img95.get_height() == 2340,
			"H02 9:19.5 image is 1080x2340", "%dx%d" % [img95.get_width(), img95.get_height()])
		var min_x := 1080
		var max_x := -1
		for y in 2340:
			if y % 4 != 0:
				continue
			for x in 1080:
				var c := img95.get_pixel(x, y)
				if (c.r + c.g + c.b) > 0.02:
					min_x = mini(min_x, x)
					max_x = maxi(max_x, x)
		_ev("content_bbox_x_9x19_5", "%d..%d of 1080" % [min_x, max_x])
		_check(min_x >= 8 and max_x <= 1072, "H03 9:19.5 side letterbox (no horizontal crop)",
			"%d..%d of 1080" % [min_x, max_x])
		var left := img95.get_pixel(0, 1170)
		var right := img95.get_pixel(1079, 1170)
		var top_c := img95.get_pixel(540, 0)
		var bottom_c := img95.get_pixel(540, 2339)
		_ev("edge_pixels_9x19_5", "L=%.3f R=%.3f T=%.3f B=%.3f" % [
			left.r + left.g + left.b, right.r + right.g + right.b,
			top_c.r + top_c.g + top_c.b, bottom_c.r + bottom_c.g + bottom_c.b])
		_check((left.r + left.g + left.b) < 0.01 and (right.r + right.g + right.b) < 0.01,
			"H04 9:19.5 black side bars")
		_check((top_c.r + top_c.g + top_c.b) > 0.01 and (bottom_c.r + bottom_c.g + bottom_c.b) > 0.01,
			"H05 9:19.5 full-height content (no vertical crop)")
	ib95.debug_start(94021)
	ib95.sim.set_auto(true)
	ib95.sim.set_trust(false)
	ib95._refresh_ui()
	ib95.debug_advance(29.5, 1.0 / 30.0)
	await _capture_sv(outer, "qa_10_w3_9x19_5_1080x2340.png")

	# ================================================================ verdict
	for v in views:
		if v["b"] != null:
			(v["b"] as Node).queue_free()
		(v["sv"] as Node).queue_free()
	print("QA_CHECKS ", checks)
	if failures.is_empty():
		print("QA_ACCEPTANCE_OK")
		quit(0)
	else:
		print("QA_FAILURES ", failures.size(), " ", str(failures))
		print("QA_ACCEPTANCE_FAIL")
		quit(1)
