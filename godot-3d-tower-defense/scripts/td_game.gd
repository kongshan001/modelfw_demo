extends Node3D

# 「暮苔隘口」主控：经济、波次、建造/升级/出售、索敌、弹丸与 VFX 结算、输入与胜负。
# 逻辑全部集中在 _step(dt)，headless 测试与真实 GPU 使用同一条代码路径。

const D := preload("res://scripts/td_data.gd")
const WorldScript := preload("res://scripts/td_world.gd")
const UIScript := preload("res://scripts/td_ui.gd")
const EnemyScript := preload("res://scripts/td_enemy.gd")
const TowerScript := preload("res://scripts/td_tower.gd")
const ProjectileScript := preload("res://scripts/td_projectile.gd")
const FxScript := preload("res://scripts/td_fx.gd")
const AudioScript := preload("res://scripts/td_audio.gd")

var world = null
var ui = null
var fx = null
var audio = null

var enemies: Array = []
var towers: Array = []
var projectiles: Array = []
var occupied: Array = []
var state := "prep"
var paused := false
var speed_index := 0
var muted := false
var wave_index := 0
var prep_timer := 0.0
var wave_time := 0.0
var spawn_queue: Array = []
var wave_total := 0
var wave_spawned := 0
var wave_cleared := 0
var clear_timer := 0.0
var boss = null
var lives := 20
var gold := 220
var kills := 0
var leaks_total := 0
var elapsed_run := 0.0
var selected_pad := -1
var selected_tower = null
var best_wave := 1
var seed_value := 20261130
var debug_lock_camera := false

var _rng := RandomNumberGenerator.new()
var _intro_shown: Dictionary = {}
var _preview_kind := ""
var _dragging := false
var _down := false
var _drag_start := Vector2.ZERO
var _last_mouse := Vector2.ZERO
var _left_down := false


func _ready() -> void:
	_setup_environment()
	world = WorldScript.new()
	world.name = "World"
	add_child(world)
	fx = FxScript.new()
	fx.name = "Fx"
	add_child(fx)
	audio = AudioScript.new()
	audio.name = "Audio"
	add_child(audio)
	audio.setup()
	for i in range(40):
		var p = ProjectileScript.new()
		add_child(p)
		p.setup(self)
		projectiles.append(p)
	var layer := CanvasLayer.new()
	layer.name = "HudLayer"
	add_child(layer)
	ui = UIScript.new()
	ui.name = "Hud"
	layer.add_child(ui)
	ui.game = self
	start_run(seed_value)


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0E0B12")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


# ---------------------------------------------------------------- run lifecycle

func start_run(seed_value_in: int = 20261130) -> void:
	seed_value = seed_value_in
	_rng.seed = seed_value
	for e in enemies:
		if e != null and is_instance_valid(e):
			e.queue_free()
	enemies.clear()
	for t in towers:
		if t != null and is_instance_valid(t):
			t.queue_free()
	towers.clear()
	for p in projectiles:
		if p != null:
			p.deactivate()
	fx.clear_all()
	occupied.clear()
	for i in range(D.PAD_POSITIONS.size()):
		occupied.append(null)
		world.set_pad_built(i, false)
	state = "prep"
	paused = false
	speed_index = 0
	wave_index = 0
	prep_timer = D.FIRST_PREP
	wave_time = 0.0
	spawn_queue.clear()
	wave_total = 0
	wave_spawned = 0
	wave_cleared = 0
	clear_timer = 0.0
	boss = null
	lives = D.START_LIVES
	gold = D.START_GOLD
	kills = 0
	leaks_total = 0
	elapsed_run = 0.0
	selected_pad = -1
	selected_tower = null
	_intro_shown.clear()
	world.set_lives_ratio(1.0)
	world.hide_selection()
	if best_wave < 1:
		best_wave = 1
	if ui != null:
		ui.banner("暮苔隘口 · 守住灯火", 2.6)
		ui.toast("点击金色圆台建塔 · 准备第 1 波", 3.6)
		ui.queue_redraw()
	if audio != null:
		audio.play("wave")


func won_or_lost() -> bool:
	return state == "won" or state == "lost"


