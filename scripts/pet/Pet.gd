extends Area2D
class_name Pet

signal config_changed(pet_id: String)
signal request_config(pet_id: String)
signal action_selected(pet_id: String, action: String)

const WALK_SPEED: float = 70.0
const RUN_SPEED: float = 150.0
const GRAVITY: float = 900.0
const MIN_BOUNCE_SPEED: float = 120.0
const MAX_BOUNCE_SPEED: float = 150.0
const BOUNCE_DAMPING: float = 0.28
const SHADOW_COLOR: Color = Color(0.0, 0.0, 0.0, 0.32)
const MENU_FEED: int = 1
const MENU_SLEEP: int = 2
const MENU_SOCIAL: int = 3
const MENU_CONFIG: int = 10

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _collision_shape: CollisionShape2D = $CollisionShape2D
@onready var _name_label: Label = $NameLabel
@onready var _context_menu: PopupMenu = $ContextMenu
@onready var _animation_controller: PetAnimationController = $AnimationController
@onready var _behavior_controller: PetBehaviorController = $BehaviorController
@onready var _walk_area_controller: WalkAreaController = $WalkAreaController

var pet_id: String = ""
var display_name: String = "Mascota"
var assigned_area_id: String = "desktop"
var ground_offset_y: float = 0.0
var sprite_scale: float = 2.0
var decision_interval: float = 5.0
var probabilities: Dictionary = {"idle": 60.0, "walk": 30.0, "run": 10.0}
var active_state: String = "idle"

var _dragging: bool = false
var _drag_offset: Vector2 = Vector2.ZERO
var _move_direction: int = 0
var _move_speed: float = 0.0
var _draw_offset: Vector2 = Vector2.ZERO
var _vertical_velocity: float = 0.0
var _mouse_over: bool = false
var _current_frame_size: Vector2 = Vector2(96, 96)


func setup(config: Dictionary) -> void:
	if _collision_shape.shape != null:
		_collision_shape.shape = _collision_shape.shape.duplicate()

	pet_id = str(config.get("id", pet_id))
	display_name = str(config.get("name", display_name))
	assigned_area_id = str(config.get("area_id", assigned_area_id))
	_name_label.text = display_name
	_name_label.visible = false
	_name_label.add_theme_color_override("font_color", Color.WHITE)
	_name_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_name_label.add_theme_constant_override("outline_size", 4)
	if not mouse_entered.is_connected(_on_mouse_entered):
		mouse_entered.connect(_on_mouse_entered)
	if not mouse_exited.is_connected(_on_mouse_exited):
		mouse_exited.connect(_on_mouse_exited)
	_setup_context_menu()
	ground_offset_y = float(config.get("ground_offset_y", ground_offset_y))
	sprite_scale = maxf(0.1, float(config.get("sprite_scale", sprite_scale)))
	decision_interval = float(config.get("decision_interval", decision_interval))
	probabilities = (config.get("probabilities", probabilities) as Dictionary).duplicate(true)

	var position_data: Dictionary = config.get("position", {}) as Dictionary
	position = Vector2(float(position_data.get("x", position.x)), float(position_data.get("y", position.y)))

	_animation_controller.frame_size_changed.connect(_on_frame_size_changed)
	_animation_controller.draw_offset_changed.connect(_on_draw_offset_changed)
	_animation_controller.setup(config)
	_walk_area_controller.setup(config.get("walk_area", {}) as Dictionary)
	_behavior_controller.setup(self, decision_interval, probabilities)

	if not set_state(str(config.get("active_state", active_state))):
		var states: Array[String] = _animation_controller.get_available_states()
		if not states.is_empty():
			set_state(states.front())

	position = _walk_area_controller.clamp_point(position)
	position.y = minf(position.y, _walk_area_controller.get_floor_y_for_x(position.x))
	_update_sprite_layout(_animation_controller.get_frame_size())


func _process(delta: float) -> void:
	if _dragging:
		var drag_position: Vector2 = get_global_mouse_position() + _drag_offset
		drag_position.x = _walk_area_controller.clamp_x(drag_position.x)
		position = drag_position
		_vertical_velocity = 0.0
		_update_name_label_position(_animation_controller.get_frame_size())
		return

	if _move_direction != 0:
		var before_x: float = position.x
		position.x += _move_direction * _move_speed * delta
		position.x = _walk_area_controller.clamp_x(position.x)
		if is_equal_approx(before_x, position.x):
			_move_direction *= -1
			_animation_controller.set_facing(_move_direction)

	_apply_gravity(delta)
	_update_name_label_position(_animation_controller.get_frame_size())


