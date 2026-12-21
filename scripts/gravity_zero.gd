extends Node3D

# GRAVITY ZERO — NEON DESCENT: native Godot 4 mobile arcade-racing vertical slice.
const ROAD_LENGTH := 110.0
const ROAD_WIDTH := 20.0
const SEGMENTS := 6
const CITY_SEED := 24719
var vehicle: Node3D
var camera: Camera3D
var road_roots: Array[Node3D] = []
var city_roots: Array[Node3D] = []
var engine_lights: Array[OmniLight3D] = []
var engine_flames: Array[MeshInstance3D] = []
var rain_mesh: MeshInstance3D
var rain_surface: ArrayMesh
var rain_points := PackedVector3Array()
var rain_speed := PackedFloat32Array()
var hud: CanvasLayer
var menu: Control
var hud_box: Label
var speed_label: Label
var boost_bar: ProgressBar
var integrity_bar: ProgressBar
var mobile_controls: Control
var joystick: Control
var joystick_center := Vector2.ZERO
var joystick_touch := -1
var touch_steer := 0.0
var held := {"thrust": false, "brake": false, "boost": false, "drift": false}
var keys := {}
var run_active := false
var paused := false
var boost := 100.0
var integrity := 100.0
var velocity := 0.0
var distance := 0.0
var score := 0
var steering := 0.0
var camera_mode := 0
var preset := 2
var rng := RandomNumberGenerator.new()
var time_alive := 0.0
var rain_count := 950
var hud_title: Label


func _ready() -> void:
	_rng_setup()
	_build_environment()
	_build_world()
	_build_vehicle()
	_build_rain()
	_build_interface()
	_show_menu()
	get_viewport().size_changed.connect(_resize_ui)


func _rng_setup() -> void:
	rng.seed = CITY_SEED


func _mat(color: Color, rough := 0.42, metal := 0.65, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m


func _build_environment() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.012, 0.025, 0.055)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.21, 0.31, 0.48)
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.46
	env.glow_bloom = 0.12
	env.fog_enabled = true
	env.fog_light_color = Color(0.025, 0.07, 0.15)
	env.fog_density = 0.008
	env_node.environment = env
	add_child(env_node)
	var moonlight := DirectionalLight3D.new()
	moonlight.rotation_degrees = Vector3(-38, -24, 0)
	moonlight.light_color = Color(0.38, 0.61, 0.95)
	moonlight.light_energy = 0.7
	add_child(moonlight)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 15, -22)
	fill.light_color = Color(0.04, 0.28, 0.68)
	fill.light_energy = 10.0
	fill.omni_range = 85
	add_child(fill)
	var moon := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 14
	sphere.height = 28
	moon.mesh = sphere
	moon.position = Vector3(-66, 62, -230)
	moon.material_override = _mat(Color(0.42, 0.57, 0.72), 0.82, 0.0, 0.18)
	add_child(moon)


func _mesh(
	parent: Node3D,
	mesh: Mesh,
	material: Material,
	pos: Vector3,
	rot := Vector3.ZERO,
	scale := Vector3.ONE
) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	instance.rotation_degrees = rot
	instance.scale = scale
	parent.add_child(instance)
	return instance


