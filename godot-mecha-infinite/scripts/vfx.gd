class_name MechaVfx
extends Node3D
## 对象池 VFX：玩家子弹 / 敌弹 / 导弹（MultiMesh + 扁平数组）、粒子（MultiMesh 256）、
## 伤害数字（HUD 绘制）、加力残影（6 个池化 MeshInstance3D）。全部预分配，热循环零分配。

const PB_CAP := 64
const EB_CAP := 64
const MS_CAP := 8
const PT_CAP := 256
const DMG_CAP := 24
const GHOST_CAP := 6

var mats: GameMats

# 玩家子弹
var pb_alive: PackedByteArray = PackedByteArray()
var pb_pos: PackedVector3Array = PackedVector3Array()
var pb_vel: PackedVector3Array = PackedVector3Array()
var pb_life: PackedFloat32Array = PackedFloat32Array()
var pb_fired_total: int = 0
var pb_peak_alive: int = 0

# 敌弹
var eb_alive: PackedByteArray = PackedByteArray()
var eb_pos: PackedVector3Array = PackedVector3Array()
var eb_vel: PackedVector3Array = PackedVector3Array()
var eb_life: PackedFloat32Array = PackedFloat32Array()
var eb_dmg: PackedFloat32Array = PackedFloat32Array()
var eb_fired_total: int = 0

# 导弹（逻辑在 main，渲染池在此）
var ms_alive: PackedByteArray = PackedByteArray()
var ms_pos: PackedVector3Array = PackedVector3Array()
var ms_vel: PackedVector3Array = PackedVector3Array()
var ms_life: PackedFloat32Array = PackedFloat32Array()
var ms_target: PackedInt32Array = PackedInt32Array()
var ms_fired_total: int = 0

# 粒子
var pt_alive: PackedByteArray = PackedByteArray()
var pt_pos: PackedVector3Array = PackedVector3Array()
var pt_vel: PackedVector3Array = PackedVector3Array()
var pt_life: PackedFloat32Array = PackedFloat32Array()
var pt_maxlife: PackedFloat32Array = PackedFloat32Array()
var pt_size: PackedFloat32Array = PackedFloat32Array()
var pt_col: PackedColorArray = PackedColorArray()
var pt_grav: PackedFloat32Array = PackedFloat32Array()

# 伤害数字（HUD 读取）
var dmg_alive: PackedByteArray = PackedByteArray()
var dmg_pos: PackedVector3Array = PackedVector3Array()
var dmg_life: PackedFloat32Array = PackedFloat32Array()
var dmg_maxlife: PackedFloat32Array = PackedFloat32Array()
var dmg_val: PackedInt32Array = PackedInt32Array()
var dmg_col: PackedColorArray = PackedColorArray()
var dmg_spawned_total: int = 0

# 残影
var _ghosts: Array[MeshInstance3D] = []
var gh_alive: PackedByteArray = PackedByteArray()
var gh_life: PackedFloat32Array = PackedFloat32Array()
var gh_next: int = 0
var ghost_spawned_total: int = 0

var _pb_mm: MultiMesh
var _eb_mm: MultiMesh
var _ms_mm: MultiMesh
var _pt_mm: MultiMesh
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _hidden_xf: Transform3D = Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0.0, -500.0, 0.0))


func setup(game_mats: GameMats) -> void:
	mats = game_mats
	_rng.seed = 4242
	_init_arrays()
	_init_meshes()
	_init_ghosts()


