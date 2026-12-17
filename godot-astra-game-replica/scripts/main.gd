extends Node3D
# 《星火暖屿》主控：程序化组装场景 → 输入 → sim.tick → 视图 / HUD / 音效 / 相机。
# 逻辑全部在 game_sim.gd；本文件只做接线。
# 运行参数：`-- --autoplay` 进入 bot 自动演示（录屏用）；截图/探针工具用 enable_bot() 接管输入。

const GameSim = preload("res://scripts/game_sim.gd")
const WorldView = preload("res://scripts/world_view.gd")
const CharacterView = preload("res://scripts/character_view.gd")
const Hud = preload("res://scripts/hud.gd")
const Sfx = preload("res://scripts/sfx.gd")
const AutoBot = preload("res://tools/autoplay_bot.gd")

var sim: RefCounted
var world: Node3D
var character: Node3D
var cam: Camera3D
var hud: Control
var hud_layer: CanvasLayer
var sfx: Node
var bot: RefCounted = null
var autoplay: bool = false

var _t: float = 0.0
var _mode_t: float = 0.0
var _last_mode: int = -1
var _cam_pos := Vector3(0.0, 17.0, 12.0)
var _cam_target := Vector3(0.0, 0.4, 0.4)
var _cam_init: bool = false
var _shake: float = 0.0
var _flash: float = 0.0
var _auto_quit_t: float = 0.0

# 输入（键盘边沿 + 鼠标点击）
var _prev_keys: Dictionary = {}
var _mouse_action_held: bool = false
var _click_action: bool = false
var _click_pause: bool = false
var _click_exit: bool = false
var _click_restart: bool = false
var _click_pull_l: bool = false
var _click_pull_r: bool = false
var _clicked_pos := Vector2.ZERO


func _ready() -> void:
	sim = GameSim.new()
	world = WorldView.new()
	world.name = "World"
	add_child(world)
	world.build(sim)

	character = CharacterView.new()
	character.name = "Character"
	add_child(character)
	character.build()
	world.character = character

	cam = Camera3D.new()
	cam.name = "Camera"
	cam.fov = 34.0
	cam.near = 0.3
	cam.far = 160.0
	add_child(cam)
	cam.current = true

	hud_layer = CanvasLayer.new()
	hud_layer.layer = 10
	add_child(hud_layer)
	hud = Hud.new()
	hud.name = "HUD"
	hud_layer.add_child(hud)
	hud.setup(sim, world, cam)

	sfx = Sfx.new()
	sfx.name = "Sfx"
	add_child(sfx)

	var args: PackedStringArray = OS.get_cmdline_user_args()
	if "--autoplay" in args:
		autoplay = true
		bot = AutoBot.new()
	_last_mode = int(sim.mode)
	_update_camera(0.016, true)


func enable_bot(bot_ref: RefCounted) -> void:
	bot = bot_ref
	autoplay = true


func debug_set_player(x: float, z: float) -> void:
	sim.pos = Vector2(x, z)
	sim.moving = false
	sim.bob_phase = 0.0


func debug_snap_camera() -> void:
	_update_camera(0.016, true)


func _process(delta: float) -> void:
	_t += delta
	_mode_t += delta
	if int(sim.mode) != _last_mode:
		_last_mode = int(sim.mode)
		_mode_t = 0.0
		if _last_mode == GameSim.Mode.FIRE or _last_mode == GameSim.Mode.FISH or _last_mode == GameSim.Mode.BUILD:
			_flash = 1.0
		if autoplay:
			print("[auto] t=%.2f -> mode %d  score=%d" % [_t, _last_mode, int(sim.score)])

	var inp: Dictionary
	if autoplay and bot != null:
		inp = bot.decide(sim, delta)
		_consume_click_flags()
		if bool(bot.get("finished")):
			_auto_quit_t += delta
			if _auto_quit_t > 0.3:
				if autoplay:
					print("[auto] finished t=%.2f score=%d scatter=%d catches=%d" % [_t, int(sim.score), int(sim.scatter_count), int(sim.fish_catches)])
				get_tree().quit()
				return
	else:
		inp = _gather_input()

	sim.tick(delta, inp)
	_handle_events()
	world.update(delta, sim)
	character.update(delta, sim)
	_update_camera(delta, false)
	_flash = maxf(0.0, _flash - delta * 4.5)
	_shake = maxf(0.0, _shake - delta * 5.0)
	if hud != null:
		hud.flash = _flash
		hud.queue_redraw()


