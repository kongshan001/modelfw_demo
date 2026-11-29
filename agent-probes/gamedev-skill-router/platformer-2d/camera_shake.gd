extends Camera2D

## game-feel: trauma-squared screen shake, real-time decay during hit-stop.
## Offset is visual only; it never moves the simulation.

@export var decay := 1.4
@export var max_offset := Vector2(7, 5)
@export var max_roll := 0.05
@export var strength := 1.0

var trauma := 0.0
var _time := 0.0

func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)

func _process(delta: float) -> void:
	if trauma <= 0.0:
		offset = Vector2.ZERO
		rotation = 0.0
		return
	var real_delta := delta / maxf(Engine.time_scale, 0.001)
	trauma = maxf(trauma - decay * real_delta, 0.0)
	var shake := trauma * trauma * strength
	_time += real_delta * 28.0
	offset = Vector2(
		max_offset.x * shake * sin(_time * 1.7),
		max_offset.y * shake * sin(_time * 2.3)
	)
	rotation = max_roll * shake * sin(_time * 1.1)
	if trauma <= 0.0:
		offset = Vector2.ZERO
		rotation = 0.0
