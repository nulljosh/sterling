extends Node3D
# Sterling, a very rich duck, swims in his vault of gold. Everything is built in code.

const HALF := 30.0   # half the room width
const DEPTH := 16.0  # depth of the gold; the surface is y = 0

var vel := Vector3.ZERO
var yaw := 0.0
var duck: Node3D
var cam: Camera3D
var env: Environment
var coin_mat: ShaderMaterial
var burst: CPUParticles3D
var hud: Label
var gems: Array[MeshInstance3D] = []
var splash_age := 10.0
var score := 0
var combo := 1
var combo_left := 0.0
var t := 0.0
var hoops: Array[MeshInstance3D] = []
var time_left := 90.0
var best := 0
static var seen_splash := false
var overlay: CanvasLayer
var wake: CPUParticles3D
var popup: Label
var popup_left := 0.0
var sounds := {}
var mouse_turn := 0.0
var air := 0.0
var rush := 0.0  # seconds of Gold Rush left
var rushed := false  # one Gold Rush per combo chain
var shake := 0.0
var wings: Array[MeshInstance3D] = []
var shadow: MeshInstance3D
var spin := 0.0  # how far he has twirled in this leap
var trail := PackedVector3Array()  # where he has just been, for the wake in the gold
var trail_left := 0.0
var goals: Label
var missions: Array = []  # [kind, still needed, words]
var level := 0  # missions ever finished; each one pays 10% more
var gems_ever := 0
var chapter := 0
var round_gems := 0
var ended := false
var over := 0.0  # seconds since the clock ran out
var diving := true  # which half of a leap the autopilot is on
var scripted := not OS.get_cmdline_user_args().is_empty()  # tests and footage never save

const MISSIONS := [["hoop", 3, "Leap through # hoops"], ["air", 2, "Get # big airs"], ["clean", 5, "Land # clean dives"], ["gem", 8, "Grab # gems"], ["rush", 1, "Reach a Gold Rush"], ["spin", 1, "Spin in the air, land it clean"]]
# The Long Swim: [gems ever grabbed, title, words].
const STORY := [
	[10, "Pip", "Every red gem holds a promise someone signed over to you.\nYou tear one up. Pip, your nervous newt intern,\ngets his weekends back. He offers to hold a hoop."],
	[30, "Mabel", "Your manager Mabel, a hedgehog with notes,\ngets her evenings back. She still has notes.\nThey are now friendly ones."],
	[60, "Otto", "Otto the mole gets his name back.\nYou had been calling him Coin Polisher Two.\nHe polishes one anyway, because he likes it."],
	[100, "The town", "You tear up the last of their papers.\nThe whole town is free to go.\nMost of them stay for a swim."],
	[150, "Room for everyone", "One paper left, and it is yours:\n\"Be rich before anything else.\"\nYou sign it back.\n\nRoom for everyone. Bring a towel."],
]
# Captions that show up as the fortune grows.
const GAGS := [
	[0, "Life goal: be a cartoon duck."],
	[2000, "Duck: done. Ahead of schedule."],
	[8000, "Phase two: own people."],
	[20000, "You now own an intern. He seems nervous."],
	[40000, "You own his manager. She has notes."],
	[80000, "You own everyone. Nobody will swim with you."],
]
var gag := 0
var touch := DisplayServer.is_touchscreen_available()
var fingers := {}  # touch index -> key held
var pads: CanvasLayer
var held := {}  # scripted input for --test and --shot
var filming := false  # --film: the duck plays itself, for footage and QA

func _ready() -> void:
	_world()
	_coins()
	_duck()
	_gems()
	_hoops()
	_ui()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			touch = true  # store pictures show the phone controls
	if touch:
		_pads()
	sounds = {"gem": _tone(880, 1320, 0.18), "hoop": _tone(520, 1560, 0.4), "splash": _tone(180, 60, 0.22)}
	wake = burst.duplicate()
	wake.one_shot = false
	wake.explosiveness = 0.0
	wake.amount = 40
	wake.lifetime = 0.6
	wake.initial_velocity_min = 1.0
	wake.initial_velocity_max = 4.0
	wake.emitting = false
	add_child(wake)
	var f := FileAccess.open("user://best", FileAccess.READ)
	if f:
		best = f.get_32()
	var save := ConfigFile.new()
	if not scripted and save.load("user://save.cfg") == OK:
		level = save.get_value("s", "level", 0)
		gems_ever = save.get_value("s", "gems", 0)
		chapter = save.get_value("s", "chapter", 0)
	_new_missions()
	DisplayServer.window_set_title("Sterling")
	if OS.get_cmdline_user_args().is_empty():
		if seen_splash:
			_menu()
		else:
			_splash_screen()
	for a in OS.get_cmdline_user_args():
		if a == "--test":
			_selftest()
		elif a == "--film":
			filming = true
		elif a.begins_with("--shot="):
			_shot(a.substr(7))

func _mat(c: Color, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = 0.35 if metal > 0.0 else 0.8
	return m

func _part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, size := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.position = pos
	n.scale = size
	n.rotation = rot
	parent.add_child(n)
	return n

func _cyl(r: float, h: float, sides := 16) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = sides
	m.rings = 0
	return m

func _box(s: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = s
	return m

func _world() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("14101f")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff0d0")
	env.ambient_light_energy = 0.6
	env.fog_light_color = Color("8a5a08")
	env.fog_density = 0.05
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Never drawn: it is only there so the gold has something to reflect.
	var warm := ProceduralSkyMaterial.new()
	warm.sky_top_color = Color("d9c48a")
	warm.sky_horizon_color = Color("e09a30")
	warm.ground_horizon_color = Color("c77a10")
	warm.ground_bottom_color = Color("5a3606")
	env.sky = Sky.new()
	env.sky.sky_material = warm
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_hdr_threshold = 0.95
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-1.0, 0.6, 0)
	add_child(sun)
	var wall := _mat(Color("2a2244"))
	var pillar := _mat(Color("4a3b72"))
	for i in 4:
		var side := Node3D.new()
		side.rotation.y = i * PI / 2
		add_child(side)
		_part(side, _box(Vector3(HALF * 2 + 2, DEPTH + 24, 1)), Vector3(0, (24 - DEPTH) / 2, -HALF - 0.5), wall)
		for x in [-18, -6, 6, 18]:
			_part(side, _cyl(1.2, 24), Vector3(x, 12, -HALF + 0.5), pillar)
		var lamp := _mat(Color("ffc46b"))
		lamp.emission_enabled = true
		lamp.emission = Color("ff9d2e")
		for x in [-12, 0, 12]:
			_part(side, _box(Vector3(0.9, 1.4, 0.6)), Vector3(x, 7, -HALF + 0.3), lamp)
			_part(side, _box(Vector3(1.3, 0.25, 0.9)), Vector3(x, 7.85, -HALF + 0.4), pillar)
	_part(self, _box(Vector3(HALF * 2, 1, HALF * 2)), Vector3(0, -DEPTH - 0.5, 0), _mat(Color("9a6508"), 0.4))

func _coins() -> void:
	coin_mat = ShaderMaterial.new()
	coin_mat.shader = load("res://coin.gdshader")
	var spots: Array[Vector3] = []
	# Two dense layers make the surface, a sparse grid fills the depths.
	for y in [-0.25, -0.9]:
		var x := -HALF
		while x < HALF:
			var z := -HALF
			while z < HALF:
				spots.append(Vector3(x + randf_range(-0.25, 0.25), y + randf_range(-0.25, 0.3), z + randf_range(-0.25, 0.25)))
				z += 0.75
			x += 0.75
	for i in 25:
		for j in 25:
			for k in 6:
				spots.append(Vector3(-HALF + 1 + i * 2.4, -2.4 - k * 2.4, -HALF + 1 + j * 2.4) + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 1.6)
	# A 4 by 4 grid of chunks, so coins off screen are not drawn.
	var chunks := {}
	for s in spots:
		var key := Vector2i(clampi(int((s.x + HALF) / (HALF / 2)), 0, 3), clampi(int((s.z + HALF) / (HALF / 2)), 0, 3))
		if not chunks.has(key):
			chunks[key] = []
		chunks[key].append(s)
	var coin_mesh := _cyl(0.5, 0.13, 12)
	var golds := [Color("ffd54a"), Color("f2b824"), Color("e09a12")]
	for key in chunks:
		var list: Array = chunks[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = coin_mesh
		mm.instance_count = list.size()
		for i in list.size():
			var tilt := 0.5 if list[i].y > -1.5 else 1.5
			var b := Basis.from_euler(Vector3(randf_range(-tilt, tilt), randf() * TAU, randf_range(-tilt, tilt)))
			mm.set_instance_transform(i, Transform3D(b, list[i]))
			mm.set_instance_color(i, golds[randi() % 3])
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = coin_mat
		n.extra_cull_margin = 3.0
		add_child(n)

	burst = CPUParticles3D.new()
	burst.emitting = false
	burst.one_shot = true
	burst.explosiveness = 0.95
	burst.amount = 80
	burst.lifetime = 1.3
	var coin := _cyl(0.3, 0.09, 10)
	coin.material = _mat(Color("ffd54a"), 0.35)
	burst.mesh = coin
	burst.direction = Vector3.UP
	burst.spread = 40.0
	burst.initial_velocity_min = 5.0
	burst.initial_velocity_max = 13.0
	burst.gravity = Vector3(0, -22, 0)
	burst.particle_flag_rotate_y = true
	burst.angle_min = 0.0
	burst.angle_max = 360.0
	add_child(burst)

# The duck faces -Z. Original look: mallard head, teal waistcoat, plum top hat, monocle, cane.
func _duck() -> void:
	duck = Node3D.new()
	duck.position = Vector3(0, 1, 12)
	add_child(duck)
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	var grey := _mat(Color("b9b3a8"))
	var green := _mat(Color("1f7a4d"), 0.3)
	var white := _mat(Color("f4f1e8"))
	var bill := _mat(Color("f5a623"))
	var teal := _mat(Color("127c80"))
	var plum := _mat(Color("5b2a6e"))
	var gold := _mat(Color("ffd54a"), 0.6)
	var black := _mat(Color("151515"))
	var wood := _mat(Color("4a2a14"))
	_part(duck, ball, Vector3(0, 0, 0.1), grey, Vector3(1.3, 1.1, 1.9))
	_part(duck, ball, Vector3(0, 0, -0.25), teal, Vector3(1.38, 1.17, 1.05))  # waistcoat
	for i in 3:
		_part(duck, ball, Vector3(0, -0.15 + i * 0.22, -0.78), gold, Vector3.ONE * 0.13)
	_part(duck, ball, Vector3(0, 0.3, 1.05), grey, Vector3(0.6, 0.35, 0.8), Vector3(-0.5, 0, 0))  # tail
	_part(duck, _cyl(0.3, 0.14), Vector3(0, 0.55, -0.75), white)  # collar
	_part(duck, ball, Vector3(0, 0.98, -0.85), green, Vector3(0.95, 0.95, 0.95))
	_part(duck, ball, Vector3(0, 0.82, -1.4), bill, Vector3(0.55, 0.22, 0.7))
	for x in [-0.22, 0.22]:
		_part(duck, ball, Vector3(x, 1.1, -1.24), white, Vector3.ONE * 0.24)
		_part(duck, ball, Vector3(x, 1.1, -1.36), black, Vector3.ONE * 0.11)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.14
	rim.outer_radius = 0.19
	_part(duck, rim, Vector3(0.22, 1.1, -1.4), gold, Vector3.ONE, Vector3(PI / 2, 0, 0))  # monocle
	_part(duck, _cyl(0.012, 0.6, 5), Vector3(0.45, 0.85, -1.3), gold, Vector3.ONE, Vector3(0, 0, 0.45))  # chain
	_part(duck, _cyl(0.62, 0.08), Vector3(0, 1.42, -0.82), plum)  # hat brim
	_part(duck, _cyl(0.42, 0.95), Vector3(0, 1.92, -0.82), plum)
	_part(duck, _cyl(0.435, 0.16), Vector3(0, 1.55, -0.82), gold)
	for x in [-0.68, 0.68]:
		wings.append(_part(duck, ball, Vector3(x, 0.05, 0.05), grey, Vector3(0.3, 0.6, 1.1)))
		_part(duck, ball, Vector3(x * 0.55, -0.6, 0.55), bill, Vector3(0.35, 0.12, 0.6))  # feet
	_part(duck, _cyl(0.06, 1.7, 8), Vector3(0.95, -0.1, -0.45), wood, Vector3.ONE, Vector3(0.55, 0, 0))  # cane
	_part(duck, ball, Vector3(0.95, 0.63, -0.0), gold, Vector3.ONE * 0.24)

	for part in duck.get_children():
		var skin := (part as MeshInstance3D).material_override as StandardMaterial3D
		skin.rim_enabled = true  # reads against the gold
		skin.rim = 0.6
	var dark := _mat(Color(0.1, 0.05, 0.0, 0.55))
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow = _part(self, _cyl(0.9, 0.02), Vector3.ZERO, dark)  # shows where a leap will land
	shadow.visible = false

	cam = Camera3D.new()
	cam.fov = 70
	add_child(cam)
	cam.position = duck.position + Vector3(0, 4, 9)
	cam.look_at(duck.position)

func _gems() -> void:
	var shape := SphereMesh.new()
	shape.radius = 0.5
	shape.height = 1.4
	shape.radial_segments = 4
	shape.rings = 1
	for i in 30:
		var c := Color.from_hsv(randf(), 0.7, 1.0, 0.9)
		var m := _mat(c)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.no_depth_test = true  # glints through the gold so you can hunt them
		m.emission_enabled = true
		m.emission = c * 0.5
		var g := _part(self, shape, Vector3.ZERO, m)
		_place(g)
		gems.append(g)

func _place(g: Node3D) -> void:
	g.position = Vector3(randf_range(-26, 26), randf_range(-DEPTH + 2, 3), randf_range(-26, 26))

# Leap through a hoop for points and more time.
func _hoops() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 1.8
	ring.outer_radius = 2.2
	var m := _mat(Color("4ff0ff"))
	m.emission_enabled = true
	m.emission = Color("1fb8d0")
	for i in 7:
		var h := _part(self, ring, Vector3.ZERO, m)
		_move_hoop(h)
		hoops.append(h)

func _move_hoop(h: Node3D) -> void:
	h.position = Vector3(randf_range(-22, 22), randf_range(2.5, 4.5), randf_range(-22, 22))
	h.rotation = Vector3(PI / 2, randf() * TAU, 0)

func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(24, 16)
	hud.add_theme_font_size_override("font_size", 30)
	hud.add_theme_constant_override("outline_size", 8)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(hud)
	goals = Label.new()
	goals.position = Vector2(24, 100)
	goals.add_theme_font_size_override("font_size", 22)
	goals.add_theme_constant_override("outline_size", 6)
	goals.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(goals)
	popup = Label.new()
	popup.set_anchors_preset(Control.PRESET_TOP_WIDE)
	popup.offset_top = 150
	popup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup.add_theme_font_size_override("font_size", 48)
	popup.add_theme_color_override("font_color", Color("ffd54a"))
	popup.add_theme_constant_override("outline_size", 10)
	popup.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(popup)

# A full-screen card: title, text and buttons. The game waits while it shows.
func _card(title: String, text: String, buttons: Array) -> void:
	if overlay:
		overlay.queue_free()
	set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.visible = false
	goals.visible = false
	if pads:
		pads.visible = false
	popup.text = ""
	overlay = CanvasLayer.new()
	overlay.layer = 2
	add_child(overlay)
	var shade := ColorRect.new()
	shade.color = Color(0.08, 0.06, 0.12, 0.82)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)
	for line in [[title, 96, Color("ffd54a")], [text, 28, Color.WHITE]]:
		if line[0] == "":
			continue
		var l := Label.new()
		l.text = line[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", line[1])
		l.add_theme_color_override("font_color", line[2])
		box.add_child(l)
	for i in buttons.size():
		var b := Button.new()
		b.text = buttons[i][0]
		b.custom_minimum_size = Vector2(320, 56)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size", 28)
		b.pressed.connect(buttons[i][1])
		box.add_child(b)
		if i == 0:
			b.grab_focus.call_deferred()

func _splash_screen() -> void:
	seen_splash = true
	_card("STERLING", "a very rich duck", [])
	await get_tree().create_timer(1.8).timeout
	_menu()

func _menu() -> void:
	_card("STERLING", "Best $%d" % best + ("\nEverything pays x%.1f" % (1.0 + 0.1 * level) if level > 0 else ""), [["Play", _first_play], ["How to play", _how_to], ["Privacy", _privacy]] + _quit())

func _privacy() -> void:
	OS.shell_open("https://sterling.jaybulb.com/privacy")

# A browser tab cannot be quit from inside, and iPhones apps are not meant to be.
func _quit() -> Array:
	return [] if OS.has_feature("web") or OS.has_feature("ios") else [["Quit", get_tree().quit]]

# Left, top, right and bottom to keep clear of the notch and home bar.
func _safe() -> Vector4:
	if not OS.has_feature("ios"):
		return Vector4.ZERO
	var screen := Vector2(DisplayServer.window_get_size())
	var area := DisplayServer.get_display_safe_area()
	var k := get_viewport().get_visible_rect().size / screen
	return Vector4(area.position.x * k.x, area.position.y * k.y, maxf(screen.x - area.end.x, 0.0) * k.x, maxf(screen.y - area.end.y, 0.0) * k.y)

# A call or a swipe away pauses the round.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and touch and not scripted and not overlay and hud and time_left > 0.0:
		_card("Paused", "", [["Resume", _play], ["How to play", _how_to]] + _quit())

func _first_play() -> void:
	if best == 0:
		_how_to()
	else:
		_play()

func _how_to() -> void:
	_card("", "Drag to steer. UP, DIVE and BOOST are on the right.\nGems give +2 seconds, hoops +6." if touch else "Swim in your gold. You have 90 seconds.\n\nMouse or A / D steer    W swim\nSpace up    Shift dive    Click or E boost\n\nGrab gems for +2 seconds.\nLeap out through a blue hoop for +6 seconds.\n\nEsc opens the menu.", [["Start", _play]])

func _play() -> void:
	overlay.queue_free()
	overlay = null
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.visible = true
	goals.visible = true
	set_physics_process(true)

# Phones: the duck swims by itself, drag to steer, three buttons on the right.
const PADS := [[KEY_SPACE, "UP", Vector2(-130, -330)], [KEY_SHIFT, "DIVE", Vector2(-130, -180)], [KEY_E, "BOOST", Vector2(-290, -180)]]

func _pads() -> void:
	pads = CanvasLayer.new()
	add_child(pads)
	for p in PADS + [[KEY_ESCAPE, "II", Vector2.ZERO]]:
		var l := Label.new()
		l.name = p[1]
		l.text = p[1]
		l.size = Vector2(120, 120)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 28)
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.1, 0.06, 0.2, 0.55)
		box.set_corner_radius_all(60)
		l.add_theme_stylebox_override("normal", box)
		pads.add_child(l)

