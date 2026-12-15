extends SceneTree
# 逻辑 smoke（headless，固定步长 1/60 直接驱动 main.advance）：
# 分块生成/回收/确定性、无限流式、机甲移动/加力/喷跳、机炮/过热/导弹/命中、
# 敌机 FSM/波次/受伤/死亡重开、对象池上限、HUD 数值、autoplay。
# 用法：godot --headless --path godot-mecha-infinite -s tools/smoke_mecha_infinite.gd
# 末行 MECHA_INFINITE_SMOKE_OK checks=N failures=0。

const DT := 1.0 / 60.0

var _checks: int = 0
var _fails: int = 0
var _game


func _initialize() -> void:
	call_deferred("_run")


func _chk(cond: bool, name_txt: String) -> bool:
	_checks += 1
	if not cond:
		_fails += 1
		printerr("FAIL ", name_txt)
	return cond


func _sim(n: int) -> void:
	for i in n:
		_game.advance(DT)


func _count_nodes(n: Node) -> int:
	var c: int = 1
	for ch in n.get_children():
		c += _count_nodes(ch)
	return c


func _count_alive(arr: PackedByteArray) -> int:
	var c: int = 0
	for v in arr:
		if v == 1:
			c += 1
	return c


func _count_alive_i(arr: PackedInt32Array) -> int:
	var c: int = 0
	for v in arr:
		if v == 1:
			c += 1
	return c


func _calm_waves() -> void:
	_game.wave_state = 0
	_game.wave_clear_t = 1.0e9
	_game.wave_spawn_left = 0
	_game.wave_queue_pos = 0
	_game.debug_clear_enemies()


func _fresh() -> void:
	_game.start_game()
	_game.debug_clear_enemies()
	_game.vfx.reset()
	_calm_waves()
	_game.in_move = Vector2.ZERO
	_game.in_fire = false
	_game.in_boost = false
	_game.in_boost_edge = false
	_game.in_jump_edge = false
	_game.in_missile_edge = false


