extends Node3D

## 场景入口：相机预设、纸感淡入、性能统计、HUD 交互。
## 视觉与动画都在 TownBuilder / TownLife 中；这里只做编排。

const VIEWS := [
	{"name": "全景", "target": Vector3(0, 3.6, 0), "yaw": 34.0, "pitch": 29.0, "size": 40.5},
	{"name": "钟楼", "target": Vector3(-1.0, 10.6, -9.0), "yaw": 21.0, "pitch": 10.0, "size": 29.0},
	{"name": "喷泉", "target": Vector3(0, 1.2, 0.6), "yaw": 52.0, "pitch": 44.0, "size": 12.0},
	{"name": "溪桥", "target": Vector3(-10.6, 1.2, 11.8), "yaw": 8.0, "pitch": 32.0, "size": 14.0},
]

@onready var town: Node3D = $Town
@onready var cam: Camera3D = $Camera3D
@onready var hud: CanvasLayer = $HUD
@onready var fade_rect: ColorRect = $Fade/Rect
@onready var sun: DirectionalLight3D = $Sun

const SUN_DIR := Vector3(-0.48, 0.80, 0.36)

var _stats_time := 0.0
var _fade_tween: Tween


func _ready() -> void:
	# 让实际太阳方向与材质里的排线/受光方向一致。
	sun.look_at(sun.global_position - SUN_DIR * 10.0, Vector3.UP)
	cam.zoom_changed.connect(_on_zoom)
	hud.view_selected.connect(_on_view_selected)
	hud.auto_toggled.connect(_on_auto_toggled)
	_on_zoom(cam.size)
	_fade_tween = create_tween()
	_fade_tween.tween_property(fade_rect, "color:a", 0.0, 1.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_fade_tween.tween_callback(_finish_fade)


func _process(delta: float) -> void:
	_stats_time += delta
	if _stats_time > 0.5:
		_stats_time = 0.0
		var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var tris := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		hud.set_stats(int(Engine.get_frames_per_second()), draws, tris)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1:
				apply_view(0)
			KEY_2:
				apply_view(1)
			KEY_3:
				apply_view(2)
			KEY_4:
				apply_view(3)
			KEY_SPACE:
				set_auto(not cam.auto_orbit)
			KEY_H:
				set_ui_visible(not hud.visible)
			KEY_R:
				cam.reset_view()
				hud.set_auto_state(false)


func _on_zoom(size: float) -> void:
	if town and town.has_method("set_outline_width"):
		town.set_outline_width(clampf(size * 0.00118, 0.016, 0.07))


func _on_view_selected(index: int) -> void:
	apply_view(index)


func _on_auto_toggled(enabled: bool) -> void:
	cam.set_auto(enabled)


func apply_view(index: int, instant := false) -> void:
	if index < 0 or index >= VIEWS.size():
		return
	var v: Dictionary = VIEWS[index]
	cam.go_to(v["target"], v["yaw"], v["pitch"], v["size"], instant)
	cam.set_auto(false)
	hud.set_auto_state(false)


func apply_custom_view(target: Vector3, yaw: float, pitch: float, view_size: float, instant := true) -> void:
	cam.go_to(target, yaw, pitch, view_size, instant)
	cam.set_auto(false)
	hud.set_auto_state(false)


func set_auto(value: bool) -> void:
	cam.set_auto(value)
	hud.set_auto_state(value)


func set_ui_visible(value: bool) -> void:
	hud.set_ui_visible(value)


func set_caption(text: String) -> void:
	hud.set_caption(text)


func set_hud_scale(s: float) -> void:
	hud.set_hud_scale(s)


func finish_fade() -> void:
	_finish_fade()


func _finish_fade() -> void:
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	fade_rect.color.a = 0.0
	fade_rect.visible = false


func freeze_life(t: float) -> void:
	if town and town.life:
		town.life.freeze(t)


func get_view_state() -> Dictionary:
	return cam.get_state()
