class_name Pal
extends RefCounted
# 调色板与颜色工具：顶点色/光源色统一用线性空间（与 GT-R17 的 GL fallback 约定一致）。
# 注意：Godot 的 Color(int) 把整数按 RGBA 解释（alpha 会错），这里统一手拆 0xRRGGBB。

static func srgb(hex: int) -> Color:
	return Color(((hex >> 16) & 0xFF) / 255.0, ((hex >> 8) & 0xFF) / 255.0, (hex & 0xFF) / 255.0, 1.0)

static func lin(hex: int, a: float = 1.0) -> Color:
	var l := srgb(hex).srgb_to_linear()
	l.a = a
	return l

static func lin_of(c: Color, a: float = 1.0) -> Color:
	var l := c.srgb_to_linear()
	l.a = a
	return l
