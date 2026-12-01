class_name HsEnemy
extends CharacterBody3D

# 精英与 Boss：盾骸卫 / 重骸 / 潮骸君王。
# 共同规则：可读前摇（地面预警 + 武器发光 + HUD 提示）→ 命中帧 → 恢复；
# 弹反造成长硬直并开放处决；精英与 Boss 共享攻击令牌，保证同一时刻只有一个重攻击。
# 精英霸体：轻击不打断、不积累韧性；重击可打断前摇并积累韧性。
# Break 架势条 0–100：重击 +15、完美闪避反击 +30；破防 3s 内受到伤害 +50%。
# Boss 三阶段（100–66% / 66–33% / 33–0%），阶段切换带不可弹反的怒吼 AoE。

signal died
signal phase_changed(phase: int)

enum Kind { SHIELD, HEAVY, BOSS }
enum State { SPAWN, IDLE, CHASE, WINDUP, STRIKE, RECOVER, STAGGER, DEAD }

const MODEL_SHIELD := "res://assets/shared/kaykit-knight/Knight.glb"
const MODEL_HEAVY := "res://assets/shared/kaykit-rogue-hooded/Rogue_Hooded.glb"
const MODEL_BOSS := "res://assets/shared/kaykit-mage/Mage.glb"

const ATTACK_DATA := {
	"shield_bash": {
		"windup": 0.78, "damage": 15.0, "range": 3.0, "half_angle": 1.0,
		"parryable": true, "anim": "1H_Melee_Attack_Chop", "label": "盾击", "trigger": 3.6,
	},
	"heavy_slam": {
		"windup": 1.05, "damage": 24.0, "range": 3.3, "half_angle": 1.05,
		"parryable": true, "anim": "2H_Melee_Attack_Chop", "label": "裂地重砸", "trigger": 4.0,
	},
	"boss_sweep": {
		"windup": 0.82, "damage": 18.0, "range": 4.1, "half_angle": 1.15,
		"parryable": true, "anim": "2H_Melee_Attack_Slice", "label": "君王横扫", "trigger": 4.6,
	},
	"boss_slam": {
		"windup": 1.0, "damage": 26.0, "range": 3.4, "half_angle": 1.0, "aoe": 4.0,
		"parryable": true, "anim": "2H_Melee_Attack_Chop", "label": "断锋落斩", "trigger": 4.2,
	},
	"boss_shock": {
		"windup": 1.15, "damage": 20.0, "radius": 7.6,
		"parryable": false, "anim": "Spellcast_Raise", "label": "潮涌震荡", "trigger": 8.0,
	},
	"boss_dash": {
		"windup": 0.62, "damage": 20.0, "range": 3.3, "half_angle": 0.9,
		"parryable": true, "anim": "2H_Melee_Attack_Stab", "label": "逐浪突进", "trigger": 8.4,
	},
	"boss_combo": {
		"windup": 0.68, "damage": 14.0, "range": 3.5, "half_angle": 1.1, "hits": 3,
		"parryable": true, "anim": "2H_Melee_Attack_Spin", "label": "三连断潮", "trigger": 4.2,
	},
	"phase_roar": {
		"windup": 0.95, "damage": 12.0, "radius": 6.8,
		"parryable": false, "anim": "Spellcast_Long", "label": "潮骸怒吼", "trigger": 99.0,
	},
}

const SHIELD_ATTACKS := ["shield_bash"]
const HEAVY_ATTACKS := ["heavy_slam"]
const BOSS_SEQ_1 := ["boss_sweep", "boss_slam"]
const BOSS_SEQ_2 := ["boss_sweep", "boss_shock", "boss_slam", "boss_sweep"]
const BOSS_SEQ_3 := ["boss_combo", "boss_sweep", "boss_shock", "boss_dash", "boss_slam"]

const BREAK_MAX := 100.0
const BREAK_HEAVY_GAIN := 15.0
const BREAK_PERFECT_DODGE_GAIN := 30.0
const BREAK_DURATION := 3.0
const BREAK_DAMAGE_MULT := 1.5
const BREAK_DECAY := 2.5

var game: HsGame
var kind: Kind = Kind.SHIELD
var state: State = State.SPAWN
var display_name := "盾骸卫"
var max_hp := 180.0
var hp := 180.0
var max_poise := 70.0
var poise := 0.0
var move_speed := 2.15
var phase := 1
var state_time := 0.0
var windup_left := 0.0
var windup_duration := 0.0
var current_attack := "shield_bash"
var attack_index := 0
var attack_cooldown := 0.0
var stagger_time := 0.0
var riposte_open := false
var break_meter := 0.0
var broken_time := 0.0
var token_held := false
var hits_landed := 0
var _combo_left := 0
var _combo_timer := 0.0
var _flash_left := 0.0
var _spawn_offset := 1.6
var _dead_time := 0.0
var _phase_roar := false
var _base_materials: Array[StandardMaterial3D] = []
var _base_emissions: Array[Color] = []
var _base_energy: Array[float] = []

var model_root: Node3D
var model: Node3D
var anim: AnimationPlayer
var _uses_model := false
var _procedural: Node3D
var _model_scale := 1.0
var _weapon: Node3D
var _weapon_glow: StandardMaterial3D
var _telegraph_ring: MeshInstance3D
var _telegraph_disc: MeshInstance3D
var _telegraph_ring_mat: StandardMaterial3D
var _telegraph_disc_mat: StandardMaterial3D
var _health_root: Node3D
var _health_fill: MeshInstance3D
var _health_fill_mat: StandardMaterial3D
var _break_fill: MeshInstance3D
var _break_fill_mat: StandardMaterial3D
var _bar_width := 1.05
var _name_label: Label3D
var _current_anim := ""