func _update_build_preview() -> void:
	if selected_pad < 0 or selected_pad >= occupied.size() or occupied[selected_pad] != null:
		return
	var act := ""
	if ui != null:
		act = ui.hover_action
	if act.begins_with("build:"):
		var kind := act.substr(6)
		if kind != _preview_kind:
			_preview_kind = kind
			var def: Dictionary = D.tower_def(kind)
			world.show_selection(selected_pad, D.tower_range(kind, 1), def["accent"])
	elif _preview_kind != "":
		_preview_kind = ""
		world.show_selection(selected_pad, 0.0, D.C_GOLD)


func _process(delta: float) -> void:
	if not debug_lock_camera:
		var pan := Vector2.ZERO
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			pan.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			pan.x += 1.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			pan.y -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			pan.y += 1.0
		if pan.length_squared() > 0.001:
			world.pan_axis(pan, delta)
	if not paused and not won_or_lost():
		_step(delta * D.SPEEDS[speed_index])
	_update_build_preview()


func _step(dt: float) -> void:
	if won_or_lost():
		return
	elapsed_run += dt
	if state == "prep":
		prep_timer -= dt
		if prep_timer <= 0.0:
			prep_timer = 0.0
			start_wave()
	elif state == "wave":
		wave_time += dt
		while not spawn_queue.is_empty() and wave_time >= float(spawn_queue[0]["time"]):
			var entry: Dictionary = spawn_queue.pop_front()
			spawn_enemy_at(str(entry["kind"]), 0.0, float(entry["hp_scale"]), float(entry["speed_scale"]))
			wave_spawned += 1
		if spawn_queue.is_empty() and enemies.is_empty():
			clear_timer += dt
			if clear_timer >= 0.8:
				_wave_cleared()
	# 塔
	for t in towers:
		if t != null and is_instance_valid(t):
			t.tick(dt)
	# 敌人（复制，允许死亡/漏怪时移除）
	var snapshot: Array = enemies.duplicate()
	for e in snapshot:
		if e != null and is_instance_valid(e) and e.is_alive():
			e.tick(dt)
	# 弹丸
	for p in projectiles:
		if p != null and p.active:
			p.tick(dt)
	if boss != null and (not is_instance_valid(boss) or not boss.is_alive()):
		boss = null
	if state == "wave" and spawn_queue.is_empty() and enemies.is_empty() and clear_timer > 0.8:
		_wave_cleared()


func start_wave() -> void:
	if state != "prep":
		return
	state = "wave"
	wave_time = 0.0
	clear_timer = 0.0
	wave_cleared = 0
	wave_spawned = 0
	wave_total = 0
	boss = null
	spawn_queue.clear()
	var wd: Dictionary = D.wave_def(wave_index + 1)
	var hp_scale: float = D.wave_hp_scale(wave_index + 1)
	var sp_scale: float = D.wave_speed_scale(wave_index + 1)
	for g in wd["groups"]:
		var kind := str(g["kind"])
		var count := int(g["count"])
		var at := float(g["at"])
		var spacing := float(g["spacing"])
		for i in range(count):
			spawn_queue.append({
				"kind": kind,
				"time": at + spacing * float(i),
				"hp_scale": hp_scale,
				"speed_scale": sp_scale,
			})
		wave_total += count
	spawn_queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["time"]) < float(b["time"]))
	if ui != null:
		ui.banner("第 %d 波 · %s" % [wave_index + 1, str(wd["name"])], 2.2)
		for g in wd["groups"]:
			var k := str(g["kind"])
			if D.INTRO_TEXT.has(k) and not _intro_shown.has(k):
				_intro_shown[k] = true
				ui.toast(str(D.INTRO_TEXT[k]), 4.0)
	if audio != null:
		audio.play("wave")
	best_wave = maxi(best_wave, wave_index + 1)


func _wave_cleared() -> void:
	if state != "wave":
		return
	var wd: Dictionary = D.wave_def(wave_index + 1)
	var bonus := int(wd["bonus"])
	gold += bonus
	if ui != null:
		ui.toast("第 %d 波清除  +%d 金" % [wave_index + 1, bonus], 3.0)
	if audio != null:
		audio.play("clear")
	if wave_index >= D.WAVES.size() - 1:
		_win()
		return
	wave_index += 1
	state = "prep"
	prep_timer = D.PREP_TIME
	spawn_queue.clear()
	boss = null
	best_wave = maxi(best_wave, wave_index + 1)
	if ui != null:
		ui.banner("第 %d 波 · 准备" % (wave_index + 1), 2.0)
		ui.queue_redraw()
	# 下一波的新敌人预告
	var nwd: Dictionary = D.wave_def(wave_index + 1)
	for g in nwd["groups"]:
		var k := str(g["kind"])
		if D.INTRO_TEXT.has(k) and not _intro_shown.has(k):
			_intro_shown[k] = true
			ui.toast(str(D.INTRO_TEXT[k]), 3.6)


