extends Node3D

# Main controller for the Blender -> Godot FX lab.
# Builds the pond arena, camera, koi school, hero/ribbon/trail, slash & ring
# spawner and the parameter UI; exposes a small API used by the smoke/probe
# and screenshot tools.

const ArenaScript = preload("res://scripts/arena.gd")
const KoiScript = preload("res://scripts/koi_school.gd")
const HeroScript = preload("res://scripts/hero.gd")
const RibbonScript = preload("res://scripts/ribbon_fx.gd")
const TrailScript = preload("res://scripts/sword_trail.gd")
const SpawnerScript = preload("res://scripts/fx_spawner.gd")
const UIScript = preload("res://scripts/fx_ui.gd")

const PRESETS := [
	{"name": "池塘全景", "pos": Vector3(6.9, 4.9, 8.9), "target": Vector3(0, 0.60, 0), "fov": 46.0},
	{"name": "鱼群低机位", "pos": Vector3(8.0, 1.25, 1.8), "target": Vector3(0.6, 0.02, 0.6), "fov": 43.0},
	{"name": "剑士与飘带", "pos": Vector3(3.25, 2.35, 4.25), "target": Vector3(0, 1.02, 0), "fov": 40.0},
	{"name": "法阵俯视", "pos": Vector3(0.9, 6.5, 1.1), "target": Vector3(0, 0.26, 0), "fov": 46.0},
]

var arena: Node3D
var koi: Node3D
var hero: Node3D
var ribbon: Node3D
var trail: MeshInstance3D
var spawner: Node3D
var ui: CanvasLayer
var camera: Camera3D

var params := {
	"hue": 0.0,
	"brightness": 1.0,
	"trail": 0.30,
	"uv": 1.0,
	"particles": 70.0,
	"opacity": 0.92,
	"dissolve": 0.0,
}
var source_mode := 0
var auto_demo := true

var _time := 0.0
var _auto_slash := 1.1
var _auto_ring := 2.6
var _shake := 0.0
var _zoom_kick := 0.0
var _flash := 0.0
var _cam_preset := 0
var _cam_pos := Vector3.ZERO
var _cam_target := Vector3.ZERO
var _cam_fov := 46.0
var _smooth_pos := Vector3.ZERO
var _smooth_target := Vector3.ZERO
var _smooth_fov := 46.0
var _perf_t := 0.0
var _ui_visible := true
var _flash_rect: ColorRect


func _ready() -> void:
	_build_camera()
	_build_overlay()

	arena = ArenaScript.new()
	arena.name = "Arena"
	add_child(arena)

	koi = KoiScript.new()
	koi.name = "KoiSchool"
	add_child(koi)

	hero = HeroScript.new()
	hero.name = "SwordGuardian"
	hero.position = Vector3(0, 0.36, 0)
	add_child(hero)
	hero.look_at(Vector3(6.9, 0.36, 8.9), Vector3.UP)

	ribbon = RibbonScript.new()
	ribbon.name = "RibbonStreamer"
	hero.ribbon_anchor.add_child(ribbon)

	trail = TrailScript.new()
	trail.name = "SwordTrail"
	add_child(trail)
	trail.set_tip(hero.tip_marker)

	spawner = SpawnerScript.new()
	spawner.name = "FxSpawner"
	add_child(spawner)

	ui = UIScript.new()
	add_child(ui)
	ui.param_changed.connect(_on_param_changed)
	ui.action.connect(_on_ui_action)

	hero.swing_started.connect(_on_swing_started)
	set_camera_preset(0, true)
	apply_all_params()
	set_source(0)
	ui.set_source_text(source_mode)
	ui.set_compare_text(_compare_text())
	print("FX_LAB_READY source=blender koi=%d proc=%d" % [
		koi.get_counts()["blender_fish"], koi.get_counts()["proc_fish"]])


