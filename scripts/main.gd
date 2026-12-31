extends Node3D

const GameStateScript = preload("res://scripts/game_state.gd")
const TankFactoryScript = preload("res://scripts/tank_factory.gd")
const WorldBuilderScript = preload("res://scripts/world_builder.gd")
const TankControllerScript = preload("res://scripts/tank_controller.gd")
const BallisticsScript = preload("res://scripts/ballistics.gd")
const TouchJoystickScript = preload("res://scripts/touch_joystick.gd")
const UIFactory = preload("res://scripts/ui_factory.gd")

var state: RefCounted
var mode := "menu"
var world_mode := "proving"
var world_root: Node3D
var ui_layer: CanvasLayer
var ui_root: Control
var camera: Camera3D
var sun_light: DirectionalLight3D
var menu_tank: Node3D
var tank_visual: Node3D
var tank_controller: CharacterBody3D
var targets: Array = []
var mud_zones: Array = []
var plates: Array = []
var shells: Array = []
var menu_ui: Control
var garage_ui: Control
var battle_ui: Control
var scenario_modal: Control
var settings_modal: Control
var pause_modal: Control
var settings_tab_content: VBoxContainer
var garage_drawer: PanelContainer
var stats_box: VBoxContainer
var garage_message: Label
var current_garage_category := ""
var drive_joystick: Control
var aim_joystick: Control
var status_label: Label
var message_label: Label
var scope_button: Button
var fps_label: Label
var message_timer := 0.0
var scoped := false
var orbit_yaw := 0.65
var orbit_pitch := 0.35
var orbit_distance := 10.0
var touches: Dictionary = {}
var engine_player: AudioStreamPlayer
var cannon_player: AudioStreamPlayer
var ui_player: AudioStreamPlayer

func _ready() -> void:
	state = GameStateScript.new()
	_setup_audio()
	camera = Camera3D.new()
	camera.fov = 70.0
	add_child(camera)
	camera.current = true
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)
	ui_root = Control.new()
	UIFactory.full_rect(ui_root)
	ui_root.theme = UIFactory.make_theme()
	ui_layer.add_child(ui_root)
	var overlay := Control.new()
	UIFactory.full_rect(overlay)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(overlay)
	fps_label = UIFactory.label("", 16)
	UIFactory.place(fps_label, Vector2(1130, 18), Vector2(130, 28))
	overlay.add_child(fps_label)
	apply_settings()
	show_main_menu()

func _setup_audio() -> void:
	for bus_name in ["Engine", "Cannon", "UI"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var index := AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus_name)
			AudioServer.set_bus_send(index, "Master")
	engine_player = AudioStreamPlayer.new()
	engine_player.stream = load("res://assets/audio/engine_loop.wav")
	engine_player.bus = "Engine"
	add_child(engine_player)
	cannon_player = AudioStreamPlayer.new()
	cannon_player.stream = load("res://assets/audio/cannon.wav")
	cannon_player.bus = "Cannon"
	add_child(cannon_player)
	ui_player = AudioStreamPlayer.new()
	ui_player.stream = load("res://assets/audio/ui_click.wav")
	ui_player.bus = "UI"
	add_child(ui_player)

func _process(delta: float) -> void:
	if fps_label.visible:
		fps_label.text = "FPS: %d" % Engine.get_frames_per_second()
	if mode == "menu" and is_instance_valid(menu_tank):
		menu_tank.rotation.y += delta * 0.15
	elif mode == "garage":
		_update_garage_camera()
	elif mode == "battle":
		_update_battle(delta)

func _clear_ui() -> void:
	for child in ui_root.get_children():
		ui_root.remove_child(child)
		child.queue_free()
	menu_ui = null
	garage_ui = null
	battle_ui = null
	scenario_modal = null
	settings_modal = null
	pause_modal = null
	settings_tab_content = null
	garage_drawer = null
	stats_box = null
	garage_message = null
	drive_joystick = null
	aim_joystick = null
	status_label = null
	message_label = null
	scope_button = null

func _clear_world() -> void:
	shells.clear()
	targets.clear()
	mud_zones.clear()
	plates.clear()
	if is_instance_valid(world_root):
		remove_child(world_root)
		world_root.queue_free()
	world_root = Node3D.new()
	add_child(world_root)
	menu_tank = null
	tank_visual = null
	tank_controller = null
	sun_light = null
	if is_instance_valid(engine_player):
		engine_player.stop()

func apply_settings() -> void:
	var graphics: Dictionary = state.settings["graphics"]
	Engine.max_fps = int(graphics["fps_cap"])
	get_viewport().scaling_3d_scale = float(graphics["resolution_scale"])
	var high_quality := str(graphics["quality"]) in ["High", "Ultra"] and bool(graphics["textures_aa"])
	get_viewport().msaa_3d = Viewport.MSAA_2X if high_quality else Viewport.MSAA_DISABLED
	if is_instance_valid(sun_light):
		sun_light.shadow_enabled = str(graphics["shadows"]) != "Off"
	var audio: Dictionary = state.settings["audio"]
	for bus_name in ["Master", "Engine", "Cannon", "UI"]:
		var key: String = str(bus_name).to_lower()
		var volume := maxf(float(audio[key]), 0.001)
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus_name), linear_to_db(volume))
	fps_label.visible = bool(graphics["show_fps"])
	if is_instance_valid(tank_controller):
		tank_controller.aim_sensitivity = float(state.settings["controls"]["aim_sensitivity"])
		tank_controller.infinite_ammo = bool(state.cheats["infinite_ammo"])
	_update_joystick_style()

func _update_joystick_style() -> void:
	var factor := float(state.settings["controls"]["joystick_size"])
	var joystick_size := Vector2(180, 180) * factor
	for joystick in [drive_joystick, aim_joystick]:
		if is_instance_valid(joystick):
			joystick.size = joystick_size
			joystick.custom_minimum_size = joystick_size
			joystick.opacity = float(state.settings["controls"]["joystick_opacity"])
			joystick.queue_redraw()

