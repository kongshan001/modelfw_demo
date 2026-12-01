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
var _base_materials: Array[Material] = []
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
	_build_ornaments()
	_build_weapon()
	_build_telegraph()
	_build_health_bar()
	# 接触影 0.6–0.8× 足印（P0-2）；Boss/精英 1.4× 椭圆。
	var shadow_size := (2.5 if kind != Kind.BOSS else 3.9) * body_scale
	var shadow := HsMeshKit.blob_shadow(self, shadow_size)
	if kind == Kind.BOSS:
		shadow.scale = Vector3(1.18, 1.0, 0.92)
	elif kind != Kind.BOSS:
		shadow.scale = Vector3(1.1, 1.0, 1.0)
	state = State.SPAWN
	state_time = 0.0
	_spawn_offset = 1.6
	_play_anim("Idle", 0.001, 0.0, true)


# ------------------------------------------------------------------ 外观

func _build_model() -> void:
	model_root = Node3D.new()
	model_root.name = "ModelRoot"
	model_root.rotation.y = PI
	if kind == Kind.HEAVY:
		# P0-1 重骸：驼背前倾 12°（0.21rad），上半身三角形。
		model_root.rotation.x = 0.21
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
	var hidden := ["1H_Crossbow", "2H_Crossbow", "Throwable", "Knife_Offhand"]
	if kind == Kind.SHIELD:
		hidden += ["1H_Sword", "2H_Sword", "1H_Sword_Offhand", "Knight_Cape", "2H_Axe"]
	elif kind == Kind.HEAVY:
		hidden += ["Knife", "Round_Shield", "Badge_Shield", "Rectangle_Shield", "Spike_Shield", "Rogue_Cape"]
	else:
		hidden += ["2H_Staff", "1H_Wand", "Spellbook", "Spellbook_open", "Mage_Hat"]
	var iron := {
		"dark": Color(0.020, 0.035, 0.043), "mid": HsMeshKit.PAL_IRON,
		"light": Color(0.31, 0.42, 0.46), "rim": HsMeshKit.PAL_EMBER_TEAL,
		"rim_strength": 0.55, "emissive": 0.05,
	}
	var bone := {
		"dark": Color(0.24, 0.22, 0.18), "mid": HsMeshKit.PAL_BONE,
		"light": Color(0.93, 0.90, 0.83), "rim": HsMeshKit.PAL_DANGER,
		"rim_strength": 0.3, "emissive": 0.03,
	}
	var rust := {
		"dark": Color(0.055, 0.030, 0.022), "mid": Color(0.29, 0.18, 0.13),
		"light": Color(0.56, 0.47, 0.38), "rim": HsMeshKit.PAL_DANGER,
		"rim_strength": 0.4, "emissive": 0.04,
	}
	var ink := {
		"dark": Color(0.015, 0.018, 0.026), "mid": Color(0.086, 0.102, 0.133),
		"light": Color(0.16, 0.19, 0.25), "rim": HsMeshKit.PAL_PURPLE,
		"rim_strength": 0.7, "emissive": 0.10,
	}
	for node in _all_nodes(model):
		if node is MeshInstance3D:
			var mesh_instance := node as MeshInstance3D
			mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var node_name := String(mesh_instance.name)
			if hidden.has(node_name):
				mesh_instance.visible = false
				continue
			if mesh_instance.mesh == null:
				continue
			var palette: Dictionary = iron
			match kind:
				Kind.SHIELD:
					# 铁青 #2b3a42：头盔/甲片偏冷，眼缝与盔缨由 Ornaments 发光。
					palette = iron if node_name != "Knight_Head" else {
						"dark": Color(0.04, 0.06, 0.07), "mid": Color(0.20, 0.27, 0.30),
						"light": Color(0.38, 0.48, 0.52), "rim": HsMeshKit.PAL_EMBER_TEAL,
						"rim_strength": 0.6, "emissive": 0.06,
					}
				Kind.HEAVY:
					# 锈铁/骨：布/兜帽用暗青，甲片用锈铁，肩刺/胸甲由 Ornaments 骨白。
					if node_name == "Rogue_Head_Hooded":
						palette = {
							"dark": Color(0.030, 0.055, 0.052), "mid": Color(0.12, 0.19, 0.18),
							"light": Color(0.25, 0.34, 0.31), "rim": HsMeshKit.PAL_DANGER,
							"rim_strength": 0.45, "emissive": 0.04,
						}
					elif node_name == "Rogue_Body":
						palette = rust
					else:
						palette = iron
				Kind.BOSS:
					# 近黑体色 #161a22 + 王火青紫 rim；冠/锚/下摆承担身份。
					palette = ink
			for index in mesh_instance.mesh.get_surface_count():
				var source := mesh_instance.get_active_material(index) as StandardMaterial3D
				if source == null:
					continue
				var mat := HsMeshKit.character_material(source.albedo_texture, palette)
				mesh_instance.set_surface_override_material(index, mat)
				_base_materials.append(mat)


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


