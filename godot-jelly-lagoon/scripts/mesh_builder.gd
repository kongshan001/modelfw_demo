class_name MeshBuilder
extends RefCounted
# 程序化几何累加器：顶点/法线/顶点色/UV/索引 → ArrayMesh。
# 所有场景物件（棕榈、珊瑚、栈桥、别墅、水上飞机）都由基础体组合并合并成少量网格，控制 draw call。
# 法线一律显式给出（box/cylinder/ellipsoid/pyramid/fan 各自的外法线），shader 为 unshaded + cull_disabled，
# 不依赖绕序；薄片（海扇/鱼尾）正反同法线（风格化可接受）。

var verts := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uvs := PackedVector2Array()
var indices := PackedInt32Array()

func vertex_count() -> int:
	return verts.size()

func triangle_count() -> int:
	return indices.size() / 3

func _push(v: Vector3, n: Vector3, c: Color, uv: Vector2) -> int:
	var i := verts.size()
	verts.append(v)
	normals.append(n)
	colors.append(c)
	uvs.append(uv)
	return i

func add_tri_n(a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color, xf: Transform3D = Transform3D.IDENTITY) -> void:
	var wn := (xf.basis * n).normalized()
	var base := _push(xf * a, wn, col, Vector2(0.0, 0.0))
	_push(xf * b, wn, col, Vector2(1.0, 0.0))
	_push(xf * c, wn, col, Vector2(0.0, 1.0))
	indices.append(base)
	indices.append(base + 1)
	indices.append(base + 2)

func add_quad_n(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color, xf: Transform3D = Transform3D.IDENTITY) -> void:
	var wn := (xf.basis * n).normalized()
	var base := _push(xf * a, wn, col, Vector2(0.0, 1.0))
	_push(xf * b, wn, col, Vector2(1.0, 1.0))
	_push(xf * c, wn, col, Vector2(1.0, 0.0))
	_push(xf * d, wn, col, Vector2(0.0, 0.0))
	indices.append(base)
	indices.append(base + 1)
	indices.append(base + 2)
	indices.append(base)
	indices.append(base + 2)
	indices.append(base + 3)

func add_tri_col(a: Vector3, b: Vector3, c: Vector3, col: Color, xf: Transform3D = Transform3D.IDENTITY) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-14:
		return
	n = n.normalized()
	add_tri_n(a, b, c, n, col, xf)

func add_quad_up(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, xf: Transform3D = Transform3D.IDENTITY) -> void:
	# 叶片类薄片：法线尽量朝上（+Y），两面受光都亮。
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-14:
		return
	n = n.normalized()
	if n.y < 0.0:
		n = -n
	add_quad_n(a, b, c, d, n, col, xf)

func add_box(center: Vector3, size: Vector3, col: Color, xf: Transform3D = Transform3D.IDENTITY, top_col: Color = Color(0, 0, 0, 0), side_col: Color = Color(0, 0, 0, 0)) -> void:
	var h := size * 0.5
	var c := center
	var p000 := c + Vector3(-h.x, -h.y, -h.z)
	var p100 := c + Vector3(h.x, -h.y, -h.z)
	var p010 := c + Vector3(-h.x, h.y, -h.z)
	var p110 := c + Vector3(h.x, h.y, -h.z)
	var p001 := c + Vector3(-h.x, -h.y, h.z)
	var p101 := c + Vector3(h.x, -h.y, h.z)
	var p011 := c + Vector3(-h.x, h.y, h.z)
	var p111 := c + Vector3(h.x, h.y, h.z)
	var sc := col if side_col.a <= 0.0 else side_col
	var tc := col if top_col.a <= 0.0 else top_col
	add_quad_n(p001, p101, p111, p011, Vector3(0, 0, 1), sc, xf)
	add_quad_n(p100, p000, p010, p110, Vector3(0, 0, -1), sc, xf)
	add_quad_n(p101, p100, p110, p111, Vector3(1, 0, 0), sc, xf)
	add_quad_n(p000, p001, p011, p010, Vector3(-1, 0, 0), sc, xf)
	add_quad_n(p010, p011, p111, p110, Vector3(0, 1, 0), tc, xf)
	add_quad_n(p000, p100, p101, p001, Vector3(0, -1, 0), col, xf)

