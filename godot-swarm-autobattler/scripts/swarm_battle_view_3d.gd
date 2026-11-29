class_name SwarmBattleView3D
extends Control

## T-20261126-033 3D battle view.
##
## The 2D SwarmBattleView stays the authority for simulation stepping (and is
## kept as the toggleable 2D renderer). This node mirrors the same battle arrays
## into a nested 3D SubViewport:
##   - 8 original low-poly archetypes (50-200 tris each), one MultiMesh3D per
##     archetype, per-instance team/gold/flash/attack via INSTANCE_CUSTOM.
##   - baked T-026 arena texture reused as the 3D deck albedo.
##   - central tide core + orbital rings, 4 gate portals, side pods, rails,
##     pylons, light cone + one mist layer, directional light with optional
##     shadows (auto-off above 1200 units).
##   - 3D VFX: one instanced particle pool + one instanced ring pool.
##
## No per-unit Node. No third-party 3D assets; meshes are built from primitives
## at runtime (original geometry).

const Cards = preload("res://scripts/swarm_cards.gd")
const Battle = preload("res://scripts/swarm_battle.gd")
const ThemeKit = preload("res://scripts/swarm_theme.gd")
const Art = preload("res://scripts/swarm_art.gd")

const UNIT_SHADER: Shader = preload("res://assets/shaders/unit_3d.gdshader")
const FLOOR_SHADER: Shader = preload("res://assets/shaders/arena_floor_3d.gdshader")
const BACKDROP_SHADER: Shader = preload("res://assets/shaders/backdrop_3d.gdshader")
const GLOW_SHADER: Shader = preload("res://assets/shaders/glow_3d.gdshader")
const FX_SHADER: Shader = preload("res://assets/shaders/fx_3d.gdshader")
const FOG_SHADER: Shader = preload("res://assets/shaders/fog_3d.gdshader")
const UNDERLAY_SHADER: Shader = preload("res://assets/shaders/underlay_3d.gdshader")

const WORLD_SCALE := 0.7
const FIELD_W := Battle.ARENA.x * WORLD_SCALE
const FIELD_D := Battle.ARENA.y * WORLD_SCALE
const HALF_W := FIELD_W * 0.5
const HALF_D := FIELD_D * 0.5

const C_SHELL := Color(0.90, 0.94, 0.98)
const C_DARK := Color(0.42, 0.47, 0.52)
const C_EDGE := Color(0.98, 0.99, 1.0)
const C_ACCENT := Color(1.0, 0.85, 0.40)

const ARCH_NAMES := ["skitter", "grub", "flyer", "ant", "ballista", "moth", "spider", "core"]
const ARCH_COUNT := 8
# Cards: spark_flea, rivet_grub, prism_gadfly, magwire_mantis, arc_ant,
#        spore_ballista, weave_moth, molten_weaver, crown_colossus, tideheart
# 8 families; mantis = tall skitter variant, colossus = huge grub variant.
const CARD_ARCH := [0, 1, 2, 0, 3, 4, 5, 6, 1, 7]
const CARD_SIZE := [0.90, 1.10, 0.95, 1.02, 0.95, 1.12, 1.04, 1.10, 1.45, 1.28]
const CARD_SX := [1.00, 1.05, 1.00, 0.92, 0.95, 1.03, 1.05, 1.06, 1.12, 1.00]
const CARD_SY := [1.00, 1.00, 1.00, 1.26, 1.00, 1.00, 1.04, 1.00, 1.30, 1.08]
const CARD_SZ := [1.00, 1.05, 1.00, 0.90, 0.95, 1.03, 1.00, 1.06, 1.10, 1.00]
const ARCH_HOVER := [0.0, 0.0, 2.6, 0.0, 0.0, 1.8, 0.0, 3.4]

const FX_PARTICLES_MAX := 640
const FX_RINGS_MAX := 128
const DEATH_TIME := 0.18
const ATTACK_TIME := 0.24
const SHADOW_UNIT_LIMIT := 0

const ALLY_COLOR := Color("#37e0c7")
const ENEMY_COLOR := Color("#ff6248")
const GOLD_COLOR := Color("#f0b45a")

var _src = null
var _battle = null
var _active := true

var _viewport: SubViewport
var _tex: TextureRect
var _world: Node3D
var _camera: Camera3D
var _sun: DirectionalLight3D
var _core_light: OmniLight3D
var _side_lights: Array[OmniLight3D] = []

var _unit_mm: Array[MultiMesh] = []
var _unit_mmi: Array[MultiMeshInstance3D] = []
var _unit_mats: Array[ShaderMaterial] = []
var _unit_lists: Array = []
var _unit_buffers: Array = []

var _n := 0
var _base_scale := 1.0
var _display_scale := PackedFloat32Array()
var _team := PackedByteArray()
var _gold := PackedByteArray()
var _phase := PackedFloat32Array()
var _flash := PackedFloat32Array()
var _atk_t := PackedFloat32Array()
var _death_t := PackedFloat32Array()
var _spawn_t := PackedFloat32Array()
var _prev_cd := PackedFloat32Array()
var _prev_hp := PackedFloat32Array()
var _hidden := PackedByteArray()
var _codes := PackedFloat32Array()
var _card_g := PackedByteArray()
var _anim_clock := 0.0
var _anim_accum := 0.0
var _victory_fired := false

var _particles: Array = []
var _particle_cursor := 0
var _particle_buffer := PackedFloat32Array()
var _particle_mm: MultiMesh
var _particle_mmi: MultiMeshInstance3D
var _particle_active := 0
var _rings: Array = []
var _ring_cursor := 0
var _ring_buffer := PackedFloat32Array()
var _ring_mm: MultiMesh
var _ring_mmi: MultiMeshInstance3D
var _ring_active := 0
var _fx_dirty := false

var _core_ring_a: MeshInstance3D
var _core_ring_b: MeshInstance3D
var _satellites: Array[MeshInstance3D] = []
var _mist: MeshInstance3D

var _render_scale := 1.0
var _shadows_manual := false
var _shadows_manual_on := false
var _shadows_on := false

var _update_ms_sum := 0.0
var _update_frames := 0
var _last_update_ms := 0.0
var _last_fx_active := 0
var _fx_budget := 0
var _state_interval := 0.05


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_viewport()
	_build_world()
	_build_units()
	_build_fx()
	_apply_lighting()
	get_viewport().size_changed.connect(_sync_viewport_size)
	_sync_viewport_size()
	set_process(true)


func bind(src) -> void:
	_src = src


func set_active(enabled: bool) -> void:
	var was_active := _active
	_active = enabled
	visible = enabled
	set_process(enabled)
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if enabled else SubViewport.UPDATE_DISABLED
	if enabled:
		_sync_viewport_size()
		var same: bool = _battle != null and _src != null and _battle == _src.battle
		_sync_battle()
		if _battle != null and not was_active and same:
			# Switching back from the 2D view mid-battle: rebuild transient
			# state instead of replaying every hit/death that happened while
			# the 3D view was disabled.
			_resync_state()
		_update_view(0.0)


func _resync_state() -> void:
	var b = _battle
	if b == null:
		return
	_anim_accum = 0.0
	for a in ARCH_COUNT:
		var list: Array = _unit_lists[a]
		if list.is_empty():
			continue
		var buf: PackedFloat32Array = _unit_buffers[a]
		for k in list.size():
			var i: int = list[k]
			var off := k * 16
			if int(b.alive[i]) == 0:
				_hidden[i] = 1
				_death_t[i] = DEATH_TIME
				_write_xform(buf, off, Vector3(0, -200, 0), 0.0, 1.0, 1.0, 1.0)
			else:
				_hidden[i] = 0
				_death_t[i] = -1.0
				_spawn_t[i] = 1.0
				_flash[i] = 0.0
				_atk_t[i] = -1.0
				_prev_hp[i] = float(b.hp[i])
				_prev_cd[i] = float(b.cooldown[i])
				var ci := _card_g[i]
				var sc := _display_scale[i]
				_write_xform(buf, off, _world_pos(b.pos[i]), _yaw_for(i),
					sc * CARD_SX[ci], sc * CARD_SY[ci], sc * CARD_SZ[ci])
			buf[off + 12] = _phase[i]
			buf[off + 13] = 0.0
			buf[off + 14] = 0.0
			buf[off + 15] = _codes[i]
		_unit_mm[a].buffer = buf
	_victory_fired = bool(b.finished)
	_clear_fx()
	_particle_state_reset()


