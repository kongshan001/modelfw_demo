class_name EnemyView
extends Node3D
## 敌机渲染：3 种类型各 1 个 MultiMesh（无人机 16 / 炮塔 8 / 敌机甲 6），
## 逐实例 INSTANCE_CUSTOM.r 做命中闪白；逻辑数组在 main.gd。

const CAP_DRONE := 16
const CAP_TURRET := 8
const CAP_MECH := 6

var mats: GameMats
var C_DARK: Color = MeshBuf.lin("#2f3542")
var C_GREY: Color = MeshBuf.lin("#7b8794")
var C_RED: Color = MeshBuf.lin("#a8322a")
var C_GLOW_ORANGE: Color = MeshBuf.lin_a("#ff6a35", 1.0)
var C_GLOW_YELLOW: Color = MeshBuf.lin_a("#ffd36b", 1.0)

var _mm_drone: MultiMesh
var _mm_turret: MultiMesh
var _mm_mech: MultiMesh
var _n_drone: int = 0
var _n_turret: int = 0
var _n_mech: int = 0
var _flash_col: Color = Color(0, 0, 0, 1)


func setup(game_mats: GameMats) -> void:
	mats = game_mats
	_mm_drone = _add_type("Drones", _build_drone(), CAP_DRONE)
	_mm_turret = _add_type("Turrets", _build_turret(), CAP_TURRET)
	_mm_mech = _add_type("EnemyMechs", _build_mech(), CAP_MECH)


func _add_type(node_name: String, mesh: ArrayMesh, cap: int) -> MultiMesh:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = cap
	for i in cap:
		mm.set_instance_color(i, Color(1, 1, 1, 1))
	mm.visible_instance_count = 0
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return mm


func _build_drone() -> ArrayMesh:
	var s: MeshBuf = MeshBuf.new()
	var g: MeshBuf = MeshBuf.new()
	s.add_octa(Transform3D(Basis(), Vector3.ZERO), 0.55, 0.34, 0.9, C_DARK)
	s.add_box_c(Vector3(0, 0.24, 0.05), Vector3(0.5, 0.18, 0.9), C_RED)
	s.add_box_c(Vector3(-0.85, 0.06, 0.12), Vector3(1.0, 0.08, 0.46), C_GREY, -0.35, 0.0, 0.28)
	s.add_box_c(Vector3(0.85, 0.06, 0.12), Vector3(1.0, 0.08, 0.46), C_GREY, 0.35, 0.0, -0.28)
	s.add_box_c(Vector3(-1.28, 0.18, 0.28), Vector3(0.14, 0.12, 0.3), C_RED)
	s.add_box_c(Vector3(1.28, 0.18, 0.28), Vector3(0.14, 0.12, 0.3), C_RED)
	s.add_box_c(Vector3(0, 0.02, 0.85), Vector3(0.12, 0.1, 0.5), C_DARK)
	g.add_octa(Transform3D(Basis(), Vector3(0, 0.02, -0.78)), 0.16, 0.12, 0.14, C_GLOW_ORANGE)
	g.add_box_c(Vector3(-1.28, 0.18, 0.42), Vector3(0.08, 0.08, 0.08), C_GLOW_ORANGE)
	g.add_box_c(Vector3(1.28, 0.18, 0.42), Vector3(0.08, 0.08, 0.08), C_GLOW_ORANGE)
	return MeshBuf.build_mesh(s, mats.world_flash, g, mats.glow_flash)


func _build_turret() -> ArrayMesh:
	var s: MeshBuf = MeshBuf.new()
	var g: MeshBuf = MeshBuf.new()
	s.add_cyl(Transform3D(Basis(), Vector3(0, -1.2, 0)), 1.05, 0.85, 0.8, 10, C_DARK)
	s.add_cyl(Transform3D(Basis(), Vector3(0, -0.4, 0)), 0.6, 0.5, 0.55, 8, C_GREY)
	s.add_box_c(Vector3(0, 0.62, 0.0), Vector3(1.25, 0.75, 1.35), C_DARK)
	s.add_box_c(Vector3(0, 0.92, 0.1), Vector3(1.3, 0.16, 1.0), C_RED)
	s.add_box_c(Vector3(-0.4, 0.62, -0.68), Vector3(0.3, 0.5, 0.12), C_GREY)
	s.add_box_c(Vector3(0.4, 0.62, -0.68), Vector3(0.3, 0.5, 0.12), C_GREY)
	var bar: Basis = Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0))
	s.add_cyl(Transform3D(bar, Vector3(-0.32, 0.55, -0.5)), 0.14, 0.12, 1.3, 8, C_DARK)
	s.add_cyl(Transform3D(bar, Vector3(0.32, 0.55, -0.5)), 0.14, 0.12, 1.3, 8, C_DARK)
	g.add_box_c(Vector3(0, 0.78, -0.7), Vector3(0.52, 0.14, 0.08), C_GLOW_ORANGE)
	g.add_octa(Transform3D(Basis(), Vector3(0, 0.62, 0.72)), 0.16, 0.16, 0.1, C_GLOW_ORANGE)
	return MeshBuf.build_mesh(s, mats.world_flash, g, mats.glow_flash)


