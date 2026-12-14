extends Node2D
## 《残响中继站》主控：基地 ↔ 行动 ↔ 结算状态机；接线 UI、地图、玩家、敌人、规则、特效与演示 API。
## 单局 5 分钟；撤离成功入库，阵亡/超时遗失随身物资；器材柜、回响点与升级持久化。

const GameStateScript = preload("res://scripts/game_state.gd")
const RaidRulesScript = preload("res://scripts/raid_rules.gd")
const InventoryScript = preload("res://scripts/inventory.gd")
const MapScript = preload("res://scripts/station_map.gd")
const FxScript = preload("res://scripts/fx.gd")
const PlayerScript = preload("res://scripts/player.gd")
const EnemyScript = preload("res://scripts/enemy.gd")
const EnemyBulletScript = preload("res://scripts/enemy_bullet.gd")
const ChestScript = preload("res://scripts/loot_chest.gd")
const ExtractionScript = preload("res://scripts/extraction_zone.gd")
const PickupScript = preload("res://scripts/pickup.gd")
const HudScript = preload("res://scripts/hud.gd")
const BackpackScript = preload("res://scripts/backpack_panel.gd")
const BaseScript = preload("res://scripts/base_screen.gd")
const ResultScript = preload("res://scripts/result_screen.gd")
const CrosshairScript = preload("res://scripts/crosshair.gd")
const ItemsScript = preload("res://scripts/items.gd")
const SdfFieldScript = preload("res://scripts/sdf_field.gd")
const UI = preload("res://scripts/ui_theme.gd")

const SEARCH_DISTANCE := 68.0
const PICKUP_RADIUS := 30.0
const VIEW_SIZE := Vector2(1280.0, 720.0)

var state
var mode := "boot"
var raid_active := false

var lighting_layer: CanvasLayer
var light_rect: ColorRect
var light_mat: ShaderMaterial
var sdf_rect: ColorRect
var sdf_mat: ShaderMaterial
var sdf_field = null
var lighting_mode := "sdf"       # "sdf"（手电软阴影）| "dusk"（旧暮色 shader，F2 A/B）
var debug_mode := 0              # 0 关 / 1 SDF / 2 可见度 / 3 原始光锥（F3）
var sdf_quality := "medium"
var sdf_steps := SdfFieldScript.DEFAULT_STEPS
var sdf_k := SdfFieldScript.DEFAULT_K
var sdf_cone_half := SdfFieldScript.CONE_HALF_DEFAULT
var sdf_cone_range := SdfFieldScript.CONE_RANGE_DEFAULT
var sdf_build_ms := 0.0
var sdf_resolution := SdfFieldScript.DEFAULT_RES
var stealth_exposure := 0.0
var ui_layer: CanvasLayer
var hud
var backpack
var crosshair
var base_screen
var result_screen

var world: Node2D
var map_visual: Node2D
var map_sprite: Sprite2D
var map_texture: ImageTexture
var map_baked := false
var map_bake_pending := false
var map_collision: StaticBody2D
var fx
var player
var camera: Camera2D
var chests: Array = []
var enemies: Array = []
var bullets: Array = []
var pickups: Array = []
var extraction
var rules
var inventory

var chests_opened := 0
var kills := 0
var demo_god := false
var rules_frozen := false
var demo_manual_interaction := false
var nearest_chest = null

var _shake := 0.0
var _cull_accum := 0.0
var _last_result: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	state = GameStateScript.new()
	state.load_save()
	_build_layers()
	_build_sdf(SdfFieldScript.DEFAULT_RES)
	call_deferred("_bake_map_visual")
	show_base()


func _exit_tree() -> void:
	if get_tree() != null:
		get_tree().paused = false
	UI.clear_cache()


func _build_layers() -> void:
	lighting_layer = CanvasLayer.new()
	lighting_layer.name = "DuskLighting"
	lighting_layer.layer = 3
	lighting_layer.visible = false
	add_child(lighting_layer)
	light_rect = ColorRect.new()
	light_rect.name = "DuskOverlay"
	light_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	light_rect.position = Vector2.ZERO
	light_rect.size = VIEW_SIZE
	light_mat = ShaderMaterial.new()
	light_mat.shader = load("res://shaders/dusk_overlay.gdshader")
	light_mat.set_shader_parameter("aspect", VIEW_SIZE.x / VIEW_SIZE.y)
	light_rect.material = light_mat
	light_rect.visible = false
	lighting_layer.add_child(light_rect)

	sdf_rect = ColorRect.new()
	sdf_rect.name = "SdfFlashlight"
	sdf_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sdf_rect.position = Vector2.ZERO
	sdf_rect.size = VIEW_SIZE
	sdf_mat = ShaderMaterial.new()
	sdf_mat.shader = load("res://shaders/sdf_flashlight.gdshader")
	sdf_mat.set_shader_parameter("world_size", MapScript.WORLD_SIZE)
	sdf_mat.set_shader_parameter("sdf_max_dist", SdfFieldScript.MAX_DIST)
	sdf_mat.set_shader_parameter("cone_half", sdf_cone_half)
	sdf_mat.set_shader_parameter("cone_range", sdf_cone_range)
	sdf_mat.set_shader_parameter("penumbra_k", sdf_k)
	sdf_mat.set_shader_parameter("march_steps", sdf_steps)
	sdf_rect.material = sdf_mat
	lighting_layer.add_child(sdf_rect)

	ui_layer = CanvasLayer.new()
	ui_layer.name = "UILayer"
	ui_layer.layer = 10
	ui_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ui_layer)

	hud = HudScript.new()
	hud.name = "Hud"
	hud.visible = false
	ui_layer.add_child(hud)

	backpack = BackpackScript.new()
	backpack.name = "Backpack"
	backpack.visible = false
	ui_layer.add_child(backpack)
	backpack.use_requested.connect(_on_backpack_use)
	backpack.drop_requested.connect(_on_backpack_drop)
	backpack.closed.connect(_on_backpack_closed)

	crosshair = CrosshairScript.new()
	crosshair.name = "Crosshair"
	crosshair.visible = false
	ui_layer.add_child(crosshair)


