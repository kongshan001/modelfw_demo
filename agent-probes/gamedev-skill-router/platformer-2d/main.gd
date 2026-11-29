extends Node2D

const PlayerScene := preload("res://player.tscn")
const ShakeCamera := preload("res://camera_shake.gd")

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("0e1720"))
	_make_platform(Vector2(0, 220), Vector2(420, 40), Color("26343b"))
	_make_platform(Vector2(200, 150), Vector2(120, 18), Color("385158"))
	_make_platform(Vector2(-210, 120), Vector2(110, 18), Color("385158"))

	var player := PlayerScene.instantiate() as ProbePlayer
	player.position = Vector2(-120, 150)
	add_child(player)

	var cam := Camera2D.new()
	cam.set_script(ShakeCamera)
	cam.position = Vector2(0, 150)
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 6.0
	add_child(cam)
	cam.make_current()

	player.landed.connect(func(impact: float) -> void:
		cam.add_trauma(clampf(impact / 900.0, 0.05, 0.6))
	)

	var label := Label.new()
	label.position = Vector2(16, 12)
	label.text = "A/D + Space: double jump, coyote time, jump buffer"
	add_child(label)

func _make_platform(center: Vector2, size: Vector2, color: Color) -> void:
	var body := StaticBody2D.new()
	body.position = center
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	body.add_child(shape)
	var visual := Polygon2D.new()
	visual.color = color
	visual.polygon = PackedVector2Array([
		Vector2(-size.x / 2.0, -size.y / 2.0),
		Vector2(size.x / 2.0, -size.y / 2.0),
		Vector2(size.x / 2.0, size.y / 2.0),
		Vector2(-size.x / 2.0, size.y / 2.0),
	])
	body.add_child(visual)
	add_child(body)
