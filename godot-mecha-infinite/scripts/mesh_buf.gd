class_name MeshBuf
extends RefCounted
## 轻量程序化网格缓冲：直接向 Packed 数组追加三角形/四边形/基础体，全部带顶点色（线性空间）。
## 顶点色约定：世界 shader 直接作为线性颜色使用；发光面用 COLOR.a 当强度。
## 绕序：Godot 正面为顺时针，add_quad/add_tri 依照 hint（期望外法线）自动翻转。

var v: PackedVector3Array = PackedVector3Array()
var n: PackedVector3Array = PackedVector3Array()
var c: PackedColorArray = PackedColorArray()
var idx: PackedInt32Array = PackedInt32Array()


static func lin(hex: String) -> Color:
	var col: Color = Color(hex)
	return col.srgb_to_linear()


static func lin_a(hex: String, alpha: float) -> Color:
	var col: Color = Color(hex)
	col = col.srgb_to_linear()
	col.a = alpha
	return col


static func vary(col: Color, k: float) -> Color:
	var out: Color = Color(col.r * k, col.g * k, col.b * k, col.a)
	return out


func _push(p: Vector3, nrm: Vector3, col: Color) -> int:
	var i: int = v.size()
	v.append(p)
	n.append(nrm)
	c.append(col)
	return i


func add_tri(a: Vector3, b: Vector3, cc: Vector3, col: Color, hint: Vector3 = Vector3.ZERO) -> void:
	var g: Vector3 = (b - a).cross(cc - a)
	if g.length_squared() < 1e-12:
		return
	if hint != Vector3.ZERO and g.dot(hint) < 0.0:
		var t: Vector3 = b
		b = cc
		cc = t
		g = -g
	var nn: Vector3 = g.normalized()
	var i0: int = _push(a, nn, col)
	var i1: int = _push(cc, nn, col)
	var i2: int = _push(b, nn, col)
	idx.append(i0)
	idx.append(i1)
	idx.append(i2)


func add_tri_smooth(a: Vector3, b: Vector3, cc: Vector3, na: Vector3, nb: Vector3, nc: Vector3, col: Color) -> void:
	var g: Vector3 = (b - a).cross(cc - a)
	if g.length_squared() < 1e-12:
		return
	var avg: Vector3 = na + nb + nc
	if g.dot(avg) < 0.0:
		var t: Vector3 = b
		b = cc
		cc = t
		var tn: Vector3 = nb
		nb = nc
		nc = tn
	var i0: int = _push(a, na.normalized(), col)
	var i1: int = _push(cc, nc.normalized(), col)
	var i2: int = _push(b, nb.normalized(), col)
	idx.append(i0)
	idx.append(i1)
	idx.append(i2)


func add_quad(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, col: Color, hint: Vector3 = Vector3.ZERO) -> void:
	add_tri(a, b, cc, col, hint)
	add_tri(a, cc, d, col, hint)


func add_quad_smooth(a: Vector3, b: Vector3, cc: Vector3, d: Vector3,
		na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3, col: Color) -> void:
	add_tri_smooth(a, b, cc, na, nb, nc, col)
	add_tri_smooth(a, cc, d, na, nc, nd, col)


func add_box(xf: Transform3D, size: Vector3, col: Color) -> void:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var b: Basis = xf.basis
	var o: Vector3 = xf.origin
	var p0: Vector3 = o + b * Vector3(-hx, -hy, -hz)
	var p1: Vector3 = o + b * Vector3(hx, -hy, -hz)
	var p2: Vector3 = o + b * Vector3(hx, -hy, hz)
	var p3: Vector3 = o + b * Vector3(-hx, -hy, hz)
	var p4: Vector3 = o + b * Vector3(-hx, hy, -hz)
	var p5: Vector3 = o + b * Vector3(hx, hy, -hz)
	var p6: Vector3 = o + b * Vector3(hx, hy, hz)
	var p7: Vector3 = o + b * Vector3(-hx, hy, hz)
	add_quad(p0, p1, p5, p4, col, b * Vector3(0, 0, -1))
	add_quad(p3, p2, p6, p7, col, b * Vector3(0, 0, 1))
	add_quad(p0, p3, p7, p4, col, b * Vector3(-1, 0, 0))
	add_quad(p1, p2, p6, p5, col, b * Vector3(1, 0, 0))
	add_quad(p0, p1, p2, p3, col, b * Vector3(0, -1, 0))
	add_quad(p4, p5, p6, p7, col, b * Vector3(0, 1, 0))