func _bake_map_visual() -> void:
	if map_baked or map_bake_pending:
		return
	if DisplayServer.get_name() == "headless":
		return
	map_bake_pending = true
	var vp := SubViewport.new()
	vp.size = Vector2i(int(MapScript.WORLD_SIZE.x), int(MapScript.WORLD_SIZE.y))
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	var painter = MapScript.new()
	vp.add_child(painter)
	get_tree().root.add_child(vp)
	for _i in range(2):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	get_tree().root.remove_child(vp)
	vp.queue_free()
	map_bake_pending = false
	if img == null or img.is_empty():
		return
	if img.get_width() != int(MapScript.WORLD_SIZE.x):
		return
	map_texture = ImageTexture.create_from_image(img)
	map_baked = true
	if mode == "raid" and map_sprite != null and is_instance_valid(map_sprite):
		map_sprite.texture = map_texture
		if map_visual != null and is_instance_valid(map_visual):
			map_visual.visible = false


# ─────────────────────────── SDF / 潜行光照 ───────────────────────────

func _build_sdf(res := SdfFieldScript.DEFAULT_RES) -> void:
	if sdf_field == null:
		sdf_field = SdfFieldScript.new()
	sdf_field.build([], res)
	sdf_build_ms = sdf_field.build_ms
	sdf_resolution = sdf_field.res
	if sdf_mat != null and sdf_field.tex != null:
		sdf_mat.set_shader_parameter("sdf_tex", sdf_field.tex)


func _apply_lighting_mode() -> void:
	if light_rect != null:
		light_rect.visible = lighting_mode == "dusk"
	if sdf_rect != null:
		sdf_rect.visible = lighting_mode == "sdf"


func _toggle_flashlight() -> void:
	if player == null or not is_instance_valid(player) or not raid_active:
		return
	player.flashlight_on = not player.flashlight_on
	_update_lighting()
	if hud != null:
		hud.flash_on = player.flashlight_on
		if player.flashlight_on:
			hud.announce("手电已开启 · 视野更亮，但更容易被发现", UI.AMBER, 2.0)
		else:
			hud.announce("手电已关闭 · 敌人侦测范围 ×%.2f" % SdfFieldScript.FLASH_OFF_DETECT_MUL, UI.MINT, 2.2)
	if player.has_method("queue_redraw"):
		player.queue_redraw()


func _set_flashlight(on: bool) -> void:
	if player == null or not is_instance_valid(player):
		return
	if player.flashlight_on != on:
		_toggle_flashlight()


func _cycle_lighting_mode() -> void:
	lighting_mode = "dusk" if lighting_mode == "sdf" else "sdf"
	if lighting_mode == "dusk":
		debug_mode = 0
	_apply_lighting_mode()
	_update_lighting()
	if hud != null:
		hud.lighting_mode = lighting_mode
		hud.debug_mode = debug_mode
		if mode == "raid":
			hud.announce("光照模式：经典暮色 (F2)" if lighting_mode == "dusk" else "光照模式：SDF 手电软阴影 (F2)", UI.MINT, 1.8)


func _set_lighting_mode(m: String) -> void:
	var norm := "dusk" if m == "dusk" else "sdf"
	if norm == "dusk":
		debug_mode = 0
	if lighting_mode != norm:
		lighting_mode = norm
	_apply_lighting_mode()
	_update_lighting()
	if hud != null:
		hud.lighting_mode = lighting_mode
		hud.debug_mode = debug_mode


func _cycle_debug_view() -> void:
	debug_mode = (debug_mode + 1) % 4
	if debug_mode != 0:
		lighting_mode = "sdf"
	_apply_lighting_mode()
	_update_lighting()
	if hud != null:
		hud.debug_mode = debug_mode
		hud.lighting_mode = lighting_mode
		var names := ["关闭", "SDF 距离场", "360° 软阴影可见度", "手电光锥与半影"]
		if mode == "raid":
			hud.announce("调试视图：%s (F3)" % names[debug_mode], UI.AMBER if debug_mode != 0 else UI.MINT, 1.8)


func _set_debug_mode(mode_value: int) -> void:
	debug_mode = clampi(mode_value, 0, 3)
	if debug_mode != 0 and lighting_mode != "sdf":
		lighting_mode = "sdf"
	_apply_lighting_mode()
	_update_lighting()
	if hud != null:
		hud.debug_mode = debug_mode
		hud.lighting_mode = lighting_mode


