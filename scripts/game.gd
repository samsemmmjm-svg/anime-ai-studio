extends Node3D

const ROOM_NAMES = ["MEDICAL BAY", "MAINTENANCE", "OBSERVATION TUNNEL", "GENERATOR WING", "BIO-LAB / QUARANTINE", "SECURITY CONTROL", "ESCAPE POD"]
const LOGS = ["CREW LOG 01 — The pressure alarms stopped at 03:17. Nobody remembers turning them off.", "FACILITY AI — Power grid unstable. Restore all three generator breakers.", "CREW LOG 07 — Something outside the glass followed my flashlight. It has an eye.", "FACILITY AI — Lockdown override requires the generator keycard and security terminal."]
var player: CharacterBody3D
var camera: Camera3D
var player_capsule: CapsuleShape3D
var flashlight: SpotLight3D
var monster: CharacterBody3D
var eye: MeshInstance3D
var objective: Label
var subtitle: Label
var prompt: Label
var menu: Control
var hud: Control
var ui_layer: CanvasLayer
var joy_origin := Vector2.ZERO
var joy_vector := Vector2.ZERO
var joy_touch := -1
var touch_look := -1
var touch_sprinting := false
var prev_touch := Vector2.ZERO
var joystick_visual: Label
var joystick_home := Vector2.ZERO
var look_sensitivity := 0.003
var is_mobile := false
var started := false
var paused := false
var crouched := false
var hidden := false
var power_on := true
var eye_event := false
var eye_timer := 0.0
var stamina := 100.0
var battery := 100.0
var breakers := 0
var objective_step := 0
var interact_target := ""
var monster_state := "PATROL"
var monster_timer := 0.0
var health := 100.0
var world_time := 0.0
var mat_metal: StandardMaterial3D
var mat_rust: StandardMaterial3D
var mat_glass: StandardMaterial3D
var mat_dark: StandardMaterial3D
var mat_floor: StandardMaterial3D
var mat_warning: StandardMaterial3D
var facility_lights: Array[OmniLight3D] = []

func _ready() -> void:
	is_mobile = OS.has_feature("android") or OS.has_feature("ios")
	_build_materials()
	_build_world()
	_build_player()
	_build_monster()
	_build_ui()
	_show_menu()

func _build_materials() -> void:
	var grain := NoiseTexture2D.new()
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.055
	noise.fractal_octaves = 3
	grain.noise = noise
	grain.width = 128
	grain.height = 128
	grain.seamless = true
	mat_metal = _material(Color(0.34,0.43,0.46), 0.48, 0.78)
	mat_metal.albedo_texture = grain
	mat_metal.uv1_scale = Vector3(5,5,5)
	mat_rust = _material(Color(0.44,0.19,0.105), 0.82, 0.58)
	mat_rust.albedo_texture = grain
	mat_rust.uv1_scale = Vector3(4,4,4)
	mat_floor = _material(Color(0.20,0.29,0.32),0.24,0.62)
	mat_floor.albedo_texture = grain
	mat_floor.uv1_scale = Vector3(7,7,7)
	mat_warning = _material(Color(0.85,0.39,0.065),0.72,0.24)
	mat_glass = _material(Color(0.035,0.19,0.28,0.3), 0.16, 0.42)
	mat_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_glass.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat_dark = _material(Color(0.014,0.032,0.046), 0.82, 0.28)

