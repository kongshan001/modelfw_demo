class_name MechaRig
extends Node3D
## 程序化拼装机甲（原创设计：白/银装甲 + 红条带/飘带 + 青色发光翼刃/能量球 + 双推进器）。
## 局部坐标：-Z 为机甲前方，+Y 向上，原点约在躯干中心（脚底约 -2.8m，头顶约 +1.7m）。
## 全部部件由 MeshBuf 程序化生成（顶点色 + 双表面：实体世界材质 / 加法发光材质）。

var C_WHITE: Color = MeshBuf.lin("#e6edf4")
var C_WHITE_D: Color = MeshBuf.lin("#b9c4d0")
var C_DARK: Color = MeshBuf.lin("#2b3648")
var C_RED: Color = MeshBuf.lin("#c62d28")
var C_GOLD: Color = MeshBuf.lin("#d8a63c")
var C_GLOW_CYAN: Color = MeshBuf.lin_a("#5fd9ff", 0.85)
var C_GLOW_CORE: Color = MeshBuf.lin_a("#b8eeff", 0.8)
var C_GLOW_BLUE: Color = MeshBuf.lin_a("#3f8dff", 0.8)

var mats: GameMats
var body: Node3D
var head: MeshInstance3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var wing_l: Node3D
var wing_r: Node3D
var wing_bl: Node3D
var wing_br: Node3D
var flame_l: MeshInstance3D
var flame_r: MeshInstance3D
var core_l: MeshInstance3D
var core_r: MeshInstance3D
var ribbon_l: Array[MeshInstance3D] = []
var ribbon_r: Array[MeshInstance3D] = []
var _phase: float = 0.0
var _recoil: float = 0.0
var _boost_vis: float = 0.0


func setup(game_mats: GameMats) -> void:
	mats = game_mats
	body = Node3D.new()
	body.name = "Body"
	add_child(body)
	_build_torso()
	_build_head()
	arm_l = _build_arm(-1.0)
	arm_r = _build_arm(1.0)
	body.add_child(arm_l)
	body.add_child(arm_r)
	leg_l = _build_leg(-1.0)
	leg_r = _build_leg(1.0)
	body.add_child(leg_l)
	body.add_child(leg_r)
	wing_l = _build_wing(-1.0, true)
	wing_r = _build_wing(1.0, true)
	wing_l.position = Vector3(-0.5, 0.62, 0.42)
	wing_r.position = Vector3(0.5, 0.62, 0.42)
	body.add_child(wing_l)
	body.add_child(wing_r)
	wing_bl = _build_wing(-1.0, false)
	wing_br = _build_wing(1.0, false)
	wing_bl.position = Vector3(-0.46, -0.18, 0.48)
	wing_br.position = Vector3(0.46, -0.18, 0.48)
	body.add_child(wing_bl)
	body.add_child(wing_br)
	_build_thrusters()
	_build_cores()
	_build_ribbons()


func _mi(parent: Node3D, mesh: ArrayMesh, pos: Vector3 = Vector3.ZERO, name_txt: String = "") -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if name_txt != "":
		mi.name = name_txt
	parent.add_child(mi)
	return mi


