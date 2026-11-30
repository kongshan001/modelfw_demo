class_name TownBuildings
extends RefCounted

## 钟楼与 8 栋彩色屋顶房屋（原创布局/造型）。
## 房屋前脸朝广场；山墙面向广场，木构架 + 花箱 + 烟囱 + 部分店铺雨棚。

const DEG := PI / 180.0

var clock_face_root: Node3D
var smoke_sources: Array[Vector3] = []

const HOUSES := [
	{"pos": Vector3(-9.2, 0, 4.2), "w": 5.0, "d": 4.4, "wh": 5.0, "rise": 2.2, "ridge": "z",
		"wall": "wall_cream", "roof": "roof_orange", "door_x": -0.9, "shop": true, "chimney": true, "smoke": true, "flowers": true},
	{"pos": Vector3(-7.6, 0, -6.8), "w": 5.2, "d": 4.6, "wh": 5.3, "rise": 2.3, "ridge": "z",
		"wall": "wall_peach", "roof": "roof_red", "door_x": 0.8, "shop": false, "chimney": true, "smoke": true, "flowers": true},
	{"pos": Vector3(6.8, 0, -12.0), "w": 4.6, "d": 4.2, "wh": 3.7, "rise": 1.9, "ridge": "x",
		"wall": "wall_sage", "roof": "roof_teal", "door_x": 0.0, "shop": false, "chimney": false, "smoke": false, "flowers": true},
	{"pos": Vector3(14.2, 0, -4.2), "w": 5.4, "d": 4.6, "wh": 5.4, "rise": 2.4, "ridge": "z",
		"wall": "wall_cream2", "roof": "roof_blue", "door_x": -0.8, "shop": false, "chimney": true, "smoke": true, "flowers": true},
	{"pos": Vector3(14.6, 0, 6.0), "w": 5.2, "d": 4.5, "wh": 5.1, "rise": 2.2, "ridge": "x",
		"wall": "wall_cream", "roof": "roof_rose", "door_x": 0.6, "shop": false, "chimney": true, "smoke": false, "flowers": true},
	{"pos": Vector3(9.4, 0, 12.6), "w": 4.8, "d": 4.2, "wh": 3.8, "rise": 2.0, "ridge": "z",
		"wall": "wall_cream2", "roof": "roof_mustard", "door_x": 0.0, "shop": false, "chimney": false, "smoke": false, "flowers": true},
	{"pos": Vector3(-1.2, 0, 16.2), "w": 4.5, "d": 4.0, "wh": 3.7, "rise": 1.9, "ridge": "z",
		"wall": "wall_peach", "roof": "roof_plum", "door_x": 0.4, "shop": false, "chimney": true, "smoke": true, "flowers": true},
	{"pos": Vector3(-16.2, 0, 9.8), "w": 4.4, "d": 4.0, "wh": 4.0, "rise": 1.9, "ridge": "z",
		"wall": "wall_cream", "roof": "roof_teal", "door_x": 0.0, "shop": false, "chimney": false, "smoke": false, "flowers": true},
]


func build_all(host: Node3D, kit: TownKit, tower_pos: Vector3, clock_hand_data: Array) -> void:
	_build_tower(kit, tower_pos)
	var i := 0
	for spec in HOUSES:
		_build_house(kit, spec, i)
		i += 1


