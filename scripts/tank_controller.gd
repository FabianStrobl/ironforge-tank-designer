class_name TankController
extends CharacterBody3D

signal shot(origin: Vector3, direction: Vector3, speed: float, caliber: float, barrel: float)
signal status_message(text: String)

const TankFactoryScript = preload("res://scripts/tank_factory.gd")

var blueprint: Dictionary
var stats: Dictionary
var visual: Node3D
var turret: Node3D
var gun_pivot: Node3D
var muzzle: Marker3D
var mud_zones: Array = []
var drive_input := Vector2.ZERO
var aim_input := Vector2.ZERO
var aim_sensitivity := 1.0
var active := false
var infinite_ammo := false
var current_speed := 0.0
var reload_remaining := 0.0
var ammo := 24
var gear := 3
var recoil := 0.0
var elapsed := 0.0
var gear_factors := [0.35, 0.55, 0.75, 0.9, 1.0]

func setup(data: Dictionary, world: Dictionary) -> void:
	blueprint = data
	stats = TankFactoryScript.calculate_stats(data)
	mud_zones = world.get("mud_zones", [])
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(50)
	floor_stop_on_slope = true
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(float(data["hull"]["width"]) + 0.8, 1.8, float(data["hull"]["length"]) + 0.8)
	shape.shape = box
	shape.position.y = 0.9
	add_child(shape)
	visual = TankFactoryScript.build_tank(data)
	add_child(visual)
	turret = visual.find_child("Turret", true, false)
	gun_pivot = visual.find_child("GunPivot", true, false)
	muzzle = visual.find_child("Muzzle", true, false)

func _physics_process(delta: float) -> void:
	if not active:
		return
	elapsed += delta
	var throttle := clampf(drive_input.y, -1.0, 1.0)
	var steer := clampf(drive_input.x, -1.0, 1.0)
	var max_speed: float = float(stats["top_speed_kmh"]) / 3.6 * float(gear_factors[gear - 1])
	var flat_position := Vector2(global_position.x, global_position.z)
	for zone in mud_zones:
		if flat_position.distance_to(zone["center"]) < float(zone["radius"]):
			max_speed *= 0.45
	if is_on_floor() and get_floor_normal().y < 0.6:
		max_speed *= 0.6
	var target_speed: float = throttle * max_speed
	var acceleration := 4.0 if absf(throttle) > 0.05 else 8.0
	current_speed = move_toward(current_speed, target_speed, acceleration * delta)
	var left_track := throttle - steer * 0.6
	var right_track := throttle + steer * 0.6
	rotate_y((right_track - left_track) * 0.9 * delta)
	if not is_on_floor():
		velocity.y -= 9.8 * delta
	else:
		velocity.y = 0.0
	var forward := -global_transform.basis.z
	velocity.x = forward.x * current_speed - forward.x * recoil
	velocity.z = forward.z * current_speed - forward.z * recoil
	recoil = move_toward(recoil, 0.0, 10.0 * delta)
	move_and_slide()
	if visual != null:
		var suspension := sin(elapsed * 10.0) * 0.025 * clampf(absf(current_speed) / 5.0, 0.0, 1.0)
		visual.position.y = suspension
		visual.rotation.z = lerpf(visual.rotation.z, -steer * 0.05, clampf(delta * 5.0, 0.0, 1.0))
		visual.rotation.x = lerpf(visual.rotation.x, -recoil * 0.02, clampf(delta * 8.0, 0.0, 1.0))

func _process(delta: float) -> void:
	if not active:
		return
	reload_remaining = maxf(0.0, reload_remaining - delta)
	if turret != null:
		turret.rotate_y(-aim_input.x * 1.2 * delta * aim_sensitivity)
	if gun_pivot != null:
		var elevation := gun_pivot.rotation.x + aim_input.y * 0.8 * delta * aim_sensitivity
		gun_pivot.rotation.x = clampf(elevation, deg_to_rad(-10), deg_to_rad(20))

func fire() -> void:
	if not active:
		return
	if reload_remaining > 0.0:
		status_message.emit("Reloading: %.1fs" % reload_remaining)
		return
	if ammo <= 0 and not infinite_ammo:
		status_message.emit("Out of ammo")
		return
	if not infinite_ammo:
		ammo -= 1
	reload_remaining = 0.0 if infinite_ammo else float(stats["reload_time"])
	recoil = 4.0
	if muzzle != null:
		var origin := muzzle.global_position
		var direction := -muzzle.global_transform.basis.z.normalized()
		shot.emit(origin, direction, float(stats["muzzle_velocity"]), float(stats["caliber_mm"]), float(stats["barrel_length_m"]))

func shift_gear(direction: int) -> void:
	gear = clampi(gear + direction, 1, 5)
	current_speed *= 0.8

func speed_kmh() -> float:
	return absf(current_speed) * 3.6