func _build_torso() -> void:
	var s: MeshBuf = MeshBuf.new()
	var g: MeshBuf = MeshBuf.new()
	# 胸甲
	s.add_box_c(Vector3(0, 0.55, -0.05), Vector3(1.5, 1.05, 0.95), C_WHITE)
	s.add_box_c(Vector3(0, 0.66, -0.56), Vector3(1.08, 0.66, 0.16), C_WHITE)
	s.add_box_c(Vector3(0, 0.66, -0.65), Vector3(0.34, 0.6, 0.06), C_RED)
	s.add_box_c(Vector3(-0.5, 0.66, -0.62), Vector3(0.26, 0.46, 0.06), C_DARK)
	s.add_box_c(Vector3(0.5, 0.66, -0.62), Vector3(0.26, 0.46, 0.06), C_DARK)
	# 腰腹
	s.add_box_c(Vector3(0, -0.02, 0.0), Vector3(0.86, 0.55, 0.72), C_DARK)
	s.add_box_c(Vector3(0, 0.12, 0.0), Vector3(0.5, 0.18, 0.78), C_GOLD)
	# 骨盆
	s.add_box_c(Vector3(0, -0.48, 0.0), Vector3(1.12, 0.44, 0.76), C_WHITE)
	s.add_box_c(Vector3(-0.5, -0.44, -0.36), Vector3(0.24, 0.4, 0.1), C_RED)
	s.add_box_c(Vector3(0.5, -0.44, -0.36), Vector3(0.24, 0.4, 0.1), C_RED)
	s.add_box_c(Vector3(0, -0.5, -0.4), Vector3(0.3, 0.34, 0.1), C_DARK)
	# 肩甲
	s.add_box_c(Vector3(-0.98, 0.82, 0.0), Vector3(0.58, 0.5, 0.92), C_WHITE)
	s.add_box_c(Vector3(0.98, 0.82, 0.0), Vector3(0.58, 0.5, 0.92), C_WHITE)
	s.add_box_c(Vector3(-1.0, 1.09, 0.0), Vector3(0.42, 0.08, 0.8), C_RED)
	s.add_box_c(Vector3(1.0, 1.09, 0.0), Vector3(0.42, 0.08, 0.8), C_RED)
	# 肩部后掠甲
	s.add_box_c(Vector3(-1.34, 1.05, 0.15), Vector3(0.12, 0.62, 0.72), C_WHITE, -0.35, 0.0, 0.55)
	s.add_box_c(Vector3(1.34, 1.05, 0.15), Vector3(0.12, 0.62, 0.72), C_WHITE, 0.35, 0.0, -0.55)
	# 背包
	s.add_box_c(Vector3(0, 0.62, 0.56), Vector3(0.95, 1.05, 0.46), C_DARK)
	s.add_box_c(Vector3(0, 0.85, 0.82), Vector3(0.62, 0.5, 0.12), C_WHITE_D)
	s.add_box_c(Vector3(0, 0.5, 0.8), Vector3(0.36, 0.3, 0.1), C_RED)
	# 尾翼（金色）
	s.add_box_c(Vector3(-0.2, 1.25, 0.62), Vector3(0.07, 0.5, 0.34), C_GOLD, 0.0, 0.3, 0.0)
	s.add_box_c(Vector3(0.2, 1.25, 0.62), Vector3(0.07, 0.5, 0.34), C_GOLD, 0.0, -0.3, 0.0)
	# 领口
	s.add_box_c(Vector3(0, 1.08, -0.02), Vector3(0.62, 0.2, 0.58), C_DARK)
	# 侧裙甲
	s.add_box_c(Vector3(-0.72, -0.35, 0.0), Vector3(0.16, 0.68, 0.62), C_WHITE, 0.0, 0.0, 0.16)
	s.add_box_c(Vector3(0.72, -0.35, 0.0), Vector3(0.16, 0.68, 0.62), C_WHITE, 0.0, 0.0, -0.16)
	s.add_box_c(Vector3(-0.72, -0.22, -0.34), Vector3(0.12, 0.3, 0.08), C_RED, 0.0, 0.0, 0.16)
	s.add_box_c(Vector3(0.72, -0.22, -0.34), Vector3(0.12, 0.3, 0.08), C_RED, 0.0, 0.0, -0.16)
	# 胸口小灯
	g.add_box_c(Vector3(0, 0.98, -0.5), Vector3(0.22, 0.07, 0.06), C_GLOW_CYAN)
	_mi(body, MeshBuf.build_mesh(s, mats.world, g, mats.glow), Vector3.ZERO, "Torso")


