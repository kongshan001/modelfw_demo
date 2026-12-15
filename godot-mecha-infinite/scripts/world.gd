class_name MechaWorld
extends Node3D
## 无限地图：96m 分块（16×16 格）程序化台地地形 + 确定性结构/植被/浮岛 + 云海。
## 流式：玩家周围 5×5（半径 2）块常驻；离开视野的块回收进固定 25 槽对象池；全局 3 个 MultiMesh 画树/石。
## 无每帧分配：高度/颜色只由噪声 + 整数 hash 决定；每帧只做 1 块预算的构建。

const CHUNK_SIZE := 96.0
const CHUNK_SEG := 16
const VIEW_RADIUS := 2
const POOL_SIZE := 25
const WORLD_SEED := 20261215
const CLOUD_Y := 6.0

const TREE_SLOT_CAP := 20
const BROAD_SLOT_CAP := 10
const ROCK_SLOT_CAP := 14
const MAX_TREES := POOL_SIZE * TREE_SLOT_CAP
const MAX_BROAD := POOL_SIZE * BROAD_SLOT_CAP
const MAX_ROCKS := POOL_SIZE * ROCK_SLOT_CAP

const EMPTY_COORD := Vector2i(999999, 999999)

# 线性空间色板（顶点色）
var C_GRASS_DARK: Color = MeshBuf.lin("#4f7a44")
var C_GRASS_LIGHT: Color = MeshBuf.lin("#96ac6a")
var C_ROCK_DARK: Color = MeshBuf.lin("#7d6a50")
var C_ROCK_LIGHT: Color = MeshBuf.lin("#c0a678")
var C_SNOW: Color = MeshBuf.lin("#eef3fa")
var C_STONE: Color = MeshBuf.lin("#9aa3ad")
var C_STONE_DARK: Color = MeshBuf.lin("#5e6874")
var C_GOLD: Color = MeshBuf.lin("#d9b25a")
var C_RED: Color = MeshBuf.lin("#b53a30")
var C_WALL: Color = MeshBuf.lin("#d9d2c0")
var C_ROOF: Color = MeshBuf.lin("#2f6f96")
var C_PINE: Color = MeshBuf.lin("#3e7a4f")
var C_PINE_LIGHT: Color = MeshBuf.lin("#6ca065")
var C_TRUNK: Color = MeshBuf.lin("#5a4030")
var C_GLOW_CYAN_A: Color = MeshBuf.lin_a("#5fd9ff", 1.0)
var C_GLOW_CYAN_B: Color = MeshBuf.lin_a("#bff2ff", 1.0)
var C_GLOW_WARM: Color = MeshBuf.lin_a("#ffd27a", 0.9)

var mats: GameMats

var _n_plateau: FastNoiseLite
var _n_detail: FastNoiseLite
var _n_biome: FastNoiseLite

var _slot_mesh: Array[MeshInstance3D] = []
var _slot_coord: Array[Vector2i] = []
var _slot_valid: Array[bool] = []
var _slot_features: Array[Array] = []
var _slot_pine_n: PackedInt32Array = PackedInt32Array()
var _slot_broad_n: PackedInt32Array = PackedInt32Array()
var _slot_rock_n: PackedInt32Array = PackedInt32Array()
var _free_slots: Array[int] = []
var _live: Dictionary = {}
var _pending: Array[Vector2i] = []
var _center_coord: Vector2i = EMPTY_COORD

var _pine_mm: MultiMesh
var _broad_mm: MultiMesh
var _rock_mm: MultiMesh
var _cloud: MeshInstance3D

# 统计与查询（供 HUD / smoke）
var chunks_generated_total: int = 0
var chunks_recycled_total: int = 0
var gate_list: Array[Vector3] = []
var crystal_list: Array[Vector3] = []
var pagoda_list: Array[Vector3] = []
var arch_list: Array[Vector3] = []


static func hash2i(a: int, b: int, salt: int = 0) -> int:
	var h: int = (a * 73856093) ^ (b * 19349663) ^ (salt * 83492791)
	h = h & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	h = (h ^ (h >> 16)) & 0x7fffffff
	return h


func setup(game_mats: GameMats) -> void:
	mats = game_mats
	_init_noise()
	_build_prop_meshes()
	_build_slots()
	_build_cloud()


func _init_noise() -> void:
	_n_plateau = FastNoiseLite.new()
	_n_plateau.seed = WORLD_SEED
	_n_plateau.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n_plateau.frequency = 0.0048
	_n_plateau.fractal_type = FastNoiseLite.FRACTAL_FBM
	_n_plateau.fractal_octaves = 3
	_n_plateau.fractal_gain = 0.45
	_n_plateau.fractal_lacunarity = 2.0
	_n_detail = FastNoiseLite.new()
	_n_detail.seed = WORLD_SEED + 7
	_n_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n_detail.frequency = 0.022
	_n_detail.fractal_type = FastNoiseLite.FRACTAL_FBM
	_n_detail.fractal_octaves = 2
	_n_detail.fractal_gain = 0.5
	_n_biome = FastNoiseLite.new()
	_n_biome.seed = WORLD_SEED + 31
	_n_biome.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n_biome.frequency = 0.0032
	_n_biome.fractal_type = FastNoiseLite.FRACTAL_FBM
	_n_biome.fractal_octaves = 2


