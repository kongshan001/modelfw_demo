extends Control

# 水与倒影实验台主控：
#   640×360 世界视口（2× 最近邻 → 1280×720）+ 原生分辨率参数台；
#   水体数据层 320×180（岸线/深度/流速/流向）→ 水面 shader 三层；
#   反射世界（脚底轴镜像精灵）→ 320×180 半分辨率 RT → 四步采样；
#   点击/雨滴/鱼/角色脚步写涟漪扰动场；落叶随流；相机平移缩放；昼夜。
# 所有 shader 时间从 _process 注入，暂停/重置可复现。

const VIEW := Vector2i(640, 360)
const WORLD := Vector2(1280.0, 720.0)
const DEFAULT_CAM := Vector2(430.0, 392.0)
const CHAR_MIN_X := 382.0
const CHAR_MAX_X := 486.0
const CHAR_SPEED := 15.0
const WATER_SHADER_PATH := "res://shaders/water_surface.gdshader"

var world_vp: SubViewport
var world_root: Node2D
var camera: Camera2D
var display: TextureRect
var hud: WaterHud

var field: WaterField
var distortion: DistortionField
var reflection: ReflectionRig
var water: Sprite2D
var water_mat: ShaderMaterial
var rain: RainLayer
var rain_canvas: CanvasLayer
var night_mod: CanvasModulate

var layers := {"base": true, "waves": true, "foam": true}
var steps := {"flip": true, "wobble": true, "mask": true, "tint": true}
var step_preview := 0
var params := {"wave_speed": 1.0, "distort": 1.0, "refl_opacity": 0.72, "ripple_scale": 1.0}
var debug_mode := 0
var rain_on := false
var rain_intensity := 0.55
var night_on := false
var time_value := 0.0
var ui_visible := true

var prop_specs: Array = []
var prop_sprites: Dictionary = {}
var windmill_sails: Sprite2D
var windmill_axis := 0.0
var windmill_hub := Vector2.ZERO
var char_frames: Array = []
var char_tex_frames: Array = []
var character: Sprite2D
var char_shadow: Sprite2D
var char_mirror_axis := 0.0
var char_x := CHAR_MIN_X
var char_dir := 1.0
var char_frame_t := 0.0
var char_step_t := 0.0
var fish: Array[Dictionary] = []
var leaves: Array[Dictionary] = []
var lily_sprites: Array[Sprite2D] = []
var glow_sprites: Array[Sprite2D] = []

var _rng := RandomNumberGenerator.new()
var _dragging := false
var _rain_accum := 0.0
var _ambient_accum := 0.0
var _stats_accum := 0.0
var _build_ms := 0.0
var _ready_logged := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rng.seed = 20261204
	_build_viewport()
	_build_reflection()
	_build_world()
	_build_life()
	_build_rain()
	_build_hud()
	_apply_layers()
	_apply_steps()
	_apply_params()
	_sync_hud()
	print("WATER_LAB_READY water_pct=%.1f props=%d mirrors=%d rt=%dx%d fish=%d leaves=%d build_ms=%.1f" % [
		field.water_fraction() * 100.0, prop_specs.size(), reflection.mirror_count(),
		reflection.get_rt_size().x, reflection.get_rt_size().y,
		fish.size(), leaves.size(), _build_ms])
	_ready_logged = true


func _build_viewport() -> void:
	world_vp = SubViewport.new()
	world_vp.name = "WorldViewport"
	world_vp.size = VIEW
	world_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world_vp.msaa_2d = Viewport.MSAA_DISABLED
	world_vp.snap_2d_transforms_to_pixel = true
	world_vp.snap_2d_vertices_to_pixel = true
	world_vp.gui_disable_input = true
	add_child(world_vp)

	display = TextureRect.new()
	display.name = "WorldDisplay"
	display.texture = world_vp.get_texture()
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_SCALE
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(display)