func _process(delta: float) -> void:
	_time += delta
	_update_camera(delta)
	if arena != null and koi != null:
		arena.set_fish_positions(koi.ripple_positions)
	_update_feedback(delta)
	if auto_demo:
		_auto_slash -= delta
		if _auto_slash <= 0.0:
			_auto_slash = 2.8
			trigger_slash()
		_auto_ring -= delta
		if _auto_ring <= 0.0:
			_auto_ring = 5.6
			trigger_ring()
	_perf_t += delta
	if _perf_t > 0.25 and ui != null:
		_perf_t = 0.0
		var dc := RenderingServer.get_rendering_info(
			RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		ui.set_perf_text("FPS %d   DC %d   相机 %s" % [
			Engine.get_frames_per_second(), dc, PRESETS[_cam_preset]["name"]])


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "MainCamera"
	camera.fov = 46.0
	camera.near = 0.08
	camera.far = 90.0
	camera.current = true
	add_child(camera)


func _update_camera(delta: float) -> void:
	var k := 1.0 - exp(-5.0 * delta)
	_smooth_pos = _smooth_pos.lerp(_cam_pos, k)
	_smooth_target = _smooth_target.lerp(_cam_target, k)
	_smooth_fov = lerpf(_smooth_fov, _cam_fov + _zoom_kick, k)
	var drift := Vector3(sin(_time * 0.35) * 0.045,
		sin(_time * 0.27 + 1.3) * 0.028, cos(_time * 0.31) * 0.038)
	var shake := _shake * _shake
	var shake_off := Vector3(sin(_time * 47.0), sin(_time * 61.0 + 1.3),
		sin(_time * 53.0 + 2.1)) * shake * 0.10
	camera.global_position = _smooth_pos + drift + shake_off
	camera.look_at(_smooth_target + shake_off * 0.55, Vector3.UP)
	camera.fov = _smooth_fov
	_shake = maxf(0.0, _shake - delta * 1.6)
	_zoom_kick = move_toward(_zoom_kick, 0.0, delta * 18.0)


func _update_feedback(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta * 3.2)
	if _flash_rect != null:
		_flash_rect.color = Color(0.70, 0.92, 1.0, _flash * 0.28)


func _build_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.name = "ScreenFeedback"
	layer.layer = 5
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var vignette := TextureRect.new()
	vignette.texture = _make_vignette()
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(vignette)

	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(0.70, 0.92, 1.0, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash_rect)


func _make_vignette() -> ImageTexture:
	var w := 256
	var h := 144
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var center := Vector2(w, h) * 0.5
	var maxd := center.length()
	for y in h:
		for x in w:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(center) / maxd
			var a := smoothstep(0.52, 1.02, d) * 0.62
			img.set_pixel(x, y, Color(0.008, 0.014, 0.026, a))
	return ImageTexture.create_from_image(img)


func _on_swing_started() -> void:
	if spawner != null:
		spawner.trigger_slash(camera, hero.global_position)
	_shake = 0.36
	_zoom_kick = 3.0
	_flash = 0.40


func _on_param_changed(key: String, value: float) -> void:
	set_param(key, value)


func _on_ui_action(name: String) -> void:
	match name:
		"source":
			set_source(1 - source_mode)
		"slash":
			trigger_slash()
		"ring":
			trigger_ring()
		"camera":
			set_camera_preset((_cam_preset + 1) % PRESETS.size())
		"auto":
			set_auto(not auto_demo)
		"reset":
			reset_params()
		"hide_ui":
			set_ui_visible(false)


func trigger_slash() -> void:
	if hero != null:
		hero.swing()


func trigger_ring() -> void:
	if spawner != null and hero != null:
		spawner.trigger_ring(hero.global_position)
		_shake = maxf(_shake, 0.16)
		_flash = maxf(_flash, 0.16)


func set_source(mode: int) -> void:
	source_mode = clampi(mode, 0, 1)
	if koi != null:
		koi.set_mode(source_mode)
	if ribbon != null:
		ribbon.set_mode(source_mode)
	if spawner != null:
		spawner.set_source(source_mode)
	if ui != null:
		ui.set_source_text(source_mode)
		ui.set_compare_text(_compare_text())


func _compare_text() -> String:
	if source_mode == 0:
		return "Blender 网格：鱼 746 tris ×12（3 骨游泳 / 12 dc）· 飘带 38 tris / 6 骨 · 法阵 736 tris"
	return "纯程序化：鱼 546 tris ×12（MultiMesh / 3 dc）· 飘带 36 tris · 法阵 560 tris"


func set_param(key: String, value: float) -> void:
	var def := _param_def(key)
	if def.is_empty():
		return
	var v := clampf(value, float(def["min"]), float(def["max"]))
	params[key] = v
	apply_all_params()
	if ui != null:
		ui.set_param_value(key, v)


func get_param(key: String) -> float:
	return float(params.get(key, 0.0))


func _param_def(key: String) -> Dictionary:
	for d in UIScript.PARAMS:
		if d["key"] == key:
			return d
	return {}


func apply_all_params() -> void:
	var tint := Color(0.80, 0.92, 1.0).lerp(Color(1.0, 0.86, 0.70), float(params["hue"]))
	var fx_params := {
		"brightness": float(params["brightness"]),
		"uv": float(params["uv"]),
		"opacity": float(params["opacity"]),
		"dissolve": float(params["dissolve"]),
	}
	if koi != null:
		koi.set_tint(tint)
		koi.set_brightness(float(params["brightness"]))
	if ribbon != null:
		ribbon.set_tint(tint)
		ribbon.set_float_params(fx_params)
	if spawner != null:
		spawner.set_tint(tint)
		spawner.set_float_params(fx_params)
	if trail != null:
		trail.set_tint(tint)
		trail.set_float_params(fx_params)
		trail.set_trail_length(float(params["trail"]))
	if arena != null:
		arena.set_brightness(float(params["brightness"]))
		arena.set_tint(tint)
		arena.set_particle_count(float(params["particles"]))


func reset_params() -> void:
	for def in UIScript.PARAMS:
		set_param(def["key"], float(def["value"]))


func set_auto(value: bool) -> void:
	auto_demo = value


func set_fish_frozen(value: bool) -> void:
	if koi != null:
		koi.set_frozen(value)


func set_ui_visible(value: bool) -> void:
	_ui_visible = value
	if ui != null:
		ui.set_ui_visible(value)


func set_camera_preset(index: int, instant: bool = false) -> void:
	_cam_preset = posmod(index, PRESETS.size())
	var p: Dictionary = PRESETS[_cam_preset]
	_cam_pos = p["pos"]
	_cam_target = p["target"]
	_cam_fov = float(p["fov"])
	if instant:
		_smooth_pos = _cam_pos
		_smooth_target = _cam_target
		_smooth_fov = _cam_fov


func snapshot_state() -> Dictionary:
	return {
		"source": source_mode,
		"auto": auto_demo,
		"params": params.duplicate(),
		"koi": koi.get_counts(),
		"koi_mode": koi.get_mode(),
		"ribbon_mode": ribbon.get_mode(),
		"spawner": spawner.get_status(),
		"hero_swings": hero.get_swing_count(),
		"trail_samples": trail.sample_count,
		"ui_sliders": ui.get_slider_count(),
		"camera_preset": _cam_preset,
		"camera_current": camera.current,
		"fish_ripples": koi.ripple_positions.size(),
	}


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_Q:
				trigger_slash()
			KEY_E:
				trigger_ring()
			KEY_B:
				set_source(1 - source_mode)
			KEY_P:
				set_camera_preset((_cam_preset + 1) % PRESETS.size())
			KEY_A:
				set_auto(not auto_demo)
			KEY_R:
				reset_params()
			KEY_H:
				set_ui_visible(not _ui_visible)
			KEY_1:
				set_camera_preset(0)
			KEY_2:
				set_camera_preset(1)
			KEY_3:
				set_camera_preset(2)
			KEY_4:
				set_camera_preset(3)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			trigger_slash()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			trigger_ring()