# ---------------------------------------------------------------- 地形函数

func height_at(x: float, z: float) -> float:
	var a: float = _n_plateau.get_noise_2d(x, z)
	var b: float = _n_detail.get_noise_2d(x, z)
	var raw: float = a * 34.0 + b * 4.0
	var step: float = 11.0
	var q: float = floorf(raw / step)
	var fr: float = raw / step - q
	var terr: float = q * step + step * smoothstep(0.88, 1.0, fr)
	var h: float = terr + 27.0 + _n_detail.get_noise_2d(x * 2.2 + 137.0, z * 2.2 - 61.0) * 1.1
	if h < 10.0:
		h = 10.0
	return h


func normal_at(x: float, z: float) -> Vector3:
	var e: float = 1.6
	var hx: float = height_at(x + e, z) - height_at(x - e, z)
	var hz: float = height_at(x, z + e) - height_at(x, z - e)
	return Vector3(-hx, 2.0 * e, -hz).normalized()


func snow_at(x: float, z: float) -> float:
	var s: float = _n_biome.get_noise_2d(x, z)
	return clampf((s - 0.10) * 4.5, 0.0, 1.0)


func _fast_slope(wx: float, wz: float, h: float) -> float:
	# |∇h| 近似（2 次 height_at）；用于植被/岩石坡度筛选
	var dx: float = (height_at(wx + 2.0, wz) - h) * 0.5
	var dz: float = (height_at(wx, wz + 2.0) - h) * 0.5
	return absf(dx) + absf(dz)


func _pad_height(wx: float, wz: float, r: float) -> float:
	var h: float = height_at(wx, wz)
	h = maxf(h, height_at(wx + r, wz))
	h = maxf(h, height_at(wx - r, wz))
	h = maxf(h, height_at(wx, wz + r))
	h = maxf(h, height_at(wx, wz - r))
	return h


func _terrain_color(wx: float, wz: float, h: float, nr: Vector3) -> Color:
	var slope: float = 1.0 - nr.y
	var rock_t: float = smoothstep(0.12, 0.34, slope)
	var snow_t: float = snow_at(wx, wz)
	snow_t *= smoothstep(0.55, 0.25, slope)
	var nvar: float = _n_detail.get_noise_2d(wx * 0.6 + 500.0, wz * 0.6) * 0.5 + 0.5
	var fine: float = _n_detail.get_noise_2d(wx * 3.7 - 210.0, wz * 3.7 + 90.0) * 0.5 + 0.5
	var grass: Color = C_GRASS_DARK.lerp(C_GRASS_LIGHT, clampf(nvar * 0.7 + fine * 0.3, 0.0, 1.0))
	var band: float = 0.5 + 0.5 * sin(h * 1.7 + nvar * 2.0)
	var rock: Color = C_ROCK_DARK.lerp(C_ROCK_LIGHT, clampf(band * 0.7 + fine * 0.3, 0.0, 1.0))
	var top: Color = grass.lerp(C_SNOW, snow_t)
	var col: Color = top.lerp(rock, rock_t)
	var shade: float = clampf(0.86 + (h - 10.0) * 0.009, 0.86, 1.06)
	return Color(col.r * shade, col.g * shade, col.b * shade, 1.0)


# ---------------------------------------------------------------- 节点与网格池

func _build_slots() -> void:
	_slot_pine_n.resize(POOL_SIZE)
	_slot_broad_n.resize(POOL_SIZE)
	_slot_rock_n.resize(POOL_SIZE)
	for i in POOL_SIZE:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Chunk%d" % i
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_slot_mesh.append(mi)
		_slot_coord.append(EMPTY_COORD)
		_slot_valid.append(false)
		_slot_features.append([])
		_free_slots.append(i)


func _make_mm(mesh: MeshBuf, material: Material, cap: int) -> MultiMesh:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = MeshBuf.build_mesh(mesh, material)
	mm.instance_count = cap
	var hidden: Transform3D = Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0.0, -500.0, 0.0))
	for i in cap:
		mm.set_instance_transform(i, hidden)
		mm.set_instance_color(i, Color(1, 1, 1, 1))
		mm.set_instance_custom_data(i, Color(1, 1, 1, 1))
	return mm