# ------------------------------------------------------------------ tower
func _build_tower(kit: TownKit, pos: Vector3) -> void:
	var xf := Transform3D(Basis.IDENTITY, pos)
	# 石基与三级台阶
	kit.box(xf, Vector3(0, 0.55, 0), Vector3(5.4, 1.1, 5.4), "stone", "static")
	kit.box(xf, Vector3(0, 0.12, 3.35), Vector3(3.0, 0.24, 1.0), "stone_light", "static")
	kit.box(xf, Vector3(0, 0.28, 3.1), Vector3(2.6, 0.24, 0.9), "stone_light", "static")
	# 主塔身
	kit.box(xf, Vector3(0, 5.9, 0), Vector3(3.8, 9.6, 3.8), "wall_cream", "static")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			kit.box(xf, Vector3(sx * 1.8, 5.9, sz * 1.8), Vector3(0.28, 9.6, 0.28), "wood", "static")
	for y in [1.18, 3.9, 6.8, 10.35]:
		kit.box(xf, Vector3(0, y, 0), Vector3(3.94, 0.22, 3.94), "wood", "static")
	# 门洞 + 拱顶
	kit.box(xf, Vector3(0, 2.75, 1.93), Vector3(1.55, 2.5, 0.16), "wood_dark", "static")
	kit.cyl(xf, Vector3(0, 4.0, 1.93), 0.775, 0.775, 0.16, "wood_dark", "static", Vector3(PI * 0.5, 0, 0), 14)
	kit.box(xf, Vector3(0, 0.62, 2.05), Vector3(1.9, 0.12, 0.5), "stone_light", "static")
	# 细长窗
	for y in [6.2, 8.35]:
		for f in 4:
			var yaw_face := PI * 0.5 * float(f)
			var wx := xf * Transform3D(Basis(Vector3.UP, yaw_face), Vector3(0, y, 1.94))
			kit.box(wx, Vector3.ZERO, Vector3(0.42, 1.25, 0.10), "wood_dark", "static")
			kit.box(wx, Vector3(0, 0, 0.05), Vector3(0.28, 1.05, 0.04), "glass", "static")
	# 钟室
	kit.box(xf, Vector3(0, 12.2, 0), Vector3(4.6, 3.2, 4.6), "wall_cream", "static")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			kit.box(xf, Vector3(sx * 2.2, 12.2, sz * 2.2), Vector3(0.26, 3.2, 0.26), "wood", "static")
	kit.box(xf, Vector3(0, 10.72, 0), Vector3(4.9, 0.24, 4.9), "wood", "static")
	kit.box(xf, Vector3(0, 13.72, 0), Vector3(4.9, 0.24, 4.9), "wood", "static")
	kit.box(xf, Vector3(0, 10.52, 0), Vector3(5.35, 0.22, 5.35), "stone", "static")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			kit.box(xf, Vector3(sx * 2.45, 10.62, sz * 2.45), Vector3(0.3, 0.6, 0.3), "stone_light", "static")
	# 塔顶四坡尖顶 + 屋檐
	kit.box(xf, Vector3(0, 13.95, 0), Vector3(5.45, 0.22, 5.45), "wood_dark", "static")
	kit.cone(xf, Vector3(0, 16.95, 0), 3.85, 5.8, "roof_slate", "static", Vector3(0, PI * 0.25, 0), 4)
	# 顶饰：细杆 + 金球 + 小旗
	kit.cyl(xf, Vector3(0, 20.25, 0), 0.045, 0.035, 1.5, "wood_dark", "static", Vector3.ZERO, 6)
	kit.ico(xf, Vector3(0, 20.95, 0), 0.15, "gold", "static", 0.05)
	_pennant(kit, xf, Vector3(0.05, 20.85, 0), 0.75, 0.32, "flag_red")
	# 门口两盏壁灯
	for sx in [-1.15, 1.15]:
		kit.box(xf, Vector3(sx, 2.3, 1.97), Vector3(0.24, 0.34, 0.18), "lamp_glow", "emissive")
		kit.box(xf, Vector3(sx, 2.5, 1.97), Vector3(0.34, 0.06, 0.26), "wood_dark", "static")


