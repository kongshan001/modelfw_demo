class_name HsPlayer
extends CharacterBody3D

# 断锋行者：四段轻击（末段 360° 回旋斩）、重击、翻滚 i-frames、完美闪避、
# 举盾格挡、0.22s 弹反窗、处决与精力管理。
# 命中帧与时间窗全部由公开常量驱动；动画只做表现，不决定判定。

signal died
signal parried

const MODEL_PATH := "res://assets/shared/kaykit-knight/Knight.glb"
const MODEL_SCALE := 0.98
const MODEL_YAW := PI

const MAX_HP := 120.0
const MAX_STAMINA := 100.0
const MAX_HEAL_CHARGES := 3
const HEAL_AMOUNT := 42.0

const MOVE_SPEED := 6.4
const LOCK_MOVE_SPEED := 5.4
const BLOCK_MOVE_SPEED := 2.0
const SPRINT_SPEED := 8.0
const SPRINT_DRAIN := 14.0
const GRAVITY := 22.0

const LIGHT_COSTS := [10.0, 11.0, 14.0, 20.0]
const LIGHT_DAMAGE := [22.0, 24.0, 30.0, 35.0]
const LIGHT_POISE := [12.0, 14.0, 22.0, 30.0]
const LIGHT_IMPACT := [0.14, 0.16, 0.24, 0.30]
const LIGHT_TOTAL := [0.42, 0.48, 0.64, 0.76]
const LIGHT_RANGE := [4.2, 4.3, 4.4, 5.0]
const LIGHT_HALF_ANGLE := 1.75
const LIGHT_SPIN_HALF_ANGLE := PI

const HEAVY_COST := 25.0
const HEAVY_DAMAGE := 55.0
const HEAVY_POISE := 34.0
const HEAVY_IMPACT := 0.36
const HEAVY_TOTAL := 0.86
const HEAVY_RANGE := 4.4
const HEAVY_HALF_ANGLE := 1.75

const ROLL_COST := 20.0
const ROLL_IFRAMES := 0.28
const PERFECT_DODGE_WINDOW := 0.14
const PERFECT_DODGE_STAMINA := 10.0
const ROLL_TOTAL := 0.5
const ROLL_SPEED := 9.4

const BLOCK_RAISE_COST := 6.0
const BLOCK_PARRY_WINDOW := 0.22
const BLOCK_DRAIN_MIN := 16.0
const BLOCK_DRAIN_DAMAGE := 0.55
const PARRY_STAMINA_REWARD := 12.0

const STAMINA_REGEN := 35.0
const STAMINA_DELAY := 0.35
const HIT_INVULN := 0.8
const HIT_TIME := 0.34
const EXECUTE_RANGE := 2.45
const EXECUTE_HEAL := 12.0

enum State { FREE, ATTACK, BLOCK, ROLL, HIT, HEAL, EXECUTE, DEAD }

var game: HsGame
var state: State = State.FREE
var hp := MAX_HP
var stamina := MAX_STAMINA
var heal_charges := MAX_HEAL_CHARGES
var controls_enabled := true
var lock_target: Node3D = null
var state_time := 0.0
var block_elapsed := 0.0
var dodge_elapsed := 0.0
var hit_invuln := 0.0
var attack_stage := 0
var attack_heavy := false
var attack_impact_done := false
var attack_queued := false
var parry_success_count := 0
var dodge_success_count := 0
var perfect_dodge_count := 0
var hits_taken := 0
var executions := 0

var _move_input := Vector2.ZERO
var _bot_move := Vector3.ZERO
var _sprint_held := false
var _block_held := false
var _stamina_delay := 0.0
var _knockback := Vector3.ZERO
var _roll_dir := Vector3.BACK
var _lunge := Vector3.ZERO
var _heal_done := false
var _execute_target: Node3D = null
var _execute_done := false
var _combo_buffer := 0.0
var _afterimage_timer := 0.0

var model_root: Node3D
var model: Node3D
var anim: AnimationPlayer
var _uses_model := false
var _procedural: Node3D
var _sword: Node3D
var _buckler: Node3D
var _sword_glow_mat: StandardMaterial3D
var _locomotion_name := ""


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.3
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.36
	capsule.height = 1.7
	shape.shape = capsule
	shape.position = Vector3(0.0, 0.85, 0.0)
	add_child(shape)
	_build_model()
	# 接触影 0.6–0.8× 足印（P0-2）：玩家足印约 1.35m → 影 1.9m。
	HsMeshKit.blob_shadow(self, 1.9)


# ------------------------------------------------------------------ 外观

func _build_model() -> void:
	model_root = Node3D.new()
	model_root.name = "ModelRoot"
	model_root.rotation.y = MODEL_YAW
	model_root.scale = Vector3.ONE * MODEL_SCALE
	add_child(model_root)
	if not _try_model():
		_build_procedural()
	_build_identity_gear()
	_sword = _build_sword()
	add_child(_sword)
	_buckler = _build_buckler()
	add_child(_buckler)


