extends Node3D
## 餐桌：客人入座 / 上菜 / 吃完留下脏盘子 / 清理。参考视频里「客人点单—上菜—打扫」循环的抽象还原。

var main
var sim
var state := "free"           # free / occupied / dirty
var guest = null
var dirty_group: Node3D
var chair_local := Vector3(0, 0, 0.95)


func setup(p_main) -> void:
	main = p_main
	sim = main.sim
	add_to_group("interactable")
	_build()


func _build() -> void:
	var st := InnMesh.builder()
	# 桌面
	InnMesh.add_cyl(st, Vector3(0, 0.55, 0), 0.56, 0.08, Color("#b07a4c"), 14)
	InnMesh.add_cyl(st, Vector3(0, 0.48, 0), 0.5, 0.06, Color("#9a6a42"), 14)
	InnMesh.add_cyl(st, Vector3(0, 0.28, 0), 0.09, 0.42, Color("#7a5230"), 8)
	InnMesh.add_cyl(st, Vector3(0, 0.05, 0), 0.34, 0.06, Color("#7a5230"), 10)
	# 两把椅子（一把留给客人）
	for c in [Vector3(0, 0, 0.95), Vector3(0, 0, -0.95)]:
		InnMesh.add_box(st, c + Vector3(0, 0.3, 0), Vector3(0.34, 0.06, 0.34), Color("#a8744a"))
		InnMesh.add_box(st, c + Vector3(0, 0.5, 0.15 if c.z > 0 else -0.15), Vector3(0.34, 0.42, 0.05), Color("#a8744a"))
		for dx in [-0.13, 0.13]:
			for dz in [-0.13, 0.13]:
				InnMesh.add_box(st, c + Vector3(dx, 0.14, dz), Vector3(0.05, 0.28, 0.05), Color("#7a5230"))
	# 桌上餐具
	InnMesh.add_cyl(st, Vector3(-0.12, 0.6, 0.05), 0.13, 0.015, Color("#f0e9d0"), 10)
	InnMesh.add_cyl(st, Vector3(0.22, 0.62, -0.08), 0.05, 0.12, Color("#d9a441"), 8)
	InnMesh.add_cone(st, Vector3(0.22, 0.68, -0.08), 0.03, 0.06, Color("#ffcf6a"), 6)
	# 招牌小旗
	InnMesh.add_box(st, Vector3(0.45, 0.95, -0.42), Vector3(0.03, 0.7, 0.03), Color("#7a5230"))
	InnMesh.add_box(st, Vector3(0.58, 1.2, -0.42), Vector3(0.22, 0.16, 0.02), Color("#d9a441"))
	var table := InnMesh.mesh_node(InnMesh.finish(st), "Table")
	add_child(table)
	var shadow := InnMesh.blob_shadow(1.15)
	shadow.position.y = 0.004
	add_child(shadow)

	dirty_group = Node3D.new()
	dirty_group.name = "Dirty"
	add_child(dirty_group)
	var dst := InnMesh.builder()
	InnMesh.add_cyl(dst, Vector3(0.02, 0.605, 0.08), 0.15, 0.02, Color("#e8e2d0"), 10)
	InnMesh.add_box(dst, Vector3(0.02, 0.615, 0.08), Vector3(0.05, 0.01, 0.05), Color("#c9b98a"))
	InnMesh.add_box(dst, Vector3(0.2, 0.61, 0.16), Vector3(0.1, 0.02, 0.06), Color("#a8744a"))
	var dmesh := InnMesh.mesh_node(InnMesh.finish(dst), "DirtyPlate")
	dirty_group.add_child(dmesh)
	dirty_group.visible = false


func chair_position() -> Vector3:
	return global_position + chair_local


func face_point() -> Vector3:
	return global_position


func is_free() -> bool:
	return state == "free" and guest == null


func place_guest(g) -> void:
	guest = g
	state = "occupied"


func on_guest_left(was_served: bool) -> void:
	guest = null
	if was_served:
		state = "dirty"
		dirty_group.visible = true
	else:
		state = "free"
		dirty_group.visible = false


func reset_for_day() -> void:
	guest = null
	state = "free"
	dirty_group.visible = false


func is_available() -> bool:
	if state == "dirty":
		return true
	if state == "occupied" and guest != null and guest.state == "ordering":
		return sim.dish_count(guest.order_id) > 0
	return false


func get_prompt() -> String:
	if state == "dirty":
		return "清理餐桌"
	if state == "occupied" and guest != null and guest.state == "ordering":
		var dish_name: String = InnSim.RECIPES[guest.order_id]["name"]
		if sim.dish_count(guest.order_id) > 0:
			return "上菜 · " + dish_name
		return "需要 " + dish_name + "（先去烹饪）"
	return ""


func get_focus_position() -> Vector3:
	return global_position + Vector3(0, 0.75, 0)


func interact(_player) -> void:
	if state == "dirty":
		state = "free"
		dirty_group.visible = false
		main.vfx.burst(global_position + Vector3(0, 0.6, 0), Color("#e8e2d0"), 10)
		main.vfx.popup(global_position + Vector3(0, 1.0, 0), "干净了", Color("#cfe6a8"))
		main.ui.toast("餐桌擦干净了")
		return
	if state == "occupied" and guest != null and guest.state == "ordering":
		var order: String = guest.order_id
		if sim.dish_count(order) > 0:
			sim.dishes[order] = sim.dish_count(order) - 1
			guest.serve()
			main.vfx.burst(global_position + Vector3(0, 0.7, 0), Color("#f2d06a"), 16)
			main.vfx.popup(global_position + Vector3(0, 1.15, 0), "上菜！", Color("#ffe6a0"))
			main.ui.toast("上菜：%s" % InnSim.RECIPES[order]["name"])
		else:
			main.ui.toast("还没有做好的%s" % InnSim.RECIPES[order]["name"])