func _build_head() -> void:
	var s: MeshBuf = MeshBuf.new()
	var g: MeshBuf = MeshBuf.new()
	s.add_box_c(Vector3(0, 0.05, 0.0), Vector3(0.46, 0.4, 0.5), C_WHITE)
	s.add_box_c(Vector3(0, 0.05, -0.25), Vector3(0.34, 0.28, 0.1), C_DARK)
	s.add_box_c(Vector3(0, 0.3, 0.06), Vector3(0.1, 0.16, 0.62), C_RED)
	s.add_box_c(Vector3(-0.28, 0.12, 0.04), Vector3(0.08, 0.36, 0.44), C_WHITE, 0.0, 0.0, 0.25)
	s.add_box_c(Vector3(0.28, 0.12, 0.04), Vector3(0.08, 0.36, 0.44), C_WHITE, 0.0, 0.0, -0.25)
	s.add_box_c(Vector3(0, 0.34, 0.22), Vector3(0.07, 0.3, 0.3), C_GOLD)
	g.add_box_c(Vector3(0, 0.05, -0.31), Vector3(0.3, 0.08, 0.04), C_GLOW_CYAN)
	head = _mi(body, MeshBuf.build_mesh(s, mats.world, g, mats.glow), Vector3(0, 1.3, -0.04), "Head")


func _build_arm(sx: float) -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = "ArmL" if sx < 0.0 else "ArmR"
	node.position = Vector3(1.04 * sx, 0.42, 0.0)
	var s: MeshBuf = MeshBuf.new()
	var g: MeshBuf = MeshBuf.new()
	s.add_box_c(Vector3(0.0, 0.0, 0.0), Vector3(0.42, 0.44, 0.48), C_DARK)
	s.add_box_c(Vector3(0.06 * sx, -0.36, 0.04), Vector3(0.36, 0.72, 0.42), C_WHITE, 0.0, 0.0, -0.08 * sx)
	s.add_box_c(Vector3(0.2 * sx, -0.32, -0.16), Vector3(0.06, 0.4, 0.3), C_RED)
	s.add_box_c(Vector3(0.05 * sx, -0.76, -0.02), Vector3(0.3, 0.26, 0.38), C_DARK)
	s.add_box_c(Vector3(0.05 * sx, -1.16, -0.16), Vector3(0.34, 0.92, 0.5), C_WHITE)
	s.add_box_c(Vector3(0.05 * sx, -1.16, -0.43), Vector3(0.2, 0.62, 0.06), C_RED)
	s.add_box_c(Vector3(0.05 * sx, -1.18, 0.1), Vector3(0.26, 0.6, 0.1), C_DARK)
	var bar_xf: Transform3D = Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0)), Vector3(0.05 * sx, -1.3, -0.46))
	s.add_cyl(bar_xf, 0.11, 0.09, 0.95, 8, C_DARK)
	s.add_box_c(Vector3(0.05 * sx, -1.3, -1.05), Vector3(0.18, 0.14, 0.12), C_GOLD)
	g.add_octa(Transform3D(Basis(), Vector3(0.05 * sx, -1.3, -1.42)), 0.07, 0.07, 0.12, C_GLOW_CYAN)
	_mi(node, MeshBuf.build_mesh(s, mats.world, g, mats.glow))
	return node


