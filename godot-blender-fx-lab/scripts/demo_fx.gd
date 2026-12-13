extends Node

# Deterministic 10 s showreel timeline for Godot Movie Maker:
#   godot --path . --resolution 1280x720 --write-movie docs/video/fx_lab.avi \
#         --fixed-fps 30 --quit-after 300 scenes/demo.tscn

var scene
var t := 0.0
var _flags := {}


func _ready() -> void:
	scene = load("res://scenes/main.tscn").instantiate()
	add_child(scene)
	scene.set_auto(false)
	scene.set_ui_visible(true)
	scene.set_camera_preset(0, true)


func _process(delta: float) -> void:
	t += delta
	_once("hide_ui_1", 1.25, func() -> void: scene.set_ui_visible(false))
	_once("fish", 1.40, func() -> void:
		scene.set_camera_preset(1, false)
		scene.set_source(0))
	_once("hero", 2.70, func() -> void: scene.set_camera_preset(2, false))
	_once("slash_1", 3.05, func() -> void: scene.trigger_slash())
	_once("slash_2", 4.35, func() -> void: scene.trigger_slash())
	_once("ring", 5.05, func() -> void:
		scene.set_camera_preset(3, false)
		scene.trigger_ring())
	_once("toggle", 6.55, func() -> void:
		scene.set_camera_preset(2, false)
		scene.set_source(1)
		scene.set_ui_visible(true))
	_once("slash_proc", 7.05, func() -> void: scene.trigger_slash())
	_once("params", 7.95, func() -> void:
		scene.set_param("hue", 0.72)
		scene.set_param("dissolve", 0.28)
		scene.trigger_slash())
	_once("finale", 9.00, func() -> void:
		scene.set_ui_visible(false)
		scene.set_source(0)
		scene.set_param("hue", 0.0)
		scene.set_param("dissolve", 0.0)
		scene.set_camera_preset(0, true)
		scene.trigger_ring()
		scene.trigger_slash())


func _once(key: String, at: float, fn: Callable) -> void:
	if _flags.has(key):
		return
	if t >= at:
		_flags[key] = true
		fn.call()
