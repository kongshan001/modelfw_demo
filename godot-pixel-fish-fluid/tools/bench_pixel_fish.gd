extends SceneTree

const FluidSim := preload("res://scripts/fluid_sim.gd")
const FishSim := preload("res://scripts/fish_sim.gd")


func _initialize() -> void:
	var f = FluidSim.new()
	var t := Time.get_ticks_usec()
	for i in range(120):
		f.step(1.0 / 30.0)
	print("full_step avg_ms=%.3f" % (float(Time.get_ticks_usec() - t) / 1000.0 / 120.0))

	var b = FluidSim.new()
	t = Time.get_ticks_usec()
	for i in range(240):
		b._advect(1.0 / 30.0)
	print("advect avg_ms=%.3f" % (float(Time.get_ticks_usec() - t) / 1000.0 / 240.0))

	var c = FluidSim.new()
	t = Time.get_ticks_usec()
	for i in range(240):
		c._apply_vorticity(1.0 / 30.0)
	print("vorticity avg_ms=%.3f" % (float(Time.get_ticks_usec() - t) / 1000.0 / 240.0))

	var d = FluidSim.new()
	t = Time.get_ticks_usec()
	for i in range(240):
		d._diffuse(1.0 / 30.0)
	print("diffuse avg_ms=%.3f" % (float(Time.get_ticks_usec() - t) / 1000.0 / 240.0))

	var e = FluidSim.new()
	t = Time.get_ticks_usec()
	for i in range(240):
		e._compute_curl()
	print("curl avg_ms=%.3f" % (float(Time.get_ticks_usec() - t) / 1000.0 / 240.0))

	var g = FluidSim.new()
	t = Time.get_ticks_usec()
	for i in range(240):
		g.upload_texture()
	print("upload avg_ms=%.3f" % (float(Time.get_ticks_usec() - t) / 1000.0 / 240.0))

	var fish_sim = FishSim.new()
	fish_sim.setup(f, [], Rect2(0, 0, 640, 360))
	fish_sim.set_count(20)
	t = Time.get_ticks_usec()
	for i in range(240):
		fish_sim.update(1.0 / 60.0)
	print("fish20 avg_ms=%.3f" % (float(Time.get_ticks_usec() - t) / 1000.0 / 240.0))
	quit(0)
