class_name Diorama
extends Node3D
# 果冻泻湖岛世界构建：地形/方块切面/果冻水面与侧面水层/8 椰树/8 礁（脑珊瑚/枝状/海扇）/栈桥 5+1 别墅/伞椅/海星/接触影/鱼群鳐鱼/水上飞机。
# 全部程序化 GDScript + 自写 shader；不加载任何外部模型/贴图。

const TERRAIN_SEG := 104
const WATER_SEG := 84
const SIDE_SEG := 72

var field: TerrainField
var height_tex: ImageTexture
var mats: Dictionary = {}
var stats: Dictionary = {}
var palm_positions: Array[Vector2] = []
var villa_list: Array[Dictionary] = []
var shadow_specs: Array[Dictionary] = []
var island_props := {"umbrellas": 0, "loungers": 0, "towels": 0, "shells": 0, "tufts": 0}
var decor_counts := {"brain": 0, "branch": 0, "fan": 0}
var boardwalk_planks := 0
var starfish_count := 0
var rock_count := 0
var seaplane: Seaplane
var creatures: Creatures
var anim_time := 0.0
var strata_focus := 0.0
var poke_pos := Vector2.ZERO
var poke_t := -100.0
var rng := RandomNumberGenerator.new()
var _water_verts := 0
var _props_verts := 0
var _terrain_verts := 0

func build() -> void:
	rng.seed = 20261215
	field = TerrainField.new()
	height_tex = TexFactory.make_height_map(field, 192)
	_make_materials()
	_build_terrain()
	_build_block_sides()
	_build_water()
	_build_water_sides()
	_build_props()
	_build_shadows()
	_build_creatures()
	_build_plane()
	stats = {
		"palms": palm_positions.size(),
		"reefs": field.reefs.size(),
		"villas_small": _count_villas(false),
		"villas_big": _count_villas(true),
		"strata_layers": TerrainField.STRATA.size(),
		"brain_corals": int(decor_counts["brain"]),
		"branch_corals": int(decor_counts["branch"]),
		"sea_fans": int(decor_counts["fan"]),
		"umbrellas": int(island_props["umbrellas"]),
		"loungers": int(island_props["loungers"]),
		"towels": int(island_props["towels"]),
		"shells": int(island_props["shells"]),
		"boardwalk_planks": boardwalk_planks,
		"fish": creatures.fish_total,
		"rays": creatures.ray_list.size(),
		"starfish": starfish_count,
		"rocks": rock_count,
		"shadow_blobs": shadow_specs.size(),
		"terrain_verts": _terrain_verts,
		"water_verts": _water_verts,
		"props_verts": _props_verts,
	}

func _count_villas(big: bool) -> int:
	var n := 0
	for v in villa_list:
		if bool(v["big"]) == big:
			n += 1
	return n

func _mat(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path) as Shader
	return m

func _reef_vec4s() -> Array[Vector4]:
	var out: Array[Vector4] = []
	for r in field.reefs:
		var p: Vector2 = r["pos"]
		out.append(Vector4(p.x, p.y, float(r["r"]), 1.0))
	while out.size() < 8:
		out.append(Vector4(0, 0, 0.001, 0))
	return out

func _make_materials() -> void:
	mats["sky"] = _mat("res://shaders/sky.gdshader")
	mats["lit"] = _mat("res://shaders/lit_lowpoly.gdshader")
	var glow := _mat("res://shaders/lit_lowpoly.gdshader")
	glow.set_shader_parameter("emissive", 0.10)
	mats["glow"] = glow
	var terrain := _mat("res://shaders/terrain.gdshader")
	terrain.set_shader_parameter("reefs", _reef_vec4s())
	terrain.set_shader_parameter("reef_count", float(field.reefs.size()))
	terrain.set_shader_parameter("island_center", Vector3(TerrainField.ISLAND_CENTER.x, TerrainField.ISLAND_CENTER.y, TerrainField.ISLAND_BASE_R))
	terrain.set_shader_parameter("sea_y", TerrainField.SEA_Y)
	mats["terrain"] = terrain
	var strata := _mat("res://shaders/strata.gdshader")
	mats["strata"] = strata
	var water := _mat("res://shaders/water.gdshader")
	water.set_shader_parameter("height_map", height_tex)
	water.set_shader_parameter("map_area", TerrainField.SIDE)
	water.set_shader_parameter("sea_y", TerrainField.SEA_Y)
	water.set_shader_parameter("half_size", TerrainField.HALF)
	water.set_shader_parameter("max_height", 2.0)
	mats["water"] = water
	mats["water_side"] = _mat("res://shaders/water_side.gdshader")
	var fish := _mat("res://shaders/creature.gdshader")
	fish.set_shader_parameter("swim_amp", 0.040)
	fish.set_shader_parameter("swim_freq", 7.5)
	fish.set_shader_parameter("wing_amp", 0.0)
	mats["creature"] = fish
	var ray := _mat("res://shaders/creature.gdshader")
	ray.set_shader_parameter("swim_amp", 0.0)
	ray.set_shader_parameter("swim_freq", 0.0)
	ray.set_shader_parameter("wing_amp", 0.075)
	ray.set_shader_parameter("wing_freq", 3.8)
	mats["ray"] = ray
	var shadow := _mat("res://shaders/shadow_blob.gdshader")
	shadow.render_priority = -1
	mats["shadow"] = shadow
	mats["post"] = _mat("res://shaders/post_grade.gdshader")

# ------------------------------------------------------------------ 地形 / 方块切面

