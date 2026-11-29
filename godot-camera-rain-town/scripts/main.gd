extends Node

# 主控：原创像素小镇、相机限定雨、空间湿度、积水/涟漪、全景调试与中文 UI。
# 逻辑窗口 1280×720；世界固定 640×360 最近邻放大 2×；1920×1080 用 3×。

const TOWN := Vector2(1600.0, 960.0)
const TOWN_RECT := Rect2(0.0, 0.0, 1600.0, 960.0)
const VIEW := Vector2(640.0, 360.0)
const ART_DIR := "res://assets/art/"

const DEFAULT_CENTER := Vector2(812.0, 515.0)
const DEFAULT_ZOOM := 0.8
const DEFAULT_INTENSITY := 0.9
const DEFAULT_DENSITY := 800
const DEFAULT_WIND := -0.28
const DEFAULT_WET_SECONDS := 6.0
const DEFAULT_DRY_SECONDS := 40.0
const FAST_SCALE := 6.0

var rain_on := true
var intensity := DEFAULT_INTENSITY
var density := DEFAULT_DENSITY
var wind := DEFAULT_WIND
var wet_seconds := DEFAULT_WET_SECONDS
var dry_seconds := DEFAULT_DRY_SECONDS
var rain_global := false
var debug_mode := false
var veil_enabled := true
var effects_enabled := true
var heatmap_enabled := false
var frame_enabled := true
var fast_forward := false
var paused := false

var wet_field: WetField
var puddle_field: PuddleField
var rain_field: RainField
var splash_field: RainSplash
var frame_overlay: CameraFrameOverlay
var rain_veil: Polygon2D
var heat_overlay: Sprite2D
var ambient: CanvasModulate

var layout: Dictionary = {}
var _ground_mat: ShaderMaterial
var _ground: Sprite2D
var _props_root: Node2D
var _lamp_uniforms: Array[Vector4] = []
var _glow_nodes: Array[Sprite2D] = []
var _fountain: AnimatedSprite2D
var _time := 0.0
var _rain_fade := 1.0
var _tex_commit_accum := 0.0
var _dragging := false
var _last_mouse := Vector2.ZERO
var _veil_mat: ShaderMaterial
var _heat_mat: ShaderMaterial
var _ready_ms := 0

@onready var world_viewport: SubViewport = $WorldViewport
@onready var world: Node2D = $WorldViewport/World
@onready var camera_rig: RainCamera = $WorldViewport/Camera
@onready var display: TextureRect = $WorldDisplay
@onready var hud = $HUD


func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	layout = _load_layout()
	puddle_field = PuddleField.new()
	wet_field = WetField.new()
	camera_rig.set_normal_state(DEFAULT_CENTER, DEFAULT_ZOOM, true)
	_build_ground()
	_build_props()
	_build_glows()
	_build_layers()
	_build_debug_layers()
	_build_ambient()
	display.texture = world_viewport.get_texture()
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hud.setup(self)
	hud.set_ui_visible(true)
	_sync_zone()
	rain_field.set_intensity(intensity)
	rain_field.set_density(density)
	rain_field.set_wind(wind)
	rain_field.set_raining(true)
	for _i in 3:
		rain_field.step(1.0 / 60.0)
	wet_field.commit()
	_update_visuals()
	_ready_ms = Time.get_ticks_msec() - t0
	print("CAMERA_RAIN_TOWN_READY ms=%d props=%d wet_cells=%d puddle_cells=%d" % [
		_ready_ms, _props_root.get_child_count() if _props_root != null else 0,
		wet_field.wet.size(), puddle_field.cols * puddle_field.rows])


func _load_layout() -> Dictionary:
	var text := FileAccess.get_file_as_string(ART_DIR + "layout.json")
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		push_error("layout.json missing or invalid")
		return {}
	return data


