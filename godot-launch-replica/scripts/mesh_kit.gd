extends RefCounted
class_name InnMesh
## 程序化低模几何工具（T-008 美术整改版）：
## - 顶点色（线性底色 + AO 在 alpha）+ 世界尺寸 UV + 图集格号（UV2.x）
## - 3 阶 toon 材质（toon_env 手绘图集 / toon_flat 顶点色），单主光方向，不依赖实时阴影
## - 方向性椭圆接触影：静态合并 1 个 mesh = 1 dc；角色单独 1 片
## 参考：美术整改brief P0-1 / P0-2。

const TRIM_PATH := "res://assets/art/trim_env.png"
const SHADOW_DIR := Vector3(0.67, 0.0, 0.74)
const SUN_DIR := Vector3(-0.42, 0.82, -0.46)

static var _env_mat: ShaderMaterial
static var _flat_toon_mat: ShaderMaterial
static var _flat_mats := {}
static var _radial_tex: ImageTexture
static var _shadow_mat: StandardMaterial3D
static var _soft_mats := {}
static var _night := 0.0


# ---------------------------------------------------------------- 材质

static func env_material() -> ShaderMaterial:
	if _env_mat == null:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/toon_env.gdshader")
		mat.set_shader_parameter("tex", load(TRIM_PATH))
		mat.set_shader_parameter("night", _night)
		mat.set_shader_parameter("sun_dir", SUN_DIR.normalized())
		_env_mat = mat
	return _env_mat


static func flat_toon_material() -> ShaderMaterial:
	if _flat_toon_mat == null:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/toon_flat.gdshader")
		mat.set_shader_parameter("night", _night)
		mat.set_shader_parameter("sun_dir", SUN_DIR.normalized())
		_flat_toon_mat = mat
	return _flat_toon_mat


static func vc_material() -> ShaderMaterial:
	## 兼容旧调用：小植被/作物等使用无贴图 toon 材质。
	return flat_toon_material()


static func cleanup() -> void:
	## 退出时释放静态材质/纹理缓存，避免 headless 退出泄漏报错。
	_env_mat = null
	_flat_toon_mat = null
	_flat_mats.clear()
	_radial_tex = null
	_shadow_mat = null
	_soft_mats.clear()


static func set_night(n: float) -> void:
	_night = clampf(n, 0.0, 1.0)
	if _env_mat != null:
		_env_mat.set_shader_parameter("night", _night)
	if _flat_toon_mat != null:
		_flat_toon_mat.set_shader_parameter("night", _night)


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


# ---------------------------------------------------------------- 图集 / UV

static func _cell_scale(cell: int) -> float:
	match cell:
		0, 8:
			return 1.35 # 灰泥
		1, 9:
			return 0.9 # 木
		2, 10:
			return 0.62 # 瓦
		3, 11:
			return 1.5 # 土
		4, 12:
			return 1.5 # 草
		5, 13:
			return 1.0 # 石
		6, 14:
			return 1.1 # 沙
		7:
			return 0.8 # 布
		15:
			return 1.0 # 金属/玻璃
	return 1.2


static func infer_cell(c: Color) -> int:
	var h := c.h * 360.0
	var s := c.s
	var v := c.v
	if s < 0.13:
		return 5 if v > 0.42 else 13
	if s < 0.24 and v > 0.80:
		return 0
	if h < 26.0 or h > 338.0:
		return 2 if v > 0.30 else 1
	if h < 55.0:
		if v < 0.62:
			return 1
		if v < 0.80:
			return 3
		return 6
	if h < 165.0:
		return 4
	if h < 265.0:
		return 7
	return 7


static func _uv_for(p: Vector3, n: Vector3, scale: float) -> Vector2:
	var nn := n.normalized()
	if absf(nn.y) > 0.55:
		return Vector2(p.x, p.z) / scale
	var tangent := Vector3(-nn.z, 0.0, nn.x)
	if tangent.length_squared() < 0.001:
		tangent = Vector3.RIGHT
	tangent = tangent.normalized()
	return Vector2(p.x * tangent.x + p.z * tangent.z, p.y) / scale


static func _ao_for(p: Vector3, n: Vector3) -> float:
	if n.y > 0.65:
		return 1.0
	if n.y < -0.35:
		return 0.62
	return clampf(0.84 + 0.14 * clampf(p.y / 1.2, 0.0, 1.0), 0.66, 0.98)


static func _push(st: SurfaceTool, p: Vector3, color: Color, normal: Vector3, cell: int, uv := Vector2.INF) -> void:
	var lin := color.srgb_to_linear()
	var n := normal.normalized()
	var ao := _ao_for(p, n)
	st.set_color(Color(lin.r, lin.g, lin.b, ao))
	st.set_normal(n)
	if uv == Vector2.INF:
		uv = _uv_for(p, n, _cell_scale(cell))
	st.set_uv(uv)
	st.set_uv2(Vector2(float(cell), 0.0))
	st.add_vertex(p)


