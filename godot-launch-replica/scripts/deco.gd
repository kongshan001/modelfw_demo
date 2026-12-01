extends RefCounted
class_name InnDeco
## 原创微道具（T-008 P0-2）：酒桶 / 木箱 / 麻袋 / 凳 / 食物展示 / 柴堆 / 水桶 / 锅架 /
## 香草串 / 晾鱼架 / 菜单牌 / 花盆。全部程序化几何 + 手绘图集，合并进 1–2 个 mesh。

static func barrel(st: SurfaceTool, pos: Vector3, h := 0.58, r := 0.23, tone := 0.0) -> void:
	var wood := Color("#7a5230").lerp(Color("#8a5f36"), tone)
	InnMesh.add_cyl(st, pos + Vector3(0, h * 0.5, 0), r, h, wood, 10, 1)
	InnMesh.add_cyl(st, pos + Vector3(0, h * 0.5 + 0.01, 0), r + 0.008, h * 0.62, wood.lightened(0.04), 10, 9)
	for y in [h * 0.16, h * 0.84]:
		InnMesh.add_cyl(st, pos + Vector3(0, y, 0), r + 0.014, 0.045, Color("#4a4742"), 10, 15)
	InnMesh.add_disc(st, pos + Vector3(0, h + 0.002, 0), r * 0.92, Color("#6b4526"), 10, 1)


static func crate(st: SurfaceTool, pos: Vector3, s := 0.5, rot := 0.0) -> void:
	var wood := Color("#8a5f36")
	InnMesh.add_box(st, pos + Vector3(0, s * 0.5, 0), Vector3(s, s, s * 0.9), wood, 1)
	for dx in [-1, 1]:
		for dz in [-1, 1]:
			InnMesh.add_box(st, pos + Vector3(dx * s * 0.46, s * 0.5, dz * s * 0.42), Vector3(0.055, s, 0.055), Color("#5b3d27"), 1)
	for y in [s * 0.18, s * 0.82]:
		InnMesh.add_box(st, pos + Vector3(0, y, s * 0.45), Vector3(s, 0.05, 0.03), Color("#5b3d27"), 1)
	InnMesh.add_box(st, pos + Vector3(0, s * 1.002, 0), Vector3(s * 0.92, 0.02, s * 0.82), Color("#9a7448"), 9)


static func sack(st: SurfaceTool, pos: Vector3, s := 0.42) -> void:
	var cloth := Color("#b99a6a")
	InnMesh.add_cyl(st, pos + Vector3(0, s * 0.45, 0), s * 0.4, s * 0.9, cloth, 8, 7)
	InnMesh.add_cone(st, pos + Vector3(0, s * 0.9, 0), s * 0.22, s * 0.3, cloth.lightened(0.05), 8, 7)
	InnMesh.add_box(st, pos + Vector3(0, s * 0.92, 0), Vector3(s * 0.36, 0.035, s * 0.3), Color("#8a6a44"), 7)


static func stool(st: SurfaceTool, pos: Vector3) -> void:
	InnMesh.add_cyl(st, pos + Vector3(0, 0.36, 0), 0.18, 0.05, Color("#a8744a"), 10, 1)
	for i in 3:
		var a := TAU * float(i) / 3.0 + 0.4
		InnMesh.add_box(st, pos + Vector3(cos(a) * 0.11, 0.18, sin(a) * 0.11), Vector3(0.045, 0.34, 0.045), Color("#6b4526"), 1)


static func food_table(st: SurfaceTool, pos: Vector3, rot := 0.0) -> void:
	# 展示台：桌面 + 桌腿 + 6–8 件食物
	InnMesh.add_box(st, pos + Vector3(0, 0.62, 0), Vector3(1.15, 0.08, 0.5), Color("#a8744a"), 1)
	for dx in [-0.48, 0.48]:
		for dz in [-0.18, 0.18]:
			InnMesh.add_box(st, pos + Vector3(dx, 0.31, dz), Vector3(0.07, 0.6, 0.07), Color("#6b4526"), 1)
	InnMesh.add_box(st, pos + Vector3(0, 0.48, 0), Vector3(1.02, 0.04, 0.38), Color("#8a5a38"), 9)
	# 面包
	InnMesh.add_box(st, pos + Vector3(-0.38, 0.72, -0.05), Vector3(0.26, 0.14, 0.16), Color("#c48a4c"), 6)
	InnMesh.add_box(st, pos + Vector3(-0.38, 0.8, -0.05), Vector3(0.22, 0.04, 0.12), Color("#dcae6c"), 14)
	# 挞 / 派
	InnMesh.add_cyl(st, pos + Vector3(-0.05, 0.69, 0.06), 0.13, 0.055, Color("#d9a441"), 10, 6)
	InnMesh.add_cyl(st, pos + Vector3(-0.05, 0.725, 0.06), 0.1, 0.02, Color("#b0503a"), 10, 2)
	# 果酱罐
	InnMesh.add_cyl(st, pos + Vector3(0.28, 0.72, -0.08), 0.055, 0.16, Color("#c8564a"), 8, 7)
	InnMesh.add_cyl(st, pos + Vector3(0.28, 0.81, -0.08), 0.06, 0.025, Color("#e8dcc0"), 8, 7)
	# 奶酪
	InnMesh.add_box(st, pos + Vector3(0.42, 0.71, 0.1), Vector3(0.16, 0.12, 0.14), Color("#e6c070"), 6)
	# 鱼干
	InnMesh.add_cyl(st, pos + Vector3(-0.21, 0.71, 0.12), 0.035, 0.3, Color("#7fa8b8"), 6, 7)
	# 盘子
	InnMesh.add_cyl(st, pos + Vector3(0.08, 0.665, -0.12), 0.11, 0.02, Color("#efe3c4"), 10, 7)