func setup(enemy_kind: Kind, game_ref: HsGame) -> void:
	kind = enemy_kind
	game = game_ref
	match kind:
		Kind.SHIELD:
			display_name = "盾骸卫 · 正面免疫"
			max_hp = 180.0
			max_poise = 70.0
			move_speed = 2.15
			_model_scale = 2.3
		Kind.HEAVY:
			display_name = "重骸 · 裂地者"
			max_hp = 220.0
			max_poise = 92.0
			move_speed = 1.8
			_model_scale = 2.7
		Kind.BOSS:
			display_name = "潮骸君王 · 渊牙"
			max_hp = 560.0
			max_poise = 145.0
			move_speed = 2.05
			# 原 1.55 × 2.2 ≈ 3.41（玩法 P0-5：Boss 体积 ×2.2）
			_model_scale = 3.41
	hp = max_hp


func _ready() -> void:
	add_to_group("enemy")
	collision_layer = 4
	collision_mask = 1
	floor_snap_length = 0.3
	var body_scale := _model_scale / (1.55 if kind == Kind.BOSS else (1.16 if kind == Kind.HEAVY else 1.06))
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = (0.42 if kind != Kind.BOSS else 0.66) * body_scale
	capsule.height = (1.75 if kind != Kind.BOSS else 2.75) * body_scale
	shape.shape = capsule
	shape.position = Vector3(0.0, capsule.height * 0.5, 0.0)
	add_child(shape)
	_build_model()
	_build_weapon()
	_build_telegraph()
	_build_health_bar()
	HsMeshKit.blob_shadow(self, (1.8 if kind != Kind.BOSS else 2.8) * body_scale)
	state = State.SPAWN
	state_time = 0.0
	_spawn_offset = 1.6
	_play_anim("Idle", 0.001, 0.0, true)


# ------------------------------------------------------------------ 外观

func _build_model() -> void:
	model_root = Node3D.new()
	model_root.name = "ModelRoot"
	model_root.rotation.y = PI
	model_root.scale = Vector3.ONE * _model_scale
	add_child(model_root)
	if not _try_model():
		_build_procedural()
	if kind == Kind.BOSS:
		_build_crown()


func _try_model() -> bool:
	if OS.has_environment("HS_FORCE_PROCEDURAL"):
		return false
	var path := MODEL_SHIELD
	if kind == Kind.HEAVY:
		path = MODEL_HEAVY
	elif kind == Kind.BOSS:
		path = MODEL_BOSS
	if not ResourceLoader.exists(path):
		return false
	var packed := load(path) as PackedScene
	if packed == null:
		return false
	var instance := packed.instantiate() as Node3D
	if instance == null:
		return false
	anim = instance.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim == null or not anim.has_animation("Idle"):
		instance.free()
		anim = null
		return false
	model = instance
	model_root.add_child(model)
	_tune_model()
	for clip in ["Idle", "Running_A", "Walking_A", "2H_Melee_Idle"]:
		if anim.has_animation(clip):
			anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	anim.play("Idle", 0.0)
	_uses_model = true
	return true


func _tune_model() -> void:
	var hidden := ["1H_Crossbow", "2H_Crossbow", "Throwable", "Knife_Offhand", "Rogue_Cape", "Mage_Cape"]
	if kind == Kind.SHIELD:
		hidden += ["1H_Sword", "2H_Sword", "1H_Sword_Offhand", "Knight_Cape", "2H_Axe"]
	elif kind == Kind.HEAVY:
		hidden += ["Knife", "Round_Shield", "Badge_Shield", "Rectangle_Shield", "Spike_Shield"]
	else:
		hidden += ["2H_Staff", "1H_Wand", "Spellbook", "Spellbook_open", "Mage_Hat"]
	for node in _all_nodes(model):
		if node is MeshInstance3D:
			var mesh_instance := node as MeshInstance3D
			mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if hidden.has(String(mesh_instance.name)):
				mesh_instance.visible = false
				continue
			if mesh_instance.mesh == null:
				continue
			for index in mesh_instance.mesh.get_surface_count():
				var source := mesh_instance.get_active_material(index) as StandardMaterial3D
				if source == null:
					continue
				var tinted := source.duplicate() as StandardMaterial3D
				match kind:
					Kind.SHIELD:
						tinted.albedo_color = tinted.albedo_color * Color(0.68, 0.8, 0.92, 1.0)
						tinted.emission_enabled = true
						tinted.emission = Color(0.03, 0.09, 0.12)
						tinted.emission_energy_multiplier = 0.35
					Kind.HEAVY:
						tinted.albedo_color = tinted.albedo_color * Color(0.92, 0.66, 0.56, 1.0)
						tinted.emission_enabled = true
						tinted.emission = Color(0.12, 0.035, 0.02)
						tinted.emission_energy_multiplier = 0.4
					Kind.BOSS:
						tinted.albedo_color = tinted.albedo_color * Color(0.56, 0.48, 0.62, 1.0)
						tinted.emission_enabled = true
						tinted.emission = Color(0.14, 0.05, 0.18)
						tinted.emission_energy_multiplier = 0.55
				mesh_instance.set_surface_override_material(index, tinted)
				_base_materials.append(tinted)
				_base_emissions.append(tinted.emission)
				_base_energy.append(tinted.emission_energy_multiplier)


