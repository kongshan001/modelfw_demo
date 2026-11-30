extends RefCounted
## 程序化低模几何工具：平面着色三角、盒体、圆柱、石块/树冠球簇、草叶、蘑菇。
## 所有几何原创、运行时生成；颜色写入顶点色（调用方传入线性色）。

static func add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color,
		uv_a := Vector2.ZERO, uv_b := Vector2.ZERO, uv_c := Vector2.ZERO) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 0.0000001:
		n = Vector3.UP
	else:
		n = n.normalized()
	st.set_color(col)
	st.set_normal(n)
	st.set_uv(uv_a)
	st.add_vertex(a)
	st.set_uv(uv_b)
	st.add_vertex(b)
	st.set_uv(uv_c)
	st.add_vertex(c)


static func add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color,
		uv_a := Vector2.ZERO, uv_b := Vector2.ZERO, uv_c := Vector2.ZERO, uv_d := Vector2.ZERO) -> void:
	add_tri(st, a, b, c, col, uv_a, uv_b, uv_c)
	add_tri(st, a, c, d, col, uv_a, uv_c, uv_d)


static func _jitter(col: Color, rng: RandomNumberGenerator, amount: float) -> Color:
	var k := 1.0 + rng.randf_range(-amount, amount)
	return Color(col.r * k, col.g * k, col.b * k, col.a)


static func add_box(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color,
		rng: RandomNumberGenerator, jitter := 0.05) -> void:
	var h := size * 0.5
	var p := [
		xf * Vector3(-h.x, -h.y, -h.z), xf * Vector3(h.x, -h.y, -h.z),
		xf * Vector3(h.x, h.y, -h.z), xf * Vector3(-h.x, h.y, -h.z),
		xf * Vector3(-h.x, -h.y, h.z), xf * Vector3(h.x, -h.y, h.z),
		xf * Vector3(h.x, h.y, h.z), xf * Vector3(-h.x, h.y, h.z),
	]
	var faces := [
		[4, 5, 6, 7], [1, 0, 3, 2], [5, 1, 2, 6],
		[0, 4, 7, 3], [3, 7, 6, 2], [0, 1, 5, 4],
	]
	for face in faces:
		var c := _jitter(col, rng, jitter)
		add_quad(st, p[face[0]], p[face[1]], p[face[2]], p[face[3]], c)


