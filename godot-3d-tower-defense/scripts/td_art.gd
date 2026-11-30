class_name TDArt
extends RefCounted

# 程序化低模工厂：所有几何在运行时用 SurfaceTool 合并，顶点色 + 单材质，无外部模型/贴图。
# 参考并改编了仓库内 godot-island-defense 的「顶点色合并 + 低模原语」做法（见 CREDITS）。

const D := preload("res://scripts/td_data.gd")

const LIGHT := Vector3(-0.42, 0.84, 0.34)

static var _body_mat: StandardMaterial3D
static var _shadow_mat: StandardMaterial3D
static var _soft_tex: ImageTexture
static var _glow_mats: Dictionary = {}
static var _ring_mats: Dictionary = {}
static var _prop_shadow_mat: StandardMaterial3D
static var _mesh_cache: Dictionary = {}

# ---------------------------------------------------------------- materials

static func prop_shadow_material() -> StandardMaterial3D:
	if _prop_shadow_mat == null:
		_prop_shadow_mat = StandardMaterial3D.new()
		_prop_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_prop_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_prop_shadow_mat.albedo_color = Color(0.02, 0.028, 0.03, 0.26)
		_prop_shadow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _prop_shadow_mat


static func body_material() -> StandardMaterial3D:
	if _body_mat == null:
		_body_mat = StandardMaterial3D.new()
		_body_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_body_mat.vertex_color_use_as_albedo = true
		_body_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_body_mat.roughness = 0.9
	return _body_mat


static func shadow_material() -> StandardMaterial3D:
	if _shadow_mat == null:
		_shadow_mat = StandardMaterial3D.new()
		_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow_mat.albedo_color = Color(0.03, 0.035, 0.04, 0.42)
		_shadow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _shadow_mat


static func soft_texture() -> ImageTexture:
	if _soft_tex == null:
		var size := 32
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		for y in range(size):
			for x in range(size):
				var dx := (float(x) + 0.5 - float(size) * 0.5) / (float(size) * 0.5)
				var dy := (float(y) + 0.5 - float(size) * 0.5) / (float(size) * 0.5)
				var d := sqrt(dx * dx + dy * dy)
				var a := clampf(1.0 - d, 0.0, 1.0)
				a = a * a * (3.0 - 2.0 * a)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		_soft_tex = ImageTexture.create_from_image(img)
	return _soft_tex


static func glow_material(color: Color) -> StandardMaterial3D:
	var key := color.to_html(false) + ":" + str(snappedf(color.a, 0.01))
	if _glow_mats.has(key):
		return _glow_mats[key]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = soft_texture()
	mat.albedo_color = color
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.no_depth_test = false
	mat.render_priority = 1
	_glow_mats[key] = mat
	return mat


static func ring_material(color: Color) -> StandardMaterial3D:
	var key := color.to_html(false) + ":" + str(snappedf(color.a, 0.01))
	if _ring_mats.has(key):
		return _ring_mats[key]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = false
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	_ring_mats[key] = mat
	return mat


static func additive_quad_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = soft_texture()
	mat.albedo_color = Color.WHITE
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	return mat


# ---------------------------------------------------------------- primitives

static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _finish(st: SurfaceTool) -> ArrayMesh:
	var mesh: ArrayMesh = st.commit()
	return mesh