func add_box_c(center: Vector3, size: Vector3, col: Color, yaw: float = 0.0, pitch: float = 0.0, roll: float = 0.0) -> void:
	var b: Basis = Basis.from_euler(Vector3(pitch, yaw, roll))
	add_box(Transform3D(b, center), size, col)


func add_cyl(xf: Transform3D, r_bot: float, r_top: float, h: float, sides: int, col: Color, caps: bool = true) -> void:
	var b: Basis = xf.basis
	var o: Vector3 = xf.origin
	for i in sides:
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var d0: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
		var d1: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
		var q0: Vector3 = o + b * (d0 * r_bot)
		var q1: Vector3 = o + b * (d1 * r_bot)
		var q2: Vector3 = o + b * (d1 * r_top + Vector3(0.0, h, 0.0))
		var q3: Vector3 = o + b * (d0 * r_top + Vector3(0.0, h, 0.0))
		var hint: Vector3 = b * ((d0 + d1) * 0.5)
		add_quad(q0, q1, q2, q3, col, hint)
		if caps:
			var tc: Vector3 = o + b * Vector3(0.0, h, 0.0)
			add_tri(tc, q3, q2, col, b * Vector3(0, 1, 0))
			add_tri(o, q0, q1, col, b * Vector3(0, -1, 0))


func add_cone(xf: Transform3D, r: float, h: float, sides: int, col: Color) -> void:
	var b: Basis = xf.basis
	var o: Vector3 = xf.origin
	var apex: Vector3 = o + b * Vector3(0.0, h, 0.0)
	for i in sides:
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var d0: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
		var d1: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
		var q0: Vector3 = o + b * (d0 * r)
		var q1: Vector3 = o + b * (d1 * r)
		add_tri(q0, q1, apex, col, b * ((d0 + d1) * 0.5 + Vector3(0, 0.35, 0)))
		add_tri(o, q0, q1, col, b * Vector3(0, -1, 0))


func add_pyr(xf: Transform3D, hw: float, hd: float, h: float, col: Color) -> void:
	var b: Basis = xf.basis
	var o: Vector3 = xf.origin
	var q0: Vector3 = o + b * Vector3(-hw, 0, -hd)
	var q1: Vector3 = o + b * Vector3(hw, 0, -hd)
	var q2: Vector3 = o + b * Vector3(hw, 0, hd)
	var q3: Vector3 = o + b * Vector3(-hw, 0, hd)
	var apex: Vector3 = o + b * Vector3(0, h, 0)
	add_tri(q0, q1, apex, col, b * Vector3(0, 0, -1) + b * Vector3(0, 0.6, 0))
	add_tri(q1, q2, apex, col, b * Vector3(1, 0, 0) + b * Vector3(0, 0.6, 0))
	add_tri(q2, q3, apex, col, b * Vector3(0, 0, 1) + b * Vector3(0, 0.6, 0))
	add_tri(q3, q0, apex, col, b * Vector3(-1, 0, 0) + b * Vector3(0, 0.6, 0))
	add_quad(q0, q1, q2, q3, col, b * Vector3(0, -1, 0))


func add_sphere(xf: Transform3D, radius: float, segs: int, rings: int, col: Color) -> void:
	var b: Basis = xf.basis
	var o: Vector3 = xf.origin
	for j in rings:
		var v0: float = PI * float(j) / float(rings) - PI * 0.5
		var v1: float = PI * float(j + 1) / float(rings) - PI * 0.5
		for i in segs:
			var u0: float = TAU * float(i) / float(segs)
			var u1: float = TAU * float(i + 1) / float(segs)
			var n00: Vector3 = Vector3(cos(v0) * cos(u0), sin(v0), cos(v0) * sin(u0))
			var n10: Vector3 = Vector3(cos(v0) * cos(u1), sin(v0), cos(v0) * sin(u1))
			var n11: Vector3 = Vector3(cos(v1) * cos(u1), sin(v1), cos(v1) * sin(u1))
			var n01: Vector3 = Vector3(cos(v1) * cos(u0), sin(v1), cos(v1) * sin(u0))
			var p00: Vector3 = o + b * (n00 * radius)
			var p10: Vector3 = o + b * (n10 * radius)
			var p11: Vector3 = o + b * (n11 * radius)
			var p01: Vector3 = o + b * (n01 * radius)
			add_quad_smooth(p00, p10, p11, p01, b * n00, b * n10, b * n11, b * n01, col)