func _place_pads() -> void:
	pads.visible = not overlay
	var view := get_viewport().get_visible_rect().size
	var safe := _safe()
	for p in PADS:
		pads.get_node(p[1]).position = view + p[2] - Vector2(safe.z, safe.w)
	pads.get_node("II").position = Vector2(view.x - 140 - safe.z, 20 + safe.y)
	hud.position = Vector2(24 + safe.x, 16 + safe.y)
	goals.position = Vector2(24 + safe.x, 100 + safe.y)

func _touch(e: InputEvent) -> void:
	if overlay:
		fingers.clear()
		return
	if e is InputEventScreenTouch:
		if not e.pressed:
			held.erase(fingers.get(e.index))
			fingers.erase(e.index)
			return
		if time_left <= 0.0 and over > 1.0:  # a steering finger must not skip the score
			get_tree().reload_current_scene()
		if pads.get_node("II").get_rect().has_point(e.position):
			_card("Paused", "", [["Resume", _play], ["How to play", _how_to]] + _quit())
		for p in PADS:
			if pads.get_node(p[1]).get_rect().has_point(e.position):
				fingers[e.index] = p[0]
				held[p[0]] = true
	elif e is InputEventScreenDrag and not fingers.has(e.index):
		mouse_turn -= e.relative.x * 0.006

