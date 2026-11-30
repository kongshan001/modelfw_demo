extends Node3D
## 溪湾 · 渲染对照 — 主控。
## 同一片原创低模溪湾、同一机位，对比“纯模型”与“完整渲染”。
## 环境/日光/阴影、分层效果、纯模型覆盖、相机、HUD、统计与工具 API 均在此接线。

const WorldBuilderScript = preload("res://scripts/world_builder.gd")
const FXScript = preload("res://scripts/fx.gd")
const CameraRigScript = preload("res://scripts/camera_rig.gd")
const HUDScript = preload("res://scripts/hud.gd")
const PostFXScript = preload("res://scripts/post_fx.gd")

const DEFAULT_HOURS := 15.5
const DEFAULT_LAYERS := {
	"fog": true, "beams": true, "dof": true,
	"water": true, "fire": true, "dust": true,
}

var world: Node3D
var fx: Node3D
var rig: Node3D
var hud: CanvasLayer
var post: CanvasLayer
var world_env: WorldEnvironment
var sun: DirectionalLight3D
var fill: DirectionalLight3D
var full_env: Environment
var clay_env: Environment
var sky_material: ShaderMaterial
var clay_material: ShaderMaterial

var render_mode_full := true
var layer_state := DEFAULT_LAYERS.duplicate()
var time_hours := DEFAULT_HOURS
var sun_dir := Vector3(-0.34, 0.59, 0.73)
var sun_color := Color("#ffd9a0")

var demo_layer: CanvasLayer
var demo_label: Label
var _demo_font: SystemFont

var _stats_timer := 0.0
var _sun_energy_full := 1.9
var _last_fps := 60
var _last_draws := 0
var _last_tris := 0


func _ready() -> void:
	world = WorldBuilderScript.new()
	world.name = "StreamWorld"
	add_child(world)
	world.setup()

	_build_environment()
	_build_sun()

	fx = FXScript.new()
	fx.name = "AtmosphereFX"
	add_child(fx)
	fx.setup(world)

	rig = CameraRigScript.new()
	rig.name = "CameraRig"
	add_child(rig)
	rig.setup()

	post = PostFXScript.new()
	post.name = "PostFX"
	add_child(post)

	hud = HUDScript.new()
	hud.name = "HUD"
	add_child(hud)
	hud.layer_changed.connect(_on_layer_changed)
	hud.time_changed.connect(_on_time_changed)
	hud.mode_toggle_requested.connect(func(): set_render_mode(not render_mode_full))
	hud.reset_requested.connect(reset_demo)

	_build_demo_overlay()
	set_time_of_day(DEFAULT_HOURS, true)
	set_render_mode(true, false)
	_apply_layers()
	hud.set_layers(layer_state)
	hud.set_time(time_hours)

	_apply_viewport_quality()
	get_viewport().size_changed.connect(_apply_viewport_quality)
	print("FOREST_STREAM_READY gpu=%s trees=%d rocks=%d grass=%d" % [
		RenderingServer.get_video_adapter_name(), world.tree_count, world.rock_count, world.grass_count
	])


func _apply_viewport_quality() -> void:
	# 1080p 关闭 2×MSAA；低模边缘由高分辨率与后处理柔化承担，保住 30fps。
	var vp := get_viewport()
	if vp == null:
		return
	var width := float(vp.size.x)
	var msaa := RenderingServer.VIEWPORT_MSAA_2X if width < 1600.0 else RenderingServer.VIEWPORT_MSAA_DISABLED
	RenderingServer.viewport_set_msaa_3d(vp.get_viewport_rid(), msaa)


func _process(delta: float) -> void:
	if world != null and world.water_material != null and rig != null:
		world.water_material.set_shader_parameter("camera_pos", rig.camera.global_position)
		world.water_material.set_shader_parameter("sun_dir", sun_dir)
		world.water_material.set_shader_parameter("sun_color", sun_color)
	_stats_timer += delta
	if _stats_timer >= 0.25:
		_stats_timer = 0.0
		_last_fps = Engine.get_frames_per_second()
		_last_draws = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		_last_tris = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		if hud != null:
			hud.update_stats(_last_fps, 1000.0 / maxf(1.0, float(_last_fps)), _last_draws, _last_tris)


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	match key_event.physical_keycode:
		KEY_M:
			set_render_mode(not render_mode_full)
			get_viewport().set_input_as_handled()
		KEY_R:
			reset_demo()
			get_viewport().set_input_as_handled()
		KEY_C:
			if hud != null:
				hud.toggle_visible()
			get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- 环境 / 光照