func _build_prop_meshes() -> void:
	# 针叶树（松/杉）：树干 + 3 层圆锥
	var pine: MeshBuf = MeshBuf.new()
	pine.add_cyl(Transform3D(Basis(), Vector3.ZERO), 0.26, 0.16, 1.8, 6, C_TRUNK, false)
	pine.add_cone(Transform3D(Basis(), Vector3(0, 1.3, 0)), 1.55, 2.7, 6, C_PINE)
	pine.add_cone(Transform3D(Basis(), Vector3(0, 2.9, 0)), 1.18, 2.4, 6, C_PINE_LIGHT)
	pine.add_cone(Transform3D(Basis(), Vector3(0, 4.4, 0)), 0.82, 2.1, 6, C_PINE)
	_pine_mm = _make_mm(pine, mats.world_tint, MAX_TREES)
	var pine_node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	pine_node.name = "Pines"
	pine_node.multimesh = _pine_mm
	pine_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pine_node)

	# 阔叶树：树干 + 2 个低模球冠
	var broad: MeshBuf = MeshBuf.new()
	broad.add_cyl(Transform3D(Basis(), Vector3.ZERO), 0.34, 0.22, 2.6, 6, C_TRUNK, false)
	broad.add_sphere(Transform3D(Basis(), Vector3(0, 4.2, 0)), 2.1, 6, 3, C_GRASS_LIGHT)
	broad.add_sphere(Transform3D(Basis(), Vector3(0.9, 3.3, 0.5)), 1.5, 6, 3, C_PINE_LIGHT)
	_broad_mm = _make_mm(broad, mats.world_tint, MAX_BROAD)
	var broad_node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	broad_node.name = "Broadleaf"
	broad_node.multimesh = _broad_mm
	broad_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(broad_node)

	# 岩石：双八面体
	var rock: MeshBuf = MeshBuf.new()
	rock.add_octa(Transform3D(Basis(Vector3.UP, 0.4), Vector3(0, 0.5, 0)), 1.3, 0.8, 1.1, C_ROCK_LIGHT)
	rock.add_octa(Transform3D(Basis(Vector3.UP, 1.1), Vector3(0.7, 0.3, -0.4)), 0.7, 0.45, 0.6, C_ROCK_DARK)
	_rock_mm = _make_mm(rock, mats.world_tint, MAX_ROCKS)
	var rock_node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	rock_node.name = "Rocks"
	rock_node.multimesh = _rock_mm
	rock_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rock_node)


func _build_cloud() -> void:
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(1100.0, 1100.0)
	pm.subdivide_width = 1
	pm.subdivide_depth = 1
	_cloud = MeshInstance3D.new()
	_cloud.name = "CloudSea"
	_cloud.mesh = pm
	_cloud.material_override = mats.cloud
	_cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cloud.position = Vector3(0.0, CLOUD_Y, 0.0)
	add_child(_cloud)


func update_cloud(player_pos: Vector3) -> void:
	_cloud.position = Vector3(player_pos.x, CLOUD_Y, player_pos.z)
	_cloud.visible = true


# ---------------------------------------------------------------- 分块流式

func chunk_of(pos: Vector3) -> Vector2i:
	return Vector2i(int(floorf(pos.x / CHUNK_SIZE)), int(floorf(pos.z / CHUNK_SIZE)))


func live_count() -> int:
	return _live.size()


func pending_count() -> int:
	return _pending.size()


func has_chunk(coord: Vector2i) -> bool:
	return _live.has(coord)


func slot_of(coord: Vector2i) -> int:
	return int(_live.get(coord, -1))


func _desired_coords(center: Vector2i) -> Array[Vector2i]:
	var list: Array[Vector2i] = []
	for dz in range(-VIEW_RADIUS, VIEW_RADIUS + 1):
		for dx in range(-VIEW_RADIUS, VIEW_RADIUS + 1):
			list.append(Vector2i(center.x + dx, center.y + dz))
	list.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da: int = (a.x - center.x) * (a.x - center.x) + (a.y - center.y) * (a.y - center.y)
		var db: int = (b.x - center.x) * (b.x - center.x) + (b.y - center.y) * (b.y - center.y)
		if da == db:
			return (a.x * 31 + a.y) < (b.x * 31 + b.y)
		return da < db)
	return list


func prime_at(pos: Vector3) -> void:
	_live.clear()
	_pending.clear()
	_free_slots.clear()
	for i in POOL_SIZE:
		_slot_valid[i] = false
		_slot_coord[i] = EMPTY_COORD
		_slot_mesh[i].visible = false
		_slot_mesh[i].mesh = null
		_slot_features[i] = []
		_hide_slice(_pine_mm, i, TREE_SLOT_CAP, 0)
		_hide_slice(_broad_mm, i, BROAD_SLOT_CAP, 0)
		_hide_slice(_rock_mm, i, ROCK_SLOT_CAP, 0)
		_slot_pine_n[i] = 0
		_slot_broad_n[i] = 0
		_slot_rock_n[i] = 0
		_free_slots.append(i)
	_center_coord = chunk_of(pos)
	var coords: Array[Vector2i] = _desired_coords(_center_coord)
	for c in coords:
		var slot: int = _free_slots.pop_back()
		_build_chunk(slot, c.x, c.y)
		_slot_coord[slot] = c
		_slot_valid[slot] = true
		_live[c] = slot
		chunks_generated_total += 1
	_rebuild_features()