func _build_procedural() -> void:
	_uses_model = false
	_procedural = Node3D.new()
	_procedural.name = "ProceduralFallback"
	model_root.add_child(_procedural)
	var dark := HsMeshKit.lit_material(Color(0.2, 0.28, 0.32))
	var metal := HsMeshKit.lit_material(Color(0.45, 0.5, 0.52))
	var metal_dark := HsMeshKit.lit_material(Color(0.32, 0.35, 0.36))
	_add_box(_procedural, "Body", Vector3(0.0, 1.0, 0.0), Vector3(0.72, 1.0, 0.44), dark)
	_add_box(_procedural, "Head", Vector3(0.0, 1.72, 0.0), Vector3(0.4, 0.36, 0.36), metal)
	_add_box(_procedural, "Eye", Vector3(0.0, 1.74, -0.2), Vector3(0.26, 0.05, 0.05), HsMeshKit.unshaded(Color(1.0, 0.55, 0.2)))
	_add_box(_procedural, "LegL", Vector3(-0.18, 0.35, 0.0), Vector3(0.2, 0.7, 0.24), metal_dark)
	_add_box(_procedural, "LegR", Vector3(0.18, 0.35, 0.0), Vector3(0.2, 0.7, 0.24), metal_dark)
	_add_box(_procedural, "ArmL", Vector3(-0.5, 1.16, 0.0), Vector3(0.2, 0.8, 0.22), dark)
	_add_box(_procedural, "ArmR", Vector3(0.5, 1.16, 0.0), Vector3(0.2, 0.8, 0.22), dark)
	anim = null


func _build_crown() -> void:
	var crown := Node3D.new()
	crown.name = "Crown"
	crown.position = Vector3(0.0, 2.02, 0.0)
	model_root.add_child(crown)
	var gold := HsMeshKit.unshaded(Color(0.7, 0.55, 0.28), Color(0.4, 0.28, 0.1), 0.6)
	for i in 7:
		var angle := float(i) / 7.0 * TAU
		var spike := CylinderMesh.new()
		spike.top_radius = 0.0
		spike.bottom_radius = 0.06
		spike.height = 0.32 + (0.14 if i % 2 == 0 else 0.0)
		spike.radial_segments = 5
		HsMeshKit.mesh_instance(crown, spike, gold, Vector3(cos(angle) * 0.3, 0.16, sin(angle) * 0.3))
	var halo := TorusMesh.new()
	halo.inner_radius = 0.55
	halo.outer_radius = 0.62
	halo.rings = 28
	halo.ring_segments = 10
	var halo_mat := HsMeshKit.unshaded(Color(1.0, 0.48, 0.22), Color(1.0, 0.35, 0.1), 1.4)
	HsMeshKit.mesh_instance(crown, halo, halo_mat, Vector3(0.0, 0.3, 0.0), Vector3(PI * 0.5, 0.0, 0.0))