static func firewood(st: SurfaceTool, pos: Vector3) -> void:
	for i in 5:
		var layer := floori(i / 3.0)
		var off := float(i % 3) * 0.13
		InnMesh.add_cyl(st, pos + Vector3(-0.2 + off, 0.08 + layer * 0.13, 0), 0.065, 0.55, Color("#6b4526"), 6, 1)
		InnMesh.add_disc(st, pos + Vector3(-0.2 + off, 0.08 + layer * 0.13, 0.277), 0.06, Color("#c99a60"), 6, 6)


static func bucket(st: SurfaceTool, pos: Vector3) -> void:
	InnMesh.add_cyl(st, pos + Vector3(0, 0.12, 0), 0.14, 0.24, Color("#8a5f36"), 8, 1)
	InnMesh.add_cyl(st, pos + Vector3(0, 0.2, 0), 0.145, 0.03, Color("#4a4742"), 8, 15)
	InnMesh.add_box(st, pos + Vector3(0, 0.34, 0), Vector3(0.26, 0.025, 0.03), Color("#4a4742"), 15)


static func pot_rack(st: SurfaceTool, pos: Vector3) -> void:
	for dx in [-0.5, 0.5]:
		InnMesh.add_box(st, pos + Vector3(dx, 0.75, 0), Vector3(0.07, 1.5, 0.07), Color("#5b3d27"), 1)
	InnMesh.add_box(st, pos + Vector3(0, 1.46, 0), Vector3(1.1, 0.07, 0.07), Color("#5b3d27"), 1)
	InnMesh.add_cyl(st, pos + Vector3(-0.28, 1.08, 0), 0.16, 0.26, Color("#4a4742"), 10, 15)
	InnMesh.add_cyl(st, pos + Vector3(0.25, 1.12, 0), 0.13, 0.16, Color("#6a6a66"), 10, 13)


static func herb_string(st: SurfaceTool, pos: Vector3) -> void:
	InnMesh.add_box(st, pos + Vector3(0, 0.5, 0), Vector3(0.02, 0.5, 0.02), Color("#7a5230"), 1)
	for i in 3:
		var x := -0.12 + i * 0.12
		InnMesh.add_cone(st, pos + Vector3(x, 0.16, 0), 0.045, 0.22, Color("#6f8a3f"), 6, 4)
		InnMesh.add_cone(st, pos + Vector3(x, 0.06, 0), 0.04, 0.14, Color("#87a24c"), 6, 12)


static func fish_rack(st: SurfaceTool, pos: Vector3) -> void:
	for dx in [-0.45, 0.45]:
		InnMesh.add_box(st, pos + Vector3(dx, 0.85, 0), Vector3(0.06, 1.7, 0.06), Color("#6b4526"), 1)
	InnMesh.add_box(st, pos + Vector3(0, 1.62, 0), Vector3(1.0, 0.06, 0.06), Color("#6b4526"), 1)
	for i in 3:
		var x := -0.28 + i * 0.28
		InnMesh.add_cyl(st, pos + Vector3(x, 1.28, 0), 0.03, 0.3, Color("#7fa8b8"), 6, 7)
		InnMesh.add_cone(st, pos + Vector3(x, 1.05, 0), 0.055, 0.16, Color("#6f96a8"), 5, 7)


static func flower_pot(st: SurfaceTool, pos: Vector3, flower := Color("#f3ecd7")) -> void:
	InnMesh.add_cyl(st, pos + Vector3(0, 0.13, 0), 0.13, 0.26, Color("#a8563c"), 8, 7)
	InnMesh.add_cyl(st, pos + Vector3(0, 0.27, 0), 0.135, 0.035, Color("#8a4430"), 8, 7)
	for i in 4:
		var a := TAU * float(i) / 4.0
		InnMesh.add_cone(st, pos + Vector3(cos(a) * 0.06, 0.3, sin(a) * 0.06), 0.025, 0.16, Color("#6f8a3f"), 4, 4)
		InnMesh.add_disc(st, pos + Vector3(cos(a) * 0.06, 0.47, sin(a) * 0.06), 0.045, flower, 6, 0)