func _material(color: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m

func _box(parent: Node3D, name: String, pos: Vector3, size: Vector3, material: Material, collision := true) -> MeshInstance3D:
	var body: StaticBody3D
	if collision:
		body = StaticBody3D.new()
		body.name = name
		body.position = pos
		parent.add_child(body)
	var mesh := MeshInstance3D.new()
	mesh.name = name + "Mesh"
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.material_override = material
	if collision:
		body.add_child(mesh)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		body.add_child(cs)
	else:
		mesh.position = pos
		parent.add_child(mesh)
	return mesh

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.045,0.095,0.13)
	e.ambient_light_energy = 0.42
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.32
	e.fog_enabled = true
	e.fog_light_color = Color(0.018,0.09,0.14)
	e.fog_density = 0.018
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35,20,0)
	sun.light_color = Color(0.13,0.3,0.42)
	sun.light_energy = 0.38
	add_child(sun)
	# Seven connected 18m station compartments. Door gaps keep navigation seamless.
	for room in range(7):
		var x := float(room) * 18.0
		var root := Node3D.new()
		root.name = ROOM_NAMES[room]
		add_child(root)
		_box(root,"Deck",Vector3(x,0,0),Vector3(18,0.5,10),mat_floor)
		_box(root,"Ceiling",Vector3(x,4.5,0),Vector3(18,0.35,10),mat_dark)
		_box(root,"Port bulkhead",Vector3(x,2.2,-5),Vector3(18,4.4,0.35),mat_rust)
		_box(root,"Starboard bulkhead",Vector3(x,2.2,5),Vector3(18,4.4,0.35),mat_rust)
		# Heavy pressure ribs and deck seams break up the boxy silhouette.
		for rib in range(5):
			var rib_x := x - 7.2 + float(rib)*3.6
			_box(root,"Port pressure rib",Vector3(rib_x,2.2,-4.74),Vector3(0.16,4.2,0.28),mat_metal,false)
			_box(root,"Starboard pressure rib",Vector3(rib_x,2.2,4.74),Vector3(0.16,4.2,0.28),mat_metal,false)
			_box(root,"Deck expansion seam",Vector3(rib_x,0.258,0),Vector3(0.045,0.012,9.3),mat_dark,false)
		_box(root,"Port cable tray",Vector3(x,4.02,-4.15),Vector3(17.5,0.18,0.34),mat_metal,false)
		_box(root,"Starboard cable tray",Vector3(x,4.02,4.15),Vector3(17.5,0.18,0.34),mat_metal,false)
		_box(root,"Yellow threshold stripe",Vector3(x,0.264,-4.45),Vector3(15,0.016,0.12),mat_warning,false)
		_box(root,"Yellow threshold stripe",Vector3(x,0.264,4.45),Vector3(15,0.016,0.12),mat_warning,false)
		var puddle_mat := _material(Color(0.025,0.12,0.17,0.62),0.12,0.34)
		puddle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		puddle_mat.metallic_specular = 0.9
		_box(root,"Oil-water puddle",Vector3(x-3.0,0.267,1.3),Vector3(3.8,0.012,1.8),puddle_mat,false)
		_box(root,"Oil-water puddle",Vector3(x+3.4,0.267,-2.7),Vector3(2.2,0.012,1.15),puddle_mat,false)
		if room != 0: _box(root,"Rear bulkhead",Vector3(x-9,2.2,0),Vector3(0.35,4.4,10),mat_rust)
		if room != 6: 
			_box(root,"Door jamb A",Vector3(x+9,2.8,-3.7),Vector3(0.45,3.2,2.6),mat_rust)
			_box(root,"Door jamb B",Vector3(x+9,2.8,3.7),Vector3(0.45,3.2,2.6),mat_rust)
		var light := OmniLight3D.new()
		light.position = Vector3(x,3.8,0)
		light.light_color = Color(0.58,0.82,0.95) if room != 3 else Color(1.0,0.035,0.018)
		light.light_energy = 1.55
		light.omni_range = 14
		root.add_child(light)
		facility_lights.append(light)
		var fixture_mat := _material(Color(0.42,0.74,0.82),0.28,0.1)
		fixture_mat.emission_enabled = true
		fixture_mat.emission = Color(0.14,0.42,0.54)
		fixture_mat.emission_energy_multiplier = 1.4
		_box(root,"Fluorescent fixture",Vector3(x,4.18,0),Vector3(3.4,0.09,0.48),fixture_mat,false)
		if room == 0:
			_box(root,"Medical bed frame",Vector3(x-3.2,0.72,1.5),Vector3(3.8,0.38,1.45),mat_metal,false)
			_box(root,"Medical mattress",Vector3(x-3.2,0.96,1.5),Vector3(3.65,0.16,1.32),_material(Color(0.27,0.36,0.38),0.88,0),false)
			_box(root,"Medical pillow",Vector3(x-4.55,1.08,1.5),Vector3(0.76,0.18,1.12),_material(Color(0.53,0.59,0.57),0.95,0),false)
			var screen_mat := _material(Color(0.06,0.28,0.32),0.24,0.12)
			screen_mat.emission_enabled = true
			screen_mat.emission = Color(0.03,0.32,0.4)
			screen_mat.emission_energy_multiplier = 1.8
			_box(root,"Medical monitor",Vector3(x-1.3,2.05,1.0),Vector3(1.15,0.84,0.14),screen_mat,false)
			_box(root,"Equipment trolley",Vector3(x+3.6,0.9,-1.7),Vector3(1.4,1.1,0.72),mat_metal,false)
		if room == 5:
			var terminal_glow := _material(Color(0.025,0.14,0.18),0.25,0.14)
			terminal_glow.emission_enabled = true
			terminal_glow.emission = Color(0.015,0.19,0.26)
			terminal_glow.emission_energy_multiplier = 1.5
			for monitor_index in range(3):
				_box(root,"Security monitor",Vector3(x+1.6+float(monitor_index)*1.3,2.6,-1.4),Vector3(1.08,0.8,0.12),terminal_glow,false)
		if room == 6:
			var pod_mesh := MeshInstance3D.new()
			var pod_shape := CapsuleMesh.new()
			pod_shape.radius = 0.92
			pod_shape.height = 4.1
			pod_mesh.mesh = pod_shape
			pod_mesh.material_override = mat_metal
			pod_mesh.position = Vector3(x+4,2.35,0)
			pod_mesh.rotation_degrees.z = 90
			pod_mesh.scale = Vector3(0.9,1.0,1.3)
			root.add_child(pod_mesh)
			_box(root,"Escape pod hatch",Vector3(x+4,2.35,0.96),Vector3(0.16,1.9,1.9),mat_rust,false)
		if room == 2:
			_box(root,"Panoramic reinforced glass",Vector3(x,2.45,-4.72),Vector3(12,3.1,0.09),mat_glass,false)
			for i in range(7): _box(root,"Window frame",Vector3(x-6+i*2,2.45,-4.8),Vector3(0.1,3.3,0.22),mat_rust,false)
			var sea := _material(Color(0.005,0.055,0.09),1,0)
			_box(root,"Abyss beyond glass",Vector3(x,1.8,-9),Vector3(40,20,0.5),sea,false)
			_build_eye(root, x)
		if room == 3:
			for z in [-3.8,3.8]: _box(root,"Generator housing",Vector3(x,1.2,z),Vector3(6,2.4,1.4),mat_rust)
		if room == 4:
			for z in [-2.5,0,2.5]: _box(root,"Specimen tank",Vector3(x,2,z),Vector3(1.1,3.2,1.7),mat_glass,false)
		if room in [1,4,5]:
			for z in [-3.5,3.5]: _box(root,"Hiding locker",Vector3(x+2,1.3,z),Vector3(1.3,2.6,1.1),mat_dark)
		if room in [0,3,4,5]:
			var term := _box(root,"Interactive console",Vector3(x+5,1.4,2.8),Vector3(1.2,2.0,0.6),mat_rust)
			term.set_meta("interactive", "breaker" if room == 3 else ("terminal" if room == 5 else "log"))
	# Pipes and cable bundles in the hub.
	for j in range(8):
		var pipe := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.12
		cyl.bottom_radius = 0.12
		cyl.height = 24
		pipe.mesh = cyl
		pipe.material_override = mat_rust
		pipe.position = Vector3(18,3.7,-4.1+j*0.04)
		pipe.rotation_degrees.z = 90
		add_child(pipe)

