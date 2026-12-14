extends RefCounted
# 四季山谷 · 纯逻辑（RefCounted，不依赖 Node）
# 时间（0..24 连续昼夜）/ 时段预设过渡 / 季节权重过渡 / 天气权重过渡 → 视觉参数推导。
# 主场景、截图工具与 smoke 共用同一套公式；无随机，可确定性复现。

const SEASON_KEYS := ["spring", "summer", "autumn", "winter"]
const SEASON_NAMES := ["春", "夏", "秋", "冬"]
const WEATHER_KEYS := ["clear", "rain", "snow", "wind"]
const WEATHER_NAMES := ["晴", "雨", "雪", "风"]
const TOD_KEYS := ["dawn", "noon", "dusk", "night"]
const TOD_NAMES := ["黎明", "正午", "黄昏", "夜晚"]
const TOD_HOURS := {"dawn": 6.2, "noon": 12.0, "dusk": 17.8, "night": 22.5}

const DAY_SECONDS := 180.0                 # 连续昼夜一整轮 3 分钟
const HOURS_PER_SECOND := 24.0 / DAY_SECONDS
const SEASON_DURATION := 1.4
const WEATHER_DURATION := 1.0
const TOD_DURATION := 1.2

# 昼/夜关键帧（小时 0 → 6.2 黎明 → 12 正午 → 17.8 黄昏 → 24 夜）
const DAY_HOURS := [0.0, 6.2, 12.0, 17.8, 20.4, 24.0]

const DAY_COLORS := {
	"sky_top": [Color("#0d1836"), Color("#40548a"), Color("#3f7fd0"), Color("#4a3f72"), Color("#0d1836"), Color("#0d1836")],
	"sky_horizon": [Color("#22355c"), Color("#f2a468"), Color("#bfe0ee"), Color("#ff9a5a"), Color("#22355c"), Color("#22355c")],
	"sky_ground": [Color("#0b111c"), Color("#3a3442"), Color("#6a7f7c"), Color("#3a2e3a"), Color("#0b111c"), Color("#0b111c")],
	"ambient_sky": [Color("#4f6aa0"), Color("#909fc6"), Color("#a9c8e0"), Color("#9a8fc0"), Color("#4f6aa0"), Color("#4f6aa0")],
	"ambient_ground": [Color("#28324a"), Color("#6b5a55"), Color("#7a7468"), Color("#6a4f4a"), Color("#28324a"), Color("#28324a")],
	"fill_color": [Color("#4666aa"), Color("#8f9ee0"), Color("#7fa8e0"), Color("#8a90dc"), Color("#4666aa"), Color("#4666aa")],
	"key_color": [Color("#9db8e8"), Color("#ffb070"), Color("#fff4dd"), Color("#ff9c58"), Color("#9db8e8"), Color("#9db8e8")],
	"fog_color": [Color("#18243e"), Color("#d9a98e"), Color("#c3d6da"), Color("#d99a86"), Color("#18243e"), Color("#18243e")],
}

const DAY_FLOATS := {
	"key_energy": [0.75, 0.95, 1.45, 0.95, 0.75, 0.75],
	"ambient_energy": [0.46, 0.44, 0.54, 0.40, 0.46, 0.46],
	"top_energy": [0.14, 0.22, 0.32, 0.22, 0.14, 0.14],
	"fill_energy": [0.26, 0.34, 0.30, 0.34, 0.26, 0.26],
	"fog_density": [0.018, 0.022, 0.010, 0.020, 0.018, 0.018],
	"exposure": [1.05, 0.98, 0.88, 0.96, 1.05, 1.05],
	"glow": [0.95, 0.70, 0.45, 0.85, 0.95, 0.95],
	"star": [1.00, 0.12, 0.00, 0.20, 1.00, 1.00],
	"lamp": [1.00, 0.55, 0.00, 0.75, 1.00, 1.00],
	"firefly": [1.00, 0.25, 0.00, 0.55, 1.00, 1.00],
	"moon_glow": [1.00, 0.10, 0.00, 0.15, 1.00, 1.00],
	"vignette": [0.62, 0.52, 0.44, 0.55, 0.62, 0.62],
	"saturation": [0.92, 0.97, 0.98, 0.96, 0.92, 0.92],
	"contrast": [1.06, 1.06, 1.06, 1.07, 1.06, 1.06],
}

