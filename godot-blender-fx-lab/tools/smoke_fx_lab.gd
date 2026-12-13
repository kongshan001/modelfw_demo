extends SceneTree

# Headless functional smoke: scene wiring, GLB animations, source toggle,
# slash/ring lifecycles, parameter clamping/propagation, camera presets,
# UI slider count, trail sampling.

var checks := 0
var failures := 0
var scene


func _initialize() -> void:
	_run()


func _run() -> void:
	print("== FX Lab smoke ==")
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await create_timer(0.7).timeout
	scene.set_auto(false)

	var st: Dictionary = scene.snapshot_state()
	_check(int(st["koi"]["blender_fish"]) == 12, "12 Blender koi instances")
	_check(int(st["koi"]["proc_fish"]) == 12, "12 procedural koi instances")
	_check(int(st["koi"]["proc_multimeshes"]) == 3, "3 procedural MultiMeshes")
	_check(int(st["fish_ripples"]) == 8, "8 water ripple slots")
	_check(scene.camera.current, "camera is current")
	_check(int(st["ui_sliders"]) == 7, "7 parameter sliders")

	var playing := 0
	for d in scene.koi._blender_fish:
		var node: Node3D = d["node"]
		var ap := node.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap != null and ap.is_playing():
			playing += 1
	_check(playing == 12, "all 12 Blender koi AnimationPlayers playing (got %d)" % playing)
	var ribbon_ap: Node = scene.find_child("BlenderRibbon", true, false)
	var rb_ap: AnimationPlayer = null
	if ribbon_ap != null:
		rb_ap = ribbon_ap.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_check(rb_ap != null and rb_ap.is_playing(), "Blender ribbon animation playing")

	# source toggle
	scene.set_source(1)
	await process_frame
	st = scene.snapshot_state()
	_check(int(st["koi_mode"]) == 1, "koi source = procedural")
	_check(int(st["ribbon_mode"]) == 1, "ribbon source = procedural")
	_check(int(st["spawner"]["source"]) == 1, "arc/ring source = procedural")
	_check(scene.koi.blender_root.visible == false, "Blender koi hidden in procedural mode")
	_check(scene.koi.proc_root.visible == true, "procedural koi visible")
	scene.set_source(0)
	await process_frame
	st = scene.snapshot_state()
	_check(int(st["koi_mode"]) == 0, "koi source back to Blender")

	# slash lifecycle + trail
	var before: int = int(st["spawner"]["slash_count"])
	scene.trigger_slash()
	await create_timer(0.18).timeout
	st = scene.snapshot_state()
	_check(int(st["spawner"]["slash_count"]) == before + 1, "slash count increments")
	_check(bool(st["spawner"]["slash_active"]), "slash arc active")
	_check(int(st["trail_samples"]) > 2, "sword trail sampled during swing (%d)" % int(st["trail_samples"]))
	await create_timer(0.55).timeout
	st = scene.snapshot_state()
	_check(not bool(st["spawner"]["slash_active"]), "slash arc expires")

	# ring lifecycle
	scene.trigger_ring()
	await create_timer(0.2).timeout
	st = scene.snapshot_state()
	_check(bool(st["spawner"]["ring_active"]), "magic ring active")
	await create_timer(2.2).timeout
	st = scene.snapshot_state()
	_check(not bool(st["spawner"]["ring_active"]), "magic ring expires")

	# parameter clamping and shader propagation
	scene.set_param("dissolve", 5.0)
	_check(absf(scene.get_param("dissolve") - 1.0) < 0.001, "dissolve clamps to 1")
	scene.set_param("dissolve", -3.0)
	_check(absf(scene.get_param("dissolve") - 0.0) < 0.001, "dissolve clamps to 0")
	scene.set_param("trail", 0.55)
	_check(absf(scene.trail.trail_seconds - 0.55) < 0.001, "trail length reaches trail mesh")
	scene.set_param("uv", 2.5)
	var arc_mat: ShaderMaterial = scene.spawner._arc_mats[0]
	_check(absf(float(arc_mat.get_shader_parameter("u_uv_speed")) - 2.5) < 0.001,
		"UV speed propagates to arc shader")
	scene.set_param("opacity", 0.33)
	_check(absf(float(arc_mat.get_shader_parameter("u_opacity")) - 0.33) < 0.01,
		"opacity propagates to arc shader")
	scene.set_param("particles", 0.0)
	_check(scene.arena.bubble_particles.emitting == false, "particle slider 0 stops bubbles")
	scene.set_param("particles", 70.0)
	_check(scene.arena.bubble_particles.emitting == true, "particle slider restores bubbles")
	scene.set_param("hue", 0.9)
	_check(absf(scene.get_param("hue") - 0.9) < 0.001, "hue stored")

	# camera presets + wrap
	for i in 4:
		scene.set_camera_preset(i)
		st = scene.snapshot_state()
		_check(int(st["camera_preset"]) == i, "camera preset %d" % i)
	scene.set_camera_preset(9)
	st = scene.snapshot_state()
	_check(int(st["camera_preset"]) == 1, "camera preset wraps")

	# reset and UI sync
	scene.reset_params()
	_check(absf(scene.get_param("dissolve")) < 0.001, "reset clears dissolve")
	var slider: HSlider = scene.ui.sliders["opacity"]
	_check(absf(slider.value - scene.get_param("opacity")) < 0.001,
		"UI slider sync after reset")

	print("FX_LAB_SMOKE_OK checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)