func _build_leg(sx: float) -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = "LegL" if sx < 0.0 else "LegR"
	node.position = Vector3(0.42 * sx, -0.72, 0.0)
	var s: MeshBuf = MeshBuf.new()
	var g: MeshBuf = MeshBuf.new()
	s.add_box_c(Vector3(0, -0.42, 0.0), Vector3(0.42, 0.86, 0.52), C_WHITE)
	s.add_box_c(Vector3(0.16 * sx, -0.42, 0.0), Vector3(0.1, 0.6, 0.46), C_RED)
	s.add_box_c(Vector3(0, -0.42, 0.24), Vector3(0.3, 0.62, 0.1), C_DARK)
	s.add_box_c(Vector3(0, -0.92, -0.02), Vector3(0.4, 0.32, 0.5), C_DARK)
	s.add_box_c(Vector3(0, -0.9, -0.3), Vector3(0.28, 0.36, 0.14), C_WHITE)
	s.add_box_c(Vector3(0, -0.78, -0.34), Vector3(0.2, 0.12, 0.1), C_RED)
	s.add_box_c(Vector3(0, -1.42, 0.02), Vector3(0.4, 0.86, 0.52), C_WHITE)
	s.add_box_c(Vector3(0, -1.42, -0.26), Vector3(0.24, 0.5, 0.08), C_DARK)
	s.add_box_c(Vector3(0.17 * sx, -1.4, 0.02), Vector3(0.08, 0.5, 0.4), C_RED)
	s.add_box_c(Vector3(0, -1.36, 0.3), Vector3(0.3, 0.62, 0.16), C_DARK)
	s.add_box_c(Vector3(0, -1.92, -0.1), Vector3(0.46, 0.24, 0.95), C_DARK)
	s.add_box_c(Vector3(0, -1.86, -0.52), Vector3(0.4, 0.26, 0.36), C_WHITE)
	g.add_box_c(Vector3(0, -1.82, 0.34), Vector3(0.18, 0.1, 0.08), C_GLOW_CYAN)
	_mi(node, MeshBuf.build_mesh(s, mats.world, g, mats.glow))
	return node


func _build_wing(sx: float, big: bool) -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = ("WingL" if sx < 0.0 else "WingR") + ("Big" if big else "Small")
	var s: MeshBuf = MeshBuf.new()
	var g: MeshBuf = MeshBuf.new()
	var l: float = 3.4 if big else 2.0
	s.add_box_c(Vector3(sx * l * 0.28, 0.06, 0.14), Vector3(l * 0.56, 0.14, 0.62), C_WHITE, sx * -0.18, 0.0, sx * 0.06)
	s.add_box_c(Vector3(sx * l * 0.68, 0.13, 0.42), Vector3(l * 0.44, 0.11, 0.44), C_WHITE, sx * -0.30, 0.0, sx * 0.10)
	s.add_box_c(Vector3(sx * l * 0.98, 0.2, 0.74), Vector3(l * 0.30, 0.08, 0.26), C_WHITE_D, sx * -0.42, 0.0, sx * 0.13)
	g.add_box_c(Vector3(sx * l * 0.32, 0.14, -0.12), Vector3(l * 0.62, 0.05, 0.09), C_GLOW_CYAN, sx * -0.18, 0.0, sx * 0.06)
	g.add_box_c(Vector3(sx * l * 0.72, 0.21, 0.14), Vector3(l * 0.46, 0.045, 0.08), C_GLOW_CYAN, sx * -0.30, 0.0, sx * 0.10)
	g.add_box_c(Vector3(sx * l * 1.02, 0.27, 0.42), Vector3(l * 0.30, 0.04, 0.07), C_GLOW_CYAN, sx * -0.42, 0.0, sx * 0.13)
	s.add_box_c(Vector3(sx * 0.1, 0.02, 0.1), Vector3(0.34, 0.3, 0.48), C_DARK)
	_mi(node, MeshBuf.build_mesh(s, mats.world, g, mats.glow))
	return node


func _build_thrusters() -> void:
	var s: MeshBuf = MeshBuf.new()
	var g: MeshBuf = MeshBuf.new()
	for sx in [-1.0, 1.0]:
		var o: Vector3 = Vector3(0.32 * sx, -0.32, 0.78)
		var xf: Transform3D = Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0.0, 0.0)), o)
		s.add_cyl(xf, 0.24, 0.28, 0.55, 8, C_DARK)
		s.add_box_c(o + Vector3(0.0, 0.18, 0.02), Vector3(0.5, 0.3, 0.42), C_WHITE)
		g.add_octa(Transform3D(Basis(), o + Vector3(0.0, 0.0, 0.56)), 0.2, 0.2, 0.08, C_GLOW_CYAN)
	_mi(body, MeshBuf.build_mesh(s, mats.world, g, mats.glow), Vector3.ZERO, "Thrusters")
	var fm: ArrayMesh = _build_flame_mesh()
	flame_l = _mi(body, fm, Vector3(-0.32, -0.32, 1.38), "FlameL")
	flame_r = _mi(body, fm, Vector3(0.32, -0.32, 1.38), "FlameR")


