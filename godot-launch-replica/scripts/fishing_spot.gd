extends Node3D
## 鱼群：湖边涟漪 + 游动的小鱼。用弓箭射中即可收获（参考视频里持弓瞄准水面的证据）。

const RESPAWN := 8.0

var main
var alive := true
var respawn_timer := 0.0
var fish_node: Node3D
var ripple: MeshInstance3D
var ripple_mat: StandardMaterial3D
var splash_glow: CPUParticles3D
var _t := 0.0
var _base := Vector3.ZERO


func setup(p_main) -> void:
	main = p_main
	add_to_group("fish")
	_base = global_position
	_build()


func _build() -> void:
	fish_node = Node3D.new()
	fish_node.name = "Fish"
	var st := InnMesh.builder()
	InnMesh.add_cyl(st, Vector3(0, 0.05, 0), 0.09, 0.36, Color("#7fb0c0"), 6, 7)
	InnMesh.add_box(st, Vector3(0, 0.05, 0.22), Vector3(0.03, 0.14, 0.12), Color("#5f93a4"))
	InnMesh.add_box(st, Vector3(0, 0.05, -0.2), Vector3(0.02, 0.12, 0.14), Color("#a8d6df"))
	var mi := InnMesh.mesh_flat(InnMesh.finish(st), "FishMesh")
	fish_node.add_child(mi)
	fish_node.rotation_degrees.x = 0.0
	add_child(fish_node)

	var torus := TorusMesh.new()
	torus.inner_radius = 0.55
	torus.outer_radius = 0.62
	torus.rings = 24
	torus.ring_segments = 6
	ripple = MeshInstance3D.new()
	ripple.name = "Ripple"
	ripple.mesh = torus
	ripple.rotation_degrees.x = -90
	ripple.position.y = 0.04
	ripple_mat = InnMesh.glow_material(Color(0.85, 0.97, 1.0, 0.55), 0.55)
	ripple.material_override = ripple_mat
	add_child(ripple)

	splash_glow = CPUParticles3D.new()
	splash_glow.amount = 5
	splash_glow.lifetime = 1.6
	splash_glow.one_shot = false
	splash_glow.emitting = true
	splash_glow.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	splash_glow.emission_sphere_radius = 0.45
	splash_glow.direction = Vector3(0, 1, 0)
	splash_glow.spread = 15.0
	splash_glow.gravity = Vector3(0, -0.6, 0)
	splash_glow.initial_velocity_min = 0.2
	splash_glow.initial_velocity_max = 0.5
	splash_glow.scale_amount_min = 0.02
	splash_glow.scale_amount_max = 0.045
	var quad := QuadMesh.new()
	quad.size = Vector2(0.08, 0.08)
	splash_glow.mesh = quad
	splash_glow.material_override = InnMesh.soft_material(Color(0.8, 0.95, 1.0), 0.7)
	splash_glow.position.y = 0.08
	add_child(splash_glow)


func _process(dt: float) -> void:
	if main == null:
		return
	_t += dt
	if alive:
		var a := _t * 0.55
		fish_node.position = Vector3(cos(a) * 0.55, 0.0, sin(a) * 0.4)
		fish_node.rotation.y = -a + PI * 0.5
		var s := 1.0 + sin(_t * 1.7) * 0.08
		ripple.scale = Vector3(s, s, 1.0)
		ripple_mat.albedo_color.a = 0.35 + 0.2 * sin(_t * 1.7)
	else:
		ripple_mat.albedo_color.a = 0.12
		if main.sim.state == "playing":
			respawn_timer += dt
			if respawn_timer >= RESPAWN:
				alive = true
				respawn_timer = 0.0
				fish_node.visible = true
				splash_glow.emitting = true


func is_alive() -> bool:
	return alive


func get_fish_position() -> Vector3:
	return fish_node.global_position


func try_catch(impact: Vector3, radius := 1.8) -> bool:
	if not alive:
		return false
	if impact.distance_to(fish_node.global_position) > radius:
		return false
	alive = false
	respawn_timer = 0.0
	fish_node.visible = false
	splash_glow.emitting = false
	if main != null:
		main.sim.add_ingredient("fish", 1)
		main.vfx.burst(fish_node.global_position, Color("#a8d6df"), 16)
		main.vfx.popup(fish_node.global_position + Vector3(0, 0.8, 0), "+1 湖鱼", Color("#bfeaf2"))
		main.ui.toast("射中一尾湖鱼")
	return true


func reset_spot() -> void:
	alive = true
	respawn_timer = 0.0
	if fish_node != null:
		fish_node.visible = true
	if splash_glow != null:
		splash_glow.emitting = true