func _build_ornaments() -> void:
	# P0-1 身份层：用程序化原创 mesh parts 给精英/Boss 专属剪影。
	# 每个角色最多 2 个合批 mesh（实体 + 发光），不随部件数增加 draw call。
	var root := Node3D.new()
	root.name = "IdentityOrnaments"
	model_root.add_child(root)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glow_st := SurfaceTool.new()
	glow_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bone := HsMeshKit.PAL_BONE
	var bone_hi := HsMeshKit.PAL_BONE_HI
	var iron := HsMeshKit.PAL_IRON
	var ink := Color(0.05, 0.07, 0.08)
	match kind:
		Kind.SHIELD:
			# 肩甲 1.25× + 盔缨 + 眼缝余烬青；剪影=移动的墙。
			for sx in [-1.0, 1.0]:
				var pad_basis := Basis(Vector3.UP, 0.0) * Basis(Vector3.BACK, -0.22 * sx)
				HsMeshKit.add_box_basis(st, Vector3(0.33 * sx, 1.30, 0.0), pad_basis, Vector3(0.40, 0.15, 0.34), iron * 1.18)
				HsMeshKit.add_box_basis(st, Vector3(0.36 * sx, 1.38, 0.0), pad_basis, Vector3(0.42, 0.035, 0.36), bone)
				HsMeshKit.add_box_basis(st, Vector3(0.40 * sx, 1.44, 0.0), pad_basis, Vector3(0.10, 0.16, 0.10), bone_hi)
			# 盔缨：5 片骨白/余烬青冠羽（在俯视与近景都在头顶形成破形）
			for i in 5:
				var t := float(i) / 4.0
				var h := 0.34 + 0.14 * sin(t * PI)
				var tilt := -0.55 + 1.1 * t
				var tip_pos := Vector3(-0.16 + 0.08 * float(i), 1.74 + h * 0.5, 0.02)
				HsMeshKit.add_box_basis(st, tip_pos, Basis(Vector3.BACK, tilt), Vector3(0.05, h, 0.12), bone if i % 2 == 0 else bone * 0.75)
				HsMeshKit.add_box_basis(glow_st, tip_pos + Basis(Vector3.BACK, tilt) * Vector3(0.0, h * 0.5 + 0.03, 0.0),
					Basis(Vector3.BACK, tilt), Vector3(0.04, 0.07, 0.08), HsMeshKit.PAL_EMBER_TEAL_HI)
			HsMeshKit.add_box_basis(st, Vector3(0.0, 1.58, 0.205), Basis(), Vector3(0.26, 0.04, 0.025), ink)
			HsMeshKit.add_box_basis(glow_st, Vector3(0.0, 1.58, 0.215), Basis(), Vector3(0.20, 0.022, 0.01), HsMeshKit.PAL_EMBER_TEAL_HI)
		Kind.HEAVY:
			# 上半身三角形：巨肩骨刺 + 背脊板 + 骨白胸甲
			for sx in [-1.0, 1.0]:
				HsMeshKit.add_box_basis(st, Vector3(0.42 * sx, 1.28, 0.0), Basis(Vector3.BACK, -0.28 * sx), Vector3(0.34, 0.18, 0.30), iron)
				for i in 3:
					var t := float(i)
					HsMeshKit.add_box_basis(st, Vector3((0.42 + 0.09 * t) * sx, 1.44 + 0.10 * t, -0.02),
						Basis(Vector3.BACK, (0.45 + 0.18 * t) * -sx), Vector3(0.07, 0.32 + 0.10 * t, 0.07), bone * (0.92 + 0.03 * t))
			for i in 4:
				HsMeshKit.add_box_basis(st, Vector3(0.0, 1.20 + 0.16 * float(i), -0.24), Basis(Vector3.RIGHT, 0.35), Vector3(0.26, 0.08, 0.16), bone * 0.85)
			HsMeshKit.add_box_basis(st, Vector3(0.0, 1.06, 0.24), Basis(), Vector3(0.34, 0.42, 0.05), bone * 0.86)
			HsMeshKit.add_box_basis(st, Vector3(0.0, 0.83, 0.24), Basis(), Vector3(0.16, 0.10, 0.05), bone * 0.7)
			HsMeshKit.add_box_basis(st, Vector3(0.0, 1.62, 0.20), Basis(), Vector3(0.22, 0.035, 0.02), ink)
			HsMeshKit.add_box_basis(glow_st, Vector3(0.0, 1.62, 0.215), Basis(), Vector3(0.16, 0.02, 0.01), HsMeshKit.PAL_DANGER)
		Kind.BOSS:
			# 破布/海藻下摆：10 条从腰部垂到膝下的碎布，破坏直立轮廓。
			for i in 10:
				var a := float(i) / 10.0 * TAU
				var len := 0.45 + 0.34 * absf(sin(float(i) * 2.1 + 0.7))
				var basis := Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, 0.12)
				var cloth_col := ink.lerp(HsMeshKit.PAL_EMBER_TEAL_DEEP, 0.25 + 0.25 * float(i % 3))
				HsMeshKit.add_box_basis(st, Vector3(cos(a) * 0.34, 0.86 - len * 0.5, sin(a) * 0.30), basis, Vector3(0.20, len, 0.035), cloth_col)
				HsMeshKit.add_box_basis(st, Vector3(cos(a) * 0.34, 0.86 - len + 0.02, sin(a) * 0.30), basis, Vector3(0.14, 0.08, 0.03), bone * 0.95)
			# 肩部珊瑚板 + 背鳍 + 胸口王火符
			for sx in [-1.0, 1.0]:
				HsMeshKit.add_box_basis(st, Vector3(0.46 * sx, 1.30, 0.0), Basis(Vector3.BACK, -0.30 * sx), Vector3(0.46, 0.20, 0.40), ink * 1.5)
				for i in 3:
					HsMeshKit.add_box_basis(st, Vector3((0.50 + 0.06 * float(i)) * sx, 1.44 + 0.11 * float(i), -0.04),
						Basis(Vector3.BACK, (0.5 + 0.15 * float(i)) * -sx), Vector3(0.06, 0.34 + 0.12 * float(i), 0.06), bone)
			for i in 5:
				HsMeshKit.add_box_basis(st, Vector3(0.0, 1.20 + 0.18 * float(i), -0.30 - 0.03 * float(i)),
					Basis(Vector3.RIGHT, 0.4), Vector3(0.10, 0.34 - 0.03 * float(i), 0.20), bone * (0.75 + 0.04 * float(i)))
			# 破布披风（背后 3 条长条）
			for i in 3:
				var cx := -0.24 + 0.24 * float(i)
				HsMeshKit.add_box_basis(st, Vector3(cx, 1.05, -0.36), Basis(Vector3.RIGHT, 0.10) * Basis(Vector3.BACK, cx * 0.5),
					Vector3(0.22, 1.05 - 0.14 * absf(float(i) - 1.0), 0.03), ink * 1.2)
			HsMeshKit.add_box_basis(st, Vector3(0.0, 1.33, 0.40), Basis(), Vector3(0.16, 0.32, 0.03), ink)
			HsMeshKit.add_box_basis(glow_st, Vector3(0.0, 1.33, 0.425), Basis(), Vector3(0.04, 0.24, 0.015), HsMeshKit.PAL_PURPLE)
			HsMeshKit.add_box_basis(glow_st, Vector3(0.0, 1.33, 0.43), Basis(), Vector3(0.12, 0.035, 0.015), HsMeshKit.PAL_PURPLE)
			# 骨白眉骨/下颌，让黑脸读作“骸王面具”而不是法师兜帽
			HsMeshKit.add_box_basis(st, Vector3(0.0, 1.75, 0.395), Basis(), Vector3(0.38, 0.05, 0.06), bone * 0.92)
			HsMeshKit.add_box_basis(st, Vector3(0.0, 1.56, 0.385), Basis(), Vector3(0.22, 0.11, 0.05), bone * 0.78)
			HsMeshKit.add_box_basis(st, Vector3(0.0, 1.67, 0.405), Basis(), Vector3(0.34, 0.06, 0.02), ink)
			HsMeshKit.add_box_basis(glow_st, Vector3(0.0, 1.67, 0.42), Basis(), Vector3(0.30, 0.035, 0.012), HsMeshKit.PAL_PURPLE)
			for sx in [-1.0, 1.0]:
				HsMeshKit.add_box_basis(glow_st, Vector3(0.09 * sx, 1.69, 0.425), Basis(), Vector3(0.055, 0.055, 0.012), HsMeshKit.PAL_PURPLE)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "OrnamentMesh"
	mesh_instance.mesh = st.commit()
	mesh_instance.material_override = HsMeshKit.vertex_color_material_double()
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh_instance)
	var glow_color := HsMeshKit.PAL_EMBER_TEAL
	if kind == Kind.BOSS:
		glow_color = HsMeshKit.PAL_PURPLE
	elif kind == Kind.HEAVY:
		glow_color = HsMeshKit.PAL_DANGER
	var glow_mat := HsMeshKit.unshaded(Color.WHITE, glow_color, 1.7)
	glow_mat.vertex_color_use_as_albedo = true
	glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var glow_instance := MeshInstance3D.new()
	glow_instance.name = "OrnamentGlow"
	glow_instance.mesh = glow_st.commit()
	glow_instance.material_override = glow_mat
	glow_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glow_instance)


