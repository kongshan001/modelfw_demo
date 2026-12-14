extends Node2D
## 丢弃/掉落的物资：0.6 秒保护期后可自动拾回背包。

const ItemsScript = preload("res://scripts/items.gd")
const ItemArt = preload("res://scripts/item_art.gd")
const UI = preload("res://scripts/ui_theme.gd")

var id := "echo_chip"
var count := 1
var age := 0.0
var arm_time := 0.6
var bob := 0.0


func configure(p_id: String, p_count: int, pos: Vector2) -> void:
	id = p_id
	count = p_count
	global_position = pos


func _ready() -> void:
	z_index = 1
	bob = float(get_instance_id() % 628) * 0.01


func _process(delta: float) -> void:
	age += delta
	bob += delta * 3.0
	queue_redraw()


func can_collect() -> bool:
	return age >= arm_time


func _draw() -> void:
	var item: Dictionary = ItemsScript.get_item(id)
	var rarity := int(item.get("rarity", 0))
	var col: Color = ItemsScript.rarity_color(rarity)
	var y := sin(bob) * 2.5
	draw_circle(Vector2(2, 12), 12.0, Color(0, 0, 0, 0.28))
	draw_arc(Vector2(0, y), 18.0, 0, TAU, 24, Color(col.r, col.g, col.b, 0.45), 2.0, true)
	ItemArt.draw_icon(self, id, Rect2(-12, -12 + y, 24, 24))
	if count > 1:
		UI.draw_text_center(self, Rect2(-24, 8, 48, 16), "×%d" % count, 12, Color("f2ead8"), true, true)
