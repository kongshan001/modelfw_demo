extends SceneTree
## 真实 GPU 自动演示：部署 → 搜刮 2 箱 → 交火 → 背包 → 撤离 → 结算 → 回基地（完整一局）。
## 用法：godot --path godot-extraction-raid --resolution 1280x720 -s tools/autoplay_extraction.gd
## 末行：EXTRACTION_AUTOPLAY_OK

const SAVE := "user://afterwave_autoplay_save.json"

var main
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		print("PASS  " + msg)
	else:
		failures.append(msg)
		printerr("FAIL  " + msg)


func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _mouse_left(pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = Vector2(640, 360)
	ev.global_position = Vector2(640, 360)
	ev.pressed = pressed
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _await_physics(count: int) -> void:
	for _i in range(count):
		await physics_frame


func _run() -> void:
	var abs_save := ProjectSettings.globalize_path(SAVE)
	if FileAccess.file_exists(abs_save):
		DirAccess.remove_absolute(abs_save)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main.demo_use_save_path(SAVE)
	main.demo_reset_state()
	await _await_physics(20)
	_check(main.demo_get_mode() == "base", "autoplay: 启动进入基地")
	# 真实点击“部署行动”
	var base = main.demo_get_base_screen()
	var click_ev := InputEventMouseButton.new()
	click_ev.button_index = MOUSE_BUTTON_LEFT
	click_ev.position = base.DEPLOY_RECT.get_center()
	click_ev.global_position = click_ev.position
	click_ev.pressed = true
	root.push_input(click_ev, true)
	var up_ev := InputEventMouseButton.new()
	up_ev.button_index = MOUSE_BUTTON_LEFT
	up_ev.position = click_ev.position
	up_ev.global_position = click_ev.position
	up_ev.pressed = false
	root.push_input(up_ev, true)
	await _await_physics(10)
	_check(main.demo_get_mode() == "raid", "autoplay: 点击部署进入行动")
	main.demo_set_god(true)
	await _await_physics(10)

	# 1) 搜刮第一箱（真实按住 E）
	var chests: Array = main.demo_get_chests()
	var inv = main.demo_get_inventory()
	var rules = main.demo_get_rules()
	main.demo_teleport(chests[0].global_position + Vector2(0, 48))
	main.demo_aim_at(chests[0].global_position)
	await _await_physics(6)
	_check(main.hud.prompt_text.begins_with("按住 E 搜索"), "autoplay: 靠近补给箱出现按住 E 提示")
	_key(KEY_E, true)
	await _await_physics(60)
	_key(KEY_E, false)
	await _await_physics(4)
	_check(chests[0].opened_before and rules.chests_searched == 1, "autoplay: 按住 E 搜完第 1 个补给箱")
	_check(inv.total_count() >= 2, "autoplay: 第 1 箱物资进入背包（%d 件）" % inv.total_count())

	# 2) 搜刮第二箱（真实按住 E）→ 激活撤离点
	main.demo_teleport(chests[2].global_position + Vector2(0, 48))
	main.demo_aim_at(chests[2].global_position)
	await _await_physics(6)
	_key(KEY_E, true)
	await _await_physics(60)
	_key(KEY_E, false)
	await _await_physics(6)
	_check(chests[2].opened_before and rules.chests_searched == 2, "autoplay: 按住 E 搜完第 2 个补给箱")
	_check(rules.activated and main.hud.chests_opened == 2, "autoplay: 搜满 2 箱激活撤离点")

	# 3) 交火：staged 战斗 + 真实按住左键连续射击
	main.demo_stage_combat()
	await _await_physics(4)
	_mouse_left(true)
	var saw_tracer := false
	var saw_particles := false
	var saw_bullet := false
	var fire_frames := 0
	for i in range(140):
		var enemies: Array = main.demo_get_enemies()
		var target = null
		for en in [enemies[0], enemies[1], enemies[6]]:
			if is_instance_valid(en) and en.is_alive():
				target = en
				break
		if target != null:
			main.demo_aim_at(target.global_position)
		await physics_frame
		fire_frames += 1
		if main.fx != null and main.fx.tracers.size() > 0:
			saw_tracer = true
		if main.fx != null and main.fx.particles.size() > 0:
			saw_particles = true
		if main.bullets.size() > 0:
			saw_bullet = true
		if main.kills >= 2:
			break
	_mouse_left(false)
	await _await_physics(6)
	_check(main.kills >= 2, "autoplay: 连续射击击破 2 个敌人（kills=%d）" % main.kills)
	_check(saw_tracer and saw_particles, "autoplay: 射击曳光与命中飞溅粒子出现")
	_check(saw_bullet, "autoplay: 敌方弹丸在场（交火双向）")

	# 4) 背包：真实 Tab 暂停 / 关闭
	_key(KEY_TAB, true)
	await process_frame
	_key(KEY_TAB, false)
	await process_frame
	await process_frame
	var pack = main.demo_get_backpack()
	_check(pack.visible and self.paused, "autoplay: Tab 打开背包并暂停世界")
	await _await_physics(10)
	_key(KEY_TAB, true)
	await process_frame
	_key(KEY_TAB, false)
	await process_frame
	await process_frame
	_check(not pack.visible and not self.paused, "autoplay: Tab 关闭背包并恢复世界")

	# 5) 撤离：站入升降台 3 秒 → 结算成功
	main.demo_set_manual_interaction(false)
	main.demo_teleport(main.demo_get_extraction().global_position)
	main.demo_aim_at(main.demo_get_extraction().global_position + Vector2(0, -60))
	var frames := 0
	var saw_countdown := false
	while main.demo_get_mode() == "raid" and frames < 300:
		await physics_frame
		frames += 1
		if main.hud.prompt_text.begins_with("撤离中"):
			saw_countdown = true
	_check(saw_countdown, "autoplay: 升降台内显示撤离倒计时")
	_check(main.demo_get_mode() == "result", "autoplay: 站满 3 秒进入结算")
	var result: Dictionary = main.demo_get_result()
	_check(result.get("success", false) == true and result.get("reason", "") == "撤离成功", "autoplay: 结算记录撤离成功")
	var st = main.demo_get_state()
	_check(st.credits > 0 and st.warehouse.size() > 0, "autoplay: 物资入库 + 回响点到账（credits=%d, stash=%d）" % [st.credits, st.warehouse.size()])

	# 6) 结算 → ESC 返回基地
	_key(KEY_ESCAPE, true)
	await process_frame
	await process_frame
	_key(KEY_ESCAPE, false)
	await process_frame
	await process_frame
	_check(main.demo_get_mode() == "base" and main.demo_get_base_screen() != null, "autoplay: 结算页 ESC 返回基地")
	_check(st.stats["runs"] == 1 and st.stats["extractions"] == 1, "autoplay: 统计 runs/extractions = 1")

	# 7) 存档落盘校验
	var reloaded = load("res://scripts/game_state.gd").new(SAVE)
	_check(reloaded.load_save(), "autoplay: 存档可读")
	_check(reloaded.credits == st.credits and reloaded.warehouse.size() == st.warehouse.size(), "autoplay: 重开档回响点/器材柜一致")
	DirAccess.remove_absolute(abs_save)

	main.free()
	await process_frame
	print("EXTRACTION_AUTOPLAY checks=%d failures=%d" % [checks, failures.size()])
	if failures.is_empty():
		print("EXTRACTION_AUTOPLAY_OK")
		quit(0)
	else:
		quit(1)
