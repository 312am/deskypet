extends Node
class_name PetAnimationController

signal frame_size_changed(frame_size: Vector2)
signal draw_offset_changed(draw_offset: Vector2)

const DEFAULT_FPS: float = 8.0
const DEFAULT_FRAME_SIZE: Vector2i = Vector2i(32, 32)

@onready var _sprite: Sprite2D = $"../Sprite2D"

var _loaded_states: Dictionary = {}
var _atlas_path: String = ""
var _atlas_texture: Texture2D
var _atlas_textures: Dictionary = {}
var _animations: Dictionary = {}
var _current_state: String = ""
var _frame_index: int = 0
var _frame_elapsed: float = 0.0


func setup(config: Dictionary) -> void:
	_loaded_states.clear()
	_animations.clear()
	_atlas_textures.clear()
	_atlas_texture = null
	_atlas_path = str(config.get("atlas_path", ""))
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	if not _atlas_path.is_empty():
		_atlas_texture = _load_texture(_atlas_path)

	_animations = (config.get("animations", {}) as Dictionary).duplicate(true)
	for state_name in _animations.keys():
		var animation: Dictionary = _animations[state_name] as Dictionary
		if _is_animation_valid(animation):
			_loaded_states[str(state_name)] = _runtime_animation(animation)

	# Legacy fallback: old "state_sprites" format was one image per state.
	var legacy_state_sprites: Dictionary = config.get("state_sprites", {}) as Dictionary
	if _loaded_states.is_empty() and not legacy_state_sprites.is_empty():
		for state_name in legacy_state_sprites.keys():
			var path: String = str(legacy_state_sprites[state_name])
			if not path.is_empty():
				_load_legacy_state_texture(str(state_name), path)

	if _loaded_states.is_empty():
		_create_placeholder_idle()


func _process(delta: float) -> void:
	if _current_state.is_empty() or not _loaded_states.has(_current_state):
		return

	var data: Dictionary = _loaded_states[_current_state] as Dictionary
	if int(data["frame_count"]) <= 1:
		return

	_frame_elapsed += delta
	var frame_duration: float = _get_frame_duration(data, _frame_index)
	if _frame_elapsed < frame_duration:
		return

	while _frame_elapsed >= frame_duration:
		_frame_elapsed -= frame_duration
		_frame_index = (_frame_index + 1) % int(data["frame_count"])
		frame_duration = _get_frame_duration(data, _frame_index)
	_apply_region()


func has_state(state_name: String) -> bool:
	return _loaded_states.has(state_name)


func get_available_states() -> Array[String]:
	var states: Array[String] = []
	for state_name in _loaded_states.keys():
		states.append(str(state_name))
	states.sort()
	return states


func get_atlas_config() -> Dictionary:
	return {
		"atlas_path": _atlas_path,
		"animations": _animations.duplicate(true),
	}


func set_atlas_path(file_path: String) -> void:
	_atlas_path = file_path
	_atlas_texture = null
	if not file_path.is_empty():
		_atlas_texture = _load_texture(file_path)
	_rebuild_loaded_states()


func set_animation(state_name: String, animation: Dictionary) -> bool:
	var definition: Dictionary = _sanitize_animation_definition(animation)
	if not _is_animation_valid(definition):
		return false
	_animations[state_name] = definition
	_loaded_states[state_name] = _runtime_animation(definition)
	return true


func get_animation(state_name: String) -> Dictionary:
	if _animations.has(state_name):
		return (_animations[state_name] as Dictionary).duplicate(true)
	return _default_animation()


func play(state_name: String) -> bool:
	if not has_state(state_name):
		return false

	_current_state = state_name
	_frame_index = 0
	_frame_elapsed = 0.0
	var data: Dictionary = _loaded_states[_current_state] as Dictionary
	_sprite.texture = data["texture"] as Texture2D
	_sprite.region_enabled = true
	_apply_region()
	return true


func set_facing(direction: int) -> void:
	if direction != 0:
		_sprite.flip_h = direction < 0


func get_frame_size() -> Vector2:
	if _current_state.is_empty() or not _loaded_states.has(_current_state):
		return Vector2(96, 96)
	var data: Dictionary = _loaded_states[_current_state] as Dictionary
	return data["frame_size"] as Vector2


