class_name TownBatch
extends RefCounted

## 把大量低模零件按「分组 × 材质」合批成一个 ArrayMesh：
## - static / foliage 组额外生成一份反向外壳墨线网格
## - 静态场景约 30 个 draw call，而不是 400+ 个 MeshInstance
## 所有变换在合批时烘焙进顶点，合批后不再单独移动（动态物体不入批）。

const OUTLINED_GROUPS := ["static", "foliage"]

var _surfaces: Dictionary = {}   # "group|mat" -> SurfaceTool
var _order: Array[String] = []
var _groups: Dictionary = {}     # group -> Array[String] mat keys


func add(mesh: Mesh, xform: Transform3D, mat_key: String, group: String = "static") -> void:
	if mesh == null:
		return
	var key := group + "|" + mat_key
	var st: SurfaceTool
	if _surfaces.has(key):
		st = _surfaces[key]
	else:
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surfaces[key] = st
		_order.append(key)
		if not _groups.has(group):
			_groups[group] = []
		_groups[group].append(mat_key)
	for s in mesh.get_surface_count():
		st.append_from(mesh, s, xform)


func commit(parent: Node3D, mats: Dictionary, outline_mat: ShaderMaterial) -> int:
	var made := 0
	var outline_tools: Dictionary = {}

	for key in _order:
		var parts := key.split("|")
		var group := parts[0]
		var mat_key := parts[1]
		var st: SurfaceTool = _surfaces[key]
		var mesh := st.commit()
		var mi := MeshInstance3D.new()
		mi.name = "batch_%s_%s" % [group, mat_key]
		mi.mesh = mesh
		mi.material_override = mats[mat_key]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
			if group == "static" or group == "foliage" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		made += 1

		if group in OUTLINED_GROUPS:
			if not outline_tools.has(group):
				var ost := SurfaceTool.new()
				ost.begin(Mesh.PRIMITIVE_TRIANGLES)
				outline_tools[group] = ost
			var tool: SurfaceTool = outline_tools[group]
			tool.append_from(mesh, 0, Transform3D.IDENTITY)

	for group in outline_tools:
		var ost: SurfaceTool = outline_tools[group]
		var omesh := ost.commit()
		var omi := MeshInstance3D.new()
		omi.name = "outline_" + group
		omi.mesh = omesh
		var omat := outline_mat.duplicate() as ShaderMaterial
		if group == "foliage":
			omat.set_shader_parameter("sway_amount", 0.075)
			omat.set_shader_parameter("sway_speed", 1.0)
		omi.material_override = omat
		omi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(omi)
		made += 1

	return made
