extends Control

# 主控：扫描角积分、目标命中时间、指数余辉、uniform 推送与步骤/配色接线。
# 雷达底、扫描束、拖尾和 blip 的绘制全部在 radar_scan.gdshader 中；
# 本脚本只负责局部坐标之外的状态：命中时间、寿命、目标组和 UI 同步。

signal state_changed

const TARGET_LIMIT := 16
const HIT_FLASH_TIME := 0.22
const STAGE0_ANGLE := 0.7853981634
const GROUP_FACTORS := [0.6, 1.0, 1.7]
const GROUP_NAMES := ["A", "B", "C"]

# [角度(度), 半径(0–1), 目标组]
const TARGET_LAYOUT := [
	[28.0, 0.63, 0],
	[74.0, 0.36, 1],
	[118.0, 0.80, 2],
	[152.0, 0.49, 0],
	[196.0, 0.66, 1],
	[232.0, 0.31, 2],
	[268.0, 0.87, 0],
	[305.0, 0.55, 1],
	[341.0, 0.42, 0],
	[12.0, 0.89, 2],
	[58.0, 0.75, 1],
	[96.0, 0.26, 0],
	[174.0, 0.72, 2],
	[214.0, 0.45, 1],
	[250.0, 0.82, 0],
	[288.0, 0.60, 2],
]

const DEFAULT_PARAMS := {
	"speed": 0.18,        # 转/秒
	"lifetime": 2.0,      # 基准余辉寿命（秒）
	"tail_len": 1.05,     # 拖尾长度（弧度）
	"tail_width": 0.42,   # 拖尾可见宽度（弧度）
	"beam_width": 0.05,   # 扫描束半宽（弧度）
	"tail_softness": 0.55,
}
const PARAM_RANGES := {
	"speed": Vector2(0.05, 0.60),
	"lifetime": Vector2(0.4, 6.0),
	"tail_len": Vector2(0.0, 2.6),
	"tail_width": Vector2(0.05, 2.5),
	"beam_width": Vector2(0.015, 0.14),
	"tail_softness": Vector2(0.1, 1.0),
}
const TARGET_COUNT_OPTIONS := [4, 8, 12, 16]

const STEPS := [
	{"name": "静止束", "short": "① 静止束",
			"desc": "扫描束固定在 45°。先看雷达底、同心环与角度窗口的形状。"},
	{"name": "时间旋转", "short": "② 旋转",
			"desc": "θ = time × speed × 2π。把像素旋进扫描局部坐标，光束随时间扫过圆盘。"},
	{"name": "局部坐标", "short": "③ 局部",
			"desc": "以雷达中心为原点，q = rotateUV(p, −θ)。网格与 q 轴随光束一起旋转。"},
	{"name": "命中时间", "short": "④ 命中",
			"desc": "扫描束扫过目标角度的瞬间记录 hitTime；命中后目标保持亮起，闪光环向外扩散。"},
	{"name": "指数衰减", "short": "⑤ 衰减",
			"desc": "亮度 = exp(−(now − hitTime) / 寿命)。三组目标寿命不同，未被再次扫到也继续衰减。"},
	{"name": "扫光拖尾", "short": "⑥ 拖尾",
			"desc": "全功能：束后扇形拖尾 exp(−behind / 拖尾长度)，与目标余辉分层叠加。"},
]

const PALETTES := [
	{
		"name": "青绿",
		"bg_top": Color(0.012, 0.035, 0.050, 1.0),
		"bg_bottom": Color(0.002, 0.008, 0.012, 1.0),
		"disc": Color(0.018, 0.075, 0.080, 1.0),
		"grid": Color(0.20, 0.62, 0.58, 1.0),
		"beam": Color(0.48, 1.0, 0.86, 1.0),
		"tail": Color(0.06, 0.72, 0.56, 1.0),
		"accent": Color(0.72, 1.0, 0.92, 1.0),
		"group_a": Color(0.55, 1.0, 0.84, 1.0),
		"group_b": Color(1.0, 0.82, 0.46, 1.0),
		"group_c": Color(0.74, 0.64, 1.0, 1.0),
	},
	{
		"name": "琥珀",
		"bg_top": Color(0.055, 0.030, 0.010, 1.0),
		"bg_bottom": Color(0.012, 0.006, 0.003, 1.0),
		"disc": Color(0.100, 0.055, 0.018, 1.0),
		"grid": Color(0.72, 0.48, 0.20, 1.0),
		"beam": Color(1.0, 0.84, 0.42, 1.0),
		"tail": Color(0.92, 0.42, 0.08, 1.0),
		"accent": Color(1.0, 0.92, 0.62, 1.0),
		"group_a": Color(1.0, 0.86, 0.42, 1.0),
		"group_b": Color(1.0, 0.55, 0.30, 1.0),
		"group_c": Color(0.58, 0.82, 1.0, 1.0),
	},
]

