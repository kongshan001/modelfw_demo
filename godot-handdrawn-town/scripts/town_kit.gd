class_name TownKit
extends RefCounted

## 几何/材质工具箱：低模零件生成、平面着色、水面/溪流带、材质工厂。
## 全部零件原创、程序化，无外部模型/贴图。

const DEG := PI / 180.0
const SUN_DIR := Vector3(-0.48, 0.80, 0.36)

var batch: TownBatch
var mats: Dictionary = {}
var toon_shader: Shader
var outline_mat: ShaderMaterial
var rng := RandomNumberGenerator.new()


func _init(p_toon: Shader, p_outline: ShaderMaterial) -> void:
	toon_shader = p_toon
	outline_mat = p_outline
	batch = TownBatch.new()
	rng.seed = 20261130


# ---------------------------------------------------------------- materials
func make_mat(key: String, color: Color, opts: Dictionary = {}) -> void:
	if mats.has(key):
		return
	var m := ShaderMaterial.new()
	m.shader = toon_shader
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("paper_grain", float(opts.get("grain", 0.085)))
	m.set_shader_parameter("mottle", float(opts.get("mottle", 0.0)))
	m.set_shader_parameter("hatch_amount", float(opts.get("hatch", 0.0)))
	m.set_shader_parameter("hatch_scale", float(opts.get("hatch_scale", 2.2)))
	m.set_shader_parameter("sway_amount", float(opts.get("sway", 0.0)))
	m.set_shader_parameter("sway_speed", float(opts.get("sway_speed", 1.0)))
	m.set_shader_parameter("band_min", float(opts.get("band_min", 0.50)))
	m.set_shader_parameter("sun_dir", SUN_DIR)
	var ec: Color = opts.get("emission_color", Color(1.0, 0.86, 0.55))
	m.set_shader_parameter("emission_color", ec)
	m.set_shader_parameter("emission_amount", float(opts.get("emission", 0.0)))
	mats[key] = m


# ---------------------------------------------------------------- primitives
func box(xf: Transform3D, center: Vector3, size: Vector3, mat_key: String,
		group: String = "static", rot_deg: Vector3 = Vector3.ZERO) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	var local := Transform3D(Basis.from_euler(rot_deg * DEG), center)
	batch.add(bm, xf * local, mat_key, group)


func cyl(xf: Transform3D, center: Vector3, r_bottom: float, r_top: float, height: float,
		mat_key: String, group: String = "static", rot_deg: Vector3 = Vector3.ZERO,
		segments: int = 8) -> void:
	var cm := CylinderMesh.new()
	cm.bottom_radius = r_bottom
	cm.top_radius = r_top
	cm.height = height
	cm.radial_segments = maxi(segments, 3)
	cm.rings = 1
	cm.cap_top = true
	cm.cap_bottom = true
	batch.add(_flat(cm), xf * Transform3D(Basis.from_euler(rot_deg * DEG), center), mat_key, group)


func cone(xf: Transform3D, center: Vector3, radius: float, height: float, mat_key: String,
		group: String = "static", rot_deg: Vector3 = Vector3.ZERO, segments: int = 6) -> void:
	var cm := CylinderMesh.new()
	cm.bottom_radius = radius
	cm.top_radius = 0.001
	cm.height = height
	cm.radial_segments = maxi(segments, 3)
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = true
	batch.add(_flat(cm), xf * Transform3D(Basis.from_euler(rot_deg * DEG), center), mat_key, group)


func torus(xf: Transform3D, center: Vector3, inner: float, outer: float, mat_key: String,
		group: String = "static", rot_deg: Vector3 = Vector3.ZERO, rings: int = 16, seg: int = 6) -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = inner
	tm.outer_radius = outer
	tm.rings = rings
	tm.ring_segments = seg
	batch.add(_flat(tm), xf * Transform3D(Basis.from_euler(rot_deg * DEG), center), mat_key, group)


## 带抖动的二十面体：树冠、岩石、云团。抖动/压扁在生成时烘进顶点，法线正确。
func ico(xf: Transform3D, center: Vector3, radius: float, mat_key: String,
		group: String = "static", jitter: float = 0.15,
		squash: Vector3 = Vector3.ONE, yaw: float = 0.0) -> void:
	var verts := _ico_verts(radius, jitter, squash)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in _ICO_FACES:
		var a: Vector3 = verts[f[0]]
		var b: Vector3 = verts[f[1]]
		var c: Vector3 = verts[f[2]]
		# 保证外法线：面法线与面中心同向。
		var n := (b - a).cross(c - a)
		if n.dot(a + b + c) < 0.0:
			var tmp := b
			b = c
			c = tmp
		st.add_vertex(a)
		st.add_vertex(c)
		st.add_vertex(b)
	st.generate_normals()
	batch.add(st.commit(), xf * Transform3D(Basis(Vector3.UP, yaw), center), mat_key, group)


func mountain(xf: Transform3D, center: Vector3, radius: float, height: float, mat_key: String,
		group: String = "static", segments: int = 7, jitter: float = 0.18) -> void:
	# 低模小山：锥体顶点抖动，给它手捏过的轮廓。
	var cm := CylinderMesh.new()
	cm.bottom_radius = radius
	cm.top_radius = 0.02
	cm.height = height
	cm.radial_segments = segments
	cm.rings = 1
	cm.cap_bottom = true
	cm.cap_top = false
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(cm, 0, Transform3D.IDENTITY)
	st.deindex()
	st.generate_normals()
	batch.add(st.commit(), xf * Transform3D(Basis.IDENTITY, center), mat_key, group)


# ---------------------------------------------------------------- meshes

## 圆润的低模树冠/灌木：球面网格 + 世界方向抖动，平面着色。
func blob(xf: Transform3D, center: Vector3, radius: float, mat_key: String,
		group: String = "foliage", jitter: float = 0.09,
		squash: Vector3 = Vector3.ONE, yaw: float = 0.0) -> void:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 10
	sm.rings = 6
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(sm, 0, Transform3D.IDENTITY)
	st.deindex()
	var tmp := st.commit()
	var arrays := tmp.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		var d := verts[i].normalized()
		var off := 1.0 + jitter * (sin(d.x * 6.7 + d.y * 4.3) * 0.55 + sin(d.z * 8.1 + d.x * 3.1) * 0.45)
		verts[i] = d * radius * off * squash
	arrays[Mesh.ARRAY_VERTEX] = verts
	var shaped := ArrayMesh.new()
	shaped.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	st2.append_from(shaped, 0, Transform3D.IDENTITY)
	st2.deindex()
	st2.generate_normals()
	batch.add(st2.commit(), xf * Transform3D(Basis(Vector3.UP, yaw), center), mat_key, group)


## 自定义圆盘/矮圆柱：手工绕序，顶面数学叉积朝下（Godot 正面朝上）。
func disc_mesh(radius: float, thickness: float, segments: int = 40) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := thickness * 0.5
	var bot := -top
	var ct := Vector3(0, top, 0)
	var cb := Vector3(0, bot, 0)
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var t0 := Vector3(cos(a0) * radius, top, sin(a0) * radius)
		var t1 := Vector3(cos(a1) * radius, top, sin(a1) * radius)
		var b0 := Vector3(t0.x, bot, t0.z)
		var b1 := Vector3(t1.x, bot, t1.z)
		st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(ct)
		st.set_uv(Vector2(t0.x, t0.z) * 0.1 + Vector2(0.5, 0.5)); st.add_vertex(t0)
		st.set_uv(Vector2(t1.x, t1.z) * 0.1 + Vector2(0.5, 0.5)); st.add_vertex(t1)
		st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(cb)
		st.set_uv(Vector2(b1.x, b1.z) * 0.1 + Vector2(0.5, 0.5)); st.add_vertex(b1)
		st.set_uv(Vector2(b0.x, b0.z) * 0.1 + Vector2(0.5, 0.5)); st.add_vertex(b0)
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(t0)
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(b0)
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(t1)
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(t1)
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(b0)
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(b1)
	st.generate_normals()
	return st.commit()


func disc(xf: Transform3D, center: Vector3, radius: float, thickness: float, mat_key: String,
		group: String = "static", segments: int = 40) -> void:
	batch.add(disc_mesh(radius, thickness, segments), xf * Transform3D(Basis.IDENTITY, center), mat_key, group)

