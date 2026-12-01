extends Node3D
## 鸡舍：两只程序化小鸡 + 每 12 秒产一枚鸡蛋（参考视频里的鸡舍/动物围栏抽象化）。

const EGG_TIME := 12.0

var main
var sim
var egg_timer := 0.0
var egg_ready := true
var egg_mesh: MeshInstance3D
var egg_glow: CPUParticles3D
var chickens: Array[Node3D] = []
var _t := 0.0


func setup(p_main) -> void:
	main = p_main
	sim = main.sim
	add_to_group("interactable")
	egg_ready = true
	_build()


func _build() -> void:
	# 鸡舍主体
	var st := InnMesh.builder()
	for x in [-0.5, 0.5]:
		for z in [-0.4, 0.4]:
			InnMesh.add_box(st, Vector3(x, 0.18, z), Vector3(0.08, 0.36, 0.08), Color("#7a5230"))
	InnMesh.add_box(st, Vector3(0, 0.56, 0), Vector3(1.25, 0.6, 0.95), Color("#a8744a"))
	InnMesh.add_roof(st, Vector3(0, 0.86, 0), Vector3(1.4, 0.42, 1.1), Color("#8a5a38"))
	InnMesh.add_box(st, Vector3(0, 0.5, 0.49), Vector3(0.34, 0.42, 0.04), Color("#4a3726"))
	InnMesh.add_box(st, Vector3(0, 0.32, 0.5), Vector3(0.7, 0.05, 0.18), Color("#8a6a44"))
	# 围栏
	for i in 5:
		var x := -1.35 + i * 0.675
		InnMesh.add_box(st, Vector3(x, 0.22, 1.05), Vector3(0.06, 0.44, 0.06), Color("#9a7448"))
		InnMesh.add_box(st, Vector3(x, 0.22, -0.95), Vector3(0.06, 0.44, 0.06), Color("#9a7448"))
	for i in 2:
		InnMesh.add_box(st, Vector3(1.55, 0.22, -0.3 + i * 0.7), Vector3(0.06, 0.44, 0.06), Color("#9a7448"))
	InnMesh.add_box(st, Vector3(0, 0.36, 1.05), Vector3(2.7, 0.05, 0.05), Color("#8a6a44"))
	InnMesh.add_box(st, Vector3(0, 0.2, 1.05), Vector3(2.7, 0.05, 0.05), Color("#8a6a44"))
	InnMesh.add_box(st, Vector3(0, 0.36, -0.95), Vector3(2.7, 0.05, 0.05), Color("#8a6a44"))
	var coop := InnMesh.mesh_node(InnMesh.finish(st), "Coop")
	add_child(coop)
	var shadow := InnMesh.blob_shadow(1.5)
	shadow.position.y = 0.004
	add_child(shadow)

	for i in 2:
		var chicken := _make_chicken()
		chicken.position = Vector3(-0.7 + i * 1.4, 0.0, 0.35 + i * 0.25)
		chicken.rotation.y = float(i) * 1.7
		add_child(chicken)
		chickens.append(chicken)

	# 鸡蛋
	var est := InnMesh.builder()
	InnMesh.add_cyl(est, Vector3(0, 0.06, 0), 0.07, 0.12, Color("#f0dfae"), 8)
	egg_mesh = InnMesh.mesh_node(InnMesh.finish(est), "Egg")
	egg_mesh.position = Vector3(1.1, 0.34, 0.0)
	add_child(egg_mesh)
	egg_glow = CPUParticles3D.new()
	egg_glow.amount = 6
	egg_glow.lifetime = 1.0
	egg_glow.one_shot = false
	egg_glow.emitting = true
	egg_glow.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	egg_glow.emission_sphere_radius = 0.18
	egg_glow.direction = Vector3(0, 1, 0)
	egg_glow.spread = 40.0
	egg_glow.gravity = Vector3(0, 0.4, 0)
	egg_glow.initial_velocity_min = 0.05
	egg_glow.initial_velocity_max = 0.2
	egg_glow.scale_amount_min = 0.02
	egg_glow.scale_amount_max = 0.05
	var quad := QuadMesh.new()
	quad.size = Vector2(0.08, 0.08)
	egg_glow.mesh = quad
	egg_glow.material_override = InnMesh.soft_material(Color("#f2d06a"), 0.8)
	egg_glow.position = Vector3(1.1, 0.42, 0.0)
	add_child(egg_glow)