# ── 场景构建 ─────────────────────────────────────────────────────────────
func _build_ground() -> void:
	_ground = Sprite2D.new()
	_ground.name = "Ground"
	_ground.centered = false
	_ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ground.texture = load(ART_DIR + "ground.png")
	_ground.z_index = -100
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = load("res://shaders/ground.gdshader")
	_ground_mat.set_shader_parameter("u_wet_tex", wet_field.get_texture())
	_ground_mat.set_shader_parameter("u_low_tex", puddle_field.low_texture)
	_ground_mat.set_shader_parameter("u_world_size", TOWN)
	_set_lamp_uniforms()
	_ground.material = _ground_mat
	world.add_child(_ground)


func _set_lamp_uniforms() -> void:
	_lamp_uniforms.clear()
	var lamps: Array = layout.get("lamps", [])
	for i in 4:
		if i < lamps.size():
			var l: Dictionary = lamps[i]
			var p := Vector2(float(l["x"]), float(l["y"]) - 78.0)
			_lamp_uniforms.append(Vector4(p.x, p.y, 1.0, 0.9))
		else:
			_lamp_uniforms.append(Vector4(0.0, 0.0, 0.0, 0.0))
	_ground_mat.set_shader_parameter("u_lamp_a", _lamp_uniforms[0])
	_ground_mat.set_shader_parameter("u_lamp_b", _lamp_uniforms[1])
	_ground_mat.set_shader_parameter("u_lamp_c", _lamp_uniforms[2])
	_ground_mat.set_shader_parameter("u_lamp_d", _lamp_uniforms[3])


func _build_props() -> void:
	_props_root = Node2D.new()
	_props_root.name = "Props"
	_props_root.y_sort_enabled = true
	_props_root.z_index = 0
	world.add_child(_props_root)
	var meta: Dictionary = layout.get("meta", {})
	var props: Array = layout.get("props", [])
	for idx in props.size():
		var p: Dictionary = props[idx]
		var typ := str(p.get("type", ""))
		if not meta.has(typ):
			continue
		var info: Dictionary = meta[typ]
		var wrap := Node2D.new()
		wrap.name = "%s_%d" % [typ, idx]
		wrap.position = Vector2(float(p["x"]), float(p["y"]))
		_props_root.add_child(wrap)
		if typ == "fountain":
			_fountain = AnimatedSprite2D.new()
			_fountain.name = "FountainWater"
			_fountain.centered = false
			_fountain.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_fountain.position = Vector2(-float(info["ax"]), -float(info["ay"]))
			_fountain.sprite_frames = _make_fountain_frames()
			_fountain.speed_scale = 1.0
			_fountain.play("default")
			wrap.add_child(_fountain)
		else:
			var spr := Sprite2D.new()
			spr.centered = false
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.texture = load(ART_DIR + str(info["file"]))
			spr.position = Vector2(-float(info["ax"]), -float(info["ay"]))
			wrap.add_child(spr)
	# 喷泉用单独节点放置（layout 里是 fountain 字段，不在 props 中）
	var f: Dictionary = layout.get("fountain", {})
	if _fountain == null and not f.is_empty():
		var wrap := Node2D.new()
		wrap.name = "Fountain"
		wrap.position = Vector2(float(f["x"]), float(f["y"]))
		_props_root.add_child(wrap)
		_fountain = AnimatedSprite2D.new()
		_fountain.centered = false
		_fountain.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_fountain.position = Vector2(-110.0, -176.0)
		_fountain.sprite_frames = _make_fountain_frames()
		_fountain.play("default")
		wrap.add_child(_fountain)


func _make_fountain_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.set_animation_speed("default", 8.0)
	sf.set_animation_loop("default", true)
	for i in 6:
		sf.add_frame("default", load(ART_DIR + "fountain_%d.png" % i))
	return sf