func _win() -> void:
	state = "won"
	paused = false
	best_wave = maxi(best_wave, D.WAVES.size())
	clear_selection()
	if ui != null:
		ui.banner("隘口守住了", 3.0)
		ui.queue_redraw()
	if audio != null:
		audio.play("win")


func _lose() -> void:
	state = "lost"
	paused = false
	best_wave = maxi(best_wave, wave_index + 1)
	clear_selection()
	if ui != null:
		ui.banner("隘口失守", 3.0)
		ui.queue_redraw()
	if audio != null:
		audio.play("lose")


# ---------------------------------------------------------------- wave/economy helpers

func early_call_bonus() -> int:
	if state != "prep":
		return 0
	return mini(D.EARLY_CALL_CAP, int(ceil(maxf(0.0, prep_timer) * D.EARLY_CALL_RATE)))


func early_call() -> int:
	if state != "prep":
		return 0
	var bonus := early_call_bonus()
	gold += bonus
	if ui != null:
		ui.toast("提前开波  +%d 金" % bonus, 2.2)
	if audio != null:
		audio.play("build")
	start_wave()
	return bonus


func spend_gold(amount: int) -> bool:
	if amount < 0:
		return false
	if gold < amount:
		return false
	gold -= amount
	return true


func tower_at_pad(index: int):
	if index < 0 or index >= occupied.size():
		return null
	return occupied[index]


# ---------------------------------------------------------------- selection / build

func select_pad(index: int) -> void:
	if index < 0 or index >= D.PAD_POSITIONS.size():
		clear_selection()
		return
	selected_pad = index
	_preview_kind = ""
	var t = tower_at_pad(index)
	selected_tower = t
	for tw in towers:
		if tw != null and is_instance_valid(tw):
			tw.set_selected(tw == t)
	if t != null:
		var def: Dictionary = D.tower_def(t.kind)
		world.show_selection(index, t.effective_range(), def["accent"])
	else:
		world.show_selection(index, 0.0, D.C_GOLD)
	if ui != null:
		ui.queue_redraw()


func select_tower(t) -> void:
	if t == null or not is_instance_valid(t):
		clear_selection()
		return
	select_pad(t.pad_index)


func clear_selection() -> void:
	selected_pad = -1
	selected_tower = null
	_preview_kind = ""
	for tw in towers:
		if tw != null and is_instance_valid(tw):
			tw.set_selected(false)
	if world != null:
		world.hide_selection()
	if ui != null:
		ui.queue_redraw()


func build_tower_at_selected(kind: String) -> bool:
	if won_or_lost():
		return false
	if kind == "" or not D.TOWERS.has(kind):
		return false
	if selected_pad < 0 or selected_pad >= occupied.size():
		toast("先点击一个空圆台")
		return false
	if occupied[selected_pad] != null:
		toast("这个圆台已经有塔了")
		return false
	var cost := int(D.tower_def(kind)["cost"])
	if not spend_gold(cost):
		toast("金币不足：需要 %d" % cost)
		return false
	var t = TowerScript.new()
	add_child(t)
	t.setup(self, world, selected_pad, kind)
	towers.append(t)
	occupied[selected_pad] = t
	world.set_pad_built(selected_pad, true)
	fx_build(t.get_muzzle_position(), D.tower_def(kind)["accent"])
	if audio != null:
		audio.play("build")
	if ui != null:
		ui.toast("建造 %s  -%d 金" % [str(D.tower_def(kind)["name"]), cost], 1.8)
	select_tower(t)
	return true


func upgrade_selected() -> bool:
	var t = selected_tower
	if t == null or not is_instance_valid(t):
		return false
	var cost: int = t.upgrade_cost()
	if cost < 0:
		toast("已经满级")
		return false
	if not t.upgrade():
		toast("金币不足：升级需要 %d" % cost)
		return false
	if audio != null:
		audio.play("upgrade")
	if ui != null:
		ui.queue_redraw()
	select_tower(t)
	return true


