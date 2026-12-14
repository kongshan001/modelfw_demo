extends Node3D
# 角色装载器（程序化/CC0/外部私有模型统一接口）：
#   1) 外部私有模型（仅本地、repo 外）：--private-model=<path> / FOUR_SEASONS_PRIVATE_MODEL / ~/Documents/private-assets/demon-slayer/*.glb
#   2) 公开 CC0 回退：res://assets/shared/kaykit-rogue/Rogue.glb（KayKit Rogue, CC0-1.0）
#   3) 程序化原创回退：代码生成的低模旅人（缺图/GLB 失败时仍可运行）
# 统一处理：AABB 缩放到 1.72 m、脚底 y=0、xz 居中、朝向校正、动画映射 idle/walk/run/slash/dance。
# 私有模型只从外部加载，不随项目分发；get_info().source == "private" 时画面仅可本地/私发。

const DEFAULT_HEIGHT := 1.72
const FALLBACK_GLB := "res://assets/shared/kaykit-rogue/Rogue.glb"
const PRIVATE_DIR_NAME := "demon-slayer"
const PRIVATE_DEFAULT_YAW_DEG := -90.0   # Tripo P2 正面朝 +X；本项目角色前向为 +Z
const DEFAULT_PRIVATE_DIR_ABS := "~/Documents/private-assets/demon-slayer"

const ACTIONS := ["idle", "walk", "run", "slash", "dance"]
const CLIP_KEYWORDS := {
	"idle": ["idle"],
	"walk": ["walk"],
	"run": ["run"],
	"slash": ["slash"],
	"dance": ["dance"],
}
const KAYKIT_CLIPS := {
	"idle": "Idle",
	"walk": "Walking_A",
	"run": "Running_A",
	"slash": "1H_Melee_Attack_Slice_Diagonal",
	"dance": "Cheer",
}
const ACTION_DURATION := {"slash": 0.75, "dance": 1.6}

var source: String = ""
var source_path: String = ""
var height_target: float = DEFAULT_HEIGHT
var yaw_fix_deg: float = 0.0
var model_pivot: Node3D
var model_scaled: Node3D
var model_instance: Node3D
var anim_player: AnimationPlayer
var clips: Dictionary = {}
var raw_aabb := AABB()
var scale_applied: float = 1.0
var normalized_height: float = 0.0
var foot_y: float = 0.0
var locomotion: String = "idle"
var action_state: String = ""
var action_time_left: float = 0.0
var action_duration: float = 0.0
var _proc: Dictionary = {}
var _proc_time: float = 0.0
var _load_error: String = ""
var char_materials: Array[ShaderMaterial] = []
var _char_slow_init := false
var _char_slow_sig := PackedFloat32Array()
var _last_lightning := -1.0

func _ready() -> void:
	load_character()

# ---------------------------------------------------------------- 外部私有模型探测

func default_private_dir() -> String:
	var home: String = OS.get_environment("HOME")
	if home == "":
		home = OS.get_environment("USERPROFILE")
	if home == "":
		return ""
	return home.path_join("Documents").path_join("private-assets").path_join(PRIVATE_DIR_NAME)

func find_glb_in_dir(dir_path: String) -> String:
	if dir_path == "" or not DirAccess.dir_exists_absolute(dir_path):
		return ""
	var da := DirAccess.open(dir_path)
	if da == null:
		return ""
	var names: Array[String] = []
	for f in da.get_files():
		if f.to_lower().ends_with(".glb"):
			names.append(f)
	if names.is_empty():
		return ""
	names.sort()
	for pref in ["rigged", "character", "retarget", "model"]:
		for f in names:
			if f.to_lower().contains(pref):
				return dir_path.path_join(f)
	return dir_path.path_join(names[0])

func resolve_private_candidate() -> String:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--private-model="):
			var p: String = a.substr("--private-model=".length())
			if FileAccess.file_exists(p):
				return p
	var envp: String = OS.get_environment("FOUR_SEASONS_PRIVATE_MODEL")
	if envp != "" and FileAccess.file_exists(envp):
		return envp
	return find_glb_in_dir(default_private_dir())

func _yaw_arg_or(def_deg: float) -> float:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--character-yaw="):
			return float(a.substr("--character-yaw=".length()))
	return def_deg

# ---------------------------------------------------------------- 加载 / 归一化

