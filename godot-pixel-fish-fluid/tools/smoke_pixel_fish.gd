extends SceneTree

# Headless smoke：流体步进/涡量/阻力/障碍/边界 + 脊柱波/三态/朝向 + boids 分离/食物/惊吓/避障
# + 参数范围/确定性。末行输出 PIXEL_FISH_SMOKE_OK（失败则 PIXEL_FISH_SMOKE_FAIL n）。

const FluidSim := preload("res://scripts/fluid_sim.gd")
const FishSim := preload("res://scripts/fish_sim.gd")
const PixelFish := preload("res://scripts/pixel_fish.gd")

var checks := 0
var fails := 0
var bounds := Rect2(0.0, 0.0, 640.0, 360.0)


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	_test_fluid()
	_test_spine_wave()
	_test_fish_states()
	_test_boids()
	_test_food_scare()
	_test_obstacles_bounds()
	_test_params()
	_test_determinism()
	print("SMOKE elapsed=%dms checks=%d fails=%d" % [Time.get_ticks_msec() - t0, checks, fails])
	if fails == 0:
		print("PIXEL_FISH_SMOKE_OK checks=%d" % checks)
	else:
		print("PIXEL_FISH_SMOKE_FAIL fails=%d" % fails)
	quit(0 if fails == 0 else 1)


func _check(cond: bool, name: String, detail := "") -> void:
	checks += 1
	if cond:
		print("PASS %s %s" % [name, detail])
	else:
		fails += 1
		print("FAIL %s %s" % [name, detail])


func _env(fish_list: Array, fluid: RefCounted = null, rocks: Array = [], food: Array = [], scare_pos := Vector2.ZERO, scare_ttl := 0.0, speed := 30.0, wavelength := 34.0, amplitude := 4.6) -> Dictionary:
	return {
		"fish": fish_list,
		"rocks": rocks,
		"fluid": fluid,
		"food": food,
		"scare_pos": scare_pos,
		"scare_ttl": scare_ttl,
		"params": {"speed": speed, "wavelength": wavelength, "amplitude": amplitude},
		"bounds": bounds,
	}


func _make_fish(pos: Vector2, angle := 0.0, pal := 0, seed_v := 0.37) -> RefCounted:
	var f = PixelFish.new()
	f.setup(pos, angle, pal, seed_v)
	return f


func _test_fluid() -> void:
	var fluid = FluidSim.new()
	_check(FluidSim.NX == 64 and FluidSim.NY == 36, "fluid_grid", "64x36")
	_check(fluid.u.size() == 64 * 36, "fluid_cells", str(fluid.u.size()))
	for i in range(5):
		fluid.step(1.0 / 30.0)
	_check(fluid.steps == 5, "fluid_steps", str(fluid.steps))

	fluid.ambient = 0.0
	fluid.vorticity = 0.0
	fluid.viscosity = 0.0
	fluid.add_impulse(Vector2(320, 180), Vector2(60, 0), 40.0, 0.4)
	var s1: Vector2 = fluid.sample_velocity(Vector2(320, 180))
	_check(s1.length() > 8.0, "fluid_impulse", "%.2f" % s1.length())
	for i in range(60):
		fluid.step(1.0 / 30.0)
	var s2: Vector2 = fluid.sample_velocity(Vector2(320, 180))
	_check(s2.length() < s1.length() * 0.95, "fluid_drag_decay", "%.2f -> %.2f" % [s1.length(), s2.length()])

	var fluid2 = FluidSim.new()
	fluid2.ambient = 0.0
	fluid2.add_vortex(Vector2(320, 180), 60.0, 30.0)
	for i in range(10):
		fluid2.step(1.0 / 30.0)
	var st: Dictionary = fluid2.stats()
	_check(float(st["max_curl"]) > 0.05, "fluid_vorticity", "curl=%.3f" % float(st["max_curl"]))

	var fluid3 = FluidSim.new()
	fluid3.add_obstacle(Vector2(320, 180), 20.0)
	var blocked_n := 0
	for b in fluid3.blocked:
		blocked_n += int(b)
	_check(blocked_n > 10, "fluid_obstacle_cells", str(blocked_n))
	fluid3.add_impulse(Vector2(320, 180), Vector2(80, 0), 15.0, 0.5)
	fluid3.step(1.0 / 30.0)
	_check(fluid3.sample_velocity(Vector2(320, 180)).length() < 0.001, "fluid_obstacle_no_flow")
	_check(absf(fluid3.u[0]) < 0.001 and absf(fluid3.u[64 * 36 - 1]) < 0.001, "fluid_boundaries")

	fluid.upload_texture()
	_check(fluid.texture != null, "fluid_texture_upload")
	var st2: Dictionary = fluid.stats()
	_check(is_finite(float(st2["step_ms"])) and float(st2["step_ms"]) >= 0.0, "fluid_step_ms", "%.3f" % float(st2["step_ms"]))


