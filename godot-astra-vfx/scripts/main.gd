extends Node3D

# Astra VFX Lab — main controller (T-20261215-001).
# Builds camera / procedural floor / original characters / pooled FX rigs / UI,
# owns the parameter model, auto-demo and showreel timers, and exposes a small
# API used by the smoke, probe, screenshot and capture tools.

const C := preload("res://scripts/fx_catalog.gd")
const L := preload("res://scripts/fx_mesh_lib.gd")
const StageScript := preload("res://scripts/fx_stage.gd")
const UIScript := preload("res://scripts/fx_ui.gd")

const CAM_POS := Vector3(0.0, 10.4, 8.8)
const CAM_LOOK := Vector3(0.0, 0.42, -0.2)

var stage: Node3D
var ui: CanvasLayer
var camera: Camera3D
var floor_mi: MeshInstance3D
var floor_mat: ShaderMaterial
var mage: AstraCharacter
var warrior: AstraCharacter
var flash_rect: ColorRect

var params: Dictionary = {}
var current: int = 0
var auto_demo: bool = true
var loop_preview: bool = false
var fullscreen: bool = false
var capture_mode: bool = false
var recording: bool = false

var _t: float = 0.0
var _trauma: float = 0.0
var _flash: float = 0.0
var _auto_timer: float = 0.55
var _loop_timer: float = 0.4
var _ui_timer: float = 0.0
var _cam_origin: Vector3
var _cam_basis: Basis


func _ready() -> void:
	params = C.default_params()
	_build_camera()
	_build_floor()
	_build_characters()
	stage = StageScript.new()
	stage.name = "FxStage"
	add_child(stage)
	stage.set_params(params)
	_build_overlays()
	ui = UIScript.new()
	ui.name = "VfxUI"
	add_child(ui)
	ui.setup(self)
	ui.sync_all_params(params)
	ui.set_flags(auto_demo, loop_preview, fullscreen)
	select_effect(0, true)


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 42.0
	camera.near = 0.1
	camera.far = 90.0
	add_child(camera)
	camera.look_at_from_position(CAM_POS, CAM_LOOK, Vector3.UP)
	camera.current = true
	_cam_origin = camera.position
	_cam_basis = camera.transform.basis


func _build_floor() -> void:
	floor_mi = MeshInstance3D.new()
	floor_mi.name = "Floor"
	var pm := PlaneMesh.new()
	pm.size = Vector2(90.0, 90.0)
	pm.subdivide_width = 0
	pm.subdivide_depth = 0
	floor_mi.mesh = pm
	floor_mat = L.mat(L.SH_FLOOR, {})
	floor_mi.material_override = floor_mat
	floor_mi.position = Vector3(0, 0, 0)
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_mi)


func _build_characters() -> void:
	mage = AstraCharacter.create("mage")
	mage.name = "Mage"
	mage.position = Vector3(0, 0.02, 0)
	mage.set_phase(0.0)
	add_child(mage)
	warrior = AstraCharacter.create("warrior")
	warrior.name = "Warrior"
	warrior.position = Vector3(0, 0.02, 0)
	warrior.set_phase(0.7)
	warrior.visible = false
	add_child(warrior)


func _build_overlays() -> void:
	var vg_layer := CanvasLayer.new()
	vg_layer.name = "VignetteLayer"
	vg_layer.layer = 1
	var vg := ColorRect.new()
	vg.name = "Vignette"
	vg.position = Vector2.ZERO
	vg.size = Vector2(1280, 720)
	vg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vgm := ShaderMaterial.new()
	vgm.shader = L.SH_VIGNETTE
	vgm.set_shader_parameter("u_strength", 0.6)
	vg.material = vgm
	vg_layer.add_child(vg)
	add_child(vg_layer)

	var fl_layer := CanvasLayer.new()
	fl_layer.name = "FlashLayer"
	fl_layer.layer = 2
	flash_rect = ColorRect.new()
	flash_rect.name = "Flash"
	flash_rect.position = Vector2.ZERO
	flash_rect.size = Vector2(1280, 720)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.color = Color(1.0, 0.86, 0.68, 0.0)
	fl_layer.add_child(flash_rect)
	add_child(fl_layer)


func _process(delta: float) -> void:
	if capture_mode:
		return
	advance(delta)


# --- simulation ------------------------------------------------------------