func _box(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _mesh(parent, box, material, pos)


func _build_world() -> void:
	var asphalt := _mat(Color(0.035, 0.065, 0.095), 0.21, 0.88)
	var metal := _mat(Color(0.11, 0.19, 0.29), 0.33, 0.83)
	var cyan := _mat(Color(0.12, 0.75, 1.0), 0.24, 0.25, 2.5)
	var magenta := _mat(Color(0.92, 0.12, 0.48), 0.24, 0.25, 2.1)
	var lane := _mat(Color(0.52, 0.78, 0.91), 0.36, 0.2, 0.48)
	for n in SEGMENTS:
		var road := Node3D.new()
		road.position.z = -float(n) * ROAD_LENGTH
		road.name = "HighwaySegment_%02d" % n
		add_child(road)
		_box(
			road,
			Vector3(ROAD_WIDTH, 0.62, ROAD_LENGTH),
			Vector3(0, -0.6, -ROAD_LENGTH * 0.5),
			asphalt
		)
		for side in [-1, 1]:
			_box(
				road,
				Vector3(0.38, 1.25, ROAD_LENGTH),
				Vector3(side * 9.5, 0, -ROAD_LENGTH * 0.5),
				metal
			)
			_box(
				road,
				Vector3(0.08, 0.06, ROAD_LENGTH),
				Vector3(side * 8.8, -0.26, -ROAD_LENGTH * 0.5),
				cyan if side < 0 else magenta
			)
			for z in range(0, 11):
				_box(
					road,
					Vector3(0.13, 0.09, 0.85),
					Vector3(side * 9.5, 0.68, -float(z) * 10.0),
					cyan if side < 0 else magenta
				)
		for x in [-3.25, 3.25]:
			for z in range(11):
				_box(
					road,
					Vector3(0.075, 0.025, 3.2),
					Vector3(x, -0.27, -float(z) * 10.0 - 2.0),
					lane
				)
		for z in range(11):
			_box(road, Vector3(19.1, 0.035, 0.11), Vector3(0, -0.26, -float(z) * 10.0), metal)
		# Cyan checkpoint hoop, supported by structural pylons.
		var gate := Node3D.new()
		gate.position = Vector3(0, 4.5, -84)
		road.add_child(gate)
		for side in [-1, 1]:
			_box(gate, Vector3(0.18, 9, 0.2), Vector3(side * 8.2, -0.3, 0), cyan)
		_box(gate, Vector3(16.5, 0.18, 0.2), Vector3(0, 4.2, 0), cyan)
		road_roots.append(road)
	# layered deterministic skyline segments recycle in concert with highway.
	for segment in range(4):
		var city := Node3D.new()
		city.position.z = -float(segment) * ROAD_LENGTH * 1.5
		city.name = "CityBand_%02d" % segment
		add_child(city)
		for side in [-1, 1]:
			for row in 2:
				for b in 9:
					var z := -float(b) * 12.0 - rng.randf_range(0, 9)
					var x: float = float(side) * (17.0 + float(row) * 17.0 + rng.randf_range(0, 7))
					var w := rng.randf_range(5.5, 10.0)
					var d := rng.randf_range(6.0, 11.0)
					var h := (
						rng.randf_range(20.0, 79.0) if row == 0 else rng.randf_range(30.0, 105.0)
					)
					_build_tower(city, Vector3(x, 0, z), Vector3(w, h, d), metal, cyan, magenta)
		city_roots.append(city)


func _build_tower(
	parent: Node3D, pos: Vector3, size: Vector3, metal: Material, cyan: Material, magenta: Material
) -> void:
	var tower := Node3D.new()
	tower.position = pos
	parent.add_child(tower)
	var body := _mat(
		Color(
			rng.randf_range(0.025, 0.07), rng.randf_range(0.055, 0.12), rng.randf_range(0.09, 0.17)
		),
		0.45,
		0.72
	)
	_box(tower, Vector3(size.x, size.y, size.z), Vector3(0, size.y * 0.5, 0), body)
	_box(tower, Vector3(size.x * 0.76, 1.0, size.z * 0.75), Vector3(0, size.y + 0.25, 0), metal)
	# Window strips are combined into one surface per facade rather than individual lights.
	for side in [-1, 1]:
		for floor in range(2, int(size.y / 3.0)):
			if floor % 2 != 0 or rng.randf() < 0.25:
				continue
			var winmat := cyan if rng.randf() < 0.8 else magenta
			_box(
				tower,
				Vector3(size.x * 0.64, 0.16, 0.055),
				Vector3(0, float(floor) * 3.0, side * (size.z * 0.5 + 0.035)),
				winmat
			)
	for side in [-1, 1]:
		_box(
			tower,
			Vector3(0.12, size.y + 0.4, 0.16),
			Vector3(side * size.x * 0.43, size.y * 0.5, size.z * 0.5 + 0.08),
			metal
		)
	if rng.randf() < 0.8:
		var mast := CylinderMesh.new()
		mast.top_radius = 0.045
		mast.bottom_radius = 0.11
		mast.height = rng.randf_range(4, 10)
		_mesh(tower, mast, metal, Vector3(0, size.y + 3, 0))
		_mesh(
			tower,
			SphereMesh.new(),
			magenta,
			Vector3(0, size.y + 6, 0),
			Vector3.ZERO,
			Vector3(0.16, 0.16, 0.16)
		)


func _build_vehicle() -> void:
	vehicle = Node3D.new()
	vehicle.name = "ION_RACER"
	vehicle.position = Vector3(0, 0.2, 0)
	add_child(vehicle)
	var hull := _mat(Color(0.11, 0.17, 0.23), 0.22, 0.92)
	var armor := _mat(Color(0.25, 0.35, 0.44), 0.27, 0.88)
	var black := _mat(Color(0.012, 0.025, 0.04), 0.16, 0.8)
	var cyan := _mat(Color(0.13, 0.86, 1.0), 0.18, 0.35, 3.6)
	var amber := _mat(Color(1.0, 0.24, 0.055), 0.18, 0.22, 4.0)
	var red := _mat(Color(1.0, 0.025, 0.09), 0.2, 0.15, 2.6)
	# Longitudinal rings form an original tapered, faceted chassis silhouette.
	var body_mesh := _loft_mesh()
	_mesh(vehicle, body_mesh, hull, Vector3(0, 0, 0))
	# plated nose and cockpit canopy
	var nose := PrismMesh.new()
	nose.size = Vector3(1.15, 0.42, 2.5)
	_mesh(vehicle, nose, armor, Vector3(0, 0.12, -2.0), Vector3(0, 0, 0), Vector3(0.8, 0.72, 1.0))
	var canopy := SphereMesh.new()
	canopy.radius = 0.7
	canopy.height = 1.0
	_mesh(vehicle, canopy, black, Vector3(0, 0.48, -0.52), Vector3.ZERO, Vector3(0.72, 0.42, 1.32))
	_mesh(
		vehicle,
		TorusMesh.new(),
		cyan,
		Vector3(0, 0.45, -0.5),
		Vector3(90, 0, 0),
		Vector3(0.64, 0.76, 1.1)
	)
	for side in [-1, 1]:
		var wing := PrismMesh.new()
		wing.size = Vector3(2.7, 0.19, 1.85)
		_mesh(
			vehicle,
			wing,
			armor,
			Vector3(side * 1.48, 0.02, 0.28),
			Vector3(0, 0, side * -10),
			Vector3(1, 1, 1)
		)
		var led := BoxMesh.new()
		led.size = Vector3(2.0, 0.055, 0.09)
		_mesh(vehicle, led, cyan, Vector3(side * 1.45, 0.13, 0.03), Vector3(0, 0, side * -8))
		# detailed twin ion-drive assemblies, layered rings and exhaust.
		var engine := Node3D.new()
		engine.position = Vector3(side * 0.68, 0.08, 1.42)
		vehicle.add_child(engine)
		var shell := CylinderMesh.new()
		shell.top_radius = 0.36
		shell.bottom_radius = 0.48
		shell.height = 0.82
		shell.radial_segments = 12
		_mesh(engine, shell, black, Vector3.ZERO, Vector3(90, 0, 0))
		var ring := TorusMesh.new()
		ring.inner_radius = 0.25
		ring.outer_radius = 0.34
		ring.rings = 24
		ring.ring_segments = 8
		_mesh(engine, ring, cyan, Vector3(0, 0, 0.43))
		var flame := PrismMesh.new()
		flame.size = Vector3(0.45, 0.45, 1.5)
		var flame_node := _mesh(
			engine, flame, amber, Vector3(0, 0, 1.15), Vector3.ZERO, Vector3(0.8, 0.8, 1.0)
		)
		engine_flames.append(flame_node)
		var core_flame := _mesh(
			engine, flame, cyan, Vector3(0, 0, 1.03), Vector3.ZERO, Vector3(0.42, 0.42, 0.95)
		)
		engine_flames.append(core_flame)
		var engine_light := OmniLight3D.new()
		engine_light.position = Vector3(side * 0.68, 0.1, 2.1)
		engine_light.light_color = Color(1, 0.23, 0.06)
		engine_light.light_energy = 3
		engine_light.omni_range = 10
		vehicle.add_child(engine_light)
		engine_lights.append(engine_light)
		var brake := BoxMesh.new()
		brake.size = Vector3(0.55, 0.1, 0.08)
		_mesh(vehicle, brake, red, Vector3(side * 0.72, 0.31, 1.82))
		var emitter := SphereMesh.new()
		emitter.radius = 0.17
		emitter.height = 0.34
		_mesh(vehicle, emitter, cyan, Vector3(side * 0.55, -0.22, 0.2))
	# underbody keel, vent banks and contrasting armor strips.
	_box(vehicle, Vector3(0.24, 0.22, 2.45), Vector3(0, -0.22, 0.18), black)
	for vent in 5:
		_box(
			vehicle,
			Vector3(0.11, 0.035, 0.38),
			Vector3(-0.36 + float(vent) * 0.18, 0.35, 0.75),
			black
		)
	camera = Camera3D.new()
	camera.position = Vector3(0, 3.25, 9.2)
	camera.fov = 68
	vehicle.add_child(camera)
	camera.current = true
	camera.look_at(Vector3(0, 0.4, -10))


func _loft_mesh() -> ArrayMesh:
	var rings := [
		Vector3(0.34, 0.19, 0.27),
		Vector3(0.65, 0.32, 0.55),
		Vector3(0.76, 0.43, -0.25),
		Vector3(0.63, 0.38, -1.25),
		Vector3(0.4, 0.26, -2.25),
		Vector3(0.18, 0.14, -3.0)
	]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var inds := PackedInt32Array()
	var sides := 10
	for r in rings.size():
		for s in sides:
			var a := TAU * float(s) / float(sides)
			verts.append(Vector3(cos(a) * rings[r].x, sin(a) * rings[r].y + 0.12, rings[r].z))
			norms.append(Vector3(cos(a), sin(a), 0.0).normalized())
	for r in rings.size() - 1:
		for s in sides:
			var a := r * sides + s
			var b := r * sides + (s + 1) % sides
			var c := (r + 1) * sides + s
			var d := (r + 1) * sides + (s + 1) % sides
			inds.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = inds
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _build_rain() -> void:
	var count := 950
	rain_points.resize(count)
	rain_speed.resize(count)
	for i in count:
		rain_points[i] = Vector3(
			rng.randf_range(-20, 20), rng.randf_range(0, 18), rng.randf_range(-75, 5)
		)
		rain_speed[i] = rng.randf_range(15, 34)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = rain_points
	rain_surface = ArrayMesh.new()
	rain_surface.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arrays)
	var rain_mat := StandardMaterial3D.new()
	rain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_mat.albedo_color = Color(0.36, 0.72, 0.95, 0.6)
	rain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_mat.point_size = 2.0
	rain_mesh = MeshInstance3D.new()
	rain_mesh.mesh = rain_surface
	rain_mesh.material_override = rain_mat
	add_child(rain_mesh)


