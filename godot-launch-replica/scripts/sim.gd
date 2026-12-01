extends RefCounted
class_name InnSim
## 灯湾旅店 · 纯逻辑模拟（无节点，可在 headless 下直接跑）。
## 负责金币 / 食材 / 菜品 / 四项状态 / 天数 / 胜负；视图层只读这些字段。

const DAY_LENGTH := 150.0
const DAYS := 2
const GOAL_GOLD := 150
const CARRY_MAX := 4

const INGREDIENT_NAMES := {
	"radish": "萝卜",
	"tomato": "番茄",
	"herb": "香草",
	"fish": "湖鱼",
	"egg": "鸡蛋",
}

const INGREDIENT_COLORS := {
	"radish": Color("#e07a7a"),
	"tomato": Color("#d9553f"),
	"herb": Color("#8fbf5a"),
	"fish": Color("#7fc4d8"),
	"egg": Color("#f0dfae"),
}

const DISH_ORDER := ["soup", "fish", "platter"]

const RECIPES := {
	"soup": {
		"name": "蔬菜汤",
		"price": 12,
		"hunger": 34.0,
		"ingredients": {"radish": 2},
		"color": Color("#e39a52"),
	},
	"fish": {
		"name": "香草烤鱼",
		"price": 18,
		"hunger": 44.0,
		"ingredients": {"fish": 1, "herb": 1},
		"color": Color("#5fb6c9"),
	},
	"platter": {
		"name": "田园拼盘",
		"price": 22,
		"hunger": 52.0,
		"ingredients": {"tomato": 1, "egg": 1},
		"color": Color("#d96b6b"),
	},
}

var state := "title"          # title / playing / cooking / day_end / result
var seed_used := 0
var rng := RandomNumberGenerator.new()

var gold := 0
var day := 1
var day_time := 0.0
var day_income := 0
var served := 0
var daily_served := 0
var unhappy := 0
var win := false

var health := 100.0
var hunger := 100.0
var energy := 100.0
var mood := 70.0

var ingredients := {}
var dishes := {}


func reset(seed_value := -1) -> void:
	if seed_value >= 0:
		seed_used = seed_value
	else:
		seed_used = randi() % 100000
	rng.seed = seed_used
	state = "playing"
	gold = 0
	day = 1
	day_time = 0.0
	day_income = 0
	served = 0
	daily_served = 0
	unhappy = 0
	win = false
	health = 100.0
	hunger = 100.0
	energy = 100.0
	mood = 70.0
	ingredients = {"radish": 4, "tomato": 3, "herb": 3, "fish": 2, "egg": 2}
	dishes = {"soup": 0, "fish": 0, "platter": 0}


func tick(dt: float) -> void:
	if state != "playing":
		return
	day_time = minf(day_time + dt, DAY_LENGTH)
	hunger = maxf(0.0, hunger - 0.75 * dt)
	if hunger <= 0.0:
		health = maxf(0.0, health - 4.0 * dt)
	if hunger < 20.0:
		mood = maxf(0.0, mood - 0.12 * dt)


func update_energy(dt: float, sprinting: bool) -> void:
	if state != "playing":
		return
	if sprinting and energy > 0.0:
		energy = maxf(0.0, energy - 20.0 * dt)
	else:
		energy = minf(100.0, energy + 9.0 * dt)


func day_t() -> float:
	return clampf(day_time / DAY_LENGTH, 0.0, 1.0)


func time_text() -> String:
	var minutes := int(day_t() * 600.0)  # 08:00 出发，18:00 打烊
	var total := 8 * 60 + minutes
	return "%02d:%02d" % [total / 60, total % 60]


func is_day_over() -> bool:
	return day_time >= DAY_LENGTH


func total_dishes() -> int:
	var n := 0
	for id in dishes:
		n += int(dishes[id])
	return n


func ingredient_count(id: String) -> int:
	return int(ingredients.get(id, 0))


func dish_count(id: String) -> int:
	return int(dishes.get(id, 0))


func add_ingredient(id: String, amount := 1) -> void:
	ingredients[id] = ingredient_count(id) + amount


func take_ingredient(id: String, amount := 1) -> bool:
	if ingredient_count(id) < amount:
		return false
	ingredients[id] = ingredient_count(id) - amount
	return true


func has_ingredients(recipe_id: String) -> bool:
	var recipe: Dictionary = RECIPES[recipe_id]
	var need: Dictionary = recipe["ingredients"]
	for id in need:
		if ingredient_count(id) < int(need[id]):
			return false
	return true


func can_cook(recipe_id: String) -> bool:
	return total_dishes() < CARRY_MAX and has_ingredients(recipe_id)


func cook(recipe_id: String) -> bool:
	if not can_cook(recipe_id):
		return false
	var recipe: Dictionary = RECIPES[recipe_id]
	var need: Dictionary = recipe["ingredients"]
	for id in need:
		take_ingredient(id, int(need[id]))
	dishes[recipe_id] = dish_count(recipe_id) + 1
	return true


func eat_best() -> String:
	var best := ""
	var best_hunger := -1.0
	for id in DISH_ORDER:
		if dish_count(id) <= 0:
			continue
		var h := float(RECIPES[id]["hunger"])
		if h > best_hunger:
			best = id
			best_hunger = h
	if best == "":
		return ""
	dishes[best] = dish_count(best) - 1
	hunger = minf(100.0, hunger + best_hunger)
	mood = minf(100.0, mood + 3.0)
	return best


func tip_for(price: int) -> int:
	if mood >= 55.0:
		return int(round(float(price) * 0.18))
	return 0


func pay(amount: int) -> void:
	gold += amount
	day_income += amount


func guest_served() -> void:
	served += 1
	daily_served += 1
	mood = minf(100.0, mood + 4.0)


func guest_unhappy() -> void:
	unhappy += 1
	mood = maxf(0.0, mood - 7.0)


func advance_day() -> bool:
	if day >= DAYS:
		return false
	day += 1
	day_time = 0.0
	day_income = 0
	daily_served = 0
	health = minf(100.0, health + 20.0)
	energy = 100.0
	mood = minf(100.0, mood + 10.0)
	return true


func finish_run() -> void:
	state = "result"
	win = gold >= GOAL_GOLD and health > 0.0


func gold_progress() -> float:
	return clampf(float(gold) / float(GOAL_GOLD), 0.0, 1.0)


func order_weights() -> Dictionary:
	if day <= 1:
		return {"soup": 45, "fish": 35, "platter": 20}
	return {"soup": 25, "fish": 40, "platter": 35}


func pick_order() -> String:
	var weights := order_weights()
	var total := 0
	for id in weights:
		total += int(weights[id])
	var roll := rng.randi_range(1, total)
	var acc := 0
	for id in DISH_ORDER:
		acc += int(weights.get(id, 0))
		if roll <= acc:
			return id
	return "soup"
