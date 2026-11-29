extends SceneTree
## T-20261128-004 QA probe: VFX pool lifecycle after the real title -> battle path.
## Run: godot --path godot-cultivation-autobattler -s tools/qa_probe_vfx.gd
## Expected if healthy: title_vfx_active>0, after_title_enter>0, played VFX t advances
## and expires after ttl. Observed 2026-11-28: after_title_enter=0 and t stays 0.

const BattleScene = preload("res://scenes/battle.tscn")
var battle


func _initialize() -> void:
	_run.call_deferred()


func _clear_warn_pool() -> void:
	for item in battle.vfx_pool["warn_circle"]:
		item["active"] = false
		(item["node"] as Sprite2D).visible = false


func _run() -> void:
	battle = BattleScene.instantiate()
	root.add_child(battle)
	await process_frame
	await process_frame
	print("VFX_PROBE title_vfx_active=", battle.vfx_active.size())
	battle.set_capture_mode(true)
	battle._on_title_enter()
	print("VFX_PROBE after_title_enter_vfx_active=", battle.vfx_active.size())
	battle._play_vfx("hit_spark", Vector2(540, 1200), 0.5, 0.65)
	var hit := {}
	for item in battle.vfx_pool["hit_spark"]:
		if bool(item["active"]):
			hit = item
			break
	print("VFX_PROBE hit_after_play active=", hit.get("active", false),
		" t=", hit.get("t", -1.0), " visible=", (hit["node"] as Sprite2D).visible if not hit.is_empty() else false,
		" vfx_active_size=", battle.vfx_active.size())
	battle.debug_advance(1.0, 1.0 / 30.0)
	print("VFX_PROBE hit_after_1s active=", hit.get("active", false),
		" t=", hit.get("t", -1.0), " visible=", (hit["node"] as Sprite2D).visible if not hit.is_empty() else false)
	_clear_warn_pool()
	battle._play_vfx("warn_circle", Vector2(540, 1200), 1.5, 0.45, true, 0.5, 6, Color(1.0, 0.78, 0.38))
	var warn := {}
	for item in battle.vfx_pool["warn_circle"]:
		if bool(item["active"]):
			warn = item
			break
	print("VFX_PROBE warn_after_play active=", warn.get("active", false),
		" t=", warn.get("t", -1.0), " ttl=", warn.get("ttl", -1.0),
		" visible=", (warn["node"] as Sprite2D).visible if not warn.is_empty() else false)
	battle.debug_advance(2.0, 1.0 / 30.0)
	print("VFX_PROBE warn_after_2s active=", warn.get("active", false),
		" t=", warn.get("t", -1.0), " ttl=", warn.get("ttl", -1.0),
		" visible=", (warn["node"] as Sprite2D).visible if not warn.is_empty() else false)
	var visible_warn := 0
	for item in battle.vfx_pool["warn_circle"]:
		if bool(item["active"]) and (item["node"] as Sprite2D).visible:
			visible_warn += 1
	print("VFX_PROBE visible_warn_after_2s=", visible_warn)
	quit(0)