func _hide_slice(mm: MultiMesh, slot: int, cap: int, from_i: int) -> void:
	var hidden: Transform3D = Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0.0, -500.0, 0.0))
	var base: int = slot * cap
	for i in range(from_i, cap):
		mm.set_instance_transform(base + i, hidden)


func _refresh_plan(center: Vector2i) -> void:
	# 回收视野外的块
	var outside: Array[Vector2i] = []
	for c in _live.keys():
		var coord: Vector2i = c
		if absi(coord.x - center.x) > VIEW_RADIUS or absi(coord.y - center.y) > VIEW_RADIUS:
			outside.append(coord)
	for coord in outside:
		var slot: int = int(_live[coord])
		_live.erase(coord)
		_slot_valid[slot] = false
		_slot_coord[slot] = EMPTY_COORD
		_slot_mesh[slot].visible = false
		_slot_mesh[slot].mesh = null
		_slot_features[slot] = []
		_hide_slice(_pine_mm, slot, TREE_SLOT_CAP, 0)
		_hide_slice(_broad_mm, slot, BROAD_SLOT_CAP, 0)
		_hide_slice(_rock_mm, slot, ROCK_SLOT_CAP, 0)
		_slot_pine_n[slot] = 0
		_slot_broad_n[slot] = 0
		_slot_rock_n[slot] = 0
		_free_slots.append(slot)
		chunks_recycled_total += 1
	# 重新排列待建队列（近的先建）
	_pending.clear()
	var coords: Array[Vector2i] = _desired_coords(center)
	for c in coords:
		if not _live.has(c):
			_pending.append(c)


func update_streaming(pos: Vector3, budget: int = 1) -> int:
	var center: Vector2i = chunk_of(pos)
	if center != _center_coord:
		_center_coord = center
		_refresh_plan(center)
	var built: int = 0
	while built < budget and _pending.size() > 0:
		var coord: Vector2i = _pending.pop_front()
		if _live.has(coord):
			continue
		var slot: int = -1
		if _free_slots.size() > 0:
			slot = _free_slots.pop_back()
		else:
			# 没有空槽时回收最远的 live 块（正常流程不会走到这里）
			var far_coord: Vector2i = EMPTY_COORD
			var best: int = -1
			for c in _live.keys():
				var cc: Vector2i = c
				var d: int = absi(cc.x - center.x) + absi(cc.y - center.y)
				if d > best:
					best = d
					far_coord = cc
			if far_coord == EMPTY_COORD:
				break
			slot = int(_live[far_coord])
			_live.erase(far_coord)
			_slot_valid[slot] = false
			chunks_recycled_total += 1
		_build_chunk(slot, coord.x, coord.y)
		_slot_coord[slot] = coord
		_slot_valid[slot] = true
		_live[coord] = slot
		chunks_generated_total += 1
		built += 1
	if built > 0:
		_rebuild_features()
	return built


func _rebuild_features() -> void:
	gate_list.clear()
	crystal_list.clear()
	pagoda_list.clear()
	arch_list.clear()
	for slot in POOL_SIZE:
		if not _slot_valid[slot]:
			continue
		var feats: Array = _slot_features[slot]
		for f in feats:
			var ftype: int = int(f[0])
			var fpos: Vector3 = f[1]
			if ftype == 0:
				gate_list.append(fpos)
			elif ftype == 1:
				crystal_list.append(fpos)
			elif ftype == 2:
				pagoda_list.append(fpos)
			elif ftype == 3:
				arch_list.append(fpos)


# ---------------------------------------------------------------- 分块构建

func _build_chunk(slot: int, cx: int, cz: int) -> void:
	var ox: float = float(cx) * CHUNK_SIZE
	var oz: float = float(cz) * CHUNK_SIZE
	var solid: MeshBuf = MeshBuf.new()
	var glow: MeshBuf = MeshBuf.new()
	_build_terrain(solid, ox, oz)
	var feats: Array = _build_features(solid, glow, cx, cz, ox, oz)
	_slot_features[slot] = feats
	var mesh: ArrayMesh = MeshBuf.build_mesh(solid, mats.world, glow, mats.glow)
	var mi: MeshInstance3D = _slot_mesh[slot]
	mi.mesh = mesh
	mi.visible = true
	_build_props(slot, cx, cz, ox, oz)