func _build_crown() -> void:
	# P0-1 Boss 专属剪影：珊瑚王冠 7 根 + 分叉，总宽 ≥1.6× 肩宽（局部 ~1.9 vs 肩 0.92）。
	# 骨白 #c9c1ab + 王火青紫 #b06bff 尖端；全部合批成 2 个 mesh。
	var crown := Node3D.new()
	crown.name = "CoralCrown"
	crown.position = Vector3(0.0, 1.90, 0.0)
	model_root.add_child(crown)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glow_st := SurfaceTool.new()
	glow_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bone := HsMeshKit.PAL_BONE
	var bone_hi := HsMeshKit.PAL_BONE_HI
	# 冠环基座（贴住头顶，不再是悬空栅栏）
	HsMeshKit.add_box_basis(st, Vector3(0.0, 0.02, 0.0), Basis(), Vector3(0.92, 0.10, 0.70), bone * 0.58)
	HsMeshKit.add_box_basis(st, Vector3(0.0, 0.08, 0.0), Basis(), Vector3(0.80, 0.035, 0.62), bone_hi * 0.85)
	for i in 7:
		var a := float(i) / 7.0 * TAU + 0.16
		var base := Vector3(sin(a) * 0.58, 0.10, cos(a) * 0.42)
		var axis := Vector3(cos(a), 0.0, -sin(a))
		var height := 0.64 + 0.30 * (0.5 + 0.5 * sin(float(i) * 2.2 + 0.8))
		var lean := 0.72 + 0.14 * (float(i % 3) / 2.0)
		var basis := Basis(axis, lean)
		# 3 段渐细（粗枝珊瑚）
		var seg_h := height / 3.0
		for s in 3:
			var w := 0.15 - 0.028 * float(s)
			var center := base + basis * Vector3(0.0, seg_h * (float(s) + 0.5), 0.0)
			HsMeshKit.add_box_basis(st, center, basis, Vector3(w, seg_h, w), bone * (0.96 - 0.05 * float(s)))
		var tip := base + basis * Vector3(0.0, height + 0.035, 0.0)
		HsMeshKit.add_box_basis(glow_st, tip, basis, Vector3(0.07, 0.10, 0.07), HsMeshKit.PAL_PURPLE)
		# 珊瑚分叉：4 根 + 1 个侧枝
		if i % 2 == 0:
			var frac := 0.52
			var fork_base := base + basis * Vector3(0.0, height * frac, 0.0)
			var side_axis := Vector3(0.0, 1.0, 0.0).cross(axis).normalized()
			var fork_basis := Basis(axis, lean) * Basis(side_axis, 0.70 * (1.0 if i % 4 == 0 else -1.0))
			var fork_h := 0.20
			HsMeshKit.add_box_basis(st, fork_base + fork_basis * Vector3(0.0, fork_h * 0.5, 0.0), fork_basis, Vector3(0.08, fork_h, 0.08), bone_hi * 0.9)
			HsMeshKit.add_box_basis(glow_st, fork_base + fork_basis * Vector3(0.0, fork_h + 0.02, 0.0), fork_basis, Vector3(0.045, 0.07, 0.045), HsMeshKit.PAL_PURPLE)
	var crown_mesh := MeshInstance3D.new()
	crown_mesh.name = "CrownBone"
	crown_mesh.mesh = st.commit()
	crown_mesh.material_override = HsMeshKit.vertex_color_material_double()
	crown_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crown.add_child(crown_mesh)
	var glow_mat := HsMeshKit.unshaded(Color.WHITE, HsMeshKit.PAL_PURPLE, 2.2)
	glow_mat.vertex_color_use_as_albedo = true
	glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var crown_glow := MeshInstance3D.new()
	crown_glow.name = "CrownFire"
	crown_glow.mesh = glow_st.commit()
	crown_glow.material_override = glow_mat
	crown_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crown.add_child(crown_glow)
	# 王火光环（1 dc，Boss 专用）
	var halo := TorusMesh.new()
	halo.inner_radius = 0.58
	halo.outer_radius = 0.63
	halo.rings = 28
	halo.ring_segments = 10
	var halo_mat := HsMeshKit.unshaded(HsMeshKit.PAL_PURPLE, HsMeshKit.PAL_PURPLE, 1.4)
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.albedo_color = Color(HsMeshKit.PAL_PURPLE.r, HsMeshKit.PAL_PURPLE.g, HsMeshKit.PAL_PURPLE.b, 0.35)
	HsMeshKit.mesh_instance(crown, halo, halo_mat, Vector3(0.0, 0.40, -0.12), Vector3(PI * 0.5, 0.0, 0.0))