func _build_weapon() -> void:
	_weapon = Node3D.new()
	_weapon.name = "EnemyWeapon"
	add_child(_weapon)
	var scale := _model_scale
	if kind == Kind.BOSS:
		scale = _model_scale
	elif kind == Kind.HEAVY:
		scale = _model_scale * 1.03
	else:
		scale = _model_scale * 0.85
	var steel := Color(0.5, 0.54, 0.55)
	var ember := Color(1.0, 0.48, 0.16)
	if kind == Kind.SHIELD:
		steel = Color(0.45, 0.58, 0.66)
		ember = Color(0.35, 0.9, 0.82)
	elif kind == Kind.HEAVY:
		steel = Color(0.6, 0.42, 0.32)
		ember = Color(1.0, 0.55, 0.2)
	# 握柄
	var grip := CylinderMesh.new()
	grip.top_radius = 0.05 * scale
	grip.bottom_radius = 0.06 * scale
	grip.height = 0.42 * scale
	HsMeshKit.mesh_instance(_weapon, grip, HsMeshKit.lit_material(Color(0.15, 0.11, 0.09)), Vector3(0.0, 0.0, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
	var guard := BoxMesh.new()
	guard.size = Vector3(0.5, 0.1, 0.14) * scale
	HsMeshKit.mesh_instance(_weapon, guard, HsMeshKit.unshaded(Color(0.55, 0.44, 0.26)), Vector3(0.0, 0.0, 0.25 * scale))
	var blade := BoxMesh.new()
	if kind == Kind.BOSS:
		blade.size = Vector3(0.62, 0.12, 1.55) * scale
		HsMeshKit.mesh_instance(_weapon, blade, HsMeshKit.unshaded(Color(0.58, 0.6, 0.62)), Vector3(0.0, 0.0, 1.0 * scale))
	else:
		blade.size = Vector3(0.3, 0.09, 1.8) * scale
		HsMeshKit.mesh_instance(_weapon, blade, HsMeshKit.unshaded(steel * 0.9), Vector3(0.0, 0.0, 1.06 * scale))
	_weapon_glow = HsMeshKit.unshaded(ember, ember, 1.2)
	var edge := BoxMesh.new()
	edge.size = Vector3(0.03, 0.14, 1.44) * scale if kind == Kind.BOSS else Vector3(0.03, 0.11, 1.66) * scale
	HsMeshKit.mesh_instance(_weapon, edge, _weapon_glow, Vector3((0.31 if kind == Kind.BOSS else 0.15) * scale, 0.0, (1.0 if kind == Kind.BOSS else 1.06) * scale))
	var spine := BoxMesh.new()
	spine.size = Vector3(0.06, 0.05, 1.5) * scale
	HsMeshKit.mesh_instance(_weapon, spine, HsMeshKit.unshaded(Color(0.75, 0.42, 0.2)), Vector3(-0.2 * scale, 0.0, 1.0 * scale))
	if kind == Kind.BOSS:
		var core := SphereMesh.new()
		core.radius = 0.18
		core.height = 0.36
		HsMeshKit.mesh_instance(_weapon, core, HsMeshKit.unshaded(Color(1.0, 0.5, 0.2), Color(1.0, 0.3, 0.08), 2.0), Vector3(0.0, 0.0, 0.32))
	if kind == Kind.SHIELD:
		var shield_root := Node3D.new()
		shield_root.name = "TowerShield"
		shield_root.scale = Vector3.ONE * (_model_scale / 1.06)
		add_child(shield_root)
		var disc := CylinderMesh.new()
		disc.top_radius = 0.55
		disc.bottom_radius = 0.5
		disc.height = 0.11
		disc.radial_segments = 18
		HsMeshKit.mesh_instance(shield_root, disc, HsMeshKit.lit_material(Color(0.3, 0.42, 0.48)), Vector3.ZERO, Vector3(PI * 0.5, 0.0, 0.0))
		var rim := TorusMesh.new()
		rim.inner_radius = 0.5
		rim.outer_radius = 0.57
		rim.rings = 24
		rim.ring_segments = 10
		HsMeshKit.mesh_instance(shield_root, rim, HsMeshKit.unshaded(Color(0.4, 0.85, 0.78), Color(0.3, 0.75, 0.7), 0.9), Vector3(0.0, 0.0, 0.06), Vector3(PI * 0.5, 0.0, 0.0))
		_weapon.set_meta("shield_root", shield_root)


func _build_telegraph() -> void:
	_telegraph_disc = MeshInstance3D.new()
	var disc := QuadMesh.new()
	disc.size = Vector2(2.0, 2.0)
	_telegraph_disc.mesh = disc
	_telegraph_disc_mat = StandardMaterial3D.new()
	_telegraph_disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_telegraph_disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_telegraph_disc_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_telegraph_disc_mat.albedo_texture = HsMeshKit.radial_texture(64, 1.2)
	_telegraph_disc_mat.albedo_color = Color(1.0, 0.42, 0.2, 0.0)
	_telegraph_disc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_telegraph_disc_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_telegraph_disc_mat.no_depth_test = true
	_telegraph_disc_mat.render_priority = 2
	_telegraph_disc.material_override = _telegraph_disc_mat
	_telegraph_disc.rotation.x = -PI * 0.5
	_telegraph_disc.position.y = 0.045
	_telegraph_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_telegraph_disc)

	_telegraph_ring = MeshInstance3D.new()
	_telegraph_ring.mesh = HsMeshKit.build_ring_mesh()
	_telegraph_ring_mat = HsMeshKit.additive_ring_material(Color(1.0, 0.5, 0.22, 0.0))
	_telegraph_ring.material_override = _telegraph_ring_mat
	_telegraph_ring.position.y = 0.05
	_telegraph_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_telegraph_ring)


func _build_health_bar() -> void:
	_health_root = Node3D.new()
	_health_root.name = "HealthBar"
	var bar_factor := clampf(_model_scale * 0.55, 1.0, 1.8)
	_bar_width = 1.05 * bar_factor
	_health_root.position = Vector3(0.0, 1.75 * _model_scale + 0.55, 0.0)
	add_child(_health_root)
	var back := QuadMesh.new()
	back.size = Vector2(_bar_width + 0.06, 0.11 * bar_factor + 0.05)
	var back_mat := HsMeshKit.unshaded(Color(0.05, 0.06, 0.07, 0.85))
	back_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	back_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	HsMeshKit.mesh_instance(_health_root, back, back_mat, Vector3.ZERO)
	_health_fill_mat = HsMeshKit.unshaded(Color(0.9, 0.48, 0.26, 0.95), Color(0.75, 0.32, 0.12), 0.7)
	_health_fill_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_health_fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_health_fill = MeshInstance3D.new()
	var fill := QuadMesh.new()
	fill.size = Vector2(_bar_width * 0.95, 0.07 * bar_factor)
	_health_fill.mesh = fill
	_health_fill.material_override = _health_fill_mat
	_health_fill.position = Vector3(0.0, 0.0, 0.01)
	_health_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_health_root.add_child(_health_fill)
	# Break 架势条：HP 条下方的细条，重击/完美闪避反击积累。
	_break_fill_mat = HsMeshKit.unshaded(Color(0.36, 0.86, 0.9, 0.9), Color(0.2, 0.7, 0.8), 0.5)
	_break_fill_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_break_fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_break_fill = MeshInstance3D.new()
	var break_quad := QuadMesh.new()
	break_quad.size = Vector2(_bar_width * 0.95, 0.035 * bar_factor)
	_break_fill.mesh = break_quad
	_break_fill.material_override = _break_fill_mat
	_break_fill.position = Vector3(0.0, -0.075 * bar_factor, 0.01)
	_break_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_break_fill.visible = false
	_health_root.add_child(_break_fill)
	var label := Label3D.new()
	label.text = display_name
	label.font = HsMeshKit.chinese_font()
	label.font_size = 34
	label.pixel_size = 0.010
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color(0.94, 0.91, 0.84)
	label.outline_size = 8
	label.outline_modulate = Color(0.03, 0.04, 0.05, 0.9)
	label.position.y = 0.2 * bar_factor
	_name_label = label
	_health_root.add_child(label)
	if kind == Kind.BOSS:
		_health_root.visible = false