func _build_world() -> void:
	var t0 := Time.get_ticks_usec()
	world_root = Node2D.new()
	world_root.name = "World"
	world_vp.add_child(world_root)

	camera = Camera2D.new()
	camera.name = "Camera2D"
	camera.position = DEFAULT_CAM
	camera.zoom = Vector2.ONE
	camera.position_smoothing_enabled = false
	world_root.add_child(camera)
	camera.make_current()

	field = WaterField.new()
	field.build()
	print("WATER_LAB_FIELD_MS=%.1f" % field.build_ms)
	distortion = DistortionField.new()

	# 地面（含沙滩/湿沙/小路/远景树/花丛）。
	var g0 := Time.get_ticks_usec()
	var ground_img := WaterLabArt.build_ground(field)
	print("WATER_LAB_GROUND_MS=%.1f" % ((Time.get_ticks_usec() - g0) / 1000.0))
	var bg := Sprite2D.new()
	bg.name = "Ground"
	bg.texture = ImageTexture.create_from_image(ground_img)
	bg.centered = false
	bg.position = Vector2.ZERO
	bg.z_index = -100
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	world_root.add_child(bg)

	# 水面：1×1 白纹理拉伸到世界大小，shader 用世界坐标采样数据图。
	var white := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	water = Sprite2D.new()
	water.name = "WaterSurface"
	water.texture = ImageTexture.create_from_image(white)
	water.centered = false
	water.position = Vector2.ZERO
	water.scale = WORLD
	water.z_index = -50
	water.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	world_root.add_child(water)
	water_mat = ShaderMaterial.new()
	water_mat.shader = load(WATER_SHADER_PATH)
	water.material = water_mat
	water_mat.set_shader_parameter("u_field", field.get_field_texture())
	water_mat.set_shader_parameter("u_distort", distortion.get_texture())
	water_mat.set_shader_parameter("u_world_size", WORLD)

	# 夜景调色（CanvasModulate 影响世界层，不影响原生 UI）。
	night_mod = CanvasModulate.new()
	night_mod.name = "NightTint"
	night_mod.color = Color.WHITE
	world_root.add_child(night_mod)

	var p0 := Time.get_ticks_usec()
	_build_props()
	print("WATER_LAB_PROPS_MS=%.1f" % ((Time.get_ticks_usec() - p0) / 1000.0))
	_build_lilies()
	_build_glows()
	water_mat.set_shader_parameter("u_reflection", reflection.get_texture())
	_build_ms = (Time.get_ticks_usec() - t0) / 1000.0


func _build_props() -> void:
	prop_specs = WaterLabArt.prop_layout(field)
	for spec in prop_specs:
		var id: String = spec["id"]
		var x: float = spec["x"]
		var foot: float = spec["foot"]
		match id:
			"windmill":
				_build_windmill(x, foot)
			"oak_left":
				_add_prop(id, WaterLabArt.make_oak(11, 0.95), x, foot, true)
			"willow":
				var willow_img := WaterLabArt.make_willow(22)
				willow_img.resize(int(willow_img.get_width() * 0.78), int(willow_img.get_height() * 0.78), Image.INTERPOLATE_NEAREST)
				_add_prop(id, willow_img, x, foot, true)
			"oak_right":
				_add_prop(id, WaterLabArt.make_oak(33, 0.80), x, foot, true)
			"cottage":
				_add_prop(id, WaterLabArt.make_cottage(), x, foot, true)
			"rock_left":
				_add_prop(id, WaterLabArt.make_rock(1.0), x, foot, true)
			"rock_right":
				_add_prop(id, WaterLabArt.make_rock(0.85), x, foot, true)
			"reeds_left":
				_add_prop(id, WaterLabArt.make_reeds(1.0), x, foot, true)
			"reeds_mid":
				_add_prop(id, WaterLabArt.make_reeds(0.85), x, foot, true)
			"reeds_right":
				_add_prop(id, WaterLabArt.make_reeds(0.9), x, foot, true)
			_:
				_add_prop(id, WaterLabArt.make_bush(), x, foot, false)


func _add_prop(id: String, img: Image, x: float, foot: float, reflective: bool) -> Sprite2D:
	var w := img.get_width()
	var h := img.get_height()
	var sprite := Sprite2D.new()
	sprite.name = "Prop_" + id
	sprite.texture = ImageTexture.create_from_image(img)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = true
	sprite.position = Vector2(round(x), round(foot - float(h) * 0.5))
	sprite.z_index = int(foot)
	world_root.add_child(sprite)
	prop_sprites[id] = sprite
	# 地面阴影：在水面之下（z=-60）——只压在岸上。
	var shadow := Sprite2D.new()
	shadow.texture = ImageTexture.create_from_image(WaterLabArt.make_shadow(maxi(12, int(w * 0.8)), 14))
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shadow.centered = true
	shadow.position = Vector2(round(x), round(foot + 1.0))
	shadow.z_index = -60
	world_root.add_child(shadow)
	if reflective:
		reflection.register(sprite, foot)
	# 记录脚底轴，供检查/调试。
	for i in prop_specs.size():
		if prop_specs[i]["id"] == id:
			prop_specs[i]["axis"] = foot
			prop_specs[i]["reflective"] = reflective
			prop_specs[i]["size"] = [w, h]
	return sprite