func _build_terrain() -> void:
	var n := TERRAIN_SEG
	var step := TerrainField.SIDE / float(n)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	verts.resize((n + 1) * (n + 1))
	norms.resize((n + 1) * (n + 1))
	uvs.resize((n + 1) * (n + 1))
	for j in n + 1:
		for i in n + 1:
			var x := -TerrainField.HALF + float(i) * step
			var z := -TerrainField.HALF + float(j) * step
			var k := j * (n + 1) + i
			verts[k] = Vector3(x, field.height_at(x, z), z)
			norms[k] = field.normal_at(x, z)
			uvs[k] = Vector2(float(i) / n, float(j) / n)
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			var b := a + 1
			var c := a + (n + 1)
			var d := c + 1
			idx.append(a); idx.append(c); idx.append(b)
			idx.append(b); idx.append(c); idx.append(d)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.resource_name = "terrain"
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = mesh
	mi.material_override = mats["terrain"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_terrain_verts = verts.size()

func _build_block_sides() -> void:
	var b := MeshBuilder.new()
	var white := Color(1, 1, 1, 1)
	var h := TerrainField.HALF
	var faces := [
		{"axis": "z", "sign": 1.0, "n": Vector3(0, 0, 1)},
		{"axis": "z", "sign": -1.0, "n": Vector3(0, 0, -1)},
		{"axis": "x", "sign": 1.0, "n": Vector3(1, 0, 0)},
		{"axis": "x", "sign": -1.0, "n": Vector3(-1, 0, 0)},
	]
	for f in faces:
		var nrm: Vector3 = f["n"]
		for i in SIDE_SEG:
			var t0 := -h + TerrainField.SIDE * float(i) / SIDE_SEG
			var t1 := -h + TerrainField.SIDE * float(i + 1) / SIDE_SEG
			var p0: Vector2
			var p1: Vector2
			if f["axis"] == "z":
				p0 = Vector2(t0, f["sign"] * h)
				p1 = Vector2(t1, f["sign"] * h)
			else:
				p0 = Vector2(f["sign"] * h, t0)
				p1 = Vector2(f["sign"] * h, t1)
			var h0 := maxf(field.height_at(p0.x, p0.y), 0.02)
			var h1 := maxf(field.height_at(p1.x, p1.y), 0.02)
			var a := Vector3(p0.x, 0.0, p0.y)
			var bb := Vector3(p1.x, 0.0, p1.y)
			var c := Vector3(p1.x, h1, p1.y)
			var d := Vector3(p0.x, h0, p0.y)
			b.add_quad_n(a, bb, c, d, nrm, white)
	# 底面（巧克力）
	b.add_quad_n(Vector3(-h, 0, -h), Vector3(h, 0, -h), Vector3(h, 0, h), Vector3(-h, 0, h), Vector3(0, -1, 0), white)
	var mi := MeshInstance3D.new()
	mi.name = "BlockSides"
	mi.mesh = b.commit("block_sides")
	mi.material_override = mats["strata"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ------------------------------------------------------------------ 果冻水面 / 侧面水层

func _build_water() -> void:
	var n := WATER_SEG
	var step := TerrainField.SIDE / float(n)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	verts.resize((n + 1) * (n + 1))
	norms.resize((n + 1) * (n + 1))
	for j in n + 1:
		for i in n + 1:
			var x := -TerrainField.HALF + float(i) * step
			var z := -TerrainField.HALF + float(j) * step
			var k := j * (n + 1) + i
			verts[k] = Vector3(x, TerrainField.SEA_Y, z)
			norms[k] = Vector3.UP
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			var b := a + 1
			var c := a + (n + 1)
			var d := c + 1
			idx.append(a); idx.append(c); idx.append(b)
			idx.append(b); idx.append(c); idx.append(d)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.resource_name = "water_surface"
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "WaterSurface"
	mi.mesh = mesh
	mi.material_override = mats["water"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_water_verts = verts.size()

func _build_water_sides() -> void:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var h := TerrainField.HALF
	var n_per := 64
	var faces := [
		{"axis": "z", "sign": 1.0, "n": Vector3(0, 0, 1)},
		{"axis": "z", "sign": -1.0, "n": Vector3(0, 0, -1)},
		{"axis": "x", "sign": 1.0, "n": Vector3(1, 0, 0)},
		{"axis": "x", "sign": -1.0, "n": Vector3(-1, 0, 0)},
	]
	for f in faces:
		var nrm: Vector3 = f["n"]
		for i in n_per:
			var t0 := -h + TerrainField.SIDE * float(i) / n_per
			var t1 := -h + TerrainField.SIDE * float(i + 1) / n_per
			var p0: Vector2
			var p1: Vector2
			if f["axis"] == "z":
				p0 = Vector2(t0, f["sign"] * h)
				p1 = Vector2(t1, f["sign"] * h)
			else:
				p0 = Vector2(f["sign"] * h, t0)
				p1 = Vector2(f["sign"] * h, t1)
			var h0 := minf(field.height_at(p0.x, p0.y), TerrainField.SEA_Y - 0.004)
			var h1 := minf(field.height_at(p1.x, p1.y), TerrainField.SEA_Y - 0.004)
			if TerrainField.SEA_Y - h0 < 0.010 and TerrainField.SEA_Y - h1 < 0.010:
				continue
			var a := Vector3(p0.x, h0, p0.y)
			var b := Vector3(p1.x, h1, p1.y)
			var c := Vector3(p1.x, TerrainField.SEA_Y, p1.y)
			var d := Vector3(p0.x, TerrainField.SEA_Y, p0.y)
			var base := verts.size()
			verts.append(a); verts.append(b); verts.append(c); verts.append(d)
			uvs.append(Vector2(t0, 0.0)); uvs.append(Vector2(t1, 0.0)); uvs.append(Vector2(t1, 1.0)); uvs.append(Vector2(t0, 1.0))
			for k in 4:
				norms.append(nrm)
			idx.append(base); idx.append(base + 1); idx.append(base + 2)
			idx.append(base); idx.append(base + 2); idx.append(base + 3)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.resource_name = "water_sides"
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "WaterSides"
	mi.mesh = mesh
	mi.material_override = mats["water_side"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ------------------------------------------------------------------ 场景物件

func _build_props() -> void:
	var b := MeshBuilder.new()
	var g := MeshBuilder.new()
	_build_island(b, g)
	_build_reefs(b)
	_build_boardwalk(b)
	_build_villas(b, g)
	_add_starfish(b)
	var pmi := MeshInstance3D.new()
	pmi.name = "Props"
	pmi.mesh = b.commit("props")
	pmi.material_override = mats["lit"]
	pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pmi)
	_props_verts = b.vertex_count()
	var gmi := MeshInstance3D.new()
	gmi.name = "PropsGlow"
	gmi.mesh = g.commit("props_glow")
	gmi.material_override = mats["glow"]
	gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gmi)

func _build_island(b: MeshBuilder, g: MeshBuilder) -> void:
	var ic := TerrainField.ISLAND_CENTER
	# 8 棵椰子树（相对岛心坐标；留出前右侧沙滩区给伞/椅）
	var palm_rel := [
		Vector2(0.00, 0.00), Vector2(-0.56, 0.04), Vector2(-0.42, -0.42), Vector2(0.00, -0.58),
		Vector2(0.42, -0.42), Vector2(0.56, -0.10), Vector2(-0.14, 0.56), Vector2(-0.50, 0.40),
	]
	for i in palm_rel.size():
		var rel: Vector2 = palm_rel[i]
		var wx := ic.x + rel.x
		var wz := ic.y + rel.y
		var gy := field.height_at(wx, wz)
		var h := 0.64 + 0.045 * sin(float(i) * 1.7) + rng.randf_range(-0.015, 0.03)
		var la := rng.randf() * TAU
		var lean_dir := Vector2(cos(la), sin(la))
		var lean := rng.randf_range(0.16, 0.30)
		_add_palm(b, Vector3(wx, gy, wz), h, lean_dir, lean, rng)
		palm_positions.append(Vector2(wx, wz))
		shadow_specs.append({"x": wx, "z": wz, "y": gy + 0.018, "r": 0.17})
	# 茅草伞 ×3
	var umb_rel := [Vector2(0.62, 0.18), Vector2(0.34, 0.62), Vector2(0.60, 0.48)]
	for rel: Vector2 in umb_rel:
		var wx := ic.x + rel.x
		var wz := ic.y + rel.y
		var gy := field.height_at(wx, wz)
		_add_umbrella(b, Vector3(wx, gy, wz), rng)
		island_props["umbrellas"] = int(island_props["umbrellas"]) + 1
		shadow_specs.append({"x": wx, "z": wz, "y": gy + 0.016, "r": 0.18})
	# 躺椅 ×4
	var lounger_rel := [Vector2(0.72, 0.36), Vector2(0.46, 0.72), Vector2(0.20, 0.68), Vector2(0.34, 0.36)]
	var towel_cols := [0x3FD7D2, 0xFF8A6A, 0xFFD23F, 0x8FE3C8]
	for i in lounger_rel.size():
		var rel: Vector2 = lounger_rel[i]
		var wx := ic.x + rel.x
		var wz := ic.y + rel.y
		var gy := field.height_at(wx, wz)
		var yaw := atan2(rel.x, rel.y) + 0.25 * sin(float(i) * 2.1)
		_add_lounger(b, Vector3(wx, gy, wz), yaw, towel_cols[i % towel_cols.size()])
		island_props["loungers"] = int(island_props["loungers"]) + 1
	# 沙滩巾 ×2
	var towel_rel := [Vector2(0.58, 0.30), Vector2(0.44, 0.60)]
	for i in towel_rel.size():
		var rel: Vector2 = towel_rel[i]
		var wx := ic.x + rel.x
		var wz := ic.y + rel.y
		var gy := field.height_at(wx, wz) + 0.012
		var xf := Transform3D(Basis(Vector3.UP, 0.5 + float(i) * 0.6), Vector3(wx, gy, wz))
		b.add_box(Vector3.ZERO, Vector3(0.17, 0.008, 0.095), Pal.lin(towel_cols[(i + 1) % towel_cols.size()]), xf, Pal.lin(0xFFF2DA))
		island_props["towels"] = int(island_props["towels"]) + 1
	# 贝壳 ×若干（只放在水线以上）
	var shell_rel := [Vector2(0.72, 0.34), Vector2(0.55, 0.55), Vector2(0.20, 0.55), Vector2(-0.20, 0.70), Vector2(0.75, 0.15), Vector2(0.45, 0.68), Vector2(0.63, 0.42), Vector2(0.12, 0.78)]
	for rel: Vector2 in shell_rel:
		var wx := ic.x + rel.x
		var wz := ic.y + rel.y
		var gy := field.height_at(wx, wz)
		if gy > TerrainField.SEA_Y + 0.02:
			b.add_ellipsoid(Vector3(wx, gy + 0.012, wz), Vector3(0.022, 0.012, 0.016), 7, 4, Pal.lin(0xFFEFE6), Transform3D.IDENTITY, Pal.lin(0xF2CFC0))
			island_props["shells"] = int(island_props["shells"]) + 1
	# 草丛小簇 ×12
	for i in 12:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.18, 0.66)
		var wx := ic.x + cos(a) * r
		var wz := ic.y + sin(a) * r
		var gy := field.height_at(wx, wz)
		if gy < TerrainField.SEA_Y + 0.10:
			continue
		for k in 3:
			var aa := a + float(k) * 2.1
			var tip := Vector3(wx + cos(aa) * 0.028, gy + 0.045, wz + sin(aa) * 0.028)
			b.add_cylinder(Vector3(wx, gy, wz), tip, 0.008, 0.0015, 4, Pal.lin(0x4FA85A) if k != 1 else Pal.lin(0x6FC46B), Transform3D.IDENTITY, false)
		island_props["tufts"] = int(island_props["tufts"]) + 1

func _add_palm(b: MeshBuilder, base: Vector3, height: float, lean_dir: Vector2, lean: float, r: RandomNumberGenerator) -> void:
	var pts: Array[Vector3] = [base]
	var segs := 6
	for i in range(1, segs + 1):
		var t := float(i) / segs
		var o := lean_dir * (lean * t * t) * height
		pts.append(base + Vector3(o.x, t * height, o.y))
	for i in segs:
		var r0 := lerpf(0.034, 0.018, float(i) / segs)
		var r1 := lerpf(0.034, 0.018, float(i + 1) / segs)
		var c := Pal.lin(0x9B6B43).lerp(Pal.lin(0x77502F), float(i) / segs)
		b.add_cylinder(pts[i], pts[i + 1], r0, r1, 6, c, Transform3D.IDENTITY, true)
	var top: Vector3 = pts[segs]
	# 椰子
	for k in 2:
		var ang := r.randf() * TAU
		var cp := top + Vector3(cos(ang) * 0.032, -0.035 - r.randf() * 0.015, sin(ang) * 0.032)
		b.add_ellipsoid(cp, Vector3(0.026, 0.028, 0.026), 6, 4, Pal.lin(0x4E321E), Transform3D.IDENTITY, Pal.lin(0x6B4728))
	# 羽状叶 ×8
	var fronds := 10
	for f in fronds:
		var ang := TAU * float(f) / fronds + r.randf_range(-0.18, 0.18)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var side := dir.cross(Vector3.UP).normalized()
		var droop := r.randf_range(0.65, 0.95)
		var L := r.randf_range(0.33, 0.42) * (height / 0.68)
		var n := 5
		var prev := top
		var prev_w := 0.012
		for j in range(1, n + 1):
			var t := float(j) / n
			var y := 0.075 * sin(t * PI * 0.9) - droop * L * t * t * 0.95
			var cur := top + dir * (L * t) + Vector3(0, y, 0)
			var w := 0.082 * sin(clampf(t, 0.05, 1.0) * PI) * (0.82 + 0.18 * sin(t * 6.0))
			if j == n:
				w = 0.012
			var c1 := Pal.lin(0x3E9B50).lerp(Pal.lin(0x69C45E), t * 0.85)
			var a := prev - side * prev_w
			var bb := prev + side * prev_w
			var c := cur - side * w
			var d := cur + side * w
			b.add_quad_up(a, bb, d, c, c1)
			# 中脉（深绿细条）
			var ms := side * 0.008
			b.add_tri_n(prev - ms, prev + ms, cur + ms, Vector3.UP, Pal.lin(0x2A7A42))
			prev = cur
			prev_w = w

func _add_umbrella(b: MeshBuilder, pos: Vector3, r: RandomNumberGenerator) -> void:
	var xf := Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.07, 0.07)), pos)
	var wood := Pal.lin(0x9A6A42)
	var straw1 := Pal.lin(0xD9B062)
	var straw2 := Pal.lin(0xBE9345)
	var straw_top := Pal.lin(0xE8C87E)
	b.add_cylinder(Vector3(0, -0.01, 0), Vector3(0, 0.30, 0), 0.013, 0.011, 6, wood, xf)
	b.add_cone(Vector3(0, 0.275, 0), 0.205, 0.075, 10, straw1, xf, straw2)
	b.add_cone(Vector3(0, 0.338, 0), 0.115, 0.075, 10, straw2, xf, straw_top)
	b.add_ellipsoid(Vector3(0, 0.425, 0), Vector3(0.018, 0.02, 0.018), 6, 4, Pal.lin(0xB8842E), xf)

