extends Node2D
## 敌方脉冲弹丸：手动步进 + 墙体射线 + 线段-圆命中玩家。

signal hit_player(damage: float)
signal hit_wall(pos: Vector2)
signal expired()

var vel := Vector2.ZERO
var damage := 9.0
var life := 2.4
var player: CharacterBody2D = null
var _dead := false


func setup(from: Vector2, dir: Vector2, p_damage: float, p_speed: float, p_player) -> void:
	global_position = from
	vel = dir.normalized() * p_speed
	damage = p_damage
	player = p_player


func _ready() -> void:
	z_index = 4


func _physics_process(delta: float) -> void:
	if _dead:
		return
	life -= delta
	if life <= 0.0:
		_dead = true
		expired.emit()
		queue_free()
		return
	var old := global_position
	var next := old + vel * delta
	var space := get_world_2d().direct_space_state
	if space != null:
		var q := PhysicsRayQueryParameters2D.create(old, next, 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			global_position = hit["position"]
			_dead = true
			hit_wall.emit(global_position)
			queue_free()
			return
	global_position = next
	if player != null and is_instance_valid(player) and not player.dead:
		var closest := Geometry2D.get_closest_point_to_segment(player.global_position, old, next)
		if closest.distance_to(player.global_position) <= 16.0:
			_dead = true
			hit_player.emit(damage)
			queue_free()
			return


func _draw() -> void:
	var dir := vel.normalized() if vel.length_squared() > 0.1 else Vector2.RIGHT
	draw_line(Vector2.ZERO, -dir * 15.0, Color(1.0, 0.55, 0.4, 0.45), 3.0, true)
	draw_circle(Vector2.ZERO, 5.0, Color(1.0, 0.55, 0.4, 0.35))
	draw_circle(Vector2.ZERO, 3.0, Color("ffb27a"))
	draw_circle(Vector2.ZERO, 1.4, Color("fff4e0"))