func _build_glows() -> void:
	var glow_tex: Texture2D = load(ART_DIR + "glow.png")
	var lamps: Array = layout.get("lamps", [])
	var glow_root := Node2D.new()
	glow_root.name = "LampGlow"
	world.add_child(glow_root)
	for i in lamps.size():
		var l: Dictionary = lamps[i]
		var base := Vector2(float(l["x"]), float(l["y"]))
		var pool := Sprite2D.new()
		pool.texture = glow_tex
		pool.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pool.position = base - Vector2(0.0, 5.0)
		pool.scale = Vector2(2.0, 1.15)
		pool.modulate = Color(1.0, 0.86, 0.58, 0.18)
		pool.z_index = -30
		var mat_pool := CanvasItemMaterial.new()
		mat_pool.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		pool.material = mat_pool
		glow_root.add_child(pool)
		var lantern := Sprite2D.new()
		lantern.texture = glow_tex
		lantern.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		lantern.position = base - Vector2(0.0, 78.0)
		lantern.scale = Vector2(1.25, 1.25)
		lantern.modulate = Color(1.0, 0.82, 0.52, 0.55)
		lantern.z_index = 20
		var mat_l := CanvasItemMaterial.new()
		mat_l.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		lantern.material = mat_l
		glow_root.add_child(lantern)
		_glow_nodes.append(lantern)


func _build_layers() -> void:
	splash_field = RainSplash.new()
	splash_field.name = "SplashRipples"
	splash_field.z_index = -40
	world.add_child(splash_field)

	rain_field = RainField.new()
	rain_field.name = "Rain"
	rain_field.z_index = 50
	world.add_child(rain_field)
	rain_field.set_limit_rect(camera_rig.rain_rect())

	rain_veil = Polygon2D.new()
	rain_veil.name = "RainVeil"
	rain_veil.z_index = 45
	_veil_mat = ShaderMaterial.new()
	_veil_mat.shader = load("res://shaders/rain_veil.gdshader")
	rain_veil.material = _veil_mat
	world.add_child(rain_veil)

	frame_overlay = CameraFrameOverlay.new()
	frame_overlay.name = "CameraFrame"
	world.add_child(frame_overlay)


func _build_debug_layers() -> void:
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	var tex := ImageTexture.create_from_image(img)
	heat_overlay = Sprite2D.new()
	heat_overlay.name = "WetHeatmap"
	heat_overlay.centered = false
	heat_overlay.texture = tex
	heat_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	heat_overlay.scale = TOWN
	heat_overlay.z_index = 65
	heat_overlay.visible = false
	_heat_mat = ShaderMaterial.new()
	_heat_mat.shader = load("res://shaders/wet_debug.gdshader")
	_heat_mat.set_shader_parameter("u_wet_tex", wet_field.get_texture())
	_heat_mat.set_shader_parameter("u_low_tex", puddle_field.low_texture)
	heat_overlay.material = _heat_mat
	world.add_child(heat_overlay)


func _build_ambient() -> void:
	ambient = CanvasModulate.new()
	ambient.color = Color(1, 1, 1)
	world.add_child(ambient)


# ── 每帧 ────────────────────────────────────────────────────────────────
func _process(delta: float) -> void:
	if not paused:
		_time += delta
		_rain_fade = move_toward(_rain_fade, 1.0 if _is_raining() else 0.0, delta * 2.2)
		_handle_wasd(delta)
		_step_world(delta)
	_update_visuals()


func _handle_wasd(delta: float) -> void:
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
		camera_rig.move_pan(dir.normalized(), delta, Input.is_key_pressed(KEY_SHIFT))


func _step_world(delta: float) -> void:
	var zone := get_rain_zone_rect()
	rain_field.set_limit_rect(zone)
	rain_field.set_intensity(intensity)
	rain_field.set_wind(wind)
	rain_field.set_raining(_is_raining())
	rain_field.step(delta)
	var mult := FAST_SCALE if fast_forward else 1.0
	wet_field.step(delta * mult, _is_raining(), zone, wet_seconds, dry_seconds)
	_tex_commit_accum += delta
	if _tex_commit_accum >= 0.06:
		_tex_commit_accum = 0.0
		wet_field.commit()
	splash_field.step(delta, zone, camera_rig.visible_rect_now(),
			intensity if rain_on else 0.0, _is_raining(), wet_field, puddle_field)