func make_footprint(radius: float) -> Mesh:
	# 不参与合批的“地面接触阴影”，由 builder 单独使用。
	var cm := CylinderMesh.new()
	cm.bottom_radius = radius
	cm.top_radius = radius
	cm.height = 0.01
	cm.radial_segments = 16
	cm.rings = 1
	cm.cap_top = true
	cm.cap_bottom = false
	return _flat(cm)


## 沿点列生成一条带 UV 的布带（溪流/瀑布/水渠岸）。
## u 横向 0..1；v 沿长度（每米 uv_scale 个单位），用于水流动画。
func ribbon(points: Array[Vector3], widths: Array[float], mat_key: String,
		group: String = "water", uv_scale: float = 0.22) -> void:
	if points.size() < 2:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v_acc := 0.0
	var prev_pos := points[0]
	var rows: Array = []
	for i in points.size():
		var p := points[i]
		var tangent: Vector3
		if i == 0:
			tangent = points[1] - p
		elif i == points.size() - 1:
			tangent = p - points[i - 1]
		else:
			tangent = points[i + 1] - points[i - 1]
		tangent.y = 0.0
		if tangent.length_squared() < 0.0001:
			tangent = Vector3.FORWARD
		tangent = tangent.normalized()
		var side := tangent.cross(Vector3.UP).normalized()
		if side.length_squared() < 0.0001:
			side = Vector3.RIGHT
		var half := widths[i] * 0.5
		v_acc += p.distance_to(prev_pos) * uv_scale
		prev_pos = p
		rows.append([p - side * half, p + side * half, v_acc])
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		_add_quad(st, a[0], a[1], b[0], b[1], a[2], b[2])
	st.generate_normals()
	batch.add(st.commit(), Transform3D.IDENTITY, mat_key, group)


func ribbon_flat(points: Array[Vector3], widths: Array[float], y: float, mat_key: String,
		group: String = "static", uv_scale: float = 0.2) -> void:
	var lifted: Array[Vector3] = []
	for p in points:
		lifted.append(Vector3(p.x, y, p.z))
	ribbon(lifted, widths, mat_key, group, uv_scale)


func _add_quad(st: SurfaceTool, l0: Vector3, r0: Vector3, l1: Vector3, r1: Vector3, v0: float, v1: float) -> void:
	# 逆时针（从上往下看）以确保法线朝上/朝外。
	st.set_uv(Vector2(0.0, v0))
	st.add_vertex(l0)
	st.set_uv(Vector2(1.0, v1))
	st.add_vertex(r1)
	st.set_uv(Vector2(1.0, v0))
	st.add_vertex(r0)

	st.set_uv(Vector2(0.0, v0))
	st.add_vertex(l0)
	st.set_uv(Vector2(0.0, v1))
	st.add_vertex(l1)
	st.set_uv(Vector2(1.0, v1))
	st.add_vertex(r1)


func _flat(mesh: Mesh) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in mesh.get_surface_count():
		st.append_from(mesh, s, Transform3D.IDENTITY)
	st.deindex()
	st.generate_normals()
	return st.commit()


## SurfaceTool.generate_normals() 的旋向与 Godot 正面绕序相反；
## 自定义网格统一把生成的法线翻一次，保证受光/描边正确。
func fix_normals(mesh: ArrayMesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in norms.size():
			norms[i] = -norms[i]
		arrays[Mesh.ARRAY_NORMAL] = norms
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


func _ico_verts(radius: float, jitter: float, squash: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for v in _ICO_VERTS:
		var dir: Vector3 = v.normalized()
		var r := radius * (1.0 + rng.randf_range(-jitter, jitter))
		out.append(dir * r * squash)
	return out


const _ICO_FACES := [
	[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
	[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
	[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
	[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1],
]

const _ICO_VERTS := [
	Vector3(-1, 1.618, 0), Vector3(1, 1.618, 0), Vector3(-1, -1.618, 0), Vector3(1, -1.618, 0),
	Vector3(0, -1, 1.618), Vector3(0, 1, 1.618), Vector3(0, -1, -1.618), Vector3(0, 1, -1.618),
	Vector3(1.618, 0, -1), Vector3(1.618, 0, 1), Vector3(-1.618, 0, -1), Vector3(-1.618, 0, 1),
]
