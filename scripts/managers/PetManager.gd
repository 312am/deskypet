extends Node
class_name PetManager

signal pets_changed
signal pet_config_requested(pet_id: String)
signal areas_changed

const PET_SCENE: PackedScene = preload("res://scenes/pet/Pet.tscn")

var _save_load_manager: SaveLoadManager
var _pets_root: Node2D
var _pets: Array[Pet] = []
var _areas: Array[Dictionary] = []


func setup(save_load_manager: SaveLoadManager, pets_root: Node2D) -> void:
	_save_load_manager = save_load_manager
	_pets_root = pets_root
	_ensure_desktop_area()


func add_pet(config: Dictionary) -> Pet:
	var pet: Pet = PET_SCENE.instantiate() as Pet
	_pets_root.add_child(pet)

	var merged_config: Dictionary = _merged_pet_config(config)
	pet.setup(merged_config)
	pet.config_changed.connect(_on_pet_config_changed)
	pet.request_config.connect(_on_pet_request_config)
	_pets.append(pet)
	_sync_pet_area(pet)

	pets_changed.emit()
	save_all()
	return pet


func restore_from_config(config: Dictionary) -> bool:
	_restore_areas(config)
	if not config.has("pets") or typeof(config["pets"]) != TYPE_ARRAY:
		return false

	var saved_pets: Array = config["pets"] as Array
	for pet_config in saved_pets:
		if typeof(pet_config) == TYPE_DICTIONARY:
			add_pet(pet_config)
	return not _pets.is_empty()


func get_pets() -> Array[Pet]:
	return _pets.duplicate()


func get_pet_by_id(pet_id: String) -> Pet:
	for pet in _pets:
		if pet.pet_id == pet_id:
			return pet
	return null


func update_pet_config(pet_id: String, patch: Dictionary) -> void:
	var pet: Pet = get_pet_by_id(pet_id)
	if pet == null:
		return
	pet.apply_config(patch)
	pets_changed.emit()
	save_all()


func get_areas() -> Array[Dictionary]:
	_ensure_desktop_area()
	return _areas.duplicate(true)


func add_area(rect: Rect2) -> Dictionary:
	var area: Dictionary = {
		"id": "area_%s_%s" % [Time.get_unix_time_from_system(), randi_range(1000, 9999)],
		"name": "Area %s" % _get_next_area_number(),
		"desktop": false,
		"rect": _rect_to_dictionary(rect),
	}
	_areas.append(area)
	areas_changed.emit()
	save_all()
	return area


func remove_area(area_id: String) -> void:
	if area_id == "desktop":
		return
	for area in _areas:
		if str(area.get("id", "")) == area_id:
			_areas.erase(area)
			break
	for pet in _pets:
		if pet.assigned_area_id == area_id:
			_apply_area_to_pet(pet, "desktop")
	areas_changed.emit()
	pets_changed.emit()
	save_all()


func assign_pet_to_area(pet_id: String, area_id: String) -> void:
	var pet: Pet = get_pet_by_id(pet_id)
	if pet == null:
		return
	_apply_area_to_pet(pet, area_id)
	pets_changed.emit()
	save_all()


func _apply_area_to_pet(pet: Pet, area_id: String) -> void:
	var area: Dictionary = get_area_by_id(area_id)
	var resolved_area_id: String = area_id
	if area.is_empty():
		resolved_area_id = "desktop"
		area = get_area_by_id(resolved_area_id)
	var patch: Dictionary = {
		"area_id": resolved_area_id,
		"walk_area": _walk_area_from_area(area),
	}
	pet.apply_config(patch)


func get_area_by_id(area_id: String) -> Dictionary:
	_ensure_desktop_area()
	for area in _areas:
		if str(area.get("id", "")) == area_id:
			return area.duplicate(true)
	return {}


func set_pet_atlas_path(pet_id: String, file_path: String) -> void:
	var pet: Pet = get_pet_by_id(pet_id)
	if pet == null:
		return
	pet.set_atlas_path(file_path)
	pets_changed.emit()
	save_all()


func set_pet_state_animation(pet_id: String, state_name: String, animation: Dictionary) -> bool:
	var pet: Pet = get_pet_by_id(pet_id)
	if pet == null:
		return false
	if not pet.set_state_animation(state_name, animation):
		return false
	pets_changed.emit()
	save_all()
	return true