func _build_eye(root: Node3D, x: float) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 2.3
	sphere.height = 4.6
	eye = MeshInstance3D.new()
	eye.name = "LeviathanEye"
	eye.mesh = sphere
	eye.position = Vector3(x,1.8,-15)
	eye.material_override = _material(Color(0.38,0.018,0.025),0.28,0)
	root.add_child(eye)
	var pupil := MeshInstance3D.new()
	var ps := SphereMesh.new()
	ps.radius = 0.7
	ps.height = 1.4
	pupil.mesh = ps
	pupil.material_override = _material(Color(0.008,0.004,0.004),0.1,0)
	pupil.position = Vector3(0,0,1.9)
	eye.add_child(pupil)
	eye.visible = false

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.position = Vector3(0,1.0,0)
	add_child(player)
	var col := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.8
	player_capsule = capsule
	col.shape = capsule
	player.add_child(col)
	camera = Camera3D.new()
	camera.position = Vector3(0,0.62,0)
	camera.fov = 78
	camera.current = true
	player.add_child(camera)
	flashlight = SpotLight3D.new()
	flashlight.position = Vector3.ZERO
	flashlight.rotation_degrees.x = -4
	flashlight.light_color = Color(0.7,0.88,1)
	flashlight.light_energy = 3.2
	flashlight.spot_range = 22
	flashlight.spot_angle = 34
	camera.add_child(flashlight)