# 四季色板（源色 sRGB；叶/草/水/地面由 shader uniform 驱动）
const LEAF_A := [Color("#6fa63e"), Color("#2a6334"), Color("#b04a26"), Color("#8a806e")]
const LEAF_B := [Color("#a3c85c"), Color("#468a40"), Color("#cf8f34"), Color("#a89e88")]
const BLOSSOM := [Color("#e58aa8"), Color("#e2b25a"), Color("#b83422"), Color("#cfc8b8")]
const BLOSSOM_AMOUNT := [0.14, 0.04, 0.05, 0.0]
const LEAF_RETENTION := [1.0, 1.0, 1.0, 0.06]
const GRASS_TARGET := [Color("#7fb04a"), Color("#3f7f37"), Color("#a98a3e"), Color("#b6ae98")]
const GROUND_TINT := [Color(1.02, 1.10, 0.86), Color(0.84, 1.02, 0.74), Color(1.24, 0.96, 0.58), Color(0.92, 0.94, 0.98)]
const WATER_SHALLOW := [Color("#5fb7a8"), Color("#3f9a9a"), Color("#5f8f9e"), Color("#8fb6c8")]
const WATER_DEEP := [Color("#1f6b7a"), Color("#145268"), Color("#1d4d66"), Color("#3a6078")]
const FOG_ADD := [0.002, 0.0, 0.007, 0.004]
const FLOWER_AMOUNT := [1.0, 0.55, 0.18, 0.0]

var hour: float = 9.5
var auto_cycle: bool = true
var season_target: int = 0
var weather_target: int = 0
var season_weights := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
var weather_weights := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
var transition_scale: float = 1.0
var anim_clock: float = 0.0

var _season_from := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
var _season_to := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
var _season_t: float = 1.0
var _weather_from := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
var _weather_to := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
var _weather_t: float = 1.0
var _hour_from: float = 0.0
var _hour_delta: float = 0.0
var _hour_t: float = 1.0
var _hour_tweening: bool = false

# ---------------------------------------------------------------- 推进 / 切换

func advance(dt: float) -> void:
	anim_clock += dt
	if _hour_tweening:
		_hour_t = minf(1.0, _hour_t + dt / maxf(0.001, TOD_DURATION * transition_scale))
		var e: float = _hour_t * _hour_t * (3.0 - 2.0 * _hour_t)
		hour = fposmod(_hour_from + _hour_delta * e, 24.0)
		if _hour_t >= 1.0:
			_hour_tweening = false
	elif auto_cycle:
		hour = fposmod(hour + dt * HOURS_PER_SECOND, 24.0)
	if _season_t < 1.0:
		_season_t = minf(1.0, _season_t + dt / maxf(0.001, SEASON_DURATION * transition_scale))
		_blend_season()
	if _weather_t < 1.0:
		_weather_t = minf(1.0, _weather_t + dt / maxf(0.001, WEATHER_DURATION * transition_scale))
		_blend_weather()

func _blend_season() -> void:
	var e: float = _season_t * _season_t * (3.0 - 2.0 * _season_t)
	for i in 4:
		season_weights[i] = lerpf(_season_from[i], _season_to[i], e)

func _blend_weather() -> void:
	var e: float = _weather_t * _weather_t * (3.0 - 2.0 * _weather_t)
	for i in 4:
		weather_weights[i] = lerpf(_weather_from[i], _weather_to[i], e)

func set_season(idx: int, instant: bool = false) -> bool:
	if idx < 0 or idx >= 4:
		return false
	season_target = idx
	if instant:
		var w := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
		w[idx] = 1.0
		season_weights = w
		_season_from = w.duplicate()
		_season_to = w.duplicate()
		_season_t = 1.0
	else:
		_season_from = season_weights.duplicate()
		var to := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
		to[idx] = 1.0
		_season_to = to
		_season_t = 0.0
	return true

func set_weather(idx: int, instant: bool = false) -> bool:
	if idx < 0 or idx >= 4:
		return false
	weather_target = idx
	if instant:
		var w := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
		w[idx] = 1.0
		weather_weights = w
		_weather_from = w.duplicate()
		_weather_to = w.duplicate()
		_weather_t = 1.0
	else:
		_weather_from = weather_weights.duplicate()
		var to := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
		to[idx] = 1.0
		_weather_to = to
		_weather_t = 0.0
	return true

func set_tod_preset(key: String, instant: bool = false, pause_auto: bool = true) -> bool:
	if not TOD_HOURS.has(key):
		return false
	if pause_auto:
		auto_cycle = false
	set_hour_target(float(TOD_HOURS[key]), instant)
	return true

