extends RefCounted
# 体素批次：同材质、同网格的方块合并进一个 MultiMesh —— 一个批次 = 一次 draw call。
# 只保存 Transform3D 与实例色，不创建逐方块 Node，这是本 demo 的性能地基。

var mat: Material
var casts_shadow := true

var _transforms: Array[Transform3D] = []
var _colors: Array[Color] = []
var _mesh: BoxMesh


func _init(material: Material, shadows := true) -> void:
	mat = material
	casts_shadow = shadows
	_mesh = BoxMesh.new()
	_mesh.size = Vector3.ONE


func add(center: Vector3, size: Vector3, color: Color, yaw := 0.0) -> void:
	var basis := Basis(Vector3.UP, yaw).scaled(size)
	_transforms.append(Transform3D(basis, center))
	_colors.append(color)


func add_basis(center: Vector3, basis: Basis, color: Color) -> void:
	_transforms.append(Transform3D(basis, center))
	_colors.append(color)


func count() -> int:
	return _transforms.size()


func build(parent: Node3D, node_name: String) -> MultiMeshInstance3D:
	if _transforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _mesh
	mm.instance_count = _transforms.size()
	for i in _transforms.size():
		mm.set_instance_transform(i, _transforms[i])
		mm.set_instance_color(i, _colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	if casts_shadow:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	else:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi
