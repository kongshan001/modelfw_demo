class_name HsFx
extends Node3D

# 轻量战斗特效：斩击弧、火花、地面环、残影、伤害数字。
# 全部程序化几何 + Tween，不依赖第三方资源；单次事件 1–2 个节点，0.2–0.6s 自动释放。

var _spark_mesh: QuadMesh
var _spark_material: StandardMaterial3D
var _slash_mesh: ArrayMesh
var _ring_mesh: TorusMesh
var _afterimage_texture: ImageTexture


func _ready() -> void:
	_spark_mesh = QuadMesh.new()
	_spark_mesh.size = Vector2(0.08, 0.08)
	_spark_material = StandardMaterial3D.new()
	_spark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spark_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_spark_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_spark_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_spark_material.albedo_color = Color(1.0, 0.85, 0.45, 1.0)
	_spark_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_slash_mesh = _build_slash_mesh()
	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 0.94
	_ring_mesh.outer_radius = 1.0
	_ring_mesh.rings = 24
	_ring_mesh.ring_segments = 48
	_afterimage_texture = HsMeshKit.radial_texture(64, 1.5)


func _build_slash_mesh() -> ArrayMesh:
	# 水平弧形刀光：内半径 0.32、外半径 1.0，跨度约 132°，外缘更亮。
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 18
	var angle_start := -1.15
	var angle_end := 1.15
	for i in segments:
		var t0 := float(i) / float(segments)
		var t1 := float(i + 1) / float(segments)
		var a0 := lerpf(angle_start, angle_end, t0)
		var a1 := lerpf(angle_start, angle_end, t1)
		var inner := 0.34
		var outer := 1.0
		var p0 := Vector3(sin(a0) * inner, 0.0, -cos(a0) * inner)
		var p1 := Vector3(sin(a1) * inner, 0.0, -cos(a1) * inner)
		var p2 := Vector3(sin(a1) * outer, 0.0, -cos(a1) * outer)
		var p3 := Vector3(sin(a0) * outer, 0.0, -cos(a0) * outer)
		var c_inner := Color(1.0, 1.0, 1.0, 0.03)
		var c_outer := Color(1.0, 1.0, 1.0, 0.85) * Color(1, 1, 1, 1)
		var mid := 0.55 + 0.45 * sin(t0 * PI)
		c_outer = Color(1.0, 1.0, 1.0, 0.55 * mid)
		_tri(st, p0, p1, p2, c_inner, c_outer, c_outer)
		_tri(st, p0, p2, p3, c_inner, c_outer, c_inner)
	return st.commit()


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var normal := Vector3.UP
	st.set_normal(normal)
	st.set_color(ca)
	st.set_uv(Vector2.ZERO)
	st.add_vertex(a)
	st.set_normal(normal)
	st.set_color(cb)
	st.set_uv(Vector2.ZERO)
	st.add_vertex(b)
	st.set_normal(normal)
	st.set_color(cc)
	st.set_uv(Vector2.ZERO)
	st.add_vertex(c)


func slash(origin: Vector3, yaw: float, color: Color, reach: float, heavy: bool = false) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = _slash_mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	instance.material_override = mat
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = origin + Vector3(0.0, 1.0 if not heavy else 1.12, 0.0)
	instance.rotation = Vector3(-0.12, yaw, 0.0)
	instance.scale = Vector3.ONE * reach
	add_child(instance)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(instance, "scale", Vector3.ONE * reach * 1.16, 0.22)
	tween.tween_property(mat, "albedo_color", Color(color.r, color.g, color.b, 0.0), 0.22)
	tween.chain().tween_callback(instance.queue_free)


func ring(pos: Vector3, color: Color, radius: float = 1.0, duration: float = 0.42) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = _ring_mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(color.r, color.g, color.b, 0.55)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.9
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	instance.material_override = mat
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = pos + Vector3(0.0, 0.06, 0.0)
	instance.scale = Vector3.ONE * radius
	add_child(instance)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(instance, "scale", Vector3.ONE * radius * 1.5, duration)
	tween.tween_property(mat, "albedo_color", Color(color.r, color.g, color.b, 0.0), duration)
	tween.chain().tween_callback(instance.queue_free)


func sparks(pos: Vector3, color: Color, amount: int = 14, spread: float = 4.2) -> void:
	var particles := CPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = 0.5
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.16
	particles.direction = Vector3.UP
	particles.spread = 180.0
	particles.initial_velocity_min = 1.2
	particles.initial_velocity_max = spread
	particles.gravity = Vector3(0.0, -7.0, 0.0)
	particles.scale_amount_min = 0.5
	particles.scale_amount_max = 1.3
	particles.mesh = _spark_mesh
	var mat := _spark_material.duplicate() as StandardMaterial3D
	mat.albedo_color = color
	particles.material_override = mat
	particles.position = pos + Vector3.UP * 0.95
	particles.emitting = true
	add_child(particles)
	get_tree().create_timer(0.9).timeout.connect(particles.queue_free)


func dust(pos: Vector3, color: Color = Color(0.62, 0.58, 0.5), amount: int = 6) -> void:
	var particles := CPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = 0.7
	particles.one_shot = true
	particles.explosiveness = 0.9
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.3
	particles.direction = Vector3.UP
	particles.spread = 80.0
	particles.initial_velocity_min = 0.5
	particles.initial_velocity_max = 1.6
	particles.gravity = Vector3(0.0, 1.1, 0.0)
	particles.scale_amount_min = 1.2
	particles.scale_amount_max = 2.6
	particles.mesh = _spark_mesh
	var mat := _spark_material.duplicate() as StandardMaterial3D
	mat.albedo_color = Color(color.r, color.g, color.b, 0.32)
	particles.material_override = mat
	particles.position = pos + Vector3.UP * 0.1
	particles.emitting = true
	add_child(particles)
	get_tree().create_timer(1.1).timeout.connect(particles.queue_free)


func afterimage(pos: Vector3, yaw: float, color: Color) -> void:
	var instance := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.82, 1.55)
	instance.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = _afterimage_texture
	mat.albedo_color = Color(color.r, color.g, color.b, 0.32)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	instance.material_override = mat
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = pos + Vector3.UP * 0.82
	instance.rotation = Vector3(0.0, yaw, 0.0)
	add_child(instance)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(mat, "albedo_color", Color(color.r, color.g, color.b, 0.0), 0.3)
	tween.tween_property(instance, "scale", Vector3(0.72, 0.9, 0.72), 0.3)
	tween.chain().tween_callback(instance.queue_free)


func damage_number(pos: Vector3, value: int, color: Color, critical: bool = false) -> void:
	var label := Label3D.new()
	label.text = str(value)
	label.font_size = 60 if critical else 42
	label.pixel_size = 0.004
	label.no_depth_test = true
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = color
	label.outline_size = 9
	label.outline_modulate = Color(0.03, 0.045, 0.06, 0.92)
	label.position = pos + Vector3(0.0, 1.65, 0.0)
	add_child(label)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y + 0.8, 0.6)
	tween.tween_property(label, "modulate", Color(color.r, color.g, color.b, 0.0), 0.62)
	tween.chain().tween_callback(label.queue_free)


func burst_light(pos: Vector3, color: Color, energy: float = 2.8, light_range: float = 4.5) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.shadow_enabled = false
	light.position = pos + Vector3.UP * 1.2
	add_child(light)
	var tween := create_tween()
	tween.tween_property(light, "light_energy", 0.0, 0.35)
	tween.tween_callback(light.queue_free)


func clear_effects() -> void:
	for child in get_children():
		child.queue_free()
