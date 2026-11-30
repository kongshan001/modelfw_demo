class_name TexKit
extends RefCounted

# 运行时程序化贴图：贴地软影与粒子共用的径向 alpha 纹理。

static var _radial: ImageTexture

static func radial() -> ImageTexture:
	if _radial != null:
		return _radial
	var size := 64
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d := Vector2(float(x) - 31.5, float(y) - 31.5).length() / 31.5
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_radial = ImageTexture.create_from_image(image)
	return _radial