func _build_terrain(solid: MeshBuf, ox: float, oz: float) -> void:
	var step: float = CHUNK_SIZE / float(CHUNK_SEG)
	var gn: int = CHUNK_SEG + 1
	var total: int = gn * gn
	var hs: PackedFloat32Array = PackedFloat32Array()
	hs.resize(total)
	var nrm: PackedVector3Array = PackedVector3Array()
	nrm.resize(total)
	var cols: PackedColorArray = PackedColorArray()
	cols.resize(total)
	# 扩展一圈高度网格（18×18）：高度只采一次，法线由相邻高度差分得到（少 4.5× 噪声调用）。
	var en: int = gn + 2
	var ehs: PackedFloat32Array = PackedFloat32Array()
	ehs.resize(en * en)
	for ez in en:
		var wz_e: float = oz + (float(ez) - 1.0) * step
		for ex in en:
			ehs[ez * en + ex] = height_at(ox + (float(ex) - 1.0) * step, wz_e)
	for gz in gn:
		for gx in gn:
			var ci: int = gz * gn + gx
			var eci: int = (gz + 1) * en + (gx + 1)
			var h: float = ehs[eci]
			var hx: float = ehs[eci + 1] - ehs[eci - 1]
			var hz: float = ehs[eci + en] - ehs[eci - en]
			var nr: Vector3 = Vector3(-hx, 2.0 * step, -hz).normalized()
			var wx: float = ox + float(gx) * step
			var wz: float = oz + float(gz) * step
			hs[ci] = h
			nrm[ci] = nr
			cols[ci] = _terrain_color(wx, wz, h, nr)
	var base: int = solid.v.size()
	for ci in total:
		var gx2: int = ci % gn
		var gz2: int = ci / gn
		solid.v.append(Vector3(ox + float(gx2) * step, hs[ci], oz + float(gz2) * step))
		solid.n.append(nrm[ci])
		solid.c.append(cols[ci])
	for gz in CHUNK_SEG:
		for gx in CHUNK_SEG:
			var i00: int = gz * gn + gx
			var i10: int = i00 + 1
			var i01: int = i00 + gn
			var i11: int = i01 + 1
			# 顺时针绕序（从上方看）：(p00, p11, p01) 与 (p00, p10, p11)
			solid.idx.append(base + i00)
			solid.idx.append(base + i11)
			solid.idx.append(base + i01)
			solid.idx.append(base + i00)
			solid.idx.append(base + i10)
			solid.idx.append(base + i11)


func _feature_pos(cx: int, cz: int, salt: int) -> Vector2:
	var h: int = hash2i(cx, cz, salt)
	var lx: float = 18.0 + float(h % 1000) / 1000.0 * 60.0
	var lz: float = 18.0 + float((h / 1000) % 1000) / 1000.0 * 60.0
	return Vector2(lx, lz)


func _build_features(solid: MeshBuf, glow: MeshBuf, cx: int, cz: int, ox: float, oz: float) -> Array:
	var feats: Array = []
	var h0: int = hash2i(cx, cz, 1)
	var h1: int = hash2i(cx, cz, 2)
	var h2: int = hash2i(cx, cz, 3)
	var h3: int = hash2i(cx, cz, 4)
	if h0 % 100 < 30:
		var p: Vector2 = _feature_pos(cx, cz, 11)
		var gp: Vector3 = _build_gate(solid, glow, ox + p.x, oz + p.y, h0)
		feats.append([0, gp])
	if h1 % 100 < 36:
		var p: Vector2 = _feature_pos(cx, cz, 12)
		var pg: Vector3 = _build_pagoda(solid, glow, ox + p.x, oz + p.y, h1)
		feats.append([2, pg])
	if h2 % 100 < 42:
		var p: Vector2 = _feature_pos(cx, cz, 13)
		var cp: Vector3 = _build_crystals(solid, glow, ox + p.x, oz + p.y, h2)
		feats.append([1, cp])
	if h3 % 100 < 28:
		var p: Vector2 = _feature_pos(cx, cz, 14)
		var ap: Vector3 = _build_arch(solid, glow, ox + p.x, oz + p.y, h3)
		feats.append([3, ap])
	# 浮岛：每块 1 个，半数块再加 1 个
	var hf: int = hash2i(cx, cz, 21)
	var p2: Vector2 = _feature_pos(cx, cz, 22)
	var fwx: float = ox + p2.x
	var fwz: float = oz + p2.y
	var fr: float = 4.5 + float(hf % 45) / 10.0
	var fy: float = height_at(fwx, fwz) + 38.0 + float((hf / 100) % 160) / 10.0
	_build_float_island(solid, glow, fwx, fwz, fy, fr, hf)
	if (hf % 3) == 0:
		var p3: Vector2 = _feature_pos(cx, cz, 23)
		var fw2x: float = ox + p3.x
		var fw2z: float = oz + p3.y
		var fr2: float = 4.0 + float((hf / 17) % 30) / 10.0
		var fy2: float = height_at(fw2x, fw2z) + 46.0 + float((hf / 7) % 120) / 10.0
		_build_float_island(solid, glow, fw2x, fw2z, fy2, fr2, hf + 77)
	return feats


