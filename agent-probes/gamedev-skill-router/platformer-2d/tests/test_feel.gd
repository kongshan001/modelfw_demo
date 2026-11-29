extends SceneTree

## Headless acceptance for the platformer blind test.
## Run: godot --headless --path . --script res://tests/test_feel.gd

const PlayerScene := preload("res://player.tscn")
const ShakeCamera := preload("res://camera_shake.gd")

var passed := 0
var failed := 0

func _initialize() -> void:
	await process_frame
	Engine.physics_ticks_per_second = 60
	await test_double_jump()
	await test_coyote_time()
	await test_jump_buffer()
	await test_camera_shake()
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)

func check(condition: bool, label: String) -> void:
	if condition:
		passed += 1
		print("PASS ", label)
	else:
		failed += 1
		print("FAIL ", label)
		push_error("FAIL " + label)

func frames(count: int) -> void:
	for _i in count:
		await physics_frame

func press(action: StringName, hold_frames: int = 1) -> void:
	Input.action_press(action)
	await physics_frame
	for _i in maxi(0, hold_frames - 1):
		await physics_frame
	Input.action_release(action)
	await physics_frame

func make_world(floor_width := 420.0, player_y := 100.0) -> Node2D:
	var world := Node2D.new()
	var floor_body := StaticBody2D.new()
	floor_body.position = Vector2(0, 220)
	var collision := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(floor_width, 40)
	collision.shape = rect
	floor_body.add_child(collision)
	world.add_child(floor_body)
	var player := PlayerScene.instantiate() as ProbePlayer
	player.position = Vector2(0, player_y)
	world.add_child(player)
	root.add_child(world)
	return world

func test_double_jump() -> void:
	var world := make_world()
	await frames(20)
	var player := world.get_node("Player") as ProbePlayer
	check(player.is_on_floor(), "double jump: spawn lands")
	var start_y := player.position.y
	await press(&"jump")
	await frames(4)
	check(player.jumps_used == 1, "double jump: ground jump counts 1")
	check(player.velocity.y < 0.0, "double jump: rising after ground jump")
	await frames(8)
	await press(&"jump")
	await frames(2)
	check(player.jumps_used == 2, "double jump: air jump counts 2")
	check(player.velocity.y < 0.0, "double jump: air jump resets upward speed")
	await press(&"jump")
	await frames(2)
	check(player.jumps_used == 2, "double jump: third press blocked")
	check(player.position.y < start_y, "double jump: gained height")
	world.queue_free()
	await physics_frame

func test_coyote_time() -> void:
	# Within the 6-tick window.
	var world := make_world(120.0, 100.0)
	await frames(20)
	var player := world.get_node("Player") as ProbePlayer
	player.max_jumps = 1
	Input.action_press(&"move_right")
	var left_floor := false
	for _i in 120:
		await physics_frame
		if not player.is_on_floor():
			left_floor = true
			break
	Input.action_release(&"move_right")
	check(left_floor, "coyote: walked off ledge")
	player.velocity.y = 0.0
	await frames(2)
	await press(&"jump")
	await frames(2)
	check(player.jumps_used == 1, "coyote: jump accepted inside window")
	check(player.last_jump_source == "ground", "coyote: classified as ground jump")
	world.queue_free()
	await physics_frame

	# After the 6-tick window.
	var world2 := make_world(120.0, 100.0)
	await frames(20)
	var player2 := world2.get_node("Player") as ProbePlayer
	player2.max_jumps = 1
	Input.action_press(&"move_right")
	var left_floor2 := false
	for _i in 120:
		await physics_frame
		if not player2.is_on_floor():
			left_floor2 = true
			break
	Input.action_release(&"move_right")
	check(left_floor2, "coyote: walked off ledge (expiry case)")
	player2.jumps_used = player2.max_jumps # exhaust air jumps so only coyote could fire
	await frames(12)
	await press(&"jump")
	await frames(2)
	check(player2.jumps_used == player2.max_jumps, "coyote: expired press rejected")
	check(player2.velocity.y >= 0.0, "coyote: still falling after expired press")
	world2.queue_free()
	await physics_frame

func test_jump_buffer() -> void:
	var world := make_world(420.0, 0.0)
	await frames(2)
	var player := world.get_node("Player") as ProbePlayer
	player.jumps_used = player.max_jumps # no air jumps left
	while player.global_position.y < 170.0:
		await physics_frame
	check(not player.is_on_floor(), "buffer: pressed before landing")
	await press(&"jump")
	var fired := false
	for _i in 60:
		await physics_frame
		if player.last_jump_source == "ground":
			fired = true
			break
	check(fired, "buffer: jump fired on landing")
	check(player.jumps_used == 1, "buffer: landing jump consumed one")
	world.queue_free()
	await physics_frame

func test_camera_shake() -> void:
	var cam := Camera2D.new()
	cam.set_script(ShakeCamera)
	root.add_child(cam)
	await process_frame
	cam.add_trauma(0.6)
	await process_frame
	check(cam.trauma > 0.0, "shake: trauma set")
	check(cam.offset.length() > 0.0, "shake: offset applied")
	for _i in 180:
		await process_frame
	check(cam.trauma == 0.0, "shake: decays to zero")
	check(cam.offset == Vector2.ZERO, "shake: offset resets")
	cam.queue_free()
	await process_frame
