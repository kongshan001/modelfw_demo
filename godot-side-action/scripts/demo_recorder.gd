extends Node

# 14 秒自动演示录像（Movie Maker 用）：30 fps 输出，内部 60 Hz 逻辑步进（每帧两步）。
# 演示路线由 SideAutopilot 驱动：跑动 → 冲刺 → 四连/空斩/重击 → 击破 → 进入月湖 → 奥义。

const OUTPUT_FRAMES := 420
const DT := 1.0 / 60.0

var game: SideGame
var frame: int = 0


func _ready() -> void:
	game = load("res://scenes/main.tscn").instantiate() as SideGame
	add_child(game)
	game.set_physics_process(false)
	game.capture_mode = true
	game.set_autopilot(true)
	game.hud.banner_dur = 2.2
	game.advance(DT)


func _process(_delta: float) -> void:
	if game == null:
		return
	if frame >= OUTPUT_FRAMES:
		get_tree().quit()
		return
	game.advance(DT)
	game.advance(DT)
	frame += 1
	if frame >= OUTPUT_FRAMES:
		print("DEMO_RECORDER_DONE frames=%d kills=%d hits=%d max_combo=%d" % [
			frame, game.kills, game.hits_landed, game.max_combo])