func _build_interface() -> void:
	hud = CanvasLayer.new()
	hud.layer = 10
	add_child(hud)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)
	hud_box = Label.new()
	hud_box.position = Vector2(32, 22)
	hud_box.add_theme_font_size_override("font_size", 16)
	hud_box.add_theme_color_override("font_color", Color(0.55, 0.88, 1))
	root.add_child(hud_box)
	speed_label = Label.new()
	speed_label.anchor_left = 1
	speed_label.anchor_top = 1
	speed_label.anchor_right = 1
	speed_label.anchor_bottom = 1
	speed_label.offset_left = -250
	speed_label.offset_top = -152
	speed_label.offset_right = -34
	speed_label.offset_bottom = -78
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_label.add_theme_font_size_override("font_size", 56)
	speed_label.add_theme_color_override("font_color", Color(0.74, 0.94, 1))
	root.add_child(speed_label)
	boost_bar = _progress(root, Vector2(1, 1), Vector2(-260, -39), Color(0.18, 0.79, 1))
	boost_bar.offset_top = -58
	boost_bar.offset_bottom = -42
	integrity_bar = _progress(root, Vector2(0, 0), Vector2(240, 16), Color(0.98, 0.23, 0.33))
	integrity_bar.position = Vector2(32, 76)
	integrity_bar.size = Vector2(220, 14)
	var pause_btn := _ui_button(root, "Ⅱ", Vector2(-78, 22), Vector2(54, 54))
	pause_btn.anchor_left = 1
	pause_btn.anchor_right = 1
	pause_btn.pressed.connect(_pause)
	mobile_controls = Control.new()
	mobile_controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mobile_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mobile_controls)
	_build_touch_controls()
	menu = Control.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(menu)


func _progress(parent: Control, anchor: Vector2, offsets: Vector2, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.min_value = 0
	bar.max_value = 100
	bar.value = 100
	bar.anchor_left = anchor.x
	bar.anchor_right = anchor.x
	bar.anchor_top = anchor.y
	bar.anchor_bottom = anchor.y
	bar.offset_left = offsets.x
	bar.offset_right = offsets.y
	bar.offset_top = -18
	bar.offset_bottom = 0
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.12, 0.18, 0.85)
	bg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	parent.add_child(bar)
	return bar


func _ui_button(parent: Control, text: String, pos: Vector2, size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = size
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", Color(0.79, 0.94, 1))
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.09, 0.15, 0.86)
	style.border_color = Color(0.22, 0.71, 0.88, 0.8)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	b.add_theme_stylebox_override("normal", style)
	parent.add_child(b)
	return b


func _build_touch_controls() -> void:
	joystick = Control.new()
	joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joystick.position = Vector2(48, -218)
	joystick.size = Vector2(160, 160)
	joystick.mouse_filter = Control.MOUSE_FILTER_STOP
	mobile_controls.add_child(joystick)
	var rim := Panel.new()
	rim.position = Vector2(0, 0)
	rim.size = Vector2(152, 152)
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color(0.03, 0.16, 0.24, 0.38)
	rs.border_color = Color(0.35, 0.83, 1, 0.7)
	rs.set_border_width_all(3)
	rs.set_corner_radius_all(76)
	rim.add_theme_stylebox_override("panel", rs)
	joystick.add_child(rim)
	var knob := Label.new()
	knob.name = "Knob"
	knob.text = "◉"
	knob.position = Vector2(48, 41)
	knob.size = Vector2(60, 65)
	knob.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	knob.add_theme_font_size_override("font_size", 48)
	knob.add_theme_color_override("font_color", Color(0.58, 0.9, 1, 0.9))
	knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joystick.add_child(knob)
	var labels = [
		["DRIFT", Vector2(-142, -222), Vector2(86, 68), "drift"],
		["BOOST", Vector2(-242, -182), Vector2(90, 76), "boost"],
		["BRAKE", Vector2(-154, -120), Vector2(84, 68), "brake"],
		["THRUST", Vector2(-116, -205), Vector2(110, 110), "thrust"]
	]
	for item in labels:
		var b := _ui_button(mobile_controls, item[0], item[1], item[2])
		b.anchor_left = 1
		b.anchor_right = 1
		b.anchor_top = 1
		b.anchor_bottom = 1
		var action: String = item[3]
		b.button_down.connect(func(): held[action] = true)
		b.button_up.connect(func(): held[action] = false)
		b.mouse_filter = Control.MOUSE_FILTER_STOP


func _show_menu() -> void:
	for child in menu.get_children():
		child.queue_free()
	menu.visible = true
	var shade := ColorRect.new()
	shade.color = Color(0.005, 0.015, 0.035, 0.82)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(shade)
	var title := Label.new()
	title.text = "GRAVITY\nZERO"
	title.position = Vector2(0, 90)
	title.size = Vector2(1280, 205)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 88)
	title.add_theme_color_override("font_color", Color(0.63, 0.91, 1))
	menu.add_child(title)
	var sub := Label.new()
	sub.text = "N E O N   D E S C E N T     //     NIGHT RUN"
	sub.position = Vector2(0, 288)
	sub.size = Vector2(1280, 38)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", Color(0.8, 0.43, 0.78))
	menu.add_child(sub)
	var play := _ui_button(menu, "START DESCENT", Vector2(0, 0), Vector2(300, 76))
	play.anchor_left = 0.5
	play.anchor_right = 0.5
	play.position = Vector2(-150, 365)
	play.add_theme_font_size_override("font_size", 25)
	play.pressed.connect(_start_run)
	var hint := Label.new()
	hint.text = "TOUCH STEERING  •  THRUST  •  BOOST  •  DRIFT"
	hint.position = Vector2(0, 540)
	hint.size = Vector2(1280, 32)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(0.67, 0.78, 0.86))
	menu.add_child(hint)


func _start_run() -> void:
	run_active = true
	paused = false
	menu.visible = false
	velocity = 20
	boost = 100
	integrity = 100
	distance = 0
	score = 0
	vehicle.position = Vector3(0, 0.2, 0)
	get_tree().paused = false


func _pause() -> void:
	if not run_active and not paused:
		return
	paused = not paused
	get_tree().paused = paused
	if paused:
		_show_pause()
	else:
		menu.visible = false


func _show_pause() -> void:
	for child in menu.get_children():
		child.queue_free()
	menu.visible = true
	var shade := ColorRect.new()
	shade.color = Color(0.005, 0.015, 0.035, 0.86)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.add_child(shade)
	var title := Label.new()
	title.text = "RUN SUSPENDED"
	title.position = Vector2(0, 180)
	title.size = Vector2(1280, 90)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color(0.6, 0.9, 1))
	menu.add_child(title)
	var resume := _ui_button(menu, "RESUME", Vector2(0, 0), Vector2(280, 70))
	resume.anchor_left = 0.5
	resume.anchor_right = 0.5
	resume.position = Vector2(-140, 315)
	resume.pressed.connect(_pause)
	var restart := _ui_button(menu, "RESTART", Vector2(0, 0), Vector2(280, 64))
	restart.anchor_left = 0.5
	restart.anchor_right = 0.5
	restart.position = Vector2(-140, 405)
	restart.pressed.connect(_restart)


func _restart() -> void:
	get_tree().paused = false
	run_active = false
	paused = false
	_show_menu()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if (
			event.pressed
			and event.position.x < get_viewport().get_visible_rect().size.x * 0.48
			and joystick_touch == -1
		):
			joystick_touch = event.index
			joystick_center = event.position
			touch_steer = 0
		elif not event.pressed and event.index == joystick_touch:
			joystick_touch = -1
			touch_steer = 0
			_move_knob(Vector2.ZERO)
	elif event is InputEventScreenDrag and event.index == joystick_touch:
		var delta: Vector2 = event.position - joystick_center
		touch_steer = clampf(delta.x / 70.0, -1, 1)
		_move_knob(delta.limit_length(48))
	elif event is InputEventKey:
		keys[event.keycode] = event.pressed
		if event.pressed and event.keycode == KEY_ESCAPE:
			_pause()
		if event.pressed and event.keycode == KEY_C:
			camera_mode = (camera_mode + 1) % 2
		if event.pressed and event.keycode == KEY_F3:
			preset = (preset + 1) % 4
			_apply_preset()


func _move_knob(delta: Vector2) -> void:
	if joystick == null:
		return
	var knob := joystick.get_node_or_null("Knob") as Label
	if knob:
		knob.position = Vector2(48, 41) + delta


