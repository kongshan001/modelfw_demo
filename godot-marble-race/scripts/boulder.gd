class_name TrackBoulder
extends AnimatableBody3D

# 横向摆动的滚石障碍：AnimatableBody3D + 球碰撞；AI 会按预测车道提前避让。
# 视觉为原创低模多面体，顶点色已烘焙假光。

const RADIUS := 0.68
const COL_ROCK := Color("7b5f68")
const COL_ROCK_DARK := Color("4f3b48")
const COL_ROCK_LIGHT := Color("a58383")
const FAKE_SUN := Vector3(-0.48, 0.62, 0.62)

var track: RaceTrack
var base_s := 0.0
var base_lane := 0.0
var amplitude := 2.0
var speed := 0.7
var phase := 0.0
var direction := 1.0
var current_u := 0.0
var velocity_u := 0.0
var _t := 0.0
var _prev_u := 0.0
var _visual: MeshInstance3D

func setup(track_ref: RaceTrack, def: Dictionary) -> void:
	track = track_ref
	base_s = float(def["s"])
	base_lane = float(def["lane"])
	amplitude = float(def["amp"])
	speed = float(def["speed"])
	phase = float(def["phase"])
	direction = float(def["dir"])
	name = "Boulder_%d" % int(base_s)
	collision_layer = 4
	collision_mask = 2
	sync_to_physics = true
	var shape := SphereShape3D.new()
	shape.radius = RADIUS
	var col := CollisionShape3D.new()
	col.shape = shape
	add_child(col)
	add_to_group("boulders")
	current_u = clampf(base_lane + direction * amplitude * sin(phase), -RaceTrack.HALF_W + 1.2, RaceTrack.HALF_W - 1.2)
	_prev_u = current_u
	_update_transform(0.0)
	_build_visual()

func _bake(n: Vector3, c: Color) -> Color:
	var sun := clampf(n.normalized().dot(FAKE_SUN.normalized()), 0.0, 1.0)
	return c * (0.48 + 0.60 * sun)

func _build_visual() -> void:
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var top := Vector3(0.0, 1.0, 0.0)
	var bottom := Vector3(0.0, -0.92, 0.0)
	var ring: Array[Vector3] = []
	for i in 7:
		var a := TAU * float(i) / 7.0
		ring.append(Vector3(cos(a) * 0.88, 0.06 + 0.18 * sin(float(i) * 2.1), sin(a) * 0.88))
	for i in 7:
		var p0: Vector3 = ring[i]
		var p1: Vector3 = ring[(i + 1) % 7]
		_append_face(verts, colors, indices, p0, top, p1, COL_ROCK_LIGHT)
		_append_face(verts, colors, indices, p0, p1, bottom, COL_ROCK_DARK)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mat)
	_visual = MeshInstance3D.new()
	_visual.name = "Rock"
	_visual.mesh = mesh
	_visual.scale = Vector3(1.25, 1.25, 1.25)
	_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_visual)

func _append_face(verts: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array,
		a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 0.000001:
		n = Vector3.UP
	var shaded := _bake(n.normalized(), color)
	var base := verts.size()
	for p in [a, b, c]:
		verts.append(p)
		colors.append(shaded)
	indices.append(base)
	indices.append(base + 1)
	indices.append(base + 2)

func _physics_process(delta: float) -> void:
	_t += delta
	_update_transform(delta)

func reset_time() -> void:
	_t = 0.0
	velocity_u = 0.0
	current_u = clampf(base_lane + direction * amplitude * sin(phase), -RaceTrack.HALF_W + 1.2, RaceTrack.HALF_W - 1.2)
	_prev_u = current_u
	_update_transform(0.0)

func _update_transform(delta: float) -> void:
	if track == null:
		return
	_prev_u = current_u
	current_u = clampf(
		base_lane + direction * amplitude * sin(_t * speed * 1.75 + phase),
		-RaceTrack.HALF_W + 1.2, RaceTrack.HALF_W - 1.2
	)
	if delta > 0.0001:
		velocity_u = (current_u - _prev_u) / delta
	var frame := track.frame_at(base_s)
	var tangent: Vector3 = frame["tangent"]
	var up: Vector3 = frame["up"]
	var pos := track.point_at(base_s, current_u, RADIUS + 0.03)
	var spin := Basis(up, _t * 1.15)
	var basis := spin * Basis.looking_at(tangent, up)
	global_transform = Transform3D(basis, pos)
	reset_physics_interpolation()
	if _visual != null:
		_visual.rotation.y += delta * 0.4

func get_state() -> Dictionary:
	return {
		"s": base_s, "u": current_u, "vel": velocity_u,
		"radius": RADIUS, "amp": amplitude,
	}