# ── 输入 ──────────────────────────────────────────────────────────
func _key_edge(key: int) -> bool:
	var now: bool = Input.is_key_pressed(key)
	var was: bool = bool(_prev_keys.get(key, false))
	_prev_keys[key] = now
	return now and not was


func _gather_input() -> Dictionary:
	var move := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move.y += 1.0
	if move.length() > 1.0:
		move = move.normalized()

	var e_edge: bool = _key_edge(KEY_E)
	var sp_edge: bool = _key_edge(KEY_SPACE)
	var a_edge: bool = _key_edge(KEY_A) or _key_edge(KEY_LEFT)
	var d_edge: bool = _key_edge(KEY_D) or _key_edge(KEY_RIGHT)
	var esc_edge: bool = _key_edge(KEY_ESCAPE)
	var r_edge: bool = _key_edge(KEY_R)
	var n1: bool = _key_edge(KEY_1)
	var n2: bool = _key_edge(KEY_2)
	var n3: bool = _key_edge(KEY_3)
	var n4: bool = _key_edge(KEY_4)
	_key_edge(KEY_W)
	_key_edge(KEY_S)
	_key_edge(KEY_UP)
	_key_edge(KEY_DOWN)

	var m: int = int(sim.mode)
	var in_game: bool = m == GameSim.Mode.FIRE or m == GameSim.Mode.FISH or m == GameSim.Mode.BUILD
	if m == GameSim.Mode.BUILD:
		if n1:
			_roof(0)
		elif n2:
			_roof(1)
		elif n3:
			_roof(2)
		elif n4:
			_roof(3)

	var inp: Dictionary = {
		"move": move,
		"interact_pressed": e_edge,
		"action_pressed": e_edge or sp_edge or _click_action,
		"action_held": Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_E) or _mouse_action_held,
		"pull_left_pressed": a_edge or _click_pull_l,
		"pull_right_pressed": d_edge or _click_pull_r,
		"exit_pressed": (esc_edge and in_game) or _click_exit,
		"pause_pressed": (esc_edge and not in_game) or _click_pause,
		"restart_pressed": r_edge or _click_restart,
	}
	_consume_click_flags()
	return inp


func _consume_click_flags() -> void:
	_click_action = false
	_click_pause = false
	_click_exit = false
	_click_restart = false
	_click_pull_l = false
	_click_pull_r = false


func _unhandled_input(event: InputEvent) -> void:
	if autoplay:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_on_click(event.position)
		else:
			_mouse_action_held = false


func _on_click(pos: Vector2) -> void:
	_clicked_pos = pos
	if hud == null:
		return
	var hit: String = hud.hit_test(pos)
	var m: int = int(sim.mode)
	if hit == "help":
		_click_pause = true
		return
	if hit == "back":
		if bool(sim.paused):
			_click_pause = true
		else:
			_click_exit = true
		return
	if bool(sim.paused):
		_click_pause = true
		return
	if hit == "restart":
		_click_restart = true
		return
	if hit.begins_with("palette:"):
		_roof(int(hit.substr(8)))
		return
	if m == GameSim.Mode.WIN:
		_click_restart = true
		return
	if hit == "pull_left":
		_click_pull_l = true
		return
	if hit == "pull_right":
		_click_pull_r = true
		return
	# 其余任意点击 = 主操作（开始 / 放火星 / 吹气 / 提竿 / 引火 / 安放）
	_click_action = true
	_mouse_action_held = true


func _roof(i: int) -> void:
	if i == int(sim.roof_color):
		return
	sim.set_roof_color(i)
	if sfx != null:
		sfx.play("click", 1.25)


