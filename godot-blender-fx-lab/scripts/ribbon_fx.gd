extends Node3D

# Ribbon streamer comparison:
#   Blender mode: ribbon.glb with a 6-bone Flutter action.
#   Procedural mode: runtime band with the same profile, waved in the shader.

var blender_root: Node3D
var proc_root: Node3D
var _materials: Array[ShaderMaterial] = []
var _mode := 0
var _tint := Color(1, 1, 1)
var _params := {
	"brightness": 1.0,
	"uv": 1.0,
	"opacity": 0.9,
	"dissolve": 0.0,
}


func _ready() -> void:
	scale = Vector3(0.75, 0.75, 0.75)
	rotation = Vector3(0.12, 0.0, 1.35)
	blender_root = Node3D.new()
	blender_root.name = "BlenderRibbon"
	add_child(blender_root)
	proc_root = Node3D.new()
	proc_root.name = "ProceduralRibbon"
	proc_root.visible = false
	add_child(proc_root)
	_build_blender()
	_build_procedural()
	_apply()


func _build_blender() -> void:
	var packed := load("res://assets/fx/ribbon.glb") as PackedScene
	if packed == null:
		push_error("missing ribbon GLB")
		return
	var inst := packed.instantiate() as Node3D
	blender_root.add_child(inst)
	var mat := _make_material(0)
	_materials.append(mat)
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_override = mat
	var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null:
		var names := ap.get_animation_list()
		if names.size() > 0:
			var anim := ap.get_animation(names[0])
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR
			ap.play(names[0])
			ap.speed_scale = 0.9
			ap.seek(0.7, true)


func _build_procedural() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "ProcRibbonMesh"
	mi.mesh = FxProcMeshes.make_ribbon()
	var mat := _make_material(1)
	_materials.append(mat)
	mi.material_override = mat
	proc_root.add_child(mi)


func _make_material(mode: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ribbon.gdshader")
	mat.set_shader_parameter("u_mode", float(mode))
	mat.render_priority = 2
	return mat


func set_mode(mode: int) -> void:
	_mode = mode
	blender_root.visible = mode == 0
	proc_root.visible = mode == 1


func set_tint(color: Color) -> void:
	_tint = color
	_apply()


func set_float_params(params: Dictionary) -> void:
	for key in params:
		_params[key] = params[key]
	_apply()


func _apply() -> void:
	for mat in _materials:
		mat.set_shader_parameter("u_tint", Color(
			lerpf(1.0, _tint.r, 0.45),
			lerpf(1.0, _tint.g, 0.45),
			lerpf(1.0, _tint.b, 0.45), 1.0))
		mat.set_shader_parameter("u_brightness", float(_params["brightness"]))
		mat.set_shader_parameter("u_uv_speed", float(_params["uv"]))
		mat.set_shader_parameter("u_opacity", float(_params["opacity"]))
		mat.set_shader_parameter("u_dissolve", float(_params["dissolve"]))


func get_mode() -> int:
	return _mode
