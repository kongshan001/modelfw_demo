extends MeshInstance3D

# Runtime sword-tip trail. The ribbon profile is authored procedurally, while
# the Blender ribbon GLB is used as the character streamer (see ribbon_fx.gd).
# UV.x = 0 at the tip, 1 at the oldest sample; UV.y across the width.

var tip: Node3D
var trail_seconds := 0.30
var width := 0.12
var min_step := 0.012
var sample_count := 0

var _samples: Array[Dictionary] = []
var _now := 0.0
var _material: ShaderMaterial
var _tint := Color(1, 1, 1)
var _params := {
	"brightness": 1.0,
	"uv": 1.0,
	"opacity": 0.95,
	"dissolve": 0.0,
}
var _enabled := true


func _ready() -> void:
	top_level = false
	_material = ShaderMaterial.new()
	_material.shader = load("res://shaders/sword_trail.gdshader")
	_material.render_priority = 3
	material_override = _material
	_apply()


func set_tip(node: Node3D) -> void:
	tip = node


func set_trail_length(seconds: float) -> void:
	trail_seconds = clampf(seconds, 0.08, 0.8)


func set_enabled(value: bool) -> void:
	_enabled = value
	if not value:
		_samples.clear()
		mesh = null


func set_tint(color: Color) -> void:
	_tint = color
	_apply()


func set_float_params(params: Dictionary) -> void:
	for key in params:
		_params[key] = params[key]
	_apply()


func _apply() -> void:
	if _material == null:
		return
	_material.set_shader_parameter("u_tint", Color(
		lerpf(1.0, _tint.r, 0.35),
		lerpf(1.0, _tint.g, 0.35),
		lerpf(1.0, _tint.b, 0.35), 1.0))
	_material.set_shader_parameter("u_brightness", float(_params["brightness"]))
	_material.set_shader_parameter("u_uv_speed", float(_params["uv"]))
	_material.set_shader_parameter("u_opacity", float(_params["opacity"]))
	_material.set_shader_parameter("u_dissolve", float(_params["dissolve"]))


func _process(delta: float) -> void:
	if not _enabled or tip == null:
		return
	_now += delta
	var p := tip.global_position
	var add := false
	if _samples.is_empty():
		add = true
	else:
		var last: Dictionary = _samples[_samples.size() - 1]
		if p.distance_to(last["pos"]) > min_step:
			add = true
	if add:
		_samples.append({"pos": p, "t": _now})
	while not _samples.is_empty():
		var first: Dictionary = _samples[0]
		if _now - float(first["t"]) > trail_seconds:
			_samples.pop_front()
		else:
			break
	sample_count = _samples.size()
	if _samples.size() < 2:
		mesh = null
		return
	_rebuild_mesh()


func _rebuild_mesh() -> void:
	var n := _samples.size()
	var cam := get_viewport().get_camera_3d()
	var cam_pos := Vector3(0, 3.2, 8.0)
	if cam != null:
		cam_pos = cam.global_position
	var verts: Array = []
	var uvs: Array = []
	var idx: Array = []
	for i in n:
		var p: Vector3 = _samples[i]["pos"]
		var a: Vector3 = _samples[maxi(i - 1, 0)]["pos"]
		var b: Vector3 = _samples[mini(i + 1, n - 1)]["pos"]
		var tangent := (b - a)
		if tangent.length_squared() < 0.000001:
			tangent = Vector3.FORWARD
		tangent = tangent.normalized()
		var view_dir := (cam_pos - p).normalized()
		var side := tangent.cross(view_dir)
		if side.length_squared() < 0.001:
			side = tangent.cross(Vector3.UP)
		side = side.normalized()
		var u := float(i) / float(n - 1)
		var w := width * pow(1.0 - u, 0.65)
		verts.append(p - side * w * 0.5)
		verts.append(p + side * w * 0.5)
		uvs.append(Vector2(u, 0.0))
		uvs.append(Vector2(u, 1.0))
	for i in n - 1:
		var a := i * 2
		var b := a + 1
		var c := (i + 1) * 2
		var d := c + 1
		idx.append_array([a, b, d, a, d, c])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in verts.size():
		st.set_uv(uvs[i])
		st.add_vertex(verts[i])
	for i in idx:
		st.add_index(int(i))
	st.generate_normals()
	mesh = st.commit()