func sell_selected() -> bool:
	var t = selected_tower
	if t == null or not is_instance_valid(t):
		return false
	var idx: int = t.pad_index
	var refund: int = t.sell_value()
	gold += refund
	occupied[idx] = null
	towers.erase(t)
	fx.puff(t.global_position + Vector3(0, 1.2, 0), D.C_STONE.lightened(0.2), 5, 1.2)
	t.queue_free()
	world.set_pad_built(idx, false)
	clear_selection()
	if audio != null:
		audio.play("sell")
	if ui != null:
		ui.toast("出售  +%d 金" % refund, 1.8)
	return true


func cycle_selected_targeting() -> String:
	var t = selected_tower
	if t == null or not is_instance_valid(t):
		return ""
	var mode: String = t.cycle_targeting()
	if ui != null:
		ui.toast("索敌：%s" % str(TowerScript.TARGET_LABELS[mode]), 1.2)
		ui.queue_redraw()
	return mode


func toast(text: String) -> void:
	if ui != null:
		ui.toast(text, 2.0)


# ---------------------------------------------------------------- enemy lifecycle

func spawn_enemy_at(kind: String, dist: float, hp_scale: float, speed_scale: float):
	var e = EnemyScript.new()
	add_child(e)
	e.setup(self, world, kind, dist, hp_scale, speed_scale)
	enemies.append(e)
	if e.is_boss:
		boss = e
	return e


func _remove_enemy(e) -> void:
	var idx := enemies.find(e)
	if idx >= 0:
		enemies.remove_at(idx)


func on_enemy_hit(e, dealt: float, _magic: bool, source = null) -> void:
	if source != null and is_instance_valid(source):
		source.total_damage += dealt
	if fx != null:
		var accent := Color("#F4ECDC")
		if source != null and is_instance_valid(source):
			var def: Dictionary = D.tower_def(source.kind)
			accent = def["accent"]
		fx.hit(e.global_position + Vector3(0, e.height * 0.55, 0), accent, dealt >= 20.0)


func on_enemy_killed(e, source = null) -> void:
	_remove_enemy(e)
	if e == boss:
		boss = null
		if ui != null:
			ui.banner("熔心巨像倒下了", 2.6)
		world.shake(0.4)
		if audio != null:
			audio.play("boss_down")
	gold += int(e.bounty)
	kills += 1
	if source != null and is_instance_valid(source):
		source.kills += 1
	if e.kind != "spawnling" and state == "wave":
		wave_cleared += 1
	if fx != null:
		fx.death(e.global_position + Vector3(0, 0.2, 0), e.def["accent"], 1.0 + e.radius)
	if audio != null:
		audio.play("kill")
	if ui != null:
		ui.queue_redraw()


func on_enemy_leaked(e) -> void:
	_remove_enemy(e)
	lives -= int(e.leak)
	leaks_total += 1
	if e.kind != "spawnling" and state == "wave":
		wave_cleared += 1
	world.shake(0.22)
	if fx != null:
		fx.ring(Vector3(D.GATE_POS.x, 0, D.GATE_POS.y), D.C_RED, 3.2, 0.6)
		fx.puff(Vector3(D.GATE_POS.x, 0.5, D.GATE_POS.y), D.C_RED, 4, 1.2)
	if ui != null:
		ui.flash_red()
		ui.toast("漏怪！-%d 生命" % int(e.leak), 2.2)
	if audio != null:
		audio.play("leak")
	world.set_lives_ratio(float(lives) / float(D.START_LIVES))
	if lives <= 0:
		lives = 0
		_lose()


func on_boss_enrage(_e) -> void:
	if ui != null:
		ui.banner("熔心巨像 · 暴怒", 2.0)
	world.shake(0.3)
	if audio != null:
		audio.play("boss_enrage")


# ---------------------------------------------------------------- combat

func fire_projectile(kind: String, from: Vector3, target, damage: float, color: Color, aoe: float = 0.0, source = null) -> void:
	for p in projectiles:
		if p != null and not p.active:
			p.launch(kind, from, target, damage, color, aoe, source)
			return