func _build_identity_gear() -> void:
	# P0-1 玩家身份层：骨白胸甲布 + 余烬青腰带 + 0.9m 背旗破形件。
	# 全部原创程序化低模；合批成 2 个 mesh（实体 + 自发光）以控制 draw call。
	var gear := Node3D.new()
	gear.name = "IdentityGear"
	model_root.add_child(gear)
	var body := SurfaceTool.new()
	body.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glow := SurfaceTool.new()
	glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bone := HsMeshKit.PAL_BONE
	var bone_hi := HsMeshKit.PAL_BONE_HI
	var iron := HsMeshKit.PAL_IRON
	var teal := HsMeshKit.PAL_EMBER_TEAL
	var teal_hi := HsMeshKit.PAL_EMBER_TEAL_HI
	var gold := HsMeshKit.PAL_GOLD
	# 胸甲布（骨白，破形下摆）
	HsMeshKit.add_box_basis(body, Vector3(0.0, 1.0, 0.225), Basis(), Vector3(0.38, 0.56, 0.04), bone)
	HsMeshKit.add_box_basis(body, Vector3(0.11, 0.64, 0.23), Basis.from_euler(Vector3(0.0, 0.12, 0.2)), Vector3(0.15, 0.22, 0.035), bone)
	# 腰后骨白碎布
	for i in 3:
		HsMeshKit.add_box_basis(body, Vector3(-0.16 + 0.16 * float(i), 0.72, -0.17),
			Basis.from_euler(Vector3(0.12, 0.0, -0.1 + 0.1 * float(i))),
			Vector3(0.12, 0.24 + 0.06 * float(i % 2), 0.03), bone)
	# 腰带（余烬青）+ 金扣
	HsMeshKit.add_box_basis(glow, Vector3(0.0, 0.9, 0.0), Basis(), Vector3(0.52, 0.11, 0.40), teal)
	HsMeshKit.add_box_basis(body, Vector3(0.0, 0.9, 0.175), Basis(), Vector3(0.09, 0.10, 0.03), gold)
	# 肩甲 + 余烬青缘条
	for sx in [-1.0, 1.0]:
		var pad_basis := Basis(Vector3.BACK, -0.18 * sx)
		HsMeshKit.add_box_basis(body, Vector3(0.28 * sx, 1.36, 0.0), pad_basis, Vector3(0.17, 0.10, 0.22), iron)
		HsMeshKit.add_box_basis(glow, Vector3(0.28 * sx, 1.44, 0.0), pad_basis, Vector3(0.22, 0.03, 0.26), teal_hi)
	# 斜挎余烬青绶带（胸前可见，避免腰带埋在 KayKit 躯干里）
	HsMeshKit.add_box_basis(glow, Vector3(0.0, 1.15, 0.245), Basis(Vector3.BACK, 0.55), Vector3(0.08, 0.46, 0.03), teal_hi)
	# 背旗：0.9m 旗面 + 顶杆，移到右肩外侧，正面/背面/俯视都能破形。
	var flag_basis := Basis.from_euler(Vector3(0.10, 0.0, 0.16))
	var flag_off := Vector3(0.62, 0.0, -0.44)
	HsMeshKit.add_box_basis(body, flag_off + flag_basis * Vector3(0.0, 1.40, 0.0), flag_basis, Vector3(0.04, 1.60, 0.04), iron)
	HsMeshKit.add_box_basis(body, flag_off + flag_basis * Vector3(0.10, 2.22, 0.0), flag_basis, Vector3(0.42, 0.035, 0.035), iron)
	HsMeshKit.add_box_basis(glow, flag_off + flag_basis * Vector3(0.26, 2.30, 0.0), flag_basis, Vector3(0.66, 0.09, 0.02), teal_hi)
	var strips := [
		Vector3(0.21, 1.82, 0.0), Vector3(0.23, 1.66, 0.0), Vector3(0.21, 1.50, 0.0),
	]
	var sizes := [Vector3(0.18, 0.38, 0.018), Vector3(0.16, 0.50, 0.018), Vector3(0.13, 0.32, 0.018)]
	for i in strips.size():
		HsMeshKit.add_box_basis(glow, flag_off + flag_basis * strips[i], flag_basis * Basis(Vector3.BACK, -0.06 - 0.05 * float(i)), sizes[i], teal)
	HsMeshKit.add_box_basis(body, flag_off + flag_basis * Vector3(0.17, 1.70, 0.01), flag_basis, Vector3(0.04, 0.48, 0.022), bone_hi)
	HsMeshKit.add_box_basis(glow, flag_off + flag_basis * Vector3(0.21, 1.34, 0.0), flag_basis * Basis(Vector3.BACK, 0.28), Vector3(0.12, 0.14, 0.02), teal_hi)
	var body_mesh := MeshInstance3D.new()
	body_mesh.name = "GearBody"
	body_mesh.mesh = body.commit()
	body_mesh.material_override = HsMeshKit.vertex_color_material_double()
	body_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gear.add_child(body_mesh)
	var glow_mat := HsMeshKit.unshaded(Color.WHITE, teal, 1.1)
	glow_mat.vertex_color_use_as_albedo = true
	glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var glow_mesh := MeshInstance3D.new()
	glow_mesh.name = "GearGlow"
	glow_mesh.mesh = glow.commit()
	glow_mesh.material_override = glow_mat
	glow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gear.add_child(glow_mesh)


func _try_model() -> bool:
	if OS.has_environment("HS_FORCE_PROCEDURAL"):
		return false
	if not ResourceLoader.exists(MODEL_PATH):
		return false
	var packed := load(MODEL_PATH) as PackedScene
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
	for clip in ["Idle", "Running_A", "Running_B", "Walking_A", "Blocking"]:
		if anim.has_animation(clip):
			anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	anim.play("Idle", 0.0)
	_uses_model = true
	return true