func _build_windmill(x: float, foot: float) -> void:
	var body_img := WaterLabArt.make_windmill_body()
	body_img.resize(int(body_img.get_width() * 0.62), int(body_img.get_height() * 0.62), Image.INTERPOLATE_NEAREST)
	var body := _add_prop("windmill", body_img, x, foot, true)
	body.name = "Prop_windmill"
	windmill_axis = foot
	# 帆叶：独立旋转 sprite，倒影同步旋转。
	var sail_img := WaterLabArt.make_windmill_sails()
	sail_img.resize(int(sail_img.get_width() * 0.62), int(sail_img.get_height() * 0.62), Image.INTERPOLATE_NEAREST)
	windmill_hub = Vector2(x, foot - 80.0)
	windmill_sails = Sprite2D.new()
	windmill_sails.name = "WindmillSails"
	windmill_sails.texture = ImageTexture.create_from_image(sail_img)
	windmill_sails.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	windmill_sails.centered = true
	windmill_sails.position = windmill_hub.round()
	windmill_sails.z_index = body.z_index + 2
	world_root.add_child(windmill_sails)
	reflection.register(windmill_sails, foot, {"mirror_rotation": true})
	# 高物“单独出图”：从水下仰视的底板，只进倒影 RT。
	var under := WaterLabArt.make_windmill_underside()
	under.resize(int(under.get_width() * 0.70), int(under.get_height() * 0.70), Image.INTERPOLATE_NEAREST)
	reflection.add_reflection_art(ImageTexture.create_from_image(under), Vector2(x - 34.0, foot + 1.0), body.z_index + 4)
	for i in prop_specs.size():
		if prop_specs[i]["id"] == "windmill":
			prop_specs[i]["hub"] = windmill_hub
			prop_specs[i]["axis"] = foot


func _build_lilies() -> void:
	var lily_img := WaterLabArt.make_lily()
	var spots := [Vector2(330, 560), Vector2(500, 612), Vector2(624, 500), Vector2(280, 480), Vector2(560, 556)]
	for p in spots:
		var s := Sprite2D.new()
		s.texture = ImageTexture.create_from_image(lily_img)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.centered = true
		s.position = p
		s.z_index = 6
		world_root.add_child(s)
		lily_sprites.append(s)


func _build_glows() -> void:
	var glow_tex := ImageTexture.create_from_image(WaterLabArt.make_glow(110))
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for spot in [Vector2(318 + 24, 392 - 52), Vector2(770 - 4, 454 - 34)]:
		var s := Sprite2D.new()
		s.texture = glow_tex
		s.material = mat
		s.centered = true
		s.position = spot
		s.z_index = 150
		s.visible = false
		world_root.add_child(s)
		glow_sprites.append(s)


func _build_reflection() -> void:
	reflection = ReflectionRig.new()
	reflection.name = "ReflectionRig"
	add_child(reflection)


