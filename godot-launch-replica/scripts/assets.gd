extends RefCounted
class_name InnAssets
## 角色/植被 GLB 载入（CC0 / CC-BY，见 CREDITS.md）+ unshaded 材质改写 + 程序化回退。
## GL Compatibility 下本机直射光对 PBR 材质不可靠，因此统一改为 unshaded 保留贴图/底色。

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
	"arrow", "quiver", "axe", "spear", "hammer", "pickaxe", "hoe", "torch",
	"basket", "potion", "bottle", "mug", "plate", "pan", "pot",
]

static var _scenes := {}
static var _mat_cache := {}
static var _font: SystemFont


static func ui_font() -> SystemFont:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray([
			"PingFang SC", "Hiragino Sans GB", "Heiti SC", "Songti SC",
			"Microsoft YaHei", "Noto Sans CJK SC", "Source Han Sans SC", "sans-serif",
		])
		_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return _font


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
		root.scale = Vector3.ONE * 0.72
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
			InnMesh.add_cyl(st, Vector3(0, 1.0, 0), 0.25, 2.0, Color("#7a5230"))
			InnMesh.add_cone(st, Vector3(0, 1.6, 0), 1.4, 2.2, Color("#6f9a4d"))
		elif kind == "rock":
			InnMesh.add_box(st, Vector3(0, 0.3, 0), Vector3(1.2, 0.6, 1.0), Color("#9a9a92"))
		else:
			InnMesh.add_cone(st, Vector3.ZERO, 0.8, 1.2, Color("#6f9a4d"))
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
			mi.set_surface_override_material(i, _flat_like(tex, col, tint))
	if hide_props:
		_merge_skinned_body(root)


static func _merge_skinned_body(root: Node3D) -> void:
	## 把 KayKit 角色的多个身体网格合并成 1 个蒙皮主网格（另有少量独立小件）：减少蒙皮 Mesh 数与绘制批次。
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
	mat.albedo_color = Color(col.r * tint.r, col.g * tint.g, col.b * tint.b, col.a)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_mat_cache[key] = mat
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
	var mi := InnMesh.mesh_node(InnMesh.finish(st), "FallbackBody")
	node.add_child(mi)
	return node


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
