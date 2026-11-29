extends SceneTree

# T-20261126-006 QA 补充探针（QA 新增测试工具，不属于游戏逻辑/资产）。
# 覆盖：技术约束、相机夹取、HUD 按钮/滑杆/键盘接口、调试视图、雨/积水、重置。
# 用法：godot --headless --path godot-water-shader -s tools/qa_t006_probe.gd

var _checks := 0
var _fails: Array[String] = []
var scene


func _initialize() -> void:
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await create_timer(0.8).timeout

	_check(scene.count_water_surfaces() == 1, "water surface count != 1")
	_check(scene.find_children("*", "MeshInstance2D", true, false).is_empty(),
			"MeshInstance2D found")
	_check(scene.find_children("*", "Polygon2D", true, false).is_empty(),
			"Polygon2D found")
	_check(scene.find_children("*", "Camera2D", true, false).size() == 1,
			"expected exactly 1 Camera2D")
	_check(scene.find_children("*", "SubViewport", true, false).size() == 1,
			"expected exactly 1 SubViewport in game scene")
	# 说明：OptionButton 内部有一个 PopupMenu（继承 Window/Viewport），
	# 它不是渲染用 Viewport；渲染 Viewport 只应有 WorldViewport 一个。
	var render_vps: Array = scene.find_children("*", "SubViewport", true, false)
	_check(render_vps.size() == 1, "expected exactly 1 render SubViewport")

	var wl: ColorRect = scene.get_water_layer()
	_check(wl != null and wl.material is ShaderMaterial, "WaterLayer shader material missing")
	var mat: ShaderMaterial = scene.get_water_material()
	_check(mat.shader != null and mat.shader.resource_path.ends_with("water_surface.gdshader"),
			"water shader path unexpected: %s" % str(mat.shader.resource_path if mat.shader else "null"))
	var shader_users := 0
	for n in scene.find_children("*", "CanvasItem", true, false):
		if n.material is ShaderMaterial and n.material.shader == mat.shader:
			shader_users += 1
	_check(shader_users == 1, "water shader used by %d nodes" % shader_users)
	var shader_files := 0
	for f in DirAccess.get_files_at("res://shaders"):
		if f.ends_with(".gdshader"):
			shader_files += 1
	_check(shader_files == 1, "expected 1 .gdshader, found %d" % shader_files)

	var shore: Sprite2D = scene.get_shore_sprite()
	var refl: Sprite2D = scene.get_reflections_sprite()
	_check(shore != null and shore.texture != null, "shore layer missing")
	_check(refl != null and refl.texture != null, "reflection layer missing")
	_check(shore.material == null and refl.material == null,
			"shore/reflection must not use a ShaderMaterial")
	_check(shore.z_index > wl.z_index and refl.z_index > wl.z_index,
			"shore/reflection should be above water")

	var pipeline = scene.get_pipeline()
	_check(pipeline.stats.get("body_count", 0) == 3, "body_count != 3")
	_check(int(pipeline.bridge_cells) > 20, "bridge cells missing")
	var bridge_cell: Vector2i = pipeline.cell_at(pipeline.bridge_rect.get_center())
	_check(pipeline.is_bridge_cell(bridge_cell), "bridge center not cut out")
	_check(pipeline.is_under_bridge_water(bridge_cell), "bridge under-water missing")
	_check(pipeline.get_category(bridge_cell) == WaterPipeline.CAT_RIVER,
			"bridge cell category != river")
	var lowland := 0
	for y in pipeline.rows:
		for x in pipeline.cols:
			if pipeline.get_lowland(Vector2i(x, y)):
				lowland += 1
	_check(lowland > 0, "no lowland/puddle cells")
	_check(pipeline.images.has("puddle_mask") and pipeline.images.has("puddle_depth"),
			"puddle data textures missing")

	# 相机夹取：所有 landmark 都必须落在 1280×720 世界内（无黑边）。
	var cam: Camera2D = scene.get_node("WorldViewport/World/Camera")
	var lm: Dictionary = scene.get_landmarks()
	for key in lm.keys():
		var pos: Vector2 = lm[key]["pos"]
		var zoom: float = lm[key]["zoom"]
		scene.set_camera_view(pos, zoom, true)
		await process_frame
		var half := Vector2(1280.0, 720.0) / (2.0 * zoom)
		var ok := cam.position.x >= half.x - 0.01 and cam.position.x <= 1280.0 - half.x + 0.01 \
				and cam.position.y >= half.y - 0.01 and cam.position.y <= 720.0 - half.y + 0.01
		_check(ok, "camera out of world at %s: pos=%s half=%s" % [key, str(cam.position), str(half)])
	scene.snap_camera()

	# 海/河/湖聚焦按钮 + uniform。
	var hud = scene.get_hud()
	for cat in [WaterController.CAT_SEA, WaterController.CAT_RIVER, WaterController.CAT_LAKE, WaterController.CAT_ALL]:
		var b: Button = hud._focus_buttons.get(cat)
		_check(b != null, "focus button missing cat=%d" % cat)
		if b != null:
			b.pressed.emit()
			await process_frame
			_check(scene.get_focus() == cat, "focus button not wired cat=%d" % cat)
			var uf := float(mat.get_shader_parameter("u_focus"))
			_check(absf(uf - float(cat)) < 0.001, "u_focus wrong for cat=%d (%.2f)" % [cat, uf])

	# 调试视图 0..4：uniform、表现层显隐。
	for v in range(5):
		scene.set_debug_view(v)
		await process_frame
		_check(scene.get_debug_view() == v, "debug view not set %d" % v)
		_check(int(mat.get_shader_parameter("u_debug")) == v, "u_debug wrong %d" % v)
		var visible := v == 0
		_check(scene.get_foreground_sprite().visible == visible, "foreground visibility debug=%d" % v)
		_check(scene.get_reflections_sprite().visible == visible, "reflection visibility debug=%d" % v)
		_check(scene.get_shore_sprite().visible == visible, "shore visibility debug=%d" % v)
		for r in scene.get_reed_sprites():
			_check(r.visible == visible, "reed visibility debug=%d" % v)
	scene.set_debug_view(0)

	# HUD 默认收起 / 展开 / 收起；滑杆；雨/暂停按钮；调试下拉。
	_check(not hud.is_panel_open(), "HUD should default collapsed")
	hud.set_panel_open(true)
	await process_frame
	_check(hud.is_panel_open(), "HUD panel did not open")
	hud.set_panel_open(false)
	await process_frame
	_check(not hud.is_panel_open(), "HUD panel did not close")

	for key in hud._sliders.keys():
		var s: HSlider = hud._sliders[key]
		var target := 0.40 if key != "tide" else 0.73
		if key == "rain":
			target = 0.42
		s.value = target
		await process_frame
		var actual := float(s.value)
		var pv := float(scene.get_params()[key])
		_check(absf(pv - actual) < 0.011, "slider %s not wired (%.2f vs %.2f)" % [key, pv, actual])
	scene.set_param("tide", 0.5)
	scene.set_param("flow", 1.0)
	scene.set_param("wave", 1.0)
	scene.set_param("foam", 1.0)
	scene.set_param("caustic", 1.0)
	scene.set_rain(0.0)

	hud._debug_option.select(2)
	hud._debug_option.item_selected.emit(2)
	await process_frame
	_check(scene.get_debug_view() == 2, "debug option not wired")
	scene.set_debug_view(0)

	hud._rain_button.pressed.emit()
	await process_frame
	_check(scene.get_rain() > 0.5, "rain button did not turn rain on")
	_check(float(mat.get_shader_parameter("u_rain")) > 0.5, "u_rain not updated")
	hud._rain_button.pressed.emit()
	await process_frame
	_check(scene.get_rain() < 0.01, "rain button did not turn rain off")

	hud._pause_button.pressed.emit()
	await process_frame
	_check(bool(scene.get_params()["paused"]), "pause button did not pause")
	hud._pause_button.pressed.emit()
	await process_frame
	_check(not bool(scene.get_params()["paused"]), "pause button did not resume")

	# 重置：参数/雨量/焦点/调试/相机回到默认。
	scene.set_param("tide", 0.9)
	scene.set_rain(0.6)
	scene.set_focus(WaterController.CAT_SEA)
	scene.set_debug_view(3)
	scene.reset()
	await process_frame
	var rp: Dictionary = scene.get_params()
	_check(absf(float(rp["tide"]) - 0.5) < 0.001, "reset tide failed")
	_check(float(rp["rain"]) < 0.001, "reset rain failed")
	_check(int(rp["focus"]) == 0, "reset focus failed")
	_check(int(rp["debug"]) == 0, "reset debug failed")
	_check(not bool(rp["paused"]), "reset paused failed")
	_check(cam.zoom.is_equal_approx(Vector2.ONE), "reset camera zoom failed")

	if _fails.is_empty():
		print("QA_T006_PROBE_OK checks=%d" % _checks)
		quit(0)
	else:
		for f in _fails:
			printerr("QA T006 PROBE FAIL: ", f)
		quit(1)


func _check(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_fails.append(msg)