# ------------------------------------------------------------------ house
func _build_house(kit: TownKit, spec: Dictionary, index: int) -> void:
	var pos: Vector3 = spec["pos"]
	var aim := Vector3(0, 0, 0.6) - pos
	aim.y = 0
	var yaw := atan2(aim.x, aim.z) + deg_to_rad(2.2 * sin(float(index) * 2.1 + 0.7))
	var xf := Transform3D(Basis(Vector3.UP, yaw), pos)
	var w: float = spec["w"]
	var d: float = spec["d"]
	var wh: float = spec["wh"]
	var rise: float = spec["rise"]
	var wall: String = spec["wall"]
	var roof: String = spec["roof"]
	var door_x: float = spec["door_x"]

	# 石基 + 墙体
	kit.box(xf, Vector3(0, 0.20, 0), Vector3(w + 0.18, 0.40, d + 0.18), "stone_dark", "static")
	kit.box(xf, Vector3(0, 0.40 + wh * 0.5, 0), Vector3(w, wh, d), wall, "static")
	# 木构架：四角柱 / 腰线 / 檐下梁
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			kit.box(xf, Vector3(sx * (w * 0.5 - 0.09), 0.40 + wh * 0.5, sz * (d * 0.5 - 0.09)),
				Vector3(0.19, wh, 0.19), "wood", "static")
	kit.box(xf, Vector3(0, 0.56, 0), Vector3(w + 0.06, 0.16, d + 0.06), "wood", "static")
	kit.box(xf, Vector3(0, 0.40 + wh - 0.14, 0), Vector3(w + 0.06, 0.18, d + 0.06), "wood", "static")
	if wh > 4.6:
		kit.box(xf, Vector3(0, 0.40 + wh * 0.52, 0), Vector3(w + 0.05, 0.14, d + 0.05), "wood", "static")
		for sx in [-1.0, 1.0]:
			kit.box(xf, Vector3(sx * w * 0.42, 2.25, d * 0.5 + 0.025), Vector3(0.12, 1.5, 0.09),
				"wood", "static", Vector3(0, 0, sx * 24.0))

	# 门
	_door(kit, xf, Vector3(door_x, 1.32, d * 0.5 + 0.01), 0.0)
	# 前脸窗
	var wx := w * 0.27
	var front_z := d * 0.5 + 0.02
	var win_rows := [1.85]
	if wh >= 4.5:
		win_rows.append(0.40 + wh - 1.35)
	for row in win_rows:
		for sx in [-1.0, 1.0]:
			var x: float = sx * wx
			if absf(x - door_x) < 0.95 and row < 2.6:
				continue
			_window(kit, xf, Vector3(x, row, front_z), 0.0, 0.86, 0.78, (index % 4 == 1 and row > 3.0), spec["flowers"])
	# 侧窗
	for side in [-1.0, 1.0]:
		var side_f: float = side
		var yaw_side := PI * 0.5 * side_f
		_window(kit, xf, Vector3(side * (w * 0.5 + 0.02), 1.85, d * 0.1), yaw_side, 0.7, 0.72, false, false)
	# 背面窗（环绕相机经常看到），避免大面积白墙
	for sx in [-1.0, 1.0]:
		_window(kit, xf, Vector3(sx * w * 0.25, 1.85, -d * 0.5 - 0.02), PI, 0.8, 0.72, false, index % 3 == 0)
	if wh >= 4.5:
		for sx in [-1.0, 1.0]:
			_window(kit, xf, Vector3(sx * w * 0.25, 0.40 + wh - 1.35, -d * 0.5 - 0.02), PI, 0.8, 0.72, false, false)
		for side in [-1.0, 1.0]:
			var sf: float = side
			_window(kit, xf, Vector3(sf * (w * 0.5 + 0.02), 0.40 + wh - 1.35, d * 0.1), PI * 0.5 * sf, 0.7, 0.7, false, false)
	# 山墙圆窗（正反两面）
	if spec["ridge"] == "z":
		var gy := 0.40 + wh + rise * (0.38 if index % 2 == 0 else 0.42)
		for side_z in [1.0, -1.0]:
			var zz: float = side_z * (d * 0.5 + 0.045)
			kit.ico(xf, Vector3(0, gy, zz), 0.28, "glass", "static", 0.04, Vector3(1.0, 1.0, 0.16))
			kit.torus(xf, Vector3(0, gy, zz + side_z * 0.03), 0.27, 0.36, "gold", "static",
				Vector3(PI * 0.5, 0, 0), 14, 5)
	# 屋顶
	_roof(kit, xf, w, d, 0.40 + wh, rise, spec["ridge"], roof, wall)
	# 烟囱
	if spec["chimney"]:
		var cx := w * 0.22
		var cz := -d * 0.16
		var base := 0.40 + wh
		var ch := rise + 1.15
		kit.box(xf, Vector3(cx, base + ch * 0.5, cz), Vector3(0.52, ch, 0.52), "stone", "static")
		kit.box(xf, Vector3(cx, base + ch + 0.05, cz), Vector3(0.68, 0.14, 0.68), "stone_light", "static")
		if spec["smoke"]:
			smoke_sources.append(xf * Vector3(cx, base + ch + 0.25, cz))
	# 店铺雨棚/货摊
	if spec["shop"]:
		_shopfront(kit, xf, w, d)
	# 门上小壁灯
	kit.box(xf, Vector3(door_x + 0.95, 2.05, d * 0.5 + 0.10), Vector3(0.2, 0.29, 0.14), "lamp_glow", "emissive")
	kit.box(xf, Vector3(door_x + 0.95, 2.22, d * 0.5 + 0.10), Vector3(0.3, 0.05, 0.2), "wood_dark", "static")


