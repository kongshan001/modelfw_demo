extends Node2D

# 主控：内部 640×360 SubViewport（2D 世界，最近邻 2×）→ 1280×720 全分辨率 HUD。
# CPU 流体 30Hz 固定步长；鱼群 60Hz；鼠标水流/食物/惊吓；参数台接线；自动演示供录像。

const FluidSim := preload("res://scripts/fluid_sim.gd")
const FishSim := preload("res://scripts/fish_sim.gd")
const FishField := preload("res://scripts/fish_field.gd")
const Aquarium := preload("res://scripts/aquarium.gd")
const HUD := preload("res://scripts/hud.gd")

const WORLD := Vector2(640.0, 360.0)
const FLUID_STEP := 1.0 / 30.0

var fluid: RefCounted
var sim: RefCounted
var fish_field: Node2D
var aquarium: Node2D
var water_mat: ShaderMaterial
var water_rect: ColorRect
var sub: SubViewport
var display: TextureRect
var hud: CanvasLayer
var rocks: Array = []
var plants: Array = []
var debug_mode := 0
var interact_mode := 0
var autoplay := false
var show_stats := false
var paused := false
var elapsed := 0.0

var _fluid_acc := 0.0
var _stat_acc := 0.0
var _flow_acc := 0.0
var _last_mouse := Vector2(320.0, 180.0)
var _auto_t := 0.0
var _auto_i := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 7
	autoplay = OS.get_environment("PIXEL_FISH_AUTOPLAY") == "1" or OS.get_cmdline_user_args().has("--autoplay")
	_build_world()
	_build_display()
	_build_hud()
	_layout_display()
	get_viewport().size_changed.connect(_layout_display)
	_apply_defaults()
	hud.set_stats_text("鱼群跟随流场 · 参数实时可调 · F1/F2")


func _build_world() -> void:
	sub = SubViewport.new()
	sub.size = Vector2i(int(WORLD.x), int(WORLD.y))
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	sub.disable_3d = true
	sub.gui_disable_input = true
	add_child(sub)

	var world := Node2D.new()
	sub.add_child(world)

	water_rect = ColorRect.new()
	water_rect.size = WORLD
	water_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://shaders/water.gdshader")
	water_rect.material = water_mat
	world.add_child(water_rect)

	fluid = FluidSim.new()
	rocks = [
		{"pos": Vector2(88.0, 328.0), "radius": 20.0},
		{"pos": Vector2(196.0, 342.0), "radius": 14.0},
		{"pos": Vector2(330.0, 348.0), "radius": 11.0},
		{"pos": Vector2(452.0, 330.0), "radius": 23.0},
		{"pos": Vector2(576.0, 344.0), "radius": 14.0},
		{"pos": Vector2(468.0, 298.0), "radius": 12.0},
	]
	for rock in rocks:
		fluid.add_obstacle(rock["pos"], rock["radius"])

	plants = [
		{"x": 38.0, "h": 46.0, "phase": 0.4, "tone": 0},
		{"x": 118.0, "h": 64.0, "phase": 1.7, "tone": 1},
		{"x": 166.0, "h": 38.0, "phase": 2.6, "tone": 0},
		{"x": 244.0, "h": 54.0, "phase": 0.9, "tone": 0},
		{"x": 302.0, "h": 30.0, "phase": 3.4, "tone": 1},
		{"x": 386.0, "h": 66.0, "phase": 1.1, "tone": 1},
		{"x": 522.0, "h": 44.0, "phase": 2.2, "tone": 0},
		{"x": 612.0, "h": 58.0, "phase": 0.2, "tone": 1},
	]
	aquarium = Aquarium.new()
	aquarium.setup(rocks, plants, 99)
	world.add_child(aquarium)

	sim = FishSim.new()
	sim.setup(fluid, rocks, Rect2(Vector2.ZERO, WORLD))
	fish_field = FishField.new()
	fish_field.set_sim(sim)
	world.add_child(fish_field)

	water_mat.set_shader_parameter("fluid_tex", fluid.texture)
	water_mat.set_shader_parameter("debug_mode", 0)
	water_mat.set_shader_parameter("time", 0.0)


func _build_display() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	display = TextureRect.new()
	display.texture = sub.get_texture()
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_SCALE
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(display)


func _build_hud() -> void:
	hud = HUD.new()
	add_child(hud)
	hud.param_changed.connect(_on_param_changed)
	hud.debug_changed.connect(_on_debug_changed)
	hud.mode_changed.connect(_on_mode_changed)
	hud.reset_pressed.connect(_reset_all)


func _layout_display() -> void:
	var win := get_viewport().get_visible_rect().size
	var scale := maxi(1, mini(int(win.x / WORLD.x), int(win.y / WORLD.y)))
	var size := WORLD * float(scale)
	display.size = size
	display.position = ((win - size) * 0.5).floor()


func _apply_defaults() -> void:
	fluid.viscosity = 0.18
	fluid.vorticity = 0.45
	sim.apply_params({"fish_count": 12, "speed": 30.0, "wavelength": 38.0, "amplitude": 3.8})


