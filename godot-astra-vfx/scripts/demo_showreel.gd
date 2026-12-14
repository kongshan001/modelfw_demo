extends Node3D

# 13 s deterministic showreel for Movie Maker (--write-movie --fixed-fps 30).
# 17 effects x 23 frames: each cut starts a little before the effect's peak
# pose and advances 0.767 s in fixed 1/30 s steps. All shader animation is
# driven by u_time uniforms, so the recording is frame-exact.

const C := preload("res://scripts/fx_catalog.gd")
const SEG_FRAMES := 23

var lab: Node
var frame := 0
var started := false


func _ready() -> void:
	lab = load("res://scenes/main.tscn").instantiate()
	add_child(lab)
	lab.capture_mode = true
	lab.recording = true
	lab.set_auto(false)
	lab.set_loop_preview(false)
	lab.set_fullscreen(false)


func _process(_delta: float) -> void:
	if not started:
		started = true
		_start_segment(0)
		return
	var seg := int(frame / SEG_FRAMES)
	var local := frame % SEG_FRAMES
	if local == 0 and seg < C.count():
		_start_segment(seg)
	if seg < C.count():
		lab.advance(1.0 / 30.0)
	frame += 1
	if frame >= SEG_FRAMES * C.count():
		get_tree().quit()


func _start_segment(i: int) -> void:
	var e: Dictionary = C.EFFECTS[i]
	var pre := maxf(0.02, float(e["peak"]) - 0.20)
	lab.capture_pose(i, pre)