func _update_visuals() -> void:
	var zone_now := get_rain_zone_rect()
	var zone_vec := Vector4(zone_now.position.x, zone_now.position.y,
			zone_now.end.x, zone_now.end.y)
	if _ground_mat != null:
		_ground_mat.set_shader_parameter("u_time", _time)
		_ground_mat.set_shader_parameter("u_rain", _rain_fade * (0.45 + 0.55 * intensity))
		_ground_mat.set_shader_parameter("u_zone", zone_vec)
	if _heat_mat != null:
		_heat_mat.set_shader_parameter("u_zone", zone_vec)
	if ambient != null:
		ambient.color = Color(1.0, 1.0, 1.0).lerp(Color(0.84, 0.89, 0.98), _rain_fade * 0.85)
	# 雨幕贴着当前雨区矩形
	var zone := zone_now
	if rain_veil != null:
		var show_veil := veil_enabled and _rain_fade > 0.01 and zone.size.x > 1.0
		rain_veil.visible = show_veil
		if show_veil:
			_set_veil_rect(zone)
			_veil_mat.set_shader_parameter("u_time", _time)
			_veil_mat.set_shader_parameter("u_intensity",
					_rain_fade * (0.55 + 0.45 * clampf(intensity, 0.0, 1.0)))
	if frame_overlay != null:
		frame_overlay.set_global_mode(rain_global)
		frame_overlay.set_frame(camera_rig.frame_rect(), debug_mode and frame_enabled)
		frame_overlay.set_label_visible(frame_enabled)
	if heat_overlay != null:
		heat_overlay.visible = heatmap_enabled
	for i in _glow_nodes.size():
		_glow_nodes[i].modulate.a = 0.48 + 0.10 * sin(_time * 2.2 + i * 1.7) + 0.06 * _rain_fade


func _set_veil_rect(rect: Rect2) -> void:
	var pts := PackedVector2Array([
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	])
	rain_veil.polygon = pts
	rain_veil.uv = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])


func _sync_zone() -> void:
	if rain_field == null:
		return
	rain_field.set_limit_rect(get_rain_zone_rect())


# ── 查询 ────────────────────────────────────────────────────────────────
func _is_raining() -> bool:
	return rain_on and intensity > 0.02


func get_rain_zone_rect() -> Rect2:
	if rain_global:
		return TOWN_RECT
	if debug_mode:
		return camera_rig.frame_rect()
	return camera_rig.visible_rect_now()


func get_debug_frame_rect() -> Rect2:
	return camera_rig.frame_rect()


func get_state_label() -> String:
	if _is_raining():
		return "降雨中"
	var avg := wet_field.average_in_rect(get_rain_zone_rect())
	return "晾干中" if avg > 0.01 else "干燥"


func get_scope_label() -> String:
	return "全局雨" if rain_global else "相机限定"


func get_wet_ratio() -> float:
	return wet_field.average_in_rect(get_rain_zone_rect())


func get_global_wet_ratio() -> float:
	return wet_field.average_all()


func get_puddle_ratio() -> float:
	return puddle_field.coverage_in_rect(wet_field, get_rain_zone_rect())


