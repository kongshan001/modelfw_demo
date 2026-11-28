extends SceneTree

## Legionfall real-GPU stress matrix (T-20261127-023).
##
## 26 scenes x 1280x720 / 1920x1080, vsync off, fixed 1/60 logic step per rendered frame.
## The game's _process is disabled; this tool steps LegionGame.advance() once per frame and
## keeps actors/core alive so scene counts stay stable (stress fixture, not gameplay).
##
## Run both resolutions (default; for publication prefer two fresh processes + APPEND
## because this laptop throttles after the 720 heavy scenes):
##   godot --path godot-legion-td --resolution 1280x720 -s tools/stress_legion_td.gd
## One resolution:
##   LEGION_STRESS_RES=720  godot --path godot-legion-td --resolution 1280x720 -s tools/stress_legion_td.gd
##   LEGION_STRESS_RES=1080 godot --path godot-legion-td -s tools/stress_legion_td.gd
## Subset / shorter smoke:
##   LEGION_STRESS_ONLY=baseline,units_50 LEGION_STRESS_SECONDS=3 LEGION_STRESS_RES=720 ...
##
## Env:
##   LEGION_STRESS_RES=720|1080|both        (default both)
##   LEGION_STRESS_SECONDS=8                per-scene sample wall time
##   LEGION_STRESS_ONLY=id1,id2             run a subset
##   LEGION_STRESS_SCALE=1.0                1920x1080 viewport scaling_3d_scale
##   LEGION_STRESS_SHOTS=0                  disable PNG capture
##   LEGION_STRESS_OUT=res://docs/stress_legion_td.json
##   LEGION_STRESS_CSV=res://docs/stress_legion_td.csv
##   LEGION_STRESS_APPEND=1                 merge into an existing JSON (replace id+res rows)
## Last line: LEGION_TD_STRESS_OK

const D := preload("res://scripts/legion_data.gd")
const Tower := preload("res://scripts/legion_tower.gd")

const OUT_SCREENSHOTS := "res://docs/shots/stress/"
const KEY_1080_SHOTS := ["baseline", "max_build", "swarm_500", "units_500", "ui_hud", "vfx_projectiles"]
const ALL_RES := ["720", "1080"]
const EXTRA_TOWER_POS := [
	Vector3(-22, 0, 14), Vector3(22, 0, 14), Vector3(-26, 0, 0), Vector3(26, 0, 0),
	Vector3(-14, 0, -12), Vector3(14, 0, -12), Vector3(-8, 0, 12), Vector3(8, 0, 12),
	Vector3(-20, 0, 22), Vector3(20, 0, 22), Vector3(-4, 0, -6), Vector3(4, 0, -6),
]