static func _xform(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Transform3D:
	var b := Basis.IDENTITY
	b = b.rotated(Vector3.RIGHT, deg_to_rad(rot_deg.x))
	b = b.rotated(Vector3.UP, deg_to_rad(rot_deg.y))
	b = b.rotated(Vector3.BACK, deg_to_rad(rot_deg.z))
	b = b.scaled(scl)
	return Transform3D(b, pos)


static func _shade(base: Color, n: Vector3) -> Color:
	var lam := maxf(n.dot(LIGHT), 0.0)
	var sh := 0.56 + 0.5 * lam
	if n.y > 0.72:
		sh += 0.05
	sh = clampf(sh, 0.5, 1.12)
	return Color(base.r * sh, base.g * sh, base.b * sh, base.a)


static func _append_prim_shaded(st: SurfaceTool, mesh: Mesh, xform: Transform3D, color: Color) -> void:
	var arrays: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals := PackedVector3Array()
	if arrays[Mesh.ARRAY_NORMAL] != null:
		normals = arrays[Mesh.ARRAY_NORMAL]
	var indices := PackedInt32Array()
	if arrays[Mesh.ARRAY_INDEX] != null:
		indices = arrays[Mesh.ARRAY_INDEX]
	var basis := xform.basis
	if indices.size() > 0:
		for idx in indices:
			var v: Vector3 = xform * verts[idx]
			var n: Vector3 = (basis * normals[idx]).normalized() if idx < normals.size() else Vector3.UP
			st.set_color(_shade(color, n))
			st.set_normal(n)
			st.add_vertex(v)
	else:
		for i in range(verts.size()):
			var v: Vector3 = xform * verts[i]
			var n: Vector3 = (basis * normals[i]).normalized() if i < normals.size() else Vector3.UP
			st.set_color(_shade(color, n))
			st.set_normal(n)
			st.add_vertex(v)


static func add_box(st: SurfaceTool, center: Vector3, size: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_append_prim_shaded(st, mesh, _xform(center, rot_deg), color)


static func add_cyl(st: SurfaceTool, center: Vector3, r_top: float, r_bottom: float, height: float, segs: int, color: Color, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bottom
	mesh.height = height
	mesh.radial_segments = maxi(3, segs)
	mesh.rings = 1
	_append_prim_shaded(st, mesh, _xform(center, rot_deg), color)


static func add_sphere(st: SurfaceTool, center: Vector3, radius: float, color: Color, scl: Vector3 = Vector3.ONE, segs: int = 8, rings: int = 4) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = maxi(4, segs)
	mesh.rings = maxi(3, rings)
	_append_prim_shaded(st, mesh, _xform(center, Vector3.ZERO, scl), color)


static func add_flat_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.length_squared() < 0.0001:
		n = Vector3.UP
	st.set_normal(n)
	st.set_color(color)
	st.add_vertex(a)
	st.set_normal(n)
	st.set_color(color)
	st.add_vertex(b)
	st.set_normal(n)
	st.set_color(color)
	st.add_vertex(c)
	st.set_normal(n)
	st.set_color(color)
	st.add_vertex(a)
	st.set_normal(n)
	st.set_color(color)
	st.add_vertex(c)
	st.set_normal(n)
	st.set_color(color)
	st.add_vertex(d)


static func add_ground_quad(st: SurfaceTool, p: Vector3, sx: float, sz: float, color: Color) -> void:
	var a := p
	var b := p + Vector3(sx, 0, 0)
	var c := p + Vector3(sx, 0, sz)
	var d := p + Vector3(0, 0, sz)
	add_flat_quad(st, a, d, c, b, color)


static func add_ground_quad_grad(st: SurfaceTool, p: Vector3, sx: float, sz: float, c00: Color, c10: Color, c11: Color, c01: Color) -> void:
	var n := Vector3.UP
	var a := p
	var b := p + Vector3(sx, 0, 0)
	var c := p + Vector3(sx, 0, sz)
	var d := p + Vector3(0, 0, sz)
	st.set_normal(n)
	st.set_color(c00)
	st.add_vertex(a)
	st.set_color(c01)
	st.add_vertex(d)
	st.set_color(c11)
	st.add_vertex(c)
	st.set_color(c00)
	st.add_vertex(a)
	st.set_color(c11)
	st.add_vertex(c)
	st.set_color(c10)
	st.add_vertex(b)


static func add_colored_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.length_squared() < 0.0001:
		n = Vector3.UP
	st.set_normal(n)
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_color(cc)
	st.add_vertex(c)
	st.set_normal(n)
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cc)
	st.add_vertex(c)
	st.set_color(cd)
	st.add_vertex(d)


static func add_flat_ring(st: SurfaceTool, center: Vector3, r_in: float, r_out: float, segs: int, color: Color, y: float = 0.0) -> void:
	var n := Vector3.UP
	st.set_normal(n)
	for i in range(segs):
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var p0 := center + Vector3(cos(a0) * r_in, y, sin(a0) * r_in)
		var p1 := center + Vector3(cos(a0) * r_out, y, sin(a0) * r_out)
		var p2 := center + Vector3(cos(a1) * r_out, y, sin(a1) * r_out)
		var p3 := center + Vector3(cos(a1) * r_in, y, sin(a1) * r_in)
		st.set_color(color)
		st.add_vertex(p0)
		st.set_color(color)
		st.add_vertex(p1)
		st.set_color(color)
		st.add_vertex(p2)
		st.set_color(color)
		st.add_vertex(p0)
		st.set_color(color)
		st.add_vertex(p2)
		st.set_color(color)
		st.add_vertex(p3)


static func add_dashed_ring(st: SurfaceTool, center: Vector3, r_in: float, r_out: float, segs: int, color: Color, y: float = 0.0) -> void:
	var n := Vector3.UP
	st.set_normal(n)
	for i in range(segs):
		if i % 5 == 4:
			continue
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var p0 := center + Vector3(cos(a0) * r_in, y, sin(a0) * r_in)
		var p1 := center + Vector3(cos(a0) * r_out, y, sin(a0) * r_out)
		var p2 := center + Vector3(cos(a1) * r_out, y, sin(a1) * r_out)
		var p3 := center + Vector3(cos(a1) * r_in, y, sin(a1) * r_in)
		st.set_color(color)
		st.add_vertex(p0)
		st.set_color(color)
		st.add_vertex(p1)
		st.set_color(color)
		st.add_vertex(p2)
		st.set_color(color)
		st.add_vertex(p0)
		st.set_color(color)
		st.add_vertex(p2)
		st.set_color(color)
		st.add_vertex(p3)


static func ground_color_at(x: float, z: float) -> Color:
	var n1 := sin(x * 0.17 + z * 0.06) * 0.5
	var n2 := sin(z * 0.13 - x * 0.045 + 1.3) * 0.32
	var n3 := sin((x + z) * 0.085 + 2.1) * 0.18
	var n4 := sin(x * 0.37 - z * 0.23 + 0.6) * 0.09
	var t := clampf((n1 + n2 + n3 + n4) * 0.5 + 0.5, 0.0, 1.0)
	var base := D.C_GROUND_C.lerp(D.C_GROUND_B, t)
	var moss := clampf(sin(x * 0.09 + z * 0.12 + 0.7) * 0.5 + 0.58, 0.0, 1.0)
	moss = moss * moss * (3.0 - 2.0 * moss)
	base = base.lerp(D.C_GROUND_D, moss * 0.3)
	var dirt := clampf(sin(x * 0.06 - z * 0.08 + 2.0) * 0.5 + 0.5, 0.0, 1.0)
	dirt = dirt * dirt * (3.0 - 2.0 * dirt)
	base = base.lerp(Color("#56523E"), dirt * 0.12)
	return base


static func _hash2(x: int, z: int) -> float:
	var h := int(x * 374761393 + z * 668265263) & 0x7fffffff
	h = (h ^ (h >> 13)) * 1274126177 & 0x7fffffff
	return float(h & 0xffff) / 65535.0


static func _dist_to_path(p: Vector2, pts: PackedVector3Array) -> float:
	var best := 9999.0
	var i := 0
	while i < pts.size() - 1:
		var a := Vector2(pts[i].x, pts[i].z)
		var b := Vector2(pts[i + 1].x, pts[i + 1].z)
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(0.0001, ab.length_squared()), 0.0, 1.0)
		var d := p.distance_to(a + ab * t)
		if d < best:
			best = d
		i += 1
	return best


# ---------------------------------------------------------------- island

static func build_island() -> MeshInstance3D:
	var st := _st()
	var step := 2.0
	var x := -D.MAP_HALF_X
	while x < D.MAP_HALF_X - 0.01:
		var z := -D.MAP_HALF_Z
		while z < D.MAP_HALF_Z - 0.01:
			var sx := minf(step, D.MAP_HALF_X - x)
			var sz := minf(step, D.MAP_HALF_Z - z)
			var p := Vector3(x, 0.0, z)
			var c00 := ground_color_at(x, z)
			var c10 := ground_color_at(x + sx, z)
			var c11 := ground_color_at(x + sx, z + sz)
			var c01 := ground_color_at(x, z + sz)
			add_ground_quad_grad(st, p, sx, sz, c00, c10, c11, c01)
			z += step
		x += step
	# 外缘压边
	var rim_col := Color("#2D3B35")
	add_ground_quad(st, Vector3(-D.MAP_HALF_X, 0.05, -D.MAP_HALF_Z), D.MAP_HALF_X * 2.0, 0.5, rim_col)
	add_ground_quad(st, Vector3(-D.MAP_HALF_X, 0.05, D.MAP_HALF_Z - 0.5), D.MAP_HALF_X * 2.0, 0.5, rim_col)
	add_ground_quad(st, Vector3(-D.MAP_HALF_X, 0.05, -D.MAP_HALF_Z), 0.5, D.MAP_HALF_Z * 2.0, rim_col)
	add_ground_quad(st, Vector3(D.MAP_HALF_X - 0.5, 0.05, -D.MAP_HALF_Z), 0.5, D.MAP_HALF_Z * 2.0, rim_col)
	_build_cliff_side(st, Vector3(-D.MAP_HALF_X, 0.0, -D.MAP_HALF_Z), Vector3(1, 0, 0), D.MAP_HALF_X * 2.0, true)
	_build_cliff_side(st, Vector3(-D.MAP_HALF_X, 0.0, D.MAP_HALF_Z), Vector3(1, 0, 0), D.MAP_HALF_X * 2.0, false)
	_build_cliff_side(st, Vector3(-D.MAP_HALF_X, 0.0, -D.MAP_HALF_Z), Vector3(0, 0, 1), D.MAP_HALF_Z * 2.0, false)
	_build_cliff_side(st, Vector3(D.MAP_HALF_X, 0.0, -D.MAP_HALF_Z), Vector3(0, 0, 1), D.MAP_HALF_Z * 2.0, true)
	var mi := MeshInstance3D.new()
	mi.mesh = _finish(st)
	mi.material_override = body_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _build_cliff_side(st: SurfaceTool, start: Vector3, dir: Vector3, length: float, flip: bool) -> void:
	var segments := 18
	var seg_len := length / float(segments)
	for i in range(segments):
		var p0 := start + dir * (seg_len * float(i))
		var p1 := start + dir * (seg_len * float(i + 1))
		var wobble := sin(float(i) * 2.1) * 0.12
		var top := 0.02 + wobble
		var band_y := -1.2
		var bottom_y := -4.8 + sin(float(i) * 1.7) * 0.35
		var c_top := D.C_CLIFF_A.darkened(0.05 + 0.06 * _hash2(i, 3))
		var c_mid := D.C_CLIFF_B.darkened(0.04 + 0.08 * _hash2(i, 7))
		var c_low := D.C_CLIFF_C.darkened(0.03 + 0.05 * _hash2(i, 11))
		var a0 := Vector3(p0.x, top, p0.z)
		var a1 := Vector3(p1.x, top, p1.z)
		var b0 := Vector3(p0.x, band_y, p0.z)
		var b1 := Vector3(p1.x, band_y, p1.z)
		var c0 := Vector3(p0.x, bottom_y, p0.z)
		var c1 := Vector3(p1.x, bottom_y, p1.z)
		if flip:
			add_flat_quad(st, a1, a0, b0, b1, c_top)
			add_flat_quad(st, b1, b0, c0, c1, c_mid)
		else:
			add_flat_quad(st, a0, a1, b1, b0, c_top)
			add_flat_quad(st, b0, b1, c1, c0, c_mid)
		# 低层色带
		add_flat_quad(st, c0 + Vector3(0, 0.01, 0), c1 + Vector3(0, 0.01, 0), c1 + Vector3(0, -0.9, 0), c0 + Vector3(0, -0.9, 0), c_low)


# ---------------------------------------------------------------- path / pads

static func build_path(pts: PackedVector3Array) -> MeshInstance3D:
	var st := _st()
	var n := pts.size()
	if n < 3:
		var empty := MeshInstance3D.new()
		return empty
	var half := D.PATH_WIDTH * 0.5
	var cols := 6
	var y_road := D.PATH_Y + 0.012
	var y_shoulder := D.PATH_Y - 0.006
	var y_curb := D.PATH_Y + 0.03
	var lefts: Array[Vector3] = []
	for i in range(n):
		var a: Vector3 = pts[maxi(0, i - 1)]
		var b: Vector3 = pts[mini(n - 1, i + 1)]
		var t := b - a
		t.y = 0.0
		if t.length_squared() < 0.0001:
			t = Vector3.FORWARD
		t = t.normalized()
		lefts.append(Vector3(-t.z, 0, t.x))
	var l: Array[Vector3] = []
	var r: Array[Vector3] = []
	for i in range(n):
		var p: Vector3 = pts[i]
		p.y = y_road
		l.append(p - lefts[i] * half)
		r.append(p + lefts[i] * half)
	# 连续石面
	for i in range(n - 1):
		for c in range(cols):
			var t0 := float(c) / float(cols)
			var t1 := float(c + 1) / float(cols)
			var p00: Vector3 = l[i].lerp(r[i], t0)
			var p10: Vector3 = l[i + 1].lerp(r[i + 1], t0)
			var p11: Vector3 = l[i + 1].lerp(r[i + 1], t1)
			var p01: Vector3 = l[i].lerp(r[i], t1)
			var tile_col := _path_stone_color(i / 2, c)
			add_colored_quad(st, p00, p10, p11, p01, tile_col, tile_col, tile_col, tile_col)
	# 石缘
	for i in range(n - 1):
		var a0: Vector3 = l[i] - lefts[i] * 0.28
		var a1: Vector3 = l[i + 1] - lefts[i + 1] * 0.28
		var b0: Vector3 = l[i]
		var b1: Vector3 = l[i + 1]
		var col_a := D.C_PATH_CURB.darkened(0.04)
		var col_b := D.C_PATH_CURB.lightened(0.04)
		add_colored_quad(st, a0 + Vector3(0, y_curb - y_road, 0), a1 + Vector3(0, y_curb - y_road, 0), b1 + Vector3(0, y_curb - y_road, 0), b0 + Vector3(0, y_curb - y_road, 0), col_a, col_b, col_b, col_a)
		var c0: Vector3 = r[i]
		var c1: Vector3 = r[i + 1]
		var d0: Vector3 = r[i] + lefts[i] * 0.28
		var d1: Vector3 = r[i + 1] + lefts[i + 1] * 0.28
		add_colored_quad(st, c0 + Vector3(0, y_curb - y_road, 0), c1 + Vector3(0, y_curb - y_road, 0), d1 + Vector3(0, y_curb - y_road, 0), d0 + Vector3(0, y_curb - y_road, 0), col_b, col_a, col_a, col_b)
	# 泥土路肩
	for i in range(n - 1):
		var a0: Vector3 = l[i] - lefts[i] * 1.35
		var a1: Vector3 = l[i + 1] - lefts[i + 1] * 1.35
		var b0: Vector3 = l[i] - lefts[i] * 0.28
		var b1: Vector3 = l[i + 1] - lefts[i + 1] * 0.28
		var sc := Color("#4D4939").lerp(Color("#5D5644"), _hash2(i / 3, 3) * 0.5)
		add_colored_quad(st, a0 + Vector3(0, y_shoulder - y_road, 0), a1 + Vector3(0, y_shoulder - y_road, 0), b1 + Vector3(0, y_shoulder - y_road, 0), b0 + Vector3(0, y_shoulder - y_road, 0), sc.darkened(0.12), sc.darkened(0.12), sc, sc)
		var c0: Vector3 = r[i] + lefts[i] * 0.28
		var c1: Vector3 = r[i + 1] + lefts[i + 1] * 0.28
		var d0: Vector3 = r[i] + lefts[i] * 1.35
		var d1: Vector3 = r[i + 1] + lefts[i + 1] * 1.35
		var sc2 := Color("#4D4939").lerp(Color("#5D5644"), _hash2(i / 3, 8) * 0.5)
		add_colored_quad(st, c0 + Vector3(0, y_shoulder - y_road, 0), c1 + Vector3(0, y_shoulder - y_road, 0), d1 + Vector3(0, y_shoulder - y_road, 0), d0 + Vector3(0, y_shoulder - y_road, 0), sc2, sc2, sc2.darkened(0.12), sc2.darkened(0.12))
	# 零星碎石
	for i in range(2, n - 2, 43):
		var cidx := i % cols
		var f := (float(cidx) + 0.5) / float(cols)
		var p: Vector3 = l[i].lerp(r[i], f) + Vector3(0, 0.008, 0)
		var side: Vector3 = lefts[i] * 0.16
		add_colored_quad(st, p - side, p + side, p + side + Vector3(0, 0, 0.2), p - side + Vector3(0, 0, 0.2), Color("#B7A184"), Color("#B7A184"), Color("#9C8A70"), Color("#9C8A70"))
	var mi := MeshInstance3D.new()
	mi.mesh = _finish(st)
	mi.material_override = body_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _path_stone_color(i: int, c: int) -> Color:
	var palette: Array[Color] = [D.C_PATH_A, D.C_PATH_B, D.C_PATH_D, D.C_PATH_E]
	var hv := _hash2(i, c * 7 + 3)
	var idx := (i * 3 + c * 5 + int(hv * 11.0)) % palette.size()
	var base: Color = palette[idx]
	return base.lightened((_hash2(i + 17, c + 31) - 0.5) * 0.04)


static func build_pad_base() -> ArrayMesh:
	var st := _st()
	add_cyl(st, Vector3(0, 0.12, 0), 2.15, 2.25, 0.24, 8, D.C_STONE.darkened(0.18))
	add_cyl(st, Vector3(0, 0.3, 0), 1.9, 2.0, 0.18, 8, D.C_STONE)
	add_cyl(st, Vector3(0, 0.41, 0), 1.72, 1.82, 0.06, 8, D.C_STONE.darkened(0.3))
	add_flat_ring(st, Vector3(0, 0, 0), 1.5, 1.66, 8, D.C_GOLD, 0.455)
	add_flat_ring(st, Vector3(0, 0, 0), 1.15, 1.24, 8, D.C_GOLD.darkened(0.25), 0.455)
	for i in range(4):
		var a := TAU * float(i) / 4.0 + PI * 0.25
		add_box(st, Vector3(cos(a) * 1.86, 0.5, sin(a) * 1.86), Vector3(0.16, 0.18, 0.16), D.C_GOLD_DARK)
	return _finish(st)


static func build_pad_marker() -> ArrayMesh:
	var st := _st()
	add_cyl(st, Vector3(0, 0.5, 0), 0.18, 0.26, 0.16, 6, D.C_GOLD_DARK)
	add_cyl(st, Vector3(0, 0.98, 0), 0.0, 0.09, 1.0, 6, D.C_GOLD)
	add_flat_ring(st, Vector3(0, 0, 0), 0.28, 0.36, 8, D.C_GOLD, 0.52)
	return _finish(st)


static func build_range_ring() -> MeshInstance3D:
	var st := _st()
	add_dashed_ring(st, Vector3.ZERO, 0.982, 1.0, 64, Color.WHITE, 0.0)
	var mi := MeshInstance3D.new()
	mi.mesh = _finish(st)
	mi.material_override = ring_material(Color(1, 1, 1, 0.82))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func build_target_ring() -> MeshInstance3D:
	var st := _st()
	add_flat_ring(st, Vector3.ZERO, 0.93, 1.0, 48, Color.WHITE, 0.0)
	var mi := MeshInstance3D.new()
	mi.mesh = _finish(st)
	mi.material_override = ring_material(Color(1.0, 0.78, 0.35, 0.95))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# ---------------------------------------------------------------- scenery

const TREE_SPOTS: Array[Vector2] = [
	Vector2(-24.0, -7.0), Vector2(-19.0, 3.0), Vector2(-23.0, 13.0),
	Vector2(-13.0, -19.0), Vector2(-2.0, -18.5), Vector2(7.0, -17.0),
	Vector2(16.0, -13.5), Vector2(24.5, 9.0), Vector2(21.0, 15.0),
	Vector2(12.0, 17.5), Vector2(1.0, 18.5), Vector2(-9.0, 18.0),
	Vector2(26.0, -7.0), Vector2(19.0, -17.0), Vector2(-27.0, -18.0),
]
const DEAD_SPOTS: Array[Vector2] = [
	Vector2(-20.0, -11.0), Vector2(-6.0, 4.0), Vector2(15.0, 3.0),
	Vector2(4.0, -9.0), Vector2(-16.0, 15.0),
]
const ROCK_SPOTS: Array[Vector2] = [
	Vector2(-21.0, -14.0), Vector2(-6.5, -8.0), Vector2(1.5, -5.0),
	Vector2(14.0, -10.0), Vector2(24.0, 2.0), Vector2(-25.0, 16.0),
	Vector2(0.0, -11.5), Vector2(8.0, 9.0), Vector2(20.0, -8.0),
	Vector2(-26.0, 1.0), Vector2(26.0, 14.0),
]


static func build_props(path_pts: PackedVector3Array, brazier_positions: Array[Vector3]) -> Node3D:
	var st := _st()
	var st_sh := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261130
	for spot in TREE_SPOTS:
		if _dist_to_path(spot, path_pts) < D.PAD_RADIUS + 1.4:
			continue
		var s := rng.randf_range(0.85, 1.3)
		_add_autumn_tree(st, Vector3(spot.x, 0, spot.y), s)
		_add_shadow_disc(st_sh, Vector3(spot.x, 0.035, spot.y), 1.15 * s)
	for spot in DEAD_SPOTS:
		if _dist_to_path(spot, path_pts) < D.PAD_RADIUS + 1.0:
			continue
		var s2 := rng.randf_range(0.8, 1.25)
		_add_dead_tree(st, Vector3(spot.x, 0, spot.y), s2)
		_add_shadow_disc(st_sh, Vector3(spot.x, 0.035, spot.y), 0.85 * s2)
	for spot in ROCK_SPOTS:
		if _dist_to_path(spot, path_pts) < D.PAD_RADIUS + 0.8:
			continue
		_add_rock(st, Vector3(spot.x, 0, spot.y), rng.randf_range(0.5, 1.15), rng.randf_range(0.6, 1.1))
		_add_shadow_disc(st_sh, Vector3(spot.x, 0.035, spot.y), 0.75)
	# 草丛 / 碎石 / 野花
	for gi in range(42):
		var px := rng.randf_range(-26.5, 26.5)
		var pz := rng.randf_range(-20.5, 20.5)
		var pp := Vector2(px, pz)
		if _dist_to_path(pp, path_pts) < 3.5:
			continue
		var clash := false
		for padp in D.PAD_POSITIONS:
			if pp.distance_to(padp) < D.PAD_RADIUS + 0.9:
				clash = true
				break
		if clash:
			continue
		var gs := rng.randf_range(0.7, 1.3)
		_add_grass(st, Vector3(px, 0, pz), gs, rng)
		if gi % 9 == 3:
			add_flat_quad(st, Vector3(px + 0.25, 0.12, pz + 0.1), Vector3(px + 0.32, 0.12, pz + 0.18), Vector3(px + 0.4, 0.12, pz + 0.14), Vector3(px + 0.31, 0.12, pz + 0.06), Color("#C97B4B"))
		if gi % 7 == 1:
			_add_rock(st, Vector3(px + 0.7, 0, pz - 0.4), 0.16, 0.7)
	# 断墙遗迹
	_add_ruin(st, Vector3(-2.0, 0, -14.5), 0.0)
	_add_ruin(st, Vector3(-21.5, 0, 9.0), 35.0)
	_add_ruin(st, Vector3(23.0, 0, -12.0), -20.0)
	_add_shadow_disc(st_sh, Vector3(-2.0, 0.035, -14.5), 1.9)
	_add_shadow_disc(st_sh, Vector3(-21.5, 0.035, 9.0), 1.8)
	_add_shadow_disc(st_sh, Vector3(23.0, 0.035, -12.0), 1.8)
	# 手推车与木桶
	_add_cart(st, Vector3(-6.5, 0, 7.6), 24.0)
	_add_shadow_disc(st_sh, Vector3(-6.5, 0.035, 7.6), 1.1)
	_add_barrels(st, Vector3(20.2, 0, 8.8))
	_add_shadow_disc(st_sh, Vector3(20.6, 0.035, 9.2), 1.05)
	# 路旁火盆
	for bp in brazier_positions:
		_add_brazier(st, bp)
		_add_shadow_disc(st_sh, Vector3(bp.x, 0.035, bp.z), 0.5)
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _finish(st)
	mi.material_override = body_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	var sh := MeshInstance3D.new()
	sh.mesh = _finish(st_sh)
	sh.material_override = prop_shadow_material()
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sh)
	return root