func _init_arrays() -> void:
	pb_alive.resize(PB_CAP)
	pb_pos.resize(PB_CAP)
	pb_vel.resize(PB_CAP)
	pb_life.resize(PB_CAP)
	eb_alive.resize(EB_CAP)
	eb_pos.resize(EB_CAP)
	eb_vel.resize(EB_CAP)
	eb_life.resize(EB_CAP)
	eb_dmg.resize(EB_CAP)
	ms_alive.resize(MS_CAP)
	ms_pos.resize(MS_CAP)
	ms_vel.resize(MS_CAP)
	ms_life.resize(MS_CAP)
	ms_target.resize(MS_CAP)
	pt_alive.resize(PT_CAP)
	pt_pos.resize(PT_CAP)
	pt_vel.resize(PT_CAP)
	pt_life.resize(PT_CAP)
	pt_maxlife.resize(PT_CAP)
	pt_size.resize(PT_CAP)
	pt_col.resize(PT_CAP)
	pt_grav.resize(PT_CAP)
	dmg_alive.resize(DMG_CAP)
	dmg_pos.resize(DMG_CAP)
	dmg_life.resize(DMG_CAP)
	dmg_maxlife.resize(DMG_CAP)
	dmg_val.resize(DMG_CAP)
	dmg_col.resize(DMG_CAP)
	gh_alive.resize(GHOST_CAP)
	gh_life.resize(GHOST_CAP)
	for i in PT_CAP:
		pt_col[i] = Color(1, 1, 1, 1)


func _make_mm(mesh: ArrayMesh, cap: int) -> MultiMesh:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = cap
	for i in cap:
		mm.set_instance_color(i, Color(1, 1, 1, 1))
	mm.visible_instance_count = 0
	return mm


func _add_mm(mm: MultiMesh, node_name: String) -> MultiMeshInstance3D:
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _init_meshes() -> void:
	var white: Color = Color(1, 1, 1, 1)
	var pb_mesh: MeshBuf = MeshBuf.new()
	pb_mesh.add_octa(Transform3D(Basis(), Vector3.ZERO), 0.16, 0.16, 1.5, white)
	_pb_mm = _make_mm(MeshBuf.build_mesh(pb_mesh, mats.particle), PB_CAP)
	_add_mm(_pb_mm, "PlayerBullets")

	var eb_mesh: MeshBuf = MeshBuf.new()
	eb_mesh.add_octa(Transform3D(Basis(), Vector3.ZERO), 0.42, 0.42, 0.42, white)
	_eb_mm = _make_mm(MeshBuf.build_mesh(eb_mesh, mats.particle), EB_CAP)
	_add_mm(_eb_mm, "EnemyBullets")

	var ms_mesh: MeshBuf = MeshBuf.new()
	ms_mesh.add_octa(Transform3D(Basis(), Vector3.ZERO), 0.14, 0.14, 0.6, white)
	ms_mesh.add_octa(Transform3D(Basis(), Vector3(0, 0, 0.5)), 0.09, 0.09, 0.25, white)
	_ms_mm = _make_mm(MeshBuf.build_mesh(ms_mesh, mats.particle), MS_CAP)
	_add_mm(_ms_mm, "Missiles")

	var pt_mesh: MeshBuf = MeshBuf.new()
	pt_mesh.add_octa(Transform3D(Basis(), Vector3.ZERO), 1.0, 1.0, 1.0, white)
	_pt_mm = _make_mm(MeshBuf.build_mesh(pt_mesh, mats.particle), PT_CAP)
	_add_mm(_pt_mm, "Particles")


func _init_ghosts() -> void:
	var gm: ArrayMesh = MechaRig.build_ghost_mesh(mats.glow)
	for i in GHOST_CAP:
		var g: MeshInstance3D = MeshInstance3D.new()
		g.name = "Ghost%d" % i
		g.mesh = gm
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visible = false
		add_child(g)
		_ghosts.append(g)


# ---------------------------------------------------------------- 生成 API

func spawn_player_bullet(pos: Vector3, vel: Vector3) -> int:
	for i in PB_CAP:
		if pb_alive[i] == 0:
			pb_alive[i] = 1
			pb_pos[i] = pos
			pb_vel[i] = vel
			pb_life[i] = 0.95
			pb_fired_total += 1
			return i
	return -1


func kill_player_bullet(i: int) -> void:
	pb_alive[i] = 0


func spawn_enemy_bullet(pos: Vector3, vel: Vector3, dmg: float = 10.0, life: float = 4.0) -> int:
	for i in EB_CAP:
		if eb_alive[i] == 0:
			eb_alive[i] = 1
			eb_pos[i] = pos
			eb_vel[i] = vel
			eb_life[i] = life
			eb_dmg[i] = dmg
			eb_fired_total += 1
			return i
	return -1