# ------------------------------------------------------------------ 主循环

func _physics_process(delta: float) -> void:
	_flash_left = maxf(0.0, _flash_left - delta)
	_update_flash()
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	if broken_time > 0.0:
		broken_time = maxf(0.0, broken_time - delta)
		if broken_time <= 0.0:
			break_meter = 0.0
	elif break_meter > 0.0:
		break_meter = maxf(0.0, break_meter - BREAK_DECAY * delta)
	if kind == Kind.BOSS:
		_health_root.visible = false
	match state:
		State.SPAWN:
			state_time += delta
			_spawn_offset = maxf(0.0, _spawn_offset - delta * 2.2)
			model_root.position.y = -_spawn_offset
			if state_time >= 1.15:
				model_root.position.y = 0.0
				state = State.CHASE
		State.IDLE:
			state = State.CHASE
		State.CHASE:
			_process_chase(delta)
		State.WINDUP:
			_process_windup(delta)
		State.STRIKE:
			_process_strike(delta)
		State.RECOVER:
			state_time += delta
			if state_time >= _recover_time():
				state = State.CHASE
				state_time = 0.0
				attack_cooldown = _cooldown()
				_release_token()
				_hide_telegraph()
		State.STAGGER:
			state_time += delta
			stagger_time = maxf(0.0, stagger_time - delta)
			if stagger_time <= 0.0:
				riposte_open = false
				state = State.CHASE
				state_time = 0.0
				attack_cooldown = 0.4
		State.DEAD:
			_dead_time += delta
			model_root.position.y = lerpf(model_root.position.y, -0.9, clampf(delta * 1.6, 0.0, 1.0))
			if _dead_time > 2.2:
				visible = false
		_:
			pass
	if state != State.DEAD and state != State.SPAWN:
		if not is_on_floor():
			velocity.y -= 22.0 * delta
		else:
			velocity.y = -0.2
		move_and_slide()
	_clamp_position()
	_pose_weapon()
	_update_health_bar()


func _process_chase(delta: float) -> void:
	state_time += delta
	if game == null or game.player == null or not game.player.is_alive():
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var ppos := game.player.global_position
	var diff := ppos - global_position
	diff.y = 0.0
	var dist := diff.length()
	if dist > 0.01:
		var target_yaw := atan2(-diff.x, -diff.z)
		var turn := 2.6
		if kind == Kind.SHIELD:
			turn = 1.05
		elif kind == Kind.HEAVY:
			turn = 1.7
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * turn, 0.0, 1.0))
	if attack_cooldown > 0.0:
		velocity.x = 0.0
		velocity.z = 0.0
		return
	if dist > _choose_trigger_distance():
		var dir := diff / dist
		velocity.x = dir.x * move_speed * _speed_scale()
		velocity.z = dir.z * move_speed * _speed_scale()
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		if _acquire_token():
			_start_attack(_choose_attack())


func _process_windup(delta: float) -> void:
	state_time += delta
	windup_left -= delta
	velocity.x = 0.0
	velocity.z = 0.0
	if game != null and game.player != null:
		var diff := game.player.global_position - global_position
		diff.y = 0.0
		if diff.length() > 0.01:
			var target_yaw := atan2(-diff.x, -diff.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 1.5, 0.0, 1.0))
	var t := 1.0 - clampf(windup_left / maxf(windup_duration, 0.01), 0.0, 1.0)
	_update_telegraph(t)
	if windup_left <= 0.0:
		state = State.STRIKE
		state_time = 0.0
		_resolve_strike()
		_hide_telegraph()


func _process_strike(delta: float) -> void:
	state_time += delta
	velocity.x = 0.0
	velocity.z = 0.0
	if _combo_left > 0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_combo_timer = 0.3
			_combo_left -= 1
			_resolve_arc_hit(0.85)
	if state_time >= _strike_time():
		if _combo_left <= 0:
			state = State.RECOVER
			state_time = 0.0


func _start_attack(key: String) -> void:
	current_attack = key
	state = State.WINDUP
	state_time = 0.0
	var data: Dictionary = ATTACK_DATA[key]
	var windup: float = float(data["windup"]) * _windup_scale()
	windup_duration = windup
	windup_left = windup
	_phase_roar = key == "phase_roar"
	_play_anim(String(data["anim"]), windup + 0.35, 0.08)
	_show_telegraph(data)
	if _weapon_glow != null:
		_weapon_glow.emission_energy_multiplier = 2.6
	if game != null and game.hud != null:
		game.hud.push_threat("「%s」%s" % [display_name, String(data["label"])], bool(data["parryable"]))


