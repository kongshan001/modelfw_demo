extends RefCounted
class_name InnAssets
## 角色/植被 GLB 载入（CC0 / CC-BY，见 CREDITS.md）+ 手绘 toon 材质 + 原创配件。
## T-008：玩家草帽/围裙/挎包/弓，客人身份道具（酒杯/账本/鲁特琴）+ 身份色腰带；
## 角色统一 1.5–2.0m 视觉高、3 阶光、夜色；植被保留 unshaded 但压暗并入色板。

const CHAR_PATHS := {
	"player": "res://assets/shared/kaykit-rogue/Rogue.glb",
	"knight": "res://assets/shared/kaykit-knight/Knight.glb",
	"mage": "res://assets/shared/kaykit-mage/Mage.glb",
	"bard": "res://assets/shared/kaykit-rogue-hooded/Rogue_Hooded.glb",
}

const PROP_PATHS := {
	"tree": "res://assets/shared/foliage-tree-chunju/tree-chunju-lod0-merged.glb",
	"bush": "res://assets/shared/foliage-bush-xiuqiu/bush-xiuqiu-lod0-merged.glb",
	"rock": "res://assets/shared/foliage-rock-taiyan/rock-taiyan-lod0-merged.glb",
	"fox": "res://assets/shared/khronos-fox/Fox.glb",
}

const HIDE_TOKENS := [
	"sword", "shield", "bow", "staff", "wand", "book", "knife", "crossbow",
	"arrow", "quiver", "throwable", "axe", "spear", "hammer", "pickaxe", "hoe", "torch",
	"basket", "potion", "bottle", "mug", "plate", "pan", "pot",
]

const CHAR_SCALE := 0.83
const FONT_PATH := "res://assets/fonts/LXGWWenKai-Medium-subset.ttf"

static var _scenes := {}
static var _mat_cache := {}
static var _char_mats := {}
static var _prop_mats: Array = []
static var _font: Font
static var _night := 0.0


static func ui_font() -> Font:
	if _font == null:
		if ResourceLoader.exists(FONT_PATH):
			_font = load(FONT_PATH) as Font
		if _font == null:
			var sys := SystemFont.new()
			sys.font_names = PackedStringArray([
				"PingFang SC", "Hiragino Sans GB", "Heiti SC", "Songti SC",
				"Microsoft YaHei", "Noto Sans CJK SC", "Source Han Sans SC", "sans-serif",
			])
			sys.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			_font = sys
	return _font


static func cleanup() -> void:
	_scenes.clear()
	_mat_cache.clear()
	_char_mats.clear()
	_prop_mats.clear()
	_font = null


static func set_night(n: float) -> void:
	_night = clampf(n, 0.0, 1.0)
	for m in _char_mats.values():
		(m as ShaderMaterial).set_shader_parameter("night", _night)
	for entry in _prop_mats:
		var mat: StandardMaterial3D = entry["mat"]
		var base: Color = entry["base"]
		if _night <= 0.0:
			mat.albedo_color = base
		else:
			var lit := Color(base.r * 0.92, base.g * 0.94, base.b * 1.0)
			var dark := Color(base.r * 0.30, base.g * 0.36, base.b * 0.62)
			mat.albedo_color = lit.lerp(dark, _night * 0.9)


static func _load_scene(path: String) -> PackedScene:
	if _scenes.has(path):
		return _scenes[path]
	if not ResourceLoader.exists(path):
		push_warning("缺少资产（使用程序化回退）：" + path)
		_scenes[path] = null
		return null
	var ps := load(path) as PackedScene
	_scenes[path] = ps
	return ps


static func make_character(kind: String, tint := Color.WHITE) -> Node3D:
	var path: String = CHAR_PATHS.get(kind, CHAR_PATHS["player"])
	var ps := _load_scene(path)
	var root: Node3D
	if ps != null:
		root = ps.instantiate() as Node3D
		root.name = "Model"
		_style_glb(root, tint, true)
		root.scale = Vector3.ONE * CHAR_SCALE
		_dress(root, kind)
	else:
		root = _fallback_character(tint)
	root.set_meta("char_kind", kind)
	return root


static func make_prop(kind: String, prop_scale := 1.0, tint := Color.WHITE) -> Node3D:
	var path: String = PROP_PATHS.get(kind, "")
	if path == "":
		return Node3D.new()
	var ps := _load_scene(path)
	if ps == null:
		var fallback := MeshInstance3D.new()
		var st := InnMesh.builder()
		if kind == "tree":
			InnMesh.add_cyl(st, Vector3(0, 1.0, 0), 0.25, 2.0, Color("#6a5233"))
			InnMesh.add_cone(st, Vector3(0, 1.6, 0), 1.4, 2.2, Color("#6f8a3f"))
		elif kind == "rock":
			InnMesh.add_box(st, Vector3(0, 0.3, 0), Vector3(1.2, 0.6, 1.0), Color("#8c8a7e"))
		else:
			InnMesh.add_cone(st, Vector3.ZERO, 0.8, 1.2, Color("#6f8a3f"))
		fallback.mesh = InnMesh.finish(st)
		fallback.material_override = InnMesh.vc_material()
		return fallback
	var root := ps.instantiate() as Node3D
	root.name = "Prop"
	_style_glb(root, tint, false)
	root.scale = Vector3.ONE * prop_scale
	return root


