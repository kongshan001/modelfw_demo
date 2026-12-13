extends Node3D

# Koi school. Source A: the three Blender GLBs (3-bone Swim animation).
# Source B: MultiMesh copies of the runtime-built koi with a shader swim.
# Both follow the same deterministic orbit parameters.

const VARIANTS := ["kohaku", "showa", "ogon"]
const GLOW_COLORS := [Color(1.0, 0.55, 0.35), Color(0.92, 0.68, 0.82), Color(1.0, 0.84, 0.38)]
const PER_VARIANT := 4

var blender_root: Node3D
var proc_root: Node3D
var _blender_fish: Array[Dictionary] = []
var _proc_fish: Array[Dictionary] = []
var _proc_mms: Array[MultiMesh] = []
var _proc_sprites: Array[Sprite3D] = []
var _materials: Array[ShaderMaterial] = []
var _time := 0.0
var _frozen := false
var _mode := 0
var _tint := Color(1, 1, 1)
var _brightness := 1.0
var _rng := RandomNumberGenerator.new()
var _shared: Array[Dictionary] = []
var _glow_tex: Texture2D


func _ready() -> void:
	_rng.seed = 20261216
	_glow_tex = FxProcMeshes.make_soft_texture(64, Color(1, 1, 1, 1))
	blender_root = Node3D.new()
	blender_root.name = "BlenderKoi"
	add_child(blender_root)
	proc_root = Node3D.new()
	proc_root.name = "ProceduralKoi"
	proc_root.visible = false
	add_child(proc_root)
	_make_shared_params()
	_build_blender()
	_build_procedural()
	_apply_tint()


func _process(delta: float) -> void:
	if not _frozen:
		_time += delta
	var ripple := PackedVector2Array()
	for i in _blender_fish.size():
		var d: Dictionary = _blender_fish[i]
		var p := _orbit(d, _time)
		if _mode == 0:
			var node: Node3D = d.node
			node.global_position = p.pos
			node.look_at(p.pos + p.tangent, Vector3.UP)
			node.rotate_object_local(Vector3(0, 0, 1), p.bank)
		if i < 8:
			ripple.append(Vector2(p.pos.x, p.pos.z))
	for i in _proc_fish.size():
		var d: Dictionary = _proc_fish[i]
		var p := _orbit(d, _time)
		var tangent: Vector3 = p.tangent.normalized()
		var basis := Basis.looking_at(tangent, Vector3.UP)
		basis = basis.rotated(tangent, p.bank)
		var mm: MultiMesh = _proc_mms[int(d.mm_index)]
		mm.set_instance_transform(int(d.mm_slot), Transform3D(basis, p.pos))
		if i < _proc_sprites.size():
			var sprite: Sprite3D = _proc_sprites[i]
			sprite.position = p.pos - tangent * 0.38
			sprite.visible = _mode == 1
		if _mode == 1 and i < 8:
			ripple.append(Vector2(p.pos.x, p.pos.z))
	while ripple.size() < 8:
		ripple.append(Vector2(9999, 9999))
	ripple_positions = ripple


var ripple_positions := PackedVector2Array([Vector2(9999, 9999), Vector2(9999, 9999),
	Vector2(9999, 9999), Vector2(9999, 9999), Vector2(9999, 9999),
	Vector2(9999, 9999), Vector2(9999, 9999), Vector2(9999, 9999)])


func _orbit(d: Dictionary, t: float) -> Dictionary:
	var ang: float = float(d.phase) + t * float(d.speed) * float(d.direction)
	var radius: float = float(d.radius) + sin(t * 0.33 + float(d.phase) * 2.0) * float(d.wobble)
	var pos := Vector3(cos(ang) * radius,
		float(d.y) + sin(t * 0.8 + float(d.phase)) * 0.055,
		sin(ang) * radius)
	var tangent := Vector3(-sin(ang), 0, cos(ang)) * float(d.direction)
	if tangent.length_squared() < 0.0001:
		tangent = Vector3.FORWARD
	var bank := -0.22 * float(d.direction) + 0.10 * sin(t * 0.9 + float(d.phase))
	return {"pos": pos, "tangent": tangent.normalized(), "bank": bank}