func set_pet_state(pet_id: String, state_name: String) -> bool:
	var pet: Pet = get_pet_by_id(pet_id)
	if pet == null:
		return false
	if not pet.set_state(state_name):
		return false
	save_all()
	return true


func center_pet(pet_id: String) -> void:
	var pet: Pet = get_pet_by_id(pet_id)
	if pet == null:
		return
	pet.center_on_screen()
	pets_changed.emit()
	save_all()


func remove_pet(pet_id: String) -> void:
	var pet: Pet = get_pet_by_id(pet_id)
	if pet == null:
		return
	_pets.erase(pet)
	pet.queue_free()
	pets_changed.emit()
	save_all()


func save_all() -> void:
	if _save_load_manager == null:
		return
	_save_load_manager.save_config(get_config())


func get_config() -> Dictionary:
	var pet_configs: Array = []
	for pet in _pets:
		pet_configs.append(pet.get_config())
	return {
		"version": 1,
		"areas": _areas.duplicate(true),
		"pets": pet_configs,
	}


func _on_pet_config_changed(_pet_id: String) -> void:
	pets_changed.emit()
	save_all()


func _on_pet_request_config(pet_id: String) -> void:
	pet_config_requested.emit(pet_id)


func _merged_pet_config(config: Dictionary) -> Dictionary:
	var base: Dictionary = get_default_pet_config()
	for key in config.keys():
		if typeof(base.get(key)) == TYPE_DICTIONARY and typeof(config[key]) == TYPE_DICTIONARY:
			var config_section: Dictionary = config[key] as Dictionary
			var nested: Dictionary = (base[key] as Dictionary).duplicate(true)
			for nested_key in config_section.keys():
				nested[nested_key] = config_section[nested_key]
			base[key] = nested
		else:
			base[key] = config[key]
	return base


func get_default_pet_config() -> Dictionary:
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	return {
		"id": "pet_%s_%s" % [Time.get_unix_time_from_system(), randi_range(1000, 9999)],
		"name": "Mascota",
		"area_id": "desktop",
		"position": {"x": viewport_size.x * 0.5, "y": viewport_size.y * 0.82},
		"ground_offset_y": 0.0,
		"sprite_scale": 2.0,
		"decision_interval": 5.0,
		"probabilities": {"idle": 60.0, "walk": 30.0, "run": 10.0},
		"state_sprites": {},
		"atlas_path": "",
		"animations": {},
		"active_state": "idle",
		"walk_area": {
			"mode": "auto",
			"manual_rect": {
				"x": 0.0,
				"y": 0.0,
				"w": viewport_size.x,
				"h": viewport_size.y,
			},
			"rects": [],
		},
	}


func _restore_areas(config: Dictionary) -> void:
	_areas.clear()
	if config.has("areas") and typeof(config["areas"]) == TYPE_ARRAY:
		for raw_area in config["areas"]:
			if typeof(raw_area) == TYPE_DICTIONARY:
				_areas.append((raw_area as Dictionary).duplicate(true))
	_ensure_desktop_area()


func _sync_pet_area(pet: Pet) -> void:
	var area_id: String = pet.assigned_area_id
	if get_area_by_id(area_id).is_empty():
		area_id = "desktop"
	_apply_area_to_pet(pet, area_id)


func _ensure_desktop_area() -> void:
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var desktop_rect: Dictionary = _rect_to_dictionary(Rect2(Vector2.ZERO, viewport_size))
	for area in _areas:
		if str(area.get("id", "")) == "desktop":
			area["name"] = "Desktop principal"
			area["desktop"] = true
			area["rect"] = desktop_rect
			return
	_areas.push_front({
		"id": "desktop",
		"name": "Desktop principal",
		"desktop": true,
		"rect": desktop_rect,
	})


func _get_next_area_number() -> int:
	var count: int = 0
	for area in _areas:
		if not bool(area.get("desktop", false)):
			count += 1
	return count + 1


func _walk_area_from_area(area: Dictionary) -> Dictionary:
	if str(area.get("id", "")) == "desktop":
		return {"mode": "auto", "manual_rect": area.get("rect", {}), "rects": []}
	return {"mode": "manual", "manual_rect": area.get("rect", {}), "rects": []}


func _rect_to_dictionary(rect: Rect2) -> Dictionary:
	return {
		"x": rect.position.x,
		"y": rect.position.y,
		"w": rect.size.x,
		"h": rect.size.y,
	}