func add_cylinder(p0: Vector3, p1: Vector3, r0: float, r1: float, segs: int, col: Color, xf: Transform3D = Transform3D.IDENTITY, caps: bool = true, top_col: Color = Color(0, 0, 0, 0)) -> void:
	var axis := p1 - p0
	var length := axis.length()
	if length < 1e-6:
		return
	var ay := axis / length
	var ref := Vector3.UP if absf(ay.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var ax := ay.cross(ref).normalized()
	var az := ax.cross(ay).normalized()
	var tc := col if top_col.a <= 0.0 else top_col
	var ring0: Array[Vector3] = []
	var ring1: Array[Vector3] = []
	var nrm: Array[Vector3] = []
	for i in segs + 1:
		var ang := TAU * float(i) / float(segs)
		var dir := ax * cos(ang) + az * sin(ang)
		ring0.append(p0 + dir * r0)
		ring1.append(p1 + dir * r1)
		var slope := (r0 - r1) / length
		nrm.append((dir + ay * slope).normalized())
	for i in segs:
		var a0 := ring0[i]
		var a1 := ring0[i + 1]
		var b0 := ring1[i]
		var b1 := ring1[i + 1]
		var n0 := nrm[i]
		var n1 := nrm[i + 1]
		var i0 := _push(xf * a0, (xf.basis * n0).normalized(), col, Vector2(float(i) / segs, 1.0))
		var i1 := _push(xf * a1, (xf.basis * n1).normalized(), col, Vector2(float(i + 1) / segs, 1.0))
		var i2 := _push(xf * b1, (xf.basis * n1).normalized(), tc, Vector2(float(i + 1) / segs, 0.0))
		var i3 := _push(xf * b0, (xf.basis * n0).normalized(), tc, Vector2(float(i) / segs, 0.0))
		indices.append(i0); indices.append(i3); indices.append(i2)
		indices.append(i0); indices.append(i2); indices.append(i1)
	if caps:
		var cap_n := (xf.basis * (-ay)).normalized()
		var cap_n2 := (xf.basis * ay).normalized()
		if r0 > 1e-5:
			var c0 := _push(xf * p0, cap_n, col, Vector2(0.5, 0.5))
			var ring_i: Array[int] = []
			for i in segs + 1:
				var ang := TAU * float(i) / float(segs)
				var dir := ax * cos(ang) + az * sin(ang)
				ring_i.append(_push(xf * (p0 + dir * r0), cap_n, col, Vector2(0.5 + cos(ang) * 0.5, 0.5 + sin(ang) * 0.5)))
			for i in segs:
				indices.append(c0); indices.append(ring_i[i]); indices.append(ring_i[i + 1])
		if r1 > 1e-5:
			var c1 := _push(xf * p1, cap_n2, tc, Vector2(0.5, 0.5))
			var ring_o: Array[int] = []
			for i in segs + 1:
				var ang := TAU * float(i) / float(segs)
				var dir := ax * cos(ang) + az * sin(ang)
				ring_o.append(_push(xf * (p1 + dir * r1), cap_n2, tc, Vector2(0.5 + cos(ang) * 0.5, 0.5 + sin(ang) * 0.5)))
			for i in segs:
				indices.append(c1); indices.append(ring_o[i + 1]); indices.append(ring_o[i])

func add_ellipsoid(center: Vector3, radii: Vector3, seg_u: int, seg_v: int, col: Color, xf: Transform3D = Transform3D.IDENTITY, col2: Color = Color(0, 0, 0, 0), jitter: float = 0.0, rng: RandomNumberGenerator = null) -> void:
	var c2 := col if col2.a <= 0.0 else col2
	var grid: Array[int] = []
	for v in seg_v + 1:
		var phi := PI * float(v) / float(seg_v)
		var sp := sin(phi)
		var cp := cos(phi)
		for u in seg_u + 1:
			var th := TAU * float(u) / float(seg_u)
			var dir := Vector3(sp * cos(th), cp, sp * sin(th))
			var jr := 1.0
			if jitter > 0.0 and rng != null:
				jr += rng.randf_range(-jitter, jitter)
			var local := Vector3(center.x + dir.x * radii.x * jr, center.y + dir.y * radii.y * jr, center.z + dir.z * radii.z * jr)
			var nlocal := Vector3(dir.x / maxf(radii.x, 1e-4), dir.y / maxf(radii.y, 1e-4), dir.z / maxf(radii.z, 1e-4)).normalized()
			var cc := col.lerp(c2, clampf(1.0 - float(v) / float(seg_v), 0.0, 1.0))
			grid.append(_push(xf * local, (xf.basis * nlocal).normalized(), cc, Vector2(float(u) / seg_u, float(v) / seg_v)))
	for v in seg_v:
		for u in seg_u:
			var a := grid[v * (seg_u + 1) + u]
			var b := grid[v * (seg_u + 1) + u + 1]
			var c := grid[(v + 1) * (seg_u + 1) + u]
			var d := grid[(v + 1) * (seg_u + 1) + u + 1]
			indices.append(a); indices.append(c); indices.append(b)
			indices.append(b); indices.append(c); indices.append(d)

func add_brain_coral(center: Vector3, radius: float, seg_u: int, seg_v: int, col: Color, groove: Color, xf: Transform3D = Transform3D.IDENTITY) -> void:
	# 脑珊瑚：半径带沟回起伏 + 沟/脊双色
	var grid: Array[int] = []
	for v in seg_v + 1:
		var phi := PI * float(v) / float(seg_v)
		var sp := sin(phi)
		var cp := cos(phi)
		for u in seg_u + 1:
			var th := TAU * float(u) / float(seg_u)
			var dir := Vector3(sp * cos(th), cp * 0.86, sp * sin(th))
			var wave := sin(th * 9.0 + sin(phi * 6.0) * 1.5) * sin(phi * 8.0)
			var rr := radius * (1.0 + 0.065 * wave)
			var cc := col.lerp(groove, clampf(0.5 + 0.5 * sin(th * 9.0 + sin(phi * 6.0) * 1.5), 0.0, 1.0))
			var local := center + dir * rr
			grid.append(_push(xf * local, (xf.basis * dir.normalized()).normalized(), cc, Vector2(float(u) / seg_u, float(v) / seg_v)))
	for v in seg_v:
		for u in seg_u:
			var a := grid[v * (seg_u + 1) + u]
			var b := grid[v * (seg_u + 1) + u + 1]
			var c := grid[(v + 1) * (seg_u + 1) + u]
			var d := grid[(v + 1) * (seg_u + 1) + u + 1]
			indices.append(a); indices.append(c); indices.append(b)
			indices.append(b); indices.append(c); indices.append(d)

func add_cone(base_center: Vector3, radius: float, height: float, segs: int, col: Color, xf: Transform3D = Transform3D.IDENTITY, top_col: Color = Color(0, 0, 0, 0)) -> void:
	add_cylinder(base_center, base_center + Vector3(0, height, 0), radius, 0.0005, segs, col, xf, true, top_col)

func add_pyramid(base_center: Vector3, half_w: float, half_d: float, height: float, col: Color, xf: Transform3D = Transform3D.IDENTITY, alt_col: Color = Color(0, 0, 0, 0), top_col: Color = Color(0, 0, 0, 0)) -> void:
	# 四棱锥（茅草屋顶）：四片三角面（底边→中段→顶点，两层色阶）+ 底。
	var p := [
		base_center + Vector3(-half_w, 0, -half_d),
		base_center + Vector3(half_w, 0, -half_d),
		base_center + Vector3(half_w, 0, half_d),
		base_center + Vector3(-half_w, 0, half_d),
	]
	var apex := base_center + Vector3(0, height, 0)
	var c2 := col if alt_col.a <= 0.0 else alt_col
	var mid_col := col if top_col.a <= 0.0 else top_col
	var ctr := base_center + Vector3(0, height * 0.25, 0)
	for i in 4:
		var a: Vector3 = p[i]
		var b: Vector3 = p[(i + 1) % 4]
		var cc := col if i % 2 == 0 else c2
		var fc := (a + b + apex) / 3.0
		var n := (b - a).cross(apex - a)
		if n.length_squared() < 1e-14:
			continue
		n = n.normalized()
		if n.dot(fc - ctr) < 0.0:
			n = -n
		var ma := a.lerp(apex, 0.55)
		var mb := b.lerp(apex, 0.55)
		add_quad_n(a, b, mb, ma, n, cc, xf)
		add_tri_n(ma, mb, apex, n, cc.lerp(mid_col, 0.6), xf)
	add_quad_n(p[3], p[2], p[1], p[0], Vector3(0, -1, 0), col.darkened(0.25), xf)

func add_disc(center: Vector3, radius: float, segs: int, col: Color, xf: Transform3D = Transform3D.IDENTITY) -> void:
	var wn := (xf.basis * Vector3.UP).normalized()
	var ci := _push(xf * center, wn, col, Vector2(0.5, 0.5))
	var ring: Array[int] = []
	for i in segs + 1:
		var ang := TAU * float(i) / float(segs)
		var pos := center + Vector3(cos(ang) * radius, 0.0, sin(ang) * radius)
		ring.append(_push(xf * pos, wn, col, Vector2(0.5 + cos(ang) * 0.5, 0.5 + sin(ang) * 0.5)))
	for i in segs:
		indices.append(ci); indices.append(ring[i]); indices.append(ring[i + 1])

func add_starfish(center: Vector3, radius: float, col: Color, rot: float) -> void:
	var wn := Vector3.UP
	var ci := _push(center + Vector3(0, 0.006, 0), wn, col, Vector2(0.5, 0.5))
	var ring: Array[int] = []
	for i in 10:
		var ang := rot + TAU * float(i) / 10.0
		var r := radius if i % 2 == 0 else radius * 0.42
		var pos := center + Vector3(cos(ang) * r, 0.004, sin(ang) * r)
		var cc := col.lerp(col.lightened(0.25), 0.45 if i % 2 == 0 else 0.0)
		ring.append(_push(pos, wn, cc, Vector2(0.5 + cos(ang) * 0.5, 0.5 + sin(ang) * 0.5)))
	for i in 10:
		indices.append(ci); indices.append(ring[i]); indices.append(ring[(i + 1) % 10])

func add_fan(center: Vector3, width: float, height: float, col: Color, col2: Color, rot_y: float, segs: int = 6) -> void:
	# 海扇：竖直扇形薄片（底端在 center，向上张开）
	var base_xf := Transform3D(Basis(Vector3.UP, rot_y), center)
	var n := (base_xf.basis * Vector3(0, 0, 1)).normalized()
	var base := Vector3.ZERO
	for i in segs:
		var a0 := PI * float(i) / float(segs)
		var a1 := PI * float(i + 1) / float(segs)
		var p0 := Vector3(-cos(a0) * width * 0.5, sin(a0) * height, 0.0)
		var p1 := Vector3(-cos(a1) * width * 0.5, sin(a1) * height, 0.0)
		var rim0 := p0 + Vector3(-cos(a0), sin(a0), 0.0) * 0.012
		var rim1 := p1 + Vector3(-cos(a1), sin(a1), 0.0) * 0.012
		var cc := col if i % 2 == 0 else col2
		add_tri_n(base, p0, p1, n, cc, base_xf)
		add_quad_n(p0, rim0, rim1, p1, n, col2.lightened(0.08), base_xf)

func commit(mesh_name: String = "procedural") -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_COLOR] = colors
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.resource_name = mesh_name
	if verts.size() > 0:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh
