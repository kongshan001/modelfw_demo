class_name TDProjectile
extends Node3D

# 对象池弹丸：弩箭直飞追踪 / 炮弹抛物线。命中结算统一由 game.on_projectile_impact 处理。
# 抛物线插值参考仓库内 godot-island-defense/scripts/projectile.gd。

const Art := preload("res://scripts/td_art.gd")

var game: Node
var active := false
var kind := "arrow"
var target: Node3D = null
var start_pos := Vector3.ZERO
var last_target := Vector3.ZERO
var damage := 10.0
var aoe := 0.0
var accent := Color.WHITE
var source = null
var elapsed := 0.0
var duration := 0.5
var arc := 0.2
var speed := 26.0
var _mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _glow: MeshInstance3D
var _arrow_mesh: BoxMesh
var _shell_mesh: SphereMesh
var _spin := 0.0
var _dir := Vector3.FORWARD


func setup(game_ref: Node) -> void:
	game = game_ref
	_arrow_mesh = BoxMesh.new()
	_arrow_mesh.size = Vector3(0.08, 0.08, 0.8)
	_shell_mesh = SphereMesh.new()
	_shell_mesh.radius = 0.2
	_shell_mesh.height = 0.4
	_shell_mesh.radial_segments = 6
	_shell_mesh.rings = 3
	_mesh = MeshInstance3D.new()
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh.material_override = _mat
	_glow = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	_glow.mesh = q
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glow)
	visible = false
	set_process(false)


func launch(kind_id: String, from: Vector3, target_node, dmg: float, color: Color, aoe_radius: float = 0.0, source_tower = null) -> void:
	kind = kind_id
	active = true
	visible = true
	target = target_node
	source = source_tower
	start_pos = from
	damage = dmg
	aoe = aoe_radius
	accent = color
	elapsed = 0.0
	_spin = 0.0
	if target_node != null and is_instance_valid(target_node):
		last_target = target_node.global_position + Vector3(0, float(target_node.get("height")) * 0.55, 0)
	else:
		last_target = from + Vector3(0, 0, -1)
	var dist := from.distance_to(last_target)
	if kind == "shell":
		speed = 17.0
		duration = clampf(dist / speed, 0.4, 1.9)
		arc = 1.1 + dist * 0.1
		_mesh.mesh = _shell_mesh
		_mesh.scale = Vector3.ONE * (1.0 + minf(0.6, aoe_radius * 0.1))
		_mat.albedo_color = color.darkened(0.05)
		_glow.material_override = Art.glow_material(Color(color.r, color.g * 0.8, color.b * 0.5, 0.35))
		_glow.scale = Vector3.ONE * 1.25
	else:
		speed = 30.0
		duration = clampf(dist / speed, 0.1, 1.1)
		arc = 0.12 + dist * 0.012
		_mesh.mesh = _arrow_mesh
		_mesh.scale = Vector3.ONE
		_mat.albedo_color = color
		_glow.material_override = Art.glow_material(Color(color.r, color.g, color.b, 0.22))
		_glow.scale = Vector3.ONE * 0.55
	position = start_pos
	_glow.visible = true


func tick(dt: float) -> void:
	if not active:
		return
	elapsed += dt
	if target != null and is_instance_valid(target) and target.is_alive():
		last_target = target.global_position + Vector3(0, float(target.get("height")) * 0.55, 0)
	var t := clampf(elapsed / maxf(0.001, duration), 0.0, 1.0)
	var pos := start_pos.lerp(last_target, t)
	pos.y += sin(t * PI) * arc
	var prev := position
	position = pos
	var moved := pos - prev
	if moved.length_squared() > 0.00001:
		_dir = moved.normalized()
	if kind == "arrow":
		look_at(pos + _dir, Vector3.UP)
	else:
		_spin += dt * 9.0
		_mesh.rotation.z = _spin
	if t >= 1.0:
		active = false
		visible = false
		if game != null:
			game.on_projectile_impact(self)


func deactivate() -> void:
	active = false
	visible = false
	target = null
