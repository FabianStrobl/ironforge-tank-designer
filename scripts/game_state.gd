class_name GameState
extends RefCounted

const TankFactoryScript = preload("res://scripts/tank_factory.gd")
const BLUEPRINT_PATH := "user://blueprints.json"
const SETTINGS_PATH := "user://settings.json"
const EXPORT_PATH := "user://ironforge_blueprint.json"

var blueprint: Dictionary
var settings: Dictionary
var cheats: Dictionary
var undo_stack: Array = []
var redo_stack: Array = []

func _init() -> void:
	blueprint = default_blueprint()
	settings = default_settings()
	cheats = default_cheats()
	load_all()

func default_blueprint() -> Dictionary:
	return TankFactoryScript.default_blueprint()

func default_settings() -> Dictionary:
	return {
		"graphics": {
			"quality": "Medium",
			"resolution_scale": 0.8,
			"shadows": "Low",
			"textures_aa": true,
			"fps_cap": 60,
			"show_fps": false
		},
		"controls": {
			"joystick_size": 1.0,
			"joystick_opacity": 0.55,
			"aim_sensitivity": 1.0,
			"invert_y": false
		},
		"audio": {
			"master": 0.8,
			"engine": 0.7,
			"cannon": 0.85,
			"ui": 0.65
		}
	}

func default_cheats() -> Dictionary:
	return {
		"no_clip": false,
		"infinite_weight": false,
		"infinite_ammo": false,
		"invulnerable": false,
		"unrealistic": false
	}

func load_all() -> void:
	var saved := _read_dict(SETTINGS_PATH)
	if not saved.is_empty():
		if saved.has("settings") and typeof(saved["settings"]) == TYPE_DICTIONARY:
			settings = _with_defaults(saved["settings"], default_settings())
		if saved.has("cheats") and typeof(saved["cheats"]) == TYPE_DICTIONARY:
			cheats = _with_defaults(saved["cheats"], default_cheats())
	var saved_blueprint := _read_dict(BLUEPRINT_PATH)
	if not saved_blueprint.is_empty():
		blueprint = _with_defaults(saved_blueprint, default_blueprint())

func save_blueprint() -> void:
	_write_json(BLUEPRINT_PATH, blueprint)

func load_blueprint() -> bool:
	var saved := _read_dict(BLUEPRINT_PATH)
	if saved.is_empty():
		return false
	blueprint = _with_defaults(saved, default_blueprint())
	return true

func save_settings() -> void:
	_write_json(SETTINGS_PATH, {"settings": settings, "cheats": cheats})

func export_blueprint() -> String:
	_write_json(EXPORT_PATH, blueprint)
	return ProjectSettings.globalize_path(EXPORT_PATH)

func push_undo() -> void:
	undo_stack.append(JSON.stringify(blueprint))
	if undo_stack.size() > 40:
		undo_stack.pop_front()
	redo_stack.clear()

func undo() -> bool:
	if undo_stack.is_empty():
		return false
	redo_stack.append(JSON.stringify(blueprint))
	var parsed = JSON.parse_string(undo_stack.pop_back())
	if typeof(parsed) == TYPE_DICTIONARY:
		blueprint = parsed
		return true
	return false

func redo() -> bool:
	if redo_stack.is_empty():
		return false
	undo_stack.append(JSON.stringify(blueprint))
	var parsed = JSON.parse_string(redo_stack.pop_back())
	if typeof(parsed) == TYPE_DICTIONARY:
		blueprint = parsed
		return true
	return false

func _read_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return {}

func _write_json(path: String, data: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data, "\t"))
		file.close()

func _with_defaults(value: Dictionary, defaults: Dictionary) -> Dictionary:
	for key in defaults:
		if not value.has(key):
			value[key] = defaults[key]
		elif typeof(value[key]) == TYPE_DICTIONARY and typeof(defaults[key]) == TYPE_DICTIONARY:
			value[key] = _with_defaults(value[key], defaults[key])
	return value
