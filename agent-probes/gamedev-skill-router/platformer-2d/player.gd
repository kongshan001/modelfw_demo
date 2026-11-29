extends CharacterBody2D
class_name ProbePlayer

## Platformer feel probe: double jump + coyote time + jump buffer.
## Routed by gamedev-router -> godot-2d-movement + platformer + game-feel.
## Tick stamps (not float countdowns) keep the grace windows stable at 60 Hz.

signal landed(impact_speed: float)
signal jumped(source: String)

@export var speed := 170.0
@export var jump_velocity := -390.0
@export var rise_gravity := 1150.0
@export var fall_gravity := 1900.0
@export var max_fall_speed := 720.0
@export var coyote_time := 0.10
@export var jump_buffer_time := 0.12
@export var max_jumps := 2
@export var jump_cut := 0.45

var jumps_used := 0
var last_jump_source := ""
var _tick := 0
var _last_ground_tick := -100000
var _last_press_tick := -100000
var _was_on_floor := false
var _coyote_ticks := 6
var _buffer_ticks := 7

func _ready() -> void:
	_ensure_actions()
	_coyote_ticks = maxi(1, roundi(coyote_time * Engine.physics_ticks_per_second))
	_buffer_ticks = maxi(1, roundi(jump_buffer_time * Engine.physics_ticks_per_second))

func _ensure_actions() -> void:
	_add_action_if_missing(&"jump", [KEY_SPACE, KEY_W, KEY_UP])
	_add_action_if_missing(&"move_left", [KEY_A, KEY_LEFT])
	_add_action_if_missing(&"move_right", [KEY_D, KEY_RIGHT])

func _add_action_if_missing(action: StringName, keys: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for key: Key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key
		InputMap.action_add_event(action, event)

func _physics_process(delta: float) -> void:
	var pressed := Input.is_action_just_pressed(&"jump")
	var released := Input.is_action_just_released(&"jump")
	var direction := Input.get_axis(&"move_left", &"move_right")
	step(delta, pressed, released, direction)

func step(delta: float, pressed: bool, released: bool, direction: float) -> void:
	_tick += 1
	if is_on_floor():
		_last_ground_tick = _tick
		jumps_used = 0
		if not _was_on_floor:
			landed.emit(absf(velocity.y))
	elif _was_on_floor and velocity.y >= 0.0:
		# First airborne tick after walking off: start the coyote window.
		_last_ground_tick = _tick

	if pressed:
		_last_press_tick = _tick

	var buffered := _tick - _last_press_tick <= _buffer_ticks
	var can_ground := _tick - _last_ground_tick <= _coyote_ticks

	if buffered and can_ground:
		_do_jump(&"ground")
	elif buffered and jumps_used < max_jumps:
		_do_jump(&"air")

	if released and velocity.y < 0.0:
		velocity.y *= jump_cut

	if not is_on_floor():
		var gravity := rise_gravity if velocity.y < 0.0 else fall_gravity
		velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)

	if direction != 0.0:
		velocity.x = move_toward(velocity.x, direction * speed, speed * 10.0 * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed * 12.0 * delta)

	move_and_slide()
	_was_on_floor = is_on_floor()

func _do_jump(source: String) -> void:
	velocity.y = jump_velocity
	jumps_used += 1
	last_jump_source = source
	_last_press_tick = -100000
	_last_ground_tick = -100000
	jumped.emit(source)