func _roof(kit: TownKit, xf: Transform3D, w: float, d: float, base_y: float, rise: float,
		ridge: String, roof_mat: String, wall_mat: String) -> void:
	var rf := xf
	var rw := w
	var rd := d
	if ridge == "x":
		rf = xf * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
		rw = d
		rd = w
	var ov := 0.46
	var a := rw * 0.5 + ov
	var ang := atan2(rise, a)
	var slope_len := sqrt(a * a + rise * rise)
	var zlen := rd + ov * 2.0
	# 两片厚屋顶（带出檐）
	kit.box(rf, Vector3(a * 0.5, base_y + rise * 0.5 - 0.02, 0), Vector3(slope_len, 0.18, zlen),
		roof_mat, "static", Vector3(0, 0, -ang / DEG))
	kit.box(rf, Vector3(-a * 0.5, base_y + rise * 0.5 - 0.02, 0), Vector3(slope_len, 0.18, zlen),
		roof_mat, "static", Vector3(0, 0, ang / DEG))
	# 屋脊与檐口封板
	kit.box(rf, Vector3(0, base_y + rise + 0.055, 0), Vector3(0.38, 0.16, zlen + 0.08), "wood_dark", "static")
	kit.box(rf, Vector3(a - 0.03, base_y + 0.03, 0), Vector3(0.10, 0.22, zlen), "wood_dark", "static")
	kit.box(rf, Vector3(-a + 0.03, base_y + 0.03, 0), Vector3(0.10, 0.22, zlen), "wood_dark", "static")
	# 两片山墙
	_gable(kit, rf, Vector3(0, base_y, rd * 0.5 - 0.09), rw, rise, 0.18, wall_mat)
	_gable(kit, rf, Vector3(0, base_y, -rd * 0.5 + 0.09), rw, rise, 0.18, wall_mat)
	# 前山墙木构
	var gx := rf * Transform3D(Basis.IDENTITY, Vector3(0, base_y, rd * 0.5 + 0.02))
	kit.box(gx, Vector3(0, rise * 0.08, 0.02), Vector3(rw * 0.72, 0.12, 0.09), "wood", "static")
	kit.box(gx, Vector3(0, rise * 0.5, 0.02), Vector3(rw * 0.44, 0.09, 0.08), "wood", "static")


