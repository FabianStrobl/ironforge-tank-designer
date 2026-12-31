class_name WorldBuilder
extends RefCounted

const TankFactoryScript = preload("res://scripts/tank_factory.gd")

static func build(parent: Node3D, mode: String, shadows: bool) -> Dictionary:
	var result := {
		"mud_zones": [],
		"targets": [],
		"plates": [],
		"spawn": Vector3(0, 0.2, 40),
		"sun": null
	}
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.16, 0.19, 0.22) if mode == "proving" else Color(0.08, 0.09, 0.1)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.65, 0.7, 0.78)
	environment.ambient_light_energy = 0.55
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	parent.add_child(world_environment)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_color = Color(1.0, 0.9, 0.75)
	sun.light_energy = 1.1
	sun.shadow_enabled = shadows
	parent.add_child(sun)
	result["sun"] = sun
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	parent.add_child(ground)
	var ground_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2000, 2000)
	ground_mesh.mesh = plane
	ground_mesh.material_override = TankFactoryScript.make_material(Color(0.24, 0.25, 0.24) if mode == "proving" else Color(0.12, 0.13, 0.14), 0.05, 0.95)
	ground.add_child(ground_mesh)
	var ground_collision := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(2000, 1, 2000)
	ground_collision.shape = ground_shape
	ground_collision.position.y = -0.5
	ground.add_child(ground_collision)
	if mode == "flat":
		_add_grid(parent)
	else:
		_add_proving_grounds(parent, result)
	return result

static func _add_grid(parent: Node3D) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.25, 0.28, 0.3)
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, material)
	for index in range(-25, 26):
		var point := index * 20.0
		mesh.surface_add_vertex(Vector3(point, 0.03, -500))
		mesh.surface_add_vertex(Vector3(point, 0.03, 500))
		mesh.surface_add_vertex(Vector3(-500, 0.03, point))
		mesh.surface_add_vertex(Vector3(500, 0.03, point))
	mesh.surface_end()
	var instance := MeshInstance3D.new()
	instance.name = "Grid"
	instance.mesh = mesh
	parent.add_child(instance)

static func _add_proving_grounds(parent: Node3D, result: Dictionary) -> void:
	var range_mesh := MeshInstance3D.new()
	var range_plane := PlaneMesh.new()
	range_plane.size = Vector2(90, 1000)
	range_mesh.mesh = range_plane
	range_mesh.position.y = 0.02
	range_mesh.material_override = TankFactoryScript.make_material(Color(0.34, 0.34, 0.32), 0.05, 0.9)
	parent.add_child(range_mesh)
	var mud_material := TankFactoryScript.make_material(Color(0.16, 0.11, 0.07), 0.0, 1.0)
	for mud_data in [[Vector2(25, 20), 8.0], [Vector2(-30, -80), 10.0], [Vector2(40, -180), 9.0]]:
		var center: Vector2 = mud_data[0]
		var radius: float = mud_data[1]
		var mud_mesh := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = radius
		cylinder.bottom_radius = radius
		cylinder.height = 0.08
		mud_mesh.mesh = cylinder
		mud_mesh.material_override = mud_material
		mud_mesh.position = Vector3(center.x, 0.05, center.y)
		parent.add_child(mud_mesh)
		result["mud_zones"].append({"center": center, "radius": radius})
	var plate_angles := [0.0, 30.0, 60.0]
	for index in range(plate_angles.size()):
		var angle: float = plate_angles[index]
		var plate := StaticBody3D.new()
		plate.name = "ArmorPlate%d" % index
		plate.position = Vector3(25 + index * 18, 2.5, -90 - index * 40)
		plate.rotation.x = deg_to_rad(angle)
		parent.add_child(plate)
		var plate_mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(8, 5, 0.4)
		plate_mesh.mesh = box
		plate_mesh.material_override = TankFactoryScript.make_material(Color(0.42, 0.43, 0.42), 0.7, 0.5)
		plate.add_child(plate_mesh)
		var plate_collision := CollisionShape3D.new()
		var plate_shape := BoxShape3D.new()
		plate_shape.size = box.size
		plate_collision.shape = plate_shape
		plate.add_child(plate_collision)
		result["plates"].append({"node": plate, "angle": angle, "armor_mm": 50.0})
	var ramp_data := [[Vector3(75, 3, 0), 15.0], [Vector3(-75, 3, 120), -15.0]]
	for ramp in ramp_data:
		var ramp_body := StaticBody3D.new()
		ramp_body.position = ramp[0]
		ramp_body.rotation.x = deg_to_rad(ramp[1])
		parent.add_child(ramp_body)
		var ramp_mesh := MeshInstance3D.new()
		var ramp_box := BoxMesh.new()
		ramp_box.size = Vector3(25, 1, 60)
		ramp_mesh.mesh = ramp_box
		ramp_mesh.material_override = TankFactoryScript.make_material(Color(0.3, 0.29, 0.25), 0.0, 1.0)
		ramp_body.add_child(ramp_mesh)
		var ramp_collision := CollisionShape3D.new()
		var ramp_shape := BoxShape3D.new()
		ramp_shape.size = ramp_box.size
		ramp_collision.shape = ramp_shape
		ramp_body.add_child(ramp_collision)
	var distances := [100, 250, 500, 800]
	var x_offsets := [0.0, 30.0, -35.0, 20.0]
	var colors := ["#5a4a42", "#4b5545", "#6b6250", "#454b50"]
	for index in range(distances.size()):
		var target_data := TankFactoryScript.default_blueprint()
		target_data["cosmetics"]["color"] = colors[index]
		target_data["hull"]["armor_mm"] = 40.0 + index * 15.0
		var target := TankFactoryScript.build_tank(target_data)
		target.name = "Target%d" % index
		target.position = Vector3(x_offsets[index], 0, -distances[index])
		target.rotation.y = PI
		target.set_meta("alive", true)
		target.set_meta("armor_mm", target_data["hull"]["armor_mm"])
		target.set_meta("distance", distances[index])
		parent.add_child(target)
		var label := Label3D.new()
		label.text = "TARGET %dm" % distances[index]
		label.font_size = 48
		label.pixel_size = 0.01
		label.position = Vector3(0, 4, 0)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.modulate = Color(1.0, 0.75, 0.35)
		target.add_child(label)
		result["targets"].append(target)