func _tune_model() -> void:
	# P0-1 玩家身份：深铁甲 + 骨白披风/胸甲布 + 余烬青边；KayKit_Cape 重新启用为骨白破形。
	# 背旗是身份破形件；隐藏 KayKit_Cape 以免盖住 0.9m 背旗（骨白布由 Body/Head 承担）。
	var hidden := [
		"1H_Sword", "2H_Sword", "1H_Sword_Offhand", "Badge_Shield", "Rectangle_Shield",
		"Round_Shield", "Spike_Shield", "2H_Axe", "1H_Axe", "Knight_Cape",
	]
	var iron := {
		"dark": Color(0.055, 0.082, 0.090), "mid": Color(0.169, 0.227, 0.259),
		"light": Color(0.36, 0.44, 0.47), "rim": HsMeshKit.PAL_EMBER_TEAL,
		"rim_strength": 0.55, "emissive": 0.05,
	}
	var bone := {
		"dark": Color(0.36, 0.34, 0.29), "mid": HsMeshKit.PAL_BONE,
		"light": Color(0.984, 0.973, 0.937), "rim": HsMeshKit.PAL_EMBER_TEAL,
		"rim_strength": 0.28, "emissive": 0.04,
	}
	for node in _all_nodes(model):
		if node is MeshInstance3D:
			var mesh_instance := node as MeshInstance3D
			mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if hidden.has(String(mesh_instance.name)):
				mesh_instance.visible = false
				continue
			if mesh_instance.mesh == null:
				continue
			var cloth_parts := ["Knight_Cape", "Knight_Head", "Knight_Body"]
			var palette: Dictionary = bone if cloth_parts.has(String(mesh_instance.name)) else iron
			for index in mesh_instance.mesh.get_surface_count():
				var source := mesh_instance.get_active_material(index) as StandardMaterial3D
				if source == null:
					continue
				mesh_instance.set_surface_override_material(index, HsMeshKit.character_material(source.albedo_texture, palette))


func _build_procedural() -> void:
	_uses_model = false
	_procedural = Node3D.new()
	_procedural.name = "ProceduralFallback"
	model_root.add_child(_procedural)
	var dark := HsMeshKit.lit_material(Color(0.16, 0.2, 0.24))
	var cloth := HsMeshKit.lit_material(Color(0.32, 0.4, 0.43))
	var skin := HsMeshKit.lit_material(Color(0.78, 0.71, 0.6))
	_add_box(_procedural, "Body", Vector3(0.0, 0.95, 0.0), Vector3(0.56, 0.8, 0.36), dark)
	_add_box(_procedural, "Tabard", Vector3(0.0, 0.85, 0.19), Vector3(0.4, 0.62, 0.08), cloth)
	_add_sphere(_procedural, "Head", Vector3(0.0, 1.55, 0.0), 0.24, skin)
	_add_box(_procedural, "Visor", Vector3(0.0, 1.57, -0.2), Vector3(0.34, 0.1, 0.08), HsMeshKit.unshaded(Color(0.12, 0.7, 0.62)))
	_add_box(_procedural, "LegL", Vector3(-0.14, 0.32, 0.0), Vector3(0.18, 0.64, 0.2), dark)
	_add_box(_procedural, "LegR", Vector3(0.14, 0.32, 0.0), Vector3(0.18, 0.64, 0.2), dark)
	_add_box(_procedural, "ArmL", Vector3(-0.38, 1.02, 0.0), Vector3(0.16, 0.62, 0.18), dark)
	_add_box(_procedural, "ArmR", Vector3(0.38, 1.02, 0.0), Vector3(0.16, 0.62, 0.18), dark)
	anim = null