func set_hour_target(target_hour: float, instant: bool = false) -> void:
	target_hour = fposmod(target_hour, 24.0)
	if instant:
		hour = target_hour
		_hour_tweening = false
		_hour_t = 1.0
	else:
		_hour_from = hour
		_hour_delta = wrapf(target_hour - hour, -12.0, 12.0)
		_hour_t = 0.0
		_hour_tweening = true

func set_hour_instant(h: float) -> void:
	hour = fposmod(h, 24.0)
	_hour_tweening = false
	_hour_t = 1.0

func tod_name() -> String:
	var h: float = fposmod(hour, 24.0)
	if h >= 5.0 and h < 8.5:
		return "dawn"
	if h >= 8.5 and h < 16.0:
		return "noon"
	if h >= 16.0 and h < 20.0:
		return "dusk"
	return "night"

func tod_display_name() -> String:
	return str(TOD_NAMES[TOD_KEYS.find(tod_name())])

func time_string() -> String:
	var h: float = fposmod(hour, 24.0)
	var hh: int = int(floor(h))
	var mm: int = int(floor((h - float(hh)) * 60.0))
	return "%02d:%02d" % [hh, mm]

# ---------------------------------------------------------------- 日/月与关键帧

func sun_vector() -> Vector3:
	var a: float = (fposmod(hour, 24.0) - 6.0) / 24.0 * TAU
	return Vector3(cos(a), sin(a), 0.32).normalized()

func moon_vector() -> Vector3:
	return -sun_vector()

func key_is_moon() -> bool:
	return sun_vector().y <= -0.15

func key_direction() -> Vector3:
	var s: Vector3 = sun_vector()
	if s.y > -0.15:
		return Vector3(s.x, maxf(s.y, 0.22), s.z).normalized()
	return Vector3(-s.x, maxf(-s.y, 0.35), -s.z).normalized()

func _day_float(field: String, h: float) -> float:
	var arr: Array = DAY_FLOATS[field]
	return _sample(arr, h)

func _day_color(field: String, h: float) -> Color:
	var arr: Array = DAY_COLORS[field]
	return _sample(arr, h)

func _sample(arr: Array, h: float) -> Variant:
	var hh: float = clampf(fposmod(h, 24.0), 0.0, 24.0)
	for i in range(DAY_HOURS.size() - 1):
		var h0: float = float(DAY_HOURS[i])
		var h1: float = float(DAY_HOURS[i + 1])
		if hh <= h1 or i == DAY_HOURS.size() - 2:
			var t: float = clampf((hh - h0) / maxf(0.001, h1 - h0), 0.0, 1.0)
			var e: float = t * t * (3.0 - 2.0 * t)
			if arr[0] is Color:
				return (arr[i] as Color).lerp(arr[i + 1] as Color, e)
			return lerpf(float(arr[i]), float(arr[i + 1]), e)
	return arr[0]

func _season_color(arr: Array) -> Color:
	var c: Color = Color(0, 0, 0, 1)
	for i in 4:
		var w: float = season_weights[i]
		var k: Color = arr[i]
		c = Color(c.r + k.r * w, c.g + k.g * w, c.b + k.b * w, 1.0)
	return c

func _season_float(arr: Array) -> float:
	var v: float = 0.0
	for i in 4:
		v += float(arr[i]) * season_weights[i]
	return v

func _season_vec3(arr: Array) -> Color:
	var c: Color = _season_color(arr)
	return Color(c.r, c.g, c.b, 1.0)

# 夏季阵雨的确定性闪电脉冲：周期 5.2 s，t≈1.0 主闪 + 两次余闪
func lightning_at(t: float) -> float:
	var summer_rain: float = season_weights[1] * weather_weights[1]
	if summer_rain < 0.05:
		return 0.0
	var phase: float = fposmod(t, 5.2)
	var f: float = 0.0
	f += exp(-pow((phase - 1.0) / 0.07, 2.0))
	f += 0.65 * exp(-pow((phase - 1.22) / 0.05, 2.0))
	f += 0.40 * exp(-pow((phase - 1.50) / 0.06, 2.0))
	return clampf(f * summer_rain, 0.0, 1.5)

# ---------------------------------------------------------------- 视觉参数