func get_hud_data() -> Dictionary:
	var zone := get_rain_zone_rect()
	return {
		"fps": int(Engine.get_frames_per_second()),
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"drops": rain_field.get_active_count() if rain_field != null else 0,
		"splashes": splash_field.get_effect_count() if splash_field != null else 0,
		"wet": wet_field.average_in_rect(zone),
		"puddle": puddle_field.coverage_in_rect(wet_field, zone),
		"scope": get_scope_label(),
		"state": get_state_label(),
		"zone": Vector2i(int(zone.size.x), int(zone.size.y)),
		"debug": debug_mode,
		"rain_on": rain_on,
		"intensity": intensity,
		"density": density,
		"wind": wind,
		"wet_seconds": wet_seconds,
		"dry_seconds": dry_seconds,
		"veil": veil_enabled,
		"effects": effects_enabled,
		"heatmap": heatmap_enabled,
		"frame": frame_enabled,
		"fast": fast_forward,
		"rain_global": rain_global,
		"paused": paused,
	}


func get_draw_calls() -> int:
	return int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))


func get_fps() -> int:
	return int(Engine.get_frames_per_second())


func get_rain_field() -> RainField:
	return rain_field


func get_wet_field() -> WetField:
	return wet_field


func get_puddle_field() -> PuddleField:
	return puddle_field


func get_splash_field() -> RainSplash:
	return splash_field


func get_frame_overlay() -> CameraFrameOverlay:
	return frame_overlay


func get_camera() -> RainCamera:
	return camera_rig


# ── 参数 / 开关 ─────────────────────────────────────────────────────────
func set_param(key: String, value: float) -> void:
	match key:
		"intensity":
			intensity = clampf(value, 0.0, 1.2)
			if rain_field != null:
				rain_field.set_intensity(intensity)
		"density":
			density = clampi(int(round(value)), 60, 1200)
			if rain_field != null:
				rain_field.set_density(density)
		"wind":
			wind = clampf(value, -1.0, 1.0)
			if rain_field != null:
				rain_field.set_wind(wind)
		"wet":
			wet_seconds = clampf(value, 1.0, 60.0)
		"dry":
			dry_seconds = clampf(value, 1.0, 300.0)


func set_toggle(key: String, value: bool) -> void:
	match key:
		"veil":
			veil_enabled = value
		"effects":
			effects_enabled = value
			if splash_field != null:
				splash_field.set_enabled(value)
		"heatmap":
			heatmap_enabled = value
			if heat_overlay != null:
				heat_overlay.visible = value
		"frame":
			frame_enabled = value
			if frame_overlay != null:
				frame_overlay.set_label_visible(value)
		"fast":
			fast_forward = value
		"paused":
			set_paused(value)
	if hud != null:
		hud.sync_from_main()


func toggle_rain() -> void:
	set_rain_on(not rain_on)


func set_rain_on(value: bool) -> void:
	rain_on = value
	if rain_field != null:
		rain_field.set_raining(_is_raining())
	if hud != null:
		hud.sync_from_main()


func toggle_rain_scope() -> void:
	rain_global = not rain_global
	_sync_zone()
	if hud != null:
		hud.sync_from_main()


func set_rain_global(value: bool) -> void:
	rain_global = value
	_sync_zone()
	if hud != null:
		hud.sync_from_main()


func toggle_debug() -> void:
	set_debug(not debug_mode)


func set_debug(value: bool, instant := false) -> void:
	debug_mode = value
	camera_rig.set_debug(value, instant)
	_sync_zone()
	_update_visuals()
	if hud != null:
		hud.sync_from_main()


func set_paused(value: bool) -> void:
	paused = value
	camera_rig.paused = value
	if rain_field != null:
		rain_field.paused = value
	if splash_field != null:
		splash_field.paused = value
	if _fountain != null:
		_fountain.speed_scale = 0.0 if value else 1.0
	if hud != null:
		hud.sync_from_main()


func toggle_ui() -> void:
	if hud != null:
		hud.set_ui_visible(not hud.is_ui_visible())


# ── 截图 / 测试接口 ─────────────────────────────────────────────────────
func set_camera_state(center: Vector2, z: float, instant := true) -> void:
	debug_mode = false
	camera_rig.set_debug(false, instant)
	camera_rig.set_normal_state(center, z, instant)
	_sync_zone()