func _build_monster() -> void:
	monster = CharacterBody3D.new()
	monster.name = "Stalker"
	monster.position = Vector3(29,1,0)
	add_child(monster)
	var mesh := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.55
	capsule.height = 2.2
	mesh.mesh = capsule
	mesh.material_override = _material(Color(0.012,0.018,0.02),0.72,0)
	monster.add_child(mesh)
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.48
	shape.height = 2.0
	collision.shape = shape
	monster.add_child(collision)
	monster.visible = false

func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.name = "HUDLayer"
	ui_layer.layer = 10
	add_child(ui_layer)
	hud = Control.new()
	hud.name = "HUD"
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(hud)
	var view_size := get_viewport().get_visible_rect().size
	objective = _label(hud,Vector2(28,20),Vector2(minf(650.0,view_size.x*0.55),44),"OBJECTIVE  //  Find a way out")
	objective.add_theme_font_size_override("font_size",20)
	subtitle = _label(hud,Vector2(0,view_size.y*0.72),Vector2(view_size.x,72),"")
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size",22)
	prompt = _label(hud,Vector2(view_size.x*0.5-170,view_size.y*0.58),Vector2(340,60),"")
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bars := _label(hud,Vector2(28,view_size.y-44),Vector2(minf(450.0,view_size.x*0.42),32),"FLASHLIGHT  ■■■■■■■■■■     STAMINA  ■■■■■■■■■■")
	bars.name = "Bars"
	_button(hud,"Ⅱ",Vector2(view_size.x-84,20),Vector2(64,54),"pause")
	if is_mobile:
		_button(hud,"USE",Vector2(view_size.x-164,view_size.y-112),Vector2(138,82),"interact")
		_button(hud,"LIGHT",Vector2(view_size.x-306,view_size.y-198),Vector2(122,68),"flashlight")
		_button(hud,"RUN",Vector2(view_size.x-306,view_size.y-112),Vector2(112,64),"sprint")
		_button(hud,"CROUCH",Vector2(view_size.x-430,view_size.y-112),Vector2(112,64),"crouch")
		joystick_home = Vector2(38,view_size.y-208)
		joystick_visual = _label(hud,joystick_home,Vector2(176,170),"◉")
		joystick_visual.add_theme_font_size_override("font_size",78)
		joystick_visual.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		joystick_visual.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		joystick_visual.modulate = Color(0.7,0.85,1,0.5)
	menu = Control.new()
	menu.process_mode = Node.PROCESS_MODE_ALWAYS
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_layer.add_child(menu)

func _label(parent: Control, pos: Vector2, size: Vector2, text: String) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = pos
	l.size = size
	l.text = text
	l.add_theme_color_override("font_color",Color(0.72,0.88,0.92))
	l.add_theme_color_override("font_shadow_color",Color(0,0,0,1))
	l.add_theme_constant_override("shadow_offset_x",2)
	l.add_theme_constant_override("shadow_offset_y",2)
	parent.add_child(l)
	return l