func _build_sword() -> Node3D:
	var root := Node3D.new()
	root.name = "BrokenEdge"
	var grip := CylinderMesh.new()
	grip.top_radius = 0.035
	grip.bottom_radius = 0.042
	grip.height = 0.34
	var grip_mesh := HsMeshKit.mesh_instance(root, grip, HsMeshKit.lit_material(Color(0.14, 0.1, 0.09)), Vector3(0.0, 0.0, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
	grip_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var guard := BoxMesh.new()
	guard.size = Vector3(0.34, 0.07, 0.1)
	HsMeshKit.mesh_instance(root, guard, HsMeshKit.unshaded(Color(0.55, 0.42, 0.24)), Vector3(0.0, 0.0, 0.2))
	var blade := BoxMesh.new()
	blade.size = Vector3(0.17, 0.045, 1.34)
	HsMeshKit.mesh_instance(root, blade, HsMeshKit.unshaded(Color(0.34, 0.39, 0.41)), Vector3(0.0, 0.0, 0.9))
	var tip := PrismMesh.new()
	tip.size = Vector3(0.17, 0.26, 0.045)
	HsMeshKit.mesh_instance(root, tip, HsMeshKit.unshaded(Color(0.34, 0.39, 0.41)), Vector3(0.0, 0.0, 1.66), Vector3(PI * 0.5, 0.0, 0.0))
	# P0-1：剑刃 1.1m 亮边 #b9fff0（双侧，俯视可见）。
	_sword_glow_mat = HsMeshKit.unshaded(HsMeshKit.PAL_EMBER_TEAL_HI, HsMeshKit.PAL_EMBER_TEAL, 1.6)
	for sx in [-1.0, 1.0]:
		var edge := BoxMesh.new()
		edge.size = Vector3(0.022, 0.06, 1.1)
		HsMeshKit.mesh_instance(root, edge, _sword_glow_mat, Vector3(0.086 * sx, 0.0, 0.86))
	var gem := SphereMesh.new()
	gem.radius = 0.06
	gem.height = 0.12
	HsMeshKit.mesh_instance(root, gem, HsMeshKit.unshaded(HsMeshKit.PAL_EMBER_TEAL_HI, HsMeshKit.PAL_EMBER_TEAL, 2.0), Vector3(0.0, 0.0, 0.24))
	return root


func _build_buckler() -> Node3D:
	var root := Node3D.new()
	root.name = "Buckler"
	var disc := CylinderMesh.new()
	disc.top_radius = 0.34
	disc.bottom_radius = 0.32
	disc.height = 0.07
	disc.radial_segments = 18
	var disc_mesh := HsMeshKit.mesh_instance(root, disc, HsMeshKit.lit_material(Color(0.32, 0.38, 0.38)), Vector3.ZERO, Vector3(PI * 0.5, 0.0, 0.0))
	disc_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rim := TorusMesh.new()
	rim.inner_radius = 0.31
	rim.outer_radius = 0.36
	rim.rings = 20
	rim.ring_segments = 10
	HsMeshKit.mesh_instance(root, rim, HsMeshKit.unshaded(Color(0.62, 0.5, 0.28)), Vector3(0.0, 0.0, 0.04), Vector3(PI * 0.5, 0.0, 0.0))
	var boss := SphereMesh.new()
	boss.radius = 0.09
	boss.height = 0.18
	HsMeshKit.mesh_instance(root, boss, HsMeshKit.unshaded(Color(0.4, 0.85, 0.75), Color(0.3, 0.8, 0.7), 1.2), Vector3(0.0, 0.0, 0.08), Vector3(PI * 0.5, 0.0, 0.0))
	return root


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


func _add_sphere(parent: Node3D, node_name: String, pos: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = pos
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


# ------------------------------------------------------------------ 输入接口

func set_move_input(input: Vector2) -> void:
	_move_input = input
	_bot_move = Vector3.ZERO


func set_bot_move(world_dir: Vector3) -> void:
	_bot_move = Vector3(world_dir.x, 0.0, world_dir.z)


func set_sprint(held: bool) -> void:
	_sprint_held = held


func request_attack() -> void:
	if not controls_enabled or state == State.DEAD:
		return
	if state == State.ATTACK:
		if not attack_heavy and attack_stage < LIGHT_COSTS.size() - 1:
			attack_queued = true
		return
	if state == State.FREE or state == State.BLOCK:
		if state == State.BLOCK:
			_exit_block()
		if stamina < LIGHT_COSTS[0]:
			_toast("精力不足", Color(0.95, 0.72, 0.55))
			return
		_start_light(0)


func request_heavy() -> void:
	if not controls_enabled or state == State.DEAD:
		return
	if state != State.FREE and state != State.BLOCK:
		return
	if state == State.BLOCK:
		_exit_block()
	if stamina < HEAVY_COST:
		_toast("精力不足", Color(0.95, 0.72, 0.55))
		return
	_start_heavy()


func set_block(held: bool) -> void:
	_block_held = held
	if not held and state == State.BLOCK:
		_exit_block()
		return
	if not held or not controls_enabled or state == State.DEAD:
		return
	if state == State.FREE:
		if stamina < 4.0:
			_toast("精力不足", Color(0.95, 0.72, 0.55))
			return
		state = State.BLOCK
		state_time = 0.0
		block_elapsed = 0.0
		stamina = maxf(0.0, stamina - BLOCK_RAISE_COST)
		_stamina_delay = STAMINA_DELAY
		_play_anim("Blocking", 1.0, 0.06, true)
		_locomotion_name = "Blocking"
	elif state == State.ATTACK:
		var impact: float = HEAVY_IMPACT if attack_heavy else float(LIGHT_IMPACT[attack_stage])
		var total: float = HEAVY_TOTAL if attack_heavy else float(LIGHT_TOTAL[attack_stage])
		if state_time >= impact + 0.08 and state_time >= total * 0.7:
			# 攻击尾段允许取消到格挡，起手/命中帧仍是承诺帧。
			state = State.BLOCK
			state_time = 0.0
			block_elapsed = 0.0
			_stamina_delay = STAMINA_DELAY
			_play_anim("Blocking", 1.0, 0.08, true)
			_locomotion_name = "Blocking"


func request_roll() -> void:
	if not controls_enabled or state == State.DEAD:
		return
	if state == State.ATTACK:
		var impact: float = HEAVY_IMPACT if attack_heavy else float(LIGHT_IMPACT[attack_stage])
		if state_time < impact + 0.06:
			return
	elif state != State.FREE and state != State.BLOCK:
		return
	if stamina < ROLL_COST:
		_toast("精力不足", Color(0.95, 0.72, 0.55))
		return
	stamina -= ROLL_COST
	_stamina_delay = STAMINA_DELAY
	state = State.ROLL
	state_time = 0.0
	dodge_elapsed = 0.0
	_roll_dir = _desired_move_dir()
	if _roll_dir.length_squared() < 0.01:
		_roll_dir = -get_facing()
	_roll_dir = _roll_dir.normalized()
	var yaw := atan2(-_roll_dir.x, -_roll_dir.z)
	rotation.y = yaw
	_play_roll_anim(_roll_dir)
	_afterimage_timer = 0.07
	_play_fx_afterimage()


func request_execute() -> void:
	if not controls_enabled or state != State.FREE:
		return
	if game == null:
		return
	var target: Node3D = game.find_execute_target(EXECUTE_RANGE)
	if target == null:
		return
	state = State.EXECUTE
	state_time = 0.0
	_execute_target = target
	_execute_done = false
	_face_towards(target.global_position, 1.0, 100.0)
	_play_anim("1H_Melee_Attack_Stab", 0.58, 0.06)


func request_heal() -> void:
	if not controls_enabled or state != State.FREE:
		return
	if heal_charges <= 0:
		_toast("余烬瓶已空", Color(0.9, 0.68, 0.5))
		return
	heal_charges -= 1
	state = State.HEAL
	state_time = 0.0
	_heal_done = false
	_play_anim("Use_Item", 0.85, 0.08)
	if game != null:
		game.hud.push_toast("饮下余烬 · 0.5s 后回血", Color(0.95, 0.78, 0.5), 0.7)


func _toast(text: String, color: Color) -> void:
	if game != null and game.hud != null:
		game.hud.push_toast(text, color, 0.7)


# ------------------------------------------------------------------ 主循环

func _physics_process(delta: float) -> void:
	hit_invuln = maxf(0.0, hit_invuln - delta)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.2
	match state:
		State.FREE:
			_process_free(delta)
		State.ATTACK:
			_advance_attack(delta)
		State.BLOCK:
			_advance_block(delta)
		State.ROLL:
			_advance_roll(delta)
		State.HIT:
			_advance_hit(delta)
		State.HEAL:
			_advance_heal(delta)
		State.EXECUTE:
			_advance_execute(delta)
		State.DEAD:
			velocity.x = 0.0
			velocity.z = 0.0
			move_and_slide()
	_regen(delta)
	_pose_equipment(delta)
	_keep_in_arena()


func _keep_in_arena() -> void:
	# 双保险：即使从断墙缝隙被推出，也不允许离开竞技场或坠入虚空。
	var flat := Vector2(global_position.x, global_position.z)
	var limit := 20.2
	if flat.length() > limit:
		flat = flat.normalized() * limit
		global_position.x = flat.x
		global_position.z = flat.y
	if global_position.y < -3.0:
		global_position = Vector3(0.0, 0.2, 13.5)
		velocity = Vector3.ZERO


func _process_free(delta: float) -> void:
	if not controls_enabled:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		_update_locomotion(false, false)
		return
	state_time += delta
	var dir := _desired_move_dir()
	var moving := dir.length_squared() > 0.001
	if _sprint_held and moving and stamina > 0.0:
		var speed := SPRINT_SPEED
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		stamina = maxf(0.0, stamina - SPRINT_DRAIN * delta)
		_stamina_delay = STAMINA_DELAY
		if lock_target != null and is_instance_valid(lock_target):
			_face_towards(lock_target.global_position, delta, 10.0)
		else:
			_face_direction(dir, delta, 12.0)
		move_and_slide()
		_update_locomotion(true, true)
		return
	if lock_target != null and is_instance_valid(lock_target):
		_face_towards(lock_target.global_position, delta, 11.0)
		velocity.x = dir.x * LOCK_MOVE_SPEED
		velocity.z = dir.z * LOCK_MOVE_SPEED
	elif moving:
		_face_direction(dir, delta, 13.0)
		velocity.x = dir.x * MOVE_SPEED
		velocity.z = dir.z * MOVE_SPEED
	else:
		velocity.x = 0.0
		velocity.z = 0.0
	move_and_slide()
	_update_locomotion(moving, false)


func _advance_attack(delta: float) -> void:
	state_time += delta
	_lunge = _lunge.lerp(Vector3.ZERO, clampf(delta * 9.0, 0.0, 1.0))
	velocity.x = _lunge.x
	velocity.z = _lunge.z
	move_and_slide()
	var impact: float = HEAVY_IMPACT if attack_heavy else float(LIGHT_IMPACT[attack_stage])
	var total: float = HEAVY_TOTAL if attack_heavy else float(LIGHT_TOTAL[attack_stage])
	if not attack_impact_done and state_time >= impact:
		attack_impact_done = true
		_resolve_attack()
	if attack_queued and not attack_heavy and attack_stage < LIGHT_COSTS.size() - 1 and state_time >= impact + 0.11:
		if stamina >= float(LIGHT_COSTS[attack_stage + 1]):
			_start_light(attack_stage + 1)
			return
		attack_queued = false
	if state_time >= total:
		state = State.FREE
		state_time = 0.0
		attack_queued = false
		attack_impact_done = false
		_update_locomotion(false, false)


func _advance_block(delta: float) -> void:
	state_time += delta
	block_elapsed += delta
	velocity.x = 0.0
	velocity.z = 0.0
	_stamina_delay = STAMINA_DELAY
	if not _block_held:
		_exit_block()
		return
	var dir := _desired_move_dir()
	if dir.length_squared() > 0.001:
		if lock_target != null and is_instance_valid(lock_target):
			_face_towards(lock_target.global_position, delta, 9.0)
		else:
			_face_direction(dir, delta, 7.0)
		velocity.x = dir.x * BLOCK_MOVE_SPEED
		velocity.z = dir.z * BLOCK_MOVE_SPEED
	move_and_slide()


func _advance_roll(delta: float) -> void:
	state_time += delta
	dodge_elapsed += delta
	var t := clampf(state_time / ROLL_TOTAL, 0.0, 1.0)
	var speed := lerpf(ROLL_SPEED, 2.4, t * t)
	velocity.x = _roll_dir.x * speed + _knockback.x
	velocity.z = _roll_dir.z * speed + _knockback.z
	_knockback = _knockback.lerp(Vector3.ZERO, clampf(delta * 8.0, 0.0, 1.0))
	move_and_slide()
	if dodge_elapsed <= ROLL_IFRAMES:
		_afterimage_timer -= delta
		if _afterimage_timer <= 0.0:
			_afterimage_timer = 0.07
			if game != null:
				game.fx.afterimage(global_position, rotation.y, Color(0.45, 0.9, 0.82))
	if state_time >= ROLL_TOTAL:
		state = State.FREE
		state_time = 0.0
		dodge_elapsed = 0.0
		_knockback = Vector3.ZERO
		_update_locomotion(false, false)


func _advance_hit(delta: float) -> void:
	state_time += delta
	velocity.x = _knockback.x
	velocity.z = _knockback.z
	_knockback = _knockback.lerp(Vector3.ZERO, clampf(delta * 7.0, 0.0, 1.0))
	move_and_slide()
	if state_time >= HIT_TIME:
		state = State.FREE
		state_time = 0.0
		_knockback = Vector3.ZERO
		_update_locomotion(false, false)


func _advance_heal(delta: float) -> void:
	state_time += delta
	velocity.x = 0.0
	velocity.z = 0.0
	move_and_slide()
	if not _heal_done and state_time >= 0.5:
		_heal_done = true
		hp = minf(MAX_HP, hp + HEAL_AMOUNT)
		if game != null:
			game.fx.sparks(global_position, Color(1.0, 0.72, 0.4), 12)
			game.fx.ring(global_position, Color(1.0, 0.62, 0.3), 0.9, 0.4)
	if state_time >= 0.85:
		state = State.FREE
		state_time = 0.0
		_update_locomotion(false, false)


func _advance_execute(delta: float) -> void:
	state_time += delta
	velocity.x = 0.0
	velocity.z = 0.0
	move_and_slide()
	if not _execute_done and state_time >= 0.26:
		_execute_done = true
		if _execute_target != null and is_instance_valid(_execute_target):
			var executing_boss: bool = _execute_target.has_method("is_boss") and bool(_execute_target.call("is_boss"))
			if _execute_target.has_method("take_execute_damage"):
				_execute_target.call("take_execute_damage")
			hp = minf(MAX_HP, hp + EXECUTE_HEAL)
			executions += 1
			if game != null:
				game.hitstop(0.09)
				game.camera_shake(0.26)
				# P0-3 处决：白闪 + 暗角脉冲 + 8 余烬/骨屑 + 白环。
				game.fx.execution_burst(_execute_target.global_position)
				game.hud.flash_execute()
				if executing_boss:
					game.play_finisher_camera(_execute_target)
	if state_time >= 0.58:
		state = State.FREE
		state_time = 0.0
		_execute_target = null
		_update_locomotion(false, false)


func _regen(delta: float) -> void:
	var acting := state in [State.ATTACK, State.ROLL, State.HIT, State.EXECUTE, State.BLOCK, State.HEAL]
	if acting or _sprint_held:
		_stamina_delay = STAMINA_DELAY
	else:
		_stamina_delay = maxf(0.0, _stamina_delay - delta)
		if _stamina_delay <= 0.0:
			stamina = minf(MAX_STAMINA, stamina + STAMINA_REGEN * delta)


# ------------------------------------------------------------------ 动作

func _start_light(stage: int) -> void:
	state = State.ATTACK
	state_time = 0.0
	attack_stage = stage
	attack_heavy = false
	attack_impact_done = false
	attack_queued = false
	stamina = maxf(0.0, stamina - float(LIGHT_COSTS[stage]))
	_stamina_delay = STAMINA_DELAY
	if lock_target != null and is_instance_valid(lock_target):
		_face_towards(lock_target.global_position, 1.0, 100.0)
	else:
		var dir := _desired_move_dir()
		if dir.length_squared() > 0.01:
			_face_direction(dir, 1.0, 100.0)
	_lunge = get_facing() * (2.2 + 0.25 * float(stage))
	var clips := ["1H_Melee_Attack_Slice_Horizontal", "1H_Melee_Attack_Slice_Diagonal", "1H_Melee_Attack_Chop", "2H_Melee_Attack_Spin"]
	_play_anim(clips[stage], float(LIGHT_TOTAL[stage]), 0.05)


func _start_heavy() -> void:
	state = State.ATTACK
	state_time = 0.0
	attack_stage = 3
	attack_heavy = true
	attack_impact_done = false
	attack_queued = false
	stamina = maxf(0.0, stamina - HEAVY_COST)
	_stamina_delay = STAMINA_DELAY
	if lock_target != null and is_instance_valid(lock_target):
		_face_towards(lock_target.global_position, 1.0, 100.0)
	_lunge = get_facing() * 3.1
	_play_anim("2H_Melee_Attack_Chop", HEAVY_TOTAL, 0.06)


func _resolve_attack() -> void:
	if game == null:
		return
	var heavy := attack_heavy
	var stage := attack_stage
	var damage := HEAVY_DAMAGE if heavy else float(LIGHT_DAMAGE[stage])
	var poise := HEAVY_POISE if heavy else float(LIGHT_POISE[stage])
	var reach := HEAVY_RANGE if heavy else float(LIGHT_RANGE[stage])
	var half_angle := HEAVY_HALF_ANGLE if heavy else (LIGHT_SPIN_HALF_ANGLE if stage == 3 else LIGHT_HALF_ANGLE)
	var spin := not heavy and stage == 3
	game.player_attack(self, reach, half_angle, damage, poise, heavy, spin)


func _exit_block() -> void:
	if state != State.BLOCK:
		return
	state = State.FREE
	state_time = 0.0
	block_elapsed = 0.0
	_update_locomotion(false, false)


func _play_fx_afterimage() -> void:
	if game != null:
		game.fx.afterimage(global_position, rotation.y, Color(0.45, 0.9, 0.82))


# ------------------------------------------------------------------ 受击

func receive_attack(damage: float, source_pos: Vector3, parryable: bool, kind: String) -> String:
	if state == State.DEAD or state == State.EXECUTE:
		return "ignored"
	if hit_invuln > 0.0:
		return "ignored"
	if state == State.ROLL and dodge_elapsed <= ROLL_IFRAMES:
		dodge_success_count += 1
		if dodge_elapsed <= PERFECT_DODGE_WINDOW:
			perfect_dodge_count += 1
			stamina = minf(MAX_STAMINA, stamina + PERFECT_DODGE_STAMINA)
			_stamina_delay = STAMINA_DELAY
			if game != null:
				game.on_perfect_dodge(source_pos)
			return "perfect_dodged"
		if game != null:
			game.on_dodge_success()
		return "dodged"
	var flat := source_pos - global_position
	flat.y = 0.0
	var facing_source := true
	if flat.length() > 0.01:
		facing_source = get_facing().dot(flat.normalized()) > 0.12
	if state == State.BLOCK and facing_source:
		if parryable and block_elapsed <= BLOCK_PARRY_WINDOW:
			parry_success_count += 1
			stamina = minf(MAX_STAMINA, stamina + PARRY_STAMINA_REWARD)
			_stamina_delay = STAMINA_DELAY
			parried.emit()
			return "parried"
		var cost := BLOCK_DRAIN_MIN + damage * BLOCK_DRAIN_DAMAGE
		if not parryable:
			cost += 10.0
		if stamina >= cost:
			stamina -= cost
			_stamina_delay = STAMINA_DELAY
			hp -= damage * (0.12 if parryable else 0.3)
			if hp <= 0.0:
				hp = 0.0
				_die()
				return "killed"
			return "blocked"
		stamina = 0.0
		hp -= damage * 0.7
		hits_taken += 1
		_stamina_delay = STAMINA_DELAY
		if hp <= 0.0:
			hp = 0.0
			_die()
			return "killed"
		state = State.HIT
		state_time = 0.0
		hit_invuln = HIT_INVULN
		var dir := flat.normalized() if flat.length() > 0.01 else -get_facing()
		_knockback = dir * 5.6
		_play_anim("Hit_A", HIT_TIME, 0.05)
		return "guard_broken"
	hp -= damage
	hits_taken += 1
	_stamina_delay = STAMINA_DELAY
	if hp <= 0.0:
		hp = 0.0
		_die()
		return "killed"
	state = State.HIT
	state_time = 0.0
	hit_invuln = HIT_INVULN
	var dir2 := flat.normalized() if flat.length() > 0.01 else -get_facing()
	_knockback = dir2 * 4.6
	_play_anim("Hit_A", HIT_TIME, 0.05)
	return "hit"


func _die() -> void:
	state = State.DEAD
	state_time = 0.0
	collision_layer = 0
	collision_mask = 0
	_play_anim("Death_A", 1.3, 0.08)
	died.emit()


# ------------------------------------------------------------------ 复活 / 重置

func spawn_at(position: Vector3, yaw: float) -> void:
	global_position = position
	rotation.y = yaw
	state = State.FREE
	state_time = 0.0
	velocity = Vector3.ZERO
	_knockback = Vector3.ZERO
	_lunge = Vector3.ZERO
	hit_invuln = 0.0
	block_elapsed = 0.0
	dodge_elapsed = 0.0
	attack_queued = false
	attack_impact_done = false
	_block_held = false
	_execute_target = null
	collision_layer = 2
	collision_mask = 1
	if anim != null:
		anim.play("Idle", 0.1)
	_locomotion_name = "Idle"


func revive_full(position: Vector3, yaw: float) -> void:
	hp = MAX_HP
	stamina = MAX_STAMINA
	heal_charges = MAX_HEAL_CHARGES
	spawn_at(position, yaw)


func heal_after_wave(amount: float = 35.0) -> void:
	if state == State.DEAD:
		return
	hp = minf(MAX_HP, hp + amount)
	heal_charges = MAX_HEAL_CHARGES


func is_alive() -> bool:
	return state != State.DEAD


func is_parry_active() -> bool:
	return state == State.BLOCK and block_elapsed <= BLOCK_PARRY_WINDOW


# ------------------------------------------------------------------ 移动 / 朝向

func _desired_move_dir() -> Vector3:
	if _bot_move.length_squared() > 0.001:
		return _bot_move.normalized()
	if _move_input.length_squared() < 0.001:
		return Vector3.ZERO
	if game != null:
		return game.get_move_direction(_move_input)
	return Vector3(_move_input.x, 0.0, -_move_input.y).normalized()


func get_facing() -> Vector3:
	return Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))


func face_target(target: Node3D) -> void:
	if target != null and is_instance_valid(target):
		_face_towards(target.global_position, 1.0, 100.0)


func _face_towards(target: Vector3, delta: float, speed: float) -> void:
	var dx := target.x - global_position.x
	var dz := target.z - global_position.z
	if absf(dx) + absf(dz) < 0.001:
		return
	_face_direction(Vector3(dx, 0.0, dz), delta, speed)


func _face_direction(dir: Vector3, delta: float, speed: float) -> void:
	var target_yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * speed, 0.0, 1.0))