func compute_visuals() -> Dictionary:
	var h: float = fposmod(hour, 24.0)
	var svec: Vector3 = sun_vector()
	var key_dir: Vector3 = key_direction()
	var winter: float = season_weights[3]
	var rain: float = weather_weights[1]
	var snowfall: float = weather_weights[2]
	var wind: float = weather_weights[3]
	var cloud: float = clampf(rain * 0.75 + snowfall * 0.65 + wind * 0.15, 0.0, 1.0)

	var key_color: Color = _day_color("key_color", h)
	var key_energy: float = _day_float("key_energy", h) * (1.0 - cloud * 0.45)
	var ambient_energy: float = _day_float("ambient_energy", h) + cloud * 0.06
	var fog_density: float = _day_float("fog_density", h) + _season_float(FOG_ADD) \
		+ rain * 0.010 + snowfall * 0.014 + wind * 0.003
	fog_density = clampf(fog_density, 0.0, 0.05)
	var snow_cover: float = clampf(maxf(winter * 0.55, snowfall), 0.0, 1.0)
	var ice: float = clampf(winter, 0.0, 1.0)
	var lamp: float = _day_float("lamp", h)
	var firefly: float = _day_float("firefly", h) * (1.0 - snowfall * 0.8) * (1.0 - rain * 0.7)
	var star: float = _day_float("star", h) * (1.0 - cloud * 0.85)
	var moon_glow: float = _day_float("moon_glow", h) * (1.0 - cloud * 0.85)
	var sun_disc: float = smoothstep(-0.08, 0.06, svec.y) * (1.0 - cloud * 0.7)

	var spring: float = season_weights[0]
	var autumn: float = season_weights[2]
	var petal_amount: float = clampf(spring * (0.60 + wind * 0.60), 0.0, 1.0)
	var leaf_amount: float = clampf(autumn * (0.70 + wind * 0.70) + wind * 0.25, 0.0, 1.0)

	return {
		"hour": h,
		"tod": tod_name(),
		"tod_name": tod_display_name(),
		"time_str": time_string(),
		"season": season_target,
		"season_name": str(SEASON_NAMES[season_target]),
		"weather": weather_target,
		"weather_name": str(WEATHER_NAMES[weather_target]),
		"season_weights": season_weights.duplicate(),
		"weather_weights": weather_weights.duplicate(),
		# 昼夜
		"sun_dir": svec,
		"moon_dir": -svec,
		"key_dir": key_dir,
		"is_moon": key_is_moon(),
		"key_color": key_color,
		"key_energy": key_energy,
		"fill_dir": Vector3(-key_dir.x, 0.55, -key_dir.z).normalized(),
		"fill_color": _day_color("fill_color", h),
		"fill_energy": _day_float("fill_energy", h),
		"ambient_sky": _day_color("ambient_sky", h),
		"ambient_ground": _day_color("ambient_ground", h),
		"ambient_energy": ambient_energy,
		"top_energy": _day_float("top_energy", h),
		"sky_top": _day_color("sky_top", h),
		"sky_horizon": _day_color("sky_horizon", h),
		"sky_ground": _day_color("sky_ground", h),
		"fog_color": _day_color("fog_color", h),
		"fog_density": fog_density,
		"exposure": _day_float("exposure", h),
		"glow": _day_float("glow", h),
		"star": star,
		"moon_glow": moon_glow,
		"sun_disc": sun_disc,
		"lamp": lamp,
		"firefly": firefly,
		"vignette": _day_float("vignette", h),
		"saturation": _day_float("saturation", h),
		"contrast": _day_float("contrast", h),
		# 季节
		"leaf_a": _season_color(LEAF_A),
		"leaf_b": _season_color(LEAF_B),
		"leaf_blossom": _season_color(BLOSSOM),
		"blossom": _season_float(BLOSSOM_AMOUNT),
		"leaf_retention": _season_float(LEAF_RETENTION),
		"grass_target": _season_color(GRASS_TARGET),
		"ground_tint": _season_vec3(GROUND_TINT),
		"water_shallow": _season_color(WATER_SHALLOW),
		"water_deep": _season_color(WATER_DEEP),
		"flower_amount": _season_float(FLOWER_AMOUNT),
		"ice": ice,
		# 天气
		"rain": rain,
		"snowfall": snowfall,
		"wind": wind,
		"cloud": cloud,
		"snow_cover": snow_cover,
		"lightning": lightning_at(anim_clock),
		"petal_amount": petal_amount,
		"leaf_amount": leaf_amount,
	}
