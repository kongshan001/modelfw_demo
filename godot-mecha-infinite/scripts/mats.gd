class_name GameMats
extends RefCounted
## 共享着色器材质（全部 unshaded 自算光照，GL Compatibility 安全）。
## 颜色 uniform 用 source_color hint，传入 sRGB 十六进制色值由引擎转线性。

const SUN_DIR := Vector3(-0.45, 0.72, 0.53)
const FOG_COLOR := Color("#c4daec")
const SKY_HORIZON := Color("#d3e7f7")
const SKY_ZENITH := Color("#2a67d6")
const SUN_COLOR := Color("#fff0d2")

var world: ShaderMaterial
var world_tint: ShaderMaterial
var world_flash: ShaderMaterial
var glow: ShaderMaterial
var glow_flash: ShaderMaterial
var particle: ShaderMaterial
var cloud: ShaderMaterial
var sky: ShaderMaterial
var _all: Array[ShaderMaterial] = []


func _init() -> void:
	world = _make("res://shaders/world.gdshader")
	world_tint = _make("res://shaders/world.gdshader")
	world_tint.set_shader_parameter("use_tint", true)
	world_flash = _make("res://shaders/world.gdshader")
	world_flash.set_shader_parameter("use_flash", true)
	glow = _make("res://shaders/glow.gdshader")
	glow_flash = _make("res://shaders/glow.gdshader")
	glow_flash.set_shader_parameter("use_flash", true)
	particle = _make("res://shaders/particle.gdshader")
	cloud = _make("res://shaders/cloud_sea.gdshader")
	sky = _make("res://shaders/sky.gdshader")

	for m in [world, world_tint, world_flash]:
		m.set_shader_parameter("sun_dir", SUN_DIR)
		m.set_shader_parameter("sun_color", SUN_COLOR)
		m.set_shader_parameter("sky_color", Color("#b7d3ee"))
		m.set_shader_parameter("ground_color", Color("#6e7f8f"))
		m.set_shader_parameter("fog_color", FOG_COLOR)
		m.set_shader_parameter("fog_start", 50.0)
		m.set_shader_parameter("fog_end", 210.0)
		m.set_shader_parameter("ambient_strength", 0.82)
		m.set_shader_parameter("sun_strength", 0.74)
		m.set_shader_parameter("rim_strength", 0.16)
	for g in [glow, glow_flash]:
		g.set_shader_parameter("fog_end", 200.0)
		g.set_shader_parameter("intensity", 0.95)
	particle.set_shader_parameter("fog_end", 200.0)
	particle.set_shader_parameter("intensity", 1.5)
	cloud.set_shader_parameter("cloud_color", Color("#f8fcff"))
	cloud.set_shader_parameter("shade_color", Color("#9bb9d6"))
	cloud.set_shader_parameter("fog_color", FOG_COLOR)
	cloud.set_shader_parameter("fog_end", 210.0)
	sky.set_shader_parameter("zenith_color", SKY_ZENITH)
	sky.set_shader_parameter("horizon_color", SKY_HORIZON)
	sky.set_shader_parameter("cloud_color", Color("#ffffff"))
	sky.set_shader_parameter("cloud_shade", Color("#a8c0dc"))
	sky.set_shader_parameter("sun_dir", SUN_DIR)
	sky.set_shader_parameter("sun_color", Color("#fff1d0"))
	var cloud_tex: ImageTexture = _make_cloud_texture()
	sky.set_shader_parameter("cloud_tex", cloud_tex)


static func _hash01(x: int, y: int, salt: int) -> float:
	var h: int = (x * 374761393 + y * 668265263 + salt * 224682251) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	h = (h ^ (h >> 16)) & 0x7fffffff
	return float(h % 10007) / 10007.0


static func _vnoise_tile(x: float, y: float, period: int) -> float:
	var xi: int = int(floorf(x))
	var yi: int = int(floorf(y))
	var fx: float = x - float(xi)
	var fy: float = y - float(yi)
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var x0: int = posmod(xi, period)
	var x1: int = posmod(xi + 1, period)
	var y0: int = posmod(yi, period)
	var y1: int = posmod(yi + 1, period)
	var a: float = _hash01(x0, y0, period)
	var b: float = _hash01(x1, y0, period)
	var c: float = _hash01(x0, y1, period)
	var d: float = _hash01(x1, y1, period)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


static func _fbm_tile(u: float, v: float) -> float:
	var total: float = 0.0
	var amp: float = 0.5
	var period: int = 8
	for o in 4:
		total += _vnoise_tile(u * float(period), v * float(period), period) * amp
		period *= 2
		amp *= 0.5
	return total


static func _make_cloud_texture() -> ImageTexture:
	# 运行时程序化烘焙的可平铺云图（128×64），天空 shader 只做 2 次纹理采样。
	var w: int = 128
	var h: int = 64
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		var v: float = float(y) / float(h)
		for x in w:
			var u: float = float(x) / float(w)
			var f: float = _fbm_tile(u, v)
			var g: float = clampf((f - 0.28) / 0.44, 0.0, 1.0)
			var b8: int = int(g * 255.0)
			img.set_pixel(x, y, Color8(b8, b8, b8))
	return ImageTexture.create_from_image(img)


func _make(path: String) -> ShaderMaterial:
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = load(path) as Shader
	_all.append(sm)
	return sm


func set_cam_pos(p: Vector3) -> void:
	for m in [world, world_tint, world_flash, glow, glow_flash, particle, cloud]:
		m.set_shader_parameter("cam_pos", p)


func make_sky_material() -> ShaderMaterial:
	return sky
