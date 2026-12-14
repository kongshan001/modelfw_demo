extends SceneTree

# Forces compilation of every .gdshader in the project (headless dummy renderer
# still runs Godot's shader compiler and prints SHADER ERROR on failure).
# Usage: godot --headless --path godot-astra-vfx -s tools/compile_shaders.gd

func _initialize() -> void:
	var paths: Array = []
	_find("res://shaders", paths)
	paths.sort()
	for path in paths:
		print("compiling ", path)
		var sh := load(str(path)) as Shader
		if sh == null:
			push_error("load failed: " + str(path))
			continue
		sh.get_shader_uniform_list()
	print("ASTRA_VFX_SHADERS_OK count=%d" % paths.size())
	quit(0)


func _find(dir: String, out: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() == "gdshader":
			out.append(dir.path_join(f))
	for sub in DirAccess.get_directories_at(dir):
		if not sub.begins_with("."):
			_find(dir.path_join(sub), out)
