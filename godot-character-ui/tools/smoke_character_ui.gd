extends SceneTree

# Headless smoke for 云璃 · 人物属性 (≥60 checks).
#   godot --headless --path . -s tools/smoke_character_ui.gd
# Last line: CHARACTER_UI_SMOKE_OK checks=<n> failures=0

var ui: CharUI
var state: CharState
var main_scene: Control
var failures := 0
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		print("  ok  ", msg)
	else:
		failures += 1
		printerr("  FAIL ", msg)


func key_event(code: int, shift_pressed: bool = false) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.keycode = code
	ev.shift_pressed = shift_pressed
	return ev


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _max_row(report: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	for r in report["rows"]:
		if bool(r["counted"]):
			if best.is_empty() or float(r["dev_pct"]) > float(best["dev_pct"]):
				best = r
	return best


func _run() -> void:
	print("== character UI smoke ==")
	main_scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame
	await process_frame
	ui = main_scene.get("ui")
	state = main_scene.get("state")
	await _wait(0.5)

	# ------------------------------------------------ boot & default state
	check(ui != null, "UI controller exists")
	check(state != null, "data model exists")
	check(ui.is_panel_open(), "panel opens on boot")
	check(ui.is_stage_settled(), "panel intro animation has settled (alpha=1, scale=1)")
	check(not ui.add_dialog.is_open() and not ui.reset_dialog.is_open() and not ui.info_dialog.is_open(), "no dialog open on boot")
	check(state.level == 95, "default level is 95")
	check(state.base == [136, 105, 678, 105, 203], "default 五维 = 136/105/678/105/203 (reference frame)")
	check(state.potential == 0, "default 潜力 is 0 (matches reference frame)")
	check(state.hp_pair() == "2541/2541", "气血 reads 2541/2541")
	check(state.mp_pair() == "2313/2313", "魔法 reads 2313/2313")
	var c0 := state.combat()
	check(c0["攻击"] == 1563 and c0["防御"] == 832 and c0["速度"] == 433 and c0["灵力"] == 637, "attack/defense/speed/spirit = 1563/832/433/637")
	check(ui._exp_bar.text == "6155324/11897021", "exp bar text matches reference values")
	check(ui._vigor_bar.text == "1910/1930", "vigor bar text matches reference values")
	check(ui._rank_value.text == "正六品灵羽卫", "rank label shows 官职")
	check(ui._fame_label.text == "名誉：800", "fame label reads 名誉：800")
	check(ui._name_label.text == "云璃", "name label reads 云璃 (original demo name)")
	check(ui._level_label.text == "95 级", "level label reads 95 级")
	check(ui._row_l_values[0].text == "2541/2541" and ui._row_l_values[5].text == "637", "stat grid bound to model")
	check(ui._sub_line.text.contains("灵汐谷") and ui._sub_line.text.contains("战力"), "sect + power sub-line present")
	check(not ui._alloc_plus[0].visible, "alloc + buttons hidden while 潜力 = 0 (1:1 default view)")
	check(ui._scheme_btns[0].kind == GlossButton.Kind.CYAN and ui._scheme_btns[1].kind == GlossButton.Kind.BLUE, "scheme slot 0 is highlighted")

	# ------------------------------------------------ F1 alignment overlay (default view)
	check(ui.handle_key(key_event(KEY_F1)), "F1 key is handled")
	check(ui.is_align_overlay_visible(), "F1 turns the alignment overlay on")
	await _wait(0.25)
	var rep := ui.get_align_report()
	check(int(rep["count"]) >= 60, "alignment report covers >= 60 entries (count=%d)" % int(rep["count"]))
	check(int(rep["counted"]) >= 55, "counted reference entries >= 55 (counted=%d)" % int(rep["counted"]))
	check(float(rep["max_dev_pct"]) <= 3.0, "key geometry within 3%% of reference targets (max %.3f%%)" % float(rep["max_dev_pct"]))
	var worst := _max_row(rep)
	print("  info max deviation row: ", worst.get("name", "?"), " ", float(worst.get("dev_pct", 0.0)))
	var added := 0
	for r in rep["rows"]:
		if bool(r["added"]):
			added += 1
			if added == 1:
				check(not bool(r["counted"]), "added control '%s' is excluded from max deviation" % r["name"])
	check(added >= 1, "added interactive controls are marked and excluded (added=%d)" % added)
	check(ui.handle_key(key_event(KEY_F1)) and not ui.is_align_overlay_visible(), "F1 toggles the overlay off")
	check(ui.handle_key(key_event(KEY_F3)), "F3 key is handled")
	await process_frame
	check(ui._fps_label.visible, "F3 shows the fps label")
	ui.handle_key(key_event(KEY_F3))

	# ------------------------------------------------ tooltip / hover
	ui._on_left_row_hover(5)
	await _wait(0.2)
	check(ui.is_tooltip_visible(), "hovering 灵力 shows the tooltip")
	check(ui.get_tooltip_content() == "1点魔力增加0.7点灵力", "tooltip text equals the reference frame text")
	check(ui._tip_box.position.x >= 8.0 and ui._tip_box.end.x <= 1272.0 and ui._tip_box.position.y >= 60.0, "tooltip stays on screen")
	ui._on_row_unhover()
	await process_frame
	check(not ui.is_tooltip_visible(), "leaving the row hides the tooltip")
	ui._on_left_row_hover(2)
	check(ui.get_tooltip_content() == "1点力量增加0.7点攻击", "攻击 tooltip: 1点力量增加0.7点攻击")
	ui._on_row_unhover()
	ui._on_right_row_hover(4)
	check(ui.get_tooltip_content() == "增加敏捷可提高速度", "敏捷 tooltip text")
	ui._on_row_unhover()
	ui._on_right_row_hover(5)
	check(ui.get_tooltip_content().contains("加点方案"), "潜力 tooltip mentions 加点方案")
	ui._on_row_unhover()

	# ------------------------------------------------ 加点方案 popup (推荐 / 其他 / 自定义)
	check(ui.open_add_point(), "opening 加点方案 succeeds")
	await _wait(0.55)
	check(ui.add_dialog.is_open(), "add-point dialog is open")
	check(ui.add_dialog.active_tab == AddPointDialog.TAB_REC, "opens on the 推荐 tab")
	check(ui.add_dialog.get_selected_rec() == "9li1min", "使用中 scheme preselected (9力1敏)")
	check(ui.add_dialog._pies.size() == 3 and ui.add_dialog._pies[0].visible and not ui.add_dialog._other_rows[0].visible, "推荐 view shows 3 pies, 其他 rows hidden")
	check(ui.add_dialog._pies[0].size.x > 99.0 and ui.add_dialog._pies[0].size.x < 102.0, "pie diameter ≈ 100 px (target 100.2)")
	# F1 with popup open
	ui.set_align_overlay_visible(true)
	await _wait(0.2)
	var rep2 := ui.get_align_report()
	check(int(rep2["count"]) >= int(rep["count"]) + 11, "popup adds >= 11 F1 entries (count=%d)" % int(rep2["count"]))
	var names: Array = []
	for r in rep2["rows"]:
		names.append(r["name"])
	check(names.has("popup") and names.has("popup_x") and names.has("popup_title"), "F1 includes popup card / X / title")
	check(names.has("tab_rec") and names.has("tab_oth") and names.has("tab_cus") and names.has("pie1") and names.has("btn_confirm"), "F1 includes tabs, pies and confirm button")
	check(float(rep2["max_dev_pct"]) <= 3.0, "popup geometry within 3%% (max %.3f%%)" % float(rep2["max_dev_pct"]))
	ui.set_align_overlay_visible(false)
	# modal guards
	check(not ui.request_reset(), "reset dialog blocked while add-point popup is open")
	check(not ui.level_up(), "level-up blocked while popup is open")
	# pie selection
	ui.add_dialog.select_pie(1)
	check(ui.add_dialog.get_selected_rec() == "10li", "clicking pie 2 selects 10力")
	# keyboard tab switch
	check(ui.handle_key(key_event(KEY_2)) and ui.add_dialog.active_tab == AddPointDialog.TAB_OTH, "key 2 switches to 其他 tab")
	await _wait(0.2)
	check(ui.add_dialog._other_rows[0].visible and not ui.add_dialog._pies[0].visible, "其他 view shows scheme rows, pies hidden")
	ui.add_dialog.select_other(1)
	check(ui.add_dialog.get_selected_other() == "1ti7li2nai", "selecting row 2 picks 1体7力2耐")
	check(ui.handle_key(key_event(KEY_3)) and ui.add_dialog.active_tab == AddPointDialog.TAB_CUS, "key 3 switches to 自定义 tab")
	await _wait(0.2)
	check(ui.add_dialog._custom_panel.visible and not ui.add_dialog._other_rows[0].visible, "自定义 view shows steppers, rows hidden")
	check(ui.add_dialog.get_ratio_sum() == 10, "custom ratio starts at sum 10 (copied from model)")
	check(ui.add_dialog.custom_dec(2) and ui.add_dialog.get_ratio_sum() == 9, "− on 力量 drops sum to 9")
	check(ui.add_dialog._btn_confirm.disabled, "确认方案 disabled while sum != 10")
	check(not ui.add_dialog.confirm(), "confirm refused while sum != 10")
	check(ui.add_dialog.is_open(), "dialog stays open after refused confirm")
	check(not ui.add_dialog.custom_dec(0), "− on a zero stat is refused")
	check(ui.add_dialog.custom_inc(4) and ui.add_dialog.get_ratio_sum() == 10, "+ on 敏捷 brings sum back to 10")
	check(ui.add_dialog.get_custom_values() == [0, 0, 9, 0, 1], "custom ratio = 9力1敏 after edits")
	ui.add_dialog.toggle_preview()
	await _wait(0.15)
	check(ui.add_dialog.preview_open and ui.add_dialog._btn_cancel.get_text().contains("收起预览"), "预览方案 toggles preview box")
	ui.add_dialog.toggle_preview()
	await _wait(0.15)
	check(not ui.add_dialog.preview_open and ui.add_dialog._btn_cancel.get_text().contains("预览方案"), "preview toggles back")
	check(ui.handle_key(key_event(KEY_ENTER)), "Enter is handled by the popup")
	await _wait(0.25)
	check(not ui.add_dialog.is_open(), "Enter confirms and closes the popup")
	check(state.active_scheme_id == "custom", "custom scheme becomes the active scheme")
	check(state.custom_ratio == [0, 0, 9, 0, 1], "custom ratio saved to the model")
	check(ui.is_toast_visible() and ui.get_toast_text().contains("已应用加点方案"), "toast confirms the applied scheme")
	# cancel path + other tab confirm
	ui.open_add_point()
	await _wait(0.3)
	ui.add_dialog.switch_tab(AddPointDialog.TAB_REC)
	ui.add_dialog.select_pie(2)
	ui.add_dialog.cancel()
	await _wait(0.2)
	check(not ui.add_dialog.is_open() and state.active_scheme_id == "custom", "取消方案 closes without changing the scheme")
	ui.open_add_point(AddPointDialog.TAB_OTH)
	await _wait(0.3)
	ui.add_dialog.select_other(0)
	ui.add_dialog.confirm()
	await _wait(0.2)
	check(state.active_scheme_id == "8li2min", "confirming on 其他 tab applies 8力2敏")
	# slot buttons
	ui._scheme_btns[1].click_for_test()
	await process_frame
	check(state.active_slot == 1 and state.active_scheme_id == "10li", "slot button 1 switches to scheme 10力")
	check(ui._scheme_btns[1].kind == GlossButton.Kind.CYAN and ui._scheme_btns[0].kind == GlossButton.Kind.BLUE, "slot 1 highlighted, slot 0 idle")
	check(ui.get_toast_text().contains("10力"), "toast names the switched scheme")
	ui._scheme_btns[0].click_for_test()
	await process_frame
	check(state.active_slot == 0 and state.active_scheme_id == "9li1min", "slot button 0 switches back to 9力1敏")

	# ------------------------------------------------ level up + allocation linkage
	var hp_before: int = state.combat_value("气血")
	var atk_before: int = state.combat_value("攻击")
	check(ui.level_up(), "升级 action runs")
	await _wait(0.3)
	check(state.level == 96 and ui._level_label.text == "96 级", "level 95 -> 96")
	check(state.potential == 5, "level-up grants 5 潜力")
	check(state.base == [137, 106, 679, 106, 204], "level-up adds +1 to all five stats")
	check(state.combat_value("气血") == hp_before + 10, "气血 +10 from +1 体质")
	check(ui._alloc_plus[0].visible and not ui._alloc_plus[0].disabled, "alloc + buttons appear with available 潜力")
	check(not ui._alloc_minus[0].visible, "alloc − hidden while nothing is allocated")
	check(ui.get_toast_text().contains("升级"), "level-up toast shown")
	check(ui._fx.particle_count() > 0, "level-up spawns spark particles")
	check(ui._exp_bar.text == "0/%d" % int(round(11897021 * 1.05)), "exp consumed and next-level requirement grows 5%")
	# allocate
	ui._alloc_plus[2].click_for_test()  # 力量 +1
	await process_frame
	check(state.potential == 4 and state.base[2] == 680, "clicking + on 力量 spends 1 潜力")
	check(ui._row_r_values[2].text == "680" and ui._row_r_values[5].text == "4", "力量 / 潜力 labels update live")
	check(state.combat_value("攻击") == atk_before + 1, "攻击 follows 力量 (+0.7 -> +1 after level-up's +1)")
	check(ui._alloc_minus[2].visible and not ui._alloc_minus[2].disabled, "alloc − appears once points were allocated")
	ui._alloc_minus[2].click_for_test()
	await process_frame
	check(state.potential == 5 and state.base[2] == 679 and state.allocated[2] == 0, "clicking − refunds the point")
	# allocate 5 points: 体质+2, 力量+2, 敏捷+1
	state.add_point(0)
	state.add_point(0)
	state.add_point(2)
	state.add_point(2)
	state.add_point(4)
	await process_frame
	check(state.potential == 0, "5 points allocated, 潜力 back to 0")
	check(state.hp_pair() == "2571/2571", "气血 = 2571 after 体质 139 (2 points)")
	check(state.combat_value("速度") == int(round(199.0 + 205 * 0.7 + (139 + 681 + 106) * 0.1)), "速度 recomputed from 五维")
	check(state.add_point(1) == false, "add_point refused when 潜力 = 0")
	check(ui._alloc_plus[0].disabled and ui._alloc_plus[1].disabled, "+ buttons disabled at 潜力 = 0")
	check(not ui._alloc_minus[0].disabled, "− buttons stay enabled for allocated stats")
	check(state.allocated_total() == 5, "allocated total = 5")
	# detail card
	ui._up_arrow.click_for_test()
	await process_frame
	check(ui.is_detail_card_open() and ui._detail_proxy.visible, "↑ button opens the attribute detail card")
	ui._up_arrow.click_for_test()
	await process_frame
	check(not ui.is_detail_card_open(), "↑ toggles the detail card closed")
	# reset flow
	check(ui.request_reset(), "重置属性 opens the confirm dialog")
	await _wait(0.25)
	check(ui.reset_dialog.is_open(), "reset confirm is open")
	ui.reset_dialog.cancel_for_test()
	await process_frame
	check(not ui.reset_dialog.is_open() and state.allocated_total() == 5, "cancel keeps the allocation")
	ui.request_reset()
	await _wait(0.25)
	ui.reset_dialog.confirm_for_test()
	await _wait(0.25)
	check(state.allocated_total() == 0 and state.potential == 5, "confirm refunds all 5 points to 潜力")
	check(state.base == [137, 106, 679, 106, 204], "五维 restored to post-level-up values")
	check(ui.get_toast_text().contains("返还潜力 5 点"), "reset toast reports the refund")
	check(ui._row_l_values[0].text == "2551/2551", "气血 label refreshed after reset")
	# reset with nothing allocated
	state.potential = 0
	state.changed.emit()
	ui.request_reset()
	await _wait(0.2)
	ui.reset_dialog.confirm_for_test()
	await _wait(0.15)
	check(ui.get_toast_text().contains("没有已分配"), "reset with 0 allocated shows the empty notice")

	# ------------------------------------------------ secondary entries
	ui._rank_btn.click_for_test()
	await _wait(0.2)
	check(ui.info_dialog.is_open() and ui.info_dialog.get_title() == "官 职", "官职 button opens the info dialog")
	check(ui.handle_key(key_event(KEY_ESCAPE)) and not ui.info_dialog.is_open(), "Esc closes the info dialog")
	ui._tag_btn.click_for_test()
	await _wait(0.15)
	check(ui.info_dialog.is_open() and ui.info_dialog.get_title() == "外观商城", "外观商城 plaque opens its dialog")
	ui.info_dialog.press_close()
	await _wait(0.1)
	check(not ui.info_dialog.is_open(), "info dialog close button works")
	ui._fashion.click_for_test()
	await _wait(0.1)
	check(ui.info_dialog.get_title() == "时 装", "时装 badge opens its dialog")
	ui.info_dialog.close()
	ui._gift_btn.click_for_test()
	await _wait(0.1)
	check(ui.info_dialog.get_title() == "升级好礼", "gift button opens its dialog")
	ui.info_dialog.close()
	ui._bang_btn.click_for_test()
	await _wait(0.1)
	check(ui.info_dialog.get_title() == "操作说明", "! button opens the help dialog")
	ui.info_dialog.close()
	await _wait(0.1)
	# use vigor
	var vg: int = state.vigor
	check(ui.use_vigor(), "使用 button consumes vigor")
	await _wait(0.1)
	check(state.vigor == vg - 10 and ui._vigor_bar.text == "%d/%d" % [vg - 10, state.vigor_max], "活力 -10 and bar text updates")
	check(ui.get_toast_text().contains("炼成灵茶"), "use-vigor toast shown")
	# refresh cycle title
	var t0: String = state.title
	ui._refresh_btn.click_for_test()
	await process_frame
	check(state.title != t0 and ui._title_value.text == state.title, "refresh button cycles the title / 称谓")

	# ------------------------------------------------ close / reopen
	ui.close_panel()
	await _wait(0.5)
	check(not ui.is_panel_open() and not ui._stage.visible, "close button closes the panel")
	check(ui._reopen_root.visible, "reopen state is shown after closing")
	check(ui.handle_key(key_event(KEY_ENTER)), "Enter is handled in the closed state")
	await _wait(0.4)
	check(ui.is_panel_open() and ui._stage.visible and ui.is_stage_settled(), "Enter reopens the panel with intro animation")
	check(not ui._reopen_root.visible, "reopen overlay hidden after reopening")
	# Esc closes top dialog first, then the panel
	ui.open_add_point()
	await _wait(0.25)
	ui.handle_key(key_event(KEY_ESCAPE))
	await _wait(0.1)
	check(not ui.add_dialog.is_open() and ui.is_panel_open(), "Esc closes the popup first, panel stays open")
	ui.handle_key(key_event(KEY_P))
	await _wait(0.25)
	check(ui.add_dialog.is_open(), "P opens 加点方案 from the main view")
	ui.handle_key(key_event(KEY_ESCAPE))
	await _wait(0.1)
	ui.handle_key(key_event(KEY_ESCAPE))
	await _wait(0.5)
	check(not ui.is_panel_open(), "second Esc closes the panel")
	ui._reopen_btn.click_for_test()
	await _wait(0.4)
	check(ui.is_panel_open(), "reopen button reopens the panel")
	ui._close_btn.click_for_test()
	await _wait(0.5)
	check(not ui.is_panel_open(), "close button (top-right) closes the panel again")
	ui.open_panel(true)
	await _wait(0.2)
	check(ui.is_panel_open(), "open_panel(instant) restores the panel")

	# final F1 re-check after all interactions
	var rep3 := ui.get_align_report()
	check(float(rep3["max_dev_pct"]) <= 3.0, "geometry still within 3%% after interactions (max %.3f%%)" % float(rep3["max_dev_pct"]))

	print("checks=%d failures=%d" % [checks, failures])
	if failures == 0:
		print("CHARACTER_UI_SMOKE_OK checks=%d" % checks)
	else:
		printerr("CHARACTER_UI_SMOKE_FAILED checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