static func builder() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, cell := -1, uv_scale := -1.0) -> void:
	var normal := (b - a).cross(d - a).normalized()
	if normal.y < 0.0:
		normal = -normal
	if cell < 0:
		cell = infer_cell(color)
	var scale := uv_scale if uv_scale > 0.0 else _cell_scale(cell)
	for p in [a, b, c, a, c, d]:
		_push(st, p, color, normal, cell, _uv_for(p, normal, scale))


static func add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color, normal := Vector3.UP, cell := -1) -> void:
	if cell < 0:
		cell = infer_cell(color)
	for p in [a, b, c]:
		_push(st, p, color, normal, cell)


static func add_tri_grad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color, normal := Vector3.UP, cell := -1) -> void:
	## 三顶点不同底色（地形用，消除按三角形着色的放射扇面）。
	if cell < 0:
		cell = infer_cell(ca)
	_push(st, a, ca, normal, cell)
	_push(st, b, cb, normal, cell)
	_push(st, c, cc, normal, cell)


static func add_box(st: SurfaceTool, center: Vector3, size: Vector3, color: Color, cell := -1) -> void:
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
	if cell < 0:
		cell = infer_cell(color)
	_face(st, [p[0], p[3], p[2], p[1]], Vector3(0, 0, -1), color, cell)
	_face(st, [p[4], p[5], p[6], p[7]], Vector3(0, 0, 1), color, cell)
	_face(st, [p[0], p[4], p[7], p[3]], Vector3(-1, 0, 0), color, cell)
	_face(st, [p[1], p[2], p[6], p[5]], Vector3(1, 0, 0), color, cell)
	_face(st, [p[3], p[7], p[6], p[2]], Vector3(0, 1, 0), color, cell)
	_face(st, [p[0], p[1], p[5], p[4]], Vector3(0, -1, 0), color, cell)


static func _face(st: SurfaceTool, pts: Array, normal: Vector3, color: Color, cell: int) -> void:
	for i in [0, 1, 2, 0, 2, 3]:
		_push(st, pts[i], color, normal, cell)


static func add_cyl(st: SurfaceTool, center: Vector3, radius: float, height: float, color: Color, segments := 10, cell := -1) -> void:
	var bottom := center.y - height * 0.5
	var top := center.y + height * 0.5
	segments = maxi(segments, 4)
	if cell < 0:
		cell = infer_cell(color)
	var scale := _cell_scale(cell)
	var circ := TAU * radius
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var n0 := Vector3(cos(a0), 0.0, sin(a0))
		var n1 := Vector3(cos(a1), 0.0, sin(a1))
		var b0 := Vector3(center.x + cos(a0) * radius, bottom, center.z + sin(a0) * radius)
		var b1 := Vector3(center.x + cos(a1) * radius, bottom, center.z + sin(a1) * radius)
		var t0 := Vector3(b0.x, top, b0.z)
		var t1 := Vector3(b1.x, top, b1.z)
		var u0 := float(i) / float(segments) * circ / scale
		var u1 := float(i + 1) / float(segments) * circ / scale
		_push(st, b0, color, n0, cell, Vector2(u0, bottom / scale))
		_push(st, t0, color, n0, cell, Vector2(u0, top / scale))
		_push(st, t1, color, n1, cell, Vector2(u1, top / scale))
		_push(st, b0, color, n0, cell, Vector2(u0, bottom / scale))
		_push(st, t1, color, n1, cell, Vector2(u1, top / scale))
		_push(st, b1, color, n1, cell, Vector2(u1, bottom / scale))
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var c := Vector3(center.x, top, center.z)
		_push(st, c, color.lightened(0.04), Vector3.UP, cell, Vector2(center.x, center.z) / scale)
		_push(st, Vector3(c.x + cos(a0) * radius, top, c.z + sin(a0) * radius), color.lightened(0.04), Vector3.UP, cell,
			Vector2(c.x + cos(a0) * radius, c.z + sin(a0) * radius) / scale)
		_push(st, Vector3(c.x + cos(a1) * radius, top, c.z + sin(a1) * radius), color.lightened(0.04), Vector3.UP, cell,
			Vector2(c.x + cos(a1) * radius, c.z + sin(a1) * radius) / scale)


static func add_cone(st: SurfaceTool, center: Vector3, radius: float, height: float, color: Color, segments := 10, cell := -1) -> void:
	var bottom := center.y
	var apex := center.y + height
	segments = maxi(segments, 4)
	if cell < 0:
		cell = infer_cell(color)
	var scale := _cell_scale(cell)
	var circ := TAU * radius
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var am := (a0 + a1) * 0.5
		var n := Vector3(cos(am) * height, radius, sin(am) * height).normalized()
		var b0 := Vector3(center.x + cos(a0) * radius, bottom, center.z + sin(a0) * radius)
		var b1 := Vector3(center.x + cos(a1) * radius, bottom, center.z + sin(a1) * radius)
		var a := Vector3(center.x, apex, center.z)
		var u0 := float(i) / float(segments) * circ / scale
		var u1 := float(i + 1) / float(segments) * circ / scale
		_push(st, b0, color, n, cell, Vector2(u0, bottom / scale))
		_push(st, a, color, n, cell, Vector2((u0 + u1) * 0.5, apex / scale))
		_push(st, b1, color, n, cell, Vector2(u1, bottom / scale))