# id / label / series / scale. series drives the 30-fps max-scale summary.
# Order matters: all practical scenes run first; 200/500/VFX loads run last so a
# thermally throttling laptop does not bias the 30-fps boundary rows.
const SCENARIOS := [
	{"id": "baseline", "label": "baseline T-020 snapshot: 8 towers Lv3 + squad + wave4 + Q", "series": "", "scale": 0},
	{"id": "units_10", "label": "unit scale: 10 players + 3 towers Lv3 + 20 enemies", "series": "units", "scale": 10},
	{"id": "units_20", "label": "unit scale: 20 players + 3 towers Lv3 + 20 enemies", "series": "units", "scale": 20},
	{"id": "units_30", "label": "unit scale: 30 players + 3 towers Lv3 + 20 enemies", "series": "units", "scale": 30},
	{"id": "units_50", "label": "unit scale: 50 players + 3 towers Lv3 + 20 enemies", "series": "units", "scale": 50},
	{"id": "units_100", "label": "unit scale: 100 players + 3 towers Lv3 + 20 enemies", "series": "units", "scale": 100},
	{"id": "enemies_10", "label": "enemy scale: 10 enemies + 10 players + 3 towers Lv3", "series": "enemies", "scale": 10},
	{"id": "enemies_20", "label": "enemy scale: 20 enemies + 10 players + 3 towers Lv3", "series": "enemies", "scale": 20},
	{"id": "enemies_30", "label": "enemy scale: 30 enemies + 10 players + 3 towers Lv3", "series": "enemies", "scale": 30},
	{"id": "enemies_50", "label": "enemy scale: 50 enemies + 10 players + 3 towers Lv3", "series": "enemies", "scale": 50},
	{"id": "enemies_100", "label": "enemy scale: 100 enemies + 10 players + 3 towers Lv3", "series": "enemies", "scale": 100},
	{"id": "towers_3", "label": "tower scale: 3 towers Lv3 + 10 players + 20 enemies", "series": "towers", "scale": 3},
	{"id": "towers_8", "label": "tower scale: 8 towers Lv3 + 10 players + 20 enemies", "series": "towers", "scale": 8},
	{"id": "towers_20", "label": "tower scale: 20 towers Lv3 + 10 players + 20 enemies", "series": "towers", "scale": 20},
	{"id": "max_build", "label": "max build: 8 towers Lv3 + 10 players + 36 enemies from 3 portals", "series": "", "scale": 0},
	{"id": "ui_hud", "label": "ui/hud: 100 selected + help + F3 + 8 towers + 100 enemies", "series": "", "scale": 0},
	{"id": "ui_off", "label": "ui/hud off: same world as ui_hud with HUD hidden", "series": "", "scale": 0},
	{"id": "ui_pad", "label": "ui/build panel: 3 towers + pad menu + 100 enemies", "series": "", "scale": 0},
	{"id": "ui_upgrade", "label": "ui/upgrade cards: 3 choices + 100 selected + 100 enemies", "series": "", "scale": 0},
	{"id": "vfx_projectiles", "label": "vfx: 8 towers + 30 ranged + hero Q spam + 150 enemies + projectile bursts", "series": "", "scale": 0},
	{"id": "units_200", "label": "unit scale: 200 players + 3 towers Lv3 + 20 enemies", "series": "units", "scale": 200},
	{"id": "enemies_200", "label": "enemy scale: 200 enemies + 10 players + 3 towers Lv3", "series": "enemies", "scale": 200},
	{"id": "swarm_200", "label": "swarm: 8 towers Lv3 + 20 players + 200 enemies from 3 portals", "series": "", "scale": 200},
	{"id": "units_500", "label": "unit scale: 500 players + 3 towers Lv3 + 20 enemies", "series": "units", "scale": 500},
	{"id": "enemies_500", "label": "enemy scale: 500 enemies + 10 players + 3 towers Lv3", "series": "enemies", "scale": 500},
	{"id": "swarm_500", "label": "swarm: 8 towers Lv3 + 20 players + 500 enemies from 3 portals", "series": "", "scale": 500},
]

var sv: SubViewport
var game
var seconds := 8.0
var want_shots := true
var only: Array[String] = []
var res_list: Array[String] = []
var render_scale := 1.0
var rows: Array[Dictionary] = []
var out_json := "res://docs/stress_legion_td.json"
var out_csv := "res://docs/stress_legion_td.csv"
var load_start := ""
var append_mode := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DisplayServer.window_set_size(Vector2i(1280, 720))
	load_start = _loadavg()
	seconds = _env_float("LEGION_STRESS_SECONDS", 8.0)
	seconds = clampf(seconds, 2.0, 30.0)
	render_scale = _env_float("LEGION_STRESS_SCALE", 1.0)
	render_scale = clampf(render_scale, 0.4, 1.0)
	print("STRESS env gpu=%s cpu=%s load=%s engine=%s seconds=%.1f scale=%.2f" % [
		RenderingServer.get_video_adapter_name(), OS.get_processor_name(), load_start,
		Engine.get_version_info().string, seconds, render_scale])
	want_shots = OS.get_environment("LEGION_STRESS_SHOTS") != "0"
	append_mode = OS.get_environment("LEGION_STRESS_APPEND") == "1"
	if OS.get_environment("LEGION_STRESS_OUT") != "":
		out_json = OS.get_environment("LEGION_STRESS_OUT")
	if OS.get_environment("LEGION_STRESS_CSV") != "":
		out_csv = OS.get_environment("LEGION_STRESS_CSV")
	var only_env := OS.get_environment("LEGION_STRESS_ONLY")
	if only_env != "":
		for s in only_env.split(",", false):
			only.append(s.strip_edges())
	var res_env := OS.get_environment("LEGION_STRESS_RES")
	if res_env == "" or res_env == "both":
		res_list = ["720", "1080"]
	elif res_env == "720" or res_env == "1080":
		res_list = [res_env]
	else:
		printerr("STRESS bad LEGION_STRESS_RES=", res_env)
		res_list = ["720", "1080"]

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_SCREENSHOTS))
	if append_mode:
		_load_existing_rows()
	sv = SubViewport.new()
	sv.size = Vector2i(1280, 720)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	sv.scaling_3d_scale = 1.0
	root.add_child(sv)
	game = load("res://scenes/main.tscn").instantiate()
	sv.add_child(game)
	for i in 10:
		await process_frame
	game.debug_lock_camera = true
	game.set_process(false)
	await _warm_all()

	for res in res_list:
		await _apply_resolution(res)
		for def in SCENARIOS:
			var id: String = def.id
			if not only.is_empty() and not only.has(id):
				continue
			print("STRESS start res=%s id=%s" % [res, id])
			await _prepare(id)
			var metric: Dictionary = await _sample(seconds, id == "vfx_projectiles")
			var row := _row(res, def, metric)
			_upsert_row(row)
			print("STRESS res=%s id=%s avg_fps=%.1f p50=%.2f p95=%.2f p99=%.2f worst=%.2f dc_avg=%d dc_max=%d sim_avg=%.2f sim_p95=%.2f units=%d enemies=%d towers=%d proj=%d frames=%d" % [
				res, id, row.avg_fps, row.p50_ms, row.p95_ms, row.p99_ms, row.worst_ms,
				row.draw_calls_avg, row.draw_calls_max, row.sim_avg_ms, row.sim_p95_ms,
				row.units_end, row.enemies_end, row.towers, row.projectiles_end, row.frames])
			if want_shots and (res == "720" or KEY_1080_SHOTS.has(id)):
				await _shot("%s_%s.png" % [id, res])
			await _settle(2)

	rows = _ordered_rows()
	var data := _build_json()
	_write_json(data)
	_write_csv()
	var stable := _stable_summary()
	for res in stable.keys():
		print("STRESS_STABLE res=%s %s" % [res, JSON.stringify(stable[res])])
	print("STRESS_ROWS=%d json=%s csv=%s" % [rows.size(), _global(out_json), _global(out_csv)])
	print("STRESS end load=%s" % _loadavg())
	print("LEGION_TD_STRESS_OK")
	game.queue_free()
	await process_frame
	sv.queue_free()
	quit(0)