func add_torus(xf: Transform3D, major_r: float, minor_r: float, mseg: int, nseg: int, col: Color) -> void:
	var b: Basis = xf.basis
	var o: Vector3 = xf.origin
	for i in mseg:
		var u0: float = TAU * float(i) / float(mseg)
		var u1: float = TAU * float(i + 1) / float(mseg)
		for j in nseg:
			var w0: float = TAU * float(j) / float(nseg)
			var w1: float = TAU * float(j + 1) / float(nseg)
			var n00: Vector3 = Vector3(cos(w0) * cos(u0), sin(w0), cos(w0) * sin(u0))
			var n10: Vector3 = Vector3(cos(w0) * cos(u1), sin(w0), cos(w0) * sin(u1))
			var n11: Vector3 = Vector3(cos(w1) * cos(u1), sin(w1), cos(w1) * sin(u1))
			var n01: Vector3 = Vector3(cos(w1) * cos(u0), sin(w1), cos(w1) * sin(u0))
			var p00: Vector3 = o + b * ((Vector3(cos(u0), 0, sin(u0)) * major_r) + n00 * minor_r)
			var p10: Vector3 = o + b * ((Vector3(cos(u1), 0, sin(u1)) * major_r) + n10 * minor_r)
			var p11: Vector3 = o + b * ((Vector3(cos(u1), 0, sin(u1)) * major_r) + n11 * minor_r)
			var p01: Vector3 = o + b * ((Vector3(cos(u0), 0, sin(u0)) * major_r) + n01 * minor_r)
			add_quad_smooth(p00, p10, p11, p01, b * n00, b * n10, b * n11, b * n01, col)


func add_octa(xf: Transform3D, rx: float, ry: float, rz: float, col: Color) -> void:
	var b: Basis = xf.basis
	var o: Vector3 = xf.origin
	var px: Vector3 = o + b * Vector3(rx, 0, 0)
	var nx: Vector3 = o + b * Vector3(-rx, 0, 0)
	var py: Vector3 = o + b * Vector3(0, ry, 0)
	var ny: Vector3 = o + b * Vector3(0, -ry, 0)
	var pz: Vector3 = o + b * Vector3(0, 0, rz)
	var nz: Vector3 = o + b * Vector3(0, 0, -rz)
	add_tri(px, py, pz, col, (px + py + pz) / 3.0 - o)
	add_tri(pz, py, nx, col, (pz + py + nx) / 3.0 - o)
	add_tri(nx, py, nz, col, (nx + py + nz) / 3.0 - o)
	add_tri(nz, py, px, col, (nz + py + px) / 3.0 - o)
	add_tri(px, pz, ny, col, (px + pz + ny) / 3.0 - o)
	add_tri(pz, nx, ny, col, (pz + nx + ny) / 3.0 - o)
	add_tri(nx, nz, ny, col, (nx + nz + ny) / 3.0 - o)
	add_tri(nz, px, ny, col, (nz + px + ny) / 3.0 - o)


func to_surface() -> Array:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


static func build_mesh(solid: MeshBuf, solid_mat: Material, glow: MeshBuf = null, glow_mat: Material = null) -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	if solid != null and solid.idx.size() > 0:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, solid.to_surface())
		mesh.surface_set_material(mesh.get_surface_count() - 1, solid_mat)
	if glow != null and glow.idx.size() > 0 and glow_mat != null:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, glow.to_surface())
		mesh.surface_set_material(mesh.get_surface_count() - 1, glow_mat)
	return mesh


static func surface_tri_count(mesh: ArrayMesh) -> int:
	if mesh == null:
		return 0
	var total: int = 0
	for s in mesh.get_surface_count():
		var arrs: Array = mesh.surface_get_arrays(s)
		var idxs: PackedInt32Array = arrs[Mesh.ARRAY_INDEX]
		if idxs != null:
			total += idxs.size() / 3
		else:
			var vv: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
			total += vv.size() / 3
	return total