static func add_disc(st: SurfaceTool, center: Vector3, radius: float, color: Color, segments := 14, cell := -1) -> void:
	if cell < 0:
		cell = infer_cell(color)
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var c := Vector3(center.x, center.y, center.z)
		_push(st, c, color, Vector3.UP, cell, Vector2(c.x, c.z) / _cell_scale(cell))
		_push(st, Vector3(c.x + cos(a0) * radius, center.y, c.z + sin(a0) * radius), color, Vector3.UP, cell,
			Vector2(c.x + cos(a0) * radius, c.z + sin(a0) * radius) / _cell_scale(cell))
		_push(st, Vector3(c.x + cos(a1) * radius, center.y, c.z + sin(a1) * radius), color, Vector3.UP, cell,
			Vector2(c.x + cos(a1) * radius, c.z + sin(a1) * radius) / _cell_scale(cell))


static func add_roof(st: SurfaceTool, center: Vector3, size: Vector3, color: Color, cell := -1) -> void:
	## 双坡屋顶：屋脊沿 X 轴，底边在 center.y，顶部 +size.y。UV 沿坡面（瓦排横向）。
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var base := center.y
	var ridge := center.y + size.y
	if cell < 0:
		cell = 2
	var scale := _cell_scale(cell)
	var n_pos := Vector3(0.0, hz, size.y).normalized()
	var n_neg := Vector3(0.0, hz, -size.y).normalized()
	var quad_pos := [
		Vector3(center.x - hx, base, center.z + hz), Vector3(center.x + hx, base, center.z + hz),
		Vector3(center.x + hx, ridge, center.z), Vector3(center.x - hx, ridge, center.z),
	]
	var quad_neg := [
		Vector3(center.x - hx, ridge, center.z), Vector3(center.x + hx, ridge, center.z),
		Vector3(center.x + hx, base, center.z - hz), Vector3(center.x - hx, base, center.z - hz),
	]
	for i in [0, 1, 2, 0, 2, 3]:
		var p: Vector3 = quad_pos[i]
		_push(st, p, color, n_pos, cell, Vector2(p.x / scale, (center.z + hz - p.z) / scale))
	for i in [0, 1, 2, 0, 2, 3]:
		var p: Vector3 = quad_neg[i]
		_push(st, p, color, n_neg, cell, Vector2(p.x / scale, (p.z - (center.z - hz)) / scale))
	# 山墙三角
	add_tri(st, Vector3(center.x + hx, base, center.z - hz), Vector3(center.x + hx, base, center.z + hz), Vector3(center.x + hx, ridge, center.z), color, Vector3.RIGHT, 0)
	add_tri(st, Vector3(center.x - hx, base, center.z + hz), Vector3(center.x - hx, base, center.z - hz), Vector3(center.x - hx, ridge, center.z), color, Vector3.LEFT, 0)


static func finish(st: SurfaceTool) -> ArrayMesh:
	return st.commit() as ArrayMesh


static func mesh_node(mesh: Mesh, node_name := "Mesh") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = env_material()
	return mi


static func mesh_flat(mesh: Mesh, node_name := "Mesh") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = flat_toon_material()
	return mi


# ---------------------------------------------------------------- 影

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


static func shadow_material() -> StandardMaterial3D:
	if _shadow_mat != null:
		return _shadow_mat
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# brief：#2a2433，α 0.28–0.38；冷紫阴影与暖阳形成 3 阶明度
	mat.albedo_color = Color(0.14, 0.12, 0.17, 0.44)
	mat.albedo_texture = radial_texture()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = 2
	_shadow_mat = mat
	return mat


static func add_shadow_ellipse(st: SurfaceTool, center: Vector3, radius: float, stretch := 1.65) -> void:
	## 方向统一：主光来自屏幕左上 → 影向右下。静态影合并进一个 mesh。
	var d := SHADOW_DIR.normalized()
	var side := Vector3(-d.z, 0.0, d.x)
	var c := Vector3(center.x, center.y + 0.012, center.z) + d * radius * 0.16
	var along := d * radius * stretch
	var across := side * radius
	var pts := [c - along - across, c + along - across, c + along + across, c - along + across]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_color(Color.WHITE)
		st.set_normal(Vector3.UP)
		st.set_uv(uvs[i])
		st.add_vertex(pts[i])


static func shadow_mesh(st: SurfaceTool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "StaticShadows"
	mi.mesh = finish(st)
	mi.material_override = shadow_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func blob_shadow(radius: float) -> MeshInstance3D:
	## 角色/道具用方向椭圆影（长轴≈1.55×半径，向右下）。
	var st := builder()
	add_shadow_ellipse(st, Vector3.ZERO, radius)
	var mi := MeshInstance3D.new()
	mi.name = "Shadow"
	mi.mesh = finish(st)
	mi.material_override = shadow_material()
	mi.position.y = 0.028
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