static func _style_glb(root: Node3D, tint: Color, hide_props: bool) -> void:
	for child in root.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi == null:
			continue
		if hide_props and _is_prop_mesh(mi.name):
			mi.visible = false
			continue
		var mesh := mi.mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var src := mesh.surface_get_material(i)
			var tex: Texture2D = null
			var col := Color.WHITE
			if src is BaseMaterial3D:
				tex = (src as BaseMaterial3D).albedo_texture
				col = (src as BaseMaterial3D).albedo_color
			if hide_props:
				mi.set_surface_override_material(i, _char_material(tex, tint))
			else:
				mi.set_surface_override_material(i, _flat_like(tex, col, tint))
	if hide_props:
		_merge_skinned_body(root)


static func _char_material(tex: Texture2D, tint: Color) -> ShaderMaterial:
	var key := "%s|%s" % [tex.get_instance_id() if tex != null else 0, tint.to_html()]
	if _char_mats.has(key):
		return _char_mats[key]
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/toon_char.gdshader")
	mat.set_shader_parameter("albedo_tex", tex)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("night", _night)
	mat.set_shader_parameter("sun_dir", InnMesh.SUN_DIR.normalized())
	_char_mats[key] = mat
	return mat


static func _merge_skinned_body(root: Node3D) -> void:
	## 把 KayKit 角色的多个身体网格合并成 1 个蒙皮主网格：减少蒙皮 Mesh 数与绘制批次。
	var meshes: Array[MeshInstance3D] = []
	var skin: Skin = null
	var skeleton := NodePath()
	var parent: Node = null
	var mat: Material = null
	for child in root.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi == null or not mi.visible or mi.mesh == null:
			continue
		if mi.skin == null or mi.skeleton == NodePath():
			continue
		if skin == null:
			skin = mi.skin
			skeleton = mi.skeleton
			parent = mi.get_parent()
			mat = mi.get_surface_override_material(0)
		if mi.skin != skin:
			continue
		meshes.append(mi)
	if meshes.size() <= 1 or parent == null:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for mi in meshes:
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			st.append_from(mi.mesh, si, mi.transform)
	var merged := st.commit() as ArrayMesh
	if merged == null:
		return
	var node := MeshInstance3D.new()
	node.name = "MergedBody"
	node.mesh = merged
	node.skin = skin
	node.skeleton = skeleton
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	for mi in meshes:
		mi.visible = false


static func _is_prop_mesh(mesh_name: String) -> bool:
	var lower := mesh_name.to_lower()
	for token in HIDE_TOKENS:
		if lower.contains(token):
			return true
	return false


static func _flat_like(tex: Texture2D, col: Color, tint: Color) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [tex.get_instance_id() if tex != null else 0, col.to_html(), tint.to_html()]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = tex
	# 植被并入暖色板：轻微压暗 + 去荧光
	var warm := Color(col.r * tint.r, col.g * tint.g, col.b * tint.b, col.a)
	mat.albedo_color = warm.darkened(0.06)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_mat_cache[key] = mat
	_prop_mats.append({"mat": mat, "base": mat.albedo_color})
	return mat


static func _fallback_character(tint: Color) -> Node3D:
	var st := InnMesh.builder()
	var cloak := Color("#5878b8").lerp(tint, 0.2)
	InnMesh.add_cone(st, Vector3(0, 0.0, 0), 0.34, 0.72, cloak, 8)
	InnMesh.add_cyl(st, Vector3(0, 0.78, 0), 0.17, 0.24, Color("#f0c9a0"), 8)
	InnMesh.add_box(st, Vector3(0, 0.94, 0), Vector3(0.34, 0.18, 0.34), cloak)
	InnMesh.add_box(st, Vector3(-0.12, 0.06, 0), Vector3(0.12, 0.14, 0.18), Color("#4a3726"))
	InnMesh.add_box(st, Vector3(0.12, 0.06, 0), Vector3(0.12, 0.14, 0.18), Color("#4a3726"))
	var node := Node3D.new()
	node.name = "Model"
	var mi := InnMesh.mesh_flat(InnMesh.finish(st), "FallbackBody")
	node.add_child(mi)
	return node