func _build_weapon() -> void:
	# P0-1：重骸巨械 1.6× 身高；Boss 锚形巨剑 ≥1.3× 身高（非对称）；
	# 盾骸卫改用 1.2m 局部（≈2.6m 世界）楔形塔盾。武器实体/发光各合批 1 mesh。
	_weapon = Node3D.new()
	_weapon.name = "EnemyWeapon"
	add_child(_weapon)
	var body_st := SurfaceTool.new()
	body_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glow_st := SurfaceTool.new()
	glow_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steel := Color(0.34, 0.37, 0.40)
	var bone := HsMeshKit.PAL_BONE
	var ember := HsMeshKit.PAL_DANGER
	var glow_color := HsMeshKit.PAL_DANGER
	if kind == Kind.SHIELD:
		steel = HsMeshKit.PAL_IRON * 1.2
		ember = HsMeshKit.PAL_EMBER_TEAL
		glow_color = HsMeshKit.PAL_EMBER_TEAL
	elif kind == Kind.BOSS:
		steel = Color(0.20, 0.22, 0.26)
		glow_color = HsMeshKit.PAL_PURPLE
	var along_z := Basis(Vector3.RIGHT, PI * 0.5)
	if kind == Kind.BOSS:
		# ---- 锚形巨剑：总长 ~3.35 局部（世界 ≈1.8× 身高），非对称双锚爪 ----
		HsMeshKit.add_box_basis(body_st, Vector3(0.0, 0.0, 0.90), along_z, Vector3(0.085, 3.0, 0.085), steel)
		for gz in [-0.18, 0.04, 0.26]:
			HsMeshKit.add_box_basis(body_st, Vector3(0.0, 0.0, gz), along_z, Vector3(0.13, 0.14, 0.13), HsMeshKit.PAL_BONE * 0.55)
		# 锚横杆
		HsMeshKit.add_box_basis(body_st, Vector3(0.0, 0.0, 0.30), Basis(), Vector3(1.45, 0.10, 0.16), steel * 1.25)
		HsMeshKit.add_box_basis(body_st, Vector3(0.0, 0.0, 0.37), Basis(), Vector3(1.20, 0.03, 0.04), bone * 0.75)
		# 尾部锚环（6 段）
		for i in 6:
			var a := float(i) / 6.0 * TAU
			var b := Basis(Vector3.BACK, a)
			HsMeshKit.add_box_basis(body_st, Vector3(cos(a) * 0.16, sin(a) * 0.16, -0.62), b, Vector3(0.06, 0.16, 0.06), steel * 1.4)
		# 一侧大锚爪 + 一侧小锚爪（非对称）
		var arm_big := Basis(Vector3.UP, 0.72)
		var arm_small := Basis(Vector3.UP, -0.48)
		HsMeshKit.add_box_basis(body_st, Vector3(0.65, 0.0, 2.10), arm_big * along_z, Vector3(0.16, 1.15, 0.30), steel * 1.05)
		HsMeshKit.add_box_basis(body_st, Vector3(-0.46, 0.0, 2.05), arm_small * along_z, Vector3(0.14, 0.85, 0.26), steel * 0.95)
		# 爪尖（bone 高光）
		HsMeshKit.add_box_basis(body_st, Vector3(0.94, 0.0, 2.62), Basis(), Vector3(0.10, 0.34, 0.28), bone * 0.8)
		HsMeshKit.add_box_basis(body_st, Vector3(-0.68, 0.0, 2.42), Basis(), Vector3(0.09, 0.26, 0.24), bone * 0.75)
		# 中央剑尖
		HsMeshKit.add_box_basis(body_st, Vector3(0.0, 0.0, 2.55), Basis(), Vector3(0.14, 0.26, 0.62), steel * 1.1)
		HsMeshKit.add_box_basis(body_st, Vector3(0.0, 0.0, 2.92), Basis(), Vector3(0.08, 0.16, 0.20), bone * 0.9)
		# 王火刃线
		HsMeshKit.add_box_basis(glow_st, Vector3(0.10, 0.0, 1.55), along_z, Vector3(0.028, 2.2, 0.028), HsMeshKit.PAL_PURPLE)
		HsMeshKit.add_box_basis(glow_st, Vector3(0.94, 0.0, 2.64), Basis(), Vector3(0.05, 0.12, 0.30), HsMeshKit.PAL_PURPLE)
		HsMeshKit.add_box_basis(glow_st, Vector3(0.0, 0.0, 2.98), Basis(), Vector3(0.05, 0.08, 0.12), HsMeshKit.PAL_PURPLE)
	elif kind == Kind.HEAVY:
		# ---- 裂地巨械：总长 ~2.9 局部 = 1.6× 身高；双握把 + 巨斧/锤头 ----
		HsMeshKit.add_box_basis(body_st, Vector3(0.0, 0.0, 0.85), along_z, Vector3(0.10, 2.7, 0.10), HsMeshKit.PAL_BONE * 0.55)
		for gz in [0.0, 0.55, 1.10]:
			HsMeshKit.add_box_basis(body_st, Vector3(0.0, 0.0, gz), along_z, Vector3(0.15, 0.16, 0.15), steel * 1.3)
		# 锤头
		HsMeshKit.add_box_basis(body_st, Vector3(0.0, 0.0, 2.05), Basis(), Vector3(0.72, 0.52, 0.62), steel * 1.2)
		HsMeshKit.add_box_basis(body_st, Vector3(0.48, 0.0, 2.05), Basis(Vector3.BACK, 0.18), Vector3(0.42, 0.92, 0.10), steel * 0.9)
		HsMeshKit.add_box_basis(body_st, Vector3(-0.48, 0.0, 2.05), Basis(Vector3.BACK, -0.18), Vector3(0.30, 0.66, 0.10), steel * 0.8)
		# 骨刺
		for i in 4:
			var sx := -0.30 + 0.20 * float(i)
			HsMeshKit.add_box_basis(body_st, Vector3(sx, 0.28, 2.05), Basis(Vector3.RIGHT, -0.18), Vector3(0.07, 0.26, 0.07), bone)
		HsMeshKit.add_box_basis(body_st, Vector3(0.0, 0.0, 2.42), Basis(), Vector3(0.14, 0.20, 0.20), bone)
		HsMeshKit.add_box_basis(glow_st, Vector3(0.0, 0.28, 2.05), Basis(), Vector3(0.60, 0.055, 0.55), HsMeshKit.PAL_DANGER)
		HsMeshKit.add_box_basis(glow_st, Vector3(0.63, 0.0, 2.05), Basis(), Vector3(0.04, 0.62, 0.04), HsMeshKit.PAL_DANGER)
	else:
		# ---- 盾骸卫短剑 ----
		HsMeshKit.add_box_basis(body_st, Vector3(0.0, 0.0, 0.55), along_z, Vector3(0.10, 1.3, 0.10), steel)
		HsMeshKit.add_box_basis(body_st, Vector3(0.0, 0.0, 0.20), Basis(), Vector3(0.46, 0.09, 0.13), bone * 0.75)
		HsMeshKit.add_box_basis(body_st, Vector3(0.0, 0.0, 1.12), Basis(), Vector3(0.20, 0.06, 0.62), steel * 1.1)
		HsMeshKit.add_box_basis(glow_st, Vector3(0.10, 0.0, 0.86), along_z, Vector3(0.03, 1.0, 0.03), HsMeshKit.PAL_EMBER_TEAL_HI)
	# 武器挂在 self（非 model_root）上：几何放在按模型缩放的子节点里，
	# 姿态仍由 _pose_weapon 控制整体 transform。
	var geo := Node3D.new()
	geo.name = "WeaponGeo"
	geo.scale = Vector3.ONE * _model_scale
	_weapon.add_child(geo)
	var body_mesh := MeshInstance3D.new()
	body_mesh.name = "WeaponBody"
	body_mesh.mesh = body_st.commit()
	body_mesh.material_override = HsMeshKit.vertex_color_material_double()
	body_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geo.add_child(body_mesh)
	_weapon_glow = HsMeshKit.unshaded(Color.WHITE, glow_color, 1.3)
	_weapon_glow.vertex_color_use_as_albedo = true
	_weapon_glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	var glow_mesh := MeshInstance3D.new()
	glow_mesh.name = "WeaponGlow"
	glow_mesh.mesh = glow_st.commit()
	glow_mesh.material_override = _weapon_glow
	glow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geo.add_child(glow_mesh)
	if kind == Kind.SHIELD:
		_build_tower_shield()