func _add_lounger(b: MeshBuilder, pos: Vector3, yaw: float, towel_hex: int) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), pos)
	var white := Pal.lin(0xFFF6EA)
	var white2 := Pal.lin(0xE9DFCB)
	var wood := Pal.lin(0x9A6A42)
	b.add_box(Vector3(0, 0.055, 0), Vector3(0.25, 0.022, 0.095), white, xf, white2)
	for sx in [-0.09, 0.09]:
		for sz in [-0.035, 0.035]:
			b.add_box(Vector3(sx, 0.024, sz), Vector3(0.02, 0.045, 0.02), wood, xf)
	var back_xf := xf * Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(38.0)), Vector3(0.125, 0.095, 0))
	b.add_box(Vector3(0.055, 0.0, 0), Vector3(0.11, 0.02, 0.095), white, back_xf, white2)
	b.add_box(Vector3(-0.02, 0.068, 0), Vector3(0.10, 0.006, 0.086), Pal.lin(towel_hex), xf)
	shadow_specs.append({"x": pos.x, "z": pos.z, "y": pos.y + 0.014, "r": 0.15})

func _build_reefs(b: MeshBuilder) -> void:
	for i in field.reefs.size():
		var reef: Dictionary = field.reefs[i]
		_add_reef_decors(b, reef, i, rng)
		var c: Vector2 = reef["pos"]
		shadow_specs.append({"x": c.x, "z": c.y, "y": TerrainField.FLOOR_Y + 0.018, "r": float(reef["r"]) * 1.05})