func _build_flame_mesh() -> ArrayMesh:
	var g: MeshBuf = MeshBuf.new()
	var b1: Basis = Basis.from_euler(Vector3(PI * 0.5, 0.0, 0.0))
	g.add_cone(Transform3D(b1, Vector3.ZERO), 0.24, 1.4, 7, C_GLOW_BLUE)
	g.add_cone(Transform3D(b1, Vector3(0.0, 0.0, 0.05)), 0.13, 0.8, 6, C_GLOW_CORE)
	return MeshBuf.build_mesh(null, mats.world, g, mats.glow)


func _build_cores() -> void:
	var g: MeshBuf = MeshBuf.new()
	g.add_sphere(Transform3D(Basis(), Vector3.ZERO), 0.2, 7, 4, C_GLOW_CORE)
	g.add_sphere(Transform3D(Basis(), Vector3.ZERO), 0.29, 7, 4, C_GLOW_CYAN)
	var m: ArrayMesh = MeshBuf.build_mesh(null, mats.world, g, mats.glow)
	var s: MeshBuf = MeshBuf.new()
	var b: MeshBuf = MeshBuf.new()
	core_l = _mi(body, m, Vector3(-0.26, 0.98, 0.84), "CoreL")
	core_r = _mi(body, m, Vector3(0.26, 0.98, 0.84), "CoreR")
	# 背部的小型白色护圈
	s.add_box_c(Vector3(-0.26, 0.98, 0.72), Vector3(0.42, 0.42, 0.12), C_WHITE_D)
	s.add_box_c(Vector3(0.26, 0.98, 0.72), Vector3(0.42, 0.42, 0.12), C_WHITE_D)
	_mi(body, MeshBuf.build_mesh(s, mats.world, b, mats.glow), Vector3.ZERO, "CoreRings")


func _build_ribbons() -> void:
	var red_mesh: ArrayMesh = _ribbon_mesh(false)
	var tip_mesh: ArrayMesh = _ribbon_mesh(true)
	for sx in [-1.0, 1.0]:
		for i in 3:
			var mi: MeshInstance3D = _mi(body, tip_mesh if i == 2 else red_mesh, Vector3.ZERO, "Ribbon")
			if sx < 0.0:
				ribbon_l.append(mi)
			else:
				ribbon_r.append(mi)


func _ribbon_mesh(tip: bool) -> ArrayMesh:
	var s: MeshBuf = MeshBuf.new()
	s.add_box_c(Vector3(0, 0, 0.39), Vector3(0.08, 0.035, 0.78), C_RED)
	if tip:
		s.add_box_c(Vector3(0, 0, 0.74), Vector3(0.11, 0.05, 0.14), C_GOLD)
	return MeshBuf.build_mesh(s, mats.world)


static func build_ghost_mesh(mat_glow: Material) -> ArrayMesh:
	var g: MeshBuf = MeshBuf.new()
	var c: Color = MeshBuf.lin_a("#4fc8f5", 0.30)
	var c2: Color = MeshBuf.lin_a("#8fe2ff", 0.34)
	g.add_box_c(Vector3(0, 0.3, 0.0), Vector3(1.6, 1.4, 1.0), c)
	g.add_box_c(Vector3(0, 0.2, 0.1), Vector3(0.6, 2.4, 0.6), c)
	g.add_box_c(Vector3(-2.0, 0.5, 0.6), Vector3(3.2, 0.16, 0.7), c2, -0.3, 0.0, 0.0)
	g.add_box_c(Vector3(2.0, 0.5, 0.6), Vector3(3.2, 0.16, 0.7), c2, 0.3, 0.0, 0.0)
	return MeshBuf.build_mesh(null, null, g, mat_glow)


func muzzle_pos(side: float) -> Vector3:
	# side = -1 左 / +1 右；炮口在机甲局部 (±1.04, -0.92, -1.75)
	return global_transform * Vector3(1.04 * side, -0.92, -1.75)