func get_draw_offset() -> Vector2:
	if _current_state.is_empty() or not _loaded_states.has(_current_state):
		return Vector2.ZERO
	var data: Dictionary = _loaded_states[_current_state] as Dictionary
	return Vector2(float(data.get("draw_offset_x", 0)), float(data.get("draw_offset_y", 0)))


func _load_texture(file_path: String) -> Texture2D:
	if _atlas_textures.has(file_path):
		return _atlas_textures[file_path] as Texture2D

	if not FileAccess.file_exists(file_path):
		push_warning("Atlas no encontrado: %s" % file_path)
		return null

	var image: Image = Image.new()
	var error: Error = image.load(file_path)
	if error != OK:
		push_warning("No se pudo cargar atlas: %s" % file_path)
		return null

	var texture: Texture2D = ImageTexture.create_from_image(image)
	_atlas_textures[file_path] = texture
	return texture


func _load_legacy_state_texture(state_name: String, file_path: String) -> bool:
	var texture: Texture2D = _load_texture(file_path)
	if texture == null:
		return false

	var image: Image = texture.get_image()
	var frame_height: int = maxi(1, image.get_height())
	var frame_count: int = maxi(1, int(floor(float(image.get_width()) / float(frame_height))))
	var frame_width: int = int(floor(float(image.get_width()) / float(frame_count)))

	_loaded_states[state_name] = {
		"texture": texture,
		"frame_size": Vector2(frame_width, frame_height),
		"start_col": 0,
		"row": 0,
		"frame_count": frame_count,
		"fps": DEFAULT_FPS,
		"durations": [],
		"legacy": true,
	}
	return true


func _create_placeholder_idle() -> void:
	var size: int = 96
	var image: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))

	for y in range(size):
		for x in range(size):
			var in_body: bool = x >= 18 and x <= 78 and y >= 18 and y <= 78
			var in_eye: bool = (x >= 36 and x <= 42 and y >= 44 and y <= 50) or (x >= 58 and x <= 64 and y >= 44 and y <= 50)
			var in_mouth: bool = x >= 42 and x <= 60 and y >= 62 and y <= 66
			if in_body:
				image.set_pixel(x, y, Color(0.18, 0.49, 0.42, 1.0))
			if in_eye or in_mouth:
				image.set_pixel(x, y, Color(0.96, 0.93, 0.86, 1.0))

	_loaded_states["idle"] = {
		"texture": ImageTexture.create_from_image(image),
		"frame_size": Vector2(size, size),
		"start_col": 0,
		"row": 0,
		"frame_count": 1,
		"fps": DEFAULT_FPS,
		"durations": [],
	}


func _apply_region() -> void:
	var data: Dictionary = _loaded_states[_current_state] as Dictionary
	var raw_frame_size: Vector2 = data["frame_size"] as Vector2
	var crop_inset: int = int(data.get("crop_inset", 0))
	var visible_frame_size: Vector2 = Vector2(
		maxf(1.0, raw_frame_size.x - float(crop_inset * 2)),
		maxf(1.0, raw_frame_size.y - float(crop_inset * 2))
	)
	var col: int = int(data.get("start_col", 0)) + _frame_index
	var row: int = int(data.get("row", 0))
	var offset_x: int = int(data.get("offset_x", 0))
	var offset_y: int = int(data.get("offset_y", 0))
	_sprite.region_rect = Rect2(
		offset_x + col * raw_frame_size.x + crop_inset,
		offset_y + row * raw_frame_size.y + crop_inset,
		visible_frame_size.x,
		visible_frame_size.y
	)
	frame_size_changed.emit(visible_frame_size)
	draw_offset_changed.emit(get_draw_offset())


func _rebuild_loaded_states() -> void:
	_loaded_states.clear()
	for state_name in _animations.keys():
		var animation: Dictionary = _animations[state_name] as Dictionary
		if _is_animation_valid(animation):
			_loaded_states[str(state_name)] = _runtime_animation(animation)
	if _loaded_states.is_empty():
		_create_placeholder_idle()