func _resolve_strike() -> void:
	_hide_telegraph()
	if _weapon_glow != null:
		_weapon_glow.emission_energy_multiplier = 1.0
	var data: Dictionary = ATTACK_DATA[current_attack]
	if current_attack == "boss_dash":
		var ppos := game.player.global_position
		var diff := ppos - global_position
		diff.y = 0.0
		var dist := diff.length()
		if dist > 1.6:
			global_position += diff.normalized() * minf(4.6, dist - 1.4)
	if current_attack == "boss_combo":
		_combo_left = 2
		_combo_timer = 0.3
		_resolve_arc_hit(1.0)
		return
	if data.has("radius"):
		var radius := float(data["radius"])
		if game != null:
			game.fx.ring(global_position, Color(0.72, 0.5, 1.0), radius, 0.5)
			game.camera_shake(0.14)
		if game.player.global_position.distance_to(global_position) <= radius:
			var result: String = game.player_receive_attack(float(data["damage"]), global_position, bool(data["parryable"]), "aoe")
			if result == "parried":
				on_parried()
		return
	_resolve_arc_hit(1.0)


func _resolve_arc_hit(power: float) -> void:
	if game == null or game.player == null:
		return
	var data: Dictionary = ATTACK_DATA[current_attack]
	var range := float(data.get("range", 3.0))
	var half_angle := float(data.get("half_angle", 1.0))
	var diff := game.player.global_position - global_position
	diff.y = 0.0
	var dist := diff.length()
	if dist > range:
		return
	var forward := Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
	if dist > 0.05 and forward.dot(diff / dist) < cos(half_angle):
		return
	hits_landed += 1
	var result: String = game.player_receive_attack(float(data["damage"]) * power, global_position, bool(data["parryable"]), "melee")
	if game != null:
		game.fx.slash(global_position + forward * 1.4, rotation.y, Color(1.0, 0.55, 0.25), range, current_attack == "boss_slam")
	if result == "parried":
		on_parried()


func _choose_trigger_distance() -> float:
	var key := _peek_attack()
	return float(ATTACK_DATA[key].get("trigger", 4.0))


func _peek_attack() -> String:
	var sequence := _sequence()
	return String(sequence[attack_index % sequence.size()])


func _choose_attack() -> String:
	var key := _peek_attack()
	attack_index += 1
	return key


func _sequence() -> Array:
	if kind == Kind.SHIELD:
		return SHIELD_ATTACKS
	if kind == Kind.HEAVY:
		return HEAVY_ATTACKS
	match phase:
		2:
			return BOSS_SEQ_2
		3:
			return BOSS_SEQ_3
		_:
			return BOSS_SEQ_1


func _show_telegraph(data: Dictionary) -> void:
	var radius := 3.0
	if data.has("radius"):
		radius = float(data["radius"])
	else:
		radius = float(data.get("range", 3.0))
	var color := Color(1.0, 0.48, 0.2, 0.7) if bool(data["parryable"]) else Color(0.72, 0.42, 1.0, 0.85)
	_telegraph_disc.visible = true
	_telegraph_ring.visible = true
	_telegraph_disc.scale = Vector3(radius, radius, 1.0)
	_telegraph_ring.scale = Vector3(radius * 2.0, 1.0, radius * 2.0)
	_telegraph_disc_mat.albedo_color = Color(color.r, color.g, color.b, 0.08)
	_telegraph_ring_mat.albedo_color = Color(color.r, color.g, color.b, 0.18)


func _update_telegraph(t: float) -> void:
	var data: Dictionary = ATTACK_DATA[current_attack]
	var base := float(data.get("radius", data.get("range", 3.0)))
	var color := Color(1.0, 0.46, 0.14) if bool(data["parryable"]) else Color(0.66, 0.34, 1.0)
	var pulse := 0.75 + 0.25 * sin(t * 22.0)
	_telegraph_ring_mat.albedo_color = Color(color.r, color.g, color.b, (0.22 + 0.6 * t) * pulse)
	_telegraph_disc_mat.albedo_color = Color(color.r, color.g, color.b, 0.06 + 0.30 * t * pulse)
	var grow := 0.82 + 0.18 * t
	_telegraph_ring.scale = Vector3(base * 2.0 * grow, 1.0, base * 2.0 * grow)
	_telegraph_disc.scale = Vector3(base * grow, base * grow, 1.0)


func _hide_telegraph() -> void:
	_telegraph_disc.visible = false
	_telegraph_ring.visible = false


func _pose_weapon() -> void:
	if _weapon == null:
		return
	var forward := Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
	var right := Vector3(-forward.z, 0.0, forward.x)
	var yaw := rotation.y + 0.65
	var pitch := 0.98
	var up := 1.05 * _model_scale
	var side := 0.46 * _model_scale
	var front := 0.35 * _model_scale
	if kind == Kind.BOSS:
		# Boss 的巨刃斜持在右侧；前摇抬到肩后，命中帧向前下方横扫。
		yaw = rotation.y + 0.9
		pitch = 0.55
		up = 0.95 * _model_scale
		side = 0.72 * _model_scale
		front = 0.4 * _model_scale
		if state == State.WINDUP:
			var t := 1.0 - clampf(windup_left / maxf(windup_duration, 0.01), 0.0, 1.0)
			yaw = rotation.y + 0.45
			pitch = -0.15 - 0.3 * t
			up = 1.55 * _model_scale
			side = 0.72 * _model_scale
			front = 0.15 * _model_scale
		elif state == State.STRIKE:
			yaw = rotation.y - 0.25
			pitch = 1.05
			up = 0.9 * _model_scale
			side = 0.35 * _model_scale
			front = 0.95 * _model_scale
		elif state == State.STAGGER:
			pitch = 1.25
			up = 0.7 * _model_scale
			side = 0.8 * _model_scale
	else:
		if state == State.WINDUP:
			var t := 1.0 - clampf(windup_left / maxf(windup_duration, 0.01), 0.0, 1.0)
			yaw = rotation.y - 0.9
			pitch = -0.35 - 0.55 * t
			up = 1.25 * _model_scale
		elif state == State.STRIKE:
			yaw = rotation.y + 0.9
			pitch = 0.9
			up = 1.0 * _model_scale
		elif state == State.STAGGER:
			pitch = 1.2
			up = 0.9 * _model_scale
	var pos := global_position + Vector3.UP * up + right * side + forward * front
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	_weapon.global_transform = Transform3D(basis, pos)
	if _weapon.has_meta("shield_root"):
		var shield_root: Node3D = _weapon.get_meta("shield_root")
		var shield_pos := global_position + Vector3.UP * (1.02 * _model_scale) + right * -0.44 * _model_scale + forward * 0.35 * _model_scale
		var shield_yaw := rotation.y + 0.5
		if state == State.WINDUP:
			shield_yaw = rotation.y + 0.05
		shield_root.global_transform = Transform3D(Basis(Vector3.UP, shield_yaw) * Basis(Vector3.RIGHT, 0.12), shield_pos)


