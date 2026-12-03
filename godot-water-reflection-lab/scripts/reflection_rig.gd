class_name ReflectionRig
extends Node

# 倒影四步的第 1 步：专用 320×180 半分辨率 RT + 自己的 Camera2D。
# 反射世界不是复制整张场景，而是为每个“脚底贴水”的物件建一个镜像 Sprite：
#   dst.flip_v = true；dst.position = (x, 2*axis_y - src.position.y)
# axis_y 取物件脚底所在的岸线 y（视频里“脚底=轴”），所以不同岸高的树/角色
# 倒影都能贴住自己的脚，而不是被一条全局水平线错开。
# 高物（风车）额外叠一张“从下往上看”的底板倒影图（参考视频的单独出图修正）。

const RT_SIZE := Vector2i(320, 180)

var viewport: SubViewport
var camera: Camera2D
var mirror_root: Node2D
var enabled := true

var _entries: Array = []
var _static: Array = []


func _ready() -> void:
	viewport = SubViewport.new()
	viewport.name = "MirrorRT"
	viewport.size = RT_SIZE
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.gui_disable_input = true
	add_child(viewport)

	camera = Camera2D.new()
	camera.name = "MirrorCam"
	camera.position_smoothing_enabled = false
	viewport.add_child(camera)
	camera.make_current()

	mirror_root = Node2D.new()
	mirror_root.name = "MirrorWorld"
	viewport.add_child(mirror_root)


func register(src: Sprite2D, axis_y: float, opts := {}) -> Sprite2D:
	var dst := Sprite2D.new()
	dst.centered = src.centered
	dst.texture = src.texture
	dst.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dst.flip_v = true
	dst.z_index = src.z_index - 1
	dst.visible = false
	mirror_root.add_child(dst)
	var entry := {
		"src": src,
		"dst": dst,
		"axis": axis_y,
		"mirror_rotation": bool(opts.get("mirror_rotation", false)),
	}
	_entries.append(entry)
	_sync_entry(entry)
	return dst


func add_reflection_art(texture: Texture2D, world_pos: Vector2, z := 0) -> Sprite2D:
	var dst := Sprite2D.new()
	dst.texture = texture
	dst.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dst.centered = false
	dst.position = world_pos.round()
	dst.z_index = z
	mirror_root.add_child(dst)
	_static.append(dst)
	return dst


func sync(main_camera: Camera2D) -> void:
	if viewport == null:
		return
	camera.position = main_camera.position
	camera.zoom = Vector2(main_camera.zoom.x * 0.5, main_camera.zoom.y * 0.5)
	camera.rotation = main_camera.rotation
	for entry in _entries:
		_sync_entry(entry)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if enabled else SubViewport.UPDATE_DISABLED
	mirror_root.visible = enabled


func _sync_entry(entry: Dictionary) -> void:
	var src: Sprite2D = entry["src"]
	var dst: Sprite2D = entry["dst"]
	var axis: float = entry["axis"]
	if not is_instance_valid(src) or not src.visible:
		dst.visible = false
		return
	dst.visible = true
	dst.texture = src.texture
	dst.offset = src.offset
	dst.flip_h = src.flip_h
	dst.flip_v = true
	dst.position = Vector2(src.position.x, 2.0 * axis - src.position.y).round()
	if bool(entry["mirror_rotation"]):
		dst.rotation = -src.rotation
	else:
		dst.rotation = 0.0


func set_axis_for(src: Sprite2D, axis_y: float) -> void:
	for entry in _entries:
		if entry["src"] == src:
			entry["axis"] = axis_y
			return


func set_enabled(value: bool) -> void:
	enabled = value
	if viewport != null:
		mirror_root.visible = value
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if value else SubViewport.UPDATE_DISABLED


func get_texture() -> Texture2D:
	return viewport.get_texture()


func get_rt_size() -> Vector2i:
	return RT_SIZE


func get_mirror_viewport() -> SubViewport:
	return viewport


func get_camera() -> Camera2D:
	return camera


func mirror_count() -> int:
	return _entries.size() + _static.size()


func reset() -> void:
	pass