func _make_chicken() -> Node3D:
	var st := InnMesh.builder()
	InnMesh.add_box(st, Vector3(0, 0.22, 0), Vector3(0.26, 0.22, 0.36), Color("#f0e9d0"))
	InnMesh.add_box(st, Vector3(0, 0.36, 0.16), Vector3(0.16, 0.16, 0.16), Color("#f5efe0"))
	InnMesh.add_box(st, Vector3(0, 0.36, 0.26), Vector3(0.06, 0.05, 0.08), Color("#e0a244"))
	InnMesh.add_box(st, Vector3(0, 0.44, 0.16), Vector3(0.1, 0.06, 0.1), Color("#d9553f"))
	InnMesh.add_box(st, Vector3(0, 0.32, -0.2), Vector3(0.14, 0.14, 0.1), Color("#e8dcc0"))
	InnMesh.add_box(st, Vector3(-0.06, 0.06, 0), Vector3(0.04, 0.12, 0.04), Color("#c98f3a"))
	InnMesh.add_box(st, Vector3(0.06, 0.06, 0), Vector3(0.04, 0.12, 0.04), Color("#c98f3a"))
	var node := Node3D.new()
	node.name = "Chicken"
	var mi := InnMesh.mesh_node(InnMesh.finish(st), "ChickenMesh")
	node.add_child(mi)
	var shadow := InnMesh.blob_shadow(0.3)
	shadow.position.y = 0.004
	node.add_child(shadow)
	return node


func _process(dt: float) -> void:
	if main == null:
		return
	_t += dt
	for i in chickens.size():
		var c := chickens[i]
		var base := Vector3(-0.7 + i * 1.4, 0.0, 0.35 + i * 0.25)
		c.position = base + Vector3(sin(_t * 0.7 + i) * 0.28, 0.0, cos(_t * 0.5 + i * 2.0) * 0.16)
		c.rotation.y = sin(_t * 0.7 + i) * 0.6 + float(i) * 1.7
		c.get_child(0).rotation.x = maxf(0.0, sin(_t * 2.0 + i * 1.3)) * 0.25
	if main.sim.state == "playing" and not egg_ready:
		egg_timer += dt
		if egg_timer >= EGG_TIME:
			egg_ready = true
			egg_timer = 0.0
			egg_mesh.visible = true
			egg_glow.emitting = true
	if egg_mesh != null:
		egg_mesh.visible = egg_ready
		egg_mesh.rotation.y += dt * 0.8


func is_available() -> bool:
	return egg_ready


func get_prompt() -> String:
	return "收集 鸡蛋" if egg_ready else ""


func get_focus_position() -> Vector3:
	return global_position + Vector3(0.6, 0.6, 0)


func interact(_player) -> void:
	if not egg_ready:
		return
	egg_ready = false
	egg_timer = 0.0
	egg_mesh.visible = false
	egg_glow.emitting = false
	sim.add_ingredient("egg", 1)
	main.vfx.burst(global_position + Vector3(1.1, 0.5, 0), Color("#f2d06a"), 10)
	main.vfx.popup(global_position + Vector3(1.1, 1.0, 0), "+1 鸡蛋", Color("#f7e6b0"))
	main.ui.toast("收获鸡蛋 ×1")


func reset_coop() -> void:
	egg_ready = true
	egg_timer = 0.0
	if egg_mesh != null:
		egg_mesh.visible = true
	if egg_glow != null:
		egg_glow.emitting = true