static func _add_shadow_disc(st: SurfaceTool, center: Vector3, radius: float) -> void:
	add_flat_ring(st, center, 0.01, radius, 14, Color.WHITE, 0.0)


static func _add_grass(st: SurfaceTool, p: Vector3, s: float, rng: RandomNumberGenerator) -> void:
	for i in range(3):
		var a := rng.randf() * TAU
		var h := rng.randf_range(0.22, 0.48) * s
		var off := Vector3(cos(a) * 0.1, 0, sin(a) * 0.1)
		add_cyl(st, p + off + Vector3(0, h * 0.5, 0), 0.0, 0.045 * s, h, 3, Color("#5F7249").darkened(rng.randf_range(0.0, 0.18)), Vector3(rng.randf_range(-12, 12), 0, rng.randf_range(-12, 12)))


static func _add_autumn_tree(st: SurfaceTool, p: Vector3, s: float) -> void:
	add_cyl(st, p + Vector3(0, 0.9 * s, 0), 0.18 * s, 0.3 * s, 1.8 * s, 6, D.C_TRUNK)
	add_cyl(st, p + Vector3(0.45 * s, 1.9 * s, 0), 0.08 * s, 0.14 * s, 1.2 * s, 5, D.C_TRUNK, Vector3(0, 0, -28))
	add_cyl(st, p + Vector3(-0.4 * s, 1.8 * s, 0.1 * s), 0.07 * s, 0.13 * s, 1.1 * s, 5, D.C_TRUNK, Vector3(12, 0, 26))
	add_sphere(st, p + Vector3(0, 2.75 * s, 0), 1.2 * s, D.C_LEAF_A, Vector3(1.0, 0.78, 1.0), 7, 4)
	add_sphere(st, p + Vector3(0.62 * s, 2.3 * s, 0.16 * s), 0.85 * s, D.C_LEAF_B, Vector3(1.0, 0.72, 1.0), 6, 3)
	add_sphere(st, p + Vector3(-0.55 * s, 2.45 * s, -0.2 * s), 0.78 * s, D.C_LEAF_C, Vector3(1.0, 0.7, 1.0), 6, 3)


