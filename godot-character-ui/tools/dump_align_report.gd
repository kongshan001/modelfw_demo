extends SceneTree

# Dumps the live F1 alignment reports to docs/align_report.json (no reference
# image needed; compares control geometry with the measured target table).
#   godot --headless --path . -s tools/dump_align_report.gd

func _initialize() -> void:
	call_deferred("_run")

func _rows(rep: Dictionary) -> Array:
	var out: Array = []
	for r in rep["rows"]:
		var t: Rect2 = r["target"]
		var a: Rect2 = r["actual"]
		out.append({
			"name": r["name"], "counted": r["counted"], "added": r["added"], "anchor": r["anchor"],
			"dev_pct": snapped(float(r["dev_pct"]), 0.001),
			"target": [snapped(t.position.x, 0.1), snapped(t.position.y, 0.1), snapped(t.size.x, 0.1), snapped(t.size.y, 0.1)],
			"actual": [snapped(a.position.x, 0.1), snapped(a.position.y, 0.1), snapped(a.size.x, 0.1), snapped(a.size.y, 0.1)],
		})
	return out

func _run() -> void:
	var main_scene: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame
	await process_frame
	var ui: CharUI = main_scene.get("ui")
	var state: CharState = main_scene.get("state")
	await create_timer(0.5).timeout
	ui.set_align_overlay_visible(true)
	await create_timer(0.2).timeout
	var rep_main := ui.get_align_report()
	ui.open_add_point(AddPointDialog.TAB_REC)
	await create_timer(0.7).timeout
	var rep_popup := ui.get_align_report()
	ui.add_dialog.cancel()
	await create_timer(0.3).timeout
	ui.level_up()
	await create_timer(0.4).timeout
	ui.toggle_detail_card()
	await create_timer(0.2).timeout
	var rep_alloc := ui.get_align_report()
	var out := {
		"task": "T-20261214-005",
		"note": "target = measured reference geometry normalised to 1280x720 (UILayout); actual = live control rects (integer-snapped placement). anchor rows compare centres.",
		"main_view": {"count": rep_main["count"], "counted": rep_main["counted"], "max_dev_pct": snapped(float(rep_main["max_dev_pct"]), 0.001), "rows": _rows(rep_main)},
		"popup_open": {"count": rep_popup["count"], "counted": rep_popup["counted"], "max_dev_pct": snapped(float(rep_popup["max_dev_pct"]), 0.001), "rows": _rows(rep_popup)},
		"levelup_alloc_detail": {"count": rep_alloc["count"], "counted": rep_alloc["counted"], "max_dev_pct": snapped(float(rep_alloc["max_dev_pct"]), 0.001), "rows": _rows(rep_alloc)},
	}
	var f := FileAccess.open(ProjectSettings.globalize_path("res://docs/align_report.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "  "))
	f.close()
	print("ALIGN_REPORT_DONE main_max=", out["main_view"]["max_dev_pct"], " popup_max=", out["popup_open"]["max_dev_pct"], " alloc_max=", out["levelup_alloc_detail"]["max_dev_pct"])
	quit()
