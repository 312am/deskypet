extends Node
class_name WalkAreaController

const MODE_AUTO: String = "auto"
const MODE_MANUAL: String = "manual"
const MODE_MULTIPLE: String = "multiple"

var mode: String = MODE_MANUAL
var manual_rect: Rect2 = Rect2(100, 500, 900, 160)
var rects: Array[Rect2] = []


func setup(config: Dictionary) -> void:
	mode = str(config.get("mode", MODE_MANUAL))

	var manual_data: Dictionary = config.get("manual_rect", {}) as Dictionary
	manual_rect = _rect_from_dictionary(manual_data, manual_rect)

	rects.clear()
	var raw_rects: Array = config.get("rects", []) as Array
	for raw_rect in raw_rects:
		if typeof(raw_rect) == TYPE_DICTIONARY:
			rects.append(_rect_from_dictionary(raw_rect, manual_rect))


func apply_config(config: Dictionary) -> void:
	setup(config)


func clamp_point(point: Vector2) -> Vector2:
	var active_rects: Array[Rect2] = get_active_rects()
	if active_rects.is_empty():
		return point

	for rect in active_rects:
		if rect.has_point(point):
			return point

	var best_point: Vector2 = point
	var best_distance: float = INF
	for rect in active_rects:
		var candidate: Vector2 = Vector2(
			clampf(point.x, rect.position.x, rect.position.x + rect.size.x),
			clampf(point.y, rect.position.y, rect.position.y + rect.size.y)
		)
		var distance: float = point.distance_squared_to(candidate)
		if distance < best_distance:
			best_distance = distance
			best_point = candidate
	return best_point


func get_floor_y_for_x(x_position: float) -> float:
	var active_rects: Array[Rect2] = get_active_rects()
	if active_rects.is_empty():
		return point_fallback_floor()

	var best_rect: Rect2 = active_rects.front()
	var best_distance: float = INF
	for rect in active_rects:
		var clamped_x: float = clampf(x_position, rect.position.x, rect.position.x + rect.size.x)
		var distance: float = absf(x_position - clamped_x)
		if distance < best_distance:
			best_distance = distance
			best_rect = rect
	return best_rect.position.y + best_rect.size.y


func clamp_x(x_position: float) -> float:
	var active_rects: Array[Rect2] = get_active_rects()
	if active_rects.is_empty():
		return x_position

	var best_x: float = x_position
	var best_distance: float = INF
	for rect in active_rects:
		var candidate: float = clampf(x_position, rect.position.x, rect.position.x + rect.size.x)
		var distance: float = absf(x_position - candidate)
		if distance < best_distance:
			best_distance = distance
			best_x = candidate
	return best_x


func get_active_rects() -> Array[Rect2]:
	if mode == MODE_AUTO:
		var viewport_size: Vector2 = _get_viewport_size()
		return [Rect2(Vector2.ZERO, viewport_size)]
	if mode == MODE_MULTIPLE and not rects.is_empty():
		return rects.duplicate()
	return [manual_rect]


func point_fallback_floor() -> float:
	return _get_viewport_size().y


func reset_manual_area_to_viewport_floor() -> void:
	var viewport_size: Vector2 = _get_viewport_size()
	mode = MODE_MANUAL
	manual_rect = Rect2(
		Vector2(viewport_size.x * 0.08, viewport_size.y * 0.68),
		Vector2(viewport_size.x * 0.84, viewport_size.y * 0.26)
	)


func get_config() -> Dictionary:
	var rect_configs: Array = []
	for rect in rects:
		rect_configs.append(_rect_to_dictionary(rect))
	return {
		"mode": mode,
		"manual_rect": _rect_to_dictionary(manual_rect),
		"rects": rect_configs,
	}


func _rect_from_dictionary(data: Dictionary, fallback: Rect2) -> Rect2:
	return Rect2(
		Vector2(float(data.get("x", fallback.position.x)), float(data.get("y", fallback.position.y))),
		Vector2(float(data.get("w", fallback.size.x)), float(data.get("h", fallback.size.y)))
	)


func _rect_to_dictionary(rect: Rect2) -> Dictionary:
	return {
		"x": rect.position.x,
		"y": rect.position.y,
		"w": rect.size.x,
		"h": rect.size.y,
	}


func _get_viewport_size() -> Vector2:
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return Vector2(1280, 720)
	return viewport.get_visible_rect().size
