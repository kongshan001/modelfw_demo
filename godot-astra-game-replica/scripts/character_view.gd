extends Node3D
# 《星火暖屿》主角视图：原创 Q 版小岛民（草帽 + 奶白上衣 + 橄榄绿背带裤 + 小背包），
# 程序化几何拼装；只读 sim 状态做位置 / 朝向 / 走跑摆动 / 拉弓 / 吹气 / 锤屋 / 持竿。
# 不复刻参考视频里的角色造型（护目镜/红头巾/青绿背心）。

const GameSim = preload("res://scripts/game_sim.gd")

const C_SKIN := Color("f8cda6")
const C_SHIRT := Color("f4e8cd")
const C_OVERALL := Color("6e9c4a")
const C_OVERALL_D := Color("567a39")
const C_BOOT := Color("7a4b2a")
const C_HAT := Color("eccb74")
const C_HAT_BAND := Color("3c8c86")
const C_PACK := Color("8b5a34")
const C_ROLL := Color("d7a45e")
const C_EYE := Color("2a2622")
const C_ROD := Color("c99a55")
const C_ROD_D := Color("7a4b2a")

var _mats: Dictionary = {}
var _t: float = 0.0
var _yaw: float = 0.0

var body_root: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var rod: Node3D
var rod_tip: Node3D
var shadow: MeshInstance3D
var _shadow_mat: StandardMaterial3D
var _radial: GradientTexture2D


func _mat(c: Color) -> StandardMaterial3D:
	var key: String = c.to_html(true)
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	_mats[key] = m
	return m


func _mi(mesh: Mesh, color: Color, parent: Node3D, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, sc: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color)
	var b := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
	mi.transform = Transform3D(b * Basis.from_scale(sc), pos)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _sph(r: float, color: Color, parent: Node3D, pos: Vector3, sc: Vector3 = Vector3.ONE, segs: int = 10, rings: int = 5) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = segs
	m.rings = rings
	return _mi(m, color, parent, pos, Vector3.ZERO, sc)


func _cyl(top_r: float, bot_r: float, h: float, color: Color, parent: Node3D, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, segs: int = 8) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bot_r
	m.height = h
	m.radial_segments = segs
	m.rings = 1
	return _mi(m, color, parent, pos, rot_deg)


