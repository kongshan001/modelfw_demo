class_name Creatures
extends Node3D
# 水下生物：3 群鱼（MultiMesh，随礁盘环游）+ 2 条鳐（蓝洞与右后礁区）+ 少量海星（静态，在 diorama props 中）。
# 顶点动画（鱼尾摆动 / 鳐翼扇动）在 creature.gdshader 中按实例平移做相位偏移。

var fish_total := 0
var fish_schools: Array[Dictionary] = []
var ray_list: Array[Dictionary] = []
var fish_material: ShaderMaterial
var ray_material: ShaderMaterial
var ray_mesh: ArrayMesh
var _rng := RandomNumberGenerator.new()

func build(fish_mat: ShaderMaterial, ray_mat: ShaderMaterial) -> void:
	fish_material = fish_mat
	ray_material = ray_mat
	_rng.seed = 77231
	# 鱼群：绕 3 座礁盘环游（黄 / 珊瑚橙 / 青蓝）
	var schools := [
		{"center": Vector2(0.95, -1.25), "radius": 0.58, "count": 16, "color": 0xFFD23F, "depth": 1.13, "speed": 0.55},
		{"center": Vector2(-0.35, 1.40), "radius": 0.62, "count": 16, "color": 0xFF8A4C, "depth": 1.14, "speed": -0.48},
		{"center": Vector2(-1.75, 0.55), "radius": 0.56, "count": 14, "color": 0x4CE0FF, "depth": 1.15, "speed": 0.60},
	]
	for s in schools:
		var col := Pal.lin(int(s["color"]))
		var mesh := _build_fish_mesh(col)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = int(s["count"])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "FishSchool_%d" % fish_schools.size()
		mmi.multimesh = mm
		mmi.material_override = fish_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		var data := {
			"center": s["center"], "radius": float(s["radius"]), "count": int(s["count"]),
			"depth": float(s["depth"]), "speed": float(s["speed"]),
			"mm": mm, "mmi": mmi, "rng": [], "scale": [], "phase": [], "rf": [], "yoff": [],
		}
		for i in int(s["count"]):
			(data["phase"] as Array).append(float(i) / float(s["count"]) * TAU + _rng.randf_range(-0.1, 0.1))
			(data["rf"] as Array).append(_rng.randf_range(0.60, 1.06))
			(data["yoff"] as Array).append(_rng.randf_range(-0.022, 0.022))
			(data["scale"] as Array).append(_rng.randf_range(0.95, 1.35))
		fish_schools.append(data)
		fish_total += int(s["count"])
	# 鳐鱼
	ray_mesh = _build_ray_mesh()
	var ray_defs := [
		{"center": Vector2(1.90, 1.90), "radius": 0.30, "speed": 0.55, "y": 1.06, "phase": 0.0, "scale": 0.88},
		{"center": Vector2(2.02, -1.50), "radius": 0.34, "speed": -0.45, "y": 1.12, "phase": 1.3, "scale": 0.68},
	]
	for rd in ray_defs:
		var mi := MeshInstance3D.new()
		mi.name = "Ray_%d" % ray_list.size()
		mi.mesh = ray_mesh
		mi.material_override = ray_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		ray_list.append({"node": mi, "center": rd["center"], "radius": float(rd["radius"]), "speed": float(rd["speed"]),
			"y": float(rd["y"]), "phase": float(rd["phase"]), "scale": float(rd["scale"])})
	update(0.0)