func on_projectile_impact(p) -> void:
	var pos: Vector3 = p.position
	if p.kind == "shell":
		var radius: float = p.aoe
		var snapshot: Array = enemies.duplicate()
		for e in snapshot:
			if e == null or not is_instance_valid(e) or not e.is_alive():
				continue
			var d := Vector2(e.global_position.x - pos.x, e.global_position.z - pos.z).length()
			if d <= radius:
				e.take_damage(p.damage, false, p.source)
		if fx != null:
			fx.explosion(pos, p.accent, maxf(1.0, radius))
		world.shake(0.06)
		if audio != null:
			audio.play("cannon")
	else:
		var t = p.target
		if t != null and is_instance_valid(t) and t.is_alive():
			if fx != null:
				fx.hit(t.global_position + Vector3(0, t.height * 0.55, 0), p.accent, false)
			t.take_damage(p.damage, false, p.source)
		if audio != null:
			audio.play("arrow_hit")
	p.deactivate()


func cast_chain(tower, target, dmg: float, count: int, chain_range: float, color: Color) -> void:
	var hits: Array = []
	var pts: Array[Vector3] = []
	var used: Array = []
	var cur = target
	var falloff := 1.0
	for i in range(maxi(1, count)):
		if cur == null or not is_instance_valid(cur) or not cur.is_alive():
			break
		if used.has(cur):
			break
		used.append(cur)
		hits.append([cur, falloff])
		pts.append(cur.global_position + Vector3(0, cur.height * 0.55, 0))
		var best = null
		var best_d := chain_range
		for e in enemies:
			if e == null or not is_instance_valid(e) or not e.is_alive() or used.has(e):
				continue
			var d: float = e.global_position.distance_to(cur.global_position)
			if d < best_d:
				best_d = d
				best = e
		cur = best
		falloff *= 0.78
	if pts.is_empty():
		return
	if fx != null:
		var beam_col := Color(minf(1.0, color.r * 0.7), minf(1.0, color.g * 0.42), minf(1.0, color.b), 1.0)
		fx.chain(tower.get_muzzle_position(), pts, beam_col)
	for h in hits:
		var e = h[0]
		if e != null and is_instance_valid(e) and e.is_alive():
			e.take_damage(dmg * float(h[1]), true, tower)
	if audio != null:
		audio.play("storm")


func cast_frost(tower, target, dmg: float, aoe: float, slow: float, slow_time: float, color: Color) -> void:
	var center: Vector3 = target.global_position
	var hits := 0
	var snapshot: Array = enemies.duplicate()
	for e in snapshot:
		if e == null or not is_instance_valid(e) or not e.is_alive():
			continue
		var d := Vector2(e.global_position.x - center.x, e.global_position.z - center.z).length()
		if d <= aoe:
			e.take_damage(dmg, true, tower)
			e.apply_slow(slow, slow_time)
			hits += 1
	if fx != null:
		fx.frost_burst(center, Color(0.18, 0.75, 1.0), aoe)
	if audio != null:
		audio.play("frost")


func on_tower_fire(tower) -> void:
	if fx == null:
		return
	var def: Dictionary = D.tower_def(tower.kind)
	fx.spark(tower.get_muzzle_position(), def["accent"], 1, 1.2)
	if tower.kind == "cannon":
		world.shake(0.05)
	if audio != null:
		match tower.kind:
			"archer":
				audio.play("arrow")
			"storm":
				audio.play("storm_fire")
			"frost":
				audio.play("frost_fire")


func fx_build(pos: Vector3, color: Color) -> void:
	if fx != null:
		fx.ring(pos, color, 2.4, 0.55)
		fx.glow(pos, color, 1.2, 0.35)
		fx.spark(pos, color, 5, 1.8)


func shake(amount: float) -> void:
	if world != null:
		world.shake(amount)


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if ui != null:
			ui.pointer = mm.position
		if _dragging:
			world.pan_pixels(mm.relative)
		if _down and not _dragging and (mm.position - _drag_start).length() > 7.0:
			_dragging = true
			_left_down = true
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if ui != null:
			ui.pointer = mb.position
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			world.zoom_step(1.0)
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			world.zoom_step(-1.0)
			return
		if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = mb.pressed
			_last_mouse = mb.position
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_down = true
				_dragging = false
				_left_down = false
				_drag_start = mb.position
			else:
				var was_drag := _dragging
				_down = false
				_dragging = false
				if not was_drag and not _left_down:
					_handle_click(mb.position)
			return
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		match k.keycode:
			KEY_P, KEY_ESCAPE:
				if not won_or_lost():
					paused = not paused
					if ui != null:
						ui.queue_redraw()
			KEY_SPACE:
				if state == "prep":
					early_call()
				elif paused:
					paused = false
			KEY_TAB:
				speed_index = (speed_index + 1) % D.SPEEDS.size()
				toast("速度 %d×" % int(D.SPEEDS[speed_index]))
			KEY_1, KEY_2, KEY_3, KEY_4:
				var idx: int = int(k.keycode) - int(KEY_1)
				if idx >= 0 and idx < D.TOWER_ORDER.size():
					if selected_pad >= 0 and occupied[selected_pad] == null:
						build_tower_at_selected(D.TOWER_ORDER[idx])
			KEY_U:
				upgrade_selected()
			KEY_X:
				sell_selected()
			KEY_T:
				cycle_selected_targeting()
			KEY_Q:
				world.rotate_by(-4.0)
			KEY_E:
				world.rotate_by(4.0)
			KEY_M:
				muted = not muted
				if audio != null:
					audio.set_muted(muted)
				toast("音效：%s" % ("关" if muted else "开"))
			KEY_R:
				if won_or_lost():
					start_run(seed_value + 1)