# ---------------------------------------------------------------- environment

func _env_float(key: String, fallback: float) -> float:
	var raw := OS.get_environment(key)
	if raw == "":
		return fallback
	return float(raw)


func _apply_resolution(res: String) -> void:
	if res == "1080":
		sv.size = Vector2i(1920, 1080)
		sv.scaling_3d_scale = render_scale
		game.ui.scale = Vector2(1.5, 1.5)
	else:
		sv.size = Vector2i(1280, 720)
		sv.scaling_3d_scale = 1.0
		game.ui.scale = Vector2.ONE
	for i in 4:
		await process_frame


# ---------------------------------------------------------------- warm-up

## Compile every material path once so scenario tails are not polling shader hitches.
func _warm_all() -> void:
	_restart(20260101, true)
	game.debug_add_resources(999999, 99999)
	game.stats["unit_hp"] = 50.0
	var base := Vector3(0, 0, 12)
	for kind in ["guard", "bolt", "adept", "hero"]:
		game.debug_spawn_unit(kind, base + Vector3(3.0 if kind == "hero" else 0.0, 0, 0))
	for lane in 3:
		var p: Vector3 = game.world.lane_paths[lane][6]
		game.debug_spawn_enemy("crawler" if lane == 0 else ("spitter" if lane == 1 else "colossus"),
			lane, p, 3.0, 0.1, 0.0)
	game.simulate(0.35)
	game.hero_skill()
	var target: LegionActor = null
	for e in game.enemies:
		if e.is_alive():
			target = e
			break
	if target != null:
		for kind in ["bolt", "fire", "acid", "mortar"]:
			game.spawn_projectile(kind, base + Vector3(0, 2.4, 0), target, 8.0,
				D.TEAM_PLAYER, 2.0 if kind == "mortar" else 0.0, 0.0, 0.0)
	var fx_pos := base + Vector3(0, 1.0, 0)
	game.fx_impact(fx_pos, Color("#FF8A3C"), 1.0)
	game.fx_slash(fx_pos, Color("#C47BFF"), 1.0)
	game.fx_shockwave(fx_pos, 4.0, Color("#9FE8FF"), 0.35)
	game.fx_damage_number(fx_pos + Vector3(0, 2, 0), 12, Color.WHITE)
	game.fx_death(fx_pos, Color("#FF8A3C"), true)
	game.ui.set_help_visible(true)
	game.select_all_units()
	await _settle(4)
	game.debug_force_upgrade()
	await _settle(2)
	game.ui.set_help_visible(false)
	if game.ui_state == "upgrade":
		game.pick_upgrade(0)
	await _settle(4)


# ---------------------------------------------------------------- scene setup