func _build_gate(solid: MeshBuf, glow: MeshBuf, wx: float, wz: float, hs: int) -> Vector3:
	var by: float = _pad_height(wx, wz, 11.0) - 0.6
	solid.add_cyl(Transform3D(Basis(), Vector3(wx, by, wz)), 12.0, 11.0, 1.5, 14, C_STONE)
	solid.add_cyl(Transform3D(Basis(), Vector3(wx, by + 1.5, wz)), 8.0, 7.6, 0.35, 14, C_STONE_DARK)
	glow.add_torus(Transform3D(Basis(), Vector3(wx, by + 2.0, wz)), 6.2, 0.18, 14, 3, C_GLOW_CYAN_A)
	glow.add_torus(Transform3D(Basis(), Vector3(wx, by + 2.05, wz)), 3.0, 0.13, 10, 3, C_GLOW_CYAN_B)
	solid.add_cyl(Transform3D(Basis(), Vector3(wx, by + 1.8, wz)), 1.9, 1.2, 26.0, 8, C_GOLD)
	for k in 4:
		var a: float = TAU * float(k) / 4.0 + 0.4
		glow.add_octa(Transform3D(Basis(), Vector3(wx + cos(a) * 1.35, by + 12.0 + k * 3.5, wz + sin(a) * 1.35)), 0.22, 0.9, 0.22, C_GLOW_CYAN_B)
	var tilt1: Basis = Basis.from_euler(Vector3(0.16, 0.5, 0.10))
	solid.add_torus(Transform3D(tilt1, Vector3(wx, by + 15.0, wz)), 8.5, 0.58, 14, 4, C_GOLD)
	var tilt2: Basis = Basis.from_euler(Vector3(-0.12, 0.2, 0.18))
	solid.add_torus(Transform3D(tilt2, Vector3(wx, by + 21.0, wz)), 10.5, 0.64, 16, 4, C_GOLD)
	solid.add_torus(Transform3D(Basis(), Vector3(wx, by + 26.5, wz)), 6.8, 0.48, 12, 4, C_GOLD)
	glow.add_torus(Transform3D(Basis(), Vector3(wx, by + 18.0, wz)), 5.5, 0.15, 12, 3, C_GLOW_CYAN_A)
	for k in 4:
		var a2: float = TAU * float(k) / 4.0 + PI * 0.25
		var px: float = wx + cos(a2) * 9.2
		var pz: float = wz + sin(a2) * 9.2
		solid.add_box_c(Vector3(px, by + 2.6, pz), Vector3(1.3, 3.6, 1.3), C_STONE_DARK, a2)
		glow.add_octa(Transform3D(Basis(), Vector3(px, by + 5.0, pz)), 0.35, 0.55, 0.35, C_GLOW_CYAN_A)
	return Vector3(wx, by + 2.0, wz)


func _build_pagoda(solid: MeshBuf, glow: MeshBuf, wx: float, wz: float, hs: int) -> Vector3:
	var by: float = _pad_height(wx, wz, 7.0) - 0.4
	solid.add_box_c(Vector3(wx, by + 0.8, wz), Vector3(11.0, 1.6, 11.0), C_STONE)
	solid.add_box_c(Vector3(wx, by + 1.75, wz), Vector3(8.4, 0.3, 8.4), C_STONE_DARK)
	for k in 4:
		var sx: float = -1.0 if (k & 1) == 0 else 1.0
		var sz: float = -1.0 if (k & 2) == 0 else 1.0
		solid.add_box_c(Vector3(wx + sx * 3.2, by + 4.3, wz + sz * 3.2), Vector3(0.6, 5.4, 0.6), C_RED)
	solid.add_box_c(Vector3(wx, by + 4.2, wz), Vector3(5.4, 4.4, 5.4), C_WALL)
	for k in 4:
		var a: float = TAU * float(k) / 4.0
		var wx2: float = wx + cos(a) * 2.75
		var wz2: float = wz + sin(a) * 2.75
		glow.add_box(Transform3D(Basis(Vector3.UP, -a + PI * 0.5), Vector3(wx2, by + 5.0, wz2)), Vector3(1.9, 1.2, 0.14), C_GLOW_WARM)
	solid.add_pyr(Transform3D(Basis(), Vector3(wx, by + 6.4, wz)), 6.6, 6.6, 2.8, C_ROOF)
	solid.add_box_c(Vector3(wx, by + 9.2, wz), Vector3(4.8, 1.6, 4.8), C_WALL)
	solid.add_pyr(Transform3D(Basis(), Vector3(wx, by + 10.0, wz)), 4.6, 4.6, 2.4, C_ROOF)
	solid.add_cyl(Transform3D(Basis(), Vector3(wx, by + 12.3, wz)), 0.35, 0.12, 1.6, 6, C_GOLD)
	return Vector3(wx, by, wz)


func _build_crystals(solid: MeshBuf, glow: MeshBuf, wx: float, wz: float, hs: int) -> Vector3:
	var by: float = height_at(wx, wz)
	solid.add_octa(Transform3D(Basis(), Vector3(wx, by + 0.8, wz)), 3.2, 1.4, 2.8, C_ROCK_DARK)
	var n: int = 4 + (hs % 3)
	for k in n:
		var hk: int = hash2i(hs, k, 77)
		var an: float = float(hk % 628) / 100.0
		var rr: float = 0.6 + float((hk / 7) % 22) / 10.0
		var px: float = wx + cos(an) * rr
		var pz: float = wz + sin(an) * rr
		var hh: float = 4.0 + float((hk / 13) % 60) / 10.0
		var rr2: float = 0.5 + float((hk / 29) % 15) / 20.0
		var tx: float = (float((hk / 3) % 50) / 100.0 - 0.25) * 0.5
		var tz: float = (float((hk / 5) % 50) / 100.0 - 0.25) * 0.5
		var tilt: Basis = Basis.from_euler(Vector3(tx, an, tz))
		glow.add_cone(Transform3D(tilt, Vector3(px, by + 1.2, pz)), rr2, hh, 6, C_GLOW_CYAN_A)
	return Vector3(wx, by + 2.0, wz)