func _box(size: Vector3, color: Color, parent: Node3D, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _mi(m, color, parent, pos, rot_deg)


func build() -> void:
	body_root = Node3D.new()
	add_child(body_root)

	# 腿（摆动枢轴在髋部 y=0.34）
	leg_l = Node3D.new()
	leg_l.position = Vector3(-0.11, 0.34, 0)
	body_root.add_child(leg_l)
	leg_r = Node3D.new()
	leg_r.position = Vector3(0.11, 0.34, 0)
	body_root.add_child(leg_r)
	for leg in [leg_l, leg_r]:
		_cyl(0.075, 0.085, 0.24, C_OVERALL_D, leg, Vector3(0, -0.12, 0), Vector3.ZERO, 7)
		_box(Vector3(0.16, 0.1, 0.24), C_BOOT, leg, Vector3(0, -0.29, 0.035))

	# 躯干：奶白上衣 + 橄榄绿背带裤
	_cyl(0.19, 0.245, 0.42, C_SHIRT, body_root, Vector3(0, 0.56, 0), Vector3.ZERO, 9)
	_cyl(0.205, 0.25, 0.24, C_OVERALL, body_root, Vector3(0, 0.43, 0), Vector3.ZERO, 9)
	_box(Vector3(0.17, 0.24, 0.06), C_OVERALL, body_root, Vector3(0, 0.6, 0.2))
	_box(Vector3(0.05, 0.2, 0.05), C_OVERALL, body_root, Vector3(-0.09, 0.72, 0.19), Vector3(-8, 0, 0))
	_box(Vector3(0.05, 0.2, 0.05), C_OVERALL, body_root, Vector3(0.09, 0.72, 0.19), Vector3(-8, 0, 0))

	# 手臂（枢轴在肩 y=0.74）
	arm_l = Node3D.new()
	arm_l.position = Vector3(-0.27, 0.74, 0)
	body_root.add_child(arm_l)
	arm_r = Node3D.new()
	arm_r.position = Vector3(0.27, 0.74, 0)
	body_root.add_child(arm_r)
	for arm in [arm_l, arm_r]:
		_cyl(0.06, 0.07, 0.3, C_SHIRT, arm, Vector3(0, -0.15, 0), Vector3.ZERO, 7)
		_sph(0.075, C_SKIN, arm, Vector3(0, -0.33, 0), Vector3.ONE, 8, 4)

	# 头
	head = Node3D.new()
	head.position = Vector3(0, 0.94, 0)
	body_root.add_child(head)
	_sph(0.3, C_SKIN, head, Vector3(0, 0.06, 0), Vector3.ONE, 12, 6)
	_sph(0.036, C_EYE, head, Vector3(-0.1, 0.08, 0.27), Vector3.ONE, 6, 3)
	_sph(0.036, C_EYE, head, Vector3(0.1, 0.08, 0.27), Vector3.ONE, 6, 3)
	_sph(0.05, Color("f2a98f"), head, Vector3(-0.19, 0.0, 0.22), Vector3(1, 0.6, 0.5), 6, 3)
	_sph(0.05, Color("f2a98f"), head, Vector3(0.19, 0.0, 0.22), Vector3(1, 0.6, 0.5), 6, 3)

	# 草帽（原创造型：宽檐 + 锥顶 + 青绿帽带）
	var hat := Node3D.new()
	hat.position = Vector3(0, 0.27, 0)
	head.add_child(hat)
	_cyl(0.5, 0.52, 0.05, C_HAT, hat, Vector3(0, 0.02, 0), Vector3.ZERO, 16)
	_cyl(0.07, 0.27, 0.22, C_HAT, hat, Vector3(0, 0.14, 0), Vector3.ZERO, 12)
	_cyl(0.275, 0.275, 0.05, C_HAT_BAND, hat, Vector3(0, 0.06, 0), Vector3.ZERO, 12)

	# 小背包 + 铺盖卷
	_box(Vector3(0.34, 0.36, 0.17), C_PACK, body_root, Vector3(0, 0.6, -0.26))
	_cyl(0.08, 0.08, 0.4, C_ROLL, body_root, Vector3(0, 0.82, -0.27), Vector3(0, 0, 90), 8)
	_box(Vector3(0.3, 0.05, 0.04), Color("6e4526"), body_root, Vector3(0, 0.66, -0.35))

	# 鱼竿（仅 FISH 可见）
	rod = Node3D.new()
	rod.position = Vector3(0.3, 0.86, 0.16)
	rod.rotation.x = deg_to_rad(55.0)
	rod.visible = false
	body_root.add_child(rod)
	_cyl(0.02, 0.032, 1.6, C_ROD, rod, Vector3(0, 0, 0), Vector3.ZERO, 6)
	_cyl(0.035, 0.04, 0.3, C_ROD_D, rod, Vector3(0, -0.62, 0), Vector3.ZERO, 6)
	rod_tip = Node3D.new()
	rod_tip.position = Vector3(0, 0.8, 0)
	rod.add_child(rod_tip)

	# 假阴影
	_radial = GradientTexture2D.new()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.0)])
	_radial.gradient = g
	_radial.fill = GradientTexture2D.FILL_RADIAL
	_radial.fill_from = Vector2(0.5, 0.5)
	_radial.fill_to = Vector2(1.0, 0.5)
	_radial.width = 64
	_radial.height = 64
	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.albedo_color = Color(0.05, 0.1, 0.08, 0.26)
	_shadow_mat.albedo_texture = _radial
	_shadow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var qm := QuadMesh.new()
	qm.size = Vector2(1.15, 1.05)
	shadow = MeshInstance3D.new()
	shadow.mesh = qm
	shadow.material_override = _shadow_mat
	shadow.rotation.x = -PI / 2.0
	shadow.position = Vector3(0, 0.03, 0)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)


func get_rod_tip() -> Vector3:
	if rod_tip == null:
		return global_position + Vector3(0, 1.4, 0.5)
	return rod_tip.global_position