func is_active() -> bool:
	return _active


func _sync_viewport_size() -> void:
	if _viewport == null:
		return
	var vis := get_viewport().get_visible_rect().size
	var w := maxi(320, int(vis.x * _render_scale))
	var h := maxi(180, int(vis.y * _render_scale))
	if _viewport.size != Vector2i(w, h):
		_viewport.size = Vector2i(w, h)


func _build_viewport() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "Battle3DViewport"
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_viewport.transparent_bg = false
	_viewport.msaa_3d = Viewport.MSAA_DISABLED
	_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	_viewport.use_debanding = false
	add_child(_viewport)
	_tex = TextureRect.new()
	_tex.name = "Battle3DTexture"
	_tex.texture = _viewport.get_texture()
	_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tex)


func _build_world() -> void:
	_world = Node3D.new()
	_world.name = "World"
	_viewport.add_child(_world)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.006, 0.014, 0.022)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.10, 0.20, 0.24)
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_world.add_child(we)

	_camera = Camera3D.new()
	_camera.name = "Camera3D"
	_camera.fov = 34.0
	_camera.near = 2.0
	_camera.far = 3000.0
	_camera.look_at_from_position(Vector3(0, 600, 540), Vector3(0, -8, 0), Vector3.UP)
	_camera.current = true
	_world.add_child(_camera)

	_sun = DirectionalLight3D.new()
	_sun.name = "Sun"
	_sun.rotation_degrees = Vector3(-52, -30, 0)
	_sun.light_color = Color(0.82, 0.92, 1.0)
	_sun.light_energy = 0.85
	_sun.shadow_enabled = false
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 1100.0
	_sun.shadow_bias = 0.06
	_sun.shadow_normal_bias = 1.2
	_sun.directional_shadow_fade_start = 0.85
	_world.add_child(_sun)

	# Units are unshaded (fake normal shading); the only lit surfaces are the
	# deck, core and gate trims. One directional light keeps the GL Compatibility
	# per-pixel light loop cheap on Intel HD 6000.

	_build_environment()