static func _add_dead_tree(st: SurfaceTool, p: Vector3, s: float) -> void:
	add_cyl(st, p + Vector3(0, 1.3 * s, 0), 0.12 * s, 0.28 * s, 2.6 * s, 6, D.C_TRUNK.darkened(0.15))
	add_cyl(st, p + Vector3(0.42 * s, 2.3 * s, 0), 0.04 * s, 0.1 * s, 1.5 * s, 4, D.C_TRUNK, Vector3(0, 0, -38))
	add_cyl(st, p + Vector3(-0.35 * s, 2.0 * s, 0.1), 0.04 * s, 0.09 * s, 1.1 * s, 4, D.C_TRUNK, Vector3(12, 0, 34))
	add_cyl(st, p + Vector3(0.05 * s, 2.7 * s, 0.2 * s), 0.03 * s, 0.07 * s, 0.9 * s, 4, D.C_TRUNK, Vector3(-24, 0, 8))


static func _add_rock(st: SurfaceTool, p: Vector3, s: float, h: float) -> void:
	var c := D.C_STONE.darkened(0.28)
	add_sphere(st, p + Vector3(0, 0.35 * h * s, 0), 0.8 * s, c, Vector3(1.1, 0.62 * h, 0.9), 6, 3)
	add_sphere(st, p + Vector3(0.55 * s, 0.22 * h * s, 0.35 * s), 0.4 * s, c.darkened(0.08), Vector3(1.0, 0.7, 0.9), 5, 3)


