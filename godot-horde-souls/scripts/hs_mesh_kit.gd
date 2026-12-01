class_name HsMeshKit
extends RefCounted

# 程序化低模几何工具：顶点色合批 + 共享材质 + 运行时小纹理。
# 本机 Intel GL Compatibility 下方向光对标准材质不稳定，因此场景/群怪一律
# 使用 unshaded + 烘焙在顶点色里的假明暗；角色保留 KayKit 贴图并用环境光提亮。
# P0-2 值结构：地面/角色/VFX 统一使用美术 brief §1 的 5 档色板。

# 色板（美术整改 brief §1，sRGB hex）
const PAL_EMBER_TEAL := Color(0.31, 0.87, 0.76)      # #4fe0c2
const PAL_EMBER_TEAL_HI := Color(0.73, 1.0, 0.94)    # #b9fff0
const PAL_EMBER_TEAL_CORE := Color(0.96, 1.0, 0.99)  # #f6fffd
const PAL_EMBER_TEAL_DEEP := Color(0.09, 0.43, 0.37) # #176e5f
const PAL_DANGER := Color(1.0, 0.71, 0.35)           # #ffb45a
const PAL_PURPLE := Color(0.69, 0.42, 1.0)           # #b06bff
const PAL_PURPLE_DEEP := Color(0.27, 0.15, 0.42)
const PAL_BONE := Color(0.79, 0.76, 0.67)            # #c9c1ab
const PAL_BONE_HI := Color(0.91, 0.89, 0.82)
const PAL_GOLD := Color(0.78, 0.70, 0.48)            # #c8b37a
const PAL_GOLD_HI := Color(0.93, 0.89, 0.76)
const PAL_IRON := Color(0.17, 0.23, 0.26)            # #2b3a42
const PAL_INK := Color(0.047, 0.071, 0.078)          # #0c1214
const PAL_HAIRLINE := Color(0.227, 0.275, 0.294)     # #3a464b
const PAL_CREAM := Color(0.949, 0.937, 0.902)        # #f2efe6
const PAL_HINT := Color(0.851, 0.886, 0.875)         # #d9e2df