func _build_life() -> void:
	# 角色帧 + 影子 + 倒影注册。
	char_frames = WaterLabArt.make_character_frames()
	char_tex_frames.clear()
	for img in char_frames:
		char_tex_frames.append(ImageTexture.create_from_image(img))
	character = Sprite2D.new()
	character.name = "Angler"
	character.texture = char_tex_frames[0]
	character.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	character.centered = true
	character.z_index = 90
	world_root.add_child(character)
	char_shadow = Sprite2D.new()
	char_shadow.texture = ImageTexture.create_from_image(WaterLabArt.make_shadow(24, 8))
	char_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	char_shadow.centered = true
	char_shadow.z_index = 89
	world_root.add_child(char_shadow)
	character.set_meta("frame", 0)
	_update_character_position(0.0)
	var char_mirror := reflection.register(character, char_mirror_axis)
	char_mirror.name = "AnglerMirror"

	# 锦鲤。
	var fish_cols := [Color("#e8843c"), Color("#f0e6d2"), Color("#d9b04a")]
	for i in 3:
		var frames := WaterLabArt.make_fish_frames(fish_cols[i])
		var tex_frames: Array = []
		for img in frames:
			tex_frames.append(ImageTexture.create_from_image(img))
		var s := Sprite2D.new()
		s.texture = tex_frames[0]
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.centered = true
		s.z_index = 10
		world_root.add_child(s)
		var p := field.random_water_point(_rng, 0.14)
		fish.append({
			"sprite": s,
			"frames": frames,
			"tex_frames": tex_frames,
			"pos": p,
			"angle": _rng.randf_range(0.0, TAU),
			"speed": _rng.randf_range(9.0, 17.0),
			"wake": _rng.randf_range(0.8, 2.2),
			"frame_t": 0.0,
			"phase": _rng.randf_range(0.0, TAU),
		})
		s.position = p

	# 落叶。
	var leaf_cols := [Color("#e8c84a"), Color("#b7c94e"), Color("#d9a03e"), Color("#8fb94a")]
	for i in 8:
		var img := WaterLabArt.make_leaf(leaf_cols[i % leaf_cols.size()])
		var s := Sprite2D.new()
		s.texture = ImageTexture.create_from_image(img)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.centered = true
		s.z_index = 12
		world_root.add_child(s)
		var p := field.random_water_point(_rng, 0.10)
		leaves.append({"sprite": s, "pos": p, "phase": _rng.randf_range(0.0, TAU), "respawn": _rng.randf_range(1.5, 4.0)})
		s.position = p


func _build_rain() -> void:
	rain_canvas = CanvasLayer.new()
	rain_canvas.name = "RainCanvas"
	rain_canvas.layer = 6
	world_vp.add_child(rain_canvas)
	rain = RainLayer.new()
	rain.name = "Rain"
	rain_canvas.add_child(rain)
	rain.set_intensity(0.0)


func _build_hud() -> void:
	hud = load("res://scripts/hud.gd").new()
	hud.name = "HUD"
	add_child(hud)
	hud.layer_toggled.connect(_on_layer_toggled)
	hud.step_toggled.connect(_on_step_toggled)
	hud.step_preview_selected.connect(_on_step_preview_selected)
	hud.param_changed.connect(_on_param_changed)
	hud.debug_changed.connect(_on_debug_changed)
	hud.reset_pressed.connect(reset_lab)
	hud.rain_toggled.connect(_on_rain_toggled)
	hud.night_toggled.connect(_on_night_toggled)
	hud.hide_pressed.connect(func() -> void: set_ui_visible(false))
	hud.set_rt_texture(reflection.get_texture())
	_sync_hud()


# ── 每帧 ───────────────────────────────────────────────────────────────
func _process(delta: float) -> void:
	if delta > 0.0:
		time_value += delta
	_update_keyboard_pan(delta)
	_update_windmill(delta)
	_update_character(delta)
	_update_fish(delta)
	_update_leaves(delta)
	distortion.step(delta)
	_update_rain(delta)
	_update_ambient(delta)
	reflection.sync(camera)
	water_mat.set_shader_parameter("u_time", time_value)
	_stats_accum += delta
	if _stats_accum >= 0.25:
		_stats_accum = 0.0
		_refresh_stats()


func _update_keyboard_pan(dt: float) -> void:
	if camera == null:
		return
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.y += 1.0
	if dir != Vector2.ZERO:
		camera.position += dir.normalized() * 230.0 * dt / camera.zoom.x
		_clamp_camera()


func _update_windmill(dt: float) -> void:
	if windmill_sails != null:
		windmill_sails.rotation += dt * 0.32


func _update_character(dt: float) -> void:
	char_x += char_dir * CHAR_SPEED * dt
	if char_x > CHAR_MAX_X:
		char_x = CHAR_MAX_X
		char_dir = -1.0
	elif char_x < CHAR_MIN_X:
		char_x = CHAR_MIN_X
		char_dir = 1.0
	_update_character_position(dt)
	# 帧动画（走 4 帧）。
	char_frame_t += dt
	if char_frame_t >= 0.16:
		char_frame_t = 0.0
		var next_frame := (int(character.get_meta("frame", 0)) + 1) % char_tex_frames.size()
		character.texture = char_tex_frames[next_frame]
		character.set_meta("frame", next_frame)
	# 脚步涟漪（岸边水线）。
	char_step_t += dt
	if char_step_t >= 0.55:
		char_step_t = 0.0
		var p := Vector2(char_x, character.position.y + 18.0)
		if field.is_water(p):
			distortion.spawn(p, 0.30, 1.0, 15.0)