func advance(dt: float) -> void:
	_t += dt
	if mage != null:
		mage.tick(dt)
	if warrior != null:
		warrior.tick(dt)
	stage.tick_clones(dt)
	stage.advance(dt)
	_post_rig()
	if auto_demo and not capture_mode:
		if not stage.is_active():
			_auto_timer -= dt
			if _auto_timer <= 0.0:
				select_effect((current + 1) % C.count(), true)
		else:
			_auto_timer = 0.55
	elif loop_preview and not capture_mode:
		if not stage.is_active():
			_loop_timer -= dt
			if _loop_timer <= 0.0:
				trigger_current()
		else:
			_loop_timer = 0.45
	_update_shake(dt)
	_update_flash(dt)
	_ui_timer -= dt
	if _ui_timer <= 0.0:
		_ui_timer = 0.12
		_refresh_status()


func _post_rig() -> void:
	var rig: FxRig = stage.current_rig()
	if rig == null:
		return
	var id := str(rig.effect_id)
	if id == "molten_body":
		if rig.active:
			var p: float = rig.progress()
			var fire_amt := clampf(p * 8.0, 0.0, 1.0) * (1.0 - smoothstep(0.80, 1.0, p))
			warrior.set_fire(fire_amt)
		else:
			warrior.set_fire(0.0)
	elif id == "burn_quake":
		if rig.active:
			warrior.set_flash(clampf(1.0 - rig.progress() * 9.0, 0.0, 1.0))
		else:
			warrior.set_flash(0.0)
	else:
		warrior.set_fire(0.0)
		warrior.set_flash(0.0)


func _update_shake(dt: float) -> void:
	_trauma = maxf(0.0, _trauma - dt * 1.9)
	var sp: float = float(params.get("shake", 0.5))
	var amp := _trauma * _trauma * 0.42 * (1.9 * sp)
	var offx := sin(_t * 61.0) * amp + sin(_t * 37.0 + 1.3) * amp * 0.5
	var offy := sin(_t * 73.0 + 0.6) * amp * 0.7
	camera.transform = Transform3D(_cam_basis, _cam_origin + _cam_basis.x * offx + _cam_basis.y * offy)


func _update_flash(dt: float) -> void:
	_flash = maxf(0.0, _flash - dt * 2.8)
	if flash_rect != null:
		flash_rect.color = Color(1.0, 0.86, 0.68, clampf(_flash, 0.0, 1.0) * 0.5)


func _apply_characters(idx: int) -> void:
	var id := str(C.EFFECTS[idx]["id"])
	var use_warrior := id == "molten_body" or id == "burn_quake"
	mage.visible = not use_warrior
	warrior.visible = use_warrior
	warrior.set_fire(0.0)
	warrior.set_flash(0.0)


func _set_floor_for(idx: int) -> void:
	var info: Dictionary = C.EFFECTS[idx]
	floor_mi.visible = bool(info["floor"])
	var bright := 1.35 if str(info["id"]) == "five_shields" else 1.0
	floor_mat.set_shader_parameter("u_bright", bright)


# --- public API ------------------------------------------------------------

func select_effect(idx: int, autoplay: bool = true) -> void:
	current = posmod(idx, C.count())
	stage.select_rig(current)
	_apply_characters(current)
	_set_floor_for(current)
	if ui != null:
		ui.select(current)
	_trauma = 0.0
	_flash = 0.0
	_auto_timer = 0.55
	_loop_timer = 0.45
	if autoplay:
		trigger_current()
	else:
		_refresh_status()


func trigger_current() -> void:
	stage.trigger(current)
	var info: Dictionary = C.EFFECTS[current]
	var base_shake := float(info["shake"])
	_trauma = minf(1.0, _trauma + base_shake * 0.75)
	var id := str(info["id"])
	if id == "burn_quake" or id == "red_pillars" or id == "fire_domes":
		_flash = maxf(_flash, 0.45)
	else:
		_flash = maxf(_flash, 0.10)
	_refresh_status()


func stop_current() -> void:
	stage.stop_current()
	_trauma = 0.0
	_flash = 0.0
	_refresh_status()


func next_effect() -> void:
	select_effect(current + 1, true)


func prev_effect() -> void:
	select_effect(current - 1, true)