static func _add_ruin(st: SurfaceTool, p: Vector3, yaw: float) -> void:
	var c := D.C_STONE.darkened(0.12)
	add_box(st, p + Vector3(-1.6, 0.9, 0), Vector3(0.55, 1.8, 0.55), c, Vector3(0, yaw, 0))
	add_box(st, p + Vector3(1.3, 0.65, 0.2), Vector3(0.55, 1.3, 0.55), c.darkened(0.06), Vector3(0, yaw, 0))
	add_box(st, p + Vector3(-0.1, 1.9, 0.1), Vector3(3.1, 0.32, 0.5), c.darkened(0.03), Vector3(0, yaw, 4))
	add_box(st, p + Vector3(0.4, 0.16, -0.6), Vector3(1.5, 0.32, 0.8), c.darkened(0.2), Vector3(0, yaw + 12, 0))


static func _add_cart(st: SurfaceTool, p: Vector3, yaw: float) -> void:
	add_box(st, p + Vector3(0, 0.55, 0), Vector3(1.5, 0.32, 0.9), Color("#5A4330"), Vector3(0, yaw, 0))
	add_box(st, p + Vector3(0, 0.76, 0), Vector3(1.55, 0.08, 0.95), Color("#7A5A3C"), Vector3(0, yaw, 0))
	for sx in [-0.55, 0.55]:
		add_cyl(st, p + Vector3(sx, 0.36, 0.52), 0.36, 0.36, 0.1, 10, Color("#3B2E26"), Vector3(90, yaw, 0))
	add_box(st, p + Vector3(0.2, 0.95, 0), Vector3(0.7, 0.28, 0.5), Color("#8B6B45"), Vector3(0, yaw + 8, 0))


static func _add_barrels(st: SurfaceTool, p: Vector3) -> void:
	add_cyl(st, p + Vector3(0, 0.34, 0), 0.3, 0.34, 0.68, 8, Color("#6A4C33"))
	add_cyl(st, p + Vector3(0.7, 0.28, 0.2), 0.26, 0.3, 0.56, 8, Color("#5A402C"))
	add_cyl(st, p + Vector3(0.3, 0.24, 0.75), 0.24, 0.28, 0.48, 8, Color("#74543A"))


static func _add_brazier(st: SurfaceTool, p: Vector3) -> void:
	add_cyl(st, p + Vector3(0, 0.55, 0), 0.09, 0.14, 1.1, 6, Color("#3B3330"))
	add_cyl(st, p + Vector3(0, 1.12, 0), 0.34, 0.22, 0.16, 8, Color("#4A403B"))
	add_flat_ring(st, p + Vector3(0, 0, 0), 0.3, 0.44, 8, Color("#6D5A3A"), 0.02)


static func build_water(center: Vector3, radius: float) -> Node3D:
	var root := Node3D.new()
	var st := _st()
	add_flat_ring(st, center + Vector3(0, 0.08, 0), radius * 0.86, radius, 20, Color("#566B62"), 0.0)
	add_flat_ring(st, center + Vector3(0, 0.085, 0), radius * 0.82, radius * 0.87, 20, Color("#3D5654"), 0.0)
	var mi := MeshInstance3D.new()
	mi.mesh = _finish(st)
	mi.material_override = body_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	var st2 := _st()
	var disc_n := 24
	for i in range(disc_n):
		var a0 := TAU * float(i) / float(disc_n)
		var a1 := TAU * float(i + 1) / float(disc_n)
		var p0 := center + Vector3(cos(a0) * radius * 0.84, 0.07, sin(a0) * radius * 0.84)
		var p1 := center
		var p2 := center + Vector3(cos(a1) * radius * 0.84, 0.07, sin(a1) * radius * 0.84)
		add_flat_quad(st2, p1, p0, p2, p1, Color("#2C5258"))
	var water := MeshInstance3D.new()
	water.mesh = _finish(st2)
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.albedo_color = Color(0.13, 0.3, 0.34, 0.62)
	wm.cull_mode = BaseMaterial3D.CULL_DISABLED
	water.material_override = wm
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(water)
	# 水面碎光
	var st3 := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4401
	for i in range(14):
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.2, 0.76) * radius
		var p := center + Vector3(cos(a) * r, 0.1, sin(a) * r)
		var s := rng.randf_range(0.1, 0.28)
		add_flat_quad(st3, p, p + Vector3(s, 0, 0.02), p + Vector3(s * 0.8, 0, s * 0.3), p + Vector3(0.02, 0, s * 0.25), Color(0.7, 0.95, 0.95, 0.75))
	var sparkle := MeshInstance3D.new()
	sparkle.mesh = _finish(st3)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.vertex_color_use_as_albedo = true
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	sparkle.material_override = sm
	sparkle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sparkle)
	return root


# ---------------------------------------------------------------- towers

static func build_tower(kind: String, level: int) -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = _tower_body_mesh(kind, level)
	body.material_override = body_material()
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(body)
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, _tower_head_y(kind), 0)
	root.add_child(head)
	var hm := MeshInstance3D.new()
	hm.mesh = _tower_head_mesh(kind, level)
	hm.material_override = body_material()
	hm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(hm)
	root.set_meta("head", head)
	return root


static func _tower_head_y(kind: String) -> float:
	match kind:
		"archer":
			return 2.15
		"cannon":
			return 1.55
		"storm":
			return 2.55
		"frost":
			return 2.05
	return 2.0


