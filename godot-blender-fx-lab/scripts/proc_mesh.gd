class_name FxProcMeshes
extends RefCounted

# Pure-procedural counterparts of the Blender GLBs, used by the A/B toggle.
# The shapes follow the same dimensions and UV conventions as the exported
# meshes so the comparison is about authoring quality, not scale.

const TAU := 6.283185307179586


static func lin(hex: String) -> Color:
	return Color(hex).srgb_to_linear()


static func mixc(a: Color, b: Color, t: float) -> Color:
	return a.lerp(b, clampf(t, 0.0, 1.0))


static func _build(verts: Array, cols: Array, uvs: Array, idx: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in verts.size():
		st.set_color(cols[i])
		st.set_uv(uvs[i])
		st.add_vertex(verts[i])
	for i in idx:
		st.add_index(int(i))
	st.generate_normals()
	return st.commit()


# ------------------------------------------------------------------ koi

static func koi_color(variant: String, t: float, theta: float, y: float) -> Color:
	var base := lin("#f4efe3")
	var accent := lin("#d8503c")
	var dark := lin("#2a2220")
	var c := base
	if variant == "ogon":
		c = mixc(lin("#c98a2e"), lin("#f8e4a0"), 0.55 + 0.45 * cos(theta * 2.0 + t * 9.0))
	else:
		var blobs := [
			[0.20, 0.9, 0.17, 1.10],
			[0.46, -0.7, 0.20, 1.25],
			[0.72, 2.3, 0.15, 1.00],
			[0.58, 3.0, 0.12, 0.90],
		]
		if variant == "showa":
			var sumi := 0.5 + 0.5 * sin(t * 17.0 + theta * 2.1 + 1.2)
			if sumi > 0.78:
				c = mixc(c, dark, 0.94)
			blobs = blobs.slice(0, 3)
		for b in blobs:
			var bt: float = b[0]
			var ba: float = b[1]
			var st: float = b[2]
			var sa: float = b[3]
			var d := absf(atan2(sin(theta - ba), cos(theta - ba)))
			var g := exp(-pow((t - bt) / st, 2.0) - pow(d / sa, 2.0))
			if g > 0.22:
				c = mixc(c, accent, smoothstep(0.22, 0.64, g))
	if y < -0.015:
		c = mixc(c, lin("#fff8ea"), 0.22 * smoothstep(0.0, 0.06, -y))
	var eye_d := minf(absf(atan2(sin(theta), cos(theta))),
			absf(atan2(sin(theta - PI), cos(theta - PI))))
	if t > 0.075 and t < 0.135 and eye_d < 0.34:
		c = mixc(c, dark, 0.95)
	if y > 0.045:
		c = Color(c.r * 0.90, c.g * 0.90, c.b * 0.90, c.a)
	return c


static func make_koi(variant: String) -> ArrayMesh:
	var verts: Array = []
	var cols: Array = []
	var uvs: Array = []
	var idx: Array = []
	var rings := 22
	var seg := 12
	var z_head := -0.32
	var z_tail := 0.34

	var ring_index: Array = []
	for i in range(rings):
		var t := float(i) / float(rings - 1)
		var z := lerpf(z_head, z_tail, t)
		var w := 0.006 + 0.062 * pow(sin(PI * minf(1.0, t * 1.04)), 0.92)
		var h := 0.008 + 0.084 * pow(sin(PI * minf(1.0, t * 1.02)), 0.88)
		w *= 1.0 - 0.42 * t
		h *= 1.0 - 0.30 * t
		var row: Array = []
		for j in range(seg):
			var th := TAU * float(j) / float(seg)
			var x := w * cos(th)
			var y := h * sin(th)
			if y < 0.0:
				y *= 0.82
			row.append(verts.size())
			verts.append(Vector3(x, y, z))
			cols.append(koi_color(variant, t, th, y))
			uvs.append(Vector2(float(j) / float(seg), t))
		ring_index.append(row)
	for i in range(rings - 1):
		for j in range(seg):
			var j2 := (j + 1) % seg
			var a: int = ring_index[i][j]
			var b: int = ring_index[i][j2]
			var c: int = ring_index[i + 1][j2]
			var d: int = ring_index[i + 1][j]
			idx.append_array([a, b, c, a, c, d])
	var head_tip := verts.size()
	verts.append(Vector3(0, 0, z_head - 0.012))
	cols.append(koi_color(variant, 0.0, 0.0, 0.0))
	uvs.append(Vector2(0.5, 0.0))
	var tail_tip := verts.size()
	verts.append(Vector3(0, 0, z_tail + 0.012))
	cols.append(koi_color(variant, 1.0, 0.0, 0.0))
	uvs.append(Vector2(0.5, 1.0))
	for j in range(seg):
		var j2 := (j + 1) % seg
		idx.append_array([head_tip, ring_index[0][j], ring_index[0][j2]])
		idx.append_array([tail_tip, ring_index[rings - 1][j2], ring_index[rings - 1][j]])

	# caudal fin (forked fan)
	var root_i := verts.size()
	verts.append(Vector3(0, 0, 0.335))
	cols.append(koi_color(variant, 0.95, 0.0, 0.0))
	uvs.append(Vector2(0.0, 0.0))
	var perimeter: Array = []
	for k in range(9):
		var s := float(k) / 8.0
		var y := -0.145 + 0.29 * s
		var z := 0.615 - 0.085 * (1.0 - absf(2.0 * s - 1.0))
		var x := 0.008 * sin(s * TAU * 1.5)
		perimeter.append(verts.size())
		verts.append(Vector3(x, y, z))
		cols.append(mixc(lin("#f3d7c2"), lin("#e59a7f"), 0.35 + 0.4 * absf(2.0 * s - 1.0)))
		uvs.append(Vector2(float(k) / 8.0, 1.0))
	for k in range(8):
		idx.append_array([root_i, perimeter[k], perimeter[k + 1]])

	# pectoral fins
	for side in [-1.0, 1.0]:
		var pts := [
			Vector3(0.038 * side, 0.0, -0.130),
			Vector3(0.050 * side, -0.012, -0.095),
			Vector3(0.205 * side, -0.040, -0.030),
			Vector3(0.150 * side, 0.010, -0.115),
		]
		var ids: Array = []
		for p in pts:
			ids.append(verts.size())
			verts.append(p)
			cols.append(mixc(lin("#eecbb6"), lin("#d98e74"), 0.38))
			uvs.append(Vector2(0.0, 0.0))
		idx.append_array([ids[0], ids[1], ids[2]])
		idx.append_array([ids[0], ids[2], ids[3]])

	# dorsal fin
	var ridge := [
		Vector3(0, 0.075, -0.120),
		Vector3(0, 0.088, -0.020),
		Vector3(0, 0.070, 0.100),
		Vector3(0, 0.040, 0.220),
	]
	var tops := [
		Vector3(0, 0.150, -0.100),
		Vector3(0, 0.170, 0.010),
		Vector3(0, 0.145, 0.130),
		Vector3(0, 0.095, 0.240),
	]
	var ridge_ids: Array = []
	var top_ids: Array = []
	for p in ridge:
		ridge_ids.append(verts.size())
		verts.append(p)
		cols.append(mixc(lin("#eecbb6"), lin("#d98e74"), 0.35))
		uvs.append(Vector2(0.0, 0.0))
	for p in tops:
		top_ids.append(verts.size())
		verts.append(p)
		cols.append(mixc(lin("#f2d9c8"), lin("#dfa48c"), 0.38))
		uvs.append(Vector2(0.0, 1.0))
	for k in range(3):
		idx.append_array([ridge_ids[k], top_ids[k], top_ids[k + 1]])
		idx.append_array([ridge_ids[k], top_ids[k + 1], ridge_ids[k + 1]])
	return _build(verts, cols, uvs, idx)


# ------------------------------------------------------------------ ribbon

static func make_ribbon() -> ArrayMesh:
	var verts: Array = []
	var cols: Array = []
	var uvs: Array = []
	var idx: Array = []
	var rows := 19
	var top := lin("#63f2d4")
	var mid := lin("#77c9ff")
	var tip := lin("#b478ff")
	var prev: Array = []
	for i in range(rows):
		var t := float(i) / float(rows - 1)
		var y := -1.58 * t
		var cx := 0.09 * sin(t * PI * 1.25) + 0.02 * sin(t * PI * 4.0)
		var w := 0.24 * (1.0 - 0.58 * t) * (0.86 + 0.14 * sin(t * 7.0))
		var c := mixc(top, mid, smoothstep(0.0, 0.55, t))
		c = mixc(c, tip, smoothstep(0.45, 1.0, t))
		var left := verts.size()
		verts.append(Vector3(cx - w, y, 0.0))
		cols.append(c)
		uvs.append(Vector2(t, 0.0))
		var right := verts.size()
		verts.append(Vector3(cx + w, y, 0.0))
		cols.append(c)
		uvs.append(Vector2(t, 1.0))
		if prev.size() == 2:
			idx.append_array([prev[0], prev[1], right, prev[0], right, left])
		prev = [left, right]
	return _build(verts, cols, uvs, idx)


# ------------------------------------------------------------------ slash arc

static func make_slash_arc() -> ArrayMesh:
	var verts: Array = []
	var cols: Array = []
	var uvs: Array = []
	var idx: Array = []
	var cols_n := 49
	var rows := 3
	var radius := 1.15
	var z_center := 0.78
	var white := lin("#fff6d8")
	var gold := lin("#ffc46b")
	var cyan := lin("#7ce9ff")
	var rows_idx: Array = []
	for r in range(rows):
		var v := float(r) / float(rows - 1)
		var row: Array = []
		for i in range(cols_n):
			var t := float(i) / float(cols_n - 1)
			var a := deg_to_rad(-66.0 + 132.0 * t)
			var width := 0.20 * pow(sin(PI * t), 0.72)
			var off := (v - 0.5) * 2.0 * width
			var x := (radius + off) * sin(a)
			var y := (radius + off) * cos(a) - z_center
			var z := -(0.085 * sin(PI * t) + 0.015 * cos(a * 3.0))
			var edge := absf(v - 0.5) * 2.0
			var c := mixc(white, gold, 0.35 + 0.35 * edge)
			c = mixc(c, cyan, 0.42 * edge * edge)
			row.append(verts.size())
			verts.append(Vector3(x, y, z))
			cols.append(c)
			uvs.append(Vector2(t, v))
		rows_idx.append(row)
	for r in range(rows - 1):
		for i in range(cols_n - 1):
			var a: int = rows_idx[r][i]
			var b: int = rows_idx[r + 1][i]
			var c: int = rows_idx[r + 1][i + 1]
			var d: int = rows_idx[r][i + 1]
			idx.append_array([a, b, c, a, c, d])
	return _build(verts, cols, uvs, idx)


# ------------------------------------------------------------------ magic ring

static func make_magic_ring() -> ArrayMesh:
	var verts: Array = []
	var cols: Array = []
	var uvs: Array = []
	var idx: Array = []
	var cyan := lin("#63efd8")
	var blue := lin("#7fb6ff")
	var gold := lin("#ffd28a")
	var seg := 48

	var planar := func(x: float, z: float) -> Vector2:
		return Vector2(x / 3.2 + 0.5, z / 3.2 + 0.5)

	var add_annulus := func(r0: float, r1: float, segments: int, c0: Color, c1: Color) -> void:
		var inner: Array = []
		var outer: Array = []
		for i in range(segments):
			var a := TAU * float(i) / float(segments)
			var x0 := r0 * cos(a)
			var z0 := r0 * sin(a)
			var x1 := r1 * cos(a)
			var z1 := r1 * sin(a)
			inner.append(verts.size())
			verts.append(Vector3(x0, 0, z0))
			cols.append(c0)
			uvs.append(planar.call(x0, z0))
			outer.append(verts.size())
			verts.append(Vector3(x1, 0, z1))
			cols.append(c1)
			uvs.append(planar.call(x1, z1))
		for i in range(segments):
			var j := (i + 1) % segments
			idx.append_array([inner[i], outer[i], outer[j], inner[i], outer[j], inner[j]])

	var add_spoke := func(angle: float, r0: float, r1: float, half_w: float, c: Color) -> void:
		var ca := cos(angle)
		var sa := sin(angle)
		var nx := -sa * half_w
		var nz := ca * half_w
		var pts: Array[Vector3] = [
			Vector3(r0 * ca + nx, 0, r0 * sa + nz),
			Vector3(r0 * ca - nx, 0, r0 * sa - nz),
			Vector3(r1 * ca - nx, 0, r1 * sa - nz),
			Vector3(r1 * ca + nx, 0, r1 * sa + nz),
		]
		var ids: Array = []
		for p in pts:
			ids.append(verts.size())
			verts.append(p)
			cols.append(c)
			uvs.append(planar.call(p.x, p.z))
		idx.append_array([ids[0], ids[1], ids[2], ids[0], ids[2], ids[3]])

	var add_diamond := func(angle: float, radius: float, size: float, c: Color) -> void:
		var ca := cos(angle)
		var sa := sin(angle)
		var pts: Array[Vector2] = [Vector2(size, 0), Vector2(0, size * 0.55),
			Vector2(-size, 0), Vector2(0, -size * 0.55)]
		var ids: Array = []
		for p in pts:
			var x := radius * ca + p.x * ca - p.y * sa
			var z := radius * sa + p.x * sa + p.y * ca
			ids.append(verts.size())
			verts.append(Vector3(x, 0, z))
			cols.append(c)
			uvs.append(planar.call(x, z))
		idx.append_array([ids[0], ids[1], ids[2], ids[0], ids[2], ids[3]])

	add_annulus.call(1.44, 1.50, seg, cyan, gold)
	add_annulus.call(1.18, 1.205, seg, blue, cyan)
	add_annulus.call(0.905, 0.925, seg, blue, cyan)
	add_annulus.call(0.355, 0.375, seg, cyan, blue)
	for i in range(8):
		add_spoke.call(TAU * float(i) / 8.0 + PI / 8.0, 0.40, 1.17, 0.0075,
			mixc(blue, cyan, 0.4))
	for i in range(24):
		var a := TAU * float(i) / 24.0
		var r1 := 1.40 if i % 2 == 0 else 1.34
		add_spoke.call(a, 1.225, r1, 0.0065, mixc(cyan, gold, 0.35 if i % 2 == 0 else 0.8))
	for i in range(8):
		add_diamond.call(TAU * float(i) / 8.0, 1.30, 0.033, mixc(gold, cyan, 0.25))
	for q in range(4):
		var base := TAU * float(q) / 4.0 + 0.22
		var inner: Array = []
		var outer: Array = []
		var steps := 12
		for i in range(steps + 1):
			var a := base + deg_to_rad(52.0) * float(i) / float(steps)
			inner.append(verts.size())
			verts.append(Vector3(0.60 * cos(a), 0, 0.60 * sin(a)))
			cols.append(mixc(cyan, blue, 0.35))
			uvs.append(planar.call(0.60 * cos(a), 0.60 * sin(a)))
			outer.append(verts.size())
			verts.append(Vector3(0.665 * cos(a), 0, 0.665 * sin(a)))
			cols.append(mixc(cyan, gold, 0.35))
			uvs.append(planar.call(0.665 * cos(a), 0.665 * sin(a)))
		for i in range(steps):
			idx.append_array([inner[i], outer[i], outer[i + 1], inner[i], outer[i + 1], inner[i + 1]])
	return _build(verts, cols, uvs, idx)


# ------------------------------------------------------------------ world helpers

static func make_water_disc(radius: float, rings: int, segments: int) -> ArrayMesh:
	var verts: Array = []
	var cols: Array = []
	var uvs: Array = []
	var idx: Array = []
	var center := verts.size()
	verts.append(Vector3.ZERO)
	cols.append(Color.WHITE)
	uvs.append(Vector2(0.5, 0.5))
	var ring_index: Array = []
	for r in range(1, rings + 1):
		var rr := radius * float(r) / float(rings)
		var row: Array = []
		for s in range(segments):
			var a := TAU * float(s) / float(segments)
			var x := rr * cos(a)
			var z := rr * sin(a)
			row.append(verts.size())
			verts.append(Vector3(x, 0, z))
			cols.append(Color.WHITE)
			uvs.append(Vector2(x / (radius * 2.0) + 0.5, z / (radius * 2.0) + 0.5))
		ring_index.append(row)
	for s in range(segments):
		var s2 := (s + 1) % segments
		idx.append_array([center, ring_index[0][s], ring_index[0][s2]])
	for r in range(rings - 1):
		for s in range(segments):
			var s2 := (s + 1) % segments
			var a: int = ring_index[r][s]
			var b: int = ring_index[r][s2]
			var c: int = ring_index[r + 1][s2]
			var d: int = ring_index[r + 1][s]
			idx.append_array([a, b, c, a, c, d])
	return _build(verts, cols, uvs, idx)


static func make_lily_pad(radius: float, segments: int) -> ArrayMesh:
	var verts: Array = []
	var cols: Array = []
	var uvs: Array = []
	var idx: Array = []
	var col := lin("#2f6a4f")
	var dark := lin("#1f4a38")
	verts.append(Vector3.ZERO)
	cols.append(col)
	uvs.append(Vector2(0.5, 0.5))
	var ring: Array = []
	for i in range(segments):
		var a := TAU * float(i) / float(segments)
		# leave a wedge notch
		if i == 0:
			a += 0.10
		if i == segments - 1:
			a -= 0.10
		ring.append(verts.size())
		verts.append(Vector3(radius * cos(a), 0, radius * sin(a)))
		cols.append(dark)
		uvs.append(Vector2(cos(a) * 0.5 + 0.5, sin(a) * 0.5 + 0.5))
	for i in range(segments - 1):
		idx.append_array([0, ring[i], ring[i + 1]])
	return _build(verts, cols, uvs, idx)


static func make_soft_texture(size: int, tint: Color) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := size * 0.5
	for y in range(size):
		for x in range(size):
			var d := Vector2(float(x) - c, float(y) - c).length() / c
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			img.set_pixel(x, y, Color(tint.r, tint.g, tint.b, a * tint.a))
	return ImageTexture.create_from_image(img)


static func make_petal_texture(size: int, tint: Color) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := size * 0.5
	for y in range(size):
		for x in range(size):
			var p := Vector2((float(x) - c) / c, (float(y) - c) / c)
			var d := pow(p.x * p.x * 3.4 + p.y * p.y, 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = pow(a, 1.4)
			var shade := 0.8 + 0.2 * (1.0 - absf(p.x))
			img.set_pixel(x, y, Color(tint.r * shade, tint.g * shade, tint.b * shade, a * tint.a))
	return ImageTexture.create_from_image(img)