func _unhandled_key_input(e: InputEvent) -> void:
	if e.pressed and e.keycode == KEY_ESCAPE and not overlay:
		_card("Paused", "", [["Resume", _play], ["How to play", _how_to]] + _quit())

# A short swept tone, made in code so there are no sound files.
func _tone(from: float, to: float, secs: float) -> AudioStreamPlayer:
	var rate := 22050
	var n := int(rate * secs)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var k := float(i) / n
		phase += TAU * lerpf(from, to, k) / rate
		data.encode_s16(i * 2, int(sin(phase) * (1.0 - k) * minf(k * 40.0, 1.0) * 9000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	var p := AudioStreamPlayer.new()
	p.stream = wav
	add_child(p)
	return p

func _say(text: String, sound := "") -> void:
	popup.text = text
	popup_left = 1.2
	if sound != "":
		sounds[sound].play()

func _input(e: InputEvent) -> void:
	if touch:
		_touch(e)
	elif e is InputEventMouseMotion and not overlay:
		mouse_turn -= e.relative.x * 0.004

# Points count double during a Gold Rush.
func _pay(points: int) -> int:
	var paid := int(points * (1.0 + 0.1 * level)) * (2 if rush > 0.0 else 1)
	score += paid
	return paid

func _bump() -> void:
	combo = mini(9, combo + 1)
	combo_left = 5.0
	if combo >= 5 and not rushed:
		rushed = true
		rush = 8.0
		_say("GOLD RUSH!", "hoop")
		popup_left = 1.8
		_did("rush")

func _new_missions() -> void:
	missions = []
	for i in 3:
		var m: Array = MISSIONS[(level + i) % MISSIONS.size()]
		missions.append([m[0], m[1], m[2].replace("#", str(m[1]))])
	_show_missions()

func _show_missions() -> void:
	var lines := PackedStringArray()
	for m in missions:
		lines.append("Done: %s" % m[2] if m[1] <= 0 else "%s%s" % [m[2], "  (%d to go)" % m[1] if m[1] > 1 else ""])
	goals.text = "\n".join(lines)

func _did(kind: String) -> void:
	for m in missions:
		if m[0] == kind and m[1] > 0:
			m[1] -= 1
			if m[1] == 0:
				level += 1
				_say("MISSION DONE: pays x%.1f" % (1.0 + 0.1 * level), "hoop")
				popup_left = 2.0
				_save()
	_show_missions()

func _save() -> void:
	if scripted:
		return
	var save := ConfigFile.new()
	save.set_value("s", "level", level)
	save.set_value("s", "gems", gems_ever)
	save.set_value("s", "chapter", chapter)
	save.save("user://save.cfg")

# The clock ran out: count the gems and tell the next part of the story, if it is due.
func _end_round() -> void:
	ended = true
	gems_ever += round_gems
	if chapter < STORY.size() and gems_ever >= STORY[chapter][0]:
		var part: Array = STORY[chapter]
		chapter += 1
		_save()
		if not scripted:
			await get_tree().create_timer(2.5).timeout
			_card(part[1], part[2], [["Swim again", func(): get_tree().reload_current_scene()]])
	else:
		_save()

func _squash(size: Vector3) -> void:
	var tw := duck.create_tween()
	tw.tween_property(duck, "scale", size, 0.07)
	tw.tween_property(duck, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _buzz(ms: int) -> void:
	if touch:
		Input.vibrate_handheld(ms)

# A steep landing is a clean dive; a flat one is a belly flop.
func _land(speed: float) -> void:
	var steep := -vel.y / maxf(speed, 0.001)
	var paid := _pay(int(speed * 10.0) * combo)
	var big := ""
	if air > 0.7:
		paid = _pay(int(air * 300.0) * combo)
		big = "BIG AIR +%d" % paid
		_did("air")
	var turns := int(absf(spin) / TAU + 0.15)
	spin = 0.0
	if steep > 0.6:
		_did("clean")
		if turns > 0:
			big = "SPIN +%d" % _pay(500 * turns * combo)
			_did("spin")
		vel *= 1.2
		_squash(Vector3(0.75, 0.8, 1.35))
		_say("CLEAN! " + big if big != "" else "CLEAN DIVE", "gem")
		_bump()
	elif steep < 0.25:
		vel *= 0.4
		combo = 1
		rushed = false
		shake = 0.5
		_buzz(60)
		_squash(Vector3(1.35, 0.65, 0.9))
		_say("BELLY FLOP")
	elif big != "":
		_say(big)

func _down(keys: Array) -> bool:
	for k in keys:
		if held.has(k) or Input.is_physical_key_pressed(k):
			return true
	return false

func _axis(plus: Array, minus: Array) -> float:
	return float(_down(plus)) - float(_down(minus))

func _physics_process(dt: float) -> void:
	if pads:
		_place_pads()
	if filming:
		_autopilot(dt)
	_step(dt)

# Dive, turn toward a hoop with room to line up, come up fast and leap.
func _autopilot(dt: float) -> void:
	var p := duck.position
	var to := Vector3.INF
	for h in hoops:
		var flat := Vector2(h.position.x - p.x, h.position.z - p.z).length()
		if flat > 9.0 and h.position.distance_to(p) < to.distance_to(p):
			to = h.position
	if to == Vector3.INF:
		to = hoops[0].position
	var d := to - p
	mouse_turn = clampf(wrapf(atan2(-d.x, -d.z) - yaw, -PI, PI), -2.4 * dt, 2.4 * dt)
	if p.y < -3.5:
		diving = false
	elif p.y > 0.0 and vel.y < 0.0:
		diving = true
	held = {KEY_W: true, KEY_SHIFT if diving else KEY_SPACE: true}

func _step(dt: float) -> void:
	if time_left <= 0.0:
		if not ended:
			_end_round()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		popup.text = ""
		wake.emitting = false
		if score > best:
			best = score
			var f := FileAccess.open("user://best", FileAccess.WRITE)
			f.store_32(best)
		hud.text = "Time! $%d   Best $%d\n%s to swim again." % [score, best, "Tap" if touch else "Press R"]
		over += dt
		if over > 1.0 and _down([KEY_R]):
			get_tree().reload_current_scene()
		return
	t += dt
	time_left -= dt
	var turn := _axis([KEY_A, KEY_LEFT], [KEY_D, KEY_RIGHT]) * 2.4 * dt + mouse_turn
	mouse_turn = 0.0
	var drive := 1.0 if touch else _axis([KEY_W, KEY_UP], [KEY_S, KEY_DOWN])
	var lift := _axis([KEY_SPACE], [KEY_SHIFT])
	var boost := 1.8 if _down([KEY_E]) or (not touch and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) else 1.0
	yaw += turn
	vel = vel.rotated(Vector3.UP, turn)
	var fwd := Vector3.FORWARD.rotated(Vector3.UP, yaw)
	var inside := duck.position.y < 0.0
	if inside:
		vel += (fwd * drive * 28.0 + Vector3.UP * lift * 34.0) * boost * dt
		# Float up when left alone. Phones always swim forward, so they float too.
		if lift == 0.0 and (drive == 0.0 or touch) and duck.position.y < -0.2:
			vel.y += 16.0 * dt
		vel *= pow(0.07, dt)
	else:
		vel += fwd * drive * 6.0 * dt
		vel.y -= (22.0 + (20.0 if lift < 0.0 else 0.0)) * dt
	var speed := vel.length()
	var p := duck.position + vel * dt
	if absf(p.x) > HALF - 1.5:
		vel.x *= -0.7
	if absf(p.z) > HALF - 1.5:
		vel.z *= -0.7
	p.x = clampf(p.x, -HALF + 1.5, HALF - 1.5)
	p.z = clampf(p.z, -HALF + 1.5, HALF - 1.5)
	if p.y < -DEPTH + 1.0:
		p.y = -DEPTH + 1.0
		vel.y = 0.0
	duck.position = p
	# Hard steering in mid-air twirls him.
	if not inside and p.y > 0.6 and absf(turn / dt) > 1.5:
		spin += signf(turn) * 11.0 * dt
	if inside != (p.y < 0.0):
		if inside:
			_squash(Vector3(0.85, 1.1, 1.2))
		elif air > 0.3:
			_land(speed)
		_splash(p)
		sounds["splash"].play()
	air = air + dt if p.y > 0.0 else 0.0
	wake.position = p
	wake.emitting = speed > 9.0 and p.y < 0.5
	popup_left -= dt
	if popup_left <= 0.0 and gag < GAGS.size() and score >= GAGS[gag][0]:
		_say(GAGS[gag][1])
		popup_left = 2.5
		gag += 1
	popup.modulate.a = clampf(popup_left * 2.0, 0.0, 1.0)
	cam.fov = lerpf(cam.fov, 68.0 + minf(speed, 24.0) * 0.8, minf(1.0, 4.0 * dt))
	var pitch := clampf(atan2(vel.y, Vector2(vel.x, vel.z).length()), -1.2, 1.2) if speed > 1.0 else 0.0
	duck.rotation = Vector3(lerp_angle(duck.rotation.x, pitch, minf(1.0, 8.0 * dt)), yaw + spin, lerpf(duck.rotation.z, clampf(turn / dt * 0.18, -0.6, 0.6) + sin(t * 9.0) * 0.06, minf(1.0, 8.0 * dt)))
	combo_left -= dt
	if combo_left <= 0.0:
		combo = 1
		rushed = false
	rush = maxf(rush - dt, 0.0)
	env.ambient_light_energy = 0.6 + (0.5 + sin(t * 12.0) * 0.15 if rush > 0.0 else 0.0)
	for i in wings.size():
		var beat := sin(t * (22.0 if p.y > 0.0 else 9.0)) * (0.7 if p.y > 0.0 else 0.15)
		wings[i].rotation.z = beat * (1.0 if i == 0 else -1.0)
	shadow.visible = p.y > 0.6
	shadow.position = Vector3(p.x, 0.35, p.z)
	shake = maxf(shake - dt * 1.6, 0.0)
	cam.h_offset = randf_range(-shake, shake)
	cam.v_offset = randf_range(-shake, shake)
	for g in gems:
		g.rotate_y(2.0 * dt)
		if rush > 0.0 and g.position.distance_to(p) < 8.0:
			g.position = g.position.move_toward(p, 12.0 * dt)
		if g.position.distance_to(p) < 1.8:
			sounds["gem"].pitch_scale = 1.0 + combo * 0.08
			_say("GEM +%d" % _pay(500 * combo), "gem")
			_bump()
			round_gems += 1
			_did("gem")
			_splash(g.position)
			time_left += 2.0
			_place(g)

	for h in hoops:
		if h.position.distance_to(p) < 1.9:
			sounds["hoop"].pitch_scale = 1.0 + combo * 0.08
			_say("HOOP +%d" % _pay(1000 * combo), "hoop")
			_buzz(30)
			_bump()
			_did("hoop")
			time_left += 6.0
			_splash(h.position)
			_move_hoop(h)

	var want := p - fwd * 8.0 + Vector3(0, 4.4, 0)
	want.x = clampf(want.x, -HALF + 1.0, HALF - 1.0)
	want.z = clampf(want.z, -HALF + 1.0, HALF - 1.0)
	want.y = maxf(want.y, -DEPTH + 2.0)
	cam.position = cam.position.lerp(want, 1.0 - pow(0.005, dt))
	cam.look_at(p + Vector3.UP * 0.8)
	env.fog_enabled = cam.position.y < 0.0
	splash_age += dt
	coin_mat.set_shader_parameter("duck", p)
	coin_mat.set_shader_parameter("eye", cam.position)
	coin_mat.set_shader_parameter("splash_age", splash_age)
	trail_left -= dt
	if trail_left <= 0.0:
		trail_left = 0.12
		trail.insert(0, p if absf(p.y) < 1.2 else Vector3(999, 0, 999))
		if trail.size() > 8:
			trail.resize(8)
		coin_mat.set_shader_parameter("trail", trail)
	hud.text = "$%d%s   %ds" % [score, "   x%d" % combo if combo > 1 else "", ceili(time_left)]
	if rush > 0.0:
		hud.text += "   GOLD RUSH %d" % ceili(rush)
	if t < 10.0 and not touch:
		hud.text += "\nW swim, mouse steers, Space up, Shift dive, click to boost."

func _splash(at: Vector3) -> void:
	splash_age = 0.0
	coin_mat.set_shader_parameter("splash", at)
	burst.position = Vector3(at.x, maxf(at.y, 0.0), at.z)
	burst.restart()

func _run(keys: Array, frames: int) -> void:
	held = {}
	for k in keys:
		held[k] = true
	for i in frames:
		_step(1.0 / 60.0)

func _selftest() -> void:
	_run([KEY_W, KEY_SHIFT], 90)
	var dived := duck.position.y < -3.0
	var leapt := false
	for i in 240:
		_run([KEY_W, KEY_SPACE], 1)
		leapt = leapt or duck.position.y > 1.0
	_run([KEY_W, KEY_SHIFT], 150)
	var back := duck.position.y < 0.0
	# A steep landing raises the combo, a flat one costs speed.
	combo = 1
	air = 1.0
	vel = Vector3(0, -10, -1)
	_land(vel.length())
	var clean := combo == 2
	vel = Vector3(0, -1, -12)
	_land(vel.length())
	var flop := combo == 1 and vel.length() < 6.0
	level = 0
	_new_missions()
	for i in 3:
		_did("hoop")
	var quest := level == 1
	level = 0
	air = 0.0
	spin = TAU
	vel = Vector3(0, -10, -1)
	var before := score
	_land(vel.length())
	var twirl := score - before > 500
	rush = 0.0
	combo = 4
	rushed = false
	_bump()
	level = 0
	var gold := rush > 0.0 and _pay(10) == 20
	print("PASS" if dived and leapt and back and score > 0 and clean and flop and gold and quest and twirl else "FAIL %s %s %s %d %s %s %s %s %s" % [dived, leapt, back, score, clean, flop, gold, quest, twirl])
	get_tree().quit()

# --shot=dir saves a surface, a leap and an underwater frame.
func _shot(dir: String) -> void:
	set_physics_process(false)
	var shots := [["surface", [], 60], ["under", [KEY_W, KEY_SHIFT], 45], ["leap", [KEY_W, KEY_SPACE], 75]]
	for s in shots:
		_run(s[1], s[2])
		for i in 4:
			_place_pads()
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, s[0]])
	get_tree().quit()