var params: Dictionary = DEFAULT_PARAMS.duplicate()
var step := 5
var palette_index := 0
var paused := false
var time_value := 0.0
var sweep_radians := 0.0
var group_count := 3
var target_count := 12
var direction := 1  # +1 逆时针，-1 顺时针
var hits_total := 0
var last_hit_index := -1

var target_states: Array[Dictionary] = []
var active_indices: PackedInt32Array = PackedInt32Array()
var _active_mask: Array[bool] = []
var _ui_visible := true

@onready var _radar: ColorRect = $Radar
@onready var _hud = $HUD
var _material: ShaderMaterial


func _ready() -> void:
	_radar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = _radar.material as ShaderMaterial
	_build_targets()
	hud_setup()
	get_viewport().size_changed.connect(_update_geometry)
	_update_geometry()
	_apply_palette()
	_apply_step_flags()
	_rebuild_active()
	_update_hits_from_sweep()
	_update_visuals()
	_push_uniforms()
	print("RADAR_SCAN_READY step=%d targets=%d palette=%s shader=%s" % [
			step, target_count, PALETTES[palette_index]["name"],
			"ok" if _material != null and _material.shader != null else "missing"])


func hud_setup() -> void:
	if _hud != null and _hud.has_method("setup"):
		_hud.setup(self)


func _process(delta: float) -> void:
	if paused:
		if _hud != null:
			_hud.tick(delta)
		return
	advance(delta)


func advance(delta: float) -> void:
	var dt := maxf(delta, 0.0)
	time_value += dt
	if step >= 1:
		sweep_radians += TAU * float(params["speed"]) * float(direction) * dt
	_update_hits_from_sweep()
	_update_visuals()
	_push_uniforms()
	if _hud != null:
		_hud.tick(dt)


func _build_targets() -> void:
	target_states.clear()
	_active_mask.clear()
	for i in TARGET_LIMIT:
		var row: Array = TARGET_LAYOUT[i]
		var a := deg_to_rad(float(row[0]))
		var radius := float(row[1])
		var group := int(row[2])
		target_states.append({
			"index": i,
			"name": "T%02d" % (i + 1),
			"angle": a,
			"radius": radius,
			"group": group,
			"pos": Vector2(cos(a), sin(a)) * radius,
			"hit_time": -1.0,
			"age": -1.0,
			"glow": 0.0,
			"flash": 0.0,
			"last_rev": -1,
			"active": false,
		})
		_active_mask.append(false)


func _rebuild_active() -> void:
	active_indices = PackedInt32Array()
	for i in TARGET_LIMIT:
		_active_mask[i] = false
	for i in TARGET_LIMIT:
		if int(target_states[i]["group"]) >= group_count:
			continue
		if active_indices.size() >= target_count:
			break
		active_indices.append(i)
		_active_mask[i] = true
	for i in TARGET_LIMIT:
		target_states[i]["active"] = _active_mask[i]


# 命中时间：扫描角每越过一次「目标角 + k·2π」就刷新 hitTime。
# 用解析式回推本次命中的精确时间，低帧率或大步长也不会漏记。
func _update_hits_from_sweep() -> void:
	var speed := float(params["speed"])
	var omega := TAU * speed
	var progress := sweep_radians * float(direction)
	for i in TARGET_LIMIT:
		var st: Dictionary = target_states[i]
		if step < 3 or omega <= 0.0001 or not _active_mask[i]:
			st["hit_time"] = -1.0
			st["last_rev"] = -1
			continue
		var ta := float(st["angle"])
		# 顺时针时，目标在“反向角”上被扫过；progress 始终单调增长。
		var offset := fposmod(ta * float(direction), TAU)
		var revs := (progress - offset) / TAU
		if revs < 0.0:
			st["hit_time"] = -1.0
			st["last_rev"] = -1
			continue
		var k := int(floor(revs))
		var crossing := offset + float(k) * TAU
		var hit_time := time_value - (progress - crossing) / omega
		st["hit_time"] = hit_time
		if k > int(st["last_rev"]):
			st["last_rev"] = k
			hits_total += 1
			last_hit_index = i