func _test_spine_wave() -> void:
	var f = _make_fish(Vector2(320.0, 180.0), 0.0)
	var list := [f]
	var env := _env(list)
	_check(f.spine.size() == 7 and f.draw_spine.size() == 7, "spine_nodes", str(f.spine.size()))
	var p0: Vector2 = f.pos
	var tail_off_min := 999.0
	var tail_off_max := -999.0
	for i in range(120):
		f.update(1.0 / 60.0, env)
		var off: float = f.draw_spine[6].distance_to(f.spine[6])
		tail_off_min = minf(tail_off_min, off)
		tail_off_max = maxf(tail_off_max, off)
	_check(f.pos.distance_to(p0) > 20.0, "fish_moves", "%.1fpx" % f.pos.distance_to(p0))
	_check(tail_off_max - tail_off_min > 0.5, "spine_wave_oscillates", "range=%.2fpx" % (tail_off_max - tail_off_min))
	_check(f.draw_spine[0].distance_to(f.spine[0]) < 0.01, "head_stable")
	_check(absf(f.width_scale - 1.0) < 0.5, "width_scale_range", "%.2f" % f.width_scale)
	if f.move_vel.length() > 3.0:
		var ang_diff: float = absf(angle_difference(f.heading, f.move_vel.angle()))
		_check(ang_diff < 0.8, "head_faces_velocity", "%.2frad" % ang_diff)
	else:
		_check(false, "head_faces_velocity", "too slow")

	# 摆幅参数：大摆幅的尾端偏移范围更大
	var f_small = _make_fish(Vector2(200.0, 120.0), 0.4)
	var f_big = _make_fish(Vector2(200.0, 120.0), 0.4)
	var env_small := _env([f_small], null, [], [], Vector2.ZERO, 0.0, 30.0, 34.0, 0.5)
	var env_big := _env([f_big], null, [], [], Vector2.ZERO, 0.0, 30.0, 34.0, 9.0)
	var small_max := 0.0
	var big_max := 0.0
	for i in range(90):
		f_small.update(1.0 / 60.0, env_small)
		f_big.update(1.0 / 60.0, env_big)
		small_max = maxf(small_max, f_small.draw_spine[6].distance_to(f_small.spine[6]))
		big_max = maxf(big_max, f_big.draw_spine[6].distance_to(f_big.spine[6]))
	_check(big_max > small_max * 1.5, "amplitude_scales_wave", "%.2f vs %.2f" % [big_max, small_max])


func _test_fish_states() -> void:
	var f = _make_fish(Vector2(320.0, 180.0), 0.0)
	var env := _env([f])
	for i in range(30):
		f.update(1.0 / 60.0, env)
	_check(f.state == "hover" or f.state == "glide", "state_cruise", f.state)
	var f2 = _make_fish(Vector2(320.0, 180.0), 0.0)
	var food := [{"pos": Vector2(380.0, 180.0), "ttl": 10.0, "eaten": false}]
	var env2 := _env([f2], null, [], food)
	for i in range(30):
		f2.update(1.0 / 60.0, env2)
	_check(f2.state == "dart", "state_dart", f2.state)
	var f3 = _make_fish(Vector2(320.0, 180.0), 0.0)
	var env3 := _env([f3], null, [], [], Vector2(320.0, 180.0), 1.0)
	for i in range(30):
		f3.update(1.0 / 60.0, env3)
	_check(f3.state == "flee", "state_flee", f3.state)


func _test_boids() -> void:
	var a = _make_fish(Vector2(320.0, 180.0), 0.0)
	var b = _make_fish(Vector2(322.0, 180.0), PI)
	var list := [a, b]
	var env := _env(list)
	for i in range(90):
		a.update(1.0 / 60.0, env)
		b.update(1.0 / 60.0, env)
	var dist: float = a.pos.distance_to(b.pos)
	_check(dist > 6.0, "boids_separation", "%.1fpx" % dist)