func kill_enemy_bullet(i: int) -> void:
	eb_alive[i] = 0


func spawn_missile(pos: Vector3, vel: Vector3, target: int) -> int:
	for i in MS_CAP:
		if ms_alive[i] == 0:
			ms_alive[i] = 1
			ms_pos[i] = pos
			ms_vel[i] = vel
			ms_life[i] = 3.2
			ms_target[i] = target
			ms_fired_total += 1
			return i
	return -1


func kill_missile(i: int) -> void:
	ms_alive[i] = 0


func spawn_particle(pos: Vector3, vel: Vector3, life: float, size: float, col: Color, grav: float = 0.0) -> int:
	for i in PT_CAP:
		if pt_alive[i] == 0:
			pt_alive[i] = 1
			pt_pos[i] = pos
			pt_vel[i] = vel
			pt_life[i] = life
			pt_maxlife[i] = life
			pt_size[i] = size
			pt_col[i] = col
			pt_grav[i] = grav
			return i
	return -1


func burst(pos: Vector3, count: int, col: Color, speed: float, life: float, size: float, grav: float = 6.0) -> void:
	for k in count:
		var a: float = _rng.randf() * TAU
		var el: float = _rng.randf() * PI - PI * 0.5
		var sp: float = speed * (0.35 + _rng.randf() * 0.85)
		var dir: Vector3 = Vector3(cos(a) * cos(el), sin(el) + 0.25, sin(a) * cos(el)).normalized()
		spawn_particle(pos, dir * sp, life * (0.6 + _rng.randf() * 0.7), size * (0.6 + _rng.randf() * 0.8), col, grav)


func spawn_damage(pos: Vector3, value: int, col: Color) -> void:
	for i in DMG_CAP:
		if dmg_alive[i] == 0:
			dmg_alive[i] = 1
			dmg_pos[i] = pos
			dmg_life[i] = 0.9
			dmg_maxlife[i] = 0.9
			dmg_val[i] = value
			dmg_col[i] = col
			dmg_spawned_total += 1
			return


func spawn_ghost(xf: Transform3D) -> void:
	var i: int = gh_next
	gh_next = (gh_next + 1) % GHOST_CAP
	gh_alive[i] = 1
	gh_life[i] = 0.24
	var g: MeshInstance3D = _ghosts[i]
	g.transform = xf
	g.scale = Vector3.ONE
	g.visible = true
	ghost_spawned_total += 1


# ---------------------------------------------------------------- 更新与渲染

func update(dt: float) -> void:
	_update_player_bullets(dt)
	_update_enemy_bullets(dt)
	_update_missiles_visual(dt)
	_update_particles(dt)
	_update_damage(dt)
	_update_ghosts(dt)


func _update_player_bullets(dt: float) -> void:
	var n: int = 0
	var pb_col: Color = Color(0.8, 0.98, 1.0, 1.0)
	for i in PB_CAP:
		if pb_alive[i] == 0:
			continue
		pb_life[i] -= dt
		if pb_life[i] <= 0.0:
			pb_alive[i] = 0
			continue
		var p: Vector3 = pb_pos[i] + pb_vel[i] * dt
		pb_pos[i] = p
		var dir: Vector3 = pb_vel[i].normalized()
		var xf: Transform3D = Transform3D(Basis.looking_at(-dir, Vector3.UP), p)
		_pb_mm.set_instance_transform(n, xf)
		_pb_mm.set_instance_custom_data(n, pb_col)
		n += 1
	_pb_mm.visible_instance_count = n
	if n > pb_peak_alive:
		pb_peak_alive = n