func _add_reef_decors(b: MeshBuilder, reef: Dictionary, idx: int, r: RandomNumberGenerator) -> void:
	var c: Vector2 = reef["pos"]
	var rr: float = reef["r"]
	var pastel := [0xF28FB8, 0xB79AE8, 0x8FE3C8, 0xFFB98A, 0xFFE08A, 0x7FD3F0, 0xE86B9A, 0x9A7FE0]
	# 脑珊瑚 ×2
	for k in 2:
		var ang := r.randf() * TAU
		var rad := r.randf_range(0.10, rr * 0.52)
		var px := c.x + cos(ang) * rad
		var pz := c.y + sin(ang) * rad
		var br := r.randf_range(0.055, 0.082)
		var hy := field.height_at(px, pz)
		var cy := minf(hy + br * 0.62, TerrainField.SEA_Y - br - 0.045)
		var col := Pal.lin(int(pastel[r.randi() % pastel.size()]))
		b.add_brain_coral(Vector3(px, cy, pz), br, 12, 7, col, col.darkened(0.30))
		decor_counts["brain"] = int(decor_counts["brain"]) + 1
	# 枝状珊瑚 ×2
	for k in 2:
		var ang := r.randf() * TAU + 0.6
		var rad := r.randf_range(0.12, rr * 0.58)
		var px := c.x + cos(ang) * rad
		var pz := c.y + sin(ang) * rad
		var hy := field.height_at(px, pz)
		var headroom := TerrainField.SEA_Y - 0.04 - hy
		var mh := minf(r.randf_range(0.13, 0.18), maxf(headroom, 0.06))
		var col := Pal.lin(int(pastel[r.randi() % pastel.size()]))
		_add_branch_coral(b, Vector3(px, hy + 0.005, pz), col, mh, r)
		decor_counts["branch"] = int(decor_counts["branch"]) + 1
	# 海扇 ×1–2
	var fans := 1 + (idx % 2)
	for k in fans:
		var ang := r.randf() * TAU
		var rad := r.randf_range(0.16, rr * 0.66)
		var px := c.x + cos(ang) * rad
		var pz := c.y + sin(ang) * rad
		var hy := field.height_at(px, pz)
		var headroom := TerrainField.SEA_Y - 0.045 - hy
		var fh := minf(r.randf_range(0.11, 0.16), maxf(headroom, 0.06))
		var col := Pal.lin(int(pastel[r.randi() % pastel.size()]))
		b.add_fan(Vector3(px, hy + 0.01, pz), fh * 1.25, fh, col.lerp(Pal.lin(0xFFFFFF), 0.18), col.darkened(0.18), r.randf() * TAU, 8)
		decor_counts["fan"] = int(decor_counts["fan"]) + 1
	# 礁石 ×2
	for k in 2:
		var ang := r.randf() * TAU
		var rad := r.randf_range(0.05, rr * 0.55)
		var px := c.x + cos(ang) * rad
		var pz := c.y + sin(ang) * rad
		var rk := r.randf_range(0.05, 0.085)
		var hy := field.height_at(px, pz)
		b.add_ellipsoid(Vector3(px, hy + rk * 0.35, pz), Vector3(rk * 1.2, rk * 0.7, rk), 8, 5, Pal.lin(0xDDBB9E), Transform3D.IDENTITY, Pal.lin(0xC9A183), 0.12, r)
		rock_count += 1