func _build_mech() -> ArrayMesh:
	var s: MeshBuf = MeshBuf.new()
	var g: MeshBuf = MeshBuf.new()
	# 躯干
	s.add_box_c(Vector3(0, 0.25, 0.0), Vector3(1.7, 1.25, 1.1), C_DARK)
	s.add_box_c(Vector3(0, 0.3, -0.58), Vector3(1.3, 0.8, 0.14), C_RED)
	s.add_box_c(Vector3(-0.45, 0.3, -0.63), Vector3(0.3, 0.5, 0.08), C_GREY)
	s.add_box_c(Vector3(0.45, 0.3, -0.63), Vector3(0.3, 0.5, 0.08), C_GREY)
	# 头
	s.add_box_c(Vector3(0, 1.1, -0.1), Vector3(0.55, 0.38, 0.55), C_DARK)
	s.add_box_c(Vector3(0, 1.32, 0.02), Vector3(0.12, 0.16, 0.5), C_RED)
	# 肩
	s.add_box_c(Vector3(-1.05, 0.75, 0.0), Vector3(0.6, 0.55, 0.9), C_GREY)
	s.add_box_c(Vector3(1.05, 0.75, 0.0), Vector3(0.6, 0.55, 0.9), C_GREY)
	s.add_box_c(Vector3(-1.07, 1.05, 0.0), Vector3(0.44, 0.1, 0.8), C_RED)
	s.add_box_c(Vector3(1.07, 1.05, 0.0), Vector3(0.44, 0.1, 0.8), C_RED)
	# 臂/炮
	for sx in [-1.0, 1.0]:
		s.add_box_c(Vector3(1.08 * sx, -0.2, 0.0), Vector3(0.42, 1.0, 0.5), C_DARK)
		var bar: Basis = Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0))
		s.add_cyl(Transform3D(bar, Vector3(1.08 * sx, -0.5, -0.35)), 0.15, 0.12, 1.25, 8, C_GREY)
		g.add_octa(Transform3D(Basis(), Vector3(1.08 * sx, -0.5, -1.62)), 0.09, 0.09, 0.12, C_GLOW_ORANGE)
		# 腿
		s.add_box_c(Vector3(0.45 * sx, -0.95, 0.0), Vector3(0.48, 1.0, 0.6), C_DARK)
		s.add_box_c(Vector3(0.45 * sx, -0.85, -0.33), Vector3(0.3, 0.32, 0.1), C_RED)
		s.add_box_c(Vector3(0.45 * sx, -1.55, 0.05), Vector3(0.5, 0.7, 0.65), C_GREY)
		s.add_box_c(Vector3(0.45 * sx, -1.82, -0.12), Vector3(0.58, 0.22, 1.0), C_DARK)
	# 背包
	s.add_box_c(Vector3(0, 0.5, 0.62), Vector3(1.0, 0.9, 0.4), C_GREY)
	# 发光：目镜/胸口/背喷口
	g.add_box_c(Vector3(0, 1.1, -0.39), Vector3(0.4, 0.1, 0.05), C_GLOW_ORANGE)
	g.add_box_c(Vector3(0, 0.3, -0.67), Vector3(0.3, 0.3, 0.05), C_GLOW_ORANGE)
	g.add_octa(Transform3D(Basis(), Vector3(-0.26, 0.6, 0.85)), 0.14, 0.14, 0.08, C_GLOW_YELLOW)
	g.add_octa(Transform3D(Basis(), Vector3(0.26, 0.6, 0.85)), 0.14, 0.14, 0.08, C_GLOW_YELLOW)
	return MeshBuf.build_mesh(s, mats.world_flash, g, mats.glow_flash)


func begin() -> void:
	_n_drone = 0
	_n_turret = 0
	_n_mech = 0


func add_drone(xf: Transform3D, flash: float) -> void:
	if _n_drone >= CAP_DRONE:
		return
	_flash_col.r = flash
	_mm_drone.set_instance_transform(_n_drone, xf)
	_mm_drone.set_instance_custom_data(_n_drone, _flash_col)
	_n_drone += 1


func add_turret(xf: Transform3D, flash: float) -> void:
	if _n_turret >= CAP_TURRET:
		return
	_flash_col.r = flash
	_mm_turret.set_instance_transform(_n_turret, xf)
	_mm_turret.set_instance_custom_data(_n_turret, _flash_col)
	_n_turret += 1


func add_mech(xf: Transform3D, flash: float) -> void:
	if _n_mech >= CAP_MECH:
		return
	_flash_col.r = flash
	_mm_mech.set_instance_transform(_n_mech, xf)
	_mm_mech.set_instance_custom_data(_n_mech, _flash_col)
	_n_mech += 1


func end() -> void:
	_mm_drone.visible_instance_count = _n_drone
	_mm_turret.visible_instance_count = _n_turret
	_mm_mech.visible_instance_count = _n_mech


func tri_counts() -> Array:
	return [
		MeshBuf.surface_tri_count(_mm_drone.mesh as ArrayMesh),
		MeshBuf.surface_tri_count(_mm_turret.mesh as ArrayMesh),
		MeshBuf.surface_tri_count(_mm_mech.mesh as ArrayMesh),
	]