func _update_visuals() -> void:
	var base_life := float(params["lifetime"])
	for i in TARGET_LIMIT:
		var st: Dictionary = target_states[i]
		if step < 3 or not _active_mask[i] or float(st["hit_time"]) < 0.0:
			st["glow"] = 0.0
			st["flash"] = 0.0
			st["age"] = -1.0
			continue
		var age := maxf(time_value - float(st["hit_time"]), 0.0)
		st["age"] = age
		if step == 3:
			# 命中时间步骤：先隔离“扫到就亮”，暂不衰减。
			st["glow"] = 1.0
		else:
			var life := base_life * float(GROUP_FACTORS[int(st["group"])])
			st["glow"] = exp(-age / maxf(life, 0.001))
		st["flash"] = exp(-age / HIT_FLASH_TIME)


func _push_uniforms() -> void:
	if _material == null:
		return
	_material.set_shader_parameter("u_time", time_value)
	_material.set_shader_parameter("u_angle", get_render_angle())
	_material.set_shader_parameter("u_beam_width", float(params["beam_width"]))
	_material.set_shader_parameter("u_tail_len", float(params["tail_len"]))
	_material.set_shader_parameter("u_tail_width", float(params["tail_width"]))
	_material.set_shader_parameter("u_tail_softness", float(params["tail_softness"]))
	_material.set_shader_parameter("u_direction", float(direction))

	var pos := PackedVector2Array()
	var glow := PackedFloat32Array()
	var flash := PackedFloat32Array()
	var group := PackedFloat32Array()
	pos.resize(TARGET_LIMIT)
	glow.resize(TARGET_LIMIT)
	flash.resize(TARGET_LIMIT)
	group.resize(TARGET_LIMIT)
	var n := 0
	for i in active_indices:
		var st: Dictionary = target_states[i]
		pos[n] = st["pos"]
		glow[n] = float(st["glow"])
		flash[n] = float(st["flash"])
		group[n] = float(st["group"])
		n += 1
	_material.set_shader_parameter("u_target_count", n)
	_material.set_shader_parameter("u_target_pos", pos)
	_material.set_shader_parameter("u_target_glow", glow)
	_material.set_shader_parameter("u_target_flash", flash)
	_material.set_shader_parameter("u_target_group", group)


func _update_geometry() -> void:
	if _material == null:
		return
	var vs := get_viewport().get_visible_rect().size
	var radius: float
	var center: Vector2
	if _ui_visible:
		radius = minf(vs.x * 0.29, vs.y * 0.42)
		center = Vector2(vs.x * 0.37, vs.y * 0.54)
	else:
		# 隐藏 UI 的纯视觉模式：雷达回到画面正中。
		radius = minf(vs.x * 0.40, vs.y * 0.44)
		center = Vector2(vs.x * 0.50, vs.y * 0.50)
	_material.set_shader_parameter("u_resolution", vs)
	_material.set_shader_parameter("u_center", center)
	_material.set_shader_parameter("u_radius", radius)


func _apply_palette() -> void:
	if _material == null:
		return
	var pal: Dictionary = PALETTES[palette_index]
	for key in ["bg_top", "bg_bottom", "disc", "grid", "beam", "tail",
			"accent", "group_a", "group_b", "group_c"]:
		_material.set_shader_parameter("u_" + key, pal[key])


func _apply_step_flags() -> void:
	if _material == null:
		return
	_material.set_shader_parameter("u_local_on", step == 2)
	_material.set_shader_parameter("u_tail_on", step == 5)


# ── 对外状态与操作 ───────────────────────────────────────────────

func get_render_angle() -> float:
	if step == 0:
		return STAGE0_ANGLE
	return fposmod(sweep_radians, TAU)


func get_angle_deg() -> float:
	return rad_to_deg(fposmod(get_render_angle(), TAU))


func get_period() -> float:
	return 1.0 / maxf(float(params["speed"]), 0.0001)


func target_lifetime(index: int) -> float:
	var group := int(target_states[index]["group"])
	return float(params["lifetime"]) * float(GROUP_FACTORS[group])


func get_active_targets() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in active_indices:
		out.append(target_states[i])
	return out


func set_param(key: String, value: float) -> void:
	if not params.has(key):
		return
	var rng: Vector2 = PARAM_RANGES[key]
	params[key] = clampf(value, rng.x, rng.y)
	_update_hits_from_sweep()
	_update_visuals()
	_push_uniforms()
	state_changed.emit()