func _test_food_scare() -> void:
	var fluid = FluidSim.new()
	var fs = FishSim.new()
	fs.setup(fluid, [], bounds)
	fs.set_count(10)
	var f: RefCounted = fs.fish[0]
	var start: Vector2 = f.pos
	var target := Vector2(clampf(start.x + 70.0, 40.0, 600.0), clampf(start.y, 50.0, 300.0))
	var before: float = f.pos.distance_to(target)
	fs.add_food(target)
	for i in range(360):
		fs.update(1.0 / 60.0)
	_check(fs.food.is_empty() or fs.eaten_total > 0, "food_eaten", "eaten=%d" % fs.eaten_total)
	_check(fs.eaten_total > 0, "food_event", "eaten=%d" % fs.eaten_total)
	var after: float = f.pos.distance_to(target)
	_check(after < before or fs.eaten_total > 0, "food_seek_closer", "%.1f -> %.1f" % [before, after])

	var f2 = _make_fish(Vector2(320.0, 180.0), 0.0)
	var scare_at := Vector2(320.0, 180.0)
	var env := _env([f2], null, [], [], scare_at, 1.2)
	for i in range(90):
		f2.update(1.0 / 60.0, env)
	_check(f2.pos.distance_to(scare_at) > 25.0, "scare_flee", "%.1fpx" % f2.pos.distance_to(scare_at))


func _test_obstacles_bounds() -> void:
	var rocks := [{"pos": Vector2(340.0, 180.0), "radius": 26.0}]
	var f = _make_fish(Vector2(300.0, 180.0), 0.0)
	var env := _env([f], null, rocks)
	for i in range(240):
		f.update(1.0 / 60.0, env)
	var d: float = f.pos.distance_to(Vector2(340.0, 180.0))
	_check(d > 26.0, "obstacle_avoid", "%.1fpx" % d)

	var f2 = _make_fish(Vector2(60.0, 200.0), PI)
	var env2 := _env([f2])
	for i in range(180):
		f2.update(1.0 / 60.0, env2)
	_check(f2.pos.x > 9.0 and f2.pos.x < 631.0 and f2.pos.y > 9.0 and f2.pos.y < 355.0, "bounds_hold", str(f2.pos))


func _test_params() -> void:
	var fluid = FluidSim.new()
	var fs = FishSim.new()
	fs.setup(fluid, [], bounds)
	fs.apply_params({"speed": 999.0, "wavelength": 999.0, "amplitude": -5.0, "fish_count": 99.0})
	_check(absf(float(fs.params["speed"]) - 60.0) < 0.01, "param_speed_clamp", str(fs.params["speed"]))
	_check(absf(float(fs.params["wavelength"]) - 48.0) < 0.01, "param_wavelength_clamp", str(fs.params["wavelength"]))
	_check(absf(float(fs.params["amplitude"])) < 0.01, "param_amplitude_clamp", str(fs.params["amplitude"]))
	_check(fs.fish.size() == 20 and int(fs.params["fish_count"]) == 20, "param_count_high", str(fs.fish.size()))
	fs.apply_params({"speed": 1.0, "wavelength": 1.0, "amplitude": 99.0, "fish_count": 1.0})
	_check(absf(float(fs.params["speed"]) - 12.0) < 0.01, "param_speed_low", str(fs.params["speed"]))
	_check(absf(float(fs.params["wavelength"]) - 18.0) < 0.01, "param_wavelength_low", str(fs.params["wavelength"]))
	_check(absf(float(fs.params["amplitude"]) - 9.0) < 0.01, "param_amplitude_high", str(fs.params["amplitude"]))
	_check(fs.fish.size() == 8 and int(fs.params["fish_count"]) == 8, "param_count_low", str(fs.fish.size()))

	fluid.viscosity = 0.8
	fluid.vorticity = 0.8
	fluid.drag = 0.3
	fluid.add_vortex(Vector2(320.0, 180.0), 40.0, 40.0)
	for i in range(30):
		fluid.step(1.0 / 30.0)
	var s: Dictionary = fluid.stats()
	_check(is_finite(float(s["max_speed"])) and is_finite(float(s["max_curl"])), "fluid_params_finite", "curl=%.3f" % float(s["max_curl"]))
	fluid.viscosity = 0.0
	fluid.vorticity = 0.0
	for i in range(10):
		fluid.step(1.0 / 30.0)
	_check(is_finite(float(fluid.stats()["mean_speed"])), "fluid_zero_params_finite")


func _test_determinism() -> void:
	var fluid = FluidSim.new()
	var s1 = FishSim.new()
	var s2 = FishSim.new()
	s1.setup(fluid, [], bounds)
	s2.setup(fluid, [], bounds)
	s1.reset(424242)
	s2.reset(424242)
	s1.set_count(10)
	s2.set_count(10)
	for i in range(150):
		s1.update(1.0 / 60.0)
		s2.update(1.0 / 60.0)
	var max_d := 0.0
	for i in range(10):
		max_d = maxf(max_d, s1.fish[i].pos.distance_to(s2.fish[i].pos))
	_check(max_d < 0.001, "determinism_seed", "%.4f" % max_d)
	var st: Dictionary = s1.stats()
	_check(int(st["fish"]) == 10 and is_finite(float(st["time"])), "sim_stats", str(st["fish"]))