func _build_environment() -> void:
	full_env = Environment.new()
	full_env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky_material = ShaderMaterial.new()
	sky_material.shader = load("res://shaders/sky.gdshader")
	sky.sky_material = sky_material
	full_env.sky = sky
	full_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	full_env.ambient_light_color = WorldBuilderScript.lin("#b7c4b8")
	full_env.ambient_light_energy = 0.24
	full_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	full_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	full_env.tonemap_exposure = 1.09
	full_env.tonemap_white = 1.45
	full_env.glow_enabled = false
	full_env.fog_enabled = true
	full_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	full_env.fog_light_color = WorldBuilderScript.lin("#e6c28f")
	full_env.fog_light_energy = 0.45
	full_env.fog_density = 0.0042
	full_env.fog_sun_scatter = 0.18
	full_env.fog_sky_affect = 0.20
	full_env.fog_aerial_perspective = 0.12
	full_env.fog_height = 2.2
	full_env.fog_height_density = 0.0
	full_env.volumetric_fog_enabled = false
	full_env.ssao_enabled = false
	full_env.ssil_enabled = false
	full_env.ssr_enabled = false
	full_env.sdfgi_enabled = false

	clay_env = Environment.new()
	clay_env.background_mode = Environment.BG_COLOR
	clay_env.background_color = WorldBuilderScript.lin("#94978f")
	clay_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	clay_env.ambient_light_color = WorldBuilderScript.lin("#efeee7")
	clay_env.ambient_light_energy = 0.95
	clay_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	clay_env.tonemap_exposure = 1.05
	clay_env.tonemap_white = 1.35
	clay_env.fog_enabled = false
	clay_env.glow_enabled = false

	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = full_env
	add_child(world_env)

	clay_material = ShaderMaterial.new()
	clay_material.shader = load("res://shaders/clay.gdshader")
	clay_material.set_shader_parameter("clay_color", Color("#b6b3aa"))


func _build_sun() -> void:
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = sun_color.srgb_to_linear()
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.3
	sun.shadow_blur = 0.5
	sun.shadow_opacity = 1.0
	sun.light_angular_distance = 0.25
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 62.0
	sun.directional_shadow_blend_splits = false
	sun.shadow_caster_mask = 3 # 1=可见几何，2=只投影的叶隙面
	add_child(sun)

	fill = DirectionalLight3D.new()
	fill.name = "CoolFill"
	fill.light_color = WorldBuilderScript.lin("#9dbcda")
	fill.light_energy = 0.12
	fill.shadow_enabled = false
	fill.transform.basis = Basis.looking_at(Vector3(-0.55, 0.45, 0.70), Vector3.UP)
	add_child(fill)


func set_time_of_day(hours: float, update_ui := true) -> void:
	time_hours = clampf(hours, 8.0, 18.0)
	var t := (time_hours - 8.0) / 10.0
	var noon := sin(t * PI)
	var elev := deg_to_rad(lerpf(14.0, 57.0, noon))
	var az := deg_to_rad(lerpf(-85.0, -50.0, t))
	sun_dir = Vector3(cos(elev) * sin(az), sin(elev), cos(elev) * cos(az)).normalized()
	sun_color = Color("#ffc985").lerp(Color("#fff0cf"), noon * 0.78)
	_sun_energy_full = lerpf(1.62, 2.0, noon)
	if sun != null:
		sun.transform.basis = Basis.looking_at(-sun_dir, Vector3.UP)
		sun.light_color = sun_color.srgb_to_linear()
		sun.light_energy = _sun_energy_full if render_mode_full else 0.92
	if fill != null:
		fill.transform.basis = Basis.looking_at(Vector3(-sun_dir.x, 0.45, -sun_dir.z), Vector3.UP)
		fill.light_energy = 0.12 if render_mode_full else 0.0
	if full_env != null:
		var top := Color("#6f94b0").lerp(Color("#8fb1c6"), noon)
		var horizon := Color("#ffc07c").lerp(Color("#ffeecb"), noon * 0.75)
		var fog_col := Color("#f2d3a0").lerp(Color("#fff1d6"), noon * 0.50)
		full_env.fog_light_color = fog_col
		full_env.ambient_light_energy = lerpf(0.22, 0.28, noon)
		if sky_material != null:
			sky_material.set_shader_parameter("top_color", top)
			sky_material.set_shader_parameter("horizon_color", horizon)
			sky_material.set_shader_parameter("ground_color", Color("#434b35"))
			sky_material.set_shader_parameter("sun_dir", sun_dir)
			sky_material.set_shader_parameter("sun_color", sun_color)
			sky_material.set_shader_parameter("sun_amount", 0.45 + 0.20 * (1.0 - noon))
			sky_material.set_shader_parameter("haze_amount", 0.62)
	if world != null and world.water_material != null:
		world.water_material.set_shader_parameter("sun_dir", sun_dir)
		world.water_material.set_shader_parameter("sun_color", sun_color)
		world.water_material.set_shader_parameter("sky_top_color", Color("#2f5560").lerp(Color("#3d6b74"), noon))
		world.water_material.set_shader_parameter("sky_horizon_color", Color("#5a7f78").lerp(Color("#739b8e"), noon))
	if fx != null:
		fx.set_sun(sun_dir, sun_color)
	if update_ui and hud != null:
		hud.set_time(time_hours)


# ---------------------------------------------------------------- 模式 / 分层

