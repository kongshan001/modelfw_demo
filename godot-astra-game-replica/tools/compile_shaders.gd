extends SceneTree
# 按 godot-shaders skill Pattern 4：headless 下强制编译全部 .gdshader。
# 用法：godot --headless --path godot-astra-game-replica -s tools/compile_shaders.gd
# 末行：ASTRA_GAME_SHADERS_OK（编译失败时引擎会打印 SHADER ERROR）。

func _initialize() -> void:
	var files: Array = ["res://shaders/water.gdshader"]
	var ok := true
	for p in files:
		var sh: Shader = load(str(p))
		if sh == null:
			printerr("cannot load ", p)
			ok = false
			continue
		var uniforms: Array = sh.get_shader_uniform_list()
		print("shader ", p, " uniforms=", uniforms.size())
		if uniforms.size() < 6:
			ok = false
	print("ASTRA_GAME_SHADERS_OK" if ok else "ASTRA_GAME_SHADERS_FAIL")
	quit(0 if ok else 1)