func show_main_menu() -> void:
	mode = "menu"
	_clear_ui()
	_clear_world()
	_build_hangar()
	_build_main_menu_ui()

func _build_hangar() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.025, 0.028, 0.032)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.35, 0.38, 0.42)
	environment.ambient_light_energy = 0.35
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	world_root.add_child(world_environment)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	floor_mesh.mesh = plane
	floor_mesh.material_override = TankFactoryScript.make_material(Color(0.08, 0.085, 0.09), 0.2, 0.85)
	world_root.add_child(floor_mesh)
	var platform := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 4.0
	cylinder.bottom_radius = 4.2
	cylinder.height = 0.3
	platform.mesh = cylinder
	platform.position.y = 0.15
	platform.material_override = TankFactoryScript.make_material(Color(0.16, 0.17, 0.18), 0.6, 0.6)
	world_root.add_child(platform)
	menu_tank = TankFactoryScript.build_tank(state.blueprint)
	menu_tank.position.y = 0.3
	world_root.add_child(menu_tank)
	for x in [-4.0, 4.0]:
		var spot := SpotLight3D.new()
		spot.position = Vector3(x, 8, 2)
		spot.light_color = Color(1.0, 0.72, 0.42)
		spot.light_energy = 4.0
		spot.spot_range = 22.0
		spot.spot_angle = 38.0
		spot.shadow_enabled = true
		world_root.add_child(spot)
		spot.look_at(Vector3(0, 1, 0))
	_add_dust()
	camera.position = Vector3(8, 5, 10)
	camera.look_at(Vector3(0, 1.5, 0))
	camera.fov = 70.0

func _add_dust() -> void:
	var particles := CPUParticles3D.new()
	particles.amount = 32
	particles.lifetime = 8.0
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = Vector3(6, 4, 6)
	particles.position = Vector3(0, 4, 0)
	particles.direction = Vector3(0, -1, 0)
	particles.spread = 180.0
	particles.gravity = Vector3(0, -0.02, 0)
	particles.initial_velocity_min = 0.05
	particles.initial_velocity_max = 0.2
	particles.scale_amount_min = 0.02
	particles.scale_amount_max = 0.06
	particles.color = Color(0.8, 0.7, 0.5, 0.35)
	var particle_mesh := SphereMesh.new()
	particle_mesh.radius = 1.0
	particle_mesh.height = 2.0
	particles.mesh = particle_mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.8, 0.7, 0.5, 0.35)
	particles.material_override = material
	world_root.add_child(particles)

func _build_main_menu_ui() -> void:
	menu_ui = Control.new()
	UIFactory.full_rect(menu_ui)
	ui_root.add_child(menu_ui)
	var title := UIFactory.label("IRONFORGE", 44, Color(0.95, 0.62, 0.25))
	UIFactory.place(title, Vector2(40, 28), Vector2(600, 58))
	menu_ui.add_child(title)
	var subtitle := UIFactory.label("TANK DESIGNER  |  v0.1.0-m1", 20, Color(0.7, 0.72, 0.72))
	UIFactory.place(subtitle, Vector2(42, 88), Vector2(600, 32))
	menu_ui.add_child(subtitle)
	var buttons := UIFactory.vbox(14)
	UIFactory.place(buttons, Vector2(40, 160), Vector2(340, 430))
	menu_ui.add_child(buttons)
	_add_button(buttons, "Start Scenario", _show_scenarios)
	_add_button(buttons, "Sandbox", show_garage.bind("proving"))
	_add_button(buttons, "Sandbox (Flat)", show_garage.bind("flat"))
	_add_button(buttons, "Settings", show_settings)
	_add_button(buttons, "Exit", get_tree().quit)
	var hint := UIFactory.label("Android prototype  •  Landscape touch controls", 18, Color(0.55, 0.58, 0.58))
	UIFactory.place(hint, Vector2(40, 660), Vector2(700, 30))
	menu_ui.add_child(hint)

func _add_button(parent: Container, text: String, callback: Callable, button_size: Vector2 = Vector2(300, 60)) -> Button:
	var button := UIFactory.button(text, button_size)
	button.pressed.connect(func():
		if is_instance_valid(ui_player):
			ui_player.play()
	)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _show_scenarios() -> void:
	if is_instance_valid(scenario_modal):
		return
	scenario_modal = Control.new()
	UIFactory.full_rect(scenario_modal)
	ui_root.add_child(scenario_modal)
	var modal := scenario_modal
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.78)
	UIFactory.full_rect(shade)
	modal.add_child(shade)
	var panel := UIFactory.panel()
	UIFactory.place(panel, Vector2(100, 70), Vector2(1080, 580))
	modal.add_child(panel)
	var root := UIFactory.vbox(14)
	panel.add_child(root)
	var header := UIFactory.hbox(12)
	root.add_child(header)
	header.add_child(UIFactory.label("START SCENARIO", 30, Color(0.95, 0.62, 0.25)))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var close := UIFactory.button("Close", Vector2(110, 48))
	close.pressed.connect(modal.queue_free)
	header.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1020, 450)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var cards := UIFactory.hbox(20)
	scroll.add_child(cards)
	var scenarios := [
		{"title": "Proving Grounds", "difficulty": "Difficulty: Easy", "era": "Era: Interwar–Late War", "description": "Armor plates, mud pits, climbing ramps and targets from 100m to 800m.", "color": Color(0.28, 0.3, 0.27), "enabled": true, "world": "proving"},
		{"title": "Dunes / Desert Trench", "difficulty": "Difficulty: Medium", "era": "Era: Mid War", "description": "Rolling dunes, craters and trench networks. Milestone 4.", "color": Color(0.45, 0.36, 0.22), "enabled": false, "world": "dunes"},
		{"title": "Fields / Crossroads", "difficulty": "Difficulty: Hard", "era": "Era: Mid–Late War", "description": "Hedgerows, stone walls and farmland ambushes. Milestone 4.", "color": Color(0.22, 0.32, 0.2), "enabled": false, "world": "crossroads"}
	]
	for scenario in scenarios:
		_add_scenario_card(cards, scenario)