func _add_branch_coral(b: MeshBuilder, base: Vector3, col: Color, max_h: float, r: RandomNumberGenerator) -> void:
	var stem_top := base + Vector3(0.0, max_h * 0.34, 0.0)
	b.add_cylinder(base, stem_top, 0.013, 0.009, 5, col, Transform3D.IDENTITY, false)
	for i in 3:
		var ang := r.randf() * TAU
		var spread := r.randf_range(0.25, 0.5)
		var h := max_h * r.randf_range(0.62, 0.80)
		var tip := base + Vector3(cos(ang) * max_h * spread, h, sin(ang) * max_h * spread)
		b.add_cylinder(stem_top, tip, 0.009, 0.0045, 5, col, Transform3D.IDENTITY, false)
		var mid := stem_top.lerp(tip, 0.55)
		var ang2 := ang + r.randf_range(-0.9, 0.9)
		var tip2 := mid + Vector3(cos(ang2) * max_h * 0.28, max_h * r.randf_range(0.18, 0.28), sin(ang2) * max_h * 0.28)
		b.add_cylinder(mid, tip2, 0.0055, 0.003, 4, col, Transform3D.IDENTITY, false)

func _boardwalk_frame() -> Transform3D:
	var d := TerrainField.boardwalk_dir()
	var x := Vector3(d.x, 0.0, d.y)
	var y := Vector3.UP
	var z := x.cross(y).normalized()
	return Transform3D(Basis(x, y, z), Vector3(TerrainField.BOARDWALK_A.x, TerrainField.BOARDWALK_DECK_Y, TerrainField.BOARDWALK_A.y))