func _update_enemy_bullets(dt: float) -> void:
	var n: int = 0
	var eb_col: Color = Color(1.0, 0.42, 0.16, 1.0)
	for i in EB_CAP:
		if eb_alive[i] == 0:
			continue
		eb_life[i] -= dt
		if eb_life[i] <= 0.0:
			eb_alive[i] = 0
			continue
		var p: Vector3 = eb_pos[i] + eb_vel[i] * dt
		eb_pos[i] = p
		var s: float = 1.0 + 0.12 * sin(float(i) * 1.7 + (4.0 - eb_life[i]) * 8.0)
		var xf: Transform3D = Transform3D(Basis().scaled(Vector3(s, s, s)), p)
		_eb_mm.set_instance_transform(n, xf)
		_eb_mm.set_instance_custom_data(n, eb_col)
		n += 1
	_eb_mm.visible_instance_count = n


func _update_missiles_visual(_dt: float) -> void:
	var n: int = 0
	var ms_col: Color = Color(1.0, 0.86, 0.45, 1.0)
	for i in MS_CAP:
		if ms_alive[i] == 0:
			continue
		var dir: Vector3 = ms_vel[i].normalized() if ms_vel[i].length_squared() > 0.001 else Vector3(0, 0, -1)
		var xf: Transform3D = Transform3D(Basis.looking_at(-dir, Vector3.UP), ms_pos[i])
		_ms_mm.set_instance_transform(n, xf)
		_ms_mm.set_instance_custom_data(n, ms_col)
		n += 1
	_ms_mm.visible_instance_count = n


func _update_particles(dt: float) -> void:
	var n: int = 0
	for i in PT_CAP:
		if pt_alive[i] == 0:
			continue
		pt_life[i] -= dt
		if pt_life[i] <= 0.0:
			pt_alive[i] = 0
			continue
		var v: Vector3 = pt_vel[i]
		v.y -= pt_grav[i] * dt
		pt_vel[i] = v
		var p: Vector3 = pt_pos[i] + v * dt
		pt_pos[i] = p
		var f: float = pt_life[i] / pt_maxlife[i]
		var s: float = pt_size[i] * (0.35 + 0.65 * f)
		var xf: Transform3D = Transform3D(Basis().scaled(Vector3(s, s, s)), p)
		var c: Color = pt_col[i]
		var out: Color = Color(c.r, c.g, c.b, clampf(f * 1.6, 0.0, 1.0))
		_pt_mm.set_instance_transform(n, xf)
		_pt_mm.set_instance_custom_data(n, out)
		n += 1
	_pt_mm.visible_instance_count = n


func _update_damage(dt: float) -> void:
	for i in DMG_CAP:
		if dmg_alive[i] == 0:
			continue
		dmg_life[i] -= dt
		if dmg_life[i] <= 0.0:
			dmg_alive[i] = 0
			continue
		var p: Vector3 = dmg_pos[i]
		p.y += dt * 2.2
		dmg_pos[i] = p


func _update_ghosts(dt: float) -> void:
	for i in GHOST_CAP:
		if gh_alive[i] == 0:
			continue
		gh_life[i] -= dt
		if gh_life[i] <= 0.0:
			gh_alive[i] = 0
			_ghosts[i].visible = false
			continue
		var f: float = gh_life[i] / 0.24
		_ghosts[i].scale = Vector3.ONE * (0.55 + 0.5 * f)


func alive_particle_count() -> int:
	var c: int = 0
	for i in PT_CAP:
		if pt_alive[i] == 1:
			c += 1
	return c


func alive_bullet_count() -> int:
	var c: int = 0
	for i in PB_CAP:
		if pb_alive[i] == 1:
			c += 1
	for i in EB_CAP:
		if eb_alive[i] == 1:
			c += 1
	return c


func reset() -> void:
	for i in PB_CAP:
		pb_alive[i] = 0
	for i in EB_CAP:
		eb_alive[i] = 0
	for i in MS_CAP:
		ms_alive[i] = 0
	for i in PT_CAP:
		pt_alive[i] = 0
	for i in DMG_CAP:
		dmg_alive[i] = 0
	for i in GHOST_CAP:
		gh_alive[i] = 0
		_ghosts[i].visible = false
	_pb_mm.visible_instance_count = 0
	_eb_mm.visible_instance_count = 0
	_ms_mm.visible_instance_count = 0
	_pt_mm.visible_instance_count = 0