func _process(dt: float) -> void:
	if paused:
		return
	elapsed += dt
	_fluid_acc += dt
	var stepped := false
	var guard := 0
	while _fluid_acc >= FLUID_STEP and guard < 2:
		fluid.step(FLUID_STEP)
		_fluid_acc -= FLUID_STEP
		stepped = true
		guard += 1
	if _fluid_acc > FLUID_STEP:
		# 低帧时不要追帧造成级联卡顿：最多保留 1 步的欠账
		_fluid_acc = FLUID_STEP
	if stepped:
		fluid.upload_texture()
	sim.update(minf(dt, 0.05))
	water_mat.set_shader_parameter("time", elapsed)
	fish_field.queue_redraw()
	_update_autoplay(dt)
	_stat_acc += dt
	if _stat_acc >= 0.25:
		_stat_acc = 0.0
		if show_stats:
			_refresh_stats()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var wpos := _screen_to_world(event.position)
		var delta := wpos - _last_mouse
		_last_mouse = wpos
		if hud.blocks_point(event.position):
			return
		if interact_mode == 0 and delta.length() > 0.5:
			_flow_acc += delta.length()
			if _flow_acc > 8.0:
				_flow_acc = 0.0
				_fluid_stir(wpos, delta)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if hud.blocks_point(event.position):
			return
		_click(_screen_to_world(event.position))


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1:
			_set_mode(0)
		KEY_2:
			_set_mode(1)
		KEY_3:
			_set_mode(2)
		KEY_R:
			_reset_all()
		KEY_F1:
			_on_debug_changed((debug_mode + 1) % 4)
		KEY_H:
			hud.set_hud_visible(not hud.visible)
		KEY_F2:
			show_stats = not show_stats
			if show_stats:
				_refresh_stats()
			else:
				hud.set_stats_text("鱼群跟随流场 · 参数实时可调 · F1/F2")
		KEY_SPACE:
			paused = not paused


func _refresh_stats() -> void:
	var dc := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	hud.set_stats(Engine.get_frames_per_second(), sim.fish.size(), fluid.last_step_ms, dc)


func _screen_to_world(p: Vector2) -> Vector2:
	var scale := maxf(display.size.x / WORLD.x, 0.001)
	return (p - display.position) / scale


func _fluid_stir(pos: Vector2, delta: Vector2) -> void:
	var strength := clampf(delta.length() * 2.0, 6.0, 42.0)
	var dir := delta.normalized()
	fluid.add_impulse(pos, dir * strength, 22.0, 0.08)


func _click(pos: Vector2) -> void:
	match interact_mode:
		0:
			fluid.add_vortex(pos, 60.0, 26.0)
			fluid.add_impulse(pos, Vector2(0.0, -14.0), 20.0, 0.10)
		1:
			sim.add_food(pos)
		2:
			sim.scare(pos)
			fluid.add_impulse(pos, Vector2(0.0, -26.0), 28.0, 0.16)
			fluid.add_vortex(pos, 80.0, 30.0)


func _on_param_changed(key: String, value: float) -> void:
	match key:
		"viscosity":
			fluid.viscosity = value
		"vorticity":
			fluid.vorticity = value
		"fish_count":
			sim.set_count(int(round(value)))
		_:
			sim.apply_params({key: value})


func _on_debug_changed(mode: int) -> void:
	debug_mode = clampi(mode, 0, 3)
	water_mat.set_shader_parameter("debug_mode", debug_mode)
	fish_field.visible = debug_mode == 0
	aquarium.visible = debug_mode == 0
	hud.set_debug_option(debug_mode)


func _on_mode_changed(mode: int) -> void:
	_set_mode(mode)


func _set_mode(mode: int) -> void:
	interact_mode = clampi(mode, 0, 2)
	if hud != null:
		hud.set_mode_button(interact_mode)


func _reset_all() -> void:
	fluid.setup()
	for rock in rocks:
		fluid.add_obstacle(rock["pos"], rock["radius"])
	sim.reset(20261203)
	fluid.viscosity = 0.18
	fluid.vorticity = 0.45
	sim.apply_params({"speed": 30.0, "wavelength": 38.0, "amplitude": 3.8, "fish_count": 12})
	elapsed = 0.0
	_fluid_acc = 0.0
	if hud != null:
		hud.set_param_value("fish_count", 12.0)
		hud.set_param_value("speed", 30.0)
		hud.set_param_value("wavelength", 38.0)
		hud.set_param_value("amplitude", 3.8)
		hud.set_param_value("viscosity", 0.18)
		hud.set_param_value("vorticity", 0.45)


func _update_autoplay(dt: float) -> void:
	if not autoplay:
		return
	_auto_t += dt
	if _auto_t < 0.85:
		return
	_auto_t = 0.0
	_auto_i += 1
	match _auto_i % 6:
		0:
			var p := Vector2(_rng.randf_range(80.0, 560.0), _rng.randf_range(70.0, 280.0))
			var d := Vector2.from_angle(_rng.randf_range(-PI, PI)) * _rng.randf_range(20.0, 46.0)
			_fluid_stir(p, d)
		1:
			sim.add_food(Vector2(_rng.randf_range(100.0, 540.0), _rng.randf_range(90.0, 250.0)))
		2:
			var p2 := Vector2(_rng.randf_range(80.0, 560.0), _rng.randf_range(60.0, 260.0))
			fluid.add_vortex(p2, _rng.randf_range(40.0, 75.0), 26.0)
		3:
			if sim.fish.size() > 0:
				var idx := _rng.randi_range(0, sim.fish.size() - 1)
				sim.scare(sim.fish[idx].pos)
		4:
			sim.add_food(Vector2(_rng.randf_range(120.0, 520.0), _rng.randf_range(120.0, 260.0)))
		5:
			var p3 := Vector2(_rng.randf_range(120.0, 520.0), _rng.randf_range(80.0, 250.0))
			fluid.add_impulse(p3, Vector2.from_angle(_rng.randf_range(-PI, PI)) * 30.0, 26.0, 0.08)


func start_autoplay() -> void:
	autoplay = true


func set_hud_visible(v: bool) -> void:
	hud.set_hud_visible(v)


func set_debug_mode(mode: int) -> void:
	_on_debug_changed(mode)


func set_interact_mode(mode: int) -> void:
	_set_mode(mode)
