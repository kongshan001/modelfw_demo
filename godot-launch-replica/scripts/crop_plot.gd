extends Node3D
## 菜地：浇水 → 生长 → 收获。参考视频中交互菜单「浇水 / 移除」的抽象还原（原创实现）。

const GROW_TIME := 26.0
const HARVEST_AMOUNT := 2

var main
var sim
var crop_kind := "radish"
var state := "ready"
var watered := false
var progress := 1.0
var crop_node: Node3D
var crop_mesh: MeshInstance3D
var soil_mesh: MeshInstance3D
var initial_ready := false


func setup(p_main, kind: String, start_ready: bool) -> void:
	main = p_main
	sim = main.sim
	crop_kind = kind
	initial_ready = start_ready
	state = "ready" if start_ready else "growing"
	progress = 1.0 if start_ready else 0.25
	watered = start_ready
	add_to_group("interactable")
	_build()


func _build() -> void:
	var st := InnMesh.builder()
	InnMesh.add_box(st, Vector3(0, 0.03, 0), Vector3(1.2, 0.1, 1.2), Color("#5b4632"))
	# 田垄
	for i in 3:
		InnMesh.add_box(st, Vector3(0, 0.085, -0.36 + i * 0.36), Vector3(1.06, 0.05, 0.16), Color("#6b5138"))
	soil_mesh = InnMesh.mesh_node(InnMesh.finish(st), "Soil")
	add_child(soil_mesh)

	crop_node = Node3D.new()
	crop_node.name = "Crop"
	crop_node.position.y = 0.1
	add_child(crop_node)
	crop_mesh = MeshInstance3D.new()
	crop_mesh.material_override = InnMesh.vc_material()
	crop_node.add_child(crop_mesh)
	_rebuild_crop()
	_apply_progress()


func _rebuild_crop() -> void:
	var st := InnMesh.builder()
	if crop_kind == "radish":
		InnMesh.add_box(st, Vector3(0, 0.03, 0), Vector3(0.16, 0.1, 0.16), Color("#e07a7a"))
		for i in 3:
			var a := TAU * float(i) / 3.0
			InnMesh.add_box(st, Vector3(cos(a) * 0.11, 0.2, sin(a) * 0.11), Vector3(0.1, 0.28, 0.1), Color("#6f9a4d"))
	else:
		InnMesh.add_cyl(st, Vector3(0, 0.22, 0), 0.035, 0.42, Color("#5c8a3a"), 6)
		InnMesh.add_box(st, Vector3(0, 0.28, 0), Vector3(0.5, 0.18, 0.5), Color("#6f9a4d"))
		for i in 3:
			var a := TAU * float(i) / 3.0 + 0.5
			InnMesh.add_box(st, Vector3(cos(a) * 0.16, 0.24, sin(a) * 0.16), Vector3(0.14, 0.14, 0.14), Color("#d9553f"))
	crop_mesh.mesh = InnMesh.finish(st)


func _apply_progress() -> void:
	var s := lerpf(0.22, 1.3, clampf(progress, 0.0, 1.0))
	crop_node.scale = Vector3(s, s, s)
	if soil_mesh != null:
		soil_mesh.material_override = InnMesh.vc_material()
		# 浇水后泥土变深：换一张更快识别的深色网格
		soil_mesh.visible = true


func _process(dt: float) -> void:
	if main == null or main.sim.state != "playing":
		return
	if state != "growing" or not watered:
		return
	progress = minf(1.0, progress + dt / GROW_TIME)
	_apply_progress()
	if progress >= 1.0:
		state = "ready"


func is_available() -> bool:
	return state == "ready" or (state == "growing" and not watered)


func needs_water() -> bool:
	return state == "growing" and not watered


func is_ready() -> bool:
	return state == "ready"


func _crop_name() -> String:
	return "萝卜" if crop_kind == "radish" else "番茄"


func get_prompt() -> String:
	if state == "ready":
		return "收获 " + _crop_name()
	if state == "growing" and not watered:
		return "浇水"
	return ""


func get_focus_position() -> Vector3:
	return global_position + Vector3(0, 0.55, 0)


func interact(_player) -> void:
	if state == "ready":
		sim.add_ingredient(crop_kind, HARVEST_AMOUNT)
		state = "growing"
		watered = false
		progress = 0.0
		_apply_progress()
		main.vfx.burst(global_position + Vector3(0, 0.5, 0), Color("#8fbf5a"), 12)
		main.vfx.popup(global_position + Vector3(0, 0.9, 0), "+%d %s" % [HARVEST_AMOUNT, _crop_name()], Color("#f2e3c2"))
		main.ui.toast("收获 %s ×%d" % [_crop_name(), HARVEST_AMOUNT])
	elif state == "growing" and not watered:
		watered = true
		main.vfx.burst(global_position + Vector3(0, 0.5, 0), Color("#7fc4d8"), 14)
		main.vfx.popup(global_position + Vector3(0, 0.9, 0), "浇水", Color("#9fd8e8"))


func reset_plot() -> void:
	state = "ready" if initial_ready else "growing"
	watered = initial_ready
	progress = 1.0 if initial_ready else 0.25
	_apply_progress()