func _build_boardwalk(b: MeshBuilder) -> void:
	var length := TerrainField.boardwalk_length()
	var frame := _boardwalk_frame()
	var wood1 := Pal.lin(0xC89158)
	var wood2 := Pal.lin(0xB27A45)
	var wood_light := Pal.lin(0xE8CFA2)
	var wood_dark := Pal.lin(0x8A5A36)
	var step := 0.060
	var n := int(length / step)
	boardwalk_planks = 0
	for i in n:
		var lx := (float(i) + 0.5) * step
		var col := wood1 if i % 2 == 0 else wood2
		b.add_box(Vector3(lx, 0.0, 0.0), Vector3(0.048, 0.018, 0.25), col, frame, wood_light, col)
		boardwalk_planks += 1
	# 纵梁
	b.add_box(Vector3(length * 0.5, -0.028, 0.085), Vector3(length, 0.03, 0.032), wood_dark, frame)
	b.add_box(Vector3(length * 0.5, -0.028, -0.085), Vector3(length, 0.03, 0.032), wood_dark, frame)
	# 立柱
	var np := int(ceil(length / 0.42)) + 1
	for i in np:
		var lx := clampf(float(i) * 0.42, 0.02, length - 0.02)
		for sz in [0.095, -0.095]:
			var wpos := frame * Vector3(lx, 0.0, sz)
			var gy := field.height_at(wpos.x, wpos.z)
			var bottom_local_y := gy - TerrainField.BOARDWALK_DECK_Y - 0.08
			b.add_cylinder(Vector3(lx, bottom_local_y, sz), Vector3(lx, -0.012, sz), 0.017, 0.017, 6, wood_dark, frame)
	# 岛侧登桥小台阶
	b.add_box(Vector3(-0.05, -0.035, 0.0), Vector3(0.10, 0.02, 0.26), wood2, frame)
	# 桥下接触影
	for tt in [0.14, 0.36, 0.60, 0.84]:
		var p2 := TerrainField.boardwalk_point(tt)
		shadow_specs.append({"x": p2.x, "z": p2.y, "y": TerrainField.FLOOR_Y + 0.014, "r": 0.22})

func _build_villas(b: MeshBuilder, g: MeshBuilder) -> void:
	var frame := _boardwalk_frame()
	var t_list := [0.16, 0.34, 0.52, 0.70, 0.86]
	var sides := [1.0, -1.0, 1.0, -1.0, 1.0]
	var perp := TerrainField.boardwalk_perp()
	for i in t_list.size():
		var t: float = t_list[i]
		var side: float = sides[i]
		var p2d: Vector2 = TerrainField.boardwalk_point(t) + perp * side * 0.46
		_add_villa(b, g, frame, p2d, float(sides[i]), false, i)
	var end_c := TerrainField.BOARDWALK_B + TerrainField.boardwalk_dir() * 0.42
	_add_villa(b, g, frame, end_c, 0.0, true, 5)

func _add_villa(b: MeshBuilder, g: MeshBuilder, frame: Transform3D, c2d: Vector2, side: float, is_big: bool, idx: int) -> void:
	var deck_y := TerrainField.BOARDWALK_DECK_Y
	var vf := Transform3D(frame.basis, Vector3(c2d.x, deck_y, c2d.y))
	var deck_w := 0.72 if is_big else 0.50
	var deck_d := 0.66 if is_big else 0.44
	var room_w := 0.42 if is_big else 0.30
	var room_d := 0.38 if is_big else 0.28
	var wall_h := 0.26 if is_big else 0.21
	var roof_hw := 0.36 if is_big else 0.26
	var roof_hd := 0.34 if is_big else 0.25
	var roof_lo := 0.10 if is_big else 0.075
	var roof_hi := 0.13 if is_big else 0.095
	var cream := Pal.lin(0xFFF1D4)
	var cream2 := Pal.lin(0xF3E2BE)
	var wood_light := Pal.lin(0xE8CFA2)
	var wood_light_top := Pal.lin(0xF2DFB8)
	var wood_dark := Pal.lin(0x8A5A36)
	var wood_mid := Pal.lin(0xB27A45)
	var straw1 := Pal.lin(0xDDB450)
	var straw2 := Pal.lin(0xC79A3B)
	var straw_top := Pal.lin(0xEBCB6C)
	var window_col := Pal.lin(0xFFD98A)
	var lantern_col := Pal.lin(0xFFE2A0)
	# 平台
	b.add_box(Vector3(0, 0.0, 0), Vector3(deck_w, 0.035, deck_d), wood_light, vf, wood_light_top, wood_mid)
	# 4 根木桩入水到沙底
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var lx: float = sx * deck_w * 0.42
			var lz: float = sz * deck_d * 0.40
			var wpos := vf * Vector3(lx, 0, lz)
			var gy := field.height_at(wpos.x, wpos.z)
			b.add_cylinder(Vector3(lx, gy - deck_y - 0.08, lz), Vector3(lx, -0.016, lz), 0.018, 0.018, 6, wood_dark, vf)
	# 房间主体
	var y0 := 0.018
	b.add_box(Vector3(0, y0 + wall_h * 0.5, 0), Vector3(room_w, wall_h, room_d), cream, vf, cream2)
	# 木角柱 + 腰线
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.add_box(Vector3(sx * room_w * 0.5, y0 + wall_h * 0.5, sz * room_d * 0.5), Vector3(0.024, wall_h + 0.012, 0.024), wood_dark, vf)
	b.add_box(Vector3(0, y0 + wall_h * 0.72, 0), Vector3(room_w + 0.012, 0.022, room_d + 0.012), wood_mid, vf)
	# 窗（发光层）
	var win_n := 3 if is_big else 2
	for k in win_n:
		var ox := (float(k) - float(win_n - 1) * 0.5) * (room_w * 0.62 / maxf(float(win_n - 1), 1.0))
		for szf in [1.0, -1.0]:
			if float(k) == 0.0 and szf < 0.0 and not is_big:
				continue
			g.add_box(Vector3(ox, y0 + wall_h * 0.52, szf * (room_d * 0.5 + 0.005)), Vector3(0.075, 0.085, 0.012), window_col, vf)
	# 侧窗
	g.add_box(Vector3(room_w * 0.5 + 0.005, y0 + wall_h * 0.52, 0.0), Vector3(0.012, 0.085, 0.075), window_col, vf)
	# 小门（朝栈桥一侧）
	var door_z := -side * (room_d * 0.5 + 0.006) if side != 0.0 else 0.0
	if side != 0.0:
		b.add_box(Vector3(0.0, y0 + 0.075, door_z), Vector3(0.078, 0.15, 0.012), wood_dark, vf)
	# 茅草屋顶（两层四棱锥）
	var roof_y := y0 + wall_h
	b.add_pyramid(Vector3(0, roof_y, 0), roof_hw, roof_hd, roof_lo, straw1, vf, straw2, straw_top)
	b.add_pyramid(Vector3(0, roof_y + roof_lo - 0.012, 0), roof_hw * 0.66, roof_hd * 0.64, roof_hi, straw2, vf, straw1, straw_top)
	var top_y := roof_y + roof_lo + roof_hi
	b.add_ellipsoid(Vector3(0, top_y + 0.006, 0), Vector3(0.016, 0.022, 0.016), 6, 4, Pal.lin(0xB8842E), vf)
	# 连接栈桥的短坡道
	if side != 0.0:
		b.add_box(Vector3(0, 0.0, -side * (deck_d * 0.5 + 0.065)), Vector3(0.17, 0.022, 0.15), wood_light, vf, wood_light_top)
	else:
		b.add_box(Vector3(-(deck_w * 0.5 + 0.06), 0.0, 0), Vector3(0.15, 0.022, 0.18), wood_light, vf, wood_light_top)
	# 灯笼（发光）
	var lx := deck_w * 0.42
	var lz := -side * deck_d * 0.36 if side != 0.0 else deck_d * 0.38
	b.add_cylinder(Vector3(lx, 0.02, lz), Vector3(lx, 0.135, lz), 0.007, 0.006, 5, wood_dark, vf)
	g.add_ellipsoid(Vector3(lx, 0.155, lz), Vector3(0.026, 0.030, 0.026), 7, 5, lantern_col, vf)
	if is_big:
		# 大别墅：第二盏灯 + 甲板小泳池 + 台阶
		var lx2 := -deck_w * 0.40
		var lz2 := deck_d * 0.36
		b.add_cylinder(Vector3(lx2, 0.02, lz2), Vector3(lx2, 0.135, lz2), 0.007, 0.006, 5, wood_dark, vf)
		g.add_ellipsoid(Vector3(lx2, 0.155, lz2), Vector3(0.026, 0.030, 0.026), 7, 5, lantern_col, vf)
		b.add_box(Vector3(-deck_w * 0.22, 0.028, -deck_d * 0.20), Vector3(0.20, 0.012, 0.14), Pal.lin(0x35CFD0), vf, Pal.lin(0x8FF5EE))
		b.add_box(Vector3(-deck_w * 0.22, 0.036, -deck_d * 0.20), Vector3(0.17, 0.006, 0.11), Pal.lin(0x6FF0EA), vf, Pal.lin(0xB8FFF8))
	# 记录
	villa_list.append({
		"center": Vector3(c2d.x, deck_y, c2d.y),
		"side": side,
		"big": is_big,
		"deck_w": deck_w,
		"deck_d": deck_d,
		"roof_top_y": deck_y + top_y + 0.02,
		"index": idx,
	})
	shadow_specs.append({"x": c2d.x, "z": c2d.y, "y": field.height_at(c2d.x, c2d.y) + 0.016, "r": deck_w * 0.62})