# ---------------------------------------------------------------- 原创配件（T-008）

static func _dress(root: Node3D, kind: String) -> void:
	var skel := _find_skeleton(root)
	if skel == null:
		return
	match kind:
		"player":
			_attach(skel, "head", _hat_mesh(), Vector3(0, 0.82, 0.04), Vector3.ZERO, 1.0)
			_attach(skel, "spine", _apron_mesh(), Vector3(0, -0.1, 0.23), Vector3.ZERO, 1.0)
			_attach(skel, "hips", _satchel_mesh(), Vector3(0.2, 0.0, -0.02), Vector3.ZERO, 1.0)
			_attach(skel, "hand.l", _bow_mesh(), Vector3(0.02, 0.02, 0.02), Vector3(0.0, 0.95, 0.18), 1.0)
		"knight":
			_attach(skel, "hand.l", _mug_mesh(), Vector3(0, 0.02, 0.03), Vector3.ZERO, 1.0)
			_attach(skel, "hips", _sash_mesh(Color("#c8564a")), Vector3(0, 0.05, 0.0), Vector3.ZERO, 1.0)
		"mage":
			_attach(skel, "hand.l", _ledger_mesh(), Vector3(0, 0.02, 0.05), Vector3(0, 0, -0.2), 1.0)
			_attach(skel, "hips", _sash_mesh(Color("#7d6bb0")), Vector3(0, 0.05, 0.0), Vector3.ZERO, 1.0)
		"bard":
			_attach(skel, "chest", _lute_mesh(), Vector3(0.26, -0.02, 0.2), Vector3(0.15, 0.7, -0.35), 1.0)
			_attach(skel, "hips", _sash_mesh(Color("#5f9a6a")), Vector3(0, 0.05, 0.0), Vector3.ZERO, 1.0)


static func _find_skeleton(root: Node) -> Skeleton3D:
	var found := root.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return null
	return found[0] as Skeleton3D


static func _attach(skel: Skeleton3D, bone: String, mesh: Mesh, pos: Vector3, rot: Vector3, s: float) -> void:
	if skel.find_bone(bone) < 0:
		return
	var att := BoneAttachment3D.new()
	att.bone_name = bone
	skel.add_child(att)
	# BoneAttachment3D 的 transform 由骨骼驱动，偏移必须放在子节点上
	var pivot := Node3D.new()
	pivot.name = "Offset"
	pivot.position = pos
	pivot.rotation = rot
	pivot.scale = Vector3.ONE * s
	att.add_child(pivot)
	var mi := InnMesh.mesh_flat(mesh, "Accessory")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(mi)


static func _hat_mesh() -> ArrayMesh:
	var st := InnMesh.builder()
	# 草帽：宽檐 + 帽冠 + 帽带（剪影件）
	InnMesh.add_cyl(st, Vector3(0, 0.012, 0), 0.52, 0.035, Color("#d9b76a"), 16, 7)
	InnMesh.add_cyl(st, Vector3(0, 0.19, 0), 0.26, 0.3, Color("#e0c07a"), 14, 7)
	InnMesh.add_cyl(st, Vector3(0, 0.075, 0), 0.275, 0.06, Color("#8a5a35"), 14, 1)
	InnMesh.add_disc(st, Vector3(0, 0.035, 0), 0.16, Color("#b98a5a"), 10, 7)
	return InnMesh.finish(st)


static func _apron_mesh() -> ArrayMesh:
	var st := InnMesh.builder()
	# 围裙：外扩下摆 + 腰带 + 两条肩带 + 深色滚边
	InnMesh.add_box(st, Vector3(0, -0.14, 0.02), Vector3(0.44, 0.46, 0.035), Color("#d8c39a"), 7)
	InnMesh.add_box(st, Vector3(0, 0.1, 0.02), Vector3(0.46, 0.065, 0.05), Color("#6b4526"), 1)
	for x in [-0.14, 0.14]:
		InnMesh.add_box(st, Vector3(x, 0.28, 0.01), Vector3(0.045, 0.34, 0.025), Color("#b98a5a"), 7)
	InnMesh.add_box(st, Vector3(0, -0.32, 0.02), Vector3(0.46, 0.045, 0.045), Color("#a8563c"), 7)
	return InnMesh.finish(st)


static func _satchel_mesh() -> ArrayMesh:
	var st := InnMesh.builder()
	InnMesh.add_box(st, Vector3(0, 0, 0), Vector3(0.18, 0.2, 0.1), Color("#7a4b2a"), 1)
	InnMesh.add_box(st, Vector3(0, 0.11, 0), Vector3(0.19, 0.04, 0.11), Color("#5b3d27"), 1)
	InnMesh.add_box(st, Vector3(0, 0.26, -0.02), Vector3(0.045, 0.34, 0.03), Color("#9a7448"), 7)
	return InnMesh.finish(st)