func _update_character_position(_dt: float) -> void:
	if character == null:
		return
	var shore := field.shoreline_y_smooth(char_x)
	if shore < 0.0:
		shore = 360.0
	char_mirror_axis = shore + 1.0
	character.position = Vector2(round(char_x), round(char_mirror_axis - 17.0))
	character.flip_h = char_dir < 0.0
	character.z_index = int(char_mirror_axis) + 2
	if char_shadow != null:
		char_shadow.position = Vector2(character.position.x, char_mirror_axis + 1.0)
		char_shadow.z_index = int(char_mirror_axis) + 1
	reflection.set_axis_for(character, char_mirror_axis)


func _update_fish(dt: float) -> void:
	for f in fish:
		var angle: float = f["angle"] + sin(time_value * 0.7 + float(f["phase"])) * dt * 1.1
		var pos: Vector2 = f["pos"]
		var speed: float = f["speed"]
		var next := pos + Vector2(cos(angle), sin(angle)) * speed * dt
		if not field.is_water(next) or field.depth_at(next) < 0.06:
			angle += PI * 0.75
			next = pos + Vector2(cos(angle), sin(angle)) * speed * dt
			if not field.is_water(next):
				next = pos
		f["angle"] = angle
		f["pos"] = next
		var s: Sprite2D = f["sprite"]
		s.position = next.round()
		s.flip_h = cos(angle) < 0.0
		f["frame_t"] = float(f["frame_t"]) + dt
		if float(f["frame_t"]) > 0.22:
			f["frame_t"] = 0.0
			f["frame"] = 1 - int(f.get("frame", 0))
			s.texture = (f["tex_frames"] as Array)[int(f["frame"])]
		f["wake"] = float(f["wake"]) - dt
		if float(f["wake"]) <= 0.0:
			f["wake"] = _rng.randf_range(1.6, 2.8)
			distortion.spawn(next, 0.28, 1.0, 13.0)


func _update_leaves(dt: float) -> void:
	for leaf in leaves:
		var pos: Vector2 = leaf["pos"]
		var ang := field.flow_angle_at(pos)
		var sp := 1.2 + field.speed_at(pos) * 0.18
		var drift := Vector2(cos(ang), sin(ang)) * sp * dt
		drift.x += sin(time_value * 0.8 + float(leaf["phase"])) * 0.08 * dt * 60.0
		var next := pos + drift
		if not field.is_water(next) or field.depth_at(next) < 0.05:
			next = field.random_water_point(_rng, 0.10)
			distortion.spawn(next, 0.22, 0.9, 12.0)
		leaf["pos"] = next
		var s: Sprite2D = leaf["sprite"]
		s.position = next.round()
		s.flip_h = cos(ang) < 0.0
		leaf["respawn"] = float(leaf["respawn"]) - dt
		if float(leaf["respawn"]) <= 0.0:
			leaf["respawn"] = _rng.randf_range(2.0, 4.0)
			distortion.spawn(next, 0.16, 0.8, 10.0)


func _update_rain(dt: float) -> void:
	if rain == null:
		return
	rain.step(dt)
	if not rain_on:
		return
	_rain_accum += dt * rain_intensity
	var interval := 0.14
	while _rain_accum >= interval:
		_rain_accum -= interval
		var half := Vector2(VIEW) * 0.5 / camera.zoom.x
		var p := camera.position + Vector2(
			_rng.randf_range(-half.x, half.x), _rng.randf_range(-half.y, half.y))
		p = p.clamp(Vector2(2, 2), WORLD - Vector2(2, 2))
		if field.is_water(p):
			distortion.spawn(p, 0.34, 1.05, 16.0)