static func _tower_body_mesh(kind: String, level: int) -> ArrayMesh:
	var key := "body_" + kind + "_" + str(level)
	if _mesh_cache.has(key):
		var cached: ArrayMesh = _mesh_cache[key]
		return cached
	var st := _st()
	var def: Dictionary = D.tower_def(kind)
	var c: Color = def["color"]
	var acc: Color = def["accent"]
	var base_y := 0.42
	if kind == "archer":
		for i in range(4):
			var a := TAU * float(i) / 4.0 + PI * 0.25
			add_box(st, Vector3(cos(a) * 0.8, base_y + 0.55, sin(a) * 0.8), Vector3(0.16, 1.1, 0.16), D.C_TRUNK)
		add_cyl(st, Vector3(0, base_y + 1.15, 0), 0.75, 0.85, 0.22, 8, D.C_STONE.darkened(0.2))
		add_cyl(st, Vector3(0, base_y + 1.55, 0), 0.3, 0.42, 0.7, 6, D.C_TRUNK)
		add_box(st, Vector3(0, base_y + 1.8, 0.45), Vector3(0.9, 0.08, 0.35), c)
		add_box(st, Vector3(-0.52, base_y + 1.45, 0.35), Vector3(0.08, 0.8, 0.5), acc.darkened(0.2), Vector3(0, 0, -16))
		add_box(st, Vector3(0.52, base_y + 1.45, 0.35), Vector3(0.08, 0.8, 0.5), acc.darkened(0.2), Vector3(0, 0, 16))
	elif kind == "cannon":
		add_cyl(st, Vector3(0, base_y + 0.25, 0), 1.05, 1.15, 0.5, 10, D.C_STONE.darkened(0.1))
		add_cyl(st, Vector3(0, base_y + 0.7, 0), 0.8, 0.92, 0.4, 8, D.C_TRUNK.darkened(0.05))
		for i in range(4):
			var a := TAU * float(i) / 4.0 + PI * 0.25
			add_box(st, Vector3(cos(a) * 0.55, base_y + 0.95, sin(a) * 0.55), Vector3(0.18, 0.5, 0.18), acc.darkened(0.3))
		add_box(st, Vector3(0, base_y + 1.45, -0.15), Vector3(1.2, 0.5, 1.25), c)
		add_box(st, Vector3(0, base_y + 1.75, 0.05), Vector3(0.9, 0.18, 0.9), D.C_GOLD_DARK)
	elif kind == "storm":
		add_cyl(st, Vector3(0, base_y + 0.15, 0), 0.95, 1.05, 0.3, 8, c.darkened(0.1))
		add_box(st, Vector3(0, base_y + 1.2, 0), Vector3(0.58, 1.9, 0.58), c.darkened(0.05))
		add_box(st, Vector3(0, base_y + 1.2, 0), Vector3(0.72, 1.3, 0.4), c)
		for i in range(3):
			var a := TAU * float(i) / 3.0
			add_box(st, Vector3(cos(a) * 0.52, base_y + 2.15, sin(a) * 0.52), Vector3(0.12, 0.7, 0.12), acc.darkened(0.15), Vector3(0, -rad_to_deg(a), 0))
		add_flat_ring(st, Vector3(0, base_y + 0.04, 0), 0.74, 0.86, 12, acc, 0.0)
	elif kind == "frost":
		add_cyl(st, Vector3(0, base_y + 0.2, 0), 0.85, 1.1, 0.4, 9, c.darkened(0.12))
		add_box(st, Vector3(0, base_y + 1.05, 0), Vector3(0.7, 1.4, 0.7), D.C_STONE.darkened(0.2))
		add_box(st, Vector3(0, base_y + 1.45, 0), Vector3(0.78, 0.3, 0.78), acc.darkened(0.3))
		add_cyl(st, Vector3(-0.5, base_y + 0.75, 0.25), 0.08, 0.16, 1.1, 5, c)
		add_cyl(st, Vector3(0.5, base_y + 0.65, -0.2), 0.06, 0.14, 0.9, 5, c)
		add_flat_ring(st, Vector3(0, base_y + 0.04, 0), 0.78, 0.9, 12, acc, 0.0)
	add_flat_ring(st, Vector3(0, 0, 0), 1.16, 1.32, 20, acc.darkened(0.05), 0.47)
	# 等级标记：金环 + 小旗
	if level >= 2:
		add_flat_ring(st, Vector3(0, 0, 0), 1.78, 1.92, 16, D.C_GOLD.darkened(0.15), 0.48)
	if level >= 3:
		for i in range(3):
			var a := TAU * float(i) / 3.0 - PI * 0.5
			add_box(st, Vector3(cos(a) * 1.4, 0.8, sin(a) * 1.4), Vector3(0.12, 0.6, 0.12), D.C_GOLD)
			add_sphere(st, Vector3(cos(a) * 1.4, 1.15, sin(a) * 1.4), 0.1, acc, Vector3.ONE, 4, 2)
	var mesh := _finish(st)
	_mesh_cache[key] = mesh
	return mesh


static func _tower_head_mesh(kind: String, level: int) -> ArrayMesh:
	var key := "head_" + kind + "_" + str(level)
	if _mesh_cache.has(key):
		var cached: ArrayMesh = _mesh_cache[key]
		return cached
	var st := _st()
	var def: Dictionary = D.tower_def(kind)
	var c: Color = def["color"]
	var acc: Color = def["accent"]
	if kind == "archer":
		add_box(st, Vector3(0, 0, -0.1), Vector3(0.24, 0.22, 1.5), D.C_TRUNK)
		add_box(st, Vector3(0, 0, -0.75), Vector3(1.5, 0.12, 0.16), c)
		add_box(st, Vector3(0, 0.02, -0.78), Vector3(0.1, 0.5, 0.1), acc)
		add_box(st, Vector3(0, 0, 0.35), Vector3(0.5, 0.28, 0.4), D.C_GOLD_DARK)
		for s in [-1.0, 1.0]:
			add_box(st, Vector3(s * 0.72, 0, -0.72), Vector3(0.08, 0.3, 0.3), D.C_TRUNK, Vector3(0, 0, s * 22))
		if level >= 2:
			add_sphere(st, Vector3(0, 0.25, 0.1), 0.12, acc, Vector3.ONE, 4, 2)
	elif kind == "cannon":
		add_cyl(st, Vector3(0, 0, -0.15), 0.42, 0.5, 0.3, 8, D.C_TRUNK)
		add_cyl(st, Vector3(0, 0.1, -0.9), 0.26, 0.34, 1.7, 10, Color("#3E3736"), Vector3(90, 0, 0))
		add_cyl(st, Vector3(0, 0.1, -1.78), 0.32, 0.3, 0.22, 10, acc.darkened(0.15), Vector3(90, 0, 0))
		add_flat_ring(st, Vector3(0, 0, 0), 0.55, 0.68, 12, D.C_GOLD_DARK, 0.18)
		if level >= 2:
			add_box(st, Vector3(0, 0.05, -0.75), Vector3(0.62, 0.12, 1.4), c)
	elif kind == "storm":
		add_cyl(st, Vector3(0, 0, 0), 0.2, 0.3, 0.5, 6, D.C_STONE.darkened(0.2))
		add_cyl(st, Vector3(0, 0.55, 0), 0.0, 0.22, 0.8, 4, acc)
		add_cyl(st, Vector3(0, -0.55, 0), 0.0, 0.18, 0.6, 4, acc.darkened(0.3), Vector3(180, 0, 0))
		for i in range(4):
			var a := TAU * float(i) / 4.0 + 0.4
			add_box(st, Vector3(cos(a) * 0.55, -0.1, sin(a) * 0.55), Vector3(0.08, 0.8, 0.08), c, Vector3(0, -rad_to_deg(a), 0))
		if level >= 3:
			add_sphere(st, Vector3(0, 0.1, 0), 0.3, acc, Vector3(1.0, 1.3, 1.0), 6, 3)
	elif kind == "frost":
		add_cyl(st, Vector3(0, 0, 0), 0.22, 0.3, 0.3, 6, D.C_STONE.darkened(0.15))
		add_cyl(st, Vector3(0, 0.6, 0), 0.0, 0.28, 1.0, 5, acc)
		add_cyl(st, Vector3(0, -0.5, 0), 0.0, 0.2, 0.6, 5, acc.darkened(0.2), Vector3(180, 0, 0))
		add_box(st, Vector3(0.38, -0.05, 0.1), Vector3(0.16, 0.7, 0.16), c, Vector3(0, 0, 18))
		add_box(st, Vector3(-0.38, -0.1, -0.05), Vector3(0.14, 0.6, 0.14), c, Vector3(0, 0, -20))
		if level >= 2:
			add_flat_ring(st, Vector3(0, 0, 0), 0.6, 0.72, 10, acc, -0.2)
	var mesh := _finish(st)
	_mesh_cache[key] = mesh
	return mesh


# ---------------------------------------------------------------- enemies

static func build_enemy_mesh(kind: String) -> ArrayMesh:
	var key := "enemy_" + kind
	if _mesh_cache.has(key):
		var cached: ArrayMesh = _mesh_cache[key]
		return cached
	var st := _st()
	var def: Dictionary = D.enemy_def(kind)
	var c: Color = def["color"]
	var acc: Color = def["accent"]
	match kind:
		"walker":
			_add_walker(st, c, acc)
		"runner":
			_add_runner(st, c, acc)
		"iron":
			_add_iron(st, c, acc)
		"summoner":
			_add_summoner(st, c, acc)
		"spawnling":
			_add_spawnling(st, c, acc)
		"boss":
			_add_boss(st, c, acc)
		_:
			_add_walker(st, c, acc)
	var mesh := _finish(st)
	_mesh_cache[key] = mesh
	return mesh