static func _bow_mesh() -> ArrayMesh:
	var st := InnMesh.builder()
	# 弓：背后一条弧 + 弦（原创几何，非参考资产）
	var pts: Array[Vector3] = []
	var radius := 0.34
	for i in 9:
		var a := deg_to_rad(-62.0 + 124.0 * float(i) / 8.0)
		pts.append(Vector3(sin(a) * radius, cos(a) * radius - 0.05, 0.0))
	for i in pts.size() - 1:
		var p := pts[i]
		var q := pts[i + 1]
		var side := Vector3(0.045, 0, 0.022)
		InnMesh.add_quad(st, p - side, q - side, q + side, p + side, Color("#6b4526"), 1)
		InnMesh.add_quad(st, p - side * 0.45, q - side * 0.45, q + side * 0.45, p + side * 0.45, Color("#8a5f36"), 1)
	InnMesh.add_box(st, Vector3(0, (pts[0].y + pts[-1].y) * 0.5, 0.0), Vector3(0.02, absf(pts[0].y - pts[-1].y), 0.012), Color("#efe3c4"), 7)
	InnMesh.add_box(st, Vector3(0, 0.02, 0.0), Vector3(0.1, 0.2, 0.06), Color("#5b3d27"), 1)
	return InnMesh.finish(st)


static func _sash_mesh(color: Color) -> ArrayMesh:
	var st := InnMesh.builder()
	InnMesh.add_box(st, Vector3(0, 0, 0), Vector3(0.46, 0.075, 0.34), color, 7)
	InnMesh.add_box(st, Vector3(0.16, -0.13, 0.18), Vector3(0.16, 0.24, 0.05), color.darkened(0.08), 7)
	return InnMesh.finish(st)


static func _mug_mesh() -> ArrayMesh:
	var st := InnMesh.builder()
	InnMesh.add_cyl(st, Vector3(0, 0.05, 0), 0.055, 0.1, Color("#e8dcc0"), 8, 7)
	InnMesh.add_cyl(st, Vector3(0, 0.095, 0), 0.05, 0.02, Color("#8a5a35"), 8, 1)
	InnMesh.add_box(st, Vector3(0.07, 0.05, 0), Vector3(0.025, 0.07, 0.02), Color("#e8dcc0"), 7)
	return InnMesh.finish(st)


static func _ledger_mesh() -> ArrayMesh:
	var st := InnMesh.builder()
	InnMesh.add_box(st, Vector3(0, 0.02, 0), Vector3(0.2, 0.05, 0.15), Color("#7b3423"), 7)
	InnMesh.add_box(st, Vector3(0, 0.05, 0), Vector3(0.185, 0.015, 0.135), Color("#efe3c4"), 7)
	InnMesh.add_box(st, Vector3(-0.095, 0.02, 0), Vector3(0.02, 0.06, 0.15), Color("#5b3d27"), 1)
	return InnMesh.finish(st)


static func _lute_mesh() -> ArrayMesh:
	var st := InnMesh.builder()
	InnMesh.add_cyl(st, Vector3(0, 0.0, 0), 0.17, 0.07, Color("#b07a4c"), 10, 1)
	InnMesh.add_cyl(st, Vector3(0, -0.04, 0), 0.075, 0.06, Color("#8a5a35"), 8, 1)
	InnMesh.add_box(st, Vector3(0, 0.26, 0), Vector3(0.045, 0.4, 0.04), Color("#5b3d27"), 1)
	InnMesh.add_box(st, Vector3(0, 0.46, 0), Vector3(0.09, 0.08, 0.05), Color("#6b4526"), 1)
	for x in [-0.012, 0.012]:
		InnMesh.add_box(st, Vector3(x, 0.2, 0.03), Vector3(0.006, 0.5, 0.004), Color("#efe3c4"), 7)
	return InnMesh.finish(st)


# ---------------------------------------------------------------- 动画

static func find_anim(ap: AnimationPlayer, wanted: String) -> String:
	if ap == null:
		return ""
	for name in ap.get_animation_list():
		if String(name) == wanted:
			return String(name)
	return ""


static func play(ap: AnimationPlayer, wanted: String, speed := 1.0, one_shot := false) -> bool:
	var found := find_anim(ap, wanted)
	if found == "":
		return false
	var anim := ap.get_animation(found)
	if anim != null:
		anim.loop_mode = Animation.LOOP_NONE if one_shot else Animation.LOOP_LINEAR
	ap.play(found, 0.12)
	ap.speed_scale = speed
	return true


static func find_animation_player(root: Node) -> AnimationPlayer:
	return root.find_child("AnimationPlayer", true, false) as AnimationPlayer