func set_virtual_camera_center(center: Vector2, size := Vector2.ZERO) -> void:
	camera_rig.set_virtual_center(center, size)
	_sync_zone()


func snap_view() -> void:
	camera_rig.snap()
	_sync_zone()


func sync_rain_zone() -> void:
	_sync_zone()


func set_wet_level(value: float) -> void:
	wet_field.set_all(value)
	_update_visuals()


func set_wet_in_zone(value: float) -> void:
	wet_field.set_rect(get_rain_zone_rect(), value)
	_update_visuals()


func simulate_weather(seconds: float) -> void:
	var left := maxf(seconds, 0.0)
	var zone := get_rain_zone_rect()
	while left > 0.0:
		var dt := minf(left, 1.0 / 60.0)
		wet_field.step(dt, _is_raining(), zone, wet_seconds, dry_seconds)
		left -= dt
	wet_field.commit()
	_rain_fade = 1.0 if _is_raining() else 0.0
	_update_visuals()


func simulate_effects(seconds: float) -> void:
	var left := maxf(seconds, 0.0)
	var zone := get_rain_zone_rect()
	while left > 0.0:
		var dt := minf(left, 1.0 / 30.0)
		_time += dt
		rain_field.step(dt)
		splash_field.step(dt, zone, camera_rig.visible_rect_now(),
				intensity if rain_on else 0.0, _is_raining(), wet_field, puddle_field)
		left -= dt
	_update_visuals()


func reset_demo() -> void:
	rain_on = true
	intensity = DEFAULT_INTENSITY
	density = DEFAULT_DENSITY
	wind = DEFAULT_WIND
	wet_seconds = DEFAULT_WET_SECONDS
	dry_seconds = DEFAULT_DRY_SECONDS
	rain_global = false
	debug_mode = false
	veil_enabled = true
	effects_enabled = true
	heatmap_enabled = false
	frame_enabled = true
	fast_forward = false
	paused = false
	_time = 0.0
	_rain_fade = 1.0
	camera_rig.paused = false
	camera_rig.set_debug(false, true)
	camera_rig.set_normal_state(DEFAULT_CENTER, DEFAULT_ZOOM, true)
	wet_field.clear()
	rain_field.paused = false
	rain_field.reset()
	splash_field.reset()
	splash_field.set_enabled(true)
	if heat_overlay != null:
		heat_overlay.visible = false
	if _fountain != null:
		_fountain.speed_scale = 1.0
	_sync_zone()
	_update_visuals()
	if hud != null:
		hud.show_caption("")
		hud.sync_from_main()


func show_caption(text: String) -> void:
	if hud != null:
		hud.show_caption(text)


func set_ui_visible(value: bool) -> void:
	if hud != null:
		hud.set_ui_visible(value)


func set_stats_visible(value: bool) -> void:
	if hud != null:
		hud.set_stats_visible(value)


func is_ui_visible() -> bool:
	return hud.is_ui_visible() if hud != null else false


# ── 输入 ────────────────────────────────────────────────────────────────
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			camera_rig.zoom_by(1.1)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			camera_rig.zoom_by(1.0 / 1.1)
			get_viewport().set_input_as_handled()
		elif event.pressed and (event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_MIDDLE):
			_dragging = true
			_last_mouse = event.position
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _dragging:
		var scale := maxf(1.0, display.size.x / VIEW.x)
		camera_rig.pan_screen(event.relative, scale)
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = false


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_R:
			toggle_rain()
		KEY_G:
			toggle_rain_scope()
		KEY_B:
			toggle_debug()
		KEY_H:
			set_toggle("heatmap", not heatmap_enabled)
		KEY_V:
			set_toggle("veil", not veil_enabled)
		KEY_F:
			set_toggle("effects", not effects_enabled)
		KEY_K:
			set_toggle("fast", not fast_forward)
		KEY_T:
			reset_demo()
		KEY_F1:
			toggle_ui()
		_:
			return
	get_viewport().set_input_as_handled()
