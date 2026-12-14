class_name FxRig
extends Node3D

# One pooled effect rig. Built once at start-up (never rebuilt at runtime, to
# avoid GL Compatibility pipeline stalls). Materials are updated through the
# shared u_t / u_time / u_intensity / ... uniforms every advance().

var effect_id: String = ""
var base_dur: float = 3.0
var elapsed: float = 0.0
var active: bool = false
var duration_scale: float = 1.0
var speed_scale: float = 1.0
var mats: Array[ShaderMaterial] = []
var color_binds: Array = []
var size_nodes: Array = []
var pf_sizes: Array = []
var params: Dictionary = {}
var data: Dictionary = {}
var on_update: Callable = Callable()


func reg(m: ShaderMaterial, color_uniform: String = "", base_color: Color = Color.WHITE) -> ShaderMaterial:
	mats.append(m)
	if color_uniform != "":
		color_binds.append([m, color_uniform, base_color])
	return m


func reg_mi(mi: MeshInstance3D, color_uniform: String = "", base_color: Color = Color.WHITE) -> MeshInstance3D:
	var m := mi.material_override as ShaderMaterial
	if m != null:
		reg(m, color_uniform, base_color)
	return mi


func reg_size(node: Node3D, base_scale: Vector3) -> Node3D:
	size_nodes.append({"node": node, "base": base_scale})
	return node


func reg_pf_size(m: ShaderMaterial, base_size: float) -> void:
	pf_sizes.append([m, base_size])


func trigger() -> void:
	elapsed = 0.0
	active = true
	visible = true
	_apply()


func stop() -> void:
	active = false
	visible = false


func progress() -> float:
	return clampf(elapsed / maxf(0.05, base_dur * duration_scale), 0.0, 1.0)


func advance(dt: float, speed: float, life_scale: float, p: Dictionary) -> void:
	duration_scale = life_scale
	params = p
	speed_scale = speed
	if not active:
		return
	elapsed += dt * speed
	if elapsed >= base_dur * duration_scale:
		elapsed = base_dur * duration_scale
		active = false
		visible = false
		_apply()
		return
	_apply()


func _apply() -> void:
	var prog := progress()
	var inten: float = float(params.get("intensity", 1.0))
	var hue: float = float(params.get("hue", 0.5))
	var amount: float = float(params.get("amount", 1.0))
	var size: float = float(params.get("size", 1.0))
	var trail: float = float(params.get("trail", 0.5))
	var shift := hue - 0.5
	for m in mats:
		m.set_shader_parameter("u_t", prog)
		m.set_shader_parameter("u_time", elapsed)
		m.set_shader_parameter("u_intensity", inten)
		m.set_shader_parameter("u_amount", clampf(amount * 0.5, 0.05, 1.0))
		m.set_shader_parameter("u_trail", trail)
		m.set_shader_parameter("u_speed", speed_scale)
	for b in color_binds:
		var mat: ShaderMaterial = b[0]
		mat.set_shader_parameter(b[1], shift_color(b[2], shift))
	for s in size_nodes:
		var n: Node3D = s["node"]
		n.scale = (s["base"] as Vector3) * size
	for e in pf_sizes:
		(e[0] as ShaderMaterial).set_shader_parameter("u_size", float(e[1]) * size)
	if on_update.is_valid():
		on_update.call(prog, size, trail, amount)


func snapshot() -> Dictionary:
	return {
		"id": effect_id,
		"active": active,
		"visible": visible,
		"progress": progress(),
		"materials": mats.size(),
	}


static func shift_color(c: Color, shift: float) -> Color:
	if absf(shift) < 0.001:
		return c
	var h := fposmod(c.h + shift, 1.0)
	return Color.from_hsv(h, c.s, c.v, c.a)
