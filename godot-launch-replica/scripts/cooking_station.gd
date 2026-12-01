extends Node3D
## 灶台：篝火 + 吊锅 + 备菜桌，交互打开烹饪界面。火焰/蒸汽为程序化粒子。

var main
var sim
var fire: CPUParticles3D
var steam: CPUParticles3D
var flames: MeshInstance3D
var fire_glow: Sprite3D
var _t := 0.0


func setup(p_main) -> void:
	main = p_main
	sim = main.sim
	add_to_group("interactable")
	_build()


func _build() -> void:
	var st := InnMesh.builder()
	# 石圈
	for i in 9:
		var a := TAU * float(i) / 9.0
		InnMesh.add_box(st, Vector3(cos(a) * 0.62, 0.07, sin(a) * 0.62), Vector3(0.26, 0.16, 0.26), Color("#8c8a7e") if i % 2 == 0 else Color("#9a968a"), 5)
	# 柴火
	for i in 3:
		var a := TAU * float(i) / 3.0 + 0.4
		InnMesh.add_box(st, Vector3(cos(a) * 0.2, 0.13, sin(a) * 0.2), Vector3(0.6, 0.12, 0.12), Color("#5b3d27"), 1)
	# 吊架
	InnMesh.add_box(st, Vector3(-0.78, 0.8, 0), Vector3(0.08, 1.6, 0.08), Color("#5b3d27"))
	InnMesh.add_box(st, Vector3(0.78, 0.8, 0), Vector3(0.08, 1.6, 0.08), Color("#5b3d27"))
	InnMesh.add_box(st, Vector3(0, 1.54, 0), Vector3(1.7, 0.08, 0.08), Color("#5b3d27"))
	InnMesh.add_box(st, Vector3(0, 1.18, 0), Vector3(0.03, 0.62, 0.03), Color("#6a685e"))
	# 吊锅
	InnMesh.add_cyl(st, Vector3(0, 0.72, 0), 0.38, 0.4, Color("#232327"), 12)
	InnMesh.add_cyl(st, Vector3(0, 0.94, 0), 0.42, 0.06, Color("#3a3a3e"), 12)
	# 备菜桌
	InnMesh.add_box(st, Vector3(1.85, 0.52, -0.45), Vector3(1.1, 0.08, 0.62), Color("#8a5f36"), 1)
	for x in [-0.45, 0.45]:
		for z in [-0.75, -0.15]:
			InnMesh.add_box(st, Vector3(1.85 + x, 0.26, -0.45 + z), Vector3(0.07, 0.5, 0.07), Color("#5b3d27"))
	InnMesh.add_box(st, Vector3(1.85, 0.6, -0.45), Vector3(0.4, 0.05, 0.26), Color("#d8c39a"))
	InnMesh.add_box(st, Vector3(2.15, 0.64, -0.35), Vector3(0.16, 0.1, 0.16), Color("#d9553f"))
	InnMesh.add_box(st, Vector3(1.6, 0.64, -0.55), Vector3(0.16, 0.1, 0.16), Color("#8fbf5a"))
	# 烤架
	InnMesh.add_box(st, Vector3(3.45, 0.45, -0.2), Vector3(0.9, 0.06, 0.55), Color("#232327"))
	for x in [-0.36, 0.36]:
		for z in [-0.42, 0.02]:
			InnMesh.add_box(st, Vector3(3.45 + x, 0.22, -0.2 + z), Vector3(0.07, 0.44, 0.07), Color("#232327"))
	var station := InnMesh.mesh_node(InnMesh.finish(st), "Camp")
	add_child(station)
	var fst := InnMesh.builder()
	for i in 4:
		var a := TAU * float(i) / 4.0 + 0.3
		InnMesh.add_cone(fst, Vector3(cos(a) * 0.26, 0.1, sin(a) * 0.26), 0.14, 0.42 + 0.1 * float(i % 2), Color("#ffb347"), 6)
	flames = InnMesh.mesh_flat(InnMesh.finish(fst), "Flames")
	flames.material_override = InnMesh.flat_material(Color("#ffb347"))
	add_child(flames)

	fire = CPUParticles3D.new()
	fire.amount = 30
	fire.lifetime = 0.8
	fire.one_shot = false
	fire.emitting = true
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius = 0.34
	fire.direction = Vector3(0, 1, 0)
	fire.spread = 22.0
	fire.gravity = Vector3(0, 1.4, 0)
	fire.initial_velocity_min = 0.5
	fire.initial_velocity_max = 1.4
	fire.scale_amount_min = 0.7
	fire.scale_amount_max = 1.5
	var quad := QuadMesh.new()
	quad.size = Vector2(0.26, 0.26)
	fire.mesh = quad
	fire.material_override = InnMesh.soft_material(Color("#ff9a3c"), 0.8)
	fire.position.y = 0.55
	add_child(fire)
	var glow := Sprite3D.new()
	glow.name = "FireGlow"
	fire_glow = glow
	glow.texture = InnMesh.radial_texture()
	glow.modulate = Color(1.0, 0.6, 0.22, 0.32)
	glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	glow.pixel_size = 0.008
	glow.scale = Vector3(1.6, 1.6, 1.6)
	glow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	glow.position.y = 0.75
	add_child(glow)

	steam = CPUParticles3D.new()
	steam.amount = 10
	steam.lifetime = 1.6
	steam.one_shot = false
	steam.emitting = false
	steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	steam.emission_sphere_radius = 0.22
	steam.direction = Vector3(0, 1, 0)
	steam.spread = 20.0
	steam.gravity = Vector3(0.15, 0.5, 0)
	steam.initial_velocity_min = 0.15
	steam.initial_velocity_max = 0.4
	steam.scale_amount_min = 0.1
	steam.scale_amount_max = 0.22
	var squad := QuadMesh.new()
	squad.size = Vector2(0.24, 0.24)
	steam.mesh = squad
	steam.material_override = InnMesh.soft_material(Color(0.95, 0.95, 0.9), 0.32)
	steam.position.y = 0.98
	add_child(steam)


func _process(dt: float) -> void:
	_t += dt
	# P1-3：灶火 6Hz / 0.95–1.05 缩放
	if flames != null:
		var f := 0.95 + 0.05 * sin(_t * TAU * 6.0)
		flames.scale = Vector3(1.0, f, 1.0)
	if fire_glow != null:
		var g := 1.0 + 0.08 * sin(_t * TAU * 6.0 + 0.7)
		fire_glow.scale = Vector3(1.6 * g, 1.6 * g, 1.6 * g)
	if steam != null:
		steam.emitting = main != null and main.sim.state == "cooking"


func is_available() -> bool:
	return true


func get_prompt() -> String:
	return "烹饪"


func get_focus_position() -> Vector3:
	return global_position + Vector3(0, 0.9, 0)


func interact(_player) -> void:
	if main != null:
		main.open_cooking()