func _build_tower_shield() -> void:
	# 楔形塔盾：局部 1.2m 高 → 世界 ≈2.6m（≈1.5× 玩家、0.63× 精英体高），读作“移动的墙”。
	var shield_root := Node3D.new()
	shield_root.name = "TowerShield"
	shield_root.scale = Vector3.ONE * (_model_scale / 1.06)
	add_child(shield_root)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glow_st := SurfaceTool.new()
	glow_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var iron := HsMeshKit.PAL_IRON * 1.25
	var bone := HsMeshKit.PAL_BONE
	var points := [
		Vector2(-0.62, 0.76), Vector2(0.62, 0.76), Vector2(0.76, 0.34),
		Vector2(0.48, -0.46), Vector2(0.0, -0.86), Vector2(-0.48, -0.46), Vector2(-0.76, 0.34),
	]
	HsMeshKit.add_prism_panel(st, points, 0.08, -0.08, iron, bone * 0.6)
	# 中脊 + 横向加强筋 + 尖底
	HsMeshKit.add_box_basis(st, Vector3(0.0, 0.0, 0.095), Basis(), Vector3(0.12, 1.58, 0.05), HsMeshKit.PAL_BONE * 0.65)
	HsMeshKit.add_box_basis(st, Vector3(0.0, 0.40, 0.095), Basis(), Vector3(1.16, 0.06, 0.045), bone * 0.85)
	HsMeshKit.add_box_basis(st, Vector3(0.0, -0.30, 0.095), Basis(), Vector3(0.94, 0.06, 0.045), bone * 0.75)
	HsMeshKit.add_box_basis(st, Vector3(0.0, -0.82, 0.095), Basis(Vector3.BACK, 0.0), Vector3(0.17, 0.30, 0.06), bone * 0.9)
	# 眼形徽记（余烬青）
	HsMeshKit.add_box_basis(glow_st, Vector3(0.0, 0.16, 0.105), Basis(), Vector3(0.30, 0.055, 0.02), HsMeshKit.PAL_EMBER_TEAL_HI)
	HsMeshKit.add_box_basis(glow_st, Vector3(0.0, 0.16, 0.11), Basis(Vector3.BACK, 0.5), Vector3(0.035, 0.16, 0.02), HsMeshKit.PAL_EMBER_TEAL)
	var panel := MeshInstance3D.new()
	panel.name = "ShieldPanel"
	panel.mesh = st.commit()
	panel.material_override = HsMeshKit.vertex_color_material_double()
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shield_root.add_child(panel)
	var glow := HsMeshKit.unshaded(Color.WHITE, HsMeshKit.PAL_EMBER_TEAL, 1.5)
	glow.vertex_color_use_as_albedo = true
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	var glow_mesh := MeshInstance3D.new()
	glow_mesh.name = "ShieldEmblem"
	glow_mesh.mesh = glow_st.commit()
	glow_mesh.material_override = glow
	glow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shield_root.add_child(glow_mesh)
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
	var back_instance := HsMeshKit.mesh_instance(_health_root, back, back_mat, Vector3.ZERO)
	back_instance.visible = false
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
	# P0-4：敌人血条改为 HUD 统一绘制 14×2px（受伤/6m 内显示）；
	# 3D 血条网格隐藏，仅保留名字 Label3D（smoke 仍验证精英血条节点存在）。
	_health_fill.visible = false
	_break_fill.visible = false
	_health_root.visible = kind != Kind.BOSS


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
	# P0-3：可弹反橙 #ffb45a / 不可弹反紫 #a86be8；填充 α 0.18–0.25。
	var color := HsMeshKit.PAL_DANGER if bool(data["parryable"]) else Color(0.66, 0.42, 0.91)
	_telegraph_disc.visible = true
	_telegraph_ring.visible = true
	_telegraph_disc.scale = Vector3(radius, radius, 1.0)
	_telegraph_ring.scale = Vector3(radius * 2.0, 1.0, radius * 2.0)
	_telegraph_disc_mat.albedo_color = Color(color.r, color.g, color.b, 0.18)
	_telegraph_ring_mat.albedo_color = Color(color.r, color.g, color.b, 0.55)