func _run() -> void:
	_game = load("res://scenes/main.tscn").instantiate()
	root.add_child(_game)
	_game.set_process(false)

	# ================= A · 引导 / 确定性 / 世界查询 =================
	var w: MechaWorld = _game.world
	_chk(_game.state == _game.STATE_TITLE, "boot state TITLE")
	_chk(w != null and w.live_count() == MechaWorld.POOL_SIZE, "prime live_count == 25")
	_chk(MechaWorld.CHUNK_SIZE == 96.0 and MechaWorld.CHUNK_SEG == 16, "chunk 96m / 16 seg")
	_chk(MechaWorld.VIEW_RADIUS == 2, "view radius 2 (5x5)")
	var h1: float = w.height_at(12.3, -45.6)
	var h2: float = w.height_at(12.3, -45.6)
	_chk(h1 == h2, "height_at deterministic")
	_chk(h1 >= 10.0 and h1 < 80.0, "height_at range")
	var nr: Vector3 = w.normal_at(12.3, -45.6)
	_chk(absf(nr.length() - 1.0) < 0.01 and nr.y > 0.0, "normal_at unit & up")
	var sn: float = w.snow_at(200.0, -100.0)
	_chk(sn >= 0.0 and sn <= 1.0, "snow_at range")
	var sig_a: int = w.debug_chunk_hash(3, -4)
	var sig_b: int = w.debug_chunk_hash(3, -4)
	_chk(sig_a == sig_b, "chunk hash deterministic")
	_chk(w.debug_chunk_hash(3, -4) != w.debug_chunk_hash(4, -4), "chunk hash differs by coord")
	var cc: Vector2i = w.chunk_of(_game.spawn_pos)
	_chk(w.has_chunk(cc) and w.has_chunk(cc + Vector2i(2, 2)) and w.has_chunk(cc - Vector2i(2, 2)), "live chunks cover radius 2")
	_chk(not w.has_chunk(cc + Vector2i(3, 0)), "no chunk outside radius")
	_chk(w.slot_of(cc + Vector2i(9, 9)) == -1, "slot_of non-live == -1")
	var s0: int = w.slot_of(cc)
	_chk(s0 >= 0 and s0 < MechaWorld.POOL_SIZE, "spawn chunk slot valid")
	var tri0: int = w.slot_mesh_tri_count(s0)
	_chk(tri0 > 400, "terrain+features tri > 400")
	var pc0: Array = w.prop_counts_for_slot(s0)
	_chk(int(pc0[0]) + int(pc0[1]) + int(pc0[2]) > 0, "props present in spawn chunk")
	_chk(w.gate_list.size() >= 1, "at least one gate in live chunks")
	var node_base: int = _count_nodes(_game)
	_chk(node_base > 40 and node_base < 200, "fixed node count sanity")
	_chk(_game.vfx.pb_alive.size() == 64 and _game.vfx.eb_alive.size() == 64, "bullet pools preallocated")
	_chk(_game.vfx.pt_alive.size() == 256 and _game.vfx.dmg_alive.size() == 24, "particle/dmg pools preallocated")
	_chk(_game.e_alive.size() == 24, "enemy pool preallocated")
	_chk(_game.hud != null and _game.hud.size == Vector2(1280, 720), "HUD 1280x720")
	_chk(_game.mecha != null and _game.mecha.get_child_count() >= 1, "mecha rig built")
	_chk(_game.enemy_view.tri_counts()[2] > 50, "enemy meshes built")
	_chk(_game.autoplay == false, "autoplay default off")

	# ================= B · 流式无限 / 回收 / 节点有界 =================
	_game.start_game()
	_calm_waves()
	_chk(_game.state == _game.STATE_PLAYING, "start_game -> PLAYING")
	_chk(_game.hp == 100.0 and _game.shield == 60.0 and _game.energy == 100.0, "initial player stats")
	_chk(_game.heat == 0.0 and not _game.overheated and _game.ammo == 8, "initial weapon stats")
	_chk(_game.wave == 0 and _game.kills == 0 and _game.score == 0, "initial run stats")
	var gen0: int = w.chunks_generated_total
	var rec0: int = w.chunks_recycled_total
	var old_coord: Vector2i = w.chunk_of(_game.player_pos)
	var old_slot: int = w.slot_of(old_coord)
	var max_live: int = 0
	_game.cam_yaw = 0.0
	_game.in_move = Vector2(0.0, 1.0)
	_game.in_boost = true
	var visited: Dictionary = {}
	for i in 1800:
		if i == 180:
			_game.in_boost = false
		_game.advance(DT)
		var lc: int = w.live_count()
		if lc > max_live:
			max_live = lc
		if i % 60 == 0:
			visited[w.chunk_of(_game.player_pos)] = true
	var end_coord: Vector2i = w.chunk_of(_game.player_pos)
	_chk(end_coord != old_coord, "streaming: crossed chunk boundary")
	_chk(visited.size() >= 4, "streaming: visited >= 4 chunks")
	_chk(w.chunks_generated_total - gen0 >= 10, "streaming: generated >= 10 new chunks")
	_chk(w.chunks_recycled_total - rec0 >= 5, "streaming: recycled >= 5 chunks")
	_chk(max_live == MechaWorld.POOL_SIZE and w.live_count() == MechaWorld.POOL_SIZE, "streaming: live always == 25")
	_chk(w.pending_count() == 0, "streaming: pending drained")
	_chk(not w.has_chunk(old_coord), "streaming: old chunk evicted")
	_chk(w.slot_of(end_coord + Vector2i(2, 2)) >= 0, "streaming: new frontier live")
	_chk(_count_nodes(_game) == node_base, "streaming: node count constant")
	_chk(_game.distance_m > 300.0, "streaming: traveled > 300m in 30s")
	_chk(w._slot_coord[old_slot] != old_coord, "streaming: slot reused for new coord")
	_chk(absf(_game.player_pos.y - (w.height_at(_game.player_pos.x, _game.player_pos.z) + _game.HOVER_BASE)) < 1.5, "player hovers over terrain")
	# 回到出生点重建 → 同签名（确定性穿过回收/重建）
	_game.start_game()
	_calm_waves()
	_sim(2)
	var s_again: int = w.slot_of(w.chunk_of(_game.spawn_pos))
	_chk(w.slot_mesh_tri_count(s_again) == tri0, "chunk rebuilt identical tri count")
	_chk(w.prop_counts_for_slot(s_again) == pc0, "chunk rebuilt identical prop counts")
	_chk(w.live_count() == MechaWorld.POOL_SIZE, "prime back at spawn live == 25")

	# ================= C · 玩家移动 / 加力 / 喷跳 / 相机 =================
	_fresh()
	_game.cam_yaw = 0.0
	_game.player_yaw = 0.0
	var p_start: Vector3 = _game.player_pos
	_game.in_move = Vector2(0.0, 1.0)
	_sim(60)
	var dz: float = _game.player_pos.z - p_start.z
	_chk(dz < -6.0, "W moves forward (-Z)")
	_chk(absf(_game.player_pos.x - p_start.x) < 1.0, "W keeps lane on X")
	_chk(_game.player_speed > 10.0, "cruise speed > 10 m/s")
	_chk(_game.player_speed <= _game.SPEED_CRUISE + 0.5, "cruise speed capped")
	_chk(_game.distance_m > 4.0, "distance_m accumulates")
	_chk(_game.area_name == _game._area_name_for(w.chunk_of(_game.player_pos)), "area_name matches chunk")
	_game.in_move = Vector2(1.0, 0.0)
	var px0: float = _game.player_pos.x
	_sim(45)
	_chk(_game.player_pos.x - px0 > 3.0, "D strafes right (+X)")
	_chk(_game.player_yaw < -0.5, "mecha turns to movement dir")
	_chk(_game.display_speed > 100.0, "display_speed > 100 km/h")
	_chk(absf(_game.display_speed - _game.player_speed * 3.6 * 5.0) < 0.01, "display_speed formula x5")
	_chk(absf(_game.altitude_m - (3270.0 + _game.player_pos.y * 6.0)) < 0.01, "altitude formula")
	_chk(_game.cam.fov > 60.0 and _game.cam.fov < 64.0, "camera fov 62")
	var cam_off: Vector3 = _game.cam.global_position - _game.player_pos
	_chk(cam_off.length() > 8.0 and cam_off.length() < 16.0, "camera follow distance 8-16m")
	# 朝向/罗盘
	_fresh()
	_game.cam_yaw = 0.0
	_sim(1)
	_chk(absf(_game.bearing_deg - 0.0) < 0.5, "bearing N at yaw 0")
	_game.cam_yaw = -PI * 0.5
	_sim(1)
	_chk(absf(_game.bearing_deg - 90.0) < 0.5, "bearing E at yaw -90deg")
	_game.cam_yaw = PI * 0.5
	_sim(1)
	_chk(absf(_game.bearing_deg - 270.0) < 0.5, "bearing W at yaw +90deg")
	# 加力冲刺
	_fresh()
	_game.cam_yaw = 0.0
	_game.in_move = Vector2(0.0, 1.0)
	var e0: float = _game.energy
	_game.in_boost_edge = true
	_sim(1)
	_chk(_game.boost_t > 0.0, "dash starts on Shift edge")
	_chk(_game.boost_cd > 1.0, "dash cooldown armed")
	_chk(_game.energy < e0 - 10.0, "dash costs energy")
	var g0: int = _game.vfx.ghost_spawned_total
	_sim(28)
	_chk(_game.player_speed > 30.0, "dash speed > 30 m/s")
	_chk(_game.vfx.ghost_spawned_total > g0, "afterimage ghosts spawned")
	_sim(30)
	_chk(_game.boost_t == 0.0, "dash ends after DASH_TIME")
	var bt_before: float = _game.boost_t
	_game.in_boost_edge = true
	_sim(1)
	_chk(_game.boost_t == 0.0 and bt_before == 0.0, "dash blocked during cooldown")
	_sim(100)
	_chk(_game.boost_cd == 0.0, "dash cooldown reaches 0")
	_game.in_boost_edge = true
	_sim(1)
	_chk(_game.boost_t > 0.0, "dash available after cooldown")
	# 持续加力 + 能量回充
	_fresh()
	_game.cam_yaw = 0.0
	_game.in_move = Vector2(0.0, 1.0)
	_game.in_boost = true
	_sim(90)
	_chk(_game.player_speed > 24.0, "held boost speed > 24 m/s")
	_chk(_game.energy < 90.0, "held boost drains energy")
	_chk(_game.boost_active, "boost_active flag")
	_game.in_boost = false
	var en1: float = _game.energy
	_sim(60)
	_chk(_game.energy > en1 + 5.0, "energy regenerates after boost")
	_chk(_game.player_speed < 18.0, "speed returns to cruise")
	# 喷跳
	_fresh()
	var y0: float = _game.player_pos.y
	_game.in_jump_edge = true
	_sim(1)
	_chk(_game.jump_t > 0.0 and _game.jump_cd > 0.0, "jump starts on Space edge")
	var peak_extra: float = 0.0
	for i in 34:
		_game.advance(DT)
		var gy: float = w.height_at(_game.player_pos.x, _game.player_pos.z) + _game.HOVER_BASE
		peak_extra = maxf(peak_extra, _game.player_pos.y - gy)
	_chk(peak_extra > 2.0, "jump lifts > 2m over hover")
	_chk(_game.jump_t == 0.0, "jump ends")
	_game.in_jump_edge = true
	_sim(1)
	_chk(_game.jump_t == 0.0, "jump blocked during cooldown")
	_sim(90)
	_chk(_game.jump_cd == 0.0, "jump cooldown reaches 0")
	_chk(y0 > 0.0, "player y positive")

	# ================= D · 武器 / 过热 / 命中 / 导弹 =================
	_fresh()
	_game.cam_yaw = 0.0
	_game.cam_pitch = 0.1
	var shots0: int = _game.shots_fired_total
	_game.in_fire = true
	_sim(30)
	_chk(_game.shots_fired_total - shots0 >= 4, "primary fires ~11/s")
	_chk(_game.heat > 8.0 and _game.heat < 60.0, "heat rises while firing")
	_chk(_game.vfx.pb_fired_total >= 4, "player bullets spawned")
	_chk(_game.vfx.pb_peak_alive >= 1 and _game.vfx.pb_peak_alive <= 64, "bullet pool bounded <=64")
	_chk(_game.vfx.alive_bullet_count() <= 128, "total bullets <= 128")
	_game.in_fire = false
	var heat_peak: float = _game.heat
	_sim(45)
	_chk(_game.heat < heat_peak - 10.0, "heat cools when not firing")
	# 过热锁定
	_fresh()
	_game.cam_yaw = 0.0
	_game.cam_pitch = 0.1
	_game.heat = 98.0
	_game.in_fire = true
	_sim(8)
	_chk(_game.overheated, "overheat triggers at heat 100")
	_chk(_game.heat >= 95.0, "heat near 100 on overheat")
	var shots_hot: int = _game.shots_fired_total
	_sim(30)
	_chk(_game.shots_fired_total == shots_hot, "cannot fire while overheated")
	_chk(_game.heat < 98.0, "heat cools while overheated")
	_game.in_fire = false
	_sim(260)
	_chk(not _game.overheated, "overheat clears below 35")
	_chk(_game.heat <= 35.0, "heat <= 35 after clear")
	_game.in_fire = true
	_sim(4)
	_chk(_game.shots_fired_total > shots_hot, "fires again after cooling")
	_game.in_fire = false
	# 机炮命中 → 伤害/命中反馈/击杀/计分
	_fresh()
	_game.cam_yaw = 0.0
	_game.cam_pitch = 0.02
	_game.player_yaw = 0.0
	var eidx: int = _game.spawn_enemy_at(_game.E_DRONE, _game.player_pos + Vector3(0.0, 0.0, -14.0))
	_chk(eidx >= 0 and _game.e_alive[eidx] == 1, "enemy spawned for hit test")
	_game.e_hp[eidx] = 14.0
	_game.e_maxhp[eidx] = 14.0
	var ehp0: float = _game.e_hp[eidx]
	var dmg0: int = _game.vfx.dmg_spawned_total
	var hit_marker_seen: bool = false
	var hitstop_seen: bool = false
	var sparks_seen: bool = false
	var kills0: int = _game.kills
	var score0: int = _game.score
	var expl0: int = _game.explosions_total
	_game.in_fire = true
	for i in 240:
		var ep_now: Vector3 = _game.e_pos[eidx]
		var to_e: Vector3 = ep_now - _game.cam_pos_smooth
		_game.cam_yaw = atan2(-to_e.x, -to_e.z)
		_game.cam_pitch = clampf(-asin(clampf(to_e.normalized().y, -0.8, 0.8)), -0.1, 0.6)
		_game.advance(DT)
		if _game.hit_marker_t > 0.0:
			hit_marker_seen = true
		if _game.hitstop_t > 0.0:
			hitstop_seen = true
		if _game.vfx.alive_particle_count() > 0:
			sparks_seen = true
		if _game.kills > kills0:
			break
	_game.in_fire = false
	_chk(_game.e_hp[eidx] < ehp0 or _game.e_alive[eidx] == 0, "bullet damages enemy")
	_chk(_game.vfx.dmg_spawned_total > dmg0, "damage number spawned")
	_chk(hit_marker_seen, "hit marker timer observed")
	_chk(hitstop_seen, "hitstop observed on hit")
	_chk(sparks_seen, "hit sparks/particles observed")
	_chk(_game.kills >= kills0 + 1, "enemy kill counted")
	_chk(_game.score >= score0 + 100, "kill score added (+100 drone)")
	_chk(_game.explosions_total >= expl0 + 1, "kill explosion counted")
	_chk(_game.e_alive[eidx] == 0, "dead enemy slot freed")
	_chk(_game.hitstop_t >= 0.0, "hitstop decays")
	# 导弹
	_fresh()
	_game.cam_yaw = 0.0
	_game.cam_pitch = 0.06
	_game.spawn_enemy_at(_game.E_DRONE, _game.player_pos + Vector3(-1.2, 0.0, -22.0))
	_game.spawn_enemy_at(_game.E_DRONE, _game.player_pos + Vector3(0.0, 0.0, -22.5))
	_game.spawn_enemy_at(_game.E_DRONE, _game.player_pos + Vector3(1.2, 0.0, -22.0))
	var ammo0: int = _game.ammo
	var mf0: int = _game.missile_fired_total
	var mk0: int = _game.kills
	var sc0: int = _game.score
	_game.in_missile_edge = true
	_sim(1)
	_chk(_game.ammo == ammo0 - 1, "missile consumes ammo")
	_chk(_game.missile_fired_total == mf0 + 1, "missile fired")
	_chk(_game.missile_cd > 0.5, "missile cooldown set")
	_chk(_game.vfx.ms_fired_total >= 1, "missile pool entry spawned")
	_game.in_missile_edge = true
	_sim(1)
	_chk(_game.ammo == ammo0 - 1, "missile blocked by cooldown")
	var expl_m: int = _game.explosions_total
	var guard: int = 0
	while _game.explosions_total == expl_m and guard < 150:
		_sim(1)
		guard += 1
	_chk(_game.explosions_total > expl_m, "missile explodes")
	_chk(_game.kills >= mk0 + 1, "missile kills drone(s)")
	_chk(_game.score >= sc0 + 100, "missile kill score added")
	_chk(_game.vfx.dmg_spawned_total > 0, "missile explosion damage numbers")
	# 导弹自动回补
	_fresh()
	_game.ammo = 5
	_game.missile_reload_t = 0.01
	_sim(3)
	_chk(_game.ammo == 6, "missile ammo reloads over time")
	_game.missile_reload_t = 0.01
	_game.ammo = 8
	_sim(3)
	_chk(_game.ammo == 8, "missile ammo capped at 8")

	# ================= E · 敌机 FSM / 波次 / 受伤 / 结束重开 =================
	# 巡逻 → 警觉 → 追击 → 攻击
	_fresh()
	_game.cam_yaw = 0.0
	var far_pos: Vector3 = _game.player_pos + Vector3(0.0, 0.0, -70.0)
	far_pos.y = w.height_at(far_pos.x, far_pos.z) + 7.0
	var pat: int = _game.spawn_enemy_at(_game.E_DRONE, far_pos)
	_sim(20)
	_chk(_game.e_state[pat] == _game.ES_PATROL, "drone patrols when player far")
	_chk(_game.e_pos[pat].distance_to(far_pos) > 0.2, "drone patrol moves")
	# 玩家靠近 → ALERT → CHASE → ATTACK
	_fresh()
	_game.cam_yaw = 0.0
	var near: int = _game.spawn_enemy_at(_game.E_DRONE, _game.player_pos + Vector3(0.0, 0.0, -22.0))
	var saw_alert: bool = false
	var saw_chase: bool = false
	var saw_attack: bool = false
	var eb_before: int = _game.vfx.eb_fired_total
	var state_seq: Array[int] = []
	for i in 180:
		_game.advance(DT)
		if _game.e_alive[near] == 0:
			break
		var st: int = _game.e_state[near]
		if state_seq.is_empty() or state_seq[-1] != st:
			state_seq.append(st)
		if st == _game.ES_ALERT:
			saw_alert = true
		elif st == _game.ES_CHASE:
			saw_chase = true
		elif st == _game.ES_ATTACK:
			saw_attack = true
		if saw_attack and i > 120:
			break
	_chk(saw_alert, "enemy FSM PATROL->ALERT")
	_chk(saw_chase, "enemy FSM ALERT->CHASE")
	_chk(saw_attack, "enemy FSM CHASE->ATTACK")
	_chk(_game.vfx.eb_fired_total > eb_before, "enemy fires bullets in ATTACK")
	_chk(state_seq.size() >= 3, "FSM state sequence length >= 3")
	# 敌弹命中 → 护盾先扣
	_fresh()
	var pt: int = _game.spawn_enemy_at(_game.E_TURRET, _game.player_pos + Vector3(0.0, 0.0, -18.0))
	var shield0: float = _game.shield
	var hp0: float = _game.hp
	var flash_seen: bool = false
	var guard_hit: int = 0
	while _game.shield >= shield0 and guard_hit < 420:
		_game.advance(DT)
		if _game.damage_flash > 0.0:
			flash_seen = true
		guard_hit += 1
	_chk(_game.shield < shield0, "enemy bullet reduces shield")
	_chk(_game.hp == hp0, "shield absorbs before HP")
	_chk(flash_seen, "damage flash observed")
	_chk(_game.e_type[pt] == _game.E_TURRET and _game.e_pos[pt].distance_to(_game.player_pos) < 30.0, "turret attacks in range")
	var turret_xz: Vector2 = Vector2(_game.e_pos[pt].x, _game.e_pos[pt].z)
	_sim(30)
	_chk(Vector2(_game.e_pos[pt].x, _game.e_pos[pt].z).distance_to(turret_xz) < 0.01, "turret is stationary")
	# 护盾回充
	_game.debug_clear_enemies()
	_game.vfx.reset()
	for i in 240:
		_game.advance(DT)
		if _count_alive(_game.vfx.eb_alive) == 0 and _game.shield_regen_delay <= 0.0:
			break
	var sh_b: float = _game.shield
	_sim(60)
	_chk(_game.shield > sh_b, "shield regenerates after delay")
	# 敌机甲属性
	_fresh()
	var mech_i: int = _game.spawn_enemy_at(_game.E_MECH, _game.player_pos + Vector3(0.0, 0.0, -25.0))
	_chk(_game.e_maxhp[mech_i] == 140.0 and _game.e_type[mech_i] == _game.E_MECH, "enemy mech hp 140")
	_sim(40)
	_chk(_game.e_state[mech_i] != _game.ES_PATROL, "mech transitions from patrol")
	# 玩家死亡 → GAMEOVER → 重开
	_fresh()
	_game.hp = 5.0
	_game.shield = 0.0
	_game._damage_player(20.0)
	_chk(_game.hp <= 0.0, "lethal damage drops hp <= 0")
	_sim(1)
	_chk(_game.state == _game.STATE_GAMEOVER, "death -> GAMEOVER")
	_game.start_game()
	_chk(_game.state == _game.STATE_PLAYING and _game.hp == 100.0 and _game.shield == 60.0, "restart resets stats")
	_chk(_game.kills == 0 and _game.score == 0 and _game.wave == 0 and _game.ammo == 8, "restart resets run state")
	_chk(_game.alive_enemy_count() == 0 and _game.vfx.alive_bullet_count() == 0, "restart clears enemies & bullets")
	# 暂停 / 恢复 / 标题
	var ts0: float = _game.time_survived
	_game.pause_game()
	_sim(30)
	_chk(_game.state == _game.STATE_PAUSED and _game.time_survived == ts0, "pause freezes simulation")
	_game.resume_game()
	_sim(5)
	_chk(_game.state == _game.STATE_PLAYING and _game.time_survived > ts0, "resume continues simulation")
	# 波次
	_game.start_game()
	_game.cam_yaw = 0.0
	_sim(80)
	_chk(_game.wave == 1 and _game.wave_state == 1, "wave 1 starts after delay")
	_chk(_game.wave_queue.size() == 5, "wave 1 total 5 enemies")
	var all_drone: bool = true
	for t in _game.wave_queue:
		if t != _game.E_DRONE:
			all_drone = false
	_chk(all_drone, "wave 1 all drones")
	_sim(150)
	_chk(_game.alive_enemy_count() >= 3, "wave spawns over time")
	_chk(_game.alive_enemy_count() <= _game.E_CAP, "alive enemies bounded")
	_chk(_game.wave_spawn_left >= 0 and _game.wave_spawn_left + _game.alive_enemy_count() <= 5, "spawn accounting consistent")
	# 清场 → 下一波
	var alive_list: Array[int] = []
	for i in _game.E_CAP:
		if _game.e_alive[i] == 1:
			alive_list.append(i)
	var kills_before_wave: int = _game.kills
	for i in alive_list:
		_game._damage_enemy(i, 999.0, _game.e_pos[i], false)
	_chk(_game.kills >= kills_before_wave + 1, "debug kills increment kills")
	_chk(_game.score > 0, "score accumulates")
	_sim(4)
	_chk(_game.wave_state == 0 and _game.wave_clear_t > 1.0, "wave clear -> countdown next wave")
	_sim(175)
	_chk(_game.wave == 2 and _game.wave_state == 1, "wave 2 starts")
	_chk(_game.wave_queue.has(_game.E_TURRET), "wave 2 includes turret")
	_sim(220)
	var has_turret: bool = false
	for i in _game.E_CAP:
		if _game.e_alive[i] == 1 and _game.e_type[i] == _game.E_TURRET:
			has_turret = true
	_chk(has_turret, "wave 2 turret spawned")
	_game._start_wave(3)
	_chk(_game.wave_queue.has(_game.E_MECH) and _game.wave_queue.has(_game.E_TURRET), "wave 3 includes mech+turret")
	_chk(_game.wave_queue.size() == 7, "wave 3 total 7")
	# 环门激活
	_fresh()
	var gate: Vector3 = w.nearest_gate(_game.player_pos, 100000.0)
	_chk(gate.x < 1e8, "gate available for activation test")
	_game.player_pos = Vector3(gate.x, w.height_at(gate.x, gate.z) + _game.HOVER_BASE, gate.z)
	_game.player_vel = Vector3.ZERO
	_game._init_cam_snap()
	var gs0: int = _game.gates_visited
	var sc_g: int = _game.score
	_sim(4)
	_chk(_game.gates_visited == gs0 + 1, "gate activation counts")
	_chk(_game.score >= sc_g + 50, "gate activation +50 score")
	_chk(_game.waypoint_dist < 80.0, "waypoint updates to nearby gate")

	# ================= F · 对象池 / 清理 / HUD / autoplay =================
	_fresh()
	_game.vfx.burst(_game.player_pos, 300, Color(1, 1, 1), 8.0, 0.5, 0.3, 2.0)
	_chk(_game.vfx.alive_particle_count() <= 256, "particle pool capped 256")
	_chk(_game.vfx.alive_particle_count() > 0, "particles alive after burst")
	_sim(90)
	_chk(_game.vfx.alive_particle_count() == 0, "particles expire back to pool")
	_game.vfx.burst(_game.player_pos, 10, Color(1, 1, 1), 5.0, 0.3, 0.2, 2.0)
	_chk(_game.vfx.alive_particle_count() > 0 and _game.vfx.alive_particle_count() <= 256, "particle pool reusable")
	_chk(_game.vfx.alive_bullet_count() <= 128, "bullet pools bounded")
	_chk(_game.vfx.ms_alive.size() == 8 and _game.vfx.ms_fired_total >= 1, "missile pool cap 8")
	_chk(_game.vfx.ghost_spawned_total >= 1, "ghost pool used")
	_chk(_game.hud.game == _game, "HUD wired to game")
	_chk(_game.waypoint_name.length() > 0 and _game.area_name.length() > 0, "HUD strings populated")
	_chk(_game.waypoint_dist >= 0.0 and _game.altitude_m > 0.0, "HUD numeric values valid")
	_chk(_game.minimap_blip_count() >= 0, "minimap query works")
	# autoplay 12s
	_game.start_game()
	_game.autoplay = true
	var gen_a: int = w.chunks_generated_total
	var shots_a: int = _game.shots_fired_total
	var score_a: int = 0
	var kills_a: int = 0
	var wave_max: int = 0
	var moved_a: float = 0.0
	var boost_seen: bool = false
	var ghosts_a: int = _game.vfx.ghost_spawned_total
	var alive_a: bool = true
	var missiles_a: int = _game.missile_fired_total
	var p_start_a: Vector3 = _game.player_pos
	for i in 720:
		_game.advance(DT)
		score_a = maxi(score_a, _game.score)
		kills_a = maxi(kills_a, _game.kills)
		wave_max = maxi(wave_max, _game.wave)
		moved_a = maxf(moved_a, _game.player_pos.distance_to(p_start_a))
		if _game.boost_active or _game.boost_t > 0.0:
			boost_seen = true
		if _game.state != _game.STATE_PLAYING:
			alive_a = _game.state == _game.STATE_GAMEOVER
	_chk(_game.state == _game.STATE_PLAYING, "autoplay survives 12s")
	_chk(alive_a, "autoplay state healthy")
	_chk(_game.shots_fired_total > shots_a, "autoplay fires primary")
	_chk(score_a > 0 and kills_a > 0, "autoplay kills & scores")
	_chk(wave_max >= 1, "autoplay reaches wave >= 1")
	_chk(moved_a > 15.0, "autoplay explores map")
	_chk(boost_seen, "autoplay uses boost")
	_chk(_game.vfx.ghost_spawned_total > ghosts_a, "autoplay dash afterimages")
	_chk(_game.missile_fired_total > missiles_a, "autoplay fires missiles")
	_chk(w.chunks_generated_total > gen_a, "autoplay streams new chunks")
	_chk(w.live_count() == MechaWorld.POOL_SIZE, "autoplay live chunks bounded 25")
	_chk(_count_nodes(_game) == node_base, "autoplay node count constant")
	_chk(_game.alive_enemy_count() <= _game.E_CAP, "autoplay enemies bounded")
	_chk(_game.vfx.alive_bullet_count() <= 128, "autoplay bullets bounded")
	_chk(wave_max >= 2 or kills_a >= 4, "autoplay sustains combat")
	_game.autoplay = false
	# 再跑 10s 看 wave 推进（不清场也能到 wave 2）
	for i in 600:
		if _game.autoplay == false:
			_game.autoplay = true
		_game.advance(DT)
		wave_max = maxi(wave_max, _game.wave)
		if _game.state == _game.STATE_GAMEOVER:
			break
	_chk(wave_max >= 2, "autoplay clears wave 1 -> wave 2")
	_chk(w.live_count() == MechaWorld.POOL_SIZE, "long autoplay live == 25")
	_chk(_count_nodes(_game) == node_base, "long autoplay nodes constant")
	_game.autoplay = false

	print("MECHA_INFINITE_SMOKE_%s checks=%d failures=%d" % ["OK" if _fails == 0 else "FAIL", _checks, _fails])
	quit(0 if _fails == 0 else 1)
