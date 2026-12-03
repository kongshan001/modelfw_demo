extends SceneTree

# 无头验收（E0）：
#   水体数据层 / 水面三层开关 / 倒影四步开关与逐步对比 / 320×180 半分辨率 RT /
#   点击与 API 涟漪 / 参数钳制 / 雨 / 昼夜 / 相机映射 / 重置 / 0 粒子节点。
# 用法：godot --headless --path godot-water-reflection-lab -s tools/smoke_water_reflection.gd
# 末行：WATER_REFLECTION_SMOKE_OK checks=N failures=0

var _checks := 0
var _fails: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails.append(msg)


func _near(a: float, b: float, eps := 0.001) -> bool:
	return absf(a - b) <= eps


func _initialize() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await create_timer(0.10).timeout

	var field = scene.get_field()
	var distortion = scene.get_distortion()
	var refl = scene.get_reflection()
	var mat: ShaderMaterial = scene.get_water_material()
	var hud = scene.get_hud()
	var rain = scene.get_rain()
	var cam: Camera2D = scene.get_camera()

	# ── 结构与视口 ────────────────────────────────────────────────────
	_check(scene.get_world_viewport().size == Vector2i(640, 360), "world viewport != 640x360")
	_check(scene.get_world_viewport().get_texture() != null, "world viewport texture missing")
	_check(refl != null, "reflection rig missing")
	_check(refl.get_rt_size() == Vector2i(320, 180), "reflection RT != 320x180")
	_check(refl.get_texture() != null, "reflection RT texture missing")
	_check(refl.get_camera() != null, "reflection camera missing")
	_check(refl.get_mirror_viewport().transparent_bg, "reflection RT should be transparent_bg")
	_check(refl.mirror_count() >= 10, "mirror sprites < 10: %d" % refl.mirror_count())
	_check(scene.get_water() != null, "water sprite missing")
	_check(scene.get_water().z_index == -50, "water z_index != -50")
	_check(scene.prop_sprites.size() == 10, "prop count != 10: %d" % scene.prop_sprites.size())
	for id in ["windmill", "willow", "oak_left", "cottage", "rock_left", "reeds_mid"]:
		_check(scene.prop_sprites.has(id), "prop missing: " + id)
	_check(scene.get_character() != null, "character missing")
	_check(scene.get_character().texture != null and scene.get_character().texture.get_size().x > 0,
			"character texture is empty")
	_check(scene.get_character().texture.get_size() == Vector2(22, 34), "character frame size != 22x34")
	_check(scene.get_fish_count() == 3, "fish count != 3")
	_check(scene.get_leaf_count() == 8, "leaf count != 8")
	_check(scene.find_children("*", "GPUParticles2D", true, false).is_empty(), "GPUParticles2D found")
	_check(scene.find_children("*", "CPUParticles2D", true, false).is_empty(), "CPUParticles2D found")
	_check(hud != null, "HUD missing")

	# ── 水体数据层 ────────────────────────────────────────────────────
	_check(field.get_field_texture() != null, "field texture missing")
	_check(field.get_field_texture().get_width() == 320, "field width != 320")
	_check(field.get_field_texture().get_height() == 180, "field height != 180")
	var pct: float = field.water_fraction() * 100.0
	_check(pct > 15.0 and pct < 30.0, "water fraction out of range: %.1f" % pct)
	_check(field.is_water(Vector2(430, 515)), "pond center not water")
	_check(not field.is_water(Vector2(16, 16)), "top-left should be land")
	_check(field.depth_at(Vector2(430, 515)) > 0.80, "pond center depth < 0.8")
	_check(field.depth_at(Vector2(430, 352)) < 0.45, "shore depth should be shallow")
	var shore: float = field.shoreline_y_smooth(430.0)
	_check(shore > 300.0 and shore < 390.0, "shoreline y out of range: %.1f" % shore)
	_check(field.land_dist_at(Vector2(430, 300)) > 8.0, "inland point should be > 8 cells from water")
	_check(field.speed_at(Vector2(1200, 505)) > 15.0, "outlet flow should be fast")
	_check(field.speed_at(Vector2(430, 515)) < 5.0, "pond flow should be slow")

	# ── 扰动场 / 涟漪 ─────────────────────────────────────────────────
	_check(distortion.get_texture() != null, "distortion texture missing")
	_check(distortion.get_texture().get_width() == 160, "distortion width != 160")
	distortion.reset()
	_check(distortion.active_count() == 0, "reset should clear ripples")
	_check(distortion.peak() < 0.01, "reset field not flat")
	var wp := Vector2(430.0, 500.0)
	distortion.spawn(wp, 1.0, 1.8, 36.0)
	_check(distortion.active_count() == 1, "spawn did not add a ring")
	distortion.step(0.15)
	_check(distortion.peak() > 0.05, "ring did not write the field")
	for i in 40:
		distortion.spawn(wp, 0.2, 1.0, 12.0)
	_check(distortion.active_count() <= DistortionField.MAX_RIPPLES,
			"ripple pool exceeded: %d" % distortion.active_count())
	distortion.reset()
	_check(distortion.active_count() == 0 and distortion.peak() < 0.01, "second reset failed")

	# 场景 API：屏幕中心 → 水面涟漪。
	var before_rings: int = distortion.active_count()
	scene.spawn_ripple_screen(Vector2(640, 360), 0.8)
	_check(distortion.active_count() == before_rings + 1, "screen ripple not spawned at camera center")
	await process_frame
	_check(distortion.active_count() >= 1, "scene step removed the fresh ripple too early")

	# ── 水面三层 ──────────────────────────────────────────────────────
	var names := ["base", "waves", "foam"]
	var uni := ["u_layer_base", "u_layer_waves", "u_layer_foam"]
	for i in 3:
		_check(bool(scene.get_state()["layers"][i]), "layer %s should default on" % names[i])
		_check(bool(mat.get_shader_parameter(uni[i])), "shader %s should default true" % uni[i])
		scene.set_layer(i, false)
		_check(not bool(scene.get_state()["layers"][i]), "layer %s did not turn off" % names[i])
		_check(not bool(mat.get_shader_parameter(uni[i])), "uniform %s did not turn off" % uni[i])
		scene.set_layer(i, true)
		_check(bool(mat.get_shader_parameter(uni[i])), "uniform %s did not turn back on" % uni[i])

	# ── 倒影四步 ──────────────────────────────────────────────────────
	var step_names := ["flip", "wobble", "mask", "tint"]
	var step_uni := ["u_refl_flip", "u_refl_wobble", "u_refl_mask", "u_refl_tint"]
	for i in 4:
		_check(bool(scene.get_state()["steps"][i]), "step %s should default on" % step_names[i])
		scene.set_step(i, false)
		_check(not bool(scene.get_state()["steps"][i]), "step %s did not turn off" % step_names[i])
		_check(not bool(mat.get_shader_parameter(step_uni[i])), "uniform %s did not turn off" % step_uni[i])
		scene.set_step(i, true)
		_check(bool(mat.get_shader_parameter(step_uni[i])), "uniform %s did not turn back on" % step_uni[i])

	scene.set_step(0, false)
	_check(not refl.enabled, "reflection rig should disable with step 1 off")
	_check(refl.get_mirror_viewport().render_target_update_mode == SubViewport.UPDATE_DISABLED,
			"RT should be UPDATE_DISABLED when step 1 off")
	scene.set_step(0, true)
	_check(refl.enabled, "reflection rig should re-enable")
	await process_frame
	_check(refl.get_mirror_viewport().render_target_update_mode == SubViewport.UPDATE_ALWAYS,
			"RT should be UPDATE_ALWAYS when step 1 on")

	for n in [1, 2, 3, 4]:
		scene.set_step_preview(n)
		var st: Array = scene.get_state()["steps"]
		for i in 4:
			_check(bool(st[i]) == (i < n), "preview %d step %d mismatch" % [n, i])
			_check(bool(mat.get_shader_parameter(step_uni[i])) == (i < n),
					"preview %d uniform %s mismatch" % [n, step_uni[i]])
	scene.set_step_preview(0)
	for i in 4:
		_check(bool(scene.get_state()["steps"][i]), "preview 0 should restore step %d" % i)

	# ── 参数 ──────────────────────────────────────────────────────────
	scene.set_param("wave_speed", 1.6)
	_check(_near(float(scene.get_state()["params"]["wave_speed"]), 1.6), "wave_speed not set")
	_check(_near(float(mat.get_shader_parameter("u_wave_speed")), 1.6), "wave_speed uniform not set")
	scene.set_param("wave_speed", 9.0)
	_check(_near(float(scene.get_state()["params"]["wave_speed"]), 2.0), "wave_speed not clamped")
	scene.set_param("distort", 1.5)
	_check(_near(float(mat.get_shader_parameter("u_distort_strength")), 1.5), "distort uniform not set")
	scene.set_param("refl_opacity", 0.5)
	_check(_near(float(mat.get_shader_parameter("u_refl_opacity")), 0.5), "refl_opacity uniform not set")
	scene.set_param("ripple_scale", 1.5)
	_check(_near(float(mat.get_shader_parameter("u_ripple_scale")), 1.5), "ripple_scale uniform not set")
	scene.set_param("ripple_scale", 0.1)
	_check(_near(float(scene.get_state()["params"]["ripple_scale"]), 0.5), "ripple_scale not clamped")

	# ── 调试视图 ──────────────────────────────────────────────────────
	for mode in [1, 2, 3]:
		scene.set_debug_mode(mode)
		_check(int(mat.get_shader_parameter("u_debug")) == mode, "debug %d uniform mismatch" % mode)
		_check(not hud.is_rt_visible(), "RT panel should be hidden in debug %d" % mode)
	scene.set_debug_mode(4)
	_check(int(mat.get_shader_parameter("u_debug")) == 0, "debug 4 should keep the final shader view")
	_check(hud.is_rt_visible(), "debug 4 should show the RT panel")
	scene.set_debug_mode(0)
	_check(not hud.is_rt_visible(), "debug 0 should hide the RT panel")

	# ── 雨 / 昼夜 ─────────────────────────────────────────────────────
	scene.set_rain(true)
	_check(bool(scene.get_state()["rain_on"]), "rain_on state not set")
	_check(_near(rain.intensity, 0.55), "rain intensity != 0.55")
	_check(rain.get_active_count() == 210, "rain density != 210")
	_check(rain.get_vertex_count() == 840, "rain vertices != 840")
	_check(rain.get_draw_call_hint() == 1, "rain should be 1 draw call")
	scene.set_rain(false)
	_check(_near(rain.intensity, 0.0), "rain intensity not zeroed")
	_check(not rain.visible, "rain should hide when off")
	scene.set_night(true)
	_check(bool(scene.get_state()["night_on"]), "night_on state not set")
	_check(scene.night_mod.color != Color.WHITE, "night CanvasModulate not tinted")
	_check(_near(float(mat.get_shader_parameter("u_night")), 1.0), "u_night not 1")
	var any_glow := false
	for g in scene.glow_sprites:
		if g.visible:
			any_glow = true
	_check(any_glow, "night glows should be visible")
	scene.set_night(false)
	_check(scene.night_mod.color == Color.WHITE, "day CanvasModulate not white")
	_check(_near(float(mat.get_shader_parameter("u_night")), 0.0), "u_night not 0")

	# ── 相机映射 ──────────────────────────────────────────────────────
	cam.position = Vector2(430, 392)
	cam.zoom = Vector2.ONE
	var center: Vector2 = scene.screen_to_world(Vector2(640, 360))
	_check(center.distance_to(cam.position) < 0.01, "screen center != camera position")
	var left: Vector2 = scene.screen_to_world(Vector2(0, 360))
	_check(left.x < center.x - 300.0, "left screen maps wrong")
	scene._zoom_at(Vector2(640, 360), 2.0)
	_check(_near(cam.zoom.x, 2.0), "zoom not 2")
	var center2: Vector2 = scene.screen_to_world(Vector2(640, 360))
	_check(center2.distance_to(cam.position) < 0.01, "zoom anchor drift")
	scene._zoom_at(Vector2(640, 360), 1.0)

	# ── 角色倒影轴 / 影子 ─────────────────────────────────────────────
	_check(scene.char_mirror_axis > 300.0 and scene.char_mirror_axis < 420.0,
			"character mirror axis out of range: %.1f" % scene.char_mirror_axis)
	_check(scene.get_character().z_index == int(scene.char_mirror_axis) + 2,
			"character z_index not foot-sorted")
	var fish_sprite: Sprite2D = scene.fish[0]["sprite"]
	_check(fish_sprite.texture != null and fish_sprite.texture.get_size().x > 0, "fish texture empty")
	var leaf_sprite: Sprite2D = scene.leaves[0]["sprite"]
	_check(leaf_sprite.texture != null and leaf_sprite.texture.get_size().x > 0, "leaf texture empty")

	# ── 重置 ──────────────────────────────────────────────────────────
	scene.set_layer(1, false)
	scene.set_step(2, false)
	scene.set_param("wave_speed", 1.9)
	scene.set_debug_mode(2)
	scene.set_rain(true)
	scene.set_night(true)
	cam.position = Vector2(700, 500)
	scene.spawn_ripple_world(Vector2(430, 500), 1.0)
	scene.reset_lab()
	await process_frame
	await process_frame
	var d: Dictionary = scene.get_defaults()
	var st2: Dictionary = scene.get_state()
	_check(st2["layers"] == d["layers"], "reset layers mismatch")
	_check(st2["steps"] == d["steps"], "reset steps mismatch")
	_check(int(st2["step_preview"]) == 0, "reset step preview != 0")
	_check(_near(float(st2["params"]["wave_speed"]), 1.0), "reset wave_speed != 1")
	_check(_near(float(st2["params"]["distort"]), 1.0), "reset distort != 1")
	_check(_near(float(st2["params"]["refl_opacity"]), 0.72), "reset refl_opacity != 0.72")
	_check(_near(float(st2["params"]["ripple_scale"]), 1.0), "reset ripple_scale != 1")
	_check(int(st2["debug"]) == 0, "reset debug != 0")
	_check(not bool(st2["rain_on"]), "reset rain_on")
	_check(not bool(st2["night_on"]), "reset night_on")
	_check(scene.night_mod.color == Color.WHITE, "reset night tint")
	_check(_near(cam.position.x, d["camera"][0]) and _near(cam.position.y, d["camera"][1]),
			"reset camera position")
	_check(_near(cam.zoom.x, 1.0), "reset camera zoom")
	_check(distortion.active_count() == 0, "reset ripples not cleared")
	_check(_near(rain.intensity, 0.0), "reset rain intensity")
	for i in 3:
		_check(bool(mat.get_shader_parameter(uni[i])), "reset layer uniform %d" % i)
	for i in 4:
		_check(bool(mat.get_shader_parameter(step_uni[i])), "reset step uniform %d" % i)

	# ── shader uniform 清单 ──────────────────────────────────────────
	var uniforms: Array = mat.shader.get_shader_uniform_list()
	var uni_names := []
	for u in uniforms:
		uni_names.append(String(u["name"]))
	for key in ["u_field", "u_distort", "u_reflection", "u_layer_base", "u_layer_waves",
			"u_layer_foam", "u_refl_flip", "u_refl_wobble", "u_refl_mask", "u_refl_tint",
			"u_wave_speed", "u_distort_strength", "u_refl_opacity", "u_ripple_scale",
			"u_wave_density", "u_debug", "u_night", "u_time"]:
		_check(uni_names.has(key), "shader uniform missing: " + key)

	if _fails.is_empty():
		print("WATER_REFLECTION_SMOKE_OK checks=%d failures=0" % _checks)
		quit(0)
	else:
		for f in _fails:
			printerr("SMOKE_FAIL: " + f)
		print("WATER_REFLECTION_SMOKE_FAIL checks=%d failures=%d" % [_checks, _fails.size()])
		quit(1)