func _build_arch(solid: MeshBuf, glow: MeshBuf, wx: float, wz: float, hs: int) -> Vector3:
	var by: float = _pad_height(wx, wz, 8.0) - 0.5
	var yaw: float = float(hs % 628) / 100.0
	var b: Basis = Basis(Vector3.UP, yaw)
	var span: float = 7.5
	var right: Vector3 = b * Vector3(1, 0, 0)
	var p1: Vector3 = Vector3(wx, by, wz) - right * span
	var p2: Vector3 = Vector3(wx, by, wz) + right * span
	solid.add_box(Transform3D(b, p1 + Vector3(0.0, 6.0, 0.0)), Vector3(3.0, 12.0, 3.6), C_ROCK_LIGHT)
	solid.add_box(Transform3D(b, p2 + Vector3(0.0, 6.0, 0.0)), Vector3(3.0, 12.0, 3.6), C_ROCK_LIGHT)
	solid.add_box(Transform3D(b, Vector3(wx, by + 13.2, wz)), Vector3(span * 2.0 + 3.0, 2.6, 3.8), C_ROCK_LIGHT)
	solid.add_box(Transform3D(b, Vector3(wx, by + 15.8, wz)), Vector3(span * 2.0 * 0.55, 2.2, 3.0), C_ROCK_DARK)
	glow.add_octa(Transform3D(Basis(), Vector3(wx, by + 18.0, wz)), 0.5, 1.0, 0.5, C_GLOW_CYAN_A)
	return Vector3(wx, by + 6.0, wz)


func _build_float_island(solid: MeshBuf, glow: MeshBuf, wx: float, wz: float, by: float, r: float, hs: int) -> void:
	var snow: float = snow_at(wx, wz)
	var top_col: Color = C_GRASS_DARK.lerp(C_GRASS_LIGHT, float(hs % 100) / 100.0).lerp(C_SNOW, snow)
	solid.add_cyl(Transform3D(Basis(), Vector3(wx, by, wz)), r * 0.8, r, 1.6, 9, top_col)
	solid.add_cyl(Transform3D(Basis(), Vector3(wx, by - 1.2, wz)), r * 0.94, r * 0.86, 1.4, 9, C_ROCK_LIGHT)
	var hk: int = hash2i(hs, 3, 55)
	var under_col: Color = C_ROCK_DARK.lerp(C_ROCK_LIGHT, 0.62)
	solid.add_cyl(Transform3D(Basis(), Vector3(wx, by - r * 1.25 - 1.2, wz)), 0.4, r * 0.94, r * 1.25, 9, under_col)
	if (hk % 2) == 0:
		solid.add_cone(Transform3D(Basis(), Vector3(wx + r * 0.3, by + 1.6, wz + r * 0.1)), r * 0.22, r * 0.75, 6, C_PINE)
		solid.add_cone(Transform3D(Basis(), Vector3(wx + r * 0.3, by + 1.6 + r * 0.4, wz + r * 0.1)), r * 0.16, r * 0.6, 6, C_PINE_LIGHT)
	else:
		glow.add_cone(Transform3D(Basis(), Vector3(wx - r * 0.2, by + 1.5, wz + r * 0.1)), r * 0.10, r * 0.55, 6, C_GLOW_CYAN_A)


