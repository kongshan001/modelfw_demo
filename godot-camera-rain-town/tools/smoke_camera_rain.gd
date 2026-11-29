extends SceneTree

# 无头验收：
#   相机限定雨生成边界 / 相机平移+缩放雨跟随 / 6s 湿透 / 40s 干燥 /
#   空间湿度（旧区域变干、新区域开始湿）/ 积水 mask 干湿收缩 /
#   相机限定 ↔ 全局雨 / 雨开关与水花 / 面板开关 / 重置 / 中文 UI。
# 用法：godot --headless --path godot-camera-rain-town -s tools/smoke_camera_rain.gd

const TOWN_RECT := Rect2(0.0, 0.0, 1600.0, 960.0)

var _fails: Array[String] = []
var _checks := 0
var _scene


func _initialize() -> void:
	_scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(_scene)
	await process_frame
	await process_frame
	await create_timer(0.10).timeout

	var rain: RainField = _scene.get_rain_field()
	var wet: WetField = _scene.get_wet_field()
	var puddle: PuddleField = _scene.get_puddle_field()
	var splash: RainSplash = _scene.get_splash_field()
	var cam: RainCamera = _scene.get_camera()
	var frame: CameraFrameOverlay = _scene.get_frame_overlay()

	# ── 启动状态 ─────────────────────────────────────────────────────
	_check(rain != null and wet != null and puddle != null and splash != null,
			"core fields missing")
	_check(_scene.rain_on, "rain should start on")
	_check(absf(_scene.wet_seconds - 6.0) < 0.001, "default wet_seconds != 6")
	_check(absf(_scene.dry_seconds - 40.0) < 0.001, "default dry_seconds != 40")
	_check(not _scene.debug_mode, "should start in normal mode")
	_check(absf(cam.zoom.x - 0.8) < 0.05, "default camera zoom != 0.8: %.3f" % cam.zoom.x)
	_check(wet.wet.size() == 100 * 60, "wet grid should be 100x60")
	_check(puddle.low_variance() > 0.001, "lowland mask is uniform")
	_check(puddle.full_wet_coverage(TOWN_RECT) > 0.02,
			"puddle mask too small at full wet: %.4f" % puddle.full_wet_coverage(TOWN_RECT))

	# ── 相机限定雨：边界完整 ─────────────────────────────────────────
	_scene.set_camera_state(Vector2(812, 515), 0.9, true)
	_scene.set_wet_level(0.0)
	_scene.set_rain_on(true)
	_scene.sync_rain_zone()
	_scene.simulate_effects(0.30)
	var zone: Rect2 = _scene.get_rain_zone_rect()
	_check(zone.size.x > 0.0 and zone.size.y > 0.0, "rain zone is empty")
	_check(zone.is_equal_approx(cam.visible_rect_now()), "normal rain zone != camera view")
	_check(rain.get_active_count() > 200,
			"rain too sparse inside camera: %d" % rain.get_active_count())
	_check(rain.debug_all_inside(zone), "rain drop escaped the camera rect")
	_check(rain.debug_count_outside(zone) == 0,
			"%d drops outside camera rect" % rain.debug_count_outside(zone))
	var p_inside := Vector2(812, 515)
	_check(zone.has_point(p_inside), "camera center not in rain zone")

	# ── 相机平移：雨跟随；旧区渐干、新区开始湿 ───────────────────────
	_scene.set_wet_level(0.0)
	_scene.set_rain_on(true)
	_scene.simulate_weather(6.0)
	_check(_scene.get_wet_ratio() > 0.995,
			"6s soak failed: %.4f" % _scene.get_wet_ratio())
	var old_wet: float = wet.get_at_world(p_inside)
	_check(old_wet > 0.995, "camera center did not soak")
	_scene.set_camera_state(Vector2(355, 650), 0.9, true)
	_scene.sync_rain_zone()
	var zone2: Rect2 = _scene.get_rain_zone_rect()
	_check(not zone2.is_equal_approx(zone), "rain zone did not follow camera")
	_scene.simulate_effects(0.05)
	_check(rain.debug_all_inside(zone2), "rain did not recycle into the new camera rect")
	_check(rain.debug_count_outside(zone2) == 0, "drops outside new camera rect")
	var new_pt := Vector2(355, 650)
	_check(not zone2.has_point(p_inside), "old camera point should be outside new zone")
	_scene.simulate_weather(1.0)
	var old_now: float = wet.get_at_world(p_inside)
	var new_now: float = wet.get_at_world(new_pt)
	_check(old_now > 0.90 and old_now < 1.0, "old area should slowly dry, got %.3f" % old_now)
	_check(new_now > 0.08 and new_now < 0.30,
			"new area should just start wetting, got %.3f" % new_now)

	# ── 缩放：雨区尺寸/雨量随之变化 ─────────────────────────────────
	_scene.set_camera_state(Vector2(812, 515), 1.6, true)
	_scene.sync_rain_zone()
	_scene.simulate_effects(0.20)
	var zone_zoom: Rect2 = _scene.get_rain_zone_rect()
	_check(zone_zoom.size.x < zone2.size.x, "zoom-in should shrink rain zone")
	_check(rain.debug_all_inside(zone_zoom), "rain escaped after zoom")
	var count_zoom := rain.get_active_count()
	_scene.set_camera_state(Vector2(812, 515), 0.8, true)
	_scene.sync_rain_zone()
	_scene.simulate_effects(0.20)
	_check(rain.get_active_count() > count_zoom, "zooming out should add rain drops")
	_check(rain.debug_all_inside(_scene.get_rain_zone_rect()), "rain escaped after zoom out")

	# ── 6s / 40s 曲线与可调参数 ─────────────────────────────────────
	_scene.set_camera_state(Vector2(812, 515), 0.9, true)
	_scene.set_wet_level(0.0)
	_scene.set_rain_on(true)
	_scene.set_param("wet", 6.0)
	_scene.set_param("dry", 40.0)
	_scene.simulate_weather(6.0)
	_check(_scene.get_wet_ratio() > 0.995,
			"6s wetness expected ~1, got %.4f" % _scene.get_wet_ratio())
	_check(_scene.get_global_wet_ratio() > 0.01 and _scene.get_global_wet_ratio() < 0.9,
			"wetness should be spatial, not global: %.3f" % _scene.get_global_wet_ratio())
	_scene.set_rain_on(false)
	_scene.simulate_weather(20.0)
	var mid: float = _scene.get_wet_ratio()
	_check(mid > 0.45 and mid < 0.55, "20s into drying expected ~0.5, got %.3f" % mid)
	_scene.simulate_weather(20.0)
	_check(_scene.get_wet_ratio() <= 0.001,
			"40s drying should be dry, got %.4f" % _scene.get_wet_ratio())

	_scene.set_rain_on(true)
	_scene.set_param("wet", 3.0)
	_scene.set_wet_level(0.0)
	_scene.simulate_weather(3.0)
	_check(_scene.get_wet_ratio() > 0.99, "custom 3s soak failed")
	_scene.set_rain_on(false)
	_scene.set_param("dry", 10.0)
	_scene.set_wet_level(1.0)
	_scene.simulate_weather(10.0)
	_check(_scene.get_wet_ratio() <= 0.001, "custom 10s dry failed")
	_scene.set_param("wet", 6.0)
	_scene.set_param("dry", 40.0)

	# ── 积水 mask / 干湿收缩 ─────────────────────────────────────────
	_scene.set_wet_level(1.0)
	var pud_full := puddle.coverage_in_rect(wet, TOWN_RECT)
	_check(pud_full > 0.02, "puddle coverage at full wet too low: %.4f" % pud_full)
	_check(puddle.coverage_at_world(Vector2(812, 620), 1.0) >= 0.0,
			"puddle mask query failed")
	_scene.set_wet_level(0.45)
	var pud_mid := puddle.coverage_in_rect(wet, TOWN_RECT)
	_check(pud_mid < pud_full and pud_mid > 0.001,
			"puddles should shrink while drying: full=%.4f mid=%.4f" % [pud_full, pud_mid])
	_scene.set_wet_level(0.0)
	var pud_dry := puddle.coverage_in_rect(wet, TOWN_RECT)
	_check(pud_dry <= 0.0001, "puddles should vanish when dry: %.5f" % pud_dry)
	_check(_scene.get_puddle_ratio() <= 0.0001, "HUD puddle ratio should be zero when dry")

	# ── 雨开关 / 水花 ────────────────────────────────────────────────
	_scene.set_rain_on(true)
	_scene.set_wet_level(1.0)
	_scene.simulate_effects(1.2)
	var splash_active := splash.get_effect_count()
	_check(splash_active > 5, "no splash/ripple effects while raining: %d" % splash_active)
	_check(splash.debug_all_inside(_scene.get_rain_zone_rect()),
			"splash spawned outside rain rect")
	_scene.set_rain_on(false)
	_scene.simulate_effects(0.05)
	_check(rain.get_active_count() == 0, "rain mesh should clear when rain is off")
	_scene.simulate_effects(1.0)
	_check(splash.get_effect_count() == 0, "splash effects did not expire after rain off")
	_scene.simulate_weather(0.0)
	_check(not _scene.rain_veil.visible, "rain veil should hide when rain is off")

	# ── DEBUG 全景：框内雨 / 框外干 ──────────────────────────────────
	_scene.reset_demo()
	_scene.set_camera_state(Vector2(812, 515), 0.9, true)
	_scene.set_debug(true, true)
	var frame_rect: Rect2 = _scene.get_debug_frame_rect()
	_check(cam.debug, "camera did not enter debug overview")
	_check(cam.zoom.x < 0.5, "debug overview did not zoom out: %.3f" % cam.zoom.x)
	_check(frame_rect.size.x > 300.0 and frame_rect.size.y > 150.0,
			"virtual camera frame too small")
	_check(frame.active, "yellow camera frame should be visible in debug")
	_scene.set_wet_level(0.0)
	_scene.set_rain_on(true)
	_scene.simulate_weather(6.0)
	_scene.simulate_effects(0.30)
	_check(_scene.get_rain_zone_rect().is_equal_approx(frame_rect),
			"debug rain zone != virtual camera frame")
	_check(rain.debug_all_inside(frame_rect), "debug rain escaped the yellow frame")
	_check(rain.debug_count_outside(frame_rect) == 0, "debug rain outside yellow frame")
	_check(wet.get_at_world(frame_rect.get_center()) > 0.995,
			"inside frame should be wet")
	_check(wet.get_at_world(Vector2(100, 100)) <= 0.001,
			"outside frame should stay dry")
	_check(puddle.coverage_in_rect(wet, frame_rect) > 0.01,
			"debug frame should contain puddles")

	# ── 全局雨对比：框外也下雨/湿润 ──────────────────────────────────
	_scene.set_rain_global(true)
	_scene.sync_rain_zone()
	_check(_scene.get_rain_zone_rect().is_equal_approx(TOWN_RECT),
			"global rain zone should be the whole town")
	_scene.set_wet_level(0.0)
	_scene.simulate_weather(6.0)
	_check(_scene.get_global_wet_ratio() > 0.99,
			"global rain should wet the whole town: %.3f" % _scene.get_global_wet_ratio())
	_check(wet.get_at_world(Vector2(100, 100)) > 0.99,
			"global rain should wet outside the camera frame")
	_scene.simulate_effects(0.30)
	_check(rain.debug_count_outside(frame_rect) > 0,
			"global rain should render drops outside the camera frame")
	_scene.set_rain_global(false)
	_scene.set_debug(false, true)
	_scene.sync_rain_zone()

	# ── 开关 / 重置 ─────────────────────────────────────────────────
	_scene.set_toggle("veil", false)
	_scene.set_rain_on(true)
	_scene.simulate_weather(0.0)
	_check(not _scene.rain_veil.visible, "veil toggle failed")
	_scene.set_toggle("veil", true)
	_scene.simulate_weather(0.0)
	_check(_scene.rain_veil.visible, "veil did not come back")
	_scene.set_toggle("effects", false)
	_check(splash.get_effect_count() == 0, "effects toggle did not clear splash")
	_scene.set_toggle("effects", true)
	_scene.set_toggle("heatmap", true)
	_check(_scene.heat_overlay.visible, "heatmap toggle failed")
	_scene.set_toggle("heatmap", false)
	_scene.set_debug(true, true)
	_scene.set_toggle("frame", false)
	_scene.simulate_weather(0.0)
	_check(not frame.active, "camera frame toggle failed")
	_scene.set_toggle("frame", true)
	_scene.simulate_weather(0.0)
	_check(frame.active, "camera frame did not come back")
	_scene.set_toggle("fast", true)
	_check(_scene.fast_forward, "fast-forward toggle failed")
	_scene.set_toggle("fast", false)
	_scene.set_debug(false, true)

	# 重置：状态/相机/湿度/涟漪恢复默认
	_scene.set_rain_on(false)
	_scene.set_rain_global(true)
	_scene.set_wet_level(1.0)
	_scene.set_param("wet", 12.0)
	_scene.set_debug(true, true)
	_scene.reset_demo()
	_check(_scene.rain_on, "reset should turn rain on")
	_check(not _scene.debug_mode, "reset should leave debug mode")
	_check(not _scene.rain_global, "reset should return to camera-limited rain")
	_check(absf(_scene.wet_seconds - 6.0) < 0.001 and absf(_scene.dry_seconds - 40.0) < 0.001,
			"reset should restore 6s/40s")
	_check(_scene.get_wet_ratio() < 0.001, "reset should clear wetness")
	_check(_scene.get_splash_field().get_effect_count() == 0, "reset should clear splashes")
	_check(absf(cam.position.x - 812.0) < 1.0 and absf(cam.position.y - 515.0) < 1.0,
			"reset should recenter camera")
	_check(_scene.rain_veil.visible, "veil should be visible after reset (raining)")
	_check(not frame.active, "frame should be hidden after reset")

	# ── 中文 UI ─────────────────────────────────────────────────────
	var texts: Array[String] = []
	for node in _scene.get_node("HUD").find_children("*", "Label", true, false):
		texts.append(str(node.text))
	for node in _scene.get_node("HUD").find_children("*", "Button", true, false):
		texts.append(str(node.text))
	var joined := "\n".join(texts)
	for word in ["镜中雨", "淋湿", "晾干", "相机限定", "全景调试", "积水覆盖"]:
		_check(joined.contains(word), "Chinese UI missing: %s" % word)
	_check(_scene.display.texture != null, "world display texture missing")

	# ── 汇总 ────────────────────────────────────────────────────────
	if _fails.is_empty():
		print("CHECKS %d" % _checks)
		print("CAMERA_RAIN_SMOKE_OK")
		quit(0)
	else:
		for f in _fails:
			printerr("FAIL ", f)
		print("CHECKS %d FAILED %d" % [_checks, _fails.size()])
		quit(1)


func _check(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_fails.append(msg)
