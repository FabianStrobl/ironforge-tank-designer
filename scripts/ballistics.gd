class_name Ballistics
extends RefCounted

static func muzzle_velocity(caliber_mm: float, barrel_length_m: float) -> float:
	return clampf(350.0 + barrel_length_m * 95.0 - caliber_mm * 0.25, 300.0, 1800.0)

static func reload_time(caliber_mm: float) -> float:
	return clampf(2.0 + caliber_mm / 50.0, 2.0, 8.0)

static func effective_armor(armor_mm: float, impact_angle_deg: float) -> float:
	return armor_mm / maxf(cos(deg_to_rad(impact_angle_deg)), 0.17)

static func penetration_at_distance(caliber_mm: float, barrel_length_m: float, distance_m: float, impact_angle_deg: float, armor_mm: float) -> Dictionary:
	var velocity := muzzle_velocity(caliber_mm, barrel_length_m)
	var base_penetration := caliber_mm * (0.75 + barrel_length_m * 0.16) * clampf(1.0 - distance_m / 6000.0, 0.35, 1.0)
	var los_thickness := effective_armor(armor_mm, impact_angle_deg)
	var ricochet := impact_angle_deg > 70.0
	var penetrated := not ricochet and base_penetration > los_thickness
	var result := "RICOCHET"
	if not ricochet:
		result = "PENETRATED" if penetrated else "NO PENETRATION"
	return {
		"velocity": velocity,
		"penetration_mm": base_penetration,
		"los_armor_mm": los_thickness,
		"ricochet": ricochet,
		"penetrated": penetrated,
		"spalling": penetrated and base_penetration > los_thickness * 1.5,
		"result": result
	}