func update_pose(dt: float, t: float, speed_frac: float, boost_frac: float, turn: float, firing: bool, moving: float, jump_frac: float) -> void:
	_boost_vis = lerpf(_boost_vis, boost_frac, clampf(dt * 8.0, 0.0, 1.0))
	_recoil = maxf(0.0, _recoil - dt * 6.0)
	if firing:
		_recoil = 0.7
	var k: float = clampf(dt * 9.0, 0.0, 1.0)
	body.position.y = sin(t * 2.3) * 0.10 + sin(t * 3.7) * 0.035 + jump_frac * 0.15
	var target_pitch: float = -0.16 * speed_frac - 0.14 * _boost_vis + 0.12 * jump_frac
	body.rotation.x = lerpf(body.rotation.x, target_pitch, k)
	body.rotation.z = lerpf(body.rotation.z, clampf(-turn * 0.30, -0.38, 0.38), k)
	body.rotation.y = sin(t * 0.9) * 0.025
	_phase += dt * (3.0 + speed_frac * 9.0)
	var swing: float = 0.30 * moving * (1.0 - _boost_vis * 0.5)
	var leg_base: float = -0.34 - 0.16 * speed_frac - 0.2 * _boost_vis
	leg_l.rotation.x = leg_base + sin(_phase) * swing
	leg_r.rotation.x = leg_base - sin(_phase) * swing
	leg_l.rotation.z = 0.05
	leg_r.rotation.z = -0.05
	var arm_base: float = 0.28 + _recoil * 0.10 - 0.10 * speed_frac
	arm_l.rotation.x = arm_base
	arm_r.rotation.x = arm_base
	arm_l.position.z = _recoil * 0.07
	arm_r.position.z = _recoil * 0.07
	var flare: float = 0.20 + _boost_vis * 0.26
	wing_l.rotation.z = -flare
	wing_r.rotation.z = flare
	wing_l.rotation.y = 0.16 - _boost_vis * 0.10
	wing_r.rotation.y = -0.16 + _boost_vis * 0.10
	wing_l.rotation.x = 0.12 - _boost_vis * 0.08
	wing_r.rotation.x = 0.12 - _boost_vis * 0.08
	wing_bl.rotation.z = -0.26 - _boost_vis * 0.14
	wing_br.rotation.z = 0.26 + _boost_vis * 0.14
	var flame_len: float = 0.45 + speed_frac * 0.9 + _boost_vis * 1.4 + 0.10 * sin(t * 42.0)
	var fs: Vector3 = Vector3(1.0, 1.0, flame_len)
	flame_l.scale = fs
	flame_r.scale = fs
	var pulse: float = 1.0 + 0.08 * sin(t * 5.5)
	core_l.scale = Vector3.ONE * pulse
	core_r.scale = Vector3.ONE * (1.0 + 0.08 * sin(t * 5.5 + 1.2))
	_update_ribbon(ribbon_l, -1.0, t)
	_update_ribbon(ribbon_r, 1.0, t)
	head.rotation.y = clampf(-turn * 0.25, -0.4, 0.4)


func _update_ribbon(segs: Array[MeshInstance3D], sx: float, t: float) -> void:
	var pos: Vector3 = Vector3(0.62 * sx, 0.42, 0.58)
	for i in segs.size():
		var ax: float = sin(t * 5.2 + i * 1.15 + sx * 0.6) * 0.38 - 0.12
		var ay: float = sin(t * 4.1 + i * 0.9) * 0.42 + sx * 0.18
		var dir: Vector3 = Vector3(sin(ay), ax, cos(ay)).normalized()
		if dir.z < 0.25:
			dir.z = 0.25
			dir = dir.normalized()
		var seg: MeshInstance3D = segs[i]
		seg.position = pos + dir * 0.39
		seg.basis = Basis.looking_at(-dir, Vector3.UP)
		pos = pos + dir * 0.78
