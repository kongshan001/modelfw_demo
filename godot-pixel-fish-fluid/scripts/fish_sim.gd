extends RefCounted

# 鱼群逻辑（纯 RefCounted）：负责生成/参数/食物/惊吓/取食，逐条驱动 PixelFish。
# 视图层 fish_field.gd 只读 fish / food / events 做绘制；headless smoke 直接跑这里。

const PixelFish := preload("res://scripts/pixel_fish.gd")

const DEFAULT_PARAMS := {
	"speed": 30.0,
	"wavelength": 38.0,
	"amplitude": 3.8,
	"fish_count": 12,
}
const PARAM_LIMITS := {
	"speed": [12.0, 60.0],
	"wavelength": [18.0, 48.0],
	"amplitude": [0.0, 9.0],
	"fish_count": [8.0, 20.0],
}

var fish: Array = []
var food: Array = []
var events: Array = []
var params: Dictionary = DEFAULT_PARAMS.duplicate()
var rocks: Array = []
var fluid: RefCounted
var bounds := Rect2(0.0, 0.0, 640.0, 360.0)
var scare_pos := Vector2.ZERO
var scare_ttl := 0.0
var time := 0.0
var seed_value := 20261203
var rng := RandomNumberGenerator.new()
var eaten_total := 0


func setup(p_fluid: RefCounted, p_rocks: Array, p_bounds := Rect2(0, 0, 640, 360)) -> void:
	fluid = p_fluid
	rocks = p_rocks
	bounds = p_bounds
	reset(seed_value)


func reset(p_seed: int) -> void:
	seed_value = p_seed
	rng.seed = seed_value
	time = 0.0
	scare_ttl = 0.0
	scare_pos = Vector2.ZERO
	fish.clear()
	food.clear()
	events.clear()
	eaten_total = 0
	params = DEFAULT_PARAMS.duplicate()
	var n: int = int(params["fish_count"])
	for i in range(n):
		_spawn_one(i)


func apply_params(values: Dictionary) -> void:
	for key in values:
		if not params.has(key) or not PARAM_LIMITS.has(key):
			continue
		var lim: Array = PARAM_LIMITS[key]
		var v := clampf(float(values[key]), float(lim[0]), float(lim[1]))
		if key == "fish_count":
			set_count(int(round(v)))
		else:
			params[key] = v


func set_count(n: int) -> void:
	n = clampi(n, 8, 20)
	params["fish_count"] = n
	while fish.size() > n:
		fish.pop_back()
	while fish.size() < n:
		_spawn_one(fish.size())


func _spawn_one(index: int) -> void:
	var p := bounds.get_center()
	var ok := false
	for attempt in range(80):
		p = Vector2(
			rng.randf_range(bounds.position.x + 40.0, bounds.end.x - 40.0),
			rng.randf_range(bounds.position.y + 50.0, bounds.end.y - 50.0)
		)
		ok = true
		for rock in rocks:
			if p.distance_to(rock["pos"]) < float(rock["radius"]) + 26.0:
				ok = false
				break
		if not ok:
			continue
		for other in fish:
			if p.distance_to(other.pos) < 16.0:
				ok = false
				break
		if ok:
			break
	var angle := rng.randf_range(-PI, PI)
	var pal := index % 4
	var f := PixelFish.new()
	f.setup(p, angle, pal, rng.randf())
	fish.append(f)


func update(dt: float) -> void:
	dt = clampf(dt, 0.0001, 0.05)
	time += dt
	scare_ttl = maxf(0.0, scare_ttl - dt)
	var env := {
		"fish": fish,
		"rocks": rocks,
		"fluid": fluid,
		"food": food,
		"scare_pos": scare_pos,
		"scare_ttl": scare_ttl,
		"params": params,
		"bounds": bounds,
	}
	for f in fish:
		f.update(dt, env)

	# 取食：距离 < 7 px 即吃掉，冒一个亮点
	for fi in range(fish.size() - 1, -1, -1):
		var fp: Vector2 = fish[fi].pos
		for di in range(food.size() - 1, -1, -1):
			if food[di].get("eaten", false):
				continue
			var pellet: Dictionary = food[di]
			var fpos: Vector2 = pellet["pos"]
			if fp.distance_to(fpos) < 7.0:
				pellet["eaten"] = true
				eaten_total += 1
				events.append({"pos": fpos, "ttl": 0.55, "max_ttl": 0.55})
				food.remove_at(di)

	# 食物缓慢下沉；过期消失
	for di in range(food.size() - 1, -1, -1):
		var pellet: Dictionary = food[di]
		pellet["ttl"] = float(pellet["ttl"]) - dt
		var fpos: Vector2 = pellet["pos"]
		fpos.y = minf(fpos.y + 3.0 * dt, bounds.end.y - 34.0)
		pellet["pos"] = fpos
		if float(pellet["ttl"]) <= 0.0:
			food.remove_at(di)

	for ei in range(events.size() - 1, -1, -1):
		events[ei]["ttl"] = float(events[ei]["ttl"]) - dt
		if float(events[ei]["ttl"]) <= 0.0:
			events.remove_at(ei)


func add_food(pos: Vector2) -> void:
	if food.size() >= 8:
		food.pop_front()
	food.append({
		"pos": Vector2(
			clampf(pos.x, bounds.position.x + 20.0, bounds.end.x - 20.0),
			clampf(pos.y, bounds.position.y + 24.0, bounds.end.y - 34.0)
		),
		"ttl": 16.0,
		"eaten": false,
	})


func scare(pos: Vector2) -> void:
	scare_pos = pos
	scare_ttl = 1.5


func stats() -> Dictionary:
	return {
		"fish": fish.size(),
		"food": food.size(),
		"scare_ttl": scare_ttl,
		"eaten_total": eaten_total,
		"time": time,
	}