func _update_ambient(dt: float) -> void:
	_ambient_accum += dt
	if _ambient_accum < 2.6:
		return
	_ambient_accum = 0.0
	var half := Vector2(VIEW) * 0.5 / camera.zoom.x
	for i in 4:
		var p := Vector2(
			camera.position.x + _rng.randf_range(-half.x, half.x),
			camera.position.y + _rng.randf_range(-half.y, half.y))
		p = p.clamp(Vector2(2, 2), WORLD - Vector2(2, 2))
		if field.is_water(p) and field.depth_at(p) > 0.10:
			distortion.spawn(p, 0.18, 0.9, 11.0)
			break


func _refresh_stats() -> void:
	if hud == null:
		return
	var dc := 0
	if DisplayServer.get_name() != "headless":
		dc = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	hud.set_stats(int(Engine.get_frames_per_second()), dc, distortion.active_count(),
			reflection != null and reflection.enabled)


# ── 输入 ───────────────────────────────────────────────────────────────
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var wp := screen_to_world(mb.position)
			if field.is_water(wp):
				distortion.spawn(wp, 1.0, 1.9, 38.0)
				distortion.spawn(wp, 0.55, 1.2, 20.0)
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(mb.position, 2.0)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(mb.position, 1.0)
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		var scale := Vector2(VIEW) / get_viewport_rect().size
		camera.position -= mm.relative * scale / camera.zoom.x
		_clamp_camera()
	elif event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if key == KEY_TAB:
			set_ui_visible(not ui_visible)
		elif key == KEY_R:
			reset_lab()
		elif key == KEY_F:
			set_rain(not rain_on)
		elif key == KEY_N:
			set_night(not night_on)
		elif key >= KEY_1 and key <= KEY_4:
			var idx := key - KEY_1
			set_step(idx, not steps[["flip", "wobble", "mask", "tint"][idx]])
		elif key >= KEY_5 and key <= KEY_7:
			var idx2 := key - KEY_5
			var names := ["base", "waves", "foam"]
			set_layer(idx2, not layers[names[idx2]])
		elif key == KEY_0:
			set_step_preview(0)


func screen_to_world(screen_pos: Vector2) -> Vector2:
	var vp_size := get_viewport_rect().size
	var internal := screen_pos * (Vector2(VIEW) / vp_size)
	return camera.position + (internal - Vector2(VIEW) * 0.5) / camera.zoom.x


func _zoom_at(screen_pos: Vector2, z: float) -> void:
	var before := screen_to_world(screen_pos)
	camera.zoom = Vector2(z, z)
	var after := screen_to_world(screen_pos)
	camera.position += before - after
	_clamp_camera()


func _clamp_camera() -> void:
	var half := Vector2(VIEW) * 0.5 / camera.zoom.x
	camera.position.x = clampf(camera.position.x, half.x, WORLD.x - half.x)
	camera.position.y = clampf(camera.position.y, half.y, WORLD.y - half.y)


# ── 参数应用 ───────────────────────────────────────────────────────────
func _apply_layers() -> void:
	if water_mat == null:
		return
	water_mat.set_shader_parameter("u_layer_base", layers["base"])
	water_mat.set_shader_parameter("u_layer_waves", layers["waves"])
	water_mat.set_shader_parameter("u_layer_foam", layers["foam"])


func _effective_steps() -> Dictionary:
	if step_preview <= 0:
		return steps.duplicate()
	return {
		"flip": step_preview >= 1,
		"wobble": step_preview >= 2,
		"mask": step_preview >= 3,
		"tint": step_preview >= 4,
	}


func _apply_steps() -> void:
	if water_mat == null:
		return
	var eff := _effective_steps()
	water_mat.set_shader_parameter("u_refl_flip", eff["flip"])
	water_mat.set_shader_parameter("u_refl_wobble", eff["wobble"])
	water_mat.set_shader_parameter("u_refl_mask", eff["mask"])
	water_mat.set_shader_parameter("u_refl_tint", eff["tint"])
	if reflection != null:
		reflection.set_enabled(bool(eff["flip"]))
	_apply_debug()
	if hud != null and _ready_logged:
		_sync_hud()


func _apply_params() -> void:
	if water_mat == null:
		return
	water_mat.set_shader_parameter("u_wave_speed", params["wave_speed"])
	water_mat.set_shader_parameter("u_distort_strength", params["distort"])
	water_mat.set_shader_parameter("u_refl_opacity", params["refl_opacity"])
	water_mat.set_shader_parameter("u_ripple_scale", params["ripple_scale"])


