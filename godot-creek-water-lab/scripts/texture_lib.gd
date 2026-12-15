class_name CreekTexLib
extends RefCounted
# 原创程序化贴图：
#   noise_tex 128×128 RGBA（R 平滑 FBM / G 另一组 FBM / B 横向拉长波纹 / A 高频碎光）
#   sheet_tex 256×256 = 4×4 帧 64×64 序列帧图集（可无缝平铺）
#   ring_tex  64×64 双环涟漪


static func _h01(a: int, b: int, s: int) -> float:
	var h: int = (a * 374761393 + b * 668265263 + s * 144665) & 0x7fffffff
	h = (h ^ (h >> 13)) * 1274126177
	h = h & 0x7fffffff
	return float(h & 0xffffff) / 16777215.0


static func _lat(ix: int, iy: int, period: int, seed: int) -> float:
	var x := ((ix % period) + period) % period
	var y := ((iy % period) + period) % period
	return _h01(x, y, seed)


static func _pnoise(px: float, py: float, size: float, period: int, seed: int) -> float:
	var fx := px / size * float(period)
	var fy := py / size * float(period)
	var x0 := int(floor(fx))
	var y0 := int(floor(fy))
	var tx := fx - float(x0)
	var ty := fy - float(y0)
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var a := _lat(x0, y0, period, seed)
	var b := _lat(x0 + 1, y0, period, seed)
	var c := _lat(x0, y0 + 1, period, seed)
	var d := _lat(x0 + 1, y0 + 1, period, seed)
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty)


static func _lat2(ix: int, iy: int, per_x: int, per_y: int, seed: int) -> float:
	var x := ((ix % per_x) + per_x) % per_x
	var y := ((iy % per_y) + per_y) % per_y
	return _h01(x, y, seed)


static func _pnoise2(px: float, py: float, size: float, per_x: int, per_y: int, seed: int) -> float:
	var fx := px / size * float(per_x)
	var fy := py / size * float(per_y)
	var x0 := int(floor(fx))
	var y0 := int(floor(fy))
	var tx := fx - float(x0)
	var ty := fy - float(y0)
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var a := _lat2(x0, y0, per_x, per_y, seed)
	var b := _lat2(x0 + 1, y0, per_x, per_y, seed)
	var c := _lat2(x0, y0 + 1, per_x, per_y, seed + 9)
	var d := _lat2(x0 + 1, y0 + 1, per_x, per_y, seed + 9)
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty)


static func make_noise_tex() -> ImageTexture:
	var n := 128
	var bytes := PackedByteArray()
	bytes.resize(n * n * 4)
	var bi := 0
	for py in n:
		for px in n:
			var fpx := float(px) + 0.5
			var fpy := float(py) + 0.5
			var r := 0.56 * _pnoise(fpx, fpy, 128.0, 6, 11)
			r += 0.28 * _pnoise(fpx, fpy, 128.0, 12, 13)
			r += 0.16 * _pnoise(fpx, fpy, 128.0, 24, 17)
			var g := 0.56 * _pnoise(fpx, fpy, 128.0, 6, 29)
			g += 0.28 * _pnoise(fpx, fpy, 128.0, 12, 31)
			g += 0.16 * _pnoise(fpx, fpy, 128.0, 24, 37)
			var b := 0.62 * _pnoise2(fpx, fpy, 128.0, 4, 14, 41)
			b += 0.38 * _pnoise2(fpx, fpy, 128.0, 8, 28, 43)
			var a := 0.55 * _pnoise(fpx, fpy, 128.0, 40, 53) + 0.45 * _h01(px, py, 59)
			bytes[bi] = int(clampf(r, 0.0, 1.0) * 255.0)
			bytes[bi + 1] = int(clampf(g, 0.0, 1.0) * 255.0)
			bytes[bi + 2] = int(clampf(b, 0.0, 1.0) * 255.0)
			bytes[bi + 3] = int(clampf(a, 0.0, 1.0) * 255.0)
			bi += 4
	var img := Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, bytes)
	return ImageTexture.create_from_image(img)


static func make_sheet_tex() -> ImageTexture:
	# 4×4 帧、每帧 64×64；整数频率的正弦叠加 → 每帧与瓦片边界都可无缝平铺。
	var fsz := 64
	var n := 256
	var bytes := PackedByteArray()
	bytes.resize(n * n * 4)
	var tau := TAU
	for frame in 16:
		var fx := frame % 4
		var fy := frame / 4
		var ph := float(frame) / 16.0 * tau
		for py in fsz:
			var v := float(py) / float(fsz)
			for px in fsz:
				var u := float(px) / float(fsz)
				var h := 0.5 * sin(tau * (2.0 * u + v) + ph)
				h += 0.42 * sin(tau * (u - 2.0 * v) + ph * 1.25 + 1.3)
				h += 0.26 * sin(tau * (3.0 * u + 2.0 * v) + ph * 0.75 + 2.1)
				h += 0.20 * sin(tau * (v * 3.0 - u) + ph * 1.5 + 0.4)
				var h01 := clampf(0.5 + h * 0.36, 0.0, 1.0)
				# 浅青 → 深海青
				var cr := 0.24 + 0.20 * h01
				var cg := 0.52 + 0.22 * h01
				var cb := 0.58 + 0.18 * h01
				var hl := smoothstep(0.72, 0.90, h01)
				cr += (0.70 - cr) * hl * 0.75
				cg += (0.88 - cg) * hl * 0.75
				cb += (0.89 - cb) * hl * 0.75
				var hl2 := smoothstep(0.90, 0.99, h01)
				cr += (0.93 - cr) * hl2 * 0.8
				cg += (0.98 - cg) * hl2 * 0.8
				cb += (0.96 - cb) * hl2 * 0.8
				var idx := ((fy * fsz + py) * n + (fx * fsz + px)) * 4
				bytes[idx] = int(clampf(cr, 0.0, 1.0) * 255.0)
				bytes[idx + 1] = int(clampf(cg, 0.0, 1.0) * 255.0)
				bytes[idx + 2] = int(clampf(cb, 0.0, 1.0) * 255.0)
				bytes[idx + 3] = 255
	var img := Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, bytes)
	return ImageTexture.create_from_image(img)


static func make_ring_image() -> Image:
	var n := 64
	var bytes := PackedByteArray()
	bytes.resize(n * n * 4)
	for py in n:
		for px in n:
			var dx := (float(px) + 0.5) / float(n) * 2.0 - 1.0
			var dy := (float(py) + 0.5) / float(n) * 2.0 - 1.0
			var r := sqrt(dx * dx + dy * dy)
			var ring1 := smoothstep(0.74, 0.82, r) * (1.0 - smoothstep(0.86, 0.94, r))
			var ring2 := smoothstep(0.42, 0.49, r) * (1.0 - smoothstep(0.51, 0.59, r))
			var a := ring1 * 0.9 + ring2 * 0.55
			var idx := (py * n + px) * 4
			bytes[idx] = 255
			bytes[idx + 1] = 255
			bytes[idx + 2] = 255
			bytes[idx + 3] = int(clampf(a, 0.0, 1.0) * 255.0)
	return Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, bytes)