func _std_mat(albedo: Color, emission: Color, energy: float, unshaded: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = 0.72
	m.metallic = 0.25
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if emission != Color(0, 0, 0, 1):
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m


func _glow_mat(color: Color, axis: float = 0.0, falloff: float = 2.2) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GLOW_SHADER
	m.set_shader_parameter("glow_color", color)
	m.set_shader_parameter("axis", axis)
	m.set_shader_parameter("falloff", falloff)
	return m


func _mesh_node(mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO,
		shadow: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(mi)
	return mi


func _build_environment() -> void:
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = FLOOR_SHADER
	floor_mat.set_shader_parameter("arena_tex", Art.ARENA)
	floor_mat.set_shader_parameter("fog_color", Color(0.012, 0.03, 0.05))
	var plane := PlaneMesh.new()
	plane.size = Vector2(FIELD_W, FIELD_D)
	floor_mat.set_shader_parameter("emission_boost", 0.55)
	_mesh_node(plane, floor_mat, Vector3(0, 0, 0))

	var under := PlaneMesh.new()
	under.size = Vector2(2400, 1200)
	var under_mat := ShaderMaterial.new()
	under_mat.shader = UNDERLAY_SHADER
	_mesh_node(under, under_mat, Vector3(0, -1.4, 0))

	var back_mat := ShaderMaterial.new()
	back_mat.shader = BACKDROP_SHADER
	var back := QuadMesh.new()
	back.size = Vector2(2600, 1300)
	_mesh_node(back, back_mat, Vector3(0, 260, -560))

	# --- central tide core + orbital rings + satellites ---------------------
	var core_mat := _std_mat(Color(0.03, 0.14, 0.15), Color(0.32, 1.0, 0.90), 2.8)
	var sphere := SphereMesh.new()
	sphere.radius = 15.0
	sphere.height = 30.0
	sphere.radial_segments = 16
	sphere.rings = 8
	_mesh_node(sphere, _std_mat(Color(0.04, 0.25, 0.24), Color(0.18, 0.95, 0.82), 1.25),
		Vector3(0, 58, 0))
	var halo := QuadMesh.new()
	halo.size = Vector2(150, 150)
	_mesh_node(halo, _glow_mat(Color(0.30, 1.0, 0.86, 0.55), 0.0, 2.6), Vector3(0, 58, -20))

	var torus_a := TorusMesh.new()
	torus_a.inner_radius = 30.0
	torus_a.outer_radius = 33.5
	torus_a.rings = 16
	torus_a.ring_segments = 12
	_core_ring_a = _mesh_node(torus_a, _std_mat(Color(0.08, 0.22, 0.24), Color(0.32, 1.0, 0.90), 1.2),
		Vector3(0, 58, 0), Vector3(64, 0, 14))
	var torus_b := TorusMesh.new()
	torus_b.inner_radius = 42.0
	torus_b.outer_radius = 44.5
	torus_b.rings = 16
	torus_b.ring_segments = 12
	_core_ring_b = _mesh_node(torus_b, _std_mat(Color(0.10, 0.12, 0.15), Color(0.55, 0.85, 0.95), 0.9),
		Vector3(0, 58, 0), Vector3(-38, 24, 0))

	var sat_mat := _glow_mat(Color(0.95, 0.78, 0.42, 0.9), 0.0, 1.8)
	for i in 3:
		var s := SphereMesh.new()
		s.radius = 2.4
		s.height = 4.8
		s.radial_segments = 8
		s.rings = 4
		_satellites.append(_mesh_node(s, sat_mat, Vector3(44, 58, 0), Vector3.ZERO))

	var cone := CylinderMesh.new()
	cone.top_radius = 5.0
	cone.bottom_radius = 92.0
	cone.height = 120.0
	cone.radial_segments = 24
	_mesh_node(cone, _glow_mat(Color(0.20, 0.85, 0.80, 0.07), 1.0, 2.4), Vector3(0, 2, 0))

	# --- gates: 2 per side, matching the baked gate positions ---------------
	var gate_zs := [(70.0 - 190.0) * WORLD_SCALE, (240.0 - 190.0) * WORLD_SCALE]
	for s in 2:
		for gz in gate_zs:
			var gx := -HALF_W + 38.0 if s == 0 else HALF_W - 38.0
			var gate_torus := TorusMesh.new()
			gate_torus.inner_radius = 26.0
			gate_torus.outer_radius = 34.0
			gate_torus.rings = 24
			gate_torus.ring_segments = 8
			_mesh_node(gate_torus, _std_mat(Color(0.06, 0.16, 0.18),
				ALLY_COLOR if s == 0 else ENEMY_COLOR, 0.85), Vector3(gx, 34, gz), Vector3(0, 0, 90))
			var disc := QuadMesh.new()
			disc.size = Vector2(72, 108)
			_mesh_node(disc, _glow_mat(
				Color(ALLY_COLOR.r, ALLY_COLOR.g, ALLY_COLOR.b, 0.78) if s == 0
				else Color(ENEMY_COLOR.r, ENEMY_COLOR.g, ENEMY_COLOR.b, 0.72),
				0.0, 1.3), Vector3(gx + (14.0 if s == 0 else -14.0), 36, gz + 22))

	# --- side pods (capsules) ------------------------------------------------
	for s in 2:
		var px := -HALF_W - 72.0 if s == 0 else HALF_W + 72.0
		var cap := CapsuleMesh.new()
		cap.radius = 16.0
		cap.height = 76.0
		cap.radial_segments = 12
		cap.rings = 4
		_mesh_node(cap, _std_mat(Color(0.035, 0.07, 0.09), Color(0, 0, 0), 0.0),
			Vector3(px, 40, 0))
		var band := TorusMesh.new()
		band.inner_radius = 15.0
		band.outer_radius = 18.0
		band.rings = 6
		band.ring_segments = 24
		_mesh_node(band, _std_mat(Color(0.06, 0.14, 0.16),
			ALLY_COLOR if s == 0 else ENEMY_COLOR, 1.1), Vector3(px, 58, 0), Vector3(0, 0, 90))

	# --- rails + pylons ------------------------------------------------------
	var rail_mat := _std_mat(Color(0.05, 0.13, 0.15), Color(0.22, 0.72, 0.72), 0.8)
	for rz in [-1.0, 1.0]:
		var rail := BoxMesh.new()
		rail.size = Vector3(FIELD_W + 70, 1.4, 2.4)
		_mesh_node(rail, rail_mat, Vector3(0, 1.2, rz * (HALF_D + 5.0)))
	var pylon_mat := _std_mat(Color(0.035, 0.06, 0.075), Color(0.10, 0.25, 0.28), 0.35)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var py := BoxMesh.new()
			py.size = Vector3(13, 86, 13)
			_mesh_node(py, pylon_mat,
				Vector3(sx * (HALF_W + 34.0), 43, sz * (HALF_D + 35.0)), Vector3.ZERO, true)

	# --- fog / mist ----------------------------------------------------------
	var mist_mat := ShaderMaterial.new()
	mist_mat.shader = FOG_SHADER
	mist_mat.set_shader_parameter("fog_tex", Art.FOG_A)
	mist_mat.set_shader_parameter("tint", Color(0.20, 0.55, 0.62, 0.10))
	var mist_plane := PlaneMesh.new()
	mist_plane.size = Vector2(1500, 900)
	_mist = _mesh_node(mist_plane, mist_mat, Vector3(0, 7, 0))


func _apply_lighting() -> void:
	var shadows := _shadows_manual_on if _shadows_manual else (_n <= SHADOW_UNIT_LIMIT)
	_shadows_on = shadows
	if _sun != null:
		_sun.shadow_enabled = shadows
	if _mist != null:
		_mist.visible = _n <= 800


func set_shadows_manual(on: bool) -> void:
	_shadows_manual = true
	_shadows_manual_on = on
	_apply_lighting()


func clear_shadows_manual() -> void:
	_shadows_manual = false
	_apply_lighting()


func shadows_enabled() -> bool:
	return _shadows_on


func stats() -> Dictionary:
	var counts: Array[int] = []
	for a in ARCH_COUNT:
		counts.append(_unit_lists[a].size() if a < _unit_lists.size() else 0)
	return {
		"mode": "3d",
		"units": _n,
		"unit_multimeshes": _unit_mmi.size(),
		"arch_counts": counts,
		"fx_active": _last_fx_active,
		"particle_active": _particle_active,
		"ring_active": _ring_active,
		"shadows": _shadows_on,
		"shadow_manual": _shadows_manual,
		"update_ms_avg": _update_ms_sum / maxf(1.0, float(_update_frames)),
		"materials": _count_materials(_world),
		"lights": 1,
		"nodes": _count_nodes(_world),
		"viewport": "%dx%d" % [_viewport.size.x, _viewport.size.y] if _viewport != null else "0x0",
	}


func _count_materials(n: Node) -> int:
	var seen := {}
	_collect_materials(n, seen)
	return seen.size()


func _collect_materials(n: Node, seen: Dictionary) -> void:
	if n is GeometryInstance3D:
		var gi := n as GeometryInstance3D
		if gi.material_override != null:
			seen[gi.material_override.get_instance_id()] = true
	for c in n.get_children():
		_collect_materials(c, seen)


func _count_nodes(n: Node) -> int:
	var c := 1
	for ch in n.get_children():
		c += _count_nodes(ch)
	return c


# ---------------------------------------------------------------- unit meshes

func _build_units() -> void:
	for a in ARCH_COUNT:
		var mat := ShaderMaterial.new()
		mat.shader = UNIT_SHADER
		mat.set_shader_parameter("ally_color", ALLY_COLOR)
		mat.set_shader_parameter("enemy_color", ENEMY_COLOR)
		mat.set_shader_parameter("gold_color", GOLD_COLOR)
		mat.set_shader_parameter("fog_color", Color(0.012, 0.030, 0.050))
		mat.set_shader_parameter("hover", ARCH_HOVER[a])
		_unit_mats.append(mat)

		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = false
		mm.use_custom_data = true
		mm.mesh = _build_arch_mesh(a)
		mm.custom_aabb = AABB(Vector3(-1100, -80, -700), Vector3(2200, 320, 1400))
		mm.instance_count = 0
		_unit_mm.append(mm)

		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Units_" + ARCH_NAMES[a]
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mmi.extra_cull_margin = 48.0
		mmi.visible = false
		_world.add_child(mmi)
		_unit_mmi.append(mmi)
		_unit_lists.append([])
		_unit_buffers.append(PackedFloat32Array())


func _build_arch_mesh(a: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match a:
		0:
			_arch_skitter(st)
		1:
			_arch_grub(st)
		2:
			_arch_flyer(st)
		3:
			_arch_ant(st)
		4:
			_arch_ballista(st)
		5:
			_arch_moth(st)
		6:
			_arch_spider(st)
		_:
			_arch_core(st)
	st.generate_normals()
	return st.commit()


func _v(st: SurfaceTool, p: Vector3, c: Color) -> void:
	# Spatial shaders receive the MultiMesh instance color via COLOR, not the
	# mesh vertex colour (verified on GL Compatibility). Encode the material
	# part in UV.x instead: 0 shell, 1 dark, 2 warm accent, 3 edge/trim.
	var part := 0.0
	if c == C_DARK:
		part = 1.0
	elif c == C_ACCENT:
		part = 2.0
	elif c == C_EDGE:
		part = 3.0
	st.set_color(c)
	st.set_uv(Vector2(part, 0.0))
	st.add_vertex(p)


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	_v(st, a, col)
	_v(st, b, col)
	_v(st, c, col)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_tri(st, a, b, c, col)
	_tri(st, a, c, d, col)


func _m_box(st: SurfaceTool, center: Vector3, size: Vector3, col: Color, basis: Basis = Basis()) -> void:
	var h := size * 0.5
	var xf := Transform3D(basis, center)
	var p := [
		xf * Vector3(-h.x, -h.y, -h.z), xf * Vector3(h.x, -h.y, -h.z),
		xf * Vector3(h.x, -h.y, h.z), xf * Vector3(-h.x, -h.y, h.z),
		xf * Vector3(-h.x, h.y, -h.z), xf * Vector3(h.x, h.y, -h.z),
		xf * Vector3(h.x, h.y, h.z), xf * Vector3(-h.x, h.y, h.z),
	]
	# +X, -X, +Y, -Y, +Z, -Z (outward winding)
	_quad(st, p[1], p[5], p[6], p[2], col)
	_quad(st, p[0], p[3], p[7], p[4], col)
	_quad(st, p[3], p[2], p[6], p[7], col)
	_quad(st, p[0], p[4], p[5], p[1], col)
	_quad(st, p[2], p[1], p[0], p[3], col)
	_quad(st, p[4], p[7], p[6], p[5], col)


func _m_octa(st: SurfaceTool, center: Vector3, radius: float, col: Color,
		scale: Vector3 = Vector3.ONE, basis: Basis = Basis()) -> void:
	var xf := Transform3D(basis.scaled(scale), center)
	var top := xf * Vector3(0, radius, 0)
	var bottom := xf * Vector3(0, -radius, 0)
	var xp := xf * Vector3(radius, 0, 0)
	var xn := xf * Vector3(-radius, 0, 0)
	var zp := xf * Vector3(0, 0, radius)
	var zn := xf * Vector3(0, 0, -radius)
	_tri(st, top, zp, xp, col)
	_tri(st, top, xp, zn, col)
	_tri(st, top, zn, xn, col)
	_tri(st, top, xn, zp, col)
	_tri(st, bottom, xp, zp, col)
	_tri(st, bottom, zn, xp, col)
	_tri(st, bottom, xn, zn, col)
	_tri(st, bottom, zp, xn, col)


func _m_cyl(st: SurfaceTool, center: Vector3, radius: float, height: float,
		segments: int, col: Color, basis: Basis = Basis()) -> void:
	var xf := Transform3D(basis, center)
	var h := height * 0.5
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var r0 := Vector3(cos(a0) * radius, -h, sin(a0) * radius)
		var r1 := Vector3(cos(a1) * radius, -h, sin(a1) * radius)
		var t0 := Vector3(r0.x, h, r0.z)
		var t1 := Vector3(r1.x, h, r1.z)
		_quad(st, xf * r0, xf * t0, xf * t1, xf * r1, col)
		_tri(st, xf * Vector3(0, h, 0), xf * t1, xf * t0, col)
		_tri(st, xf * Vector3(0, -h, 0), xf * r0, xf * r1, col)


func _m_cone(st: SurfaceTool, center: Vector3, r_bottom: float, r_top: float,
		height: float, segments: int, col: Color, basis: Basis = Basis()) -> void:
	var xf := Transform3D(basis, center)
	var h := height * 0.5
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var b0 := Vector3(cos(a0) * r_bottom, -h, sin(a0) * r_bottom)
		var b1 := Vector3(cos(a1) * r_bottom, -h, sin(a1) * r_bottom)
		var t0 := Vector3(cos(a0) * r_top, h, sin(a0) * r_top)
		var t1 := Vector3(cos(a1) * r_top, h, sin(a1) * r_top)
		_quad(st, xf * b0, xf * t0, xf * t1, xf * b1, col)
		_tri(st, xf * Vector3(0, -h, 0), xf * b0, xf * b1, col)


func _m_ring(st: SurfaceTool, center: Vector3, inner: float, outer: float,
		segments: int, col: Color, basis: Basis = Basis()) -> void:
	var xf := Transform3D(basis, center)
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var i0 := Vector3(cos(a0) * inner, 0, sin(a0) * inner)
		var i1 := Vector3(cos(a1) * inner, 0, sin(a1) * inner)
		var o0 := Vector3(cos(a0) * outer, 0, sin(a0) * outer)
		var o1 := Vector3(cos(a1) * outer, 0, sin(a1) * outer)
		_quad(st, xf * i0, xf * i1, xf * o1, xf * o0, col)


func _m_sphere(st: SurfaceTool, center: Vector3, radius: float, rings: int,
		segments: int, col: Color, basis: Basis = Basis()) -> void:
	var xf := Transform3D(basis, center)
	for r in rings:
		var lat0 := PI * float(r) / float(rings)
		var lat1 := PI * float(r + 1) / float(rings)
		for s in segments:
			var lon0 := TAU * float(s) / float(segments)
			var lon1 := TAU * float(s + 1) / float(segments)
			var p00 := _sph(lat0, lon0, radius)
			var p01 := _sph(lat0, lon1, radius)
			var p11 := _sph(lat1, lon1, radius)
			var p10 := _sph(lat1, lon0, radius)
			_quad(st, xf * p00, xf * p01, xf * p11, xf * p10, col)


func _sph(lat: float, lon: float, radius: float) -> Vector3:
	return Vector3(sin(lat) * cos(lon), cos(lat), sin(lat) * sin(lon)) * radius


func _arch_skitter(st: SurfaceTool) -> void:
	_m_box(st, Vector3(0, 3.0, 0), Vector3(6.4, 2.4, 3.2), C_SHELL)
	_m_box(st, Vector3(3.4, 3.4, 0), Vector3(2.6, 2.0, 2.4), C_DARK)
	_m_octa(st, Vector3(4.7, 3.5, 0.75), 0.55, C_ACCENT)
	_m_octa(st, Vector3(4.7, 3.5, -0.75), 0.55, C_ACCENT)
	_m_box(st, Vector3(5.7, 4.4, 0.9), Vector3(2.6, 0.22, 0.22), C_EDGE, Basis(Vector3.BACK, 0.35))
	_m_box(st, Vector3(5.7, 4.4, -0.9), Vector3(2.6, 0.22, 0.22), C_EDGE, Basis(Vector3.BACK, -0.35))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_m_box(st, Vector3(sx * 1.8, 1.1, sz * 1.8), Vector3(0.42, 2.2, 0.42),
				C_DARK, Basis(Vector3.RIGHT, sz * 0.35))
	_m_box(st, Vector3(3.4, 2.2, 1.55), Vector3(3.0, 0.18, 0.5), C_EDGE,
		Basis(Vector3.BACK, -0.18))
	_m_box(st, Vector3(3.4, 2.2, -1.55), Vector3(3.0, 0.18, 0.5), C_EDGE,
		Basis(Vector3.BACK, 0.18))


func _arch_grub(st: SurfaceTool) -> void:
	_m_box(st, Vector3(0, 3.1, 0), Vector3(8.0, 4.0, 5.0), C_SHELL)
	_m_box(st, Vector3(0, 1.2, 0), Vector3(7.2, 1.4, 4.4), C_DARK)
	_m_box(st, Vector3(4.6, 2.0, 0), Vector3(2.2, 2.0, 3.0), C_DARK)
	_m_octa(st, Vector3(4.6, 3.2, 0.9), 0.55, C_ACCENT)
	_m_octa(st, Vector3(4.6, 3.2, -0.9), 0.55, C_ACCENT)
	_m_octa(st, Vector3(-1.8, 5.4, 0), 0.85, C_ACCENT)
	_m_octa(st, Vector3(0.4, 5.6, 1.1), 0.7, C_DARK)
	_m_octa(st, Vector3(0.4, 5.6, -1.1), 0.7, C_DARK)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_m_box(st, Vector3(sx * 2.3, 1.0, sz * 2.7), Vector3(0.6, 2.0, 0.6),
				C_DARK, Basis(Vector3.RIGHT, sz * 0.32))


func _arch_flyer(st: SurfaceTool) -> void:
	_m_box(st, Vector3(0, 5.0, 0), Vector3(5.8, 1.6, 1.6), C_SHELL)
	_m_octa(st, Vector3(3.5, 5.0, 0), 1.0, C_DARK)
	_m_octa(st, Vector3(4.1, 5.2, 0.6), 0.38, C_ACCENT)
	_m_octa(st, Vector3(4.1, 5.2, -0.6), 0.38, C_ACCENT)
	for sz in [-1.0, 1.0]:
		_m_box(st, Vector3(-0.5, 6.2, sz * 2.6), Vector3(4.2, 0.12, 3.6), C_EDGE,
			Basis(Vector3.RIGHT, sz * 0.30))
		_m_box(st, Vector3(0.8, 5.6, sz * 2.1), Vector3(3.0, 0.10, 2.4), C_SHELL,
			Basis(Vector3.RIGHT, sz * 0.48))
	_m_cone(st, Vector3(-3.7, 5.0, 0), 0.55, 0.05, 2.6, 6, C_ACCENT, Basis(Vector3.BACK, PI * 0.5))


func _arch_ant(st: SurfaceTool) -> void:
	_m_box(st, Vector3(-1.6, 4.3, 0), Vector3(3.6, 2.6, 2.6), C_SHELL)
	_m_box(st, Vector3(1.4, 4.4, 0), Vector3(2.0, 2.0, 2.0), C_DARK)
	_m_box(st, Vector3(3.2, 4.8, 0), Vector3(1.8, 1.8, 1.8), C_SHELL)
	_m_octa(st, Vector3(3.8, 5.1, 0.5), 0.34, C_ACCENT)
	_m_octa(st, Vector3(3.8, 5.1, -0.5), 0.34, C_ACCENT)
	for lx in [-1.8, 0.4, 2.4]:
		for sz in [-1.0, 1.0]:
			_m_box(st, Vector3(lx, 2.2, sz * 1.25), Vector3(0.28, 2.8, 0.28),
				C_DARK, Basis(Vector3.RIGHT, sz * 0.38))
	_m_ring(st, Vector3(0, 6.3, 0), 0.85, 1.35, 12, C_ACCENT)


func _arch_ballista(st: SurfaceTool) -> void:
	_m_box(st, Vector3(0, 1.2, 0), Vector3(6.0, 1.8, 4.6), C_DARK)
	_m_cyl(st, Vector3(0, 4.8, 0), 1.9, 5.4, 8, C_SHELL)
	_m_cyl(st, Vector3(3.9, 5.2, 0), 0.8, 5.0, 6, C_DARK, Basis(Vector3.BACK, PI * 0.5))
	_m_ring(st, Vector3(6.5, 5.2, 0), 0.8, 1.3, 12, C_ACCENT, Basis(Vector3.BACK, PI * 0.5))
	_m_box(st, Vector3(-2.1, 3.0, 1.2), Vector3(0.5, 3.4, 0.5), C_DARK,
		Basis(Vector3.RIGHT, 0.25))
	_m_box(st, Vector3(-2.1, 3.0, -1.2), Vector3(0.5, 3.4, 0.5), C_DARK,
		Basis(Vector3.RIGHT, -0.25))
	_m_octa(st, Vector3(0, 7.9, 0), 0.55, C_ACCENT)


func _arch_moth(st: SurfaceTool) -> void:
	_m_box(st, Vector3(0, 4.4, 0), Vector3(3.6, 2.2, 1.8), C_SHELL)
	_m_octa(st, Vector3(2.2, 4.7, 0), 0.9, C_DARK)
	_m_octa(st, Vector3(2.7, 4.9, 0.5), 0.32, C_ACCENT)
	_m_octa(st, Vector3(2.7, 4.9, -0.5), 0.32, C_ACCENT)
	for sz in [-1.0, 1.0]:
		_m_box(st, Vector3(-0.4, 5.3, sz * 3.1), Vector3(3.8, 0.10, 5.4), C_EDGE,
			Basis(Vector3.RIGHT, sz * 0.28))
		_m_box(st, Vector3(1.0, 4.8, sz * 2.2), Vector3(2.6, 0.10, 3.2), C_SHELL,
			Basis(Vector3.RIGHT, sz * 0.42))
		_m_box(st, Vector3(2.9, 5.7, sz * 0.45), Vector3(1.7, 0.16, 0.16), C_EDGE,
			Basis(Vector3.BACK, sz * 0.15))
	_m_octa(st, Vector3(0, 6.2, 0), 0.95, C_ACCENT)


func _arch_spider(st: SurfaceTool) -> void:
	_m_sphere(st, Vector3(-1.8, 3.8, 0), 2.4, 5, 8, C_SHELL)
	_m_box(st, Vector3(1.6, 3.4, 0), Vector3(2.2, 2.2, 2.2), C_DARK)
	_m_octa(st, Vector3(2.4, 3.8, 0.6), 0.34, C_ACCENT)
	_m_octa(st, Vector3(2.4, 3.8, -0.6), 0.34, C_ACCENT)
	for lx in [-1.4, 0.4, 2.0]:
		for sz in [-1.0, 1.0]:
			_m_box(st, Vector3(lx, 1.3, sz * 2.3), Vector3(0.36, 2.7, 0.36),
				C_DARK, Basis(Vector3.RIGHT, sz * 0.48))
	_m_octa(st, Vector3(-2.2, 5.6, 0), 0.5, C_ACCENT)
	_m_octa(st, Vector3(-0.8, 5.9, 0.9), 0.38, C_ACCENT)
	_m_octa(st, Vector3(-3.4, 5.2, -0.6), 0.34, C_ACCENT)


func _arch_core(st: SurfaceTool) -> void:
	_m_sphere(st, Vector3(0, 7.2, 0), 2.3, 6, 10, C_ACCENT)
	_m_ring(st, Vector3(0, 7.2, 0), 3.2, 3.7, 16, C_EDGE)
	_m_ring(st, Vector3(0, 7.2, 0), 4.1, 4.5, 16, C_DARK, Basis(Vector3.BACK, 0.7))
	for i in 3:
		var ang := TAU * float(i) / 3.0
		_m_octa(st, Vector3(cos(ang) * 4.3, 7.2, sin(ang) * 4.3), 0.62, C_ACCENT)
	_m_cyl(st, Vector3(0, 1.0, 0), 1.6, 2.0, 8, C_DARK)


# --------------------------------------------------------------- battle sync

func _sync_battle() -> void:
	var b = _src.battle if _src != null else null
	if b == _battle:
		return
	_battle = b
	_victory_fired = false
	_anim_clock = 0.0
	_reset_units()
	if b == null:
		return
	_n = b.pos.size()
	_base_scale = clampf(1.45 - float(_n) / 6500.0, 0.95, 1.45)
	_state_interval = 0.05 if _n <= 1500 else 0.10
	var spawn_done: bool = b.time >= 0.2 or bool(_src.is_preview)
	for a in ARCH_COUNT:
		_unit_lists[a] = []
	_display_scale.resize(_n)
	_team.resize(_n)
	_gold.resize(_n)
	_phase.resize(_n)
	_flash.resize(_n)
	_atk_t.resize(_n)
	_death_t.resize(_n)
	_spawn_t.resize(_n)
	_prev_cd.resize(_n)
	_prev_hp.resize(_n)
	_hidden.resize(_n)
	_codes.resize(_n)
	_card_g.resize(_n)
	_hidden.fill(0)
	for i in _n:
		var s := int(b.team[i])
		var ci_local := int(b.card_idx[i])
		var id := ""
		var side_list: Array = b.side_cards[s]
		if ci_local >= 0 and ci_local < side_list.size():
			id = String(side_list[ci_local].get("id", ""))
		var cg := Art.card_index(id)
		_card_g[i] = cg
		var arch := int(CARD_ARCH[cg]) if cg >= 0 and cg < CARD_ARCH.size() else 0
		_unit_lists[arch].append(i)
		var gold := int(b.star[i]) >= 2
		var tier := 1
		if cg >= 0 and cg < Cards.CARD_LIST.size():
			tier = int(Cards.CARD_LIST[cg]["tier"])
		var code := float(s + (2 if gold else 0) + tier * 4)
		_team[i] = s
		_gold[i] = 1 if gold else 0
		_phase[i] = fmod(float(i) * 0.6180339 + 0.17, 1.0)
		_flash[i] = 0.0
		_atk_t[i] = -1.0
		_spawn_t[i] = 1.0 if spawn_done else 0.0
		_prev_cd[i] = b.cooldown[i]
		_prev_hp[i] = b.hp[i]
		_codes[i] = code
		_display_scale[i] = _base_scale * clampf(float(b.size_mul[i]), 0.84, 1.30) \
			* CARD_SIZE[cg] * (1.04 if gold else 1.0)
		if int(b.alive[i]) == 0:
			_death_t[i] = DEATH_TIME
			_hidden[i] = 1
		else:
			_death_t[i] = -1.0
	for a in ARCH_COUNT:
		var list: Array = _unit_lists[a]
		var mm: MultiMesh = _unit_mm[a]
		mm.instance_count = list.size()
		var buf := PackedFloat32Array()
		buf.resize(list.size() * 16)
		_unit_buffers[a] = buf
		_unit_mmi[a].visible = list.size() > 0
		for k in list.size():
			var i: int = list[k]
			_write_unit_initial(a, k, i, buf)
		mm.buffer = buf
	_apply_lighting()
	_spawn_gate_fx()
	_update_view(0.0)


func _reset_units() -> void:
	_n = 0
	for a in ARCH_COUNT:
		if a < _unit_mm.size():
			_unit_mm[a].instance_count = 0
			_unit_mmi[a].visible = false
		if a < _unit_lists.size():
			_unit_lists[a] = []
		if a < _unit_buffers.size():
			_unit_buffers[a] = PackedFloat32Array()
	_clear_fx()
	_particle_state_reset()


func _particle_state_reset() -> void:
	_particle_active = 0
	_ring_active = 0
	_last_fx_active = 0


func _write_unit_initial(a: int, k: int, i: int, buf: PackedFloat32Array) -> void:
	var b = _battle
	var off := k * 16
	var ci := _card_g[i]
	var code := _codes[i]
	if _hidden[i] == 1:
		_write_xform(buf, off, Vector3(0, -200, 0), 0.0, 1.0, 1.0, 1.0)
		buf[off + 12] = _phase[i]
		buf[off + 13] = 0.0
		buf[off + 14] = 0.0
		buf[off + 15] = code
		return
	var p: Vector2 = b.pos[i]
	var scl: float = _display_scale[i] * (0.0 if _spawn_t[i] < 0.01 else 1.0)
	var sx: float = scl * CARD_SX[ci]
	var sy: float = scl * CARD_SY[ci]
	var sz: float = scl * CARD_SZ[ci]
	var yaw := 0.0 if int(b.team[i]) == 0 else PI
	_write_xform(buf, off, _world_pos(p), yaw, sx, sy, sz)
	buf[off + 12] = _phase[i]
	buf[off + 13] = 0.0
	buf[off + 14] = 0.0
	buf[off + 15] = code


func _world_pos(p: Vector2) -> Vector3:
	return Vector3((p.x - Battle.ARENA.x * 0.5) * WORLD_SCALE, 0.0,
		(p.y - Battle.ARENA.y * 0.5) * WORLD_SCALE)


func _write_xform(buf: PackedFloat32Array, off: int, origin: Vector3, yaw: float,
		sx: float, sy: float, sz: float) -> void:
	var c := cos(yaw)
	var s := sin(yaw)
	# MultiMesh 3D buffer is 3 rows x 4: rows[0..2] with origin.x/y/z after each
	# row. Columns are the local X/Y/Z axes: x=(c,0,-s)*sx, y=(0,1,0)*sy,
	# z=(s,0,c)*sz.
	buf[off + 0] = c * sx
	buf[off + 1] = 0.0
	buf[off + 2] = s * sz
	buf[off + 3] = origin.x
	buf[off + 4] = 0.0
	buf[off + 5] = sy
	buf[off + 6] = 0.0
	buf[off + 7] = origin.y
	buf[off + 8] = -s * sx
	buf[off + 9] = 0.0
	buf[off + 10] = c * sz
	buf[off + 11] = origin.z


func _process(delta: float) -> void:
	if _src == null:
		return
	if _battle != _src.battle:
		_sync_battle()
	if _battle == null:
		return
	_update_view(delta)


func _update_view(dt: float) -> void:
	var b = _battle
	if b == null:
		return
	var t0 := Time.get_ticks_usec()
	var paused: bool = bool(_src.paused)
	var preview: bool = bool(_src.is_preview)
	if not paused:
		_anim_clock += dt
		_anim_accum += dt
	var interp := 1.0
	if not (paused or b.finished or preview):
		interp = clampf(float(_src.alpha), 0.0, 1.0)
	var step_dt := 0.0 if paused else dt
	# 20 Hz state pass (attack / flash / death / spawn / yaw / scale); the
	# per-frame pass below only writes interpolated origins. This mirrors the
	# 2D view's split and keeps 3000-unit CPU cost in the low single ms.
	if not preview and step_dt > 0.0 and (not paused or b.finished) and _anim_accum >= _state_interval:
		var adt := minf(_anim_accum, 0.15)
		_anim_accum = 0.0
		_tick_state(adt)
	_write_positions(interp)
	_update_fx(step_dt)
	_animate_environment(step_dt)
	if not preview and not _victory_fired and b.finished:
		_victory_fired = true
		_spawn_victory_fx()
	var elapsed := float(Time.get_ticks_usec() - t0) / 1000.0
	_last_update_ms = elapsed
	_update_ms_sum += elapsed
	_update_frames += 1


func _write_positions(interp: float) -> void:
	var b = _battle
	var pos_arr: PackedVector2Array = b.pos
	var prev_arr: PackedVector2Array = b.prev
	var alive_arr: PackedByteArray = b.alive
	var w := Battle.ARENA.x * 0.5
	var d := Battle.ARENA.y * 0.5
	for a in ARCH_COUNT:
		var list: Array = _unit_lists[a]
		if list.is_empty():
			continue
		var buf: PackedFloat32Array = _unit_buffers[a]
		for k in list.size():
			var i: int = list[k]
			if _hidden[i] == 1 or alive_arr[i] == 0:
				continue
			var o := k * 16
			var prev: Vector2 = prev_arr[i]
			var px: float = prev.x
			var pz: float = prev.y
			if interp < 0.999:
				var cur: Vector2 = pos_arr[i]
				px += (cur.x - px) * interp
				pz += (cur.y - pz) * interp
			buf[o + 3] = (px - w) * WORLD_SCALE
			buf[o + 11] = (pz - d) * WORLD_SCALE
		_unit_mm[a].buffer = buf


func _tick_state(dt: float) -> void:
	var b = _battle
	_fx_budget = 36
	var alive_arr: PackedByteArray = b.alive
	var pos_arr: PackedVector2Array = b.pos
	var cd_arr: PackedFloat32Array = b.cooldown
	var hp_arr: PackedFloat32Array = b.hp
	for a in ARCH_COUNT:
		var list: Array = _unit_lists[a]
		if list.is_empty():
			continue
		var buf: PackedFloat32Array = _unit_buffers[a]
		for k in list.size():
			var i: int = list[k]
			if _hidden[i] == 1:
				continue
			var off := k * 16
			if alive_arr[i] == 0:
				if _death_t[i] < 0.0:
					_death_t[i] = 0.0
					_spawn_death_fx(pos_arr[i], int(_team[i]))
				else:
					_death_t[i] += dt
				var fade := clampf(1.0 - _death_t[i] / DEATH_TIME, 0.0, 1.0)
				if _death_t[i] >= DEATH_TIME:
					_hidden[i] = 1
					_write_xform(buf, off, Vector3(0, -200, 0), 0.0, 1.0, 1.0, 1.0)
					continue
				var ci := _card_g[i]
				var sc := _display_scale[i] * (0.45 + 0.55 * fade)
				_write_xform(buf, off, _world_pos(pos_arr[i]) + Vector3(0, -(1.0 - fade) * 2.4, 0),
					_yaw_for(i), sc * CARD_SX[ci], sc * CARD_SY[ci], sc * CARD_SZ[ci])
				buf[off + 12] = _phase[i]
				buf[off + 13] = _flash[i]
				buf[off + 14] = 0.0
				buf[off + 15] = _codes[i]
				continue
			if _spawn_t[i] < 1.0:
				_spawn_t[i] = minf(1.0, _spawn_t[i] + dt / 0.30)
			if _flash[i] > 0.0:
				_flash[i] = maxf(0.0, _flash[i] - dt / 0.06)
			if _atk_t[i] >= 0.0:
				_atk_t[i] += dt
				if _atk_t[i] >= ATTACK_TIME:
					_atk_t[i] = -1.0
			var cd := float(cd_arr[i])
			if cd > _prev_cd[i] + 0.003:
				_atk_t[i] = 0.0
				_spawn_attack_fx(i)
			_prev_cd[i] = cd
			var hp := float(hp_arr[i])
			if hp < _prev_hp[i] - 0.001:
				_flash[i] = 1.0
				_spawn_hit_fx(pos_arr[i], int(_team[i]))
			_prev_hp[i] = hp
			var spawn_k := smoothstep(0.0, 1.0, _spawn_t[i])
			var ci2 := _card_g[i]
			var sc2 := _display_scale[i] * spawn_k
			_write_xform(buf, off, _world_pos(pos_arr[i]), _yaw_for(i),
				sc2 * CARD_SX[ci2], sc2 * CARD_SY[ci2], sc2 * CARD_SZ[ci2])
			buf[off + 12] = _phase[i]
			buf[off + 13] = _flash[i]
			buf[off + 14] = 0.0 if _atk_t[i] < 0.0 else clampf(_atk_t[i] / ATTACK_TIME, 0.0, 1.0)
			buf[off + 15] = _codes[i]


func _yaw_for(i: int) -> float:
	var b = _battle
	if b == null:
		return 0.0
	var p: Vector2 = b.pos[i]
	var dir := Vector2.ZERO
	var tgt := int(b.target[i])
	if tgt >= 0 and tgt < b.pos.size() and int(b.alive[tgt]) != 0:
		dir = b.pos[tgt] - p
	elif p.distance_squared_to(b.prev[i]) > 0.02:
		dir = p - b.prev[i]
	if dir.length_squared() < 0.0001:
		return 0.0 if int(b.team[i]) == 0 else PI
	# Mesh forward is +X; yaw around +Y maps +X to (cos, 0, -sin).
	return atan2(-dir.y, dir.x)


func _animate_environment(dt: float) -> void:
	if _core_ring_a != null:
		_core_ring_a.rotation.y += dt * 0.35
		_core_ring_a.rotation.z += dt * 0.12
	if _core_ring_b != null:
		_core_ring_b.rotation.y -= dt * 0.22
		_core_ring_b.rotation.x += dt * 0.10
	for i in _satellites.size():
		var ang := TAU * float(i) / 3.0 + _anim_clock * 0.45
		_satellites[i].position = Vector3(cos(ang) * 45.0, 62.0 + sin(ang * 2.0) * 5.0, sin(ang) * 45.0)


# ------------------------------------------------------------------- 3D VFX

func _build_fx() -> void:
	_particle_mm = MultiMesh.new()
	_particle_mm.transform_format = MultiMesh.TRANSFORM_3D
	_particle_mm.use_colors = false
	_particle_mm.use_custom_data = true
	var pmesh := SurfaceTool.new()
	pmesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	_m_octa(pmesh, Vector3.ZERO, 1.0, Color.WHITE)
	pmesh.generate_normals()
	_particle_mm.mesh = pmesh.commit()
	_particle_mm.custom_aabb = AABB(Vector3(-1100, -100, -700), Vector3(2200, 400, 1400))
	_particle_mm.instance_count = FX_PARTICLES_MAX
	_particle_buffer.resize(FX_PARTICLES_MAX * 16)
	_particle_mm.buffer = _particle_buffer
	_particle_mmi = MultiMeshInstance3D.new()
	_particle_mmi.name = "FX_Particles"
	_particle_mmi.multimesh = _particle_mm
	var pmat := ShaderMaterial.new()
	pmat.shader = FX_SHADER
	_particle_mmi.material_override = pmat
	_particle_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(_particle_mmi)
	for i in FX_PARTICLES_MAX:
		_particles.append({"on": false})
		_hide_particle(i)

	_ring_mm = MultiMesh.new()
	_ring_mm.transform_format = MultiMesh.TRANSFORM_3D
	_ring_mm.use_colors = false
	_ring_mm.use_custom_data = true
	var rmesh := SurfaceTool.new()
	rmesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	_m_ring(rmesh, Vector3.ZERO, 0.84, 1.0, 24, Color.WHITE)
	rmesh.generate_normals()
	_ring_mm.mesh = rmesh.commit()
	_ring_mm.custom_aabb = AABB(Vector3(-1100, -100, -700), Vector3(2200, 400, 1400))
	_ring_mm.instance_count = FX_RINGS_MAX
	_ring_buffer.resize(FX_RINGS_MAX * 16)
	_ring_mm.buffer = _ring_buffer
	_ring_mmi = MultiMeshInstance3D.new()
	_ring_mmi.name = "FX_Rings"
	_ring_mmi.multimesh = _ring_mm
	var rmat := ShaderMaterial.new()
	rmat.shader = FX_SHADER
	_ring_mmi.material_override = rmat
	_ring_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(_ring_mmi)
	for i in FX_RINGS_MAX:
		_rings.append({"on": false})
		_hide_ring(i)
	_fx_dirty = false


func _hide_particle(i: int) -> void:
	var o := i * 16
	for k in 16:
		_particle_buffer[o + k] = 0.0
	_particle_buffer[o + 7] = -200.0
	_particle_buffer[o + 15] = 0.0


func _hide_ring(i: int) -> void:
	var o := i * 16
	for k in 16:
		_ring_buffer[o + k] = 0.0
	_ring_buffer[o + 7] = -200.0
	_ring_buffer[o + 15] = 0.0


func _clear_fx() -> void:
	for i in _particles.size():
		_particles[i] = {"on": false}
		_hide_particle(i)
	for i in _rings.size():
		_rings[i] = {"on": false}
		_hide_ring(i)
	if _particle_mm != null:
		_particle_mm.buffer = _particle_buffer
		_particle_mmi.visible = false
	if _ring_mm != null:
		_ring_mm.buffer = _ring_buffer
		_ring_mmi.visible = false
	_fx_dirty = true


func _team_color(team: int) -> Color:
	return ALLY_COLOR if team == 0 else ENEMY_COLOR


func _spawn_particle(pos: Vector3, vel: Vector3, life: float, size: float,
		col: Color, gravity: float = 0.0, kind: int = 0) -> void:
	var slot := _particle_cursor
	_particle_cursor = (_particle_cursor + 1) % FX_PARTICLES_MAX
	_particles[slot] = {
		"on": true, "kind": kind, "pos": pos, "vel": vel, "age": 0.0,
		"life": maxf(0.03, life), "size": size, "color": col,
		"gravity": gravity, "from": pos, "to": pos,
	}


func _spawn_shot(from: Vector2, to: Vector2, team: int) -> void:
	var slot := _particle_cursor
	_particle_cursor = (_particle_cursor + 1) % FX_PARTICLES_MAX
	var a := _world_pos(from) + Vector3(0, 5.0, 0)
	var b := _world_pos(to) + Vector3(0, 5.0, 0)
	_particles[slot] = {
		"on": true, "kind": 1, "pos": a, "vel": Vector3.ZERO, "age": 0.0,
		"life": 0.15, "size": 0.85, "color": _team_color(team).lightened(0.35),
		"gravity": 0.0, "from": a, "to": b,
	}


func _spawn_particles_at(p2: Vector2, team: int, count: int, speed: float = 28.0,
		life: float = 0.28, size: float = 0.9, color: Color = Color(0, 0, 0, 0)) -> void:
	var base := _world_pos(p2) + Vector3(0, 4.0, 0)
	var col := _team_color(team) if color.a <= 0.0 else color
	for k in count:
		var ang := fmod(float(k) * 2.39996 + float(_particle_cursor) * 0.77, TAU)
		var up := 0.4 + fmod(float(k) * 0.37, 1.0) * 6.0
		var vel := Vector3(cos(ang) * speed, up + 8.0, sin(ang) * speed)
		_spawn_particle(base, vel, life, size * (0.7 + fmod(float(k) * 0.29, 0.6)),
			col.lightened(0.18), -26.0, 0)


func _spawn_ring_at(p2: Vector2, team: int, radius: float = 7.0, life: float = 0.3,
		color: Color = Color(0, 0, 0, 0)) -> void:
	var slot := _ring_cursor
	_ring_cursor = (_ring_cursor + 1) % FX_RINGS_MAX
	var col := _team_color(team) if color.a <= 0.0 else color
	_rings[slot] = {
		"on": true, "pos": _world_pos(p2) + Vector3(0, 1.4, 0), "age": 0.0,
		"life": maxf(0.05, life), "radius": radius, "color": col,
	}


func _spawn_hit_fx(p2: Vector2, team: int) -> void:
	if _fx_budget <= 0:
		return
	_fx_budget -= 1
	_spawn_particles_at(p2, team, 2, 20.0, 0.16, 0.55,
		Color(1.0, 0.80, 0.48, 1.0))


func _spawn_attack_fx(i: int) -> void:
	var b = _battle
	if b == null or _fx_budget <= 0:
		return
	_fx_budget -= 1
	var role := int(b.role[i])
	var team := int(b.team[i])
	if role == 1 or role == 3:
		var tgt := int(b.target[i])
		if tgt >= 0:
			_spawn_shot(b.pos[i], b.pos[tgt], team)
			if role == 3:
				_spawn_ring_at(b.pos[tgt], team, 8.0, 0.22,
					Color(1.0, 0.62, 0.30, 1.0))
	else:
		var tgt2 := int(b.target[i])
		if tgt2 >= 0:
			_spawn_particles_at(b.pos[tgt2], team, 2, 18.0, 0.16, 0.7,
				Color(1.0, 0.86, 0.55, 1.0))


func _spawn_death_fx(p2: Vector2, team: int) -> void:
	_spawn_ring_at(p2, team, 5.0, 0.28)
	_spawn_particles_at(p2, team, 4, 24.0, 0.30, 0.85,
		_team_color(team).lightened(0.25))


func _spawn_gate_fx() -> void:
	var gate_zs := [(70.0 - 190.0), (240.0 - 190.0)]
	for s in 2:
		for gz in gate_zs:
			var p := Vector2(46.0 if s == 0 else 1154.0, gz + 190.0)
			_spawn_ring_at(p, s, 9.0, 0.42)
			_spawn_particles_at(p, s, 8, 30.0, 0.4, 0.9, _team_color(s).lightened(0.2))


func _spawn_victory_fx() -> void:
	var center := Vector2(Battle.ARENA.x * 0.5, Battle.ARENA.y * 0.5)
	for i in 3:
		_spawn_ring_at(center, i % 2, 10.0 + i * 6.0, 0.55,
			Color(1.0, 0.82, 0.42, 1.0))
	var base := _world_pos(center) + Vector3(0, 8.0, 0)
	for k in 130:
		var ang := float(k) * 2.399963 + 0.4
		var spd := 26.0 + 120.0 * fmod(float(k) * 0.618, 1.0)
		var up := 20.0 + 70.0 * fmod(float(k) * 0.371, 1.0)
		var col := GOLD_COLOR if k % 3 == 0 else (_team_color(k % 2).lightened(0.2))
		_spawn_particle(base, Vector3(cos(ang) * spd, up, sin(ang) * spd),
			1.1, 0.8 + fmod(float(k) * 0.37, 0.8), col, -35.0, 0)


func _update_fx(dt: float) -> void:
	if _particle_mm == null:
		return
	var paused: bool = _src != null and bool(_src.paused)
	var step_dt := 0.0 if paused else dt
	_particle_active = 0
	for i in FX_PARTICLES_MAX:
		var slot: Dictionary = _particles[i]
		if not bool(slot.get("on", false)):
			continue
		var age := float(slot["age"]) + step_dt
		slot["age"] = age
		var life := float(slot["life"])
		if age >= life:
			slot["on"] = false
			_hide_particle(i)
			continue
		_particle_active += 1
		var t := clampf(age / life, 0.0, 1.0)
		var kind := int(slot["kind"])
		var pos: Vector3 = slot["pos"]
		var col: Color = slot["color"]
		col.a = pow(1.0 - t, 1.1)
		var size := float(slot["size"]) * (1.0 - 0.35 * t)
		var basis := Basis().scaled(Vector3(size, size, size))
		if kind == 1:
			var a: Vector3 = slot["from"]
			var b: Vector3 = slot["to"]
			pos = a.lerp(b, t)
			var dir := (b - a)
			if dir.length_squared() > 0.001:
				basis = _shot_basis(dir.normalized(), size)
		else:
			pos += Vector3(slot["vel"]) * step_dt
			slot["pos"] = pos
			var vel: Vector3 = slot["vel"]
			vel.y += float(slot["gravity"]) * step_dt
			slot["vel"] = vel
		_write_fx_xform(_particle_buffer, i * 16, pos, basis, col)
	_particle_mm.buffer = _particle_buffer
	_particle_mmi.visible = _particle_active > 0

	_ring_active = 0
	for i in FX_RINGS_MAX:
		var slot2: Dictionary = _rings[i]
		if not bool(slot2.get("on", false)):
			continue
		var age2 := float(slot2["age"]) + step_dt
		slot2["age"] = age2
		var life2 := float(slot2["life"])
		if age2 >= life2:
			slot2["on"] = false
			_hide_ring(i)
			continue
		_ring_active += 1
		var t2 := clampf(age2 / life2, 0.0, 1.0)
		var col2: Color = slot2["color"]
		col2.a = pow(1.0 - t2, 1.2)
		var radius := float(slot2["radius"]) * (0.35 + 1.15 * t2)
		var rb := Basis().scaled(Vector3(radius, 1.0, radius))
		_write_fx_xform(_ring_buffer, i * 16, slot2["pos"], rb, col2)
	_ring_mm.buffer = _ring_buffer
	_ring_mmi.visible = _ring_active > 0
	_last_fx_active = _particle_active + _ring_active


func _shot_basis(dir: Vector3, size: float) -> Basis:
	var up := Vector3.UP
	if absf(dir.dot(up)) > 0.96:
		up = Vector3.RIGHT
	var right := up.cross(dir).normalized()
	var up2 := dir.cross(right).normalized()
	# columns: right*size, up2*size, dir*(size*2.8)
	return Basis(right * size, up2 * size, dir * (size * 2.8))


func _write_fx_xform(buf: PackedFloat32Array, off: int, pos: Vector3, basis: Basis,
		col: Color) -> void:
	buf[off + 0] = basis.x.x
	buf[off + 1] = basis.y.x
	buf[off + 2] = basis.z.x
	buf[off + 3] = pos.x
	buf[off + 4] = basis.x.y
	buf[off + 5] = basis.y.y
	buf[off + 6] = basis.z.y
	buf[off + 7] = pos.y
	buf[off + 8] = basis.x.z
	buf[off + 9] = basis.y.z
	buf[off + 10] = basis.z.z
	buf[off + 11] = pos.z
	buf[off + 12] = col.r
	buf[off + 13] = col.g
	buf[off + 14] = col.b
	buf[off + 15] = col.a


# --------------------------------------------------------------------- debug

func debug_unit_instances() -> int:
	var total := 0
	for a in ARCH_COUNT:
		total += _unit_lists[a].size()
	return total


func debug_set_view(is_3d: bool) -> void:
	set_active(is_3d)


func set_render_scale(scale_value: float) -> void:
	_render_scale = clampf(scale_value, 0.5, 1.0)
	_sync_viewport_size()


func render_scale() -> float:
	return _render_scale


func debug_clear_flash() -> void:
	for i in _n:
		_flash[i] = 0.0
	for a in ARCH_COUNT:
		var list: Array = _unit_lists[a]
		if list.is_empty():
			continue
		var buf: PackedFloat32Array = _unit_buffers[a]
		for k in list.size():
			var i: int = list[k]
			if _hidden[i] == 1:
				continue
			buf[k * 16 + 13] = 0.0
		_unit_mm[a].buffer = buf


func debug_clear_fx() -> void:
	_clear_fx()
	_particle_state_reset()


func debug_force_shadows(on: bool) -> void:
	set_shadows_manual(on)


func debug_reset_shadows() -> void:
	clear_shadows_manual()