func _update_telegraph(t: float) -> void:
	var data: Dictionary = ATTACK_DATA[current_attack]
	var base := float(data.get("radius", data.get("range", 3.0)))
	var color := HsMeshKit.PAL_DANGER if bool(data["parryable"]) else Color(0.66, 0.42, 0.91)
	# 前摇内亮度脉冲 2 次（P0-3）
	var pulse := 0.78 + 0.22 * sin(t * TAU * 2.0)
	_telegraph_ring_mat.albedo_color = Color(color.r, color.g, color.b, (0.45 + 0.38 * t) * pulse)
	_telegraph_disc_mat.albedo_color = Color(color.r, color.g, color.b, 0.18 + 0.07 * t * pulse)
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
		# Boss 的锚剑斜举在右肩后（P0-1 剪影），前摇抬得更高，命中帧向前下方横扫。
		yaw = rotation.y + 1.30
		pitch = -0.42
		up = 1.05 * _model_scale
		side = 0.70 * _model_scale
		front = 0.10 * _model_scale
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
	elif kind == Kind.HEAVY:
		# 重骸巨械竖举在右肩后（俯视是一条 7.8m 的长剪影），避免指向镜头外。
		yaw = rotation.y + 0.25
		pitch = -1.22
		up = 0.78 * _model_scale
		side = 0.82 * _model_scale
		front = 0.02 * _model_scale
		if state == State.WINDUP:
			var t := 1.0 - clampf(windup_left / maxf(windup_duration, 0.01), 0.0, 1.0)
			yaw = rotation.y - 0.9
			pitch = -0.35 - 0.55 * t
			up = 1.25 * _model_scale
			side = 0.5 * _model_scale
			front = 0.1 * _model_scale
		elif state == State.STRIKE:
			yaw = rotation.y + 0.9
			pitch = 0.9
			up = 1.0 * _model_scale
			side = 0.3 * _model_scale
			front = 0.8 * _model_scale
		elif state == State.STAGGER:
			pitch = 1.2
			up = 0.9 * _model_scale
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
		var shield_pos := global_position + Vector3.UP * (1.05 * _model_scale) + right * -0.52 * _model_scale + forward * 0.48 * _model_scale
		# 盾面法线 +Z：yaw = rotation.y + PI 才与敌人 forward 同向（P0-1 塔盾朝前成墙）。
		var shield_yaw := rotation.y + PI + 0.10
		if state == State.WINDUP:
			shield_yaw = rotation.y + PI - 0.04
		shield_root.global_transform = Transform3D(Basis(Vector3.UP, shield_yaw) * Basis(Vector3.RIGHT, 0.10), shield_pos)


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
	# 3D 血条网格保持隐藏；数值条由 HUD 统一绘制。
	_health_fill.visible = false
	_break_fill.visible = false
	if _name_label != null:
		if broken_time > 0.0:
			_name_label.text = "%s · 破防" % display_name
		elif state == State.STAGGER:
			_name_label.text = "%s · 失衡" % display_name
		else:
			_name_label.text = display_name


func _update_flash() -> void:
	for material in _base_materials:
		if material is ShaderMaterial:
			(material as ShaderMaterial).set_shader_parameter("flash", 1.0 if _flash_left > 0.0 else 0.0)
		elif material is StandardMaterial3D:
			var std := material as StandardMaterial3D
			if _flash_left > 0.0:
				std.emission_enabled = true
				std.emission = Color(1.0, 0.92, 0.7)
				std.emission_energy_multiplier = 1.4
			else:
				std.emission = Color(0.0, 0.0, 0.0)
				std.emission_energy_multiplier = 0.0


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