# ── 事件 → 音效 / 粒子 / 震动 ─────────────────────────────────────
func _handle_events() -> void:
	for e in sim.events:
		var t: String = str(e.get("type", ""))
		match t:
			"start", "restart":
				sfx.play("start")
			"enter_fire", "enter_fish", "enter_build":
				sfx.play("click")
			"fire_step":
				sfx.play("step")
			"bow_pull":
				sfx.play("bow", 0.9 + 0.15 * float(int(e.get("dir", 1)) + 1))
			"spark_in_tinder":
				sfx.play("spark")
			"scatter":
				sfx.play("scatter")
				world.burst_scatter()
				_shake = 0.8
			"fire_lit":
				sfx.play("lit")
				_shake = 0.55
			"fish_nibble":
				sfx.play("nibble")
			"fish_bite":
				sfx.play("bite")
			"fish_early_wait":
				sfx.play("click", 0.8)
			"fish_early":
				sfx.play("early")
			"fish_lost":
				sfx.play("early")
			"fish_strike":
				sfx.play("strike")
			"fish_snap":
				sfx.play("snap")
				_shake = 0.6
			"fish_caught":
				sfx.play("caught")
			"build_piece":
				var c: int = int(e.get("count", 0))
				if c % 3 == 0 or c >= 81:
					sfx.play("piece", 0.85 + 0.06 * float(c % 5), -11.0)
			"build_done":
				sfx.play("done")
			"gather":
				sfx.play("gather")
			"win":
				sfx.play("win")
			"pause":
				sfx.play("click", 0.7)
			"unpause":
				sfx.play("click", 1.1)
			"exit_minigame":
				sfx.play("click", 0.8)


# ── 相机 ──────────────────────────────────────────────────────────
func _update_camera(delta: float, snap: bool) -> void:
	if cam == null:
		return
	var desired_pos: Vector3 = _cam_pos
	var desired_target: Vector3 = _cam_target
	var fov := 34.0
	var rate := 5.0
	match int(sim.mode):
		GameSim.Mode.TITLE:
			var a: float = 0.9 + _t * 0.05
			desired_target = Vector3(0.0, 0.2, 0.4)
			desired_pos = desired_target + Vector3(cos(a) * 10.8, 16.4, sin(a) * 10.8)
			fov = 36.0
			rate = 2.0
		GameSim.Mode.PLAY:
			var p: Vector2 = sim.pos
			desired_target = Vector3(p.x, 0.75, p.y - 0.3)
			desired_pos = desired_target + Vector3(0.0, 12.0, 8.6)
		GameSim.Mode.FIRE:
			desired_target = Vector3(GameSim.CAMPFIRE_POS.x + 0.55, 0.8, GameSim.CAMPFIRE_POS.y - 0.1)
			desired_pos = desired_target + Vector3(0.0, 7.2, 6.2)
			fov = 33.0
		GameSim.Mode.FISH:
			desired_target = Vector3(1.0, 0.2, 14.35)
			desired_pos = desired_target + Vector3(0.0, 10.4, 5.6)
			fov = 33.0
		GameSim.Mode.BUILD:
			desired_target = Vector3(GameSim.HOUSE_POS.x - 0.1, 1.95, GameSim.HOUSE_POS.y - 0.1)
			desired_pos = desired_target + Vector3(-0.3, 10.2, 9.6)
			fov = 33.0
		GameSim.Mode.WIN:
			var a2: float = 0.55 + _mode_t * 0.13
			desired_target = Vector3(GameSim.HOUSE_POS.x + 2.5, 1.85, GameSim.HOUSE_POS.y)
			desired_pos = desired_target + Vector3(sin(a2) * 9.4, 6.8, cos(a2) * 9.4)
			fov = 34.0
			rate = 2.4
	if _mode_t < 0.6:
		rate = maxf(rate, 6.5)
	if snap or not _cam_init:
		_cam_pos = desired_pos
		_cam_target = desired_target
		cam.fov = fov
		_cam_init = true
	else:
		var k: float = 1.0 - exp(-delta * rate)
		_cam_pos = _cam_pos.lerp(desired_pos, k)
		_cam_target = _cam_target.lerp(desired_target, k)
		cam.fov = lerpf(cam.fov, fov, k)
	var sh := Vector3.ZERO
	if _shake > 0.0:
		sh = Vector3(sin(_t * 93.0), 0.0, cos(_t * 71.0)) * 0.10 * _shake
	cam.position = _cam_pos + sh
	cam.look_at(_cam_target, Vector3.UP)