func _build_props(slot: int, cx: int, cz: int, ox: float, oz: float) -> void:
	var prev_pine: int = _slot_pine_n[slot]
	var prev_broad: int = _slot_broad_n[slot]
	var prev_rock: int = _slot_rock_n[slot]
	var pine_n: int = 0
	var broad_n: int = 0
	var rock_n: int = 0
	# 针叶树
	for k in 26:
		if pine_n >= TREE_SLOT_CAP:
			break
		var hk: int = hash2i(cx, cz, 1000 + k)
		var wx: float = ox + 4.0 + float(hk % 1000) / 1000.0 * (CHUNK_SIZE - 8.0)
		var wz: float = oz + 4.0 + float((hk / 1000) % 1000) / 1000.0 * (CHUNK_SIZE - 8.0)
		var h: float = height_at(wx, wz)
		if _fast_slope(wx, wz, h) > 0.78:
			continue
		var sn: float = snow_at(wx, wz)
		if sn > 0.35 and (hk % 3) != 0:
			continue
		var sc: float = 0.75 + float((hk / 7) % 100) / 100.0 * 0.85
		var yaw: float = float((hk / 13) % 628) / 100.0
		var tint: float = 0.82 + float((hk / 17) % 100) / 100.0 * 0.34
		var xf: Transform3D = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc)), Vector3(wx, h - 0.15, wz))
		var tc: Color = Color(tint * 0.94, tint, tint * 0.88, 1.0)
		_pine_mm.set_instance_transform(slot * TREE_SLOT_CAP + pine_n, xf)
		_pine_mm.set_instance_custom_data(slot * TREE_SLOT_CAP + pine_n, tc)
		pine_n += 1
	# 阔叶树
	for k in 14:
		if broad_n >= BROAD_SLOT_CAP:
			break
		var hk: int = hash2i(cx, cz, 2000 + k)
		var wx: float = ox + 6.0 + float(hk % 1000) / 1000.0 * (CHUNK_SIZE - 12.0)
		var wz: float = oz + 6.0 + float((hk / 1000) % 1000) / 1000.0 * (CHUNK_SIZE - 12.0)
		var h: float = height_at(wx, wz)
		if _fast_slope(wx, wz, h) > 0.62:
			continue
		if snow_at(wx, wz) > 0.25:
			continue
		var sc: float = 0.7 + float((hk / 7) % 100) / 100.0 * 0.6
		var yaw: float = float((hk / 13) % 628) / 100.0
		var tint: float = 0.84 + float((hk / 17) % 100) / 100.0 * 0.32
		var xf: Transform3D = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc)), Vector3(wx, h - 0.2, wz))
		var tc: Color = Color(tint * 1.05, tint * 1.02, tint * 0.86, 1.0)
		_broad_mm.set_instance_transform(slot * BROAD_SLOT_CAP + broad_n, xf)
		_broad_mm.set_instance_custom_data(slot * BROAD_SLOT_CAP + broad_n, tc)
		broad_n += 1
	# 岩石
	for k in 18:
		if rock_n >= ROCK_SLOT_CAP:
			break
		var hk: int = hash2i(cx, cz, 3000 + k)
		var wx: float = ox + 3.0 + float(hk % 1000) / 1000.0 * (CHUNK_SIZE - 6.0)
		var wz: float = oz + 3.0 + float((hk / 1000) % 1000) / 1000.0 * (CHUNK_SIZE - 6.0)
		var h: float = height_at(wx, wz)
		var sc: float = 0.6 + float((hk / 7) % 100) / 100.0 * 1.3
		var yaw: float = float((hk / 13) % 628) / 100.0
		var tint: float = 0.8 + float((hk / 17) % 100) / 100.0 * 0.4
		var xf: Transform3D = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc * 0.9, sc)), Vector3(wx, h - 0.15, wz))
		var tc: Color = Color(tint, tint * 0.97, tint * 0.92, 1.0)
		_rock_mm.set_instance_transform(slot * ROCK_SLOT_CAP + rock_n, xf)
		_rock_mm.set_instance_custom_data(slot * ROCK_SLOT_CAP + rock_n, tc)
		rock_n += 1
	if pine_n < prev_pine:
		_hide_slice(_pine_mm, slot, TREE_SLOT_CAP, pine_n)
	if broad_n < prev_broad:
		_hide_slice(_broad_mm, slot, BROAD_SLOT_CAP, broad_n)
	if rock_n < prev_rock:
		_hide_slice(_rock_mm, slot, ROCK_SLOT_CAP, rock_n)
	_slot_pine_n[slot] = pine_n
	_slot_broad_n[slot] = broad_n
	_slot_rock_n[slot] = rock_n


# ---------------------------------------------------------------- 查询 / smoke 辅助

func nearest_gate(pos: Vector3, max_dist: float = 100000.0) -> Vector3:
	var best: Vector3 = Vector3.ZERO
	var best_d: float = max_dist * max_dist
	var found: bool = false
	for g in gate_list:
		var d: float = (g - pos).length_squared()
		if d < best_d:
			best_d = d
			best = g
			found = true
	if not found:
		return Vector3(1e9, 0.0, 1e9)
	return best


func debug_chunk_hash(cx: int, cz: int) -> int:
	var acc: int = 17
	for i in 9:
		var wx: float = float(cx) * CHUNK_SIZE + float(i) * 12.0
		var wz: float = float(cz) * CHUNK_SIZE + float((i * 5) % 9) * 12.0
		acc = (acc * 31 + int(round(height_at(wx, wz) * 1000.0))) & 0x7fffffff
	var h: int = hash2i(cx, cz, 1)
	for k in 4:
		acc = (acc * 31 + (hash2i(cx, cz, 1000 + k) % 9973)) & 0x7fffffff
	acc = (acc * 31 + (h % 1000)) & 0x7fffffff
	return acc


func slot_mesh_tri_count(slot: int) -> int:
	var mi: MeshInstance3D = _slot_mesh[slot]
	if mi == null or mi.mesh == null:
		return 0
	return MeshBuf.surface_tri_count(mi.mesh as ArrayMesh)


func prop_counts_for_slot(slot: int) -> Array:
	return [_slot_pine_n[slot], _slot_broad_n[slot], _slot_rock_n[slot]]