func _draw() -> void:
	var shadow_width: float = maxf(18.0, _current_frame_size.x * sprite_scale * 0.58)
	var shadow_height: float = maxf(5.0, shadow_width * 0.22)
	var center: Vector2 = Vector2(0.0, ground_offset_y + 3.0)
	draw_colored_polygon(_ellipse_points(center, shadow_width, shadow_height, 24), SHADOW_COLOR)


func _input_event(_viewport: Viewport, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_begin_drag()
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_open_context_menu()
			get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and _dragging:
		_end_drag()


func has_state(state_name: String) -> bool:
	return _animation_controller.has_state(state_name)


func is_dragging() -> bool:
	return _dragging


func set_state(state_name: String, direction: int = 0) -> bool:
	if not _animation_controller.play(state_name):
		return false

	active_state = state_name
	_move_direction = 0
	_move_speed = 0.0

	if state_name == "walk" or state_name == "run":
		_move_direction = direction if direction != 0 else int([-1, 1].pick_random())
		_move_speed = WALK_SPEED if state_name == "walk" else RUN_SPEED
		_animation_controller.set_facing(_move_direction)
	return true


func center_on_screen() -> void:
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	position = Vector2(viewport_size.x * 0.5, viewport_size.y * 0.82)
	position = _walk_area_controller.clamp_point(position)
	position.y = _walk_area_controller.get_floor_y_for_x(position.x)
	_vertical_velocity = -90.0
	config_changed.emit(pet_id)


func set_atlas_path(file_path: String) -> void:
	_animation_controller.set_atlas_path(file_path)
	config_changed.emit(pet_id)


func set_state_animation(state_name: String, animation: Dictionary) -> bool:
	if _animation_controller.set_animation(state_name, animation):
		if active_state == state_name or not _animation_controller.has_state(active_state):
			set_state(state_name)
		config_changed.emit(pet_id)
		return true
	return false


func get_state_animation(state_name: String) -> Dictionary:
	return _animation_controller.get_animation(state_name)


func apply_config(patch: Dictionary) -> void:
	if patch.has("name"):
		display_name = str(patch["name"])
		_name_label.text = display_name
	if patch.has("area_id"):
		assigned_area_id = str(patch["area_id"])
	if patch.has("ground_offset_y"):
		ground_offset_y = float(patch["ground_offset_y"])
	if patch.has("sprite_scale"):
		sprite_scale = maxf(0.1, float(patch["sprite_scale"]))
	if patch.has("decision_interval"):
		decision_interval = float(patch["decision_interval"])
	if patch.has("probabilities") and typeof(patch["probabilities"]) == TYPE_DICTIONARY:
		probabilities = (patch["probabilities"] as Dictionary).duplicate(true)
	if patch.has("position") and typeof(patch["position"]) == TYPE_DICTIONARY:
		var position_data: Dictionary = patch["position"] as Dictionary
		position = Vector2(float(position_data.get("x", position.x)), float(position_data.get("y", position.y)))
	if patch.has("walk_area") and typeof(patch["walk_area"]) == TYPE_DICTIONARY:
		_walk_area_controller.apply_config(patch["walk_area"] as Dictionary)
	if patch.has("active_state"):
		set_state(str(patch["active_state"]))

	position = _walk_area_controller.clamp_point(position)
	position.y = minf(position.y, _walk_area_controller.get_floor_y_for_x(position.x))
	_behavior_controller.apply_config(decision_interval, probabilities)
	_update_sprite_layout(_animation_controller.get_frame_size())
	config_changed.emit(pet_id)


func get_config() -> Dictionary:
	var atlas_config: Dictionary = _animation_controller.get_atlas_config()
	return {
		"id": pet_id,
		"name": display_name,
		"area_id": assigned_area_id,
		"position": {"x": position.x, "y": position.y},
		"ground_offset_y": ground_offset_y,
		"sprite_scale": sprite_scale,
		"decision_interval": decision_interval,
		"probabilities": probabilities.duplicate(true),
		"atlas_path": atlas_config["atlas_path"],
		"animations": atlas_config["animations"],
		"active_state": active_state,
		"walk_area": _walk_area_controller.get_config(),
	}


func _begin_drag() -> void:
	_dragging = true
	_vertical_velocity = 0.0
	_drag_offset = global_position - get_global_mouse_position()
	if has_state("drag"):
		set_state("drag")


func _end_drag() -> void:
	_dragging = false
	if has_state("idle"):
		set_state("idle")
	config_changed.emit(pet_id)


func _on_mouse_entered() -> void:
	_mouse_over = true
	_name_label.text = display_name
	_name_label.visible = true
	_update_name_label_position(_animation_controller.get_frame_size())


func _on_mouse_exited() -> void:
	_mouse_over = false
	if not _context_menu.visible:
		_name_label.visible = false


func _setup_context_menu() -> void:
	_context_menu.clear()
	_context_menu.add_item("🍎 Comer", MENU_FEED)
	_context_menu.add_item("💤 Dormir", MENU_SLEEP)
	_context_menu.add_item("💬 Socializar", MENU_SOCIAL)
	_context_menu.add_separator()
	_context_menu.add_item("⚙ Config", MENU_CONFIG)
	if not _context_menu.id_pressed.is_connected(_on_context_menu_id_pressed):
		_context_menu.id_pressed.connect(_on_context_menu_id_pressed)
	if not _context_menu.popup_hide.is_connected(_on_context_menu_hidden):
		_context_menu.popup_hide.connect(_on_context_menu_hidden)


func _open_context_menu() -> void:
	_name_label.text = display_name
	_name_label.visible = true
	_update_name_label_position(_animation_controller.get_frame_size())
	var mouse_position: Vector2 = get_viewport().get_mouse_position()
	_context_menu.popup(Rect2i(Vector2i(int(mouse_position.x), int(mouse_position.y)), Vector2i(180, 1)))


func _on_context_menu_id_pressed(id: int) -> void:
	if id == MENU_CONFIG:
		request_config.emit(pet_id)
		return
	if id == MENU_SLEEP:
		if has_state("sleep"):
			set_state("sleep")
		_flash_label("Durmiendo")
		action_selected.emit(pet_id, "sleep")
		return
	if id == MENU_FEED:
		if has_state("click"):
			set_state("click")
		_flash_label("Comiendo")
		action_selected.emit(pet_id, "feed")
		return
	if id == MENU_SOCIAL:
		if has_state("click"):
			set_state("click")
		_flash_label("Socializando")
		action_selected.emit(pet_id, "social")


func _on_context_menu_hidden() -> void:
	if not _mouse_over:
		_name_label.visible = false


func _flash_label(text: String) -> void:
	_name_label.text = text
	_name_label.visible = true
	_update_name_label_position(_animation_controller.get_frame_size())


func _on_frame_size_changed(frame_size: Vector2) -> void:
	_update_sprite_layout(frame_size)


func _on_draw_offset_changed(draw_offset: Vector2) -> void:
	_draw_offset = draw_offset
	_update_sprite_layout(_animation_controller.get_frame_size())


func _update_sprite_layout(frame_size: Vector2) -> void:
	_current_frame_size = frame_size
	# The node position is the ground/base point; the sprite is drawn above it.
	_sprite.scale = Vector2.ONE * sprite_scale
	_sprite.position = Vector2(-frame_size.x * 0.5 * sprite_scale, -frame_size.y * sprite_scale + ground_offset_y) + _draw_offset

	if _collision_shape.shape is RectangleShape2D:
		var rectangle: RectangleShape2D = _collision_shape.shape as RectangleShape2D
		rectangle.size = frame_size * sprite_scale
	_collision_shape.position = Vector2(0, -frame_size.y * 0.5 * sprite_scale + ground_offset_y)
	_update_name_label_position(frame_size)
	queue_redraw()


func _apply_gravity(delta: float) -> void:
	var floor_y: float = _walk_area_controller.get_floor_y_for_x(position.x)
	if position.y >= floor_y and _vertical_velocity >= 0.0:
		position.y = floor_y
		_vertical_velocity = 0.0
		return

	_vertical_velocity += GRAVITY * delta
	position.y += _vertical_velocity * delta
	if position.y >= floor_y:
		position.y = floor_y
		if _vertical_velocity > MIN_BOUNCE_SPEED:
			_vertical_velocity = -minf(_vertical_velocity * BOUNCE_DAMPING, MAX_BOUNCE_SPEED)
		else:
			_vertical_velocity = 0.0


func _update_name_label_position(frame_size: Vector2) -> void:
	if _name_label == null:
		return
	_name_label.position = Vector2(-_name_label.size.x * 0.5, -frame_size.y * sprite_scale + ground_offset_y - 30.0)


func _ellipse_points(center: Vector2, width: float, height: float, segments: int) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	var radius_x: float = width * 0.5
	var radius_y: float = height * 0.5
	for index in range(segments):
		var angle: float = TAU * float(index) / float(segments)
		points.append(center + Vector2(cos(angle) * radius_x, sin(angle) * radius_y))
	return points