func _restart(seed: int, keep_squad: bool = false) -> void:
	game.ui.visible = true
	game.ui.show_debug = false
	game.ui.set_help_visible(false)
	game.restart_run(seed)
	game.set_process(false)
	game.debug_lock_camera = true
	game.ui_state = "prep"
	game.prep_t = 9999.0
	game.prep_total = 9999.0
	game.spawn_queue.clear()
	game.spawn_left = 0
	game.core_hp = game.core_hp_max
	game.clear_selection()
	if not keep_squad:
		for u in game.units.duplicate():
			if is_instance_valid(u):
				u.queue_free()
		game.units.clear()
		game.hero = null
		game.selected_units.clear()
		game.pop_used = 0


func _prepare(id: String) -> void:
	match id:
		"baseline":
			_restart(20261127, true)
			_build_towers(8, 3)
			_camera(Vector3(0, 0, 18), 42.0)
			game.debug_start_wave(4)
			game.simulate(4.0)
			game.hero_skill()
			game.ui_state = "prep"
			game.prep_t = 9999.0
			game.spawn_queue.clear()
			game.spawn_left = 0
		"units_10":
			_scale_scene(10, 20, 3, 3, 7.0)
		"units_20":
			_scale_scene(20, 20, 3, 3, 10.0)
		"units_30":
			_scale_scene(30, 20, 3, 3, 12.0)
		"units_50":
			_scale_scene(50, 20, 3, 3, 14.0)
		"units_100":
			_scale_scene(100, 20, 3, 3, 20.0)
		"units_200":
			_scale_scene(200, 20, 3, 3, 24.0)
		"units_500":
			_scale_scene(500, 20, 3, 3, 30.0)
		"enemies_10":
			_enemy_scene(10, "spread")
		"enemies_20":
			_enemy_scene(20, "spread")
		"enemies_30":
			_enemy_scene(30, "spread")
		"enemies_50":
			_enemy_scene(50, "spread")
		"enemies_100":
			_enemy_scene(100, "spread")
		"enemies_200":
			_enemy_scene(200, "spread")
		"enemies_500":
			_enemy_scene(500, "spread")
		"towers_3":
			_tower_scene(3, false)
		"towers_8":
			_tower_scene(8, false)
		"towers_20":
			_tower_scene(20, true)
		"max_build":
			_restart(20261127)
			game.stats["unit_hp"] = 200.0
			_build_towers(8, 3)
			_spawn_units(10, Vector3(0, 0, 10), 8.0)
			_spawn_enemies(36, "portal")
			_camera(Vector3(0, 0, 10), 70.0)
		"swarm_200":
			_swarm_scene(200)
		"swarm_500":
			_swarm_scene(500)
		"vfx_projectiles":
			_vfx_scene()
		"ui_hud":
			_restart(20261127)
			game.stats["unit_hp"] = 200.0
			_build_towers(8, 3)
			_spawn_units(100, Vector3(0, 0, 12), 18.0)
			_spawn_enemies(100, "spread")
			_camera(Vector3(0, 0, 12), 55.0)
			game.select_all_units()
			game.ui.set_help_visible(true)
			game.ui.show_debug = true
		"ui_off":
			_restart(20261127)
			game.stats["unit_hp"] = 200.0
			_build_towers(8, 3)
			_spawn_units(100, Vector3(0, 0, 12), 18.0)
			_spawn_enemies(100, "spread")
			_camera(Vector3(0, 0, 12), 55.0)
			game.select_all_units()
			game.ui.set_help_visible(true)
			game.ui.show_debug = true
			game.ui.visible = false
		"ui_pad":
			_restart(20261127)
			game.stats["unit_hp"] = 200.0
			_build_towers(3, 3)
			_spawn_units(100, Vector3(0, 0, 12), 18.0)
			_spawn_enemies(100, "spread")
			_camera(Vector3(0, 0, 12), 55.0)
			game.select_pad(3)
			game.ui.show_debug = true
		"ui_upgrade":
			_restart(20261127)
			game.stats["unit_hp"] = 200.0
			_build_towers(8, 3)
			_spawn_units(100, Vector3(0, 0, 12), 18.0)
			_spawn_enemies(100, "spread")
			_camera(Vector3(0, 0, 12), 55.0)
			game.select_all_units()
			game.debug_force_upgrade()
			game.ui.show_debug = true
		_:
			printerr("STRESS unknown scenario ", id)
	await _settle(3)


func _scale_scene(unit_count: int, enemy_count: int, towers: int, tower_lv: int, radius: float) -> void:
	_restart(20261127)
	game.stats["unit_hp"] = 200.0
	_build_towers(towers, tower_lv)
	_spawn_units(unit_count, Vector3(0, 0, 8), radius)
	_spawn_enemies(enemy_count, "spread")
	_camera(Vector3(0, 0, 6), 92.0)