func _apply_debug() -> void:
	if water_mat == null:
		return
	var shader_debug := debug_mode if debug_mode >= 1 and debug_mode <= 3 else 0
	water_mat.set_shader_parameter("u_debug", shader_debug)
	if hud != null:
		hud.set_rt_visible(debug_mode == 4)


# ── 公共 API（UI / smoke / 工具） ──────────────────────────────────────
func set_layer(index: int, on: bool) -> void:
	var names := ["base", "waves", "foam"]
	if index < 0 or index >= names.size():
		return
	layers[names[index]] = on
	_apply_layers()
	if _ready_logged:
		_sync_hud()


func set_step(index: int, on: bool) -> void:
	var names := ["flip", "wobble", "mask", "tint"]
	if index < 0 or index >= names.size():
		return
	steps[names[index]] = on
	step_preview = 0
	_apply_steps()


func set_step_preview(index: int) -> void:
	step_preview = clampi(index, 0, 4)
	var names := ["flip", "wobble", "mask", "tint"]
	for i in names.size():
		steps[names[i]] = (step_preview == 0) or (i < step_preview)
	_apply_steps()


func set_param(key: String, value: float) -> void:
	if not params.has(key):
		return
	match key:
		"wave_speed":
			params[key] = clampf(value, 0.2, 2.0)
		"distort":
			params[key] = clampf(value, 0.0, 2.0)
		"refl_opacity":
			params[key] = clampf(value, 0.0, 1.0)
		"ripple_scale":
			params[key] = clampf(value, 0.5, 2.0)
		_:
			params[key] = value
	_apply_params()
	if _ready_logged:
		_sync_hud()


func set_debug_mode(mode: int) -> void:
	debug_mode = clampi(mode, 0, 4)
	_apply_debug()
	if _ready_logged:
		_sync_hud()


func set_rain(on: bool) -> void:
	rain_on = on
	if rain != null:
		rain.set_intensity(rain_intensity if on else 0.0)
	if _ready_logged:
		_sync_hud()


func set_night(on: bool) -> void:
	night_on = on
	if night_mod != null:
		night_mod.color = Color(0.56, 0.67, 0.88) if on else Color.WHITE
	if water_mat != null:
		water_mat.set_shader_parameter("u_night", 1.0 if on else 0.0)
	for g in glow_sprites:
		g.visible = on
	if _ready_logged:
		_sync_hud()


func set_ui_visible(value: bool) -> void:
	ui_visible = value
	if hud != null:
		hud.set_ui_visible(value)


func spawn_ripple_world(pos: Vector2, amp := 1.0) -> void:
	if field != null and field.is_water(pos):
		distortion.spawn(pos, amp, 1.8, 34.0)


func spawn_ripple_screen(screen_pos: Vector2, amp := 1.0) -> void:
	spawn_ripple_world(screen_to_world(screen_pos), amp)


func reset_lab() -> void:
	layers = {"base": true, "waves": true, "foam": true}
	steps = {"flip": true, "wobble": true, "mask": true, "tint": true}
	step_preview = 0
	params = {"wave_speed": 1.0, "distort": 1.0, "refl_opacity": 0.72, "ripple_scale": 1.0}
	debug_mode = 0
	rain_on = false
	night_on = false
	time_value = 0.0
	_rng.seed = 20261204
	camera.position = DEFAULT_CAM
	camera.zoom = Vector2.ONE
	_clamp_camera()
	if distortion != null:
		distortion.reset()
	if rain != null:
		rain.reset()
		rain.set_intensity(0.0)
	if night_mod != null:
		night_mod.color = Color.WHITE
	for g in glow_sprites:
		g.visible = false
	char_x = CHAR_MIN_X
	char_dir = 1.0
	character.set_meta("frame", 0)
	character.texture = char_tex_frames[0]
	_update_character_position(0.0)
	_reseed_life()
	_apply_layers()
	_apply_steps()
	_apply_params()
	if _ready_logged:
		_sync_hud()
	print("WATER_LAB_RESET")