func _update_stealth(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var seen := false
	var peak := 0.0
	for en in enemies:
		if not is_instance_valid(en) or not en.is_alive():
			continue
		if bool(en.target_visible):
			seen = true
			peak = 1.0
		elif en.state == "CHASE" or en.state == "ATTACK" or en.state == "ALERT":
			peak = maxf(peak, 0.55)
		elif en.state == "PATROL" and en.has_method("has_clear_sight"):
			var d: float = en.global_position.distance_to(player.global_position)
			var eff: float = en.effective_detect_range()
			if d <= eff and en.has_clear_sight():
				peak = maxf(peak, clampf(1.0 - d / maxf(eff, 1.0), 0.15, 0.5))
	stealth_exposure = move_toward(stealth_exposure, peak, maxf(delta, 0.016) * 3.0)
	if hud != null:
		hud.flash_on = player.flashlight_on
		hud.stealth_exposure = stealth_exposure
		hud.stealth_seen = seen
		hud.debug_mode = debug_mode
		hud.lighting_mode = lighting_mode


# ─────────────────────────── 状态切换 ───────────────────────────

func show_base() -> void:
	if get_tree() != null:
		get_tree().paused = false
	raid_active = false
	_clear_result()
	_clear_world()
	if hud != null:
		hud.visible = false
	if backpack != null:
		backpack.visible = false
	if crosshair != null:
		crosshair.visible = false
	if lighting_layer != null:
		lighting_layer.visible = false
	if base_screen != null:
		base_screen.queue_free()
		base_screen = null
	base_screen = BaseScript.new()
	base_screen.name = "BaseScreen"
	ui_layer.add_child(base_screen)
	base_screen.configure(state)
	base_screen.deploy_requested.connect(start_raid)
	base_screen.upgrade_requested.connect(_on_upgrade_requested)
	base_screen.sell_requested.connect(_on_sell_requested)
	mode = "base"


func start_raid() -> void:
	if get_tree().paused:
		get_tree().paused = false
	_clear_result()
	_clear_world()
	if base_screen != null:
		base_screen.queue_free()
		base_screen = null
	mode = "raid"
	raid_active = true
	demo_god = false
	rules_frozen = false
	demo_manual_interaction = false
	chests_opened = 0
	kills = 0
	nearest_chest = null
	_shake = 0.0
	_cull_accum = 0.0
	rules = RaidRulesScript.new()
	inventory = InventoryScript.new()
	inventory.add_item("medgel", state.starting_medgels())

	world = Node2D.new()
	world.name = "RaidWorld"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	move_child(world, 0)
	map_collision = MapScript.build_collision(world)

	map_visual = MapScript.new()
	map_visual.name = "MapLive"
	map_visual.visible = not map_baked
	world.add_child(map_visual)
	if map_texture != null:
		map_sprite = Sprite2D.new()
		map_sprite.name = "MapBaked"
		map_sprite.texture = map_texture
		map_sprite.centered = false
		map_sprite.z_index = -10
		world.add_child(map_sprite)

	extraction = ExtractionScript.new()
	extraction.name = "Extraction"
	extraction.configure(MapScript.EXTRACTION_RECT)
	world.add_child(extraction)

	chests = []
	for i in range(MapScript.CHESTS.size()):
		var cdef: Dictionary = MapScript.CHESTS[i]
		var ch = ChestScript.new()
		ch.configure(i, int(cdef["tier"]), cdef["pos"])
		world.add_child(ch)
		chests.append(ch)

	if sdf_field == null or sdf_field.grid.is_empty():
		_build_sdf(SdfFieldScript.DEFAULT_RES)
	stealth_exposure = 0.0

	player = PlayerScript.new()
	player.global_position = MapScript.PLAYER_START
	player.damage = state.weapon_damage()
	world.add_child(player)
	player.fired.connect(_on_player_fired)
	player.hurt.connect(_on_player_hurt)
	player.died.connect(_on_player_died)
	player.dashed.connect(_on_player_dashed)
	player.notify.connect(_on_player_notify)

	enemies = []
	for edef in MapScript.ENEMIES:
		var en = EnemyScript.new()
		en.configure(str(edef["archetype"]), edef["pos"], edef["patrol"], player)
		en.sdf_field = sdf_field
		world.add_child(en)
		en.shoot_requested.connect(_on_enemy_shoot)
		en.killed.connect(_on_enemy_killed)
		en.alerted.connect(_on_enemy_alerted)
		enemies.append(en)

	fx = FxScript.new()
	fx.name = "Fx"
	world.add_child(fx)

	camera = Camera2D.new()
	camera.name = "Camera"
	camera.position = player.global_position
	camera.zoom = Vector2(1.25, 1.25)
	camera.position_smoothing_enabled = false
	camera.limit_left = 80
	camera.limit_top = 80
	camera.limit_right = 2320
	camera.limit_bottom = 1420
	world.add_child(camera)
	camera.make_current()

	hud.player = player
	hud.rules = rules
	hud.inventory = inventory
	hud.enemies = enemies
	hud.chests = chests
	hud.extraction = extraction
	hud.kills = 0
	hud.chests_opened = 0
	hud.zone_name = ""
	hud.hurt_flash = 0.0
	hud.announce_time = 0.0
	hud.set_prompt("", -1.0, "")
	hud.flash_on = true
	hud.stealth_exposure = 0.0
	hud.stealth_seen = false
	hud.debug_mode = debug_mode
	hud.lighting_mode = lighting_mode
	hud.visible = true
	backpack.configure(inventory)
	backpack.visible = false
	crosshair.override_pos = Vector2(-1, -1)
	crosshair.spread = 0.0
	crosshair.visible = true
	lighting_layer.visible = true
	_apply_lighting_mode()
	_update_camera(0.0)
	_update_lighting()
	hud.announce("行动开始 · 搜刮补给箱，或撑到 01:30 激活撤离点", UI.MINT, 3.2)


func _clear_world() -> void:
	if world != null and is_instance_valid(world):
		if world.get_parent() != null:
			world.get_parent().remove_child(world)
		world.queue_free()
	world = null
	map_visual = null
	map_sprite = null
	map_collision = null
	fx = null
	player = null
	camera = null
	extraction = null
	chests = []
	enemies = []
	bullets = []
	pickups = []
	nearest_chest = null
	rules = null
	inventory = null


func _clear_result() -> void:
	if result_screen != null and is_instance_valid(result_screen):
		result_screen.queue_free()
	result_screen = null


func _on_upgrade_requested(id: String) -> void:
	var res: Dictionary = state.buy_upgrade(id)
	var def: Dictionary = GameStateScript.UPGRADES.get(id, {})
	if bool(res.get("ok", false)):
		if base_screen != null:
			base_screen.refresh()
			base_screen.set_feedback("%s 升至 Lv.%d · 永久生效" % [str(def.get("name", id)), int(res.get("level", 0))], UI.MINT)
	else:
		if base_screen != null:
			base_screen.set_feedback(str(res.get("reason", "无法升级")), UI.CORAL)


func _on_sell_requested() -> void:
	var res: Dictionary = state.sell_warehouse()
	if base_screen != null:
		base_screen.refresh()
		if int(res.get("count", 0)) > 0:
			base_screen.set_feedback("回收 %d 件器材 · +%d 回响点" % [int(res["count"]), int(res["credits"])], UI.MINT)
		else:
			base_screen.set_feedback("器材柜是空的", UI.DIM)


# ─────────────────────────── 输入 ───────────────────────────

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke: InputEventKey = event
	if not ke.pressed or ke.echo:
		return
	if mode == "raid" and raid_active:
		if backpack.visible:
			if ke.keycode == KEY_TAB or ke.keycode == KEY_I or ke.keycode == KEY_ESCAPE:
				_close_backpack()
				get_viewport().set_input_as_handled()
			return
		match ke.keycode:
			KEY_TAB, KEY_I:
				_open_backpack()
				get_viewport().set_input_as_handled()
			KEY_R:
				if player != null and not player.dead:
					player.start_reload()
			KEY_F:
				_toggle_flashlight()
				get_viewport().set_input_as_handled()
			KEY_F2:
				_cycle_lighting_mode()
				get_viewport().set_input_as_handled()
			KEY_F3:
				_cycle_debug_view()
				get_viewport().set_input_as_handled()
			_:
				pass
	elif mode == "base" and base_screen != null:
		if ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER or ke.keycode == KEY_SPACE:
			start_raid()
			get_viewport().set_input_as_handled()
	elif mode == "result" and result_screen != null:
		if ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER or ke.keycode == KEY_SPACE:
			start_raid()
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_ESCAPE or ke.keycode == KEY_TAB:
			show_base()
			get_viewport().set_input_as_handled()


func _open_backpack() -> void:
	if mode != "raid" or not raid_active or backpack.visible:
		return
	backpack.configure(inventory)
	backpack.open()
	if crosshair != null:
		crosshair.visible = false
	get_tree().paused = true


func _close_backpack() -> void:
	if get_tree().paused:
		get_tree().paused = false
	backpack.close()
	if crosshair != null and mode == "raid" and raid_active:
		crosshair.visible = true


func _on_backpack_closed() -> void:
	_close_backpack()


func _on_backpack_use(entry_index: int) -> void:
	if inventory == null or entry_index < 0 or entry_index >= inventory.entries.size():
		return
	var e: Dictionary = inventory.entries[entry_index]
	var item: Dictionary = ItemsScript.get_item(str(e["id"]))
	if str(item.get("kind", "")) != "consumable":
		backpack.set_feedback("该物品无法直接使用", UI.DIM)
		return
	if player != null and player.hp >= player.max_hp - 0.01:
		backpack.set_feedback("生命已满，无需使用", UI.DIM)
		return
	var res: Dictionary = inventory.use_at(entry_index)
	if bool(res.get("ok", false)):
		var healed := 0.0
		if player != null:
			healed = player.heal(float(res.get("heal", 0)))
		backpack.set_feedback("%s · 回复 %d 生命" % [str(item["name"]), int(round(healed))], UI.MINT)
		if fx != null and player != null:
			fx.add_float(player.global_position + Vector2(0, -26), "+%d" % int(round(healed)), UI.MINT, 18)
		backpack.refresh()


func _on_backpack_drop(entry_index: int) -> void:
	if inventory == null or entry_index < 0 or entry_index >= inventory.entries.size():
		return
	var res: Dictionary = inventory.drop_at(entry_index)
	if bool(res.get("ok", false)) and world != null and player != null:
		var p = PickupScript.new()
		p.configure(str(res["id"]), int(res["count"]), player.global_position + Vector2(18, 14))
		world.add_child(p)
		pickups.append(p)
		var item: Dictionary = ItemsScript.get_item(str(res["id"]))
		backpack.set_feedback("已丢弃 %s ×%d（0.6 秒后可自动拾回）" % [str(item.get("name", res["id"])), int(res["count"])], UI.AMBER)
		backpack.refresh()


# ─────────────────────────── 每帧逻辑 ───────────────────────────

func _process(delta: float) -> void:
	if mode == "raid" and raid_active and not get_tree().paused:
		_raid_tick(delta)


func _raid_tick(delta: float) -> void:
	if player == null or rules == null or extraction == null:
		return
	_update_interaction(delta)
	_update_pickups(delta)
	var in_zone: bool = not player.dead and extraction.contains(player.global_position)
	var ev: Dictionary = {}
	if not rules_frozen:
		ev = rules.tick(delta, in_zone)
	if bool(ev.get("activated", false)):
		_on_extraction_activated()
	var prog: float = rules.progress_ratio() if rules.activated else 0.0
	extraction.update_state(rules.activated, prog, in_zone)
	hud.kills = kills
	hud.chests_opened = chests_opened
	var z: Dictionary = MapScript.zone_at(player.global_position)
	if not z.is_empty():
		hud.zone_name = "%s · %s" % [str(z["id"]), str(z["name"])]
	elif in_zone:
		hud.zone_name = "南侧升降台"
	else:
		hud.zone_name = ""
	_update_camera(delta)
	_update_lighting()
	_update_stealth(delta)
	_update_cull(delta)
	if crosshair != null and player != null:
		crosshair.spread = player.recoil
	if bool(ev.get("extracted", false)):
		_finish_run(true, "撤离成功")
		return
	if bool(ev.get("timeout", false)):
		_finish_run(false, "超时")


func _update_interaction(delta: float) -> void:
	if demo_manual_interaction:
		return
	if player == null or player.dead:
		hud.set_prompt("", -1.0, "")
		return
	var best = null
	var best_d := SEARCH_DISTANCE
	for ch in chests:
		if not is_instance_valid(ch):
			continue
		var d: float = player.global_position.distance_to(ch.global_position)
		if d <= best_d:
			best_d = d
			best = ch
	for ch in chests:
		if is_instance_valid(ch) and ch != best and ch.progress > 0.0:
			ch.cancel_search()
	nearest_chest = best
	var e_held := Input.is_physical_key_pressed(KEY_E)
	if best != null:
		if not e_held:
			best.cancel_search()
		if best.loot.is_empty():
			hud.set_prompt("空补给箱", -1.0, "这里已经搜空了")
			return
		var label := "精英补给箱" if best.tier == 1 else "补给箱"
		if e_held:
			var res: Dictionary = best.search_tick(delta, inventory)
			if bool(res.get("done", false)):
				_on_chest_searched(best, res)
				if best.loot.is_empty():
					hud.set_prompt("补给箱已搜空", -1.0, "背包 %d / %d 格" % [inventory.cells_used(), inventory.CAPACITY])
				else:
					hud.set_prompt("背包已满 · 箱内还剩 %d 件" % best.loot_count(), -1.0, "腾出空间后可以再搜")
			else:
				hud.set_prompt("正在搜索%s" % label, float(res.get("ratio", 0.0)), "保持按住 E · 箱内约 %d 件" % best.loot_count())
			return
		hud.set_prompt("按住 E 搜索%s" % label, -1.0, "箱内约 %d 件 · 背包 %d / %d 格" % [best.loot_count(), inventory.cells_used(), inventory.CAPACITY])
		return
	if rules.activated and extraction.contains(player.global_position):
		hud.set_prompt("撤离中 %.1f / %.1f 秒" % [rules.progress, RaidRulesScript.EXTRACT_HOLD], rules.progress_ratio(), "留在升降台内 · 离开会清零")
		return
	hud.set_prompt("", -1.0, "")


func _update_pickups(_delta: float) -> void:
	for i in range(pickups.size() - 1, -1, -1):
		var p = pickups[i]
		if not is_instance_valid(p):
			pickups.remove_at(i)
			continue
		if player == null or player.dead or not p.can_collect():
			continue
		if p.global_position.distance_to(player.global_position) <= PICKUP_RADIUS:
			var got: int = inventory.add_item(p.id, p.count)
			if got > 0:
				var item: Dictionary = ItemsScript.get_item(p.id)
				if fx != null:
					fx.add_float(p.global_position + Vector2(0, -18), "+%s ×%d" % [str(item.get("name", p.id)), got], UI.MINT, 15)
				p.count -= got
				if p.count <= 0:
					pickups.remove_at(i)
					p.queue_free()
				else:
					p.queue_redraw()


func _on_chest_searched(chest, res: Dictionary) -> void:
	var first := bool(res.get("first", false))
	if first:
		chests_opened += 1
		var newly: bool = rules.register_chest_search()
		if newly:
			_on_extraction_activated()
	var added: Dictionary = res.get("added", {})
	var parts: Array = []
	var total := 0
	for id in added:
		parts.append("%s ×%d" % [str(ItemsScript.get_item(id)["name"]), int(added[id])])
		total += int(added[id])
	if total > 0 and fx != null:
		var label := "+" + "、".join(parts)
		if parts.size() > 2:
			label = "+%d 件器材" % total
		fx.add_float(chest.global_position + Vector2(0, -30), label, UI.MINT, 15)
		fx.add_ring(chest.global_position, 36.0, UI.MINT, 2.5, 0.35)


func _on_extraction_activated() -> void:
	hud.announce("撤离点已激活！前往南侧升降台", UI.MINT, 4.0)
	if fx != null and extraction != null:
		fx.add_ring(extraction.global_position, 120.0, UI.MINT, 3.0, 0.6)


func _update_camera(delta: float) -> void:
	if camera == null or player == null:
		return
	var target: Vector2 = player.global_position + player.aim_dir * 26.0
	if delta <= 0.0:
		camera.position = target
	else:
		camera.position = camera.position.lerp(target, clampf(1.0 - exp(-7.5 * delta), 0.0, 1.0))
	_shake = maxf(0.0, _shake - delta * 1.5)
	if _shake > 0.0:
		var s := _shake * _shake
		var t := float(Time.get_ticks_msec()) * 0.001
		camera.offset = Vector2(9.0 * s * sin(t * 57.0), 7.0 * s * sin(t * 43.0 + 1.3))
	else:
		camera.offset = Vector2.ZERO


func _add_shake(amount: float) -> void:
	_shake = clampf(_shake + amount, 0.0, 1.0)


func _update_lighting() -> void:
	if light_mat == null or camera == null or player == null:
		return
	var center: Vector2 = camera.get_screen_center_position()
	var zoom: float = camera.zoom.x if camera.zoom.x > 0.01 else 1.0
	var vis: Vector2 = VIEW_SIZE / zoom
	var p_uv: Vector2 = (player.global_position - center) / vis + Vector2(0.5, 0.5)
	light_mat.set_shader_parameter("player_uv", p_uv)
	light_mat.set_shader_parameter("aim_dir", player.aim_dir)
	var sorted: Array = []
	for raw in MapScript.LAMPS:
		var lp: Vector2 = raw
		sorted.append({"p": lp, "d": lp.distance_squared_to(player.global_position)})
	sorted.sort_custom(func(a, b): return float(a["d"]) < float(b["d"]))
	var lamp_world: Array = []
	for i in range(3):
		if i < sorted.size():
			var lp2: Vector2 = sorted[i]["p"]
			lamp_world.append(lp2)
			var uv: Vector2 = (lp2 - center) / vis + Vector2(0.5, 0.5)
			light_mat.set_shader_parameter("lamp%d_uv" % i, uv)
		else:
			lamp_world.append(Vector2(-9999, -9999))
			light_mat.set_shader_parameter("lamp%d_uv" % i, Vector2(-1, -1))
	var extract_on: bool = extraction != null and rules != null and rules.activated
	var extract_pos := Vector2(-9999, -9999)
	if extract_on:
		extract_pos = extraction.global_position
		var euv: Vector2 = (extraction.global_position - center) / vis + Vector2(0.5, 0.5)
		light_mat.set_shader_parameter("extract_uv", euv)
		light_mat.set_shader_parameter("extract_power", 1.0)
	else:
		light_mat.set_shader_parameter("extract_uv", Vector2(-1, -1))
		light_mat.set_shader_parameter("extract_power", 0.0)
	if sdf_mat != null:
		sdf_mat.set_shader_parameter("view_center", center)
		sdf_mat.set_shader_parameter("view_span", vis)
		sdf_mat.set_shader_parameter("player_pos", player.global_position)
		sdf_mat.set_shader_parameter("aim_dir", player.aim_dir)
		sdf_mat.set_shader_parameter("flash_on", 1.0 if player.flashlight_on else 0.0)
		sdf_mat.set_shader_parameter("cone_half", sdf_cone_half)
		sdf_mat.set_shader_parameter("cone_range", sdf_cone_range)
		sdf_mat.set_shader_parameter("penumbra_k", sdf_k)
		sdf_mat.set_shader_parameter("march_steps", sdf_steps)
		sdf_mat.set_shader_parameter("debug_mode", debug_mode)
		for i in range(3):
			sdf_mat.set_shader_parameter("lamp%d_world" % i, lamp_world[i])
		sdf_mat.set_shader_parameter("extract_world", extract_pos)
		sdf_mat.set_shader_parameter("extract_power", 1.0 if extract_on else 0.0)


func _update_cull(delta: float) -> void:
	_cull_accum += delta
	if _cull_accum < 0.12:
		return
	_cull_accum = 0.0
	if camera == null:
		return
	var center: Vector2 = camera.get_screen_center_position()
	var range_sq := 880.0 * 880.0
	for ch in chests:
		if is_instance_valid(ch):
			ch.visible = ch.global_position.distance_squared_to(center) <= range_sq
	for en in enemies:
		if is_instance_valid(en):
			en.visible = en.global_position.distance_squared_to(center) <= range_sq


func _finish_run(success: bool, reason: String) -> void:
	if not raid_active:
		return
	raid_active = false
	if get_tree().paused:
		get_tree().paused = false
	backpack.visible = false
	var summary: Dictionary = {}
	if success:
		summary = state.transfer_loot(inventory.entries)
	else:
		summary = state.lose_run(inventory.entries)
	inventory.clear()
	var run_info := {
		"success": success,
		"reason": reason,
		"elapsed": rules.elapsed,
		"chests": rules.chests_searched,
		"kills": kills,
		"summary": summary,
		"credits_after": state.credits,
		"stash_used": state.warehouse.size(),
		"stash_cap": state.stash_capacity(),
	}
	_last_result = run_info
	if world != null and is_instance_valid(world):
		world.process_mode = Node.PROCESS_MODE_DISABLED
	if player != null and is_instance_valid(player):
		player.control_enabled = false
	hud.set_prompt("", -1.0, "")
	hud.visible = false
	if crosshair != null:
		crosshair.visible = false
	mode = "result"
	_clear_result()
	result_screen = ResultScript.new()
	result_screen.name = "ResultScreen"
	ui_layer.add_child(result_screen)
	result_screen.configure(run_info, state)
	result_screen.deploy_requested.connect(start_raid)
	result_screen.base_requested.connect(show_base)


# ─────────────────────────── 信号接线 ───────────────────────────

func _on_player_fired(from: Vector2, to: Vector2, hit_kind: String) -> void:
	if fx != null:
		fx.add_tracer(from, to, Color("ecfff8") if hit_kind == "enemy" else Color("f7ecd7"), 2.2)
		var dir := Vector2.LEFT
		if player != null:
			dir = player.aim_dir
		if hit_kind == "enemy":
			fx.spawn_hit_burst(to, dir, Color("ff7a66"), 10)
			_add_shake(0.11)
		elif hit_kind == "wall":
			fx.spawn_sparks(to, -dir, Color("ffc978"), 5, 180.0)
			_add_shake(0.06)
	if hit_kind == "none":
		_add_shake(0.07)


func _on_player_hurt(amount: float) -> void:
	hud.hurt_flash = 1.0
	_add_shake(0.3)
	if fx != null and player != null:
		fx.add_float(player.global_position + Vector2(0, -26), "-%d" % int(round(amount)), UI.CORAL, 17)


func _on_player_died() -> void:
	_finish_run(false, "阵亡")


func _on_player_dashed(from: Vector2, dir: Vector2) -> void:
	if fx != null:
		fx.add_ring(from, 30.0, UI.MINT, 2.5, 0.25)
		fx.add_tracer(from, from - dir * 26.0, Color(0.37, 0.89, 0.75), 4.0)


func _on_player_notify(text: String, color: Color) -> void:
	hud.announce(text, color, 1.6)


func _on_enemy_shoot(from: Vector2, dir: Vector2, dmg: float, speed: float) -> void:
	if world == null:
		return
	var b = EnemyBulletScript.new()
	b.setup(from, dir, dmg, speed, player)
	world.add_child(b)
	bullets.append(b)
	b.hit_player.connect(_on_bullet_hit_player)
	b.hit_wall.connect(_on_bullet_hit_wall)
	if fx != null:
		fx.spawn_sparks(from, dir, Color("ff9a4d"), 3, 130.0)


func _on_bullet_hit_player(dmg: float) -> void:
	if player != null:
		player.take_damage(dmg, Vector2.ZERO, player.global_position)


func _on_bullet_hit_wall(pos: Vector2) -> void:
	if fx != null:
		fx.spawn_sparks(pos, Vector2.UP, Color("ff9a4d"), 4, 150.0)
		fx.add_ring(pos, 14.0, Color("ff9a4d"), 2.0, 0.2)


func _on_enemy_killed(pos: Vector2, archetype: String) -> void:
	kills += 1
	if fx != null:
		var col := Color("ff6b5e")
		if archetype == "gunner":
			col = Color("ff9a4d")
		elif archetype == "warden":
			col = Color("c678ff")
		fx.spawn_hit_burst(pos, Vector2.UP, col, 18)
		fx.add_ring(pos, 64.0 if archetype == "warden" else 40.0, col, 3.0, 0.4)
		fx.add_float(pos + Vector2(0, -34), "击破 +1", UI.AMBER, 15)
	_add_shake(0.3 if archetype == "warden" else 0.12)


func _on_enemy_alerted(pos: Vector2) -> void:
	for en in enemies:
		if not is_instance_valid(en) or not en.is_alive():
			continue
		if en.state == "PATROL" and en.global_position.distance_to(pos) <= 260.0:
			en.alert_from_ally(pos)


# ─────────────────────────── Demo / 验收 API ───────────────────────────

func demo_use_save_path(path: String) -> void:
	state = GameStateScript.new(path)
	state.load_save()
	if base_screen != null:
		base_screen.configure(state)


func demo_reset_state() -> void:
	state.reset()
	state.save()
	if base_screen != null:
		base_screen.refresh()


func demo_seed_state() -> void:
	state.reset()
	state.credits = 640
	state.upgrades = {"stash": 1, "medgel": 1, "damage": 0}
	state.stats = {"runs": 6, "extractions": 4, "deaths": 2}
	var seed_items := [
		{"id": "tape_reel", "count": 2}, {"id": "vacuum_tube", "count": 3},
		{"id": "scope_mini", "count": 1}, {"id": "signal_core", "count": 1},
		{"id": "medgel", "count": 2}, {"id": "copper_coil", "count": 3},
	]
	for e in seed_items:
		state._add_to_warehouse(str(e["id"]), int(e["count"]))
	state.save()
	if base_screen != null:
		base_screen.refresh()


func demo_start_raid() -> void:
	start_raid()


func demo_finish(success: bool, reason := "") -> void:
	if reason == "":
		reason = "撤离成功" if success else "阵亡"
	_finish_run(success, reason)


func demo_set_god(enabled: bool) -> void:
	demo_god = enabled
	if player != null:
		player.demo_god = enabled


func demo_freeze_rules(enabled: bool) -> void:
	rules_frozen = enabled


func demo_set_manual_interaction(enabled: bool) -> void:
	demo_manual_interaction = enabled


func demo_teleport(pos: Vector2) -> void:
	if player != null:
		player.demo_move_to(pos)
	if camera != null:
		camera.position = pos
	_update_lighting()


func demo_move(pos: Vector2) -> void:
	if player != null:
		player.demo_move_to(pos)


func demo_aim_at(point: Vector2) -> void:
	if player != null:
		player.demo_aim_at(point)


func demo_clear_aim() -> void:
	if player != null:
		player.demo_clear_aim()


func demo_fire_at(point: Vector2) -> bool:
	if player != null:
		return player.demo_fire_at(point)
	return false


func demo_set_crosshair(screen_pos: Vector2) -> void:
	if crosshair != null:
		crosshair.override_pos = screen_pos


func demo_open_backpack() -> void:
	_open_backpack()


func demo_close_backpack() -> void:
	_close_backpack()


func demo_get_backpack():
	return backpack


func demo_add_loot(entries: Array) -> Dictionary:
	if inventory == null:
		return {}
	return inventory.add_loot(entries)


func demo_add_demo_loot() -> void:
	if inventory == null:
		return
	inventory.add_loot([
		{"id": "echo_chip", "count": 5}, {"id": "medgel", "count": 2},
		{"id": "tape_reel", "count": 2}, {"id": "scope_mini", "count": 1},
		{"id": "signal_core", "count": 1},
	])


func demo_prompt(text: String, ratio := -1.0, hint := "") -> void:
	hud.set_prompt(text, ratio, hint)


func demo_search_chest(index: int, delta: float) -> Dictionary:
	if index < 0 or index >= chests.size():
		return {}
	var ch = chests[index]
	var res: Dictionary = ch.search_tick(delta, inventory)
	if bool(res.get("empty", false)):
		hud.set_prompt("空补给箱", -1.0, "这里已经搜空了")
	elif bool(res.get("done", false)):
		_on_chest_searched(ch, res)
		if ch.loot.is_empty():
			hud.set_prompt("补给箱已搜空", -1.0, "背包 %d / %d 格" % [inventory.cells_used(), inventory.CAPACITY])
		else:
			hud.set_prompt("背包已满 · 箱内还剩 %d 件" % ch.loot_count(), -1.0, "腾出空间后可以再搜")
	else:
		hud.set_prompt("正在搜索%s" % ("精英补给箱" if ch.tier == 1 else "补给箱"), float(res.get("ratio", 0.0)), "保持按住 E · 箱内约 %d 件" % ch.loot_count())
	return res


func demo_force_extraction_progress(seconds: float) -> void:
	if rules != null:
		rules.force_progress(seconds)


func demo_set_enemy_alert(index: int) -> void:
	if index >= 0 and index < enemies.size() and is_instance_valid(enemies[index]):
		enemies[index].demo_alert()


func _stage_enemy(index: int, pos: Vector2, telegraph := "") -> void:
	if index < 0 or index >= enemies.size():
		return
	var en = enemies[index]
	if not is_instance_valid(en) or not en.is_alive():
		return
	en.global_position = pos
	en.velocity = Vector2.ZERO
	en.demo_alert()
	if telegraph != "":
		en.demo_show_telegraph(telegraph)


func demo_stage_combat() -> void:
	if player == null:
		return
	demo_god = true
	player.demo_god = true
	demo_manual_interaction = false
	player.demo_move_to(Vector2(1000, 800))
	player.demo_aim_at(Vector2(1236, 792))
	if camera != null:
		camera.position = player.global_position + player.aim_dir * 26.0
	_stage_enemy(0, Vector2(1112, 858), "melee")
	_stage_enemy(1, Vector2(1236, 792), "ranged")
	_stage_enemy(6, Vector2(1306, 964), "ranged")
	hud.set_prompt("", -1.0, "")


func demo_loot_setup() -> void:
	if player == null or chests.is_empty():
		return
	demo_manual_interaction = true
	var ch = chests[0]
	player.demo_move_to(ch.global_position + Vector2(0, 48))
	if camera != null:
		camera.position = player.global_position
	player.demo_aim_at(ch.global_position)
	hud.set_prompt("按住 E 搜索补给箱", -1.0, "箱内约 %d 件 · 背包 %d / %d 格" % [ch.loot_count(), inventory.cells_used(), inventory.CAPACITY])
	_update_lighting()


func demo_extraction_setup() -> void:
	if player == null or rules == null:
		return
	demo_god = true
	player.demo_god = true
	demo_manual_interaction = true
	rules.activated = true
	rules.chests_searched = maxi(rules.chests_searched, 2)
	rules.elapsed = maxf(rules.elapsed, 132.0)
	var center: Vector2 = MapScript.EXTRACTION_RECT.get_center()
	player.demo_move_to(center + Vector2(0, 12))
	if camera != null:
		camera.position = player.global_position
	player.demo_aim_at(center + Vector2(0, -90))
	_update_lighting()


func demo_get_mode() -> String:
	return mode


func demo_get_state():
	return state


func demo_get_inventory():
	return inventory


func demo_get_rules():
	return rules


func demo_get_player():
	return player


func demo_get_enemies() -> Array:
	return enemies


func demo_get_chests() -> Array:
	return chests


func demo_get_extraction():
	return extraction


func demo_get_result() -> Dictionary:
	return _last_result


func demo_get_base_screen():
	return base_screen


func demo_get_result_screen():
	return result_screen


# —— SDF 手电 / 软阴影 / 潜行 验收 API ——

func demo_toggle_flashlight() -> bool:
	_toggle_flashlight()
	return player.flashlight_on if player != null and is_instance_valid(player) else false


func demo_set_flashlight(on: bool) -> void:
	_set_flashlight(on)


func demo_get_flashlight() -> bool:
	return player.flashlight_on if player != null and is_instance_valid(player) else false


func demo_toggle_lighting_mode() -> String:
	_cycle_lighting_mode()
	return lighting_mode


func demo_set_lighting_mode(m: String) -> void:
	_set_lighting_mode(m)


func demo_get_lighting_mode() -> String:
	return lighting_mode


func demo_cycle_debug() -> int:
	_cycle_debug_view()
	return debug_mode


func demo_set_debug(mode_value: int) -> void:
	_set_debug_mode(mode_value)


func demo_get_debug_mode() -> int:
	return debug_mode


func demo_get_sdf_field():
	return sdf_field


func demo_get_sdf_build_ms() -> float:
	return sdf_build_ms


func demo_rebuild_sdf(res := Vector2i.ZERO) -> Dictionary:
	_build_sdf(sdf_resolution if res == Vector2i.ZERO else res)
	if sdf_field != null:
		return sdf_field.info()
	return {}


func demo_set_sdf_params(p: Dictionary) -> Dictionary:
	if p.has("k"):
		sdf_k = SdfFieldScript.clamp_k(float(p["k"]))
	if p.has("steps"):
		sdf_steps = SdfFieldScript.clamp_steps(int(p["steps"]))
	if p.has("cone_half"):
		sdf_cone_half = SdfFieldScript.clamp_cone_half(float(p["cone_half"]))
	if p.has("cone_range"):
		sdf_cone_range = SdfFieldScript.clamp_cone_range(float(p["cone_range"]))
	if sdf_mat != null:
		sdf_mat.set_shader_parameter("penumbra_k", sdf_k)
		sdf_mat.set_shader_parameter("march_steps", sdf_steps)
		sdf_mat.set_shader_parameter("cone_half", sdf_cone_half)
		sdf_mat.set_shader_parameter("cone_range", sdf_cone_range)
	_update_lighting()
	return demo_get_sdf_params()


func demo_get_sdf_params() -> Dictionary:
	return {
		"k": sdf_k,
		"steps": sdf_steps,
		"cone_half": sdf_cone_half,
		"cone_range": sdf_cone_range,
		"quality": sdf_quality,
		"resolution": sdf_resolution,
		"build_ms": snappedf(sdf_build_ms, 0.01),
	}


func demo_set_quality(level: String) -> Dictionary:
	var key := level if SdfFieldScript.QUALITY.has(level) else "medium"
	var def: Dictionary = SdfFieldScript.QUALITY[key]
	sdf_quality = key
	sdf_steps = int(def["steps"])
	_build_sdf(def["res"])
	if sdf_mat != null:
		sdf_mat.set_shader_parameter("march_steps", sdf_steps)
	_update_lighting()
	return demo_get_sdf_params()


func demo_get_stealth() -> Dictionary:
	return {
		"exposure": stealth_exposure,
		"seen": bool(hud.stealth_seen) if hud != null else false,
		"flash_on": player.flashlight_on if player != null and is_instance_valid(player) else true,
		"lighting_mode": lighting_mode,
		"debug_mode": debug_mode,
	}