func update(dt: float, sim: RefCounted) -> void:
	_t += dt
	var mode: int = int(sim.mode)
	var target_pos := Vector3.ZERO
	var target_yaw: float = 0.0
	var snap: bool = false
	match mode:
		GameSim.Mode.TITLE:
			var sp: Vector2 = GameSim.PLAYER_START
			target_pos = Vector3(sp.x, GameSim.height_at(sp), sp.y)
			target_yaw = 0.0
			snap = true
		GameSim.Mode.PLAY:
			var p: Vector2 = sim.pos
			var h: float = 0.12 if sim.on_dock(p) else GameSim.height_at(p)
			target_pos = Vector3(p.x, h, p.y)
			target_yaw = atan2(sim.facing.x, sim.facing.y)
			snap = true
		GameSim.Mode.FIRE:
			var cp: Vector2 = GameSim.CAMPFIRE_POS + Vector2(-1.30, 0.78)
			target_pos = Vector3(cp.x, GameSim.height_at(GameSim.CAMPFIRE_POS), cp.y)
			target_yaw = atan2(GameSim.CAMPFIRE_POS.x + 0.3 - cp.x, GameSim.CAMPFIRE_POS.y - 0.1 - cp.y)
			snap = true
		GameSim.Mode.FISH:
			var fp := Vector2(0.6, 12.35)
			target_pos = Vector3(fp.x, 0.12, fp.y)
			target_yaw = 0.28
			snap = true
		GameSim.Mode.BUILD:
			var hp: Vector2 = GameSim.HOUSE_POS + Vector2(-0.4, 2.35)
			target_pos = Vector3(hp.x, GameSim.height_at(hp), hp.y)
			target_yaw = atan2(GameSim.HOUSE_POS.x - hp.x, GameSim.HOUSE_POS.y - hp.y)
			snap = true
		GameSim.Mode.WIN:
			var wp: Vector2 = GameSim.HOUSE_POS + Vector2(-1.7, 2.5)
			target_pos = Vector3(wp.x, GameSim.height_at(wp), wp.y)
			target_yaw = atan2(GameSim.HOUSE_POS.x - wp.x, GameSim.HOUSE_POS.y - wp.y)
			snap = true
	if snap:
		position = target_pos
		_yaw = target_yaw
		rotation.y = _yaw
	_yaw = lerp_angle(_yaw, target_yaw, clampf(dt * 12.0, 0.0, 1.0))
	rotation.y = _yaw

	var bob := 0.0
	var swing := 0.0
	if mode == GameSim.Mode.PLAY and bool(sim.moving):
		bob = absf(sin(float(sim.bob_phase))) * 0.085
		swing = sin(float(sim.bob_phase)) * 0.62
	else:
		bob = 0.012 * sin(_t * 2.2)
	body_root.position.y = bob
	leg_l.rotation.x = swing
	leg_r.rotation.x = -swing
	arm_l.rotation.x = -swing * 0.75
	arm_r.rotation.x = swing * 0.75

	rod.visible = mode == GameSim.Mode.FISH

	if mode == GameSim.Mode.FIRE:
		var step: int = int(sim.fire_step)
		var act: bool = bool(sim.blowing) if step == 3 else bool(sim.hole > 0.0 and step == 0)
		if step == 0:
			arm_l.rotation.x = -0.9 + (0.25 * sin(_t * 14.0) if float(sim.hole) > 0.0 and float(sim.hole) < 1.0 else 0.0)
			arm_r.rotation.x = -0.9
		elif step == 2:
			var pull: float = sin(_t * 22.0) * 0.35 * (1.0 if float(sim.bow_flash) > 0.0 else 0.25)
			arm_l.rotation.x = -0.7 + pull
			arm_r.rotation.x = -0.7 - pull
		elif step == 3:
			arm_l.rotation.x = -0.55
			arm_r.rotation.x = -0.55 + (0.12 * sin(_t * 9.0) if act else 0.0)
			head.rotation.x = 0.12 if act else 0.04
		elif step == 4:
			arm_l.rotation.x = -1.0
			arm_r.rotation.x = -1.0
		else:
			head.rotation.x = 0.08
	elif mode == GameSim.Mode.FISH:
		arm_r.rotation.x = -1.1
		arm_l.rotation.x = -0.85
		var st: int = int(sim.fish_state)
		arm_r.rotation.z = 0.12 * sin(_t * 3.0) + (0.25 if st == 2 or st == 3 else 0.0)
	elif mode == GameSim.Mode.BUILD:
		if bool(sim.hammering):
			arm_r.rotation.x = -1.35 + 0.75 * sin(_t * 22.0)
			arm_l.rotation.x = -0.25
		else:
			arm_r.rotation.x = -0.35
			arm_l.rotation.x = -0.2
	elif mode == GameSim.Mode.WIN:
		arm_l.rotation.x = -2.6 + 0.25 * sin(_t * 6.0)
		arm_r.rotation.x = -2.6 + 0.25 * sin(_t * 6.0 + 1.2)
		bob = absf(sin(_t * 4.0)) * 0.1
		body_root.position.y = bob
	else:
		head.rotation.x = 0.0
	if mode != GameSim.Mode.FIRE:
		head.rotation.x = 0.0
	if mode != GameSim.Mode.FISH:
		arm_r.rotation.z = 0.0