func _enemy_scene(enemy_count: int, mode: String) -> void:
	_restart(20261127)
	game.stats["unit_hp"] = 200.0
	_build_towers(3, 3)
	_spawn_units(10, Vector3(0, 0, 10), 8.0)
	_spawn_enemies(enemy_count, mode)
	_camera(Vector3(0, 0, 6), 92.0)


func _tower_scene(tower_count: int, with_extra: bool) -> void:
	_restart(20261127)
	game.stats["unit_hp"] = 200.0
	_build_towers(mini(tower_count, 8), 3)
	if with_extra and tower_count > 8:
		_build_extra_towers(tower_count - 8)
	_spawn_units(10, Vector3(0, 0, 10), 8.0)
	_spawn_enemies(20, "spread")
	_camera(Vector3(0, 0, 10), 70.0)


func _swarm_scene(enemy_count: int) -> void:
	_restart(20261127)
	game.stats["unit_hp"] = 200.0
	_build_towers(8, 3)
	_spawn_units(20, Vector3(0, 0, 12), 10.0)
	_spawn_enemies(enemy_count, "portal")
	_camera(Vector3(0, 0, 2), 96.0)


func _vfx_scene() -> void:
	_restart(20261127)
	game.stats["unit_hp"] = 200.0
	_build_towers(8, 3)
	_spawn_units(30, Vector3(0, 0, 10), 12.0)
	_spawn_enemies(150, "spread")
	var h: LegionActor = game.debug_spawn_unit("hero", Vector3(0, 0, 14))
	game.hero = h
	_camera(Vector3(0, 0, 12), 55.0)
	_spawn_projectile_burst(120)
	game.hero_skill()


func _build_towers(count: int, level: int) -> void:
	game.debug_add_resources(999999, 99999)
	for i in mini(count, game.world.pads.size()):
		game.select_pad(i)
		if not game.build_tower_at_selected(D.TOWER_ORDER[i % 3]):
			printerr("STRESS build tower failed pad=", i)
			continue
		for lv in range(1, level):
			if not game.upgrade_selected_tower():
				printerr("STRESS upgrade failed pad=", i, " lv=", lv)
	game.clear_selection()


func _build_extra_towers(count: int) -> void:
	for i in mini(count, EXTRA_TOWER_POS.size()):
		var p: Vector3 = EXTRA_TOWER_POS[i]
		var t: LegionTower = Tower.new()
		t.position = p + Vector3(0, game.world.height_at(p.x, p.z) + 0.02, 0)
		game.add_child(t)
		t.setup(game, -1, D.TOWER_ORDER[i % 3])
		game.towers.append(t)
		t.upgrade()
		t.upgrade()


func _spawn_units(count: int, center: Vector3, radius: float) -> void:
	var kinds := ["guard", "bolt", "adept"]
	for i in count:
		var a := i * 2.399963
		var r := radius * sqrt((i + 0.5) / float(maxi(1, count)))
		var p := center + Vector3(cos(a) * r, 0, sin(a) * r)
		game.debug_spawn_unit(kinds[i % 3], p)


func _spawn_enemies(count: int, mode: String, hp_mult: float = 200.0) -> void:
	var per_lane := int(ceil(float(count) / 3.0))
	for i in count:
		var lane := i % 3
		var local := int(i / 3)
		var path: Array = game.world.lane_paths[lane]
		var last := path.size() - 2
		var idx := 2
		if mode == "portal":
			idx = mini(2 + (local % 17), last)
		else:
			var f := (float(local) + 0.5) / float(maxi(1, per_lane))
			idx = clampi(int(lerpf(2.0, float(last), f)), 1, last)
		var base: Vector3 = path[idx]
		var wobble := Vector3(float((local % 3) - 1) * 1.05, 0, float((int(local / 3.0) % 3) - 1) * 0.65)
		var kind := "crawler"
		if i % 19 == 0:
			kind = "spitter"
		if i % 97 == 96:
			kind = "colossus"
		var e: LegionActor = game.debug_spawn_enemy(kind, lane, base + wobble, hp_mult, 0.02, 1.0)
		e.path_index = mini(idx + 1, path.size() - 1)


func _spawn_projectile_burst(count: int) -> void:
	var alive: Array = []
	for e in game.enemies:
		if e != null and is_instance_valid(e) and e.is_alive():
			alive.append(e)
	if alive.is_empty():
		return
	for i in count:
		var t: LegionActor = alive[i % alive.size()]
		var a := float(i) * 1.7
		var from := t.global_position + Vector3(cos(a) * 7.0, 3.0 + float(i % 3), sin(a) * 7.0)
		var kind: String = ["bolt", "fire", "mortar"][i % 3]
		game.spawn_projectile(kind, from, t, 10.0, D.TEAM_PLAYER,
			3.0 if kind == "mortar" else 0.0, 0.0, 0.0)