func _add_starfish(b: MeshBuilder) -> void:
	var spots := [
		Vector2(-1.05, 0.30), Vector2(0.0, 1.95), Vector2(1.75, -1.25), Vector2(-1.35, 1.85),
		Vector2(0.35, -1.55), Vector2(1.55, 0.15), Vector2(-0.95, 1.05),
	]
	var cols := [0xFF8A4C, 0xFF7AB8, 0xFFC04C, 0xFF8A4C, 0xFF7AB8, 0xFFC04C, 0xFF8A4C]
	for i in spots.size():
		var p: Vector2 = spots[i]
		var h := field.height_at(p.x, p.y)
		if h > TerrainField.SEA_Y - 0.05:
			continue
		b.add_starfish(Vector3(p.x, h + 0.004, p.y), 0.075, Pal.lin(cols[i % cols.size()]), float(i) * 1.3)
		starfish_count += 1

# ------------------------------------------------------------------ 接触阴影 / 生物 / 飞机

func _build_shadows() -> void:
	var verts := PackedVector3Array([
		Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(0.5, 0, 0.5), Vector3(-0.5, 0, 0.5),
	])
	var norms := PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	var uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var idx := PackedInt32Array([0, 2, 1, 0, 3, 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.resource_name = "shadow_quad"
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = shadow_specs.size()
	for i in shadow_specs.size():
		var s: Dictionary = shadow_specs[i]
		var r: float = s["r"]
		var basis := Basis().scaled(Vector3(r * 2.0, 1.0, r * 2.0))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(s["x"], s["y"], s["z"])))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "ContactShadows"
	mmi.multimesh = mm
	mmi.material_override = mats["shadow"]
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

func _build_creatures() -> void:
	creatures = Creatures.new()
	creatures.name = "Creatures"
	add_child(creatures)
	creatures.build(mats["creature"], mats["ray"])

func _build_plane() -> void:
	seaplane = Seaplane.new()
	seaplane.name = "Seaplane"
	add_child(seaplane)
	seaplane.build(mats["lit"])

# ------------------------------------------------------------------ 调色板 / 更新