static func _add_walker(st: SurfaceTool, c: Color, acc: Color) -> void:
	add_box(st, Vector3(-0.16, 0.34, 0.1), Vector3(0.18, 0.68, 0.22), c.darkened(0.22))
	add_box(st, Vector3(0.16, 0.34, -0.1), Vector3(0.18, 0.68, 0.22), c.darkened(0.22))
	add_box(st, Vector3(0, 0.78, 0), Vector3(0.55, 0.5, 0.36), c)
	add_cyl(st, Vector3(0, 0.72, 0), 0.34, 0.46, 0.7, 6, c.darkened(0.08))
	add_sphere(st, Vector3(0, 1.28, -0.08), 0.23, Color("#C9C3A5"), Vector3(1.0, 0.92, 1.0), 6, 3)
	add_cyl(st, Vector3(0, 1.42, -0.02), 0.02, 0.3, 0.28, 6, c.darkened(0.18))
	add_box(st, Vector3(0, 1.05, 0.28), Vector3(0.5, 0.08, 0.3), acc.darkened(0.25))
	var spear_from := Vector3(0.36, 0.6, -0.15)
	add_box(st, Vector3(0.36, 1.0, -0.3), Vector3(0.06, 1.5, 0.06), Color("#5A4B3A"), Vector3(20, 0, -8))
	add_box(st, Vector3(0.38, 1.72, -0.48), Vector3(0.06, 0.28, 0.16), acc, Vector3(20, 0, -8))
	add_box(st, Vector3(0, 1.18, -0.3), Vector3(0.46, 0.06, 0.04), acc.darkened(0.15))


static func _add_runner(st: SurfaceTool, c: Color, acc: Color) -> void:
	add_box(st, Vector3(0, 0.55, 0), Vector3(0.5, 0.4, 1.0), c)
	add_sphere(st, Vector3(0, 0.62, -0.55), 0.3, c.darkened(0.08), Vector3(0.9, 0.8, 1.1), 6, 3)
	add_sphere(st, Vector3(0, 0.56, -0.82), 0.2, Color("#C9C3A5"), Vector3(0.9, 0.8, 1.0), 5, 3)
	for sx in [-0.22, 0.22]:
		for sz in [-0.3, 0.35]:
			add_box(st, Vector3(sx, 0.26, sz), Vector3(0.11, 0.52, 0.13), c.darkened(0.28))
	add_box(st, Vector3(0, 0.72, 0.2), Vector3(0.42, 0.12, 0.6), acc.darkened(0.2))
	add_box(st, Vector3(0, 0.72, 0.62), Vector3(0.1, 0.1, 0.5), c.darkened(0.3), Vector3(-24, 0, 0))


static func _add_iron(st: SurfaceTool, c: Color, acc: Color) -> void:
	add_sphere(st, Vector3(0, 0.72, 0.05), 0.82, c.darkened(0.1), Vector3(1.1, 0.8, 1.25), 7, 4)
	add_sphere(st, Vector3(0, 0.82, 0.62), 0.48, c, Vector3(1.0, 0.75, 0.9), 6, 3)
	for sx in [-0.55, 0.55]:
		add_box(st, Vector3(sx, 0.55, -0.35), Vector3(0.3, 0.1, 0.9), acc.darkened(0.25), Vector3(0, 0, sx * 10))
		add_box(st, Vector3(sx, 0.55, 0.38), Vector3(0.28, 0.1, 0.8), acc.darkened(0.35), Vector3(0, 0, -sx * 10))
		for sz in [-0.45, 0.05, 0.5]:
			add_box(st, Vector3(sx, 0.28, sz), Vector3(0.14, 0.5, 0.15), c.darkened(0.3))
	add_cyl(st, Vector3(0, 0.95, -0.78), 0.0, 0.16, 0.55, 5, acc, Vector3(-70, 0, 0))
	add_box(st, Vector3(0, 1.12, 0.1), Vector3(0.9, 0.16, 0.9), acc.darkened(0.15))
	add_sphere(st, Vector3(0, 1.25, -0.3), 0.2, acc, Vector3.ONE, 4, 2)


static func _add_summoner(st: SurfaceTool, c: Color, acc: Color) -> void:
	add_cyl(st, Vector3(0, 0.9, 0), 0.28, 0.62, 1.8, 7, c)
	add_cyl(st, Vector3(0, 1.85, 0), 0.35, 0.28, 0.24, 7, c.darkened(0.18))
	add_sphere(st, Vector3(0, 2.12, -0.03), 0.24, Color("#B9C4B2"), Vector3(1.0, 0.95, 1.0), 6, 3)
	add_cyl(st, Vector3(0, 2.2, 0), 0.0, 0.36, 0.5, 6, c.darkened(0.3))
	add_box(st, Vector3(-0.62, 1.35, 0), Vector3(0.07, 2.3, 0.07), Color("#504238"), Vector3(0, 0, -8))
	add_sphere(st, Vector3(-0.7, 2.55, 0), 0.18, acc, Vector3.ONE, 6, 3)
	add_flat_ring(st, Vector3(0, 0.04, 0), 0.45, 0.62, 10, acc.darkened(0.25), 0.0)


static func _add_spawnling(st: SurfaceTool, c: Color, acc: Color) -> void:
	add_cyl(st, Vector3(0, 0.38, 0), 0.2, 0.36, 0.76, 6, c)
	add_sphere(st, Vector3(0, 0.8, -0.05), 0.18, Color("#CDD6C5"), Vector3.ONE, 5, 3)
	add_box(st, Vector3(0, 0.6, 0.2), Vector3(0.36, 0.06, 0.18), acc.darkened(0.2))
	add_box(st, Vector3(-0.12, 0.16, 0.06), Vector3(0.1, 0.32, 0.1), c.darkened(0.3))
	add_box(st, Vector3(0.12, 0.16, -0.06), Vector3(0.1, 0.32, 0.1), c.darkened(0.3))


static func _add_boss(st: SurfaceTool, c: Color, acc: Color) -> void:
	add_cyl(st, Vector3(-0.62, 0.8, 0), 0.28, 0.42, 1.6, 6, c.darkened(0.2))
	add_cyl(st, Vector3(0.62, 0.8, 0), 0.28, 0.42, 1.6, 6, c.darkened(0.2))
	add_sphere(st, Vector3(0, 2.0, 0), 1.15, c, Vector3(1.0, 0.95, 0.9), 8, 4)
	add_box(st, Vector3(0, 2.2, 0.55), Vector3(1.6, 1.2, 0.5), c.darkened(0.05), Vector3(-10, 0, 0))
	add_sphere(st, Vector3(0, 3.15, -0.1), 0.42, c.darkened(0.1), Vector3(1.0, 0.9, 1.0), 7, 3)
	add_sphere(st, Vector3(0, 3.25, -0.45), 0.16, acc, Vector3(1.0, 0.8, 1.0), 5, 3)
	add_sphere(st, Vector3(-1.2, 2.5, 0.1), 0.55, c.darkened(0.16), Vector3(1.0, 0.9, 1.0), 6, 3)
	add_sphere(st, Vector3(1.2, 2.5, 0.1), 0.55, c.darkened(0.16), Vector3(1.0, 0.9, 1.0), 6, 3)
	add_box(st, Vector3(-1.65, 1.65, 0.1), Vector3(0.4, 1.3, 0.55), c.darkened(0.25), Vector3(0, 0, -10))
	add_box(st, Vector3(1.65, 1.65, 0.1), Vector3(0.4, 1.3, 0.55), c.darkened(0.25), Vector3(0, 0, 10))
	# 熔心裂纹
	for i in range(5):
		var x := -0.7 + 0.35 * float(i)
		add_box(st, Vector3(x, 1.6 + 0.15 * float(i % 3), 0.82), Vector3(0.07, 0.4, 0.05), acc)
	add_sphere(st, Vector3(0, 1.55, 0.8), 0.24, acc, Vector3(1.0, 1.2, 0.7), 5, 3)
	add_sphere(st, Vector3(0, 2.05, -1.05), 0.34, acc, Vector3(1.1, 1.2, 0.7), 6, 3)
	add_sphere(st, Vector3(0, 2.05, 1.05), 0.48, acc, Vector3(1.0, 1.1, 0.8), 6, 3)
	add_sphere(st, Vector3(0, 2.6, 1.1), 0.34, acc, Vector3(1.0, 1.0, 0.8), 6, 3)
	add_sphere(st, Vector3(-1.2, 2.9, 0.0), 0.22, acc, Vector3.ONE, 5, 3)
	add_sphere(st, Vector3(1.2, 2.9, 0.0), 0.22, acc, Vector3.ONE, 5, 3)
	add_flat_ring(st, Vector3(0, 0.05, 0), 0.9, 1.3, 12, acc.darkened(0.35), 0.0)


