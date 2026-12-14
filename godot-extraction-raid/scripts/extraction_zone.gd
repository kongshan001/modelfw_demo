extends Node2D
## 南侧升降台撤离圈：未激活（锁）/ 激活（薄荷青脉冲）/ 圈内倒计时进度环。

const UI = preload("res://scripts/ui_theme.gd")

var rect := Rect2(1130, 1226, 200, 140)
var activated := false
var progress := 0.0
var in_zone := false
var t := 0.0


func configure(p_rect: Rect2) -> void:
	rect = p_rect
	global_position = rect.get_center()
	z_index = 1


func update_state(p_activated: bool, p_progress: float, p_in_zone: bool) -> void:
	activated = p_activated
	progress = p_progress
	in_zone = p_in_zone


func contains(world_pos: Vector2) -> bool:
	return rect.has_point(world_pos)


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	var local := Rect2(rect.position - global_position, rect.size)
	var col: Color = Color("5fe3c0") if activated else Color("ffc978")
	var pulse := 0.5 + 0.5 * sin(t * (5.0 if activated else 2.0))
	var fill_a := (0.06 + 0.09 * pulse) if activated else 0.02
	UI.draw_panel(self, local, Color(col.r, col.g, col.b, fill_a), Color(col.r, col.g, col.b, 0.9 if activated else 0.35), 16.0, 3.0 if activated else 2.0)
	# 四角括号
	var x0 := local.position.x
	var y0 := local.position.y
	var x1 := local.end.x
	var y1 := local.end.y
	var bl := 18.0
	var bc := Color(col.r, col.g, col.b, 0.95 if activated else 0.45)
	draw_line(Vector2(x0, y0 + bl), Vector2(x0, y0), bc, 3.0, true)
	draw_line(Vector2(x0, y0), Vector2(x0 + bl, y0), bc, 3.0, true)
	draw_line(Vector2(x1, y0 + bl), Vector2(x1, y0), bc, 3.0, true)
	draw_line(Vector2(x1, y0), Vector2(x1 - bl, y0), bc, 3.0, true)
	draw_line(Vector2(x0, y1 - bl), Vector2(x0, y1), bc, 3.0, true)
	draw_line(Vector2(x0, y1), Vector2(x0 + bl, y1), bc, 3.0, true)
	draw_line(Vector2(x1, y1 - bl), Vector2(x1, y1), bc, 3.0, true)
	draw_line(Vector2(x1, y1), Vector2(x1 - bl, y1), bc, 3.0, true)
	if activated:
		for i in range(3):
			var rr := fmod(t * 30.0 + float(i) * 44.0, 120.0)
			var a := 1.0 - rr / 120.0
			draw_arc(Vector2.ZERO, 18.0 + rr * 0.42, 0, TAU, 36, Color(col.r, col.g, col.b, 0.3 * a), 2.5, true)
		UI.draw_text_center(self, Rect2(-100, -64, 200, 16), "撤离点已激活 · 站入 3 秒", 11, Color(col.r, col.g, col.b, 0.95), true, true)
	else:
		var c := Vector2(0, -16)
		draw_arc(c + Vector2(0, -8), 9.0, PI, TAU, 12, Color(col.r, col.g, col.b, 0.7), 3.0, true)
		draw_rect(Rect2(c.x - 12, c.y - 8, 24, 20), Color(col.r, col.g, col.b, 0.72), true)
		draw_circle(c + Vector2(0, 1), 2.6, Color("14131f"))
		UI.draw_text_center(self, Rect2(-80, 10, 160, 24), "未激活 · 等待信号", 15, Color(col.r, col.g, col.b, 0.85), true, true)
	if in_zone and activated:
		draw_arc(Vector2.ZERO, 46.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(progress, 0.0, 1.0), 48, Color("ecfff8"), 6.0, true)