func apply_palette(p: Dictionary) -> void:
	# 天空
	var sky: ShaderMaterial = mats["sky"]
	sky.set_shader_parameter("top_color", p["sky_top"])
	sky.set_shader_parameter("mid_color", p["sky_mid"])
	sky.set_shader_parameter("bottom_color", p["sky_bottom"])
	sky.set_shader_parameter("sun_dir", p["sun_dir"])
	sky.set_shader_parameter("sun_color", p["sun_color"])
	sky.set_shader_parameter("sun_glow", float(p["sun_glow"]))
	sky.set_shader_parameter("star_amount", float(p["star_amount"]))
	# 通用光照 uniform（所有自算光照材质）
	for key in ["lit", "glow", "terrain", "strata", "creature", "ray"]:
		var m: ShaderMaterial = mats[key]
		m.set_shader_parameter("sun_dir", p["sun_dir"])
		m.set_shader_parameter("sun_color", p["sun_color"])
		m.set_shader_parameter("sun_energy", float(p["sun_energy"]))
		m.set_shader_parameter("ambient_sky", p["ambient_sky"])
		m.set_shader_parameter("ambient_ground", p["ambient_ground"])
		m.set_shader_parameter("ambient_energy", float(p["ambient_energy"]))
	(mats["lit"] as ShaderMaterial).set_shader_parameter("rim_color", p["rim_color"])
	(mats["lit"] as ShaderMaterial).set_shader_parameter("rim_strength", float(p["rim_strength"]))
	(mats["glow"] as ShaderMaterial).set_shader_parameter("emissive", float(p["glow_emissive"]))
	(mats["glow"] as ShaderMaterial).set_shader_parameter("rim_strength", float(p["rim_strength"]))
	# 地形
	var terrain: ShaderMaterial = mats["terrain"]
	terrain.set_shader_parameter("sand_dry", p["sand_dry"])
	terrain.set_shader_parameter("sand_wet", p["sand_wet"])
	terrain.set_shader_parameter("sand_under", p["sand_under"])
	terrain.set_shader_parameter("sand_deep", p["sand_deep"])
	terrain.set_shader_parameter("grass_color", p["grass_color"])
	terrain.set_shader_parameter("reef_color", p["reef_color"])
	terrain.set_shader_parameter("caustic_color", p["caustic_color"])
	terrain.set_shader_parameter("caustic_strength", float(p["caustic_strength"]))
	# 水体
	var water: ShaderMaterial = mats["water"]
	water.set_shader_parameter("shallow_color", p["water_shallow"])
	water.set_shader_parameter("mid_color", p["water_mid"])
	water.set_shader_parameter("deep_color", p["water_deep"])
	water.set_shader_parameter("foam_color", p["foam_color"])
	water.set_shader_parameter("sky_reflect", p["sky_reflect"])
	water.set_shader_parameter("sun_color", p["sun_color_water"])
	water.set_shader_parameter("caustic_color", p["caustic_water"])
	water.set_shader_parameter("sun_dir", p["sun_dir"])
	water.set_shader_parameter("sea_y", TerrainField.SEA_Y)
	# 侧面水层
	var ws: ShaderMaterial = mats["water_side"]
	ws.set_shader_parameter("top_color", p["water_side_top"])
	ws.set_shader_parameter("bottom_color", p["water_side_bottom"])
	ws.set_shader_parameter("rim_color", p["foam_color"])
	ws.set_shader_parameter("opacity", float(p["water_side_opacity"]))
	# 接触影
	(mats["shadow"] as ShaderMaterial).set_shader_parameter("strength", float(p["shadow_strength"]))
	# 后处理
	var post: ShaderMaterial = mats["post"]
	post.set_shader_parameter("saturation", float(p["post_saturation"]))
	post.set_shader_parameter("contrast", float(p["post_contrast"]))
	post.set_shader_parameter("vignette", float(p["post_vignette"]))

func advance(delta: float, toggles: Dictionary, params: Dictionary) -> void:
	anim_time += delta
	var t := anim_time
	var jelly_on: bool = bool(toggles.get("jelly", true))
	var waves_on: bool = bool(toggles.get("waves", true))
	var jelly_amp := float(params.get("jelly_wobble", 1.0)) * (1.0 if jelly_on else 0.0)
	var wave_amp := float(params.get("wave_height", 1.0)) * (1.0 if waves_on else 0.0)
	var water: ShaderMaterial = mats["water"]
	water.set_shader_parameter("time", t)
	water.set_shader_parameter("jelly_amp", jelly_amp)
	water.set_shader_parameter("wave_amp", wave_amp)
	water.set_shader_parameter("gloss", float(params.get("gloss", 1.0)))
	water.set_shader_parameter("opacity_mult", float(params.get("jelly_opacity", 0.88)))
	water.set_shader_parameter("poke_pos", poke_pos)
	water.set_shader_parameter("poke_time", poke_t)
	for key in ["terrain", "strata", "water_side", "creature", "ray"]:
		(mats[key] as ShaderMaterial).set_shader_parameter("time", t)
	# 分层查看：高亮分段边界
	var target_focus := 1.0 if bool(toggles.get("cut_view", false)) else 0.0
	strata_focus = move_toward(strata_focus, target_focus, delta * 4.0)
	(mats["strata"] as ShaderMaterial).set_shader_parameter("focus", strata_focus)
	if seaplane != null:
		seaplane.set_running(bool(toggles.get("plane", true)))
		seaplane.update(delta)
	if creatures != null:
		creatures.update(t)

func set_poke(x: float, z: float) -> void:
	poke_pos = Vector2(x, z)
	poke_t = anim_time

func get_state() -> Dictionary:
	return {
		"stats": stats.duplicate(true),
		"strata_focus": strata_focus,
		"anim_time": anim_time,
		"plane": seaplane.schedule_info() if seaplane != null else {},
		"villa_list": villa_list.duplicate(true),
		"palm_positions": palm_positions.duplicate(),
		"shadow_count": shadow_specs.size(),
		"mats": mats.keys(),
	}