func _button(parent: Control, text: String, pos: Vector2, size: Vector2, action: String) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = size
	b.add_theme_font_size_override("font_size",19)
	b.add_theme_color_override("font_color",Color(0.78,0.9,0.94))
	b.add_theme_color_override("font_hover_color",Color(0.98,0.72,0.48))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.025,0.075,0.09,0.78)
	normal.border_color = Color(0.27,0.58,0.64,0.9)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(12)
	normal.shadow_color = Color(0,0,0,0.45)
	normal.shadow_size = 8
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.07,0.17,0.19,0.95)
	hover.border_color = Color(0.78,0.4,0.19,1)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.28,0.12,0.07,0.95)
	b.add_theme_stylebox_override("normal",normal)
	b.add_theme_stylebox_override("hover",hover)
	b.add_theme_stylebox_override("pressed",pressed)
	b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	b.pressed.connect(_button_action.bind(action))
	if action == "sprint":
		b.button_down.connect(func(): touch_sprinting = true)
		b.button_up.connect(func(): touch_sprinting = false)
	parent.add_child(b)
	return b

func _show_menu() -> void:
	for c in menu.get_children(): c.queue_free()
	var shade := ColorRect.new()
	shade.color = Color(0.005,0.018,0.03,0.88)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.add_child(shade)
	var title := _label(menu,Vector2(0,145),Vector2(1280,100),"P R O J E C T   A B Y S S")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",48)
	var tagline := _label(menu,Vector2(0,245),Vector2(1280,42),"11,000 METERS BELOW THE PACIFIC  //  NO ONE IS COMING")
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var start := _button(menu,"DESCEND",Vector2(500,340),Vector2(280,64),"start")
	start.add_theme_font_size_override("font_size",26)
	var controls := _label(menu,Vector2(0,625),Vector2(1280,40),"WASD MOVE   •   MOUSE LOOK   •   E INTERACT   •   F FLASHLIGHT   •   SHIFT SPRINT")
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if is_mobile: controls.text = "LEFT THUMB MOVE   •   RIGHT SIDE LOOK   •   USE TO INTERACT"

func _button_action(action: String) -> void:
	match action:
		"start":
			started = true
			menu.visible = false
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if not is_mobile else Input.MOUSE_MODE_VISIBLE
			_show_log(LOGS[0])
		"interact": _interact()
		"flashlight": flashlight.visible = not flashlight.visible
		"pause": _toggle_pause()
		"resume":
			paused = false
			get_tree().paused = false
			menu.visible = false
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if not is_mobile else Input.MOUSE_MODE_VISIBLE
		"restart": get_tree().reload_current_scene()
		"crouch": _toggle_crouch()
		"sprint": pass

func _toggle_crouch() -> void:
	crouched = not crouched
	player_capsule.height = 1.12 if crouched else 1.8
	camera.position.y = 0.18 if crouched else 0.62

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE: _toggle_pause()
		elif event.keycode == KEY_E: _interact()
		elif event.keycode == KEY_F: flashlight.visible = not flashlight.visible
		elif event.keycode == KEY_C: _toggle_crouch()
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.rotate_y(-event.relative.x*look_sensitivity)
		camera.rotate_x(-event.relative.y*look_sensitivity)
		camera.rotation.x = clamp(camera.rotation.x,-1.25,1.25)
	if event is InputEventScreenTouch:
		if event.pressed:
			var viewport_width := get_viewport().get_visible_rect().size.x
			if event.position.x > viewport_width*0.48 and touch_look == -1:
				touch_look = event.index
				prev_touch = event.position
			elif event.position.x <= viewport_width*0.48 and joy_touch == -1:
				joy_touch = event.index
				joy_origin = event.position
				joy_vector = Vector2.ZERO
				if joystick_visual != null:
					joystick_visual.position = joy_origin - joystick_visual.size*0.5
		else:
			if event.index == touch_look:
				touch_look = -1
			if event.index == joy_touch:
				joy_touch = -1
				joy_vector = Vector2.ZERO
				if joystick_visual != null:
					joystick_visual.position = joystick_home
	if event is InputEventScreenDrag:
		if event.index == touch_look:
			player.rotate_y(-event.relative.x*look_sensitivity*1.8)
			camera.rotate_x(-event.relative.y*look_sensitivity*1.8)
			camera.rotation.x = clamp(camera.rotation.x,-1.25,1.25)
		elif event.index == joy_touch:
			joy_vector = (event.position-joy_origin).limit_length(80)/80
			if joystick_visual != null:
				joystick_visual.position = joy_origin + joy_vector*58.0 - joystick_visual.size*0.5

func _toggle_pause() -> void:
	if not started: return
	paused = not paused
	get_tree().paused = paused
	if paused:
		menu.visible = true
		for c in menu.get_children(): c.queue_free()
		var shade := ColorRect.new()
		shade.color = Color(0.005,0.018,0.03,0.9)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		menu.add_child(shade)
		var t := _label(menu,Vector2(0,190),Vector2(1280,80),"PAUSED  //  THE OCEAN IS LISTENING")
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.add_theme_font_size_override("font_size",34)
		_button(menu,"RESUME",Vector2(500,310),Vector2(280,64),"resume")
		_button(menu,"RESTART",Vector2(500,395),Vector2(280,64),"restart")
	else:
		menu.visible = false
		get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if not is_mobile else Input.MOUSE_MODE_VISIBLE

func _process(delta: float) -> void:
	if not started or paused: return
	world_time += delta
	for light_index in range(facility_lights.size()):
		var lamp := facility_lights[light_index]
		if power_on:
			var flicker := 0.88 + 0.12 * absf(sin(world_time * (5.1 + float(light_index)*0.31)))
			if fmod(world_time + float(light_index),17.0) < 0.12:
				flicker *= 0.18
			lamp.light_energy = 1.55 * flicker
		else:
			lamp.light_energy = 0.08 if light_index % 3 == 0 else 0.0
	if eye != null and world_time > 22 and not eye_event:
		eye_event = true
		eye.visible = true
		eye_timer = 0
		_show_log("HULL INTEGRITY WARNING — IMPACT DETECTED OUTSIDE OBSERVATION TUNNEL")
	if eye_event and eye.visible:
		eye_timer += delta
		var target := player.global_position + Vector3(0,0.5,0)
		eye.look_at(target)
		eye.position.z = lerp(eye.position.z,-12.2,delta*0.12)
		if eye_timer > 10:
			eye.visible = false
			power_on = false
			monster.visible = true
			_show_log("POWER FAILURE — UNKNOWN CONTACT MOVING THROUGH THE FACILITY")
			objective.text = "OBJECTIVE  //  Restore generator power and find the security keycard"
	if flashlight.visible: battery = max(0,battery-delta*0.7)
	if battery <= 0: flashlight.visible = false
	var running := Input.is_action_pressed("sprint") or touch_sprinting or joy_vector.length() > 0.95
	stamina = clamp(stamina + (1.2 if not running else -2.5)*delta,0,100)
	var input := Input.get_vector("move_left","move_right","move_forward","move_back")
	if joy_vector.length() > 0.08: input = Vector2(joy_vector.x,-joy_vector.y)
	var dir := (player.transform.basis*Vector3(input.x,0,input.y)).normalized()
	var speed := (5.5 if running and stamina > 0 else 3.2) * (0.55 if crouched or hidden else 1.0)
	player.velocity.x = dir.x*speed
	player.velocity.z = dir.z*speed
	player.velocity.y -= 18*delta
	player.move_and_slide()
	player.global_position.x = clamp(player.global_position.x,-7,115)
	if player.global_position.y < -4: _death()
	var room := clampi(int((player.global_position.x+9)/18),0,6)
	if room != objective_step and room < 7: objective_step = room
	if objective_step == 0: objective.text = "OBJECTIVE  //  Search the Medical Bay for an exit"
	elif objective_step == 1: objective.text = "OBJECTIVE  //  Follow the corridor to the observation tunnel"
	elif objective_step == 2: objective.text = "OBJECTIVE  //  Something is watching from outside"
	elif objective_step >= 3 and objective_step < 6 and breakers < 3: objective.text = "OBJECTIVE  //  Restore generator breakers (%d/3)" % breakers
	elif objective_step == 6: objective.text = "OBJECTIVE  //  Enter the escape pod"
	_check_interaction()
	_update_monster(delta)
	var bars := hud.get_node_or_null("Bars")
	if bars: bars.text = "FLASHLIGHT  " + "■".repeat(int(battery/10)) + "□".repeat(10-int(battery/10)) + "    STAMINA  " + "■".repeat(int(stamina/10)) + "□".repeat(10-int(stamina/10))
	if room == 6 and Input.is_action_just_pressed("interact"): _victory()