func _build_blender() -> void:
	for vi in VARIANTS.size():
		var variant: String = VARIANTS[vi]
		var packed := load("res://assets/koi/koi_%s.glb" % variant) as PackedScene
		if packed == null:
			push_error("missing koi GLB: " + variant)
			continue
		var mat := _make_koi_material(0)
		_materials.append(mat)
		for k in PER_VARIANT:
			var inst := packed.instantiate() as Node3D
			blender_root.add_child(inst)
			for m in inst.find_children("*", "MeshInstance3D", true, false):
				(m as MeshInstance3D).material_override = mat
			var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if ap != null:
				var names := ap.get_animation_list()
				if names.size() > 0:
					var anim_name := names[0]
					var anim := ap.get_animation(anim_name)
					if anim != null:
						anim.loop_mode = Animation.LOOP_LINEAR
					ap.play(anim_name)
					ap.speed_scale = _rng.randf_range(0.85, 1.15)
					if anim != null:
						ap.seek(_rng.randf() * anim.length, true)
			var glow := _make_glow(vi)
			glow.position = Vector3(0, 0.01, 0.40)
			glow.scale = Vector3(1.5, 0.62, 1.0)
			inst.add_child(glow)
			var d: Dictionary = _shared[vi * PER_VARIANT + k].duplicate()
			d["node"] = inst
			_blender_fish.append(d)


func _build_procedural() -> void:
	for vi in VARIANTS.size():
		var variant: String = VARIANTS[vi]
		var mesh := FxProcMeshes.make_koi(variant)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = PER_VARIANT
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "ProcKoi_%s" % variant
		mmi.multimesh = mm
		mmi.custom_aabb = AABB(Vector3(-12, -3, -12), Vector3(24, 6, 24))
		var mat := _make_koi_material(1)
		mmi.material_override = mat
		_materials.append(mat)
		proc_root.add_child(mmi)
		_proc_mms.append(mm)
		for k in PER_VARIANT:
			var d: Dictionary = _shared[vi * PER_VARIANT + k].duplicate()
			d["mm_index"] = vi
			d["mm_slot"] = k
			_proc_fish.append(d)
			var sprite := _make_glow(vi)
			sprite.visible = false
			proc_root.add_child(sprite)
			_proc_sprites.append(sprite)


func _make_shared_params() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261216
	for idx in VARIANTS.size() * PER_VARIANT:
		var radius := 3.30 + float((idx * 3) % 7) * 0.52 + rng.randf_range(-0.12, 0.12)
		var speed := rng.randf_range(0.16, 0.27)
		var direction := 1.0 if idx % 2 == 0 else -1.0
		_shared.append({
			"variant": idx / PER_VARIANT,
			"radius": radius,
			"wobble": rng.randf_range(0.18, 0.42),
			"speed": speed,
			"direction": direction,
			"phase": rng.randf_range(0, TAU),
			"y": 0.025 + float(idx % 3) * 0.045,
		})


func _make_koi_material(mode: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/koi_fish.gdshader")
	mat.set_shader_parameter("u_mode", float(mode))
	mat.set_shader_parameter("u_tint", Color(1, 1, 1, 1))
	mat.set_shader_parameter("u_brightness", 1.0)
	return mat


func _make_glow(vi: int) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = _glow_tex
	sprite.pixel_size = 0.01
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.modulate = Color(GLOW_COLORS[vi].r, GLOW_COLORS[vi].g, GLOW_COLORS[vi].b, 0.42)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = _glow_tex
	m.vertex_color_use_as_albedo = true
	m.no_depth_test = false
	sprite.material_override = m
	return sprite


func set_frozen(value: bool) -> void:
	_frozen = value


func set_mode(mode: int) -> void:
	_mode = mode
	blender_root.visible = mode == 0
	proc_root.visible = mode == 1
	for sprite in _proc_sprites:
		sprite.visible = mode == 1


func set_tint(color: Color) -> void:
	_tint = color
	_apply_tint()


func set_brightness(value: float) -> void:
	_brightness = value
	for mat in _materials:
		mat.set_shader_parameter("u_brightness", value)


func _apply_tint() -> void:
	for mat in _materials:
		mat.set_shader_parameter("u_tint", Color(
			lerpf(1.0, _tint.r, 0.55),
			lerpf(1.0, _tint.g, 0.55),
			lerpf(1.0, _tint.b, 0.55), 1.0))


func get_counts() -> Dictionary:
	return {
		"blender_fish": _blender_fish.size(),
		"proc_fish": _proc_fish.size(),
		"proc_multimeshes": _proc_mms.size(),
		"glow_sprites": _blender_fish.size() + _proc_sprites.size(),
	}


func get_visible_fish_count() -> int:
	return _blender_fish.size() if _mode == 0 else _proc_fish.size()


func get_mode() -> int:
	return _mode