func _handle_click(pos: Vector2) -> void:
	if ui == null:
		return
	if won_or_lost():
		var act: String = ui.action_at(pos)
		if act == "restart":
			start_run(seed_value + 1)
		return
	var action: String = ui.action_at(pos)
	if action != "":
		_do_action(action)
		return
	if ui.is_blocked(pos):
		return
	var ground: Vector3 = world.screen_to_ground(pos)
	var best := -1
	var best_d := 2.55
	for i in range(D.PAD_POSITIONS.size()):
		var pp: Vector2 = D.PAD_POSITIONS[i]
		var d := Vector2(ground.x, ground.z).distance_to(pp)
		if d < best_d:
			best_d = d
			best = i
	if best >= 0:
		select_pad(best)
	else:
		clear_selection()


func _do_action(action: String) -> void:
	if action.begins_with("build:"):
		build_tower_at_selected(action.substr(6))
	elif action == "upgrade":
		upgrade_selected()
	elif action == "sell":
		sell_selected()
	elif action == "target":
		cycle_selected_targeting()
	elif action == "early":
		early_call()
	elif action == "pause":
		if not won_or_lost():
			paused = not paused
			if ui != null:
				ui.queue_redraw()
	elif action == "speed":
		speed_index = (speed_index + 1) % D.SPEEDS.size()
		toast("速度 %d×" % int(D.SPEEDS[speed_index]))
	elif action == "mute":
		muted = not muted
		if audio != null:
			audio.set_muted(muted)
		toast("音效：%s" % ("关" if muted else "开"))
	elif action == "resume":
		paused = false
		if ui != null:
			ui.queue_redraw()
	elif action == "restart":
		start_run(seed_value + 1)


# ---------------------------------------------------------------- debug / test API

func debug_tick(dt: float) -> void:
	_step(dt)


func debug_add_gold(amount: int) -> void:
	gold += amount


func debug_start_wave(n: int) -> void:
	wave_index = clampi(n - 1, 0, D.WAVES.size() - 1)
	state = "prep"
	start_wave()


func debug_spawn_enemy(kind: String, dist: float = -1.0, hp_scale: float = -1.0, speed_scale: float = -1.0):
	var d := dist
	if d < 0.0:
		d = 8.0
	var hs := hp_scale
	if hs < 0.0:
		hs = D.wave_hp_scale(maxi(1, wave_index + 1))
	var ss := speed_scale
	if ss < 0.0:
		ss = D.wave_speed_scale(maxi(1, wave_index + 1))
	return spawn_enemy_at(kind, d, hs, ss)


func debug_kill_all_enemies(source = null) -> int:
	var n := 0
	var snapshot: Array = enemies.duplicate()
	for e in snapshot:
		if e != null and is_instance_valid(e) and e.is_alive():
			e.take_damage(999999.0, true, source)
			n += 1
	return n


func debug_force_lives(value: int) -> void:
	lives = value
	world.set_lives_ratio(float(lives) / float(D.START_LIVES))
	if lives <= 0:
		_lose()


func debug_clear_spawn_queue() -> void:
	spawn_queue.clear()


func debug_state() -> Dictionary:
	return {
		"state": state,
		"wave": wave_index + 1,
		"lives": lives,
		"gold": gold,
		"kills": kills,
		"leaks": leaks_total,
		"enemies": enemies.size(),
		"towers": towers.size(),
		"selected_pad": selected_pad,
	}