func _gable(kit: TownKit, xf: Transform3D, origin: Vector3, width: float, height: float,
		thickness: float, mat: String) -> void:
	var hw := width * 0.5
	var t := thickness * 0.5
	var verts := [
		Vector3(-hw, 0, t), Vector3(hw, 0, t), Vector3(0, height, t),
		Vector3(-hw, 0, -t), Vector3(hw, 0, -t), Vector3(0, height, -t),
	]
	var faces := [
		[0, 1, 2], [5, 4, 3], [0, 3, 4], [0, 4, 1], [1, 4, 5], [1, 5, 2], [2, 5, 3], [2, 3, 0],
	]
	var center := Vector3(0, height * 0.33, 0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in faces:
		var pa: Vector3 = verts[f[0]]
		var pb: Vector3 = verts[f[1]]
		var pc: Vector3 = verts[f[2]]
		var n := (pb - pa).cross(pc - pa)
		if n.dot((pa + pb + pc) / 3.0 - center) > 0.0:
			var tmp := pb
			pb = pc
			pc = tmp
		st.add_vertex(pa)
		st.add_vertex(pb)
		st.add_vertex(pc)
	st.generate_normals()
	kit.batch.add(st.commit(), xf * Transform3D(Basis.IDENTITY, origin), mat, "static")


func _pennant(kit: TownKit, xf: Transform3D, origin: Vector3, length: float, height: float, mat: String) -> void:
	var p := xf * Transform3D(Basis.IDENTITY, origin)
	var a := Vector3(0, 0.0, 0)
	var b := Vector3(length, height * 0.5, 0)
	var c := Vector3(0, height, 0)
	_tri_double(kit, p, a, b, c, mat)


func _tri_double(kit: TownKit, xf: Transform3D, a: Vector3, b: Vector3, c: Vector3, mat: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(c)
	st.add_vertex(b)
	st.add_vertex(a)
	st.generate_normals()
	kit.batch.add(st.commit(), xf, mat, "cloth")


# ------------------------------------------------------------------ details
func _window(kit: TownKit, xf: Transform3D, local_pos: Vector3, yaw_deg: float,
		w: float, h: float, warm: bool, flowers: bool) -> void:
	var wx := xf * Transform3D(Basis(Vector3.UP, yaw_deg), local_pos)
	kit.box(wx, Vector3.ZERO, Vector3(w + 0.2, h + 0.2, 0.10), "wood_dark", "static")
	kit.box(wx, Vector3(0, 0, 0.055), Vector3(w, h, 0.035), "glass_warm" if warm else "glass", "static")
	kit.box(wx, Vector3(0, 0, 0.08), Vector3(0.06, h, 0.03), "wood_dark", "static")
	kit.box(wx, Vector3(0, 0, 0.08), Vector3(w, 0.06, 0.03), "wood_dark", "static")
	kit.box(wx, Vector3(0, -h * 0.5 - 0.08, 0.06), Vector3(w + 0.28, 0.10, 0.22), "wood_light", "static")
	if flowers:
		kit.box(wx, Vector3(0, -h * 0.5 - 0.23, 0.13), Vector3(w + 0.12, 0.20, 0.24), "wood", "static")
		for i in 3:
			var fm: String = ["flower_rose", "flower_yellow", "flower_cream", "flower_blue"][(i + int(w * 10.0)) % 4]
			kit.ico(wx, Vector3((float(i) - 1.0) * w * 0.28, -h * 0.5 - 0.10, 0.16),
				0.075, fm, "soft", 0.2)


func _door(kit: TownKit, xf: Transform3D, local_pos: Vector3, yaw_deg: float) -> void:
	var wx := xf * Transform3D(Basis(Vector3.UP, yaw_deg), local_pos)
	kit.box(wx, Vector3.ZERO, Vector3(1.34, 2.22, 0.12), "wood_dark", "static")
	kit.box(wx, Vector3(0, 0, 0.06), Vector3(1.06, 1.98, 0.08), "wood", "static")
	kit.box(wx, Vector3(0, 0.36, 0.105), Vector3(0.76, 0.06, 0.02), "wood_dark", "static")
	kit.box(wx, Vector3(0, -0.32, 0.105), Vector3(0.76, 0.06, 0.02), "wood_dark", "static")
	kit.ico(wx, Vector3(0.34, -0.06, 0.14), 0.065, "gold", "soft", 0.1)
	kit.box(wx, Vector3(0, -1.13, 0.42), Vector3(1.55, 0.14, 0.82), "stone_light", "static")


func _shopfront(kit: TownKit, xf: Transform3D, w: float, d: float) -> void:
	var z := d * 0.5 + 0.06
	var y := 2.92
	# 雨棚：奶油/砖红条纹，微倾斜
	for i in 5:
		var x := (float(i) - 2.0) * 0.64
		kit.box(xf, Vector3(x, y, z + 0.62), Vector3(0.64, 0.06, 1.25),
			"flag_cream" if i % 2 == 0 else "flag_red", "cloth", Vector3(-16, 0, 0))
	for sx in [-1.0, 1.0]:
		kit.box(xf, Vector3(sx * 1.55, y * 0.5 + 0.35, z + 1.05), Vector3(0.10, y - 0.1, 0.10), "wood", "static")
	kit.box(xf, Vector3(0, y + 0.10, z + 0.62), Vector3(3.3, 0.09, 0.10), "wood", "static")
	# 货台 + 木箱 + 水果
	kit.box(xf, Vector3(0, 0.64, z + 0.92), Vector3(2.3, 0.72, 0.65), "wood_light", "static")
	kit.box(xf, Vector3(0, 1.03, z + 0.92), Vector3(2.5, 0.10, 0.82), "wood", "static")
	var spots := [Vector3(-0.72, 1.24, 0.9), Vector3(0.0, 1.24, 1.0), Vector3(0.72, 1.24, 0.9)]
	for i in spots.size():
		kit.box(xf, spots[i] + Vector3(0, -0.05, z - 0.06), Vector3(0.5, 0.3, 0.45), "wood_dark", "static")
		for k in 3:
			kit.ico(xf, spots[i] + Vector3(-0.12 + k * 0.12, 0.13, z + 0.0),
				0.085, ["flower_yellow", "flower_rose", "flag_orange"][(i + k) % 3], "soft", 0.25)
	# 挂招牌
	var sx2 := xf * Transform3D(Basis.IDENTITY, Vector3(1.95, 2.45, z + 0.95))
	kit.box(sx2, Vector3.ZERO, Vector3(0.78, 0.52, 0.07), "wood_dark", "static")
	kit.cyl(sx2, Vector3(0, 0, 0.06), 0.17, 0.17, 0.04, "gold", "static", Vector3(PI * 0.5, 0, 0), 12)
	kit.cyl(sx2, Vector3(0, 0, 0.085), 0.10, 0.10, 0.02, "flag_cream", "static", Vector3(PI * 0.5, 0, 0), 10)
	kit.box(sx2, Vector3(0, 0.42, 0), Vector3(0.08, 0.32, 0.05), "wood_dark", "static")
