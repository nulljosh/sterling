extends SceneTree
# Packs the game (no import step) and renders the icon. args: <project dir> <out dir>

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var pck := PCKPacker.new()
	pck.pck_start(a[1] + "/Sterling.pck")
	for f in ["project.godot", "main.tscn", "main.gd", "coin.gdshader"]:
		pck.add_file("res://" + f, a[0] + "/" + f)
	pck.flush()
	var svg := FileAccess.get_file_as_string(a[0] + "/icon.svg")
	var img := Image.new()
	img.load_svg_from_string(svg, 1.0)
	img.load_svg_from_string(svg, 1024.0 / img.get_width())
	img.save_png(a[1] + "/icon.png")
	print("packed")
	quit()