func _process(delta: float) -> void:
	if not run_active or paused:
		return
	time_alive += delta
	var accelerate: bool = (
		held.thrust or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	)
	var brake: bool = held.brake or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	var boosting: bool = (held.boost or Input.is_key_pressed(KEY_SHIFT)) and boost > 0
	var drift: bool = held.drift or Input.is_key_pressed(KEY_SPACE)
	var steer_input := touch_steer
	if absf(steer_input) < 0.06:
		steer_input = (
			float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))
			- float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
		)
	var acceleration := 33.0 if accelerate else (-44.0 if brake else -7.0)
	velocity = clampf(velocity + acceleration * delta + (54.0 * delta if boosting else 0.0), 0, 340)
	if boosting:
		boost = maxf(0, boost - 25 * delta)
	else:
		boost = minf(100, boost + 8 * delta)
	steering = move_toward(steering, steer_input, delta * 4.5)
	vehicle.position.x = clampf(
		vehicle.position.x + steering * (2.6 + velocity / 90.0) * delta, -7.2, 7.2
	)
	vehicle.position.y = 0.2 + sin(time_alive * 4.0) * 0.045
	vehicle.rotation.z = lerpf(vehicle.rotation.z, -steering * 0.24, delta * 3.0)
	vehicle.rotation.x = lerpf(
		vehicle.rotation.x, -0.07 if boosting else (-0.035 if accelerate else 0.0), delta * 2.0
	)
	for engine in engine_flames:
		engine.scale.z = 1.0 + velocity / 180.0 + (0.8 if boosting else 0.0)
	for lamp in engine_lights:
		lamp.light_energy = 2.4 + velocity / 70.0 + (5.0 if boosting else 0.0)
	var road_shift := velocity / 3.6 * delta
	for road in road_roots:
		road.position.z += road_shift
		if road.position.z > ROAD_LENGTH:
			road.position.z -= ROAD_LENGTH * SEGMENTS
	for city in city_roots:
		city.position.z += road_shift * 0.14
		if city.position.z > ROAD_LENGTH * 1.5:
			city.position.z -= ROAD_LENGTH * 6
	distance += velocity / 3600.0 * delta
	score += int(velocity * delta * (2.0 if drift else 1.0))
	var target := Vector3(vehicle.position.x * 0.52, 3.35, 9.3 + velocity * 0.008)
	camera.position = camera.position.lerp(target, 1.0 - exp(-delta * 3.2))
	camera.look_at(Vector3(vehicle.position.x * 0.3, 0.25, -10))
	camera.fov = lerpf(camera.fov, 68.0 + velocity / 17.0 + (8.0 if boosting else 0.0), delta * 2.0)
	_update_rain(delta)
	speed_label.text = "%03d  KM/H" % int(velocity)
	hud_box.text = "DISTANCE  %.1f KM     SCORE  %06d" % [distance, score]
	boost_bar.value = boost
	integrity_bar.value = integrity


func _update_rain(delta: float) -> void:
	for i in rain_points.size():
		var p := rain_points[i]
		p.y -= rain_speed[i] * delta
		p.z += velocity / 3.6 * delta + 7.0 * delta
		if p.y < -1:
			p.y = 18.0 + rng.randf() * 5.0
			p.x = vehicle.position.x + rng.randf_range(-18, 18)
			p.z = -rng.randf_range(0, 80)
		rain_points[i] = p
	rain_surface.surface_update_vertex_region(0, 0, rain_points.to_byte_array())


func _apply_preset() -> void:
	var env := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env and env.environment:
		env.environment.glow_enabled = preset >= 2
		env.environment.glow_intensity = [0.2, 0.32, 0.46, 0.58][preset]


func _resize_ui() -> void:
	# Anchored HUD scales against the live viewport; no hard-coded desktop-only canvas.
	if mobile_controls and not OS.has_feature("android") and not OS.has_feature("ios"):
		mobile_controls.visible = get_viewport().get_visible_rect().size.x < 1000
