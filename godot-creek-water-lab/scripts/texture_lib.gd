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
	# 4×4 帧、每帧 128×128（512×512 图集）；斜向白色浪脊 8–12 条 + 蓝青底渐变；帧间沿斜向推进 ≈10px（可无缝平铺）。
	var fsz := 128
	var n := 512
	var bytes := PackedByteArray()
	bytes.resize(n * n * 4)
	var tau := TAU
	for frame in 16:
		var fx := frame % 4
		var fy := frame / 4
		var shift := float(frame) * 10.0
		for py in fsz:
			var y := float(py) + 0.5
			for px in fsz:
				var x := float(px) + 0.5
				# 底色：#4d8ea8 (0.302,0.557,0.659) ↔ #2e6c86 (0.180,0.424,0.525)
				var g := 0.5 + 0.5 * sin(tau * (x / float(fsz) + y / float(fsz)) + 0.4)
				var wv := sin(tau * (2.0 * x / float(fsz) - y / float(fsz)) + 0.9)
				var cr := lerpf(0.302, 0.180, g) + 0.028 * wv
				var cg := lerpf(0.557, 0.424, g) + 0.030 * wv
				var cb := lerpf(0.659, 0.525, g) + 0.028 * wv
				# 斜向浪脊：法向坐标 sv = x + 0.62y（+shift 推进），沿向 tv = 0.62x - y
				var sv := fposmod(x + y * 0.62 + shift, float(fsz)) / float(fsz)
				var tv := fposmod(x * 0.62 - y, float(fsz)) / float(fsz)
				var a1 := 0.5 + 0.5 * sin(tau * sv * 3.0 + 0.9 * sin(tau * tv) + 1.3)
				var s1 := smoothstep(0.80, 0.98, a1)
				var a2 := 0.5 + 0.5 * sin(tau * sv * 5.0 + 1.7 + 0.8 * sin(tau * tv * 2.0 + 0.5))
				var s2 := smoothstep(0.88, 0.99, a2)
				# 浪脊浅青 → 高光白
				cr = lerpf(cr, 0.722, s1 * 0.62)
				cg = lerpf(cg, 0.878, s1 * 0.62)
				cb = lerpf(cb, 0.902, s1 * 0.62)
				cr = lerpf(cr, 0.875, s2 * 0.80)
				cg = lerpf(cg, 0.949, s2 * 0.80)
				cb = lerpf(cb, 0.949, s2 * 0.80)
				# 浪谷略压暗
				var dk := smoothstep(0.42, 0.12, a1) * 0.16
				cr *= 1.0 - dk
				cg *= 1.0 - dk
				cb *= 1.0 - dk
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
