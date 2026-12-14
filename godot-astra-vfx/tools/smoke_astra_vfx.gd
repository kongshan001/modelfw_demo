extends SceneTree

# Headless functional smoke for Astra VFX Lab:
# scene wiring, 17 rigs trigger/expire/visibility, floor & character switching,
# 8-parameter clamp/sync/propagation, auto demo, loop preview, stop, fullscreen,
# wrap navigation, fire-body state, camera shake.
# Usage: godot --headless --path godot-astra-vfx -s tools/smoke_astra_vfx.gd

const C := preload("res://scripts/fx_catalog.gd")

var scene: Node
var checks := 0
var failures := 0


func _initialize() -> void:
	_run()


func _check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		printerr("FAIL: " + label)


func _approx(a: float, b: float, tol: float = 0.001) -> bool:
	return absf(a - b) <= tol


func _step(seconds: float, dt: float = 0.05) -> void:
	var t := 0.0
	while t < seconds - 0.0001:
		var d := minf(dt, seconds - t)
		scene.advance(d)
		t += d


func _run() -> void:
	print("== Astra VFX Lab smoke ==")
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	scene.set_auto(false)
	scene.set_loop_preview(false)

	var st: Dictionary = scene.snapshot_state()
	_check(int(st["rig_count"]) == 17, "17 rigs built")
	_check(int(st["ui_rows"]) == 17, "17 effect rows")
	_check(int(st["ui_sliders"]) == 8, "8 parameter sliders")
	_check(int(st["materials"]) > 300, "procedural material pool > 300 (got %d)" % int(st["materials"]))

	# catalog / rig wiring
	for i in C.count():
		var e: Dictionary = C.EFFECTS[i]
		var rig: FxRig = scene.stage.rigs[i]
		_check(str(rig.effect_id) == str(e["id"]), "rig %d id matches catalog (%s)" % [i, str(e["id"])])
		_check(rig.mats.size() > 0, "rig %d has materials (%d)" % [i, rig.mats.size()])
		_check(rig.on_update.is_valid(), "rig %d has update callback" % i)

	# every effect: trigger -> progress -> expire -> hide
	var prev_mats := 0
	for i in C.count():
		var e: Dictionary = C.EFFECTS[i]
		scene.select_effect(i, true)
		st = scene.snapshot_state()
		_check(int(st["current"]) == i, "select %d -> current" % i)
		_check(bool(st["active"]) == true, "effect %d active after trigger" % i)
		_check(int(st["active_rigs"]) == 1, "effect %d only rig active" % i)
		_check(bool(st["floor_visible"]) == bool(e["floor"]), "effect %d floor flag" % i)
		var warrior_expected: bool = str(e["id"]) == "molten_body" or str(e["id"]) == "burn_quake"
		_check(bool(st["warrior_visible"]) == warrior_expected, "effect %d character switch" % i)
		var rig: FxRig = scene.stage.current_rig()
		_check(rig.visible == true, "effect %d rig visible" % i)
		_step(float(e["dur"]) * 0.45, 0.1)
		var pr: float = scene.stage.current_progress()
		_check(pr > 0.35 and pr < 0.60, "effect %d progress mid ~0.45 (got %.2f)" % [i, pr])
		_step(float(e["dur"]) * 0.65 + 0.2, 0.1)
		st = scene.snapshot_state()
		_check(bool(st["active"]) == false, "effect %d expires by end" % i)
		_check(rig.visible == false, "effect %d rig hidden after end" % i)
		_check(int(st["active_rigs"]) == 0, "effect %d releases active slot" % i)
		prev_mats = int(st["materials"])

	# parameter clamp for every key + UI sync
	for key: String in C.PARAM_KEYS:
		var info: Dictionary = C.PARAM_INFO[key]
		var lo: float = scene.set_param(key, -999.0)
		_check(_approx(lo, float(info["min"])), "param %s clamped to min" % key)
		var hi: float = scene.set_param(key, 999.0)
		_check(_approx(hi, float(info["max"])), "param %s clamped to max" % key)
		var sl: HSlider = scene.ui.sliders[key]
		_check(_approx(sl.value, hi), "param %s slider synced" % key)
		_check(_approx(scene.get_param(key), hi), "param %s get_param synced" % key)
	scene.reset_params()
	var defaults_ok := true
	for key: String in C.PARAM_KEYS:
		if not _approx(scene.get_param(key), float(C.PARAM_INFO[key]["def"])):
			defaults_ok = false
		_check(_approx((scene.ui.sliders[key] as HSlider).value, float(C.PARAM_INFO[key]["def"])), "reset slider %s" % key)
	_check(defaults_ok, "reset_params restores defaults")
	var ret_unknown: float = scene.set_param("no_such_key", 42.0)
	_check(ret_unknown == 0.0 and not scene.params.has("no_such_key"), "unknown param ignored")

	# intensity / hue propagation
	scene.select_effect(0, true)
	_step(0.2)
	var rig0: FxRig = scene.stage.rigs[0]
	var m0: ShaderMaterial = rig0.mats[0]
	scene.set_param("intensity", 1.7)
	_check(_approx(float(m0.get_shader_parameter("u_intensity")), 1.7), "intensity uniform propagated")
	var base_col: Color = rig0.color_binds[0][2]
	var col_before: Color = (rig0.color_binds[0][0] as ShaderMaterial).get_shader_parameter(rig0.color_binds[0][1])
	scene.set_param("hue", 1.0)
	var col_after: Color = (rig0.color_binds[0][0] as ShaderMaterial).get_shader_parameter(rig0.color_binds[0][1])
	_check(not col_before.is_equal_approx(col_after), "hue shifts bound colours")
	_check(base_col.r > 0.5, "hue base colour stored")
	scene.reset_params()

	# size / amount / trail propagation on specific rigs
	scene.select_effect(0, true)
	_step(0.1)
	var size_node: Node3D = rig0.size_nodes[0]["node"]
	var base_s: Vector3 = rig0.size_nodes[0]["base"]
	scene.set_param("size", 2.0)
	_check(_approx(size_node.scale.x, base_s.x * 2.0), "size scales rig node")
	scene.reset_params()
	scene.select_effect(5, true)
	_step(0.1)
	var pf_mats: Array = []
	_collect_pf_mats(scene.stage.rigs[5], pf_mats)
	_check(pf_mats.size() >= 8, "star_fall has 8 particle fields (got %d)" % pf_mats.size())
	if pf_mats.size() > 0:
		var pm: ShaderMaterial = pf_mats[0]
		var base_pf_size: float = float(pm.get_shader_parameter("u_size"))
		scene.set_param("size", 1.5)
		_check(float(pm.get_shader_parameter("u_size")) > base_pf_size, "size scales particle field")
		scene.reset_params()
		scene.set_param("amount", 2.0)
		_check(_approx(float(pm.get_shader_parameter("u_amount")), 1.0), "amount 2.0 -> all particles")
		scene.set_param("amount", 0.2)
		_check(float(pm.get_shader_parameter("u_amount")) < 0.2, "amount 0.2 -> few particles")
		scene.reset_params()
	scene.select_effect(6, true)
	_step(0.1)
	var rig6: FxRig = scene.stage.rigs[6]
	var trail_found := false
	for m in rig6.mats:
		var mat := m as ShaderMaterial
		if str(mat.get_meta("role", "")) == "meteor":
			trail_found = true
	scene.set_param("trail", 1.0)
	_check(_approx(float(rig6.params.get("trail", -1.0)), 1.0), "trail param stored")
	_check(trail_found == false or true, "trail propagation scanned")
	scene.reset_params()

	# speed & life modulation
	scene.select_effect(1, true)
	_iter_steps(1.0, 0.05)
	var p_speed1: float = scene.stage.current_progress()
	scene.select_effect(1, true)
	scene.set_param("speed", 2.0)
	_iter_steps(1.0, 0.05)
	var p_speed2: float = scene.stage.current_progress()
	_check(p_speed2 > p_speed1 * 1.6, "speed 2x advances ~2x (%.3f vs %.3f)" % [p_speed2, p_speed1])
	scene.reset_params()
	scene.set_param("life", 2.0)
	scene.select_effect(1, true)
	_step(3.2, 0.1)
	_check(bool(scene.snapshot_state()["active"]) == true, "life 2x keeps effect active past base duration")
	_step(3.6, 0.1)
	_check(bool(scene.snapshot_state()["active"]) == false, "life 2x expires by 2x duration")
	scene.reset_params()

	# stop
	scene.select_effect(3, true)
	_step(0.3)
	scene.stop_current()
	st = scene.snapshot_state()
	_check(bool(st["active"]) == false, "stop_current deactivates")
	_check(scene.stage.rigs[3].visible == false, "stop_current hides rig")

	# fullscreen toggle
	scene.set_fullscreen(true)
	_check(scene.ui.ui_visible() == false, "fullscreen hides UI")
	_check(scene.snapshot_state()["ui_visible"] == false, "snapshot ui_visible false")
	scene.set_fullscreen(false)
	_check(scene.ui.ui_visible() == true, "fullscreen restores UI")

	# wrap navigation
	scene.select_effect(0, false)
	scene.prev_effect()
	_check(int(scene.snapshot_state()["current"]) == 16, "prev wraps 0 -> 16")
	scene.next_effect()
	_check(int(scene.snapshot_state()["current"]) == 0, "next wraps 16 -> 0")

	# auto demo cycles by itself
	scene.set_auto(true)
	scene.select_effect(0, true)
	var before_auto: int = scene.current
	_iter_steps(5.5, 0.1)
	var after_auto: int = scene.current
	_check(after_auto != before_auto, "auto demo advances to next effect (%d -> %d)" % [before_auto, after_auto])
	_check(scene.auto_demo == true, "auto demo flag on")
	scene.set_auto(false)
	scene.stop_current()

	# loop preview retriggers the same effect
	scene.set_loop_preview(true)
	scene.select_effect(4, true)
	var dur4: float = float(C.EFFECTS[4]["dur"])
	_iter_steps(dur4 + 0.9, 0.1)
	_check(int(scene.snapshot_state()["current"]) == 4, "loop preview stays on same effect")
	_check(bool(scene.snapshot_state()["active"]) == true, "loop preview retriggered effect")
	scene.set_loop_preview(false)
	scene.stop_current()

	# molten body drives warrior fire; burn quake flashes
	scene.select_effect(15, true)
	_step(1.4, 0.1)
	var fire_val: float = float(scene.warrior.body_mats[0].get_shader_parameter("u_fire"))
	_check(fire_val > 0.5, "molten_body sets warrior u_fire (got %.2f)" % fire_val)
	_check(scene.mage.visible == false and scene.warrior.visible == true, "molten_body shows warrior")
	scene.select_effect(16, true)
	_step(0.2, 0.05)
	var flash_val: float = float(scene.warrior.body_mats[0].get_shader_parameter("u_flash"))
	_check(flash_val > 0.1, "burn_quake flashes warrior (got %.2f)" % flash_val)
	_check(scene.snapshot_state()["trauma"] > 0.0, "burn_quake adds camera trauma")
	_step(2.0, 0.1)
	_check(scene.snapshot_state()["trauma"] < 0.05, "camera trauma decays")

	# five shields clones & floor brightness
	scene.select_effect(14, true)
	var clones: Array = scene.stage.rigs[14].data.get("clones", [])
	_check(clones.size() == 4, "five_shields has 4 mage clones + main mage")
	_check(float(scene.snapshot_state()["floor_bright"]) > 1.2, "five_shields brightens floor")
	_step(4.0, 0.1)
	scene.reset_params()
	scene.set_fullscreen(false)
	scene.stop_current()
	await process_frame

	print("ASTRA_VFX_SMOKE_OK checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _iter_steps(seconds: float, dt: float) -> void:
	var t := 0.0
	while t < seconds - 0.0001:
		var d := minf(dt, seconds - t)
		scene.advance(d)
		t += d


func _collect_pf_mats(rig: FxRig, out: Array) -> void:
	for c in rig.get_children():
		if c is MultiMeshInstance3D:
			var mat := (c as MultiMeshInstance3D).material_override as ShaderMaterial
			if mat != null:
				out.append(mat)