func _camera(target: Vector3, dist: float) -> void:
	game.world.set_camera(target, dist)


# ---------------------------------------------------------------- sampling

func _sample(sample_seconds: float, periodic_vfx: bool) -> Dictionary:
	var frame_ms: Array[float] = []
	var sim_ms: Array[float] = []
	var draws: Array[int] = []
	var objects: Array[int] = []
	var prims: Array[int] = []
	var t0 := Time.get_ticks_usec()
	var last := t0
	var next_vfx := 0.0
	var frames := 0
	while true:
		var now0 := Time.get_ticks_usec()
		var elapsed := float(now0 - t0) / 1_000_000.0
		if elapsed >= sample_seconds:
			break
		game.core_hp = game.core_hp_max
		_keep_alive()
		var s0 := Time.get_ticks_usec()
		game.advance(1.0 / 60.0)
		sim_ms.append(float(Time.get_ticks_usec() - s0) / 1000.0)
		await process_frame
		var now := Time.get_ticks_usec()
		frame_ms.append(float(now - last) / 1000.0)
		last = now
		frames += 1
		draws.append(int(RenderingServer.get_rendering_info(
			RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
		objects.append(int(RenderingServer.get_rendering_info(
			RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)))
		prims.append(int(RenderingServer.get_rendering_info(
			RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)))
		if periodic_vfx and float(now - t0) / 1_000_000.0 >= next_vfx:
			next_vfx += 1.5
			_spawn_projectile_burst(24)
			if game.hero != null and is_instance_valid(game.hero) and game.hero.is_alive():
				game.hero.skill_cd = 0.0
				game.hero_skill()
	var wall := float(Time.get_ticks_usec() - t0) / 1_000_000.0
	var fs := _stats(frame_ms)
	var ss := _stats(sim_ms)
	var dc := _ints(draws)
	var ob := _ints(objects)
	var pr := _ints(prims)
	return {
		"frames": frames,
		"wall_s": wall,
		"avg_fps": float(frames) / maxf(wall, 0.001),
		"fps_1pct_low": 1000.0 / maxf(fs.p99, 0.001),
		"frame_ms": fs,
		"sim_ms": ss,
		"draw_calls_avg": dc.avg,
		"draw_calls_max": dc.max,
		"objects_avg": ob.avg,
		"primitives_avg": pr.avg,
		"units_end": _alive_count(game.units),
		"enemies_end": _alive_count(game.enemies),
		"towers": game.towers.size(),
		"projectiles_end": game.projectiles.size(),
	}


func _keep_alive() -> void:
	for u in game.units:
		if u != null and is_instance_valid(u) and not u.dead and u.hp < u.max_hp * 0.5:
			u.hp = u.max_hp
	for e in game.enemies:
		if e != null and is_instance_valid(e) and not e.dead and e.hp < e.max_hp * 0.5:
			e.hp = e.max_hp


func _alive_count(arr: Array) -> int:
	var n := 0
	for a in arr:
		if a != null and is_instance_valid(a) and a.is_alive():
			n += 1
	return n


func _row(res: String, def: Dictionary, m: Dictionary) -> Dictionary:
	var counts := _counts_now()
	var ns := _node_stats(game)
	var frame_stats: Dictionary = m.frame_ms
	var sim_stats: Dictionary = m.sim_ms
	var mem := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var vmem := float(RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / 1048576.0
	return {
		"id": def.id,
		"label": def.label,
		"res": res,
		"res_px": "1280x720" if res == "720" else "1920x1080",
		"series": def.series,
		"scale": def.scale,
		"frames": m.frames,
		"wall_s": snappedf(m.wall_s, 0.01),
		"avg_fps": snappedf(m.avg_fps, 0.1),
		"fps_1pct_low": snappedf(m.fps_1pct_low, 0.1),
		"p50_ms": snappedf(frame_stats.p50, 0.01),
		"p95_ms": snappedf(frame_stats.p95, 0.01),
		"p99_ms": snappedf(frame_stats.p99, 0.01),
		"worst_ms": snappedf(frame_stats.max, 0.01),
		"sim_avg_ms": snappedf(sim_stats.avg, 0.02),
		"sim_p95_ms": snappedf(sim_stats.p95, 0.02),
		"sim_p99_ms": snappedf(sim_stats.p99, 0.02),
		"draw_calls_avg": m.draw_calls_avg,
		"draw_calls_max": m.draw_calls_max,
		"objects_avg": m.objects_avg,
		"primitives_avg": m.primitives_avg,
		"video_mem_mb": snappedf(vmem, 0.1),
		"static_mem_mb": snappedf(mem, 0.1),
		"units_start": counts.units,
		"units_end": m.units_end,
		"enemies_start": counts.enemies,
		"enemies_end": m.enemies_end,
		"towers": m.towers,
		"projectiles_end": m.projectiles_end,
		"nodes": ns.nodes,
		"mesh_instances": ns.mesh,
		"mesh_visible": ns.mesh_visible,
		"render_scale": render_scale if res == "1080" else 1.0,
		"screenshot": "%s%s_%s.png" % [OUT_SCREENSHOTS, def.id, res] if want_shots and (res == "720" or KEY_1080_SHOTS.has(def.id)) else "",
	}


func _counts_now() -> Dictionary:
	return {"units": _alive_count(game.units), "enemies": _alive_count(game.enemies)}


func _node_stats(root_node: Node) -> Dictionary:
	var stack: Array[Node] = [root_node]
	var nodes := 0
	var mesh := 0
	var mesh_visible := 0
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		nodes += 1
		if n is MeshInstance3D:
			mesh += 1
			if (n as MeshInstance3D).is_visible_in_tree():
				mesh_visible += 1
		stack.append_array(n.get_children())
	return {"nodes": nodes, "mesh": mesh, "mesh_visible": mesh_visible}


func _stats(arr: Array) -> Dictionary:
	if arr.is_empty():
		return {"avg": 0.0, "p50": 0.0, "p95": 0.0, "p99": 0.0, "max": 0.0}
	var s: Array = arr.duplicate()
	s.sort()
	var total := 0.0
	for v in s:
		total += v
	return {
		"avg": total / float(s.size()),
		"p50": _pct(s, 0.50),
		"p95": _pct(s, 0.95),
		"p99": _pct(s, 0.99),
		"max": s[-1],
	}


func _pct(sorted_arr: Array, p: float) -> float:
	var idx := clampi(int(round(float(sorted_arr.size() - 1) * p)), 0, sorted_arr.size() - 1)
	return float(sorted_arr[idx])


func _ints(arr: Array) -> Dictionary:
	if arr.is_empty():
		return {"avg": 0, "max": 0}
	var total := 0
	var mx := 0
	for v in arr:
		total += v
		mx = maxi(mx, v)
	return {"avg": int(round(float(total) / arr.size())), "max": mx}


# ---------------------------------------------------------------- output

func _load_existing_rows() -> void:
	var path := _global(out_json)
	if not FileAccess.file_exists(path):
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var existing = parsed.get("rows", [])
	for item in existing:
		if typeof(item) == TYPE_DICTIONARY:
			rows.append(item)
	print("STRESS append loaded rows=%d from=%s" % [rows.size(), path])


func _upsert_row(row: Dictionary) -> void:
	for i in range(rows.size() - 1, -1, -1):
		var r: Dictionary = rows[i]
		if str(r.get("id", "")) == str(row.id) and str(r.get("res", "")) == str(row.res):
			rows.remove_at(i)
	rows.append(row)


func _ordered_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen := {}
	for res in ALL_RES:
		for def in SCENARIOS:
			var key := "%s|%s" % [res, def.id]
			if seen.has(key):
				continue
			for r in rows:
				if str(r.get("res", "")) == res and str(r.get("id", "")) == str(def.id):
					out.append(r)
					seen[key] = true
					break
	for r in rows:
		var key := "%s|%s" % [str(r.get("res", "")), str(r.get("id", ""))]
		if not seen.has(key):
			out.append(r)
			seen[key] = true
	return out


func _stable_summary() -> Dictionary:
	var out := {}
	for res in ALL_RES:
		var r := {}
		for series in ["units", "enemies", "towers"]:
			var thirty := -1
			var stable := -1
			for row in rows:
				if row.res != res or row.series != series:
					continue
				if row.avg_fps >= 30.0:
					thirty = maxi(thirty, int(row.scale))
					if row.p95_ms <= 33.34:
						stable = maxi(stable, int(row.scale))
			r[series] = {"max_30fps": thirty, "max_30fps_p95_33ms": stable}
		out[res] = r
	return out


func _build_json() -> Dictionary:
	var env := {
		"gpu": RenderingServer.get_video_adapter_name(),
		"engine": Engine.get_version_info().string,
		"os": OS.get_name(),
		"cpu": OS.get_processor_name(),
		"cpu_count": OS.get_processor_count(),
		"loadavg_start": load_start,
		"loadavg_end": _loadavg(),
		"vsync": "disabled",
		"max_fps": 0,
	}
	return {
		"task": "T-20261127-023",
		"project": "Legionfall / 军团陨落",
		"parent": "T-20261127-020",
		"created": Time.get_datetime_string_from_system(),
		"method": {
			"tool": "tools/stress_legion_td.gd",
			"sample_seconds": seconds,
			"renderer": "GL Compatibility / OpenGL",
			"viewport": "SubViewport UPDATE_ALWAYS, UI scale 1.0 (720) / 1.5 (1080)",
			"logic_step": "LegionGame.advance(1/60) once per rendered frame (game._process disabled)",
			"stable_counts": "core topped up every frame; actors restored to full HP below 50% (fixture)",
			"quality_toggles": "none in project (shadows/glow already off); 1080 scaling_3d_scale lever only",
			"gpu_timer": "unavailable in GL Compatibility; fill inferred from resolution delta",
			"thermal_note": "heavy scenes ordered last; on this fanless-class HD 6000, sustained load drops the 1080 baseline from ~40.5 to ~22 fps — published 720/1080 rows should come from fresh processes",
			"append_mode": append_mode,
		},
		"environment": env,
		"rows": rows,
		"summary": _stable_summary(),
	}


func _loadavg() -> String:
	var out: Array = []
	var code := OS.execute("sysctl", PackedStringArray(["-n", "vm.loadavg"]), out)
	if code == 0 and not out.is_empty():
		return str(out[0]).strip_edges()
	return ""


func _write_json(data: Dictionary) -> void:
	var f := FileAccess.open(_global(out_json), FileAccess.WRITE)
	if f == null:
		printerr("STRESS cannot write ", out_json)
		return
	f.store_string(JSON.stringify(data, "  "))
	f.close()


func _write_csv() -> void:
	var lines: PackedStringArray = []
	lines.append("id,label,res,series,scale,frames,seconds,avg_fps,fps_1pct_low,p50_ms,p95_ms,p99_ms,worst_ms,sim_avg_ms,sim_p95_ms,sim_p99_ms,draw_calls_avg,draw_calls_max,objects_avg,primitives_avg,video_mem_mb,static_mem_mb,units_start,units_end,enemies_start,enemies_end,towers,projectiles_end,nodes,mesh_instances,mesh_visible,screenshot")
	for row in rows:
		var cells: PackedStringArray = []
		cells.append(str(row.id))
		cells.append("\"%s\"" % str(row.label).replace("\"", "'"))
		cells.append(str(row.res))
		cells.append(str(row.series))
		cells.append(str(row.scale))
		cells.append(str(row.frames))
		cells.append("%.2f" % row.wall_s)
		cells.append("%.1f" % row.avg_fps)
		cells.append("%.1f" % row.fps_1pct_low)
		cells.append("%.2f" % row.p50_ms)
		cells.append("%.2f" % row.p95_ms)
		cells.append("%.2f" % row.p99_ms)
		cells.append("%.2f" % row.worst_ms)
		cells.append("%.2f" % row.sim_avg_ms)
		cells.append("%.2f" % row.sim_p95_ms)
		cells.append("%.2f" % row.sim_p99_ms)
		cells.append(str(row.draw_calls_avg))
		cells.append(str(row.draw_calls_max))
		cells.append(str(row.objects_avg))
		cells.append(str(row.primitives_avg))
		cells.append("%.1f" % row.video_mem_mb)
		cells.append("%.1f" % row.static_mem_mb)
		cells.append(str(row.units_start))
		cells.append(str(row.units_end))
		cells.append(str(row.enemies_start))
		cells.append(str(row.enemies_end))
		cells.append(str(row.towers))
		cells.append(str(row.projectiles_end))
		cells.append(str(row.nodes))
		cells.append(str(row.mesh_instances))
		cells.append(str(row.mesh_visible))
		cells.append("\"%s\"" % str(row.screenshot))
		lines.append(",".join(cells))
	var f := FileAccess.open(_global(out_csv), FileAccess.WRITE)
	if f == null:
		printerr("STRESS cannot write ", out_csv)
		return
	f.store_string("\n".join(lines) + "\n")
	f.close()


# ---------------------------------------------------------------- misc

func _settle(frames: int) -> void:
	for i in frames:
		await process_frame


func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = sv.get_texture().get_image()
	if img == null or img.is_empty():
		printerr("STRESS shot empty ", name)
		return
	var path := ProjectSettings.globalize_path(OUT_SCREENSHOTS + name)
	var err := img.save_png(path)
	if err != OK:
		printerr("STRESS shot save failed ", name, " err=", err)
		return
	print("STRESS shot %s %dx%d" % [name, img.get_width(), img.get_height()])


func _global(path: String) -> String:
	if path.begins_with("res://"):
		return ProjectSettings.globalize_path(path)
	return path