func _reseed_life() -> void:
	for f in fish:
		var p := field.random_water_point(_rng, 0.14)
		f["pos"] = p
		f["angle"] = _rng.randf_range(0.0, TAU)
		f["wake"] = _rng.randf_range(0.8, 2.2)
		(f["sprite"] as Sprite2D).position = p
	for leaf in leaves:
		var p2 := field.random_water_point(_rng, 0.10)
		leaf["pos"] = p2
		leaf["respawn"] = _rng.randf_range(1.5, 4.0)
		(leaf["sprite"] as Sprite2D).position = p2


func _sync_hud() -> void:
	if hud == null:
		return
	var state := get_state()
	state["caption"] = _caption_text()
	hud.sync_state(state)
	hud.set_rt_texture(reflection.get_texture())


func _caption_text() -> String:
	if step_preview > 0:
		var labels := ["", "① 镜像 RT", "② + 波纹扰动", "③ + 岸线遮罩", "④ + 染色/淡出"]
		return "逐步对比：只到 " + labels[step_preview]
	var eff := _effective_steps()
	var on := 0
	for k in ["flip", "wobble", "mask", "tint"]:
		if bool(eff[k]):
			on += 1
	if on == 4:
		return "最终合成：水面三层 + 倒影四步"
	return "自定义：①%s ②%s ③%s ④%s" % [
		"开" if eff["flip"] else "关",
		"开" if eff["wobble"] else "关",
		"开" if eff["mask"] else "关",
		"开" if eff["tint"] else "关"]


func get_state() -> Dictionary:
	return {
		"layers": [layers["base"], layers["waves"], layers["foam"]],
		"steps": [steps["flip"], steps["wobble"], steps["mask"], steps["tint"]],
		"step_preview": step_preview,
		"params": params.duplicate(),
		"debug": debug_mode,
		"rain_on": rain_on,
		"night_on": night_on,
		"camera": [camera.position.x, camera.position.y, camera.zoom.x],
		"ripples": distortion.active_count() if distortion != null else 0,
		"rt": [ReflectionRig.RT_SIZE.x, ReflectionRig.RT_SIZE.y],
		"caption": _caption_text(),
	}


func get_defaults() -> Dictionary:
	return {
		"layers": [true, true, true],
		"steps": [true, true, true, true],
		"step_preview": 0,
		"params": {"wave_speed": 1.0, "distort": 1.0, "refl_opacity": 0.72, "ripple_scale": 1.0},
		"debug": 0,
		"rain_on": false,
		"night_on": false,
		"camera": [DEFAULT_CAM.x, DEFAULT_CAM.y, 1.0],
	}


func get_field() -> WaterField:
	return field


func get_distortion() -> DistortionField:
	return distortion


func get_reflection() -> ReflectionRig:
	return reflection


func get_water_material() -> ShaderMaterial:
	return water_mat


func get_water() -> Sprite2D:
	return water


func get_camera() -> Camera2D:
	return camera


func get_world_viewport() -> SubViewport:
	return world_vp


func get_hud() -> CanvasLayer:
	return hud


func get_rain() -> RainLayer:
	return rain


func get_fish_count() -> int:
	return fish.size()


func get_leaf_count() -> int:
	return leaves.size()


func get_character() -> Sprite2D:
	return character


func get_prop_ids() -> Array:
	var ids := []
	for spec in prop_specs:
		ids.append(spec["id"])
	return ids


func build_report() -> Dictionary:
	return {
		"field": field.stats(),
		"distortion": distortion.stats(),
		"mirrors": reflection.mirror_count(),
		"rt": [reflection.get_rt_size().x, reflection.get_rt_size().y],
		"world_viewport": [world_vp.size.x, world_vp.size.y],
		"props": prop_specs.size(),
		"fish": fish.size(),
		"leaves": leaves.size(),
		"build_ms_art": round(_build_ms * 10.0) / 10.0,
	}


# ── HUD 回调 ───────────────────────────────────────────────────────────
func _on_layer_toggled(index: int, on: bool) -> void:
	set_layer(index, on)


func _on_step_toggled(index: int, on: bool) -> void:
	set_step(index, on)


func _on_step_preview_selected(index: int) -> void:
	set_step_preview(index)


func _on_param_changed(key: String, value: float) -> void:
	set_param(key, value)


func _on_debug_changed(mode: int) -> void:
	set_debug_mode(mode)


func _on_rain_toggled(on: bool) -> void:
	set_rain(on)


func _on_night_toggled(on: bool) -> void:
	set_night(on)
