class_name Palettes
extends RefCounted
# 三套时间/光照调色板（对应参考视频日程：白天 / 黄昏 / 夜晚），main 在两者间平滑插值。

static func _c(hex: int) -> Color:
	return Pal.srgb(hex)

static func get_mode(idx: int) -> Dictionary:
	match idx:
		1:
			return _sunset()
		2:
			return _night()
		_:
			return _day()

static func _day() -> Dictionary:
	return {
		"name": "白天",
		"sky_top": _c(0x053f46), "sky_mid": _c(0x0a6469), "sky_bottom": _c(0x032730),
		"sun_glow": 0.32, "star_amount": 0.0,
		"sun_dir": Vector3(-0.40, 0.72, -0.35).normalized(),
		"sun_color": _c(0xfff4dc), "sun_energy": 1.0,
		"ambient_sky": _c(0xd0ecff), "ambient_ground": _c(0x8f7d62), "ambient_energy": 0.62,
		"rim_color": _c(0xfff3da), "rim_strength": 0.22,
		"sand_dry": _c(0xf6e9cc), "sand_wet": _c(0xdfca9a), "sand_under": _c(0xdccca2),
		"sand_deep": _c(0x1f7192), "grass_color": _c(0x70b850), "reef_color": _c(0xdcb696),
		"caustic_color": _c(0xc8fff0), "caustic_strength": 1.0,
		"water_shallow": _c(0x7af4e0), "water_mid": _c(0x0bbec4), "water_deep": _c(0x0558d8),
		"foam_color": _c(0xf4fffd), "sky_reflect": _c(0xc2f2f2), "caustic_water": _c(0xc8fff4),
		"sun_color_water": _c(0xfff6e0), "water_opacity": 0.88,
		"water_side_top": _c(0x3ee0d8), "water_side_bottom": _c(0x066a9e), "water_side_opacity": 0.92,
		"glow_emissive": 0.10, "shadow_strength": 0.52,
		"post_saturation": 1.12, "post_contrast": 1.05, "post_vignette": 0.50,
	}

static func _sunset() -> Dictionary:
	return {
		"name": "黄昏",
		"sky_top": _c(0x2f4a75), "sky_mid": _c(0xc2705e), "sky_bottom": _c(0x49283e),
		"sun_glow": 0.55, "star_amount": 0.15,
		"sun_dir": Vector3(-0.75, 0.33, 0.22).normalized(),
		"sun_color": _c(0xffb067), "sun_energy": 1.05,
		"ambient_sky": _c(0xffd2b8), "ambient_ground": _c(0x6a4d6a), "ambient_energy": 0.55,
		"rim_color": _c(0xffd9ae), "rim_strength": 0.30,
		"sand_dry": _c(0xf7d9b2), "sand_wet": _c(0xd8b18e), "sand_under": _c(0xf0d4b8),
		"sand_deep": _c(0x4377a8), "grass_color": _c(0x9cc06a), "reef_color": _c(0xe0ad92),
		"caustic_color": _c(0xffe8c0), "caustic_strength": 0.9,
		"water_shallow": _c(0x6fe2d0), "water_mid": _c(0x169fc0), "water_deep": _c(0x1546ac),
		"foam_color": _c(0xfff2e0), "sky_reflect": _c(0xffd0b0), "caustic_water": _c(0xffe8c8),
		"sun_color_water": _c(0xffd9a8), "water_opacity": 0.88,
		"water_side_top": _c(0x7be8dc), "water_side_bottom": _c(0x1c6ea8), "water_side_opacity": 0.86,
		"glow_emissive": 0.45, "shadow_strength": 0.44,
		"post_saturation": 1.10, "post_contrast": 1.05, "post_vignette": 0.46,
	}

static func _night() -> Dictionary:
	return {
		"name": "夜晚",
		"sky_top": _c(0x081a36), "sky_mid": _c(0x12385a), "sky_bottom": _c(0x06142a),
		"sun_glow": 0.25, "star_amount": 1.0,
		"sun_dir": Vector3(-0.35, 0.70, 0.45).normalized(),
		"sun_color": _c(0xb8d4ff), "sun_energy": 0.50,
		"ambient_sky": _c(0x5b7fb8), "ambient_ground": _c(0x1e2a44), "ambient_energy": 0.46,
		"rim_color": _c(0xbcd6ff), "rim_strength": 0.32,
		"sand_dry": _c(0x9fb0cc), "sand_wet": _c(0x7c8fae), "sand_under": _c(0x8a9fc2),
		"sand_deep": _c(0x143e6e), "grass_color": _c(0x4f7a6a), "reef_color": _c(0x8f88a2),
		"caustic_color": _c(0x9fd6ff), "caustic_strength": 0.7,
		"water_shallow": _c(0x3fb4c8), "water_mid": _c(0x17699a), "water_deep": _c(0x0b3d7a),
		"foam_color": _c(0xd6e8ff), "sky_reflect": _c(0x2a598c), "caustic_water": _c(0x9fd8ff),
		"sun_color_water": _c(0xbfd8ff), "water_opacity": 0.90,
		"water_side_top": _c(0x2a8fa8), "water_side_bottom": _c(0x0a3d68), "water_side_opacity": 0.88,
		"glow_emissive": 1.25, "shadow_strength": 0.32,
		"post_saturation": 1.05, "post_contrast": 1.04, "post_vignette": 0.50,
	}

static func blend(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for k in a.keys():
		var va = a[k]
		var vb = b[k]
		if va is Color and vb is Color:
			out[k] = (va as Color).lerp(vb as Color, t)
		elif va is Vector3 and vb is Vector3:
			out[k] = (va as Vector3).slerp(vb as Vector3, t).normalized()
		elif va is float and vb is float:
			out[k] = lerpf(va, vb, t)
		else:
			out[k] = vb if t >= 0.5 else va
	return out
