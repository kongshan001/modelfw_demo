extends Node3D
## 野花丛：采集香草，采完一丛会重新长出（参考视频里的白花/蓝花田抽象化）。

const COOLDOWN := 20.0

var main
var sim
var cooldown := 0.0
var flowers: Node3D
var sparkle: CPUParticles3D
var patch_color := Color("#f0e9d0")


func setup(p_main, color: Color) -> void:
	main = p_main
	sim = main.sim
	patch_color = color
	add_to_group("interactable")
	_build()


func _build() -> void:
	flowers = Node3D.new()
	flowers.name = "Flowers"
	add_child(flowers)
	var st := InnMesh.builder()
	for i in 7:
		var a := TAU * float(i) / 7.0 * 1.7
		var r := 0.18 + 0.32 * float(i % 3) / 2.0
		var pos := Vector3(cos(a) * r, 0.0, sin(a) * r)
		InnMesh.add_cyl(st, pos + Vector3(0, 0.16, 0), 0.02, 0.32, Color("#5c8a3a"), 5)
		InnMesh.add_box(st, pos + Vector3(0, 0.34, 0), Vector3(0.16, 0.07, 0.16), patch_color)
		InnMesh.add_box(st, pos + Vector3(0, 0.38, 0), Vector3(0.07, 0.05, 0.07), Color("#f2d06a"))
	var mi := InnMesh.mesh_node(InnMesh.finish(st), "HerbMesh")
	flowers.add_child(mi)
	var shadow := InnMesh.blob_shadow(0.62)
	shadow.position.y = 0.004
	add_child(shadow)

	sparkle = CPUParticles3D.new()
	sparkle.amount = 8
	sparkle.lifetime = 1.2
	sparkle.one_shot = false
	sparkle.emitting = true
	sparkle.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparkle.emission_sphere_radius = 0.5
	sparkle.direction = Vector3(0, 1, 0)
	sparkle.spread = 35.0
	sparkle.gravity = Vector3(0, 0.25, 0)
	sparkle.initial_velocity_min = 0.1
	sparkle.initial_velocity_max = 0.35
	sparkle.scale_amount_min = 0.03
	sparkle.scale_amount_max = 0.06
	var quad := QuadMesh.new()
	quad.size = Vector2(0.1, 0.1)
	sparkle.mesh = quad
	sparkle.material_override = InnMesh.soft_material(patch_color, 0.8)
	sparkle.position.y = 0.35
	add_child(sparkle)


func _process(dt: float) -> void:
	if main == null or main.sim.state != "playing":
		return
	if cooldown > 0.0:
		cooldown = maxf(0.0, cooldown - dt)
		var t := 1.0 - cooldown / COOLDOWN
		var s := lerpf(0.15, 1.0, clampf(t * 1.6, 0.0, 1.0))
		flowers.scale = Vector3(s, s, s)
		flowers.visible = true
	if cooldown <= 0.0:
		flowers.visible = true


func is_available() -> bool:
	return cooldown <= 0.0


func get_prompt() -> String:
	return "采集 香草" if cooldown <= 0.0 else ""


func get_focus_position() -> Vector3:
	return global_position + Vector3(0, 0.5, 0)


func interact(_player) -> void:
	if cooldown > 0.0:
		return
	var amount := 1 + (1 if sim.rng.randf() < 0.35 else 0)
	sim.add_ingredient("herb", amount)
	cooldown = COOLDOWN
	flowers.scale = Vector3(0.15, 0.15, 0.15)
	main.vfx.burst(global_position + Vector3(0, 0.4, 0), patch_color, 12)
	main.vfx.popup(global_position + Vector3(0, 0.9, 0), "+%d 香草" % amount, Color("#cfe6a8"))
	main.ui.toast("采集香草 ×%d" % amount)


func reset_patch() -> void:
	cooldown = 0.0
	if flowers != null:
		flowers.scale = Vector3.ONE
