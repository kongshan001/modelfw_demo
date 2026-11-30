extends CanvasLayer
## 屏幕后处理层：GL Compatibility 下的屏幕纹理径向模糊（景深近似）+ 暖调 + 暗角。
## 纯模型模式下整层隐藏，保持“无后期”的对照。

var rect: ColorRect
var material: ShaderMaterial


func _ready() -> void:
	layer = 10
	rect = ColorRect.new()
	rect.name = "PostRect"
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	material = ShaderMaterial.new()
	material.shader = load("res://shaders/post_fx.gdshader")
	material.set_shader_parameter("dof_amount", 1.0)
	material.set_shader_parameter("grade_amount", 1.0)
	rect.material = material
	add_child(rect)


func _process(_delta: float) -> void:
	if rect == null or material == null:
		return
	var size := get_viewport().get_visible_rect().size
	material.set_shader_parameter("resolution", size)


func set_dof(enabled: bool) -> void:
	if material != null:
		material.set_shader_parameter("dof_amount", 1.0 if enabled else 0.0)


func set_grade(enabled: bool) -> void:
	if material != null:
		material.set_shader_parameter("grade_amount", 1.0 if enabled else 0.0)


func set_effects(dof_on: bool, grade_on: bool) -> void:
	set_dof(dof_on)
	set_grade(grade_on)