func _add_scenario_card(parent: Container, scenario: Dictionary) -> void:
	var card := UIFactory.panel(Color(0.09, 0.1, 0.11, 0.98))
	card.custom_minimum_size = Vector2(320, 420)
	parent.add_child(card)
	var content := UIFactory.vbox(10)
	card.add_child(content)
	var thumbnail := ColorRect.new()
	thumbnail.color = scenario["color"]
	thumbnail.custom_minimum_size = Vector2(280, 120)
	content.add_child(thumbnail)
	content.add_child(UIFactory.label(scenario["title"], 25, Color(0.95, 0.75, 0.4)))
	content.add_child(UIFactory.label(scenario["difficulty"] + "\n" + scenario["era"], 18))
	var description := UIFactory.label(scenario["description"], 17, Color(0.7, 0.72, 0.72))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size = Vector2(280, 90)
	content.add_child(description)
	var select := UIFactory.button("Select Tank & Deploy" if scenario["enabled"] else "Milestone 4", Vector2(280, 56))
	select.disabled = not scenario["enabled"]
	if scenario["enabled"]:
		select.pressed.connect(_on_scenario_selected.bind(scenario))
	content.add_child(select)

func _on_scenario_selected(scenario: Dictionary) -> void:
	if is_instance_valid(scenario_modal):
		scenario_modal.queue_free()
	start_battle(str(scenario["world"]))

func show_garage(selected_world: String) -> void:
	mode = "garage"
	world_mode = selected_world
	_clear_ui()
	_clear_world()
	var graphics: Dictionary = state.settings["graphics"]
	var world := WorldBuilderScript.build(world_root, world_mode, str(graphics["shadows"]) != "Off")
	sun_light = world["sun"]
	tank_visual = TankFactoryScript.build_tank(state.blueprint)
	world_root.add_child(tank_visual)
	for x in [-4.0, 4.0]:
		var spot := SpotLight3D.new()
		spot.position = Vector3(x, 7, 2)
		spot.light_color = Color(1.0, 0.75, 0.45)
		spot.light_energy = 2.5
		spot.spot_range = 18.0
		spot.spot_angle = 40.0
		world_root.add_child(spot)
		spot.look_at(Vector3(0, 1, 0))
	orbit_yaw = 0.65
	orbit_pitch = 0.35
	orbit_distance = 10.0
	_update_garage_camera()
	_build_garage_ui()

func _build_garage_ui() -> void:
	garage_ui = Control.new()
	UIFactory.full_rect(garage_ui)
	ui_root.add_child(garage_ui)
	var title := UIFactory.label("TANK DESIGNER GARAGE", 28, Color(0.95, 0.62, 0.25))
	UIFactory.place(title, Vector2(20, 20), Vector2(600, 40))
	garage_ui.add_child(title)
	var mode_label := UIFactory.label("Proving Grounds" if world_mode == "proving" else "Flat Sandbox", 18)
	UIFactory.place(mode_label, Vector2(22, 62), Vector2(400, 28))
	garage_ui.add_child(mode_label)
	var test_button := UIFactory.button("Test in Sandbox" if world_mode == "proving" else "Test in Flat Sandbox", Vector2(280, 58))
	UIFactory.place(test_button, Vector2(970, 24), Vector2(280, 58))
	test_button.pressed.connect(start_battle.bind(world_mode))
	garage_ui.add_child(test_button)
	var categories := UIFactory.vbox(8)
	UIFactory.place(categories, Vector2(20, 110), Vector2(170, 480))
	garage_ui.add_child(categories)
	for category in ["Hull", "Turret", "Armor", "Tracks", "Engine", "Gun", "Cosmetics"]:
		_add_button(categories, category, _open_garage_drawer.bind(category), Vector2(170, 52))
	garage_drawer = UIFactory.panel()
	UIFactory.place(garage_drawer, Vector2(205, 110), Vector2(380, 500))
	garage_ui.add_child(garage_drawer)
	var collapse := UIFactory.button("‹", Vector2(44, 40))
	UIFactory.place(collapse, Vector2(205, 64), Vector2(44, 40))
	collapse.pressed.connect(func(): garage_drawer.visible = not garage_drawer.visible)
	garage_ui.add_child(collapse)
	var stats_panel := UIFactory.panel()
	UIFactory.place(stats_panel, Vector2(920, 110), Vector2(340, 250))
	garage_ui.add_child(stats_panel)
	stats_box = UIFactory.vbox(6)
	stats_panel.add_child(stats_box)
	var save_row := UIFactory.hbox(8)
	UIFactory.place(save_row, Vector2(920, 380), Vector2(340, 54))
	garage_ui.add_child(save_row)
	_add_button(save_row, "Save", _save_blueprint, Vector2(108, 52))
	_add_button(save_row, "Load", _load_blueprint, Vector2(108, 52))
	_add_button(save_row, "Export", _export_blueprint, Vector2(108, 52))
	garage_message = UIFactory.label("", 16, Color(0.85, 0.65, 0.35))
	garage_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIFactory.place(garage_message, Vector2(920, 445), Vector2(340, 100))
	garage_ui.add_child(garage_message)
	var floating := UIFactory.hbox(8)
	UIFactory.place(floating, Vector2(20, 630), Vector2(600, 52))
	garage_ui.add_child(floating)
	var symmetry_text := "Symmetry: On" if bool(state.blueprint["symmetry"]) else "Symmetry: Off"
	_add_button(floating, symmetry_text, _toggle_symmetry, Vector2(170, 50))
	_add_button(floating, "Undo", _undo_blueprint, Vector2(100, 50))
	_add_button(floating, "Redo", _redo_blueprint, Vector2(100, 50))
	var hint := UIFactory.label("Drag to orbit  •  Pinch to zoom", 17, Color(0.6, 0.62, 0.62))
	UIFactory.place(hint, Vector2(640, 660), Vector2(500, 30))
	garage_ui.add_child(hint)
	_open_garage_drawer("Hull")
	_update_stats()

