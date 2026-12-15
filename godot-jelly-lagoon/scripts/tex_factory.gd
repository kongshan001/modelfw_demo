class_name TexFactory
extends RefCounted
# 程序化纹理：高度图（R = 高度/2.0，G = 水深 0..1，B = 陆地掩码）。
# 128×128，线性过滤；地形/水面/浅水色阶共用同一套解析高度场。

static func make_height_map(field: TerrainField, size: int = 128) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for j in size:
		var z := (float(j) + 0.5) / float(size) * TerrainField.SIDE - TerrainField.HALF
		for i in size:
			var x := (float(i) + 0.5) / float(size) * TerrainField.SIDE - TerrainField.HALF
			var h := field.height_at(x, z)
			img.set_pixel(i, j, Color(h / 2.0, clampf(TerrainField.SEA_Y - h, 0.0, 1.0), 1.0 if h > TerrainField.SEA_Y else 0.0, 1.0))
	return ImageTexture.create_from_image(img)
