extends RefCounted

# Procedural mesh / material helpers shared by every effect rig (original).
# No textures and no external assets: quads, cylinders, spheres, torus and a
# one-draw-call GPU-animated MultiMesh particle field.

const SH_ORB := preload("res://shaders/orb_glow.gdshader")
const SH_RUNE := preload("res://shaders/ground_rune.gdshader")
const SH_PILLAR := preload("res://shaders/pillar.gdshader")
const SH_LAVA := preload("res://shaders/lava_dome.gdshader")
const SH_SWIRL := preload("res://shaders/swirl.gdshader")
const SH_CRESCENT := preload("res://shaders/crescent.gdshader")
const SH_METEOR := preload("res://shaders/meteor.gdshader")
const SH_VORTEX := preload("res://shaders/vortex.gdshader")
const SH_SHIELD := preload("res://shaders/shield.gdshader")
const SH_PARTICLES := preload("res://shaders/particles.gdshader")
const SH_CHAR := preload("res://shaders/char_surface.gdshader")
const SH_SMOKE := preload("res://shaders/smoke.gdshader")
const SH_FLOOR := preload("res://shaders/grid_floor.gdshader")
const SH_VIGNETTE := preload("res://shaders/vignette.gdshader")

const NOSHADOW := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func mat(shader: Shader, params: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


static func billboard(size: float, shader: Shader, params: Dictionary = {}) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mat(shader, params)
	mi.scale = Vector3(size, size, size)
	mi.cast_shadow = NOSHADOW
	return mi


static func flat(size: float, shader: Shader, params: Dictionary = {}, y: float = 0.03) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mat(shader, params)
	mi.rotation.x = -PI * 0.5
	mi.scale = Vector3(size, size, size)
	mi.position.y = y
	mi.cast_shadow = NOSHADOW
	return mi


static func cylinder(radius: float, height: float, shader: Shader, params: Dictionary = {}, taper: float = 1.0, segs: int = 16) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = radius * taper
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = segs
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	var p := params.duplicate()
	if not p.has("u_height"):
		p["u_height"] = height
	mi.material_override = mat(shader, p)
	mi.cast_shadow = NOSHADOW
	return mi


static func sphere(radius: float, shader: Shader, params: Dictionary = {}, segs: int = 24) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = segs
	sm.rings = maxi(6, int(segs * 0.5))
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = mat(shader, params)
	mi.cast_shadow = NOSHADOW
	return mi


static func torus(inner: float, outer: float, shader: Shader, params: Dictionary = {}) -> MeshInstance3D:
	var tm := TorusMesh.new()
	tm.inner_radius = inner
	tm.outer_radius = outer
	tm.rings = 36
	tm.ring_segments = 8
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	mi.material_override = mat(shader, params)
	mi.cast_shadow = NOSHADOW
	return mi


static func particle_field(count: int, params: Dictionary = {}, seed_val: int = 1) -> MultiMeshInstance3D:
	# count should be 2x the intended default particle count: u_amount = amount * 0.5
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = q
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for i in count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		var ang := fposmod(float(i) * 0.6180339 + rng.randf() * 0.08, 1.0)
		var rad := rng.randf()
		var spd := rng.randf()
		var ph := fposmod(float(i) * 0.381966 + rng.randf() * 0.15, 1.0)
		mm.set_instance_custom_data(i, Color(ang, rad, spd, ph))
		mm.set_instance_color(i, Color.WHITE)
	var p := params.duplicate()
	p["u_total"] = float(count)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat(SH_PARTICLES, p)
	mmi.cast_shadow = NOSHADOW
	return mmi


static func set_instance_colors(mmi: MultiMeshInstance3D, colors: Array, pattern: int = 0) -> void:
	var mm := mmi.multimesh
	if mm == null:
		return
	var n := mm.instance_count
	for i in n:
		var c: Color = colors[i % colors.size()] if pattern == 0 else colors[(i * 7) % colors.size()]
		mm.set_instance_color(i, c)
