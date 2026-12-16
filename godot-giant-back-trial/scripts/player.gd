extends CharacterBody3D
# 小守灯（主角）：WASD 跑图 + Shift 奔跑 + 复用 KayKit Rogue 的 Idle / Walking_A / Running_A。
# 提灯微光挂在角色身侧（原创「小守灯」设定）。

const PLAYER_GLB := "res://assets/shared/kaykit-rogue-hooded/Rogue_Hooded.glb"
const WALK_SPEED := 2.9
const RUN_SPEED := 5.2
const ACCEL := 14.0
const GRAVITY := 22.0
const MODEL_SCALE := 0.78
const EDGE_Z := -9.55   # 背缘断崖前的临时护栏（原型）

var world: Node3D
var pivot: Node3D
var model: Node3D
var anim: AnimationPlayer
var anim_names: Array = []
var current_anim := ""
var facing_yaw := PI
var auto_mode := false
var auto_input := Vector2.ZERO
var auto_run := false
var fallback_used := false
var lantern_core_mat: ShaderMaterial
var lantern_halo_mat: ShaderMaterial


func _ready() -> void:
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(48.0)
	var shape := CollisionShape3D.new()
	shape.name = "BodyShape"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.25
	shape.shape = cap
	shape.position = Vector3(0.0, 0.64, 0.0)
	add_child(shape)

	pivot = Node3D.new()
	pivot.name = "ModelPivot"
	add_child(pivot)
	pivot.rotation.y = facing_yaw

	if world != null:
		model = world.build_character_model(PLAYER_GLB)
	else:
		model = _procedural_fallback()
	model.scale = Vector3.ONE * MODEL_SCALE
	pivot.add_child(model)

	anim = _find_anim_player(model)
	if anim != null:
		anim_names = Array(anim.get_animation_list())
		_play("Idle")
	else:
		# 缺图 / 无动画回退：程序化小人（保留程序化回退）
		fallback_used = true
		if model == null:
			model = _procedural_fallback()
			model.scale = Vector3.ONE * MODEL_SCALE
			pivot.add_child(model)

	_build_lantern()


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var r: AnimationPlayer = _find_anim_player(c)
		if r != null:
			return r
	return null


func _play(n: String) -> void:
	if anim == null or current_anim == n:
		return
	if not anim.has_animation(n):
		return
	var a: Animation = anim.get_animation(n)
	a.loop_mode = Animation.LOOP_LINEAR
	anim.play(n)
	current_anim = n


func _procedural_fallback() -> Node3D:
	# 程序化低模回退（缺 GLB 时仍可跑图）：斗篷 + 头 + 提灯杆
	var root := Node3D.new()
	root.name = "ProceduralKeepersFallback"
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.16, 0.20, 0.30)
	var body := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.32
	cm.height = 1.25
	body.mesh = cm
	body.material_override = mat
	body.position = Vector3(0.0, 0.64, 0.0)
	root.add_child(body)
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.44
	head.mesh = sm
	head.material_override = mat
	head.position = Vector3(0.0, 1.42, 0.0)
	root.add_child(head)
	return root


func _build_lantern() -> void:
	# 小守灯：手侧暖色灯芯 + 加法光晕（自算光照下也能读出的暖光锚点）
	lantern_core_mat = ShaderMaterial.new()
	lantern_core_mat.shader = load("res://shaders/emissive.gdshader") as Shader
	lantern_core_mat.set_shader_parameter("color_a", Color(1.0, 0.80, 0.42, 1.0))
	lantern_core_mat.set_shader_parameter("color_b", Color(1.0, 0.86, 0.50, 1.0))
	lantern_core_mat.set_shader_parameter("brightness", 3.2)
	lantern_core_mat.set_shader_parameter("alpha", 0.95)
	var core := MeshInstance3D.new()
	core.name = "LanternCore"
	var cm := SphereMesh.new()
	cm.radius = 0.075
	cm.height = 0.15
	cm.radial_segments = 8
	cm.rings = 4
	core.mesh = cm
	core.material_override = lantern_core_mat
	core.position = Vector3(0.38, 0.90, 0.18)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(core)

	lantern_halo_mat = ShaderMaterial.new()
	lantern_halo_mat.shader = load("res://shaders/emissive.gdshader") as Shader
	lantern_halo_mat.set_shader_parameter("color_a", Color(1.0, 0.66, 0.30, 1.0))
	lantern_halo_mat.set_shader_parameter("color_b", Color(1.0, 0.66, 0.30, 1.0))
	lantern_halo_mat.set_shader_parameter("brightness", 0.55)
	lantern_halo_mat.set_shader_parameter("alpha", 0.40)
	lantern_halo_mat.set_shader_parameter("soft_sphere", 1.0)
	var halo := MeshInstance3D.new()
	halo.name = "LanternHalo"
	var hm := SphereMesh.new()
	hm.radius = 0.34
	hm.height = 0.68
	hm.radial_segments = 8
	hm.rings = 4
	halo.mesh = hm
	halo.material_override = lantern_halo_mat
	halo.position = Vector3(0.38, 0.90, 0.18)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(halo)

	var light := OmniLight3D.new()
	light.name = "LanternLightCanonical"
	light.position = Vector3(0.38, 0.9, 0.18)
	light.light_color = Color(1.0, 0.72, 0.42)
	light.light_energy = 1.1
	light.omni_range = 4.5
	light.shadow_enabled = false
	pivot.add_child(light)


func reset_to(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	facing_yaw = PI
	if pivot != null:
		pivot.rotation.y = PI
	current_anim = ""
	_play("Idle")


func _physics_process(delta: float) -> void:
	var input_vec := Vector2.ZERO
	var running := false
	if auto_mode:
		input_vec = auto_input
		running = auto_run
	else:
		input_vec = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		running = Input.is_action_pressed("run")
	var wish := Vector3(input_vec.x, 0.0, input_vec.y)
	if wish.length() > 1.0:
		wish = wish.normalized()
	var speed: float = RUN_SPEED if running else WALK_SPEED
	var target_h: Vector3 = wish * speed
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	hv = hv.move_toward(target_h, ACCEL * delta * (2.2 if wish.length() > 0.01 else 3.2))
	velocity.x = hv.x
	velocity.z = hv.z
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.5
	move_and_slide()
	# 背缘临时护栏
	if global_position.z < EDGE_Z:
		global_position.z = EDGE_Z
		if velocity.z < 0.0:
			velocity.z = 0.0
	if global_position.y < -25.0:
		reset_to(Vector3(0.45, 0.35, 5.85))

	var moving: bool = wish.length() > 0.05
	if moving and pivot != null:
		facing_yaw = atan2(wish.x, wish.z)
		pivot.rotation.y = lerp_angle(pivot.rotation.y, facing_yaw, clampf(10.0 * delta, 0.0, 1.0))
	if anim != null:
		if moving:
			_play("Running_A" if running else "Walking_A")
			anim.speed_scale = 1.05 if running else 1.12
		else:
			_play("Idle")
			anim.speed_scale = 1.0