# ------------------------------------------------------------------ 动画 / 装备姿态

func _play_anim(clip: String, desired_duration: float, fade: float = 0.08, loop: bool = false) -> void:
	if anim == null or not anim.has_animation(clip):
		return
	var length := anim.get_animation(clip).length
	var speed := 1.0
	if desired_duration > 0.01 and length > 0.01:
		speed = length / desired_duration
	anim.speed_scale = 1.0
	anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	anim.play(clip, fade, clampf(speed, 0.2, 4.0))


func _update_locomotion(moving: bool, sprinting: bool) -> void:
	if state != State.FREE or anim == null:
		return
	var clip := "Idle"
	if moving:
		clip = "Running_A"
	var speed := 1.0
	if sprinting:
		speed = 1.3
	elif moving:
		speed = 1.1
	if clip != _locomotion_name or anim.current_animation != clip:
		if anim.has_animation(clip):
			anim.speed_scale = 1.0
			anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			anim.play(clip, 0.12)
			_locomotion_name = clip
	anim.speed_scale = speed


func _play_roll_anim(dir: Vector3) -> void:
	var forward := get_facing()
	var right := Vector3(-forward.z, 0.0, forward.x)
	var clip := "Dodge_Forward"
	if dir.dot(forward) < -0.35:
		clip = "Dodge_Backward"
	elif absf(dir.dot(right)) > 0.5:
		clip = "Dodge_Left" if dir.dot(right) < 0.0 else "Dodge_Right"
	_play_anim(clip, ROLL_TOTAL * 0.9, 0.05)


