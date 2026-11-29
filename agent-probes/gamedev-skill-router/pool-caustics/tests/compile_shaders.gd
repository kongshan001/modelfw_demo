extends SceneTree

## Headless compile check for every .gdshader in the project.
## Run: godot --headless --path . --script res://tests/compile_shaders.gd
## A SHADER ERROR is printed by the engine; this runner also fails on load errors.

func _initialize() -> void:
	var paths := _find("res://", "gdshader")
	var failed := 0
	for path in paths:
		print("compiling ", path)
		var shader := load(path) as Shader
		if shader == null:
			failed += 1
			push_error("FAIL load shader: " + path)
			continue
		var uniforms := shader.get_shader_uniform_list()
		print("  uniforms: ", uniforms.size())
	print("Compiled %d shaders, %d failed" % [paths.size(), failed])
	quit(1 if failed > 0 else 0)

func _find(dir: String, ext: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() == ext:
			found.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		if not sub.begins_with("."):
			found.append_array(_find(dir.path_join(sub), ext))
	return found
