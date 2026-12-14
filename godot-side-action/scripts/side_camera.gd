class_name SideCamera
extends Camera2D

# 平滑跟随 + 前瞻（lookahead） + 轻微震屏（trauma² × 正弦叠加，真实时间衰减） + 推近 punch。
# 位置/偏移只做表现，不影响逻辑；HUD 在独立 CanvasLayer，不随震屏抖动。

const BASE_Y := 380.0
const LOOKAHEAD := 76.0
const MAX_OFFSET := Vector2(26.0, 18.0)
const DECAY := 2.0

var pos: Vector2 = Vector2(640.0, BASE_Y)
var trauma: float = 0.0
var zoom_scale: float = 1.0
var zoom_target: float = 1.0
var screen_offset: Vector2 = Vector2.ZERO
var _t: float = 0.0


func _ready() -> void:
	make_current()
	position = pos


func snap(x: float, y: float = BASE_Y) -> void:
	pos = Vector2(clampf(x, 640.0, SideData.STAGE_W - 640.0), clampf(y, 300.0, 440.0))
	trauma = 0.0
	screen_offset = Vector2.ZERO
	zoom_scale = 1.0
	zoom_target = 1.0
	position = pos
	offset = Vector2.ZERO
	zoom = Vector2.ONE


func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func punch_zoom(amount: float) -> void:
	zoom_target = maxf(zoom_target, 1.0 + amount)
	zoom_scale = maxf(zoom_scale, 1.0 + amount * 0.55)


func target_for(player: SidePlayer) -> Vector2:
	var look: float = float(player.facing) * LOOKAHEAD + clampf(player.vx * 0.09, -56.0, 56.0)
	var tx: float = player.position.x + look
	var ty: float = BASE_Y + clampf((player.position.y - SideData.GROUND_Y) * 0.22, -44.0, 18.0)
	return Vector2(clampf(tx, 640.0, SideData.STAGE_W - 640.0), clampf(ty, 300.0, 440.0))


func advance(dt: float, target: Vector2) -> void:
	var k: float = 1.0 - exp(-6.5 * dt)
	pos = pos.lerp(target, k)
	pos.x = clampf(pos.x, 640.0, SideData.STAGE_W - 640.0)
	pos.y = clampf(pos.y, 300.0, 440.0)
	_t += dt
	trauma = maxf(trauma - DECAY * dt, 0.0)
	var s: float = trauma * trauma
	if s > 0.0001:
		screen_offset = Vector2(
			MAX_OFFSET.x * s * sin(_t * 41.0),
			MAX_OFFSET.y * s * sin(_t * 57.0 + 1.3)
		)
	else:
		screen_offset = Vector2.ZERO
	zoom_scale = lerpf(zoom_scale, zoom_target, 1.0 - exp(-11.0 * dt))
	zoom_target = lerpf(zoom_target, 1.0, 1.0 - exp(-5.0 * dt))
	zoom = Vector2(zoom_scale, zoom_scale)
	position = pos
	offset = screen_offset


func shake_state() -> float:
	return trauma * trauma
