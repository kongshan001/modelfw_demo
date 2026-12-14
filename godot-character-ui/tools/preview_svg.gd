extends SceneTree

# Rasterises an SVG with Image.load_svg_from_buffer for quick visual checks.
# Usage: godot --headless --path . -s tools/preview_svg.gd -- <svg res path> <out png> <scale>

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		print("usage: -- <svg> <out.png> [scale]")
		quit(1)
		return
	var src: String = args[0]
	var dst: String = args[1]
	var scale: float = float(args[2]) if args.size() > 2 else 1.0
	var bytes := FileAccess.get_file_as_bytes(src)
	var img := Image.new()
	var err := img.load_svg_from_buffer(bytes, scale)
	if err != OK:
		printerr("load_svg_from_buffer failed: ", err)
		quit(1)
		return
	img.save_png(dst)
	print("SVG_OK ", dst, " ", img.get_size())
	quit()