func _build_fish_mesh(col: Color) -> ArrayMesh:
	var b := MeshBuilder.new()
	var belly := col.lerp(Pal.lin(0xFFFFFF), 0.35)
	var tailc := col.darkened(0.12)
	var n := Vector3(0.0, 1.0, 0.0)
	var nose := Vector3(0.092, 0.0, 0.0)
	var top := Vector3(0.012, 0.042, 0.0)
	var bot := Vector3(0.012, -0.042, 0.0)
	var left := Vector3(0.0, 0.0, 0.029)
	var right := Vector3(0.0, 0.0, -0.029)
	var tb := Vector3(-0.048, 0.0, 0.0)
	var tt := Vector3(-0.105, 0.038, 0.0)
	var tbb := Vector3(-0.105, -0.038, 0.0)
	# 前身四棱锥（外法线）
	b.add_tri_n(nose, top, left, (top - nose).cross(left - nose).normalized(), col)
	b.add_tri_n(nose, left, bot, (left - nose).cross(bot - nose).normalized(), belly)
	b.add_tri_n(nose, bot, right, (bot - nose).cross(right - nose).normalized(), belly)
	b.add_tri_n(nose, right, top, (right - nose).cross(top - nose).normalized(), col)
	# 后身收向尾柄
	b.add_tri_n(top, tb, left, (tb - top).cross(left - top).normalized(), col)
	b.add_tri_n(left, tb, bot, (tb - left).cross(bot - left).normalized(), belly)
	b.add_tri_n(bot, tb, right, (tb - bot).cross(right - bot).normalized(), belly)
	b.add_tri_n(right, tb, top, (tb - right).cross(top - right).normalized(), col)
	# 尾鳍（薄片，法线 +Y）
	b.add_tri_n(tb, tt, tbb, n, tailc)
	return b.commit("fish_mesh")

func _build_ray_mesh() -> ArrayMesh:
	var b := MeshBuilder.new()
	var body := Pal.lin(0x2F6B9E)
	var mid := Pal.lin(0x3E86B8)
	var accent := Pal.lin(0x9FD6EE)
	var up := Vector3(0.0, 1.0, 0.0)
	var nose := Vector3(0.28, 0.0, 0.0)
	var left := Vector3(0.02, 0.0, 0.30)
	var right := Vector3(0.02, 0.0, -0.30)
	var tail := Vector3(-0.24, 0.0, 0.0)
	var center := Vector3(0.0, 0.035, 0.0)
	var tailfin := Vector3(-0.44, 0.0, 0.0)
	b.add_tri_n(nose, center, left, up, body)
	b.add_tri_n(left, center, tail, up, mid)
	b.add_tri_n(tail, center, right, up, mid)
	b.add_tri_n(right, center, nose, up, body)
	b.add_tri_n(tail, tailfin, tail + Vector3(0, 0, 0.02), up, accent)
	b.add_tri_n(tail, tail + Vector3(0, 0, -0.02), tailfin, up, accent)
	return b.commit("ray_mesh")

func _orbit_basis(heading: Vector3, sc: float) -> Basis:
	var f := heading.normalized()
	var z := f.cross(Vector3.UP)
	if z.length() < 0.001:
		z = Vector3.FORWARD
	z = z.normalized()
	var y := z.cross(f).normalized()
	var b := Basis(f, y, z)
	return b.scaled(Vector3(sc, sc, sc))

func update(t: float) -> void:
	for s in fish_schools:
		var mm: MultiMesh = s["mm"]
		var center: Vector2 = s["center"]
		var speed: float = s["speed"]
		var count: int = s["count"]
		var radius: float = s["radius"]
		var depth: float = s["depth"]
		for i in count:
			var ang: float = float(s["phase"][i]) + t * speed
			var r: float = radius * float(s["rf"][i])
			var x: float = center.x + cos(ang) * r
			var z: float = center.y + sin(ang) * r
			var y: float = depth + float(s["yoff"][i]) + 0.016 * sin(t * 1.4 + float(i) * 1.7)
			var dir := Vector3(-sin(ang), 0.0, cos(ang)) * signf(speed)
			var tr := Transform3D(_orbit_basis(dir, float(s["scale"][i])), Vector3(x, y, z))
			mm.set_instance_transform(i, tr)
	for rd in ray_list:
		var mi: MeshInstance3D = rd["node"]
		var c: Vector2 = rd["center"]
		var ang: float = float(rd["phase"]) + t * float(rd["speed"])
		var r: float = rd["radius"]
		var pos := Vector3(c.x + cos(ang) * r, float(rd["y"]) + 0.015 * sin(t * 1.1 + ang), c.y + sin(ang) * r)
		var dir := Vector3(-sin(ang), 0.0, cos(ang)) * signf(float(rd["speed"]))
		var tr := Transform3D(_orbit_basis(dir, float(rd["scale"])), pos)
		mi.transform = tr
