extends RefCounted
class_name InnMesh
## 程序化低模几何工具：把方块/圆柱/锥体/屋顶写进一个 ArrayMesh，顶点色 + 假光照。
## 全项目共享一个 unshaded 顶点色材质（GL Compatibility 下不依赖实时光照）。

const SUN_DIR := Vector3(-0.42, 0.82, 0.46)

static var _vc_mat: StandardMaterial3D
static var _flat_mats := {}
static var _radial_tex: ImageTexture
static var _shadow_mats := {}
static var _soft_mats := {}


static func vc_material() -> StandardMaterial3D:
	if _vc_mat == null:
		_vc_mat = StandardMaterial3D.new()
		_vc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_vc_mat.vertex_color_use_as_albedo = true
		_vc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_vc_mat.roughness = 1.0
	return _vc_mat


static func flat_material(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if _flat_mats.has(key):
		return _flat_mats[key]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.roughness = 1.0
	_flat_mats[key] = mat
	return mat


static func glow_material(color: Color, alpha := 1.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return mat


static func soft_material(color: Color, alpha := 1.0) -> StandardMaterial3D:
	var key := "%s|%.2f" % [color.to_html(), alpha]
	if _soft_mats.has(key):
		return _soft_mats[key]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_texture = radial_texture()
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_soft_mats[key] = mat
	return mat


static func builder() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _shade(color: Color, normal: Vector3) -> Color:
	# 顶点色按线性空间写入（hex 是 sRGB，不转换会整体发白）
	var lin := color.srgb_to_linear()
	var f := 0.68 + 0.32 * maxf(0.0, normal.dot(SUN_DIR))
	return Color(lin.r * f, lin.g * f, lin.b * f, color.a)


static func add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var normal := (b - a).cross(d - a).normalized()
	if normal.y < 0.0:
		normal = -normal
	var col := _shade(color, normal)
	for p in [a, b, c, a, c, d]:
		st.set_color(col)
		st.add_vertex(p)


static func add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color, normal := Vector3.UP) -> void:
	var col := _shade(color, normal)
	for p in [a, b, c]:
		st.set_color(col)
		st.add_vertex(p)


static func add_box(st: SurfaceTool, center: Vector3, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	var p := [
		center + Vector3(-h.x, -h.y, -h.z),
		center + Vector3(h.x, -h.y, -h.z),
		center + Vector3(h.x, h.y, -h.z),
		center + Vector3(-h.x, h.y, -h.z),
		center + Vector3(-h.x, -h.y, h.z),
		center + Vector3(h.x, -h.y, h.z),
		center + Vector3(h.x, h.y, h.z),
		center + Vector3(-h.x, h.y, h.z),
	]
	# -z
	_face(st, [p[0], p[3], p[2], p[1]], Vector3(0, 0, -1), color)
	# +z
	_face(st, [p[4], p[5], p[6], p[7]], Vector3(0, 0, 1), color)
	# -x
	_face(st, [p[0], p[4], p[7], p[3]], Vector3(-1, 0, 0), color)
	# +x
	_face(st, [p[1], p[2], p[6], p[5]], Vector3(1, 0, 0), color)
	# +y
	_face(st, [p[3], p[7], p[6], p[2]], Vector3(0, 1, 0), color)
	# -y
	_face(st, [p[0], p[1], p[5], p[4]], Vector3(0, -1, 0), color)


static func _face(st: SurfaceTool, pts: Array, normal: Vector3, color: Color) -> void:
	var col := _shade(color, normal)
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_color(col)
		st.add_vertex(pts[i])


static func add_cyl(st: SurfaceTool, center: Vector3, radius: float, height: float, color: Color, segments := 10) -> void:
	var bottom := center.y - height * 0.5
	var top := center.y + height * 0.5
	segments = maxi(segments, 4)
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var n := Vector3(cos((a0 + a1) * 0.5), 0.0, sin((a0 + a1) * 0.5))
		var col := _shade(color, n)
		var b0 := Vector3(center.x + cos(a0) * radius, bottom, center.z + sin(a0) * radius)
		var b1 := Vector3(center.x + cos(a1) * radius, bottom, center.z + sin(a1) * radius)
		var t0 := Vector3(b0.x, top, b0.z)
		var t1 := Vector3(b1.x, top, b1.z)
		for p in [b0, t0, t1, b0, t1, b1]:
			st.set_color(col)
			st.add_vertex(p)
	var top_col := _shade(color, Vector3.UP)
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var c := Vector3(center.x, top, center.z)
		for p in [c, Vector3(c.x + cos(a0) * radius, top, c.z + sin(a0) * radius), Vector3(c.x + cos(a1) * radius, top, c.z + sin(a1) * radius)]:
			st.set_color(top_col)
			st.add_vertex(p)


static func add_cone(st: SurfaceTool, center: Vector3, radius: float, height: float, color: Color, segments := 10) -> void:
	var bottom := center.y
	var apex := center.y + height
	segments = maxi(segments, 4)
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var n := Vector3(cos((a0 + a1) * 0.5), 0.35, sin((a0 + a1) * 0.5)).normalized()
		var col := _shade(color, n)
		var b0 := Vector3(center.x + cos(a0) * radius, bottom, center.z + sin(a0) * radius)
		var b1 := Vector3(center.x + cos(a1) * radius, bottom, center.z + sin(a1) * radius)
		var a := Vector3(center.x, apex, center.z)
		for p in [b0, a, b1]:
			st.set_color(col)
			st.add_vertex(p)


static func add_disc(st: SurfaceTool, center: Vector3, radius: float, color: Color, segments := 14) -> void:
	var col := _shade(color, Vector3.UP)
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var c := Vector3(center.x, center.y, center.z)
		for p in [c, Vector3(c.x + cos(a0) * radius, center.y, c.z + sin(a0) * radius), Vector3(c.x + cos(a1) * radius, center.y, c.z + sin(a1) * radius)]:
			st.set_color(col)
			st.add_vertex(p)


static func add_roof(st: SurfaceTool, center: Vector3, size: Vector3, color: Color) -> void:
	## 双坡屋顶：屋脊沿 X 轴，底边在 center.y，顶部 +size.y。
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var base := center.y
	var ridge := center.y + size.y
	var light := _shade(color, Vector3(0, 0.8, 0.6))
	var dark := _shade(color, Vector3(0, 0.8, -0.6))
	var side := _shade(color, Vector3(1, 0.2, 0))
	# +z 斜面
	for p in [
		Vector3(center.x - hx, base, center.z + hz), Vector3(center.x + hx, base, center.z + hz),
		Vector3(center.x + hx, ridge, center.z), Vector3(center.x - hx, base, center.z + hz),
		Vector3(center.x + hx, ridge, center.z), Vector3(center.x - hx, ridge, center.z),
	]:
		st.set_color(light)
		st.add_vertex(p)
	# -z 斜面
	for p in [
		Vector3(center.x + hx, base, center.z - hz), Vector3(center.x - hx, base, center.z - hz),
		Vector3(center.x - hx, ridge, center.z), Vector3(center.x + hx, base, center.z - hz),
		Vector3(center.x - hx, ridge, center.z), Vector3(center.x + hx, ridge, center.z),
	]:
		st.set_color(dark)
		st.add_vertex(p)
	# 山墙三角
	add_tri(st, Vector3(center.x + hx, base, center.z - hz), Vector3(center.x + hx, base, center.z + hz), Vector3(center.x + hx, ridge, center.z), side)
	add_tri(st, Vector3(center.x - hx, base, center.z + hz), Vector3(center.x - hx, base, center.z - hz), Vector3(center.x - hx, ridge, center.z), side)


static func finish(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	return st.commit() as ArrayMesh


static func mesh_node(mesh: Mesh, node_name := "Mesh") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = vc_material()
	return mi


static func radial_texture() -> ImageTexture:
	if _radial_tex != null:
		return _radial_tex
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var uv := (Vector2(x + 0.5, y + 0.5) / float(size)) * 2.0 - Vector2.ONE
			var r := uv.length()
			var a := clampf(1.0 - r, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_radial_tex = ImageTexture.create_from_image(img)
	return _radial_tex


static func blob_shadow(radius: float) -> MeshInstance3D:
	var key := "%.2f" % radius
	var mat: StandardMaterial3D
	if _shadow_mats.has(key):
		mat = _shadow_mats[key]
	else:
		mat = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.08, 0.06, 0.05, 0.34)
		mat.albedo_texture = radial_texture()
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.no_depth_test = false
		mat.render_priority = 2
		_shadow_mats[key] = mat
	var plane := PlaneMesh.new()
	plane.size = Vector2(radius * 2.0, radius * 2.0)
	var mi := MeshInstance3D.new()
	mi.name = "Shadow"
	mi.mesh = plane
	mi.material_override = mat
	mi.rotation_degrees = Vector3(-90, 0, 0)
	mi.position.y = 0.006
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
