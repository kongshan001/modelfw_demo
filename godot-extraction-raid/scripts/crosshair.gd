extends Node2D
## 屏幕空间准星：跟随真实鼠标或 demo 覆盖位置；后坐力扩散由 main 传入。

var override_pos := Vector2(-1, -1)
var spread := 0.0
var _pos := Vector2.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 20


func _process(_delta: float) -> void:
	if override_pos.x >= 0.0:
		_pos = override_pos
	else:
		_pos = get_viewport().get_mouse_position()
	queue_redraw()


func _draw() -> void:
	var p := _pos
	var gap := 5.0 + spread * 7.0
	var col := Color("f2ead8")
	for raw in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var d: Vector2 = raw
		var a := p + d * gap
		var b := p + d * (gap + 8.0)
		draw_line(a, b, Color(0.07, 0.06, 0.11, 0.85), 4.0, true)
		draw_line(a, b, col, 2.0, true)
	draw_circle(p, 3.2, Color(0.07, 0.06, 0.11, 0.85))
	draw_circle(p, 1.8, Color("5fe3c0"))
