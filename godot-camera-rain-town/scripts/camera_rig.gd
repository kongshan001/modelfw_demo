class_name RainCamera
extends Camera2D

# 相机：普通模式平移/缩放（WASD/拖拽/滚轮），调试模式拉远显示全镇，
# 并维护一个“虚拟镜头矩形”——它就是雨区的来源，可用 WASD/拖拽在全景里移动。

const VIEW := Vector2(640.0, 360.0)
const TOWN := Rect2(0.0, 0.0, 1600.0, 960.0)
const DEFAULT_CENTER := Vector2(812.0, 515.0)
const DEFAULT_ZOOM := 0.8
const MIN_ZOOM := 0.65
const MAX_ZOOM := 2.2
const OVERVIEW_MARGIN := 0.94

var target_center := DEFAULT_CENTER
var desired_zoom := DEFAULT_ZOOM
var debug := false
var virtual_rect := Rect2(DEFAULT_CENTER - VIEW * 0.5 / DEFAULT_ZOOM,
		VIEW / DEFAULT_ZOOM)
var paused := false

var _overview_center := TOWN.size * 0.5
var _overview_zoom := VIEW.x / TOWN.size.x
var _zoomed_once := false


func _ready() -> void:
	position = _clamp_center(target_center, desired_zoom)
	zoom = Vector2(desired_zoom, desired_zoom)
	virtual_rect = Rect2(_clamp_center(DEFAULT_CENTER, desired_zoom) - VIEW * 0.5 / desired_zoom,
			VIEW / desired_zoom)
	_clamp_virtual_rect()


func _process(delta: float) -> void:
	if paused:
		return
	var t := 1.0 - exp(-7.0 * delta)
	if debug:
		position = position.lerp(_overview_center, t)
		zoom = zoom.lerp(Vector2(_overview_zoom, _overview_zoom), t)
	else:
		position = position.lerp(_clamp_center(target_center, desired_zoom), t)
		zoom = zoom.lerp(Vector2(desired_zoom, desired_zoom), t)


func move_pan(dir: Vector2, delta: float, fast := false) -> void:
	if dir == Vector2.ZERO:
		return
	var speed := 390.0 if not fast else 760.0
	if debug:
		virtual_rect.position += dir * speed * delta
		_clamp_virtual_rect()
	else:
		target_center += dir * speed * delta / maxf(zoom.x, 0.4)
		target_center = _clamp_center(target_center, desired_zoom)


func pan_screen(delta_screen: Vector2, display_scale: float) -> void:
	# 普通模式：内容跟着鼠标走；调试模式：拖动黄色虚拟镜头框。
	if debug:
		var world_delta := delta_screen / maxf(0.001, display_scale * zoom.x)
		virtual_rect.position += world_delta
		_clamp_virtual_rect()
	else:
		var world_delta := delta_screen / maxf(0.001, display_scale * zoom.x)
		target_center -= world_delta
		target_center = _clamp_center(target_center, desired_zoom)


func zoom_by(factor: float) -> void:
	if debug:
		return
	desired_zoom = clampf(desired_zoom * factor, MIN_ZOOM, MAX_ZOOM)
	target_center = _clamp_center(target_center, desired_zoom)


func set_normal_state(center: Vector2, z: float, instant := false) -> void:
	debug = false
	desired_zoom = clampf(z, MIN_ZOOM, MAX_ZOOM)
	target_center = _clamp_center(center, desired_zoom)
	if instant:
		position = target_center
		zoom = Vector2(desired_zoom, desired_zoom)


func set_debug(value: bool, instant := false) -> void:
	if value == debug:
		if instant:
			snap()
		return
	if value:
		# 进入全景：虚拟镜头框 = 当前普通相机视口
		virtual_rect = visible_rect_now()
		debug = true
		_clamp_virtual_rect()
	else:
		debug = false
		target_center = _clamp_center(virtual_rect.get_center(), desired_zoom)
	if instant:
		snap()


func snap() -> void:
	if debug:
		position = _overview_center
		zoom = Vector2(_overview_zoom, _overview_zoom)
	else:
		position = _clamp_center(target_center, desired_zoom)
		zoom = Vector2(desired_zoom, desired_zoom)


func set_virtual_center(center: Vector2, size := Vector2.ZERO) -> void:
	var rect_size := size if size != Vector2.ZERO else virtual_rect.size
	virtual_rect = Rect2(center - rect_size * 0.5, rect_size)
	_clamp_virtual_rect()


func visible_rect_now() -> Rect2:
	var size := VIEW / maxf(0.001, zoom.x)
	return Rect2(position - size * 0.5, size).intersection(TOWN)


func rain_rect() -> Rect2:
	if debug:
		return virtual_rect.intersection(TOWN)
	return visible_rect_now()


func frame_rect() -> Rect2:
	return virtual_rect.intersection(TOWN)


func overview_zoom() -> float:
	return _overview_zoom


func _clamp_center(center: Vector2, z: float) -> Vector2:
	var half := VIEW * 0.5 / maxf(0.001, z)
	if half.x * 2.0 >= TOWN.size.x:
		center.x = TOWN.size.x * 0.5
	else:
		center.x = clampf(center.x, half.x, TOWN.size.x - half.x)
	if half.y * 2.0 >= TOWN.size.y:
		center.y = TOWN.size.y * 0.5
	else:
		center.y = clampf(center.y, half.y, TOWN.size.y - half.y)
	return center


func _clamp_virtual_rect() -> void:
	var sz := Vector2(minf(virtual_rect.size.x, TOWN.size.x), minf(virtual_rect.size.y, TOWN.size.y))
	var pos := Vector2(
		clampf(virtual_rect.position.x, 0.0, TOWN.size.x - sz.x),
		clampf(virtual_rect.position.y, 0.0, TOWN.size.y - sz.y))
	virtual_rect = Rect2(pos, sz)
