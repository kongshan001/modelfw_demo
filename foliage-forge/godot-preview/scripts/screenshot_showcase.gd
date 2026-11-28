extends SceneTree

# Render the showcase scene into a SubViewport and save stills.
# Run: godot --path foliage-forge/godot-preview -s scripts/screenshot_showcase.gd

const SIZE := Vector2i(1280, 720)

var _viewport: SubViewport
var _scene: Node

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://media"))
	_viewport = SubViewport.new()
	_viewport.size = SIZE
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.msaa_3d = Viewport.MSAA_2X
	root.add_child(_viewport)

	_scene = load("res://scenes/showcase.tscn").instantiate()
	_viewport.add_child(_scene)
	await process_frame
	await create_timer(2.4).timeout
	var img := _viewport.get_texture().get_image()
	img.save_png("res://media/godot-showcase-1280x720.png")
	print("SHOWCASE_OK 1280x720")

	var cam := _scene.get_node_or_null("Camera") as Camera3D
	if cam != null:
		cam.position = Vector3(-1.0, 1.75, 4.4)
		cam.look_at(Vector3(-2.35, 1.45, 0.15))
		await create_timer(0.6).timeout
		var close := _viewport.get_texture().get_image()
		close.save_png("res://media/godot-showcase-tree-close.png")
		print("SHOWCASE_OK tree-close")

	_scene.queue_free()
	_viewport.queue_free()
	await process_frame
	await process_frame
	quit()