func _sanitize_animation_definition(animation: Dictionary) -> Dictionary:
	var source: Dictionary = animation.duplicate(true)
	if animation.has("frame_size"):
		var frame_size: Vector2 = animation["frame_size"] as Vector2
		source["frame_w"] = int(frame_size.x)
		source["frame_h"] = int(frame_size.y)

	var frame_w: int = maxi(1, int(source.get("frame_w", DEFAULT_FRAME_SIZE.x)))
	var frame_h: int = maxi(1, int(source.get("frame_h", DEFAULT_FRAME_SIZE.y)))
	var durations: Array = _sanitize_durations(source.get("durations", []))
	var animation_atlas_path: String = str(source.get("atlas_path", _atlas_path))
	return {
		"atlas_path": animation_atlas_path,
		"frame_w": frame_w,
		"frame_h": frame_h,
		"offset_x": maxi(0, int(source.get("offset_x", 0))),
		"offset_y": maxi(0, int(source.get("offset_y", 0))),
		"crop_inset": maxi(0, int(source.get("crop_inset", 0))),
		"draw_offset_x": int(source.get("draw_offset_x", 0)),
		"draw_offset_y": int(source.get("draw_offset_y", 0)),
		"start_col": maxi(0, int(source.get("start_col", 0))),
		"row": maxi(0, int(source.get("row", 0))),
		"frame_count": maxi(1, int(source.get("frame_count", 1))),
		"fps": maxf(0.1, float(source.get("fps", DEFAULT_FPS))),
		"durations": durations,
	}


func _runtime_animation(animation: Dictionary) -> Dictionary:
	var definition: Dictionary = _sanitize_animation_definition(animation)
	var texture: Texture2D = _get_texture_for_animation(definition)
	return {
		"texture": texture,
		"atlas_path": str(definition["atlas_path"]),
		"frame_size": Vector2(int(definition["frame_w"]), int(definition["frame_h"])),
		"offset_x": int(definition["offset_x"]),
		"offset_y": int(definition["offset_y"]),
		"crop_inset": int(definition["crop_inset"]),
		"draw_offset_x": int(definition["draw_offset_x"]),
		"draw_offset_y": int(definition["draw_offset_y"]),
		"start_col": int(definition["start_col"]),
		"row": int(definition["row"]),
		"frame_count": int(definition["frame_count"]),
		"fps": float(definition["fps"]),
		"durations": (definition["durations"] as Array).duplicate(true),
	}


func _default_animation() -> Dictionary:
	return {
		"atlas_path": _atlas_path,
		"frame_w": DEFAULT_FRAME_SIZE.x,
		"frame_h": DEFAULT_FRAME_SIZE.y,
		"offset_x": 0,
		"offset_y": 0,
		"crop_inset": 0,
		"draw_offset_x": 0,
		"draw_offset_y": 0,
		"start_col": 0,
		"row": 0,
		"frame_count": 1,
		"fps": DEFAULT_FPS,
		"durations": [],
	}


func _get_frame_duration(data: Dictionary, frame_index: int) -> float:
	var durations: Array = data.get("durations", []) as Array
	if not durations.is_empty() and frame_index >= 0 and frame_index < durations.size():
		return maxf(1.0 / 60.0, float(durations[frame_index]) / 60.0)
	return 1.0 / maxf(0.1, float(data.get("fps", DEFAULT_FPS)))


func _sanitize_durations(value: Variant) -> Array:
	var sanitized: Array = []
	if typeof(value) != TYPE_ARRAY:
		return sanitized
	var source: Array = value as Array
	for item in source:
		sanitized.append(maxi(1, int(item)))
	return sanitized


func _is_animation_valid(animation: Dictionary) -> bool:
	var texture: Texture2D = _get_texture_for_animation(animation)
	if texture == null:
		return false
	var definition: Dictionary = _sanitize_animation_definition(animation)
	var frame_size: Vector2 = Vector2(int(definition["frame_w"]), int(definition["frame_h"]))
	var offset_x: int = int(definition["offset_x"])
	var offset_y: int = int(definition["offset_y"])
	var start_col: int = int(definition["start_col"])
	var row: int = int(definition["row"])
	var frame_count: int = int(definition["frame_count"])
	var crop_inset: int = int(definition["crop_inset"])
	var atlas_size: Vector2 = texture.get_size()
	var max_x: float = offset_x + float(start_col + frame_count) * frame_size.x
	var max_y: float = offset_y + float(row + 1) * frame_size.y
	return crop_inset * 2 < frame_size.x and crop_inset * 2 < frame_size.y and max_x <= atlas_size.x and max_y <= atlas_size.y


func _get_texture_for_animation(animation: Dictionary) -> Texture2D:
	var definition: Dictionary = _sanitize_animation_definition(animation)
	var animation_atlas_path: String = str(definition.get("atlas_path", ""))
	if animation_atlas_path.is_empty():
		return _atlas_texture
	return _load_texture(animation_atlas_path)