func set_param(key: String, value: float) -> float:
	if not C.PARAM_INFO.has(key):
		return 0.0
	var v := C.clamp_param(key, value)
	params[key] = v
	stage.set_params(params)
	if ui != null:
		ui.sync_param(key, v)
	return v


func get_param(key: String) -> float:
	return float(params.get(key, 0.0))


func reset_params() -> void:
	params = C.default_params()
	stage.set_params(params)
	if ui != null:
		ui.sync_all_params(params)


func set_auto(on: bool) -> void:
	auto_demo = on
	_auto_timer = 0.4
	if ui != null:
		ui.set_flags(auto_demo, loop_preview, fullscreen)


func set_loop_preview(on: bool) -> void:
	loop_preview = on
	_loop_timer = 0.3
	if ui != null:
		ui.set_flags(auto_demo, loop_preview, fullscreen)


func set_fullscreen(on: bool) -> void:
	fullscreen = on
	if ui != null:
		ui.set_ui_visible(not on)
		ui.set_flags(auto_demo, loop_preview, fullscreen)


func capture_pose(idx: int, progress: float) -> void:
	capture_mode = true
	auto_demo = false
	loop_preview = false
	if ui != null:
		ui.set_flags(auto_demo, loop_preview, fullscreen)
	select_effect(idx, true)
	var dur := float(C.EFFECTS[idx]["dur"]) * float(params.get("life", 1.0))
	var target := dur * clampf(progress, 0.0, 0.995)
	var step := 1.0 / 60.0
	var t := 0.0
	while t < target:
		var dt := minf(step, target - t)
		advance(dt)
		t += dt
	_refresh_status()


func snapshot_state() -> Dictionary:
	var info: Dictionary = C.EFFECTS[current]
	var rig: FxRig = stage.current_rig()
	var pfields := 0
	if rig != null and rig.active:
		pfields = rig.find_children("*", "MultiMeshInstance3D", true, false).size()
	return {
		"current": current,
		"effect_id": str(info["id"]),
		"name": str(info["name"]),
		"active": stage.is_active(),
		"progress": stage.current_progress(),
		"auto_demo": auto_demo,
		"loop_preview": loop_preview,
		"fullscreen": fullscreen,
		"ui_visible": ui.ui_visible(),
		"params": params.duplicate(),
		"rig_count": stage.rigs.size(),
		"active_rigs": stage.active_count(),
		"ui_sliders": ui.sliders.size(),
		"ui_rows": ui.rows.size(),
		"floor_visible": floor_mi.visible,
		"floor_bright": float(floor_mat.get_shader_parameter("u_bright")),
		"warrior_visible": warrior.visible,
		"mage_visible": mage.visible,
		"trauma": _trauma,
		"flash": _flash,
		"materials": stage.total_materials(),
		"pfields": pfields,
		"capture_mode": capture_mode,
	}


func _refresh_status() -> void:
	if ui == null:
		return
	var dc := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	var fps := int(round(Engine.get_frames_per_second()))
	var state_text := "待机"
	var rig: FxRig = stage.current_rig()
	if rig != null and rig.active:
		state_text = "播放中"
	elif fullscreen:
		state_text = "全屏"
	var pfields := 0
	if rig != null and rig.active:
		pfields = rig.find_children("*", "MultiMeshInstance3D", true, false).size()
	ui.update_status({
		"state_text": state_text,
		"progress": stage.current_progress(),
		"fps": fps,
		"dc": dc,
		"pfields": pfields,
		"capture": capture_mode,
		"recording": recording,
	})


# --- input -----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		match k.keycode:
			KEY_SPACE:
				trigger_current()
			KEY_ESCAPE:
				stop_current()
				set_auto(false)
				if fullscreen:
					set_fullscreen(false)
			KEY_UP, KEY_LEFT:
				prev_effect()
			KEY_DOWN, KEY_RIGHT:
				next_effect()
			KEY_A:
				set_auto(not auto_demo)
			KEY_L:
				set_loop_preview(not loop_preview)
			KEY_F:
				set_fullscreen(not fullscreen)
			KEY_R:
				reset_params()
			_:
				if k.keycode >= KEY_1 and k.keycode <= KEY_9:
					var idx := int(k.keycode - KEY_1)
					if idx < C.count():
						set_auto(false)
						select_effect(idx, true)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			trigger_current()