static func unshaded(color: Color, emission: Color = Color(0, 0, 0), energy: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	if emission != Color(0, 0, 0):
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = energy
	return mat


static func vertex_color_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	return mat


static func vertex_color_material_double() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func chinese_font(weight: int = 600) -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB", "Noto Sans CJK SC", "Source Han Sans SC", "Microsoft YaHei", "sans-serif"])
	font.font_weight = weight
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	font.allow_system_fallback = true
	return font


static func lit_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.82
	mat.metallic = 0.05
	return mat


static var _character_shader: Shader


static func character_material(texture: Texture2D, palette: Dictionary) -> ShaderMaterial:
	# KayKit 贴图 → 项目色板（三档亮度重映射 + 概念 rim）。P0-1 身份层核心。
	if _character_shader == null:
		_character_shader = load("res://shaders/hs_character.gdshader")
	var mat := ShaderMaterial.new()
	mat.shader = _character_shader
	mat.set_shader_parameter("albedo_tex", texture)
	mat.set_shader_parameter("dark_col", palette.get("dark", Color(0.06, 0.08, 0.09)))
	mat.set_shader_parameter("mid_col", palette.get("mid", Color(0.17, 0.23, 0.26)))
	mat.set_shader_parameter("light_col", palette.get("light", Color(0.43, 0.52, 0.55)))
	mat.set_shader_parameter("rim_col", palette.get("rim", PAL_EMBER_TEAL))
	mat.set_shader_parameter("rim_strength", float(palette.get("rim_strength", 0.35)))
	mat.set_shader_parameter("emissive", float(palette.get("emissive", 0.0)))
	mat.set_shader_parameter("flash", 0.0)
	return mat


static func radial_texture(size: int = 64, power: float = 2.2) -> ImageTexture:
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := float(size) * 0.5 - 0.5
	for y in size:
		for x in size:
			var d := Vector2(float(x) - half, float(y) - half).length() / half
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = pow(a, power)
			image.set_pixel(x, y, Color(0.0, 0.0, 0.0, a))
	var texture := ImageTexture.create_from_image(image)
	return texture


static func ring_texture(size: int = 64, inner: float = 0.74) -> ImageTexture:
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := float(size) * 0.5 - 0.5
	for y in size:
		for x in size:
			var d := Vector2(float(x) - half, float(y) - half).length() / half
			var edge := clampf(1.0 - absf(d - 0.86) / 0.14, 0.0, 1.0)
			var inner_glow := clampf((d - inner) / maxf(0.001, 0.86 - inner), 0.0, 1.0) * 0.28
			var a := clampf(edge * 0.9 + inner_glow, 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(image)


static func glow_texture(size: int = 64, core: float = 0.34, power: float = 2.0) -> ImageTexture:
	# 假辉光（GL Compatibility 无 glow 时的 additive quad 替代）：
	# 白核 + 平滑彩色 halo，两层共用 1 张纹理。
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := float(size) * 0.5 - 0.5
	for y in size:
		for x in size:
			var d := Vector2(float(x) - half, float(y) - half).length() / half
			var halo := pow(clampf(1.0 - d, 0.0, 1.0), power)
			var nucleus := clampf(1.0 - d / maxf(core, 0.001), 0.0, 1.0)
			var a := clampf(halo * 0.85 + nucleus, 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(image)


static func vignette_texture(size: int = 256, strength: float = 0.9) -> ImageTexture:
	# 全屏暗角：中心透明、角落不透明。由 HUD 以 12–18% alpha 拉伸绘制。
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := float(size) * 0.5 - 0.5
	for y in size:
		for x in size:
			var uv := Vector2((float(x) - half) / half, (float(y) - half) / half)
			var d := clampf(uv.length() / 1.35, 0.0, 1.0)
			var a := pow(d, 2.2) * strength
			image.set_pixel(x, y, Color(0.0, 0.0, 0.0, a))
	return ImageTexture.create_from_image(image)


static func shadow_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = radial_texture(64, 1.8)
	mat.albedo_color = Color(0.0, 0.0, 0.0, 0.52)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return mat


static func additive_ring_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = ring_texture(64, 0.55)
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	# 预警环必须完整可见：不被敌人/玩家身体遮挡（P0-5）。
	mat.no_depth_test = true
	mat.render_priority = 2
	return mat


static func additive_quad_material(color: Color, texture: Texture2D = null) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = color
	if texture != null:
		mat.albedo_texture = texture
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return mat


# ------------------------------------------------------------------ 顶点色合批

static func add_box(st: SurfaceTool, center: Vector3, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	var c := [
		center + Vector3(-h.x, -h.y, -h.z), center + Vector3(h.x, -h.y, -h.z),
		center + Vector3(h.x, h.y, -h.z), center + Vector3(-h.x, h.y, -h.z),
		center + Vector3(-h.x, -h.y, h.z), center + Vector3(h.x, -h.y, h.z),
		center + Vector3(h.x, h.y, h.z), center + Vector3(-h.x, h.y, h.z),
	]
	# 面：北(-Z) 南(+Z) 左(-X) 右(+X) 下(-Y) 上(+Y)，每面 2 三角。
	var faces := [
		[0, 1, 2, 3, 0.82, Vector3(0, 0, -1)],
		[5, 4, 7, 6, 0.86, Vector3(0, 0, 1)],
		[4, 0, 3, 7, 0.7, Vector3(-1, 0, 0)],
		[1, 5, 6, 2, 0.74, Vector3(1, 0, 0)],
		[3, 2, 6, 7, 0.58, Vector3(0, 1, 0)],
		[4, 5, 1, 0, 0.62, Vector3(0, -1, 0)],
	]
	for face in faces:
		var a: Vector3 = c[face[0]]
		var b: Vector3 = c[face[1]]
		var d: Vector3 = c[face[2]]
		var e: Vector3 = c[face[3]]
		var shade: float = face[4]
		var normal: Vector3 = face[5]
		var face_color := Color(color.r * shade, color.g * shade, color.b * shade, color.a)
		for vertex in [a, b, d, a, d, e]:
			st.set_color(face_color)
			st.set_normal(normal)
			st.set_uv(Vector2(0.0, 0.0))
			st.add_vertex(vertex)


static func add_box_basis(st: SurfaceTool, center: Vector3, basis: Basis, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	var corners: Array[Vector3] = []
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				corners.append(center + basis * Vector3(h.x * sx, h.y * sy, h.z * sz))
	var faces := [
		[0, 1, 3, 2, 0.80, Vector3(0, 0, -1)],
		[5, 4, 6, 7, 0.86, Vector3(0, 0, 1)],
		[4, 0, 2, 6, 0.70, Vector3(-1, 0, 0)],
		[1, 5, 7, 3, 0.76, Vector3(1, 0, 0)],
		[2, 3, 7, 6, 1.0, Vector3(0, 1, 0)],
		[4, 5, 1, 0, 0.56, Vector3(0, -1, 0)],
	]
	for face in faces:
		var a: Vector3 = corners[face[0]]
		var b: Vector3 = corners[face[1]]
		var c: Vector3 = corners[face[2]]
		var d: Vector3 = corners[face[3]]
		var shade: float = face[4]
		var normal: Vector3 = (basis * (face[5] as Vector3)).normalized()
		var face_color := Color(color.r * shade, color.g * shade, color.b * shade, color.a)
		for vertex in [a, b, c, a, c, d]:
			st.set_color(face_color)
			st.set_normal(normal)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(vertex)


static func add_prism_panel(st: SurfaceTool, points: Array, z_front: float, z_back: float, color: Color, rim: Color) -> void:
	# 由 2D 多边形沿 Z 挤出：用于塔盾楔形/旗帜破布/王冠块面。
	# points 按逆时针给出（xz 平面内的 x/y 坐标），front 面在 z_front。
	var n := points.size()
	if n < 3:
		return
	var centroid := Vector2.ZERO
	for p in points:
		centroid += p as Vector2
	centroid /= float(n)
	for i in n:
		var p0: Vector2 = points[i]
		var p1: Vector2 = points[(i + 1) % n]
		var a_front := Vector3(p0.x, p0.y, z_front)
		var b_front := Vector3(p1.x, p1.y, z_front)
		var a_back := Vector3(p0.x, p0.y, z_back)
		var b_back := Vector3(p1.x, p1.y, z_back)
		_tri(st, a_front, b_front, Vector3(centroid.x, centroid.y, z_front), color * 0.98, Vector3(0, 0, 1))
		_tri(st, b_back, a_back, Vector3(centroid.x, centroid.y, z_back), color * 0.62, Vector3(0, 0, -1))
		var mid := (a_front + a_back + b_front + b_back) * 0.25
		var dir := Vector3(b_front.x - a_front.x, b_front.y - a_front.y, 0.0).normalized()
		var normal := Vector3(dir.y, -dir.x, 0.0)
		var edge_color := rim * (0.85 if i % 2 == 0 else 0.7)
		_tri(st, a_front, b_front, b_back, edge_color, normal)
		_tri(st, a_front, b_back, a_back, edge_color, normal)


static func add_cylinder(st: SurfaceTool, center: Vector3, radius: float, height: float, segments: int, color: Color, top_color: Color = Color(-1, -1, -1, -1)) -> void:
	var cap_color := color if top_color.r < 0.0 else top_color
	var half := height * 0.5
	for i in segments:
		var a0 := float(i) / float(segments) * TAU
		var a1 := float(i + 1) / float(segments) * TAU
		var p0 := Vector3(cos(a0) * radius, -half, sin(a0) * radius)
		var p1 := Vector3(cos(a1) * radius, -half, sin(a1) * radius)
		var p2 := Vector3(cos(a1) * radius, half, sin(a1) * radius)
		var p3 := Vector3(cos(a0) * radius, half, sin(a0) * radius)
		var n0 := Vector3(cos(a0), 0.0, sin(a0))
		var n1 := Vector3(cos(a1), 0.0, sin(a1))
		var side := color * 0.82
		_tri(st, center + p0, center + p1, center + p2, side, n0)
		_tri(st, center + p0, center + p2, center + p3, side, n0)
		# 顶盖
		var top := center + Vector3(0.0, half, 0.0)
		_tri(st, top, center + p3, center + p2, cap_color, Vector3.UP)
		_tri(st, top, center + p2, center + p1, cap_color * 0.95, Vector3.UP)
		# 底盖
		var bottom := center + Vector3(0.0, -half, 0.0)
		_tri(st, bottom, center + p1, center + p0, color * 0.5, Vector3.DOWN)
		_tri(st, bottom, center + p2, center + p1, color * 0.5, Vector3.DOWN)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color, normal: Vector3) -> void:
	for vertex in [a, b, c]:
		st.set_color(color)
		st.set_normal(normal)
		st.set_uv(Vector2.ZERO)
		st.add_vertex(vertex)


static func commit_box_mesh(st: SurfaceTool) -> ArrayMesh:
	return st.commit()


# ------------------------------------------------------------------ 潮骸

static func build_husk_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := Color(0.055, 0.40, 0.34)
	var plate := Color(0.10, 0.56, 0.47)
	var bone := Color(0.86, 0.82, 0.70)
	var ember := Color(1.0, 0.56, 0.14)
	var cool := Color(0.62, 1.0, 0.90)
	# 腿 / 躯干 / 肩甲 / 头 / 眼带 / 双臂刃 / 背刺
	add_box(st, Vector3(-0.13, 0.28, 0.0), Vector3(0.14, 0.56, 0.17), body * 0.9)
	add_box(st, Vector3(0.13, 0.28, 0.0), Vector3(0.14, 0.56, 0.17), body * 0.9)
	add_box(st, Vector3(0.0, 0.82, 0.01), Vector3(0.46, 0.56, 0.32), body)
	add_box(st, Vector3(0.0, 0.84, -0.125), Vector3(0.32, 0.34, 0.1), plate)
	add_box(st, Vector3(0.0, 1.1, 0.0), Vector3(0.62, 0.12, 0.28), plate * 0.92)
	add_box(st, Vector3(0.0, 1.25, -0.01), Vector3(0.27, 0.25, 0.27), bone)
	add_box(st, Vector3(0.0, 1.26, -0.16), Vector3(0.2, 0.055, 0.03), ember)
	add_box(st, Vector3(-0.38, 0.88, -0.3), Vector3(0.08, 0.11, 0.82), plate * 0.8)
	add_box(st, Vector3(0.38, 0.88, -0.3), Vector3(0.08, 0.11, 0.82), plate * 0.8)
	add_box(st, Vector3(-0.39, 0.88, -0.68), Vector3(0.06, 0.05, 0.2), ember * 0.85)
	add_box(st, Vector3(0.39, 0.88, -0.68), Vector3(0.06, 0.05, 0.2), ember * 0.85)
	add_box(st, Vector3(-0.18, 1.2, 0.18), Vector3(0.06, 0.34, 0.06), bone * 0.7)
	add_box(st, Vector3(0.18, 1.2, 0.18), Vector3(0.06, 0.34, 0.06), bone * 0.7)
	# P0-1 破形件：头冠 0.4m + 骨白肩刺 + 冷青领口（远看即知是潮骸）
	add_box(st, Vector3(0.0, 1.44, -0.02), Vector3(0.07, 0.30, 0.07), bone)
	add_box(st, Vector3(-0.24, 1.22, 0.0), Vector3(0.06, 0.32, 0.06), bone * 0.92)
	add_box(st, Vector3(0.24, 1.22, 0.0), Vector3(0.06, 0.32, 0.06), bone * 0.92)
	add_box(st, Vector3(0.0, 1.13, 0.15), Vector3(0.44, 0.035, 0.02), cool)
	return st.commit()


static func build_crawler_mesh() -> ArrayMesh:
	# 裂齿：低矮四足，与直立的潮骸形成两档剪影；更快、更脆、突进。
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := Color(0.10, 0.26, 0.46)
	var plate := Color(0.62, 0.34, 0.22)
	var bone := Color(0.90, 0.85, 0.72)
	var ember := Color(1.0, 0.5, 0.16)
	var cool := Color(0.62, 1.0, 0.90)
	add_box(st, Vector3(0.0, 0.4, 0.0), Vector3(0.46, 0.3, 0.86), body)
	add_box(st, Vector3(0.0, 0.5, -0.1), Vector3(0.34, 0.16, 0.5), plate)
	add_box(st, Vector3(0.0, 0.46, -0.56), Vector3(0.32, 0.26, 0.36), bone)
	add_box(st, Vector3(0.0, 0.36, -0.76), Vector3(0.26, 0.13, 0.22), plate * 0.85)
	add_box(st, Vector3(0.0, 0.48, -0.74), Vector3(0.2, 0.05, 0.03), ember)
	add_box(st, Vector3(0.0, 0.42, 0.48), Vector3(0.12, 0.12, 0.4), bone * 0.75)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			add_box(st, Vector3(0.3 * sx, 0.22, 0.3 * sz), Vector3(0.11, 0.45, 0.13), body * 0.85)
			add_box(st, Vector3(0.34 * sx, 0.06, 0.34 * sz), Vector3(0.16, 0.09, 0.22), plate * 0.7)
	for i in 3:
		add_box(st, Vector3(0.0, 0.58 + float(i) * 0.03, -0.28 + float(i) * 0.22), Vector3(0.1, 0.22 - float(i) * 0.04, 0.1), bone * 0.8)
	# P0-1 破形件：背鳍加高 + 尾端余烬 + 冷青眼线（四足剪影更明确）
	add_box(st, Vector3(0.0, 0.68, -0.16), Vector3(0.06, 0.30, 0.34), bone)
	add_box(st, Vector3(0.0, 0.56, 0.74), Vector3(0.10, 0.12, 0.16), ember)
	add_box(st, Vector3(0.0, 0.58, -0.70), Vector3(0.24, 0.022, 0.02), cool)
	return st.commit()


static func build_flat_quad() -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	return quad


static func build_ring_mesh() -> ArrayMesh:
	# 平铺地面的环形圈：外半径 0.5，内半径 0.40（环宽 20%，P0-3 预警环 4–6px）。
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 36
	var inner := 0.40
	var outer := 0.5
	for i in segments:
		var a0 := float(i) / float(segments) * TAU
		var a1 := float(i + 1) / float(segments) * TAU
		var p0 := Vector3(cos(a0) * inner, 0.0, sin(a0) * inner)
		var p1 := Vector3(cos(a1) * inner, 0.0, sin(a1) * inner)
		var p2 := Vector3(cos(a1) * outer, 0.0, sin(a1) * outer)
		var p3 := Vector3(cos(a0) * outer, 0.0, sin(a0) * outer)
		_tri(st, p0, p1, p2, Color.WHITE, Vector3.UP)
		_tri(st, p0, p2, p3, Color.WHITE, Vector3.UP)
	return st.commit()


# ------------------------------------------------------------------ 节点快捷方式

static func mesh_instance(parent: Node, mesh: Mesh, material: Material, position: Vector3, rotation: Vector3 = Vector3.ZERO, name: String = "") -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	if name != "":
		instance.name = name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.rotation = rotation
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


static func blob_shadow(parent: Node3D, size: float = 1.5) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var shadow := mesh_instance(parent, quad, shadow_material(), Vector3(0.0, 0.02, 0.0), Vector3(-PI * 0.5, 0.0, 0.0), "BlobShadow")
	return shadow