# ------------------------------------------------------------------ 受击 / 处决 / 相位

func take_damage(damage: float, poise_damage: float, source_pos: Vector3, heavy: bool) -> Dictionary:
	if kind == Kind.BOSS:
		_health_root.visible = false
	if state == State.DEAD or state == State.SPAWN:
		return {"damage": 0.0, "blocked": false, "killed": false}
	var broken := broken_time > 0.0
	var blocked := false
	var actual := damage * (BREAK_DAMAGE_MULT if broken else 1.0)
	if kind == Kind.SHIELD and state != State.STAGGER:
		var diff := source_pos - global_position
		diff.y = 0.0
		var forward := Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
		if diff.length() > 0.01 and forward.dot(diff.normalized()) > 0.05:
			blocked = true
			actual = damage * 0.12 * (BREAK_DAMAGE_MULT if broken else 1.0)
			poise_damage *= 0.25
	hp -= actual
	_flash_left = 0.13
	var killed := false
	if hp <= 0.0:
		hp = 0.0
		_die()
		return {"damage": actual, "blocked": blocked, "killed": true}
	if heavy:
		add_break(BREAK_HEAVY_GAIN)
	if kind == Kind.BOSS:
		poise += poise_damage
		if poise >= max_poise:
			poise = 0.0
			stagger(1.0)
		else:
			_check_phase()
	else:
		# 精英霸体：轻击不打断、不积累韧性；重击打断前摇并积累韧性。
		if heavy:
			poise += poise_damage
			if state == State.WINDUP or state == State.STRIKE:
				_interrupt_attack()
			if poise >= max_poise and state != State.STAGGER:
				poise = 0.0
				stagger(0.9)
	if break_meter >= BREAK_MAX and broken_time <= 0.0:
		_trigger_break()
	return {"damage": actual, "blocked": blocked, "killed": killed}


func add_break(amount: float) -> void:
	if state == State.DEAD or state == State.SPAWN or broken_time > 0.0:
		return
	break_meter = minf(BREAK_MAX, break_meter + amount)
	if break_meter >= BREAK_MAX:
		_trigger_break()


func _trigger_break() -> void:
	break_meter = BREAK_MAX
	broken_time = BREAK_DURATION
	stagger(BREAK_DURATION)
	if game != null:
		game.on_enemy_broken(self)


func _interrupt_attack() -> void:
	if state != State.WINDUP and state != State.STRIKE:
		return
	state = State.RECOVER
	state_time = 0.0
	attack_cooldown = _cooldown()
	_hide_telegraph()
	_release_token()
	if _weapon_glow != null:
		_weapon_glow.emission_energy_multiplier = 1.0


func take_execute_damage() -> void:
	if state == State.DEAD:
		return
	if kind == Kind.BOSS:
		hp -= 95.0
		_flash_left = 0.2
		poise = 0.0
		stagger_time = minf(stagger_time, 0.5)
		if hp <= 0.0:
			hp = 0.0
			_die()
		else:
			_check_phase()
	else:
		hp = 0.0
		_die()


func on_parried() -> void:
	if state == State.DEAD:
		return
	poise = 0.0
	stagger(2.3 if kind != Kind.BOSS else 1.65)
	_release_token()
	if game != null:
		game.hitstop(0.09)
		game.camera_shake(0.2)
		game.fx.ring(global_position + Vector3.UP * 1.1, Color(1.0, 0.72, 0.3), 1.6, 0.5)
		game.fx.sparks(global_position + Vector3.UP * 1.2, Color(1.0, 0.72, 0.32), 20, 5.5)


func stagger(duration: float) -> void:
	if state == State.DEAD:
		return
	state = State.STAGGER
	state_time = 0.0
	stagger_time = duration
	riposte_open = true
	_hide_telegraph()
	_release_token()
	_play_anim("Hit_A", 0.3, 0.06)


func _check_phase() -> void:
	if kind != Kind.BOSS:
		return
	var ratio := hp / max_hp
	var target := 1
	if ratio <= 0.33:
		target = 3
	elif ratio <= 0.66:
		target = 2
	if target > phase:
		phase = target
		phase_changed.emit(phase)
		if game != null:
			game.on_boss_phase(phase)
		poise = 0.0
		_acquire_token()
		_start_attack("phase_roar")