func set_render_mode(full: bool, from_user := true) -> void:
	render_mode_full = full
	if world_env != null:
		world_env.environment = full_env if full else clay_env
	if sun != null:
		sun.shadow_enabled = full
		sun.light_energy = _sun_energy_full if full else 0.95
	if fill != null:
		fill.visible = full
	if world != null:
		world.set_clay(not full, clay_material)
	if post != null:
		post.visible = full
	if hud != null:
		hud.set_mode(full)
		hud.set_layers_enabled(full)
	_apply_layers()
	if from_user:
		print("MODE ", "FULL_RENDER" if full else "BASE_MESH")


func _apply_layers() -> void:
	var full := render_mode_full
	if world != null:
		if world.water != null:
			world.water.visible = full and bool(layer_state.get("water", true))
		if world.caustics != null:
			world.caustics.visible = full and bool(layer_state.get("water", true))
	if fx != null:
		if fx.fire_group != null:
			fx.fire_group.visible = full and bool(layer_state.get("fire", true))
		if fx.dust != null:
			fx.dust.visible = full and bool(layer_state.get("dust", true))
		if fx.beams != null:
			fx.beams.visible = full and bool(layer_state.get("beams", true))
		if fx.fog_cards != null:
			fx.fog_cards.visible = full and bool(layer_state.get("fog", true))
	if full_env != null:
		full_env.fog_enabled = full and bool(layer_state.get("fog", true))
	if post != null:
		post.set_dof(full and bool(layer_state.get("dof", true)))
		post.set_grade(full)


func set_layer(key: String, enabled: bool) -> void:
	layer_state[key] = enabled
	_apply_layers()
	if hud != null:
		hud.set_layers(layer_state)


func _on_layer_changed(key: String, enabled: bool) -> void:
	set_layer(key, enabled)


func _on_time_changed(value: float) -> void:
	set_time_of_day(value, false)


func demo_reset() -> void:
	reset_demo()


func reset_demo() -> void:
	layer_state = DEFAULT_LAYERS.duplicate()
	time_hours = DEFAULT_HOURS
	if rig != null:
		rig.reset(true)
	set_time_of_day(DEFAULT_HOURS, true)
	set_render_mode(true, false)
	if hud != null:
		hud.set_layers(layer_state)
		hud.set_hud_visible(true)
	_apply_layers()


# ---------------------------------------------------------------- Demo overlay / 工具 API

func _build_demo_overlay() -> void:
	_demo_font = SystemFont.new()
	_demo_font.font_names = PackedStringArray([
		"PingFang SC", "Hiragino Sans GB", "Microsoft YaHei",
		"Noto Sans CJK SC", "Noto Sans SC", "Helvetica Neue", "Arial"
	])
	demo_layer = CanvasLayer.new()
	demo_layer.name = "DemoOverlay"
	demo_layer.layer = 21
	add_child(demo_layer)
	demo_label = Label.new()
	demo_label.name = "DemoLabel"
	demo_label.position = Vector2(30, 24)
	demo_label.add_theme_font_override("font", _demo_font)
	demo_label.add_theme_font_size_override("font_size", 22)
	demo_label.add_theme_color_override("font_color", Color(0.97, 0.92, 0.80))
	demo_label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.04, 0.9))
	demo_label.add_theme_constant_override("outline_size", 6)
	demo_label.visible = false
	demo_layer.add_child(demo_label)


func demo_set_overlay(text: String, visible: bool) -> void:
	if demo_label != null:
		demo_label.text = text
		demo_label.visible = visible


func demo_set_hud_visible(value: bool) -> void:
	if hud != null:
		hud.set_hud_visible(value)


func demo_set_view(yaw: float, pitch: float, dist: float, focus: Vector3) -> void:
	if rig != null:
		rig.set_view(yaw, pitch, dist, focus, true)


func demo_set_mode(full: bool) -> void:
	set_render_mode(full, false)


func demo_set_layer(key: String, enabled: bool) -> void:
	set_layer(key, enabled)


func demo_set_layers_all(enabled: bool) -> void:
	for key in layer_state:
		layer_state[key] = enabled
	_apply_layers()
	if hud != null:
		hud.set_layers(layer_state)


func demo_set_time(hours: float) -> void:
	set_time_of_day(hours, true)


func demo_get_state() -> Dictionary:
	return {
		"full": render_mode_full,
		"mode_text": "FULL_RENDER" if render_mode_full else "BASE_MESH",
		"layers": layer_state.duplicate(),
		"time": time_hours,
		"sun_dir": sun_dir,
		"sun_color": sun_color,
		"water_visible": world.water.visible if world != null and world.water != null else false,
		"fire_visible": fx.fire_group.visible if fx != null and fx.fire_group != null else false,
		"dust_visible": fx.dust.visible if fx != null and fx.dust != null else false,
		"beams_visible": fx.beams.visible if fx != null and fx.beams != null else false,
		"fog_cards_visible": fx.fog_cards.visible if fx != null and fx.fog_cards != null else false,
		"fog_enabled": full_env.fog_enabled if full_env != null else false,
		"post_visible": post.visible if post != null else false,
		"sun_shadow": sun.shadow_enabled if sun != null else false,
		"camera": rig.state() if rig != null else {},
		"fps": _last_fps,
		"draws": _last_draws,
		"tris": _last_tris,
	}