func load_character() -> String:
	_clear_model()
	var priv: String = resolve_private_candidate()
	if priv != "":
		if _load_glb(priv, "private", _yaw_arg_or(PRIVATE_DEFAULT_YAW_DEG)):
			return source
	if ResourceLoader.exists(FALLBACK_GLB):
		if _load_glb(FALLBACK_GLB, "cc0_kaykit_rogue", _yaw_arg_or(0.0)):
			return source
	_build_procedural()
	return source

func _clear_model() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	model_pivot = null
	model_scaled = null
	model_instance = null
	anim_player = null
	clips.clear()
	_proc.clear()
	char_materials.clear()
	_char_slow_init = false
	action_state = ""
	locomotion = "idle"

func _load_external_glb(path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err: int = doc.append_from_file(path, state)
	if err != OK:
		_load_error = "append_from_file err=%d" % err
		return null
	var node: Node = doc.generate_scene(state)
	return node as Node3D

func _load_glb(path: String, src: String, yaw_deg: float) -> bool:
	var res: Resource = null
	if path.begins_with("res://"):
		res = load(path)
		if res == null:
			_load_error = "ResourceLoader failed: " + path
			return false
		var inst0: Node = res.instantiate()
		if not (inst0 is Node3D):
			inst0.free()
			return false
		model_instance = inst0 as Node3D
	else:
		model_instance = _load_external_glb(path)
		if model_instance == null:
			return false
	model_pivot = Node3D.new()
	model_pivot.name = "ModelPivot"
	model_pivot.rotation_degrees.y = yaw_deg
	add_child(model_pivot)
	model_scaled = Node3D.new()
	model_scaled.name = "ModelScaled"
	model_pivot.add_child(model_scaled)
	model_scaled.add_child(model_instance)

	var aabb: AABB = compute_relative_aabb(model_instance)
	if aabb.size.y < 0.01:
		_load_error = "empty AABB"
		_clear_model()
		return false
	raw_aabb = aabb
	var plan: Dictionary = normalize_plan(aabb, height_target)
	scale_applied = float(plan["scale"])
	normalized_height = aabb.size.y * scale_applied
	foot_y = (aabb.position.y + (plan["offset"] as Vector3).y) * scale_applied
	model_scaled.scale = Vector3(scale_applied, scale_applied, scale_applied)
	model_instance.position = plan["offset"]

	source = src
	source_path = path
	yaw_fix_deg = yaw_deg
	_apply_character_materials(model_instance)
	_setup_animation(src)
	locomotion = "idle"
	action_state = ""
	if anim_player != null and clips.has("idle") and str(clips["idle"]) != "":
		anim_player.play(str(clips["idle"]), 0.0)
	return true

# 纯函数：给定原始 AABB 与目标身高，返回 scale / offset（可单测）
func normalize_plan(aabb: AABB, target_h: float) -> Dictionary:
	var h: float = maxf(aabb.size.y, 0.0001)
	var s: float = target_h / h
	var c: Vector3 = aabb.position + aabb.size * 0.5
	return {
		"scale": s,
		"offset": Vector3(-c.x, -aabb.position.y, -c.z),
		"height": aabb.size.y * s,
		"foot": 0.0,
	}

func _transform_aabb(a: AABB, t: Transform3D) -> AABB:
	var out := AABB()
	var first: bool = true
	for ix in 2:
		for iy in 2:
			for iz in 2:
				var corner := Vector3(
					a.position.x + (a.size.x if ix == 1 else 0.0),
					a.position.y + (a.size.y if iy == 1 else 0.0),
					a.position.z + (a.size.z if iz == 1 else 0.0))
				var p: Vector3 = t * corner
				if first:
					out = AABB(p, Vector3.ZERO)
					first = false
				else:
					out = out.expand(p)
	return out

func compute_relative_aabb(root: Node3D) -> AABB:
	var state := {"aabb": AABB(), "has": false}
	_collect_aabb(root, Transform3D.IDENTITY, state)
	if bool(state["has"]):
		return state["aabb"]
	return AABB()

func _collect_aabb(node: Node, xform: Transform3D, state: Dictionary) -> void:
	var local: Transform3D = xform
	if node is Node3D:
		local = xform * (node as Node3D).transform
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			if mi.mesh != null:
				var tb: AABB = _transform_aabb(mi.mesh.get_aabb(), local)
				if bool(state["has"]):
					state["aabb"] = (state["aabb"] as AABB).merge(tb)
				else:
					state["aabb"] = tb
					state["has"] = true
	for c in node.get_children():
		_collect_aabb(c, local, state)

func _setup_animation(src: String) -> void:
	anim_player = null
	var aps: Array = model_instance.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		anim_player = aps[0] as AnimationPlayer
	if anim_player == null:
		return
	var names: Array = []
	for n in anim_player.get_animation_list():
		names.append(str(n))
	for action in ACTIONS:
		var clip: String = ""
		if src == "cc0_kaykit_rogue" and KAYKIT_CLIPS.has(action) and names.has(str(KAYKIT_CLIPS[action])):
			clip = str(KAYKIT_CLIPS[action])
		else:
			var kws: Array = CLIP_KEYWORDS[action]
			for kw in kws:
				for n in names:
					if n.to_lower().contains(str(kw)):
						clip = n
						break
				if clip != "":
					break
		if clip != "":
			clips[action] = clip
			if action == "idle" or action == "walk" or action == "run":
				var a: Animation = anim_player.get_animation(clip)
				if a != null:
					a.loop_mode = Animation.LOOP_LINEAR
	if not anim_player.animation_finished.is_connected(_on_anim_finished):
		anim_player.animation_finished.connect(_on_anim_finished)

# 把 GLB 的 StandardMaterial3D 换成自算光照 shader（保留 albedo 贴图/颜色），避免依赖 GL 直射光。
func _apply_character_materials(root: Node3D) -> void:
	char_materials.clear()
	_char_slow_init = false
	var sh: Shader = load("res://shaders/character_lit.gdshader") as Shader
	var by_src: Dictionary = {}
	var meshes: Array = root.find_children("*", "MeshInstance3D", true, false)
	for n in meshes:
		var mi: MeshInstance3D = n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var src: Material = mi.get_surface_override_material(s)
			if src == null:
				src = mi.mesh.surface_get_material(s)
			var key: int = src.get_instance_id() if src != null else 0
			var sm: ShaderMaterial = null
			if by_src.has(key):
				sm = by_src[key]
			else:
				sm = ShaderMaterial.new()
				sm.shader = sh
				var tex: Texture2D = null
				var col := Color(1.0, 1.0, 1.0, 1.0)
				if src is BaseMaterial3D:
					tex = (src as BaseMaterial3D).albedo_texture
					col = (src as BaseMaterial3D).albedo_color
				sm.set_shader_parameter("albedo_color", col)
				sm.set_shader_parameter("use_texture", tex != null)
				if tex != null:
					sm.set_shader_parameter("albedo_tex", tex)
				by_src[key] = sm
				char_materials.append(sm)
			mi.set_surface_override_material(s, sm)

func apply_visuals(v: Dictionary) -> void:
	if char_materials.is_empty():
		return
	var sw: PackedFloat32Array = v["season_weights"]
	var ww: PackedFloat32Array = v["weather_weights"]
	var sig := PackedFloat32Array([float(v["hour"]), sw[0], sw[1], sw[2], sw[3], ww[0], ww[1], ww[2], ww[3]])
	if not _char_slow_init or sig != _char_slow_sig:
		_char_slow_init = true
		_char_slow_sig = sig
		for sm in char_materials:
			sm.set_shader_parameter("sun_dir", v["key_dir"])
			sm.set_shader_parameter("sun_color", v["key_color"])
			sm.set_shader_parameter("sun_energy", float(v["key_energy"]))
			sm.set_shader_parameter("fill_dir", v["fill_dir"])
			sm.set_shader_parameter("fill_color", v["fill_color"])
			sm.set_shader_parameter("fill_energy", float(v["fill_energy"]))
			sm.set_shader_parameter("ambient_energy", float(v["ambient_energy"]))
			sm.set_shader_parameter("ambient_sky", v["ambient_sky"])
			sm.set_shader_parameter("ambient_ground", v["ambient_ground"])
			sm.set_shader_parameter("top_energy", float(v["top_energy"]))
			sm.set_shader_parameter("rim_strength", 0.45)
			sm.set_shader_parameter("rim_color", Color("cfe8ff"))
			sm.set_shader_parameter("fog_density", float(v["fog_density"]))
			sm.set_shader_parameter("fog_color", v["fog_color"])
			var lightning_now: float = float(v["lightning"])
			sm.set_shader_parameter("lightning", lightning_now)
			_last_lightning = lightning_now
	var lightning: float = float(v["lightning"])
	if absf(lightning - _last_lightning) > 0.001:
		_last_lightning = lightning
		for sm in char_materials:
			sm.set_shader_parameter("lightning", lightning)

# ---------------------------------------------------------------- 动画 / 动作

func set_locomotion(state: String) -> void:
	if not ["idle", "walk", "run"].has(state):
		return
	if action_state != "":
		return
	if locomotion == state:
		return
	locomotion = state
	if anim_player != null and clips.has(state) and str(clips[state]) != "":
		anim_player.play(str(clips[state]), 0.18)
	elif source == "procedural":
		# 程序化回退在 _animate_procedural 里按 locomotion 计算
		pass

func play_action(action: String) -> bool:
	if action_state != "":
		return false
	if not clips.has(action) or str(clips[action]) == "":
		if source == "procedural":
			action_state = action
			action_duration = float(ACTION_DURATION.get(action, 0.8))
			action_time_left = action_duration
			return true
		return false
	action_state = action
	action_duration = float(ACTION_DURATION.get(action, 0.8))
	if anim_player != null:
		anim_player.play(str(clips[action]), 0.1)
		var a: Animation = anim_player.get_animation(str(clips[action]))
		if a != null and a.length > 0.05:
			action_duration = maxf(0.3, a.length)
	action_time_left = action_duration
	return true

func _on_anim_finished(anim_name: String) -> void:
	if action_state != "" and clips.has(action_state) and str(clips[action_state]) == anim_name:
		_finish_action()

func _finish_action() -> void:
	action_state = ""
	action_time_left = 0.0
	if anim_player != null and clips.has(locomotion) and str(clips[locomotion]) != "":
		anim_player.play(str(clips[locomotion]), 0.16)
	if source == "procedural":
		_reset_proc_pose()

func debug_finish_action() -> void:
	_finish_action()

func is_busy() -> bool:
	return action_state != ""

func _process(delta: float) -> void:
	_proc_time += delta
	if action_state != "":
		action_time_left -= delta
		if action_time_left <= 0.0:
			_finish_action()
	if source == "procedural":
		_animate_procedural(delta)

# ---------------------------------------------------------------- 程序化原创回退

func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	return m

func _mesh_part(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3, part_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.material_override = _mat(color)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _build_procedural() -> void:
	source = "procedural"
	source_path = "(procedural)"
	yaw_fix_deg = 0.0
	model_pivot = Node3D.new()
	model_pivot.name = "ProcRoot"
	add_child(model_pivot)
	var root: Node3D = model_pivot
	model_pivot = root
	var skin := Color(0.91, 0.73, 0.56)
	var coat := Color(0.84, 0.65, 0.25)
	var scarf := Color(0.31, 0.56, 0.54)
	var boot := Color(0.29, 0.23, 0.17)
	var hat := Color(0.43, 0.54, 0.31)

	# 身体
	var body := CylinderMesh.new()
	body.top_radius = 0.17
	body.bottom_radius = 0.25
	body.height = 0.62
	body.radial_segments = 7
	_mesh_part(root, body, coat, Vector3(0, 0.72, 0), "Body")
	var head := SphereMesh.new()
	head.radius = 0.20
	head.height = 0.40
	head.radial_segments = 10
	head.rings = 5
	_mesh_part(root, head, skin, Vector3(0, 1.22, 0), "Head")
	var brim := CylinderMesh.new()
	brim.top_radius = 0.31
	brim.bottom_radius = 0.31
	brim.height = 0.04
	brim.radial_segments = 10
	_mesh_part(root, brim, hat, Vector3(0, 1.38, 0), "HatBrim")
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.17
	cone.height = 0.16
	cone.radial_segments = 8
	_mesh_part(root, cone, hat, Vector3(0, 1.47, 0), "HatCone")
	var neck := CylinderMesh.new()
	neck.top_radius = 0.20
	neck.bottom_radius = 0.21
	neck.height = 0.12
	neck.radial_segments = 8
	_mesh_part(root, neck, scarf, Vector3(0, 0.99, 0), "Scarf")
	var eye := SphereMesh.new()
	eye.radius = 0.025
	eye.height = 0.05
	eye.radial_segments = 5
	eye.rings = 3
	_mesh_part(root, eye, Color(0.14, 0.11, 0.09), Vector3(-0.07, 1.25, 0.185), "EyeL")
	_mesh_part(root, eye, Color(0.14, 0.11, 0.09), Vector3(0.07, 1.25, 0.185), "EyeR")

	var arm_l := Node3D.new()
	arm_l.name = "ArmL"
	arm_l.position = Vector3(-0.24, 0.98, 0)
	root.add_child(arm_l)
	var arm_m := CylinderMesh.new()
	arm_m.top_radius = 0.055
	arm_m.bottom_radius = 0.05
	arm_m.height = 0.42
	arm_m.radial_segments = 5
	_mesh_part(arm_l, arm_m, coat, Vector3(0, -0.21, 0), "ArmLMesh")
	var arm_r := Node3D.new()
	arm_r.name = "ArmR"
	arm_r.position = Vector3(0.24, 0.98, 0)
	root.add_child(arm_r)
	_mesh_part(arm_r, arm_m, coat, Vector3(0, -0.21, 0), "ArmRMesh")
	var leg_l := Node3D.new()
	leg_l.name = "LegL"
	leg_l.position = Vector3(-0.10, 0.43, 0)
	root.add_child(leg_l)
	var leg_m := CylinderMesh.new()
	leg_m.top_radius = 0.065
	leg_m.bottom_radius = 0.055
	leg_m.height = 0.42
	leg_m.radial_segments = 5
	_mesh_part(leg_l, leg_m, boot, Vector3(0, -0.21, 0), "LegLMesh")
	var leg_r := Node3D.new()
	leg_r.name = "LegR"
	leg_r.position = Vector3(0.10, 0.43, 0)
	root.add_child(leg_r)
	_mesh_part(leg_r, leg_m, boot, Vector3(0, -0.21, 0), "LegRMesh")

	_proc = {
		"root": root, "arm_l": arm_l, "arm_r": arm_r, "leg_l": leg_l, "leg_r": leg_r,
		"body": root.get_node("Body"), "head": root.get_node("Head"),
	}
	scale_applied = 1.0
	normalized_height = 1.72
	foot_y = 0.0
	raw_aabb = AABB(Vector3(-0.3, 0.0, -0.25), Vector3(0.6, 1.72, 0.5))
	_load_error = _load_error + " (procedural fallback)"

func _reset_proc_pose() -> void:
	if _proc.is_empty():
		return
	for k in ["arm_l", "arm_r", "leg_l", "leg_r"]:
		(_proc[k] as Node3D).rotation = Vector3.ZERO
	(_proc["root"] as Node3D).rotation.y = 0.0

func _animate_procedural(delta: float) -> void:
	if _proc.is_empty():
		return
	var root: Node3D = _proc["root"]
	var arm_l: Node3D = _proc["arm_l"]
	var arm_r: Node3D = _proc["arm_r"]
	var leg_l: Node3D = _proc["leg_l"]
	var leg_r: Node3D = _proc["leg_r"]
	if action_state == "slash":
		var p: float = clampf(1.0 - action_time_left / maxf(0.05, action_duration), 0.0, 1.0)
		arm_r.rotation.x = -2.2 * sin(p * PI)
		root.rotation.y = lerp_angle(0.0, -0.6, sin(p * PI))
		return
	if action_state == "dance":
		root.rotation.y += delta * 5.5
		var w: float = sin(_proc_time * 9.0)
		arm_l.rotation.z = 0.7 + w * 0.5
		arm_r.rotation.z = -0.7 - w * 0.5
		leg_l.rotation.x = w * 0.3
		leg_r.rotation.x = -w * 0.3
		return
	root.rotation.y = 0.0
	arm_l.rotation.z = 0.0
	arm_r.rotation.z = 0.0
	var freq: float = 0.0
	var amp: float = 0.0
	if locomotion == "walk":
		freq = 9.0
		amp = 0.5
	elif locomotion == "run":
		freq = 13.0
		amp = 0.85
	if amp > 0.0:
		var g: float = sin(_proc_time * freq)
		leg_l.rotation.x = g * amp
		leg_r.rotation.x = -g * amp
		arm_l.rotation.x = -g * amp * 0.8
		arm_r.rotation.x = g * amp * 0.8
	else:
		leg_l.rotation.x = 0.0
		leg_r.rotation.x = 0.0
		arm_l.rotation.x = 0.0
		arm_r.rotation.x = 0.0

func debug_force_procedural() -> void:
	_clear_model()
	_build_procedural()

# ---------------------------------------------------------------- 状态查询

func get_info() -> Dictionary:
	return {
		"source": source,
		"path": source_path,
		"fallback": source != "private",
		"scale": scale_applied,
		"height": normalized_height,
		"foot_y": foot_y,
		"yaw_fix_deg": yaw_fix_deg,
		"clips": clips.duplicate(),
		"has_animation_player": anim_player != null,
		"locomotion": locomotion,
		"action": action_state,
		"private_dir": default_private_dir(),
		"load_error": _load_error,
		"shader_materials": char_materials.size(),
		"custom_shader": not char_materials.is_empty(),
	}