func _die() -> void:
	state = State.DEAD
	state_time = 0.0
	_dead_time = 0.0
	riposte_open = false
	_hide_telegraph()
	_release_token()
	collision_layer = 0
	collision_mask = 0
	if _health_root != null:
		_health_root.visible = false
	_play_anim("Death_A", 1.4, 0.08)
	died.emit()
	if game != null:
		game.on_enemy_died(self)


# ------------------------------------------------------------------ 辅助

func _acquire_token() -> bool:
	if kind == Kind.BOSS and _phase_roar:
		return true
	if game == null:
		return false
	if token_held:
		return true
	if game.request_attack_token(self):
		token_held = true
		return true
	return false


func _release_token() -> void:
	if token_held and game != null:
		game.release_attack_token(self)
	token_held = false


func _recover_time() -> float:
	if kind == Kind.BOSS:
		return 0.75 if phase >= 3 else (0.85 if phase == 2 else 1.0)
	return 0.85 if kind == Kind.SHIELD else 1.05


func _cooldown() -> float:
	if kind == Kind.BOSS:
		return 0.6 if phase >= 3 else (0.8 if phase == 2 else 1.1)
	return 1.25 if kind == Kind.SHIELD else 1.5


func _strike_time() -> float:
	if current_attack == "boss_combo":
		return 1.05
	return 0.38


func _windup_scale() -> float:
	if kind != Kind.BOSS:
		return 1.0
	if phase >= 3:
		return 0.8
	if phase == 2:
		return 0.9
	return 1.0


func _speed_scale() -> float:
	if kind != Kind.BOSS:
		return 1.0
	if phase >= 3:
		return 1.3
	if phase == 2:
		return 1.15
	return 1.0


func _clamp_position() -> void:
	var flat := Vector2(global_position.x, global_position.z)
	if flat.length() > 18.6:
		flat = flat.normalized() * 18.6
		global_position.x = flat.x
		global_position.z = flat.y


func _play_anim(clip: String, desired_duration: float, fade: float = 0.08, loop: bool = false) -> void:
	if anim == null or not anim.has_animation(clip):
		return
	var length := anim.get_animation(clip).length
	var speed := 1.0
	if desired_duration > 0.001 and length > 0.001:
		speed = length / desired_duration
	anim.speed_scale = 1.0
	anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	anim.play(clip, fade, clampf(speed, 0.2, 4.0))
	_current_anim = clip


func _update_health_bar() -> void:
	if _health_root == null:
		return
	if kind == Kind.BOSS:
		_health_root.visible = false
		return
	if state == State.DEAD:
		_health_root.visible = false
		return
	var ratio := clampf(hp / max_hp, 0.0, 1.0)
	_health_fill.scale.x = maxf(0.001, ratio)
	_health_fill.position.x = -_bar_width * 0.475 * (1.0 - ratio)
	if broken_time > 0.0:
		_health_fill_mat.albedo_color = Color(0.95, 0.78, 0.4, 0.98)
	elif state == State.STAGGER:
		_health_fill_mat.albedo_color = Color(0.55, 0.9, 1.0, 0.98)
	else:
		_health_fill_mat.albedo_color = Color(0.9, 0.48, 0.26, 0.95)
	var break_ratio := clampf(break_meter / BREAK_MAX, 0.0, 1.0)
	_break_fill.visible = break_ratio > 0.01
	_break_fill.scale.x = maxf(0.001, break_ratio)
	_break_fill.position.x = -_bar_width * 0.475 * (1.0 - break_ratio)
	_break_fill_mat.albedo_color = Color(0.95, 0.82, 0.42, 0.95) if broken_time > 0.0 else Color(0.36, 0.86, 0.9, 0.9)
	if _name_label != null:
		if broken_time > 0.0:
			_name_label.text = "%s · 破防" % display_name
		elif state == State.STAGGER:
			_name_label.text = "%s · 失衡" % display_name
		else:
			_name_label.text = display_name


func _update_flash() -> void:
	for i in _base_materials.size():
		var material := _base_materials[i]
		if _flash_left > 0.0:
			material.emission_enabled = true
			material.emission = Color(1.0, 0.92, 0.7)
			material.emission_energy_multiplier = 1.4
		else:
			material.emission = _base_emissions[i]
			material.emission_energy_multiplier = _base_energy[i]


func is_alive() -> bool:
	return state != State.DEAD and hp > 0.0


func is_staggered() -> bool:
	return state == State.STAGGER and riposte_open


func is_boss() -> bool:
	return kind == Kind.BOSS


func threat_hint() -> Dictionary:
	if state != State.WINDUP:
		return {}
	var data: Dictionary = ATTACK_DATA[current_attack]
	var parryable := bool(data["parryable"])
	return {
		"text": String(data["label"]),
		"sub": "右键弹反 · 空格翻滚" if parryable else "不可弹反 · 空格翻滚闪避",
		"parryable": parryable,
	}


func debug_set_hp(ratio: float) -> void:
	hp = clampf(ratio, 0.01, 1.0) * max_hp
	_check_phase()


func debug_force_attack(key: String) -> void:
	if not ATTACK_DATA.has(key):
		return
	_acquire_token()
	_start_attack(key)


func _all_nodes(node: Node) -> Array:
	var result: Array = []
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		result.append(current)
		for child in current.get_children():
			stack.append(child)
	return result


func _add_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = pos
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance
