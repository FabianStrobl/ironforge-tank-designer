class_name TankFactory
extends RefCounted

const BallisticsScript = preload("res://scripts/ballistics.gd")

static func default_blueprint() -> Dictionary:
	return {
		"name": "M1 Prototype",
		"symmetry": true,
		"heatmap": false,
		"hull": {
			"length": 7.0,
			"width": 3.0,
			"height": 1.4,
			"front_slope": 35.0,
			"armor_mm": 40.0
		},
		"turret": {
			"enabled": true,
			"length": 2.8,
			"width": 2.2,
			"height": 0.9,
			"front_slope": 25.0,
			"armor_mm": 50.0
		},
		"tracks": {
			"width": 0.5,
			"road_wheels": 6,
			"wheel_diameter": 0.65
		},
		"engine": {
			"cylinders": 8,
			"displacement_l": 12.0
		},
		"gun": {
			"caliber_mm": 75.0,
			"barrel_length_m": 4.0
		},
		"cosmetics": {
			"color": "#59634c",
			"fixtures": true
		}
	}

static func build_tank(data: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "TankVisual"
	var hull: Dictionary = data["hull"]
	var turret_data: Dictionary = data["turret"]
	var tracks: Dictionary = data["tracks"]
	var gun: Dictionary = data["gun"]
	var cosmetics: Dictionary = data["cosmetics"]
	var base_color := Color.from_string(str(cosmetics["color"]), Color(0.35, 0.39, 0.3))
	var hull_material := make_material(base_color, 0.55, 0.72)
	var turret_material := make_material(base_color.lightened(0.06), 0.55, 0.72)
	var dark_material := make_material(Color(0.09, 0.1, 0.11), 0.35, 0.9)
	var steel_material := make_material(Color(0.28, 0.3, 0.31), 0.75, 0.45)
	var hull_length: float = hull["length"]
	var hull_width: float = hull["width"]
	var hull_height: float = hull["height"]
	var hull_center_y := 0.9 + hull_height * 0.5
	var hull_body := add_box(root, "HullBody", Vector3(hull_width, hull_height, hull_length * 0.82), Vector3(0, hull_center_y, 0), hull_material)
	hull_body.name = "Hull"
	var hull_front := add_box(root, "HullFront", Vector3(hull_width, hull_height * 1.08, 0.14), Vector3(0, hull_center_y, -hull_length * 0.48), hull_material)
	hull_front.rotation.x = deg_to_rad(float(hull["front_slope"]))
	if bool(data.get("heatmap", false)):
		hull_front.material_override = make_material(heat_color(effective_armor(float(hull["armor_mm"]), float(hull["front_slope"]))), 0.2, 0.8)
	var turret_y := hull_center_y + hull_height * 0.5 + float(turret_data["height"]) * 0.5 + 0.12
	var turret := Node3D.new()
	turret.name = "Turret"
	turret.position = Vector3(0, turret_y, 0.25 if bool(turret_data["enabled"]) else -hull_length * 0.35)
	root.add_child(turret)
	if bool(turret_data["enabled"]):
		add_box(turret, "TurretBody", Vector3(float(turret_data["width"]), float(turret_data["height"]), float(turret_data["length"]) * 0.8), Vector3.ZERO, turret_material)
		var turret_front := add_box(turret, "TurretFront", Vector3(float(turret_data["width"]), float(turret_data["height"]) * 1.05, 0.12), Vector3(0, 0, -float(turret_data["length"]) * 0.45), turret_material)
		turret_front.rotation.x = deg_to_rad(float(turret_data["front_slope"]))
		if bool(data.get("heatmap", false)):
			turret_front.material_override = make_material(heat_color(effective_armor(float(turret_data["armor_mm"]), float(turret_data["front_slope"]))), 0.2, 0.8)
	var gun_pivot := Node3D.new()
	gun_pivot.name = "GunPivot"
	gun_pivot.position = Vector3(0, 0, -float(turret_data["length"]) * 0.42 if bool(turret_data["enabled"]) else -0.4)
	turret.add_child(gun_pivot)
	var barrel_length: float = gun["barrel_length_m"]
	var barrel_radius := maxf(0.04, float(gun["caliber_mm"]) / 1000.0 * 0.35)
	var barrel_mesh := CylinderMesh.new()
	barrel_mesh.top_radius = barrel_radius
	barrel_mesh.bottom_radius = barrel_radius * 1.15
	barrel_mesh.height = barrel_length
	var barrel := MeshInstance3D.new()
	barrel.name = "Barrel"
	barrel.mesh = barrel_mesh
	barrel.material_override = steel_material
	barrel.rotation.x = -PI * 0.5
	barrel.position = Vector3(0, 0, -barrel_length * 0.5)
	gun_pivot.add_child(barrel)
	add_box(gun_pivot, "MuzzleBrake", Vector3(barrel_radius * 3.0, barrel_radius * 3.0, 0.35), Vector3(0, 0, -barrel_length), dark_material)
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = Vector3(0, 0, -barrel_length - 0.25)
	gun_pivot.add_child(muzzle)
	for side in [-1.0, 1.0]:
		var track_width: float = tracks["width"]
		var track_x: float = side * (hull_width * 0.5 + track_width * 0.5 + 0.06)
		add_box(root, "Track", Vector3(track_width, 0.9, hull_length + 0.6), Vector3(track_x, 0.45, 0), dark_material)
		var wheel_count: int = int(tracks["road_wheels"])
		var wheel_radius: float = float(tracks["wheel_diameter"]) * 0.5
		for index in range(wheel_count):
			var wheel_z := -hull_length * 0.4 + (index + 0.5) * (hull_length * 0.8 / wheel_count)
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = wheel_radius
			wheel_mesh.bottom_radius = wheel_radius
			wheel_mesh.height = track_width * 0.85
			var wheel := MeshInstance3D.new()
			wheel.mesh = wheel_mesh
			wheel.material_override = steel_material
			wheel.rotation.z = PI * 0.5
			wheel.position = Vector3(track_x, wheel_radius + 0.08, wheel_z)
			root.add_child(wheel)
	if bool(cosmetics.get("fixtures", true)):
		var light_material := make_material(Color(1.0, 0.85, 0.55), 0.1, 0.3)
		light_material.emission_enabled = true
		light_material.emission = Color(1.0, 0.75, 0.35)
		light_material.emission_energy_multiplier = 1.5
		for side in [-1.0, 1.0]:
			add_box(root, "Headlight", Vector3(0.28, 0.22, 0.16), Vector3(side * hull_width * 0.34, hull_center_y + 0.25, -hull_length * 0.52), light_material)
		add_box(root, "Stowage", Vector3(hull_width * 0.55, 0.35, 0.7), Vector3(0, hull_center_y + 0.25, hull_length * 0.48), dark_material)
	return root

static func calculate_stats(data: Dictionary) -> Dictionary:
	var hull: Dictionary = data["hull"]
	var turret: Dictionary = data["turret"]
	var tracks: Dictionary = data["tracks"]
	var engine: Dictionary = data["engine"]
	var gun: Dictionary = data["gun"]
	var hull_area := 2.0 * (float(hull["width"]) * float(hull["length"]) + float(hull["width"]) * float(hull["height"]) + float(hull["length"]) * float(hull["height"]))
	var turret_area := 2.0 * (float(turret["width"]) * float(turret["length"]) + float(turret["width"]) * float(turret["height"]) + float(turret["length"]) * float(turret["height"]))
	var average_armor := (float(hull["armor_mm"]) + float(turret["armor_mm"])) * 0.5 / 1000.0
	var armor_mass := (hull_area + turret_area) * average_armor * 7850.0 * 0.35
	var track_mass := 2.0 * (float(hull["length"]) + 1.0) * float(tracks["width"]) * 180.0 + float(tracks["road_wheels"]) * float(tracks["wheel_diameter"]) * 12.0
	var engine_mass := float(engine["displacement_l"]) * 20.0 + float(engine["cylinders"]) * 25.0
	var gun_mass := float(gun["caliber_mm"]) * 0.8 + float(gun["barrel_length_m"]) * 150.0
	var total_kg := armor_mass + track_mass + engine_mass + gun_mass + 1200.0
	var tons := total_kg / 1000.0
	var power_hp := float(engine["displacement_l"]) * 22.0
	var power_to_weight := power_hp / maxf(tons, 1.0)
	var top_speed := clampf(power_to_weight * 7.5, 8.0, 70.0)
	var contact_area := maxf(2.0 * float(hull["length"]) * float(tracks["width"]), 0.1)
	var ground_pressure := total_kg * 9.81 / contact_area / 1000.0
	return {
		"weight_tons": tons,
		"power_hp": power_hp,
		"power_to_weight": power_to_weight,
		"top_speed_kmh": top_speed,
		"ground_pressure_kpa": ground_pressure,
		"muzzle_velocity": BallisticsScript.muzzle_velocity(float(gun["caliber_mm"]), float(gun["barrel_length_m"])),
		"reload_time": BallisticsScript.reload_time(float(gun["caliber_mm"])),
		"caliber_mm": float(gun["caliber_mm"]),
		"barrel_length_m": float(gun["barrel_length_m"])
	}

static func effective_armor(armor_mm: float, angle_deg: float) -> float:
	return armor_mm / maxf(cos(deg_to_rad(angle_deg)), 0.17)

static func heat_color(armor_mm: float) -> Color:
	var t := clampf(armor_mm / 150.0, 0.0, 1.0)
	return Color.from_hsv(lerpf(0.33, 0.0, t), 0.8, 0.9)

static func make_material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material

static func add_box(parent: Node3D, node_name: String, box_size: Vector3, position: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	parent.add_child(instance)
	return instance