# ---------------------------------------------------------------- gate / portal

static func build_gate() -> Node3D:
	var root := Node3D.new()
	var st := _st()
	var stone := Color("#7A7164")
	# 圆形石台 + 金环 + 台阶
	add_cyl(st, Vector3(0, 0.18, 0), 3.35, 3.5, 0.36, 10, stone.darkened(0.14))
	add_cyl(st, Vector3(0, 0.38, 0), 3.0, 3.1, 0.16, 10, stone)
	add_flat_ring(st, Vector3(0, 0, 0), 2.55, 2.78, 24, D.C_GOLD_DARK, 0.48)
	for i in range(3):
		var w := 6.4 - 1.0 * float(i)
		add_box(st, Vector3(0, 0.08 + 0.12 * float(i), -3.7 - 0.55 * float(i)), Vector3(w, 0.22, 0.9), stone.darkened(0.18 - 0.03 * float(i)))
	# 两根细灯柱
	for sx in [-3.15, 3.15]:
		add_box(st, Vector3(sx, 2.15, -0.5), Vector3(0.72, 4.3, 0.72), stone.darkened(0.2))
		add_box(st, Vector3(sx, 4.4, -0.5), Vector3(1.0, 0.24, 1.0), D.C_GOLD_DARK)
		add_box(st, Vector3(sx, 3.1, -0.95), Vector3(0.09, 1.3, 0.7), Color("#7C3E33"))
		add_sphere(st, Vector3(sx, 4.62, -0.5), 0.2, D.C_GOLD, Vector3(1.0, 1.2, 1.0), 5, 3)
	# 后方灯塔（细）
	add_cyl(st, Vector3(0, 2.7, 2.1), 0.75, 1.0, 5.4, 6, stone.darkened(0.2))
	add_cyl(st, Vector3(0, 5.5, 2.1), 1.18, 0.95, 0.34, 6, D.C_GOLD_DARK)
	add_cyl(st, Vector3(0, 5.8, 2.1), 0.58, 0.8, 0.4, 6, stone.darkened(0.08))
	# 低矮侧护栏
	add_box(st, Vector3(-4.15, 0.85, 1.2), Vector3(1.7, 0.4, 0.45), stone.darkened(0.25))
	add_box(st, Vector3(4.15, 0.85, 1.2), Vector3(1.7, 0.4, 0.45), stone.darkened(0.28))
	# 台阶边碎石
	add_sphere(st, Vector3(-2.9, 0.3, -4.4), 0.3, stone.darkened(0.25), Vector3(1.1, 0.7, 0.9), 5, 3)
	add_sphere(st, Vector3(3.0, 0.24, -4.6), 0.24, stone.darkened(0.3), Vector3(1.0, 0.6, 0.9), 5, 3)
	var mi := MeshInstance3D.new()
	mi.mesh = _finish(st)
	mi.material_override = body_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	# 可换色的核心（灯火）
	var cst := _st()
	add_cyl(cst, Vector3(0, 1.45, 0), 0.0, 0.5, 1.3, 5, Color.WHITE)
	add_cyl(cst, Vector3(0, 0.78, 0), 0.0, 0.32, 0.55, 5, Color.WHITE, Vector3(180, 0, 0))
	add_flat_ring(cst, Vector3(0, 0, 0), 0.75, 0.92, 16, Color.WHITE, 0.52)
	var core := MeshInstance3D.new()
	core.mesh = _finish(cst)
	var cm := StandardMaterial3D.new()
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.albedo_color = D.C_CYAN
	core.material_override = cm
	core.position = Vector3(0, 0.5, -0.1)
	core.scale = Vector3.ONE * 1.3
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(core)
	root.set_meta("core", core)
	# 塔顶信标：菱形晶体
	var bst := _st()
	add_cyl(bst, Vector3(0, 0.75, 0), 0.0, 0.28, 0.55, 4, Color.WHITE)
	add_cyl(bst, Vector3(0, 0.95, 0), 0.0, 0.34, 0.5, 4, Color.WHITE, Vector3(180, 0, 0))
	var beacon := MeshInstance3D.new()
	beacon.mesh = _finish(bst)
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(1.0, 0.88, 0.58)
	beacon.material_override = bm
	beacon.position = Vector3(0, 6.2, 2.1)
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beacon)
	root.set_meta("beacon", beacon)
	# 门前发光平面
	var portal_plane := MeshInstance3D.new()
	var pq := QuadMesh.new()
	pq.size = Vector2(5.2, 3.8)
	portal_plane.mesh = pq
	var ppm := StandardMaterial3D.new()
	ppm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ppm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ppm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ppm.albedo_texture = soft_texture()
	ppm.albedo_color = Color(0.55, 1.0, 0.9, 0.36)
	ppm.cull_mode = BaseMaterial3D.CULL_DISABLED
	portal_plane.material_override = ppm
	portal_plane.position = Vector3(0, 2.4, -1.25)
	portal_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(portal_plane)
	root.set_meta("portal_plane", portal_plane)
	# 大光晕
	var glow := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(8, 8)
	glow.mesh = q
	glow.material_override = glow_material(Color(D.C_CYAN.r, D.C_CYAN.g, D.C_CYAN.b, 0.3))
	glow.position = Vector3(0, 3.0, -0.7)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glow)
	root.set_meta("glow", glow)
	return root


static func build_portal() -> Node3D:
	var root := Node3D.new()
	var st := _st()
	var stone := Color("#4A4552")
	add_box(st, Vector3(-1.6, 1.8, 0), Vector3(0.7, 3.6, 0.7), stone.darkened(0.1), Vector3(0, 0, 6))
	add_box(st, Vector3(1.6, 1.8, 0), Vector3(0.7, 3.6, 0.7), stone.darkened(0.15), Vector3(0, 0, -6))
	add_box(st, Vector3(0, 3.7, 0), Vector3(3.4, 0.5, 0.7), stone.darkened(0.25))
	add_sphere(st, Vector3(-1.9, 0.3, 0.4), 0.45, stone.darkened(0.3), Vector3(1.1, 0.6, 1.0), 5, 3)
	add_sphere(st, Vector3(1.9, 0.25, -0.3), 0.38, stone.darkened(0.3), Vector3(1.0, 0.6, 1.0), 5, 3)
	var mi := MeshInstance3D.new()
	mi.mesh = _finish(st)
	mi.material_override = body_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	var glow := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(3.2, 4.2)
	glow.mesh = q
	glow.position = Vector3(0, 1.9, -0.35)
	glow.material_override = glow_material(Color(0.55, 0.4, 0.95, 0.35))
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glow)
	return root


static func build_shadow_mesh() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.orientation = PlaneMesh.FACE_Y
	return q


static func make_shadow(scale: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	mi.material_override = shadow_material()
	mi.scale = Vector3(scale, 1, scale * 0.72)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func build_backdrop() -> MeshInstance3D:
	var st := _st()
	var c_bottom := Color("#0B0912")
	var c_top := Color("#241A23")
	var outer := Color("#120E18")
	var w := 180.0
	var y0 := -24.0
	var y1 := 62.0
	var z := -72.0
	var a := Vector3(-w * 0.5, y0, z)
	var b := Vector3(w * 0.5, y0, z)
	var c := Vector3(w * 0.5, y1, z)
	var d := Vector3(-w * 0.5, y1, z)
	add_flat_quad(st, a, d, c, b, Color.WHITE)
	# 手动重写颜色：底暗顶暖的竖向渐变
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	st2.set_normal(Vector3.BACK)
	st2.set_color(c_top)
	st2.add_vertex(d)
	st2.set_color(c_top)
	st2.add_vertex(c)
	st2.set_color(c_bottom)
	st2.add_vertex(b)
	st2.set_color(c_top)
	st2.add_vertex(d)
	st2.set_color(c_bottom)
	st2.add_vertex(b)
	st2.set_color(c_bottom)
	st2.add_vertex(a)
	var mesh := st2.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