static func add_cylinder(st: SurfaceTool, p0: Vector3, p1: Vector3, r0: float, r1: float,
		sides: int, col: Color, rng: RandomNumberGenerator, cap := true, jitter := 0.05) -> void:
	var axis := p1 - p0
	if axis.length_squared() < 0.000001:
		return
	axis = axis.normalized()
	var helper := Vector3.RIGHT if absf(axis.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var right := axis.cross(helper).normalized()
	var fwd := right.cross(axis).normalized()
	var ring0: Array[Vector3] = []
	var ring1: Array[Vector3] = []
	for i in sides:
		var a := TAU * float(i) / float(sides)
		var d := right * cos(a) + fwd * sin(a)
		ring0.append(p0 + d * r0)
		ring1.append(p1 + d * r1)
	for i in sides:
		var j := (i + 1) % sides
		var c := _jitter(col, rng, jitter)
		add_quad(st, ring0[i], ring0[j], ring1[j], ring1[i], c)
	if cap:
		for i in sides:
			var j := (i + 1) % sides
			# 顶盖朝 +axis，底盖朝 -axis
			add_tri(st, p1, ring1[j], ring1[i], _jitter(col, rng, jitter))
			add_tri(st, p0, ring0[i], ring0[j], _jitter(col, rng, jitter))


static func _icosphere_base() -> Dictionary:
	var t := (1.0 + sqrt(5.0)) * 0.5
	var verts: Array[Vector3] = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	]
	for i in verts.size():
		verts[i] = verts[i].normalized()
	var faces: Array = [
		[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
		[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1],
	]
	return {"verts": verts, "faces": faces}


static func _midpoint(cache: Dictionary, verts: Array, i: int, j: int) -> int:
	var key := "%d_%d" % [mini(i, j), maxi(i, j)]
	if cache.has(key):
		return int(cache[key])
	var vi: Vector3 = verts[i]
	var vj: Vector3 = verts[j]
	var v := (vi + vj).normalized()
	verts.append(v)
	var idx := verts.size() - 1
	cache[key] = idx
	return idx


static func add_icosphere(st: SurfaceTool, center: Vector3, radius: float, squash: float,
		seed: float, col_a: Color, col_b: Color, rng: RandomNumberGenerator,
		subdivisions := 1, deform := 0.16) -> void:
	var data := _icosphere_base()
	var verts: Array = data["verts"]
	var faces: Array = data["faces"]
	for _s in subdivisions:
		var cache := {}
		var new_faces: Array = []
		for f in faces:
			var a: int = f[0]
			var b: int = f[1]
			var c: int = f[2]
			var ab := _midpoint(cache, verts, a, b)
			var bc := _midpoint(cache, verts, b, c)
			var ca := _midpoint(cache, verts, c, a)
			new_faces.append([a, ab, ca])
			new_faces.append([b, bc, ab])
			new_faces.append([c, ca, bc])
			new_faces.append([ab, bc, ca])
		faces = new_faces
	var points: Array[Vector3] = []
	for v in verts:
		var dir: Vector3 = v
		var wobble := 1.0 + deform * sin(dir.x * 5.7 + seed) * sin(dir.y * 4.3 + seed * 1.7) \
			+ deform * 0.6 * sin(dir.z * 6.1 + seed * 2.3)
		var p := center + Vector3(dir.x, dir.y * squash, dir.z) * radius * wobble
		points.append(p)
	for fi in faces.size():
		var f: Array = faces[fi]
		var a := points[f[0]]
		var b := points[f[1]]
		var c := points[f[2]]
		var n := (b - a).cross(c - a)
		if n.length_squared() < 0.0000001:
			continue
		n = n.normalized()
		var up_mix := clampf(n.y * 0.5 + 0.5, 0.0, 1.0)
		var k := clampf(0.28 + 0.5 * up_mix + rng.randf_range(-0.16, 0.16), 0.0, 1.0)
		var col := col_a.lerp(col_b, k)
		add_tri(st, a, b, c, col)


static func add_disc(st: SurfaceTool, center: Vector3, normal: Vector3, radius: float,
		sides: int, col: Color, rng: RandomNumberGenerator, jitter := 0.03) -> void:
	var n := normal.normalized()
	var helper := Vector3.RIGHT if absf(n.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var right := n.cross(helper).normalized()
	var fwd := right.cross(n).normalized()
	for i in sides:
		var a0 := TAU * float(i) / float(sides)
		var a1 := TAU * float(i + 1) / float(sides)
		var p0 := center + (right * cos(a0) + fwd * sin(a0)) * radius
		var p1 := center + (right * cos(a1) + fwd * sin(a1)) * radius
		add_tri(st, center, p1, p0, _jitter(col, rng, jitter))


static func commit(st: SurfaceTool, material: Material = null) -> ArrayMesh:
	var mesh := st.commit()
	if material != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, material)
	return mesh


static func make_grass_tuft(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white := Color(1, 1, 1, 1)
	for b in 3:
		var ang := rng.randf() * TAU
		var dir := Vector2(cos(ang), sin(ang))
		var side := Vector2(-dir.y, dir.x)
		var h := rng.randf_range(0.34, 0.72)
		var w := rng.randf_range(0.038, 0.062)
		var lean := dir * rng.randf_range(0.04, 0.16)
		var base := Vector3(dir.x * rng.randf_range(0.0, 0.06), 0.0, dir.y * rng.randf_range(0.0, 0.06))
		var top := Vector3(base.x + lean.x, h, base.z + lean.y)
		var mid := Vector3(base.x + lean.x * 0.35, h * 0.55, base.z + lean.y * 0.35)
		var p0 := base + Vector3(side.x * w, 0, side.y * w)
		var p1 := base - Vector3(side.x * w, 0, side.y * w)
		var p2 := mid - Vector3(side.x * w * 0.55, 0, side.y * w * 0.55)
		var p3 := mid + Vector3(side.x * w * 0.55, 0, side.y * w * 0.55)
		var p4 := top + Vector3(side.x * w * 0.10, 0, side.y * w * 0.10)
		var p5 := top - Vector3(side.x * w * 0.10, 0, side.y * w * 0.10)
		add_quad(st, p0, p1, p2, p3, white, Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.55), Vector2(0, 0.55))
		add_quad(st, p3, p2, p5, p4, white, Vector2(0, 0.55), Vector2(1, 0.55), Vector2(1, 1), Vector2(0, 1))
	return commit(st)


static func add_mushroom(st: SurfaceTool, base: Vector3, s: float, rng: RandomNumberGenerator,
		cap_col: Color) -> void:
	var stem_col := Color(0.82, 0.74, 0.58, 1.0)
	var cream := Color(0.94, 0.88, 0.70, 1.0)
	var p0 := base
	var p1 := base + Vector3(rng.randf_range(-0.02, 0.02) * s, 0.20 * s, rng.randf_range(-0.02, 0.02) * s)
	add_cylinder(st, p0, p1, 0.035 * s, 0.028 * s, 5, stem_col, rng, false, 0.03)
	add_icosphere(st, p1 + Vector3(0, 0.035 * s, 0), 0.16 * s, 0.52, rng.randf() * 10.0,
		cap_col.darkened(0.18), cap_col, rng, 1, 0.10)
	for i in 3:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.03, 0.09) * s
		var pos := p1 + Vector3(cos(a) * r, 0.075 * s, sin(a) * r)
		add_icosphere(st, pos, 0.026 * s, 0.35, rng.randf() * 7.0, cream, cream, rng, 0, 0.0)