func _open_garage_drawer(category: String) -> void:
	current_garage_category = category
	if not is_instance_valid(garage_drawer):
		return
	for child in garage_drawer.get_children():
		garage_drawer.remove_child(child)
		child.queue_free()
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	garage_drawer.add_child(scroll)
	var content := UIFactory.vbox(12)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	content.add_child(UIFactory.label(category.to_upper(), 25, Color(0.95, 0.62, 0.25)))
	match category:
		"Hull":
			_add_blueprint_slider(content, "Length (m)", ["hull", "length"], 4.0, 10.0, 0.1)
			_add_blueprint_slider(content, "Width (m)", ["hull", "width"], 2.0, 5.0, 0.1)
			_add_blueprint_slider(content, "Height (m)", ["hull", "height"], 0.8, 2.5, 0.1)
			_add_blueprint_slider(content, "Front slope (deg)", ["hull", "front_slope"], 0.0, 70.0, 1.0)
		"Turret":
			_add_blueprint_check(content, "Turret enabled", ["turret", "enabled"])
			_add_blueprint_slider(content, "Length (m)", ["turret", "length"], 1.5, 5.0, 0.1)
			_add_blueprint_slider(content, "Width (m)", ["turret", "width"], 1.5, 4.0, 0.1)
			_add_blueprint_slider(content, "Height (m)", ["turret", "height"], 0.5, 1.8, 0.1)
			_add_blueprint_slider(content, "Front slope (deg)", ["turret", "front_slope"], 0.0, 70.0, 1.0)
		"Armor":
			var armor_max := 1000.0 if bool(state.cheats["unrealistic"]) else 200.0
			_add_blueprint_slider(content, "Hull armor (mm)", ["hull", "armor_mm"], 5.0, armor_max, 5.0)
			_add_blueprint_slider(content, "Turret armor (mm)", ["turret", "armor_mm"], 5.0, armor_max, 5.0)
			_add_blueprint_check(content, "Effective armor heatmap", ["heatmap"])
			var era := OptionButton.new()
			for item in ["Interwar", "Early War", "Mid War", "Late War"]:
				era.add_item(item)
			era.item_selected.connect(_on_era_selected)
			content.add_child(era)
		"Tracks":
			_add_blueprint_slider(content, "Track width (m)", ["tracks", "width"], 0.3, 0.9, 0.05)
			_add_blueprint_slider(content, "Road wheels", ["tracks", "road_wheels"], 3.0, 10.0, 1.0)
			_add_blueprint_slider(content, "Wheel diameter (m)", ["tracks", "wheel_diameter"], 0.4, 1.2, 0.05)
		"Engine":
			var cylinders := OptionButton.new()
			var cylinder_values := [4, 6, 8, 12, 16]
			for value in cylinder_values:
				cylinders.add_item("%d cylinders" % value)
			cylinders.selected = cylinder_values.find(int(state.blueprint["engine"]["cylinders"]))
			cylinders.item_selected.connect(_on_cylinders_selected.bind(cylinder_values))
			content.add_child(cylinders)
			var displacement_max := 60.0 if bool(state.cheats["unrealistic"]) else 30.0
			_add_blueprint_slider(content, "Displacement (L)", ["engine", "displacement_l"], 4.0, displacement_max, 1.0)
		"Gun":
			var caliber_max := 300.0 if bool(state.cheats["unrealistic"]) else 150.0
			var barrel_max := 12.0 if bool(state.cheats["unrealistic"]) else 8.0
			_add_blueprint_slider(content, "Caliber (mm)", ["gun", "caliber_mm"], 20.0, caliber_max, 5.0)
			_add_blueprint_slider(content, "Barrel length (m)", ["gun", "barrel_length_m"], 2.0, barrel_max, 0.5)
		"Cosmetics":
			var colors := OptionButton.new()
			var color_values := ["#59634c", "#4b5545", "#6b6250", "#454b50", "#6a4a3a"]
			var color_names := ["Olive", "Feldgrau", "Desert", "Winter", "Rust"]
			for index in range(color_names.size()):
				colors.add_item(color_names[index])
			colors.selected = maxi(0, color_values.find(str(state.blueprint["cosmetics"]["color"])))
			colors.item_selected.connect(_on_color_selected.bind(color_values))
			content.add_child(colors)
			_add_blueprint_check(content, "External fixtures", ["cosmetics", "fixtures"])

func _add_blueprint_slider(parent: Container, label_text: String, path: Array, min_value: float, max_value: float, step_value: float) -> void:
	var row := UIFactory.vbox(2)
	parent.add_child(row)
	var header := UIFactory.hbox(4)
	row.add_child(header)
	header.add_child(UIFactory.label(label_text, 18))
	var value_label := UIFactory.label("", 16, Color(0.95, 0.65, 0.3))
	value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(value_label)
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step_value
	slider.value = float(_get_blueprint_value(path))
	slider.custom_minimum_size = Vector2(320, 28)
	row.add_child(slider)
	value_label.text = "%.2f" % slider.value
	slider.drag_started.connect(func(): state.push_undo())
	slider.value_changed.connect(func(value: float):
		value_label.text = "%.2f" % value
		_set_blueprint_value(path, value)
		_rebuild_garage_tank()
		_update_stats()
	)

func _add_blueprint_check(parent: Container, label_text: String, path: Array) -> void:
	var check := CheckButton.new()
	check.text = label_text
	check.button_pressed = bool(_get_blueprint_value(path))
	check.toggled.connect(func(pressed: bool):
		state.push_undo()
		_set_blueprint_value(path, pressed)
		_rebuild_garage_tank()
		_update_stats()
	)
	parent.add_child(check)

func _get_blueprint_value(path: Array):
	var current: Dictionary = state.blueprint
	for index in range(path.size() - 1):
		current = current[path[index]]
	return current[path[path.size() - 1]]

func _set_blueprint_value(path: Array, value) -> void:
	var current: Dictionary = state.blueprint
	for index in range(path.size() - 1):
		current = current[path[index]]
	current[path[path.size() - 1]] = value

func _rebuild_garage_tank() -> void:
	if not is_instance_valid(tank_visual):
		return
	world_root.remove_child(tank_visual)
	tank_visual.queue_free()
	tank_visual = TankFactoryScript.build_tank(state.blueprint)
	world_root.add_child(tank_visual)

func _update_stats() -> void:
	if not is_instance_valid(stats_box):
		return
	for child in stats_box.get_children():
		stats_box.remove_child(child)
		child.queue_free()
	var stats := TankFactoryScript.calculate_stats(state.blueprint)
	stats_box.add_child(UIFactory.label("Weight: %.1f t" % float(stats["weight_tons"]), 20))
	stats_box.add_child(UIFactory.label("Power: %.0f hp  |  %.1f hp/t" % [float(stats["power_hp"]), float(stats["power_to_weight"])], 18))
	stats_box.add_child(UIFactory.label("Top speed: %.0f km/h" % float(stats["top_speed_kmh"]), 18))
	stats_box.add_child(UIFactory.label("Ground pressure: %.1f kPa" % float(stats["ground_pressure_kpa"]), 18))
	stats_box.add_child(UIFactory.label("Muzzle velocity: %.0f m/s" % float(stats["muzzle_velocity"]), 18))
	stats_box.add_child(UIFactory.label("Reload: %.1f s" % float(stats["reload_time"]), 18))

func _on_era_selected(index: int) -> void:
	state.push_undo()
	var armors := [[20, 25, "#4b5545"], [40, 50, "#59634c"], [60, 75, "#6b6250"], [100, 120, "#454b50"]]
	state.blueprint["hull"]["armor_mm"] = armors[index][0]
	state.blueprint["turret"]["armor_mm"] = armors[index][1]
	state.blueprint["cosmetics"]["color"] = armors[index][2]
	show_garage(world_mode)

func _on_cylinders_selected(index: int, values: Array) -> void:
	state.push_undo()
	state.blueprint["engine"]["cylinders"] = values[index]
	_rebuild_garage_tank()
	_update_stats()

func _on_color_selected(index: int, values: Array) -> void:
	state.push_undo()
	state.blueprint["cosmetics"]["color"] = values[index]
	_rebuild_garage_tank()

func _toggle_symmetry() -> void:
	state.push_undo()
	state.blueprint["symmetry"] = not bool(state.blueprint["symmetry"])
	show_garage(world_mode)

func _undo_blueprint() -> void:
	if state.undo():
		show_garage(world_mode)

func _redo_blueprint() -> void:
	if state.redo():
		show_garage(world_mode)

func _save_blueprint() -> void:
	state.save_blueprint()
	garage_message.text = "Blueprint saved to app storage."

func _load_blueprint() -> void:
	if state.load_blueprint():
		show_garage(world_mode)
		garage_message.text = "Blueprint loaded."
	else:
		garage_message.text = "No saved blueprint found."

func _export_blueprint() -> void:
	var path: String = str(state.export_blueprint())
	garage_message.text = "JSON exported: " + path

func _update_garage_camera() -> void:
	var target := Vector3(0, 1.5, 0)
	var offset := Vector3(sin(orbit_yaw) * cos(orbit_pitch), sin(orbit_pitch), cos(orbit_yaw) * cos(orbit_pitch)) * orbit_distance
	camera.position = target + offset
	camera.look_at(target)
	camera.fov = 70.0

func start_battle(selected_world: String) -> void:
	mode = "battle"
	world_mode = selected_world
	_clear_ui()
	_clear_world()
	var graphics: Dictionary = state.settings["graphics"]
	var world := WorldBuilderScript.build(world_root, world_mode, str(graphics["shadows"]) != "Off")
	sun_light = world["sun"]
	targets = world["targets"]
	mud_zones = world["mud_zones"]
	plates = world["plates"]
	tank_controller = TankControllerScript.new()
	world_root.add_child(tank_controller)
	tank_controller.setup(state.blueprint, world)
	tank_controller.position = world["spawn"]
	tank_controller.aim_sensitivity = float(state.settings["controls"]["aim_sensitivity"])
	tank_controller.infinite_ammo = bool(state.cheats["infinite_ammo"])
	tank_controller.active = true
	tank_controller.shot.connect(_on_tank_shot)
	tank_controller.status_message.connect(_show_message)
	_build_battle_ui()
	apply_settings()

func _build_battle_ui() -> void:
	battle_ui = Control.new()
	UIFactory.full_rect(battle_ui)
	ui_root.add_child(battle_ui)
	drive_joystick = TouchJoystickScript.new()
	UIFactory.place(drive_joystick, Vector2(40, 500), Vector2(180, 180))
	drive_joystick.value_changed.connect(func(value: Vector2): tank_controller.drive_input = value)
	battle_ui.add_child(drive_joystick)
	aim_joystick = TouchJoystickScript.new()
	UIFactory.place(aim_joystick, Vector2(1060, 500), Vector2(180, 180))
	aim_joystick.value_changed.connect(_on_aim_changed)
	battle_ui.add_child(aim_joystick)
	var fire := UIFactory.button("FIRE", Vector2(190, 90))
	UIFactory.place(fire, Vector2(1050, 340), Vector2(190, 90))
	fire.add_theme_font_size_override("font_size", 30)
	fire.pressed.connect(func(): tank_controller.fire())
	battle_ui.add_child(fire)
	scope_button = UIFactory.button("Scope: Off", Vector2(190, 58))
	UIFactory.place(scope_button, Vector2(1050, 260), Vector2(190, 58))
	scope_button.pressed.connect(_toggle_scope)
	battle_ui.add_child(scope_button)
	var designer := UIFactory.button("Designer", Vector2(150, 50))
	UIFactory.place(designer, Vector2(950, 24), Vector2(150, 50))
	designer.pressed.connect(show_garage.bind(world_mode))
	battle_ui.add_child(designer)
	var pause := UIFactory.button("II", Vector2(70, 50))
	UIFactory.place(pause, Vector2(1190, 24), Vector2(70, 50))
	pause.pressed.connect(_show_pause)
	battle_ui.add_child(pause)
	status_label = UIFactory.label("", 20)
	UIFactory.place(status_label, Vector2(30, 26), Vector2(520, 130))
	battle_ui.add_child(status_label)
	message_label = UIFactory.label("", 24, Color(1.0, 0.65, 0.25))
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIFactory.place(message_label, Vector2(340, 100), Vector2(600, 44))
	battle_ui.add_child(message_label)
	var crosshair := UIFactory.label("+", 34, Color(1.0, 0.75, 0.35))
	UIFactory.place(crosshair, Vector2(620, 340), Vector2(40, 40))
	battle_ui.add_child(crosshair)
	var gears := UIFactory.hbox(8)
	UIFactory.place(gears, Vector2(500, 630), Vector2(280, 54))
	battle_ui.add_child(gears)
	_add_button(gears, "Gear -", func(): tank_controller.shift_gear(-1), Vector2(130, 52))
	_add_button(gears, "Gear +", func(): tank_controller.shift_gear(1), Vector2(130, 52))
	_update_joystick_style()

func _on_aim_changed(value: Vector2) -> void:
	if not is_instance_valid(tank_controller):
		return
	var inverted := bool(state.settings["controls"]["invert_y"])
	tank_controller.aim_input = Vector2(value.x, -value.y if inverted else value.y)

func _toggle_scope() -> void:
	scoped = not scoped
	camera.fov = 25.0 if scoped else 70.0
	if is_instance_valid(scope_button):
		scope_button.text = "Scope: 4x" if scoped else "Scope: Off"

func _on_tank_shot(origin: Vector3, direction: Vector3, speed: float, caliber: float, barrel: float) -> void:
	var shell_mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.12
	sphere.height = 0.24
	shell_mesh.mesh = sphere
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.55, 0.18)
	material.emission_enabled = true
	material.emission = Color(1.0, 0.45, 0.1)
	shell_mesh.material_override = material
	shell_mesh.position = origin
	world_root.add_child(shell_mesh)
	shells.append({"node": shell_mesh, "velocity": direction * speed, "start": origin, "caliber": caliber, "barrel": barrel, "life": 0.0})
	if is_instance_valid(cannon_player):
		cannon_player.play()

func _update_battle(delta: float) -> void:
	if not is_instance_valid(tank_controller):
		return
	var forward := -tank_controller.global_transform.basis.z
	var desired_camera := tank_controller.global_position - forward * 12.0 + Vector3(0, 6, 0)
	camera.position = camera.position.lerp(desired_camera, clampf(delta * 4.0, 0.0, 1.0))
	camera.look_at(tank_controller.global_position + forward * 20.0 + Vector3(0, 2, 0))
	camera.fov = 25.0 if scoped else 70.0
	var ammo_text := "∞" if bool(state.cheats["infinite_ammo"]) else str(tank_controller.ammo)
	var god_text := "  |  GOD MODE" if bool(state.cheats["invulnerable"]) else ""
	status_label.text = "Speed: %.0f km/h\nGear: %d / 5\nAmmo: %s\nReload: %.1f s%s" % [tank_controller.speed_kmh(), tank_controller.gear, ammo_text, tank_controller.reload_remaining, god_text]
	if is_instance_valid(engine_player) and engine_player.stream != null:
		if not engine_player.playing:
			engine_player.play()
		engine_player.pitch_scale = 0.65 + clampf(absf(tank_controller.current_speed) / 10.0, 0.0, 1.5)
	if message_timer > 0.0:
		message_timer -= delta
		if message_timer <= 0.0 and is_instance_valid(message_label):
			message_label.text = ""
	_update_shells(delta)

func _update_shells(delta: float) -> void:
	for shell in shells.duplicate():
		shell["life"] += delta
		shell["velocity"].y -= 9.8 * delta
		shell["node"].position += shell["velocity"] * delta
		var hit := false
		for target in targets:
			if bool(target.get_meta("alive")) and shell["node"].position.distance_to(target.position + Vector3(0, 1.5, 0)) < 3.0:
				_resolve_target_hit(shell, target)
				hit = true
				break
		if not hit:
			for plate in plates:
				if shell["node"].position.distance_to(plate["node"].position) < 5.0:
					_resolve_plate_hit(shell, plate)
					hit = true
					break
		if hit or float(shell["life"]) > 8.0 or shell["node"].position.length() > 1200.0:
			shell["node"].queue_free()
			shells.erase(shell)

func _resolve_target_hit(shell: Dictionary, target: Node3D) -> void:
	var distance: float = shell["start"].distance_to(shell["node"].position)
	var result := BallisticsScript.penetration_at_distance(float(shell["caliber"]), float(shell["barrel"]), distance, 30.0, float(target.get_meta("armor_mm")))
	var text := "Target %dm: %s  |  Pen %.0fmm vs LOS %.0fmm" % [int(target.get_meta("distance")), result["result"], float(result["penetration_mm"]), float(result["los_armor_mm"])]
	if bool(result["penetrated"]):
		target.set_meta("alive", false)
		target.rotation.z = 0.25
		for child in target.get_children():
			if child is Label3D:
				child.text = "DESTROYED"
		if bool(result["spalling"]):
			text += "  |  SPALLING"
	_show_message(text)

func _resolve_plate_hit(shell: Dictionary, plate: Dictionary) -> void:
	var distance: float = shell["start"].distance_to(shell["node"].position)
	var result := BallisticsScript.penetration_at_distance(float(shell["caliber"]), float(shell["barrel"]), distance, float(plate["angle"]), float(plate["armor_mm"]))
	_show_message("Plate %d°: %s  |  LOS %.0fmm" % [int(plate["angle"]), result["result"], float(result["los_armor_mm"])])

func _show_message(text: String) -> void:
	if is_instance_valid(message_label):
		message_label.text = text
		message_timer = 4.0

func _show_pause() -> void:
	if is_instance_valid(pause_modal) or not is_instance_valid(tank_controller):
		return
	tank_controller.active = false
	pause_modal = Control.new()
	UIFactory.full_rect(pause_modal)
	ui_root.add_child(pause_modal)
	var modal := pause_modal
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.72)
	UIFactory.full_rect(shade)
	modal.add_child(shade)
	var panel := UIFactory.panel()
	UIFactory.place(panel, Vector2(440, 170), Vector2(400, 380))
	modal.add_child(panel)
	var content := UIFactory.vbox(14)
	panel.add_child(content)
	content.add_child(UIFactory.label("PAUSED", 30, Color(0.95, 0.62, 0.25)))
	_add_button(content, "Resume", func():
		tank_controller.active = true
		modal.queue_free()
	, Vector2(340, 56))
	_add_button(content, "Back to Designer", func():
		modal.queue_free()
		show_garage(world_mode)
	, Vector2(340, 56))
	_add_button(content, "Settings", show_settings, Vector2(340, 56))
	_add_button(content, "Main Menu", func():
		modal.queue_free()
		show_main_menu()
	, Vector2(340, 56))

func show_settings() -> void:
	if is_instance_valid(settings_modal):
		return
	settings_modal = Control.new()
	UIFactory.full_rect(settings_modal)
	ui_root.add_child(settings_modal)
	var modal := settings_modal
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.78)
	UIFactory.full_rect(shade)
	modal.add_child(shade)
	var panel := UIFactory.panel()
	UIFactory.place(panel, Vector2(190, 50), Vector2(900, 620))
	modal.add_child(panel)
	var root := UIFactory.vbox(12)
	panel.add_child(root)
	var header := UIFactory.hbox(10)
	root.add_child(header)
	header.add_child(UIFactory.label("SETTINGS", 30, Color(0.95, 0.62, 0.25)))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var close := UIFactory.button("Close", Vector2(110, 48))
	close.pressed.connect(modal.queue_free)
	header.add_child(close)
	var tabs := UIFactory.hbox(8)
	root.add_child(tabs)
	for tab in [["graphics", "Graphics"], ["controls", "Controls & Audio"], ["cheats", "Cheats / Sandbox"]]:
		_add_button(tabs, tab[1], _show_settings_tab.bind(tab[0]), Vector2(260, 50))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	settings_tab_content = UIFactory.vbox(12)
	settings_tab_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(settings_tab_content)
	_show_settings_tab("graphics")

func _show_settings_tab(tab: String) -> void:
	if not is_instance_valid(settings_tab_content):
		return
	for child in settings_tab_content.get_children():
		settings_tab_content.remove_child(child)
		child.queue_free()
	match tab:
		"graphics":
			_build_graphics_settings()
		"controls":
			_build_controls_settings()
		"cheats":
			_build_cheats_settings()

func _build_graphics_settings() -> void:
	var graphics: Dictionary = state.settings["graphics"]
	settings_tab_content.add_child(UIFactory.label("QUALITY PRESET", 22, Color(0.95, 0.62, 0.25)))
	var quality := OptionButton.new()
	var qualities := ["Low", "Medium", "High", "Ultra"]
	for item in qualities:
		quality.add_item(item)
	quality.selected = qualities.find(str(graphics["quality"]))
	quality.item_selected.connect(_on_quality_selected)
	settings_tab_content.add_child(quality)
	_add_settings_slider(["graphics", "resolution_scale"], "Resolution Scale (50–100%)", 0.5, 1.0, 0.05)
	var shadows := OptionButton.new()
	var shadow_values := ["Off", "Low", "High"]
	for item in shadow_values:
		shadows.add_item(item)
	shadows.selected = shadow_values.find(str(graphics["shadows"]))
	shadows.item_selected.connect(_on_shadows_selected.bind(shadow_values))
	settings_tab_content.add_child(shadows)
	_add_settings_check(["graphics", "textures_aa"], "Texture Quality & Anti-Aliasing")
	var fps_cap := OptionButton.new()
	var cap_values := [30, 60, 0]
	var cap_names := ["30 FPS", "60 FPS", "Unlimited"]
	for item in cap_names:
		fps_cap.add_item(item)
	fps_cap.selected = cap_values.find(int(graphics["fps_cap"]))
	fps_cap.item_selected.connect(_on_fps_cap_selected.bind(cap_values))
	settings_tab_content.add_child(fps_cap)
	_add_settings_check(["graphics", "show_fps"], "Show FPS Counter")

func _build_controls_settings() -> void:
	settings_tab_content.add_child(UIFactory.label("TOUCH CONTROLS", 22, Color(0.95, 0.62, 0.25)))
	_add_settings_slider(["controls", "joystick_size"], "Joystick Size", 0.7, 1.4, 0.05)
	_add_settings_slider(["controls", "joystick_opacity"], "Joystick Opacity", 0.2, 1.0, 0.05)
	_add_settings_slider(["controls", "aim_sensitivity"], "Aim Sensitivity", 0.3, 2.0, 0.05)
	_add_settings_check(["controls", "invert_y"], "Invert Y-Axis")
	settings_tab_content.add_child(UIFactory.label("AUDIO", 22, Color(0.95, 0.62, 0.25)))
	_add_settings_slider(["audio", "master"], "Master Volume", 0.0, 1.0, 0.05)
	_add_settings_slider(["audio", "engine"], "Engine Volume", 0.0, 1.0, 0.05)
	_add_settings_slider(["audio", "cannon"], "Cannon Volume", 0.0, 1.0, 0.05)
	_add_settings_slider(["audio", "ui"], "UI Volume", 0.0, 1.0, 0.05)

func _build_cheats_settings() -> void:
	settings_tab_content.add_child(UIFactory.label("SANDBOX OVERRIDES", 22, Color(0.95, 0.62, 0.25)))
	settings_tab_content.add_child(UIFactory.label("Active in Sandbox and Sandbox (Flat).", 17, Color(0.75, 0.65, 0.45)))
	_add_cheat_check("no_clip", "No-Clip / Ignore Space Constraints", "Allows internal components to overlap without collision warnings.")
	_add_cheat_check("infinite_weight", "Infinite Weight / Ignore Era Limits", "Removes mass limits and era restrictions.")
	_add_cheat_check("infinite_ammo", "Infinite Ammo & Instant Reload", "Unlimited shells with zero reload time.")
	_add_cheat_check("invulnerable", "Invulnerability (God Mode)", "Disables player armor, track and crew damage.")
	_add_cheat_check("unrealistic", "Unrealistic Armor / Gun Sliders", "Unlocks armor up to 1000mm and larger gun limits.")

func _add_settings_slider(path: Array, label_text: String, min_value: float, max_value: float, step_value: float) -> void:
	var row := UIFactory.vbox(2)
	settings_tab_content.add_child(row)
	var header := UIFactory.hbox(4)
	row.add_child(header)
	header.add_child(UIFactory.label(label_text, 18))
	var value_label := UIFactory.label("", 16, Color(0.95, 0.65, 0.3))
	value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(value_label)
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step_value
	slider.value = float(_get_settings_value(path))
	slider.custom_minimum_size = Vector2(700, 28)
	row.add_child(slider)
	value_label.text = "%.2f" % slider.value
	slider.value_changed.connect(func(value: float):
		value_label.text = "%.2f" % value
		_set_settings_value(path, value)
		state.save_settings()
		apply_settings()
	)

func _add_settings_check(path: Array, label_text: String) -> void:
	var check := CheckButton.new()
	check.text = label_text
	check.button_pressed = bool(_get_settings_value(path))
	check.toggled.connect(func(pressed: bool):
		_set_settings_value(path, pressed)
		state.save_settings()
		apply_settings()
	)
	settings_tab_content.add_child(check)

func _add_cheat_check(key: String, title: String, description: String) -> void:
	var check := CheckButton.new()
	check.text = title
	check.button_pressed = bool(state.cheats[key])
	check.toggled.connect(func(pressed: bool):
		state.cheats[key] = pressed
		state.save_settings()
		if key == "infinite_ammo" and is_instance_valid(tank_controller):
			tank_controller.infinite_ammo = pressed
	)
	settings_tab_content.add_child(check)
	settings_tab_content.add_child(UIFactory.label(description, 16, Color(0.65, 0.68, 0.68)))

func _get_settings_value(path: Array):
	var current: Dictionary = state.settings
	for index in range(path.size() - 1):
		current = current[path[index]]
	return current[path[path.size() - 1]]

func _set_settings_value(path: Array, value) -> void:
	var current: Dictionary = state.settings
	for index in range(path.size() - 1):
		current = current[path[index]]
	current[path[path.size() - 1]] = value

func _on_quality_selected(index: int) -> void:
	var presets := [
		{"quality": "Low", "resolution_scale": 0.5, "shadows": "Off", "textures_aa": false},
		{"quality": "Medium", "resolution_scale": 0.8, "shadows": "Low", "textures_aa": true},
		{"quality": "High", "resolution_scale": 0.9, "shadows": "High", "textures_aa": true},
		{"quality": "Ultra", "resolution_scale": 1.0, "shadows": "High", "textures_aa": true}
	]
	for key in presets[index]:
		state.settings["graphics"][key] = presets[index][key]
	state.save_settings()
	apply_settings()
	_show_settings_tab("graphics")

func _on_shadows_selected(index: int, values: Array) -> void:
	state.settings["graphics"]["shadows"] = values[index]
	state.save_settings()
	apply_settings()

func _on_fps_cap_selected(index: int, values: Array) -> void:
	state.settings["graphics"]["fps_cap"] = values[index]
	state.save_settings()
	apply_settings()

func _unhandled_input(event: InputEvent) -> void:
	if mode == "garage":
		if event is InputEventScreenTouch:
			if event.pressed:
				touches[event.index] = event.position
			else:
				touches.erase(event.index)
		elif event is InputEventScreenDrag:
			var previous := touches.duplicate()
			touches[event.index] = event.position
			_handle_garage_touches(previous, event)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				touches[0] = event.position
			else:
				touches.clear()
		elif event is InputEventMouseMotion and not touches.is_empty():
			orbit_yaw -= event.relative.x * 0.01
			orbit_pitch = clampf(orbit_pitch + event.relative.y * 0.01, 0.05, 1.2)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if mode == "battle":
			_show_pause()
		elif mode == "garage":
			show_main_menu()

func _handle_garage_touches(previous: Dictionary, event: InputEventScreenDrag) -> void:
	if touches.size() == 1:
		orbit_yaw -= event.relative.x * 0.01
		orbit_pitch = clampf(orbit_pitch + event.relative.y * 0.01, 0.05, 1.2)
	elif touches.size() >= 2:
		var ids := touches.keys()
		var first = touches[ids[0]]
		var second = touches[ids[1]]
		var old_first = previous.get(ids[0], first)
		var old_second = previous.get(ids[1], second)
		var center_delta: Vector2 = ((first + second) - (old_first + old_second)) * 0.5
		orbit_yaw -= center_delta.x * 0.01
		orbit_pitch = clampf(orbit_pitch + center_delta.y * 0.01, 0.05, 1.2)
		var distance: float = first.distance_to(second)
		var old_distance: float = old_first.distance_to(old_second)
		if distance > 0.0 and old_distance > 0.0:
			orbit_distance = clampf(orbit_distance * old_distance / distance, 4.0, 30.0)