func _check_interaction() -> void:
	interact_target = ""
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(camera.global_position,camera.global_position-camera.global_transform.basis.z*3.0)
	var hit := space.intersect_ray(query)
	if hit and hit.collider is StaticBody3D:
		var n: String = hit.collider.name
		if n.to_lower().contains("console"): interact_target = "breaker"
		elif n.to_lower().contains("locker"): interact_target = "locker"
		elif n.to_lower().contains("door"): interact_target = "door"
	prompt.text = "[ E ]  " + ("INTERACT / HIDE" if interact_target == "locker" else "INTERACT") if interact_target != "" else ""

func _interact() -> void:
	if hidden:
		hidden = false
		player.visible = true
		return
	match interact_target:
		"breaker":
			if breakers < 3:
				breakers += 1
				_show_log("GENERATOR BREAKER ENGAGED — %d OF 3" % breakers)
				if breakers == 3: _show_log("Three breakers online. Main power lever engaged remotely.")
			else: _show_log("BREAKER %d/3 RESTORED" % breakers)
		"locker":
			hidden = true
			player.visible = false
			_show_log("HOLD YOUR BREATH. Something is moving nearby.")
		"door": _show_log("The hydraulic door is jammed. Power is required.")
		"":
			if player.global_position.x > 105: _victory()
			else: _show_log(LOGS[randi_range(0,LOGS.size()-1)])

func _show_log(text: String) -> void:
	subtitle.text = text
	get_tree().create_timer(5.0).timeout.connect(func(): if is_instance_valid(subtitle): subtitle.text = "")

func _update_monster(delta: float) -> void:
	if not monster.visible: return
	monster_timer += delta
	var distance := monster.global_position.distance_to(player.global_position)
	var player_room := int(player.global_position.x/18)
	var monster_room := int(monster.global_position.x/18)
	var sees_player: bool = distance < 19.0 and absf(player.global_position.z - monster.global_position.z) < 11.0
	if sees_player and (flashlight.visible or Input.is_action_pressed("sprint")) and not hidden: monster_state = "CHASE"
	elif sees_player and monster_state == "PATROL": monster_state = "INVESTIGATE"
	elif monster_timer > 8: monster_state = "SEARCH" if monster_state == "CHASE" else "PATROL"; monster_timer = 0
	if monster_state == "CHASE" and not hidden:
		monster.look_at(player.global_position)
		monster.velocity = (player.global_position-monster.global_position).normalized()*3.8
		monster.move_and_slide()
		if distance < 1.3: _death()
	elif monster_state == "INVESTIGATE":
		monster.velocity = Vector3(1.2,0,0)
		monster.move_and_slide()
	else:
		monster.position.x += sin(world_time*0.35)*delta*1.4
	if hidden and distance < 4: health -= delta*0.4

func _death() -> void:
	started = false
	get_tree().paused = false
	menu.visible = true
	for c in menu.get_children(): c.queue_free()
	var shade := ColorRect.new()
	shade.color = Color(0.12,0,0,0.9)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.add_child(shade)
	var t := _label(menu,Vector2(0,200),Vector2(1280,80),"LOST TO THE ABYSS")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size",42)
	_button(menu,"RESTART",Vector2(500,330),Vector2(280,64),"restart")

func _victory() -> void:
	started = false
	menu.visible = true
	for c in menu.get_children(): c.queue_free()
	var shade := ColorRect.new()
	shade.color = Color(0.005,0.05,0.07,0.94)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.add_child(shade)
	var t := _label(menu,Vector2(0,165),Vector2(1280,100),"SURFACE CONTACT")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size",44)
	var line := _label(menu,Vector2(0,270),Vector2(1280,80),"The pod breaks the surface. In the silence, you hear one last hull groan.")
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(menu,"PLAY AGAIN",Vector2(500,390),Vector2(280,64),"restart")
