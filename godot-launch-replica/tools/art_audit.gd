extends SceneTree
## 只读美术量化探针（P0 验收）：真实 GPU 720p 捕获场景（去 HUD，保留暖冷/暗角 grade），
## 记录角色屏高、旅店屏占、draw calls / prims，输出 docs/art-review/after/art_audit.json。
## 用法：godot --path . --resolution 1280x720 -s tools/art_audit.gd

const OUT := "res://docs/art-review/after"

var vp: SubViewport
var scene


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	call_deferred("_run")


func _run() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.size_2d_override = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(vp)
	scene = load("res://scenes/main.tscn").instantiate()
	vp.add_child(scene)
	await _wait(30)

	scene.start_run(20261201)
	await _wait(40)
	_hide_hud()
	var data := {}
	var player = scene.player
	var model: Node3D = player.model
	var paabb := _visual_aabb(model)
	var cam: Camera3D = scene.camera
	var center := paabb.get_center()
	var bottom := cam.unproject_position(Vector3(center.x, paabb.position.y, center.z))
	var top := cam.unproject_position(Vector3(center.x, paabb.position.y + paabb.size.y, center.z))
	data["player_world_h"] = paabb.size.y
	data["player_px_h"] = absf(top.y - bottom.y)
	data["player_px_top"] = top.y
	data["player_px_bottom"] = bottom.y
	data["cam_size"] = cam.size
	var inn: Node = null
	for c in scene.world.get_children():
		if String(c.name) == "Inn":
			inn = c
			break
	if inn != null:
		var iaabb := _visual_aabb(inn)
		var rect := _screen_rect(iaabb, cam)
		data["inn_world_w"] = iaabb.size.x
		data["inn_world_h"] = iaabb.size.y
		data["inn_px_w"] = rect.size.x
		data["inn_px_h"] = rect.size.y
	data["guest_count"] = scene.guests.size()
	if inn != null:
		data["char_vs_inn_h"] = roundf((inn as Node3D).get_aabb().size.y / paabb.size.y * 100.0) / 100.0

	data["door_px"] = [cam.unproject_position(Vector3(-2.3, 1.2, -1.55)).x, cam.unproject_position(Vector3(-2.3, 1.2, -1.55)).y]
	data["window_px"] = [cam.unproject_position(Vector3(-1.18, 1.9, -1.55)).x, cam.unproject_position(Vector3(-1.18, 1.9, -1.55)).y]
	await _shot("scene_patio")

	scene.sim.day = 2
	scene.debug_set_day_time(0.93)
	scene.debug_teleport(Vector3(0.6, 0.34, 5.4))
	await _wait(30)
	await _shot("scene_night")
	data["dc_night"] = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	data["prims_night"] = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

	# 烹饪 UI 图（面板亮度/对比度证据）
	scene.sim.day = 1
	scene.debug_set_day_time(0.42)
	scene.debug_teleport(Vector3(2.9, 0.34, -1.6))
	await _wait(10)
	scene.ui.hud.visible = true
	scene.ui.tips_panel.visible = false
	scene.open_cooking()
	await _wait(15)
	await _shot("ui_cooking")
	scene.close_cooking()

	# HUD（含提示条）图，面积/字号证据
	scene.ui.hud.visible = true
	scene.ui.tips_panel.visible = true
	scene.ui.update_hud(scene.sim)
	await _wait(4)
	await _shot("ui_hud")

	data["dc_day"] = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	data["prims_day"] = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	data["nodes"] = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var f := FileAccess.open(ProjectSettings.globalize_path("%s/art_audit.json" % OUT), FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "  ", false))
	f.close()
	scene.queue_free()
	vp.queue_free()
	await process_frame
	InnMesh.cleanup()
	InnAssets.cleanup()
	print("ART_AUDIT ", JSON.stringify(data, "", false))
	print("LANTERN_BAY_ART_AUDIT_OK")
	quit(0)


func _hide_hud() -> void:
	scene.ui.hud.visible = false
	scene.ui.title_panel.visible = false
	scene.ui.day_end_panel.visible = false
	scene.ui.result_panel.visible = false
	scene.ui.cooking_panel.visible = false
	scene.ui.hide_prompt()


func _visual_aabb(root: Node) -> AABB:
	var out := AABB()
	var first := true
	var list: Array = []
	if root is MeshInstance3D:
		list.append(root)
	list.append_array(root.find_children("*", "MeshInstance3D", true, false))
	for m in list:
		var mi := m as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var box := mi.global_transform * mi.mesh.get_aabb()
		if first:
			out = box
			first = false
		else:
			out = out.merge(box)
	return out


func _screen_rect(aabb: AABB, cam: Camera3D) -> Rect2:
	var minp := Vector2(INF, INF)
	var maxp := Vector2(-INF, -INF)
	for i in 8:
		var p := aabb.position + Vector3(
			aabb.size.x * float(i & 1),
			aabb.size.y * float((i >> 1) & 1),
			aabb.size.z * float((i >> 2) & 1)
		)
		var sp := cam.unproject_position(p)
		minp.x = minf(minp.x, sp.x)
		minp.y = minf(minp.y, sp.y)
		maxp.x = maxf(maxp.x, sp.x)
		maxp.y = maxf(maxp.y, sp.y)
	return Rect2(minp, maxp - minp)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := vp.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path("%s/%s.png" % [OUT, name]))
	print("AUDIT_SHOT ", name, " ", image.get_width(), "x", image.get_height())


func _wait(n: int) -> void:
	for i in n:
		await process_frame
