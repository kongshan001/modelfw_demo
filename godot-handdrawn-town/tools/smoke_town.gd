extends SceneTree

## 无 GPU smoke：加载主场景，检查小镇/相机/HUD/动态物件，退出码 0/1。
## 用法：godot --headless --path godot-handdrawn-town -s tools/smoke_town.gd

var _ok := true


func _initialize() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var town = scene.get_node_or_null("Town")
	var cam = scene.get_node_or_null("Camera3D") as Camera3D
	var hud = scene.get_node_or_null("HUD")
	_need(town != null, "Town node missing")
	_need(cam != null and cam.current, "Camera3D missing or not current")
	_need(hud != null and hud.root != null, "HUD missing")
	if town:
		_need(town.life != null, "TownLife missing")
		_need(town.life.clock_hands.size() == 8, "clock hands != 8 (%d)" % town.life.clock_hands.size())
		_need(town.life.smoke_sources.size() >= 3, "smoke sources < 3 (%d)" % town.life.smoke_sources.size())
		_need(town.life._birds.size() == 5, "birds != 5")
		_need(town.waterwheel_pivot != null, "waterwheel missing")
	var mesh_count := 0
	var outline_count := 0
	if town:
		for c in town.get_children():
			if c is MeshInstance3D:
				mesh_count += 1
				if String(c.name).begins_with("outline_"):
					outline_count += 1
	print("SMOKE meshes=%d outlines=%d" % [mesh_count, outline_count])
	_need(mesh_count > 30, "too few meshes")
	scene.finish_fade()
	scene.apply_view(0, true)
	scene.freeze_life(3.0)
	scene.set_ui_visible(true)
	for i in 10:
		await process_frame
	print("SMOKE_TOWN_OK" if _ok else "SMOKE_TOWN_FAIL")
	quit(0 if _ok else 1)


func _need(cond: bool, msg: String) -> void:
	if not cond:
		_ok = false
		printerr("SMOKE FAIL: " + msg)