func _pose_equipment(_delta: float) -> void:
	var forward := get_facing()
	var right := Vector3(-forward.z, 0.0, forward.x)
	var yaw := rotation.y
	var swing_yaw := yaw + 0.62
	var pitch := 0.92
	var sword_pos := global_position + Vector3.UP * 0.9 + right * 0.3 + forward * 0.2
	if state == State.BLOCK:
		swing_yaw = yaw + 0.2
		pitch = 0.1
		sword_pos = global_position + Vector3.UP * 1.05 + right * 0.22 + forward * 0.38
	elif state == State.ATTACK:
		var impact: float = HEAVY_IMPACT if attack_heavy else float(LIGHT_IMPACT[attack_stage])
		var total: float = HEAVY_TOTAL if attack_heavy else float(LIGHT_TOTAL[attack_stage])
		var t := clampf(state_time / maxf(impact, 0.01), 0.0, 1.6)
		if attack_heavy:
			pitch = lerpf(-1.15, 0.95, clampf(t / 1.6, 0.0, 1.0))
			swing_yaw = yaw + 0.1
			sword_pos = global_position + Vector3.UP * (1.25 + 0.2 * sin(t * PI)) + right * 0.18 + forward * 0.5
		elif attack_stage == 3:
			swing_yaw = yaw + t * TAU
			pitch = 0.05
			sword_pos = global_position + Vector3.UP * 1.08 + right * 0.25 + forward * 0.3
		else:
			swing_yaw = yaw + lerpf(-1.25, 1.25, clampf(t / 1.6, 0.0, 1.0))
			pitch = 0.2 + 0.35 * sin(t * PI)
			sword_pos = global_position + Vector3.UP * (1.05 + 0.08 * sin(t * PI)) + right * 0.22 + forward * 0.36
	elif state == State.ROLL:
		swing_yaw = yaw + 0.9
		pitch = 1.0
	elif state == State.EXECUTE:
		swing_yaw = yaw
		pitch = 0.1
		sword_pos = global_position + Vector3.UP * 1.05 + right * 0.2 + forward * 0.6
	var sword_basis := Basis(Vector3.UP, swing_yaw) * Basis(Vector3.RIGHT, pitch)
	_sword.global_transform = Transform3D(sword_basis, sword_pos)
	# 盾牌：格挡时抬到胸前，其余时间挂在左侧
	var buckler_pos := global_position + Vector3.UP * 0.86 + right * -0.4 + forward * 0.16
	var buckler_basis := Basis(Vector3.UP, yaw + 0.9) * Basis(Vector3.RIGHT, 0.82)
	if state == State.BLOCK:
		buckler_pos = global_position + Vector3.UP * 1.18 + right * -0.06 + forward * 0.46
		buckler_basis = Basis(Vector3.UP, yaw + 1.35) * Basis(Vector3.RIGHT, 0.1)
	_buckler.global_transform = Transform3D(buckler_basis, buckler_pos)