func get_param(key: String) -> float:
	return float(params.get(key, 0.0))


func set_step(index: int) -> void:
	step = clampi(index, 0, STEPS.size() - 1)
	_apply_step_flags()
	_update_hits_from_sweep()
	_update_visuals()
	_push_uniforms()
	state_changed.emit()


func set_paused(value: bool) -> void:
	paused = value
	state_changed.emit()


func toggle_pause() -> void:
	set_paused(not paused)


func reset_demo() -> void:
	time_value = 0.0
	sweep_radians = 0.0
	hits_total = 0
	last_hit_index = -1
	for i in TARGET_LIMIT:
		var st: Dictionary = target_states[i]
		st["hit_time"] = -1.0
		st["age"] = -1.0
		st["glow"] = 0.0
		st["flash"] = 0.0
		st["last_rev"] = -1
	_update_hits_from_sweep()
	_update_visuals()
	_push_uniforms()
	state_changed.emit()


func set_palette(index: int) -> void:
	palette_index = posmod(index, PALETTES.size())
	_apply_palette()
	state_changed.emit()


func cycle_palette() -> void:
	set_palette(palette_index + 1)


func set_group_count(value: int) -> void:
	group_count = clampi(value, 1, 3)
	_rebuild_active()
	_update_hits_from_sweep()
	_update_visuals()
	_push_uniforms()
	state_changed.emit()


func set_target_count(value: int) -> void:
	target_count = clampi(value, 4, TARGET_LIMIT)
	_rebuild_active()
	_update_hits_from_sweep()
	_update_visuals()
	_push_uniforms()
	state_changed.emit()


func set_direction(value: int) -> void:
	direction = 1 if value >= 0 else -1
	_update_hits_from_sweep()
	_update_visuals()
	_push_uniforms()
	state_changed.emit()


func toggle_direction() -> void:
	set_direction(-direction)


func set_ui_visible(value: bool) -> void:
	_ui_visible = value
	if _hud != null:
		_hud.set_ui_visible(value)
	_update_geometry()


func is_ui_visible() -> bool:
	return _ui_visible


func set_ui_scale(scale: float) -> void:
	if _hud != null:
		_hud.set_ui_scale(scale)


# 截图/录制用：把扫描角直接定到给定时间，并按解析式重算全部命中时间。
func set_time_override(t: float) -> void:
	time_value = maxf(t, 0.0)
	if step >= 1:
		sweep_radians = TAU * float(params["speed"]) * float(direction) * time_value
	_update_hits_from_sweep()
	_update_visuals()
	_push_uniforms()
	state_changed.emit()


func get_state() -> Dictionary:
	var group_lifetimes: Array[float] = []
	for f in GROUP_FACTORS:
		group_lifetimes.append(float(params["lifetime"]) * float(f))
	return {
		"time": time_value,
		"sweep": sweep_radians,
		"angle": get_render_angle(),
		"angle_deg": get_angle_deg(),
		"period": get_period(),
		"speed": float(params["speed"]),
		"step": step,
		"step_name": STEPS[step]["name"],
		"step_short": STEPS[step]["short"],
		"step_desc": STEPS[step]["desc"],
		"paused": paused,
		"palette": palette_index,
		"palette_name": PALETTES[palette_index]["name"],
		"params": params.duplicate(),
		"group_count": group_count,
		"target_count": target_count,
		"direction": direction,
		"direction_name": "逆时针" if direction > 0 else "顺时针",
		"active_count": active_indices.size(),
		"targets": target_states.duplicate(true),
		"active_indices": active_indices.duplicate(),
		"group_lifetimes": group_lifetimes,
		"hits_total": hits_total,
		"last_hit": last_hit_index,
		"ui_visible": _ui_visible,
	}


func get_hud():
	return _hud


func get_shader_material() -> ShaderMaterial:
	return _material


func get_shader() -> Shader:
	return _material.shader if _material != null else null


func get_radar_size() -> Vector2:
	return get_viewport().get_visible_rect().size


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_SPACE:
			toggle_pause()
		KEY_R:
			reset_demo()
		KEY_C:
			cycle_palette()
		KEY_D:
			toggle_direction()
		KEY_H:
			set_ui_visible(not _ui_visible)
		KEY_1:
			set_step(0)
		KEY_2:
			set_step(1)
		KEY_3:
			set_step(2)
		KEY_4:
			set_step(3)
		KEY_5:
			set_step(4)
		KEY_6:
			set_step(5)
